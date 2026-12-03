#!/usr/bin/env python3
"""Write the model's chances, the market's prices, and the Kelly bets of the 2025 Final Four into Fig-L15b-Bracket-probs.tex.

The 2025 NCAA Division I men's Final Four, in San Antonio: Florida beat Auburn 79-73 and Houston beat Duke 70-67 on
April 5, and Florida beat Houston 65-63 on April 7. All four teams were No. 1 seeds.
(https://www.sports-reference.com/cbb/postseason/men/2025-ncaa.html)

The model: each team's rating, fit by bracket_fit.py to the season's scores before the tournament (in
Fig-L15b-Bracket-ratings.csv), and a final margin that is Normal with mean r_A - r_B (a neutral court) and standard
deviation sigma. The chance that A wins is Phi((r_A - r_B) / sigma). A Monte Carlo simulation of the bracket gives
each team's chance of the title, and the script checks it against the exact sum.

The market: the closing moneylines of ESPN BET (ESPN's odds API, events 401746080, 401746081, 401746082). A moneyline
m < 0 prices a 1 USD payout at |m| / (|m| + 100) USD, and m > 0 at 100 / (m + 100) USD. The two prices of a game sum
to more than 1 USD by the bookmaker's margin.

The Kelly bet: on the side whose model chance p is above its price q, the fraction (p - q) / (1 - q) of wealth; no bet
when neither side's chance is above its price. A bettor who starts with 1 USD bets on game 1, then game 2, then the
final.
"""
import csv
import math
from pathlib import Path

import numpy as np

N_RUNS, SEED = 200_000, 5660
# game: (team A, team B, moneyline of A, moneyline of B, winner, score)
GAMES = {
    "one": ("Florida", "Auburn", -150, 125, "Florida", "79--73"),
    "two": ("Houston", "Duke", 215, -260, "Houston", "70--67"),
    "final": ("Florida", "Houston", -115, -105, "Florida", "65--63"),
}


def phi(z):
    """The standard Normal cumulative distribution function."""
    return 0.5 * (1.0 + math.erf(z / math.sqrt(2.0)))


def price(moneyline):
    """The price (USD) of a 1 USD payout at the given moneyline."""
    if moneyline < 0:
        return -moneyline / (-moneyline + 100.0)
    return 100.0 / (moneyline + 100.0)


def main():
    here = Path(__file__).parent
    with open(here / "Fig-L15b-Bracket-ratings.csv") as f:
        rows = list(csv.DictReader(line for line in f if not line.startswith("#")))
    value = {r["team"]: float(r["rating"]) for r in rows}
    sigma = value["sigma"]

    def beats(a, b):
        """The model's chance that team a beats team b on a neutral court."""
        return phi((value[a] - value[b]) / sigma)

    # each game: the model's chance, the market's prices, the Kelly bet, and the bettor's wealth after it
    macros = []
    wealth = 1.0
    wealth_after = []
    for key, (a, b, ml_a, ml_b, winner, score) in GAMES.items():
        p_a = beats(a, b)
        q_a, q_b = price(ml_a), price(ml_b)
        side, fraction = None, 0.0
        if p_a > q_a:
            side, fraction = a, (p_a - q_a) / (1.0 - q_a)
        elif 1.0 - p_a > q_b:
            side, fraction = b, ((1.0 - p_a) - q_b) / (1.0 - q_b)
        if side is not None:
            q = q_a if side == a else q_b
            stake = fraction * wealth
            wealth = wealth - stake
            if side == winner:
                wealth = wealth + stake / q
            bet = f"bet {100 * fraction:.0f}\\% of the wealth on {side}"
        else:
            bet = "no bet: neither chance is above its price"
        wealth_after.append(wealth)
        macros += [
            f"\\def\\model{key}{{{a} {p_a:.2f}, {b} {1 - p_a:.2f}}}",
            f"\\def\\market{key}{{{a} {q_a:.2f}, {b} {q_b:.2f}}}",
            f"\\def\\kelly{key}{{{bet}}}",
            f"\\def\\result{key}{{{winner} {score}}}",
        ]

    # each team's chance of the title: exact, and from a Monte Carlo simulation of the bracket
    teams = ["Florida", "Auburn", "Houston", "Duke"]
    exact = {}
    for team, rival, others in [("Florida", "Auburn", ("Houston", "Duke")), ("Auburn", "Florida", ("Houston", "Duke")),
                                ("Houston", "Duke", ("Florida", "Auburn")), ("Duke", "Houston", ("Florida", "Auburn"))]:
        final = beats(others[0], others[1]) * beats(team, others[0]) + beats(others[1], others[0]) * beats(team, others[1])
        exact[team] = beats(team, rival) * final
    rng = np.random.default_rng(SEED)
    titles = {team: 0 for team in teams}
    for k in range(N_RUNS):
        first = "Florida" if rng.random() < beats("Florida", "Auburn") else "Auburn"
        second = "Houston" if rng.random() < beats("Houston", "Duke") else "Duke"
        champion = first if rng.random() < beats(first, second) else second
        titles[champion] = titles[champion] + 1
    estimate = {team: titles[team] / N_RUNS for team in teams}

    lines = ["% Written by bracket_probs.py; do not edit by hand.",
             "% Exact title chances: " + ", ".join(f"{t} {exact[t]:.4f}" for t in teams) + "; Monte Carlo: "
             + ", ".join(f"{t} {estimate[t]:.4f}" for t in teams) + ".",
             f"% Kelly bettor's wealth after each game: {', '.join(f'{w:.4f}' for w in wealth_after)}."]
    lines += macros
    for team in teams:
        lines.append(f"\\def\\rating{team}{{{value[team]:+.1f}}}")
        lines.append(f"\\def\\title{team}{{{estimate[team]:.2f}}}")
    lines.append(f"\\def\\sigmaPts{{{sigma:.1f}}}")
    lines.append(f"\\def\\wealthOne{{{wealth_after[0]:.2f}}}")
    lines.append(f"\\def\\wealthTwo{{{wealth_after[1]:.2f}}}")
    lines.append(f"\\def\\wealthFinal{{{wealth_after[2]:.2f}}}")
    lines.append(f"\\def\\runCount{{{N_RUNS:,}}}")
    (here / "Fig-L15b-Bracket-probs.tex").write_text("\n".join(lines) + "\n")

    # checks: the title chances sum to one, the Monte Carlo estimate agrees with the exact sum, and each game's two
    # market prices sum to more than one
    assert abs(sum(exact.values()) - 1.0) < 1e-12
    for team in teams:
        assert abs(estimate[team] - exact[team]) < 0.005, team
    for a, b, ml_a, ml_b, winner, score in GAMES.values():
        assert price(ml_a) + price(ml_b) > 1.0
    print("\n".join(lines[1:3]))
    for m in macros:
        print(m)


if __name__ == "__main__":
    main()
