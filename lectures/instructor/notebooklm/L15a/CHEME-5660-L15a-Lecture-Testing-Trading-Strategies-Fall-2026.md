# L15a: Testing a Trading Strategy
Previously, we built synthetic markets and placed paper trades. Today, we ask: How do we know a trading strategy works before we risk real money? We'll test two strategies, the utility basket and betting against beta (BAB), on the real market and on 200 synthetic markets.

> __Learning Objectives:__
>
> By the end of this lecture, you should be able to:
>
> * __Describe a strategy and the engine that runs it:__ Describe a strategy as a picking rule and a weighting rule. Describe how the engine runs a strategy one trading day at a time, and how a trigger starts a new decision.
> * __Backtest two strategies:__ Run the utility basket and BAB on the real market, as if we had traded them, and compare their wealth with the same investment in `SPY`.
> * __Stress-test two strategies:__ Run both strategies on many synthetic markets, plot the range of their wealth, and test the outcomes with gates.

Some results in this lecture are core, and some are here to build understanding:

> __What you need to know:__
>
> __Core concepts:__
>
> * A strategy is a picking rule and a weighting rule. The picking rule chooses the tickers to hold, and the weighting rule sets how much of the wealth goes into each ticker.
> * A backtest runs a strategy on past prices, one trading day at a time. The trading engine values the portfolio at each close, starts a new decision only when a trigger fires, and fills the orders at the next open.
> * A stress test runs the same strategy on many synthetic markets that share the real prices up to a start day. Gates test the typical outcome, how often the strategy fails, and how much it loses on the worst markets.
>
> __For understanding__ (you will not need to reproduce or memorize these):
>
> * How updated estimates give more weight to recent prices.
> * How the market hedge limits the portfolio's market sensitivity.
> * The settings of the six triggers, such as the 8% drawdown.

