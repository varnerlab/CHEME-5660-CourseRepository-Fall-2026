# L15b: check the functions of the beyond-the-basic-options example in src/BeyondOptions.jl. Instructor only.
#
# Run from the repository root (about a minute, most of it loading the packages):
#
#   julia --project=. lectures/week-15/L15b/what-could-be/scripts/check_beyond_options.jl
#
# The checks use made-up contracts and lattices. They make no network calls and load no data.
#   1. With no foreign rate, the Garman–Kohlhagen premium equals the course BSM premium, for a call and a put.
#   2. The Garman–Kohlhagen call minus put equals S₀ exp(-r_f T) - K exp(-r_d T) (put-call parity for an FX option).
#   3. The Monte Carlo price of the FX option is within three standard errors of the Garman–Kohlhagen premium.
#   4. The calendar spread's profit at the near expiration is larger at the strike than at 0.8 and 1.2 times it.
#   5. A call on the bond with a strike of zero is worth the bond: its price at the expiry level, discounted to the
#      root, which is the root price that the package solve gives.

include(joinpath(@__DIR__, "..", "Packages.jl"));
include(joinpath(@__DIR__, "..", "src", "BeyondOptions.jl"));
using Test

# made-up inputs for the FX option checks -
S₀ = 1.12; # spot exchange rate (USD per EUR)
K = 1.10; # strike (USD per EUR)
T = 0.25; # time to expiration (years)
σ = 0.08; # volatility of the exchange rate (1/sqrt(yr))
r_d = 0.04; # domestic (USD) rate, continuously compounded (1/yr)
r_f = 0.025; # foreign (EUR) rate, continuously compounded (1/yr)

# one outer test set, so that every check runs and reports even when an earlier one fails -
@testset "BeyondOptions.jl" begin

    @testset "check 1: no foreign rate gives the course BSM premium" begin
        bsm = build(MyBlackScholesContractPricingModel, (Sₒ = S₀, r = r_d));
        call = build(MyEuropeanCallContractModel, (K = K, DTE = T, IV = σ));
        put = build(MyEuropeanPutContractModel, (K = K, DTE = T, IV = σ));
        @test isapprox(garman_kohlhagen(S₀, K, T, σ, r_d, 0.0; kind = :call), premium(call, bsm; sigdigits = 12); rtol = 1e-10)
        @test isapprox(garman_kohlhagen(S₀, K, T, σ, r_d, 0.0; kind = :put), premium(put, bsm; sigdigits = 12); rtol = 1e-10)
    end

    @testset "check 2: put-call parity for an FX option" begin
        call = garman_kohlhagen(S₀, K, T, σ, r_d, r_f; kind = :call);
        put = garman_kohlhagen(S₀, K, T, σ, r_d, r_f; kind = :put);
        @test isapprox(call - put, S₀ * exp(-r_f * T) - K * exp(-r_d * T); atol = 1e-12)
    end

    @testset "check 3: the Monte Carlo price agrees with Garman–Kohlhagen" begin
        for kind ∈ (:call, :put)
            mc = fx_option_mc(S₀, K, T, σ, r_d, r_f; kind = kind, n_paths = 200_000, seed = 5660);
            gk = garman_kohlhagen(S₀, K, T, σ, r_d, r_f; kind = kind);
            @test mc.se > 0.0
            @test abs(mc.price - gk) < 3 * mc.se
        end
    end

    @testset "check 4: the calendar spread earns the most near the strike" begin
        K_c = 100.0; # the strike of both calls (USD/share)
        near = build(MyAmericanCallContractModel, (K = K_c, premium = 3.0, DTE = 30 / 365, sense = -1, copy = 1, IV = 0.30));
        far = build(MyAmericanCallContractModel, (K = K_c, premium = 5.0, DTE = 60 / 365, sense = 1, copy = 1, IV = 0.30));
        S_grid = [0.8 * K_c, K_c, 1.2 * K_c]; # share prices at the near expiration (USD/share)
        P = calendar_profit(S_grid, near, far; r = 0.04, σ = 0.30, levels = 150);
        @test length(P) == length(S_grid)
        @test P[2] > P[1]
        @test P[2] > P[3]
    end

    @testset "check 5: a bond call with a zero strike is worth the bond" begin
        Δt = 0.25; # one lattice step (years)
        lattice = build(MySymmetricBinaryInterestRateLatticeModel, (u = 1.05, d = 1 / 1.05, p = 0.5, rₒ = 0.04, T = 8)) |> populate;
        value = rate_lattice_bond_option(lattice; K = 0.0, expiry_level = 4, Vₚ = 100.0, Δt = Δt, kind = :call);
        B₀ = lattice.data[0].price; # the root price of the bond, from the package solve inside the function (USD)
        @test isapprox(value, B₀; rtol = 1e-12)

        # the same number by hand: the bond prices at the expiry level, discounted back to the root, one level at a time -
        V = Dict{Int, Float64}();
        for i ∈ lattice.levels[4]
            V[i] = lattice.data[i].price;
        end
        for level ∈ 3:-1:0
            for i ∈ lattice.levels[level]
                up = lattice.connectivity[i][1];
                down = lattice.connectivity[i][2];
                V[i] = (0.5 * V[up] + 0.5 * V[down]) / (1 + lattice.data[i].rate * Δt);
            end
        end
        @test isapprox(value, V[0]; rtol = 1e-12)

        # a put with a zero strike is worthless, and a higher root rate lowers the bond call -
        @test rate_lattice_bond_option(lattice; K = 0.0, expiry_level = 4, Vₚ = 100.0, Δt = Δt, kind = :put) == 0.0
        higher = build(MySymmetricBinaryInterestRateLatticeModel, (u = 1.05, d = 1 / 1.05, p = 0.5, rₒ = 0.05, T = 8)) |> populate;
        K_b = 0.95 * B₀ * (1 + 0.04 * Δt)^4; # a strike a little below the bond's price grown to the expiry level (USD)
        @test rate_lattice_bond_option(higher; K = K_b, expiry_level = 4, Vₚ = 100.0, Δt = Δt, kind = :call) <
            rate_lattice_bond_option(lattice; K = K_b, expiry_level = 4, Vₚ = 100.0, Δt = Δt, kind = :call)
    end

end
