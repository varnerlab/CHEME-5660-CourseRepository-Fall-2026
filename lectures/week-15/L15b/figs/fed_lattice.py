"""
Write Fig-L15b-Fed-Lattice-values.tex, the made-up numbers of the L15b Fed-lattice schematic.

The short rate is the Fed's policy rate, and each step of the lattice is one meeting of the Federal Reserve, one
eighth of a year apart. At each meeting, the Fed cuts the rate by STEP, holds it, or raises it by STEP, so the
lattice has three branches at each node and recombines: after m meetings, the rate is R0 + k STEP for k from -m to m.
The moves are the Fed's quarter-point steps, so they need no estimate. The chances of the three decisions at the
first meeting come from a made-up prediction market.

The script prices a Treasury bill that matures at the second meeting on the lattice, discounting one step at a
time at each node's short rate, and compares the bill's spot rate on the lattice with a made-up market spot rate.
It checks the numbers and writes what the figure needs.

December 1, 2026: written for the research project on the Fed's next decision. Three branches, so the Fed can
also raise the rate.
"""

R0 = 0.0400                    # today's policy rate (1/year), made up
STEP = 0.0025                  # the Fed's quarter-point step
DT = 1.0 / 8.0                 # years between meetings: eight meetings a year
CHANCES = {"cut": 0.64, "hold": 0.31, "raise": 0.05}  # made-up prediction-market chances at meeting 1
MARKET_SPOT = 0.0388           # made-up market spot rate of the bill that matures at meeting 2 (1/year)
N_MEETINGS = 2                 # meetings drawn after today


def bill_price_on_lattice():
    """
    Price today of a bill that pays 1 USD at the second meeting.

    The lattice discounts the first step at today's rate and the second step at the rate after meeting 1.
    """
    rate_after = {"cut": R0 - STEP, "hold": R0, "raise": R0 + STEP}
    expected = 0.0
    for decision, chance in CHANCES.items():
        expected = expected + chance / (1.0 + rate_after[decision] * DT)
    return expected / (1.0 + R0 * DT)


def spot_rate(price):
    """
    Spot rate of a bill with the given price that pays 1 USD after two steps, compounded once per step.
    """
    return (price ** (-0.5) - 1.0) / DT


def main():
    price = bill_price_on_lattice()
    lattice_spot = spot_rate(price)

    # checks: the chances sum to one, the lattice spot rate lies between the lowest and highest paths, and the two
    # spot rates differ by enough to read on the figure
    assert abs(sum(CHANCES.values()) - 1.0) < 1e-12
    assert all(c > 0 for c in CHANCES.values())
    assert spot_rate(1.0 / ((1.0 + R0 * DT) * (1.0 + (R0 - STEP) * DT))) < lattice_spot
    assert lattice_spot < spot_rate(1.0 / ((1.0 + R0 * DT) * (1.0 + (R0 + STEP) * DT)))
    assert abs(round(100 * lattice_spot, 2) - round(100 * MARKET_SPOT, 2)) >= 0.03

    lines = []
    lines.append("% Written by fed_lattice.py. Do not edit by hand.")
    lines.append(f"% Bill price on the lattice {price:.6f}, spot rate {lattice_spot:.4%}; market spot {MARKET_SPOT:.4%}.")
    nodes = []
    edges = []
    for m in range(N_MEETINGS + 1):
        for k in range(-m, m + 1):
            rate = 100.0 * (R0 + k * STEP)
            name = f"n{m}{'m' if k < 0 else 'p'}{abs(k)}"
            nodes.append(f"\\node[ratenode] ({name}) at ({m} * \\xstep, {k} * \\ystep) {{{rate:.2f}\\%}};")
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
    lines.append(f"\\newcommand{{\\qcut}}{{{CHANCES['cut']:.2f}}}")
    lines.append(f"\\newcommand{{\\qhold}}{{{CHANCES['hold']:.2f}}}")
    lines.append(f"\\newcommand{{\\qraise}}{{{CHANCES['raise']:.2f}}}")
    lines.append(f"\\newcommand{{\\latticespot}}{{{100 * lattice_spot:.2f}}}")
    lines.append(f"\\newcommand{{\\marketspot}}{{{100 * MARKET_SPOT:.2f}}}")
    lines.append(f"\\newcommand{{\\nmeetings}}{{{N_MEETINGS}}}")

    with open("Fig-L15b-Fed-Lattice-values.tex", "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"bill on the lattice {price:.6f}, spot {lattice_spot:.4%}; market spot {MARKET_SPOT:.4%}")


if __name__ == "__main__":
    main()
