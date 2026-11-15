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

run_project <- function(mode, input, output, reference = "Referencia", test = "Teste",
    calibration_input = NULL, iterations = 1000L, seed = 2026L, metadata = list(),
    sep = ",", dec = ".", uncertainty = NULL) {
  if (!mode %in% c("profiles", "raw")) stop("Modo deve ser profiles ou raw.")
  raw <- NULL
  if (mode == "profiles") {
    if (!is.null(uncertainty)) stop("Propagação analítica requer modo raw.")
    study <- run_study(input, reference, test, iterations, seed, metadata, sep, dec)
  } else {
    if (is.null(calibration_input)) stop("Informe o arquivo de calibração.")
    raw <- run_raw_study(calibration_input, input, output, reference, test, iterations, seed, metadata, sep, dec,
                         write_analysis = FALSE)
    study <- raw$study
    if (!is.null(uncertainty)) {
      study$analytical_uncertainty <- do.call(propagate_analytical_uncertainty,
        c(list(samples = read_study_table(input, sep, dec), calibration = raw$calibration,
               comparison = study$comparison), uncertainty))
    }
  }
  export_study(study, output, raw)
  list(study = study, raw = raw, output = output)
}
