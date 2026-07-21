-- ============================================================
-- Washington Commanders Offensive Self-Scout
-- Step 8: Refresh the current 2026 skill-player roster
-- ============================================================


-- ------------------------------------------------------------
-- 1. Add Ja'Corey Brooks
--
-- Brooks is a first-year NFL player but is not a 2026 rookie.
-- No verified 2024-2025 offensive play-by-play sample is
-- expected, so no abbreviated PBP name is assigned.
-- ------------------------------------------------------------

DELETE FROM commanders_current_skill_roster_2026

WHERE full_name = 'Ja''Corey Brooks';


INSERT INTO commanders_current_skill_roster_2026 (
    roster_snapshot_date,
    full_name,
    position,
    expected_pbp_name,
    experience_years,
    is_rookie,
    identity_note
)

VALUES (
    DATE '2026-07-20',
    'Ja''Corey Brooks',
    'WR',
    NULL,
    1,
    FALSE,
    'First-year player; no verified 2024-2025 NFL offensive sample'
);


-- ------------------------------------------------------------
-- 2. Keep a consistent roster snapshot date
-- ------------------------------------------------------------

UPDATE commanders_current_skill_roster_2026

SET roster_snapshot_date = DATE '2026-07-20';


-- ------------------------------------------------------------
-- 3. Re-export the identity audit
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


-- ------------------------------------------------------------
-- 4. Re-export candidate identity matches
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- 5. Re-export team histories
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- 6. Re-export the historical skill-player summary
-- ------------------------------------------------------------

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
-- 7. Validate the complete position counts
--
-- Expected:
--     QB = 4
--     RB = 6
--     TE = 7
--     WR = 12
-- ------------------------------------------------------------

SELECT
    position,
    COUNT(*) AS players

FROM commanders_current_skill_roster_2026

GROUP BY position

ORDER BY position;


-- ------------------------------------------------------------
-- 8. Display identities that do not have unique PBP matches
-- ------------------------------------------------------------

SELECT
    full_name,
    position,
    experience_years,
    is_rookie,
    identity_match_status,
    identity_note

FROM current_roster_identity_audit

WHERE identity_match_status <> 'UNIQUE MATCH'

ORDER BY
    position,
    full_name;