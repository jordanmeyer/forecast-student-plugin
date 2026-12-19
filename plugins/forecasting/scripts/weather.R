# NOAA GHCN-Daily native units. The API converts fields if a units option is sent.
weather_url <- function(station,first,last,fields) {
    stopifnot(grepl("^[A-Z0-9]{11}$",station))
    paste0("https://www.ncei.noaa.gov/access/services/data/v1?dataset=daily-summaries",
           "&stations=",station,"&startDate=",first,"&endDate=",last,
           "&dataTypes=",paste(fields,collapse=","),"&format=csv")
}

# Rank the entire eligible set from one city center. A tie keeps both station IDs.
weather_nearest <- function(menu,latitude,longitude) {
    stopifnot(abs(latitude)<=90,abs(longitude)<=180)
    lat <- vapply(menu,function(s) s$latitude,0)*pi/180
    lon <- vapply(menu,function(s) s$longitude,0)*pi/180
    a <- sin((lat-latitude*pi/180)/2)^2 +
         cos(latitude*pi/180)*cos(lat)*sin((lon-longitude*pi/180)/2)^2
    km <- 2*6371.0088*asin(sqrt(pmin(1,a)))
    nearest <- which(km==min(km))
    data.frame(station=names(menu)[nearest],name=vapply(menu[nearest],function(s) s$name,""),
               miles=round(km[nearest]/1.609344,1),km=round(km[nearest],1),row.names=NULL)
}

weather_choices <- function(menu,query,folder) {
    if (!nzchar(query)) {
        cat(length(menu),'eligible NOAA stations. Ask for a city and region, e.g. "Durham, NC", or a station ID.\n')
        return(invisible(NULL))
    }
    if (startsWith(tolower(query),"station:")) {
        label <- vapply(menu,function(s) s$name,"")
        keep <- grepl(tolower(trimws(sub("^[^:]+:","",query))),tolower(label),fixed=TRUE)
        return(write.table(data.frame(station=names(menu)[keep],name=label[keep]),
                           sep="\t",quote=FALSE,row.names=FALSE))
    }
    if (grepl("^[A-Za-z]{2}[A-Za-z0-9]{9}$",query) && grepl("[0-9]",query))
        stop("This station is not eligible in this release. Try its city or a different NOAA ID.")
    parts <- trimws(strsplit(tolower(query),",",fixed=TRUE)[[1]])
    coords <- suppressWarnings(as.numeric(parts))
    if (length(coords)==2 && all(is.finite(coords))) {
        cat("Nearest eligible NOAA station to",query,"\n")
        return(print(weather_nearest(menu,coords[1],coords[2]),row.names=FALSE))
    }
    places <- read.delim(file.path(folder,"cities.tsv.gz"),quote="",na.strings=character(),
                         colClasses=c(rep("character",6),"numeric","numeric"),encoding="UTF-8")
    x <- places[tolower(places$name)==parts[1] | tolower(places$ascii)==parts[1],]
    for (part in parts[-1]) {
        if (part %in% c("usa","u.s.","u.s.a.")) part <- "us"
        if (part=="uk") part <- "gb"
        x <- x[tolower(x$country)==part | tolower(x$iso)==part |
               tolower(x$region)==part | tolower(x$state)==part,]
    }
    if (!nrow(x)) return(message("City not found. Check spelling or use city-center latitude, longitude."))
    if (nrow(x)>1) {
        cat("Which city? Ask for a region, country or coordinates before selecting a station.\n")
        return(print(x[c("name","region","country","latitude","longitude")],row.names=FALSE))
    }
    cat("Nearest eligible NOAA station to",paste(x$name,x$region,x$country,sep=", "),"· GeoNames",x$latitude,x$longitude,"\n")
    print(weather_nearest(menu,x$latitude,x$longitude),row.names=FALSE)
}

weather_download <- function(station,first,last,fields="TMAX") {
    path <- tempfile()
    on.exit(unlink(path))
    url <- weather_url(station,first,last,fields)
    download.file(url,path,quiet=TRUE,mode="wb",method="libcurl")
    x <- read.csv(path,strip.white=TRUE,na.strings=c("","-9999"))
    for (field in setdiff(intersect(fields,c("PRCP","SNOW")),names(x))) x[[field]] <- NA_integer_
    day <- as.Date(x$DATE)
    stopifnot(nrow(x)>0L, all(x$STATION==station), all(day>=first & day<=last),
              !is.unsorted(day,strictly=TRUE), all(vapply(x[fields],function(v) is.numeric(v) || all(is.na(v)),TRUE)))
    x$DATE <- as.integer(format(day,"%Y%m%d"))
    x[c("DATE",fields)]
}

