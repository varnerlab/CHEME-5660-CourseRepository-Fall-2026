# Week 15.2 release — December 3, 2026

The complete Week 15: **L15a** (Testing a Trading Strategy) and **L15b** (The End of the Beginning). It
replaces `week-15.1`, which held L15a only. The instructor asked for it on December 3 ("tag week-15.2 and
draft the release").

## Changes since week-15.1

- **L15a.** No changes since `week-15.1`.
- **L15b lecture.** First release. The lecture opens with a review of the stress test, then the Berkshire
  Hathaway profile, the paper test of a strategy, and the course review in three parts. The learning
  objectives, core concepts, and key takeaways were rewritten in plain words on December 3 (`c525d37`).
- **L15b paper test.** The `paper-test/` folder is a copy of the practicum with an Expert-track collar fund,
  `orders.jl`, and a README that walks through two runs of the paper command. The README fixes of
  December 3 define a run, say when the fresh-account check runs and why, and tell students to switch an
  unfilled share order to a market order before the close (`4aa8fc2`).
- **L15b slides.** The lecture deck and a 46-slide key results deck, one slide for each key result of the
  course. Another session built the key results deck on December 3. It was not reviewed slide by slide
  before this release.
- **Release workflow.** L15b is the first released week with a folder that has its own `Project.toml`
  (`paper-test/`). Its `alpaca-mcp/Include.jl` activates that environment, which a fresh runner has not
  installed. The bundle test in `.github/workflows/release-week.yml` and in `WEEKLY-RELEASE-CHECKLIST.md`
  now instantiates each `Project.toml` inside the week before it includes the `Include*.jl` files.

## Local verification

- Built with `scripts/release-week.sh week-15.2` from `git archive` of `c525d37`. The checksum verifies.
  The bundle holds `lectures/week-15/L15a` and `L15b` (422 files in the ZIP). The notes list `L15a`, `L15b`.
- No `apidata.toml`, no author-machine path, and `paper-test/logs/paper/` holds only `.gitkeep`.
- Extracted-bundle test: `Pkg.instantiate()` and `using VLQuantitativeFinancePackage` print `SETUP-OK`.
  The new loop instantiates `L15b/paper-test`. All three `Include*.jl` files load from a directory outside
  the bundle. The local depot already held the paper-test packages, so the CI run is the first test on a
  fresh machine.
- The L15b lecture has no code cells. It and the paper-test README have three learning objectives and three
  key takeaways. All 30 relative links in L15b resolve inside the bundle, and every `\repo` link in the two
  decks names a tracked file.
- External links: all return 200 except the DOI of "Buffett's Alpha" (it redirects to Taylor & Francis,
  which refuses scripts) and eLab (200 with a browser user agent). The three CNBC and Fox Business videos
  play when embedded.

## Release steps

1. Commit this record with the workflow and runbook changes, and push `main`.
2. Push an annotated tag: `git tag -a week-15.2 -m "CHEME 5660 - Week 15"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
