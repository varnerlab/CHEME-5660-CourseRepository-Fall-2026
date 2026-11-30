# L15a: Testing a Trading Strategy

The lecture describes backtests and stress tests in general. Its examples backtest two strategies, the utility basket and
betting against beta (BAB), on the real market, and stress-test them on synthetic markets with the practicum's five gates.

- [`CHEME-5660-L15a-Lecture-Testing-Trading-Strategies-Fall-2026.ipynb`](CHEME-5660-L15a-Lecture-Testing-Trading-Strategies-Fall-2026.ipynb)
  is the lecture.
- [`slides/`](slides/) holds the lecture deck.
- [`CHEME-5660-L15a-Example-Strategy-Backtest-Fall-2026.ipynb`](CHEME-5660-L15a-Example-Strategy-Backtest-Fall-2026.ipynb)
  backtests two strategies that share a picking rule on the real market. The later tasks compare both strategies with
  the saved backtests of every strategy on the menu, and run the utility basket again with updated estimates.
- [`CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.ipynb`](CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.ipynb)
  stress-tests the same two strategies on 200 synthetic markets and tests them with the five gates. The last task
  turns on the market hedge for the utility basket.
- [`CHEME-5660-L15a-Example-Updating-SIM-Gamma-Fall-2026.ipynb`](CHEME-5660-L15a-Example-Updating-SIM-Gamma-Fall-2026.ipynb)
  updates the single index model of every ticker with each trading day of 2025 and 2026, picks a basket with a
  picking rule from the menu, and weights it with a weighting rule. It uses `src/Helper.jl` (`pick_days`,
  `pick_basket`, `basket_weights`, `basket_wealth`).
- [`strategies/`](strategies/) holds the strategy menu.
  [`CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb`](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb)
  lists each rule with its code file and its slide deck. The rule files are in `picking/` and `weighting/`, and
  `menu.jl` lists the rules by name. The short decks in `slides/` describe each rule and its code.
- [`src/Helper.jl`](src/Helper.jl) holds the helpers of the examples: the pick days, the preference basket, the
  60/40 benchmark, the five gates, and the lookup of saved stress-test runs.
- [`engine/CHEME-5660-L15a-Trading-Engine-Fall-2026.ipynb`](engine/CHEME-5660-L15a-Trading-Engine-Fall-2026.ipynb) describes how the trading engine makes each
  decision: the estimates, the preference weight, the six triggers, the utility and BAB weighting rules, and the market hedge.
- [`advanced/`](advanced/) holds the derivation of the updated estimates.
- [`data/`](data/) holds the saved results of the menu, the backtests and the stress test, and the practicum's
  data. [`data/SOURCE.md`](data/SOURCE.md) gives the source and the checksum of each copied file.
- [`scripts/`](scripts/) is for the instructor. `run_strategies.jl` runs every strategy on the real market and on
  the synthetic markets and writes the saved results, and the two check scripts compare the rule files with the
  engine's built-in rules.
- [`figs/`](figs/) holds the figures of the lecture, with their sources.
