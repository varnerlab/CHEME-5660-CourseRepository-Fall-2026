# Practicum Advanced: complete the 9 functions below: the 6 Standard functions, ewls_update, bab_weights,
# and wheel_next.
# The backtest, the stress test, and the paper test call these functions. The weights of the equity sleeve come
# from minimum_variance_weights and utility_weights, and the option sleeve builds its orders with
# covered_call_order, cash_secured_put_order, protective_put_order, and vertical_spread_order. Each
# test calls ewls_update after each trading day to update the estimates of each stock, bab_weights on
# each day the betting against beta sleeve picks its stocks again, and wheel_next each day of the wheel sleeve.
#
# The functions, in the order of this file:
#   1. minimum_variance_weights   the weights of the minimum variance basket
#   2. utility_weights            the weights of the utility basket
#   3. covered_call_order         the contracts and the strike of a covered call
#   4. cash_secured_put_order     the contracts and the strike of a cash-secured put
#   5. protective_put_order       the contracts and the strike of a protective put
#   6. vertical_spread_order      the kind and the two strikes of a vertical spread
#   7. ewls_update                the new sums of the exponentially weighted regression of one stock
#   8. bab_weights                the weights of the low β and the high β baskets
#   9. wheel_next                 the next stage of the wheel
#
# Names used in this file, with their units:
#   β           Vector{Float64}  market sensitivity of each stock (dimensionless)
#   σ_ε         Vector{Float64}  residual risk of each stock (1/yr)
#   σ_m         Float64          risk of the market (1/yr)
#   γ           Vector{Float64}  preference weight of each stock, between -1 and 1 (dimensionless)
#   w           Vector{Float64}  weight of each stock; the weights are not negative and add to 1
#   shares      Float64          shares of the stock the fund holds
#   price       Float64          price of the stock (USD per share)
#   moneyness   Float64          distance of the strike from the price, as a fraction of the price
#   step        Float64          gap between two listed strikes (USD per share)
#   contracts   Int              number of option contracts, each on 100 shares
#   strike      Float64          strike of an option (USD per share)
#   state       Vector{Float64}  the six sums [Sw, Swx, Swy, Swxx, Swxy, Swyy] of the regression of one stock
#   g_i, g_m    Float64          growth rate of the stock and of the market on one day (1/yr)
#   δ           Float64          weight that one day of old data keeps after the next day (dimensionless)
#   stage       String           "sell put", "hold put", "sell call", or "hold call"
#
# Julia notes for this file:
#   Float64[]            an empty list of numbers
#   zeros(n)             a list of n zeros; zeros(n, n) is an n × n matrix of zeros
#   ones(n)              a list of n ones
#   transpose(x)         swaps the rows and the columns of x
#   A \ b                solves the linear equations A x = b for x
#   x ∈ list             is true when x is an entry of list
#   max(a, b)            the larger of a and b
#   floor(x), ceil(x)    round x down, or up, to a whole number
#   round(x, digits = 8) rounds x to 8 digits after the decimal point
#   Int(x)               turns the whole number x, such as 3.0, into the integer 3
#   sortperm(list)       the positions of the entries of list, from the smallest entry to the largest
#   (a = 1, b = 2)       a named tuple; the entry a is read with t.a
#   :call, :put          symbols, which are names that stand for themselves
#   throw(ArgumentError(text))   stops the function with the message text
#
# How to complete a function: each TODO comment gives the exact code. Replace the error("Complete ...")
# line below the comment with that code, without the # in front, and keep the indentation. The rest of
# each function is supplied. Keep the function names, arguments, return types, and docstrings.
#
# Save your code, then run from the practicum folder:
# julia --project=. --startup-file=no check_submission.jl
#
# The Course references at the end of each docstring name the course topic that does the same calculation.

