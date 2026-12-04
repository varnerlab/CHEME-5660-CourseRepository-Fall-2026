# src/Expert.jl: the decide function of the collar fund in this example.
#
# WHAT THIS FILE IS
# In the practicum's Expert track, you write one function, decide(...), that chooses a fund's orders for one trading
# day. This file holds the decide function of our collar fund. It replaces the example in the practicum's own
# src/Expert.jl, which holds SPY and TLT and sells covered calls on TLT.
#
# WHO CALLS decide(...)?
# You never call decide(...) yourself. The practicum's code calls it once for each trading day:
#   julia --project=. --startup-file=no run.jl backtest   calls it for each trading day from 2025-01-02 to
#                                                         2026-11-24, first for fund A and then for fund B
#   julia --project=. --startup-file=no run.jl stress     calls it for each trading day of each of the 200 synthetic
#                                                         markets of the stress test, for each fund
#   julia --project=. --startup-file=no run.jl paper      calls it once, for today, for the fund that the deploy line
#                                                         of config/funds.toml names (fund A)
# Each call hands decide(...) four inputs:
#   view       what the fund can see today: the latest closing prices, the price history, and the listed expirations
#              of the options
#   book       what the fund holds today: its cash, its shares of each ticker, and its options
#   settings   the fund's settings, from its expert_settings table in config/funds.toml
#   state      a notepad that the practicum's code keeps for the fund from one trading day to the next
# The decide function returns the fund's orders for the day. The practicum's code checks each order. Then the
# backtest and the stress test fill the orders, and the paper test writes them to the day's ticket, the file of
# orders that you place in the paper account.
#
# ONE FUNCTION, TWO FUNDS
# Both funds in config/funds.toml run this same function. They differ only in their settings: fund A lists SMCI and
# INTC in collar_tickers, and fund B lists no ticker there. The backtest runs fund A with fund A's settings, and then
# runs fund B with fund B's settings. Each fund keeps its own cash, shares, options, and notepad.
#
# WHAT THE FUND DOES
# 1. On the first trading day of each month, the fund trades shares only. It buys or sells the shares of each ticker,
#    so that each ticker holds its weight of the fund's money: 40% in SPY, 10% in SMCI, 10% in INTC, and 40% in TLT.
# 2. On every other trading day, the fund trades options only. It collars the shares of each stock in collar_tickers
#    that has no open option. For each 100 shares, it buys one put below today's price and sells one call above it,
#    and both options expire on the same day. The put limits the loss on the shares, and the call caps the gain and
#    pays for the put.
# Because the shares come in the first run and the options in a later run, the first paper run buys the shares, and
# the second paper run, after the shares fill, collars them, on the same day or a later one.
#
# THE FUNCTIONS IN THIS FILE
#   1. decide             the fund's orders for today; the practicum's code calls this function
#   2. rebalance_orders   the orders that trade each ticker back to its weight; decide calls this function
#   3. collar_orders      the two orders that collar the shares of one stock; decide calls this function
#
# JULIA NOTES FOR THIS FILE
#   settings["moneyness"]       the entry moneyness of the fund's settings
#   String.(list), Float64.(list)   turn each entry of a list into text, or into a number
#   haskey(state, "key")        is true when the notepad has an entry named key
#   year(date), month(date)     the year and the month of a date
#   get(book.shares, "SMCI", 0.0)   the SMCI shares that the fund holds, or 0.0 when it holds none
#   book.options[k]             option k that the fund holds; book.options[k].underlying is its stock, such as "SMCI"
#   ticker_close(view, "SMCI")  today's closing price of SMCI (USD per share), from src/Book.jl
#   stock_values(book, view)    the value of the shares that the fund owns (.long) and owes (.short), from src/Book.jl
#   floor(x), ceil(x)           round x down, or up, to a whole number
#   Order[]                     an empty list of orders
#   push!(orders, order)        adds an order at the end of the list orders
#   vcat(a, b)                  joins two lists into one list
#   Order(:stock, "SPY", :buy, 10.0, Leg[], "", "monthly rebalance")
#                               an order that buys 10 shares of SPY; the "" leaves the tag to the practicum's code,
#                               and the last text is the reason that the ticket and the report show
#   Leg("SMCI", :put, 23.0, expiration, :buy, 1)
#                               one option of an option order: buy SMCI puts with a strike of USD 23
#   Order(:option, "SMCI", :buy, 3.0, [leg], "", "collar: buy the put")
#                               an option order that buys 3 contracts of the leg; one contract covers 100 shares
#   strike_step(price)          the gap between two listed strikes near a price (USD per share), from src/Pricing.jl
#   nearest_expiration(view.expirations, view.date, 30)
#                               the listed expiration closest to 30 days from today, from src/Pricing.jl