weather_fields <- c("TMAX","TMIN","PRCP","SNOW")

weather_training <- function(file,station,raw=weather_download(station,"1961-01-01","2025-12-31",weather_fields)) {
    days <- seq(as.Date("1961-01-01"),as.Date("2025-12-31"),by="day")
    dates <- as.integer(format(days,"%Y%m%d"))
    x <- raw[match(dates,raw$DATE),]
    x$DATE <- dates
    missing <- is.na(x$TMAX) | is.na(x$TMIN)
    # Keep every calendar day. The chosen records have all 65 March 17 pairs.
    stopifnot(mean(missing)<=.001, !anyDuplicated(dates[missing] %/% 100),
              !any(dates[missing] %% 10000 == 317), all(x$TMAX>=x$TMIN,na.rm=TRUE))
    out <- file(file,"wb")
    on.exit(close(out))
    write.table(x[c("DATE","PRCP","SNOW","TMAX","TMIN")],out,sep=",",row.names=FALSE,
                quote=FALSE,eol="\n",na="")
}

# Match the workbook's whole-degree conversion before computing degree days.
weather_fahrenheit <- function(tenths) round(32+0.18*tenths)

weather_daily <- function(raw) {
    day <- as.Date(as.character(raw$DATE),"%Y%m%d")
    high <- weather_fahrenheit(raw$TMAX)
    low <- weather_fahrenheit(raw$TMIN)
    mid <- (high+low)/2
    data.frame(ROW=seq_along(day),DATE=day,YEAR=as.integer(format(day,"%Y")),
               MONTH=as.integer(format(day,"%m")),DAY=as.integer(format(day,"%d")),
               MONTH_=format(day,"%m"),DAY_=format(day,"%d"),MONTHDAY=format(day,"%m%d"),
               YEARMONTH=format(day,"%Y_%m"),RAIN=round(raw$PRCP*39.37/10000,2),
               SNOW=round(raw$SNOW*39.37/1000,2),MAXTEMP=high,MINTEMP=low,
               HDD=pmax(0,65-mid),CDD=pmax(0,mid-65),SINCE89=as.integer(day>=as.Date("1989-01-01")))
}

weather_sample <- function(daily) {
    d <- subset(daily,MONTHDAY=="0317")
    stopifnot(all(d$YEAR==1961:2025),nrow(d)==65L,!anyNA(d[c("MAXTEMP","MINTEMP")]))
    data.frame(YEAR=1961:2034,Mar17MAXTEMP=c(d$MAXTEMP,rep(NA,9)),Mar17MINTEMP=c(d$MINTEMP,rep(NA,9)))
}

weather_models <- function(z) {
    list(mean=lm(Mar17MAXTEMP~1,z),trend=lm(Mar17MAXTEMP~YEAR,z))
}

# The interval for the mean describes the fitted level, not an individual day's high.
weather_path <- function(z,fits) {
    future <- z[is.na(z$Mar17MAXTEMP),"YEAR",drop=FALSE]
    do.call(rbind,lapply(names(fits),function(name) {
        p <- predict(fits[[name]],future,interval="prediction")
        ci <- predict(fits[[name]],future,interval="confidence")
        data.frame(model=name,date=paste0(future$YEAR,"-03-17"),prediction=p[,"fit"],
                   low=p[,"lwr"],high=p[,"upr"],mean_low=ci[,"lwr"],mean_high=ci[,"upr"],row.names=NULL)
    }))
}

weather_forecasts <- function(z,fits) {
    subset(weather_path(z,fits),date=="2026-03-17")
}

# Use the same days for high and low averages, including at stations with gaps.
weather_annual <- function(daily) aggregate(cbind(MAXTEMP,MINTEMP)~YEAR,daily,mean)

