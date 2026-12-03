# Example: The Practicum's Paper Test
In this example, we run the practicum's paper test with the same commands that you will run for your own fund. Our fund holds SPY, two volatile stocks, and TLT. A **run** is one time that we type the practicum's paper command, `julia --project=. --startup-file=no run.jl paper`, in the terminal. The first run buys the shares, and the second run puts a **collar** on the shares of each stock: a put bought below the price of the stock and a call sold above it.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Buy the shares:__ Run the paper command, read the orders that buy each ticker of the fund, and place them with an AI assistant or from the terminal.
> * __Collar the shares:__ Run the paper command again after the shares fill, and read the orders that buy a put and sell a call on each stock.
> * __Backtest and stress-test the collars:__ Read how the fund's `decide(...)` function builds the collars, and compare funds with and without collars in the backtest and the stress test.

Let's get started!

___

## Setup and Prerequisites
In class, we'll run the paper test using the instructor's paper account. The first paper run of your practicum needs an account with no positions and no open orders. Do __not__ place the orders of this example using your practicum account! Instead, create a new paper account if you want to play around with the Alpaca tools (Alpaca allows up to three paper accounts).

This `paper-test` folder holds a copy of the practicum's code, its data, and its Alpaca server. However, four files differ from the practicum:

* The `TRACK.txt` file chooses the Expert track by default. In the Expert track, we write the fund's `decide(...)` function, which returns the fund's orders for the day.
* The [src/Expert.jl](src/Expert.jl) file holds example code in the `decide(...)` function to establish a simple collar fund similar in spirit to [TJUL](https://www.innovatoretfs.com/etf/?ticker=TJUL).
* The [config/funds.toml](config/funds.toml) file holds the two example funds of this example, and its `deploy` line sends fund A to the paper test.
* The [orders.jl](orders.jl) script, which the practicum does not have, lists, cancels, or changes the open orders of the paper account. In the practicum, orders that do not fill wait until the 4:00 PM ET close, or you can cancel or change them in the Alpaca paper dashboard.

Each example fund holds 40% of its equity in SPY, 10% in SMCI, 10% in INTC, and 40% in TLT. Fund A also holds a collar on each volatile stock, and fund B holds the same shares without collars.

* __What is a collar?__ A collar protects the shares of a volatile stock by setting a minimum and maximum price for the stock using options. For example, SMCI and INTC are the two most volatile stocks in the practicum's data that closed below USD 75 on November 24, 2026, the last day of the data. We'll purchase a put on each stock at a strike about 10% below its price, and sell a call at a strike about 10% above its price. The put limits the loss below its strike, and the call caps the gain above its strike. On a volatile stock, the call can pay for the put.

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

The practicum's paper command, `run.jl paper`, runs one day of the paper test. It reads the credentials file that [PAPER-TRADING.md](PAPER-TRADING.md) sets up, `apidata.toml` in the `.alpaca` folder of your home folder. Run it on a trading day after 10:00 AM ET, because right after the 9:30 AM ET open, some stocks have not traded yet.

___

## Task 1: Buy the Shares
In this task, we run the paper command once, and place the orders that buy the fund's shares.

```sh
julia --project=. --startup-file=no run.jl paper
```

The first time this command runs in a practicum folder, it checks that the paper account holds no shares or options, has no open orders, and has equity of at least USD 99,000. The practicum starts the fund with USD 100,000 in cash and no shares, as in the backtest, and it counts every share in the account as the fund's. Later runs find the record of the first run in `logs/paper/books.csv` and skip this check.

Each run then calls the fund's `decide(...)` function, and writes the day's orders to a **ticket**. A ticket is a Markdown file, `logs/paper/ticket-YYYY-MM-DD.md`, with one section for each order: the ticker, buy or sell, the quantity, and the limit price.

The first ticket has four orders, one for each ticker. Each order buys enough shares to bring its ticker to its weight, with a limit price at the mid of the latest bid and ask.

Each order has a **tag**, a label such as `prac-20261203-02` (the date of the run and the order's number), which the paper account stores as the order's `client_order_id`. The next run finds the fills of each order by its tag.

The ticket has no option orders yet. Alpaca accepts the sale of a call only when the account already holds 100 shares for each contract, so the collars wait for the next run.

### Version 1: Place the Orders with an AI Assistant
Open a terminal in the `paper-test` folder, and start an AI assistant. The `alpaca` server, in the `alpaca-mcp/` folder, gives the assistant the tools that place orders in the paper account.

* __Claude Code:__ Run `claude`. When Claude Code asks whether to use the `alpaca` server, choose __Use this MCP server__.
* __Codex:__ Run `codex`. When Codex asks whether to trust the `paper-test` folder, answer yes, so that Codex reads the settings of the `alpaca` server.

Then type the request that `run.jl paper` printed. For the first run on December 3, 2026, the request reads:

```text
Place the orders in logs/paper/ticket-2026-12-03.md.
```

The assistant calls the `submit_order` tool once for each order. Approve each call after you check that its arguments match the ticket.

### Version 2: Place the Orders from the Terminal
This way needs no AI assistant. Run the command below in place of `run.jl paper`. The command writes the ticket and asks `y` or `n` before it sends each order:

```sh
julia --project=. --startup-file=no run.jl paper --send
```

Use either Version 1 or Version 2 to place the orders of a ticket, not both. If you run `run.jl paper` and then `run.jl paper --send`, the second command is a new run. Each new run cancels the orders of the earlier tickets that have not filled.

This example's `decide(...)` function trades shares only the first time you run the paper command in each month, and it has no other trigger. If you run the paper command again later in the same month, with or without `--send`, it writes no orders for shares. A Standard or Advanced fund checks two triggers each time you run the paper command: a market turn, from rising to falling or back, and a schedule that fires the 21st time you run the paper command after the fund last chose its stocks and bonds, whether or not those orders filled. The fund trades its shares the first time you run the paper command and each time a trigger fires.

In either case, if a share order has not filled, switch it to a market order before the 4:00 PM ET close, with the `orders.jl market` command in the next section or in the Alpaca paper dashboard. The next time you run the paper command, it counts the shares, because the practicum counts every share that the account holds as the fund's.

### Cancel or Change an Order
An order that has not filled waits at Alpaca until the 4:00 PM ET close. In this example, the `orders.jl` script lists, cancels, or changes the open orders of the paper account. The practicum does not have this script. In the practicum, place each order with the quantity and the limit price that the ticket lists.

```sh
julia --project=. --startup-file=no orders.jl list
julia --project=. --startup-file=no orders.jl cancel prac-20261203-02
julia --project=. --startup-file=no orders.jl price prac-20261203-02 25.90
julia --project=. --startup-file=no orders.jl market prac-20261203-02
```

The first command lists the open orders with their tags. The other three cancel order `prac-20261203-02`, change its limit price to USD 25.90, or cancel it and send its unfilled quantity as a market order. Each of the three asks `y` or `n` before it changes the order.

A new price or a market order makes a new order with a new tag, such as `prac-20261203-02-1`. The fill of the new order does not count as a ticket order, because the ticket does not list the new tag. You can also cancel an order in the Alpaca paper dashboard, or ask the AI assistant, for example `Cancel order prac-20261203-02.`

___

## Task 2: Collar the Shares
In this task, we run the paper command again after the shares fill, and place the orders that collar the SMCI and the INTC shares.

Wait until every order of the first ticket fills, because the second run cancels each order of the first ticket that is still open. To check the orders, look them up in the Alpaca paper dashboard, or type this request into the assistant:

```text
Have the orders in logs/paper/ticket-2026-12-03.md filled? Look up each order by its tag.
```

Then run the paper command a second time. Run the first command below if you placed the first ticket with the AI assistant, or the second command if you placed it from the terminal:

```sh
julia --project=. --startup-file=no run.jl paper
julia --project=. --startup-file=no run.jl paper --send
```

The second run reads the SMCI and the INTC shares that the paper account now holds. Because the second run falls in the same month as the first run, the `decide(...)` function returns no orders for shares. Instead, the function returns the orders that collar the SMCI and the INTC shares, and the second run writes those orders to a second ticket.

A collar has one put and one call for each 100 shares of a stock. The second ticket lists the put and then the call for SMCI, and then for INTC:

* __The strikes:__ The put strike sits about 10% below the price of its stock, and the call strike about 10% above it. The 10% is the `moneyness` setting of fund A in [config/funds.toml](config/funds.toml), and each strike moves to the nearest listed strike.
* __The contracts:__ The fund collars each full 100 shares of a stock with one contract of each option. The shares past the last full 100 have no collar.
* __The expiration:__ Both options of a collar expire on the listed expiration closest to 30 days away, the `days_to_expiration` setting of fund A.

An option order uses the `submit_option_order` tool, and its leg names the contract. A contract symbol such as `SMCI261231P00023000` reads: the stock SMCI, the expiration 2026-12-31, `P` for a put, and the strike of USD 23.000 in thousandths of a dollar. The `position_intent` of a leg tells Alpaca that the order opens a new position: `buy_to_open` for the put that we buy, and `sell_to_open` for the call that we sell.

The `run.jl paper --send` command asks `y` or `n` before it sends each order of the second ticket. With the AI assistant, type the request that the second run printed. A second ticket on the same day ends in `-2`, so for a second run on December 3, 2026, the request reads:

```text
Place the orders in logs/paper/ticket-2026-12-03-2.md.
```

___

## Task 3: Backtest and Stress-Test the Collars
In this task, we read how the `decide(...)` function builds the collars, and compare fund A, which holds the collars, with fund B, which does not, in the backtest and the stress test.

The practicum's code calls the `decide(...)` function once for each trading day, and the function returns the fund's orders for that day. The comments at the top of [src/Expert.jl](src/Expert.jl) list who calls the function, what it receives, and what it returns.

The example of the Expert track, in the practicum's `src/Expert.jl`, holds SPY and TLT, trades back to their weights on the first trading day of each month, and sells covered calls on its TLT shares. The [src/Expert.jl](src/Expert.jl) file in the `paper-test` folder keeps that monthly rebalance and makes three changes:

* __A list of tickers:__ The fund holds each ticker of its `tickers` list at its weight in the `weights` list. Both lists come from the fund's `expert_settings` table in [config/funds.toml](config/funds.toml).
* __Shares and options on different days:__ On the first trading day of each month, the fund trades shares only. On every other trading day, it trades options only, so the collars start with the run after the fund buys its shares.
* __A put with each call:__ For each 100 shares of a stock in the `collar_tickers` list that has no open option, the function buys one put `moneyness` below the close and sells one call `moneyness` above it. Both options expire on the listed expiration closest to `days_to_expiration` days away.

Both funds of [config/funds.toml](config/funds.toml) run the same `decide(...)` function, each with its own settings. The backtest runs fund A with the settings of fund A, and then runs fund B with the settings of fund B. The two funds differ in one line: fund A sets `collar_tickers = ["SMCI", "INTC"]`, and fund B sets `collar_tickers = []`.

```sh
julia --project=. --startup-file=no run.jl backtest
julia --project=. --startup-file=no run.jl stress
julia --project=. --startup-file=no run.jl report
```

Open `results/FundReport.html` in a web browser. The **Option trades** section lists the latest collars of fund A, newest first, and the net premium of its options on each stock. Compare the two funds in the **Backtest** and the **Stress test** sections:

* __Smaller losses:__ The collars cut the maximum drawdown of the backtest to 10.8% for fund A, from 18.8% for fund B. In the stress test, the CVaR of the loss falls to 18.2%, from 22.2%, and passes its gate of 20%.
* __Smaller gains:__ Fund A ends the backtest with USD 129,075, and fund B with USD 134,944, because the sold calls capped the fund's gains on SMCI and INTC. In the stress test, 43% of the paths of fund A end below cash at the T-bill rate, against 39% for fund B.

The practicum closes positions in two ways: the monthly rebalance sells shares, and each option settles at its expiration. In the backtest and the stress test, an option out of the money expires worthless, a short call in the money is called away, and a long put in the money settles in cash. Then the fund opens a new collar.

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
* The [orders.jl](orders.jl) script lists, cancels, or changes the open orders of the paper account.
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
