html_escape <- function(x) {
  x <- as.character(x)
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub('"', "&quot;", x, fixed = TRUE)
  x
}

html_table <- function(data) {
  if (is.null(data) || !nrow(data)) return("<p>No results available.</p>")
  cells <- lapply(data, function(x) {
    missing <- is.na(x)
    if (is.numeric(x)) x <- format(x, digits = 6, trim = TRUE, decimal.mark = ".")
    x[missing] <- "—"
    html_escape(x)
  })
  rows <- vapply(seq_len(nrow(data)), function(i) paste0("<tr>",
    paste0("<td>", vapply(cells, `[`, character(1), i), "</td>", collapse = ""), "</tr>"), character(1))
  paste0('<div class="table"><table><thead><tr>', paste0("<th>", html_escape(names(data)), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table></div>")
}

report_figure <- function(draw, id, title, caption, width = 9, height = 5) {
  if (!grepl("^[a-z][a-z0-9-]*$", id)) stop("Invalid report figure identifier.")
  image <- tempfile(fileext = ".svg")
  on.exit(unlink(image))
  svg(image, width = width, height = height)
  device <- dev.cur()
  tryCatch(draw(), finally = dev.off(device))
  svg_text <- readLines(image, warn = FALSE)
  svg_text <- paste(svg_text[seq.int(which(grepl("<svg", svg_text, fixed = TRUE))[1], length(svg_text))], collapse = "\n")
  # Cairo reuses glyph/clip IDs across devices. Namespace each embedded figure.
  svg_text <- gsub('id="([^"]+)"', paste0('id="', id, '-\\1"'), svg_text, perl = TRUE)
  svg_text <- gsub('href="#([^"]+)"', paste0('href="#', id, '-\\1"'), svg_text, perl = TRUE)
  svg_text <- gsub('url\\(#([^)]*)\\)', paste0('url(#', id, '-\\1)'), svg_text, perl = TRUE)
  svg_text <- sub("<svg ", paste0('<svg role="img" aria-labelledby="', id, '-title ', id, '-description" '),
                  svg_text, fixed = TRUE)
  opening <- regexpr("<svg[^>]*>", svg_text, perl = TRUE)
  end <- opening[1] + attr(opening, "match.length") - 1L
  svg_text <- paste0(substr(svg_text, 1, end), '<title id="', id, '-title">', html_escape(title),
    '</title><desc id="', id, '-description">', html_escape(caption), '</desc>',
    substr(svg_text, end + 1L, nchar(svg_text)))
  paste0('<figure id="', id, '-figure">', svg_text, '<figcaption>', html_escape(caption), '</figcaption></figure>')
}

write_html_report <- function(study, file, raw = NULL) {
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  profile_figure <- report_figure(function() plot_profiles(study$data, study$summary), "profiles",
    "Dissolution profiles", "Light lines: units. Bold lines: means. Bars: ±1 standard deviation.")
  products <- unique(study$data$product)
  kinetic_figures <- vapply(seq_along(products), function(i) {
    product <- products[i]
    report_figure(function() plot_kinetic_diagnostics(study, product), paste0("kinetics-", i),
      paste("Kinetic diagnostics:", product),
      paste0(product, ": observed positive-time means and fitted values at observed times (top); observed-minus-fitted residuals in percentage points (bottom). Lines connect sampled times. Residual axes share a common scale across products. Failed models are not drawn; inspect their status in the metrics table."),
      height = 7)
  }, character(1))
  cmp <- study$comparison
  title <- if (!is.null(study$metadata$title) && nzchar(study$metadata$title)) study$metadata$title else "Dissolution study"
  metadata <- data.frame(field = names(study$metadata), value = unlist(study$metadata, use.names = FALSE))
  cv_violations <- comparison_cv_violations(cmp)
  sections <- c(
    '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
    paste0("<title>", html_escape(title), " — OpenDissolution</title>"),
    '<style>body{font:16px/1.65 system-ui,sans-serif;color:#213547;max-width:1100px;margin:40px auto;padding:0 24px}h1,h2{color:#16324f}h2{margin-top:40px;border-bottom:1px solid #ccdce4}table{border-collapse:collapse;width:100%;font-size:.88rem}td,th{padding:9px;text-align:left;border-bottom:1px solid #dbe4e9;white-space:nowrap}th{background:#edf4f7}.table{overflow-x:auto}.note{background:#edf4f7;border-left:4px solid #0072b2;padding:14px}svg{max-width:100%;height:auto}footer{margin-top:40px;font-size:.85rem;color:#567}</style>',
    paste0("<body><h1>", html_escape(title), "</h1><p>OpenDissolution ", study$settings$version,
      " · ", format(Sys.time(), tz = "UTC"), " UTC</p>"),
    '<p class="note">Exploratory analysis. Does not establish equivalence, regulatory acceptance, or method validation. Document the source and study conditions below.</p>',
    "<h2>Study identification and supplied protocol</h2>", html_table(metadata),
    "<h2>Profile comparison</h2>", paste0("<p>", html_escape(comparison_checks_message(cmp)), "</p>"),
    if (nzchar(cmp$unavailable_reason)) paste0("<p>f₁ and f₂ unavailable. ",
      html_escape(cmp$unavailable_reason), "</p>") else if (!cmp$eligible)
      "<p>The available factors are exploratory.</p>",
    html_table(data.frame(reference = cmp$reference, test = cmp$test,
      f1 = unname(cmp$factors["f1"]), f2 = unname(cmp$factors["f2"]), n_reference = cmp$n_reference, n_test = cmp$n_test)),
    paste0("<p>Rule: ", html_escape(study$settings$criteria_version), ". Time points used (min): ",
      paste(cmp$used_times, collapse = ", "), ".</p>"),
    "<p>Conservative selection includes time points through the first where either mean exceeds 85%. Checks require 12 units per product, three positive time points, and CV up to 20% at the first time / 10% at later selected times. They do not cover every protocol or regulatory requirement.</p>",
    profile_figure,
    "<h2>Descriptive statistics and selection</h2>", html_table(study$summary), html_table(cmp$selection),
    if (nrow(cv_violations)) c("<h3>CV violations at selected times</h3>", html_table(cv_violations)),
    "<h2>Unit bootstrap</h2>", html_table(study$bootstrap$summary),
    if (!nzchar(cmp$unavailable_reason)) "<p>The exploratory 95% percentile interval resamples whole units independently by product at fixed times. It reflects variability among units.</p>",
    "<h2>Mean-profile kinetics</h2>", html_table(study$kinetics$metrics), html_table(study$kinetics$parameters),
    kinetic_figures,
    "<p>The standard first-order and Weibull models fit positive-time means with a plateau of 100%. Parameter k is in min⁻¹, alpha is in minutes, and beta is dimensionless. Compare AIC only for the same product and time points. RMSE describes fit on those observed means.</p>",
    if (isTRUE(study$settings$estimate_plateau))
      "<p>The additional Weibull model (weibull_free) estimates plateau P as a percentage. Inspect the diagnostic column for nearby bounds, extrapolation, or poor local identifiability. A lower training RMSE alone does not justify the extra parameter.</p>",
    "<h2>Individual-unit kinetics</h2>", html_table(study$unit_kinetics$summary),
    "<p>Individual parameters: k in min⁻¹; alpha in minutes; beta dimensionless. lower_mean_95/upper_mean_95 are bootstrap percentiles for mean parameters across successfully fitted units. They are not prediction intervals and exclude analytical uncertainty. With failures, the summary is conditional on fitted units; inspect n_failed and individual files.</p>")
  if (!is.null(raw)) sections <- c(sections, "<h2>Calibration and quantification</h2>",
    html_table(raw$calibration$metrics),
    report_figure(function() plot_calibration_diagnostics(raw$calibration), "calibration",
      "Calibration and residual diagnostics",
      "Synthetic or user-supplied standards and the fitted calibration line (left); signal residuals by nominal concentration (right). Replicate readings may overlap. Residuals and R² alone do not validate an analytical method.",
      height = 4.5),
    "<h3>Standard-level calibration diagnostics</h3>", html_table(raw$calibration$diagnostics),
    "<p>Unweighted linear regression with a free intercept; concentration in mg/mL, volumes in mL, dose in mg. Q = 100 × [V × c + previously withdrawn mass] / dose. Only immediate replacement with drug-free medium. Extrapolation is rejected. R² does not validate the analytical method.</p>")
  if (!is.null(study$analytical_uncertainty)) sections <- c(sections,
    "<h2>Optional analytical propagation</h2>", html_table(study$analytical_uncertainty$settings),
    html_table(study$analytical_uncertainty$summary),
    if (nrow(study$analytical_uncertainty$rejected_reasons)) c("<h3>Rejections by cause</h3>",
      html_table(study$analytical_uncertainty$rejected_reasons)),
    "<p>The simulation uses jointly normal calibration coefficients from OLS covariance, independent normal signal errors, and lognormal preparation, volume and dose factors. Direct readings keep a dilution factor of 1. Volume and dose are shared across times within a unit. Standard concentrations are treated as known. Time zero is excluded only as an initial condition without drug or withdrawal. Intervals describe admissible draws. More than 10% rejection stops calculation. Unit variation is assessed in the separate bootstrap. Assumptions require experimental justification.</p>")
  sections <- c(sections, "<h2>Warnings</h2>",
    if (length(study$warnings)) paste0("<ul>", paste0("<li>", html_escape(study$warnings), "</li>", collapse = ""), "</ul>") else "<p>No data warnings recorded.</p>",
    "<h2>Traceability</h2>", html_table(study$provenance), html_table(as.data.frame(study$settings)),
    "<p>The results bundle includes validated data, tables, individual fits, residuals, settings, metadata, and session-info.txt. Input hashes refer to the original file bytes before CSV import and export.</p>",
    '<footer>References: Moore &amp; Flanner (1996); Costa &amp; Sousa Lobo (2001), DOI 10.1016/S0928-0987(01)00095-1. See docs/methods.md and docs/validation.md in the project.</footer></body></html>')
  writeLines(enc2utf8(sections), file, useBytes = TRUE)
  invisible(file)
}
