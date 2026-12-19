---
name: weather
description: Decision 614 Class 01 · Find the nearest qualifying NOAA station to a city or choose a station by ID, explore seasonal patterns, and compare mean and trend forecasts of March 17 highs.
---

# Class 01 · Weather Forecasting

Follow the [session guide](../../references/session.md) for `weather/instructions.md`. Begin in class. Use [weather.R](../../scripts/weather.R) from the installed plugin. The seven numbered questions go in `responses.md`. The earlier charts and final station comparison are for discussion.

## Choose the station

Run the launcher for `weather` first. If it reopens a station, name it and continue there. Otherwise use the student's requested city or station. If neither was given, ask. Durham, NC is the example.

- For a city, run the launcher with the city and state or country as one quoted argument, for example `weather "Durham, NC"`. It uses the GeoNames city center in the class materials and great-circle distances to every qualifying NOAA station worldwide. Report the closest station’s name, ID and distance. Explain if the nearest station is far away. Show all ties. For Durham, NC the worked example is Raleigh–Durham International Airport (RDU, USW00013722).
- If several cities match, ask which one. If none match, check spelling and region or use confirmed city-center coordinates, for example `weather "35.99403,-78.89862"`. Never guess a location or silently substitute RDU. For a station name use `weather "station:Berlin"`. An exact ID can identify any qualifying station in `course/stations.json`.
- Explain eligibility if asked. Each station has at least 99.9% of daily high–low pairs in 1961–2025, at most one missing pair per month, no high below its low, all 65 March 17 pairs and a reported March 17, 2026 high. Missing rain or snow does not disqualify it. Do not reveal the high or model results.

Wait for the student’s choice. Only then run `weather STATION_ID` to save it. An ineligible ID requires a new choice. Keep the saved station for every chart, fit, forecast and check in Questions 1–7.

## Begin with one observation

Identify the station, NOAA source and download date or label the dated fallback. Keep the historical replay fixed at 1961–2025, including leap days. Ask what the student expects for long-term warming and for March 17, and why. Show the header, one raw row with both temperatures and its units. Stop before calculating.

Copy the helper into `evidence/`. In `evidence/analysis.R`, after the session setup, use `source("evidence/weather.R")` and `raw <- read.csv("data/weather.csv")`. Link the CSV. Compare the text record with the binary numbers R uses for arithmetic. Wait for the student’s conversions before running `daily <- weather_daily(raw)`. Check the rounded high, low, precipitation and snow for that same date. If precipitation or snowfall is unavailable, practice the missing conversion with the RDU row for January 21, 1961 (`PRCP` 13, `SNOW` 30). Keep this example separate. Leave missing observations blank.

Trace the row number, date and switch at January 1, 1989. Show how padding month and day with zeros preserves calendar order when sorting `MONTHDAY` and `YEARMONTH` as text.

## Explore the seasons

Have the student specify the grouping, measures and averaging operation before showing each view from `weather_explore(daily, kit$station)`. Average only days with both temperatures. Use the corresponding tables and pages of `evidence/seasonality.pdf` in order.

- Ask why to average daily highs and lows within each month instead of summing them. Look for recurring patterns, unusually warm or cold runs, the last few years and possible trends in monthly averages. Separate explanations from evidence of cause.
- Compare typical highs and lows by calendar day. Discuss the gap, extremes, their timing and consistency of changes across seasons before and since 1989. A 10-day moving average is optional.
- Work the 58°F example in the brief. Wait for the student’s check on their own day. Use the midpoint of the two rounded temperatures. Daily heating and cooling degree days are the positive parts of 65 minus the midpoint and the midpoint minus 65, respectively. Average them only after computing them for each day. Compare the hottest and coldest periods at this station.
- Have the student compare annual average highs and lows with March 17 alone. Show each equation, R² and slope test. Ask how many one-year changes separate the endpoints. Distinguish change in °F, fraction of variation explained and statistical significance. Ask why the signal could vary by season and why individual days are noisier.

## Compare the two forecasts

Ask for the response, predictor, training years and target. Use `z <- weather_sample(daily)`. Check one March 17 high and low against the daily file. Keep 65 observed pairs and nine empty pairs for 2026–2034. Fit only the highs with `fits <- weather_models(z)`.

**Questions 1–3.** Show the two coefficient tables, residual standard errors, R² and the two-sided 5% slope test. Supply enough digits for a calendar-year calculation. Ask the student to reconcile the indexed chart with the year coefficient. Index 1 denotes 1961. Contrast the trend test for annual average highs. Ask how large the difference in typical errors is relative to the spread of the highs.

**Questions 4–5.** Get both hand forecasts and the gap before showing R’s predictions. Retain at least eight significant digits for the slope and intercept. Then run `weather_report(z, fits, kit$station)` and `rows <- weather_forecasts(z, fits)`. Link `evidence/fitted.csv`, `evidence/forecasts.csv` and `evidence/diagnostics.pdf`. Compare actual highs with fitted values by year, then inspect the nine forecasts per model. Have the student identify the trend limits for one 2026 high and explain why those differ from the limits for its fitted mean.

Wait for the student's own `pick` (`mean` or `trend`) and `reason`. Save once, outside the replay script. If already saved, use the existing file.

```r
rows$selected <- rows$model == pick
freeze(rows, "evidence/predictions.csv", c("model", "date"), reason,
       data.frame(date = "2026-03-17"))
```

## Check the result

**Question 6.** From the activity folder run `Rscript --vanilla "<plugin>/scripts/feedback.R"`. Show the selected station’s NOAA high for March 17, 2026 first. Identify any fallback or revision. Have the student calculate actual minus forecast in °F, compare absolute misses and check both individual intervals. Then check their work. Save the station comparison for after Question 7.

**Question 7.** Have the student use the residual table and plots for both models. Look for patterns over time, changing spread against fitted values and departures from a straight line on the normal quantile plot. Ask what each display can and cannot show when the fitted value is constant.

## Discuss the comparison

Before showing the table from `weather_comparison(kit)` in the feedback output, ask which model the student expects to do better across stations and why. Explain one forecast for 1991 using only 1961–1990, then advance each cutoff one year through the 2025 forecast. Compare mean absolute errors in °F on the same station-years for each model. Discuss March 17 highs and annual average highs separately, first at the selected station and then across all qualifying stations with equal weight per station. Count wins by comparing each station’s two mean absolute errors. Ask how station density and the need for a long record affect what these results say about the world. Let the results determine the conclusion.

Show the selected station’s latest reading with its date, units and source. Ask which model the student would use for the next March 17. On return recheck the same saved station and date, including a still-pending result. Preserve the original forecasts. For an optional date, subset the same training days in R and label the sample size, especially for February 29. Keep this exploration separate. Link only `responses.md` and `evidence/predictions.csv` for one Canvas submission by 9 p.m. on class day.
