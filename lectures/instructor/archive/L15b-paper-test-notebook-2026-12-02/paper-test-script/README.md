# Example: Paper-Testing a Strategy
In this example, we paper-test one strategy for one day, as the practicum's paper test does. A Julia script runs the trading engine and writes the day's **ticket**, a list of limit orders. We place the orders with an AI assistant through our Alpaca server, or from the terminal through the Alpaca API.

> __Learning Objectives:__
>
> By the end of this example, you should be able to:
> * __Write the day's ticket:__ Run the trading engine for one day, and turn its target book, the target weight of each ticker, into limit orders priced at the middle of the latest bid and ask.
> * __Place the orders two ways:__ Place the ticket's orders with an AI assistant through our Alpaca server, or from the terminal through the Alpaca API. Approve each order before it is sent.
> * __Read the fills:__ Match each fill to its order by its tag, compare the paper fills with the engine's fills at the open, and sell the shares the paper test bought.

Let's get started!

___

## Setup and Prerequisites
The paper test trades in the paper account of the practicum, and it reads the same credentials file. This folder holds four things:

* The [run.jl](run.jl) script writes the tickets, reads the fills, and can send the orders from the terminal.
* The [settings.toml](settings.toml) file sets the strategy, and the fraction of the account's equity that the paper test invests.
* The [alpaca-mcp](alpaca-mcp) folder holds our Alpaca server, the Model Context Protocol (MCP) server that the AI assistant uses to place the orders.
* The `logs` folder holds the tickets and the fills. The first run makes it.

> __Safety checks:__ The script runs these checks before any request that changes the account. A failed check stops the run, and no order goes out:
> * __Paper endpoint only:__ The credentials file and the client must both use the paper endpoint, `https://paper-api.alpaca.markets/v2`.
> * __No practicum orders:__ The run stops if any order in the account's history has a tag that starts with `prac-`. The practicum counts every share in the account as the fund's. Once your practicum's paper test has started, follow this example in class without running it.
> * __Market open:__ The run stops while the market is closed, because the quotes that set the limit prices are stale.

Before you start, set up the course environment, your credentials, and an assistant:

1. __Install the course environment.__ Open a terminal at the root of the course repository, and run the command below.

   ```sh
   julia --project=. -e "import Pkg; Pkg.instantiate()"
   ```

