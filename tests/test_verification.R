source("R/load.R", encoding = "UTF-8")
source("R/verification.R", encoding = "UTF-8")
passed <- 0L
check <- function(name, expr) { force(expr); passed <<- passed + 1L; cat("OK:", name, "\n") }
expect_error <- function(expr, pattern) {
  error <- tryCatch({ force(expr); NULL }, error = identity)
  stopifnot(inherits(error, "error"), grepl(pattern, conditionMessage(error), ignore.case = TRUE))
}
actual <- data.frame(section = "example", product = "Reference", batch = "001", unit = "001",
  time_min = "5", metric = "value", value = 10, stringsAsFactors = FALSE)
expected <- transform(actual, abs_tolerance = .01, rel_tolerance = .001)

check("absolute plus reference-relative tolerance, including its boundary", {
  a <- actual; a$value <- 10.019
  stopifnot(compare_verification(a, expected)$status == "match")
  a$value <- 10.021
  stopifnot(compare_verification(a, expected)$status == "mismatch")
  a$value <- 10.5; e <- expected; e$abs_tolerance <- .5; e$rel_tolerance <- 0
  stopifnot(compare_verification(a, e)$status == "match")
})
check("NA matches only explicit NA; zero cannot substitute for undefined CV", {
  a <- actual; a$value <- NA_real_; e <- expected; e$value <- NA_real_
  stopifnot(compare_verification(a, e)$status == "match",
    compare_verification(actual, e)$status == "mismatch",
    compare_verification(a, expected)$status == "mismatch")
})
check("nonfinite actuals and overflowing combined tolerances cannot hide discrepancies", {
  for (value in c(Inf, NaN)) {
    a <- actual; a$value <- value
    expect_error(compare_verification(a, expected), "Invalid")
  }
  e <- expected; e$rel_tolerance <- .Machine$double.xmax
  expect_error(compare_verification(actual, e), "overflow")
})
check("complete coverage rejects missing, extra, duplicate, and empty references", {
  second <- actual; second$metric <- "second"
  stopifnot(identical(compare_verification(rbind(actual, second), expected)$status,
    c("match", "missing_reference")))
  e <- expected; e$metric <- "extra"
  stopifnot(identical(compare_verification(actual, rbind(expected, e))$status,
    c("match", "unexpected_reference")))
  expect_error(compare_verification(actual, rbind(expected, expected)), "Duplicate")
  expect_error(compare_verification(actual, expected[FALSE, ]), "empty")
})
check("key encoding preserves identifiers, resists delimiter collisions, and normalizes times", {
  a <- rbind(actual, actual); a$unit <- c("001", "1")
  e <- transform(a, abs_tolerance = 0, rel_tolerance = 0); e$time_min <- "5.0"
  stopifnot(all(compare_verification(a, e[2:1, ])$status == "match"))
  a$product <- c("a|1:b", "a"); a$batch <- c("c", "b|1:c")
  stopifnot(length(unique(verification_keys(a))) == 2L)
  a <- actual; a$time_min <- "0"; e <- expected; e$time_min <- "-0"
  stopifnot(compare_verification(a, e)$status == "match")
})
check("reference parser rejects malformed numbers, tolerances, headers, and placeholders", {
  file <- tempfile(fileext = ".csv")
  write.csv(expected, file, row.names = FALSE)
  stopifnot(read_verification_reference(file)$unit == "001")
  for (value in c("", "NaN", "Inf", "not a number")) {
    e <- expected; e$value <- value; write.csv(e, file, row.names = FALSE)
    expect_error(read_verification_reference(file), "numbers")
  }
  e <- expected; e$abs_tolerance <- -1; write.csv(e, file, row.names = FALSE)
  expect_error(read_verification_reference(file), "nonnegative")
  write.csv(expected[, -1], file, row.names = FALSE)
  expect_error(read_verification_reference(file), "columns")
  expect_error(read_verification_reference("validation/templates/expected.csv"), "empty")
  expect_error(read_verification_case("validation/templates/case.dcf"), "Complete")
  unlink(file)
})
check("zero roundoff stays zero while resolved positive concentrations are retained", {
  standards <- read_study_table("validation/synthetic/calibration.csv")
  calibration <- fit_calibration(standards)
  samples <- read_study_table("validation/synthetic/samples.csv")
  result <- quantify_samples(samples, calibration)
  stopifnot(all(result$profiles$percent[result$profiles$time_min == 0] == 0),
    all(is.na(summarize_profiles(result$profiles)$cv[summarize_profiles(result$profiles)$time_min == 0])))
  samples$signal[samples$time_min == 0] <- calibration$intercept + calibration$slope * 1e-7
  result <- quantify_samples(samples, calibration)
  stopifnot(all(result$audit$aliquot_concentration_mg_ml[result$audit$time_min == 0] > 9.99e-8))
})
check("both synthetic dossiers agree and preserve input, protocol, reference, and code evidence", {
  for (mode in c("profiles", "raw")) {
    folder <- tempfile()
    result <- run_verification(file.path("validation/synthetic", paste0(mode, ".dcf")), folder)
    summary <- read.csv(file.path(folder, "verification_summary.csv"))
    stopifnot(result$passed, summary$numerical_agreement, summary$data_type == "synthetic",
      summary$metrics == if (mode == "raw") 896L else 169L,
      all(result$comparison$status == "match"), grepl("experimental validation remains pending", summary$scope))
    provenance <- read.csv(file.path(folder, "provenance.csv"))
    stopifnot(all(file.exists(file.path(folder, provenance$snapshot))),
      identical(provenance$md5, unname(tools::md5sum(file.path(folder, provenance$snapshot)))),
      all(c("Manifest", "Protocol", "Reference-Evidence", "Expected-Results", "Code-verification.R", "Lockfile") %in% provenance$role))
    stopifnot(file.exists(file.path(folder, "analysis/report.html")))
    expect_error(run_verification(file.path("validation/synthetic", paste0(mode, ".dcf")), folder), "new or empty")
    unlink(folder, recursive = TRUE)
  }
})
clone_case <- function() {
  folder <- tempfile(); dir.create(folder)
  files <- list.files("validation/synthetic", full.names = TRUE)
  stopifnot(all(file.copy(files, folder)))
  folder
}
check("a tampered reference produces a retained failed dossier", {
  case_dir <- clone_case(); output <- tempfile()
  file <- file.path(case_dir, "expected-profiles.csv")
  e <- read_verification_reference(file); e$value[e$metric == "f2"] <- 0
  write.csv(e, file, row.names = FALSE, na = "NA")
  result <- run_verification(file.path(case_dir, "profiles.dcf"), output)
  stopifnot(!result$passed, sum(result$comparison$status == "mismatch") == 1,
    file.exists(file.path(output, "comparison.csv")),
    !read.csv(file.path(output, "verification_summary.csv"))$numerical_agreement)
  unlink(c(case_dir, output), recursive = TRUE)
})
check("case parsing and analysis failures do not publish partial dossiers", {
  case_dir <- clone_case(); output <- tempfile()
  file <- file.path(case_dir, "profiles.dcf")
  lines <- readLines(file)
  writeLines(sub("Reference-Date:.*", "Reference-Date: 2026-99-99", lines), file)
  expect_error(read_verification_case(file), "date")
  writeLines(lines, file)
  writeLines("invalid,input", file.path(case_dir, "profiles.csv"))
  expect_error(run_verification(file, output), "Required columns")
  stopifnot(!file.exists(output))
  unlink(case_dir, recursive = TRUE)
})
check("CLI returns failure status and retains evidence for numerical disagreement", {
  case_dir <- clone_case(); output <- tempfile()
  file <- file.path(case_dir, "expected-profiles.csv")
  e <- read_verification_reference(file); e$value[e$metric == "f1"] <- 999
  write.csv(e, file, row.names = FALSE, na = "NA")
  rscript <- file.path(R.home("bin"), "Rscript")
  status <- system2(rscript, shQuote(c("scripts/validate_study.R", file.path(case_dir, "profiles.dcf"), output)),
                    stdout = FALSE, stderr = FALSE)
  stopifnot(status == 1L, file.exists(file.path(output, "verification_summary.csv")))
  unlink(c(case_dir, output), recursive = TRUE)
})
cat(passed, "verification test groups passed.\n")
