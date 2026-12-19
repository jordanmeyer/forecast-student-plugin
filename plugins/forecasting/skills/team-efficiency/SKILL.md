---
name: team-efficiency
description: Decision 614 Class 03 · Team efficiency. Investigate game pace, possessions, partial F tests and successive refits before comparing 2024 margins.
---

# Class 03 · Team efficiency

Follow the [session guide](../../references/session.md) for `efficiency/instructions.md`.

**R tools.** Use [game_tools.R](../../scripts/game_tools.R) for `margin_models(training)$full`, then `update()` and `drop1(..., test="F")` for each student-chosen step.

Use `data/efficiency.csv`. Identify games involving `kit$options[[kit$school]]` on either side for individual examples. Offer dates and opponents from the season ending in 2023, including late 2022 for the student to choose from. Fit and compare on all schools. Set aside the visible 2024 results until the student's local decision.

**Plan.** Ask which of the three extras might duplicate other information and why. Get MAE or RMSE and the minimum useful gain in points. Give both teams' FGA, OR, TO and FTA plus signed margin for a student-selected 2023 game involving their school on either side. Keep all calculations in focal units and ask which side the margin favors. Wait for the reconstruction and two conversions. Check `possessions` against the average of both sides' FGA − OR + TO + 0.475 × FTA. Ask what was knowable before tip-off.

**Screen on 2023 only.** Check the row count and use all 2023 rows throughout. Fit `base <- margin_models(training)$full` and `fit <- update(base, . ~ . + win_pct_gap + prior_pace + efg_gap:venue, data=training)`. Name the reference venue. Show the strongest absolute pairwise correlation among numeric predictors, the signed value and their variance inflation factors (VIF). For each use 1 / (1 − R²) from regressing its design column on the remaining nonconstant columns with an intercept. Check residuals versus fits.

Ask the student to name the eligible terms before showing tests. Keep base terms fixed. From `drop1(fit, test="F")` show partial F, degrees of freedom and p for the remaining extras in formula order. Test the entire interaction together. Show adjusted R². Wait for the student to name each removal or stop. Refit on the same rows and repeat the tests. Never automate the path or suggest a deletion. Check the stop against the 5% rule. Have R keep the full sequence with tests and adjusted R² locally. The student explains the first removal and the stopping decision. Treat data-driven p-values as screening evidence.

**Independent choice.** Preserve the rule-selected fit. The student may endorse it or change one extra term, keeping the base terms and treating the interaction as a block. Ask why before showing any 2024 result. If changing the model, use `update()` with the same 2023 rows and show which terms changed. Keep the preferred model as `fit`.

Fit the base terms to `100 * margin / possessions`. Rank all 2023 games before filtering by school. Use `rank(-margin)` and `rank(-100 * margin / possessions)` with average ranks for ties. Each rank describes the focal team, which may be the student’s opponent. Get the student's retained terms and reason in `responses.md` before using 2024.

**Check after the choice.** On identical 2024 games, compare the base, expanded, first refit, rule-selected, preferred and per-100 models. Convert the per-100 forecast using only `prior_pace / 100`. Combine identical fits under both labels. For one dated game involving the selected school, show the game ID, actual margin, base and preferred forecasts and their signed errors (actual minus predicted) from the school’s side. Reverse the signs together when the school is the opponent.

For Question 5 put the saved expanded fit and its first refit without `prior_pace` side by side in the exhibit. Both retain the win percentage gap and the full interaction. Have R compute two gains for both MAE and RMSE before rounding. Use base minus preferred for the overall gain and without pace minus with pace for pace alone. A negative gain is a cost. Show both errors and gains in points to four decimals. Ask the student to judge the threshold and the value of collecting pace on their chosen measure only. Accept a rounded explanation.

**Use the model now.** With game_tools.R loaded, source [event_results.R](../../scripts/event_results.R) and [feedback.R](../../scripts/feedback.R). Run `efficiency_today(kit,base,fit)` with the student’s preferred fit. Show the last completed margin against both reconstructions from the school’s side with source and time. If the next tipoff is pending, name the matchup and recheck on return. Show projections only once ESPN confirms a future tipoff. Keep the first forecast locally and check that game’s final and both signed errors on return. If a fixture or prior is unavailable, keep the 2024 comparison. No grade depends on the schedule.

**Submission.** In `evidence/exhibit.pdf` pair the comparison with a 2023 rank shift involving the same school. Label both teams, the focal team being ranked and the number of games. The highest signed margin ranks first on each scale. Ask whether the gain over base cleared the original hurdle and when prior pace could fail. Have the student explain the rank shift in the worksheet. Link `responses.md` and `evidence/exhibit.pdf` for one Canvas submission by 9 p.m. on the day of Class 03.
