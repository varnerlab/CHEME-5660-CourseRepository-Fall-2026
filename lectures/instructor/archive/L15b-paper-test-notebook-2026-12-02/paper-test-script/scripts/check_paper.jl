# L15b: check the paper-test functions in src/Helper.jl, the commands of run.jl, and the Alpaca server's
# submit_order tool on the orders of a ticket.
#
# Run from the repository root (a few minutes, most of it the engine runs):
#
#   julia --project=. lectures/week-15/L15b/paper-test/scripts/check_paper.jl
#
# The checks use fake credentials files in temporary folders, fake tables, and a fake broker that answers in this
# process. They make no network calls, and they never open the real apidata.toml files.

include(joinpath(@__DIR__, "..", "Include.jl"));
include(joinpath(@__DIR__, "..", "run.jl")); # defines FIXED and paper_test_main, and runs nothing
include(joinpath(@__DIR__, "..", "alpaca-mcp", "src", "AlpacaMCP.jl")); # the server module, called by its full names
using Test

# the tag prefixes, as FIXED in run.jl sets them -
tag_prefix = "l15b-"; # the start of the tag of every paper-test order
practicum_prefix = "prac-"; # the start of the tag of every practicum order

"""
    write_fake_credentials(dir::String, endpoint::String)::String

Write a fake credentials file, `apidata.toml`, in the folder `dir`. The file has the `[Credentials]` table of the
template, with the endpoint `endpoint` and a fake key and secret.

### Arguments
- `dir::String`: the folder of the fake file.
- `endpoint::String`: the endpoint written in the fake file.

### Returns
- `String`: the path of the fake file.
"""
function write_fake_credentials(dir::String, endpoint::String)::String

    # the fake file, in the layout of conf/apidata-template.toml -
    path = joinpath(dir, "apidata.toml");
    text = "[Credentials]\n";
    text = text * "endpoint = \"" * endpoint * "\"\n";
    text = text * "key      = \"FAKE_KEY_ID\"\n";
    text = text * "secret   = \"FAKE_SECRET_KEY\"\n";
    write(path, text);

    # return -
    return path;
end

"""
    error_text(f::Function, args...)::String

Call `f(args...)`, and return the message of the error it throws, as Julia would print it. Returns `""` when `f`
throws no error. A second line, `"(also caused by another error)"`, is added when the error was thrown while Julia
handled another error, because Julia then prints the first error too.
"""
function error_text(f::Function, args...)::String
    text = "";
    try
        f(args...);
    catch e
        text = sprint(showerror, e);
        if length(current_exceptions()) > 1
            text = text * "\n(also caused by another error)";
        end
    end
    return text;
end

"""
    fake_market(; g_f_last::Float64)::MPC.MyMarketData

A fake market of three stocks, AAA, BBB and CCC, and SPY, on two trading days, 2026-11-23 and 2026-11-24.
"""
function fake_market(; g_f_last::Float64)::MPC.MyMarketData
    dates = [Date(2026, 11, 23), Date(2026, 11, 24)];
    tickers = ["AAA", "BBB", "CCC"];
    open = [10.0 20.0 30.0; 11.0 21.0 31.0];
    close = [10.5 20.5 30.5; 11.5 21.5 31.5];
    volume = [1000.0 2000.0 3000.0; 1100.0 2100.0 3100.0];
    data = (dates = dates, tickers = tickers, open = open, close = close, volume = volume,
        spy_open = [600.0, 601.0], spy_close = [600.5, 601.5], sector = ["Energy", "Utilities", "Financials"],
        g_f = [0.039, g_f_last]);
    return MPC.build(MPC.MyMarketData, data);
end

"""
    fake_history()::DataFrame

A fake order history in the layout of the SDK's orders table (the table that `all_orders` returns), newest first:

- a close-out sell of 50 AAA on 2026-12-02 and a buy of 50 AAA on 2026-12-01, both paper-test orders and both filled;
- a buy of 10 BBB from outside the paper test;
- a paper-test buy of 20 CCC that did not fill;
- a multi-leg practicum order, with one leg row that has no tag.
"""
function fake_history()::DataFrame
    return DataFrame(
        id = ["o5", "o4", "o3", "o2", "o1", "o1-leg"],
        parent_id = Union{Missing,String}[missing, missing, missing, missing, missing, "o1"],
        client_order_id = Union{Missing,String}["l15b-20261202-01", "l15b-20261201-02", "manual-1",
            "l15b-20261201-01", "prac-20261130-01", missing],
        symbol = Union{Missing,String}["AAA", "CCC", "BBB", "AAA", missing, "SPY261218C00600000"],
        side = Union{Missing,String}["sell", "buy", "buy", "buy", "buy", "buy"],
        qty = Union{Missing,Float64}[50.0, 20.0, 10.0, 50.0, 1.0, 1.0],
        filled_qty = Union{Missing,Float64}[50.0, 0.0, 10.0, 50.0, 0.0, missing],
        filled_avg_price = Union{Missing,Float64}[101.5, missing, 20.0, 100.0, missing, missing],
        status = ["filled", "canceled", "filled", "filled", "canceled", "canceled"],
        created_at = Union{Missing,DateTime}[DateTime(2026, 12, 2, 15, 0, 0, 500), DateTime(2026, 12, 1, 15, 0, 1),
            DateTime(2026, 11, 30, 18), DateTime(2026, 12, 1, 15, 0, 0, 250), DateTime(2026, 11, 30, 16), missing],
        submitted_at = Union{Missing,DateTime}[DateTime(2026, 12, 2, 15, 0, 0, 501), missing,
            DateTime(2026, 11, 30, 18), DateTime(2026, 12, 1, 15, 0, 0, 249), missing, missing]);
end

"""
    fake_quotes(tickers::Vector{String}, bids::Vector{Float64}, asks::Vector{Float64})::DataFrame

A fake quotes table with the columns `ticker`, `bid` and `ask`.
"""
function fake_quotes(tickers::Vector{String}, bids::Vector{Float64}, asks::Vector{Float64})::DataFrame
    return DataFrame(ticker = tickers, bid = bids, ask = asks);
end

# --- the checks -------------------------------------------------------------------------------------------------- #

function test_credentials_path_rule()

    # a fake home folder with a fake practicum file, and a fake file named by ALPACA_CREDENTIALS -
    home_dir = mktempdir();
    mkpath(joinpath(home_dir, ".alpaca"));
    home_path = write_fake_credentials(joinpath(home_dir, ".alpaca"), "https://paper-api.alpaca.markets/v2");
    other_path = write_fake_credentials(mktempdir(), "https://paper-api.alpaca.markets/v2");
    empty_home_dir = mktempdir();

    # point the home folder and the environment variable at the fake ones, and put the real ones back at the end -
    real_home = ENV["HOME"];
    real_variable = get(ENV, "ALPACA_CREDENTIALS", nothing);
    try
        ENV["HOME"] = home_dir;
        ENV["ALPACA_CREDENTIALS"] = other_path;
        @test credentials_path() == other_path # the environment variable comes first
        ENV["ALPACA_CREDENTIALS"] = "";
        @test credentials_path() == home_path # then the practicum's file

        ENV["HOME"] = empty_home_dir;
        @test_throws ArgumentError credentials_path() # no file
        @test occursin("apidata.toml", error_text(credentials_path))
    finally
        ENV["HOME"] = real_home;
        if real_variable === nothing
            delete!(ENV, "ALPACA_CREDENTIALS");
        else
            ENV["ALPACA_CREDENTIALS"] = real_variable;
        end
    end
end

function test_endpoint_refuses_live()

    # the paper endpoint passes -
    paper = write_fake_credentials(mktempdir(), "https://paper-api.alpaca.markets/v2");
    @test check_paper_endpoint(paper) === nothing

    # the live endpoint, with and without the version, is refused -
    live = write_fake_credentials(mktempdir(), "https://api.alpaca.markets");
    @test_throws ArgumentError check_paper_endpoint(live)
    live_v2 = write_fake_credentials(mktempdir(), "https://api.alpaca.markets/v2");
    @test_throws ArgumentError check_paper_endpoint(live_v2)

    # the message never shows the key or the secret, even when the secret sits on the endpoint line -
    message = error_text(check_paper_endpoint, live);
    @test occursin("paper", message)
    @test occursin("FAKE_KEY_ID", message) == false
    @test occursin("FAKE_SECRET_KEY", message) == false
    swapped = write_fake_credentials(mktempdir(), "SWAPPED_SECRET_ON_THE_ENDPOINT_LINE");
    @test occursin("SWAPPED_SECRET", error_text(check_paper_endpoint, swapped)) == false

    # a file that is missing, has no [Credentials] table, or is not TOML is refused, with a plain message -
    @test_throws ArgumentError check_paper_endpoint(joinpath(mktempdir(), "apidata.toml"))
    no_table = joinpath(mktempdir(), "apidata.toml");
    write(no_table, "[Other]\nendpoint = \"https://paper-api.alpaca.markets/v2\"\n");
    @test_throws ArgumentError check_paper_endpoint(no_table)
    broken = joinpath(mktempdir(), "apidata.toml");
    write(broken, "[Credentials]\nendpoint = \"https://paper-api.alpaca.markets/v2\"\nsecret = FAKE_SECRET_KEY\n");
    @test_throws ArgumentError check_paper_endpoint(broken)
    broken_message = error_text(check_paper_endpoint, broken);
    @test occursin("FAKE_SECRET_KEY", broken_message) == false
    @test occursin("caused by another error", broken_message) == false
end

function test_client_must_be_paper()

    # a client on the paper endpoint, with and without a slash at the end, passes. The keys are fake -
    paper = Alpaca.AlpacaClient("https://paper-api.alpaca.markets/v2", "https://data.alpaca.markets/v2", "FAKE_KEY_ID",
        "FAKE_SECRET_KEY");
    @test check_paper_client(paper) === nothing
    paper_slash = Alpaca.AlpacaClient("https://paper-api.alpaca.markets/v2/", "https://data.alpaca.markets/v2",
        "FAKE_KEY_ID", "FAKE_SECRET_KEY");
    @test check_paper_client(paper_slash) === nothing

    # a live client is refused, and the message shows no field of the client -
    live = Alpaca.AlpacaClient("https://api.alpaca.markets/v2", "https://data.alpaca.markets/v2", "FAKE_KEY_ID",
        "FAKE_SECRET_KEY");
    @test_throws ArgumentError check_paper_client(live)
    message = error_text(check_paper_client, live);
    @test occursin("FAKE_KEY_ID", message) == false && occursin("FAKE_SECRET_KEY", message) == false
    @test occursin("data.alpaca.markets", message) == false
    swapped = Alpaca.AlpacaClient("SWAPPED_SECRET_IN_THE_URL", "https://data.alpaca.markets/v2", "FAKE_KEY_ID",
        "FAKE_SECRET_KEY");
    @test occursin("SWAPPED_SECRET", error_text(check_paper_client, swapped)) == false

    # a client loaded from a fake credentials file is checked the same way, with no network call -
    paper_file = write_fake_credentials(mktempdir(), "https://paper-api.alpaca.markets/v2");
    client_from_file = Alpaca.load_client(paper_file; section = "Credentials");
    @test check_paper_client(client_from_file) === nothing
    live_file = write_fake_credentials(mktempdir(), "https://api.alpaca.markets/v2");
    client_live_file = Alpaca.load_client(live_file; section = "Credentials");
    @test_throws ArgumentError check_paper_client(client_live_file)
