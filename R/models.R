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
        if (nrow(d) <= npar + 1L) stop("Insufficient time points for fitting and AIC.")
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

fit_unit_kinetics <- function(data, iterations = 1000L, seed = 2026L) {
  data <- validate_profiles(data)
  keys <- unique(data[c("product", "batch", "unit")])
  metrics <- parameters <- list()
  for (i in seq_len(nrow(keys))) {
    key <- keys[i, ]
    u <- data[data$product == key$product & data$batch == key$batch & data$unit == key$unit, ]
    result <- fit_kinetics(data.frame(product = u$product, time_min = u$time_min, mean = u$percent))
    metrics[[i]] <- cbind(batch = key$batch, unit = key$unit, result$metrics)
    if (nrow(result$parameters)) parameters[[i]] <- cbind(batch = key$batch, unit = key$unit, result$parameters)
  }
  metrics <- do.call(rbind, metrics)
  parameters <- if (length(parameters)) do.call(rbind, parameters) else
    data.frame(batch = character(), unit = character(), product = character(), model = character(),
               parameter = character(), estimate = numeric())
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit(if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv) else
    if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv))
  set.seed(seed)
  summary <- list()
  if (nrow(parameters)) {
    groups <- split(parameters, interaction(parameters$product, parameters$model, parameters$parameter, drop = TRUE))
    for (name in names(groups)) {
      g <- groups[[name]]
      all_units <- metrics[metrics$product == g$product[1] & metrics$model == g$model[1], ]
      ci <- if (nrow(g) >= 2) quantile(replicate(iterations,
        mean(g$estimate[sample.int(nrow(g), nrow(g), replace = TRUE)])), c(.025, .975), names = FALSE) else c(NA, NA)
      summary[[name]] <- data.frame(product = g$product[1], model = g$model[1], parameter = g$parameter[1],
        n_fitted = nrow(g), n_failed = sum(all_units$status != "ok"), mean = mean(g$estimate),
        sd = sd(g$estimate), lower_mean_95 = ci[1], upper_mean_95 = ci[2])
    }
  }
  list(metrics = metrics, parameters = parameters,
    summary = if (length(summary)) do.call(rbind, summary) else data.frame(product = character(),
      model = character(), parameter = character(), n_fitted = integer(), n_failed = integer(),
      mean = numeric(), sd = numeric(), lower_mean_95 = numeric(), upper_mean_95 = numeric()))
}
