stock_ticker <- function(symbol) {
    length(symbol)==1L && symbol!="SPY" && grepl("^[A-Z0-9]+([.-][A-Z0-9]+)*$",symbol)
}

# The first price is an anchor. Each return uses its ending month's four-week bill rate.
beta_returns <- function(folder="acquisition", request=jsonlite::read_json(file.path(folder,"request.json"))) {
    files <- c("prices.csv", "tb4wk.csv")
    hashes <- tools::sha256sum(file.path(folder, files))
    stopifnot(identical(unname(hashes), unname(unlist(request$file_sha256[files]))))
    prices <- read.csv(file.path(folder, files[1]), colClasses=c("Date", "character", "numeric"), na.strings="")
    bills <- read.csv(file.path(folder, files[2]), colClasses=c("Date", "numeric"))
    months <- seq(as.Date(request$start_inclusive), as.Date(request$end_exclusive), by="month")
    anchors <- head(months, -1)
    stopifnot(request$return_months == 60, length(anchors) == request$return_months + 1L,
              identical(request$rate_months, "same month as each return"),
              identical(bills$month, tail(anchors, -1)), all(is.finite(bills$tb4wk_annual_pct)))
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
    returns <- function(x) diff(x$adjusted_close) / head(x$adjusted_close, -1)
    stock_return <- returns(stock)
    market_return <- returns(market)
    data.frame(start_date=head(stock$date, -1), end_date=tail(stock$date, -1),
               stock_start=head(stock$adjusted_close, -1), stock_end=tail(stock$adjusted_close, -1),
               market_start=head(market$adjusted_close, -1), market_end=tail(market$adjusted_close, -1),
               bill_month=bills$month, bill_pct=bills$tb4wk_annual_pct, proxy=proxy,
               stock_return, market_return, stock_excess=stock_return-proxy, market_excess=market_return-proxy)
}

# After the hand calculation. Keep the complete price trail on the student's computer.
beta_months <- function(x, month) {
    chosen <- match(month,format(x$end_date,"%Y-%m"))
    if (is.na(chosen)) stop("Choose a return month in the sample, using YYYY-MM.")
    write.csv(x,"evidence/monthly-returns.csv",row.names=FALSE)
    x[sort(unique(c(1L,2L,chosen,nrow(x)))),]
}

# Keep the receipt fields the grader can reconstruct without uploading any prices.
beta_acquisition <- function(request) {
    fields <- c("stock","market","currency","as_of","start_inclusive","end_exclusive",
                "return_months","interval","auto_adjust","price_field","price_source","rate_source","rate_months")
    data.frame(request[fields], bills_sha256=request$file_sha256[["tb4wk.csv"]])
}

beta_lags <- function(y) setNames(acf(y, lag.max=4, plot=FALSE)$acf[-1], paste0("lag",1:4))

beta_heading <- function(x, stock, title) {
    dates <- format(range(x$end_date), "%Y-%m")
    mtext(sprintf("%s and SPY    |    %s    |    %s to %s    |    %d months",
                  stock, title, dates[1], dates[2], nrow(x)),
          outer=TRUE, font=2, cex=1.1, col="#012169")
}

# Use the same scales and 20 bins for both assets. No fit enters this stage.
beta_explore <- function(x, stock, folder="evidence") {
    returns <- 100*cbind(x$stock_excess, x$market_excess)
    colnames(returns) <- c(stock,"SPY")
    stats <- t(apply(returns,2,function(y) c(mean_pct=mean(y),sd_pct=sd(y),beta_lags(y))))
    breaks <- seq(min(returns), max(returns), length.out=21)
    bars <- apply(returns,2,function(y) hist(y, breaks=breaks, plot=FALSE))
    counts <- max(vapply(bars,function(h) max(h$counts),0))
    pdf(file.path(folder,"returns.pdf"), width=11, height=7, useDingbats=FALSE)
    on.exit(dev.off())
    layout(matrix(1:4,2,byrow=TRUE),widths=c(1.65,1))
    par(mar=c(4,4,2.6,1.2),oma=c(2,0,2.4,0),mgp=c(2.4,.7,0),las=1,bty="l",
        col.axis="#394657",col.main="#012169",pch=16)
    for (asset in colnames(returns)) {
        y <- returns[,asset]
        plot(x$end_date,y,type="o",ylim=range(returns),col="#155A8A",cex=.65,
             main=sprintf("%s    Mean %.2f%%    SD %.2f%%",asset,stats[asset,1],stats[asset,2]),
             xlab="",ylab="Excess return (%)")
        abline(h=0,col="#8296A6",lty=2)
        mtext(paste("Autocorrelations at lags 1-4   ",paste(sprintf("%+.3f",stats[asset,3:6]),collapse="     ")),
              side=1,line=2.4,cex=.89)
        plot(bars[[asset]],xlab="Excess return (%)",ylab="Months",main=paste(asset,"distribution"),
             col="#83B7CE",border="white",ylim=c(0,counts))
    }
    beta_heading(x,stock,"Monthly excess returns")
    mtext(sprintf("Same-month correlation  %.4f      |      Rough screen for each lag   ±2 / sqrt(%d) = ±%.3f",
                  cor(returns[,1],returns[,2]),nrow(x),2/sqrt(nrow(x))),
          side=1,outer=TRUE,cex=.9)
    stats
}

beta_fit <- function(x) lm(stock_excess ~ market_excess, x)

beta_scenario <- function(fit, market=-.05) {
    point <- data.frame(market_excess=market)
    rbind(mean=predict(fit,point,interval="confidence")[1,],
          one_month=predict(fit,point,interval="prediction")[1,])
}

