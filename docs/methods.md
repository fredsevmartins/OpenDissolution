# Methods

## Scientific scope

A local application for exploratory pharmaceutical dissolution analysis. Examples are synthetic. The release does not establish equivalence, bioequivalence, interchangeability, regulatory compliance, or analytical method validation. Users must define a protocol and select suitable experimental data.

Record the product, dose, release type, batches, apparatus, medium/pH, rotation speed, temperature, volume, time points, withdrawals/replacement, analytical method, criteria, authority, and applicable guidance version in the protocol field. The application stores the supplied text; it does not certify its suitability.

## conservative-f2-v1 rule

Matching times across units/products; one batch per product. Time zero is excluded. Selection stops at the first time where **either mean exceeds 85%**, including that point. Checks require at least 12 units per product, three selected positive time points, CV ≤20% at the first positive time, and ≤10% at subsequent selected times. Undefined CV prevents an indication that conditions are met.

The selection table records the reason each point was used or excluded and the CV limit for each selected point. The comparison shows each CV violation with its product, time, observed CV and limit. Checks use full numeric precision before formatting the result.

This conservative selection is an explicit implementation choice, not a claim of complete FDA, EMA, or ANVISA compliance. Do not remove time points to improve factors. Checks and selected times appear in the report and CSV. f₁ depends on reference assignment; f₂ measures mean differences and does not replace variability assessment.

## Quantification

Unweighted linear OLS of signal versus concentration with a free intercept. Requires at least four standards, three distinct nonnegative levels, a positive slope, and finite values. These structural requirements do not validate calibration. Signal is converted to aliquot concentration, then multiplied by the dilution factor. Out-of-range values are rejected except for negligible floating-point tolerance at physical zero.

When calibration includes zero, positive or negative intercept-cancellation errors within `8 * machine_epsilon * max(1, abs(signal), abs(intercept)) / slope` are set to exact zero. The existing small negative boundary tolerance also applies. This prevents a numerical artifact from turning undefined zero-time CV into a finite value. It is a floating-point treatment, not blank subtraction, a detection limit, or truncation of measured concentrations above that numerical bound.

Concentrations are mg/mL, volumes mL, and dose mg. Only immediate replacement with drug-free medium is supported, assuming a homogeneous, constant vessel volume per unit. Cumulative mass = current vessel mass + previously withdrawn mass; the current withdrawal is not counted twice. The dose is nominal as supplied, without automatic assay correction. Sampling without replacement is unsupported.

## Two distinct uncertainty analyses

**Unit bootstrap:** resamples whole curves independently by product, using the originally selected times. Produces an exploratory percentile interval for f₂, including when CV exceeds the implemented limits. When the reference mean is zero at all selected times, the point estimates and interval are unavailable. The bootstrap records the reason, runs zero iterations and exports a replicate table with only its header. Calibration/preparation uncertainty is excluded. There is no automatic regulatory acceptance rule.

**Optional analytical propagation:** parametric simulation under explicit assumptions. Calibration coefficients follow a joint normal distribution with covariance estimated by OLS: independent, homoscedastic, approximately normal errors, with standard concentrations treated as known. Sample signal can receive independent normal error with a supplied SD in absorbance units (AU). Dilution, volume, dose, and withdrawal use positive lognormal multipliers with mean 1 and the supplied CV.

Calibration coefficients are shared by all samples using that calibration. Volume and dose are shared across times within a unit. Dilution, signal, and withdrawal vary independently by observation under the implemented assumptions. A nominal dilution factor of 1 represents a direct reading and stays at 1 in every draw. A nominal factor greater than 1 receives the lognormal multiplier. For a nominal factor close to 1, the resulting distribution can include values below 1. Such a value makes the draw inadmissible. Correlation from shared pipettes, balances, standards, or preparation is not modeled beyond these explicit shared components. CV zero disables a modeled source.

Time zero is excluded only as an initial condition without drug mass or withdrawal. Percentiles are conditional on admissible draws. The output records rejection counts by cause. At exactly 10% rejection, propagation still returns summaries. Above 10%, it stops and the error lists the causes and counts. The threshold controls when the application reports this sensitivity analysis.

## Kinetics

First-order and Weibull models use positive parameters and a plateau fixed at 100%. Mean-profile fits provide RMSE, AIC, parameters, and residuals. Interpret AIC on the same product and time points, with the model's error assumptions in mind. Positive-time means across sampling times may be correlated.

The optional mean-profile model `weibull_free` fits P × [1 − exp(−(t/α)^β)] using unweighted nonlinear least squares. P is the plateau in percent, α is the time in minutes to reach about 63.2% of P, and β is dimensionless. The fit requires at least five distinct positive times. It constrains all three parameters to at least 10⁻⁸ and caps P at the larger of 200% and twice the largest observed mean to limit numerical extrapolation. The fit tries starting values of 100% and 1.02, 1.25, and 1.75 times the largest observed mean for P. For each start it initializes β at 1 and α at the observed time closest to the corresponding 63.2% level. It keeps the converged fit with the smallest residual sum of squares.

Diagnostics flag solutions within 1% of a lower bound or 0.1% of the upper bound, predictions below 90% of P throughout the observed time window, and poor local identifiability when the smallest singular value of the Jacobian for relative parameter changes is at most 10⁻⁴ times the largest. These are screening rules that prompt inspection of the fit and sampling design. Lower training RMSE can result from adding a parameter. Report both fits and use residuals, model assumptions, and sampling coverage to interpret them.

Each unit is fitted separately as well. Individual tables record failures, and summaries include n_fitted/n_failed. Percentile intervals for the **mean parameters** bootstrap units with successful fits. Failures introduce selection, so intervals are conditional on the fitted subset. They are not prediction intervals, intrinsic uncertainty intervals for each fit, or proof of mechanism.

Mixed-effects and mechanistic models need additional development. Higuchi/Korsmeyer–Peppas models require justification of the fitting region.

## References

- Moore JW, Flanner HH. Mathematical comparison of dissolution profiles. Pharmaceutical Technology. 1996;20(6):64–74.
- Costa P, Sousa Lobo JM. Modeling and comparison of dissolution profiles. Eur J Pharm Sci. 2001;13(2):123–133. DOI 10.1016/S0928-0987(01)00095-1.
- [FDA: Dissolution Testing of Immediate Release Solid Oral Dosage Forms](https://www.fda.gov/regulatory-information/search-fda-guidance-documents/dissolution-testing-immediate-release-solid-oral-dosage-forms).
- [EMA: Investigation of bioequivalence](https://www.ema.europa.eu/en/investigation-bioequivalence-scientific-guideline).
- [ICH: Quality Guidelines, Q2(R2) and Q14](https://www.ich.org/page/quality-guidelines).
