# Simulação educacional, sem produto comercial ou experimento real.
# RNG fixado explicitamente para reprodução entre sessões de R.
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(20261115)
times <- c(0, 5, 10, 15, 20, 30, 45, 60)
simulate_product <- function(product, batch, alpha, log_sd) {
  scales <- alpha * exp(rnorm(12, 0, log_sd))
  shapes <- exp(rnorm(12, log(1.12), 0.025))
  plateaus <- runif(12, 98, 100)
  do.call(rbind, lapply(seq_len(12), function(i) {
    data.frame(product = product, batch = batch, unit = sprintf("U%02d", i),
      time_min = times, percent = round(plateaus[i] *
        (1 - exp(-(times / scales[i])^shapes[i])), 4))
  }))
}
reference <- simulate_product("Referencia", "SIM-REF-001", 15.5, 0.055)
settings <- list(
  example_profiles = list(batch = "SIM-PROX-001", alpha = 16.5, log_sd = 0.055),
  example_slow = list(batch = "SIM-LENTO-001", alpha = 30, log_sd = 0.055),
  example_variable = list(batch = "SIM-VAR-001", alpha = 16.5, log_sd = 0.55)
)
for (name in names(settings)) {
  test <- do.call(simulate_product, c(list(product = "Teste"), settings[[name]]))
  write.csv(rbind(reference, test), file.path("data", paste0(name, ".csv")), row.names = FALSE)
}
cat("Três cenários simulados gerados: 192 observações por cenário.\n")
