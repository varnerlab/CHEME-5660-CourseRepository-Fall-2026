# The daily engine: one trading day of a fund, and a run of a fund over a list of market views. Students do not edit
# this file.
#
# The backtest (src/Backtest.jl) and the stress test run a fund with these functions. Each trading day, step! keeps
# the fund's books in this order, at today's close:
#   1. credit the USDG reward and charge the margin interest for the calendar days since the last close, on the
#      holdings and the loan of the last close;
#   2. settle the options that expire today;
#   3. when the last close left the fund more than one cent below the maintenance rule, fill the margin call orders,
#      before any order of the fund;
#   4. ask the fund for its orders with fund_orders, keep the orders that follow the rules with check_orders, and fill
#      them. An Expert fund's state must then hold only the types that the paper test can save;
#   5. record the books in a DayRecord, and keep the shortfall of the close for tomorrow's margin check.
# The prices are total-return prices, so a distribution is already part of the closes, and the engine credits none.
#
# The file reads from top to bottom:
#   1. MARGIN_CALL_THRESHOLD  the smallest shortfall at a close that starts a margin call the next day
#   2. trade_table            an empty table of fills
#   3. legs_text              the legs of an option order as one line of text
#   4. fill_and_record!       fills one order and adds its row to the table of fills
#   5. day_record             the books at today's close, as a DayRecord
#   6. check_expert_state     stops the run when an Expert fund's state holds a type that the paper test cannot save
#   7. step!                  runs one trading day of a fund
#   8. run_fund               runs a fund over a list of market views, one trading day at a time
# check_expert_state calls check_state of src/Paper.jl, which Include.jl loads before this file.
#
# Names used in this file, with their units:
#   book            Book             the fund's books (src/Types.jl)
#   fund            NamedTuple       one fund's settings, from load_funds (see src/Config.jl)
#   view            MarketView       what the fund can see today (src/Types.jl)
#   views           Vector{MarketView}  one market view for each trading day of a run, oldest first
#   state           Dict{String,Any} what the fund keeps from one day to the next. The composer of src/Menu.jl keeps
#                                    its entries here, and the engine keeps "margin_shortfall", the shortfall at the
#                                    last close (USD)
#   settings        NamedTuple       the settings from config/defaults.toml (see src/Config.jl)
#   calendar_days   Int              calendar days since the last close (days), such as 3 from Friday to Monday, and 0
#                                    on the first day of a run
#   order           Order            one trade (src/Types.jl)
#   trades          DataFrame        the fills of a run, one row for each filled order: date, asset ("stock", "crypto",
#                                    or "option"), symbol (the ticker, "USDG/USD", or the underlying of an option
#                                    order), side, quantity, legs (the legs of an option order as text, or ""), cash
#                                    (the cash the fill moved, USD, positive when cash came in), and reason
#   notes           Vector{String}   the notes of a run, such as the orders that check_orders dropped. A note that
#                                    starts with "error" marks an order that the books refused, or a day when
#                                    fund_orders or check_orders stopped with an ArgumentError
#   shortfall       Float64          how far the equity is below the maintenance requirement (USD)
#   record          DayRecord        the fund's books at one close (src/Types.jl)
#
# Julia notes for this file:
#   const NAME = value             a name whose value never changes
#   f!(book, ...)                  a name that ends with ! marks a function that changes its first argument
#   f(x; notes = notes)            passes the keyword argument notes on to f
#   DataFrame(a = Date[], ...)     a table with no rows, and a column of dates named a (the DataFrames package)
#   push!(table, (a, b, ...))      adds a row with the values a, b, ... to the end of a table
#   String(:stock)                 the text "stock" of the Symbol :stock
#   Int(x)                         turns the whole number x, such as 2.0, into the integer 2
#   "a" * "b"                      joins two texts into "ab"
#   get(state, key, default)       the entry key of a Dict, or default when the Dict has no such entry
#   state["key"] = x               sets the entry key of a Dict
#   Dates.value(date2 - date1)     the number of calendar days from date1 to date2
#   Dict{String,Any}()             an empty lookup table from names to values of any type
#   Dict{String,Any}(name => x)    a lookup table with one entry, x under the key name
#   sort(collect(keys(table)))     the keys of a Dict as a list, in alphabetical order
#   typeof(x)                      the type of x, such as Matrix{Float64}
#   Order[], DayRecord[]           an empty list of orders, and an empty list of records
#   push!(list, x)                 adds x at the end of list
#   isempty(list)                  is true when list has no entries
#   try ... catch err ... end      runs the code after try; when that code stops with an error err, runs the code after catch
#   err isa ArgumentError          is true when err is the kind of error the books and the composer throw for an order
#                                  or a price they cannot use
#   rethrow()                      stops the program with the error that the catch block received
#   err.msg                        the message of the error err, as text
#   round(x; digits = 2)           rounds x to 2 decimals
#   "text $(x)"                    puts the value of x into the text
#   throw(ArgumentError(text))     stops the program with an error message

