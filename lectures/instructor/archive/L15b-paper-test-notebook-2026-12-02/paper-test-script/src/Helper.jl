# Helper.jl: helpers for the paper test (the safety checks, the new daily bars, the day's ticket of limit orders,
# the ticket files, the fills, the close-out, and the comparison with the engine's fills). Loaded by Include.jl.

import TOML # reads the endpoint line of the credentials file

# the safety rule of the paper test, and the layout of the credentials file. They are not strategy settings, so they
# stay fixed, in one place. The tag prefixes are set at the top of run.jl -
const _PAPER_ENDPOINT = "https://paper-api.alpaca.markets/v2"; # the only endpoint that the paper test trades on
const _CREDENTIALS_TABLE = "Credentials"; # the table of alpaca-mcp/conf/apidata-template.toml that holds the endpoint

"""
    credentials_path()::String

The path of the credentials file of the paper account. The paper test reads the same file as the practicum:

1. The file named by the environment variable `ALPACA_CREDENTIALS`, when it is set.
2. Otherwise, `apidata.toml` in the `.alpaca` folder of the home folder, the file the practicum guide has students make.

The Alpaca server in `alpaca-mcp/` uses the same rule, so `run.jl` and the AI assistant trade in the same account. The
function only checks that the file exists. It never opens the file, so it never reads the key or the secret.

### Returns
- `String`: the path of the credentials file.

### Errors
- `ArgumentError` when the file does not exist. The message names the path.

### Example
```julia
path = credentials_path();
check_paper_endpoint(path); # stop unless the file holds the paper endpoint
client = Alpaca.load_client(path; section = "Credentials"); # the ; keeps the key and the secret off the screen
check_paper_client(client); # stop unless the client trades on the paper endpoint
```
"""
function credentials_path()::String

    # the environment variable comes first, and then the practicum's file -
    path = get(ENV, "ALPACA_CREDENTIALS", "");
    if length(path) > 0
        path = expanduser(path);
    else
        path = joinpath(homedir(), ".alpaca", "apidata.toml");
    end

    # stop with a plain message when the file does not exist -
    if isfile(path) == false
        throw(ArgumentError("There is no credentials file at $(path). Copy alpaca-mcp/conf/apidata-template.toml " *
            "to ~/.alpaca/apidata.toml, as the practicum guide shows, and put the key and the secret of your paper " *
            "account in it."));
    end

    # checks -
    @assert isfile(path) "the credentials file must exist"

    # return -
    return path;
end

"""
    check_paper_endpoint(path::String)::Nothing

Stop unless the credentials file at `path` holds the paper endpoint, `https://paper-api.alpaca.markets/v2`. The paper
test sends orders only to a paper account, never to a live account. The function reads the file with
[TOML.parsefile](https://docs.julialang.org/en/v1/stdlib/TOML/#TOML.parsefile) and looks only at the `endpoint` line
of the `[Credentials]` table. `Alpaca.load_client` drops a slash at the end of the endpoint, so the check drops it too.

The function never returns or prints the key or the secret. Its messages never quote the file, because a line of the
file could hold the key or the secret.

### Arguments
- `path::String`: the path of the credentials file, from `credentials_path`.

### Returns
- `Nothing`. The function returns only when the endpoint is the paper endpoint.

### Errors
- `ArgumentError` when the file does not exist, is not a TOML file, has no `[Credentials]` table or no endpoint line,
  or holds an endpoint other than the paper endpoint.

### Example
```julia
path = credentials_path(_PATH_TO_CONF);
check_paper_endpoint(path); # returns nothing for the paper endpoint, and stops for a live endpoint
```
"""
function check_paper_endpoint(path::String)::Nothing

    # the file must exist -
    if isfile(path) == false
        throw(ArgumentError("There is no credentials file at $(path)."));
    end

    # read the file. A read error can quote a line of the file, which could hold the key or the secret. So we keep
    # only whether the read worked, and we throw a plain error after the try block -
    data = Dict{String,Any}();
    file_is_toml = true;
    try
        data = TOML.parsefile(path);
    catch
        file_is_toml = false;
    end
    if file_is_toml == false
        throw(ArgumentError("The credentials file at $(path) is not a TOML file. Copy conf/apidata-template.toml " *
            "again, and put the key and the secret between the quotes."));
    end

    # the [Credentials] table, and its endpoint line -
    table = get(data, _CREDENTIALS_TABLE, nothing);
    if (table isa AbstractDict) == false
        throw(ArgumentError("The credentials file at $(path) has no [Credentials] table. Copy " *
            "conf/apidata-template.toml again."));
    end
    endpoint = get(table, "endpoint", nothing);
    if (endpoint isa AbstractString) == false
        throw(ArgumentError("The [Credentials] table of $(path) has no endpoint line. Copy " *
            "conf/apidata-template.toml again."));
    end

    # the endpoint must be the paper endpoint. The message does not quote the endpoint line -
    is_paper = (rstrip(endpoint, '/') == _PAPER_ENDPOINT);
    if is_paper == false
        throw(ArgumentError("The endpoint in $(path) is not the paper endpoint, $(_PAPER_ENDPOINT). The paper test " *
            "trades only in a paper account, so it stops here."));
    end

    # checks -
    @assert is_paper == true "the endpoint must be the paper endpoint"

    # return -
    return nothing;
end

"""
    check_paper_client(client::Alpaca.AlpacaClient)::Nothing

Stop unless the loaded client sends its orders to the paper endpoint, `https://paper-api.alpaca.markets/v2`. The
client is the object that sends the orders, so this check covers every way of building it, whatever file or table it
came from. The check reads only the trading URL of the client, and its message never shows any field of the client,
because a wrong file could put the key or the secret in that URL.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, from `Alpaca.load_client`.

### Returns
- `Nothing`. The function returns only when the trading URL of the client is the paper endpoint.

### Errors
- `ArgumentError` when the trading URL of the client is not the paper endpoint.

### Example
```julia
path = credentials_path(_PATH_TO_CONF);
check_paper_endpoint(path);
client = Alpaca.load_client(path; section = "Credentials"); # the ; keeps the key and the secret off the screen
check_paper_client(client);
```
"""
function check_paper_client(client::Alpaca.AlpacaClient)::Nothing

    # the trading URL of the client, without a slash at the end -
    is_paper = (rstrip(client.trading_url, '/') == _PAPER_ENDPOINT);

    # stop when the client trades anywhere but the paper endpoint. The message shows no field of the client -
    if is_paper == false
        throw(ArgumentError("The client does not send orders to the paper endpoint, $(_PAPER_ENDPOINT). The paper " *
            "test trades only in a paper account, so it stops here."));
    end

    # checks -
    @assert is_paper == true "the client must trade on the paper endpoint"

    # return -
    return nothing;
end

# --- the network calls ------------------------------------------------------------------------------------------- #
# Every request to Alpaca goes through the functions below. The request of each call carries the key and the secret in
# its headers, and the text of a network error (an HTTP.RequestError) prints the whole request. So each function keeps
# only the type name of the error and its HTTP status code, and it throws a plain ErrorException after its try block
# ends. An error thrown inside a catch block would print the first error too ("caused by: ..."), with the headers.
# An interrupt (Ctrl-C) during a request can reach these functions inside an error of HTTP.jl, which holds the request.
# So each function looks for the interrupt with is_interrupt, and throws a new InterruptException after its try block.

"""
    is_interrupt(e)::Bool

Check whether the caught error `e` is an interrupt (Ctrl-C). HTTP.jl wraps an interrupt that arrives during a request in
its own error (a `RequestError` or a `ConnectError`), and keeps the interrupt in the `error` field. So we follow the
`error` field down, at most 3 levels below `e`.

### Arguments
- `e`: the caught error.

### Returns
- `Bool`: `true` when `e`, or an error inside it, is an `InterruptException`, and `false` otherwise.

### Example
```julia
is_interrupt(InterruptException()) # true
is_interrupt(ErrorException("the order was not sent")) # false
```
"""
function is_interrupt(e)::Bool

    # look at the caught error, then follow its error field down, at most 3 levels -
    found = false;
    current = e;
    for level ∈ 0:3
        if current isa InterruptException
            found = true;
            break;
        end
        if hasproperty(current, :error) == false
            break;
        end
        current = getproperty(current, :error);
    end

    # return -
    return found;
end

"""
    _request_failure(action::String, e)::String

The plain message of a failed request: what the request did, the type name of the error, and the HTTP status code
of the error when it has one. For Alpaca's own refusal, an `Alpaca.AlpacaError`, the message also keeps Alpaca's
error code and its message, the reason of the refusal. The fields of an `AlpacaError` (`status`, `code`, `message`,
and `body`) hold only Alpaca's response, never the request. For every other error, the message never holds the text
of the error or any field that holds the request.

### Arguments
- `action::String`: what the request did, for example `"read the market clock"`.
- `e`: the error that the request threw.

### Returns
- `String`: the message, for example `"The request to read the market clock failed (RequestError). ..."`, or
  `"The request to send the order l15b-20261201-01 failed (AlpacaError, HTTP status 403, code 40310000: insufficient
  buying power)."`.

### Example
```julia
_request_failure("read the market clock", e) # inside a catch block: keep only this message
```
"""
function _request_failure(action::String, e)::String

    # the type name of the error -
    message = "The request to " * action * " failed (" * string(nameof(typeof(e)));

    if e isa Alpaca.AlpacaError

        # Alpaca's refusal: the HTTP status, Alpaca's error code, and Alpaca's message. These fields hold only the
        # response, so the reason of the refusal is kept. The raw body is left out -
        message = message * ", HTTP status " * string(e.status);
        if isnothing(e.code) == false
            message = message * ", code " * string(e.code);
        end
        message = message * ": " * e.message * ").";
    else

        # any other error: the HTTP status code, when the error has one (an HTTP.StatusError), and nothing else -
        if hasfield(typeof(e), :status) == true
            status = getfield(e, :status);
            if status isa Integer
                message = message * ", HTTP status " * string(status);
            end
        end
        message = message * "). The paper test shows no other part of the error, because the request holds the " *
            "key and the secret.";
    end

    # checks -
    @assert startswith(message, "The request to ") "the message names the request"

    # return -
    return message;
end

"""
    _safe_api(client::Alpaca.AlpacaClient, model::Alpaca.AbstractAlpacaEndpointModel, action::String)

Send one read request with the SDK's `Alpaca.api` call. When the request fails, the function throws a plain
`ErrorException` from `_request_failure`, after its try block ends, so the error of the SDK is never printed.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `model::Alpaca.AbstractAlpacaEndpointModel`: the endpoint model of the request.
- `action::String`: what the request does, for the message of a failed request.

### Returns
- The table that `Alpaca.api` returns for the model (a `DataFrame`).

### Errors
- `ErrorException` with a plain message when the request fails.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
clock = _safe_api(client, Alpaca.MyClockEndpointModel(), "read the market clock");
```
"""
function _safe_api(client::Alpaca.AlpacaClient, model::Alpaca.AbstractAlpacaEndpointModel, action::String)

    # send the request, and keep only a plain message when it fails -
    result = nothing;
    failed = false;
    interrupted = false;
    message = "";
    try
        result = Alpaca.api(client, model);
    catch e
        # HTTP.jl can wrap an interrupt (Ctrl-C) in its own error, which holds the request. So we keep only a flag -
        if is_interrupt(e) == true
            interrupted = true;
        else
            failed = true;
            message = _request_failure(action, e);
        end
    end

    # throw after the try block, so that the error of the SDK is not printed with it: a new interrupt, or the plain
    # message -
    if interrupted == true
        throw(InterruptException());
    end
    if failed == true
        throw(ErrorException(message));
    end

    # checks -
    @assert result !== nothing "a request that did not fail returns a table"

    # return -
    return result;
end

"""
    read_orders_page(client::Alpaca.AlpacaClient; page_size::Int, until::Union{Nothing,String})::DataFrame

One page of the account's order history: the newest `page_size` orders of every status, submitted before the
`until` time. `all_orders` reads the whole history with this function.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `page_size::Int`: the orders on the page, from 1 to 500.
- `until::Union{Nothing,String}`: the time limit of the page, from `_page_until`, or `nothing` for the newest page.

### Returns
- `DataFrame`: the SDK's orders table, newest first.

### Errors
- `ErrorException` with a plain message when the request fails.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
page = read_orders_page(client; page_size = 500, until = nothing); # the newest 500 orders
```
"""
function read_orders_page(client::Alpaca.AlpacaClient; page_size::Int, until::Union{Nothing,String})::DataFrame

    # check the inputs -
    if page_size < 1 || page_size > 500
        throw(ArgumentError("The page size must be from 1 to 500 orders."));
    end

    # read the page -
    model = Alpaca.MyOrdersEndpointModel(status = "all", limit = page_size, until = until, direction = "desc");
    page = _safe_api(client, model, "read the order history");

    # checks -
    @assert hasproperty(page, :client_order_id) "the page is an orders table"

    # return -
    return page;
end

"""
    read_account_equity(client::Alpaca.AlpacaClient)::Float64

The equity of the paper account, the value of its cash and its positions (USD). The account table also holds the
account's id and number, so it stays inside this function.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.

### Returns
- `Float64`: the equity (USD).

### Errors
- `ErrorException` with a plain message when the request fails, or when the account table has no equity.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
equity = read_account_equity(client); # USD
```
"""
function read_account_equity(client::Alpaca.AlpacaClient)::Float64

    # read the account table, and keep only the equity -
    account = _safe_api(client, Alpaca.MyAccountEndpointModel(), "read the account");
    if nrow(account) != 1 || ismissing(account.equity[1]) == true
        throw(ErrorException("The account table has no equity."));
    end
    equity = Float64(account.equity[1]); # USD

    # checks -
    @assert isfinite(equity) "the equity must be a number"

    # return -
    return equity;
end

"""
    read_clock(client::Alpaca.AlpacaClient)::Bool

Read the market clock, and return whether the market is open now.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.

### Returns
- `Bool`: `true` when the market is open.

### Errors
- `ErrorException` with a plain message when the request fails.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
check_market_open(read_clock(client), send_orders); # stop when we send orders while the market is closed
```
"""
function read_clock(client::Alpaca.AlpacaClient)::Bool

    # read the clock table -
    clock = _safe_api(client, Alpaca.MyClockEndpointModel(), "read the market clock");
    if nrow(clock) != 1 || ismissing(clock.is_open[1]) == true
        throw(ErrorException("The market clock has no open or closed state."));
    end
    is_open = Bool(clock.is_open[1]);

    # checks -
    @assert nrow(clock) == 1 "the clock table has one row"

    # return -
    return is_open;
end

"""
    read_positions(client::Alpaca.AlpacaClient)::Dict{String,Float64}

The shares of each ticker that the paper account holds. A short position has negative shares.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.

### Returns
- `Dict{String,Float64}`: the shares of each ticker in the account.

### Errors
- `ErrorException` with a plain message when the request fails.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
positions = read_positions(client); # for example Dict("AAA" => 50.0)
```
"""
function read_positions(client::Alpaca.AlpacaClient)::Dict{String,Float64}

    # read the positions table -
    table = _safe_api(client, Alpaca.MyPositionsEndpointModel(), "read the positions");

    # the shares of each ticker, from the rows with a ticker and a number of shares -
    positions = Dict{String,Float64}();
    for r ∈ 1:nrow(table)
        if ismissing(table.symbol[r]) == false && ismissing(table.qty[r]) == false
            positions[String(table.symbol[r])] = Float64(table.qty[r]);
        end
    end

    # checks -
    @assert length(positions) <= nrow(table) "one entry per position at most"

    # return -
    return positions;
