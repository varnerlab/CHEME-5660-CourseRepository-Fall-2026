# L15b Implementation Plan

> **December 2, 2026:** Jeff removed the research projects from L15b ("I just don't like any of these"). The
> what-could-be examples, the project decks, and their figures are in
> `lectures/instructor/archive/L15b-research-projects-2026-12-02/`. L15b is now the paper test and the course review.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build L15b, "The End of the Beginning": the paper-test example, five "what could be" examples, the
lecture, the deck, and the notation rows, and stage the week-15.1 release before Thursday 12-03.

**Architecture:** Each notebook gets its own helper file in `src/` and a check script with `Test` assertions on its
helpers, so parallel builders never share a file. The paper test reuses the course trading engine (`MPC`) and the
L15a strategy files through `../L15a`. The five "what could be" notebooks share one `Include.jl` in
`L15b/what-could-be/` and copy their sources where a source exists.

**Tech Stack:** Julia 1.12 course environment (no new packages): `VLQuantitativeFinancePackage` (and its `MPC`
submodule), `Alpaca` SDK, `Flux`, `JuMP` + `MadNLP`, `Distributions`, `Plots`, `DataFrames`, `JLD2`, `CSV`,
`PrettyTables`. Jupyter via nbconvert. Beamer with `templates/vnslides.sty`.

**Spec:** `lectures/instructor/L15b-DESIGN.md` (approved by Jeff 11-30). Read it before any task.

## Global Constraints

- No new packages in `Project.toml` or `Manifest.toml`.
- No link from any L15b notebook or the deck to another release or another repository (no week-2 notebook, no
  eCornell repository). Links to package docs and outside references are allowed.
- Every example: Setup, Constants, exactly three `## Task N:` sections (each opens with one sentence; Task 3 changes
  one thing and compares), Summary with exactly three Key Takeaways, Disclaimer.
- Lecture: exactly 3 LOs, 3 core concepts, 3 for-understanding bullets, 3 Key Takeaways.
- Student text: no lecture-number references, never start a sentence with a symbol, every symbol defined at first
  use, every returned variable named as `name::Type` before its cell, every new library function linked at first
  use, paragraphs at most 3 sentences or about 60 words, no semicolons joining clauses.
- Helper code: documented top-level functions, explicit loops, no closures, no `do` blocks, no ternaries, no
  `x || throw` one-liners, no hardcoded model values (every setting is an argument fed from the Constants cell),
  asserts at the bottom of each notebook cell.
- Growth rates are `g = (1/Δt) ln(S(t+Δt)/S(t))` per year with `Δt = 1/252`. Never "log return".
- No BSM on an American contract. Every contract in `MyOptionsEODDataSet` is American.
- Paper trading: paper endpoint only (`https://paper-api.alpaca.markets/v2`); order tags `l15b-YYYYMMDD-NN`; stop if
  any order tag starts with `prac-` while `practicum_check = true` (the default; Jeff's account, which also runs his
  ungraded practicum, sets it to `false`, decided 12-01); live trading off by default; never print or save a key or secret; never read
  any `apidata.toml` by hand (code loads it through `Alpaca.load_client`).
- No new accounts for anyone. Jeff's current paper account records the saved run. Jeff said yes on 12-01 (before
  dawn) to placing the orders; he then moved them to Wednesday 12-02 at 10:00 AM ET (he lectures Tuesday and
  may use the account live).
- No commit, push, or tag without Jeff's go-ahead. Commits go through a temporary `GIT_INDEX_FILE` (other sessions
  share this worktree). The "Commit" steps below mean: stage the listed paths in the temporary index once Jeff says
  go.
- Notebook execution: `jupyter nbconvert --to notebook --execute --ExecutePreprocessor.kernel_name=julia-1.12
  --ExecutePreprocessor.timeout=420 --output-dir <scratch> --output executed.ipynb <nb>`. Check the result has no
  `output_type == "error"` cell, then copy it over the original.

## Review Focus

1. **The account already holds the paper test's own positions** (a second run on the same day, or Thursday's live
   run after Tuesday's orders). Expected: the ticket orders only the difference between the target book and the
   held shares, and the close-out sells only shares that `l15b-` fills bought. Test: `test_ticket_nets_held_shares`
   and `test_closeout_only_l15b_shares` in Task 2.
2. **A ticker on the target book has no quote, or a zero or crossed quote.** Expected: the order is left off the
   ticket with a plain note, never priced at zero. Test: `test_ticket_skips_missing_quote` in Task 2.
3. **A run outside market hours with `send_orders = true`.** Expected: a plain stop before any order is sent.
   Test: `test_send_refused_when_closed` in Task 2 (uses a fake clock value, no network).
