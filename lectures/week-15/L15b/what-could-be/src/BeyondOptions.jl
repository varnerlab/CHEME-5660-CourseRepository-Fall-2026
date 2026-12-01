# BeyondOptions.jl: helpers for the beyond-the-basic-options example (the profit of a calendar spread, the
# Garman–Kohlhagen premium of an FX option and its Monte Carlo check, and an option on a bond priced on the short-rate
# lattice). Loaded by Include.jl.

"""
    calendar_profit(S_grid::Vector{Float64}, near::MyAmericanCallContractModel, far::MyAmericanCallContractModel;
        r::Float64, σ::Float64, levels::Int)::Vector{Float64}

The profit of a calendar spread at the near expiration, at each share price on a grid. A calendar spread sells a near
call and buys a far call with the same strike. At the near expiration, the near call is worth its payoff, and the far
call still has `far.DTE - near.DTE` years to run. We value the far call on a CRR tree for that remaining time, so the
profit curves away from the strike instead of following the straight lines of the payoffs.

For each share price `S` on the grid, the profit is:

    P(S) = θ_far n_far (V_far(S) - 𝒟 𝒫_far) + θ_near n_near ((S - K)⁺ - 𝒟 𝒫_near)

where θ is the `sense` field of a contract (`1` long, `-1` short), n is its `copy` field, 𝒫 is its `premium` field,
V_far(S) is the far call's premium on the tree that starts at `S`, and 𝒟 = exp(r × near.DTE) grows each premium,
paid today, to the near expiration. For the usual calendar spread (one short near call and one long far call), the
profit is the far call's value, minus the near call's payoff, minus the net premium grown to the near expiration.

### Arguments
- `S_grid::Vector{Float64}`: the share prices at the near expiration (USD/share).
- `near::MyAmericanCallContractModel`: the near call. Its `K`, `premium` (USD/share), `DTE` (years), `sense`, and
  `copy` fields must be set.
- `far::MyAmericanCallContractModel`: the far call, with the same fields set and the same strike as the near call.
- `r::Float64`: the continuously compounded risk-free rate (1/yr). It is the drift of the tree, and it grows the
  premiums to the near expiration.
- `σ::Float64`: the volatility of the share price on the tree (1/sqrt(yr)), for example the far call's implied
  volatility.
- `levels::Int`: the number of levels of each CRR tree.

### Returns
- `Vector{Float64}`: the profit of the calendar spread at each share price on the grid (USD/share).

Throws `ArgumentError` when the far call does not expire after the near call, or when the two strikes differ.

### Example
```julia
P = calendar_profit(S_grid, near_call, far_call; r = gᵧ, σ = far_call.IV, levels = 160); # 5 levels for each of 32 days
P[1] # the profit when the share price at the near expiration is S_grid[1] (USD/share)
```
"""
function calendar_profit(S_grid::Vector{Float64}, near::MyAmericanCallContractModel, far::MyAmericanCallContractModel;
        r::Float64, σ::Float64, levels::Int)::Vector{Float64}

    # check the inputs -
    if far.DTE <= near.DTE
        throw(ArgumentError("the far call must expire after the near call"));
    end
    if far.K != near.K
        throw(ArgumentError("both calls of a calendar spread must have the same strike"));
    end

    # initialize -
    number_of_prices = length(S_grid);
    profit_values = zeros(number_of_prices); # the profit at each share price (USD/share)
    remaining_time = far.DTE - near.DTE; # time left on the far call at the near expiration (years)
    𝒟 = exp(r * near.DTE); # accumulation factor from today to the near expiration (dimensionless)
    signed_near = near.sense * near.copy; # θ × n of the near call: -1 for one short contract
    signed_far = far.sense * far.copy; # θ × n of the far call: 1 for one long contract

    # main loop: value the far call on a new tree at each share price on the grid -
    for i ∈ 1:number_of_prices

        S = S_grid[i]; # share price at the near expiration (USD/share)

        # build the tree for the far call's remaining time, then fill it with share prices that start at S -
        tree = build(MyAdjacencyBasedCRREquityPriceTree, (μ = r, T = remaining_time, σ = σ));
        tree = populate(tree, Sₒ = S, h = levels);

        # the far call's premium on the tree (USD/share). premium(...) rounds to 4 significant digits by default,
        # which puts small steps in the curve, so we keep 15 -
        V_far = premium(far, tree; sigdigits = 15);

        # the near call expires now, so it is worth its payoff (USD/share) -
        payoff_near = max(S - near.K, 0.0);

        # the profit of each leg, and of the spread (USD/share) -
        profit_far = signed_far * (V_far - 𝒟 * far.premium);
        profit_near = signed_near * (payoff_near - 𝒟 * near.premium);
        profit_values[i] = profit_far + profit_near;
    end

    # checks -
    @assert all(isfinite, profit_values) "the profit must be a number at every share price"

    # return -
    return profit_values;
