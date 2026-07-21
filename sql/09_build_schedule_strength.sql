-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 9: Build 2026 schedule and opponent defensive strength
-- ============================================================


-- ------------------------------------------------------------
-- 1. Store Washington's official 2026 regular-season schedule
--
-- Weeks 16-18 do not yet have exact dates and/or times.
-- Week 4 is Washington's designated London game.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE commanders_schedule_2026 AS

SELECT
    DATE '2026-07-20' AS schedule_snapshot_date,
    schedule.*

FROM (
    VALUES

        (
            1,
            DATE '2026-09-13',
            'CONFIRMED',
            'PHI',
            'Philadelphia Eagles',
            'AWAY',
            'Lincoln Financial Field',
            '4:25 PM ET',
            FALSE,
            TRUE
        ),

        (
            2,
            DATE '2026-09-20',
            'CONFIRMED',
            'DAL',
            'Dallas Cowboys',
            'AWAY',
            'AT&T Stadium',
            '4:25 PM ET',
            FALSE,
            TRUE
        ),

        (
            3,
            DATE '2026-09-27',
            'CONFIRMED',
            'SEA',
            'Seattle Seahawks',
            'HOME',
            'Northwest Stadium',
            '1:00 PM ET',
            FALSE,
            FALSE
        ),

        (
            4,
            DATE '2026-10-04',
            'CONFIRMED',
            'IND',
            'Indianapolis Colts',
            'NEUTRAL',
            'Tottenham Hotspur Stadium',
            '9:30 AM ET',
            TRUE,
            FALSE
        ),

        (
            5,
            DATE '2026-10-11',
            'CONFIRMED',
            'NYG',
            'New York Giants',
            'HOME',
            'Northwest Stadium',
            '1:00 PM ET',
            FALSE,
            TRUE
        ),

        (
            6,
            DATE '2026-10-19',
            'CONFIRMED',
            'SF',
            'San Francisco 49ers',
            'AWAY',
            'Levi''s Stadium',
            '8:15 PM ET',
            FALSE,
            FALSE
        ),

        (
            7,
            NULL::DATE,
            'BYE',
            NULL::VARCHAR,
            'Bye Week',
            'BYE',
            NULL::VARCHAR,
            NULL::VARCHAR,
            FALSE,
            FALSE
        ),

        (
            8,
            DATE '2026-11-01',
            'CONFIRMED',
            'PHI',
            'Philadelphia Eagles',
            'HOME',
            'Northwest Stadium',
            '8:20 PM ET',
            FALSE,
            TRUE
        ),

        (
            9,
            DATE '2026-11-08',
            'CONFIRMED',
            'LA',
            'Los Angeles Rams',
            'HOME',
            'Northwest Stadium',
            '1:00 PM ET',
            FALSE,
            FALSE
        ),

        (
            10,
            DATE '2026-11-12',
            'CONFIRMED',
            'NYG',
            'New York Giants',
            'AWAY',
            'MetLife Stadium',
            '8:15 PM ET',
            FALSE,
            TRUE
        ),

        (
            11,
            DATE '2026-11-23',
            'CONFIRMED',
            'CIN',
            'Cincinnati Bengals',
            'HOME',
            'Northwest Stadium',
            '8:15 PM ET',
            FALSE,
            FALSE
        ),

        (
            12,
            DATE '2026-11-29',
            'CONFIRMED',
            'ARI',
            'Arizona Cardinals',
            'AWAY',
            'State Farm Stadium',
            '4:25 PM ET',
            FALSE,
            FALSE
        ),

        (
            13,
            DATE '2026-12-06',
            'CONFIRMED',
            'TEN',
            'Tennessee Titans',
            'AWAY',
            'Nissan Stadium',
            '1:00 PM ET',
            FALSE,
            FALSE
        ),

        (
            14,
            DATE '2026-12-13',
            'CONFIRMED',
            'HOU',
            'Houston Texans',
            'HOME',
            'Northwest Stadium',
            '1:00 PM ET',
            FALSE,
            FALSE
        ),

        (
            15,
            DATE '2026-12-20',
            'CONFIRMED',
            'ATL',
            'Atlanta Falcons',
            'HOME',
            'Northwest Stadium',
            '1:00 PM ET',
            FALSE,
            FALSE
        ),

        (
            16,
            NULL::DATE,
            'DECEMBER 26 OR 27',
            'MIN',
            'Minnesota Vikings',
            'AWAY',
            'U.S. Bank Stadium',
            'TBD',
            FALSE,
            FALSE
        ),

        (
            17,
            NULL::DATE,
            'JANUARY 2 OR 3, 2027',
            'JAX',
            'Jacksonville Jaguars',
            'AWAY',
            'EverBank Stadium',
            'TBD',
            FALSE,
            FALSE
        ),

        (
            18,
            NULL::DATE,
            'DATE TBD',
            'DAL',
            'Dallas Cowboys',
            'HOME',
            'Northwest Stadium',
            'TBD',
            FALSE,
            TRUE
        )

) AS schedule (
    week,
    game_date,
    date_status,
    opponent,
    opponent_name,
    site_type,
    venue,
    kickoff_time,
    international_game,
    divisional_game
);


