# Concentration in mg/mL; volumes in mL; dose in mg; signal in AU.
fit_calibration <- function(standards) {
  cols <- c("concentration_mg_ml", "signal")
  if (!is.data.frame(standards) || anyDuplicated(names(standards)) ||
      !all(cols %in% names(standards)) || nrow(standards) < 4L) {
    stop("Calibration requires at least four standards and concentration_mg_ml and signal columns.")
  }
  for (col in cols) {
    if (!is.numeric(standards[[col]]) || any(!is.finite(standards[[col]]))) {
      stop("Standards must be numeric, finite, and nonmissing.")
    }
  }
  if (any(standards$concentration_mg_ml < 0) ||
      length(unique(standards$concentration_mg_ml)) < 3L) {
    stop("Include at least three distinct nonnegative concentrations.")
  }
  fit <- lm(signal ~ concentration_mg_ml, data = standards)
  slope <- unname(coef(fit)[2])
  if (!is.finite(slope) || slope <= 0) stop("Calibration slope must be positive.")
  diagnostics <- data.frame(standards, fitted_signal = fitted(fit), residual_signal = residuals(fit),
    back_calculated_mg_ml = (standards$signal - coef(fit)[1]) / slope)
  list(fit = fit, intercept = unname(coef(fit)[1]), slope = slope,
       range = range(standards$concentration_mg_ml), diagnostics = diagnostics,
       metrics = data.frame(intercept = unname(coef(fit)[1]), slope = slope,
         r_squared = summary(fit)$r.squared, residual_sd = summary(fit)$sigma,
         n = nrow(standards), concentration_min = min(standards$concentration_mg_ml),
         concentration_max = max(standards$concentration_mg_ml)))
}

quantify_samples <- function(samples, calibration) {
  cols <- c("product", "batch", "unit", "time_min", "signal", "dilution_factor",
            "sample_volume_ml", "vessel_volume_ml", "dose_mg", "sampling_mode")
  if (!is.data.frame(samples) || anyDuplicated(names(samples)) ||
      !all(cols %in% names(samples)) || !nrow(samples) || anyNA(samples[cols])) {
    stop("Sample table is empty, incomplete, duplicated, or contains missing values.")
  }
  d <- samples[cols]
  for (col in c("product", "batch", "unit", "sampling_mode")) {
    d[[col]] <- trimws(as.character(d[[col]]))
    if (any(!nzchar(d[[col]]))) stop("Empty identifier: ", col)
  }
  if (any(d$sampling_mode != "replacement")) {
    stop("Only immediate replacement with drug-free medium is supported: sampling_mode = replacement.")
  }
  for (col in c("time_min", "signal", "dilution_factor", "sample_volume_ml", "vessel_volume_ml", "dose_mg")) {
    if (!is.numeric(d[[col]]) || any(!is.finite(d[[col]]))) stop("Invalid numeric column: ", col)
  }
  if (any(d$dilution_factor < 1)) stop("Invalid dilution factor. The minimum is 1.")
  if (any(d$time_min < 0) || any(d$sample_volume_ml < 0) ||
      any(d$vessel_volume_ml <= 0) || any(d$dose_mg <= 0) ||
      any(d$sample_volume_ml >= d$vessel_volume_ml)) stop("Invalid time points, volumes, or doses.")
  # Reuse the experimental design checks before processing units.
  design <- d[c("product", "batch", "unit", "time_min")]
  design$percent <- 0
  validate_profiles(design)
  d <- d[order(d$product, d$batch, d$unit, d$time_min), ]
  d$aliquot_concentration_mg_ml <- (d$signal - calibration$intercept) / calibration$slope
  tolerance <- 1e-10 * max(1, calibration$range[2])
  if (any(d$aliquot_concentration_mg_ml < calibration$range[1] - tolerance) ||
      any(d$aliquot_concentration_mg_ml > calibration$range[2] + tolerance)) {
    stop("Aliquot concentration is outside the calibration range; review preparation and dilution. No automatic extrapolation.")
  }
  # OLS intercept cancellation can leave either sign at an exact physical zero.
  # Positive concentrations are snapped only within a machine-precision bound,
  # not the broader range-check tolerance or an analytical detection limit.
  zero_roundoff <- 8 * .Machine$double.eps * pmax(1, abs(d$signal), abs(calibration$intercept)) / calibration$slope
  near_zero <- (d$aliquot_concentration_mg_ml < 0 & d$aliquot_concentration_mg_ml >= -tolerance) |
    (calibration$range[1] == 0 & abs(d$aliquot_concentration_mg_ml) <= zero_roundoff)
  d$aliquot_concentration_mg_ml[near_zero] <- 0
  d$vessel_concentration_mg_ml <- d$aliquot_concentration_mg_ml * d$dilution_factor
  d$mass_in_vessel_mg <- d$vessel_concentration_mg_ml * d$vessel_volume_ml
  d$removed_before_mg <- NA_real_
  d$cumulative_mass_mg <- NA_real_
  d$percent <- NA_real_
  groups <- split_unit_rows(d)
  for (idx in groups) {
    u <- d[idx, ]
    if (length(unique(u$vessel_volume_ml)) != 1L || length(unique(u$dose_mg)) != 1L) {
      stop("Vessel volume and dose must be constant within each unit.")
    }
    removed <- c(0, head(cumsum(u$vessel_concentration_mg_ml * u$sample_volume_ml), -1L))
    d$removed_before_mg[idx] <- removed
    d$cumulative_mass_mg[idx] <- u$mass_in_vessel_mg + removed
    d$percent[idx] <- correct_replacement_sampling(u$vessel_concentration_mg_ml,
      u$sample_volume_ml, u$vessel_volume_ml[1], u$dose_mg[1])
  }
  profiles <- validate_profiles(d[c("product", "batch", "unit", "time_min", "percent")])
  list(profiles = profiles, audit = d)
}

