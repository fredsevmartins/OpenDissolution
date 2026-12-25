source("R/load.R", encoding = "UTF-8")
passed <- 0L
check <- function(name, expr) { force(expr); passed <<- passed + 1L; cat("OK:", name, "\n") }
expect_error <- function(expr, pattern) {
  e <- tryCatch({force(expr); NULL}, error = identity)
  stopifnot(inherits(e, "error"), grepl(pattern, conditionMessage(e), ignore.case = TRUE))
}

check("independent disprofas 0.2.1 reference values", {
  profiles <- read.csv("tests/fixtures/reference_profiles.csv", stringsAsFactors = FALSE)
  expected <- read.csv("tests/fixtures/reference_results.csv", stringsAsFactors = FALSE)
  for (i in seq_len(nrow(expected))) {
    d <- profiles[profiles$case == expected$case[i], ]
    actual <- profile_factors(d$reference, d$test)
    stopifnot(abs(actual["f1"] - expected$f1[i]) < 1e-10,
              abs(actual["f2"] - expected$f2[i]) < 1e-10)
  }
})
check("decimal-comma CSV preserves identifiers and decimals", {
  path <- tempfile(fileext = ".csv")
  writeLines(c('product;batch;unit;time_min;percent', 'R;001;002;5;12,5',
               'R;001;002;10;25,5'), path)
  d <- read_profiles(path, sep = ";", dec = ",")
  stopifnot(identical(d$batch, rep("001", 2)), identical(d$unit, rep("002", 2)),
            identical(d$percent, c(12.5, 25.5)))
  expect_error(read_profiles(path, sep = ";", dec = "."), "Invalid number")
  writeLines(c('product,product,unit,time_min,percent', 'R,R,U,5,12'), path)
  expect_error(read_study_table(path), "duplicate")
  unlink(path)
})
check("unit kinetics preserve failures without inventing intervals", {
  d <- read_profiles("data/example_profiles.csv")
  fits <- fit_unit_kinetics(d, iterations = 100)
  stopifnot(nrow(fits$metrics) == 48, all(fits$metrics$status == "ok"),
    all(fits$summary$n_fitted == 12), all(fits$summary$n_failed == 0),
    all(fits$summary$upper_mean_95 >= fits$summary$lower_mean_95))
  short <- d[d$time_min %in% c(0, 5, 10), ]
  failed <- fit_unit_kinetics(short, iterations = 100)
  stopifnot(all(failed$metrics$status != "ok"), !nrow(failed$summary))
})
check("warnings and metadata are included in the results bundle", {
  d <- read_profiles("data/example_profiles.csv")
  d$percent[d$time_min == 60] <- 102
  study <- analyze_profiles(d, iterations = 100, metadata = list(title = "Study <script>alert(1)</script>"))
  stopifnot(any(grepl("100", study$warnings)))
  folder <- tempfile()
  export_study(study, folder)
  html <- paste(readLines(file.path(folder, "report.html"), warn = FALSE), collapse = "\n")
  stopifnot(grepl("&lt;script&gt;", html, fixed = TRUE), !grepl("<script>alert(1)</script>", html, fixed = TRUE),
    grepl("<svg", html, fixed = TRUE), !grepl('src="https://', html, fixed = TRUE),
    file.exists(file.path(folder, "unit_kinetics_summary.csv")),
    any(grepl("100", readLines(file.path(folder, "analysis-notes.txt")))))
  expect_error(analyze_profiles(d, iterations = 100, metadata = list(title = c("A", "B"))), "Metadata")
  unlink(folder, recursive = TRUE)
})

check("reports omit unavailable f2 intervals and label exploratory comparisons", {
  for (scenario in c("zero", "slow", "variable")) {
    folder <- tempfile()
    if (scenario == "zero") {
      d <- read_profiles("data/example_profiles.csv")
      d$percent <- 0
    } else {
      d <- read_profiles(paste0("data/example_", scenario, ".csv"))
    }
    study <- analyze_profiles(d, iterations = 100)
    export_study(study, folder)
    html <- paste(readLines(file.path(folder, "report.html"), warn = FALSE), collapse = "\n")
    factors <- read.csv(file.path(folder, "comparison.csv"))
    bootstrap <- read.csv(file.path(folder, "bootstrap_summary.csv"))
    values <- read.csv(file.path(folder, "bootstrap_replicates.csv"))
    if (scenario == "zero") {
      stopifnot(!factors$factors_available, is.na(factors$f2), !factors$eligible_for_implemented_checks,
        bootstrap$iterations == 0, all(is.na(bootstrap[c("lower_95", "upper_95")])), nrow(values) == 0,
        identical(names(values), c("replicate", "f2")),
        grepl("f₂ unavailable. Reference mean is zero", html, fixed = TRUE))
    } else {
      checks_met <- scenario == "slow"
      stopifnot(factors$factors_available, factors$eligible_for_implemented_checks == checks_met,
        all(is.finite(unlist(bootstrap[c("lower_95", "upper_95")]))), nrow(values) == 100,
        round(factors$f2, 2) == if (checks_met) 32.71 else 62.54)
      expected_message <- if (checks_met) "Implemented checks met." else "CV violations at selected times"
      stopifnot(grepl(expected_message, html, fixed = TRUE))
    }
    unlink(folder, recursive = TRUE)
  }
})

