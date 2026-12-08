# Week 15.7 release — December 7, 2026

The complete Week 15: **L15a** and **L15b**. It replaces `week-15.6`, and it ships on the same day as practicum
release 2026.3, which updates release 2026.1. Students can submit with either release. Practicum release 2026.2 was
never published.

## Changes since week-15.6

- **L15b paper-test code.** The folder holds the practicum code of release 2026.3 (`db6ab1fd`): the shorter fund
  report, with NPV charts and tables and SPY on the stress fans, and the New York date and time of each ticket and
  each fill. `PAPER-TRADING.md` drops its link to the practicum's `4660/README.md`, which the folder does not hold.
  `data/model-vs-market.csv` is gone, as in the practicum, because no code reads it.
- **L15b paper-test README, Task 3.** The task compares fund A and fund B, says how the backtest and the stress test
  price and settle the options, and cites the report's numbers by section. The third learning objective names the
  pricing and settlement in place of how `decide(...)` builds the collars.
- **L15b paper-test README, Tasks 1 and 2.** The tickets, the order tags, and the dates name December 7, 2026, the
  day of the new recording, in place of December 3.
- **L15b paper-test README review (December 7).** The README no longer says that the paper command runs one day of
  the paper test, or that the fund trades shares and options on different days: the second run collars the shares on
  the same day. Task 3 states when the `decide(...)` function returns orders for shares and when it returns collars.
  Task 2 names the fields of an option order (`symbol`, `side`, `position_intent`) of the `submit_option_order` tool,
  and says that the put strike rounds down and the call strike rounds up. The comments of `src/Expert.jl` say the
  same; its code is unchanged.
- **L15b company profile.** The notebook and the deck give Berkshire's compounded annual gain from 1965 to 2025,
  19.7% against 10.5% for the S&P 500 with dividends, from the 2025 shareholder letter.
- **Practicum doc corrections (December 7).** Four read-only checks compared every student doc of the practicum with
  its code. The verified fixes are in practicum `cadecc2`. The paper-test copies of
  `alpaca-mcp/README.md` and `config/defaults.toml` match that commit. Correction (December 8): the paper-test copy of
  `PAPER-TRADING.md` does not. It is the report-rework copy, 40 lines short of the 2026.3 guide, though every statement
  in it matches the 2026.3 code. See `WEEK-16.0-RELEASE-HANDOFF.md`.
- **Practicum grading by release (December 7).** Practicum `b8339d3` and `30bcfa3`: `submit.jl` writes `RELEASE.txt` (`2026.3`) into
  each ZIP, and `instructor/grading/grade_night.jl` runs the grader of the 2026.1 tag on each ZIP without that file.
  Students who submitted with release 2026.1 do nothing. The release notes and the FAQ question on moving work say so.
  Ten full-marks 2026.1 ZIPs, four of them with choices that 2026.3 rejects, all get full marks this way.
- **FAQ.** The practicum answers link tag `practicum-cheme-4660-5660-2026.3`, and the question on moving work goes
  from release 2026.1 to release 2026.3 (`2772f461`, after `dfbe0d2b`). A new question, `practicum-release-2026-3`,
  lists the main changes of release 2026.3 and says that students can submit with either release (`534cb632`). The
  practicum's release notes and Canvas page link that question, and the Canvas page links the release page for every
  change (practicum `34a8fe6`). Practicum `df5ab48` points the release notes' fund settings link at the 2026.3
  handout, so that it works on the release page.

## Local verification

- Built with `scripts/release-week.sh week-15.7` from a `git archive` of `dc8f3ec6`, and again from `b239b780`, after
  the L15b profile, the paper-test guide, and the FAQ commits, with the same results. The checksum verifies, and the
  bundle holds 422 entries. Against the week-15.6 tree, the bundle changes the paper-test README, `PAPER-TRADING.md`,
  `run.jl`, and `src/Paper.jl`, `src/Report.jl`, `src/Stress.jl`, and `src/Svg.jl`, and it drops
  `data/model-vs-market.csv`.
- Extracted-bundle test: `SETUP-OK`, `L15b/paper-test` instantiates, and all three `Include*.jl` files load.
- The paper-test backtest, stress test, and report were run again with the 2026.3 code. Every number and section
  name in Task 3 matches the new report: drawdowns of 10.8% and 18.8%, CVaR of 18.2% and 22.2%, terminal wealth of
  USD 129,075 and USD 134,944, failure rates of 43% and 39%, net premiums of USD 1,550 on SMCI and USD 1,014 on
  INTC, and 17 calls called away.
- Practicum 2026.3 (`30bcfa3` on `report-rework`, after the corrections and the grading change of December 7;
  `34a8fe6` and `df5ab48` change only `instructor/release-notes.md` and
  `instructor/canvas-assignment-description.html`): `instructor/validate_release.py --ref HEAD` passes on `34a8fe6`,
  and `--tag practicum-cheme-4660-5660-2026.3` passes on `df5ab48`. The starters score 0 of 13, 0 of 16, and 0 of 8, the solutions
  score full marks, the suite passes 3149 of 3149, and the 78 student files are verified.

## Release steps

Release the practicum first, because the FAQ links its tag. The practicum's release notes link the FAQ question
`practicum-release-2026-3`, which goes live when the docs build of step 2 finishes, so post to Canvas after that build.

1. **Practicum 2026.3.** In the `report-rework` worktree:
   - Tag `df5ab48`: `git tag -a practicum-cheme-4660-5660-2026.3 -m "CHEME 4660/5660 Fall 2026 Practicum"`.
   - Check the tag with `python3 instructor/validate_release.py --ref HEAD --tag practicum-cheme-4660-5660-2026.3`.
   - Push `report-rework` to `practicum-build`, a fast-forward of `73ab348`, and push the tag.
   - Create the GitHub release from `instructor/release-notes.md`.
   - Delete the draft of release 2026.2. Its tag stays.
2. **Course week-15.7.** Push `main` with `dfbe0d2b`, `db6ab1fd`, `2772f461`, `e9e7ff99`, `dc8f3ec6`, the record
   commit `36f6ab8a`, `46cbea8d`, `1138fd28`, `27107611`, `bc9eefaf`, `534cb632`, and the commit of this update.
   Push an annotated tag, `git tag -a week-15.7 -m "CHEME 5660 - Week 15"`, and publish its draft.
3. **Canvas.** Make one post with practicum release 2026.3, week-15.7, and the new recording. Paste the practicum's
   `instructor/canvas-assignment-description.html`, which links release 2026.3, into the assignment description.
