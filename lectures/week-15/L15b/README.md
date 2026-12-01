# L15b: The End of the Beginning

The lecture paper-tests a strategy and then reviews the course in three parts: the beginning, the middle, and the end.
Its paper-test example sends a day's limit orders to an Alpaca paper account, and the five examples in
`what-could-be/` each add one new piece to a tool from the course.

- [`CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb`](CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.ipynb)
  is the lecture.
- [`slides/`](slides/) holds the lecture deck.
- [`CHEME-5660-L15b-Example-Paper-Test-Fall-2026.ipynb`](CHEME-5660-L15b-Example-Paper-Test-Fall-2026.ipynb)
  writes the day's ticket for one strategy, sends it to a paper account after the safety checks, and reads the fills
  on a later run. The last task compares the paper fills with the trading engine's fills at the next open. By default,
  the notebook runs in saved mode, which reads the paper test in `data/saved-run/` and sends no orders.
- [`what-could-be/`](what-could-be/) holds the five examples to review on your own. Their functions are in
  `what-could-be/src/`, one file per example.
  - [`CHEME-5660-L15b-Example-Credit-Risk-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Credit-Risk-Fall-2026.ipynb)
    prices bonds whose issuers may default, and values a firm's equity and debt with Merton's model. The last task
    compares a firm with little debt with a firm with a lot of debt.
  - [`CHEME-5660-L15b-Example-Money-Laundering-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Money-Laundering-Fall-2026.ipynb)
    trains a graph neural network to flag the members of laundering rings in a synthetic bank. The last task compares
    the graph neural network with a network that sees only each account's summary numbers.
  - [`CHEME-5660-L15b-Example-Beyond-GBM-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Beyond-GBM-Fall-2026.ipynb)
    fits jump geometric Brownian motion and a GARCH model to the daily growth rates of a ticker, and compares their
    tails and the clustering of their large moves with the data. The last task gives the variance its own random path
    with the Heston model.
  - [`CHEME-5660-L15b-Example-Beyond-Basic-Options-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Beyond-Basic-Options-Fall-2026.ipynb)
    builds a ratio spread and a calendar spread from an end-of-day options chain, and prices a call and a put on the
    euro with the Garman–Kohlhagen formula. The last task prices an American call on a bond with a short-rate lattice.
  - [`CHEME-5660-L15b-Example-Event-Contracts-Fall-2026.ipynb`](what-could-be/CHEME-5660-L15b-Example-Event-Contracts-Fall-2026.ipynb)
    computes the probability that a football team wins, and prices an event contract that pays 1 USD on a win. The
    last task compares two bet sizes, Kelly and half Kelly, over many games by Monte Carlo.
- [`src/Helper.jl`](src/Helper.jl) holds the helpers of the paper-test example: the ticket, the safety checks, the
  requests to the paper account, the close-out, and the comparison with the engine's fills.
- [`data/`](data/) holds the paper test that saved mode reads, in `saved-run/`. A live run writes its files to
  `live/`.
- [`conf/`](conf/) holds `apidata-template.toml`, the template of the credentials file.
- [`scripts/`](scripts/) is for the instructor. `check_paper.jl` tests the helpers in `src/Helper.jl` against a fake
  paper account, with no network calls. The check scripts in `what-could-be/scripts/` test the functions of the five
  examples.
- [`figs/`](figs/) holds the figures of the lecture, with their sources.

To run the paper-test example in live mode, copy the key and the secret of your paper account into
`conf/apidata.toml`, using `conf/apidata-template.toml` as the template. Without that file, the notebook uses the
practicum's `~/.alpaca/apidata.toml`.