# The Dates package holds the day counts, and the DataFrames package holds the table of fills -
using Dates, DataFrames;

# A shortfall of one cent or less at a close starts no margin call: rounding can leave a fraction of a cent (USD) -
const MARGIN_CALL_THRESHOLD = 0.01;

"""
    trade_table() -> DataFrame

Build an empty table of fills.

### Arguments

None.

### Returns

- A table with no rows and the columns `date` (`Date`), `asset`, `symbol`, `side`, `quantity` (`Float64`), `legs`,
  `cash` (`Float64`), and `reason`. The other columns hold text.

### Method

Build each column as an empty list of its type.

### Course references

None. This function builds a table and uses no method from the lectures.
"""
function trade_table()::DataFrame

    # One empty column for each field of a fill -
    return DataFrame(date = Date[], asset = String[], symbol = String[], side = String[], quantity = Float64[],
        legs = String[], cash = Float64[], reason = String[]);
end

"""
    legs_text(order::Order) -> String

Describe the legs of an option order in one line of text.

### Arguments

- `order`: The order. Its quantity is a whole number of structures when it has legs.

### Returns

- The legs, separated by `"; "`, such as `"sell 2 AAPL call 260.0 2025-02-21"`: the side, the contracts, the
  underlying, the kind, the strike, and the expiration of each leg. A stock, ETF, or USDG order has no legs, so its
  text is `""`.

### Method

Each leg trades `quantity × ratio` contracts. Write the fields of each leg in order, and join the legs.

### Course references

None. This function writes text and uses no method from the lectures.
"""
function legs_text(order::Order)::String

    # Join the description of each leg. A stock, ETF, or USDG order has no legs -
    text = "";
    for k ∈ 1:length(order.legs)
        leg = order.legs[k];
        contracts = Int(order.quantity) * leg.ratio;
        part = "$(leg.side) $(contracts) $(leg.underlying) $(leg.kind) $(leg.strike) $(leg.expiration)";

        # The first leg starts the text, and each later leg follows a "; " -
        if k == 1
            text = part;
        else
            text = text * "; " * part;
        end
    end
    return text;
end

"""
    fill_and_record!(book::Book, order::Order, view::MarketView, settings::NamedTuple, trades::DataFrame,
        notes::Vector{String}) -> Bool

Fill one order at today's close, and add its row to the table of fills.

### Arguments

- `book`: The fund's books. The function changes them.
- `order`: The order to fill.
- `view`: Today's market view.
- `settings`: The settings from `config/defaults.toml`.
- `trades`: The table of fills. The function adds one row when the order fills.
- `notes`: The notes of the run. The function adds a note that starts with `"error"` when the books refuse the order.

### Returns

- `true` when the order filled, and `false` when the books refused it.

### Method

Fill the order with `fill_order!`. The books check an order before they change, so a refused order leaves the books
as they were. A filled order adds the date, the asset, the symbol, the side, the quantity, the text of its legs from
`legs_text`, the cash the fill moved, and the reason to `trades`.

### Course references

None. This function keeps the books and uses no method from the lectures.
"""
function fill_and_record!(book::Book, order::Order, view::MarketView, settings::NamedTuple, trades::DataFrame,
    notes::Vector{String})::Bool

    # Fill the order. The books refuse an order they cannot fill with an ArgumentError -
    cash_moved = 0.0;
    problem = "";
    try
        cash_moved = fill_order!(book, order, view, settings);
    catch err
        # Any other error stops the run. The message of an ArgumentError says why the books refused the order -
        if !(err isa ArgumentError)
            rethrow();
        end
        problem = err.msg;
    end

    # A refused order adds a note that starts with "error", and adds no row to the table of fills -
    if problem != ""
        push!(notes, "error: $(view.date): the fund could not fill the order to $(order_label(order)): $(problem)");
        return false;
    end

    # Add the fill to the table of fills -
    push!(trades, (view.date, String(order.asset), order.symbol, String(order.side), order.quantity, legs_text(order),
        cash_moved, order.reason));
    return true;