end

"""
    read_daily_bars(client::Alpaca.AlpacaClient, symbols::Vector{String}; start::Date, finish::Union{Nothing,Date},
        adjustment::String, feed::String, batch_size::Int, page_limit::Int)::DataFrame

The daily bars of the tickers in `symbols`, from `start` through `finish`, read in batches of `batch_size` tickers.
A bar without a time, an open, a close, or a volume is left out.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `symbols::Vector{String}`: the tickers.
- `start::Date`: the first day of the bars.
- `finish::Union{Nothing,Date}`: the last day of the bars, or `nothing` for the latest bars that the account can
  read.
- `adjustment::String`: the price adjustment, for example `"all"` (splits and dividends) or `"raw"` (none).
- `feed::String`: the data feed, for example `"sip"` (the trades of all US exchanges).
- `batch_size::Int`: the tickers per request.
- `page_limit::Int`: the bars per page of a request, at most 10000.

### Returns
- `DataFrame`: one row per bar, with the columns `date::Date`, `ticker::String`, `open`, `close`, and `volume`
  (`Float64`), the layout that `append_bars` reads.

### Errors
- `ArgumentError` when `batch_size` or `page_limit` is below 1.
- `ErrorException` with a plain message when a request fails.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
bars = read_daily_bars(client, ["AAA", "SPY"]; start = Date(2026, 11, 25), finish = Date(2026, 11, 30),
    adjustment = "all", feed = "sip", batch_size = 50, page_limit = 10000);
```
"""
function read_daily_bars(client::Alpaca.AlpacaClient, symbols::Vector{String}; start::Date,
    finish::Union{Nothing,Date}, adjustment::String, feed::String, batch_size::Int, page_limit::Int)::DataFrame

    # check the inputs -
    if batch_size < 1 || page_limit < 1
        throw(ArgumentError("The batch size and the page limit must be at least 1."));
    end

    # read the bars, one batch of tickers at a time -
    bars = DataFrame(date = Date[], ticker = String[], open = Float64[], close = Float64[], volume = Float64[]);
    for first_index ∈ 1:batch_size:length(symbols)
        last_index = min(first_index + batch_size - 1, length(symbols));
        model = Alpaca.MyStockBarsEndpointModel(symbols = symbols[first_index:last_index], timeframe = "1Day",
            start = start, finish = finish, adjustment = adjustment, feed = feed, limit = page_limit);
        page = _safe_api(client, model, "read the daily bars");

        # keep each bar that has a time, a ticker, an open, a close, and a volume -
        for r ∈ 1:nrow(page)
            has_bar = (ismissing(page.timestamp[r]) == false && ismissing(page.symbol[r]) == false &&
                ismissing(page.open[r]) == false && ismissing(page.close[r]) == false &&
                ismissing(page.volume[r]) == false);
            if has_bar == true
                push!(bars, (Date(page.timestamp[r]), String(page.symbol[r]), Float64(page.open[r]),
                    Float64(page.close[r]), Float64(page.volume[r])));
            end
        end
    end

    # checks -
    @assert all(isfinite, bars.close) "every close must be a number"

    # return -
    return bars;
end

"""
    read_quotes(client::Alpaca.AlpacaClient, symbols::Vector{String}; feed::String)::DataFrame

The latest bid and ask of each ticker in `symbols` (USD/share).

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `symbols::Vector{String}`: the tickers.
- `feed::String`: the data feed, for example `"iex"`, which every Alpaca account can read live.

### Returns
- `DataFrame`: one row per ticker, with the columns `ticker::String`, `bid`, and `ask` (USD/share, `missing` when the
  quote has none), the layout that `make_ticket` reads.

### Errors
- `ErrorException` with a plain message when the request fails.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
quotes = read_quotes(client, ["AAA", "BBB"]; feed = "iex");
```
"""
function read_quotes(client::Alpaca.AlpacaClient, symbols::Vector{String}; feed::String)::DataFrame

    # read the latest quotes, and keep the ticker, the bid, and the ask. An empty list of tickers needs no request -
    quotes = DataFrame(ticker = String[], bid = Union{Missing,Float64}[], ask = Union{Missing,Float64}[]);
    if length(symbols) > 0
        latest = _safe_api(client, Alpaca.MyStockLatestQuotesEndpointModel(symbols = symbols, feed = feed),
            "read the latest quotes");
        for r ∈ 1:nrow(latest)
            if ismissing(latest.symbol[r]) == false
                push!(quotes, (String(latest.symbol[r]), latest.bid_price[r], latest.ask_price[r]));
            end
        end
    end

    # checks -
    @assert nrow(quotes) <= length(symbols) "one row per ticker at most"

    # return -
    return quotes;
end

"""
    submit_limit_order(client::Alpaca.AlpacaClient; ticker::String, side::String, qty::Float64, limit_price::Float64,
        time_in_force::String, tag::String)::String

Send one limit order to the paper account, with its tag as its `client_order_id`. Whole shares are sent as a whole
number, and a fraction of a share as it is. Alpaca takes a fractional limit order only for the day.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `ticker::String`: the ticker.
- `side::String`: `"buy"` or `"sell"`.
- `qty::Float64`: the shares, which can be a fraction of a share.
- `limit_price::Float64`: the limit price (USD/share).
- `time_in_force::String`: how long the order stays open, for example `"day"`.
- `tag::String`: the tag of the order, for example `"l15b-20261201-01"`.

### Returns
- `String`: the status of the order that Alpaca returns, for example `"accepted"` or `"new"`.

### Errors
- `ArgumentError` when `qty` or `limit_price` is not positive.
- `ErrorException` with a plain message when the request fails or Alpaca refuses the order.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
status = submit_limit_order(client; ticker = "AAA", side = "buy", qty = 10.5, limit_price = 100.0,
    time_in_force = "day", tag = "l15b-20261201-01");
```
"""
function submit_limit_order(client::Alpaca.AlpacaClient; ticker::String, side::String, qty::Float64,
    limit_price::Float64, time_in_force::String, tag::String)::String

    # check the inputs -
    if qty <= 0.0 || limit_price <= 0.0
        throw(ArgumentError("A limit order needs positive shares and a positive limit price."));
    end

    # the order: whole shares as a whole number, and a fraction of a share as it is -
    order_model = nothing;
    if isinteger(qty) == true
        order_model = Alpaca.MyEquityOrderModel(symbol = ticker, side = side, qty = Int(qty));
    else
        order_model = Alpaca.MyEquityOrderModel(symbol = ticker, side = side, qty = qty);
    end

    # send the order, and keep only a plain message when it fails -
    status = "";
    failed = false;
    interrupted = false;
    message = "";
    try
        order = Alpaca.submit(client, order_model; type = "limit", time_in_force = time_in_force,
            limit_price = limit_price, client_order_id = tag);
        status = String(order.status);
    catch e
        # HTTP.jl can wrap an interrupt (Ctrl-C) in its own error, which holds the request. So we keep only a flag -
        if is_interrupt(e) == true
            interrupted = true;
        else
            failed = true;
            message = _request_failure("send the order " * tag, e);
        end
    end

    # throw after the try block, so that the error of the SDK is not printed with it: a new interrupt, or the plain
    # message -
    if interrupted == true
        throw(InterruptException());
    end
    if failed == true
        throw(ErrorException(message));
    end

    # checks -
    @assert length(status) > 0 "a sent order has a status"

    # return -
    return status;
end

"""
    submit_market_sell(client::Alpaca.AlpacaClient; ticker::String, qty::Float64, time_in_force::String,
        tag::String)::String

Send one market order that sells `qty` shares, with its tag as its `client_order_id`. Whole shares are sent as a
whole number.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `ticker::String`: the ticker.
- `qty::Float64`: the shares to sell.
- `time_in_force::String`: how long the order stays open, for example `"day"`.
- `tag::String`: the tag of the order, for example `"l15b-20261202-01"`.

### Returns
- `String`: the status of the order that Alpaca returns.

### Errors
- `ArgumentError` when `qty` is not positive.
- `ErrorException` with a plain message when the request fails or Alpaca refuses the order.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
status = submit_market_sell(client; ticker = "AAA", qty = 10.0, time_in_force = "day", tag = "l15b-20261202-01");
```
"""
function submit_market_sell(client::Alpaca.AlpacaClient; ticker::String, qty::Float64, time_in_force::String,
    tag::String)::String

    # check the inputs -
    if qty <= 0.0
        throw(ArgumentError("A market sell needs positive shares."));
    end

    # the order: whole shares as a whole number, and a fraction of a share as it is -
    order_model = nothing;
    if isinteger(qty) == true
        order_model = Alpaca.MyEquityOrderModel(symbol = ticker, side = "sell", qty = Int(qty));
    else
        order_model = Alpaca.MyEquityOrderModel(symbol = ticker, side = "sell", qty = qty);
    end

    # send the order, and keep only a plain message when it fails -
    status = "";
    failed = false;
    interrupted = false;
    message = "";
    try
        order = Alpaca.submit(client, order_model; type = "market", time_in_force = time_in_force,
            client_order_id = tag);
        status = String(order.status);
    catch e
        # HTTP.jl can wrap an interrupt (Ctrl-C) in its own error, which holds the request. So we keep only a flag -
        if is_interrupt(e) == true
            interrupted = true;
        else
            failed = true;
            message = _request_failure("send the order " * tag, e);
        end
    end

    # throw after the try block, so that the error of the SDK is not printed with it: a new interrupt, or the plain
    # message -
    if interrupted == true
        throw(InterruptException());
    end
    if failed == true
        throw(ErrorException(message));
    end

    # checks -
    @assert length(status) > 0 "a sent order has a status"

    # return -
    return status;
end

"""
    cancel_order(client::Alpaca.AlpacaClient, id::String; tag::String)::Nothing

Cancel one open order of the paper account, by its Alpaca order id.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `id::String`: the Alpaca id of the order (the `id` column of the orders table).
- `tag::String`: the tag of the order, for the message of a failed request.

### Returns
- `Nothing`.

### Errors
- `ArgumentError` when `id` is empty.
- `ErrorException` with a plain message when the request fails or Alpaca refuses the cancel.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
cancel_order(client, String(history.id[r]); tag = String(history.client_order_id[r]));
```
"""
function cancel_order(client::Alpaca.AlpacaClient, id::String; tag::String)::Nothing

    # check the inputs -
    if length(id) == 0
        throw(ArgumentError("The order id must not be empty."));
    end

    # send the cancel, and keep only a plain message when it fails -
    failed = false;
    interrupted = false;
    message = "";
    try
        Alpaca.cancel(client, id);
    catch e
        # HTTP.jl can wrap an interrupt (Ctrl-C) in its own error, which holds the request. So we keep only a flag -
        if is_interrupt(e) == true
            interrupted = true;
        else
            failed = true;
            message = _request_failure("cancel the order " * tag, e);
        end
    end

    # throw after the try block, so that the error of the SDK is not printed with it: a new interrupt, or the plain
    # message -
    if interrupted == true
        throw(InterruptException());
    end
    if failed == true
        throw(ErrorException(message));
    end

    # checks -
    @assert failed == false "the cancel went out"

    # return -
    return nothing;
end

"""
    _page_until(page::DataFrame)::String

The `until` time of the next page of the order history: the oldest order time on this page, plus 1 millisecond, as
UTC text that ends in `Z`. Alpaca reads `until` as "submitted before this time", so the next page starts at the
oldest order of this page. The order time of each order is the later of its `created_at` and `submitted_at` times.
That time is never earlier than the time Alpaca pages by, so no order is skipped. The SDK keeps times to the
millisecond, so the added millisecond keeps the oldest order of the page on the next page too. `all_orders` drops
that repeat by its `id`.

### Arguments
- `page::DataFrame`: one page of the SDK's orders table, with the columns `parent_id`, `created_at`, and
  `submitted_at` (`DateTime` in UTC, or `missing`).

### Returns
- `String`: the time, for example `"2026-12-01T15:30:00.124Z"`.

### Errors
- `ArgumentError` when no order of the page has a time.

### Example
```julia
_page_until(page) # the until time of the next page
```
"""
function _page_until(page::DataFrame)::String

    # the oldest order time on the page. A leg of a multi-leg order (a row with a parent_id) is part of its parent -
    oldest = DateTime(9999, 12, 31);
    found = false;
    for r ∈ 1:nrow(page)
        if ismissing(page.parent_id[r]) == true
            created = page.created_at[r];
            submitted = page.submitted_at[r];
            order_time = DateTime(1, 1, 1);
            has_time = false;
            if ismissing(created) == false
                order_time = created;
                has_time = true;
            end
            if ismissing(submitted) == false && (has_time == false || submitted > order_time)
                order_time = submitted;
                has_time = true;
            end
            if has_time == true && order_time < oldest
                oldest = order_time;
                found = true;
            end
        end
    end
    if found == false
        throw(ArgumentError("No order on the page has a created or submitted time."));
    end

    # one millisecond later, as UTC text -
    until_time = oldest + Dates.Millisecond(1);
    until_text = Dates.format(until_time, "yyyy-mm-ddTHH:MM:SS.sss") * "Z";

    # checks -
    @assert endswith(until_text, "Z") "the until time must be UTC text"

    # return -
    return until_text;
end

"""
    all_orders(client::Alpaca.AlpacaClient; page_size::Int)::DataFrame

The account's whole order history, read page by page with `read_orders_page`. Each page asks for the newest `page_size` orders of every status, submitted before
the `until` time from `_page_until`. The reading stops
when a page comes back short. Pages overlap by the orders at their boundary time, and each order is kept once, by its
`id`. The safety checks need the whole history: a single call returns only the newest orders (50 by default).

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `page_size::Int`: the orders per page, from 2 to 500, the largest page Alpaca returns. Pages overlap by at least
  one order, so a page of 1 could not move on.

### Returns
- `DataFrame`: the SDK's orders table, newest first, one row per order and one row per leg of a multi-leg order. Its
  columns include `id`, `parent_id`, `client_order_id` (the tag, or `missing` on a leg), `symbol`, `side`, `qty`,
  `filled_qty`, `filled_avg_price` (`missing` when nothing filled), `status`, `created_at`, and `submitted_at`.

### Errors
- `ArgumentError` when `page_size` is not from 2 to 500.
- `ErrorException` when a full page holds no order that was not already read. The history then cannot be read in
  full, so the paper test stops instead of checking part of it.
- `ErrorException` with a plain message when a request fails or Alpaca refuses it (see `_request_failure`).
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
history = all_orders(client; page_size = 500);
order_tags = history_tags(history); # the tag of every order in the account
check_no_practicum_orders(order_tags; practicum_prefix = practicum_prefix);
```
"""
function all_orders(client::Alpaca.AlpacaClient; page_size::Int)::DataFrame

    # check the inputs -
    if page_size < 2 || page_size > 500
        throw(ArgumentError("The page size must be from 2 to 500 orders."));
    end

    # initialize -
    history = DataFrame(); # the orders read so far
    seen = Set{String}(); # the id of every row read so far
    until = nothing; # the first page has no time limit
    reading = true;
    complete = true; # false when a full page brings no new order

    while reading == true

        # read one page: the newest page_size orders of every status, submitted before the until time -
        page = read_orders_page(client; page_size = page_size, until = until);

        # keep the rows not read before, and count the orders of the page (the rows without a parent) -
        new_rows = Int[];
        number_of_orders = 0;
        for r ∈ 1:nrow(page)
            if ismissing(page.parent_id[r]) == true
                number_of_orders = number_of_orders + 1;
            end
            if (page.id[r] ∈ seen) == false
                push!(new_rows, r);
                push!(seen, page.id[r]);
            end
        end
        history = vcat(history, page[new_rows, :]);

        # a short page is the last page. A full page with nothing new means the reading cannot move on -
        if number_of_orders < page_size
            reading = false;
        elseif length(new_rows) == 0
            reading = false;
            complete = false;
        else
            until = _page_until(page);
        end
    end

    # stop when the history could not be read in full -
    if complete == false
        error("The order history could not be read in full: a page of $(page_size) orders held no new order. Try " *
            "a larger page size.");
    end

    # checks -
    @assert complete == true "the whole history must be read"
    @assert nrow(history) == 0 || allunique(history.id) "each order must appear once"

    # return -
    return history;
