# Changelog

## Unreleased

- Report f₂ availability independently of the comparison checks. Skip resampling when the nominal f₂ is unavailable and report time selection and CV violations by product.
- Preserve direct readings in dilution simulations and report reasons and counts for rejected draws.
- Add an optional Weibull fit with an estimated plateau for mean profiles and report its diagnostics.
- Preserve dotted identifiers and record the original name, role, and hash of each uploaded input.
- Add optional protocol fields, report vessel-volume discrepancies, show analysis stages, and remove obsolete session exports.
- Add a reproducible synthetic teaching collection with five scenarios, three batch pairs each, noisy analytical signals/calibration, measured profiles and preserved generating truth.
- Document shared references, component seeds, units, simulation assumptions and the distinction between latent truth and measured simulation.
- Add safe generation/reproduction commands, a complete 15-case analysis runner, scenario regression tests and CI artifacts.

## 1.1.0

- Add an experimental validation protocol, case/reference templates, and an independent review record; actual laboratory validation remains pending.
- Compare complete deterministic study metrics with independently prepared reference values and prespecified absolute/relative tolerances.
- Preserve failed comparisons, input/reference/protocol/code snapshots, provenance hashes, and environment evidence without overwriting prior dossiers.
- Add separately implemented Python arithmetic references for synthetic profile and raw workflows, covering 169 and 896 metrics respectively.
- Correct positive machine-roundoff at an exact zero concentration so zero-time CV remains undefined; preserve positive concentrations above the numerical cancellation bound.
- Add verification regression tests, reference-reproduction checks, and dossier artifacts to continuous integration.

## 1.0.2

- Show specific messages for missing profile, sample-signal, or calibration uploads, including unavailable uploaded files and recovery after a failed submission.
- Add mean-profile fits and residual plots for each product to standalone reports, with explicit partial/total fit-failure handling.
- Embed calibration and residual plots and the complete standard-level diagnostic table in raw-mode reports.
- Share diagnostic plotting helpers between reports and the interface; changing the product shown in a diagnostic plot does not invalidate the analysis.
- Namespace inline SVG identifiers and provide accessible figure descriptions so multiple embedded plots render independently.
- Add server, numerical/report, and browser regression coverage for the new workflows. Analytical formulas and input data remain unchanged.

## 1.0.1

- Translate the interface, reports, documentation, code comments, validation messages, and test descriptions into English.
- Regenerate English HTML reports, plots, and example summaries; use English decimal-point presentation.
- Use `Reference`/`Test` example product labels and English scenario identifiers. User-supplied product identifiers remain unchanged.
- Preserve analytical formulas, simulation seeds, and numerical reference values.

## 1.0.0

- Local Shiny interface for user files and examples, with source identification, validation messages, and stale-result invalidation.
- Complete interface, R API, and command-line workflows; decimal-comma CSV import, preserved identifiers, and user HTML reports without Quarto.
- ZIP export with data, audit trail, settings, warnings, and reports.
- Publish result directories only after export is complete; reject nonempty destinations to prevent mixed runs.
- Unit kinetic fits and bootstrap intervals for mean parameters, with explicit fit failures.
- Optional analytical propagation with shared calibration, declared distributions, and rejection accounting.
- R environment recorded in renv.lock and factor cross-checks against disprofas 0.2.1 in five cases.
- User guide, methods, verification evidence, and integration tests.

Scope: local exploratory analysis. This release does not establish scientific validation on actual data, multiplatform qualification, or regulatory suitability.
