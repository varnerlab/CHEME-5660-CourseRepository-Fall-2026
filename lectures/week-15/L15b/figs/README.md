# L15b figures

| Figure | Shown in |
|---|---|
| `Fig-L15b-Paper-Day` | Paper Testing a Strategy, before the paper-test algorithm (width 860). One day of a paper test on the time axis of `Fig-L15a-Backtest-Day`, with day $t$ drawn wider and a tick at 10:00. At 10:00 on day $t$, our notebook reads the fills of the last ticket, decides on the close of day $t-1$ (a dashed gray arrow from the closing prices), and sends limit orders at the mid price. A blue bar over day $t$ marks the paper account filling each order at its limit price or better, or not at all by the close. A dashed gray arc runs to 10:00 on day $t+1$, where the next run starts by reading the fills. |
| `Fig-L15b-Laundering-Patterns` | The Beginning, under Money Laundering (width 860). Six money-laundering patterns, each a small transaction graph: ring, chord, layering, mule account, smurfing, and fan-in and fan-out. A copy of `what-could-be/figs/Fig-L15b-Laundering-Patterns`, adapted from the instructor's eCornell figure, with its own palette. |
| `Fig-L15b-Merton` | The Beginning, under Credit Risk (width 760). Merton's model of default: two made-up paths of the firm's assets $A(t)$ from $A(0)$ to the maturity $T$, the face value of the debt $D$ as a dashed red line, and a sideways density of $A(T)$ at $T$ whose red area below $D$ is the real-world default probability. The path that ends above $D$ pays the debt, and the equity holders keep $A(T)-D$. The path that ends below $D$ defaults, and the bondholders take the assets. `merton_paths.py` (seed 5660) writes the paths and the density into `Fig-L15b-Merton-paths.tex`, and asserts that the red area matches the closed-form default probability. |

From this folder, `make` builds each figure's PDF (deck), SVG (notebook), and PNG (preview). The two schematics
use XeLaTeX, `pdf2svg`, and `pdftoppm`. Each `\input`s `schematic-style.tex`, a copy of the L15a style, and
`theme_svg.py` adds the dark screen palette; an unmapped color fails the build. The laundering-patterns figure
builds with pdfLaTeX and keeps its own palette, as in the money-laundering example.

## Alt text: Fig-L15b-Paper-Day

One time axis with three trading days, day t minus 1, day t, and day t plus 1, each drawn as a bar from its open to its close, with day t drawn wider and a tick at 10:00 on day t and on day t plus 1. A box above day t reads: our notebook, at 10:00: 1. read the fills of the last ticket, 2. decide on the close of day t minus 1, 3. send limit orders at the mid price. An arrow runs from the box down to 10:00 on day t. A dashed gray arrow labeled closing prices runs from the close of day t minus 1 up to the box. A thick blue bar runs over day t from 10:00 to the close, labeled: the paper account fills each order at its limit price or better, or not at all by the close. A dashed gray arc runs from the close of day t to 10:00 on day t plus 1, labeled: the next run starts by reading the fills.

## Alt text: Fig-L15b-Laundering-Patterns

Six money-laundering patterns, each drawn as a small transaction graph in its own panel. Panel 1, ring: four red ring members A, B, C, and D pay each other around a cycle. Panel 2, chord: the same cycle with two dashed red extra transfers across it, from A to C and from D to B. Panel 3, layering: a source pays three amber mule accounts in a chain, and the last mule pays a destination. Panel 4, mule account: two blue legitimate accounts pay one amber mule, which pays two other legitimate accounts. Panel 5, smurfing: a source splits one payment into four small transfers through four mules to a destination, with the amounts below the reporting threshold. Panel 6, fan-in and fan-out: three legitimate accounts pay one mule, and another mule pays three legitimate accounts. The legend reads: legitimate account in blue, ring member in red, mule or intermediary in amber, and source or destination in violet.

## Alt text: Fig-L15b-Merton

A plot of the firm's assets A of t in USD against time t in years, from 0 to the maturity T, marked by a vertical dashed line. A dashed red horizontal line marks D, the face value of the debt, due at T. Two paths start from the same point, A of 0, above D. The black path wanders upward and ends above D, with the label: no default, A of T at least D, the firm pays D, and the equity holders keep A of T minus D. The red path stays above D for most of the year, then falls and ends below D, with the label: default, A of T below D, the bondholders take the assets. To the right of T, a sideways bell-shaped curve shows the distribution of A of T. Its part below D is shaded red, with the label: red area, the real-world default probability.
