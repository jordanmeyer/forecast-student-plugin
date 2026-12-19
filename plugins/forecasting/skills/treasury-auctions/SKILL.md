---
name: treasury-auctions
description: Decision 614 Class 04 · Compare dollar and log forecasts of Treasury bids over two periods and interpret elasticity, retransformation and extrapolation.
---

# Class 04 · Treasury auctions

Follow the [session guide](../../references/session.md) for `auctions/instructions.md`. Use [auctions.R](../../scripts/auctions.R) with `d <- read.csv("data/auctions.csv")`. Work in dollars and natural logs.

**Plan the comparison.** Use illustrative bids of $240B, $240B and $300B. Compare the $240B median (MAE $20B, RMSE $34.6B) with the $260B mean (MAE $26.7B, RMSE $28.3B). Ask which loss suits the desk, what is known at announcement and what a 10% increase might do before showing results. Use `windows <- auction_windows(d)` and `fits <- auction_models(d,windows$fall)`. Use only `fits$training` through August 25, 2025 for Questions 1–4. Show the offering sizes and their frequencies. Let the student pick an observed size. Keep all later observations, fits and diagnostics out of the decision.

**Check the calculation.** Show both coefficient tables, bids versus offering, and residuals against fitted values and time. Give the log coefficients to sufficient precision and `predict(fits$logs, data.frame(offering_dollars=84e9), interval="prediction")` in log units. Wait for the percentage, dollar and interval calculations. Then check the retransformation and unequal distances. Compare the student's size, $84 billion and $120 billion with training support. The training smearing factor shifts only the log mean point. Both log rules share the same individual interval.

**Save one rule.** Ask what might move both issuance and bids. Wait for the student's method (`level`, `log_median` or `log_mean`), reason and residual evidence in Question 4. Only then refit for the recent ten using all earlier auctions, including fall 2025. Keep the same choice for both periods. Save once outside the replay script.

```r
forecasts <- transform(auction_backtest(d), selected=model==pick)
targets <- do.call(rbind, windows)[c("date","cusip")]
freeze(forecasts,"evidence/predictions.csv",c("model","date","cusip"),reason,targets)
```

**Evaluate.** Run `Rscript --vanilla "<plugin>/scripts/feedback.R"` from the activity folder. Compare the offering sizes in each period with their earlier frequencies. As in Stock Beta, ask whether each 95% slope interval includes one. Proportional bids imply one, while the default coefficient p-value tests zero. Inclusion is consistent with proportionality, without proving it. Show training and forecast errors in billions for both periods and the dated inputs for one signed miss (actual minus forecast) and coverage check. Wait for the student's check. Ask what the sizes let them claim and which method they would use now.

**Apply.** For the next announced offering, if available, reuse the equations that forecast the recent ten. Show the last auction date used to fit them (`origin`) separately from the latest completed auction. The local `evidence/current-example.csv` preserves that cutoff, all three predictions and the original selection. Compare the student's final preference with that selection. Recheck the same date, CUSIP and offering on return. Leave any unmatched result pending. This example is ungraded. Link only `responses.md` and `evidence/predictions.csv` for one Canvas submission by 9 p.m. on class day.