"""
    minimum_variance_weights(β::Vector{Float64}, σ_ε::Vector{Float64}, σ_m::Float64) -> Vector{Float64}

Find the weights of the minimum variance basket of stocks under the single-index model. The model
gives the covariance matrix `Σ = σ_m² β βᵀ + diag(σ_ε²)`, and the weights that minimize the variance of
the basket when they add to 1 are `w = Σ⁻¹ 1 / (1ᵀ Σ⁻¹ 1)`. The fund holds no short stocks in this sleeve,
so each negative weight is set to `0.0`, and the remaining weights are divided by their sum once.

### Arguments

- `β`: The market sensitivity of each stock.
- `σ_ε`: The residual risk of each stock (1/yr), one entry per stock.
- `σ_m`: The risk of the market (1/yr).

### Returns

- `w`: The weight of each stock, in the order of `β`. The weights are not negative and add to `1.0`.
  An empty `β` gives an empty `w`.

### Method

The supplied code builds `Σ` entry by entry: the market part `σ_m² β[i] β[j]` for every pair of stocks,
and the residual part `σ_ε[i]²` added on the diagonal. The backslash solves `Σ x = 1` for `x`, where
`ones(n)` is the list of `n` ones, and dividing `x` by its sum gives `w`.

### Course references

- Course topic: the single-index model and the covariance matrix it implies.
- Course topic: the minimum variance portfolio.
"""
function minimum_variance_weights(β::Vector{Float64}, σ_ε::Vector{Float64}, σ_m::Float64)::Vector{Float64}

    # An empty list of stocks has no weights -
    n = length(β);
    if n == 0
        return Float64[];
    end

    # Start the covariance matrix Σ with zeros -
    Σ = zeros(n, n);

    # Add the market part of the covariance of each pair of stocks -
    for i ∈ 1:n
        for j ∈ 1:n
            # TODO 1: Set the entry in row i and column j of Σ to σ_m² β[i] β[j].
            # Replace the error line below with this line:
            #     Σ[i, j] = σ_m^2 * β[i] * β[j];
            error("Complete minimum_variance_weights: set the entry in row i and column j of Σ to σ_m² β[i] β[j].");
        end
    end

    # Add the residual part to the diagonal of Σ -
    for i ∈ 1:n
        # TODO 2: Add the residual variance σ_ε[i]² to the diagonal entry of Σ.
        # Replace the error line below with this line:
        #     Σ[i, i] = Σ[i, i] + σ_ε[i]^2;
        error("Complete minimum_variance_weights: add the residual variance σ_ε[i]² to the diagonal entry of Σ.");
    end

    # Solve Σ x = 1 and divide by the sum of x -
    # TODO 3: Solve Σ x = 1 for x.
    # Replace the error line below with this line:
    #     x = Σ \ ones(n);
    x = error("Complete minimum_variance_weights: solve Σ x = 1 for x.");
    total = 0.0;
    for i ∈ 1:n
        total = total + x[i];
    end
    w = zeros(n);
    for i ∈ 1:n
        # TODO 4: Divide x[i] by the sum of x.
        # Replace the error line below with this line:
        #     w[i] = x[i] / total;
        error("Complete minimum_variance_weights: divide x[i] by the sum of x.");
    end

    # Set each negative weight to 0.0 -
    for i ∈ 1:n
        if w[i] < 0.0
            # TODO 5: Set the negative weight to 0.0.
            # Replace the error line below with this line:
            #     w[i] = 0.0;
            error("Complete minimum_variance_weights: set the negative weight to 0.0.");
        end
    end

    # Divide the remaining weights by their sum, once -
    total = 0.0;
    for i ∈ 1:n
        total = total + w[i];
    end
    if total > 0.0
        for i ∈ 1:n
            w[i] = w[i] / total;
        end
    end

    return w;
end

