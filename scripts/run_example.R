# Execute da raiz. Atualiza tabelas/figura demonstrativas versionadas.
for (file in c("validation", "analysis", "models", "plotting", "pipeline", "examples")) {
  source(file.path("R", paste0(file, ".R")), encoding = "UTF-8")
}
example <- run_examples()
for (name in names(example$studies)) {
  write_study(example$studies[[name]], file.path("outputs", "demonstration", name))
}
dir.create("examples/figures", recursive = TRUE, showWarnings = FALSE)
write.csv(example$results, "examples/results.csv", row.names = FALSE, fileEncoding = "UTF-8")
png("examples/figures/profiles.png", width = 1800, height = 700, res = 150)
tryCatch(plot_example_panel(example), finally = dev.off())
print(example$results[c("label", "f1", "f2", "implemented_checks")], row.names = FALSE)
cat("Resultados detalhados em outputs/demonstration/.\n",
    "Para HTML: quarto render examples/demonstration.qmd\n", sep = "")
