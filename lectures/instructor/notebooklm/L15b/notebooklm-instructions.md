# NotebookLM: L15b, The End of the Beginning

## 1. Sources to upload

Upload these four files from this folder as the notebook's sources. Do not upload this
instructions file, `quiz.md`, `quiz-instructions.txt`, or the QTI zip. The prompt below
goes in the Audio Overview "Customize" box.

- `CHEME-5660-L15b-Lecture-The-End-of-the-Beginning-Fall-2026.md` (the lecture)
- `CHEME-5660-L15a-Example-Strategy-Stress-Test-Fall-2026.md` (the stress-test example, in class,
  exported again on 2026-12-07 because the example was rerun on 2026-12-04 with new numbers)
- `CHEME-5660-L15b-Example-Paper-Test-README.md` (the paper-test example, in class: a copy of
  `paper-test/README.md` through its Summary)
- `CHEME-5660-L15b-Slides-Fall-2026.pdf` (a copy of the deck)

Left out on purpose:

- The key results slides (`CHEME-5660-L15b-Key-Results-Slides-Fall-2026.pdf`). They list the
  results of the whole course, and the hosts would walk through them instead of this lecture.
  The lecture's look back at the three parts covers the course review.
- The "The Code" section of the paper-test README, with the Standard and Advanced track funds
  files. It describes practicum settings, not the paper test.
- The practicum's code, data, logs, and fund report in `paper-test/`.

## 2. Audio Overview prompt

Use the L13a setup: Format: Deep Dive and Length: Shorter. Paste this prompt into
the Audio Overview "Customize" box.

```
Audience: engineering students in quantitative finance who have backtested and stress-tested trading strategies built from a picking rule and a weighting rule, built synthetic markets of many stocks, and placed trades in a paper account. New today: the paper test, the third test a strategy faces, and a look back at the whole course.

Frame the episode around the in-class paper test of a fund that holds SPY, SMCI, INTC, and TLT. The first run of the paper command writes limit orders that buy the shares. The fund also wants to sell calls on its SMCI and INTC shares, but the paper account sells a call only when it already holds the shares, so the calls wait for a second run after the shares fill.

Build the discussion on these three results:
* A paper test runs a strategy one trading day at a time in a paper account, which trades simulated money at real market prices. Each day starts by checking which earlier orders filled and canceling any order that is still open. Then the strategy's rules use the latest prices to decide the day's limit orders.
* The backtest and the stress test assume that every order fills in full at the next day's opening price. In a paper account, a limit order fills only at its limit price or better, and it can fill for part of its shares or not at all. So the next decision starts from the shares the account holds.
* The course had three parts. At the beginning, we valued cash flows and bonds. In the middle, we modeled growth rates, built portfolios, and priced options. At the end, we built synthetic markets and tested strategies on them.

Tradeoffs:
* A limit order controls the price but may not fill. A market order fills at the best price available when it reaches the market. The example's guide says to switch a share order that has not filled to a market order before the 4:00 PM ET close.
* Each test answers a different question. On 200 synthetic markets, the utility basket without the market hedge passed the Sharpe ratio and drawdown gates and failed the other three. It failed the failure-rate gate because 31.5 percent of the markets ended below Treasury bills, above the limit of 10 percent. Neither test shows how the orders fill at real market prices.
* In the example's tests, the fund with calls and puts on its SMCI and INTC shares had a maximum drawdown of 10.8 percent in the backtest, against 18.8 percent without them. It also ended with less wealth: USD 129,075 against USD 134,944.

Accuracy rules: this lecture computes no probabilities, so do not bring in P and Q, risk-neutral probabilities, or replicating portfolios. Say growth rate, not return. A paper account trades simulated money; no real money is at risk. A buy limit order fills at its limit price or lower, and a sell limit order at its limit price or higher. The paper test shows how orders fill; it does not show that a strategy will make money or beat SPY. Keep the mid price, the safety checks, and how the collars are built as background. Mention the Berkshire Hathaway profile at most in passing, and add no facts about Berkshire or Buffett beyond the sources. Describe the course review with the lecture's three parts only, and do not use lecture numbers.

Keep the tone conversational, not lecture-y. Prefer analogies over formulas read aloud.
```

## 3. The self-check quiz

`quiz.md` contains 14 questions written from the lecture and the two in-class examples.
NotebookLM is not used for the quiz. The questions check the three core concepts.
Questions 5, 6, and 7 are short calculations with made-up numbers, which each question
states. No question uses the stress test's gates, which the L15a self-check covers.
Question 10 asks why the calls wait for the shares, but no question asks how the
practicum sets the mid price, runs its safety checks, or builds a collar.

The Canvas package is `L15b-quiz-canvas-qti.zip`. Paste `quiz-instructions.txt`
into the quiz's Instructions box.

## 4. Before sharing

- **Listen** to the audio once. Check that the hosts say a paper account trades simulated
  money at real market prices, and that a limit order can fill in part or not at all.
  The hosts should not present the paper test as proof that a strategy makes money, or add
  claims about Berkshire Hathaway or Buffett that are not in the lecture.
- **Import the quiz** with the L13a Canvas QTI workflow. Choose
  `L15b-quiz-canvas-qti.zip` and paste `quiz-instructions.txt` into the Instructions
  box. The zip imports as an ungraded practice quiz with unlimited attempts. Preview
  all questions and math.
- **Post** the audio on Canvas after listening. Keep audio and video out of git
  and the release zip.

## What was emphasized

- The three results follow the lecture's "What you need to know" core points.
- The stress-test numbers come from the example's five-gate table, as rerun on 2026-12-04.
  The collar fund numbers come from the paper-test README, which matches the fund report
  of 2026-12-07.
- The mid price, the safety checks, and the collars are kept as background, as in the
  lecture's "For understanding" items. The collar numbers appear only as a tradeoff.
- The Berkshire Hathaway profile is context for the lecture, not a result. Re-export the
  sources if the notebooks or the README change, and revisit the prompt and quiz if the
  examples' tables change.
