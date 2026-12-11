# =====================================================================
#  FIGURES OF THE TEST RESULTS (logistic regression)
#
#  Reads the files written by evaluate_test.py (analysis_results/test/), the
#  descriptors of the test cells (macro_results/test/cells_all.csv) and the model
#  (analysis_results/train/logistic_model.json), and draws four figures.
#  How to read them: README.md, section "Reading the figures".
#
#   1_migration_matrix.png        where the cells of each class end up
#   2_efficiency_purity.png       total efficiency and purity per class
#   3_error_breakdown.png         for each class, how the errors split up
#   4_confusion_descriptors.png   for each class, the descriptors that push
#                                 the cells towards the most frequent wrong class,
#                                 compared with a typical cell of the true class
#                                 (nearly identical descriptors, |rho| >= 0.9 on the
#                                 good training cells, are summed together)
#
#  Requires: Python 3 with pandas, numpy and matplotlib.
#  Usage:    python3 analysis/plot_test_results.py
# =====================================================================

import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
import numpy as np
import pandas as pd

NAMES = {0: "Normal", 1: "Macrocyte", 2: "Microcyte", 3: "Spherocyte", 4: "Target cell",
         5: "Stomatocyte", 6: "Ovalocyte", 7: "Teardrop", 8: "Burr cell", 9: "Schistocyte",
         11: "Hypochromia", 12: "Elliptocyte"}
CLASSES = list(NAMES)

# colours: categorical palette validated for colour blindness (slots 1-4) + neutral grey
BLUE, ORANGE, AQUA, YELLOW, GREY = "#257de0", "#f47230", "#00b894", "#f2a600", "#b4b4b4"
INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({"font.size": 9, "axes.edgecolor": "#bbbbbb", "axes.labelcolor": INK,
                     "xtick.color": INK2, "ytick.color": INK, "axes.titlecolor": INK,
                     "font.family": "DejaVu Sans"})


def clean(ax, grid_axis="x"):
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    ax.grid(True, axis=grid_axis, color=GRID, lw=0.6)
    ax.set_axisbelow(True)


def descriptor_families(train_good, D, thr=0.9):
    """Groups the nearly identical descriptors (|Spearman correlation| >= thr): {descriptor: family name}."""
    rho = train_good[D].rank().corr().abs()
    fam = {d: {d} for d in D}
    for a in D:
        for b in D:
            if a != b and rho.loc[a, b] >= thr:
                u = fam[a] | fam[b]
                for x in u:
                    fam[x] = u
    names = {}
    for d in D:
        members = [x for x in D if x in fam[d]]
        if len(members) == 1:
            names[d] = d
        elif "AspectRatio" in members:
            names[d] = f"Elongation ({len(members)} descr.)"
        else:
            names[d] = " / ".join(members)
    return names


