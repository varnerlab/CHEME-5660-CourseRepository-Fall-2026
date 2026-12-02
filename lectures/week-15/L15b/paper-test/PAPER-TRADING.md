# The Alpaca paper test

You will run one of your two funds in your own Alpaca paper account. The `run.jl paper` command writes a **ticket**, the day's orders and their limit prices. Each ticket order has a tag so that the next run can match the fill to the order.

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

3. In the copy, replace the key and secret placeholders with the key and secret of your paper account, keep the paper endpoint as given, and save the file. Treat the key and secret like passwords. The `run.jl paper` command refuses a credentials file inside the practicum folder, so that a submission never carries your keys.
4. Set `deploy` in [`config/funds.toml`](config/funds.toml) to the name of the fund you chose after comparing the backtest and stress test, `"fund_a"` or `"fund_b"`. Use the same fund settings throughout the paper test so the report describes one fund.

## Run and place a ticket

On each trading day of the paper test, run one of the two paper commands below from the practicum folder after 10:00 AM ET, while the market is open. Right after the 9:30 AM ET open, some stocks have not traded yet, and the run leaves them out. The first run checks for a fresh account. Each later run asks Alpaca to cancel the open orders of earlier tickets, reads confirmed fills and positions, and updates the fund's books, its record of cash, shares, USDG tokens, and option positions. The run then writes a new ticket using the latest prices and quotes.

When Alpaca does not list the fund's strike or expiration, the ticket moves the option to the nearest listed contract and records the change, or explains why it dropped the order. Alpaca accepts the sale of a covered call only when the account already holds the shares, so a ticket that buys the shares of a covered call leaves out the call. Run the paper command again once those shares fill, and that run sells the call.

### Place the ticket from the terminal

This way needs no AI assistant. Run the command below. Open the Markdown ticket at the path printed in the terminal. Review each order and answer `y` to send the order or `n` to skip it.

```text
julia --project=. --startup-file=no run.jl paper --send
```

### Place the ticket with an AI assistant

1. Write the ticket.

   ```text
   julia --project=. --startup-file=no run.jl paper
   ```

2. Open the Markdown ticket at the printed path. Review its orders, quantities, limit prices, and notes.
3. Start Claude Code or Codex in the practicum folder and enable the bundled `alpaca` server when prompted. Start the assistant after you save the credentials file, because the server reads the file when it starts. Ask the assistant to **place the orders in the ticket path printed by the command**. Confirm the tool calls for that ticket. See the [Alpaca server guide](alpaca-mcp/README.md) for the setup of each assistant.

Use one way to place a ticket. A second run on the same day asks Alpaca to cancel the open orders of earlier tickets and writes a new ticket with new tags.

## Read the paper results

Run the paper test on at least five distinct trading days. Your paper test needs at least one filled ticket order, in any sleeve of the fund. A filled ticket order has a positive filled quantity, and its tag, symbol, side, and ordered quantity match an order of a ticket. A partial fill counts once Alpaca confirms the quantity. When the checker runs, `results/Report.md` says how many more trading days the paper test still needs, and whether it still needs a filled ticket order.

Each run records the fills of the earlier tickets, so the fills of your last ticket count only after one more run. Wait for those orders to fill, run the paper command again, and do not place the orders of the new ticket.

```text
julia --project=. --startup-file=no run.jl report
```

Open `results/FundReport.html` in a web browser and compare the paper fills and the fund's wealth with the **Backtest** and **Stress test** sections. The paper section reads `logs/paper/fills.csv` and `logs/paper/books.csv`. The ledger, `logs/paper/ledger.csv`, credits distributions and USDG rewards, and charges dividends owed on shorts and interest on margin loans. A distribution is a cash payment, such as a dividend, that a stock or ETF makes to its holders. The fund's wealth in the report includes these credits and charges. Leave the files in `logs/paper` as the paper test wrote them.

## Margin and fixed income

The backtest, the stress test, and the paper test apply these rules to the fund's books, its record of cash, shares, USDG tokens, and option positions.

- **Maintenance requirement:** 30% of the long stock value plus 30% of the short stock value, plus the full value of any USDG, the stablecoin of the fixed income sleeve, because USDG cannot back a margin loan.
- **Margin call:** When the fund's equity falls below the maintenance requirement, margin-call orders sell long shares and buy back short shares, just enough to meet the requirement again. These orders come before the fund's own orders, and the paper ticket lists them first.
- **Margin interest:** The books charge 6.50% per year on the margin loan, for each calendar day.
- **Collateral:** SGOV and TLT shares can secure short options.
- **USDG:** The books credit USDG with a 7% annual reward. In the stress test, USDG can lose its USD 1.00 peg for part of a path.

**A margin call after a 35% price fall.** A fund starts with USD 200,000 in stock and a USD 100,000 loan. The fund reaches the 30% maintenance requirement after the stock falls 28.6%. At a 35% fall, the stock is worth USD 130,000 and the fund's equity is USD 30,000. The fund must sell USD 30,000 in stock and use the proceeds to repay part of the loan. If the price then recovers fully, the fund ends near USD 84,000 before trading costs and interest. A fund that put USD 100,000 into the same stock with no loan ends at USD 100,000.
