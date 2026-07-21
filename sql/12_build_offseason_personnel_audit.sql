-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 12: Build the 2026 opponent offseason personnel audit
-- ============================================================


-- ------------------------------------------------------------
-- 1. Enable remote Parquet access
-- ------------------------------------------------------------

INSTALL httpfs;
LOAD httpfs;


-- ------------------------------------------------------------
-- 2. Import 2025 game-level snap counts
--
-- We will use defensive snaps to identify which players were
-- most important to every opponent's 2025 defense.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE snap_counts_2025 AS

SELECT
    game_id,
    season,
    game_type,
    week,

    player,
    pfr_player_id,
    position,

    team,
    opponent,

    offense_snaps,
    offense_pct,

    defense_snaps,
    defense_pct,

    st_snaps,
    st_pct

FROM read_parquet(
    'https://github.com/nflverse/nflverse-data/releases/download/snap_counts/snap_counts_2025.parquet'
)

WHERE season = 2025
  AND game_type = 'REG';


-- ------------------------------------------------------------
-- 3. Standardize PFR-style team abbreviations
--
-- Some snap-count and draft files use PFR abbreviations that
-- differ from NFLverse play-by-play abbreviations.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW snap_counts_2025_clean AS

SELECT
    game_id,
    season,
    game_type,
    week,

    player,
    pfr_player_id,
    position,

    CASE
        WHEN team = 'GNB' THEN 'GB'
        WHEN team = 'KAN' THEN 'KC'
        WHEN team = 'LAR' THEN 'LA'
        WHEN team = 'LVR' THEN 'LV'
        WHEN team = 'NWE' THEN 'NE'
        WHEN team = 'NOR' THEN 'NO'
        WHEN team = 'SFO' THEN 'SF'
        WHEN team = 'TAM' THEN 'TB'
        ELSE team
    END AS team,

    CASE
        WHEN opponent = 'GNB' THEN 'GB'
        WHEN opponent = 'KAN' THEN 'KC'
        WHEN opponent = 'LAR' THEN 'LA'
        WHEN opponent = 'LVR' THEN 'LV'
        WHEN opponent = 'NWE' THEN 'NE'
        WHEN opponent = 'NOR' THEN 'NO'
        WHEN opponent = 'SFO' THEN 'SF'
        WHEN opponent = 'TAM' THEN 'TB'
        ELSE opponent
    END AS opponent,

    offense_snaps,
    offense_pct,

    defense_snaps,
    defense_pct,

    st_snaps,
    st_pct

FROM snap_counts_2025;


-- ------------------------------------------------------------
-- 4. Estimate each team's total defensive plays
--
-- Each ordinary defensive play uses approximately 11 player
-- snaps. Dividing total defensive player snaps by 11 gives a
-- useful team-level defensive-play estimate.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW team_2025_defensive_snap_totals AS

SELECT
    team,

    COUNT(
        DISTINCT game_id
    ) AS games,

    SUM(
        COALESCE(defense_snaps, 0)
    ) AS total_player_defensive_snaps,

    ROUND(
        SUM(
            COALESCE(defense_snaps, 0)
        ) / 11.0,
        0
    ) AS estimated_team_defensive_plays

FROM snap_counts_2025_clean

GROUP BY team;


-- ------------------------------------------------------------
-- 5. Summarize each defensive player's 2025 workload
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW player_2025_defensive_snap_summary_base AS

SELECT
    snaps.team,
    snaps.pfr_player_id,
    snaps.player,
    snaps.position,

    COUNT(
        DISTINCT snaps.game_id
    ) AS games,

    SUM(
        COALESCE(snaps.defense_snaps, 0)
    ) AS defense_snaps,

    totals.estimated_team_defensive_plays,

    ROUND(
        SUM(
            COALESCE(snaps.defense_snaps, 0)
        ) * 1.0
        /
        NULLIF(
            totals.estimated_team_defensive_plays,
            0
        ),
        3
    ) AS estimated_defensive_snap_share,

    CASE
        WHEN snaps.position IN (
            'DE',
            'DT',
            'NT',
            'DL'
        )
            THEN 'DEFENSIVE FRONT'

        WHEN snaps.position IN (
            'LB',
            'ILB',
            'OLB',
            'MLB'
        )
            THEN 'LINEBACKER'

        WHEN snaps.position IN (
            'CB',
            'DB',
            'S',
            'FS',
            'SS',
            'SAF'
        )
            THEN 'SECONDARY'

        ELSE 'OTHER DEFENSE'
    END AS position_group

