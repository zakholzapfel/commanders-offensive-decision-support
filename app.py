
from __future__ import annotations

from pathlib import Path

import altair as alt
import pandas as pd
import streamlit as st


# ============================================================
# Page configuration
# ============================================================

st.set_page_config(
    page_title="Commanders Offensive Decision Support",
    page_icon="🏈",
    layout="wide",
    initial_sidebar_state="expanded",
)

DATA_DIR = Path("outputs")

REQUIRED_FILES = {
    "game_plan": DATA_DIR / "commanders_2026_game_plan_overview.csv",
    "situational": DATA_DIR / "commanders_2026_situational_decision_support.csv",
    "summary": DATA_DIR / "commanders_2026_decision_support_summary.csv",
    "metadata": DATA_DIR / "decision_support_model_metadata.csv",
}

OPTIONAL_FILES = {
    "player_usage": DATA_DIR / "commanders_skill_player_usage_summary.csv",
    "player_qb_split": DATA_DIR / "commanders_player_qb_split.csv",
    "health_context": DATA_DIR / "commanders_game_qb_context_final.csv",
    "opponent_ratings": DATA_DIR / "opponent_defense_reliability_adjusted_2026.csv",
    "reliability_metadata": DATA_DIR / "offseason_reliability_model_metadata.csv",
    "defensive_metadata": DATA_DIR / "defensive_model_metadata.csv",
}


# ============================================================
# Styling
# ============================================================

st.markdown(
    """
    <style>
        .block-container {
            padding-top: 1.8rem;
            padding-bottom: 3rem;
        }

        .hero {
            padding: 1.4rem 1.6rem;
            border-radius: 16px;
            background:
                linear-gradient(
                    135deg,
                    rgba(90, 20, 35, 0.98),
                    rgba(55, 10, 22, 0.98)
                );
            border: 1px solid rgba(255, 184, 28, 0.55);
            margin-bottom: 1.2rem;
        }

        .hero h1 {
            margin: 0;
            color: #ffffff;
            font-size: 2.1rem;
        }

        .hero p {
            margin: 0.55rem 0 0 0;
            color: #f7e8c6;
            font-size: 1rem;
        }

        .callout {
            padding: 0.9rem 1rem;
            border-left: 5px solid #ffb81c;
            background: rgba(255, 184, 28, 0.10);
            border-radius: 8px;
            margin: 0.6rem 0 1rem 0;
        }

        .small-note {
            color: #6b7280;
            font-size: 0.9rem;
        }

        div[data-testid="stMetric"] {
            border: 1px solid rgba(120, 120, 120, 0.22);
            border-radius: 12px;
            padding: 0.8rem;
        }
    </style>
    """,
    unsafe_allow_html=True,
)


# ============================================================
# Data loading
# ============================================================

@st.cache_data
def load_csv(path: Path) -> pd.DataFrame:
    return pd.read_csv(path)


missing_required = [
    str(path)
    for path in REQUIRED_FILES.values()
    if not path.exists()
]

if missing_required:
    st.error(
        "The dashboard cannot start because required output files are missing:\n\n"
        + "\n".join(f"- `{path}`" for path in missing_required)
    )
    st.stop()

game_plan = load_csv(REQUIRED_FILES["game_plan"])
situational = load_csv(REQUIRED_FILES["situational"])
summary = load_csv(REQUIRED_FILES["summary"])
metadata = load_csv(REQUIRED_FILES["metadata"])

optional_data: dict[str, pd.DataFrame] = {}
for name, path in OPTIONAL_FILES.items():
    if path.exists():
        optional_data[name] = load_csv(path)


# ============================================================
# Data preparation helpers
# ============================================================

def clean_date_column(df: pd.DataFrame, column: str) -> pd.DataFrame:
    cleaned = df.copy()
    if column in cleaned.columns:
        cleaned[column] = pd.to_datetime(
            cleaned[column],
            errors="coerce",
        )
    return cleaned


def format_percent(value: float | int | None, decimals: int = 1) -> str:
    if pd.isna(value):
        return "N/A"
    return f"{float(value) * 100:.{decimals}f}%"


def format_epa(value: float | int | None, decimals: int = 3) -> str:
    if pd.isna(value):
        return "N/A"
    return f"{float(value):+.{decimals}f}"


