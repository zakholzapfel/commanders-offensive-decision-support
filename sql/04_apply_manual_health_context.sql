-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 4: Apply manually verified quarterback health context
-- ============================================================


-- ------------------------------------------------------------
-- 1. Create the manually reviewed game-context table
--
-- include_available_daniels_sample:
--     Daniels was cleared and available to operate the offense.
--
-- include_strict_healthy_daniels_sample:
--     No known injury, recent return, injury exit, or unusual
--     rest situation materially affected the game.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE commanders_qb_manual_context AS

SELECT *

FROM (
    VALUES

        -- ====================================================
        -- 2024 manually reviewed situations
        -- ====================================================

        (
            2024,
            5,
            '2024_05_CLE_WAS',
            'DANIELS START / NON-INJURY RELIEF',
            'NO KNOWN LIMITATION',
            'LATE-GAME RELIEF',
            'Mariota played late in a comfortable Washington victory.',
            TRUE,
            TRUE
        ),

        (
            2024,
            7,
            '2024_07_CAR_WAS',
            'DANIELS INJURY EXIT',
            'INJURY DURING GAME',
            'DANIELS RIB INJURY',
            'Daniels left after the opening offensive drive. Mariota finished the game.',
            FALSE,
            FALSE
        ),

        (
            2024,
            8,
            '2024_08_CHI_WAS',
            'DANIELS RETURNING FROM INJURY',
            'RETURNING FROM INJURY',
            'RECENT RIB INJURY',
            'Daniels returned after the rib injury and was considered questionable entering the game.',
            TRUE,
            FALSE
        ),

        (
            2024,
            18,
            '2024_18_WAS_DAL',
            'DANIELS PRECAUTIONARY REST',
            'AVAILABLE BUT RESTED',
            'PLAYOFF PRECAUTION',
            'Mariota replaced Daniels after halftime to protect Daniels before the playoffs.',
            FALSE,
            FALSE
        ),


        -- ====================================================
        -- 2025 complete Daniels availability review
        -- ====================================================

        (
            2025,
            1,
            '2025_01_NYG_WAS',
            'HEALTHY DANIELS START',
            'NO KNOWN LIMITATION',
            'NO QB CHANGE',
            'No manually identified quarterback injury limitation.',
            TRUE,
            TRUE
        ),

        (
            2025,
            2,
            '2025_02_WAS_GB',
            'DANIELS INJURED BUT FINISHED',
            'INJURY DURING GAME',
            'DANIELS KNEE INJURY',
            'Daniels suffered a knee injury but completed the game.',
            FALSE,
            FALSE
        ),

        (
            2025,
            3,
            '2025_03_LV_WAS',
            'BACKUP START - DANIELS OUT',
            'OUT WITH INJURY',
            'DANIELS KNEE INJURY',
            'Mariota started while Daniels recovered from his knee injury.',
            FALSE,
            FALSE
        ),

        (
            2025,
            4,
            '2025_04_WAS_ATL',
            'BACKUP START - DANIELS OUT',
            'OUT WITH INJURY',
            'DANIELS KNEE INJURY',
            'Mariota started while Daniels continued recovering from his knee injury.',
            FALSE,
            FALSE
        ),

        (
            2025,
            5,
            '2025_05_WAS_LAC',
            'DANIELS RETURNING FROM INJURY',
            'RETURNING FROM INJURY',
            'RECENT KNEE INJURY',
            'Daniels returned after missing two games with a knee injury.',
            TRUE,
            FALSE
        ),

        (
            2025,
            6,
            '2025_06_CHI_WAS',
            'HEALTHY DANIELS START',
            'NO KNOWN LIMITATION',
            'NO QB CHANGE',
            'No manually identified quarterback injury limitation.',
            TRUE,
            TRUE
        ),

        (
            2025,
            7,
            '2025_07_WAS_DAL',
            'DANIELS INJURY EXIT',
            'INJURY DURING GAME',
            'DANIELS HAMSTRING INJURY',
            'Daniels exited and Mariota finished the game.',
            FALSE,
            FALSE
        ),

        (
            2025,
            8,
            '2025_08_WAS_KC',
            'BACKUP START - DANIELS OUT',
            'OUT WITH INJURY',
            'DANIELS HAMSTRING INJURY',
            'Mariota started while Daniels recovered from his hamstring injury.',
            FALSE,
            FALSE
        ),

        (
            2025,
            9,
            '2025_09_SEA_WAS',
            'DANIELS INJURY EXIT',
            'INJURY DURING GAME',
            'DANIELS DISLOCATED ELBOW',
            'Daniels suffered a dislocated elbow late in the game.',
            FALSE,
            FALSE
        ),

        (
            2025,
            10,
            '2025_10_DET_WAS',
            'BACKUP START - DANIELS OUT',
            'OUT WITH INJURY',
            'DANIELS ELBOW INJURY',
            'Mariota started while Daniels recovered from his elbow injury.',
            FALSE,
            FALSE
        ),

        (
            2025,
            11,
            '2025_11_WAS_MIA',
            'BACKUP START - DANIELS OUT',
            'OUT WITH INJURY',
            'DANIELS ELBOW INJURY',
            'Mariota started while Daniels recovered from his elbow injury.',
            FALSE,
            FALSE
        ),

        (
            2025,
            13,
            '2025_13_DEN_WAS',
            'BACKUP START - DANIELS OUT',
            'OUT WITH INJURY',
            'DANIELS ELBOW INJURY',
            'Mariota started while Daniels recovered from his elbow injury.',
            FALSE,
            FALSE
        ),

        (
            2025,
            14,
            '2025_14_WAS_MIN',
            'DANIELS INJURY EXIT',
            'INJURY DURING GAME',
            'DANIELS ELBOW RE-AGGRAVATION',
            'Daniels returned from injury but re-aggravated his elbow and left the game.',
            FALSE,
            FALSE
        ),

        (
            2025,
            15,
            '2025_15_WAS_NYG',
            'BACKUP START - DANIELS SHUT DOWN',
            'SHUT DOWN',
            'DANIELS ELBOW INJURY',
            'Washington shut Daniels down for the final three games.',
            FALSE,
            FALSE
        ),

        (
            2025,
            16,
            '2025_16_PHI_WAS',
            'BACKUP START / BACKUP INJURY EXIT',
            'SHUT DOWN',
            'MARIOTA HAND INJURY',
            'Daniels was shut down. Mariota injured his throwing hand and Josh Johnson finished.',
            FALSE,
            FALSE
        ),

        (
            2025,
            17,
            '2025_17_DAL_WAS',
            'BACKUP START - DANIELS SHUT DOWN',
            'SHUT DOWN',
            'DANIELS ELBOW INJURY',
            'Daniels remained shut down and Josh Johnson started.',
            FALSE,
            FALSE
        ),

        (
            2025,
            18,
            '2025_18_WAS_PHI',
            'BACKUP START - DANIELS SHUT DOWN',
            'SHUT DOWN',
            'DANIELS ELBOW INJURY',
            'Daniels remained shut down and Josh Johnson started.',
            FALSE,
            FALSE
        )

) AS reviewed_context (
    season,
    week,
    game_id,
    manual_game_context,
    daniels_health_status,
    qb_change_reason,
    context_notes,
    include_available_daniels_sample,
    include_strict_healthy_daniels_sample
);


