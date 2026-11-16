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
        shiny::textAreaInput("protocol", "Protocol and experimental conditions", rows = 3,
          placeholder = "Product, release type, apparatus, medium/pH, rotation speed, temperature, volumes, and protocol identifier."),
        tags$details(tags$summary("Statistical settings"),
          shiny::numericInput("iterations", "Unit resamples", 1000, min = 100, max = 10000, step = 100),
          shiny::numericInput("seed", "Bootstrap seed", 2026, min = 0, max = 2147483646, step = 1)),
        shiny::conditionalPanel("input.mode == 'raw'",
          tags$details(tags$summary("Optional analytical propagation"),
            shiny::checkboxInput("mc", "Run uncertainty simulation", FALSE),
            tags$p(class = "muted", "Use experimentally justified estimates. This simulation is separate from the unit bootstrap."),
            shiny::numericInput("mc_draws", "Draws", 500, min = 100, max = 2000, step = 100),
            shiny::numericInput("mc_seed", "Simulation seed", 2027, min = 0, max = 2147483646, step = 1),
            shiny::numericInput("signal_sd", "Signal SD (AU)", 0, min = 0, step = 0.0001),
            shiny::numericInput("dilution_cv", "Relative dilution uncertainty (%)", 0, min = 0, max = 50, step = 0.1),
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
            shiny::tableOutput("times"), tags$h3("Unit bootstrap"), shiny::tableOutput("bootstrap")),
          shiny::tabPanel("Kinetics", tags$h3("Fits to mean profiles"), shiny::tableOutput("kinetics"),
            shiny::selectInput("kinetic_product", "Product for diagnostic plots", choices = NULL),
            shiny::plotOutput("kinetic_plot", height = "650px"),
            tags$p(class = "muted", "Points are observed means; lines connect fitted values at observed times. Residuals are observed minus fitted. Failed models are not drawn; inspect their recorded status above."),
            tags$h3("Parameters by unit"), shiny::tableOutput("unit_summary"),
            tags$p(class = "muted", "Asymptote fixed at 100%. Parameter mean intervals bootstrap the fitted units. Failures are recorded; fits do not prove a release mechanism.")),
          shiny::tabPanel("Quantification", shiny::tableOutput("calibration_metrics"),
            shiny::plotOutput("calibration_plot", height = "330px"),
            tags$p(class = "muted", "Linear regression with a free intercept. Check the range and residuals; R² does not validate the method."),
            shiny::tableOutput("raw_audit")),
          shiny::tabPanel("Analytical uncertainty", shiny::tableOutput("mc_summary"),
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
  check_upload <- function(file, description) {
    if (is.null(file) || length(file$datapath) != 1L || is.na(file$datapath) || !nzchar(file$datapath)) {
      stop("Upload the ", description, " CSV file.")
    }
    if (!file.exists(file$datapath)) stop("The uploaded ", description, " file is no longer available. Upload it again.")
  }
  settings <- shiny::reactive({
    ids <- c("source", "mode", "reference", "test", "title", "protocol", "iterations", "seed",
      "format", "mc", "mc_draws", "mc_seed", "signal_sd", "dilution_cv", "volume_cv", "dose_cv", "withdrawal_cv",
      "samples", "calibration")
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
  shiny::observeEvent(input$analyze, {
    error(""); result(NULL)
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
      value <- shiny::withProgress(message = "Analyzing study", value = 0.2, {
        run_project(input$mode, p$input, tempfile(tmpdir = work), input$reference, input$test,
          p$calibration, input$iterations, input$seed,
          metadata = list(title = input$title, protocol = input$protocol,
            origin = if (input$source == "example") "Entirely simulated data" else "User-supplied data",
            filename = if (input$source == "example") basename(p$input) else input$samples$name),
          sep = p$sep, dec = p$dec, uncertainty = uncertainty)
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
    result()
  })
  output$status <- shiny::renderUI({
    tags <- shiny::tags
    if (nzchar(error())) return(tags$div(class = "notice error", role = "alert", error()))
    if (is.null(result())) return(tags$div(class = "notice", "Configure the study and click Run analysis. The example uses entirely simulated data."))
    if (!identical(signature(), settings())) return(tags$div(class = "notice", "Inputs changed. Run again to update results and exports."))
    cmp <- current()$study$comparison
    tags$div(class = "notice", tags$strong(if (cmp$eligible) "Implemented checks met." else "Exploratory comparison only."),
      tags$p(if (cmp$eligible) "Assess the protocol and experimental conditions before interpreting the result." else paste(cmp$reasons, collapse = " ")),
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
    display_table(data.frame(f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]), checks = cmp$eligible))
  }, digits = 3)
  output$times <- shiny::renderTable(display_table(current()$study$comparison$selection))
  output$bootstrap <- shiny::renderTable(display_table(current()$study$bootstrap$summary))
  output$kinetics <- shiny::renderTable(display_table(current()$study$kinetics$metrics, 4))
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
