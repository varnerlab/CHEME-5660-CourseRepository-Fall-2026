# Helper.jl: helpers for the L15a examples (the pick days, the preference basket, the 60/40 benchmark, the NPV on
# each day, the date ticks of the plots, and the five gates of the stress test). Loaded by Include.jl.

"""
    pick_days(ξ::Vector{Float64}; repick_interval::Int)::NamedTuple

The days on which we pick a new preference basket, and the reason for each pick. The first day is always a pick day.
After that, we pick again on a day when one of two things happens:

- __Scheduled:__ `repick_interval` trading days have passed since the last pick.
- __Market turn:__ the market state is on the other side of zero from its value on the last pick day. A falling
  market has ξ > 0, and a rising market has ξ ≤ 0, so a market state of exactly zero counts as rising.

When both happen on the same day, the pick counts as a market turn.

### Arguments
- `ξ::Vector{Float64}`: the market state on each trading day of the run, in order (dimensionless).
- `repick_interval::Int`: the trading days between scheduled picks.

### Returns
- `NamedTuple` with two fields:
  - `day::Vector{Int}`: the positions in `ξ` of the pick days, in increasing order. The first entry is `1`.
  - `reason::Vector{String}`: the reason for each pick: `"first"`, `"scheduled"` or `"market turn"`.

Throws `ArgumentError` when `ξ` is empty or `repick_interval < 1`.

### Example
```julia
picks = pick_days(ξ_run; repick_interval = 21);
picks.day[2] # the position of the second pick day in ξ_run
```
"""
function pick_days(ξ::Vector{Float64}; repick_interval::Int)::NamedTuple

    # check the inputs -
    if length(ξ) == 0
        throw(ArgumentError("the market state ξ needs at least one day"));
    end
    if repick_interval < 1
        throw(ArgumentError("repick_interval must be at least 1 trading day"));
    end

    # initialize: the first day is always a pick day -
    day = Int[]; # positions of the pick days in ξ
    reason = String[]; # the reason for each pick
    push!(day, 1);
    push!(reason, "first");
    last_pick = 1; # position of the last pick day
    falling_at_last_pick = ξ[1] > 0; # true when the market was falling on the last pick day

    # walk through the remaining days, and pick when the schedule or the market state says so -
    for k ∈ 2:length(ξ)
        days_since_last_pick = k - last_pick; # trading days since the last pick
        falling_now = ξ[k] > 0; # true when the market is falling today
        if falling_now != falling_at_last_pick
            push!(day, k);
            push!(reason, "market turn"); # the market turned from rising to falling, or from falling to rising
            last_pick = k;
            falling_at_last_pick = falling_now;
        elseif days_since_last_pick >= repick_interval
            push!(day, k);
            push!(reason, "scheduled");
            last_pick = k;
            falling_at_last_pick = falling_now;
        end
    end

    # checks -
    @assert day[1] == 1 "the first day must be a pick day"
    @assert length(day) == length(reason) "one reason per pick day"
    @assert issorted(day) "the pick days must be in increasing order"

    # return -
    return (day = day, reason = reason);
end

