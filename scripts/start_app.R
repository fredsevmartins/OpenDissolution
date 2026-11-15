if (!requireNamespace("shiny", quietly = TRUE)) stop("Execute Rscript scripts/setup.R primeiro.")
args <- commandArgs(trailingOnly = TRUE)
port <- if (length(args)) as.integer(args[1]) else 3838L
if (is.na(port) || port < 1024 || port > 65535) stop("Porta deve estar entre 1024 e 65535.")
shiny::runApp(".", host = "127.0.0.1", port = port, launch.browser = interactive())
