# All rows are monthly totals. Always fit to a prefix, including the last reported month.
receipt_fit <- function(history) {
    t <- seq_len(nrow(history))-1L
    lm(receipts_millions ~ t + factor(month_number),
       data=data.frame(receipts_millions=history$receipts_millions,t,month_number=t%%12L+1L))
}

# Use the same January reference and eleven known calendar indicators in both models.
prophet_components <- function(months,y,horizon=NULL) {
    n <- length(y)
    dates <- seq(as.Date(months[1]),by="month",length.out=n+max(0,horizon))
    d <- data.frame(ds=dates)
    fit <- prophet::prophet(yearly.seasonality=FALSE,weekly.seasonality=FALSE,
                           daily.seasonality=FALSE,uncertainty.samples=0,backend="rstan")
    for (j in 2:12) {
        name <- paste0("m",j)
        d[[name]] <- as.integer(as.integer(format(dates,"%m"))==j)
        fit <- prophet::add_regressor(fit,name)
    }
    fit <- prophet::fit.prophet(fit,transform(d[seq_len(n),],y=y),seed=614)
    p <- predict(fit,if (is.null(horizon)) d else d[n+horizon,])
    data.frame(trend=p$trend,season=p$additive_terms,prediction=p$yhat)
}

# Fixed rates make the student's assumption about responsiveness reproducible.
winters_components <- function(y,horizon=NULL,season="additive",alpha=.2) {
    fit <- HoltWinters(ts(y,frequency=12),seasonal=season,alpha=alpha,beta=.05,gamma=.2)
    if (is.null(horizon)) {
        x <- fit$fitted
        return(data.frame(trend=x[,"level"]+x[,"trend"],season=x[,"season"],prediction=x[,"xhat"]))
    }
    b <- fit$coefficients
    trend <- b["a"]+horizon*b["b"]
    effect <- b[paste0("s",horizon)]
    data.frame(trend,season=unname(effect),
               prediction=as.numeric(predict(fit,n.ahead=max(horizon)))[horizon],row.names=NULL)
}

# Fit once per origin for all leads. A lead h error becomes observable h months later.
monthly_forecasts <- function(months,y,horizons,models,backtest=FALSE,season="additive",alpha=.2) {
    n <- length(y)
    dates <- format(seq(as.Date(months[1]),by="month",length.out=n+max(horizons)))
    stopifnot(identical(as.character(months),dates[seq_len(n)]),all(is.finite(y)),
              all(horizons %in% 1:12),all(models %in% c("last","year","regression","prophet","winters")))
    origins <- if (backtest) n-max(horizons)-(23:0) else n
    starts <- (min(origins)-max(horizons)-59L):max(origins)
    stopifnot(min(starts)>=24L)
    points <- array(NA_real_,c(max(starts),length(models),length(horizons)),dimnames=list(NULL,models,NULL))
    for (i in starts) {
        past <- seq_len(i)
        points[i,"year",] <- y[i+horizons-12L]
        if ("last" %in% models) points[i,"last",] <- y[i]
        if ("regression" %in% models) {
            t <- i+horizons-1L
            fit <- receipt_fit(data.frame(receipts_millions=y[past]))
            points[i,"regression",] <- predict(fit,data.frame(t,month_number=t%%12L+1L))
        }
        if ("prophet" %in% models)
            points[i,"prophet",] <- prophet_components(months[past],y[past],horizons)$prediction
        if ("winters" %in% models)
            points[i,"winters",] <- winters_components(y[past],horizons,season,alpha)$prediction
    }
    stopifnot(all(is.finite(points[starts,,])))
    do.call(rbind,lapply(seq_along(horizons),function(j) {
        h <- horizons[j]
        do.call(rbind,lapply(origins,function(i) {
            prior <- i-h-(59:0)
            errors <- y[prior+h]-points[prior,,j]
            radius <- apply(abs(errors),2,quantile,probs=.95,type=1)
            prediction <- points[i,,j]
            out <- data.frame(origin=dates[i],date=dates[i+h],horizon=h,model=models,
                              prediction,lower=prediction-radius,upper=prediction+radius,
                              units="USD millions",row.names=NULL)
            if (backtest) {
                out$actual <- y[i+h]
                out$error <- out$actual-prediction
                out$covered <- abs(out$error)<=radius
                out$width <- 2*radius
            }
            out
        }))
    }))
}

# Next complete month. A missing monthly release adds a step to every historical comparison too.
outlay_forecasts <- function(e,season,alpha,backtest=FALSE) {
    h <- e$history
    stopifnot(length(season)==1L,season %in% c("additive","multiplicative"),
              length(alpha)==1L,alpha %in% c(.1,.4),all(h$outlays_millions>0))
    months <- seq(as.Date(tail(h$month,1)),as.Date(e$target),by="month")
    lead <- length(months)-1L
    stopifnot(lead %in% 2:3)
    monthly_forecasts(h$month,h$outlays_millions,lead,c("year","winters"),backtest,season,alpha)
}