# Recover the raw measurements and each grouping behind the displays.
weather_explore <- function(daily,station) {
    dir.create("evidence",showWarnings=FALSE)
    monthly <- aggregate(cbind(MAXTEMP,MINTEMP)~YEARMONTH,daily,mean)
    typical <- aggregate(cbind(MAXTEMP,MINTEMP)~MONTHDAY,daily,mean)
    periods <- aggregate(cbind(MAXTEMP,MINTEMP,HDD,CDD)~MONTHDAY+SINCE89,daily,mean)
    annual <- weather_annual(daily)
    march <- subset(daily,MONTHDAY=="0317",select=c(YEAR,MAXTEMP,MINTEMP))
    groups <- list(daily=daily,monthly=monthly,typical=typical,periods=periods,annual=annual,march=march)
    for (name in names(groups))
        write.csv(groups[[name]],paste0("evidence/",name,".csv"),row.names=FALSE)

    pdf("evidence/seasonality.pdf",width=10,height=6.5)
    on.exit(dev.off())
    par(mar=c(4,4.2,4.8,1.5),las=1,mgp=c(2.7,.8,0),bty="l",col.axis="#394657")
    colors <- c("#B44713","#155A8A")
    heading <- function(title,detail) {
        title(main=title,adj=0,line=2.5,col.main="#012169")
        mtext(detail,adj=0,side=3,line=.75,cex=.9)
    }
    calendar <- function() axis(1,at=which(endsWith(typical$MONTHDAY,"01")),labels=month.abb)
    for (group in c("monthly","typical")) {
        y <- groups[[group]]
        matplot(y[c("MAXTEMP","MINTEMP")],type="l",col=colors,lty=1,lwd=1.3,
                xaxt="n",xlab="",ylab="Mean temperature (°F)")
        if (group=="monthly") {
            ticks <- which(endsWith(y$YEARMONTH,"_01"))[seq(1,nrow(annual),5)]
            axis(1,ticks,substr(y$YEARMONTH[ticks],1,4))
            heading(paste(station,"monthly averages in date order"),"January 1961 to December 2025")
        } else {
            calendar()
            heading(paste(station,"averages by day of the year"),"1961 to 2025, including February 29 in leap years")
        }
        legend("topright",legend=c("Daily high","Daily low"),col=colors,lwd=2,horiz=TRUE,
               inset=c(0,-.09),xpd=NA,bty="n",cex=.85)
    }
    par(mfrow=c(2,1),mar=c(2.3,4.6,3.2,1.5))
    labels <- c(MAXTEMP="Daily high",MINTEMP="Daily low",HDD="Heating degree days",CDD="Cooling degree days")
    for (field in names(labels)) {
        curves <- cbind(periods[[field]][periods$SINCE89==0],periods[[field]][periods$SINCE89==1])
        matplot(curves,type="l",lwd=1.2,col=rev(colors),lty=1:2,xaxt="n",xlab="",
                ylab=if (field %in% c("HDD","CDD")) "Mean degree days (°F)" else "Mean temperature (°F)")
        calendar()
        title(main=paste(station,labels[field],sep="  |  "),adj=0,line=1,col.main="#012169")
        legend("topright",c("1961-1988","1989-2025"),col=rev(colors),lty=1:2,lwd=2,
               bty="n",horiz=TRUE,inset=c(0,-.24),xpd=NA,cex=.87)
    }
    for (group in c("annual","march")) {
        y <- groups[[group]]
        i <- seq_len(nrow(y))
        for (field in c("MAXTEMP","MINTEMP")) {
            v <- y[[field]]
            fit <- lm(v~i)
            plot(i,v,type="o",pch=16,cex=.6,col="#155A8A",xaxt="n",xlab="",ylab="Temperature (°F)")
            axis(1,at=seq(1,61,10),labels=y$YEAR[seq(1,61,10)])
            abline(fit,col="#B44713",lwd=2)
            title(main=paste(station,if (group=="annual") "Annual average" else "March 17",labels[field],sep="  |  "),
                  line=1.7,col.main="#012169")
            mtext(sprintf("Fitted °F = %.3f %+.5f × i    |    i = 1 in 1961    |    R² = %.4f    |    slope p = %.3g",
                          coef(fit)[1],coef(fit)[2],summary(fit)$r.squared,summary(fit)$coef[2,4]),
                  side=3,line=.3,cex=.82)
        }
    }
    invisible(groups)
}

