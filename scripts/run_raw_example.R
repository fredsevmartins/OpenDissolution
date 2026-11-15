for (file in c("validation", "analysis", "models", "plotting", "pipeline", "quantification")) {
  source(file.path("R", paste0(file, ".R")), encoding = "UTF-8")
}
example <- run_raw_example()
print(example$calibration$metrics)
print(example$study$comparison$factors)
cat("Mass balance, calibration, and analysis in outputs/raw-example/.\n")