"""
    decide(view::MarketView, book::Book, settings::Dict, state::Dict{String,Any}) -> Vector{Order}

Choose the collar fund's orders for today. The practicum's code calls this function once for each trading day.

### Arguments

- `view`: What the fund can see today: the latest closing prices, the price history, and the listed expirations of
  the options (see `MarketView` in `src/Types.jl`).
- `book`: What the fund holds today: its cash, its shares of each ticker, and its options (see `Book` in
  `src/Types.jl`).
- `settings`: The fund's `expert_settings` table from `config/funds.toml`. The function reads five settings:
  `tickers`, the tickers that the fund holds, such as `["SPY", "SMCI", "INTC", "TLT"]`; `weights`, the weight of
  each ticker, such as `[0.40, 0.10, 0.10, 0.40]`; `collar_tickers`, the stocks to collar, such as
  `["SMCI", "INTC"]`, or `[]` for no collar; `moneyness`, how far the strikes sit from today's price, such as `0.10`
  for 10%; and `days_to_expiration`, the days from today to the expiration of a new collar, such as `30`.
- `state`: A notepad that the practicum's code keeps for the fund from one trading day to the next. The function
  keeps one entry there, `state["last_rebalance"]`, the date on which it last traded shares.

### Returns

- Today's orders, as a list of `Order` objects (see `src/Types.jl`). The empty list `Order[]` trades nothing.

### Method

1. On the first trading day of each month, and on the first day of a run, return the orders of
   `rebalance_orders(...)`, which trade each ticker back to its weight. On the first day, a fund that already holds
   shares of every ticker skips this step, so that a second paper run on the same day collars the shares.
2. On every other day, return the orders of `collar_orders(...)` for each stock in `collar_tickers`.

### Course references

Covered calls and protective puts, from the options lectures. The fixed weights of the tickers use no method from the
lectures.
"""
function decide(view::MarketView, book::Book, settings::Dict, state::Dict{String,Any})::Vector{Order}

    # Read the fund's five settings from its expert_settings table in config/funds.toml -
    tickers = String.(settings["tickers"]);                 # the tickers that the fund holds
    weights = Float64.(settings["weights"]);                # the weight of each ticker (fraction of the fund's money)
    collar_tickers = String.(settings["collar_tickers"]);   # the stocks whose shares the fund collars
    moneyness = Float64(settings["moneyness"]);             # how far the strikes sit from today's price (fraction)
    days_to_expiration = Int(settings["days_to_expiration"]);   # the life of a new collar (calendar days)

    # Is today a day to trade shares? Yes on the first trading day of a new month. Yes on the first day, when the
    # notepad has no date of a last rebalance yet, unless the fund already holds shares of every ticker. In the paper
    # test, a second run on the same day starts from that morning's notepad. By then the fund holds the shares that
    # the first run bought, so the second run collars them -
    rebalance_today = true;
    if haskey(state, "last_rebalance")
        last_rebalance = state["last_rebalance"];
        if year(view.date) == year(last_rebalance) && month(view.date) == month(last_rebalance)
            rebalance_today = false;
        end
    else
        holds_every_ticker = true;
        for k ∈ 1:length(tickers)
            if get(book.shares, tickers[k], 0.0) <= 0.0
                holds_every_ticker = false;
            end
        end
        if holds_every_ticker == true
            rebalance_today = false;
            state["last_rebalance"] = view.date;   # the shares that the fund holds count as this month's rebalance
        end
    end

    # Step 1: on a day to trade shares, trade each ticker back to its weight, and write today's date in the notepad -
    orders = Order[];
    if rebalance_today == true
        orders = rebalance_orders(view, book, tickers, weights);
        state["last_rebalance"] = view.date;
    end

    # Step 2: on every other day, collar the shares of each stock in collar_tickers -
    if rebalance_today == false
        for k ∈ 1:length(collar_tickers)
            orders = vcat(orders, collar_orders(view, book, collar_tickers[k], moneyness, days_to_expiration));
        end
    end

    # Return today's orders to the practicum's code -
    return orders;
end

