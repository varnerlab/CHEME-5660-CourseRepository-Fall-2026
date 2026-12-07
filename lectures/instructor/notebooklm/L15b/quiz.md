### **L15b Self-Check (14 Questions)**

#### **Question 1**
Which statement describes a paper test?
- **A)** A run of the strategy on 200 synthetic markets that share the real history up to a start day
- **B)** A run of the strategy on past prices, with every order filled in full at the next open
- **C)** A run of the strategy with real money in a live brokerage account
- **D)** A run of the strategy one trading day at a time in a paper account, which trades simulated money at real market prices

**Answer:** **D) A run of the strategy one trading day at a time in a paper account, which trades simulated money at real market prices**
**Explanation:** The trading engine makes each decision from the latest prices, and the paper account fills the orders at real market prices. No real money is at risk.

---

#### **Question 2**
After the first day, each day of a paper test starts with a run of the practicum's paper command after the open. What does the run do first?
- **A)** It places the day's limit orders
- **B)** It reads the fills of the previous run's orders and cancels any of these orders that is still open
- **C)** It runs the strategy's rules on the closing prices of the same day
- **D)** It resets the paper account to USD 100,000 in cash

**Answer:** **B) It reads the fills of the previous run's orders and cancels any of these orders that is still open**
**Explanation:** The run looks up each order of the last ticket by its tag and records the shares that it filled. The strategy decides only after the run knows what the account holds.

---

#### **Question 3**
The paper command runs at 10:00 AM ET on trading day \\(t\\). Which prices do the strategy's rules use?
- **A)** The closing prices through the close of day \\(t\\)
- **B)** The opening prices of day \\(t+1\\)
- **C)** The closing prices through day \\(t-1\\), and the price of each ticker's latest trade on day \\(t\\)
- **D)** Only the closing prices of day \\(t-1\\)

**Answer:** **C) The closing prices through day \\(t-1\\), and the price of each ticker's latest trade on day \\(t\\)**
**Explanation:** The close of day \\(t\\) is not known when the run starts. The run downloads the closing prices that the practicum's data lacks, through day \\(t-1\\), and uses the latest trade as the price of day \\(t\\).

---

#### **Question 4**
In a backtest, a decision made after the close of day \\(t\\) buys 100 shares. What does the backtest assume about this order?
- **A)** It fills in full at the opening price of day \\(t+1\\)
- **B)** It fills at its limit price or better during day \\(t+1\\), and it may fill in part
- **C)** It fills at the closing price of day \\(t+1\\)
- **D)** It fills only if the price falls below its limit price

**Answer:** **A) It fills in full at the opening price of day \\(t+1\\)**
**Explanation:** The backtest and the stress test assume that every order fills in full at the next day's opening price. The paper test is the first test that does not make this assumption.

---

#### **Question 5**
A buy limit order for 100 shares has a limit price of USD 25.90. It is placed for the day, and we do not change or cancel it. The stock's price stays above USD 26.00 for the whole day. How many shares fill?
- **A)** 100 shares at USD 26.00
- **B)** 100 shares at USD 25.90
- **C)** 50 shares at USD 25.90
- **D)** No shares, and the order stays open until the close

**Answer:** **D) No shares, and the order stays open until the close**
**Explanation:** A limit order fills only at its limit price or better, which for a buy order is USD 25.90 or less. The order waits unfilled until the close.

---

#### **Question 6**
A sell limit order has a limit price of USD 40.00. At which of these prices could it fill?
- **A)** USD 39.95
- **B)** USD 40.10
- **C)** Any price between USD 39.60 and USD 40.40
- **D)** Only the opening price of the next day

**Answer:** **B) USD 40.10**
**Explanation:** A limit order fills only at its limit price or better. For a sell order, better means a higher price, so the order can fill at USD 40.00 or more.

---

#### **Question 7**
The account holds no shares of a ticker, and the strategy's target is 200 shares. Its rules order the difference between the target and the shares held. The day's buy limit order fills 120 shares by the close, and the rest does not fill. On the next day, the target is still 200 shares. What happens?
- **A)** The next run assumes that the account holds 200 shares and places no order for this ticker
- **B)** The next run places a new order for 200 shares
- **C)** The next run reads the fill, sets \\(n_{i} = 120\\), and the rules give an order of \\(\Delta n_{i} = +80\\) shares
- **D)** The next run sells the 120 shares and starts again

