# Week 14.4 release — November 30, 2026

A fix-only release of the complete Week 14: **L14a and L14c**. The instructor asked for it on
November 30 ("yes, commit, push and release both"), together with `week-13.3`. It replaces `week-14.3`.

## Changes since week-14.3

- **Alpaca profile (lecture and deck).** The broker-dealer registration links to FINRA BrokerCheck. The
  Trading API bullet drops "read prices". The jobs bullet drops the country count. The video is dated 2022.
- **SectorFactor example.** Cell 37 showed a matrix that the current code, which ends in a semicolon, no
  longer prints. Only that output was cleared. The L13b copy of this example is byte-identical; edit the two
  copies together.
- **Deck.** Rebuilt with the profile changes.

## Local verification

- Built with `scripts/release-week.sh week-14.4` from the exact release tree. The checksum verifies, and the
  bundle holds `lectures/week-14/L14a` and `L14c`.
- Extracted-bundle test: `SETUP-OK`, and every `Include*.jl` loads from a directory outside the bundle.
- Every changed external link returns HTTP 200. No relative link in week 14 is dead.

## Release steps

1. Commit this record with the changes and push `main`.
2. Push an annotated tag: `git tag -a week-14.4 -m "CHEME 5660 - Week 14"`.
3. The workflow opens a draft release. The instructor reviews and publishes it.