end

"""
    history_tags(history::DataFrame)::Vector{String}

The tag (`client_order_id`) of every order in the order history. A leg of a multi-leg order has no tag of its own, so
it is left out.

### Arguments
- `history::DataFrame`: the order history, from `all_orders`.

### Returns
- `Vector{String}`: the tags, in the order of the history.

### Example
```julia
history = all_orders(client; page_size = 500);
order_tags = history_tags(history);
```
"""
function history_tags(history::DataFrame)::Vector{String}

    # initialize -
    tags = String[];

    # the tag of each row that has one -
    if "client_order_id" ∈ names(history)
        for r ∈ 1:nrow(history)
            tag = history.client_order_id[r];
            if ismissing(tag) == false && tag !== nothing
                push!(tags, String(tag));
            end
        end
    end

    # checks -
    @assert length(tags) <= nrow(history) "at most one tag per row"

    # return -
    return tags;
end

"""
    check_no_practicum_orders(order_tags::Vector{String}; practicum_prefix::String)::Nothing

Stop when the account has a practicum order. Every practicum order has a tag (the `client_order_id` of the order) that
starts with the practicum prefix, `"prac-"` at the top of `run.jl`. The paper test must not trade in an account after
the practicum has started in it, so the function stops when any tag starts with the practicum prefix, in upper or
lower case.

### Arguments
- `order_tags::Vector{String}`: the tag of every order in the account's order history. The list must cover the whole
  history, from `history_tags(all_orders(...))`, because a single page of orders holds only the newest orders.
- `practicum_prefix::String`: the start of the tag of every practicum order, for example `PRACTICUM_PREFIX` from
  `run.jl`.

### Returns
- `Nothing`. The function returns only when no tag starts with the practicum prefix.

### Errors
- `ArgumentError` when `practicum_prefix` is empty, or when a tag starts with the practicum prefix. The message names
  the first such tag.

### Example
```julia
history = all_orders(client; page_size = 500);
check_no_practicum_orders(history_tags(history); practicum_prefix = practicum_prefix);
```
"""
function check_no_practicum_orders(order_tags::Vector{String}; practicum_prefix::String)::Nothing

    # check the inputs: an empty prefix would match every tag -
    if length(practicum_prefix) == 0
        throw(ArgumentError("The practicum prefix cannot be empty."));
    end

    # find the tags of the practicum orders -
    practicum_tags = String[];
    for k ∈ 1:length(order_tags)
        tag = order_tags[k];
        if startswith(lowercase(tag), lowercase(practicum_prefix)) == true
            push!(practicum_tags, tag);
        end
    end

    # stop when the account has a practicum order -
    if length(practicum_tags) > 0
        throw(ArgumentError("This account has $(length(practicum_tags)) practicum order(s), for example " *
            "$(practicum_tags[1]), with a tag that starts with $(practicum_prefix). The paper test does not trade " *
            "in an account after the practicum has started in it, so it stops here."));
    end

    # checks -
    @assert length(practicum_tags) == 0 "the account must have no practicum orders"

    # return -
    return nothing;
end

"""
    check_market_open(is_open::Bool)::Nothing

Stop when the market is closed. The limit prices of a ticket come from the latest quotes, and the fills are compared
with the open of the order day. While the market is closed, the quotes are stale and the orders would wait for the
next trading day. So `run.jl` writes and sends orders only while the market is open.

### Arguments
- `is_open::Bool`: `true` when the market is open, from `read_clock`.

### Returns
- `Nothing`. The function returns only when the market is open.

### Errors
- `ArgumentError` when `is_open` is `false`.

### Example
```julia
check_market_open(read_clock(client)); # stop unless the market is open
```
"""
function check_market_open(is_open::Bool)::Nothing

    # stop when the market is closed -
    if is_open == false
        throw(ArgumentError("The market is closed, so the paper test writes no ticket and sends no order. Run the " *
            "command again while the market is open, from 9:30 AM to 4:00 PM ET on a trading day."));
    end

    # checks -
    @assert is_open == true "the paper test runs only while the market is open"

    # return -
    return nothing;
end

"""
    append_bars(md::MPC.MyMarketData, bars::DataFrame; last_day::Date)::MPC.MyMarketData

Add the daily bars of new trading days to the stored market data. A new trading day is a date in `bars` after the
last stored day, `md.dates[end]`, and on or before `last_day`. The bars of a day after `last_day` are left out, so
that the bar of a trading day that has not closed yet never enters the market data. The new days go after the stored
days, in date order. A ticker of the market with no bar on a new day gets `NaN` for its open, close, and volume. The
bars hold no Treasury bill rate, so each new day gets the rate of the last stored day, `md.g_f[end]`. Rows of `bars`
on stored days, and rows of tickers outside the market (other than SPY), are left out.

### Arguments
- `md::MPC.MyMarketData`: the stored market data.
- `bars::DataFrame`: the daily bars, one row per day and ticker, with the columns `date::Date`, `ticker::String`,
  `open` (USD/share), `close` (USD/share), and `volume` (shares/day). SPY has its own rows, with the ticker `"SPY"`.
- `last_day::Date`: the last trading day to add, the trading day before today.

### Returns
- `MPC.MyMarketData`: a new market with the new days added. The stored market `md` is not changed. When `bars` has no
  new day, the function returns `md` itself.

### Errors
- `ArgumentError` when `bars` lacks a column, when a new day has no SPY bar (the engine uses SPY on every trading
  day), or when `bars` has two rows of the same ticker on the same day.

### Example
```julia
md_live = append_bars(md, new_bars; last_day = previous_trading_day);
md_live.dates[end] # the last trading day of the market data, now the trading day before today
```
"""
function append_bars(md::MPC.MyMarketData, bars::DataFrame; last_day::Date)::MPC.MyMarketData

    # an empty bars table, with or without columns, has no new day -
    if nrow(bars) == 0
        return md;
    end

    # check the inputs -
    needed_columns = ["date", "ticker", "open", "close", "volume"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(bars)) == false
            throw(ArgumentError("The bars table needs a column named $(needed_columns[k])."));
        end
    end

    # find the new trading days: the dates after the last stored day and on or before last_day, in date order -
    last_stored_day = md.dates[end];
    new_days = Date[];
    for r ∈ 1:nrow(bars)
        day = Date(bars.date[r]);
        if day > last_stored_day && day <= last_day && (day ∈ new_days) == false
            push!(new_days, day);
        end
    end
    sort!(new_days);

    # no new day: the stored market is already up to date -
    if length(new_days) == 0
        return md;
    end

    # the row of bars that holds each new day and ticker. Two rows of the same day and ticker are refused -
    row_of = Dict{Tuple{Date,String},Int}();
    for r ∈ 1:nrow(bars)
        day = Date(bars.date[r]);
        if day > last_stored_day && day <= last_day
            key = (day, String(bars.ticker[r]));
            if haskey(row_of, key) == true
                throw(ArgumentError("The bars table has two rows of $(key[2]) on $(key[1])."));
            end
            row_of[key] = r;
        end
    end

    # every new day needs a SPY bar, because the engine uses SPY on every trading day -
    for k ∈ 1:length(new_days)
        if haskey(row_of, (new_days[k], "SPY")) == false
            throw(ArgumentError("The bars table has no SPY bar on $(new_days[k]). The engine needs SPY on every " *
                "trading day."));
        end
    end

    # initialize: the rows of the new days, with NaN where a ticker has no bar -
    number_of_new_days = length(new_days);
    number_of_tickers = length(md.tickers);
    new_open = fill(NaN, number_of_new_days, number_of_tickers); # USD/share
    new_close = fill(NaN, number_of_new_days, number_of_tickers); # USD/share
    new_volume = fill(NaN, number_of_new_days, number_of_tickers); # shares/day
    new_spy_open = zeros(number_of_new_days); # USD/share
    new_spy_close = zeros(number_of_new_days); # USD/share
    new_g_f = zeros(number_of_new_days); # 1/yr

    # fill in each new day -
    for k ∈ 1:number_of_new_days
        day = new_days[k];

        # the bar of each ticker of the market, when bars has one -
        for j ∈ 1:number_of_tickers
            key = (day, md.tickers[j]);
            if haskey(row_of, key) == true
                r = row_of[key];
                new_open[k, j] = Float64(bars.open[r]);
                new_close[k, j] = Float64(bars.close[r]);
                new_volume[k, j] = Float64(bars.volume[r]);
            end
        end

        # the SPY bar -
        r_spy = row_of[(day, "SPY")];
        new_spy_open[k] = Float64(bars.open[r_spy]);
        new_spy_close[k] = Float64(bars.close[r_spy]);

        # the Treasury bill rate of the last stored day carries forward -
        new_g_f[k] = md.g_f[end];
    end

    # the new market: the stored days, then the new days -
    data = (dates = vcat(md.dates, new_days), tickers = copy(md.tickers), open = vcat(md.open, new_open),
        close = vcat(md.close, new_close), volume = vcat(md.volume, new_volume),
        spy_open = vcat(md.spy_open, new_spy_open), spy_close = vcat(md.spy_close, new_spy_close),
        sector = copy(md.sector), g_f = vcat(md.g_f, new_g_f));
    md_new = MPC.build(MPC.MyMarketData, data);

    # checks -
    number_of_days = length(md_new.dates);
    @assert issorted(md_new.dates) && allunique(md_new.dates) "the trading days must be in increasing order"
    @assert md_new.dates[end] <= last_day "no trading day after last_day"
    @assert size(md_new.open) == (number_of_days, number_of_tickers) "one open per trading day and ticker"
    @assert size(md_new.close) == (number_of_days, number_of_tickers) "one close per trading day and ticker"
    @assert size(md_new.volume) == (number_of_days, number_of_tickers) "one volume per trading day and ticker"
    @assert length(md_new.spy_close) == number_of_days && length(md_new.g_f) == number_of_days "one SPY close and one rate per day"
    @assert all(isfinite, new_spy_close) "SPY must have a close on every new day"

    # return -
    return md_new;
end

"""
    order_tag(day::Date, number::Int; prefix::String)::String

The tag of a paper-test order, `<prefix>YYYYMMDD-NN`: the prefix, the trading day, and the number of the order on that
day, with two digits. With the prefix `"l15b-"` of `run.jl`, the tags read `l15b-YYYYMMDD-NN`. The paper
test sends the tag as the `client_order_id` of the order, and later finds the order by its tag.

### Arguments
- `day::Date`: the trading day of the order.
- `number::Int`: the number of the order on that day, counted from `1`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `String`: the tag, for example `"l15b-20261201-01"`.

### Errors
- `ArgumentError` when `number < 1`, or when `prefix` is empty.

### Example
```julia
order_tag(Date(2026, 12, 1), 2; prefix = tag_prefix) # "l15b-20261201-02"
```
"""
function order_tag(day::Date, number::Int; prefix::String)::String

    # check the inputs -
    if number < 1
        throw(ArgumentError("The number of an order starts at 1."));
    end
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end

    # the prefix, the day, and the number of the order -
    tag = prefix * Dates.format(day, "yyyymmdd") * "-" * lpad(string(number), 2, "0");

    # checks -
    @assert startswith(tag, prefix) "the tag must start with the prefix"

    # return -
    return tag;
end

"""
    next_order_number(tags::Vector{String}, day::Date, prefix::String)::Int

The number of the next paper-test order on the trading day `day`: 1 plus the highest number `NN` among the tags of
the form `<prefix>YYYYMMDD-NN` on that day, or `1` when there are none. Alpaca refuses a second order with the same
tag. The ticket and the close-out can fall on the same day, so each of them starts its numbers after the tags the
account already has on that day.

### Arguments
- `tags::Vector{String}`: the tags already used. The list must cover the account's whole order history, from
  `history_tags(all_orders(...))`, so that no earlier tag of the day is missed.
- `day::Date`: the trading day of the next order.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `Int`: the number of the next order on that day, at least `1`. Tags of other days, tags with another prefix, and
  tags that do not end in a number are left out.

### Errors
- `ArgumentError` when `prefix` is empty.

### Example
```julia
history = all_orders(client; page_size = 500);
first_number = next_order_number(history_tags(history), today(), tag_prefix);
```
"""
function next_order_number(tags::Vector{String}, day::Date, prefix::String)::Int

    # check the inputs -
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end

    # the start of every tag of that day, for example l15b-20261201- -
    day_stem = prefix * Dates.format(day, "yyyymmdd") * "-";

    # the highest number among the tags of that day -
    highest = 0;
    for k ∈ 1:length(tags)
        tag = tags[k];
        if startswith(tag, day_stem) == true
            number_text = chopprefix(tag, day_stem); # the NN at the end of the tag
            if length(number_text) > 0 && all(isdigit, number_text) == true
                number = parse(Int, number_text);
                if number > highest
                    highest = number;
                end
            end
        end
    end
    next_number = highest + 1;

    # checks -
    @assert next_number >= 1 "the order numbers start at 1"

    # return -
    return next_number;
end

"""
    _round_to_cent(price::Float64)::Float64

Round a price to the nearest USD 0.01, with half a cent rounding up, as the practicum does. A mid such as 82.565 is a
little below 82.565 as a binary number, so a millionth of a cent is added before rounding down. The result is rounded
to 2 decimals, so that it prints as 82.57 and not 82.57000000000001.

### Arguments
- `price::Float64`: the price (USD/share).

### Returns
- `Float64`: the price rounded to USD 0.01 (USD/share).

### Example
```julia
_round_to_cent(82.565) # 82.57
```
"""
function _round_to_cent(price::Float64)::Float64

    # whole cents, with half a cent rounding up -
    cents = floor(price / 0.01 + 0.5 + 1e-6);

    # the price of those cents, without the rounding error of the multiplication -
    rounded = round(cents * 0.01; digits = 2);

    # checks -
    @assert abs(rounded - price) <= 0.005 + 1e-9 "the rounded price must be within half a cent of the price"

    # return -
    return rounded;
end

