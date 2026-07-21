-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 14: Apply roster and coaching reliability adjustments
-- ============================================================


-- ------------------------------------------------------------
-- 1. Store verified 2026 defensive coaching context
--
-- coaching_reliability_factor does NOT claim that a coaching
-- change is good or bad.
--
-- It controls how strongly we should trust the team's
-- historical 2024-2025 defensive rating:
--
--     1.00 = same defensive coordinator and head coach
--     0.95 = defensive coordinator retained under new HC
--     0.90 = new defensive coordinator under same HC
--     0.85 = new defensive coordinator and new HC
--
-- A smaller factor pulls historical performance closer to
-- league average because the old defensive identity may be
-- less predictive.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE opponent_coaching_context_2026 AS

SELECT
    DATE '2026-07-20' AS coaching_snapshot_date,
    coaching.*

FROM (
    VALUES

        (
            'ARI',
            'Arizona Cardinals',
            'Nick Rallis',
            'RETAINED',
            'NEW HEAD COACH',
            'DC RETAINED / NEW HC',
            0.95,
            'Nick Rallis retained as defensive coordinator under new head coach Mike LaFleur.',
            'Arizona Cardinals official coaching announcement'
        ),

        (
            'ATL',
            'Atlanta Falcons',
            'Jeff Ulbrich',
            'RETAINED',
            'NEW HEAD COACH',
            'DC RETAINED / NEW HC',
            0.95,
            'Jeff Ulbrich retained as defensive coordinator under new head coach Kevin Stefanski.',
            'Atlanta Falcons official coaching announcement'
        ),

        (
            'CIN',
            'Cincinnati Bengals',
            'Al Golden',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Al Golden returns for his second season as defensive coordinator.',
            'Cincinnati Bengals official coaching roster'
        ),

        (
            'DAL',
            'Dallas Cowboys',
            'Christian Parker',
            'NEW',
            'SAME HEAD COACH',
            'NEW DC / SAME HC',
            0.90,
            'Christian Parker replaced Matt Eberflus as defensive coordinator.',
            'Dallas Cowboys official coaching announcement'
        ),

        (
            'HOU',
            'Houston Texans',
            'Matt Burke',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Matt Burke returns as defensive coordinator.',
            'Houston Texans official coaching roster'
        ),

        (
            'IND',
            'Indianapolis Colts',
            'Lou Anarumo',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Lou Anarumo returns as defensive coordinator.',
            'Indianapolis Colts official coaching roster'
        ),

        (
            'JAX',
            'Jacksonville Jaguars',
            'Anthony Campanile',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Anthony Campanile returns for his second season as defensive coordinator.',
            'Jacksonville Jaguars official coaching announcement'
        ),

        (
            'LA',
            'Los Angeles Rams',
            'Chris Shula',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Chris Shula returns for his third season as defensive coordinator.',
            'Los Angeles Rams official coaching roster'
        ),

        (
            'MIN',
            'Minnesota Vikings',
            'Brian Flores',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Brian Flores returns after signing a contract extension.',
            'Minnesota Vikings official coaching announcement'
        ),

        (
            'NYG',
            'New York Giants',
            'Dennard Wilson',
            'NEW',
            'NEW HEAD COACH',
            'NEW DC / NEW HC',
            0.85,
            'Dennard Wilson joined new head coach John Harbaugh as defensive coordinator.',
            'New York Giants official coaching announcement'
        ),

        (
            'PHI',
            'Philadelphia Eagles',
            'Vic Fangio',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Vic Fangio returns for his third season as defensive coordinator.',
            'Philadelphia Eagles official coaching roster'
        ),

        (
            'SEA',
            'Seattle Seahawks',
            'Aden Durde',
            'RETAINED',
            'SAME HEAD COACH',
            'COACHING CONTINUITY',
            1.00,
            'Aden Durde returns as defensive coordinator.',
            'Seattle Seahawks official coaching announcement'
        ),

        (
            'SF',
            'San Francisco 49ers',
            'Raheem Morris',
            'NEW',
            'SAME HEAD COACH',
            'NEW DC / SAME HC',
            0.90,
            'Raheem Morris replaced Robert Saleh as defensive coordinator.',
            'San Francisco 49ers official coaching announcement'
        ),

        (
            'TEN',
            'Tennessee Titans',
            'Gus Bradley',
            'NEW',
            'NEW HEAD COACH',
            'NEW DC / NEW HC',
            0.85,
            'Gus Bradley joined new head coach Robert Saleh as defensive coordinator.',
            'Tennessee Titans official coaching announcement'
        )

) AS coaching (
    opponent,
    opponent_name,
    defensive_coordinator,
    defensive_coordinator_status,
    head_coach_status,
    coaching_change_category,
    coaching_reliability_factor,
    coaching_notes,
    coaching_source
);


