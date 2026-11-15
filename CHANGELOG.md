# Changelog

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