"""
    _round_shares(shares::Float64)::Float64

Round a number of shares toward zero, to a millionth of a share, so that the ticket never buys more than its target,
and never sells short more than its target. The paper account takes fractional shares, so a target can be a fraction
of a share.

### Arguments
- `shares::Float64`: the number of shares, positive for a long position and negative for a short position.

### Returns
- `Float64`: the number of shares, rounded toward zero to a millionth of a share.

### Example
```julia
_round_shares(50.12345678) # 50.123456
```
"""
function _round_shares(shares::Float64)::Float64

    # round toward zero, to a millionth of a share: down for a long position, and up for a short position -
    rounded = round(shares, RoundToZero; digits = 6);

    # checks -
    @assert abs(rounded) <= abs(shares) "rounding must not add shares"
    @assert abs(shares - rounded) < 1e-6 "rounding moves the shares by less than a millionth of a share"

    # return -
    return rounded;
end

"""
    _quote_problem(ticker::String, bid, ask)::String

Say why a quote cannot price an order, or return `""` when it can. A quote cannot price an order when its bid or its
ask is missing or not a number, when the bid or the ask is zero or less, or when the bid is above the ask.

### Arguments
- `ticker::String`: the ticker of the quote.
- `bid`: the best bid (USD/share).
- `ask`: the best ask (USD/share).

### Returns
- `String`: the start of a note that names the ticker and the problem, or `""` when the quote is good.

### Example
```julia
_quote_problem("AAA", 60.0, 50.0) # "The bid of AAA is above its ask"
```
"""
function _quote_problem(ticker::String, bid, ask)::String

    # initialize: no problem yet -
    problem = "";

    # a missing bid or ask, or a bid or ask that is not a number -
    if bid === nothing || ask === nothing || ismissing(bid) || ismissing(ask)
        problem = "The quote of $(ticker) has no bid or no ask";
    elseif isfinite(bid) == false || isfinite(ask) == false
        problem = "The bid or the ask of $(ticker) is not a number";
    elseif bid <= 0.0 || ask <= 0.0
        problem = "The bid or the ask of $(ticker) is zero or less";
    elseif bid > ask
        problem = "The bid of $(ticker) is above its ask";
    end

    # return -
    return problem;
end

"""
    make_ticket(targets::Dict{String,Float64}, held::Dict{String,Float64}, quotes::DataFrame, budget::Float64,
        day::Date; first_number::Int, prefix::String)::NamedTuple{(:orders, :notes)}

The day's ticket: the limit orders that move the paper-test shares to the engine's target book. For each ticker, the
ticket finds:

- __Target shares:__ the shares that the target weight `w` of the budget buys at the mid of the quote,
  `w × budget / mid`, with `mid = (bid + ask) / 2`, rounded down to a millionth of a share. The paper account takes
  fractional shares, and every ticker of the course data can trade in fractions. The paper test holds only long positions, so that the
  close-out can sell every share it bought. A short target counts as `0` shares, with a note.
- __Order quantity:__ the target shares less the held shares. A positive quantity is a buy, and a negative quantity
  is a sell of that many shares. A ticker already at its target gets no order.
- __Limit price:__ the mid rounded to USD 0.01, the practicum's limit-price rule for a stock or an ETF.

The held shares are only the paper-test shares: the filled paper-test buys less the filled paper-test sells (tags
that start with `prefix`), close-out sells included, from `paper_test_shares`. They are never the account's whole
list of positions, so the ticket never sells a share that the paper test did not buy. A ticker missing from `held`
counts as `0` held shares. The tickers of the ticket are the tickers of the target book
and the held tickers. A held ticker outside the target book has a target of `0`, so its order sells those paper-test
shares. The tickers go in alphabetical order, and the tags are numbered in that order, from `first_number`. A ticker
whose quote cannot price an order is left out, with a note, and so is an order worth less than USD 1, the smallest
order that Alpaca takes.

### Arguments
- `targets::Dict{String,Float64}`: the target weight of each ticker (dimensionless), for example
  `result.targets[day]` from `MPC.run_study`.
- `held::Dict{String,Float64}`: the paper-test shares of each ticker (shares), from `paper_test_shares`. A first
  run has an empty `Dict`.
- `quotes::DataFrame`: the latest quotes, with the columns `ticker`, `bid` (USD/share), and `ask` (USD/share). When a
  ticker has two rows, the last row counts, as in the practicum.
- `budget::Float64`: the USD that the paper test invests, the fraction `equity_fraction` of the account's equity (USD).
- `day::Date`: the trading day of the orders, used in the tags.
- `first_number::Int`: the number of the first order on the ticket, from `next_order_number`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `NamedTuple` with two fields:
  - `orders::DataFrame`: one row per order, with the columns `tag`, `ticker`, `side` (`"buy"` or `"sell"`), `qty`
    (shares), and `limit_price` (USD/share).
  - `notes::Vector{String}`: one sentence for each ticker with a short target, and for each ticker left out: no
    quote, a bid or an ask of zero or less, a bid above the ask, or an order worth less than USD 1.

### Errors
- `ArgumentError` when `quotes` lacks a column, when `budget` is not a positive number, when a target weight is not a
  number, when a held value is negative or not a number, when `first_number < 1`, or when `prefix` is empty.

### Example
```julia
history = all_orders(client; page_size = 500);
held = paper_test_shares(paper_test_fills(history; prefix = tag_prefix); prefix = tag_prefix);
first_number = next_order_number(history_tags(history), today(), tag_prefix);
budget = equity_fraction * equity; # the USD that the paper test invests
ticket = make_ticket(result.targets[decision_day], held, quotes, budget, today(); first_number = first_number,
    prefix = tag_prefix);
ticket.orders # the day's orders
ticket.notes # the tickers left out, and why
```
"""
function make_ticket(targets::Dict{String,Float64}, held::Dict{String,Float64}, quotes::DataFrame, budget::Float64,
    day::Date; first_number::Int, prefix::String)::NamedTuple{(:orders, :notes)}

    # check the inputs -
    if first_number < 1
        throw(ArgumentError("The number of the first order starts at 1."));
    end
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end
    needed_columns = ["ticker", "bid", "ask"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(quotes)) == false
            throw(ArgumentError("The quotes table needs a column named $(needed_columns[k])."));
        end
    end
    if isfinite(budget) == false || budget <= 0.0
        throw(ArgumentError("The budget must be a positive number of USD."));
    end
    for ticker ∈ keys(targets)
        if isfinite(targets[ticker]) == false
            throw(ArgumentError("The target weight of $(ticker) is not a number."));
        end
    end
    for ticker ∈ keys(held)
        if isfinite(held[ticker]) == false || held[ticker] < 0.0
            throw(ArgumentError("The held shares of $(ticker) must be a number of 0 or more. The held shares are the " *
                "paper-test buys less the paper-test sells, from paper_test_shares."));
        end
    end

    # the row of each ticker in quotes. When a ticker has two rows, the last row counts -
    quote_row = Dict{String,Int}();
    for r ∈ 1:nrow(quotes)
        quote_row[String(quotes.ticker[r])] = r;
    end

    # the tickers of the ticket: the target book, then the held tickers outside it, in alphabetical order -
    tickers = String[];
    for ticker ∈ keys(targets)
        push!(tickers, ticker);
    end
    for ticker ∈ keys(held)
        if haskey(targets, ticker) == false
            push!(tickers, ticker);
        end
    end
    sort!(tickers);

    # initialize: the columns of the ticket, and the notes -
    tag = String[];
    ticker_column = String[];
    side = String[];
    qty = Float64[]; # shares
    limit_price = Float64[]; # USD/share
    notes = String[];
    number = first_number - 1; # the number of the last order on the ticket

    for k ∈ 1:length(tickers)
        ticker = tickers[k];
        w = get(targets, ticker, 0.0); # the target weight (dimensionless); 0 for a held ticker outside the book
        n_held = get(held, ticker, 0.0); # the paper-test shares held

        # the paper test holds only long positions, so a short target counts as 0 shares, with a note -
        if w < 0.0
            push!(notes, "The target of $(ticker) is a short position, and the paper test holds only long positions, " *
                "so the ticket uses a target of 0 shares for $(ticker).");
            w = 0.0;
        end

        # a ticker with no target and no held shares needs no order -
        if w == 0.0 && n_held == 0.0
            continue;
        end

        # the quote: a ticker whose quote cannot price an order is left out, with a note -
        problem = "";
        bid = NaN;
        ask = NaN;
        if haskey(quote_row, ticker) == false
            problem = "There is no quote for $(ticker)";
        else
            bid = quotes.bid[quote_row[ticker]];
            ask = quotes.ask[quote_row[ticker]];
            problem = _quote_problem(ticker, bid, ask);
        end
        if problem != ""
            push!(notes, problem * ", so the ticket leaves out its order.");
            continue;
        end

        # the target shares, at the mid of the quote -
        mid = (bid + ask) / 2.0; # USD/share
        target_shares = _round_shares(w * budget / mid);

        # the order: the target shares less the held shares. A ticker at its target gets no order. A gap below a
        # millionth of a share is a rounding error of the held shares, not an order -
        order_shares = target_shares - n_held;
        if abs(order_shares) < 1e-6
            continue;
        end

        # a positive quantity buys, and a negative quantity sells -
        order_side = "buy";
        if order_shares < 0.0
            order_side = "sell";
        end

        # Alpaca does not take an order worth less than USD 1, so the ticket leaves it out, with a note -
        order_price = _round_to_cent(mid); # USD/share
        if abs(order_shares) * order_price < 1.0
            push!(notes, "The order of $(ticker) is worth less than USD 1, the smallest order that Alpaca takes, so the " *
                "ticket leaves it out.");
            continue;
        end

        # add the order to the ticket -
        number = number + 1;
        push!(tag, order_tag(day, number; prefix = prefix));
        push!(ticker_column, ticker);
        push!(side, order_side);
        push!(qty, abs(order_shares));
        push!(limit_price, order_price);
    end
    orders = DataFrame(tag = tag, ticker = ticker_column, side = side, qty = qty, limit_price = limit_price);

    # checks -
    @assert allunique(orders.tag) "every order needs its own tag"
    @assert all(orders.qty .> 0.0) "every order trades a positive number of shares"
    @assert all(orders.limit_price .> 0.0) "every limit price must be positive"
    @assert allunique(orders.ticker) "one order per ticker"
    for k ∈ 1:nrow(orders)
        if orders.side[k] == "sell"
            @assert orders.qty[k] <= get(held, orders.ticker[k], 0.0) + 1e-9 "a sell trades only paper-test shares"
        end
    end

    # return -
    return (orders = orders, notes = notes);
end

"""
    _number_or_nan(x)::Float64

The number `x` as a `Float64`, or `NaN` when `x` is `nothing` or `missing`. The broker gives `nothing` for the fill
price of an order that has not filled, and a saved CSV file gives `missing` for an empty cell.

### Arguments
- `x`: a number, `nothing`, or `missing`.

### Returns
- `Float64`: the number, or `NaN`.

### Example
```julia
_number_or_nan(nothing) # NaN
```
"""
function _number_or_nan(x)::Float64

    # nothing or missing has no number -
    value = NaN;
    if x === nothing
        value = NaN;
    elseif ismissing(x) == true
        value = NaN;
    else
        value = Float64(x);
    end

    # return -
    return value;
end

"""
    fills_table(orders::DataFrame, broker::DataFrame)::DataFrame

The fills of the ticket's orders. Each order of the ticket is matched, by its tag, to the broker's order with the
same `client_order_id`. An order the broker does not list has no fill, and its status is `"not found"`.

### Arguments
- `orders::DataFrame`: the ticket, from `make_ticket`, with the columns `tag`, `ticker`, `side`, `qty`, and
  `limit_price`.
- `broker::DataFrame`: the broker's orders, for example the order history from `all_orders`, with the columns
  `client_order_id`, `filled_qty` (shares), `filled_avg_price` (USD/share, `nothing` or `missing` when nothing
  filled), and `status`, for example `"filled"`, `"partially_filled"`, or `"canceled"`. Rows of other orders, and rows
  without a `client_order_id`, are left out.

### Returns
- `DataFrame`: one row per order of the ticket, in the order of the ticket, with the columns `tag`, `ticker`, `side`,
  `qty` (shares), `filled_qty` (shares), `filled_avg_price` (USD/share, `NaN` when nothing filled), `status`, and
  `matched` (`true` when the broker lists the order).

### Errors
- `ArgumentError` when `orders` or `broker` lacks a column.

### Example
```julia
history = all_orders(client; page_size = 500);
fills = fills_table(ticket.orders, history);
fills[fills.matched .== false, :] # the orders the broker does not list
```
"""
function fills_table(orders::DataFrame, broker::DataFrame)::DataFrame

    # check the inputs -
    order_columns = ["tag", "ticker", "side", "qty"];
    for k ∈ 1:length(order_columns)
        if (order_columns[k] ∈ names(orders)) == false
            throw(ArgumentError("The orders table needs a column named $(order_columns[k])."));
        end
    end
    broker_columns = ["client_order_id", "filled_qty", "filled_avg_price", "status"];
    for k ∈ 1:length(broker_columns)
        if (broker_columns[k] ∈ names(broker)) == false
            throw(ArgumentError("The broker table needs a column named $(broker_columns[k])."));
        end
    end

    # the row of each client_order_id in broker. Alpaca keeps each client_order_id unique, so the first row counts. A
    # leg of a multi-leg order has no client_order_id of its own, and is left out -
    broker_row = Dict{String,Int}();
    for r ∈ 1:nrow(broker)
        id_value = broker.client_order_id[r];
        if ismissing(id_value) == false && id_value !== nothing
            id = String(id_value);
            if haskey(broker_row, id) == false
                broker_row[id] = r;
            end
        end
    end

    # initialize: the columns of the fills -
    number_of_orders = nrow(orders);
    filled_qty = zeros(number_of_orders); # shares
    filled_avg_price = fill(NaN, number_of_orders); # USD/share
    status = fill("not found", number_of_orders);
    matched = fill(false, number_of_orders);

    # match each order of the ticket to the broker's order with the same tag -
    for k ∈ 1:number_of_orders
        tag = String(orders.tag[k]);
        if haskey(broker_row, tag) == true
            r = broker_row[tag];
            filled = _number_or_nan(broker.filled_qty[r]);
            if isnan(filled) == true
                filled = 0.0; # no filled quantity means nothing filled
            end
            filled_qty[k] = filled;
            filled_avg_price[k] = _number_or_nan(broker.filled_avg_price[r]);
            status[k] = String(broker.status[r]);
            matched[k] = true;
        end
    end
    fills = DataFrame(tag = String.(orders.tag), ticker = String.(orders.ticker), side = String.(orders.side),
        qty = Float64.(orders.qty), filled_qty = filled_qty, filled_avg_price = filled_avg_price, status = status,
        matched = matched);

    # checks -
    @assert nrow(fills) == nrow(orders) "one row per order of the ticket"
    @assert all(fills.filled_qty .>= 0.0) "the filled shares cannot be negative"
    @assert all(fills.filled_qty .<= fills.qty .+ 1e-9) "an order cannot fill more shares than it asks for"

    # return -
    return fills;
end

