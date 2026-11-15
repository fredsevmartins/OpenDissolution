# Development-only cross-check. disprofas is not a runtime dependency.
source("R/load.R", encoding = "UTF-8")
if (!requireNamespace("disprofas", quietly = TRUE) || as.character(packageVersion("disprofas")) != "0.2.1") {
  stop("Esta verificação requer disprofas 0.2.1, instalado em ambiente de validação separado.")
}
cases <- read.csv("tests/fixtures/reference_profiles.csv", stringsAsFactors = FALSE)
results <- lapply(split(cases, cases$case), function(d) {
  r <- matrix(rep(d$reference, each = 12), nrow = 12)
  t <- matrix(rep(d$test, each = 12), nrow = 12)
  wide <- data.frame(type = factor(rep(c("R", "T"), each = 12), levels = c("R", "T")), rbind(r, t))
  names(wide)[-1] <- paste0("t", d$time_min)
  f1 <- disprofas::f1(wide, tcol = seq_len(nrow(d)) + 1L, grouping = "type", use_ema = "ignore")$f1
  f2 <- disprofas::f2(wide, tcol = seq_len(nrow(d)) + 1L, grouping = "type", use_ema = "ignore")$f2
  ours <- profile_factors(d$reference, d$test)
  stopifnot(max(abs(c(f1, f2) - unname(ours))) < 1e-10)
  data.frame(case = d$case[1], f1 = f1, f2 = f2, source = "disprofas", source_version = "0.2.1",
             selection = "use_ema=ignore; identical supplied times")
})
results <- do.call(rbind, results)
if ("--write" %in% commandArgs(trailingOnly = TRUE)) {
  write.csv(results, "tests/fixtures/reference_results.csv", row.names = FALSE)
} else {
  stored <- read.csv("tests/fixtures/reference_results.csv")
  stopifnot(identical(stored$case, results$case), max(abs(stored$f1 - results$f1)) < 1e-10,
            max(abs(stored$f2 - results$f2)) < 1e-10)
}
print(results)
cat("Concordância numérica confirmada em cinco casos; não verifica equivalência regulatória.\n")
