# Deterministic comparison with externally prepared, prespecified reference values.
verification_metrics <- function(result) {
  rows <- list()
  add <- function(section, data, metrics) {
    for (metric in metrics) {
      n <- nrow(data)
      context <- function(name) if (name %in% names(data)) as.character(data[[name]]) else rep("", n)
      rows[[length(rows) + 1L]] <<- data.frame(section = rep(section, n),
        product = context("product"), batch = context("batch"), unit = context("unit"),
        time_min = context("time_min"), metric = rep(metric, n), value = as.numeric(data[[metric]]),
        stringsAsFactors = FALSE)
    }
  }
  study <- result$study
  cmp <- study$comparison
  add("comparison", data.frame(f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]),
    eligible = as.integer(cmp$eligible), n_reference = cmp$n_reference, n_test = cmp$n_test),
    c("f1", "f2", "eligible", "n_reference", "n_test"))
  add("summary", study$summary, c("n", "mean", "sd", "cv"))
  add("selection", cmp$selection, "used")
  add("profile", study$data, "percent")
  if (!is.null(result$raw)) {
    add("calibration", result$raw$calibration$metrics, names(result$raw$calibration$metrics))
    add("quantification", result$raw$quantified$audit, c("aliquot_concentration_mg_ml",
      "vessel_concentration_mg_ml", "mass_in_vessel_mg", "removed_before_mg", "cumulative_mass_mg", "percent"))
  }
  do.call(rbind, rows)
}

verification_keys <- function(data) {
  keys <- c("section", "product", "batch", "unit", "time_min", "metric")
  if (!all(keys %in% names(data)) || !nrow(data)) stop("Reference/actual table is empty or lacks metric keys.")
  data <- data[keys]
  if (anyNA(data)) stop("Metric keys cannot be missing; use empty context fields.")
  data[] <- lapply(data, as.character)
  if (any(!nzchar(data$section)) || any(!nzchar(data$metric))) stop("Section and metric must be nonempty.")
  timed <- nzchar(data$time_min)
  times <- suppressWarnings(as.numeric(data$time_min[timed]))
  if (any(!is.finite(times)) || any(times < 0)) stop("Metric times must be finite and nonnegative.")
  times[times == 0] <- 0
  data$time_min[timed] <- sprintf("%.17g", times)
  # Length-prefix every field so product identifiers cannot cause delimiter collisions.
  key <- vapply(seq_len(nrow(data)), function(i) {
    values <- unlist(data[i, ], use.names = FALSE)
    paste0(nchar(values, type = "bytes"), ":", values, collapse = "|")
  }, character(1))
  if (anyDuplicated(key)) stop("Duplicate metric keys in reference/actual table.")
  key
}

read_verification_reference <- function(file) {
  data <- read.csv(file, colClasses = "character", na.strings = NULL, check.names = FALSE,
                   fileEncoding = "UTF-8-BOM")
  columns <- c("section", "product", "batch", "unit", "time_min", "metric", "value", "abs_tolerance", "rel_tolerance")
  if (anyDuplicated(names(data)) || !setequal(names(data), columns)) stop("Unexpected reference columns; use the reference template.")
  verification_keys(data)
  for (name in c("value", "abs_tolerance", "rel_tolerance")) {
    text <- data[[name]]
    number <- suppressWarnings(as.numeric(text))
    allowed_na <- name == "value" & text == "NA"
    if (any(!is.finite(number) & !allowed_na) || any(!nzchar(text))) {
      stop("Reference numbers must be finite; only value accepts explicit NA.")
    }
    if (name != "value" && any(number < 0)) stop("Tolerances must be nonnegative.")
    data[[name]] <- number
  }
  data
}

