# Practicum Standard: complete the 6 functions below.
# The backtest, the stress test, and the paper test call these functions. The weights of the equity sleeve come
# from minimum_variance_weights and utility_weights, and the option sleeve builds its orders with
# covered_call_order, cash_secured_put_order, protective_put_order, and vertical_spread_order.
#
# The functions, in the order of this file:
#   1. minimum_variance_weights   the weights of the minimum variance basket
#   2. utility_weights            the weights of the utility basket
#   3. covered_call_order         the contracts and the strike of a covered call
#   4. cash_secured_put_order     the contracts and the strike of a cash-secured put
#   5. protective_put_order       the contracts and the strike of a protective put
#   6. vertical_spread_order      the kind and the two strikes of a vertical spread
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
