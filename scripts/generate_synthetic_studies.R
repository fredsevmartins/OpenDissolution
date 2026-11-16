source("R/simulation.R", encoding = "UTF-8")
args <- commandArgs(trailingOnly = TRUE)
checking <- length(args) > 0L && args[1] == "--check"
if (checking) args <- args[-1]
if (length(args) > 2L) stop("Usage: Rscript scripts/generate_synthetic_studies.R [--check] [output_directory] [seed]")
target <- if (length(args)) args[1] else "data/synthetic"
seed <- if (length(args) > 1L) suppressWarnings(as.numeric(args[2])) else 20261116L
collection <- synthetic_study_collection(seed = seed)
if (checking) {
  temporary <- tempfile()
  tryCatch({
    write_synthetic_studies(collection, temporary)
    generated <- sort(list.files(temporary, recursive = TRUE, pattern = "\\.csv$"))
    published <- sort(list.files(target, recursive = TRUE, pattern = "\\.csv$"))
    if (!identical(generated, published) || !identical(unname(tools::md5sum(file.path(temporary, generated))),
        unname(tools::md5sum(file.path(target, generated))))) stop("Synthetic CSVs do not reproduce exactly.")
  }, finally = unlink(temporary, recursive = TRUE))
  cat("All 50 synthetic CSV files reproduce byte for byte.\n")
} else {
  write_synthetic_studies(collection, target)
  cat("Synthetic studies written to", normalizePath(target), "\n")
}
cat(nrow(collection$index), "cases;", nrow(collection$truth_profiles), "profile rows; synthetic data only.\n")
