# L15b design: The End of the Beginning (the paper test, a course review, and what could be)

Status: ready for Jeff's approval, 2026-11-30 (builder check done, Jeff's answers in). Not committed.

## Intent and the why

L15b (Thursday, December 3, 2026, in person) is the last CHEME 4660/5660 lecture. It has two halves.

1. **The paper test.** Students take a strategy they backtested and stress-tested in L15a to an Alpaca paper
   account. The practicum (released December 1) ends with the same step, so L15b rehearses it the week students
   start it, the way L15a rehearses the backtest and the stress test.
2. **The review and what could be.** The course review is told in three parts, the Beginning, the Middle, and the
   End, and closes with "but is it really the end?". Each part reviews what we built and then shows what the same
   tools could do with more time. The items came from the eCornell class and from Jeff: credit risk, money
   laundering, models beyond GBM, more options positions, and event contracts.

Jeff's message (11-30): "while it seems like we did a lot, we really only did a small amount of foundational
things — we really need another semester." The title, "The End of the Beginning," and the closing Churchill quote
carry that message.

Jeff's rule (11-30): every "what could be" item has a notebook students can run from the week-15 bundle. No
"what could be" item is a link to another release or another repository.

## Goals

- One lecture notebook, `CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb`, and its deck.
- Six runnable notebooks, each with exactly three `## Task N:` sections:
  1. the paper test (the first half's example);
  2. credit risk;
  3. money laundering;
  4. beyond GBM (jump GBM, GARCH, Heston);
  5. beyond the basic options (ratio and calendar spreads, an FX option, an interest-rate option);
  6. event contracts.
- Every notebook runs in the course environment from the week-15.1 bundle. No new packages.
- Where a source notebook exists, copy it and modify it (Jeff, 11-30). New code goes only where nothing exists.
- The paper test leaves the paper account clean for the practicum: no positions and no open orders after its
  close-out.

## Non-goals and anti-goals

- No link to another release or repository from any L15b notebook or the deck. That rules out the week-2
  default-risk notebook (its content is copied instead) and the eCornell repository (its GNN is ported instead).
  Links to package documentation and outside references stay allowed, as in every lecture.
- No new packages in the course environment. The GNN port uses Flux, which the environment already has.
- No copy of the practicum's paper engine (`src/Paper.jl`) into the course bundle. The paper test runs the course
  engine and the L15a strategy files (Jeff picked option A, 11-30).
- The paper-test notebook never sends an order unless a student turns live trading on.
- Anti-goal: a paper test that leaves positions or orders in the account a student uses for the practicum.
- Anti-goal: "what could be" sections that teach the new method in full in the lecture. The lecture gives the
  idea and the tool it starts from. The notebook does the work.

## Constraints

- **Dates.** Today is Monday 11-30. L15a is Tuesday 12-01 (in person). L15b is Thursday 12-03. The week-15.1
  bundle (both meetings) must be tagged and drafted before Thursday's class; Jeff publishes it. The L15a Monday
  runbook (data rerun and the 7-hour 200-market run) also runs tonight. The L15b builders are light and run beside
  it.
- **Market hours.** The saved paper run needs two runs on two trading days, after 10:00 AM ET: the first places the
  orders, and the second reads the fills and closes out. Tuesday 12-01 and Wednesday 12-02 are the only two days
  before class. The live order in Thursday's class needs the class to meet while the market is open.
- **Style.** The shared notebook style guide, AGENTS.md, the prose-density rule in CLAUDE.md, and the memory rules
  apply to every notebook and to the deck. The ones that bite most here:
  - exactly three Tasks per example, each opening with one sentence, and Task 3 changes one thing and compares;
  - three LOs, three core concepts, three for-understanding bullets, and three Key Takeaways in the lecture;
  - no lecture-number references in student text ("Previously, we …");
  - never start a sentence with a symbol;
  - define every symbol at first use and add every new symbol to the FAQ notation (`content.json`) in the same pass;
  - name each returned variable as `name::Type` before its code cell;
  - link each new library function at first use;
  - asserts at the bottom of the cell;
  - no hardcoded model values in helpers: every setting is a Constants-cell constant passed as an argument;
  - helper code in `src/` in beginner syntax: explicit loops, no closures, no `do` blocks, no ternaries;
  - lecture figures are schematics, previewed before they go in ("picture first").
- **Bundle size.** The week-15 bundle already carries the L15a data (about 75 MB for the synthetic runs). L15b
  adds only small files.

## Approaches

**How much to build by Thursday.** Considered: (1) all six notebooks by Thursday; (2) two releases, three
notebooks Thursday and two the next week; (3) one notebook per review part. Jeff picked (1): "I want 1: but can't
you just copy and modify existing notebooks?" Option 2 would have put dead links in Thursday's lecture or a second
lecture edit. Option 3 would mix unrelated ideas in one notebook and lose the three-task shape.

**The paper test.** Considered: (A) the course engine, one live day, with a saved run; (B) a copy of the
practicum's paper step; (C) a saved run only, with no live trade. Jeff picked (A) (11-30). Option B would put a
second engine in the course bundle. Option C gives no live trade.

**Accounts (Jeff, 11-30): no new accounts for anyone.** A second paper account was dropped: Jeff made a new paper
account on 11-30 and will not make another. The saved run is recorded in that account. Students use the one paper
account they already have. The close-out at the end of each run leaves the account with no paper-test positions and no
open paper-test orders. The practicum's fresh-account check also needs equity of at least USD 99,000. So the paper
test invests only the budget `equity_fraction × equity` (`0.10` in the Constants cell, Jeff 12-01), the symbol
$\phi$ in the lecture. The orders use fractional shares (Jeff 12-01; every ticker of the 505 can trade in fractions),
so at 10% all 36 tickers get an order (read-only run, 12-01). An order worth less than USD 1 is left out.

## Folder layout (Claude's call)

```
lectures/week-15/L15b/
  CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb
  CHEME-5660-L15b-Example-Paper-Test-Fall-2026.ipynb
  Include.jl                 loads the course engine, and the L15a strategy files from ../L15a/strategies
  src/Helper.jl              paper-test functions (ticket, safety checks, fills, comparison)
  conf/apidata-template.toml credentials template of the paper account (the student's one account)
  conf/.gitignore            ignores conf/apidata.toml
  data/                      the saved paper run (TOML/CSV, small)
  figs/                      lecture schematics and their sources
  slides/                    the deck
  what-could-be/
    Include.jl               one Include for the five notebooks
    src/CreditRisk.jl  src/Laundering.jl  src/BeyondGBM.jl  src/BeyondOptions.jl  src/EventContracts.jl
    data/                    small inputs only
    figs/
    CHEME-5660-L15b-Example-Credit-Risk-Fall-2026.ipynb
    CHEME-5660-L15b-Example-Money-Laundering-Fall-2026.ipynb
    CHEME-5660-L15b-Example-Beyond-GBM-Fall-2026.ipynb
    CHEME-5660-L15b-Example-Beyond-Basic-Options-Fall-2026.ipynb
    CHEME-5660-L15b-Example-Event-Contracts-Fall-2026.ipynb
  README.md
```

- One `src` file per notebook, so the parallel builders never edit the same file.
- The paper test and the beyond-GBM notebook read the L15a data and strategy files through `../L15a`. Both
  meetings are in the week-15.1 bundle, so this stays inside one release, and the 75 MB of L15a data is not copied
  twice (Claude's call).
- The August placeholder (`…Final-Trading-Challenge…`, `…Captured-Operations…`, `figs/Fig-Bandit-Problem-Schematic.svg`,
  `figs/Fig-Schematic-RL.svg`) moves to `lectures/archive/week-15-L15b-placeholder-2026-11-30/`.

## The lecture

**Title block.** "L15b: The End of the Beginning", Thursday, December 3, 2026. The text above the LOs is a link
sentence and a question, about 30–35 words.

**Learning objectives (three).**
1. Paper-test a strategy: place a day's limit orders in a paper account, read the fills, and compare them with
   the fills the trading engine assumed.
2. Review the course in three parts: cash flows and bonds; growth rates, portfolios, and options; and synthetic
   markets and testing a strategy.
3. Extend the course tools: describe the one new piece that credit risk, money laundering, models beyond GBM,
   more options positions, and event contracts each add to a tool we already have.

The "What you need to know" box has three core concepts and three for-understanding bullets that pair with these.

**Examples.** All six links, in lecture order, as "[▶ Title](link). In this example, …".

**Company profile: Kalshi (Jeff, 11-30: "big deal now. Kids love Kalshi").** After Examples, as in the other
lectures. It teaches the idea behind the event-contracts item: a contract that pays 1 USD if an event happens, so
its price in cents reads as the market's probability. Bullets carry dated facts tied to the lecture, each checked
against the page it cites. Kalshi's legal and regulatory fights stay out, under the profile rule (Jeff tells those
stories live). A video, if any, comes from Kalshi's own channel, checked with oEmbed.

**Section 1: Paper Testing a Strategy (about half the class).**
- Lead: a paper test is the third test a strategy faces. The backtest gave one historical outcome, and the stress
  test gave a range of outcomes. The paper test trades at real prices with simulated money.
- The paper-test algorithm as pseudocode (Initialize, the daily steps, Output): read yesterday's ticket and its
  fills; cancel the unfilled orders; update the books; pull the closes the stored data lacks; run the engine one
  day, which decides only if a trigger fires; price the limit orders from the latest quotes; check the account;
  send the orders; log the ticket.
- What the paper test shows that the backtest and the stress test cannot: limit orders that never fill, partial
  fills, fill prices that differ from the next open, and the books kept in step with the broker's records.
- A safety box: live trading is off by default, the notebook stops if the account holds practicum orders, and
  each live run ends by closing its positions and canceling its open orders, so the account is clean for the
  practicum.

**Section 2: The End of the Beginning.** A one-paragraph lead, then four parts.
- **The Beginning.** Review: cash flows as abstract assets, the time value of money and NPV, and Treasury bills,
  notes, and bonds with yield, duration, and convexity. What could be: credit risk, then money laundering.
- **The Middle.** Review: growth rates and their stylized facts, lattices and GBM, portfolios from minimum
  variance through the single index model and utility, and options from payoff and profit through BSM, the
  American tree, the Greeks, and composite contracts. What could be: beyond GBM, beyond the basic options, then
  event contracts.
- **The End.** Review: agent-based markets, synthetic markets from jump hidden Markov models and the general
  factor model, the trading engine, the backtest, the stress test, and the paper test. Review only, with no "what
  could be" item and no bandit notebook (Jeff, 11-30).
- **But is it really the end?** Churchill, Mansion House, November 10, 1942: "Now this is not the end. It is not
  even the beginning of the end. But it is, perhaps, the end of the beginning." Then next steps (independent study,
  spring courses; reuse the 2025 "If we only had more time" list after checking every link) and Jeff's line, "we
  really need another semester."