def display_frame(
    df: pd.DataFrame,
    columns: list[str],
    rename: dict[str, str] | None = None,
    height: int | None = None,
) -> None:
    available = [column for column in columns if column in df.columns]
    displayed = df.loc[:, available].copy()

    if rename:
        displayed = displayed.rename(columns=rename)

    for column in displayed.select_dtypes(include=["object"]).columns:
        displayed[column] = displayed[column].fillna("").astype(str)

    dataframe_kwargs = {
        "width": "stretch",
        "hide_index": True,
    }
    if height is not None:
        dataframe_kwargs["height"] = height

    st.dataframe(
        displayed,
        **dataframe_kwargs,
    )


game_plan = clean_date_column(game_plan, "game_date")
situational = clean_date_column(situational, "game_date")

if "down" in situational.columns:
    situational["down"] = pd.to_numeric(
        situational["down"],
        errors="coerce",
    ).astype("Int64")

summary_row = summary.iloc[0]

signal_order = {
    "STRONG PASS EDGE": 1,
    "PASS LEAN": 2,
    "BALANCED / NO CLEAR EDGE": 3,
    "RUN LEAN": 4,
    "STRONG RUN EDGE": 5,
}

confidence_order = {
    "HIGH": 1,
    "MEDIUM": 2,
    "LOW": 3,
    "MODEL-BASED ONLY": 4,
}


# ============================================================
# Sidebar
# ============================================================

with st.sidebar:
    st.header("About this project")
    st.write(
        "An independent public-data prototype evaluating Washington's "
        "offensive run/pass efficiency under Jayden Daniels and projecting "
        "2026 matchup-specific tendencies."
    )

    st.markdown("---")
    st.subheader("Core data")
    st.write("• NFLverse play-by-play: 2023–2025")
    st.write("• Washington regime sample: 2024–2025")
    st.write("• Manually reviewed quarterback health context")
    st.write("• 2026 roster, schedule, draft, and coaching context")

    st.markdown("---")
    st.caption(
        "This is an independent portfolio project. It is not an official "
        "Washington Commanders product and does not use private team data."
    )


# ============================================================
# Header and navigation
# ============================================================

st.markdown(
    """
    <div class="hero">
        <h1>Washington Commanders Offensive Decision Support</h1>
        <p>
            Public-data self-scout, quarterback-health adjustment,
            opponent modeling, and situational run/pass analysis.
        </p>
    </div>
    """,
    unsafe_allow_html=True,
)

tabs = st.tabs(
    [
        "Season Overview",
        "Weekly Matchup",
        "Situational Explorer",
        "Player Self-Scout",
        "Methodology",
    ]
)


# ============================================================
# Tab 1: Season overview
# ============================================================

