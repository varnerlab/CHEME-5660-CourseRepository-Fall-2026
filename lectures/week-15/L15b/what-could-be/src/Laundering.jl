# Laundering.jl: helpers of the money-laundering example (the synthetic bank, the train and test split, the
# layout of the ring plot, the scaled adjacency matrix, the graph network and the flat network, their training, and
# their scores).
# Loaded by Include.jl.

# --- The synthetic bank ------------------------------------------------------------------------------------------

"""
    simulate_transaction_graph(; n_accounts::Int, ring_fraction::Float64, ring_sizes::UnitRange{Int},
        p_edge::Float64, p_chord::Float64, transfer_amount::ContinuousUnivariateDistribution,
        feature_noise::Float64, seed::Int)::NamedTuple

Simulate the accounts of a bank and the transfers between them, with laundering rings hidden among the legitimate
accounts. Each account is a node of the transaction graph, and each transfer of cash from one account to another is
an edge. The generator works in five steps:

1. __Plant the rings:__ the first `round(Int, ring_fraction * n_accounts)` accounts form rings, each with a size
   drawn from `ring_sizes`. The members of a ring send cash around a cycle (each member pays the next, and the last
   member pays the first), and each ordered pair of members that is not on the cycle makes an extra transfer, a
   chord, with probability `p_chord`. When the accounts left over are fewer than `first(ring_sizes)`, they stay
   legitimate, so the rings hold the planted share less at most `first(ring_sizes) - 1` accounts.
2. __Add the ordinary transfers:__ every ordered pair of accounts, ring members included, makes a transfer with
   probability `p_edge`. The amount of each transfer is a draw from `transfer_amount` (USD).
3. __Build the adjacency matrix:__ `A[i, j] = A[j, i] = 1` when accounts `i` and `j` made at least one transfer,
   in either direction, and `0` otherwise. The diagonal is zero (no account pays itself).
4. __Compute six summary numbers per account__ from the ordinary transfers only: the cash in (USD), the cash out
   (USD), the number of transfers in, the number of transfers out, the number of counterparties, and the average
   transfer (USD). The summaries leave the ring transfers out. Ring members and legitimate accounts make ordinary
   transfers at the same rate, so their summary numbers have the same distribution.
5. __Add monitoring noise and standardize:__ each summary number gets Gaussian noise with a standard deviation of
   `feature_noise` times that number's standard deviation across the accounts. Then each summary number is shifted
   and scaled to a mean of zero and a standard deviation of one across the accounts.

### Arguments
- `n_accounts::Int`: the number of accounts in the bank.
- `ring_fraction::Float64`: the share of the accounts planted in a ring, between `0` and `1`.
- `ring_sizes::UnitRange{Int}`: the range of the number of accounts in a ring. The smallest size must be at least 3.
- `p_edge::Float64`: the probability that one account makes an ordinary transfer to another account.
- `p_chord::Float64`: the probability of each chord inside a ring.
- `transfer_amount::ContinuousUnivariateDistribution`: the distribution of the amount of one ordinary transfer (USD).
- `feature_noise::Float64`: the standard deviation of the monitoring noise, as a multiple of each summary number's
  standard deviation (dimensionless).
- `seed::Int`: the seed of the random draws.

### Returns
- `NamedTuple` with four fields:
  - `A::Matrix{Float32}`: the symmetric adjacency matrix (accounts × accounts).
  - `X::Matrix{Float32}`: the standardized summary numbers (6 × accounts), one column per account, in the order
    cash in, cash out, transfers in, transfers out, counterparties, average transfer.
  - `y::Vector{Int}`: the label of each account, `1` for a ring member and `0` for a legitimate account.
  - `rings::Vector{Int}`: the ring of each account, `1, 2, ...`, or `0` for a legitimate account.

Throws `ArgumentError` when `ring_sizes` starts below 3, or when a fraction or a probability is outside `0` to `1`.

### Example
```julia
graph = simulate_transaction_graph(n_accounts = 1000, ring_fraction = 0.16, ring_sizes = 8:14, p_edge = 0.009,
    p_chord = 0.45, transfer_amount = truncated(Normal(3000.0, 2500.0); lower = 0.0), feature_noise = 0.5,
    seed = 11);
sum(graph.y) # the number of ring members
```
"""
function simulate_transaction_graph(; n_accounts::Int, ring_fraction::Float64, ring_sizes::UnitRange{Int},
    p_edge::Float64, p_chord::Float64, transfer_amount::ContinuousUnivariateDistribution, feature_noise::Float64,
    seed::Int)::NamedTuple

    # check the inputs -
    if first(ring_sizes) < 3
        throw(ArgumentError("a ring needs at least 3 accounts, so ring_sizes must start at 3 or more"));
    end
    if ring_fraction < 0.0 || ring_fraction > 1.0
        throw(ArgumentError("ring_fraction must be between 0 and 1"));
    end
    if p_edge < 0.0 || p_edge > 1.0 || p_chord < 0.0 || p_chord > 1.0
        throw(ArgumentError("p_edge and p_chord are probabilities, so they must be between 0 and 1"));
    end

    # initialize -
    rng = Xoshiro(seed); # the random number generator, started from our seed
    N = n_accounts; # the number of accounts
    target = round(Int, ring_fraction * N); # the number of accounts we plant in rings
    rings = zeros(Int, N); # the ring of each account (0 = legitimate account)
    y = zeros(Int, N); # the label of each account (1 = ring member)
    ring_transfers = Tuple{Int,Int}[]; # (sender, receiver) of each transfer inside a ring

    # step 1: plant the rings, one after the other, until the planted share is reached -
    next_account = 1; # the first account of the next ring
    ring_id = 0; # the id of the last ring we planted
    while next_account + first(ring_sizes) - 1 <= target
        ring_id = ring_id + 1;
        ring_size = rand(rng, ring_sizes); # the number of members of this ring
        ring_size = min(ring_size, target - next_account + 1); # the last ring is cut to fit the planted share
        members = collect(next_account:(next_account + ring_size - 1)); # the accounts of this ring

        # the cycle: each member pays the next member, and the last member pays the first -
        for k ∈ 1:(ring_size - 1)
            push!(ring_transfers, (members[k], members[k + 1]));
        end
        push!(ring_transfers, (members[ring_size], members[1]));

        # the chords: each ordered pair of members off the cycle makes an extra transfer with probability p_chord -
        for k ∈ 1:ring_size
            for l ∈ 1:ring_size
                on_cycle = (l == k + 1) || (k == ring_size && l == 1); # true when k pays l on the cycle
                if k != l && on_cycle == false
                    if rand(rng) < p_chord
                        push!(ring_transfers, (members[k], members[l]));
                    end
                end
            end
        end

        # label the members, and move to the next ring -
        for v ∈ members
            rings[v] = ring_id;
            y[v] = 1;
        end
        next_account = next_account + ring_size;
    end

    # step 2: the ordinary transfers, between every ordered pair of accounts with probability p_edge -
    ordinary_transfers = Tuple{Int,Int}[]; # (sender, receiver) of each ordinary transfer
    amounts = Float64[]; # the amount of each ordinary transfer (USD)
    for i ∈ 1:N
        for j ∈ 1:N
            if i != j && rand(rng) < p_edge
                push!(ordinary_transfers, (i, j));
                push!(amounts, rand(rng, transfer_amount));
            end
        end
    end

    # step 3: the adjacency matrix, from every transfer, in either direction -
    A = zeros(Float32, N, N);
    for (i, j) ∈ ring_transfers
        A[i, j] = 1.0f0;
        A[j, i] = 1.0f0; # i and j are counterparties, whoever sent the cash
    end
    for (i, j) ∈ ordinary_transfers
        A[i, j] = 1.0f0;
        A[j, i] = 1.0f0;
    end

    # step 4: the summary numbers of each account, from the ordinary transfers only -
    cash_in = zeros(Float64, N); # the cash each account received (USD)
    cash_out = zeros(Float64, N); # the cash each account sent (USD)
    transfers_in = zeros(Float64, N); # the number of transfers each account received
    transfers_out = zeros(Float64, N); # the number of transfers each account sent
    is_counterparty = falses(N, N); # is_counterparty[i, j] is true when i and j made an ordinary transfer
    for k ∈ 1:length(ordinary_transfers)
        (i, j) = ordinary_transfers[k]; # account i sent amounts[k] USD to account j
        cash_out[i] = cash_out[i] + amounts[k];
        cash_in[j] = cash_in[j] + amounts[k];
        transfers_out[i] = transfers_out[i] + 1.0;
        transfers_in[j] = transfers_in[j] + 1.0;
        is_counterparty[i, j] = true;
        is_counterparty[j, i] = true;
    end
    counterparties = zeros(Float64, N); # the number of distinct accounts each account traded with
    average_transfer = zeros(Float64, N); # the average amount of each account's transfers (USD)
    for v ∈ 1:N
        counterparties[v] = count(is_counterparty[v, :]);
        number_of_transfers = transfers_in[v] + transfers_out[v];
        if number_of_transfers > 0
            average_transfer[v] = (cash_in[v] + cash_out[v]) / number_of_transfers;
        end
    end
    raw = vcat(transpose(cash_in), transpose(cash_out), transpose(transfers_in), transpose(transfers_out),
        transpose(counterparties), transpose(average_transfer)); # 6 × N, one row per summary number

    # step 5: add the monitoring noise, then standardize each summary number -
    X = zeros(Float32, 6, N);
    for k ∈ 1:6
        spread = std(raw[k, :]); # the standard deviation of this summary number across the accounts
        noisy = raw[k, :] .+ feature_noise * spread .* randn(rng, N);
        mean_noisy = mean(noisy);
        std_noisy = max(std(noisy), 1e-12); # guard against a summary number that is the same for every account
        for v ∈ 1:N
            X[k, v] = Float32((noisy[v] - mean_noisy) / std_noisy);
        end
    end

    # checks -
    @assert A == transpose(A) "the adjacency matrix must be symmetric"
    @assert sum(y) <= target "the rings cannot hold more than the planted share"
    @assert size(X) == (6, N) "six summary numbers per account"

    # return -
    return (A = A, X = X, y = y, rings = rings);
