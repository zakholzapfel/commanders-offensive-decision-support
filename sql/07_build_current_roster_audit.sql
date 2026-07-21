-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 7: Connect historical results to the current 2026 roster
-- ============================================================


-- ------------------------------------------------------------
-- 1. Store a current-roster snapshot
--
-- expected_pbp_name is the abbreviated name generally used in
-- NFLverse play-by-play data.
--
-- NULL is used when:
--     - the player is a rookie with no NFL regular-season data
--     - a reliable unique historical name has not been assigned
-- ------------------------------------------------------------

CREATE OR REPLACE TABLE commanders_current_skill_roster_2026 AS

SELECT
    DATE '2026-07-20' AS roster_snapshot_date,
    roster.*

FROM (
    VALUES

        -- ====================================================
        -- Quarterbacks
        -- ====================================================

        (
            'Jayden Daniels',
            'QB',
            'J.Daniels',
            3,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Marcus Mariota',
            'QB',
            'M.Mariota',
            12,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Sam Hartman',
            'QB',
            'S.Hartman',
            1,
            FALSE,
            'May have no regular-season offensive sample'
        ),

        (
            'Athan Kaliakmanis',
            'QB',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),


        -- ====================================================
        -- Running backs
        -- ====================================================

        (
            'Kaytron Allen',
            'RB',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),

        (
            'Jacory Croskey-Merritt',
            'RB',
            'J.Croskey-Merritt',
            2,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Jerome Ford',
            'RB',
            'J.Ford',
            5,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Robert Henry Jr.',
            'RB',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),

        (
            'Jeremy McNichols',
            'RB',
            'J.McNichols',
            6,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Rachaad White',
            'RB',
            'R.White',
            5,
            FALSE,
            'Expected NFLverse match'
        ),


        -- ====================================================
        -- Wide receivers
        -- ====================================================

        (
            'Jaden Bradley',
            'WR',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),

        (
            'Dyami Brown',
            'WR',
            'D.Brown',
            6,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Treylon Burks',
            'WR',
            'T.Burks',
            5,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Chris Hilton Jr.',
            'WR',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),

        (
            'Van Jefferson',
            'WR',
            'V.Jefferson',
            7,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Jacoby Jones',
            'WR',
            NULL,
            1,
            FALSE,
            'Manual identity review required'
        ),

        (
            'Jaylin Lane',
            'WR',
            'J.Lane',
            2,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Luke McCaffrey',
            'WR',
            'L.McCaffrey',
            3,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Terry McLaurin',
            'WR',
            'T.McLaurin',
            8,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Nick Nash',
            'WR',
            'N.Nash',
            1,
            FALSE,
            'May have no regular-season offensive sample'
        ),

        (
            'Antonio Williams',
            'WR',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),


        -- ====================================================
        -- Tight ends
        -- ====================================================

        (
            'John Bates',
            'TE',
            'J.Bates',
            6,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Lawrence Cager',
            'TE',
            'L.Cager',
            4,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Anthony Firkser',
            'TE',
            'A.Firkser',
            8,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Quentin Moore',
            'TE',
            NULL,
            0,
            TRUE,
            '2026 rookie; no NFL regular-season sample'
        ),

        (
            'Chig Okonkwo',
            'TE',
            'C.Okonkwo',
            5,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Ben Sinnott',
            'TE',
            'B.Sinnott',
            3,
            FALSE,
            'Expected NFLverse match'
        ),

        (
            'Colson Yankoff',
            'TE',
            'C.Yankoff',
            3,
            FALSE,
            'May have no regular-season offensive sample'
        )

) AS roster (
    full_name,
    position,
    expected_pbp_name,
    experience_years,
    is_rookie,
    identity_note
);


-- ------------------------------------------------------------
-- 2. Create league-wide player identity events
--
-- A player can appear as a passer, rusher or receiver.
-- This view lets us search the entire 2024-2025 database for
-- the abbreviated name listed in the roster table.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_player_identity_events AS


