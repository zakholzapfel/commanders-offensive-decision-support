-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 3: Build quarterback context
-- ============================================================


-- ------------------------------------------------------------
-- 1. Create a game-level quarterback context table
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_game_qb_context AS

WITH ranked_qbs AS (

    SELECT
        season,
        week,
        game_id,
        game_date,
        opponent,
        passer_player_id,
        passer_player_name,
        dropbacks,

        ROW_NUMBER() OVER (
            PARTITION BY game_id
            ORDER BY
                dropbacks DESC,
                passer_player_name
        ) AS qb_rank

    FROM commanders_qb_game_usage
),

game_totals AS (

    SELECT
        season,
        week,
        game_id,
        game_date,
        opponent,

        SUM(dropbacks) AS team_dropbacks,

        SUM(
            CASE
                WHEN passer_player_name ILIKE '%Daniels%'
                    THEN dropbacks
                ELSE 0
            END
        ) AS daniels_dropbacks,

        SUM(
            CASE
                WHEN passer_player_name NOT ILIKE '%Daniels%'
                    THEN dropbacks
                ELSE 0
            END
        ) AS backup_dropbacks,

        SUM(
            CASE
                WHEN dropbacks >= 2 THEN 1
                ELSE 0
            END
        ) AS quarterbacks_with_2plus_dropbacks

    FROM commanders_qb_game_usage

    GROUP BY
        season,
        week,
        game_id,
        game_date,
        opponent
),

primary_qbs AS (

    SELECT
        game_id,
        passer_player_id AS primary_qb_id,
        passer_player_name AS primary_qb_name,
        dropbacks AS primary_qb_dropbacks

    FROM ranked_qbs

    WHERE qb_rank = 1
)

SELECT
    totals.season,
    totals.week,
    totals.game_id,
    totals.game_date,
    totals.opponent,

    primary_qbs.primary_qb_id,
    primary_qbs.primary_qb_name,
    primary_qbs.primary_qb_dropbacks,

    totals.team_dropbacks,
    totals.daniels_dropbacks,
    totals.backup_dropbacks,
    totals.quarterbacks_with_2plus_dropbacks,

    ROUND(
        primary_qbs.primary_qb_dropbacks * 1.0
        / NULLIF(totals.team_dropbacks, 0),
        3
    ) AS primary_qb_dropback_share,

    CASE
        WHEN
            primary_qbs.primary_qb_name ILIKE '%Daniels%'
            AND primary_qbs.primary_qb_dropbacks * 1.0
                / NULLIF(totals.team_dropbacks, 0) >= 0.80
            THEN 'DANIELS PRIMARY'

        WHEN
            primary_qbs.primary_qb_name NOT ILIKE '%Daniels%'
            AND primary_qbs.primary_qb_dropbacks * 1.0
                / NULLIF(totals.team_dropbacks, 0) >= 0.80
            THEN 'BACKUP PRIMARY'

        WHEN
            totals.daniels_dropbacks > 0
            AND totals.backup_dropbacks > 0
            THEN 'MIXED DANIELS/BACKUP'

        ELSE 'OTHER MIXED QB'
    END AS preliminary_game_qb_context,

    CASE
        WHEN
            totals.daniels_dropbacks > 0
            AND totals.backup_dropbacks > 0
            THEN 1

        WHEN
            primary_qbs.primary_qb_dropbacks * 1.0
                / NULLIF(totals.team_dropbacks, 0) < 0.80
            THEN 1

        ELSE 0
    END AS needs_manual_review

FROM game_totals AS totals

LEFT JOIN primary_qbs
    ON totals.game_id = primary_qbs.game_id;


-- ------------------------------------------------------------
-- 2. Infer the quarterback for every Washington drive
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_drive_qb_context AS

WITH all_drives AS (

    SELECT DISTINCT
        season,
        week,
        game_id,
        game_date,
        drive

    FROM analysis_plays

    WHERE offense_team = 'WAS'
      AND drive IS NOT NULL
),

drive_qb_counts AS (

    SELECT
        season,
        week,
        game_id,
        game_date,
        drive,
        passer_player_id,
        passer_player_name,
        COUNT(*) AS drive_dropbacks

    FROM analysis_plays

    WHERE offense_team = 'WAS'
      AND play_call = 'PASS'
      AND passer_player_name IS NOT NULL
      AND drive IS NOT NULL

    GROUP BY
        season,
        week,
        game_id,
        game_date,
        drive,
        passer_player_id,
        passer_player_name
),

ranked_drive_qbs AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            PARTITION BY game_id, drive
            ORDER BY
                drive_dropbacks DESC,
                passer_player_name
        ) AS drive_qb_rank

    FROM drive_qb_counts
),

primary_drive_qbs AS (

    SELECT
        season,
        week,
        game_id,
        game_date,
        drive,
        passer_player_id AS drive_primary_qb_id,
        passer_player_name AS drive_primary_qb_name,
        drive_dropbacks

    FROM ranked_drive_qbs

    WHERE drive_qb_rank = 1
)

SELECT
    drives.season,
    drives.week,
    drives.game_id,
    drives.game_date,
    game_context.opponent,
    drives.drive,

    drive_qbs.drive_primary_qb_id,
    drive_qbs.drive_primary_qb_name,
    drive_qbs.drive_dropbacks,

    game_context.primary_qb_id AS game_primary_qb_id,
    game_context.primary_qb_name AS game_primary_qb_name,

    COALESCE(
        drive_qbs.drive_primary_qb_id,
        game_context.primary_qb_id
    ) AS inferred_drive_qb_id,

    COALESCE(
        drive_qbs.drive_primary_qb_name,
        game_context.primary_qb_name
    ) AS inferred_drive_qb_name,

    CASE
        WHEN drive_qbs.drive_primary_qb_name IS NOT NULL
            THEN 'DRIVE DROPBACKS'
        ELSE 'GAME PRIMARY QB'
    END AS inference_source,

    CASE
        WHEN COALESCE(
            drive_qbs.drive_primary_qb_name,
            game_context.primary_qb_name
        ) ILIKE '%Daniels%'
            THEN 'DANIELS'
        ELSE 'BACKUP QB'
    END AS drive_qb_context,

    game_context.preliminary_game_qb_context,
    game_context.needs_manual_review

