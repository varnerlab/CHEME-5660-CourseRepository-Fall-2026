#!/usr/bin/env python3
"""Write the NVDA calendar spread of the forward-volatility figure into Fig-L15b-Forward-Volatility-nvda.tex.

The beyond-basic-options example opens a calendar spread on NVDA at the close of October 8, 2026: it sells the call
that expires on October 23 and buys the call that expires on November 20, both at the strike 230 USD. The real
quotes of both calls and NVDA's closes from October 8 to 23 are in Fig-L15b-Forward-Volatility-quotes.csv, read from
the course's options archive.

On October 23, the near call expires, and the spread's profit is the far call's value, minus the near call's payoff,
minus the net premium grown at the risk-free rate. The example values the far call on the CRR tree (American call,
5 levels per day) with the implied volatility of October 8. This script draws that profit against the share price
on October 23, the same profit with the far call's implied volatility of October 23, and the real profit from the
quotes of October 23.

Plot coordinates (cm): the left lanes put session k = 0, ..., 11 at x = X_LEFT[0] + k * step; the right panel maps
the share price and the profit to its box.
"""
import csv
import math
from pathlib import Path

import numpy as np

K = 230.0                                    # strike of both calls (USD/share)
OPEN_DAYS, LEFT_DAYS = 15, 28                # calendar days: Oct 8 to Oct 23, and Oct 23 to Nov 20
LEVELS_PER_DAY = 5                           # CRR levels per day the far call has left, as in the example
Y_BILL, TAU_BILL = 0.0415, 91 / 365          # 13-week bill yield on 2026-10-08 (coupon equivalent), as in the example
X_LEFT = (0.0, 6.0)                          # left lanes, x range (cm)
PRICE_BOX = (3.75, 6.15, 205.0, 235.0)       # share-price lane: y range (cm), price range (USD/share)
IV_BOX = (0.55, 2.75, 0.33, 0.42)            # implied-volatility lane: y range (cm), volatility range
PROFIT_BOX = (8.9, 15.6, 0.55, 6.15)         # right panel: x range and y range (cm)
S_RANGE, P_RANGE = (190.0, 252.0), (-6.5, 6.0)   # share price (USD/share) and profit (USD/share) on the right


def lane_y(v, box):
    """Map a value to its lane's y coordinate (cm)."""
    y0, y1, v0, v1 = box
    return y0 + (y1 - y0) * (v - v0) / (v1 - v0)


def panel_xy(S, profit):
    """Map a share price and a profit (USD/share) to the right panel's coordinates (cm)."""
    x0, x1, y0, y1 = PROFIT_BOX
    x = x0 + (x1 - x0) * (S - S_RANGE[0]) / (S_RANGE[1] - S_RANGE[0])
    y = y0 + (y1 - y0) * (profit - P_RANGE[0]) / (P_RANGE[1] - P_RANGE[0])
    return x, y


def crr_call(S, sigma, T, r, levels):
    """American call premium (USD/share) on the CRR tree with the given number of levels."""
    dt = T / levels
    u = math.exp(sigma * math.sqrt(dt))
    d = 1.0 / u
    p = (math.exp(r * dt) - d) / (u - d)
    disc = math.exp(-r * dt)
    j = np.arange(levels + 1)
    values = np.maximum(S * u ** (levels - j) * d ** j - K, 0.0)
    for n in range(levels - 1, -1, -1):
        j = np.arange(n + 1)
        hold = disc * (p * values[:n + 1] + (1 - p) * values[1:n + 2])
        values = np.maximum(hold, S * u ** (n - j) * d ** j - K)
    return float(values[0])


def read_quotes(path):
    """Read the quotes file: one dict per session, with None for a missing quote."""
    rows = []
    with open(path) as f:
        lines = [line for line in f if not line.startswith("#")]
    for row in csv.DictReader(lines):
        entry = {"date": row["date"]}
        for key in ["close", "near_mid", "far_mid", "far_iv"]:
            entry[key] = None if row[key] == "NA" else float(row[key])
        rows.append(entry)
    return rows


def coordinates(points):
    """Return a TikZ coordinate list of (x, y) pairs (cm)."""
    return " ".join(f"({x:.3f},{y:.3f})" for x, y in points)


