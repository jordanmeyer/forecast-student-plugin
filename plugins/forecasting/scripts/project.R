# A proposal must map to a repeated series with public rules and measurable precedents.
# The course cases provide history and the hypothetical business decision, never a live quote.
project_series <- c(KXCPI="cpi-02",KXCPICORE="core-02",KXU3="unemployment-43",
                    KXJOBLESSCLAIMS="claims-220",KXTSAW="tsa",KXNCAAMBGAME="akron",
                    KXHIGHNY="new-york",KXHIGHPHIL="philadelphia",KXHIGHAUS="austin",
                    KXHIGHDEN="denver",KXHIGHMIA="miami",KXHIGHTBOS="boston",
                    KXHIGHTATL="atlanta",KXHIGHLAX="los-angeles")

project_time <- function(x) as.POSIXct(x,format="%Y-%m-%dT%H:%M:%OSZ",tz="UTC")
project_utc <- function(x) format(x,"%Y-%m-%dT%H:%M:%SZ",tz="UTC")

# Use the earlier of trading close and the start of the last measurement day.
# A weekly TSA average is explicitly a nowcast. Official US releases are at 08:30 ET.
project_times <- function(series,close) {
    t <- project_time(close)
    if (startsWith(series,"KXHIGH") || series=="KXTSAW") {
        end <- ceiling(as.numeric(t)/3600)*3600
        end <- as.POSIXct(end,origin="1970-01-01",tz="UTC")
        first <- end-86400
        if (series=="KXTSAW") {
            start <- as.POSIXct(paste(as.Date(end)-1,"00:00:00"),tz="America/New_York")
            first <- as.POSIXct(as.numeric(start),origin="1970-01-01",tz="UTC")
        }
        first <- project_utc(first)
    } else {
        end <- as.POSIXct(paste(substr(close,1,10),"08:30:00"),tz="America/New_York")
        first <- pmin(project_utc(t),project_utc(end))
    }
    data.frame(first_utc=first,horizon_end_utc=project_utc(end))
}

project_menu <- function(series=NULL) {
    if (is.null(series)) series <- c("KXCPI","KXCPICORE","KXU3","KXJOBLESSCLAIMS","KXTSAW","KXHIGHNY","KXNCAAMBGAME")
    if (!all(series %in% names(project_series)))
        stop("No matched history for that series. Try ",paste(names(project_series),collapse=", "),".")
    choices <- do.call(rbind,lapply(series,function(s) {
        r <- kalshi_read(paste0("markets?series_ticker=",s,"&status=open&limit=1000"))
        q <- market_quotes(r,r$markets)
        if (is.null(q) || !nrow(q)) return(NULL)
        if (s=="KXNCAAMBGAME") {
            games <- project_games(r$markets,r$observed)
            if (!NROW(games)) return(NULL)
            q <- q[q$market_id %in% games$ticker,]
            q$first_utc <- games$first_utc[match(q$market_id,games$ticker)]
        } else q$first_utc <- project_times(s,q$close_utc)$first_utc
        q <- q[startsWith(q$market_id,paste0(s,"-")) & q$first_utc>r$checked &
               q$spread_pp<=10.000001,]
        q <- q[order(q$first_utc,abs(q$midpoint-.5),-q$volume_24h),]
        q$observed_utc <- rep(r$observed,nrow(q))
        if (length(series)>1L) head(q,2) else q
    }))
    if (is.null(choices) || !nrow(choices)) {
        message("No eligible display. Try another series. Practice cases cannot replace a live forecast.")
        return(invisible(NULL))
    }
    message("Live YES displays · select a ticker to check its dated quote, terms and matched history")
    write.csv(choices,row.names=FALSE)
    invisible(choices)
}