"""
    utility_weights(γ::Vector{Float64}) -> Vector{Float64}

Find the weights of the utility basket. An investor with Cobb–Douglas utility puts the share
`wᵢ = max(γᵢ, 0) / Σⱼ max(γⱼ, 0)` of the wealth in stock `i`, where `γᵢ` is the preference weight of the
stock, a number between -1 and 1. A stock whose preference weight is not positive gets `wᵢ = 0.0`.

### Arguments

- `γ`: The preference weight of each stock, between `-1` and `1` (dimensionless).

### Returns

- `w`: The weight of each stock, in the order of `γ`. The weights are not negative and add to `1.0`.
  When no preference weight is positive, every weight is `0.0`, and the sleeve holds cash.

### Method

The supplied code replaces each negative preference weight with `0.0`, adds up the results, and
divides each result by that sum.

### Course references

- Course topic: Cobb–Douglas utility and the share of wealth in each asset.
"""
function utility_weights(γ::Vector{Float64})::Vector{Float64}

    # Keep the positive part of each preference weight -
    n = length(γ);
    positive = zeros(n);
    for i ∈ 1:n
        # TODO 1: Set positive[i] to the larger of γ[i] and 0.0.
        # Replace the error line below with this line:
        #     positive[i] = max(γ[i], 0.0);
        error("Complete utility_weights: set positive[i] to the larger of γ[i] and 0.0.");
    end

    # Add up the positive parts -
    total = 0.0;
    for i ∈ 1:n
        total = total + positive[i];
    end

    # Divide each positive part by the sum, unless the sum is zero -
    w = zeros(n);
    if total > 0.0
        for i ∈ 1:n
            # TODO 2: Divide positive[i] by the sum of the positive parts.
            # Replace the error line below with this line:
            #     w[i] = positive[i] / total;
            error("Complete utility_weights: divide positive[i] by the sum of the positive parts.");
        end
    end

    return w;
end

"""
    covered_call_order(shares::Float64, price::Float64, moneyness::Float64, step::Float64) -> NamedTuple

Find the order of a covered call: the contracts to sell, and the strike. One contract covers 100 shares,
so the fund sells one call for each 100 shares it holds. The strike is above the price by `moneyness`
of the price, rounded up to the next listed strike.

### Arguments

- `shares`: The shares of the stock the fund holds.
- `price`: The price of the stock (USD per share).
- `moneyness`: The distance of the strike above the price, as a fraction of the price.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(contracts, strike)`: the number of contracts, which is a whole number, and the strike
  (USD per share).

### Method

The expression `floor(shares / 100.0)` is the number of whole groups of 100 shares, and `Int(...)` turns that number
into an integer. The strike is `price * (1 + moneyness)` divided by `step`, rounded up with `ceil`, and multiplied by
`step`. The `round(..., digits = 8)` removes the tiny error of decimal numbers, so that `100 * 1.1`, which is exactly
`110`, does not become `110.00000000000001` and round up to `111`.

### Course references

- Course topic: covered calls.
"""
function covered_call_order(shares::Float64, price::Float64, moneyness::Float64, step::Float64)::NamedTuple

    # Count the whole contracts that the shares cover -
    # TODO 1: Count the whole groups of 100 shares.
    # Replace the error line below with this line:
    #     contracts = Int(floor(shares / 100.0));
    contracts = error("Complete covered_call_order: count the whole groups of 100 shares.");

    # Find the listed strike at or above the target strike -
    # TODO 2: Round the target strike up to the next listed strike.
    # Replace the error line below with this line:
    #     strike = ceil(round(price * (1.0 + moneyness) / step, digits = 8)) * step;
    strike = error("Complete covered_call_order: round the target strike up to the next listed strike.");

    return (contracts = contracts, strike = strike);
end

