# Example: The Practicum's Advanced Track
In this example, we work through the practicum's Advanced track with two example funds, using the same commands that you will run for your own funds. Both funds bet against beta, run the wheel on KMI, and hold USDG. Fund A updates its estimates every trading day, and fund B uses the fixed estimates.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Complete the code:__ Replace each error line of `src/Advanced.jl` with the code that its TODO comment gives, and say what each of the nine functions computes.
> * __Compare the two funds:__ Run the backtest, the stress test, and the report, and compare a fund that updates its estimates with the same fund on the fixed estimates.
> * __Paper-test fund A:__ Run the paper command, place the orders of the first ticket, and follow the wheel on KMI from one ticket to the next.

Let's get started!

___

## Setup and Prerequisites
In this example, we run the paper test in the instructor's paper account. The first paper run of your practicum needs an account with no positions and no open orders. Do __not__ place the orders of this example using your practicum account! Instead, create a new paper account if you want to play around with the Alpaca tools (Alpaca allows up to three paper accounts).

This `advanced-track` folder holds a copy of the practicum's code, its data, and its Alpaca server. However, two files differ from the practicum:

* The [src/Advanced.jl](src/Advanced.jl) file holds the nine functions of the Advanced track, with every TODO completed.
* The [config/funds.toml](config/funds.toml) file holds the two funds of this example, and its `deploy` line sends fund A to the paper test.

The `TRACK.txt` file holds `advanced`, so the commands load `src/Advanced.jl`. On the Advanced track, a fund splits its equity into **sleeves**: an equity sleeve of stocks, an options sleeve, and a fixed income sleeve of bonds, bills, or USDG. The Advanced track adds three choices to the Standard menu: betting against beta, the wheel, and updated estimates.

Both example funds hold 40% of their equity in a betting against beta sleeve and 40% in USDG, a stablecoin that earns a reward of 7% a year. The other 20% is the cash that secures the puts of the wheel on KMI.

* __What is betting against beta?__ The sleeve buys a basket of stocks with a low β and sells short a basket of stocks with a high β. The fund sizes the two sides so that their market sensitivities cancel: the long side times its β equals the short side times its β.

  Because the market sensitivities cancel, a move of the market barely moves the sleeve. The sleeve gains when the low-β stocks earn more than their β predicts, compared with the high-β stocks.
* __What is the wheel?__ The wheel sells a cash-secured put on KMI. If the put is assigned, the fund buys 100 KMI shares at the strike for each contract, and then sells a covered call on those shares each week. When a call takes the shares away, the wheel sells a put again.
* __What are updated estimates?__ The fixed estimates are the α, β, and residual risk σ_ε of each stock in the single-index model, fitted on 2016 to 2024. With updated estimates, each test adds each new trading day to that fit, and the weight of a past day halves every 63 trading days.

  A stock whose β has changed since 2024 can then move from one basket to the other.

The two baskets pick from 22 stocks: in each of the 11 sectors, the stock with the lowest β and the stock with the highest β in `data/estimates.csv`, among the stocks that Alpaca marks shortable and easy to borrow, other than KMI. An empty `tickers` list would pick from all 490 such stocks and put about 150 orders on the first paper ticket.

The wheel goes on KMI, which lists options that expire each week. KMI closed at USD 31.08 on November 24, 2026, so one contract on 100 shares needs about USD 3,000 of cash to secure it.

We write each fund as a table in [config/funds.toml](config/funds.toml). Here is fund A, with a comment on each line:

```toml
[fund_a]
design = "menu"                  # the fund picks its sleeves from the menu
equity = "betting_against_beta"  # a long basket of low-β stocks and a short basket of high-β stocks
equity_weight = 0.40             # 40% of the fund's money in the equity sleeve, long side plus short side
# the 22 stocks that the two baskets pick from
tickers = ["VZ", "TTD", "DPZ", "CVNA", "CPB", "EL", "EXE", "APA", "CBOE", "COIN", "JNJ",
           "ALGN", "NOC", "BLDR", "GEN", "APP", "NEM", "FCX", "PSA", "CBRE", "ED", "AES"]
estimates = "updated"            # the tests update the estimates every trading day
options = "wheel"                # sell a put; after an assignment, sell calls on the shares; then sell a put again
option_tickers = ["KMI"]         # KMI lists weekly options, which the wheel needs in the paper test
moneyness = 0.05                 # each put strike 5% below the price of the stock, each call strike 5% above it
days_to_expiration = 7           # each option expires about 7 days after the fund sells it
fixed_income = "USDG"            # a stablecoin that earns a reward
fixed_income_weight = 0.40       # 40% of the fund's money in USDG
leverage = 1.0                   # the fund does not borrow to buy stock
```

