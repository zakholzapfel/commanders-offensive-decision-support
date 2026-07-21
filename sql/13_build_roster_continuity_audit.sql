-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 13: Build opponent defensive roster-continuity audit
-- ============================================================


-- ------------------------------------------------------------
-- 1. Enable remote Parquet access
-- ------------------------------------------------------------

INSTALL httpfs;
LOAD httpfs;


-- ------------------------------------------------------------
-- 2. Import the current 2026 season-level NFL rosters
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE rosters_2026_raw AS

SELECT
    season,
    team,
    position,
    depth_chart_position,
    jersey_number,
    status,
    full_name,
    gsis_id,
    pfr_id,
    years_exp

FROM read_parquet(
    'https://github.com/nflverse/nflverse-data/releases/download/rosters/roster_2026.parquet'
)

WHERE season = 2026;


-- ------------------------------------------------------------
-- 3. Standardize team abbreviations
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW rosters_2026_standardized AS

SELECT
    season,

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

    position,
    depth_chart_position,
    jersey_number,
    status,
    full_name,
    gsis_id,

    NULLIF(
        TRIM(pfr_id),
        ''
    ) AS pfr_id,

    years_exp

FROM rosters_2026_raw;


-- ------------------------------------------------------------
-- 4. Keep current defensive players and remove duplicate rows
--
-- UFA, retired and cut players are excluded because they are
-- not currently attached to the team.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_defensive_rosters_2026 AS

