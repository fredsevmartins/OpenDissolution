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
  stopifnot(inherits(error, "error"), grepl(pattern, conditionMessage(error)))
}
expect_warning <- function(expr, pattern) {
  messages <- character()
  value <- withCallingHandlers(expr, warning = function(w) {
    messages <<- c(messages, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  stopifnot(any(grepl(pattern, messages)))
  invisible(value)
}

fixture <- function() {
  d <- expand.grid(time_min = c(0, 5, 10, 20, 30, 45), unit = sprintf("U%02d", 1:12),
                   product = c("Referencia", "Teste"), stringsAsFactors = FALSE)
  d$batch <- "B01"
  d$percent <- c(0, 20, 40, 60, 86, 95)[match(d$time_min, c(0, 5, 10, 20, 30, 45))]
  d
}
d <- fixture()

check("perfis idênticos: f1 = 0, f2 = 100", {
  stopifnot(isTRUE(all.equal(unname(profile_factors(c(20, 50, 80), c(20, 50, 80))), c(0, 100))))
})
check("diferença fixa de dez pontos: referência analítica", {
  f <- profile_factors(c(20, 50, 80), c(30, 60, 90))
  stopifnot(abs(f["f1"] - 20) < 1e-12,
            abs(f["f2"] - 50 * log10(100 / sqrt(101))) < 1e-12)
})
check("fatores rejeitam vetores incompatíveis e referência nula", {
  expect_error(profile_factors(c(10, 20), 10), "inválidos")
  expect_error(profile_factors(c(0, 0), c(1, 2)), "inválidos")
})
check("correção de retiradas usa somente amostras anteriores", {
  # 100 mL no vaso, 10 mL retirados; dose 100 mg.
  stopifnot(isTRUE(all.equal(correct_replacement_sampling(c(0.1, 0.2, 0.3), 10, 100, 100),
                             c(10, 21, 33))))
  stopifnot(identical(correct_replacement_sampling(0.1, 10, 100, 100), 10))
  stopifnot(isTRUE(all.equal(correct_replacement_sampling(c(0.1, 0.2, 0.3), c(5, 10, 15), 100, 100),
                             c(10, 20.5, 32.5))))
  expect_error(correct_replacement_sampling(1:3, c(1, 2), 100, 100), "inválido")
  expect_error(correct_replacement_sampling(1:3, 100, 100, 100), "inválido")
})
check("dados válidos e estatísticas conhecidas", {
  stopifnot(nrow(validate_profiles(d)) == 144)
  s <- summarize_profiles(d)
  stopifnot(nrow(s) == 12, all(s$n == 12), all(s$sd == 0),
            all(is.na(s$cv[s$time_min == 0])))
})
check("validação rejeita ausências, duplicações e tempos incompletos", {
  bad <- d; bad$percent[1] <- NA_real_
  expect_error(validate_profiles(bad), "ausentes")
  expect_error(validate_profiles(rbind(d, d[1, ])), "duplicada")
  expect_error(validate_profiles(d[-1, ]), "grade completa")
  bad <- d; bad$product[1] <- " "
  expect_error(validate_profiles(bad), "vazio")
  bad <- d; bad$time_min[1] <- -1
  expect_error(validate_profiles(bad), "negativos")
  bad <- d; bad$percent <- as.character(bad$percent)
  expect_error(validate_profiles(bad), "numérica")
})
check("validação avisa sem truncar ou suavizar", {
  bad <- d; bad$percent[6] <- 105
  out <- expect_warning(validate_profiles(bad), "acima de 100")
  stopifnot(max(out$percent) == 105)
  bad <- d; bad$percent[3] <- 10
  expect_warning(validate_profiles(bad), "decrescentes")
})
check("seleção de f2 exclui zero e inclui só o primeiro ponto acima de 85%", {
  cmp <- compare_profiles(d, "Referencia", "Teste")
  stopifnot(cmp$eligible, identical(cmp$used_times, c(5, 10, 20, 30)), cmp$factors["f2"] == 100,
            !cmp$selection$used[cmp$selection$time_min == 45])
})
check("corte por 85% considera também o produto teste", {
  bad <- d
  idx <- bad$product == "Teste"
  bad$percent[idx] <- c(0, 30, 60, 90, 95, 99)[match(bad$time_min[idx], c(0, 5, 10, 20, 30, 45))]
  cmp <- compare_profiles(bad, "Referencia", "Teste")
  stopifnot(identical(cmp$used_times, c(5, 10, 20)), cmp$eligible)
})
check("menos unidades ou tempos impede elegibilidade", {
  small <- d[d$unit %in% sprintf("U%02d", 1:6), ]
  cmp <- compare_profiles(small, "Referencia", "Teste")
  stopifnot(!cmp$eligible, any(grepl("12 unidades", cmp$reasons)))
  fast <- d
  fast$percent <- c(0, 90, 92, 95, 98, 99)[match(fast$time_min, c(0, 5, 10, 20, 30, 45))]
  cmp <- compare_profiles(fast, "Referencia", "Teste")
  stopifnot(!cmp$eligible, length(cmp$used_times) == 1,
            any(grepl("três tempos", cmp$reasons)))
})
check("alta variabilidade impede elegibilidade", {
  bad <- d
  bad$percent[bad$unit %in% sprintf("U%02d", 1:6)] <- bad$percent[bad$unit %in% sprintf("U%02d", 1:6)] * 0.5
  cmp <- compare_profiles(bad, "Referencia", "Teste")
  stopifnot(!cmp$eligible, any(grepl("CV", cmp$reasons)))
})
check("referência nula produz fatores ausentes e motivo explícito", {
  zero <- d; zero$percent <- 0
  cmp <- compare_profiles(zero, "Referencia", "Teste")
  stopifnot(!cmp$eligible, all(is.na(cmp$factors)), any(grepl("nula", cmp$reasons)))
})
check("comparação rejeita múltiplos lotes e produtos incorretos", {
  bad <- d; bad$batch[bad$unit == "U01"] <- "B02"
  expect_error(compare_profiles(bad, "Referencia", "Teste"), "um lote")
  expect_error(compare_profiles(d, "Referencia", "Outro"), "dois produtos")
})
check("ordem das linhas não altera comparação ou estatísticas", {
  a <- compare_profiles(d, "Referencia", "Teste")
  b <- compare_profiles(d[rev(seq_len(nrow(d))), ], "Referencia", "Teste")
  stopifnot(identical(a$factors, b$factors), identical(a$used_times, b$used_times))
})
check("bootstrap em unidades idênticas tem intervalo degenerado correto", {
  cmp <- compare_profiles(d, "Referencia", "Teste")
  b <- bootstrap_f2(d, cmp, 100)
  stopifnot(all(b$values$f2 == 100), b$summary$lower_95 == 100, b$summary$upper_95 == 100)
})
check("bootstrap é reproduzível e preserva RNG da sessão", {
  varied <- d
  varied$percent <- varied$percent * (1 - as.integer(sub("U", "", varied$unit)) / 1000)
  cmp <- compare_profiles(varied, "Referencia", "Teste")
  set.seed(42); before <- .Random.seed
  a <- bootstrap_f2(varied, cmp, 100, seed = 7)
  stopifnot(identical(before, .Random.seed))
  b <- bootstrap_f2(varied, cmp, 100, seed = 7)
  stopifnot(identical(a, b), sd(a$values$f2) > 0, all(is.finite(a$values$f2)))
})
check("modelos recuperam parâmetros de uma curva conhecida", {
  times <- c(2, 5, 10, 15, 20, 30, 45, 60)
  # Pequena perturbação evita ajuste numericamente perfeito.
  s <- data.frame(product = "A", time_min = times,
                  mean = 100 * (1 - exp(-0.06 * times)) + c(0.01, -0.01, 0.02, -0.01, 0.01, -0.02, 0.01, 0))
  fit <- fit_kinetics(s)
  stopifnot(all(fit$metrics$status == "ok"), all(fit$metrics$rmse < 0.03),
            abs(fit$parameters$estimate[fit$parameters$parameter == "k"] - 0.06) < 0.0001,
            abs(fit$parameters$estimate[fit$parameters$parameter == "beta"] - 1) < 0.01,
            nrow(fit$residuals) == 16)
})
check("ajustes insuficientes são registrados sem derrubar a análise", {
  fit <- fit_kinetics(data.frame(product = "A", time_min = c(5, 10), mean = c(20, 40)))
  stopifnot(all(fit$metrics$status != "ok"), nrow(fit$parameters) == 0, nrow(fit$residuals) == 0)
})
check("pipeline completo exporta resultados e gráfico", {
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

check("cenários demonstrativos distinguem proximidade, lentidão e variabilidade", {
  examples <- run_examples()
  stopifnot(identical(examples$results$implemented_checks, c(TRUE, TRUE, FALSE)),
            examples$studies$proximos$comparison$factors["f2"] > 50,
            examples$studies$lento$comparison$factors["f2"] < 50,
            any(grepl("CV", examples$studies$variavel$comparison$reasons)))
  for (study in examples$studies) {
    stopifnot(nrow(study$data) == 192, nrow(study$bootstrap$values) == 2000,
              all(study$kinetics$metrics$status == "ok"))
  }
  # A referência é compartilhada; os três testes são lotes distintos.
  refs <- lapply(examples$studies, function(x) x$data[x$data$product == "Referencia", ])
  stopifnot(identical(refs[[1]], refs[[2]]), identical(refs[[1]], refs[[3]]))
})
check("síntese publicada corresponde aos cálculos do exemplo", {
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

check("calibração recupera intercepto e inclinação sem forçar zero", {
  stopifnot(abs(calibration$intercept - 2) < 1e-10, abs(calibration$slope - 3) < 1e-10,
            max(abs(calibration$diagnostics$residual_signal)) < 0.011)
  expect_error(fit_calibration(data.frame(concentration_mg_ml = 1:4, signal = 4:1)), "positiva")
  expect_error(fit_calibration(data.frame(concentration_mg_ml = c(0, 0, 1, 1), signal = 1:4)), "três")
  bad <- standards; bad$signal[1] <- NA_real_
  expect_error(fit_calibration(bad), "ausências")
})
check("sinal → diluição → balanço de massa coincide com cálculo manual", {
  result <- quantify_samples(raw_fixture, calibration)
  # Alíquotas: 0,05; 0,10; 0,15 mg/mL. Vaso: 0,1; 0,2; 0,3.
  # Antes da terceira coleta já foram removidos 1 + 2 = 3 mg.
  stopifnot(max(abs(result$profiles$percent - c(10, 21, 33))) < 1e-10,
    max(abs(result$audit$removed_before_mg - c(0, 1, 3))) < 1e-10,
    max(abs(result$audit$vessel_concentration_mg_ml - c(0.1, 0.2, 0.3))) < 1e-10)
})
check("correção bruta ordena tempos e mantém unidades independentes", {
  second <- raw_fixture; second$unit <- "U02"; second$sample_volume_ml <- 0
  data <- rbind(raw_fixture, second)
  result <- quantify_samples(data[rev(seq_len(nrow(data))), ], calibration)
  stopifnot(max(abs(result$profiles$percent[result$profiles$unit == "U02"] - c(10, 20, 30))) < 1e-10,
    max(abs(result$profiles$percent[result$profiles$unit == "U01"] - c(10, 21, 33))) < 1e-10)
})
check("quantificação rejeita extrapolação e protocolos incompatíveis", {
  bad <- raw_fixture; bad$signal[1] <- 20
  expect_error(quantify_samples(bad, calibration), "fora da faixa")
  bad <- raw_fixture; bad$signal[1] <- 1
  expect_error(quantify_samples(bad, calibration), "fora da faixa")
  bad <- raw_fixture; bad$sampling_mode <- "no_replacement"
  expect_error(quantify_samples(bad, calibration), "Somente reposição")
  bad <- raw_fixture; bad$vessel_volume_ml[1] <- 90
  expect_error(quantify_samples(bad, calibration), "constantes")
  bad <- raw_fixture; bad$dilution_factor[1] <- 0.5
  expect_error(quantify_samples(bad, calibration), "inválidos")
  expect_error(quantify_samples(rbind(raw_fixture, raw_fixture[1, ]), calibration), "duplicada")
})
check("fluxo bruto exporta auditoria e recupera perfis dentro do erro simulado", {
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

cat("\n", passed, " grupos de testes passaram.\n", sep = "")