-- ------------------------------------------------------------
-- 2. Store the reliability-model assumptions
--
-- This layer is a transparent heuristic, not a backtested
-- estimate of the exact effect of coaching or roster turnover.
--
-- The historical season weighting itself WAS backtested.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE offseason_reliability_model_metadata AS

SELECT *

FROM (
    VALUES

        (
            'ROSTER RELIABILITY',
            '0.70 + (0.30 * returning defensive snap share)',
            'Historical ratings retain a 70% floor and receive more weight when more of the prior defense returns.',
            FALSE
        ),

        (
            'COACHING RELIABILITY',
            '1.00 continuity; 0.95 retained DC/new HC; 0.90 new DC/same HC; 0.85 new DC/new HC',
            'A coaching change reduces confidence in the prior defensive identity without assuming the change is positive or negative.',
            FALSE
        ),

        (
            'COMBINED RELIABILITY',
            'roster reliability multiplied by coaching reliability',
            'The combined factor shrinks historical defensive value toward league average when the current defense differs from the historical unit.',
            FALSE
        ),

        (
            'HISTORICAL SEASON WEIGHTS',
            '2024 = 35%; 2025 = 65%',
            'These weights were selected through the 2023-2025 defensive backtest.',
            TRUE
        )

) AS metadata (
    model_component,
    formula,
    rationale,
    was_backtested
);


-- ------------------------------------------------------------
-- 3. Keep only veteran additions with meaningful 2025 roles
--
-- The full offseason roster produced hundreds of rows because
-- NFL offseason rosters contain camp and developmental players.
--
-- A significant veteran addition must have:
--     at least 300 defensive snaps in 2025
--     OR at least a 30% defensive snap share
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW significant_veteran_defensive_additions_2026 AS

SELECT
    *

FROM opponent_veteran_defensive_additions_2026

WHERE previous_team IS NOT NULL

  AND (
        COALESCE(
            previous_team_defense_snaps,
            0
        ) >= 300

        OR

        COALESCE(
            previous_team_snap_share,
            0
        ) >= 0.30
      );


-- ------------------------------------------------------------
-- 4. Identify the most meaningful 2025 departures
--
-- All departed top-15 defenders remain available for review.
-- This view marks departures as high, medium or lower priority.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW significant_departed_defenders_2026 AS

SELECT
    departures.*,

    CASE
        WHEN
            team_snap_rank <= 5
            OR defense_snaps >= 750
            OR role_tier_2025 = 'FULL-TIME CORE DEFENDER'
            THEN 'HIGH'

        WHEN
            team_snap_rank <= 10
            OR defense_snaps >= 500
            OR role_tier_2025 = 'MAJOR ROTATION DEFENDER'
            THEN 'MEDIUM'

        ELSE 'LOW'
    END AS review_priority

FROM opponent_departed_defenders_2026 AS departures;


-- ------------------------------------------------------------
-- 5. Assign review priority to meaningful veteran additions
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW significant_veteran_additions_prioritized_2026 AS

SELECT
    additions.*,

    CASE
        WHEN
            previous_team_defense_snaps >= 750
            OR previous_role_tier = 'FULL-TIME CORE DEFENDER'
            THEN 'HIGH'

        WHEN
            previous_team_defense_snaps >= 500
            OR previous_role_tier = 'MAJOR ROTATION DEFENDER'
            THEN 'MEDIUM'

        ELSE 'LOW'
    END AS review_priority

FROM significant_veteran_defensive_additions_2026 AS additions;


