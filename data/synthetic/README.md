# Synthetic dissolution study collection

**Entirely simulated teaching data.** No actual medicine, commercial batch, instrument, or laboratory observation was used. Simulation settings are illustrative, not experimentally estimated. This collection does not complete experimental validation.

## Study design

Five scenarios each contain three reference/test batch comparisons. Every case has one batch per product, 12 units per product and nine positive sampling times: **5, 10, 15, 20, 30, 45, 60, 90 and 120 min**. Time zero is deliberately absent from the measured input; the latent Weibull curves start at zero. Master seed: **20261116**.

![Five entirely synthetic dissolution scenarios, first batch pair](preview.png)

The preview shows the first batch pair. Thin lines are units, thick lines are means, and bars show one sample SD. Regenerate this figure with `scripts/run_synthetic_studies.R`; its output is `outputs/synthetic-studies/scenarios.png`.

| Scenario | Test construction | Intended teaching point |
|---|---|---|
| `similar` | Weibull scale 16.5 min, low dispersion | Small mean-profile differences, implemented checks met |
| `slow` | Scale 30 min, low dispersion | Slower release and f2 below 50 |
| `variable` | Scale 16.5 min, log-scale SD 0.55 | f2 above 50 can coexist with excessive CV and failed checks |
| `fast` | Scale 1.6 min | Test exceeds 85% at the first sampling time; insufficient selected times |
| `low_plateau` | Scale 15.5 min, plateau 70–75% | Reduced extent of release; challenge the fixed 100% model asymptote |

The reference has nominal scale 15.5 min, log-scale SD 0.055 and plateau 98–100%. Other test scenarios use plateau 98–100% and log-scale SD 0.055. Labels describe these constructed cases, not conclusions about medicines.

There are **15 cases**, **3,240 profile rows and 3,240 sample rows across all cases**, and **270 calibration rows across delivered case files**. Each case contains 216 profile rows, 216 sample rows and 18 calibration rows. Reference observations and standards are reused across the five scenarios within each batch pair: there are 216 distinct simulated units and 54 distinct simulated standard readings. Do not pool the repeated references or calibration files as independent observations. Run batch comparisons separately.

## Files

The collection has 50 CSV files. Identifiers beginning with `SIM-` are fictitious. Unit identifiers `001` to `012` must remain text.

| File | Contents |
|---|---|
| `study_index.csv` | Case IDs, scenarios, batch pairs, component seeds, file locations and intended behavior |
| `scenarios.csv` | Nominal test parameters and scenario descriptions |
| `unit_parameters.csv` | 360 case/unit records with individual Weibull scale, shape, plateau and batch multiplier; includes repeated references |
| `truth_profiles.csv` | 3,240 latent values, vessel/aliquot concentrations, noiseless signal, signal SD and realized signal error |
| `calibration_parameters.csv` | Generating and arithmetic fitted coefficients for each of the three shared calibration blocks |
| `<case_id>/profiles.csv` | Corrected percentages reconstructed from noisy signals; ready for profile mode |
| `<case_id>/samples.csv` | Noisy analytical signals, dilution, withdrawals, volume, dose and replacement mode; ready for raw mode |
| `<case_id>/calibration.csv` | Six concentrations and three readings per concentration, with simulated standard error |

`profiles.csv` contains the **measured simulation**, while `truth_profiles.csv` contains the latent generating curves. Their difference includes simulated calibration and sample-signal error. The generator reconstructs percentages with centered arithmetic OLS and sequential mass balance without calling the application's quantification functions. That separation supports an integration check; these stochastic outputs are **not** certified or independently reviewed reference values. The separately implemented arithmetic references remain in [`validation/synthetic/`](../../validation/synthetic/).

## Simulation model and units

- Latent percent: `plateau * (1 - exp(-(time_min / alpha_min)^beta))`.
- Each batch's scale multiplier is lognormal with log mean `-0.5 * 0.04^2` and log SD `0.04`. Individual scale adds a normal log perturbation with the scenario's specified SD. Individual shape is lognormal with log mean `log(1.12)` and log SD `0.025`. Individual plateaus are uniform in the scenario's stated range.
- Dose 100 mg, vessel 900 mL, withdrawal 5 mL at every supplied time, immediate replacement with drug-free medium. The first supplied observation has no prior withdrawal. No unrecorded collection at time zero is assumed.
- Dilution factor is 5 through 10 min and 10 thereafter. Latent vessel concentrations are calculated by reversing the mass balance, keeping earlier withdrawals separate.
- Generating calibration: `signal_AU = 0.012 + 24 * concentration_mg_ml`. Levels are 0, 0.005, 0.010, 0.015, 0.020 and 0.025 mg/mL, three readings each. Standard errors are independent normal draws with SD 0.0005 AU; signals are rounded to eight decimals. Fitted coefficients need not equal the generating coefficients.
- Sample-signal errors are independent normal draws conditional on the latent curve, with SD `0.00025 + 0.002 * abs(noiseless_signal)` AU. Sample signals are rounded to eight decimals. A fitted calibration is shared within its batch pair, inducing shared reconstruction error.
- Small decreases and values above 100% can occur after analytical error and are retained with warnings. There is no clipping, smoothing, resampling to obtain a preferred f2, or deletion of inconvenient values.

R uses Mersenne-Twister, Inversion and Rejection RNG settings. For batch pair `b`, calibration seed is `master_seed + 1000*b`, reference seed adds 1, and test seed adds `10 + scenario_index` in the table's order. The generator restores the caller's RNG state. Reproducibility is checked in the repository's R 4.5.0 environment. Classification assertions concern the published default seed; new seeds can change the observed behavior.

## Use and reproduce

Upload a case's `profiles.csv` in profile mode, or its `samples.csv` and `calibration.csv` in raw mode. Select `Reference` and `Test`. CSVs use UTF-8, comma separators and decimal points. Do not upload `truth_profiles.csv` or combine cases as an ordinary two-product analysis.

From the repository root:

```sh
Rscript scripts/generate_synthetic_studies.R --check
Rscript tests/test_simulation.R
Rscript scripts/run_synthetic_studies.R
```

The first command checks all 50 published CSVs byte for byte without changing them. The analysis command requires a new or empty `outputs/synthetic-studies/` directory and produces `index.html`, `summary.csv`, `warnings.csv`, a five-scenario plot for the first batch pair, and 15 full individual HTML reports with audits and kinetic results. Bootstrap uses 1,000 resamples and seed 2026 for exploration. Kinetic failure statuses are retained; a reduced plateau is intentionally unsuitable for an unexamined 100% asymptote. Import/export/plot warnings are retained separately from the scientific warnings inside each study report.

Generate a new independent collection into a new directory, without overwriting the published inputs:

```sh
Rscript scripts/generate_synthetic_studies.R outputs/another-synthetic-dataset 20261117
Rscript scripts/run_synthetic_studies.R outputs/another-synthetic-dataset outputs/another-synthetic-analysis
```

The default seed's f2 values span approximately 69.71–84.35 for similar profiles, 31.38–32.87 for slow release, 59.79–86.72 for high variability, 7.03–7.69 for very fast release, and 37.09–39.72 for reduced plateau. High-variability and very-fast cases fail implemented checks; their factors remain exploratory. Full precision and numerical reconstruction errors are in the generated `summary.csv`. These numbers describe the simulation only.

See the [methods](../../docs/methods.md) and [experimental validation protocol](../../docs/scientific-validation-protocol.md) before using actual data. This collection supports teaching and software testing, not validation of a laboratory method or regulatory acceptance.
