---
name: stock-beta
description: Decision 614 Class 02 · Estimate a Magnificent Seven stock’s excess-return beta against SPY, test the slope and challenge it with one chosen sensitivity check and the latest vendor estimate.
---

# Class 02 · Stock beta

Follow the [session guide](../../references/session.md) for `beta/instructions.md`. Open `capm-preread.md`. Use [fetch-beta.R](../../scripts/fetch-beta.R) for dated acquisition and [beta-returns.R](../../scripts/beta-returns.R) for return construction, analysis and saving.

**Question 1.** Treat `$stock-beta I think Nvidia’s beta exceeds one. How could I test that?` as a preview. Ask whether to keep Nvidia or choose another company from the CAPM reading by name or ticker. Preserve the chosen company on return. Before fitting, get the student's axes, expectation relative to one, business reason and possible distortion. Use SPY throughout. Run this command inside the activity folder with `kit$stock` and `kit$release_date`.

    Rscript --vanilla "<plugin>/scripts/fetch-beta.R" --stock <ticker> --as-of <YYYY-MM-DD> --out acquisition

Use 60 monthly returns through the month before release. Reuse a successful acquisition on return. Report the ticker, cutoff, price retrieval date and TB4WK source under `rate_access` in the private receipt. Identify any use of the verified course copy. Retry a failed download. If still blocked, collect the worksheet and redacted `failure.txt` through Canvas for offline review. Never request a faculty download.

**Question 2.** Copy `beta-returns.R` to evidence. Use `x <- beta_returns()` to verify price and bill hashes, 61 common month ends and 60 returns. For the student's month show dates, four adjusted prices, the bill month and annual percent. Demonstrate the hypothetical April example if needed. Wait for the two simple and excess returns. Check the previous month's annual bill discount quote divided by 1,200 and explain its retrospective timing.

**Questions 3–4.** Get the student's specification, then fit `fit <- lm(stock_excess ~ market_excess,x)` in decimals. Check beta against covariance divided by market variance. Give the coefficient table, residual degrees of freedom and `qt(.975,df.residual(fit))`. Wait for the student's shock calculation and both tests. Then show the fitted plot and 95% coefficient intervals. Explain why a significant departure from one can also be below one.

**One sensitivity check.** Get initial advice, choice and a finding that could reverse it before showing a refit. For `"window"` use the student's 12–59 most recent months. Otherwise set `short_n <- NULL`. For `"influence"` omit only the month with the largest Cook's distance. Identify its date and both returns. Discuss why influence alone would not justify deletion. For `"halves"` compare the first and last 30 months. Hold the benchmark and return construction fixed. Keep plots local.

**Compare precision.** Show `beta_summary(x,sensitivity,short_n)$intervals` with sample size, slope and 95% limits. Give enough digits to distinguish each endpoint from one. Ask which intervals lie entirely above one and what their widths imply about precision. Compare unrounded limits when checking the response. Overlap alone cannot establish a change in beta. After dropping the most influential month, label the limits descriptive. Selecting the month from the same data makes 95% coverage uncertain. Use all 60 months for formal tests.

**Question 5.** Automatically run the acquisition command again with `--compare`. It leaves the original files intact. Show the vendor beta, Yahoo Finance link and retrieval date if available. That date does not establish when the estimate was calculated. Ask which differences in benchmark, frequency, adjustments or window might matter. Flag unknowns. If unavailable, use the selected sensitivity comparison.

Show the latest pair of completed sessions after the sample when available, with dated adjusted close-to-close moves for the stock and SPY. A single session cannot establish beta. If a lookup fails, say so and continue with the dated fit. Leave final advice to the student.

**Submit.** After the student's decision call `save_beta(sensitivity,reason,short_n)` once outside the replay script. The CSV includes the acquisition evidence. Link only `responses.md` and `evidence/beta.csv` for one Canvas submission by 9 p.m. on the day of Class 02.
