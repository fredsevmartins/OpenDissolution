if (!requireNamespace("shiny", quietly = TRUE)) stop("Run Rscript scripts/setup.R first.")
args <- commandArgs(trailingOnly = TRUE)
port <- if (length(args)) as.integer(args[1]) else 3838L
if (is.na(port) || port < 1024 || port > 65535) stop("Port must be between 1024 and 65535.")
shiny::runApp(".", host = "127.0.0.1", port = port, launch.browser = interactive())
