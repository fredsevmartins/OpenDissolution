"""Independent synthetic arithmetic reference; standard-library Python, no R calls.

This file never imports OpenDissolution or reads its calculated outputs.
Run from any directory. Generated CSV files are version controlled.
"""
import csv
import math
from pathlib import Path
import statistics

ROOT = Path(__file__).resolve().parent
KEYS = ["section", "product", "batch", "unit", "time_min", "metric"]
NUMERIC_ATOL = 1e-9
NUMERIC_RTOL = 1e-10


def write_csv(name, columns, rows):
    with (ROOT / name).open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=columns, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def reference(section, metric, value, **context):
    exact = metric in {"n", "used", "eligible", "n_reference", "n_test"}
    return dict.fromkeys(KEYS, "") | {
        "section": section, "metric": metric, "value": "NA" if value is None else value,
        "abs_tolerance": 0 if exact else NUMERIC_ATOL,
        "rel_tolerance": 0 if exact else NUMERIC_RTOL,
    } | context


def main():
    # Known line y = 2 + 3*x with balanced +/- 0.01 replicate errors.
    standards = [dict(concentration_mg_ml=x, signal=2 + 3*x + error)
                 for x in (0, 1, 2, 3) for error in (-0.01, 0.01)]
    profiles, samples, raw_expected = [], [], []
    times = (0, 5, 10, 20, 30)
    # Vessel concentrations and corrected cumulative percentages, hand-calculable.
    concentrations = {"Reference": (0, 0.1, 0.2, 0.3, 0.4),
                      "Test": (0, 0.09, 0.181, 0.2729, 0.36361)}
    for product, curve in concentrations.items():
        for index in range(1, 13):
            unit = f"{index:03d}"  # Leading zeros must survive the R workflow.
            multiplier = 1 + (index - 6.5) * 0.001
            removed = 0.0
            for time, nominal in zip(times, curve):
                vessel = nominal * multiplier
                aliquot = vessel / 2
                mass = vessel * 100
                cumulative = mass + removed
                context = dict(product=product, batch="001", unit=unit, time_min=time)
                profiles.append(context | dict(percent=cumulative))  # dose = 100 mg
                samples.append(context | dict(signal=2 + 3*aliquot, dilution_factor=2,
                    sample_volume_ml=10, vessel_volume_ml=100, dose_mg=100,
                    sampling_mode="replacement"))
                for metric, value in dict(aliquot_concentration_mg_ml=aliquot,
                        vessel_concentration_mg_ml=vessel, mass_in_vessel_mg=mass,
                        removed_before_mg=removed, cumulative_mass_mg=cumulative,
                        percent=cumulative).items():
                    raw_expected.append(reference("quantification", metric, value, **context))
                removed += vessel * 10  # Current withdrawal affects subsequent times only.

    expected, means = [], {}
    for product in concentrations:
        means[product] = []
        for time in times:
            values = [row["percent"] for row in profiles
                      if row["product"] == product and row["time_min"] == time]
            mean, sd = statistics.mean(values), statistics.stdev(values)
            means[product].append(mean)
            for metric, value in dict(n=12, mean=mean, sd=sd,
                                     cv=100*sd/mean if mean else None).items():
                expected.append(reference("summary", metric, value,
                                          product=product, batch="001", time_min=time))
    for row in profiles:
        expected.append(reference("profile", "percent", row["percent"],
                                  **{key: row[key] for key in ("product", "batch", "unit", "time_min")}))
    # All four positive times are selected: neither mean approaches 85%.
    r, t = means["Reference"][1:], means["Test"][1:]
    squared_difference = sum((x-y)**2 for x, y in zip(r, t)) / len(r)
    factors = dict(f1=100*sum(abs(x-y) for x, y in zip(r, t))/sum(r),
                   f2=50*math.log10(100/math.sqrt(1+squared_difference)),
                   eligible=1, n_reference=12, n_test=12)
    expected.extend(reference("comparison", key, value) for key, value in factors.items())
    expected.extend(reference("selection", "used", 1, time_min=time) for time in times[1:])

    # Balanced errors are orthogonal to intercept and slope: coefficients exactly 2, 3.
    signals = [row["signal"] for row in standards]
    sse = 8 * 0.01**2
    sst = sum((y-statistics.mean(signals))**2 for y in signals)
    calibration = dict(intercept=2, slope=3, r_squared=1-sse/sst,
                       residual_sd=math.sqrt(sse/6), n=8,
                       concentration_min=0, concentration_max=3)
    raw_expected.extend(reference("calibration", key, value) for key, value in calibration.items())
    write_csv("profiles.csv", ["product", "batch", "unit", "time_min", "percent"], profiles)
    write_csv("samples.csv", ["product", "batch", "unit", "time_min", "signal", "dilution_factor",
        "sample_volume_ml", "vessel_volume_ml", "dose_mg", "sampling_mode"], samples)
    write_csv("calibration.csv", ["concentration_mg_ml", "signal"], standards)
    columns = KEYS + ["value", "abs_tolerance", "rel_tolerance"]
    write_csv("expected-profiles.csv", columns, expected)
    write_csv("expected-raw.csv", columns, expected + raw_expected)
    print(f"Synthetic reference: {len(expected)} profile metrics; {len(expected + raw_expected)} raw metrics.")


if __name__ == "__main__":
    main()
