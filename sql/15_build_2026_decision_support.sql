-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 15: Build the 2026 offensive decision-support model
-- ============================================================


-- ------------------------------------------------------------
-- 1. Store transparent model assumptions
--
-- The model does not treat Washington's small historical
-- samples as perfectly reliable.
--
-- Washington results are blended with league-average results.
-- Larger samples receive more Washington-specific weight.
--
-- Opponent defensive value is then subtracted:
--
-- expected offensive EPA
--     = blended offensive EPA
--       - opponent defensive value
--
-- Positive opponent defensive value represents a defense that
-- prevented more EPA than league expectation.
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE decision_support_model_metadata AS

SELECT *

FROM (
    VALUES

        (
            'PRIMARY QUARTERBACK SAMPLE',
            'DANIELS - AVAILABLE',
            'Uses plays from games where Daniels was available, including carefully identified return-from-injury games.'
        ),

        (
            'SITUATIONAL SAMPLE SHRINKAGE',
            'Washington weight capped at 85%',
            'Small Washington samples are blended heavily with league-average performance. Even large samples retain at least 15% league influence.'
        ),

        (
            'SITUATIONAL PLAY PRIOR',
            '40 plays',
            'Washington play evidence is weighted using plays divided by plays plus 40.'
        ),

        (
            'SITUATIONAL GAME REQUIREMENT',
            '6 games',
            'The evidence weight is reduced when a result comes from fewer than six distinct games.'
        ),

        (
            'OVERALL PLAY PRIOR',
            '100 plays',
            'Overall team pass and run performance uses a larger 100-play shrinkage prior.'
        ),

        (
            'OPPONENT ADJUSTMENT',
            'Subtract reliability-adjusted defensive EPA value',
            'A stronger defense lowers expected offensive EPA; a weaker defense raises expected offensive EPA.'
        ),

        (
            'STRONG PLAY-CALL EDGE',
            'Absolute projected EPA difference of at least 0.120',
            'Used for STRONG PASS EDGE or STRONG RUN EDGE.'
        ),

        (
            'MODERATE PLAY-CALL EDGE',
            'Absolute projected EPA difference of at least 0.050',
            'Used for PASS LEAN or RUN LEAN.'
        ),

        (
            'MODEL LIMITATION',
            'Decision support rather than causal proof',
            'Historical play results do not prove that changing the play call would cause the same outcome. Formation, personnel, blocking, coverage and play design remain important.'
        )

) AS assumptions (
    model_component,
    model_setting,
    explanation
);


-- ------------------------------------------------------------
-- 2. Build overall league run/pass baselines
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_overall_play_call_summary AS

SELECT
    play_call,

    COUNT(*) AS plays,

    COUNT(
        DISTINCT game_id
    ) AS games,

    ROUND(
        AVG(epa),
        4
    ) AS epa_per_play,

    ROUND(
        AVG(success),
        4
    ) AS success_rate,

    ROUND(
        AVG(yards_gained),
        2
    ) AS yards_per_play

FROM analysis_plays

WHERE offense_team <> 'WAS'
  AND play_call IN ('PASS', 'RUN')

GROUP BY play_call;


-- ------------------------------------------------------------
-- 3. Convert the overall league results into one row
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_overall_run_pass_baseline AS

SELECT
    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN plays
            ELSE NULL
        END
    ) AS league_pass_plays,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN plays
            ELSE NULL
        END
    ) AS league_run_plays,

    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN epa_per_play
            ELSE NULL
        END
    ) AS league_pass_epa,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN epa_per_play
            ELSE NULL
        END
    ) AS league_run_epa,

    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN success_rate
            ELSE NULL
        END
    ) AS league_pass_success_rate,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN success_rate
            ELSE NULL
        END
    ) AS league_run_success_rate,

    ROUND(
        MAX(
            CASE
                WHEN play_call = 'PASS'
                    THEN epa_per_play
                ELSE NULL
            END
        )
        -
        MAX(
            CASE
                WHEN play_call = 'RUN'
                    THEN epa_per_play
                ELSE NULL
            END
        ),
        4
    ) AS league_pass_over_run_epa