Fund B has the same lines, except `estimates = "fixed"`. The comments in [config/funds.toml](config/funds.toml) give the allowed values of each setting. The example lines at the bottom of the file show the other choices of the menu: minimum variance, the utility basket, covered calls, cash-secured puts, protective puts, vertical spreads, SGOV, TLT, and leverage.

The `moneyness` setting follows the practicum's convention, which differs from the lectures' convention:

* __The practicum:__ The `moneyness` setting is how far the strike sits from the price, as a fraction of the price. Fund A's `moneyness = 0.05` puts each put's strike 5% below the price of KMI, and each call's strike 5% above it.
* __The lectures:__ Moneyness is the ratio K/S of the strike K to the price S. A call has K/S = 1 + `moneyness`, and a put has K/S = 1 − `moneyness`, so the wheel's puts have K/S = 0.95 and its calls have K/S = 1.05.

[The course FAQ](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/faq/questions/practicum-moneyness.html) shows how to convert between the two conventions.

Run commands from a terminal in the root of the `advanced-track` folder. The first time, install the packages of the practicum:

```sh
julia --project=. --startup-file=no -e "using Pkg; Pkg.instantiate()"
```

___

## Task 1: Complete the Code
In this task, we complete the nine functions of [src/Advanced.jl](src/Advanced.jl). The first six are the functions of the Standard track, and the last three are the functions of the three choices that only the Advanced track offers.

| Function | What it computes | The fund setting that calls it |
|:--|:--|:--|
| `minimum_variance_weights(...)` | the weights of the minimum variance basket | `equity = "minimum_variance"` |
| `utility_weights(...)` | the weights of the utility basket | `equity = "utility_basket"` |
| `covered_call_order(...)` | the contracts and the strike of a covered call | `options = "covered_calls"`, and the wheel's calls in funds A and B |
| `cash_secured_put_order(...)` | the contracts and the strike of a cash-secured put | `options = "cash_secured_puts"`, and the wheel's puts in funds A and B |
| `protective_put_order(...)` | the contracts and the strike of a protective put | `options = "protective_puts"` |
| `vertical_spread_order(...)` | the kind and the two strikes of a vertical spread | `options = "vertical_spreads"` |
| `ewls_update(...)` | the six sums of the regression of one stock, after one more day | `estimates = "updated"`, in fund A |
| `bab_weights(...)` | the weights of the low-β and the high-β baskets | `equity = "betting_against_beta"`, in funds A and B |
| `wheel_next(...)` | the next stage of the wheel | `options = "wheel"`, in funds A and B |

In the practicum's copy of `src/Advanced.jl`, each function holds TODO comments, and each TODO comment gives the exact code that completes it. For example, the practicum's `bab_weights(...)` function holds this TODO:

```julia
        # TODO 1: Set the rank of the stock at position r of the sorted list to r.
        # Replace the error line below with this line:
        #     z[order[r]] = r;
        error("Complete bab_weights: set the rank of the stock at position r of the sorted list to r.");
```

In this example, each TODO is completed in short steps, one operation per line, with a comment on each step. The steps give the same result as the practicum's line:

```julia
        # TODO 1: Set the rank of the stock at position r of the sorted list to r.
        stock = order[r];                           # the position in β of the stock with rank r
        z[stock] = r;                               # give that stock the rank r
```

The `sortperm(β)` call lists the stocks from the lowest β to the highest, so the stock at position `r` of that list gets rank `r`. The other 31 TODOs of the file are completed the same way.

The two example funds call five of the nine functions:

* __Betting against beta:__ The `bab_weights(...)` function ranks the stocks by β. The stocks below the middle rank go to the low-β basket, and the stocks above it go to the high-β basket. Each stock weighs in proportion to its distance from the middle rank, and the weights of each basket add to `1.0`.
* __The updated estimates:__ The `ewls_update(...)` function multiplies each of the six sums of a stock's regression by δ, the weight that a day keeps after one more day, and adds the new day's term. With δ = `2^(-1/63)`, about `0.989`, a day keeps half its weight after 63 trading days. Fund A calls this function every trading day, and fund B never calls it.
* __The wheel:__ The `wheel_next(...)` function moves the wheel from one stage to the next: `"sell put"`, `"hold put"`, `"sell call"`, and `"hold call"`. The wheel sizes each put with `cash_secured_put_order(...)` and each call with `covered_call_order(...)`.