-- ------------------------------------------------------------
-- 2. Store the historical weighting assumptions
--
-- These are initial transparent weights:
--     2025 = 70%
--     2024 = 30%
--
-- Later, we can backtest alternative weights.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE defensive_season_weights AS

SELECT *

FROM (
    VALUES
        (2024, 0.30),
        (2025, 0.70)

) AS weights (
    season,
    season_weight
);


-- ------------------------------------------------------------
-- 3. Calculate league-average results for every situation
--
-- Comparing a defense's raw EPA allowed can be misleading.
-- Defenses that face more third-and-long situations may look
-- different from defenses that face more short-yardage plays.
--
-- Therefore, each defensive play will be compared with the
-- league average from the same:
--     season
--     down
--     distance group
--     field zone
--     score situation
--     run/pass call
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_defensive_situation_baseline AS

SELECT
    season,
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call,

    COUNT(*) AS league_plays,

    AVG(epa) AS expected_epa,

    AVG(success) AS expected_success_rate,

    AVG(yards_gained) AS expected_yards

FROM analysis_plays

WHERE defense_team IS NOT NULL
  AND down BETWEEN 1 AND 4
  AND distance_group <> 'UNKNOWN'
  AND field_zone <> 'UNKNOWN'
  AND score_situation <> 'UNKNOWN'
  AND play_call IN ('PASS', 'RUN')

GROUP BY
    season,
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call;


-- ------------------------------------------------------------
-- 4. Give every defensive play a situation-adjusted value
--
-- Positive defensive_epa_value:
--     The defense performed better than league average.
--
-- Negative defensive_epa_value:
--     The defense performed worse than league average.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_play_values AS

SELECT
    plays.season,
    plays.week,
    plays.game_id,
    plays.game_date,

    plays.offense_team,
    plays.defense_team,

    plays.play_id,
    plays.down,
    plays.distance_group,
    plays.field_zone,
    plays.score_situation,
    plays.play_call,

    plays.yards_gained,
    plays.epa,
    plays.success,
    plays.sack,
    plays.touchdown,

    baseline.expected_epa,
    baseline.expected_success_rate,
    baseline.expected_yards,

    baseline.expected_epa
        - plays.epa
        AS defensive_epa_value,

    baseline.expected_success_rate
        - plays.success
        AS defensive_success_value,

    baseline.expected_yards
        - plays.yards_gained
        AS defensive_yards_value,

    CASE
        WHEN
            plays.play_call = 'PASS'
            AND COALESCE(plays.yards_gained, 0) >= 20
            THEN 1

        ELSE 0
    END AS explosive_pass_allowed,

    CASE
        WHEN
            plays.play_call = 'RUN'
            AND COALESCE(plays.yards_gained, 0) >= 10
            THEN 1

        ELSE 0
    END AS explosive_run_allowed

FROM analysis_plays AS plays

INNER JOIN league_defensive_situation_baseline AS baseline
    ON plays.season = baseline.season
    AND plays.down = baseline.down
    AND plays.distance_group = baseline.distance_group
    AND plays.field_zone = baseline.field_zone
    AND plays.score_situation = baseline.score_situation
    AND plays.play_call = baseline.play_call

WHERE plays.defense_team IS NOT NULL
  AND plays.down BETWEEN 1 AND 4
  AND plays.distance_group <> 'UNKNOWN'
  AND plays.field_zone <> 'UNKNOWN'
  AND plays.score_situation <> 'UNKNOWN'
  AND plays.play_call IN ('PASS', 'RUN');