FROM league_overall_play_call_summary;


-- ------------------------------------------------------------
-- 4. Build Washington's overall available-Daniels results
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_available_overall_run_pass AS

SELECT
    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN plays
            ELSE NULL
        END
    ) AS washington_pass_plays,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN plays
            ELSE NULL
        END
    ) AS washington_run_plays,

    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN games
            ELSE NULL
        END
    ) AS washington_pass_games,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN games
            ELSE NULL
        END
    ) AS washington_run_games,

    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN epa_per_play
            ELSE NULL
        END
    ) AS washington_pass_epa,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN epa_per_play
            ELSE NULL
        END
    ) AS washington_run_epa,

    MAX(
        CASE
            WHEN play_call = 'PASS'
                THEN success_rate
            ELSE NULL
        END
    ) AS washington_pass_success_rate,

    MAX(
        CASE
            WHEN play_call = 'RUN'
                THEN success_rate
            ELSE NULL
        END
    ) AS washington_run_success_rate

FROM commanders_overall_context_summary

WHERE sample_context = 'DANIELS - AVAILABLE';


-- ------------------------------------------------------------
-- 5. Join every 2026 game with every available-Daniels
--    situation from the historical self-scout
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_situational_components AS

SELECT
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

    schedule.adjusted_rank_among_scheduled_opponents,
    schedule.adjusted_pass_rank_among_scheduled_opponents,
    schedule.adjusted_run_rank_among_scheduled_opponents,

    schedule.adjusted_overall_difficulty_label,
    schedule.adjusted_pass_difficulty_label,
    schedule.adjusted_run_difficulty_label,

    schedule.returning_defensive_snap_share,
    schedule.continuity_label,
    schedule.defensive_coordinator,
    schedule.coaching_change_category,
    schedule.combined_reliability_factor,

    schedule.reliability_adjusted_overall_defensive_value,
    schedule.reliability_adjusted_pass_defensive_value,
    schedule.reliability_adjusted_run_defensive_value,

    historical.sample_context,

    historical.down,
    historical.distance_group,
    historical.field_zone,
    historical.score_situation,

    historical.washington_pass_plays,
    historical.washington_run_plays,

    historical.washington_pass_games,
    historical.washington_run_games,

    historical.washington_pass_epa,
    historical.washington_run_epa,

    historical.washington_pass_success_rate,
    historical.washington_run_success_rate,

    historical.league_pass_plays,
    historical.league_run_plays,

    historical.league_pass_epa,
    historical.league_run_epa,

    historical.league_pass_success_rate,
    historical.league_run_success_rate,

    historical.sample_confidence
        AS historical_sample_confidence,

    historical.observed_tendency_signal
        AS historical_tendency_signal

FROM commanders_2026_schedule_reliability_adjusted AS schedule

CROSS JOIN commanders_run_pass_comparison AS historical

WHERE schedule.opponent IS NOT NULL

  AND historical.sample_context
      = 'DANIELS - AVAILABLE'

  AND historical.league_pass_epa IS NOT NULL

  AND historical.league_run_epa IS NOT NULL;


-- ------------------------------------------------------------
-- 6. Calculate evidence weights
--
-- Play evidence:
--     plays / (plays + 40)
--
-- Game evidence:
--     games / 6, capped at 1.00
--
-- Final Washington weight:
--     play evidence * game evidence
--     capped at 0.85
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_situational_weights AS

