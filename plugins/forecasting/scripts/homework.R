# Reconstruct each target from its original public observation time.
homework_games <- function(games,counts,as_of,untied) {
    if (!nrow(games)) return(data.frame())
    keep <- games$start_utc>as_of
    g <- current_matchups(games[keep,],counts)
    if (nrow(g) && untied) g <- g[g$win_pct_gap!=0,]
    if (!nrow(g)) return(data.frame())
    first <- g$school_is_focal
    nov7 <- as.Date(paste0(g$season-1,"-11-07"))
    day <- as.integer(as.Date(g$date)-nov7)+as.integer(format(nov7,"%u"))-1L
    data.frame(game_id=g$id,start_utc=g$start_utc,season=g$season,day,date=g$date,
        focal_id=ifelse(first,g$team_id,g$opponent_id),focal=ifelse(first,g$name,g$opponent),
        opponent_id=ifelse(first,g$opponent_id,g$team_id),opponent=ifelse(first,g$opponent,g$name),
        g[c("venue","efg_gap","orb_gap","tov_gap","ftr_gap","win_pct_gap","prior_pace")],
        tied_prior=as.integer(g$win_pct_gap==0),school_is_focal=as.integer(first),row.names=NULL)
}

homework_basketball <- function(kit,team,folder,prior_id,as_of,review) {
    day <- result_day(as_of)
    season <- as.integer(format(day,"%Y"))+(format(day,"%m")>="07")
    counts <- read.csv(file.path(folder,"team_seasons.csv"))
    counts <- counts[counts$season==season-1,]
    if (!nrow(counts)) stop("This course release has no team counts for the preceding season.")
    if (!is.character(team) || length(team)!=1L || !team %in% names(kit$options))
        stop("Choose a school in this release.")
    id <- kit$options[[team]]
    url <- espn_team_url(id,season)
    feed <- result_json(url)
    if (!identical(feed$team$id,as.character(id)) || !isTRUE(feed$requestedSeason$year==season))
        stop("Could not confirm the ESPN schedule for ",team,". Retry before submitting.")
    age <- difftime(result_instant(result_time()),result_instant(feed$timestamp),units="hours")
    if (!isTRUE(abs(age)<=24)) stop("The ESPN schedule is stale. Refresh before submitting.")
    schedule <- espn_schedule(feed$events,season,id,in_progress=TRUE)
    games <- homework_games(schedule,counts,as_of,kit$activity=="alerts")
    games <- games[!games$game_id %in% prior_id,]
    if (!nrow(games)) stop("No eligible new fixture for ",team," on the published schedule. ",
                           if (review) "Check the original schedule." else "Choose another school for this round only.")
    # A previously untimed fixture can appear ahead of the submitted margin game.
    if (!review || kit$activity!="margin") games <- head(games,1)
    games$school <- team
    event <- list(games=games,source=url,first_utc=games$start_utc[1])
    if (kit$activity=="players") {
        # A game tipped yesterday may still have been underway at the original forecast time.
        played <- schedule[is.finite(schedule$school_score) & schedule$date<as.character(day),]
        repeat {
            if (!nrow(played)) stop(if (review) "No verified qualifying game at the original forecast time."
                                    else "No completed game before today. Choose another school for this round.")
            last <- tail(played,1)
            box <- player_snapshot(transform(last,status="last final"))
            if (!nrow(box)) stop("Could not reconcile the latest ESPN box for ",team,". Retry before submitting.")
            clock <- box$last_play_utc[1]
            if (valid_utc(clock) && clock>as_of) {
                played <- head(played,-1)
                next
            }
            # At capture ESPN reports the final live. On a later review its finish needs a timestamp.
            finish <- box$final_utc[1]
            if (review && (!valid_utc(finish) || finish<last$start_utc || finish>as_of))
                stop("Unverified qualifying game. Check whether ",last$id," was final at ",as_of,".")
            break
        }
        p <- read.csv(file.path(folder,"prior_players.csv"))
        p <- p[p$season==season-1 & p$minutes>=200 & p$athlete_id %in% box$athlete_id[box$minutes>0],]
        if (!nrow(p) || anyDuplicated(p$athlete_id))
            stop("No verified returning player for ",team,". Choose another school for this round.")
        event$players <- data.frame(school=team,team_id=id,prior_team=p$team,
            p[c("athlete_id","player","minutes","points","assists","rebounds")],
            last_game=last$id,last_date=last$date,last_minutes=box$minutes[match(p$athlete_id,box$athlete_id)],
            row.names=NULL)
        event$source <- c(url,box$source[1])
    }
    event
}

homework_cash <- function(folder,as_of,through) {
    today <- result_day(as_of)
    holidays <- as.Date(read.csv(file.path(folder,"holidays.csv"))$date)
    days <- today + (-10:14)
    transactions <- days[format(days,"%u")<="5" & !days %in% holidays]
    dates <- as.character(head(transactions[transactions>today],5))
    if (length(dates)!=5L || as.integer(substr(dates[5],1,4))>max(as.integer(format(holidays,"%Y"))))
        stop("The course holiday calendar does not cover these dates.")
    first <- as.POSIXct(dates[1],tz="America/New_York")
    reports <- cash_reports("2024-01-01",as.character(today-1))
    h <- reports$history
    if (!reports$complete || !nrow(h) || h$date[1]!="2024-01-02" || anyNA(h) ||
        is.unsorted(h$date,strictly=TRUE) || max(as.Date(h$date))>=today)
        stop("The Treasury history is missing, incomplete or ambiguous. Refresh before submitting.")
    # The last business day's report may have appeared since the forecast was made.
    if (!is.null(through)) h <- h[h$date<=through,]
    # The statement is due by 4 pm Eastern on the next bank day. Accept an earlier posting that day.
    deposits <- head(transactions,-1)
    releases <- tail(transactions,-1)
    before_release <- format(result_instant(as_of),"%H",tz="America/New_York")<"16"
    recent <- c(max(deposits[releases<=today-before_release]),max(deposits[releases<=today]))
    if (!nrow(h) || !tail(as.Date(h$date),1) %in% recent)
        stop("The latest Treasury history is stale or premature. Retry the public source.")
    list(history=h,dates=dates,before_release=before_release,source=reports$source,first_utc=format(first,"%Y-%m-%dT%H:%M:%SZ",tz="UTC"))
}

homework_outlays <- function(as_of,through) {
    report <- monthly_outlays()
    if (is.null(report)) stop("The monthly Treasury statement is incomplete. Retry before submitting.")
    month <- as.Date(format(result_day(as_of),"%Y-%m-01"))
    target <- seq(month,by="month",length.out=2L)[2]
    h <- report$history
    # On a later review, compare the original prefix even if more statements have appeared.
    if (!is.null(through)) h <- h[h$month<=through,]
    if (!nrow(h) || !tail(as.Date(h$month),1) %in% seq(month,by="-1 month",length.out=3L)[-1])
        stop("Check the latest published month. Retry if the statement is stale or premature.")
    first <- as.POSIXct(as.character(target),tz="America/New_York")
    list(history=h,target=as.character(target),source=report$source,
         first_utc=format(first,"%Y-%m-%dT%H:%M:%SZ",tz="UTC"))
}

homework_event <- function(kit,as_of,team=NULL,prior_id=NULL,folder="data",through=NULL,review=FALSE) {
    switch(kit$activity,
        calendar=homework_cash(folder,as_of,through),
        outlays=homework_outlays(as_of,through),
        homework_basketball(kit,team,folder,prior_id,as_of,review))
}
