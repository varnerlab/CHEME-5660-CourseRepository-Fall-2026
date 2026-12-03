# orders.jl: list, cancel, or change the open orders of the paper account, from the terminal.
#
# WHAT THIS FILE IS
# This script is part of this example only. The practicum does not ship it. In the practicum, place each order as
# the ticket writes it, and let the next paper run cancel the orders that have not filled.
#
# THE COMMANDS
# Run each command from a terminal in this folder:
#   julia --project=. --startup-file=no orders.jl list                              list the open orders
#   julia --project=. --startup-file=no orders.jl cancel prac-20261203-02           cancel one order, by its tag
#   julia --project=. --startup-file=no orders.jl cancel all                        cancel every open order
#   julia --project=. --startup-file=no orders.jl price prac-20261203-02 25.90      change the limit price of an order
#   julia --project=. --startup-file=no orders.jl market prac-20261203-02           cancel an order, and send its
#                                                                                   unfilled quantity as a market order
# Each command that changes an order says what it will do and asks y or n first.
#
# WHAT HAPPENS TO THE TAGS
# Alpaca keeps the tag of an order, its client_order_id, for that order only. A new price or a market order makes a
# new order, so this script gives the new order the old tag with a number added: prac-20261203-02 becomes
# prac-20261203-02-1, and then prac-20261203-02-2. The next paper run reads the new order's fill and marks it "not
# matched" to the ticket, because the ticket does not list the new tag. The shares still count, because each paper
# run reads the account's positions.
#
# WHICH ORDERS THE MARKET COMMAND SWITCHES
# The market command switches a stock or ETF order, and an option order with one leg that opens a position, such as
# the put or the call of a collar. For any other order, cancel it with the cancel command, and place the new order in
# the Alpaca paper dashboard.

# Load the practicum's code. The paper client, alpaca_call, and orders_with_legs come from src/Paper.jl -
include(joinpath(@__DIR__, "Include.jl"));
using Alpaca: MyReplaceOrderEndpointModel; # the request that changes an open order

# The commands of this script, for the message that a wrong command prints -
const ORDERS_USAGE = "Usage: julia --project=. --startup-file=no orders.jl list | cancel <tag> | cancel all | " *
    "price <tag> <limit price> | market <tag>";

"""
    order_table(raw::DataFrame) -> DataFrame

Write one row for each order in Alpaca's table of orders, with the legs of a multi-leg order joined into its row.

### Arguments

- `raw`: Alpaca's table of orders, from `MyOrdersEndpointModel`, with each multi-leg order followed by its legs.

### Returns

- A table with the columns `id`, `tag`, `symbol`, `asset_class`, `side`, `type`, `qty`, `filled`, `limit_price`,
  `status`, `order_class`, and `intent`. A multi-leg order lists the symbols and the sides of its legs, each separated
  by spaces. A missing quantity or price is `0.0`, and a missing text is `""`.

### Method

Skip each leg row, whose `parent_id` names its order. Give each order the symbols and the sides of its legs.
"""
function order_table(raw::DataFrame)::DataFrame

    # The table of orders, one row for each order -
    result = DataFrame(id = String[], tag = String[], symbol = String[], asset_class = String[], side = String[],
        type = String[], qty = Float64[], filled = Float64[], limit_price = Float64[], status = String[],
        order_class = String[], intent = String[]);
    if nrow(raw) == 0
        return result;
    end

    for k ∈ 1:nrow(raw)
        # A leg row belongs to the order above it -
        if !ismissing(raw.parent_id[k])
            continue;
        end

        # The symbol and the side of the order, or the symbols and the sides of its legs -
        symbol = coalesce(raw.symbol[k], "");
        side = coalesce(raw.side[k], "");
        leg_symbols = String[];
        leg_sides = String[];
        for i ∈ 1:nrow(raw)
            if isequal(raw.parent_id[i], raw.id[k])
                push!(leg_symbols, coalesce(raw.symbol[i], ""));
                push!(leg_sides, coalesce(raw.side[i], ""));
            end
        end
        if !isempty(leg_symbols)
            symbol = join(leg_symbols, " ");
            side = join(leg_sides, " ");
        end

        # Add the order's row -
        push!(result, (raw.id[k], coalesce(raw.client_order_id[k], ""), symbol, coalesce(raw.asset_class[k], ""),
            side, coalesce(raw.type[k], ""), coalesce(raw.qty[k], 0.0), coalesce(raw.filled_qty[k], 0.0),
            coalesce(raw.limit_price[k], 0.0), coalesce(raw.status[k], ""), coalesce(raw.order_class[k], ""),
            coalesce(raw.position_intent[k], "")));
    end
    return result;
