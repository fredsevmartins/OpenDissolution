protocol_fields <- c(protocol_id = "Protocol identifier", protocol_version = "Protocol version",
  protocol_apparatus = "Apparatus", protocol_medium = "Medium", protocol_ph = "pH",
  protocol_rpm = "Rotation speed (rpm)", protocol_temperature_c = "Temperature (°C)",
  protocol_volume_ml = "Nominal vessel volume (mL)")

app_ui <- function() {
  tags <- shiny::tags
  shiny::fluidPage(
    tags$head(tags$link(rel = "stylesheet", href = "app.css")),
    tags$header(class = "app-header", tags$div(tags$span(class = "eyebrow", "PHARMACEUTICAL ANALYSIS"),
      tags$h1("OpenDissolution"), tags$p("From experimental data to a reproducible report.")),
      tags$span(class = "version", paste("v", readLines("VERSION", warn = FALSE)))),
    tags$main(class = "workspace",
      tags$aside(class = "controls",
        tags$h2("Configure study"),
        shiny::radioButtons("source", "Source", c("Simulated example" = "example", "My files" = "upload")),
        shiny::selectInput("mode", "Input type", c("Corrected percentages" = "profiles", "Analytical signals + calibration" = "raw")),
        shiny::conditionalPanel("input.source == 'upload'",
          shiny::fileInput("samples", "Profiles or samples (CSV)", accept = c(".csv", ".tsv", ".txt")),
          shiny::conditionalPanel("input.mode == 'raw'",
            shiny::fileInput("calibration", "Calibration standards (CSV)", accept = c(".csv", ".tsv", ".txt"))),
          shiny::selectInput("format", "File format", c("Comma / decimal point" = "csv", "Semicolon / decimal comma" = "csv2", "Tab / decimal point" = "tsv"))),
        shiny::selectInput("reference", "Reference product", "Reference"),
        shiny::selectInput("test", "Test product", "Test"),
        shiny::textInput("title", "Study title", "Dissolution study"),
        tags$details(tags$summary("Protocol and experimental conditions"),
          lapply(names(protocol_fields), function(id) shiny::textInput(id, protocol_fields[[id]])),
          shiny::textAreaInput("protocol", "Protocol notes", rows = 3,
            placeholder = "Release type, sampling conditions and other notes.")),
        tags$details(tags$summary("Statistical settings"),
          shiny::numericInput("iterations", "Unit resamples", 1000, min = 100, max = 10000, step = 100),
          shiny::numericInput("seed", "Bootstrap seed", 2026, min = 0, max = 2147483646, step = 1),
          shiny::checkboxInput("estimate_plateau", "Fit an additional Weibull model with an estimated plateau", FALSE)),
        shiny::conditionalPanel("input.mode == 'raw'",
          tags$details(tags$summary("Optional analytical propagation"),
            shiny::checkboxInput("mc", "Run uncertainty simulation", FALSE),
            tags$p(class = "muted", "Use experimentally justified estimates. This simulation is separate from the unit bootstrap."),
            shiny::numericInput("mc_draws", "Draws", 500, min = 100, max = 2000, step = 100),
            shiny::numericInput("mc_seed", "Simulation seed", 2027, min = 0, max = 2147483646, step = 1),
            shiny::numericInput("signal_sd", "Signal SD (AU)", 0, min = 0, step = 0.0001),
            shiny::numericInput("dilution_cv", "Relative dilution uncertainty (%)", 0, min = 0, max = 50, step = 0.1),
            tags$p(class = "muted", "Applies to diluted measurements. Direct measurements keep a dilution factor of 1."),
            shiny::numericInput("volume_cv", "Relative vessel volume uncertainty (%)", 0, min = 0, max = 50, step = 0.1),
            shiny::numericInput("dose_cv", "Relative dose uncertainty (%)", 0, min = 0, max = 50, step = 0.1),
            shiny::numericInput("withdrawal_cv", "Relative withdrawal uncertainty (%)", 0, min = 0, max = 50, step = 0.1))),
        shiny::actionButton("analyze", "Run analysis", class = "btn-primary run-button"),
        tags$p(class = "muted", "UTF-8 CSV, up to 25 MB. One row per unit and time point. Files are processed in this local session.")),
      tags$section(class = "results",
        shiny::uiOutput("status"),
        shiny::uiOutput("downloads"),
        shiny::tabsetPanel(id = "tabs",
          shiny::tabPanel("Profiles", shiny::plotOutput("profiles", height = "430px"), shiny::tableOutput("summary")),
          shiny::tabPanel("Comparison", shiny::tableOutput("factors"), tags$h3("Time points and variability"),
            shiny::tableOutput("times"), shiny::uiOutput("cv_violations"),
            tags$h3("Unit bootstrap"), shiny::tableOutput("bootstrap")),
          shiny::tabPanel("Kinetics", tags$h3("Fits to mean profiles"), shiny::tableOutput("kinetics"),
            shiny::tableOutput("kinetic_parameters"),
            shiny::selectInput("kinetic_product", "Product for diagnostic plots", choices = NULL),
            shiny::plotOutput("kinetic_plot", height = "650px"),
            tags$p(class = "muted", "Points are observed means; lines connect fitted values at observed times. Residuals are observed minus fitted. Failed models are not drawn; inspect their recorded status above."),
            tags$h3("Parameters by unit"), shiny::tableOutput("unit_summary"),
            tags$p(class = "muted", "Individual fits use a plateau of 100%. Parameter mean intervals bootstrap the fitted units.")),
          shiny::tabPanel("Quantification", shiny::tableOutput("calibration_metrics"),
            shiny::plotOutput("calibration_plot", height = "330px"),
            tags$p(class = "muted", "Linear regression with a free intercept. Check the range and residuals; R² does not validate the method."),
            shiny::tableOutput("raw_audit")),
          shiny::tabPanel("Analytical uncertainty", shiny::tableOutput("mc_summary"), shiny::tableOutput("mc_rejections"),
            tags$p(class = "muted", "Normal calibration/signal errors; lognormal preparation/volume/dose factors. Does not combine unit resampling. Rejections are counted; time zero is excluded only as an initial condition without withdrawal.")),
          shiny::tabPanel("Audit", shiny::tableOutput("provenance"), shiny::verbatimTextOutput("warnings"),
            tags$h3("Expected format"), tags$pre("product,batch,unit,time_min,percent"),
            tags$p("Raw mode: include signal, dilution_factor, sample_volume_ml, vessel_volume_ml, dose_mg, and sampling_mode=replacement; omit percent. Standards: concentration_mg_ml,signal."))))),
    tags$footer("Exploratory use. Does not establish equivalence, regulatory acceptance, or analytical validation."),
    lang = "en")
}

