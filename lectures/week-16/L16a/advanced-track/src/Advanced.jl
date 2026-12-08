# Practicum Advanced, worked example: the 9 functions of this file are complete. The first 6 are the functions of the
# Standard track, and the last 3 are ewls_update, bab_weights, and wheel_next.
# The backtest, the stress test, and the paper test call these functions, as the settings in config/funds.toml choose:
#   - The equity sleeve, the part of the fund that holds stocks, gets its weights from minimum_variance_weights,
#     utility_weights, or bab_weights, as the equity setting chooses. The betting against beta sleeve calls bab_weights
#     on each pick day, a day on which the sleeve picks its stocks.
#   - The option sleeve builds its orders with covered_call_order, cash_secured_put_order, protective_put_order, or
#     vertical_spread_order, as the options setting chooses. The wheel calls wheel_next on each trading day to find its
#     next stage, and sizes its puts with cash_secured_put_order and its calls with covered_call_order.
#   - A fund with estimates = "updated" calls ewls_update after each trading day, to update the estimates of each stock.
#
# The functions, in the order of this file:
#   1. minimum_variance_weights   approximate long-only minimum variance weights
#   2. utility_weights            the weights of the utility basket
#   3. covered_call_order         the contracts and the strike of a covered call
#   4. cash_secured_put_order     the contracts and the strike of a cash-secured put
#   5. protective_put_order       the contracts and the strike of a protective put
#   6. vertical_spread_order      the kind and the two strikes of a vertical spread
#   7. ewls_update                the new sums of the exponentially weighted regression of one stock
#   8. bab_weights                the weights of the low β and the high β baskets
#   9. wheel_next                 the next stage of the wheel
#   After minimum_variance_weights, a commented-out function minimum_variance_weights_qp finds the exact long-only
#   minimum variance weights, for comparison.
#
# Names that several functions share, with their units:
#   β           Vector{Float64}  market sensitivity of each stock (dimensionless)
#   σ_ε         Vector{Float64}  residual risk of each stock (1/yr)
#   σ_m         Float64          risk of the market (1/yr)
#   γ           Vector{Float64}  preference weight of each stock, between -1 and 1 (dimensionless)
#   w           Vector{Float64}  weight of each stock; the weights are not negative and add to 1
#   shares      Float64          shares of the stock the fund holds
#   price       Float64          price of the stock (USD per share)
#   moneyness   Float64          the moneyness setting in config/funds.toml, such as 0.05 (the default). These
#                                examples and the practicum use a different convention from the lectures: moneyness
#                                is how far the strike sits from the price, as a fraction of the price. The lectures
#                                define moneyness as the ratio K/S of the strike K to the price S. The two relate as
#                                K/S = 1 + moneyness for a call and K/S = 1 - moneyness for a put, so the setting
#                                0.05 gives K/S = 1.05 for a call and K/S = 0.95 for a put
#   step        Float64          gap between two listed strikes (USD per share)
#   contracts   Int              number of option contracts, each on 100 shares
#   strike      Float64          strike of an option (USD per share)
#   state       Vector{Float64}  the six sums [Sw, Swx, Swy, Swxx, Swxy, Swyy] of the regression of one stock
#   g_i, g_m    Float64          growth rate of the stock and of the market on one day (1/yr)
#   δ           Float64          share of its weight that each old day keeps when one new day is added (dimensionless)
#   stage       String           "sell put", "hold put", "sell call", or "hold call"
#
# How to read a function of this file:
#   """ ... """                  the docstring: what the function computes, its arguments, what it returns, and an
#                                example
#   function f(x::Float64)::Int  starts the function f. Its argument x has the type Float64, and f returns an Int
#   return y                     ends the function and gives back the value y
#   end                          closes a function, a for loop, or an if-block
#   # text                       a comment for the reader, which Julia skips
#
# The types of values in this file:
#   Float64              a decimal number, such as 101.3
#   Int                  a whole number, such as 3
#   Vector{Float64}      a list of decimal numbers, such as [0.5, 1.0, 1.5]
#   String               text in double quotes, such as "bull_put"
#   Bool                 true or false
#   NamedTuple           a group of named values, such as (contracts = 2, strike = 107.0)
#
# Julia notes for this file:
#   x = 1.0;             stores the value 1.0 under the name x. The semicolon ends the line, and Julia runs the
#                        line the same way without it
#   x[i]                 entry i of the list x; the first entry is x[1]
#   Σ[i, j]              the entry in row i and column j of the matrix Σ
#   for i ∈ 1:n          runs the lines up to the matching end once for each i = 1, 2, ..., n
#   if, elseif, else     runs the lines under the first condition that is true, or the lines under else when no
#                        condition is true
#   a == b, a < b, a > b true when a equals b, is less than b, or is greater than b
#   x^2                  x squared
#   abs(x)               the size of x without its sign: abs(-1.5) is 1.5
#   length(x)            the number of entries of the list x
#   Float64[]            an empty list of decimal numbers
#   zeros(n)             a list of n zeros; zeros(n, n) is an n × n matrix of zeros
#   ones(n)              a list of n ones
#   inv(A)               the inverse of the matrix A
#   A * b                the matrix A times the list b
#   max(a, b)            the larger of a and b
#   floor(x), ceil(x)    round x down, or up, to a whole number: floor(2.5) is 2.0, and ceil(2.5) is 3.0
#   round(x)             rounds x to the nearest whole number
#   round(x, digits = 8) rounds x to 8 digits after the decimal point
#   Int(x)               turns a whole number stored as a decimal, such as 3.0, into the integer 3
#   sortperm(list)       the positions of the entries of list, from the smallest entry to the largest
#   (a = 1, b = 2)       a named tuple; the entry a of a named tuple t is read with t.a
#   :call, :put          symbols, which are names that stand for themselves
#   "text $(x)"          text with the value of x written into it
#   throw(ArgumentError(text))   stops the function with the message text
#   d["key"]             the value that the dictionary d stores under the text "key"
#   #= ... =#            a block comment: Julia skips every line from #= to =#
#
# How each function was completed: in the practicum's copy of this file, each TODO comment gives the exact code,
# and an error("Complete ...") line sits after the comment. In this copy, the code is written in short steps, one
# operation per line, with a comment on each step. Each function returns the same values as the practicum's
# completed function.
#
# The Course references at the end of each docstring name the course topic that does the same calculation.