# A completed minute can be checked again after the market has moved or been archived.
project_bar <- function(series,ticker,cutoff) {
    observed <- as.numeric(project_time(cutoff))
    end <- floor(observed/60)*60-60
    path <- sprintf("markets/%s/candlesticks?start_ts=%.0f&end_ts=%.0f&period_interval=1",ticker,end-12*3600,end)
    r <- kalshi_read(paste0("series/",series,"/",path))
    if (!length(r$candlesticks)) r <- kalshi_read(paste0("historical/",path))
    b <- r$candlesticks
    if (!identical(r$ticker,ticker) || !length(b)) stop("No public minute record. Try a different ticker.")
    k <- which.max(b$end_period_ts)
    price <- function(d) as.numeric(if (is.null(d$close_dollars)) d$close[k] else d$close_dollars[k])
    bid <- price(b$yes_bid)
    ask <- price(b$yes_ask)
    if (!isTRUE(b$end_period_ts[k]<=end && b$end_period_ts[k]>=observed-12*3600 && bid>0 && ask<1 && bid<ask && ask-bid<=.10000001))
        stop("No recent two-sided minute close within ten points. Choose another ticker or refresh.")
    list(quoted_utc=project_utc(as.POSIXct(b$end_period_ts[k],origin="1970-01-01",tz="UTC")),bid=bid,ask=ask,
         url=sub("historical/markets/",paste0("series/",series,"/markets/"),r$url,fixed=TRUE))
}

# Recover only numeric expiration values. A label such as 'above 0.2%' is not a measured 0.2.
project_releases <- function(series,cutoff) {
    recent <- kalshi_read(paste0("markets?series_ticker=",series,"&status=settled&limit=1000"))
    old <- kalshi_read(paste0("historical/markets?series_ticker=",series,"&limit=1000"))
    if (is.null(recent) || is.null(old)) stop("Missing public settlement history. Retry or choose another series.")
    releases <- function(r) {
        m <- r$markets
        if (!length(m)) return(NULL)
        actual <- suppressWarnings(as.numeric(sub("%$","",gsub(",","",m$expiration_value))))
        end <- project_times(series,m$close_time)$horizon_end_utc
        # Round fractional settlement times up. Use the last settlement for a shared event.
        known <- project_utc(project_time(m$settlement_ts)+1)
        ok <- startsWith(m$event_ticker,paste0(series,"-")) & m$status=="finalized" &
              m$result %in% c("yes","no") & is.finite(actual) & end<=known & known<cutoff
        data.frame(horizon_end_utc=end,actual,resolved_utc=known)[which(ok),]
    }
    d <- rbind(releases(recent),releases(old))
    d <- d[order(d$horizon_end_utc,d$resolved_utc),]
    d <- d[!duplicated(d$horizon_end_utc,fromLast=TRUE),]
    days <- if (startsWith(series,"KXHIGH")) 1 else if (series %in% c("KXTSAW","KXJOBLESSCLAIMS")) 7 else 31
    age <- as.numeric(difftime(project_time(cutoff),project_time(d$horizon_end_utc),units="days"))
    if (sum(age<=days*10)<6 || min(age)>days*1.6+1)
        stop("Insufficient recent numeric releases. Choose a different live series.")
    list(rows=d[age<=days*10,],urls=c(recent$url,old$url),days=days)
}

# Climate analogues keep the same absolute strike and season across five previous years.
# The NOAA archive is a historical proxy. Only the contract source settles the target.
project_weather <- function(series,m,end) {
    station <- c(KXHIGHNY="NYC94728",KXHIGHPHIL="PHL13739",KXHIGHAUS="AUS13904",
                 KXHIGHDEN="DEN03017",KXHIGHMIA="MIA12839",KXHIGHTBOS="BOS14739",
                 KXHIGHTATL="ATL13874",KXHIGHLAX="LAX23174")[[series]]
    if (!grepl(paste0("CLI",substr(station,1,3)),m$rules_primary,fixed=TRUE) ||
        !grepl("The Weather Company",m$rules_primary,fixed=TRUE))
        stop("The weather station or resolution source changed.")
    target <- as.Date(end)-1
    centers <- as.Date(sprintf("%d-%s",as.integer(format(target,"%Y"))-5:1,format(target,"%m-%d")))
    if (anyNA(centers)) stop("Choose another date for a leap-day comparison.")
    code <- paste0("USW000",substring(station,4))
    url <- paste0("https://www.ncei.noaa.gov/access/services/data/v1?dataset=daily-summaries&stations=",
                  code,"&startDate=",min(centers)-34,"&endDate=",max(centers)+21,
                  "&dataTypes=TMAX&units=standard&format=json")
    d <- jsonlite::read_json(url,simplifyVector=TRUE)
    stopifnot(all(d$STATION==code),!anyDuplicated(d$DATE))
    date <- as.Date(d$DATE)
    t <- project_time(end)+as.numeric(date-target)*86400
    rows <- data.frame(horizon_end_utc=project_utc(t),actual=as.numeric(d$TMAX),
                       resolved_utc=project_utc(t+86400))
    list(rows=rows[is.finite(rows$actual),],url=url,centers=centers)
}

