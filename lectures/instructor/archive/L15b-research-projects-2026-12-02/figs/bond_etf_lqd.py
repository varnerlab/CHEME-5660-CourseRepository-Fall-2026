#!/usr/bin/env python3
"""Write LQD's closes, NAVs, and daily premium or discount of March and April 2020 into Fig-L15b-Bond-ETF-lqd.tex.

LQD, the iShares iBoxx $ Investment Grade Corporate Bond ETF, is one of the two ETFs that BIS Bulletin No 6 (Aramonte
and Avalos, April 14, 2020) names among the ETFs that traded more than 5% below their NAVs in mid-March 2020. The
real closes and NAVs are in Fig-L15b-Bond-ETF-lqd.csv, with their sources. The premium (positive) or discount
(negative) of a day is 100 * (close / NAV - 1), in percent.

On March 23, 2020, at 8:00 a.m. EDT, the Fed announced the Secondary Market Corporate Credit Facility, which would
buy investment-grade corporate bonds and U.S.-listed ETFs of them
(https://www.federalreserve.gov/newsevents/pressreleases/monetary20200323b.htm).

Plot coordinates (cm): trading day k = 0, ..., 28 sits at x = X0 + k * X_STEP. The top panel maps the price to
PRICE_BOX, and the bottom panel draws one bar per day for the premium or discount in GAP_BOX.
"""
import csv
from pathlib import Path

X0, X_STEP, BAR = 0.25, 0.37, 0.24          # first day, spacing, and bar width (cm)
PRICE_BOX = (3.0, 6.1, 100.0, 140.0)        # top panel: y range (cm), price range (USD/share)
GAP_BOX = (0.0, 2.0, -6.0, 6.0)             # bottom panel: y range (cm), premium or discount range (%)
FED_DAY = "2020-03-23"                      # the Fed's announcement


def lane_y(v, box):
    """Map a value to its panel's y coordinate (cm)."""
    y0, y1, v0, v1 = box
    return y0 + (y1 - y0) * (v - v0) / (v1 - v0)


def main():
    here = Path(__file__).parent
    with open(here / "Fig-L15b-Bond-ETF-lqd.csv") as f:
        rows = list(csv.DictReader(line for line in f if not line.startswith("#")))
    dates = [r["date"] for r in rows]
    close = [float(r["close"]) for r in rows]
    nav = [float(r["nav"]) for r in rows]
    gap = [100.0 * (c / n - 1.0) for c, n in zip(close, nav)]
    x = [X0 + k * X_STEP for k in range(len(rows))]

    # the bars of the bottom panel: blue below zero (the ETF below its NAV), gray above zero
    zero = lane_y(0.0, GAP_BOX)
    bars = []
    for k in range(len(rows)):
        color = "gdblue" if gap[k] < 0 else "gdgray"
        bars.append(f"{x[k] - BAR / 2:.3f}/{x[k] + BAR / 2:.3f}/{lane_y(gap[k], GAP_BOX):.3f}/{color}")

    low = min(range(len(rows)), key=lambda k: gap[k])
    high = max(range(len(rows)), key=lambda k: gap[k])
    k12 = dates.index("2020-03-12")
    fed = dates.index(FED_DAY)
    lines = [
        "% Written by bond_etf_lqd.py; do not edit by hand.",
        f"% Largest discount {gap[low]:.2f}% on {dates[low]}; largest premium {gap[high]:.2f}% on {dates[high]}.",
        "\\def\\closeLine{" + " ".join(f"({x[k]:.3f},{lane_y(close[k], PRICE_BOX):.3f})" for k in range(len(rows))) + "}",
        "\\def\\navLine{" + " ".join(f"({x[k]:.3f},{lane_y(nav[k], PRICE_BOX):.3f})" for k in range(len(rows))) + "}",
        "\\def\\gapBars{" + ", ".join(bars) + "}",
        f"\\def\\yGapZero{{{zero:.3f}}}",
        "\\def\\gapTicks{" + ", ".join(f"{lane_y(v, GAP_BOX):.3f}/{v:+.0f}" for v in [-5, 0, 5]).replace("+0", "0") + "}",
        "\\def\\priceTicks{" + ", ".join(f"{lane_y(v, PRICE_BOX):.3f}/{v:.0f}" for v in [100, 110, 120, 130, 140]) + "}",
        f"\\def\\xLast{{{x[-1] + 0.3:.3f}}}",
        f"\\def\\xFed{{{x[fed] - X_STEP / 2:.3f}}}",
        f"\\def\\xLow{{{x[low]:.3f}}}",
        f"\\def\\yLowBar{{{lane_y(gap[low], GAP_BOX):.3f}}}",
        f"\\def\\yLowClose{{{lane_y(close[low], PRICE_BOX):.3f}}}",
        f"\\def\\yLowNav{{{lane_y(nav[low], PRICE_BOX):.3f}}}",
        f"\\def\\gapLow{{{gap[low]:.2f}}}",
        f"\\def\\xTwelve{{{x[k12]:.3f}}}",
        f"\\def\\yTwelveBar{{{lane_y(gap[k12], GAP_BOX):.3f}}}",
        f"\\def\\gapTwelve{{{gap[k12]:.2f}}}",
        f"\\def\\xHigh{{{x[high]:.3f}}}",
        f"\\def\\yHighBar{{{lane_y(gap[high], GAP_BOX):.3f}}}",
        f"\\def\\gapHigh{{{gap[high]:+.2f}}}",
        "\\def\\dateTicks{" + ", ".join(f"{x[dates.index(d)]:.3f}/{t}" for d, t in
                                         [("2020-03-02", "Mar 2"), ("2020-03-16", "Mar 16"),
                                          ("2020-03-30", "Mar 30"), ("2020-04-09", "Apr 9")]) + "}",
    ]
    (here / "Fig-L15b-Bond-ETF-lqd.tex").write_text("\n".join(lines) + "\n")

    # checks: 29 trading days, every value inside its panel, and the extremes the BIS bulletin describes
    assert len(rows) == 29
    for c, n, g in zip(close, nav, gap):
        assert PRICE_BOX[2] < min(c, n) and max(c, n) < PRICE_BOX[3]
        assert GAP_BOX[2] < g < GAP_BOX[3]
    assert dates[low] == "2020-03-19" and gap[low] < -5.0, (dates[low], gap[low])
    assert gap[k12] < -5.0 and dates[high] == "2020-03-25"
    assert gap[fed - 1] < 0 < gap[fed]
    print(f"largest discount {gap[low]:.2f}% on {dates[low]}; Mar 12 {gap[k12]:.2f}%; "
          f"largest premium {gap[high]:.2f}% on {dates[high]}")


if __name__ == "__main__":
    main()