"""
    minimum_variance_weights(β::Vector{Float64}, σ_ε::Vector{Float64}, σ_m::Float64) -> Vector{Float64}

Find approximate long-only minimum variance weights of a basket of stocks under the single-index model. The
single-index model gives the covariance of stocks `i` and `j` as `σ_m² β[i] β[j]`, plus the residual variance `σ_ε[i]²`
when `i` and `j` are the same stock. With `Σ` the covariance matrix and `1` a list of ones, the weights that minimize
the variance of the basket and add to `1` are `Σ⁻¹ 1` divided by the sum of its entries. The minimum variance sleeve
does not sell stocks short, so each negative weight is set to `0.0`, and the remaining weights are divided by their
sum once.

Setting the negative weights to `0.0` keeps the weights long-only, but in general the result does not have the
smallest variance of all long-only weights. The `minimum_variance_weights_qp(...)` function, commented out after this
function, solves the long-only problem exactly.

### Arguments

- `β`: The market sensitivity of each stock (dimensionless).
- `σ_ε`: The residual risk of each stock (1/yr), one entry per stock.
- `σ_m`: The risk of the market (1/yr).

### Returns

- `w`: The weight of each stock, in the order of `β`. The weights are not negative and add to `1.0`.
  An empty `β` gives an empty `w`.

### Method

The function builds `Σ` entry by entry: the market part `σ_m² β[i] β[j]` for every pair of stocks, and the residual
part `σ_ε[i]²` added on the diagonal. The function then solves the linear equations `Σ x = 1` for `x` by multiplying
the inverse matrix `Σ⁻¹` by the list of ones, and divides each entry of `x` by the sum of `x`.

### Example

Three stocks have a `β` of `0.5`, `1.0`, and `2.0`, each stock has a residual risk of `0.20`, and the risk of the
market is `0.20`. The function gives the weights of the three stocks:

    w = minimum_variance_weights([0.5, 1.0, 2.0], [0.20, 0.20, 0.20], 0.20);

Before the negative weight is set to `0.0`, the weights are about `0.692`, `0.423`, and `-0.115`. The stock with a `β`
of `2.0` gets the weight `0.0`, and dividing the other two weights by their sum gives `w` of about
`[0.621, 0.379, 0.0]`. The exact long-only weights of these three stocks, from the `minimum_variance_weights_qp(...)`
function, are about `[0.667, 0.333, 0.0]`.

### Course references

- Course topic: the single-index model and the covariance matrix it implies.
- Course topic: the minimum variance portfolio.
- Course topic: the long-only minimum variance problem, a quadratic program, which this function approximates.
"""
function minimum_variance_weights(β::Vector{Float64}, σ_ε::Vector{Float64}, σ_m::Float64)::Vector{Float64}

    # An empty list of stocks has no weights -
    n = length(β);
    if n == 0
        return Float64[];
    end

    # Start the covariance matrix Σ as an n × n matrix of zeros -
    Σ = zeros(n, n);

    # Add the market part of the covariance of each pair of stocks. The outer loop picks the row i, and the inner loop
    # picks the column j, so the two loops visit every entry of Σ -
    for i ∈ 1:n
        for j ∈ 1:n
            # TODO 1: Set the entry in row i and column j of Σ to σ_m² β[i] β[j].
            Σ[i, j] = σ_m^2 * β[i] * β[j];
        end
    end

    # Add the residual variance σ_ε[i]² to each diagonal entry of Σ, the entry in row i and column i -
    for i ∈ 1:n
        # TODO 2: Add the residual variance σ_ε[i]² to the diagonal entry of Σ.
        Σ[i, i] = Σ[i, i] + σ_ε[i]^2;
    end

    # Solve the linear equations Σ x = 1 for x: multiply the inverse of Σ by the list of ones -
    # TODO 3: Solve Σ x = 1 for x.
    right_side = ones(n);                           # the right-hand side 1, a list of n ones
    Σ_inverse = inv(Σ);                             # the inverse matrix Σ⁻¹
    x = Σ_inverse * right_side;                     # the solution x = Σ⁻¹ 1

    # Add up the entries of x -
    x_sum = 0.0;
    for i ∈ 1:n
        x_sum = x_sum + x[i];
    end

    # Divide each entry of x by that sum, so that the weights add to 1 -
    w = zeros(n);
    for i ∈ 1:n
        # TODO 4: Divide x[i] by the sum of x.
        w[i] = x[i] / x_sum;
    end

    # Set each negative weight to 0.0, because this sleeve does not sell stocks short -
    for i ∈ 1:n
        if w[i] < 0.0
            # TODO 5: Set the negative weight to 0.0.
            w[i] = 0.0;
        end
    end

    # Add up the weights that remain -
    w_sum = 0.0;
    for i ∈ 1:n
        w_sum = w_sum + w[i];
    end

    # Divide each weight by that sum, once, so that the weights add to 1 again -
    if w_sum > 0.0
        for i ∈ 1:n
            w[i] = w[i] / w_sum;
        end
    end

    return w;
