-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 2: Build analysis views and inspect QB usage
-- ============================================================


-- ------------------------------------------------------------
-- 1. Create a cleaned play-level analysis view
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW analysis_plays AS

SELECT
    season,
    game_id,
    play_id,
    week,
    game_date,
    season_type,

    home_team,
    away_team,
    offense_team,
    defense_team,

    drive,
    quarter,
    down,
    yards_to_go,
    yardline_100,
    goal_to_go,

    quarter_seconds_remaining,
    half_seconds_remaining,
    game_seconds_remaining,

    offense_score,
    defense_score,
    score_differential,

    play_type,
    play_description,

    yards_gained,
    epa,
    success,
    first_down,
    touchdown,

    pass_attempt,
    rush_attempt,
    complete_pass,
    incomplete_pass,
    interception,
    sack,
    qb_dropback,
    qb_scramble,

    shotgun,
    no_huddle,
    air_yards,
    yards_after_catch,
    run_location,
    run_gap,

    passer_player_id,
    passer_player_name,
    rusher_player_id,
    rusher_player_name,
    receiver_player_id,
    receiver_player_name,

    -- A scramble or sack began as a passing decision,
    -- so it is classified as a pass call.
    CASE
        WHEN COALESCE(qb_dropback, 0) = 1 THEN 'PASS'
        WHEN COALESCE(rush_attempt, 0) = 1 THEN 'RUN'
        ELSE NULL
    END AS play_call,

    -- More detailed description of how the play ended.
    CASE
        WHEN COALESCE(sack, 0) = 1 THEN 'SACK'
        WHEN COALESCE(qb_scramble, 0) = 1 THEN 'SCRAMBLE'
        WHEN COALESCE(pass_attempt, 0) = 1 THEN 'PASS ATTEMPT'
        WHEN COALESCE(rush_attempt, 0) = 1 THEN 'DESIGNED RUN'
        ELSE 'OTHER'
    END AS play_result_type,

    -- Down-and-distance categories for later comparisons.
    CASE
        WHEN yards_to_go BETWEEN 1 AND 3 THEN 'SHORT'
        WHEN yards_to_go BETWEEN 4 AND 7 THEN 'MEDIUM'
        WHEN yards_to_go >= 8 THEN 'LONG'
        ELSE 'UNKNOWN'
    END AS distance_group,

    -- Field-position categories.
    CASE
        WHEN yardline_100 <= 20 THEN 'RED ZONE'
        WHEN yardline_100 <= 50 THEN 'OPPONENT TERRITORY'
        WHEN yardline_100 <= 80 THEN 'OWN TERRITORY'
        WHEN yardline_100 > 80 THEN 'BACKED UP'
        ELSE 'UNKNOWN'
    END AS field_zone,

    -- Score situation from the offense's perspective.
    CASE
        WHEN score_differential <= -8 THEN 'TRAILING 8+'
        WHEN score_differential BETWEEN -7 AND 7 THEN 'WITHIN 7'
        WHEN score_differential >= 8 THEN 'LEADING 8+'
        ELSE 'UNKNOWN'
    END AS score_situation

FROM plays

WHERE epa IS NOT NULL

  -- Remove kneel-downs and spikes because they are not ordinary
  -- run/pass decisions.
  AND COALESCE(qb_kneel, 0) = 0
  AND COALESCE(qb_spike, 0) = 0

  -- Keep designed runs and quarterback dropbacks.
  AND (
        COALESCE(qb_dropback, 0) = 1
        OR COALESCE(rush_attempt, 0) = 1
      );


-- ------------------------------------------------------------
-- 2. Create a game-by-game Washington quarterback audit
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_qb_game_usage AS

SELECT
    season,
    week,
    game_id,
    game_date,

    CASE
        WHEN home_team = 'WAS' THEN away_team
        ELSE home_team
    END AS opponent,

    passer_player_id,
    passer_player_name,

    COUNT(*) AS dropbacks,

    SUM(
        CASE
            WHEN COALESCE(pass_attempt, 0) = 1 THEN 1
            ELSE 0
        END
    ) AS pass_attempts,

    SUM(
        CASE
            WHEN COALESCE(complete_pass, 0) = 1 THEN 1
            ELSE 0
        END
    ) AS completions,

    SUM(
        CASE
            WHEN COALESCE(sack, 0) = 1 THEN 1
            ELSE 0
        END
    ) AS sacks,

    SUM(
        CASE
            WHEN COALESCE(qb_scramble, 0) = 1 THEN 1
            ELSE 0
        END
    ) AS scrambles,

    ROUND(SUM(epa), 3) AS total_dropback_epa,
    ROUND(AVG(epa), 3) AS epa_per_dropback

FROM analysis_plays

WHERE offense_team = 'WAS'
  AND play_call = 'PASS'
  AND passer_player_name IS NOT NULL

GROUP BY
    season,
    week,
    game_id,
    game_date,
    opponent,
    passer_player_id,
    passer_player_name;


-- ------------------------------------------------------------
-- 3. Create a game-level Washington offensive summary
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_game_offense AS

SELECT
    season,
    week,
    game_id,
    game_date,

    CASE
        WHEN home_team = 'WAS' THEN away_team
        ELSE home_team
    END AS opponent,

    COUNT(*) AS offensive_plays,

    SUM(
        CASE
            WHEN play_call = 'PASS' THEN 1
            ELSE 0
        END
    ) AS pass_calls,

    SUM(
        CASE
            WHEN play_call = 'RUN' THEN 1
            ELSE 0
        END
    ) AS run_calls,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS' THEN epa
                ELSE NULL
            END
        ),
        3
    ) AS pass_epa_per_play,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'RUN' THEN epa
                ELSE NULL
            END
        ),
        3
    ) AS run_epa_per_play,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'PASS' THEN success
                ELSE NULL
            END
        ),
        3
    ) AS pass_success_rate,

    ROUND(
        AVG(
            CASE
                WHEN play_call = 'RUN' THEN success
                ELSE NULL
            END
        ),
        3
    ) AS run_success_rate,

    ROUND(SUM(epa), 3) AS total_offensive_epa

FROM analysis_plays

WHERE offense_team = 'WAS'

GROUP BY
    season,
    week,
    game_id,
    game_date,
    opponent;


-- ------------------------------------------------------------
-- 4. Export the audit tables as CSV files
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM commanders_qb_game_usage
    ORDER BY
        season,
        week,
        dropbacks DESC
)
TO 'outputs/commanders_qb_game_usage.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_game_offense
    ORDER BY
        season,
        week
)
TO 'outputs/commanders_game_offense.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 5. Display validation results
-- ------------------------------------------------------------

SELECT
    season,
    COUNT(*) AS cleaned_plays,
    COUNT(DISTINCT game_id) AS games
FROM analysis_plays
GROUP BY season
ORDER BY season;


-- Display Washington's 2025 quarterbacks by game.
SELECT
    season,
    week,
    opponent,
    passer_player_name,
    dropbacks,
    pass_attempts,
    sacks,
    scrambles,
    epa_per_dropback
FROM commanders_qb_game_usage
WHERE season = 2025
ORDER BY
    week,
    dropbacks DESC;