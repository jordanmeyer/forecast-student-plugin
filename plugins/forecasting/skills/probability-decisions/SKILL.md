---
name: probability-decisions
description: Decision 614 Class 06 · Reopen Class 05 win forecasts. Check confusion counts, ranking, calibration and costs on the saved rules.
---

# Class 06 · Probability decisions

Follow the [session guide](../../references/session.md) for `win-lab/decisions.md`. Resume at Question 7 in the Class 06 section of the same worksheet. Use [game_tools.R](../../scripts/game_tools.R) for `win_models()`, `cutoffs()` and `probability_report()`. Class 05 collected the worksheet and forecasts on Canvas. This discussion uses the saved work without another upload.

**Recover the commitment.** Read `evidence/predictions.csv`. Name the selected model and both cutoffs. If missing, use the [Class 05 instructions](../win-probability/SKILL.md) to obtain the model, two cutoffs and reason from the student using only 2019, then freeze both fits’ 2020 probabilities. Run the installed [feedback check](../../scripts/feedback.R) again for a fresh comparison. The check reopens the first upcoming game in `evidence/current-example.csv`, even if the team has played again. Compare the original probability, Brier score and both policy costs only on an exact ESPN final. If pending, changed or unavailable, keep the call open. A fresh matchup is separate. The example stays local and ungraded.

**Inspect counts first.** Show only TP, FP, TN and FN at .50 from the main fit on 2019. Wait for the student's four rates, cost and direction predictions. Check recall, specificity, precision and negative predictive value with their denominators. A zero denominator gives an undefined rate. Run one `cutoffs(y,p)` sweep on the 2019 main model. Check ties as alerts. Ask what a capacity limit would change. Preserve the saved policies.

**Explain the 2020 costs.** Join only the saved probabilities and `focal_win` by game_id. Use `probability_report(y,p)` and `cutoffs(y,p,grid=c(equal,double),miss_cost=k)` with the two saved cutoff values and k = 1 and 2. Show both thresholds under each cost on identical rows. In `evidence/exhibit.pdf` put both models’ Brier scores, AUC and costs beside the chosen model's ROC curve. Label the axes false positive rate (1 − specificity) and recall. Mark both locked policies. Keep further ROC comparisons optional.

**Compare reliability.** For the main model show the 2020 counts, average predictions and win fractions for (0.4,0.5] and (0.7,0.8]. Have the student reconstruct one observed fraction and compare it with the mean forecast. Ask how much one reversal moves each rate. Wait for their numerical attempt and ranking argument before discussing the sparse bin. For a follow-up, confirm the student's exact boundaries first and show counts by venue. An empty group has no observed rate.

**Optional after checking.** Compare a 2019 linear probability fit with the same main effects. Count 2020 predictions outside [0,1] and compare squared errors before and after clipping to the logistic score. Only valid probabilities can enter `probability_report()`.
