# Week 15.3 release — December 3, 2026

The complete Week 15: **L15a** and **L15b**. It replaces `week-15.2`. The instructor asked for it on
December 3, before the L15b video is recorded again.

## Changes since week-15.2

- **L15a.** No changes to the student materials. The L15a NotebookLM files (`ec121a1`) are under
  `lectures/instructor/`, which the bundle does not ship.
- **L15b lecture.** The instructor's edits from his other machine (`01c7fc5`): the Buffett put example now gives
  the 500 million USD loss if the index falls by half, and the "Buffett's Alpha" bullet explains the factor model.
  The phrase "the L6b single index model" became "the single index model from earlier in the course" (`61ae545`).
- **L15b slides.** The Black–Scholes bullet of the Berkshire Hathaway profile matches the corrected example, on
  three lines so that the slide does not overflow (`61ae545`).
- **L15b paper test.** The README shows fund A's table with a comment on each line, says how the weights split
  the whole paper account and how to keep cash, and gives the two commands of the second run (`61ae545`). The
  `paper-test/` code is still the copy of practicum release 2026.1, with `orders.jl`. It will be synced from
  practicum release 2026.2 after that release.

## Local verification

- Built with `scripts/release-week.sh week-15.3` from `61ae545`. The checksum verifies. The bundle holds
  `lectures/week-15/L15a` and `L15b` (422 files in the ZIP).
- No `apidata.toml`, and `paper-test/logs/paper/` holds only `.gitkeep`.
- Extracted-bundle test: `SETUP-OK`, `L15b/paper-test` instantiates, and all three `Include*.jl` files load.
- The L15b lecture has no code cells. It and the paper-test README have three learning objectives and three key
  takeaways. All relative links in both resolve.
- The deck builds with `latexmk -xelatex` without an overfull box.

## Release steps

1. Commit this record and push `main`.
2. Push an annotated tag: `git tag -a week-15.3 -m "CHEME 5660 - Week 15"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