end

function test_history_tags_and_page_until()
    history = fake_history();

    # every tag of the history, without the leg row that has none -
    @test history_tags(history) == ["l15b-20261202-01", "l15b-20261201-02", "manual-1", "l15b-20261201-01",
        "prac-20261130-01"]
    @test history_tags(DataFrame()) == String[]

    # the next page starts at the oldest order time, the later of created_at and submitted_at, plus 1 millisecond -
    @test _page_until(history) == "2026-11-30T16:00:00.001Z"
    @test _page_until(history[1:2, :]) == "2026-12-01T15:00:01.001Z"
    @test _page_until(history[1:1, :]) == "2026-12-02T15:00:00.502Z" # submitted_at is the later time here
    @test_throws ArgumentError _page_until(history[6:6, :]) # a leg row has no order time of its own
end

function test_practicum_guard()
    @test_throws ArgumentError check_no_practicum_orders(["l15b-20261201-01", "prac-20261205-01"];
        practicum_prefix = practicum_prefix)
    @test check_no_practicum_orders(["l15b-20261201-01"]; practicum_prefix = practicum_prefix) === nothing
    @test check_no_practicum_orders(String[]; practicum_prefix = practicum_prefix) === nothing
    @test_throws ArgumentError check_no_practicum_orders(["PRAC-20261205-01"]; practicum_prefix = practicum_prefix)

    # the message names the prefix -
    message = "";
    try
        check_no_practicum_orders(["prac-20261205-01"]; practicum_prefix = practicum_prefix);
    catch e
        message = sprint(showerror, e);
    end
    @test occursin("prac-", message)

    # the prefix is a setting, not a fixed value, and an empty prefix is refused -
    @test_throws ArgumentError check_no_practicum_orders(["other-20261205-01"]; practicum_prefix = "other-")
    @test check_no_practicum_orders(["prac-20261205-01"]; practicum_prefix = "other-") === nothing
    @test_throws ArgumentError check_no_practicum_orders(["l15b-20261201-01"]; practicum_prefix = "")
end

function test_market_must_be_open()
    @test_throws ArgumentError check_market_open(false)
    @test check_market_open(true) === nothing
    @test occursin("The market is closed", error_text(check_market_open, false))
end

function test_append_bars_no_new_days()
    md = fake_market(g_f_last = 0.04);
    bars = DataFrame(date = [Date(2026, 11, 24), Date(2026, 11, 24)], ticker = ["AAA", "SPY"],
        open = [11.0, 601.0], close = [11.5, 601.5], volume = [1100.0, 50000.0]);
    md_new = append_bars(md, bars; last_day = Date(2026, 11, 25));
    @test md_new === md
    @test length(md_new.dates) == 2
    @test append_bars(md, DataFrame(); last_day = Date(2026, 11, 25)) === md # an empty table, with no columns

    # a bar after last_day is not a new day -
    bars_late = DataFrame(date = [Date(2026, 11, 25), Date(2026, 11, 25)], ticker = ["AAA", "SPY"],
        open = [12.0, 602.0], close = [12.5, 602.5], volume = [1200.0, 51000.0]);
    @test append_bars(md, bars_late; last_day = Date(2026, 11, 24)) === md
end

function test_append_bars_missing_ticker()
    md = fake_market(g_f_last = 0.04);

    # one new day, 2026-11-25, with no bar for CCC, a repeat of the last stored day, a ticker outside the market, and
    # the bars of 2026-11-26, after last_day (a day that has not closed yet) -
    bars = DataFrame(date = [Date(2026, 11, 25), Date(2026, 11, 25), Date(2026, 11, 25), Date(2026, 11, 24),
            Date(2026, 11, 25), Date(2026, 11, 26), Date(2026, 11, 26)],
        ticker = ["BBB", "SPY", "AAA", "AAA", "ZZZ", "AAA", "SPY"],
        open = [22.0, 602.0, 12.0, 11.0, 5.0, 13.0, 603.0], close = [22.5, 602.5, 12.5, 11.5, 5.5, 13.5, 603.5],
        volume = [2200.0, 51000.0, 1200.0, 1100.0, 10.0, 1300.0, 52000.0]);
    md_new = append_bars(md, bars; last_day = Date(2026, 11, 25));

    @test length(md_new.dates) == length(md.dates) + 1
    @test md_new.dates[end] == Date(2026, 11, 25)
    @test md_new.open[end, :][1:2] == [12.0, 22.0]
    @test md_new.close[end, :][1:2] == [12.5, 22.5]
    @test md_new.volume[end, :][1:2] == [1200.0, 2200.0]
    @test isnan(md_new.open[end, 3]) && isnan(md_new.close[end, 3]) && isnan(md_new.volume[end, 3])
    @test md_new.spy_open[end] == 602.0 && md_new.spy_close[end] == 602.5
    @test md_new.g_f[end] == md_new.g_f[end - 1]
    @test md_new.tickers == md.tickers && md_new.sector == md.sector
    @test md_new.close[1:2, :] == md.close # the stored days are unchanged
    @test length(md.dates) == 2 # the input market is unchanged

    # two new days, out of order in the table, are added in order -
    bars_two = DataFrame(date = [Date(2026, 11, 27), Date(2026, 11, 25), Date(2026, 11, 27), Date(2026, 11, 25)],
        ticker = ["SPY", "SPY", "AAA", "AAA"], open = [603.0, 602.0, 13.0, 12.0], close = [603.5, 602.5, 13.5, 12.5],
        volume = [52000.0, 51000.0, 1300.0, 1200.0]);
    md_two = append_bars(md, bars_two; last_day = Date(2026, 11, 27));
    @test md_two.dates[3:4] == [Date(2026, 11, 25), Date(2026, 11, 27)]
    @test md_two.close[3:4, 1] == [12.5, 13.5]
    @test md_two.spy_close[3:4] == [602.5, 603.5]
    @test md_two.g_f[3:4] == [0.04, 0.04]

    # a new day without SPY is refused, because every model of the engine uses SPY. After last_day, it is left out -
    bars_no_spy = DataFrame(date = [Date(2026, 11, 25)], ticker = ["AAA"], open = [12.0], close = [12.5],
        volume = [1200.0]);
    @test_throws ArgumentError append_bars(md, bars_no_spy; last_day = Date(2026, 11, 25))
    @test append_bars(md, bars_no_spy; last_day = Date(2026, 11, 24)) === md

    # two bars of one ticker on one day are refused -
    bars_twice = DataFrame(date = [Date(2026, 11, 25), Date(2026, 11, 25), Date(2026, 11, 25)],
        ticker = ["SPY", "AAA", "AAA"], open = [602.0, 12.0, 12.1], close = [602.5, 12.5, 12.6],
        volume = [51000.0, 1200.0, 1300.0]);
    @test_throws ArgumentError append_bars(md, bars_twice; last_day = Date(2026, 11, 25))
end

function test_ticket_nets_held_shares()
    targets = Dict("AAA" => 0.5, "BBB" => 0.5);
    held = Dict("AAA" => 20.0);
    quotes = fake_quotes(["AAA", "BBB"], [99.95, 49.97], [100.05, 50.03]); # mids of 100 and 50 (USD/share)
    ticket = make_ticket(targets, held, quotes, 10_000.0, Date(2026, 12, 1); first_number = 1, prefix = tag_prefix);
    orders = ticket.orders;

    @test nrow(orders) == 2
    @test orders.tag == ["l15b-20261201-01", "l15b-20261201-02"]
    @test orders.ticker == ["AAA", "BBB"]
    @test orders.side == ["buy", "buy"]
    @test orders.qty == [30.0, 100.0] # AAA: 50 target shares less the 20 held; BBB: 100 target shares
    @test orders.limit_price == [100.0, 50.0]
    @test length(ticket.notes) == 0

    # paper-test shares above their target, and paper-test shares outside the target book (target 0), give sells -
    held_more = Dict("AAA" => 70.0, "CCC" => 5.0);
    quotes_more = fake_quotes(["AAA", "BBB", "CCC"], [99.95, 49.97, 9.99], [100.05, 50.03, 10.01]);
    ticket_more = make_ticket(targets, held_more, quotes_more, 10_000.0, Date(2026, 12, 1); first_number = 1,
        prefix = tag_prefix);
    @test ticket_more.orders.ticker == ["AAA", "BBB", "CCC"]
    @test ticket_more.orders.side == ["sell", "buy", "sell"]
    @test ticket_more.orders.qty == [20.0, 100.0, 5.0]

    # held shares already at their target give no order -
    held_at_target = Dict("AAA" => 50.0, "BBB" => 100.0);
    @test nrow(make_ticket(targets, held_at_target, quotes, 10_000.0, Date(2026, 12, 1); first_number = 1,
        prefix = tag_prefix).orders) == 0

    # the limit price is the mid rounded to USD 0.01, with half a cent rounding up -
    quotes_half = fake_quotes(["AAA", "BBB"], [82.56, 49.97], [82.57, 50.03]); # AAA mid 82.565
    ticket_half = make_ticket(targets, Dict{String,Float64}(), quotes_half, 10_000.0, Date(2026, 12, 1);
        first_number = 1, prefix = tag_prefix);
    @test ticket_half.orders.limit_price[1] == 82.57

    # the tags start at first_number and use the prefix they are given -
    ticket_later = make_ticket(targets, held, quotes, 10_000.0, Date(2026, 12, 1); first_number = 4, prefix = "test-");
    @test ticket_later.orders.tag == ["test-20261201-04", "test-20261201-05"]

    # a budget of a tenth of the equity buys a tenth of the shares: AAA 5 target shares, BBB 10 target shares -
    ticket_tenth = make_ticket(targets, Dict{String,Float64}(), quotes, 0.10 * 10_000.0, Date(2026, 12, 1);
        first_number = 1, prefix = tag_prefix);
    @test ticket_tenth.orders.qty == [5.0, 10.0]
    @test sum(ticket_tenth.orders.qty .* ticket_tenth.orders.limit_price) <= 0.10 * 10_000.0

    # a target can be a fraction of a share, rounded down to a millionth of a share: AAA 0.5 × 1000 / 30 shares -
    quotes_third = fake_quotes(["AAA", "BBB"], [29.99, 49.97], [30.01, 50.03]); # mids of 30 and 50 (USD/share)
    ticket_third = make_ticket(targets, Dict{String,Float64}(), quotes_third, 1_000.0, Date(2026, 12, 1);
        first_number = 1, prefix = tag_prefix);
    @test ticket_third.orders.qty == [16.666666, 10.0]

    # an order worth less than USD 1 is left out, with a note: AAA 0.5 × 1.5 / 100 shares is worth USD 0.75 -
    ticket_small = make_ticket(targets, Dict{String,Float64}(), quotes, 1.5, Date(2026, 12, 1); first_number = 1,
        prefix = tag_prefix);
    @test nrow(ticket_small.orders) == 0
    @test length(ticket_small.notes) == 2
    @test occursin("less than USD 1", ticket_small.notes[1]) == true
    @test_throws ArgumentError make_ticket(targets, held, quotes, 0.0, Date(2026, 12, 1); first_number = 1,
        prefix = tag_prefix)
    @test_throws ArgumentError make_ticket(targets, held, quotes, 10_000.0, Date(2026, 12, 1); first_number = 0,
        prefix = tag_prefix)
    @test_throws ArgumentError make_ticket(targets, held, quotes, 10_000.0, Date(2026, 12, 1); first_number = 1,
        prefix = "")