4. **The stored data already ends on the last trading day** (no bars to pull) or Alpaca returns no bar for some
   tickers. Expected: `append_bars` returns the market unchanged, or fills a missing ticker's bar with `NaN` and
   the engine's universe rule drops that ticker for the day. Test: `test_append_bars_no_new_days` and
   `test_append_bars_missing_ticker` in Task 2.
5. **A student switches the hedge on in the paper-test Constants cell.** Expected: a plain assert message that the
   paper test runs with the hedge off (selling SPY short in a paper account is not part of this example). Test:
   the Constants-cell assert in Task 3.

---

### Task 1: Retire the placeholder and lay out the L15b folders

**Files:**
- Move: `lectures/week-15/L15b/CHEME-5660-L15b-Lecture-Final-Trading-Challenge-Fall-2026.ipynb`,
  `…Example-Captured-Operations-Fall-2026.ipynb`, `figs/Fig-Bandit-Problem-Schematic.svg`, `figs/Fig-Schematic-RL.svg`,
  the old `Include.jl` and `README.md` → `lectures/archive/week-15-L15b-placeholder-2026-11-30/`
- Create: `lectures/week-15/L15b/Include.jl`, `lectures/week-15/L15b/what-could-be/Include.jl`,
  `lectures/week-15/L15b/what-could-be/Packages.jl`,
  `lectures/week-15/L15b/conf/apidata-template.toml`, `lectures/week-15/L15b/data/live/.gitignore`,
  `lectures/week-15/L15b/data/saved-run/` (empty, with `.gitkeep`)
