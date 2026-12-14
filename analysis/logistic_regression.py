# =====================================================================
#  CLASS ASSIGNMENT WITH THE LOGISTIC REGRESSION (training)
#  The method is explained in README.md, section "Logistic regression".
#
#  For each class c the model computes a score
#       s_c = b_c + sum_d  w_cd * z_d
#  where z_d is the standardised descriptor d ((value - mean) / std. dev.
#  on the training set). The 12 scores become probabilities through the
#  softmax function: p_c = exp(s_c) / sum_k exp(s_k). The cell goes to the
#  class with the highest probability; if no class reaches the threshold,
#  it is "unknown".
#
#  The weights w and b are learned on the training set by minimising the
#  cross-entropy (that is, making the probability of the right class as high
#  as possible), with two adjustments:
#   - every class has the same weight (the small classes count as much as
#     the normal cells, which are many more);
#   - an L2 penalty on the weights, which avoids huge weights.
#  The optimisation is gradient descent (Adam), written with numpy.
#
#  How to read the standardised weight w_cd: how much the score of class c
#  rises when descriptor d rises by one standard deviation. Positive = high
#  values of the descriptor push towards the class; negative = away from it.
#  Note: strongly correlated descriptors (for example StdDev and Roughness)
#  share the weight, so they must be read together.
#
#  Requires: Python 3 with pandas and numpy.
#  Usage:    python3 analysis/logistic_regression.py
#            (options: --input path/cells_good.csv  --out folder)
#  WARNING: with the default --out this overwrites the model in the repository.
#  Output in analysis_results/train/:
#     logistic_model.json             means, standard deviations, weights and
#                                     threshold: all that is needed to apply it to the test set
#     weights_per_class.csv           class x descriptor table of the standardised weights
#     top_descriptors_per_class.txt   for each class the descriptors with the strongest weights
#     threshold_choice.txt            comparison of the thresholds for "unknown"
#     training_performance.txt        efficiency and purity per class, on the training set
#                                     and on unseen slides, and migration matrix
# =====================================================================

import argparse
import json
from pathlib import Path

import numpy as np
import pandas as pd

VALID_CLASSES = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12]
CLASS_NAMES = {
    0: "Normal", 1: "Macrocyte", 2: "Microcyte", 3: "Spherocyte",
    4: "Target cell", 5: "Stomatocyte", 6: "Ovalocyte", 7: "Teardrop",
    8: "Burr cell", 9: "Schistocyte", 11: "Hypochromia", 12: "Elliptocyte",
}
# All the descriptors computed by the macro except
# the size measures that repeat the area.
DESCRIPTORS = (
    ["Area", "Formfactor", "Roundness", "AspectRatio", "Convexity", "Solidity",
     "Compactness", "Mean", "StdDev", "Skew", "Roughness", "Uniformity",
     "Entropy", "CenterRatio", "FDdev"]
    + [f"FDp{u}" for u in range(2, 9)]
    + [f"FDm{u}" for u in range(1, 9)]
)
L2 = 1e-3            # penalty on the weights
STEPS = 3000         # optimisation steps
LR = 0.05            # learning rate (Adam)
THRESHOLDS = [0.0, 0.3, 0.4, 0.5, 0.6, 0.7]   # thresholds tried for "unknown"
TOP_K = 4            # descriptors shown per class in top_descriptors_per_class.txt


# ---------------------------------------------------------------------
#  Model
# ---------------------------------------------------------------------
def fit(X, y):
    """Trains the model. Returns a dictionary with means, std. devs., weights W (classes x descriptors) and b."""
    mu = X.mean(axis=0)
    sd = X.std(axis=0)
    sd[sd == 0] = 1.0
    Z = (X - mu) / sd
    K, (n, D) = len(VALID_CLASSES), Z.shape
    idx = np.searchsorted(VALID_CLASSES, y)
    Y = np.zeros((n, K)); Y[np.arange(n), idx] = 1.0
    counts = Y.sum(axis=0)
    sw = (n / (K * counts))[idx]                 # every class has the same weight
    sw = sw / sw.sum()

    W = np.zeros((K, D)); b = np.zeros(K)
    mW = np.zeros_like(W); vW = np.zeros_like(W); mb = np.zeros_like(b); vb = np.zeros_like(b)
    b1, b2, eps = 0.9, 0.999, 1e-8
    for t in range(1, STEPS + 1):
        S = Z @ W.T + b
        S -= S.max(axis=1, keepdims=True)
        P = np.exp(S); P /= P.sum(axis=1, keepdims=True)
        G = (P - Y) * sw[:, None]                # gradient of the weighted cross-entropy
        gW = G.T @ Z + L2 * W
        gb = G.sum(axis=0)
        mW = b1 * mW + (1 - b1) * gW; vW = b2 * vW + (1 - b2) * gW ** 2
        mb = b1 * mb + (1 - b1) * gb; vb = b2 * vb + (1 - b2) * gb ** 2
        W -= LR * (mW / (1 - b1 ** t)) / (np.sqrt(vW / (1 - b2 ** t)) + eps)
        b -= LR * (mb / (1 - b1 ** t)) / (np.sqrt(vb / (1 - b2 ** t)) + eps)
    return {"mu": mu, "sd": sd, "W": W, "b": b}