-- ------------------------------------------------------------
-- 2. Combine automated and manually verified game context
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_game_qb_context_final AS

SELECT
    automatic_context.*,

    COALESCE(
        manual_context.manual_game_context,

        CASE
            WHEN automatic_context.primary_qb_name ILIKE '%Daniels%'
                THEN 'DANIELS START - NO MANUAL LIMITATION FLAG'

            ELSE 'BACKUP START - CONTEXT NOT MANUALLY OVERRIDDEN'
        END
    ) AS final_game_qb_context,

    COALESCE(
        manual_context.daniels_health_status,

        CASE
            WHEN
                automatic_context.season = 2024
                AND automatic_context.primary_qb_name ILIKE '%Daniels%'
                THEN 'NO KNOWN LIMITATION'

            ELSE 'UNREVIEWED'
        END
    ) AS daniels_health_status,

    COALESCE(
        manual_context.qb_change_reason,
        'NO MANUAL QB CHANGE'
    ) AS qb_change_reason,

    COALESCE(
        manual_context.context_notes,
        'No additional manual context entered.'
    ) AS context_notes,

    COALESCE(
        manual_context.include_available_daniels_sample,

        CASE
            WHEN
                automatic_context.season = 2024
                AND automatic_context.primary_qb_name ILIKE '%Daniels%'
                THEN TRUE

            ELSE FALSE
        END
    ) AS include_available_daniels_sample,

    COALESCE(
        manual_context.include_strict_healthy_daniels_sample,

        CASE
            WHEN
                automatic_context.season = 2024
                AND automatic_context.primary_qb_name ILIKE '%Daniels%'
                THEN TRUE

            ELSE FALSE
        END
    ) AS include_strict_healthy_daniels_sample

FROM commanders_game_qb_context AS automatic_context

