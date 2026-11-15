source("R/load.R", encoding = "UTF-8")
args <- commandArgs(trailingOnly = TRUE)
usage <- paste("Usage:\n Rscript scripts/analyze.R profiles input.csv output reference test [iterations]",
  "\n Rscript scripts/analyze.R raw samples.csv calibration.csv output reference test [iterations]")
if (!length(args) || !args[1] %in% c("profiles", "raw")) stop(usage)
raw <- args[1] == "raw"
minimum <- if (raw) 6L else 5L
if (!length(args) %in% c(minimum, minimum + 1L)) stop(usage)
offset <- as.integer(raw)
result <- run_project(args[1], args[2], args[3 + offset], args[4 + offset], args[5 + offset],
  calibration_input = if (raw) args[3] else NULL,
  iterations = if (length(args) > minimum) as.numeric(args[minimum + 1L]) else 1000L,
  metadata = list(title = "Dissolution study", origin = "User-supplied file"))
cat("Report and results in", normalizePath(result$output), "\n")
