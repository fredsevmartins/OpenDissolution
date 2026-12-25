export_study <- function(study, output, raw = NULL) {
  write_study(study, output)
  if (!is.null(study$analytical_uncertainty)) {
    u <- study$analytical_uncertainty
    for (name in c("profiles", "replicates", "summary", "settings", "rejected_reasons")) {
      write.csv(u[[name]], file.path(output, paste0("analytical_uncertainty_", name, ".csv")), row.names = FALSE)
    }
  }
  write_html_report(study, file.path(output, "report.html"), raw)
  invisible(study)
}

run_project <- function(mode, input, output, reference = "Reference", test = "Test",
    calibration_input = NULL, iterations = 1000L, seed = 2026L, metadata = list(),
    sep = ",", dec = ".", uncertainty = NULL, input_names = NULL,
    estimate_plateau = FALSE, progress = function(stage) NULL) {
  if (!mode %in% c("profiles", "raw")) stop("Mode must be profiles or raw.")
  # Publish complete results only; never mix a failed run with an old report.
  target <- output
  nonempty <- function(path) length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0L
  if (file.exists(target) && (!dir.exists(target) || nonempty(target))) {
    stop("Output directory already contains files. Choose a new or empty directory.")
  }
  dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
  output <- tempfile(pattern = ".opendissolution-", tmpdir = dirname(target))
  on.exit(unlink(output, recursive = TRUE))
  raw <- NULL
  if (mode == "profiles") {
    if (!is.null(uncertainty)) stop("Analytical propagation requires raw mode.")
    study <- run_study(input, reference, test, iterations, seed, metadata, sep, dec,
      input_names = input_names, estimate_plateau = estimate_plateau, progress = progress)
  } else {
    if (is.null(calibration_input)) stop("Provide the calibration file.")
    raw <- run_raw_study(calibration_input, input, output, reference, test, iterations, seed, metadata, sep, dec,
                         write_analysis = FALSE, input_names = input_names,
                         estimate_plateau = estimate_plateau, progress = progress)
    study <- raw$study
    if (!is.null(uncertainty)) {
      progress("uncertainty")
      study$analytical_uncertainty <- do.call(propagate_analytical_uncertainty,
        c(list(samples = read_study_table(input, sep, dec), calibration = raw$calibration,
               comparison = study$comparison), uncertainty))
    }
  }
  progress("export")
  export_study(study, output, raw)
  if (file.exists(target) && (!dir.exists(target) || nonempty(target))) {
    stop("Destination changed during analysis; existing results were not replaced.")
  }
  if (dir.exists(target)) unlink(target, recursive = TRUE)
  if (!file.rename(output, target)) stop("Could not publish the results directory.")
  list(study = study, raw = raw, output = normalizePath(target))
}
