-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 5: Build core situational run/pass analysis
-- ============================================================


-- ------------------------------------------------------------
-- 1. Build league-wide situational baselines
--
-- Washington is excluded so that the comparison represents
-- the rest of the NFL rather than partially comparing
-- Washington against itself.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_situation_summary AS

SELECT
    down,
    distance_group,
    field_zone,
    score_situation,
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
    ) AS yards_per_play,

    ROUND(
        AVG(first_down),
        3
    ) AS first_down_rate,

    ROUND(
        AVG(touchdown),
        3
    ) AS touchdown_rate

FROM analysis_plays

WHERE offense_team <> 'WAS'
  AND down BETWEEN 1 AND 4
  AND distance_group <> 'UNKNOWN'
  AND field_zone <> 'UNKNOWN'
  AND score_situation <> 'UNKNOWN'
  AND play_call IN ('PASS', 'RUN')

GROUP BY
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call;


-- ------------------------------------------------------------
-- 2. Convert the league baseline into one row per situation
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_run_pass_baseline AS

SELECT
    down,
    distance_group,
    field_zone,
    score_situation,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN plays
            ELSE NULL
        END
    ) AS league_pass_plays,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN plays
            ELSE NULL
        END
    ) AS league_run_plays,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN epa_per_play
            ELSE NULL
        END
    ) AS league_pass_epa,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN epa_per_play
            ELSE NULL
        END
    ) AS league_run_epa,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN success_rate
            ELSE NULL
        END
    ) AS league_pass_success_rate,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN success_rate
            ELSE NULL
        END
    ) AS league_run_success_rate,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN yards_per_play
            ELSE NULL
        END
    ) AS league_pass_yards_per_play,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN yards_per_play
            ELSE NULL
        END
    ) AS league_run_yards_per_play,

    ROUND(
        MAX(
            CASE
                WHEN play_call = 'PASS' THEN epa_per_play
                ELSE NULL
            END
        )
        -
        MAX(
            CASE
                WHEN play_call = 'RUN' THEN epa_per_play
                ELSE NULL
            END
        ),
        3
    ) AS league_pass_over_run_epa

FROM league_situation_summary

GROUP BY
    down,
    distance_group,
    field_zone,
    score_situation;


-- ------------------------------------------------------------
-- 3. Create overlapping Washington analysis samples
--
-- STRICT HEALTHY DANIELS:
--     Only games classified as having no known limitation.
--
-- AVAILABLE DANIELS:
--     Strict-healthy games plus games where Daniels was
--     returning from an injury but was available to play.
--
-- ALL DANIELS:
--     Every play assigned to Daniels, including plays from
--     games affected by injuries.
--
-- BACKUP QUARTERBACKS:
--     Plays run with Washington's backup quarterbacks.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_sample_plays AS

SELECT
    'DANIELS - STRICT HEALTHY' AS sample_context,
    plays.*

FROM commanders_analysis_plays_final AS plays

WHERE strict_healthy_daniels_play = 1


UNION ALL


SELECT
    'DANIELS - AVAILABLE' AS sample_context,
    plays.*

FROM commanders_analysis_plays_final AS plays

WHERE available_daniels_play = 1


UNION ALL


SELECT
    'DANIELS - ALL PLAYS' AS sample_context,
    plays.*

FROM commanders_analysis_plays_final AS plays

WHERE qb_context = 'DANIELS'


UNION ALL


SELECT
    'BACKUP QUARTERBACKS' AS sample_context,
    plays.*

FROM commanders_analysis_plays_final AS plays

WHERE qb_context = 'BACKUP QB';


-- ------------------------------------------------------------
-- 4. Summarize Washington by game situation
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_situation_summary AS

SELECT
    sample_context,
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call,

    COUNT(*) AS plays,

    COUNT(
        DISTINCT game_id
    ) AS games,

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
    ) AS yards_per_play,

    ROUND(
        AVG(first_down),
        3
    ) AS first_down_rate,

    ROUND(
        AVG(touchdown),
        3
    ) AS touchdown_rate

FROM commanders_sample_plays

