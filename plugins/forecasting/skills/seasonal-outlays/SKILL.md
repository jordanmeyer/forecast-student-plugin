---
name: seasonal-outlays
description: Decision 614 Homework 5 · Forecast federal outlays for the next full month. Compare last year with seasonal exponential smoothing and defend a reserve decision.
---

# Class 10 · Seasonal outlays

Follow the [session guide](../../references/session.md) for `outlays/instructions.md`. Run the `outlays` launcher. Open [dated events](../../references/events.md) and prepare the month before fitting. Also copy and source [monthly.R](../../scripts/monthly.R). Use `e <- open_event()`. No school, earlier card or prior lab is required.

**Get a prediction.** Show `e$source` and `e$issued_utc`, the latest reported month and `e$target`. The period key is the first day. A statement covers the whole month. Use Treasury total outlays in nominal USD millions. Plot `e$history` over time and by month, with no fit. Ask which rule should win, whether the seasonal effect is a dollar amount or a proportion, and how quickly to respond. The choices are `season` = `"additive"` or `"multiplicative"` and `alpha` = .10 or .40. Record the student's specification and funding concern before showing errors.

**Check by hand.** Count months from the last published period to the target. Give only the rows needed for last year's benchmark. After a first attempt, use `h <- e$history` and `winters_components(h$outlays_millions,lead,season,alpha)` with the counted lead. Show only projected trend and season. The season is a dollar adjustment or a unitless factor. Wait for the student's arithmetic and units before showing the forecast. Trend and season rates stay .05 and .20.

**Compare at the same lead.** Run `b <- outlay_forecasts(e,season,alpha,backtest=TRUE)`. Compare `aggregate(cbind(mae=abs(error),covered,width) ~ model,b,mean)` on all 24 starts. Show one dated pair of errors. Check the sign of one by hand. Ask whether one extreme month drives the ranking. Use `outlay_forecasts(e,season,alpha)` to show both current estimates and ranges. Ask the student to choose `"year"` or `"winters"` and a reserve trigger. Never choose for them.

**Commit and return.** Build `rows <- outlay_event(e,season,alpha,pick)`. Save and link the worksheet and single live CSV as in [dated events](../../references/events.md). Include the student's reason and the dated statement source. On return, match the exact reported month. A positive error means spending exceeded the estimate. If pending, use the student's conditional funding rule and the historical check. No invented result, extra file or wait for publication.
