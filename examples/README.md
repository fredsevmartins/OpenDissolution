# Dissolution demonstration study

This example follows the complete workflow: scientific question → simulated data → validation → profiles → f₂ applicability → uncertainty → kinetics → discussion. **No laboratory data or commercial medicines are involved.**

## Available material

The [second study, from signal to percentage](raw-concentrations.qmd), covers calibration, dilution, and sampling correction, with [ready-to-read HTML](raw-concentrations.html) and a [raw-data dictionary](../data/raw/README.md). From the root, run `Rscript scripts/run_raw_example.R` and `quarto render examples/raw-concentrations.qmd`.

- [Complete HTML report](demonstration.html): download with GitHub's **Raw/Download** control and open in a browser. Figures and styles are embedded; no server is needed.
- [Quarto source](demonstration.qmd): methods, code, computed results, and discussion.
- [Numerical summary](results.csv): full precision, selected times, bootstrap interval, and implemented checks.
- [Comparison figure](figures/profiles.png): overview of all three scenarios.

![Simulated dissolution profiles](figures/profiles.png)

## Results to discuss

| Scenario | f₁ | f₂ | 95% percentile bootstrap interval for f₂ | Implemented checks |
|---|---:|---:|---|---|
| Similar profiles | 4.21 | 78.43 | 67.57–95.15 | Met |
| Slower test | 36.83 | 32.71 | 31.23–34.31 | Met |
| High variability | 8.27 | 62.54 | 38.59–87.97 | Not met: excessive CV |

Factor calculations use 5, 10, 15, 20, and 30 minutes in all three scenarios. Kinetic fits use all seven positive times. The reference is shared across scenarios, so these are not three independent experiments.

Means differ less in the similar scenario than the slower one. In the variable scenario, point-estimate f₂ exceeds 50, but the CV check fails, limiting conventional interpretation. Bootstrap intervals are exploratory throughout and do not establish regulatory acceptance.

## Reproduce

From the repository root, after restoring the reference R environment:

```sh
Rscript scripts/generate_example.R
Rscript tests/run_tests.R
Rscript scripts/run_example.R
quarto render examples/demonstration.qmd
```

The script updates `examples/results.csv` and `examples/figures/profiles.png`. Rendering updates `examples/demonstration.html`. These demonstration artifacts are deliberately version controlled; detailed analysis files go to `outputs/demonstration/`, ignored by Git.

GitHub Actions checks data reproducibility, runs tests, renders reports, and uploads the **dissolution-demonstration** artifact for successful runs. See [Actions](https://github.com/fredsevmartins/OpenDissolution/actions).

## Traceability and limitations

Generation uses seed 20261115, Mersenne–Twister, and individual Weibull curves with variable scale, shape, and plateau. Bootstrap uses seed 2026 and 2,000 resamples of whole units. This profile simulation has no additional analytical noise or sampling correction; input is already cumulative percentage. The separate raw-signal study demonstrates that correction.

Each result directory contains `validated_input.csv`, `input_provenance.csv`, `comparison_times.csv`, kinetic tables, residuals, and `session-info.txt`. HTML records input MD5 hashes and the rendering environment. Hashes identify files, not scientific quality.

Scenarios demonstrate behavior expected by construction. They do not estimate error rates, statistical power, clinical risk, or regulatory performance. Full references and discussion are in the report; the [scientific study plan](../docs/study-plan.md) supports the transition to an actual protocol.
