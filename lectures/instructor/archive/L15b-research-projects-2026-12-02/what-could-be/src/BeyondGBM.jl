# Growth-rate models of the beyond-GBM example: jump GBM, GARCH, and Heston, and the two checks that compare each
# model with the data (the histogram against the Normal, and the autocorrelation of the absolute growth rate).
# Every model setting is an argument, so the notebook's Constants cell sets all of them.

"""
    growth_rates(S::Vector{Float64}; Δt::Float64)::Vector{Float64}

Compute the growth rate of each trading day from a series of closing prices. The growth rate over the day from
`t` to `t + Δt` is:

    g = (1/Δt) ln(S(t + Δt) / S(t))

### Arguments
- `S::Vector{Float64}`: the closing prices, one per trading day, oldest first (USD/share).
- `Δt::Float64`: the length of one trading day (yr), for example `1/252`.

### Returns
- `Vector{Float64}`: the growth rates (1/yr). There is one growth rate fewer than there are prices.

### Example
```julia
g = growth_rates([100.0, 110.0]; Δt = 1/252); # [252 ln(1.1)], about [24.02] per year
```
"""
function growth_rates(S::Vector{Float64}; Δt::Float64)::Vector{Float64}

    # initialize: one growth rate for each pair of consecutive prices -
    number_of_days = max(length(S) - 1, 0); # max(...) keeps a single price from crashing before the checks
    g = zeros(number_of_days);

    # compute the growth rate of each day -
    for t ∈ 1:number_of_days
        g[t] = (1 / Δt) * log(S[t + 1] / S[t]); # (1/yr)
    end

    # checks -
    @assert length(S) >= 2 "we need at least two prices to compute a growth rate"
    @assert Δt > 0.0 "the time step Δt must be positive"

    # return -
    return g;
end

"""
    abs_acf(g::Vector{Float64}; lags::Vector{Int})::Vector{Float64}

Compute the autocorrelation of the absolute growth rate `|g|` at each lag in `lags`. With `x_t = |g_t|` and its
mean `x̄`, the autocorrelation at lag `k` is:

    ρ(k) = R(k) / R(0),    R(k) = Σ_{t=1}^{n-k} (x_t - x̄)(x_{t+k} - x̄)

Positive values over many lags mean that large moves follow large moves, and small moves follow small moves
(volatility clustering). Under independent growth rates, about 95% of the values fall inside the band ±1.96/√n.

### Arguments
- `g::Vector{Float64}`: the growth rates (1/yr).
- `lags::Vector{Int}`: the lags (trading days), each between `0` and `length(g) - 1`.

### Returns
- `Vector{Float64}`: the autocorrelation at each lag (dimensionless, between -1 and 1).

### Example
```julia
ρ = abs_acf(g; lags = collect(1:252)); # one value per lag, out to one trading year
```
"""
function abs_acf(g::Vector{Float64}; lags::Vector{Int})::Vector{Float64}

    # initialize: the absolute growth rates and their mean (1/yr) -
    n = length(g);
    x = zeros(n);
    for t ∈ 1:n
        x[t] = abs(g[t]);
    end
    x̄ = mean(x);

    # the sum of squared deviations from the mean, R(0) -
    R₀ = 0.0;
    for t ∈ 1:n
        R₀ = R₀ + (x[t] - x̄)^2;
    end

    # the autocorrelation at each lag, ρ(k) = R(k)/R(0) -
    ρ = zeros(length(lags));
    for i ∈ 1:length(lags)
        k = lags[i]; # the lag (trading days)
        R = 0.0;
        for t ∈ 1:(n - k)
            R = R + (x[t] - x̄) * (x[t + k] - x̄);
        end
        ρ[i] = R / R₀;
    end

    # checks -
    @assert all(lags .>= 0) && all(lags .< n) "each lag must be between 0 and length(g) - 1"
    @assert R₀ > 0.0 "the absolute growth rates must vary"

    # return -
    return ρ;
end

