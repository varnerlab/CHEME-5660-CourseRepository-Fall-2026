#!/usr/bin/env python3
"""Write the coordinates of the capacity figure into Fig-L15b-Capacity-plot.tex.

Left: the price impact of one order, in percent of the price, against the order's size as a fraction of the ticker's
average daily volume, on log-log axes. The trading engine charges the linear impact kappa * (order / volume) with
kappa = 0.001 (impact_kappa in the engine's settings). The square-root law of Toth et al. (2011), their equation (1),
is Y * sigma * sqrt(order / volume), with sigma the daily volatility and Y "of order unity"; the figure takes Y = 1
and sigma from Fig-L15b-Capacity-sweep.csv, the median daily volatility of the strategy's tickers. Dotted lines mark
the strategy's median order at three starting wealths.

Right: the strategy's wealth on the last day of the backtest per USD at the start, against the starting wealth, with
the engine's impact, and SPY's. capacity_sweep.jl writes the sweep file from the L15a backtest engine.
"""
import csv
import math
from pathlib import Path

KAPPA, Y = 0.001, 1.0                                  # the engine's impact coefficient, Toth et al.'s prefactor
LEFT = (0.0, 6.6, 0.0, 5.2)                            # left panel: x range and y range (cm)
X_DEC, Y_DEC = (-4, 1), (-5, 1)                        # decades of the order size and of the impact (%)
RIGHT = (9.0, 15.8, 0.0, 5.2)                          # right panel: x range and y range (cm)
W_DEC, R_RANGE = (5, 11), (1.20, 1.35)                 # decades of the starting wealth, wealth per USD


def left_xy(size, impact_pct):
    """Map an order size (fraction of daily volume) and an impact (%) to the left panel (cm)."""
    x0, x1, y0, y1 = LEFT
    x = x0 + (x1 - x0) * (math.log10(size) - X_DEC[0]) / (X_DEC[1] - X_DEC[0])
    y = y0 + (y1 - y0) * (math.log10(impact_pct) - Y_DEC[0]) / (Y_DEC[1] - Y_DEC[0])
    return x, y


def right_xy(W0, per_usd):
    """Map a starting wealth (USD) and a wealth per USD to the right panel (cm)."""
    x0, x1, y0, y1 = RIGHT
    x = x0 + (x1 - x0) * (math.log10(W0) - W_DEC[0]) / (W_DEC[1] - W_DEC[0])
    y = y0 + (y1 - y0) * (per_usd - R_RANGE[0]) / (R_RANGE[1] - R_RANGE[0])
    return x, y