end

"""
    split_accounts(y::Vector{Int}; train_fraction::Float64, seed::Int)::NamedTuple

Split the accounts into training accounts and held-out (test) accounts. The split is stratified: within each kind of
account (ring members and legitimate accounts), a share `train_fraction` goes to training, and the rest is held out.
The network sees every account and every transfer in training, but only the labels of the training accounts.

### Arguments
- `y::Vector{Int}`: the label of each account, `1` for a ring member and `0` for a legitimate account.
- `train_fraction::Float64`: the share of each kind of account used for training, between `0` and `1`.
- `seed::Int`: the seed of the random shuffle.

### Returns
- `NamedTuple` with two fields:
  - `train::BitVector`: `true` for a training account.
  - `test::BitVector`: `true` for a held-out account. Each account is in exactly one of the two.

### Example
```julia
account_split = split_accounts(graph.y; train_fraction = 0.7, seed = 11);
sum(account_split.test) # the number of held-out accounts
```
"""
function split_accounts(y::Vector{Int}; train_fraction::Float64, seed::Int)::NamedTuple

    # initialize -
    rng = Xoshiro(seed); # the random number generator, started from our seed
    N = length(y); # the number of accounts
    train = falses(N);
    test = falses(N);

    # for each kind of account, shuffle the accounts, and send the first train_fraction of them to training -
    for label ∈ [1, 0]
        accounts = findall(y .== label); # the accounts with this label
        shuffle!(rng, accounts);
        n_train = round(Int, train_fraction * length(accounts)); # the number of these accounts used for training
        for k ∈ 1:length(accounts)
            if k <= n_train
                train[accounts[k]] = true;
            else
                test[accounts[k]] = true;
            end
        end
    end

    # checks -
    @assert all(train .!= test) "each account must be a training account or a held-out account, never both"

    # return -
    return (train = train, test = test);