SELECT
    components.*,

    ROUND(
        CASE
            WHEN
                washington_pass_epa IS NULL
                OR COALESCE(
                    washington_pass_plays,
                    0
                ) = 0
                THEN 0.000

            ELSE LEAST(
                0.850,

                (
                    washington_pass_plays * 1.0
                    /
                    (
                        washington_pass_plays
                        + 40.0
                    )
                )

                *

                LEAST(
                    1.000,

                    COALESCE(
                        washington_pass_games,
                        0
                    ) / 6.0
                )
            )
        END,
        4
    ) AS washington_pass_evidence_weight,

    ROUND(
        CASE
            WHEN
                washington_run_epa IS NULL
                OR COALESCE(
                    washington_run_plays,
                    0
                ) = 0
                THEN 0.000

            ELSE LEAST(
                0.850,

                (
                    washington_run_plays * 1.0
                    /
                    (
                        washington_run_plays
                        + 40.0
                    )
                )

                *

                LEAST(
                    1.000,

                    COALESCE(
                        washington_run_games,
                        0
                    ) / 6.0
                )
            )
        END,
        4
    ) AS washington_run_evidence_weight

FROM commanders_2026_situational_components AS components;


-- ------------------------------------------------------------
-- 7. Blend Washington results with league-average results
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_situational_blended AS

SELECT
    weights.*,

    ROUND(
        (
            washington_pass_evidence_weight
            *
            COALESCE(
                washington_pass_epa,
                league_pass_epa
            )
        )
        +
        (
            (
                1.0
                - washington_pass_evidence_weight
            )
            *
            league_pass_epa
        ),
        4
    ) AS blended_pass_offensive_epa,

    ROUND(
        (
            washington_run_evidence_weight
            *
            COALESCE(
                washington_run_epa,
                league_run_epa
            )
        )
        +
        (
            (
                1.0
                - washington_run_evidence_weight
            )
            *
            league_run_epa
        ),
        4
    ) AS blended_run_offensive_epa,

    ROUND(
        (
            washington_pass_evidence_weight
            *
            COALESCE(
                washington_pass_success_rate,
                league_pass_success_rate
            )
        )
        +
        (
            (
                1.0
                - washington_pass_evidence_weight
            )
            *
            league_pass_success_rate
        ),
        4
    ) AS blended_pass_success_rate,

    ROUND(
        (
            washington_run_evidence_weight
            *
            COALESCE(
                washington_run_success_rate,
                league_run_success_rate
            )
        )
        +
        (
            (
                1.0
                - washington_run_evidence_weight
            )
            *
            league_run_success_rate
        ),
        4
    ) AS blended_run_success_rate

FROM commanders_2026_situational_weights AS weights;


-- ------------------------------------------------------------
-- 8. Apply opponent defense and create recommendations
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_situational_decision_support AS

WITH projected_results AS (

    SELECT
        blended.*,

        ROUND(
            blended_pass_offensive_epa
            -
            reliability_adjusted_pass_defensive_value,
            4
        ) AS projected_pass_epa,

        ROUND(
            blended_run_offensive_epa
            -
            reliability_adjusted_run_defensive_value,
            4
        ) AS projected_run_epa

    FROM commanders_2026_situational_blended AS blended
),

projected_edges AS (

    SELECT
        projected_results.*,

        ROUND(
            projected_pass_epa
            -
            projected_run_epa,
            4
        ) AS projected_pass_over_run_epa

    FROM projected_results
)