end

function test_ticket_never_sells_missing_from_held()

    # the account also holds CCC and DDD, from outside the paper test. They are not in held, so they are never sold,
    # even when DDD is in the target book with a target of 0 -
    targets = Dict("AAA" => 0.5, "BBB" => 0.5, "DDD" => 0.0);
    held = Dict("AAA" => 20.0); # only the shares that the paper test's filled buy orders added
    quotes = fake_quotes(["AAA", "BBB", "CCC", "DDD"], [99.95, 49.97, 9.99, 19.99], [100.05, 50.03, 10.01, 20.01]);
    ticket = make_ticket(targets, held, quotes, 10_000.0, Date(2026, 12, 1); first_number = 1, prefix = tag_prefix);

    @test ("CCC" ∈ ticket.orders.ticker) == false
    @test ("DDD" ∈ ticket.orders.ticker) == false
    for k ∈ 1:nrow(ticket.orders)
        if ticket.orders.side[k] == "sell"
            @test haskey(held, ticket.orders.ticker[k]) # a sell only ever trades paper-test shares
        end
    end
    @test ticket.orders.side == ["buy", "buy"]

    # a short target counts as 0 shares, with a note: BBB is not sold short, and the held EEE sells only its 10 shares -
    targets_short = Dict("AAA" => 0.5, "BBB" => -0.2, "EEE" => -0.1);
    held_short = Dict("EEE" => 10.0);
    quotes_short = fake_quotes(["AAA", "BBB", "EEE"], [99.95, 49.97, 19.99], [100.05, 50.03, 20.01]);
    ticket_short = make_ticket(targets_short, held_short, quotes_short, 10_000.0, Date(2026, 12, 1); first_number = 1,
        prefix = tag_prefix);
    @test ticket_short.orders.ticker == ["AAA", "EEE"]
    @test ticket_short.orders.side == ["buy", "sell"]
    @test ticket_short.orders.qty == [50.0, 10.0]
    @test length(ticket_short.notes) == 2
    @test occursin("BBB", ticket_short.notes[1]) && occursin("EEE", ticket_short.notes[2])
end

function test_ticket_skips_missing_quote()
    targets = Dict("AAA" => 0.5, "BBB" => 0.5);
    held = Dict{String,Float64}();
    day = Date(2026, 12, 1);

    # no quote for BBB -
    ticket = make_ticket(targets, held, fake_quotes(["AAA"], [99.95], [100.05]), 10_000.0, day; first_number = 1,
        prefix = tag_prefix);
    @test nrow(ticket.orders) == 1 && ticket.orders.ticker == ["AAA"]
    @test ticket.orders.tag == ["l15b-20261201-01"]
    @test length(ticket.notes) == 1 && occursin("BBB", ticket.notes[1])

    # a bid above the ask, a bid of zero, an ask of zero, and a bid that is not a number -
    bad_quotes = [(60.0, 50.0), (0.0, 50.0), (49.0, 0.0), (NaN, 50.0)];
    for k ∈ 1:length(bad_quotes)
        quotes = fake_quotes(["AAA", "BBB"], [99.95, bad_quotes[k][1]], [100.05, bad_quotes[k][2]]);
        ticket_bad = make_ticket(targets, held, quotes, 10_000.0, day; first_number = 1, prefix = tag_prefix);
        @test nrow(ticket_bad.orders) == 1 && ticket_bad.orders.ticker == ["AAA"]
        @test length(ticket_bad.notes) == 1 && occursin("BBB", ticket_bad.notes[1])
    end
end

function test_fills_match_by_tag()
    orders = DataFrame(tag = ["l15b-20261201-01", "l15b-20261201-02", "l15b-20261201-03"],
        ticker = ["AAA", "BBB", "CCC"], side = ["buy", "buy", "sell"], qty = [30.0, 100.0, 5.0],
        limit_price = [100.0, 50.0, 10.0]);

    # the broker lists the orders in another order, has no order -03, and has an order of another run -
    broker = DataFrame(client_order_id = ["l15b-20261201-02", "l15b-20261130-01", "l15b-20261201-01"],
        filled_qty = [100.0, 7.0, 0.0], filled_avg_price = Union{Nothing,Float64}[49.98, 12.0, nothing],
        status = ["filled", "filled", "canceled"]);
    fills = fills_table(orders, broker);

    @test nrow(fills) == 3
    @test fills.tag == orders.tag && fills.ticker == orders.ticker && fills.side == orders.side
    @test fills.qty == orders.qty
    @test fills.filled_qty == [0.0, 100.0, 0.0]
    @test isnan(fills.filled_avg_price[1]) && fills.filled_avg_price[2] == 49.98 && isnan(fills.filled_avg_price[3])
    @test fills.status == ["canceled", "filled", "not found"]
    @test fills.matched == [true, true, false]

    # the broker table can be the order history of all_orders, whose leg rows have no tag -
    ticket = DataFrame(tag = ["l15b-20261201-01", "l15b-20261201-02"], ticker = ["AAA", "CCC"], side = ["buy", "buy"],
        qty = [50.0, 20.0], limit_price = [100.0, 15.0]);
    fills_history = fills_table(ticket, fake_history());
    @test fills_history.filled_qty == [50.0, 0.0]
    @test fills_history.filled_avg_price[1] == 100.0 && isnan(fills_history.filled_avg_price[2])
    @test fills_history.status == ["filled", "canceled"] && fills_history.matched == [true, true]
end

function test_paper_test_fills_and_shares()
    fills_all = paper_test_fills(fake_history(); prefix = tag_prefix);

    # the three paper-test orders, the close-out sell included, and nothing from outside the paper test -
    @test fills_all.tag == ["l15b-20261202-01", "l15b-20261201-02", "l15b-20261201-01"]
    @test fills_all.ticker == ["AAA", "CCC", "AAA"]
    @test fills_all.side == ["sell", "buy", "buy"]
    @test fills_all.filled_qty == [50.0, 0.0, 50.0]
    @test isnan(fills_all.filled_avg_price[2])

    # the buy of 50 AAA and the close-out sell of 50 AAA cancel, and the unfilled CCC buy adds nothing -
    @test paper_test_shares(fills_all; prefix = tag_prefix) == Dict{String,Float64}()
    @test_throws ArgumentError paper_test_fills(fake_history(); prefix = "")
end

function test_closeout_nets_paper_test_sells()

    # Tuesday's buy of 50 AAA fills, Wednesday's close-out sells those 50, and Thursday's buy of 40 fills. The account
    # holds 70 AAA, 30 of them bought outside the paper test. A paper-test buy and sell of 10 BBB cancel -
    fills = DataFrame(tag = ["l15b-20261201-01", "l15b-20261202-01", "l15b-20261203-01", "l15b-20261201-02",
            "l15b-20261202-02"],
        ticker = ["AAA", "AAA", "AAA", "BBB", "BBB"], side = ["buy", "sell", "buy", "buy", "sell"],
        qty = [50.0, 50.0, 40.0, 10.0, 10.0], filled_qty = [50.0, 50.0, 40.0, 10.0, 10.0],
        filled_avg_price = [100.0, 101.0, 102.0, 20.0, 21.0], status = fill("filled", 5), matched = fill(true, 5));
    positions = Dict("AAA" => 70.0, "BBB" => 25.0);

    @test paper_test_shares(fills; prefix = tag_prefix) == Dict("AAA" => 40.0)
    closeout = closeout_orders(fills, positions, Date(2026, 12, 3); first_number = 2, prefix = tag_prefix);
    @test closeout.ticker == ["AAA"]
    @test closeout.qty == [40.0] # only the paper-test shares, not the 30 bought outside it
    @test closeout.tag == ["l15b-20261203-02"]

    # the next ticket nets against the same 40 paper-test shares, never against the 70 the account holds -
    held = paper_test_shares(fills; prefix = tag_prefix);
    targets = Dict("AAA" => 0.5);
    quotes = fake_quotes(["AAA"], [99.95], [100.05]);
    ticket = make_ticket(targets, held, quotes, 10_000.0, Date(2026, 12, 4); first_number = 1, prefix = tag_prefix);
    @test ticket.orders.side == ["buy"] && ticket.orders.qty == [10.0] # 50 target shares less the 40 held

    # a negative held value is refused -
    @test_throws ArgumentError make_ticket(targets, Dict("AAA" => -5.0), quotes, 10_000.0, Date(2026, 12, 4);
        first_number = 1, prefix = tag_prefix)
end

