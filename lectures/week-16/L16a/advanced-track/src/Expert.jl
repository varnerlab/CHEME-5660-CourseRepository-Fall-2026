# Practicum Expert: write the decide function below.
# The backtest, the stress test, and the paper test call the decide function once each trading day. The decide
# function reads today's market view, the fund's books, and the fund's expert_settings from config/funds.toml, and
# returns the fund's orders for today. Each test drops any order that breaks a rule of the broker, with a note that
# says why, and fills the others. The check_orders function in src/Menu.jl lists the rules.
#
# The functions, in the order of this file:
#   1. decide   the orders of an Expert fund for today
#
# Names used in this file, with their units:
#   view            MarketView        what the fund can see today: the closes, the price history, the T-bill rate, the
#                                     listed expirations, and the estimates of each ticker (see src/Types.jl)
#   book            Book              the fund's books: the cash (USD), the shares of each ticker, the USDG tokens, and
#                                     the option positions (see src/Types.jl)
#   settings        Dict              the fund's expert_settings table from config/funds.toml
#   state           Dict{String,Any}  what decide keeps from one day to the next
#   rebalance       Bool              true when the example trades SPY and TLT back to their weights today
#   last_rebalance  Date              the date of the example's last rebalance, kept in state
#   open_calls      Int               the TLT call contracts that the fund has sold and not closed
#   option          OptionPosition    one option position in the books (see src/Types.jl)
#   tlt_shares      Float64           the TLT shares that the fund holds after today's stock orders
#   stocks          NamedTuple        the value of the long and of the short stock and ETF positions (USD)
#   equity          Float64           the fund's equity at today's closes (USD)
#   spy_weight      Float64           share of the equity in SPY; TLT holds the rest (fraction)
#   tickers         Vector{String}    the ETFs of the example, "SPY" and "TLT"
#   weights         Vector{Float64}   the target weight of SPY and of TLT (fraction)
#   price           Float64           today's close of an ETF (USD per share)
#   target          Float64           the whole shares of an ETF that the fund holds after the rebalance
#   change          Float64           the shares to buy; a negative change is the shares to sell
#   sales           Vector{Order}     the orders that sell shares
#   purchases       Vector{Order}     the orders that buy shares
#   calls           Vector{Order}     the order that sells the covered calls, or an empty list
#   contracts       Float64           the call contracts to sell, one for each 100 TLT shares (a whole number)
#   step            Float64           the gap between two listed strikes near today's close of TLT (USD per share)
#   strike          Float64           the strike of the calls (USD per share)
#   expiration      Date              the last day of the calls
#   leg             Leg               the option leg of the call order (see src/Types.jl)
#
# Julia notes for this file:
#   haskey(table, key)          is true when the Dict table has an entry named key
#   state["key"]                the entry key of a Dict; state["key"] = x sets it
#   year(date), month(date)     the year and the month of a date (the Dates package)
#   a && b                      is true when both a and b are true
#   book.options[k]             option position k in the books; option.contracts is the contracts of that position
#   get(table, key, default)    the entry key of a Dict, or default when the Dict has no such entry
#   Order[]                     an empty list of orders; return Order[] trades nothing today
#   stock_values(book, view)    the value of the long and of the short stock and ETF positions, from src/Book.jl
#   ticker_close(view, ticker)  today's close of a ticker, from src/Book.jl
#   Float64(x)                  turns a whole number, such as 1, into the number 1.0
#   floor(x), ceil(x)           round x down, or up, to a whole number
#   Order(:stock, "SPY", :buy, 10.0, Leg[], "", "reason")   an order that buys 10 shares of SPY (see src/Types.jl)
#   push!(list, x)              adds x at the end of list
#   strike_step(price)          the gap between two listed strikes for a stock price, from src/Pricing.jl
#   nearest_expiration(view.expirations, view.date, 30)   the listed expiration closest to 30 days from today, from
#                               src/Pricing.jl
#   Leg("TLT", :call, 95.0, expiration, :sell, 1)   a leg that sells one TLT call with a strike of USD 95
#   Order(:option, "TLT", :sell, 4.0, [leg], "", "reason")   an option order that sells 4 contracts of the leg
#   Order(:option, "SPY", :buy, 1.0, [leg_1, leg_2], "", "reason")   an option order of two legs, such as a vertical
#                               spread that buys a call (leg_1) and sells a call with a higher strike (leg_2)
#   vcat(a, b, c)               joins lists into one list
#
# How to start: the TODO comment in decide gives the code of an example design. Replace the
# error("Complete decide: ...") line with that code, without the # in front, to run the example. Then change the
# code of decide to your own design. Keep the function name, the arguments, and the return type.
#
# Save your code, then run from the practicum folder:
# julia --project=. --startup-file=no check_submission.jl

