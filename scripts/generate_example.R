# Dados inteiramente simulados; sem produto comercial ou ensaio real.
times <- c(0, 5, 10, 15, 20, 30, 45, 60)
rows <- list()
for (product in c("Referencia", "Teste")) {
  for (unit in seq_len(12)) {
    rate <- (if (product == "Referencia") 0.065 else 0.061) * (1 + (unit - 6.5) * 0.008)
    rows[[paste(product, unit)]] <- data.frame(product = product, batch = "SIMULADO-001",
      unit = sprintf("U%02d", unit), time_min = times,
      percent = round(100 * (1 - exp(-rate * times)), 4))
  }
}
write.csv(do.call(rbind, rows), "data/example_profiles.csv", row.names = FALSE)
