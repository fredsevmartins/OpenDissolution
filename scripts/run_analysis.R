args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 4L) stop("Uso: Rscript scripts/run_analysis.R [entrada.csv] [pasta_saida] [referencia] [teste]")
for (file in c("validation", "analysis", "models", "plotting", "pipeline")) {
  source(file.path("R", paste0(file, ".R")), encoding = "UTF-8")
}
input <- if (length(args) >= 1L) args[1] else "data/example_profiles.csv"
output <- if (length(args) >= 2L) args[2] else "outputs/example"
reference <- if (length(args) >= 3L) args[3] else "Referencia"
test <- if (length(args) >= 4L) args[4] else "Teste"
study <- run_study(input, reference, test)
write_study(study, output)
cat("Análise concluída em:", normalizePath(output), "\n")
print(study$comparison$factors)
if (!study$comparison$eligible) cat("Resultado exploratório:", paste(study$comparison$reasons, collapse = " "), "\n")
cat("O arquivo de exemplo contém dados SIMULADOS. Consulte analysis-notes.txt e README.md.\n")
