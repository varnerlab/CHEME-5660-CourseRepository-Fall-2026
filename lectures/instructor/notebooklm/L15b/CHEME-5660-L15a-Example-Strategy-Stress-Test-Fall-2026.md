# Example: Stress-Testing Weighting and Picking Rules on Synthetic Markets
In this example, we stress-test two strategies from [the strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb) on 200 synthetic markets. Each market is the real history to November 24, 2026, followed by one synthetic year of 252 trading days.

The two strategies share a picking rule and differ only in the weighting rule. You can choose any picking rule and any two weighting rules on the menu when you set the constants. 

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Plot the range of outcomes:__ Plot the percentiles of each strategy's net present value (NPV) over the 200 synthetic markets, and compare them with those of the same investment in `SPY`.
> * __Test two strategies with the five gates:__ Compute the five gates of both strategies, test each gate against its limit, and measure the losses on the worst markets.
> * __Turn the market hedge on:__ Test our strategy with the market hedge on, and compare its NPV, its losses on the worst markets, and its gates with and without the hedge.

Let's get started!

___

## Setup, Data, and Prerequisites
First, we set up the computational environment by including the `Include.jl` file and loading any needed resources.

> __Include:__ The [`include(...)` command](https://docs.julialang.org/en/v1/base/base/#include) evaluates the contents of the input source file, `Include.jl`, in the notebook's global scope. The `Include.jl` file sets paths, loads required external packages, and loads the functions in the local `src` directory. It also loads the strategy files in the `strategies` folder and [the strategy menu](strategies/menu.jl).

Let's set up our code environment:

For additional information on functions and types used in this material, see the [Julia programming language documentation](https://docs.julialang.org/en/v1/) and the [CHEME 5660 Quantitative Finance Package documentation](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/).

### Data
The stress test ran every strategy on the menu on the 200 synthetic markets, with the market hedge on and off, and with fixed and updated estimates. Each strategy with a random picking rule ran once for each saved seed, listed in the comment next to `my_seed` in the constants. We load the saved results with [the `JLD2.load(...)` function](https://juliaio.github.io/JLD2.jl/stable/basic_usage/#FileIO-interface).

Market `p` uses the seed `5660 + p`, the seed of the practicum's stress test. On each market, a strategy makes its first decision after the close of November 24, 2026, and trades for the 252 synthetic days.

We store the saved results in five variables:
* The `stress_runs::DataFrame` variable holds one row per stress test and market. Each row holds the picking rule, weighting rule, hedge setting, estimates setting, and seed of one stress test, and the market's number in the `path_id` column. Each row also holds the scores on that market, for example the Sharpe ratio, the largest drawdown, the wealth on the last day, and the net present value (NPV).
* The `synthetic_dates::Vector{Date}` variable holds November 24, 2026, and then the 252 synthetic trading days. The `spy_closes::Matrix{Float64}` and `tlt_closes::Matrix{Float64}` variables hold the closing prices of `SPY` and of the long-term Treasury bond fund `TLT` on these days (days × markets, USD/share).
* The `wealth_bands::Dict{String, Matrix{Float32}}` variable holds, for each strategy, hedge setting, and estimates setting, the 5th, 25th, 50th, 75th, and 95th percentiles of its wealth on each day over the markets (days × percentiles, USD).

The synthetic markets keep the Treasury bill rate at its last real value. We read that rate from the `tbill.csv` file with [the `CSV.read(...)` function](https://csv.juliadata.org/stable/reference/#CSV.read) and store it in the `g_f::Float64` variable (1/yr).

Output:
```
151200 saved runs on 200 markets, 2026-11-25 to 2027-11-26
```

Output:
```

Treasury bill rate of the synthetic markets: 4.18% per year
```

### Constants
Next, let's set the constants. See the comments next to the constants for definitions, units, and permissible values. The names on the menu are listed in [the strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb):

___

## Task 1: Plot the Range of Outcomes
In this task, we plot the range of the NPV of both strategies over the 200 synthetic markets, and compare it with the same investment in `SPY`. The NPV on each day discounts the wealth at the Treasury bill rate `g_f` and subtracts `W0`. A positive NPV means more wealth than the same investment in Treasury bills.

Each band holds the middle share `band_level` of the markets on each day, between two percentiles of the wealth. We compute the same percentiles of the wealth for `SPY` with [the `quantile(...)` function](https://docs.julialang.org/en/v1/stdlib/Statistics/#Statistics.quantile). Because every synthetic market has the same Treasury bill rate, [the `npv_series(...)` function](src/Helper.jl) turns each percentile of the wealth into the same percentile of the NPV.

We store the NPV percentiles of our strategy in the `strategy_band::Matrix{Float64}` variable, those of the second strategy in the `second_band::Matrix{Float64}` variable, and those of `SPY` in the `spy_band::Matrix{Float64}` variable (days × 3, USD). The three columns hold the lower edge of the band, the median, and the upper edge. The percentiles of a random picking rule pool its saved seeds:

Let's plot the bands with [the `plot(...)` function](https://docs.juliaplots.org/stable/api/#RecipesBase.plot). The red area and line show our strategy, the navy area and line show the second strategy, the gray solid and dotted lines show `SPY`, and the dashed black line shows Treasury bills (NPV = 0). How do the bands of the two strategies differ?

> __What do we see?__ The bands of both strategies widen over the year, because the synthetic markets drift further apart each day. Even `SPY` ends with a negative NPV on some of the 200 markets.

___

## Task 2: Test Both Strategies with the Five Gates
In this task, we test both strategies with the five gates of the practicum, and measure their losses on the worst markets. A strategy passes each gate when its scores over the 200 markets meet these limits:
* __Median Sharpe ratio:__ The median Sharpe ratio is at least `sharpe_limit`.
* __Median largest drawdown:__ The median largest drawdown is at most `drawdown_limit`.
* __Failure rate:__ The share of markets with a negative NPV on the last day is at most `failure_limit`.
* __Median wealth on the last day:__ The median wealth on the last day is at least the median wealth of a comparison portfolio on the same 200 markets. The comparison depends on the `my_estimates` setting:
  * With fixed estimates, the comparison is the 60/40 benchmark, which holds 60% of its wealth in `SPY` and 40% in `TLT`.
  * With updated estimates, the comparison is the same strategy with fixed estimates. The gate then tests whether updating the estimates adds wealth.
* __Conditional value at risk:__ The conditional value at risk (CVaR) of the loss against Treasury bills is at most a share `cvar_limit` of `W0`. The CVaR is the average loss on the worst markets, at the level `tail_level`.

The constants `sharpe_limit`, `drawdown_limit`, `failure_limit`, and `cvar_limit` hold the practicum's limits, and `tail_level` holds the level of its CVaR.

First, we find the 200 runs of each strategy with [the `find_runs(...)` function](src/Helper.jl), and the comparison's wealth on the last day of each market. [The `sixty_forty_wealth(...)` function](src/Helper.jl) computes the wealth of the 60/40 benchmark, starting in cash on the first synthetic day.

We store the runs in the `our_runs::DataFrame` and `second_runs::DataFrame` variables, and the comparisons' wealth in the `comparison_terminal::Vector{Float64}` and `second_comparison::Vector{Float64}` variables (USD):

Next, let's measure how much each strategy loses on its worst markets with the value at risk (VaR) and the CVaR.

Let the loss on market $p$ be $L_{p}=-\operatorname{NPV}_{p}$, minus the NPV on the last day of that market. A positive loss means less wealth than the same investment in Treasury bills. At the level $\alpha$, set by the `tail_level` constant, the VaR and the CVaR of the losses on the $P$ synthetic markets are:

$$
\begin{align*}
\mathrm{VaR}_{\alpha} &= \text{the }\alpha\text{ quantile of }L_{1},\dots,L_{P}\\
\mathrm{CVaR}_{\alpha} &= \frac{1}{P_{\alpha}}\sum_{p\,:\,L_{p}\geq\mathrm{VaR}_{\alpha}}L_{p}
\end{align*}
$$

where $P_{\alpha}$ is the number of markets whose loss is at least $\mathrm{VaR}_{\alpha}$. Only a share $1-\alpha$ of the markets lose more than the VaR. The CVaR is the average loss on these markets.

[The `tail_losses(...)` function](src/Helper.jl) computes both numbers for each strategy:

Output:
```
 --------------------------------- -------------- -------
  loss at level 0.95                Cobb-Douglas     BAB 
 --------------------------------- -------------- -------
  value at risk (USD)                      16439   26818
  conditional value at risk (USD)          20540   29567
 --------------------------------- -------------- -------
```

Now, let's test both strategies with the five gates. [The `five_gates(...)` function](src/Helper.jl) computes each gate's value and limit as the practicum does, and [the `pretty_table(...)` function](https://ronisbr.github.io/PrettyTables.jl/stable/lib/library/#PrettyTables.pretty_table) displays the gates of the two strategies side by side. We store the gates of our strategy in the `gates_off::DataFrame` variable, and the gates of the second strategy in the `gates_second::DataFrame` variable:

Output:
```
 ------------------------------------- -------------- ------------ -------- ----------- ------------ --------
  gate                                  Cobb-Douglas        limit   passed         BAB        limit   passed 
 ------------------------------------- -------------- ------------ -------- ----------- ------------ --------
  median Sharpe ratio                          0.507        0.300    true       -0.275        0.300   false
  median largest drawdown                      0.140        0.250    true        0.149        0.250    true
  failure rate                                 0.315        0.100   false        0.585        0.100   false
  median wealth on the last day (USD)     114456.302   125722.946   false    99549.430   100445.370   false
  CVaR of the loss (share of W0)               0.205        0.200   false        0.296        0.200   false
 ------------------------------------- -------------- ------------ -------- ----------- ------------ --------
```

> __What do we see?__ A strategy passes the stress test only when it passes all five gates. With the practicum's limits, few stress tests on the menu pass all five gates, and the rest all fail the failure-rate gate.

To see where the failures come from, let's plot the NPV of both strategies on the last day of each market with [the `histogram(...)` function](https://docs.juliaplots.org/stable/api/#Plots.histogram). The black line marks an NPV of zero, and the bars to its left are the failures. The green dashed line marks the median NPV of the comparison:

___

## Task 3: Turn the Market Hedge On
In this task, we test our strategy with the market hedge on, and change nothing else.

The [trading engine details](engine/CHEME-5660-L15a-Trading-Engine-Fall-2026.ipynb) show how the hedge limits the market sensitivity of the portfolio. The comparison of the fourth gate stays the same, except that the copy with fixed estimates also has the hedge on.

We store the hedged runs in the `hedged_runs::DataFrame` variable and their comparison in the `hedged_comparison::Vector{Float64}` variable (USD):

Let's compare our strategy with the hedge off and on. The table splits the median NPV between the markets where `SPY` fell over the year and the markets where `SPY` rose, and adds the VaR and the CVaR from [the `tail_losses(...)` function](src/Helper.jl) at the level `tail_level`.

The last column subtracts the score with the hedge off from the score with the hedge on. A positive NPV difference or a negative VaR or CVaR difference favors the hedge. Does the hedge help on the markets where `SPY` fell, and what does it cost on the others?

Output:
```
our strategy: the gamma by sector picking rule and the Cobb-Douglas weighting rule
 ----------------------------------------------- ----------- ---------- ----------
  score                                           hedge off   hedge on   on − off 
 ----------------------------------------------- ----------- ---------- ----------
  median NPV, 49 markets where SPY fell (USD)         -8749     -10980      -2230
  median NPV, 151 markets where SPY rose (USD)        16716      15032      -1685
  value at risk at level 0.95 (USD)                   16439      17657      +1218
  conditional value at risk at level 0.95 (USD)       20540      22846      +2306
 ----------------------------------------------- ----------- ---------- ----------
```

Finally, let's compute the five gates with the hedge on, and display them next to the gates without the hedge:

Output:
```
             our strategy: the gamma by sector picking rule and the Cobb-Douglas weighting rule
 ------------------------------------- ------------ ------------ -------- ------------ ------------ --------
  gate                                   hedge off        limit   passed     hedge on        limit   passed 
 ------------------------------------- ------------ ------------ -------- ------------ ------------ --------
  median Sharpe ratio                        0.507        0.300    true         0.449        0.300    true
  median largest drawdown                    0.140        0.250    true         0.139        0.250    true
  failure rate                               0.315        0.100   false         0.350        0.100   false
  median wealth on the last day (USD)   114456.302   125722.946   false    113038.351   121740.272   false
  CVaR of the loss (share of W0)             0.205        0.200   false         0.228        0.200   false
 ------------------------------------- ------------ ------------ -------- ------------ ------------ --------
```

> __What do we see?__ Across the menu, the hedged run has the smaller drawdown in more than half of the pairs of runs that differ only in the hedge. It ends with more wealth in fewer than half of these pairs.

___

## Summary
In this example, we stress-tested two strategies with the same picking rule on 200 synthetic markets and tested both strategies with the five gates. Then we tested our strategy again with the market hedge on.

> __Key Takeaways:__
>
> * __A stress test shows a range of outcomes:__ We ran both strategies on 200 synthetic markets that share the real history and differ in the next year. The percentiles of their NPV showed how far the outcome can spread. Even `SPY` ended with a negative NPV on some markets.
> * __Most stress tests fail the failure-rate gate:__ We tested both strategies with the five gates and measured their losses on the worst markets. With the practicum's limits, few stress tests on the menu passed all five gates, and the rest all failed the failure-rate gate.
> * __The hedge lowers the drawdown more often than it adds wealth:__ We ran our strategy again with the market hedge on. Across the menu, the hedged run had the smaller drawdown in more than half of the pairs of runs that differ only in the hedge. It ended with more wealth in fewer than half of these pairs.

Next time, we'll trade a strategy in a paper account at live market prices.

___
