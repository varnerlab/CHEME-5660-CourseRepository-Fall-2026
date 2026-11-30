# Week 15.0 release — November 30, 2026

The first release of Week 15: **L15a only** (Testing a Trading Strategy). L15b is not in the bundle. The
instructor asked for it on November 30 after the final review ("Yes"), with the November 24 data: the
Monday rerun was skipped by his decision, and the practicum ships the same November 24 prices and generator
(same SHA-1s, practicum commit `595768c`).

## Changes in this release

- **Final review** (Claude and Codex), with 33 prose fixes, the lecture deck, the VaR figure, cleared setup
  output, a histogram bar edge at zero, and the orphaned policy-gradient notebook removed (`4104c8a`).
- **Stress-test example.** One `band_level` constant (default `0.90`, the other saved choice `0.50`) sets the
  Task 1 band of both strategies and of `SPY` (`465b891`). The median-wealth gate no longer mentions sector
  factor estimates, which the saved runs do not have (this commit).
- **Staging file.** `slides/frames-from-L14a.tex`, never built, moved to `lectures/instructor/L15a-tools/`.

## Local verification

- Built with `scripts/release-week.sh week-15.0` from the exact release tree; the checksum verifies, and the
  bundle holds only `lectures/week-15/L15a`.
- Extracted-bundle test: `Pkg.instantiate()` and `using VLQuantitativeFinancePackage` print `SETUP-OK`, and
  `Include.jl` loads from a directory outside the bundle.
- The three examples ran from the top inside the bundle with nbconvert: no errors, every text output equal to
  the saved one, and no author-machine path.
- Every relative link resolves inside the bundle. Every lecture and example notebook has three learning
  objectives and three key takeaways, `___` before each level-two heading and after the Disclaimer, and
  "In this example," after each example link.
- The saved results ship in `data/` (stress test, backtests, forecast models, prices, generator), so no
  notebook reruns the stress test.

## Release steps

1. Commit this record with the changes and push `main`.
2. Push an annotated tag: `git tag -a week-15.0 -m "CHEME 5660 - Week 15 (L15a)"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
