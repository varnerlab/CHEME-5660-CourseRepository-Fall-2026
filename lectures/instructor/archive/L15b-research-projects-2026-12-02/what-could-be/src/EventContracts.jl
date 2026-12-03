# EventContracts.jl: helpers for the event-contracts example (the probability that team A wins, the prices a
# risk-neutral and a risk-averse buyer would pay, the Kelly fraction, and the wealth of a run of bets). Loaded by
# Include.jl.

"""
    event_probability(μ::Real, σ::Real)::Float64

The probability that team A wins a football game, from the normal model of the final margin of Polson and Stern
(2015). The final margin `X` is team A's points minus team B's points. It is normal with mean `μ` and standard
deviation `σ`, so the probability that team A wins is `P(X > 0) = Φ(μ/σ)`, where `Φ` is the cumulative distribution
function of the standard normal distribution. The model has no ties.

### Arguments
- `μ::Real`: the expected final margin of team A over team B (points). A positive value favors team A.
- `σ::Real`: the volatility of the final margin, its standard deviation (points). Must be positive.

### Returns
- `Float64`: the probability that team A wins, between 0 and 1.

Throws `ArgumentError` when `σ ≤ 0`.

### Example
```julia
P = event_probability(4.0, 13.5); # team A is expected to win by 4 points
```
"""
function event_probability(μ::Real, σ::Real)::Float64

    # check the inputs -
    if σ <= 0
        throw(ArgumentError("the volatility σ of the final margin must be positive"));
    end

    # the expected margin in units of its volatility, and the area under the standard normal curve to its left -
    z = μ / σ; # (dimensionless)
    probability = cdf(Normal(0.0, 1.0), z);

    # checks -
    @assert 0.0 <= probability <= 1.0 "a probability must lie between 0 and 1"

    # return -
    return probability;
end

"""
    discounted_expected_payoff(probability::Real, gᵧ::Real, T::Real)::Float64

The most a risk-neutral buyer would pay today for one contract that pays 1 USD at time `T` if the event happens and
nothing otherwise. A risk-neutral buyer has linear utility, so the buyer values the contract at its discounted
expected payoff under the buyer's own beliefs: `p_EV = exp(-gᵧ T) × probability`. At any lower price, the contract
has a positive expected net present value for this buyer.

### Arguments
- `probability::Real`: the buyer's probability that the event happens, between 0 and 1.
- `gᵧ::Real`: the risk-free rate that discounts the payoff (1/yr).
- `T::Real`: the time until the contract settles (yr). Must not be negative.

### Returns
- `Float64`: the discounted expected payoff of one contract (USD).

Throws `ArgumentError` when `probability` is outside [0, 1] or `T < 0`.

### Example
```julia
p_EV = discounted_expected_payoff(0.62, 0.04, 7 / 365); # a game one week away
```
"""
function discounted_expected_payoff(probability::Real, gᵧ::Real, T::Real)::Float64

    # check the inputs -
    if probability < 0 || probability > 1
        throw(ArgumentError("the probability must lie between 0 and 1"));
    end
    if T < 0
        throw(ArgumentError("the time until settlement T must not be negative"));
    end

    # the expected payoff of one contract (USD), discounted to today -
    expected_payoff = probability * 1.0; # the contract pays 1 USD with this probability, and 0 USD otherwise
    discount = exp(-gᵧ * T); # the discount factor from settlement to today (dimensionless)
    price = discount * expected_payoff;

    # checks -
    @assert price >= 0.0 "the price must not be negative"

    # return -
    return price;
end