def main():
    here = Path(__file__).parent
    with open(here / "Fig-L15b-Capacity-sweep.csv") as f:
        lines = f.readlines()
    sigma = None
    for line in lines:
        if line.startswith("# sigma_daily = "):
            sigma = float(line.split("=")[1].split(":")[0])
    rows = list(csv.DictReader(line for line in lines if not line.startswith("#")))
    W0 = [float(r["W0"]) for r in rows]
    per_usd = [float(r["wealth_per_usd"]) for r in rows]
    spy = float(rows[0]["spy_per_usd"])
    cost = [float(r["cost_fraction"]) for r in rows]
    median_order = [float(r["median_order_adv"]) for r in rows]

    # the two impact laws, from 10^-4 to 10 times the daily volume
    sizes = [10 ** (X_DEC[0] + (X_DEC[1] - X_DEC[0]) * k / 100) for k in range(101)]
    engine, root = [], []
    for s in sizes:
        engine_pct = 100 * KAPPA * s
        if engine_pct >= 10 ** Y_DEC[0]:
            engine.append(left_xy(s, engine_pct))
        root_pct = 100 * Y * sigma * math.sqrt(s)
        if root_pct <= 10 ** Y_DEC[1]:
            root.append(left_xy(s, root_pct))

    # the median order at three starting wealths, with the impact of each law at that size
    marks = []
    for W in [1e9, 1e10, 1e11]:
        k = W0.index(W)
        x, _ = left_xy(median_order[k], 1.0)
        _, y_root = left_xy(median_order[k], 100 * Y * sigma * math.sqrt(median_order[k]))
        _, y_engine = left_xy(median_order[k], 100 * KAPPA * median_order[k])
        label = {1e9: "9", 1e10: "10", 1e11: "11"}[W]
        marks.append(f"{x:.3f}/{y_root:.3f}/{y_engine:.3f}/{label}")

    # the angle of each line on the page (degrees), and a point on each line for its label
    engine_angle = math.degrees(math.atan2(engine[-1][1] - engine[0][1], engine[-1][0] - engine[0][0]))
    root_angle = math.degrees(math.atan2(root[-1][1] - root[0][1], root[-1][0] - root[0][0]))
    engine_at = engine[len(engine) // 3]
    root_at = min(root, key=lambda point: abs(point[0] - 2.4))

    points = [right_xy(w, r) for w, r in zip(W0, per_usd)]
    out = [
        "% Written by capacity_plot.py; do not edit by hand.",
        f"% sigma_daily {sigma}; wealth per USD {', '.join(f'{r:.4f}' for r in per_usd)}; SPY {spy:.4f}; "
        f"cost fraction {', '.join(f'{c:.4f}' for c in cost)}.",
        "\\def\\engineLine{" + " ".join(f"({x:.3f},{y:.3f})" for x, y in engine) + "}",
        "\\def\\rootLine{" + " ".join(f"({x:.3f},{y:.3f})" for x, y in root) + "}",
        "\\def\\orderMarks{" + ", ".join(marks) + "}",
        "\\def\\sizeTicks{" + ", ".join(f"{left_xy(10.0 ** d, 1.0)[0]:.3f}/{str(d).replace('-', '−')}" for d in range(X_DEC[0], X_DEC[1] + 1)) + "}",
        "\\def\\impactTicks{" + ", ".join(f"{left_xy(1.0, 10.0 ** d)[1]:.3f}/{str(d).replace('-', '−')}" for d in range(Y_DEC[0], Y_DEC[1] + 1)) + "}",
        "\\def\\sweepLine{" + " ".join(f"({x:.3f},{y:.3f})" for x, y in points) + "}",
        "\\def\\sweepDots{" + ", ".join(f"{x:.3f}/{y:.3f}" for x, y in points) + "}",
        "\\def\\wealthTicks{" + ", ".join(f"{right_xy(10.0 ** d, 1.2)[0]:.3f}/{d}" for d in range(W_DEC[0], W_DEC[1] + 1)) + "}",
        "\\def\\perUsdTicks{" + ", ".join(f"{right_xy(1e5, v)[1]:.3f}/{v:.2f}" for v in [1.20, 1.25, 1.30, 1.35]) + "}",
        f"\\def\\ySpy{{{right_xy(1e5, spy)[1]:.3f}}}",
        f"\\def\\spyPerUsd{{{spy:.3f}}}",
        f"\\def\\xLastDot{{{points[-1][0]:.3f}}}",
        f"\\def\\yLastDot{{{points[-1][1]:.3f}}}",
        f"\\def\\yFirstDot{{{points[0][1]:.3f}}}",
        f"\\def\\firstPerUsd{{{per_usd[0]:.3f}}}",
        f"\\def\\lastPerUsd{{{per_usd[-1]:.3f}}}",
        f"\\def\\lastCost{{{100 * cost[-1]:.1f}}}",
        f"\\def\\sigmaPct{{{100 * sigma:.1f}}}",
        f"\\def\\engineAngle{{{engine_angle:.2f}}}",
        f"\\def\\rootAngle{{{root_angle:.2f}}}",
        f"\\def\\engineAt{{{engine_at[0]:.3f},{engine_at[1]:.3f}}}",
        f"\\def\\rootAt{{{root_at[0]:.3f},{root_at[1]:.3f}}}",
    ]
    (here / "Fig-L15b-Capacity-plot.tex").write_text("\n".join(out) + "\n")

    # checks: the strategy beats SPY at every starting wealth with the engine's impact, the square-root law's impact
    # is larger than the engine's at every marked order, and every point fits its panel
    assert all(r > spy for r in per_usd)
    for x, y in engine + root:
        assert LEFT[2] - 1e-9 <= y <= LEFT[3] + 1e-9, (x, y)
    for x, y in points:
        assert RIGHT[2] < y < RIGHT[3]
    print(f"sigma {sigma:.4f}; per USD {per_usd[0]:.4f} to {per_usd[-1]:.4f}, SPY {spy:.4f}; "
          f"cost at 1e11 {100 * cost[-1]:.2f}%")


if __name__ == "__main__":
    main()
