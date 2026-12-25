split_unit_rows <- function(data) {
  # Encode each column separately before joining, so delimiters in identifiers
  # cannot make two distinct product, batch and unit tuples equal.
  index <- function(x) match(x, unique(x))
  key <- paste(index(data$product), index(data$batch), index(data$unit), sep = ":")
  split(seq_len(nrow(data)), factor(key, levels = unique(key)))
}

validate_profiles <- function(data) {
  required <- c("product", "batch", "unit", "time_min", "percent")
  if (!is.data.frame(data) || anyDuplicated(names(data)) || !all(required %in% names(data))) {
    stop("Required columns: ", paste(required, collapse = ", "))
  }
  data <- data[required]
  if (!nrow(data) || anyNA(data)) stop("Data are empty or contain missing values.")
  for (name in c("product", "batch", "unit")) {
    data[[name]] <- trimws(as.character(data[[name]]))
    if (any(!nzchar(data[[name]]))) stop("Empty identifier: ", name)
  }
  for (name in c("time_min", "percent")) {
    if (!is.numeric(data[[name]]) || any(!is.finite(data[[name]]))) {
      stop("Column must be numeric and finite: ", name)
    }
    if (any(data[[name]] < 0)) stop("Negative values in ", name)
  }
  if (!any(data$time_min > 0)) stop("Include positive time points.")
  if (anyDuplicated(data[c("product", "batch", "unit", "time_min")])) {
    stop("Duplicate measurement for product/batch/unit/time.")
  }
  groups <- split_unit_rows(data)
  expected <- sort(unique(data$time_min))
  if (!all(vapply(groups, function(idx) identical(sort(data$time_min[idx]), expected), logical(1)))) {
    stop("Every unit must have the same complete time grid.")
  }
  if (any(data$percent > 100)) warning("Values above 100% were retained without truncation.")
  decreases <- vapply(groups, function(idx) {
    any(diff(data$percent[idx[order(data$time_min[idx])]]) < 0)
  }, logical(1))
  if (any(decreases)) warning("Decreasing profiles detected; check corrections and measurements.")
  data[order(data$product, data$batch, data$unit, data$time_min), , drop = FALSE]
}

read_study_table <- function(path, sep = ",", dec = ".") {
  if (!sep %in% c(",", ";", "\t") || !dec %in% c(".", ",") || sep == dec) {
    stop("Incompatible field separator and decimal mark.")
  }
  data <- read.table(path, header = TRUE, sep = sep, quote = "\"", comment.char = "",
    colClasses = "character", check.names = FALSE, na.strings = c("", "NA"),
    strip.white = TRUE, fileEncoding = "UTF-8-BOM")
  if (anyDuplicated(names(data)) || any(!nzchar(names(data)))) stop("Empty or duplicate column headers.")
  numeric_cols <- intersect(names(data), c("time_min", "percent", "signal", "concentration_mg_ml",
    "dilution_factor", "sample_volume_ml", "vessel_volume_ml", "dose_mg"))
  for (col in numeric_cols) {
    values <- trimws(data[[col]])
    if (dec == ",") values <- gsub(",", ".", values, fixed = TRUE)
    valid <- is.na(values) | grepl("^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$", values)
    if (!all(valid)) stop("Invalid number in ", col, "; check the decimal mark.")
    data[[col]] <- as.numeric(values)
  }
  data
}

study_input_provenance <- function(files, input_names = NULL) {
  filename <- basename(files)
  if (length(input_names)) {
    supplied <- input_names[names(files)]
    provided <- !is.na(supplied) & nzchar(supplied)
    filename[provided] <- supplied[provided]
  }
  data.frame(role = names(files), input = unname(files), filename = filename,
    md5 = unname(tools::md5sum(files)), md5_source = "Original input file bytes",
    stringsAsFactors = FALSE)
}

read_profiles <- function(path, sep = ",", dec = ".") {
  data <- read_study_table(path, sep, dec)
  validate_profiles(data)
}

correct_replacement_sampling <- function(concentration, sample_volume, vessel_volume, dose) {
  if (!is.numeric(concentration) || !length(concentration) ||
      any(!is.finite(concentration)) || any(concentration < 0)) {
    stop("Concentrations must be finite and nonnegative.")
  }
  if (!is.numeric(vessel_volume) || length(vessel_volume) != 1L ||
      !is.finite(vessel_volume) || vessel_volume <= 0 ||
      !is.numeric(dose) || length(dose) != 1L || !is.finite(dose) || dose <= 0) {
    stop("Vessel volume and dose must be positive scalars.")
  }
  if (!is.numeric(sample_volume) ||
      !(length(sample_volume) %in% c(1L, length(concentration))) ||
      any(!is.finite(sample_volume)) || any(sample_volume < 0) ||
      any(sample_volume >= vessel_volume)) stop("Invalid sample volume.")
  sample_volume <- rep(sample_volume, length.out = length(concentration))
  removed <- c(0, head(cumsum(concentration * sample_volume), -1L))
  100 * (concentration * vessel_volume + removed) / dose
}