"""
    sixty_forty_wealth(spy::Vector{Float64}, tlt::Vector{Float64}, dates::Vector{Date}; W0::Float64,
        half_spread::Float64)::Vector{Float64}

The wealth of the practicum's 60/40 benchmark at each close: 60% of the wealth in SPY and 40% in TLT. The mix starts
with `W0` in cash and buys at the first close. It trades back to its weights at the close of the first trading day of
each month. Each trade pays the half-spread on its value, so the wealth after the trades is
`W′ = W − half_spread × Σ |target − value|`, where the target of a ticker is its share of `W′`.

### Arguments
- `spy::Vector{Float64}`: the closing price of SPY on each day of `dates` (USD/share).
- `tlt::Vector{Float64}`: the closing price of TLT on each day of `dates` (USD/share).
- `dates::Vector{Date}`: the trading days, oldest first.
- `W0::Float64`: the starting wealth (USD).
- `half_spread::Float64`: the half bid-ask spread, as a fraction of the value of each trade.

### Returns
- `Vector{Float64}`: the wealth of the mix at each close (USD).

Throws `ArgumentError` when `spy`, `tlt`, and `dates` have different lengths.

### Example
```julia
W_6040 = sixty_forty_wealth(spy_closes[:, 1], tlt_closes[:, 1], synthetic_dates; W0 = 100000.0, half_spread = 0.0005);
W_6040[end] # the wealth of the mix on the last day of synthetic market 1 (USD)
```
"""
function sixty_forty_wealth(spy::Vector{Float64}, tlt::Vector{Float64}, dates::Vector{Date}; W0::Float64,
        half_spread::Float64)::Vector{Float64}

    # check the inputs -
    number_of_days = length(dates);
    if length(spy) != number_of_days || length(tlt) != number_of_days
        throw(ArgumentError("spy, tlt, and dates must have one entry per trading day"));
    end

    # initialize: the weights, the shares of SPY and TLT, and the cash (USD) -
    weights = [0.6, 0.4]; # the share of the wealth in SPY and in TLT
    shares = [0.0, 0.0]; # the shares of SPY and of TLT that the mix holds
    cash = W0;
    wealth = zeros(number_of_days);

    for t ∈ 1:number_of_days
        prices = [spy[t], tlt[t]]; # today's closes (USD/share)

        # the value of each holding at today's close, and the wealth (USD) -
        values = [shares[1] * prices[1], shares[2] * prices[2]];
        W = cash + values[1] + values[2];

        # the mix trades on the first day and on the first trading day of each month -
        rebalance = false;
        if t == 1
            rebalance = true;
        elseif month(dates[t]) != month(dates[t - 1])
            rebalance = true;
        end

        if rebalance == true
            # the wealth after the half-spread of every trade. The cost depends on the wealth after the trades, so
            # each pass uses the wealth of the pass before -
            W_after = W;
            for pass ∈ 1:10
                cost = 0.0;
                for j ∈ 1:2
                    cost = cost + half_spread * abs(weights[j] * W_after - values[j]);
                end
                W_after = W - cost;
            end

            # buy the target of each ticker, which leaves no cash -
            for j ∈ 1:2
                shares[j] = weights[j] * W_after / prices[j];
            end
            cash = 0.0;
        end

        # the wealth at today's close (USD) -
        wealth[t] = cash + shares[1] * prices[1] + shares[2] * prices[2];
    end

    # checks -
    @assert all(isfinite, wealth) "the wealth must be a number on every day"

    # return -
    return wealth;
end

"""
    npv_series(W::Vector{Float64}, g_f::Vector{Float64}; W0::Float64, Δt::Float64)::Vector{Float64}

The net present value (NPV) of a wealth path on each trading day. The NPV on day `t` discounts the wealth on that day
at the Treasury bill rate and subtracts the starting wealth `W0`. A positive NPV on day `t` means the strategy has
more wealth than the same investment in Treasury bills.

### Arguments
- `W::Vector{Float64}`: the wealth at each close (USD).
- `g_f::Vector{Float64}`: the Treasury bill rate on each of the same days (1/yr).
- `W0::Float64`: the starting wealth (USD).
- `Δt::Float64`: the length of one trading day (yr).

### Returns
- `Vector{Float64}`: the NPV at each close (USD). The last entry is the NPV of the saved backtests.

Throws `ArgumentError` when `W` and `g_f` have different lengths.

### Example
```julia
npv = npv_series(backtest_fixed.result.equity, md.g_f[ctx_fixed.rows]; W0 = 100000.0, Δt = 1 / 252);
npv[end] # the NPV on the last day of the backtest (USD)
```
"""
function npv_series(W::Vector{Float64}, g_f::Vector{Float64}; W0::Float64, Δt::Float64)::Vector{Float64}

    # check the inputs -
    number_of_days = length(W);
    if length(g_f) != number_of_days
        throw(ArgumentError("W and g_f must have one entry per trading day"));
    end

    # initialize -
    npv = zeros(number_of_days);
    discount = 0.0; # the Treasury bill growth since the first day (dimensionless)

    for t ∈ 1:number_of_days

        # the rate of the day before discounts the step into day t -
        if t > 1
            discount = discount + g_f[t - 1] * Δt;
        end

        # the NPV at today's close (USD) -
        npv[t] = W[t] * exp(-discount) - W0;
    end

    # checks -
    @assert all(isfinite, npv) "the NPV must be a number on every day"

    # return -
    return npv;