SELECT
    projected_edges.*,

    CASE
        WHEN projected_pass_over_run_epa >= 0.120
            THEN 'STRONG PASS EDGE'

        WHEN projected_pass_over_run_epa >= 0.050
            THEN 'PASS LEAN'

        WHEN projected_pass_over_run_epa <= -0.120
            THEN 'STRONG RUN EDGE'

        WHEN projected_pass_over_run_epa <= -0.050
            THEN 'RUN LEAN'

        ELSE 'BALANCED / NO CLEAR EDGE'
    END AS projected_play_call_signal,

    CASE
        WHEN
            COALESCE(
                washington_pass_plays,
                0
            ) >= 30

            AND COALESCE(
                washington_run_plays,
                0
            ) >= 30

            AND COALESCE(
                washington_pass_games,
                0
            ) >= 8

            AND COALESCE(
                washington_run_games,
                0
            ) >= 8

            AND combined_reliability_factor >= 0.90
            THEN 'HIGH'

        WHEN
            COALESCE(
                washington_pass_plays,
                0
            ) >= 15

            AND COALESCE(
                washington_run_plays,
                0
            ) >= 15

            AND COALESCE(
                washington_pass_games,
                0
            ) >= 5

            AND COALESCE(
                washington_run_games,
                0
            ) >= 5

            AND combined_reliability_factor >= 0.80
            THEN 'MEDIUM'

        WHEN
            COALESCE(
                washington_pass_plays,
                0
            ) >= 8

            AND COALESCE(
                washington_run_plays,
                0
            ) >= 8

            AND COALESCE(
                washington_pass_games,
                0
            ) >= 3

            AND COALESCE(
                washington_run_games,
                0
            ) >= 3
            THEN 'LOW'

        ELSE 'MODEL-BASED ONLY'
    END AS decision_confidence,

    CASE
        WHEN projected_pass_over_run_epa >= 0.120
            THEN 'The opponent-adjusted model projects a substantial passing advantage in this situation.'

        WHEN projected_pass_over_run_epa >= 0.050
            THEN 'The opponent-adjusted model projects a moderate passing advantage in this situation.'

        WHEN projected_pass_over_run_epa <= -0.120
            THEN 'The opponent-adjusted model projects a substantial rushing advantage in this situation.'

        WHEN projected_pass_over_run_epa <= -0.050
            THEN 'The opponent-adjusted model projects a moderate rushing advantage in this situation.'

        ELSE 'Projected passing and rushing EPA are too close to support a strong tendency recommendation.'
    END AS recommendation_explanation,

    CASE
        WHEN
            decision_confidence = 'MODEL-BASED ONLY'
            THEN 'Primarily driven by league baselines and opponent ratings because Washington has a limited comparable sample.'

        WHEN decision_confidence = 'LOW'
            THEN 'Use cautiously because the Washington situational sample remains limited.'

        WHEN decision_confidence = 'MEDIUM'
            THEN 'Supported by a usable Washington sample, but uncertainty remains.'

        ELSE 'Supported by the strongest available Washington sample and a relatively reliable opponent profile.'
    END AS confidence_explanation

FROM projected_edges;


-- ------------------------------------------------------------
-- 9. Build overall Washington evidence weights
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_overall_offense_blended AS

SELECT
    washington.*,
    league.*,

    ROUND(
        LEAST(
            0.850,

            (
                washington.washington_pass_plays * 1.0
                /
                (
                    washington.washington_pass_plays
                    + 100.0
                )
            )

            *

            LEAST(
                1.000,

                washington.washington_pass_games
                / 12.0
            )
        ),
        4
    ) AS washington_pass_evidence_weight,

    ROUND(
        LEAST(
            0.850,

            (
                washington.washington_run_plays * 1.0
                /
                (
                    washington.washington_run_plays
                    + 100.0
                )
            )

            *

            LEAST(
                1.000,

                washington.washington_run_games
                / 12.0
            )
        ),
        4
    ) AS washington_run_evidence_weight

FROM commanders_available_overall_run_pass AS washington

CROSS JOIN league_overall_run_pass_baseline AS league;


-- ------------------------------------------------------------
-- 10. Blend overall Washington and league results
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_overall_offense_projection AS

SELECT
    blended.*,

    ROUND(
        (
            washington_pass_evidence_weight
            *
            washington_pass_epa
        )
        +
        (
            (
                1.0
                - washington_pass_evidence_weight
            )
            *
            league_pass_epa
        ),
        4
    ) AS blended_pass_offensive_epa,

    ROUND(
        (
            washington_run_evidence_weight
            *
            washington_run_epa
        )
        +
        (
            (
                1.0
                - washington_run_evidence_weight
            )
            *
            league_run_epa
        ),
        4
    ) AS blended_run_offensive_epa

