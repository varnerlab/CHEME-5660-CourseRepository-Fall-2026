# =============================================================================
# Practicum Alpaca server: setup
# =============================================================================
# server.jl runs this file when a host starts the server. It finds this folder,
# activates the practicum environment (the Project.toml one folder up), and loads
# the server code.
# =============================================================================

# the folder of this file, so nothing depends on the working directory. The guard makes running this file again harmless -
if !isdefined(@__MODULE__, :ALPACA_MCP_ROOT)
    const ALPACA_MCP_ROOT = @__DIR__
end

# activate the practicum environment, the folder above this one, so the server runs with the same Alpaca package
# as run.jl paper. Pkg writes its messages to the standard error stream -
import Pkg
Pkg.activate(dirname(ALPACA_MCP_ROOT));

# the server code is wrapped in the AlpacaMCP module:
#   src/Types.jl     the MCP tool and server models
#   src/Factory.jl   build(...) for the tools and the server
#   src/Utility.jl   read the credentials file, check that it names a paper account, tell the New York time, and
#                    write logs/paper/sent.csv
#   src/Tools.jl     what every tool needs: the arguments, the input schema, and the rows of a result
#   src/catalog/     the tools of the server, one file for each area: Account.jl, Orders.jl, Watchlists.jl,
#                    Stocks.jl, Options.jl, Crypto.jl, and MarketData.jl
#   src/Catalog.jl   the instructions of the server, and build_alpaca_server(...), which collects the tools
#   src/Server.jl    the MCP server
if !isdefined(@__MODULE__, :AlpacaMCP)
    include(joinpath(ALPACA_MCP_ROOT, "src", "AlpacaMCP.jl"))
end
using .AlpacaMCP # the server; the leading dot means the module defined here
