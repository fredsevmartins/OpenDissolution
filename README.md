# OpenDissolution 1.1.0

A local **R/Shiny** application for pharmaceutical dissolution studies: user files or examples, quantification from analytical signals, f₁/f₂ comparisons, mean and individual-unit kinetics, exploratory uncertainty analysis, and exportable reports and results.

**Educational and exploratory use.** Included data are simulated. The software does not establish equivalence or replace an experimental protocol, analytical validation, or regulatory assessment.

## Install and run

From the repository root, use R 4.5.0 to reproduce the tested environment:

```sh
Rscript --vanilla scripts/setup.R
Rscript scripts/start_app.R
```

Open **http://127.0.0.1:3838**. Select an example or upload your CSV files, choose reference and test products, document the study conditions, run the analysis, and download the HTML report or complete ZIP bundle. If inputs change, run again to update results and exports. Supported formats are comma/decimal point, semicolon/decimal comma, and tab/decimal point. Uploads are limited to 25 MB.

`renv.lock` records package versions; setup restores them. Installing source packages on Linux may require a C/C++ compiler, make, and `libuv1-dev`. Quarto is needed only to render example `.qmd` documents; user reports are generated directly by the application.

Read the [user guide](docs/user-guide.md), [methods and assumptions](docs/methods.md), [independent numerical verification](docs/validation.md), and [changelog](CHANGELOG.md).

## Prepare an experimental validation study

The [experimental validation protocol](docs/scientific-validation-protocol.md) defines study records, independent calculations, prespecified tolerances, deviation handling, and review. The [verification workflow](validation/README.md) compares every declared metric and preserves inputs, reference evidence, source code, hashes, and numerical discrepancies in a dossier. Included references are independently implemented synthetic arithmetic cases; experimental validation remains pending.

```sh
Rscript scripts/validate_study.R validation/synthetic/profiles.dcf outputs/validation-profiles
Rscript scripts/validate_study.R validation/synthetic/raw.dcf outputs/validation-raw
```

Each command requires a new or empty output directory. For real studies, complete the provided case, protocol, reference-table, and review templates using anonymized laboratory data and independently prepared expected results. Numerical agreement is separate from scientific acceptance.

## Analyze your own files

```sh
Rscript scripts/analyze.R profiles my_profiles.csv outputs/my_study Reference Test 1000
Rscript scripts/analyze.R raw my_samples.csv my_calibration.csv outputs/my_raw_study Reference Test 1000
```

These commands expect comma/decimal-point CSV. Other formats, metadata, and optional analytical uncertainty propagation are available through the interface and R API documented in the guide. Results include `report.html`, validated data, an audit trail, individual-unit models, settings, warnings, and environment information. The user workflow requires a new or empty directory and publishes the directory only after export is complete, preventing results from different runs from being mixed.

Standalone reports include observed mean profiles, fitted values and residuals for each product, and explicit fit-failure status. Raw-mode reports also include calibration/residual plots and a standard-level diagnostics table. Figures are embedded and do not require internet access. Missing uploads receive specific messages before analysis begins.

## Complete demonstration study

For a larger dataset, use the [synthetic study collection](data/synthetic/README.md): five scenarios, three batch pairs per scenario, 12 units per product, noisy analytical signals and calibration, measured profiles, and preserved latent curves. Its 15 cases include fast release and a reduced plateau. Reproduce the data with `Rscript scripts/generate_synthetic_studies.R --check` and generate the complete collection reports with `Rscript scripts/run_synthetic_studies.R`.

The [example guide](examples/README.md) presents three scenarios with 12 units per product: similar profiles, a slower test product, and high variability. It includes the simulation method, results, bootstrap analysis, kinetic fits, residual diagnostics, and limitations.

![Three entirely simulated dissolution scenarios](examples/figures/profiles.png)

| Simulated scenario | f₁ | f₂ | Implemented checks |
|---|---:|---:|---|
| Similar profiles | 4.21 | 78.43 | Met |
| Slower release | 36.83 | 32.71 | Met |
| High variability | 8.27 | 62.54 | **Not met: excessive CV** |

The third scenario shows why f₂ above 50 is insufficient on its own. Full-precision results and intervals are in the [summary CSV](examples/results.csv). The [HTML report](examples/demonstration.html) is included: download it and open it in a browser; GitHub displays its source. The [Quarto source](examples/demonstration.qmd) makes the analysis inspectable and reproducible.

```sh
Rscript scripts/run_example.R
quarto render examples/demonstration.qmd
```

The first command also updates the versioned figure and summary. Detailed results are written to `outputs/demonstration/`. This report uses 2,000 resamples; the basic command below defaults to 1,000. Point estimates match, but intervals can differ.

## Additional examples and checks

The [analytical-signal example](examples/raw-concentrations.qmd) adds linear calibration with an intercept, dilution factors, and a mass balance with medium replacement. Download the [ready-to-read HTML](examples/raw-concentrations.html) and open it in a browser.

```sh
Rscript scripts/run_raw_example.R
quarto render examples/raw-concentrations.qmd
Rscript scripts/run_analysis.R
Rscript tests/run_tests.R
Rscript tests/test_product.R
Rscript tests/test_app.R
Rscript tests/test_verification.R
```