"""
    paper_test_fills(history::DataFrame; prefix::String)::DataFrame

The fills of every paper-test order in the order history: the orders whose tag starts with `prefix`, the close-out
orders included. The table has the columns of `fills_table`, so `paper_test_shares` and `closeout_orders` can read
it.

### Arguments
- `history::DataFrame`: the order history, from `all_orders`, with the columns `client_order_id`, `symbol`, `side`,
  `qty`, `filled_qty`, `filled_avg_price`, and `status`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `DataFrame`: one row per paper-test order, in the order of the history, with the columns `tag`, `ticker`, `side`,
  `qty` (shares), `filled_qty` (shares), `filled_avg_price` (USD/share, `NaN` when nothing filled), `status`, and
  `matched` (`true`).

### Errors
- `ArgumentError` when `history` lacks a column, or when `prefix` is empty.

### Example
```julia
history = all_orders(client; page_size = 500);
fills_all = paper_test_fills(history; prefix = tag_prefix); # every paper-test order, close-outs included
```
"""
function paper_test_fills(history::DataFrame; prefix::String)::DataFrame

    # check the inputs -
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end
    needed_columns = ["client_order_id", "symbol", "side", "qty", "filled_qty", "filled_avg_price", "status"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(history)) == false
            throw(ArgumentError("The order history needs a column named $(needed_columns[k])."));
        end
    end

    # initialize: the columns of the fills -
    tag = String[];
    ticker = String[];
    side = String[];
    qty = Float64[]; # shares
    filled_qty = Float64[]; # shares
    filled_avg_price = Float64[]; # USD/share
    status = String[];

    # keep each order whose tag starts with the prefix -
    for r ∈ 1:nrow(history)
        id_value = history.client_order_id[r];
        if ismissing(id_value) == false && id_value !== nothing && startswith(String(id_value), prefix) == true
            filled = _number_or_nan(history.filled_qty[r]);
            if isnan(filled) == true
                filled = 0.0; # no filled quantity means nothing filled
            end
            push!(tag, String(id_value));
            push!(ticker, String(history.symbol[r]));
            push!(side, String(history.side[r]));
            push!(qty, _number_or_nan(history.qty[r]));
            push!(filled_qty, filled);
            push!(filled_avg_price, _number_or_nan(history.filled_avg_price[r]));
            push!(status, String(history.status[r]));
        end
    end
    fills = DataFrame(tag = tag, ticker = ticker, side = side, qty = qty, filled_qty = filled_qty,
        filled_avg_price = filled_avg_price, status = status, matched = fill(true, length(tag)));

    # checks -
    @assert all(fills.filled_qty .>= 0.0) "the filled shares cannot be negative"

    # return -
    return fills;
end

"""
    paper_test_shares(fills::DataFrame; prefix::String)::Dict{String,Float64}

The paper-test shares of each ticker: the filled shares of the paper-test buys less the filled shares of the
paper-test sells, close-out sells included. Only orders whose tag starts with `prefix` count, so shares bought outside
the paper test never count. A ticker whose buys and sells cancel is left out. A negative count means the paper test
sold more than it bought, and `make_ticket` refuses it.

### Arguments
- `fills::DataFrame`: the fills of every paper-test order in the account's history, from `paper_test_fills`, with the
  columns `tag`, `ticker`, `side`, and `filled_qty` (shares).
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `Dict{String,Float64}`: the paper-test shares of each ticker (shares).

### Errors
- `ArgumentError` when `fills` lacks a column, or when `prefix` is empty.

### Example
```julia
held = paper_test_shares(paper_test_fills(history; prefix = tag_prefix); prefix = tag_prefix);
```
"""
function paper_test_shares(fills::DataFrame; prefix::String)::Dict{String,Float64}

    # check the inputs -
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end
    needed_columns = ["tag", "ticker", "side", "filled_qty"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(fills)) == false
            throw(ArgumentError("The fills table needs a column named $(needed_columns[k])."));
        end
    end

    # add the filled buys and subtract the filled sells of the paper-test orders, by ticker -
    net = Dict{String,Float64}(); # shares
    for k ∈ 1:nrow(fills)
        is_paper_test = startswith(String(fills.tag[k]), prefix);
        filled = Float64(fills.filled_qty[k]); # shares
        if is_paper_test == true && filled > 0.0
            ticker = String(fills.ticker[k]);
            if fills.side[k] == "buy"
                net[ticker] = get(net, ticker, 0.0) + filled;
            elseif fills.side[k] == "sell"
                net[ticker] = get(net, ticker, 0.0) - filled;
            end
        end
    end

    # leave out the tickers whose buys and sells cancel -
    shares = Dict{String,Float64}();
    for ticker ∈ keys(net)
        if abs(net[ticker]) > 1e-9
            shares[ticker] = net[ticker];
        end
    end

    # checks -
    for ticker ∈ keys(shares)
        @assert isfinite(shares[ticker]) "the paper-test shares must be a number"
    end

    # return -
    return shares;
end

"""
    closeout_orders(fills::DataFrame, positions::Dict{String,Float64}, day::Date; first_number::Int,
        prefix::String)::DataFrame

The market orders that close the positions the paper test opened, so that none remain when the practicum starts.
For each ticker, the close-out sells the paper-test shares: the filled paper-test buys less the filled paper-test
sells (tags that start with `prefix`), earlier close-out sells included, from `paper_test_shares`. It never sells more
than the account holds, and it skips a ticker whose paper-test shares are not positive. Shares from any other order,
and the shares of an order that did not fill, stay in the account. Each close-out order gets its own tag, numbered
from `first_number`, so that a close-out on the same day as a ticket never reuses a tag of the ticket.

### Arguments
- `fills::DataFrame`: the fills of every paper-test order in the account's history, earlier close-outs included, from
  `paper_test_fills`, with the columns `tag`, `ticker`, `side`, and `filled_qty` (shares).
- `positions::Dict{String,Float64}`: the shares of each ticker that the account holds now, from the account's
  positions (shares). The close-out uses them only as a cap on the shares it sells.
- `day::Date`: the trading day of the close-out orders, used in the tags.
- `first_number::Int`: the number of the first close-out order, from `next_order_number`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `DataFrame`: one row per ticker to sell, in alphabetical order, with the columns `tag`, `ticker`, `side`
  (`"sell"`), `qty` (shares), and `type` (`"market"`).

### Errors
- `ArgumentError` when `fills` lacks a column, when `first_number < 1`, or when `prefix` is empty.

### Example
```julia
history = all_orders(client; page_size = 500); # read after the open paper-test orders are canceled
fills_all = paper_test_fills(history; prefix = tag_prefix);
first_number = next_order_number(history_tags(history), today(), tag_prefix);
closeout = closeout_orders(fills_all, positions, today(); first_number = first_number, prefix = tag_prefix);
closeout # the market orders that sell the paper-test shares
```
"""
function closeout_orders(fills::DataFrame, positions::Dict{String,Float64}, day::Date; first_number::Int,
    prefix::String)::DataFrame

    # check the inputs -
    needed_columns = ["tag", "ticker", "side", "filled_qty"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(fills)) == false
            throw(ArgumentError("The fills table needs a column named $(needed_columns[k])."));
        end
    end
    if first_number < 1
        throw(ArgumentError("The number of the first order starts at 1."));
    end
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end

    # the paper-test shares of each ticker: the filled paper-test buys less the filled paper-test sells -
    paper_shares = paper_test_shares(fills; prefix = prefix); # shares

    # sell the paper-test shares, never more than the account holds, and tag each order from first_number. A ticker
    # whose paper-test shares are not positive has nothing to sell -
    tickers = sort(collect(keys(paper_shares)));
    tag = String[];
    ticker_column = String[];
    qty = Float64[]; # shares
    number = first_number - 1; # the number of the last close-out order
    for k ∈ 1:length(tickers)
        ticker = tickers[k];
        n_paper = paper_shares[ticker]; # the paper-test shares
        n_account = get(positions, ticker, 0.0); # the shares the account holds now
        n_sell = min(n_paper, n_account);
        if n_paper > 0.0 && n_sell > 0.0
            number = number + 1;
            push!(tag, order_tag(day, number; prefix = prefix));
            push!(ticker_column, ticker);
            push!(qty, n_sell);
        end
    end
    closeout = DataFrame(tag = tag, ticker = ticker_column, side = fill("sell", length(qty)), qty = qty,
        type = fill("market", length(qty)));

    # checks -
    @assert allunique(closeout.tag) "every close-out order needs its own tag"
    for k ∈ 1:nrow(closeout)
        @assert closeout.qty[k] <= positions[closeout.ticker[k]] "the close-out never sells more than the account holds"
        @assert closeout.qty[k] <= paper_shares[closeout.ticker[k]] "the close-out sells only paper-test shares"
    end

    # return -
    return closeout;
end

"""
    _is_open_paper_test_order(tag, status::String; prefix::String)::Bool

True when an order of the order history is a paper-test order (its tag starts with `prefix`) that can still fill. An
order can no longer fill when its status is `filled`, `canceled`, `expired`, `replaced`, or `rejected`.

### Arguments
- `tag`: the tag of the order, its `client_order_id` (`String`, or `missing` for an order with no tag).
- `status::String`: the status of the order, for example `"new"` or `"filled"`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `Bool`: `true` for an open paper-test order.

### Example
```julia
_is_open_paper_test_order("l15b-20261201-01", "new"; prefix = "l15b-") # true
_is_open_paper_test_order("l15b-20261201-01", "filled"; prefix = "l15b-") # false
```
"""
function _is_open_paper_test_order(tag, status::String; prefix::String)::Bool

    # the statuses of an order that can no longer fill -
    closed_statuses = ["filled", "canceled", "expired", "replaced", "rejected"];

    # an open paper-test order has a paper-test tag and a status that is not closed -
    is_paper_test = (ismissing(tag) == false && startswith(String(tag), prefix) == true);
    is_closed = (status ∈ closed_statuses);
    is_open = (is_paper_test == true && is_closed == false);

    # return -
    return is_open;
end

"""
    count_open_orders(history::DataFrame; prefix::String)::Int

The number of paper-test orders in the order history that can still fill. An order can no longer fill when its status
is `filled`, `canceled`, `expired`, `replaced`, or `rejected`.

### Arguments
- `history::DataFrame`: the order history, from `all_orders`, with the columns `client_order_id` and `status`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `Int`: the number of open paper-test orders.

### Errors
- `ArgumentError` when `history` lacks a column, or when `prefix` is empty.

### Example
```julia
history = all_orders(client; page_size = 500);
number_open = count_open_orders(history; prefix = tag_prefix);
```
"""
function count_open_orders(history::DataFrame; prefix::String)::Int

    # check the inputs -
    needed_columns = ["client_order_id", "status"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(history)) == false
            throw(ArgumentError("The order history needs a column named $(needed_columns[k])."));
        end
    end
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end

    # count the paper-test orders that can still fill -
    number_open = 0;
    for r ∈ 1:nrow(history)
        if _is_open_paper_test_order(history.client_order_id[r], String(history.status[r]); prefix = prefix) == true
            number_open = number_open + 1;
        end
    end

    # checks -
    @assert number_open >= 0 "the number of open orders cannot be negative"

    # return -
    return number_open;
end

"""
    send_orders(client::Alpaca.AlpacaClient, orders::DataFrame; time_in_force::String, confirm::Bool)::DataFrame

Send the orders of a ticket through the Alpaca API, one at a time, with each tag as the order's `client_order_id`. For
each order, the function prints one line that says what the order trades. With `confirm = true`, it then asks
`Send this order? [y/n]` and sends the order only when you type `y`. A limit order is sent with `submit_limit_order`,
and a market order, which only sells, with `submit_market_sell`.

An order that Alpaca refuses gets the status `"refused: "` and a plain message, and the loop goes on to the next
order. An order you do not send gets the status `"skipped"`. An interrupt (Ctrl-C) stops the loop at the order it
interrupts.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `orders::DataFrame`: the orders of a ticket, from `ticket_table` or `read_ticket`, with the columns `tag`, `ticker`,
  `side`, `qty` (shares), `type` (`"limit"` or `"market"`), and `limit_price` (USD/share, `NaN` for a market order).
- `time_in_force::String`: how long each order stays open, for example `"day"`.
- `confirm::Bool`: `true` asks before each order is sent, and `false` sends every order.

### Returns
- `DataFrame`: one row per order, with the columns `tag`, `ticker`, and `status`, for example `"accepted"`,
  `"skipped"`, or `"refused: ..."`.

### Errors
- `ArgumentError` when a market order buys, or when an order has a type other than `"limit"` or `"market"`.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
ticket = read_ticket(joinpath(_PATH_TO_LOGS, "ticket-2026-12-03.toml"));
sent = send_orders(client, ticket.orders; time_in_force = "day", confirm = true); # asks y or n for each order
```
"""
function send_orders(client::Alpaca.AlpacaClient, orders::DataFrame; time_in_force::String, confirm::Bool)::DataFrame

    # check the inputs: a limit order, or a market order that sells -
    for k ∈ 1:nrow(orders)
        if orders.type[k] == "market" && orders.side[k] != "sell"
            throw(ArgumentError("A market order of the paper test only sells: order $(orders.tag[k]) buys."));
        end
        if orders.type[k] != "market" && orders.type[k] != "limit"
            throw(ArgumentError("Order $(orders.tag[k]) must be a limit order or a market order."));
        end
    end

    # initialize: one row for each order -
    sent = DataFrame(tag = String[], ticker = String[], status = String[]);
    number_of_orders = nrow(orders);

    # say what each order trades, ask before sending it when confirm is true, and send it -
    for k ∈ 1:number_of_orders
        tag = String(orders.tag[k]);
        ticker = String(orders.ticker[k]);
        summary = order_summary(String(orders.side[k]), Float64(orders.qty[k]), ticker, String(orders.type[k]),
            Float64(orders.limit_price[k]));
        println("Order $(k) of $(number_of_orders), $(tag): $(summary)");
        will_send = true;
        if confirm == true
            print("Send this order? [y/n] ");
            answer = readline();
            if lowercase(Base.strip(answer)) != "y" # Base.strip: another package also has a strip function
                will_send = false;
            end
        end

        # send the order. A refused order gets a plain message, with no part of the request -
        status = "skipped";
        interrupted = false;
        if will_send == true
            try
                if orders.type[k] == "limit"
                    status = submit_limit_order(client; ticker = ticker, side = String(orders.side[k]),
                        qty = Float64(orders.qty[k]), limit_price = Float64(orders.limit_price[k]),
                        time_in_force = time_in_force, tag = tag); # the shares can be a fraction
                else
                    status = submit_market_sell(client; ticker = ticker, qty = Float64(orders.qty[k]),
                        time_in_force = time_in_force, tag = tag);
                end
            catch err
                # an interrupt (Ctrl-C) stops the loop after the try block. Any other error of Helper.jl is a plain
                # message, with no part of the request -
                if is_interrupt(err) == true
                    interrupted = true;
                else
                    message = "the order was not sent";
                    if err isa ErrorException
                        message = err.msg;
                    end
                    status = "refused: " * message;
                end
            end
        end
        if interrupted == true
            throw(InterruptException());
        end
        println("  ", status);
        push!(sent, (tag, ticker, status));
    end

    # checks -
    @assert nrow(sent) == nrow(orders) "one row per order of the ticket"

    # return -
    return sent;
end