standards <- expand.grid(concentration_mg_ml = c(0, 1, 2, 3), replicate = 1:2)
standards$signal <- 2 + 3 * standards$concentration_mg_ml + c(-.01, .01)[standards$replicate]
cal <- fit_calibration(standards)
samples <- expand.grid(time_min = c(5, 10, 15), unit = c("U1", "U2"),
                       product = c("R", "T"), stringsAsFactors = FALSE)
samples$batch <- "B"
samples$signal <- c(2.15, 2.30, 2.45)[match(samples$time_min, c(5, 10, 15))]
samples$signal[samples$product == "T"] <- samples$signal[samples$product == "T"] + .02
samples$dilution_factor <- 2
samples$sample_volume_ml <- 10
samples$vessel_volume_ml <- 100
samples$dose_mg <- 100
samples$sampling_mode <- "replacement"
nominal <- quantify_samples(samples, cal)$profiles
cmp <- compare_profiles(nominal, "R", "T")
check("propagation with zero uncertainties exactly reproduces nominal values", {
  u <- propagate_analytical_uncertainty(samples, cal, cmp, draws = 100, calibration_uncertainty = FALSE)
  stopifnot(max(abs(u$profiles$median - nominal$percent)) < 1e-10,
    max(abs(u$replicates$f2 - cmp$factors["f2"])) < 1e-10, u$summary$rejected == 0)
})
check("dilution uncertainty leaves direct readings fixed", {
  direct <- samples
  direct$dilution_factor <- 1
  mixed <- direct
  mixed$dilution_factor[mixed$time_min > 5] <- 2
  set.seed(41)
  before <- .Random.seed
  for (dataset in list(direct, mixed, samples)) {
    profiles <- quantify_samples(dataset, cal)$profiles
    comparison <- compare_profiles(profiles, "R", "T")
    u <- propagate_analytical_uncertainty(dataset, cal, comparison, draws = 100,
      calibration_uncertainty = FALSE, dilution_cv = .01)
    stopifnot(u$summary$accepted == 100L, nrow(u$rejected_reasons) == 0L)
    if (identical(dataset, direct)) {
      stopifnot(isTRUE(all.equal(u$profiles$median, profiles$percent)),
        all(u$profiles$lower_95 == u$profiles$upper_95))
    } else {
      stopifnot(any(u$profiles$lower_95 < u$profiles$upper_95))
    }
    if (identical(dataset, mixed)) {
      # First time has direct readings and no mass removed beforehand.
      first <- profiles$time_min == 5
      stopifnot(isTRUE(all.equal(u$profiles$median[first], profiles$percent[first])),
        all(u$profiles$lower_95[first] == u$profiles$upper_95[first]))
      repeated <- propagate_analytical_uncertainty(dataset, cal, comparison, draws = 100,
        calibration_uncertainty = FALSE, dilution_cv = .01)
      stopifnot(identical(u, repeated))
    }
  }
  stopifnot(identical(before, .Random.seed))
})
check("dilution factors below 1 are counted and the rejection threshold is strict", {
  near_limit <- samples
  near_limit$dilution_factor <- 1
  cv <- .01
  variance <- log1p(cv^2)
  set.seed(2027L)
  sorted_multipliers <- sort(exp(rnorm(100, -variance / 2, sqrt(variance))))
  before <- .Random.seed
  simulate <- function(expected_rejections) {
    # With a single diluting row the rejection cutoff is known from order statistics.
    bracket <- expected_rejections + 0:1
    near_limit$dilution_factor[1] <- 1 / mean(sorted_multipliers[bracket])
    profiles <- quantify_samples(near_limit, cal)$profiles
    comparison <- compare_profiles(profiles, "R", "T")
    propagate_analytical_uncertainty(near_limit, cal, comparison, draws = 100,
      calibration_uncertainty = FALSE, dilution_cv = cv)
  }
  u <- simulate(10L)
  stopifnot(u$summary$accepted == 90L, u$summary$rejected == 10L,
    identical(u$rejected_reasons$Freq, 10L),
    grepl("Invalid dilution factor", u$rejected_reasons$failures, fixed = TRUE))
  err <- tryCatch(simulate(11L), analytical_draws_rejected = identity)
  stopifnot(inherits(err, "analytical_draws_rejected"), identical(err$rejected_reasons$Freq, 11L),
    grepl("11/100", conditionMessage(err), fixed = TRUE),
    grepl("Invalid dilution factor", conditionMessage(err), fixed = TRUE),
    identical(before, .Random.seed))
  near_limit$dilution_factor[1] <- .99
  expect_error(quantify_samples(near_limit, cal), "Invalid dilution factor")
})
check("dose uncertainty preserves temporal dependence and RNG", {
  set.seed(41); before <- .Random.seed
  a <- propagate_analytical_uncertainty(samples, cal, cmp, draws = 100,
                                      calibration_uncertainty = FALSE, dose_cv = .05)
  stopifnot(identical(before, .Random.seed), sd(a$replicates$f2) > 0)
  b <- propagate_analytical_uncertainty(samples, cal, cmp, draws = 100,
                                      calibration_uncertainty = FALSE, dose_cv = .05)
  stopifnot(identical(a, b))
  ratios <- a$profiles$lower_95 / nominal$percent
  groups <- interaction(nominal$product, nominal$unit, drop = TRUE)
  stopifnot(all(vapply(split(ratios, groups), function(x) diff(range(x)) < 1e-10, logical(1))))
})
check("out-of-range draws are neither hidden nor truncated", {
  expect_error(propagate_analytical_uncertainty(samples, cal, cmp, draws = 100, signal_sd = 100), "10%")
  expect_error(propagate_analytical_uncertainty(samples, cal, cmp, draws = 10), "100 draws")
})
check("calibration uncertainty is shared across samples", {
  u <- propagate_analytical_uncertainty(samples, cal, cmp, draws = 100)
  stopifnot(u$summary$rejected == 0, any(u$profiles$upper_95 > u$profiles$lower_95))
  p <- u$profiles
  one <- p[p$product == "R" & p$unit == "U1", ]
  two <- p[p$product == "R" & p$unit == "U2", ]
  stopifnot(identical(one$lower_95, two$lower_95), identical(one$upper_95, two$upper_95))
  study <- analyze_profiles(nominal, "R", "T", iterations = 100)
  study$analytical_uncertainty <- u
  dir <- tempfile()
  export_study(study, dir)
  stopifnot(file.exists(file.path(dir, "analytical_uncertainty_replicates.csv")),
            file.exists(file.path(dir, "analytical_uncertainty_settings.csv")))
  unlink(dir, recursive = TRUE)
})
check("user workflows generate a standalone report and raw audit", {
  dir <- tempfile()
  raw <- run_project("raw", "data/raw/samples.csv", dir, calibration_input = "data/raw/calibration.csv",
    iterations = 100, metadata = list(title = "Raw study test"))
  stopifnot(file.exists(file.path(dir, "report.html")), nrow(raw$study$data) == 192,
    file.exists(file.path(dir, "calibration_input.csv")), file.exists(file.path(dir, "samples_input.csv")))
  unlink(dir, recursive = TRUE)
})
check("decimal-comma raw import keeps distinct units and verifies original file hashes", {
  folder <- tempfile()
  dir.create(folder)
  cal_path <- file.path(folder, "calibração.csv")
  sample_path <- file.path(folder, "amostras.csv")
  collation_pairs <- samples[samples$unit == "U1", ]
  collation_pairs$batch <- ifelse(collation_pairs$product == "R", "C", "B.C")
  collation_pairs$product <- ifelse(collation_pairs$product == "R", "A.B", "A")
  collation_pairs$unit <- "001"
  write.csv2(standards, cal_path, row.names = FALSE, fileEncoding = "UTF-8")
  write.csv2(collation_pairs, sample_path, row.names = FALSE, fileEncoding = "UTF-8")
  result <- run_project("raw", sample_path, file.path(folder, "run"), reference = "A.B", test = "A",
    calibration_input = cal_path, sep = ";", dec = ",", iterations = 100,
    metadata = list(protocol_volume_ml = "80"))
  audit <- result$raw$quantified$audit
  stopifnot(all(audit$unit == "001"),
    isTRUE(all.equal(audit$removed_before_mg[audit$product == "A.B"], c(0, 1, 3))),
    isTRUE(all.equal(audit$removed_before_mg[audit$product == "A"], c(0, 17 / 15, 49 / 15))),
    any(grepl("vessel_volume_ml from the sample file (100 mL)", result$study$warnings, fixed = TRUE)))
  expect_error(quantify_samples(rbind(collation_pairs, collation_pairs[1, ]), cal), "Duplicate measurement")
  read_provenance <- function(name) read.csv(file.path(result$output, name), fileEncoding = "UTF-8")
  provenance <- read_provenance("raw_provenance.csv")
  stopifnot(identical(provenance, read_provenance("input_provenance.csv")),
    identical(provenance$role, c("calibration", "samples")),
    identical(enc2utf8(provenance$filename), c("calibração.csv", "amostras.csv")),
    identical(provenance$md5, unname(tools::md5sum(c(cal_path, sample_path)))),
    all(provenance$md5_source == "Original input file bytes"))
  html <- readLines(file.path(result$output, "report.html"), encoding = "UTF-8")
  stopifnot(any(grepl("calibração.csv", html, fixed = TRUE)),
    any(grepl(provenance$md5[2], html, fixed = TRUE)))
  unlink(folder, recursive = TRUE)
})
check("export does not mix runs or leave incomplete analysis", {
  parent <- tempfile(); dir.create(parent)
  target <- file.path(parent, "existing"); dir.create(target)
  writeLines("preserve", file.path(target, "report.html"))
  expect_error(run_project("profiles", "data/example_profiles.csv", target, iterations = 100), "new or empty")
  stopifnot(identical(readLines(file.path(target, "report.html")), "preserve"),
            identical(list.files(target), "report.html"))
  bad <- file.path(parent, "bad.csv")
  writeLines("product,batch,unit,time_min,wrong\nR,B,U,5,10", bad)
  expect_error(run_project("profiles", bad, file.path(parent, "failed"), iterations = 100), "Required columns")
  stopifnot(!dir.exists(file.path(parent, "failed")),
    !any(grepl("^\\.opendissolution-", list.files(parent, all.files = TRUE))))
  unlink(parent, recursive = TRUE)
})
check("report embeds distinct, accessible diagnostic SVGs without external assets", {
  folder <- tempfile()
  result <- run_project("raw", "data/raw/samples.csv", folder,
    calibration_input = "data/raw/calibration.csv", iterations = 100)
  html <- paste(readLines(file.path(folder, "report.html"), warn = FALSE), collapse = "\n")
  matches <- function(pattern) regmatches(html, gregexpr(pattern, html, perl = TRUE))[[1]]
  stopifnot(length(matches("<svg\\b")) == 4L, length(matches('<svg role="img"')) == 4L,
    grepl("Kinetic diagnostics: Reference", html, fixed = TRUE),
    grepl("Kinetic diagnostics: Test", html, fixed = TRUE),
    grepl("Calibration and residual diagnostics", html, fixed = TRUE),
    grepl("Standard-level calibration diagnostics", html, fixed = TRUE),
    !grepl('src="https://', html, fixed = TRUE))
  ids <- gsub('^id="|"$', "", matches('\\bid="[^"]+"'))
  hrefs <- gsub('^href="#|"$', "", matches('href="#[^"]+"'))
  clips <- gsub('^url\\(#|\\)$', "", matches('url\\(#[^)]+\\)'))
  stopifnot(!anyDuplicated(ids), all(c(hrefs, clips) %in% ids),
            all(c("profiles-title", "kinetics-1-title", "kinetics-2-title", "calibration-title") %in% ids))
  exported <- read.csv(file.path(folder, "kinetics_residuals.csv"))
  stopifnot(max(abs(exported$residual - (exported$observed - exported$fitted))) < 1e-8,
    max(abs(exported$residual - result$study$kinetics$residuals$residual)) < 1e-10)
  unlink(folder, recursive = TRUE)
})
check("diagnostics preserve observations and record partial or total fit failure", {
  data <- read_profiles("data/example_profiles.csv")
  partial <- analyze_profiles(data[data$time_min %in% c(0, 5, 10, 15), ], iterations = 100)
  stopifnot(all(partial$kinetics$metrics$status[partial$kinetics$metrics$model == "first_order"] == "ok"),
            all(partial$kinetics$metrics$status[partial$kinetics$metrics$model == "weibull"] != "ok"))
  image <- tempfile(fileext = ".pdf"); pdf(image)
  before <- par(c("mfrow", "mar", "cex", "mex"))
  plotted <- plot_kinetic_diagnostics(partial, "Reference")
  stopifnot(identical(before, par(c("mfrow", "mar", "cex", "mex"))),
    identical(plotted$observed$time_min, c(5, 10, 15)),
    all(plotted$fits$model == "first_order"),
    max(abs(plotted$fits$residual - (plotted$fits$observed - plotted$fits$fitted))) < 1e-8)
  dev.off(); unlink(image)
  failed <- analyze_profiles(data[data$time_min %in% c(0, 5, 10), ], iterations = 100)
  stopifnot(all(failed$kinetics$metrics$status != "ok"))
  folder <- tempfile(); export_study(failed, folder)
  stopifnot(file.exists(file.path(folder, "report.html")))
  unlink(folder, recursive = TRUE)
})
check("figure failures close their device and untrusted captions remain escaped", {
  before <- dev.cur()
  expect_error(report_figure(function() stop("diagnostic draw failed"), "failed", "Title", "Caption"), "draw failed")
  stopifnot(identical(dev.cur(), before))
  figure <- report_figure(function() { plot(1, 1) }, "caption", "<script>alert(1)</script>", "A < B & C")
  stopifnot(grepl("&lt;script&gt;", figure, fixed = TRUE), !grepl("<script>", figure, fixed = TRUE),
            grepl("A &lt; B &amp; C", figure, fixed = TRUE))
})
check("estimated Weibull plateau recovers known parameters and diagnoses insufficient coverage", {
  t <- c(2, 5, 10, 20, 40, 60, 100, 150)
  summary <- data.frame(product = "A", time_min = t, mean = 74 * (-expm1(-(t / 22)^1.4)))
  ordinary <- fit_kinetics(summary)
  extra <- fit_kinetics(summary, estimate_plateau = TRUE)
  fixed_rows <- extra$metrics$model != "weibull_free"
  free <- subset(extra$parameters, model == "weibull_free")
  stopifnot(identical(extra$metrics[fixed_rows, names(ordinary$metrics)], ordinary$metrics),
    all(extra$metrics$status == "ok"), identical(free$parameter, c("alpha", "beta", "plateau")),
    max(abs(free$estimate - c(22, 1.4, 74))) < 1e-4,
    identical(free$parameter_unit, c("min", "dimensionless", "%")))

  short <- fit_kinetics(summary[1:4, ], estimate_plateau = TRUE)
  stopifnot(grepl("Insufficient time points", short$metrics$status[short$metrics$model == "weibull_free"]))

  t <- seq_len(9)
  rising <- fit_kinetics(data.frame(product = "A", time_min = t, mean = t), estimate_plateau = TRUE)
  diagnostic <- rising$metrics$diagnostic[rising$metrics$model == "weibull_free"]
  stopifnot(grepl("fitting bound", diagnostic), grepl("extrapolated", diagnostic))
})
check("estimated Weibull fits the reduced-plateau batches and is exported only when selected", {
  expected <- c(71.6733, 72.0334, 72.8663)
  for (i in seq_along(expected)) {
    path <- sprintf("data/synthetic/low_plateau-b%02d/profiles.csv", i)
    study <- run_study(path, iterations = 100, estimate_plateau = TRUE)
    metrics <- subset(study$kinetics$metrics, product == "Test")
    plateau <- subset(study$kinetics$parameters, product == "Test" & parameter == "plateau")
    stopifnot(nrow(plateau) == 1L, abs(plateau$estimate - expected[i]) < .05,
      metrics$rmse[metrics$model == "weibull"] > 6,
      metrics$rmse[metrics$model == "weibull_free"] < .07,
      all(is.finite(metrics$aic)), all(metrics$n == 9),
      !any(study$unit_kinetics$metrics$model == "weibull_free"))
  }
  dir <- tempfile()
  study <- run_project("profiles", path, dir, iterations = 100, estimate_plateau = TRUE)$study
  exported <- read.csv(file.path(dir, "kinetics_parameters.csv"))
  residuals <- read.csv(file.path(dir, "kinetics_residuals.csv"))
  html <- readLines(file.path(dir, "report.html"))
  parameters <- subset(exported, parameter == "plateau")
  stopifnot(nrow(parameters) == 2, all(parameters$parameter_unit == "%"),
    sum(residuals$model == "weibull_free") == 18,
    any(grepl("estimates plateau P", html, fixed = TRUE)),
    isTRUE(read.csv(file.path(dir, "analysis_settings.csv"))$estimate_plateau),
    nrow(subset(study$kinetics$residuals, product == "Test" & model == "weibull_free")) == 9)
  unlink(dir, recursive = TRUE)
})
cat(passed, "product test groups passed.\n")
