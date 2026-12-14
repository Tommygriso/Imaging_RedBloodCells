"""Checks that the steps in macro_steps give the same results as the main macro.

The steps repeat the segmentation of macros/rbc_pipeline.ijm. This script compares their
outputs with the results of the main macro in macro_results/train (the images in
macro_steps/images all come from the training set):
  - step 1: peak of the green channel                  <-> summary.csv (bg_peak_green)
  - step 2: Otsu threshold and median area             <-> summary.csv
  - step 4: cells, cells on the edge and on the fiber  <-> summary.csv
  - step 5: each label (cell, snapped, outcome)        <-> labels.csv
  - step 6: class, reason and problems of each cell    <-> cells_all.csv
  - step 7: all the descriptors of each cell           <-> cells_all.csv

Run it from the main project folder, after running the steps:
    python3 macro_steps/verify.py
If something does not match, the main macro and the steps no longer do the same thing.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

STEPS = Path(__file__).resolve().parent
RESULTS = STEPS.parent / "macro_results" / "train"
REASONS = ["unlabeled", "class_10", "merged", "edge", "fiber", "snapped"]
DESCRIPTORS = ["X", "Y", "Area", "Perimeter", "EquivDiam", "Feret", "MinFeret", "Formfactor", "Roundness",
               "AspectRatio", "Convexity", "Solidity", "Compactness", "Mean", "StdDev", "Skew", "Roughness",
               "Uniformity", "Entropy", "CenterRatio", "FDdev"] + \
              [f"FDp{u}" for u in range(2, 9)] + [f"FDm{u}" for u in range(1, 9)]


def read_info(path):
    """Lines 'key = value   (explanation)' -> dictionary."""
    d = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if " = " in line and not line.startswith(" "):
            k, v = line.split(" = ", 1)
            d[k.strip()] = v.split("   (")[0].split(" (")[0].strip()
    return d


def main():
    summary = pd.read_csv(RESULTS / "summary.csv")
    labels = pd.read_csv(RESULTS / "labels.csv")
    cells = pd.read_csv(RESULTS / "cells_all.csv")
    for df in (summary, labels, cells):
        df["image"] = df["image"].astype(str)

    images = sorted(p.stem for p in (STEPS / "images").glob("*.jpg"))
    errors = []

    def check(name, ok, detail=""):
        print(f"  {'ok ' if ok else 'NO '} {name}" + (f": {detail}" if detail and not ok else ""))
        if not ok:
            errors.append(f"{img}: {name}")

    for img in images:
        print(f"Image {img}")
        s = summary[summary.image == img]
        if s.empty:
            print("  (not in the training results: nothing to compare)")
            continue
        s = s.iloc[0]
        out = lambda n: STEPS / f"step_{n}" / "output"

        i1 = read_info(out(1) / f"{img}_step1_info.txt")
        check("step 1, peak of the green channel", int(i1["green_peak"]) == s.bg_peak_green)
        i2 = read_info(out(2) / f"{img}_step2_info.txt")
        check("step 2, Otsu threshold", int(i2["otsu_threshold"]) == s.otsu_threshold)
        check("step 2, median area", int(float(i2["median_area_px"])) == s.median_area_px)
        i4 = read_info(out(4) / f"{img}_step4_info.txt")
        check("step 4, number of cells", int(i4["objects_kept"]) == s.n_cells)
        check("step 4, cells on the edge", int(i4["cells_on_edge"]) == s.n_cells_edge)
        check("step 4, cells on the fiber", int(i4["cells_on_fiber"]) == s.n_cells_fiber)

        e5 = pd.read_csv(out(5) / f"{img}_step5_labels.csv")
        l = labels[labels.image == img].reset_index(drop=True)
        ok = len(e5) == len(l) and (e5.x.values == l.x.values).all() and (e5.y.values == l.y.values).all() \
            and (e5["class"].values == l["class"].values).all() and (e5.snapped.values == l.snapped.values).all() \
            and (e5.outcome.values == l.outcome.values).all() \
            and np.array_equal(e5.cell.fillna(0).values, l.cell.fillna(0).values)
        check(f"step 5, {len(e5)} labels (cell, snapped, outcome)", ok)

        m6 = pd.read_csv(out(6) / f"{img}_step6_discard_reasons.csv")
        c = cells[cells.image == img].sort_values("cell").reset_index(drop=True)
        macro_reason = c.reason.fillna("good").replace("", "good").values
        ok = len(m6) == len(c) and (m6.cell.values == c.cell.values).all() \
            and (m6["class"].values == c["class"].values).all() and (m6.reason.values == macro_reason).all() \
            and all((m6[k].values == c[k].values).all() for k in REASONS)
        check(f"step 6, {len(m6)} cells (class, reason, problems)", ok)

        d7 = pd.read_csv(out(7) / f"{img}_step7_descriptors.csv")
        ok = len(d7) == len(c)
        worst = ""
        if ok:
            diff = np.abs(d7[DESCRIPTORS].values - c[DESCRIPTORS].values)
            tol = 1e-3 * np.maximum(1, np.abs(c[DESCRIPTORS].values))   # the macro writes 2-5 decimals
            ok = bool((diff <= tol).all())
            j = np.unravel_index(np.argmax(diff / tol), diff.shape)
            worst = f"{DESCRIPTORS[j[1]]} of cell {j[0] + 1}: {d7[DESCRIPTORS].values[j]} vs {c[DESCRIPTORS].values[j]}"
        check(f"step 7, {len(DESCRIPTORS)} descriptors of {len(d7)} cells", ok, worst)

    print()
    if errors:
        print("WARNING: the steps do not match the main macro in:")
        for e in errors:
            print("  -", e)
        sys.exit(1)
    print("Everything matches: the steps do exactly what the main macro does.")


if __name__ == "__main__":
    main()
