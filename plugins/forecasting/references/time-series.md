# Federal receipts in Classes 09 and 10

Use the [session guide](session.md), [course.R](../scripts/course.R), [monthly.R](../scripts/monthly.R) and [receipts.R](../scripts/receipts.R) in the current activity. Keep the student's calculations, thresholds and interpretations separate from the computed evidence. Use only the provided monthly releases.

## Information by issue date

The month key marks an observation period. With the November statement in hand in December, the first target is already underway. Step 12 is one November total, not a year of receipts. Use nominal USD millions. Revised observations can differ from what the desk actually knew on each historical issue date. See the [statement release calendar](https://alfred.stlouisfed.org/release/downloaddates?rid=363&ff=txt).

| Activity | Issued after November report | Last month | Step 1 | Step 12 |
| --- | --- | --- | --- | --- |
| benchmarks | 2024-12-11 | Nov 2024 | Dec 2024 | Nov 2025 |
| receipts | 2025-12-10 | Nov 2025 | Dec 2025 | Nov 2026 |

Call `history <- receipt_history()`. The current activity supplies all training months through its November cutoff. Class 10 starts independently, even if the student missed Class 09.

## Evidence

Carry forward uses the last published amount at the origin. Same month last year uses the value twelve months before the target. Both use only the earlier history. In Class 10 add `receipt_fit(history)`, ordinary least squares with a linear monthly trend starting at zero in January 2000 and eleven indicators relative to January.

After the student's hand attempt use `engine <- if (kit$activity=="receipts") receipt_engine()` and `rows <- receipt_forecasts(history,engine)`. Prophet fits a changing slope and the same eleven month indicators at monthly dates, with built-in seasonal curves disabled. January is the reference. The difference from the regression can reflect both the slope changes and regularization. The alternative for machines without a Prophet binary is additive Holt-Winters, which updates level, trend and dollar effects at rates .20, .05 and .20. Its seasonal effects can change over time. Each fitted model adds its month contribution to the projected trend.

Use the following after the student specifies the earlier test.

    earlier <- receipt_forecasts(history, engine, backtest=TRUE)
    aggregate(cbind(mae=abs(error),mean_width=width) ~ model + horizon, earlier, mean)
    aggregate(covered ~ model + horizon, earlier, sum)

An origin is the last reported month. The 24 expanding starts end 12 observations before the last available month. Fit each rule using only observations up through that origin. Count step 1 and step 12 separately. Adjacent windows overlap. A signed error equals actual minus forecast. For each model and horizon use the absolute errors from the last 60 starts whose target was already reported. The 57th smallest defines the radius of the 95% empirical range. Preserve unrounded bounds, including negative values for discussion. Coverage counts inclusive bounds. Past errors need not describe future risks.

## Save for Canvas

The chosen model names must come from the student. Map their choices to `last`, `year` or, in Class 10 only, `regression` and the fitted `prophet` or `winters`. Given `rows` from the fixed issue and the student's `choice1`, `choice12` and `reason`, save once outside the replay.

    calendar <- subset(read.csv("data/receipts.csv"), split=="test")
    targets <- data.frame(date=calendar$month[c(1,12)])
    rows$selected <- rows$model == ifelse(rows$horizon==1, choice1, choice12)
    freeze(rows,"evidence/predictions.csv",c("model","date"),reason,targets)

Link the predictions and worksheet for Canvas by 9 p.m. on the day of class. The instructor scores the submitted rows offline. Run the [feedback check](../scripts/feedback.R) after saving. Show the two actual receipts and paired errors, then the new forecasts based on the latest published month. Keep forecast dates distinct.