- Create: `build/notebook-previews/L15b-build-2026-11-30/qa-brief.md` (copy `L9a-redesign-2026-10-09/qa-brief.md`,
  add this plan's Global Constraints and "render it and judge it as a page: structure, repetition, figure quality")
- Modify: `scripts/release-week.sh` (add `--exclude 'data/live/'` next to the `apidata.toml` exclude, line 123)
- Keep: `lectures/week-15/L15b/conf/.gitignore` (already created 11-30) and `conf/apidata.toml` (Jeff's keys; never
  open it)

**Interfaces:**
- Produces: `L15b/Include.jl` defines `_ROOT`, `_PATH_TO_SRC`, `_PATH_TO_DATA` (`L15b/data`), `_PATH_TO_FIGS`,
  `_PATH_TO_CONF`, `_PATH_TO_L15A` (`../L15a`), `_PATH_TO_L15A_DATA`; loads the L15a `Include.jl` packages, `import
  VLQuantitativeFinancePackage.MPCPortfolio as MPC`, `using Alpaca`, includes the L15a strategy files and
  `menu.jl` from `_PATH_TO_L15A/strategies`, and includes `src/Helper.jl` when that file exists (it is written in
  Task 2).
- Produces: `what-could-be/Packages.jl` defines the same path constants for its own folder and loads the L15a
  package list plus `Flux`, `JuMP`, `MadNLP`, `LinearAlgebra`. `what-could-be/Include.jl` includes `Packages.jl`,
  then every file in `what-could-be/src/` in sorted order. Each check script includes `Packages.jl` and only its
  own `src` file, so parallel builders never load each other's half-written files.

- [ ] **Step 1:** Move the placeholder files with plain `mv` (no git index change) into the archive folder. Check:
  `ls lectures/week-15/L15b` shows only `conf/`.
- [ ] **Step 2:** Write both `Include.jl` files, copying the activation block of `L15a/Include.jl` lines 1–15.
- [ ] **Step 3:** Write `conf/apidata-template.toml` with the same keys as
  `lectures/week-14/L14a/alpaca-mcp/conf/apidata-template.toml` and placeholder values.
- [ ] **Step 4:** Add the `data/live/` exclude to `scripts/release-week.sh`, and the `data/live/.gitignore` (`*`,
  `!.gitignore`).
- [ ] **Step 5: Verify** `julia --project=. -e 'include("lectures/week-15/L15b/Include.jl"); println(isdefined(Main, :find_rule))'`
  prints `true`, and the same for `what-could-be/Include.jl` with `println("OK")`. Check `git check-ignore
  lectures/week-15/L15b/conf/apidata.toml` prints the path.
- [ ] **Step 6:** Write the QA brief (Tasks 3 and 5–10 score against it).
- [ ] **Step 7: Commit** the moves, the two Include files, the template, the two `.gitignore` files, the
  release-script line, and the QA brief.

### Task 2: Paper-test helpers (critical path: done Monday night)

**Files:**
- Create: `lectures/week-15/L15b/src/Helper.jl`
- Test: `lectures/week-15/L15b/scripts/check_paper.jl` (`using Test`; no network calls; fake tables only)

**Interfaces:**
- Consumes: `MPC.MyMarketData` (fields `dates, tickers, open, close, volume, spy_open, spy_close, sector, g_f`);
  `MyStudyResult.targets::Dict{Date,Dict{String,Float64}}` (target weight per ticker); `Alpaca.Order` fields
  `client_order_id, symbol, side, qty, filled_qty, filled_avg_price, limit_price, status`.
- Produces (all in `src/Helper.jl`):
  - `credentials_path(conf_dir::String)::String` — `conf_dir/apidata.toml` when it exists, else
    `~/.alpaca/apidata.toml`; error with a plain message when neither exists.
  - `check_paper_endpoint(path::String)::Nothing` — reads only the `endpoint` field through `TOML.parsefile` and
    errors unless it is `https://paper-api.alpaca.markets/v2`. Never returns or prints the key or secret.
  - `check_no_practicum_orders(order_tags::Vector{String})::Nothing` — errors when any tag starts with `prac-`.
  - `check_market_open(is_open::Bool, send_orders::Bool)::Nothing` — errors when `send_orders` and not `is_open`.
  - `append_bars(md::MPC.MyMarketData, bars::DataFrame)::MPC.MyMarketData` — `bars` has columns `date::Date,
    ticker::String, open, close, volume` (stocks and `SPY`); appends each new date after `md.dates[end]` in order,
    `NaN` for a missing ticker, carries `g_f[end]` forward. Returns `md` unchanged when no new date.
  - `make_ticket(targets::Dict{String,Float64}, held::Dict{String,Float64}, quotes::DataFrame, equity::Float64,
    day::Date)::NamedTuple{(:orders, :notes)}` — `quotes` has `ticker, bid, ask`; target shares `floor(w·equity /
    mid)`; order quantity = target shares − held shares (skip zero); limit price = mid rounded to USD 0.01 (the
    practicum's `limit_price` rule); `orders::DataFrame` columns `tag, ticker, side, qty, limit_price`; tags
    `l15b-YYYYMMDD-NN` numbered from `01`; `notes::Vector{String}` names each skipped ticker (no quote, bid ≤ 0,
    ask ≤ 0, or bid > ask).
  - `fills_table(orders::DataFrame, broker::DataFrame)::DataFrame` — `broker` has `client_order_id, filled_qty,
    filled_avg_price, status`; matches by tag; columns `tag, ticker, side, qty, filled_qty, filled_avg_price,
    status, matched::Bool`.
  - `closeout_orders(fills::DataFrame, held::Dict{String,Float64})::DataFrame` — sells, at market, the shares that
    `l15b-` buy fills added, never more than held.
  - `compare_fills(fills::DataFrame, engine_open::Dict{String,Float64})::NamedTuple{(:table, :fill_share,
    :usd_difference)}` — per ticker: paper fill price vs the engine's next-open price; share of ordered shares
    filled; wealth difference in USD.

- [ ] **Step 1: Write the failing tests** in `check_paper.jl`:
  - `test_credentials_prefers_conf`: temp dir with a fake `apidata.toml` → returns that path.
  - `test_endpoint_refuses_live`: fake file with `https://api.alpaca.markets` → `@test_throws ArgumentError`.
  - `test_practicum_guard`: `["l15b-20261201-01", "prac-20261205-01"]` → throws; `["l15b-20261201-01"]` → nothing.
  - `test_send_refused_when_closed`: `check_market_open(false, true)` throws; `(false, false)` and `(true, true)` do not.
  - `test_append_bars_no_new_days` and `test_append_bars_missing_ticker`: a 3-ticker fake `MyMarketData`; one new
    date with one ticker missing → `length(dates)` +1, missing entry `isnan`, `g_f[end] == g_f[end-1]`.
  - `test_ticket_nets_held_shares`: target `Dict("AAA"=>0.5, "BBB"=>0.5)`, equity `10_000`, mids `100` and `50`,
    held `Dict("AAA"=>20.0)` → AAA buy 30, BBB buy 100, limit prices `100.0` and `50.0`, tags `…-01`, `…-02`.
  - `test_ticket_skips_missing_quote`: BBB quote missing or `bid > ask` → one order, one note naming BBB.
  - `test_fills_match_by_tag`, `test_closeout_only_l15b_shares` (held 50 AAA, `l15b-` fill bought 30 → sell 30),
    `test_compare_fills` (fill 101 vs open 100 on 30 shares → USD 30 difference).
- [ ] **Step 2: Run** `julia --project=. lectures/week-15/L15b/scripts/check_paper.jl`. Expected: FAIL, functions
  not defined.
- [ ] **Step 3: Implement** the functions above in `src/Helper.jl`, each with a course docstring (Arguments, Returns,
  Errors, an Example).
- [ ] **Step 4: Run** the check script. Expected: every test passes.
- [ ] **Step 5: Verify the engine gives a one-day target book.** In a scratch script: load the market through
  2026-11-30 with `MPC.load_l15a_market(_PATH_TO_L15A_DATA; start = Date(2016,1,4), stop = Date(2026,11,30))`,
  build settings with `MPC.with_settings(base; start = Date(2026,11,30), stop = Date(2026,11,30), hedge = false,
  estimates = "fixed", train_start = Date(2016,1,4), train_stop = Date(2024,12,31))`, run fund A (`"gamma by
  sector"`, `"Cobb-Douglas"`) with `MPC.score_study`, and check `haskey(result.targets, Date(2026,11,30))` and
  `0 < sum(values(result.targets[Date(2026,11,30)])) <= 1`. Add it to `check_paper.jl` as
  `test_one_day_target_book`. (Requires the L15a Monday data copy; if `prices.jld2` still ends 11-24, use that date.)
- [ ] **Step 6: Commit** `src/Helper.jl` and `scripts/check_paper.jl`.

### Task 3: The paper-test notebook, saved-mode skeleton (Monday night)

**Files:**
- Create: `lectures/week-15/L15b/CHEME-5660-L15b-Example-Paper-Test-Fall-2026.ipynb`

**Interfaces:**
- Consumes: Task 2's functions; `picking_menu`, `weighting_menu`, `find_rule` (L15a `menu.jl`); `MPC.load_study`,
  `MPC.default_study_path`, `MPC.with_settings`, `MPC.calibrate`, `MPC.build_context`, `MPC.build(MPC.MyStudyRun,
  …)`, `MPC.score_study`; Alpaca `load_client`, `get_account`, `get_clock`, `list_positions`, `list_orders`,
  `get_bars`, `get_latest_quote`, `submit_order`, `cancel_order`.
- Produces: saved-run files read in saved mode, in `data/saved-run/`: `ticket.csv` (Task 2 `orders` columns),
  `quotes.csv`, `account.toml` (`date`, `equity`), `broker-orders.csv` (`client_order_id, filled_qty,
  filled_avg_price, status`), `closeout.csv`, `engine-open.csv` (`ticker, open`). No key, secret, or account id.

- [ ] **Step 1:** Constants cell: the L15a strategy block (`my_picking`, `my_weighting`, `my_hedge`, the estimates
  setting), plus `live_trading = false`, `send_orders = false`, `close_out = false`, `tag_prefix = "l15b-"`.
  Bottom-of-cell asserts: `my_hedge == false` ("the paper test runs with the hedge off"), `tag_prefix == "l15b-"`.
- [ ] **Step 2:** Task 1 cells (write the day's ticket): live branch pulls bars after the stored last day with
  `get_bars` (feed `"sip"`), `append_bars`, runs the engine for one day, reads quotes and the account, `make_ticket`,
  writes the files to `data/live/`; saved branch reads `data/saved-run/`. Table of the ticket.
- [ ] **Step 3:** Task 2 cells (send and read fills): safety checks in order (`credentials_path`,
  `check_paper_endpoint`, `check_no_practicum_orders` on `list_orders(client; status = "all", limit = 500)`,
  `check_market_open`), then `submit_order` per row (type `"limit"`, `"day"`, `client_order_id = tag`) only when
  `send_orders`; the later run: `fills_table`, `cancel_order` for open `l15b-` orders, `closeout_orders` sent only
  when `close_out`. Saved branch reads the saved files.
- [ ] **Step 4:** Task 3 cells (change the fill rule): `compare_fills` against the engine's next-open prices; one
  plot of paper fill price vs engine open price per ticker; generic "What do we see?" box.
- [ ] **Step 5:** Prose per the Global Constraints: the opening, LOs, Setup, the description of each returned
  variable, one sentence opening each Task, the safety box in Task 2, Summary, Disclaimer.
- [ ] **Step 6: Verify** with a stand-in saved run: write small made-up files with the real names into
  `data/saved-run/` (header comment `# STAND-IN, replaced by Task 4`), with no fallback logic in the notebook.
  Execute with nbconvert: no error cell. Task 4 overwrites every stand-in file.
- [ ] **Step 7: Commit** the notebook.

### Task 4: Record the saved paper run (Wednesday 12-02: orders at 10:05 AM ET, close-out before 3:30 PM ET)

**Files:**
- Create: `lectures/week-15/L15b/data/saved-run/*` (the Task 3 file list)

- [x] **Step 1: Ask Jeff** for the go-ahead to place the orders from his current paper account. Yes, 12-01, moved
  to Wednesday 12-02 at 10:00 AM ET.
- 12-01 midday: the QA round moved the live loops of cells 12, 17, and 19 into tested helpers (check_paper.jl
  517/517). The scratchpad runners `paper/run1.jl` and `paper/run2.jl` were rebuilt from the new cells with
  `make_runner.py`, and a read-only live run of both (send_orders = false) passed on Jeff's account.
- [ ] **Step 2 (Wed, 10:05 AM ET):** In a scratch copy of the notebook, set `live_trading = true`, `send_orders = true`,
  `practicum_check = false`.
  Run Tasks 1–2. Check every order's `client_order_id` starts with `l15b-`. Copy `data/live/` ticket, quotes,
  account, and engine-open files into `data/saved-run/`.
- [ ] **Step 3 (Wed, same day, before 3:30 PM ET):** Run the later-run cells with `close_out = true`. The account
  also holds Jeff's practicum positions, so check that no `l15b-` shares remain (paper-test buys less paper-test sells) and `list_orders(status = "open")` holds no `l15b-` order. Copy the broker-orders and
  close-out files into `data/saved-run/`.
- [ ] **Step 4: Verify** `grep -ri -E "key|secret|account_id" lectures/week-15/L15b/data/saved-run` finds nothing,
  then execute the real notebook in saved mode with nbconvert: no error cell.
- [ ] **Step 5: Commit** `data/saved-run/` and the executed notebook.

### Task 5: Credit-risk example (parallel builder A)

**Files:**
- Create: `what-could-be/src/CreditRisk.jl`, `what-could-be/scripts/check_credit_risk.jl`,
  `what-could-be/CHEME-5660-L15b-Example-Credit-Risk-Fall-2026.ipynb`
- Source: `lectures/week-2/L2a/advanced/default-risk/CHEME-5660-L2a-Advanced-Bernoulli-DefaultRisk-Fall-2026.ipynb`

**Interfaces:**
- Produces: `defaultable_zero_price(V_P, T, r, S_T, R)::Float64` (= `e^{-rT} V_P (S_T + R(1−S_T))`);
  `defaultable_coupon_price(V_P, c, n, N, r, q_period, R)::Float64` and `simulate_coupon_security(...)` moved from
  the L2a notebook's cells into the file; `merton_model(A₀, σ_A, D, T, r, μ)::NamedTuple{(:equity, :debt, :q_P,
  :q_Q, :recovery, :yield)}` (equity from the course BSM `premium` with `Sₒ = A₀`, `K = D`, `IV = σ_A`, `DTE = T`);
  `merton_default_mc(A₀, σ_A, D, T, μ; n_paths, seed)::NamedTuple{(:q, :se)}` using the course GBM.

- [ ] **Step 1: Write the failing tests:** `R = 1` and `S_T = 1` each give the default-free price `e^{-rT}V_P`;
  `equity + debt ≈ A₀` (rtol 1e-10); `debt ≈ defaultable_zero_price(D, T, r, 1 − q_Q, recovery)` (rtol 1e-8);
  `q_Q > q_P` when `μ > r`; `|merton_default_mc(...).q − q_P| < 3·se` at `n_paths = 100_000`, seed 5660; the
  coupon price matches the L2a notebook's printed value for its inputs.
- [ ] **Step 2: Run** `julia --project=. lectures/week-15/L15b/what-could-be/scripts/check_credit_risk.jl` (the script
  includes `Packages.jl` and `src/CreditRisk.jl` only). Expected: FAIL.
- [ ] **Step 3: Implement** the functions.
- [ ] **Step 4: Run** the check. Expected: PASS.
- [ ] **Step 5:** Build the notebook: Task 1 (bond that may default, condensed from L2a), Task 2 (Merton: both
  probabilities, the Task 1 tie-back), Task 3 (change the debt share of assets: good vs bad credit, default
  probability and lending rate side by side).
- [ ] **Step 6: Verify:** nbconvert with no error cell, then a fresh QA reviewer scores it 0–10 from the shared
  brief (Task 1, Step 6); polish below 9; render as a page before reporting the score.
- [ ] **Step 7: Commit.**

### Task 6: Money-laundering example (parallel builder B)

**Files:**
- Create: `what-could-be/src/Laundering.jl`, `what-could-be/scripts/check_laundering.jl`,
  `what-could-be/CHEME-5660-L15b-Example-Money-Laundering-Fall-2026.ipynb`,
  `what-could-be/figs/Fig-L15b-Laundering-Patterns.{tex,pdf,svg}` (from eCornell `session-4/figs/Fig-AMLPatterns.tex`)
- Source: `~/Desktop/julia_work/eCornell-AI-finance-lectures/lectures/session-4/eCornell-AI-Finance-S4-Example-Optional-FraudDetectionGNN-May-2026.ipynb`
  and `code/src/Compute.jl` lines 4636–4860 (`simulate_fraud_graph`), `Types.jl` 1149–1180, `Factory.jl` 536–580.

**Interfaces:**
- Produces: `simulate_transaction_graph(; n_accounts, ring_fraction, ring_sizes, p_edge, feature_noise,
  seed)::NamedTuple{(:A, :X, :y, :rings)}` (`A::Matrix{Float32}` symmetric adjacency with self-loops off,
  `X::Matrix{Float32}` 6×N features, `y::Vector{Int}` 1 = ring member); `MyGraphLayer` (fields `W₁, W₂, b, σ`,
  `Flux.@layer`), called as `layer(H, A) = σ.(W₁*H .+ W₂*(H*A) .+ b)`; `build_graph_network(n_in, hidden, n_out;
  seed)`, `build_flat_network(n_in, hidden, n_out; seed)` (same sizes, no `A`); `train_network!(model, X, A, y,
  mask; epochs, learning_rate, class_weights)::Vector{Float64}` (loss per epoch; passes the loss function and its
  arguments to `Flux.withgradient`, no closure); `classification_scores(predicted, y, mask)::NamedTuple{(:tp, :fp,
  :fn, :tn, :precision, :recall, :f1)}`.

- [ ] **Step 1: Write the failing tests:** `A == A'`; ring members count `== round(Int, ring_fraction·n_accounts)`
  within the ring-size rounding the eCornell generator uses; `size(layer(H, A)) == (hidden, N)`;
  `classification_scores([1,1,0,0], [1,0,1,0], trues(4))` gives `tp=1, fp=1, fn=1, tn=1, f1=0.5`; after training
  on the eCornell default constants, the graph network's test F1 exceeds the flat network's.
- [ ] **Step 2–4:** run (FAIL), implement by porting the eCornell generator and replacing `GNNChain`/`GNNGraph` with
  `MyGraphLayer` and the adjacency matrix, run (PASS).
- [ ] **Step 5:** Port the notebook's three tasks (inspect the graph, train and test the graph network, remove the
  graph), prose rewritten to the course style; Task 1 ties the edges to cash flows between accounts.
