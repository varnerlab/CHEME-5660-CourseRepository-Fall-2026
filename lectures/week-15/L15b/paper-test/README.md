# Example: The Practicum's Paper Test
In this example, we run the practicum's paper test with the same commands that you will run for your own fund. Our fund holds SPY, two volatile stocks, and TLT. 

A **run** is one time that we type the practicum's paper command, `julia --project=. --startup-file=no run.jl paper`, in the terminal. The first run buys the shares, and the second run puts a **collar** on the shares of each stock: a put bought below the price of the stock and a call sold above it.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Buy the shares:__ Run the paper command, read the orders that buy each ticker of the fund, and place them with an AI assistant or from the terminal.
> * __Collar the shares:__ Run the paper command again after the shares fill, and read the orders that buy a put and sell a call on each stock.
> * __Backtest and stress-test the collars:__ Read how the backtest and the stress test price and settle the options, and compare funds with and without collars in the two tests.

Let's get started!

___

## Setup and Prerequisites
In class, we'll run the paper test using the instructor's paper account. The first paper run of your practicum needs an account with no positions and no open orders. Do __not__ place the orders of this example using your practicum account! Instead, create a new paper account if you want to play around with the Alpaca tools (Alpaca allows up to three paper accounts).

This `paper-test` folder holds a copy of the practicum's code, its data, and its Alpaca server. However, three files differ from the practicum:

