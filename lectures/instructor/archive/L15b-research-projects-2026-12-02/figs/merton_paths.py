#!/usr/bin/env python3
"""Write the made-up asset paths and the density of the Merton schematic into Fig-L15b-Merton-paths.tex.

The firm's assets follow geometric Brownian motion (GBM) with made-up settings: A(0) = 100 USD, drift
0.08 per year, volatility 0.30 per square-root year, and maturity T = 1 year. The face value of the debt is
D = 80 USD. The script draws paths with a fixed seed and keeps the first path that ends well above D (no
default) and the first that stays above D for most of the year and ends well below D (default). It also writes the density of A(T) under the same
drift, the lognormal density of the GBM solution, and its area below D, the real-world default probability.

Plot coordinates: time t in [0, T] maps to x in [0, X_T] cm, and the asset value A in [A_MIN, A_MAX] USD
maps to y in [0, Y_TOP] cm. The density is drawn sideways to the right of t = T, scaled to DENSITY_WIDTH cm.
"""
import math
from pathlib import Path

import numpy as np

A0, MU, SIGMA, T, D = 100.0, 0.08, 0.30, 1.0, 80.0   # made-up settings (USD, 1/yr, 1/sqrt(yr), yr, USD)
STEPS, KEEP_EVERY, SEED = 252, 2, 5660               # trading days, points kept per path, fixed seed
X_T, Y_TOP, A_MIN, A_MAX = 9.0, 6.0, 40.0, 180.0     # plot box (cm) and asset-value range (USD)
DENSITY_WIDTH = 2.2                                  # widest point of the sideways density (cm)


def y_of(a):
    """Map an asset value (USD) to the plot's y coordinate (cm)."""
    return Y_TOP * (a - A_MIN) / (A_MAX - A_MIN)


def gbm_path(rng):
    """Draw one GBM path of the assets on STEPS equal time steps from A0."""
    dt = T / STEPS
    z = rng.standard_normal(STEPS)
    growth = (MU - 0.5 * SIGMA ** 2) * dt + SIGMA * math.sqrt(dt) * z
    return A0 * np.exp(np.concatenate([[0.0], np.cumsum(growth)]))


def path_coordinates(path):
    """Return a TikZ coordinate list of one path, keeping every KEEP_EVERY-th point and the last."""
    points = []
    for k in range(0, STEPS + 1):
        if k % KEEP_EVERY == 0 or k == STEPS:
            points.append(f"({X_T * k / STEPS:.3f},{y_of(path[k]):.3f})")
    return " ".join(points)


def lognormal_pdf(a):
    """Density of A(T) for GBM: ln A(T) is Normal with mean ln A0 + (MU - SIGMA^2/2) T and variance SIGMA^2 T."""
    m = math.log(A0) + (MU - 0.5 * SIGMA ** 2) * T
    s = SIGMA * math.sqrt(T)
    return math.exp(-((math.log(a) - m) ** 2) / (2 * s ** 2)) / (a * s * math.sqrt(2 * math.pi))


def main():
    rng = np.random.default_rng(SEED)
    no_default, default = None, None
    while no_default is None or default is None:
        path = gbm_path(rng)
        inside = path.min() > A_MIN + 8 and path.max() < A_MAX - 15
        if no_default is None and inside and 120 <= path[-1] <= 132 and path.min() > D + 5:
            no_default = path
        elif default is None and inside and 62 <= path[-1] <= 70 and path.max() < 125 and path[:int(0.6 * STEPS)].min() > D + 6:
            default = path

    # the sideways density of A(T), and its part below D
    grid = np.linspace(A_MIN + 1, A_MAX, 280)
    pdf = np.array([lognormal_pdf(a) for a in grid])
    scale = DENSITY_WIDTH / pdf.max()
    outline = " ".join(f"({X_T + scale * f:.3f},{y_of(a):.3f})" for a, f in zip(grid, pdf))
    below = [(a, f) for a, f in zip(grid, pdf) if a <= D] + [(D, lognormal_pdf(D))]
    tail = " ".join(f"({X_T + scale * f:.3f},{y_of(a):.3f})" for a, f in below)

    # the real-world default probability, P(A(T) < D)
    d = (math.log(A0 / D) + (MU - 0.5 * SIGMA ** 2) * T) / (SIGMA * math.sqrt(T))
    q = 0.5 * math.erfc(d / math.sqrt(2))

    lines = [
        "% Written by merton_paths.py; do not edit by hand.",
        f"% A(0) = {A0} USD, drift {MU}/yr, volatility {SIGMA}/sqrt(yr), T = {T} yr, D = {D} USD, seed {SEED}.",
        f"% Default probability P(A(T) < D) = {q:.3f}. Path ends: no default {no_default[-1]:.1f} USD, default {default[-1]:.1f} USD.",
        f"\\def\\yAzero{{{y_of(A0):.3f}}}",
        f"\\def\\yD{{{y_of(D):.3f}}}",
        f"\\def\\yNoDefault{{{y_of(no_default[-1]):.3f}}}",
        f"\\def\\yDefault{{{y_of(default[-1]):.3f}}}",
        f"\\def\\xT{{{X_T:.3f}}}",
        f"\\def\\yTop{{{Y_TOP:.3f}}}",
        f"\\def\\pathNoDefault{{{path_coordinates(no_default)}}}",
        f"\\def\\pathDefault{{{path_coordinates(default)}}}",
        f"\\def\\densityOutline{{{outline}}}",
        f"\\def\\densityTail{{{tail}}}",
    ]
    Path(__file__).with_name("Fig-L15b-Merton-paths.tex").write_text("\n".join(lines) + "\n")

    # checks: the two paths end on the right sides of D, and the density tail matches the closed form
    assert no_default[-1] > D and default[-1] < D
    area = np.trapz([lognormal_pdf(a) for a in np.linspace(1e-3, D, 4000)], np.linspace(1e-3, D, 4000))
    assert abs(area - q) < 1e-3, (area, q)
    print(f"q_P = {q:.3f}, ends {no_default[-1]:.1f} and {default[-1]:.1f} USD")


if __name__ == "__main__":
    main()