end

"""
    garman_kohlhagen(S₀::Float64, K::Float64, T::Float64, σ::Float64, r_d::Float64, r_f::Float64;
        kind::Symbol)::Float64

The Garman–Kohlhagen premium of a European call or put on a foreign currency. The exchange rate `S₀` is the price of
one unit of the foreign currency in the domestic currency, for example USD per EUR. The formula is the BSM premium
with a second interest rate: the foreign rate `r_f` takes the place of a dividend yield, because a holder of the
foreign currency earns that rate.

The premiums are:

    call = S₀ exp(-r_f T) N(d₊) - K exp(-r_d T) N(d₋)
    put  = K exp(-r_d T) N(-d₋) - S₀ exp(-r_f T) N(-d₊)

where N is the standard normal cumulative distribution function and

    d₊ = (ln(S₀/K) + (r_d - r_f + σ²/2) T) / (σ √T),    d₋ = d₊ - σ √T

With `r_f = 0`, these are the BSM premiums of a European call and put.

### Arguments
- `S₀::Float64`: the exchange rate today (domestic currency per unit of foreign currency, e.g., USD per EUR).
- `K::Float64`: the strike (the same units as `S₀`).
- `T::Float64`: the time to expiration (years).
- `σ::Float64`: the volatility of the exchange rate (1/sqrt(yr)).
- `r_d::Float64`: the domestic risk-free rate, continuously compounded (1/yr).
- `r_f::Float64`: the foreign risk-free rate, continuously compounded (1/yr).
- `kind::Symbol`: `:call` or `:put`.

### Returns
- `Float64`: the premium (the units of `S₀`, e.g., USD per EUR of the contract's size).

Throws `ArgumentError` when `kind` is not `:call` or `:put`, or when `T` or `σ` is not positive.

### Example
```julia
𝒫_call = garman_kohlhagen(X₀, K_fx, T, σ_X, r_d, r_f; kind = :call); # X₀ is today's exchange rate (USD per EUR)
```
"""
function garman_kohlhagen(S₀::Float64, K::Float64, T::Float64, σ::Float64, r_d::Float64, r_f::Float64;
        kind::Symbol)::Float64

    # check the inputs -
    if (kind != :call) && (kind != :put)
        throw(ArgumentError("kind must be :call or :put"));
    end
    if (T <= 0.0) || (σ <= 0.0)
        throw(ArgumentError("the time to expiration T and the volatility σ must be positive"));
    end

    # initialize: the standard normal distribution -
    N = Normal(0.0, 1.0);

    # compute d₊ and d₋ (dimensionless) -
    d₊ = (log(S₀ / K) + (r_d - r_f + σ^2 / 2) * T) / (σ * sqrt(T));
    d₋ = d₊ - σ * sqrt(T);

    # the exchange rate discounted at the foreign rate, and the strike discounted at the domestic rate -
    S_discounted = S₀ * exp(-r_f * T);
    K_discounted = K * exp(-r_d * T);

    # the premium of the call or the put -
    value = 0.0;
    if kind == :call
        value = cdf(N, d₊) * S_discounted - cdf(N, d₋) * K_discounted;
    else
        value = cdf(N, -d₋) * K_discounted - cdf(N, -d₊) * S_discounted;
    end

    # checks -
    @assert isfinite(value) "the premium must be a number"

    # return -
    return value;
end

