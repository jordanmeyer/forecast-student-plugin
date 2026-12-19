---
name: tax-deposits
description: Decision 614 Class 03 · Forecast five daily tax deposits with weekday effects, a seven-day lag and a fallback. For monthly receipts use Cash Benchmarks or Seasonal Receipts.
---

# Class 03 · Tax deposits

Follow the [session guide](../../references/session.md) for `calendar/instructions.md`. Use [cash-calendar.R](../../scripts/cash-calendar.R) for the three methods.

**Practice first.** Wait for the student's oral attempt. Friday's 130 is the previous row, published on Monday. Thursday's 105 is the latest deposit public by Sunday evening. Monday's 100 is the seven-day lag. Removing January 5 leaves that lag missing. Ask for the weekday prediction, reference (1–5 for Monday–Friday), time scale (day or year) and policy for a missing lag (calendar or unavailable).

Split `data/withholding.csv` into the complete `split=="train"` archive (`history`) and five test dates (`dates`, as Date). Use `practice <- cash_practice(history,dates,dates[1]-1L,ref,ref,fallback)`. Each plan uses reports published by the previous evening Eastern. Keep the last pre-window deposit in the archive for scoring only. Show the cutoff and last available deposit from `practice$paths`. Both regressions require an exact published seven-day lag. Report `nrow(practice$training)` retained and `practice$excluded_training` excluded. Give the chosen coefficients, time index, weekday and a dated available lag. Wait for both substitutions. Change the reference for the other time scale and refit on identical rows. Compare the two codings. Use `data/observed.csv` to check one signed miss and its effect on available cash.

Summarize `practice$recent` for the eight preceding windows. Keep the chosen calendar coding, lag regression and lag copy. Show one compact table. Use `cash_accuracy()` for dates served and, on common dates, MAE, misses and the count of negative lower limits (`negative_lower`). Average `upper - lower` on those same dates. The copy rule's approximate 95% range extends 1.96 times the root mean squared training difference on each side.

**Questions 3–4.** Show two aligned plots of training residuals against `practice$training$date` with zero lines and weekdays marked. Use `resid()` on the chosen calendar fit and `last_week_regression` in `practice$fits`. Keep the 40 forecast errors separate. Ask the student for one symptom, timely predictor and availability point per regression.

**Live decision.** Only when ready to forecast, follow [dated events](../../references/events.md). Confirm the latest public deposit in millions, source and time. Check `e$dates` are the next five Treasury transaction dates after today Eastern. Skip weekends and Reserve Bank closures. A Friday before a Saturday holiday counts. Use only published observations in `e$history`. Keep a missing value distinct from zero. Run `cash_week(e$history,e$dates,ref,ref,fallback)` and show the retained and excluded counts again. Ask which rule to rely on, any exceptions and what a shortfall would mean. Ask how a negative lower limit affects the cash they would count on. After their answer, distinguish a wide prediction interval from a cash outflow. Keep the original bounds for saving and scoring.

Call `deposit_event(e,models,reference,scale,fallback)` with five choices in date order from the chosen `calendar_day` or `calendar_year`, `last_week_regression` and `last_week_copy`. Check one finite choice per date and save the student's reason and dated sources. Submit before the first target day begins in Eastern time.

**Return.** Use the first uploaded CSV and `cash_feedback(event_score())`. Start with the five selected rows. For each published date show the chosen rule, any fallback, the signed miss in USD millions (actual minus forecast) and whether the interval covered. Count coverage over **all published choices**, including dates another method skipped. Discuss any cash shortfall. List pending dates separately and recheck on return. Compare the three methods’ service out of five and their MAE only on published dates served by all three.