-- ------------------------------------------------------------
-- 5. Build one defensive profile per team and season
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW team_defense_season_summary AS

SELECT
    season,
    defense_team,

    COUNT(
        DISTINCT game_id
    ) AS games,

    COUNT(*) AS defensive_plays,

    SUM(
        CASE
            WHEN play_call = 'PASS' THEN 1
            ELSE 0
        END
    ) AS pass_defensive_plays,

    SUM(
        CASE
            WHEN play_call = 'RUN' THEN 1
            ELSE 0
        END
    ) AS run_defensive_plays,

    ROUND(
        AVG(epa),
        3
    ) AS overall_epa_allowed,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS' THEN epa
                ELSE NULL
            END
        ),
        3
    ) AS pass_epa_allowed,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'RUN' THEN epa
                ELSE NULL
            END
        ),
        3
    ) AS run_epa_allowed,

    ROUND(
        AVG(defensive_epa_value),
        3
    ) AS overall_defensive_epa_value,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS'
                    THEN defensive_epa_value
                ELSE NULL
            END
        ),
        3
    ) AS pass_defensive_epa_value,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'RUN'
                    THEN defensive_epa_value
                ELSE NULL
            END
        ),
        3
    ) AS run_defensive_epa_value,

    ROUND(
        AVG(success),
        3
    ) AS overall_success_rate_allowed,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS' THEN success
                ELSE NULL
            END
        ),
        3
    ) AS pass_success_rate_allowed,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'RUN' THEN success
                ELSE NULL
            END
        ),
        3
    ) AS run_success_rate_allowed,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS'
                    THEN COALESCE(sack, 0)
                ELSE NULL
            END
        ),
        3
    ) AS sack_rate,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS'
                    THEN explosive_pass_allowed
                ELSE NULL
            END
        ),
        3
    ) AS explosive_pass_rate_allowed,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'RUN'
                    THEN explosive_run_allowed
                ELSE NULL
            END
        ),
        3
    ) AS explosive_run_rate_allowed,

    ROUND(
        AVG(touchdown),
        3
    ) AS touchdown_rate_allowed

FROM defensive_play_values

GROUP BY
    season,
    defense_team;


-- ------------------------------------------------------------
-- 6. Apply the 2024 and 2025 season weights
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW team_defense_weighted_2026_base AS