-- Passers
SELECT
    season,
    game_id,
    offense_team,
    passer_player_id AS player_id,
    passer_player_name AS pbp_name,
    'PASSER' AS role_seen

FROM analysis_plays

WHERE passer_player_id IS NOT NULL
  AND passer_player_name IS NOT NULL


UNION ALL


-- Rushers
SELECT
    season,
    game_id,
    offense_team,
    rusher_player_id AS player_id,
    rusher_player_name AS pbp_name,
    'RUSHER' AS role_seen

FROM analysis_plays

WHERE rusher_player_id IS NOT NULL
  AND rusher_player_name IS NOT NULL


UNION ALL


-- Receivers
SELECT
    season,
    game_id,
    offense_team,
    receiver_player_id AS player_id,
    receiver_player_name AS pbp_name,
    'RECEIVER' AS role_seen

FROM analysis_plays

WHERE receiver_player_id IS NOT NULL
  AND receiver_player_name IS NOT NULL;


-- ------------------------------------------------------------
-- 3. Find possible NFLverse identity matches
--
-- One row is produced for every possible player ID matching
-- the expected abbreviated play-by-play name.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_candidate_matches AS

SELECT
    roster.roster_snapshot_date,
    roster.full_name,
    roster.position,
    roster.expected_pbp_name,
    roster.experience_years,
    roster.is_rookie,
    roster.identity_note,

    identities.player_id,
    identities.pbp_name AS matched_pbp_name,

    MIN(
        identities.season
    ) AS first_season_seen,

    MAX(
        identities.season
    ) AS last_season_seen,

    COUNT(
        DISTINCT identities.game_id
    ) AS games_seen,

    COUNT(
        DISTINCT CASE
            WHEN identities.offense_team = 'WAS'
                THEN identities.game_id
            ELSE NULL
        END
    ) AS washington_games_seen,

    SUM(
        CASE
            WHEN identities.role_seen = 'PASSER' THEN 1
            ELSE 0
        END
    ) AS passer_events,

    SUM(
        CASE
            WHEN identities.role_seen = 'RUSHER' THEN 1
            ELSE 0
        END
    ) AS rusher_events,

    SUM(
        CASE
            WHEN identities.role_seen = 'RECEIVER' THEN 1
            ELSE 0
        END
    ) AS receiver_events

FROM commanders_current_skill_roster_2026 AS roster

LEFT JOIN league_player_identity_events AS identities
    ON roster.expected_pbp_name = identities.pbp_name

GROUP BY
    roster.roster_snapshot_date,
    roster.full_name,
    roster.position,
    roster.expected_pbp_name,
    roster.experience_years,
    roster.is_rookie,
    roster.identity_note,
    identities.player_id,
    identities.pbp_name;


-- ------------------------------------------------------------
-- 4. Count how many different player IDs matched each roster
--    name.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_match_counts AS

SELECT
    full_name,

    COUNT(
        DISTINCT CASE
            WHEN player_id IS NOT NULL THEN player_id
            ELSE NULL
        END
    ) AS candidate_player_ids

FROM current_roster_candidate_matches

GROUP BY full_name;


-- ------------------------------------------------------------
-- 5. Create a readable identity audit
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_identity_audit AS

SELECT
    roster.roster_snapshot_date,
    roster.full_name,
    roster.position,
    roster.expected_pbp_name,
    roster.experience_years,
    roster.is_rookie,
    roster.identity_note,

    match_counts.candidate_player_ids,

    CASE
        WHEN
            roster.is_rookie
            AND roster.expected_pbp_name IS NULL
            THEN 'ROOKIE - NO NFL MATCH EXPECTED'

        WHEN roster.expected_pbp_name IS NULL
            THEN 'MANUAL IDENTITY REVIEW REQUIRED'

        WHEN match_counts.candidate_player_ids = 0
            THEN 'NO MATCH FOUND'

        WHEN match_counts.candidate_player_ids = 1
            THEN 'UNIQUE MATCH'

        ELSE 'AMBIGUOUS - MULTIPLE PLAYER IDS'
    END AS identity_match_status

FROM commanders_current_skill_roster_2026 AS roster