**Answer:** **C) The next run reads the fill, sets \\(n_{i} = 120\\), and the rules give an order of \\(\Delta n_{i} = +80\\) shares**
**Explanation:** The next decision starts from the shares that the account holds, which here is 120. The target is 200 shares, so the order is \\(\Delta n_{i} = 200 - 120 = 80\\) shares.

---

#### **Question 8**
Why does each run of the paper test read the fills before the engine's next decision?
- **A)** An order can fill in part or not at all, so the fund's holdings must follow the paper account's records, not the orders we sent
- **B)** The fills give the closing prices that the next decision uses
- **C)** The paper account cancels the fund unless each fill is read
- **D)** The backtest needs the fills to compute its net present value

**Answer:** **A) An order can fill in part or not at all, so the fund's holdings must follow the paper account's records, not the orders we sent**
**Explanation:** Each run looks up the orders of the last ticket by their tags. The shares that the account holds, not the shares that we ordered, are the starting point of the next decision.

---

#### **Question 9**
A backtest fills an order at the next day's opening price. Why can a limit order in a paper account fill at a different price?
- **A)** The paper account trades on synthetic prices from the generator
- **B)** The paper account fills every order at the day's close
- **C)** The paper account rounds every price to the nearest dollar
- **D)** The order fills against the quotes during the day, at its limit price or better

**Answer:** **D) The order fills against the quotes during the day, at its limit price or better**
**Explanation:** The paper account fills orders at real market prices during the trading day. The price of a fill can differ from the next open, and an order may not fill at all.

---

#### **Question 10**
On its first run, in an account with no shares, a fund wants to buy 200 shares of a stock and sell 2 calls on those shares, one call for each 100 shares. Why does the first ticket have no call orders?
- **A)** Alpaca sells a call only when the account already holds the shares that the call covers, so the calls wait for a later run
- **B)** Calls can be sold only on the first trading day of each month
- **C)** A paper account cannot trade options
- **D)** The practicum sends option orders only as market orders

**Answer:** **A) Alpaca sells a call only when the account already holds the shares that the call covers, so the calls wait for a later run**
**Explanation:** The first run writes the orders that buy the shares. After enough shares fill to cover the calls, a later run reads the shares that the account holds and writes the call orders to a new ticket.

---

#### **Question 11**
In which order did the course build these tools? (1) Synthetic markets of many stocks with jump hidden Markov models. (2) The net present value of future cash flows. (3) Portfolios that minimize variance or maximize a utility with the single-index model.
- **A)** (1), (2), (3)
- **B)** (2), (3), (1)
- **C)** (3), (1), (2)
- **D)** (2), (1), (3)

**Answer:** **B) (2), (3), (1)**
**Explanation:** At the beginning, we valued cash flows and bonds. In the middle, we modeled growth rates, built portfolios, and priced options. At the end, we built synthetic markets and tested strategies on them.

---

#### **Question 12**
Which group of tools did we build in the middle part of the course?
- **A)** The yield, duration, and convexity of bonds
- **B)** The minority game, the Farmer–Joshi market, and Wolfram markets
- **C)** The backtest, the stress test, and the paper test
- **D)** Models of share-price growth rates, portfolios, and option prices

**Answer:** **D) Models of share-price growth rates, portfolios, and option prices**
**Explanation:** In the middle, we modeled growth rates, built portfolios, and priced options. Bond yields, duration, and convexity came at the beginning. The markets built from their traders and the three tests came at the end.

---

#### **Question 13**
At the end of the course, we tested strategies three ways. Which pairing of each test with the prices at which it fills the orders is correct?
- **A)** Backtest: synthetic markets. Stress test: past prices. Paper test: live market prices.
- **B)** Backtest: past prices. Stress test: synthetic markets. Paper test: live market prices.
- **C)** Backtest: live market prices. Stress test: past prices. Paper test: synthetic markets.
- **D)** All three tests fill the orders at past prices.

**Answer:** **B) Backtest: past prices. Stress test: synthetic markets. Paper test: live market prices.**
**Explanation:** The backtest gives one historical outcome, and the stress test gives a range of outcomes on synthetic markets. The paper test trades simulated money in a paper account at live market prices.

---

#### **Question 14**
Which question does the paper test answer that the backtest and the stress test cannot?
- **A)** Whether the strategy will beat SPY next year
- **B)** What the range of outcomes is on many synthetic markets
- **C)** How the strategy's orders fill at real market prices
- **D)** What the net present value is on the one price history we have

**Answer:** **C) How the strategy's orders fill at real market prices**
**Explanation:** The backtest and the stress test assume that every order fills in full at the next open. The paper test shows that a limit order can fill at a different price, for part of its shares, or not at all.
