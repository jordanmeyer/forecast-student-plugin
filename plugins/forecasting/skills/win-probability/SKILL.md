---
name: win-probability
description: Decision 614 Class 05 · Compare win-probability curves and commit a model and two policies. Check the saved policies and apply them to a current game.
---

# Class 05 · Win probability

Follow the [session guide](../../references/session.md) for `win-lab/instructions.md`. Use [game_tools.R](../../scripts/game_tools.R) for `win_models()`. The Class 06 section shares this worksheet. Stop at Question 6 for the Class 05 submission. Leave Questions 7–10 for the next meeting.

**Start from groups.** Both seasons are in `data/games.csv`. Use 2019 through the choice of rules. Ask who wins when `focal_win=1`, how to band `efg_gap` and which band and venue should lead. Use the student's bands for 2019 rates and counts by home, away and neutral, showing sparse and empty cells. Wait for a contrast before discussing slopes.

**Check estimates.** Use `win_models(training)` for the common slope and interaction, with away as reference. Show the two sets of fitted curves over observed ranges. Include coefficient estimates, standard errors and uncertainty for venue terms. Demonstrate only the supplied zero log-odds example. Wait for the student's neutral-site probability, odds multiplier and explanation. Compare venues at a gap with support in both groups. Ask how the conclusion might change with less extreme gaps.

**Price each error.** Have the student compare the expected costs at 40% and choose a model and two cutoffs. Correct decisions are free. A false alert costs one unit and a missed win costs one or two. Wait for the student's cutoffs and reasoning. Keep the full threshold sweep, confusion table, calibration and ROC comparison for Class 06.

**Save the Class 05 forecasts.** Take only IDs and predictors from the 2020 rows. Use `predict(..., type="response")` for each fit. Freeze both models’ 2020 probabilities as `prediction` in `evidence/predictions.csv` keyed by model and game_id with `targets=checking["game_id"]` from the original 2020 rows. Use model IDs `main` and `interaction`. Include logical `selected`, `origin="2019"`, `units="probability"` and cutoffs `equal` and `double` on every row. Link the worksheet and predictions for one Canvas submission by 9 p.m. on the day of Class 05. Immediately run the installed [feedback check](../../scripts/feedback.R) from win-lab. Show one 2020 game’s forecast and result, both models’ Brier scores and the total cost of each saved policy. Point to one decision the student can explain. Show the 2019 fit on the latest final and next eligible game for the saved school (Duke as an illustration if no school is saved). Identify the weaker side, distinguish a reconstruction from a forecast and check venue. Save the detailed threshold sweep and Questions 7–10 for Class 06.
