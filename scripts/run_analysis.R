args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 4L) stop("Usage: Rscript scripts/run_analysis.R [input.csv] [output_directory] [reference] [test]")
for (file in c("validation", "analysis", "models", "plotting", "pipeline")) {
  source(file.path("R", paste0(file, ".R")), encoding = "UTF-8")
}
input <- if (length(args) >= 1L) args[1] else "data/example_profiles.csv"
output <- if (length(args) >= 2L) args[2] else "outputs/example"
reference <- if (length(args) >= 3L) args[3] else "Reference"
test <- if (length(args) >= 4L) args[4] else "Test"
study <- run_study(input, reference, test)
write_study(study, output)
cat("Analysis completed in:", normalizePath(output), "\n")
print(study$comparison$factors)
cat(comparison_checks_message(study$comparison), "\n")
if (nzchar(study$comparison$unavailable_reason)) {
  cat("f₁ and f₂ unavailable.", study$comparison$unavailable_reason, "\n")
} else if (!study$comparison$eligible) {
  cat("The available factors are exploratory.\n")
}
cat("The example file contains SIMULATED data. See analysis-notes.txt and README.md.\n")