-- ------------------------------------------------------------
-- 6. Summarize significant offseason personnel movement
--
-- Incoming snap volume is not treated as proof of player
-- quality. It is used only as descriptive roster context.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_personnel_significance_summary_2026 AS

WITH departure_summary AS (

    SELECT
        opponent,

        COUNT(*) AS departed_top_15_defenders,

        SUM(
            CASE
                WHEN review_priority = 'HIGH' THEN 1
                ELSE 0
            END
        ) AS high_priority_departures,

        SUM(
            CASE
                WHEN review_priority = 'MEDIUM' THEN 1
                ELSE 0
            END
        ) AS medium_priority_departures,

        SUM(
            COALESCE(
                defense_snaps,
                0
            )
        ) AS departed_2025_defensive_snaps

    FROM significant_departed_defenders_2026

    GROUP BY opponent
),

addition_summary AS (

    SELECT
        opponent,

        COUNT(*) AS significant_veteran_additions,

        SUM(
            CASE
                WHEN review_priority = 'HIGH' THEN 1
                ELSE 0
            END
        ) AS high_priority_veteran_additions,

        SUM(
            CASE
                WHEN review_priority = 'MEDIUM' THEN 1
                ELSE 0
            END
        ) AS medium_priority_veteran_additions,

        SUM(
            COALESCE(
                previous_team_defense_snaps,
                0
            )
        ) AS incoming_2025_defensive_snaps

    FROM significant_veteran_additions_prioritized_2026

    GROUP BY opponent
)

SELECT
    opponents.opponent,
    opponents.opponent_name,

    COALESCE(
        departures.departed_top_15_defenders,
        0
    ) AS departed_top_15_defenders,

    COALESCE(
        departures.high_priority_departures,
        0
    ) AS high_priority_departures,

    COALESCE(
        departures.medium_priority_departures,
        0
    ) AS medium_priority_departures,

    COALESCE(
        departures.departed_2025_defensive_snaps,
        0
    ) AS departed_2025_defensive_snaps,

    COALESCE(
        additions.significant_veteran_additions,
        0
    ) AS significant_veteran_additions,

    COALESCE(
        additions.high_priority_veteran_additions,
        0
    ) AS high_priority_veteran_additions,

    COALESCE(
        additions.medium_priority_veteran_additions,
        0
    ) AS medium_priority_veteran_additions,

    COALESCE(
        additions.incoming_2025_defensive_snaps,
        0
    ) AS incoming_2025_defensive_snaps,

    draft_summary.defensive_draft_picks,
    draft_summary.first_round_defensive_picks,
    draft_summary.top_three_round_defensive_picks,
    draft_summary.defensive_draft_capital_score

FROM commanders_2026_unique_opponents AS opponents

LEFT JOIN departure_summary AS departures
    ON opponents.opponent = departures.opponent

LEFT JOIN addition_summary AS additions
    ON opponents.opponent = additions.opponent

LEFT JOIN opponent_2026_defensive_draft_summary AS draft_summary
    ON opponents.opponent = draft_summary.opponent;


-- ------------------------------------------------------------
-- 7. Calculate roster reliability
--
-- Example:
--     80% returning snap share
--     0.70 + (0.30 * 0.80)
--     roster reliability = 0.94
--
-- Historical value is therefore preserved heavily when a
-- large portion of the defense returns.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_roster_reliability_2026 AS

SELECT
    continuity.*,

    ROUND(
        0.70
        +
        (
            0.30
            *
            COALESCE(
                returning_defensive_snap_share,
                0.50
            )
        ),
        3
    ) AS roster_reliability_factor

FROM opponent_defensive_roster_continuity_2026 AS continuity;


-- ------------------------------------------------------------
-- 8. Combine historical ratings, roster continuity and
--    coaching continuity
--
-- Positive defensive value means the defense performed better
-- than league expectation.
--
-- Multiplying by a reliability factor below 1.00 shrinks the
-- rating toward zero, which represents league average.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_defense_reliability_adjusted_base_2026 AS

