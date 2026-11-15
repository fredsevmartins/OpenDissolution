# --vanilla avoids requiring an already activated project on first install.
source("renv/activate.R")
renv::restore(prompt = FALSE)
required <- c("shiny", "zip", "knitr", "rmarkdown")
stopifnot(all(vapply(required, requireNamespace, logical(1), quietly = TRUE)))
cat("Ambiente restaurado. Execute Rscript scripts/start_app.R e abra http://127.0.0.1:3838\n")
