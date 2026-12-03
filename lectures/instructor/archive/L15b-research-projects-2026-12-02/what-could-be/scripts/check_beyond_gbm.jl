# L15b what could be: check the growth-rate model functions in src/BeyondGBM.jl.
#
# Run from the repository root (under a minute, most of it loading the packages and the 50,000-day GARCH fit):
#
#   julia --project=. lectures/week-15/L15b/what-could-be/scripts/check_beyond_gbm.jl
#
# The script loads the packages and only src/BeyondGBM.jl, so the other half-built src files of this folder
# are never loaded. The Heston settings below are the ones in the Constants cell of the beyond-GBM notebook.

include(joinpath(@__DIR__, "..", "Packages.jl"));
include(joinpath(@__DIR__, "..", "src", "BeyondGBM.jl"));
using Test

@testset "beyond GBM" begin

    # the length of one trading day (yr) -
    Δt = 1 / 252;

    @testset "growth rates" begin

        # one day from 100 to 110 USD/share gives one growth rate of 252 ln(1.1) per year -
        @test isapprox(growth_rates([100.0, 110.0]; Δt = Δt), [252 * log(1.1)]; rtol = 1e-12)

        # three prices give two growth rates -
        @test length(growth_rates([100.0, 110.0, 99.0]; Δt = Δt)) == 2
    end

    @testset "absolute-value autocorrelation" begin

        # the same values as the course package's sample autocorrelation of |g| -
        Random.seed!(5660);
        x = randn(1_000);
        lags = collect(1:20);
        @test isapprox(abs_acf(x; lags = lags), VLQuantitativeFinancePackage.sample_autocorrelation(abs.(x), lags);
            rtol = 1e-10)
    end

    @testset "statistics over many paths" begin

        # four paths of 2,000 days: three Normal paths, and one path with heavy tails -
        Random.seed!(5660);
        G = randn(2_000, 4);
        G[:, 4] = rand(TDist(3), 2_000);
        k = path_kurtosis(G);
        @test length(k) == 4
        for p ∈ 1:4
            @test isapprox(k[p], kurtosis(G[:, p]); rtol = 1e-12)
        end

        # the representative path has the excess kurtosis closest to the median of the paths -
        r = representative_path(G);
        @test abs(k[r] - median(k)) == minimum(abs.(k .- median(k)))
        @test r != 4

        # the mean autocorrelation of |g| is the mean over the paths of the autocorrelation of each path -
        lags = collect(1:10);
        acf_sum = zeros(length(lags));
        for p ∈ 1:4
            acf_sum = acf_sum .+ abs_acf(G[:, p]; lags = lags);
        end
        @test isapprox(mean_abs_acf(G; lags = lags), acf_sum ./ 4; rtol = 1e-12)
    end

    @testset "jump GBM" begin

        # with no jumps (λ = 0), jump GBM is GBM: its growth rates are Normal, with no excess kurtosis -
        no_jumps = (μ = 0.15, σ = 0.15, λ = 0.0, μ_J = -0.02, σ_J = 0.05);
        g = simulate_jump_gbm(no_jumps; n_days = 200_000, Δt = Δt, seed = 5660);
        @test length(g) == 200_000
        @test abs(kurtosis(g)) < 0.3 # StatsBase kurtosis is the excess kurtosis (0 for a Normal)

        # with jumps, the growth rates have heavier tails than a Normal -
        jumps = (μ = 0.15, σ = 0.15, λ = 4.0, μ_J = -0.02, σ_J = 0.05);
        g_jumps = simulate_jump_gbm(jumps; n_days = 200_000, Δt = Δt, seed = 5660);
        @test kurtosis(g_jumps) > 1.0

        # the fit returns the five parameters, with a positive volatility and jump rate -
        fit = fit_jump_gbm(g_jumps; Δt = Δt, threshold = 3.0);
        @test keys(fit) == (:μ, :σ, :λ, :μ_J, :σ_J)
        @test fit.σ > 0.0 && fit.λ > 0.0
        @test isapprox(fit.σ, jumps.σ; rtol = 0.1) # the volatility of the days without a jump
    end

    @testset "GARCH" begin

        # simulate 50,000 days of a GARCH model, then fit it back by maximum likelihood -
        truth = (ω = 0.0015, a = 0.10, b = 0.85);
        g = simulate_garch(truth; n_days = 50_000, Δt = Δt, seed = 5660);
        fit = fit_garch(g; Δt = Δt);
        @test keys(fit) == (:ω, :a, :b)
        @test abs(fit.a - truth.a) < 0.05
        @test abs(fit.b - truth.b) < 0.05
        @test fit.a >= 0.0 && fit.b >= 0.0 && fit.a + fit.b < 1.0

        # a GARCH series has volatility clustering: the autocorrelation of |g| at lag 1 is above the 95% band -
        acf = abs_acf(g; lags = [1]);
        @test acf[1] > 1.96 / sqrt(length(g))
    end

    @testset "Heston" begin

        # a constant parameter is a function of the share price and the time that returns one value -
        @test MyConstantParameter(0.25) isa Function
        @test MyConstantParameter(0.25)(100.0, 0.5) == 0.25

        # the hand-set Heston settings of the notebook's Constants cell -
        heston_κ = 4.0; # how fast the variance returns to its long-run level (1/yr)
        heston_ξ = 0.45; # the volatility of the variance (1/yr)
        heston_ρ = 0.0; # the correlation of the price noise and the variance noise (dimensionless)
        heston_v₀_ratio = 1.0; # the first-day variance as a multiple of θ (dimensionless)

        # the long-run variance θ is SPY's variance σ² over 2016 to 2024, computed from the data (1/yr) -
        md = MPC.load_l15a_market(_PATH_TO_L15A_DATA; start = Date(2016, 1, 4), stop = Date(2024, 12, 31));
        g_spy = growth_rates(md.spy_close; Δt = Δt);
        θ = Δt * var(g_spy);

        # with SPY's θ, the variance stays above zero: 2κθ > ξ² -
        @test 2 * heston_κ * θ > heston_ξ^2

        # a long Heston run gives one finite growth rate per day, with a variance near θ -
        μ = mean(g_spy) + θ / 2; # the drift that gives SPY's mean growth rate (1/yr)
        model = build(MyHestonModel, (μ = MyConstantParameter(μ), κ = MyConstantParameter(heston_κ),
            θ = MyConstantParameter(θ), ξ = MyConstantParameter(heston_ξ), Σ = [1.0 heston_ρ; heston_ρ 1.0]));
        g = heston_growth_rates(model, 100.0, heston_v₀_ratio * θ; n_days = 100_000, Δt = Δt, seed = 5660);
        @test length(g) == 100_000
        @test all(isfinite, g)
        @test isapprox(var(g) * Δt, θ; rtol = 0.1)
    end
end