run_raw_study <- function(calibration_input, samples_input, output,
                           reference = "Reference", test = "Test", iterations = 2000L,
                           seed = 2026L, metadata = list(), sep = ",", dec = ".", write_analysis = TRUE,
                           input_names = NULL, progress = function(stage) {}, estimate_plateau = FALSE) {
  files <- c(calibration = calibration_input, samples = samples_input)
  progress("reading")
  standards <- read_study_table(files["calibration"], sep, dec)
  samples <- read_study_table(files["samples"], sep, dec)
  provenance <- study_input_provenance(files, input_names)
  progress("calibration")
  calibration <- fit_calibration(standards)
  progress("quantification")
  quantified <- quantify_samples(samples, calibration)
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  save_csv <- function(x, name) write.csv(x, file.path(output, name), row.names = FALSE, fileEncoding = "UTF-8")
  save_csv(quantified$profiles, "profiles_from_raw.csv")
  save_csv(quantified$audit, "quantification_audit.csv")
  save_csv(calibration$metrics, "calibration_metrics.csv")
  save_csv(calibration$diagnostics, "calibration_diagnostics.csv")
  save_csv(standards, "calibration_input.csv")
  save_csv(samples, "samples_input.csv")
  save_csv(provenance, "raw_provenance.csv")
  study <- analyze_profiles(quantified$profiles, reference, test, iterations, seed, metadata,
    provenance, progress = progress, estimate_plateau = estimate_plateau)
  declared_volume <- suppressWarnings(as.numeric(metadata$protocol_volume_ml))
  sample_volumes <- sort(unique(quantified$audit$vessel_volume_ml))
  if (length(declared_volume) == 1L && is.finite(declared_volume) &&
      any(sample_volumes != declared_volume)) {
    study$warnings <- c(study$warnings, paste0("Protocol vessel volume (", declared_volume,
      " mL) differs from the sample file. Quantification used vessel_volume_ml from the sample file (",
      paste(sample_volumes, collapse = ", "), " mL)."))
  }
  if (write_analysis) write_study(study, file.path(output, "study"))
  list(calibration = calibration, quantified = quantified, study = study)
}

run_raw_example <- function(output = "outputs/raw-example") {
  run_raw_study("data/raw/calibration.csv", "data/raw/samples.csv", output)
}
