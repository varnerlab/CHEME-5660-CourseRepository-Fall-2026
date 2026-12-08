# Example: The Practicum's Standard Track
In this example, we work through the practicum's Standard track with two example funds, using the same commands that you will run for your own funds. Both funds hold a basket of stocks and SGOV, and fund A also sells covered calls on APH and FTV.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Complete the code:__ Replace each error line of `src/Standard.jl` with the code that its TODO comment gives, and say what each of the six functions computes.
> * __Compare the two funds:__ Run the backtest, the stress test, and the report, and compare a fund that sells covered calls with the same fund without them.
> * __Paper-test fund A:__ Run the paper command, place the orders that buy the shares, and then place the orders that sell the covered calls.

Let's get started!

___

## Setup and Prerequisites
In this example, we run the paper test in the instructor's paper account. The first paper run of your practicum needs an account with no positions and no open orders. Do __not__ place the orders of this example using your practicum account! Instead, create a new paper account if you want to play around with the Alpaca tools (Alpaca allows up to three paper accounts).

This `standard-track` folder holds a copy of the practicum's code, its data, and its Alpaca server. However, two files differ from the practicum:

* The [src/Standard.jl](src/Standard.jl) file holds the six functions of the Standard track, with every TODO completed.
* The [config/funds.toml](config/funds.toml) file holds the two funds of this example, and its `deploy` line sends fund A to the paper test.

The `TRACK.txt` file holds `standard`, as in the practicum. On the Standard track, a fund splits its equity into **sleeves**: an equity sleeve of stocks, an options sleeve, and a fixed income sleeve of bonds, bills, or USDG.

Both example funds hold 40% of their equity in a utility basket of stocks and 40% in SGOV, a fund of short-term Treasury bills. Fund A spends the other 20% on APH and FTV shares and sells covered calls on them, and fund B holds the other 20% in cash.

* __What is a covered call?__ A covered call is a call that the fund sells on shares that it holds, one call for each 100 shares. The fund keeps the premium of the call. If the stock closes above the strike at expiration, the fund sells the 100 shares at the strike, so the call caps the gain above the strike.

  Fund A sells calls on APH and FTV, the two stocks from different sectors that move most closely with SPY (the highest R² against SPY over 2016 to 2024) among the stocks that closed below USD 80 on November 24, 2026.

  The low price matters, because one contract covers 100 shares. At a price below USD 80, the USD 10,000 that fund A spends on each stock at the start buys at least 100 shares.

We write each fund as a table in [config/funds.toml](config/funds.toml). Fund A is the practicum's own fund A. Here it is, with a comment on each line:

```toml
[fund_a]
design = "menu"                  # the fund picks its sleeves from the menu
equity = "utility_basket"        # the stocks with the highest preference weights in each sector
equity_weight = 0.40             # 40% of the fund's money in the equity sleeve
tickers = []                     # the basket picks from every stock in data/universe.csv
basket_per_sector = 3            # 3 stocks from each sector
estimates = "fixed"              # the estimates fitted on 2016 to 2024
options = "covered_calls"        # buy shares in lots of 100, and sell 1 call for each 100 shares
option_tickers = ["APH", "FTV"]  # the fund buys 100-share lots of these stocks and sells calls on them
moneyness = 0.05                 # each strike 5% above the price of the stock
days_to_expiration = 30          # each call expires about 30 days after the fund sells it
fixed_income = "SGOV"            # a fund of short-term Treasury bills
fixed_income_weight = 0.40       # 40% of the fund's money in SGOV
leverage = 1.0                   # the fund does not borrow to buy stock
```

Fund B has the same lines, except `options = "none"` and `option_tickers = []`. The comments in [config/funds.toml](config/funds.toml) give the allowed values of each setting. The example lines at the bottom of the file show the other choices of the Standard menu: minimum variance, cash-secured puts, protective puts, vertical spreads, TLT, USDG, and leverage.

The `moneyness` setting follows the practicum's convention, which differs from the lectures' convention:

* __The practicum:__ The `moneyness` setting is how far the strike sits from the price, as a fraction of the price. Fund A's `moneyness = 0.05` puts each call's strike 5% above the price of the stock.
* __The lectures:__ Moneyness is the ratio K/S of the strike K to the price S. A call has K/S = 1 + `moneyness`, and a put has K/S = 1 − `moneyness`, so fund A's calls have K/S = 1.05.