end

# The minimum_variance_weights(...) function approximates the long-only minimum variance weights. The function
# minimum_variance_weights_qp(...), between the lines #= and =# after this comment, solves the long-only problem
# exactly with the course package VLQuantitativeFinancePackage. To compare the two sets of weights, delete the line #=
# and the line =#, start Julia in the folder that holds Include.jl with julia --project=. --startup-file=no, load the
# code with include("Include.jl"), and call both functions with the same arguments. Keep the
# minimum_variance_weights(...) function as it is: the backtest, the stress test, and the paper test call that
# function, and check_submission.jl checks that function against the weights of the approximation.
#=
"""
    minimum_variance_weights_qp(β::Vector{Float64}, σ_ε::Vector{Float64}, σ_m::Float64) -> Vector{Float64}

Find the exact long-only minimum variance weights of a basket of stocks under the single-index model. The function
solves the quadratic program that minimizes the variance of the basket, with weights that are not negative and add to
`1`. The `solve(...)` function of the course package VLQuantitativeFinancePackage solves the quadratic program with
JuMP and MadNLP.

### Arguments

- `β`: The market sensitivity of each stock (dimensionless).
- `σ_ε`: The residual risk of each stock (1/yr), one entry per stock.
- `σ_m`: The risk of the market (1/yr).

### Returns

- `w`: The weight of each stock, in the order of `β`. The weights are not negative and add to `1.0`.
  An empty `β` gives an empty `w`.

### Method

The function builds the covariance matrix `Σ` the same way as the `minimum_variance_weights(...)` function. The
`build(...)` function of the course package makes the problem, and the `solve(...)` function minimizes the variance
`w' Σ w`, with each weight between `0.0` and `1.0` and the weights adding to `1.0`. MadNLP stops within a small
tolerance, so a weight can come back a tiny amount below `0.0`, and the function sets each such weight to `0.0`.

### Example

Three stocks have a `β` of `0.5`, `1.0`, and `2.0`, each stock has a residual risk of `0.20`, and the risk of the
market is `0.20`, as in the example of the `minimum_variance_weights(...)` function. The function gives the weights of
the three stocks:

    w = minimum_variance_weights_qp([0.5, 1.0, 2.0], [0.20, 0.20, 0.20], 0.20);

The weights `w` are about `[0.667, 0.333, 0.0]`. For the same stocks, the `minimum_variance_weights(...)` function
gives about `[0.621, 0.379, 0.0]`, and the variance of those weights is about 0.5% larger.

### Course references

- Course topic: the long-only minimum variance problem, a quadratic program.
"""
function minimum_variance_weights_qp(β::Vector{Float64}, σ_ε::Vector{Float64}, σ_m::Float64)::Vector{Float64}

    # An empty list of stocks has no weights -
    n = length(β);
    if n == 0
        return Float64[];
    end

    # Build the covariance matrix Σ of the single-index model, as in the minimum_variance_weights(...) function -
    Σ = zeros(n, n);
    for i ∈ 1:n
        for j ∈ 1:n
            Σ[i, j] = σ_m^2 * β[i] * β[j];
        end
    end
    for i ∈ 1:n
        Σ[i, i] = Σ[i, i] + σ_ε[i]^2;
    end

    # Set the bounds of each weight: column 1 holds the lower bound 0.0, and column 2 holds the upper bound 1.0 -
    bounds = zeros(n, 2);
    for i ∈ 1:n
        bounds[i, 2] = 1.0;
    end

    # The problem also takes a growth floor: the weights must meet μ' w ≥ R. This sleeve has no growth floor, so μ is
    # a list of zeros and R is 0.0, and every set of weights meets the constraint 0 ≥ 0 -
    μ = zeros(n);
    R = 0.0;

    # Start the solver at equal weights -
    initial = zeros(n);
    for i ∈ 1:n
        initial[i] = 1.0 / n;
    end

    # Build the problem from a named tuple of its inputs -
    inputs = (Σ = Σ, μ = μ, bounds = bounds, initial = initial, R = R);
    problem = build(MyMarkowitzRiskyAssetOnlyPortfolioChoiceProblem, inputs);

    # Solve the problem. The solve(...) function adds the constraint that the weights add to 1.0, and stops with an
    # error when MadNLP does not find the minimum -
    solution = solve(problem);
    w = solution["argmax"];                         # the key "argmax" holds the weights with the smallest variance

    # MadNLP can return a weight a tiny amount below 0.0, such as -0.00000001. Set each such weight to 0.0 -
    for i ∈ 1:n
        if w[i] < 0.0
            w[i] = 0.0;
        end
    end

    return w;
end
=#