# Move every forecast origin back by the actual lead. Rebuild inputs at that origin,
# including forecasts made more than one release before the event.
project_panel <- function(series,event,m,archive) {
    cutoff <- event$cutoff_utc
    end <- event$horizon_end_utc
    lead <- as.numeric(difftime(project_time(end),project_time(cutoff),units="secs"))
    feed <- project_releases(series,cutoff)
    recent <- feed$rows
    weather <- startsWith(series,"KXHIGH")
    if (weather) {
        station <- project_weather(series,m,end)
        old <- station$rows
        recent$resolved_utc <- pmax(recent$resolved_utc,project_utc(project_time(recent$horizon_end_utc)+86400))
        feed$urls <- c(feed$urls,station$url)
        event$resolution_source <- "The Weather Company via Kalshi. Seasonal NOAA station highs are historical proxies."
        event$decision <- "Book a local ad that runs only if the temperature condition is met"
    } else {
        old <- archive[archive$row_id!="target",names(recent)]
        old$actual <- as.numeric(old$actual)
    }
    # Keep recent resolved forecasts too, without reaching across a hole in the source history.
    prior <- rbind(old,recent[recent$horizon_end_utc>max(old$horizon_end_utc),])
    target <- data.frame(horizon_end_utc=end,actual=NA_real_,resolved_utc=NA_character_)
    h <- rbind(prior,target)
    if (weather) {
        dates <- as.Date(h$horizon_end_utc)-1
        seasonal <- Reduce("|",lapply(station$centers,function(day) abs(as.numeric(dates-day))<=21))
        h <- h[seasonal | h$horizon_end_utc==end,]
    }
    h$cutoff_utc <- project_utc(project_time(h$horizon_end_utc)-lead)
    earliest <- project_utc(project_time(h$cutoff_utc)-10*feed$days*86400)
    indices <- lapply(seq_len(nrow(h)),function(i)
        tail(which(prior$resolved_utc<h$cutoff_utc[i] & prior$horizon_end_utc>=earliest[i]),6))
    usable <- lengths(indices)==6L
    h <- h[usable,]
    h$case_id <- event$case_id
    h$row_id <- ifelse(h$horizon_end_utc==end,"target",paste0("obs-",seq_len(nrow(h))))
    x <- prior[unlist(indices[usable]),]
    d <- data.frame(case_id=event$case_id,row_id=rep(h$row_id,each=6),part=rep(c("B","B","B","B","A","A"),nrow(h)),
                    observed=x$horizon_end_utc,available_utc=x$resolved_utc,value=x$actual)
    if (!all(tail(d$observed,6) %in% recent$horizon_end_utc))
        stop("The six current inputs cannot be verified. Choose a different series.")
    h$available_utc <- tapply(d$available_utc,d$row_id,max)[h$row_id]
    event$comparison <- switch(m$strike_type,greater="gt",less="lt",greater_or_equal="ge",between="between",
                               stop("Unsupported settlement rule. Choose another market."))
    h$threshold <- if (event$comparison=="lt") m$cap_strike else m$floor_strike
    h$upper <- if (event$comparison=="between") m$cap_strike else NA_real_
    h$outcome <- as.integer(switch(event$comparison,gt=h$actual>h$threshold,lt=h$actual<h$threshold,
                                   ge=h$actual>=h$threshold,between=h$actual>=h$threshold & h$actual<=h$upper))
    if (nrow(h)<80 || length(unique(na.omit(h$outcome)))<2)
        stop("Too few comparable outcomes on both sides of this strike. Choose another market.")
    h <- series_signal(h,d,0,event$comparison=="between")
    event$first <- "Last two numeric observations known by the cutoff"
    event$second <- "Four preceding numeric observations known by the cutoff"
    event$signal_label <- if (event$comparison=="between") "Smaller distance to either bound, positive inside" else
                          "Blended level minus the absolute threshold"
    event$lead <- paste(lead,"seconds before the observation ends")
    list(tables=list(cases=event,history=h,inputs=d),urls=feed$urls)
}