If a function still holds an error line, each command that calls the function stops with the message of that line. In the practicum, the checker, `julia --project=. --startup-file=no check_submission.jl`, also tests each of the nine functions on fixed inputs.

___

## Task 2: Backtest and Stress-Test the Two Funds
In this task, we compare fund A, which updates its estimates every trading day, with fund B, which uses the fixed estimates. The two funds differ in one line of [config/funds.toml](config/funds.toml): fund A sets `estimates = "updated"`, and fund B sets `estimates = "fixed"`.

The betting against beta sleeve reads only the β of each stock. The wheel and USDG read no estimates, so the two funds trade them the same way. Each fund trades its sleeves on different days:

* __The baskets and USDG:__ On a pick day, the fund ranks the 22 stocks by β and trades both baskets and its USDG back to their weights. The pick days are the first trading day, each day the market turns from rising to falling or back (judged from the SPY closes), and the day 21 trading days after the last pick.
* __The wheel:__ On every trading day, the wheel moves to its next stage. It sells a put or a call only when no KMI option is open.

The long side and the short side of the sleeve add up to 40% of the equity. On January 2, 2025, the long side held about USD 32,800 and the short side about USD 7,200. The short basket's β was about four and a half times the long basket's β, so the short side was that much smaller.

### How the Tests Price and Settle the Options
Each test computes the price of every option from the closing prices of its stock, and settles each option at the close on its expiration date:

* __The price:__ The test prices each call with the Black–Scholes formula, and each put as an American put with the Leisen–Reimer binomial tree. Both use the stock's realized volatility over the last 63 trading days and the 3-month T-bill rate.
* __The fill:__ The fund receives the model price less 3%, or less USD 0.01 per share when 3% is smaller, and never less than zero. A weekly KMI option with a strike 5% from the price is often worth less than a cent a share. Over the backtest, all 6 of the wheel's puts and 55 of its 93 calls brought in nothing.
* __The expiration:__ An option out of the money expires worthless. A put in the money is assigned: the fund buys 100 shares at the strike for each contract. A call in the money is called away: the fund sells 100 shares at the strike for each contract.

The two tests trade on different closing prices:

* __The backtest:__ Each fund trades on the real closes from January 2, 2025, to November 24, 2026. Fund A's estimates start from the fixed estimates and add each day after December 31, 2024.
* __The stress test:__ Each fund trades on 200 paths, each a synthetic market of 252 trading days that starts at the closes of November 24, 2026. The general factor model draws the closes of every ticker on each path. Fund A's estimates add the real days through November 24, 2026, and then each synthetic day of the path.

USDG earns its reward each day in both tests. In the stress test, USDG can also lose its USD 1.00 peg: each path has a 2% chance that the price of USDG drops to USD 0.88 for 5 trading days.

Run the backtest, the stress test, and the report:

```sh
julia --project=. --startup-file=no run.jl backtest
julia --project=. --startup-file=no run.jl stress
julia --project=. --startup-file=no run.jl report
```

Open `results/FundReport.html` in a web browser, and compare the two funds. The report gives each fund's net present value (NPV): its wealth discounted at the T-bill rate, less the starting capital of USD 100,000.

* __The baskets:__ By April 2026, fund A's long basket held AES and APA in place of GEN and NEM, which fund B's long basket kept. On November 24, 2026, the updated β of APA was −0.32, against 1.67 in the fixed estimates, and the updated β of NEM was 1.35, against 0.39.
* __Wealth:__ In the **Backtest** section, fund A ends with USD 126,055 and an NPV of USD 17,079, and fund B ends with USD 124,654 and an NPV of USD 15,777. In the **Stress test** section, the median NPV across the paths is USD −931 for fund A and USD −3,231 for fund B.
* __Trading and risk:__ Fund A trades more, because its baskets change as the estimates move: its turnover is 1.20, against 0.81 for fund B. In the **Stress test** section, the median Sharpe ratio is −0.17 for fund A and −0.54 for fund B, and the CVaR of the loss is 14.0% of the starting capital for fund A and 15.0% for fund B.
* __The wheel:__ The wheel trades the same way in both funds. Over the backtest, it sold 99 KMI options for USD 586 in all, as the **Option trades** section reports. Of those options, 95 expired worthless, 2 puts were assigned, and 1 call took the 700 shares away.

Fund A passes three of the five gates of the stress test, and fund B passes two. Both funds fail the Sharpe gate and the failure-rate gate, the share of the paths that end below cash that earns the T-bill rate: 57.5% of the paths for fund A and 68.5% for fund B.