with tabs[0]:
    st.subheader("2026 season-level efficiency outlook")

    st.markdown(
        """
        <div class="callout">
            <strong>How to read this:</strong>
            The overall pass/run comparison is a directional efficiency
            baseline—not a recommendation to pass on every play. The
            Situational Explorer is the more actionable part of the model.
        </div>
        """,
        unsafe_allow_html=True,
    )

    metric_columns = st.columns(5)

    metric_columns[0].metric(
        "Scheduled games",
        int(summary_row["scheduled_games"]),
        border=True,
    )
    metric_columns[1].metric(
        "Avg. projected pass EPA",
        format_epa(summary_row["average_projected_pass_epa"]),
        border=True,
    )
    metric_columns[2].metric(
        "Avg. projected run EPA",
        format_epa(summary_row["average_projected_run_epa"]),
        border=True,
    )
    metric_columns[3].metric(
        "Projected pass advantage",
        format_epa(summary_row["average_projected_pass_advantage"]),
        border=True,
    )
    metric_columns[4].metric(
        "Strong pass-edge games",
        int(summary_row["strong_pass_edge_games"]),
        border=True,
    )

    st.markdown("### Projected EPA by week")

    chart_data = game_plan[
        [
            "week",
            "opponent",
            "projected_pass_epa",
            "projected_run_epa",
        ]
    ].copy()

    chart_data["matchup"] = (
        "Week "
        + chart_data["week"].astype(str)
        + " — "
        + chart_data["opponent"].astype(str)
    )

    chart_long = chart_data.melt(
        id_vars=["week", "opponent", "matchup"],
        value_vars=[
            "projected_pass_epa",
            "projected_run_epa",
        ],
        var_name="play_type",
        value_name="projected_epa",
    )

    chart_long["play_type"] = chart_long["play_type"].map(
        {
            "projected_pass_epa": "Pass",
            "projected_run_epa": "Run",
        }
    )

    line_chart = (
        alt.Chart(chart_long)
        .mark_line(point=True, strokeWidth=3)
        .encode(
            x=alt.X(
                "week:O",
                title="Week",
                sort=sorted(game_plan["week"].unique().tolist()),
            ),
            y=alt.Y(
                "projected_epa:Q",
                title="Projected EPA per play",
            ),
            color=alt.Color(
                "play_type:N",
                title="Play type",
                scale=alt.Scale(
                    domain=["Pass", "Run"],
                    range=["#5A141F", "#FFB81C"],
                ),
            ),
            tooltip=[
                alt.Tooltip("matchup:N", title="Matchup"),
                alt.Tooltip("play_type:N", title="Play type"),
                alt.Tooltip(
                    "projected_epa:Q",
                    title="Projected EPA",
                    format="+.3f",
                ),
            ],
        )
        .properties(height=360)
    )

    zero_rule = (
        alt.Chart(pd.DataFrame({"zero": [0]}))
        .mark_rule(strokeDash=[5, 5], opacity=0.55)
        .encode(y="zero:Q")
    )

    st.altair_chart(
        line_chart + zero_rule,
        width="stretch",
    )

    st.markdown("### Week-by-week game-plan overview")

    overview_table = game_plan.copy()
    overview_table["projected_pass_epa"] = overview_table[
        "projected_pass_epa"
    ].round(3)
    overview_table["projected_run_epa"] = overview_table[
        "projected_run_epa"
    ].round(3)
    overview_table["projected_pass_over_run_epa"] = overview_table[
        "projected_pass_over_run_epa"
    ].round(3)

    display_frame(
        overview_table,
        columns=[
            "week",
            "opponent_name",
            "site_type",
            "adjusted_overall_difficulty_label",
            "projected_pass_epa",
            "projected_run_epa",
            "projected_pass_over_run_epa",
            "overall_game_plan_signal",
            "opponent_profile_confidence",
        ],
        rename={
            "week": "Week",
            "opponent_name": "Opponent",
            "site_type": "Site",
            "adjusted_overall_difficulty_label": "Opponent difficulty",
            "projected_pass_epa": "Pass EPA",
            "projected_run_epa": "Run EPA",
            "projected_pass_over_run_epa": "Pass minus run EPA",
            "overall_game_plan_signal": "Overall efficiency signal",
            "opponent_profile_confidence": "Opponent profile confidence",
        },
        height=520,
    )


# ============================================================
# Tab 2: Weekly matchup
# ============================================================

