# L15b: The End of the Beginning
Previously, we backtested and stress-tested trading strategies from [the strategy menu](../L15a/strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb). Today, we take a strategy to a paper account and look back at the course. We ask: How do a strategy's orders fill at real market prices, and what did we build?

> __Learning Objectives:__
>
> By the end of this lecture, you should be able to:
>
> * __Paper-test a strategy:__ Run a strategy one trading day at a time in a paper account using real market data. Each day, check which earlier orders filled, and then place the new limit orders that the strategy's rules call for.
> * __Explain why orders fill differently in a paper account:__ The backtest and the stress test assume that every order buys or sells all its shares at the next day's opening price. Explain why a limit order in a paper account can fill at a different price, fill for only part of its shares, or not fill at all.
> * __Review the course in three parts:__ Describe how we valued cash flows and bonds at the beginning of the course, and how we modeled growth rates, built portfolios, and priced options in the middle. Describe how we built synthetic markets and tested strategies on them at the end.

Some results in this lecture are core, and some are here to build understanding:

> __What you need to know:__
>
> __Core concepts:__
>
> * A paper test runs a strategy one trading day at a time in a paper account, which trades simulated money at real market prices. Each day starts by checking which earlier orders filled and canceling any order that is still open. Then the strategy's rules use the latest prices to decide which limit orders, if any, to place that day.
> * The backtest and the stress test assume that every order fills in full at the next day's opening price. In a paper account, a limit order fills only at its limit price or better, and it can fill for part of its shares or not at all. For this reason, the strategy's next decision starts from the shares that the account holds.
> * At the beginning of the course, we valued cash flows and bonds. In the middle, we modeled growth rates, built portfolios, and priced options. At the end, we built synthetic markets and tested strategies on them.
>
> __For understanding__ (you will not need to reproduce or memorize these):
>
> * How the practicum sets each order's limit price at the mid price, halfway between the latest bid and the latest ask.
> * The safety checks that the practicum runs before any order is placed.
> * How the fund in the paper-test example puts a collar on its SMCI and INTC shares, by buying a put with a strike below the share price and selling a call with a strike above it.

