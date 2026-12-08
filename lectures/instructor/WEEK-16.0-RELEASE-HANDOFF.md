# Week 16.0 release — December 8, 2026

The first release of Week 16: **L16a**, two worked examples of the practicum. The folder `standard-track/` works the
Standard track, and the folder `advanced-track/` works the Advanced track. Each folder is a copy of practicum release
2026.3 (tag `practicum-cheme-4660-5660-2026.3`) with its track file completed, two example funds in
`config/funds.toml`, and a README that walks through the tasks.

## What each folder holds

- **Supplied files.** Every file that the practicum supplies matches the 2026.3 tag byte for byte: `src/` (except the
  track file), `data/`, `Include.jl`, `run.jl`, `Project.toml`, `Manifest.toml`, `config/defaults.toml`, `AGENTS.md`,
  and `alpaca-mcp/`. `PAPER-TRADING.md` matches the tag, except that it drops the link to the practicum's
  `4660/README.md`, which the folders do not hold.
- **Files that differ from the practicum, on purpose.** The completed track file (`src/Standard.jl` or
  `src/Advanced.jl`), `config/funds.toml`, `README.md`, and `TRACK.txt` (`advanced` in `advanced-track/`).
- **Not shipped.** The folder `results/`, which students make with the `run.jl backtest`, `run.jl stress`, and
  `run.jl report` commands. The folder `logs/paper/` ships empty, as in the practicum.

## Changes on December 8, before the first release

- **Track files.** Every TODO is completed in short steps, one operation per line, each with a comment, and
  `inv(Σ) * right_side` replaces the backslash. Every function returns the same values as the practicum's completed
  function: 0 mismatches on 840,018 (Standard) and 880,050 (Advanced) inputs, and the minimum variance weights agree
  within 1.1e-14. The practicum's own TODO lines are unchanged, because the practicum is released.
- **Moneyness.** One explanation in each track file's header and in each README: the examples and the practicum use
  the distance of the strike from the price, the lectures use K/S, and K/S = 1 + moneyness for a call and
  1 - moneyness for a put. Each README links the FAQ question `practicum-moneyness` (`2c7668de`).
- **Minimum variance.** The docstring of `minimum_variance_weights(...)` says that it approximates the long-only
  minimum variance weights. After the function, a `#= ... =#` block holds `minimum_variance_weights_qp(...)`, which
  solves the long-only problem with the course package's `build(...)` and `solve(...)` (JuMP and MadNLP), as the L6a
  example does. The comment above the block says to keep `minimum_variance_weights(...)` as it is. Tested on the
  released practicum: with the block pasted in, the checker gives the same results as the untouched release; with
  `minimum_variance_weights(...)` returning the solver's weights, the checker fails the minimum variance check (8 of
  13 on Standard, 11 of 16 on Advanced, against 9 and 12). The FAQ question `practicum-minimum-variance` (`d537d39b`)
  explains the approximation.
- **`PAPER-TRADING.md`.** Synced to the 2026.3 tag. The earlier copy came from the report-rework branch and missed the
  12-03 doc fixes that the release merged.
- **Release workflow.** `release-week.yml` requires notebooks in every week except Week 16, which needs a README.
- **Course README.** The week table gains a Week 16 row.

## Local verification

- Built with `scripts/release-week.sh week-16.0` from a `git archive` of the exact tree to commit. The checksum
  verifies, the bundle holds 293 entries, and the release notes name L16a. The bundle holds no `results/`, only
  `.gitkeep` in each `logs/paper/`, and no author-machine paths.
- The workflow's test, run as written from a folder outside the bundle: `SETUP-OK`, both track environments
  instantiate, and all four `Include.jl` files load.
- In the extracted bundle, the README commands `run.jl backtest`, `run.jl stress`, and `run.jl report` finish in both
  folders (221 s and 293 s). Each `results/FundReport.html` has the same text as the report the README was written
  from, and every report number the READMEs cite appears in the report.

## Open item

- The L15b paper-test copy of `PAPER-TRADING.md`, shipped in week-15.7, also comes from the report-rework branch: it
  differs from the 2026.3 tag in 40 lines. The week-15.7 record says that the copy matches practicum `cadecc2`, and
  it does not. Every statement in the copy matches the 2026.3 code, and students run the paper test from
  their own practicum folders, so no week-15.8 was made for this file alone.

## Release steps

Committed as `c6213387` and pushed with the annotated tag `week-16.0`. The tag's workflow passed every step and opened
the draft. The draft's title, tag, and assets were checked, the checksum file matches GitHub's digest, and the CI
bundle matches the locally tested bundle in every L16a file. Published on December 8 at the instructor's request, and
set as the latest release, which had been `week-15.6` since that draft was published after `week-15.7` on December 7.
Both assets download from the public release page. The Canvas announcement draft is
`lectures/instructor/canvas-week-16.0-announcement.html`.