end

"""
    pick_basket(screen::MPC.AbstractScreen, md::MPC.MyMarketData, t::Int, γ_t::Vector{Float64}; N::Int,
        seed::Int)::Vector{Int}

The basket that a picking rule on the strategy menu picks after the close of row `t`. The rule's `screen` comes from
the `picking_menu(...)` list, for example `find_rule(picking_menu(settings), "gamma by sector").screen`.

### Arguments
- `screen::MPC.AbstractScreen`: the picking rule.
- `md::MPC.MyMarketData`: the market data.
- `t::Int`: the row of the pick day in `md`.
- `γ_t::Vector{Float64}`: the preference weight of every ticker on the pick day, in the order of `md.tickers`
  (dimensionless).
- `N::Int`: the number of tickers picked in each sector by the two sector rules (count).
- `seed::Int`: the seed of the random draws of the random rules.

### Returns
- `Vector{Int}`: the positions of the basket's tickers in `md.tickers`, in increasing order.

### Example
```julia
picking = find_rule(picking_menu(settings), "gamma by sector");
basket = pick_basket(picking.screen, md, sim.rows[1], γ_updated[1, :]; N = 3, seed = 5660);
md.tickers[basket] # the tickers of the basket
```
"""
function pick_basket(screen::MPC.AbstractScreen, md::MPC.MyMarketData, t::Int, γ_t::Vector{Float64}; N::Int,
    seed::Int)::Vector{Int}

    # the picking rules on the menu do not use the engine's matrix of past growth rates, so we pass an empty one -
    no_growth = zeros(0, 0);
    basket = MPC.pick(screen, md, t; X = no_growth, γ_t = γ_t, N = N, seed = seed);

    # checks -
    @assert length(basket) > 0 "the basket must hold at least one ticker"
    @assert issorted(basket) && allunique(basket) "the positions must be in increasing order, with no repeats"

    # return -
    return basket;
end

