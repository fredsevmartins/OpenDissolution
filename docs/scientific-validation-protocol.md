# Experimental validation protocol

Status: protocol framework for planning and execution. No experimental study has been supplied or completed. The included executable cases contain synthetic data only.

## Objective and scope

Assess numerical accuracy and fitness for the declared dissolution-study use, using anonymized laboratory observations and independently calculated reference results. Separate software verification, analytical-method validation, experimental interpretation, and any regulatory assessment. Numerical agreement alone cannot establish the other three.

The first executable comparison covers corrected percentages for every unit/time; mean, sample SD, CV and unit counts; f1/f2 and implemented eligibility; positive-time selection; and, in raw mode, calibration metrics, inverse calibration, dilution, and withdrawal mass balance. Bootstrap, kinetic fits and analytical propagation remain exported exploratory analyses outside this protocol's numerical acceptance scope. Their scientific validation requires separate prespecified methods and reference evidence.

## 1. Define and freeze the study

Assign a protocol ID, revision, case IDs, intended use, investigator, independent reference calculator, reviewer, and approval date before evaluating the software results. Use the [case/protocol/review templates](../validation/templates/). Keep laboratory files in a local ignored folder such as `outputs/experimental-case/`; publish only data authorized for public release.

Document at least:

| Area | Required record |
|---|---|
| Product | Release type, active ingredient, labeled dose, anonymized batch IDs, formulation context, number of units |
| Dissolution | Apparatus, agitation rate, medium composition/pH, vessel volume, temperature, sampling times, sink-condition justification |
| Sampling | Withdrawn volumes at every time, replacement procedure, homogenization assumptions, filters, dilution/preparation records |
| Analytical method | Instrument/method version, calibration standards and replicates, range, assay suitability, blank treatment, precision, stability |
| Design | Reference/test direction, one batch per product, planned exclusions, missing-data procedure, comparison endpoint and scientific rationale |
| Applicability | Product-specific guidance and version, scientific conditions beyond software checks, planned interpretation when f2 checks fail |

The current raw workflow requires immediate replacement with drug-free medium, constant vessel volume and dose within a unit, and calibration without extrapolation. If the experiment differs, record the incompatibility and stop that workflow. Do not relabel the design to make it fit. Prespecify at least 12 units per product when assessing the implemented conventional f2 checks; this is a software condition, not a universal study-size recommendation.

## 2. Prepare an independent reference

Preserve the original laboratory export and document every transformation into the CSV schema. Use a reviewed worksheet, a separately implemented calculation, or an appropriate independent tool with recorded version. Do not derive `expected.csv` from OpenDissolution outputs. Retain the worksheet/formulas or calculation script and reviewer observations as `Reference-Evidence`.

Use the same reference direction and supplied time grid. Independently verify which positive times the software's conservative rule should select, including the first time either mean exceeds 85%. Separately assess whether that rule and all experimental conditions suit the intended use. Agreement with the implementation's rule does not establish regulatory applicability.

Manually trace at least one unit through the full raw calculation:

1. Estimate the free-intercept calibration line and inspect standard residuals.
2. Invert signal to aliquot concentration in mg/mL; apply the dilution factor.
3. Calculate vessel mass and the sum of mass removed at **previous** collections.
4. Divide cumulative mass by dose and multiply by 100.
5. Confirm grouping and order across products, batches, units, and times.

The synthetic reference gives an inspectable arithmetic example of this sequence. It is a separately implemented calculation, with no claim of independent human approval.

## 3. Prespecify acceptance criteria

Record `abs_tolerance` and `rel_tolerance` for every reference metric before comparing results. The executable rule is:

`abs(actual - expected) <= abs_tolerance + rel_tolerance * abs(expected)`

Choose tolerances from reference precision, stored input precision, units, numerical conditioning, and the intended scientific decision. Document the justification by metric family. Synthetic fixture tolerances are computational checks and must not be adopted as laboratory acceptance limits. Counts, selection, and eligibility should normally require exact agreement. Near a decision boundary, investigate sensitivity rather than widening tolerances.

Undefined statistics use explicit `NA`; a finite value, including zero, cannot substitute for undefined CV. All expected and actual metric keys must be present exactly once. Missing, extra, duplicated or empty references cannot produce a successful complete comparison. Freeze inputs, reference calculations, tolerances, protocol and evidence together, using a dated version under the study's document-control process. Runtime hashes detect file changes but do not prove when criteria were approved or who approved them.

## 4. Execute and investigate

Run the documented [validation command](../validation/README.md) in the restored R environment, using a new output directory. Archive the complete dossier, including input/reference/protocol/code snapshots, file hashes, calculated metrics, numerical comparison, original analysis reports, environment, and warnings.

Review every mismatch and any missing/extra key. Classify the cause: source transcription, independent reference error, different time-selection/SD convention, software defect, unsupported experiment, or unresolved discrepancy. Preserve the initial failed dossier. Record corrective action, revised document versions and rationale before rerunning into a new folder. Never edit the previous evidence in place or relax tolerances solely to achieve agreement.

Inspect plots, raw-data plausibility, calibration residuals, individual units, warnings and exclusions even when all numerical rows agree. Calibration R-squared and f2 thresholds do not substitute for those assessments. Repeat execution for deterministic metrics; investigate environment or ordering differences. Additional cases should cover the intended operating range and laboratory variability, with near-threshold, high-variability and unsupported-input cases chosen before interpreting their results.

## 5. Independent review and release decision

Complete the review record with protocol/case versions, dataset provenance, reference author/tool, tolerance rationale, software version, dossier location, deviations, remaining limitations, reviewer/date and investigator's decision. The automation records numerical agreement only; it does not sign this decision.

Use explicit outcomes: **accepted for the stated scope**, **rejected**, or **inconclusive**. Require complete comparisons, resolved deviations, suitable analytical and experimental methods, and documented independent review for an experimental validation claim. Limit that claim to the evaluated product/design/method, software version and environment. New models, calibration methods, platform changes or sampling designs require impact assessment and appropriate revalidation.

Until real data, independent references and review are available, the project status remains **synthetic verification completed; experimental validation pending**. Current statistical and methodological references are listed in the [study plan](study-plan.md); the study owner must identify the applicable versions for the actual product and jurisdiction.