function test_closeout_only_l15b_shares()

    # an l15b- buy that filled 30 AAA, a buy of BBB from outside the paper test, an l15b- buy that filled 30 CCC with
    # only 12 CCC still held, an l15b- sell, and an l15b- buy that did not fill -
    fills = DataFrame(tag = ["l15b-20261201-01", "manual-1", "l15b-20261201-02", "l15b-20261201-03", "l15b-20261201-04"],
        ticker = ["AAA", "BBB", "CCC", "DDD", "EEE"], side = ["buy", "buy", "buy", "sell", "buy"],
        qty = [30.0, 10.0, 30.0, 5.0, 8.0], filled_qty = [30.0, 10.0, 30.0, 5.0, 0.0],
        filled_avg_price = [101.0, 20.0, 15.0, 30.0, NaN], status = ["filled", "filled", "filled", "filled", "canceled"],
        matched = [true, true, true, true, true]);
    positions = Dict("AAA" => 50.0, "BBB" => 10.0, "CCC" => 12.0, "DDD" => 3.0, "EEE" => 4.0);
    closeout = closeout_orders(fills, positions, Date(2026, 12, 2); first_number = 1, prefix = tag_prefix);

    @test closeout.tag == ["l15b-20261202-01", "l15b-20261202-02"]
    @test closeout.ticker == ["AAA", "CCC"]
    @test closeout.side == ["sell", "sell"]
    @test closeout.qty == [30.0, 12.0] # never more than the account holds
    @test closeout.type == ["market", "market"]

    # nothing held, nothing to sell -
    @test nrow(closeout_orders(fills, Dict{String,Float64}(), Date(2026, 12, 2); first_number = 1,
        prefix = tag_prefix)) == 0

    # the prefix is a setting: with another prefix, the l15b- buys are not paper-test buys -
    @test nrow(closeout_orders(fills, positions, Date(2026, 12, 2); first_number = 1, prefix = "other-")) == 0
    @test_throws ArgumentError closeout_orders(fills, positions, Date(2026, 12, 2); first_number = 1, prefix = "")
end

function test_next_order_number()
    day = Date(2026, 12, 1);
    @test next_order_number(String[], day, tag_prefix) == 1

    # tags of other days, of the practicum, and without a number at the end are left out -
    tags = ["l15b-20261130-07", "prac-20261201-09", "l15b-20261201-02", "l15b-20261201-xx", "l15b-20261201-11",
        "l15b-20261201-"];
    @test next_order_number(tags, day, tag_prefix) == 12
    @test next_order_number(tags, Date(2026, 11, 30), tag_prefix) == 8
    @test next_order_number(tags, Date(2026, 12, 2), tag_prefix) == 1
    @test next_order_number(tags, day, "prac-") == 10
    @test_throws ArgumentError next_order_number(tags, day, "")
end

function test_same_day_tags_never_collide()
    day = Date(2026, 12, 3);

    # the in-class ticket: the account has orders of earlier days only -
    account_tags = ["l15b-20261201-01", "l15b-20261201-02", "l15b-20261202-01"];
    targets = Dict("AAA" => 0.5, "BBB" => 0.5);
    quotes = fake_quotes(["AAA", "BBB"], [99.95, 49.97], [100.05, 50.03]);
    ticket = make_ticket(targets, Dict{String,Float64}(), quotes, 10_000.0, day;
        first_number = next_order_number(account_tags, day, tag_prefix), prefix = tag_prefix);
    @test ticket.orders.tag == ["l15b-20261203-01", "l15b-20261203-02"]

    # both orders fill, and the close-out runs later the same day -
    broker = DataFrame(client_order_id = ticket.orders.tag, filled_qty = ticket.orders.qty,
        filled_avg_price = [100.02, 49.99], status = ["filled", "filled"]);
    fills = fills_table(ticket.orders, broker);
    account_tags_now = vcat(account_tags, ticket.orders.tag);
    positions_now = Dict("AAA" => 50.0, "BBB" => 100.0);
    closeout = closeout_orders(fills, positions_now, day; first_number = next_order_number(account_tags_now, day, tag_prefix),
        prefix = tag_prefix);

    @test closeout.tag == ["l15b-20261203-03", "l15b-20261203-04"]
    @test length(intersect(closeout.tag, account_tags_now)) == 0 # no close-out tag repeats a tag of the account
    @test closeout.qty == [50.0, 100.0]
end

function test_compare_fills()

    # a buy of 30 AAA filled at 101, against the engine's next open of 100 -
    fills = DataFrame(tag = ["l15b-20261201-01"], ticker = ["AAA"], side = ["buy"], qty = [30.0],
        filled_qty = [30.0], filled_avg_price = [101.0], status = ["filled"], matched = [true]);
    comparison = compare_fills(fills, Dict("AAA" => 100.0));
    @test comparison.usd_difference ≈ 30.0
    @test comparison.fill_share == 1.0
    @test comparison.table.usd_per_share[1] ≈ 1.0

    # add a buy of 100 BBB that did not fill, and a sell of 10 CCC filled at 99 against an open of 100 -
    fills_more = DataFrame(tag = ["l15b-20261201-01", "l15b-20261201-02", "l15b-20261201-03"],
        ticker = ["AAA", "BBB", "CCC"], side = ["buy", "buy", "sell"], qty = [30.0, 100.0, 10.0],
        filled_qty = [30.0, 0.0, 10.0], filled_avg_price = [101.0, NaN, 99.0],
        status = ["filled", "canceled", "filled"], matched = [true, true, true]);
    comparison_more = compare_fills(fills_more, Dict("AAA" => 100.0, "BBB" => 50.0, "CCC" => 100.0));
    @test comparison_more.fill_share ≈ 40.0 / 140.0
    @test comparison_more.usd_difference ≈ 40.0 # 30 on the AAA buy and 10 on the CCC sell
    @test comparison_more.table.usd_difference ≈ [30.0, 0.0, 10.0]
    @test comparison_more.table.fill_share ≈ [1.0, 0.0, 1.0]
    @test isnan(comparison_more.table.usd_per_share[2])

    # a filled order without an engine price is refused -
    @test_throws ArgumentError compare_fills(fills, Dict("BBB" => 50.0))
end

function test_one_day_target_book()

    # the last trading day of the stored market data -
    last_day = JLD2.load(joinpath(_PATH_TO_L15A_DATA, "prices.jld2"), "dates")[end];
    md = MPC.load_l15a_market(_PATH_TO_L15A_DATA; start = Date(2016, 1, 4), stop = last_day);

    # the engine settings of a run of one day, the last stored day, with fixed estimates and no hedge -
    base = MPC.load_study(MPC.default_study_path()).settings;
    settings = MPC.with_settings(base; start = last_day, stop = last_day, hedge = false, estimates = "fixed",
        train_start = Date(2016, 1, 4), train_stop = Date(2024, 12, 31));
    calib = MPC.calibrate(md; train_start = Date(2016, 1, 4), train_stop = Date(2024, 12, 31));
    fm = JLD2.load(joinpath(_PATH_TO_L15A_DATA, "L15a-Forecast-Models.jld2"), "fm");
    ctx = MPC.build_context(md, calib, settings; fm = fm);

    # fund A: gamma by sector, with Cobb-Douglas weights. score_study needs four days to score a run, so a run of one
    # day uses run_study, the run inside score_study -
    picking = find_rule(picking_menu(settings), "gamma by sector");
    weighting = find_rule(weighting_menu(settings), "Cobb-Douglas");
    run = MPC.build(MPC.MyStudyRun, (settings = settings, allocator = weighting.rule, screen = picking.screen,
        seed = 5660, label = "gamma by sector | Cobb-Douglas"));
    result = MPC.run_study(ctx, run);

    @test md.dates[end] == last_day
    @test haskey(result.targets, last_day)
    total = sum(values(result.targets[last_day]));
    @test 0 < total <= 1
    println("one-day target book on $(last_day): $(length(result.targets[last_day])) tickers, ",
        "invested share $(round(total, digits = 4))");
end

# --- the fake broker --------------------------------------------------------------------------------------------- #
# The checks below replace the SDK's request function, Alpaca._http_call, with a fake broker that answers in this
# process. The fake client points at 127.0.0.1:9, so no request can reach Alpaca. The replacement holds for the whole
# script. The other checks send no request, so it does not change them.

const FAKE_KEY_ID = "FAKE_KEY_ID_L15B_7f3a"; # the fake key of the fake client
const FAKE_SECRET = "FAKE_SECRET_L15B_9c1e"; # the fake secret of the fake client
const FAKE_BROKER = Dict{String,Any}("mode" => "ok", "requests" => String[], "bodies" => Any[]); # the mode: see Alpaca._http_call below
FAKE_BROKER["mode_method"] = "any"; # the requests the mode applies to: "any", or one method such as "POST"
FAKE_BROKER["open_order"] = true; # true when the fake order history holds an open paper-test order
FAKE_BROKER["is_open"] = true; # true when the fake clock says the market is open

"""
    fake_client()::Alpaca.AlpacaClient

A client with the fake key and secret, pointed at 127.0.0.1:9, a local port where nothing answers.
"""
function fake_client()::Alpaca.AlpacaClient
    return Alpaca.AlpacaClient("http://127.0.0.1:9/v2", "http://127.0.0.1:9/v2", FAKE_KEY_ID, FAKE_SECRET);
end

"""
    fake_order_record(id::String, tag::String, symbol::String, side::String, type::String, qty::Float64,
        filled_qty::Float64, status::String)::Dict{String,Any}

One order in the JSON layout of Alpaca's orders endpoint.
"""
function fake_order_record(id::String, tag::String, symbol::String, side::String, type::String, qty::Float64,
    filled_qty::Float64, status::String)::Dict{String,Any}
    record = Dict{String,Any}("id" => id, "client_order_id" => tag, "symbol" => symbol, "asset_class" => "us_equity",
        "side" => side, "type" => type, "time_in_force" => "day", "order_class" => "", "qty" => string(qty),
        "filled_qty" => string(filled_qty), "limit_price" => nothing, "filled_avg_price" => nothing,
        "status" => status, "created_at" => "2026-12-01T15:00:00.000Z", "submitted_at" => "2026-12-01T15:00:00.000Z",
        "filled_at" => nothing, "legs" => nothing);
    return record;
end