"""
    fit_jump_gbm(g::Vector{Float64}; Δt::Float64, threshold::Float64)::NamedTuple{(:μ, :σ, :λ, :μ_J, :σ_J)}

Fit jump GBM to a series of daily growth rates. Jump GBM is GBM plus random jumps. The growth rate of day `t` is:

    g_t = (μ - σ²/2) + (σ/√Δt) Z_t + (1/Δt)(J_1 + ... + J_{N_t})

where `Z_t` is a standard Normal draw, the number of jumps `N_t` is a Poisson draw with mean `λ Δt`, and each jump
size `J_k` is a Normal draw with mean `μ_J` and standard deviation `σ_J`. A jump of size `J` multiplies the share
price by `exp(J)`.

The fit splits the days in two. A day is a jump day when its growth rate is more than `threshold` standard
deviations away from the mean growth rate, and every other day is an ordinary day:
1. The ordinary days give the GBM part, as in the GBM fit: `σ = √Δt std(g)` and `μ = mean(g) + σ²/2`.
2. The number of jump days per year gives the jump rate `λ`. The fit counts one jump on each jump day.
3. Each jump day gives one jump size: its growth rate minus the mean growth rate of the ordinary days, times `Δt`.
   The mean and the standard deviation of these sizes are `μ_J` and `σ_J`.

### Arguments
- `g::Vector{Float64}`: the daily growth rates (1/yr).
- `Δt::Float64`: the length of one trading day (yr), for example `1/252`.
- `threshold::Float64`: the number of standard deviations that makes a day a jump day, for example `3.0`.

### Returns
- `NamedTuple`: the fitted parameters. The `μ` field is the drift (1/yr), `σ` the volatility (1/√yr), `λ` the
  jump rate (jumps/yr), and `μ_J` and `σ_J` the mean and the standard deviation of the jump size (dimensionless).

### Example
```julia
jump_fit = fit_jump_gbm(g_data; Δt = 1/252, threshold = 3.0);
```
"""
function fit_jump_gbm(g::Vector{Float64}; Δt::Float64, threshold::Float64)::NamedTuple{(:μ, :σ, :λ, :μ_J, :σ_J)}

    # initialize: the mean and the standard deviation of all the growth rates (1/yr) -
    n = length(g);
    m = mean(g);
    s = std(g);

    # split the days into ordinary days and jump days -
    ordinary_days = Float64[]; # growth rates of the ordinary days (1/yr)
    jump_days = Float64[]; # growth rates of the jump days (1/yr)
    for t ∈ 1:n
        if abs(g[t] - m) > threshold * s
            push!(jump_days, g[t]);
        else
            push!(ordinary_days, g[t]);
        end
    end

    # the GBM part, from the ordinary days -
    μ_g = mean(ordinary_days); # the mean growth rate of an ordinary day (1/yr)
    σ = sqrt(Δt) * std(ordinary_days); # the volatility (1/√yr)
    μ = μ_g + σ^2 / 2; # the drift (1/yr)

    # the jump rate: the number of jump days per year (jumps/yr) -
    λ = length(jump_days) / (n * Δt);

    # the jump sizes: each jump day's growth rate, minus that of an average ordinary day, times Δt (dimensionless) -
    J = zeros(length(jump_days));
    for k ∈ 1:length(jump_days)
        J[k] = (jump_days[k] - μ_g) * Δt;
    end
    μ_J = mean(J); # the mean jump size (dimensionless)
    σ_J = std(J); # the standard deviation of the jump size (dimensionless)

    # checks -
    @assert threshold > 0.0 "the threshold must be positive"
    @assert length(jump_days) >= 2 "the fit needs at least two jump days: lower the threshold"
    @assert length(ordinary_days) >= 2 "the fit needs at least two ordinary days: raise the threshold"

    # return -
    return (μ = μ, σ = σ, λ = λ, μ_J = μ_J, σ_J = σ_J);
end

