# Study verification dossiers

This workflow compares OpenDissolution with prespecified, independently prepared numerical references. Included cases are synthetic. No laboratory dataset or experimental validation claim is included.

## Run the synthetic reference cases

From the repository root, after restoring the R environment:

```sh
Rscript tests/test_verification.R
Rscript scripts/validate_study.R validation/synthetic/profiles.dcf outputs/validation-profiles
Rscript scripts/validate_study.R validation/synthetic/raw.dcf outputs/validation-raw
```

Use new or empty output directories. On reruns, choose another directory to preserve earlier evidence. A successful comparison exits with status 0. A completed comparison with a discrepancy exits with status 1 **and retains its dossier**. Malformed inputs fail before publishing a dossier. Included references contain 169 profile metrics and 896 raw-mode metrics.

The [independent Python reference](synthetic/generate_reference.py) uses only the Python standard library and never calls R or reads OpenDissolution outputs. Its [protocol](synthetic/protocol.md) records the construction, hand-calculable checkpoints, scope, and tolerances. To regenerate the versioned fixtures:

```sh
python3 validation/synthetic/generate_reference.py
git diff --exit-code -- validation/synthetic/
```

## Prepare an experimental case

First complete the [experimental protocol](../docs/scientific-validation-protocol.md). Copy the [templates](templates/) to an ignored local folder, such as `outputs/experimental-case/`, and fill in every placeholder. No real study has been supplied with this repository.

The `case.dcf` is a single R DCF record. File paths are relative to that record, so a study can be kept outside the repository. Required fields identify the case, data type (`synthetic` or `experimental`), mode (`profiles` or `raw`), input, products, expected results, source description, reference method/author/date, protocol ID/version/file, and independent reference evidence. Raw mode additionally requires `Calibration`. For profiles mode, change `Mode` and `Input`, and remove the `Calibration` line. CSVs use comma separators, decimal points, and the application's documented units. The command runs from the repository root.

```sh
Rscript scripts/validate_study.R outputs/experimental-case/case.dcf outputs/experimental-check-001
```

The `Data-Type` declaration is recorded, not independently authenticated. The reference evidence must contain the external calculations or identify a preserved reviewed worksheet; the tool cannot establish scientific independence or document approval.

## Expected-results schema

`expected.csv` has exactly these columns:

| Column | Meaning |
|---|---|
| `section` | Metric family from the table below |
| `product`, `batch`, `unit` | Exact identifiers where applicable; otherwise empty |
| `time_min` | Time where applicable; otherwise empty |
| `metric` | Metric name below |
| `value` | Independent finite number or explicit `NA` for an undefined statistic |
| `abs_tolerance`, `rel_tolerance` | Finite nonnegative prespecified numerical tolerances |

The first six columns form a unique key. Identifiers retain leading zeros and literal strings such as `NA`. A blank expected value is invalid. Booleans are encoded as 1/0. For each applicable row, supply all metrics:

| Section | Context | Metrics |
|---|---|---|
| `profile` | Product, batch, unit, time | `percent` |
| `summary` | Product, batch, time; empty unit | `n`, `mean`, `sd`, `cv` |
| `comparison` | All context fields empty | `f1`, `f2`, `eligible`, `n_reference`, `n_test` |
| `selection` | Every positive time; other context empty | `used` |
| `calibration` (raw only) | All context empty | `intercept`, `slope`, `r_squared`, `residual_sd`, `n`, `concentration_min`, `concentration_max` |
| `quantification` (raw only) | Product, batch, unit, time | `aliquot_concentration_mg_ml`, `vessel_concentration_mg_ml`, `mass_in_vessel_mg`, `removed_before_mg`, `cumulative_mass_mg`, `percent` |

Summary SD uses the sample convention (denominator n-1). CV is `100 * sd / mean`, undefined at zero mean. Calibration residual SD uses n-2 degrees of freedom. `eligible` denotes only the application's implemented checks. All observed profile times, including zero when present, need references; selection contains only positive times. Finite numbers agree when `|actual-expected| <= abs_tolerance + rel_tolerance*|expected|`. `NA` agrees only with `NA`.

## Dossier contents and interpretation

- `comparison.csv`: complete union of expected and actual keys, actual/reference values, absolute/allowed error, and status (`match`, `mismatch`, `missing_reference`, `unexpected_reference`).
- `verification_summary.csv`: data type, protocol, software version, comparison count, numerical agreement and scope. Any nonmatching row fails the complete numerical comparison.
- `actual_metrics.csv`: machine-readable values for inspection; **do not use this as the independent reference**.
- `evidence/`, `provenance.csv`: preserved input, manifest, reference, protocol, calculation evidence, R source, version and lockfile, with source paths and MD5 change-detection hashes. These hashes are not signatures.
- `analysis/`: full ordinary analysis with standalone HTML, audit, diagnostics, fit failures and settings. Bootstrap uses 100 iterations and seed 2026 for context; it is not an endpoint of this comparison.
- `session-info.txt`, `verification-notes.txt`: environment, run time, rule and limitations.

The summary does not make an overall scientific acceptance decision. Complete the [review record](templates/review.md) separately. Preserve failures and deviations, use a new dossier for each rerun, and maintain the original laboratory source records in the study archive. No experimental data should be committed to the public repository without appropriate authorization.