end

"""
    open_orders(client::AlpacaClient) -> DataFrame

Read the open orders of the paper account.

### Arguments

- `client`: The client of the paper account, from `paper_client`.

### Returns

- The open orders, newest first, with the columns of `order_table`.

### Method

Ask Alpaca for the open orders with `MyOrdersEndpointModel`, put the legs under each multi-leg order with
`orders_with_legs`, and write one row for each order with `order_table`.
"""
function open_orders(client::AlpacaClient)::DataFrame
    raw = alpaca_call(api, "the open orders (MyOrdersEndpointModel)", client,
        MyOrdersEndpointModel(status = "open", limit = 500));
    return order_table(orders_with_legs(client, raw));
end

"""
    print_orders(orders::DataFrame) -> Nothing

Print one line for each order: its tag, symbol, side, quantity, filled quantity, type, limit price, and status.

### Arguments

- `orders`: The orders, from `open_orders`.

### Returns

- `nothing`.
"""
function print_orders(orders::DataFrame)::Nothing

    # An account with no open order -
    if nrow(orders) == 0
        println("The paper account has no open orders.");
        return nothing;
    end

    # One line for each order, under a header line -
    println(rpad("Tag", 21), " ", rpad("Symbol", 21), " ", rpad("Side", 5), " ", rpad("Qty", 7), " ", rpad("Filled", 7),
        " ", rpad("Type", 7), " ", rpad("Limit", 9), " ", "Status");
    for k ∈ 1:nrow(orders)
        limit_text = "";
        if orders.type[k] == "limit"
            limit_text = @sprintf("%.2f", orders.limit_price[k]);
        end
        println(rpad(orders.tag[k], 21), " ", rpad(orders.symbol[k], 21), " ", rpad(orders.side[k], 5), " ",
            rpad(@sprintf("%g", orders.qty[k]), 7), " ", rpad(@sprintf("%g", orders.filled[k]), 7), " ",
            rpad(orders.type[k], 7), " ", rpad(limit_text, 9), " ", orders.status[k]);
    end
    return nothing;
end

"""
    order_row(orders::DataFrame, tag::String) -> Int

Find the row of an order by its tag.

### Arguments

- `orders`: The orders, from `open_orders`.
- `tag`: The tag of the order, its `client_order_id`, such as `"prac-20261203-02"`.

### Returns

- The row of the order, or `0` when no open order has this tag.
"""
function order_row(orders::DataFrame, tag::String)::Int
    for k ∈ 1:nrow(orders)
        if orders.tag[k] == tag
            return k;
        end
    end
    return 0;
end

"""
    next_tag(tag::String) -> String

Make the tag of the new order that replaces an order.

### Arguments

- `tag`: The tag of the order that the new order replaces, such as `"prac-20261203-02"`.

### Returns

- The tag with a number added, `"prac-20261203-02-1"`, or with its added number raised by one, `"prac-20261203-02-2"`
  for `"prac-20261203-02-1"`.

### Method

A ticket's tag has three parts separated by `-`: `prac`, the date, and the order's number. A tag with a fourth part
already has an added number, so raise that number by one. Otherwise, add `-1`.
"""
function next_tag(tag::String)::String
    parts = split(tag, "-");
    if length(parts) == 4
        added = tryparse(Int, parts[4]);
        if !isnothing(added)
            return join(parts[1:3], "-") * "-" * string(added + 1);
        end
    end
    return tag * "-1";
