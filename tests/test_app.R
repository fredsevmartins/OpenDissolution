source("R/load.R", encoding = "UTF-8")
source("R/presentation.R", encoding = "UTF-8")
source("R/shiny_app.R", encoding = "UTF-8")
stopifnot(requireNamespace("shiny", quietly = TRUE), requireNamespace("zip", quietly = TRUE))
shiny::testServer(app_server, {
  session$setInputs(source = "example", mode = "profiles", reference = "Reference", test = "Test",
    title = "Test study", protocol = "Simulated data", iterations = 100, seed = 2026,
    format = "csv", mc = FALSE, mc_draws = 100, signal_sd = 0, dilution_cv = 0,
    volume_cv = 0, dose_cv = 0, withdrawal_cv = 0)
  session$setInputs(analyze = 1)
  stopifnot(!is.null(result()), !nzchar(error()), file.exists(file.path(result()$output, "report.html")))
  session$setInputs(kinetic_product = "Test")
  stopifnot(current()$study$comparison$test == "Test")
  original <- result()
  session$setInputs(title = "New title")
  stale <- tryCatch(current(), error = identity)
  stopifnot(inherits(stale, "error"))
  session$setInputs(analyze = 2)
  stopifnot(current()$study$metadata$title == "New title")
  session$setInputs(test = "Missing product", analyze = 3)
  stopifnot(is.null(result()), nzchar(error()))
  session$setInputs(source = "upload", mode = "profiles", test = "Test",
    samples = list(name = "my-data.csv", size = file.info("data/example_profiles.csv")$size,
                   type = "text/csv", datapath = "data/example_profiles.csv"))
  session$setInputs(analyze = 4)
  stopifnot(!is.null(result()), current()$study$metadata$filename == "my-data.csv")
  archive <- tempfile(fileext = ".zip")
  zip::zipr(archive, list.files(result()$output, recursive = TRUE), root = result()$output)
  contents <- zip::zip_list(archive)$filename
  stopifnot(all(c("report.html", "validated_input.csv", "analysis_settings.csv") %in% contents))
  unlink(archive)
  session$setInputs(source = "example", mode = "raw")
  session$setInputs(analyze = 5)
  stopifnot(!is.null(result()), !is.null(current()$raw), !nzchar(error()))
})

shiny::testServer(app_server, {
  session$setInputs(source = "upload", mode = "profiles", reference = "Reference", test = "Test",
    title = "Missing upload regression", protocol = "", iterations = 100, seed = 2026,
    format = "csv", mc = FALSE)
  session$setInputs(analyze = 1)
  stopifnot(is.null(result()), identical(error(), "Upload the dissolution profiles CSV file."))
  session$setInputs(mode = "raw", analyze = 2)
  stopifnot(is.null(result()), identical(error(), "Upload the sample signals CSV file."))
  standards <- list(name = "calibration.csv", datapath = "data/raw/calibration.csv")
  samples <- list(name = "samples.csv", datapath = "data/raw/samples.csv")
  session$setInputs(calibration = standards, analyze = 3)
  stopifnot(is.null(result()), identical(error(), "Upload the sample signals CSV file."))
  session$setInputs(calibration = NULL, samples = samples, analyze = 4)
  stopifnot(is.null(result()), identical(error(), "Upload the calibration standards CSV file."))
  session$setInputs(samples = list(name = "gone.csv", datapath = tempfile()), analyze = 5)
  stopifnot(is.null(result()), grepl("no longer available", error()))
  session$setInputs(samples = samples, calibration = standards, analyze = 6)
  stopifnot(!is.null(result()), !nzchar(error()), file.exists(file.path(current()$output, "report.html")))
  session$setInputs(samples = NULL, analyze = 7)
  stopifnot(is.null(result()), identical(error(), "Upload the sample signals CSV file."))
})
cat("Interface: examples, uploads, missing-file recovery, diagnostics, result invalidation, and ZIP passed.\n")