# Compare both companies against the original SPY series, even if adjusted prices were revised.
beta_pair <- function(other) {
    kit <- verify_kit()
    stopifnot(file.exists("evidence/beta.csv"),stock_ticker(other),other!=kit$stock)
    folder <- file.path("evidence","exploration",other)
    request <- jsonlite::read_json(file.path(folder,"request.json"))
    x <- beta_returns()
    y <- beta_returns(folder)
    stopifnot(request$stock==other,request$as_of==kit$release_date,request$market=="SPY",
              identical(x$start_date,y$start_date),identical(x$end_date,y$end_date),
              identical(x$bill_pct,y$bill_pct))
    y$market_excess <- x$market_excess
    describe <- function(stock, data) {
        fit <- beta_fit(data)
        limits <- confint(fit,"market_excess")
        data.frame(stock,sd_pct=100*sd(data$stock_excess),correlation=cor(data$stock_excess,data$market_excess),
                   beta=unname(coef(fit)[2]),low=limits[1],high=limits[2])
    }
    rbind(describe(kit$stock,x),describe(other,y))
}

beta_diagnostics <- function(x, stock, folder="evidence") {
    fit <- beta_fit(x)
    model <- summary(fit)
    coefs <- coef(model)
    r <- resid(fit)
    test <- nortest::ad.test(r)
    ad <- c(test$statistic, approximate_p=test$p.value)
    lags <- beta_lags(r)
    blue <- "#155A8A"
    orange <- "#B44713"
    pdf(file.path(folder,"diagnostics.pdf"),width=11,height=7,useDingbats=FALSE)
    on.exit(dev.off())
    par(mar=c(4,4.6,2.5,1.5),oma=c(5,0,2.4,0),mgp=c(2.85,.8,0),las=1,bty="l",
        col.axis="#394657",col.main="#012169",pch=16)
    grid <- data.frame(market_excess=seq(min(x$market_excess),max(x$market_excess),length.out=150))
    band <- predict(fit,grid,interval="prediction")
    plot(x$market_excess,x$stock_excess,type="n",ylim=range(band,x$stock_excess),
         xlab="SPY excess return (decimal)",ylab=paste(stock,"excess return (decimal)"),
         main=sprintf("Same-month correlation  %.4f      |      Slope (beta)  %.4f",
                      cor(x$market_excess,x$stock_excess),coefs[2,1]))
    polygon(c(grid$market_excess,rev(grid$market_excess)),c(band[,"lwr"],rev(band[,"upr"])),
            col="#E2EFF6",border=NA)
    matlines(grid$market_excess,band[,c("lwr","upr")],col=blue,lty=2)
    abline(fit,col=orange,lwd=2)
    points(x$market_excess,x$stock_excess,col=blue)
    beta_heading(x,stock,"95% prediction limits for one month")
    for (j in 1:2)
        mtext(sprintf("%s   %.6f       SE   %.6f       t vs 0   %+.3f       p   %s",
                      c("Alpha","Beta")[j],coefs[j,1],coefs[j,2],coefs[j,3],format.pval(coefs[j,4],digits=4)),
              side=1,outer=TRUE,line=j-1,cex=.94)
    mtext(sprintf("Residual SE %.5f     R² %.4f     Adjusted R² %.4f     df %d     Two-sided 5%% cutoff %.4f",
                  model$sigma,model$r.squared,model$adj.r.squared,df.residual(fit),qt(.975,df.residual(fit))),
          side=1,outer=TRUE,line=2.7,cex=.94)

    par(mfrow=c(2,2),mar=c(4.2,4.6,2.6,1.5),oma=c(4,0,2.4,0))
    plot(x$end_date,r,type="o",col=blue,main="Residuals over time",xlab="Month",ylab="Residual")
    abline(h=0,col=orange)
    plot(fitted(fit),r,col=blue,main="Residuals against fitted values",
         xlab="Fitted stock excess return",ylab="Residual")
    abline(h=0,col=orange)
    bars <- hist(r,breaks=seq(min(r),max(r),length.out=21),plot=FALSE)
    expected <- length(r)*diff(pnorm(bars$breaks,mean(r),sd(r)))
    plot(bars,col="#83B7CE",border="white",ylim=c(0,max(bars$counts,expected)),
         main="Residuals and fitted normal (orange)",xlab="Residual",ylab="Months")
    lines(bars$mids,expected,col=orange,lwd=2)
    qqnorm(r,col=blue,main="Normal Q-Q plot",ylab="Residual")
    qqline(r,col=orange,lwd=2)
    beta_heading(x,stock,"Monthly residuals in decimals")
    mtext(paste("Residual autocorrelations at lags 1-4   ",paste(sprintf("%+.3f",lags),collapse="     ")),
          side=1,outer=TRUE,line=.5,cex=.92)
    mtext(sprintf("Anderson-Darling A = %.4f     Approximate normality p-value %s     Guide for fitted residuals",
                  ad[1],format.pval(ad[2],digits=4)),side=1,outer=TRUE,line=1.9,cex=.92)
    list(fit=fit, covariance_beta=cov(x$stock_excess,x$market_excess)/var(x$market_excess),
         t_beta_one=(coefs[2,1]-1)/coefs[2,2], residual_lags=lags, normality=ad)
}

beta_summary <- function(x, sensitivity, short_n=NULL) {
    full <- beta_fit(x)
    refits <- switch(sensitivity,
        window={
            stopifnot(length(short_n)==1, short_n %in% 12:59)
            list(short=beta_fit(tail(x,short_n)))
        },
        influence={
            i <- which.max(cooks.distance(full))
            omitted_month <- format(x$end_date[i],"%Y-%m")
            list(without=beta_fit(x[-i,]))
        },
        halves=list(first30=beta_fit(head(x,30)), last30=beta_fit(tail(x,30))),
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