# A game contract can stay open after tip. Match both named teams and the date to
# the ESPN scoreboard, then use its scheduled tip. Neutral fixtures are not analogues.
project_games <- function(m,cutoff) {
    days <- as.character(result_day(cutoff)+0:1)
    normalize <- function(x) sub(" St[.]?$"," State",x)
    out <- lapply(days,function(day) {
        date <- as.Date(day)
        month <- as.integer(format(date,"%m"))
        prefix <- paste0("KXNCAAMBGAME-",format(date,"%y"),toupper(month.abb[month]),format(date,"%d"))
        rule <- m$rules_primary
        away <- m$yes_sub_title
        start <- paste0("If ",away," wins the ",away," vs ")
        ok <- startsWith(m$ticker,prefix) & startsWith(rule,start) &
              grepl(" men's college basketball game originally scheduled for ",rule,fixed=TRUE)
        if (!any(ok)) return(NULL)
        home <- sub(" men's college basketball game originally scheduled for .*","",substring(rule,nchar(start)+1L))
        key <- paste(normalize(away),normalize(home))
        url <- espn_board_url(day)
        board <- result_json(url)$events
        season <- as.integer(format(date,"%Y"))+(month>=7)
        g <- espn_schedule(board,season,in_progress=TRUE)
        if (!nrow(g)) return(NULL)
        g <- g[g$venue=="home" & g$date==day & g$start_utc>cutoff &
               g$start_utc<=project_utc(project_time(cutoff)+86400),]
        if (!nrow(g)) return(NULL)
        schools <- do.call(c,lapply(board,function(game) {
            sides <- game$competitions[[1]]$competitors
            setNames(vapply(sides,function(x) x$team$location,""),vapply(sides,function(x) x$team$id,""))
        }))
        matchups <- paste(normalize(schools[as.character(g$opponent_id)]),normalize(schools[as.character(g$team_id)]))
        i <- match(key,matchups)
        ok <- ok & !is.na(i) & !key %in% matchups[duplicated(matchups)]
        if (!any(ok)) return(NULL)
        g <- g[i[ok],]
        data.frame(ticker=m$ticker[ok],first_utc=g$start_utc,season,away=g$opponent_id,home=g$team_id,board=url)
    })
    do.call(rbind,out)
}

# Reuse the same rolling seven-hour panel as practice. At a different lead a row
# survives only if every team and opponent score was available at the new origin.
project_basketball <- function(event,game,archive,folder) {
    cutoff <- event$cutoff_utc
    lead <- as.numeric(difftime(project_time(game$first_utc),project_time(cutoff),units="secs"))
    h <- archive[archive$row_id!="target",]
    h$cutoff_utc <- project_utc(project_time(h$horizon_end_utc)-lead)
    d <- read.csv(file.path(folder,"margins.csv"))
    latest <- tapply(pmax(d$available_utc,d$opponent_latest_utc),d$fixture,max)
    h <- h[latest[h$row_id]<h$cutoff_utc,]
    if (nrow(h)<75) stop("Too few comparable games at this lead. Choose another market.")
    schedule <- function(team) {
        feed <- result_json(espn_team_url(team,game$season))
        if (!identical(feed$team$id,as.character(team))) stop("Missing ESPN team history.")
        g <- espn_schedule(feed$events,game$season,team)
        if (!nrow(g)) stop("No prior games available for an opponent.")
        # Add 36 hours to scheduled tip. Exclude any score that is not an official final.
        g$available <- project_utc(project_time(g$start_utc)+36*3600)
        g[is.finite(g$school_score) & g$available<cutoff,]
    }
    teams <- list(away=schedule(game$away),home=schedule(game$home))
    if (any(vapply(teams,nrow,0L)<6)) stop("Need six verified prior results for each team.")
    ids <- sort(unique(c(teams$away$opponent_id,teams$home$opponent_id)))
    opponents <- setNames(lapply(ids,schedule),ids)
    margins <- do.call(rbind,lapply(names(teams),function(side) {
        g <- teams[[side]]
        do.call(rbind,lapply(seq_len(nrow(g)),function(i) {
            z <- opponents[[as.character(g$opponent_id[i])]]
            z <- z[z$opponent_id!=g$team_id[i],]
            if (!nrow(z)) stop("Missing other games for an opponent. Choose another fixture.")
            data.frame(fixture=event$case_id,side,tip_utc=g$start_utc[i],available_utc=g$available[i],
                       scored=g$school_score[i],allowed=g$opponent_score[i],
                       opponent_net=sum(z$school_score-z$opponent_score),opponent_games=nrow(z),
                       opponent_latest_utc=max(z$available),game_id=g$id[i],team=g$name[i],opponent=g$opponent[i])
        }))
    }))
    points <- tapply(margins$scored-margins$allowed,margins$side,mean)
    target <- archive[archive$row_id=="target",]
    target$cutoff_utc <- cutoff
    target$horizon_end_utc <- game$first_utc
    target$available_utc <- max(margins$available_utc,margins$opponent_latest_utc)
    target$signal <- round(points["away"]-points["home"],6)
    h <- rbind(h,target)
    h$case_id <- event$case_id
    event$lead <- paste(lead,"seconds before scheduled tip")
    urls <- vapply(unique(c(game$away,game$home,ids)),espn_team_url,"",season=game$season)
    list(tables=list(cases=event,history=h,margins=margins),urls=c(game$board,urls))
}