2. __Check your credentials.__ The script and the server read `~/.alpaca/apidata.toml`, the credentials file that the practicum guide has you make. If you have not made it, copy `alpaca-mcp/conf/apidata-template.toml` to `~/.alpaca/apidata.toml`, and paste the key and secret from your [Alpaca paper dashboard](https://app.alpaca.markets/paper/dashboard/overview) between the quotes.
3. __Install an assistant.__ Install the [Claude Code](https://code.claude.com/docs/en/overview) or the [Codex](https://developers.openai.com/codex/cli) command-line tool. You need an assistant only for Version 1 of Task 2.

Run every command below from a terminal in this folder, `lectures/week-15/L15b/paper-test`, on a trading day after 10:00 AM ET. Right after the 9:30 AM ET open, some stocks have not traded yet, and the ticket leaves them out.

___

## Task 1: Write the Day's Ticket
In this task, we run the trading engine for one day and write its target book as a ticket of limit orders.

The `[strategy]` table of [settings.toml](settings.toml) sets the strategy, a picking rule and a weighting rule from [the strategy menu](../../L15a/strategies/CHEME-5660-L15a-Strategy-Menu-Fall-2026.ipynb). The default is the utility basket: the `"gamma by sector"` picking rule with the `"Cobb-Douglas"` weighting rule.

To paper-test another strategy, replace the values of `picking` and `weighting` in that table with names from the menu, for example `picking = "liquid gamma"` and `weighting = "equal weight"`.

```sh
julia --startup-file=no run.jl paper
```

The run does four things, in order:

* __Checks the account:__ The run stops unless the market is open and the account has no practicum order.
* __Reads the fills:__ The run cancels the open paper-test orders, and prints the fills of the latest ticket in `logs`. The first run has no ticket to read.
* __Decides:__ The run adds the closing prices since the last day of the course's price data, and runs the engine for one day, on the last close.
* __Writes the ticket:__ The paper test invests a budget of 10% of the account's equity, set by `equity_fraction = 0.10` in [settings.toml](settings.toml). Each order moves the shares that the paper test holds in one ticker to that ticker's target weight of the budget. The limit price of each order is the mid price, the average of the latest bid and ask, rounded to USD 0.01.

The run writes two files in the `logs` folder. The file `ticket-YYYY-MM-DD.toml` is the record that the next run reads, and `ticket-YYYY-MM-DD.md` is the ticket that an AI assistant reads. A second ticket on the same day ends in `-2`, a third in `-3`, and so on.

Each order of the ticket has a tag, `l15b-YYYYMMDD-NN`, which becomes the order's `client_order_id` in the account. For example, here is the first order of a ticket written on December 2, 2026:

````markdown
## Order 1: buy 1.437508 shares of APO at a limit of 126.49

Tag `l15b-20261202-01`. Reason: the target weight of APO is 1.80% of the budget, and the paper test holds 0.000000 shares of APO.

Tool: `submit_order`

```json
{
  "symbol": "APO",
  "side": "buy",
  "qty": 1.437508,
  "type": "limit",
  "limit_price": 126.49,
  "time_in_force": "day",
  "client_order_id": "l15b-20261202-01"
}
```
````

Each order is a `day` limit order, and its quantity can be a fraction of a share. A buy fills only at its limit price or lower, and a sell only at its limit price or higher. An order that has not filled by the close expires.

___

## Task 2: Place the Orders
In this task, we place the ticket's orders in the paper account, in one of two ways. Both ways send each order exactly as its ticket writes it, with its tag. Use one way for each ticket.

### Version 1: An AI Assistant and Our Alpaca Server
Start your assistant in this folder:

* __Claude Code:__ Run `claude`. Claude Code finds the `alpaca` server in [.mcp.json](.mcp.json) and asks whether to use it. Choose __Use this MCP server__, and type `/mcp` to check that the server is connected.
* __Codex:__ Run `codex`. If Codex asks whether to trust this folder, answer yes, so that Codex reads [.codex/config.toml](.codex/config.toml). Type `/mcp` to check that the server is connected.

Then type the request that `run.jl paper` printed. For the ticket of the example above, the request reads:

```text
Place the orders in logs/ticket-2026-12-02.md.
```

The assistant calls the `submit_order` tool once for each order, and asks for your approval before each call. Check that the quantity, the limit price, and the `client_order_id` of each call match the ticket. Then check what reached the account:

```text
List my open orders whose client_order_id starts with l15b-.
```

### Version 2: The Terminal and the Alpaca API
This way needs no AI assistant. The command below writes a new ticket from the latest quotes, such as `ticket-2026-12-02-2` after the ticket of Task 1, and then sends its orders through the Alpaca API:

```sh
julia --startup-file=no run.jl paper --send
```

For each order, the run prints one line, such as `Order 1 of 36, l15b-20261202-01: buy 1.437508 shares of APO at a limit of 126.49`, and asks `Send this order? [y/n]`. Type `y` to send the order or `n` to skip it.

___

## Task 3: Read the Fills and Close Out
In this task, we read the fills of the ticket, compare them with the engine's fills, and close out the paper test. The **close-out** sells every share that the paper test bought, so that the account holds no paper-test shares when the practicum starts.

Wait at least 30 minutes after you place the orders, so that some of them can fill. Then run the command below before 3:30 PM ET, so that the close-out's market orders can fill before the 4:00 PM ET close:

```sh
julia --startup-file=no run.jl closeout
```

The run cancels the open paper-test orders, so that no order fills after the run reads the fills. It then prints the fills of the latest ticket, matched to its orders by tag, and saves them as `logs/fills-YYYY-MM-DD.csv`.

The engine fills every order in full at the open of the order day. The table prints that open next to each paper fill price.

The last line, the wealth difference, adds up what each filled order cost compared with the engine's fill: its filled shares times the gap between the two prices. A positive difference means that the paper fills left less wealth than the engine's fills.

The run then writes the close-out's market orders to `logs/closeout-YYYY-MM-DD.md`. Place these orders the way you placed the ticket: type `Place the orders in logs/closeout-2026-12-02.md.` in your assistant, with the date of your close-out, or run `julia --startup-file=no run.jl closeout --send`.

The practicum's paper test repeats Tasks 1 and 2 on each trading day, with no close-out. Each run of its `run.jl paper` command reads the fills of the earlier ticket first, so that its books follow the account.

___

## Summary
In this example, we wrote the day's ticket for one strategy, placed its orders with an AI assistant or from the terminal, and read the fills by tag.

> __Key Takeaways:__
>
> * __The ticket separates the decision from the orders:__ The script runs the engine and writes every order, with its quantity, limit price, and tag. The assistant or the terminal only places the orders as written.
> * __Two ways place a ticket:__ The AI assistant calls the `submit_order` tool of our Alpaca server, and the terminal calls the Alpaca API. Both ways send each order as the ticket writes it, after you approve it.
> * __Tags tie each fill to its order:__ The next run reads the fills by tag, cancels the orders that did not fill, and compares the paper fills with the engine's fills at the open.

___

## The Code
* The [run.jl](run.jl) script checks the command, connects to the paper account, and runs the command.
* The [src/Helper.jl](src/Helper.jl) file holds the safety checks, the requests to the paper account, the ticket files, and the fills. The `paper_test_run(...)` function lists the steps of a run.
* The [alpaca-mcp](alpaca-mcp) folder holds our Alpaca server, with 74 tools that work with a paper account. Its `submit_order` tool places one stock order.
* The [scripts/check_paper.jl](scripts/check_paper.jl) file tests the helpers, both commands, and the server's `submit_order` tool against a fake paper account, with no network calls.

___

## Disclaimer and Risks
__This content is offered solely for training and informational purposes__. No offer or solicitation to buy or sell securities or derivative products or any investment or trading advice or strategy is made, given, or endorsed by the teaching team.

__Trading involves risk__. Carefully review your financial situation before investing in securities, futures contracts, options, or commodity interests. Past performance, whether actual or indicated by historical tests of strategies, is no guarantee of future performance or success.

Trading is generally inappropriate for someone with limited resources, investment or trading experience, or a low-risk tolerance. Only risk capital that is not required for living expenses should be used.

__You are fully responsible for any investment or trading decisions you make__. Such decisions should be based solely on evaluating your financial circumstances, investment or trading objectives, risk tolerance, and liquidity needs.
