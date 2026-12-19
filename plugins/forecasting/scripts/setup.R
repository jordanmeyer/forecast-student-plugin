args <- commandArgs(TRUE)
activity <- if (length(args)) args[[1]] else "setup"
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value=TRUE)[1])
scripts <- dirname(normalizePath(script,mustWork=FALSE))
plugin <- dirname(scripts)
if (!grepl("^[a-z][a-z-]*$", activity)) stop("Use a named course activity.")
if (file.exists("manifest.json")) stop("Open the Forecasting project, not an activity folder.")
if (getRversion() < "4.6.0" || getRversion() >= "4.7.0" || .Platform$pkgType == "source")
    stop("Use the course launcher to install the desktop build of R 4.6.x.")

source(file.path(scripts,"course.R"))
lib <- ".course/library"
if (activity=="setup") {
    source(file.path(scripts,"desktop.R"))
    check_permissions(args[-1])
    dir.create(lib,recursive=TRUE,showWarnings=FALSE)
}
lib <- course_library(lib)
if (activity=="setup") install_packages(lib)
version <- jsonlite::read_json(file.path(plugin,"plugin.json"))$version
release <- readLines(file.path(plugin,"release.txt"))

if (activity=="setup") {
    dir.create(activity,showWarnings=FALSE)
    setwd(activity)
    save_report(list(release_id=release,plugin_version=version),check_tools())
    quit(status=0)
}

# Course files are issued separately and never installed as code.
src <- file.path("course",activity)
if (!file.exists(file.path(src,"manifest.json")))
    stop("Open the matching class materials in Forecasting/course before starting this activity.")
src <- normalizePath(src,mustWork=FALSE)
kit <- jsonlite::read_json(file.path(src,"manifest.json"))
if (!identical(kit$activity,activity) || !identical(kit$plugin_version,version) || !identical(kit$release_id,release))
    stop("The plugin and class materials are from different releases. Open the matching class materials.")
source(file.path(scripts,"acquire.R"))
dir.create(activity,showWarnings=FALSE)
setwd(activity)
option <- if (length(args) > 1L) trimws(args[2]) else ""
score <- option == "score"
groups <- list(school=c("players","margin","efficiency","alerts"), station="weather", stock="beta")
field <- names(groups)[vapply(groups, function(g) activity %in% g, logical(1))]
if (length(field)) {
    saved <- character()
    for (sibling in groups[[field]]) {
        path <- file.path("..", sibling, "manifest.json")
        if (!file.exists(path)) next
        prior <- jsonlite::read_json(path)
        if (prior$release_id != kit$release_id)
            stop("This project has a different release. Use one project per course release.")
        saved <- c(saved, prior[[field]])
    }
    codes <- unique(toupper(c(saved, if (!score && nzchar(option)) option)))
    if (field=="stock") {
        source(file.path(scripts,"beta-returns.R"))
        if (!stock_ticker(tail(codes,1))) {
            cat("Choose a company stock quoted in USD with 61 month ends matching SPY. Pass its ticker, for example beta KO.\n")
            quit(status=0)
        }
        # An unsuccessful lookup must not lock the student into an unusable ticker.
        if (length(codes)>1L && file.exists("acquisition/fetch-failure.json") &&
            jsonlite::read_json("acquisition/fetch-failure.json")$stock==saved &&
            !file.exists("acquisition/request.json") && !file.exists("evidence/beta.csv")) {
            kit$stock <- saved
            prepare_activity(src,kit)
            sheet <- readLines("responses.md", encoding="UTF-8")
            stopifnot(sheet[2]==paste("Choice ·",saved))
            codes <- kit$stock <- tail(codes,1)
            sheet[2] <- paste("Choice ·",codes)
            writeLines(sheet,"responses.md",useBytes=TRUE)
            jsonlite::write_json(kit,"manifest.json",auto_unbox=TRUE,pretty=TRUE,digits=NA,null="null")
        }
    }
    if (length(codes) > 1L) stop("Keep your original ",field," choice for this release: ",saved[1])
    if (field == "school") {
        if (!length(codes)) {
            cat("Name a Division I school to follow for all four activities. The first accepted name is saved.\n")
            quit(status=0)
        }
        schools <- c(names(kit$options),names(kit$excluded))
        school <- schools[match(codes,toupper(schools))]
        if (is.na(school)) {
            matches <- schools[grepl(codes,toupper(schools),fixed=TRUE)]
            if (!length(matches)) cat("No matching school name. Check the spelling.\n")
            for (s in sort(matches)) cat(s, if (s %in% names(kit$excluded)) paste("· unavailable ·",kit$excluded[[s]]), "\n")
            cat("Ask for the exact school name before starting.\n")
            quit(status=0)
        }
        if (school %in% names(kit$excluded)) {
            cat(school,"is unavailable.",kit$excluded[[school]],"Choose another school by name.\n")
            quit(status=0)
        }
        codes <- school
    }
    if (field == "station") {
        source(file.path(scripts,"weather.R"))
        menu <- jsonlite::read_json(file.path(dirname(src),"stations.json"))
        if (!length(codes) || !codes %in% names(menu)) {
            weather_choices(menu,option,dirname(src))
            cat("Wait for the student to choose a station. Start with its exact NOAA ID.\n")
            quit(status=0)
        }
    }
    kit[[field]] <- codes
    cat(if (length(saved)) "Saved" else "Selected",field,codes,"\n")
    if (field=="station") {
        kit$location <- menu[[codes]]$name
        kit$sha256[["data/weather.csv"]] <- menu[[codes]]$sha256
        cat(kit$location,"· NOAA GHCN-Daily · 1961-2025 ·",weather_url(codes,"1961-01-01","2025-12-31",weather_fields),"\n")
    }
}
resuming <- file.exists("manifest.json")
kit <- prepare_activity(src, kit)
if (activity=="receipts" && !requireNamespace("prophet",quietly=TRUE))
    message("Prophet binary unavailable. Fit seasonal Holt-Winters in R for the same comparison.")
