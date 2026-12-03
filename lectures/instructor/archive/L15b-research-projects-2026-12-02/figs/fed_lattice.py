"""
Write Fig-L15b-Fed-Lattice-values.tex, the numbers of the L15b Fed-lattice figure, from real prices of December 2, 2026.

The lattice runs from today (Wednesday, December 2, 2026) through the Fed's meetings of December 8-9 and January 26-27.
At each meeting the Fed raises its target range by a quarter point, holds it, or cuts it by a quarter point, so each
node has three branches and the lattice recombines. A new range takes effect the day after the meeting (December 10
and January 28).

Inputs, all read on December 2, 2026, between 18:53 and 18:56 EST:
- Target range 3.75-4.00%, set at the September 15-16, 2026 meeting and held on October 28, 2026
  (https://www.federalreserve.gov/newsevents/pressreleases/monetary20261028a.htm).
- Effective federal funds rate 3.89% on December 1, 2026 (NY Fed,
  https://markets.newyorkfed.org/api/rates/unsecured/effr/last/5.json). The lattice's overnight rate is the effective
  rate, and each quarter-point step of the range moves it by a quarter point.
- Kalshi's yes bid and ask for each decision (series KXFEDDECISION, events 26DEC and 27JAN,
  https://api.elections.kalshi.com/trade-api/v2/markets?event_ticker=KXFEDDECISION-26DEC). The chance of each branch is
  the mid price, with a move larger than a quarter point counted as a quarter point, scaled so the three chances sum
  to one. The January chances are the same at every December node.
- Treasury daily bill rates of December 2, 2026, coupon equivalent: 4-week 4.20%, 13-week 4.32%
  (https://home.treasury.gov/resource-center/data-chart-center/interest-rates/daily-treasury-rate-archives/bill-rates-2026.csv).
  The 4-week bill matures on December 31, 2026, and the 13-week bill on March 4, 2027, counted from settlement on
  December 3.

On the lattice, a bill that pays 1 USD at maturity is worth the chance-weighted average, over the paths, of
1 / prod(1 + r * days / 365), with each overnight rate r held over the days it applies. Its coupon-equivalent yield is
(1 / price - 1) * 365 / days, the convention of the Treasury's table.

December 2, 2026: rewritten with the real prices, at the instructor's request for concrete figures. The first version
used made-up rates and chances.
"""

RANGE_LOW = 3.75                      # lower end of today's target range (%)
EFFR = 0.0389                         # effective federal funds rate on December 1, 2026 (1/year)
STEP = 0.0025                         # the Fed's quarter-point step (1/year)

# Kalshi yes (bid, ask) on December 2, 2026, by decision: cut >25, cut 25, hold, hike 25, hike >25 (USD per contract)
KALSHI = {
    "Dec": {"cut_more": (0.00, 0.01), "cut": (0.00, 0.01), "hold": (0.01, 0.02), "raise": (0.94, 0.95),
            "raise_more": (0.04, 0.05)},
    "Jan": {"cut_more": (0.02, 0.03), "cut": (0.01, 0.02), "hold": (0.32, 0.33), "raise": (0.63, 0.64),
            "raise_more": (0.01, 0.02)},
}

# days each overnight rate applies, counted from settlement on December 3: before the December decision takes effect
# (Dec 3 to Dec 10), between the two decisions (Dec 10 to Jan 28), and after the January decision (Jan 28 to Mar 4)
DAYS = (7, 49, 35)
BILLS = [("4-week", 28, 4.20), ("13-week", 91, 4.32)]   # name, days to maturity, Treasury coupon-equivalent yield (%)


def three_chances(quotes):
    """
    Return the chances of a cut, a hold, and a raise from one meeting's Kalshi quotes.

    Each chance is a mid price. A move larger than a quarter point counts as a quarter point, and the three chances
    are scaled to sum to one.
    """
    mid = {}
    for decision, (bid, ask) in quotes.items():
        mid[decision] = 0.5 * (bid + ask)
    cut = mid["cut"] + mid["cut_more"]
    hold = mid["hold"]
    rise = mid["raise"] + mid["raise_more"]
    total = cut + hold + rise
    return {"cut": cut / total, "hold": hold / total, "raise": rise / total}


