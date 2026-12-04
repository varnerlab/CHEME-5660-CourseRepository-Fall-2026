# =============================================================================
# Practicum Alpaca server: read the credentials file, tell the New York time,
# and write logs/paper/sent.csv
# =============================================================================
# The server reads your Alpaca key and secret from a credentials file when it
# starts. The key and secret stay in the server: they are never part of an MCP
# message. The server trades only in a paper account, so it refuses a file whose
# endpoint is not the paper trading endpoint, and it refuses a file inside the
# practicum folder.
#
# The order tools record each practicum order in logs/paper/sent.csv, with the
# New York date and time. This file holds the New York time and the writer of
# one row of that file. The rows themselves are built in src/catalog/Orders.jl.
# =============================================================================

# the base URL of the paper trading API. The server refuses any other endpoint, e.g., the live endpoint -
const PAPER_ENDPOINT = "https://paper-api.alpaca.markets/v2";

# the columns of logs/paper/sent.csv, in order. run.jl paper --send and run.jl orders write the same columns -
const SENT_LOG_COLUMNS = ["date", "time", "tag", "symbol", "side", "qty", "type", "limit_price", "route", "status",
    "message"];

# --- PRIVATE METHODS BELOW HERE ------------------------------------------------------------------------------- #
"""
    _first_sunday(date::Dates.Date) -> Dates.Date

Find the first Sunday on or after a date. The function `Dates.dayofweek(...)` counts Monday as `1` and Sunday as `7`.

### Arguments
- `date::Dates.Date`: a date, e.g., `Dates.Date(2026, 11, 1)`.

### Returns
- `Dates.Date`: the date itself when it is a Sunday, and the next Sunday otherwise.
"""
function _first_sunday(date::Dates.Date)::Dates.Date

    days_to_sunday = mod(7 - Dates.dayofweek(date), 7);
    return date + Dates.Day(days_to_sunday);
end

"""
    _csv_field(text::String) -> String

Write one field of a CSV line.

### Arguments
- `text::String`: the text of the field, e.g., a message of Alpaca.

### Returns
- `String`: the text as it is, or, for a text that holds a comma, a double quote, or a line break, the text inside
  double quotes with each double quote written twice, so that a message with commas stays one field.
"""
function _csv_field(text::String)::String

    needs_quotes = false;
    for character ∈ (',', '"', '\n', '\r')
        if (occursin(character, text) == true)
            needs_quotes = true;
        end
    end
    if (needs_quotes == true)
        return "\"" * replace(text, "\"" => "\"\"") * "\"";
    end
    return text;
end

"""
    _append_csv_row(path::String, values::Array{String,1}) -> Nothing

Append one row to a CSV file with the columns of `SENT_LOG_COLUMNS`. A new or empty file gets the header line first.

### Arguments
- `path::String`: the path of the file, e.g., `logs/paper/sent.csv`.
- `values::Array{String,1}`: the fields of the row, one for each column, in the order of `SENT_LOG_COLUMNS`.

### Returns
- `nothing`. The file is opened to append, so an existing row is never changed. A row with the wrong number of
  fields throws an `ArgumentError`, and an error of the file, e.g., a folder that cannot be written, goes to the
  caller.
"""
function _append_csv_row(path::String, values::Array{String,1})::Nothing

    # one field for each column -
    if (length(values) != length(SENT_LOG_COLUMNS))
        throw(ArgumentError("a row of sent.csv has $(length(SENT_LOG_COLUMNS)) fields, and this row has " *
            "$(length(values))"));
    end
    fields = Array{String,1}();
    for value ∈ values
        push!(fields, _csv_field(value));
    end

    # the header goes first in a new file. The file is opened to append, so an existing row is never changed -
    write_header = (isfile(path) == false || filesize(path) == 0);
    io = open(path, "a");
    try
        if (write_header == true)
            println(io, join(SENT_LOG_COLUMNS, ","));
        end
        println(io, join(fields, ","));
    finally
        close(io);
    end
    return nothing;
end
# --- PRIVATE METHODS ABOVE HERE ------------------------------------------------------------------------------- #