"""
    utility_weights(γ::Vector{Float64}) -> Vector{Float64}

Find the weights of the utility basket. An investor with Cobb–Douglas utility puts a share of the wealth in stock `i`
equal to the positive part `max(γ[i], 0)` of its preference weight, divided by the sum of the positive parts of all
the stocks. The preference weight `γ[i]` of a stock is a number between -1 and 1, and a stock whose preference weight
is not positive gets the weight `0.0`.

### Arguments

- `γ`: The preference weight of each stock, between `-1` and `1` (dimensionless).

### Returns

- `w`: The weight of each stock, in the order of `γ`. The weights are not negative and add to `1.0`.
  When no preference weight is positive, every weight is `0.0`, and the sleeve holds cash.

### Method

The function replaces each negative preference weight with `0.0`, adds up the results, and divides each result by
that sum.

### Example

Three stocks have the preference weights `0.75`, `-0.2`, and `0.25`. The function gives their weights:

    w = utility_weights([0.75, -0.2, 0.25]);

The weights `w` are `[0.75, 0.0, 0.25]`. The second stock has a negative preference weight, so its weight is `0.0`.
The positive parts `0.75` and `0.25` add to `1.0`, so the other two weights equal their preference weights.

### Course references

- Course topic: Cobb–Douglas utility and the share of wealth in each asset.
"""
function utility_weights(γ::Vector{Float64})::Vector{Float64}

    # Keep the positive part of each preference weight. The larger of γ[i] and 0.0 is γ[i] when γ[i] is positive,
    # and 0.0 otherwise -
    n = length(γ);
    positive = zeros(n);
    for i ∈ 1:n
        # TODO 1: Set positive[i] to the larger of γ[i] and 0.0.
        positive[i] = max(γ[i], 0.0);
    end

    # Add up the positive parts -
    total = 0.0;
    for i ∈ 1:n
        total = total + positive[i];
    end

    # Divide each positive part by the sum. When the sum is zero, every weight stays 0.0 -
    w = zeros(n);
    if total > 0.0
        for i ∈ 1:n
            # TODO 2: Divide positive[i] by the sum of the positive parts.
            w[i] = positive[i] / total;
        end
    end

    return w;
end

"""
    covered_call_order(shares::Float64, price::Float64, moneyness::Float64, step::Float64) -> NamedTuple

Find the order of a covered call: the contracts to sell, and the strike. One contract covers 100 shares, so the fund
sells one call for each 100 shares it holds. The fund sells the call out of the money: the strike is above the price,
so the buyer of the call takes the shares only if the price rises above the strike. The target strike is
`price * (1 + moneyness)`, so `moneyness = 0.05` puts the target strike at 105% of the price. The function rounds the
target strike up to the next listed strike.

### Arguments

- `shares`: The shares of the stock the fund holds.
- `price`: The price of the stock (USD per share).
- `moneyness`: How far the strike is above the price, as a fraction of the price, such as `0.05` for 5%. The
  `moneyness` line of the fund in `config/funds.toml` sets it.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(contracts, strike)`: the number of contracts, which is a whole number, and the strike
  (USD per share).

### Method

The number of contracts is the number of whole groups of 100 shares. For the strike, the function computes the target
strike `price * (1 + moneyness)`, counts the target strike in strike steps, rounds up to a whole number of steps, and
multiplies by `step`. Before rounding up, the function rounds to 8 decimal places, because a computer stores some
decimal numbers with a tiny error: `100 * 1.1` comes out as `110.00000000000001`, which would round up to `111`
instead of `110`.

### Example

The fund holds 250 shares of a stock whose price is USD 101.30. The moneyness is `0.05`, and the stock lists a
strike every USD 1.00. The function gives the order:

    result = covered_call_order(250.0, 101.30, 0.05, 1.0);

The result is `(contracts = 2, strike = 107.0)`. The 250 shares cover 2 contracts, and the target strike
101.30 × 1.05 = 106.365 rounds up to the listed strike 107.0. The entries are read with `result.contracts` and
`result.strike`.

### Course references

- Course topic: covered calls.
"""
function covered_call_order(shares::Float64, price::Float64, moneyness::Float64, step::Float64)::NamedTuple

    # Count the whole contracts that the shares cover. One contract covers 100 shares -
    # TODO 1: Count the whole groups of 100 shares.
    groups = shares / 100.0;                        # the groups of 100 shares, such as 2.5 for 250 shares
    whole_groups = floor(groups);                   # round down to a whole number, such as 2.0
    contracts = Int(whole_groups);                  # the same number as an integer, such as 2

    # Find the strike. The fund sells the call out of the money: the strike is above the price, so the buyer of the
    # call takes the shares only if the price rises above the strike. With moneyness = 0.05, the target strike is 1.05
    # times the price, 5% above the price. The listed strikes are whole multiples of step, so the target strike is
    # rounded up to the next listed strike -
    # TODO 2: Round the target strike up to the next listed strike.
    fraction = 1.0 + moneyness;                     # the target strike as a fraction of the price, such as 1.05
    target = price * fraction;                      # the target strike (USD per share)
    target_steps = target / step;                   # the target strike, counted in strike steps

    # A computer stores some decimal numbers with a tiny error: 100 * 1.1 comes out as 110.00000000000001, which would
    # round up to 111 instead of 110. Rounding to 8 decimal places first removes that error -
    clean_steps = round(target_steps, digits = 8);  # remove the computer's tiny error
    whole_steps = ceil(clean_steps);                # round up to a whole number of steps
    strike = whole_steps * step;                    # the listed strike (USD per share)

    return (contracts = contracts, strike = strike);
end