"""
    fake_reply(method::String, request_url::String, body)::String

The reply of the fake broker to one request, in the JSON layout of Alpaca's endpoints.
"""
function fake_reply(method::String, request_url::String, body)::String
    uri = Alpaca.URIs.URI(request_url);
    path = uri.path;
    query = Alpaca.URIs.queryparams(uri);
    reply = "";
    if method == "GET" && endswith(path, "/orders")
        status = "new";
        if FAKE_BROKER["open_order"] == false
            status = "canceled";
        end
        orders = [fake_order_record("ord-1", "l15b-20261201-01", "AAA", "buy", "limit", 10.0, 10.0, "filled"),
            fake_order_record("ord-2", "l15b-20261201-02", "BBB", "buy", "limit", 20.0, 0.0, status)];
        orders[1]["filled_avg_price"] = "100.5"; # the filled order has a fill price (USD/share)
        reply = Alpaca.JSON3.write(orders);
    elseif method == "POST" && endswith(path, "/orders")
        status = "new";
        if body["type"] == "market"
            status = "filled";
        end
        record = fake_order_record("ord-3", body["client_order_id"], body["symbol"], body["side"], body["type"],
            parse(Float64, body["qty"]), 0.0, status);
        reply = Alpaca.JSON3.write(record);
    elseif method == "DELETE" && occursin("/orders/", path)
        reply = "";
    elseif endswith(path, "/clock")
        reply = Alpaca.JSON3.write(Dict("timestamp" => "2026-12-01T10:00:00-05:00", "is_open" => FAKE_BROKER["is_open"],
            "next_open" => "2026-12-02T09:30:00-05:00", "next_close" => "2026-12-01T16:00:00-05:00"));
    elseif endswith(path, "/account")
        reply = Alpaca.JSON3.write(Dict("id" => "FAKE-ACCOUNT-ID", "account_number" => "PA-FAKE", "status" => "ACTIVE",
            "currency" => "USD", "cash" => "100000", "portfolio_value" => "100000", "equity" => "100000.0"));
    elseif endswith(path, "/positions")
        reply = Alpaca.JSON3.write([Dict("asset_id" => "asset-AAA", "symbol" => "AAA", "qty" => "5", "side" => "long")]);
    elseif endswith(path, "/stocks/bars")
        bars = Dict{String,Any}();
        day_text = "2026-11-25"; # one bar, on the first day of the request
        if haskey(query, "start") == true
            day_text = query["start"][1:10];
        end
        for symbol ∈ split(query["symbols"], ",")
            bars[String(symbol)] = [Dict("t" => day_text * "T05:00:00Z", "o" => 10.0, "h" => 11.0, "l" => 9.0,
                "c" => 10.5, "v" => 1000.0, "n" => 10, "vw" => 10.2)];
        end
        reply = Alpaca.JSON3.write(Dict("bars" => bars, "next_page_token" => nothing));
    elseif endswith(path, "/stocks/quotes/latest")
        quotes = Dict{String,Any}();
        for symbol ∈ split(query["symbols"], ",")
            quotes[String(symbol)] = Dict("t" => "2026-12-01T15:00:00Z", "bp" => 99.95, "bs" => 1, "ap" => 100.05,
                "as" => 1, "bx" => "V", "ax" => "V");
        end
        reply = Alpaca.JSON3.write(Dict("quotes" => quotes));
    else
        error("The fake broker has no reply to " * method * " " * path);
    end
    return reply;
end

# the fake broker: it answers each request in this process, and never opens a connection -
function Alpaca._http_call(client::Alpaca.AlpacaClient, method::String, request_url::String; body = nothing)::String

    # keep the request, without its headers, and the body of an order -
    push!(FAKE_BROKER["requests"], method * " " * request_url);
    if body !== nothing
        push!(FAKE_BROKER["bodies"], body);
    end

    # the mode of the fake broker, for every request or for one method only -
    mode = FAKE_BROKER["mode"];
    if FAKE_BROKER["mode_method"] != "any" && FAKE_BROKER["mode_method"] != method
        mode = "ok";
    end

    # the request carries the key and the secret in its headers, as the SDK's requests do -
    headers = ["APCA-API-KEY-ID" => client.key_id, "APCA-API-SECRET-KEY" => client.secret_key];
    request = Alpaca.HTTP.Request(method, request_url, headers);

    # a network failure -
    if mode == "fail"
        throw(Alpaca.HTTP.RequestError(request, Base.IOError("connection reset by peer", -54)));
    end

    # an interrupt (Ctrl-C) during the request: bare, or wrapped by HTTP.jl in a RequestError (which holds the request),
    # in a ConnectError (during the connect), or in a ConnectError inside a RequestError -
    if mode == "interrupt"
        throw(InterruptException());
    end
    if mode == "interrupt-request"
        throw(Alpaca.HTTP.RequestError(request, InterruptException()));
    end
    if mode == "interrupt-connect"
        throw(Alpaca.HTTP.ConnectError(request_url, InterruptException()));
    end
    if mode == "interrupt-nested"
        throw(Alpaca.HTTP.RequestError(request, Alpaca.HTTP.ConnectError(request_url, InterruptException())));
    end

    # a refusal: Alpaca answers with an error status and a reason. The fake raw body even quotes the key and the
    # secret, to check that the body is left out -
    if mode == "refuse"
        throw(Alpaca.AlpacaError(403, 40310000, "insufficient buying power",
            "{\"code\":40310000,\"message\":\"insufficient buying power\",\"debug\":\"" * client.key_id * " " *
            client.secret_key * "\"}"));
    end

    # return -
    return fake_reply(method, request_url, body);
end

"""
    caller_error_report(f::Function, args...; kwargs...)::NamedTuple

Call `f(args...; kwargs...)` and catch its error as the caller sees it. Returns the type of the error (`Nothing` when
there is none), what `showerror` prints for it, what Julia prints for the whole exception stack
(`current_exceptions()`, with every "caused by" error), and the length of that stack.
"""
function caller_error_report(f::Function, args...; kwargs...)::NamedTuple
    error_type = Nothing;
    text = "";
    stack_text = "";
    stack_length = 0;
    try
        f(args...; kwargs...);
    catch e
        error_type = typeof(e);
        text = sprint(showerror, e);
        stack = current_exceptions();
        stack_length = length(stack);
        io = IOBuffer();
        show(io, MIME("text/plain"), stack);
        stack_text = String(take!(io));
    end
    return (error_type = error_type, text = text, stack_text = stack_text, stack_length = stack_length);
end

"""
    test_no_secret_in(report::NamedTuple)

The checks on one caught error: a plain `ErrorException` alone on the exception stack, with neither the fake key nor
the fake secret in what Julia prints.
"""
function test_no_secret_in(report::NamedTuple)
    @test report.error_type == ErrorException
    @test report.stack_length == 1
    @test occursin(FAKE_KEY_ID, report.text) == false
    @test occursin(FAKE_SECRET, report.text) == false
    @test occursin(FAKE_KEY_ID, report.stack_text) == false
    @test occursin(FAKE_SECRET, report.stack_text) == false
end

function test_network_failure_hides_the_key()
    client = fake_client();
    FAKE_BROKER["mode"] = "fail";

    # the control: the SDK's own error prints the key and the secret, so the checks below can see a leak -
    request = Alpaca.HTTP.Request("GET", "http://127.0.0.1:9/v2/clock",
        ["APCA-API-KEY-ID" => FAKE_KEY_ID, "APCA-API-SECRET-KEY" => FAKE_SECRET]);
    raw = sprint(showerror, Alpaca.HTTP.RequestError(request, Base.IOError("connection reset by peer", -54)));
    @test occursin(FAKE_KEY_ID, raw) == true
    @test occursin(FAKE_SECRET, raw) == true

    # every request of Helper.jl, as run.jl calls it -
    reports = [
        caller_error_report(read_orders_page, client; page_size = 500, until = nothing),
        caller_error_report(all_orders, client; page_size = 500),
        caller_error_report(read_account_equity, client),
        caller_error_report(read_clock, client),
        caller_error_report(read_positions, client),
        caller_error_report(read_daily_bars, client, ["AAA", "SPY"]; start = Date(2026, 11, 25),
            finish = Date(2026, 11, 30), adjustment = "all", feed = "sip", batch_size = 50, page_limit = 10000),
        caller_error_report(read_quotes, client, ["AAA"]; feed = "iex"),
        caller_error_report(submit_limit_order, client; ticker = "AAA", side = "buy", qty = 10.0, limit_price = 100.0,
            time_in_force = "day", tag = "l15b-20261201-01"),
        caller_error_report(submit_market_sell, client; ticker = "AAA", qty = 10.0, time_in_force = "day",
            tag = "l15b-20261202-01"),
        caller_error_report(cancel_order, client, "ord-1"; tag = "l15b-20261201-01")];
    for k ∈ 1:length(reports)
        test_no_secret_in(reports[k]);
        @test occursin("RequestError", reports[k].text) == true # the type name of the error is kept
    end

    # put the fake broker back in its normal mode -
    FAKE_BROKER["mode"] = "ok";
end

function test_is_interrupt()
    request = Alpaca.HTTP.Request("POST", "http://127.0.0.1:9/v2/orders",
        ["APCA-API-KEY-ID" => FAKE_KEY_ID, "APCA-API-SECRET-KEY" => FAKE_SECRET]);
    url = "http://127.0.0.1:9/v2/orders";

    # the control: the RequestError around an interrupt prints the key and the secret -
    raw = sprint(showerror, Alpaca.HTTP.RequestError(request, InterruptException()));
    @test occursin(FAKE_KEY_ID, raw) == true
    @test occursin(FAKE_SECRET, raw) == true

    # an interrupt, bare or wrapped up to 3 levels deep, and errors that hold no interrupt -
    @test is_interrupt(InterruptException()) == true
    @test is_interrupt(Alpaca.HTTP.RequestError(request, InterruptException())) == true
    @test is_interrupt(Alpaca.HTTP.ConnectError(url, InterruptException())) == true
    @test is_interrupt(Alpaca.HTTP.RequestError(request, Alpaca.HTTP.ConnectError(url, InterruptException()))) == true
    @test is_interrupt(Alpaca.HTTP.RequestError(request, Base.IOError("connection reset by peer", -54))) == false
    @test is_interrupt(ErrorException("the order was not sent")) == false
    @test is_interrupt(Alpaca.AlpacaError(403, 40310000, "insufficient buying power", "")) == false
end

function test_interrupt_reaches_the_caller(mode::String)
    client = fake_client();
    FAKE_BROKER["mode"] = mode;

    # every request of Helper.jl gives the caller a new interrupt, alone on the exception stack, with no part of the
    # request -
    reports = [
        caller_error_report(read_orders_page, client; page_size = 500, until = nothing),
        caller_error_report(all_orders, client; page_size = 500),
        caller_error_report(read_account_equity, client),
        caller_error_report(read_clock, client),
        caller_error_report(read_positions, client),
        caller_error_report(read_daily_bars, client, ["AAA", "SPY"]; start = Date(2026, 11, 25),
            finish = Date(2026, 11, 30), adjustment = "all", feed = "sip", batch_size = 50, page_limit = 10000),
        caller_error_report(read_quotes, client, ["AAA"]; feed = "iex"),
        caller_error_report(submit_limit_order, client; ticker = "AAA", side = "buy", qty = 10.0, limit_price = 100.0,
            time_in_force = "day", tag = "l15b-20261201-01"),
        caller_error_report(submit_market_sell, client; ticker = "AAA", qty = 10.0, time_in_force = "day",
            tag = "l15b-20261202-01"),
        caller_error_report(cancel_order, client, "ord-1"; tag = "l15b-20261201-01")];
    for k ∈ 1:length(reports)
        @test reports[k].error_type == InterruptException
        @test reports[k].stack_length == 1
        @test occursin(FAKE_KEY_ID, reports[k].text * reports[k].stack_text) == false
        @test occursin(FAKE_SECRET, reports[k].text * reports[k].stack_text) == false
    end

    # put the fake broker back in its normal mode -
    FAKE_BROKER["mode"] = "ok";