"""
    rebalance_orders(view::MarketView, book::Book, tickers::Vector{String}, weights::Vector{Float64}) -> Vector{Order}

Build the orders that trade each ticker back to its weight of the fund's money.

### Arguments

- `view`: What the fund can see today (see `decide`).
- `book`: What the fund holds today (see `decide`).
- `tickers`: The tickers that the fund holds, such as `["SPY", "SMCI", "INTC", "TLT"]`.
- `weights`: The weight of each ticker, such as `[0.40, 0.10, 0.10, 0.40]` (fraction of the fund's money).

### Returns

- The orders that sell shares, then the orders that buy shares. The sales come first, so that they bring in the cash
  that the purchases use.

### Method

The fund's money, its equity, is its cash plus the value of its shares at today's closing prices. The target of each
ticker is `floor(weight × equity / price)` whole shares, but at least 100 shares for each call that the fund has sold
on the ticker, so that every call stays covered by shares. Each order trades the difference between the target and
the shares that the fund holds.
"""
function rebalance_orders(view::MarketView, book::Book, tickers::Vector{String}, weights::Vector{Float64})::Vector{Order}

    # The fund's equity: its cash, plus the value of the shares it owns, less the value of the shares it owes -
    stocks = stock_values(book, view);
    equity = book.cash + stocks.long - stocks.short;

    sales = Order[];        # the orders that sell shares
    purchases = Order[];    # the orders that buy shares
    for k ∈ 1:length(tickers)
        ticker = tickers[k];

        # The target: the whole shares of the ticker that hold its weight of the equity -
        price = ticker_close(view, ticker);             # today's closing price (USD per share)
        target = floor(weights[k] * equity / price);    # whole shares

        # Count the calls that the fund has sold on this ticker. The book stores a sold option with a negative number
        # of contracts -
        calls_sold = 0.0;
        for j ∈ 1:length(book.options)
            option = book.options[j];
            if option.underlying == ticker && option.kind == :call && option.contracts < 0
                calls_sold = calls_sold - option.contracts;
            end
        end

        # Keep at least 100 shares for each call sold, so that every call stays covered by shares -
        if target < 100.0 * calls_sold
            target = 100.0 * calls_sold;
        end

        # Trade the difference between the target and the shares that the fund holds -
        change = target - get(book.shares, ticker, 0.0);
        if change < 0.0
            push!(sales, Order(:stock, ticker, :sell, -change, Leg[], "", "monthly rebalance"));
        end
        if change > 0.0
            push!(purchases, Order(:stock, ticker, :buy, change, Leg[], "", "monthly rebalance"));
        end
    end

    # The sales come first, so that they bring in the cash that the purchases use -
    return vcat(sales, purchases);
end

"""
    collar_orders(view::MarketView, book::Book, ticker::String, moneyness::Float64, days_to_expiration::Int) -> Vector{Order}

Build the two orders that collar the shares of one stock: buy puts below today's price, and sell calls above it.

### Arguments

- `view`: What the fund can see today (see `decide`).
- `book`: What the fund holds today (see `decide`).
- `ticker`: The stock to collar, such as `"SMCI"`.
- `moneyness`: How far the strikes sit from today's price, such as `0.10` for 10% (fraction).
- `days_to_expiration`: The days from today to the expiration of the collar, such as `30` (calendar days).

### Returns

- Two orders, the put and then the call, or the empty list `Order[]` when the stock needs no new collar.

### Method

A stock needs a new collar when the fund holds at least 100 of its shares and no option on it. The collar has one put
and one call for each 100 shares. The put strike is `moneyness` below today's price, rounded down to a listed strike,
and the call strike is `moneyness` above it, rounded up to a listed strike. Both options expire on the listed
expiration closest to `days_to_expiration` days from today.

An open option means that the stock's collar is still open, so the function waits until that collar expires. In the
paper test, if only one order of a collar fills, the stock keeps that one option until it expires.
"""
function collar_orders(view::MarketView, book::Book, ticker::String, moneyness::Float64,
    days_to_expiration::Int)::Vector{Order}

    orders = Order[];

    # Does the fund hold an option on this stock? Then its collar is still open -
    has_option = false;
    for k ∈ 1:length(book.options)
        if book.options[k].underlying == ticker
            has_option = true;
        end
    end

    # One contract of each option for each 100 shares that the fund holds (a whole number) -
    contracts = floor(get(book.shares, ticker, 0.0) / 100.0);

    # Open a new collar when the stock has no open option, the fund holds at least 100 shares, and options are listed -
    if has_option == false && contracts >= 1.0 && length(view.expirations) > 0

        # The expiration of both options: the listed expiration closest to days_to_expiration days from today -
        expiration = nearest_expiration(view.expirations, view.date, days_to_expiration);

        # The strikes: moneyness below and above today's price, rounded to listed strikes (USD per share) -
        price = ticker_close(view, ticker);
        step = strike_step(price);
        put_strike = step * floor((1.0 - moneyness) * price / step);
        call_strike = step * ceil((1.0 + moneyness) * price / step);

        # Buy the puts, which limit the loss on the shares below the put strike -
        put = Leg(ticker, :put, put_strike, expiration, :buy, 1);
        push!(orders, Order(:option, ticker, :buy, contracts, [put], "", "collar: buy the put"));

        # Sell the calls, which cap the gain on the shares above the call strike and pay for the puts -
        call = Leg(ticker, :call, call_strike, expiration, :sell, 1);
        push!(orders, Order(:option, ticker, :sell, contracts, [call], "", "collar: sell the call"));
    end

    return orders;
end
