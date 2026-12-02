# Example: The Practicum's Paper Test
In this example, we run the practicum's paper test with the same commands that you will run for your own fund. Our fund holds SPY, two volatile stocks, and TLT. The first run buys the shares, and the second run puts a **collar** on the shares of each stock: a put bought below the price of the stock and a call sold above it.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Buy the shares:__ Run the paper command, read the orders that buy each ticker of the fund, and place them with an AI assistant or from the terminal.
> * __Collar the shares:__ Run the paper command again after the shares fill, and read the orders that buy a put and sell a call on each stock.
> * __Weigh the collar:__ Read how the fund's `decide(...)` function builds the collars, and compare the fund with and without them in the backtest and the stress test.

Let's get started!

___

## Setup and Prerequisites
In class, we'll run the paper test using the instructor's paper account. The first paper run of your practicum needs an account with no positions and no open orders. Do __not__ place the orders of this example using your practicum account! Instead, create a new paper account if you want to play around with the Alpaca tools (you can have as many as you want).

This `paper-test` folder holds a copy of the practicum's code, its data, and its Alpaca server. However, three files differ from the practicum:

* The `TRACK.txt` file chooses the Expert track by default. In the Expert track, we write the fund's `decide(...)` function, which returns the fund's orders for the day.
* The [src/Expert.jl](src/Expert.jl) file holds the collar fund's `decide(...)` function, in place of the example of the Expert track.
* The [config/funds.toml](config/funds.toml) file holds the two funds of this example, and its `deploy` line sends fund A to the paper test.

Each fund holds 40% of its equity in SPY, 10% in SMCI, 10% in INTC, and 40% in TLT. In addition to the equity positions, each fund also holds a collar on each volatile stock.

* __What is a collar?__ A collar protects the shares of a volatile stock by setting a minimum and maximum price for the stock using options. For example, SMCI and INTC are the two most volatile stocks in the practicum's data that closed below USD 75 on November 24, 2026, the last day of the data. We'll purchase a put on each stock at a strike about 10% below its price, and sell a call at a strike about 10% above its price. The put limits the loss below its strike, and the call caps the gain above its strike. On a volatile stock, the call can pay for the put.

  The low price matters, because one option contract covers 100 shares. At a price below USD 75, a 10% weight buys enough shares of each stock for at least one contract.

Run every command below from a terminal in this folder. The first time, install the packages of the practicum:

```sh
julia --project=. --startup-file=no -e "using Pkg; Pkg.instantiate()"
```

The practicum's paper command, `run.jl paper`, runs one day of the paper test. It reads the credentials file that [PAPER-TRADING.md](PAPER-TRADING.md) sets up, `~/.alpaca/apidata.toml`. Run it on a trading day after 10:00 AM ET, because right after the 9:30 AM ET open, some stocks have not traded yet.

___

## Task 1: Buy the Shares
In this task, we run the paper command once, and place the orders that buy the fund's shares.

```sh
julia --project=. --startup-file=no run.jl paper
```

The first run checks that the account is fresh: no positions, no open orders, and equity of at least USD 99,000. The run then calls the fund's `decide(...)` function, and writes the day's orders to a **ticket**. A ticket is a Markdown file, `logs/paper/ticket-YYYY-MM-DD.md`, with one section for each order: the tool that places the order, and the arguments to pass to that tool.

A run on December 2, 2026, in an account with USD 101,049 of equity, wrote a ticket with four orders. Each order buys one ticker at its weight, with a limit price at the mid of the latest bid and ask:

| Order | Ticker | Weight | Shares | Limit price (USD per share) |
|---|---|---|---|---|
| 1 | SPY | 40% | 54 | 740.08 |
| 2 | SMCI | 10% | 392 | 25.75 |
| 3 | INTC | 10% | 165 | 61.28 |
| 4 | TLT | 40% | 505 | 79.91 |

Each order has a **tag**, a label such as `prac-20261202-02`, which the paper account stores as the order's `client_order_id`. The next run finds the fills of each order by its tag.

Here is Order 2. A share order uses the `submit_order` tool:

````markdown
## Order 2: buy 392 shares of SMCI at a limit of 25.75

Tag `prac-20261202-02`. Reason: monthly rebalance.

Tool: `submit_order`

```json
{
  "symbol": "SMCI",
  "side": "buy",
  "qty": 392,
  "type": "limit",
  "limit_price": 25.75,
  "time_in_force": "day",
  "client_order_id": "prac-20261202-02"
}
```
````

The ticket has no option orders yet. Alpaca accepts the sale of a call only when the account already holds 100 shares for each contract, so the collars wait for the next run.

### Version 1: Place the Orders with an AI Assistant
Start Claude Code or Codex in this folder, and enable the `alpaca` server when the assistant asks. This server, in the `alpaca-mcp/` folder, gives the assistant the tools that place orders in the paper account. Then type the request that `run.jl paper` printed. For the ticket above, the request reads:

```text
Place the orders in logs/paper/ticket-2026-12-02.md.
```

The assistant calls the `submit_order` tool once for each order. Approve each call after you check that its arguments match the ticket.

### Version 2: Place the Orders from the Terminal
This way needs no AI assistant. Run the command below in place of the first command. It writes the ticket, and asks `y` or `n` before it sends each order:

```sh
julia --project=. --startup-file=no run.jl paper --send
```

Use one way to place a ticket. Each new run cancels the orders of the earlier tickets that have not filled. The fund buys its shares only at its monthly rebalance, so a second run before the shares fill leaves them unbought until the next month.

___

## Task 2: Collar the Shares
In this task, we run the paper command again after the shares fill, and place the orders that collar the SMCI and the INTC shares.

Wait until every order of the first ticket fills. Then run the paper command again, with or without `--send`. The run reads the fills of the first ticket by their tags and records the fund's new shares, so the fund's `decide(...)` function now puts on the collars.

