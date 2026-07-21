# Washington Commanders Offensive Decision Support System

An injury-adjusted NFL offensive self-scout and 2026 decision-support dashboard built with SQL, DuckDB, Python, Streamlit, Pandas, and Altair.

This project analyzes Washington Commanders offensive performance under the current coaching regime and estimates whether passing or rushing has historically produced greater value in specific game situations.

## Live Dashboard

The public Streamlit dashboard link will be added here after deployment.

## Project Overview

The project evaluates Washington’s offensive decision-making using 2024 and 2025 NFL play-by-play data.

It accounts for several factors that make basic run-versus-pass comparisons misleading:

- Jayden Daniels’ availability and injury-affected games
- Backup quarterback usage
- Down and distance
- Field position
- Score differential
- Opponent defensive strength
- Defensive roster continuity
- Defensive coaching changes
- Current Washington roster changes
- Small situational sample sizes

The finished dashboard provides both historical self-scouting and opponent-adjusted 2026 decision-support estimates.

## Main Questions

The project was designed to answer questions such as:

- Did Washington perform better passing or rushing in a particular situation?
- How did the offense perform with Jayden Daniels compared with backup quarterbacks?
- Which players received the most opportunities with Daniels available?
- How reliable is each historical result?
- Which 2026 opponents appear most difficult against the pass or run?
- How should roster and coaching turnover affect confidence in historical defensive ratings?
- Which play type projects to have the greater EPA advantage against each opponent?

## Key Features

### Injury-Adjusted Quarterback Context

Washington plays are separated into:

- Daniels — strict healthy sample
- Daniels — available or returning from injury
- Daniels — injury-affected
- Backup quarterbacks

Manually reviewed health context is combined with play-level quarterback identification to prevent injured and backup-heavy games from being treated as equivalent to healthy Daniels games.

### Situational Run/Pass Analysis

Passing and rushing are compared within matching situations based on:

- Down
- Distance group
- Field zone
- Score situation
- Quarterback context

The analysis includes:

- EPA per play
- Success rate
- Yards per play
- First-down rate
- Touchdown rate
- Sample size
- Games represented
- Confidence level

### League Baselines

Washington’s performance is compared with league-wide results from similar situations.

Small Washington samples are blended with league baselines instead of being treated as fully reliable.

### Player Usage and Efficiency

The player self-scout measures:

- Carries
- Targets
- Receptions
- Total opportunities
- Opportunity share
- Carry share
- Target share
- EPA per opportunity
- Success rate
- Explosive-play rate
- Red-zone opportunities
- Usage with Daniels versus backup quarterbacks

### Current Roster Bridge

The project connects historical performance to Washington’s current offensive roster.

Players are classified as:

- Returning Washington contributors
- Veteran additions
- Rookies
- Players without a recent NFL offensive sample

Veteran historical production is pulled from previous teams when available.

### Defensive Strength Model

Opponent defensive strength is calculated using situation-adjusted EPA.

Historical season weights were selected through backtesting:

- 2024: 35%
- 2025: 65%

These weights were chosen by testing how well earlier defensive performance predicted the following season.

### Offseason Reliability Layer

Historical defensive ratings are adjusted toward league average when an opponent has:

- Low returning defensive snap share
- Major roster turnover
- A new defensive coordinator
- A new head coach and defensive system

The model does not automatically assume every addition improves a defense or every departure weakens it.

Instead, roster and coaching turnover reduce confidence in the historical rating.

### 2026 Decision Support

The final model combines:

- Washington’s Daniels-available performance
- League situational baselines
- Sample-size shrinkage
- Opponent pass-defense strength
- Opponent run-defense strength
- Roster continuity
- Coaching continuity

Each situation receives:

- Projected pass EPA
- Projected run EPA
- Projected pass-over-run advantage
- Play-call signal
- Confidence rating
- Explanation of the recommendation

## Dashboard Pages

The Streamlit dashboard includes:

1. **Season Overview**
   - Full 2026 schedule
   - Opponent difficulty
   - Overall pass/run projections
   - Schedule-level summary

2. **Weekly Game Plan**
   - Opponent-specific pass and run projections
   - Defensive rankings
   - Roster continuity
   - Coaching context

3. **Situational Explorer**
   - Down and distance filters
   - Field-position filters
   - Score-situation filters
   - Projected pass/run EPA comparison
   - Confidence levels

4. **Player Self-Scout**
   - Player usage
   - Efficiency
   - Opportunity shares
   - Daniels-versus-backup splits

5. **Methodology**
   - Model assumptions
   - Injury classifications
   - Defensive-weight backtest
   - Limitations

## Technologies

- SQL
- DuckDB
- Python
- Streamlit
- Pandas
- Altair
- NFLverse play-by-play data
- NFLverse roster data
- NFLverse snap-count data
- NFLverse draft data

## SQL Skills Demonstrated

This project uses:

- Relational table design
- Views
- Common table expressions
- Window functions
- Conditional aggregation
- Ranking functions
- Joins
- Full outer joins
- Cross joins
- Data cleaning
- Identifier matching
- Date handling
- Percentile rankings
- Backtesting
- CSV exports
- Reusable analytical pipelines

## Project Structure

```text
commanders-offensive-self-scout/
├── app.py
├── requirements.txt
├── README.md
├── .gitignore
├── database/
│   └── commanders.duckdb
├── outputs/
│   ├── commanders_2026_game_plan_overview.csv
│   ├── commanders_2026_situational_decision_support.csv
│   ├── commanders_2026_decision_support_summary.csv
│   ├── commanders_skill_player_usage_summary.csv
│   ├── commanders_player_qb_split.csv
│   └── additional model outputs
└── sql/
    ├── 01_import_play_by_play.sql
    ├── 02_build_analysis_views.sql
    ├── 03_build_qb_context.sql
    ├── 04_apply_manual_health_context.sql
    ├── 05_build_core_self_scout.sql
    ├── 06_build_player_self_scout.sql
    ├── 07_build_current_roster_audit.sql
    ├── 08_refresh_current_roster.sql
    ├── 09_build_schedule_strength.sql
    ├── 10_backtest_defensive_weights.sql
    ├── 11_apply_backtested_defensive_weights.sql
    ├── 12_build_offseason_personnel_audit.sql
    ├── 13_build_roster_continuity_audit.sql
    ├── 14_apply_offseason_reliability.sql
    └── 15_build_2026_decision_support.sql