"""
    basket_wealth(open::Matrix{Float64}, close::Matrix{Float64}, rows::AbstractVector{Int}, pick_days::Vector{Int},
        baskets::Vector{Vector{Int}}, weights::Vector{Vector{Float64}}; W0::Float64)::Vector{Float64}

The wealth of a basket strategy on each run day. On each pick day, a new basket and its weights are chosen after the
close. At the next open, the old basket is sold and the new basket is bought: the ticker in column `baskets[k][i]`
gets the share `weights[k][i]` of the wealth. Any wealth left over stays in cash, which earns nothing. The wealth
starts in cash, and the trades pay no trading costs.

### Arguments
- `open::Matrix{Float64}`: the opening prices (days × tickers, USD/share).
- `close::Matrix{Float64}`: the closing prices (days × tickers, USD/share).
- `rows::AbstractVector{Int}`: the row of each run day in `open` and `close`, for example `sim.rows`.
- `pick_days::Vector{Int}`: the position of each pick day among the run days, in increasing order.
- `baskets::Vector{Vector{Int}}`: the columns of the tickers picked on each pick day.
- `weights::Vector{Vector{Float64}}`: the share of the wealth in each ticker of each basket, in the order of
  `baskets` (dimensionless). Each share is at least `0`, and the shares of one basket add to at most `1`.
- `W0::Float64`: the starting wealth (USD).

### Returns
- `Vector{Float64}`: the wealth at the close of each run day (USD).

Throws `ArgumentError` when `pick_days`, `baskets`, and `weights` have different lengths, or when a basket and its
weights have different lengths.

### Example
```julia
weights = Vector{Float64}[];
for k ∈ 1:nrow(picks_updated)
    basket = picks_updated.basket[k];
    push!(weights, fill(1.0 / length(basket), length(basket))); # the same share in each ticker
end
W = basket_wealth(md.open, md.close, sim.rows, picks_updated.day, picks_updated.basket, weights; W0 = 100000.0);
W[end] # the wealth on the last run day (USD)
```
"""
function basket_wealth(open::Matrix{Float64}, close::Matrix{Float64}, rows::AbstractVector{Int}, pick_days::Vector{Int},
    baskets::Vector{Vector{Int}}, weights::Vector{Vector{Float64}}; W0::Float64)::Vector{Float64}

    # check the inputs -
    if length(pick_days) != length(baskets) || length(baskets) != length(weights)
        throw(ArgumentError("pick_days, baskets, and weights must have one entry per pick day"));
    end
    for k ∈ 1:length(baskets)
        if length(baskets[k]) != length(weights[k])
            throw(ArgumentError("each basket must have one weight per ticker"));
        end
    end

    # initialize -
    number_of_days = length(rows);
    number_of_tickers = size(close, 2);
    W = zeros(number_of_days); # the wealth at each close (USD)
    shares = zeros(number_of_tickers); # the shares held of each ticker (count)
    cash = W0; # the cash held (USD)
    next_pick = 1; # the next pick day to look for
    pending = 0; # the pick whose basket is bought at the next open (0 means none)

    for s ∈ 1:number_of_days
        t = rows[s]; # the row of run day s

        # buy the pending basket at today's open, with its weights -
        if pending > 0
            value = cash; # the wealth at today's open (USD)
            for j ∈ 1:number_of_tickers
                value = value + shares[j] * open[t, j];
            end
            for j ∈ 1:number_of_tickers
                shares[j] = 0.0;
            end
            basket = baskets[pending];
            w = weights[pending];
            invested = 0.0; # the wealth put in the basket (USD)
            for i ∈ 1:length(basket)
                j = basket[i];
                shares[j] = w[i] * value / open[t, j];
                invested = invested + w[i] * value;
            end
            cash = value - invested;
            pending = 0;
        end

        # the wealth at today's close (USD) -
        W[s] = cash;
        for j ∈ 1:number_of_tickers
            W[s] = W[s] + shares[j] * close[t, j];
        end

        # a basket picked after today's close is bought at the next open -
        if next_pick <= length(pick_days) && pick_days[next_pick] == s
            pending = next_pick;
            next_pick = next_pick + 1;
        end
    end

    # checks -
    @assert all(isfinite, W) "the wealth must be a number on every run day"
    @assert cash >= -1e-6 "the weights of a basket must add to at most 1"

    # return -
    return W;
end

"""
    basket_weights(weighting::String, γ::Vector{Float64}, prices::Vector{Float64}; eta::Float64,
        baseline::Float64)::Vector{Float64}

The weights of one basket from a weighting rule on the strategy menu, without the trading engine's limits. The rule
must be one that needs only the preference weights and the prices of the basket's tickers: `"equal weight"`,
`"Cobb-Douglas"`, `"CES on shares"`, `"CES on weights"`, or `"Stone-Geary"`. Each rule's function is in its file in
`strategies/weighting`.

### Arguments
- `weighting::String`: the name of the weighting rule on the menu.
- `γ::Vector{Float64}`: the preference weight of each ticker in the basket (dimensionless).
- `prices::Vector{Float64}`: the price of each ticker in the basket on the pick day (USD/share).
- `eta::Float64`: the parameter of the two CES rules (dimensionless), for example `settings.ces_eta`.
- `baseline::Float64`: the baseline weight of the Stone-Geary rule (share of the wealth), for example
  `settings.sg_baseline`.

### Returns
- `Vector{Float64}`: the share of the wealth in each ticker, in the order of `γ` (dimensionless).

Throws `ArgumentError` when `weighting` is not one of the five rules, or when `γ` and `prices` have different lengths.

### Example
```julia
basket = picks_updated.basket[1];
t = sim.rows[picks_updated.day[1]]; # the row of the first pick day
w = basket_weights("Cobb-Douglas", γ_updated[picks_updated.day[1], basket], md.close[t, basket]; eta = 0.5,
    baseline = 0.01);
```
"""
function basket_weights(weighting::String, γ::Vector{Float64}, prices::Vector{Float64}; eta::Float64,
    baseline::Float64)::Vector{Float64}

    # check the inputs -
    if length(γ) != length(prices)
        throw(ArgumentError("γ and prices must have one entry per ticker"));
    end

    # the weights from the rule's function in strategies/weighting -
    weights = Float64[];
    if weighting == "equal weight"
        weights = weigh_equal(length(γ));
    elseif weighting == "Cobb-Douglas"
        weights = weigh_cobb_douglas(γ);
    elseif weighting == "CES on shares"
        weights = weigh_ces_shares(γ, prices; eta = eta);
    elseif weighting == "CES on weights"
        weights = weigh_ces_weights(γ; eta = eta);
    elseif weighting == "Stone-Geary"
        weights = weigh_stone_geary(γ; baseline = baseline);
    else
        throw(ArgumentError("basket_weights takes \"equal weight\", \"Cobb-Douglas\", \"CES on shares\", " *
            "\"CES on weights\", or \"Stone-Geary\", not \"$(weighting)\""));
    end

    # checks -
    @assert length(weights) == length(γ) "one weight per ticker"
    @assert all(weights .>= 0.0) && sum(weights) <= 1.0 + 1e-9 "each weight must be at least 0, and the weights must add to at most 1"

    # return -
    return weights;