FROM commanders_2026_overall_offense_blended AS blended;


-- ------------------------------------------------------------
-- 11. Create an overall game-plan view for each 2026 opponent
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_game_plan_overview AS

WITH projected_games AS (

    SELECT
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

        schedule.adjusted_rank_among_scheduled_opponents,
        schedule.adjusted_pass_rank_among_scheduled_opponents,
        schedule.adjusted_run_rank_among_scheduled_opponents,

        schedule.adjusted_overall_difficulty_label,
        schedule.adjusted_pass_difficulty_label,
        schedule.adjusted_run_difficulty_label,

        schedule.returning_defensive_snap_share,
        schedule.continuity_label,
        schedule.defensive_coordinator,
        schedule.coaching_change_category,
        schedule.combined_reliability_factor,

        offense.washington_pass_plays,
        offense.washington_run_plays,
        offense.washington_pass_games,
        offense.washington_run_games,

        offense.washington_pass_epa,
        offense.washington_run_epa,

        offense.league_pass_epa,
        offense.league_run_epa,

        offense.washington_pass_evidence_weight,
        offense.washington_run_evidence_weight,

        offense.blended_pass_offensive_epa,
        offense.blended_run_offensive_epa,

        schedule.reliability_adjusted_pass_defensive_value,
        schedule.reliability_adjusted_run_defensive_value,

        ROUND(
            offense.blended_pass_offensive_epa
            -
            schedule.reliability_adjusted_pass_defensive_value,
            4
        ) AS projected_pass_epa,

        ROUND(
            offense.blended_run_offensive_epa
            -
            schedule.reliability_adjusted_run_defensive_value,
            4
        ) AS projected_run_epa

    FROM commanders_2026_schedule_reliability_adjusted
        AS schedule

    CROSS JOIN commanders_2026_overall_offense_projection
        AS offense

    WHERE schedule.opponent IS NOT NULL
),

projected_edges AS (

    SELECT
        projected_games.*,

        ROUND(
            projected_pass_epa
            -
            projected_run_epa,
            4
        ) AS projected_pass_over_run_epa

    FROM projected_games
)

SELECT
    projected_edges.*,

    CASE
        WHEN projected_pass_over_run_epa >= 0.120
            THEN 'STRONG PASS EDGE'

        WHEN projected_pass_over_run_epa >= 0.050
            THEN 'PASS LEAN'

        WHEN projected_pass_over_run_epa <= -0.120
            THEN 'STRONG RUN EDGE'

        WHEN projected_pass_over_run_epa <= -0.050
            THEN 'RUN LEAN'

        ELSE 'BALANCED / NO CLEAR EDGE'
    END AS overall_game_plan_signal,

    CASE
        WHEN combined_reliability_factor >= 0.90
            THEN 'HIGH OPPONENT RELIABILITY'

        WHEN combined_reliability_factor >= 0.80
            THEN 'MEDIUM OPPONENT RELIABILITY'

        ELSE 'LOW OPPONENT RELIABILITY'
    END AS opponent_profile_confidence,

    CASE
        WHEN adjusted_pass_rank_among_scheduled_opponents
             <
             adjusted_run_rank_among_scheduled_opponents
            THEN 'Opponent is relatively more difficult against the pass.'

        WHEN adjusted_run_rank_among_scheduled_opponents
             <
             adjusted_pass_rank_among_scheduled_opponents
            THEN 'Opponent is relatively more difficult against the run.'

        ELSE 'Opponent pass and run difficulty are similarly ranked.'
    END AS opponent_style_note

FROM projected_edges;


-- ------------------------------------------------------------
-- 12. Create an overall schedule-level summary
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_2026_decision_support_summary AS

