# CHEME 4660/5660 Practicum

- Read `README.md` and the selected track's handout. The student edits `TRACK.txt`, `config/funds.toml`, the selected source file in `src/`, and the matching response file in `responses/`. Keep `config/defaults.toml`, the data, the supplied code, and the checks as shipped.
- Keep the Julia function signatures and docstrings in the starter. Use documented top-level functions, explicit loops and `if` blocks, `for k ∈ 1:n`, and semicolons at the ends of statements. Use a comment ending ` -` above each step.
- Use `julia --project=. --startup-file=no check_submission.jl` for the local checks. Keep the marker lines around each answer in the response file, and use the fund report to support answers that ask for numbers.
- Keep Alpaca credentials outside the repository. Use the paper endpoint and keep the key and secret out of commands, messages, logs, and submitted files.
- For paper orders, follow `PAPER-TRADING.md`. Place orders only when the student explicitly asks to place the orders in a named ticket. Copy the symbol, side, quantity, order type, limit price of a limit order, option legs, and order tag from each ticket order. Use only the paper account. Report any order the broker refuses.
- Build the ZIP with `julia --project=. --startup-file=no submit.jl`. Give `dist/practicum-submission.zip` to the student for the Canvas upload.