__Notation:__ The [course notation page](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/faq/notation.html#L15b) lists this lecture's symbols with their meanings and units.

Let's get started!

___

## Examples

__We will work through these examples in lecture:__

> [▶ Stress-test weighting and picking rules on synthetic markets](../L15a/CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.ipynb). In this example, we stress-test the utility basket and BAB on 200 synthetic markets and plot the range of their wealth. We test both strategies with five gates and measure their losses on the worst markets. Then we test the utility basket again with the market hedge on.

> [▶ Run the practicum's paper test](paper-test/README.md). In this example, we run the practicum's paper test for an Expert-track fund that holds SPY, SMCI, INTC, and TLT. The first run buys the shares. After the shares fill, the second run puts a collar on the SMCI and the INTC shares: a put bought below the price and a call sold above it.

___

## Review: Stress-Testing a Strategy
Previously, we backtested two strategies, the utility basket and betting against beta (BAB), on the one price history we have. With different prices, the same strategy could end with more or less wealth. A __stress test__ runs a strategy on many synthetic markets that share the real history up to a start day and differ after it.

Each synthetic market gives one wealth path for the strategy, and every path starts from the same wealth $W_{0}$ on the start day:

*Figure: Thin red lines fan out from one point on a vertical dashed line, labeled W 0 on the start day. The point is the starting wealth W 0. Each line is the wealth path on one synthetic market from the generator, over one synthetic year of 252 trading days, and the fan widens over the year. At the right edge, a sideways histogram shows the wealth on the last day over the synthetic markets. A dashed line, labeled Treasury bills with NPV equal to 0, rises slowly from W 0 with the wealth of W 0 invested in Treasury bills, and a solid tick above it marks the median. The bars below the dashed line are a darker red, labeled failures: end below Treasury bills. The lines that end below the dashed line have the same darker red, and the other lines and bars are a light red.*

__Stress-test wealth paths.__ Each line is the strategy's wealth on one synthetic market, and the lines spread apart over the year. The histogram at the right shows the wealth on the last day. The darker red paths end below the dashed line of $W_{0}$ invested in Treasury bills at the risk-free rate, and we count these markets as failures.

### Gates
A gate turns the $P$ values of one score into a pass or a fail. A strategy passes the stress test when it passes every gate. Gates test the outcomes in three ways:

* __The typical outcome:__ A gate can test the median of a score over the $P$ markets, such as the median of the Sharpe ratio $\mathrm{SR}_{1},\dots,\mathrm{SR}_{P}$, the median of the largest drawdown $D_{1},\dots,D_{P}$, or the median of the net present value $\operatorname{NPV}_{1},\dots,\operatorname{NPV}_{P}$. The median shows how the strategy does on a typical market. A gate can also compare the median wealth on the last day with that of a benchmark portfolio on the same markets.
* __How often the strategy fails:__ The failure rate is the share of the $P$ markets with $\operatorname{NPV}_{p}<0$, which the darker red paths in the figure show. A negative NPV means the strategy ended with less wealth than investing $W_{0}$ at the risk-free rate. The NPV moves $W_{p}(T)$ back to the start day, where it can be compared with $W_{0}$.
* __How much the strategy loses on the worst markets:__ Let the loss on market $p$ be $L_{p}=-\operatorname{NPV}_{p}$, how far the strategy ends below investing $W_{0}$ at the risk-free rate. The value at risk $\mathrm{VaR}_{\alpha}$ is the loss that only a share $1-\alpha$ of the $P$ markets exceed, for example 5% of the markets for $\alpha=0.95$. The conditional value at risk $\mathrm{CVaR}_{\alpha}$ is the average loss on the markets with $L_{p}\geq\mathrm{VaR}_{\alpha}$.

*Figure: A histogram of the loss against Treasury bills on the last day, L p equals minus NPV p, over the synthetic markets. A dashed vertical line marks a loss of 0, with gain to its left and loss to its right. A solid vertical line near the right end marks VaR alpha. A brace over the light red bars to its left reads: a share alpha of the markets, loss at most VaR alpha. A brace over the darker red bars to its right reads: the worst markets, a share 1 minus alpha. A red point on the axis, inside the darker red bars, marks CVaR alpha, the average loss on the worst markets.*

__Value at risk and conditional value at risk.__ Each bar counts the markets whose loss falls in its range, and the bars right of $0$ are the failures. The darker red bars hold the worst markets, the share $1-\alpha$ that loses more than $\mathrm{VaR}_{\alpha}$. The red point marks $\mathrm{CVaR}_{\alpha}$, the average loss on these markets.

Let's stress-test both strategies:

> __Example:__
>
> [▶ Stress-test weighting and picking rules on synthetic markets](../L15a/CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.ipynb). In this example, we stress-test the utility basket and BAB on 200 synthetic markets and plot the range of their wealth. We test both strategies with five gates and measure their losses on the worst markets. Then we test the utility basket again with the market hedge on.

__Today:__ We take a strategy from these tests to a paper account, and look back at the course.

___

## Company Profile: Berkshire Hathaway
[Berkshire Hathaway](https://www.berkshirehathaway.com/) is a holding company whose subsidiaries work in insurance, utilities and energy, freight rail, manufacturing, services, and retailing. Warren Buffett took control of the firm in 1965, when it was a struggling New England textile mill. Berkshire [announced](https://www.berkshirehathaway.com/news/dec0126.pdf) that Buffett died on December 1, 2026, at age 96.

Under Buffett, the market value of a Berkshire share had a compounded annual gain of 19.7% from 1965 to 2025, against 10.5% for the S&P 500 with dividends, as Berkshire's [2025 letter](https://www.berkshirehathaway.com/letters/2025ltr.pdf) reports.

> __What does the firm do?__
>
> * __Buying below value:__ A value investor buys a stock when its price sits below an estimate of the company's value. In his [2008 letter](https://www.berkshirehathaway.com/letters/2008ltr.pdf), Buffett recalled that Ben Graham taught him, "Price is what you pay; value is what you get." Of the market's fall that year, he wrote, "we enjoy such price declines if we have funds available to increase our positions."
> * __Selling options:__ In his [2002 letter](https://www.berkshirehathaway.com/letters/2002pdf.pdf), Buffett called derivatives "financial weapons of mass destruction." In his 2008 letter, written during the financial crisis, he added that derivatives "have dramatically increased the leverage and risks in our financial system." Yet by the end of 2008, Berkshire had sold 15- and 20-year European puts on four stock indices, for premiums of 4.9 billion USD.

__Explore further:__

* __Jobs and internships:__ Berkshire's [list of subsidiaries](https://www.berkshirehathaway.com/subs/sublinks.html) links to the companies it owns. One of them, the railroad BNSF, runs a [Summer Internship Program](https://jobs.bnsf.com/us/en/summer%20internship) for students from their sophomore year on, in departments such as accounting, corporate audit, network strategy, and technology.
* __Videos:__ In a December 1, 2026 CNBC segment, Becky Quick [looks back at Buffett's life](https://varnerlab.org/watch.html?v=vO7ed_rcWZ8). CNBC also posted the [full 2025 shareholder meeting](https://varnerlab.org/watch.html?v=j1vGFpd49wM), at which Buffett said he would ask the board to make Greg Abel the chief executive at the end of 2025. For fun, a [2016 Fox Business clip](https://varnerlab.org/watch.html?v=Ko31i0WZ6c0) shows Buffett and Bill Gates in the newspaper toss at the shareholder meeting.
* __Shareholder letters and the ten-year bet:__ Berkshire posts Buffett's [shareholder letters](https://www.berkshirehathaway.com/letters/letters.html) from 1977 to 2024. In 2007, Buffett bet that an S&P 500 index fund would beat five funds of hedge funds over ten years. His [2017 letter](https://www.berkshirehathaway.com/letters/2017ltr.pdf) reports an average annual gain of 8.5% for the index fund, and between 0.3% and 6.5% for the funds of hedge funds.
* __Research outside the firm:__ In [Buffett's Alpha](https://doi.org/10.2469/faj.v74.n4.3) (2018), Andrea Frazzini, David Kabiller, and Lasse Pedersen fit Berkshire's growth rate with a factor model, like the single index model from earlier in the course with other factors added. Berkshire's alpha, the part the factors do not explain, is no longer statistically different from zero once they add factors for low-beta stocks and for profitable, stable stocks. They call his performance "a reward for leveraging cheap, safe, high-quality stocks": Berkshire invested about 1.6 USD for each 1 USD of its own capital, partly with insurance premiums that it held until it paid the claims.

__Connection to today's lecture:__ Buffett traded like the value investors in the Farmer–Joshi market, who compare the share price with an estimate of value. He judged options the same way, and wrote of Berkshire's derivatives, "I believe each contract we own was mispriced at inception."

___

## Paper Testing a Strategy
A paper test is the third test a strategy faces. The backtest gave one historical outcome, and the stress test gave a range of outcomes on synthetic markets. Both tests assumed that every order fills in full at the next open.

Previously, we defined a paper account, which trades simulated money at real market prices. A paper test uses a paper account to see how the orders of a strategy fill:

> __Definition (paper test):__ A paper test runs a strategy in a paper account, one trading day at a time. The trading engine makes each decision from the latest prices, and the paper account fills the orders at real market prices.

Each day of a paper test starts with a run of the practicum's paper command, `run.jl paper`, after the open. The run reads the fills of the previous run's orders. Then the strategy's rules choose the day's orders from the closing prices through the day before and the price of each ticker's latest trade.

The run writes the day's limit orders to a __ticket__, a file that lists each order: the ticker, buy or sell, the quantity, and the limit price. We place the ticket's orders, with an AI assistant or from the terminal, and the paper account fills them during the day:

*Figure: One time axis with three trading days, day t minus 1, day t, and day t plus 1, each drawn as a bar from its open to its close, with day t drawn wider and a tick at 10:00 on day t and on day t plus 1. A box above day t reads: the paper command, at 10:00: 1. read the fills of the last run's orders, 2. run the strategy's rules on prices, 3. write limit orders at the mid price. An arrow runs from the box down to 10:00 on day t. A dashed gray arrow labeled closing prices runs from the close of day t minus 1 up to the box. A thick blue bar runs over day t from 10:00 to the close, labeled: the paper account fills each order at its limit price or better, in full, in part, or not at all. A dashed gray arc runs from the close of day t to 10:00 on day t plus 1, labeled: the next run starts by reading the fills.*

### Paper-Test Algorithm
__Initialize__: Given a strategy, the closing prices of the tickers $i=1,2,\dots,N$ in the practicum's data, and a paper account with no positions and no open orders. Each order gets a tag, a label such as `prac-20261203-02` that the paper account stores with the order.

For each trading day $t$ of the paper test __do__:

1. __Read the fills:__ After the first day, look up the orders of the last ticket in the paper account by their tags, and record the shares that each order filled. Cancel any of these orders that is still open. Set $n_{i}$ to the shares of ticker $i$ that the paper account holds.
2. __Update the prices:__ Download from Alpaca the closing prices that the practicum's data lacks, through the close of day $t-1$. Then read the price of each ticker's latest trade on day $t$.
3. __Decide:__ Run the strategy's rules on these prices, with the latest trade as the price of day $t$. The rules give the order $\Delta n_{i}$ of each ticker in whole shares, and any option orders. A positive $\Delta n_{i}$ buys, and a negative $\Delta n_{i}$ sells. Alpaca sells a call only when the account holds the shares that the call covers. Until those shares fill, the call waits for a later run.
4. __Price:__ Read the latest bid $b_{i}$ and ask $a_{i}$ of each ticker (USD/share), and compute the mid price $m_{i}=\frac{1}{2}\left(b_{i}+a_{i}\right)$. The limit price of each share order is $m_{i}$ rounded to USD 0.01. An option order's limit price is the option's mid price, or the net of the two mid prices for a vertical spread.
5. __Write and place:__ Write the orders to the day's ticket, so that the next run can read their fills. Place each order as a limit order for the day, with its tag, after we approve the order.

__Output__: The tickets, their fills, and the shares $n_{i}$ held on each day, which match the paper account's positions.

### What the Paper Test Shows
The paper test shows what the backtest and the stress test cannot. In a paper account, a limit order fills only at its limit price or better, and it can fill for part of its shares or not at all.

A filled order's price can also differ from the next open, because the order fills against the quotes during the day. The fund's holdings must follow the paper account's records, not the orders we sent. For this reason, each run reads the fills before the engine's next decision.

> __Safety checks:__ The practicum runs these checks before any order goes out:
> * __Paper endpoint only:__ The credentials file, `apidata.toml` in the `.alpaca` folder of your home folder, holds the key and secret of your paper account. The file must use the paper endpoint, so no order reaches a live account. The run also refuses a credentials file inside the practicum folder, so that the key and secret are never handed in.
> * __A fresh account on the first run:__ The first run stops unless the account has no positions, no open orders, and equity of at least USD 99,000.
> * __Each order needs our approval:__ The AI assistant asks before it places each order, and the terminal asks `y` or `n` for each order.

Let's run the practicum's paper test:

> __Example:__
>
> [▶ Run the practicum's paper test](paper-test/README.md). In this example, we run the practicum's paper test for an Expert-track fund that holds SPY, SMCI, INTC, and TLT. The first run buys the shares. After the shares fill, the second run puts a collar on the SMCI and the INTC shares: a put bought below the price and a call sold above it.

The practicum ends with the same step: a paper test of one of your own funds, with the same commands.

___

## The End of the Beginning
Let's close the course with some reflection on the tools we built. We started with cash flows and bonds, then modeled growth rates and built portfolios and options, and finally built synthetic markets and tested strategies on them. Like a great story we had a __beginning, a middle, and an end__:

* __The beginning:__ We followed money through the economy and the Federal Reserve, and valued future cash flows by their net present value. We priced Treasury bills, notes, and bonds by discounting their cash flows. Then we measured how a bond's price moves with interest rates, using its yield, duration, and convexity, and read the yield curve.
* __The middle:__ We found the stylized facts of share-price growth rates, and modeled share prices with lattices and geometric Brownian motion. We built portfolios that minimize variance or maximize a utility, using the single-index model and updating it as new data arrived. We priced European and American options with Black–Scholes–Merton, binomial trees, and Monte Carlo, and combined options into covered calls, collars, and other composite contracts.
* __The end:__ We built markets from their traders, in the minority game, the Farmer–Joshi market, and Wolfram markets, and saw how a crash can emerge from the traders' rules. We built synthetic markets of many stocks with jump hidden Markov models and a sector factor model. Then we tested trading strategies three ways: a backtest on past prices, a stress test on synthetic markets, and a paper test at live market prices.

The [key results slides](slides/CHEME-5660-L15b-Key-Results-Slides-Fall-2026.pdf) list the key results and algorithms of the three parts.

### But Is The End Really the End?
Like training and backtesting, we can never know the future. We can only build tools to help us make better decisions. The course built a foundation, and we can continue to build on it.

> In November 1942, Winston Churchill [said](https://winstonchurchill.org/resources/speeches/1941-1945-war-leader/the-bright-gleam-of-victory/) to the House of Commons, after the Allies' first victory in North Africa:
> "Now this is not the end. It is not even the beginning of the end. But it is, perhaps, the end of the beginning."

The same is true of this course. While it seems like we did a lot, we only built the foundation. We really need another semester!

Many students have asked about next steps. Here are a few suggestions:

* __Start a company:__ You could always form an AI-quant startup that builds on the tools from this course. Cornell's student accelerator, [eLab](https://www.elabstartup.com/), gives course credit for building a startup and takes no equity. The [Ezra Startup Stipend](https://eship.cornell.edu/item/beck-fellows/) pays continuing students up to USD 6,000 for a summer spent on their startup, and its applications close on February 12, 2027.
* __Independent projects:__ Sign up for CHEME-4900/5999 to take on a research project of your own, for independent study credit! I have a few ideas for projects that build on this course, and I would be happy to discuss them with you. But perhaps you have many more ideas of your own!
* __Other courses:__ Look for courses in computational finance, machine learning, or complex systems that build on this course, such as the [ORIE Spring 2027 course offerings](https://classes.cornell.edu/browse/roster/SP27/subject/ORIE) and [CHEME 5820](https://classes.cornell.edu/browse/roster/SP27/class/CHEME/5820), Machine Learning and Artificial Intelligence Methods for Engineers, in Spring 2027!

Finally, on behalf of the entire teaching team, and myself, thank you for being part of this journey. I hope you found the course engaging and thought-provoking.

Keep exploring, stay curious, and continue learning! And as always, happy trading!

___

## Summary
We paper-tested a strategy and reviewed the course in three parts.

> __Key Takeaways:__
>
> * __A paper test runs a strategy at real market prices with simulated money:__ We ran the practicum's paper test one trading day at a time. Each day began by checking which earlier orders filled. Then the strategy's rules used the latest prices to set that day's limit orders.
> * __Orders fill differently in a paper account than in a backtest:__ The backtest and the stress test assumed that every order filled in full at the next day's opening price. In the paper account, a limit order filled only at its limit price or better, and it could fill for part of its shares or not at all. For this reason, the strategy's next decision started from the shares that the account held.
> * __The course built its tools in three parts:__ At the beginning, we valued cash flows and bonds. In the middle, we modeled growth rates, built portfolios, and priced options. At the end, we built synthetic markets and tested strategies on them with a backtest, a stress test, and a paper test.

The tools of this course are a foundation for research. This lecture is not the end, but perhaps the end of the beginning.

___
