# Rscript fetch-beta.R --stock KO --as-of 2026-12-18 --out acquisition [--compare]
args <- commandArgs(TRUE)
compare <- "--compare" %in% args
args <- args[args!="--compare"]
archive <- NULL
if (length(args)==8 && args[5]=="--verified-bills") {
    archive <- args[6]
    args <- args[-(5:6)]
}
if (length(args)!=6 || !identical(args[c(1,3,5)],c("--stock","--as-of","--out")))
    stop("Specify --stock TICKER --as-of YYYY-MM-DD --out FOLDER [--compare].")
stock <- toupper(args[2])
as_of <- as.Date(args[4])
out <- args[6]
scripts <- dirname(normalizePath(sub("^--file=","",grep("^--file=",commandArgs(),value=TRUE)[1]),mustWork=FALSE))
source(file.path(scripts,"course.R"))
source(file.path(scripts,"beta-returns.R"))
if (!stock_ticker(stock)) stop("Choose a company ticker. SPY is the benchmark.")
student <- file.exists("manifest.json")
if (student) {
    course_library()
    kit <- verify_kit()
    archive <- published_file(kit,"tb4wk.csv")
    stopifnot(kit$release_date==format(as_of))
    if (stock==kit$stock && out!="acquisition") stop("Use the original acquisition folder.")
    if (stock!=kit$stock && !(file.exists("evidence/beta.csv") && out==paste0("evidence/exploration/",stock)))
        stop("Keep your chosen stock. Compare a second company in evidence/exploration/<ticker> after Q5.")
}
options(timeout=20)
symbols <- c(stock,"SPY")
receipt <- file.path(out,"request.json")
utc <- function() format(Sys.time(),"%Y-%m-%dT%H:%M:%SZ",tz="UTC")
fred <- "https://fred.stlouisfed.org/graph/fredgraph.csv?id=TB4WK"
h15 <- paste0("https://www.federalreserve.gov/datadownload/Output.aspx?rel=H15",
              "&series=d7e27b7b09a3a7feae95b9c61781fcd8&lastobs=&from=&to=",
              "&filetype=csv&label=include&layout=seriescolumn&type=package")

# Keep the published monthly average with the return ending in that month.
bill_rates <- function(months, raw) {
    if (!is.null(archive)) {
        saved <- read.csv(archive)
        stopifnot(identical(saved$month,format(months)))
    }
    for (url in c(h15,fred)) {
        rates <- tryCatch({
            curl::curl_download(url,raw,quiet=TRUE,handle=curl::new_handle(timeout=12))
            if (url==h15) {
                x <- read.csv(raw,skip=5)
                x$RIFSGFSW04_N.M[match(format(months,"%Y-%m"),x$Time.Period)]
            } else {
                x <- read.csv(raw)
                x$TB4WK[match(format(months),x$observation_date)]
            }
        },error=function(e) NULL)
        rates <- suppressWarnings(as.numeric(rates))
        if (length(rates)==60 && all(is.finite(rates)) && (is.null(archive) || all(rates==saved$tb4wk_annual_pct)))
            return(list(values=rates,source=url))
    }
    if (is.null(archive)) stop("No complete H.15 or FRED bill history. Retry the acquisition.")
    stopifnot(file.copy(archive,raw,overwrite=TRUE))
    list(values=saved$tb4wk_annual_pct,source="Verified course TB4WK archive (public feeds unavailable or revised)")
}

quotes <- function() {
    x <- quantmod::getQuote(symbols,what=c("currency","quoteType","shortName","exchange","marketState","beta"))
    if (!identical(rownames(x),symbols) || !isTRUE(all(x$currency=="USD")) || !identical(x$quoteType[1],"EQUITY"))
        stop("Could not verify a USD company stock and SPY. Check the listing.")
    x
}

history <- function(symbol,from,to) {
    bars <- quantmod::getSymbols(symbol,src="yahoo",from=from,to=to,auto.assign=FALSE)
    days <- zoo::index(bars)
    stopifnot(!anyDuplicated(days),all(days>=from & days<to))
    data.frame(date=days,symbol,adjusted_close=as.numeric(quantmod::Ad(bars)))
}