"""
    cash_secured_put_order(collateral::Float64, price::Float64, moneyness::Float64, step::Float64) -> NamedTuple

Find the order of a cash-secured put: the strike, and the contracts to sell. The fund sells the put out of the money:
the strike is below the price, so the buyer of the put sells the shares to the fund only if the price falls below the
strike. The target strike is `price * (1 - moneyness)`, so `moneyness = 0.05` puts the target strike at 95% of the
price. The function rounds the target strike down to the next listed strike. The fund keeps enough collateral to buy
100 shares at the strike for each contract it sells.

### Arguments

- `collateral`: The money the fund sets aside to secure the puts on this stock (USD).
- `price`: The price of the stock (USD per share).
- `moneyness`: How far the strike is below the price, as a fraction of the price, such as `0.05` for 5%. The
  `moneyness` line of the fund in `config/funds.toml` sets it.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(contracts, strike)`: the number of contracts, which is a whole number, and the strike
  (USD per share). A strike that is not positive gives `0` contracts.

### Method

The function computes the target strike `price * (1 - moneyness)`, counts the target strike in strike steps, rounds
down to a whole number of steps, and multiplies by `step`. As in `covered_call_order(...)`, the function first rounds to
8 decimal places to remove the tiny error of computer arithmetic. One contract needs `100 * strike` dollars, so the
number of contracts is the whole number of times that amount fits in `collateral`.

### Example

The fund sets aside USD 10,000 for the puts on a stock whose price is USD 27.40. The moneyness is `0.05`, and the
stock lists a strike every USD 1.00. The function gives the order:

    result = cash_secured_put_order(10000.0, 27.40, 0.05, 1.0);

The result is `(contracts = 3, strike = 26.0)`. The target strike 27.40 × 0.95 = 26.03 rounds down to the listed
strike 26.0. One contract needs USD 2,600, and USD 10,000 secures 3 whole contracts.

### Course references

- Course topic: cash-secured puts.
"""
function cash_secured_put_order(collateral::Float64, price::Float64, moneyness::Float64, step::Float64)::NamedTuple

    # Find the strike. The fund sells the put out of the money: the strike is below the price, so the buyer of the put
    # sells the shares to the fund only if the price falls below the strike. With moneyness = 0.05, the target strike
    # is 0.95 times the price, 5% below the price. The listed strikes are whole multiples of step, so the target strike
    # is rounded down to the next listed strike -
    # TODO 1: Round the target strike down to the next listed strike.
    fraction = 1.0 - moneyness;                     # the target strike as a fraction of the price, such as 0.95
    target = price * fraction;                      # the target strike (USD per share)
    target_steps = target / step;                   # the target strike, counted in strike steps
    clean_steps = round(target_steps, digits = 8);  # remove the computer's tiny error, as in covered_call_order
    whole_steps = floor(clean_steps);               # round down to a whole number of steps
    strike = whole_steps * step;                    # the listed strike (USD per share)

    # Count the contracts that the collateral secures. A strike that is not positive secures no contracts -
    contracts = 0;
    if strike > 0.0
        # TODO 2: Count the whole contracts that the collateral secures.
        cost = 100.0 * strike;                      # the cash that buys 100 shares at the strike (USD)
        ratio = collateral / cost;                  # the contracts the collateral pays for, such as 3.85
        whole_ratio = floor(ratio);                 # round down to a whole number, such as 3.0
        contracts = Int(whole_ratio);               # the same number as an integer, such as 3
    end

    return (contracts = contracts, strike = strike);
end

"""
    protective_put_order(hedge_value::Float64, hedge_β::Float64, price::Float64, moneyness::Float64,
        step::Float64) -> NamedTuple

Find the order of a protective put: the contracts to buy, and the strike. The hedge is the security whose puts the
fund buys: SPY, which protects the whole equity sleeve, or a stock, which protects its own shares. The contracts cover
the market exposure of the stocks the fund protects. The put pays the fund when the price of the hedge falls below
the strike. The target strike is `price * (1 - moneyness)`, so `moneyness = 0.05` puts the target strike at 95% of the
price, and the put protects against a fall of more than 5%. The function rounds the target strike down to the next
listed strike.

### Arguments

- `hedge_value`: The value of the stocks to protect (USD).
- `hedge_β`: The market sensitivity of the stocks to protect (dimensionless). The fund passes `1.0` when the hedge is
  the stock itself.
- `price`: The price of the hedge (USD per share).
- `moneyness`: How far the strike is below the price, as a fraction of the price, such as `0.05` for 5%. The
  `moneyness` line of the fund in `config/funds.toml` sets it.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(contracts, strike)`: the number of contracts, which is a whole number, and the strike
  (USD per share). When the market exposure is negative, the number of contracts is `0`.

### Method

The market exposure of the stocks is `hedge_β * hedge_value` dollars, and one contract covers `100 * price` dollars
of the hedge. The number of contracts is the ratio of the two, rounded to the nearest whole number. The strike is the
target strike `price * (1 - moneyness)`, rounded down to a listed strike as in `cash_secured_put_order(...)`.

### Example

The equity sleeve is worth USD 120,000, its market sensitivity is `0.9`, and the fund protects it with SPY puts.
The price of SPY is USD 600.00, the moneyness is `0.05`, and SPY lists a strike every USD 5.00. The function gives
the order:

    result = protective_put_order(120000.0, 0.9, 600.0, 0.05, 5.0);

The result is `(contracts = 2, strike = 570.0)`. The market exposure is 0.9 × 120,000 = USD 108,000, one contract
covers 100 × 600 = USD 60,000 of SPY, and the ratio 1.8 rounds to 2 contracts. The target strike 600 × 0.95 = 570 is
a listed strike.

### Course references

- Course topic: protective puts and hedging the market risk of a portfolio.
"""
function protective_put_order(hedge_value::Float64, hedge_β::Float64, price::Float64, moneyness::Float64,
    step::Float64)::NamedTuple

    # Count the contracts that cover the market exposure of the stocks -
    # TODO 1: Round the market exposure over the value of one contract to a whole number.
    exposure = hedge_β * hedge_value;               # the market exposure of the stocks (USD)
    contract_value = 100.0 * price;                 # the value of the hedge that one contract covers (USD)
    ratio = exposure / contract_value;              # the contracts that cover the exposure, such as 1.8
    whole_ratio = round(ratio);                     # round to the nearest whole number, such as 2.0
    contracts = Int(whole_ratio);                   # the same number as an integer, such as 2

    # A negative market exposure buys no puts -
    if contracts < 0
        contracts = 0;
    end

    # Find the strike. The put pays the fund when the price of the hedge falls below the strike. With moneyness = 0.05,
    # the target strike is 0.95 times the price, 5% below the price, so the put protects against a fall of more than
    # 5%. The listed strikes are whole multiples of step, so the target strike is rounded down to the next listed
    # strike -
    # TODO 2: Round the target strike down to the next listed strike.
    fraction = 1.0 - moneyness;                     # the target strike as a fraction of the price, such as 0.95
    target = price * fraction;                      # the target strike (USD per share)
    target_steps = target / step;                   # the target strike, counted in strike steps
    clean_steps = round(target_steps, digits = 8);  # remove the computer's tiny error, as in covered_call_order
    whole_steps = floor(clean_steps);               # round down to a whole number of steps
    strike = whole_steps * step;                    # the listed strike (USD per share)

    return (contracts = contracts, strike = strike);
