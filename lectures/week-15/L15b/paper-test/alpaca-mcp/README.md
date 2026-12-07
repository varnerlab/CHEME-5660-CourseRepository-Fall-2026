# The Alpaca Server
This folder holds a [Model Context Protocol (MCP)](https://modelcontextprotocol.io) server that connects an AI assistant, either the [Claude Code command-line tool](https://code.claude.com/docs/en/overview) or the [Codex command-line tool](https://developers.openai.com/codex/cli), to your [Alpaca paper trading account](https://docs.alpaca.markets/docs/paper-trading). In the paper test, the assistant uses this server to place the orders of each ticket.

The [paper-trading guide](../PAPER-TRADING.md) walks through the whole paper test. This file covers the server.

___

## Setup
1. __Add your credentials.__ Follow the [paper-trading guide](../PAPER-TRADING.md#set-up-your-paper-account) to copy `conf/apidata-template.toml` to `~/.alpaca/apidata.toml`, and paste the key and secret from your [Alpaca paper dashboard](https://app.alpaca.markets/paper/dashboard/overview) between the quotes. The `run.jl paper` command reads the same file. To keep the file somewhere else, set the environment variable `ALPACA_CREDENTIALS` to its absolute path. Start your assistant after you save the file, because the server reads the file when it starts.
2. __Install an assistant.__ Install the Claude Code or the Codex command-line tool. Claude Code needs a Claude plan or a Claude Console account. Codex needs a ChatGPT plan or an OpenAI API key.

The server works only with paper accounts: it refuses a credentials file whose endpoint is not `https://paper-api.alpaca.markets/v2`. It also refuses a credentials file inside the practicum folder, so that a commit or a submission never carries your keys. The server never sends your key and secret to the assistant.

Open a terminal in the practicum folder, the folder above this one, and start your assistant:

* __Claude Code:__ Run `claude`. Claude Code finds the `alpaca` server in the practicum folder's `.mcp.json` and asks whether to use it. Choose __Use this MCP server__, and type `/mcp` to check that the server is connected.
* __Codex:__ Run `codex`. If Codex asks whether to trust the practicum folder, answer yes, so that Codex reads the practicum folder's `.codex/config.toml`. Type `/mcp` to check that the server is connected.

The files `alpaca-mcp/.mcp.json` and `alpaca-mcp/.codex/config.toml` start the same server when you start the assistant in this folder instead.

___

## Placing a Ticket
The `run.jl paper` command writes a ticket to `logs/paper/` in the practicum folder, and prints the line to type into the assistant:

```text
Place the orders in logs/paper/ticket-2026-11-30.md.
```

Claude Code and Codex ask you to approve each tool call before the order is sent. Each order of the ticket, a **ticket order**, names its MCP tool and its arguments. Each order's `client_order_id` argument is its tag, and the next `run.jl paper` matches each fill to the ticket by that tag. An order with a ticket order's tag is matched when it has that ticket order's symbol, side, and quantity. A replacement order, whose tag adds `-1`, `-2`, and so on to a ticket tag, matches by the rule in the [paper-trading guide](../PAPER-TRADING.md#read-the-paper-results). The report marks other practicum orders as Not matched.

The order tools keep a record of each practicum order, an order whose `client_order_id` starts with `prac-`. Each time the `submit_order`, `submit_option_order`, `submit_crypto_order`, or `replace_order` tool sends a practicum order to Alpaca, the tool adds a row to `logs/paper/sent.csv` in the practicum folder. The row has the route `assistant` and the status `sent` with Alpaca's status of the order, or `refused` with the reason that the order was not placed. The `replace_order` tool also adds a `refused` row when it refuses a practicum order for a reason in the next paragraph. The [paper-trading guide](../PAPER-TRADING.md#the-files-in-logspaper) describes each column. The cancel tools add no row.

The `replace_order` tool changes an open order. For a practicum order, leave out the tool's `client_order_id` and `qty` arguments, so that the new order gets the ticket tag with the next number added, such as `prac-20261203-02-1`, keeps the order's quantity, and counts with its ticket order. The tool refuses any other tag or quantity for a practicum order, and it refuses a tag that starts with `prac-` for any other order. The tool also refuses a practicum order that has partly filled, because a replacement could buy or sell more than the ticket asks. To change such an order, use the `run.jl orders price` command for a limit order, or the `run.jl orders market` command for a market order, in the [paper-trading guide](../PAPER-TRADING.md#change-or-cancel-an-open-order). Each command cancels the order, waits for the cancel, and sends the quantity that has not filled as a new order.

The `submit_option_order` tool places an option order with one to four legs. The limit price of an option order with two to four legs is the net price of one structure, one set of its legs at their ratios, and a negative price is a credit. The `submit_option_order` tool takes a `qty` from 1 to 1000 and a `ratio` from 1 to 100 for each leg, and each leg trades `qty` times its `ratio` contracts.

___

## The Tools
The `submit_order`, `submit_option_order`, and `submit_crypto_order` tools place orders for stocks and ETFs, option contracts, and USDG. Most other tools read the account, the positions, the orders, and the market data, so you can also ask the assistant about your account in plain English. The tools for stocks outside the US, company logos, and bond prices need a paid market-data subscription, and they return an error on a free paper account.

___

## Disclaimer and Risks
__This content is offered solely for training and informational purposes__. No offer or solicitation to buy or sell securities or derivative products or any investment or trading advice or strategy is made, given, or endorsed by the teaching team.

__Trading involves risk__. Carefully review your financial situation before investing in securities, futures contracts, options, or commodity interests. Past performance, whether actual or indicated by historical tests of strategies, is no guarantee of future performance or success.

__You are fully responsible for any investment or trading decisions you make__. Such decisions should be based solely on evaluating your financial circumstances, investment or trading objectives, risk tolerance, and liquidity needs.