end

"""
    answer_is_yes(question::String) -> Bool

Ask a question in the terminal, and read a y or n answer.

### Arguments

- `question`: The question, such as `"Cancel this order?"`.

### Returns

- `true` when the answer is `y`, and `false` for any other answer.
"""
function answer_is_yes(question::String)::Bool
    print(question, " [y/n] ");
    answer = readline();
    return lowercase(strip(answer)) == "y";
end

"""
    cancel_by_tag(client::AlpacaClient, orders::DataFrame, tag::String) -> Nothing

Cancel one open order, by its tag, after a y/n question.

### Arguments

- `client`: The client of the paper account, from `paper_client`.
- `orders`: The open orders, from `open_orders`.
- `tag`: The tag of the order to cancel.

### Returns

- `nothing`. The function prints what it did.
"""
function cancel_by_tag(client::AlpacaClient, orders::DataFrame, tag::String)::Nothing

    # Find the order -
    k = order_row(orders, tag);
    if k == 0
        println("No open order has the tag $(tag). Run orders.jl list to see the open orders.");
        return nothing;
    end

    # Ask, then cancel -
    println("Cancel $(tag): $(orders.side[k]) $(orders.qty[k]) of $(orders.symbol[k]), $(orders.filled[k]) filled so far.");
    if !answer_is_yes("Cancel this order?")
        println("Nothing was canceled.");
        return nothing;
    end
    alpaca_call(cancel, "the cancel of the order $(tag) (cancel, the orders endpoint)", client, orders.id[k]);
    println("Alpaca received the cancel of $(tag). Run orders.jl list to check that the order is gone.");
    return nothing;
end

"""
    cancel_every_order(client::AlpacaClient, orders::DataFrame) -> Nothing

Cancel every open order of the paper account, after one y/n question.

### Arguments

- `client`: The client of the paper account, from `paper_client`.
- `orders`: The open orders, from `open_orders`.

### Returns

- `nothing`. The function prints what it did. A cancel that Alpaca refuses, such as the cancel of an order that filled
  a moment before, is printed, and the next order is canceled.
"""
function cancel_every_order(client::AlpacaClient, orders::DataFrame)::Nothing

    # An account with no open order -
    if nrow(orders) == 0
        println("The paper account has no open orders.");
        return nothing;
    end

    # Ask once, then cancel each order -
    print_orders(orders);
    if !answer_is_yes("Cancel all $(nrow(orders)) open orders?")
        println("Nothing was canceled.");
        return nothing;
    end
    for k ∈ 1:nrow(orders)
        try
            alpaca_call(cancel, "the cancel of the order $(orders.tag[k]) (cancel, the orders endpoint)", client,
                orders.id[k]);
            println("Alpaca received the cancel of $(orders.tag[k]).");
        catch e
            # A refused cancel is printed. Any other error stops the script -
            if !(e isa PaperRequestError)
                rethrow();
            end
            println("The order $(orders.tag[k]) was not canceled. ", e.msg);
        end
    end
    return nothing;
end