end

"""
    day_record(book::Book, view::MarketView, settings::NamedTuple, margin_call::Bool) -> DayRecord

Record the fund's books at today's close.

### Arguments

- `book`: The fund's books.
- `view`: Today's market view.
- `settings`: The settings from `config/defaults.toml`.
- `margin_call`: `true` when the fund filled margin call orders today.

### Returns

- A `DayRecord` with today's date, the equity, the long and the short stock values, the model value of the options,
  the margin loan, the income, the interest, and `margin_call`.

### Method

The equity comes from `book_equity`, the stock values from `stock_values`, and the value of the options from
`book_option_value`. The loan is minus the cash when the cash is negative, and `0.0` otherwise.

### Course references

None. This function records the books and uses no method from the lectures.
"""
function day_record(book::Book, view::MarketView, settings::NamedTuple, margin_call::Bool)::DayRecord

    # The equity and its parts at today's close -
    equity = book_equity(book, view, settings);
    stocks = stock_values(book, view);
    options = book_option_value(book, view, settings);

    # A negative cash balance is a margin loan -
    loan = 0.0;
    if book.cash < 0.0
        loan = -book.cash;
    end
    return DayRecord(view.date, equity, stocks.long, stocks.short, options, loan, book.income, book.interest, margin_call);
end

"""
    check_expert_state(state::Dict{String,Any}, fund::NamedTuple, view::MarketView) -> Nothing

Stop the run when an Expert fund's state holds an entry that the paper test cannot save.

### Arguments

- `state`: What the fund keeps between days, after today's `decide`.
- `fund`: The fund's settings. The message names `fund.name`.
- `view`: Today's market view. The message names `view.date`.

### Returns

- `nothing` when every entry fits in the state file of the paper test.

### Errors

- An `ArgumentError` that names the date, the fund, the first entry that does not fit, and its type. The message lists
  the types that the state can hold, says that the paper test saves the state in `logs/paper/state.toml`, and gives
  the commands that run the backtest and the stress test again.

### Method

After each run, the paper test saves the fund's state in `logs/paper/state.toml` with `save_state` (src/Paper.jl),
and the next run reads it back. Pass each entry, in alphabetical order, to `check_state` (src/Paper.jl) on its own.
The first entry that `check_state` refuses stops the run, so the backtest and the stress test find such an entry
before the first paper run does.

### Course references

None. This function checks data types and uses no method from the lectures.
"""
function check_expert_state(state::Dict{String,Any}, fund::NamedTuple, view::MarketView)::Nothing

    # Check each entry on its own, so that the message names the entry -
    entry_names = sort(collect(keys(state)));
    for k ∈ 1:length(entry_names)
        name = entry_names[k];
        fits = true;
        try
            check_state(Dict{String,Any}(name => state[name]));
        catch err
            # The check refuses an entry with an ArgumentError. Any other error stops the run as it is -
            if !(err isa ArgumentError)
                rethrow();
            end
            fits = false;
        end

        # The first entry that does not fit stops the run, with what to change -
        if !fits
            throw(ArgumentError("On $(view.date), the decide(...) function of the fund $(fund.name) left the entry " *
                "\"$(name)\", a $(typeof(state[name])), in its state. The paper test saves the state in " *
                "logs/paper/state.toml after each run, and that file holds only text, a whole number, a number, true " *
                "or false, or a date, or a list or a table of these. Change your decide(...) function in src/Expert.jl " *
                "so that each entry of state has one of these types. Then run julia --project=. --startup-file=no " *
                "run.jl backtest and julia --project=. --startup-file=no run.jl stress again."));
        end
    end
    return nothing;
