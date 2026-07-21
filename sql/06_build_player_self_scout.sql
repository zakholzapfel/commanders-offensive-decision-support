-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 6: Build player usage and efficiency analysis
-- ============================================================


-- ------------------------------------------------------------
-- 1. Identify every quarterback who recorded a Washington
--    dropback during the two-season analysis period.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_known_quarterbacks AS

SELECT
    passer_player_id AS player_id,
    passer_player_name AS player_name

FROM commanders_qb_game_usage

WHERE passer_player_name IS NOT NULL

GROUP BY
    passer_player_id,
    passer_player_name;


-- ------------------------------------------------------------
-- 2. Convert Washington plays into player opportunities
--
-- Opportunity types:
--     CARRY    = designed rushing attempt
--     TARGET   = pass attempt directed at a receiver
--     SCRAMBLE = quarterback scramble originating as a
--                passing decision
--
-- EPA represents team EPA on the play where the player
-- received the opportunity. It should not be interpreted as
-- proving that the player alone caused the result.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_player_opportunities AS


-- ============================================================
-- Designed rushing attempts
-- ============================================================

SELECT
    plays.season,
    plays.week,
    plays.game_id,
    plays.game_date,
    plays.opponent,
    plays.defense_team,
    plays.play_id,

    plays.quarter,
    plays.down,
    plays.yards_to_go,
    plays.distance_group,
    plays.field_zone,
    plays.score_situation,

    plays.qb_context,
    plays.injury_adjusted_qb_context,
    plays.strict_healthy_daniels_play,
    plays.available_daniels_play,
    plays.inferred_play_qb_name,

    plays.rusher_player_id AS player_id,
    plays.rusher_player_name AS player_name,

    CASE
        WHEN EXISTS (
            SELECT 1
            FROM commanders_known_quarterbacks AS quarterbacks

            WHERE
                (
                    plays.rusher_player_id IS NOT NULL
                    AND quarterbacks.player_id
                        = plays.rusher_player_id
                )
                OR
                (
                    plays.rusher_player_id IS NULL
                    AND quarterbacks.player_name
                        = plays.rusher_player_name
                )
        )
            THEN 'QUARTERBACK'

        ELSE 'NON-QB SKILL PLAYER'
    END AS player_position_group,

    'CARRY' AS opportunity_type,

    1 AS carry,
    0 AS target,
    0 AS reception,
    1 AS touch,

    COALESCE(
        plays.yards_gained,
        0
    ) AS player_yards,

    plays.epa AS play_epa,
    plays.success AS play_success,

    COALESCE(
        plays.first_down,
        0
    ) AS first_down,

    COALESCE(
        plays.touchdown,
        0
    ) AS touchdown,

    CASE
        WHEN COALESCE(plays.yards_gained, 0) >= 10
            THEN 1
        ELSE 0
    END AS explosive_play,

    CASE
        WHEN plays.yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS red_zone_opportunity,

    CASE
        WHEN plays.yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS high_value_opportunity,

    NULL::DOUBLE AS air_yards,
    NULL::DOUBLE AS yards_after_catch

FROM commanders_analysis_plays_final AS plays

WHERE plays.play_call = 'RUN'
  AND plays.rusher_player_name IS NOT NULL


UNION ALL


-- ============================================================
-- Receiver targets
-- ============================================================

SELECT
    plays.season,
    plays.week,
    plays.game_id,
    plays.game_date,
    plays.opponent,
    plays.defense_team,
    plays.play_id,

    plays.quarter,
    plays.down,
    plays.yards_to_go,
    plays.distance_group,
    plays.field_zone,
    plays.score_situation,

    plays.qb_context,
    plays.injury_adjusted_qb_context,
    plays.strict_healthy_daniels_play,
    plays.available_daniels_play,
    plays.inferred_play_qb_name,

    plays.receiver_player_id AS player_id,
    plays.receiver_player_name AS player_name,

    CASE
        WHEN EXISTS (
            SELECT 1
            FROM commanders_known_quarterbacks AS quarterbacks

            WHERE
                (
                    plays.receiver_player_id IS NOT NULL
                    AND quarterbacks.player_id
                        = plays.receiver_player_id
                )
                OR
                (
                    plays.receiver_player_id IS NULL
                    AND quarterbacks.player_name
                        = plays.receiver_player_name
                )
        )
            THEN 'QUARTERBACK'

        ELSE 'NON-QB SKILL PLAYER'
    END AS player_position_group,

    'TARGET' AS opportunity_type,

    0 AS carry,
    1 AS target,

    CASE
        WHEN COALESCE(plays.complete_pass, 0) = 1
            THEN 1
        ELSE 0
    END AS reception,

    CASE
        WHEN COALESCE(plays.complete_pass, 0) = 1
            THEN 1
        ELSE 0
    END AS touch,

    CASE
        WHEN COALESCE(plays.complete_pass, 0) = 1
            THEN COALESCE(plays.yards_gained, 0)
        ELSE 0
    END AS player_yards,

    plays.epa AS play_epa,
    plays.success AS play_success,

    COALESCE(
        plays.first_down,
        0
    ) AS first_down,

    COALESCE(
        plays.touchdown,
        0
    ) AS touchdown,

    CASE
        WHEN
            COALESCE(plays.complete_pass, 0) = 1
            AND COALESCE(plays.yards_gained, 0) >= 20
            THEN 1

        ELSE 0
    END AS explosive_play,

    CASE
        WHEN plays.yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS red_zone_opportunity,

    -- Every target is treated as a high-value opportunity.
    1 AS high_value_opportunity,

    plays.air_yards,
    plays.yards_after_catch