"""
    simulate_jump_gbm(params::NamedTuple; n_days::Int, Δt::Float64, seed::Int)::Vector{Float64}

Simulate the daily growth rates of jump GBM. Each day draws one standard Normal `Z_t`, a Poisson number of jumps
`N_t` with mean `λ Δt`, and a Normal size for each jump. The growth rate of the day is:

    g_t = (μ - σ²/2) + (σ/√Δt) Z_t + (1/Δt)(J_1 + ... + J_{N_t})

With `λ = 0`, there are no jumps and the growth rates are those of GBM.

### Arguments
- `params::NamedTuple`: the parameters, with the fields of `fit_jump_gbm(...)`: `μ` (1/yr), `σ` (1/√yr), `λ`
  (jumps/yr), `μ_J` and `σ_J` (dimensionless).
- `n_days::Int`: the number of trading days to simulate.
- `Δt::Float64`: the length of one trading day (yr), for example `1/252`.
- `seed::Int`: the seed of the random draws, so every run gives the same growth rates.

### Returns
- `Vector{Float64}`: the simulated growth rates, one per day (1/yr).

### Example
```julia
g_jump = simulate_jump_gbm(jump_fit; n_days = length(g_data), Δt = 1/252, seed = 5660);
```
"""
function simulate_jump_gbm(params::NamedTuple; n_days::Int, Δt::Float64, seed::Int)::Vector{Float64}

    # initialize: the seed, the distribution of the number of jumps on a day, and of the size of one jump -
    Random.seed!(seed);
    number_of_jumps = Poisson(params.λ * Δt); # the mean number of jumps on one day is λ Δt
    jump_size = Normal(params.μ_J, params.σ_J); # the size of one jump (dimensionless)
    g = zeros(n_days);

    # simulate each day: the GBM part, plus the sum of the day's jumps -
    for t ∈ 1:n_days
        Z = randn(); # a standard Normal draw
        N = rand(number_of_jumps); # the number of jumps on day t
        total_jump = 0.0; # the sum of the jump sizes on day t (dimensionless)
        for k ∈ 1:N
            total_jump = total_jump + rand(jump_size);
        end
        g[t] = (params.μ - params.σ^2 / 2) + (params.σ / sqrt(Δt)) * Z + total_jump / Δt; # (1/yr)
    end

    # checks -
    @assert all(isfinite, g) "every simulated growth rate must be a number"

    # return -
    return g;
end