SELECT
    historical.opponent,
    historical.opponent_name,

    historical.historical_overall_rank,
    historical.historical_pass_rank,
    historical.historical_run_rank,

    historical.historical_overall_defensive_value,
    historical.historical_pass_defensive_value,
    historical.historical_run_defensive_value,

    roster.returning_defensive_snap_share,
    roster.returning_top_15_defenders,
    roster.departed_top_15_defenders,
    roster.returning_core_defenders,
    roster.departed_core_defenders,
    roster.continuity_label,
    roster.roster_reliability_factor,

    coaching.defensive_coordinator,
    coaching.defensive_coordinator_status,
    coaching.head_coach_status,
    coaching.coaching_change_category,
    coaching.coaching_reliability_factor,
    coaching.coaching_notes,

    ROUND(
        roster.roster_reliability_factor
        *
        coaching.coaching_reliability_factor,
        3
    ) AS combined_reliability_factor,

    ROUND(
        historical.historical_overall_defensive_value
        *
        roster.roster_reliability_factor
        *
        coaching.coaching_reliability_factor,
        4
    ) AS reliability_adjusted_overall_defensive_value,

    ROUND(
        historical.historical_pass_defensive_value
        *
        roster.roster_reliability_factor
        *
        coaching.coaching_reliability_factor,
        4
    ) AS reliability_adjusted_pass_defensive_value,

    ROUND(
        historical.historical_run_defensive_value
        *
        roster.roster_reliability_factor
        *
        coaching.coaching_reliability_factor,
        4
    ) AS reliability_adjusted_run_defensive_value,

    personnel.departed_top_15_defenders
        AS personnel_departures,

    personnel.high_priority_departures,
    personnel.medium_priority_departures,
    personnel.departed_2025_defensive_snaps,

    personnel.significant_veteran_additions,
    personnel.high_priority_veteran_additions,
    personnel.medium_priority_veteran_additions,
    personnel.incoming_2025_defensive_snaps,

    personnel.defensive_draft_picks,
    personnel.first_round_defensive_picks,
    personnel.top_three_round_defensive_picks,
    personnel.defensive_draft_capital_score,

    CASE
        WHEN
            personnel.incoming_2025_defensive_snaps
            -
            personnel.departed_2025_defensive_snaps
            >= 1500
            THEN 'MORE INCOMING VETERAN SNAP EXPERIENCE'

        WHEN
            personnel.departed_2025_defensive_snaps
            -
            personnel.incoming_2025_defensive_snaps
            >= 1500
            THEN 'MORE DEPARTED SNAP EXPERIENCE'

        ELSE 'SIMILAR INCOMING AND DEPARTED SNAP VOLUME'
    END AS personnel_experience_context

FROM opponent_offseason_adjustment_inputs_2026 AS historical

INNER JOIN opponent_roster_reliability_2026 AS roster
    ON historical.opponent = roster.opponent

INNER JOIN opponent_coaching_context_2026 AS coaching
    ON historical.opponent = coaching.opponent

LEFT JOIN opponent_personnel_significance_summary_2026 AS personnel
    ON historical.opponent = personnel.opponent;


-- ------------------------------------------------------------
-- 9. Rank the 14 scheduled opponents after reliability
--    adjustment
--
-- These ranks are relative only to Washington's scheduled
-- opponents, not all 32 NFL teams.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_defense_reliability_adjusted_ranked_2026 AS

SELECT
    adjusted.*,

    RANK() OVER (
        ORDER BY
            reliability_adjusted_overall_defensive_value DESC
    ) AS adjusted_rank_among_scheduled_opponents,

    RANK() OVER (
        ORDER BY
            reliability_adjusted_pass_defensive_value DESC
    ) AS adjusted_pass_rank_among_scheduled_opponents,

    RANK() OVER (
        ORDER BY
            reliability_adjusted_run_defensive_value DESC
    ) AS adjusted_run_rank_among_scheduled_opponents,

    ROUND(
        PERCENT_RANK() OVER (
            ORDER BY
                reliability_adjusted_overall_defensive_value
        ),
        3
    ) AS adjusted_overall_schedule_percentile,

    ROUND(
        PERCENT_RANK() OVER (
            ORDER BY
                reliability_adjusted_pass_defensive_value
        ),
        3
    ) AS adjusted_pass_schedule_percentile,

    ROUND(
        PERCENT_RANK() OVER (
            ORDER BY
                reliability_adjusted_run_defensive_value
        ),
        3
    ) AS adjusted_run_schedule_percentile

