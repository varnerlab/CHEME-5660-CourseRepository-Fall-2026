#!/usr/bin/env python3
"""Simulate Super Bowl LX, Seattle against New England (February 8, 2026), play by play from the players' 2025 plays,
and write the results into Fig-L15b-Simulate-Event-sim.tex and Fig-L15b-Simulate-Event-margins.csv.

Usage, from this folder (about two minutes):
    python3 nfl_game.py PLAY_BY_PLAY_2025.parquet GAMES.csv
The play-by-play file is nflverse's play_by_play_2025.parquet, and the games file is nflverse's games.csv, which holds
the closing moneylines (https://github.com/nflverse/nflverse-data, https://github.com/nflverse/nfldata). nflverse
releases its data under CC-BY 4.0. Neither file is copied into the repository.

The agents, all from the 2025 regular season:
- Each quarterback: his dropbacks (passes, sacks, and scrambles), each with its yards and whether it lost the ball.
- Each team's two lead running backs, and the team's other designed runs: each run's yards and whether it lost the ball.
- Each defense: the dropbacks and runs it allowed.
- Each coach: the team's share of dropbacks on first and second down. On third and fourth down, every coach calls a
  dropback at the share of all 32 teams for the yards to go. On fourth down, every coach follows the choices (go for
  it, kick a field goal, or punt) of all 32 teams in 2025, by field position and yards to go.
- The kickers: one curve of the chance of a made field goal against its distance, fit to all 2025 field goals.

One play: the coach calls a dropback or a run. A dropback draws from the quarterback's dropbacks, and a run picks a
back in proportion to his carries and draws from his runs. With chance 1/2 the draw comes from the plays that the
defense allowed instead. The play moves the ball, the down, and the clock (the mean time of that kind of play in 2025).
A drive ends in a touchdown, a field goal, a punt, a turnover, a turnover on downs, or the end of a half. Punts,
kickoffs, and the penalties that cancel a snap draw from all 2025 punts, kickoffs, and penalties. Left out: timeouts,
the two-minute drill, return touchdowns, and two-point tries. A tie after four quarters goes to overtime, in which each team has the ball once and
then the next score wins.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

N_GAMES, SEED, MIX = 50_000, 5660, 0.5
BAR_CM = 3.0  # the height of the tallest bar of the histogram (cm)
TEAMS = ("SEA", "NE")
NAMES = {"S.Darnold": "Sam Darnold", "K.Walker": "Kenneth Walker III", "Z.Charbonnet": "Zach Charbonnet",
         "D.Maye": "Drake Maye", "T.Henderson": "TreVeyon Henderson", "R.Stevenson": "Rhamondre Stevenson"}
GAME_ID = "2025_22_SEA_NE"


def yard_bin(y):
    """The 10-yard bin (0 to 9) of a distance y (yards) to the opponent's goal line."""
    return min(int((y - 1) // 10), 9)


def togo_bin(togo):
    """The bin of the yards to go on fourth down: 1, 2 to 3, 4 to 6, or 7 or more."""
    if togo <= 1:
        return 0
    if togo <= 3:
        return 1
    if togo <= 6:
        return 2
    return 3


def load(pbp_path):
    """Read the 2025 regular season, and build the pools of plays, the fourth-down choices, and the kicking data."""
    cols = ["game_id", "season_type", "posteam", "defteam", "play_type", "pass", "rush", "passer", "rusher",
            "yards_gained", "interception", "fumble_lost", "incomplete_pass", "down", "ydstogo", "yardline_100",
            "two_point_attempt", "qb_kneel", "qb_spike", "field_goal_result", "kick_distance", "return_yards",
            "touchback", "punt_blocked", "extra_point_result", "game_seconds_remaining", "game_half",
            "fixed_drive", "fixed_drive_result", "drive_start_transition", "penalty", "penalty_team", "penalty_yards",
            "first_down_penalty"]
    df = pd.read_parquet(pbp_path, columns=cols)
    reg = df[df.season_type == "REG"].reset_index(drop=True)

    # the time to the next snap in the same game and half (s), for the clock
    nxt = reg.game_seconds_remaining.shift(-1)
    same = (reg.game_id == reg.game_id.shift(-1)) & (reg.game_half == reg.game_half.shift(-1))
    reg["elapsed"] = np.where(same, reg.game_seconds_remaining - nxt, np.nan)
    ok = reg.elapsed.between(0, 60)

    scrimmage = reg[reg.play_type.isin(["pass", "run"]) & (reg.two_point_attempt == 0) & (reg.qb_kneel == 0)
                    & (reg.qb_spike == 0) & reg.yards_gained.notna()].copy()
    scrimmage["lost"] = ((scrimmage.interception == 1) | (scrimmage.fumble_lost == 1)).astype(int)
    scrimmage["dropback"] = (scrimmage["pass"] == 1).astype(int)
    clock = {
        "incomplete": float(reg.elapsed[ok & reg.play_type.eq("pass") & reg.incomplete_pass.eq(1)].mean()),
        "other": float(reg.elapsed[ok & reg.play_type.isin(["pass", "run"]) & reg.incomplete_pass.eq(0)].mean()),
        "punt": float(reg.elapsed[ok & reg.play_type.eq("punt")].mean()),
        "field_goal": float(reg.elapsed[ok & reg.play_type.eq("field_goal")].mean()),
        "penalty": float(reg.elapsed[ok & reg.play_type.eq("no_play")].mean()),
    }

    # penalties that cancel the snap: the yards for the offense, and whether they give a first down
    pens = reg[reg.play_type.eq("no_play") & reg.penalty.eq(1) & reg.down.notna() & reg.penalty_yards.notna()]
    sign = np.where(pens.penalty_team == pens.posteam, -1, 1)
    penalties = {"rate": len(pens) / (len(scrimmage) + len(pens)),
                 "yards": (sign * pens.penalty_yards.to_numpy(int)).astype(int),
                 "first": ((pens.first_down_penalty == 1).to_numpy() & (sign > 0)).astype(int)}

    def pool(rows):
        """The yards, the lost-ball flag, and the incomplete flag of each play in rows, as integer arrays."""
        return (rows.yards_gained.to_numpy(int), rows.lost.to_numpy(int), rows.incomplete_pass.fillna(0).to_numpy(int))

    teams = {}
    for t in TEAMS:
        off = scrimmage[scrimmage.posteam == t]
        dfn = scrimmage[scrimmage.defteam == t]
        drop = off[off.dropback == 1]
        runs = off[(off.dropback == 0) & (off["rush"] == 1)]
        qb = drop.passer.value_counts().index[0]
        backs = list(runs.rusher.value_counts().index[:2])
        early = off[off.down <= 2]
        team = {
            "qb": qb, "backs": backs,
            "pass_rate": float(early.dropback.mean()),
            "qb_pool": pool(drop[drop.passer == qb]),
            "run_pools": [pool(runs[runs.rusher == b]) for b in backs] + [pool(runs[~runs.rusher.isin(backs)])],
            "run_shares": np.array([float((runs.rusher == b).mean()) for b in backs]
                                   + [float((~runs.rusher.isin(backs)).mean())]),
            "def_drop": pool(dfn[dfn.dropback == 1]),
            "def_run": pool(dfn[(dfn.dropback == 0) & (dfn["rush"] == 1)]),
        }
        teams[t] = team

    # the share of dropbacks on third and fourth down of all 32 teams, by the yards to go
    late = scrimmage[scrimmage.down >= 3]
    late_pass = np.zeros(4)
    for k in range(4):
        rows = late[[togo_bin(t) == k for t in late.ydstogo]]
        late_pass[k] = float(rows.dropback.mean())

    # fourth-down choices of all 32 teams: counts of go, field goal, and punt in each bin
    fourth = reg[(reg.down == 4) & reg.play_type.isin(["pass", "run", "punt", "field_goal"])]
    choice = np.zeros((10, 4, 3))
    for y, togo, kind in zip(fourth.yardline_100, fourth.ydstogo, fourth.play_type):
        k = 0 if kind in ("pass", "run") else (1 if kind == "field_goal" else 2)
        choice[yard_bin(y), togo_bin(togo), k] += 1

    # the field-goal curve: logistic regression of made on the distance, by Newton's method
    fg = reg[reg.field_goal_result.isin(["made", "missed", "blocked"]) & reg.kick_distance.notna()]
    x = fg.kick_distance.to_numpy(float)
    made = (fg.field_goal_result == "made").to_numpy(float)
    X = np.column_stack([np.ones_like(x), x])
    beta = np.zeros(2)
    for k in range(25):
        p = 1.0 / (1.0 + np.exp(-X @ beta))
        beta = beta + np.linalg.solve(X.T @ (X * (p * (1 - p))[:, None]), X.T @ (made - p))
    xp = reg[reg.extra_point_result.isin(["good", "failed", "blocked"])]
    xp_rate = float((xp.extra_point_result == "good").mean())

    # punts by the punter's 10-yard bin: (distance, return yards, touchback)
    punts = reg[(reg.play_type == "punt") & (reg.punt_blocked == 0) & reg.kick_distance.notna()]
    punt_pool = [[] for k in range(10)]
    for y, d, r, tb in zip(punts.yardline_100, punts.kick_distance, punts.return_yards.fillna(0), punts.touchback):
        punt_pool[yard_bin(y)].append((int(d), int(r), int(tb)))

    # the start of each drive after a kickoff (yards to the opponent's goal line)
    starts = reg[reg.drive_start_transition.eq("KICKOFF") & reg.play_type.isin(["pass", "run"])]
    kick_starts = starts.groupby(["game_id", "fixed_drive"]).yardline_100.first().to_numpy(int)

    # real drives per team per game, and the real drive results, for the checks
    drives = reg[reg.fixed_drive.notna() & reg.posteam.notna()].groupby(["game_id", "fixed_drive"]).agg(
        team=("posteam", "first"), result=("fixed_drive_result", "first"))
    real = {"league_drives": len(drives) / (2 * reg.game_id.nunique())}
    for t in TEAMS:
        real[t + "_drives"] = float((drives.team == t).sum() / reg[reg.posteam == t].game_id.nunique())
    real["shares"] = drives.result.value_counts(normalize=True).to_dict()
    return teams, choice, beta, xp_rate, punt_pool, kick_starts, clock, real, penalties, late_pass


class Game:
    """One run of the game: the teams' pools, the coaches' choices, and the kicking data."""

    def __init__(self, rng, teams, choice, beta, xp_rate, punt_pool, kick_starts, clock, penalties, late_pass):
        self.rng, self.teams, self.choice, self.beta, self.penalties = rng, teams, choice, beta, penalties
        self.late_pass = late_pass
        self.xp_rate, self.punt_pool, self.kick_starts, self.clock = xp_rate, punt_pool, kick_starts, clock

    def draw(self, pool):
        k = self.rng.integers(len(pool[0]))
        return pool[0][k], pool[1][k], pool[2][k]

    def snap(self, off, dfn, down, togo):
        """One play of offense off against defense dfn: the yards, the lost-ball flag, and the incomplete flag."""
        team, other = self.teams[off], self.teams[dfn]
        rate = team["pass_rate"] if down <= 2 else self.late_pass[togo_bin(togo)]
        if self.rng.random() < rate:
            if self.rng.random() < MIX:
                return self.draw(other["def_drop"])
            return self.draw(team["qb_pool"])
        if self.rng.random() < MIX:
            return self.draw(other["def_run"])
        back = self.rng.choice(len(team["run_shares"]), p=team["run_shares"])
        return self.draw(team["run_pools"][back])

    def kickoff(self):
        return int(self.kick_starts[self.rng.integers(len(self.kick_starts))])

    def drive(self, off, dfn, y, clock):
        """One drive from y yards to the goal line: the result, the defense's start, and the clock (s) left."""
        down, togo = 1, min(10, y)
        while True:
            if clock <= 0:
                return "end of half", None, clock
            if self.rng.random() < self.penalties["rate"]:
                k = self.rng.integers(len(self.penalties["yards"]))
                yards, first = int(self.penalties["yards"][k]), int(self.penalties["first"][k])
                clock = clock - self.clock["penalty"]
                y = min(max(y - yards, 1), 99)
                togo = togo - yards
                if first == 1 or togo <= 0:
                    down, togo = 1, min(10, y)
                continue
            if down == 4:
                counts = self.choice[yard_bin(y), togo_bin(togo)]
                if counts.sum() == 0:
                    counts = np.array([0.0, 0.0, 1.0])
                k = self.rng.choice(3, p=counts / counts.sum())
                if k == 1:
                    clock = clock - self.clock["field_goal"]
                    distance = y + 18
                    chance = 1.0 / (1.0 + np.exp(-(self.beta[0] + self.beta[1] * distance)))
                    if self.rng.random() < chance:
                        return "field goal", None, clock
                    return "missed field goal", 100 - max(y + 7, 20), clock
                if k == 2:
                    clock = clock - self.clock["punt"]
                    options = self.punt_pool[yard_bin(y)]
                    d, r, tb = options[self.rng.integers(len(options))]
                    if tb == 1 or y - d <= 0:
                        return "punt", 80, clock
                    return "punt", min(max(100 - (y - d + r), 1), 99), clock
            yards, lost, incomplete = self.snap(off, dfn, down, togo)
            clock = clock - (self.clock["incomplete"] if incomplete == 1 else self.clock["other"])
            y_new = y - yards
            if lost == 1:
                if y_new <= 0:
                    return "turnover", 80, clock
                return "turnover", min(100 - y_new, 99), clock
            if y_new <= 0:
                return "touchdown", None, clock
            if y_new >= 100:
                return "safety", None, clock
            if yards >= togo:
                down, togo = 1, min(10, y_new)
            else:
                down, togo = down + 1, togo - yards
                if down > 4:
                    return "turnover on downs", 100 - y_new, clock
            y = y_new

    def possession(self, off, dfn, y, clock, score, tally):
        """Play one drive, add its points to score, and return the defense's start (None: a kickoff) and the clock."""
        result, start, clock = self.drive(off, dfn, y, clock)
        tally[result] = tally.get(result, 0) + 1
        if result == "touchdown":
            score[off] += 6 + (1 if self.rng.random() < self.xp_rate else 0)
        elif result == "field goal":
            score[off] += 3
        elif result == "safety":
            score[dfn] += 2
        return result, start, clock

    def play(self, tally):
        """Play one game, and return the final score."""
        score = {TEAMS[0]: 0, TEAMS[1]: 0}
        first = TEAMS[0] if self.rng.random() < 0.5 else TEAMS[1]
        for half in (0, 1):
            off = first if half == 0 else (TEAMS[1] if first == TEAMS[0] else TEAMS[0])
            clock, y = 1800.0, self.kickoff()
            while clock > 0:
                dfn = TEAMS[1] if off == TEAMS[0] else TEAMS[0]
                result, start, clock = self.possession(off, dfn, y, clock, score, tally)
                if result == "safety":
                    y = self.kickoff()
                    off = dfn
                    continue
                y = self.kickoff() if start is None else start
                off = dfn
        if score[TEAMS[0]] == score[TEAMS[1]]:
            off = TEAMS[0] if self.rng.random() < 0.5 else TEAMS[1]
            for k in range(40):
                dfn = TEAMS[1] if off == TEAMS[0] else TEAMS[0]
                result, start, clock = self.possession(off, dfn, self.kickoff(), 1e9, score, {})
                if k >= 1 and score[TEAMS[0]] != score[TEAMS[1]]:
                    break
                off = dfn
            if score[TEAMS[0]] == score[TEAMS[1]]:
                score[TEAMS[0] if self.rng.random() < 0.5 else TEAMS[1]] += 3
        return score


def price(moneyline):
    """The price (USD) of a 1 USD payout at the given moneyline."""
    if moneyline < 0:
        return -moneyline / (-moneyline + 100.0)
    return 100.0 / (moneyline + 100.0)


def main():
    pbp_path, games_path = sys.argv[1], sys.argv[2]
    here = Path(__file__).parent
    teams, choice, beta, xp_rate, punt_pool, kick_starts, clock, real, penalties, late_pass = load(pbp_path)

    # the market: the closing moneylines and the spread of the Super Bowl, and the result
    games = pd.read_csv(games_path)
    row = games[games.game_id == GAME_ID].iloc[0]
    assert row.away_team == "SEA" and row.home_team == "NE"
    q_sea, q_ne = price(row.away_moneyline), price(row.home_moneyline)
    spread = -float(row.spread_line)
    margin_real = int(row.away_score - row.home_score)

    # the margin around the closing spread in the 2025 regular season, for the check of the spread of the runs
    reg_games = games[(games.season == 2025) & (games.game_type == "REG")].dropna(subset=["result", "spread_line"])
    sd_real = float((reg_games.result - reg_games.spread_line).std(ddof=1))
    total_real = float(row.total_line)

    # the runs
    rng = np.random.default_rng(SEED)
    game = Game(rng, teams, choice, beta, xp_rate, punt_pool, kick_starts, clock, penalties, late_pass)
    tally = {}
    margins = np.zeros(N_GAMES, dtype=int)
    totals = np.zeros(N_GAMES, dtype=int)
    for k in range(N_GAMES):
        score = game.play(tally)
        margins[k] = score["SEA"] - score["NE"]
        totals[k] = score["SEA"] + score["NE"]
    p_sea = float((margins > 0).mean())
    drives_per_team = sum(tally.values()) / (2 * N_GAMES)
    shares = {key: value / sum(tally.values()) for key, value in tally.items()}

    # the histogram of the margins, one bin per point
    low, high = -40, 50
    clipped = np.clip(margins, low, high)
    with open(here / "Fig-L15b-Simulate-Event-margins.csv", "w") as f:
        f.write("# Written by nfl_game.py: the margin (SEA minus NE) of each run, counted per point; the ends hold the tails.\n")
        f.write("margin,runs\n")
        for m in range(low, high + 1):
            f.write(f"{m},{int((clipped == m).sum())}\n")

    # the players' lines for the figure
    def line_qb(t):
        pool = teams[t]["qb_pool"]
        return len(pool[0]), float(pool[0].mean()), 100.0 * float(pool[1].mean())

    def line_back(t, k):
        pool = teams[t]["run_pools"][k]
        return len(pool[0]), float(pool[0].mean())

    def line_def(t):
        return float(teams[t]["def_drop"][0].mean()), float(teams[t]["def_run"][0].mean())

    out = ["% Written by nfl_game.py; do not edit by hand.",
           f"% {N_GAMES} runs, seed {SEED}. Drive results of the runs: "
           + ", ".join(f"{k} {100 * v:.1f}%" for k, v in sorted(shares.items(), key=lambda kv: -kv[1])) + ".",
           "% Real 2025 drive results (all teams): "
           + ", ".join(f"{k} {100 * v:.1f}%" for k, v in sorted(real["shares"].items(), key=lambda kv: -kv[1])) + ".",
           f"% Field goal curve: logit = {beta[0]:.3f} + {beta[1]:.4f} x distance; extra points {xp_rate:.3f}. "
           f"Clock (s): {', '.join(f'{k} {v:.1f}' for k, v in clock.items())}. Penalties: {100 * penalties['rate']:.1f}% of "
           f"snaps, {penalties['yards'].mean():.2f} yards each for the offense."]
    for t, tag in (("SEA", "A"), ("NE", "B")):
        n, ypp, lost = line_qb(t)
        out.append(f"\\def\\qb{tag}{{{NAMES[teams[t]['qb']]}}}")
        out.append(f"\\def\\qbLine{tag}{{{n} dropbacks, {ypp:.1f} yards each, {lost:.1f}\\% lost the ball}}")
        for k, word in ((0, "One"), (1, "Two")):
            n, ypc = line_back(t, k)
            out.append(f"\\def\\back{word}{tag}{{{NAMES[teams[t]['backs'][k]]}}}")
            out.append(f"\\def\\backLine{word}{tag}{{{n} runs, {ypc:.1f} yards each}}")
        dd, dr = line_def(t)
        out.append(f"\\def\\defLine{tag}{{allowed {dd:.1f} yards a dropback, {dr:.1f} a run}}")
        out.append(f"\\def\\passRate{tag}{{{100 * teams[t]['pass_rate']:.0f}}}")
    out += [
        f"\\def\\runCount{{{N_GAMES:,}}}",
        f"\\def\\priceModelSEA{{{p_sea:.2f}}}",
        f"\\def\\priceModelNE{{{1 - p_sea:.2f}}}",
        f"\\def\\priceMarketSEA{{{q_sea:.2f}}}",
        f"\\def\\priceMarketNE{{{q_ne:.2f}}}",
        f"\\def\\moneySEA{{−{abs(int(row.away_moneyline))}}}",
        f"\\def\\moneyNE{{+{int(row.home_moneyline)}}}",
        f"\\def\\spreadMarket{{{spread:.1f}}}",
        f"\\def\\marginReal{{{margin_real}}}",
        f"\\def\\marginMean{{{margins.mean():.1f}}}",
        f"\\def\\marginSD{{{margins.std(ddof=1):.1f}}}",
        f"\\def\\marginSDReal{{{sd_real:.1f}}}",
        f"\\def\\totalMean{{{totals.mean():.1f}}}",
        f"\\def\\totalMarket{{{total_real:.1f}}}",
        f"\\def\\drivesSim{{{drives_per_team:.1f}}}",
        f"\\def\\drivesReal{{{real['league_drives']:.1f}}}",
        f"\\def\\tailReal{{{(margins >= margin_real).mean():.2f}}}",
        f"\\def\\fgFifty{{{100 / (1 + np.exp(-(beta[0] + 50 * beta[1]))):.0f}}}",
    ]
    # the bars of the histogram: margin/height, with the height (cm) of the tallest bar BAR_CM
    counts = [int((clipped == m).sum()) for m in range(low, high + 1)]
    tallest = max(counts)
    bars = [f"{m}/{BAR_CM * c / tallest:.3f}" for m, c in zip(range(low, high + 1), counts)]
    out.append("\\def\\marginBars{" + ",".join(bars) + "}")
    (here / "Fig-L15b-Simulate-Event-sim.tex").write_text("\n".join(out) + "\n")

    # checks: the chances sum to one, both prices lie in (0, 1), and every run ended with a winner
    assert 0.0 < p_sea < 1.0 and 0.0 < q_sea < 1.0 and 0.0 < q_ne < 1.0
    assert (margins != 0).all(), "every run must end with a winner"
    print("\n".join(out[1:]))
    print(f"real drives per team-game: league {real['league_drives']:.2f}, SEA {real['SEA_drives']:.2f}, NE {real['NE_drives']:.2f}")


if __name__ == "__main__":
    main()
