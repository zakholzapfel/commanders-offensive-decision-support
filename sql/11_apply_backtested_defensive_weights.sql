-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 11: Apply backtested defensive season weights
-- ============================================================


-- ------------------------------------------------------------
-- 1. Replace the initial 30% / 70% weights
--
-- The defensive backtest selected:
--     2024 = 35%
--     2025 = 65%
--
-- These weights produced the lowest composite prediction
-- error when 2023 and 2024 were used to predict 2025.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE defensive_season_weights AS

SELECT *

FROM (
    VALUES
        (2024, 0.35),
        (2025, 0.65)

) AS weights (
    season,
    season_weight
);


-- ------------------------------------------------------------
-- 2. Store model-validation information
--
-- This table can later be displayed in the dashboard or
-- described in the README methodology section.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE defensive_model_metadata AS

SELECT
    CURRENT_DATE AS model_updated_date,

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

    composite_rmse,
    average_correlation,

    '2023 and 2024 defensive performance used to predict 2025'
        AS backtest_description,

    'Historical defensive strength is a baseline and does not yet include 2026 personnel or coaching changes.'
        AS model_limitation

FROM selected_defensive_weight_backtest;


-- ------------------------------------------------------------
-- 3. Export the updated league defensive ratings
--
-- The downstream defensive-strength views automatically use
-- the updated defensive_season_weights table.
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
-- 4. Export Washington's updated schedule-strength table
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
-- 5. Export Washington's updated schedule summary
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
-- 6. Export the selected model settings and validation results
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM defensive_model_metadata
)
TO 'outputs/defensive_model_metadata.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 7. Validate that the weights total 100%
-- ------------------------------------------------------------

SELECT
    season,
    season_weight,

    ROUND(
        season_weight * 100,
        0
    ) AS season_weight_pct

FROM defensive_season_weights

ORDER BY season;


SELECT
    ROUND(
        SUM(season_weight),
        2
    ) AS total_weight

FROM defensive_season_weights;


-- ------------------------------------------------------------
-- 8. Display the selected backtest result
-- ------------------------------------------------------------

SELECT
    older_weight_pct,
    newer_weight_pct,
    teams_tested,

    overall_rmse,
    pass_rmse,
    run_rmse,

    composite_rmse,
    average_correlation

FROM defensive_model_metadata;


-- ------------------------------------------------------------
-- 9. Confirm that every scheduled opponent still matches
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
-- 10. Display the updated week-by-week rankings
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
    run_difficulty_label

FROM commanders_2026_schedule_strength

ORDER BY week;


-- ------------------------------------------------------------
-- 11. Display the updated full-season summary
-- ------------------------------------------------------------

SELECT *

FROM commanders_2026_schedule_summary;