FROM commanders_analysis_plays_final AS plays

WHERE COALESCE(plays.pass_attempt, 0) = 1
  AND plays.receiver_player_name IS NOT NULL


UNION ALL


-- ============================================================
-- Quarterback scrambles
-- ============================================================

SELECT
    plays.season,
    plays.week,
    plays.game_id,
    plays.game_date,
    plays.opponent,
    plays.defense_team,
    plays.play_id,

    plays.quarter,
    plays.down,
    plays.yards_to_go,
    plays.distance_group,
    plays.field_zone,
    plays.score_situation,

    plays.qb_context,
    plays.injury_adjusted_qb_context,
    plays.strict_healthy_daniels_play,
    plays.available_daniels_play,
    plays.inferred_play_qb_name,

    plays.rusher_player_id AS player_id,
    plays.rusher_player_name AS player_name,

    'QUARTERBACK' AS player_position_group,
    'SCRAMBLE' AS opportunity_type,

    0 AS carry,
    0 AS target,
    0 AS reception,
    1 AS touch,

    COALESCE(
        plays.yards_gained,
        0
    ) AS player_yards,

    plays.epa AS play_epa,
    plays.success AS play_success,

    COALESCE(
        plays.first_down,
        0
    ) AS first_down,

    COALESCE(
        plays.touchdown,
        0
    ) AS touchdown,

    CASE
        WHEN COALESCE(plays.yards_gained, 0) >= 10
            THEN 1
        ELSE 0
    END AS explosive_play,

    CASE
        WHEN plays.yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS red_zone_opportunity,

    CASE
        WHEN plays.yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS high_value_opportunity,

    NULL::DOUBLE AS air_yards,
    NULL::DOUBLE AS yards_after_catch

FROM commanders_analysis_plays_final AS plays

WHERE plays.play_result_type = 'SCRAMBLE'
  AND plays.rusher_player_name IS NOT NULL;


-- ------------------------------------------------------------
-- 3. Create the same overlapping quarterback samples used
--    in the core self-scout.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_player_sample_opportunities AS

SELECT
    'DANIELS - STRICT HEALTHY' AS sample_context,
    opportunities.*

FROM commanders_player_opportunities AS opportunities

WHERE strict_healthy_daniels_play = 1


UNION ALL


SELECT
    'DANIELS - AVAILABLE' AS sample_context,
    opportunities.*

FROM commanders_player_opportunities AS opportunities

WHERE available_daniels_play = 1


UNION ALL


SELECT
    'DANIELS - ALL PLAYS' AS sample_context,
    opportunities.*

FROM commanders_player_opportunities AS opportunities

WHERE qb_context = 'DANIELS'


UNION ALL


SELECT
    'BACKUP QUARTERBACKS' AS sample_context,
    opportunities.*

FROM commanders_player_opportunities AS opportunities

WHERE qb_context = 'BACKUP QB';


-- ------------------------------------------------------------
-- 4. Summarize non-quarterback player usage and efficiency
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_skill_player_summary_base AS

