#!/usr/bin/env python3
"""Write the made-up losses of Fig-L15a-VaR-CVaR.tex into Fig-L15a-VaR-CVaR-bars.tex.

The figure is a schematic, so the losses are made up. They come from the same fixed-seed draw as
stress_paths.py (the 200 made-up markets of Fig-L15a-Stress-Test), so the two figures show the same markets:
- the loss on market p against Treasury bills, as a share of W0: L_p/W0 = 1 - (W_p(T)/W0) exp(-G_F),
  which is minus the NPV of market p over W0; the markets that Fig-L15a-Stress-Test counts as failures
  are the markets with L_p > 0
- the value at risk at the level ALPHA: the ALPHA quantile of the losses, with linear interpolation between
  the sorted losses (the default of the Julia quantile function, which the course's tail_losses uses)
- the conditional value at risk: the average loss on the markets whose loss is at least the VaR
- the bars have width 0.05 W0, with one edge at the VaR, so the bars right of the VaR hold the worst markets

Coordinates (cm): the axis is at y = 0, X_SCALE cm per unit of L/W0, and Y_SCALE cm per market.

Run from this folder: python3 var_bars.py
"""

import math
import random

random.seed(5660)

# the made-up markets: the same draw as stress_paths.py -
N_PATHS = 200          # synthetic markets
N_STEPS = 63           # steps of a synthetic year (one step per 4 trading days)
MU, SIGMA = 0.15, 0.18  # growth rate (1/yr) and volatility (1/sqrt(yr)) of the made-up wealth
G_F = 0.04             # made-up Treasury bill rate (1/yr)
DT = 1.0 / N_STEPS     # one step (yr)

# the figure -
ALPHA = 0.95           # level of the VaR and the CVaR
WIDTH = 0.05           # width of one bar (share of W0)
X_SCALE = 10.0         # cm per unit of L/W0
Y_SCALE = 0.15         # cm per market

# the wealth of each market on the last day, W/W0 (the same order of draws as stress_paths.py) -
last = []
for p in range(N_PATHS):
    w = 1.0
    for k in range(N_STEPS):
        w = w * math.exp((MU - 0.5 * SIGMA ** 2) * DT + SIGMA * math.sqrt(DT) * random.gauss(0.0, 1.0))
    last.append(w)

# the loss of each market against Treasury bills, as a share of W0 -
losses = sorted(1.0 - w * math.exp(-G_F * N_STEPS * DT) for w in last)

# the VaR: the ALPHA quantile, with linear interpolation between the sorted losses -
h = (N_PATHS - 1) * ALPHA       # 0-based position of the quantile
i = math.floor(h)
VaR = losses[i] + (h - i) * (losses[i + 1] - losses[i])

# the CVaR: the average loss on the markets whose loss is at least the VaR -
tail = [v for v in losses if v >= VaR]
CVaR = sum(tail) / len(tail)

# checks: the failures of the stress-test schematic, and the size of the tail -
failures = sum(1 for v in losses if v > 0.0)
assert failures == 48, f"the draw must match stress_paths.py, which has 48 failures, not {failures}"
assert len(tail) == round((1.0 - ALPHA) * N_PATHS), f"the tail must hold a share 1 - ALPHA of the markets, not {len(tail)}"

# the bars: one edge at the VaR -
low = VaR - math.ceil((VaR - losses[0]) / WIDTH) * WIDTH
high = VaR + math.ceil((losses[-1] - VaR) / WIDTH) * WIDTH
n_bins = round((high - low) / WIDTH)
counts = [0] * n_bins
for v in losses:
    k = min(int((v - low) / WIDTH), n_bins - 1)
    counts[k] += 1


def x_of(v):
    return X_SCALE * (v - low)


lines = ["% Written by var_bars.py: the made-up losses of Fig-L15a-VaR-CVaR.tex. Do not edit by hand."]
lines.append(f"% VaR = {VaR:.4f} W0 and CVaR = {CVaR:.4f} W0 at the level {ALPHA}; {len(tail)} of {N_PATHS} markets"
             f" lose at least the VaR, and {failures} lose against Treasury bills.")
bars = []
for k, c in enumerate(counts):
    if c > 0:
        a = low + k * WIDTH
        in_tail = 1 if a >= VaR - 1e-9 else 0
        bars.append(f"{x_of(a):.3f}/{x_of(a + WIDTH):.3f}/{Y_SCALE * c:.3f}/{in_tail}")
lines.append("\\newcommand{\\lossbars}{" + ", ".join(bars) + "}")
lines.append(f"\\newcommand{{\\xlow}}{{{x_of(low):.3f}}}")
lines.append(f"\\newcommand{{\\xhigh}}{{{x_of(high):.3f}}}")
lines.append(f"\\newcommand{{\\xzero}}{{{x_of(0.0):.3f}}}")
lines.append(f"\\newcommand{{\\xvar}}{{{x_of(VaR):.3f}}}")
lines.append(f"\\newcommand{{\\xcvar}}{{{x_of(CVaR):.3f}}}")
lines.append(f"\\newcommand{{\\ytop}}{{{Y_SCALE * max(counts):.3f}}}")

with open("Fig-L15a-VaR-CVaR-bars.tex", "w") as f:
    f.write("\n".join(lines) + "\n")
print(f"wrote Fig-L15a-VaR-CVaR-bars.tex: VaR {VaR:.4f}, CVaR {CVaR:.4f}, {len(tail)} in the tail, "
      f"{failures} losses above 0, range {losses[0]:.3f} to {losses[-1]:.3f}, {n_bins} bars, largest count {max(counts)}")