end

"""
    ring_layout(A::Matrix{Float32}, rings::Vector{Int}; ring_id::Int, inner_radius::Float64,
        outer_radius::Float64)::NamedTuple

Positions for a plot of one ring and its counterparties. The members of ring `ring_id` sit evenly on a circle of
radius `inner_radius`. Each account outside the ring that traded with a member sits on a circle of radius
`outer_radius`, in the order of the member it first traded with, so each group sits near its member.

### Arguments
- `A::Matrix{Float32}`: the symmetric adjacency matrix (accounts × accounts).
- `rings::Vector{Int}`: the ring of each account (`0` for a legitimate account).
- `ring_id::Int`: the ring to plot.
- `inner_radius::Float64`, `outer_radius::Float64`: the radii of the two circles (plot units).

### Returns
- `NamedTuple` with four fields:
  - `accounts::Vector{Int}`: the accounts in the plot, the ring members first.
  - `members::Int`: the number of ring members, so `accounts[1:members]` is the ring.
  - `x_position::Vector{Float64}`, `y_position::Vector{Float64}`: the position of each account in the plot.

### Example
```julia
layout = ring_layout(graph.A, graph.rings; ring_id = 1, inner_radius = 1.0, outer_radius = 2.5);
```
"""
function ring_layout(A::Matrix{Float32}, rings::Vector{Int}; ring_id::Int, inner_radius::Float64,
    outer_radius::Float64)::NamedTuple

    # initialize -
    N = size(A, 1); # the number of accounts
    members = findall(rings .== ring_id); # the accounts of the ring
    m = length(members); # the number of ring members
    accounts = Int[];
    x_position = Float64[];
    y_position = Float64[];

    # the ring members, evenly spaced on the inner circle -
    for k ∈ 1:m
        θ = 2π * (k - 1) / m; # the angle of member k (radians)
        push!(accounts, members[k]);
        push!(x_position, inner_radius * cos(θ));
        push!(y_position, inner_radius * sin(θ));
    end

    # the counterparties outside the ring, in the order of the member they first traded with -
    placed = falses(N); # true once an account is in the plot
    for v ∈ members
        placed[v] = true;
    end
    outside = Int[]; # the counterparties outside the ring
    for k ∈ 1:m
        for j ∈ 1:N
            if A[members[k], j] > 0.0f0 && placed[j] == false
                push!(outside, j);
                placed[j] = true;
            end
        end
    end

    # the counterparties, evenly spaced on the outer circle, each group centered near its member -
    n_outside = length(outside);
    for k ∈ 1:n_outside
        θ = 2π * (k - 1) / n_outside - π / m; # the angle of counterparty k (radians)
        push!(accounts, outside[k]);
        push!(x_position, outer_radius * cos(θ));
        push!(y_position, outer_radius * sin(θ));
    end

    # checks -
    @assert m > 0 "ring_id must be one of the planted rings"
    @assert length(accounts) == length(x_position) == length(y_position) "one position per account"

    # return -
    return (accounts = accounts, members = m, x_position = x_position, y_position = y_position);
