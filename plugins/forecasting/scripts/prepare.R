# Run from an activity folder after setup.R. No teacher-generated input.
script <- sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)[1])
scripts <- dirname(normalizePath(script,mustWork=FALSE))
source(file.path(scripts,"course.R"))
course_library()
for (name in c("events","event_results","game_tools","cash-calendar","homework"))
    source(file.path(scripts,paste0(name,".R")))

# A draft has no standing. Canvas timestamps the actual commitment.
prepare <- function(args) {
    kit <- verify_kit()
    if (kit$mode!="event") stop("Use a homework or project folder.")
    path <- "evidence/event.json"
    refresh <- "--refresh" %in% args
    args <- args[args!="--refresh"]
    prior_id <- NULL
    if (kit$activity=="margin") {
        if (!args[1] %in% c("--hw1-submitted","--hw1-unsubmitted"))
            stop("Confirm Homework 1 submission with --hw1-submitted or --hw1-unsubmitted.")
        prior_id <- "none"
        if (args[1]=="--hw1-submitted") {
            file <- "../players/evidence/live-forecast.csv"
            if (!file.exists(file)) stop("Restore the first Homework 1 attachment to ",file,".")
            previous <- read.csv(file,colClasses="character")
            prior_id <- unique(previous$id)
            if (!identical(unique(previous$release_id),kit$release_id) ||
                !identical(unique(previous$activity),"players") || !identical(unique(previous$mode),"live") ||
                length(prior_id)!=1L || !grepl("^espn-[0-9]+$",prior_id))
                stop("Check the first Homework 1 attachment for this release.")
        }
        args <- args[-1]
    }
    if (!refresh && file.exists(path)) {
        e <- open_event()
        if (!identical(e$prior_id,prior_id))
            stop("Homework 1 status or game changed. If Homework 2 is still a draft, use --refresh and redo it.")
        if (!length(args)) return(e)
    }
    now <- result_time()
    team <- kit$school
    if (kit$activity=="project") {
        for (name in c("markets","market_update","project"))
            source(file.path(scripts,paste0(name,".R")))
        if (!length(args) || (length(args)==2L && args[1]=="--series")) {
            project_menu(if (length(args)) args[2])
            return(NULL)
        }
        if (length(args)!=1L) stop("Choose one listed ticker.")
        target <- project_target(args[1])
    } else {
        if (length(args)>1L || (length(args) && kit$activity %in% c("calendar","outlays")))
            stop("Only an optional school name can be supplied for a game.")
        if (length(args)) team <- args[1]
        target <- homework_event(kit,team=team,prior_id=prior_id,as_of=now)
    }
    event <- c(list(release_id=kit$release_id,activity=kit$activity,mode="live",
                    issued_utc=if (kit$activity=="project") result_time() else now),target)
    if (kit$activity=="margin") event$prior_id <- prior_id
    dir.create("evidence",showWarnings=FALSE)
    stopifnot(event$first_utc>result_time())
    jsonlite::write_json(event,path,auto_unbox=TRUE,digits=NA,na="null",null="null")
    open_event()
}

e <- prepare(commandArgs(TRUE))
if (!is.null(e)) {
    cat(e$activity,"· captured",e$issued_utc,"· submit before",e$first_utc,"\n")
    for (key in c("dates","games","players","quotes")) if (!is.null(e[[key]])) print(e[[key]],row.names=FALSE)
    if (e$activity=="outlays") {
        cat("Latest statement",tail(e$history$month,1),"· target month",e$target,"· USD millions\n")
        print(tail(e$history,12),row.names=FALSE)
    }
    cat(c(e$source,e$proof$quote_url),sep="\n")
}
