# NotebookLM: L15a, Testing a Trading Strategy

## 1. Sources to upload

Upload these four files from this folder as the notebook's sources. Do not upload this
instructions file, `quiz.md`, `quiz-instructions.txt`, or the QTI zip. The prompt below
goes in the Audio Overview "Customize" box.

- `CHEME-5660-L15a-Lecture-Testing-Trading-Strategies-Fall-2026.md` (the lecture)
- `CHEME-5660-L15a-Example-Strategy-Backtest-Fall-2026.md` (the backtest example, in class)
- `CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.md` (the stress-test example, in class)
- `CHEME-5660-L15a-Slides-Fall-2026.pdf` (a copy of the deck)

Left out on purpose:

- The Updating-SIM example (`CHEME-5660-L15a-Example-Updating-SIM-Gamma-Fall-2026.ipynb`),
  which the lecture lists under "Review on your own".
- The trading engine and strategy menu notebooks (`engine/` and `strategies/`). They hold
  the details of the updated estimates, the market hedge, the forecast band, and the
  trigger settings, which the lecture lists "for understanding".
- Everything in `advanced/` (the derivation of the daily update of the single index model).

## 2. Audio Overview prompt

Use the L13a setup: Format: Deep Dive and Length: Shorter. Paste this prompt into
the Audio Overview "Customize" box.

```
Audience: engineering students in quantitative finance who compute daily growth rates, know the single index model and the preference weight of each stock, and have built synthetic markets of many stocks with jump hidden Markov models. They have also placed trades in a paper account. New today: testing a trading strategy before we risk real money, with a backtest on the real market and a stress test on 200 synthetic markets.

Frame the episode around two strategies with the same picking rule, which picks the stocks with the highest preference weights in each sector at each decision. The utility basket weights these stocks by maximizing a Cobb-Douglas utility. Betting against beta (BAB) buys the low-beta stocks and sells the high-beta stocks short. Each starts with USD 100,000.

Without dwelling on the engine's code, build the discussion on these three results:
* A strategy is a picking rule and a weighting rule. The picking rule chooses the tickers to hold, and the weighting rule sets how much of the wealth goes into each ticker.
* A backtest runs a strategy on past prices, one trading day at a time. The engine makes its first decision on the first day, values the portfolio at each close, starts a new decision only when a trigger fires, and fills the orders at the next open. Each decision uses only the data through that day's close.
* A stress test runs the same strategy on many synthetic markets that share the real prices up to a start day. Gates test the typical outcome, how often the strategy fails, and how much it loses on the worst markets.

Tradeoffs:
* From January 2, 2025, to November 24, 2026, the utility basket ended with USD 101,746, above its starting wealth. Its net present value was minus USD 5,484, because the same money in Treasury bills grew to USD 107,649. BAB ended with USD 93,837, and SPY with USD 125,365. A backtest is one price history.
* On the 200 synthetic markets, the utility basket passed four of the five gates, with a median Sharpe ratio of 1.10. It failed the failure-rate gate: 17.5 percent of its markets ended with a negative net present value, above the limit of 10 percent. BAB failed four gates, with a failure rate of 59.5 percent.
* At the 0.95 level, the utility basket's value at risk is USD 9,747. Its conditional value at risk, the average loss on the markets whose loss is at least the value at risk, is USD 12,991.

Accuracy rules: this lecture has no option pricing, so do not bring in P and Q or risk-neutral probabilities. Say growth rate, not return; growth rates are in units of 1/yr. The net present value compares the wealth with the same investment in Treasury bills, not with SPY. A failure is a market with a negative net present value, and the loss on a market is minus its net present value. A strategy passes the stress test only when it passes every gate. Keep the updated estimates, the market hedge, and the settings of the six triggers as background. Mention the Goldman Sachs profile at most in passing. Do not discuss the optional advanced notebook, claim that the synthetic markets forecast prices, claim that a strategy will beat SPY, or preview other lectures.

Keep the tone conversational, not lecture-y. Prefer analogies over formulas read aloud.
```

## 3. The self-check quiz

`quiz.md` contains 14 questions written from the lecture and the two in-class examples.
NotebookLM is not used for the quiz. The questions check the three core concepts.
Questions 5, 7, 11, 12, and 13 use the examples' printed outputs. Questions 6, 8, and
14 are short calculations with made-up numbers, which each question states. No numbers
are read from plots. Question 7 uses the result of the updated estimates, but no
question asks how the updated estimates, the market hedge, or the triggers work.

The Canvas package is `L15a-quiz-canvas-qti.zip`. Paste `quiz-instructions.txt`
into the quiz's Instructions box.

## 4. Before sharing

- **Listen** to the audio once. Check that the hosts say growth rate and that they
  compare the net present value with Treasury bills, not with `SPY`. A failure should
  come across as a market with a negative net present value. The hosts should not
  present a backtest or a stress test as a forecast, or say that a strategy will beat
  `SPY`.
- **Import the quiz** with the L13a Canvas QTI workflow. Choose
  `L15a-quiz-canvas-qti.zip` and paste `quiz-instructions.txt` into the Instructions
  box. The zip imports as an ungraded practice quiz with unlimited attempts. Preview
  all questions and math.
- **Post** the audio on Canvas after listening. Keep audio and video out of git
  and the release zip.

## What was emphasized

- The three results follow the lecture's "What you need to know" core points.
- The backtest numbers come from the example's last table. The stress-test numbers come
  from the five-gate table and the value at risk table. The plots are described in words
  only.
- The updated estimates, the market hedge, and the six trigger settings are kept as
  background, as in the lecture's "For understanding" items.
- The Goldman Sachs profile is context for the lecture, not a result. Re-export the
  sources if the notebooks change, and revisit the prompt and quiz if the examples'
  tables change.