FROM all_drives AS drives

LEFT JOIN primary_drive_qbs AS drive_qbs
    ON drives.game_id = drive_qbs.game_id
    AND drives.drive = drive_qbs.drive

LEFT JOIN commanders_game_qb_context AS game_context
    ON drives.game_id = game_context.game_id;


-- ------------------------------------------------------------
-- 3. Create a play-level Washington analysis view
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_analysis_plays AS

WITH known_game_qbs AS (

    SELECT DISTINCT
        game_id,
        passer_player_id,
        passer_player_name

    FROM commanders_qb_game_usage
),

plays_with_inferred_qb AS (

    SELECT
        plays.*,

        drive_context.opponent,
        drive_context.inferred_drive_qb_id,
        drive_context.inferred_drive_qb_name,
        drive_context.preliminary_game_qb_context,
        drive_context.needs_manual_review,

        CASE
            -- Passing plays identify the quarterback directly.
            WHEN
                plays.play_call = 'PASS'
                AND plays.passer_player_name IS NOT NULL
                THEN plays.passer_player_id

            -- Designed quarterback runs identify the quarterback
            -- through the rusher field.
            WHEN
                plays.play_call = 'RUN'
                AND rushing_qb.passer_player_name IS NOT NULL
                THEN plays.rusher_player_id

            -- Ordinary running plays inherit the quarterback
            -- inferred for that drive.
            ELSE drive_context.inferred_drive_qb_id
        END AS inferred_play_qb_id,

        CASE
            WHEN
                plays.play_call = 'PASS'
                AND plays.passer_player_name IS NOT NULL
                THEN plays.passer_player_name

            WHEN
                plays.play_call = 'RUN'
                AND rushing_qb.passer_player_name IS NOT NULL
                THEN plays.rusher_player_name

            ELSE drive_context.inferred_drive_qb_name
        END AS inferred_play_qb_name,

        CASE
            WHEN
                plays.play_call = 'PASS'
                AND plays.passer_player_name IS NOT NULL
                THEN 'PASSER FIELD'

            WHEN
                plays.play_call = 'RUN'
                AND rushing_qb.passer_player_name IS NOT NULL
                THEN 'QB RUSHER FIELD'

            WHEN drive_context.inference_source = 'DRIVE DROPBACKS'
                THEN 'DRIVE INFERENCE'

            ELSE 'GAME INFERENCE'
        END AS qb_context_source

    FROM analysis_plays AS plays

    LEFT JOIN commanders_drive_qb_context AS drive_context
        ON plays.game_id = drive_context.game_id
        AND plays.drive = drive_context.drive

    LEFT JOIN known_game_qbs AS rushing_qb
        ON plays.game_id = rushing_qb.game_id
        AND (
            (
                plays.rusher_player_id IS NOT NULL
                AND plays.rusher_player_id = rushing_qb.passer_player_id
            )
            OR
            (
                plays.rusher_player_id IS NULL
                AND plays.rusher_player_name
                    = rushing_qb.passer_player_name
            )
        )

    WHERE plays.offense_team = 'WAS'
)

SELECT
    *,

    CASE
        WHEN inferred_play_qb_name ILIKE '%Daniels%'
            THEN 'DANIELS'
        ELSE 'BACKUP QB'
    END AS qb_context,

    CASE
        WHEN qb_context_source IN (
            'PASSER FIELD',
            'QB RUSHER FIELD'
        )
            THEN 'HIGH'

        WHEN qb_context_source = 'DRIVE INFERENCE'
            THEN 'MEDIUM'

        WHEN
            qb_context_source = 'GAME INFERENCE'
            AND needs_manual_review = 1
            THEN 'LOW'

        ELSE 'MEDIUM'
    END AS qb_context_confidence

FROM plays_with_inferred_qb;


-- ------------------------------------------------------------
-- 4. Export audit files
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM commanders_game_qb_context
    ORDER BY
        season,
        week
)
TO 'outputs/commanders_game_qb_context.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_drive_qb_context
    ORDER BY
        season,
        week,
        drive
)
TO 'outputs/commanders_drive_qb_context.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 5. Display the 2025 manual-review audit
-- ------------------------------------------------------------

SELECT
    season,
    week,
    opponent,
    primary_qb_name,
    primary_qb_dropbacks,
    team_dropbacks,
    primary_qb_dropback_share,
    daniels_dropbacks,
    backup_dropbacks,
    preliminary_game_qb_context,
    needs_manual_review

FROM commanders_game_qb_context

WHERE season = 2025

ORDER BY week;


-- ------------------------------------------------------------
-- 6. Validate play-level quarterback assignments
-- ------------------------------------------------------------

SELECT
    season,
    qb_context,
    qb_context_confidence,
    COUNT(*) AS plays,
    ROUND(AVG(epa), 3) AS epa_per_play,
    ROUND(AVG(success), 3) AS success_rate

FROM commanders_analysis_plays

GROUP BY
    season,
    qb_context,
    qb_context_confidence

ORDER BY
    season,
    qb_context,
    qb_context_confidence;