"""
    decide(view::MarketView, book::Book, settings::Dict, state::Dict{String,Any}) -> Vector{Order}

Build the orders of an Expert fund for today. The example design holds `spy_weight` of the fund's equity in SPY and
the rest in TLT, and trades back to those weights on the first trading day of each month. It also sells covered
calls on its TLT shares, so that the example trades all three sleeves: equity, fixed income, and options.

### Arguments

- `view`: Today's market view: the closes, the price history up to today, the T-bill rate, the listed expirations,
  and the estimates of each ticker (see `MarketView` in `src/Types.jl`).
- `book`: The fund's books after today's settlement and any margin call: the cash, the shares, the USDG tokens, and
  the option positions (see `Book` in `src/Types.jl`).
- `settings`: The fund's `expert_settings` table from `config/funds.toml`. The example reads `settings["spy_weight"]`,
  the share of the equity in SPY, from `0.0` to `1.0`.
- `state`: What the function keeps from one day to the next. It starts empty on the first day of each run, and each
  test keeps its own entry `"margin_shortfall"` there. Each entry must be text, a whole number, a number, `true` or
  `false`, or a date, or a list or a table of these, so that the paper test can keep the entry between runs. The
  example keeps `state["last_rebalance"]`, the date of its last rebalance.

### Returns

- Today's orders, as a list of `Order` objects (see `src/Types.jl`), in the order the test fills them. The
  empty list `Order[]` trades nothing.

### Method

The example rebalances on the first trading day of each calendar month in the run. It values the fund's equity at
today's closes. The target of SPY is `floor(spy_weight × equity / price)` whole shares, and the target of TLT is
`floor((1 - spy_weight) × equity / price)` whole shares, but at least 100 shares for each open TLT call. Each order
trades the difference between the target and the shares in the books, and the sales come first, so that they bring
in the cash the purchases use. The half-spreads on the fills can leave the cash slightly negative.

On a day with no open TLT call, the example sells one call for each 100 TLT shares. The strike is 5% above today's
close, rounded up to the next listed strike, and the expiration is the listed expiration closest to 30 days from
today. The calls come after the purchases, so that the TLT shares cover them. In the paper test, the ticket leaves
out a call until the account holds the TLT shares, and the first run after the shares fill sells the call.

### Course references

Covered calls, from the options lectures. The fixed weights of SPY and TLT use no method from the lectures.
"""
function decide(view::MarketView, book::Book, settings::Dict, state::Dict{String,Any})::Vector{Order}

    # TODO: Rebalance to spy_weight of the equity in SPY and the rest in TLT on the first trading day of each
    # month, and sell covered calls on the TLT shares.
    # Replace the error line below with these 85 lines:
    #     # Rebalance on the first day of the run, and on the first trading day of each new month -
    #     rebalance = true;
    #     if haskey(state, "last_rebalance")
    #         last_rebalance = state["last_rebalance"];
    #         if year(view.date) == year(last_rebalance) && month(view.date) == month(last_rebalance)
    #             rebalance = false;
    #         end
    #     end
    #
    #     # Count the TLT calls that the fund has sold and not closed. The books store the contracts of a sold call as a
    #     # negative number -
    #     open_calls = 0;
    #     for k ∈ 1:length(book.options)
    #         option = book.options[k];
    #         if option.underlying == "TLT" && option.kind == :call && option.contracts < 0
    #             open_calls = open_calls - option.contracts;
    #         end
    #     end
    #
    #     # The TLT shares in the books. A rebalance changes this number below -
    #     tlt_shares = get(book.shares, "TLT", 0.0);
    #
    #     # On a rebalance day, trade each ETF to its target in whole shares. The sales come first, so that they bring
    #     # in the cash the purchases use -
    #     sales = Order[];
    #     purchases = Order[];
    #     if rebalance
    #
    #         # The fund's equity at today's closes: the cash, plus the long shares, less the short shares -
    #         stocks = stock_values(book, view);
    #         equity = book.cash + stocks.long - stocks.short;
    #
    #         # The target weight of each ETF: spy_weight in SPY, and the rest in TLT -
    #         spy_weight = Float64(settings["spy_weight"]);
    #         tickers = ["SPY", "TLT"];
    #         weights = [spy_weight, 1.0 - spy_weight];
    #
    #         for k ∈ 1:length(tickers)
    #
    #             # The target of the ETF in whole shares -
    #             price = ticker_close(view, tickers[k]);
    #             target = floor(weights[k] * equity / price);
    #
    #             # Keep at least 100 TLT shares for each open call, so that every call stays covered -
    #             if tickers[k] == "TLT"
    #                 if target < 100.0 * open_calls
    #                     target = 100.0 * open_calls;
    #                 end
    #                 tlt_shares = target;
    #             end
    #
    #             # Trade the difference between the target and the shares in the books -
    #             change = target - get(book.shares, tickers[k], 0.0);
    #             if change < 0.0
    #                 push!(sales, Order(:stock, tickers[k], :sell, -change, Leg[], "", "monthly rebalance"));
    #             elseif change > 0.0
    #                 push!(purchases, Order(:stock, tickers[k], :buy, change, Leg[], "", "monthly rebalance"));
    #             end
    #         end
    #
    #         # Keep the date of today's rebalance -
    #         state["last_rebalance"] = view.date;
    #     end
    #
    #     # When the fund has no open TLT call, sell one covered call for each 100 TLT shares -
    #     calls = Order[];
    #     contracts = floor(tlt_shares / 100.0);
    #     if open_calls == 0 && contracts >= 1.0 && length(view.expirations) > 0
    #
    #         # The strike: 5% above today's close, rounded up to the next listed strike -
    #         price = ticker_close(view, "TLT");
    #         step = strike_step(price);
    #         strike = step * ceil(1.05 * price / step);
    #
    #         # The expiration: the listed expiration closest to 30 days from today -
    #         expiration = nearest_expiration(view.expirations, view.date, 30);
    #
    #         # One leg that sells one call. The order sells the leg once for each contract -
    #         leg = Leg("TLT", :call, strike, expiration, :sell, 1);
    #         push!(calls, Order(:option, "TLT", :sell, contracts, [leg], "", "covered call"));
    #     end
    #
    #     # Return the sales, then the purchases, then the calls, so that the fund holds the TLT shares before it sells
    #     # the calls -
    #     return vcat(sales, purchases, calls);
    error("Complete decide: rebalance SPY and TLT each month and sell calls on TLT, as in the TODO above.");
end
