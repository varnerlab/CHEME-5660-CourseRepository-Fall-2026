# Run the backtest, stress test, paper test, or report from the command line.
# Include this file from a notebook to call the same functions.
#
# Functions in this file:
#   save_run_results   replaces one saved result file after both funds finish
#   run_backtests      runs both funds and their benchmarks on the stored prices
#   run_stress_tests   runs both funds on synthetic markets
#   check_saved_fund   stops when a saved result used other fund settings than config/funds.toml
#   run_report         builds the HTML report from the available saved results
#   practicum_main     checks the command and runs the requested step, or the orders command of src/Orders.jl
#   practicum_run      reads the funds and dispatches a validated command, or sends a ticket already written
#   practicum_orders   runs the orders command of src/Orders.jl, which Include.jl just loaded
#
# Names used in this file:
#   funds      the two fund settings and the name of the fund to deploy, from load_funds
#   settings   the settings from config/defaults.toml
#   results    the saved results, one entry per fund name
#
# Julia notes for this file:
#   Base.invokelatest(f, ...)   calls a function that Include.jl just loaded
#   try ... finally             cleans up a temporary file even when a write fails

const PRACTICUM_USAGE = "Usage: julia --project=. --startup-file=no run.jl backtest | stress | paper | paper --send | " *
    "paper --send <ticket> | report\n" *
    "       julia --project=. --startup-file=no run.jl orders list | orders cancel <tag> | orders cancel all | " *
    "orders price <tag> <limit price> | orders market <tag>";

"""
    save_run_results(path, results)

### Arguments

- `path`: Destination JLD2 file.
- `results`: Results keyed by fund name.

### Returns

The destination path.

### Method

Write beside the destination before replacing it, so a failed write leaves the previous results available.

### Course references

None.
"""
function save_run_results(path::String, results::Dict{String,Any})::String
    # Finish writing the new file before replacing the previous one -
    mkpath(dirname(path));
    directory = mktempdir(dirname(path));
    temporary = joinpath(directory, basename(path));
    try
        JLD2.save(temporary, results);
        Base.Filesystem.rename(temporary, path);
    finally
        rm(directory; recursive = true, force = true);
    end
    return path;
end

"""
    run_backtests(funds, settings)

### Arguments

- `funds`: The two funds and their deployment choice from `load_funds`.
- `settings`: The settings from `config/defaults.toml`.

### Returns

The path to `results/backtest.jld2`.

### Method

Run each fund and its four benchmarks on the stored prices. Save the results by fund name, with the fund's settings,
so that `run_report` can check that the results match `config/funds.toml`.

### Course references

Portfolio backtesting and benchmarking.
"""
function run_backtests(funds::NamedTuple, settings::NamedTuple)::String
    # Run both funds and their benchmarks before saving either result -
    results = Dict{String,Any}();
    for k ∈ 1:length(funds.funds)
        fund = funds.funds[k];
        println("Backtest for ", fund.name);
        results[fund.name] = (backtest = backtest(fund, settings), benchmarks = benchmarks_real(fund, settings),
            fund = fund);
    end
    return save_run_results(joinpath(_ROOT, "results", "backtest.jld2"), results);
end

"""
    run_stress_tests(funds, settings)

### Arguments

- `funds`: The two funds and their deployment choice from `load_funds`.
- `settings`: The settings from `config/defaults.toml`, including the number of paths per fund.

### Returns

The path to `results/stress.jld2`.

### Method

Run each fund on the synthetic markets. Save the results by fund name, with the fund's settings added as the field
`fund`, so that `run_report` can check that the results match `config/funds.toml`.

### Course references

Monte Carlo portfolio stress testing.
"""
function run_stress_tests(funds::NamedTuple, settings::NamedTuple)::String
    # Use the same number of synthetic markets for both funds -
    results = Dict{String,Any}();
    for k ∈ 1:length(funds.funds)
        fund = funds.funds[k];
        println("Stress test for ", fund.name, " on ", settings.stress_paths, " paths");
        results[fund.name] = merge(stress(fund, settings; paths = settings.stress_paths), (fund = fund,));
    end
    return save_run_results(joinpath(_ROOT, "results", "stress.jld2"), results);
end

"""
    check_saved_fund(entry, fund, step)

### Arguments

- `entry`: One fund's saved backtest or stress result, or `nothing` when the step has no saved result for the fund.
- `fund`: The fund's current settings from `load_funds`.
- `step`: `"backtest"` or `"stress"`, the step that saved `entry`.

### Returns

`nothing`. Stops with an `ArgumentError` that names the fund and the command to rerun when the saved result used
settings other than `config/funds.toml`.

### Method

Compare the settings saved with the result to the fund's current settings. A result saved without settings counts as
a result of other settings.

### Course references

None.
"""
function check_saved_fund(entry, fund::NamedTuple, step::String)::Nothing
    # A step without a saved result for this fund leaves its section of the report empty -
    if isnothing(entry)
        return nothing;
    end

    # The saved settings must equal the fund's current settings -
    if !hasproperty(entry, :fund) || !isequal(entry.fund, fund)
        throw(ArgumentError("The saved $(step) results of $(fund.name) come from settings other than config/funds.toml. " *
            "Run julia --project=. --startup-file=no run.jl $(step), then run.jl report again."));
    end
    return nothing;
end