app_server <- function(input, output, session) {
  work <- tempfile(pattern = "opendissolution-session-")
  dir.create(work)
  session$onSessionEnded(function() unlink(work, recursive = TRUE))
  result <- shiny::reactiveVal(NULL)
  error <- shiny::reactiveVal("")
  signature <- shiny::reactiveVal(NULL)
  remove_results <- function(value) {
    if (!is.null(value)) unlink(value$output, recursive = TRUE)
  }
  check_upload <- function(file, description) {
    if (is.null(file) || length(file$datapath) != 1L || is.na(file$datapath) || !nzchar(file$datapath)) {
      stop("Upload the ", description, " CSV file.")
    }
    if (!file.exists(file$datapath)) stop("The uploaded ", description, " file is no longer available. Upload it again.")
  }
  settings <- shiny::reactive({
    ids <- c("source", "mode", "reference", "test", "title", "protocol", "iterations", "seed",
      "format", "mc", "mc_draws", "mc_seed", "signal_sd", "dilution_cv", "volume_cv", "dose_cv", "withdrawal_cv",
      "samples", "calibration", "estimate_plateau", names(protocol_fields))
    setNames(lapply(ids, function(id) input[[id]]), ids)
  })
  paths <- shiny::reactive({
    if (identical(input$source, "example")) {
      list(input = if (input$mode == "raw") "data/raw/samples.csv" else "data/example_profiles.csv",
        calibration = "data/raw/calibration.csv", sep = ",", dec = ".")
    } else {
      shiny::req(input$samples)
      format <- if (is.null(input$format)) "csv" else input$format
      list(input = input$samples$datapath, calibration = if (!is.null(input$calibration)) input$calibration$datapath else NULL,
        sep = switch(format, csv = ",", csv2 = ";", tsv = "\t"), dec = if (format == "csv2") "," else ".")
    }
  })
  shiny::observeEvent(list(input$source, input$mode, input$samples, input$format), {
    tryCatch({
      p <- paths()
      if (!file.exists(p$input)) return(NULL)
      d <- read_study_table(p$input, p$sep, p$dec)
      products <- unique(d$product)
      if (length(products)) {
        r <- if (input$reference %in% products) input$reference else products[1]
        t <- if (input$test %in% products) input$test else tail(products, 1)
        shiny::updateSelectInput(session, "reference", choices = products, selected = r)
        shiny::updateSelectInput(session, "test", choices = products, selected = t)
      }
    }, error = function(e) NULL)
  }, ignoreNULL = FALSE)
  shiny::observeEvent(settings(), {
    if (!is.null(signature()) && !identical(signature(), settings())) {
      remove_results(result())
      signature(NULL)
    }
  })
  shiny::observeEvent(input$analyze, {
    error("")
    remove_results(result())
    result(NULL)
    signature(settings())
    tryCatch({
      if (identical(input$source, "upload")) {
        check_upload(input$samples, if (input$mode == "raw") "sample signals" else "dissolution profiles")
        if (input$mode == "raw") check_upload(input$calibration, "calibration standards")
      }
      p <- paths()
      shiny::req(p$input)
      if (input$mode == "raw" && is.null(p$calibration)) stop("Upload the calibration table.")
      if (input$iterations < 100 || input$iterations > 10000 ||
          input$iterations != as.integer(input$iterations)) stop("Use 100 to 10,000 integer resamples.")
      if (!is.finite(input$seed) || input$seed < 0 || input$seed > 2147483646 ||
          input$seed != as.integer(input$seed)) stop("Seed must be an integer between 0 and 2147483646.")
      uncertainty <- if (input$mode == "raw" && isTRUE(input$mc)) list(draws = input$mc_draws, seed = input$mc_seed,
        signal_sd = input$signal_sd, dilution_cv = input$dilution_cv / 100,
        volume_cv = input$volume_cv / 100, dose_cv = input$dose_cv / 100,
        withdrawal_cv = input$withdrawal_cv / 100) else NULL
      if (!is.null(uncertainty) && (input$mc_draws > 2000 || input$mc_draws < 100)) stop("Use 100 to 2,000 analytical draws.")
      if (!is.null(uncertainty) && (!is.finite(input$mc_seed) || input$mc_seed < 0 ||
          input$mc_seed > 2147483646 || input$mc_seed != as.integer(input$mc_seed))) stop("Invalid simulation seed.")
      metadata <- list(title = input$title, protocol = input$protocol,
        origin = if (input$source == "example") "Entirely simulated data" else "User-supplied data",
        filename = if (input$source == "example") basename(p$input) else input$samples$name)
      fields <- setNames(lapply(names(protocol_fields), function(id) {
        value <- input[[id]]
        if (is.null(value)) "" else trimws(value)
      }), names(protocol_fields))
      metadata <- c(metadata, Filter(nzchar, fields))
      if (!is.null(metadata$protocol_volume_ml)) {
        volume <- suppressWarnings(as.numeric(metadata$protocol_volume_ml))
        if (!is.finite(volume) || volume <= 0) stop("Enter a positive nominal vessel volume in mL.")
      }
      input_names <- if (identical(input$source, "upload")) {
        if (input$mode == "raw") c(samples = input$samples$name, calibration = input$calibration$name)
        else c(profiles = input$samples$name)
      }
      stages <- c(reading = "Reading input files",
        if (input$mode == "raw") c(calibration = "Fitting calibration", quantification = "Quantifying samples"),
        bootstrap = "Resampling units", kinetics = "Fitting kinetic models",
        if (!is.null(uncertainty)) c(uncertainty = "Simulating analytical uncertainty"),
        export = "Exporting results")
      value <- shiny::withProgress(message = "Analyzing study", value = 0, {
        run_project(input$mode, p$input, tempfile(tmpdir = work), input$reference, input$test,
          p$calibration, input$iterations, input$seed, metadata = metadata,
          sep = p$sep, dec = p$dec, uncertainty = uncertainty, input_names = input_names,
          estimate_plateau = isTRUE(input$estimate_plateau),
          progress = function(stage) shiny::setProgress(
            value = (match(stage, names(stages)) - 1) / length(stages), detail = stages[[stage]]))
      })
      result(value)
    }, error = function(e) {
      message <- conditionMessage(e)
      error(if (nzchar(message)) message else "Analysis could not start. Check the required inputs and try again.")
    })
  })
  shiny::observeEvent(result(), {
    value <- result()
    products <- unique(value$study$data$product)
    selected <- if (length(input$kinetic_product) == 1L && input$kinetic_product %in% products) input$kinetic_product else value$study$comparison$reference
    shiny::updateSelectInput(session, "kinetic_product", choices = products, selected = selected)
  })
  current <- shiny::reactive({
    shiny::req(result())
    shiny::validate(shiny::need(identical(signature(), settings()), "Inputs changed: run the analysis again."))
    shiny::req(dir.exists(result()$output))
    result()
  })
  output$status <- shiny::renderUI({
    tags <- shiny::tags
    if (nzchar(error())) return(tags$div(class = "notice error", role = "alert", error()))
    if (is.null(result())) return(tags$div(class = "notice", "Configure the study and click Run analysis. The example uses entirely simulated data."))
    if (!identical(signature(), settings())) return(tags$div(class = "notice", "Inputs changed. Run again to update results and exports."))
    cmp <- current()$study$comparison
    tags$div(class = "notice",
      tags$strong(if (cmp$eligible) "Implemented checks met." else "Implemented checks not met."),
      if (!cmp$eligible) tags$p(paste(cmp$reasons, collapse = " ")),
      if (nzchar(cmp$unavailable_reason)) tags$p("f₁ and f₂ unavailable.") else if (!cmp$eligible)
        tags$p("The available factors are exploratory."),
      tags$p(current()$study$metadata$origin))
  })
  output$downloads <- shiny::renderUI({
    shiny::req(current())
    shiny::div(class = "downloads", shiny::downloadButton("report", "HTML report"),
      shiny::downloadButton("bundle", "Complete results (.zip)"))
  })
  output$profiles <- shiny::renderPlot({ r <- current(); plot_profiles(r$study$data, r$study$summary) })
  output$summary <- shiny::renderTable(display_table(current()$study$summary))
  output$factors <- shiny::renderTable({
    cmp <- current()$study$comparison
    display_table(data.frame(f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]),
      factors_available = is.finite(cmp$factors[["f2"]]), checks = cmp$eligible))
  }, digits = 3)
  output$times <- shiny::renderTable(display_table(current()$study$comparison$selection))
  output$cv_violations <- shiny::renderUI({
    if (nrow(comparison_cv_violations(current()$study$comparison))) {
      shiny::tagList(shiny::tags$h3("CV violations at selected times"), shiny::tableOutput("cv_details"))
    }
  })
  output$cv_details <- shiny::renderTable(display_table(comparison_cv_violations(current()$study$comparison)))
  output$bootstrap <- shiny::renderTable(display_table(current()$study$bootstrap$summary))
  output$kinetics <- shiny::renderTable(display_table(current()$study$kinetics$metrics, 4))
  output$kinetic_parameters <- shiny::renderTable(display_table(current()$study$kinetics$parameters, 4))
  output$kinetic_plot <- shiny::renderPlot({
    study <- current()$study
    product <- if (length(input$kinetic_product) == 1L && input$kinetic_product %in% unique(study$data$product)) input$kinetic_product else study$comparison$reference
    plot_kinetic_diagnostics(study, product)
  })
  output$unit_summary <- shiny::renderTable(display_table(current()$study$unit_kinetics$summary, 4))
  output$calibration_metrics <- shiny::renderTable({ shiny::req(current()$raw); display_table(current()$raw$calibration$metrics, 6) })
  output$calibration_plot <- shiny::renderPlot({
    shiny::req(current()$raw)
    plot_calibration_diagnostics(current()$raw$calibration)
  })
  output$raw_audit <- shiny::renderTable({ shiny::req(current()$raw); display_table(head(current()$raw$quantified$audit, 16), 5) })
  output$mc_summary <- shiny::renderTable({ shiny::req(current()$study$analytical_uncertainty); display_table(current()$study$analytical_uncertainty$summary) })
  output$mc_rejections <- shiny::renderTable({
    uncertainty <- current()$study$analytical_uncertainty
    shiny::req(uncertainty, nrow(uncertainty$rejected_reasons) > 0)
    setNames(uncertainty$rejected_reasons, c("Rejection cause", "Draws"))
  }, digits = 0)
  output$provenance <- shiny::renderTable(display_table(current()$study$provenance))
  output$warnings <- shiny::renderText({
    w <- current()$study$warnings
    if (length(w)) paste(w, collapse = "\n") else "No data warnings recorded."
  })
  output$report <- shiny::downloadHandler(filename = function() "dissolution-report.html",
    content = function(file) file.copy(file.path(current()$output, "report.html"), file))
  output$bundle <- shiny::downloadHandler(filename = function() "dissolution-results.zip", content = function(file) {
    path <- current()$output
    zip::zipr(file, files = list.files(path, recursive = TRUE), root = path)
  })
}

create_app <- function() {
  options(shiny.maxRequestSize = 25 * 1024^2)
  shiny::shinyApp(ui = app_ui(), server = app_server)
}
