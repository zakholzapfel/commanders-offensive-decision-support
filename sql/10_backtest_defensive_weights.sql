-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 10: Backtest defensive season weights
-- ============================================================


-- ------------------------------------------------------------
-- 1. Enable remote Parquet access
-- ------------------------------------------------------------

INSTALL httpfs;
LOAD httpfs;


-- ------------------------------------------------------------
-- 2. Import the 2023 regular-season play-by-play data
--
-- This is stored separately so the existing 2024-2025
-- Commanders self-scout views are not changed.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE plays_2023 AS

SELECT
    CAST(
        SUBSTR(game_id, 1, 4)
        AS INTEGER
    ) AS season,

    game_id,
    play_id,
    week,
    season_type,

    CAST(
        game_date AS DATE
    ) AS game_date,

    home_team,
    away_team,

    posteam AS offense_team,
    defteam AS defense_team,

    down,
    ydstogo AS yards_to_go,
    yardline_100,

    posteam_score AS offense_score,
    defteam_score AS defense_score,
    score_differential,

    play_type,
    yards_gained,
    epa,
    success,
    first_down,
    touchdown,

    pass_attempt,
    rush_attempt,
    sack,
    qb_dropback,
    qb_scramble,
    qb_kneel,
    qb_spike

FROM read_parquet(
    'https://github.com/nflverse/nflverse-data/releases/download/pbp/play_by_play_2023.parquet'
)

WHERE season_type = 'REG'
  AND posteam IS NOT NULL;


-- ------------------------------------------------------------
-- 3. Clean the 2023 play data using the same definitions
--    as the existing 2024-2025 analysis
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW analysis_plays_2023 AS

SELECT
    season,
    game_id,
    play_id,
    week,
    game_date,

    home_team,
    away_team,
    offense_team,
    defense_team,

    down,
    yards_to_go,
    yardline_100,

    offense_score,
    defense_score,
    score_differential,

    play_type,
    yards_gained,
    epa,
    success,
    first_down,
    touchdown,

    pass_attempt,
    rush_attempt,
    sack,
    qb_dropback,
    qb_scramble,

    CASE
        WHEN COALESCE(qb_dropback, 0) = 1
            THEN 'PASS'

        WHEN COALESCE(rush_attempt, 0) = 1
            THEN 'RUN'

        ELSE NULL
    END AS play_call,

    CASE
        WHEN yards_to_go BETWEEN 1 AND 3
            THEN 'SHORT'

        WHEN yards_to_go BETWEEN 4 AND 7
            THEN 'MEDIUM'

        WHEN yards_to_go >= 8
            THEN 'LONG'

        ELSE 'UNKNOWN'
    END AS distance_group,

    CASE
        WHEN yardline_100 <= 20
            THEN 'RED ZONE'

        WHEN yardline_100 <= 50
            THEN 'OPPONENT TERRITORY'

        WHEN yardline_100 <= 80
            THEN 'OWN TERRITORY'

        WHEN yardline_100 > 80
            THEN 'BACKED UP'

        ELSE 'UNKNOWN'
    END AS field_zone,

    CASE
        WHEN score_differential <= -8
            THEN 'TRAILING 8+'

        WHEN score_differential BETWEEN -7 AND 7
            THEN 'WITHIN 7'

        WHEN score_differential >= 8
            THEN 'LEADING 8+'

        ELSE 'UNKNOWN'
    END AS score_situation

FROM plays_2023

WHERE epa IS NOT NULL

  AND COALESCE(qb_kneel, 0) = 0
  AND COALESCE(qb_spike, 0) = 0

  AND (
        COALESCE(qb_dropback, 0) = 1
        OR COALESCE(rush_attempt, 0) = 1
      );


-- ------------------------------------------------------------
-- 4. Combine 2023 with the existing 2024-2025 analysis data
--
-- Only the fields needed for defensive backtesting are kept.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defense_backtest_plays AS

SELECT
    season,
    week,
    game_id,
    game_date,

    offense_team,
    defense_team,

    play_id,
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call,

    yards_gained,
    epa,
    success,
    sack,
    touchdown

FROM analysis_plays_2023


UNION ALL


