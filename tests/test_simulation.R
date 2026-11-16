source("R/load.R", encoding = "UTF-8")
source("R/simulation.R", encoding = "UTF-8")
passed <- 0L
check <- function(name, expr) { force(expr); passed <<- passed + 1L; cat("OK:", name, "\n") }
expect_error <- function(expr, pattern) {
  error <- tryCatch({ force(expr); NULL }, error = identity)
  stopifnot(inherits(error, "error"), grepl(pattern, conditionMessage(error), ignore.case = TRUE))
}
collection <- synthetic_study_collection()
quiet <- function(expr) withCallingHandlers(expr, warning = function(w) invokeRestart("muffleWarning"))

check("synthetic collection contains 15 complete cases and preserved leading-zero units", {
  stopifnot(nrow(collection$index) == 15L, length(collection$cases) == 15L,
    nrow(collection$truth_profiles) == 3240L, nrow(collection$unit_parameters) == 360L,
    all(collection$index$data_type == "synthetic"))
  for (case in collection$cases) {
    p <- quiet(validate_profiles(case$profiles))
    stopifnot(nrow(p) == 216L, nrow(case$samples) == 216L, nrow(case$calibration) == 18L,
      identical(unique(p$unit), sprintf("%03d", 1:12)), length(unique(p$time_min)) == 9L,
      all(p$time_min > 0), all(grepl("^SIM-", p$batch)))
  }
})
check("random generation reproduces exactly and preserves the caller RNG kind and seed", {
  RNGkind("L'Ecuyer-CMRG"); set.seed(413)
  old_kind <- RNGkind(); old_seed <- .Random.seed
  a <- synthetic_study_collection()
  stopifnot(identical(RNGkind(), old_kind), identical(.Random.seed, old_seed), identical(a, collection))
  b <- synthetic_study_collection(seed = 20261117L, batch_pairs = 1L, units = 6L)
  stopifnot(nrow(b$index) == 5L, all(b$index$n_reference == 6L),
    !identical(a$cases[[1]]$samples$signal, b$cases[[1]]$samples$signal), identical(.Random.seed, old_seed))
  rm(".Random.seed", envir = .GlobalEnv)
  invisible(synthetic_study_collection(batch_pairs = 1L, units = 2L))
  stopifnot(!exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE), identical(RNGkind(), old_kind))
})
check("shared reference observations and standards are identical within each batch pair", {
  for (b in 1:3) {
    ids <- collection$index$case_id[collection$index$batch_pair == b]
    reference <- collection$cases[[ids[1]]]$samples
    reference <- reference[reference$product == "Reference", ]
    for (id in ids) {
      samples <- collection$cases[[id]]$samples
      stopifnot(identical(reference, samples[samples$product == "Reference", ]),
        identical(collection$cases[[ids[1]]]$calibration, collection$cases[[id]]$calibration))
    }
  }
})
check("latent mass balance recovers the known cumulative curves without analytical noise", {
  truth <- collection$truth_profiles
  for (id in collection$index$case_id) for (product in c("Reference", "Test")) {
    d <- truth[truth$case_id == id & truth$product == product & truth$unit == "001", ]
    recovered <- correct_replacement_sampling(d$vessel_concentration_true_mg_ml, 5, 900, 100)
    stopifnot(max(abs(recovered - d$percent_true)) < 1e-10,
      all(diff(d$percent_true) >= 0), all(d$vessel_concentration_true_mg_ml > 0))
  }
})
check("raw inputs independently reconstruct the stored measured profiles in all cases", {
  for (case in collection$cases) {
    fit <- fit_calibration(case$calibration)
    quantified <- quiet(quantify_samples(case$samples, fit))
    profiles <- quiet(validate_profiles(case$profiles))
    stopifnot(identical(quantified$profiles[c("product", "batch", "unit", "time_min")],
      profiles[c("product", "batch", "unit", "time_min")]),
      max(abs(quantified$profiles$percent - profiles$percent)) < 1e-9)
  }
})
check("default scenarios exhibit the declared comparison and ineligibility behavior", {
  for (i in seq_len(nrow(collection$index))) {
    spec <- collection$index[i, ]
    comparison <- quiet(compare_profiles(collection$cases[[spec$case_id]]$profiles, "Reference", "Test"))
    if (spec$scenario == "similar") stopifnot(comparison$eligible, comparison$factors["f2"] > 50)
    if (spec$scenario %in% c("slow", "low_plateau")) stopifnot(comparison$eligible, comparison$factors["f2"] < 50)
    if (spec$scenario == "variable") stopifnot(!comparison$eligible, any(grepl("CV", comparison$reasons)))
    if (spec$scenario == "fast") stopifnot(!comparison$eligible, length(comparison$used_times) == 1L)
  }
})
check("noise is retained and measured profiles are distinct from latent truth", {
  case <- collection$cases[["similar-b01"]]
  truth <- collection$truth_profiles[collection$truth_profiles$case_id == "similar-b01", ]
  stopifnot(max(abs(case$profiles$percent - truth$percent_true)) > .1,
    any(abs(truth$signal_error_au) > 0), any(abs(case$calibration$signal -
      (.012 + 24 * case$calibration$concentration_mg_ml)) > 0))
  for (i in seq_len(nrow(collection$index))) {
    spec <- collection$index[i, ]; data <- collection$cases[[spec$case_id]]$profiles
    parameters <- collection$unit_parameters[collection$unit_parameters$case_id == spec$case_id &
      collection$unit_parameters$product == "Test", ]
    if (spec$scenario == "low_plateau") stopifnot(all(parameters$plateau_percent >= 70 & parameters$plateau_percent <= 75))
    stopifnot(all(is.finite(data$percent)))
  }
})
check("published CSVs reproduce byte for byte and existing datasets are protected", {
  folder <- tempfile()
  write_synthetic_studies(collection, folder)
  generated <- sort(list.files(folder, pattern = "\\.csv$", recursive = TRUE))
  published <- sort(list.files("data/synthetic", pattern = "\\.csv$", recursive = TRUE))
  stopifnot(length(generated) == 50L, identical(generated, published),
    identical(unname(tools::md5sum(file.path(folder, generated))),
      unname(tools::md5sum(file.path("data/synthetic", generated)))))
  before <- tools::md5sum(file.path(folder, generated))
  expect_error(write_synthetic_studies(collection, folder), "new or empty")
  stopifnot(identical(before, tools::md5sum(file.path(folder, generated))))
  unlink(folder, recursive = TRUE)
})
check("invalid generation settings fail before creating data", {
  expect_error(synthetic_study_collection(seed = NA_real_), "valid integer")
  expect_error(synthetic_study_collection(seed = .Machine$integer.max), "valid integer")
  expect_error(synthetic_study_collection(units = 1L), "at least two")
  expect_error(synthetic_study_collection(batch_pairs = 1.5), "positive batch")
})
cat(passed, "simulation test groups passed.\n")