FROM snap_counts_2025_clean AS snaps

INNER JOIN team_2025_defensive_snap_totals AS totals
    ON snaps.team = totals.team

WHERE COALESCE(snaps.defense_snaps, 0) > 0

GROUP BY
    snaps.team,
    snaps.pfr_player_id,
    snaps.player,
    snaps.position,
    totals.estimated_team_defensive_plays;


-- ------------------------------------------------------------
-- 6. Rank each team's defenders by 2025 snaps
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW player_2025_defensive_snap_summary AS

SELECT
    summary.*,

    ROW_NUMBER() OVER (
        PARTITION BY team

        ORDER BY
            defense_snaps DESC,
            player
    ) AS team_snap_rank,

    CASE
        WHEN estimated_defensive_snap_share >= 0.75
            THEN 'FULL-TIME CORE DEFENDER'

        WHEN estimated_defensive_snap_share >= 0.50
            THEN 'MAJOR ROTATION DEFENDER'

        WHEN estimated_defensive_snap_share >= 0.25
            THEN 'ROTATIONAL DEFENDER'

        ELSE 'LIMITED DEFENSIVE ROLE'
    END AS role_tier_2025

FROM player_2025_defensive_snap_summary_base AS summary;


-- ------------------------------------------------------------
-- 7. Store Washington's unique scheduled opponents
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_unique_opponents AS

SELECT
    opponent,

    MAX(
        opponent_name
    ) AS opponent_name,

    COUNT(*) AS scheduled_games

FROM commanders_schedule_2026

WHERE opponent IS NOT NULL

GROUP BY opponent;


-- ------------------------------------------------------------
-- 8. Keep each scheduled opponent's 15 highest-snap defenders
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_2025_defensive_snap_leaders AS

SELECT
    opponents.opponent,
    opponents.opponent_name,
    opponents.scheduled_games,

    defenders.pfr_player_id,
    defenders.player,
    defenders.position,
    defenders.position_group,

    defenders.games,
    defenders.defense_snaps,
    defenders.estimated_team_defensive_plays,
    defenders.estimated_defensive_snap_share,

    defenders.team_snap_rank,
    defenders.role_tier_2025

FROM commanders_2026_unique_opponents AS opponents

INNER JOIN player_2025_defensive_snap_summary AS defenders
    ON opponents.opponent = defenders.team

WHERE defenders.team_snap_rank <= 15;


-- ------------------------------------------------------------
-- 9. Import the complete NFL draft-pick dataset
--
-- The file contains all available seasons. The validation
-- query at the end will confirm that 2026 is included.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE draft_picks_all AS

SELECT
    season,

    round AS draft_round,
    pick AS overall_pick,

    team,

    gsis_id,
    pfr_player_id,
    pfr_player_name,

    position,
    category,
    side,
    college

FROM read_parquet(
    'https://github.com/nflverse/nflverse-data/releases/download/draft_picks/draft_picks.parquet'
);


-- ------------------------------------------------------------
-- 10. Standardize draft-team abbreviations
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW draft_picks_clean AS

