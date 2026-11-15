# Parametric Monte Carlo sensitivity analysis, distinct from unit bootstrap.
propagate_analytical_uncertainty <- function(samples, calibration, comparison, draws = 500L,
    seed = 2027L, signal_sd = 0, dilution_cv = 0, volume_cv = 0, dose_cv = 0,
    withdrawal_cv = 0, calibration_uncertainty = TRUE) {
  inputs <- c(signal_sd, dilution_cv, volume_cv, dose_cv, withdrawal_cv)
  if (length(inputs) != 5L || any(!is.finite(inputs)) || any(inputs < 0) ||
      length(draws) != 1L || !is.finite(draws) || draws < 100 || draws != as.integer(draws)) {
    stop("Specify at least 100 draws and finite nonnegative uncertainties.")
  }
  original <- quantify_samples(samples, calibration)
  zero <- original$audit[original$audit$time_min == 0, ]
  if (nrow(zero) && any(zero$sample_volume_ml != 0 | abs(zero$percent) > 1e-8)) {
    stop("For propagation, time zero must represent an initial condition without drug or withdrawal.")
  }
  raw_columns <- c("product", "batch", "unit", "time_min", "signal", "dilution_factor",
    "sample_volume_ml", "vessel_volume_ml", "dose_mg", "sampling_mode")
  d <- original$audit[original$audit$time_min > 0, raw_columns, drop = FALSE]
  keys <- unique(d[c("product", "batch", "unit")])
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit(if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv) else
    if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv))
  set.seed(seed)
  covariance <- vcov(calibration$fit)
  eig <- eigen(covariance, symmetric = TRUE)
  transform <- eig$vectors %*% diag(sqrt(pmax(eig$values, 0)), nrow = 2)
  multiplier <- function(n, cv) if (cv == 0) rep(1, n) else {
    variance <- log1p(cv^2)
    exp(rnorm(n, -variance / 2, sqrt(variance)))
  }
  percentages <- matrix(NA_real_, nrow = draws, ncol = nrow(d))
  f2 <- rep(NA_real_, draws)
  failures <- character()
  for (i in seq_len(draws)) {
    attempt <- tryCatch(suppressWarnings({
      cdraw <- calibration
      coefs <- coef(calibration$fit)
      if (calibration_uncertainty) coefs <- coefs + as.vector(transform %*% rnorm(2))
      cdraw$intercept <- unname(coefs[1]); cdraw$slope <- unname(coefs[2])
      if (cdraw$slope <= 0) stop("Nonpositive slope in a draw.")
      sample <- d
      if (signal_sd > 0) sample$signal <- sample$signal + rnorm(nrow(d), sd = signal_sd)
      sample$dilution_factor <- sample$dilution_factor * multiplier(nrow(d), dilution_cv)
      sample$sample_volume_ml <- sample$sample_volume_ml * multiplier(nrow(d), withdrawal_cv)
      for (j in seq_len(nrow(keys))) {
        key <- keys[j, ]
        idx <- sample$product == key$product & sample$batch == key$batch & sample$unit == key$unit
        # Volume and dose are shared by all times of a unit within a draw.
        sample$vessel_volume_ml[idx] <- sample$vessel_volume_ml[idx] * multiplier(1, volume_cv)
        sample$dose_mg[idx] <- sample$dose_mg[idx] * multiplier(1, dose_cv)
      }
      quantified <- quantify_samples(sample, cdraw)$profiles
      r <- rowMeans(profile_matrix(quantified, comparison$reference, comparison$used_times))
      t <- rowMeans(profile_matrix(quantified, comparison$test, comparison$used_times))
      list(percent = quantified$percent, f2 = unname(profile_factors(r, t)["f2"]))
    }), error = function(e) conditionMessage(e))
    if (is.character(attempt)) failures <- c(failures, attempt) else {
      percentages[i, ] <- attempt$percent
      f2[i] <- attempt$f2
    }
  }
  accepted <- is.finite(f2)
  if (sum(accepted) < 0.9 * draws) stop("More than 10% of draws are inadmissible (",
    sum(!accepted), "/", draws, "). Review the calibration range and uncertainty assumptions.")
  q <- t(apply(percentages[accepted, , drop = FALSE], 2, quantile, probs = c(.025, .5, .975), names = FALSE))
  profiles <- cbind(d[c("product", "batch", "unit", "time_min")],
    lower_95 = q[, 1], median = q[, 2], upper_95 = q[, 3])
  ci <- quantile(f2[accepted], c(.025, .5, .975), names = FALSE)
  list(profiles = profiles, replicates = data.frame(draw = seq_len(draws), f2 = f2, accepted = accepted),
    summary = data.frame(draws = draws, accepted = sum(accepted), rejected = sum(!accepted), seed = seed,
      f2_lower_95 = ci[1], f2_median = ci[2], f2_upper_95 = ci[3]),
    settings = data.frame(signal_sd = signal_sd, dilution_cv = dilution_cv, volume_cv = volume_cv,
      dose_cv = dose_cv, withdrawal_cv = withdrawal_cv, calibration_uncertainty = calibration_uncertainty),
    rejected_reasons = as.data.frame(table(failures), stringsAsFactors = FALSE))
}
