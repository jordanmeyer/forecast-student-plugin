# Supply published history only. Missing seven-day lags include holidays and unpublished reports.
cash_week <- function(history, targets, day_reference=5L, year_reference=3L,
                      fallback=c("calendar","unavailable")) {
  fallback <- match.arg(fallback)
  history$date <- as.Date(history$date)
  targets <- as.Date(targets)
  dates <- c(history$date, targets)
  weekday <- as.integer(format(dates, "%u"))
  stopifnot(all(diff(dates)>0), all(weekday<=5), all(is.finite(history$withheld_millions)))
  d <- data.frame(date=dates, y=c(history$withheld_millions, rep(NA_real_,length(targets))),
      prior=history$withheld_millions[match(dates-7L,history$date)],
      day=as.numeric(dates-history$date[1L]), weekday=factor(weekday,levels=1:5))
  d$weekday_day <- relevel(d$weekday, as.character(day_reference))
  d$weekday_year <- relevel(d$weekday, as.character(year_reference))
  d$year <- d$day/365.25
  used <- d[!is.na(d$y) & !is.na(d$prior),]
  new <- tail(d,length(targets))
  fits <- list(
    calendar_day=lm(y ~ day + weekday_day, used),
    calendar_year=lm(y ~ year + weekday_year, used),
    last_week_regression=lm(y ~ prior, used))
  bounds <- lapply(fits,predict,newdata=new,interval="prediction")
  # The copy benchmark uses the training root mean squared difference without bias correction.
  width <- qnorm(.975)*sqrt(mean((used$y-used$prior)^2))
  bounds$last_week_copy <- cbind(fit=new$prior,lwr=new$prior-width,upr=new$prior+width)
  paths <- do.call(rbind,lapply(names(bounds),function(id) {
    p <- bounds[[id]]
    missing <- is.na(p[,"fit"])
    if (fallback=="calendar") p[missing,] <- bounds$calendar_day[missing,]
    data.frame(model=id,date=targets,prediction=p[,"fit"],lower=p[,"lwr"],upper=p[,"upr"],
               fallback=ifelse(missing,fallback,"none"))
  }))
  list(fits=fits, paths=paths, training=used, targets=new, excluded_training=nrow(history)-nrow(used))
}

# Use the complete reporting calendar for practice. Each deposit appears on the next report date.
cash_practice <- function(history, targets, issue_date, ..., before_release=FALSE) {
  history$date <- as.Date(history$date)
  targets <- as.Date(targets)
  first <- targets[1]
  issue_date <- as.Date(issue_date)
  stopifnot(length(targets)==5L, max(history$date)<first, issue_date<first)
  published <- c(history$date[-1],first)
  replay <- function(dates) {
    issue <- issue_date-as.integer(first-dates[1])
    past <- history[published<=issue-before_release,]
    week <- cash_week(past,dates,...)
    week$paths$issue_date <- issue
    week$paths$last_report_date <- max(past$date)
    week
  }
  practice <- replay(targets)

  # Score the eight newest nonoverlapping windows starting on the same weekday.
  starts <- which(as.integer(first-history$date) %% 7L == 0L)
  windows <- list()
  end <- nrow(history)+1L
  for (i in rev(starts)) {
    if (i+4L>=end) next
    future <- history[i+(0:4),]
    out <- replay(future$date)$paths
    out$actual <- future$withheld_millions[match(out$date,future$date)]
    out$error <- out$actual-out$prediction
    windows[[length(windows)+1L]] <- out
    if (length(windows)==8L) break
    end <- i
  }
  stopifnot(length(windows)==8L)
  practice$recent <- do.call(rbind,rev(windows))
  practice
}

# All dates count toward desk coverage. Only published dates served by every model count for accuracy.
cash_accuracy <- function(paths) {
  stopifnot(all(table(paths$model,paths$date)==1L))
  omit <- paths$date[!is.finite(paths$actual-paths$prediction)]
  do.call(rbind,lapply(split(paths,paths$model),function(p) {
    x <- p[!p$date %in% omit,]
    error <- x$actual-x$prediction
    published <- sum(is.finite(p$actual))
    data.frame(due=nrow(p),offered=sum(is.finite(p$prediction)),fallbacks=sum(p$fallback=="calendar"),
               published=published,pending=nrow(p)-published,scored=sum(is.finite(p$actual-p$prediction)),
               common=nrow(x),bias=mean(error),mae=mean(abs(error)),
               missed=sum(x$actual<x$lower | x$actual>x$upper),negative_lower=sum(x$lower<0))
  }))
}

# Every published choice counts toward plan coverage, even on dates a competing rule skipped.
cash_feedback <- function(x) {
  plan <- x[x$selected,]
  plan <- plan[order(plan$date),]
  published <- is.finite(plan$actual)
  fields <- c("date","model","fallback","prediction","lower","upper")
  message("Your cash plan · USD millions · error = actual minus forecast")
  if (any(published)) {
    print(plan[published,c(fields,"actual","error","covered")],row.names=FALSE)
    message("Your intervals covered ",sum(plan$covered[published])," of ",sum(published)," published deposits.")
  }
  if (any(!published)) {
    message("Pending deposits · ",sum(!published))
    print(plan[!published,fields],row.names=FALSE)
  }
  methods <- cash_accuracy(x)
  common <- methods$common[1]>0
  message("Methods · dates served out of five · ",
          if (common) "MAE in USD millions on common published dates" else "no common published dates yet")
  print(methods[c("offered","fallbacks","scored","common",if (common) "mae")])
  checked <- which(!is.na(plan$retrieved_utc))[1]
  if (!is.na(checked)) message("U.S. Treasury · ",plan$retrieved_utc[checked],"\n",plan$source[checked])
}
