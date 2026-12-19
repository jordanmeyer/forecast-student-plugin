# A student captures a dated public target. Canvas records the original submission.
valid_utc <- function(value) {
    if (!is.character(value) || length(value)!=1L || is.na(value)) return(FALSE)
    fmt <- "%Y-%m-%dT%H:%M:%SZ"
    identical(value,format(as.POSIXct(value,format=fmt,tz="UTC"),fmt,tz="UTC"))
}

# Local inputs are for analysis only. The CSV is sufficient to check the result.
open_event <- function() {
    kit <- verify_kit()
    if (!file.exists("evidence/event.json")) stop("Run prepare.R for a new draft.")
    e <- jsonlite::read_json("evidence/event.json",simplifyVector=TRUE)
    stopifnot(e$activity==kit$activity,e$release_id==kit$release_id,
              e$mode %in% c("live","rehearsal"),valid_utc(e$issued_utc),valid_utc(e$first_utc),e$issued_utc<e$first_utc)
    e
}

# A substitute for one game leaves the student's saved school unchanged.
event_game <- function(e,team) {
    g <- e$games[e$games$school==team,]
    if (nrow(g)!=1L) stop("Choose an available school from this round. Keep your earlier school on the worksheet.")
    g
}

player_event <- function(e,team,athlete,folder="data") {
    g <- event_game(e,team)
    a <- e$players[e$players$school==team & e$players$athlete_id==athlete,]
    stopifnot(nrow(a)==1L,a$minutes>=200,a$last_minutes>0)
    fits <- player_models(prior_pairs(read.csv(file.path(folder,"players.csv"))))
    do.call(rbind,lapply(names(fits),function(metric) {
        prior <- 40*a[[sub("40$","",metric)]]/a$minutes
        next_player <- setNames(data.frame(prior),paste0("prior_",metric))
        data.frame(id=g$game_id,team,athlete_id=a$athlete_id,a[c("last_game","last_date","last_minutes")],
                   metric,start_utc=g$start_utc,prior,
                   prediction=as.numeric(predict(fits[[metric]],next_player)))
    }))
}

margin_event <- function(e,team,pick,folder="data") {
    g <- event_game(e,team)
    fits <- margin_models(read.csv(file.path(folder,"train.csv")))
    if (length(pick)!=1L || !pick %in% setdiff(names(fits),"mean"))
        stop("Choose shooting alone, shooting with venue or the full model. The mean is a benchmark only.")
    do.call(rbind,lapply(names(fits),function(model) {
        b <- predict(fits[[model]],g,interval="prediction")
        sign <- if (g$school_is_focal==1) 1 else -1
        data.frame(id=g$game_id,team,start_utc=g$start_utc,model,selected=model==pick,
                   prediction=sign*b[1],low=min(sign*b[2:3]),high=max(sign*b[2:3]))
    }))
}

deposit_event <- function(e,models,reference=1,scale="day",fallback="calendar") {
    stopifnot(length(models)==5L,reference %in% 1:5,scale %in% c("day","year"))
    paths <- cash_week(e$history,e$dates,reference,reference,fallback)$paths
    paths <- paths[paths$model!=if (scale=="day") "calendar_year" else "calendar_day",]
    paths$id <- as.character(paths$date)
    paths$selected <- paths$model==models[match(paths$id,e$dates)]
    stopifnot(sum(paths$selected)==5,all(is.finite(paths$prediction[paths$selected])))
    data.frame(paths,reference,scale,policy=fallback)
}

scout_event <- function(e,team,pick,window,folder="data",fits=scout_models(read.csv(file.path(folder,"train.csv")))) {
    stopifnot(window %in% c("all","late"))
    g <- event_game(e,team)
    stopifnot(pick %in% names(fits),g$tied_prior==0)
    dev <- read.csv(file.path(folder,"development.csv"))
    d <- if (window=="late") subset(dev,day>75) else dev
    best <- choose_cutoff(cutoffs(d$focal_win,predict(fits[[pick]],d,type="response")))
    if (!nrow(best)) stop("Choose a rule that satisfied the scout's constraint on development games.")
    data.frame(id=g$game_id,team,start_utc=g$start_utc,alert_card(fits,g,pick,window,best$threshold,max(dev$date)))
}

outlay_event <- function(e,season,alpha,pick) {
    rows <- outlay_forecasts(e,season,alpha)
    stopifnot(length(pick)==1L,pick %in% rows$model)
    data.frame(id=rows$date,rows,season,alpha,selected=rows$model==pick)
}

