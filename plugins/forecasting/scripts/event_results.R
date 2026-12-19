# Only public ESPN IDs and reporting dates leave the student's machine.
espn_basketball <- "https://site.api.espn.com/apis/site/v2/sports/basketball/mens-college-basketball/"
result_time <- function() format(Sys.time(),"%Y-%m-%dT%H:%M:%SZ",tz="UTC")

result_instant <- function(x) as.POSIXct(x,format="%Y-%m-%dT%H:%M:%SZ",tz="UTC")
result_day <- function(x) as.Date(result_instant(x),tz="America/New_York")

result_json <- function(url) {
    old <- options(timeout=min(15,getOption("timeout")))
    on.exit(options(old))
    tryCatch({
        data <- suppressWarnings(jsonlite::read_json(url))
        if (is.list(data)) data else list()
    },error=function(err) {
        message("Public result unavailable. Retry later.")
        list()
    })
}

# Both a five-date score check and a full training history use this exact Treasury series.
cash_reports <- function(first,last) {
    stopifnot(all(grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",c(first,last))))
    category <- "Taxes - Withheld Individual/FICA"
    filter <- paste0("record_date:gte:",first,",record_date:lte:",last,
                     ",transaction_type:eq:Deposits,transaction_catg:eq:",category)
    url <- paste0("https://api.fiscaldata.treasury.gov/services/api/fiscal_service/v1/accounting/",
                  "dts/deposits_withdrawals_operating_cash?fields=",
                  URLencode("record_date,account_type,transaction_type,transaction_catg,transaction_today_amt",TRUE),
                  "&filter=",URLencode(filter,TRUE),"&sort=record_date&page%5Bsize%5D=10000")
    feed <- result_json(url)
    rows <- Filter(function(r) is.list(r) && identical(r$account_type,"Treasury General Account (TGA)") &&
        identical(r$transaction_type,"Deposits") && identical(r$transaction_catg,category),feed$data)
    dates <- vapply(rows,function(r) as.character(r$record_date)[1],"")
    amounts <- suppressWarnings(vapply(rows,function(r) as.numeric(r$transaction_today_amt)[1],numeric(1)))
    amounts[duplicated(dates) | duplicated(dates,fromLast=TRUE) | !is.finite(amounts)] <- NA_real_
    list(source=url,complete=isTRUE(feed$meta[["total-count"]]==length(feed$data)),
         history=data.frame(date=dates,withheld_millions=amounts))
}

# The statement reports the prior business day. Only an exact published row counts.
published_cash <- function(dates) {
    stopifnot(all(grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",dates)))
    rows <- data.frame(id=dates,actual=NA_real_,source=NA_character_,retrieved_utc=NA_character_)
    due <- which(dates<format(Sys.time(),"%Y-%m-%d",tz="America/New_York"))
    if (!length(due)) return(rows)
    data <- cash_reports(min(dates[due]),max(dates[due]))
    rows$source[due] <- data$source
    rows$retrieved_utc[due] <- result_time()
    if (data$complete)
        rows$actual[due] <- data$history$withheld_millions[match(dates[due],data$history$date)]
    rows
}

cash_snapshot <- function() {
    dates <- as.character(as.Date(Sys.time(),tz="America/New_York")-1:14)
    rows <- published_cash(dates)
    current <- head(rows[is.finite(rows$actual),],1)
    names(current)[1:2] <- c("date","withheld_millions")
    current
}

# Monthly Treasury Statement, table 2. The publisher labels months by their last day.
monthly_outlays <- function() {
    url <- paste0("https://api.fiscaldata.treasury.gov/services/api/fiscal_service/v1/accounting/",
                  "mts/mts_table_2?fields=record_date,current_month_budget_amt&filter=",
                  "classification_desc:eq:Total%20Outlays,record_date:gte:2000-01-01",
                  "&sort=record_date&page%5Bsize%5D=10000")
    feed <- result_json(url)
    dates <- as.Date(vapply(feed$data,"[[","","record_date"))
    values <- as.numeric(vapply(feed$data,"[[","","current_month_budget_amt"))/1e6
    months <- seq(as.Date("2015-03-01"),by="month",length.out=length(dates)+1L)
    if (!length(dates) || !isTRUE(feed$meta[["total-count"]]==length(dates)) ||
        !identical(dates,months[-1]-1) || any(!is.finite(values) | values<=0))
        return(NULL)
    list(source=url,history=data.frame(month=as.character(head(months,-1)),outlays_millions=values))
}

# Normalize the schedule, scoreboard and box score into the requested team's perspective.
espn_game <- function(event,team,in_progress=FALSE) {
    tryCatch({
        if (length(event$competitions)!=1L) return(NULL)
        contest <- event$competitions[[1]]
        if (!identical(contest$id,event$id) || !grepl("^[0-9]+$",event$id)) return(NULL)
        tip <- sub("T([0-9]{2}:[0-9]{2})Z$","T\\1:00Z",contest$date)
        timed <- isTRUE(contest$timeValid) || isTRUE(event$timeValid)
        sides <- contest$competitors
        ids <- vapply(sides,function(s) s$team$id,"")
        if (length(sides)!=2L || anyDuplicated(ids) || any(!grepl("^[0-9]+$",ids)) || !team %in% ids ||
            !identical(ids,vapply(sides,function(s) s$id,""))) return(NULL)
        if (ids[2]==team) sides <- rev(sides)
        venue <- if (contest$neutralSite) "neutral" else sides[[1]]$homeAway
        status <- contest$status$type
        if (identical(status$name,"STATUS_FINAL") && isTRUE(status$completed) && timed) {
            score <- vapply(sides,function(s) if (is.list(s$score)) s$score$value else as.numeric(s$score),numeric(1))
            if (any(!is.finite(score) | score<0 | score!=trunc(score)) || score[1]==score[2] ||
                !identical(sides[[1]]$winner,score[1]>score[2]) ||
                !identical(sides[[2]]$winner,score[2]>score[1])) return(NULL)
        } else if (identical(status$completed,FALSE) && (identical(status$name,"STATUS_SCHEDULED") ||
                    (in_progress && identical(status$state,"in") && tip<result_time()))) {
            score <- c(NA_real_,NA_real_)
        } else return(NULL)
        season_type <- if (is.null(event$seasonType)) event$season$type else event$seasonType$type
        data.frame(id=paste0("espn-",event$id),season=event$season$year,season_type,
                   competition_type=if (is.null(contest$type$id)) NA_integer_ else as.integer(contest$type$id),
                   start_utc=tip,timed,team_id=as.integer(team),venue,
                   opponent=sides[[2]]$team$displayName,opponent_id=as.integer(sides[[2]]$team$id),
                   school_score=score[1],opponent_score=score[2])
    },error=function(err) NULL)
}

espn_team_url <- function(team,season) {
    stopifnot(length(team)==1L,grepl("^[0-9]+$",team),length(season)==1L,grepl("^[0-9]{4}$",season))
    paste0(espn_basketball,"teams/",team,"/schedule?season=",season,"&seasontype=2")
}

espn_board_url <- function(day) {
    stopifnot(length(day)==1L,grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",day))
    paste0(espn_basketball,"scoreboard?dates=",gsub("-","",day),"&groups=50&limit=500")
}

espn_schedule <- function(events,season,team=NULL,in_progress=FALSE) {
    games <- do.call(rbind,lapply(events,function(event) {
        if (length(event$competitions)!=1L) return(NULL)
        sides <- event$competitions[[1]]$competitors
        if (length(sides)!=2L) return(NULL)
        id <- if (is.null(team)) sides[[1]]$team$id else team
        g <- espn_game(event,id,in_progress)
        if (is.null(g) || g$season!=season || g$season_type!=2 || !g$timed ||
            !g$venue %in% c("home","away","neutral") || is.na(result_instant(g$start_utc))) return(NULL)
        g$name <- sides[[if (sides[[1]]$team$id==id) 1 else 2]]$team$displayName
        g
    }))
    if (!NROW(games)) return(data.frame())
    if (anyDuplicated(games$id)) stop("Duplicate game ID. Check the ESPN schedule again.")
    games$date <- as.character(result_day(games$start_utc))
    games[order(games$start_utc,games$id),]
}

school_snapshot <- function(kit,school=kit$school) {
    team <- kit$options[[school]]
    stopifnot(length(team)==1L,grepl("^[0-9]+$",team))
    url <- paste0(espn_basketball,"teams/",team,"/schedule")
    feed <- result_json(url)
    if (!identical(feed$team$id,as.character(team))) return(data.frame())
    games <- do.call(rbind,lapply(feed$events,espn_game,team=team))
    if (!NROW(games)) return(data.frame())
    now <- result_time()
    games <- games[order(games$start_utc),]
    past <- tail(games[is.finite(games$school_score) & games$start_utc<now,],1)
    next_game <- head(games[is.na(games$school_score) & games$start_utc>now,],1)
    rows <- rbind(past,next_game)
    if (!nrow(rows)) return(data.frame())
    tip <- as.POSIXct(rows$start_utc,format="%Y-%m-%dT%H:%M:%SZ",tz="UTC")
    rows$start_utc[!rows$timed] <- NA_character_
    rows$timed <- NULL
    data.frame(status=ifelse(is.na(rows$school_score),"next scheduled","last final"),
               date=format(tip,"%Y-%m-%d",tz="America/New_York"),school,rows,
               source=url,retrieved_utc=now,row.names=NULL)
}

# Reconcile the whole team before using any individual line, including a reported DNP.
team_box <- function(box,team,score,threes=FALSE) {
    tryCatch({
        sides <- Filter(function(s) s$team$id==team,box$players)
        if (length(sides)!=1L || length(sides[[1]]$statistics)!=1L) return(NULL)
        stats <- sides[[1]]$statistics[[1]]
        players <- stats$athletes
        ids <- vapply(players,function(a) a$athlete$id,"")
        if (!length(ids) || anyDuplicated(ids) || any(!grepl("^[0-9]+$",ids))) return(NULL)
        fields <- c("minutes","points","assists","rebounds")
        idx <- match(fields,unlist(stats$keys))
        values <- t(vapply(players,function(a) {
            if (a$didNotPlay) return(c(0,NA,NA,NA))
            as.numeric(unlist(a$stats)[idx])
        },numeric(4)))
        colnames(values) <- fields
        played <- !vapply(players,function(a) a$didNotPlay,logical(1))
        v <- values[played,,drop=FALSE]
        if (any(!is.finite(v) | v<0 | v!=trunc(v)) || sum(v[,"points"])!=score) return(NULL)
        out <- data.frame(athlete_id=as.integer(ids),player=vapply(players,function(a) a$athlete$displayName,""),
                          played,values)
        if (threes) {
            field <- match("threePointFieldGoalsMade-threePointFieldGoalsAttempted",unlist(stats$keys))
            attempts <- vapply(players[played],function(a) unlist(a$stats)[field],"")
            out$threes <- NA_integer_
            made <- grepl("^[0-9]+-[0-9]+$",attempts)
            out$threes[which(played)[made]] <- as.integer(sub("-.*","",attempts[made]))
        }
        out
    },error=function(err) NULL)
}

player_snapshot <- function(snapshot) {
    game <- snapshot[snapshot$status=="last final",]
    if (nrow(game)!=1L || !grepl("^espn-[0-9]+$",game$id)) return(data.frame())
    url <- paste0(espn_basketball,"summary?event=",sub("^espn-","",game$id))
    feed <- result_json(url)
    report <- espn_game(feed$header,game$team_id)
    keys <- c("id","start_utc","season","opponent_id","venue","school_score","opponent_score")
    if (is.null(report) || !isTRUE(all(report[keys]==game[keys]))) return(data.frame())
    lines <- team_box(feed$boxscore,game$team_id,game$school_score,threes=TRUE)
    if (is.null(lines) || !any(lines$played)) return(data.frame())
    # A later play rules out an earlier finish. Only an End Game clock confirms one.
    clocks <- vapply(feed$plays,function(p) as.character(p$wallclock)[1],"")
    clocks <- clocks[which(clocks==format(result_instant(clocks),"%Y-%m-%dT%H:%M:%SZ",tz="UTC"))]
    last <- if (length(feed$plays)) tail(feed$plays,1)[[1]]
    data.frame(id=game$id,team_id=game$team_id,lines[lines$played,],source=url,
               last_play_utc=if (length(clocks)) max(clocks) else NA_character_,
               final_utc=if (identical(last$type$id,"402")) as.character(last$wallclock)[1] else NA_character_,
               retrieved_utc=result_time(),row.names=NULL)
}

published_results <- function(x) {
    activity <- x$activity[1]
    id <- unique(x$id)
    if (activity=="calendar") return(published_cash(id))
    stopifnot(length(id)==1)
    row <- data.frame(id,actual=NA_real_,source=NA_character_,retrieved_utc=NA_character_)
    if (activity=="outlays") {
        if (id<format(result_day(result_time()),"%Y-%m-01")) {
            report <- monthly_outlays()
            if (!is.null(report)) {
                row$actual <- report$history$outlays_millions[match(id,report$history$month)]
                row$source <- report$source
                row$retrieved_utc <- result_time()
            }
        }
        return(row)
    }
    g <- x[1,]
    stopifnot(grepl("^espn-[0-9]+$",id))
    if (activity=="players") {
        row$athlete_id <- g$athlete_id
        row$minutes <- NA_real_
    }
    if (result_time()<=g$first_utc) return(row)
    row$source <- paste0(espn_basketball,"summary?event=",sub("^espn-","",id))
    feed <- result_json(row$source)
    row$retrieved_utc <- result_time()
    game <- espn_game(feed$header,g$focal_id)
    if (is.null(game) || game$id!=id || is.na(game$school_score) || game$start_utc!=g$first_utc ||
        game$opponent_id!=g$opponent_id || game$venue!=g$venue) return(row)
    if (activity=="players") {
        focal <- g$school_is_focal==1
        stats <- team_box(feed$boxscore,if (focal) g$focal_id else g$opponent_id,
                          if (focal) game$school_score else game$opponent_score)
        if (!is.null(stats) && g$athlete_id %in% stats$athlete_id) {
            fields <- c("played","minutes","points","assists","rebounds")
            row[fields] <- stats[stats$athlete_id==g$athlete_id,fields]
        }
    } else {
        margin <- game$school_score-game$opponent_score
        row$actual <- if (activity=="margin") margin else as.integer(margin>0)
    }
    row
}
