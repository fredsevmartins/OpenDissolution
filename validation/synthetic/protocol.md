# Synthetic arithmetic protocol OD-SYNTHETIC-001, version 1

Status: executable software-verification fixture. No experimental observations, independent human approval, or analytical-method validation are represented.

## Prespecified construction

- Two products, one batch `001` each, 12 units `001` to `012`, times 0, 5, 10, 20, 30 min.
- Reference vessel concentrations: 0, 0.1, 0.2, 0.3, 0.4 mg/mL.
- Test vessel concentrations: 0, 0.09, 0.181, 0.2729, 0.36361 mg/mL.
- Each curve is multiplied by `1 + (unit_index - 6.5) * 0.001`; mean multiplier is 1.
- Dose 100 mg, vessel 100 mL, withdrawal 10 mL, immediate replacement with drug-free medium, dilution factor 2.
- Calibration: `signal = 2 + 3 * concentration`, concentrations 0, 1, 2, 3 mg/mL, two readings per level with errors -0.01 and +0.01 AU. Balanced errors give intercept 2, slope 3, SSE 0.0008, residual degrees of freedom 6.

These concentrations are arithmetic examples, not a realistic assay specification. At a 100 mg dose, percentages equal cumulative mass in mg. Mean corrected percentages are Reference: 0, 10, 21, 33, 46; Test: 0, 9, 19, 30, 42. At Reference 10 min: vessel mass 20 mg plus 1 mg previously withdrawn gives 21%; the current withdrawal is excluded. The reference generator uses no R functions, project outputs, external packages, or random values.

## Acceptance criteria

Compare every metric in both complete reference tables. Counts, eligibility, and selected-time indicators require exact agreement. All other finite numbers use absolute tolerance 1e-9 plus relative tolerance 1e-10 times the magnitude of the reference. CV at zero is explicitly `NA` and must remain undefined. These are numerical fixture tolerances, not laboratory acceptance limits. All four positive times are used; variability is below the implemented CV limits. No point exceeds 85%; the existing boundary tests cover that selection branch.

Formula checks cover pointwise percentages, summary statistics, f1/f2, time selection, calibration coefficients/metrics, inverse calibration, dilution, and sequential mass balance. Bootstrap intervals, kinetic estimates, and uncertainty propagation are outside this protocol's numerical acceptance scope. The current models can fail on these nearly linear profiles; inspect the exported statuses without treating those fits as protocol endpoints.

## Reproduction and review

Run `python3 validation/synthetic/generate_reference.py` from the repository root and confirm no fixture changes. Run the two DCF cases using the instructions in `validation/README.md`. Investigate any mismatch before changing reference values or tolerances. A passing result establishes agreement with the stated arithmetic only. See `docs/scientific-validation-protocol.md` for the separate experimental protocol and review requirements.
