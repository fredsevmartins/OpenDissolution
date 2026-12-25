# User guide

## Install and open

From the repository root, with R installed and internet access for the first restore:

```sh
Rscript --vanilla scripts/setup.R
Rscript scripts/start_app.R
```

Open **http://127.0.0.1:3838**. For another port: `Rscript scripts/start_app.R 4000`. The application listens on the local address only. Stop it with Ctrl+C in the terminal. It is not designed or tested as a public multiuser service.

Use R 4.5.0 to reproduce the reference environment. Compiling packages on Linux may require a C/C++ compiler, make, and `libuv1-dev`. R and Quarto are not installed by `renv`; Quarto is required only to render the example `.qmd` documents.

## Analyze percentages

1. Select **My files** and **Corrected percentages**.
2. Upload a UTF-8 CSV of up to 25 MB and select its separator/decimal format.
3. Select reference and test products, each with one batch and a complete time grid per unit.
4. Enter a title and open **Protocol and experimental conditions** to record the protocol ID and version, apparatus, medium, pH, rotation speed, temperature, and nominal vessel volume. Use **Protocol notes** for other observations. Blank fields are optional.
5. Run the analysis, inspect warnings and time selection, then download HTML or ZIP.

Format: `product,batch,unit,time_min,percent`. Comma/decimal point, semicolon/decimal comma, and tab/decimal point are supported. Thousands separators are not accepted. Identifiers are preserved as text.

Simulated examples are identified in the interface and report. Uploaded data are not automatically classified as actual or validated experiments. If study inputs or analysis settings change, previous results and exports become unavailable until the analysis is rerun. Selecting a different product for diagnostic plots only changes the view and does not require rerunning the study.

If you click Run analysis without the required files, the application identifies the missing profiles, sample signals, or calibration standards. Upload the requested file and run again; no previous result is offered as a successful new analysis.

## Analyze signals

Select **Analytical signals + calibration**, upload samples and standards, and check the [data dictionary](../data/raw/README.md). Only immediate replacement with drug-free medium is supported. Dose and vessel volume must remain constant within each unit.

The quantification tab displays calibration, residuals, and an audit preview. The ZIP contains every row. High R² does not validate calibration. Concentrations outside its range stop processing with an explanatory message. The calculation uses the vessel volume in the sample file and reports any difference from the nominal protocol volume.

## Optional analytical uncertainty

Available in signal mode. Enter signal SD in AU and relative uncertainties in **percent** for dilution, vessel volume, dose, and withdrawal. A dilution factor of 1 represents a direct reading and stays fixed. Zero disables a modeled source. Calibration coefficient uncertainty is obtained from the regression automatically.

Use estimates supported by validation, certificates, or experimental assessments. This simulation is separate from the unit bootstrap and does not produce a universal combined interval. See [distributions, shared components, and rejections](methods.md). More than 10% inadmissible draws stops propagation.

Seeds are separate: bootstrap 2026 and simulation 2027 by default, both editable and exported. The analytical seed in the API is `uncertainty = list(seed = ..., ...)`.

## Command line and R API

```sh
Rscript scripts/analyze.R profiles my_profiles.csv outputs/my_study Reference Test 1000
Rscript scripts/analyze.R raw my_samples.csv my_calibration.csv outputs/my_raw_study Reference Test 1000
```

These commands expect comma/decimal-point CSV. The R API supports other formats and metadata:

```r
source("R/load.R")
result <- run_project(
  mode = "raw", input = "samples.csv", calibration_input = "standards.csv",
  output = "outputs/my_study", reference = "Reference", test = "Test",
  sep = ";", dec = ",", iterations = 1000, seed = 2026,
  metadata = list(title = "My study", protocol = "Protocol identifier and conditions"),
  uncertainty = list(draws = 500, signal_sd = 0.0002, dilution_cv = 0.01,
                     volume_cv = 0.005, dose_cv = 0.01)
)
```

API CVs are **fractions** (0.01 = 1%). These numbers illustrate syntax, not recommended uncertainty estimates. `run_project`/`analyze.R` requires a new or empty directory. Export is prepared separately and published only when complete; errors do not replace a previous report. Legacy example-generation scripts still overwrite their own demonstration outputs.

## Results

`report.html` is standalone and requires neither internet access nor Quarto. The ZIP includes tables, plots, validated data, individual parameters, fit failures, settings, metadata, and `session-info.txt`. Raw mode adds imported standards/samples, calibration diagnostics, and mass balance. The traceability table records original filenames, their roles, and hashes of the original input bytes. The exported tables can use a different separator or decimal mark than the original files. Optional propagation adds settings, percentiles, draws, and rejection reasons.

The report plots observed means and fitted values for both products, with residuals on a shared scale. Lines connect fitted values at the observed times rather than adding new observations. Failed models are omitted from plots and identified in the metrics table; all-fit failures retain observed data and an explicit message. Raw-mode reports also plot calibration and signal residuals and list the complete standard-level diagnostics. In the interface, choose the product on the Kinetics tab to inspect the same diagnostics before downloading.

Enable **Fit an additional Weibull model with an estimated plateau** under **Statistical settings** to compare the usual 100% plateau models with a Weibull that estimates P from the mean profiles. For the R API, pass `estimate_plateau = TRUE` to `run_project()`. Review the diagnostic column alongside the parameter estimates, fitted curves, and residuals. The checkbox affects mean profiles and requires rerunning an existing study.

The progress indicator shows the current analysis stage. Save downloads before modifying the inputs or closing the session. The app discards temporary results when the analysis becomes obsolete or the session closes.

## Troubleshooting

- **Missing package:** rerun setup and inspect restore messages.
- **Invalid number:** select the correct decimal format and remove thousands separators.
- **Incomplete time grid:** check identifiers, units, products, and every time point; do not fabricate missing values to satisfy the software.
- **Exploratory comparison:** inspect the reason (units, time points, or CV); do not change data to obtain approval.
- **Kinetic fit failure:** inspect each fit's status. Missing parameters are not zero.
- **Inadmissible draws:** review ranges and assumptions; arbitrarily reducing uncertainty to finish simulation does not validate the study.
