#!/usr/bin/env python3
"""Fit a rating to every Division I men's basketball team from the 2024-25 season's scores, and write the ratings of
the four teams of the 2025 Final Four into Fig-L15b-Bracket-ratings.csv.

Usage: python3 bracket_fit.py GAMES_FILE TEAMS_FILE

The two input files are Ken Massey's score files for the 2024-25 season, saved from a browser (the server refuses
scripts):
  games: https://masseyratings.com/scores.php?s=cb2025&sub=11590&all=1&mode=3&format=1
  teams: https://masseyratings.com/scores.php?s=cb2025&sub=11590&all=1&mode=3&format=2
Each games row: day number, date (YYYYMMDD), team 1 ID, team 1 venue (1 home, -1 away, 0 neutral), team 1 score,
team 2 ID, team 2 venue, team 2 score. Each teams row: ID, name.

The model: the final margin of a game, team 1's points minus team 2's, is Normal with mean r_1 - r_2 + h * venue_1
and standard deviation sigma. The ratings r (points above an average team, summing to zero) and the home edge h are
the least-squares fit to the games played before the NCAA tournament (before March 18, 2025), and sigma is the
standard deviation of the residuals. The figure's script, bracket_probs.py, reads the output file.
"""
import sys
from pathlib import Path

import numpy as np

CUTOFF = "20250318"                                   # first day of the NCAA tournament (the First Four)
FINAL_FOUR = ["Florida", "Auburn", "Houston", "Duke"]


def main():
    games_path, teams_path = sys.argv[1], sys.argv[2]
    names = {}
    for line in open(teams_path):
        team_id, name = line.split(",", 1)
        names[int(team_id)] = name.strip()
    rows = []
    for line in open(games_path):
        fields = [x.strip() for x in line.split(",")]
        if fields[1] < CUTOFF:
            rows.append(fields)

    # one row per game: +1 for team 1, -1 for team 2, team 1's venue in the last column; one more row makes the
    # ratings sum to zero
    n_teams = max(names)
    X = np.zeros((len(rows) + 1, n_teams + 1))
    y = np.zeros(len(rows) + 1)
    for k, r in enumerate(rows):
        X[k, int(r[2]) - 1] = 1.0
        X[k, int(r[5]) - 1] = -1.0
        X[k, n_teams] = float(r[3])
        y[k] = float(r[4]) - float(r[7])
    X[-1, :n_teams] = 1.0
    beta, *_ = np.linalg.lstsq(X, y, rcond=None)
    residuals = y[:-1] - X[:-1] @ beta
    sigma = float(np.sqrt((residuals ** 2).sum() / (len(rows) - n_teams)))

    ids = {name: team_id for team_id, name in names.items()}
    out = [
        "# Ratings fit by bracket_fit.py to Ken Massey's 2024-25 Division I men's basketball score file (games before",
        f"# March 18, 2025: {len(rows)} games). Rating: points above an average team. Home edge {beta[n_teams]:.2f} points;",
        f"# sigma {sigma:.2f} points, the standard deviation of the final margins around the model.",
        "team,rating",
    ]
    for team in FINAL_FOUR:
        out.append(f"{team},{beta[ids[team] - 1]:.3f}")
    out.append(f"home_edge,{beta[n_teams]:.3f}")
    out.append(f"sigma,{sigma:.3f}")
    Path(__file__).with_name("Fig-L15b-Bracket-ratings.csv").write_text("\n".join(out) + "\n")

    # checks: the ratings sum to zero, a home edge of a few points, and a sigma near the published 10.9 points
    # (Wolfers, 2006)
    assert abs(beta[:n_teams].sum()) < 1e-6
    assert 1.0 < beta[n_teams] < 5.0 and 9.5 < sigma < 12.0
    print("\n".join(out))


if __name__ == "__main__":
    main()
