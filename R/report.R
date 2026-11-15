html_escape <- function(x) {
  x <- as.character(x)
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub('"', "&quot;", x, fixed = TRUE)
  x
}

html_table <- function(data) {
  if (is.null(data) || !nrow(data)) return("<p>Sem resultados disponíveis.</p>")
  cells <- lapply(data, function(x) {
    missing <- is.na(x)
    if (is.numeric(x)) x <- format(x, digits = 6, trim = TRUE, decimal.mark = ",")
    x[missing] <- "—"
    html_escape(x)
  })
  rows <- vapply(seq_len(nrow(data)), function(i) paste0("<tr>",
    paste0("<td>", vapply(cells, `[`, character(1), i), "</td>", collapse = ""), "</tr>"), character(1))
  paste0('<div class="table"><table><thead><tr>', paste0("<th>", html_escape(names(data)), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table></div>")
}

write_html_report <- function(study, file, raw = NULL) {
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  image <- tempfile(fileext = ".svg")
  on.exit(unlink(image))
  svg(image, width = 9, height = 5)
  tryCatch(plot_profiles(study$data, study$summary), finally = dev.off())
  svg_text <- readLines(image, warn = FALSE)
  svg_text <- paste(svg_text[seq.int(which(grepl("<svg", svg_text, fixed = TRUE))[1], length(svg_text))], collapse = "\n")
  cmp <- study$comparison
  title <- if (!is.null(study$metadata$title) && nzchar(study$metadata$title)) study$metadata$title else "Estudo de dissolução"
  metadata <- data.frame(field = names(study$metadata), value = unlist(study$metadata, use.names = FALSE))
  status <- if (cmp$eligible) "Verificações implementadas atendidas; avaliar o contexto experimental." else
    paste("Fatores apenas exploratórios:", paste(cmp$reasons, collapse = " "))
  sections <- c(
    '<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
    paste0("<title>", html_escape(title), " — OpenDissolution</title>"),
    '<style>body{font:16px/1.65 system-ui,sans-serif;color:#213547;max-width:1100px;margin:40px auto;padding:0 24px}h1,h2{color:#16324f}h2{margin-top:40px;border-bottom:1px solid #ccdce4}table{border-collapse:collapse;width:100%;font-size:.88rem}td,th{padding:9px;text-align:left;border-bottom:1px solid #dbe4e9;white-space:nowrap}th{background:#edf4f7}.table{overflow-x:auto}.note{background:#edf4f7;border-left:4px solid #0072b2;padding:14px}svg{max-width:100%;height:auto}footer{margin-top:40px;font-size:.85rem;color:#567}</style>',
    paste0("<body><h1>", html_escape(title), "</h1><p>OpenDissolution ", study$settings$version,
      " · ", format(Sys.time(), tz = "UTC"), " UTC</p>"),
    '<p class="note">Análise exploratória. Não emite conclusão de equivalência, aceitação regulatória ou validação de método. A origem e as condições do estudo devem ser documentadas abaixo.</p>',
    "<h2>Identificação e protocolo informado</h2>", html_table(metadata),
    "<h2>Comparação dos perfis</h2>", paste0("<p>", html_escape(status), "</p>"),
    html_table(data.frame(reference = cmp$reference, test = cmp$test,
      f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]), n_reference = cmp$n_reference, n_test = cmp$n_test)),
    paste0("<p>Regra: ", html_escape(study$settings$criteria_version), ". Tempos usados (min): ",
      paste(cmp$used_times, collapse = ", "), ".</p>"),
    "<p>A seleção conservadora inclui até o primeiro tempo em que qualquer média supera 85%. Verificam-se 12 unidades por produto, três tempos positivos e CV até 20% no primeiro tempo / 10% nos demais usados. As verificações não cobrem todos os requisitos do protocolo ou da autoridade aplicável.</p>",
    svg_text, "<p>Linhas claras: unidades. Linhas fortes: médias. Barras: ±1 desvio padrão.</p>",
    "<h2>Estatística descritiva e seleção</h2>", html_table(study$summary), html_table(cmp$selection),
    "<h2>Bootstrap de unidades</h2>", html_table(study$bootstrap$summary),
    "<p>Intervalo percentil exploratório de 95%; unidades completas reamostradas independentemente por produto e tempos fixos. Não propaga a incerteza da calibração ou preparo e não corrige a inaplicabilidade do f₂ convencional.</p>",
    "<h2>Cinética das médias</h2>", html_table(study$kinetics$metrics), html_table(study$kinetics$parameters),
    "<p>Primeira ordem e Weibull ajustadas às médias, com assíntota fixa em 100%. RMSE/AIC são diagnósticos exploratórios: a correlação entre tempos e a heterogeneidade entre unidades não estão modeladas nestes ajustes. Compare AIC apenas para as mesmas observações e produto. O platô fixo pode ser inadequado.</p>",
    "<h2>Cinética por unidade</h2>", html_table(study$unit_kinetics$summary),
    "<p>Parâmetros individuais: k em min⁻¹; alpha em minutos; beta adimensional. Os limites lower_mean_95/upper_mean_95 são percentis de bootstrap da média dos parâmetros entre unidades com ajuste bem-sucedido. Não são intervalos de previsão nem incluem incerteza analítica. Se houver falhas, a síntese é condicional às unidades ajustadas; consulte n_failed e os arquivos individuais.</p>")
  if (!is.null(raw)) sections <- c(sections, "<h2>Calibração e quantificação</h2>",
    html_table(raw$calibration$metrics),
    "<p>Regressão linear com intercepto livre, sem ponderação; concentração em mg/mL, volumes em mL, dose em mg. Q = 100 × [V × c + massa retirada anteriormente] / dose. Somente reposição imediata por meio sem fármaco. Extrapolação da faixa é rejeitada. R² não valida o método analítico.</p>")
  if (!is.null(study$analytical_uncertainty)) sections <- c(sections,
    "<h2>Propagação analítica opcional</h2>", html_table(study$analytical_uncertainty$settings),
    html_table(study$analytical_uncertainty$summary),
    "<p>Simulação paramétrica: coeficientes de calibração normais conjuntos pela covariância OLS; sinal normal independente; fatores de preparo, volumes e dose lognormais. Volume e dose são compartilhados entre tempos da mesma unidade. As concentrações dos padrões são consideradas conhecidas. Tempo zero é excluído apenas quando é condição inicial sem fármaco/retirada. Intervalos são condicionais aos sorteios admissíveis, com rejeições contabilizadas; mais de 10% de rejeições interrompem o cálculo. Não reamostra unidades e não é um intervalo combinado de incerteza total. As hipóteses precisam ser justificadas com dados experimentais.</p>")
  sections <- c(sections, "<h2>Advertências</h2>",
    if (length(study$warnings)) paste0("<ul>", paste0("<li>", html_escape(study$warnings), "</li>", collapse = ""), "</ul>") else "<p>Nenhuma advertência de dados registrada.</p>",
    "<h2>Rastreabilidade</h2>", html_table(study$provenance), html_table(as.data.frame(study$settings)),
    "<p>O pacote de resultados inclui dados validados, tabelas, ajustes individuais, resíduos, configurações, metadados e session-info.txt. Hashes identificam arquivos; não comprovam qualidade científica.</p>",
    '<footer>Referências: Moore &amp; Flanner (1996); Costa &amp; Sousa Lobo (2001), DOI 10.1016/S0928-0987(01)00095-1. Consulte docs/methods.md e docs/validation.md no projeto.</footer></body></html>')
  writeLines(enc2utf8(sections), file, useBytes = TRUE)
  invisible(file)
}