# --- PUBLIC METHODS BELOW HERE -------------------------------------------------------------------------------- #
"""
    new_york_time(utc::Dates.DateTime) -> Dates.DateTime

Convert a time in UTC to the time in New York.

### Arguments
- `utc::Dates.DateTime`: a time in UTC, e.g., `Dates.now(Dates.UTC)`.

### Returns
- `Dates.DateTime`: the same moment in New York time.

### Method
New York time is UTC − 5 hours. During daylight time it is UTC − 4 hours. Daylight time runs from 2:00 AM local time
on the second Sunday of March, which is 7:00 UTC, to 2:00 AM local time on the first Sunday of November, which is
6:00 UTC. The paper test in `src/Paper.jl` uses the same rule, so the dates that the server writes in
`logs/paper/sent.csv` agree with the dates of the paper test.
"""
function new_york_time(utc::Dates.DateTime)::Dates.DateTime

    # daylight time starts at 2:00 AM standard time on the second Sunday of March, which is 7:00 UTC -
    year = Dates.year(utc);
    second_sunday_of_march = _first_sunday(Dates.Date(year, 3, 1)) + Dates.Day(7);
    daylight_start = Dates.DateTime(second_sunday_of_march) + Dates.Hour(7); # UTC

    # daylight time ends at 2:00 AM daylight time on the first Sunday of November, which is 6:00 UTC -
    first_sunday_of_november = _first_sunday(Dates.Date(year, 11, 1));
    daylight_end = Dates.DateTime(first_sunday_of_november) + Dates.Hour(6); # UTC

    # New York is 4 hours behind UTC during daylight time, and 5 hours behind UTC otherwise -
    offset = Dates.Hour(5);
    if (daylight_start <= utc && utc < daylight_end)
        offset = Dates.Hour(4);
    end
    return utc - offset;
end

"""
    new_york_now() -> Dates.DateTime

The time now in New York, from the computer's clock in UTC, so that a computer in another time zone gets the same
time as a computer in Ithaca.

### Returns
- `Dates.DateTime`: the New York time now. See `new_york_time(...)` for the rule.
"""
function new_york_now()::Dates.DateTime
    return new_york_time(Dates.now(Dates.UTC));
end

"""
    new_york_today() -> Dates.Date

The date today in New York.

### Returns
- `Dates.Date`: the date of `new_york_now()`.
"""
function new_york_today()::Dates.Date
    return Dates.Date(new_york_now());
end

"""
    sent_log_path(root::String) -> String

The path to `logs/paper/sent.csv`, the record of the practicum orders. The order tools add one row to this file for
each order whose client order id starts with `prac-`.

### Arguments
- `root::String`: the server folder, e.g., `ALPACA_MCP_ROOT`. The practicum folder is the folder above it.

### Returns
- `String`: the path to `sent.csv` in the `logs/paper` folder of the practicum folder. The path comes from the server
  folder, not from the working folder, so it is the same when a host starts the server from the practicum folder
  (`.mcp.json`, `.codex/config.toml`) and when it starts the server from `alpaca-mcp/` (`alpaca-mcp/.mcp.json`,
  `alpaca-mcp/.codex/config.toml`). The function does not check that the file or its folder exists.
"""
function sent_log_path(root::String)::String

    # the practicum folder is the folder above the server folder -
    practicum = normpath(joinpath(abspath(root), ".."));
    return joinpath(practicum, "logs", "paper", "sent.csv");
end
"""
    credentials_path(root::String) -> String

The path to the credentials file. When the environment variable `ALPACA_CREDENTIALS` holds a path, the server uses
that file. Otherwise, the server uses `~/.alpaca/apidata.toml`, the same file that `run.jl paper` reads. A variable
that is set but empty counts as unset, because the host configurations pass it as an empty value when it is not set.

### Arguments
- `root::String`: the server folder, e.g., `ALPACA_MCP_ROOT`. The path does not depend on it.

### Returns
- `String`: the path to the credentials file. The function does not check that the file exists.
"""
function credentials_path(root::String)::String

    # the environment variable comes first. An empty value counts as unset: .mcp.json and alpaca-mcp/.mcp.json pass
    # "ALPACA_CREDENTIALS": "${ALPACA_CREDENTIALS:-}", and Claude Code expands that to an empty value when you have
    # not set the variable. The default is needed, because Claude Code refuses a ${VAR} that is not set. The server
    # cannot tell this empty value from one you set, so stopping on it would stop every server that uses the default
    # file -
    path = get(ENV, "ALPACA_CREDENTIALS", "");
    if (isempty(path) == false)
        return expanduser(path);
    end

    # otherwise, the file in the .alpaca folder of your home folder -
    return joinpath(homedir(), ".alpaca", "apidata.toml");
end