def main():
    here = Path(__file__).resolve().parent
    root = here.parent
    res = root / "analysis_results" / "test"
    out = res / "figures"
    out.mkdir(parents=True, exist_ok=True)
    R = pd.read_csv(res / "per_label_results.csv")
    perf = pd.read_csv(res / "test_performance.csv")
    mig = pd.read_csv(res / "migration_matrix.csv", index_col=0)
    model = json.load(open(root / "analysis_results" / "train" / "logistic_model.json"))
    cells = pd.read_csv(root / "macro_results" / "test" / "cells_all.csv")
    cells["Convexity"] = cells["Convexity"].clip(upper=1.0)

    valid = R[~R["outcome"].str.startswith("excluded") & R["true_class"].isin(CLASSES)]
    n_of = valid.groupby("true_class").size()
    lab = lambda c: f"{c} {NAMES[c]}"

    # ---------------------------------------------------------------- 1
    # standard matrix: each cell holds the number of labels; the colour is the fraction of the row
    rows = [lab(c) for c in CLASSES]
    m = mig.loc[rows].astype(int)
    frac = m.div(m.sum(axis=1), axis=0)
    seq = LinearSegmentedColormap.from_list("seq", ["#ffffff", "#cce3fd", "#519ced", "#1757ac", "#0e3d7e"])
    nr, nc = m.shape
    fig, ax = plt.subplots(figsize=(13.5, 7.8))
    ax.imshow(frac.values, cmap=seq, vmin=0, vmax=1, aspect="auto", extent=(-0.5, nc - 0.5, nr - 0.5, -0.5))
    for i in range(nr):
        for j in range(nc):
            v = m.values[i, j]
            if v > 0:
                ax.text(j, i, f"{v}", ha="center", va="center", fontsize=8.5,
                        color="white" if frac.values[i, j] > 0.55 else INK,
                        fontweight="bold" if i == j else "normal")
    # totals: column on the right (labels of the true class) and row at the bottom (cells assigned to each class)
    row_tot = m.sum(axis=1).values
    col_tot = m.sum(axis=0).values
    for i, t in enumerate(row_tot):
        ax.text(nc - 0.5 + 0.75, i, f"{t}", ha="center", va="center", fontsize=8.5, color=INK, fontweight="bold")
    for j, t in enumerate(col_tot):
        ax.text(j, nr - 0.5 + 0.6, f"{t}", ha="center", va="center", fontsize=8.5, color=INK, fontweight="bold")
    ax.text(nc - 0.5 + 0.75, nr - 0.5 + 0.6, f"{row_tot.sum()}", ha="center", va="center", fontsize=8.5,
            color=INK2, fontweight="bold")
    ax.text(nc - 0.5 + 0.75, -0.95, "Total\n(true)", ha="center", va="bottom", fontsize=8, color=INK2)
    ax.text(-0.6, nr - 0.5 + 0.6, "Total assigned", ha="right", va="center", fontsize=8.5, color=INK2)
    ax.axvline(len(CLASSES) - 0.5, color=INK, lw=1.2)
    ax.set_xlim(-0.5, nc - 0.5 + 1.3); ax.set_ylim(nr - 0.5 + 1.1, -0.5)
    cols = [c.split(" ", 1)[1] if c[0].isdigit() else c for c in m.columns]
    ax.set_xticks(range(nc)); ax.set_xticklabels(cols, rotation=40, ha="right")
    ax.xaxis.set_ticks_position("top"); ax.xaxis.set_label_position("top")
    plt.setp(ax.get_xticklabels(), rotation=40, ha="left")
    ax.set_yticks(range(nr)); ax.set_yticklabels([NAMES[c] for c in CLASSES])
    ax.tick_params(length=0)
    ax.set_xlabel("class assigned by the model  |  outcomes without a class")
    ax.set_ylabel("true class (Chula)")
    ax.set_title("Migration matrix on the test set: number of labels (colour = fraction of the row)",
                 loc="left", fontsize=11, pad=12)
    for s_ in ax.spines.values():
        s_.set_visible(False)
    fig.tight_layout()
    fig.savefig(out / "1_migration_matrix.png", dpi=170)
    plt.close(fig)

    # ---------------------------------------------------------------- 2
    p = perf.copy()
    p["cid"] = [int(c.split(" ")[0]) for c in p["class"]]
    p = p.sort_values("total_efficiency", ascending=True)
    y = np.arange(len(p))
    fig, ax = plt.subplots(figsize=(9, 6.2))
    h = 0.36
    ax.barh(y + h / 2, p["total_efficiency"] * 100, h, color=BLUE, label="Total efficiency", edgecolor="white", lw=1)
    ax.barh(y - h / 2, p["purity"] * 100, h, color=ORANGE, label="Purity", edgecolor="white", lw=1)
    for yi, (e, pu) in enumerate(zip(p["total_efficiency"] * 100, p["purity"] * 100)):
        box = dict(facecolor="white", edgecolor="none", pad=0.6)
        ax.text(e + 0.8, yi + h / 2, f"{e:.0f}%", va="center", fontsize=8, color=INK, bbox=box)
        ax.text(pu + 0.8, yi - h / 2, f"{pu:.0f}%", va="center", fontsize=8, color=INK, bbox=box)
    me, mp = perf["total_efficiency"].mean() * 100, perf["purity"].mean() * 100
    ax.axvline(me, color=BLUE, ls="--", lw=1)
    ax.axvline(mp, color=ORANGE, ls=":", lw=1.2)
    ax.text(me, len(p) - 0.35, f"mean {me:.1f}%", color=INK2, fontsize=8, ha="right")
    ax.text(mp, len(p) - 0.35, f"  mean {mp:.1f}%", color=INK2, fontsize=8, ha="left")
    ax.set_yticks(y); ax.set_yticklabels([NAMES[c] for c in p["cid"]])
    ax.set_xlim(0, 105); ax.set_xlabel("%")
    ax.set_title("Total efficiency and purity per class on the test set", loc="left", fontsize=11)
    clean(ax)
    ax.legend(loc="lower right", frameon=False)
    fig.tight_layout()
    fig.savefig(out / "2_efficiency_purity.png", dpi=170)
    plt.close(fig)

    # ---------------------------------------------------------------- 3
    rows3 = []
    for c in CLASSES:
        v = valid[valid.true_class == c]
        n = len(v)
        wrong = v[v.outcome == "wrong class"]["assigned_class"].astype(float).astype(int).value_counts()
        top = list(wrong.index[:2])
        seg = {
            "top1": (wrong.iloc[0] / n * 100 if len(wrong) > 0 else 0, NAMES.get(top[0], "") if len(top) > 0 else ""),
            "top2": (wrong.iloc[1] / n * 100 if len(wrong) > 1 else 0, NAMES.get(top[1], "") if len(top) > 1 else ""),
            "others": (wrong.iloc[2:].sum() / n * 100, ""),
            "unknown": ((v.outcome == "unknown").sum() / n * 100, ""),
            "segm": (v.outcome.isin(["not found", "merged"]).sum() / n * 100, ""),
        }
        rows3.append((c, seg, sum(s[0] for s in seg.values())))
    rows3.sort(key=lambda r: r[2])
    style = [("top1", BLUE, "other class: the most frequent"), ("top2", ORANGE, "other class: the second"),
             ("others", AQUA, "other classes"), ("unknown", GREY, "unknown"),
             ("segm", YELLOW, "segmentation (not found or merged)")]
    fig, ax = plt.subplots(figsize=(12, 6.6))
    for yi, (c, seg, tot) in enumerate(rows3):
        left = 0
        for key, col, _ in style:
            w, name = seg[key]
            if w <= 0:
                continue
            ax.barh(yi, w, left=left, color=col, edgecolor="white", lw=1.5, height=0.7)
            txt = f"→ {name} {w:.0f}%" if key in ("top1", "top2") else f"{w:.0f}%"
            if key in ("top1", "top2") and w < 0.36 * len(txt) + 0.8:   # the name does not fit: percentage only
                txt = f"{w:.0f}%"
            if w >= 0.36 * len(txt) + 0.8:
                ax.text(left + w / 2, yi, txt, ha="center", va="center", fontsize=7.6,
                        color="white" if key == "top1" else INK)
            left += w
        ax.text(tot + 0.8, yi, f"{tot:.0f}% errors", va="center", fontsize=8, color=INK2)
    ax.set_yticks(range(len(rows3))); ax.set_yticklabels([NAMES[r[0]] for r in rows3])
    ax.set_xlim(0, 75); ax.set_xlabel("% of the labels of the class")
    ax.set_title("Error reasons per class on the test set (bar length = 100% − total efficiency)",
                 loc="left", fontsize=11)
    clean(ax)
    handles = [plt.Rectangle((0, 0), 1, 1, color=col) for _, col, _ in style]
    ax.legend(handles, [s[2] for s in style], loc="lower right", frameon=False, fontsize=8)
    fig.tight_layout()
    fig.savefig(out / "3_error_breakdown.png", dpi=170)
    plt.close(fig)

    # ---------------------------------------------------------------- 4
    D = model["descriptors"]
    W = pd.DataFrame(model["weights"], index=model["classes"], columns=D)
    mu, sd = np.array(model["mean"]), np.array(model["std"])
    cidx = cells.set_index(["image", "cell"])
    good = pd.read_csv(root / "macro_results" / "train" / "cells_good.csv")
    good["Convexity"] = good["Convexity"].clip(upper=1.0)
    family = descriptor_families(good, D)
    fig, axes = plt.subplots(3, 4, figsize=(17, 11))
    tab = []
    for ax, c in zip(axes.flat, CLASSES):
        v = valid[(valid.true_class == c) & (valid.outcome == "wrong class")].copy()
        v["assigned_class"] = v["assigned_class"].astype(float).astype(int)
        b = v["assigned_class"].value_counts().index[0]
        sel = v[v.assigned_class == b]
        keys = list(zip(sel.image.astype(int), sel.cell.astype(float).astype(int)))
        X = cidx.loc[keys, D].to_numpy(float)
        Z = (X - mu) / sd
        # reference: the typical cell of the true class in the training set (mean of the standardised descriptors)
        Zref = ((good.loc[good["class"] == c, D].to_numpy(float) - mu) / sd).mean(axis=0)
        contrib = pd.Series(((W.loc[b] - W.loc[c]).to_numpy() * (Z - Zref)).mean(axis=0), index=D)
        contrib = contrib.groupby(contrib.index.map(family)).sum()
        top = contrib.reindex(contrib.abs().sort_values(ascending=False).index)[:5][::-1]
        cols = [ORANGE if x > 0 else BLUE for x in top]
        ax.barh(range(len(top)), top.values, color=cols, height=0.6)
        for yi, x in enumerate(top.values):
            ax.text(x + (0.08 if x > 0 else -0.08), yi, f"{x:+.1f}", va="center",
                    ha="left" if x > 0 else "right", fontsize=7.5, color=INK)
        ax.axvline(0, color=INK2, lw=0.8)
        ax.set_yticks(range(len(top))); ax.set_yticklabels(top.index, fontsize=8.5)
        lim = max(1.0, np.abs(top.values).max() * 1.45)
        ax.set_xlim(-lim, lim)
        share = len(sel) / n_of[c] * 100
        ax.set_title(f"{NAMES[c]} → {NAMES[b]}\n{len(sel)} cells, {share:.0f}% of the class",
                     loc="left", fontsize=9.5)
        clean(ax)
        tab.append((NAMES[c], NAMES[b], len(sel), share, ", ".join(f"{d} {x:+.2f}" for d, x in top[::-1].items())))
    handles = [plt.Rectangle((0, 0), 1, 1, color=ORANGE), plt.Rectangle((0, 0), 1, 1, color=BLUE)]
    fig.legend(handles, ["pushes towards the wrong class", "pulls towards the right class"],
               loc="upper right", ncol=2, frameon=False, fontsize=9)
    fams = sorted({v for v in family.values() if v not in D})
    note = "; ".join(f"{f} = " + ", ".join(d for d in D if family[d] == f) for f in fams)
    fig.suptitle("For each class, its most frequent confusion on the test set and the 5 most important descriptors "
                 "(vs a typical training cell of the true class)", x=0.01, ha="left", fontsize=11)
    fig.text(0.01, 0.005, "Nearly identical descriptors summed: " + note, fontsize=8, color=INK2)
    fig.tight_layout(rect=(0, 0.02, 1, 0.95))
    fig.savefig(out / "4_confusion_descriptors.png", dpi=170)
    plt.close(fig)
    pd.DataFrame(tab, columns=["true_class", "assigned_instead", "cells", "percent_of_class",
                               "contributions (+ towards the wrong class)"]).to_csv(
        out / "4_confusion_descriptors.csv", index=False)
    print(f"Figures saved in {out}")


if __name__ == "__main__":
    main()