"""
    change_limit_price(client::AlpacaClient, orders::DataFrame, tag::String, price::Float64) -> Nothing

Change the limit price of one open limit order, after a y/n question.

### Arguments

- `client`: The client of the paper account, from `paper_client`.
- `orders`: The open orders, from `open_orders`.
- `tag`: The tag of the order to change.
- `price`: The new limit price: USD per share for a stock or ETF, and USD per share of the underlying for an option.

### Returns

- `nothing`. The function prints the tag of the new order.

### Method

Alpaca replaces the order with a new order at the new price. The new order gets the tag from `next_tag`.
"""
function change_limit_price(client::AlpacaClient, orders::DataFrame, tag::String, price::Float64)::Nothing

    # Find the order. Only a limit order has a limit price -
    k = order_row(orders, tag);
    if k == 0
        println("No open order has the tag $(tag). Run orders.jl list to see the open orders.");
        return nothing;
    end
    if orders.type[k] != "limit"
        println("The order $(tag) is a $(orders.type[k]) order, which has no limit price to change.");
        return nothing;
    end

    # Ask, then replace the order -
    new_tag = next_tag(tag);
    println("Change $(tag), $(orders.side[k]) $(orders.qty[k]) of $(orders.symbol[k]), from a limit of " *
        "$(orders.limit_price[k]) to $(price). The new order gets the tag $(new_tag).");
    if !answer_is_yes("Change the price?")
        println("Nothing was changed.");
        return nothing;
    end
    model = MyReplaceOrderEndpointModel(id = orders.id[k], limit_price = price, client_order_id = new_tag);
    alpaca_call(api, "the new price of the order $(tag) (MyReplaceOrderEndpointModel)", client, model);
    println("Alpaca replaced $(tag) with $(new_tag) at a limit of $(price).");
    return nothing;
end

"""
    wait_for_cancel(client::AlpacaClient, id::String) -> NamedTuple

Wait up to 20 seconds for Alpaca to finish the cancel of an order.

### Arguments

- `client`: The client of the paper account, from `paper_client`.
- `id`: Alpaca's identifier of the order.

### Returns

- A named tuple `(status, filled)`: the order's last status, such as `"canceled"` or `"filled"`, and its filled quantity.

### Method

Each second, read the order with `MyOrderEndpointModel`. Stop when the status says the order is done.
"""
function wait_for_cancel(client::AlpacaClient, id::String)::NamedTuple

    # The statuses of an order that is done -
    done = ["canceled", "filled", "expired", "rejected"];

    # Read the order once each second -
    status = "";
    filled = 0.0;
    for k ∈ 1:20
        sleep(1.0);
        rows = alpaca_call(api, "the order $(id) (MyOrderEndpointModel)", client, MyOrderEndpointModel(id = id));
        status = coalesce(rows.status[1], "");
        filled = coalesce(rows.filled_qty[1], 0.0);
        if status in done
            return (status = status, filled = filled);
        end
    end
    return (status = status, filled = filled);
end