"""
    certainty_equivalent_price(probability::Real, w::Real, r̄::Real, n::Int; T::Real, gᵧ::Real)::Float64

The certainty-equivalent price of one contract when a risk-averse buyer buys `n` contracts on the same event. Each
contract pays 1 USD at time `T` if the event happens and nothing otherwise, so the position pays `V = n` USD or
`V = 0` USD. The buyer's other wealth at settlement is a sure `w` USD, so the buyer's wealth at settlement is
`W = w + V`.

The buyer has the power utility with relative risk aversion `r̄`,

    U(W) = W^(1 - r̄)/(1 - r̄), and U(W) = ln W at r̄ = 1.

The certainty equivalent `CE` is the sure wealth with the same utility as the uncertain wealth,
`U(CE) = probability × U(w + n) + (1 - probability) × U(w)`. The position is worth a sure `CE - w` USD at settlement,
and the certainty-equivalent price per contract discounts it to today: `p_CE = exp(-gᵧ T) × (CE - w)/n`. For a
risk-averse buyer (`r̄ > 0`), `p_CE` is below the discounted expected payoff and falls as `n` grows. At `r̄ = 0` the
utility is linear, and `p_CE` equals the discounted expected payoff.

The function solves the utility equation exactly. It writes the wealth in units of `w`, so the powers stay inside
the range of `Float64` for any `r̄`.

### Arguments
- `probability::Real`: the buyer's probability that the event happens, between 0 and 1.
- `w::Real`: the buyer's other wealth at settlement, which is sure (USD). Must be positive.
- `r̄::Real`: the buyer's relative risk aversion (dimensionless). Must not be negative.
- `n::Int`: the number of contracts the buyer buys. Must be at least 1.
- `T::Real`: the time until the contract settles (yr). Must not be negative.
- `gᵧ::Real`: the risk-free rate that discounts the payoff (1/yr).

### Returns
- `Float64`: the certainty-equivalent price of one contract (USD).

Throws `ArgumentError` when an argument is outside its range.

### Example
```julia
p_CE = certainty_equivalent_price(0.62, 1000.0, 3.0, 100; T = 7 / 365, gᵧ = 0.04); # 100 contracts
```
"""
function certainty_equivalent_price(probability::Real, w::Real, r̄::Real, n::Int; T::Real, gᵧ::Real)::Float64

    # check the inputs -
    if probability < 0 || probability > 1
        throw(ArgumentError("the probability must lie between 0 and 1"));
    end
    if w <= 0
        throw(ArgumentError("the other wealth w must be positive"));
    end
    if r̄ < 0
        throw(ArgumentError("the relative risk aversion r̄ must not be negative"));
    end
    if n < 1
        throw(ArgumentError("the buyer must buy at least one contract"));
    end
    if T < 0
        throw(ArgumentError("the time until settlement T must not be negative"));
    end

    # the wealth at settlement in units of the other wealth w: 1 + n/w if the event happens, and 1 otherwise -
    win = 1.0 + n / w; # (dimensionless)

    # the certainty equivalent in units of w, from U(CE) = probability × U(w + n) + (1 - probability) × U(w).
    # The factor 1/(1 - r̄) of the utility cancels, so we solve with W^(1 - r̄) directly -
    if r̄ == 1.0
        expected_log = probability * log(win) + (1.0 - probability) * log(1.0); # ln(1) = 0, the event did not happen
        ce_in_units_of_w = exp(expected_log); # U(W) = ln W, so CE = exp(E[ln W])
    else
        power = 1.0 - r̄; # the exponent of the power utility
        expected_power = probability * win^power + (1.0 - probability) * 1.0^power;
        ce_in_units_of_w = expected_power^(1.0 / power); # undo the power
    end
    CE = w * ce_in_units_of_w; # the certainty equivalent (USD)

    # the position is worth a sure CE - w at settlement. Divide by n, and discount to today -
    discount = exp(-gᵧ * T); # the discount factor from settlement to today (dimensionless)
    price = discount * (CE - w) / n;

    # checks: the price lies between zero and the discounted expected payoff, within rounding -
    p_EV = discounted_expected_payoff(probability, gᵧ, T);
    @assert price >= -1e-12 "the certainty-equivalent price must not be negative"
    @assert price <= p_EV + 1e-12 "a risk-averse buyer pays at most the discounted expected payoff"

    # return -
    return price;
end