- [ ] **Step 6–7:** Verify (nbconvert, QA ≥ 9, render), commit.

### Task 7: Beyond-GBM example (parallel builder C)

**Files:**
- Create: `what-could-be/src/BeyondGBM.jl`, `what-could-be/scripts/check_beyond_gbm.jl`,
  `what-could-be/CHEME-5660-L15b-Example-Beyond-GBM-Fall-2026.ipynb`
- Source: `~/Desktop/julia_work/CHEME-130-eCornell-Repository/courses/CHEME-132/module-2/CHEME-132-Module-2-Advanced-Heston-Model.ipynb`;
  the histogram and ACF cells of `lectures/week-3/L3a/CHEME-5660-L3a-StylizedFacts-Example-Fall-2026.ipynb`.

**Interfaces:**
- Consumes: SPY closes from `MPC.load_l15a_market(<L15a data>; start = Date(2016,1,4), stop = Date(2024,12,31))`
  (`spy_close`); `MyHestonModel` and `solve` from the course package.
- Produces: `growth_rates(S::Vector{Float64}; Δt)::Vector{Float64}`; `fit_jump_gbm(g; Δt, threshold)::NamedTuple{(:μ,
  :σ, :λ, :μ_J, :σ_J)}`; `simulate_jump_gbm(params; n_days, Δt, seed)::Vector{Float64}`; `fit_garch(g; Δt)::NamedTuple{(:ω,
  :a, :b)}` (maximum likelihood with JuMP + MadNLP, `a ≥ 0`, `b ≥ 0`, `a + b < 1`); `simulate_garch(params; n_days,
  Δt, seed)::Vector{Float64}`; `heston_growth_rates(model, S₀, v₀; n_days, Δt, seed)::Vector{Float64}`;
  `abs_acf(g; lags)::Vector{Float64}`.