"""
    fit_garch(g::Vector{Float64}; Δt::Float64)::NamedTuple{(:ω, :a, :b)}

Fit a GARCH(1,1) model to a series of daily growth rates by maximum likelihood. In GARCH, today's variance depends
on yesterday's growth rate and yesterday's variance. With the deviation `e_t = g_t - ḡ` of each growth rate from
the mean growth rate `ḡ`, the model is:

    e_t = (σ_t/√Δt) Z_t,    σ²_t = ω + a Δt e²_{t-1} + b σ²_{t-1}

where `Z_t` is a standard Normal draw and `σ²_t` is the variance of day `t`, in the units of the GBM variance σ².
With `a = b = 0`, the variance is the constant `ω`, as in GBM. The long-run variance is `ω/(1 - a - b)`.

The fit chooses `ω`, `a`, and `b` to maximize the log-likelihood of the deviations, without its constant terms:

    ℓ = -(1/2) Σ_t [ln σ²_t + Δt e²_t / σ²_t]

subject to `ω ≥ 0`, `a ≥ 0`, `b ≥ 0`, and `a + b ≤ 1`. We build the problem with [JuMP](https://jump.dev/JuMP.jl/stable/)
and solve it with [MadNLP](https://github.com/MadNLP/MadNLP.jl). The variance of each day is a decision variable,
tied to the day before by the GARCH update.

The solver works in units of the sample variance `σ² = Δt var(e)`, so that every number in the problem is near 1,
which helps it converge. It uses the scaled squared deviations `z²_t = Δt e²_t/σ²` and the scaled variances
`u_t = σ²_t/σ²`, with the same weights `a` and `b`:

    u_t = w + a z²_{t-1} + b u_{t-1},    ℓ = -(1/2) Σ_t [ln u_t + z²_t / u_t] + constant

and returns `ω = σ² w`. The first day starts at `u_1 = 1`, the sample variance. The solver starts from GBM:
`a = b = 0`, and `u_t = 1` on every day.

### Arguments
- `g::Vector{Float64}`: the daily growth rates (1/yr).
- `Δt::Float64`: the length of one trading day (yr), for example `1/252`.

### Returns
- `NamedTuple`: the fitted parameters. The `ω` field is the constant part of the variance (1/yr), and `a` and `b`
  are the weights of yesterday's squared deviation and yesterday's variance (dimensionless).

### Example
```julia
garch_fit = fit_garch(g_data; Δt = 1/252);
```
"""
function fit_garch(g::Vector{Float64}; Δt::Float64)::NamedTuple{(:ω, :a, :b)}

    # initialize: the deviation of each growth rate from the mean (1/yr), and the sample variance in GBM units (1/yr) -
    n = length(g);
    ḡ = mean(g);
    e = zeros(n);
    for t ∈ 1:n
        e[t] = g[t] - ḡ;
    end
    σ²_sample = Δt * var(e); # the GBM variance, σ² = Δt var(g) (1/yr)

    # the scaled squared deviations z²_t = Δt e²_t / σ², which average about 1 (dimensionless) -
    z² = zeros(n);
    for t ∈ 1:n
        z²[t] = Δt * e[t]^2 / σ²_sample;
    end

    # the optimization problem, solved by MadNLP without printing its iterations -
    model = Model(MadNLP.Optimizer);
    set_silent(model);

    # the decision variables: w = ω/σ², a, b, and the scaled variance u_t of each day, starting from GBM (a = b = 0) -
    @variable(model, w >= 0, start = 1.0);
    @variable(model, a >= 0, start = 0.0);
    @variable(model, b >= 0, start = 0.0);
    @variable(model, u[1:n] >= 0, start = 1.0);

    # the constraints: a + b ≤ 1, the first day at the sample variance, and the GARCH update of every later day -
    @constraint(model, a + b <= 1);
    @constraint(model, u[1] == 1.0);
    for t ∈ 2:n
        @NLconstraint(model, u[t] == w + a * z²[t - 1] + b * u[t - 1]);
    end

    # the objective: the log-likelihood of the deviations, without its constant terms. Inside the JuMP macro,
    # sum(... for t in 1:n) adds up one term for each day -
    @NLobjective(model, Max, sum(-0.5 * (log(u[t]) + z²[t] / u[t]) for t in 1:n));

    # solve, and get the fitted parameters, with ω back in the units of the GBM variance -
    optimize!(model);
    ω̂ = σ²_sample * value(w); # (1/yr)
    â = value(a); # (dimensionless)
    b̂ = value(b); # (dimensionless)

    # checks -
    @assert is_solved_and_feasible(model) "the GARCH fit did not converge"
    @assert â >= 0.0 && b̂ >= 0.0 && â + b̂ < 1.0 "the fitted GARCH weights must have a ≥ 0, b ≥ 0, and a + b < 1"

    # return -
    return (ω = ω̂, a = â, b = b̂);
end