LEFT JOIN current_roster_match_counts AS match_counts
    ON roster.full_name = match_counts.full_name;


-- ------------------------------------------------------------
-- 6. Keep only identities with exactly one matched player ID
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_unique_identity AS

SELECT
    candidates.full_name,
    candidates.position,
    candidates.expected_pbp_name,

    MAX(
        candidates.player_id
    ) AS player_id

FROM current_roster_candidate_matches AS candidates

INNER JOIN current_roster_match_counts AS match_counts
    ON candidates.full_name = match_counts.full_name

WHERE match_counts.candidate_player_ids = 1

GROUP BY
    candidates.full_name,
    candidates.position,
    candidates.expected_pbp_name;


-- ------------------------------------------------------------
-- 7. Create league-wide skill-player opportunities
--
-- This lets us evaluate current Washington veterans even when
-- their 2024-2025 production occurred for another NFL team.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW league_skill_player_opportunities AS


-- ============================================================
-- Designed carries
-- ============================================================

SELECT
    season,
    week,
    game_id,
    game_date,
    offense_team,
    defense_team,
    play_id,

    rusher_player_id AS player_id,
    rusher_player_name AS player_name,

    'CARRY' AS opportunity_type,

    1 AS carry,
    0 AS target,
    0 AS reception,

    COALESCE(
        yards_gained,
        0
    ) AS player_yards,

    epa AS play_epa,
    success AS play_success,

    COALESCE(
        first_down,
        0
    ) AS first_down,

    COALESCE(
        touchdown,
        0
    ) AS touchdown,

    CASE
        WHEN COALESCE(yards_gained, 0) >= 10
            THEN 1
        ELSE 0
    END AS explosive_play,

    CASE
        WHEN yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS red_zone_opportunity

FROM analysis_plays

WHERE play_call = 'RUN'
  AND rusher_player_id IS NOT NULL
  AND rusher_player_name IS NOT NULL


UNION ALL


-- ============================================================
-- Receiver targets
-- ============================================================

SELECT
    season,
    week,
    game_id,
    game_date,
    offense_team,
    defense_team,
    play_id,

    receiver_player_id AS player_id,
    receiver_player_name AS player_name,

    'TARGET' AS opportunity_type,

    0 AS carry,
    1 AS target,

    CASE
        WHEN COALESCE(complete_pass, 0) = 1
            THEN 1
        ELSE 0
    END AS reception,

    CASE
        WHEN COALESCE(complete_pass, 0) = 1
            THEN COALESCE(yards_gained, 0)
        ELSE 0
    END AS player_yards,

    epa AS play_epa,
    success AS play_success,

    COALESCE(
        first_down,
        0
    ) AS first_down,

    COALESCE(
        touchdown,
        0
    ) AS touchdown,

    CASE
        WHEN
            COALESCE(complete_pass, 0) = 1
            AND COALESCE(yards_gained, 0) >= 20
            THEN 1
        ELSE 0
    END AS explosive_play,

    CASE
        WHEN yardline_100 <= 20
            THEN 1
        ELSE 0
    END AS red_zone_opportunity

FROM analysis_plays

WHERE COALESCE(pass_attempt, 0) = 1
  AND receiver_player_id IS NOT NULL
  AND receiver_player_name IS NOT NULL;


-- ------------------------------------------------------------
-- 8. Show each current player's historical team usage
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_team_history AS

SELECT
    identities.full_name,
    identities.position,
    opportunities.season,
    opportunities.offense_team,

    COUNT(
        DISTINCT opportunities.game_id
    ) AS games,

    SUM(
        opportunities.carry
    ) AS carries,

    SUM(
        opportunities.target
    ) AS targets,

    SUM(
        opportunities.reception
    ) AS receptions,

    COUNT(*) AS total_opportunities,

    ROUND(
        SUM(opportunities.player_yards),
        0
    ) AS total_yards,

    ROUND(
        AVG(opportunities.play_epa),
        3
    ) AS epa_per_opportunity,

    ROUND(
        AVG(opportunities.play_success),
        3
    ) AS success_rate