A collar has one put and one call for each 100 shares of a stock. Here are the orders that the second run writes for the shares of the first ticket, priced on December 2, 2026. All four options expire on December 31, 2026:

| Order | Option | Contracts | Strike (USD per share) | Limit price (USD per share) |
|---|---|---|---|---|
| 1 | buy SMCI put | 3 | 23.00 | 1.05 |
| 2 | sell SMCI call | 3 | 29.00 | 1.10 |
| 3 | buy INTC put | 1 | 55.00 | 1.85 |
| 4 | sell INTC call | 1 | 68.00 | 2.20 |

* __The strikes:__ Each strike sits about 10% from the price of its stock, the `moneyness` setting of fund A in [config/funds.toml](config/funds.toml), rounded to a listed strike. SMCI traded near USD 26, so its put strike is USD 23 and its call strike is USD 29.
* __The contracts:__ The fund holds 392 SMCI shares, so it collars 300 of them with 3 contracts of each option. It holds 165 INTC shares, so it collars 100 of them with 1 contract, and the other 65 INTC shares have no collar.
* __The premiums:__ Each call brings in more than its put costs. The SMCI call sells for USD 1.10 per share, and the SMCI put costs USD 1.05 per share.

Here are Orders 1 and 2, the put and the call on SMCI. An option order uses the `submit_option_order` tool, and its leg names the contract. The symbol `SMCI261231P00023000` reads: the stock SMCI, the expiration 2026-12-31, `P` for a put, and the strike of USD 23.000 in thousandths of a dollar.

```json
{
  "legs": [
    {"symbol": "SMCI261231P00023000", "side": "buy", "ratio": 1, "position_intent": "buy_to_open"}
  ],
  "qty": 3,
  "type": "limit",
  "limit_price": 1.05,
  "time_in_force": "day",
  "client_order_id": "prac-20261202-05"
}
```

```json
{
  "legs": [
    {"symbol": "SMCI261231C00029000", "side": "sell", "ratio": 1, "position_intent": "sell_to_open"}
  ],
  "qty": 3,
  "type": "limit",
  "limit_price": 1.10,
  "time_in_force": "day",
  "client_order_id": "prac-20261202-06"
}
```

The `position_intent` of a leg tells Alpaca that the order opens a new position: `buy_to_open` for the put that we buy, and `sell_to_open` for the call that we sell. Place the second ticket the way you placed the first one.

___

## Task 3: Weigh the Collar
In this task, we read how the `decide(...)` function builds the collars, and compare the fund with and without them in the backtest and the stress test.

The practicum's code calls the `decide(...)` function once for each trading day, and the function returns the fund's orders for that day. The comments at the top of [src/Expert.jl](src/Expert.jl) list who calls the function, what it receives, and what it returns.

The example of the Expert track, in the practicum's `src/Expert.jl`, holds SPY and TLT, trades back to their weights on the first trading day of each month, and sells covered calls on its TLT shares. The [src/Expert.jl](src/Expert.jl) file of this folder keeps that monthly rebalance and makes three changes:

* __A list of tickers:__ The fund holds each ticker of its `tickers` list at its weight in the `weights` list. Both lists come from the fund's `expert_settings` table in [config/funds.toml](config/funds.toml).
* __Shares and options on different days:__ On the first trading day of each month, the fund trades shares only. On every other trading day, it trades options only, so the collars start on the trading day after the fund buys its shares.
* __A put with each call:__ For each 100 shares of a stock in the `collar_tickers` list that has no open option, the function buys one put `moneyness` below the close and sells one call `moneyness` above it. Both options expire on the listed expiration closest to `days_to_expiration` days away.

Both funds of [config/funds.toml](config/funds.toml) run the same `decide(...)` function, each with its own settings. The backtest runs fund A with the settings of fund A, and then runs fund B with the settings of fund B. The two funds differ in one line: fund A sets `collar_tickers = ["SMCI", "INTC"]`, and fund B sets `collar_tickers = []`, so fund B holds the same shares with no collar.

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
In this example, we ran the practicum's paper test for a fund that holds SPY, SMCI, INTC, and TLT. The first run bought the shares, and the second run collared the SMCI and the INTC shares.

> __Key Takeaways:__
>
> * __The shares come first:__ The first ticket buys each ticker at its weight with limit orders at the mid price. Alpaca sells a call only when the account holds its shares, so the collars wait for the second run.
> * __A collar is a put bought and a call sold on the same shares:__ The put limits the loss below its strike, and the call caps the gain above its strike. On a volatile stock, the call can pay for the put.
> * __A collar trades gains for protection:__ The collars cut the maximum drawdown of the backtest and the CVaR of the loss in the stress test. In return, the fund gave up part of the gains of its two stocks.

___

## The Code
* The [src/Expert.jl](src/Expert.jl) file holds the `decide(...)` function of the collar fund.
* The [config/funds.toml](config/funds.toml) file holds the two funds, with their `expert_settings` tables.
* The other files are the practicum's code, data, and Alpaca server, as the practicum ships them.

### The Funds File on the Standard and Advanced Tracks
On the Standard and Advanced tracks, you write no `decide(...)` function. Each fund of `config/funds.toml` picks from a menu of choices, and the practicum's code builds the orders from those choices, with the functions that you complete in `src/Standard.jl` or `src/Advanced.jl`.

A menu fund splits its money into three sleeves: the equity sleeve holds stocks, the option sleeve trades options, and the fixed income sleeve holds bonds, bills, or USDG. Each fund makes one choice for each sleeve. A collar needs two options on the same shares, so a collar fund needs the Expert track.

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
option_tickers = ["APH", "FTV"]  # the stocks to sell calls on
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