with tabs[1]:
    st.subheader("Weekly opponent profile")

    week_options = game_plan.sort_values("week")["week"].tolist()
    week_labels = {
        int(row.week): (
            f"Week {int(row.week)} — {row.opponent_name} "
            f"({row.site_type.title()})"
        )
        for row in game_plan.itertuples()
    }

    selected_week = st.selectbox(
        "Select a game",
        options=week_options,
        format_func=lambda value: week_labels[int(value)],
        width="stretch",
    )

    matchup = game_plan.loc[
        game_plan["week"] == selected_week
    ].iloc[0]

    matchup_columns = st.columns(4)
    matchup_columns[0].metric(
        "Opponent",
        matchup["opponent_name"],
        border=True,
    )
    matchup_columns[1].metric(
        "Overall difficulty",
        matchup["adjusted_overall_difficulty_label"],
        border=True,
    )
    matchup_columns[2].metric(
        "Opponent reliability",
        matchup["opponent_profile_confidence"],
        border=True,
    )
    matchup_columns[3].metric(
        "Projected efficiency edge",
        matchup["overall_game_plan_signal"],
        border=True,
    )

    left, right = st.columns([1.1, 1])

    with left:
        matchup_chart_df = pd.DataFrame(
            {
                "Play type": ["Pass", "Run"],
                "Projected EPA": [
                    matchup["projected_pass_epa"],
                    matchup["projected_run_epa"],
                ],
            }
        )

        matchup_chart = (
            alt.Chart(matchup_chart_df)
            .mark_bar(cornerRadiusTopLeft=5, cornerRadiusTopRight=5)
            .encode(
                x=alt.X(
                    "Play type:N",
                    sort=["Pass", "Run"],
                    title=None,
                ),
                y=alt.Y(
                    "Projected EPA:Q",
                    title="Projected EPA per play",
                ),
                color=alt.Color(
                    "Play type:N",
                    legend=None,
                    scale=alt.Scale(
                        domain=["Pass", "Run"],
                        range=["#5A141F", "#FFB81C"],
                    ),
                ),
                tooltip=[
                    "Play type:N",
                    alt.Tooltip(
                        "Projected EPA:Q",
                        format="+.3f",
                    ),
                ],
            )
            .properties(height=320)
        )

        st.altair_chart(
            matchup_chart + zero_rule,
            width="stretch",
        )

    with right:
        st.markdown("#### Matchup details")
        st.write(f"**Venue:** {matchup['venue']}")
        st.write(f"**Kickoff:** {matchup['kickoff_time']}")
        st.write(
            "**Projected pass minus run EPA:** "
            f"{format_epa(matchup['projected_pass_over_run_epa'])}"
        )
        st.write(
            "**Pass-defense rank among scheduled opponents:** "
            f"{int(matchup['adjusted_pass_rank_among_scheduled_opponents'])}"
        )
        st.write(
            "**Run-defense rank among scheduled opponents:** "
            f"{int(matchup['adjusted_run_rank_among_scheduled_opponents'])}"
        )
        st.write(
            "**Returning defensive snap share:** "
            f"{format_percent(matchup['returning_defensive_snap_share'])}"
        )
        st.write(
            f"**Defensive coordinator:** "
            f"{matchup['defensive_coordinator']}"
        )
        st.write(
            f"**Coaching context:** "
            f"{matchup['coaching_change_category']}"
        )
        st.info(matchup["opponent_style_note"])


# ============================================================
# Tab 3: Situational explorer
# ============================================================

