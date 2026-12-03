# Write SPY's daily growth rates of 2016 to 2024, one path of each model of the beyond-GBM example, and the two checks
# of each into Fig-L15b-Beyond-GBM-series.tex, for the figure of the generative-AI project.
#
# The script repeats the beyond-GBM example with its constants: it fits jump GBM and GARCH(1,1) to SPY's growth rates,
# builds the Heston model with the example's hand-set κ = 4.0 and ξ = 0.45 and θ from the data, and simulates 100 paths
# of each model with the seeds 5660 + p. Each model's drawn path is its representative path, the path whose excess
# kurtosis is closest to the median over the paths. The two checks are the example's: the excess kurtosis (the data's,
# and the median over the paths), and the autocorrelation of |g|, here averaged over the lags 1 to 20 (the data's, and
# the mean over the paths).
#
# Run from this folder (about a minute):
#   julia --startup-file=no beyond_gbm_series.jl
#
# December 2, 2026: written at the instructor's request for concrete figures, in place of beyond_gbm_series.py, which
# drew made-up series.
include(joinpath(@__DIR__, "..", "what-could-be", "Include.jl"));
import Printf

Δt = 1 / 252; # the length of one trading day (yr)
jump_threshold = 3.0; # the example's jump threshold (standard deviations)
number_of_paths = 100; # paths of each model
my_seed = 5660; # path p uses the seed my_seed + p
heston_κ = 4.0; # the example's hand-set κ (1/yr)
heston_ξ = 0.45; # the example's hand-set ξ (1/yr)
lags = collect(1:20); # the lags of the clustering check (trading days)
panel_width, panel_height = 5.6, 0.62; # the width of each series (cm), and the height of its largest move (cm)

# SPY's growth rates (1/yr) -
md = MPC.load_l15a_market(_PATH_TO_L15A_DATA; start = Date(2016, 1, 4), stop = Date(2024, 12, 31));
S = md.spy_close;
g_data = growth_rates(S; Δt = Δt);
n = length(g_data);

# the three models, as in the example -
jump_fit = fit_jump_gbm(g_data; Δt = Δt, threshold = jump_threshold);
G_jump = zeros(n, number_of_paths);
for p ∈ 1:number_of_paths
    G_jump[:, p] = simulate_jump_gbm(jump_fit; n_days = n, Δt = Δt, seed = my_seed + p);
end
garch_fit = fit_garch(g_data; Δt = Δt);
G_garch = zeros(n, number_of_paths);
for p ∈ 1:number_of_paths
    G_garch[:, p] = mean(g_data) .+ simulate_garch(garch_fit; n_days = n, Δt = Δt, seed = my_seed + p);
end
θ = Δt * var(g_data);
heston = build(MyHestonModel, (μ = MyConstantParameter(mean(g_data) + θ / 2), κ = MyConstantParameter(heston_κ),
    θ = MyConstantParameter(θ), ξ = MyConstantParameter(heston_ξ), Σ = [1.0 0.0; 0.0 1.0]));
G_heston = zeros(n, number_of_paths);
for p ∈ 1:number_of_paths
    G_heston[:, p] = heston_growth_rates(heston, S[1], θ; n_days = n, Δt = Δt, seed = my_seed + p);
end

# the representative path of each model, and the two checks -
series = Dict("Data" => g_data, "Jump" => G_jump[:, representative_path(G_jump)],
    "Garch" => G_garch[:, representative_path(G_garch)], "Heston" => G_heston[:, representative_path(G_heston)]);
kurt = Dict("Data" => kurtosis(g_data), "Jump" => median(path_kurtosis(G_jump)),
    "Garch" => median(path_kurtosis(G_garch)), "Heston" => median(path_kurtosis(G_heston)));
acf = Dict("Data" => mean(abs_acf(g_data; lags = lags)), "Jump" => mean(mean_abs_acf(G_jump; lags = lags)),
    "Garch" => mean(mean_abs_acf(G_garch; lags = lags)), "Heston" => mean(mean_abs_acf(G_heston; lags = lags)));

# one scale for all four series, so their moves compare: the largest move of any series is panel_height -
largest = 0.0;
for key ∈ keys(series)
    global largest = max(largest, maximum(abs.(series[key] .- mean(series[key]))));
end
scale = panel_height / largest;

# write the file -
path = joinpath(@__DIR__, "Fig-L15b-Beyond-GBM-series.tex");
open(path, "w") do io
    println(io, "% Written by beyond_gbm_series.jl; do not edit by hand. SPY, $(md.dates[2]) to $(md.dates[end]), $(n) growth rates.");
    println(io, "% Excess kurtosis: ", join(["$(k) $(round(kurt[k], digits = 2))" for k ∈ ["Data", "Jump", "Garch", "Heston"]], ", "), ".");
    println(io, "% Mean autocorrelation of |g|, lags 1 to 20: ", join(["$(k) $(round(acf[k], digits = 3))" for k ∈ ["Data", "Jump", "Garch", "Heston"]], ", "), ".");
    for key ∈ ["Data", "Jump", "Garch", "Heston"]
        g = series[key];
        m = mean(g);
        points = String[];
        for k ∈ 1:n
            push!(points, "($(round(panel_width * (k - 1) / (n - 1), digits = 3)),$(round(scale * (g[k] - m), digits = 3)))");
        end
        println(io, "\\def\\series$(key){" * join(points, " ") * "}");
        println(io, "\\def\\kurt$(key){$(round(kurt[key], digits = 1))}");
        println(io, "\\def\\acf$(key){$(Printf.@sprintf("%.2f", acf[key]))}");
    end
    println(io, "\\def\\jumpRate{$(round(jump_fit.λ, digits = 1))}");
    println(io, "\\def\\garchA{$(round(garch_fit.a, digits = 2))}");
    println(io, "\\def\\garchB{$(round(garch_fit.b, digits = 2))}");
    println(io, "\\def\\hestonTheta{$(round(θ, digits = 3))}");
    println(io, "\\def\\xCovid{$(round(panel_width * (searchsortedfirst(md.dates, Date(2020, 3, 16)) - 2) / (n - 1), digits = 3))}");
end

# checks: the data's tails are heavy, jump GBM does not cluster, and GARCH and Heston do -
@assert kurt["Data"] > 3.0 "SPY's growth rates should have heavy tails"
@assert acf["Jump"] < 0.05 < acf["Garch"] && acf["Heston"] > 0.05 "only GARCH and Heston should cluster"
println("kurtosis ", kurt, "\nacf ", acf, "\nwrote ", path);
