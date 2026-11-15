fit_kinetics <- function(summary) {
  groups <- split(summary[summary$time_min > 0, ], summary$product[summary$time_min > 0])
  results <- list()
  residual_tables <- list()
  parameters <- list()
  for (product in names(groups)) {
    d <- groups[[product]]
    for (model in c("first_order", "weibull")) {
      label <- paste(product, model, sep = ":")
      attempt <- tryCatch({
        npar <- if (model == "first_order") 1L else 2L
        if (nrow(d) <= npar + 1L) stop("Tempos insuficientes para ajuste e AIC.")
        if (model == "first_order") {
          fit <- nls(mean ~ 100 * (1 - exp(-k * time_min)), data = d,
                     start = list(k = 1 / median(d$time_min)), algorithm = "port", lower = c(k = 1e-8))
        } else {
          fit <- nls(mean ~ 100 * (1 - exp(-(time_min / alpha)^beta)), data = d,
                     start = list(alpha = median(d$time_min), beta = 1), algorithm = "port",
                     lower = c(alpha = 1e-8, beta = 1e-8), control = nls.control(maxiter = 200))
        }
        list(fit = fit, error = "")
      }, error = function(e) list(fit = NULL, error = conditionMessage(e)))
      if (is.null(attempt$fit)) {
        results[[label]] <- data.frame(product = product, model = model, n = nrow(d),
          rmse = NA_real_, aic = NA_real_, status = attempt$error)
      } else {
        fit <- attempt$fit
        results[[label]] <- data.frame(product = product, model = model, n = nrow(d),
          rmse = sqrt(mean(residuals(fit)^2)), aic = AIC(fit), status = "ok")
        parameters[[label]] <- data.frame(product = product, model = model,
          parameter = names(coef(fit)), estimate = unname(coef(fit)))
        residual_tables[[label]] <- data.frame(product = product, model = model,
          time_min = d$time_min, observed = d$mean, fitted = fitted(fit), residual = residuals(fit))
      }
    }
  }
  list(metrics = do.call(rbind, results),
       parameters = if (length(parameters)) do.call(rbind, parameters) else
         data.frame(product = character(), model = character(), parameter = character(), estimate = numeric()),
       residuals = if (length(residual_tables)) do.call(rbind, residual_tables) else
         data.frame(product = character(), model = character(), time_min = numeric(),
                    observed = numeric(), fitted = numeric(), residual = numeric()))
}
