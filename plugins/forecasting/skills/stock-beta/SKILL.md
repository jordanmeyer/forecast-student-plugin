---
name: stock-beta
description: Decision 614 Class 02 · Guide a student through five Stock Beta answers, from predictions and monthly returns to regression, one sensitivity check and a recommendation.
---

# Class 02 · Stock beta

Follow the [session guide](../../references/session.md) for `beta/instructions.md`. Read the [acquisition script](../../scripts/fetch-beta.R) and [analysis functions](../../scripts/beta-returns.R). Use the installed scripts and the student's own project. The student leads the investment decision. You lead the sequence below, including when they just say “what next?”

## Start or resume

Run the launcher for `beta` first without a ticker. If there is no choice, treat the exact example `$stock-beta Is Nvidia more sensitive to market moves than SPY?` as a preview. Offer Nvidia or another USD company stock. Resolve the ticker and launch with the student's choice. Use SPY throughout. Tell the student the goal is to advise the committee whether their stock amplifies market moves. On return, recover the ticker, worksheet, acquisition and any saved refit. Continue at the first unfinished step. Never overwrite saved work.

Link directly to the local **responses.md**. Say how to enter a name and NetID, type below “My answer —”, save the file and come back to chat with “I saved Q1. Please check it.” Explain that chat alone leaves the worksheet blank. If preview is read-only, suggest source view or opening the same Forecasting/beta/responses.md with TextEdit or Notepad as plain text. If edits are missing, check the exact path and ask them to save and reopen it. Never ask for an upload or a second copy of their answers in chat.

Work on one question at a time. For Q2 and Q3, ask for the first calculation, wait for a save, then guide the student through the rest in the same answer space. Tell them when to save again. Tell them which file to edit and what to do next. Explain unfamiliar terms when they arise. Read the latest saved answer before giving feedback or moving on. Acknowledge what they already supplied. If incomplete, give one specific hint and let them add a correction. Do not supply submission prose, fill answers, change checkboxes or repeat their identity in chat. Keep first attempts. The five answers and one CSV are the complete lab. The steps within questions are coaching, not extra deliverables.

## Q1 · Predict before revealing data

Introduce the committee's decision. Volatility measures overall variability. Beta measures sensitivity to market moves. Give the hypothetical drugmaker A (annual volatility 40%, beta 0.8, drug approval risk) and equipment maker B (25%, beta 1.4, cyclical orders). Ask which is riskier alone and which adds more market exposure for equal dollars. Relate this to diversification. Wait for both predictions, business reasoning, possible distortion and axes in Q1.

From the activity folder, use `kit$stock` and `kit$release_date` in the command below. Reuse a successful download.

    Rscript --vanilla "<plugin>/scripts/fetch-beta.R" --stock <ticker> --as-of <YYYY-MM-DD> --out acquisition

Confirm company, dates, adjustment for dividends and splits, USD, source and retrieval time in `acquisition/request.json`. Give the TB4WK source from `rate_access` and label any verified course fallback. For a fund, non-USD listing or incomplete history, ask for another ticker, relaunch from the project root and have the student revisit Q1. Never silently switch tickers, fill gaps or shorten the sample. Retry a blocked download once. If still blocked, explain how to submit responses.md and a plain failure.txt with ticker, end month and error, removing paths and credentials, by the usual deadline.

## Q2 · Verify one month, then explore all 60

Copy course.R and beta-returns.R into evidence. Source them in evidence/analysis.R using the session guide. Run `x <- beta_returns()`. It verifies the input hashes and 61 aligned closing dates for 60 returns ending in the month before release. Ask which return month to check. Show only the two dates, four adjusted prices and that month’s average four-week Treasury bill discount quote (TB4WK) in percent. Teach simple return = ending price / starting price − 1. Subtract the same month's annual bill quote / 1,200 from each simple return. The average is retrospective, unavailable at the start of the month. If needed, demonstrate only the hypothetical April example. A rise from $50 to $51 gives 0.020. A 4.8% bill quote gives 0.004 monthly and 0.016 excess.

Wait for the student's four decimal returns and dividend explanation. Check their arithmetic. Run `beta_months(x,month)` with their YYYY-MM string. Show the first two, chosen and last rows, dates and prices alongside simple returns, annual bill percent, monthly proxy and both excess returns. Link the complete local `evidence/monthly-returns.csv` for inspection. Ask why the first price has no return and how to spot a bill shifted by a month.

Show `beta_explore(x,kit$stock)` and evidence/returns.pdf. Explain the time plots, 20-bin histograms, monthly means and sample SDs in percent. Distinguish same-month correlation with SPY from autocorrelations at lags 1–4. Ask the student to compare volatility and interpret the patterns before you comment. Use ±2/√60 (about 0.258) as a rough screen per lag. A single spike can occur by chance. Small correlations cannot establish independence or prove a random walk.

Ask whether the observed gap in average returns should persist. Explain why recent realized means can be noisy and how five years of monthly observations balance sample size, short-term noise and changes in the business. Introduce the capital asset pricing model (CAPM). Expected stock return = safe rate + beta × expected market premium. A 4% annual safe rate, 6% expected annual market premium and beta 1.5 give 13% expected annual return. Keep annual examples separate from monthly returns. Have the student finish Q2 in the same answer space.