The fourth gate compares each fund's median terminal wealth with that of a comparison fund. For a fund with updated estimates, the comparison fund is the same fund on the fixed estimates, which is fund B here, so fund A passes: USD 103,297 against USD 100,899. Fund B's comparison fund is the 60/40 benchmark, and fund B fails: USD 100,899 against USD 106,414.

Both funds end near the T-bill benchmark in the stress test, for three reasons:

* The sleeve's market sensitivities cancel, so each fund gives up the market's growth.
* The stress test moves the α of each stock toward the average α, so both baskets earn about what their β predicts, and the sleeve earns little.
* On the first day of the backtest, about USD 34,000 of each fund is cash, which earns no interest in the tests.

The backtest did better, because some stocks moved a long way in the sleeve's favor. TTD fell from USD 118 to USD 14 and COIN from USD 257 to USD 102 while both funds held them short.

___

## Task 3: Paper-Test Fund A
In this task, we run the paper command for fund A, place the orders of the first ticket, and follow the wheel on the later tickets. A **run** is one time that we type the practicum's paper command, `julia --project=. --startup-file=no run.jl paper`, in the terminal.

The paper command reads the credentials file that [PAPER-TRADING.md](PAPER-TRADING.md) sets up, `apidata.toml` in the `.alpaca` folder of your home folder. Run it on a trading day after 10:00 AM ET, because right after the 9:30 AM ET open, some stocks have not traded yet.

### Place the First Ticket
Run the paper command once:

```sh
julia --project=. --startup-file=no run.jl paper
```

The first time this command runs in a practicum folder, it checks that the paper account holds no shares or options, has no open orders, and has equity of at least USD 99,000. The practicum starts the fund with USD 100,000 in cash and no shares, as in the backtest, and it counts every share in the account as the fund's. Later runs find the record of the first run in `logs/paper/books.csv` and skip this check.