end

"""
    step!(book::Book, fund::NamedTuple, view::MarketView, state::Dict{String,Any}, calendar_days::Int,
        settings::NamedTuple; notes::Vector{String} = String[], trades::DataFrame = trade_table()) -> DayRecord

Run one trading day of a fund at today's close.

### Arguments

- `book`: The fund's books after the last close. The function changes them.
- `fund`: The fund's settings, from `load_funds`.
- `view`: Today's market view.
- `state`: What the fund keeps between days. Start each run with an empty `Dict{String,Any}()`. The function keeps the
  shortfall of today's close in `state["margin_shortfall"]`, for tomorrow's margin check.
- `calendar_days`: The calendar days since the last close, such as 3 from Friday to Monday, or 0 on the first day.
- `settings`: The settings from `config/defaults.toml`.
- `notes`: The notes of the run (optional). The function adds the settlements, the margin call, and the notes of the
  composer and the checks.
- `trades`: The table of fills of the run (optional), from `trade_table`. The function adds one row for each filled
  order.

### Returns

- The `DayRecord` of today's close.

### Errors

- The errors of `fund_orders` other than an `ArgumentError`, such as the starter's `"Complete <name>: ..."`, stop the
  run.
- The `ArgumentError` of `check_expert_state`, when an Expert fund's state holds a type that the paper test cannot
  save, stops the run.

### Method

1. Credit the USDG reward with `credit_usdg!`, and charge the margin interest on the loan with `charge_interest!`, for
   the calendar days since the last close. Both run before the settlements, so the interest is charged on the loan
   of the last close, and a loan that an assignment starts today pays no interest until tomorrow.
2. Settle the options that expire today with `settle_expirations!`. An expiration is a trading day, so each option
   settles on its own day, at that day's close.
3. When the last close left a shortfall above `MARGIN_CALL_THRESHOLD`, fill the orders of `margin_call_orders`, sized
   on today's closes, before any order of the fund, and add one to `book.margin_calls`. A day with no margin call
   order is not a margin call.
4. Build the fund's orders with `fund_orders`, keep the orders that follow the rules with `check_orders`, and fill
   them in order. Both functions add their notes to `notes`. An `ArgumentError` from either function stops today's
   orders with a note that starts with `"error"`, and the run goes on. An Expert fund's state then goes to
   `check_expert_state`, which stops the run when the paper test could not save the state.
5. Record today's close with `day_record`, and keep the shortfall of the close from `margin_shortfall`.

### Course references

None. This function runs the books of the practicum and uses no method from the lectures.
"""
function step!(book::Book, fund::NamedTuple, view::MarketView, state::Dict{String,Any}, calendar_days::Int,
    settings::NamedTuple; notes::Vector{String} = String[], trades::DataFrame = trade_table())::DayRecord

    # 1. Credit the USDG reward and charge the margin interest for the calendar days since the last close, on the
    # holdings and the loan of the last close -
    credit_usdg!(book, calendar_days, settings);
    charge_interest!(book, calendar_days, settings);

    # 2. Settle the options that expire today, at today's close -
    settled = settle_expirations!(book, view);
    for k ∈ 1:length(settled)
        push!(notes, settled[k]);
    end

    # 3. A margin call, when the last close left the fund more than one cent below the maintenance rule. The orders
    # are sized on today's closes and fill before any order of the fund -
    margin_call = false;
    shortfall = get(state, "margin_shortfall", 0.0);
    if shortfall > MARGIN_CALL_THRESHOLD

        # The margin call orders come from today's closes. A day with no margin call order is not a margin call -
        margin_orders = margin_call_orders(book, view, settings);
        if !isempty(margin_orders)
            margin_call = true;
            book.margin_calls = book.margin_calls + 1;
            push!(notes, "$(view.date): margin call: the last close left the fund USD $(round(shortfall; digits = 2)) " *
                "below the maintenance rule, so $(length(margin_orders)) margin call orders fill before the fund's orders.");
            for k ∈ 1:length(margin_orders)
                fill_and_record!(book, margin_orders[k], view, settings, trades, notes);
            end

        # With no margin call orders, a note records a fund that is still below the maintenance rule at today's closes,
        # because the fund holds no stock to sell -
        elseif margin_shortfall(book, view, settings) > MARGIN_CALL_THRESHOLD
            push!(notes, "$(view.date): the fund is below the maintenance rule and holds no stock to sell, so no margin call order fills.");
        end
    end

    # 4. The fund's orders, without the orders that break a rule. An ArgumentError stops today's orders, and the run
    # goes on -
    checked = Order[];
    problem = "";
    try
        orders = fund_orders(fund, view, book, state, settings; notes = notes);
        checked = check_orders(orders, view, book, fund, settings; notes = notes);
    catch err
        # Any other error, such as the starter's "Complete <name>: ...", stops the run -
        if !(err isa ArgumentError)
            rethrow();
        end
        problem = err.msg;
    end

    # A day whose orders stopped adds a note that starts with "error", and the fund fills none of its own orders today -
    if problem != ""
        push!(notes, "error: $(view.date): the fund's orders stopped with this message, so the fund trades nothing today: $(problem)");
    end

    # An Expert fund's state must fit in the state file of the paper test. An entry that does not fit stops the run -
    if fund.design == "expert"
        check_expert_state(state, fund, view);
    end

    # Fill the orders that passed the checks, in order -
    for k ∈ 1:length(checked)
        fill_and_record!(book, checked[k], view, settings, trades, notes);
    end

    # 5. Record today's close, and keep its shortfall for tomorrow's margin check -
    record = day_record(book, view, settings, margin_call);
    state["margin_shortfall"] = margin_shortfall(book, view, settings);
    return record;
