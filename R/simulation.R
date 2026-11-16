# Educational simulation only. No real product, method, or laboratory is modeled.
# Keep generation independent of the application's quantification/comparison helpers.
synthetic_study_collection <- function(seed = 20261116L, batch_pairs = 3L, units = 12L) {
  integer_scalar <- function(x, lower) is.numeric(x) && length(x) == 1L &&
    is.finite(x) && x >= lower && x == floor(x)
  if (!integer_scalar(seed, 0) || !integer_scalar(batch_pairs, 1) || !integer_scalar(units, 2) ||
      seed + 1000 * batch_pairs + 100 > .Machine$integer.max) stop("Use a valid integer seed, positive batch count, and at least two units.")
  old_kind <- RNGkind()
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit({
    do.call(RNGkind, as.list(old_kind))
    if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv) else
      if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv)
  })
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  scenarios <- data.frame(scenario = c("similar", "slow", "variable", "fast", "low_plateau"),
    label = c("Similar profiles", "Slower release", "High variability", "Very fast release", "Reduced plateau"),
    alpha_min = c(16.5, 30, 16.5, 1.6, 15.5), log_alpha_sd = c(.055, .055, .55, .055, .055),
    plateau_min = c(98, 98, 98, 98, 70), plateau_max = c(100, 100, 100, 100, 75),
    intended_check = c("eligible; f2 above 50", "eligible; f2 below 50", "ineligible; excessive CV",
      "ineligible; too few selected times", "eligible; f2 below 50"), stringsAsFactors = FALSE)
  times <- c(5, 10, 15, 20, 30, 45, 60, 90, 120)
  dose <- 100; volume <- 900; withdrawal <- 5
  simulate_product <- function(product, batch, alpha, log_sd, plateau_min, plateau_max, product_seed) {
    set.seed(product_seed)
    batch_multiplier <- exp(rnorm(1, -.5 * .04^2, .04))
    scales <- alpha * batch_multiplier * exp(rnorm(units, 0, log_sd))
    shapes <- exp(rnorm(units, log(1.12), .025))
    plateaus <- runif(units, plateau_min, plateau_max)
    parameters <- data.frame(product = product, batch = batch, unit = sprintf("%03d", seq_len(units)),
      alpha_min = scales, beta = shapes, plateau_percent = plateaus,
      batch_alpha_multiplier = batch_multiplier, generation_seed = product_seed)
    raw <- truth <- vector("list", units)
    for (i in seq_len(units)) {
      percent <- plateaus[i] * (1 - exp(-(times / scales[i])^shapes[i]))
      concentration <- numeric(length(times)); removed <- 0
      for (j in seq_along(times)) {
        concentration[j] <- (percent[j] * dose / 100 - removed) / volume
        removed <- removed + concentration[j] * withdrawal
      }
      dilution <- ifelse(times <= 10, 5, 10)
      aliquot <- concentration / dilution
      signal_true <- .012 + 24 * aliquot
      signal_sd <- .00025 + .002 * abs(signal_true)
      signal <- round(signal_true + rnorm(length(times), 0, signal_sd), 8)
      context <- data.frame(product = product, batch = batch, unit = sprintf("%03d", i), time_min = times)
      raw[[i]] <- cbind(context, signal = signal, dilution_factor = dilution, sample_volume_ml = withdrawal,
        vessel_volume_ml = volume, dose_mg = dose, sampling_mode = "replacement")
      truth[[i]] <- cbind(context, percent_true = percent,
        vessel_concentration_true_mg_ml = concentration, aliquot_concentration_true_mg_ml = aliquot,
        signal_true = signal_true, signal_sd_au = signal_sd, signal_error_au = signal - signal_true)
    }
    list(samples = do.call(rbind, raw), truth = do.call(rbind, truth), parameters = parameters)
  }
  cases <- index <- parameter_rows <- truth_rows <- calibration_rows <- list()
  for (b in seq_len(batch_pairs)) {
    block_seed <- seed + 1000L * b
    set.seed(block_seed)
    standards <- expand.grid(concentration_mg_ml = c(0, .005, .01, .015, .02, .025), replicate = 1:3)
    standards$signal <- round(.012 + 24 * standards$concentration_mg_ml + rnorm(nrow(standards), 0, .0005), 8)
    # Centered arithmetic OLS, without calling fit_calibration(), lm(), or quantify_samples().
    x <- standards$concentration_mg_ml; y <- standards$signal
    slope <- sum((x - mean(x)) * (y - mean(y))) / sum((x - mean(x))^2)
    intercept <- mean(y) - slope * mean(x)
    calibration_rows[[b]] <- data.frame(batch_pair = b, seed = block_seed, true_intercept_au = .012,
      true_slope_au_ml_mg = 24, standard_signal_sd_au = .0005,
      fitted_intercept_au = intercept, fitted_slope_au_ml_mg = slope)
    reference <- simulate_product("Reference", sprintf("SIM-REF-B%02d", b), 15.5, .055, 98, 100, block_seed + 1L)
    for (s in seq_len(nrow(scenarios))) {
      spec <- scenarios[s, ]; id <- sprintf("%s-b%02d", spec$scenario, b)
      test <- simulate_product("Test", sprintf("SIM-%s-B%02d", toupper(spec$scenario), b),
        spec$alpha_min, spec$log_alpha_sd, spec$plateau_min, spec$plateau_max, block_seed + 10L + s)
      samples <- rbind(reference$samples, test$samples)
      observed <- samples[c("product", "batch", "unit", "time_min")]
      observed$percent <- NA_real_
      for (product in c("Reference", "Test")) for (unit in unique(samples$unit)) {
        idx <- which(samples$product == product & samples$unit == unit)
        c_vessel <- ((samples$signal[idx] - intercept) / slope) * samples$dilution_factor[idx]
        withdrawn_before <- c(0, head(cumsum(c_vessel * samples$sample_volume_ml[idx]), -1L))
        observed$percent[idx] <- 100 * (volume * c_vessel + withdrawn_before) / dose
      }
      cases[[id]] <- list(profiles = observed, samples = samples, calibration = standards)
      index[[id]] <- data.frame(case_id = id, data_type = "synthetic", scenario = spec$scenario,
        label = spec$label, batch_pair = b, n_reference = units, n_test = units, n_times = length(times),
        master_seed = seed, reference_seed = block_seed + 1L, test_seed = block_seed + 10L + s,
        calibration_seed = block_seed, intended_check = spec$intended_check,
        profiles_file = paste0(id, "/profiles.csv"), samples_file = paste0(id, "/samples.csv"),
        calibration_file = paste0(id, "/calibration.csv"), stringsAsFactors = FALSE)
      parameter_rows[[id]] <- cbind(case_id = id, rbind(reference$parameters, test$parameters))
      truth_rows[[id]] <- cbind(case_id = id, rbind(reference$truth, test$truth))
    }
  }
  bind <- function(rows) { out <- do.call(rbind, unname(rows)); rownames(out) <- NULL; out }
  list(index = bind(index), scenarios = scenarios, unit_parameters = bind(parameter_rows),
    truth_profiles = bind(truth_rows), calibration_parameters = bind(calibration_rows), cases = cases)
}