- [ ] **Step 1: Write the failing tests:** `growth_rates([100.0, 110.0]; Δt = 1/252) ≈ [252·log(1.1)]`; a
  `simulate_jump_gbm` series with `λ = 0` has excess kurtosis within ±0.3 of zero (n = 200_000); `fit_garch` on a
  50_000-day `simulate_garch` series recovers `a` and `b` within 0.05; a GARCH series' `abs_acf` at lag 1 exceeds
  the 95% band `1.96/√n`; the Heston parameters satisfy `2κθ > ξ²`.
- [ ] **Step 2–4:** run (FAIL), implement, run (PASS).
- [ ] **Step 5:** Notebook: Task 1 jump GBM (tails vs SPY), Task 2 GARCH (ACF of |g| vs SPY), Task 3 Heston (change
  one thing: volatility gets its own random path; both checks). Heston parameters matched to SPY's variance, stated
  in Constants.
- [ ] **Step 6–7:** Verify, commit.

### Task 8: Beyond-the-basic-options example (parallel builder D)

**Files:**
- Create: `what-could-be/src/BeyondOptions.jl`, `what-could-be/scripts/check_beyond_options.jl`,
  `what-could-be/CHEME-5660-L15b-Example-Beyond-Basic-Options-Fall-2026.ipynb`