Each review part is a few sentences of what we built, in Jeff's text where 2025 or 2026 text exists. Each "what
could be" item is one short subsection: the question, the tool it starts from, the one new piece it needs, and its
example link. Good versus bad debt goes in the credit-risk subsection as one paragraph: borrowing is good debt
when what it pays for grows faster than the loan's interest rate, and a lender prices a bad credit risk with a
higher rate.

**Figures (Claude's call, each previewed before it goes in).** At most one schematic per part:
- the paper-test day (ticket → orders → fills → books), in the course figure style;
- the six laundering patterns, adapted from the eCornell `Fig-AMLPatterns.tex` (Jeff's own figure);
- a Merton schematic: the firm's assets on a GBM path, the debt as a barrier at maturity, default below it.

**Summary.** Three Key Takeaways that pair with the three LOs, then the disclaimer.

**Deck.** `slides/CHEME-5660-L15b-Slides-Fall-2026.tex` mirrors the notebook order with compact frames, PDF
figures, no deck-only content. Built with the course `vnslides.sty`.

**Notation.** Every new symbol gets a row in `code/docs/faq-src/content.json` under L15b, and `notation.html` is
rebuilt with the pinned Pandoc. One `__Notation:__` link under the LOs.

## The six notebooks

Each notebook follows the example standard: Setup (include cell), Constants, three Tasks, Summary with three Key
Takeaways, Disclaimer. "What do we see?" boxes stay generic, because every setting is student-set.

### 1. The paper test (`L15b/`, new code, reuses the L15a engine and strategy files)

Constants: the same strategy cell as the L15a backtest example (`my_picking`, `my_weighting`, `my_hedge`, the
estimates setting), plus `live_trading = false`, `send_orders = false`, and the order tag prefix `l15b-`.

- **Task 1: Write the day's ticket.** In live mode, pull the daily closes the stored data lacks from Alpaca (the
  SIP feed, as the L15a pull did), so the decision uses yesterday's close. Run the engine with a first decision on
  the last close: the first trigger gives the target book (`MyStudyResult.targets`). Turn the difference between
  the target book and the account's positions into limit orders, priced from the latest quotes with the
  practicum's limit-price rule (read `ticket_entry` in the practicum's `src/Paper.jl`). In saved mode, load the
  recorded closes, quotes, and ticket.
