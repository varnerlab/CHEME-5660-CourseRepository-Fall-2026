# =============================================================================
# Practicum Alpaca server: the Orders tools
# =============================================================================
# The handlers of the tools for orders and positions, followed by _add_orders_tools!(...),
# which lists each tool's name, description, input schema, and handler.
# =============================================================================

# --- PRIVATE METHODS BELOW HERE ------------------------------------------------------------------------------- #
# get_orders: the orders of the account with a status, newest first -
function _get_orders(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments -
    _check_argument_names(arguments, ["status", "limit", "symbols"]);
    status = _choice_argument(arguments, "status", ["open", "closed", "all"]; default = "open");
    limit = _integer_argument(arguments, "limit", 50, 1, MAX_ROWS);
    symbols = _symbols_argument(arguments, "symbols"; required = false);

    # call Alpaca -
    model = Alpaca.MyOrdersEndpointModel(status = status, limit = limit, symbols = symbols);
    return _plain_table(configuration, model, "orders"; advice = "Ask for a smaller limit, or for one status or fewer symbols.");
end

# Read a number argument that can be negative, e.g., the net price of an option structure. A credit is a negative price -
function _signed_number_argument(arguments::AbstractDict, name::String)::Union{Nothing,Float64}

    if (haskey(arguments, name) == false)
        return nothing;
    end
    value = arguments[name];
    if (isa(value, Real) == false || isa(value, Bool) == true)
        throw(ArgumentError("the $(name) must be a number"));
    end
    return Float64(value);
end

# The option contract symbol of the OCC, e.g., AAPL261218C00200000: a root of 1 to 6 letters, the expiration as
# yymmdd, C or P, and the strike in thousandths of a dollar -
const OPTION_SYMBOL_PATTERN = r"^[A-Z]{1,6}[0-9]{6}[CP][0-9]{8}$";

# The tag (client order id) of a practicum order starts with prac-. The paper test writes ticket tags,
# prac-YYYYMMDD-NN, and a replacement order adds a number to the tag of its ticket order, prac-YYYYMMDD-NN-K -
const PRACTICUM_TAG_PREFIX = "prac-";
const REPLACEMENT_TAG_PATTERN = r"^prac-\d{8}-\d{2,}-\d+$";

"""
    _practicum_tag(tag::Union{Nothing,String}) -> Bool

Check whether a tag is the tag of a practicum order, e.g., `prac-20261203-02`.

### Arguments
- `tag::Union{Nothing,String}`: the client order id of an order, or `nothing` when the order has none.

### Returns
- `Bool`: `true` when the tag starts with `prac-`, and `false` otherwise, also for `nothing`.
"""
function _practicum_tag(tag::Union{Nothing,String})::Bool

    if (isnothing(tag) == true)
        return false;
    end
    return startswith(tag, PRACTICUM_TAG_PREFIX);
end

"""
    _ticket_tag(tag::String) -> String

Find the ticket tag of an order: a replacement tag without its added number. The `ticket_tag(...)` function of
`src/Paper.jl` has the same rule.

### Arguments
- `tag::String`: the client order id of an order, e.g., `prac-20261203-02-1`.

### Returns
- `String`: the tag without its added number, e.g., `prac-20261203-02` for `prac-20261203-02-1`. Any other tag,
  e.g., a ticket tag or a tag of the student's own, comes back unchanged.
"""
function _ticket_tag(tag::String)::String

    if (occursin(REPLACEMENT_TAG_PATTERN, tag) == true)
        last_dash = findlast('-', tag);
        return tag[1:(last_dash - 1)];
    end
    return tag;
end

"""
    _replacement_number(tag::String) -> Int

Find the number K that a replacement tag adds to its ticket tag.

### Arguments
- `tag::String`: the client order id of an order, e.g., `prac-20261203-02-2`.

### Returns
- `Int`: the added number, e.g., `2` for `prac-20261203-02-2`, and `0` for a tag without one, e.g., a ticket tag.
"""
function _replacement_number(tag::String)::Int

    if (occursin(REPLACEMENT_TAG_PATTERN, tag) == true)
        last_dash = findlast('-', tag);
        return parse(Int, tag[(last_dash + 1):end]);
    end
    return 0;
end

"""
    _sent_log_tags(configuration::AbstractDict) -> Array{String,1}

Read the tags of the rows in `logs/paper/sent.csv`.

### Arguments
- `configuration::AbstractDict`: the configuration of the server. Its `"sent_log"` entry is the path of `sent.csv`.

### Returns
- `Array{String,1}`: the tag of each row after the header, in the order of the file. The tag is the third field,
  because the date and the time come first and hold no comma. A file that is missing or cannot be read, or a
  configuration without a `"sent_log"` entry, gives no tags.
"""
function _sent_log_tags(configuration::AbstractDict)::Array{String,1}

    tags = Array{String,1}();
    path = get(configuration, "sent_log", "");
    if (isa(path, AbstractString) == false || isfile(path) == false)
        return tags;
    end
    try
        lines = readlines(String(path));
        for k ∈ 2:length(lines)
            fields = split(lines[k], ","; limit = 4);
            if (length(fields) >= 3)
                push!(tags, String(fields[3]));
            end
        end
    catch exception
        if (isa(exception, InterruptException) == true)
            rethrow();
        end
    end
    return tags;
end

"""
    _replacement_tag(client::Alpaca.AlpacaClient, tag::String, configuration::AbstractDict) -> String

Find the tag of the replacement of a practicum order: its ticket tag with the number after the largest number in
use, e.g., `prac-20261203-02-1`, then `prac-20261203-02-2`. The command `run.jl orders price` picks the same tag.

### Arguments
- `client::Alpaca.AlpacaClient`: the client of the paper account, to list the account's orders.
- `tag::String`: the tag of the order to replace, e.g., `prac-20261203-02` or `prac-20261203-02-1`.
- `configuration::AbstractDict`: the configuration of the server. Its `"sent_log"` entry is the path of `sent.csv`.

### Returns
- `String`: the ticket tag with the next number added. The tags in use are the order's own tag, the tags of the
  account's orders since the day before the ticket's date (`MyOrdersEndpointModel`, up to 500 orders), and the tags
  in `logs/paper/sent.csv`, which also hold the tags of refused orders. An error of the order list goes to the caller.
"""
function _replacement_tag(client::Alpaca.AlpacaClient, tag::String, configuration::AbstractDict)::String

    # the ticket tag, and the day before the ticket's date, e.g., 2026-12-02 for prac-20261203-02 -
    ticket = _ticket_tag(tag);
    after = nothing;
    found = match(r"^prac-(\d{8})-", ticket);
    if (isnothing(found) == false)
        date = tryparse(Dates.Date, found.captures[1], Dates.dateformat"yyyymmdd");
        if (isnothing(date) == false)
            after = Dates.format(date - Dates.Day(1), "yyyy-mm-dd") * "T00:00:00Z";
        end
    end

    # the tags in use: the order's own tag, the tag of each order of the account since that day, and the tags in
    # sent.csv, which also hold the tags of refused orders -
    used = Array{String,1}();
    push!(used, tag);
    model = Alpaca.MyOrdersEndpointModel(status = "all", limit = 500, after = after, direction = "desc");
    df = Alpaca.api(client, model);
    if (("client_order_id" in names(df)) == true)
        for value ∈ df[!, "client_order_id"]
            if (ismissing(value) == false)
                push!(used, String(value));
            end
        end
    end
    for logged ∈ _sent_log_tags(configuration)
        push!(used, logged);
    end

    # the number after the largest number in use among the tags of this ticket order -
    largest = 0;
    for used_tag ∈ used
        if (_ticket_tag(used_tag) == ticket && _replacement_number(used_tag) > largest)
            largest = _replacement_number(used_tag);
        end
    end
    return ticket * "-" * string(largest + 1);
end

"""
    _option_underlying(symbol::String) -> String

Find the underlying of an option contract symbol.

### Arguments
- `symbol::String`: a symbol, e.g., the option contract symbol `AAPL261218C00355000`.

### Returns
- `String`: the root of an option contract symbol, the letters before the expiration, e.g., `AAPL`. Any other symbol
  comes back unchanged.
"""
function _option_underlying(symbol::String)::String

    if (occursin(OPTION_SYMBOL_PATTERN, symbol) == true)
        return symbol[1:(end - 15)]; # the expiration, C or P, and the strike are the last 15 characters
    end
    return symbol;
end

"""
    _row_text(row::AbstractDict, name::String) -> String

Read the text of one field of a row from `_rows(...)`.

### Arguments
- `row::AbstractDict`: one row of an Alpaca result, e.g., an order.
- `name::String`: the name of the field, e.g., `"client_order_id"`.

### Returns
- `String`: the text of the field, or `""` when the row has no text there.
"""
function _row_text(row::AbstractDict, name::String)::String

    value = get(row, name, nothing);
    if (isa(value, AbstractString) == true)
        return String(value);
    end
    return "";
end

"""
    _row_number(row::AbstractDict, name::String) -> Union{Nothing,Float64}

Read the number of one field of a row from `_rows(...)`.

### Arguments
- `row::AbstractDict`: one row of an Alpaca result, e.g., an order.
- `name::String`: the name of the field, e.g., `"filled_qty"`.

### Returns
- `Union{Nothing,Float64}`: the number of the field, or `nothing` when the row has no number there.
"""
function _row_number(row::AbstractDict, name::String)::Union{Nothing,Float64}

    value = get(row, name, nothing);
    if (isa(value, Real) == true && isa(value, Bool) == false)
        return Float64(value);
    end
    return nothing;
end

"""
    _log_number(value::Union{Nothing,Real}) -> String

Write a quantity or a price for `sent.csv` and for the messages of the order tools.

### Arguments
- `value::Union{Nothing,Real}`: a quantity or a price, or `nothing` when the order has none, e.g., the limit price
  of a market order.

### Returns
- `String`: a whole number without a decimal point, e.g., `12`, any other number as it is, e.g., `-2.84`, and `""`
  for `nothing`.
"""
function _log_number(value::Union{Nothing,Real})::String

    if (isnothing(value) == true)
        return "";
    end
    if (isinteger(value) == true && abs(value) < 1.0e15)
        return string(Int64(value));
    end
    return string(Float64(value));
end

"""
    _refusal_reason(exception) -> String

Write the reason for an order that did not go through, for the message column of `sent.csv`.

### Arguments
- `exception`: the error of the Alpaca call.

### Returns
- `String`: Alpaca's message for an `Alpaca.AlpacaError`, or its status when the message is empty, and the message
  of an `ArgumentError`. Any other error, e.g., a request that timed out, is named by its type only, because the text
  of such an error can hold the request and its headers.
"""
function _refusal_reason(exception)::String

    if (isa(exception, Alpaca.AlpacaError) == true)
        if (isempty(exception.message) == false)
            return exception.message;
        end
        return "Alpaca refused the order with status $(exception.status)";
    end
    if (isa(exception, ArgumentError) == true)
        return exception.msg;
    end
    return "the request stopped before Alpaca answered ($(nameof(typeof(exception))))";
end

"""
    _ticket_order(configuration::AbstractDict, tag::String) -> Union{Nothing,AbstractDict}

Find the order of a ticket in `logs/paper` whose tag is the ticket tag of a tag, e.g., the order `prac-20261203-02`
of `ticket-2026-12-03.toml` for the tag `prac-20261203-02-1`.

### Arguments
- `configuration::AbstractDict`: the configuration of the server. Its `"sent_log"` entry is the path of `sent.csv`,
  whose folder holds the tickets.
- `tag::String`: the tag of an order, a ticket tag or a replacement tag.

### Returns
- `Union{Nothing,AbstractDict}`: the order of the ticket file, with its entries, e.g., `symbol` and `side`. The result
  is `nothing` when no ticket holds the tag, or when the server has no `logs/paper` folder. A ticket that cannot be
  read is skipped.
"""
function _ticket_order(configuration::AbstractDict, tag::String)::Union{Nothing,AbstractDict}

    # the logs/paper folder, which holds sent.csv and the tickets -
    path = get(configuration, "sent_log", "");
    if (isa(path, AbstractString) == false || isempty(path) == true || isdir(dirname(path)) == false)
        return nothing;
    end
    folder = dirname(path);

    # look through the orders of each ticket file, ticket-*.toml, for the ticket tag -
    ticket = _ticket_tag(tag);
    for name ∈ readdir(folder)
        if (startswith(name, "ticket-") == false || endswith(name, ".toml") == false)
            continue;
        end
        contents = nothing;
        try
            contents = TOML.parsefile(joinpath(folder, name));
        catch
            continue;
        end
        entries = get(contents, "orders", Any[]);
        if (isa(entries, AbstractVector) == false)
            continue;
        end
        for entry ∈ entries
            if (isa(entry, AbstractDict) == true && get(entry, "tag", nothing) == ticket)
                return entry;
            end
        end
    end
    return nothing;
end

"""
    _record_order(configuration::AbstractDict, order::NamedTuple, status::String, message::String) -> Nothing

Add the row of a practicum order to `logs/paper/sent.csv`, with the New York date and time and the route `assistant`.

### Arguments
- `configuration::AbstractDict`: the configuration of the server. Its `"sent_log"` entry is the path of `sent.csv`.
- `order::NamedTuple`: the order, with the fields `tag`, `symbol`, `side`, `qty`, `type`, `limit_price`, and
  `structure`, which is `true` for an option order of two or more legs.
- `status::String`: `"sent"` or `"refused"`.
- `message::String`: Alpaca's status of the order, e.g., `accepted`, or the reason for the refusal.

### Returns
- `nothing`. An order whose tag does not start with `prac-` gets no row. Neither does an order of a server without
  a `"sent_log"` entry in its configuration, or of a practicum folder without a `logs/paper` folder. A row that cannot
  be written is a warning on the standard error stream: the order was already sent or refused, and the tool result
  does not change.

### Method
A structure takes its symbol and side from its ticket order (`_ticket_order(...)`). Without a ticket order, a negative
limit price is a credit, which sells the structure, and a positive one is a debit, which buys it. The key and the
secret are hidden in the message (`_hide_credentials(...)`).
"""
function _record_order(configuration::AbstractDict, order::NamedTuple, status::String, message::String)::Nothing

    # only a practicum order gets a row -
    if (_practicum_tag(order.tag) == false)
        return nothing;
    end

    # the server knows the file, and the practicum folder holds logs/paper -
    path = get(configuration, "sent_log", "");
    if (isa(path, AbstractString) == false || isempty(path) == true || isdir(dirname(path)) == false)
        return nothing;
    end

    try
        # the symbol and the side of an option structure come from its ticket order. Without a ticket order, a
        # negative limit price is a credit, which sells the structure, and a positive one is a debit, which buys it -
        symbol = order.symbol;
        side = order.side;
        if (order.structure == true)
            entry = _ticket_order(configuration, order.tag);
            if (isnothing(entry) == false)
                symbol = string(get(entry, "symbol", symbol));
                side = string(get(entry, "side", side));
            elseif (isnothing(order.limit_price) == false && order.limit_price < 0)
                side = "sell";
            elseif (isnothing(order.limit_price) == false)
                side = "buy";
            end
        end

        # the New York date and time of the order, then the order, the route, and the outcome -
        moment = new_york_now();
        values = [Dates.format(moment, "yyyy-mm-dd"), Dates.format(moment, "HH:MM:SS"), order.tag, symbol, side,
            _log_number(order.qty), order.type, _log_number(order.limit_price), "assistant", status,
            _hide_credentials(message, configuration)];
        _append_csv_row(String(path), values);
    catch exception
        if (isa(exception, InterruptException) == true)
            rethrow();
        end
        println(stderr, "Warning: logs/paper/sent.csv has no row for the order $(order.tag), because the server " *
            "could not write the file ($(nameof(typeof(exception)))). The order itself is as the tool result says.");
    end
    return nothing;
end

# The position intents of an option leg. The first word is the side of the leg -
const POSITION_INTENTS = ["buy_to_open", "buy_to_close", "sell_to_open", "sell_to_close"];

# Check that the position_intent of an option leg fits its side, and return true when the leg closes a position -
function _closes_position(position_intent::String, side::String)::Bool

    if (startswith(position_intent, side * "_") == false)
        throw(ArgumentError("the position_intent $(position_intent) does not fit the side $(side). A buy leg takes " *
            "buy_to_open or buy_to_close, and a sell leg takes sell_to_open or sell_to_close"));
    end
    return endswith(position_intent, "_to_close");
end

# The leg that close(...) of the Alpaca SDK reverses: the same contract, with the side that opened the position. A leg
# that buys to close a short contract is the leg that sold it -
function _opening_leg(symbol::String, side::String, ratio::Int64)::Alpaca.MyOptionLegModel

    opening_side = "buy";
    if (side == "buy")
        opening_side = "sell";
    end
    return Alpaca.MyOptionLegModel(symbol = symbol, side = opening_side, ratio = ratio);
end

# get_order: one order, by its Alpaca identifier or by the client order id that was given when it was submitted -
function _get_order(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments, and check that exactly one identifier is given -
    _check_argument_names(arguments, ["order_id", "client_order_id"]);
    order_id = _text_argument(arguments, "order_id");
    client_order_id = _text_argument(arguments, "client_order_id");
    if (isnothing(order_id) == isnothing(client_order_id))
        throw(ArgumentError("give exactly one of order_id and client_order_id"));
    end

    # call Alpaca -
    model = Alpaca.MyOrderEndpointModel(id = order_id, client_order_id = client_order_id);
    df = Alpaca.api(_client(configuration), model);
    rows = _rows(df);
    return Dict{String,Any}("order" => rows[1]);
end

# submit_order: one stock order, by share count or by dollar amount, with any order type, and with exit legs. With a
# position_intent, one option contract order that opens or closes a position -
function _submit_order(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments -
    _check_argument_names(arguments, ["symbol", "side", "qty", "notional", "type", "limit_price", "time_in_force",
        "stop_price", "trail_price", "trail_percent", "extended_hours", "client_order_id", "order_class",
        "take_profit_limit_price", "stop_loss_stop_price", "stop_loss_limit_price", "position_intent"]);
    symbol = uppercase(_text_argument(arguments, "symbol"; required = true));
    side = _choice_argument(arguments, "side", ["buy", "sell"]; required = true);
    qty = _number_argument(arguments, "qty"); # shares
    notional = _number_argument(arguments, "notional"); # USD
    type = _choice_argument(arguments, "type", ["market", "limit", "stop", "stop_limit", "trailing_stop"];
        default = "market");
    limit_price = _number_argument(arguments, "limit_price"); # USD per share
    time_in_force = _choice_argument(arguments, "time_in_force", ["day", "gtc", "opg", "cls", "ioc", "fok"];
        default = "day");
    stop_price = _number_argument(arguments, "stop_price"); # USD per share
    trail_price = _number_argument(arguments, "trail_price"); # USD per share
    trail_percent = _number_argument(arguments, "trail_percent"); # percent
    extended_hours = _boolean_argument(arguments, "extended_hours"; default = false);
    client_order_id = _text_argument(arguments, "client_order_id");
    order_class = _choice_argument(arguments, "order_class", ["simple", "bracket", "oco", "oto"]);
    take_profit_limit_price = _number_argument(arguments, "take_profit_limit_price"); # USD per share
    stop_loss_stop_price = _number_argument(arguments, "stop_loss_stop_price"); # USD per share
    stop_loss_limit_price = _number_argument(arguments, "stop_loss_limit_price"); # USD per share
    position_intent = _choice_argument(arguments, "position_intent", POSITION_INTENTS);

    # an order with a position_intent is one option contract order, in whole contracts. Check it before any request -
    if (isnothing(position_intent) == false)
        if (occursin(OPTION_SYMBOL_PATTERN, symbol) == false)
            throw(ArgumentError("a position_intent needs an option contract symbol, e.g., AAPL261218C00200000. " *
                "Leave out position_intent for a stock order"));
        end
        if (isnothing(qty) == true || isnothing(notional) == false || isinteger(qty) == false || qty < 1)
            throw(ArgumentError("an option order with a position_intent needs qty, a whole number of contracts, and no notional"));
        end
        if ((type in ["market", "limit"]) == false)
            throw(ArgumentError("an option order with a position_intent is a market or a limit order"));
        end
        exit_arguments = [stop_price, trail_price, trail_percent, take_profit_limit_price, stop_loss_stop_price,
            stop_loss_limit_price];
        for value ∈ exit_arguments
            if (isnothing(value) == false)
                throw(ArgumentError("an option order with a position_intent takes no stop, trail, take-profit, or stop-loss price"));
            end
        end
        if (isnothing(order_class) == false)
            throw(ArgumentError("an option order with a position_intent takes no order_class"));
        end
        if (type == "limit" && isnothing(limit_price) == true)
            throw(ArgumentError("a limit order needs a limit_price (USD per share of the underlying)"));
        end
        if (type == "market" && isnothing(limit_price) == false)
            throw(ArgumentError("a market order takes no limit_price. Use type limit to set a price"));
        end
        closes = _closes_position(position_intent, side);

        # the row of a practicum order in sent.csv: the contract symbol, the side, and the contracts -
        option_record = (tag = client_order_id, symbol = symbol, side = side, qty = qty, type = type,
            limit_price = limit_price, structure = false);

        # submit opens the leg. close takes the side that opened the position, and sends the opposite side. A refused
        # order gets its row too, and the error goes back to the language model -
        client = _client(configuration);
        option_order = nothing;
        try
            if (closes == true)
                option_order = Base.close(client, _opening_leg(symbol, side, 1); qty = Int(qty), type = type,
                    time_in_force = time_in_force, limit_price = limit_price, client_order_id = client_order_id,
                    extended_hours = extended_hours);
            else
                option_order = Alpaca.submit(client, Alpaca.MyOptionLegModel(symbol = symbol, side = side); qty = Int(qty),
                    type = type, time_in_force = time_in_force, limit_price = limit_price, client_order_id = client_order_id,
                    extended_hours = extended_hours);
            end
        catch exception
            _record_order(configuration, option_record, "refused", _refusal_reason(exception));
            rethrow();
        end
        _record_order(configuration, option_record, "sent", option_order.status);
        return Dict{String,Any}("order" => _order_summary(option_order));
    end

    # check the order before any request. The SDK checks the prices of each type and the order class rules -
    if (isnothing(qty) == isnothing(notional))
        throw(ArgumentError("give exactly one of qty (shares) and notional (USD)"));
    end
    if (type == "limit" && isnothing(limit_price) == true)
        throw(ArgumentError("a limit order needs a limit_price (USD per share)"));
    end
    if (type == "market" && isnothing(limit_price) == false)
        throw(ArgumentError("a market order takes no limit_price. Use type limit to set a price"));
    end

    # build the order model -
    order_model = nothing;
    if (isnothing(qty) == false)
        order_model = Alpaca.MyEquityOrderModel(symbol = symbol, side = side, qty = qty);
    else
        order_model = Alpaca.MyEquityOrderModel(symbol = symbol, side = side, notional = notional);
    end

    # the row of a practicum order in sent.csv. A dollar-amount order has no quantity -
    record = (tag = client_order_id, symbol = symbol, side = side, qty = qty, type = type, limit_price = limit_price,
        structure = false);

    # submit the order. A refused order gets its row too, and the error goes back to the language model -
    client = _client(configuration);
    order = nothing;
    try
        order = Alpaca.submit(client, order_model; type = type, time_in_force = time_in_force,
            limit_price = limit_price, stop_price = stop_price, trail_price = trail_price, trail_percent = trail_percent,
            client_order_id = client_order_id, extended_hours = extended_hours, order_class = order_class,
            take_profit_limit_price = take_profit_limit_price, stop_loss_stop_price = stop_loss_stop_price,
            stop_loss_limit_price = stop_loss_limit_price);
    catch exception
        _record_order(configuration, record, "refused", _refusal_reason(exception));
        rethrow();
    end
    _record_order(configuration, record, "sent", order.status);
    return Dict{String,Any}("order" => _order_summary(order));
end

# submit_option_order: one option order, for one leg or for a structure of two to four legs -
function _submit_option_order(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments -
    _check_argument_names(arguments, ["legs", "qty", "type", "limit_price", "time_in_force", "client_order_id",
        "extended_hours"]);
    if (haskey(arguments, "legs") == false)
        throw(ArgumentError("the legs argument is required"));
    end
    legs_argument = arguments["legs"];
    if (isa(legs_argument, AbstractVector) == false || isempty(legs_argument) == true)
        throw(ArgumentError("the legs must be a list of 1 to 4 legs, each with a symbol and a side"));
    end
    if (length(legs_argument) > 4)
        throw(ArgumentError("a structure has at most 4 legs, and the legs list has $(length(legs_argument))"));
    end
    qty = _integer_argument(arguments, "qty", 1, 1, 1000); # contracts
    type = _choice_argument(arguments, "type", ["market", "limit"]; default = "limit");
    limit_price = _signed_number_argument(arguments, "limit_price"); # USD per share of the underlying
    time_in_force = _choice_argument(arguments, "time_in_force", ["day", "gtc", "ioc", "fok"]; default = "day");
    client_order_id = _text_argument(arguments, "client_order_id");
    extended_hours = _boolean_argument(arguments, "extended_hours"; default = false);

    # read each leg: its option symbol, its side, its ratio, and its position_intent. A leg opens a position unless its
    # position_intent closes one. A leg that closes is kept with the side that opened the position, for close(...) -
    opening = Array{Alpaca.MyOptionLegModel,1}();
    closing = Array{Alpaca.MyOptionLegModel,1}();
    leg_symbols = Array{String,1}(); # the contract symbol of each leg, in the order of the call
    leg_sides = Array{String,1}(); # the side of each leg, in the order of the call
    leg_ratios = Array{Int,1}(); # the ratio of each leg, in the order of the call
    for leg_argument ∈ legs_argument
        if (isa(leg_argument, AbstractDict) == false)
            throw(ArgumentError("each leg must be an object with a symbol, a side, and optionally a ratio and a position_intent"));
        end
        _check_argument_names(leg_argument, ["symbol", "side", "ratio", "position_intent"]);
        leg_symbol = uppercase(_text_argument(leg_argument, "symbol"; required = true));
        leg_side = _choice_argument(leg_argument, "side", ["buy", "sell"]; required = true);
        leg_ratio = _integer_argument(leg_argument, "ratio", 1, 1, 100);
        leg_intent = _choice_argument(leg_argument, "position_intent", POSITION_INTENTS; default = leg_side * "_to_open");
        if (_closes_position(leg_intent, leg_side) == true)
            push!(closing, _opening_leg(leg_symbol, leg_side, leg_ratio));
        else
            push!(opening, Alpaca.MyOptionLegModel(symbol = leg_symbol, side = leg_side, ratio = leg_ratio));
        end
        push!(leg_symbols, leg_symbol);
        push!(leg_sides, leg_side);
        push!(leg_ratios, leg_ratio);
    end

    # check the order before any request -
    if (type == "limit" && isnothing(limit_price) == true)
        throw(ArgumentError("a limit order needs a limit_price (USD per share of the underlying)"));
    end
    if (type == "market" && isnothing(limit_price) == false)
        throw(ArgumentError("a market order takes no limit_price. Use type limit to set a price"));
    end
    if (isempty(opening) == false && isempty(closing) == false && extended_hours == true)
        throw(ArgumentError("a structure that closes some legs and opens others cannot use extended_hours"));
    end

    # the row of a practicum order in sent.csv: the contract symbol, the side, and the contracts of a one-leg order,
    # which are qty times the ratio of the leg, as Alpaca fills them. A structure of two or more legs records its
    # underlying and qty structures, and its side comes from its ticket order (see _record_order) -
    record_symbol = leg_symbols[1];
    record_side = leg_sides[1];
    record_qty = qty * leg_ratios[1];
    structure = false;
    if (length(leg_symbols) > 1)
        record_symbol = _option_underlying(leg_symbols[1]);
        record_side = "";
        record_qty = qty;
        structure = true;
    end
    record = (tag = client_order_id, symbol = record_symbol, side = record_side, qty = record_qty, type = type,
        limit_price = limit_price, structure = structure);

    # call Alpaca: submit opens every leg, close closes every leg, and roll closes some legs and opens the others in one
    # order, with the legs that close first. A refused order gets its row too, and the error goes back to the language
    # model -
    client = _client(configuration);
    order = nothing;
    try
        if (isempty(closing) == true)
            order = Alpaca.submit(client, opening; qty = qty, type = type, time_in_force = time_in_force,
                limit_price = limit_price, client_order_id = client_order_id, extended_hours = extended_hours);
        elseif (isempty(opening) == true)
            order = Base.close(client, closing; qty = qty, type = type, time_in_force = time_in_force,
                limit_price = limit_price, client_order_id = client_order_id, extended_hours = extended_hours);
        else
            order = Alpaca.roll(client, closing, opening; qty = qty, type = type, time_in_force = time_in_force,
                limit_price = limit_price, client_order_id = client_order_id);
        end
    catch exception
        _record_order(configuration, record, "refused", _refusal_reason(exception));
        rethrow();
    end
    _record_order(configuration, record, "sent", order.status);
    return Dict{String,Any}("order" => _order_summary(order));
end

# submit_crypto_order: one crypto order, by coin count or by dollar amount -
function _submit_crypto_order(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments -
    _check_argument_names(arguments, ["symbol", "side", "qty", "notional", "type", "time_in_force", "limit_price",
        "stop_price", "client_order_id"]);
    symbol = uppercase(_text_argument(arguments, "symbol"; required = true));
    side = _choice_argument(arguments, "side", ["buy", "sell"]; required = true);
    qty = _number_argument(arguments, "qty"); # coins
    notional = _number_argument(arguments, "notional"); # USD
    type = _choice_argument(arguments, "type", ["market", "limit", "stop_limit"]; default = "market");
    time_in_force = _choice_argument(arguments, "time_in_force", ["gtc", "ioc"]; default = "gtc");
    limit_price = _number_argument(arguments, "limit_price"); # USD per coin
    stop_price = _number_argument(arguments, "stop_price"); # USD per coin
    client_order_id = _text_argument(arguments, "client_order_id");

    # check the order before any request. The SDK checks the prices of each type -
    if (isnothing(qty) == isnothing(notional))
        throw(ArgumentError("give exactly one of qty (coins) and notional (USD)"));
    end

    # build the order model -
    order_model = nothing;
    if (isnothing(qty) == false)
        order_model = Alpaca.MyCryptoOrderModel(symbol = symbol, side = side, qty = qty);
    else
        order_model = Alpaca.MyCryptoOrderModel(symbol = symbol, side = side, notional = notional);
    end

    # the row of a practicum order in sent.csv. A dollar-amount order has no quantity -
    record = (tag = client_order_id, symbol = symbol, side = side, qty = qty, type = type, limit_price = limit_price,
        structure = false);

    # submit the order. A refused order gets its row too, and the error goes back to the language model -
    client = _client(configuration);
    order = nothing;
    try
        order = Alpaca.submit(client, order_model; type = type, time_in_force = time_in_force,
            limit_price = limit_price, stop_price = stop_price, client_order_id = client_order_id);
    catch exception
        _record_order(configuration, record, "refused", _refusal_reason(exception));
        rethrow();
    end
    _record_order(configuration, record, "sent", order.status);
    return Dict{String,Any}("order" => _order_summary(order));
end

# replace_order: change the quantity, the prices, or the time in force of an open order, which gets a new identifier.
# The limit price of a multi-leg order can be negative, which is a credit. The replacement of a practicum order keeps
# the tag of its ticket order with a number added: prac-20261203-02 becomes prac-20261203-02-1, and a second
# replacement becomes prac-20261203-02-2. A practicum order with a fill, another quantity, or another tag is refused
# before any replacement, and so is a practicum tag for an order that is not a practicum order -
function _replace_order(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments -
    changes = ["qty", "time_in_force", "limit_price", "stop_price", "trail", "client_order_id"];
    _check_argument_names(arguments, vcat(["order_id"], changes));
    order_id = _text_argument(arguments, "order_id"; required = true);
    qty = _number_argument(arguments, "qty"); # shares, contracts, or coins
    time_in_force = _choice_argument(arguments, "time_in_force", ["day", "gtc", "opg", "cls", "ioc", "fok"]);
    limit_price = _signed_number_argument(arguments, "limit_price"); # USD per share or coin, or a net price that is negative for a credit
    stop_price = _number_argument(arguments, "stop_price"); # USD per share or coin
    trail = _number_argument(arguments, "trail"); # USD per share, or percent
    client_order_id = _text_argument(arguments, "client_order_id");

    # at least one change must be given, and a limit price must be a finite number -
    if (length(arguments) < 2)
        throw(ArgumentError("give at least one change: $(join(changes, ", "))"));
    end
    if (isnothing(limit_price) == false && isfinite(limit_price) == false)
        throw(ArgumentError("the limit_price must be a finite number"));
    end

    # read the order to replace: its tag, its class, and its legs. The first row is the order, and each leg of a
    # multi-leg order follows in a row of its own -
    client = _client(configuration);
    original = _rows(Alpaca.api(client, Alpaca.MyOrderEndpointModel(id = order_id)));
    if (isempty(original) == true)
        throw(ArgumentError("Alpaca returned no order with the order_id $(order_id)"));
    end
    order = original[1];
    structure = (_row_text(order, "order_class") == "mleg");

    # only a multi-leg order takes a limit price of zero or less, because its net price is negative for a credit -
    if (isnothing(limit_price) == false && limit_price <= 0 && structure == false)
        throw(ArgumentError("the limit_price must be greater than zero. Only a multi-leg order takes a negative " *
            "limit_price, which is a credit"));
    end

    # the row of the replacement in sent.csv: the symbol of the order, or the underlying of a multi-leg order, and the
    # new quantity and limit price, or the old ones when the call does not change them -
    old_tag = _row_text(order, "client_order_id");
    record_symbol = _row_text(order, "symbol");
    if (structure == true && length(original) > 1)
        record_symbol = _option_underlying(_row_text(original[2], "symbol"));
    end
    record_qty = qty;
    if (isnothing(record_qty) == true)
        record_qty = _row_number(order, "qty");
    end
    record_price = limit_price;
    if (isnothing(record_price) == true)
        record_price = _row_number(order, "limit_price");
    end

    # a practicum order with a fill is not replaced, because Alpaca's replacement of a partly filled order can buy or
    # sell more than the ticket asks. The refusal gets a row under the order's own tag. The message gives the run.jl
    # orders command for the order's type, which cancels the order, waits for the cancel, and sends the unfilled
    # quantity: price for a limit order, and market for a market order -
    ordered = _row_number(order, "qty");
    filled = _row_number(order, "filled_qty");
    if (_practicum_tag(old_tag) == true && isnothing(filled) == false && filled > 0)
        refusal = (tag = old_tag, symbol = record_symbol, side = _row_text(order, "side"), qty = record_qty,
            type = _row_text(order, "type"), limit_price = record_price, structure = structure);
        reason = "the order $(old_tag) has filled all $(_log_number(filled)), so it has nothing left to replace.";
        if (isnothing(ordered) == false && ordered > filled)
            reason = "the order $(old_tag) has $(_log_number(filled)) filled, and replacing a partly filled order " *
                "can buy or sell more than the ticket asks. In the practicum folder, run julia --project=. " *
                "--startup-file=no run.jl orders price $(old_tag) <limit price>, which cancels the order, waits for " *
                "the cancel, and sends the quantity that has not filled as a new limit order.";
            if (_row_text(order, "type") == "market")
                reason = "the order $(old_tag) has $(_log_number(filled)) filled, and replacing a partly filled " *
                    "order can buy or sell more than the ticket asks. In the practicum folder, run julia --project=. " *
                    "--startup-file=no run.jl orders market $(old_tag), which cancels the order, waits for the " *
                    "cancel, and sends the quantity that has not filled as a new market order.";
            end
        end
        _record_order(configuration, refusal, "refused", reason);
        throw(ArgumentError(reason));
    end

    # the replacement of a practicum order keeps the order's quantity, which can be the unfilled part of its ticket
    # order. Any other qty is refused, with a row under the order's own tag -
    if (_practicum_tag(old_tag) == true && isnothing(qty) == false && isnothing(ordered) == false && qty != ordered)
        refusal = (tag = old_tag, symbol = record_symbol, side = _row_text(order, "side"), qty = record_qty,
            type = _row_text(order, "type"), limit_price = record_price, structure = structure);
        reason = "the order $(old_tag) is a practicum order, so its replacement keeps the order's quantity, " *
            "$(_log_number(ordered)). Leave out qty.";
        _record_order(configuration, refusal, "refused", reason);
        throw(ArgumentError(reason));
    end

    # the replacement of a practicum order gets the next tag of its ticket order, so that its fills count with the
    # ticket order. Any other client_order_id is refused, with a row under the order's own tag -
    if (_practicum_tag(old_tag) == true)
        next_tag = _replacement_tag(client, old_tag, configuration);
        if (isnothing(client_order_id) == false && client_order_id != next_tag)
            refusal = (tag = old_tag, symbol = record_symbol, side = _row_text(order, "side"), qty = record_qty,
                type = _row_text(order, "type"), limit_price = record_price, structure = structure);
            reason = "the order $(old_tag) is a practicum order, so its replacement gets the tag $(next_tag), which " *
                "counts with its ticket order. Leave out client_order_id.";
            _record_order(configuration, refusal, "refused", reason);
            throw(ArgumentError(reason));
        end
        client_order_id = next_tag;
    end

    # an order that is not a practicum order cannot take a practicum tag, because its replacement would count with a
    # ticket order that it never belonged to. The refusal writes no row: neither tag belongs to a ticket -
    if (_practicum_tag(old_tag) == false && _practicum_tag(client_order_id) == true)
        order_name = old_tag;
        if (isempty(order_name) == true)
            order_name = order_id;
        end
        throw(ArgumentError("the order $(order_name) is not a practicum order, so its replacement cannot take a tag " *
            "that starts with prac-. Choose another client_order_id, or leave it out."));
    end
    record = (tag = client_order_id, symbol = record_symbol, side = _row_text(order, "side"), qty = record_qty,
        type = _row_text(order, "type"), limit_price = record_price, structure = structure);

    # call Alpaca. A refused replacement gets its row too, and the error goes back to the language model -
    model = Alpaca.MyReplaceOrderEndpointModel(id = order_id, qty = qty, time_in_force = time_in_force,
        limit_price = limit_price, stop_price = stop_price, trail = trail, client_order_id = client_order_id);
    df = nothing;
    try
        df = Alpaca.api(client, model);
    catch exception
        _record_order(configuration, record, "refused", _refusal_reason(exception));
        rethrow();
    end
    rows = _rows(df);
    summary = _order_row_summary(rows[1]);
    _record_order(configuration, record, "sent", _row_text(summary, "status"));
    return Dict{String,Any}("order" => summary);
end

# cancel_order: cancel one open order, by its identifier -
function _cancel_order(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, ["order_id"]);
    order_id = _text_argument(arguments, "order_id"; required = true);
    Alpaca.cancel(_client(configuration), order_id);
    return Dict{String,Any}("canceled" => order_id);
end

# cancel_all_orders: cancel every open order of the account -
function _cancel_all_orders(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, String[]);
    df = Alpaca.cancel(_client(configuration); all = true);
    rows = _rows(df);
    return Dict{String,Any}("canceled" => rows, "count" => length(rows));
end

# get_positions: the open positions of the account -
function _get_positions(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, String[]);
    df = Alpaca.api(_client(configuration), Alpaca.MyPositionsEndpointModel());
    rows = _rows(df);
    return Dict{String,Any}("positions" => rows, "count" => length(rows));
end

# get_position: the open position in one symbol -
function _get_position(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, ["symbol"]);
    symbol = uppercase(_text_argument(arguments, "symbol"; required = true));
    df = Alpaca.api(_client(configuration), Alpaca.MyPositionEndpointModel(symbol = symbol));
    rows = _rows(df);
    return Dict{String,Any}("position" => rows[1]);
end

# close_position: close all or part of the position in one symbol at market -
function _close_position(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    # read the arguments -
    _check_argument_names(arguments, ["symbol", "qty", "percentage"]);
    symbol = uppercase(_text_argument(arguments, "symbol"; required = true));
    qty = _number_argument(arguments, "qty"); # shares, contracts, or coins
    percentage = _number_argument(arguments, "percentage"); # percent of the position
    if (isnothing(qty) == false && isnothing(percentage) == false)
        throw(ArgumentError("give qty or percentage, not both"));
    end
    if (isnothing(percentage) == false && percentage > 100)
        throw(ArgumentError("the percentage must be at most 100"));
    end

    # call Alpaca -
    order = Base.close(_client(configuration), symbol; qty = qty, percentage = percentage);
    return Dict{String,Any}("order" => _order_summary(order));
end

# close_all_positions: close every position of the account at market -
function _close_all_positions(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, ["cancel_orders"]);
    cancel_orders = _boolean_argument(arguments, "cancel_orders"; default = false);
    df = Base.close(_client(configuration); all = true, cancel_orders = cancel_orders);
    rows = _rows(df);
    return Dict{String,Any}("closed" => rows, "count" => length(rows));
end

# exercise_option: ask Alpaca to exercise an option position. Alpaca answers with no body -
function _exercise_option(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, ["symbol"]);
    symbol = _text_argument(arguments, "symbol"; required = true);
    Alpaca.api(_client(configuration), Alpaca.MyExerciseOptionEndpointModel(symbol = symbol));
    return Dict{String,Any}("exercise_requested" => symbol);
end

# do_not_exercise_option: tell Alpaca not to exercise an option position at expiration. Alpaca answers with no body -
function _do_not_exercise_option(arguments::AbstractDict, configuration::AbstractDict)::Dict{String,Any}

    _check_argument_names(arguments, ["symbol"]);
    symbol = _text_argument(arguments, "symbol"; required = true);
    Alpaca.api(_client(configuration), Alpaca.MyDoNotExerciseOptionEndpointModel(symbol = symbol));
    return Dict{String,Any}("do_not_exercise_requested" => symbol);
end

# Add the tools of this file to the list of tools of the server -
function _add_orders_tools!(tools::Array{MyMCPToolModel,1})::Nothing

    none = Dict{String,Any}(); # the properties of a tool that takes no arguments

    properties = Dict{String,Any}();
    properties["status"] = _property("string", "Which orders: open (the default), closed, or all.";
        allowed = ["open", "closed", "all"]);
    properties["limit"] = _property("integer", "The most orders to return, from 1 to $(MAX_ROWS). The default is 50.");
    properties["symbols"] = _symbols_property("Only the orders of these ticker symbols. Leave out for every symbol.");
    push!(tools, build(MyMCPToolModel, (name = "get_orders",
        description = "The orders of the account, newest first, with their status and filled quantities.",
        inputschema = _input_schema(properties, String[]), handler = _get_orders)));

    properties = Dict{String,Any}();
    properties["order_id"] = _property("string", "The identifier of the order, from submit_order or get_orders. Give order_id or client_order_id, not both.");
    properties["client_order_id"] = _property("string", "The client order id that was given when the order was submitted. Give order_id or client_order_id, not both.");
    push!(tools, build(MyMCPToolModel, (name = "get_order",
        description = "One order, by its identifier or its client order id: its status, filled quantity, and average fill price (USD).",
        inputschema = _input_schema(properties, String[]), handler = _get_order)));

    properties = Dict{String,Any}();
    properties["symbol"] = _property("string", "The ticker symbol, e.g., JPM.");
    properties["side"] = _property("string", "buy or sell."; allowed = ["buy", "sell"]);
    properties["qty"] = _property("number", "The number of shares. Give qty or notional, not both.");
    properties["notional"] = _property("number", "The dollar amount to trade (USD), for a fractional order. Give qty or notional, not both.");
    properties["type"] = _property("string", "market (the default) fills at the best available price. limit fills " *
        "at the limit_price or better. stop becomes a market order at the stop_price. stop_limit becomes a limit " *
        "order at the stop_price. trailing_stop follows the price by trail_price or trail_percent.";
        allowed = ["market", "limit", "stop", "stop_limit", "trailing_stop"]);
    properties["limit_price"] = _property("number", "The limit price (USD per share). Required for a limit or stop_limit order.");
    properties["time_in_force"] = _property("string", "day (the default) cancels the order at the close if it has " *
        "not filled. gtc keeps it open until it fills or is canceled. opg and cls fill at the open and at the close. " *
        "ioc and fok fill at once, or are canceled."; allowed = ["day", "gtc", "opg", "cls", "ioc", "fok"]);
    properties["stop_price"] = _property("number", "The stop price (USD per share), for a stop or stop_limit order.");
    properties["trail_price"] = _property("number", "The distance that a trailing_stop order follows the price (USD per share). Give trail_price or trail_percent.");
    properties["trail_percent"] = _property("number", "The distance that a trailing_stop order follows the price (percent). Give trail_price or trail_percent.");
    properties["extended_hours"] = _property("boolean", "true lets the order fill outside regular trading hours. It needs a limit order with time_in_force day.");
    properties["client_order_id"] = _property("string", "An identifier of your own for the order, to read it back " *
        "with get_order. The server adds a row to logs/paper/sent.csv for an order whose identifier starts with prac-, " *
        "a practicum order.");
    properties["order_class"] = _property("string", "simple (one order), bracket (an entry with a take-profit and a stop-loss exit), " *
        "oco (a take-profit and a stop-loss exit for an open position), or oto (an entry with one exit).";
        allowed = ["simple", "bracket", "oco", "oto"]);
    properties["take_profit_limit_price"] = _property("number", "The limit price of the take-profit exit (USD per share).");
    properties["stop_loss_stop_price"] = _property("number", "The stop price of the stop-loss exit (USD per share).");
    properties["stop_loss_limit_price"] = _property("number", "The limit price of the stop-loss exit (USD per share). Needs stop_loss_stop_price.");
    properties["position_intent"] = _property("string", "For an option contract symbol only: buy_to_open or sell_to_open " *
        "opens a position, and buy_to_close or sell_to_close closes one. The first word must match the side. With a " *
        "position_intent, qty is a whole number of contracts and limit_price is in USD per share of the underlying. " *
        "Leave out for a stock order."; allowed = POSITION_INTENTS);
    push!(tools, build(MyMCPToolModel, (name = "submit_order",
        description = "Submit one stock order to the paper account, with an optional take-profit and stop-loss exit, or " *
            "one option contract order with a position_intent. Returns the order with its identifier and status.",
        inputschema = _input_schema(properties, ["symbol", "side"]), handler = _submit_order)));

    properties = Dict{String,Any}();
    leg_properties = Dict{String,Any}();
    leg_properties["symbol"] = _property("string", "The option contract symbol, e.g., AAPL261218C00200000.");
    leg_properties["side"] = _property("string", "buy or sell."; allowed = ["buy", "sell"]);
    leg_properties["ratio"] = _property("integer", "The contracts of this leg for each unit of the structure. The default is 1.");
    leg_properties["position_intent"] = _property("string", "buy_to_open or sell_to_open (the default, from the side) opens " *
        "a position, and buy_to_close or sell_to_close closes one. The first word must match the side.";
        allowed = POSITION_INTENTS);
    properties["legs"] = _property("array", "One to four legs. Each leg is an object with a symbol and a side, and optionally a ratio and a position_intent.");
    properties["legs"]["items"] = _input_schema(leg_properties, ["symbol", "side"]);
    properties["legs"]["minItems"] = 1;
    properties["legs"]["maxItems"] = 4;
    properties["qty"] = _property("integer", "The number of units of the structure, in whole contracts. The default is 1.");
    properties["type"] = _property("string", "limit (the default) fills at the limit_price or better. market fills at the best available price.";
        allowed = ["market", "limit"]);
    properties["limit_price"] = _property("number", "The limit price (USD per share of the underlying, as Alpaca quotes option prices, and one contract covers 100 shares). " *
        "For two or more legs it is the net price of one unit: positive is a debit, negative is a credit.");
    properties["time_in_force"] = _property("string", "day (the default) cancels the order at the close if it has not filled.";
        allowed = ["day", "gtc", "ioc", "fok"]);
    properties["client_order_id"] = _property("string", "An identifier of your own for the order, to read it back " *
        "with get_order. The server adds a row to logs/paper/sent.csv for an order whose identifier starts with prac-, " *
        "a practicum order.");
    properties["extended_hours"] = _property("boolean", "true lets the order fill outside regular trading hours.");
    push!(tools, build(MyMCPToolModel, (name = "submit_option_order",
        description = "Submit one option order to the paper account: one leg, or a structure of two to four legs as a " *
            "single order. Each leg opens a position, or closes one when its position_intent says so. Quantities are in " *
            "contracts. Returns the order with its identifier and status.",
        inputschema = _input_schema(properties, ["legs"]), handler = _submit_option_order)));

    properties = Dict{String,Any}();
    properties["symbol"] = _property("string", "The crypto pair, e.g., BTC/USD.");
    properties["side"] = _property("string", "buy or sell."; allowed = ["buy", "sell"]);
    properties["qty"] = _property("number", "The number of coins. Give qty or notional, not both.");
    properties["notional"] = _property("number", "The dollar amount to trade (USD). Give qty or notional, not both.");
    properties["type"] = _property("string", "market (the default) fills at the best available price. limit fills at the " *
        "limit_price or better. stop_limit becomes a limit order at the stop_price."; allowed = ["market", "limit", "stop_limit"]);
    properties["time_in_force"] = _property("string", "gtc (the default) keeps the order open until it fills or is canceled. " *
        "ioc fills at once, or is canceled."; allowed = ["gtc", "ioc"]);
    properties["limit_price"] = _property("number", "The limit price (USD per coin). Required for a limit or stop_limit order.");
    properties["stop_price"] = _property("number", "The stop price (USD per coin), for a stop_limit order.");
    properties["client_order_id"] = _property("string", "An identifier of your own for the order, to read it back " *
        "with get_order. The server adds a row to logs/paper/sent.csv for an order whose identifier starts with prac-, " *
        "a practicum order.");
    push!(tools, build(MyMCPToolModel, (name = "submit_crypto_order",
        description = "Submit one crypto order to the paper account, by coins or by dollar amount. " *
            "Returns the order with its identifier and status.",
        inputschema = _input_schema(properties, ["symbol", "side"]), handler = _submit_crypto_order)));

    properties = Dict{String,Any}();
    properties["order_id"] = _property("string", "The identifier of the open order to replace.");
    properties["qty"] = _property("number", "The new quantity (shares, contracts, or coins).");
    properties["time_in_force"] = _property("string", "The new time in force.";
        allowed = ["day", "gtc", "opg", "cls", "ioc", "fok"]);
    properties["limit_price"] = _property("number", "The new limit price (USD per share, USD per share of the " *
        "underlying for an option, or USD per coin). For a multi-leg order it is the net price of one unit: positive " *
        "is a debit, negative is a credit.");
    properties["stop_price"] = _property("number", "The new stop price (USD per share or per coin).");
    properties["trail"] = _property("number", "The new trail of a trailing stop order (USD per share, or percent).");
    properties["client_order_id"] = _property("string", "A new identifier of your own for the order. Leave it out to " *
        "replace a practicum order, whose identifier starts with prac-, so that the new order keeps the practicum tag. " *
        "A practicum order refuses any other client_order_id.");
    push!(tools, build(MyMCPToolModel, (name = "replace_order",
        description = "Replace an open order of the paper account with new values, and return the new order, which has a new " *
            "identifier. Give at least one change. The new order of a practicum order gets the tag of its ticket order " *
            "with the next number added, e.g., prac-20261203-02-1 for prac-20261203-02, and the server adds a row for it " *
            "to logs/paper/sent.csv. A practicum order that has partly filled cannot be replaced: in the practicum " *
            "folder, run julia --project=. --startup-file=no run.jl orders price <tag> <limit price> for a limit " *
            "order, or julia --project=. --startup-file=no run.jl orders market <tag> for a market order. Alpaca " *
            "answers \"pending replacement\" when the order is replaced or canceled again before Alpaca has accepted " *
            "the last change: wait, and try again.",
        inputschema = _input_schema(properties, ["order_id"]), handler = _replace_order)));

    properties = Dict{String,Any}();
    properties["order_id"] = _property("string", "The identifier of the open order to cancel.");
    push!(tools, build(MyMCPToolModel, (name = "cancel_order",
        description = "Cancel one open order of the paper account. Alpaca answers \"pending replacement\" when the order was " *
            "replaced or canceled before Alpaca has accepted the last change: wait, and try again.",
        inputschema = _input_schema(properties, ["order_id"]), handler = _cancel_order)));

    push!(tools, build(MyMCPToolModel, (name = "cancel_all_orders",
        description = "Cancel every open order of the paper account.",
        inputschema = _input_schema(none, String[]), handler = _cancel_all_orders)));

    push!(tools, build(MyMCPToolModel, (name = "get_positions",
        description = "The open positions of the account: the quantity of each (shares, contracts, or coins), the average " *
            "entry price, the market value, and the unrealized profit or loss (USD).",
        inputschema = _input_schema(none, String[]), handler = _get_positions)));

    properties = Dict{String,Any}();
    properties["symbol"] = _property("string", "The ticker symbol, the option contract symbol, or the crypto pair, e.g., AAPL or BTC/USD.");
    push!(tools, build(MyMCPToolModel, (name = "get_position",
        description = "The open position in one symbol: its quantity (shares, contracts, or coins), average entry price, " *
            "market value, and unrealized profit or loss (USD).",
        inputschema = _input_schema(properties, ["symbol"]), handler = _get_position)));

    properties = Dict{String,Any}();
    properties["symbol"] = _property("string", "The symbol of the position to close, e.g., AAPL or BTC/USD.");
    properties["qty"] = _property("number", "The quantity to close (shares, contracts, or coins). Give qty or percentage, not both.");
    properties["percentage"] = _property("number", "The percent of the position to close, up to 100. Give qty or percentage, not both.");
    push!(tools, build(MyMCPToolModel, (name = "close_position",
        description = "Close all or part of the position in one symbol at market. Leave out qty and percentage to close the " *
            "whole position. Returns the closing order.",
        inputschema = _input_schema(properties, ["symbol"]), handler = _close_position)));

    properties = Dict{String,Any}();
    properties["cancel_orders"] = _property("boolean", "true cancels the open orders before the positions close. The default is false.");
    push!(tools, build(MyMCPToolModel, (name = "close_all_positions",
        description = "Close every position of the paper account at market. Returns the status of each position.",
        inputschema = _input_schema(properties, String[]), handler = _close_all_positions)));

    properties = Dict{String,Any}();
    properties["symbol"] = _property("string", "The option symbol or the contract id of the position.");
    push!(tools, build(MyMCPToolModel, (name = "exercise_option",
        description = "Exercise an option position of the paper account. The position is in contracts.",
        inputschema = _input_schema(properties, ["symbol"]), handler = _exercise_option)));

    push!(tools, build(MyMCPToolModel, (name = "do_not_exercise_option",
        description = "Tell Alpaca not to exercise an option position of the paper account at expiration.",
        inputschema = _input_schema(properties, ["symbol"]), handler = _do_not_exercise_option)));

    return nothing;
end
# --- PRIVATE METHODS ABOVE HERE ------------------------------------------------------------------------------- #