* The `TRACK.txt` file chooses the Expert track by default. In the Expert track, we write the fund's `decide(...)` function, which returns the fund's orders for the day.
* The [src/Expert.jl](src/Expert.jl) file holds example code in the `decide(...)` function to establish a simple collar fund similar in spirit to [TJUL](https://www.innovatoretfs.com/etf/?ticker=TJUL).
* The [config/funds.toml](config/funds.toml) file holds the two example funds of this example, and its `deploy` line sends fund A to the paper test.

Each example fund holds 40% of its equity in SPY, 10% in SMCI, 10% in INTC, and 40% in TLT. Fund A also holds a collar on each volatile stock, and fund B holds the same shares without collars.

* __What is a collar?__ A collar protects the shares of a volatile stock with two options. SMCI and INTC are the two most volatile stocks in the practicum's data that closed below USD 75 on November 24, 2026, the last day of the data. We'll purchase a put on each stock at a strike about 10% below its price, and sell a call at a strike about 10% above its price. The put limits the loss below its strike, and the call caps the gain above its strike. On a volatile stock, the call can pay for the put.

  The low price matters, because one option contract covers 100 shares. At a price below USD 75, a 10% weight buys enough shares of each stock for at least one contract.

We write each fund as a table in [config/funds.toml](config/funds.toml). The fund's `expert_settings` table holds the settings that the practicum's code passes to the `decide(...)` function. Here is fund A, with a comment on each line:

```toml
[fund_a]
design = "expert"                         # the fund runs the decide(...) function in src/Expert.jl

[fund_a.expert_settings]
tickers = ["SPY", "SMCI", "INTC", "TLT"]  # the tickers that the fund holds
weights = [0.40, 0.10, 0.10, 0.40]        # the fraction of the fund's equity in each ticker
collar_tickers = ["SMCI", "INTC"]         # the stocks whose shares the fund collars
moneyness = 0.10                          # each strike about 10% from the price of the stock
days_to_expiration = 30                   # both options expire on the listed expiration closest to 30 days away
```

Because the four weights add to 1.00, each fund puts all of its equity into the four tickers. In the paper test, the fund's equity is the equity of the whole paper account. To hold part of the fund's equity as cash, make the weights add to less than 1.00.

Run commands from a terminal in the root of the `paper-test` folder. The first time, install the packages of the practicum:

```sh
julia --project=. --startup-file=no -e "using Pkg; Pkg.instantiate()"
```

The practicum's paper command, `run.jl paper`, reads the credentials file that [PAPER-TRADING.md](PAPER-TRADING.md) sets up, `apidata.toml` in the `.alpaca` folder of your home folder. Run it on a trading day after 10:00 AM ET, because right after the 9:30 AM ET open, some stocks have not traded yet.

___

## Task 1: Buy the Shares
In this task, we run the paper command once, and place the orders that buy the fund's shares.

```sh
julia --project=. --startup-file=no run.jl paper
```

The first time this command runs in a practicum folder, it checks that the paper account holds no shares or options, has no open orders, and has equity of at least USD 99,000. The practicum starts the fund with USD 100,000 in cash and no shares, as in the backtest, and it counts every share in the account as the fund's. 

Later runs find the record of the first run in `logs/paper/books.csv` and skip this check. What happens in a run?

* Each run calls the fund's `decide(...)` function, and writes the orders that the function returns to a **ticket**. A ticket is a Markdown file, `logs/paper/ticket-YYYY-MM-DD.md`, with one section for each order: the ticker, buy or sell, the quantity, and the limit price.
* The first ticket has four orders, one for each ticker. Each order buys enough shares to bring its ticker to its weight, with a limit price at the mid of the latest bid and ask. The line `order_type = "limit"` at the top of [config/funds.toml](config/funds.toml) makes each order a limit order. To send market orders, which fill at the best price available when they reach the market, change the line to `order_type = "market"`.
* Each order has a **tag**, a label such as `prac-20261207-02` (the date of the run and the order's number), which the paper account stores as the order's `client_order_id`. The next run finds the fills of each order by its tag.

The ticket has no option orders yet. Alpaca accepts the sale of a call only when the account already holds 100 shares for each contract, so the collars wait for the next run.

### Version 1: Place the Orders with an AI Assistant
Open a terminal in the `paper-test` folder, and start an AI assistant. The `alpaca` server, in the `alpaca-mcp/` folder, gives the assistant the tools that place orders in the paper account.

* __Claude Code:__ Run `claude`. When Claude Code asks whether to use the `alpaca` server, choose __Use this MCP server__.
* __Codex:__ Run `codex`. When Codex asks whether to trust the `paper-test` folder, answer yes, so that Codex reads the settings of the `alpaca` server.

Then type the request that `run.jl paper` printed. For the first run on December 7, 2026, the request reads:

```text
Place the orders in logs/paper/ticket-2026-12-07.md.
```

The assistant calls the `submit_order` tool once for each order. Approve each call after you check that its arguments match the ticket.

### Version 2: Place the Orders from the Terminal
This way needs no AI assistant. Run the command below in place of `run.jl paper`. The command writes the ticket and asks `y` or `n` before it sends each order:

```sh
julia --project=. --startup-file=no run.jl paper --send
```

Use either Version 1 or Version 2 to place the orders of a ticket, not both. If you run `run.jl paper` and then `run.jl paper --send`, the second command is a new run. Each new run cancels the orders of the earlier tickets that have not filled.

If a share order has not filled, switch it to a market order before the 4:00 PM ET close, with the `run.jl orders market` command in the next section. The next time you run the paper command, it counts the shares, because the practicum counts every share that the account holds as the fund's.

### Cancel or Change an Order
An order that has not filled waits at Alpaca until the 4:00 PM ET close. The practicum's `run.jl orders` command lists, cancels, or changes the open orders of the paper account:

```sh
julia --project=. --startup-file=no run.jl orders list
julia --project=. --startup-file=no run.jl orders cancel prac-20261207-02
julia --project=. --startup-file=no run.jl orders price prac-20261207-02 25.90
julia --project=. --startup-file=no run.jl orders market prac-20261207-02
```

The first command lists the open orders with their tags. The other three cancel order `prac-20261207-02`, change its limit price to USD 25.90, or cancel it and send its unfilled quantity as a market order. Each of the three asks `y` or `n` before it changes the order.

A new price or a market order makes a new order with a new tag, such as `prac-20261207-02-1`. The next run counts the fill of the new order as a fill of order `prac-20261207-02`. You can also cancel an order in the Alpaca paper dashboard, or ask the AI assistant, for example `Cancel order prac-20261207-02.`

___

## Task 2: Collar the Shares
In this task, we run the paper command again after the shares fill, and place the orders that collar the SMCI and the INTC shares.

Wait until every order of the first ticket fills, because the second run cancels each order of the first ticket that is still open. To check the orders, look them up in the Alpaca paper dashboard, or type this request into the assistant:

```text
Have the orders in logs/paper/ticket-2026-12-07.md filled? Look up each order by its tag.
```

Then run the paper command a second time. Run the first command below if you placed the first ticket with the AI assistant, or the second command if you placed it from the terminal:

```sh
julia --project=. --startup-file=no run.jl paper
julia --project=. --startup-file=no run.jl paper --send
```

The second run reads the SMCI and the INTC shares that the paper account now holds. Because the fund holds shares of every ticker, the `decide(...)` function returns no orders for shares. Instead, the function returns the orders that collar the SMCI and the INTC shares, and the second run writes those orders to a second ticket.

A collar has one put and one call for each 100 shares of a stock. The second ticket lists the put and then the call for SMCI, and then for INTC:

* __The strikes:__ The put strike sits about 10% below the price of its stock, and the call strike about 10% above it. The 10% is the `moneyness` setting of fund A in [config/funds.toml](config/funds.toml). The put strike rounds down, and the call strike rounds up, to a listed strike.
* __The contracts:__ The fund collars each full 100 shares of a stock with one contract of each option. The shares past the last full 100 have no collar.
* __The expiration:__ Both options of a collar expire on the listed expiration closest to 30 days away, the `days_to_expiration` setting of fund A.

Each option order of the second ticket uses the `submit_option_order` tool of the `alpaca` server. The tool's `qty` argument gives the number of contracts, and its `legs` argument lists the options that the order trades. Each collar order trades one option, and its one leg describes that option with three fields:

* __The contract:__ The `symbol` field names the contract. A symbol such as `SMCI261231P00023000` reads: the stock SMCI, the expiration 2026-12-31, `P` for a put, and `00023000`, the strike of USD 23 in thousandths of a dollar.
* __Buy or sell:__ The `side` field is `"buy"` for the put and `"sell"` for the call.
* __A new position:__ The `position_intent` field tells Alpaca that the order opens a new position: `"buy_to_open"` for the put that we buy, and `"sell_to_open"` for the call that we sell.

The `run.jl paper --send` command asks `y` or `n` before it sends each order of the second ticket. With the AI assistant, type the request that the second run printed. A second ticket on the same day ends in `-2`, so for a second run on December 7, 2026, the request reads:

```text
Place the orders in logs/paper/ticket-2026-12-07-2.md.
```

___

## Task 3: Backtest and Stress-Test the Collars
In this task, we compare fund A, which collars its SMCI and INTC shares, with fund B, which holds the same shares without collars. Both funds run the same `decide(...)` function in [src/Expert.jl](src/Expert.jl). The two funds differ in one line of [config/funds.toml](config/funds.toml): fund A sets `collar_tickers = ["SMCI", "INTC"]`, and fund B sets `collar_tickers = []`.

The backtest and the stress test call the `decide(...)` function once for each trading day, and the paper test calls it each time the paper command runs. Each call returns one of two kinds of orders:

* __Shares:__ At the start, before the fund holds shares of every ticker, and on the first trading day of each month, the function returns the orders that trade each ticker back to its weight.
* __Collars:__ Otherwise, the function returns the orders that collar each stock in the `collar_tickers` list that has no open option, as in Task 2.

The comments at the top of [src/Expert.jl](src/Expert.jl) list who calls the `decide(...)` function, what it receives, and what it returns.

### How the Tests Price and Settle the Options
Each test computes the price of every option from the closing prices of its stock, and settles each option at the close on its expiration date:

* __The price:__ The test prices each call with the Black–Scholes formula, and each put with the Leisen–Reimer tree. Both models use the stock's realized volatility over the last 63 trading days and the 3-month T-bill rate.
* __The fill:__ The fund pays the model price plus 3% for each option that it buys, and receives the model price less 3% for each option that it sells.
* __The expiration:__ An option out of the money expires worthless. A put in the money settles in cash: the fund receives the strike less the close for each of the 100 shares that the put covers. A call in the money is called away: the fund sells 100 shares at the strike for each contract. The fund then holds fewer shares of that stock until the first trading day of the next month, when the fund buys them back.

The two tests trade on different closing prices:

* __The backtest:__ Each fund trades on the real closes from January 2, 2025, to November 24, 2026.
* __The stress test:__ Each fund trades on 200 paths, each a synthetic market of 252 trading days that starts at the closes of November 24, 2026. The general factor model draws the closes of every ticker on each path. The option prices and each settlement on a path come from its synthetic closes.

Run the backtest, the stress test, and the report:

```sh
julia --project=. --startup-file=no run.jl backtest
julia --project=. --startup-file=no run.jl stress
julia --project=. --startup-file=no run.jl report
```

Open `results/FundReport.html` in a web browser, and compare the two funds:

* __Smaller losses:__ In the **Backtest** section, the maximum drawdown is 10.8% for fund A and 18.8% for fund B. In the **Stress test** section, the CVaR of the loss is 18.2% of the starting capital for fund A, which passes the gate of 20%, and 22.2% for fund B, which fails it. The loss on a path is how far the fund ends below cash that earns the T-bill rate, and the CVaR is the average loss on the worst 5% of the paths.
* __Smaller gains:__ In the **Backtest** section, fund A ends with USD 129,075 and fund B with USD 134,944, because each call that was called away capped the gain on its stock at the strike. In the **Stress test** section, the failure rate, the fraction of the paths that end below cash that earns the T-bill rate, is 43% for fund A and 39% for fund B.
* __The collars:__ The **Option trades** section gives the premiums that fund A received and paid, and how its options ended. Over the backtest, the calls brought in USD 1,550 more than the puts cost on SMCI, and USD 1,014 more on INTC. Of the calls, 17 ended in the money and were called away.

___

## Summary
In this example, we run the practicum's paper test for a fund that holds SPY, SMCI, INTC, and TLT. The first run buys the shares, and the second run collars the SMCI and the INTC shares.

> __Key Takeaways:__
>
> * __The collars wait for the shares:__ The first ticket buys each ticker at its weight with limit orders at the mid price. Alpaca sells a call only when the account holds its shares, so the collars wait for the second run.
> * __A collar is a put bought and a call sold on the same shares:__ The put limits the loss below its strike, and the call caps the gain above its strike. On a volatile stock, the call can pay for the put.
> * __Fund A lost less and gained less than fund B:__ The collars cut the maximum drawdown of the backtest and the CVaR of the loss in the stress test. In return, the fund gave up part of the gains of its two stocks.

___

## The Code
* The [src/Expert.jl](src/Expert.jl) file holds the `decide(...)` function of the collar fund.
* The [config/funds.toml](config/funds.toml) file holds the two funds, with their `expert_settings` tables.
* The other files are the practicum's code, data, and Alpaca server, as the practicum ships them.

### The Funds File on the Standard and Advanced Tracks
On the Standard and Advanced tracks, you write no `decide(...)` function. Each fund of `config/funds.toml` picks from a menu of choices, and the practicum's code builds the orders from those choices, with the functions that you complete in `src/Standard.jl` or `src/Advanced.jl`.

A fund on these tracks splits its money into three sleeves: the equity sleeve holds stocks, the option sleeve trades options, and the fixed income sleeve holds bonds, bills, or USDG. Each fund makes one choice for each sleeve. A collar needs two options on the same shares, so a collar fund needs the Expert track.

Here is fund A of the practicum's own `config/funds.toml`, a fund of the Standard track, with a comment on each line:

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

Here is a fund of the Advanced track. It uses the same lines, with the three choices that only the Advanced track offers: betting against beta, updated estimates, and the wheel. It also holds USDG in place of SGOV.

```toml
[fund_a]
design = "menu"                  # the fund picks its sleeves from the menu
equity = "betting_against_beta"  # a long basket of low-beta stocks and a short basket of high-beta stocks
equity_weight = 0.40             # 40% of the fund's money in the equity sleeve
tickers = []                     # the baskets pick from every stock that Alpaca marks shortable and easy to borrow
estimates = "updated"            # the tests update the estimates every trading day
options = "wheel"                # sell a put; after an assignment, sell calls on the shares; then sell a put again
option_tickers = ["KMI"]         # KMI lists weekly options, which the wheel needs in the paper test
moneyness = 0.05                 # each strike 5% from the price of the stock
days_to_expiration = 7           # each option expires about 7 days after the fund sells it
fixed_income = "USDG"            # a stablecoin that earns a reward
fixed_income_weight = 0.40       # 40% of the fund's money in USDG
leverage = 1.0                   # the fund does not borrow to buy stock
```

The funds file of each track also holds a fund B, which differs from fund A in the settings that you want to test, and the `deploy` line that names the fund of the paper test.

___

## Disclaimer and Risks
__This content is offered solely for training and informational purposes__. No offer or solicitation to buy or sell securities or derivative products or any investment or trading advice or strategy is made, given, or endorsed by the teaching team.

__Trading involves risk__. Carefully review your financial situation before investing in securities, futures contracts, options, or commodity interests. Past performance, whether actual or indicated by historical tests of strategies, is no guarantee of future performance or success.

Trading is generally inappropriate for someone with limited resources, investment or trading experience, or a low-risk tolerance. Only risk capital that is not required for living expenses should be used.

__You are fully responsible for any investment or trading decisions you make__. Such decisions should be based solely on evaluating your financial circumstances, investment or trading objectives, risk tolerance, and liquidity needs.
