receipt_engine <- function() {
    if (requireNamespace("prophet",quietly=TRUE)) "prophet" else "winters"
}

# Explain the training fit. Only the separate rolling forecasts measure future errors.
receipt_components <- function(history,engine,horizon=NULL) {
    y <- history$receipts_millions
    parts <- switch(engine,prophet=prophet_components(history$month,y,horizon),
                    winters=winters_components(y,horizon))
    if (!is.null(horizon)) return(data.frame(horizon,parts))
    # Holt-Winters uses the first cycle for initialization.
    h <- tail(history,nrow(parts))
    data.frame(month=h$month,actual=h$receipts_millions,parts,
               adjusted=h$receipts_millions-parts$season,remainder=h$receipts_millions-parts$prediction)
}

receipt_forecasts <- function(history,engine=NULL,backtest=FALSE,issued_on=NULL) {
    models <- c("last","year")
    if (!is.null(engine)) {
        stopifnot(length(engine)==1L,engine %in% c("prophet","winters"))
        models <- c(models,"regression",engine)
    }
    rows <- monthly_forecasts(history$month,history$receipts_millions,c(1L,12L),models,backtest)
    if (!backtest) {
        dates <- c("2024-11-01"="2024-12-11","2025-11-01"="2025-12-10")
        rows$issued_on <- if (is.null(issued_on)) dates[[rows$origin[1]]] else issued_on
    }
    rows
}

# Each lab has its own as-of history. No prior worksheet or outcome file is needed.
receipt_history <- function() {
    data <- read.csv("data/receipts.csv")
    stopifnot(all(is.na(data$receipts_millions[data$split=="test"])))
    data[data$split=="train",]
}

# This optional comparison rolls the student's choices forward without changing the graded rows.
current_receipts <- function(kit,saved,reported) {
    history <- receipt_history()[c("month","receipts_millions")]
    update <- reported[reported$month>max(history$month),]
    if (!nrow(update)) return(invisible(NULL))
    history <- rbind(history,update)
    issue <- format(Sys.time(),"%Y-%m-%d",tz="America/New_York")
    # In early January the November report can still be the latest statement.
    current <- as.Date(paste0(substr(issue,1,7),"-01"))
    if (max(history$month)<format(seq(current,by="-1 month",length.out=3)[3])) {
        message("The statement is too old for a new comparison.")
        return(NULL)
    }
    engine <- if (kit$activity=="receipts") unique(saved$model[saved$model %in% c("prophet","winters")])
    rows <- receipt_forecasts(history,engine,issued_on=issue)
    chosen <- saved[saved$selected,]
    rows$selected <- rows$model==chosen$model[match(rows$horizon,chosen$horizon)]
    latest <- tail(history,1)
    message(sprintf("Checked %s · latest reported month %s · %.2f million USD",issue,substr(latest$month,1,7),latest$receipts_millions))
    rows$kind <- ifelse(rows$date<=issue,"nowcast","forecast")
    rows
}

receipt_errors <- function(rows,reported,partial=FALSE) {
    relevant <- subset(reported,month %in% rows$date & is.finite(receipts_millions))
    actuals <- data.frame(date=relevant$month,actual=relevant$receipts_millions)
    x <- join_outcomes(rows[c("date","horizon","model","selected","prediction","lower","upper")],
                       actuals,"date",partial=partial)
    x$.published <- NULL
    x$error <- x$actual-x$prediction
    x$absolute_error <- abs(x$error)
    x$covered <- x$lower<=x$actual & x$actual<=x$upper
    x$shortfall <- pmax(-x$error,0)
    x
}

receipt_feedback <- function(kit,saved) {
    calendar <- subset(read.csv("data/receipts.csv"), split=="test")$month
    models <- c("last","year")
    if (kit$activity=="receipts") {
        engine <- intersect(saved$model,c("prophet","winters"))
        stopifnot(length(engine)==1L)
        models <- c(models,"regression",engine)
    }
    h <- c(1L,12L)
    stopifnot(nrow(saved)==length(models)*length(h),all(saved$model %in% models),
              !anyDuplicated(saved[c("date","model")]),all(saved$horizon %in% h),
              all(saved$date==calendar[saved$horizon]),all(saved$units=="USD millions"),
              identical(sort(saved$date[saved$selected]),calendar[h]))
    message("Monthly Treasury Statement, Table 2 · total receipts · USD millions")
    live <- data.frame(month=character(),receipts_millions=numeric())
    reported <- published(kit,"receipts.csv",function(reference) {
        rows <- publisher(kit$source_url)
        # Treasury labels each statement by month end and reports nominal dollars.
        amounts <- data.frame(month=paste0(substr(rows$record_date,1,7),"-01"),
                              receipts_millions=round(as.numeric(rows$current_month_budget_amt)/1e6,8))
        end <- as.Date(rows$record_date)
        stopifnot(!anyDuplicated(amounts$month),all(end<as.Date(Sys.time(),tz="America/New_York")),
                  all(format(end+1,"%d")=="01"))
        live <<- amounts
        amounts[match(reference$month,amounts$month),]
    })
    latest <- tryCatch(current_receipts(kit,saved,live),error=function(e) {
        message("Incomplete monthly history. Skipping the new forecasts.")
        NULL
    })
    first <- save_example(latest)
    if (!is.null(first)) {
        message("First live comparison · ",first$checked_utc[1]," · last reported month ",first$origin[1],
                " · a nowcast covers an unreported month that had already started.")
        x <- receipt_errors(first,live,partial=TRUE)
        x$kind <- first$kind
        x$status <- ifelse(is.na(x$actual),"pending","reported")
        print(x,row.names=FALSE)
        if (!is.null(latest) && first$origin[1]!=latest$origin[1]) {
            message("New comparison · separate from the first call")
            print(latest[c("date","kind","horizon","model","selected","prediction","lower","upper")],row.names=FALSE)
        }
    }
    receipt_errors(saved,reported)
}