end

"""
    run_fund(fund::NamedTuple, views::Vector{MarketView}, settings::NamedTuple) -> NamedTuple

Run a fund over a list of market views, one trading day at a time, from a book that holds only the starting capital.

### Arguments

- `fund`: The fund's settings, from `load_funds`.
- `views`: One market view for each trading day of the run, oldest first.
- `settings`: The settings from `config/defaults.toml`. The run starts with `start_capital` in cash.

### Returns

- A named tuple `(records, trades, notes)`: the `DayRecord` of each close, in the order of `views`; the table of
  fills, from `trade_table`; and the notes of the run.

### Errors

- An `ArgumentError` when `views` is empty.

### Method

Open the books with `new_book(start_capital)` and an empty state. On each day, count the calendar days since the day
before (0 on the first day, which holds only cash overnight), and run `step!` with one list of notes and one table of
fills for the whole run.

### Course references

None. This function runs the books of the practicum and uses no method from the lectures.
"""
function run_fund(fund::NamedTuple, views::Vector{MarketView}, settings::NamedTuple)::NamedTuple

    # A run needs at least one trading day -
    if isempty(views)
        throw(ArgumentError("The run of the fund $(fund.name) needs at least one trading day."));
    end

    # The books start with the starting capital in cash, and the fund keeps nothing yet -
    book = new_book(settings.start_capital);
    state = Dict{String,Any}();
    records = DayRecord[];
    trades = trade_table();
    notes = String[];

    # Run each trading day, with the calendar days since the day before -
    for t ∈ 1:length(views)
        calendar_days = 0;
        if t > 1
            calendar_days = Dates.value(views[t].date - views[t - 1].date);
        end
        record = step!(book, fund, views[t], state, calendar_days, settings; notes = notes, trades = trades);
        push!(records, record);
    end
    return (records = records, trades = trades, notes = notes);
end
