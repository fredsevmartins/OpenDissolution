for (file in c("validation", "analysis", "models", "plotting", "pipeline", "examples", "quantification")) {
  source(file.path("R", paste0(file, ".R")), encoding = "UTF-8")
}

passed <- 0L
check <- function(name, code) {
  force(code)
  passed <<- passed + 1L
  cat("OK:", name, "\n")
}
expect_error <- function(expr, pattern) {
  error <- tryCatch({ force(expr); NULL }, error = identity)
  stopifnot(inherits(error, "error"), grepl(pattern, conditionMessage(error), ignore.case = TRUE))
}
expect_warning <- function(expr, pattern) {
  messages <- character()
  value <- withCallingHandlers(expr, warning = function(w) {
    messages <<- c(messages, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  stopifnot(any(grepl(pattern, messages, ignore.case = TRUE)))
  invisible(value)
}

fixture <- function() {
  d <- expand.grid(time_min = c(0, 5, 10, 20, 30, 45), unit = sprintf("U%02d", 1:12),
                   product = c("Reference", "Test"), stringsAsFactors = FALSE)
  d$batch <- "B01"
  d$percent <- c(0, 20, 40, 60, 86, 95)[match(d$time_min, c(0, 5, 10, 20, 30, 45))]
  d
}
d <- fixture()

check("identical profiles: f1 = 0, f2 = 100", {
  stopifnot(isTRUE(all.equal(unname(profile_factors(c(20, 50, 80), c(20, 50, 80))), c(0, 100))))
})
check("constant ten-point difference: analytical reference", {
  f <- profile_factors(c(20, 50, 80), c(30, 60, 90))
  stopifnot(abs(f["f1"] - 20) < 1e-12,
            abs(f["f2"] - 50 * log10(100 / sqrt(101))) < 1e-12)
})
check("factors reject incompatible vectors and zero reference", {
  expect_error(profile_factors(c(10, 20), 10), "invalid")
  expect_error(profile_factors(c(0, 0), c(1, 2)), "invalid")
})
check("withdrawal correction uses only previous samples", {
  # Vessel 100 mL, withdrawal 10 mL; dose 100 mg.
  stopifnot(isTRUE(all.equal(correct_replacement_sampling(c(0.1, 0.2, 0.3), 10, 100, 100),
                             c(10, 21, 33))))
  stopifnot(identical(correct_replacement_sampling(0.1, 10, 100, 100), 10))
  stopifnot(isTRUE(all.equal(correct_replacement_sampling(c(0.1, 0.2, 0.3), c(5, 10, 15), 100, 100),
                             c(10, 20.5, 32.5))))
  expect_error(correct_replacement_sampling(1:3, c(1, 2), 100, 100), "invalid")
  expect_error(correct_replacement_sampling(1:3, 100, 100, 100), "invalid")
})
check("valid data and known statistics", {
  stopifnot(nrow(validate_profiles(d)) == 144)
  s <- summarize_profiles(d)
  stopifnot(nrow(s) == 12, all(s$n == 12), all(s$sd == 0),
            all(is.na(s$cv[s$time_min == 0])))
})
check("validation rejects missing values, duplicates, and incomplete time grids", {
  bad <- d; bad$percent[1] <- NA_real_
  expect_error(validate_profiles(bad), "missing")
  expect_error(validate_profiles(rbind(d, d[1, ])), "duplicate")
  expect_error(validate_profiles(d[-1, ]), "complete time grid")
  bad <- d; bad$product[1] <- " "
  expect_error(validate_profiles(bad), "empty")
  bad <- d; bad$time_min[1] <- -1
  expect_error(validate_profiles(bad), "negative")
  bad <- d; bad$percent <- as.character(bad$percent)
  expect_error(validate_profiles(bad), "numeric")
})
check("validation warns without truncation or smoothing", {
  bad <- d; bad$percent[6] <- 105
  out <- expect_warning(validate_profiles(bad), "above 100")
  stopifnot(max(out$percent) == 105)
  bad <- d; bad$percent[3] <- 10
  expect_warning(validate_profiles(bad), "Decreasing")
})
check("f2 selection excludes zero and includes only the first point above 85%", {
  cmp <- compare_profiles(d, "Reference", "Test")
  stopifnot(cmp$eligible, identical(cmp$used_times, c(5, 10, 20, 30)), cmp$factors["f2"] == 100,
            !cmp$selection$used[cmp$selection$time_min == 45])
})
check("the 85% cutoff also considers the test product", {
  bad <- d
  idx <- bad$product == "Test"
  bad$percent[idx] <- c(0, 30, 60, 90, 95, 99)[match(bad$time_min[idx], c(0, 5, 10, 20, 30, 45))]
  cmp <- compare_profiles(bad, "Reference", "Test")
  stopifnot(identical(cmp$used_times, c(5, 10, 20)), cmp$eligible)
})
check("the cutoff compares means before display rounding", {
  profiles <- d
  at_20 <- profiles$product == "Test" & profiles$time_min == 20
  profiles$percent[at_20] <- 85
  exact <- compare_profiles(profiles, "Reference", "Test")
  stopifnot(identical(exact$used_times, c(5, 10, 20, 30)))
  profiles$percent[at_20] <- 85 + 1e-5
  over <- compare_profiles(profiles, "Reference", "Test")
  stopifnot(identical(over$used_times, c(5, 10, 20)),
    over$selection$selection_reason[over$selection$time_min == 20] == "Test first exceeded 85%",
    over$selection$selection_reason[over$selection$time_min == 30] == "After the 85% cutoff")
})
check("CV limits include equality and identify small violations by product and time", {
  profiles <- expand.grid(time_min = c(5, 10, 20), unit = seq_len(25),
    product = c("Reference", "Test"), stringsAsFactors = FALSE)
  profiles$batch <- "B01"
  deviations <- c(rep(-1, 12), rep(1, 12), 0)[profiles$unit]
  profiles$percent <- c(50, 70, 80)[match(profiles$time_min, c(5, 10, 20))] +
    c(10, 7, 8)[match(profiles$time_min, c(5, 10, 20))] * deviations
  exact <- compare_profiles(profiles, "Reference", "Test")
  stopifnot(exact$eligible, identical(exact$selection$reference_cv, c(20, 10, 10)),
    nrow(comparison_cv_violations(exact)) == 0L)
  increase <- (profiles$product == "Reference" & profiles$time_min == 5) |
    (profiles$product == "Test" & profiles$time_min == 10)
  profiles$percent[increase] <- profiles$percent[increase] + 1e-5 * deviations[increase]
  over <- compare_profiles(profiles, "Reference", "Test")
  violations <- comparison_cv_violations(over)
  stopifnot(!over$eligible, identical(violations$time_min, c(5, 10)),
    identical(violations$product, c("Reference", "Test")),
    identical(violations$cv_limit, c(20, 10)), all(violations$cv > violations$cv_limit),
    identical(round(violations$cv, 3), violations$cv_limit))
})
check("fewer units or time points prevent eligibility", {
  small <- d[d$unit %in% sprintf("U%02d", 1:6), ]
  cmp <- compare_profiles(small, "Reference", "Test")
  stopifnot(!cmp$eligible, any(grepl("12 units", cmp$reasons)))
  fast <- d
  fast$percent <- c(0, 90, 92, 95, 98, 99)[match(fast$time_min, c(0, 5, 10, 20, 30, 45))]
  cmp <- compare_profiles(fast, "Reference", "Test")
  stopifnot(!cmp$eligible, length(cmp$used_times) == 1,
            any(grepl("three positive time points", cmp$reasons)))
})
check("high variability prevents eligibility", {
  bad <- d
  bad$percent[bad$unit %in% sprintf("U%02d", 1:6)] <- bad$percent[bad$unit %in% sprintf("U%02d", 1:6)] * 0.5
  cmp <- compare_profiles(bad, "Reference", "Test")
  stopifnot(!cmp$eligible, any(grepl("CV", cmp$reasons)))
})
check("zero reference produces missing factors and an explicit reason", {
  for (zero_both in c(TRUE, FALSE)) {
    zero <- d
    zero$percent[zero_both | zero$product == "Reference"] <- 0
    cmp <- compare_profiles(zero, "Reference", "Test")
    stopifnot(!cmp$eligible, all(is.na(cmp$factors)), grepl("zero", cmp$unavailable_reason))
    set.seed(42); before <- .Random.seed
    bootstrap <- bootstrap_f2(zero, cmp, 100)
    stopifnot(bootstrap$summary$iterations == 0, is.na(bootstrap$summary$lower_95),
      is.na(bootstrap$summary$upper_95), grepl("Reference mean is zero", bootstrap$summary$scope),
      identical(bootstrap$values, data.frame(replicate = integer(), f2 = numeric())),
      identical(before, .Random.seed))
  }
})
check("comparison rejects multiple batches and incorrect products", {
  bad <- d; bad$batch[bad$unit == "U01"] <- "B02"
  expect_error(compare_profiles(bad, "Reference", "Test"), "one batch")
  expect_error(compare_profiles(d, "Reference", "Other"), "two distinct products")
})
check("row order does not change comparison or statistics", {
  a <- compare_profiles(d, "Reference", "Test")
  b <- compare_profiles(d[rev(seq_len(nrow(d))), ], "Reference", "Test")
  stopifnot(identical(a$factors, b$factors), identical(a$used_times, b$used_times))
})
check("bootstrap of identical units has the correct degenerate interval", {
  cmp <- compare_profiles(d, "Reference", "Test")
  b <- bootstrap_f2(d, cmp, 100)
  stopifnot(all(b$values$f2 == 100), b$summary$lower_95 == 100, b$summary$upper_95 == 100)
})
check("bootstrap is reproducible and preserves session RNG", {
  varied <- d
  varied$percent <- varied$percent * (1 - as.integer(sub("U", "", varied$unit)) / 1000)
  cmp <- compare_profiles(varied, "Reference", "Test")
  set.seed(42); before <- .Random.seed
  a <- bootstrap_f2(varied, cmp, 100, seed = 7)
  stopifnot(identical(before, .Random.seed))
  b <- bootstrap_f2(varied, cmp, 100, seed = 7)
  stopifnot(identical(a, b), sd(a$values$f2) > 0, all(is.finite(a$values$f2)))
})
check("models recover parameters from a known curve", {
  times <- c(2, 5, 10, 15, 20, 30, 45, 60)
  # A small perturbation avoids a numerically perfect fit.
  s <- data.frame(product = "A", time_min = times,
                  mean = 100 * (1 - exp(-0.06 * times)) + c(0.01, -0.01, 0.02, -0.01, 0.01, -0.02, 0.01, 0))
  fit <- fit_kinetics(s)
  stopifnot(all(fit$metrics$status == "ok"), all(fit$metrics$rmse < 0.03),
            abs(fit$parameters$estimate[fit$parameters$parameter == "k"] - 0.06) < 0.0001,
            abs(fit$parameters$estimate[fit$parameters$parameter == "beta"] - 1) < 0.01,
            nrow(fit$residuals) == 16)
})
check("insufficient fits are recorded without stopping the analysis", {
  fit <- fit_kinetics(data.frame(product = "A", time_min = c(5, 10), mean = c(20, 40)))
  stopifnot(all(fit$metrics$status != "ok"), nrow(fit$parameters) == 0, nrow(fit$residuals) == 0)
})
check("the complete pipeline exports results and a plot", {
  input <- tempfile(fileext = ".csv")
  output <- tempfile(pattern = "opendissolution-")
  write.csv(d, input, row.names = FALSE)
  study <- run_study(input, iterations = 100)
  write_study(study, output)
  expected <- c("validated_input.csv", "input_provenance.csv", "profile_summary.csv", "comparison.csv", "comparison_times.csv", "bootstrap_summary.csv",
                "bootstrap_replicates.csv", "kinetics_metrics.csv", "kinetics_parameters.csv",
                "kinetics_residuals.csv", "profiles.pdf", "session-info.txt", "analysis-notes.txt")
  stopifnot(all(file.exists(file.path(output, expected))),
            file.info(file.path(output, "profiles.pdf"))$size > 1000,
            read.csv(file.path(output, "comparison.csv"))$f2 == 100)
  unlink(input); unlink(output, recursive = TRUE)
})

check("demonstration scenarios distinguish similarity, slow release, and variability", {
  examples <- run_examples()
  stopifnot(identical(examples$results$implemented_checks, c(TRUE, TRUE, FALSE)),
            examples$studies$similar$comparison$factors["f2"] > 50,
            examples$studies$slow$comparison$factors["f2"] < 50,
            any(grepl("CV", examples$studies$variable$comparison$reasons)))
  for (study in examples$studies) {
    stopifnot(nrow(study$data) == 192, nrow(study$bootstrap$values) == 2000,
              all(study$kinetics$metrics$status == "ok"))
  }
  # The reference is shared; the three test products have distinct batches.
  refs <- lapply(examples$studies, function(x) x$data[x$data$product == "Reference", ])
  stopifnot(identical(refs[[1]], refs[[2]]), identical(refs[[1]], refs[[3]]))
})
check("the published summary matches the example calculations", {
  calculated <- run_examples()$results
  published <- read.csv("examples/results.csv", stringsAsFactors = FALSE)
  stopifnot(identical(calculated$scenario, published$scenario),
            identical(calculated$implemented_checks, published$implemented_checks))
  for (column in c("f1", "f2", "lower_95", "upper_95")) {
    stopifnot(max(abs(calculated[[column]] - published[[column]])) < 1e-8)
  }
})

standards <- expand.grid(concentration_mg_ml = c(0, 1, 2, 3), replicate = 1:2)
standards$signal <- 2 + 3 * standards$concentration_mg_ml + c(-0.01, 0.01)[standards$replicate]
calibration <- fit_calibration(standards)
raw_fixture <- data.frame(product = "A", batch = "B", unit = "U01", time_min = c(5, 10, 15),
  signal = c(2.15, 2.3, 2.45), dilution_factor = 2, sample_volume_ml = 10,
  vessel_volume_ml = 100, dose_mg = 100, sampling_mode = "replacement")

check("calibration recovers intercept and slope without forcing zero", {
  stopifnot(abs(calibration$intercept - 2) < 1e-10, abs(calibration$slope - 3) < 1e-10,
            max(abs(calibration$diagnostics$residual_signal)) < 0.011)
  expect_error(fit_calibration(data.frame(concentration_mg_ml = 1:4, signal = 4:1)), "positive")
  expect_error(fit_calibration(data.frame(concentration_mg_ml = c(0, 0, 1, 1), signal = 1:4)), "three")
  bad <- standards; bad$signal[1] <- NA_real_
  expect_error(fit_calibration(bad), "missing")
})
check("signal → dilution → mass balance matches a manual calculation", {
  result <- quantify_samples(raw_fixture, calibration)
  # Aliquots: 0.05, 0.10, 0.15 mg/mL. Vessel: 0.1, 0.2, 0.3.
  # Before the third collection, 1 + 2 = 3 mg has already been withdrawn.
  stopifnot(max(abs(result$profiles$percent - c(10, 21, 33))) < 1e-10,
    max(abs(result$audit$removed_before_mg - c(0, 1, 3))) < 1e-10,
    max(abs(result$audit$vessel_concentration_mg_ml - c(0.1, 0.2, 0.3))) < 1e-10)
})
check("raw correction orders time points and keeps units independent", {
  second <- raw_fixture; second$unit <- "U02"; second$sample_volume_ml <- 0
  data <- rbind(raw_fixture, second)
  result <- quantify_samples(data[rev(seq_len(nrow(data))), ], calibration)
  stopifnot(max(abs(result$profiles$percent[result$profiles$unit == "U02"] - c(10, 20, 30))) < 1e-10,
    max(abs(result$profiles$percent[result$profiles$unit == "U01"] - c(10, 21, 33))) < 1e-10)
})
check("quantification rejects extrapolation and incompatible protocols", {
  bad <- raw_fixture; bad$signal[1] <- 20
  expect_error(quantify_samples(bad, calibration), "outside the calibration range")
  bad <- raw_fixture; bad$signal[1] <- 1
  expect_error(quantify_samples(bad, calibration), "outside the calibration range")
  bad <- raw_fixture; bad$sampling_mode <- "no_replacement"
  expect_error(quantify_samples(bad, calibration), "Only immediate replacement")
  bad <- raw_fixture; bad$vessel_volume_ml[1] <- 90
  expect_error(quantify_samples(bad, calibration), "constant")
  bad <- raw_fixture; bad$dilution_factor[1] <- 0.5
  expect_error(quantify_samples(bad, calibration), "invalid")
  expect_error(quantify_samples(rbind(raw_fixture, raw_fixture[1, ]), calibration), "duplicate")
})
check("the raw workflow exports an audit and recovers profiles within the simulated error", {
  output <- tempfile(pattern = "raw-study-")
  raw <- run_raw_example(output)
  truth <- read_profiles("data/example_profiles.csv")
  observed <- raw$quantified$profiles
  stopifnot(identical(observed[c("product", "batch", "unit", "time_min")],
                      truth[c("product", "batch", "unit", "time_min")]),
    max(abs(observed$percent - truth$percent)) < 0.1,
    file.exists(file.path(output, "quantification_audit.csv")),
    file.exists(file.path(output, "raw_provenance.csv")),
    file.exists(file.path(output, "study", "comparison.csv")))
  unlink(output, recursive = TRUE)
})

cat("\n", passed, " test groups passed.\n", sep = "")