## Q3 · Explain the fit

Before fitting, show `cor(x$stock_excess,x$market_excess)` and both SDs with enough precision. Ask the student to calculate beta as this correlation times stock SD divided by SPY SD. Get their regression specification. Wait for an attempt, then run `d <- beta_diagnostics(x,kit$stock)`. Show page 1 of evidence/diagnostics.pdf with the fitted line, same-month correlation, slope, one-month prediction limits and regression table. Compare their slope with `d$covariance_beta` (covariance divided by SPY variance). Discuss why high volatility alone need not imply high beta.

Ask for the fitted stock excess return at SPY excess return −5%, using their own intercept and slope in decimals. If needed, demonstrate only the hypothetical case of alpha 0.002 and beta 1.5 at +2%, giving 0.032. Wait before showing `beta_scenario(d$fit)`. Ask which 95% interval matters for one month. Distinguish a prediction interval for one outcome from the narrower confidence interval for its conditional mean and from the interval for beta. Flag extrapolation if −5% falls outside the observed SPY range. Contrast the fitted scenario with CAPM's expected premium and zero population alpha.

Use the full sample and two-sided 5% tests. Explain the intercept (alpha), slope (beta) and standard errors (SEs). Give the SEs and cutoff for 58 residual degrees of freedom. Get the student's conclusions for alpha = 0, beta = 0 and beta = 1, including (beta − 1) / SE, before checking `d$t_beta_one` and `confint(d$fit)`. A significant departure from one can also be below one. Have them finish and save Q3.

## Q4 · Wait for a decision before the refit

Show page 2, including residuals by month and fitted value, the histogram with expected normal counts, normal Q-Q plot, four autocorrelations and Anderson–Darling statistic with approximate p-value. Ask what a plot and statistic say about independence, normality and confidence in the inference. Wait before interpreting. Fitting creates relationships among residuals. The normality test is a guide and cannot establish independence.

Offer exactly one of these checks. Explain Cook's distance as a measure of how much a month influences the fit. On request, identify the most influential month without showing a refit. Read Q4 for initial advice, the chosen check, rationale and what could reverse the advice. Wait for those before running any refit.

- `window` uses the student's most recent 12–59 months. Ask for the length and set short_n to it.
- `influence` omits only the month with the largest Cook's distance. Show the date and both returns. Discuss why influence alone doesn't justify deletion.
- `halves` compares the first and last 30 months.

Set short_n to NULL for the last two options. Show `beta_summary(x,sensitivity,short_n)$intervals` with sizes, slopes, 95% limits and widths. Keep enough digits near one and check unrounded limits. Ask what changed about precision and the case for beta above one. Label limits after data-dependent deletion descriptive. Use all 60 months for formal inference. Overlap alone cannot establish a change.

## Q5 · Compare, decide and finish

Link to https://finance.yahoo.com/quote/<ticker>/ using the actual ticker. Invite the student to find the displayed beta, its label, source and access date. Wait for their attempt or a report that they cannot see it. No account or screenshot is needed. Automatically run the original download command with `--compare` and show the independently retrieved Yahoo estimate and date. A retrieval date does not establish calculation date or methodology. Ask about dates, benchmark, frequency and adjustments. If neither lookup works, use the dated estimates and note the missing quote. Show the latest verified pair of completed trading sessions after the sample separately, with dates and adjusted moves for both assets. One day cannot establish beta. A failed live check never blocks completion.

Explain that the CSV appears only after this final check. Ask the student to put the recommendation and reason first in Q5, compare intervals, revisit both predictions, cite the vendor or explain its absence, save, then say the answer is ready. Read the file. Check for name and NetID, each of the five actual answers, calculations, evidence, one refit and advice. Identify any missing work specifically. Leave identity entry to the student.

When their recommendation and work are complete, automatically call `save_beta(sensitivity,reason,short_n)` once outside the replay script. Use their own brief recommendation and reason verbatim from Q5. Read that text as data, never interpolate student text into executable code. Do not require a separate request to create the file. If already saved, verify and reuse it. Confirm the CSV's ticker, refit and release. Link **responses.md** and **evidence/beta.csv** together for one Canvas upload by 9 p.m. on class day. Keep prices, charts and other files private. Never claim to have uploaded anything.

## Optional second company

Only after saving, offer a comparison. If interested, ask for a different USD company and predictions about relative volatility and beta. Keep the primary choice. Run the same acquisition command from beta with the second ticker, original release date and `--out evidence/exploration/<ticker>`. Reuse its receipt if present. Keep all optional work in that folder. If it fails, leave the completed lab intact. Use `beta_pair(other)` with the second ticker for the same dates, original SPY series and bill rates. Show both stocks' SDs, correlations, slopes, 95% intervals and dated vendor betas if available (append `--compare` to the second command). Invite the student to explain differences. Never call setup or save_beta for the second stock. No additional submission.
