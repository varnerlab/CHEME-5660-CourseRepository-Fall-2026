# L15b: The End of the Beginning

The lecture paper-tests a strategy and then reviews the course in three parts: the beginning, the middle, and the end.
Its paper-test example runs the practicum's paper test, and the five examples in `what-could-be/` each add one new piece to a tool from the course.

- [`CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb`](CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb)
  is the lecture.
- [`slides/`](slides/) holds the lecture deck.
- [`paper-test/`](paper-test/) holds the paper-test example and a copy of the practicum's code, data, and Alpaca
  server. Its [`README.md`](paper-test/README.md) walks through the practicum's paper commands for an Expert-track
  fund that holds SPY, SMCI, INTC, and TLT. The first run buys the shares, and the second run collars the SMCI and
  the INTC shares. The fund's `decide(...)` function is in `paper-test/src/Expert.jl`, and its two funds, with and
  without the collars, are in `paper-test/config/funds.toml`.
- [`what-could-be/`](what-could-be/) holds the five examples built for the research projects. The index
  [`CHEME-5660-L15b-What-Could-Be-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-What-Could-Be-Fall-2026.ipynb)
  links them. Their functions are in `what-could-be/src/`, one file per example.
  - [`CHEME-5660-L15b-Example-Event-Contracts-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Event-Contracts-Fall-2026.ipynb)
    computes the probability that a football team wins, and prices an event contract that pays 1 USD on a win. The
    last task compares two bet sizes, Kelly and half Kelly, over many games by Monte Carlo.
  - [`CHEME-5660-L15b-Example-Beyond-Basic-Options-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Beyond-Basic-Options-Fall-2026.ipynb)
    builds a ratio spread and a calendar spread from an end-of-day options chain, and prices a call and a put on the
    euro with the Garman–Kohlhagen formula. The last task prices an American call on a bond with a short-rate lattice.
  - [`CHEME-5660-L15b-Example-Beyond-GBM-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Beyond-GBM-Fall-2026.ipynb)
    fits jump geometric Brownian motion and a GARCH model to the daily growth rates of a ticker, and compares their
    tails and the clustering of their large moves with the data. The last task gives the variance its own random path
    with the Heston model.
  - [`CHEME-5660-L15b-Example-Credit-Risk-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Credit-Risk-Fall-2026.ipynb)
    prices bonds whose issuers may default, and values a firm's equity and debt with Merton's model. The last task
    compares a firm with little debt with a firm with a lot of debt.
  - [`CHEME-5660-L15b-Example-Money-Laundering-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Money-Laundering-Fall-2026.ipynb)
    trains a graph neural network to flag the members of laundering rings in a synthetic bank. The last task compares
    the graph neural network with a network that sees only each account's summary numbers.
  - [`CHEME-5660-L15b-More-Project-Ideas-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-More-Project-Ideas-Fall-2026.ipynb)
    lists more research ideas that have no example yet.
- The check scripts in `what-could-be/scripts/` test the functions of the five examples.
- [`figs/`](figs/) holds the figures of the lecture, with their sources.