with tabs[2]:
    st.subheader("Situational run/pass explorer")

    st.write(
        "Choose a game situation to compare projected pass and run EPA. "
        "Confidence reflects Washington sample size and opponent-profile "
        "reliability."
    )

    selector_columns = st.columns(5)

    situation_week = selector_columns[0].selectbox(
        "Game",
        options=week_options,
        format_func=lambda value: week_labels[int(value)],
        key="situation_week",
    )

    week_situations = situational.loc[
        situational["week"] == situation_week
    ].copy()

    available_downs = sorted(
        [
            int(value)
            for value in week_situations["down"].dropna().unique()
        ]
    )

    selected_down = selector_columns[1].selectbox(
        "Down",
        options=available_downs,
        index=(
            available_downs.index(2)
            if 2 in available_downs
            else 0
        ),
    )

    down_situations = week_situations.loc[
        week_situations["down"] == selected_down
    ].copy()

    distance_options = sorted(
        down_situations["distance_group"].dropna().unique().tolist()
    )
    selected_distance = selector_columns[2].selectbox(
        "Distance",
        options=distance_options,
        index=(
            distance_options.index("MEDIUM")
            if "MEDIUM" in distance_options
            else 0
        ),
    )

    distance_situations = down_situations.loc[
        down_situations["distance_group"] == selected_distance
    ].copy()

    field_options = sorted(
        distance_situations["field_zone"].dropna().unique().tolist()
    )
    selected_field = selector_columns[3].selectbox(
        "Field zone",
        options=field_options,
        index=(
            field_options.index("OWN TERRITORY")
            if "OWN TERRITORY" in field_options
            else 0
        ),
    )

    field_situations = distance_situations.loc[
        distance_situations["field_zone"] == selected_field
    ].copy()

    score_options = sorted(
        field_situations["score_situation"].dropna().unique().tolist()
    )
    selected_score = selector_columns[4].selectbox(
        "Score state",
        options=score_options,
        index=(
            score_options.index("WITHIN 7")
            if "WITHIN 7" in score_options
            else 0
        ),
    )

    selected_rows = field_situations.loc[
        field_situations["score_situation"] == selected_score
    ]

    if selected_rows.empty:
        st.warning("No matching situation is available.")
    else:
        situation = selected_rows.iloc[0]

        result_columns = st.columns(5)
        result_columns[0].metric(
            "Projected pass EPA",
            format_epa(situation["projected_pass_epa"]),
            border=True,
        )
        result_columns[1].metric(
            "Projected run EPA",
            format_epa(situation["projected_run_epa"]),
            border=True,
        )
        result_columns[2].metric(
            "Pass minus run EPA",
            format_epa(situation["projected_pass_over_run_epa"]),
            border=True,
        )
        result_columns[3].metric(
            "Model signal",
            situation["projected_play_call_signal"],
            border=True,
        )
        result_columns[4].metric(
            "Decision confidence",
            situation["decision_confidence"],
            border=True,
        )

        st.info(situation["recommendation_explanation"])
        st.caption(situation["confidence_explanation"])

        evidence_left, evidence_right = st.columns(2)

        with evidence_left:
            st.markdown("#### Washington historical evidence")
            evidence = pd.DataFrame(
                {
                    "Play type": ["Pass", "Run"],
                    "Plays": [
                        situation["washington_pass_plays"],
                        situation["washington_run_plays"],
                    ],
                    "Games": [
                        situation["washington_pass_games"],
                        situation["washington_run_games"],
                    ],
                    "Historical EPA": [
                        situation["washington_pass_epa"],
                        situation["washington_run_epa"],
                    ],
                    "Evidence weight": [
                        situation["washington_pass_evidence_weight"],
                        situation["washington_run_evidence_weight"],
                    ],
                }
            )
            st.dataframe(
                evidence,
                width="stretch",
                hide_index=True,
            )

        with evidence_right:
            st.markdown("#### League and opponent context")
            context = pd.DataFrame(
                {
                    "Play type": ["Pass", "Run"],
                    "League EPA": [
                        situation["league_pass_epa"],
                        situation["league_run_epa"],
                    ],
                    "Blended offensive EPA": [
                        situation["blended_pass_offensive_epa"],
                        situation["blended_run_offensive_epa"],
                    ],
                    "Opponent defensive value": [
                        situation[
                            "reliability_adjusted_pass_defensive_value"
                        ],
                        situation[
                            "reliability_adjusted_run_defensive_value"
                        ],
                    ],
                    "Projected EPA": [
                        situation["projected_pass_epa"],
                        situation["projected_run_epa"],
                    ],
                }
            )
            st.dataframe(
                context,
                width="stretch",
                hide_index=True,
            )

    st.markdown("---")
    st.markdown("### Browse all modeled situations")

    browse_columns = st.columns(3)

    confidence_filter = browse_columns[0].multiselect(
        "Confidence",
        options=[
            "HIGH",
            "MEDIUM",
            "LOW",
            "MODEL-BASED ONLY",
        ],
        default=["HIGH", "MEDIUM", "LOW"],
    )

    signal_filter = browse_columns[1].multiselect(
        "Signal",
        options=list(signal_order.keys()),
        default=list(signal_order.keys()),
    )

    opponent_filter = browse_columns[2].multiselect(
        "Opponent",
        options=sorted(
            situational["opponent_name"].dropna().unique().tolist()
        ),
        default=[],
        placeholder="All opponents",
    )

    browsed = situational.loc[
        situational["decision_confidence"].isin(confidence_filter)
        & situational["projected_play_call_signal"].isin(signal_filter)
    ].copy()

    if opponent_filter:
        browsed = browsed.loc[
            browsed["opponent_name"].isin(opponent_filter)
        ]

    browsed["confidence_sort"] = browsed[
        "decision_confidence"
    ].map(confidence_order)
    browsed["signal_sort"] = browsed[
        "projected_play_call_signal"
    ].map(signal_order)

    browsed = browsed.sort_values(
        [
            "confidence_sort",
            "week",
            "signal_sort",
            "down",
        ]
    )

    st.caption(f"{len(browsed):,} situations match the filters.")

    display_frame(
        browsed,
        columns=[
            "week",
            "opponent_name",
            "down",
            "distance_group",
            "field_zone",
            "score_situation",
            "washington_pass_plays",
            "washington_run_plays",
            "projected_pass_epa",
            "projected_run_epa",
            "projected_pass_over_run_epa",
            "projected_play_call_signal",
            "decision_confidence",
        ],
        rename={
            "week": "Week",
            "opponent_name": "Opponent",
            "down": "Down",
            "distance_group": "Distance",
            "field_zone": "Field zone",
            "score_situation": "Score state",
            "washington_pass_plays": "WAS pass plays",
            "washington_run_plays": "WAS run plays",
            "projected_pass_epa": "Projected pass EPA",
            "projected_run_epa": "Projected run EPA",
            "projected_pass_over_run_epa": "Pass minus run EPA",
            "projected_play_call_signal": "Signal",
            "decision_confidence": "Confidence",
        },
        height=520,
    )

    st.download_button(
        "Download filtered situations",
        data=browsed.drop(
            columns=["confidence_sort", "signal_sort"],
            errors="ignore",
        ).to_csv(index=False),
        file_name="filtered_commanders_situations.csv",
        mime="text/csv",
    )