WITH defensive_roster_rows AS (

    SELECT
        season,
        team,
        position,
        depth_chart_position,
        jersey_number,
        status,
        full_name,
        gsis_id,
        pfr_id,
        years_exp,

        CASE
            WHEN position IN (
                'DE',
                'DT',
                'NT',
                'DL',
                'EDGE'
            )
                THEN 'DEFENSIVE FRONT'

            WHEN position IN (
                'LB',
                'ILB',
                'OLB',
                'MLB'
            )
                THEN 'LINEBACKER'

            WHEN position IN (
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

        ROW_NUMBER() OVER (
            PARTITION BY
                team,
                COALESCE(
                    pfr_id,
                    LOWER(
                        TRIM(full_name)
                    )
                )

            ORDER BY
                CASE
                    WHEN status = 'ACT' THEN 1
                    WHEN status = 'RES' THEN 2
                    WHEN status = 'PUP' THEN 3
                    WHEN status = 'NFI' THEN 4
                    WHEN status = 'DEV' THEN 5
                    WHEN status = 'INA' THEN 6
                    WHEN status = 'E14' THEN 7
                    ELSE 8
                END,

                full_name
        ) AS roster_row_rank

    FROM rosters_2026_standardized

    WHERE team IS NOT NULL

      AND COALESCE(
            status,
            ''
          ) NOT IN (
            'UFA',
            'RET',
            'CUT'
          )

      AND position IN (
            'DE',
            'DT',
            'NT',
            'DL',
            'EDGE',
            'LB',
            'ILB',
            'OLB',
            'MLB',
            'CB',
            'DB',
            'S',
            'FS',
            'SS',
            'SAF'
          )
)

SELECT
    season,
    team,
    position,
    depth_chart_position,
    jersey_number,
    status,
    full_name,
    gsis_id,
    pfr_id,
    years_exp,
    position_group

FROM defensive_roster_rows

WHERE roster_row_rank = 1;


-- ------------------------------------------------------------
-- 5. Keep only defenders currently listed with Washington's
--    2026 opponents
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_current_defenders_2026 AS

SELECT
    opponents.opponent,
    opponents.opponent_name,
    opponents.scheduled_games,

    roster.position,
    roster.depth_chart_position,
    roster.position_group,

    roster.jersey_number,
    roster.status,
    roster.full_name,
    roster.gsis_id,
    roster.pfr_id,
    roster.years_exp

FROM commanders_2026_unique_opponents AS opponents

INNER JOIN current_defensive_rosters_2026 AS roster
    ON opponents.opponent = roster.team;


-- ------------------------------------------------------------
-- 6. Match every current defender to the same team's 2025
--    defensive snap records
--
-- PFR ID is preferred. Exact name matching is the fallback.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_defender_2025_match_candidates AS

SELECT
    current_roster.opponent,
    current_roster.opponent_name,

    current_roster.full_name AS current_player_name,
    current_roster.position AS current_position,
    current_roster.position_group,
    current_roster.status AS current_status,
    current_roster.years_exp,
    current_roster.pfr_id AS current_pfr_id,

    historical.pfr_player_id AS historical_pfr_id,
    historical.player AS historical_player_name,
    historical.position AS historical_position,

    historical.games AS games_2025,
    historical.defense_snaps AS defense_snaps_2025,

    historical.estimated_team_defensive_plays,
    historical.estimated_defensive_snap_share,
    historical.team_snap_rank,
    historical.role_tier_2025,

    CASE
        WHEN
            current_roster.pfr_id IS NOT NULL
            AND historical.pfr_player_id
                = current_roster.pfr_id
            THEN 'PFR ID'

        WHEN
            historical.player IS NOT NULL
            AND LOWER(
                TRIM(historical.player)
            )
            =
            LOWER(
                TRIM(current_roster.full_name)
            )
            THEN 'EXACT NAME'

        ELSE 'NO MATCH'
    END AS match_method,

    ROW_NUMBER() OVER (
        PARTITION BY
            current_roster.opponent,
            current_roster.full_name,
            COALESCE(
                current_roster.pfr_id,
                ''
            )

        ORDER BY
            CASE
                WHEN
                    current_roster.pfr_id IS NOT NULL
                    AND historical.pfr_player_id
                        = current_roster.pfr_id
                    THEN 1

                WHEN
                    historical.player IS NOT NULL
                    AND LOWER(
                        TRIM(historical.player)
                    )
                    =
                    LOWER(
                        TRIM(current_roster.full_name)
                    )
                    THEN 2

                ELSE 3
            END,

            historical.defense_snaps DESC NULLS LAST
    ) AS match_rank

FROM opponent_current_defenders_2026 AS current_roster

LEFT JOIN player_2025_defensive_snap_summary AS historical
    ON current_roster.opponent = historical.team

    AND (
        (
            current_roster.pfr_id IS NOT NULL
            AND historical.pfr_player_id
                = current_roster.pfr_id
        )

        OR

        (
            historical.player IS NOT NULL
            AND LOWER(
                TRIM(historical.player)
            )
            =
            LOWER(
                TRIM(current_roster.full_name)
            )
        )
    );


-- ------------------------------------------------------------
-- 7. Keep one match result for each current defender
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_defender_2025_match AS

SELECT
    opponent,
    opponent_name,

    current_player_name,
    current_position,
    position_group,
    current_status,
    years_exp,
    current_pfr_id,

    historical_pfr_id,
    historical_player_name,
    historical_position,

    games_2025,
    defense_snaps_2025,
    estimated_team_defensive_plays,
    estimated_defensive_snap_share,
    team_snap_rank,
    role_tier_2025,

    match_method,

    CASE
        WHEN historical_player_name IS NOT NULL
            THEN TRUE

        ELSE FALSE
    END AS was_on_same_team_in_2025

FROM current_defender_2025_match_candidates

WHERE match_rank = 1;


-- ------------------------------------------------------------
-- 8. Create the returning-defender audit
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_returning_defenders_2026 AS

SELECT
    opponent,
    opponent_name,

    current_player_name AS player_name,
    current_position AS position,
    position_group,
    current_status,
    years_exp,
    current_pfr_id AS pfr_id,

    games_2025,
    defense_snaps_2025,
    estimated_defensive_snap_share,
    team_snap_rank,
    role_tier_2025,
    match_method

FROM current_defender_2025_match

WHERE was_on_same_team_in_2025;


-- ------------------------------------------------------------
-- 9. Identify top-15 defenders from 2025 who are no longer on
--    the team's current 2026 defensive roster
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_departed_defenders_2026 AS

SELECT
    historical.opponent,
    historical.opponent_name,

    historical.player,
    historical.position,
    historical.position_group,

    historical.games,
    historical.defense_snaps,
    historical.estimated_defensive_snap_share,

    historical.team_snap_rank,
    historical.role_tier_2025,

    historical.pfr_player_id

FROM opponent_2025_defensive_snap_leaders AS historical

WHERE NOT EXISTS (

    SELECT 1

    FROM opponent_current_defenders_2026 AS current_roster

    WHERE current_roster.opponent = historical.opponent

      AND (
            (
                current_roster.pfr_id IS NOT NULL
                AND historical.pfr_player_id
                    = current_roster.pfr_id
            )

            OR

            (
                LOWER(
                    TRIM(current_roster.full_name)
                )
                =
                LOWER(
                    TRIM(historical.player)
                )
            )
          )
);


-- ------------------------------------------------------------
-- 10. Identify current defenders who were not on the same
--     team's 2025 defense
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_new_defenders_2026 AS

SELECT
    opponent,
    opponent_name,

    current_player_name AS player_name,
    current_position AS position,
    position_group,
    current_status,
    years_exp,
    current_pfr_id AS pfr_id

FROM current_defender_2025_match

WHERE NOT was_on_same_team_in_2025;


-- ------------------------------------------------------------
-- 11. Search for each new defender's 2025 defense on another
--     NFL team
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW veteran_addition_match_candidates AS

SELECT
    new_defender.opponent,
    new_defender.opponent_name,

    new_defender.player_name,
    new_defender.position,
    new_defender.position_group,
    new_defender.current_status,
    new_defender.years_exp,
    new_defender.pfr_id,

    previous_team.team AS previous_team,
    previous_team.player AS previous_team_player_name,
    previous_team.position AS previous_position,

    previous_team.games AS previous_team_games,
    previous_team.defense_snaps AS previous_team_defense_snaps,

    previous_team.estimated_defensive_snap_share
        AS previous_team_snap_share,

    previous_team.team_snap_rank
        AS previous_team_snap_rank,

    previous_team.role_tier_2025
        AS previous_role_tier,

    ROW_NUMBER() OVER (
        PARTITION BY
            new_defender.opponent,
            new_defender.player_name,
            COALESCE(
                new_defender.pfr_id,
                ''
            )

        ORDER BY
            previous_team.defense_snaps DESC NULLS LAST,
            previous_team.team
    ) AS previous_team_match_rank

FROM opponent_new_defenders_2026 AS new_defender

LEFT JOIN player_2025_defensive_snap_summary AS previous_team
    ON previous_team.team <> new_defender.opponent

    AND (
        (
            new_defender.pfr_id IS NOT NULL
            AND previous_team.pfr_player_id
                = new_defender.pfr_id
        )

        OR

        (
            previous_team.player IS NOT NULL
            AND LOWER(
                TRIM(previous_team.player)
            )
            =
            LOWER(
                TRIM(new_defender.player_name)
            )
        )
    );


-- ------------------------------------------------------------
-- 12. Keep each addition's most substantial 2025 team sample
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_veteran_defensive_additions_2026 AS

SELECT
    opponent,
    opponent_name,

    player_name,
    position,
    position_group,
    current_status,
    years_exp,
    pfr_id,

    previous_team,
    previous_team_player_name,
    previous_position,

    previous_team_games,
    previous_team_defense_snaps,
    previous_team_snap_share,
    previous_team_snap_rank,
    previous_role_tier,

    CASE
        WHEN previous_team IS NOT NULL
            THEN 'VETERAN WITH 2025 DEFENSIVE SAMPLE'

        WHEN COALESCE(years_exp, 0) = 0
            THEN 'ROOKIE / NO PRIOR NFL SAMPLE'

        ELSE 'NO 2025 DEFENSIVE SNAP SAMPLE'
    END AS addition_type

FROM veteran_addition_match_candidates

WHERE previous_team_match_rank = 1;


-- ------------------------------------------------------------
-- 13. Calculate each opponent's objective roster-continuity
--     measurements
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW opponent_defensive_roster_continuity_2026 AS

WITH returning_summary AS (

    SELECT
        opponent,

        COUNT(*) AS returning_defenders,

        SUM(
            COALESCE(
                defense_snaps_2025,
                0
            )
        ) AS returning_defensive_snaps,

        SUM(
            CASE
                WHEN team_snap_rank <= 15 THEN 1
                ELSE 0
            END
        ) AS returning_top_15_defenders,

        SUM(
            CASE
                WHEN role_tier_2025 = 'FULL-TIME CORE DEFENDER'
                    THEN 1
                ELSE 0
            END
        ) AS returning_core_defenders

    FROM opponent_returning_defenders_2026

    GROUP BY opponent
),

departure_summary AS (

    SELECT
        opponent,

        COUNT(*) AS departed_top_15_defenders,

        SUM(
            COALESCE(
                defense_snaps,
                0
            )
        ) AS departed_top_15_defensive_snaps,

        SUM(
            CASE
                WHEN role_tier_2025 = 'FULL-TIME CORE DEFENDER'
                    THEN 1
                ELSE 0
            END
        ) AS departed_core_defenders

    FROM opponent_departed_defenders_2026

    GROUP BY opponent
),

addition_summary AS (

    SELECT
        opponent,

        COUNT(*) AS current_new_defenders,

        SUM(
            CASE
                WHEN previous_team IS NOT NULL THEN 1
                ELSE 0
            END
        ) AS veteran_additions_with_2025_sample,

        SUM(
            CASE
                WHEN addition_type = 'ROOKIE / NO PRIOR NFL SAMPLE'
                    THEN 1
                ELSE 0
            END
        ) AS rookie_or_no_experience_additions,

        SUM(
            COALESCE(
                previous_team_defense_snaps,
                0
            )
        ) AS incoming_2025_defensive_snaps

    FROM opponent_veteran_defensive_additions_2026

    GROUP BY opponent
),

current_roster_summary AS (

    SELECT
        opponent,

        COUNT(*) AS current_defenders_listed

    FROM opponent_current_defenders_2026

    GROUP BY opponent
)

SELECT
    opponents.opponent,
    opponents.opponent_name,
    opponents.scheduled_games,

    COALESCE(
        current_roster.current_defenders_listed,
        0
    ) AS current_defenders_listed,

    COALESCE(
        ret.returning_defenders,
        0
    ) AS returning_defenders,

    COALESCE(
        ret.returning_defensive_snaps,
        0
    ) AS returning_defensive_snaps,

    snap_totals.total_player_defensive_snaps
        AS total_2025_player_defensive_snaps,

    ROUND(
        COALESCE(
            ret.returning_defensive_snaps,
            0
        ) * 1.0
        /
        NULLIF(
            snap_totals.total_player_defensive_snaps,
            0
        ),
        3
    ) AS returning_defensive_snap_share,

    COALESCE(
        ret.returning_top_15_defenders,
        0
    ) AS returning_top_15_defenders,

    COALESCE(
        departures.departed_top_15_defenders,
        0
    ) AS departed_top_15_defenders,

    COALESCE(
        ret.returning_core_defenders,
        0
    ) AS returning_core_defenders,

    COALESCE(
        departures.departed_core_defenders,
        0
    ) AS departed_core_defenders,

    COALESCE(
        departures.departed_top_15_defensive_snaps,
        0
    ) AS departed_top_15_defensive_snaps,

    COALESCE(
        additions.current_new_defenders,
        0
    ) AS current_new_defenders,

    COALESCE(
        additions.veteran_additions_with_2025_sample,
        0
    ) AS veteran_additions_with_2025_sample,

    COALESCE(
        additions.rookie_or_no_experience_additions,
        0
    ) AS rookie_or_no_experience_additions,

    COALESCE(
        additions.incoming_2025_defensive_snaps,
        0
    ) AS incoming_2025_defensive_snaps,

    CASE
        WHEN
            ROUND(
                COALESCE(
                    ret.returning_defensive_snaps,
                    0
                ) * 1.0
                /
                NULLIF(
                    snap_totals.total_player_defensive_snaps,
                    0
                ),
                3
            ) >= 0.80
            THEN 'VERY HIGH CONTINUITY'

        WHEN
            ROUND(
                COALESCE(
                    ret.returning_defensive_snaps,
                    0
                ) * 1.0
                /
                NULLIF(
                    snap_totals.total_player_defensive_snaps,
                    0
                ),
                3
            ) >= 0.65
            THEN 'HIGH CONTINUITY'

        WHEN
            ROUND(
                COALESCE(
                    ret.returning_defensive_snaps,
                    0
                ) * 1.0
                /
                NULLIF(
                    snap_totals.total_player_defensive_snaps,
                    0
                ),
                3
            ) >= 0.50
            THEN 'MODERATE CONTINUITY'

        ELSE 'LOW CONTINUITY'
    END AS continuity_label

FROM commanders_2026_unique_opponents AS opponents

LEFT JOIN team_2025_defensive_snap_totals AS snap_totals
    ON opponents.opponent = snap_totals.team

LEFT JOIN returning_summary AS ret
    ON opponents.opponent = ret.opponent

LEFT JOIN departure_summary AS departures
    ON opponents.opponent = departures.opponent

LEFT JOIN addition_summary AS additions
    ON opponents.opponent = additions.opponent

LEFT JOIN current_roster_summary AS current_roster
    ON opponents.opponent = current_roster.opponent;


-- ------------------------------------------------------------
-- 14. Write the calculated returning snap share into the
--     offseason adjustment table
--
-- Actual rating adjustments remain zero.
-- ------------------------------------------------------------

UPDATE opponent_offseason_adjustment_inputs_2026 AS inputs

SET estimated_returning_defensive_snap_share
    = continuity.returning_defensive_snap_share

FROM opponent_defensive_roster_continuity_2026 AS continuity

WHERE inputs.opponent = continuity.opponent;


-- ------------------------------------------------------------
-- 15. Export the continuity summary
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_defensive_roster_continuity_2026

    ORDER BY
        returning_defensive_snap_share DESC,
        opponent
)
TO 'outputs/opponent_defensive_roster_continuity_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 16. Export current defensive rosters
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_current_defenders_2026

    ORDER BY
        opponent,
        position_group,
        full_name
)
TO 'outputs/opponent_current_defenders_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 17. Export returning defenders
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_returning_defenders_2026

    ORDER BY
        opponent,
        defense_snaps_2025 DESC,
        player_name
)
TO 'outputs/opponent_returning_defenders_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 18. Export departed top-15 defenders
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_departed_defenders_2026

    ORDER BY
        opponent,
        team_snap_rank,
        player
)
TO 'outputs/opponent_departed_defenders_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 19. Export veteran additions and players with no prior sample
-- ------------------------------------------------------------