"""
    cash_secured_put_order(collateral::Float64, price::Float64, moneyness::Float64, step::Float64) -> NamedTuple

Find the order of a cash-secured put: the strike, and the contracts to sell. The strike is below the
price by `moneyness` of the price, rounded down to the next listed strike. The fund keeps enough cash to
buy 100 shares at the strike for each contract it sells.

### Arguments

- `collateral`: The cash the fund sets aside for the puts (USD).
- `price`: The price of the stock (USD per share).
- `moneyness`: The distance of the strike below the price, as a fraction of the price.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(contracts, strike)`: the number of contracts, which is a whole number, and the strike
  (USD per share). A strike that is not positive gives `0` contracts.

### Method

The strike is `price * (1 - moneyness)` divided by `step`, rounded down with `floor`, and multiplied by `step`.
One contract needs `100.0 * strike` dollars, so the contracts are the whole number of times that amount
fits in `collateral`. The `round(..., digits = 8)` removes the tiny error of decimal numbers.

### Course references

- Course topic: cash-secured puts.
"""
function cash_secured_put_order(collateral::Float64, price::Float64, moneyness::Float64, step::Float64)::NamedTuple

    # Find the listed strike at or below the target strike -
    # TODO 1: Round the target strike down to the next listed strike.
    # Replace the error line below with this line:
    #     strike = floor(round(price * (1.0 - moneyness) / step, digits = 8)) * step;
    strike = error("Complete cash_secured_put_order: round the target strike down to the next listed strike.");

    # Count the contracts that the collateral secures; a strike that is not positive secures none -
    contracts = 0;
    if strike > 0.0
        # TODO 2: Count the whole contracts that the collateral secures.
        # Replace the error line below with this line:
        #     contracts = Int(floor(collateral / (100.0 * strike)));
        contracts = error("Complete cash_secured_put_order: count the whole contracts that the collateral secures.");
    end

    return (contracts = contracts, strike = strike);
end

"""
    protective_put_order(hedge_value::Float64, hedge_β::Float64, price::Float64, moneyness::Float64,
        step::Float64) -> NamedTuple

Find the order of a protective put on a hedge, such as SPY: the contracts to buy, and the strike. The
contracts cover the market risk of the stocks the fund wants to protect. The strike is below the price by
`moneyness` of the price, rounded down to the next listed strike.

### Arguments

- `hedge_value`: The value of the stocks to protect (USD).
- `hedge_β`: The market sensitivity of the stocks to protect.
- `price`: The price of the hedge (USD per share).
- `moneyness`: The distance of the strike below the price, as a fraction of the price.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(contracts, strike)`: the number of contracts, which is a whole number, and the strike
  (USD per share). A negative number of contracts is `0`.

### Method

The market exposure of the stocks is `hedge_β * hedge_value` dollars, and one contract covers `100.0 * price`
dollars of the hedge. The contracts are the ratio of the two, rounded to the nearest whole number with `round`.
The strike is `price * (1 - moneyness)` divided by `step`, rounded down with `floor`, and multiplied by `step`.

### Course references

- Course topic: protective puts and hedging the market risk of a portfolio.
"""
function protective_put_order(hedge_value::Float64, hedge_β::Float64, price::Float64, moneyness::Float64,
    step::Float64)::NamedTuple

    # Count the contracts that cover the market exposure of the stocks -
    # TODO 1: Round the market exposure over the value of one contract to a whole number.
    # Replace the error line below with this line:
    #     contracts = Int(round(hedge_β * hedge_value / (100.0 * price)));
    contracts = error("Complete protective_put_order: round the market exposure over the value of one contract to a whole number.");
    if contracts < 0
        contracts = 0;
    end

    # Find the listed strike at or below the target strike -
    # TODO 2: Round the target strike down to the next listed strike.
    # Replace the error line below with this line:
    #     strike = floor(round(price * (1.0 - moneyness) / step, digits = 8)) * step;
    strike = error("Complete protective_put_order: round the target strike down to the next listed strike.");

    return (contracts = contracts, strike = strike);
end

