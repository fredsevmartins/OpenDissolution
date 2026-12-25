plot_profiles <- function(data, summary, title = "Dissolution profiles", ylim = NULL) {
  products <- unique(data$product)
  colors <- setNames(rep(c("#0072B2", "#D55E00", "#009E73", "#CC79A7"),
                        length.out = length(products)), products)
  ymax <- max(c(100, data$percent, summary$mean + summary$sd), na.rm = TRUE)
  if (is.null(ylim)) ylim <- c(0, ymax * 1.05)
  plot(NA, xlim = range(c(0, data$time_min)), ylim = ylim,
       xlab = "Time (min)", ylab = "Dissolved (%)", main = title)
  abline(h = c(50, 85, 100), col = "grey85", lty = 3)
  for (product in products) {
    d <- data[data$product == product, ]
    for (unit in unique(d$unit)) {
      u <- d[d$unit == unit, ]
      u <- u[order(u$time_min), ]
      lines(u$time_min, u$percent, col = adjustcolor(colors[product], alpha.f = 0.2))
    }
    s <- summary[summary$product == product, ]
    s <- s[order(s$time_min), ]
    ok <- is.finite(s$sd) & s$sd > 0
    if (any(ok)) arrows(s$time_min[ok], pmax(0, s$mean[ok] - s$sd[ok]),
           s$time_min[ok], s$mean[ok] + s$sd[ok], angle = 90, code = 3, length = 0.04, col = colors[product])
    lines(s$time_min, s$mean, type = "b", pch = 19, lwd = 2, col = colors[product])
  }
  legend("bottomright", legend = products, col = colors[products], lwd = 2, pch = 19, bty = "n")
}

plot_kinetic_diagnostics <- function(study, product) {
  observed <- study$summary[study$summary$product == product & study$summary$time_min > 0, ]
  if (!nrow(observed)) stop("Unknown product for kinetic diagnostics.")
  observed <- observed[order(observed$time_min), ]
  fits <- study$kinetics$residuals
  fits <- fits[fits$product == product, , drop = FALSE]
  old <- par(c("mfrow", "mar", "cex", "mex"))
  on.exit(par(old))
  par(mfrow = c(2, 1), mar = c(4.3, 4.5, 3, 1))
  colors <- c(first_order = "#0072B2", weibull = "#D55E00", weibull_free = "#007A58")
  labels <- c(first_order = "First order", weibull = "Weibull", weibull_free = "Weibull (estimated plateau)")
  models <- intersect(names(colors), unique(fits$model))
  upper <- max(c(100, observed$mean, fits$fitted), na.rm = TRUE)
  plot(observed$time_min, observed$mean, pch = 19, ylim = c(0, upper * 1.05),
       xlab = "Time (min)", ylab = "Dissolved (%)", main = paste("Mean-profile fits:", product))
  for (model in models) {
    d <- fits[fits$model == model, ]
    d <- d[order(d$time_min), ]
    lines(d$time_min, d$fitted, col = colors[model], lty = match(model, names(colors)), lwd = 2)
  }
  legend("bottomright", legend = c("Observed means", unname(labels[models])),
    col = c("black", unname(colors[models])), pch = c(19, rep(NA, length(models))),
    lty = c(NA, match(models, names(colors))), lwd = c(NA, rep(2, length(models))), bty = "n", cex = .85)
  if (!length(models)) {
    mtext("No successful model fits; observations only.", side = 3, line = .3, cex = .8)
    plot.new()
    text(.5, .5, "No residuals available: all model fits failed.")
  } else {
    limit <- max(c(.1, abs(study$kinetics$residuals$residual)), na.rm = TRUE)
    plot(NA, xlim = range(observed$time_min), ylim = c(-limit, limit),
      xlab = "Time (min)", ylab = "Observed - fitted (pp)", main = paste("Residuals:", product))
    abline(h = 0, lty = 2, col = "grey50")
    for (model in models) {
      d <- fits[fits$model == model, ]
      d <- d[order(d$time_min), ]
      lines(d$time_min, d$residual, type = "b", pch = 19, col = colors[model],
            lty = match(model, names(colors)), lwd = 1.5)
    }
  }
  invisible(list(observed = observed, fits = fits))
}

plot_calibration_diagnostics <- function(calibration) {
  d <- calibration$diagnostics
  old <- par(c("mfrow", "mar", "cex", "mex"))
  on.exit(par(old))
  par(mfrow = c(1, 2), mar = c(4.5, 4.5, 2.5, 1))
  plot(d$concentration_mg_ml, d$signal, pch = 19, col = "#0072B2",
       xlab = "Concentration (mg/mL)", ylab = "Signal (AU)", main = "Calibration")
  abline(calibration$fit, col = "#D55E00", lwd = 2)
  plot(d$concentration_mg_ml, d$residual_signal, pch = 19, col = "#0072B2",
       xlab = "Concentration (mg/mL)", ylab = "Residual (AU)", main = "Calibration residuals")
  abline(h = 0, lty = 2, col = "grey50")
  invisible(d)
}
