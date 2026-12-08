# L16a: Worked Examples of the Standard and Advanced Tracks

This bonus lecture works through the practicum's Standard and Advanced tracks, with one example for each track. Each example completes the track's code, compares two funds in the backtest and the stress test, and paper-tests fund A.

- [`standard-track/`](standard-track/) holds the Standard example and a copy of the practicum's code, data, and
  Alpaca server. Its [`README.md`](standard-track/README.md) walks through two funds that hold a utility basket and
  SGOV. Fund A sells covered calls on APH and FTV, and fund B holds that part of its equity in cash. The completed
  functions are in `standard-track/src/Standard.jl`, and the two funds are in `standard-track/config/funds.toml`.
- [`advanced-track/`](advanced-track/) holds the Advanced example and a copy of the practicum's code, data, and
  Alpaca server. Its [`README.md`](advanced-track/README.md) walks through two funds that bet against beta, run the
  wheel on KMI, and hold USDG. Fund A updates its estimates every trading day, and fund B uses the fixed estimates.
  The completed functions are in `advanced-track/src/Advanced.jl`, and the two funds are in
  `advanced-track/config/funds.toml`.
