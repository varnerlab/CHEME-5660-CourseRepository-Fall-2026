# Credit-risk functions of the credit-risk example: bonds that may default, and Merton's model of a firm.
# Every model setting is an argument, so the notebook's Constants cell sets all of them.

"""
    defaultable_zero_price(V_P::Float64, T::Float64, gᵧ::Float64, S_T::Float64, R::Float64)::Float64

Price a zero-coupon bond whose issuer may default before maturity. The issuer pays the face value `V_P` at
maturity if it survives, which happens with probability `S_T`. If the issuer defaults, the bondholder receives the
fraction `R` of the face value at maturity. The price is the expected payment, discounted at the risk-free rate:

    V_B = exp(-gᵧ T) V_P (S_T + R (1 - S_T))

A full recovery (`R = 1`) or a sure survival (`S_T = 1`) gives the default-free price `exp(-gᵧ T) V_P`.

### Arguments
- `V_P::Float64`: the face value paid at maturity (USD).
- `T::Float64`: the time to maturity (yr).
- `gᵧ::Float64`: the continuously compounded risk-free rate (1/yr).
- `S_T::Float64`: the probability that the issuer survives to maturity (dimensionless, between 0 and 1).
- `R::Float64`: the fraction of the face value recovered after a default (dimensionless, between 0 and 1).

### Returns
- `Float64`: the price of the bond today (USD).

### Example
```julia
V_B = defaultable_zero_price(100.0, 5.0, 0.04, 0.90, 0.40); # about 76.96 USD
```
"""
function defaultable_zero_price(V_P::Float64, T::Float64, gᵧ::Float64, S_T::Float64, R::Float64)::Float64

    # the expected fraction of the face value paid at maturity: all of it after survival, R of it after a default -
    expected_fraction = S_T + R * (1 - S_T); # (dimensionless)

    # discount the expected payment from maturity back to today -
    discount_factor = exp(-gᵧ * T); # (dimensionless)
    V_B = discount_factor * V_P * expected_fraction; # (USD)

    # checks -
    @assert 0.0 <= S_T <= 1.0 "the survival probability S_T must be between 0 and 1"
    @assert 0.0 <= R <= 1.0 "the recovery fraction R must be between 0 and 1"

    # return -
    return V_B;
end

"""
    defaultable_coupon_price(V_P::Float64, c::Float64, n::Int, N::Int, gᵧ::Float64, q_period::Float64,
        R::Float64)::Float64

Price a coupon bond whose issuer may default, with one default time. In each coupon period, an issuer that has
survived so far defaults with probability `q_period`. A default stops every later payment, so the probability of
surviving through period `j` is `S_j = (1 - q_period)^j`. A surviving issuer pays the coupon `C = (c/n) V_P` at the
end of each period, and the face value `V_P` at the end of period `N`. After a default, the bondholder receives the
fraction `R` of the face value at the end of the period in which the default occurs, and no coupon for that
period. The price adds up the expected payments of every period, each discounted at the risk-free rate:

    V_B = Σⱼ exp(-gᵧ tⱼ) [C Sⱼ + R V_P (Sⱼ₋₁ - Sⱼ)] + exp(-gᵧ t_N) V_P S_N,    tⱼ = j/n,  S₀ = 1

### Arguments
- `V_P::Float64`: the face value paid at maturity (USD).
- `c::Float64`: the annual coupon rate (decimal, for example `0.05` for 5%).
- `n::Int`: the number of coupon payments per year.
- `N::Int`: the number of coupon periods to maturity (the maturity is `N/n` years).
- `gᵧ::Float64`: the continuously compounded risk-free rate (1/yr).
- `q_period::Float64`: the probability of a default in each coupon period, for an issuer that survived to the
  start of that period (dimensionless, between 0 and 1).
- `R::Float64`: the fraction of the face value recovered after a default (dimensionless, between 0 and 1).

### Returns
- `Float64`: the price of the bond today (USD).

### Example
```julia
V_B = defaultable_coupon_price(100.0, 0.05, 2, 10, 0.04, 0.02, 0.40); # about 93.66 USD
```
"""
function defaultable_coupon_price(V_P::Float64, c::Float64, n::Int, N::Int, gᵧ::Float64, q_period::Float64,
    R::Float64)::Float64

    # initialize -
    C = (c / n) * V_P; # the coupon paid at the end of each period after survival (USD)
    V_B = 0.0; # the price, built up one period at a time (USD)
    S_previous = 1.0; # the probability of surviving to the start of the period, S₀ = 1 (dimensionless)

    # add the expected, discounted payments of each period -
    for j ∈ 1:N
        t_j = j / n; # the payment time of period j (yr)
        discount_factor = exp(-gᵧ * t_j); # (dimensionless)
        S_j = (1 - q_period)^j; # the probability of surviving through period j (dimensionless)
        default_in_period = S_previous - S_j; # the probability that the default occurs in period j (dimensionless)

        # the coupon after survival, and the recovery after a default in this period -
        V_B = V_B + discount_factor * C * S_j;
        V_B = V_B + discount_factor * R * V_P * default_in_period;

        # the face value at maturity, after survival through the last period -
        if j == N
            V_B = V_B + discount_factor * V_P * S_j;
        end

        # this period's survival is the next period's starting survival -
        S_previous = S_j;
    end

    # checks -
    @assert 0.0 <= q_period <= 1.0 "the default probability of a period, q_period, must be between 0 and 1"
    @assert 0.0 <= R <= 1.0 "the recovery fraction R must be between 0 and 1"
    @assert N >= 1 "the bond must have at least one coupon period"

    # return -
    return V_B;