"""
    kelly_fraction(probability::Real, price::Real)::Float64

The Kelly fraction: the share of our wealth to spend on contracts that pay 1 USD if the event happens, when each
contract costs `price` USD. Kelly (1956) chose the fraction `f` that maximizes the expected growth of wealth per bet,
`probability × ln(1 + f(1 - price)/price) + (1 - probability) × ln(1 - f)`. Setting its derivative to zero gives

    f⋆ = (probability - price)/(1 - price), and f⋆ = 0 when probability ≤ price.

A buyer who thinks the event is no more likely than the price says does not buy.

### Arguments
- `probability::Real`: our probability that the event happens, between 0 and 1.
- `price::Real`: the market price of one contract (USD). Must lie in (0, 1).

### Returns
- `Float64`: the Kelly fraction, between 0 and 1.

Throws `ArgumentError` when `probability` is outside [0, 1] or `price` is outside (0, 1).

### Example
```julia
f_kelly = kelly_fraction(0.62, 0.58); # our probability against the market price
```
"""
function kelly_fraction(probability::Real, price::Real)::Float64

    # check the inputs -
    if probability < 0 || probability > 1
        throw(ArgumentError("the probability must lie between 0 and 1"));
    end
    if price <= 0 || price >= 1
        throw(ArgumentError("the price of a contract that pays 1 USD must lie between 0 and 1 USD"));
    end

    # no edge, no bet. Otherwise, the edge per contract divided by the profit per contract when the event happens -
    f = 0.0;
    if probability > price
        edge = probability - price; # the expected profit of one contract (USD)
        profit_if_win = 1.0 - price; # the profit of one contract when the event happens (USD)
        f = edge / profit_if_win;
    end

    # checks -
    @assert 0.0 <= f <= 1.0 "the Kelly fraction must lie between 0 and 1"

    # return -
    return f;
end

"""
    kelly_growth(probability::Real, price::Real, f::Real)::Float64

The expected growth of wealth on one bet, `E[ln(W_k/W_(k-1))]`, when we spend the fraction `f` of our wealth on
contracts at `price` USD each, and the event happens with `probability`. If the event happens, each contract pays
1 USD, and the wealth grows by the factor `1 + f(1 - price)/price`. If not, the contracts pay nothing, and the
wealth shrinks by the factor `1 - f`. Kelly's fraction maximizes this growth.

### Arguments
- `probability::Real`: the probability that the event happens, between 0 and 1. Use the true probability to score a
  bet size.
- `price::Real`: the market price of one contract (USD). Must lie in (0, 1).
- `f::Real`: the fraction of our wealth spent on contracts. Must lie in [0, 1).

### Returns
- `Float64`: the expected growth of wealth on one bet (dimensionless, per bet).

Throws `ArgumentError` when an argument is outside its range.

### Example
```julia
G = kelly_growth(0.62, 0.58, 0.09); # the expected growth of wealth when we bet 9% of it
```
"""
function kelly_growth(probability::Real, price::Real, f::Real)::Float64

    # check the inputs -
    if probability < 0 || probability > 1
        throw(ArgumentError("the probability must lie between 0 and 1"));
    end
    if price <= 0 || price >= 1
        throw(ArgumentError("the price of a contract that pays 1 USD must lie between 0 and 1 USD"));
    end
    if f < 0 || f >= 1
        throw(ArgumentError("the fraction f of wealth we bet must lie in [0, 1)"));
    end

    # the factor that multiplies our wealth when the event happens, and when it does not -
    up = 1.0 + f * (1.0 - price) / price; # we spent f W on f W/price contracts, and each one pays 1 USD
    down = 1.0 - f; # the contracts pay nothing

    # the expected growth of wealth on one bet -
    G = probability * log(up) + (1.0 - probability) * log(down);

    # checks -
    @assert isfinite(G) "the expected growth must be a number"

    # return -
    return G;
end

