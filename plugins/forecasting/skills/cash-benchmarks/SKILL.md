---
name: cash-benchmarks
description: Decision 614 Class 09 · Cash benchmarks. Reconstruct two receipts rules, compare matching historical starts and prepare four forecasts for Canvas.
---

# Class 09 · Cash benchmarks

Follow the [session guide](../../references/session.md) for `benchmarks/instructions.md` and the [receipts guide](../../references/time-series.md). Run the `benchmarks` launcher. Source [monthly.R](../../scripts/monthly.R) and [receipts.R](../../scripts/receipts.R) alongside the common course functions.

**Set the decision.** Show the publication date and the last few rows of `data/receipts.csv` around the cutoff. Ask the student to connect their payment to a direction of error. Let them count steps and identify the inputs. If the starter mentions payroll, leave room for a different obligation.

**Check by hand.** Give the requested raw amounts. Wait for both benchmarks at both horizons, the source months and a prediction about which rule will help. Compare with `receipt_forecasts(receipt_history())`. Ask what happens if the target moves one month earlier. Have the student explain any equal forecasts. Keep the first answer.

**Move the forecast date.** Get the proposed information cutoff and comparison before running `backtest=TRUE`. Show one historical start before summarizing the 24. Compare mean absolute error by horizon. Let the student choose the month to trace and both decisions. Do not rank their payment risks or write the response. Save all four rows, one choice per horizon, with the student’s reason.

**Check published receipts.** Once saved, run `Rscript --vanilla "<plugin>/scripts/feedback.R"` from the activity folder. Show the source, dates and actuals for both horizons in USD millions. Have the student verify one signed miss (actual minus forecast) and interval coverage by hand. Ask what a shortfall would mean for their payment and how each choice worked out. Keep the saved rows unchanged.

The helper keeps the first current outlook at both horizons in `evidence/current-example.csv`. Call an already-started, unreported month a nowcast. Reopen to check the original forecasts and ranges against each matching reported total. Leave missing months pending. Separate later outlooks. This example stays local and ungraded. Link the worksheet and predictions for one Canvas submission by 9 p.m. on the day of Class 09.
