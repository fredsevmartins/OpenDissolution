# Invert a mass balance to generate traceable synthetic signals.
# Source: the similar-profile scenario; does not represent actual experimental quantification.
profiles <- read.csv("data/example_profiles.csv", stringsAsFactors = FALSE)
dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
standards <- expand.grid(concentration_mg_ml = c(0, 0.005, 0.010, 0.015, 0.020, 0.025), replicate = 1:3)
# Balanced residuals at each concentration: intercept 0.012 and slope 24.
standards$signal <- 0.012 + 24 * standards$concentration_mg_ml +
  c(-0.0004, 0, 0.0004)[standards$replicate]
write.csv(standards, "data/raw/calibration.csv", row.names = FALSE)
rows <- list()
for (product in unique(profiles$product)) {
  d <- profiles[profiles$product == product, ]
  for (unit in unique(d$unit)) {
    u <- d[d$unit == unit, ]; u <- u[order(u$time_min), ]
    dose <- 100
    vessel <- 900
    withdrawn <- ifelse(u$time_min == 0, 0, 5)
    dilution <- ifelse(u$time_min <= 10, 5, 10)
    concentrations <- numeric(nrow(u))
    removed <- 0
    for (i in seq_len(nrow(u))) {
      concentrations[i] <- (u$percent[i] / 100 * dose - removed) / vessel
      removed <- removed + concentrations[i] * withdrawn[i]
    }
    # Small deterministic signal error, zero at time zero.
    noise <- 0.00015 * sin(seq_len(nrow(u)) + as.integer(sub("U", "", unit)))
    noise[u$time_min == 0] <- 0
    rows[[paste(product, unit)]] <- data.frame(
      u[c("product", "batch", "unit", "time_min")],
      signal = round(0.012 + 24 * concentrations / dilution + noise, 8),
      dilution_factor = dilution, sample_volume_ml = withdrawn,
      vessel_volume_ml = vessel, dose_mg = dose, sampling_mode = "replacement")
  }
}
write.csv(do.call(rbind, rows), "data/raw/samples.csv", row.names = FALSE)
cat("Raw example generated: 18 standards and 192 simulated measurements.\n")
