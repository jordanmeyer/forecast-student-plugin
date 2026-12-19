# The hand calculation, diagnostic plots and predictions use the same pre-window auctions.
auction_models <- function(d, targets) {
  training <- d[d$date<min(targets$date),]
  stopifnot(!anyDuplicated(training$date),all(training$offering_dollars>0),
            all(training$tendered_dollars>0))
  level <- lm(tendered_dollars~offering_dollars,training)
  logs <- lm(log(tendered_dollars)~log(offering_dollars),training)
  equations <- data.frame(model=c("level","log_median","log_mean"),
                          intercept=c(coef(level)[1],rep(coef(logs)[1],2)),
                          slope=c(coef(level)[2],rep(coef(logs)[2],2)),
                          multiplier=c(1,1,mean(exp(resid(logs)))))
  list(training=training,level=level,logs=logs,equations=equations)
}

# Evaluate each equation at the announced size.
auction_bid <- function(equation,offering_dollars) {
  stopifnot(all(offering_dollars>0))
  with(data.frame(equation,size=offering_dollars,row.names=NULL),
       ifelse(model=="level",intercept+slope*size,multiplier*exp(intercept+slope*log(size))))
}

auction_paths <- function(fits,targets) {
  rows <- merge(fits$equations,targets[c("date","cusip","offering_dollars")],by=NULL)
  rows$prediction <- auction_bid(rows,rows$offering_dollars)
  level <- predict(fits$level,rows,interval="prediction")
  logs <- exp(predict(fits$logs,rows,interval="prediction"))
  # The mean correction shifts the point. Both log versions describe the same individual range.
  rows$lower <- ifelse(rows$model=="level",level[,"lwr"],logs[,"lwr"])
  rows$upper <- ifelse(rows$model=="level",level[,"upr"],logs[,"upr"])
  rows
}

# The earlier replay is part of the later training history. Each fit stops before its own window.
auction_windows <- function(d) {
  list(fall=subset(d,date>="2025-09-02" & date<="2025-11-03"),recent=subset(d,split=="test"))
}

auction_backtest <- function(d) {
  windows <- auction_windows(d)
  do.call(rbind,lapply(names(windows),function(name) {
    target <- windows[[name]]
    stopifnot(nrow(target)==10L)
    fits <- auction_models(d,target)
    data.frame(window=name,origin=max(fits$training$date),units="USD",auction_paths(fits,target))
  }))
}

auction_outcomes <- function(d,recent) {
  fields <- c("date","cusip","offering_dollars","tendered_dollars")
  rbind(auction_windows(d)$fall[fields],recent[fields])
}

# Proportional bids imply a log slope of one. Use the data available before each window.
auction_slopes <- function(d) {
  do.call(rbind,lapply(auction_windows(d),function(target) {
    fit <- auction_models(d,target)$logs
    ci <- confint(fit,2)
    data.frame(slope=coef(fit)[2],low=ci[1],high=ci[2],row.names=NULL)
  }))
}

# The same loss and currency scale on either side of each forecast origin.
auction_comparison <- function(d,x) {
  do.call(rbind,lapply(split(x,list(x$window,x$model)),function(m) {
    train <- d[d$date<=m$origin[1],]
    fitted <- auction_bid(m[1,c("model","intercept","slope","multiplier")],train$offering_dollars)
    before <- (train$tendered_dollars-fitted)/1e9
    after <- m$error/1e9
    data.frame(window=m$window[1],model=m$model[1],train_MAE=mean(abs(before)),test_MAE=mean(abs(after)),
               train_RMSE=sqrt(mean(before^2)),test_RMSE=sqrt(mean(after^2)),covered=sum(m$covered))
  }))
}

# Keep the latest fit fixed for the separate, ungraded application.
auction_feedback <- function(kit,saved) {
  d <- read.csv("data/auctions.csv")
  keys <- c("date","cusip","offering_dollars")
  methods <- unique(saved$model[saved$selected])
  stopifnot(length(methods)==1L,all(saved$selected==(saved$model==methods)),
            all(saved$units=="USD"),!anyDuplicated(saved[c("date","model")]))

  message("U.S. Treasury · regular 13-week bills · bids in USD · ",kit$source_url)
  today <- format(Sys.time(),"%Y-%m-%d",tz="America/New_York")
  live <- NULL
  results <- published(kit,"auctions.csv",function(reference) {
    b <- publisher(kit$source_url)
    b$grand_total_par_recog[b$grand_total_par_recog=="null"] <- NA
    bids <- data.frame(date=b$comp_auction_close_date,cusip=b$cusip,
                       offering_dollars=as.numeric(b$offering_amt),
                       tendered_dollars=as.numeric(b$grand_total_par_recog))
    complete <- is.finite(bids$tendered_dollars)
    stopifnot(!anyDuplicated(bids$date),any(complete),all(bids$date[complete]<=today),
              all(bids$tendered_dollars[complete]>0),all(bids$offering_dollars[complete]>0))
    live <<- bids
    bids[match(reference$date,bids$date),]
  },select=function(recent) auction_outcomes(d,recent))
  names(results)[names(results)=="tendered_dollars"] <- "actual"
  x <- join_outcomes(saved,results,keys)
  x$.published <- NULL
  x$error <- x$actual-x$prediction
  x$covered <- x$lower<=x$actual & x$actual<=x$upper
  message("Dollars in billions · coverage out of ten auctions per period")
  print(auction_comparison(d,x),digits=4,row.names=FALSE)
  message("Log slope and 95% limits · proportional bids imply a slope of one")
  print(auction_slopes(d),digits=4)

  next_bill <- NULL
  if (!is.null(live)) {
    last <- tail(subset(live,is.finite(tendered_dollars)),1)
    message(sprintf("Latest completed auction · %s · %s · $%.2f billion bid",
                    last$date,last$cusip,last$tendered_dollars/1e9))
    upcoming <- subset(live,date>today & is.na(tendered_dollars) & offering_dollars>0 &
                       is.finite(offering_dollars) & grepl("^[A-Z0-9]{9}$",cusip))
    if (nrow(upcoming)) {
      bill <- upcoming[which.min(as.Date(upcoming$date)),keys]
      equations <- saved[saved$window=="recent" & saved$date==max(saved$date),]
      next_bill <- data.frame(bill,equations[c("origin","model","selected")],
                              prediction=auction_bid(equations,bill$offering_dollars),row.names=NULL)
    }
  }
  first <- save_example(next_bill)
  if (!is.null(first)) {
    message("Original live comparison · target ",first$date[1]," · ",first$cusip[1],
            " · fitted through ",first$origin[1]," · checked ",first$checked_utc[1])
    observed <- if (is.null(live)) transform(first,tendered_dollars=NA_real_) else merge(first,live,by=keys,all.x=TRUE)
    if (anyNA(observed$tendered_dollars)) message("Pending · no matching bids for that date, CUSIP and offering.")
    observed$error <- observed$tendered_dollars-observed$prediction
    print(observed[c("model","selected","offering_dollars","prediction","tendered_dollars","error")],row.names=FALSE)
  }
  x
}
