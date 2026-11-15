plot_profiles <- function(data, summary, title = "Perfis de dissolução") {
  products <- unique(data$product)
  colors <- setNames(grDevices::hcl.colors(length(products), "Dark 3"), products)
  ymax <- max(c(100, data$percent, summary$mean + summary$sd), na.rm = TRUE)
  plot(NA, xlim = range(c(0, data$time_min)), ylim = c(0, ymax * 1.05),
       xlab = "Tempo (min)", ylab = "Dissolvido (%)", main = title)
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