"""
    switch_to_market(client::AlpacaClient, orders::DataFrame, tag::String) -> Nothing

Cancel one open order, and send its unfilled quantity as a market order, after a y/n question.

### Arguments

- `client`: The client of the paper account, from `paper_client`.
- `orders`: The open orders, from `open_orders`.
- `tag`: The tag of the order to switch.

### Returns

- `nothing`. The function prints what it did.

### Method

1. Check that the order is a stock or ETF order, or an option order with one leg that opens a position.
2. Cancel the order, and wait for Alpaca to confirm the cancel with `wait_for_cancel`. When Alpaca does not confirm
   it, send nothing, so that the old order and the new order cannot both fill.
3. Send the quantity that did not fill as a market order for the day, with the tag from `next_tag`.
"""
function switch_to_market(client::AlpacaClient, orders::DataFrame, tag::String)::Nothing

    # Find the order -
    k = order_row(orders, tag);
    if k == 0
        println("No open order has the tag $(tag). Run orders.jl list to see the open orders.");
        return nothing;
    end

    # Only a stock or ETF order, or a one-leg option order that opens a position, can switch -
    is_stock = orders.asset_class[k] == "us_equity";
    is_option = orders.asset_class[k] == "us_option" && orders.order_class[k] != "mleg" &&
        endswith(orders.intent[k], "_to_open");
    if !is_stock && !is_option
        println("The market command switches only a stock or ETF order, or an option order with one leg that opens a " *
            "position. Cancel $(tag) with orders.jl cancel, and place the new order in the Alpaca paper dashboard.");
        return nothing;
    end

    # Ask -
    new_tag = next_tag(tag);
    println("Cancel $(tag), $(orders.side[k]) $(orders.qty[k]) of $(orders.symbol[k]), and send the quantity that has " *
        "not filled as a market order with the tag $(new_tag).");
    if !answer_is_yes("Switch this order to a market order?")
        println("Nothing was changed.");
        return nothing;
    end

    # Cancel the order, and wait for Alpaca to confirm the cancel -
    alpaca_call(cancel, "the cancel of the order $(tag) (cancel, the orders endpoint)", client, orders.id[k]);
    final = wait_for_cancel(client, orders.id[k]);
    if final.status == "filled"
        println("The order $(tag) filled before the cancel, so no market order was sent.");
        return nothing;
    end
    if final.status != "canceled" && final.status != "expired"
        println("Alpaca has not confirmed the cancel of $(tag) (status $(final.status)), so no market order was sent. " *
            "Run orders.jl list, and try again when the order is gone.");
        return nothing;
    end

    # The quantity that did not fill -
    remaining = orders.qty[k] - final.filled;
    if remaining <= 0.0
        println("The order $(tag) has no unfilled quantity, so no market order was sent.");
        return nothing;
    end

    # Send the market order: shares for a stock or ETF, contracts for an option -
    sent = nothing;
    if is_stock
        quantity = remaining;
        if isinteger(remaining)
            quantity = Int(remaining);
        end
        model = MyEquityOrderModel(symbol = orders.symbol[k], side = orders.side[k], qty = quantity);
        sent = alpaca_call(submit, "the market order $(new_tag) (submit, the orders endpoint)", client, model;
            type = "market", time_in_force = "day", client_order_id = new_tag);
    else
        leg = MyOptionLegModel(symbol = orders.symbol[k], side = orders.side[k], ratio = 1);
        sent = alpaca_call(submit, "the market order $(new_tag) (submit, the orders endpoint)", client, leg;
            qty = Int(remaining), type = "market", time_in_force = "day", client_order_id = new_tag);
    end
    println("Sent $(new_tag): $(orders.side[k]) $(remaining) of $(orders.symbol[k]) at market. Alpaca's status: $(sent.status).");
    return nothing;
end

"""
    orders_main(words::Vector{String}) -> Int

Read the command, and run it.

### Arguments

- `words`: The words after `orders.jl` on the command line, such as `["cancel", "prac-20261203-02"]`.

### Returns

- `0` when the command ran, and `1` when the command was not valid or a request failed.
"""
function orders_main(words::Vector{String})::Int

    # Check the command before any request -
    valid = false;
    price = 0.0;
    if length(words) == 1 && words[1] == "list"
        valid = true;
    elseif length(words) == 2 && (words[1] == "cancel" || words[1] == "market")
        valid = true;
    elseif length(words) == 3 && words[1] == "price"
        parsed = tryparse(Float64, words[3]);
        if !isnothing(parsed) && parsed > 0.0
            valid = true;
            price = parsed;
        end
    end
    if !valid
        println(stderr, ORDERS_USAGE);
        return 1;
    end

    # Read the open orders, and run the command. A failed request prints its message -
    try
        client = paper_client();
        orders = open_orders(client);
        if words[1] == "list"
            print_orders(orders);
        elseif words[1] == "cancel" && words[2] == "all"
            cancel_every_order(client, orders);
        elseif words[1] == "cancel"
            cancel_by_tag(client, orders, words[2]);
        elseif words[1] == "price"
            change_limit_price(client, orders, words[2], price);
        else
            switch_to_market(client, orders, words[2]);
        end
    catch err
        println(stderr, sprint(showerror, err));
        return 1;
    end
    return 0;
end

# Run the command when this file runs as a script -
if abspath(PROGRAM_FILE) == @__FILE__
    exit(orders_main(ARGS));
end
