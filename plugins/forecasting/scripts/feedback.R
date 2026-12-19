# Run inside the activity folder after the student has saved a decision.
saved_rows <- function(kit) {
    file <- "evidence/predictions.csv"
    if (!file.exists(file)) stop("Save your forecast first: ",file)
    x <- read.csv(file)
    stopifnot(nrow(x)>0,all(c("activity","release_id","plugin_version","locked_at","reason") %in% names(x)),
              all(x$activity==kit$activity),all(x$release_id==kit$release_id),
              all(x$plugin_version==kit$plugin_version),!anyNA(x[c("reason","locked_at")]),all(nzchar(trimws(x$reason))),
              all(nzchar(x$locked_at)))
    x
}

# Compare the public reading with the exact dates and units of the course release.
published <- function(kit, file, fetch, select=identity) {
    reference <- select(read.csv(published_file(kit,file)))
    stopifnot(nrow(reference)>0L,!anyNA(reference))
    live <- tryCatch(fetch(reference),error=function(e) NULL)
    if (is.data.frame(live) && identical(names(live),names(reference)) &&
        isTRUE(all.equal(live,reference,check.attributes=FALSE,scale=1,tolerance=1e-10))) {
        message("Public source checked ",format(Sys.time(),"%Y-%m-%d %H:%M UTC",tz="UTC"),
                ". Reported values match the course dates.")
        return(live)
    }
    message(if (is.null(live)) "Public lookup unavailable. " else "The online values differ from the saved series. ",
            "Using published observations archived for ",kit$release_date,". This is a dated check.")
    reference
}

# One local, ungraded comparison per lab. Never rotate the original call to a newer target.
save_example <- function(rows) {
    path <- "evidence/current-example.csv"
    if (!file.exists(path)) {
        if (!NROW(rows)) return(NULL)
        rows$checked_utc <- format(Sys.time(),"%Y-%m-%dT%H:%M:%SZ",tz="UTC")
        write.csv(rows,path,row.names=FALSE)
        message("Kept the first comparison in ",path," for your next visit. No upload.")
    }
    read.csv(path)
}

check_game <- function() {
    call <- save_example(NULL)
    if (is.null(call)) return()
    stopifnot(nrow(call)==1L,grepl("^espn-[0-9]+$",call$id),call$retrieved_utc<call$start_utc)
    result <- NULL
    if (call$start_utc<result_time()) {
        url <- paste0(espn_basketball,"summary?event=",sub("^espn-","",call$id))
        result <- espn_game(result_json(url)$header,call$team_id)
    }
    keys <- c("id","start_utc","season","team_id","opponent_id","venue")
    if (is.null(result) || !isTRUE(all(result[keys]==call[keys])) || is.na(result$school_score)) {
        message("No matching final yet for ",call$id,". Keep the original call.")
        return()
    }
    message("Original matchup · ESPN · ",result_time()," · ",url)
    margin <- result$school_score-result$opponent_score
    if ("p_focal" %in% names(call)) {
        actual <- as.integer((margin>0)==call$school_is_focal)
        print(data.frame(call[c("id","focal","p_focal","equal","double")],
            actual,error=actual-call$p_focal,brier=(actual-call$p_focal)^2,
            equal_loss=as.integer(call$equal!=actual),
            double_loss=ifelse(call$double,1-actual,2*actual)),row.names=FALSE)
    } else {
        print(data.frame(call[c("id","school","opponent","base","selected")],margin,
            base_error=margin-call$base,selected_error=margin-call$selected),row.names=FALSE)
    }
}

show_games <- function(g,forecasts) {
    display <- data.frame(g[c("id","date","status","school","opponent")],forecasts,
        school_margin=g$school_score-g$opponent_score,g[c("source","retrieved_utc")])
    scheduled <- g$status=="next scheduled"
    pending <- scheduled & (is.na(g$start_utc) | g$start_utc<=result_time())
    if (any(pending)) {
        display$status[pending] <- "tipoff pending"
        display[pending,names(forecasts)] <- NA
        message("Check again when ESPN confirms a future tipoff. No forecast saved for this matchup.")
    }
    message("ESPN · the last final is a reconstruction. A new matchup cannot replace a saved call.")
    print(display,row.names=FALSE)
    i <- which(scheduled & !pending)
    if (length(i)==1L) {
        # Inputs use the weaker side's venue. Match the saved event from the school's side.
        game <- g[i,c("start_utc","season","team_id","opponent_id","school_is_focal")]
        game$venue <- g$school_venue[i]
        save_example(data.frame(display[i,],game))
    }
    invisible(NULL)
}

efficiency_today <- function(kit,base,fit) {
    check_game()
    g <- current_matchups(school_snapshot(kit))
    if (!nrow(g)) return(message("No verified current matchup with both prior seasons available."))
    sign <- ifelse(g$school_is_focal,1,-1)
    show_games(g,data.frame(base=sign*predict(base,g),selected=sign*predict(fit,g)))
}

# A separate, ungraded illustration. A saved school takes precedence over the Duke example.
win_today <- function(saved) {
    school <- list(school="Duke",options=list(Duke=150))
    for (folder in c("players","margin","efficiency","alerts")) {
        path <- file.path("..",folder,"manifest.json")
        if (!file.exists(path)) next
        prior <- jsonlite::read_json(path)
        if (prior$release_id==saved$release_id[1]) {
            school <- prior
            break
        }
    }
    check_game()
    g <- current_matchups(school_snapshot(school))
    if (!nrow(g)) return(message("No verified current matchup with both prior seasons available."))
    g <- g[g$win_pct_gap!=0,]
    if (!nrow(g)) return(message("No current matchup with a distinct weaker side."))
    fit <- win_models(read.csv("data/games.csv"))[[saved$model[which(saved$selected)[1]]]]
    p <- predict(fit,g,type="response")
    message("Same 2019 fit applied now. Review the weaker side.")
    show_games(g,data.frame(focal=ifelse(g$school_is_focal,g$school,g$opponent),p_focal=p,
        p_school=ifelse(g$school_is_focal,p,1-p),equal=p>=saved$equal[1],double=p>=saved$double[1]))
}

lab_feedback <- function(kit) {
    old <- options(timeout=12,digits=10)
    on.exit(options(old))
    saved <- saved_rows(kit)
    helper <- switch(kit$activity,weather="weather.R",auctions="auctions.R",
                     benchmarks=,receipts="receipts.R","win-lab"="game_tools.R",
                     stop("Open a supported lab folder."))
    if (kit$activity %in% c("benchmarks","receipts")) source(file.path(scripts,"monthly.R"))
    source(file.path(scripts,helper))
    if (kit$activity=="weather") return(weather_feedback(kit,saved))
    results <- switch(kit$activity,
        auctions=auction_feedback(kit,saved),
        "win-lab"=win_feedback(saved),
        receipt_feedback(kit,saved))
    if (kit$activity=="auctions") {
        message("Check one recent auction · USD")
        results <- subset(results,date==max(date),select=c(date,cusip,model,selected,prediction,lower,upper,actual))
    }
    print(results,row.names=FALSE)
    if (kit$activity=="win-lab") {
        source(file.path(scripts,"event_results.R"))
        win_today(saved)
    }
}

if (sys.nframe()==0L) {
    script <- sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)[1])
    scripts <- dirname(normalizePath(script))
    .libPaths(c("../.course/library",.libPaths()))
    source(file.path(scripts,"course.R"))
    source(file.path(scripts,"acquire.R"))
    lab_feedback(verify_kit())
}
