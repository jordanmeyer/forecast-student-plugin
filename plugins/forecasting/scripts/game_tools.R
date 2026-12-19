# Use positive = 1 and alert when p >= threshold in both splits.
cutoffs <- function(y, p, grid=(1:19)/20, miss_cost=2) {
    stopifnot(length(y) == length(p), length(p) > 0, all(y %in% 0:1),
              all(is.finite(p) & p >= 0 & p <= 1))
    do.call(rbind, lapply(grid, function(t) {
        alert <- p >= t
        tp <- sum(alert & y == 1); fp <- sum(alert & y == 0)
        tn <- sum(!alert & y == 0); fn <- sum(!alert & y == 1)
        data.frame(threshold=t, tp, fp, tn, fn, alerts=tp+fp, cost=fp+miss_cost*fn,
                   specificity=if (tn+fp) tn/(tn+fp) else NA_real_,
                   npv=if (tn+fn) tn/(tn+fn) else NA_real_,
                   precision=if (tp+fp) tp/(tp+fp) else NA_real_,
                   recall=if (tp+fn) tp/(tp+fn) else NA_real_)
    }))
}
# The student's rule: at most `ratio` false alerts per correct alert.
choose_cutoff <- function(tab, ratio=1) {
    ok <- subset(tab, alerts > 0 & fp <= ratio * tp)
    head(ok[order(-ok$tp, ok$fp, -ok$threshold), , drop=FALSE], 1L)
}
probability_report <- function(y, p) {
    stopifnot(length(p) == length(y), all(y %in% 0:1), all(p >= 0 & p <= 1))
    bin <- cut(p, seq(0,1,.1), include.lowest=TRUE)
    calibration <- do.call(rbind, lapply(split(seq_along(p), bin, drop=TRUE), function(i)
        data.frame(n=length(i), forecast=mean(p[i]), observed=mean(y[i]))))
    roc <- pROC::roc(y, p, levels=c(0,1), direction="<", quiet=TRUE)
    list(auc=as.numeric(pROC::auc(roc)), brier=mean((p-y)^2), calibration=calibration, roc=roc)
}

margin_models <- function(training, reference="away") {
    training$venue <- relevel(factor(training$venue),reference)
    list(mean=lm(margin~1,training),
         shoot=lm(margin~efg_gap,training),
         venue=lm(margin~efg_gap+venue,training),
         full=lm(margin~efg_gap+orb_gap+tov_gap+ftr_gap+venue,training))
}

win_models <- function(games) {
    training <- subset(games, season==2019)
    training$venue <- relevel(factor(training$venue), "away")
    list(main=glm(focal_win~venue+efg_gap, binomial(), training),
         interaction=glm(focal_win~venue*efg_gap, binomial(), training))
}

# Apply a fitted model to the latest final and next fixture, with the same pregame definitions.
current_matchups <- function(snapshot, counts=read.csv("data/team_seasons.csv")) {
    if (!nrow(snapshot)) return(data.frame())
    games <- lapply(which(snapshot$season_type==2),function(i) {
        g <- snapshot[i,]
        prior <- counts[counts$season==g$season-1,]
        p <- prior[match(c(g$team_id,g$opponent_id),prior$team_id),]
        if (anyNA(p) || any(p$games<10)) return(NULL)
        rates <- with(p,data.frame(efg=(FGM+.5*FGM3)/FGA,orb=OR/(OR+opp_dr),
            tov=TO/(FGA+.475*FTA+TO),ftr=FTA/FGA,win_pct=wins/games))
        if (any(!is.finite(as.matrix(rates)))) return(NULL)
        first <- order(rates$win_pct,p$team_id)[1]
        gap <- 100*(rates[first,]-rates[3-first,])
        names(gap) <- paste0(names(gap),"_gap")
        gap$win_pct_gap <- round(gap$win_pct_gap,6)
        g$prior_pace <- round(mean(with(p,(FGA-OR+.475*FTA+TO)/games)),6)
        g$school_is_focal <- first==1
        g$school_venue <- g$venue
        if (first==2) g$venue <- switch(g$venue,home="away",away="home",neutral="neutral")
        data.frame(g,gap)
    })
    if (all(vapply(games,is.null,logical(1)))) return(data.frame())
    do.call(rbind,games)
}

win_feedback <- function(saved) {
    games <- read.csv("data/games.csv")
    test <- subset(games,season==2020)
    x <- join_outcomes(saved,test[c("game_id","focal_win")],"game_id")
    pick <- unique(x$model[x$selected])
    stopifnot(setequal(unique(x$model),c("main","interaction")),length(pick)==1,
              !anyDuplicated(x[c("model","game_id")]),nrow(x)==2*nrow(test),
              all(x$selected==(x$model==pick)),all(x$prediction>=0 & x$prediction<=1),
              length(unique(x$equal))==1,length(unique(x$double))==1,
              all(c(x$equal,x$double)>=0 & c(x$equal,x$double)<=1))
    x$error <- x$focal_win-x$prediction
    x$brier <- x$error^2
    x$equal_loss <- as.integer((x$prediction>=x$equal)!=x$focal_win)
    x$double_loss <- ifelse(x$prediction>=x$double,1-x$focal_win,2*x$focal_win)
    example <- test[1,]
    message("2020 check · ",example$date," · ",example$focal," vs ",example$opponent," · error = outcome minus probability")
    print(x[x$game_id==example$game_id,c("model","prediction","focal_win","error","brier","equal_loss","double_loss")],row.names=FALSE)
    message("2020 · average Brier score and total cost of each saved policy")
    do.call(rbind,lapply(split(x,x$model),function(m)
        data.frame(model=m$model[1],selected=m$selected[1],games=nrow(m),brier=mean(m$brier),
                   equal_cost=sum(m$equal_loss),double_cost=sum(m$double_loss))))
}