SELECT
    season,
    draft_round,
    overall_pick,

    CASE
        WHEN team = 'GNB' THEN 'GB'
        WHEN team = 'KAN' THEN 'KC'
        WHEN team = 'LAR' THEN 'LA'
        WHEN team = 'LVR' THEN 'LV'
        WHEN team = 'NWE' THEN 'NE'
        WHEN team = 'NOR' THEN 'NO'
        WHEN team = 'SFO' THEN 'SF'
        WHEN team = 'TAM' THEN 'TB'
        ELSE team
    END AS team,

    gsis_id,
    pfr_player_id,
    pfr_player_name,

    position,
    category,
    side,
    college,

    CASE
        WHEN draft_round = 1 THEN 7.0
        WHEN draft_round = 2 THEN 4.5
        WHEN draft_round = 3 THEN 3.0
        WHEN draft_round = 4 THEN 2.0
        WHEN draft_round = 5 THEN 1.3
        WHEN draft_round = 6 THEN 0.8
        WHEN draft_round = 7 THEN 0.5
        ELSE 0.0
    END AS transparent_draft_capital_score

FROM draft_picks_all;


-- ------------------------------------------------------------
-- 11. Keep 2026 defensive picks made by scheduled opponents
--
-- Draft capital will be treated as an offseason input, not
-- automatic proof that a defense improved.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_2026_defensive_draft_picks AS

SELECT
    opponents.opponent,
    opponents.opponent_name,

    picks.draft_round,
    picks.overall_pick,

    picks.pfr_player_name AS player_name,
    picks.position,
    picks.category,
    picks.college,

    picks.transparent_draft_capital_score

FROM commanders_2026_unique_opponents AS opponents

INNER JOIN draft_picks_clean AS picks
    ON opponents.opponent = picks.team

WHERE picks.season = 2026
  AND picks.side = 'D';


-- ------------------------------------------------------------
-- 12. Summarize 2026 defensive draft investment
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_2026_defensive_draft_summary AS

SELECT
    opponents.opponent,
    opponents.opponent_name,

    COUNT(
        draft_picks.overall_pick
    ) AS defensive_draft_picks,

    SUM(
        CASE
            WHEN draft_picks.draft_round = 1 THEN 1
            ELSE 0
        END
    ) AS first_round_defensive_picks,

    SUM(
        CASE
            WHEN draft_picks.draft_round <= 3 THEN 1
            ELSE 0
        END
    ) AS top_three_round_defensive_picks,

    COALESCE(
        ROUND(
            SUM(
                draft_picks.transparent_draft_capital_score
            ),
            2
        ),
        0
    ) AS defensive_draft_capital_score

FROM commanders_2026_unique_opponents AS opponents

LEFT JOIN opponent_2026_defensive_draft_picks AS draft_picks
    ON opponents.opponent = draft_picks.opponent

GROUP BY
    opponents.opponent,
    opponents.opponent_name;


-- ------------------------------------------------------------
-- 13. Create the manual offseason adjustment table
--
-- IMPORTANT:
-- All adjustments begin at zero.
--
-- We will populate them only after verifying current rosters,
-- veteran additions and losses, coaching changes and draft
-- context through reliable sources.
--
-- Suggested eventual range:
--     individual category: approximately -0.015 to +0.015 EPA
--     total adjustment: capped later at -0.030 to +0.030 EPA
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE opponent_offseason_adjustment_inputs_2026 AS

SELECT
    DATE '2026-07-20' AS review_snapshot_date,

    opponents.opponent,
    opponents.opponent_name,
    opponents.scheduled_games,

    defense.overall_defense_rank AS historical_overall_rank,
    defense.pass_defense_rank AS historical_pass_rank,
    defense.run_defense_rank AS historical_run_rank,

    defense.weighted_overall_defensive_value
        AS historical_overall_defensive_value,

    defense.weighted_pass_defensive_value
        AS historical_pass_defensive_value,

    defense.weighted_run_defensive_value
        AS historical_run_defensive_value,

    draft_summary.defensive_draft_picks,
    draft_summary.first_round_defensive_picks,
    draft_summary.top_three_round_defensive_picks,
    draft_summary.defensive_draft_capital_score,

    NULL::DOUBLE
        AS estimated_returning_defensive_snap_share,

    0.000::DOUBLE
        AS veteran_additions_adjustment,

    0.000::DOUBLE
        AS veteran_losses_adjustment,

    0.000::DOUBLE
        AS defensive_draft_adjustment,

    0.000::DOUBLE
        AS coaching_adjustment,

    0.000::DOUBLE
        AS pass_specific_adjustment,

    0.000::DOUBLE
        AS run_specific_adjustment,

    'NOT REVIEWED'::VARCHAR
        AS adjustment_confidence,

    'PENDING'::VARCHAR
        AS review_status,

    NULL::VARCHAR
        AS review_notes,

    NULL::VARCHAR
        AS sources_checked,

    NULL::DATE
        AS reviewed_date