FROM current_roster_unique_identity AS identities

INNER JOIN league_skill_player_opportunities AS opportunities
    ON identities.player_id = opportunities.player_id

WHERE identities.position IN ('RB', 'WR', 'TE')

GROUP BY
    identities.full_name,
    identities.position,
    opportunities.season,
    opportunities.offense_team;


-- ------------------------------------------------------------
-- 9. Summarize 2024-2025 performance for every current skill
--    player.
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_historical_skill_summary_base AS

SELECT
    roster.roster_snapshot_date,
    roster.full_name,
    roster.position,
    roster.experience_years,
    roster.is_rookie,

    identity_audit.identity_match_status,
    unique_identity.player_id,

    COUNT(
        DISTINCT opportunities.game_id
    ) AS games,

    SUM(
        CASE
            WHEN opportunities.opportunity_type = 'CARRY'
                THEN 1
            ELSE 0
        END
    ) AS carries,

    SUM(
        CASE
            WHEN opportunities.opportunity_type = 'TARGET'
                THEN 1
            ELSE 0
        END
    ) AS targets,

    SUM(
        opportunities.reception
    ) AS receptions,

    COUNT(
        opportunities.play_id
    ) AS total_opportunities,

    COALESCE(
        ROUND(
            SUM(opportunities.player_yards),
            0
        ),
        0
    ) AS total_yards,

    COALESCE(
        ROUND(
            SUM(
                CASE
                    WHEN opportunities.opportunity_type = 'CARRY'
                        THEN opportunities.player_yards
                    ELSE 0
                END
            ),
            0
        ),
        0
    ) AS rushing_yards,

    COALESCE(
        ROUND(
            SUM(
                CASE
                    WHEN opportunities.opportunity_type = 'TARGET'
                        THEN opportunities.player_yards
                    ELSE 0
                END
            ),
            0
        ),
        0
    ) AS receiving_yards,

    ROUND(
        AVG(opportunities.play_epa),
        3
    ) AS epa_per_opportunity,

    ROUND(
        AVG(
            CASE
                WHEN opportunities.opportunity_type = 'CARRY'
                    THEN opportunities.play_epa
                ELSE NULL
            END
        ),
        3
    ) AS epa_per_carry,

    ROUND(
        AVG(
            CASE
                WHEN opportunities.opportunity_type = 'TARGET'
                    THEN opportunities.play_epa
                ELSE NULL
            END
        ),
        3
    ) AS epa_per_target,

    ROUND(
        AVG(opportunities.play_success),
        3
    ) AS success_rate,

    ROUND(
        SUM(opportunities.first_down) * 1.0
        / NULLIF(COUNT(opportunities.play_id), 0),
        3
    ) AS first_down_rate,

    COALESCE(
        SUM(opportunities.touchdown),
        0
    ) AS touchdowns,

    COALESCE(
        SUM(opportunities.explosive_play),
        0
    ) AS explosive_plays,

    COALESCE(
        SUM(opportunities.red_zone_opportunity),
        0
    ) AS red_zone_opportunities,

    ROUND(
        SUM(
            CASE
                WHEN opportunities.opportunity_type = 'CARRY'
                    THEN opportunities.player_yards
                ELSE 0
            END
        ) * 1.0
        / NULLIF(
            SUM(
                CASE
                    WHEN opportunities.opportunity_type = 'CARRY'
                        THEN 1
                    ELSE 0
                END
            ),
            0
        ),
        2
    ) AS yards_per_carry,

    ROUND(
        SUM(
            CASE
                WHEN opportunities.opportunity_type = 'TARGET'
                    THEN opportunities.player_yards
                ELSE 0
            END
        ) * 1.0
        / NULLIF(
            SUM(
                CASE
                    WHEN opportunities.opportunity_type = 'TARGET'
                        THEN 1
                    ELSE 0
                END
            ),
            0
        ),
        2
    ) AS yards_per_target,

    MAX(
        CASE
            WHEN
                opportunities.season = 2025
                AND opportunities.offense_team = 'WAS'
                THEN 1
            ELSE 0
        END
    ) AS has_2025_washington_opportunity_sample,

    MAX(
        CASE
            WHEN
                opportunities.season = 2025
                AND opportunities.offense_team <> 'WAS'
                THEN 1
            ELSE 0
        END
    ) AS has_2025_other_team_opportunity_sample

