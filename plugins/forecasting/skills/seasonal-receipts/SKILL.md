---
name: seasonal-receipts
description: Decision 614 Class 10 · Seasonal receipts. Rebuild the two cash benchmarks, test Prophet and seasonal regression on identical dates, and defend a funding decision.
---

# Class 10 · Seasonal receipts

Follow the [session guide](../../references/session.md) for `receipts/instructions.md` and the [receipts guide](../../references/time-series.md). Run the `receipts` launcher. Source [monthly.R](../../scripts/monthly.R) and [receipts.R](../../scripts/receipts.R) alongside the common course functions.

**Check the dates.** Use `history <- receipt_history()` from this activity alone. Confirm November 2025 as the last reported month. Rebuild the two simple rules at both horizons with `receipt_forecasts(history)`. Keep the new targets out of all fitting. Get the student's obligation, horizon prediction, acceptable gain in USD millions and risk criterion before showing performance.

**Specify two fits.** Ask how to encode trend, months and the cutoff. Run `fit <- receipt_fit(history)` and `engine <- receipt_engine()`. Use Prophet whenever installed. Otherwise explain the setup message and fit additive Holt-Winters. Run the fitted model in the student's R session even if the class has seen a demonstration. Show the January reference and regression coefficients. Wait for the December calculation before revealing either total.

**Explain the change.** Plot `receipt_components(history,engine)` as actual versus trend, month contribution and remainder over the same dates. Label USD millions. Show adjusted values beside the raw series for a month the student picks. These are historical fitted components. Use `receipt_components(history,engine,c(1,12))` to display the projected trend and month contribution separately. Have the student explain the difference from the straight-line forecast and name one calendar event the indicators miss.

**Compare and commit.** Use the [receipts guide](../../references/time-series.md) for 24 earlier starts. Have the student challenge a bound or a recurring error and apply their own threshold. Save all eight rows, including the fitted model, with one choice per horizon, their trigger and their reason.

**Check published receipts.** Once saved, run `Rscript --vanilla "<plugin>/scripts/feedback.R"` from the activity folder. Show the source, dates and actuals for both horizons in USD millions. Have the student verify one signed miss (actual minus forecast) and interval coverage by hand. Ask whether the shortfall or surplus would have triggered their funding action at each horizon. Keep the saved rows unchanged.

The helper keeps the first current outlook at both horizons in `evidence/current-example.csv`. Call an already-started, unreported month a nowcast. Reopen to check the original forecasts and ranges against each matching reported total. Leave missing months pending. Separate later outlooks. This example stays local and ungraded. Link the worksheet and predictions for one Canvas submission by 9 p.m. on the day of Class 10.
