run_study <- function(input, reference = "Referencia", test = "Teste", iterations = 1000L) {
  data <- read_profiles(input)
  comparison <- compare_profiles(data, reference, test)
  summary <- summarize_profiles(data)
  list(data = data, summary = summary, comparison = comparison,
       provenance = data.frame(input = normalizePath(input), md5 = unname(tools::md5sum(input))),
       bootstrap = bootstrap_f2(data, comparison, iterations), kinetics = fit_kinetics(summary))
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
    note = if (cmp$eligible) "Condições implementadas atendidas; sem conclusão regulatória." else
      paste("EXPLORATÓRIO:", paste(cmp$reasons, collapse = " "))), "comparison.csv")
  write_table(study$bootstrap$summary, "bootstrap_summary.csv")
  write_table(study$bootstrap$values, "bootstrap_replicates.csv")
  write_table(study$kinetics$metrics, "kinetics_metrics.csv")
  write_table(study$kinetics$parameters, "kinetics_parameters.csv")
  write_table(study$kinetics$residuals, "kinetics_residuals.csv")
  pdf(file.path(output, "profiles.pdf"), width = 9, height = 6)
  tryCatch(plot_profiles(study$data, study$summary), finally = dev.off())
  capture.output(sessionInfo(), file = file.path(output, "session-info.txt"))
  writeLines(c(paste("Análise em", format(Sys.time(), tz = "UTC"), "UTC"),
    "Uso educacional e exploratório. Ver README.md para pressupostos e limitações.",
    paste("Tempos usados (min):", paste(cmp$used_times, collapse = ", ")),
    if (cmp$eligible) "Condições implementadas para f2 atendidas; avaliar contexto experimental." else
      paste("f2 EXPLORATÓRIO:", paste(cmp$reasons, collapse = " ")),
    "Bootstrap percentil exploratório; não estabelece aceitação regulatória."),
    file.path(output, "analysis-notes.txt"))
  invisible(study)
}