"""
    inside_folder(path::String, folder::String) -> Bool

Check whether a path is inside a folder.

### Arguments
- `path::String`: the path of a file. The file does not need to exist.
- `folder::String`: the path of a folder.

### Returns
- `Bool`: `true` when `path` is inside `folder` or one of its subfolders, and `false` otherwise.
"""
function inside_folder(path::String, folder::String)::Bool

    # compare the full paths, without "." or ".." parts. The separator at the end keeps a folder named practicum-old
    # next to practicum outside of it -
    full_path = normpath(abspath(path));
    full_folder = joinpath(normpath(abspath(folder)), "");
    if (startswith(full_path, full_folder) == true)
        return true;
    end

    # a link from outside the folder that points into it counts as inside -
    if (ispath(path) == true && isdir(folder) == true)
        return startswith(realpath(path), joinpath(realpath(folder), ""));
    end
    return false;
end

"""
    load_server_configuration(path::String; refuse_inside::String = "") -> Dict{String,Any}

Read the credentials file, check that it names the paper trading endpoint, and build the Alpaca client.

The file is written in the TOML format of the Alpaca SDK. Its `[Credentials]` section has three entries: `endpoint`,
`key`, and `secret`. When the file is missing, cannot be read, or names another endpoint, the server still starts,
and every tool reports the reason. The messages never show the contents of the file.

### Arguments
- `path::String`: the path to the credentials file, e.g., `credentials_path(ALPACA_MCP_ROOT)`.
- `refuse_inside::String`: a folder that must not hold the credentials file, e.g., the practicum folder. The default
  `""` refuses no folder.

### Returns
- `Dict{String,Any}`: the configuration of the server, with the keys `"client"` (an `Alpaca.AlpacaClient`),
  `"endpoint"`, `"key"`, and `"secret"`. When the file has a problem, the dictionary holds only `"setup_error"`,
  the reason in plain English.
"""
function load_server_configuration(path::String; refuse_inside::String = "")::Dict{String,Any}

    # initialize -
    configuration = Dict{String,Any}();

    # check: is the file outside the practicum folder? The server does not read a file inside it -
    if (isempty(refuse_inside) == false && inside_folder(path, refuse_inside) == true)
        configuration["setup_error"] = "The credentials file is inside the practicum folder, where a commit or a " *
            "submission could carry your keys. Move it to ~/.alpaca/apidata.toml, or set ALPACA_CREDENTIALS to a path " *
            "outside the practicum folder.";
        return configuration;
    end

    # check: does the file exist?
    if (isfile(path) == false)
        configuration["setup_error"] = "We cannot find the credentials file. Copy alpaca-mcp/conf/apidata-template.toml to " *
            "~/.alpaca/apidata.toml and paste your paper key and secret into it, or set ALPACA_CREDENTIALS to the path of your file. " *
            "Then restart your AI assistant, because the server reads the credentials file when it starts.";
        return configuration;
    end

    # read the file. The error of the TOML reader shows the line that it could not read, which may hold the secret,
    # so we write our own message -
    contents = nothing;
    try
        contents = TOML.parsefile(path);
    catch
        configuration["setup_error"] = "We cannot read the credentials file. Compare it with alpaca-mcp/conf/apidata-template.toml.";
        return configuration;
    end

    # check: does the file have a [Credentials] section with the three entries?
    if (haskey(contents, "Credentials") == false)
        configuration["setup_error"] = "The credentials file has no [Credentials] section. Compare it with alpaca-mcp/conf/apidata-template.toml.";
        return configuration;
    end
    credentials = contents["Credentials"];
    for name ∈ ("endpoint", "key", "secret")
        if (haskey(credentials, name) == false)
            configuration["setup_error"] = "The [Credentials] section has no $(name) entry. Compare it with alpaca-mcp/conf/apidata-template.toml.";
            return configuration;
        end
    end

    # check: the endpoint must be the paper trading endpoint. This server never trades with real money -
    endpoint = rstrip(String(credentials["endpoint"]), '/');
    if (endpoint != PAPER_ENDPOINT)
        configuration["setup_error"] = "This server trades only in a paper account. The endpoint in the credentials " *
            "file must be $(PAPER_ENDPOINT).";
        return configuration;
    end

    # build the client, and keep the key and secret, so the server can hide them in an error message -
    configuration["client"] = Alpaca.load_client(path);
    configuration["endpoint"] = endpoint;
    configuration["key"] = String(credentials["key"]);
    configuration["secret"] = String(credentials["secret"]);
    return configuration;
end
# --- PUBLIC METHODS ABOVE HERE -------------------------------------------------------------------------------- #
