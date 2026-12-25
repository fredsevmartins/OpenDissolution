analyze_profiles <- function(data, reference = "Reference", test = "Test", iterations = 1000L,
                             seed = 2026L, metadata = list(), provenance = data.frame(),
                             estimate_plateau = FALSE, progress = function(stage) NULL) {
  if (!is.list(metadata) || (length(metadata) && (is.null(names(metadata)) ||
      any(!nzchar(names(metadata))) || anyDuplicated(names(metadata)) ||
      !all(vapply(metadata, function(x) is.character(x) && length(x) == 1L && !is.na(x), logical(1)))))) {
    stop("Metadata must be a named list of nonmissing scalar strings.")
  }
  warnings <- character()
  result <- withCallingHandlers({
    data <- validate_profiles(data)
    comparison <- compare_profiles(data, reference, test)
    summary <- summarize_profiles(data)
    progress("bootstrap")
    bootstrap <- bootstrap_f2(data, comparison, iterations, seed)
    progress("kinetics")
    list(data = data, summary = summary, comparison = comparison, provenance = provenance,
      bootstrap = bootstrap,
      kinetics = fit_kinetics(summary, estimate_plateau = estimate_plateau),
      unit_kinetics = fit_unit_kinetics(data, iterations, seed), metadata = metadata,
      settings = list(iterations = iterations, seed = seed, criteria_version = "conservative-f2-v1",
        estimate_plateau = estimate_plateau,
        version = if (file.exists("VERSION")) trimws(readLines("VERSION", warn = FALSE)) else "1.1.0"))
  }, warning = function(w) { warnings <<- c(warnings, conditionMessage(w)); invokeRestart("muffleWarning") })
  result$warnings <- unique(warnings)
  result
}

run_study <- function(input, reference = "Reference", test = "Test", iterations = 1000L,
                      seed = 2026L, metadata = list(), sep = ",", dec = ".",
                      input_names = NULL, progress = function(stage) {}, estimate_plateau = FALSE) {
  progress("reading")
  analyze_profiles(read_study_table(input, sep, dec), reference, test, iterations, seed, metadata,
    study_input_provenance(c(profiles = normalizePath(input)), input_names),
    progress = progress, estimate_plateau = estimate_plateau)
}

write_study <- function(study, output) {
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  write_table <- function(data, name) write.csv(data, file.path(output, name), row.names = FALSE,
                                              fileEncoding = "UTF-8", na = "")
  cmp <- study$comparison
  write_table(study$data, "validated_input.csv")
  write_table(study$provenance, "input_provenance.csv")
  write_table(study$summary, "profile_summary.csv")
  write_table(cmp$selection, "comparison_times.csv")
  write_table(data.frame(reference = cmp$reference, test = cmp$test,
    n_reference = cmp$n_reference, n_test = cmp$n_test,
    f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]),
    eligible_for_implemented_checks = cmp$eligible,
    note = comparison_checks_message(cmp),
    factors_available = is.finite(cmp$factors[["f2"]]),
    unavailable_reason = cmp$unavailable_reason), "comparison.csv")
  write_table(study$bootstrap$summary, "bootstrap_summary.csv")
  write_table(study$bootstrap$values, "bootstrap_replicates.csv")
  write_table(study$kinetics$metrics, "kinetics_metrics.csv")
  write_table(study$kinetics$parameters, "kinetics_parameters.csv")
  write_table(study$kinetics$residuals, "kinetics_residuals.csv")
  if (!is.null(study$unit_kinetics)) {
    write_table(study$unit_kinetics$metrics, "unit_kinetics_metrics.csv")
    write_table(study$unit_kinetics$parameters, "unit_kinetics_parameters.csv")
    write_table(study$unit_kinetics$summary, "unit_kinetics_summary.csv")
  }
  if (!is.null(study$settings)) {
    write_table(as.data.frame(study$settings, stringsAsFactors = FALSE), "analysis_settings.csv")
  }
  write_table(data.frame(field = names(study$metadata), value = unlist(study$metadata, use.names = FALSE)), "study_metadata.csv")
  pdf(file.path(output, "profiles.pdf"), width = 9, height = 6)
  tryCatch(plot_profiles(study$data, study$summary), finally = dev.off())
  capture.output(sessionInfo(), file = file.path(output, "session-info.txt"))
  writeLines(c(paste("Analysis at", format(Sys.time(), tz = "UTC"), "UTC"),
    "Educational and exploratory use. See README.md for assumptions and limitations.",
    paste("Time points used (min):", paste(cmp$used_times, collapse = ", ")),
    comparison_checks_message(cmp),
    if (nzchar(cmp$unavailable_reason)) paste("f₂ unavailable.", cmp$unavailable_reason) else
      "Exploratory percentile bootstrap of whole units at fixed time points.", study$warnings),
    file.path(output, "analysis-notes.txt"))
  invisible(study)
}