end

"""
    scale_adjacency(A::Matrix{Float32})::NamedTuple

Scale the adjacency matrix by the average number of counterparties per account. The sum of row `i` of `A` is the
number of counterparties of account `i`, and `d̄` is the average of these row sums over the accounts. The scaled
adjacency matrix is `Â = A / d̄`. Every entry is divided by the same `d̄`, so an account with more counterparties
still gets a larger sum in the graph layer.

### Arguments
- `A::Matrix{Float32}`: the symmetric adjacency matrix (accounts × accounts), with entries `0` and `1`.

### Returns
- `NamedTuple` with two fields:
  - `Â::Matrix{Float32}`: the scaled adjacency matrix (accounts × accounts).
  - `d̄::Float64`: the average number of counterparties per account.

### Example
```julia
scaled = scale_adjacency(graph.A);
scaled.d̄ # the average number of counterparties per account
```
"""
function scale_adjacency(A::Matrix{Float32})::NamedTuple

    # initialize -
    N = size(A, 1); # the number of accounts

    # the number of counterparties of each account: the sum of its row of A -
    counterparties = zeros(Float64, N);
    for i ∈ 1:N
        for j ∈ 1:N
            counterparties[i] = counterparties[i] + A[i, j];
        end
    end
    d̄ = mean(counterparties); # the average number of counterparties per account

    # the scaled adjacency matrix: every entry of A divided by d̄ -
    Â = zeros(Float32, N, N);
    for i ∈ 1:N
        for j ∈ 1:N
            Â[i, j] = Float32(A[i, j] / d̄);
        end
    end

    # checks -
    @assert d̄ > 0.0 "the bank must have at least one pair of counterparties"
    @assert Â == transpose(Â) "the scaled adjacency matrix must be symmetric"

    # return -
    return (Â = Â, d̄ = d̄);
end

# --- The networks ------------------------------------------------------------------------------------------------

