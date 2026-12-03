# Include.jl: the setup of the paper test. The run.jl script and scripts/check_paper.jl load this file.

# setup paths -
const _ROOT = @__DIR__;
const _PATH_TO_SRC = joinpath(_ROOT, "src");
const _PATH_TO_LOGS = joinpath(_ROOT, "logs"); # the tickets and fills that run.jl writes
const _PATH_TO_L15A = joinpath(_ROOT, "..", "..", "L15a");
const _PATH_TO_L15A_DATA = joinpath(_PATH_TO_L15A, "data");

# activate the nearest course environment -
import Pkg
let d = @__DIR__
    while !isfile(joinpath(d, "Project.toml")) && d != dirname(d)
        d = dirname(d)
    end
    Pkg.activate(d; io = devnull); Pkg.instantiate(); # io = devnull hides the message that prints the folder path
end

using DataFrames
using Distributions
using LinearAlgebra
using PrettyTables # prints the ticket and the fills in the terminal
using Random
using Statistics
using StatsBase
using VLQuantitativeFinancePackage
using Dates # the trading days of the market data
using CSV # write the fills
using JLD2 # read the stored prices and the saved forecast models
using CodecZlib # read the compressed JLD2 files
using Alpaca # the paper trading account
import JumpHMM # the saved forecast models of the band trigger are JumpHMM models
import TOML # read settings.toml and the TOML tickets
using Printf # write the shares and the prices with a fixed number of decimals

# the INFORMS 2026 model-predictive portfolio method, a submodule of the course package: always call it
# qualified (MPC.calibrate, ...), because some of its names are also used by the course package itself.
import VLQuantitativeFinancePackage.MPCPortfolio as MPC

# load the strategy files: the picking rules, the weighting rules, and the menu -
const _PATH_TO_STRATEGIES = joinpath(_PATH_TO_L15A, "strategies");
for folder ∈ ("picking", "weighting")
    for file ∈ sort(readdir(joinpath(_PATH_TO_STRATEGIES, folder)))
        if endswith(file, ".jl") == true
            include(joinpath(_PATH_TO_STRATEGIES, folder, file));
        end
    end
end
include(joinpath(_PATH_TO_STRATEGIES, "menu.jl"));

# load the functions of the paper test -
include(joinpath(_PATH_TO_SRC, "Helper.jl"));
