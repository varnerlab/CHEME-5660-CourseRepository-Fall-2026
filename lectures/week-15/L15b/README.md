# L15b: The End of the Beginning

The lecture paper-tests a strategy and then reviews the course in three parts: the beginning, the middle, and the end.

- [`CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb`](CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb)
  is the lecture.
- [`slides/`](slides/) holds the lecture deck.
- [`paper-test/`](paper-test/) holds the paper-test example and a copy of the practicum's code, data, and Alpaca
  server. Its [`README.md`](paper-test/README.md) walks through the practicum's paper commands for an Expert-track
  fund that holds SPY, SMCI, INTC, and TLT. The first run buys the shares, and the second run collars the SMCI and
  the INTC shares. The fund's `decide(...)` function is in `paper-test/src/Expert.jl`, and its two funds, with and
  without the collars, are in `paper-test/config/funds.toml`.
- [`figs/`](figs/) holds the figures of the lecture, with their sources.
