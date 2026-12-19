# Read a public YES display. The HTTP Date timestamps the observation, not a trade.
kalshi_read <- function(path) {
    url <- paste0("https://external-api.kalshi.com/trade-api/v2/",path)
    tmp <- tempfile()
    on.exit(unlink(tmp))
    tryCatch({
        headers <- system2("curl", c("-q","-s","--max-time","6","-D","-","-o",shQuote(tmp),shQuote(url)),
                           stdout=TRUE,stderr=FALSE)
        code <- tail(grep("^HTTP/",headers,value=TRUE),1)
        if (grepl(" 404",code) && startsWith(path,"markets/"))
            return(kalshi_read(paste0("historical/",path)))
        stopifnot(grepl(" 200",code))
        # HTTP month names are English irrespective of the student's locale.
        date <- tail(grep("^date:",headers,ignore.case=TRUE,value=TRUE),1)
        fields <- strsplit(trimws(date)," +")[[1]]
        observed <- as.POSIXct(sprintf("%s-%02d-%s %s",fields[5],match(fields[4],month.abb),
                                      fields[3],fields[6]),tz="UTC")
        checked <- Sys.time()
        age <- as.numeric(difftime(checked,observed,units="secs"))
        stopifnot(fields[7]=="GMT",age>=0,age<=300)
        reading <- jsonlite::read_json(tmp,simplifyVector=TRUE)
        reading$url <- url
        reading$observed <- format(observed,"%Y-%m-%dT%H:%M:%SZ",tz="UTC")
        reading$checked <- format(checked,"%Y-%m-%dT%H:%M:%SZ",tz="UTC")
        message("Kalshi · ",reading$observed," · checked ",reading$checked,
                " · display age ",floor(age)," s\n",url)
        reading
    },warning=function(w) NULL,error=function(e) NULL)
}

# Keep a displayed bid and ask on the same side. A last trade cannot fill a missing side.
market_quotes <- function(reading, m) tryCatch({
    if (!length(m$ticker)) return(NULL)
    bid <- as.numeric(m$yes_bid_dollars)
    ask <- as.numeric(m$yes_ask_dollars)
    ok <- m$market_type=="binary" & m$status=="active" & m$result=="" &
          m$open_time<=reading$observed & m$close_time>reading$checked &
          bid>0 & bid<ask & ask<1 & as.numeric(m$yes_bid_size_fp)>0 & as.numeric(m$yes_ask_size_fp)>0
    data.frame(market_id=m$ticker,question=m$title,yes=m$yes_sub_title,bid,ask,
               midpoint=(bid+ask)/2,spread_pp=100*(ask-bid),volume_24h=as.numeric(m$volume_24h_fp),
               close_utc=m$close_time)[which(ok),]
},error=function(e) NULL)

# Classroom examples are separate from the student project workflow.
market_example <- function(series="KXCPI") {
    stopifnot(length(series)==1,grepl("^[A-Z][A-Z0-9]+$",series))
    r <- kalshi_read(paste0("markets?series_ticker=",series,"&status=open&limit=1000"))
    q <- market_quotes(r,r$markets)
    if (!is.null(q)) q <- q[startsWith(q$market_id,paste0(series,"-")) & q$spread_pp<=10.000001,]
    if (is.null(q) || !nrow(q)) {
        message("No fresh two-sided example for ",series,". Continue with the dated materials.")
        return(invisible(NULL))
    }
    q <- q[order(-q$volume_24h,q$spread_pp,q$close_utc)[1],]
    message("Open example only · YES display · separate from any assigned forecast")
    print(q,row.names=FALSE)
    invisible(q)
}

# Recheck a draft with its original contract. On return use only the uploaded CSV.
project_update <- function(e=NULL) {
    saved <- is.null(e)
    if (saved) {
        x <- subset(saved_event(),id=="target")
        stopifnot(nrow(x)==1,x$activity=="project")
        q <- x
        q$probability <- x$market
        e <- x
    } else {
        q <- e$quotes
    }
    first <- e$first_utc
    if (e$mode=="rehearsal") return(invisible(NULL))
    stopifnot(nrow(q)==1,q$side=="YES",q$quoted_utc<=q$cutoff_utc,
              grepl("^[A-Z][A-Z0-9]*-[A-Z0-9.-]+$",q$market_id))
    age <- difftime(project_time(q$cutoff_utc),project_time(q$quoted_utc),units="mins")
    message("Original YES · ",q$market_id," · ",q$quoted_utc," · ",q$bid," / ",q$ask,
            " · ",round(as.numeric(age),1)," minutes old at cutoff")
    r <- kalshi_read(paste0("markets/",q$market_id))
    m <- r$market
    if (!identical(m$ticker,q$market_id) || !identical(m$market_type,"binary") || r$observed<q$cutoff_utc) {
        message("No fresh matching reading. Keep the original comparison.")
        return(invisible(NULL))
    }
    if (!saved && !isTRUE(r$checked<first && m$status=="active" && m$result=="" &&
                          m$close_time>=first && project_current(e,m))) {
        message("This market or its timing has changed. Choose another future event.")
        return(invisible(NULL))
    }
    if (m$status=="active") {
        fresh <- market_quotes(r,m)
        if (!NROW(fresh)) {
            message("No two-sided display. Retry before submitting.")
            return(invisible(NULL))
        }
        fresh$change_pp <- 100*(fresh$midpoint-q$probability)
        print(fresh,row.names=FALSE)
        return(invisible(fresh))
    }
    # Closed, disputed, void and partial payouts cannot establish a binary outcome.
    y <- match(m$result,c("no","yes"))-1
    if (!isTRUE(m$status=="finalized" && length(y)==1L && !is.na(y) &&
                as.numeric(m$settlement_value_dollars)==y && project_time(m$settlement_ts)>=project_time(first) &&
                project_time(m$settlement_ts)<=project_time(r$observed))) {
        message("No verified binary settlement. Keep the original decision and review conditionally.")
        return(invisible(NULL))
    }
    p <- c(x$personal,x$challenger,x$benchmark,x$market)
    scores <- data.frame(source=c("personal","model","benchmark","original midpoint"),
                         probability=p,brier=(p-y)^2)
    act <- y*x$benefit-x$fee
    net <- if (x$action=="act") act else 0
    message("Final ",toupper(m$result)," · ",m$settlement_ts," · original probabilities only")
    print(scores,row.names=FALSE)
    message(sprintf("Business decision · act $%.2f · pass $0 · chosen %s $%.2f · forgone $%.2f",
                    act,x$action,net,max(0,act)-net))
    invisible(list(outcome=y,scores=scores,net=net))
}