"""
    vertical_spread_order(price::Float64, width::Float64, spread::String, step::Float64) -> NamedTuple

Find the two strikes of a vertical spread. One leg sits at the money, which is the listed strike nearest the
price. The other leg sits at a listed strike about `width` of the price away. The spread buys one option and sells
the other.

### Arguments

- `price`: The price of the stock (USD per share).
- `width`: The target distance between the two strikes, as a fraction of the price.
- `spread`: `"bull_call"`, `"bear_put"`, `"bull_put"`, or `"bear_call"`.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(kind, buy_strike, sell_strike)`: `:call` or `:put`, the strike of the option the fund buys,
  and the strike of the option the fund sells (USD per share).

### Errors

- An `ArgumentError` when `spread` is not one of the four names.

### Method

A bull call spread buys the at-the-money call and sells a call above it. A bear put spread buys the
at-the-money put and sells a put below it. A bull put spread sells the at-the-money put and buys a put below
it. A bear call spread sells the at-the-money call and buys a call above it. The at-the-money strike is
`round(price / step) * step`, and the distance between the strikes is `max(1, round(width * price / step)) * step`:
the width in dollars, rounded to a whole number of steps, and at least one step.

### Course references

- Course topic: vertical spreads: bull call, bear put, bull put, and bear call spreads.
"""
function vertical_spread_order(price::Float64, width::Float64, spread::String, step::Float64)::NamedTuple

    # Find the at-the-money strike and the distance between the strikes, both whole multiples of step -
    # TODO 1: Round the price to the nearest listed strike.
    # Replace the error line below with this line:
    #     at_the_money = round(price / step) * step;
    at_the_money = error("Complete vertical_spread_order: round the price to the nearest listed strike.");
    # TODO 2: Round the width in dollars to a whole number of steps, and use at least one step.
    # Replace the error line below with this line:
    #     distance = max(1, round(width * price / step)) * step;
    distance = error("Complete vertical_spread_order: round the width in dollars to a whole number of steps, and use at least one step.");

    # Choose the kind and the strikes of the spread -
    kind = :call;
    buy_strike = at_the_money;
    sell_strike = at_the_money;
    if spread == "bull_call"
        # TODO 3: Buy the at-the-money call and sell the call above it.
        # Replace the error line below with these three lines:
        #     kind = :call;
        #     buy_strike = at_the_money;
        #     sell_strike = at_the_money + distance;
        error("Complete vertical_spread_order: buy the at-the-money call and sell the call above it.");
    elseif spread == "bear_put"
        # TODO 4: Buy the at-the-money put and sell the put below it.
        # Replace the error line below with these three lines:
        #     kind = :put;
        #     buy_strike = at_the_money;
        #     sell_strike = at_the_money - distance;
        error("Complete vertical_spread_order: buy the at-the-money put and sell the put below it.");
    elseif spread == "bull_put"
        # TODO 5: Sell the at-the-money put and buy the put below it.
        # Replace the error line below with these three lines:
        #     kind = :put;
        #     buy_strike = at_the_money - distance;
        #     sell_strike = at_the_money;
        error("Complete vertical_spread_order: sell the at-the-money put and buy the put below it.");
    elseif spread == "bear_call"
        # TODO 6: Sell the at-the-money call and buy the call above it.
        # Replace the error line below with these three lines:
        #     kind = :call;
        #     buy_strike = at_the_money + distance;
        #     sell_strike = at_the_money;
        error("Complete vertical_spread_order: sell the at-the-money call and buy the call above it.");
    else
        throw(ArgumentError("The spread $(spread) is not bull_call, bear_put, bull_put, or bear_call."));
    end

    return (kind = kind, buy_strike = buy_strike, sell_strike = sell_strike);
end