end

"""
    date_ticks(dates::Vector{Date}; months::Int)::Tuple{Vector{Date}, Vector{String}}

The tick positions and labels of a plot with dates on the x-axis. A tick goes on the first date of a month in
`dates`, for January and for every `months`-th month after it. Each label names the month and the year, for example
"Apr 2025".

### Arguments
- `dates::Vector{Date}`: the dates on the x-axis, in order.
- `months::Int`: the number of months between two ticks, for example `1` for monthly ticks or `3` for quarterly
  ticks. It must divide 12, so that every year has ticks in the same months.

### Returns
- `Tuple{Vector{Date}, Vector{String}}`: the tick dates and their labels, in the form that the `xticks` option of a
  plot takes.

Throws `ArgumentError` when `dates` is empty, or when `months` is not 1, 2, 3, 4, 6, or 12.

### Example
```julia
ticks = date_ticks(backtest_fixed.result.dates; months = 3); # quarterly ticks
plot(backtest_fixed.result.dates, backtest_fixed.result.equity, xticks = ticks)
```
"""
function date_ticks(dates::Vector{Date}; months::Int)::Tuple{Vector{Date}, Vector{String}}

    # check the inputs -
    if length(dates) == 0
        throw(ArgumentError("dates must hold at least one date"));
    end
    if (months ∈ [1, 2, 3, 4, 6, 12]) == false
        throw(ArgumentError("months must be 1, 2, 3, 4, 6, or 12"));
    end

    # initialize -
    tick_dates = Date[];
    tick_labels = String[];

    for i ∈ 1:length(dates)

        # is this date the first date of its month in the list? -
        first_of_month = false;
        if i == 1
            first_of_month = true;
        elseif month(dates[i]) != month(dates[i - 1])
            first_of_month = true;
        end

        # keep it when its month gets a tick: January, and every `months`-th month after it -
        if first_of_month == true && mod(month(dates[i]) - 1, months) == 0
            push!(tick_dates, dates[i]);
            push!(tick_labels, Dates.format(dates[i], "u yyyy"));
        end
    end

    # checks -
    @assert length(tick_dates) == length(tick_labels) "each tick must have one label"

    # return -
    return (tick_dates, tick_labels);
end