SELECT
    season,
    week,
    game_id,
    game_date,

    offense_team,
    defense_team,

    play_id,
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call,

    yards_gained,
    epa,
    success,
    sack,
    touchdown

FROM analysis_plays

WHERE season IN (2024, 2025);


-- ------------------------------------------------------------
-- 5. Build a league-average baseline for each season and
--    situation
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_backtest_league_baseline AS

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

FROM defense_backtest_plays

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
-- 6. Calculate situation-adjusted defensive value
--
-- Positive defensive_epa_value means the defense prevented
-- more EPA than the league expectation for that situation.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_backtest_play_values AS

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
        AS defensive_yards_value

FROM defense_backtest_plays AS plays

INNER JOIN defensive_backtest_league_baseline AS baseline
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
-- 7. Summarize every defense by season
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_backtest_team_seasons AS

SELECT
    season,
    defense_team,

    COUNT(
        DISTINCT game_id
    ) AS games,

    COUNT(*) AS defensive_plays,

    AVG(
        defensive_epa_value
    ) AS overall_defensive_value,

    AVG(
        CASE
            WHEN play_call = 'PASS'
                THEN defensive_epa_value
            ELSE NULL
        END
    ) AS pass_defensive_value,

    AVG(
        CASE
            WHEN play_call = 'RUN'
                THEN defensive_epa_value
            ELSE NULL
        END
    ) AS run_defensive_value,

    AVG(
        defensive_success_value
    ) AS overall_success_value,

    AVG(
        CASE
            WHEN play_call = 'PASS'
                THEN defensive_success_value
            ELSE NULL
        END
    ) AS pass_success_value,

    AVG(
        CASE
            WHEN play_call = 'RUN'
                THEN defensive_success_value
            ELSE NULL
        END
    ) AS run_success_value

FROM defensive_backtest_play_values

GROUP BY
    season,
    defense_team;


-- ------------------------------------------------------------
-- 8. Convert the three seasons into one row per team
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_backtest_team_pivot AS

SELECT
    defense_team,

    MAX(
        CASE
            WHEN season = 2023
                THEN overall_defensive_value
            ELSE NULL
        END
    ) AS overall_value_2023,

    MAX(
        CASE
            WHEN season = 2024
                THEN overall_defensive_value
            ELSE NULL
        END
    ) AS overall_value_2024,

    MAX(
        CASE
            WHEN season = 2025
                THEN overall_defensive_value
            ELSE NULL
        END
    ) AS overall_value_2025,

    MAX(
        CASE
            WHEN season = 2023
                THEN pass_defensive_value
            ELSE NULL
        END
    ) AS pass_value_2023,

    MAX(
        CASE
            WHEN season = 2024
                THEN pass_defensive_value
            ELSE NULL
        END
    ) AS pass_value_2024,

    MAX(
        CASE
            WHEN season = 2025
                THEN pass_defensive_value
            ELSE NULL
        END
    ) AS pass_value_2025,

    MAX(
        CASE
            WHEN season = 2023
                THEN run_defensive_value
            ELSE NULL
        END
    ) AS run_value_2023,

    MAX(
        CASE
            WHEN season = 2024
                THEN run_defensive_value
            ELSE NULL
        END
    ) AS run_value_2024,

    MAX(
        CASE
            WHEN season = 2025
                THEN run_defensive_value
            ELSE NULL
        END
    ) AS run_value_2025

FROM defensive_backtest_team_seasons

GROUP BY defense_team

HAVING COUNT(DISTINCT season) = 3;


-- ------------------------------------------------------------
-- 9. Create candidate weighting combinations
--
-- The newer-season weight ranges from 0% to 100% in
-- five-percentage-point increments.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE defensive_weight_candidates AS

SELECT
    newer_weight_pct,

    100
        - newer_weight_pct
        AS older_weight_pct,

    newer_weight_pct
        / 100.0
        AS newer_weight,

    (
        100
        - newer_weight_pct
    )
        / 100.0
        AS older_weight

FROM range(
    0,
    101,
    5
) AS candidate_weights (
    newer_weight_pct
);


