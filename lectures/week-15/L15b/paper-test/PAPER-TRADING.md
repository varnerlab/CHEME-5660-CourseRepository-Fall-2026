# The Alpaca paper test

You will run one of your two funds in your own Alpaca paper account. The `run.jl paper` command writes a **ticket**, the day's orders. Each ticket order has a tag, such as `prac-20261203-01`, so that the next time you run the paper command, it can match the fill to the order.

## Set up your paper account

1. Start with a fresh Alpaca paper account: no positions, no open orders, and equity (the account's total value) of at least USD 99,000. If your account is not fresh, choose **Open New Paper Account** in the [Alpaca paper dashboard](https://app.alpaca.markets/paper/dashboard/overview). A new paper account starts with USD 100,000 and needs its own API key and secret, which the dashboard shows under **API Keys**, in the panel on the right side of the page. Use the key and secret of the paper account you will trade.
2. Copy the credentials template, [`alpaca-mcp/conf/apidata-template.toml`](alpaca-mcp/conf/apidata-template.toml), to `apidata.toml` in a folder named `.alpaca` in your home folder, and open the copy in VS Code. Finder cannot make a folder whose name starts with a dot, so run these commands in a terminal in the practicum folder.

   On a Mac:

   ```text
   mkdir -p ~/.alpaca
   cp alpaca-mcp/conf/apidata-template.toml ~/.alpaca/apidata.toml
   open -a "Visual Studio Code" ~/.alpaca/apidata.toml
   ```

   On Windows, in PowerShell, the default terminal of VS Code:

   ```text
   New-Item -ItemType Directory -Force -Path $HOME\.alpaca
   copy alpaca-mcp\conf\apidata-template.toml $HOME\.alpaca\apidata.toml
   code $HOME\.alpaca\apidata.toml
   ```

3. In the copy, replace the key and secret placeholders with the key and secret of your paper account, keep the paper endpoint as given, and save the file. Treat the key and secret like passwords. The `run.jl paper` command refuses a credentials file inside the practicum folder, so that a submission never carries your keys. To keep the file somewhere else, set the environment variable `ALPACA_CREDENTIALS` to the absolute path of the file. When the variable is not set, or is set to an empty value, the paper command and the Alpaca server read `~/.alpaca/apidata.toml`.
4. Set `deploy` in [`config/funds.toml`](config/funds.toml) to the name of the fund you chose after comparing the backtest and stress test, such as `"fund_a"`. In the paper test, the fund's equity is the equity of the whole paper account, so the fund's weights split the whole account. Use the same fund settings throughout the paper test so the report describes one fund.
5. Choose the type of the orders with the `order_type` line of `config/funds.toml`, above the first fund. The type applies to every order of every ticket, from the terminal and with an AI assistant.
   - The line `order_type = "limit"`, the default, makes each order a limit order. A limit order fills only at its limit price or better, so it may not fill. The limit price of a stock or an ETF is the middle of its bid and ask, or its latest trade when the stock has no bid and ask, rounded to the cent. The limit price of a one-leg option is the middle of its bid and ask, rounded to the option's price step in [Change or cancel an open order](#change-or-cancel-an-open-order), and at least one step. The limit price of an option order with two to four legs is the net of its legs' middle prices, each times its ratio, rounded to the cent, and the limit price of USDG is USD 1.00.
   - The line `order_type = "market"` makes each order a market order. A market order fills at the best price available when the order reaches the market, which can be far from the middle of the bid and the ask for an option.

   A `config/funds.toml` without the `order_type` line uses limit orders.

## Run and place a ticket

On each trading day of the paper test, run one of the two paper commands below from the practicum folder after 10:00 AM ET, while the market is open. The first time, the command checks for a fresh account.

Each later time, the command asks Alpaca to cancel the open orders of earlier tickets, waits up to 20 seconds for the cancels to finish, and records the fills of the orders that have finished. Then the command reads the positions, updates the fund's books, its record of cash, shares, USDG tokens, and option positions, and writes a new ticket using the latest prices and quotes. When a cancel has not finished within the 20 seconds, the command stops before it reads the positions. Run the paper command again in a minute. If the order stays open, cancel the order with the `run.jl orders cancel` command in [Change or cancel an open order](#change-or-cancel-an-open-order), and then run the paper command again.

Right after the 9:30 AM ET open, some stocks have not traded yet. When the fund trades or holds a stock with no trade yet that day, the command stops and asks you to run it again later.

A Standard or Advanced fund trades its equity and fixed income sleeves only on pick days. The paper test counts only the trading days on which the paper command writes a ticket. Its pick days are the first of those days, each of those days on which the market turns from rising to falling or back, and the day that comes `repick_interval` of those days after the last pick (`21` in `config/defaults.toml`). On the other days, the fund trades only its options sleeve and the shares that its covered calls need. Place every order of the first ticket, because the fund buys its stocks and bonds on that day.

When you run the paper command a second time on the same trading day, the new ticket holds the orders that take the account from its current positions to the fund's targets for that day, the stock and bond orders of a pick day included. An option order that filled in part keeps only its filled contracts, because a Standard or Advanced fund opens no new option on a ticker while it holds an option on that ticker.

The ticket adjusts the orders to what Alpaca accepts:
- When Alpaca does not list the fund's strike or expiration, the ticket moves the option to the nearest listed contract, or drops the order, and says which in the ticket's notes. The ticket searches the contracts that expire within 21 calendar days of the fund's expiration, and none before today, with a strike from 90% to 110% of the fund's strike. The ticket drops a spread whose two legs move to the same contract or to two expirations.
- An option order whose legs both close and open positions becomes two ticket orders, one for the legs that close and one for the legs that open, each with its own tag.
- The ticket rounds each quantity of shares, USDG tokens, or options down to a whole number, and leaves out an order that rounds to `0`. A sale of a whole long position keeps its exact quantity.
- Alpaca accepts the sale of a covered call only when the account already holds the shares, so a ticket that buys the shares of a covered call leaves out the call. Run the paper command again once those shares fill, and the new ticket sells the call.

### Place the ticket from the terminal

This way needs no AI assistant. The command below writes the ticket and then asks `y` or `n` before it sends each order. Open the Markdown ticket at the path printed in the terminal, and review each order before you answer. Answer `y` or `yes` to send the order. Any other answer skips the order.

```text
julia --project=. --startup-file=no run.jl paper --send
```

To send a ticket that `run.jl paper` already wrote, add the ticket's path to the command, as the paper command prints it. This command writes no new ticket. It sends only the newest ticket in `logs/paper`, and only until SPY first trades on the next trading day.

```text
julia --project=. --startup-file=no run.jl paper --send logs/paper/ticket-2026-12-03.md
```

### Place the ticket with an AI assistant

1. Write the ticket.

   ```text
   julia --project=. --startup-file=no run.jl paper
   ```

2. Open the Markdown ticket at the printed path. Review its orders, quantities, prices, and notes.
3. Start Claude Code or Codex in the practicum folder and enable the bundled `alpaca` server when prompted. Start the assistant after you save the credentials file, because the server reads the file when it starts. Ask the assistant to **place the orders in the ticket path printed by the command**. Confirm the tool calls for that ticket. See the [Alpaca server guide](alpaca-mcp/README.md) for the setup of each assistant.

The assistant's order tools add a row to `logs/paper/sent.csv` for each order with a `prac-` tag that they submit or replace, as `run.jl paper --send` does.

Place each ticket in one way, from the terminal or with the AI assistant, so that no order is sent twice. When you run the paper command again on the same day, the command cancels the open orders of the earlier tickets and gives the orders of the new ticket new tags.

## Change or cancel an open order

Each time you run the paper command, the command cancels the open orders of earlier tickets. To change or cancel an open order before the next time you run the paper command, use the `run.jl orders` command in a terminal in the practicum folder. Each change asks `y` or `n` first.

| Command | What it does |
|:--|:--|
| `julia --project=. --startup-file=no run.jl orders list` | Lists the open orders of the paper account: the tag, the symbol, the side, the quantity, the filled quantity, the type, the limit price, and Alpaca's status. |
| `julia --project=. --startup-file=no run.jl orders cancel <tag>` | Cancels the open order with that tag, waits up to 20 seconds, and prints Alpaca's status. |
| `julia --project=. --startup-file=no run.jl orders cancel all` | Cancels every open practicum order, an order whose tag starts with `prac-`. |
| `julia --project=. --startup-file=no run.jl orders price <tag> <limit price>` | Changes the limit price of a practicum order. |
| `julia --project=. --startup-file=no run.jl orders market <tag>` | Cancels a practicum order and sends the quantity that has not filled as a market order. |

The price and market commands give the new order a new tag: the tag of its ticket order with `-1`, `-2`, and so on added, such as `prac-20261203-02-1`. The report and the checker count the new order as part of its ticket order. For an order that has partly filled, the price command cancels the order and sends the quantity that has not filled as a new limit order.

The price command rounds the new price to the order's price step. The step is USD 0.01 for a stock, an ETF, or the net price of an option order with two to four legs, and USD 0.0001 for USDG. For an option order with one leg, the step is USD 0.05 below USD 3.00 and USD 0.10 at or above USD 3.00, or USD 0.01 on SPY, QQQ, and IWM. Only the net price of an order with two to four legs can be zero or negative, and a negative price is a credit: the price at which a credit spread sells.

When Alpaca does not answer in time, run the same command again. When the first try canceled the order but sent no new order, the second try sends the ticket's quantity, less what the ticket order and its replacements filled. The price and market commands change nothing for an order of a ticket that is not the newest ticket in `logs/paper`, because the newest ticket holds the orders that take the account to the fund's targets. The cancel command still cancels such an order.

## Read the paper results

Run the paper test on at least five distinct trading days. Your paper test needs at least one filled ticket order, in any sleeve of the fund. A filled ticket order has a positive filled quantity, and its tag, symbol, side, and ordered quantity match an order of a ticket. A replacement order, whose tag adds `-1`, `-2`, and so on to a ticket tag, counts with its ticket order when it has the symbols and the sides of its ticket order, and the ticket order and its replacements together fill no more than the ticket's quantity. A partly filled order counts once the paper command finds the order in a final state at Alpaca: filled, canceled, expired, rejected, or replaced. When the checker runs, `results/Report.md` says how many more trading days the paper test still needs, and whether it still needs a filled ticket order.

An option that expires, is assigned, or is exercised has no row in `logs/paper/fills.csv`. The next time you run the paper command, it reads the shares and the cash that the expiration, assignment, or exercise left in the account into the fund's books.

Each time you run the paper command, it records the fills of the earlier tickets, so the fills of your last ticket count only after you run the paper command once more. Wait for those orders to fill, run the paper command again, and do not place the orders of the new ticket.

```text
julia --project=. --startup-file=no run.jl report
```

Open `results/FundReport.html` in a web browser and compare the paper fills and the fund's wealth with the **Backtest** and **Stress test** sections. The **Paper test** section reads the tickets, `logs/paper/books.csv`, `logs/paper/fills.csv`, and `logs/paper/sent.csv`. The ledger, `logs/paper/ledger.csv`, credits distributions and USDG rewards, and charges dividends owed on shorts and interest on margin loans. A distribution is a cash payment, such as a dividend, that a stock or ETF makes to its holders. The fund's wealth in the report includes these credits and charges. Leave the files in `logs/paper` as the paper test wrote them.

## Start the paper test over

The files in `logs/paper` belong to one fund and one paper account. Keep the `deploy` line, the deployed fund's table in `config/funds.toml`, and the credentials file the same for the whole paper test. To continue the paper test in a new practicum folder, copy the whole `logs/paper` folder into it.

To start the paper test over, open a new paper account, put its key and secret in your credentials file, `~/.alpaca/apidata.toml` or the file that `ALPACA_CREDENTIALS` names, delete the `logs/paper` folder, and restart the AI assistant. Start over after you change `deploy` or the deployed fund's table, after you delete a file in `logs/paper`, or after you run the paper command with the key of another paper account.

## The files in logs/paper

Every date and time in these files is New York time, whatever the time zone of your computer.

| File | What it holds |
|:--|:--|
| `ticket-YYYY-MM-DD.md` | The ticket, for you and the AI assistant. Its title gives the date and the time the paper command wrote it. A later ticket on the same day ends in `-2`, `-3`, and so on. |
| `ticket-YYYY-MM-DD.toml` | The same ticket for the code. The next time you run the paper command, it reads this file to match the fills. Keep both ticket files. |
| `books.csv` | One row each time the paper command writes a ticket, written before the command sends any order. |
| `fills.csv` | One row for each order of an earlier ticket that Alpaca has filled, canceled, expired, rejected, or replaced, and one row for each order of an earlier day's ticket that never reached Alpaca. |
| `ledger.csv` | The income and charges that the paper account does not book: distributions, dividends owed on shorts, USDG rewards, and margin interest, and the reversal of a row that Alpaca later books itself. |
| `sent.csv` | One row for each order with a `prac-` tag that `run.jl paper --send` sent or skipped, that `run.jl orders` canceled or sent, or that the AI assistant's order tools sent to Alpaca, and for each of these orders that was refused. The [Alpaca server guide](alpaca-mcp/README.md) lists the refusals of the AI assistant's tools that add a row. An order that the paper command cancels when it starts, or that the AI assistant cancels, has no row. |
| `state.toml` | What the fund keeps between days. The `[values]` table holds each entry, and the `[types]` table holds the Julia type of each entry. The `[day_start]` table holds the state before the day's first ticket, for a second ticket on that day. Without the file, the fund starts with an empty state. |

| Column | What it holds |
|:--|:--|
| `books.csv` `date` | The trading day of the ticket, the date of SPY's latest trade. The checker counts the distinct dates. |
| `books.csv` `alpaca_equity` | The account's equity that Alpaca reports when the command runs (USD). |
| `books.csv` `income` | The sum of the ledger's distributions, USDG rewards, dividends owed, and their reversals (USD). |
| `books.csv` `interest` | The sum of the ledger's margin interest and its reversals (USD). |
| `books.csv` `fund_value` | The Alpaca equity plus the income minus the interest (USD). |
| `books.csv` `written` | The date and the time the paper command wrote the ticket, such as `2026-12-05 10:42:13`. A row from an earlier release leaves it empty. |
| `fills.csv` `date` | The date of the ticket that holds the tag, or the date Alpaca received an order without a ticket tag. |
| `fills.csv` `tag` | The order's tag, such as `prac-20261203-01`, or `prac-20261203-01-1` for a replacement order. |
| `fills.csv` `symbol`, `side` | The ticker, `USDG/USD`, or the option contracts, and `buy` or `sell` for each, separated by spaces. |
| `fills.csv` `ordered`, `filled` | The quantity of the ticket order and the quantity Alpaca filled: shares, tokens, contracts, or, for an option order with two to four legs, structures. |
| `fills.csv` `average_price` | Alpaca's average fill price (USD), or `0.0` with no fill. |
| `fills.csv` `status` | `filled`, `partially_filled`, `canceled`, `expired`, `rejected`, `replaced`, or `not placed`. |
| `fills.csv` `matched` | `true` when the order counts for its ticket order: the tag, the symbol and side of each leg, and the ordered quantity match the ticket, or the order is a replacement that matches by the rule in [Read the paper results](#read-the-paper-results). |
| `fills.csv` `received`, `filled_at` | The date and the time Alpaca received the order, and the date and the time of its fill as Alpaca records it, such as `2026-12-05 10:43:02`. The `filled_at` field is empty when Alpaca records no fill time. Both fields are empty for an order that was not placed and for a row from an earlier release. |
| `ledger.csv` `date` | The ex-date of a distribution or a dividend owed, and of its reversal; the date of Alpaca's interest entry for a reversal of margin interest; and each calendar day for a USDG reward or margin interest. The ledger books every day since the last ticket with the positions, cash, and USDG that the account holds when the command runs. |
| `ledger.csv` `kind` | `distribution`, `dividend owed`, `usdg reward`, `margin interest`, `distribution reversed`, `dividend owed reversed`, or `margin interest reversed`. |
| `ledger.csv` `symbol` | The ticker of the position for a dividend, `USDG` for a reward, and `USD` for margin interest. |
| `ledger.csv` `amount` | USD. A distribution or a reward is positive, a dividend owed is negative, and margin interest is a positive charge. A reversal has the opposite sign of its row. |
| `sent.csv` `date`, `time` | The date and the time of the action. |
| `sent.csv` `tag` | The order's tag. |
| `sent.csv` `symbol`, `side`, `qty` | The ticker, `USDG/USD`, or the contract of an option order with one leg, and the underlying of an option order with two to four legs; `buy` or `sell`; and the quantity: shares, tokens, contracts, or structures. |
| `sent.csv` `type`, `limit_price` | `limit` or `market`, and the limit price (USD), which is empty for a market order. |
| `sent.csv` `route` | `send` for `run.jl paper --send`, `orders` for `run.jl orders`, or `assistant` for the AI assistant's order tools. |
| `sent.csv` `status`, `message` | `sent`, with Alpaca's status of the order, such as `accepted`; `skipped`, with no message; `canceled`, with Alpaca's last status; or `refused`, with the reason that the order was not placed. |

| Ticket key | What it holds |
|:--|:--|
| `date`, `number` | The trading day of the ticket, and its number on that day: `1` for the first ticket, `2` for the second. |
| `written` | The date and the time the paper command wrote the ticket, such as `2026-12-05 10:42:13`. A ticket from an earlier release has no `written` key. |
| `notes` | The ticket's notes, such as an option moved to a listed contract or a dropped order. |
| `orders` | One table for each order, with the keys below. |
| `tag` | The prefix `prac-`, the date, and the order's number, counted across the day's tickets, such as `prac-20261203-01`. |
| `asset` | `stock` for a stock or ETF, `crypto` for USDG, or `option`. |
| `symbol`, `side`, `qty` | The ticker, `USDG/USD`, or the underlying of an option order; `buy` or `sell`; and the quantity: shares, tokens, or option structures. Each leg of an option order trades `qty` times its `ratio` contracts. |
| `type`, `limit_price` | `limit` or `market`, and the limit price (USD), which a market order leaves out. |
| `time_in_force` | `day` for a stock, ETF, or option order, and `gtc`, good until canceled, for USDG. |
| `tool` | The AI assistant's tool for the order: `submit_order`, `submit_crypto_order`, or `submit_option_order`. |
| `reason` | Why the fund makes the order. |
| `legs`, `intent` | For an option order: the contract `symbol`, the `side`, and the `ratio` of each leg, and `open` or `close` for all of its legs. |

| State entry | What it holds |
|:--|:--|
| `ξ_history` | The market signal of each trading day with a ticket, for the pick days. |
| `σ_m` | The market's volatility from `data/estimates.csv`, for minimum variance. |
| `call_lots` | The shares of each covered-call ticker, in lots of 100. |
| `equity_targets` | The share targets of the last pick day. |
| `wheel_stage` | The stage of each wheel ticker: `sell put`, `hold put`, `sell call`, or `hold call`. |
| `ewls_sums`, `ewls_through` | The six sums of the updated estimates for each ticker, and the last day they include. |
| other entries | The entries that an Expert `decide(...)` function keeps. |

## Margin and fixed income

The backtest, the stress test, and the paper test apply these rules to the fund's books, its record of cash, shares, USDG tokens, and option positions.

- **Maintenance requirement:** 30% of the long stock value plus 30% of the short stock value, plus the full value of any USDG, the stablecoin of the fixed income sleeve, because USDG cannot back a margin loan.
- **Margin call:** When the fund's equity falls below the maintenance requirement, margin-call orders sell long shares and buy back short shares, just enough to meet the requirement again. These orders come before the fund's own orders, and the paper ticket lists them first.
- **Margin interest:** The books charge 6.50% per year on the margin loan, for each calendar day.
- **Collateral:** SGOV and TLT shares can secure short options.
- **USDG:** The books credit USDG with a 7% annual reward. In the stress test, USDG can lose its USD 1.00 peg for part of a path.
- **USDG on margin:** For an Expert fund or a fund with `leverage` above `1.0`, the backtest and the stress test fill a USDG purchase that the cash does not cover with a margin loan. The margin-call orders sell only stock, so a fund that holds USDG and no stock stays below the maintenance requirement.

**A margin call after a 35% price fall.** A fund starts with USD 200,000 in stock and a USD 100,000 loan. The fund reaches the 30% maintenance requirement after the stock falls 28.6%. At a 35% fall, the stock is worth USD 130,000 and the fund's equity is USD 30,000. The fund must sell USD 30,000 in stock and use the proceeds to repay part of the loan. If the price then recovers fully, the fund ends near USD 84,000 before trading costs and interest. A fund that put USD 100,000 into the same stock with no loan ends at USD 100,000.
