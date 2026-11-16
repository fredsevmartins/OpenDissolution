# Data

Each of the three top-level example CSVs contains **192 entirely simulated observations**: two fictitious products, 12 units per product, and eight time points.

The larger [`synthetic/` collection](synthetic/README.md) provides 15 cases covering five scenarios and three batch pairs, with 3,240 profile rows and matching analytical signals, calibration, latent curves and generating parameters. Its reference observations are explicitly shared across scenarios within each batch pair.

| File | Simulated test product |
|---|---|
| `example_profiles.csv` | Release rate close to the reference |
| `example_slow.csv` | Slower release |
| `example_variable.csv` | Greater between-unit dispersion |

The reference is identical across the three files. Batch identifiers begin with `SIM-` and do not identify actual medicines. Time points are 0, 5, 10, 15, 20, 30, 45, and 60 minutes. Product labels are `Reference` and `Test`.

Reproducible generation is in `scripts/generate_example.R`, seed 20261115, using Weibull curves with individual variation in scale, shape, and plateau. No additional analytical noise is included. Parameters and distributions are documented in the [demonstration report](../examples/demonstration.qmd).

Variability is constructed, not calibrated against a real experiment. Results do not establish medicine performance. Basic profile input expects corrected cumulative percentages, not raw concentrations; see `raw/` for the analytical-signal workflow.