"""
    simulate_garch(params::NamedTuple; n_days::Int, Δt::Float64, seed::Int)::Vector{Float64}

Simulate the daily growth rates of a GARCH(1,1) model, around a mean growth rate of zero. The first day starts at
the long-run variance `ω/(1 - a - b)`. Each day draws one standard Normal `Z_t`, then updates the variance of the
next day from today's growth rate:

    g_t = (σ_t/√Δt) Z_t,    σ²_{t+1} = ω + a Δt g²_t + b σ²_t

To compare with data, add the mean growth rate of the data to each simulated growth rate.

### Arguments
- `params::NamedTuple`: the parameters, with the fields of `fit_garch(...)`: `ω` (1/yr), `a` and `b`
  (dimensionless, with `a + b < 1`).
- `n_days::Int`: the number of trading days to simulate.
- `Δt::Float64`: the length of one trading day (yr), for example `1/252`.
- `seed::Int`: the seed of the random draws, so every run gives the same growth rates.

### Returns
- `Vector{Float64}`: the simulated growth rates, one per day, around a mean of zero (1/yr).

### Example
```julia
g_garch = mean(g_data) .+ simulate_garch(garch_fit; n_days = length(g_data), Δt = 1/252, seed = 5660);
```
"""
function simulate_garch(params::NamedTuple; n_days::Int, Δt::Float64, seed::Int)::Vector{Float64}

    # initialize: the seed, and the variance of the first day, the long-run variance (1/yr) -
    Random.seed!(seed);
    σ² = params.ω / (1 - params.a - params.b);
    g = zeros(n_days);

    # simulate each day, then update the variance of the next day -
    for t ∈ 1:n_days
        Z = randn(); # a standard Normal draw
        g[t] = sqrt(σ² / Δt) * Z; # (1/yr)
        σ² = params.ω + params.a * Δt * g[t]^2 + params.b * σ²; # the variance of the next day (1/yr)
    end

    # checks -
    @assert params.a >= 0.0 && params.b >= 0.0 && params.a + params.b < 1.0 "GARCH needs a ≥ 0, b ≥ 0, and a + b < 1"
    @assert all(isfinite, g) "every simulated growth rate must be a number"

    # return -
    return g;
end

"""
    struct MyConstantParameter <: Function

A parameter of the Heston model that has the same value for every share price and time. The `solve(...)` function
of the course package calls each parameter of a `MyHestonModel` as a function of the share price `S` and the
time `t`, for example `model.κ(S, t)`. A `MyConstantParameter` holds one value, and calling it with any `S` and `t`
returns that value. The course package uses the same pattern, a type that can be called like a function, for its
probability measures and compounding models.

### Fields
- `value::Float64`: the value of the parameter, in the units of that parameter.

### Example
```julia
κ = MyConstantParameter(4.0); # how fast the variance returns to its long-run level (1/yr)
κ(450.0, 0.5) # returns 4.0 for any share price and time
```
"""
struct MyConstantParameter <: Function
    value::Float64
end

"""
    (parameter::MyConstantParameter)(S::Float64, t::Float64)::Float64

Return the value of a constant parameter. The share price `S` (USD/share) and the time `t` (yr) are the arguments
that the course package's `solve(...)` function passes, and a constant parameter does not use them.

### Arguments
- `S::Float64`: the share price (USD/share).
- `t::Float64`: the time (yr).

### Returns
- `Float64`: the value of the parameter.
"""
function (parameter::MyConstantParameter)(S::Float64, t::Float64)::Float64
    return parameter.value;
end

"""
    heston_growth_rates(model::MyHestonModel, S₀::Float64, v₀::Float64; n_days::Int, Δt::Float64,
        seed::Int)::Vector{Float64}

Simulate one share price path of the Heston model with the course package's `solve(...)` function, and return its
daily growth rates. In the Heston model, the variance `v` follows its own random, mean-reverting path:

    dS = μ S dt + √v S dW_S,    dv = κ (θ - v) dt + ξ √v dW_v

where the noises `dW_S` and `dW_v` have the correlation matrix `model.Σ`. The `solve(...)` function steps both
equations forward by `Δt` with the Euler–Maruyama method.

### Arguments
- `model::MyHestonModel`: the Heston model, built with `build(MyHestonModel, ...)` and `MyConstantParameter` values.
- `S₀::Float64`: the share price on the first day (USD/share).
- `v₀::Float64`: the variance on the first day (1/yr).
- `n_days::Int`: the number of trading days to simulate.
- `Δt::Float64`: the length of one trading day (yr), for example `1/252`.
- `seed::Int`: the seed of the random draws, so every run gives the same growth rates.

### Returns
- `Vector{Float64}`: the simulated growth rates, one per day (1/yr).

### Example
```julia
g = heston_growth_rates(heston_model, S₀, v₀; n_days = length(g_data), Δt = 1/252, seed = 5661);
```
"""
function heston_growth_rates(model::MyHestonModel, S₀::Float64, v₀::Float64; n_days::Int, Δt::Float64,
    seed::Int)::Vector{Float64}

    # initialize: the seed (solve(...) draws from Julia's global random numbers), and the time span (yr) -
    Random.seed!(seed);
    tspan = (start = 0.0, stop = n_days * Δt, step = Δt);

    # simulate one path: X holds the share price (USD/share), and V the variance (1/yr), one row per day -
    (T, X, V) = solve(model, tspan, [S₀, v₀]; N = 1);

    # the growth rate of each day of the path -
    number_of_days = min(n_days, size(X, 1) - 1); # the path has one more price than growth rates
    g = zeros(number_of_days);
    for t ∈ 1:number_of_days
        g[t] = (1 / Δt) * log(X[t + 1, 1] / X[t, 1]); # (1/yr)
    end

    # checks -
    @assert number_of_days == n_days "the path must have one price more than the number of days"
    @assert all(isfinite, g) "every simulated growth rate must be a number"

    # return -
    return g;