"""
    ewls_update(state::Vector{Float64}, g_i::Float64, g_m::Float64, δ::Float64) -> Vector{Float64}

Update the exponentially weighted least squares sums of one stock with the growth rates of one new day. The
fund regresses the growth rate `g_i` of the stock on the growth rate `g_m` of the market, and gives each day
the weight `δ` times the weight of the day after it, so old days count less. The six sums hold
everything the regression needs, and `ewls_estimates` in `src/Estimates.jl` turns them into the estimates
`α`, `β`, and `σ_ε` of the stock.

### Arguments

- `state`: The six sums before the new day, `[Sw, Swx, Swy, Swxx, Swxy, Swyy]`. Here `x` is the growth rate of
  the market and `y` is the growth rate of the stock.
- `g_i`: The growth rate of the stock on the new day (1/yr).
- `g_m`: The growth rate of the market on the new day (1/yr).
- `δ`: The weight that the sums keep for one day (dimensionless), between `0` and `1`.

### Returns

- `new_state`: The six sums after the new day, in the same order as `state`. The input `state` does not change.

### Method

Each sum is `δ` times the old sum, plus the new day's term: `1` for `Sw`, `g_m` for `Swx`, `g_i` for `Swy`,
`g_m²` for `Swxx`, `g_i g_m` for `Swxy`, and `g_i²` for `Swyy`.

### Course references

- Course topic: exponentially weighted least squares and adaptive estimates of the single-index model.
"""
function ewls_update(state::Vector{Float64}, g_i::Float64, g_m::Float64, δ::Float64)::Vector{Float64}

    # Start the new sums as a list of six zeros -
    new_state = zeros(6);

    # Weight the old sums by δ and add the terms of the new day -
    # TODO 1: Set Sw to δ times the old Sw, plus 1.
    # Replace the error line below with this line:
    #     new_state[1] = δ * state[1] + 1.0;
    error("Complete ewls_update: set Sw to δ times the old Sw, plus 1.");
    # TODO 2: Set Swx to δ times the old Swx, plus g_m.
    # Replace the error line below with this line:
    #     new_state[2] = δ * state[2] + g_m;
    error("Complete ewls_update: set Swx to δ times the old Swx, plus g_m.");
    # TODO 3: Set Swy to δ times the old Swy, plus g_i.
    # Replace the error line below with this line:
    #     new_state[3] = δ * state[3] + g_i;
    error("Complete ewls_update: set Swy to δ times the old Swy, plus g_i.");
    # TODO 4: Set Swxx to δ times the old Swxx, plus g_m².
    # Replace the error line below with this line:
    #     new_state[4] = δ * state[4] + g_m^2;
    error("Complete ewls_update: set Swxx to δ times the old Swxx, plus g_m².");
    # TODO 5: Set Swxy to δ times the old Swxy, plus g_i g_m.
    # Replace the error line below with this line:
    #     new_state[5] = δ * state[5] + g_i * g_m;
    error("Complete ewls_update: set Swxy to δ times the old Swxy, plus g_i g_m.");
    # TODO 6: Set Swyy to δ times the old Swyy, plus g_i².
    # Replace the error line below with this line:
    #     new_state[6] = δ * state[6] + g_i^2;
    error("Complete ewls_update: set Swyy to δ times the old Swyy, plus g_i².");

    return new_state;
end

"""
    bab_weights(β::Vector{Float64}) -> NamedTuple

Find the weights of the two baskets of the betting against beta sleeve. The low β basket holds the stocks
whose market sensitivity ranks below the middle rank, and the high β basket holds the stocks above it. Each
stock weighs in proportion to its distance from the middle rank, and the weights of each basket add to `1.0`.

### Arguments

- `β`: The market sensitivity of each stock. Stocks with the same `β` keep the order they have in `β`.

### Returns

- A named tuple `(w_low, w_high)`: the weight of each stock in the low β basket, and in the high β basket,
  in the order of `β`. When `β` has fewer than two stocks, every weight is `0.0`.

### Method

The rank `z[i]` of stock `i` is its position when the stocks are sorted by `β`, with `1` for the lowest.
With `z̄` the mean rank, the scale `k = 2 / Σ |z[i] - z̄|` makes the weights of each basket add to `1.0`.
Stock `i` gets the high β weight `k (z[i] - z̄)` when `z[i] > z̄`, and the low β weight `k (z̄ - z[i])` when
`z[i] < z̄`. The `sortperm(β)` call lists the stocks from the lowest `β` to the highest.

### Course references

- Course topic: betting against beta, and the rank weights of Frazzini and Pedersen.
"""
function bab_weights(β::Vector{Float64})::NamedTuple

    # With fewer than two stocks, no stock ranks above or below another -
    n = length(β);
    w_low = zeros(n);
    w_high = zeros(n);
    if n < 2
        return (w_low = w_low, w_high = w_high);
    end

    # Rank the stocks by β: the stock with the lowest β has rank 1 -
    order = sortperm(β);
    z = zeros(n);
    for r ∈ 1:n
        # TODO 1: Set the rank of the stock at position r of the sorted list to r.
        # Replace the error line below with this line:
        #     z[order[r]] = r;
        error("Complete bab_weights: set the rank of the stock at position r of the sorted list to r.");
    end

    # Find the mean rank, and the scale that makes each basket add to 1.0 -
    z_bar = 0.0;
    for i ∈ 1:n
        z_bar = z_bar + z[i];
    end
    z_bar = z_bar / n;
    total = 0.0;
    for i ∈ 1:n
        total = total + abs(z[i] - z_bar);
    end
    k = 2.0 / total;

    # Weigh each stock by its distance from the mean rank -
    for i ∈ 1:n
        if z[i] > z_bar
            # TODO 2: Set the high β weight of the stock to k times its distance above the mean rank.
            # Replace the error line below with this line:
            #     w_high[i] = k * (z[i] - z_bar);
            error("Complete bab_weights: set the high β weight of the stock to k times its distance above the mean rank.");
        elseif z[i] < z_bar
            # TODO 3: Set the low β weight of the stock to k times its distance below the mean rank.
            # Replace the error line below with this line:
            #     w_low[i] = k * (z_bar - z[i]);
            error("Complete bab_weights: set the low β weight of the stock to k times its distance below the mean rank.");
        end
    end

    return (w_low = w_low, w_high = w_high);
