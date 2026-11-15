app_ui <- function() {
  tags <- shiny::tags
  shiny::fluidPage(
    tags$head(tags$link(rel = "stylesheet", href = "app.css")),
    tags$header(class = "app-header", tags$div(tags$span(class = "eyebrow", "ANÁLISE FARMACOTÉCNICA"),
      tags$h1("OpenDissolution"), tags$p("Do dado experimental ao relatório reproduzível.")),
      tags$span(class = "version", paste("v", readLines("VERSION", warn = FALSE)))),
    tags$main(class = "workspace",
      tags$aside(class = "controls",
        tags$h2("Configurar estudo"),
        shiny::radioButtons("source", "Origem", c("Exemplo simulado" = "example", "Meus arquivos" = "upload")),
        shiny::selectInput("mode", "Tipo de entrada", c("Porcentagens corrigidas" = "profiles", "Sinais analíticos + calibração" = "raw")),
        shiny::conditionalPanel("input.source == 'upload'",
          shiny::fileInput("samples", "Perfis ou amostras (CSV)", accept = c(".csv", ".tsv", ".txt")),
          shiny::conditionalPanel("input.mode == 'raw'",
            shiny::fileInput("calibration", "Padrões de calibração (CSV)", accept = c(".csv", ".tsv", ".txt"))),
          shiny::selectInput("format", "Formato do arquivo", c("Vírgula / decimal ponto" = "csv", "Ponto e vírgula / decimal vírgula" = "csv2", "Tabulação / decimal ponto" = "tsv"))),
        shiny::selectInput("reference", "Produto de referência", "Referencia"),
        shiny::selectInput("test", "Produto teste", "Teste"),
        shiny::textInput("title", "Título do estudo", "Estudo de dissolução"),
        shiny::textAreaInput("protocol", "Protocolo e condições experimentais", rows = 3,
          placeholder = "Produto, tipo de liberação, aparato, meio/pH, rotação, temperatura, volumes e identificação do protocolo."),
        tags$details(tags$summary("Configurações estatísticas"),
          shiny::numericInput("iterations", "Reamostragens de unidades", 1000, min = 100, max = 10000, step = 100),
          shiny::numericInput("seed", "Semente do bootstrap", 2026, min = 0, max = 2147483646, step = 1)),
        shiny::conditionalPanel("input.mode == 'raw'",
          tags$details(tags$summary("Propagação analítica opcional"),
            shiny::checkboxInput("mc", "Executar simulação de incerteza", FALSE),
            tags$p(class = "muted", "Use estimativas justificadas experimentalmente. A simulação é separada do bootstrap de unidades."),
            shiny::numericInput("mc_draws", "Sorteios", 500, min = 100, max = 2000, step = 100),
            shiny::numericInput("mc_seed", "Semente da simulação", 2027, min = 0, max = 2147483646, step = 1),
            shiny::numericInput("signal_sd", "DP do sinal (UA)", 0, min = 0, step = 0.0001),
            shiny::numericInput("dilution_cv", "Incerteza relativa da diluição (%)", 0, min = 0, max = 50, step = 0.1),
            shiny::numericInput("volume_cv", "Incerteza relativa do vaso (%)", 0, min = 0, max = 50, step = 0.1),
            shiny::numericInput("dose_cv", "Incerteza relativa da dose (%)", 0, min = 0, max = 50, step = 0.1),
            shiny::numericInput("withdrawal_cv", "Incerteza relativa da retirada (%)", 0, min = 0, max = 50, step = 0.1))),
        shiny::actionButton("analyze", "Executar análise", class = "btn-primary run-button"),
        tags$p(class = "muted", "CSV UTF-8, até 25 MB. Uma linha por unidade e tempo. Os arquivos são processados nesta sessão local.")),
      tags$section(class = "results",
        shiny::uiOutput("status"),
        shiny::uiOutput("downloads"),
        shiny::tabsetPanel(id = "tabs",
          shiny::tabPanel("Perfis", shiny::plotOutput("profiles", height = "430px"), shiny::tableOutput("summary")),
          shiny::tabPanel("Comparação", shiny::tableOutput("factors"), tags$h3("Tempos e variabilidade"),
            shiny::tableOutput("times"), tags$h3("Bootstrap de unidades"), shiny::tableOutput("bootstrap")),
          shiny::tabPanel("Cinética", tags$h3("Ajustes às médias"), shiny::tableOutput("kinetics"),
            tags$h3("Parâmetros por unidade"), shiny::tableOutput("unit_summary"),
            tags$p(class = "muted", "Assíntota fixa em 100%. Intervalos da média dos parâmetros: bootstrap das unidades ajustadas. Falhas ficam registradas; não prova mecanismo de liberação.")),
          shiny::tabPanel("Quantificação", shiny::tableOutput("calibration_metrics"),
            shiny::plotOutput("calibration_plot", height = "330px"),
            tags$p(class = "muted", "Regressão linear com intercepto livre. Confira a faixa e os resíduos; R² não valida o método."),
            shiny::tableOutput("raw_audit")),
          shiny::tabPanel("Incerteza analítica", shiny::tableOutput("mc_summary"),
            tags$p(class = "muted", "Normais para calibração/sinal; lognormais para preparo/volumes/dose. Não combina reamostragem de unidades. Rejeições são contabilizadas; tempo zero é excluído apenas como condição inicial sem retirada.")),
          shiny::tabPanel("Auditoria", shiny::tableOutput("provenance"), shiny::verbatimTextOutput("warnings"),
            tags$h3("Formato esperado"), tags$pre("product,batch,unit,time_min,percent"),
            tags$p("Modo bruto: acrescente signal, dilution_factor, sample_volume_ml, vessel_volume_ml, dose_mg e sampling_mode=replacement; omita percent. Padrões: concentration_mg_ml,signal."))))),
    tags$footer("Uso exploratório. Não estabelece equivalência, aceitação regulatória ou validação analítica."))
}