"""
    run_report(funds, settings)

### Arguments

- `funds`: The two funds and their deployment choice from `load_funds`.
- `settings`: The settings from `config/defaults.toml`, including the deployment gates.

### Returns

The path to `results/FundReport.html`.

### Method

Read the saved runs and paper logs. Leave a step empty if its results have yet to be saved. Stop with
`check_saved_fund` when a saved result used settings other than `config/funds.toml`.

### Course references

None.
"""
function run_report(funds::NamedTuple, settings::NamedTuple)::String
    # Load the saved runs that exist -
    folder = joinpath(_ROOT, "results");
    backtest_path = joinpath(folder, "backtest.jld2");
    stress_path = joinpath(folder, "stress.jld2");
    saved_backtests = Dict{String,Any}();
    saved_stress = Dict{String,Any}();
    if isfile(backtest_path)
        saved_backtests = JLD2.load(backtest_path);
    end
    if isfile(stress_path)
        saved_stress = JLD2.load(stress_path);
    end

    # Assemble the available results for each fund -
    entries = NamedTuple[];
    for k ∈ 1:length(funds.funds)
        fund = funds.funds[k];
        saved = get(saved_backtests, fund.name, nothing);
        stress_result = get(saved_stress, fund.name, nothing);
        check_saved_fund(saved, fund, "backtest");
        check_saved_fund(stress_result, fund, "stress");

        # A fund without a saved backtest gets empty backtest and benchmark entries, and a saved stress test adds the
        # table of the five deployment gates -
        if isnothing(saved)
            saved = (backtest = nothing, benchmarks = nothing);
        end
        gate_table = nothing;
        if !isnothing(stress_result)
            gate_table = gates(stress_result, settings);
        end
        push!(entries, (fund = fund, backtest = saved.backtest, benchmarks = saved.benchmarks,
            stress = stress_result, gates = gate_table));
    end

    # Write the self-contained HTML report -
    results = (track = _TRACK, deploy = funds.deploy, settings = settings, funds = entries,
        model_vs_market = load_model_vs_market(joinpath(_ROOT, "data", "model-vs-market.csv")),
        paper = read_paper_log(joinpath(_ROOT, "logs", "paper")));
    return write_report(joinpath(folder, "FundReport.html"), results);
end

"""
    practicum_main(arguments)

### Arguments

- `arguments`: Words after `run.jl` on the command line.

### Returns

The exit status, 0 on success and 1 when the command or run fails.

### Method

Check the command, load the selected track, and run one step. The paper command takes `--send`, which writes a ticket
and sends it, or `--send` and the path of a ticket already written, which sends that ticket. The orders command passes
its words to `orders_main` (src/Orders.jl), which checks them and prints its own usage line.

### Course references

None.
"""
function practicum_main(arguments::Vector{String})::Int
    # The paper command alone accepts --send, with or without the path of a ticket. --solution selects the local
    # instructor reference -
    words = String[];
    for k ∈ 1:length(arguments)
        if arguments[k] != "--solution"
            push!(words, arguments[k]);
        end
    end
    valid_mode = length(words) == 1 && words[1] in ("backtest", "stress", "paper", "report");
    send = words == ["paper", "--send"];
    ticket = "";
    if length(words) == 3 && words[1] == "paper" && words[2] == "--send"
        ticket = words[3];
    end
    orders_command = length(words) >= 1 && words[1] == "orders";
    if !valid_mode && !send && ticket == "" && !orders_command
        println(stderr, PRACTICUM_USAGE);
        return 1;
    end

    # The track is loaded before entering the functions that use it. The orders command returns its own status -
    status = 0;
    try
        include(joinpath(@__DIR__, "Include.jl"));
        if orders_command
            status = Base.invokelatest(practicum_orders, words[2:end]);
        else
            Base.invokelatest(practicum_run, words[1], send; ticket = ticket);
        end
    catch err
        println(stderr, sprint(showerror, err));
        return 1;
    end
    return status;
end

"""
    practicum_run(mode, send; ticket = "")

### Arguments

- `mode`: One of `"backtest"`, `"stress"`, `"paper"`, or `"report"`.
- `send`: Whether the paper step prompts to place each order.
- `ticket`: The path of a ticket that the paper step already wrote, from `run.jl paper --send <ticket>`, or `""`.

### Returns

`nothing`. Prints the result path for the file-producing steps.

### Method

Read the two funds and dispatch to the requested step. The paper step gives the order type of `config/funds.toml` to
`paper_run`. A paper step with a ticket sends that ticket with `send_saved_ticket` (src/Paper.jl), without reading the
funds and without a new ticket.

### Course references

None.
"""
function practicum_run(mode::String, send::Bool; ticket::String = "")::Nothing
    # A ticket already written is sent as it is, without a new ticket -
    if mode == "paper" && ticket != ""
        send_saved_ticket(ticket);
        return nothing;
    end

    # All four steps use the selected track's two funds -
    funds = load_funds(joinpath(_ROOT, "config", "funds.toml"), _TRACK);
    if mode == "backtest"
        println("Wrote ", run_backtests(funds, _SETTINGS));
    elseif mode == "stress"
        println("Wrote ", run_stress_tests(funds, _SETTINGS));
    elseif mode == "paper"
        paper_run(deployed_fund(funds), _SETTINGS; send = send, order_type = funds.order_type);
    else
        println("Wrote ", run_report(funds, _SETTINGS));
    end
    return nothing;
end

"""
    practicum_orders(words)

### Arguments

- `words`: The words of the orders command after `orders`, such as `["cancel", "prac-20261203-02"]`.

### Returns

- `0` when the command ran, and `1` when the command was not valid or a request failed (see `orders_main`).

### Method

Pass the words to `orders_main` (src/Orders.jl). The function `practicum_main` calls this function with
`Base.invokelatest`, so that the call reads `orders_main` after Include.jl defines it.

### Course references

None.
"""
function practicum_orders(words::Vector{String})::Int
    return orders_main(words);
end

# Notebook cells call the functions directly after loading Include.jl -
if abspath(PROGRAM_FILE) == @__FILE__
    exit(practicum_main(ARGS));
end
