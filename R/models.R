fit_weibull_plateau <- function(data) {
  peak <- max(data$mean)
  if (peak <= 0) stop("A positive response is needed to estimate a plateau.")

  lower <- c(alpha = 1e-8, beta = 1e-8, plateau = 1e-8)
  upper <- c(alpha = Inf, beta = Inf, plateau = max(200, 2 * peak))
  starts <- unique(c(100, peak * c(1.02, 1.25, 1.75)))
  attempts <- lapply(starts, function(plateau) {
    alpha <- data$time_min[which.min(abs(data$mean / plateau - (1 - exp(-1))))]
    tryCatch(suppressWarnings(nls(mean ~ plateau * (-expm1(-(time_min / alpha)^beta)),
      data = data, start = list(alpha = max(alpha, lower["alpha"]), beta = 1, plateau = plateau),
      algorithm = "port", lower = lower, upper = upper,
      control = nls.control(maxiter = 200, scaleOffset = 1e-12))), error = identity)
  })
  successful <- vapply(attempts, inherits, logical(1), "nls")
  if (!any(successful)) {
    stop("Plateau model did not converge from the tested starts. ", conditionMessage(attempts[[1L]]))
  }
  fits <- attempts[successful]
  fit <- fits[[which.min(vapply(fits, deviance, numeric(1)))]]
  estimates <- coef(fit)
  diagnostics <- character()
  if (any(estimates <= lower * 1.01) || estimates["plateau"] >= upper["plateau"] * 0.999) {
    diagnostics <- c(diagnostics, "Estimate is at or near a fitting bound.")
  }
  if (max(fitted(fit)) < 0.90 * estimates["plateau"]) {
    diagnostics <- c(diagnostics, "Plateau is extrapolated beyond the observed time window.")
  }
  # Relative parameter perturbations put the Jacobian columns on comparable scales.
  jacobian <- sweep(fit$m$gradient(), 2L, estimates, "*")
  singular_values <- svd(jacobian, nu = 0L, nv = 0L)$d
  if (min(singular_values) <= 1e-4 * max(singular_values)) {
    diagnostics <- c(diagnostics, "Poor local identifiability of the kinetic parameters.")
  }
  list(fit = fit, diagnostic = paste(diagnostics, collapse = " "))
}

fit_kinetics <- function(summary, estimate_plateau = FALSE) {
  if (!is.logical(estimate_plateau) || length(estimate_plateau) != 1L || is.na(estimate_plateau)) {
    stop("Specify estimate_plateau as TRUE or FALSE.")
  }
  groups <- split(summary[summary$time_min > 0, ], summary$product[summary$time_min > 0])
  results <- list()
  residual_tables <- list()
  parameters <- list()
  models <- c("first_order", "weibull", if (estimate_plateau) "weibull_free")
  n_parameters <- c(first_order = 1L, weibull = 2L, weibull_free = 3L)
  for (product in names(groups)) {
    d <- groups[[product]]
    for (model in models) {
      label <- paste(product, model, sep = ":")
      attempt <- tryCatch({
        if (length(unique(d$time_min)) <= n_parameters[[model]] + 1L) {
          stop("Insufficient time points for fitting and AIC.")
        }
        if (model == "weibull_free") {
          fit_weibull_plateau(d)
        } else {
          if (model == "first_order") {
            fit <- nls(mean ~ 100 * (1 - exp(-k * time_min)), data = d,
                       start = list(k = 1 / median(d$time_min)), algorithm = "port", lower = c(k = 1e-8))
          } else {
            fit <- nls(mean ~ 100 * (1 - exp(-(time_min / alpha)^beta)), data = d,
                       start = list(alpha = median(d$time_min), beta = 1), algorithm = "port",
                       lower = c(alpha = 1e-8, beta = 1e-8), control = nls.control(maxiter = 200))
          }
          list(fit = fit, diagnostic = "")
        }
      }, error = function(e) list(fit = NULL, error = conditionMessage(e), diagnostic = ""))
      if (is.null(attempt$fit)) {
        results[[label]] <- data.frame(product = product, model = model, n = nrow(d),
          rmse = NA_real_, aic = NA_real_, status = attempt$error)
      } else {
        fit <- attempt$fit
        aic <- AIC(fit)
        if (model == "weibull_free" && !is.finite(aic)) {
          aic <- NA_real_
          attempt$diagnostic <- trimws(paste(attempt$diagnostic, "AIC is unavailable for this fit."))
        }
        results[[label]] <- data.frame(product = product, model = model, n = nrow(d),
          rmse = sqrt(mean(residuals(fit)^2)), aic = aic, status = "ok")
        parameters[[label]] <- data.frame(product = product, model = model,
          parameter = names(coef(fit)), estimate = unname(coef(fit)))
        residual_tables[[label]] <- data.frame(product = product, model = model,
          time_min = d$time_min, observed = d$mean, fitted = fitted(fit), residual = residuals(fit))
      }
      if (estimate_plateau) results[[label]]$diagnostic <- attempt$diagnostic
    }
  }
  parameters <- if (length(parameters)) do.call(rbind, parameters) else
    data.frame(product = character(), model = character(), parameter = character(), estimate = numeric())
  if (estimate_plateau) {
    units <- c(k = "min^-1", alpha = "min", beta = "dimensionless", plateau = "%")
    parameters$parameter_unit <- unname(units[parameters$parameter])
  }
  list(metrics = do.call(rbind, results),
       parameters = parameters,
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