# Return only completed, matched sessions. Today's close must be at least 20 minutes old.
recent <- function(q,end) {
    today <- as.Date(Sys.time(),tz="America/New_York")
    done <- if (is.null(q)) c(FALSE,FALSE) else as.Date(q[[1]],tz="America/New_York")==today &
            q$marketState %in% c("POST","POSTPOST","CLOSED") &
            as.numeric(difftime(Sys.time(),q[[1]],units="mins"))>=20
    pair <- lapply(seq_along(symbols),function(i) {
        x <- history(symbols[i],today-30,today+1)
        tail(x[x$date<today | isTRUE(done[i]),],2)
    })
    days <- pair[[1]]$date
    if (length(days)!=2 || !identical(days,pair[[2]]$date) || days[2]<as.Date(end) || today-days[2]>7)
        return(NULL)
    p <- data.frame(date=format(days),stock=pair[[1]]$adjusted_close,market=pair[[2]]$adjusted_close)
    values <- as.matrix(p[-1])
    if (all(is.finite(values) & values>0)) p
}

if (compare) {
    req <- jsonlite::read_json(receipt)
    stopifnot(req$stock==stock,req$market=="SPY",req$as_of==format(as_of),req$rate_months=="same month as each return")
    q <- tryCatch(quotes(),error=function(e) NULL)
    beta <- if (!is.null(q) && is.finite(q$beta[1])) q$beta[1]
    prices <- tryCatch(recent(q,req$end_exclusive),error=function(e) NULL)
    show_beta_comparison(list(stock=stock,retrieved_utc=utc(),beta=beta,prices=prices))
    quit()
}

# Write identical bill files on Windows and macOS, including line endings.
write_data <- function(x,path) {
    con <- file(path,"wb")
    on.exit(close(con))
    write.csv(x,con,row.names=FALSE,quote=FALSE)
}

acquire <- function() {
    q <- quotes()
    end <- as.Date(format(as_of,"%Y-%m-01"))
    months <- rev(seq(end,by="-1 month",length.out=62)[-1])
    raw <- file.path(out,"source")
    dir.create(raw,recursive=TRUE,showWarnings=FALSE)
    rates <- bill_rates(months[-1],file.path(raw,"TB4WK.csv"))
    write_data(data.frame(month=months[-1],tb4wk_annual_pct=rates$values),file.path(out,"tb4wk.csv"))
    daily <- lapply(symbols,history,from=months[1],to=end)
    assets <- setNames(vector("list",2),symbols)
    for (i in seq_along(symbols)) {
        x <- daily[[i]]
        write_data(x,file.path(raw,c("stock.csv","market.csv")[i]))
        assets[[i]] <- list(name=q$shortName[i],currency=q$currency[i],exchange=q$exchange[i],
            first_daily_date=min(x$date),last_daily_date=max(x$date),daily_rows=nrow(x))
    }
    prices <- do.call(rbind,daily)
    prices <- prices[is.finite(prices$adjusted_close) & prices$adjusted_close>0,]
    write_data(prices[order(prices$date,prices$symbol),],file.path(out,"prices.csv"))
    files <- c("prices.csv","tb4wk.csv","source/stock.csv","source/market.csv","source/TB4WK.csv")
    request <- list(as_of=as_of,retrieved_utc=utc(),stock=stock,market="SPY",currency="USD",assets=assets,
        price_source="Yahoo Finance via quantmod",rate_source=fred,rate_access=rates$source,
        source_mode="latest vintage",interval="1d",price_field="Adjusted",auto_adjust=TRUE,
        start_inclusive=months[1],end_exclusive=end,return_months=60,rate_months="same month as each return",
        daily_rows=nrow(prices),file_sha256=as.list(setNames(tools::sha256sum(file.path(out,files)),files)))
    beta_returns(out, request)
    tmp <- tempfile(tmpdir=out)
    jsonlite::write_json(request,tmp,auto_unbox=TRUE,pretty=TRUE)
    stopifnot(file.rename(tmp,receipt))
    unlink(file.path(out,"fetch-failure.json"))
    cat("Verified 61 common month ends and 60 returns. Bill source:",rates$source,"\nReceipt:",receipt,"\n")
}

if (file.exists(receipt)) stop("Reuse the completed acquisition in ",receipt)
dir.create(out,recursive=TRUE,showWarnings=FALSE)
tryCatch(acquire(),error=function(e) {
    failure <- list(stock=stock,market="SPY",as_of=as_of,months=60,attempted_utc=utc(),error=conditionMessage(e))
    jsonlite::write_json(failure,file.path(out,"fetch-failure.json"),auto_unbox=TRUE)
    cat(jsonlite::toJSON(failure,auto_unbox=TRUE),"\n",file=file.path(out,"attempts.jsonl"),append=TRUE)
    stop(e)
})