project_event <- function(e,id,rule,weight,personal,action,k=NULL,custom=NULL,folder="data") {
    event <- market_case(id,packet=e$packet)$event
    q <- e$quotes[e$quotes$case_id==id,]
    stopifnot(nrow(q)==1L,q$side=="YES",q$quoted_utc<=event$cutoff_utc,event$cutoff_utc<=e$issued_utc,
              e$first_utc<=event$horizon_end_utc,action %in% c("act","pass"))
    rows <- market_rows(id,rule,k,custom,weight=weight,packet=e$packet,folder=folder)
    data.frame(id=rows$row_id,rows,market_id=q$market_id,quoted_utc=q$quoted_utc,bid=as.numeric(q$bid),
               ask=as.numeric(q$ask),market=as.numeric(q$probability),personal=market_probability(personal),
               action,fee=as.numeric(event$cost),benefit=as.numeric(event$benefit))
}

# Public identifiers and the last observation make the forecast readable without the working folder.
forecast_record <- function(e,rows) {
    for (key in c("mode","issued_utc","first_utc")) rows[[key]] <- e[[key]]
    if (!is.null(e$games)) {
        g <- event_game(e,rows$team[1])
        stopifnot(all(rows$id==g$game_id))
        for (key in c("focal_id","opponent_id","school_is_focal","venue")) rows[[key]] <- g[[key]]
    }
    if (!is.null(e$history)) rows$data_through <- tail(e$history[[1]],1)
    rows
}

save_forecast <- function(e,rows,reason,sources) {
    stopifnot(identical(e,open_event()),nrow(rows)>0,length(sources)==1L,!is.na(sources),nzchar(trimws(sources)))
    if (e$mode=="rehearsal") message("REHEARSAL ONLY · never submit as a live forecast.")
    if (e$mode=="live") {
        if (e$activity=="project" && is.null(project_update(e))) stop("Recheck the quote before submitting.")
        if (result_time()>=e$first_utc) stop("Choose a new future target and redo the forecast.")
    }
    rows$sources <- sources
    stamp(forecast_record(e,rows),"evidence/live-forecast.csv",verify_kit(),reason)
}

saved_event <- function() {
    kit <- verify_kit()
    x <- read.csv("evidence/live-forecast.csv")
    stopifnot(nrow(x)>0,all(x$activity==kit$activity),all(x$release_id==kit$release_id))
    x
}

finish_project <- function(probability,action,reason) {
    x <- subset(saved_event(),id=="target")
    stopifnot(nrow(x)==1,x$activity=="project",action %in% c("act","pass"))
    card <- data.frame(x[c("case_id","market_id","cutoff_utc","mode","personal")],
                       prediction=market_probability(probability),action)
    stamp(card,"evidence/card.csv",verify_kit(),reason)
}

event_score <- function(x=saved_event(),results=NULL) {
    activity <- x$activity[1]
    if (is.null(results)) {
        if (x$mode[1]!="live") return(transform(x,status="pending",actual=NA_real_))
        results <- published_results(x)
        x[c("source","retrieved_utc")] <- results[match(x$id,results$id),c("source","retrieved_utc")]
    }
    y <- results
    if (activity=="players") {
        y <- y[y$athlete_id==x$athlete_id[1] & y$id==x$id[1],]
        if (!nrow(y)) return(transform(x,status="pending",actual=NA_real_))
        stopifnot(nrow(y)==1L)
        x$error <- NA_real_
        x$minutes <- y$minutes
        if (is.na(y$minutes)) return(transform(x,status="pending",actual=NA_real_))
        if (identical(y$played,FALSE)) return(transform(x,status="DNP",actual=NA_real_))
        if (y$minutes<10) return(transform(x,status="under 10 minutes",actual=NA_real_))
        x$actual <- 40*as.numeric(y[sub("40$","",x$metric)])/y$minutes
    } else {
        stopifnot(!anyDuplicated(y$id))
        x$actual <- y$actual[match(x$id,y$id)]
        if (activity=="margin" && x$school_is_focal[1]==0) x$actual <- -x$actual
    }
    x$status <- ifelse(is.na(x$actual),"pending","scored")
    x$status[is.finite(x$actual) & !is.finite(x$prediction)] <- "no prediction"
    x$error <- x$actual-x$prediction
    if (activity=="margin") x$covered <- x$actual>=x$low & x$actual<=x$high
    if (activity %in% c("calendar","outlays")) x$covered <- x$actual>=x$lower & x$actual<=x$upper
    if (activity=="alerts") {
        x$brier <- x$error^2
        x$scout_loss <- ifelse(x$alert,1-x$actual,2*x$actual)
    }
    x
}