FROM opponent_defense_reliability_adjusted_base_2026 AS adjusted;


-- ------------------------------------------------------------
-- 10. Add readable schedule-relative difficulty labels
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_defense_reliability_adjusted_2026 AS

SELECT
    ranked.*,

    CASE
        WHEN adjusted_overall_schedule_percentile >= 0.80
            THEN 'VERY DIFFICULT'

        WHEN adjusted_overall_schedule_percentile >= 0.60
            THEN 'DIFFICULT'

        WHEN adjusted_overall_schedule_percentile > 0.40
            THEN 'AVERAGE'

        WHEN adjusted_overall_schedule_percentile > 0.20
            THEN 'EASY'

        ELSE 'VERY EASY'
    END AS adjusted_overall_difficulty_label,

    CASE
        WHEN adjusted_pass_schedule_percentile >= 0.80
            THEN 'VERY DIFFICULT'

        WHEN adjusted_pass_schedule_percentile >= 0.60
            THEN 'DIFFICULT'

        WHEN adjusted_pass_schedule_percentile > 0.40
            THEN 'AVERAGE'

        WHEN adjusted_pass_schedule_percentile > 0.20
            THEN 'EASY'

        ELSE 'VERY EASY'
    END AS adjusted_pass_difficulty_label,

    CASE
        WHEN adjusted_run_schedule_percentile >= 0.80
            THEN 'VERY DIFFICULT'

        WHEN adjusted_run_schedule_percentile >= 0.60
            THEN 'DIFFICULT'

        WHEN adjusted_run_schedule_percentile > 0.40
            THEN 'AVERAGE'

        WHEN adjusted_run_schedule_percentile > 0.20
            THEN 'EASY'

        ELSE 'VERY EASY'
    END AS adjusted_run_difficulty_label

FROM opponent_defense_reliability_adjusted_ranked_2026 AS ranked;


-- ------------------------------------------------------------
-- 11. Join adjusted opponent ratings to each scheduled game
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_schedule_reliability_adjusted AS

SELECT
    schedule.schedule_snapshot_date,
    schedule.week,
    schedule.game_date,
    schedule.date_status,

    schedule.opponent,
    schedule.opponent_name,

    schedule.site_type,
    schedule.venue,
    schedule.kickoff_time,
    schedule.international_game,
    schedule.divisional_game,

    adjusted.historical_overall_rank,
    adjusted.historical_pass_rank,
    adjusted.historical_run_rank,

    adjusted.historical_overall_defensive_value,
    adjusted.historical_pass_defensive_value,
    adjusted.historical_run_defensive_value,

    adjusted.returning_defensive_snap_share,
    adjusted.continuity_label,

    adjusted.defensive_coordinator,
    adjusted.coaching_change_category,

    adjusted.roster_reliability_factor,
    adjusted.coaching_reliability_factor,
    adjusted.combined_reliability_factor,

    adjusted.reliability_adjusted_overall_defensive_value,
    adjusted.reliability_adjusted_pass_defensive_value,
    adjusted.reliability_adjusted_run_defensive_value,

    adjusted.adjusted_rank_among_scheduled_opponents,
    adjusted.adjusted_pass_rank_among_scheduled_opponents,
    adjusted.adjusted_run_rank_among_scheduled_opponents,

    adjusted.adjusted_overall_schedule_percentile,
    adjusted.adjusted_pass_schedule_percentile,
    adjusted.adjusted_run_schedule_percentile,

    adjusted.adjusted_overall_difficulty_label,
    adjusted.adjusted_pass_difficulty_label,
    adjusted.adjusted_run_difficulty_label,

    adjusted.high_priority_departures,
    adjusted.high_priority_veteran_additions,
    adjusted.top_three_round_defensive_picks,
    adjusted.defensive_draft_capital_score,
    adjusted.personnel_experience_context,

    CASE
        WHEN schedule.opponent IS NULL
            THEN 'BYE'

        WHEN adjusted.opponent IS NULL
            THEN 'MISSING ADJUSTED PROFILE'

        ELSE 'MATCHED'
    END AS adjusted_profile_match_status