"""
    cancel_open_orders(client::Alpaca.AlpacaClient, history::DataFrame; prefix::String)::Int

Cancel every open paper-test order in the order history, so that no order fills after we read the fills. An order
whose status is `pending_cancel` is skipped, because an earlier run already sent its cancel. A cancel that Alpaca
refuses prints a plain message, and the loop goes on. An interrupt (Ctrl-C) stops the loop.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `history::DataFrame`: the order history, from `all_orders`, with the columns `id`, `client_order_id`, and
  `status`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.

### Returns
- `Int`: the number of cancels sent.

### Errors
- `ArgumentError` when `prefix` is empty.
- `InterruptException`, a new one with no part of the request, when you press Ctrl-C.

### Example
```julia
history = all_orders(client; page_size = 500);
number_canceled = cancel_open_orders(client, history; prefix = tag_prefix);
```
"""
function cancel_open_orders(client::Alpaca.AlpacaClient, history::DataFrame; prefix::String)::Int

    # check the inputs -
    if length(prefix) == 0
        throw(ArgumentError("The tag prefix cannot be empty."));
    end

    # cancel each open paper-test order whose cancel is not pending -
    number_canceled = 0;
    for r ∈ 1:nrow(history)
        tag = history.client_order_id[r];
        status = String(history.status[r]);
        is_open = _is_open_paper_test_order(tag, status; prefix = prefix);
        is_pending_cancel = (status == "pending_cancel"); # an earlier run sent its cancel
        if is_open == true && is_pending_cancel == false
            interrupted = false;
            try
                cancel_order(client, String(history.id[r]); tag = String(tag));
                number_canceled = number_canceled + 1;
            catch err
                # an interrupt (Ctrl-C) stops the loop after the try block. Any other error of Helper.jl is a plain
                # message, with no part of the request -
                if is_interrupt(err) == true
                    interrupted = true;
                else
                    message = "the cancel of $(tag) was not sent";
                    if err isa ErrorException
                        message = err.msg;
                    end
                    println(message);
                end
            end
            if interrupted == true
                throw(InterruptException());
            end
        end
    end

    # checks -
    @assert number_canceled >= 0 "the number of cancels cannot be negative"

    # return -
    return number_canceled;
end

"""
    read_after_cancels(client::Alpaca.AlpacaClient; prefix::String, page_size::Int, checks::Int,
        wait::Float64)::NamedTuple{(:history, :number_open)}

Read the whole order history after the cancels: every `wait` seconds, at most `checks` times, until no paper-test
order is open. An order whose cancel is pending can still fill, so `run.jl` reads the fills only after every
paper-test order is closed.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `prefix::String`: the start of the tag of every paper-test order, for example `TAG_PREFIX` from `run.jl`.
- `page_size::Int`: the orders per page of each read, from 2 to 500.
- `checks::Int`: the most reads of the order history, `CANCEL_CHECKS` from `run.jl`.
- `wait::Float64`: the seconds before each read, `CANCEL_WAIT` from `run.jl`.

### Returns
- `NamedTuple` with two fields:
  - `history::DataFrame`: the last order history read, from `all_orders`.
  - `number_open::Int`: the paper-test orders still open in that history.

### Errors
- `ArgumentError` when `checks < 1` or `wait` is not positive.
- `ErrorException` with a plain message when a request fails.

### Example
```julia
after = read_after_cancels(client; prefix = tag_prefix, page_size = page_size, checks = cancel_checks,
    wait = cancel_wait);
after.number_open # 0 when every paper-test order is closed
```
"""
function read_after_cancels(client::Alpaca.AlpacaClient; prefix::String, page_size::Int, checks::Int,
    wait::Float64)::NamedTuple{(:history, :number_open),Tuple{DataFrame,Int}}

    # check the inputs -
    if checks < 1
        throw(ArgumentError("The order history is read at least once after the cancels."));
    end
    if isfinite(wait) == false || wait <= 0.0
        throw(ArgumentError("The wait between two reads of the order history must be positive (seconds)."));
    end

    # read the order history until no paper-test order is open, at most checks times -
    history = DataFrame();
    number_open = 0;
    for check ∈ 1:checks
        sleep(wait);
        history = all_orders(client; page_size = page_size);
        number_open = count_open_orders(history; prefix = prefix);
        if number_open == 0
            break;
        end
    end

    # checks -
    @assert number_open >= 0 "the number of open orders cannot be negative"

    # return -
    return (history = history, number_open = number_open);
end

"""
    compare_fills(fills::DataFrame, engine_open::Dict{String,Float64})::NamedTuple{(:table, :fill_share,
        :usd_difference)}

Compare the paper account's fills with the engine's fills. The engine fills every order in full at the next open. The
paper account fills a limit order at its fill price, or leaves it unfilled. We value both sets of fills at the
engine's next-open price. At that price, an unfilled order leaves the wealth unchanged, and a filled order changes the
wealth by its shares times the gap between the fill price and the engine's price.

The wealth difference of an order is the wealth that the paper fill costs, compared with the engine's fill:

- __Buy:__ filled shares × (paper fill price − engine price).
- __Sell:__ filled shares × (engine price − paper fill price).

A positive difference means the paper fills leave less wealth than the engine's fills.

### Arguments
- `fills::DataFrame`: the fills, from `fills_table`, with the columns `ticker`, `side`, `qty` (shares), `filled_qty`
  (shares), and `filled_avg_price` (USD/share).
- `engine_open::Dict{String,Float64}`: the engine's fill price of each ticker, the open of the trading day after the
  decision (USD/share).

### Returns
- `NamedTuple` with three fields:
  - `table::DataFrame`: one row per order, with the columns `ticker`, `side`, `qty` (shares), `filled_qty` (shares),
    `fill_share` (the share of the ordered shares that filled, dimensionless), `paper_price` and `engine_price`
    (USD/share), `usd_per_share` (paper price − engine price, USD/share, `NaN` when nothing filled), and
    `usd_difference` (USD).
  - `fill_share::Float64`: the share of all ordered shares that filled (dimensionless), `NaN` when there are no
    orders.
  - `usd_difference::Float64`: the wealth difference of all orders (USD).

### Errors
- `ArgumentError` when `fills` lacks a column, or when a filled order has no fill price or no engine price.

### Example
```julia
comparison = compare_fills(fills, engine_open);
comparison.fill_share # the share of the ordered shares that filled
comparison.usd_difference # the wealth the paper fills cost, compared with the engine's fills (USD)
```
"""
function compare_fills(fills::DataFrame, engine_open::Dict{String,Float64})::NamedTuple{(:table, :fill_share,
    :usd_difference)}

    # check the inputs: every filled order needs a fill price and an engine price -
    needed_columns = ["ticker", "side", "qty", "filled_qty", "filled_avg_price"];
    for k ∈ 1:length(needed_columns)
        if (needed_columns[k] ∈ names(fills)) == false
            throw(ArgumentError("The fills table needs a column named $(needed_columns[k])."));
        end
    end
    for k ∈ 1:nrow(fills)
        if fills.filled_qty[k] > 0.0
            ticker = String(fills.ticker[k]);
            if isfinite(fills.filled_avg_price[k]) == false
                throw(ArgumentError("The filled order of $(ticker) has no fill price."));
            end
            if haskey(engine_open, ticker) == false || isfinite(engine_open[ticker]) == false
                throw(ArgumentError("The engine has no next-open price for $(ticker)."));
            end
        end
    end

    # initialize: the columns of the comparison -
    number_of_orders = nrow(fills);
    fill_share = zeros(number_of_orders); # dimensionless
    paper_price = fill(NaN, number_of_orders); # USD/share
    engine_price = fill(NaN, number_of_orders); # USD/share
    usd_per_share = fill(NaN, number_of_orders); # USD/share
    usd_difference = zeros(number_of_orders); # USD

    for k ∈ 1:number_of_orders
        ticker = String(fills.ticker[k]);
        ordered = Float64(fills.qty[k]); # shares
        filled = Float64(fills.filled_qty[k]); # shares
        engine_price[k] = get(engine_open, ticker, NaN);
        if ordered > 0.0
            fill_share[k] = filled / ordered;
        end

        # a filled order: the price gap, and the wealth that the gap costs -
        if filled > 0.0
            paper_price[k] = fills.filled_avg_price[k];
            usd_per_share[k] = paper_price[k] - engine_price[k];
            if fills.side[k] == "buy"
                usd_difference[k] = filled * (paper_price[k] - engine_price[k]); # the paper fill paid more
            else
                usd_difference[k] = filled * (engine_price[k] - paper_price[k]); # the paper fill received less
            end
        end
    end
    table = DataFrame(ticker = String.(fills.ticker), side = String.(fills.side), qty = Float64.(fills.qty),
        filled_qty = Float64.(fills.filled_qty), fill_share = fill_share, paper_price = paper_price,
        engine_price = engine_price, usd_per_share = usd_per_share, usd_difference = usd_difference);

    # the totals: the share of all ordered shares that filled, and the wealth difference of all orders -
    total_ordered = 0.0; # shares
    total_filled = 0.0; # shares
    total_difference = 0.0; # USD
    for k ∈ 1:number_of_orders
        total_ordered = total_ordered + table.qty[k];
        total_filled = total_filled + table.filled_qty[k];
        total_difference = total_difference + table.usd_difference[k];
    end
    total_fill_share = NaN;
    if total_ordered > 0.0
        total_fill_share = total_filled / total_ordered;
    end

    # checks -
    @assert all(isfinite, table.usd_difference) "the wealth difference of each order must be a number"
    @assert isnan(total_fill_share) || (0.0 <= total_fill_share <= 1.0 + 1e-9) "the fill share must be between 0 and 1"

    # return -
    return (table = table, fill_share = total_fill_share, usd_difference = total_difference);
end

"""
    read_settings(path::String)::NamedTuple

Read the settings of the paper test from `settings.toml`: the strategy, and the fraction of the account's equity that
the paper test invests.

### Arguments
- `path::String`: the path of `settings.toml`.

### Returns
- `NamedTuple` with the fields `picking::String` (a name on the picking menu), `weighting::String` (a name on the
  weighting menu), `estimates::String` (`"fixed"` or `"updated"`), `seed::Int`, `equity_fraction::Float64` (above 0
  and at most 1), and `practicum_check::Bool`.

### Errors
- `ArgumentError` when the file does not exist, when a table or a value is missing, or when a value is out of range.

### Example
```julia
settings = read_settings(joinpath(_ROOT, "settings.toml"));
settings.picking # for example "gamma by sector"
```
"""
function read_settings(path::String)::NamedTuple

    # read the file -
    if isfile(path) == false
        throw(ArgumentError("There is no settings file at $(path)."));
    end
    data = TOML.parsefile(path);

    # every value must be in its table -
    needed = [("strategy", "picking"), ("strategy", "weighting"), ("strategy", "estimates"), ("strategy", "seed"),
        ("paper_test", "equity_fraction"), ("paper_test", "practicum_check")];
    for k ∈ 1:length(needed)
        table = needed[k][1];
        name = needed[k][2];
        if haskey(data, table) == false || haskey(data[table], name) == false
            throw(ArgumentError("The settings file needs the value $(name) in its [$(table)] table."));
        end
    end

    # read the values, and check their ranges -
    picking = String(data["strategy"]["picking"]);
    weighting = String(data["strategy"]["weighting"]);
    estimates = String(data["strategy"]["estimates"]);
    seed = Int(data["strategy"]["seed"]);
    equity_fraction = Float64(data["paper_test"]["equity_fraction"]); # dimensionless
    practicum_check = data["paper_test"]["practicum_check"];
    if estimates != "fixed" && estimates != "updated"
        throw(ArgumentError("The estimates setting must be \"fixed\" or \"updated\"."));
    end
    if isfinite(equity_fraction) == false || equity_fraction <= 0.0 || equity_fraction > 1.0
        throw(ArgumentError("The equity fraction must be above 0 and at most 1, for example 0.10."));
    end
    if (practicum_check isa Bool) == false
        throw(ArgumentError("The practicum_check setting must be true or false."));
    end

    # checks -
    @assert 0.0 < equity_fraction <= 1.0 "the paper test invests a fraction of the account's equity"

    # return -
    return (picking = picking, weighting = weighting, estimates = estimates, seed = seed,
        equity_fraction = equity_fraction, practicum_check = practicum_check);
end

"""
    one_day_targets(client::Alpaca.AlpacaClient, settings::NamedTuple, data_dir::String; day::Date,
        train_start::Date, train_stop::Date, batch_size::Int, page_limit::Int)::NamedTuple

Run the trading engine for one day and return the target book of its first decision. The stored prices end on a past
trading day, so the function first reads the daily bars after that day, through the day before `day`, from the SIP
feed, the trades of all US exchanges. It adds the new days to the stored prices, and runs our strategy for one day,
the last trading day before `day`, with the market hedge off. The decision uses that day's close.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `settings::NamedTuple`: the settings of the paper test, from `read_settings`.
- `data_dir::String`: the folder of the stored prices and the saved forecast models, `_PATH_TO_L15A_DATA`.
- `day::Date`: the trading day of the orders, today.
- `train_start::Date`: the first trading day of the training period.
- `train_stop::Date`: the last trading day of the training period.
- `batch_size::Int`: the tickers per request of daily bars.
- `page_limit::Int`: the bars per page of a request, at most 10000.

### Returns
- `NamedTuple` with four fields:
  - `targets::Dict{String,Float64}`: the target weight of each ticker (dimensionless).
  - `decision_day::Date`: the trading day whose close the decision uses.
  - `new_days::Int`: the trading days added to the stored prices.
  - `missing_tickers::Int`: the tickers with no close on a new day.

### Errors
- `ArgumentError` when the picking or the weighting rule is not on the menu. The message lists the names.
- `ErrorException` with a plain message when a request fails.

### Example
```julia
engine = one_day_targets(client, settings, _PATH_TO_L15A_DATA; day = today(), train_start = Date(2016, 1, 4),
    train_stop = Date(2024, 12, 31), batch_size = 50, page_limit = 10000);
engine.targets # the target weight of each ticker
```
"""
function one_day_targets(client::Alpaca.AlpacaClient, settings::NamedTuple, data_dir::String; day::Date,
    train_start::Date, train_stop::Date, batch_size::Int, page_limit::Int)::NamedTuple

    # the stored market data, from the first training day to the last stored day -
    last_stored_day = JLD2.load(joinpath(data_dir, "prices.jld2"), "dates")[end];
    md = MPC.load_l15a_market(data_dir; start = train_start, stop = last_stored_day);

    # read the daily bars after the last stored day, through the day before day. The bars of day are not complete, so
    # they are left out. SPY is the market, and it has its own rows -
    last_day = day - Day(1);
    symbols = vcat(md.tickers, ["SPY"]);
    bars = DataFrame(date = Date[], ticker = String[], open = Float64[], close = Float64[], volume = Float64[]);
    if last_stored_day < last_day
        bars = read_daily_bars(client, symbols; start = last_stored_day + Day(1), finish = last_day,
            adjustment = "all", feed = "sip", batch_size = batch_size, page_limit = page_limit); # as the stored prices
    end
    md_live = append_bars(md, bars; last_day = last_day);

    # count the tickers with no close on a new day -
    missing_tickers = 0;
    for j ∈ 1:length(md_live.tickers)
        has_close = true;
        for t ∈ (length(md.dates) + 1):length(md_live.dates)
            if isfinite(md_live.close[t, j]) == false
                has_close = false;
            end
        end
        if has_close == false
            missing_tickers = missing_tickers + 1;
        end
    end

    # the engine settings of a run of one day, the last stored day, with the hedge off and our estimates -
    decision_day = md_live.dates[end];
    base = MPC.load_study(MPC.default_study_path()).settings;
    engine_settings = MPC.with_settings(base; start = decision_day, stop = decision_day, train_start = train_start,
        train_stop = train_stop, hedge = false, estimates = settings.estimates);

    # fit the single index model of every stock, load the forecast models, and build the shared inputs -
    calib = MPC.calibrate(md_live; train_start = train_start, train_stop = train_stop);
    fm = JLD2.load(joinpath(data_dir, "L15a-Forecast-Models.jld2"), "fm");
    ctx = MPC.build_context(md_live, calib, engine_settings; fm = fm);

    # run our strategy for one day. score_study needs at least four days to score a run, so we use run_study -
    picking = find_rule(picking_menu(engine_settings), settings.picking);
    weighting = find_rule(weighting_menu(engine_settings), settings.weighting);
    run = MPC.build(MPC.MyStudyRun, (settings = engine_settings, allocator = weighting.rule, screen = picking.screen,
        seed = settings.seed, label = settings.picking * " | " * settings.weighting));
    result = MPC.run_study(ctx, run);
    targets = get(result.targets, decision_day, Dict{String,Float64}()); # the target book of the first decision

    # checks: the decision uses a past close, and the target weights are numbers that add up to at most 1 -
    invested = 0.0; # dimensionless
    for ticker ∈ keys(targets)
        @assert isfinite(targets[ticker]) "the target weight of $(ticker) must be a number"
        invested = invested + targets[ticker];
    end
    @assert decision_day < day "the decision uses the close of a trading day before the order day"
    @assert length(targets) > 0 "the engine's first decision must give a target book"
    @assert invested <= 1.0 + 1e-9 "the target weights add up to at most 1"

    # return -
    return (targets = targets, decision_day = decision_day, new_days = length(md_live.dates) - length(md.dates),
        missing_tickers = missing_tickers);