"""
    five_gates(runs::DataFrame, comparison::Vector{Float64}; W0::Float64, sharpe_limit::Float64,
        drawdown_limit::Float64, failure_limit::Float64, cvar_limit::Float64, level::Float64)::DataFrame

Test a strategy with the five gates of the stress test, as the practicum does. A gate passes at its limit.

1. __Median Sharpe ratio:__ at least `sharpe_limit`. A `NaN` Sharpe ratio counts as the lowest one.
2. __Median largest drawdown:__ at most `drawdown_limit`.
3. __Failure rate:__ the share of markets with a negative NPV on the last day, at most `failure_limit`.
4. __Median wealth on the last day:__ at least the median of `comparison`.
5. __Conditional value at risk:__ the CVaR of the loss against Treasury bills at the level `level`, from
   `tail_losses`, as a share of `W0`, at most `cvar_limit`.

### Arguments
- `runs::DataFrame`: one row per synthetic market, with the strategy's `sharpe` (dimensionless), `max_drawdown`
  (fraction of the peak wealth), `terminal` (the wealth on the last day, USD), and `npv` (USD).
- `comparison::Vector{Float64}`: the comparison's wealth on the last day of each market (USD), in the order of `runs`.
- `W0::Float64`: the starting wealth (USD).
- `sharpe_limit::Float64`, `drawdown_limit::Float64`, `failure_limit::Float64`: the limits of the first three gates.
- `cvar_limit::Float64`: the limit of the fifth gate (fraction of `W0`).
- `level::Float64`: the level of the CVaR, between `0` and `1`.

### Returns
- `DataFrame`: one row per gate, with the columns `gate`, `value`, `limit`, and `passed`.

Throws `ArgumentError` when `runs` is empty or `comparison` does not have one entry per row of `runs`.

### Example
```julia
gates = five_gates(our_runs, W_6040_last; W0 = 100000.0, sharpe_limit = 0.3, drawdown_limit = 0.25,
    failure_limit = 0.10, cvar_limit = 0.20, level = 0.95);
all(gates.passed) # true when the strategy passes every gate
```
"""
function five_gates(runs::DataFrame, comparison::Vector{Float64}; W0::Float64, sharpe_limit::Float64,
        drawdown_limit::Float64, failure_limit::Float64, cvar_limit::Float64, level::Float64)::DataFrame

    # check the inputs -
    number_of_markets = nrow(runs);
    if number_of_markets == 0
        throw(ArgumentError("runs must have one row per synthetic market"));
    end
    if length(comparison) != number_of_markets
        throw(ArgumentError("comparison must have one entry per row of runs"));
    end

    # gate 1: the median Sharpe ratio. A NaN Sharpe ratio counts as the lowest one -
    sharpe = zeros(number_of_markets);
    for k ∈ 1:number_of_markets
        sharpe[k] = runs.sharpe[k];
        if isnan(sharpe[k]) == true
            sharpe[k] = -Inf;
        end
    end
    median_sharpe = median(sharpe);

    # gate 2: the median of the largest drawdowns (fraction of the peak wealth) -
    median_drawdown = median(runs.max_drawdown);

    # gate 3: the share of markets with a negative NPV on the last day -
    failures = 0;
    for k ∈ 1:number_of_markets
        if runs.npv[k] < 0.0
            failures = failures + 1;
        end
    end
    failure_rate = failures / number_of_markets;

    # gate 4: the median wealth on the last day, and that of the comparison (USD) -
    median_terminal = median(runs.terminal);
    comparison_median = median(comparison);

    # gate 5: the CVaR of the loss against Treasury bills, as a share of W0 -
    tail = tail_losses(runs.npv; level = level);
    cvar_share = tail.CVaR / W0;

    # the table of the five gates -
    gates = DataFrame(gate = String[], value = Float64[], limit = Float64[], passed = Bool[]);
    push!(gates, ("median Sharpe ratio", median_sharpe, sharpe_limit, median_sharpe >= sharpe_limit));
    push!(gates, ("median largest drawdown", median_drawdown, drawdown_limit, median_drawdown <= drawdown_limit));
    push!(gates, ("failure rate", failure_rate, failure_limit, failure_rate <= failure_limit));
    push!(gates, ("median wealth on the last day (USD)", median_terminal, comparison_median,
        median_terminal >= comparison_median));
    push!(gates, ("CVaR of the loss (share of W0)", cvar_share, cvar_limit, cvar_share <= cvar_limit));

    # return -
    return gates;
end