"""
    simulate_kelly_wealth(p_true::Real, p_believed::Real, price::Real, fraction::Real; n_games::Int, W₀::Real,
        n_paths::Int, seed::Int)::Matrix{Float64}

A Monte Carlo of our wealth when we bet on `n_games` games in a row. Each game has the same true probability
`p_true` that team A wins, and its contracts trade at the same market price `price`. Before each game, we spend the
fraction `f = fraction × kelly_fraction(p_believed, price)` of our wealth on contracts that pay 1 USD if team A
wins. We size the bet with our belief `p_believed`, and the game is decided with `p_true`. Each game settles before
the next one starts, we pay no fees, and the cash we do not bet earns no interest.

The wealth after game `k` is `W_k = W_(k-1) × (1 + f(1 - price)/price)` when team A wins, and
`W_k = W_(k-1) × (1 - f)` when it loses.

### Arguments
- `p_true::Real`: the true probability that team A wins each game, between 0 and 1.
- `p_believed::Real`: our probability that team A wins, which sets the Kelly fraction, between 0 and 1.
- `price::Real`: the market price of one contract (USD). Must lie in (0, 1).
- `fraction::Real`: the multiple of the Kelly fraction we bet: `1` for Kelly, `0.5` for half Kelly, `0` for no bet.
  The bet `fraction × kelly_fraction(p_believed, price)` must stay below 1, because we cannot spend more than our
  wealth.
- `n_games::Int`: the number of games we bet on.
- `W₀::Real`: our wealth before the first game (USD). Must be positive.
- `n_paths::Int`: the number of Monte Carlo paths.
- `seed::Int`: the seed of the random draws, so the same seed gives the same paths.

### Returns
- `Matrix{Float64}`: the wealth (USD), with `n_games + 1` rows and `n_paths` columns. Row 1 holds `W₀`, row `k + 1`
  holds the wealth after game `k`, and column `j` is path `j`.

Throws `ArgumentError` when an argument is outside its range.

### Example
```julia
W = simulate_kelly_wealth(0.62, 0.62, 0.58, 0.5; n_games = 250, W₀ = 1000.0, n_paths = 1000, seed = 5660);
median(W[end, :]) # the median wealth after the last game (USD)
```
"""
function simulate_kelly_wealth(p_true::Real, p_believed::Real, price::Real, fraction::Real; n_games::Int,
        W₀::Real, n_paths::Int, seed::Int)::Matrix{Float64}

    # check the inputs -
    if p_true < 0 || p_true > 1
        throw(ArgumentError("the true probability must lie between 0 and 1"));
    end
    if fraction < 0
        throw(ArgumentError("the multiple of the Kelly fraction must not be negative"));
    end
    if n_games < 1 || n_paths < 1
        throw(ArgumentError("we need at least one game and one path"));
    end
    if W₀ <= 0
        throw(ArgumentError("the starting wealth W₀ must be positive"));
    end
    f = fraction * kelly_fraction(p_believed, price); # the share of our wealth spent on contracts each game
    if f >= 1
        throw(ArgumentError("the bet must be less than all of our wealth: lower the multiple of the Kelly fraction"));
    end

    # initialize: the factors on our wealth, and a random number generator of our own, so the draws repeat -
    up = 1.0 + f * (1.0 - price) / price; # the factor on our wealth when team A wins
    down = 1.0 - f; # the factor on our wealth when team A loses
    rng = MersenneTwister(seed);
    W = zeros(n_games + 1, n_paths); # rows: the start and each game, columns: the paths (USD)

    # main loop: on each path, bet on one game after another -
    for j ∈ 1:n_paths
        W[1, j] = W₀;
        for k ∈ 1:n_games
            team_A_wins = rand(rng) < p_true; # a uniform draw below p_true happens with probability p_true
            if team_A_wins == true
                W[k + 1, j] = W[k, j] * up;
            else
                W[k + 1, j] = W[k, j] * down;
            end
        end
    end

    # checks -
    @assert all(W .> 0.0) "the wealth must stay positive"

    # return -
    return W;
end