end

"""
    order_summary(side::String, qty::Float64, ticker::String, type::String, limit_price::Float64)::String

One line that says what an order trades, for example `"buy 1.234567 shares of AAA at a limit of 100.00"` or
`"sell 1.234567 shares of AAA at market"`.

### Arguments
- `side::String`: `"buy"` or `"sell"`.
- `qty::Float64`: the shares, which can be a fraction of a share.
- `ticker::String`: the ticker.
- `type::String`: `"limit"` or `"market"`.
- `limit_price::Float64`: the limit price (USD/share), `NaN` for a market order.

### Returns
- `String`: the line, with the shares to a millionth of a share and the limit price to USD 0.01.

### Example
```julia
order_summary("buy", 1.5, "AAA", "limit", 100.0) # "buy 1.500000 shares of AAA at a limit of 100.00"
```
"""
function order_summary(side::String, qty::Float64, ticker::String, type::String, limit_price::Float64)::String

    # the shares, to a millionth of a share -
    unit = "shares";
    if qty == 1.0
        unit = "share";
    end
    text = side * " " * @sprintf("%.6f", qty) * " " * unit * " of " * ticker;

    # the price: a limit price, or the market -
    if type == "limit"
        text = text * " at a limit of " * @sprintf("%.2f", limit_price);
    else
        text = text * " at market";
    end

    # return -
    return text;
end

"""
    ticket_table(orders::DataFrame; targets::Dict{String,Float64}, held::Dict{String,Float64})::DataFrame

The orders of a ticket in the layout of the ticket files. The day's ticket, from `make_ticket`, holds limit orders.
The close-out, from `closeout_orders`, holds market orders that sell the paper-test shares. Each order gets a reason,
one clause that says why the ticket holds it.

### Arguments
- `orders::DataFrame`: the orders, from `make_ticket` (with a `limit_price` column) or from `closeout_orders` (with a
  `type` column).
- `targets::Dict{String,Float64}`: the target weight of each ticker (dimensionless), from `one_day_targets`. A
  close-out has an empty `Dict`.
- `held::Dict{String,Float64}`: the paper-test shares of each ticker (shares), from `paper_test_shares`.

### Returns
- `DataFrame`: one row per order, with the columns `tag`, `ticker`, `side`, `qty` (shares), `type` (`"limit"` or
  `"market"`), `limit_price` (USD/share, `NaN` for a market order), and `reason`.

### Example
```julia
built = make_ticket(engine.targets, held, quotes, budget, today(); first_number = first_number, prefix = TAG_PREFIX);
table = ticket_table(built.orders; targets = engine.targets, held = held);
```
"""
function ticket_table(orders::DataFrame; targets::Dict{String,Float64}, held::Dict{String,Float64})::DataFrame

    # initialize -
    table = DataFrame(tag = String[], ticker = String[], side = String[], qty = Float64[], type = String[],
        limit_price = Float64[], reason = String[]);
    is_market = ("type" ∈ names(orders));

    # one row per order, with its type, its limit price, and its reason -
    for k ∈ 1:nrow(orders)
        ticker = String(orders.ticker[k]);
        type = "limit";
        limit_price = NaN; # USD/share
        if is_market == true
            type = String(orders.type[k]);
        else
            limit_price = Float64(orders.limit_price[k]);
        end

        # the reason: the target weight and the shares held, or the close-out -
        reason = "the close-out sells the paper-test shares of " * ticker;
        if type == "limit"
            weight = get(targets, ticker, 0.0); # dimensionless
            shares = get(held, ticker, 0.0); # shares
            reason = "the target weight of " * ticker * " is " * @sprintf("%.2f", 100 * weight) *
                "% of the budget, and the paper test holds " * @sprintf("%.6f", shares) * " shares of " * ticker;
        end
        push!(table, (String(orders.tag[k]), ticker, String(orders.side[k]), Float64(orders.qty[k]), type,
            limit_price, reason));
    end

    # checks -
    @assert nrow(table) == nrow(orders) "one row per order"

    # return -
    return table;
end

"""
    order_arguments(order::DataFrameRow; time_in_force::String)::String

The arguments of one order for the `submit_order` tool of the Alpaca server, as JSON text, one argument per line:
`symbol`, `side`, `qty`, `type`, `limit_price` (for a limit order), `time_in_force`, and `client_order_id`, which is
the tag of the order.

### Arguments
- `order::DataFrameRow`: one row of a ticket table, from `ticket_table`.
- `time_in_force::String`: how long the order stays open, for example `"day"`.

### Returns
- `String`: the JSON object of the tool's arguments.

### Example
```julia
println(order_arguments(table[1, :]; time_in_force = "day"));
```
"""
function order_arguments(order::DataFrameRow; time_in_force::String)::String

    # the lines of the JSON object -
    lines = String[];
    push!(lines, "  \"symbol\": \"" * String(order.ticker) * "\"");
    push!(lines, "  \"side\": \"" * String(order.side) * "\"");
    push!(lines, "  \"qty\": " * @sprintf("%.6f", order.qty));
    push!(lines, "  \"type\": \"" * String(order.type) * "\"");
    if order.type == "limit"
        push!(lines, "  \"limit_price\": " * @sprintf("%.2f", order.limit_price));
    end
    push!(lines, "  \"time_in_force\": \"" * time_in_force * "\"");
    push!(lines, "  \"client_order_id\": \"" * String(order.tag) * "\"");

    # return -
    return "{\n" * join(lines, ",\n") * "\n}";
end

"""
    ticket_markdown(table::DataFrame, day::Date, number::Int; kind::String, time_in_force::String,
        notes::Vector{String})::String

The text of the Markdown file of a ticket, for an AI assistant that places the orders through the Alpaca server in
`alpaca-mcp/`. The text says what to do, and then gives one section per order, with its tag, its reason, its MCP
tool, and its arguments as JSON. The notes come last.

### Arguments
- `table::DataFrame`: the orders, from `ticket_table`.
- `day::Date`: the trading day of the orders.
- `number::Int`: the number of the ticket on that day, from `write_ticket_files`.
- `kind::String`: `"ticket"` for the day's ticket, or `"closeout"` for the close-out.
- `time_in_force::String`: how long each order stays open, for example `"day"`.
- `notes::Vector{String}`: the notes of the ticket, for example the tickers left out.

### Returns
- `String`: the Markdown text.
"""
function ticket_markdown(table::DataFrame, day::Date, number::Int; kind::String, time_in_force::String,
    notes::Vector{String})::String

    # the title, and what to do -
    io = IOBuffer();
    title = "Ticket";
    if kind == "closeout"
        title = "Close-out";
    end
    println(io, "# $(title) of $(day)");
    println(io);
    if number > 1
        println(io, "This is $(lowercase(title)) $(number) of $(day). Its tags continue the order numbers of the day's " *
            "earlier orders.");
        println(io);
    end
    println(io, "This file holds the paper test's orders for $(day). Place each order with the MCP tool named in its " *
        "section, and pass the arguments exactly as they are written. Do not change a quantity or a price, and do not " *
        "place any other order. Each `client_order_id` is the tag of its order: the next run of `run.jl` reads the " *
        "tags to match each fill to this file.");
    println(io);

    # how to read the quantities and the prices -
    if kind == "closeout"
        println(io, "Each order is a market order that sells shares the paper test bought. Each `qty` is a number of " *
            "shares, which can be a fraction of a share.");
    else
        println(io, "Each `qty` is a number of shares, which can be a fraction of a share. Each `limit_price` is in USD " *
            "per share: the mid of the latest quote, rounded to USD 0.01.");
    end
    println(io);
    if nrow(table) == 0
        println(io, "The paper test has no orders in this file.");
        println(io);
    end

    # one section per order -
    for k ∈ 1:nrow(table)
        summary = order_summary(table.side[k], table.qty[k], table.ticker[k], table.type[k], table.limit_price[k]);
        println(io, "## Order $(k): $(summary)");
        println(io);
        println(io, "Tag `$(table.tag[k])`. Reason: $(table.reason[k]).");
        println(io);
        println(io, "Tool: `submit_order`");
        println(io);
        println(io, "```json");
        println(io, order_arguments(table[k, :]; time_in_force = time_in_force));
        println(io, "```");
        println(io);
    end

    # the notes -
    if length(notes) > 0
        println(io, "## Notes");
        println(io);
        for k ∈ 1:length(notes)
            println(io, "- " * notes[k]);
        end
        println(io);
    end

    # return -
    return String(take!(io));
end

"""
    write_ticket_files(table::DataFrame, day::Date, logs_dir::String; kind::String, time_in_force::String,
        notes::Vector{String}, header::Dict{String,Any})::NamedTuple

Write a ticket as two files in `logs_dir`: a TOML file that `run.jl` reads, and a Markdown file for an AI assistant.
The first ticket of a day is `ticket-YYYY-MM-DD`, and a later ticket of the same day adds `-2`, `-3`, and so on. A
close-out starts with `closeout-` in place of `ticket-`.

### Arguments
- `table::DataFrame`: the orders, from `ticket_table`.
- `day::Date`: the trading day of the orders.
- `logs_dir::String`: the folder of the ticket files, `_PATH_TO_LOGS`. The function makes it when it does not exist.
- `kind::String`: `"ticket"` for the day's ticket, or `"closeout"` for the close-out.
- `time_in_force::String`: how long each order stays open, for example `"day"`.
- `notes::Vector{String}`: the notes of the ticket, for example the tickers left out.
- `header::Dict{String,Any}`: more values to save at the top of the TOML file, for example the strategy and the
  budget.

### Returns
- `NamedTuple` with the fields `toml::String` and `md::String` (the paths of the two files), and `number::Int` (the
  number of the ticket on that day).

### Errors
- `ArgumentError` when `kind` is not `"ticket"` or `"closeout"`.
"""
function write_ticket_files(table::DataFrame, day::Date, logs_dir::String; kind::String, time_in_force::String,
    notes::Vector{String}, header::Dict{String,Any})::NamedTuple

    # check the inputs -
    if kind != "ticket" && kind != "closeout"
        throw(ArgumentError("The kind of a ticket must be \"ticket\" or \"closeout\"."));
    end

    # the first free name of the day: kind-YYYY-MM-DD, then kind-YYYY-MM-DD-2, and so on -
    mkpath(logs_dir);
    base = kind * "-" * Dates.format(day, "yyyy-mm-dd");
    number = 1;
    stem = joinpath(logs_dir, base);
    while isfile(stem * ".toml") == true || isfile(stem * ".md") == true
        number = number + 1;
        stem = joinpath(logs_dir, base * "-" * string(number));
    end

    # the TOML file: the header values, and one table per order -
    record = Dict{String,Any}();
    for key ∈ keys(header)
        record[key] = header[key];
    end
    record["kind"] = kind;
    record["date"] = day;
    record["number"] = number;
    record["time_in_force"] = time_in_force;
    record["notes"] = notes;
    entries = Dict{String,Any}[];
    for k ∈ 1:nrow(table)
        entry = Dict{String,Any}("tag" => table.tag[k], "ticker" => table.ticker[k], "side" => table.side[k],
            "qty" => table.qty[k], "type" => table.type[k], "reason" => table.reason[k]);
        if table.type[k] == "limit"
            entry["limit_price"] = table.limit_price[k]; # a market order has no limit price
        end
        push!(entries, entry);
    end
    record["orders"] = entries;
    io = open(stem * ".toml", "w");
    TOML.print(io, record; sorted = true);
    close(io);

    # the Markdown file, for an AI assistant -
    write(stem * ".md", ticket_markdown(table, day, number; kind = kind, time_in_force = time_in_force,
        notes = notes));

    # checks -
    @assert isfile(stem * ".toml") && isfile(stem * ".md") "both ticket files exist"

    # return -
    return (toml = stem * ".toml", md = stem * ".md", number = number);
end

"""
    read_ticket(path::String)::NamedTuple

Read a TOML ticket that `write_ticket_files` wrote.

### Arguments
- `path::String`: the path of the TOML file.

### Returns
- `NamedTuple` with the fields `kind::String`, `date::Date`, `number::Int`, `time_in_force::String`, and `orders`, a
  `DataFrame` in the layout of `ticket_table`.

### Errors
- `ArgumentError` when the file does not exist.
"""
function read_ticket(path::String)::NamedTuple

    # read the file -
    if isfile(path) == false
        throw(ArgumentError("There is no ticket at $(path)."));
    end
    record = TOML.parsefile(path);

    # one row per order. A market order has no limit price -
    orders = DataFrame(tag = String[], ticker = String[], side = String[], qty = Float64[], type = String[],
        limit_price = Float64[], reason = String[]);
    entries = get(record, "orders", Any[]);
    for k ∈ 1:length(entries)
        entry = entries[k];
        push!(orders, (String(entry["tag"]), String(entry["ticker"]), String(entry["side"]), Float64(entry["qty"]),
            String(entry["type"]), Float64(get(entry, "limit_price", NaN)), String(entry["reason"])));
    end

    # checks -
    @assert nrow(orders) == length(entries) "one row per order of the ticket"

    # return -
    return (kind = String(record["kind"]), date = record["date"], number = Int(record["number"]),
        time_in_force = String(record["time_in_force"]), orders = orders);
