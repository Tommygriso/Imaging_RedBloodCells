# =====================================================================
#  GRAFICI DEI RISULTATI SUL TEST (regressione logistica)
#
#  Legge i file scritti da valuta_test.py (risultati_test/), i descrittori
#  delle cellule del test (results/test/cells_all.csv) e il modello
#  (risultati_training/modello_logistico.json), e disegna quattro grafici.
#  Come leggerli: analisi/logistica/GRAFICI.md.
#
#   1_matrice_migrazione.png       dove finiscono le cellule di ogni gruppo
#   2_efficienza_purezza.png       efficienza totale e purezza per gruppo
#   3_motivi_errore.png            per ogni gruppo, come si dividono gli errori
#   4_descrittori_confusioni.png   per ogni gruppo, i descrittori che spingono
#                                  le cellule verso il gruppo sbagliato piu' frequente,
#                                  rispetto a una cellula tipica del gruppo vero
#                                  (i descrittori quasi identici, |rho| >= 0.9 sulle
#                                  cellule buone del training, sono sommati insieme)
#
#  Richiede: Python 3 con pandas, numpy e matplotlib.
#  Uso:      python3 analisi/logistica/grafici_test.py
# =====================================================================

import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
import numpy as np
import pandas as pd

NAMES = {0: "Normale", 1: "Macrocita", 2: "Microcita", 3: "Sferocita", 4: "Bersaglio",
         5: "Stomatocita", 6: "Ovalocita", 7: "Dacriocita", 8: "Burr cell", 9: "Schistocita",
         11: "Ipocromia", 12: "Ellittocita"}
GROUPS = list(NAMES)

# colori: palette categoriale validata per daltonici (slot 1-4) + grigio neutro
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
    """Raggruppa i descrittori quasi identici (|correlazione di Spearman| >= thr): {descrittore: nome della famiglia}."""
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
            names[d] = f"Allungamento ({len(members)} descr.)"
        else:
            names[d] = " / ".join(members)
    return names