[The course FAQ](https://varnerlab.org/CHEME-5660-CourseRepository-Fall-2026/dev/faq/questions/practicum-moneyness.html) shows how to convert between the two conventions.

Run commands from a terminal in the root of the `standard-track` folder. The first time, install the packages of the practicum:

```sh
julia --project=. --startup-file=no -e "using Pkg; Pkg.instantiate()"
```

___

## Task 1: Complete the Code
In this task, we complete the six functions of [src/Standard.jl](src/Standard.jl). The backtest, the stress test, and the paper test call these functions to weight the equity sleeve and to build the option orders.

| Function | What it computes | The fund setting that calls it |
|:--|:--|:--|
| `minimum_variance_weights(...)` | the weights of the minimum variance basket | `equity = "minimum_variance"` |
| `utility_weights(...)` | the weights of the utility basket | `equity = "utility_basket"`, in funds A and B |
| `covered_call_order(...)` | the contracts and the strike of a covered call | `options = "covered_calls"`, in fund A |
| `cash_secured_put_order(...)` | the contracts and the strike of a cash-secured put | `options = "cash_secured_puts"` |
| `protective_put_order(...)` | the contracts and the strike of a protective put | `options = "protective_puts"` |
| `vertical_spread_order(...)` | the kind and the two strikes of a vertical spread | `options = "vertical_spreads"` |

In the practicum's copy of `src/Standard.jl`, each function holds TODO comments, and each TODO comment gives the exact code that completes it. For example, the practicum's `covered_call_order(...)` function holds this TODO:

```julia
    # TODO 1: Count the whole groups of 100 shares.
    # Replace the error line below with this line:
    #     contracts = Int(floor(shares / 100.0));
    contracts = error("Complete covered_call_order: count the whole groups of 100 shares.");
```

In this example, each TODO is completed in short steps, one operation per line, with a comment on each step. The steps give the same result as the practicum's line:

```julia
    # TODO 1: Count the whole groups of 100 shares.
    groups = shares / 100.0;                        # the groups of 100 shares, such as 2.5 for 250 shares
    whole_groups = floor(groups);                   # round down to a whole number, such as 2.0
    contracts = Int(whole_groups);                  # the same number as an integer, such as 2
```

The steps count the contracts of the covered call. One contract covers 100 shares, so 250 shares give 2 contracts. The other 18 TODOs of the file are completed the same way.

The two example funds call two of the six functions:

* __The utility basket:__ The `utility_weights(...)` function weights the stocks of the basket. It keeps the positive part of each stock's preference weight, a number between −1 and 1, and divides each positive part by their sum. A stock with a negative preference weight gets a weight of zero.
* __The covered calls:__ The `covered_call_order(...)` function sells one contract for each 100 shares that the fund holds. The strike is the first listed strike at or above 105% of the price of the stock, because the `moneyness` setting of fund A is `0.05`.

If a function still holds an error line, each command that calls the function stops with the message of that line. In the practicum, the checker, `julia --project=. --startup-file=no check_submission.jl`, also tests each of the six functions on fixed inputs.

___

## Task 2: Backtest and Stress-Test the Two Funds
In this task, we compare fund A, which sells covered calls on APH and FTV, with fund B, which holds that 20% of its equity in cash. The two funds differ in one line of [config/funds.toml](config/funds.toml): fund A sets `options = "covered_calls"`, and fund B sets `options = "none"`.

The backtest and the stress test trade each fund once for each trading day. The fund trades its sleeves on different days:

* __The basket and SGOV:__ On a pick day, the fund trades its basket and its SGOV back to their weights. The pick days are the first trading day, each day the market turns from rising to falling or back (judged from the SPY closes), and the day 21 trading days after the last pick.
* __The covered calls:__ On every trading day, fund A sells a call on APH and on FTV, unless the stock already has an open call. The fund buys the shares in lots of 100, with 20% of its equity split equally between the two stocks. When a call is called away, the fund buys the lot back on the same day and sells a new call.

Fund B holds no APH or FTV lots, so 20% of its equity stays in cash, which earns no interest in the tests.

### How the Tests Price and Settle the Calls
Each test computes the price of every call from the closing prices of its stock, and settles each call at the close on its expiration date:

* __The price:__ The test prices each call with the Black–Scholes formula, from the stock's realized volatility over the last 63 trading days and the 3-month T-bill rate.
* __The fill:__ The fund receives the model price less 3% for each call that it sells.
* __The expiration:__ A call out of the money expires worthless. A call in the money is called away: the fund sells 100 shares at the strike for each contract.

The two tests trade on different closing prices:

* __The backtest:__ Each fund trades on the real closes from January 2, 2025, to November 24, 2026.
* __The stress test:__ Each fund trades on 200 paths, each a synthetic market of 252 trading days that starts at the closes of November 24, 2026. The general factor model draws the closes of every ticker on each path. The call prices and each settlement on a path come from its synthetic closes.

Run the backtest, the stress test, and the report:

```sh
julia --project=. --startup-file=no run.jl backtest
julia --project=. --startup-file=no run.jl stress
julia --project=. --startup-file=no run.jl report
```

Open `results/FundReport.html` in a web browser, and compare the two funds. The report gives each fund's net present value (NPV): its wealth discounted at the T-bill rate, less the starting capital of USD 100,000.

* __More wealth:__ In the **Backtest** section, fund A ends with USD 118,765 and an NPV of USD 10,308, and fund B ends with USD 110,252 and an NPV of USD 2,401. In the **Stress test** section, the median NPV across the paths is USD 14,035 for fund A and USD 11,055 for fund B.
* __The calls:__ The **Option trades** section gives the premiums that fund A received. Over the backtest, the calls brought in USD 4,533 on APH and USD 2,603 on FTV. Of the calls, 15 ended in the money and were called away, and 31 expired worthless.
* __A little more risk:__ Fund A holds APH and FTV shares where fund B holds cash. In the **Backtest** section, the maximum drawdown is 14.5% for fund A and 12.8% for fund B. In the **Stress test** section, the CVaR of the loss is 10.8% of the starting capital for fund A and 9.6% for fund B.

Each fund passes four of the five gates of the stress test. Both funds fail the failure-rate gate, the share of the paths that end below cash that earns the T-bill rate. The failure rate is 14.0% for fund A and 13.5% for fund B, above the limit of 10%.

___

## Task 3: Paper-Test Fund A
In this task, we run the paper command twice for fund A: the first time buys the shares, and the second time sells the covered calls. A **run** is one time that we type the practicum's paper command, `julia --project=. --startup-file=no run.jl paper`, in the terminal.

The paper command reads the credentials file that [PAPER-TRADING.md](PAPER-TRADING.md) sets up, `apidata.toml` in the `.alpaca` folder of your home folder. Run it on a trading day after 10:00 AM ET, because right after the 9:30 AM ET open, some stocks have not traded yet.

### Buy the Shares
Run the paper command once:

```sh
julia --project=. --startup-file=no run.jl paper
```

The first time this command runs in a practicum folder, it checks that the paper account holds no shares or options, has no open orders, and has equity of at least USD 99,000. The practicum starts the fund with USD 100,000 in cash and no shares, as in the backtest, and it counts every share in the account as the fund's. Later runs find the record of the first run in `logs/paper/books.csv` and skip this check.

* Each run writes the fund's orders to a **ticket**. A ticket is a Markdown file, named `logs/paper/ticket-YYYY-MM-DD.md` after the date of the run, that holds one section for each order: the ticker, buy or sell, the quantity, and the limit price.
* The first day is a pick day, so the first ticket buys each stock of the basket and the SGOV shares at their weights. It also buys the lots of 100 APH and FTV shares.
* Each order has a limit price at the mid of the latest bid and ask, because the line `order_type = "limit"` at the top of [config/funds.toml](config/funds.toml) makes each order a limit order.
* Each order has a **tag**, a label such as `prac-20261208-02` (the date of the run and the order's number), which the paper account stores as the order's `client_order_id`. The next run finds the fills of each order by its tag.

The first ticket has no calls yet. Alpaca accepts the sale of a call only when the account already holds 100 shares for each contract, so the calls wait for the next run.

#### Version 1: Place the Orders with an AI Assistant
Open a terminal in the `standard-track` folder, and start an AI assistant. The `alpaca` server, in the `alpaca-mcp/` folder, gives the assistant the tools that place orders in the paper account.

* __Claude Code:__ Run `claude`. When Claude Code asks whether to use the `alpaca` server, choose __Use this MCP server__.
* __Codex:__ Run `codex`. When Codex asks whether to trust the `standard-track` folder, answer yes, so that Codex reads the settings of the `alpaca` server.

Then type the request that `run.jl paper` printed, which names the ticket:

```text
Place the orders in logs/paper/ticket-YYYY-MM-DD.md.
```

The assistant calls the `submit_order` tool once for each order. Approve each call after you check that its arguments match the ticket.

#### Version 2: Place the Orders from the Terminal
This way needs no AI assistant. In place of `run.jl paper`, run `run.jl paper --send`, which writes the ticket and asks `y` or `n` before it sends each order:

```sh
julia --project=. --startup-file=no run.jl paper --send
```

Use either Version 1 or Version 2 to place the orders of a ticket, not both. If you run `run.jl paper` and then `run.jl paper --send`, the second command is a new run. Each new run cancels the orders of the earlier tickets that have not filled.

#### Cancel or Change an Order
An order that has not filled waits at Alpaca until the 4:00 PM ET close. The practicum's `run.jl orders` command lists, cancels, or changes the open orders of the paper account:

```sh
julia --project=. --startup-file=no run.jl orders list
julia --project=. --startup-file=no run.jl orders cancel prac-20261208-02
julia --project=. --startup-file=no run.jl orders price prac-20261208-02 25.90
julia --project=. --startup-file=no run.jl orders market prac-20261208-02
```

The first command lists the open orders with their tags. The other three cancel order `prac-20261208-02`, change its limit price to USD 25.90, or cancel it and send its unfilled quantity as a market order. Each of the three asks `y` or `n` before it changes the order.

A new price or a market order makes a new order with a new tag, such as `prac-20261208-02-1`. The next run counts the fill of the new order as part of its ticket order.

If a share order has not filled, switch it to a market order before the 4:00 PM ET close, because the fund buys its stocks and SGOV only on pick days.

### Sell the Covered Calls
Wait until every order of the first ticket fills, because the second run cancels each order of the first ticket that is still open. Then run the paper command a second time. Run `run.jl paper` if you placed the first ticket with the AI assistant, or `run.jl paper --send` if you placed it from the terminal:

```sh
julia --project=. --startup-file=no run.jl paper
julia --project=. --startup-file=no run.jl paper --send
```

The second run reads the APH and FTV shares that the paper account now holds, and writes a second ticket with one call order for each stock:

* __The contracts:__ The `covered_call_order(...)` function sells one contract for each 100 shares of the stock that the fund holds.
* __The strike:__ Each strike is the first listed strike at or above 105% of the price of the stock.
* __The expiration:__ Each call expires on the listed expiration nearest to 30 days away, the `days_to_expiration` setting of fund A. APH and FTV list one expiration each month, the third Friday.

An option order uses the `submit_option_order` tool, and its leg names the contract. A contract symbol such as `APH270115C00078000` reads: the stock APH, the expiration 2027-01-15, `C` for a call, and the strike of USD 78.000 in thousandths of a dollar. The `position_intent` of the leg is `sell_to_open`, because the fund sells a call that opens a new position.

A second ticket on the same day ends in `-2`, as in `logs/paper/ticket-YYYY-MM-DD-2.md`. With the AI assistant, type the request that the second run printed. The `run.jl paper --send` command asks `y` or `n` before it sends each call.

For your own fund, run the paper command on at least five trading days, as your track's handout says. Each run reads the fills of the earlier tickets, and the report command, `julia --project=. --startup-file=no run.jl report`, shows them in the **Paper test** section.

___

## Summary
In this example, we work through the practicum's Standard track for two funds that hold a utility basket and SGOV. Fund A also sells covered calls on APH and FTV, and fund B holds that part of its equity in cash.

> __Key Takeaways:__
>
> * __Each TODO gives its code:__ Completing `src/Standard.jl` means replacing each error line with the code that its TODO comment gives. The example funds call `utility_weights(...)` and `covered_call_order(...)`.
> * __Fund A gained more than fund B, with a little more risk:__ The calls brought in premiums on APH and FTV shares, while fund B's cash earned nothing. Fund A's shares raised its drawdown and its CVaR of the loss a little.
> * __The calls wait for the shares:__ The first ticket buys the basket, SGOV, and the APH and FTV lots. Alpaca sells a call only when the account holds its shares, so the calls wait for the second run.

___

## The Code
* The [src/Standard.jl](src/Standard.jl) file holds the six functions of the Standard track, with every TODO completed.
* The [config/funds.toml](config/funds.toml) file holds the two funds, with a comment on each setting.
* The other files are the practicum's code, data, and Alpaca server, as the practicum ships them.

___

## Disclaimer and Risks
__This content is offered solely for training and informational purposes__. No offer or solicitation to buy or sell securities or derivative products or any investment or trading advice or strategy is made, given, or endorsed by the teaching team.

__Trading involves risk__. Carefully review your financial situation before investing in securities, futures contracts, options, or commodity interests. Past performance, whether actual or indicated by historical tests of strategies, is no guarantee of future performance or success.

Trading is generally inappropriate for someone with limited resources, investment or trading experience, or a low-risk tolerance. Only risk capital that is not required for living expenses should be used.

__You are fully responsible for any investment or trading decisions you make__. Such decisions should be based solely on evaluating your financial circumstances, investment or trading objectives, risk tolerance, and liquidity needs.