"""
    fx_option_mc(S₀::Float64, K::Float64, T::Float64, σ::Float64, r_d::Float64, r_f::Float64;
        kind::Symbol, n_paths::Int, seed::Int)::NamedTuple

The Monte Carlo price of a European call or put on a foreign currency, with its standard error. Under the risk-neutral
measure ℚ, the exchange rate follows geometric Brownian motion with drift `r_d - r_f`, the difference of the two rates.
We sample the exchange rate at expiration with the course GBM model, compute the payoff of each sample, and
discount the mean payoff to today at the domestic rate:

    price = exp(-r_d T) × mean(payoff),    se = exp(-r_d T) × std(payoff) / √n_paths

The function sets the global random seed to `seed`, so the same inputs give the same price.

### Arguments
- `S₀::Float64`: the exchange rate today (domestic currency per unit of foreign currency, e.g., USD per EUR).
- `K::Float64`: the strike (the same units as `S₀`).
- `T::Float64`: the time to expiration (years).
- `σ::Float64`: the volatility of the exchange rate (1/sqrt(yr)).
- `r_d::Float64`: the domestic risk-free rate, continuously compounded (1/yr).
- `r_f::Float64`: the foreign risk-free rate, continuously compounded (1/yr).
- `kind::Symbol`: `:call` or `:put`.
- `n_paths::Int`: the number of samples of the exchange rate at expiration.
- `seed::Int`: the seed of the random draws.

### Returns
- `NamedTuple` with two fields:
  - `price::Float64`: the Monte Carlo price (the units of `S₀`).
  - `se::Float64`: the standard error of the price (the units of `S₀`).

Throws `ArgumentError` when `kind` is not `:call` or `:put`, or when `n_paths < 2`.

### Example
```julia
mc = fx_option_mc(X₀, K_fx, T, σ_X, r_d, r_f; kind = :call, n_paths = number_of_paths, seed = my_seed);
mc.price # the Monte Carlo price (USD per EUR)
```
"""
function fx_option_mc(S₀::Float64, K::Float64, T::Float64, σ::Float64, r_d::Float64, r_f::Float64;
        kind::Symbol, n_paths::Int, seed::Int)::NamedTuple

    # check the inputs -
    if (kind != :call) && (kind != :put)
        throw(ArgumentError("kind must be :call or :put"));
    end
    if n_paths < 2
        throw(ArgumentError("n_paths must be at least 2, so that the standard error is defined"));
    end

    # initialize: under ℚ, the exchange rate follows GBM with drift r_d - r_f (1/yr) -
    Random.seed!(seed);
    model = build(MyGeometricBrownianMotionEquityModel, (μ = r_d - r_f, σ = σ));

    # sample the exchange rate at expiration (the units of S₀) -
    S_T = sample_endpoint(model, (T = T, Sₒ = S₀); number_of_paths = n_paths);

    # the payoff of each sample at expiration (the units of S₀) -
    payoffs = zeros(n_paths);
    for k ∈ 1:n_paths
        if kind == :call
            payoffs[k] = max(S_T[k] - K, 0.0); # buy one unit of the foreign currency at K
        else
            payoffs[k] = max(K - S_T[k], 0.0); # sell one unit of the foreign currency at K
        end
    end

    # discount the mean payoff to today at the domestic rate, and compute its standard error -
    discount_factor = exp(-r_d * T); # (dimensionless)
    price = discount_factor * mean(payoffs);
    se = discount_factor * std(payoffs) / sqrt(n_paths);

    # checks -
    @assert isfinite(price) "the price must be a number"
    @assert se >= 0.0 "the standard error can not be negative"

    # return -
    return (price = price, se = se);
end

"""
    bond_option_payoff(B::Float64, K::Float64, kind::Symbol)::Float64

The payoff of exercising an option on a bond whose price is `B`: `max(B - K, 0)` for a call, which buys the bond at
the strike `K`, and `max(K - B, 0)` for a put, which sells the bond at `K`.

### Arguments
- `B::Float64`: the bond price at a node of the lattice (USD).
- `K::Float64`: the strike (USD).
- `kind::Symbol`: `:call` or `:put`.

### Returns
- `Float64`: the payoff of exercising (USD).

Throws `ArgumentError` when `kind` is not `:call` or `:put`.

### Example
```julia
bond_option_payoff(97.5, 96.0, :call) # 1.5 USD
```
"""
function bond_option_payoff(B::Float64, K::Float64, kind::Symbol)::Float64

    # check the inputs -
    if (kind != :call) && (kind != :put)
        throw(ArgumentError("kind must be :call or :put"));
    end

    # the payoff of exercising now (USD) -
    value = 0.0;
    if kind == :call
        value = max(B - K, 0.0); # buy the bond at K
    else
        value = max(K - B, 0.0); # sell the bond at K
    end

    # return -
    return value;
