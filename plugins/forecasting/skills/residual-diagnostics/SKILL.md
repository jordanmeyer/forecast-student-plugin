---
name: residual-diagnostics
description: Decision 614 Class 07 · Residual diagnostics. Practice a cold residual reading, compare team orientations and test an influence claim after an independent attempt.
---

# Class 07 · Residual diagnostics

Follow the [session guide](../../references/session.md) for `practice/diagnostics.md`. This exercise is optional when class time is short. Start at Question 11 even if this is the first launch or earlier answers are on paper. No transcription is needed.

**R tools.** Use [game_tools.R](../../scripts/game_tools.R) `school_games()` to align Duke margins and gaps. Use `lm()`, `residuals()` and `cooks.distance()` for an influence check.

## Diagnostic

Open `diagnostics.md`. Work in `evidence/diagnostics/`. Ask for a prior gap. Use `school_games(games,150L)` on `data/games.csv` to orient Duke margins and gaps, or use the Treasury series from `data/treasury.csv`.

Show a numbered residual trace without interpretation or caption. Use the ordered Duke fit or a fresh Treasury outlay regression on its 12-month lag. If familiar, use the other. Withhold the source until after their reading. The student chooses a point to omit or another diagnostic and a result that would change their mind. Only then reveal the caption, units and order. Run the check, pairing the original and new evidence in `exhibit.pdf` in the diagnostic folder. Ask what changed. Ask the student to explain what a comparison with and without the observation establishes. Keep the original attempt and stop.

## Optional checks on request

Give two raw games from `data/games.csv`, Duke focal in one and opponent in the other, with game ID, date, teams, units and direction. Wait for the student to trace both games from Duke’s perspective. Then use `school_games(games,150L)` to put both margin and gap in Duke's direction. Fit each simple regression on the same games before and after reorientation. Give slope and standard error before p-values or intervals. After the estimate compare ordinary slope intervals and mean and prediction ranges at one observed gap. Count flipped rows and repeated opponents. Flag small-sample and repeated-team limitations. Only afterward, if the student asks to revisit their own beta fit, offer the same diagnostic as an optional comparison. Reopen the original company and window. Keep prices private and preserve the first exhibit. Keep the hotel transfer independent until the student's attempt. Leave exam materials closed.

To check direction, use [event_results.R](../../scripts/event_results.R) and `school_snapshot(list(school="Duke",options=list(Duke=150)))`. On the latest final, show the same margin from each team's side. Keep these numbers separate from the 2017 estimates. Skip the illustration if no score is available.