end

"""
    path_kurtosis(G::Matrix{Float64})::Vector{Float64}

Compute the excess kurtosis of each simulated path, with the `kurtosis(...)` function of StatsBase. The excess
kurtosis is 0 for a Normal distribution, and it is larger for heavier tails.

### Arguments
- `G::Matrix{Float64}`: the simulated growth rates (1/yr), one row per day and one column per path.

### Returns
- `Vector{Float64}`: the excess kurtosis of each path (dimensionless).

### Example
```julia
k = path_kurtosis(G_jump);
median(k) # the median excess kurtosis over the paths
```
"""
function path_kurtosis(G::Matrix{Float64})::Vector{Float64}

    # initialize -
    number_of_paths = size(G, 2);
    k = zeros(number_of_paths);

    # the excess kurtosis of each path -
    for p ∈ 1:number_of_paths
        k[p] = kurtosis(G[:, p]);
    end

    # checks -
    @assert number_of_paths >= 1 "there must be at least one path"

    # return -
    return k;
end

"""
    representative_path(G::Matrix{Float64})::Int

Find the representative path: the path whose excess kurtosis is closest to the median excess kurtosis of all
the paths. One path can land far from the typical result by chance, and the representative path does not.

### Arguments
- `G::Matrix{Float64}`: the simulated growth rates (1/yr), one row per day and one column per path.

### Returns
- `Int`: the column of the representative path.

### Example
```julia
r = representative_path(G_jump);
g_representative = G_jump[:, r];
```
"""
function representative_path(G::Matrix{Float64})::Int

    # initialize: the excess kurtosis of each path, and its median -
    k = path_kurtosis(G);
    k_median = median(k);

    # find the path with the excess kurtosis closest to the median -
    r = 1;
    for p ∈ 2:length(k)
        if abs(k[p] - k_median) < abs(k[r] - k_median)
            r = p;
        end
    end

    # checks -
    @assert 1 <= r <= size(G, 2) "the representative path must be one of the columns"

    # return -
    return r;
end

"""
    mean_abs_acf(G::Matrix{Float64}; lags::Vector{Int})::Vector{Float64}

Compute the autocorrelation of the absolute growth rate `|g|` of each simulated path with `abs_acf(...)`, and
return the mean over the paths at each lag. The mean does not depend on the random draws of one path.

### Arguments
- `G::Matrix{Float64}`: the simulated growth rates (1/yr), one row per day and one column per path.
- `lags::Vector{Int}`: the lags (trading days), for example `collect(1:252)`.

### Returns
- `Vector{Float64}`: the mean autocorrelation over the paths, one value per lag (dimensionless).

### Example
```julia
ρ_jump = mean_abs_acf(G_jump; lags = collect(1:252));
```
"""
function mean_abs_acf(G::Matrix{Float64}; lags::Vector{Int})::Vector{Float64}

    # initialize -
    number_of_paths = size(G, 2);
    ρ_sum = zeros(length(lags));

    # add up the autocorrelation of |g| of each path -
    for p ∈ 1:number_of_paths
        ρ_path = abs_acf(G[:, p]; lags = lags);
        for j ∈ 1:length(lags)
            ρ_sum[j] = ρ_sum[j] + ρ_path[j];
        end
    end

    # the mean over the paths -
    ρ_mean = ρ_sum ./ number_of_paths;

    # checks -
    @assert number_of_paths >= 1 "there must be at least one path"

    # return -
    return ρ_mean;
