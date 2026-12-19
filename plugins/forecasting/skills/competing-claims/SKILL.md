---
name: competing-claims
description: Decision 614 Class 07 · Competing claims. Reopen the Class 04 Midterm Practice worksheet, audit a flawed validation and test one disagreement in the debrief.
---

# Class 07 · Competing claims

Follow the [session guide](../../references/session.md) for `practice/debrief.md`. Start at Questions 8–10 even if this is the first launch. The student may have completed Questions 1–7 on paper. Leave those spaces blank in that case. Each card is the corresponding page of `cards/1-questions-and-exhibits.pdf`.

**R tools.** Recover the original fits with `m <- practice_models("data")` from [practice_cards.R](../../scripts/practice_cards.R). Give `update()` its source rows explicitly. For card 3 use `update(m$changes, data=m$delta, subset=size != 0)`. For card 5 set `i <- which.max(cooks.distance(m$effects))` and use `update(m$effects, data=m$games, subset=-i)`.

## Audit the proposed evaluation

Open `debrief.md`. Use `evidence/debrief/`. With the student's chosen rate (ast or pts), run `player_audit(m$players, rate, "random")`. Initially show only the random split counts and the lagged and augmented MAEs. Ask the student whether they could use the proposed method at the actual decision date. Do not supply the fault, the proper split or a verdict until they have specified a correction. For an excluded player use the raw CSV, which includes players below 200 minutes.

After the Question 9 design, check training seasons and when minutes become known. Use `audit <- player_audit(m$players, rate, "2020")`. Have the student pick a test player. Match the athlete ID to the 2019 row in `m$players`. Show the 2019 raw count (`assists` or `points`) and minutes alongside the 2020 actual rate and fitted prediction (`actual` and `lagged` in `audit$test`). Label both rates per 40. Withhold the prior rate, carry-forward forecast and errors until the student computes the prior rate and fitted forecast’s absolute error by hand.

Check the arithmetic, then compare carrying the prior rate with the lagged fit on identical players. Report the prespecified loss and eligible count. Keep the augmented model as an explicitly infeasible diagnostic. Never select a specification on these test outcomes.

## Debrief

Wait for a competing claim, criterion and test on one card. For card 3 difference consecutive log levels before filtering on changed offerings. Compare slopes with intercepts. For card 4 use player ID and exact years with 200+ minutes each, fitting both one- and two-lag models on the same complete rows through 2019. Check the same eligible 2020 players. For card 5 identify the largest Cook's distance in the original fit and compare shooting slopes and intervals with and without that game. For card 6 use the same linear trend with either three repeating positions or twelve month effects. Fit up to December 2014 and score January 2015 through December 2018 without updating.

Show one paired comparison in `evidence/debrief/exhibit.pdf`. Have the student defend the decision and add a correction or confirmation beside the original answer on paper or in the worksheet. Check another dispute only on request. Leave the midterm closed.

Anchor the timing audit in the most recent Duke box. Use [event_results.R](../../scripts/event_results.R), `games <- school_snapshot(list(school="Duke",options=list(Duke=150)))` and `player_snapshot(games)`. Which minutes could a scout actually use before the next tip? If unavailable, point to the date in the original file. Keep this within the existing audit.
