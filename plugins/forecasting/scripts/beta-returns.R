# One row per return month, with both price dates and the lagged bill observation.
beta_returns <- function(folder="acquisition") {
    request <- jsonlite::read_json(file.path(folder, "request.json"))
    files <- c("prices.csv", "tb4wk.csv")
    hashes <- tools::sha256sum(file.path(folder, files))
    stopifnot(identical(unname(hashes), unname(unlist(request$file_sha256[files]))))
    prices <- read.csv(file.path(folder, files[1]), colClasses=c("Date", "character", "numeric"))
    bills <- read.csv(file.path(folder, files[2]), colClasses=c("Date", "numeric"))
    months <- seq(as.Date(request$start_inclusive), as.Date(request$end_exclusive), by="month")
    anchors <- head(months, -1)
    stopifnot(length(anchors) == request$return_months + 1L,
              identical(bills$month, head(anchors, -1)), all(is.finite(bills$tb4wk_annual_pct)))
    month_ends <- function(symbol) {
        x <- prices[prices$symbol == symbol, ]
        x <- x[order(x$date), ]
        month <- as.Date(format(x$date, "%Y-%m-01"))
        stopifnot(!anyDuplicated(x$date), identical(unique(month), anchors))
        x <- x[!duplicated(month, fromLast=TRUE), ]
        stopifnot(all(tail(months, -1) - x$date <= 7), all(is.finite(x$adjusted_close) & x$adjusted_close > 0))
        x
    }
    stock <- month_ends(request$stock)
    market <- month_ends(request$market)
    stopifnot(identical(stock$date, market$date))
    proxy <- bills$tb4wk_annual_pct / 1200
    returns <- function(x) diff(x) / head(x, -1)
    data.frame(start_date=head(stock$date, -1), end_date=tail(stock$date, -1),
               stock_start=head(stock$adjusted_close, -1), stock_end=tail(stock$adjusted_close, -1),
               market_start=head(market$adjusted_close, -1), market_end=tail(market$adjusted_close, -1),
               bill_month=bills$month, bill_pct=bills$tb4wk_annual_pct, proxy=proxy,
               stock_excess=returns(stock$adjusted_close) - proxy,
               market_excess=returns(market$adjusted_close) - proxy)
}

# Keep the receipt fields the grader can reconstruct without uploading any prices.
beta_acquisition <- function(request) {
    fields <- c("stock","market","currency","as_of","start_inclusive","end_exclusive",
                "return_months","interval","auto_adjust","price_field","price_source","rate_source")
    data.frame(request[fields], bills_sha256=request$file_sha256[["tb4wk.csv"]])
}

beta_summary <- function(x, sensitivity, short_n=NULL) {
    fit <- function(rows) lm(stock_excess ~ market_excess, rows)
    full <- fit(x)
    refits <- switch(sensitivity,
        window={
            stopifnot(length(short_n)==1, short_n %in% 12:59)
            list(short=fit(tail(x,short_n)))
        },
        influence={
            i <- which.max(cooks.distance(full))
            omitted_month <- format(x$end_date[i],"%Y-%m")
            list(without=fit(x[-i,]))
        },
        halves=list(first30=fit(head(x,30)), last30=fit(tail(x,30))),
        stop("Choose window, influence or halves."))
    # The one-row receipt carries only the chosen sensitivity's point estimates.
    comparison <- switch(sensitivity,
        window=data.frame(short_n,beta_short=coef(refits$short)[2]),
        influence=data.frame(omitted_month,beta_without=coef(refits$without)[2]),
        halves=data.frame(beta_first30=coef(refits$first30)[2],beta_last30=coef(refits$last30)[2]))
    receipt <- data.frame(end_month=format(max(x$end_date),"%Y-%m"),n=nrow(x),
                          intercept=coef(full)[1],beta=coef(full)[2],se_beta=coef(summary(full))[2,2],
                          sensitivity,comparison,row.names=NULL)
    if (sensitivity=="influence") names(refits) <- paste("without",omitted_month,"(descriptive)")
    fits <- c(list(full=full),refits)
    intervals <- do.call(rbind,lapply(names(fits),function(name) {
        m <- fits[[name]]
        ci <- confint(m,"market_excess")
        data.frame(fit=name,n=nobs(m),beta=coef(m)[2],low=ci[1],high=ci[2],row.names=NULL)
    }))
    list(receipt=receipt,intervals=intervals)
}

save_beta <- function(sensitivity, reason, short_n=NULL) {
    kit <- verify_kit()
    req <- jsonlite::read_json("acquisition/request.json")
    stopifnot(kit$stock == req$stock, req$market == "SPY", req$as_of == kit$release_date,
              req$return_months == 60)
    row <- data.frame(beta_acquisition(req), retrieved_utc=req$retrieved_utc,
                      prices_sha256=req$file_sha256[["prices.csv"]],
                      beta_summary(beta_returns(),sensitivity,short_n)$receipt)
    if (!is.null(req$rate_access)) row$rate_access <- req$rate_access
    stamp(row, "evidence/beta.csv", kit, reason)
}

# An independent discussion of newer prices. Never add daily moves to the monthly model.
show_beta_comparison <- function(x) {
    cat("Yahoo Finance · retrieved",x$retrieved_utc,"·",paste0("https://finance.yahoo.com/quote/",x$stock,"/"),"\n")
    if (is.null(x$beta)) cat("Vendor beta unavailable. Use your selected sensitivity check.\n")
    else cat(x$stock,"vendor beta",x$beta,"· calculation date and method unconfirmed.\n")
    p <- x$prices
    if (is.null(p)) return(cat("No recent pair of completed sessions beyond the sample was verified.\n"))
    cat("Adjusted close to close ·",p$date[1],"to",p$date[2],"· separate from the monthly fit\n")
    move <- function(v) sprintf("%+.2f%%",100*(v[2]/v[1]-1))
    cat(x$stock,move(p$stock),"·",x$market,move(p$market),"\n")
}
