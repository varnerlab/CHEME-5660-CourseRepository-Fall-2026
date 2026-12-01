# L15b what could be: check the credit-risk functions in src/CreditRisk.jl.
#
# Run from the repository root (under a minute, most of it loading the packages):
#
#   julia --project=. lectures/week-15/L15b/what-could-be/scripts/check_credit_risk.jl
#
# The script loads the packages and only src/CreditRisk.jl, so the other src files of this folder are never
# loaded. The coupon-bond values come from the optional default-risk notebook of the bond lectures,
# whose code moved into src/CreditRisk.jl.

include(joinpath(@__DIR__, "..", "Packages.jl"));
include(joinpath(@__DIR__, "..", "src", "CreditRisk.jl"));
using Test

@testset "credit risk" begin

    # the bond of the default-risk notebook: face value (USD), maturity (yr), risk-free rate (1/yr) -
    V_P = 100.0;
    T = 5.0;
    gᵧ = 0.04;
    default_free = exp(-gᵧ * T) * V_P; # the price of the same promise with no default (USD)

    @testset "zero-coupon bond that may default" begin

        # a full recovery, or a sure survival, gives the default-free price -
        @test isapprox(defaultable_zero_price(V_P, T, gᵧ, 0.90, 1.0), default_free; rtol = 1e-12)
        @test isapprox(defaultable_zero_price(V_P, T, gᵧ, 1.0, 0.40), default_free; rtol = 1e-12)

        # the printed prices of the default-risk notebook: no recovery, and half of the face value recovered -
        @test isapprox(defaultable_zero_price(V_P, T, gᵧ, 0.90, 0.0), 73.6858; atol = 5e-5)
        @test isapprox(defaultable_zero_price(V_P, T, gᵧ, 0.90, 0.50), 77.7794; atol = 5e-5)

        # a larger survival probability, or a larger recovery, raises the price -
        @test defaultable_zero_price(V_P, T, gᵧ, 0.95, 0.40) > defaultable_zero_price(V_P, T, gᵧ, 0.90, 0.40)
        @test defaultable_zero_price(V_P, T, gᵧ, 0.90, 0.60) > defaultable_zero_price(V_P, T, gᵧ, 0.90, 0.40)
    end

    @testset "coupon bond with one default time" begin

        # the printed price of the default-risk notebook: 5% coupon, two payments a year, 2% default per period -
        @test isapprox(defaultable_coupon_price(V_P, 0.05, 2, 10, gᵧ, 0.02, 0.40), 93.6583; atol = 5e-5)

        # no default gives the default-free coupon price of the same notebook -
        @test isapprox(defaultable_coupon_price(V_P, 0.05, 2, 10, gᵧ, 0.0, 0.40), 104.3059; atol = 5e-5)

        # the Monte Carlo check of the same notebook, with the same seed and paths, gives the same printed values -
        mc = simulate_coupon_security(V_P, 0.05, 2, 10, gᵧ, 0.02, 0.40; number_of_paths = 200_000, seed = 5660);
        @test isapprox(mc.price, 93.6009; atol = 5e-5)
        @test isapprox(mc.standard_error, 0.050591; atol = 5e-7)
        @test mc.number_of_paths == 200_000
        @test abs(mc.price - 93.6583) < 4 * mc.standard_error
    end

    @testset "Merton's model" begin

        # a firm with assets of 100 (USD million), 25% asset volatility, and debt with a face value of 50 -
        A₀ = 100.0;
        σ_A = 0.25;
        D = 50.0;
        μ_A = 0.08; # larger than the risk-free rate
        m = merton_model(A₀, σ_A, D, T, gᵧ, μ_A);

        # the fields, in order -
        @test keys(m) == (:equity, :debt, :q_P, :q_Q, :recovery, :yield)

        # the equity and the debt add up to the assets -
        @test isapprox(m.equity + m.debt, A₀; rtol = 1e-10)

        # the debt is the Task 1 bond price with the risk-neutral survival probability and Merton's recovery -
        @test isapprox(m.debt, defaultable_zero_price(D, T, gᵧ, 1 - m.q_Q, m.recovery); rtol = 1e-8)

        # the equity is the Black-Scholes-Merton call premium, written out here without rounding -
        d₊ = (log(A₀ / D) + (gᵧ + σ_A^2 / 2) * T) / (σ_A * sqrt(T));
        d₋ = d₊ - σ_A * sqrt(T);
        call = A₀ * cdf(Normal(0, 1), d₊) - D * exp(-gᵧ * T) * cdf(Normal(0, 1), d₋);
        @test isapprox(m.equity, call; rtol = 1e-10)
        @test isapprox(m.q_Q, cdf(Normal(0, 1), -d₋); rtol = 1e-12)

        # a drift above the risk-free rate gives a smaller real-world default probability -
        @test m.q_Q > m.q_P
        @test 0 < m.q_P < 1

        # recovery is a fraction of the face value, and the lending rate is the yield of the debt at its price -
        @test 0 < m.recovery < 1
        @test isapprox(m.debt, D * exp(-m.yield * T); rtol = 1e-12)
        @test m.yield > gᵧ

        # more debt for the same assets means a larger default probability and a larger lending rate -
        m_bad = merton_model(A₀, σ_A, 90.0, T, gᵧ, μ_A);
        @test m_bad.q_P > m.q_P
        @test m_bad.yield > m.yield
    end

    @testset "Monte Carlo default probability" begin

        # the same firm -
        A₀ = 100.0;
        σ_A = 0.25;
        D = 50.0;
        μ_A = 0.08;
        m = merton_model(A₀, σ_A, D, T, gᵧ, μ_A);

        # with the real-world drift, the simulated default probability matches the real-world formula -
        mc = merton_default_mc(A₀, σ_A, D, T, μ_A; n_paths = 100_000, seed = 5660);
        @test keys(mc) == (:q, :se)
        @test abs(mc.q - m.q_P) < 3 * mc.se

        # with the risk-free rate as the drift, it matches the risk-neutral formula -
        mc_Q = merton_default_mc(A₀, σ_A, D, T, gᵧ; n_paths = 100_000, seed = 5660);
        @test abs(mc_Q.q - m.q_Q) < 3 * mc_Q.se

        # the same seed gives the same draws -
        mc_again = merton_default_mc(A₀, σ_A, D, T, μ_A; n_paths = 100_000, seed = 5660);
        @test mc_again.q == mc.q
    end
end