def bill_yield_on_lattice(days_to_maturity, dec, jan):
    """
    Return the coupon-equivalent yield (%) on the lattice of a bill that matures after days_to_maturity days.
    """
    moves = {"cut": -STEP, "hold": 0.0, "raise": STEP}
    price = 0.0
    for d1, p1 in dec.items():
        for d2, p2 in jan.items():
            rates = (EFFR, EFFR + moves[d1], EFFR + moves[d1] + moves[d2])
            left = days_to_maturity
            growth = 1.0
            for k in range(3):
                days = min(left, DAYS[k])
                growth = growth * (1.0 + rates[k] * days / 365.0)
                left = left - days
            price = price + p1 * p2 / growth
    return 100.0 * (1.0 / price - 1.0) * 365.0 / days_to_maturity


def range_label(k):
    """Label of the target range k quarter-point steps from today's range, such as 3.75--4.00\\%."""
    low = RANGE_LOW + 0.25 * k
    return f"{low:.2f}--{low + 0.25:.2f}\\%"


def main():
    dec = three_chances(KALSHI["Dec"])
    jan = three_chances(KALSHI["Jan"])
    lattice = [bill_yield_on_lattice(days, dec, jan) for _, days, _ in BILLS]

    # checks: the chances sum to one, a raise is the most likely December decision, the bills fit inside the three
    # meetings' days, and every lattice yield lies between the all-cut and all-raise paths
    assert abs(sum(dec.values()) - 1.0) < 1e-12 and abs(sum(jan.values()) - 1.0) < 1e-12
    assert dec["raise"] > 0.9
    assert BILLS[-1][1] == sum(DAYS)
    for (name, days, treasury), y in zip(BILLS, lattice):
        assert 100 * (EFFR - 2 * STEP) < y < 100 * (EFFR + 2 * STEP), (name, y)

    lines = ["% Written by fed_lattice.py. Do not edit by hand."]
    lines.append(f"% December chances {dec}; January chances {jan}.")
    lines.append("% Lattice yields: " + ", ".join(f"{n} {y:.3f}%" for (n, _, _), y in zip(BILLS, lattice)) + ".")
    nodes, edges = [], []
    for m in range(3):
        for k in range(-m, m + 1):
            name = f"n{m}{'m' if k < 0 else 'p'}{abs(k)}"
            nodes.append(f"\\node[ratenode] ({name}) at ({m} * \\xstep, {k} * \\ystep) {{{range_label(k)}}};")
            if m >= 1:
                for parent_k in (k - 1, k, k + 1):
                    if -(m - 1) <= parent_k <= m - 1:
                        parent = f"n{m - 1}{'m' if parent_k < 0 else 'p'}{abs(parent_k)}"
                        edges.append(f"\\draw[edge] ({parent}) -- ({name});")
    lines.append("\\newcommand{\\latticenodes}{%")
    lines.extend("  " + n for n in nodes)
    lines.append("}")
    lines.append("\\newcommand{\\latticeedges}{%")
    lines.extend("  " + e for e in edges)
    lines.append("}")
    for meeting, chances in [("dec", dec), ("jan", jan)]:
        for decision, chance in chances.items():
            lines.append(f"\\newcommand{{\\{meeting}{decision}}}{{{chance:.3f}}}")
    lines.append(f"\\newcommand{{\\latticeshort}}{{{lattice[0]:.2f}}}")
    lines.append(f"\\newcommand{{\\latticelong}}{{{lattice[1]:.2f}}}")
    lines.append(f"\\newcommand{{\\treasuryshort}}{{{BILLS[0][2]:.2f}}}")
    lines.append(f"\\newcommand{{\\treasurylong}}{{{BILLS[1][2]:.2f}}}")
    lines.append(f"\\newcommand{{\\effr}}{{{100 * EFFR:.2f}}}")
    with open("Fig-L15b-Fed-Lattice-values.tex", "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"December {dec}\nJanuary {jan}")
    for (name, days, treasury), y in zip(BILLS, lattice):
        print(f"{name} bill: lattice {y:.3f}%, Treasury {treasury:.2f}%")


if __name__ == "__main__":
    main()
