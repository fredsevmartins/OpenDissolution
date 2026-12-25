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
  stopifnot(!"weibull_free" %in% current()$study$kinetics$metrics$model)
  session$setInputs(estimate_plateau = TRUE)
  stopifnot(inherits(tryCatch(current(), error = identity), "error"))
  session$setInputs(source = "example", mode = "raw")
  session$setInputs(analyze = 5)
  stopifnot(!is.null(result()), !is.null(current()$raw), !nzchar(error()))
  stopifnot(isTRUE(current()$study$settings$estimate_plateau),
    sum(current()$study$kinetics$metrics$model == "weibull_free") == 2,
    grepl("Parameter unit", output$kinetic_parameters, fixed = TRUE))
})

shiny::testServer(app_server, {
  session$setInputs(source = "upload", mode = "profiles", reference = "Reference", test = "Test",
    title = "Missing upload regression", protocol = "", iterations = 100, seed = 2026,
    format = "csv", mc = FALSE)
  session$setInputs(analyze = 1)
  stopifnot(is.null(result()), identical(error(), "Upload the dissolution profiles CSV file."))
  session$setInputs(mode = "raw", analyze = 2)
  stopifnot(is.null(result()), identical(error(), "Upload the sample signals CSV file."))
  standards <- list(name = "calibração original.csv", datapath = "data/raw/calibration.csv")
  samples <- list(name = "amostras cápsulas.csv", datapath = "data/raw/samples.csv")
  session$setInputs(calibration = standards, analyze = 3)
  stopifnot(is.null(result()), identical(error(), "Upload the sample signals CSV file."))
  session$setInputs(calibration = NULL, samples = samples, analyze = 4)
  stopifnot(is.null(result()), identical(error(), "Upload the calibration standards CSV file."))
  session$setInputs(samples = list(name = "gone.csv", datapath = tempfile()), analyze = 5)
  stopifnot(is.null(result()), grepl("no longer available", error()))
  session$setInputs(samples = samples, calibration = standards, analyze = 6)
  stopifnot(!is.null(result()), !nzchar(error()), file.exists(file.path(current()$output, "report.html")))
  archive <- tempfile(fileext = ".zip")
  zip::zipr(archive, list.files(current()$output, recursive = TRUE), root = current()$output)
  connection <- unz(archive, "raw_provenance.csv", encoding = "UTF-8")
  provenance <- read.csv(connection)
  unlink(archive)
  stopifnot(identical(provenance$role, c("calibration", "samples")),
    identical(enc2utf8(provenance$filename), c(standards$name, samples$name)),
    identical(provenance$md5, unname(tools::md5sum(c(standards$datapath, samples$datapath)))))
  session$setInputs(samples = NULL, analyze = 7)
  stopifnot(is.null(result()), identical(error(), "Upload the sample signals CSV file."))
})
shiny::testServer(app_server, {
  session$setInputs(source = "upload", mode = "profiles", reference = "Reference", test = "Test",
    title = "Comparison interpretation", protocol = "", iterations = 100, seed = 2026,
    format = "csv", mc = FALSE)
  for (i in seq_along(c("slow", "variable"))) {
    scenario <- c("slow", "variable")[i]
    path <- paste0("data/example_", scenario, ".csv")
    session$setInputs(samples = list(name = basename(path), datapath = path), analyze = i)
    stopifnot(!nzchar(error()), grepl(if (i == 1) "Implemented checks met" else "Implemented checks not met",
      output$status$html, fixed = TRUE))
    stopifnot(grepl(if (i == 1) "32.711" else "62.545", output$factors, fixed = TRUE))
    if (i == 2) stopifnot(grepl("48.150", output$cv_details, fixed = TRUE))
  }
})
local({
  session_directory <- NULL
  shiny::testServer(app_server, {
    session_directory <<- work
    session$setInputs(source = "example", mode = "profiles", reference = "Reference", test = "Test",
      title = "Cleanup test", protocol = "Notes & observations", iterations = 100, seed = 2026,
      protocol_id = "  OD-01  ", protocol_medium = "Água <purificada>", protocol_volume_ml = " ",
      mc = FALSE)
    for (i in seq_len(10)) {
      session$setInputs(analyze = i)
      stopifnot(!nzchar(error()), identical(list.files(work, full.names = TRUE), current()$output))
    }
    metadata <- read.csv(file.path(current()$output, "study_metadata.csv"), encoding = "UTF-8")
    stopifnot(metadata$value[metadata$field == "protocol_id"] == "OD-01",
      metadata$value[metadata$field == "protocol_medium"] == "Água <purificada>",
      !"protocol_volume_ml" %in% metadata$field,
      any(grepl("Água &lt;purificada&gt;", readLines(file.path(current()$output, "report.html")), fixed = TRUE)))
    session$setInputs(protocol_id = "OD-02")
    stopifnot(!length(list.files(work)), inherits(tryCatch(current(), error = identity), "error"))
    session$setInputs(protocol_id = "  OD-01  ")
    stopifnot(inherits(tryCatch(current(), error = identity), "error"))
    session$setInputs(mode = "raw", protocol_volume_ml = "800", analyze = 11)
    stopifnot(!nzchar(error()), current()$study$metadata$protocol_volume_ml == "800",
      any(grepl("volume", current()$study$warnings, ignore.case = TRUE)),
      all(current()$raw$quantified$audit$vessel_volume_ml == 900))
    session$setInputs(protocol_volume_ml = "-1", analyze = 12)
    stopifnot(is.null(result()), grepl("positive nominal vessel volume", error()),
      !length(list.files(work, all.files = TRUE, no.. = TRUE)))
  })
  stopifnot(!is.null(session_directory), !dir.exists(session_directory))
})
cat("Interface: examples, uploads, missing-file recovery, diagnostics, metadata, session cleanup, and ZIP passed.\n")