FROM commanders_schedule_2026 AS schedule

LEFT JOIN opponent_defense_reliability_adjusted_2026 AS adjusted
    ON schedule.opponent = adjusted.opponent;


-- ------------------------------------------------------------
-- 12. Create a consolidated personnel-review shortlist
--
-- This file is designed for manual verification and eventual
-- conservative player-specific adjustments.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_personnel_review_shortlist_2026 AS


-- ============================================================
-- Departures
-- ============================================================

SELECT
    departures.opponent,
    departures.opponent_name,

    'DEPARTURE' AS change_type,

    departures.player AS player_name,
    departures.position,
    departures.position_group,

    departures.opponent AS previous_team,
    NULL::VARCHAR AS current_team,

    departures.defense_snaps
        AS previous_2025_defensive_snaps,

    departures.estimated_defensive_snap_share
        AS previous_2025_snap_share,

    departures.role_tier_2025
        AS previous_role,

    NULL::INTEGER AS draft_round,
    NULL::INTEGER AS overall_pick,
    NULL::VARCHAR AS college,

    departures.review_priority,

    'Top-15 2025 defender no longer listed on the current team roster.'
        AS review_reason

FROM significant_departed_defenders_2026 AS departures


UNION ALL


-- ============================================================
-- Significant veteran additions
-- ============================================================

SELECT
    additions.opponent,
    additions.opponent_name,

    'VETERAN ADDITION' AS change_type,

    additions.player_name,
    additions.position,
    additions.position_group,

    additions.previous_team,
    additions.opponent AS current_team,

    additions.previous_team_defense_snaps
        AS previous_2025_defensive_snaps,

    additions.previous_team_snap_share
        AS previous_2025_snap_share,

    additions.previous_role_tier
        AS previous_role,

    NULL::INTEGER AS draft_round,
    NULL::INTEGER AS overall_pick,
    NULL::VARCHAR AS college,

    additions.review_priority,

    'Veteran addition with at least 300 defensive snaps or 30% snap share in 2025.'
        AS review_reason

FROM significant_veteran_additions_prioritized_2026 AS additions


UNION ALL


-- ============================================================
-- Defensive draft picks from the first three rounds
-- ============================================================

SELECT
    draft_picks.opponent,
    draft_picks.opponent_name,

    'DEFENSIVE DRAFT PICK' AS change_type,

    draft_picks.player_name,
    draft_picks.position,

    CASE
        WHEN draft_picks.position IN (
            'DE',
            'DT',
            'NT',
            'DL',
            'EDGE'
        )
            THEN 'DEFENSIVE FRONT'

        WHEN draft_picks.position IN (
            'LB',
            'ILB',
            'OLB',
            'MLB'
        )
            THEN 'LINEBACKER'

        WHEN draft_picks.position IN (
            'CB',
            'DB',
            'S',
            'FS',
            'SS',
            'SAF'
        )
            THEN 'SECONDARY'

        ELSE 'OTHER DEFENSE'
    END AS position_group,

    NULL::VARCHAR AS previous_team,
    draft_picks.opponent AS current_team,

    NULL::DOUBLE AS previous_2025_defensive_snaps,
    NULL::DOUBLE AS previous_2025_snap_share,
    'ROOKIE' AS previous_role,

    CAST(
        draft_picks.draft_round AS INTEGER
    ) AS draft_round,

    CAST(
        draft_picks.overall_pick AS INTEGER
    ) AS overall_pick,

    draft_picks.college,

    CASE
        WHEN draft_picks.draft_round = 1
            THEN 'HIGH'

        WHEN draft_picks.draft_round = 2
            THEN 'MEDIUM'

        ELSE 'LOW'
    END AS review_priority,

    'Defensive player selected during the first three rounds of the 2026 draft.'
        AS review_reason

FROM opponent_2026_defensive_draft_picks AS draft_picks

WHERE draft_picks.draft_round <= 3;