end

"""
    send_three_orders(mode::String)::NamedTuple

Send a ticket of 3 limit orders with `send_orders`, without asking. The fake broker uses `mode` for the orders it
receives (POST) and answers the other requests normally. Returns the error report (see `caller_error_report`) and
the number of orders the fake broker received.
"""
function send_three_orders(mode::String)::NamedTuple

    # a ticket of 3 limit orders -
    table = DataFrame(tag = ["l15b-20261203-01", "l15b-20261203-02", "l15b-20261203-03"], ticker = ["AAA", "BBB", "CCC"],
        side = ["buy", "buy", "buy"], qty = [10.0, 20.0, 30.0], type = ["limit", "limit", "limit"],
        limit_price = [100.0, 50.0, 25.0], reason = ["a", "b", "c"]);

    # send the orders, with the mode on the orders only -
    FAKE_BROKER["mode"] = mode;
    FAKE_BROKER["mode_method"] = "POST";
    first = length(FAKE_BROKER["requests"]);
    report = caller_error_report(send_orders, fake_client(), table; time_in_force = "day", confirm = false);
    number_sent = count_requests("POST", first);

    # put the fake broker back in its normal mode -
    FAKE_BROKER["mode"] = "ok";
    FAKE_BROKER["mode_method"] = "any";

    # return -
    return (report = report, number_sent = number_sent);
end

function test_interrupt_stops_the_send_loop()

    # the control: a refused order does not stop the loop, so all 3 orders go to the fake broker -
    control = send_three_orders("refuse");
    @test control.report.error_type == Nothing
    @test control.number_sent == 3

    # an interrupt during the first order stops the loop there: bare, or wrapped by HTTP.jl -
    modes = ["interrupt", "interrupt-request", "interrupt-connect", "interrupt-nested"];
    for k ∈ 1:length(modes)
        result = send_three_orders(modes[k]);
        @test result.report.error_type == InterruptException
        @test result.report.stack_length == 1
        @test result.number_sent == 1
        @test occursin(FAKE_KEY_ID, result.report.text * result.report.stack_text) == false
        @test occursin(FAKE_SECRET, result.report.text * result.report.stack_text) == false
    end
end

function test_refusal_keeps_only_the_status()
    client = fake_client();
    FAKE_BROKER["mode"] = "refuse";

    # Alpaca's refusal keeps its type name, HTTP status code, error code, and message, and nothing from its raw body -
    report_order = caller_error_report(submit_limit_order, client; ticker = "AAA", side = "buy", qty = 10.0,
        limit_price = 100.0, time_in_force = "day", tag = "l15b-20261201-01");
    test_no_secret_in(report_order);
    @test occursin("AlpacaError, HTTP status 403, code 40310000: insufficient buying power", report_order.text) == true

    # a fake AlpacaError straight into _request_failure: the reason shows, and the raw body with the key does not -
    refusal = Alpaca.AlpacaError(422, 40010001, "client_order_id must be unique",
        "{\"debug\":\"" * FAKE_KEY_ID * " " * FAKE_SECRET * "\"}");
    refusal_text = _request_failure("send the order l15b-20261201-01", refusal);
    @test refusal_text == "The request to send the order l15b-20261201-01 failed (AlpacaError, HTTP status 422, " *
        "code 40010001: client_order_id must be unique)."
    @test occursin(FAKE_KEY_ID, refusal_text) == false
    @test occursin(FAKE_SECRET, refusal_text) == false
    report_clock = caller_error_report(read_clock, client);
    test_no_secret_in(report_clock);
    @test occursin("HTTP status 403", report_clock.text) == true

    # put the fake broker back in its normal mode -
    FAKE_BROKER["mode"] = "ok";
end

function test_requests_read_the_fake_broker()
    client = fake_client();
    FAKE_BROKER["mode"] = "ok";
    empty!(FAKE_BROKER["requests"]);
    empty!(FAKE_BROKER["bodies"]);

    # the order history and one page of it -
    history = all_orders(client; page_size = 500);
    @test history.client_order_id == ["l15b-20261201-01", "l15b-20261201-02"]
    @test nrow(read_orders_page(client; page_size = 2, until = nothing)) == 2

    # the account, the clock, and the positions -
    @test read_account_equity(client) == 100000.0
    @test read_clock(client) == true
    @test read_positions(client) == Dict("AAA" => 5.0)

    # the daily bars, in two batches of one ticker, in the layout that append_bars reads -
    bars = read_daily_bars(client, ["AAA", "SPY"]; start = Date(2026, 11, 25), finish = nothing, adjustment = "raw",
        feed = "sip", batch_size = 1, page_limit = 10000);
    @test names(bars) == ["date", "ticker", "open", "close", "volume"]
    @test sort(bars.ticker) == ["AAA", "SPY"]
    @test bars.date == [Date(2026, 11, 25), Date(2026, 11, 25)]
    @test bars.close == [10.5, 10.5]

    # the latest quotes, in the layout that make_ticket reads -
    quotes = read_quotes(client, ["AAA"]; feed = "iex");
    @test quotes.ticker == ["AAA"]
    @test quotes.bid == [99.95]
    @test quotes.ask == [100.05]
    @test nrow(read_quotes(client, String[]; feed = "iex")) == 0

    # a limit order, a market sell, and a cancel -
    @test submit_limit_order(client; ticker = "AAA", side = "buy", qty = 10.0, limit_price = 100.0,
        time_in_force = "day", tag = "l15b-20261201-03") == "new"
    @test FAKE_BROKER["bodies"][end]["qty"] == "10" # whole shares go out as a whole number

    # a fraction of a share goes out as it is -
    @test submit_limit_order(client; ticker = "AAA", side = "buy", qty = 12.345678, limit_price = 100.0,
        time_in_force = "day", tag = "l15b-20261201-06") == "new"
    @test FAKE_BROKER["bodies"][end]["qty"] == "12.345678"
    @test submit_market_sell(client; ticker = "AAA", qty = 5.0, time_in_force = "day",
        tag = "l15b-20261202-01") == "filled"
    @test cancel_order(client, "ord-2"; tag = "l15b-20261201-02") === nothing
    @test_throws ArgumentError submit_limit_order(client; ticker = "AAA", side = "buy", qty = 0.0, limit_price = 100.0,
        time_in_force = "day", tag = "l15b-20261201-04")
    @test_throws ArgumentError cancel_order(client, ""; tag = "l15b-20261201-05")

    # no request left this process: every request went to the local fake address -
    for k ∈ 1:length(FAKE_BROKER["requests"])
        @test occursin("127.0.0.1:9", FAKE_BROKER["requests"][k]) == true
    end
end

"""
    count_requests(method::String, first::Int)::Int

The number of requests with the method `method` that the fake broker received after its first `first` requests.
"""
function count_requests(method::String, first::Int)::Int
    number = 0;
    for k ∈ (first + 1):length(FAKE_BROKER["requests"])
        if startswith(FAKE_BROKER["requests"][k], method * " ") == true
            number = number + 1;
        end
    end
    return number;
end

function test_count_open_orders()
    client = fake_client();
    FAKE_BROKER["mode"] = "ok";

    # the fake history holds one filled paper-test order, and one open order unless open_order is false -
    FAKE_BROKER["open_order"] = true;
    @test count_open_orders(all_orders(client; page_size = 500); prefix = "l15b-") == 1
    FAKE_BROKER["open_order"] = false;
    @test count_open_orders(all_orders(client; page_size = 500); prefix = "l15b-") == 0
    FAKE_BROKER["open_order"] = true;

    # an open practicum order and an order with no tag are not paper-test orders, and a pending cancel is still open -
    history = DataFrame(client_order_id = Union{Missing,String}["l15b-20261201-01", "l15b-20261201-02", "prac-1", missing,
        "l15b-20261201-03"], status = ["new", "pending_cancel", "new", "new", "expired"]);
    @test count_open_orders(history; prefix = "l15b-") == 2
    @test_throws ArgumentError count_open_orders(history; prefix = "")
    @test_throws ArgumentError count_open_orders(DataFrame(status = ["new"]); prefix = "l15b-")
end

function test_cancel_open_orders()
    client = fake_client();
    FAKE_BROKER["mode"] = "ok";
    FAKE_BROKER["open_order"] = true;
    history = all_orders(client; page_size = 500);

    # the open paper-test order gets one cancel, and the filled one gets none -
    first = length(FAKE_BROKER["requests"]);
    @test cancel_open_orders(client, history; prefix = "l15b-") == 1
    @test count_requests("DELETE", first) == 1

    # an order whose cancel is pending gets no second cancel -
    pending = copy(history);
    pending.status = ["filled", "pending_cancel"];
    first = length(FAKE_BROKER["requests"]);
    @test cancel_open_orders(client, pending; prefix = "l15b-") == 0
    @test count_requests("DELETE", first) == 0

    # a refused cancel prints a plain message and does not stop the run -
    FAKE_BROKER["mode"] = "refuse";
    FAKE_BROKER["mode_method"] = "DELETE";
    @test cancel_open_orders(client, history; prefix = "l15b-") == 0

    # an interrupt during a cancel reaches the caller as a new interrupt, with no part of the request -
    FAKE_BROKER["mode"] = "interrupt-request";
    report = caller_error_report(cancel_open_orders, client, history; prefix = "l15b-");
    @test report.error_type == InterruptException
    @test report.stack_length == 1
    @test occursin(FAKE_KEY_ID, report.text * report.stack_text) == false
    @test occursin(FAKE_SECRET, report.text * report.stack_text) == false

    # put the fake broker back in its normal mode -
    FAKE_BROKER["mode"] = "ok";
    FAKE_BROKER["mode_method"] = "any";
end

function test_read_after_cancels()
    client = fake_client();
    FAKE_BROKER["mode"] = "ok";

    # with no open order, the first read is the last -
    FAKE_BROKER["open_order"] = false;
    after = read_after_cancels(client; prefix = "l15b-", page_size = 500, checks = 3, wait = 0.01);
    @test after.number_open == 0
    @test nrow(after.history) == 2

    # an order that stays open is still open after the last read -
    FAKE_BROKER["open_order"] = true;
    after = read_after_cancels(client; prefix = "l15b-", page_size = 500, checks = 2, wait = 0.01);
    @test after.number_open == 1
    @test_throws ArgumentError read_after_cancels(client; prefix = "l15b-", page_size = 500, checks = 0, wait = 0.01)
    @test_throws ArgumentError read_after_cancels(client; prefix = "l15b-", page_size = 500, checks = 1, wait = 0.0)
