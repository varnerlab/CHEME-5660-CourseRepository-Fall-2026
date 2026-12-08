# CHEME 5660 course FAQ

The course companion contains 66 questions across eleven themes and a separate notation lookup organized by lecture. The maintained content source is `content.json`: synthesized questions, short answers, Markdown explanations, lecture links, and notation tables. No individual survey responses or student identifiers are included.

The FAQ is published with the course's existing Documenter/GitHub Pages site at [Course questions](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/faq/). Its HTML templates and base stylesheet were designed with Claude. Search, build, integration, and local refinements are maintained alongside them.

## Update and build

Edit `content.json`, preserving the course's notation and the assumptions in each answer. Build with Pandoc 3.1.11.1, which reproduces the published pages exactly. Pandoc 3.5 and later write different MathML on every page, for example minus signs as identifiers. With Python 3 and that Pandoc first on the `PATH`, run from the repository root:

```sh
python3 code/docs/faq-src/build_site.py --output code/docs/src/faq
```

Commit the content source and regenerated files together. Documenter copies the static files from `src/faq` into the documentation build. The publishing workflow needs no additional service or frontend build. Search uses the local index; equations use native MathML. The FAQ adds no analytics, external fonts, or runtime network dependencies.

`design.json` holds the original templates and stylesheet, and `refinements.css` holds integration adjustments. `design-provenance.json` records the designer and template hash.

## Review and verification

[The answer audit](ANSWER-AUDIT.md) records the prepublication corrections, assumptions, and review coverage. The numeric checks require NumPy and SciPy:

```sh
python3 code/docs/faq-src/verify_math.py
```

After building the documentation, browser checks require Beautiful Soup and Playwright with Chromium:

```sh
python3 code/docs/faq-src/verify_site.py --site code/docs/build/faq
```

These checks cover internal links and anchors, search/filter state, notation symbols, keyboard controls, no-JavaScript navigation, and page overflow at 360 pixels. Reports and screenshots are written to the ignored `qa` directory beside the scripts.

One answer reports a simulation that is not in the lecture notebooks: the sweep over the fraction of switching traders in the rule-switch answer. It reruns with the L12b example code and checks every written value (about a minute, with the course Julia environment):

```sh
julia code/docs/faq-src/verify_rule_switch.jl
```

All fourteen question areas in the earlier survey FAQ are represented: drift versus mean growth; growth/return/volatility units; correlated shocks; independence; covariance scaling; forecasting versus pricing; lattice calibration; volatility's purpose; model limitations; prediction-band coverage; terminal NPV probabilities; EMA updates; portfolio weights; and daily leveraged compounding. Additional questions follow the Weeks 1–6 course reference. This is thematic coverage, not a claim that each individual response has its own page.

The Options & premiums theme (October 27, 2026) answers the most frequent requests in the L9a/L9b engagement survey: why options are priced with the risk-neutral probability, how the continuation value is computed at a lattice node, why early exercise can pay for a put but not for a call, where the CRR up and down factors come from, what each term in the BSM formula means, and how implied volatility is found. Requests about selling options are left to the lectures that cover them.

The Agent-based markets theme (November 17, 2026) answers the most frequent confusions in the L12a/L12b engagement survey: what the temperature does in the Boltzmann choice rule, why a middle temperature lowers the minority game's volatility, what decides whether a Farmer–Joshi price drop fades or turns into a crash, how to read a Wolfram rule number, how many traders a rule switch needs to produce a Sell majority, how the dealer sets the quote and the execution price, and which of the three models answers which question.

The Practicum & paper test theme (December 2, 2026) answers the instructor's questions about the practicum in plain steps: the overall flow, the paper test, unfilled orders, the commands, the files, the fund settings, and the Expert track's `decide(...)` function. Each answer was checked against the released practicum, tag `practicum-cheme-4660-5660-2026.1`. On December 3, 2026, a question on the Alpaca setup added the steps that the released paper-trading guide leaves out: signing up, opening a new paper account, and generating the key and secret, which Alpaca shows only once. These steps were checked against Alpaca's paper trading documentation. On December 4 and 5, 2026, the practicum answers were updated for release 2026.3, tag `practicum-cheme-4660-5660-2026.3`: the `run.jl orders` command, the `order_type` line, and a question on moving work from release 2026.1. On December 7, 2026, the practicum answers were checked again against the code of release 2026.3, and two questions at the instructor's request explain why the multiple-asset GBM model and the general factor model use the Cholesky decomposition, and why the practicum keeps the Alpaca credentials file in another place than the L14a example. A third question lists the main changes of practicum release 2026.3 and says that students can submit with either release. On December 8, 2026, a question at the instructor's request explains that the practicum's `moneyness` setting is the distance of the strike price from the share price, as a fraction of the share price, and relates it to the lectures' moneyness $K/S(0)$. The same day, a second question explains that the practicum's minimum variance sleeve approximates the long-only problem LO-1 of L6a, and compares the two sets of weights for the practicum's fund B.