end

"""
    plot_tails(g_data::Vector{Float64}, G_models::Vector{Matrix{Float64}}, model_labels::Vector{String},
        model_colors::Vector{Symbol}; data_label::String, bin_width::Float64)

Plot the histograms of the standardized growth rates `z = (g - mean(g))/std(g)` of the data and of the
representative path of each model, with the standard Normal density, on a log scale. The log scale shows the
tails, where the densities are small. The legend gives the excess kurtosis of the data and the median excess
kurtosis over the paths of each model. The excess kurtosis is 0 for a Normal.

### Arguments
- `g_data::Vector{Float64}`: the growth rates of the data (1/yr).
- `G_models::Vector{Matrix{Float64}}`: the simulated growth rates of each model (1/yr), one column per path.
- `model_labels::Vector{String}`: the legend label of each model.
- `model_colors::Vector{Symbol}`: the line color of each model, for example `:red`.
- `data_label::String`: the legend label of the data, for example the ticker.
- `bin_width::Float64`: the width of each histogram bin (standard deviations).

### Returns
- the figure, a `Plots.Plot`.

### Example
```julia
p = plot_tails(g_data, [G_jump], ["jump GBM"], [:red]; data_label = "SPY", bin_width = 0.25);
```
"""
function plot_tails(g_data::Vector{Float64}, G_models::Vector{Matrix{Float64}}, model_labels::Vector{String},
    model_colors::Vector{Symbol}; data_label::String, bin_width::Float64)

    # initialize: the standardized growth rates of the data, and of the representative path of each model,
    # with the median excess kurtosis over the paths of each model (dimensionless) -
    z_data = (g_data .- mean(g_data)) ./ std(g_data);
    z_models = Vector{Vector{Float64}}();
    k_models = zeros(length(G_models));
    for i ∈ 1:length(G_models)
        g = G_models[i][:, representative_path(G_models[i])];
        push!(z_models, (g .- mean(g)) ./ std(g));
        k_models[i] = median(path_kurtosis(G_models[i]));
    end

    # the bins: one set of edges, wide enough for the largest standardized growth rate of every series -
    z_max = maximum(abs.(z_data));
    for i ∈ 1:length(z_models)
        z_max = max(z_max, maximum(abs.(z_models[i])));
    end
    z_max = bin_width * ceil(z_max / bin_width); # round up to a whole number of bins
    edges = collect(-z_max:bin_width:z_max);

    # the y-axis: from half the density of one day in one bin, up to 10, which leaves room for the legend -
    lowest_density = 0.5 / (length(g_data) * bin_width);

    # display options used in this function -
    # bins: Set the bin edges of the histogram.
    # normalize: :pdf scales each histogram so its area is 1, like a density.
    # yscale: :log10 draws the y-axis on a base-10 log scale.
    # yticks: Set the tick values and their labels, written as plain decimals.
    # lw: Set the line width in points.
    # ls: Set the line style; :dash draws a dashed line.
    # c: Choose the series color.
    # bg: Set the plot background color.
    # background_color_outside: Set the background color outside the plotting grid.
    # framestyle: Use a box around the plotting area.
    # fg_legend: Set the legend foreground color; transparent removes its border.
    # size: Set the width and the height of the figure in pixels.
    p = stephist(z_data, bins = edges, normalize = :pdf, yscale = :log10, lw = 2.5, c = :navy,
        label = "$(data_label) (excess kurtosis $(round(kurtosis(g_data), digits = 1)))", bg = "gray95",
        background_color_outside = "white", framestyle = :box, fg_legend = :transparent, legend = :topright,
        ylims = (lowest_density, 10.0), xlims = (-z_max, z_max),
        yticks = ([0.001, 0.01, 0.1, 1.0], ["0.001", "0.01", "0.1", "1"]), size = (850, 430),
        left_margin = 3Plots.mm, bottom_margin = 4Plots.mm);
    for i ∈ 1:length(z_models)
        stephist!(p, z_models[i], bins = edges, normalize = :pdf, lw = 2.5, c = model_colors[i],
            label = "$(model_labels[i]) (median excess kurtosis $(round(k_models[i], digits = 1)))");
    end

    # the standard Normal density -
    z = collect(range(-z_max, z_max, length = 500));
    plot!(p, z, pdf.(Normal(0.0, 1.0), z), lw = 2, ls = :dash, c = :black, label = "standard Normal");
    xlabel!(p, "standardized growth rate z (standard deviations)");
    ylabel!(p, "density (log scale)");

    # checks -
    @assert length(model_labels) == length(G_models) && length(model_colors) == length(G_models) "one label and one color per model"
    @assert bin_width > 0.0 "the bin width must be positive"

    # return -
    return p;
