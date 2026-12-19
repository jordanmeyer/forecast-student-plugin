# Fill only the training cells of a dated calendar. Never save the raw publisher response.
publisher <- function(url) {
    if (!grepl("^https://(fred[.]stlouisfed[.]org/graph/fredgraph[.]csv|api[.]fiscaldata[.]treasury[.]gov/services/)", url))
        stop("Unknown course data source.")
    tmp <- tempfile()
    on.exit(unlink(tmp))
    download.file(url, tmp, mode="wb", quiet=TRUE, method="libcurl")
    if (startsWith(url, "https://fred.")) {
        x <- read.csv(tmp, colClasses="character", na.strings=NULL)
        v <- x[[2]]
        v[v == "."] <- ""
        # Treasury sometimes prints extra digits for the very same floating-point value.
        long <- grepl("[.][0-9]{9,}$", v)
        if (any(long)) {
            short <- sprintf("%.8f", as.numeric(v[long]))
            same <- as.numeric(short) == as.numeric(v[long])
            v[which(long)[same]] <- short[same]
        }
        # The release represents whole-number measurements as decimals.
        v <- sub("([.][0-9]*?)0+$", "\\1", v, perl=TRUE)
        v <- sub("[.]$", ".0", v)
        v[grepl("^[0-9]+$", v)] <- paste0(v[grepl("^[0-9]+$", v)], ".0")
        return(setNames(v, x$observation_date))
    }
    jsonlite::fromJSON(tmp)$data
}

acquire <- function(file, urls) {
    x <- read.csv(file, colClasses="character", na.strings=NULL)
    train <- if ("split" %in% names(x)) which(x$split == "train") else seq_len(nrow(x))
    dates <- x[[1]][train]
    if ("current" %in% names(urls)) {
        # The newer Treasury schema wins when auctions appear in both feeds.
        for (name in c("legacy", "current")) {
            bids <- publisher(urls[[name]])
            if (!NROW(bids)) next
            day <- if (name == "current") "comp_auction_close_date" else "auction_date"
            total <- if (name == "current") "grand_total_par_recog" else "total_tendered"
            i <- match(paste(dates, x$cusip[train]), paste(bids[[day]], bids$cusip))
            ok <- !is.na(i) & grepl("^[0-9]+$", bids[[total]][i])
            x$offering_dollars[train[ok]] <- bids$offering_amt[i[ok]]
            x$tendered_dollars[train[ok]] <- bids[[total]][i[ok]]
        }
    } else if ("withheld_millions" %in% names(urls)) {
        cash <- publisher(urls$withheld_millions)
        cash <- cash[cash$account_type == "Treasury General Account (TGA)", ]
        x$withheld_millions[train] <- cash$transaction_today_amt[match(dates, cash$record_date)]
    } else {
        for (field in names(urls)) {
            values <- publisher(urls[[field]])
            x[[field]][train] <- values[dates]
        }
    }
    out <- file(file, "wb")
    on.exit(close(out))
    write.table(x, out, quote=FALSE, sep=",", row.names=FALSE, eol="\n")
}

# The course project is the parent of the individual activity folders.
prepare_activity <- function(src, kit) {
    manifest <- jsonlite::toJSON(kit, auto_unbox=TRUE, pretty=TRUE, digits=NA, null="null")
    if (file.exists("manifest.json")) {
        if (!identical(readLines("manifest.json"), strsplit(as.character(manifest), "\n")[[1]]))
            stop("This folder belongs to another release. Reopen it with the matching course installation.")
        if (!file.exists("responses.md")) stop("Restore your responses.md from your own backup.")
        return(verify_kit())
    }
    if (length(setdiff(list.files(all.files=TRUE, no..=TRUE), c(".course",".DS_Store"))))
        stop("Existing work without a manifest. Leave it intact and choose an empty course project.")
    stage <- tempfile(tmpdir=".course")
    if (!dir.create(stage, recursive=TRUE)) stop("Could not prepare the activity folder.")
    on.exit(unlink(stage, recursive=TRUE))
    inputs <- list.files(src, full.names=TRUE)
    inputs <- inputs[basename(inputs) != "requests.json"]
    if (!all(file.copy(inputs, stage, recursive=TRUE))) stop("Could not prepare course files.")
    requests <- jsonlite::read_json(file.path(src,"requests.json"))
    writeLines(manifest, file.path(stage,"manifest.json"), useBytes=TRUE)
    code <- c(kit$station, kit$school, kit$stock)
    if (length(code)) {
        worksheet <- file.path(stage,"responses.md")
        writeLines(append(readLines(worksheet, encoding="UTF-8"), paste("Choice ·",code), after=1),
                   worksheet, useBytes=TRUE)
    }
    for (name in names(requests)) {
        dest <- file.path(stage,"data",name)
        label <- if (name=="weather.csv") paste0(kit$station,".csv") else name
        message("Retrieving training history for ",name)
        expected <- kit$sha256[[paste0("data/",name)]]
        fetched <- tryCatch({
            if (name=="weather.csv") weather_training(dest,kit$station) else acquire(dest,requests[[name]])
            tools::sha256sum(dest) == expected
        }, error=function(e) FALSE)
        if (isTRUE(fetched) && name=="weather.csv") message("NOAA history verified · ",kit$station," · ",Sys.Date())
        if (!isTRUE(fetched)) {
            message("Download unavailable or changed. Using the verified ",kit$release_date," training copy for ",label)
            saved <- file.path(dirname(src),"training",kit$activity,label)
            if (name=="weather.csv") {
                archive <- paste0(saved,".gz")
                writeBin(memDecompress(readBin(archive,"raw",file.size(archive)),"gzip"),dest)
            } else if (!file.copy(saved,dest,overwrite=TRUE)) stop("Missing training copy for ",label)
        }
    }
    expected <- unlist(kit$sha256)
    stopifnot(all(tools::sha256sum(file.path(stage,names(expected))) == expected))
    files <- list.files(stage, full.names=TRUE)
    if (!all(file.rename(files, basename(files)))) stop("Failed to transfer the checked activity files.")
    verify_kit()
}