__Notation:__ The [course notation page](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/faq/notation.html#L15a) lists this lecture's symbols with their meanings and units.

Let's get started!

___

## Examples

__We will work through these examples in lecture:__

> [▶ Backtest weighting and picking rules on the real market](CHEME-5660-L15a-Example-Strategy-Backtest-Fall-2026.ipynb). In this example, we backtest both strategies on the real market and compare their wealth with `SPY`. We check whether the preference weights favor low-beta stocks, as BAB does. We compare both strategies with saved backtests of every strategy on the [strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb), and run the utility basket with updated estimates.

> [▶ Stress-test weighting and picking rules on synthetic markets](CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.ipynb). In this example, we stress-test both strategies on 200 synthetic markets and plot the range of their wealth. We test both strategies with five gates and measure their losses on the worst markets. Then we test the utility basket again with the market hedge on.

__Review on your own:__

> [▶ Update the single index model and the preference weights](CHEME-5660-L15a-Example-Updating-SIM-Gamma-Fall-2026.ipynb). In this example, we update the single index model of every ticker with each trading day of 2025 and 2026, starting from the 2016 to 2024 fit. Once a month, and whenever the market switches between rising and falling, we pick the tickers with the highest preference weights in each sector. We compare these tickers with the tickers picked from the fixed estimates.

___

## Company Profile: Goldman Sachs
[Goldman Sachs](https://www.goldmansachs.com/our-firm/history/moments/1869-founding-of-gs) is a global investment bank founded in 1869 by Marcus Goldman in New York. Its asset management division, Goldman Sachs Asset Management, was [established in 1988](https://www.goldmansachs.com/our-firm/history/moments/1990-black-litterman-model).

> __What does the firm do?__
>
> * __Fundamental and quantitative investing:__ A fundamental investor picks stocks by studying each company. A quantitative investor picks and weights stocks with rules applied to data. Goldman Sachs Asset Management offers both approaches to equity investing, and its [Enhanced Fundamental Equity strategies](https://am.gs.com/en-us/advisors/products/public-equity) blend the two.
> * __Quantitative investing at scale:__ The firm's Quantitative Investment Strategies (QIS) team was founded in 1989. In a [July 2025 paper](https://am.gs.com/cms-assets/gsam-app/documents/insights/en/2025/qis-why-it-matters-en.pdf), QIS writes that it takes "a large number of small, diversified bets." The paper also says that "data itself is not sufficient," and that a "human-driven economic rationale combined with advanced computational skills" is essential.
> * __Combining views with the market:__ In 1990, Fischer Black and Robert Litterman created the [Black–Litterman model](https://www.goldmansachs.com/our-firm/history/moments/1990-black-litterman-model) at Goldman Sachs. An investor states where their views on returns differ from the market's, and how confident they are in each view. The model then calculates portfolio weights that, in its authors' words, "appear balanced and reflect their views."

__Explore further:__

* __Jobs and internships:__ The firm's [2027 Summer Analyst Program](https://www.goldmansachs.com/careers/students/programs-and-internships/americas/2027-summer-analyst-program) is a nine-to-ten-week internship for undergraduates, usually in the third or penultimate year of study. [Catherine Peng](https://www.linkedin.com/in/xinguopeng/), a former student in my lab, works at Goldman Sachs.
* __Video:__ Watch [Will AI Make Markets Less Efficient?](https://varnerlab.org/watch.html?v=bFo3LhdHZxg) on the firm's YouTube channel. In this May 2026 episode of the firm's *Exchanges* podcast, Osman Ali, global co-head of QIS, explains how AI is changing quantitative investing.
* __Research at Goldman Sachs:__ Black and Litterman published their model in [Global Portfolio Optimization](https://doi.org/10.2469/faj.v48.n5.28), in the *Financial Analysts Journal* in 1992.
* __Research outside the firm:__ Five other papers study which stocks to hold and how much to put in each:
  * In [The Markowitz Optimization Enigma](https://doi.org/10.2469/faj.v45.n1.31) (1989), Richard Michaud argues that an optimizer tends to maximize the effects of errors in its inputs. An optimizer without constraints can do worse than equal weights.
  * In [The Fundamental Law of Active Management](https://doi.org/10.3905/jpm.1989.409211) (1989), Richard Grinold shows that a manager's risk-adjusted return over a benchmark grows with skill and with the square root of the number of independent bets. By this law, a team that makes many small bets, as the QIS team does, needs less skill per bet to reach the same risk-adjusted return.
  * In [Optimal Versus Naive Diversification](https://doi.org/10.1093/rfs/hhm075) (2009), Victor DeMiguel, Lorenzo Garlappi, and Raman Uppal found that none of 14 optimized portfolio models consistently beat equal weights out of sample, because of the errors in their estimates.
  * In [Betting Against Beta](https://doi.org/10.1016/j.jfineco.2013.10.005) (2014), Andrea Frazzini and Lasse Pedersen of AQR show that a portfolio that buys low-beta stocks with leverage and sells high-beta stocks short earned positive risk-adjusted returns. Our BAB strategy is based on their portfolio.
  * In [Quality Minus Junk](https://doi.org/10.1007/s11142-018-9470-2) (2019), Cliff Asness, Frazzini, and Pedersen measure a company's quality from its profitability, growth, and safety. High-quality stocks earned higher risk-adjusted returns. Asness was [Director of Quantitative Research](https://www.aqr.com/our-firm/leadership/cliff-asness) in the asset management division of Goldman Sachs before he [co-founded AQR in 1998](https://www.aqr.com/our-firm/about-us).

__Connection to today's lecture:__ A portfolio manager decides which stocks to hold, by research or by rules, and how much wealth to put in each one. Our strategies make the same two decisions, with a picking rule and a weighting rule.

___

## Backtesting a Strategy
A __trading strategy__ is a picking rule and a weighting rule. The __picking rule__ chooses the tickers in the basket at each decision, and the __weighting rule__ sets how much of the wealth to hold long or short in each ticker. The [strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb) describes every picking rule and every weighting rule.

Our two strategies share the gamma by sector picking rule, which chooses the stocks with the highest preference weights in each sector. The __utility basket__ weights these stocks by maximizing a utility, such as Cobb-Douglas. __Betting against beta (BAB)__ buys the low-beta stocks and sells the high-beta stocks short.

Before we risk real money on a strategy, we'd like to know how the strategy would have done on past prices (a backtest), and how it could do on synthetic markets (a stress test). We start with the backtest:

> __Definition (backtest):__ A backtest runs a strategy on past market data, one trading day at a time, as if we had traded it. Each decision uses only the data through that day's close.

### Trading Engine
The __trading engine__ runs a strategy on real or synthetic prices and records the wealth, the decisions, and the trades. The engine has two settings that apply to every strategy:

* __Market hedge:__ With the hedge on, the engine keeps the portfolio's market sensitivity below a limit. The limit drops when the market is falling, and after a steep fall the engine can sell `SPY` short.
* __Estimates:__ The fitted single index model of each ticker gives the preference weights and the market sensitivities. Fixed estimates keep the 2016 to 2024 fit, and updated estimates change the fit at each close, with more weight on recent days. Sector factor estimates keep the fixed fit and add the recent growth of each stock's sector that the market does not explain.

Each trading day of a test follows the same steps. After the close, the engine values the portfolio and checks the __triggers__, the rules that start a new decision:

*Figure: One time axis with three trading days, day t minus 1, day t, and day t plus 1, each drawn as a bar from its open to its close. A dashed gray arc from the close of day t minus 1 to the open of day t reads: fill yesterday's orders. An arrow rises from the close of day t to a box labeled after the close: compute the wealth W of t, update the estimates, and check the six triggers. A gray arrow to the left of the box reads: no trigger, keep the portfolio. An orange arrow labeled a trigger fires rises to an orange box, make a new decision, with three steps. Step 1 picks a basket with the picking rule. Step 2 weights it with the weighting rule within the trading limits, and within the market sensitivity limit if the hedge is on. Step 3 queues the orders. An arrow from step 3 runs down to the open of day t plus 1, labeled orders fill at the open.*

__One trading day.__ On most days, no trigger fires, and the engine keeps the portfolio. When a trigger fires, the strategy chooses new holdings, and the engine queues the orders. The orders fill at the next open.

The [trading engine notebook](engine/CHEME-5660-L15a-Trading-Engine-Fall-2026.ipynb) shows how the engine makes each decision. The engine checks six triggers:

| Trigger | Fires when |
|:--|:--|
| Scheduled | 21 trading days have passed since the last decision. |
| Market turn | The market switches from rising to falling, or from falling to rising. |
| Band exit | The wealth leaves the middle 95% of the forecast that the last decision made for the next 21 trading days. |
| Drawdown | The wealth falls more than 8% below its peak. |
| Market sensitivity over its limit | With the hedge on, the portfolio's market sensitivity goes more than 0.1 over its limit. |
| Back from cash | 21 trading days have passed since a decision that put the portfolio in cash. |

### Backtest Algorithm
__Initialize__: Given a strategy; the opening prices $O_{i}(t)$ and the closing prices $S_{i}(t)$ of the tickers $i=1,2,\dots,N$, and the risk-free growth rate $g_{f}(t)$, on the trading days $t=0,1,\dots,T$ of the test; the starting wealth $W_{0}$; and the time step $\Delta t=1/252$ year (one trading day). Start in cash: $c\gets W_{0}$, and $n_{i}\gets 0$ shares of each ticker.

For each trading day $t=0,1,\dots,T$ __do__:

1. __Fill:__ If orders $\Delta n_{i}$ are queued, trade them at the opening prices: $n_{i}\gets n_{i}+\Delta n_{i}$ and $c\gets c-\sum_{i}\Delta n_{i}\,O_{i}(t)-C(t)$. The trading cost $C(t)=\sum_{i}\left(0.0005+0.001\,\lvert\Delta n_{i}\rvert/\bar{v}_{i}\right)\lvert\Delta n_{i}\rvert\,O_{i}(t)$ (USD) charges each order half the bid-ask spread, 0.05% of its value, plus a price impact that grows with the order's size compared with $\bar{v}_{i}$ (shares), the average daily volume of ticker $i$ over the 63 trading days through the decision day. Orders of `SPY` for the market hedge pay only the half spread.
2. __Value and update:__ If $t>0$, grow positive cash at the risk-free rate, $c\gets c\,e^{g_{f}(t)\Delta t}$, and pay the borrowing fee of 0.75% per year on the value of the short positions at the close, $c\gets c-0.0075\,\Delta t\sum_{i:\,n_{i}<0}\lvert n_{i}\rvert\,S_{i}(t)$. Value the portfolio at the close: $W(t)\gets c+\sum_{i}n_{i}\,S_{i}(t)$. If the engine uses updated estimates, __then__ update them with today's growth rates.
3. __Decide:__ If $t=0$ or a trigger fires, __then__ the strategy chooses the target shares $n_{i}^{\star}$ from the data through the close of day $t$, and the engine queues the orders $\Delta n_{i}\gets n_{i}^{\star}-n_{i}$ for the next open. Otherwise, keep the holdings.

__Output__: The wealth $W(t)$ for $t=0,1,\dots,T$, the decisions with the trigger that started each one, and the trades.

We score each backtest with three numbers. The __Sharpe ratio__ is the average growth rate of the wealth above the risk-free rate, divided by the volatility of the wealth. The __largest drawdown__ is the largest fall of the wealth below an earlier peak, as a fraction of that peak.

The __net present value (NPV)__ discounts the wealth on the last day at the risk-free rate and subtracts the starting wealth. A positive NPV means the strategy ended with more wealth than the same investment at the risk-free rate.

Does a strategy end with more wealth on the real market than the same investment in `SPY`? Let's backtest two strategies:

> __Example:__
>
> [▶ Backtest weighting and picking rules on the real market](CHEME-5660-L15a-Example-Strategy-Backtest-Fall-2026.ipynb). In this example, we backtest both strategies on the real market and compare their wealth with `SPY`. We check whether the preference weights favor low-beta stocks, as BAB does. We compare both strategies with saved backtests of every strategy on the [strategy menu](strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb), and run the utility basket with updated estimates.

___

## Stress-Testing a Strategy
A backtest runs on the one price history we have. With different prices, the same strategy could end with more or less wealth. A stress test runs a strategy on many synthetic markets and tests the range of outcomes against success criteria, called __gates__.

> __Definition (stress test):__ A stress test runs a strategy on many synthetic markets that share the real history up to a start day and differ after it. The __generator__ draws the future of each market. The generator can be any model that simulates prices.

Our generator is the general factor model that we built previously with the JumpHMM method. Each synthetic market gives one wealth path for the strategy, and every path starts from the same wealth on the start day:

*Figure: Thin red lines fan out from one point on a vertical dashed line, labeled W 0 on the start day. The point is the starting wealth W 0. Each line is the wealth path on one synthetic market from the generator, over one synthetic year of 252 trading days, and the fan widens over the year. At the right edge, a sideways histogram shows the wealth on the last day over the synthetic markets. A dashed line, labeled Treasury bills with NPV equal to 0, rises slowly from W 0 with the wealth of W 0 invested in Treasury bills, and a solid tick above it marks the median. The bars below the dashed line are a darker red, labeled failures: end below Treasury bills. The lines that end below the dashed line have the same darker red, and the other lines and bars are a light red.*

__Stress-test wealth paths.__ Each line is the strategy's wealth on one synthetic market, and the lines spread apart over the year. The histogram at the right shows the wealth on the last day. The darker red paths end below the dashed line of $W_{0}$ invested in Treasury bills at the risk-free rate, and we count these markets as failures.

### Stress-Test Algorithm
__Initialize__: Given a strategy; the real history through the start day $t=0$, which ends with the closing prices $S_{i}(0)$ of the tickers $i=1,2,\dots,N$; a generator $\mathcal{G}$; the starting wealth $W_{0}$; the risk-free growth rate $g_{f}$; the number of synthetic markets $P$; the number of synthetic days $T$, such as $T=252$ for one year; the time step $\Delta t=1/252$ year (one trading day); and the reference year $\tau=1$ year.

For each market $p=1,2,\ldots,P$ __do__:

1. __Draw:__ For each day $t=1,2,\dots,T$ __do__: draw the growth rates of the tickers, $\left(g_{1}(t),\dots,g_{N}(t)\right)\gets\mathcal{G}$, and compound each price from the last real close: $S_{i}(t)\gets S_{i}(t-1)\exp\left(g_{i}(t)\,\Delta t\right)$. Each synthetic day has one price, so the opening price is $O_{i}(t)=S_{i}(t)$.
2. __Trade:__ Trade the strategy on market $p$ with the trading engine, to find the strategy's wealth $W(t)$ at each close $t=0,1,\dots,T$. The engine starts with $W(0)\gets W_{0}$ in cash and makes the first decision at the close of day $0$, the last real close. Each day, the engine takes the same steps as in a backtest (fill, value and update, decide), on the synthetic prices $S_{i}(t)$.
3. __Score:__ Compute the growth rates of the wealth, $g_{W}(t)\gets\frac{1}{\Delta t}\ln\left(W(t)/W(t-1)\right)$ for $t=1,2,\dots,T$, and their sample mean $\bar{g}_{W}$ and sample standard deviation $\sigma_{g,W}$. Record the scores of market $p$, such as the Sharpe ratio $\mathrm{SR}_{p}\gets\sqrt{\tau/\Delta t}\,\left(\bar{g}_{W}-g_{f}\right)/\sigma_{g,W}$, the largest drawdown $D_{p}\gets\max_{0\leq t\leq T}\left(1-W(t)/\max_{0\leq s\leq t}W(s)\right)$, the wealth on the last day $W_{p}(T)\gets W(T)$, and the net present value $\operatorname{NPV}_{p}\gets -W_{0}+W(T)\,e^{-g_{f}T\Delta t}$.

__Output__: The $P$ values of each score, such as $\mathrm{SR}_{1},\dots,\mathrm{SR}_{P}$, which the gates test.

### Gates
A gate turns the $P$ values of one score into a pass or a fail. A strategy passes the stress test when it passes every gate. Gates test the outcomes in three ways:

* __The typical outcome:__ A gate can test the median of a score over the $P$ markets, such as the median of the Sharpe ratio $\mathrm{SR}_{1},\dots,\mathrm{SR}_{P}$, the median of the largest drawdown $D_{1},\dots,D_{P}$, or the median of the net present value $\operatorname{NPV}_{1},\dots,\operatorname{NPV}_{P}$. The median shows how the strategy does on a typical market. A gate can also compare the median wealth on the last day with that of a benchmark portfolio on the same markets.
* __How often the strategy fails:__ The failure rate is the share of the $P$ markets with $\operatorname{NPV}_{p}<0$, which the darker red paths in the figure show. A negative NPV means the strategy ended with less wealth than investing $W_{0}$ at the risk-free rate. The NPV moves $W_{p}(T)$ back to the start day, where it can be compared with $W_{0}$.
* __How much the strategy loses on the worst markets:__ Let the loss on market $p$ be $L_{p}=-\operatorname{NPV}_{p}$, how far the strategy ends below investing $W_{0}$ at the risk-free rate. The value at risk $\mathrm{VaR}_{\alpha}$ is the loss that only a share $1-\alpha$ of the $P$ markets exceed, for example 5% of the markets for $\alpha=0.95$. The conditional value at risk $\mathrm{CVaR}_{\alpha}$ is the average loss on the markets with $L_{p}\geq\mathrm{VaR}_{\alpha}$.

*Figure: A histogram of the loss against Treasury bills on the last day, L p equals minus NPV p, over the synthetic markets. A dashed vertical line marks a loss of 0, with gain to its left and loss to its right. A solid vertical line near the right end marks VaR alpha. A brace over the light red bars to its left reads: a share alpha of the markets, loss at most VaR alpha. A brace over the darker red bars to its right reads: the worst markets, a share 1 minus alpha. A red point on the axis, inside the darker red bars, marks CVaR alpha, the average loss on the worst markets.*

__Value at risk and conditional value at risk.__ Each bar counts the markets whose loss falls in its range, and the bars right of $0$ are the failures. The darker red bars hold the worst markets, the share $1-\alpha$ that loses more than $\mathrm{VaR}_{\alpha}$. The red point marks $\mathrm{CVaR}_{\alpha}$, the average loss on these markets.

Each gate has a limit that you choose to match your risk tolerance, such as a median Sharpe ratio of at least 0.3. Let's stress-test both strategies:

> __Example:__
>
> [▶ Stress-test weighting and picking rules on synthetic markets](CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.ipynb). In this example, we stress-test both strategies on 200 synthetic markets and plot the range of their wealth. We test both strategies with five gates and measure their losses on the worst markets. Then we test the utility basket again with the market hedge on.

___

## Optional Advanced Material
> [▶ Derive the daily update of the single index model](advanced/ewls/CHEME-5660-L15a-Derivation-EWLS-Update-Fall-2026.ipynb). In this notebook, we derive the daily update behind the updated estimates, a method called exponentially weighted least squares. The update keeps a few sums and changes them at each close, so that older days count less. We also show how the 2016 to 2024 fit sets the starting values of these sums.

___

## Summary
We compared the utility basket and BAB, two strategies that share a picking rule. We described the engine that runs them, backtested both strategies on the real market, and stress-tested both on 200 synthetic markets.

> __Key Takeaways:__
>
> * __A strategy is a picking rule and a weighting rule:__ The trading engine ran each strategy one trading day at a time, with two settings, the market hedge and the estimates. The engine filled the orders at the open, valued the portfolio at the close, and made a new decision only when a trigger fired.
> * __A backtest gives one historical outcome:__ We ran both strategies on the real market, compared their wealth with `SPY`, and marked the days a trigger fired. Each decision used only the data through that day's close.
> * __A stress test gives a range of outcomes:__ We ran both strategies on 200 synthetic markets that share the real history. Gates tested the typical outcome, how often each strategy ended with a negative NPV, and how much it lost on the worst markets.

Both tests use past or synthetic prices. Before we risk real money, we can also trade a strategy in a paper account at live market prices.

___
