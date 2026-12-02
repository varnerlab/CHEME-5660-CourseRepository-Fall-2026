# The Alpaca Server
This folder holds a [Model Context Protocol (MCP)](https://modelcontextprotocol.io) server that connects an AI assistant, either the [Claude Code command-line tool](https://code.claude.com/docs/en/overview) or the [Codex command-line tool](https://developers.openai.com/codex/cli), to your [Alpaca paper trading account](https://docs.alpaca.markets/docs/paper-trading). In the paper test, the assistant uses this server to place the orders of the day's ticket.

The [paper-trading guide](../PAPER-TRADING.md) walks through the whole paper test. This file covers the server.

___

## Setup
1. __Add your credentials.__ Follow the [paper-trading guide](../PAPER-TRADING.md#set-up-your-paper-account) to copy `conf/apidata-template.toml` to `~/.alpaca/apidata.toml`, and paste the key and secret from your [Alpaca paper dashboard](https://app.alpaca.markets/paper/dashboard/overview) between the quotes. The `run.jl paper` command reads the same file. To keep the file somewhere else, set `ALPACA_CREDENTIALS` to its absolute path. Start your assistant after you save the file, because the server reads the file when it starts.
2. __Install an assistant.__ Install the Claude Code or the Codex command-line tool. Claude Code needs a Claude plan or a Claude Console account. Codex needs a ChatGPT plan or an OpenAI API key.

The server works only with paper accounts: it refuses a credentials file whose endpoint is not `https://paper-api.alpaca.markets/v2`. It also refuses a credentials file inside the practicum folder, so that a commit or a submission never carries your keys. The server never sends your key and secret to the assistant.

Open a terminal in the practicum folder, the folder above this one, and start your assistant:

* __Claude Code:__ Run `claude`. Claude Code finds the `alpaca` server in the practicum folder's `.mcp.json` and asks whether to use it. Choose __Use this MCP server__, and type `/mcp` to check that the server is connected.
* __Codex:__ Run `codex`. If Codex asks whether to trust the practicum folder, answer yes, so that Codex reads the practicum folder's `.codex/config.toml`. Type `/mcp` to check that the server is connected.

___

## Placing a Ticket
The `run.jl paper` command writes the day's ticket to `logs/paper/` in the practicum folder, and prints the line to type into the assistant:

```text
Place the orders in logs/paper/ticket-2026-11-30.md.
```

Claude Code and Codex ask you to approve each tool call before the order is sent. Each order of the ticket names its MCP tool and its arguments. The `client_order_id` of each order is its tag, and the next `run.jl paper` matches each fill to the ticket by that tag. The report marks a fill as Not matched when its tag, symbol, side, or ordered quantity differs from the ticket.

___

## The Tools
The `submit_order`, `submit_option_order`, and `submit_crypto_order` tools place orders for stocks and ETFs, option contracts, and USDG. The other tools read the account, the positions, the orders, and the market data, so you can also ask the assistant about your account in plain English. The tools for stocks outside the US, company logos, and bond prices need a paid market-data subscription, and they return an error on a free paper account.

___

## Disclaimer and Risks
__This content is offered solely for training and informational purposes__. No offer or solicitation to buy or sell securities or derivative products or any investment or trading advice or strategy is made, given, or endorsed by the teaching team.

__Trading involves risk__. Carefully review your financial situation before investing in securities, futures contracts, options, or commodity interests. Past performance, whether actual or indicated by historical tests of strategies, is no guarantee of future performance or success.

__You are fully responsible for any investment or trading decisions you make__. Such decisions should be based solely on evaluating your financial circumstances, investment or trading objectives, risk tolerance, and liquidity needs.