end

"""
    vertical_spread_order(price::Float64, width::Float64, spread::String, step::Float64) -> NamedTuple

Find the kind and the two strikes of a vertical spread. The spread buys one option and sells another option of the
same kind. One of the two strikes is at the money, the listed strike nearest the price, and the other strike is about
`width` of the price away.

### Arguments

- `price`: The price of the stock (USD per share).
- `width`: The target distance between the two strikes, as a fraction of the price.
- `spread`: The name of the spread: `"bull_call"`, `"bear_put"`, `"bull_put"`, or `"bear_call"`.
- `step`: The gap between two listed strikes (USD per share).

### Returns

- A named tuple `(kind, buy_strike, sell_strike)`: the kind of option, `:call` or `:put`, the strike of the option
  the fund buys, and the strike of the option the fund sells (USD per share).

### Errors

- An `ArgumentError` when `spread` is not one of the four names.

### Method

A bull call spread buys the at-the-money call and sells a call above it. A bear put spread buys the at-the-money put
and sells a put below it. A bull put spread sells the at-the-money put and buys a put below it. A bear call spread
sells the at-the-money call and buys a call above it. The at-the-money strike is the price rounded to the nearest
listed strike. The distance between the two strikes is the width in dollars, `width * price`, rounded to a whole
number of strike steps, and at least one step.

### Example

The fund opens a bull put spread on a stock whose price is USD 101.30. The width is `0.05`, and the stock lists a
strike every USD 1.00. The function gives the two strikes:

    result = vertical_spread_order(101.30, 0.05, "bull_put", 1.0);

The result is `(kind = :put, buy_strike = 96.0, sell_strike = 101.0)`. The at-the-money strike is 101.0, and the
width 0.05 × 101.30 = USD 5.065 rounds to 5 steps of USD 1.00. The fund sells the put at 101.0 and buys the put
at 96.0.

### Course references

- Course topic: vertical spreads: bull call, bear put, bull put, and bear call spreads.
"""
function vertical_spread_order(price::Float64, width::Float64, spread::String, step::Float64)::NamedTuple

    # Find the at-the-money strike, the listed strike nearest the price -
    # TODO 1: Round the price to the nearest listed strike.
    price_steps = price / step;                     # the price, counted in strike steps
    nearest_steps = round(price_steps);             # round to the nearest whole number of steps
    at_the_money = nearest_steps * step;            # the at-the-money strike (USD per share)

    # Find the distance between the two strikes, as a whole number of strike steps -
    # TODO 2: Round the width in dollars to a whole number of steps, and use at least one step.
    width_dollars = width * price;                  # the target distance between the strikes (USD per share)
    width_steps = width_dollars / step;             # the target distance, counted in strike steps
    whole_steps = round(width_steps);               # round to the nearest whole number of steps
    distance_steps = max(1.0, whole_steps);         # use at least one step
    distance = distance_steps * step;               # the distance between the strikes (USD per share)

    # Give the kind and the two strikes a starting value. Each of the four spreads in the if-block replaces the three
    # values -
    kind = :call;
    buy_strike = at_the_money;
    sell_strike = at_the_money;

    # Set the kind and the two strikes of the spread. A spread name that is not one of the four stops the function
    # with an error -
    if spread == "bull_call"
        # TODO 3: Buy the at-the-money call and sell the call above it.
        kind = :call;
        buy_strike = at_the_money;
        sell_strike = at_the_money + distance;
    elseif spread == "bear_put"
        # TODO 4: Buy the at-the-money put and sell the put below it.
        kind = :put;
        buy_strike = at_the_money;
        sell_strike = at_the_money - distance;
    elseif spread == "bull_put"
        # TODO 5: Sell the at-the-money put and buy the put below it.
        kind = :put;
        buy_strike = at_the_money - distance;
        sell_strike = at_the_money;
    elseif spread == "bear_call"
        # TODO 6: Sell the at-the-money call and buy the call above it.
        kind = :call;
        buy_strike = at_the_money + distance;
        sell_strike = at_the_money;
    else
        throw(ArgumentError("The spread $(spread) is not bull_call, bear_put, bull_put, or bear_call."));
    end

    return (kind = kind, buy_strike = buy_strike, sell_strike = sell_strike);
