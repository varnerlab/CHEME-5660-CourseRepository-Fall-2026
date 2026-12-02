# =============================================================================
# Practicum Alpaca server: read the credentials file
# =============================================================================
# The server reads your Alpaca key and secret from a credentials file when it
# starts. The key and secret stay in the server: they are never part of an MCP
# message. The server trades only in a paper account, so it refuses a file whose
# endpoint is not the paper trading endpoint, and it refuses a file inside the
# practicum folder.
# =============================================================================

# the base URL of the paper trading API. The server refuses any other endpoint, e.g., the live endpoint -
const PAPER_ENDPOINT = "https://paper-api.alpaca.markets/v2";

# --- PUBLIC METHODS BELOW HERE -------------------------------------------------------------------------------- #
"""
    credentials_path(root::String) -> String

The path to the credentials file. When the environment variable `ALPACA_CREDENTIALS` holds a path, the server uses
that file. Otherwise, the server uses `~/.alpaca/apidata.toml`, the same file that `run.jl paper` reads.

### Arguments
- `root::String`: the server folder, e.g., `ALPACA_MCP_ROOT`. The path does not depend on it.

### Returns
- `String`: the path to the credentials file. The function does not check that the file exists.
"""
function credentials_path(root::String)::String

    # the environment variable comes first -
    path = get(ENV, "ALPACA_CREDENTIALS", "");
    if (isempty(path) == false)
        return expanduser(path);
    end

    # otherwise, the file in the .alpaca folder of your home folder -
    return joinpath(homedir(), ".alpaca", "apidata.toml");
end

"""
    inside_folder(path::String, folder::String) -> Bool

Check whether a path is inside a folder.

### Arguments
- `path::String`: the path of a file. The file does not need to exist.
- `folder::String`: the path of a folder.

### Returns
- `Bool`: `true` when `path` is inside `folder` or one of its subfolders, and `false` otherwise.
"""
function inside_folder(path::String, folder::String)::Bool

    # compare the full paths, without "." or ".." parts. The separator at the end keeps a folder named practicum-old
    # next to practicum outside of it -
    full_path = normpath(abspath(path));
    full_folder = joinpath(normpath(abspath(folder)), "");
    if (startswith(full_path, full_folder) == true)
        return true;
    end

    # a link from outside the folder that points into it counts as inside -
    if (ispath(path) == true && isdir(folder) == true)
        return startswith(realpath(path), joinpath(realpath(folder), ""));
    end
    return false;
end

"""
    load_server_configuration(path::String; refuse_inside::String = "") -> Dict{String,Any}

Read the credentials file, check that it names the paper trading endpoint, and build the Alpaca client.

The file is written in the TOML format of the Alpaca SDK. Its `[Credentials]` section has three entries: `endpoint`,
`key`, and `secret`. When the file is missing, cannot be read, or names another endpoint, the server still starts,
and every tool reports the reason. The messages never show the contents of the file.

### Arguments
- `path::String`: the path to the credentials file, e.g., `credentials_path(ALPACA_MCP_ROOT)`.
- `refuse_inside::String`: a folder that must not hold the credentials file, e.g., the practicum folder. The default
  `""` refuses no folder.

### Returns
- `Dict{String,Any}`: the configuration of the server, with the keys `"client"` (an `Alpaca.AlpacaClient`),
  `"endpoint"`, `"key"`, and `"secret"`. When the file has a problem, the dictionary holds only `"setup_error"`,
  the reason in plain English.
"""
function load_server_configuration(path::String; refuse_inside::String = "")::Dict{String,Any}

    # initialize -
    configuration = Dict{String,Any}();

    # check: is the file outside the practicum folder? The server does not read a file inside it -
    if (isempty(refuse_inside) == false && inside_folder(path, refuse_inside) == true)
        configuration["setup_error"] = "The credentials file is inside the practicum folder, where a commit or a " *
            "submission could carry your keys. Move it to ~/.alpaca/apidata.toml, or set ALPACA_CREDENTIALS to a path " *
            "outside the practicum folder.";
        return configuration;
    end

    # check: does the file exist?
    if (isfile(path) == false)
        configuration["setup_error"] = "We cannot find the credentials file. Copy alpaca-mcp/conf/apidata-template.toml to " *
            "~/.alpaca/apidata.toml and paste your paper key and secret into it, or set ALPACA_CREDENTIALS to the path of your file. " *
            "Then restart your AI assistant, because the server reads the credentials file when it starts.";
        return configuration;
    end

    # read the file. The error of the TOML reader shows the line that it could not read, which may hold the secret,
    # so we write our own message -
    contents = nothing;
    try
        contents = TOML.parsefile(path);
    catch
        configuration["setup_error"] = "We cannot read the credentials file. Compare it with alpaca-mcp/conf/apidata-template.toml.";
        return configuration;
    end

    # check: does the file have a [Credentials] section with the three entries?
    if (haskey(contents, "Credentials") == false)
        configuration["setup_error"] = "The credentials file has no [Credentials] section. Compare it with alpaca-mcp/conf/apidata-template.toml.";
        return configuration;
    end
    credentials = contents["Credentials"];
    for name ∈ ("endpoint", "key", "secret")
        if (haskey(credentials, name) == false)
            configuration["setup_error"] = "The [Credentials] section has no $(name) entry. Compare it with alpaca-mcp/conf/apidata-template.toml.";
            return configuration;
        end
    end

    # check: the endpoint must be the paper trading endpoint. This server never trades with real money -
    endpoint = rstrip(String(credentials["endpoint"]), '/');
    if (endpoint != PAPER_ENDPOINT)
        configuration["setup_error"] = "This server trades only in a paper account. The endpoint in the credentials " *
            "file must be $(PAPER_ENDPOINT).";
        return configuration;
    end

    # build the client, and keep the key and secret, so the server can hide them in an error message -
    configuration["client"] = Alpaca.load_client(path);
    configuration["endpoint"] = endpoint;
    configuration["key"] = String(credentials["key"]);
    configuration["secret"] = String(credentials["secret"]);
    return configuration;
end
# --- PUBLIC METHODS ABOVE HERE -------------------------------------------------------------------------------- #