- Source: `lectures/week-11/L11a/CHEME-5660-L11a-Example-Delta-VerticalSpread-Fall-2026.ipynb` (contract building,
  `MyOptionsEODDataSet` loading, strike and expiration rules, the CRR premium calls).

**Interfaces:**
- Produces: `calendar_profit(S_grid, near::MyAmericanCallContractModel, far::MyAmericanCallContractModel; r, σ,
  levels)::Vector{Float64}` (far call valued on the course CRR tree for its remaining time at each `S` on the
  grid, minus the near call's payoff, minus the net premium); `garman_kohlhagen(S₀, K, T, σ, r_d, r_f;
  kind)::Float64` (`kind` = `:call` or `:put`); `fx_option_mc(S₀, K, T, σ, r_d, r_f; kind, n_paths,
  seed)::NamedTuple{(:price, :se)}`; `rate_lattice_bond_option(lattice::MySymmetricBinaryInterestRateLatticeModel;
  K, expiry_level, Vₚ, Δt, kind)::Float64` (bond prices by the package `solve`, option by backward steps to the
  root, discounting with `1/(1 + rΔt)` like the package).

- [ ] **Step 1: Write the failing tests:** `garman_kohlhagen` with `r_f = 0` equals the course BSM `premium` for
  the same inputs, called with `sigdigits = 12` (rtol 1e-10); call − put `≈ S₀e^{−r_f T} − Ke^{−r_d T}`;
  `|fx_option_mc − garman_kohlhagen| < 3·se`; the calendar profit at the strike exceeds the profit at `0.8K` and
  `1.2K`; a bond call with `K = 0` equals the bond price at the expiry level discounted to the root.
- [ ] **Step 2–4:** run (FAIL), implement, run (PASS).
- [ ] **Step 5:** Notebook: Task 1 ratio (1×2 calls via `sense`/`copy`) and calendar spreads on the EOD archive
  (ticker student-set, strikes and expirations by rule), Task 2 the FX option, Task 3 change the underlying to a
  short rate on the lattice. Constants state the FX rates and lattice settings with their sources.
- [ ] **Step 6–7:** Verify, commit.

### Task 9: Event-contracts example (parallel builder E)

**Files:**
- Create: `what-could-be/src/EventContracts.jl`, `what-could-be/scripts/check_event_contracts.jl`,
  `what-could-be/CHEME-5660-L15b-Example-Event-Contracts-Fall-2026.ipynb`
- Source: the L9a "A Bet on the Future" Concept Review and `lectures/week-9/L9b/advanced/contingent_claims/`
  (the certainty-equivalent section and its utility).

**Interfaces:**
- Produces: `event_probability(...)::Float64` (the published point-margin model the builder picks and cites);
  `risk_neutral_price(p, r, T)::Float64` (`e^{-rT}p`); `certainty_equivalent_price(p, W, ...; T, r)::Float64`
  (same utility as the L9b notebook); `kelly_fraction(p, price)::Float64` (`(p − price)/(1 − price)`, `0` when
  `p ≤ price`); `simulate_kelly_wealth(p_true, p_believed, price, fraction; n_contracts, W₀, n_paths,
  seed)::Matrix{Float64}`.

- [ ] **Step 1: Write the failing tests:** `kelly_fraction(0.5, 0.5) == 0`; `kelly_fraction(1.0, 0.4) == 1`;
  `risk_neutral_price(0.6, 0, 1) == 0.6`; the certainty-equivalent price is below `risk_neutral_price` for a
  risk-averse utility; median log wealth after 1,000 contracts is higher at the Kelly fraction than at twice it
  when `p_true == p_believed`.
- [ ] **Step 2–4:** run (FAIL), implement, run (PASS).
- [ ] **Step 5:** Notebook: Task 1 the event's probability, Task 2 the price we'd pay (risk-neutral and certainty
  equivalent against a market price, no hedge so no risk-neutral price from the options lectures), Task 3 change
  the bet size (Kelly vs half Kelly, right and too-high probability).
- [ ] **Step 6–7:** Verify, commit.

### Task 10: The lecture notebook and its figures (after Tasks 3 and 5–9 exist)

**Files:**
- Create: `lectures/week-15/L15b/CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb`,
  `figs/Fig-L15b-Paper-Day.{tex,pdf,svg,png}`, `figs/Fig-L15b-Merton.{tex,pdf,svg,png}`, the laundering-patterns
  figure (from Task 6), `figs/Makefile`, `figs/README.md`

- [ ] **Step 1:** Preview each schematic as a PNG for Jeff before it goes in (picture first; copy the course TikZ
  style).
- [ ] **Step 2:** Write the lecture in the design's order: title block and lead-in, 3 LOs, notation link, What you
  need to know (3 + 3), Examples (six links), Kalshi profile (every fact checked against its page, no legal or
  regulatory stories), Paper Testing a Strategy (lead, pseudocode, what paper shows, safety box), The End of the
  Beginning (Beginning, Middle, End, But is it really the end? with the Churchill quote, next steps with every
  link checked, "we really need another semester"; the credit-risk subsection carries the one good-versus-bad-debt
  paragraph from the design), Summary (3 Key Takeaways), Disclaimer. Reuse Jeff's 2025/2026
  text for the review parts.
- [ ] **Step 3: Verify:** every link resolves inside the bundle or to an outside page (read the page behind each
  claim); `grep -n '\[▶'` shows six example links in the Examples section; no sentence starts with a symbol; QA ≥ 9;
  render as a page.
- [ ] **Step 4: Commit.**

### Task 11: Deck, notation, READMEs (Wednesday)

**Files:**
- Create: `slides/CHEME-5660-L15b-Slides-Fall-2026.{tex,pdf}`, `slides/Makefile`,
  `lectures/week-15/L15b/README.md`
- Modify: `code/docs/faq-src/content.json` (L15b rows), `code/docs/src/faq/notation.html` (rebuilt with the pinned
  Pandoc in `build/notebook-previews/`), `lectures/LECTURE-ARTIFACT-SCHEDULE.md` (row 15b),
  `lectures/week-15/README.md` if it lists meetings, the course `README.md` week-15 row if the topic text changes

- [ ] **Step 1:** Deck mirrors the lecture order, compact frames, PDF figures, no deck-only content. Build: zero
  overfull boxes, zero missing glyphs.
- [ ] **Step 2:** Notation rows for every new symbol in the lecture and the six notebooks; rebuild
  `notation.html`; check the `__Notation:__` link anchor resolves.
- [ ] **Step 3:** README lists the lecture, the six notebooks, the deck, and the credentials setup in two lines
  (copy keys into `conf/apidata.toml`, or keep the practicum's `~/.alpaca/apidata.toml`).
- [ ] **Step 4: Commit.**

### Task 12: Week-15.1 release (Wednesday night, after Jeff's review)

- [ ] **Step 1:** Follow `WEEKLY-RELEASE-CHECKLIST.md` in full for week-15.1 (both meetings).
- [ ] **Step 2: Verify** on the extracted bundle: every L15b notebook executes (paper test in saved mode); the
  include test runs from outside the bundle; `find <bundle> -name apidata.toml` and `find <bundle> -path
  '*data/live/*' -not -name .gitignore` find nothing; no link points outside the release.
- [ ] **Step 3:** With Jeff's go-ahead: annotated tag, push, draft release. Jeff publishes.

### Task 13: The live order in Thursday's class (Thursday 12-03)

- [ ] **Step 1:** Before class, check the account holds no `l15b-` position and no open `l15b-` order (Wednesday's
  close-out). If it does, run the close-out cells first.
- [ ] **Step 2 (in class, market open):** Jeff runs the released notebook with `live_trading = true` and
  `send_orders = true`. The run writes to `data/live/` only. Check `data/saved-run/` is unchanged (`git status`).
- [ ] **Step 3 (later that day while the market is open, or Friday):** run the close-out cells with
  `close_out = true`, and check the account holds no `l15b-` position or open order, so it is clean for the
  practicum.