"""
    tail_losses(npv::Vector{Float64}; level::Float64)::NamedTuple

The value at risk (VaR) and the conditional value at risk (CVaR) of a strategy's loss over the synthetic markets.
The loss on market `p` is `-npv[p]`: how far the strategy ends below the same investment in Treasury bills.
A negative loss is a gain over Treasury bills.

- __VaR:__ the `level` quantile of the losses. Only a share `1 - level` of the markets lose more.
- __CVaR:__ the average loss on the markets whose loss is at least the VaR.

### Arguments
- `npv::Vector{Float64}`: the strategy's net present value on the last day of each market (USD).
- `level::Float64`: the level of both numbers, between `0` and `1`, for example `0.95`.

### Returns
- `NamedTuple`: the `VaR` and the `CVaR` of the loss (USD).

Throws `ArgumentError` when `npv` is empty or `level` is not between `0` and `1`.

### Example
```julia
tail = tail_losses(our_runs.npv; level = 0.95);
tail.CVaR # the average loss on the worst 5% of the markets (USD)
```
"""
function tail_losses(npv::Vector{Float64}; level::Float64)::NamedTuple

    # check the inputs -
    number_of_markets = length(npv);
    if number_of_markets == 0
        throw(ArgumentError("npv must have one entry per synthetic market"));
    end
    if level <= 0.0 || level >= 1.0
        throw(ArgumentError("level must be between 0 and 1"));
    end

    # the loss on each market: minus the net present value on the last day (USD) -
    losses = zeros(number_of_markets);
    for p ∈ 1:number_of_markets
        losses[p] = -npv[p];
    end

    # the VaR: the level quantile of the losses (USD) -
    VaR = quantile(losses, level);

    # the CVaR: the average loss on the markets whose loss is at least the VaR (USD) -
    total_loss = 0.0;
    number_in_tail = 0;
    for p ∈ 1:number_of_markets
        if losses[p] >= VaR
            total_loss = total_loss + losses[p];
            number_in_tail = number_in_tail + 1;
        end
    end
    CVaR = total_loss / number_in_tail;

    # return -
    return (VaR = VaR, CVaR = CVaR);
end

"""
    find_runs(stress_runs::DataFrame; picking::String, weighting::String, hedge::Bool, estimates::String,
        seed::Int)::DataFrame

The saved stress-test runs of one strategy, one row for each synthetic market, in the order of the markets.

### Arguments
- `stress_runs::DataFrame`: the saved runs, one row for each strategy and market, with the columns `picking`,
  `weighting`, `hedge`, `estimates`, `seed`, and `path_id` (the market's number).
- `picking::String`: the name of the picking rule on the menu.
- `weighting::String`: the name of the weighting rule on the menu.
- `hedge::Bool`: `true` for the runs with the market hedge on, and `false` for the runs without it.
- `estimates::String`: `"fixed"`, `"updated"`, or `"sector_factor"`.
- `seed::Int`: the seed of the strategy's random draws.

### Returns
- `DataFrame`: the rows of the strategy, sorted by `path_id`. It has no rows when the strategy was not saved, for
  example with a seed the stress test did not run.

### Example
```julia
our_runs = find_runs(stress_runs; picking = "gamma by sector", weighting = "Cobb-Douglas", hedge = false,
    estimates = "fixed", seed = 5660);
our_runs.terminal # the wealth on the last day of each market (USD)
```
"""
function find_runs(stress_runs::DataFrame; picking::String, weighting::String, hedge::Bool, estimates::String,
        seed::Int)::DataFrame

    # initialize -
    runs = DataFrame();

    # keep the rows of our strategy -
    for i ∈ 1:nrow(stress_runs)
        if stress_runs.picking[i] == picking && stress_runs.weighting[i] == weighting &&
                stress_runs.hedge[i] == hedge && stress_runs.estimates[i] == estimates && stress_runs.seed[i] == seed
            push!(runs, stress_runs[i, :]);
        end
    end

    # sort the rows in the order of the markets -
    if nrow(runs) > 0
        sort!(runs, :path_id);
    end

    # return -
    return runs;
end