# ============================================================
# Tab 4: Player self-scout
# ============================================================

with tabs[3]:
    st.subheader("Player usage and quarterback-context analysis")

    if (
        "player_usage" not in optional_data
        or "player_qb_split" not in optional_data
    ):
        st.info(
            "Player self-scout files were not found. Add "
            "`outputs/commanders_skill_player_usage_summary.csv` and "
            "`outputs/commanders_player_qb_split.csv` to enable this tab."
        )
    else:
        player_usage = optional_data["player_usage"].copy()
        player_split = optional_data["player_qb_split"].copy()

        sample_options = player_usage[
            "sample_context"
        ].dropna().unique().tolist()

        preferred_sample = "DANIELS - AVAILABLE"
        selected_sample = st.selectbox(
            "Quarterback sample",
            options=sample_options,
            index=(
                sample_options.index(preferred_sample)
                if preferred_sample in sample_options
                else 0
            ),
        )

        sample_players = player_usage.loc[
            player_usage["sample_context"] == selected_sample
        ].copy()

        sample_players = sample_players.sort_values(
            ["usage_rank", "player_name"]
        )

        chart_players = sample_players.head(15).copy()

        usage_chart = (
            alt.Chart(chart_players)
            .mark_bar()
            .encode(
                x=alt.X(
                    "total_opportunities:Q",
                    title="Carries + targets",
                ),
                y=alt.Y(
                    "player_name:N",
                    title=None,
                    sort="-x",
                ),
                tooltip=[
                    alt.Tooltip("player_name:N", title="Player"),
                    alt.Tooltip(
                        "total_opportunities:Q",
                        title="Opportunities",
                    ),
                    alt.Tooltip(
                        "opportunity_share:Q",
                        title="Opportunity share",
                        format=".1%",
                    ),
                    alt.Tooltip(
                        "epa_per_opportunity:Q",
                        title="EPA/opportunity",
                        format="+.3f",
                    ),
                ],
            )
            .properties(height=420)
        )

        st.altair_chart(
            usage_chart,
            width="stretch",
        )

        display_frame(
            sample_players,
            columns=[
                "usage_rank",
                "player_name",
                "games",
                "carries",
                "targets",
                "receptions",
                "total_opportunities",
                "opportunity_share",
                "total_yards",
                "epa_per_opportunity",
                "success_rate",
                "explosive_plays",
                "red_zone_opportunities",
                "sample_confidence",
            ],
            rename={
                "usage_rank": "Usage rank",
                "player_name": "Player",
                "games": "Games",
                "carries": "Carries",
                "targets": "Targets",
                "receptions": "Receptions",
                "total_opportunities": "Opportunities",
                "opportunity_share": "Opportunity share",
                "total_yards": "Total yards",
                "epa_per_opportunity": "EPA/opportunity",
                "success_rate": "Success rate",
                "explosive_plays": "Explosive plays",
                "red_zone_opportunities": "Red-zone opportunities",
                "sample_confidence": "Confidence",
            },
            height=500,
        )

        st.markdown("### Daniels versus backup usage")

        st.markdown(
            """
            <div class="callout">
                Quarterback splits are descriptive. Roster availability and
                season timing can also cause usage changes, so they should not
                be interpreted as pure quarterback effects.
            </div>
            """,
            unsafe_allow_html=True,
        )

        split_display = player_split.loc[
            (
                player_split["daniels_opportunities"].fillna(0) >= 10
            )
            & (
                player_split["backup_opportunities"].fillna(0) >= 10
            )
        ].copy()

        split_display = split_display.sort_values(
            "opportunity_share_change_with_daniels",
            key=lambda series: series.abs(),
            ascending=False,
        )

        display_frame(
            split_display,
            columns=[
                "player_name",
                "daniels_opportunities",
                "backup_opportunities",
                "daniels_opportunity_share",
                "backup_opportunity_share",
                "opportunity_share_change_with_daniels",
                "daniels_target_share",
                "backup_target_share",
                "target_share_change_with_daniels",
                "daniels_epa_per_opportunity",
                "backup_epa_per_opportunity",
                "epa_per_opportunity_change_with_daniels",
            ],
            rename={
                "player_name": "Player",
                "daniels_opportunities": "Daniels opportunities",
                "backup_opportunities": "Backup opportunities",
                "daniels_opportunity_share": "Daniels opportunity share",
                "backup_opportunity_share": "Backup opportunity share",
                "opportunity_share_change_with_daniels": "Opportunity-share change",
                "daniels_target_share": "Daniels target share",
                "backup_target_share": "Backup target share",
                "target_share_change_with_daniels": "Target-share change",
                "daniels_epa_per_opportunity": "Daniels EPA/opportunity",
                "backup_epa_per_opportunity": "Backup EPA/opportunity",
                "epa_per_opportunity_change_with_daniels": "EPA/opportunity change",
            },
            height=480,
        )