end

"""
    answers_file(answers::String)::String

Write the answers that a test types at the `Send this order? [y/n]` prompts, one per line, to a temporary file, and
return its path. A test reads the answers by redirecting the standard input to the file.
"""
function answers_file(answers::String)::String
    path = joinpath(mktempdir(), "answers.txt");
    write(path, answers);
    return path;
end

"""
    fake_ticket_table()::DataFrame

A ticket of the fake broker's two orders of 2026-12-01: a buy of 10 AAA, which filled at USD 100.5, and a buy of 20
BBB, which did not fill.
"""
function fake_ticket_table()::DataFrame
    return DataFrame(tag = ["l15b-20261201-01", "l15b-20261201-02"], ticker = ["AAA", "BBB"], side = ["buy", "buy"],
        qty = [10.0, 20.0], type = ["limit", "limit"], limit_price = [100.0, 50.0], reason = ["a", "b"]);
end

function test_settings_and_summary()

    # the shipped settings file reads, with the default strategy -
    settings = read_settings(joinpath(_ROOT, "settings.toml"));
    @test settings.picking == "gamma by sector"
    @test settings.weighting == "Cobb-Douglas"
    @test settings.estimates == "fixed"
    @test settings.equity_fraction == 0.10
    @test settings.practicum_check == true

    # a value out of range, a missing value, and a missing file stop the run -
    dir = mktempdir();
    bad = joinpath(dir, "settings.toml");
    good_text = read(joinpath(_ROOT, "settings.toml"), String);
    write(bad, replace(good_text, "equity_fraction = 0.10" => "equity_fraction = 1.5"));
    @test_throws ArgumentError read_settings(bad)
    write(bad, replace(good_text, "estimates = \"fixed\"" => "estimates = \"later\""));
    @test_throws ArgumentError read_settings(bad)
    write(bad, replace(good_text, "practicum_check = true" => "practicum_check = 1"));
    @test_throws ArgumentError read_settings(bad)
    write(bad, replace(good_text, "seed = 5660" => ""));
    @test occursin("seed", error_text(read_settings, bad))
    @test_throws ArgumentError read_settings(joinpath(dir, "none.toml"))

    # the one-line summary of an order -
    @test order_summary("buy", 1.5, "AAA", "limit", 100.0) == "buy 1.500000 shares of AAA at a limit of 100.00"
    @test order_summary("sell", 1.0, "AAA", "market", NaN) == "sell 1.000000 share of AAA at market"
end

function test_ticket_files()
    logs_dir = joinpath(mktempdir(), "logs"); # the folder does not exist yet
    day = Date(2026, 12, 3);

    # the day's ticket, from make_ticket, gets limit orders and a reason for each order -
    built = DataFrame(tag = ["l15b-20261203-01", "l15b-20261203-02"], ticker = ["AAA", "BBB"], side = ["buy", "sell"],
        qty = [12.345678, 2.0], limit_price = [100.05, 50.0]);
    table = ticket_table(built; targets = Dict("AAA" => 0.125), held = Dict("BBB" => 2.0));
    @test table.type == ["limit", "limit"]
    @test occursin("12.50% of the budget", table.reason[1]) == true
    @test occursin("holds 2.000000 shares of BBB", table.reason[2]) == true

    # the close-out, from closeout_orders, gets market orders with no limit price -
    closeout = ticket_table(DataFrame(tag = ["l15b-20261203-03"], ticker = ["AAA"], side = ["sell"], qty = [5.0],
        type = ["market"]); targets = Dict{String,Float64}(), held = Dict("AAA" => 5.0));
    @test closeout.type == ["market"]
    @test isnan(closeout.limit_price[1]) == true

    # the first ticket of the day, then a second one with -2, and a close-out with its own name -
    header = Dict{String,Any}("strategy" => "gamma by sector | Cobb-Douglas", "budget" => 10000.0);
    first_files = write_ticket_files(table, day, logs_dir; kind = "ticket", time_in_force = "day",
        notes = ["CCC: no quote"], header = header);
    second_files = write_ticket_files(table, day, logs_dir; kind = "ticket", time_in_force = "day", notes = String[],
        header = header);
    closeout_files = write_ticket_files(closeout, day, logs_dir; kind = "closeout", time_in_force = "day",
        notes = String[], header = header);
    @test basename(first_files.md) == "ticket-2026-12-03.md" && first_files.number == 1
    @test basename(second_files.toml) == "ticket-2026-12-03-2.toml" && second_files.number == 2
    @test basename(closeout_files.md) == "closeout-2026-12-03.md"
    @test_throws ArgumentError write_ticket_files(table, day, logs_dir; kind = "other", time_in_force = "day",
        notes = String[], header = header)

    # the TOML file reads back as the same orders. A market order has no limit price -
    ticket = read_ticket(first_files.toml);
    @test ticket.kind == "ticket" && ticket.date == day && ticket.number == 1
    @test ticket.orders.tag == table.tag
    @test ticket.orders.qty == table.qty
    @test ticket.orders.limit_price == table.limit_price
    @test isnan(read_ticket(closeout_files.toml).orders.limit_price[1]) == true

    # the latest ticket is the second one, and a ticket of a later day comes after it. Close-outs are left out -
    @test latest_ticket(logs_dir) == second_files.toml
    later = write_ticket_files(table, day + Day(1), logs_dir; kind = "ticket", time_in_force = "day",
        notes = String[], header = header);
    @test latest_ticket(logs_dir) == later.toml
    @test latest_ticket(joinpath(mktempdir(), "none")) == ""

    # the Markdown file names the tool, and each JSON block holds the arguments of submit_order, with the tag as the
    # client_order_id -
    text = read(first_files.md, String);
    @test startswith(text, "# Ticket of 2026-12-03") == true
    @test occursin("Tool: `submit_order`", text) == true
    @test occursin("## Notes\n\n- CCC: no quote", text) == true
    @test occursin("This is ticket 2 of 2026-12-03", read(second_files.md, String)) == true
    @test startswith(read(closeout_files.md, String), "# Close-out of 2026-12-03") == true
    blocks = split(text, "```json\n");
    @test length(blocks) == 3
    first_block = Alpaca.JSON3.read(split(blocks[2], "\n```")[1]);
    @test first_block.symbol == "AAA"
    @test first_block.qty == 12.345678
    @test first_block.limit_price == 100.05
    @test first_block.client_order_id == "l15b-20261203-01"
    market_text = read(closeout_files.md, String);
    market_block = Alpaca.JSON3.read(split(split(market_text, "```json\n")[2], "\n```")[1]);
    @test market_block.type == "market"
    @test haskey(market_block, :limit_price) == false
end

function test_send_orders()
    client = fake_client();
    FAKE_BROKER["mode"] = "ok";
    table = DataFrame(tag = ["l15b-20261203-01", "l15b-20261203-02"], ticker = ["AAA", "BBB"], side = ["buy", "sell"],
        qty = [10.0, 3.0], type = ["limit", "market"], limit_price = [100.0, NaN], reason = ["a", "b"]);

    # without asking, every order goes out: the limit order is new, and the market sell fills -
    first = length(FAKE_BROKER["requests"]);
    sent = send_orders(client, table; time_in_force = "day", confirm = false);
    @test sent.tag == table.tag
    @test sent.status == ["new", "filled"]
    @test count_requests("POST", first) == 2
    @test FAKE_BROKER["bodies"][end - 1]["type"] == "limit"
    @test FAKE_BROKER["bodies"][end]["type"] == "market"

    # asking: y sends the first order, and n skips the second -
    real_stdin = stdin;
    answers = open(answers_file("y\nn\n"));
    first = length(FAKE_BROKER["requests"]);
    sent = DataFrame();
    try
        redirect_stdin(answers);
        sent = send_orders(client, table; time_in_force = "day", confirm = true);
    finally
        redirect_stdin(real_stdin);
        close(answers);
    end
    @test sent.status == ["new", "skipped"]
    @test count_requests("POST", first) == 1

    # a refused order keeps a plain status, with neither the key nor the secret, and the loop goes on -
    FAKE_BROKER["mode"] = "refuse";
    FAKE_BROKER["mode_method"] = "POST";
    sent = send_orders(client, table; time_in_force = "day", confirm = false);
    for k ∈ 1:nrow(sent)
        @test startswith(sent.status[k], "refused: ") == true
        @test occursin(FAKE_KEY_ID, sent.status[k]) == false
        @test occursin(FAKE_SECRET, sent.status[k]) == false
    end
    FAKE_BROKER["mode"] = "ok";
    FAKE_BROKER["mode_method"] = "any";

    # a market order never buys -
    market_buy = copy(table);
    market_buy.side[2] = "buy";
    @test_throws ArgumentError send_orders(client, market_buy; time_in_force = "day", confirm = false)
end

function test_server_takes_the_ticket()

    # the server, with a fake credentials file of the paper endpoint. Its requests go to the fake broker -
    path = write_fake_credentials(mktempdir(), "https://paper-api.alpaca.markets/v2");
    configuration = L15bAlpacaMCP.load_server_configuration(path);
    @test haskey(configuration, "setup_error") == false
    server = L15bAlpacaMCP.build_alpaca_server(configuration);
    FAKE_BROKER["mode"] = "ok";

    # a ticket with a fractional limit buy and a market sell, written as the assistant reads it -
    table = DataFrame(tag = ["l15b-20261203-01", "l15b-20261203-02"], ticker = ["AAA", "BBB"], side = ["buy", "sell"],
        qty = [12.345678, 3.5], type = ["limit", "market"], limit_price = [100.05, NaN], reason = ["a", "b"]);
    files = write_ticket_files(table, Date(2026, 12, 3), mktempdir(); kind = "ticket", time_in_force = "day",
        notes = String[], header = Dict{String,Any}());
    blocks = split(read(files.md, String), "```json\n");

    # pass the arguments of each order to the submit_order tool, as written. The fake broker gets each order with its
    # tag as its client_order_id -
    for k ∈ 1:nrow(table)
        arguments = L15bAlpacaMCP.JSON.parse(split(blocks[k + 1], "\n```")[1]);
        message = Dict{String,Any}("jsonrpc" => "2.0", "id" => k, "method" => "tools/call",
            "params" => Dict{String,Any}("name" => "submit_order", "arguments" => arguments));
        response = L15bAlpacaMCP.process_message(server, L15bAlpacaMCP.JSON.json(message));
        @test haskey(response, "result") == true
        @test response["result"]["isError"] == false
        body = FAKE_BROKER["bodies"][end];
        @test body["client_order_id"] == table.tag[k]
        @test body["symbol"] == table.ticker[k]
        @test body["side"] == table.side[k]
        @test parse(Float64, body["qty"]) == table.qty[k]
        @test body["type"] == table.type[k]
    end
    @test parse(Float64, string(FAKE_BROKER["bodies"][end - 1]["limit_price"])) == 100.05
