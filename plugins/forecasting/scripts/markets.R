# Keep identifiers as text. Market and game IDs can exceed exact integer precision.
market_csv <- function(file) {
    read.csv(file, colClasses="character", na.strings="", check.names=FALSE, fill=FALSE)
}

market_probability <- function(p) {
    if (!is.numeric(p) || length(p)!=1L || !is.finite(p) || p<0 || p>1)
        stop("Give one YES probability between 0 and 1.")
    p
}

market_menu <- function(folder="data") market_csv(file.path(folder,"cases.csv"))

market_case <- function(case_id, folder="data", packet=NULL) {
    read <- function(name) {
        d <- if (is.null(packet)) market_csv(file.path(folder,paste0(name,".csv"))) else
             read.csv(text=packet[[name]],colClasses="character",na.strings="",fill=FALSE)
        d[d$case_id==case_id,]
    }
    event <- read("cases")
    if (nrow(event)!=1L) stop("Choose one case from this menu or live capture.")
    h <- read("history")
    h$signal <- as.numeric(h$signal)
    h$outcome <- as.numeric(h$outcome)
    inputs <- if (!is.null(packet$margins)) read.csv(text=packet$margins) else NULL
    if (event$role=="project" && event$comparison!="winner") {
        inputs <- read("inputs")
        inputs$value <- as.numeric(inputs$value)
        for (key in c("threshold","upper","actual")) h[[key]] <- as.numeric(h[[key]])
    }
    list(event=event, history=h, inputs=inputs)
}

series_signal <- function(h, d, weight, band) {
    if (any(d$available_utc>=h$cutoff_utc[match(d$row_id,h$row_id)]))
        stop("Use only observations released before each forecast.")
    means <- tapply(d$value,list(d$row_id,d$part),mean)[h$row_id,]
    level <- (1-weight)*means[,"A"]+weight*means[,"B"]
    h$signal <- level-h$threshold
    if (band) h$signal <- pmin(h$signal,h$upper-level)
    h$signal <- round(h$signal,10)
    h
}

# Each game uses its own snapshot. Opponents' other results are dated at that
# forecast cutoff, not at today's target or the date of the earlier meeting.
market_signal <- function(h, case_id, weight, folder, target) {
    key <- ifelse(h$row_id=="target",case_id,h$row_id)
    d <- read.csv(file.path(folder,"margins.csv"))
    if (!is.null(target)) d <- rbind(d,target[names(d)])
    d <- d[d$fixture %in% key,]
    cutoff <- h$cutoff_utc[match(d$fixture,key)]
    if (any(d$available_utc>=cutoff | d$opponent_latest_utc>=cutoff | d$opponent_games<1))
        stop("Check the prior scores and opponent data at each cutoff.")
    margin <- d$scored-d$allowed
    gap <- function(value) {
        means <- tapply(value,list(d$fixture,d$side),mean)
        round(means[key,"away"]-means[key,"home"],6)
    }
    if (any(abs(gap(margin)-h$signal)>1e-6)) stop("Prior scores disagree with the original signal.")
    if (weight>0) {
        h$signal <- gap(margin+weight*d$opponent_net/d$opponent_games)
        latest <- tapply(d$opponent_latest_utc,d$fixture,max)
        h$available_utc <- pmax(h$available_utc,latest[key])
    }
    h
}