def main():
    here = Path(__file__).parent
    quotes = read_quotes(here / "Fig-L15b-Forward-Volatility-quotes.csv")
    first, last = quotes[0], quotes[-1]
    step = (X_LEFT[1] - X_LEFT[0]) / (len(quotes) - 1)

    # the example's risk-free rate, and the net premium paid on October 8, grown to October 23 (USD/share)
    g = math.log(1 + Y_BILL * TAU_BILL) / TAU_BILL
    net = math.exp(g * OPEN_DAYS / 365) * (first["far_mid"] - first["near_mid"])
    T_left = LEFT_DAYS / 365
    levels = LEVELS_PER_DAY * LEFT_DAYS

    # the profit on October 23 against the share price, with the implied volatility of October 8 or October 23
    S_grid = np.linspace(S_RANGE[0], S_RANGE[1] - 2.0, 125)
    curves = {}
    for name, sigma in [("then", first["far_iv"]), ("now", last["far_iv"])]:
        points = []
        for S in S_grid:
            profit = crr_call(S, sigma, T_left, g, levels) - max(S - K, 0.0) - net
            points.append(panel_xy(S, profit))
        curves[name] = points

    # the prediction at the real share price of October 23, and the real profit from the quotes
    S_real = last["close"]
    predicted = crr_call(S_real, first["far_iv"], T_left, g, levels) - max(S_real - K, 0.0) - net
    refit = crr_call(S_real, last["far_iv"], T_left, g, levels) - max(S_real - K, 0.0) - net
    real = last["far_mid"] - max(S_real - K, 0.0) - net

    # the share price and the implied volatility of the far call on each session; the gap has no far quotes
    price_points = [(X_LEFT[0] + k * step, lane_y(q["close"], PRICE_BOX)) for k, q in enumerate(quotes)]
    iv_runs, run = [], []
    for k, q in enumerate(quotes):
        if q["far_iv"] is None:
            if run:
                iv_runs.append(run)
            run = []
        else:
            run.append((X_LEFT[0] + k * step, lane_y(q["far_iv"], IV_BOX)))
    iv_runs.append(run)
    assert len(iv_runs) == 2, "expected one gap in the far call's quotes"

    x_real, y_real = panel_xy(S_real, real)
    _, y_pred = panel_xy(S_real, predicted)
    lines = [
        "% Written by forward_vol_nvda.py; do not edit by hand.",
        f"% Net premium grown to Oct 23: {net:.3f} USD/share. At S = {S_real}: prediction with the Oct 8 implied "
        f"volatility {first['far_iv']}: {predicted:.3f}; with the Oct 23 implied volatility {last['far_iv']}: {refit:.3f}; "
        f"real profit from the quotes: {real:.3f} (USD/share).",
        f"\\def\\priceLine{{{coordinates(price_points)}}}",
        f"\\def\\priceDots{{{', '.join(f'{x:.3f}/{y:.3f}' for x, y in price_points)}}}",
        f"\\def\\ivFirst{{{coordinates(iv_runs[0])}}}",
        f"\\def\\ivSecond{{{coordinates(iv_runs[1])}}}",
        f"\\def\\ivDots{{{', '.join(f'{x:.3f}/{y:.3f}' for x, y in iv_runs[0] + iv_runs[1])}}}",
        f"\\def\\ivGapA{{{iv_runs[0][-1][0]:.3f},{iv_runs[0][-1][1]:.3f}}}",
        f"\\def\\ivGapB{{{iv_runs[1][0][0]:.3f},{iv_runs[1][0][1]:.3f}}}",
        f"\\def\\yStrike{{{lane_y(K, PRICE_BOX):.3f}}}",
        f"\\def\\yIvOpen{{{lane_y(first['far_iv'], IV_BOX):.3f}}}",
        f"\\def\\xEnd{{{price_points[-1][0]:.3f}}}",
        f"\\def\\yPriceEnd{{{price_points[-1][1]:.3f}}}",
        f"\\def\\yPriceStart{{{price_points[0][1]:.3f}}}",
        f"\\def\\yIvEnd{{{iv_runs[1][-1][1]:.3f}}}",
        f"\\def\\xMid{{{X_LEFT[0] + 5 * step:.3f}}}",
        f"\\def\\curveThen{{{coordinates(curves['then'])}}}",
        f"\\def\\curveNow{{{coordinates(curves['now'])}}}",
        f"\\def\\xReal{{{x_real:.3f}}}",
        f"\\def\\yReal{{{y_real:.3f}}}",
        f"\\def\\yPred{{{y_pred:.3f}}}",
        f"\\def\\yZero{{{panel_xy(S_RANGE[0], 0.0)[1]:.3f}}}",
        f"\\def\\xStrikeRight{{{panel_xy(K, 0.0)[0]:.3f}}}",
        "\\def\\sTicks{" + ", ".join(f"{panel_xy(S, 0.0)[0]:.3f}/{S:.0f}" for S in [190, 210, 230, 250]) + "}",
        "\\def\\pTicks{" + ", ".join(f"{panel_xy(S_RANGE[0], p)[1]:.3f}/{p:.0f}" for p in [-6, -3, 0, 3, 6]) + "}",
        "\\def\\priceTicks{" + ", ".join(f"{lane_y(v, PRICE_BOX):.3f}/{v:.0f}" for v in [210, 220, 230]) + "}",
        "\\def\\ivTicks{" + ", ".join(f"{lane_y(v, IV_BOX):.3f}/{v:.2f}" for v in [0.35, 0.40]) + "}",
        f"\\def\\netPremium{{{net:.2f}}}",
        f"\\def\\predicted{{{predicted:.2f}}}",
        f"\\def\\realProfit{{{real:.2f}}}",
    ]
    (here / "Fig-L15b-Forward-Volatility-nvda.tex").write_text("\n".join(lines) + "\n")

    # checks: every point sits in its box, the October 23 implied volatility nearly reproduces the real profit,
    # and the October 8 implied volatility predicts a larger loss than the real one
    for x, y in price_points:
        assert PRICE_BOX[0] < y < PRICE_BOX[1], (x, y)
    for x, y in iv_runs[0] + iv_runs[1]:
        assert IV_BOX[0] < y < IV_BOX[1], (x, y)
    for name in curves:
        for x, y in curves[name]:
            assert PROFIT_BOX[2] < y < PROFIT_BOX[3], (name, x, y)
    assert abs(refit - real) < 0.05, (refit, real)
    assert predicted < real - 0.5, (predicted, real)
    print(f"net premium {net:.3f}; at S = {S_real}: predicted {predicted:.3f}, refit {refit:.3f}, real {real:.3f}")


if __name__ == "__main__":
    main()