- **Task 2: Send the orders and read the fills.** Run the safety checks, then send the orders (live mode with
  `send_orders = true`) with the `Alpaca` SDK (`submit_order`, tagged `l15b-YYYYMMDD-NN` as the
  `client_order_id`). A second run, on a later trading day, reads the orders by tag (`list_orders`), cancels the
  unfilled ones (`cancel_order`), and reads the positions (`list_positions`). The second run then closes the
  positions the `l15b-` orders opened and cancels every open `l15b-` order, so the account is fresh again for the
  practicum's account check (Claude's call, after the builder check: students run the example in the same
  account they use for the practicum, and the `prac-` check alone cannot keep that account fresh). The close-out
  sits behind its own constant, `close_out = false`, and is recorded in the saved run. In saved mode, load the
  recorded orders, fills, and close-out.
- **Task 3: Compare the paper fills with the engine's fills.** Change one thing, the fill rule: the engine fills
  every order at the next open, and the paper account fills limit orders or leaves them unfilled. Compare the two
  books: the share of orders filled, the price difference in USD per share, and the wealth difference in USD.

Safety checks (in `src/Helper.jl`, run before any order is sent):
- Read credentials from `L15b/conf/apidata.toml` when that file exists, and otherwise from `~/.alpaca/apidata.toml`,
  the file the practicum guide already has students make, so no student sets up keys twice (Claude's call, after
  Jeff's no-new-accounts answer). Never print the key or the secret.
- Refuse an endpoint other than `https://paper-api.alpaca.markets/v2`.
- Read the account's order history (`list_orders`, status all) and stop with a plain message if any order's
  `client_order_id` starts with `prac-`.
- Refuse to send outside market hours (`get_clock`).

The saved run: recorded in one paper account on Tuesday 12-01 (orders) and Wednesday 12-02 (fills and
close-out), with Jeff's go-ahead before any order is placed. It is saved as small TOML/CSV files in
`L15b/data/saved-run/`. Live runs write to `L15b/data/live/` and never overwrite the saved run (Claude's call).
`data/live/` gets its own `.gitignore`, and `scripts/release-week.sh` gets an exclude for it, so a live run never
ships. The paper-test notebook and its safety checks are built and dry-run in
saved-mode form first, on Monday night, so the Tuesday recording does not wait on the other builders. Every key and secret
stays out of the saved files. Credentials never reach the bundle: `conf/.gitignore` ignores `apidata.toml`, and
`scripts/release-week.sh` already excludes and checks for it.

### 2. Credit risk (`what-could-be/`, copied from `week-2/L2a/advanced/default-risk/`)

- **Task 1: Price a bond that may default.** The L2a notebook's three parts condensed into one task: a Bernoulli
  payment, recovery after a default, and a coupon bond with one default time, with its Monte Carlo check.
- **Task 2: Find a firm's default probability with Merton's model.** The firm's assets follow GBM. The debt's face
  value is due at maturity, and the firm defaults if its assets are below that face value. Equity is a European
  call on the assets with the face value as the strike, priced with the course BSM `premium` (the firm's assets
  are not a listed American contract, so the no-BSM-with-American-contracts rule does not apply). Two
  probabilities come out (Claude's call, after the builder check):
  - The real-world default probability, with the assets' real-world growth rate, measures creditworthiness. A
    Monte Carlo of the asset paths with the course GBM checks it.
  - The risk-neutral default probability prices the debt. Merton's debt value is the assets minus the equity.
    It equals the Task 1 formula with the risk-neutral survival probability and Merton's recovery, the expected
    assets at default divided by the face value, which ties Task 2 back to Task 1 as a check.
- **Task 3: Compare a good credit with a bad credit.** Change one thing, the firm's debt, from a low to a high
  share of its assets. Compare the real-world default probability and the lending rate that Merton's debt value
  implies (the yield of the debt at that price), for the good and the bad credit.

### 3. Money laundering (`what-could-be/`, ported from eCornell `session-4/…-Optional-FraudDetectionGNN-May-2026.ipynb`)

The eCornell notebook already has three tasks, which stay:
- **Task 1: Inspect the transaction graph.** Accounts are nodes, transfers are cash flows from one account to
  another, and the planted laundering rings hide among ordinary accounts. Their summary numbers look alike.
- **Task 2: Train and test a graph neural network.** The three-layer self-plus-neighbors network, with the
  confusion matrix, precision, recall, and F1 on the held-out accounts.
- **Task 3: Remove the graph.** Change one thing: a network of the same size that sees only each account's
  summary numbers, compared with the graph network.

Port rules: the graph layer becomes plain Flux (`H' = σ(W₁H + W₂HA + b)`, a product with the adjacency matrix),
so neither `GraphNeuralNetworks.jl` nor `Graphs.jl` is needed. The graph plot uses Plots with a hand-built
layout. Training passes the loss function and its arguments to Flux, with no closure. The prose is rewritten to
the course style; the eCornell text is a source, not the voice.

### 4. Beyond GBM (`what-could-be/`, Heston copied from eCornell `CHEME-132/module-2/…-Advanced-Heston-Model.ipynb`)

Data: `SPY` daily growth rates from the L15a `prices.jld2`, over the fit window 2016–2024. Each task compares a
model's simulated growth rates with SPY's on the two course checks, the histogram against the Normal and the ACF
of |g| over 252 lags with its 95% band.
- **Task 1: Jump GBM.** GBM plus random jumps. Fit the jump rate and size from SPY, simulate, and compare the tails.
- **Task 2: GARCH.** Today's variance depends on yesterday's growth rate and variance. Fit it by maximum likelihood
  with JuMP and MadNLP, which are in the course environment, simulate, and compare the ACF of |g|.
- **Task 3: Heston.** Change one thing: the volatility gets its own random, mean-reverting path, with the course
  package's `MyHestonModel` and `solve`. Compare the same two checks.

### 5. Beyond the basic options (`what-could-be/`, Task 1 copied from the L11a composite-contract example)

- **Task 1: Ratio and calendar spreads.** A 1×2 call ratio spread uses the existing `sense` and `copy` fields of
  the contract types. A calendar spread sells a near call and buys a far call at the same strike. Its profit at
  the near expiration values the far call on the course CRR tree for its remaining time, so the profit is a
  smooth curve rather than a hockey stick. Real chains come from the course end-of-day options archive
  (`MyOptionsEODDataSet`), with the ticker student-set and the strikes and expirations chosen by rule, as in the
  earlier options examples. Every contract in that archive is American-style, so BSM is never used on it (the
  course red line; Claude's call, after the builder check).
- **Task 2: An FX option.** The Garman–Kohlhagen premium: BSM with a second interest rate, the foreign one, in the
  place of a dividend yield. One new function in `src/BeyondOptions.jl`, checked against a Monte Carlo of a GBM
  exchange rate drifting at the difference of the two rates under the risk-neutral measure.
- **Task 3: An interest-rate option.** Change one thing, the underlying: a short rate on a lattice instead of a
  share price. The course package has a binary interest-rate lattice, `MySymmetricBinaryInterestRateLatticeModel`,
  not used in the 2026 lectures. Price a bond on it, then an option on that bond by the same backward steps as the
  American tree (Claude's call, over Black's cap formula, because it reuses the package and the steps students
  know).

### 6. Event contracts (`what-could-be/`, framing copied from the L9a bet and `L9b/advanced/contingent_claims/`)

- **Task 1: The probability of the event.** A game's winning probability from a published model of the point
  margin. The builder picks the model and cites it, and every quoted number is checked against its source.
- **Task 2: The price we'd pay.** Our probability, discounted, is the price a risk-neutral buyer pays. The
  certainty equivalent with the utility the L9b contingent-claims notebook uses is the price a risk-averse buyer
  pays. Compare both with a market price. There is no traded asset to hedge with, so the risk-neutral price of
  the options lectures does not exist here.
- **Task 3: How much to buy.** Change one thing, the bet size: the Kelly fraction against half of it, over many
  contracts by Monte Carlo, when our probability is right and when it is too high.

## Release

- Week-15.1 = both meetings. Follow `WEEKLY-RELEASE-CHECKLIST.md` in full. Run the include test from outside the
  bundle. Annotated tag, draft release, Jeff publishes.
- Before tagging: every L15b notebook executes from the extracted bundle with nbconvert, the paper test in saved
  mode. No `apidata.toml` in the bundle. Every link in the lecture, the six notebooks, and the deck resolves inside
  the bundle or to an outside reference (link audit: read the page behind each claim).
- Update the L15b README, `LECTURE-ARTIFACT-SCHEDULE.md` (row 15b), and the course README week-15 row if the topic
  text changes.

## Build process (Claude's call)

The build-and-QA pipeline from L9a and L14a. The main session manages and does all git moves. Forked builders
work on disjoint files: one per "what could be" notebook (five), one for the paper test, and one for the lecture
and deck after the notebooks exist. A fresh QA reviewer scores each notebook 0–10 from the shared brief, and
anything below 9 gets a polish round. The manager renders each notebook as a page before reporting a score. Jeff
reviews at the end through previews.

## Left to the builder

- The exact limit-price rule, after reading the practicum's `ticket_entry`.
- Fit details: the jump threshold, the GARCH starting values, and the Heston parameters (matched to SPY's variance,
  not fitted).
- The point-margin model and its source for the event contract.
- The FX rates and the bond on the rate lattice, as Constants-cell values with their sources stated.
- Plot layouts, within the course figure conventions (no three-panel layouts in examples).

## Jeff's answers to the builder check (11-30)

1. **The saved paper run.** Answered: Jeff's current paper account (made on 11-30), no new accounts. Its keys are
   in `L15b/conf/apidata.toml` (copied by Jeff 11-30, ignored by git, never read by Claude).
2. **A live order in Thursday's class.** Answered: yes, from the same account. Wednesday's close-out leaves the
   account clean, so Thursday's live run starts with no positions. The in-class order is closed out by the same
   close-out step later that day, while the market is open, or on Friday. The live run writes to `data/live/` and
   leaves the saved run unchanged.
3. **A "what could be" item for the End.** Answered: review only, no bandit notebook.
4. **The company profile.** Answered: Kalshi.
