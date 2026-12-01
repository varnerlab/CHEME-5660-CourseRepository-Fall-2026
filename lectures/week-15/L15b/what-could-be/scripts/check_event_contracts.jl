# L15b: check the event-contracts helpers in src/EventContracts.jl. Instructor only.
#
# Run from the repository root (about a minute, most of it loading the packages):
#
#   julia --project=. lectures/week-15/L15b/what-could-be/scripts/check_event_contracts.jl
#
# The checks:
#   1. The probability that team A wins matches the published examples of Polson and Stern (2015).
#   2. The prices: at a zero rate the discounted expected payoff equals the probability, a risk-averse buyer's
#      certainty-equivalent price is below the discounted expected payoff, a buyer with linear utility pays the
#      discounted expected payoff, and one contract reproduces the client's risk premium of the contingent-claims
#      notebook.
#   3. The Kelly fraction: zero with no edge, all of our wealth with a sure win, and the half-time bet of Polson and
#      Stern (2015). It maximizes the expected growth of wealth per game.
#   4. The Monte Carlo of the wealth: it starts at W₀, a zero bet keeps it there, the same seed gives the same paths,
#      and the median log wealth after 1,000 games is higher at the Kelly fraction than at twice it.

include(joinpath(@__DIR__, "..", "Packages.jl"));
include(joinpath(@__DIR__, "..", "src", "EventContracts.jl"));
using Test

@testset "event-contracts helpers" begin

    @testset "check 1: the probability that team A wins" begin
        @test event_probability(0.0, 13.5) == 0.5 # evenly matched teams
        @test isapprox(event_probability(4.0, 10.6), 0.65; atol = 0.005) # Polson and Stern: Φ(4/10.6) = Φ(0.38) = 0.65
        @test isapprox(event_probability(-4.0, 10.6), 0.353; atol = 0.001) # the Ravens' pregame probability, 0.353
        @test event_probability(7.0, 13.5) > event_probability(3.0, 13.5) # a larger expected margin wins more often
        @test_throws ArgumentError event_probability(3.0, 0.0) # the volatility must be positive
    end

    @testset "check 2: the prices a buyer would pay" begin
        @test discounted_expected_payoff(0.6, 0, 1) == 0.6 # no discounting at a zero rate
        @test discounted_expected_payoff(0.6, 0.04, 1.0) ≈ 0.6 * exp(-0.04)

        # a risk-averse buyer values the contracts below their discounted expected payoff -
        P = 0.6; # probability that team A wins
        w = 1000.0; # the buyer's other wealth at settlement (USD)
        T = 7 / 365; # one week until the contract settles (yr)
        gᵧ = 0.04; # risk-free rate (1/yr)
        p_EV = discounted_expected_payoff(P, gᵧ, T);
        @test certainty_equivalent_price(P, w, 3.0, 100; T = T, gᵧ = gᵧ) < p_EV
        @test certainty_equivalent_price(P, w, 1.0, 100; T = T, gᵧ = gᵧ) < p_EV # log utility is risk averse too

        # the certainty-equivalent price falls as the position grows -
        @test certainty_equivalent_price(P, w, 3.0, 200; T = T, gᵧ = gᵧ) < certainty_equivalent_price(P, w, 3.0, 100; T = T, gᵧ = gᵧ)

        # a buyer with linear utility (r̄ = 0) is risk neutral and pays the discounted expected payoff -
        @test isapprox(certainty_equivalent_price(P, w, 0.0, 100; T = T, gᵧ = gᵧ), p_EV; rtol = 1e-12)

        # the power utility is continuous at r̄ = 1, where it is ln W -
        @test isapprox(certainty_equivalent_price(P, w, 1.0, 100; T = T, gᵧ = gᵧ),
            certainty_equivalent_price(P, w, 1.0 + 1e-7, 100; T = T, gᵧ = gᵧ); rtol = 1e-6)

        # the contingent-claims client: r̄ = 3, other wealth 50,000 USD, probability 0.579, one contract, risk premium
        # 7.3e-6 USD from Pratt's small-risk result -
        RP = 0.579 - certainty_equivalent_price(0.579, 50000.0, 3.0, 1; T = 0.0, gᵧ = 0.0);
        @test isapprox(RP, 7.3e-6; rtol = 0.01)

        # Pratt's small-risk result for a small position: the price falls by (r̄ n / 2w) P (1 - P) per contract -
        pratt = p_EV - exp(-gᵧ * T) * (3.0 * 10 / (2 * w)) * P * (1 - P);
        @test isapprox(certainty_equivalent_price(P, w, 3.0, 10; T = T, gᵧ = gᵧ), pratt; rtol = 1e-3)
    end

    @testset "check 3: the Kelly fraction" begin
        @test kelly_fraction(0.5, 0.5) == 0 # no edge, no bet
        @test kelly_fraction(0.45, 0.5) == 0 # a probability below the price: no bet
        @test kelly_fraction(1.0, 0.4) == 1 # a sure win: bet all of our wealth
        @test isapprox(kelly_fraction(0.96, 0.9), 0.60; atol = 1e-12) # Polson and Stern's half-time bet, 60% of capital

        # the Kelly fraction maximizes the expected growth of wealth per game -
        f_kelly = kelly_fraction(0.6, 0.5);
        @test f_kelly ≈ 0.2
        @test kelly_growth(0.6, 0.5, f_kelly) > kelly_growth(0.6, 0.5, f_kelly - 0.01)
        @test kelly_growth(0.6, 0.5, f_kelly) > kelly_growth(0.6, 0.5, f_kelly + 0.01)
        @test kelly_growth(0.6, 0.5, 0.0) == 0.0 # no bet, no growth
    end

    @testset "check 4: the Monte Carlo of the wealth" begin
        W = simulate_kelly_wealth(0.6, 0.6, 0.5, 1.0; n_games = 1000, W₀ = 1000.0, n_paths = 2000, seed = 5660);
        @test size(W) == (1001, 2000) # one row per game plus the start, one column per path
        @test all(W[1, :] .== 1000.0) # every path starts at W₀

        # the same seed gives the same paths -
        W_again = simulate_kelly_wealth(0.6, 0.6, 0.5, 1.0; n_games = 1000, W₀ = 1000.0, n_paths = 2000, seed = 5660);
        @test W_again == W

        # a zero bet keeps the wealth at W₀ -
        W_none = simulate_kelly_wealth(0.6, 0.6, 0.5, 0.0; n_games = 50, W₀ = 1000.0, n_paths = 10, seed = 5660);
        @test all(W_none .== 1000.0)

        # with the right probability, the Kelly fraction beats twice the Kelly fraction -
        W_double = simulate_kelly_wealth(0.6, 0.6, 0.5, 2.0; n_games = 1000, W₀ = 1000.0, n_paths = 2000, seed = 5660);
        @test median(log.(W[end, :])) > median(log.(W_double[end, :]))
    end

end