* Each run writes the fund's orders to a **ticket**. A ticket is a Markdown file, named `logs/paper/ticket-YYYY-MM-DD.md` after the date of the run, that holds one section for each order: the ticker, buy or sell, the quantity, and the limit price.
* Each order has a limit price at the mid of the latest bid and ask, because the line `order_type = "limit"` at the top of [config/funds.toml](config/funds.toml) makes each order a limit order.
* Each order has a **tag**, a label such as `prac-20261208-02` (the date of the run and the order's number), which the paper account stores as the order's `client_order_id`. The next run finds the fills of each order by its tag.

The first day is a pick day, so the first ticket holds an order for every sleeve:

* __The baskets:__ The ticket buys the low-β stocks and sells short the high-β stocks. A short sale is a sell order for a stock that the account does not hold. Each quantity is rounded down to whole shares, and an order that rounds to `0` is left out.
* __USDG:__ The ticket buys USDG with the `USDG/USD` order, at a limit price of USD 1.00. The order stays open until it fills or you cancel it.
* __The wheel:__ The ticket sells cash-secured puts on KMI, as many contracts as the 20% option budget secures. A cash-secured put needs only cash, so the puts are on the first ticket.

#### Version 1: Place the Orders with an AI Assistant
Open a terminal in the `advanced-track` folder, and start an AI assistant. The `alpaca` server, in the `alpaca-mcp/` folder, gives the assistant the tools that place orders in the paper account.

* __Claude Code:__ Run `claude`. When Claude Code asks whether to use the `alpaca` server, choose __Use this MCP server__.
* __Codex:__ Run `codex`. When Codex asks whether to trust the `advanced-track` folder, answer yes, so that Codex reads the settings of the `alpaca` server.

Then type the request that `run.jl paper` printed, which names the ticket:

```text
Place the orders in logs/paper/ticket-YYYY-MM-DD.md.
```

The assistant uses one tool for each kind of order. Approve each call after you check that its arguments match the ticket:

* __Stocks:__ The `submit_order` tool places each buy and each short sale.
* __USDG:__ The `submit_crypto_order` tool places the `USDG/USD` order.
* __The puts:__ The `submit_option_order` tool places the order that sells the KMI puts, and its leg names the contract. A contract symbol such as `KMI261218P00029000` reads: the stock KMI, the expiration 2026-12-18, `P` for a put, and the strike of USD 29.000 in thousandths of a dollar. The `position_intent` of the leg is `sell_to_open`, because the fund sells a put that opens a new position.

#### Version 2: Place the Orders from the Terminal
This way needs no AI assistant. In place of `run.jl paper`, run `run.jl paper --send`, which writes the ticket and asks `y` or `n` before it sends each order:

```sh
julia --project=. --startup-file=no run.jl paper --send
```

Use either Version 1 or Version 2 to place the orders of a ticket, not both. If you run `run.jl paper` and then `run.jl paper --send`, the second command is a new run. Each new run cancels the orders of the earlier tickets that have not filled.

#### Cancel or Change an Order
A stock or option order that has not filled waits at Alpaca until the 4:00 PM ET close. The practicum's `run.jl orders` command lists, cancels, or changes the open orders of the paper account:

```sh
julia --project=. --startup-file=no run.jl orders list
julia --project=. --startup-file=no run.jl orders cancel prac-20261208-02
julia --project=. --startup-file=no run.jl orders price prac-20261208-02 25.90
julia --project=. --startup-file=no run.jl orders market prac-20261208-02
```

The first command lists the open orders with their tags. The other three cancel order `prac-20261208-02`, change its limit price to USD 25.90, or cancel it and send its unfilled quantity as a market order. Each of the three asks `y` or `n` before it changes the order.

A new price or a market order makes a new order with a new tag, such as `prac-20261208-02-1`. The next run counts the fill of the new order as part of its ticket order.

If a stock order has not filled, switch it to a market order before the 4:00 PM ET close, because the fund trades its baskets and USDG only on pick days.

### Follow the Wheel
Each put expires on the listed expiration nearest to 7 days after the fund sells it, usually a Friday. Run the paper command on a trading day after that expiration:

```sh
julia --project=. --startup-file=no run.jl paper
```

The run reads the account's positions and moves the wheel to its next stage with `wheel_next(...)`. The paper command keeps the stage in `logs/paper/state.toml`, under `wheel_stage`, so that the next run starts from it:

* __The put expired worthless:__ The stage goes back to `"sell put"`, and the ticket sells a new put.
* __The put was assigned:__ The account holds 100 KMI shares for each contract, and the stage moves to `"sell call"`. The ticket sells one call for each 100 shares, with a strike at least 5% above the price of KMI.
* __An option is still open:__ The stage stays at `"hold put"` or `"hold call"`, and the ticket has no KMI order.

On a day that is not a pick day, the ticket holds only the wheel's order, or no order at all.

For your own fund, run the paper command on at least five trading days, as your track's handout says. Each run reads the fills of the earlier tickets, and the report command, `julia --project=. --startup-file=no run.jl report`, shows them in the **Paper test** section.

___

## Summary
In this example, we work through the practicum's Advanced track for two funds that bet against beta, run the wheel on KMI, and hold USDG. Fund A updates its estimates every trading day, and fund B uses the fixed estimates.

> __Key Takeaways:__
>
> * __Each TODO gives its code:__ Completing `src/Advanced.jl` means replacing each error line with the code that its TODO comment gives. The example funds call `bab_weights(...)`, `ewls_update(...)`, `wheel_next(...)`, `cash_secured_put_order(...)`, and `covered_call_order(...)`.
> * __Updated estimates move the baskets:__ By April 2026, fund A's updated β had moved AES and APA into its long basket, in place of GEN and NEM. Fund A ended with more wealth than fund B in both tests. Neither fund passes all five gates of the stress test, because a sleeve whose market sensitivities cancel gives up the market's growth.
> * __The first ticket holds every sleeve:__ It buys the low-β basket, sells short the high-β basket, buys USDG, and sells the KMI puts. The later tickets move the wheel from one stage to the next.

___

## The Code
* The [src/Advanced.jl](src/Advanced.jl) file holds the nine functions of the Advanced track, with every TODO completed.
* The [config/funds.toml](config/funds.toml) file holds the two funds, with a comment on each setting.
* The other files are the practicum's code, data, and Alpaca server, as the practicum ships them.

___

## Disclaimer and Risks
__This content is offered solely for training and informational purposes__. No offer or solicitation to buy or sell securities or derivative products or any investment or trading advice or strategy is made, given, or endorsed by the teaching team.

__Trading involves risk__. Carefully review your financial situation before investing in securities, futures contracts, options, or commodity interests. Past performance, whether actual or indicated by historical tests of strategies, is no guarantee of future performance or success.

Trading is generally inappropriate for someone with limited resources, investment or trading experience, or a low-risk tolerance. Only risk capital that is not required for living expenses should be used.

__You are fully responsible for any investment or trading decisions you make__. Such decisions should be based solely on evaluating your financial circumstances, investment or trading objectives, risk tolerance, and liquidity needs.