def predict_proba(model, X):
    Z = (X - model["mu"]) / model["sd"]
    S = Z @ model["W"].T + model["b"]
    S -= S.max(axis=1, keepdims=True)
    P = np.exp(S)
    return P / P.sum(axis=1, keepdims=True)


def predict(model, X, thr):
    P = predict_proba(model, X)
    best = P.argmax(axis=1)
    return np.where(P.max(axis=1) >= thr, np.array(VALID_CLASSES)[best], -1)


def scores(y, pred):
    rows = []
    for c in VALID_CLASSES:
        tot = (y == c).sum()
        ass = (pred == c).sum()
        ok = ((y == c) & (pred == c)).sum()
        eff = ok / tot if tot else np.nan
        pur = ok / ass if ass else np.nan
        f1 = 2 * eff * pur / (eff + pur) if eff and pur else 0.0
        rows.append((c, tot, ass, ok, eff, pur, f1))
    return pd.DataFrame(rows, columns=["class", "cells", "assigned", "correct",
                                       "efficiency", "purity", "F1"])


def pick_threshold(model, X, y):
    """Tries the THRESHOLDS and returns the one with the highest mean F1, plus the lines of the comparison."""
    lines, best = [], None
    for thr in THRESHOLDS:
        pred = predict(model, X, thr)
        s = scores(y, pred)
        f1 = s["F1"].mean()
        lines.append(f"{thr:<10.2f}{np.mean(pred == -1):>9.1%}{s['efficiency'].mean():>12.1%}"
                     f"{s['purity'].mean():>10.1%}{f1:>8.3f}")
        if best is None or f1 > best[0]:
            best = (f1, thr)
    return best[1], lines


def slide_folds(images, k=5, block=5):
    """Splits the images into k parts in blocks of `block` consecutive images (same slide in the same part)."""
    blocks = (np.asarray(images) - 1) // block
    ub = np.unique(blocks)
    fold_of = {bb: i % k for i, bb in enumerate(ub)}
    return np.array([fold_of[bb] for bb in blocks])