project_rule <- function(m) trimws(paste(m$rules_primary,m$rules_secondary))

project_current <- function(e,m) {
    event <- market_case(e$quotes$case_id,packet=e$packet)$event
    if (!identical(event$yes_rule,project_rule(m))) return(FALSE)
    series <- sub("-.*","",m$ticker)
    if (series=="KXNCAAMBGAME") {
        game <- project_games(m,event$cutoff_utc)
        return(identical(game$first_utc,e$first_utc))
    }
    times <- project_times(series,m$close_time)
    identical(times$first_utc,e$first_utc) && identical(times$horizon_end_utc,event$horizon_end_utc)
}

project_target <- function(ticker,folder="data",cutoff=NULL,full=TRUE) {
    series <- sub("-.*","",ticker)
    if (!is.character(ticker) || length(ticker)!=1 || !series %in% names(project_series) ||
        !grepl("^[A-Z0-9]+-[A-Z0-9]+-[A-Z0-9.-]+$",ticker))
        stop("Choose a supported ticker with a public matched series.")
    r <- kalshi_read(paste0("markets/",ticker))
    m <- r$market
    if (!identical(m$ticker,ticker) || !identical(m$market_type,"binary") ||
        !isTRUE(nzchar(m$rules_primary)) || !isTRUE(startsWith(ticker,paste0(m$event_ticker,"-"))))
        stop("The exact public contract and terms could not be verified.")
    if (is.null(cutoff)) {
        q <- market_quotes(r,m)
        if (!isTRUE(nrow(q)==1L && q$spread_pp<=10.000001))
            stop("No open, two-sided market within ten points. Select another ticker.")
        cutoff <- r$observed
    }
    basketball <- series=="KXNCAAMBGAME"
    if (basketball) {
        game <- project_games(m,cutoff)
        if (NROW(game)!=1 || m$close_time<game$first_utc)
            stop("Choose a verified visiting team playing at a home site within 24 hours.")
        times <- list(first_utc=game$first_utc,horizon_end_utc=game$first_utc)
    } else times <- project_times(series,m$close_time)
    if (!isTRUE(m$open_time<=cutoff && cutoff<times$first_utc))
        stop("The contract observation must precede the event.")
    bar <- project_bar(series,ticker,cutoff)
    if (bar$quoted_utc<m$open_time) stop("The quote predates the market opening.")
    id <- tolower(gsub(".","p",ticker,fixed=TRUE))
    quotes <- data.frame(case_id=id,market_id=ticker,side="YES",quoted_utc=bar$quoted_utc,cutoff_utc=cutoff,
                         bid=bar$bid,ask=bar$ask,probability=(bar$bid+bar$ask)/2)
    archive <- market_case(project_series[[series]],folder)
    event <- archive$event
    event$case_id <- id
    event$question <- paste(m$title,m$yes_sub_title,sep=" · ")
    event$yes_rule <- project_rule(m)
    event$cutoff_utc <- cutoff
    event$horizon_end_utc <- times$horizon_end_utc
    if (!full) return(list(first_utc=times$first_utc,quotes=quotes,event=event))
    panel <- if (basketball) project_basketball(event,game,archive$history,folder) else
             project_panel(series,event,m,archive$history)
    csv <- function(d) paste(capture.output(write.csv(d,row.names=FALSE,na="")),collapse="\n")
    list(first_utc=times$first_utc,quotes=quotes,packet=lapply(panel$tables,csv),
         proof=list(quote_url=bar$url,history_urls=panel$urls),
         source=sub("historical/markets/","markets/",r$url,fixed=TRUE))
}