if (file.exists("evidence/predictions.csv") && kit$mode!="event") {
    source(file.path(scripts,"feedback.R"))
    lab_feedback(kit)
}
if (activity=="efficiency" && resuming) {
    source(file.path(scripts,"event_results.R"))
    source(file.path(scripts,"feedback.R"))
    check_game()
}
if (activity %in% c("project","rehearsal")) source(file.path(scripts,"market_update.R"))
if (activity=="rehearsal") market_example()
if (kit$mode=="event") {
    dir.create("evidence",showWarnings=FALSE)
    source(file.path(scripts,"events.R"))
    source(file.path(scripts,"event_results.R"))
    if (activity=="project") for (name in c("markets","project")) source(file.path(scripts,paste0(name,".R")))
    saved <- file.exists("evidence/live-forecast.csv")
    if (saved) {
        cat("Checking the local CSV. After upload, use the unchanged first Canvas attachment.\n")
        if (activity=="project") project_update()
        else if (activity=="calendar") {
            source(file.path(scripts,"cash-calendar.R"))
            cash_feedback(event_score())
        } else {
            check <- event_score()
            fields <- c("id","metric","model","minutes","prediction","actual","status","error","covered",
                        "brier","scout_loss","source","retrieved_utc")
            print(table(check$status))
            print(head(check[intersect(fields,names(check))],15),row.names=FALSE)
        }
    } else if (file.exists("evidence/event.json")) {
        cat("Draft · submit before",open_event()$first_utc,"\n")
    } else {
        cat("Historical results are open. Run prepare.R to find a future target.\n")
    }
    if (!saved && activity %in% c("players","margin","alerts","calendar")) {
        context <- if (activity=="calendar") cash_snapshot() else school_snapshot(kit)
        if (nrow(context)) {
            cat("Latest public context only · confirm the exact target separately.\n")
            print(context,row.names=FALSE)
            if (activity=="players") print(player_snapshot(context),row.names=FALSE)
        } else cat("Current public context unavailable. Keep the dated inputs.\n")
    }
}
cat("Course activity:", getwd(), "\nRelease:", kit$release_id, "\n")
if (resuming) {
    cat("Resume from the existing worksheet and saved work.\n")
    files <- list.files("evidence",pattern="[.](csv|R)$",recursive=TRUE)
    if (length(files)) cat("Saved evidence:", paste(files,collapse=", "), "\n")
}
dir.create("evidence", showWarnings=FALSE)
writeLines(c(paste("Activity", activity), paste("Release", kit$release_id), paste("Plugin", version), paste("Rscript", file.path(R.home("bin"), "Rscript")),
             capture.output(sessionInfo())),
           "evidence/environment.txt")
cat("R ready:", R.version.string, "\nRscript:",file.path(R.home("bin"),"Rscript"),"\n")
