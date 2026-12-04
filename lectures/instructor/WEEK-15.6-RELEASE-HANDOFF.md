# Week 15.6 release — December 4, 2026

The complete Week 15: **L15a** and **L15b**. It replaces `week-15.5`. The instructor asked for it on December 4,
while filming the paper test of L15b (Part 6).

## Changes since week-15.5

- **L15b paper-test README.** The instructor's edit (`0226246`) removed the paragraph on when the example's fund and
  the Standard and Advanced funds trade shares, and split the run steps of Task 1 into bullets.
- **L15b paper-test `src/Expert.jl`.** In practicum 2026.2, a second run on the same day starts from the notepad of
  that morning, so the example's `decide(...)` function traded shares again and wrote no collars. The function now
  skips the share trade on the first day when the fund already holds shares of every ticker, so a second run on the
  same day collars the shares that the first run bought (`546b54b3`). Task 2 of the README describes that second
  run, and the bullet on shares and options says that they come in different runs.
- **The 12-03 paper logs.** The instructor's backup of the December 3 logs moved from `paper-test/logs/` to
  `lectures/instructor/archive/paper-test-logs-2026-12-03/` (`6bb6cfd8`), so that the logs do not ship.

## Local verification

- Built with `scripts/release-week.sh week-15.6` from a `git archive` of `546b54b3`. The checksum verifies. The ZIP
  holds 422 entries, as in week-15.5. Against the week-15.5 ZIP, it changes the bundle README, the paper-test
  README, and `paper-test/src/Expert.jl`. The folder `paper-test/logs/` holds only `logs/paper/.gitkeep`.
- Extracted-bundle test: `SETUP-OK`, `L15b/paper-test` instantiates, and all three `Include*.jl` files load.
- The paper-test backtest gives the same records, trades, and metrics for both funds before and after the change, so
  the README's Task 3 numbers hold.
- With the notepad of the morning and the shares of the December 3 ticket, `decide(...)` returns the four collar
  orders of the December 3 second ticket: 3 SMCI puts and calls, and 1 INTC put and call. Without the shares, it
  returns the four share orders.

## Release steps

1. Commit this record and push it to `main`. The FAQ commit on the practicum upgrade stays local until the
   instructor publishes the draft of practicum release 2026.2.
2. Push an annotated tag: `git tag -a week-15.6 -m "CHEME 5660 - Week 15"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
