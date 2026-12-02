# run.jl: the paper test of one strategy, run from the terminal, as in the practicum.
#
# Open a terminal in this folder, and run one of these commands while the market is open:
#
#   julia --startup-file=no run.jl paper              writes the day's ticket of limit orders
#   julia --startup-file=no run.jl paper --send       writes the day's ticket, and sends each order after you type y
#   julia --startup-file=no run.jl closeout           writes the close-out, which sells the paper-test shares
#   julia --startup-file=no run.jl closeout --send    writes the close-out, and sends each order after you type y
#
# Each run first cancels the open paper-test orders and reads the fills of the latest ticket in logs/. Without --send,
# an AI assistant places the orders: start Claude Code or Codex in this folder, and ask it to place the orders in the
# Markdown file that the run wrote.
#
# Functions in this file:
#   paper_test_main   checks the command, connects to the paper account, and runs the command with paper_test_run
#                     (in src/Helper.jl). It prints only the message of an error.

include(joinpath(@__DIR__, "Include.jl"));

# the fixed settings of the paper test. The strategy and the equity fraction are in settings.toml -
const FIXED = (
    tag_prefix = "l15b-", # the start of the tag of every paper-test order
    practicum_prefix = "prac-", # the start of the tag of every practicum order
    train_start = Date(2016, 1, 4), # the first trading day of the training period
    train_stop = Date(2024, 12, 31), # the last trading day of the training period
    time_in_force = "day", # every order is a day order: an order that has not filled by the close expires
    quote_feed = "iex", # the feed of the latest quotes, which every Alpaca account can read live
    page_size = 500, # orders per page when we read the account's order history, from 2 to 500
    batch_size = 50, # tickers per request when we read the daily bars
    bars_page_limit = 10000, # bars per page of a daily-bars request, at most 10000
    cancel_checks = 10, # the most reads of the order history after the cancels, until no paper-test order is open
    cancel_wait = 3.0, # seconds between two reads of the order history after the cancels
);

"""
    paper_test_main(arguments::Vector{String})::Int

Check the command, read `settings.toml`, connect to the paper account, and run the command with `paper_test_run`.

### Arguments
- `arguments::Vector{String}`: the words after `run.jl` on the command line, for example `["paper", "--send"]`.

### Returns
- `Int`: the exit status, `0` when the run finishes, and `1` when the command is not valid or the run stops.
"""
function paper_test_main(arguments::Vector{String})::Int

    # the command, paper or closeout, with or without --send -
    command = "";
    send = false;
    if length(arguments) >= 1
        command = arguments[1];
    end
    if length(arguments) == 2 && arguments[2] == "--send"
        send = true;
    end
    is_command = (command == "paper" || command == "closeout");
    is_valid = is_command && (length(arguments) == 1 || send == true);
    if is_valid == false
        println(stderr, "Usage: julia --startup-file=no run.jl paper | closeout [--send]");
        return 1;
    end

    # connect, and run the command. A check that fails stops the run, and we print only its message -
    try
        settings = read_settings(joinpath(_ROOT, "settings.toml"));

        # the checks stop the run unless the credentials file and the client both use the paper endpoint. We never
        # print the client, because it holds the key and the secret -
        path = credentials_path();
        check_paper_endpoint(path);
        client = Alpaca.load_client(path; section = "Credentials");
        check_paper_client(client);

        # run the command, for the orders of today -
        paper_test_run(client, command, send, settings; day = today(), fixed = FIXED, logs_dir = _PATH_TO_LOGS,
            data_dir = _PATH_TO_L15A_DATA);
    catch err
        println(stderr, sprint(showerror, err));
        return 1;
    end
    return 0;
end

# run the command when this file is run from the terminal. The check script includes this file without running it -
if abspath(PROGRAM_FILE) == @__FILE__
    exit(paper_test_main(ARGS));
end