FROM commanders_current_skill_roster_2026 AS roster

LEFT JOIN current_roster_identity_audit AS identity_audit
    ON roster.full_name = identity_audit.full_name

LEFT JOIN current_roster_unique_identity AS unique_identity
    ON roster.full_name = unique_identity.full_name

LEFT JOIN league_skill_player_opportunities AS opportunities
    ON unique_identity.player_id = opportunities.player_id

WHERE roster.position IN ('RB', 'WR', 'TE')

GROUP BY
    roster.roster_snapshot_date,
    roster.full_name,
    roster.position,
    roster.experience_years,
    roster.is_rookie,
    identity_audit.identity_match_status,
    unique_identity.player_id;


-- ------------------------------------------------------------
-- 10. Add roster context and sample confidence
-- ------------------------------------------------------------

CREATE OR REPLACE VIEW current_roster_historical_skill_summary AS

SELECT
    summary.*,

    CASE
        WHEN is_rookie
            THEN '2026 ROOKIE'

        WHEN has_2025_washington_opportunity_sample = 1
            THEN 'RETURNING WASHINGTON CONTRIBUTOR'

        WHEN has_2025_other_team_opportunity_sample = 1
            THEN 'VETERAN WITH 2025 OTHER-TEAM SAMPLE'

        WHEN total_opportunities > 0
            THEN 'VETERAN WITH ONLY 2024 SAMPLE'

        ELSE 'NO 2024-2025 OFFENSIVE OPPORTUNITY SAMPLE'
    END AS current_roster_context,

    CASE
        WHEN total_opportunities >= 100
             AND games >= 12
            THEN 'HIGH'

        WHEN total_opportunities >= 50
             AND games >= 8
            THEN 'MEDIUM'

        WHEN total_opportunities >= 20
             AND games >= 4
            THEN 'LOW'

        ELSE 'INSUFFICIENT'
    END AS historical_sample_confidence

FROM current_roster_historical_skill_summary_base AS summary;


-- ------------------------------------------------------------
-- 11. Export the roster audit files
-- ------------------------------------------------------------

COPY (
    SELECT *
    FROM current_roster_identity_audit

    ORDER BY
        position,
        full_name
)
TO 'outputs/current_roster_identity_audit.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM current_roster_candidate_matches

    ORDER BY
        position,
        full_name,
        player_id
)
TO 'outputs/current_roster_candidate_matches.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM current_roster_team_history

    ORDER BY
        position,
        full_name,
        season,
        offense_team
)
TO 'outputs/current_roster_team_history.csv'
WITH (
    HEADER,
    DELIMITER ','
);


COPY (
    SELECT *
    FROM current_roster_historical_skill_summary

    ORDER BY
        position,
        total_opportunities DESC,
        full_name
)
TO 'outputs/current_roster_historical_skill_summary.csv'
WITH (
    HEADER,
    DELIMITER ','
);


-- ------------------------------------------------------------
-- 12. Display identity problems requiring review
-- ------------------------------------------------------------

SELECT
    full_name,
    position,
    expected_pbp_name,
    candidate_player_ids,
    identity_match_status,
    identity_note

FROM current_roster_identity_audit

WHERE identity_match_status <> 'UNIQUE MATCH'

ORDER BY
    position,
    full_name;


-- ------------------------------------------------------------
-- 13. Display the current skill-player historical summary
-- ------------------------------------------------------------

SELECT
    full_name,
    position,
    current_roster_context,
    games,
    carries,
    targets,
    total_opportunities,
    total_yards,
    epa_per_opportunity,
    success_rate,
    historical_sample_confidence

FROM current_roster_historical_skill_summary

ORDER BY
    position,
    total_opportunities DESC,
    full_name;