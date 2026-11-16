# Methods

## Scientific scope

A local application for exploratory pharmaceutical dissolution analysis. Examples are synthetic. The release does not establish equivalence, bioequivalence, interchangeability, regulatory compliance, or analytical method validation. Users must define a protocol and select suitable experimental data.

Record the product, dose, release type, batches, apparatus, medium/pH, rotation speed, temperature, volume, time points, withdrawals/replacement, analytical method, criteria, authority, and applicable guidance version in the protocol field. The application stores the supplied text; it does not certify its suitability.

## conservative-f2-v1 rule

Matching times across units/products; one batch per product. Time zero is excluded. Selection stops at the first time where **either mean exceeds 85%**, including that point. Checks require at least 12 units per product, three selected positive time points, CV ≤20% at the first positive time, and ≤10% at subsequent selected times. Undefined CV prevents an indication that conditions are met.

This conservative selection is an explicit implementation choice, not a claim of complete FDA, EMA, or ANVISA compliance. Do not remove time points to improve factors. Checks and selected times appear in the report and CSV. f₁ depends on reference assignment; f₂ measures mean differences and does not replace variability assessment.

## Quantification

Unweighted linear OLS of signal versus concentration with a free intercept. Requires at least four standards, three distinct nonnegative levels, a positive slope, and finite values. These structural requirements do not validate calibration. Signal is converted to aliquot concentration, then multiplied by the dilution factor. Out-of-range values are rejected except for negligible floating-point tolerance at physical zero.

When calibration includes zero, positive or negative intercept-cancellation errors within `8 * machine_epsilon * max(1, abs(signal), abs(intercept)) / slope` are set to exact zero. The existing small negative boundary tolerance also applies. This prevents a numerical artifact from turning undefined zero-time CV into a finite value. It is a floating-point treatment, not blank subtraction, a detection limit, or truncation of measured concentrations above that numerical bound.

Concentrations are mg/mL, volumes mL, and dose mg. Only immediate replacement with drug-free medium is supported, assuming a homogeneous, constant vessel volume per unit. Cumulative mass = current vessel mass + previously withdrawn mass; the current withdrawal is not counted twice. The dose is nominal as supplied, without automatic assay correction. Sampling without replacement is unsupported.

## Two distinct uncertainty analyses

**Unit bootstrap:** resamples whole curves independently by product, using the originally selected times. Produces an exploratory percentile interval for f₂. Calibration/preparation uncertainty is excluded. There is no automatic regulatory acceptance rule.

**Optional analytical propagation:** parametric simulation under explicit assumptions. Calibration coefficients follow a joint normal distribution with covariance estimated by OLS: independent, homoscedastic, approximately normal errors, with standard concentrations treated as known. Sample signal can receive independent normal error with a supplied SD in absorbance units (AU). Dilution, volume, dose, and withdrawal use positive lognormal multipliers with mean 1 and the supplied CV.

Calibration coefficients are shared by all samples using that calibration. Volume and dose are shared across times within a unit; dilution, signal, and withdrawal vary independently by observation under the implemented assumptions. Correlation from shared pipettes, balances, standards, or preparation is not modeled beyond these explicit shared components. CV zero disables a source; it does not demonstrate experimentally zero uncertainty.

Time zero is excluded only as an initial condition without drug mass or withdrawal. Units are not resampled. Percentiles are conditional on admissible draws; rejections are counted, and more than 10% rejection stops propagation. This prevents interpretation after extensive exclusions, but the threshold is not a scientific validation criterion. The option is a sensitivity analysis, not a universal estimate of total uncertainty.

## Kinetics

First-order and Weibull models with positive parameters and asymptote fixed at 100%. Mean-profile fits provide RMSE, AIC, parameters, and residuals. AIC is only exploratory and conditional on error assumptions; mean observations across times are not guaranteed independent.

Each unit is fitted separately as well. Individual tables record failures, and summaries include n_fitted/n_failed. Percentile intervals for the **mean parameters** bootstrap units with successful fits. Failures introduce selection, so intervals are conditional on the fitted subset. They are not prediction intervals, intrinsic uncertainty intervals for each fit, or proof of mechanism.

The fixed asymptote requires assessment. Free-asymptote fits, mixed effects, and mechanistic models need additional development. Higuchi/Korsmeyer–Peppas models are not applied automatically without justifying the fitting region.

## References

- Moore JW, Flanner HH. Mathematical comparison of dissolution profiles. Pharmaceutical Technology. 1996;20(6):64–74.
- Costa P, Sousa Lobo JM. Modeling and comparison of dissolution profiles. Eur J Pharm Sci. 2001;13(2):123–133. DOI 10.1016/S0928-0987(01)00095-1.
- [FDA: Dissolution Testing of Immediate Release Solid Oral Dosage Forms](https://www.fda.gov/regulatory-information/search-fda-guidance-documents/dissolution-testing-immediate-release-solid-oral-dosage-forms).
- [EMA: Investigation of bioequivalence](https://www.ema.europa.eu/en/investigation-bioequivalence-scientific-guideline).
- [ICH: Quality Guidelines, Q2(R2) and Q14](https://www.ich.org/page/quality-guidelines).
