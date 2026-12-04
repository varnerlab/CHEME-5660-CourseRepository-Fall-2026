# L15b figures

| Figure | Shown in |
|---|---|
| `Fig-L15a-Stress-Test` | Review: Stress-Testing a Strategy, after its second paragraph (width 860), copied from `week-15/L15a/figs` with its PDF for the deck. Stress-test wealth paths on synthetic markets from one starting wealth, with the failures in darker red. `L15a/figs/stress_paths.py` and `Fig-L15a-Stress-Test.tex` make it, so edit it there and copy it again. |
| `Fig-L15b-Paper-Day` | Paper Testing a Strategy, before the paper-test algorithm (width 860). One day of a paper test on the time axis of `Fig-L15a-Backtest-Day`, with day $t$ drawn wider and a tick at 10:00. At 10:00 on day $t$, the paper command reads the fills of the last run's orders, runs the strategy's rules on the prices, the closes through day $t-1$ (a dashed gray arrow from the closing prices) and the latest trades, and writes limit orders at the mid price. A blue bar over day $t$ marks the paper account filling each order at its limit price or better, in full, in part, or not at all. A dashed gray arc runs to 10:00 on day $t+1$, where the next run starts by reading the fills. |

## Building

From this folder, `make` builds each figure's PDF (deck), SVG (notebook), and PNG (preview). The figures use
XeLaTeX, `pdf2svg`, and `pdftoppm`. Each `\input`s `schematic-style.tex`, a copy of the L15a style, and
`theme_svg.py` adds the dark screen palette. An unmapped color fails the build.

The research-project figures, with their scripts and data, moved to
`lectures/instructor/archive/L15b-research-projects-2026-12-02/figs` on December 2, 2026.

## Alt text: Fig-L15b-Paper-Day

One time axis with three trading days, day t minus 1, day t, and day t plus 1, each drawn as a bar from its open to its close, with day t drawn wider and a tick at 10:00 on day t and on day t plus 1. A box above day t reads: the paper command, at 10:00: 1. read the fills of the last run's orders, 2. run the strategy's rules on prices, 3. write limit orders at the mid price. An arrow runs from the box down to 10:00 on day t. A dashed gray arrow labeled closing prices runs from the close of day t minus 1 up to the box. A thick blue bar runs over day t from 10:00 to the close, labeled: the paper account fills each order at its limit price or better, in full, in part, or not at all. A dashed gray arc runs from the close of day t to 10:00 on day t plus 1, labeled: the next run starts by reading the fills.