weather_report <- function(z,fits,station) {
    dir.create("evidence",showWarnings=FALSE)
    path <- weather_path(z,fits)
    d <- z[!is.na(z$Mar17MAXTEMP),]
    fitted_rows <- do.call(rbind,lapply(names(fits),function(name) {
        fit <- fits[[name]]
        data.frame(model=name,d,fitted=fitted(fit),residual=resid(fit),standardized=rstandard(fit))
    }))
    write.csv(z,"evidence/march17.csv",row.names=FALSE,na="")
    write.csv(path,"evidence/forecasts.csv",row.names=FALSE)
    write.csv(fitted_rows,"evidence/fitted.csv",row.names=FALSE)
    pdf("evidence/diagnostics.pdf",width=10,height=7)
    on.exit(dev.off())
    par(mar=c(4,4.3,3,1.5),oma=c(0,0,2,0),mgp=c(2.6,.8,0),las=1,bty="l",pch=16,
        col.axis="#394657",col.main="#012169")
    blue <- "#155A8A"
    orange <- "#B44713"
    for (name in names(fits)) {
        fit <- fits[[name]]
        f <- subset(path,model==name)
        years <- z$YEAR[is.na(z$Mar17MAXTEMP)]
        label <- paste(station,"March 17 highs",paste(name,"model"),"1961-2025",sep="  |  ")
        par(mfrow=c(2,1))
        plot(d$YEAR,d$Mar17MAXTEMP,xlim=range(z$YEAR),ylim=range(d$Mar17MAXTEMP,f$low,f$high),
             xlab="Year",ylab="High (°F)",col=blue,main="Observed highs, fitted values and 95% prediction intervals")
        lines(z$YEAR,c(fitted(fit),f$prediction),lwd=2,col=orange)
        segments(years,f$low,years,f$high,col=orange)
        points(years,f$prediction,col=orange,pch=1)
        plot(years,f$prediction,ylim=range(f$low,f$high),xlab="Year",ylab="High (°F)",col=blue,
             main="95% limits for one high (orange) and the mean high (blue)",xaxt="n")
        axis(1,years,years)
        arrows(years,f$low,years,f$high,length=.06,angle=90,code=3,col=orange)
        segments(years,f$mean_low,years,f$mean_high,col=blue,lwd=4)
        points(years,f$prediction,pch=21,col=blue,bg="white")
        mtext(label,outer=TRUE,font=2,cex=1.05,col="#012169")
        par(mfrow=c(2,2))
        r <- resid(fit)
        plot(d$YEAR,r,xlab="Year",ylab="Residual (°F)",main="Residuals in date order",type="h",lwd=2,col=blue)
        abline(h=0,col=orange)
        plot(fitted(fit),r,xlab="Fitted high (°F)",ylab="Residual (°F)",main="Residuals versus fitted highs",col=blue)
        abline(h=0,col=orange)
        hist(r,col="#C2DCE9",border="white",main="Distribution of errors",xlab="Residual (°F)",ylab="Count")
        qqnorm(r,col=blue,main="Normal Q-Q plot",ylab="Residual (°F)")
        qqline(r,col=orange,lwd=2)
        mtext(label,outer=TRUE,font=2,cex=1.05,col="#012169")
    }
    invisible(path)
}

# One column per station. Fit all columns to the same expanding time index.
weather_backtest <- function(y) {
    errors <- lapply(31:65,function(i) {
        t <- seq_len(i-1)
        past <- y[t,,drop=FALSE]
        fit <- lm.fit(cbind(1,t),past)
        trend <- drop(c(1,i) %*% fit$coefficients)
        abs(cbind(mean=colMeans(past),trend=trend)-y[i,])
    })
    Reduce("+",errors)/length(errors)
}

weather_comparison <- function(kit) {
    menu <- jsonlite::read_json(file.path("..","course","stations.json"))
    panel <- read.csv(published_file(kit,"yearly.csv"))
    stopifnot(identical(panel$station,rep(names(menu),each=65)),
              identical(panel$year,rep(1961:2025,length(menu))),kit$station %in% names(menu))
    scores <- lapply(c("annual","march17"),function(series) {
        y <- matrix(panel[[series]],nrow=65)
        data.frame(station=names(menu),series,weather_backtest(y),row.names=NULL)
    })
    table <- do.call(rbind,scores)
    result <- aggregate(cbind(mean,trend)~series,table,mean)
    result$trend_wins <- as.integer(tapply(table$trend<table$mean,table$series,sum)[result$series])
    result$stations <- length(menu)
    message("Mean absolute error (°F), annual average high and March 17 high. ",
            "Each forecast for 1991-2025 uses 1961 through the preceding year.")
    print(table[table$station==kit$station,],row.names=FALSE,digits=4)
    message("All qualifying stations, equally weighted. Wins count stations with lower trend MAE.")
    print(result,row.names=FALSE,digits=4)
    invisible(result)
}