compare_verification <- function(actual, expected) {
  actual_keys <- verification_keys(actual)
  expected_keys <- verification_keys(expected)
  if (!is.numeric(actual$value) || any(is.nan(actual$value)) || any(!is.finite(actual$value) & !is.na(actual$value)) ||
      !is.numeric(expected$value) || any(is.nan(expected$value)) || any(!is.finite(expected$value) & !is.na(expected$value)) ||
      anyNA(expected[c("abs_tolerance", "rel_tolerance")]) ||
      any(!is.finite(as.matrix(expected[c("abs_tolerance", "rel_tolerance")]))) ||
      any(as.matrix(expected[c("abs_tolerance", "rel_tolerance")]) < 0)) stop("Invalid values or tolerances.")
  keys <- union(actual_keys, expected_keys)
  a <- match(keys, actual_keys); e <- match(keys, expected_keys)
  context <- c("section", "product", "batch", "unit", "time_min", "metric")
  out <- actual[a, context, drop = FALSE]
  absent <- is.na(a)
  out[absent, ] <- expected[e[absent], context, drop = FALSE]
  rownames(out) <- NULL
  out$actual <- actual$value[a]; out$expected <- expected$value[e]
  out$abs_tolerance <- expected$abs_tolerance[e]; out$rel_tolerance <- expected$rel_tolerance[e]
  out$absolute_error <- abs(out$actual - out$expected)
  out$allowed_error <- out$abs_tolerance + out$rel_tolerance * abs(out$expected)
  if (any(is.infinite(out$allowed_error))) stop("Combined tolerance overflow; revise reference tolerances.")
  matched <- !is.na(a) & !is.na(e)
  equal_na <- is.na(out$actual) & is.na(out$expected)
  agrees <- equal_na | (!is.na(out$absolute_error) & out$absolute_error <= out$allowed_error)
  out$status <- ifelse(!matched, ifelse(is.na(e), "missing_reference", "unexpected_reference"),
                       ifelse(agrees, "match", "mismatch"))
  out
}