end

"""
    latest_ticket(logs_dir::String)::String

The path of the latest day's ticket in `logs_dir`: the TOML file whose name starts with `ticket-`, with the latest date
and, on that date, the largest number. Close-outs are left out.

### Arguments
- `logs_dir::String`: the folder of the ticket files, `_PATH_TO_LOGS`.

### Returns
- `String`: the path of the TOML file, or `""` when the folder holds no ticket.
"""
function latest_ticket(logs_dir::String)::String

    # initialize -
    path = "";
    if isdir(logs_dir) == false
        return path;
    end

    # keep the ticket with the latest date and, on that date, the largest number -
    best_date = Date(1900, 1, 1);
    best_number = 0;
    files = sort(readdir(logs_dir));
    for k ∈ 1:length(files)
        if startswith(files[k], "ticket-") == true && endswith(files[k], ".toml") == true
            ticket = read_ticket(joinpath(logs_dir, files[k]));
            is_later = false;
            if ticket.date > best_date
                is_later = true;
            elseif ticket.date == best_date && ticket.number > best_number
                is_later = true;
            end
            if is_later == true
                best_date = ticket.date;
                best_number = ticket.number;
                path = joinpath(logs_dir, files[k]);
            end
        end
    end

    # return -
    return path;
end

"""
    fills_report(client::Alpaca.AlpacaClient, ticket::NamedTuple, history::DataFrame; batch_size::Int,
        page_limit::Int)::NamedTuple

The fills of a ticket's orders, compared with the engine's fills. Each order of the ticket is matched, by its tag, to
the account's order with the same `client_order_id`. The engine fills every order in full at the open of the order
day, so the function reads that open from the SIP feed and compares the two sets of fills with `compare_fills`.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `ticket::NamedTuple`: the ticket, from `read_ticket`.
- `history::DataFrame`: the order history, from `all_orders`, read after the cancels.
- `batch_size::Int`: the tickers per request of daily bars.
- `page_limit::Int`: the bars per page of a request, at most 10000.

### Returns
- `NamedTuple` with three fields:
  - `table::DataFrame`: one row per order, with the columns `tag`, `ticker`, `side`, `qty` (shares), `filled_qty`
    (shares), `paper_price` (USD/share), `engine_price` (USD/share), `usd_difference` (USD), and `status`.
  - `fill_share::Float64`: the share of all ordered shares that filled (dimensionless).
  - `usd_difference::Float64`: the wealth the paper fills cost, compared with the engine's fills (USD).
"""
function fills_report(client::Alpaca.AlpacaClient, ticket::NamedTuple, history::DataFrame; batch_size::Int,
    page_limit::Int)::NamedTuple

    # match each order of the ticket to the account's order with the same tag -
    fills = fills_table(ticket.orders, history);

    # the open of each filled ticker on the order day, the engine's fill price (USD/share) -
    tickers = String[];
    for k ∈ 1:nrow(fills)
        if fills.filled_qty[k] > 0.0 && (fills.ticker[k] ∈ tickers) == false
            push!(tickers, fills.ticker[k]);
        end
    end
    engine_open = Dict{String,Float64}();
    if length(tickers) > 0
        bars = read_daily_bars(client, tickers; start = ticket.date, finish = nothing, adjustment = "raw",
            feed = "sip", batch_size = batch_size, page_limit = page_limit); # no end day: the latest bars we can read
        for r ∈ 1:nrow(bars)
            if bars.date[r] == ticket.date
                engine_open[bars.ticker[r]] = bars.open[r];
            end
        end
    end

    # compare the fills, and add the tag and the status of each order -
    comparison = compare_fills(fills, engine_open);
    table = DataFrame(tag = fills.tag, ticker = fills.ticker, side = fills.side, qty = fills.qty,
        filled_qty = fills.filled_qty, paper_price = comparison.table.paper_price,
        engine_price = comparison.table.engine_price, usd_difference = comparison.table.usd_difference,
        status = fills.status);

    # checks -
    @assert nrow(table) == nrow(ticket.orders) "one row per order of the ticket"

    # return -
    return (table = table, fill_share = comparison.fill_share, usd_difference = comparison.usd_difference);
end

"""
    print_orders(table::DataFrame; title::String)::Nothing

Print the orders of a ticket as a table: the tag, the ticker, the side, the shares, the type, the limit price, and
the value of each limit order, its shares times its limit price (USD).

### Arguments
- `table::DataFrame`: the orders, from `ticket_table`.
- `title::String`: the title of the table.
"""
function print_orders(table::DataFrame; title::String)::Nothing

    # the value of each limit order (USD). A market order has no limit price, so its value shows as NaN -
    value = Float64[];
    for k ∈ 1:nrow(table)
        push!(value, table.qty[k] * table.limit_price[k]);
    end
    df = DataFrame(tag = table.tag, ticker = table.ticker, side = table.side, qty = table.qty, type = table.type,
        limit_price = table.limit_price, value = value);

    # print the table -
    pretty_table(df;
        title = title, # names the ticket
        column_labels = ["tag", "ticker", "side", "shares", "type", "limit price (USD)", "value (USD)"], # headings
        alignment = [:l, :l, :l, :r, :l, :r, :r], # :l aligns a column left, and :r aligns it right
        formatters = [fmt__printf("%.6f", [4]), fmt__printf("%.2f", [6, 7])], # shares to a millionth of a share
        table_format = TextTableFormat(borders = text_table_borders__compact), # compact separator characters
        fit_table_in_display_horizontally = false, # keep all columns
        fit_table_in_display_vertically = false # keep all rows
    );

    # return -
    return nothing;
end

"""
    print_fills(report::NamedTuple; title::String)::Nothing

Print the fills of a ticket as a table, and then three totals: the orders that filled, the share of the ordered
shares that filled, and the wealth difference with the engine's fills.

### Arguments
- `report::NamedTuple`: the fills, from `fills_report`.
- `title::String`: the title of the table.
"""
function print_fills(report::NamedTuple; title::String)::Nothing

    # print the table -
    table = report.table;
    pretty_table(table;
        title = title, # names the ticket
        column_labels = ["tag", "ticker", "side", "shares ordered", "shares filled", "fill price (USD)",
            "open (USD)", "difference (USD)", "status"], # headings
        alignment = [:l, :l, :l, :r, :r, :r, :r, :r, :l], # :l aligns a column left, and :r aligns it right
        formatters = [fmt__printf("%.6f", [4, 5]), fmt__printf("%.2f", [6, 7, 8])], # shares to a millionth of a share
        table_format = TextTableFormat(borders = text_table_borders__compact), # compact separator characters
        fit_table_in_display_horizontally = false, # keep all columns
        fit_table_in_display_vertically = false # keep all rows
    );

    # the totals: the orders that filled, the share of the ordered shares that filled, and the wealth difference -
    number_filled = 0;
    for k ∈ 1:nrow(table)
        if table.filled_qty[k] > 0.0
            number_filled = number_filled + 1;
        end
    end
    println("Orders that filled, in part or in full: $(number_filled) of $(nrow(table))");
    println("Share of the ordered shares that filled: " * @sprintf("%.1f", 100 * report.fill_share) * "%");
    println("Wealth difference with the engine's fills at the open, positive when the paper fills leave less " *
        "wealth: USD " * @sprintf("%.2f", report.usd_difference));

    # return -
    return nothing;
end

"""
    paper_test_run(client::Alpaca.AlpacaClient, command::String, send::Bool, settings::NamedTuple; day::Date,
        fixed::NamedTuple, logs_dir::String, data_dir::String)::String

Run one command of the paper test, `"paper"` or `"closeout"`, in these steps:

1. __Check:__ Stop unless the market is open, and, with `settings.practicum_check = true`, stop if any order in the
   account's history has a practicum tag.
2. __Read the fills:__ Cancel the open paper-test orders, and read the order history until no paper-test order is
   open. Print the fills of the latest ticket in `logs_dir`, compared with the engine's fills at the open, and save
   them next to the ticket as `fills-YYYY-MM-DD.csv`.
3. __Decide:__ For `"paper"`, run the engine for one day, and turn its target book into limit orders, priced at the
   mid of the latest quotes. For `"closeout"`, write market orders that sell the paper-test shares.
4. __Write the ticket:__ Write the TOML file and the Markdown file of the orders in `logs_dir`.
5. __Send:__ With `send = true`, send each order after you type `y`. Otherwise, print how to place the orders with
   an AI assistant.

### Arguments
- `client::Alpaca.AlpacaClient`: the client, checked with `check_paper_client`.
- `command::String`: `"paper"` for the day's ticket, or `"closeout"` for the close-out.
- `send::Bool`: `true` sends each order from the terminal after you type `y`.
- `settings::NamedTuple`: the settings of the paper test, from `read_settings`.
- `day::Date`: the trading day of the orders, today.
- `fixed::NamedTuple`: the fixed settings of the paper test, `FIXED` in `run.jl`.
- `logs_dir::String`: the folder of the ticket files, `_PATH_TO_LOGS`.
- `data_dir::String`: the folder of the stored prices and the saved forecast models, `_PATH_TO_L15A_DATA`.

### Returns
- `String`: the path of the Markdown file of the orders.

### Errors
- `ArgumentError` when a check fails, or when paper-test orders are still open after the cancels.
"""
function paper_test_run(client::Alpaca.AlpacaClient, command::String, send::Bool, settings::NamedTuple; day::Date,
    fixed::NamedTuple, logs_dir::String, data_dir::String)::String

    # check the inputs -
    if command != "paper" && command != "closeout"
        throw(ArgumentError("The command must be paper or closeout."));
    end

    # 1. the checks before any request that changes the account: the market is open, and the account has no
    # practicum order -
    check_market_open(read_clock(client));
    history = all_orders(client; page_size = fixed.page_size);
    if settings.practicum_check == true
        check_no_practicum_orders(history_tags(history); practicum_prefix = fixed.practicum_prefix);
    end

    # 2. cancel the open paper-test orders, read the order history until no paper-test order is open, and read the
    # fills of the latest ticket -
    number_canceled = cancel_open_orders(client, history; prefix = fixed.tag_prefix);
    after = read_after_cancels(client; prefix = fixed.tag_prefix, page_size = fixed.page_size,
        checks = fixed.cancel_checks, wait = fixed.cancel_wait);
    history = after.history;
    if after.number_open > 0
        throw(ArgumentError("The account still has $(after.number_open) open paper-test order(s) after the " *
            "cancels. Wait a minute, and run the command again."));
    end
    println("Canceled $(number_canceled) open paper-test order(s).");
    ticket_path = latest_ticket(logs_dir);
    if ticket_path == ""
        println("There is no earlier ticket in logs/, so there are no fills to read.");
    else
        ticket = read_ticket(ticket_path);
        report = fills_report(client, ticket, history; batch_size = fixed.batch_size,
            page_limit = fixed.bars_page_limit);
        ticket_name = replace(basename(ticket_path), ".toml" => "");

        # a ticket whose orders were never placed has no fills to print -
        number_found = 0;
        for k ∈ 1:nrow(report.table)
            if report.table.status[k] != "not found"
                number_found = number_found + 1;
            end
        end
        if number_found == 0
            println("None of the orders of " * ticket_name * " reached the account, so there are no fills to read.");
        else
            print_fills(report; title = "the fills of " * ticket_name);
            fills_name = replace(basename(ticket_path), "ticket-" => "fills-", ".toml" => ".csv");
            CSV.write(joinpath(logs_dir, fills_name), report.table);
        end
    end

    # 3. the orders: the day's ticket from the engine's first decision, or the close-out -
    held = paper_test_shares(paper_test_fills(history; prefix = fixed.tag_prefix); prefix = fixed.tag_prefix); # shares
    first_number = next_order_number(history_tags(history), day, fixed.tag_prefix);
    table = DataFrame();
    notes = String[];
    header = Dict{String,Any}("strategy" => settings.picking * " | " * settings.weighting);
    kind = "ticket";
    if command == "paper"

        # run the engine for one day, on the close of the last trading day -
        engine = one_day_targets(client, settings, data_dir; day = day, train_start = fixed.train_start,
            train_stop = fixed.train_stop, batch_size = fixed.batch_size, page_limit = fixed.bars_page_limit);
        println("Added $(engine.new_days) trading day(s) to the stored prices. Tickers with no close on a new day: " *
            "$(engine.missing_tickers).");
        println("The engine's decision on the close of $(engine.decision_day) holds $(length(engine.targets)) tickers.");

        # the tickers of the ticket: the target book and the paper-test shares, in alphabetical order -
        symbols = String[];
        for ticker ∈ keys(engine.targets)
            push!(symbols, ticker);
        end
        for ticker ∈ keys(held)
            if (ticker ∈ symbols) == false
                push!(symbols, ticker);
            end
        end
        sort!(symbols);

        # the latest quotes (USD/share), the equity (USD), and the budget, the fraction equity_fraction of the
        # equity (USD). The orders move the paper-test shares to the target book -
        quotes = read_quotes(client, symbols; feed = fixed.quote_feed);
        equity = read_account_equity(client);
        budget = settings.equity_fraction * equity;
        built = make_ticket(engine.targets, held, quotes, budget, day; first_number = first_number,
            prefix = fixed.tag_prefix);
        table = ticket_table(built.orders; targets = engine.targets, held = held);
        notes = built.notes;
        header["decision_day"] = engine.decision_day;
        header["equity"] = equity;
        header["equity_fraction"] = settings.equity_fraction;
        header["budget"] = budget;
    else

        # sell the paper-test shares at market, never more than the account holds -
        kind = "closeout";
        positions = read_positions(client); # the shares of each ticker that the account holds
        orders = closeout_orders(paper_test_fills(history; prefix = fixed.tag_prefix), positions, day;
            first_number = first_number, prefix = fixed.tag_prefix);
        table = ticket_table(orders; targets = Dict{String,Float64}(), held = held);
    end

    # 4. write the ticket files: a TOML file that run.jl reads, and a Markdown file for an AI assistant -
    files = write_ticket_files(table, day, logs_dir; kind = kind, time_in_force = fixed.time_in_force, notes = notes,
        header = header);
    for k ∈ 1:length(notes)
        println(notes[k]);
    end
    print_orders(table; title = "the orders of " * replace(basename(files.md), ".md" => ""));
    md_name = joinpath("logs", basename(files.md)); # the path from the paper-test folder
    println("Wrote " * md_name);

    # 5. send each order after you type y, or say how to place the orders with an AI assistant -
    if nrow(table) == 0
        println("The file has no orders, so there is nothing to place.");
    elseif send == true
        send_orders(client, table; time_in_force = fixed.time_in_force, confirm = true);
    else
        println("To place the orders, start Claude Code or Codex in the paper-test folder and type: Place the orders " *
            "in " * md_name * ".");
        println("To place the orders from the terminal without an AI assistant, run julia --startup-file=no run.jl " *
            command * " --send instead, which writes a new file and asks y or n for each order.");
    end

    # checks: every order has a paper-test tag of the order day -
    day_stem = fixed.tag_prefix * Dates.format(day, "yyyymmdd") * "-";
    for k ∈ 1:nrow(table)
        @assert startswith(table.tag[k], day_stem) "every tag starts with $(day_stem)"
    end

    # return -
    return files.md;
end