SELECT
    sample_context,
    player_id,
    player_name,

    COUNT(
        DISTINCT game_id
    ) AS games,

    SUM(carry) AS carries,
    SUM(target) AS targets,
    SUM(reception) AS receptions,
    SUM(touch) AS touches,

    SUM(carry + target) AS total_opportunities,

    ROUND(
        SUM(player_yards),
        0
    ) AS total_yards,

    ROUND(
        SUM(
            CASE
                WHEN opportunity_type = 'CARRY'
                    THEN player_yards
                ELSE 0
            END
        ),
        0
    ) AS rushing_yards,

    ROUND(
        SUM(
            CASE
                WHEN opportunity_type = 'TARGET'
                    THEN player_yards
                ELSE 0
            END
        ),
        0
    ) AS receiving_yards,

    ROUND(
        SUM(play_epa),
        3
    ) AS total_play_epa,

    ROUND(
        AVG(play_epa),
        3
    ) AS epa_per_opportunity,

    ROUND(
        AVG(
            CASE
                WHEN opportunity_type = 'CARRY'
                    THEN play_epa
                ELSE NULL
            END
        ),
        3
    ) AS epa_per_carry,

    ROUND(
        AVG(
            CASE
                WHEN opportunity_type = 'TARGET'
                    THEN play_epa
                ELSE NULL
            END
        ),
        3
    ) AS epa_per_target,

    ROUND(
        AVG(play_success),
        3
    ) AS success_rate,

    ROUND(
        SUM(first_down) * 1.0
        / NULLIF(SUM(carry + target), 0),
        3
    ) AS first_down_rate,

    SUM(touchdown) AS touchdowns,

    ROUND(
        SUM(touchdown) * 1.0
        / NULLIF(SUM(carry + target), 0),
        3
    ) AS touchdown_rate,

    SUM(explosive_play) AS explosive_plays,

    ROUND(
        SUM(explosive_play) * 1.0
        / NULLIF(SUM(carry + target), 0),
        3
    ) AS explosive_play_rate,

    SUM(red_zone_opportunity) AS red_zone_opportunities,
    SUM(high_value_opportunity) AS high_value_opportunities,

    ROUND(
        SUM(
            CASE
                WHEN opportunity_type = 'CARRY'
                    THEN player_yards
                ELSE 0
            END
        ) * 1.0
        / NULLIF(SUM(carry), 0),
        2
    ) AS yards_per_carry,

    ROUND(
        SUM(
            CASE
                WHEN opportunity_type = 'TARGET'
                    THEN player_yards
                ELSE 0
            END
        ) * 1.0
        / NULLIF(SUM(target), 0),
        2
    ) AS yards_per_target,

    ROUND(
        SUM(
            CASE
                WHEN opportunity_type = 'TARGET'
                    THEN player_yards
                ELSE 0
            END
        ) * 1.0
        / NULLIF(SUM(reception), 0),
        2
    ) AS yards_per_reception,

    ROUND(
        SUM(reception) * 1.0
        / NULLIF(SUM(target), 0),
        3
    ) AS catch_rate,

    ROUND(
        AVG(
            CASE
                WHEN opportunity_type = 'TARGET'
                    THEN air_yards
                ELSE NULL
            END
        ),
        2
    ) AS average_depth_of_target,

    ROUND(
        AVG(
            CASE
                WHEN opportunity_type = 'TARGET'
                    THEN yards_after_catch
                ELSE NULL
            END
        ),
        2
    ) AS yards_after_catch_per_reception

FROM commanders_player_sample_opportunities

WHERE player_position_group = 'NON-QB SKILL PLAYER'
  AND opportunity_type IN ('CARRY', 'TARGET')

GROUP BY
    sample_context,
    player_id,
    player_name;


-- ------------------------------------------------------------
-- 5. Add usage shares, rankings, and sample confidence
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_skill_player_usage_summary AS

SELECT
    summary.*,

    ROUND(
        total_opportunities * 1.0
        / NULLIF(
            SUM(total_opportunities) OVER (
                PARTITION BY sample_context
            ),
            0
        ),
        3
    ) AS opportunity_share,

    ROUND(
        carries * 1.0
        / NULLIF(
            SUM(carries) OVER (
                PARTITION BY sample_context
            ),
            0
        ),
        3
    ) AS carry_share,

    ROUND(
        targets * 1.0
        / NULLIF(
            SUM(targets) OVER (
                PARTITION BY sample_context
            ),
            0
        ),
        3
    ) AS target_share,

    ROUND(
        high_value_opportunities * 1.0
        / NULLIF(
            SUM(high_value_opportunities) OVER (
                PARTITION BY sample_context
            ),
            0
        ),
        3
    ) AS high_value_opportunity_share,

    RANK() OVER (
        PARTITION BY sample_context
        ORDER BY
            total_opportunities DESC,
            player_name
    ) AS usage_rank,

    RANK() OVER (
        PARTITION BY sample_context
        ORDER BY
            CASE
                WHEN total_opportunities >= 15
                    THEN epa_per_opportunity
                ELSE NULL
            END DESC NULLS LAST,
            player_name
    ) AS efficiency_rank_minimum_15,

    CASE
        WHEN total_opportunities >= 75
             AND games >= 10
            THEN 'HIGH'

        WHEN total_opportunities >= 40
             AND games >= 6
            THEN 'MEDIUM'

        WHEN total_opportunities >= 20
             AND games >= 4
            THEN 'LOW'

        ELSE 'INSUFFICIENT'
    END AS sample_confidence