read_verification_case <- function(file) {
  record <- read.dcf(file)
  required <- c("Case-ID", "Data-Type", "Mode", "Input", "Reference-Product", "Test-Product",
    "Expected-Results", "Study-Description", "Reference-Method", "Reference-Author", "Reference-Date",
    "Protocol-ID", "Protocol-Version", "Protocol", "Reference-Evidence")
  if (nrow(record) != 1L || !all(required %in% colnames(record))) stop("Case requires one complete DCF record; see the template.")
  record <- as.list(record[1, ])
  if (any(!nzchar(trimws(unlist(record)))) || any(grepl("^REPLACE", unlist(record)))) stop("Complete all case fields before running verification.")
  if (!record[["Data-Type"]] %in% c("synthetic", "experimental") ||
      !record$Mode %in% c("profiles", "raw")) stop("Invalid data type or mode.")
  date <- record[["Reference-Date"]]
  if (!grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", date) || is.na(as.Date(date, format = "%Y-%m-%d"))) stop("Reference date must use YYYY-MM-DD.")
  paths <- c("Input", "Expected-Results", "Protocol", "Reference-Evidence")
  if (record$Mode == "raw") {
    if (is.null(record$Calibration)) stop("Raw cases require a calibration file.")
    paths <- c(paths, "Calibration")
  }
  files <- setNames(vapply(paths, function(name) {
    path <- record[[name]]
    if (!grepl("^(/|[A-Za-z]:)", path)) path <- file.path(dirname(file), path)
    if (!file.exists(path) || dir.exists(path)) stop("Case file does not exist: ", name)
    normalizePath(path, mustWork = TRUE)
  }, character(1)), paths)
  list(metadata = record, files = c(Manifest = normalizePath(file, mustWork = TRUE), files))
}

run_verification <- function(case, output) {
  spec <- read_verification_case(case)
  expected <- read_verification_reference(spec$files[["Expected-Results"]])
  nonempty <- function(path) length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0L
  if (file.exists(output) && (!dir.exists(output) || nonempty(output))) stop("Verification output must be new or empty.")
  source_files <- c(spec$files, setNames(list.files("R", pattern = "\\.R$", full.names = TRUE),
    paste0("Code-", list.files("R", pattern = "\\.R$"))), Runner = "scripts/validate_study.R",
    Version = "VERSION", Lockfile = "renv.lock")
  before <- unname(tools::md5sum(source_files))
  dir.create(dirname(output), recursive = TRUE, showWarnings = FALSE)
  stage <- tempfile(".verification-", tmpdir = dirname(output))
  dir.create(stage)
  on.exit(unlink(stage, recursive = TRUE))
  dir.create(file.path(stage, "evidence"))
  snapshot <- file.path("evidence", paste0(names(source_files), "-", basename(source_files)))
  if (!all(file.copy(source_files, file.path(stage, snapshot)))) stop("Could not preserve verification evidence.")
  meta <- spec$metadata
  result <- run_project(meta$Mode, spec$files[["Input"]], file.path(stage, "analysis"),
    meta[["Reference-Product"]], meta[["Test-Product"]],
    calibration_input = if (meta$Mode == "raw") spec$files[["Calibration"]] else NULL,
    iterations = 100L, seed = 2026L,
    metadata = list(title = meta[["Case-ID"]], origin = meta[["Data-Type"]],
      protocol = paste(meta[["Protocol-ID"]], meta[["Protocol-Version"]])))
  actual <- verification_metrics(result)
  comparison <- compare_verification(actual, expected)
  passed <- all(comparison$status == "match")
  write.csv(actual, file.path(stage, "actual_metrics.csv"), row.names = FALSE, na = "NA")
  write.csv(comparison, file.path(stage, "comparison.csv"), row.names = FALSE, na = "NA")
  write.csv(data.frame(role = names(source_files), source = unname(source_files), snapshot = snapshot, md5 = before),
    file.path(stage, "provenance.csv"), row.names = FALSE)
  scope <- if (meta[["Data-Type"]] == "synthetic") "Synthetic workflow verification only; experimental validation remains pending." else
    "Numerical comparison for one declared experimental case; scientific suitability and independent review remain required."
  write.csv(data.frame(case_id = meta[["Case-ID"]], data_type = meta[["Data-Type"]],
    protocol_id = meta[["Protocol-ID"]], protocol_version = meta[["Protocol-Version"]],
    numerical_agreement = passed, metrics = nrow(comparison), mismatches = sum(comparison$status != "match"),
    software_version = trimws(readLines("VERSION")), scope = scope),
    file.path(stage, "verification_summary.csv"), row.names = FALSE)
  writeLines(c(paste("Case:", meta[["Case-ID"]]), paste("Numerical agreement:", passed), scope,
    paste("Run time (UTC):", format(Sys.time(), tz = "UTC", usetz = TRUE)),
    "Agreement rule: |actual - expected| <= abs_tolerance + rel_tolerance * |expected|.",
    "Explicit NA agrees only with NA. Missing or unexpected keys fail the complete comparison.",
    "Bootstrap, kinetics, and analytical uncertainty are exported for context but are outside this comparison scope.",
    "MD5 identifies file changes; it is not an authenticity signature. Review the protocol, reference evidence, tolerances, warnings, and deviations before signing off."),
    file.path(stage, "verification-notes.txt"))
  capture.output(sessionInfo(), file = file.path(stage, "session-info.txt"))
  if (!identical(before, unname(tools::md5sum(source_files))) ||
      !identical(before, unname(tools::md5sum(file.path(stage, snapshot))))) stop("Evidence changed during verification; no dossier published.")
  if (file.exists(output) && (!dir.exists(output) || nonempty(output))) stop("Verification destination changed; existing results retained.")
  if (dir.exists(output)) unlink(output, recursive = TRUE)
  if (!file.rename(stage, output)) stop("Could not publish verification dossier.")
  list(passed = passed, comparison = comparison, output = normalizePath(output))
}
