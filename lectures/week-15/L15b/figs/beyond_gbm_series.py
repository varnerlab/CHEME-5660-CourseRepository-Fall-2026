#!/usr/bin/env python3
"""Write the made-up growth-rate series of the beyond-GBM schematic into Fig-L15b-Beyond-GBM-series.tex.

Each series has N_DAYS daily growth rates in units of the GBM standard deviation, drawn with a fixed seed:
- GBM: one Normal distribution every day.
- Jump GBM: the same Normal draws, plus a jump of JUMP_SIZE standard deviations with probability JUMP_RATE.
- GARCH(1,1): today's variance is OMEGA + ALPHA * (yesterday's growth rate)^2 + BETA * (yesterday's variance).
- Heston-like: the log of the variance follows its own random path (an AR(1) process), independent of the growth.
The series are schematic, not fits. The script keeps the first seed from SEED up whose draw looks right: it
checks that the GARCH and Heston series cluster (a positive average
autocorrelation of the absolute growth rates over lags 1 to 5) and that the GBM and jump GBM series do not.

Plot coordinates: day k maps to x in [0, WIDTH] cm, and one standard deviation maps to SCALE cm, clipped to
+-CLIP cm so that a jump stays inside its row.
"""
import math
from pathlib import Path

import numpy as np

N_DAYS, SEED = 120, 5660
JUMP_RATE, JUMP_SIZE = 0.03, 5.0
OMEGA, ALPHA, BETA = 0.05, 0.20, 0.75
PHI, ETA = 0.98, 0.35
WIDTH, SCALE, CLIP = 5.6, 0.13, 0.68


def acf1(x):
    """Average autocorrelation of the absolute values of x over lags 1 to 5."""
    a = np.abs(x) - np.abs(x).mean()
    return float(np.mean([(a[lag:] * a[:-lag]).sum() / (a * a).sum() for lag in range(1, 6)]))


def coordinates(x):
    """TikZ coordinates of one series, centered at y = 0."""
    points = []
    for k in range(len(x)):
        y = max(-CLIP, min(CLIP, SCALE * x[k]))
        points.append(f"({WIDTH * k / (len(x) - 1):.3f},{y:.3f})")
    return " ".join(points)


def draw(seed):
    """Draw the four series with one seed."""
    rng = np.random.default_rng(seed)
    z = rng.standard_normal(N_DAYS)
    gbm = z.copy()

    jumps = np.zeros(N_DAYS)
    hits = rng.random(N_DAYS) < JUMP_RATE
    jumps[hits] = JUMP_SIZE * np.sign(rng.standard_normal(hits.sum()))
    base = rng.standard_normal(N_DAYS)
    jump_gbm = base / base.std() + jumps

    garch = np.zeros(N_DAYS)
    variance = OMEGA / (1 - ALPHA - BETA)
    z_garch = rng.standard_normal(N_DAYS)
    for k in range(N_DAYS):
        if k > 0:
            variance = OMEGA + ALPHA * garch[k - 1] ** 2 + BETA * variance
        garch[k] = math.sqrt(variance) * z_garch[k]

    log_variance = np.zeros(N_DAYS)
    for k in range(1, N_DAYS):
        log_variance[k] = PHI * log_variance[k - 1] + ETA * rng.standard_normal()
    heston = np.exp(0.5 * log_variance) * rng.standard_normal(N_DAYS)

    # each series has a unit standard deviation, so the plots differ only in shape
    gbm = gbm / gbm.std()
    garch = garch / garch.std()
    heston = heston / heston.std()
    return gbm, jump_gbm, garch, heston, int(hits.sum())


def spread(x):
    """The largest 15-day standard deviation of x divided by the smallest: large when the moves cluster."""
    stds = [x[k:k + 15].std() for k in range(len(x) - 15)]
    return max(stds) / min(stds)


def looks_right(gbm, jump_gbm, garch, heston, number_of_jumps):
    """True when the two variance models cluster, GBM and jump GBM do not, and the jump series has 3 to 5 jumps."""
    return (acf1(garch) > 0.15 and acf1(heston) > 0.15 and abs(acf1(gbm)) < 0.05 and abs(acf1(jump_gbm)) < 0.05
            and spread(garch) > 4.0 and spread(heston) > 4.0 and spread(gbm) < 2.2 and 3 <= number_of_jumps <= 5)


def main():
    # the first seed from SEED up whose draw looks right: the series are schematic, so we keep a clear draw
    seed = SEED
    series = draw(seed)
    while looks_right(*series) == False:
        seed = seed + 1
        series = draw(seed)
    gbm, jump_gbm, garch, heston, number_of_jumps = series
    assert looks_right(*series)

    lines = [f"% Written by beyond_gbm_series.py (seed {seed}). Do not edit by hand."]
    for name, x in [("seriesGBM", gbm), ("seriesJump", jump_gbm), ("seriesGARCH", garch), ("seriesHeston", heston)]:
        lines.append(f"\\def\\{name}{{{coordinates(x)}}}")
    Path("Fig-L15b-Beyond-GBM-series.tex").write_text("\n".join(lines) + "\n")
    print("seed %d. ACF of |g| (lags 1-5): GBM %.2f, jump %.2f, GARCH %.2f, Heston %.2f. Jumps: %d. Spread: GBM %.1f, GARCH %.1f, Heston %.1f"
          % (seed, acf1(gbm), acf1(jump_gbm), acf1(garch), acf1(heston), number_of_jumps, spread(gbm), spread(garch), spread(heston)))


if __name__ == "__main__":
    main()
