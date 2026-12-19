# Forecast the next eligible event

Open the activity with the [session guide](session.md). Work on the open history first. When the student is ready to forecast, find the next eligible event for their subject. Canvas handles dates and extensions separately. Never ask to access Canvas or collect a deadline. **The first Canvas submission must precede the event.** A local file cannot prove submission.

## Find the target

From the activity folder run `Rscript --vanilla "<plugin>/scripts/prepare.R"` yourself using the setup Rscript. Use no date argument. Show the subject, source, units, ID and earliest start or close with its time zone. Tell the student when to submit.

- For players, margin and alerts use the saved school. Append a quoted school name for a necessary substitute and explain the change. Keep the original school for historical work.
- For margin, ask whether the student submitted Homework 1. If yes, confirm `../players/evidence/live-forecast.csv` is the first attachment and pass `--hw1-submitted` before any school name. If missing or changed, restore the original attachment with the student. Otherwise, for a confirmed non-submission, use `--hw1-unsubmitted` even if a draft exists. Supply the flag on every margin run. If the status or game changes before the first Homework 2 upload, use `--refresh` with the updated flag, recompute and save the new draft. A later Homework 1 upload never changes a submitted Homework 2 forecast.
- For deposits check the latest Treasury history and the next five Treasury transaction dates after today Eastern. Submit before the first day begins.
- For monthly outlays use the next full calendar month. Submit before it begins in Eastern time. Count every step from the latest reported month, including any missing publication.
- For the project see the [market procedure](markets.md). Use the next eligible occurrence of the chosen question. Submit before trading can close, the target day can begin or the answer can become known, whichever comes first.

Read the local capture with `e <- open_event()`. Copy [events.R](../scripts/events.R), [event_results.R](../scripts/event_results.R), [game_tools.R](../scripts/game_tools.R) and [homework.R](../scripts/homework.R) into evidence with course.R. Source them in that order after course.R. Use the activity's other helpers as directed. For the project also follow the [market procedure](markets.md). Preserve the open history, including `data/observed.csv` when supplied. Report `e$source`, units, `e$issued_utc` and earliest possible start or resolution.

## Draft and submit

A local CSV is editable. To revise a choice before upload, recompute the affected rows and call `save_forecast(e,rows,reason,sources)` outside `evidence/analysis.R`. Use a one-sentence reason and dated citations. Show the student the exact target, event time, choices and forecast values. If the event has started or the question changes before submission, run `prepare.R --refresh` with the new selection if needed. Refit, review and save again. The previous CSV stays in place until that save. Never upload a rehearsal.

The student submits `evidence/live-forecast.csv` and `responses.md` together for homework, or just the CSV for the project checkpoint. Never submit for them. Saving does not establish submission. Once submitted, keep that exact file unchanged. If the status is unclear, ask before editing.

## Check the first upload

On return the launcher checks the saved CSV. Confirm it is the first attachment. If missing or changed, have the student supply the original and put it back in `evidence/`. Never recreate the original decision from fresh data. No other evidence file is needed to check a result.

For homework use `event_score()`. Show the public source and time, signed error, coverage or decision cost. A missing result, insufficient minutes or cancellation stays unscored. Ask for two sentences on Canvas with one number and revised or conditional advice. No second file. For the project follow the [market procedure](markets.md).
