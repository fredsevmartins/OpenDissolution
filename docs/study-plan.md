# Scientific study plan

Define whether the objective is to compare formulations/batches, study kinetics, or develop a discriminating method. Record release type, active ingredient, dose, solubility, and biopharmaceutical context. Do not automatically transfer criteria between immediate- and modified-release products.

## Planning

1. Prespecify apparatus, medium, sink conditions, agitation, volume, temperature, time points, and units.
2. Document batches, preparation, calibration, analytical method, stability, and filters.
3. Preserve raw concentrations, dilution factors, and withdrawn/replacement volumes. The basic profile input is corrected percentage; raw-signal mode retains its quantification audit.
4. Select criteria before observing results and justify exclusions.
5. Inspect individual units, variability, and anomalies before interpreting means.

## Further scientific development

Start an experimental study using the [validation protocol](scientific-validation-protocol.md), [case templates and dossier workflow](../validation/README.md). Freeze the design and independent reference before comparing results; keep experimental acceptance and reviewer sign-off separate from automated numerical agreement. Included executable cases are synthetic, and laboratory validation remains pending.

The application provides a Shiny interface, unit kinetics, an optional Weibull model with an estimated mean-profile plateau, external numerical cross-checks, and optional analytical propagation. See the methods and user guide. Once the actual design is defined, assess spreadsheet import, mixed effects, and robustness on experimental data. Higuchi and Korsmeyer–Peppas require a justified fitting region.

## Initial references

- Moore JW, Flanner HH. Mathematical comparison of dissolution profiles. Pharmaceutical Technology. 1996;20(6):64–74.
- FDA. [Dissolution Testing of Immediate Release Solid Oral Dosage Forms](https://www.fda.gov/regulatory-information/search-fda-guidance-documents/dissolution-testing-immediate-release-solid-oral-dosage-forms), 1997. Check applicability and updates.
- EMA. [Guideline on the investigation of bioequivalence](https://www.ema.europa.eu/en/investigation-bioequivalence-scientific-guideline). Consult the relevant version and appendices.
- ANVISA. [Legislation portal](https://www.gov.br/anvisa/pt-br/assuntos/regulamentacao/legislacao). Identify the current standard for the product and objective before defining criteria.
- Costa P, Sousa Lobo JM. Modeling and comparison of dissolution profiles. European Journal of Pharmaceutical Sciences. 2001;13(2):123–133. [DOI](https://doi.org/10.1016/S0928-0987(01)00095-1).

The implementation does not claim complete compliance with these sources. Its conservative 85% selection is explicit in the README, and its percentile bootstrap is exploratory rather than a regulatory acceptance rule.