"""
    MyGraphLayer

One layer of the graph network. The layer updates the state of every account from its own state and the sum of
the states of its counterparties, divided by the average number of counterparties per account:

    H′ = σ.(W₁ * H .+ W₂ * (H * Â) .+ b)

The state matrix `H` has one column per account, and `Â = A / d̄` is the scaled adjacency matrix from
[`scale_adjacency`](@ref). Column `i` of `H * Â` is the sum of the states of account `i`'s counterparties, divided by
`d̄`, because `A[j, i] = 1` exactly when `j` traded with `i`. The same weights update every account, so the number of
weights does not depend on the number of accounts.

### Fields
- `W₁::Matrix{Float32}`: the weights on each account's own state (output length × input length).
- `W₂::Matrix{Float32}`: the weights on the scaled sum of the counterparties' states (output length × input length).
- `b::Vector{Float32}`: the bias (output length), added to every account.
- `σ::Function`: the activation, applied to each entry, for example `relu`.

### Example
```julia
layer = MyGraphLayer(W₁, W₂, b, relu);
H_next = layer(H, Â); # (output length × accounts)
```
"""
struct MyGraphLayer
    W₁::Matrix{Float32} # the weights on each account's own state
    W₂::Matrix{Float32} # the weights on the scaled sum of the counterparties' states
    b::Vector{Float32} # the bias
    σ::Function # the activation
end
Flux.@layer MyGraphLayer # tells Flux that W₁, W₂, and b are weights it can train

"""
    (layer::MyGraphLayer)(H::AbstractMatrix, Â::AbstractMatrix)

Apply one graph layer: `σ.(W₁ * H .+ W₂ * (H * Â) .+ b)`. The state matrix `H` has one column per account
(input length × accounts), and `Â` is the scaled adjacency matrix (accounts × accounts). Returns the new state
matrix (output length × accounts).
"""
function (layer::MyGraphLayer)(H::AbstractMatrix, Â::AbstractMatrix)
    own = layer.W₁ * H; # each account's own state, weighted
    neighbors = layer.W₂ * (H * Â); # the sum of each account's counterparties' states, divided by d̄, weighted
    return layer.σ.(own .+ neighbors .+ layer.b);
end

"""
    MyGraphNetwork

The graph network: three graph layers ([`MyGraphLayer`](@ref)), then a head that turns each account's final state
into two scores, one for a legitimate account and one for a ring member. One layer reaches each account's
counterparties, two layers reach the counterparties of the counterparties, and three layers reach one step further.

### Fields
- `layer₁::MyGraphLayer`, `layer₂::MyGraphLayer`, `layer₃::MyGraphLayer`: the three graph layers.
- `head::Dense`: the output layer, `W * h .+ b` for each account's state `h`, with no activation.
"""
struct MyGraphNetwork
    layer₁::MyGraphLayer
    layer₂::MyGraphLayer
    layer₃::MyGraphLayer
    head::Dense
end
Flux.@layer MyGraphNetwork

"""
    (model::MyGraphNetwork)(X::AbstractMatrix, Â::AbstractMatrix)

Run the graph network on the summary numbers `X` (6 × accounts) and the scaled adjacency matrix `Â`. Returns the
scores (2 × accounts): row 1 for a legitimate account and row 2 for a ring member.
"""
function (model::MyGraphNetwork)(X::AbstractMatrix, Â::AbstractMatrix)
    H₁ = model.layer₁(X, Â); # each account's state after one step through the graph
    H₂ = model.layer₂(H₁, Â); # after two steps
    H₃ = model.layer₃(H₂, Â); # after three steps
    return model.head(H₃);
end

"""
    MyFlatNetwork

The flat network: three dense layers with the same lengths as the graph network's layers, then the same head. Each
dense layer computes `σ.(W * H .+ b)`, the graph layer without the counterparties' term, so each account's scores
depend only on its own summary numbers.

### Fields
- `layer₁::Dense`, `layer₂::Dense`, `layer₃::Dense`: the three dense layers, with the ReLU activation.
- `head::Dense`: the output layer, with no activation.
"""
struct MyFlatNetwork
    layer₁::Dense
    layer₂::Dense
    layer₃::Dense
    head::Dense
end
Flux.@layer MyFlatNetwork

"""
    (model::MyFlatNetwork)(X::AbstractMatrix, Â::AbstractMatrix)

Run the flat network on the summary numbers `X` (6 × accounts). The flat network takes the scaled adjacency matrix
`Â` so that the same training function trains both networks, and it never uses `Â`. Returns the scores
(2 × accounts).
"""
function (model::MyFlatNetwork)(X::AbstractMatrix, Â::AbstractMatrix)
    H₁ = model.layer₁(X); # each account's state from its own summary numbers
    H₂ = model.layer₂(H₁);
    H₃ = model.layer₃(H₂);
    return model.head(H₃);