WHERE down BETWEEN 1 AND 4
  AND distance_group <> 'UNKNOWN'
  AND field_zone <> 'UNKNOWN'
  AND score_situation <> 'UNKNOWN'
  AND play_call IN ('PASS', 'RUN')

GROUP BY
    sample_context,
    down,
    distance_group,
    field_zone,
    score_situation,
    play_call;


-- ------------------------------------------------------------
-- 5. Convert Washington results into one row per situation
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_run_pass_summary AS

SELECT
    sample_context,
    down,
    distance_group,
    field_zone,
    score_situation,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN plays
            ELSE NULL
        END
    ) AS washington_pass_plays,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN plays
            ELSE NULL
        END
    ) AS washington_run_plays,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN games
            ELSE NULL
        END
    ) AS washington_pass_games,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN games
            ELSE NULL
        END
    ) AS washington_run_games,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN epa_per_play
            ELSE NULL
        END
    ) AS washington_pass_epa,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN epa_per_play
            ELSE NULL
        END
    ) AS washington_run_epa,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN success_rate
            ELSE NULL
        END
    ) AS washington_pass_success_rate,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN success_rate
            ELSE NULL
        END
    ) AS washington_run_success_rate,

    MAX(
        CASE
            WHEN play_call = 'PASS' THEN yards_per_play
            ELSE NULL
        END
    ) AS washington_pass_yards_per_play,

    MAX(
        CASE
            WHEN play_call = 'RUN' THEN yards_per_play
            ELSE NULL
        END
    ) AS washington_run_yards_per_play,

    ROUND(
        MAX(
            CASE
                WHEN play_call = 'PASS' THEN epa_per_play
                ELSE NULL
            END
        )
        -
        MAX(
            CASE
                WHEN play_call = 'RUN' THEN epa_per_play
                ELSE NULL
            END
        ),
        3
    ) AS washington_pass_over_run_epa

FROM commanders_situation_summary

GROUP BY
    sample_context,
    down,
    distance_group,
    field_zone,
    score_situation;


-- ------------------------------------------------------------
-- 6. Compare Washington against league-wide performance
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_run_pass_comparison AS

SELECT
    washington.sample_context,
    washington.down,
    washington.distance_group,
    washington.field_zone,
    washington.score_situation,

    washington.washington_pass_plays,
    washington.washington_run_plays,
    washington.washington_pass_games,
    washington.washington_run_games,

    washington.washington_pass_epa,
    washington.washington_run_epa,
    washington.washington_pass_over_run_epa,

    washington.washington_pass_success_rate,
    washington.washington_run_success_rate,

    washington.washington_pass_yards_per_play,
    washington.washington_run_yards_per_play,

    league.league_pass_plays,
    league.league_run_plays,

    league.league_pass_epa,
    league.league_run_epa,
    league.league_pass_over_run_epa,

    league.league_pass_success_rate,
    league.league_run_success_rate,

    league.league_pass_yards_per_play,
    league.league_run_yards_per_play,

    ROUND(
        washington.washington_pass_epa
        -
        league.league_pass_epa,
        3
    ) AS washington_pass_epa_vs_league,

    ROUND(
        washington.washington_run_epa
        -
        league.league_run_epa,
        3
    ) AS washington_run_epa_vs_league,

    ROUND(
        washington.washington_pass_over_run_epa
        -
        league.league_pass_over_run_epa,
        3
    ) AS washington_relative_pass_advantage,

    CASE
        WHEN
            COALESCE(washington.washington_pass_plays, 0) >= 30
            AND COALESCE(washington.washington_run_plays, 0) >= 30
            AND COALESCE(washington.washington_pass_games, 0) >= 8
            AND COALESCE(washington.washington_run_games, 0) >= 8
            THEN 'HIGH'

        WHEN
            COALESCE(washington.washington_pass_plays, 0) >= 15
            AND COALESCE(washington.washington_run_plays, 0) >= 15
            AND COALESCE(washington.washington_pass_games, 0) >= 5
            AND COALESCE(washington.washington_run_games, 0) >= 5
            THEN 'MEDIUM'

        WHEN
            COALESCE(washington.washington_pass_plays, 0) >= 8
            AND COALESCE(washington.washington_run_plays, 0) >= 8
            AND COALESCE(washington.washington_pass_games, 0) >= 3
            AND COALESCE(washington.washington_run_games, 0) >= 3
            THEN 'LOW'

        ELSE 'INSUFFICIENT'
    END AS sample_confidence,

    CASE
        WHEN
            COALESCE(washington.washington_pass_plays, 0) < 8
            OR COALESCE(washington.washington_run_plays, 0) < 8
            OR COALESCE(washington.washington_pass_games, 0) < 3
            OR COALESCE(washington.washington_run_games, 0) < 3
            THEN 'INSUFFICIENT SAMPLE'

        WHEN washington.washington_pass_over_run_epa >= 0.12
            THEN 'PASS LEAN'

        WHEN washington.washington_pass_over_run_epa <= -0.12
            THEN 'RUN LEAN'

        ELSE 'NO CLEAR EDGE'
    END AS observed_tendency_signal,

    CASE
        WHEN
            COALESCE(washington.washington_pass_plays, 0) < 8
            OR COALESCE(washington.washington_run_plays, 0) < 8
            THEN 'Do not interpret because one play type has fewer than eight plays.'

        WHEN washington.washington_pass_over_run_epa >= 0.12
            THEN 'Washington passes produced meaningfully more EPA than runs in this historical sample.'

        WHEN washington.washington_pass_over_run_epa <= -0.12
            THEN 'Washington runs produced meaningfully more EPA than passes in this historical sample.'

        ELSE 'Historical pass and run results were too close to identify a clear advantage.'
    END AS interpretation