end

"""
    simulate_coupon_security(V_P::Float64, c::Float64, n::Int, N::Int, gᵧ::Float64, q_period::Float64,
        R::Float64; number_of_paths::Int, seed::Int)::NamedTuple

Estimate the price of the coupon bond of [`defaultable_coupon_price`](@ref) by Monte Carlo. Each path is one
default history. In each coupon period, a Bernoulli draw with probability `q_period` decides whether the issuer
defaults. A default pays the recovery `R V_P` and ends the path. Survival pays the coupon `C = (c/n) V_P`, plus the
face value `V_P` in the last period. The price estimate is the average of the discounted payments over the paths.

### Arguments
- `V_P::Float64`: the face value paid at maturity (USD).
- `c::Float64`: the annual coupon rate (decimal).
- `n::Int`: the number of coupon payments per year.
- `N::Int`: the number of coupon periods to maturity.
- `gᵧ::Float64`: the continuously compounded risk-free rate (1/yr).
- `q_period::Float64`: the probability of a default in each coupon period, given survival to its start.
- `R::Float64`: the fraction of the face value recovered after a default.
- `number_of_paths::Int`: the number of simulated default histories.
- `seed::Int`: the seed of the random draws, so that the estimate can be reproduced.

### Returns
- `NamedTuple`: the fields `price` (the Monte Carlo price, USD), `standard_error` (the standard error of that
  average, USD), and `number_of_paths`.

### Example
```julia
mc = simulate_coupon_security(100.0, 0.05, 2, 10, 0.04, 0.02, 0.40; number_of_paths = 200_000, seed = 5660);
mc.price # about 93.60 USD, within a few standard errors of the price formula
```
"""
function simulate_coupon_security(V_P::Float64, c::Float64, n::Int, N::Int, gᵧ::Float64, q_period::Float64,
    R::Float64; number_of_paths::Int, seed::Int)::NamedTuple

    # initialize: the random stream, the default event of one period, and the value of each path -
    rng = MersenneTwister(seed); # a local stream, so the simulation can be reproduced
    default_event = Bernoulli(q_period); # a draw of 1 means a default in the current period
    C = (c / n) * V_P; # the coupon paid after each surviving period (USD)
    present_values = zeros(Float64, number_of_paths); # the discounted payments of each path (USD)

    # simulate the discounted payments of each path -
    for path ∈ 1:number_of_paths
        value = 0.0; # the discounted payments of this path so far (USD)

        # move through the coupon periods until maturity or a default -
        for j ∈ 1:N
            discount_factor = exp(-gᵧ * (j / n)); # discounts the payment of period j to today (dimensionless)

            if rand(rng, default_event) == 1
                # a default pays the recovery and ends the path, with no coupon in the default period -
                value = value + discount_factor * R * V_P;
                break # leave the loop over the periods
            else
                value = value + discount_factor * C; # a surviving issuer pays the coupon
                if j == N
                    value = value + discount_factor * V_P; # and, in the last period, the face value
                end
            end
        end

        present_values[path] = value; # store the discounted payments of this path
    end

    # the Monte Carlo price, and the standard error of that average (USD) -
    price = mean(present_values);
    standard_error = std(present_values) / sqrt(number_of_paths);

    # checks -
    @assert 0.0 <= q_period <= 1.0 "the default probability of a period, q_period, must be between 0 and 1"
    @assert number_of_paths > 1 "the simulation needs more than one path"

    # return -
    return (price = price, standard_error = standard_error, number_of_paths = number_of_paths);