end

"""
    build_graph_layer(n_in::Int, n_out::Int; rng::AbstractRNG, σ::Function)::MyGraphLayer

Build one [`MyGraphLayer`](@ref) with random starting weights. The weights `W₁` and `W₂` are drawn with
[the `Flux.glorot_uniform(...)` function](https://fluxml.ai/Flux.jl/stable/reference/utilities/#Flux.glorot_uniform),
and the bias starts at zero.

### Arguments
- `n_in::Int`, `n_out::Int`: the input and output lengths of each account's state.
- `rng::AbstractRNG`: the random number generator of the starting weights.
- `σ::Function`: the activation, for example `relu`.
"""
function build_graph_layer(n_in::Int, n_out::Int; rng::AbstractRNG, σ::Function)::MyGraphLayer
    W₁ = Flux.glorot_uniform(rng, n_out, n_in);
    W₂ = Flux.glorot_uniform(rng, n_out, n_in);
    b = zeros(Float32, n_out);
    return MyGraphLayer(W₁, W₂, b, σ);
end

"""
    build_dense_layer(n_in::Int, n_out::Int; rng::AbstractRNG, σ::Function)::Dense

Build one [`Flux.Dense`](https://fluxml.ai/Flux.jl/stable/reference/models/layers/#Flux.Dense) layer,
`σ.(W * H .+ b)`, with the weights `W` drawn with `Flux.glorot_uniform(...)` and the bias at zero.

### Arguments
- `n_in::Int`, `n_out::Int`: the input and output lengths of each account's state.
- `rng::AbstractRNG`: the random number generator of the starting weights.
- `σ::Function`: the activation, for example `relu`, or `identity` for none.
"""
function build_dense_layer(n_in::Int, n_out::Int; rng::AbstractRNG, σ::Function)::Dense
    W = Flux.glorot_uniform(rng, n_out, n_in);
    b = zeros(Float32, n_out);
    return Dense(W, b, σ);
end

"""
    build_graph_network(n_in::Int, hidden::Int, n_out::Int; seed::Int)::MyGraphNetwork

Build the graph network ([`MyGraphNetwork`](@ref)) with random starting weights: three graph layers with the ReLU
activation, `n_in → hidden → hidden → hidden`, then a head `hidden → n_out` with no activation.

### Arguments
- `n_in::Int`: the number of summary numbers per account (6).
- `hidden::Int`: the length of each account's state in the three graph layers.
- `n_out::Int`: the number of scores per account (2: legitimate account, ring member).
- `seed::Int`: the seed of the starting weights.

### Example
```julia
graph_network = build_graph_network(6, 32, 2; seed = 11);
scores = graph_network(graph.X, scale_adjacency(graph.A).Â); # (2 × accounts)
```
"""
function build_graph_network(n_in::Int, hidden::Int, n_out::Int; seed::Int)::MyGraphNetwork
    rng = Xoshiro(seed); # the random number generator of the starting weights
    layer₁ = build_graph_layer(n_in, hidden; rng = rng, σ = relu);
    layer₂ = build_graph_layer(hidden, hidden; rng = rng, σ = relu);
    layer₃ = build_graph_layer(hidden, hidden; rng = rng, σ = relu);
    head = build_dense_layer(hidden, n_out; rng = rng, σ = identity);
    return MyGraphNetwork(layer₁, layer₂, layer₃, head);
end

"""
    build_flat_network(n_in::Int, hidden::Int, n_out::Int; seed::Int)::MyFlatNetwork

Build the flat network ([`MyFlatNetwork`](@ref)) with the same layer lengths as
[`build_graph_network`](@ref): three dense layers with the ReLU activation, `n_in → hidden → hidden → hidden`,
then a head `hidden → n_out` with no activation.

### Arguments
- `n_in::Int`, `hidden::Int`, `n_out::Int`, `seed::Int`: the same as for `build_graph_network`.

### Example
```julia
flat_network = build_flat_network(6, 32, 2; seed = 11);
```
"""
function build_flat_network(n_in::Int, hidden::Int, n_out::Int; seed::Int)::MyFlatNetwork
    rng = Xoshiro(seed); # the random number generator of the starting weights
    layer₁ = build_dense_layer(n_in, hidden; rng = rng, σ = relu);
    layer₂ = build_dense_layer(hidden, hidden; rng = rng, σ = relu);
    layer₃ = build_dense_layer(hidden, hidden; rng = rng, σ = relu);
    head = build_dense_layer(hidden, n_out; rng = rng, σ = identity);
    return MyFlatNetwork(layer₁, layer₂, layer₃, head);
