# Week 15.5 release — December 4, 2026

The complete Week 15: **L15a** and **L15b**. It replaces `week-15.4`. The instructor asked for it on December 4,
after pushing L15a and L15b edits from another machine.

## Changes since week-15.4

- **L15a stress-test example.** The constant `my_estimates` is now `"updated"` (the instructor's edit, `af73d29`),
  so the fourth gate compares each strategy with its copy that keeps fixed estimates. The instructor's run on
  Julia 1.13.4 saved two Pkg warnings in the setup cell. The example was rerun from the top on
  Julia 1.12.7 (`171b0d6`). The rerun has no setup output and gives the same tables as the instructor's run.
- **L15a strategy menu.** Notebook metadata only.
- **L15b lecture and slides.** The Berkshire Hathaway profile no longer has the bullet on the Black–Scholes value
  of a long-dated put (`4463cf9`). The deck PDF was rebuilt from the edited source.

## Local verification

- Built with `scripts/release-week.sh week-15.5` from a `git archive` of the release commit. The checksum verifies.
  The ZIP holds 422 entries, as in week-15.4. Against the week-15.4 ZIP, it changes the bundle README, the
  stress-test example, the strategy menu, the L15b lecture, and the L15b deck (source and PDF).
- No `apidata.toml`, no author-machine path, and `paper-test/logs/paper/` holds only `.gitkeep`.
- Extracted-bundle test: `SETUP-OK`, `L15b/paper-test` instantiates, and all three `Include*.jl` files load.
  The stress-test example ran inside the bundle without errors and printed the same text as the repository copy.
- The paper-test folder is unchanged from week-15.4. Every file except `README.md`, `TRACK.txt`,
  `config/funds.toml`, and `src/Expert.jl` matches practicum tag `practicum-cheme-4660-5660-2026.2` byte for byte.

## Release steps

1. Commit this record and push it to `main`. The FAQ commit on the practicum upgrade stays local until the
   instructor publishes the draft of practicum release 2026.2, because its pages link that release.
2. Push an annotated tag: `git tag -a week-15.5 -m "CHEME 5660 - Week 15"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