# ---------------------------------------------------------------------
def main():
    here = Path(__file__).resolve().parent
    root = here.parent
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", default=str(root / "macro_results" / "train" / "cells_good.csv"))
    ap.add_argument("--out", default=str(root / "analysis_results" / "train"))
    a = ap.parse_args()
    csv_path = Path(a.input)
    if not csv_path.exists():
        raise SystemExit(f"ERROR: {csv_path} not found")
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)

    df = pd.read_csv(csv_path)
    sub = df[df["class"].isin(VALID_CLASSES)].copy()
    if "reason" in sub.columns:
        sub = sub[sub["reason"].isna() | (sub["reason"] == "")]
    sub["Convexity"] = sub["Convexity"].clip(upper=1.0)
    for d in DESCRIPTORS:
        sub[d] = sub[d].fillna(sub[d].median())
    X = sub[DESCRIPTORS].to_numpy(float)
    y = sub["class"].to_numpy()
    print(f"Cells used: {len(sub)} (from {csv_path})")

    # 1) model on the whole training set and choice of the threshold for "unknown"
    model = fit(X, y)
    THR, tlines = pick_threshold(model, X, y)
    lines = ["CHOICE OF THE UNKNOWN THRESHOLD (on the training cells)", "",
             "A cell is unknown if no class has a probability at least equal to the threshold.",
             "For each threshold: fraction of unknown cells, and mean efficiency, purity and F1 over the 12 classes.", "",
             f"{'Threshold':<10}{'unknown':>9}{'efficiency':>12}{'purity':>10}{'F1':>8}"] + tlines + [
             "", f"Chosen: {THR:.2f} (highest mean F1)."
             + ("  With threshold 0 every cell goes to the most probable class: no unknown cells." if THR == 0 else ""),
             "Note: these are training values, hence optimistic. The real judgement is on the test set."]
    (out / "threshold_choice.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    pred = predict(model, X, THR)

    # 2) check on unseen slides
    fold = slide_folds(sub["image"])
    pred_cv = np.empty(len(sub), int)
    for k in range(5):
        tr, te = fold != k, fold == k
        m_k = fit(X[tr], y[tr])
        thr_k, _ = pick_threshold(m_k, X[tr], y[tr])
        pred_cv[te] = predict(m_k, X[te], thr_k)

    # 3) saved model, to apply it to the test set
    json.dump({
        "descriptors": DESCRIPTORS,
        "classes": VALID_CLASSES,
        "mean": model["mu"].round(8).tolist(),
        "std": model["sd"].round(8).tolist(),
        "weights": model["W"].round(6).tolist(),
        "intercepts": model["b"].round(6).tolist(),
        "unknown_threshold": THR,
        "note": "z = (value - mean) / std; score_c = intercept_c + sum(weights_c * z); "
                "probability = softmax of the scores; unknown if the highest probability < unknown_threshold. "
                "Clip Convexity to 1 before applying it.",
    }, open(out / "logistic_model.json", "w"), indent=1)

    # 4) weights per class
    Wdf = pd.DataFrame(model["W"], index=[f"{c} {CLASS_NAMES[c]}" for c in VALID_CLASSES], columns=DESCRIPTORS)
    Wdf.round(3).to_csv(out / "weights_per_class.csv")
    t = ["DESCRIPTORS WITH THE STRONGEST WEIGHTS FOR EACH CLASS (logistic regression)", "",
         "Standardised weight: how much the score of the class rises when the descriptor rises by one",
         "standard deviation. + = high values push towards the class, - = away from it.",
         "Strongly correlated descriptors share the weight: read them together.",
         "Full table in weights_per_class.csv.", ""]
    for c in VALID_CLASSES:
        w = Wdf.loc[f"{c} {CLASS_NAMES[c]}"]
        top = w.reindex(w.abs().sort_values(ascending=False).index)[:TOP_K]
        t.append(f"{str(c) + ' ' + CLASS_NAMES[c]:<16}" + ",  ".join(f"{d} {v:+.2f}" for d, v in top.items()))
    (out / "top_descriptors_per_class.txt").write_text("\n".join(t) + "\n", encoding="utf-8")

    # 5) performance
    s, s_cv = scores(y, pred), scores(y, pred_cv)
    labels = VALID_CLASSES + [-1]
    mig = pd.crosstab(pd.Series(y, name="true_class"), pd.Series(pred, name="assigned")) \
            .reindex(index=VALID_CLASSES, columns=labels, fill_value=0)
    t = [f"PERFORMANCE OF THE LOGISTIC REGRESSION (unknown threshold {THR:.2f})", "",
         "training: model built and tested on the same cells (optimistic);",
         "new slides: model built on 4/5 of the training slides and tested on the remaining 1/5,",
         "in turn (5 times), redoing the whole method each time: the estimate of what to expect on the test set.", "",
         f"{'':<18}{'':>8}{'--- training ---':>24}{'--- new slides ---':>26}",
         f"{'Class':<18}{'cells':>8}{'efficiency':>12}{'purity':>12}{'efficiency':>13}{'purity':>13}"]
    for (_, r), (_, rc) in zip(s.iterrows(), s_cv.iterrows()):
        t.append(f"{str(int(r['class'])) + ' ' + CLASS_NAMES[int(r['class'])]:<18}{int(r['cells']):>8}"
                 f"{r['efficiency']:>12.1%}{r['purity']:>12.1%}{rc['efficiency']:>13.1%}{rc['purity']:>13.1%}")
    t.append(f"{'Mean':<18}{'':>8}{s['efficiency'].mean():>12.1%}{s['purity'].mean():>12.1%}"
             f"{s_cv['efficiency'].mean():>13.1%}{s_cv['purity'].mean():>13.1%}")
    t.append(f"{'Mean F1':<18}{'':>8}{s['F1'].mean():>24.3f}{s_cv['F1'].mean():>26.3f}")
    t += ["", f"Unknown: {np.mean(pred == -1):.1%} on the training set, {np.mean(pred_cv == -1):.1%} on the new slides.", "",
          "MIGRATION MATRIX ON THE TRAINING SET (rows = true class, columns = assigned class, -1 = unknown)", "",
          mig.rename(index=lambda c: f"{c} {CLASS_NAMES[c]}").to_string()]
    (out / "training_performance.txt").write_text("\n".join(t) + "\n", encoding="utf-8")

    print(f"\nResults saved in {out}")


if __name__ == "__main__":
    main()