end

# --- Training and scoring ----------------------------------------------------------------------------------------

"""
    weighted_cross_entropy(model, X::Matrix{Float32}, Â::Matrix{Float32}, Y::Matrix{Float32},
        weights::Vector{Float32})

The loss of the network: the weighted average, over the accounts, of minus the log probability that the network
gives each account's true label. The probabilities come from the scores with the softmax,
[the `Flux.logsoftmax(...)` function](https://fluxml.ai/Flux.jl/stable/reference/models/nnlib/#NNlib.logsoftmax).
An account with weight zero (a held-out account) does not enter the loss.

### Arguments
- `model`: a `MyGraphNetwork` or a `MyFlatNetwork`.
- `X::Matrix{Float32}`: the summary numbers (6 × accounts).
- `Â::Matrix{Float32}`: the scaled adjacency matrix (accounts × accounts).
- `Y::Matrix{Float32}`: the one-hot labels (2 × accounts): `Y[1, i] = 1` for a legitimate account and `Y[2, i] = 1`
  for a ring member.
- `weights::Vector{Float32}`: the loss weight of each account.

### Returns
- the loss (dimensionless, `Float32`).
"""
function weighted_cross_entropy(model, X::Matrix{Float32}, Â::Matrix{Float32}, Y::Matrix{Float32},
    weights::Vector{Float32})

    scores = model(X, Â); # the scores of each account (2 × accounts)
    log_p = Flux.logsoftmax(scores; dims = 1); # the log probability of each label (2 × accounts)
    log_p_true = vec(sum(Y .* log_p; dims = 1)); # the log probability of each account's true label
    return -sum(weights .* log_p_true) / sum(weights);
end

"""
    train_network!(model, X::Matrix{Float32}, Â::Matrix{Float32}, y::Vector{Int}, mask::AbstractVector{Bool};
        epochs::Int, learning_rate::Float64, class_weights::Vector{Float32})::Vector{Float64}

Train a network on the training accounts. The network sees every account's summary numbers and every transfer,
but the loss ([`weighted_cross_entropy`](@ref)) counts only the accounts with `mask[i] == true`. Each training
account's loss is weighted by its label's class weight, so that missing a ring member costs more than flagging a
legitimate account. Each epoch passes the loss function and its arguments to
[the `Flux.withgradient(...)` function](https://fluxml.ai/Flux.jl/stable/reference/training/gradients/#Flux.withgradient-Tuple{Any,%20AbstractADType,%20Vararg{Any}}),
which returns the loss and its gradient, and takes one step of the
[`Adam` optimizer](https://fluxml.ai/Flux.jl/stable/reference/training/optimisers/#Optimisers.Adam). The weights
of `model` change in place.

### Arguments
- `model`: a `MyGraphNetwork` or a `MyFlatNetwork`.
- `X::Matrix{Float32}`: the summary numbers (6 × accounts).
- `Â::Matrix{Float32}`: the scaled adjacency matrix from [`scale_adjacency`](@ref) (accounts × accounts).
- `y::Vector{Int}`: the label of each account, `1` for a ring member and `0` for a legitimate account.
- `mask::AbstractVector{Bool}`: `true` for a training account.
- `epochs::Int`: the number of training passes over the accounts.
- `learning_rate::Float64`: the step size of the Adam optimizer.
- `class_weights::Vector{Float32}`: the loss weight of a legitimate account and of a ring member, in that order.

### Returns
- `Vector{Float64}`: the loss in each epoch, before that epoch's step (dimensionless).

### Example
```julia
Â = scale_adjacency(graph.A).Â;
losses = train_network!(graph_network, graph.X, Â, graph.y, account_split.train; epochs = 300,
    learning_rate = 0.01, class_weights = Float32[1.0, 5.0]);
```
"""
function train_network!(model, X::Matrix{Float32}, Â::Matrix{Float32}, y::Vector{Int}, mask::AbstractVector{Bool};
    epochs::Int, learning_rate::Float64, class_weights::Vector{Float32})::Vector{Float64}

    # initialize -
    N = length(y); # the number of accounts
    n_classes = length(class_weights); # the number of labels (2)

    # the one-hot labels: row 1 is a legitimate account, and row 2 is a ring member -
    Y = zeros(Float32, n_classes, N);
    for i ∈ 1:N
        Y[y[i] + 1, i] = 1.0f0; # label 0 goes in row 1, and label 1 in row 2
    end

    # the loss weight of each account: its class weight for a training account, and zero for a held-out account -
    weights = zeros(Float32, N);
    for i ∈ 1:N
        if mask[i] == true
            weights[i] = class_weights[y[i] + 1];
        end
    end

    # main loop: one Adam step per epoch -
    optimizer_state = Flux.setup(Flux.Adam(learning_rate), model); # the state of the optimizer for each weight
    losses = zeros(Float64, epochs);
    for epoch ∈ 1:epochs
        result = Flux.withgradient(weighted_cross_entropy, model, X, Â, Y, weights); # the loss and its gradient
        Flux.update!(optimizer_state, model, result.grad[1]); # grad[1] is the gradient with respect to the model
        losses[epoch] = result.val;
    end

    # checks -
    @assert all(isfinite, losses) "the loss must be a number after every epoch"

    # return -
    return losses;