-- ------------------------------------------------------------
-- 10. Predict 2025 defense using 2023 and 2024
--
-- In the backtest:
--     older season = 2023
--     newer season = 2024
--     target season = 2025
--
-- For the final 2026 model, the equivalent mapping will be:
--     older season = 2024
--     newer season = 2025
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_weight_predictions AS

SELECT
    weights.older_weight_pct,
    weights.newer_weight_pct,
    weights.older_weight,
    weights.newer_weight,

    teams.defense_team,

    (
        teams.overall_value_2023
        * weights.older_weight
    )
    +
    (
        teams.overall_value_2024
        * weights.newer_weight
    ) AS predicted_overall_value_2025,

    teams.overall_value_2025
        AS actual_overall_value_2025,

    (
        teams.pass_value_2023
        * weights.older_weight
    )
    +
    (
        teams.pass_value_2024
        * weights.newer_weight
    ) AS predicted_pass_value_2025,

    teams.pass_value_2025
        AS actual_pass_value_2025,

    (
        teams.run_value_2023
        * weights.older_weight
    )
    +
    (
        teams.run_value_2024
        * weights.newer_weight
    ) AS predicted_run_value_2025,

    teams.run_value_2025
        AS actual_run_value_2025

FROM defensive_weight_candidates AS weights

CROSS JOIN defensive_backtest_team_pivot AS teams;


-- ------------------------------------------------------------
-- 11. Evaluate every weighting combination
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_weight_backtest_metrics AS

SELECT
    older_weight_pct,
    newer_weight_pct,

    COUNT(*) AS teams_tested,

    AVG(
        ABS(
            predicted_overall_value_2025
            - actual_overall_value_2025
        )
    ) AS overall_mae,

    SQRT(
        AVG(
            POWER(
                predicted_overall_value_2025
                - actual_overall_value_2025,
                2
            )
        )
    ) AS overall_rmse,

    CORR(
        predicted_overall_value_2025,
        actual_overall_value_2025
    ) AS overall_correlation,

    AVG(
        ABS(
            predicted_pass_value_2025
            - actual_pass_value_2025
        )
    ) AS pass_mae,

    SQRT(
        AVG(
            POWER(
                predicted_pass_value_2025
                - actual_pass_value_2025,
                2
            )
        )
    ) AS pass_rmse,

    CORR(
        predicted_pass_value_2025,
        actual_pass_value_2025
    ) AS pass_correlation,

    AVG(
        ABS(
            predicted_run_value_2025
            - actual_run_value_2025
        )
    ) AS run_mae,

    SQRT(
        AVG(
            POWER(
                predicted_run_value_2025
                - actual_run_value_2025,
                2
            )
        )
    ) AS run_rmse,

    CORR(
        predicted_run_value_2025,
        actual_run_value_2025
    ) AS run_correlation

FROM defensive_weight_predictions

GROUP BY
    older_weight_pct,
    newer_weight_pct;


-- ------------------------------------------------------------
-- 12. Calculate a combined score and rank the weights
--
-- Lower composite RMSE is better.
-- Higher average correlation is better.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW defensive_weight_backtest_results AS

WITH combined_metrics AS (

    SELECT
        older_weight_pct,
        newer_weight_pct,
        teams_tested,

        overall_mae,
        overall_rmse,
        overall_correlation,

        pass_mae,
        pass_rmse,
        pass_correlation,

        run_mae,
        run_rmse,
        run_correlation,

        (
            overall_rmse
            + pass_rmse
            + run_rmse
        )
            / 3.0
            AS composite_rmse,

        (
            overall_correlation
            + pass_correlation
            + run_correlation
        )
            / 3.0
            AS average_correlation

    FROM defensive_weight_backtest_metrics
)

SELECT
    older_weight_pct,
    newer_weight_pct,
    teams_tested,

    ROUND(
        overall_mae,
        4
    ) AS overall_mae,

    ROUND(
        overall_rmse,
        4
    ) AS overall_rmse,

    ROUND(
        overall_correlation,
        3
    ) AS overall_correlation,

    ROUND(
        pass_mae,
        4
    ) AS pass_mae,

    ROUND(
        pass_rmse,
        4
    ) AS pass_rmse,

    ROUND(
        pass_correlation,
        3
    ) AS pass_correlation,

    ROUND(
        run_mae,
        4
    ) AS run_mae,

    ROUND(
        run_rmse,
        4
    ) AS run_rmse,

    ROUND(
        run_correlation,
        3
    ) AS run_correlation,

    ROUND(
        composite_rmse,
        4
    ) AS composite_rmse,

    ROUND(
        average_correlation,
        3
    ) AS average_correlation,

    ROW_NUMBER() OVER (
        ORDER BY
            composite_rmse ASC,
            average_correlation DESC,
            newer_weight_pct DESC
    ) AS backtest_rank