end

"""
    plot_clustering(g_data::Vector{Float64}, G_models::Vector{Matrix{Float64}}, model_labels::Vector{String},
        model_colors::Vector{Symbol}; data_label::String, lags::Vector{Int})

Plot the autocorrelation of the absolute growth rate `|g|` of the data, as sticks, and the mean autocorrelation
over the paths of each model, as lines, with the 95% band `±1.96/√n` of independent growth rates. Values above
the band over many lags show volatility clustering.

### Arguments
- `g_data::Vector{Float64}`: the growth rates of the data (1/yr).
- `G_models::Vector{Matrix{Float64}}`: the simulated growth rates of each model (1/yr), one column per path, and
  as many days as the data.
- `model_labels::Vector{String}`: the legend label of each model.
- `model_colors::Vector{Symbol}`: the line color of each model, for example `:red`.
- `data_label::String`: the legend label of the data, for example the ticker.
- `lags::Vector{Int}`: the lags (trading days), for example `collect(1:252)`.

### Returns
- the figure, a `Plots.Plot`.

### Example
```julia
p = plot_clustering(g_data, [G_jump], ["jump GBM"], [:red]; data_label = "SPY", lags = collect(1:252));
```
"""
function plot_clustering(g_data::Vector{Float64}, G_models::Vector{Matrix{Float64}}, model_labels::Vector{String},
    model_colors::Vector{Symbol}; data_label::String, lags::Vector{Int})

    # initialize: the autocorrelation of |g| of the data, and the 95% band of independent growth rates -
    ρ_data = abs_acf(g_data; lags = lags);
    band = 1.96 / sqrt(length(g_data));

    # display options used in this function (see plot_tails(...) for the others) -
    # seriestype: :sticks draws one vertical line from zero to each value.
    p = plot(lags, ρ_data, seriestype = :sticks, lw = 2, c = :navy, label = "$(data_label)", bg = "gray95",
        background_color_outside = "white", framestyle = :box, fg_legend = :transparent, legend = :topright,
        size = (850, 390), left_margin = 3Plots.mm, bottom_margin = 4Plots.mm);

    # the mean autocorrelation of |g| over the paths of each model -
    for i ∈ 1:length(G_models)
        ρ_model = mean_abs_acf(G_models[i]; lags = lags);
        plot!(p, lags, ρ_model, lw = 2.5, c = model_colors[i], label = "$(model_labels[i]) (mean of the paths)");
    end

    # the 95% band -
    plot!(p, lags, band .* ones(length(lags)), lw = 1.5, ls = :dash, c = :black, label = "95% band");
    plot!(p, lags, -band .* ones(length(lags)), lw = 1.5, ls = :dash, c = :black, label = "");
    xlabel!(p, "lag (trading days)");
    ylabel!(p, "autocorrelation of |g|");

    # checks -
    @assert length(model_labels) == length(G_models) && length(model_colors) == length(G_models) "one label and one color per model"
    for i ∈ 1:length(G_models)
        @assert size(G_models[i], 1) == length(g_data) "each path must have as many days as the data, so the band fits both"
    end

    # return -
    return p;
end