FROM commanders_skill_player_summary_base AS summary;


-- ------------------------------------------------------------
-- 6. Compare each player's usage with available Daniels
--    against the backup-quarterback sample.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_player_qb_split AS

WITH daniels AS (

    SELECT *
    FROM commanders_skill_player_usage_summary

    WHERE sample_context = 'DANIELS - AVAILABLE'
),

backups AS (

    SELECT *
    FROM commanders_skill_player_usage_summary

    WHERE sample_context = 'BACKUP QUARTERBACKS'
)

SELECT
    COALESCE(
        daniels.player_id,
        backups.player_id
    ) AS player_id,

    COALESCE(
        daniels.player_name,
        backups.player_name
    ) AS player_name,

    daniels.games AS daniels_games,
    backups.games AS backup_games,

    daniels.total_opportunities AS daniels_opportunities,
    backups.total_opportunities AS backup_opportunities,

    daniels.carries AS daniels_carries,
    backups.carries AS backup_carries,

    daniels.targets AS daniels_targets,
    backups.targets AS backup_targets,

    daniels.opportunity_share AS daniels_opportunity_share,
    backups.opportunity_share AS backup_opportunity_share,

    ROUND(
        daniels.opportunity_share
        -
        backups.opportunity_share,
        3
    ) AS opportunity_share_change_with_daniels,

    daniels.carry_share AS daniels_carry_share,
    backups.carry_share AS backup_carry_share,

    ROUND(
        daniels.carry_share
        -
        backups.carry_share,
        3
    ) AS carry_share_change_with_daniels,

    daniels.target_share AS daniels_target_share,
    backups.target_share AS backup_target_share,

    ROUND(
        daniels.target_share
        -
        backups.target_share,
        3
    ) AS target_share_change_with_daniels,

    daniels.epa_per_opportunity
        AS daniels_epa_per_opportunity,

    backups.epa_per_opportunity
        AS backup_epa_per_opportunity,

    ROUND(
        daniels.epa_per_opportunity
        -
        backups.epa_per_opportunity,
        3
    ) AS epa_per_opportunity_change_with_daniels,

    daniels.success_rate AS daniels_success_rate,
    backups.success_rate AS backup_success_rate,

    ROUND(
        daniels.success_rate
        -
        backups.success_rate,
        3
    ) AS success_rate_change_with_daniels,

    daniels.sample_confidence AS daniels_sample_confidence,
    backups.sample_confidence AS backup_sample_confidence

FROM daniels

FULL OUTER JOIN backups
    ON
        (
            daniels.player_id IS NOT NULL
            AND backups.player_id IS NOT NULL
            AND daniels.player_id = backups.player_id
        )
        OR
        (
            daniels.player_id IS NULL
            AND backups.player_id IS NULL
            AND daniels.player_name = backups.player_name
        );


-- ------------------------------------------------------------
-- 7. Build situational player results
--
-- This allows the dashboard to answer questions such as:
--     Which players were most effective on third down?
--     Who received red-zone opportunities?
--     Which players performed best on short-yardage carries?
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_player_situation_summary AS

SELECT
    sample_context,
    player_id,
    player_name,
    opportunity_type,

    down,
    distance_group,
    field_zone,

    COUNT(*) AS opportunities,

    COUNT(
        DISTINCT game_id
    ) AS games,

    ROUND(
        AVG(play_epa),
        3
    ) AS epa_per_opportunity,

    ROUND(
        AVG(play_success),
        3
    ) AS success_rate,

    ROUND(
        AVG(player_yards),
        2
    ) AS yards_per_opportunity,

    ROUND(
        AVG(first_down),
        3
    ) AS first_down_rate,

    ROUND(
        AVG(touchdown),
        3
    ) AS touchdown_rate,

    ROUND(
        AVG(explosive_play),
        3
    ) AS explosive_play_rate,

    CASE
        WHEN COUNT(*) >= 40
             AND COUNT(DISTINCT game_id) >= 8
            THEN 'HIGH'

        WHEN COUNT(*) >= 20
             AND COUNT(DISTINCT game_id) >= 5
            THEN 'MEDIUM'

        WHEN COUNT(*) >= 10
             AND COUNT(DISTINCT game_id) >= 3
            THEN 'LOW'

        ELSE 'INSUFFICIENT'
    END AS sample_confidence

