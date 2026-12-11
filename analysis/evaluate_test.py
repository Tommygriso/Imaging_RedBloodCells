# =====================================================================
#  TEST-SET EVALUATION OF THE LOGISTIC REGRESSION
#
#  Applies the model built on the training set to the test set, WITHOUT
#  learning anything from the test set:
#   1. reads logistic_model.json (means, standard deviations, weights,
#      intercepts and unknown threshold, all computed on the training set);
#   2. reads the descriptors of the test cells (macro_results/test/cells_all.csv,
#      written by macros/rbc_pipeline.ijm run on the test images);
#   3. standardises the descriptors with the TRAINING means and standard
#      deviations, computes the probabilities of the 12 classes and assigns each
#      cell to the most probable class, or to "unknown" if the highest
#      probability is below the threshold;
#   4. only at the end compares with the Chula labels (macro_results/test/labels.csv).
#
#  Rules (README.md, section "Test-phase rules"), for each Chula label of classes 0-12:
#   - excluded if its cell touches the image edge or the fiber;
#   - "not found" if it falls in no cell, not even within 5 px;
#   - "merged" if its cell contains other labels;
#   - otherwise "found" (snapped included): the cell is classified.
#  Class 10 labels are a control: they do not enter the efficiencies; we count
#  how many end up as unknown, and if they are assigned to a class they count
#  as errors in the purity of that class.
#
#  Definitions (summed over all images, for each class):
#   segmentation efficiency   = found / labels (excluded labels left out)
#   identification efficiency = correct / found
#   total efficiency          = correct / labels
#   purity = correct / found labels (of any class, class 10 included)
#            assigned to that class
#
#  Requires: Python 3 with pandas and numpy.
#  Usage:    python3 analysis/evaluate_test.py
#            (options: --test folder with cells_all.csv and labels.csv,
#                      --model path of logistic_model.json, --out folder)
#  Output in analysis_results/test/:
#     per_label_results.csv   one row per Chula label: true class, outcome,
#                             assigned class and its probability, probability
#                             of the true class, second most probable class
#     test_performance.csv    efficiencies and purity per class
#     migration_matrix.csv    rows = true class, columns = assigned class,
#                             "unknown", "not found", "merged"
#     test_summary.txt        all of the above in readable form, plus the
#                             checks on class 10 and on the probabilities
# =====================================================================

import argparse
import json
from pathlib import Path

import numpy as np
import pandas as pd

CLASS_NAMES = {
    0: "Normal", 1: "Macrocyte", 2: "Microcyte", 3: "Spherocyte",
    4: "Target cell", 5: "Stomatocyte", 6: "Ovalocyte", 7: "Teardrop",
    8: "Burr cell", 9: "Schistocyte", 10: "Uncategorised", 11: "Hypochromia",
    12: "Elliptocyte",
}
CONTROL_ROW = "10 Uncategorised (control)"
FOUND = ["correct", "wrong class", "unknown"]   # outcomes of a found label of classes 0-12


def name(c):
    return f"{c} {CLASS_NAMES[c]}" if c in CLASS_NAMES else "unknown"


def probabilities(model, cells):
    """Matrix (cells x classes) of the probabilities, with the training means, std. devs. and weights."""
    X = cells[model["descriptors"]].to_numpy(float)
    Z = (X - np.array(model["mean"])) / np.array(model["std"])
    S = Z @ np.array(model["weights"]).T + np.array(model["intercepts"])
    S -= S.max(axis=1, keepdims=True)
    P = np.exp(S)
    return P / P.sum(axis=1, keepdims=True)


def rel_path(path, root):
    """Path relative to the project folder, if inside it (so the summary does not depend on the computer)."""
    try:
        return str(Path(path).resolve().relative_to(root))
    except ValueError:
        return str(path)