-- ------------------------------------------------------------
-- 13. Export verified coaching context
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_coaching_context_2026

    ORDER BY opponent
)
TO 'outputs/opponent_coaching_context_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 14. Export model assumptions
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM offseason_reliability_model_metadata
)
TO 'outputs/offseason_reliability_model_metadata.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 15. Export the significant veteran-addition list
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM significant_veteran_additions_prioritized_2026

    ORDER BY
        opponent,

        CASE review_priority
            WHEN 'HIGH' THEN 1
            WHEN 'MEDIUM' THEN 2
            ELSE 3
        END,

        previous_team_defense_snaps DESC,
        player_name
)
TO 'outputs/significant_veteran_defensive_additions_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 16. Export the complete personnel-review shortlist
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_personnel_review_shortlist_2026

    ORDER BY
        opponent,

        CASE review_priority
            WHEN 'HIGH' THEN 1
            WHEN 'MEDIUM' THEN 2
            ELSE 3
        END,

        change_type,
        player_name
)
TO 'outputs/opponent_personnel_review_shortlist_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 17. Export the reliability-adjusted opponent ratings
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_defense_reliability_adjusted_2026

    ORDER BY
        adjusted_rank_among_scheduled_opponents,
        opponent
)
TO 'outputs/opponent_defense_reliability_adjusted_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 18. Export the adjusted week-by-week schedule
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM commanders_2026_schedule_reliability_adjusted

    ORDER BY week
)
TO 'outputs/commanders_2026_schedule_reliability_adjusted.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 19. Validate that all 14 opponents have coaching context
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS coaching_rows,
    COUNT(
        DISTINCT opponent
    ) AS opponents

FROM opponent_coaching_context_2026;


-- ------------------------------------------------------------
-- 20. Display the opponents with major coaching changes
-- ------------------------------------------------------------

SELECT
    opponent,
    opponent_name,
    defensive_coordinator,
    coaching_change_category,
    coaching_reliability_factor,
    coaching_notes

FROM opponent_coaching_context_2026

WHERE coaching_reliability_factor < 1.00

ORDER BY
    coaching_reliability_factor,
    opponent;


-- ------------------------------------------------------------
-- 21. Validate the significant-addition filter
--
-- The original table contains the full offseason roster.
-- The second count should be substantially smaller.
-- ------------------------------------------------------------

SELECT
    (
        SELECT COUNT(*)
        FROM opponent_veteran_defensive_additions_2026
    ) AS all_new_defender_rows,

    (
        SELECT COUNT(*)
        FROM significant_veteran_defensive_additions_2026
    ) AS significant_veteran_additions;


-- ------------------------------------------------------------
-- 22. Display the adjusted opponent rankings
-- ------------------------------------------------------------

SELECT
    adjusted_rank_among_scheduled_opponents,
    opponent,
    opponent_name,

    historical_overall_rank,

    returning_defensive_snap_share,
    continuity_label,

    defensive_coordinator,
    coaching_change_category,

    roster_reliability_factor,
    coaching_reliability_factor,
    combined_reliability_factor,

    historical_overall_defensive_value,
    reliability_adjusted_overall_defensive_value,

    adjusted_overall_difficulty_label

FROM opponent_defense_reliability_adjusted_2026

ORDER BY
    adjusted_rank_among_scheduled_opponents,
    opponent;


-- ------------------------------------------------------------
-- 23. Confirm every scheduled game received an adjusted
--     profile
--
-- Expected result: zero rows
-- ------------------------------------------------------------

SELECT
    week,
    opponent,
    opponent_name,
    adjusted_profile_match_status

FROM commanders_2026_schedule_reliability_adjusted

WHERE adjusted_profile_match_status
    = 'MISSING ADJUSTED PROFILE'

ORDER BY week;


-- ------------------------------------------------------------
-- 24. Display the highest-priority personnel review items
-- ------------------------------------------------------------

SELECT
    opponent,
    opponent_name,
    change_type,
    player_name,
    position,

    previous_team,
    current_team,

    previous_2025_defensive_snaps,
    previous_role,

    draft_round,
    overall_pick,

    review_priority

FROM opponent_personnel_review_shortlist_2026

WHERE review_priority = 'HIGH'

ORDER BY
    opponent,
    change_type,
    player_name;