end

"""
    ewls_update(state::Vector{Float64}, g_i::Float64, g_m::Float64, δ::Float64) -> Vector{Float64}

Update the exponentially weighted least squares sums of one stock with the growth rates of one new day. The fund
regresses the growth rate `g_i` of the stock on the growth rate `g_m` of the market, and gives each day the weight `δ`
times the weight of the day after it, so old days count less. The six sums hold everything the regression needs, and
the `ewls_estimates(...)` function in `src/Estimates.jl` turns them into the estimates `α`, `β`, and `σ_ε` of the
stock.

### Arguments

- `state`: The six sums before the new day, `[Sw, Swx, Swy, Swxx, Swxy, Swyy]`. Here `x` is the growth rate of the
  market, `y` is the growth rate of the stock, and `w` is the weight of each day. For example, `Sw` is the sum of the
  weights of the days, and `Swxy` is the weighted sum of `x` times `y`.
- `g_i`: The growth rate of the stock on the new day (1/yr).
- `g_m`: The growth rate of the market on the new day (1/yr).
- `δ`: The share of its weight that each old day keeps when one new day is added (dimensionless), between `0` and
  `1`. The update in `src/Estimates.jl` sets `δ = 2^(-1/half_life)`, with the `half_life` of 63 trading days in
  `config/defaults.toml`, so `δ` is about `0.989`.

### Returns

- `new_state`: The six sums after the new day, in the same order as `state`. The input `state` does not change.

### Method

Each sum is `δ` times the old sum, plus the new day's term: `1` for `Sw`, `g_m` for `Swx`, `g_i` for `Swy`,
`g_m²` for `Swxx`, `g_i g_m` for `Swxy`, and `g_i²` for `Swyy`.

### Example

The six sums start at zero, and on the new day the growth rate of the stock is `0.5` and the growth rate of the
market is `0.25`. The function gives the new sums:

    new_state = ewls_update(zeros(6), 0.5, 0.25, 0.989);

The new sums `new_state` are `[1.0, 0.25, 0.5, 0.0625, 0.125, 0.25]`. Each sum equals the new day's term, because `δ`
times an old sum of zero is zero.

### Course references

- Course topic: exponentially weighted least squares and adaptive estimates of the single-index model.
"""
function ewls_update(state::Vector{Float64}, g_i::Float64, g_m::Float64, δ::Float64)::Vector{Float64}

    # Start the new sums as a list of six zeros -
    new_state = zeros(6);

    # Weight the old sums by δ and add the terms of the new day. In the lists state and new_state, entry 1 is Sw,
    # entry 2 is Swx, entry 3 is Swy, entry 4 is Swxx, entry 5 is Swxy, and entry 6 is Swyy -
    # TODO 1: Set Sw to δ times the old Sw, plus 1.
    new_state[1] = δ * state[1] + 1.0;
    # TODO 2: Set Swx to δ times the old Swx, plus g_m.
    new_state[2] = δ * state[2] + g_m;
    # TODO 3: Set Swy to δ times the old Swy, plus g_i.
    new_state[3] = δ * state[3] + g_i;
    # TODO 4: Set Swxx to δ times the old Swxx, plus g_m².
    new_state[4] = δ * state[4] + g_m^2;
    # TODO 5: Set Swxy to δ times the old Swxy, plus g_i g_m.
    new_state[5] = δ * state[5] + g_i * g_m;
    # TODO 6: Set Swyy to δ times the old Swyy, plus g_i².
    new_state[6] = δ * state[6] + g_i^2;

    return new_state;
end