def main():
    here = Path(__file__).resolve().parent
    root = here.parent.parent
    res = here / "risultati_test"
    out = res / "grafici"
    out.mkdir(parents=True, exist_ok=True)
    R = pd.read_csv(res / "risultati_per_etichetta.csv")
    perf = pd.read_csv(res / "prestazioni_test.csv")
    mig = pd.read_csv(res / "matrice_migrazione_test.csv", index_col=0)
    model = json.load(open(here / "risultati_training" / "modello_logistico.json"))
    cells = pd.read_csv(root / "results" / "test" / "cells_all.csv")
    cells["Convexity"] = cells["Convexity"].clip(upper=1.0)

    valid = R[~R["esito"].str.startswith("esclusa") & R["gruppo_vero"].isin(GROUPS)]
    n_of = valid.groupby("gruppo_vero").size()
    lab = lambda c: f"{c} {NAMES[c]}"

    # ---------------------------------------------------------------- 1
    # matrice standard: in ogni casella il numero di etichette; il colore e' la frazione della riga
    rows = [lab(c) for c in GROUPS]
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
    # totali: colonna a destra (etichette del gruppo vero) e riga in basso (cellule assegnate a ogni gruppo)
    row_tot = m.sum(axis=1).values
    col_tot = m.sum(axis=0).values
    for i, t in enumerate(row_tot):
        ax.text(nc - 0.5 + 0.75, i, f"{t}", ha="center", va="center", fontsize=8.5, color=INK, fontweight="bold")
    for j, t in enumerate(col_tot):
        ax.text(j, nr - 0.5 + 0.6, f"{t}", ha="center", va="center", fontsize=8.5, color=INK, fontweight="bold")
    ax.text(nc - 0.5 + 0.75, nr - 0.5 + 0.6, f"{row_tot.sum()}", ha="center", va="center", fontsize=8.5,
            color=INK2, fontweight="bold")
    ax.text(nc - 0.5 + 0.75, -0.95, "Totale\n(vere)", ha="center", va="bottom", fontsize=8, color=INK2)
    ax.text(-0.6, nr - 0.5 + 0.6, "Totale assegnate", ha="right", va="center", fontsize=8.5, color=INK2)
    ax.axvline(len(GROUPS) - 0.5, color=INK, lw=1.2)
    ax.set_xlim(-0.5, nc - 0.5 + 1.3); ax.set_ylim(nr - 0.5 + 1.1, -0.5)
    cols = [c.split(" ", 1)[1] if c[0].isdigit() else c for c in m.columns]
    ax.set_xticks(range(nc)); ax.set_xticklabels(cols, rotation=40, ha="right")
    ax.xaxis.set_ticks_position("top"); ax.xaxis.set_label_position("top")
    plt.setp(ax.get_xticklabels(), rotation=40, ha="left")
    ax.set_yticks(range(nr)); ax.set_yticklabels([NAMES[c] for c in GROUPS])
    ax.tick_params(length=0)
    ax.set_xlabel("gruppo assegnato dal modello  |  esiti senza gruppo")
    ax.set_ylabel("gruppo vero (Chula)")
    ax.set_title("Matrice di migrazione sul test: numero di etichette (colore = frazione della riga)",
                 loc="left", fontsize=11, pad=12)
    for s_ in ax.spines.values():
        s_.set_visible(False)
    fig.tight_layout()
    fig.savefig(out / "1_matrice_migrazione.png", dpi=170)
    plt.close(fig)

    # ---------------------------------------------------------------- 2
    p = perf.copy()
    p["gid"] = [int(g.split(" ")[0]) for g in p["gruppo"]]
    p = p.sort_values("eff_totale", ascending=True)
    y = np.arange(len(p))
    fig, ax = plt.subplots(figsize=(9, 6.2))
    h = 0.36
    ax.barh(y + h / 2, p["eff_totale"] * 100, h, color=BLUE, label="Efficienza totale", edgecolor="white", lw=1)
    ax.barh(y - h / 2, p["purezza"] * 100, h, color=ORANGE, label="Purezza", edgecolor="white", lw=1)
    for yi, (e, pu) in enumerate(zip(p["eff_totale"] * 100, p["purezza"] * 100)):
        box = dict(facecolor="white", edgecolor="none", pad=0.6)
        ax.text(e + 0.8, yi + h / 2, f"{e:.0f}%", va="center", fontsize=8, color=INK, bbox=box)
        ax.text(pu + 0.8, yi - h / 2, f"{pu:.0f}%", va="center", fontsize=8, color=INK, bbox=box)
    me, mp = perf["eff_totale"].mean() * 100, perf["purezza"].mean() * 100
    ax.axvline(me, color=BLUE, ls="--", lw=1)
    ax.axvline(mp, color=ORANGE, ls=":", lw=1.2)
    ax.text(me, len(p) - 0.35, f"media {me:.1f}%", color=INK2, fontsize=8, ha="right")
    ax.text(mp, len(p) - 0.35, f"  media {mp:.1f}%", color=INK2, fontsize=8, ha="left")
    ax.set_yticks(y); ax.set_yticklabels([NAMES[g] for g in p["gid"]])
    ax.set_xlim(0, 105); ax.set_xlabel("%")
    ax.set_title("Efficienza totale e purezza per gruppo sul test", loc="left", fontsize=11)
    clean(ax)
    ax.legend(loc="lower right", frameon=False)
    fig.tight_layout()
    fig.savefig(out / "2_efficienza_purezza.png", dpi=170)
    plt.close(fig)

    # ---------------------------------------------------------------- 3
    rows3 = []
    for c in GROUPS:
        v = valid[valid.gruppo_vero == c]
        n = len(v)
        wrong = v[v.esito == "gruppo sbagliato"]["gruppo_assegnato"].astype(float).astype(int).value_counts()
        top = list(wrong.index[:2])
        seg = {
            "top1": (wrong.iloc[0] / n * 100 if len(wrong) > 0 else 0, NAMES.get(top[0], "") if len(top) > 0 else ""),
            "top2": (wrong.iloc[1] / n * 100 if len(wrong) > 1 else 0, NAMES.get(top[1], "") if len(top) > 1 else ""),
            "altri": (wrong.iloc[2:].sum() / n * 100, ""),
            "ignota": ((v.esito == "ignota").sum() / n * 100, ""),
            "segm": (v.esito.isin(["non trovata", "unita"]).sum() / n * 100, ""),
        }
        rows3.append((c, seg, sum(s[0] for s in seg.values())))
    rows3.sort(key=lambda r: r[2])
    style = [("top1", BLUE, "altro gruppo: il più frequente"), ("top2", ORANGE, "altro gruppo: il secondo"),
             ("altri", AQUA, "altri gruppi"), ("ignota", GREY, "ignota"),
             ("segm", YELLOW, "segmentazione (non trovata o unita)")]
    fig, ax = plt.subplots(figsize=(12, 6.6))
    for yi, (c, seg, tot) in enumerate(rows3):
        left = 0
        for key, col, _ in style:
            w, name = seg[key]
            if w <= 0:
                continue
            ax.barh(yi, w, left=left, color=col, edgecolor="white", lw=1.5, height=0.7)
            txt = f"→ {name} {w:.0f}%" if key in ("top1", "top2") else f"{w:.0f}%"
            if key in ("top1", "top2") and w < 0.36 * len(txt) + 0.8:   # il nome non ci sta: solo la percentuale
                txt = f"{w:.0f}%"
            if w >= 0.36 * len(txt) + 0.8:
                ax.text(left + w / 2, yi, txt, ha="center", va="center", fontsize=7.6,
                        color="white" if key == "top1" else INK)
            left += w
        ax.text(tot + 0.8, yi, f"{tot:.0f}% di errori", va="center", fontsize=8, color=INK2)
    ax.set_yticks(range(len(rows3))); ax.set_yticklabels([NAMES[r[0]] for r in rows3])
    ax.set_xlim(0, 75); ax.set_xlabel("% delle etichette del gruppo")
    ax.set_title("Motivi degli errori per gruppo sul test (lunghezza della barra = 100% − efficienza totale)",
                 loc="left", fontsize=11)
    clean(ax)
    handles = [plt.Rectangle((0, 0), 1, 1, color=col) for _, col, _ in style]
    ax.legend(handles, [s[2] for s in style], loc="lower right", frameon=False, fontsize=8)
    fig.tight_layout()
    fig.savefig(out / "3_motivi_errore.png", dpi=170)
    plt.close(fig)

    # ---------------------------------------------------------------- 4
    D = model["descrittori"]
    W = pd.DataFrame(model["pesi"], index=model["gruppi"], columns=D)
    mu, sd = np.array(model["media"]), np.array(model["dev_std"])
    cidx = cells.set_index(["image", "cell"])
    good = pd.read_csv(root / "results" / "train" / "cells_good.csv")
    good["Convexity"] = good["Convexity"].clip(upper=1.0)
    family = descriptor_families(good, D)
    fig, axes = plt.subplots(3, 4, figsize=(17, 11))
    tab = []
    for ax, c in zip(axes.flat, GROUPS):
        v = valid[(valid.gruppo_vero == c) & (valid.esito == "gruppo sbagliato")].copy()
        v["gruppo_assegnato"] = v["gruppo_assegnato"].astype(float).astype(int)
        b = v["gruppo_assegnato"].value_counts().index[0]
        sel = v[v.gruppo_assegnato == b]
        keys = list(zip(sel.image.astype(int), sel.cella.astype(float).astype(int)))
        X = cidx.loc[keys, D].to_numpy(float)
        Z = (X - mu) / sd
        # riferimento: la cellula tipica del gruppo vero nel training (media dei descrittori standardizzati)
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
        ax.set_title(f"{NAMES[c]} → {NAMES[b]}\n{len(sel)} cellule, {share:.0f}% del gruppo",
                     loc="left", fontsize=9.5)
        clean(ax)
        tab.append((NAMES[c], NAMES[b], len(sel), share, ", ".join(f"{d} {x:+.2f}" for d, x in top[::-1].items())))
    handles = [plt.Rectangle((0, 0), 1, 1, color=ORANGE), plt.Rectangle((0, 0), 1, 1, color=BLUE)]
    fig.legend(handles, ["spinge verso il gruppo sbagliato", "tira verso il gruppo giusto"],
               loc="upper right", ncol=2, frameon=False, fontsize=9)
    fams = sorted({v for v in family.values() if v not in D})
    note = "; ".join(f"{f} = " + ", ".join(d for d in D if family[d] == f) for f in fams)
    fig.suptitle("Per ogni gruppo, la confusione più frequente sul test e i 5 descrittori che contano di più "
                 "(rispetto a una cellula tipica del gruppo vero nel training)", x=0.01, ha="left", fontsize=11)
    fig.text(0.01, 0.005, "Descrittori quasi identici sommati: " + note, fontsize=8, color=INK2)
    fig.tight_layout(rect=(0, 0.02, 1, 0.95))
    fig.savefig(out / "4_descrittori_confusioni.png", dpi=170)
    plt.close(fig)
    pd.DataFrame(tab, columns=["gruppo_vero", "assegnato_al_posto", "cellule", "percento_del_gruppo",
                               "contributi (+ verso il gruppo sbagliato)"]).to_csv(
        out / "4_descrittori_confusioni.csv", index=False)
    print(f"Grafici salvati in {out}")


if __name__ == "__main__":
    main()