end

"""
    predict_labels(model, X::Matrix{Float32}, Â::Matrix{Float32})::Vector{Int}

The label the network predicts for each account: `1` (ring member) when the ring-member score is the larger one,
and `0` (legitimate account) otherwise.

### Example
```julia
predicted = predict_labels(graph_network, graph.X, Â);
```
"""
function predict_labels(model, X::Matrix{Float32}, Â::Matrix{Float32})::Vector{Int}
    scores = model(X, Â); # (2 × accounts)
    N = size(scores, 2);
    predicted = zeros(Int, N);
    for i ∈ 1:N
        if scores[2, i] > scores[1, i]
            predicted[i] = 1;
        end
    end
    return predicted;
end

"""
    classification_scores(predicted::Vector{Int}, y::Vector{Int}, mask::AbstractVector{Bool})::NamedTuple

Score the predicted labels against the true labels on the accounts with `mask[i] == true`. A ring member is a
positive:

- a true positive is a ring member the network flags, and a false negative is a ring member it misses.
- a false positive is a legitimate account the network flags, and a true negative is a legitimate account it clears.

The precision is `tp / (tp + fp)`, the share of the flagged accounts that are ring members. The recall is
`tp / (tp + fn)`, the share of the ring members the network flags. The F1 score is
`2 * precision * recall / (precision + recall)`. Each is zero when its denominator is zero.

### Returns
- `NamedTuple` with the fields `tp`, `fp`, `fn`, `tn` (`Int`, counts of accounts) and `precision`, `recall`, `f1`
  (`Float64`, between `0` and `1`).

### Example
```julia
scores = classification_scores(predicted, graph.y, account_split.test);
scores.f1
```
"""
function classification_scores(predicted::Vector{Int}, y::Vector{Int}, mask::AbstractVector{Bool})::NamedTuple

    # count the four outcomes on the masked accounts -
    tp = 0;
    fp = 0;
    fn = 0;
    tn = 0;
    for i ∈ 1:length(y)
        if mask[i] == true
            if predicted[i] == 1 && y[i] == 1
                tp = tp + 1; # a ring member, flagged
            elseif predicted[i] == 1 && y[i] == 0
                fp = fp + 1; # a legitimate account, flagged
            elseif predicted[i] == 0 && y[i] == 1
                fn = fn + 1; # a ring member, missed
            else
                tn = tn + 1; # a legitimate account, cleared
            end
        end
    end

    # the precision, the recall, and the F1 score -
    precision = 0.0;
    if tp + fp > 0
        precision = tp / (tp + fp);
    end
    recall = 0.0;
    if tp + fn > 0
        recall = tp / (tp + fn);
    end
    f1 = 0.0;
    if precision + recall > 0.0
        f1 = 2 * precision * recall / (precision + recall);
    end

    # checks -
    @assert tp + fp + fn + tn == sum(mask) "every masked account must have one outcome"

    # return -
    return (tp = tp, fp = fp, fn = fn, tn = tn, precision = precision, recall = recall, f1 = f1);
end
