#!/usr/bin/env python3
"""Write Nvidia's data center revenue and a simple model of its next report into Fig-L15b-Earnings-nvda.tex.

Cboe's KPI contract KCNVD pays 1 USD if Nvidia's reported Data Center revenue for a quarter is at or above the
contract's strike. Fig-L15b-Earnings-nvda.csv holds the real revenue of 19 quarters, fiscal 2023 Q1 to fiscal 2027 Q3,
and the strikes Cboe listed for fiscal 2027 Q4, with sources.

The model: the quarterly growth rate g = ln(R_next / R_now) is Normal, with the mean and standard deviation of the
last FIT growth rates. RUNS Monte Carlo runs of the next report start from the last report, and the model's price of
each contract is the fraction of runs at or above its strike. The model ignores that fiscal 2027 Q4 has an extra week.

Plot coordinates (cm): the left panel draws one bar per quarter; the right panel zooms in on the next report, with
revenue in [Z_LOW, Z_HIGH] billion USD mapped to [ZOOM_Y0, ZOOM_Y1].
"""
import csv
import math
from pathlib import Path

import numpy as np

SEED, RUNS, FAN, FIT = 5660, 100000, 14, 8          # seed, runs, runs drawn as lines, growth rates in the fit
STRIKES = [115, 120, 125, 130, 135, 140]            # listed strikes drawn on the figure (billion USD)
BAR_STEP, BAR_W, BAR_Y0, BAR_Y1, BAR_MAX = 0.42, 0.30, 0.0, 5.4, 120.0   # left panel (cm), top value (billion USD)
ZOOM_X0, HIST_X0, BAR_LONG = 10.2, 12.4, 1.9        # right panel: last report, histogram base, longest bar (cm)
ZOOM_Y0, ZOOM_Y1, Z_LOW, Z_HIGH = 0.0, 5.4, 100.0, 156.0
BINS = 25


def zoom_y(r):
    """Map a revenue (billion USD) to the right panel's y coordinate (cm)."""
    return ZOOM_Y0 + (ZOOM_Y1 - ZOOM_Y0) * (r - Z_LOW) / (Z_HIGH - Z_LOW)


def bar_y(r):
    """Map a revenue (billion USD) to the left panel's y coordinate (cm)."""
    return BAR_Y0 + (BAR_Y1 - BAR_Y0) * r / BAR_MAX


def main():
    here = Path(__file__).parent
    with open(here / "Fig-L15b-Earnings-nvda.csv") as f:
        rows = list(csv.DictReader(line for line in f if not line.startswith("#")))
    quarters = [r["quarter"] for r in rows]
    revenue = np.array([float(r["data_center_musd"]) / 1000.0 for r in rows])    # billion USD

    # the model, fit to the last FIT growth rates, and the runs of the next report
    g = np.diff(np.log(revenue))[-FIT:]
    g_mean, g_sd = g.mean(), g.std(ddof=1)
    rng = np.random.default_rng(SEED)
    runs = revenue[-1] * np.exp(g_mean + g_sd * rng.standard_normal(RUNS))
    prices = {K: float(np.mean(runs >= K)) for K in STRIKES}

    # left panel: one bar per quarter, blue for the quarters of the fit
    bars = []
    for k in range(len(revenue)):
        x = BAR_STEP * k + 0.3
        colors = "gdblue/bluefill" if k >= len(revenue) - FIT - 1 else "gdgray/boxfill"
        bars.append(f"{x - BAR_W / 2:.3f}/{x + BAR_W / 2:.3f}/{bar_y(revenue[k]):.3f}/{colors}")
    year_ticks = []
    for k, q in enumerate(quarters):
        if q.endswith("Q1"):
            year_ticks.append(f"{BAR_STEP * k + 0.3:.3f}/{q[:4]}")

    # right panel: a sideways histogram of the runs, and a few runs drawn as lines from the last report
    edges = np.linspace(Z_LOW + 2.0, Z_HIGH - 2.0, BINS + 1)
    counts, _ = np.histogram(runs, bins=edges)
    scale = BAR_LONG / counts.max()
    hist = ", ".join(f"{zoom_y(edges[k]):.3f}/{zoom_y(edges[k + 1]):.3f}/{scale * counts[k]:.3f}" for k in range(BINS))
    fan = ", ".join(f"{zoom_y(r):.3f}" for r in runs[:FAN])
    strike_list = ", ".join(f"{zoom_y(K):.3f}/{K}/{prices[K]:.2f}" for K in STRIKES)

    k_last = len(revenue) - 1
    lines = [
        "% Written by earnings_nvda.py; do not edit by hand.",
        f"% Fit to the last {FIT} growth rates: mean {g_mean:.4f}, sd {g_sd:.4f}. {RUNS} runs, seed {SEED}. "
        f"Median run {np.median(runs):.1f} billion USD. Model prices: "
        + ", ".join(f"{K}: {prices[K]:.3f}" for K in STRIKES) + ".",
        f"\\def\\revBars{{{', '.join(bars)}}}",
        f"\\def\\yearTicks{{{', '.join(year_ticks)}}}",
        "\\def\\revTicks{" + ", ".join(f"{bar_y(v):.3f}/{v}" for v in [0, 30, 60, 90, 120]) + "}",
        f"\\def\\xLastBar{{{BAR_STEP * k_last + 0.3:.3f}}}",
        f"\\def\\yLastBar{{{bar_y(revenue[-1]):.3f}}}",
        f"\\def\\xFitBar{{{BAR_STEP * (k_last - FIT) + 0.3:.3f}}}",
        f"\\def\\yFitBar{{{bar_y(revenue[k_last - FIT]):.3f}}}",
        f"\\def\\xFirstBar{{{0.3:.3f}}}",
        f"\\def\\yFirstBar{{{bar_y(revenue[0]):.3f}}}",
        f"\\def\\yLastZoom{{{zoom_y(revenue[-1]):.3f}}}",
        f"\\def\\histRuns{{{hist}}}",
        f"\\def\\fanRuns{{{fan}}}",
        f"\\def\\strikeLines{{{strike_list}}}",
        "\\def\\zoomTicks{" + ", ".join(f"{zoom_y(v):.3f}/{v:.0f}" for v in [100, 110, 120, 130, 140, 150]) + "}",
        f"\\def\\lastRev{{{revenue[-1]:.1f}}}",
        f"\\def\\firstRev{{{revenue[0]:.2f}}}",
        f"\\def\\fitRev{{{revenue[k_last - FIT]:.1f}}}",
        f"\\def\\gMean{{{g_mean:.3f}}}",
        f"\\def\\gSd{{{g_sd:.3f}}}",
        f"\\def\\runCount{{{RUNS:,}}}",
    ]
    (here / "Fig-L15b-Earnings-nvda.tex").write_text("\n".join(lines) + "\n")

    # checks: 19 quarters, every run drawn inside the zoom, the histogram holds nearly every run, and the model's
    # price falls as the strike rises
    assert len(revenue) == 19 and revenue.max() < BAR_MAX
    assert Z_LOW < np.quantile(runs, 0.001) and np.quantile(runs, 0.999) < Z_HIGH
    assert all(Z_LOW < r < Z_HIGH for r in runs[:FAN])
    assert counts.sum() > 0.995 * RUNS
    assert all(prices[a] > prices[b] for a, b in zip(STRIKES, STRIKES[1:]))
    print(f"mean {g_mean:.4f}, sd {g_sd:.4f}; median run {np.median(runs):.1f}; prices "
          + ", ".join(f"{K}: {prices[K]:.3f}" for K in STRIKES))


if __name__ == "__main__":
    main()