FROM commanders_run_pass_summary AS washington

LEFT JOIN league_run_pass_baseline AS league
    ON washington.down = league.down
    AND washington.distance_group = league.distance_group
    AND washington.field_zone = league.field_zone
    AND washington.score_situation = league.score_situation;


-- ------------------------------------------------------------
-- 7. Build an overall summary by quarterback sample
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_overall_context_summary AS

SELECT
    sample_context,
    play_call,

    COUNT(*) AS plays,

    COUNT(
        DISTINCT game_id
    ) AS games,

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
    ) AS yards_per_play,

    ROUND(
        AVG(first_down),
        3
    ) AS first_down_rate,

    ROUND(
        AVG(touchdown),
        3
    ) AS touchdown_rate

FROM commanders_sample_plays

WHERE play_call IN ('PASS', 'RUN')

GROUP BY
    sample_context,
    play_call;


-- ------------------------------------------------------------
-- 8. Export analysis files
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM league_situation_summary

    ORDER BY
        down,
        distance_group,
        field_zone,
        score_situation,
        play_call
)
TO 'outputs/league_situational_baselines.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_situation_summary

    ORDER BY
        sample_context,
        down,
        distance_group,
        field_zone,
        score_situation,
        play_call
)
TO 'outputs/commanders_situational_self_scout.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_run_pass_comparison

    ORDER BY
        sample_context,
        down,
        distance_group,
        field_zone,
        score_situation
)
TO 'outputs/commanders_run_pass_comparison.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_overall_context_summary

    ORDER BY
        sample_context,
        play_call
)
TO 'outputs/commanders_overall_context_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 9. Display the overall quarterback-context results
-- ------------------------------------------------------------

SELECT
    sample_context,
    play_call,
    plays,
    games,
    epa_per_play,
    success_rate,
    yards_per_play

FROM commanders_overall_context_summary

ORDER BY
    sample_context,
    play_call;


-- ------------------------------------------------------------
-- 10. Display the strongest usable strict-healthy signals
--
-- These are descriptive historical signals, not proof that
-- changing play selection would cause the same result.
-- ------------------------------------------------------------

SELECT
    down,
    distance_group,
    field_zone,
    score_situation,

    washington_pass_plays,
    washington_run_plays,

    washington_pass_epa,
    washington_run_epa,
    washington_pass_over_run_epa,

    league_pass_over_run_epa,
    washington_relative_pass_advantage,

    observed_tendency_signal,
    sample_confidence

FROM commanders_run_pass_comparison

WHERE sample_context = 'DANIELS - STRICT HEALTHY'
  AND sample_confidence <> 'INSUFFICIENT'

ORDER BY
    ABS(washington_pass_over_run_epa) DESC

LIMIT 20;