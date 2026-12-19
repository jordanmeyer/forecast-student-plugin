# Run inside the new Local project, before installing any packages.
check_permissions <- function() {
    win <- .Platform$OS.type=="windows"
    profile <- readLines(file.path(scripts,"desktop-profile.toml"))
    profile <- if (win) sub("^#windows ","",profile[!startsWith(profile,"#mac ")]) else
        sub("^#mac ","",profile[!startsWith(profile,"#windows ")])
    profile <- sub("COURSE_TMP",normalizePath(".course/tmp",winslash="/",mustWork=FALSE),profile,fixed=TRUE)
    path <- ".codex/config.toml"
    if (!file.exists(path) || !identical(readLines(path),profile))
        stop("Open the prepared Forecasting folder with its original duke_forecasting profile.")
    marker <- tempfile(tmpdir=".")
    on.exit(unlink(marker))
    writeLines("Decision 614",marker)
    stopifnot(readLines(marker)=="Decision 614")

    # Never read, create or truncate the test files. An absent file is inconclusive.
    denied <- function(path,mode) {
        attempt <- tryCatch(file(path,mode),warning=identity)
        if (inherits(attempt,"connection")) {
            close(attempt)
            stop("Unexpected access to ",path,". Stop and check the active profile.")
        }
        if (!grepl("Permission denied|Operation not permitted|Access is denied",conditionMessage(attempt)))
            stop("Inconclusive test. Check that ",path," exists, then retry.")
    }
    denied("../outside.txt","rb")
    denied("../outside.txt","r+b")
    denied(path,"r+b")
    probe <- function(host) {
        system2(if (win) "curl.exe" else "/usr/bin/curl",
                c("-qsI","--max-time","15","-o",if (win) "NUL" else "/dev/null",
                  "-w","%{http_connect}:%{http_code}",paste0("https://",host)),stdout=TRUE)
    }
    if (!identical(probe("cloud.r-project.org"),"200:200"))
        stop("Cannot confirm a working course connection through the proxy.")
    blocked <- suppressWarnings(probe("example.com"))
    if (!isTRUE(blocked=="403:000"))
        stop("The proxy did not explicitly deny the unlisted test site. Stop and check permissions.")
    message("Course folder writable, profile protected, outside file inaccessible, CRAN reachable, test site blocked.")
}

# Use CRAN desktop binaries. No developer tools or system library changes.
install_packages <- function(lib) {
    options(repos=c(CRAN="https://cloud.r-project.org"),timeout=300)
    versions <- c(jsonlite="2.0.0",Rcpp="1.1.2",pROC="1.19.1")
    type <- .Platform$pkgType
    ext <- if (.Platform$OS.type=="windows") ".zip" else ".tgz"
    for (name in names(versions)) {
        version <- versions[[name]]
        installed <- file.exists(file.path(lib,name,"DESCRIPTION"))
        if (installed && packageVersion(name,lib.loc=lib)==version) next
        file <- paste0(name,"_",version,ext)
        dest <- file.path(tempdir(),file)
        download.file(paste0(contrib.url(getOption("repos"),type=type),"/",file),dest,mode="wb")
        install.packages(dest,lib=lib,repos=NULL,type=type)
        stopifnot(packageVersion(name,lib.loc=lib)==version)
    }
    if (!requireNamespace("prophet",quietly=TRUE))
        install.packages("prophet",lib=lib,type="binary",quiet=TRUE)
    if (!requireNamespace("prophet",quietly=TRUE)) stop("Prophet could not load. Check the R package download.")
}

# The same course routines run later on the student's own questions and data.
check_tools <- function() {
    source(file.path(scripts,"monthly.R"))
    source(file.path(scripts,"weather.R"))
    stopifnot(capabilities("libcurl"),"America/New_York" %in% OlsonNames())
    interval <- predict(lm(dist~speed,cars),data.frame(speed=20),interval="prediction")
    fit <- glm(am~mpg,mtcars,family=binomial())
    auc <- as.numeric(pROC::auc(c(0,0,1,1),c(.1,.4,.35,.8),levels=0:1,direction="<",quiet=TRUE))
    stopifnot(abs(interval[1,"fit"]-61.06908029)<1e-6,fit$converged,auc==.75)

    months <- seq(as.Date("2015-01-01"),by="month",length.out=96)
    t <- seq_along(months)
    y <- 200+t/3+15*sin(2*pi*t/12)+cos(t)
    for (season in c("additive","multiplicative"))
        stopifnot(all(is.finite(winters_components(y,1:12,season)$prediction)))
    forecast <- prophet_components(months,y,1:12)
    stopifnot(nrow(forecast)==12,all(is.finite(forecast$prediction)),
              max(abs(forecast$trend+forecast$season-forecast$prediction))<1e-6)
    csv <- tempfile()
    write.csv(forecast,csv,row.names=FALSE)
    stopifnot(isTRUE(all.equal(read.csv(csv),forecast,check.attributes=FALSE)))
    chart <- tempfile(fileext=".pdf")
    pdf(chart)
    plot(forecast$prediction,type="l",xlab="Month ahead",ylab="Test forecast")
    dev.off()
    stopifnot(file.size(chart)>0)

    # Warm the exact locked environment the stock lab will reuse.
    stock <- system2(file.path(R.home("bin"),"Rscript"),
                     c("--vanilla",shQuote(file.path(scripts,"fetch-beta.R")),"--check"),stdout=TRUE)
    if (!is.null(attr(stock,"status")) || !any(startsWith(stock,"Python 3.12.")))
        stop("The stock package check did not finish.")
    message(tail(stock,1))

    options(timeout=12)
    today <- Sys.Date()
    recent <- weather_live("USW00013722",today-45,today-1)
    if (is.null(recent)) message("NOAA check unavailable. The ZIP can still be submitted.")
    else message("NOAA · Raleigh-Durham International Airport · ",tail(recent$date,1)," · high ",tail(recent$high,1),"°F")
    if (is.null(recent)) "unavailable" else tail(recent$date,1)
}

save_report <- function(release,version,observation) {
    receipt <- setup_receipt(release,version,getRversion(),observation)
    dest <- file.path(getwd(),"setup-check.zip")
    work <- tempfile()
    dir.create(work)
    setwd(work)
    on.exit(setwd(dirname(dest)))
    writeLines(receipt,"verification.txt")
    status <- if (.Platform$OS.type=="windows")
        system2("tar.exe",c("-acf","setup-check.zip","verification.txt")) else
        system2("/usr/bin/zip",c("-qX","setup-check.zip","verification.txt"))
    stopifnot(status==0,identical(unzip("setup-check.zip",list=TRUE)$Name,"verification.txt"))
    stopifnot(file.copy("setup-check.zip",dest,overwrite=TRUE))
    cat(paste(receipt,collapse="\n"),"\nCanvas file:",normalizePath(dest),"\n")
}

# Keep the upload human-readable and independent of usernames, directories and local logs.
setup_receipt <- function(release,version,r,observation) {
    c("Decision 614 setup check",paste("Release",release),paste("Plugin",version),
      "Permissions passed for duke_forecasting",paste("R",r),
      "Regression, classification, Prophet, Holt-Winters, CSV and PDF passed",
      "Python 3.12 stock packages passed",paste("RDU observation",observation))
}