app_server <- function(input, output, session) {
  work <- tempfile(pattern = "opendissolution-session-")
  dir.create(work)
  session$onSessionEnded(function() unlink(work, recursive = TRUE))
  result <- shiny::reactiveVal(NULL)
  error <- shiny::reactiveVal("")
  signature <- shiny::reactiveVal(NULL)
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
      p <- paths()
      shiny::req(p$input)
      if (input$mode == "raw" && is.null(p$calibration)) stop("Envie a tabela de calibração.")
      if (input$iterations < 100 || input$iterations > 10000 ||
          input$iterations != as.integer(input$iterations)) stop("Use de 100 a 10.000 reamostragens inteiras.")
      if (!is.finite(input$seed) || input$seed < 0 || input$seed > 2147483646 ||
          input$seed != as.integer(input$seed)) stop("Semente deve ser um inteiro entre 0 e 2147483646.")
      uncertainty <- if (input$mode == "raw" && isTRUE(input$mc)) list(draws = input$mc_draws, seed = input$mc_seed,
        signal_sd = input$signal_sd, dilution_cv = input$dilution_cv / 100,
        volume_cv = input$volume_cv / 100, dose_cv = input$dose_cv / 100,
        withdrawal_cv = input$withdrawal_cv / 100) else NULL
      if (!is.null(uncertainty) && (input$mc_draws > 2000 || input$mc_draws < 100)) stop("Use de 100 a 2.000 sorteios analíticos.")
      if (!is.null(uncertainty) && (!is.finite(input$mc_seed) || input$mc_seed < 0 ||
          input$mc_seed > 2147483646 || input$mc_seed != as.integer(input$mc_seed))) stop("Semente da simulação inválida.")
      value <- shiny::withProgress(message = "Analisando estudo", value = 0.2, {
        run_project(input$mode, p$input, tempfile(tmpdir = work), input$reference, input$test,
          p$calibration, input$iterations, input$seed,
          metadata = list(title = input$title, protocol = input$protocol,
            origin = if (input$source == "example") "Dados inteiramente simulados" else "Dados enviados pelo usuário",
            filename = if (input$source == "example") basename(p$input) else input$samples$name),
          sep = p$sep, dec = p$dec, uncertainty = uncertainty)
      })
      result(value)
    }, error = function(e) error(conditionMessage(e)))
  })
  current <- shiny::reactive({
    shiny::req(result())
    shiny::validate(shiny::need(identical(signature(), settings()), "Entradas alteradas: execute a análise novamente."))
    result()
  })
  output$status <- shiny::renderUI({
    tags <- shiny::tags
    if (nzchar(error())) return(tags$div(class = "notice error", role = "alert", error()))
    if (is.null(result())) return(tags$div(class = "notice", "Configure o estudo e clique em Executar análise. O exemplo usa dados inteiramente simulados."))
    if (!identical(signature(), settings())) return(tags$div(class = "notice", "Entradas alteradas. Execute novamente para atualizar resultados e exportações."))
    cmp <- current()$study$comparison
    tags$div(class = "notice", tags$strong(if (cmp$eligible) "Verificações implementadas atendidas." else "Comparação apenas exploratória."),
      tags$p(if (cmp$eligible) "Avalie o protocolo e as condições experimentais antes de interpretar o resultado." else paste(cmp$reasons, collapse = " ")),
      tags$p(current()$study$metadata$origin))
  })
  output$downloads <- shiny::renderUI({
    shiny::req(current())
    shiny::div(class = "downloads", shiny::downloadButton("report", "Relatório HTML"),
      shiny::downloadButton("bundle", "Resultados completos (.zip)"))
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
  output$unit_summary <- shiny::renderTable(display_table(current()$study$unit_kinetics$summary, 4))
  output$calibration_metrics <- shiny::renderTable({ shiny::req(current()$raw); display_table(current()$raw$calibration$metrics, 6) })
  output$calibration_plot <- shiny::renderPlot({
    shiny::req(current()$raw)
    cal <- current()$raw$calibration
    d <- cal$diagnostics
    old <- par(mfrow = c(1, 2), mar = c(4.5, 4.5, 2, 1)); on.exit(par(old))
    plot(d$concentration_mg_ml, d$signal, pch = 19, col = "#0072B2",
      xlab = "Concentração (mg/mL)", ylab = "Sinal (UA)", main = "Calibração")
    abline(cal$fit, col = "#D55E00", lwd = 2)
    plot(d$concentration_mg_ml, d$residual_signal, pch = 19, col = "#0072B2",
      xlab = "Concentração (mg/mL)", ylab = "Resíduo (UA)", main = "Resíduos")
    abline(h = 0, lty = 2)
  })
  output$raw_audit <- shiny::renderTable({ shiny::req(current()$raw); display_table(head(current()$raw$quantified$audit, 16), 5) })
  output$mc_summary <- shiny::renderTable({ shiny::req(current()$study$analytical_uncertainty); display_table(current()$study$analytical_uncertainty$summary) })
  output$provenance <- shiny::renderTable(display_table(current()$study$provenance))
  output$warnings <- shiny::renderText({
    w <- current()$study$warnings
    if (length(w)) paste(w, collapse = "\n") else "Nenhuma advertência de dados registrada."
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
