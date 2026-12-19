---
name: upset-alerts
description: Decision 614 Class 05 · Upset alerts. Screen logistic upset models with likelihood-ratio tests, select a constrained alert cutoff and score a school matchup.
---

# Class 05 · Upset alerts

Follow the [session guide](../../references/session.md) for `alerts/instructions.md`.

**R tools.** Use [game_tools.R](../../scripts/game_tools.R) for `alert_models()`, `cutoffs()`, `choose_cutoff()`, `probability_report()`, `alert_paths()` and `alert_card()`. Change `ratio` only for a separate sensitivity check. Keep the assignment rule for both saved files.

Use the train, development, test and observed CSVs in `data/`. Check the season cutoffs and tied-prior exclusion. The event is `focal_win=1` for the weaker prior record. The open 2025 comparison uses days 76–103.

**Before screening.** Ask which prior gap should matter most and which term might add little to the expanded model. Verify the pregame inputs. Demonstrate separation with the training cross-tabulation of `efg_gap < -16` against outcome. An indicator for a group with no upsets can drive its coefficient toward minus infinity even with full rank. Keep this example out of the candidates.

Offer training dates and opponents for `kit$options[[kit$school]]`. Give both shooting fractions for the student’s chosen game. After the student's gap calculation and explanation compare the QR rank of `model.matrix(~ efg_focal + efg_opponent + efg_gap, training)` before and after removing a redundant column. Distinguish an exact identity, separation and a weak slope.

**Screen on training only.** Use away as the reference venue throughout. Run `fits <- alert_models(training)`. Keep rate, shooting, four gaps plus venue (`four`), that fit with day (`day`) and the expanded model. Use `fits$day` for the conditional 30-day odds check. Show its day coefficient and uncertainty first.

Start with `fit <- fits$expanded`. It adds prior win gap, prior pace and shooting × venue to `day`. Ask which whole terms can be removed and why. Then display `drop1(fit, test="LRT")` in formula order with degrees of freedom, change in deviance and p. Treat venue and the interaction as blocks. Protect both main effects while their interaction remains. Wait for the student's next term or stop and reason. Refit only that deletion with `update(fit, . ~ . - term, data=training)` replacing term with the named formula term. Ask which surviving test might change before the first refit. Verify the same training rows and show new tests after each refit. Check the 5% stopping rule. Never automate the path or reveal a later test early. Keep intermediate results in the notes. Store the final refit as `fits$reduced` and compare its AIC with the expanded fit. Screening affects inference. Reserve 2024 for checking predictive value.

Retain prevalence, correlations, convergence, coefficients, odds ratios and intervals locally. Use `predict(fit, newdata, type="response")` for probabilities.

**Check before optimizing.** Show only raw TP, FP, TN and FN at .35 and .40 for the four-gap model on 2024 days > 75. Stop for the student's feasibility, precision, recall and cost check before computing winners. A tie at the cutoff flags a game. The objective is maximum catches at FP ≤ TP with nonempty alerts. Charge FP + 2 × FN for the cost comparison.

For each model and both 2024 windows (all and day > 75), run `choose_cutoff(cutoffs(y,p), ratio=1)`. Break ties by fewer false positives then higher cutoff. Report no feasible row and flag all-game workloads explicitly. Apply the all-season optimum on late dates too. Use `probability_report(y,p)` for Brier. Save detailed ROC and calibration comparisons for Class 06. Lead with the expanded and reduced comparison and the two windows. Keep other results available. A personal limit is an optional 2024 extension only.

**Decide.** Get the student's qualifying model, window and rationale. Explain why a later school game may not resemble the selected window. Keep all six model IDs `rate`, `shooting`, `four`, `day`, `expanded` and `reduced`. Set `pick` to the selected ID, `window` to `"all"` or `"late"` and `origin <- max(dev$date)` across 2024. Apply the chosen cutoff unchanged in the historical test and the live forecast.

Read `data/observed.csv` with the 2025 test rows by game ID. Use `alert_paths` for all six strategies. Compare the development rule with hindsight on dates 76–103. The selected threshold stays fixed. No hidden results.

Follow [dated events](../../references/events.md) to prepare the next scheduled ESPN game between teams with unequal prior win rates. If a substitute school is needed, keep the original school for the historical work. Show `event_game(e,team)` and confirm which team has the lower prior rate. Compare both teams and the school's side. Use `scout_event(e,team,pick,window)` with rate, shooting, four, day, expanded or reduced and all or late. Check the chosen threshold is feasible. The single live CSV includes the model coefficients. Include the student's interpretation and sources.

**Live check.** Use the latest fixture and prior result as dated context. On return show the saved weaker side’s win indicator, squared probability error and cost of the saved alert. Distinguish a missed win from a false alert. Follow [dated events](../../references/events.md) automatically. If pending, preserve the first call and check again on return.
