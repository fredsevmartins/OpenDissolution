display_table <- function(data, digits = 3) {
  labels <- c(product = "Product", batch = "Batch", unit = "Unit", time_min = "Time (min)",
    n = "n", mean = "Mean", sd = "SD", cv = "CV (%)", percent = "Dissolved (%)",
    reference = "Reference", test = "Test", reference_mean = "Reference mean (%)", test_mean = "Test mean (%)",
    reference_cv = "Reference CV (%)", test_cv = "Test CV (%)", used = "Used",
    cv_limit = "CV limit (%)", selection_reason = "Selection reason",
    f1 = "f₁", f2 = "f₂", factors_available = "Factors available", checks = "Checks met",
    iterations = "Resamples", seed = "Seed", lower_95 = "Lower 95% bound", upper_95 = "Upper 95% bound",
    scope = "Scope", model = "Model", rmse = "RMSE (p.p.)", aic = "AIC", status = "Status",
    diagnostic = "Diagnostic", parameter = "Parameter", parameter_unit = "Parameter unit", estimate = "Estimate",
    n_fitted = "Fitted", n_failed = "Failures", lower_mean_95 = "Mean: lower 95% bound",
    upper_mean_95 = "Mean: upper 95% bound", intercept = "Intercept (AU)", slope = "Slope (AU·mL/mg)",
    r_squared = "R²", residual_sd = "Residual SD (AU)", concentration_min = "Minimum (mg/mL)",
    concentration_max = "Maximum (mg/mL)", signal = "Signal (AU)", dilution_factor = "Dilution",
    sample_volume_ml = "Withdrawal (mL)", vessel_volume_ml = "Vessel (mL)", dose_mg = "Dose (mg)",
    sampling_mode = "Replacement", aliquot_concentration_mg_ml = "Aliquot (mg/mL)",
    vessel_concentration_mg_ml = "Vessel (mg/mL)", mass_in_vessel_mg = "Mass in vessel (mg)",
    removed_before_mg = "Previously withdrawn (mg)", cumulative_mass_mg = "Cumulative (mg)",
    draws = "Draws", accepted = "Admissible", rejected = "Rejected", f2_lower_95 = "f₂: lower 95% bound",
    f2_median = "f₂: median", f2_upper_95 = "f₂: upper 95% bound",
    role = "Input role", input = "Source path", filename = "Original filename",
    md5 = "MD5", md5_source = "Hash source")
  if ("model" %in% names(data)) {
    model_names <- c(first_order = "First order", weibull = "Weibull", weibull_free = "Weibull (estimated plateau)")
    data$model <- unname(model_names[data$model])
  }
  if ("status" %in% names(data)) data$status[data$status == "ok"] <- "Fitted"
  if ("parameter" %in% names(data)) {
    parameters <- if ("parameter_unit" %in% names(data)) c(k = "k", alpha = "α", beta = "β", plateau = "P") else
      c(k = "k (min⁻¹)", alpha = "α (min)", beta = "β", plateau = "P (%)")
    data$parameter <- unname(parameters[data$parameter])
  }
  for (name in names(data)) {
    if (is.logical(data[[name]])) data[[name]] <- ifelse(data[[name]], "Yes", "No")
    if (is.numeric(data[[name]])) {
      missing <- is.na(data[[name]])
      places <- if (name %in% c("n", "seed", "iterations", "draws", "accepted", "rejected", "n_fitted", "n_failed")) 0 else digits
      data[[name]] <- formatC(data[[name]], format = "f", digits = places, decimal.mark = ".")
      data[[name]][missing] <- "—"
    }
  }
  matched <- names(data) %in% names(labels)
  names(data)[matched] <- unname(labels[names(data)[matched]])
  data
}