SELECT
    COUNT(*) AS scheduled_games,

    ROUND(
        AVG(projected_pass_epa),
        4
    ) AS average_projected_pass_epa,

    ROUND(
        AVG(projected_run_epa),
        4
    ) AS average_projected_run_epa,

    ROUND(
        AVG(projected_pass_over_run_epa),
        4
    ) AS average_projected_pass_advantage,

    SUM(
        CASE
            WHEN overall_game_plan_signal
                 = 'STRONG PASS EDGE'
                THEN 1
            ELSE 0
        END
    ) AS strong_pass_edge_games,

    SUM(
        CASE
            WHEN overall_game_plan_signal
                 = 'PASS LEAN'
                THEN 1
            ELSE 0
        END
    ) AS pass_lean_games,

    SUM(
        CASE
            WHEN overall_game_plan_signal
                 = 'BALANCED / NO CLEAR EDGE'
                THEN 1
            ELSE 0
        END
    ) AS balanced_games,

    SUM(
        CASE
            WHEN overall_game_plan_signal
                 = 'RUN LEAN'
                THEN 1
            ELSE 0
        END
    ) AS run_lean_games,

    SUM(
        CASE
            WHEN overall_game_plan_signal
                 = 'STRONG RUN EDGE'
                THEN 1
            ELSE 0
        END
    ) AS strong_run_edge_games

FROM commanders_2026_game_plan_overview;


-- ------------------------------------------------------------
-- 13. Export the situational decision-support model
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM commanders_2026_situational_decision_support

    ORDER BY
        week,
        down,
        distance_group,
        field_zone,
        score_situation
)
TO 'outputs/commanders_2026_situational_decision_support.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 14. Export the game-plan overview
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM commanders_2026_game_plan_overview

    ORDER BY week
)
TO 'outputs/commanders_2026_game_plan_overview.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 15. Export the schedule-level summary
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM commanders_2026_decision_support_summary
)
TO 'outputs/commanders_2026_decision_support_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 16. Export model metadata
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM decision_support_model_metadata
)
TO 'outputs/decision_support_model_metadata.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 17. Validate the game-level output
--
-- Expected:
--     17 scheduled games
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS scheduled_games,

    COUNT(
        DISTINCT opponent
    ) AS unique_opponents

FROM commanders_2026_game_plan_overview;


-- ------------------------------------------------------------
-- 18. Confirm every game has projected EPA values
--
-- Expected result: zero rows
-- ------------------------------------------------------------

SELECT
    week,
    opponent,
    opponent_name,
    projected_pass_epa,
    projected_run_epa

FROM commanders_2026_game_plan_overview

WHERE projected_pass_epa IS NULL
   OR projected_run_epa IS NULL

ORDER BY week;


-- ------------------------------------------------------------
-- 19. Display the week-by-week overall game-plan signals
-- ------------------------------------------------------------

SELECT
    week,
    opponent,
    opponent_name,
    site_type,

    adjusted_pass_rank_among_scheduled_opponents,
    adjusted_run_rank_among_scheduled_opponents,

    projected_pass_epa,
    projected_run_epa,
    projected_pass_over_run_epa,

    overall_game_plan_signal,
    opponent_profile_confidence

FROM commanders_2026_game_plan_overview

ORDER BY week;


-- ------------------------------------------------------------
-- 20. Display the strongest usable situational signals
-- ------------------------------------------------------------

SELECT
    week,
    opponent,
    opponent_name,

    down,
    distance_group,
    field_zone,
    score_situation,

    washington_pass_plays,
    washington_run_plays,

    projected_pass_epa,
    projected_run_epa,
    projected_pass_over_run_epa,

    projected_play_call_signal,
    decision_confidence

FROM commanders_2026_situational_decision_support

WHERE decision_confidence IN (
        'HIGH',
        'MEDIUM'
      )

  AND projected_play_call_signal
      <> 'BALANCED / NO CLEAR EDGE'

ORDER BY
    ABS(
        projected_pass_over_run_epa
    ) DESC,

    week

LIMIT 30;


-- ------------------------------------------------------------
-- 21. Display the schedule-level summary
-- ------------------------------------------------------------

SELECT *

FROM commanders_2026_decision_support_summary;