weather_highs <- function(raw) {
    x <- raw[!is.na(raw$TMAX),]
    data.frame(date=as.character(as.Date(as.character(x$DATE),"%Y%m%d")),high=weather_fahrenheit(x$TMAX))
}

weather_live <- function(station,first,last) {
    tryCatch({
        x <- weather_highs(weather_download(station,first,last))
        if (nrow(x)) x
    },error=function(e) NULL)
}

weather_errors <- function(x,actual) {
    data.frame(x[c("station","date","model","prediction","low","high")],
               actual,error=actual-x$prediction,covered=actual>=x$low & actual<=x$high)
}

# Keep the first prospective illustration separate from the exercise and recheck its exact date.
weather_outlook <- function(station,z,observations,today) {
    original <- save_example(NULL)
    if (!is.null(original)) {
        stopifnot(all(original$station==station),length(unique(original$date))==1L)
        actual <- observations$high[observations$date==original$date[1]]
        if (!length(actual)) message("Pending · ",station," ",original$date[1],". No verified high yet.")
        else {
            message("Original illustration · ",station," · °F · error = actual minus forecast")
            print(weather_errors(original,actual),row.names=FALSE)
        }
        return(invisible(original))
    }
    year <- as.integer(format(today,"%Y"))
    next_year <- year + (format(today,"%m-%d")>="03-17")
    years <- 2026:next_year
    y <- observations$high[match(paste0(years,"-03-17"),observations$date)]
    if (anyNA(head(y,-1))) return(message("Waiting for a March 17 high. No updated fit yet."))
    stopifnot(is.na(tail(y,1)))
    updated <- data.frame(YEAR=1961:next_year,Mar17MAXTEMP=c(na.omit(z$Mar17MAXTEMP),y))
    rows <- weather_path(updated,weather_models(updated))
    rows$station <- station
    message("Ungraded next March 17 · °F · first illustration, separate from 2026")
    print(rows,row.names=FALSE)
    invisible(save_example(rows))
}

weather_feedback <- function(kit,saved) {
    station <- kit$station
    z <- weather_sample(weather_daily(read.csv("data/weather.csv")))
    ref <- weather_forecasts(z,weather_models(z))
    stopifnot(nrow(saved)==2L,identical(unique(saved$station),station),is.logical(saved$selected),sum(saved$selected)==1L,
              isTRUE(all.equal(saved[match(ref$model,saved$model),names(ref)],ref,
                               check.attributes=FALSE,tolerance=1e-7)))
    dated <- read.csv(published_file(kit,"highs.csv"))
    dated <- dated[dated$station==station,c("date","high")]
    today <- as.Date(Sys.time(),tz="UTC")
    live <- weather_live(station,"2026-01-01",today-1)
    target <- "2026-03-17"
    actual <- dated$high[dated$date==target]
    stopifnot(length(actual)==1L,is.finite(actual))
    message("NOAA GHCN-Daily · ",kit$location," · ",station," · daily high (°F) · ",
            weather_url(station,"2026-01-01",today-1,"TMAX"))
    if (is.null(live)) {
        message("Online check unavailable. Dated observations through the ",kit$release_date," release.")
        live <- dated
    } else {
        message("Retrieved ",format(Sys.time(),"%Y-%m-%d %H:%M UTC",tz="UTC"))
        value <- live$high[live$date==target]
        if (!length(value)) message("Missing online result. Using ",kit$release_date," for the exercise.")
        else if (value!=actual) {
            message("Revised NOAA high ",value,"°F. Updated illustration uses the revision.")
            print(weather_errors(saved,value),row.names=FALSE)
            message("Use the ",kit$release_date," release value for grading.")
        }
    }
    message(target," · ",actual,"°F · chosen model · ",saved$model[saved$selected],
            " · error = actual minus forecast (°F)")
    result <- weather_errors(saved,actual)
    result$selected <- saved$selected
    print(result,row.names=FALSE)
    latest <- tail(live,1)
    message("Latest available in this series · ",station," · ",latest$date," · ",latest$high,"°F")
    weather_outlook(station,z,live,today)
    weather_comparison(kit)
    invisible(result)
}