end

"""
    wheel_next(stage::String, assigned::Bool, called_away::Bool, has_open_option::Bool) -> String

Find the next stage of the wheel. The wheel sells a cash-secured put. When the put is assigned, the fund owns
the shares and sells a covered call. When the shares are called away, the wheel starts again with a put.

### Arguments

- `stage`: The stage today: `"sell put"`, `"hold put"`, `"sell call"`, or `"hold call"`.
- `assigned`: `true` when the put was assigned today, so that the fund now owns the shares.
- `called_away`: `true` when the call was exercised today, so that the fund no longer owns the shares.
- `has_open_option`: `true` when the fund holds an open option after today's trades.

### Returns

- The next stage, as one of the four stage names.

### Errors

- An `ArgumentError` when `stage` is not one of the four stage names.

### Method

In `"sell put"` and `"sell call"`, the stage moves to the matching hold stage once an option is open, and
stays the same otherwise. In `"hold put"`, an assigned put moves the stage to `"sell call"`, an open option
keeps the stage, and an expired put moves the stage back to `"sell put"`. In `"hold call"`, shares called
away move the stage to `"sell put"`, an open option keeps the stage, and an expired call moves the stage back
to `"sell call"`.

### Course references

- Course topic: the wheel strategy: cash-secured puts, assignment, and covered calls.
"""
function wheel_next(stage::String, assigned::Bool, called_away::Bool, has_open_option::Bool)::String

    # Start with the stage staying the same -
    next_stage = stage;

    # Move to the next stage by the rule of the stage -
    if stage == "sell put"
        # TODO 1: Move to "hold put" when the fund has an open option.
        # Replace the error line below with these three lines:
        #     if has_open_option
        #         next_stage = "hold put";
        #     end
        error("Complete wheel_next: move to 'hold put' when the fund has an open option.");
    elseif stage == "hold put"
        # TODO 2: Move to "sell call" when the put was assigned, stay when an option is open, and otherwise move to "sell put".
        # Replace the error line below with these five lines:
        #     if assigned
        #         next_stage = "sell call";
        #     elseif !has_open_option
        #         next_stage = "sell put";
        #     end
        error("Complete wheel_next: move to 'sell call' when the put was assigned, stay when an option is open, and otherwise move to 'sell put'.");
    elseif stage == "sell call"
        # TODO 3: Move to "hold call" when the fund has an open option.
        # Replace the error line below with these three lines:
        #     if has_open_option
        #         next_stage = "hold call";
        #     end
        error("Complete wheel_next: move to 'hold call' when the fund has an open option.");
    elseif stage == "hold call"
        # TODO 4: Move to "sell put" when the shares were called away, stay when an option is open, and otherwise move to "sell call".
        # Replace the error line below with these five lines:
        #     if called_away
        #         next_stage = "sell put";
        #     elseif !has_open_option
        #         next_stage = "sell call";
        #     end
        error("Complete wheel_next: move to 'sell put' when the shares were called away, stay when an option is open, and otherwise move to 'sell call'.");
    else
        throw(ArgumentError("The stage $(stage) is not sell put, hold put, sell call, or hold call."));
    end

    return next_stage;
end
