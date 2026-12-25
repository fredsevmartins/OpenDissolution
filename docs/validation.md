# Verification evidence

## Experimental validation preparation

The [experimental protocol](scientific-validation-protocol.md) and [executable dossier workflow](../validation/README.md) provide prespecified acceptance, reference provenance, deviation handling and independent review templates. No actual experimental dataset has been supplied; experimental validation is pending.

The new synthetic references use a separate Python implementation, known calibration coefficients and hand-calculable mass-balance checkpoints. Complete profile and raw comparisons cover 169 and 896 deterministic metrics. Normal verification tests also check malformed/incomplete references, explicit undefined values, exact identifiers, numerical discrepancy retention, CLI failure status and evidence integrity. These checks do not validate analytical methods, kinetics, bootstrap acceptance or regulatory applicability.

## Independent numerical cross-check

`tests/fixtures/reference_profiles.csv` contains five small synthetic cases: identity, constant difference, slower test, crossing profiles, and a small difference. External values in `reference_results.csv` were calculated by executing **disprofas 0.2.1** from CRAN, without copying its implementation into this project.

`use_ema="ignore"` compares factors at the **same supplied time points**. This checks f₁/f₂ formulas, not equivalence of time-selection or applicability rules. Absolute differences were below 10⁻¹⁰ for all five cases. The constant ten-point difference case gives f₂ approximately 49.89197.

Source: [CRAN disprofas](https://cran.r-project.org/package=disprofas); original archive `disprofas_0.2.1.tar.gz`, MD5 `e82abab75a83d01c46a20779bf75c693`. The package is needed only for this development check, not the interface or analysis.

Repeat the cross-check in a separate environment with disprofas 0.2.1 installed:

```sh
RENV_CONFIG_AUTOLOADER_ENABLED=false Rscript scripts/verify_reference.R
```

The script checks the version and compares the external package, stored values, and project factors. Normal tests use recorded reference values and do not require disprofas. This is not validation against laboratory experiments, clinical data, or a certified reference dataset.

## Other checks

- Manual f₁/f₂, withdrawal-correction, and inverse-calibration calculations.
- Rejection of incomplete grids, duplicates, missing data, extrapolation, and incompatible protocols.
- Parameter recovery from known curves and recording of unit-fit failures.
- Reconstruction of source profiles from synthetic signals within the introduced error.
- Uncertainty propagation: zero-source case matches nominal values; shared dose preserves temporal dependence; rejected draws remain visible; seeds reproduce results and preserve session RNG.
- Decimal-comma CSV and identifiers such as `001`.
- User-content escaping in HTML, ZIP generation, uploads, invalid inputs, and stale-result invalidation.
- Complete output publication without overwriting nonempty destinations or leaving partial analyses.
- Specific missing-upload errors, recovery after supplying files, and view-only diagnostic selection without stale-result invalidation.
- Standalone diagnostic figures with unique SVG identifiers, valid internal references, escaped captions, and partial/total fit-failure handling.
- Explicit f₂ unavailability and empty bootstrap exports for zero reference profiles. Time-selection and variability tests include the exact 85%, 20%, and 10% boundaries.
- Dilution uncertainty on mixed direct and diluted readings, including the 10% rejection boundary and explicit counts when propagation stops.
- Optional Weibull plateau recovery, fit diagnostics for short or poorly identified curves, and comparison across the three reduced-plateau synthetic batches.
- Preservation of dotted and zero-padded identifiers, original upload names and hashes, structured protocol fields and volume discrepancies. Shiny tests cover obsolete output cleanup and the browser suite exercises independent sessions and ZIP downloads.

## Run checks

```sh
Rscript tests/run_tests.R
Rscript tests/test_product.R
Rscript tests/test_app.R
Rscript tests/test_verification.R
```

Automation restores `renv.lock`, runs tests, checks simulated CSV reproduction, exercises both user workflows, renders the Quarto reports, and tests the application in a browser. The remote run associated with a commit is the final automation evidence.

Reference environment: Linux, R 4.5.0, Quarto 1.11.9. R dependencies are recorded in `renv.lock` from installed packages. Restore in a clean environment is checked in Actions. Windows/macOS qualification and complete regulatory/metrological validation have not been performed.
