"""
Write Fig-L15b-Order-Book-book.tex, the made-up order book of the L15b order-book schematic.

The book holds five price levels of limit orders to buy (bids) and five levels of limit orders to sell (asks),
one cent apart around a mid price of 100.00 USD/share. A market buy of ORDER_SIZE shares fills against the
cheapest asks first. The script walks the order through the asks, checks the fills, and writes the bars and the
labels of the figure as TikZ commands.

December 1, 2026: written for the research project on market impact.
"""

# the made-up book: (price in USD/share, shares waiting at that price)
BIDS = [(99.99, 300), (99.98, 500), (99.97, 400), (99.96, 600), (99.95, 700)]
ASKS = [(100.01, 200), (100.02, 400), (100.03, 500), (100.04, 300), (100.05, 600)]
ORDER_SIZE = 900

# the layout of the figure: x position of each price level (cm) and bar height per share (cm)
X_STEP = 1.25
BAR_WIDTH = 0.9
HEIGHT_PER_SHARE = 3.6 / 700


def walk_the_book(asks, order_size):
    """
    Fill a market buy of order_size shares against the asks, cheapest first.

    Returns a list of (price, shares filled) for each level, and the shares left at each level.
    """
    fills = []
    left = []
    remaining = order_size
    for price, shares in asks:
        filled = min(shares, remaining)
        fills.append((price, filled))
        left.append((price, shares - filled))
        remaining = remaining - filled
    assert remaining == 0, "the asks hold fewer shares than the order"
    return fills, left


def main():
    fills, left = walk_the_book(ASKS, ORDER_SIZE)

    # the average price that the market buy pays, and the best ask before and after the order
    filled_shares = sum(f for _, f in fills)
    average_price = sum(p * f for p, f in fills) / filled_shares
    best_ask_before = ASKS[0][0]
    best_ask_after = min(p for p, s in left if s > 0)
    mid_before = (BIDS[0][0] + best_ask_before) / 2
    mid_after = (BIDS[0][0] + best_ask_after) / 2

    # checks: the order fills completely, the levels are one cent apart, and the walk moves the best ask up
    assert filled_shares == ORDER_SIZE
    for k in range(1, 5):
        assert abs((ASKS[k][0] - ASKS[k - 1][0]) - 0.01) < 1e-9
        assert abs((BIDS[k - 1][0] - BIDS[k][0]) - 0.01) < 1e-9
    assert abs(mid_before - 100.00) < 1e-9
    assert best_ask_after > best_ask_before
    assert best_ask_before < average_price < best_ask_after
    assert max(s for _, s in BIDS + ASKS) == 700

    lines = []
    lines.append("% Written by order_book_walk.py. Do not edit by hand.")
    lines.append(f"% A market buy of {ORDER_SIZE} shares: fills {fills}, average price {average_price:.4f}.")

    # the bid bars, left of the mid price; level 1 is the best bid
    bars = []
    for k, (price, shares) in enumerate(BIDS):
        x = -(k + 1) * X_STEP
        h = shares * HEIGHT_PER_SHARE
        bars.append(f"\\draw[bidbar] ({x - BAR_WIDTH / 2:.3f},0) rectangle ({x + BAR_WIDTH / 2:.3f},{h:.3f});")
        bars.append(f"\\node[price] at ({x:.3f},-0.05) {{{price:.2f}}};")
    # the ask bars, right of the mid price: the filled shares (orange) sit at the bottom of each bar
    for k, ((price, shares), (_, filled)) in enumerate(zip(ASKS, fills)):
        x = (k + 1) * X_STEP
        h = shares * HEIGHT_PER_SHARE
        hf = filled * HEIGHT_PER_SHARE
        bars.append(f"\\draw[askbar] ({x - BAR_WIDTH / 2:.3f},0) rectangle ({x + BAR_WIDTH / 2:.3f},{h:.3f});")
        if filled > 0:
            bars.append(f"\\draw[fillbar] ({x - BAR_WIDTH / 2:.3f},0) rectangle ({x + BAR_WIDTH / 2:.3f},{hf:.3f});")
        bars.append(f"\\node[price] at ({x:.3f},-0.05) {{{price:.2f}}};")
    lines.append("\\newcommand{\\bookbars}{%")
    lines.extend("  " + b for b in bars)
    lines.append("}")

    # the positions and labels that the figure needs
    k_after = [p for p, _ in ASKS].index(best_ask_after)
    lines.append(f"\\newcommand{{\\xstep}}{{{X_STEP}}}")
    lines.append(f"\\newcommand{{\\xaskafter}}{{{(k_after + 1) * X_STEP:.3f}}}")
    lines.append(f"\\newcommand{{\\ordersize}}{{{ORDER_SIZE}}}")
    lines.append(f"\\newcommand{{\\askbefore}}{{{best_ask_before:.2f}}}")
    lines.append(f"\\newcommand{{\\askafter}}{{{best_ask_after:.2f}}}")
    lines.append(f"\\newcommand{{\\avgprice}}{{{average_price:.2f}}}")
    lines.append(f"\\newcommand{{\\midbefore}}{{{mid_before:.2f}}}")
    lines.append(f"\\newcommand{{\\midafter}}{{{mid_after:.2f}}}")
    lines.append(f"\\newcommand{{\\barmax}}{{{700 * HEIGHT_PER_SHARE:.3f}}}")

    with open("Fig-L15b-Order-Book-book.tex", "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"fills {fills}; average {average_price:.4f}; best ask {best_ask_before} -> {best_ask_after}; "
          f"mid {mid_before:.3f} -> {mid_after:.3f}")


if __name__ == "__main__":
    main()
