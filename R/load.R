# Source from the project root, from CLI, Shiny, reports or tests.
for (.od_file in c("validation", "analysis", "models", "plotting", "pipeline",
                   "quantification", "examples", "uncertainty", "report", "application")) {
  source(file.path("R", paste0(.od_file, ".R")), encoding = "UTF-8")
}
rm(.od_file)