FROM commanders_player_sample_opportunities

WHERE player_position_group = 'NON-QB SKILL PLAYER'
  AND opportunity_type IN ('CARRY', 'TARGET')
  AND down BETWEEN 1 AND 4
  AND distance_group <> 'UNKNOWN'
  AND field_zone <> 'UNKNOWN'

GROUP BY
    sample_context,
    player_id,
    player_name,
    opportunity_type,
    down,
    distance_group,
    field_zone;


-- ------------------------------------------------------------
-- 8. Summarize designed quarterback runs and scrambles
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW commanders_qb_mobility_summary AS

SELECT
    sample_context,
    player_id,
    player_name,
    opportunity_type,

    COUNT(*) AS opportunities,

    COUNT(
        DISTINCT game_id
    ) AS games,

    ROUND(
        SUM(player_yards),
        0
    ) AS total_yards,

    ROUND(
        AVG(player_yards),
        2
    ) AS yards_per_opportunity,

    ROUND(
        SUM(play_epa),
        3
    ) AS total_play_epa,

    ROUND(
        AVG(play_epa),
        3
    ) AS epa_per_opportunity,

    ROUND(
        AVG(play_success),
        3
    ) AS success_rate,

    SUM(first_down) AS first_downs,
    SUM(touchdown) AS touchdowns,
    SUM(explosive_play) AS explosive_plays,
    SUM(red_zone_opportunity) AS red_zone_opportunities

FROM commanders_player_sample_opportunities

WHERE player_position_group = 'QUARTERBACK'
  AND opportunity_type IN ('CARRY', 'SCRAMBLE')

GROUP BY
    sample_context,
    player_id,
    player_name,
    opportunity_type;


-- ------------------------------------------------------------
-- 9. Export the player-analysis files
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM commanders_skill_player_usage_summary

    ORDER BY
        sample_context,
        usage_rank,
        player_name
)
TO 'outputs/commanders_skill_player_usage_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_player_qb_split

    ORDER BY
        ABS(
            COALESCE(
                opportunity_share_change_with_daniels,
                0
            )
        ) DESC,
        player_name
)
TO 'outputs/commanders_player_qb_split.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_player_situation_summary

    ORDER BY
        sample_context,
        player_name,
        opportunity_type,
        down,
        distance_group,
        field_zone
)
TO 'outputs/commanders_player_situation_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM commanders_qb_mobility_summary

    ORDER BY
        sample_context,
        player_name,
        opportunity_type
)
TO 'outputs/commanders_qb_mobility_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 10. Display the most-used players with available Daniels
-- ------------------------------------------------------------

SELECT
    usage_rank,
    player_name,
    games,
    carries,
    targets,
    receptions,
    total_opportunities,
    opportunity_share,
    total_yards,
    epa_per_opportunity,
    success_rate,
    explosive_plays,
    red_zone_opportunities,
    sample_confidence

FROM commanders_skill_player_usage_summary

WHERE sample_context = 'DANIELS - AVAILABLE'

ORDER BY
    usage_rank

LIMIT 15;


-- ------------------------------------------------------------
-- 11. Display meaningful Daniels-versus-backup usage changes
-- ------------------------------------------------------------

SELECT
    player_name,

    daniels_opportunities,
    backup_opportunities,

    daniels_opportunity_share,
    backup_opportunity_share,
    opportunity_share_change_with_daniels,

    daniels_target_share,
    backup_target_share,
    target_share_change_with_daniels,

    daniels_epa_per_opportunity,
    backup_epa_per_opportunity,
    epa_per_opportunity_change_with_daniels

FROM commanders_player_qb_split

WHERE COALESCE(daniels_opportunities, 0) >= 10
  AND COALESCE(backup_opportunities, 0) >= 10

ORDER BY
    ABS(opportunity_share_change_with_daniels) DESC

LIMIT 15;


-- ------------------------------------------------------------
-- 12. Display quarterback mobility results
-- ------------------------------------------------------------

SELECT
    sample_context,
    player_name,
    opportunity_type,
    opportunities,
    games,
    total_yards,
    yards_per_opportunity,
    epa_per_opportunity,
    success_rate,
    first_downs,
    touchdowns,
    explosive_plays

FROM commanders_qb_mobility_summary

ORDER BY
    sample_context,
    player_name,
    opportunity_type;