end

"""
    merton_model(A₀::Float64, σ_A::Float64, D::Float64, T::Float64, gᵧ::Float64, μ_A::Float64)::NamedTuple

Value a firm's equity and debt with Merton's model, and find its two default probabilities. The firm's assets
follow geometric Brownian motion with volatility `σ_A`. The firm owes the face value `D` of its debt at time `T`, and
it defaults if its assets are below `D` at that time. The equity holders then receive `max(A(T) - D, 0)`, the payoff
of a European call on the assets with the strike `D`. The equity value is that call's premium, from the course
Black-Scholes-Merton `premium` function with the assets `A₀` in the place of the share price and `σ_A` in the place
of the implied volatility. The debt value is the assets that the equity holders do not own, `A₀ - equity`.

The function returns two default probabilities, from

    d₋ = (ln(A₀/D) + (drift - σ_A²/2) T) / (σ_A √T),    probability of default = Φ(-d₋)

- The real-world probability `q_P` uses the drift `μ_A` of the assets. It measures the firm's creditworthiness.
- The risk-neutral probability `q_Q` uses the risk-free rate `gᵧ` as the drift. It prices the debt.

Merton's recovery is the expected asset value at default under the risk-neutral measure, divided by `D`:
`recovery = A₀ exp(gᵧ T) Φ(-d₊) / (D q_Q)`, with `d₊ = d₋ + σ_A √T` (both with the drift `gᵧ`), and `Φ` is the
standard normal cumulative distribution function. With this recovery, the debt value equals
`defaultable_zero_price(D, T, gᵧ, 1 - q_Q, recovery)`. The lending rate is the yield of the debt at its price,
`ln(D/debt)/T`.

### Arguments
- `A₀::Float64`: the value of the firm's assets today (USD, for example USD million).
- `σ_A::Float64`: the volatility of the firm's assets (1/√yr).
- `D::Float64`: the face value of the firm's debt, due at `T` (same units as `A₀`).
- `T::Float64`: the time to maturity of the debt (yr).
- `gᵧ::Float64`: the continuously compounded risk-free rate (1/yr).
- `μ_A::Float64`: the drift of the firm's assets under the real-world measure (1/yr).

### Returns
- `NamedTuple`: the fields
  - `equity`: the value of the equity today (units of `A₀`);
  - `debt`: the value of the debt today (units of `A₀`);
  - `q_P`: the real-world default probability (dimensionless);
  - `q_Q`: the risk-neutral default probability (dimensionless);
  - `recovery`: Merton's recovery, as a fraction of the face value (dimensionless);
  - `yield`: the lending rate, the yield of the debt at its price (1/yr).

### Example
```julia
m = merton_model(100.0, 0.25, 50.0, 5.0, 0.04, 0.08);
m.q_P # the real-world default probability
```
"""
function merton_model(A₀::Float64, σ_A::Float64, D::Float64, T::Float64, gᵧ::Float64, μ_A::Float64)::NamedTuple

    # the equity: a European call on the assets, with the face value of the debt as the strike -
    call = build(MyEuropeanCallContractModel, (K = D, IV = σ_A, DTE = T, sense = 1, copy = 1));
    bsm = build(MyBlackScholesContractPricingModel, (Sₒ = A₀, r = gᵧ));
    equity = premium(call, bsm; sigdigits = 15); # premium rounds to 4 significant digits unless we ask for more

    # the debt: the assets that the equity holders do not own -
    debt = A₀ - equity;

    # the risk-neutral default probability: the drift is the risk-free rate -
    Z = Normal(0, 1); # the standard normal distribution: cdf(Z, x) is Φ(x)
    d₋ = (log(A₀ / D) + (gᵧ - σ_A^2 / 2) * T) / (σ_A * sqrt(T)); # (dimensionless)
    d₊ = d₋ + σ_A * sqrt(T); # (dimensionless)
    q_Q = cdf(Z, -d₋); # ℚ(A(T) < D)

    # the real-world default probability: the drift is μ_A -
    d₋_P = (log(A₀ / D) + (μ_A - σ_A^2 / 2) * T) / (σ_A * sqrt(T)); # (dimensionless)
    q_P = cdf(Z, -d₋_P); # ℙ(A(T) < D)

    # Merton's recovery: the expected assets at default under ℚ, as a fraction of the face value -
    expected_assets_at_default = A₀ * exp(gᵧ * T) * cdf(Z, -d₊) / q_Q; # E_ℚ[A(T) | A(T) < D]
    recovery = expected_assets_at_default / D; # (dimensionless)

    # the lending rate: the yield that turns the debt's price into its face value at maturity -
    yield = log(D / debt) / T; # (1/yr)

    # checks -
    @assert A₀ > 0.0 && D > 0.0 "the assets A₀ and the face value D must be positive"
    @assert σ_A > 0.0 && T > 0.0 "the asset volatility σ_A and the maturity T must be positive"
    @assert 0.0 < debt < A₀ "the debt value must be between zero and the assets"

    # return -
    return (equity = equity, debt = debt, q_P = q_P, q_Q = q_Q, recovery = recovery, yield = yield);