def main():
    here = Path(__file__).resolve().parent
    root = here.parent
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", default=str(root / "macro_results" / "test"))
    ap.add_argument("--model", default=str(root / "analysis_results" / "train" / "logistic_model.json"))
    ap.add_argument("--out", default=str(root / "analysis_results" / "test"))
    a = ap.parse_args()
    test, out = Path(a.test), Path(a.out)
    for f in ("cells_all.csv", "labels.csv"):
        if not (test / f).exists():
            raise SystemExit(f"ERROR: {test / f} not found. Run the macro on the test images first.")
    out.mkdir(parents=True, exist_ok=True)

    model = json.load(open(a.model))
    classes = model["classes"]
    threshold = model["unknown_threshold"]

    # 1) classification of all segmented test cells
    cells = pd.read_csv(test / "cells_all.csv")
    cells["Convexity"] = cells["Convexity"].clip(upper=1.0)
    P = probabilities(model, cells)
    order = np.argsort(-P, axis=1)
    c_arr = np.array(classes)
    cells["p_max"] = P[np.arange(len(P)), order[:, 0]]
    cells["assigned"] = np.where(cells["p_max"] >= threshold, c_arr[order[:, 0]], -1)
    cells["second"] = c_arr[order[:, 1]]
    cells["p_second"] = P[np.arange(len(P)), order[:, 1]]
    prob = pd.DataFrame(P, columns=classes)

    # 2) outcome of each Chula label
    lab = pd.read_csv(test / "labels.csv")
    lab = lab[lab["class"].between(0, 12)].reset_index(drop=True)
    idx = cells.reset_index().set_index(["image", "cell"])["index"]
    rows = []
    for _, r in lab.iterrows():
        c = int(r["class"])
        base = {"image": int(r.image), "x": int(r.x), "y": int(r.y), "true_class": c,
                "true_class_name": CLASS_NAMES[c], "snapped": int(r.snapped), "cell": "",
                "assigned_class": "", "prob_assigned": np.nan, "prob_true_class": np.nan,
                "second_class": "", "prob_second": np.nan}
        if pd.isna(r.cell):
            rows.append({**base, "outcome": "not found"}); continue
        k = idx[(int(r.image), int(r.cell))]
        cl = cells.loc[k]
        base["cell"] = int(r.cell)
        if cl["edge"] == 1:
            rows.append({**base, "outcome": "excluded (edge)"}); continue
        if cl["fiber"] == 1:
            rows.append({**base, "outcome": "excluded (fiber)"}); continue
        if cl["merged"] == 1:
            rows.append({**base, "outcome": "merged"}); continue
        ass = int(cl["assigned"])
        base.update({"assigned_class": ass, "prob_assigned": round(float(cl["p_max"]), 4),
                     "second_class": int(cl["second"]), "prob_second": round(float(cl["p_second"]), 4)})
        if c in classes:
            base["prob_true_class"] = round(float(prob.loc[k, c]), 4)
        if ass == -1:
            outcome = "unknown"
        elif c == 10:
            outcome = "class 10 assigned to a class"
        elif ass == c:
            outcome = "correct"
        else:
            outcome = "wrong class"
        rows.append({**base, "outcome": outcome})
    R = pd.DataFrame(rows)
    R.to_csv(out / "per_label_results.csv", index=False)

    # 3) performance per class
    valid = R[~R["outcome"].str.startswith("excluded")]
    all_found = valid[valid["outcome"].isin(FOUND + ["class 10 assigned to a class"])]
    perf = []
    for c in classes:
        v = valid[valid.true_class == c]
        n = len(v)
        found = v["outcome"].isin(FOUND).sum()
        correct = (v["outcome"] == "correct").sum()
        assigned = (all_found["assigned_class"] == c).sum()
        perf.append({
            "class": name(c), "labels": n,
            "not_found": (v["outcome"] == "not found").sum(), "merged": (v["outcome"] == "merged").sum(),
            "found": found, "correct": correct, "unknown": (v["outcome"] == "unknown").sum(),
            "assigned_to_class": assigned,
            "seg_efficiency": found / n if n else np.nan,
            "id_efficiency": correct / found if found else np.nan,
            "total_efficiency": correct / n if n else np.nan,
            "purity": correct / assigned if assigned else np.nan,
        })
    perf = pd.DataFrame(perf)
    perf.round(4).to_csv(out / "test_performance.csv", index=False)

    # 4) migration matrix: rows = true class (plus class 10 as the control)
    def column(o, c):
        if o in ("not found", "merged"):
            return o
        return "unknown" if c == -1 else name(int(c))
    vv = valid.copy()
    # "" (no assigned class) only occurs for "not found" and "merged", handled above
    vv["assigned"] = [column(o, c) for o, c in zip(vv["outcome"], vv["assigned_class"])]
    row_names = [name(c) for c in classes] + [CONTROL_ROW]
    vv["true_class"] = [name(c) if c in classes else CONTROL_ROW for c in vv.true_class]
    col_names = [name(c) for c in classes] + ["unknown", "not found", "merged"]
    mig = pd.crosstab(vv["true_class"], vv["assigned"]).reindex(index=row_names, columns=col_names, fill_value=0)
    mig.to_csv(out / "migration_matrix.csv")

    # 5) readable summary
    pct = lambda x: "-" if pd.isna(x) else f"{100 * x:.1f}%"
    t = ["TEST RESULTS - logistic regression", "",
         f"Model: {rel_path(a.model, root)} (built on the training set, applied unchanged)",
         f"Unknown threshold: {threshold}",
         f"Chula labels of classes 0-12 in the test set: {len(R)}; excluded: edge {(R.outcome == 'excluded (edge)').sum()}, "
         f"fiber {(R.outcome == 'excluded (fiber)').sum()}; evaluated: {len(valid)}.", "",
         "EFFICIENCY AND PURITY PER CLASS", "",
         f"{'Class':<18}{'labels':>7}{'not f.':>8}{'merged':>7}{'found':>8}{'correct':>9}{'unkn.':>7}"
         f"{'seg.':>8}{'ident.':>8}{'total':>8}{'purity':>9}"]
    for _, r in perf.iterrows():
        t.append(f"{r['class']:<18}{r.labels:>7}{r.not_found:>8}{r.merged:>7}{r.found:>8}{r.correct:>9}{r.unknown:>7}"
                 f"{pct(r.seg_efficiency):>8}{pct(r.id_efficiency):>8}{pct(r.total_efficiency):>8}{pct(r.purity):>9}")
    t.append(f"{'Mean over the classes':<64}{pct(perf.seg_efficiency.mean()):>8}{pct(perf.id_efficiency.mean()):>8}"
             f"{pct(perf.total_efficiency.mean()):>8}{pct(perf.purity.mean()):>9}")
    tot = perf[["labels", "found", "correct"]].sum()
    t.append(f"{'All labels':<64}{pct(tot.found / tot.labels):>8}{pct(tot.correct / tot.found):>8}"
             f"{pct(tot.correct / tot.labels):>8}")
    t += ["", "seg. = found / labels;  ident. = correct / found;  total = correct / labels;",
          "purity = correct / found cells assigned to the class (class 10 included).", ""]

    c10 = valid[valid.true_class == 10]
    c10f = c10[c10["outcome"].isin(["unknown", "class 10 assigned to a class"])]
    t += ["CHECK ON CLASS 10 (uncategorised)", "",
          f"Class 10 labels evaluated: {len(c10)}; not found or merged: {len(c10) - len(c10f)}; found: {len(c10f)}.",
          f"Of those found, unknown: {(c10f.outcome == 'unknown').sum()}"
          + (f" ({pct((c10f.outcome == 'unknown').mean())})" if len(c10f) else "")
          + f"; assigned to a class: {(c10f.outcome != 'unknown').sum()}.", ""]

    gg = valid[valid.true_class.isin(classes) & valid["outcome"].isin(["correct", "wrong class"])]
    ok, ko = gg[gg.outcome == "correct"], gg[gg.outcome == "wrong class"]
    unk = valid[valid.outcome == "unknown"]
    t += ["CHECK ON THE PROBABILITIES", "",
          f"Mean probability of the assigned class: correct assignments {ok.prob_assigned.mean():.2f} "
          f"({len(ok)}), wrong assignments {ko.prob_assigned.mean():.2f} ({len(ko)}).",
          f"In the wrong assignments, mean probability of the true class: {ko.prob_true_class.mean():.2f}; "
          f"the true class was the second most probable in {pct((ko.second_class == ko.true_class).mean())} of the cases.",
          f"Unknown cells: {len(unk)}, mean highest probability {unk.prob_assigned.mean():.2f}.",
          "If the wrong assignments have lower probabilities than the correct ones, the model",
          "\"knows when it does not know\" and the unknown threshold makes sense.", "",
          "MIGRATION MATRIX (rows = true class, columns = assigned class or outcome)", "",
          mig.to_string(), "",
          "The same matrix as a percentage of the row:", "",
          (mig.div(mig.sum(axis=1).replace(0, np.nan), axis=0) * 100).round(1).to_string()]
    (out / "test_summary.txt").write_text("\n".join(t) + "\n", encoding="utf-8")
    print(f"Results saved in {out}")


if __name__ == "__main__":
    main()
