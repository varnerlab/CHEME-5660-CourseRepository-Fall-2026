# L15b: check the helpers of the money-laundering example. Instructor only.
#
# Run from the repository root (about a minute):
#
#   julia --project=. lectures/week-15/L15b/what-could-be/scripts/check_laundering.jl
#
# The checks: the adjacency matrix is symmetric with no self-loops, the rings hold the planted share of the
# accounts, the scaled adjacency matrix divides by the average number of counterparties, one graph layer returns one
# state per account, the scores count a known case, and, with the starting constants of the notebook, the first loss
# of the graph network is below 5 and its F1 score on the held-out accounts is higher than that of the flat network.

include(joinpath(@__DIR__, "..", "Packages.jl"))
include(joinpath(@__DIR__, "..", "src", "Laundering.jl"))
using Test

# the starting constants of the notebook -
n_accounts = 1000; # the number of accounts in the bank
ring_fraction = 0.16; # the share of the accounts the generator puts in a laundering ring
ring_sizes = 8:14; # the number of accounts in each ring
p_edge = 0.009; # the probability that one account makes an ordinary transfer to another
p_chord = 0.45; # the probability of each extra transfer inside a ring
transfer_amount = truncated(Normal(3000.0, 2500.0); lower = 0.0); # the amount of one ordinary transfer (USD)
feature_noise = 0.5; # the monitoring noise on each summary number
train_fraction = 0.7; # the share of each kind of account used for training
hidden_width = 32; # the length of each account's state in the hidden layers
epochs = 300; # the number of training passes over the accounts
learning_rate = 0.01; # the step size of the Adam optimizer
class_weights = Float32[1.0, 5.0]; # the loss weight of a legitimate account and of a ring member
my_seed = 11; # the seed of the random draws

graph = simulate_transaction_graph(n_accounts = n_accounts, ring_fraction = ring_fraction, ring_sizes = ring_sizes,
    p_edge = p_edge, p_chord = p_chord, transfer_amount = transfer_amount, feature_noise = feature_noise,
    seed = my_seed);
scaled = scale_adjacency(graph.A); # the scaled adjacency matrix Â = A / d̄ and the average d̄

@testset "the transaction graph" begin
    @test size(graph.A) == (n_accounts, n_accounts)
    @test graph.A == transpose(graph.A)
    self_loops = 0; # the number of accounts with a transfer to themselves
    for i ∈ 1:n_accounts
        if graph.A[i, i] != 0.0f0
            self_loops = self_loops + 1;
        end
    end
    @test self_loops == 0
    @test size(graph.X) == (6, n_accounts)
    @test length(graph.y) == n_accounts

    # the rings hold the planted share, less at most one ring that did not fit -
    target = round(Int, ring_fraction * n_accounts);
    members = sum(graph.y);
    @test members <= target
    @test members > target - first(ring_sizes)

    # each ring has a size from ring_sizes, and the labels match the ring ids -
    for r ∈ 1:maximum(graph.rings)
        size_r = count(graph.rings .== r);
        @test size_r >= first(ring_sizes)
        @test size_r <= last(ring_sizes)
    end
    @test all((graph.rings .> 0) .== (graph.y .== 1))

    # each summary number has a mean of zero and a standard deviation of one -
    for k ∈ 1:6
        @test abs(mean(graph.X[k, :])) < 1e-4
        @test isapprox(std(graph.X[k, :]), 1.0; atol = 1e-4)
    end
end

@testset "the train and test split" begin
    account_split = split_accounts(graph.y; train_fraction = train_fraction, seed = my_seed);
    @test all(account_split.train .!= account_split.test)
    @test sum(account_split.train .& (graph.y .== 1)) == round(Int, train_fraction * sum(graph.y))
    @test sum(account_split.train .& (graph.y .== 0)) == round(Int, train_fraction * sum(graph.y .== 0))
end

@testset "one graph layer" begin
    network = build_graph_network(6, hidden_width, 2; seed = my_seed);
    H = network.layer₁(graph.X, scaled.Â);
    @test size(H) == (hidden_width, n_accounts)
    @test all(H .>= 0.0f0) # the ReLU activation is never negative

    # the layer adds the states of each account's counterparties -
    layer = MyGraphLayer(ones(Float32, 1, 1), ones(Float32, 1, 1), zeros(Float32, 1), identity);
    A_small = Float32[0 1 1; 1 0 0; 1 0 0];
    H_small = Float32[1 10 100];
    @test layer(H_small, A_small) ≈ Float32[1 + 10 + 100 10 + 1 100 + 1]

    # the three accounts have 2, 1, and 1 counterparties, so d̄ = 4/3 and Â = A / d̄ -
    small = scale_adjacency(A_small);
    @test small.d̄ ≈ 4 / 3
    @test small.Â ≈ A_small .* 0.75f0
end

@testset "the classification scores" begin
    scores = classification_scores([1, 1, 0, 0], [1, 0, 1, 0], trues(4));
    @test scores.tp == 1
    @test scores.fp == 1
    @test scores.fn == 1
    @test scores.tn == 1
    @test scores.precision ≈ 0.5
    @test scores.recall ≈ 0.5
    @test scores.f1 ≈ 0.5

    # no flagged account gives a precision, a recall, and an F1 score of zero -
    none = classification_scores([0, 0, 0, 0], [1, 0, 1, 0], trues(4));
    @test none.precision == 0.0
    @test none.f1 == 0.0
end

@testset "the graph network beats the flat network" begin
    account_split = split_accounts(graph.y; train_fraction = train_fraction, seed = my_seed);
    graph_network = build_graph_network(6, hidden_width, 2; seed = my_seed);
    flat_network = build_flat_network(6, hidden_width, 2; seed = my_seed);
    graph_loss = train_network!(graph_network, graph.X, scaled.Â, graph.y, account_split.train; epochs = epochs,
        learning_rate = learning_rate, class_weights = class_weights);
    flat_loss = train_network!(flat_network, graph.X, scaled.Â, graph.y, account_split.train; epochs = epochs,
        learning_rate = learning_rate, class_weights = class_weights);
    @test length(graph_loss) == epochs
    @test graph_loss[end] < graph_loss[1]
    @test graph_loss[1] < 5.0 # with Â, the starting scores are small, so the first loss is small
    graph_predicted = predict_labels(graph_network, graph.X, scaled.Â);
    flat_predicted = predict_labels(flat_network, graph.X, scaled.Â);
    graph_scores = classification_scores(graph_predicted, graph.y, account_split.test);
    flat_scores = classification_scores(flat_predicted, graph.y, account_split.test);
    println("first loss: graph network ", round(graph_loss[1], digits = 3), ", flat network ",
        round(flat_loss[1], digits = 3))
    println("held-out F1: graph network ", round(graph_scores.f1, digits = 3), ", flat network ",
        round(flat_scores.f1, digits = 3))
    println("graph network: tp ", graph_scores.tp, ", fp ", graph_scores.fp, ", fn ", graph_scores.fn, ", tn ",
        graph_scores.tn)
    println("flat network: tp ", flat_scores.tp, ", fp ", flat_scores.fp, ", fn ", flat_scores.fn, ", tn ",
        flat_scores.tn)
    @test graph_scores.f1 > flat_scores.f1
end