alert_four <- focal_win ~ efg_gap + orb_gap + tov_gap + ftr_gap + venue
alert_full <- update(alert_four, . ~ . + day + win_pct_gap + prior_pace + efg_gap:venue)

alert_models <- function(training) {
    training$venue <- relevel(factor(training$venue), "away")
    formulas <- list(rate=focal_win~1, shooting=focal_win~efg_gap, four=alert_four,
                     day=update(alert_four, .~.+day), expanded=alert_full)
    lapply(formulas, function(f) glm(f, family=binomial(), data=training))
}

alert_paths <- function(fits, games, pick, window, threshold, origin) {
    stopifnot(pick %in% names(fits), window %in% c("all","late"), all(games$tied_prior==0L))
    do.call(rbind, lapply(names(fits), function(model) {
        p <- as.numeric(predict(fits[[model]], games, type="response"))
        data.frame(game_id=games$game_id, model, prediction=p, selected=model==pick,
                   threshold, alert=p>=threshold, window, limit=1, origin, units="probability")
    }))
}

# Only numeric weights cross the homework boundary. No submitted formula or R object is loaded.
alert_design <- function(games) {
    games$venue <- factor(games$venue, levels=c("away","home","neutral"))
    model.matrix(delete.response(terms(alert_full)), games)
}

alert_coefficients <- function(fit, game) {
    terms <- colnames(alert_design(game))
    stopifnot(all(names(coef(fit)) %in% terms), all(is.finite(coef(fit))))
    weights <- setNames(numeric(length(terms)),terms)
    weights[names(coef(fit))] <- coef(fit)
    names(weights) <- make.names(paste0("coef_",terms))
    as.data.frame(as.list(weights))
}

alert_card <- function(fits, game, pick, window, threshold, origin) {
    stopifnot(nrow(game)==1L)
    row <- alert_paths(fits[pick], game, pick, window, threshold, origin)
    data.frame(row, game[c("date","focal_id","focal","opponent_id","opponent","school_is_focal")],
               event="focal_win", upset_probability=row$prediction,
               school_probability=if (game$school_is_focal==1L) row$prediction else 1-row$prediction,
               alert_coefficients(fits[[pick]],game))
}

school_games <- function(games, id) {
    g <- subset(games, focal_id==id | opponent_id==id)
    g <- g[order(g$date,g$game_id),]
    sign <- ifelse(g$focal_id==id,1,-1)
    values <- g[c("margin","efg_gap","orb_gap","tov_gap","ftr_gap","win_pct_gap")]
    data.frame(game_id=g$game_id,date=g$date,opponent=ifelse(sign==1,g$opponent,g$focal),
               flipped=sign==-1, values*sign)
}

player_rates <- function(x) {
    for (stat in c("points","assists","rebounds","twos","threes","ftm"))
        x[[paste0(stat,"40")]] <- ifelse(x$minutes > 0, 40*x[[stat]]/x$minutes, NA_real_)
    x$fg40 <- x$twos40 + x$threes40
    x
}

eligible_players <- function(roster, school_name) {
    roster[roster$school==school_name & roster$eligible_prior==1, , drop=FALSE]
}

prior_pairs <- function(x, min_minutes=200) {
    x <- player_rates(x[x$minutes >= min_minutes, , drop=FALSE])
    stopifnot(!anyDuplicated(x[c("athlete_id","season")]))
    prior <- x[c("athlete_id","season",grep("40$", names(x), value=TRUE))]
    names(prior)[-(1:2)] <- paste0("prior_", names(prior)[-(1:2)])
    prior$season <- prior$season + 1L
    merge(x, prior, by=c("athlete_id","season"))
}

player_models <- function(pairs, metrics=c("points40","assists40","rebounds40")) {
    setNames(lapply(metrics, function(metric)
        lm(reformulate(paste0("prior_",metric),metric),data=pairs)),metrics)
}

# Replay only. The common example never enters the student's forecast or error totals.
player_score <- function(saved, results, roster, points_fit) {
    by <- c("school","athlete_id","season","metric")
    score <- function(predictions) {
        actual <- merge(predictions[by], results, by=by)
        d <- join_outcomes(predictions, actual, by)
        stopifnot(all((d$status=="scored") == (d$minutes>=200)),
                  all(is.finite(d$actual) == (d$status=="scored")))
        transform(d, miss=actual-prediction, covered=low<=actual & actual<=high)
    }
    selected <- score(saved)
    example <- NULL
    if (any(selected$status=="ineligible")) {
        eligible <- subset(roster,eligible_prior==1)
        r <- eligible[order(-eligible$prior_minutes,eligible$athlete_id)[1],]
        x <- data.frame(prior_points40=40*r$prior_points/r$prior_minutes)
        p <- predict(points_fit,x,interval="prediction")
        example <- score(data.frame(r[c("school","player","athlete_id","season")],metric="points40",
                                    prior=x$prior_points40,prediction=p[1],low=p[2],high=p[3]))
        stopifnot(example$status=="scored")
    }
    list(selected=selected,example=example)
}

scout_models <- function(train) {
    fits <- alert_models(train)
    fit <- fits$expanded
    repeat {
        tab <- drop1(fit,test="LRT")
        i <- which.max(tab[,ncol(tab)])
        if (tab[i,ncol(tab)]<=.05) break
        fit <- update(fit,paste(". ~ . -",rownames(tab)[i]),data=train)
    }
    fits$reduced <- fit
    fits
}