# Each training set uses only resolved cases. A custom rule sees the incoming signal
# and cutoff, never that row's result or its publication time.
market_rows <- function(case_id, rule="judgment", k=NULL, custom=NULL, folder="data", weight=0, packet=NULL) {
    case <- market_case(case_id,folder,packet)
    event <- case$event
    h <- case$history
    h <- h[order(h$cutoff_utc,h$row_id),]
    target <- h$row_id=="target"
    if (sum(target)!=1L || h$cutoff_utc[target]!=event$cutoff_utc ||
        !is.na(h$outcome[target]) || !is.na(h$resolved_utc[target]) || anyDuplicated(h$row_id))
        stop("Check the target and dated cases before continuing.")
    neighbors <- rule %in% c("nearest","recent")
    if (event$role=="rehearsal") {
        if (nrow(h)!=1L || rule!="judgment") stop("The rehearsal uses one judgment.")
        rows <- data.frame(h,horizon_end_utc=event$horizon_end_utc,n_prior=0L,benchmark=NA_real_,challenger=NA_real_)
    } else {
        if (!rule %in% c("logistic","nearest","recent","custom")) stop("Choose logistic, nearest, recent or custom.")
        if (neighbors && (!is.numeric(k) || length(k)!=1L || !k %in% 1:50)) stop("Choose k from 1 to 50.")
        if (rule=="recent" && weight!=0) stop("The recent rate ignores inputs. Use weight zero.")
        if (!is.numeric(weight) || length(weight)!=1L || !is.finite(weight) || weight<0 || weight>1)
            stop("Choose a weight from 0 to 1.")
        h <- if (event$comparison=="winner") market_signal(h,case_id,weight,folder,case$inputs) else
            series_signal(h,case$inputs,weight,event$comparison=="between")
        h <- h[c("row_id","cutoff_utc","horizon_end_utc","available_utc","signal","outcome","resolved_utc")]
        h$weight <- weight
        if (h$horizon_end_utc[target]!=event$horizon_end_utc || any(h$horizon_end_utc<=h$cutoff_utc))
            stop("Check the event horizon.")
        prior <- h[!target,]
        if (any(!is.finite(h$signal)) || any(h$available_utc>=h$cutoff_utc) ||
            any(!prior$outcome %in% 0:1) || any(prior$resolved_utc<prior$horizon_end_utc) ||
            any(prior$resolved_utc>=event$cutoff_utc))
            stop("Check signal availability and outcome dates.")
        prior <- prior[order(prior$resolved_utc),]
        rows <- do.call(rbind,lapply(unique(h$cutoff_utc),function(cutoff) {
            past <- prior[prior$resolved_utc<cutoff,]
            n <- nrow(past)
            if (n<50L) return(NULL)
            next_rows <- h[h$cutoff_utc==cutoff,]
            # Include all ties at the boundary, even for a group of simultaneous tips.
            if (rule=="logistic") {
                fit <- glm(outcome~signal, family=binomial(), data=past)
                if (!fit$converged) stop("Logistic regression failed to converge.")
                p <- predict(fit,next_rows,type="response")
            } else if (rule=="recent") {
                keep <- past$resolved_utc>=past$resolved_utc[n-k+1L]
                p <- mean(past$outcome[keep])
            } else if (rule=="nearest") {
                p <- vapply(next_rows$signal,function(signal) {
                    d <- round(abs(past$signal-signal),10)
                    mean(past$outcome[d<=sort(d,partial=k)[k]])
                },numeric(1))
            } else {
                p <- vapply(seq_len(nrow(next_rows)), function(i) {
                    row <- next_rows[i,c("row_id","cutoff_utc","available_utc","signal")]
                    market_probability(custom(past,row))
                },numeric(1))
            }
            data.frame(next_rows,n_prior=n,benchmark=mean(past$outcome),challenger=p)
        }))
        if (is.null(rows) || nrow(rows)<2L) stop("Insufficient earlier outcomes for a matched test.")
    }
    data.frame(case_id,side="YES",rule,k=if (neighbors) k else NA_integer_,rows,row.names=NULL)
}

market_scores <- function(rows) {
    test <- rows[rows$row_id!="target",]
    if (!nrow(test)) stop("There are no historical tests in the rehearsal.")
    data.frame(model=c("benchmark",test$rule[1]),n=nrow(test),
               brier=c(mean((test$benchmark-test$outcome)^2),mean((test$challenger-test$outcome)^2)))
}