end

"""
    rate_lattice_bond_option(lattice::MySymmetricBinaryInterestRateLatticeModel; K::Float64, expiry_level::Int,
        Vₚ::Float64, Δt::Float64, kind::Symbol)::Float64

The premium of an American call or put on a zero-coupon bond, priced on a populated short-rate lattice. The bond pays
its face value `Vₚ` at the last level of the lattice. The option expires at the level `expiry_level`, before the bond
matures.

We price the bond first. The package `solve` puts the bond's price at every node, and it discounts one level with
`1/(1 + r Δt)` at the node's short rate `r`. Then we price the option by the same backward steps as the CRR tree
of a share price:

- At the expiry level, the option is worth its payoff: `max(B - K, 0)` for a call and `max(K - B, 0)` for a put,
  where `B` is the bond price at the node.
- At each earlier node, the option is worth the larger of exercising now and holding:

      V = max(exercise, (p V_up + (1 - p) V_down) / (1 + r Δt))

  where `p` is the probability of an up move of the short rate, and `V_up` and `V_down` are the option's values at
  the two children of the node.

The steps are those of the share-price tree, with one change: each node discounts at its own short rate.

### Arguments
- `lattice::MySymmetricBinaryInterestRateLatticeModel`: a lattice built with `build` and filled with `populate`.
  Its root rate and node rates are annualized (1/yr).
- `K::Float64`: the strike (USD).
- `expiry_level::Int`: the level at which the option expires, from `0` to `lattice.T - 1`.
- `Vₚ::Float64`: the face value of the bond, paid at the last level `lattice.T` (USD).
- `Δt::Float64`: the length of one level (years).
- `kind::Symbol`: `:call` or `:put`.

### Returns
- `Float64`: the premium of the option at the root (USD per bond).

The function calls `solve`, so it overwrites the `price` field of every node of `lattice` with the bond price at that
node. After the call, `lattice.data[0].price` holds the bond price at the root.

Throws `ArgumentError` when `kind` is not `:call` or `:put`, or when `expiry_level` is not between `0` and
`lattice.T - 1`.

### Example
```julia
lattice = build(MySymmetricBinaryInterestRateLatticeModel, (u = u, d = d, p = p_up, rₒ = r₀, T = m)) |> populate;
𝒫_call = rate_lattice_bond_option(lattice; K = K_bond, expiry_level = ℓ, Vₚ = Vₚ, Δt = Δt, kind = :call);
```
"""
function rate_lattice_bond_option(lattice::MySymmetricBinaryInterestRateLatticeModel; K::Float64, expiry_level::Int,
        Vₚ::Float64, Δt::Float64, kind::Symbol)::Float64

    # check the inputs -
    if (kind != :call) && (kind != :put)
        throw(ArgumentError("kind must be :call or :put"));
    end
    if (expiry_level < 0) || (expiry_level >= lattice.T)
        throw(ArgumentError("the option must expire before the bond matures: expiry_level must be between 0 and $(lattice.T - 1)"));
    end

    # price the bond: solve puts the bond's price at every node of the lattice (USD) -
    solve(lattice; Vₚ = Vₚ, Δt = Δt);

    # initialize -
    p = lattice.p; # probability of an up move of the short rate
    values = Dict{Int, Float64}(); # the option's value at each node (USD)

    # at the expiry level, the option is worth its payoff -
    for i ∈ lattice.levels[expiry_level]
        B = lattice.data[i].price; # the bond price at the node (USD)
        values[i] = bond_option_payoff(B, K, kind);
    end

    # step back to the root: at each node, the option is worth the larger of exercising now and holding -
    for level ∈ (expiry_level - 1):-1:0
        for i ∈ lattice.levels[level]
            up = lattice.connectivity[i][1]; # the child with the higher short rate
            down = lattice.connectivity[i][2]; # the child with the lower short rate
            r = lattice.data[i].rate; # the short rate at the node (1/yr)
            hold = (p * values[up] + (1 - p) * values[down]) / (1 + r * Δt); # value of holding (USD)
            exercise = bond_option_payoff(lattice.data[i].price, K, kind); # value of exercising now (USD)
            values[i] = max(exercise, hold);
        end
    end

    # checks -
    @assert values[0] >= 0.0 "the premium can not be negative"

    # return -
    return values[0];
end
