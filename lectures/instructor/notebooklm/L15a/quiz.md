### **L15a Self-Check (14 Questions)**

#### **Question 1**
At each decision, both of our strategies choose the stocks with the highest preference weights in each sector. The utility basket weights these stocks by maximizing a Cobb-Douglas utility, and betting against beta (BAB) buys the low-beta stocks and sells the high-beta stocks short. How do the two strategies differ?
- **A)** They use different picking rules and the same weighting rule
- **B)** They use the same picking rule and different weighting rules
- **C)** They use the same picking rule and the same weighting rule, with different triggers
- **D)** They trade on different price histories

**Answer:** **B) They use the same picking rule and different weighting rules**
**Explanation:** Both strategies use the gamma by sector picking rule, which chooses the tickers to hold. The weighting rule, which sets how much of the wealth goes into each ticker, is what differs.

---

#### **Question 2**
A strategy holds 15 stocks from a fixed list and puts the same share of its wealth into each one. Which part of this strategy is the weighting rule?
- **A)** The fixed list of 15 stocks
- **B)** The rule that starts a new decision
- **C)** The same share of the wealth in each stock
- **D)** The starting wealth of the strategy

**Answer:** **C) The same share of the wealth in each stock**
**Explanation:** The picking rule chooses the tickers, here the 15 stocks on the list. The weighting rule sets how much of the wealth goes into each ticker, here an equal share.

---

#### **Question 3**
In the backtest example, we plotted the preference weight of each ticker against its market sensitivity on two decision days. On the day with a falling market, the stocks with the highest market sensitivity had some of the lowest preference weights. What does this show?
- **A)** On that day, the preference weight leaned the same way as BAB, away from the high-beta stocks
- **B)** On that day, the preference weight favored the high-beta stocks that BAB sells short
- **C)** The preference weight does not depend on the market sensitivity on any day
- **D)** On that day, the preference weight sold the low-beta stocks short

**Answer:** **A) On that day, the preference weight leaned the same way as BAB, away from the high-beta stocks**
**Explanation:** BAB buys the low-beta stocks and sells the high-beta stocks short. On the falling-market day, the preference weight also favored the low-beta stocks. On the rising-market day, it rose with the market sensitivity instead.

---

#### **Question 4**
In a backtest, a trigger fires after the close of day \\(t\\). Which data does the new decision use, and when do its orders fill?
- **A)** The data through the close of day \\(t+1\\), and the orders fill at the close of day \\(t+1\\)
- **B)** All the data in the test, and the orders fill at the open of day \\(t\\)
- **C)** The data through the close of day \\(t\\), and the orders fill at the close of day \\(t\\)
- **D)** The data through the close of day \\(t\\), and the orders fill at the open of day \\(t+1\\)

**Answer:** **D) The data through the close of day \\(t\\), and the orders fill at the open of day \\(t+1\\)**
**Explanation:** Each decision uses only the data through that day's close, as if we had traded the strategy. The engine queues the orders, and they fill at the next open.

---

#### **Question 5**
From January 2, 2025, to November 24, 2026, the utility basket with fixed estimates grew its starting wealth of USD 100,000 to USD 101,746.28. The same investment in Treasury bills grew to USD 107,649.24. Which statement is correct?
- **A)** The net present value is positive, because the strategy ended above its starting wealth
- **B)** The net present value is negative, because the wealth grew more slowly than Treasury bills
- **C)** The net present value is zero, because the strategy and Treasury bills both ended above USD 100,000
- **D)** The net present value compares the wealth with the same investment in `SPY`

**Answer:** **B) The net present value is negative, because the wealth grew more slowly than Treasury bills**
**Explanation:** The net present value discounts the wealth on the last day at the risk-free rate and subtracts the starting wealth. The example's table shows a net present value of USD −5,483.51: the strategy ended above its starting wealth but below Treasury bills.

---

#### **Question 6**
A strategy starts with \\(W_{0} = \\) USD 100,000 and ends a one-year test with \\(W(T) = \\) USD 110,000. The risk-free growth rate is \\(g_{f} = 0.04\\) (1/yr). With \\(\operatorname{NPV} = -W_{0} + W(T)\,e^{-g_{f}T\Delta t}\\) and \\(T\Delta t = 1\\) year, what is the net present value?
- **A)** USD 10,000
- **B)** USD 14,489
- **C)** USD 5,687
- **D)** USD 6,000

**Answer:** **C) USD 5,687**
**Explanation:** \\(\operatorname{NPV} = -100{,}000 + 110{,}000\,e^{-0.04} = -100{,}000 + 105{,}687 = 5{,}687\\) USD. The strategy ended with more wealth than the same investment in Treasury bills.

---

#### **Question 7**
With updated estimates, the utility basket ended the backtest with USD 123,760.66, compared with USD 101,746.28 with fixed estimates. Across the menu, the backtest with updated estimates ends with more wealth in fewer than half of the pairs of backtests that differ only in the estimates. What should we conclude?
- **A)** Updated estimates helped this strategy on this price history, but they help some strategies and hurt others
- **B)** Updated estimates add wealth to every strategy on the menu
- **C)** Fixed estimates add wealth to every strategy on the menu
- **D)** The two backtests of the utility basket used different price histories

