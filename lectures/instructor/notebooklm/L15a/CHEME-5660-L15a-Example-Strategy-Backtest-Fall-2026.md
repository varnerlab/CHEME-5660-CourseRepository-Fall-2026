# Example: Backtesting Weighting and Picking Rules on the Real Market
In this example, we backtest two strategies from [the strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb) on the real market, from January 2, 2025, to November 24, 2026.

The two strategies share a picking rule and differ only in the weighting rule. You can choose any picking rule and any two weighting rules on the menu when you set the constants. We start with the utility basket as our strategy and betting against beta (BAB) as the second strategy.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Backtest two strategies on the real market:__ Run two strategies with the same picking rule, starting with USD 100,000. Compare the preference weights with the market sensitivities, and compare the wealth of both strategies with the same investment in `SPY`.
> * __Compare both strategies with the saved backtests:__ Compare the Sharpe ratio and the largest drawdown of both strategies with those of `SPY` and of the saved backtests of every strategy on the menu.
> * __Update the estimates:__ Run our strategy with estimates that update on each trading day, and compare the two backtests.

Let's get started!

___

## Setup, Data, and Prerequisites
First, we set up the computational environment by including the `Include.jl` file and loading any needed resources.

> __Include:__ The [`include(...)` command](https://docs.julialang.org/en/v1/base/base/#include) evaluates the contents of the input source file, `Include.jl`, in the notebook's global scope. The `Include.jl` file sets paths, loads required external packages, and loads the functions in the local `src` directory. It also loads the strategy files in the `strategies` folder and [the strategy menu](strategies/menu.jl).

Let's set up our code environment:

For additional information on functions and types used in this material, see the [Julia programming language documentation](https://docs.julialang.org/en/v1/) and the [CHEME 5660 Quantitative Finance Package documentation](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/). The `MPC` module of the course package holds the code of the trading engine.

### Data
We load the daily prices of the stocks and exchange-traded funds (ETFs) that the trading engine can trade, from January 4, 2016, to November 24, 2026, with [the `MPC.load_l15a_market(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-trading/#VLQuantitativeFinancePackage.MPCPortfolio.load_l15a_market-Tuple{AbstractString}). Each stock has its sector in the [Global Industry Classification Standard (GICS)](https://www.msci.com/our-solutions/indexes/gics), and each ETF has the sector `ETF`. The trading engine uses `SPY` as the market and as the market hedge.

We store the data in the [`md::MPC.MyMarketData` variable](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-data/#VLQuantitativeFinancePackage.MPCPortfolio.MyMarketData). The `md.open` and `md.close` fields hold the opening and closing prices (days × tickers, USD/share), the `md.volume` field holds the volumes (shares/day), and `md.g_f` the 3-month Treasury bill rate of each day (1/yr). For a ticker that began trading after January 4, 2016, the price and volume fields hold `NaN` before its first trading day:

Output:
```
505 tickers (14 ETFs), 2740 trading days
```

### Constants
Next, let's set the constants. See the comments next to the constants for definitions, units, and permissible values. The names on the menu are listed in [the strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb):

___

## Task 1: Backtest Two Strategies on the Real Market
In this task, we backtest two strategies that share a picking rule and differ only in the weighting rule, and compare them with a `SPY` benchmark. First, we set up the backtest by calling several setup functions:
* [The `MPC.load_study(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-data/#VLQuantitativeFinancePackage.MPCPortfolio.load_study-Tuple{AbstractString}) reads the default settings of the trading engine. [The `MPC.with_settings(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-data/#VLQuantitativeFinancePackage.MPCPortfolio.with_settings-Tuple{VLQuantitativeFinancePackage.MPCPortfolio.MyStudySettings}) sets our dates, our hedge choice, and the fixed estimates.
* [The `MPC.calibrate(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-data/#VLQuantitativeFinancePackage.MPCPortfolio.calibrate-Tuple{VLQuantitativeFinancePackage.MPCPortfolio.MyMarketData}) fits the single index model of every stock on its 2016 to 2024 prices. We also load the generator's forecast models of the band-exit trigger with [the `JLD2.load(...)` function](https://juliaio.github.io/JLD2.jl/stable/basic_usage/#FileIO-interface).
* [The `MPC.build_context(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-data/#VLQuantitativeFinancePackage.MPCPortfolio.build_context-Tuple{VLQuantitativeFinancePackage.MPCPortfolio.MyMarketData,%20VLQuantitativeFinancePackage.MPCPortfolio.MyCalibration,%20VLQuantitativeFinancePackage.MPCPortfolio.MyStudySettings}) computes the inputs that every backtest with these settings shares: the estimates, the preference weights, and the tickers the market hedge can buy on each day.

We store the settings, the fit, the forecast models, and the shared inputs in the `settings::MPC.MyStudySettings`, `calib::MPC.MyCalibration`, `fm::MPC.MyForecastModels`, and `ctx_fixed::MPC.MyStudyContext` variables. The `W_spy::Vector{Float64}` variable holds the wealth of the same investment in `SPY` (USD), and the `spy_scores::NamedTuple` variable holds its scores from [the `MPC.growth_scorecard(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-trading/#VLQuantitativeFinancePackage.MPCPortfolio.growth_scorecard-Tuple{Vector{Float64},%20Vector{Float64},%20Vector{Float64}}):

__Let's backtest the two strategies__. [The `find_rule(...)` function](strategies/menu.jl) looks up our picking rule on [the `picking_menu(...)` list](strategies/menu.jl), and each weighting rule on [the `weighting_menu(...)` list](strategies/menu.jl). [The `MPC.build(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-trading/#VLQuantitativeFinancePackage.build-Tuple{Type{VLQuantitativeFinancePackage.MPCPortfolio.MyStudyRun},%20NamedTuple}) puts each strategy and the settings into one run. Then [the `MPC.score_study(...)` function](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/mpc-trading/#VLQuantitativeFinancePackage.MPCPortfolio.score_study-Tuple{VLQuantitativeFinancePackage.MPCPortfolio.MyStudyContext,%20VLQuantitativeFinancePackage.MPCPortfolio.MyStudyRun}) backtests each run and scores it against `SPY`.

We store the backtest of our strategy in the `backtest_fixed::NamedTuple` variable, and the backtest of the second strategy in the `backtest_second::NamedTuple` variable. The `result` field holds the wealth of each day and the decisions, and the `scorecard` field holds the scores, such as the Sharpe ratio and the largest drawdown:

Output:
```
Cobb-Douglas: 35 decisions; wealth on 2026-11-24: USD 101746.28
BAB: 39 decisions; wealth on 2026-11-24: USD 93836.56
```

__Betting against beta__ buys the stocks with a low market sensitivity and sells the stocks with a high one short. Does our preference weight make the same bet? Let's plot the preference weight of each ticker against its market sensitivity on two decision days of our strategy.

We choose the decision day with the most negative market state, when the market was rising, and the decision day with the most positive market state, when the market was falling.

 The `ctx_fixed.γ` and `ctx_fixed.sim.β` fields hold the preference weights and the market sensitivities (run days × tickers). The `ctx_fixed.ξ` field holds the market state of each day of the data:

> __What do we see?__ On the decision day with a rising market, the preference weight rises with the market sensitivity. On the decision day with a falling market, the stocks with the highest market sensitivity have some of the lowest preference weights. On that day, the preference weight leans the same way as BAB.

Let's plot the net present value (NPV) of both strategies and of the same investment in `SPY` with [the `plot(...)` function](https://docs.juliaplots.org/stable/api/#RecipesBase.plot). [The `npv_series(...)` function](src/Helper.jl) discounts the wealth on each day at the Treasury bill rate and subtracts the starting wealth. A strategy with a positive NPV has more wealth than the same investment in Treasury bills.

[The `scatter!(...)` function](https://docs.juliaplots.org/stable/api/#Plots.scatter!-Tuple) marks each day a trigger fired for our strategy, with one color for each trigger. Does either strategy end ahead of Treasury bills?

> __What do we see?__ A strategy can end with more wealth than its starting wealth and still have a negative NPV, when its wealth grows more slowly than Treasury bills.

__What is a forecast band?__ The NPV figure marks the days when our strategy's wealth left its forecast band. At each decision, the engine simulates 1,000 paths of the portfolio's wealth over the next 21 trading days with the forecast models. The __forecast band__ runs from the 2.5th to the 97.5th percentile of the simulated wealth on each day.

If the forecast is right, the wealth on each day falls inside the band with a probability of 95%. When the wealth leaves the band, the band-exit trigger starts a new decision, with a new forecast and a new band.

The `backtest_fixed.result.projections` field holds the band of each decision, an `MPC.MyProjection` with the lower edge in its `lo` field and the upper edge in its `hi` field (USD, one entry per trading day after the decision). Let's plot the wealth of our strategy with the band of each decision. When does the wealth leave its band?

> __What do we see?__ The band is narrowest right after a decision and widens with each trading day. A small move in the first days after a decision can leave the band and start a new decision.

___

## Task 2: Compare Both Strategies with the Saved Backtests
In this task, we compare the Sharpe ratio and the largest drawdown of both strategies with those of the saved backtests on the same trading days as Task 1. The saved backtests cover every strategy on the menu, each with the market hedge on and off, and with fixed and updated estimates.


We load the saved backtests with the `JLD2.load(...)` function and store them in the `menu_backtests::DataFrame` variable, with one row per backtest. Each row holds the picking entry, the weighting rule, the hedge setting, the estimates setting, and the seed of one backtest, and its scores, such as the Sharpe ratio, the largest drawdown, and the wealth on the last day. 

We also check that each backtest from Task 1 ends with the same wealth as its saved row:

Output:
```
3456 saved backtests; 3456 ran without an error
```

Let's plot the Sharpe ratio of each saved backtest against its largest drawdown. Each gray point is one saved backtest. The green points are the saved backtests with our weighting rule, and the blue points are the saved backtests with our picking rule.

The red and navy points mark the backtests of our strategy and the second strategy from Task 1, and the orange point marks `SPY`. Does either strategy have a higher Sharpe ratio and a smaller largest drawdown than `SPY`?

> __What do we see?__ Across the saved backtests, a larger drawdown goes with a lower Sharpe ratio. Most saved backtests have a lower Sharpe ratio than `SPY`. A point above and to the left of the orange point beats `SPY` on both scores.

___

## Task 3: Update the Estimates
In this task, we run our strategy again with updated estimates, and change nothing else. With updated estimates, the trading engine updates the single index model of every stock on each trading day, starting from the 2016 to 2024 fit. 

Because the estimates are part of the shared inputs, we build new shared inputs with the `MPC.build_context(...)` function. We store the updated backtest in the `backtest_updated::NamedTuple` variable:

Output:
```
36 decisions; wealth on 2026-11-24: USD 123760.66
```

Let's plot the NPV of the two backtests of our strategy and of `SPY`. As in Task 1, a marker on the backtest with updated estimates shows each of its decisions, colored by its trigger. Do the updated estimates end with a higher NPV?

Finally, let's compare the scores of the two backtests, of `SPY`, and of Treasury bills with [the `pretty_table(...)` function](https://ronisbr.github.io/PrettyTables.jl/stable/lib/library/#PrettyTables.pretty_table):

Output:
```
                         our strategy: the gamma by sector picking rule and the Cobb-Douglas weighting rule
 --------------------------------- -------------------- -------------- ---------------------- -------------- ----------- -----------
  backtest                          growth rate (1/yr)   Sharpe ratio   largest drawdown (%)   wealth (USD)   NPV (USD)   decisions 
 --------------------------------- -------------------- -------------- ---------------------- -------------- ----------- -----------
  Cobb-Douglas, fixed estimates                  0.009         -0.180                   20.2      101746.28    -5483.51          35
  Cobb-Douglas, updated estimates                0.113          0.426                   19.4      123760.66    14966.59          36
  SPY                                            0.120          0.459                   18.8      125364.96    16456.90           1
  Treasury bills                                 0.039          0.000                    0.0      107649.24        0.00           1
 --------------------------------- -------------------- -------------- ---------------------- -------------- ----------- -----------
```

> __What do we see?__ Updated estimates help some strategies and hurt others. Across the menu, the updated backtest ends with more wealth in fewer than half of the pairs of backtests that differ only in the estimates. It has the smaller drawdown in even fewer pairs.

___

## Summary
In this example, we backtested two strategies with the same picking rule on the real market. We compared both strategies with the saved backtests of every strategy on the menu, and ran our strategy again with updated estimates.

> __Key Takeaways:__
>
> * __The preference weight leans against beta when the market falls:__ We compared the preference weights with the market sensitivities on two decision days. In a rising market, the preference weight favored the high-beta stocks that BAB sells short. In a falling market, it favored the low-beta stocks, as BAB does.
> * __Most saved backtests have a lower Sharpe ratio than `SPY`:__ We compared the Sharpe ratio and the largest drawdown of both strategies with those of the saved backtests. Across the saved backtests, a larger drawdown went with a lower Sharpe ratio.
> * __Updating the estimates adds wealth in fewer than half of the pairs of backtests:__ We ran our strategy again with updated estimates and compared the two backtests. Across the menu, updated estimates helped some strategies and hurt others.

Next, we'll stress-test the same two strategies on many synthetic markets.

___