COPY (
    SELECT *

    FROM opponent_veteran_defensive_additions_2026

    ORDER BY
        opponent,
        previous_team_defense_snaps DESC NULLS LAST,
        player_name
)
TO 'outputs/opponent_veteran_defensive_additions_2026.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 20. Re-export the adjustment template with returning-snap
--     share populated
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
-- 21. Validate the roster import
-- ------------------------------------------------------------

SELECT
    season,
    COUNT(*) AS roster_rows,

    COUNT(
        DISTINCT team
    ) AS teams,

    COUNT(
        DISTINCT pfr_id
    ) AS players_with_pfr_id

FROM rosters_2026_standardized

GROUP BY season;


-- ------------------------------------------------------------
-- 22. Display the roster statuses contained in the file
-- ------------------------------------------------------------

SELECT
    status,
    COUNT(*) AS players

FROM rosters_2026_standardized

GROUP BY status

ORDER BY
    players DESC,
    status;


-- ------------------------------------------------------------
-- 23. Confirm every scheduled opponent has current defensive
--     roster data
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

    FROM opponent_current_defenders_2026
) AS roster_teams
    ON opponents.opponent = roster_teams.opponent

WHERE roster_teams.opponent IS NULL

ORDER BY opponents.opponent;


-- ------------------------------------------------------------
-- 24. Display player-ID matching coverage
-- ------------------------------------------------------------

SELECT
    match_method,
    COUNT(*) AS current_defenders

FROM current_defender_2025_match

GROUP BY match_method

ORDER BY
    current_defenders DESC;


-- ------------------------------------------------------------
-- 25. Display the continuity results
-- ------------------------------------------------------------

SELECT
    opponent,
    opponent_name,

    returning_defensive_snap_share,
    returning_top_15_defenders,
    departed_top_15_defenders,

    returning_core_defenders,
    departed_core_defenders,

    veteran_additions_with_2025_sample,
    rookie_or_no_experience_additions,

    continuity_label

FROM opponent_defensive_roster_continuity_2026

ORDER BY
    returning_defensive_snap_share DESC,
    opponent;


-- ------------------------------------------------------------
-- 26. Confirm rating adjustments are still zero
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

    COUNT(*) AS opponents_pending_review

FROM opponent_offseason_adjustment_inputs_2026

WHERE review_status = 'PENDING';