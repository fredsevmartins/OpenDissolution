display_table <- function(data, digits = 3) {
  labels <- c(product = "Produto", batch = "Lote", unit = "Unidade", time_min = "Tempo (min)",
    n = "n", mean = "Média", sd = "DP", cv = "CV (%)", percent = "Dissolvido (%)",
    reference = "Referência", test = "Teste", reference_mean = "Média ref. (%)", test_mean = "Média teste (%)",
    reference_cv = "CV ref. (%)", test_cv = "CV teste (%)", used = "Usado", checks = "Verificações",
    iterations = "Reamostragens", seed = "Semente", lower_95 = "Limite inferior 95%", upper_95 = "Limite superior 95%",
    scope = "Escopo", model = "Modelo", rmse = "RMSE (p.p.)", aic = "AIC", status = "Estado",
    parameter = "Parâmetro", n_fitted = "Ajustados", n_failed = "Falhas", lower_mean_95 = "Média: limite inferior 95%",
    upper_mean_95 = "Média: limite superior 95%", intercept = "Intercepto (UA)", slope = "Inclinação (UA·mL/mg)",
    r_squared = "R²", residual_sd = "DP residual (UA)", concentration_min = "Mínimo (mg/mL)",
    concentration_max = "Máximo (mg/mL)", signal = "Sinal (UA)", dilution_factor = "Diluição",
    sample_volume_ml = "Retirada (mL)", vessel_volume_ml = "Vaso (mL)", dose_mg = "Dose (mg)",
    sampling_mode = "Reposição", aliquot_concentration_mg_ml = "Alíquota (mg/mL)",
    vessel_concentration_mg_ml = "Vaso (mg/mL)", mass_in_vessel_mg = "Massa no vaso (mg)",
    removed_before_mg = "Retirado antes (mg)", cumulative_mass_mg = "Acumulado (mg)",
    draws = "Sorteios", accepted = "Admissíveis", rejected = "Rejeitados", f2_lower_95 = "f₂: limite inferior 95%",
    f2_median = "f₂: mediana", f2_upper_95 = "f₂: limite superior 95%", input = "Arquivo", md5 = "MD5")
  if ("model" %in% names(data)) data$model <- ifelse(data$model == "first_order", "Primeira ordem", "Weibull")
  if ("status" %in% names(data)) data$status[data$status == "ok"] <- "Ajustado"
  if ("parameter" %in% names(data)) data$parameter <- c(k = "k (min⁻¹)", alpha = "α (min)", beta = "β")[data$parameter]
  for (name in names(data)) {
    if (is.logical(data[[name]])) data[[name]] <- ifelse(data[[name]], "Sim", "Não")
    if (is.numeric(data[[name]])) {
      missing <- is.na(data[[name]])
      places <- if (name %in% c("n", "seed", "iterations", "draws", "accepted", "rejected", "n_fitted", "n_failed")) 0 else digits
      data[[name]] <- formatC(data[[name]], format = "f", digits = places, decimal.mark = ",")
      data[[name]][missing] <- "—"
    }
  }
  matched <- names(data) %in% names(labels)
  names(data)[matched] <- unname(labels[names(data)[matched]])
  data
}
