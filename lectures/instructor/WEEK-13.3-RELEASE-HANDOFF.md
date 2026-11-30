# Week 13.3 release — November 30, 2026

A fix-only release of the complete Week 13: **L13a and L13b**. The instructor asked for it on
November 30 ("yes, commit, push and release both"). It replaces `week-13.2`.

## Changes since week-13.2

- **SectorFactor example back in L13b.** The example moved to L14a on November 19 (`0b19d9a`), which
  left the L13b lecture, deck, and sector factor derivation linking to a missing file. The instructor
  asked to put the updated example back in L13b. `CHEME-5660-L13b-Example-JumpHMM-SectorFactor-Fall-2026.ipynb`
  is now a byte-identical copy of the L14a example, and `data/JumpHMM-SectorFactor-Universe-2014-2024.jld2`
  is a copy of the L14a generator file, so the example loads the tuned generator instead of tuning again.
  Edit the two copies together.
- **Links and descriptions.** The lecture (opening Examples list and the in-lecture stop), the deck (two
  frames), and the derivation link to the L13b copy again. The example no longer turns off the sector part,
  so the lecture, deck, and README descriptions now use the L14a lecture's wording.
- **Stale output.** Cell 37 of the example showed a matrix that the current code, which ends in a semicolon,
  no longer prints. Only that output was cleared, in both copies.
- **Other fixes.** The AQR profile states when internship applications open instead of a dated listing. The
  one-minute notebook links the `Date(::TimeType)` docs anchor. The OutOfSample example's saved setup output
  (the author's machine path) is cleared.
- **Deck.** Rebuilt: 24 pages, no overfull boxes.

## Local verification

- Built with `scripts/release-week.sh week-13.3` from the exact release tree. The checksum verifies, and the
  bundle holds `lectures/week-13/L13a` and `L13b`.
- Extracted-bundle test: `SETUP-OK`, and every `Include*.jl` loads from a directory outside the bundle.
- Both L13b examples ran from the top inside the bundle with nbconvert: no errors and no author-machine path.
  The text outputs match the saved ones except the setup message (cleared in the repo copy), one timing line,
  the number of rows a long vector or matrix shows, and the cleared cell 37 output.
- Every relative link in L13b resolves inside the bundle.

## Release steps

1. Commit this record with the changes and push `main`.
2. Push an annotated tag: `git tag -a week-13.3 -m "CHEME 5660 - Week 13"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
