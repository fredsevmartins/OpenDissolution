# Cenários compartilhados pelo script, relatório e testes de integração.
example_scenarios <- function() {
  data.frame(
    scenario = c("proximos", "lento", "variavel"),
    label = c("Perfis próximos", "Liberação mais lenta", "Alta variabilidade"),
    input = file.path("data", c("example_profiles.csv", "example_slow.csv", "example_variable.csv")),
    stringsAsFactors = FALSE)
}

run_examples <- function(iterations = 2000L) {
  scenarios <- example_scenarios()
  studies <- setNames(lapply(scenarios$input, run_study, iterations = iterations), scenarios$scenario)
  results <- do.call(rbind, lapply(seq_len(nrow(scenarios)), function(i) {
    study <- studies[[i]]
    cmp <- study$comparison
    data.frame(scenario = scenarios$scenario[i], label = scenarios$label[i],
      n_reference = cmp$n_reference, n_test = cmp$n_test,
      times_min = paste(cmp$used_times, collapse = ";"),
      f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]),
      lower_95 = study$bootstrap$summary$lower_95, upper_95 = study$bootstrap$summary$upper_95,
      implemented_checks = cmp$eligible,
      note = if (cmp$eligible) "Verificações implementadas atendidas; avaliar contexto." else
        paste(cmp$reasons, collapse = " "))
  }))
  list(scenarios = scenarios, studies = studies, results = results)
}

plot_example_panel <- function(examples) {
  old <- par(mfrow = c(1, 3), mar = c(4.2, 4.2, 3, 1), oma = c(1, 0, 2, 0), cex = 0.85)
  on.exit(par(old))
  ymax <- max(vapply(examples$studies, function(x) {
    max(c(100, x$data$percent, x$summary$mean + x$summary$sd), na.rm = TRUE)
  }, numeric(1)))
  for (i in seq_along(examples$studies)) {
    study <- examples$studies[[i]]
    plot_profiles(study$data, study$summary, examples$scenarios$label[i], ylim = c(0, ymax * 1.05))
  }
  mtext("OpenDissolution | cenários inteiramente simulados", outer = TRUE, side = 3,
        font = 2, col = "#16324f", cex = 1.1)
}