FROM commanders_2026_unique_opponents AS opponents

LEFT JOIN team_defense_2026_strength AS defense
    ON opponents.opponent = defense.defense_team

LEFT JOIN opponent_2026_defensive_draft_summary AS draft_summary
    ON opponents.opponent = draft_summary.opponent;


-- ------------------------------------------------------------
-- 14. Export the 2025 defensive snap-leader audit
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_2025_defensive_snap_leaders

    ORDER BY
        opponent,
        team_snap_rank
)
TO 'outputs/opponent_2025_defensive_snap_leaders.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 15. Export detailed 2026 defensive draft picks
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_2026_defensive_draft_picks

    ORDER BY
        opponent,
        overall_pick
)
TO 'outputs/opponent_2026_defensive_draft_picks.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 16. Export summarized defensive draft investment
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_2026_defensive_draft_summary

    ORDER BY
        defensive_draft_capital_score DESC,
        opponent
)
TO 'outputs/opponent_2026_defensive_draft_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 17. Export the offseason adjustment template
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_offseason_adjustment_inputs_2026

    ORDER BY opponent
)
TO 'outputs/opponent_offseason_adjustment_template.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 18. Validate the snap-count import
-- ------------------------------------------------------------

SELECT
    season,

    COUNT(
        DISTINCT game_id
    ) AS games,

    COUNT(*) AS player_game_records,

    COUNT(
        DISTINCT team
    ) AS teams

FROM snap_counts_2025_clean

GROUP BY season;


-- ------------------------------------------------------------
-- 19. Confirm each scheduled opponent has snap-count data
--
-- Expected result: zero rows
-- ------------------------------------------------------------

SELECT
    opponents.opponent,
    opponents.opponent_name

FROM commanders_2026_unique_opponents AS opponents

LEFT JOIN (
    SELECT DISTINCT
        opponent

    FROM opponent_2025_defensive_snap_leaders
) AS snap_teams
    ON opponents.opponent = snap_teams.opponent

WHERE snap_teams.opponent IS NULL

ORDER BY opponents.opponent;


-- ------------------------------------------------------------
-- 20. Show the newest draft season available
-- ------------------------------------------------------------

SELECT
    MAX(season) AS newest_draft_season_available

FROM draft_picks_all;


-- ------------------------------------------------------------
-- 21. Display the scheduled opponents' defensive draft summary
-- ------------------------------------------------------------

SELECT
    opponent,
    opponent_name,

    defensive_draft_picks,
    first_round_defensive_picks,
    top_three_round_defensive_picks,
    defensive_draft_capital_score

FROM opponent_2026_defensive_draft_summary

ORDER BY
    defensive_draft_capital_score DESC,
    opponent;


-- ------------------------------------------------------------
-- 22. Confirm that manual adjustments still equal zero
-- ------------------------------------------------------------

SELECT
    SUM(
        ABS(veteran_additions_adjustment)
        +
        ABS(veteran_losses_adjustment)
        +
        ABS(defensive_draft_adjustment)
        +
        ABS(coaching_adjustment)
        +
        ABS(pass_specific_adjustment)
        +
        ABS(run_specific_adjustment)
    ) AS total_absolute_adjustments,

    COUNT(*) AS opponents_waiting_for_review

FROM opponent_offseason_adjustment_inputs_2026

WHERE review_status = 'PENDING';