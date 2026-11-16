source("R/load.R", encoding = "UTF-8")
args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 2L) stop("Usage: Rscript scripts/run_synthetic_studies.R [data_directory] [new_output_directory]")
data_dir <- if (length(args)) args[1] else "data/synthetic"
destination <- if (length(args) > 1L) args[2] else "outputs/synthetic-studies"

run_collection <- function(data_dir, destination) {
  index <- read.csv(file.path(data_dir, "study_index.csv"), stringsAsFactors = FALSE)
  if (!nrow(index) || any(index$data_type != "synthetic") || anyDuplicated(index$case_id)) stop("A unique synthetic case index is required.")
  truth <- read.csv(file.path(data_dir, "truth_profiles.csv"),
    colClasses = c(case_id = "character", product = "character", batch = "character", unit = "character"))
  nonempty <- function(path) length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0L
  if (file.exists(destination) && (!dir.exists(destination) || nonempty(destination))) stop("Study collection output must be new or empty.")
  dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
  stage <- tempfile(".synthetic-analysis-", tmpdir = dirname(destination)); dir.create(stage)
  on.exit(unlink(stage, recursive = TRUE))
  summaries <- overview <- warning_rows <- list()
  record_warnings <- function(expr, case_id, phase) withCallingHandlers(expr, warning = function(w) {
    warning_rows[[length(warning_rows) + 1L]] <<- data.frame(case_id = case_id, phase = phase, warning = conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  for (i in seq_len(nrow(index))) {
    case <- index[i, ]; id <- case$case_id
    if (!grepl("^[a-z][a-z0-9_-]*$", id)) stop("Invalid case identifier in index.")
    result <- record_warnings(run_project("raw", file.path(data_dir, case$samples_file), file.path(stage, id),
      calibration_input = file.path(data_dir, case$calibration_file), iterations = 1000L, seed = 2026L,
      metadata = list(title = paste("ENTIRELY SYNTHETIC:", id), origin = "Synthetic teaching collection",
        protocol = "Simulated Weibull curves and analytical noise; no laboratory experiment.")), id, "analysis-export")
    observed <- record_warnings(read_profiles(file.path(data_dir, case$profiles_file)), id, "profile-import")
    known <- truth[truth$case_id == id, ]
    known <- known[order(known$product, known$batch, known$unit, known$time_min), ]
    keys <- c("product", "batch", "unit", "time_min")
    same_keys <- function(a, b) isTRUE(all.equal(a[keys], b[keys], check.attributes = FALSE))
    if (!same_keys(observed, result$study$data) || !same_keys(observed, known)) stop("Unaligned profiles or truth in case: ", id)
    reconstruction_error <- max(abs(observed$percent - result$study$data$percent))
    if (reconstruction_error > 1e-9) stop("Raw/profile arithmetic disagreement in case: ", id)
    cmp <- result$study$comparison
    summaries[[id]] <- data.frame(case_id = id, scenario = case$scenario, batch_pair = case$batch_pair,
      data_type = "synthetic", n_reference = cmp$n_reference, n_test = cmp$n_test,
      time_points_used_min = paste(cmp$used_times, collapse = ";"), f1 = unname(cmp$factors["f1"]),
      f2 = unname(cmp$factors["f2"]), implemented_checks = cmp$eligible,
      note = if (cmp$eligible) "Implemented checks met; no scientific or regulatory validation." else paste(cmp$reasons, collapse = " "),
      max_raw_profile_error_pp = reconstruction_error,
      rmse_from_latent_truth_pp = sqrt(mean((observed$percent - known$percent_true)^2)),
      max_error_from_latent_truth_pp = max(abs(observed$percent - known$percent_true)),
      warning_count = length(result$study$warnings))
    if (case$batch_pair == 1L) overview[[case$scenario]] <- list(study = result$study, label = case$label, case_id = id)
    cat("Analyzed synthetic case:", id, "\n")
  }
  summary <- do.call(rbind, unname(summaries))
  write.csv(summary, file.path(stage, "summary.csv"), row.names = FALSE)
  png(file.path(stage, "scenarios.png"), width = 1800, height = 1100, res = 150)
  tryCatch({
    par(mfrow = c(2, 3), mar = c(4.2, 4.4, 3, 1), oma = c(0, 0, 3, 0), cex = .85)
    ymax <- max(c(105, unlist(lapply(overview, function(x) x$study$summary$mean + x$study$summary$sd))), na.rm = TRUE) * 1.03
    for (item in overview) record_warnings(plot_profiles(item$study$data, item$study$summary, item$label, ylim = c(0, ymax)), item$case_id, "overview-plot")
    plot.new()
    text(.03, .95, "Synthetic teaching collection", adj = c(0, 1), font = 2, cex = 1.15)
    text(.03, .80, paste(c("Plots: first batch pair", paste(nrow(index), "paired comparisons"),
      "12 units per product per default case", "Three reference batches reused across scenarios", "Lines: units and means; bars: SD",
      "No laboratory observations", "No experimental validation claim"), collapse = "\n\n"), adj = c(0, 1), cex = .85)
    mtext("OpenDissolution | entirely synthetic dissolution data", outer = TRUE, side = 3, font = 2, cex = 1.2)
  }, finally = dev.off())
  warnings <- if (length(warning_rows)) unique(do.call(rbind, warning_rows)) else
    data.frame(case_id = character(), phase = character(), warning = character())
  write.csv(warnings, file.path(stage, "warnings.csv"), row.names = FALSE)
  links <- vapply(index$case_id, function(id) paste0('<li><a href="', id, '/report.html">', html_escape(id), '</a></li>'), character(1))
  html <- paste0('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
    '<title>Synthetic dissolution study collection</title><style>body{font:16px system-ui;max-width:1200px;margin:2rem auto;padding:1rem;line-height:1.5}img{width:100%}.table-wrap{overflow:auto}table{border-collapse:collapse}td,th{padding:.4rem;border:1px solid #ddd}</style>',
    '<h1>Entirely synthetic dissolution study collection</h1><p>Five teaching scenarios, three batch pairs, and 12 units per product in each default case. Reference observations and calibration standards are reused across scenarios within a batch pair; do not pool these as independent studies.</p>',
    '<p>Profiles include simulated analytical error. Latent curves and generating parameters are preserved separately. This collection does not validate a laboratory method, medicine, or regulatory decision. Bootstrap and kinetic results remain exploratory.</p>',
    '<img src="scenarios.png" alt="Dissolution profiles for five synthetic scenarios, first batch pair">',
    '<h2>Calculated results</h2>', html_table(summary), '<p>Scientific warnings are retained in each study report. Additional import/export/plot warnings are recorded in <a href="warnings.csv">warnings.csv</a>.</p>',
    '<h2>Individual study reports</h2><ul>', paste(links, collapse = ""), '</ul></html>')
  writeLines(html, file.path(stage, "index.html"), useBytes = TRUE)
  if (file.exists(destination) && (!dir.exists(destination) || nonempty(destination))) stop("Collection destination changed; existing files retained.")
  if (dir.exists(destination)) unlink(destination, recursive = TRUE)
  if (!file.rename(stage, destination)) stop("Could not publish synthetic study reports.")
  cat(nrow(warnings), "unique import/export/plot warnings retained in warnings.csv.\n")
  invisible(summary)
}
run_collection(data_dir, destination)
cat("Synthetic reports and comparison summary in", normalizePath(destination), "\n")
