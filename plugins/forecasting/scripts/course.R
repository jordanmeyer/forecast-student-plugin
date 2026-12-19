# Use the same project library in the launcher, activity scripts and replays.
course_library <- function(path="../.course/library") {
    if (!dir.exists(path)) stop("Run $course-setup in Forecasting first.")
    lib <- normalizePath(path,"/",mustWork=FALSE)
    # MXC can read a package but cannot look up its parent folders. Let R use
    # its full-path fallback only for existing entries in this library.
    if (.Platform$OS.type=="windows" &&
        inherits(try(normalizePath(lib,mustWork=TRUE),silent=TRUE),"try-error")) {
        suppressMessages(trace("normalizePath",where=baseenv(),print=FALSE,tracer=bquote({
            if (all(startsWith(paste0(chartr("\\","/",path),"/"),.(paste0(lib,"/")))) &&
                all(file.exists(path))) mustWork <- FALSE
        })))
    }
    .libPaths(lib,include.site=FALSE)
    invisible(lib)
}

# Run from the activity folder. The blank response sheet becomes the student's own work.
verify_kit <- function() {
    kit <- jsonlite::read_json("manifest.json")
    expected <- unlist(kit$sha256)
    actual <- tools::sha256sum(names(expected))
    changed <- names(expected)[is.na(actual) | actual != expected]
    if (length(changed)) stop("Restore the matching course files: ", paste(changed, collapse=", "))
    kit
}

# Public observations live apart from the fitting data and are tied to one course release.
published_file <- function(kit, file) {
    key <- paste(kit$activity,file,sep="/")
    folder <- file.path("..","course","published")
    path <- file.path(folder,key)
    index <- jsonlite::read_json(file.path(folder,"checksums.json"))
    stopifnot(identical(kit$release_id,index$release_id),
              identical(unname(tools::sha256sum(path)),index$files[[key]]))
    path
}

# Run once, outside the replay script. Canvas records the authoritative submission time.
freeze <- function(rows, file, keys, reason, targets) {
    kit <- verify_kit()
    stopifnot(nrow(rows) > 0, length(keys) > 0, !anyNA(rows[keys]), !anyDuplicated(rows[keys]))
    # The assigned dates or IDs come from the starter, independently of the fitted rows.
    by <- names(targets)
    stopifnot(is.data.frame(targets), length(by)>0, all(by %in% keys),
              !anyNA(targets), !anyDuplicated(targets))
    complete <- function(x, expected) {
        nrow(x)==nrow(expected) && !anyDuplicated(x) && nrow(merge(x, expected, by=by))==nrow(expected)
    }
    if (!complete(unique(rows[by]), targets)) stop("Forecast targets differ from the assigned dates or IDs.")
    if (!is.numeric(rows$prediction)) stop("Supply a numeric prediction column.")
    chosen <- rows$selected
    if (!is.logical(chosen) || anyNA(chosen) || !complete(rows[chosen,by,drop=FALSE], targets))
        stop("Mark one choice per assigned target in selected with TRUE or FALSE.")
    if (!all(is.finite(rows$prediction))) stop("A required prediction is missing or nonfinite.")
    stamp(rows, file, kit, reason)
}

stamp <- function(rows, file, kit, reason) {
    if (kit$mode!="event" && file.exists(file)) stop("Already saved. Keep the original file.")
    stopifnot(length(reason)==1, !is.na(reason), nzchar(trimws(reason)))
    for (field in intersect(c("activity","station","school","stock"),names(kit))) {
        if (field %in% names(rows) && any(rows[[field]] != kit[[field]])) stop("Wrong ", field," in the submitted rows.")
        rows[[field]] <- kit[[field]]
    }
    release_id <- kit$release_id
    if ("release_id" %in% names(rows) && any(rows$release_id != release_id))
        stop("The release differs from the supplied forecast rows.")
    rows$release_id <- release_id
    rows$plugin_version <- kit$plugin_version
    if (kit$mode!="event") rows$locked_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz="UTC")
    rows$reason <- reason
    write.csv(rows, file, row.names=FALSE, na="")
    invisible(rows)
}

# Several models can forecast the same outcome. Preserve their order and pending rows.
join_outcomes <- function(predictions, actuals, by, partial=FALSE) {
    stopifnot(nrow(predictions) > 0, length(by) > 0, !anyNA(predictions[by]),
              !anyNA(actuals[by]), !anyDuplicated(actuals[by]))
    if (length(setdiff(intersect(names(predictions), names(actuals)), by)))
        stop("Select outcome columns separately from forecast fields.")
    predictions$.row <- seq_len(nrow(predictions))
    actuals$.published <- rep(TRUE, nrow(actuals))
    x <- merge(predictions, actuals, by=by, all=TRUE)
    if (anyNA(x$.row)) stop("Unexpected outcome key.")
    x$.published <- !is.na(x$.published)
    if (!partial && !all(x$.published)) stop("Missing outcome key.")
    x <- x[order(x$.row), ]
    x$.row <- NULL
    x
}