"""
    bab_weights(β::Vector{Float64}) -> NamedTuple

Find the weights of the two baskets of the betting against beta sleeve. The function ranks the stocks by market
sensitivity. The low β basket holds the stocks that rank below the mean rank, the middle of the ranks `1` to `n`, and
the high β basket holds the stocks that rank above the mean rank. Each stock weighs in proportion to its distance from
the mean rank, and the weights of each basket add to `1.0`.

### Arguments

- `β`: The market sensitivity of each stock (dimensionless). Stocks with the same `β` keep the order they have in `β`.

### Returns

- A named tuple `(w_low, w_high)`: the weight of each stock in the low β basket, and in the high β basket, in the
  order of `β`. When `β` has fewer than two stocks, every weight is `0.0`.

### Method

The rank `z[i]` of stock `i` is its position when the stocks are sorted by `β`, with `1` for the lowest. The mean
rank is `z̄`, which the code names `z_bar`. With `total` the sum of the distances `|z[i] - z̄|` of all the stocks, the
scale `k = 2 / total` makes the weights of each basket add to `1.0`, because the distances above the mean rank and the
distances below the mean rank each add to half of `total`. Stock `i` gets the high β weight `k (z[i] - z̄)` when
`z[i] > z̄`, and the low β weight `k (z̄ - z[i])` when `z[i] < z̄`. The `sortperm(β)` call lists the positions of the
stocks in `β`, from the lowest `β` to the highest.

### Example

Four stocks have a `β` of `0.5`, `1.5`, `1.0`, and `0.8`. The function gives the weights of the two baskets:

    weights = bab_weights([0.5, 1.5, 1.0, 0.8]);

The ranks of the four stocks are 1, 4, 3, and 2, and the mean rank is 2.5. The distances from the mean rank add to
4.0, so the scale is `k = 0.5`. The low β weights `weights.w_low` are `[0.75, 0.0, 0.0, 0.25]`, and the high β weights
`weights.w_high` are `[0.0, 0.75, 0.25, 0.0]`.

### Course references

- Course topic: betting against beta, and the rank weights of Frazzini and Pedersen.
"""
function bab_weights(β::Vector{Float64})::NamedTuple

    # Start every weight at 0.0. With fewer than two stocks, no stock ranks above or below another -
    n = length(β);
    w_low = zeros(n);
    w_high = zeros(n);
    if n < 2
        return (w_low = w_low, w_high = w_high);
    end

    # Rank the stocks by β: the stock with the lowest β has rank 1. The sortperm(β) call lists the positions of the
    # stocks in β, from the lowest β to the highest -
    order = sortperm(β);
    z = zeros(n);
    for r ∈ 1:n
        # TODO 1: Set the rank of the stock at position r of the sorted list to r.
        stock = order[r];                           # the position in β of the stock with rank r
        z[stock] = r;                               # give that stock the rank r
    end

    # Find the mean rank z_bar: add up the ranks, and divide the sum by n -
    rank_sum = 0.0;
    for i ∈ 1:n
        rank_sum = rank_sum + z[i];
    end
    z_bar = rank_sum / n;

    # Add up the distances of the ranks from the mean rank -
    total = 0.0;
    for i ∈ 1:n
        distance = abs(z[i] - z_bar);               # the distance of the rank of stock i from the mean rank
        total = total + distance;
    end

    # Find the scale k. The distances above the mean rank and the distances below the mean rank each add to half of
    # total, so k = 2 / total makes the weights of each basket add to 1.0 -
    k = 2.0 / total;

    # Weigh each stock by its distance from the mean rank: a stock above the mean rank goes to the high β basket, and
    # a stock below the mean rank goes to the low β basket. A stock at the mean rank stays out of both baskets -
    for i ∈ 1:n
        if z[i] > z_bar
            # TODO 2: Set the high β weight of the stock to k times its distance above the mean rank.
            w_high[i] = k * (z[i] - z_bar);
        elseif z[i] < z_bar
            # TODO 3: Set the low β weight of the stock to k times its distance below the mean rank.
            w_low[i] = k * (z_bar - z[i]);
        end
    end

    return (w_low = w_low, w_high = w_high);
end

"""
    wheel_next(stage::String, assigned::Bool, called_away::Bool, has_open_option::Bool) -> String

Find the next stage of the wheel. The wheel sells a cash-secured put. When the put is assigned, the fund owns the
shares and sells a covered call. When the shares are called away, the wheel starts again with a put.

### Arguments

- `stage`: The stage today: `"sell put"`, `"hold put"`, `"sell call"`, or `"hold call"`.
- `assigned`: Whether the put was assigned today. The value `true` means that the fund now owns the shares.
- `called_away`: Whether the call was exercised today. The value `true` means that the fund no longer owns the shares.
- `has_open_option`: Whether the fund holds an open option after today's trades.

### Returns

- `next_stage`: The next stage, as one of the four stage names.

### Errors

- An `ArgumentError` when `stage` is not one of the four stage names.

### Method

In `"sell put"` and `"sell call"`, the stage moves to the matching hold stage once an option is open, and stays the
same otherwise. In `"hold put"`, an assigned put moves the stage to `"sell call"`, an open option keeps the stage, and
an expired put moves the stage back to `"sell put"`. In `"hold call"`, shares called away move the stage to
`"sell put"`, an open option keeps the stage, and an expired call moves the stage back to `"sell call"`.

### Example

The wheel is in the stage `"hold put"`, and the put was assigned today, so the fund now owns the shares and holds no
open option. The function gives the next stage:

    next_stage = wheel_next("hold put", true, false, false);

The next stage `next_stage` is `"sell call"`: the fund sells a covered call on the shares it now owns.

### Course references

- Course topic: the wheel strategy: cash-secured puts, assignment, and covered calls.
"""
function wheel_next(stage::String, assigned::Bool, called_away::Bool, has_open_option::Bool)::String

    # Start with the stage staying the same. A branch of the if-block changes next_stage only when the rule of the
    # stage moves the wheel -
    next_stage = stage;

    # Move to the next stage by the rule of the stage. A stage name that is not one of the four stops the function
    # with an error -
    if stage == "sell put"
        # TODO 1: Move to "hold put" when the fund has an open option.
        if has_open_option
            next_stage = "hold put";
        end
    elseif stage == "hold put"
        # TODO 2: Move to "sell call" when the put was assigned, stay when an option is open, and otherwise move to "sell put".
        if assigned
            next_stage = "sell call";
        elseif has_open_option == false
            next_stage = "sell put";
        end
    elseif stage == "sell call"
        # TODO 3: Move to "hold call" when the fund has an open option.
        if has_open_option
            next_stage = "hold call";
        end
    elseif stage == "hold call"
        # TODO 4: Move to "sell put" when the shares were called away, stay when an option is open, and otherwise move to "sell call".
        if called_away
            next_stage = "sell put";
        elseif has_open_option == false
            next_stage = "sell call";
        end
    else
        throw(ArgumentError("The stage $(stage) is not sell put, hold put, sell call, or hold call."));
    end

    return next_stage;
end
