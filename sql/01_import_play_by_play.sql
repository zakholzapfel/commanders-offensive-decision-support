-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 1: Import 2024 and 2025 NFL play-by-play data
-- ============================================================

-- Allows DuckDB to read files directly from HTTPS addresses.
INSTALL httpfs;
LOAD httpfs;

-- Rebuild the table whenever this script is run.
CREATE OR REPLACE TABLE plays AS

SELECT
    CAST(SUBSTR(game_id, 1, 4) AS INTEGER) AS season,
    game_id,
    play_id,
    week,
    season_type,
    CAST(game_date AS DATE) AS game_date,

    -- Teams
    home_team,
    away_team,
    posteam AS offense_team,
    defteam AS defense_team,

    -- Game situation
    drive,
    qtr AS quarter,
    down,
    ydstogo AS yards_to_go,
    yardline_100,
    goal_to_go,
    quarter_seconds_remaining,
    half_seconds_remaining,
    game_seconds_remaining,
    posteam_score AS offense_score,
    defteam_score AS defense_score,
    score_differential,

    -- Play result
    play_type,
    "desc" AS play_description,
    yards_gained,
    epa,
    success,
    first_down,
    touchdown,

    -- Run and pass indicators
    pass_attempt,
    rush_attempt,
    complete_pass,
    incomplete_pass,
    interception,
    sack,
    qb_dropback,
    qb_scramble,
    qb_kneel,
    qb_spike,

    -- Formation and play details
    shotgun,
    no_huddle,
    air_yards,
    yards_after_catch,
    run_location,
    run_gap,

    -- Players
    passer_player_id,
    passer_player_name,
    rusher_player_id,
    rusher_player_name,
    receiver_player_id,
    receiver_player_name

FROM read_parquet(
    [
        'https://github.com/nflverse/nflverse-data/releases/download/pbp/play_by_play_2024.parquet',
        'https://github.com/nflverse/nflverse-data/releases/download/pbp/play_by_play_2025.parquet'
    ],
    union_by_name = true
)

-- Keep regular-season offensive plays.
WHERE season_type = 'REG'
  AND posteam IS NOT NULL;

-- Display the imported row totals.
SELECT
    season,
    COUNT(*) AS imported_rows,
    COUNT(DISTINCT game_id) AS games
FROM plays
GROUP BY season
ORDER BY season;