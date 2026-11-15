validate_profiles <- function(data) {
  required <- c("product", "batch", "unit", "time_min", "percent")
  if (!is.data.frame(data) || anyDuplicated(names(data)) || !all(required %in% names(data))) {
    stop("Colunas obrigatórias: ", paste(required, collapse = ", "))
  }
  data <- data[required]
  if (!nrow(data) || anyNA(data)) stop("Dados vazios ou com valores ausentes.")
  for (name in c("product", "batch", "unit")) {
    data[[name]] <- trimws(as.character(data[[name]]))
    if (any(!nzchar(data[[name]]))) stop("Identificador vazio: ", name)
  }
  for (name in c("time_min", "percent")) {
    if (!is.numeric(data[[name]]) || any(!is.finite(data[[name]]))) {
      stop("Coluna deve ser numérica e finita: ", name)
    }
    if (any(data[[name]] < 0)) stop("Valores negativos em ", name)
  }
  if (!any(data$time_min > 0)) stop("Inclua tempos positivos.")
  if (anyDuplicated(data[c("product", "batch", "unit", "time_min")])) {
    stop("Medição duplicada por produto/lote/unidade/tempo.")
  }
  groups <- split(data, interaction(data$product, data$batch, data$unit, drop = TRUE))
  if (length(groups) != nrow(unique(data[c("product", "batch", "unit")]))) {
    stop("Identificadores de unidade ambíguos.")
  }
  expected <- sort(unique(data$time_min))
  if (!all(vapply(groups, function(x) identical(sort(x$time_min), expected), logical(1)))) {
    stop("Cada unidade deve ter a mesma grade completa de tempos.")
  }
  if (any(data$percent > 100)) warning("Há valores acima de 100%; mantidos sem truncamento.")
  decreases <- vapply(groups, function(x) any(diff(x$percent[order(x$time_min)]) < 0), logical(1))
  if (any(decreases)) warning("Há perfis decrescentes; confira correções e medições.")
  data[order(data$product, data$batch, data$unit, data$time_min), , drop = FALSE]
}

read_profiles <- function(path) {
  data <- read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                   colClasses = c(product = "character", batch = "character", unit = "character"))
  validate_profiles(data)
}

correct_replacement_sampling <- function(concentration, sample_volume, vessel_volume, dose) {
  if (!is.numeric(concentration) || !length(concentration) ||
      any(!is.finite(concentration)) || any(concentration < 0)) {
    stop("Concentrações devem ser finitas e não negativas.")
  }
  if (!is.numeric(vessel_volume) || length(vessel_volume) != 1L ||
      !is.finite(vessel_volume) || vessel_volume <= 0 ||
      !is.numeric(dose) || length(dose) != 1L || !is.finite(dose) || dose <= 0) {
    stop("Volume do vaso e dose devem ser escalares positivos.")
  }
  if (!is.numeric(sample_volume) ||
      !(length(sample_volume) %in% c(1L, length(concentration))) ||
      any(!is.finite(sample_volume)) || any(sample_volume < 0) ||
      any(sample_volume >= vessel_volume)) stop("Volume de amostra inválido.")
  sample_volume <- rep(sample_volume, length.out = length(concentration))
  removed <- c(0, head(cumsum(concentration * sample_volume), -1L))
  100 * (concentration * vessel_volume + removed) / dose
}
