#!/usr/bin/env python3
"""Write the made-up win chances of the bracket schematic into Fig-L15b-Bracket-probs.tex.

Four teams play two semifinals, A against B and C against D, and the winners play the final. A made-up strength
r of each team gives the chance that team i beats team j, 1 / (1 + exp(-(r_i - r_j))). The chance of the title
sums over the possible finals. A Monte Carlo simulation of the bracket estimates the same chances, and the script
checks that its estimate, with N_GAMES simulated brackets and a fixed seed, agrees with the exact sum. The strengths
are chosen so that the title chances, rounded to two decimals as the figure shows them, add up to 1.
"""
import math
from pathlib import Path

import numpy as np

STRENGTH = {"A": 1.00, "B": 0.15, "C": 0.60, "D": 0.15}   # made-up team strengths
N_GAMES, SEED = 200_000, 5660


def beats(i, j):
    """The chance that team i beats team j."""
    return 1.0 / (1.0 + math.exp(-(STRENGTH[i] - STRENGTH[j])))


def title_chances():
    """The exact chance of the title of each team."""
    chance = {}
    for team, rival, other in [("A", "B", ("C", "D")), ("B", "A", ("C", "D")),
                               ("C", "D", ("A", "B")), ("D", "C", ("A", "B"))]:
        finalists = {other[0]: beats(other[0], other[1]), other[1]: beats(other[1], other[0])}
        final = 0.0
        for opponent in finalists:
            final = final + finalists[opponent] * beats(team, opponent)
        chance[team] = beats(team, rival) * final
    return chance


def monte_carlo():
    """The title chances estimated from N_GAMES simulated brackets."""
    rng = np.random.default_rng(SEED)
    wins = {team: 0 for team in STRENGTH}
    for k in range(N_GAMES):
        first = "A" if rng.random() < beats("A", "B") else "B"
        second = "C" if rng.random() < beats("C", "D") else "D"
        champion = first if rng.random() < beats(first, second) else second
        wins[champion] = wins[champion] + 1
    return {team: wins[team] / N_GAMES for team in wins}


def main():
    exact = title_chances()
    estimate = monte_carlo()
    assert abs(sum(exact.values()) - 1.0) < 1e-12, "the title chances must add up to 1"
    assert abs(sum(round(exact[team], 2) for team in exact) - 1.0) < 1e-9, "the rounded chances shown must add up to 1"
    for team in exact:
        assert abs(exact[team] - estimate[team]) < 0.005, (team, exact[team], estimate[team])
    lines = ["% Written by bracket_probs.py. Do not edit by hand."]
    lines.append(f"\\def\\pAB{{{beats('A', 'B'):.2f}}}")
    lines.append(f"\\def\\pCD{{{beats('C', 'D'):.2f}}}")
    for team in exact:
        lines.append(f"\\def\\title{team}{{{exact[team]:.2f}}}")
    Path("Fig-L15b-Bracket-probs.tex").write_text("\n".join(lines) + "\n")
    print("A beats B %.2f, C beats D %.2f; title:" % (beats("A", "B"), beats("C", "D")),
          {t: round(exact[t], 3) for t in exact}, "MC:", {t: round(estimate[t], 3) for t in estimate})


if __name__ == "__main__":
    main()
