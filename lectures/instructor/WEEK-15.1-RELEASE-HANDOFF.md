# Week 15.1 release — December 1, 2026

An update of Week 15 with **L15a only** (Testing a Trading Strategy). It replaces `week-15.0`. The
instructor asked for it on December 1 ("commit, push and do a new Week-15.1 release with the updated L15a
materials"). L15b is not in the bundle. Its notebooks are the August drafts, so the instructor chose an
L15a-only cut. L15b first ships in `week-15.2` with the complete week.

## Changes since week-15.0

- **The Forecast Band (Trading Engine notebook).** A new section explains the band-exit trigger: the
  1,000 simulated wealth paths over 21 trading days, the growth rate of each stock, the 95% band, and how to
  read an exit. It adds a figure, `figs/Fig-L15a-Forecast-Band`, with three consecutive bands of the
  utility basket in the backtest example (`cc4e552`).
- **Code cells.** The backtest and stress-test examples have comments and a new layout for their code
  cells. The package docstrings now state that the preference weight `γ` is dimensionless (`e77ea26`).
- **Goldman Sachs profile.** The lecture links Catherine Peng, a former lab student at the firm (`c69ad75`).
- **Backtest example default restored.** The `update` commit (`cc4e552`) had switched the default
  strategy in cell 7 to `hand-picked l8b_15` with equal weights. Its saved outputs came from a third
  setting (`gamma by sector` with equal weights). The instructor chose to restore the `gamma by sector` and
  `Cobb-Douglas` default from `e77ea26`, which the Forecast Band section and figure describe. Cell 7 and
  its outputs are the `e77ea26` version (this commit).
- **Release script.** `scripts/release-week.sh` has a one-off `week-15.1` exception (L15a only), like
  the one for `week-13.1`.
- **Stray output.** Cell 7 of the stress-test example ends in comment lines since `e77ea26`, so the editor
  displayed the last value, `0.0005`, without a label. Jupyter does not display it, and the `week-15.0`
  copy had no output there. Only that output is cleared (this commit).

## Local verification

- Built with `scripts/release-week.sh week-15.1` from `git archive` of the release commit. The checksum
  verifies, and the bundle holds only `lectures/week-15/L15a` (288 files). The title is
  `CHEME 5660 - Week 15 (L15a)`, and the notes say that L15b arrives in `week-15.2`.
- No author-machine path and no `apidata.toml` in the bundle.
- Extracted-bundle test: `Pkg.instantiate()` and `using VLQuantitativeFinancePackage` print `SETUP-OK`,
  and `Include.jl` loads from a directory outside the bundle.
- The three examples ran from the top inside the bundle with nbconvert: no errors and no author-machine
  path. Every text output equals the saved one, except the stray stress-test output cleared above.
- All 103 relative links in L15a resolve inside the bundle. Every lecture and example notebook has three
  learning objectives and three key takeaways.
- The package changes since `week-15.0` are docstrings only, and the documentation build passed on
  `e77ea26`.

## Release steps

1. Commit this record with the changes and push `main`.
2. Push an annotated tag: `git tag -a week-15.1 -m "CHEME 5660 - Week 15 (L15a)"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