LEFT JOIN commanders_qb_manual_context AS manual_context
    ON automatic_context.game_id = manual_context.game_id;


-- ------------------------------------------------------------
-- 3. Add the verified health context to every Washington play
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_analysis_plays_final AS

SELECT
    plays.*,

    final_context.final_game_qb_context,
    final_context.daniels_health_status,
    final_context.qb_change_reason,
    final_context.context_notes,
    final_context.include_available_daniels_sample,
    final_context.include_strict_healthy_daniels_sample,

    CASE
        WHEN plays.inferred_play_qb_name ILIKE '%Daniels%'
            THEN 'JAYDEN DANIELS'

        WHEN plays.inferred_play_qb_name ILIKE '%Mariota%'
            THEN 'MARCUS MARIOTA'

        WHEN plays.inferred_play_qb_name ILIKE '%Johnson%'
            THEN 'JOSH JOHNSON'

        ELSE COALESCE(
            plays.inferred_play_qb_name,
            'UNKNOWN QUARTERBACK'
        )
    END AS quarterback_group,

    CASE
        WHEN
            plays.qb_context = 'DANIELS'
            AND final_context.include_strict_healthy_daniels_sample
            THEN 'DANIELS - STRICT HEALTHY'

        WHEN
            plays.qb_context = 'DANIELS'
            AND final_context.include_available_daniels_sample
            THEN 'DANIELS - AVAILABLE/RETURNING'

        WHEN plays.qb_context = 'DANIELS'
            THEN 'DANIELS - INJURY-AFFECTED'

        ELSE 'BACKUP QUARTERBACK'
    END AS injury_adjusted_qb_context,

    CASE
        WHEN
            plays.qb_context = 'DANIELS'
            AND final_context.include_strict_healthy_daniels_sample
            THEN 1

        ELSE 0
    END AS strict_healthy_daniels_play,

    CASE
        WHEN
            plays.qb_context = 'DANIELS'
            AND final_context.include_available_daniels_sample
            THEN 1

        ELSE 0
    END AS available_daniels_play

FROM commanders_analysis_plays AS plays

LEFT JOIN commanders_game_qb_context_final AS final_context
    ON plays.game_id = final_context.game_id;


-- ------------------------------------------------------------
-- 4. Export the final game-level context table
-- ------------------------------------------------------------

COPY (
    SELECT
        season,
        week,
        game_id,
        game_date,
        opponent,
        primary_qb_name,
        team_dropbacks,
        daniels_dropbacks,
        backup_dropbacks,
        preliminary_game_qb_context,
        final_game_qb_context,
        daniels_health_status,
        qb_change_reason,
        include_available_daniels_sample,
        include_strict_healthy_daniels_sample,
        context_notes

    FROM commanders_game_qb_context_final

    ORDER BY
        season,
        week
)
TO 'outputs/commanders_game_qb_context_final.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 5. Export an injury-adjusted performance summary
-- ------------------------------------------------------------

COPY (
    SELECT
        season,
        injury_adjusted_qb_context,
        quarterback_group,
        play_call,

        COUNT(*) AS plays,

        ROUND(
            AVG(epa),
            3
        ) AS epa_per_play,

        ROUND(
            AVG(success),
            3
        ) AS success_rate,

        ROUND(
            AVG(yards_gained),
            2
        ) AS yards_per_play

    FROM commanders_analysis_plays_final

    GROUP BY
        season,
        injury_adjusted_qb_context,
        quarterback_group,
        play_call

    ORDER BY
        season,
        injury_adjusted_qb_context,
        quarterback_group,
        play_call
)
TO 'outputs/commanders_injury_adjusted_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 6. Validate the 2025 availability classifications
-- ------------------------------------------------------------

SELECT
    season,
    week,
    opponent,
    primary_qb_name,
    final_game_qb_context,
    daniels_health_status,
    qb_change_reason,
    include_available_daniels_sample,
    include_strict_healthy_daniels_sample

FROM commanders_game_qb_context_final

WHERE season = 2025

ORDER BY week;


-- ------------------------------------------------------------
-- 7. Validate the injury-adjusted play groups
-- ------------------------------------------------------------

SELECT
    season,
    injury_adjusted_qb_context,
    play_call,
    COUNT(*) AS plays,
    ROUND(AVG(epa), 3) AS epa_per_play,
    ROUND(AVG(success), 3) AS success_rate

FROM commanders_analysis_plays_final

GROUP BY
    season,
    injury_adjusted_qb_context,
    play_call

ORDER BY
    season,
    injury_adjusted_qb_context,
    play_call;