FROM combined_metrics;


-- ------------------------------------------------------------
-- 13. Store the winning weighting combination
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW selected_defensive_weight_backtest AS

SELECT *

FROM defensive_weight_backtest_results

WHERE backtest_rank = 1;


-- ------------------------------------------------------------
-- 14. Show team-level predictions using the winning weights
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW selected_defensive_weight_team_results AS

SELECT
    predictions.defense_team,

    predictions.older_weight_pct,
    predictions.newer_weight_pct,

    ROUND(
        predictions.predicted_overall_value_2025,
        4
    ) AS predicted_overall_value_2025,

    ROUND(
        predictions.actual_overall_value_2025,
        4
    ) AS actual_overall_value_2025,

    ROUND(
        predictions.predicted_overall_value_2025
        - predictions.actual_overall_value_2025,
        4
    ) AS overall_prediction_error,

    ROUND(
        predictions.predicted_pass_value_2025,
        4
    ) AS predicted_pass_value_2025,

    ROUND(
        predictions.actual_pass_value_2025,
        4
    ) AS actual_pass_value_2025,

    ROUND(
        predictions.predicted_pass_value_2025
        - predictions.actual_pass_value_2025,
        4
    ) AS pass_prediction_error,

    ROUND(
        predictions.predicted_run_value_2025,
        4
    ) AS predicted_run_value_2025,

    ROUND(
        predictions.actual_run_value_2025,
        4
    ) AS actual_run_value_2025,

    ROUND(
        predictions.predicted_run_value_2025
        - predictions.actual_run_value_2025,
        4
    ) AS run_prediction_error

FROM defensive_weight_predictions AS predictions

INNER JOIN selected_defensive_weight_backtest AS selected_weights
    ON predictions.older_weight_pct
        = selected_weights.older_weight_pct

    AND predictions.newer_weight_pct
        = selected_weights.newer_weight_pct;


-- ------------------------------------------------------------
-- 15. Export all weighting results
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM defensive_weight_backtest_results

    ORDER BY backtest_rank
)
TO 'outputs/defensive_weight_backtest_results.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 16. Export the winning team-level predictions
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM selected_defensive_weight_team_results

    ORDER BY
        ABS(overall_prediction_error) DESC,
        defense_team
)
TO 'outputs/defensive_weight_backtest_team_results.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 17. Validate the 2023 import
-- ------------------------------------------------------------

SELECT
    season,
    COUNT(*) AS imported_rows,
    COUNT(DISTINCT game_id) AS games

FROM plays_2023

GROUP BY season;


-- ------------------------------------------------------------
-- 18. Display the ten best weight combinations
-- ------------------------------------------------------------

SELECT
    backtest_rank,
    older_weight_pct,
    newer_weight_pct,

    overall_rmse,
    pass_rmse,
    run_rmse,

    composite_rmse,
    average_correlation

FROM defensive_weight_backtest_results

ORDER BY backtest_rank

LIMIT 10;


-- ------------------------------------------------------------
-- 19. Display the selected weighting combination
-- ------------------------------------------------------------

SELECT
    older_weight_pct,
    newer_weight_pct,
    teams_tested,

    composite_rmse,
    average_correlation,

    overall_correlation,
    pass_correlation,
    run_correlation

FROM selected_defensive_weight_backtest;


-- ------------------------------------------------------------
-- 20. Display the largest team-level prediction misses
-- ------------------------------------------------------------

SELECT
    defense_team,

    predicted_overall_value_2025,
    actual_overall_value_2025,
    overall_prediction_error

FROM selected_defensive_weight_team_results

ORDER BY
    ABS(overall_prediction_error) DESC

LIMIT 10;