SELECT
    defense.defense_team,

    ROUND(
        SUM(
            defense.overall_defensive_epa_value
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_overall_defensive_value,

    ROUND(
        SUM(
            defense.pass_defensive_epa_value
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_pass_defensive_value,

    ROUND(
        SUM(
            defense.run_defensive_epa_value
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_run_defensive_value,

    ROUND(
        SUM(
            defense.overall_epa_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_overall_epa_allowed,

    ROUND(
        SUM(
            defense.pass_epa_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_pass_epa_allowed,

    ROUND(
        SUM(
            defense.run_epa_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_run_epa_allowed,

    ROUND(
        SUM(
            defense.pass_success_rate_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_pass_success_rate_allowed,

    ROUND(
        SUM(
            defense.run_success_rate_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_run_success_rate_allowed,

    ROUND(
        SUM(
            defense.sack_rate
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_sack_rate,

    ROUND(
        SUM(
            defense.explosive_pass_rate_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_explosive_pass_rate_allowed,

    ROUND(
        SUM(
            defense.explosive_run_rate_allowed
            * weights.season_weight
        )
        /
        NULLIF(
            SUM(weights.season_weight),
            0
        ),
        4
    ) AS weighted_explosive_run_rate_allowed,

    COUNT(
        DISTINCT defense.season
    ) AS seasons_included,

    SUM(
        defense.defensive_plays
    ) AS total_defensive_plays

FROM team_defense_season_summary AS defense

INNER JOIN defensive_season_weights AS weights
    ON defense.season = weights.season

GROUP BY
    defense.defense_team;


-- ------------------------------------------------------------
-- 7. Rank every defense
--
-- A larger positive defensive value represents a more
-- difficult defense because it prevented more EPA relative
-- to the league expectation for the same situations.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW team_defense_2026_strength_ranked AS

SELECT
    defense.*,

    RANK() OVER (
        ORDER BY
            weighted_overall_defensive_value DESC
    ) AS overall_defense_rank,

    RANK() OVER (
        ORDER BY
            weighted_pass_defensive_value DESC
    ) AS pass_defense_rank,

    RANK() OVER (
        ORDER BY
            weighted_run_defensive_value DESC
    ) AS run_defense_rank,

    ROUND(
        PERCENT_RANK() OVER (
            ORDER BY
                weighted_overall_defensive_value
        ),
        3
    ) AS overall_difficulty_percentile,

    ROUND(
        PERCENT_RANK() OVER (
            ORDER BY
                weighted_pass_defensive_value
        ),
        3
    ) AS pass_difficulty_percentile,

    ROUND(
        PERCENT_RANK() OVER (
            ORDER BY
                weighted_run_defensive_value
        ),
        3
    ) AS run_difficulty_percentile

FROM team_defense_weighted_2026_base AS defense;


-- ------------------------------------------------------------
-- 8. Add readable difficulty labels
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW team_defense_2026_strength AS

SELECT
    defense.*,

    CASE
        WHEN overall_difficulty_percentile >= 0.80
            THEN 'VERY DIFFICULT'

        WHEN overall_difficulty_percentile >= 0.60
            THEN 'DIFFICULT'

        WHEN overall_difficulty_percentile > 0.40
            THEN 'AVERAGE'

        WHEN overall_difficulty_percentile > 0.20
            THEN 'EASY'

        ELSE 'VERY EASY'
    END AS overall_difficulty_label,

    CASE
        WHEN pass_difficulty_percentile >= 0.80
            THEN 'VERY DIFFICULT'

        WHEN pass_difficulty_percentile >= 0.60
            THEN 'DIFFICULT'

        WHEN pass_difficulty_percentile > 0.40
            THEN 'AVERAGE'

        WHEN pass_difficulty_percentile > 0.20
            THEN 'EASY'

        ELSE 'VERY EASY'
    END AS pass_difficulty_label,

    CASE
        WHEN run_difficulty_percentile >= 0.80
            THEN 'VERY DIFFICULT'

        WHEN run_difficulty_percentile >= 0.60
            THEN 'DIFFICULT'

        WHEN run_difficulty_percentile > 0.40
            THEN 'AVERAGE'

        WHEN run_difficulty_percentile > 0.20
            THEN 'EASY'

        ELSE 'VERY EASY'
    END AS run_difficulty_label

FROM team_defense_2026_strength_ranked AS defense;


-- ------------------------------------------------------------
-- 9. Join opponent defensive strength to Washington's schedule
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_schedule_strength AS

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

    defense.overall_defense_rank,
    defense.pass_defense_rank,
    defense.run_defense_rank,

    defense.weighted_overall_defensive_value,
    defense.weighted_pass_defensive_value,
    defense.weighted_run_defensive_value,

    defense.weighted_overall_epa_allowed,
    defense.weighted_pass_epa_allowed,
    defense.weighted_run_epa_allowed,

    defense.weighted_pass_success_rate_allowed,
    defense.weighted_run_success_rate_allowed,

    defense.weighted_sack_rate,
    defense.weighted_explosive_pass_rate_allowed,
    defense.weighted_explosive_run_rate_allowed,

    defense.overall_difficulty_percentile,
    defense.pass_difficulty_percentile,
    defense.run_difficulty_percentile,

    defense.overall_difficulty_label,
    defense.pass_difficulty_label,
    defense.run_difficulty_label,

    CASE
        WHEN schedule.opponent IS NULL
            THEN 'BYE'

        WHEN defense.defense_team IS NULL
            THEN 'MISSING DEFENSIVE PROFILE'

        ELSE 'MATCHED'
    END AS profile_match_status

FROM commanders_schedule_2026 AS schedule

LEFT JOIN team_defense_2026_strength AS defense
    ON schedule.opponent = defense.defense_team;


-- ------------------------------------------------------------
-- 10. Build Washington's complete schedule summary
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_schedule_summary AS

SELECT
    COUNT(*) AS scheduled_games,

    COUNT(
        DISTINCT opponent
    ) AS unique_opponents,

    ROUND(
        AVG(overall_difficulty_percentile),
        3
    ) AS average_overall_difficulty_percentile,

    ROUND(
        AVG(pass_difficulty_percentile),
        3
    ) AS average_pass_difficulty_percentile,

    ROUND(
        AVG(run_difficulty_percentile),
        3
    ) AS average_run_difficulty_percentile,

    ROUND(
        AVG(weighted_overall_defensive_value),
        4
    ) AS average_opponent_defensive_value,

    ROUND(
        AVG(weighted_pass_defensive_value),
        4
    ) AS average_opponent_pass_defensive_value,

    ROUND(
        AVG(weighted_run_defensive_value),
        4
    ) AS average_opponent_run_defensive_value,

    SUM(
        CASE
            WHEN overall_difficulty_label = 'VERY DIFFICULT'
                THEN 1
            ELSE 0
        END
    ) AS very_difficult_games,

    SUM(
        CASE
            WHEN overall_difficulty_label = 'DIFFICULT'
                THEN 1
            ELSE 0
        END
    ) AS difficult_games,

    SUM(
        CASE
            WHEN overall_difficulty_label = 'AVERAGE'
                THEN 1
            ELSE 0
        END
    ) AS average_games,

    SUM(
        CASE
            WHEN overall_difficulty_label = 'EASY'
                THEN 1
            ELSE 0
        END
    ) AS easy_games,

    SUM(
        CASE
            WHEN overall_difficulty_label = 'VERY EASY'
                THEN 1
            ELSE 0
        END
    ) AS very_easy_games

FROM commanders_2026_schedule_strength

WHERE opponent IS NOT NULL;


-- ------------------------------------------------------------
-- 11. Export the full league defensive ratings
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM team_defense_2026_strength

    ORDER BY
        overall_defense_rank,
        defense_team
)
TO 'outputs/team_defense_2026_strength.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 12. Export Washington's official schedule
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM commanders_schedule_2026

    ORDER BY week
)
TO 'outputs/commanders_schedule_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 13. Export Washington's schedule-strength table
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM commanders_2026_schedule_strength

    ORDER BY week
)
TO 'outputs/commanders_2026_schedule_strength.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 14. Export the overall schedule summary
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM commanders_2026_schedule_summary
)
TO 'outputs/commanders_2026_schedule_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 15. Validate the schedule
--
-- Expected:
--     17 scheduled games
--     1 bye week
-- ------------------------------------------------------------

SELECT
    COUNT(
        CASE
            WHEN opponent IS NOT NULL THEN 1
            ELSE NULL
        END
    ) AS scheduled_games,

    COUNT(
        CASE
            WHEN date_status = 'BYE' THEN 1
            ELSE NULL
        END
    ) AS bye_weeks

FROM commanders_schedule_2026;


-- ------------------------------------------------------------
-- 16. Display any opponent codes that failed to match
-- ------------------------------------------------------------

SELECT
    week,
    opponent,
    opponent_name,
    profile_match_status

FROM commanders_2026_schedule_strength

WHERE profile_match_status = 'MISSING DEFENSIVE PROFILE'

ORDER BY week;


-- ------------------------------------------------------------
-- 17. Display Washington's week-by-week difficulty
-- ------------------------------------------------------------

SELECT
    week,
    opponent,
    opponent_name,
    site_type,

    overall_defense_rank,
    pass_defense_rank,
    run_defense_rank,

    overall_difficulty_label,
    pass_difficulty_label,
    run_difficulty_label,

    profile_match_status

FROM commanders_2026_schedule_strength

ORDER BY week;


-- ------------------------------------------------------------
-- 18. Display the toughest opponents on Washington's schedule
-- ------------------------------------------------------------

SELECT
    opponent,
    opponent_name,

    COUNT(*) AS games,

    overall_defense_rank,
    pass_defense_rank,
    run_defense_rank,

    weighted_overall_defensive_value,
    overall_difficulty_label

FROM commanders_2026_schedule_strength

WHERE opponent IS NOT NULL

GROUP BY
    opponent,
    opponent_name,
    overall_defense_rank,
    pass_defense_rank,
    run_defense_rank,
    weighted_overall_defensive_value,
    overall_difficulty_label

ORDER BY
    overall_defense_rank,
    opponent;


-- ------------------------------------------------------------
-- 19. Display the overall schedule summary
-- ------------------------------------------------------------

SELECT *
FROM commanders_2026_schedule_summary;