end

"""
    merton_default_mc(A₀::Float64, σ_A::Float64, D::Float64, T::Float64, μ_A::Float64;
        n_paths::Int, seed::Int)::NamedTuple

Estimate the default probability of Merton's model by Monte Carlo. The function simulates the firm's assets at
time `T` with the course geometric Brownian motion model, `MyGeometricBrownianMotionEquityModel`, and its
`sample_endpoint` function, starting from `A₀` with drift `μ_A` and volatility `σ_A`. The estimate is the fraction
of the paths that end below the face value `D`. With the real-world drift, it checks `q_P` of [`merton_model`](@ref).
With the risk-free rate as the drift, it checks `q_Q`.

### Arguments
- `A₀::Float64`: the value of the firm's assets today.
- `σ_A::Float64`: the volatility of the firm's assets (1/√yr).
- `D::Float64`: the face value of the firm's debt, due at `T` (same units as `A₀`).
- `T::Float64`: the time to maturity of the debt (yr).
- `μ_A::Float64`: the drift of the simulated assets (1/yr): the real-world drift, or the risk-free rate.
- `n_paths::Int`: the number of simulated asset values.
- `seed::Int`: the seed of the random draws, so that the estimate can be reproduced.

### Returns
- `NamedTuple`: the fields `q` (the fraction of the paths that default, dimensionless) and `se` (its standard
  error, `sqrt(q (1 - q) / n_paths)`).

### Example
```julia
mc = merton_default_mc(100.0, 0.25, 50.0, 5.0, 0.08; n_paths = 100_000, seed = 5660);
mc.q # close to merton_model(100.0, 0.25, 50.0, 5.0, 0.04, 0.08).q_P
```
"""
function merton_default_mc(A₀::Float64, σ_A::Float64, D::Float64, T::Float64, μ_A::Float64;
    n_paths::Int, seed::Int)::NamedTuple

    # the course GBM model of the assets -
    model = build(MyGeometricBrownianMotionEquityModel, (μ = μ_A, σ = σ_A));

    # simulate the assets at time T (sample_endpoint draws from the global random stream, so we seed it) -
    Random.seed!(seed);
    A_T = sample_endpoint(model, (T = T, Sₒ = A₀); number_of_paths = n_paths); # one asset value per path

    # count the paths that end below the face value of the debt -
    defaults = 0;
    for i ∈ 1:n_paths
        if A_T[i] < D
            defaults = defaults + 1;
        end
    end

    # the fraction of the paths that default, and its standard error -
    q = defaults / n_paths; # (dimensionless)
    se = sqrt(q * (1 - q) / n_paths); # (dimensionless)

    # checks -
    @assert n_paths > 1 "the simulation needs more than one path"
    @assert length(A_T) == n_paths "one simulated asset value per path"

    # return -
    return (q = q, se = se);
end