# ============================================================
# Tab 5: Methodology
# ============================================================

with tabs[4]:
    st.subheader("Methodology and limitations")

    st.markdown(
        """
        This project combines league-wide public play-by-play baselines with
        Washington-specific results. It separates healthy/available Daniels
        plays from injury-affected and backup-quarterback contexts, then
        shrinks small Washington samples toward league averages. Opponent
        strength is based on backtested historical defense, roster continuity,
        and coaching-system reliability.
        """
    )

    st.markdown("### Decision-support assumptions")
    display_frame(
        metadata,
        columns=[
            "model_component",
            "model_setting",
            "explanation",
        ],
        rename={
            "model_component": "Component",
            "model_setting": "Setting",
            "explanation": "Explanation",
        },
        height=430,
    )

    if "reliability_metadata" in optional_data:
        st.markdown("### Offseason reliability assumptions")
        display_frame(
            optional_data["reliability_metadata"],
            columns=[
                "model_component",
                "formula",
                "rationale",
                "was_backtested",
            ],
            rename={
                "model_component": "Component",
                "formula": "Formula",
                "rationale": "Rationale",
                "was_backtested": "Backtested",
            },
        )

    if "defensive_metadata" in optional_data:
        st.markdown("### Defensive-weight validation")
        display_frame(
            optional_data["defensive_metadata"],
            columns=list(optional_data["defensive_metadata"].columns),
        )

    st.markdown("### Important limitations")
    st.write(
        "1. Public play-by-play does not contain Washington's private "
        "assignments, medical evaluations, practice data, or complete "
        "player-tracking information."
    )
    st.write(
        "2. Run/pass comparisons are observational. A higher historical EPA "
        "does not prove that changing a play call would cause the same result."
    )
    st.write(
        "3. Overall efficiency edges should not be read as recommendations "
        "to use one play type on every snap."
    )
    st.write(
        "4. Low-confidence and model-based-only situations rely heavily on "
        "league priors because Washington's comparable sample is limited."
    )
    st.write(
        "5. Current-roster and coaching inputs should be refreshed as the "
        "2026 season approaches."
    )

    st.caption(
        "Independent portfolio project built with Python, SQL, DuckDB, "
        "Pandas, Altair, Streamlit, and public NFLverse data."
    )