**Answer:** **A) Updated estimates helped this strategy on this price history, but they help some strategies and hurt others**
**Explanation:** A backtest gives one historical outcome. Both backtests ran on the same real prices, and across the menu the updated estimates added wealth in fewer than half of the pairs.

---

#### **Question 8**
A strategy's wealth rises from USD 100,000 to a peak of USD 120,000, falls to USD 96,000, and then recovers to USD 115,000. With \\(D = \max_{t}\left(1 - W(t)/\max_{s\leq t}W(s)\right)\\), what is its largest drawdown?
- **A)** 0.04
- **B)** 0.20
- **C)** 0.042
- **D)** 0.24

**Answer:** **B) 0.20**
**Explanation:** The drawdown is measured from the earlier peak, so the largest drawdown is \\(1 - 96{,}000/120{,}000 = 0.20\\), or 20% of the peak.

---

#### **Question 9**
In a stress test, what do the synthetic markets share, and how do they differ?
- **A)** Each market is a different stretch of past prices from the real history
- **B)** They share the same future prices and differ in the strategy that trades them
- **C)** They share only the starting wealth, and each market draws its whole history from the generator
- **D)** They share the real history up to a start day, and the generator draws a different future for each market

**Answer:** **D) They share the real history up to a start day, and the generator draws a different future for each market**
**Explanation:** In the example, each market is the real history to November 24, 2026, followed by one synthetic year of 252 trading days. The strategy makes its first decision after the last real close.

---

#### **Question 10**
Why do we stress-test a strategy after we backtest it?
- **A)** A backtest runs on the one price history we have, and with different prices the same strategy could end with more or less wealth
- **B)** A stress test forecasts the prices of the next year
- **C)** A backtest cannot compute the net present value of a strategy
- **D)** A stress test trades without trading costs, so it shows the best case

**Answer:** **A) A backtest runs on the one price history we have, and with different prices the same strategy could end with more or less wealth**
**Explanation:** A stress test runs the strategy on many synthetic markets and tests the range of outcomes with gates. A backtest gives only one outcome.

---

#### **Question 11**
On the 200 synthetic markets, the utility basket had a failure rate of 0.175. The failure-rate gate passes when the failure rate is at most 0.10. How many markets ended with a negative net present value, and does the strategy pass this gate?
- **A)** 35 markets, and the strategy passes the gate
- **B)** 17 markets, and the strategy passes the gate
- **C)** 35 markets, and the strategy fails the gate
- **D)** 20 markets, and the strategy fails the gate

**Answer:** **C) 35 markets, and the strategy fails the gate**
**Explanation:** The failure rate is the share of the markets with a negative net present value on the last day, so \\(0.175 \times 200 = 35\\) markets failed. The gate allows at most \\(0.10 \times 200 = 20\\) markets.

---

#### **Question 12**
The utility basket passed the median Sharpe ratio, median largest drawdown, median wealth, and conditional value at risk gates, and failed the failure-rate gate. Does it pass the stress test?
- **A)** Yes, because it passed four of the five gates
- **B)** No, because a strategy passes the stress test only when it passes every gate
- **C)** Yes, because its median Sharpe ratio of 1.100 is above the limit of 0.300
- **D)** We cannot tell without the backtest

**Answer:** **B) No, because a strategy passes the stress test only when it passes every gate**
**Explanation:** Each gate turns the 200 values of one score into a pass or a fail. One failed gate is enough to fail the stress test.

---

#### **Question 13**
At the level \\(\alpha = 0.95\\), the utility basket has a value at risk of USD 9,747 and a conditional value at risk of USD 12,991. The loss on market \\(p\\) is \\(L_{p} = -\operatorname{NPV}_{p}\\). What does the conditional value at risk measure?
- **A)** The median loss over all 200 markets
- **B)** The loss that 95% of the markets exceed
- **C)** The largest loss on any one market
- **D)** The average loss on the markets whose loss is at least the value at risk

**Answer:** **D) The average loss on the markets whose loss is at least the value at risk**
**Explanation:** Only a share \\(1-\alpha = 0.05\\) of the markets lose more than the value at risk. The conditional value at risk is the average loss on these worst markets, measured against Treasury bills.

---

#### **Question 14**
A stress test starts with \\(W_{0} = \\) USD 100,000. The markets whose loss is at least the value at risk have losses of USD 18,000, 20,000, 22,000, and 24,000. The conditional value at risk gate passes when the conditional value at risk is at most \\(0.20\,W_{0}\\). What is the conditional value at risk, and does the strategy pass this gate?
- **A)** USD 21,000, and the strategy passes the gate
- **B)** USD 18,000, and the strategy passes the gate
- **C)** USD 21,000, and the strategy fails the gate
- **D)** USD 24,000, and the strategy fails the gate

**Answer:** **C) USD 21,000, and the strategy fails the gate**
**Explanation:** The conditional value at risk is the average of these losses, \\((18{,}000 + 20{,}000 + 22{,}000 + 24{,}000)/4 = 21{,}000\\) USD. That is 0.21 of \\(W_{0}\\), above the limit of 0.20.
