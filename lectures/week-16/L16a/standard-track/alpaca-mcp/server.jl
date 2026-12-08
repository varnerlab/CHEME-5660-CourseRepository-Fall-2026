# =============================================================================
# Practicum Alpaca server: the program that a host starts
# =============================================================================
# A host, e.g., Claude Code or the Codex command-line tool, starts this file as
# a subprocess, e.g.,
#
#   julia --startup-file=no --project=.. server.jl
#
# and then talks to it over the standard input and output of the subprocess.
# The standard output is reserved for MCP messages. Julia and Pkg write their
# own messages, e.g., "Activating project ...", to the standard error stream.
# =============================================================================

# activate the practicum environment, and load the Alpaca server code -
include(joinpath(@__DIR__, "Include.jl"));

# read the credentials file: ALPACA_CREDENTIALS if it is set, otherwise ~/.alpaca/apidata.toml. The key and secret
# stay in this process. The server refuses a file inside the practicum folder, and any endpoint but the paper
# trading endpoint -
configuration = load_server_configuration(credentials_path(ALPACA_MCP_ROOT); refuse_inside = dirname(ALPACA_MCP_ROOT));

# the order tools add a row to logs/paper/sent.csv in the practicum folder for each order whose client order id starts
# with prac-. The path comes from this file's folder, so it is the same whether the host starts the server from the
# practicum folder or from alpaca-mcp/. A practicum folder without logs/paper gets no rows -
configuration["sent_log"] = AlpacaMCP.sent_log_path(ALPACA_MCP_ROOT);

# build the server, and run its loop until the client closes the connection -
server = build_alpaca_server(configuration);
serve(server; input = stdin, output = stdout);
