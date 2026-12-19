# Refit the exhibits for a student check or a Class 07 audit.
practice_models <- function(src) {
  read <- function(file) read.csv(file.path(src,paste0(file,".csv")))
  t <- read("treasury")
  t$time <- seq_len(nrow(t))
  t$mo <- relevel(factor(format(as.Date(t$month),"%m")),ref="12")
  stopifnot(tail(t$mo,1)=="12")
  future <- data.frame(time=nrow(t)+c(7,12),mo=c("07","12"))

  a <- read("auctions")
  a <- a[order(a$date),]
  delta <- data.frame(bid=diff(log(a$tendered_dollars)),size=diff(log(a$offering_dollars)))

  p <- subset(read("players"),minutes>=200)
  stopifnot(!anyDuplicated(p[c("season","athlete_id")]))
  p$pts <- 40*p$points/p$minutes
  p$ast <- 40*p$assists/p$minutes
  lagged <- function(k) {
    x <- p[c("season","athlete_id","pts","ast")]
    x$season <- x$season+k
    names(x)[3:4] <- paste0(c("pts","ast"),k)
    x
  }
  joined <- merge(merge(p,lagged(1),all.x=TRUE),lagged(2),all.x=TRUE)
  training <- subset(joined,season<2020)
  cases <- subset(joined,season==2020)
  cases <- cases[match(c(4278033,4395622),cases$athlete_id),]
  stopifnot(!anyNA(cases$pts1),!is.na(cases$pts2[1]),is.na(cases$pts2[2]))
  g <- read("games")

  assists <- lm(ast~ast1+ast2,training)
  assist_se <- sqrt(sigma(assists)^2+predict(assists,cases[1,],se.fit=TRUE)$se.fit^2)
  list(players=joined, treasury=t, future=future, auctions=a, delta=delta, cases=cases, games=g,
       assist_se=assist_se,
       calendar=lm(receipts_millions~time+mo,t), months=lm(receipts_millions~time+mo-1,t),
       changes=lm(bid~size,delta), points=lm(pts~pts1+pts2,training), assists=assists,
       effects=lm(margin~efg_gap+tov_gap,g), outlays=lm(outlays_millions~time,t),
       elasticity=lm(log(tendered_dollars)~log(offering_dollars),a))
}

# Reconstruct the agent's proposed test and isolate the effect of each correction.
player_audit <- function(players, rate, split) {
  stopifnot(rate %in% c("ast","pts"), split %in% c("random","2020"))
  d <- subset(players,season>=2017 & season<=2020 & !is.na(ast1))
  d$prior <- d[[paste0(rate,1)]]
  d$actual <- d[[rate]]
  if (split=="random") {
    set.seed(614)
    test <- seq_len(nrow(d)) %in% sample.int(nrow(d),floor(nrow(d)/5))
  } else test <- d$season==2020
  train <- d[!test,]
  check <- d[test,]
  check$carry <- check$prior
  check$lagged <- predict(lm(actual~prior,train),check)
  check$augmented <- predict(lm(actual~prior+minutes,train),check)
  errors <- check[c("carry","lagged","augmented")]-check$actual
  list(train=table(train$season), test=check, mae=colMeans(abs(errors)), rmse=sqrt(colMeans(errors^2)))
}