end

function test_closeout_command()
    settings = read_settings(joinpath(_ROOT, "settings.toml"));
    fixed = merge(FIXED, (cancel_checks = 2, cancel_wait = 0.01));
    day = Date(2026, 12, 1);
    FAKE_BROKER["mode"] = "ok";
    FAKE_BROKER["open_order"] = false;

    # the ticket of the fake broker's two orders, in a temporary logs folder -
    logs_dir = joinpath(mktempdir(), "logs");
    write_ticket_files(fake_ticket_table(), day, logs_dir; kind = "ticket", time_in_force = "day", notes = String[],
        header = Dict{String,Any}());

    # the close-out without --send: no cancel and no order, the fills of the ticket, and a close-out file that sells
    # the 5 AAA shares the account holds (the paper test bought 10) -
    first = length(FAKE_BROKER["requests"]);
    md_path = paper_test_run(fake_client(), "closeout", false, settings; day = day, fixed = fixed,
        logs_dir = logs_dir, data_dir = _PATH_TO_L15A_DATA);
    @test count_requests("DELETE", first) == 0
    @test count_requests("POST", first) == 0
    @test basename(md_path) == "closeout-2026-12-01.md"
    fills = CSV.read(joinpath(logs_dir, "fills-2026-12-01.csv"), DataFrame);
    @test fills.tag == ["l15b-20261201-01", "l15b-20261201-02"]
    @test fills.filled_qty == [10.0, 0.0]
    @test fills.paper_price[1] == 100.5
    @test fills.engine_price[1] == 10.0 # the open of the fake bar
    orders = read_ticket(replace(md_path, ".md" => ".toml")).orders;
    @test orders.tag == ["l15b-20261201-03"] # the numbers continue after the ticket's two orders
    @test orders.side == ["sell"] && orders.type == ["market"] && orders.qty == [5.0]

    # a ticket whose orders never reached the account (no order in the fake history has its tag) writes no fills
    # file, but still writes the close-out -
    unplaced_dir = joinpath(mktempdir(), "logs");
    unplaced = DataFrame(tag = ["l15b-20261202-01"], ticker = ["ZZZ"], side = ["buy"], qty = [1.5], type = ["limit"],
        limit_price = [50.0], reason = ["a"]);
    write_ticket_files(unplaced, Date(2026, 12, 2), unplaced_dir; kind = "ticket", time_in_force = "day",
        notes = String[], header = Dict{String,Any}());
    unplaced_path = paper_test_run(fake_client(), "closeout", false, settings; day = Date(2026, 12, 2), fixed = fixed,
        logs_dir = unplaced_dir, data_dir = _PATH_TO_L15A_DATA);
    @test isfile(joinpath(unplaced_dir, "fills-2026-12-02.csv")) == false
    @test basename(unplaced_path) == "closeout-2026-12-02.md"

    # with --send, y sends the market sell -
    real_stdin = stdin;
    answers = open(answers_file("y\n"));
    first = length(FAKE_BROKER["requests"]);
    try
        redirect_stdin(answers);
        paper_test_run(fake_client(), "closeout", true, settings; day = day, fixed = fixed, logs_dir = logs_dir,
            data_dir = _PATH_TO_L15A_DATA);
    finally
        redirect_stdin(real_stdin);
        close(answers);
    end
    @test count_requests("POST", first) == 1
    @test FAKE_BROKER["bodies"][end]["type"] == "market"

    # an order that stays open after the cancels stops the run, after one cancel -
    FAKE_BROKER["open_order"] = true;
    first = length(FAKE_BROKER["requests"]);
    report = caller_error_report(paper_test_run, fake_client(), "closeout", false, settings; day = day, fixed = fixed,
        logs_dir = logs_dir, data_dir = _PATH_TO_L15A_DATA);
    @test report.error_type == ArgumentError
    @test occursin("open paper-test order(s) after the cancels", report.text) == true
    @test count_requests("DELETE", first) == 1

    # a closed market stops the run before any cancel -
    FAKE_BROKER["open_order"] = false;
    FAKE_BROKER["is_open"] = false;
    first = length(FAKE_BROKER["requests"]);
    report = caller_error_report(paper_test_run, fake_client(), "closeout", false, settings; day = day, fixed = fixed,
        logs_dir = logs_dir, data_dir = _PATH_TO_L15A_DATA);
    @test report.error_type == ArgumentError
    @test occursin("The market is closed", report.text) == true
    @test count_requests("DELETE", first) == 0
    FAKE_BROKER["is_open"] = true;
    FAKE_BROKER["open_order"] = true;
end

function test_paper_command()
    settings = read_settings(joinpath(_ROOT, "settings.toml"));
    fixed = merge(FIXED, (cancel_checks = 2, cancel_wait = 0.01));
    FAKE_BROKER["mode"] = "ok";
    FAKE_BROKER["open_order"] = false;

    # the order day: two days after the last stored day, so the engine adds one new day from the fake bars -
    last_stored_day = JLD2.load(joinpath(_PATH_TO_L15A_DATA, "prices.jld2"), "dates")[end];
    day = last_stored_day + Day(2);

    # the day's ticket without --send: the engine runs, and no order goes out -
    logs_dir = joinpath(mktempdir(), "logs");
    first = length(FAKE_BROKER["requests"]);
    md_path = paper_test_run(fake_client(), "paper", false, settings; day = day, fixed = fixed, logs_dir = logs_dir,
        data_dir = _PATH_TO_L15A_DATA);
    @test count_requests("POST", first) == 0
    @test basename(md_path) == "ticket-" * Dates.format(day, "yyyy-mm-dd") * ".md"
    ticket = read_ticket(replace(md_path, ".md" => ".toml"));
    @test nrow(ticket.orders) > 0
    @test all(ticket.orders.type .== "limit")
    record = TOML.parsefile(replace(md_path, ".md" => ".toml"));
    @test record["budget"] == 0.10 * 100000.0
    @test record["decision_day"] == last_stored_day + Day(1)

    # the buys of the ticket cost at most the budget (USD) -
    buy_value = 0.0;
    for k ∈ 1:nrow(ticket.orders)
        if ticket.orders.side[k] == "buy"
            buy_value = buy_value + ticket.orders.qty[k] * ticket.orders.limit_price[k];
        end
    end
    @test buy_value <= record["budget"] * (1.0 + 1e-3)
    println("run.jl paper against the fake broker: $(nrow(ticket.orders)) orders, buys of USD $(round(buy_value, digits = 2))");
end

# --- run the checks ---------------------------------------------------------------------------------------------- #
@testset "L15b paper-test helpers" begin
    @testset "credentials_path reads ALPACA_CREDENTIALS, then the practicum's file" begin
        test_credentials_path_rule();
    end
    @testset "check_paper_endpoint refuses the live endpoint" begin
        test_endpoint_refuses_live();
    end
    @testset "check_paper_client refuses a live client" begin
        test_client_must_be_paper();
    end
    @testset "history_tags and _page_until" begin
        test_history_tags_and_page_until();
    end
    @testset "check_no_practicum_orders stops on prac- tags" begin
        test_practicum_guard();
    end
    @testset "check_market_open stops when the market is closed" begin
        test_market_must_be_open();
    end
    @testset "append_bars with no new day" begin
        test_append_bars_no_new_days();
    end
    @testset "append_bars with a missing ticker" begin
        test_append_bars_missing_ticker();
    end
    @testset "make_ticket nets the held shares" begin
        test_ticket_nets_held_shares();
    end
    @testset "make_ticket never sells a ticker missing from held" begin
        test_ticket_never_sells_missing_from_held();
    end
    @testset "make_ticket skips a missing or bad quote" begin
        test_ticket_skips_missing_quote();
    end
    @testset "fills_table matches by tag" begin
        test_fills_match_by_tag();
    end
    @testset "paper_test_fills and paper_test_shares" begin
        test_paper_test_fills_and_shares();
    end
    @testset "closeout_orders sells only l15b- shares" begin
        test_closeout_only_l15b_shares();
    end
    @testset "closeout_orders nets the paper-test sells" begin
        test_closeout_nets_paper_test_sells();
    end
    @testset "next_order_number" begin
        test_next_order_number();
    end
    @testset "same-day ticket and close-out tags never collide" begin
        test_same_day_tags_never_collide();
    end
    @testset "compare_fills" begin
        test_compare_fills();
    end
    @testset "one-day target book from the engine" begin
        test_one_day_target_book();
    end
    @testset "a network failure never prints the key or the secret" begin
        test_network_failure_hides_the_key();
    end
    @testset "is_interrupt finds a wrapped interrupt" begin
        test_is_interrupt();
    end
    @testset "an interrupt reaches the caller, bare or wrapped by HTTP.jl" begin
        test_interrupt_reaches_the_caller("interrupt");
        test_interrupt_reaches_the_caller("interrupt-request");
        test_interrupt_reaches_the_caller("interrupt-connect");
        test_interrupt_reaches_the_caller("interrupt-nested");
    end
    @testset "an interrupt stops the send loop of send_orders" begin
        test_interrupt_stops_the_send_loop();
    end
    @testset "a refusal keeps the type name, the status, and Alpaca's reason" begin
        test_refusal_keeps_only_the_status();
    end
    @testset "the requests read the fake broker" begin
        test_requests_read_the_fake_broker();
    end
    @testset "count_open_orders counts the open paper-test orders" begin
        test_count_open_orders();
    end
    @testset "cancel_open_orders cancels only open paper-test orders" begin
        test_cancel_open_orders();
    end
    @testset "read_after_cancels reads until no paper-test order is open" begin
        test_read_after_cancels();
    end
    @testset "read_settings and order_summary" begin
        test_settings_and_summary();
    end
    @testset "the ticket files: names, TOML, Markdown, and the latest ticket" begin
        test_ticket_files();
    end
    @testset "send_orders asks y or n, and sends limit orders and market sells" begin
        test_send_orders();
    end
    @testset "the Alpaca server places the orders of a ticket as written" begin
        test_server_takes_the_ticket();
    end
    @testset "run.jl closeout against the fake broker" begin
        test_closeout_command();
    end
    @testset "run.jl paper against the fake broker" begin
        test_paper_command();
    end
end