See the [raw-data dictionary](data/raw/README.md). Inputs explicitly specify volumes, dose, and replacement mode; concentrations outside the calibration range are rejected. Detailed results are in `outputs/raw-example/`. The profile bootstrap interval does not include calibration or preparation uncertainty.

Core calculations use base R. Run legacy examples from the root after restoring the environment. To use a custom input with the legacy script:

```sh
Rscript scripts/run_analysis.R my_data.csv outputs/my_legacy_study Reference Test
```

Its default output is `outputs/example/`: CSV tables, PDF profiles, warnings, and environment information. Validated data and the input path/MD5 hash are also saved. Legacy example scripts overwrite their own output files. Compare exactly two products, one batch per product; run between-batch comparisons separately.

## Input data

UTF-8 CSV with one row per unit and time point:

| Column | Meaning |
|---|---|
| `product` | Product/formulation identifier |
| `batch` | Batch identifier |
| `unit` | Individual unit; identifiers can repeat across products |
| `time_min` | Nonnegative time in minutes |
| `percent` | Corrected cumulative percentage dissolved |

Missing values, blank identifiers, negative values, duplicate observations, and incomplete time grids are rejected. Values above 100% and decreasing profiles generate warnings without automatic correction. Time zero is optional and excluded from f₁/f₂ and model fitting. Included examples use `Reference` and `Test`; identifiers in uploaded data are preserved.

`correct_replacement_sampling()` in `R/validation.R` corrects withdrawals with **immediate replacement**, homogeneous concentration, and constant total volume. Concentration is mass/volume; volumes must use the same unit and dose must use the same mass unit. Apply dilution corrections first. This function does not apply to sampling without replacement.

## Methods and limitations

- **Profiles:** mean, standard deviation, and CV by product/time; individual curves and ±1 SD bars, not confidence intervals.
- **f₁/f₂:** matching positive time points; checks for at least 12 units per product and three selected time points. Maximum CV is 20% at the first positive point and 10% at subsequent selected points. Conservative selection stops at the first point where **either** mean exceeds 85%, including that point. All points and the selection are exported. Do not remove points to improve results.
- **Interpretation:** f₁ from 0 to 15 and f₂ from 50 to 100 are commonly used ranges, but do not establish similarity by themselves. When an implemented condition fails, factors are explicitly exploratory. Apparatus, medium, sink conditions, prespecified sampling times, and method suitability require external assessment.
- **Bootstrap:** independent resampling of whole units within each product preserves repeated measurements. The exploratory 95% percentile interval uses the original selected times. It is not a regulatory acceptance procedure and does not remedy conventional f₂ inapplicability.
- **Mean kinetics** fits first order `100(1-exp(-kt))` and Weibull `100(1-exp(-(t/alpha)^beta))` to positive-time means. The optional model `weibull_free` estimates the plateau alongside alpha and beta. Exports include parameters, RMSE, AIC, residuals, and fit diagnostics. Compare AIC on the same product and time points.
- **Unit kinetics:** individual fits and percentile bootstrap intervals for the mean parameters across fitted units. Failures are counted; intervals are conditional on successful fits and exclude analytical uncertainty.
- **Optional analytical propagation:** calibration covariance and supplied uncertainties for signal, dilution, vessel volume, dose, and withdrawals. Distributions and sharing assumptions are explicit; this does not automatically combine the unit bootstrap. See [methods](docs/methods.md).

## Quarto reports

Install the [Quarto CLI](https://quarto.org/docs/get-started/) separately. R report dependencies are restored from the lockfile.

```sh
quarto render reports/study.qmd
quarto render reports/study.qmd -P input:my_data.csv -P reference:Reference -P test:Test
```

The Quarto report recalculates results and includes warnings. Input paths are relative to the project root. Complete the objective, methods, and discussion before using it academically. Restore the provided lockfile rather than replacing the release environment with `renv::init()`.

Automation uses Ubuntu 24.04, R 4.5.0, and Quarto 1.11.9, installs `libuv1-dev`, and restores `renv.lock` before testing/rendering. The [verification guide](docs/validation.md) distinguishes computational checks from experimental/regulatory validation.

## Layout

| Path | Contents |
|---|---|
| `app.R`, `www/` | Local interface and styling |
| `renv/`, `renv.lock` | Environment activation and package versions |
| `R/` | Validation, statistics, quantification, models, plots, and reporting |
| `data/` | Simulated data and input guidance |
| `scripts/` | Execution, setup, and example generation |
| `reports/` | Parameterized Quarto report |
| `tests/` | Numerical, validation, server, and browser checks |
| `validation/` | Independent synthetic references, experimental templates, and dossier instructions |
| `docs/` | User guide, scientific planning, methods, and verification evidence |
| `outputs/` | Local results; not version controlled |

Mixed-effects models and qualification on experimental data require further work and evidence. See the [scientific study plan](docs/study-plan.md).

## License

OpenDissolution's original software, documentation, and examples are available for noncommercial use. Selling copies, charging for access, or using the software to provide paid services requires separate prior written permission from the copyright holders. Third-party material retains its own license. See [LICENSE](LICENSE).
