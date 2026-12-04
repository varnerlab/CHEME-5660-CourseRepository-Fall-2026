# Week 15.4 release — December 4, 2026

The complete Week 15: **L15a** and **L15b**. It replaces `week-15.3`. The instructor asked for it on
December 4, so that the paper-test video of L15b (Part 6) is filmed on released code the same day.

## Changes since week-15.3

- **L15a.** No changes.
- **L15b lecture.** The paper-day figure says what the paper command does in step 2, "run the strategy's rules
  on prices", and its labels no longer crowd each other (`07ae959`, `add856d`). The lecture's first sentence
  links the strategy menu (`00af571`).
- **L15b slides.** The paper-day slide matches the lecture and the new figure, without an overfull box
  (`30359c7`).
- **L15b paper test.** The `paper-test/` folder is now a copy of practicum release 2026.2 (commit `73ab348`,
  tag `practicum-cheme-4660-5660-2026.2`). The practicum's `run.jl orders` command replaces the folder's own
  `orders.jl`, and `config/funds.toml` has the `order_type` line. The README says that three files differ from
  the practicum, gives the `run.jl orders` commands, says that the next run counts the fill of a replacement
  order with its ticket order, and shows how to switch the demo to market orders.

## Live test before this release

On December 4, a copy of practicum `0319db2` ran against the instructor's paper account: the paper command with
`--send` (twice), `--send <ticket>`, every `run.jl orders` command, and the report. Every path worked. The test
found one bug, a Julia 1.12 warning that every `run.jl orders` command printed, fixed in `73ab348`.

## Local verification

- Built with `scripts/release-week.sh week-15.4` from `d17826f`. The checksum verifies. The bundle holds
  `lectures/week-15/L15a` and `L15b` (422 entries in the ZIP, as in week-15.3). Against week-15.3, the ZIP
  drops `paper-test/orders.jl`, adds `paper-test/src/Orders.jl`, and changes 32 files: the bundle README, the
  L15b lecture, the paper-day figure files, the L15b deck, and the synced paper-test files.
- No `apidata.toml`, no author-machine path, and `paper-test/logs/paper/` holds only `.gitkeep`.
- Extracted-bundle test: `SETUP-OK`, `L15b/paper-test` instantiates, and all three `Include*.jl` files load.
  All 21 relative links of the L15b lecture and the paper-test README resolve inside the bundle.
- The paper-test backtest, stress test, and report ran on the synced code. The README's Task 3 numbers are
  unchanged: USD 129,075 and 134,944, drawdowns of 10.8% and 18.8%, CVaR 18.2% and 22.2%, failure rates
  43% and 39%.

## Release steps

1. Commit this record and push `main`.
2. Push an annotated tag: `git tag -a week-15.4 -m "CHEME 5660 - Week 15"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
