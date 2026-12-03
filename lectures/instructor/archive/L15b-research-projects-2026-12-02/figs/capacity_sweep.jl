# Backtest one strategy of the L15a backtest example at seven starting wealths, with the trading engine's own price
# impact, and write Fig-L15b-Capacity-sweep.csv for the capacity figure (capacity_plot.py draws it).
#
# The strategy: the picking rule "liquid gamma" (the highest preference weights among the most traded tickers) with
# equal weights, the hedge off, fixed estimates, and the seed 5660, on the example's dates (training 2016-01-04 to
# 2024-12-31, backtest 2025-01-02 to 2026-11-24). The backtest example lists this strategy among those that ended
# with more wealth than SPY.
#
# For each starting wealth W0, the file records the wealth on the last day per USD at the start, the same for SPY,
# the total trading cost as a fraction of W0, and the median and largest stock order as a fraction of the ticker's
# average daily volume over the last 63 trading days (the volume the engine's impact uses). It also records the
# median, over the strategy's tickers, of the standard deviation of each ticker's daily growth rate over the backtest.
#
# Run from this folder (about two minutes):
#   julia --startup-file=no capacity_sweep.jl
#
# December 2, 2026: written for the capacity figure, at the instructor's request for concrete figures.
include(joinpath(@__DIR__, "..", "..", "L15a", "Include.jl"));

my_picking = "liquid gamma"; # the picking rule, a name on the picking menu
my_weighting = "equal weight"; # the weighting rule, a name on the weighting menu
starting_wealths = [1.0e5, 1.0e6, 1.0e7, 1.0e8, 1.0e9, 1.0e10, 1.0e11]; # USD

# the market data, the engine's default settings, and the fitted models of the example -
md = MPC.load_l15a_market(_PATH_TO_DATA; start = Date(2016, 1, 4), stop = Date(2026, 11, 24));
train_start = Date(2016, 1, 4);
train_stop = Date(2024, 12, 31);
run_start = Date(2025, 1, 2);
run_stop = Date(2026, 11, 24);
base = MPC.load_study(MPC.default_study_path()).settings;
calib = MPC.calibrate(md; train_start = train_start, train_stop = train_stop);
fm = JLD2.load(joinpath(_PATH_TO_DATA, "L15a-Forecast-Models.jld2"), "fm");

# backtest the strategy at each starting wealth -
rows = DataFrame(W0 = Float64[], wealth_per_usd = Float64[], spy_per_usd = Float64[], cost_fraction = Float64[],
    median_order_adv = Float64[], largest_order_adv = Float64[]);
tickers_traded = String[];
for W0 ∈ starting_wealths

    # the settings with this starting wealth, and the run -
    settings = MPC.with_settings(base; start = run_start, stop = run_stop, train_start = train_start,
        train_stop = train_stop, hedge = false, estimates = "fixed", W0 = W0);
    ctx = MPC.build_context(md, calib, settings; fm = fm);
    picking = find_rule(picking_menu(settings), my_picking);
    weighting = find_rule(weighting_menu(settings), my_weighting);
    run = MPC.build(MPC.MyStudyRun, (settings = settings, allocator = weighting.rule, screen = picking.screen,
        seed = 5660, label = "$(my_picking) | $(my_weighting) | W0 = $(W0)"));
    backtest = MPC.score_study(ctx, run);

    # each stock order as a fraction of its ticker's average daily volume over the last 63 trading days -
    trades = backtest.result.trades;
    sizes = Float64[];
    for k ∈ 1:nrow(trades)
        if trades.ticker[k] != "SPY"
            j = findfirst(==(trades.ticker[k]), md.tickers);
            t = searchsortedfirst(md.dates, trades.date[k]);
            adv = max(mean(md.volume[max(1, t - 62):t, j]), 1.0); # shares per day
            push!(sizes, abs(trades.qty[k]) / adv);
            push!(tickers_traded, trades.ticker[k]);
        end
    end

    # SPY bought with W0 on the first run day -
    spy = md.spy_close[ctx.rows];
    push!(rows, (W0, backtest.scorecard.terminal / W0, spy[end] / spy[1], sum(trades.cost) / W0, median(sizes),
        maximum(sizes)));
    println("W0 = $(W0): $(round(backtest.scorecard.terminal / W0, digits = 4)) per USD, SPY ",
        "$(round(spy[end] / spy[1], digits = 4)) per USD");
end

# the median daily volatility of the strategy's tickers over the backtest -
r0 = searchsortedfirst(md.dates, run_start);
volatilities = Float64[];
for ticker ∈ unique(tickers_traded)
    j = findfirst(==(ticker), md.tickers);
    growth = diff(log.(md.close[r0:end, j])); # daily growth rates (1/day)
    push!(volatilities, std(growth));
end
sigma_daily = median(volatilities);

# write the file, with the volatility in the header -
path = joinpath(@__DIR__, "Fig-L15b-Capacity-sweep.csv");
open(path, "w") do io
    println(io, "# Written by capacity_sweep.jl: $(my_picking), $(my_weighting), hedge off, fixed estimates, seed 5660,");
    println(io, "# backtest $(run_start) to $(run_stop), the engine's linear impact (impact_kappa = $(base.impact_kappa)).");
    println(io, "# sigma_daily = $(round(sigma_daily, digits = 5)): median over the $(length(volatilities)) tickers traded of the sd of daily growth rates.");
    println(io, join(names(rows), ","));
    for k ∈ 1:nrow(rows)
        println(io, join([string(rows[k, c]) for c ∈ names(rows)], ","));
    end
end
println("sigma_daily = $(sigma_daily); wrote $(path)");