write_synthetic_studies <- function(collection, output) {
  nonempty <- function(path) length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0L
  if (file.exists(output) && (!dir.exists(output) || nonempty(output))) stop("Synthetic output must be new or empty; use --check for the published dataset.")
  dir.create(dirname(output), recursive = TRUE, showWarnings = FALSE)
  stage <- tempfile(".synthetic-", tmpdir = dirname(output)); dir.create(stage)
  on.exit(unlink(stage, recursive = TRUE))
  save_csv <- function(data, name) write.csv(data, file.path(stage, name), row.names = FALSE, fileEncoding = "UTF-8")
  for (name in c("index", "scenarios", "unit_parameters", "truth_profiles", "calibration_parameters")) {
    save_csv(collection[[name]], paste0(if (name == "index") "study_index" else name, ".csv"))
  }
  for (id in names(collection$cases)) {
    dir.create(file.path(stage, id))
    for (name in c("profiles", "samples", "calibration")) save_csv(collection$cases[[id]][[name]], file.path(id, paste0(name, ".csv")))
  }
  if (file.exists(output) && (!dir.exists(output) || nonempty(output))) stop("Synthetic destination changed; existing files retained.")
  if (dir.exists(output)) unlink(output, recursive = TRUE)
  if (!file.rename(stage, output)) stop("Could not publish the synthetic dataset.")
  invisible(normalizePath(output))
}
