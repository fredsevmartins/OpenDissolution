source("R/load.R", encoding = "UTF-8")
args <- commandArgs(trailingOnly = TRUE)
usage <- paste("Uso:\n Rscript scripts/analyze.R profiles entrada.csv saida referencia teste [iteracoes]",
  "\n Rscript scripts/analyze.R raw amostras.csv calibracao.csv saida referencia teste [iteracoes]")
if (!length(args) || !args[1] %in% c("profiles", "raw")) stop(usage)
raw <- args[1] == "raw"
minimum <- if (raw) 6L else 5L
if (!length(args) %in% c(minimum, minimum + 1L)) stop(usage)
offset <- as.integer(raw)
result <- run_project(args[1], args[2], args[3 + offset], args[4 + offset], args[5 + offset],
  calibration_input = if (raw) args[3] else NULL,
  iterations = if (length(args) > minimum) as.numeric(args[minimum + 1L]) else 1000L,
  metadata = list(title = "Estudo de dissolução", origin = "Arquivo informado pelo usuário"))
cat("Relatório e resultados em", normalizePath(result$output), "\n")
