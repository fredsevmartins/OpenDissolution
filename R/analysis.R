summarize_profiles <- function(data) {
  data <- validate_profiles(data)
  keys <- unique(data[c("product", "batch", "time_min")])
  do.call(rbind, lapply(seq_len(nrow(keys)), function(i) {
    k <- keys[i, ]
    y <- data$percent[data$product == k$product & data$batch == k$batch & data$time_min == k$time_min]
    m <- mean(y)
    s <- sd(y)
    cbind(k, n = length(y), mean = m, sd = s, cv = if (m == 0) NA_real_ else 100 * s / m)
  }))
}

calculate_f2 <- function(reference, test) {
  50 * log10(100 / sqrt(1 + mean((reference - test)^2)))
}

profile_factors <- function(reference, test) {
  if (!is.numeric(reference) || !is.numeric(test) || !length(reference) ||
      length(reference) != length(test) || any(!is.finite(c(reference, test))) ||
      any(c(reference, test) < 0) || sum(reference) <= 0) stop("Invalid profiles for f1/f2.")
  c(f1 = 100 * sum(abs(reference - test)) / sum(reference),
    f2 = calculate_f2(reference, test))
}

profile_matrix <- function(data, product, times) {
  d <- data[data$product == product, ]
  units <- unique(d$unit)
  matrix(vapply(units, function(id) {
    u <- d[d$unit == id, ]
    u$percent[match(times, u$time_min)]
  }, numeric(length(times))), nrow = length(times), dimnames = list(as.character(times), units))
}

compare_profiles <- function(data, reference, test) {
  data <- validate_profiles(data)
  if (length(reference) != 1L || length(test) != 1L || is.na(reference) || is.na(test) ||
      reference == test || !setequal(unique(data$product), c(reference, test))) {
    stop("Specify exactly two distinct products present in the data.")
  }
  if (any(vapply(split(data$batch, data$product), function(x) length(unique(x)), integer(1)) != 1L)) {
    stop("Compare one batch per product at a time.")
  }
  times <- sort(unique(data$time_min[data$time_min > 0]))
  r <- profile_matrix(data, reference, times)
  t <- profile_matrix(data, test, times)
  rm <- rowMeans(r)
  tm <- rowMeans(t)
  crossing <- which(rm > 85 | tm > 85)
  used <- if (length(crossing)) seq_len(crossing[1]) else seq_along(times)
  cv <- function(x) {
    out <- 100 * apply(x, 1, sd) / rowMeans(x)
    out[!is.finite(out)] <- NA_real_
    out
  }
  rcv <- cv(r)
  tcv <- cv(t)
  selected <- seq_along(times) %in% used
  limits <- rep(NA_real_, length(times))
  limits[used] <- c(20, rep(10, length(used) - 1L))
  selection_reason <- rep("Used before the 85% cutoff", length(times))
  if (length(crossing)) {
    selection_reason[!selected] <- "After the 85% cutoff"
    at_cutoff <- crossing[1L]
    selection_reason[at_cutoff] <- paste(
      paste(c(reference, test)[c(rm[at_cutoff], tm[at_cutoff]) > 85], collapse = " and "),
      "first exceeded 85%"
    )
  } else {
    selection_reason[] <- "Neither mean exceeded 85%"
  }
  reasons <- character()
  if (ncol(r) < 12L || ncol(t) < 12L) reasons <- c(reasons, "Fewer than 12 units per product.")
  if (length(used) < 3L) reasons <- c(reasons, "Fewer than three positive time points after the 85% selection.")
  if (anyNA(c(rcv[used], tcv[used])) ||
      any(rcv[used] > limits[used], na.rm = TRUE) || any(tcv[used] > limits[used], na.rm = TRUE)) {
    reasons <- c(reasons, "CV is missing or exceeds 20% at the first time point / 10% at later time points.")
  }
  factors <- if (sum(rm[used]) > 0) profile_factors(rm[used], tm[used]) else c(f1 = NA_real_, f2 = NA_real_)
  unavailable_reason <- if (anyNA(factors)) "Reference mean is zero at the selected time points." else ""
  if (nzchar(unavailable_reason)) reasons <- c(reasons, unavailable_reason)
  list(reference = reference, test = test, factors = factors, eligible = !length(reasons),
       reasons = reasons, unavailable_reason = unavailable_reason, used_times = times[used],
       n_reference = ncol(r), n_test = ncol(t),
       selection = data.frame(time_min = times, reference_mean = rm, test_mean = tm,
                              reference_cv = rcv, test_cv = tcv, used = selected,
                              cv_limit = limits, selection_reason = selection_reason))
}

comparison_cv_violations <- function(comparison) {
  selection <- comparison$selection[comparison$selection$used, ]
  violations <- function(product, cv) {
    failed <- is.na(cv) | cv > selection$cv_limit
    data.frame(product = rep(product, sum(failed)), time_min = selection$time_min[failed],
      cv = cv[failed], cv_limit = selection$cv_limit[failed],
      status = ifelse(is.na(cv[failed]), "Undefined CV", "Exceeded limit"))
  }
  rbind(violations(comparison$reference, selection$reference_cv),
        violations(comparison$test, selection$test_cv))
}

comparison_checks_message <- function(comparison) {
  if (comparison$eligible) return("Implemented checks met.")
  paste("Implemented checks not met.", paste(comparison$reasons, collapse = " "))
}

bootstrap_f2 <- function(data, comparison, iterations = 1000L, seed = 2026L) {
  data <- validate_profiles(data)
  if (length(iterations) != 1L || !is.finite(iterations) ||
      iterations < 100 || iterations != as.integer(iterations)) stop("Use at least 100 resamples.")
  if (!is.finite(comparison$factors[["f2"]])) {
    return(list(summary = data.frame(iterations = 0L, seed = seed, lower_95 = NA_real_,
      upper_95 = NA_real_, scope = paste("f₂ unavailable.", comparison$unavailable_reason)),
      values = data.frame(replicate = integer(), f2 = numeric())))
  }
  r <- profile_matrix(data, comparison$reference, comparison$used_times)
  t <- profile_matrix(data, comparison$test, comparison$used_times)
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit(if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv) else
    if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv))
  set.seed(seed)
  values <- replicate(iterations, {
    rm <- rowMeans(r[, sample.int(ncol(r), ncol(r), replace = TRUE), drop = FALSE])
    tm <- rowMeans(t[, sample.int(ncol(t), ncol(t), replace = TRUE), drop = FALSE])
    calculate_f2(rm, tm)
  })
  ci <- quantile(values, c(0.025, 0.975), names = FALSE)
  list(summary = data.frame(iterations = iterations, seed = seed, lower_95 = ci[1],
    upper_95 = ci[2], scope = "Exploratory; whole units; fixed time points"),
    values = data.frame(replicate = seq_len(iterations), f2 = values))
}
