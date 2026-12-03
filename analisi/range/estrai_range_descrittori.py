# =====================================================================
#  DESCRITTORI E RANGE PER GRUPPO (training) - versione corretta
#  Metodo proposto dal gruppo ("strada B"), con le correzioni del 3/12/2026.
#
#  Per ogni gruppo sceglie 3 descrittori:
#   1. filtro generale: quello che separa meglio il gruppo da tutti gli altri;
#   2. filtro fine: quello che separa meglio il gruppo dal gruppo piu' simile
#      sul 1° descrittore (il "vicino");
#   3. conferma: il migliore tra i rimanenti, contando sia la separazione
#      dal resto sia quella dal vicino.
#  La separazione si misura con l'AUC: 0 = il descrittore non distingue
#  niente, 1 = separa perfettamente (|AUC - 0.5| * 2).
#  In piu', se l'Area non e' gia' tra i 3, si aggiunge sempre come 4°
#  descrittore: l'ingrandimento e' lo stesso in tutto il dataset, quindi la
#  dimensione e' un'informazione affidabile per ogni gruppo (senza, per
#  esempio, un macrocita rotondo rispetta la regola delle cellule normali).
#  Per ogni descrittore scelto il range del gruppo va da un percentile basso
#  a uno alto; la regola di un gruppo e': tutti i suoi descrittori nel range.
#
#  Correzioni rispetto alla prima versione:
#   - legge cells_good.csv (solo cellule buone, vedi roadmap/Criteri_di_esclusione.md);
#   - niente Area_rel: era calcolata con le etichette (non riproducibile sul test)
#     e cancellava la dimensione (un vetrino di macrociti ha la mediana alta).
#     L'ingrandimento e' lo stesso in tutto il dataset: si usa l'Area in pixel;
#   - i descrittori 2 e 3 non possono essere quasi uguali a quelli gia' scelti
#     (correlazione di Spearman |rho| < RHO_MAX), altrimenti la regola si
#     restringe senza aggiungere informazione;
#   - l'ampiezza dei range non e' fissata a P25-P75: si provano diverse
#     ampiezze e si sceglie quella con il miglior compromesso tra efficienza
#     e purezza sul training (F1 medio sui gruppi);
#   - regola per le cellule che rientrano in piu' gruppi: va al gruppo di cui
#     e' piu' vicina alle mediane, misurando la distanza in unita' di IQR;
#     se non rientra in nessun gruppo e' "ignota";
#   - Area sempre tra i descrittori di ogni gruppo (vedi sopra);
#   - Convexity tagliata a 1 (i valori appena sopra 1 sono un effetto del
#     perimetro di ImageJ); AUC calcolata senza scikit-learn.
#
#  Richiede: Python 3 con pandas, numpy e matplotlib.
#  Uso:      python3 analisi/range/estrai_range_descrittori.py
#            (opzioni: --input percorso/cells_good.csv  --out cartella)
#  Il metodo e' spiegato in analisi/range/METODO.md.
#  Output in analisi/range/risultati_training/:
#     descrittori_range_per_classe.csv / .txt   i range da usare sul test
#     scelta_ampiezza.txt                         confronto tra le ampiezze provate
#     prestazioni_training.txt                    efficienza e purezza per gruppo, sul
#                                                 training e su vetrini mai visti, e
#                                                 matrice di migrazione sul training
#     piani_2d_per_gruppo.png                     1° x 2° descrittore di ogni gruppo
#     impronta_mediane_classi.png                 mediane per gruppo (z-score)
#     matrice_migrazione_training.png             dove finiscono le cellule di ogni gruppo
# =====================================================================

import argparse
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
import numpy as np
import pandas as pd

VALID_CLASSES = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12]
CLASS_NAMES = {
    0: "Normale", 1: "Macrocita", 2: "Microcita", 3: "Sferocita",
    4: "Bersaglio", 5: "Stomatocita", 6: "Ovalocita", 7: "Dacriocita",
    8: "Burr cell", 9: "Schistocita", 11: "Ipocromia", 12: "Ellittocita",
}

# Tutti i descrittori della macro, tranne le misure di dimensione che
# ripetono l'area (Perimeter, EquivDiam, Feret, MinFeret).
CANDIDATE_DESCRIPTORS = (
    ["Area", "Formfactor", "Roundness", "AspectRatio", "Convexity", "Solidity",
     "Compactness", "Mean", "StdDev", "Skew", "Roughness", "Uniformity",
     "Entropy", "CenterRatio", "FDdev"]
    + [f"FDp{u}" for u in range(2, 9)]
    + [f"FDm{u}" for u in range(1, 9)]
)
N_DESC = 3          # descrittori scelti per gruppo (piu' l'Area, se ALWAYS_AREA)
ALWAYS_AREA = True  # aggiunge sempre l'Area se non e' gia' tra i descrittori scelti
RHO_MAX = 0.8       # correlazione massima ammessa tra i descrittori di un gruppo
WIDTHS = [(25, 75), (10, 90), (5, 95), (2.5, 97.5), (1, 99)]   # ampiezze provate

# colori (palette validata per daltonici): gruppo, vicino, altri
C_GROUP, C_NEIGH, C_OTHER = "#257de0", "#f47230", "#b4b4b4"
INK, INK2 = "#191919", "#666666"


def auc_sep(y, x):
    """Separazione |AUC - 0.5| * 2 tra y = 1 e y = 0 lungo il descrittore x."""
    y = np.asarray(y, bool)
    n1, n0 = y.sum(), (~y).sum()
    if n1 == 0 or n0 == 0:
        return 0.0
    r = pd.Series(x).rank().to_numpy()          # ranghi medi per i pari merito
    auc = (r[y].sum() - n1 * (n1 + 1) / 2) / (n1 * n0)
    return abs(auc - 0.5) * 2


def choose_descriptors(sub, rho):
    """Per ogni gruppo: lista di (descrittore, ruolo, sep_resto, sep_vicino) e il vicino."""
    choice = {}
    for c in VALID_CLASSES:
        y = (sub["class"] == c).to_numpy()
        sep_rest = {d: auc_sep(y, sub[d]) for d in CANDIDATE_DESCRIPTORS}
        d1 = max(sep_rest, key=sep_rest.get)

        med_c = sub.loc[y, d1].median()
        meds = sub.groupby("class")[d1].median()
        neigh = min((oc for oc in VALID_CLASSES if oc != c), key=lambda oc: abs(meds[oc] - med_c))

        pair = sub[sub["class"].isin([c, neigh])]
        yp = (pair["class"] == c).to_numpy()
        sep_pair = {d: auc_sep(yp, pair[d]) for d in CANDIDATE_DESCRIPTORS}

        chosen = [d1]
        ok = [d for d in CANDIDATE_DESCRIPTORS if d not in chosen and abs(rho.loc[d, d1]) < RHO_MAX]
        d2 = max(ok, key=sep_pair.get)
        chosen.append(d2)
        ok = [d for d in CANDIDATE_DESCRIPTORS
              if d not in chosen and all(abs(rho.loc[d, x]) < RHO_MAX for x in chosen)]
        d3 = max(ok, key=lambda d: sep_rest[d] + 0.5 * sep_pair[d])
        chosen.append(d3)

        roles = ["1° Filtro generale (vs resto)",
                 f"2° Filtro fine (vs {CLASS_NAMES[neigh]})",
                 "3° Conferma"]
        if ALWAYS_AREA and "Area" not in chosen:
            chosen.append("Area")
            roles.append("4° Dimensione (sempre)")
        choice[c] = {
            "neighbour": neigh,
            "desc": [(d, r, sep_rest[d], sep_pair[d]) for d, r in zip(chosen, roles)],
        }
    return choice


def build_ranges(sub, choice, lo_q, hi_q):
    """Range [P_lo, P_hi] e (mediana, IQR) di ogni descrittore scelto, per gruppo."""
    rng = {}
    for c in VALID_CLASSES:
        cd = sub[sub["class"] == c]
        rng[c] = []
        for d, *_ in choice[c]["desc"]:
            q = cd[d].quantile([lo_q / 100, 0.25, 0.5, 0.75, hi_q / 100])
            rng[c].append((d, q.iloc[0], q.iloc[1], q.iloc[2], q.iloc[3], q.iloc[4]))
    return rng


def assign(df, rng):
    """Gruppo assegnato a ogni cellula (-1 = ignota) e numero di gruppi di cui rispetta la regola."""
    n = len(df)
    inside = np.zeros((n, len(VALID_CLASSES)), bool)
    dist = np.full((n, len(VALID_CLASSES)), np.inf)
    for j, c in enumerate(VALID_CLASSES):
        ok = np.ones(n, bool)
        dd = np.zeros(n)
        for d, lo, p25, med, p75, hi in rng[c]:
            x = df[d].to_numpy()
            ok &= (x >= lo) & (x <= hi)
            dd += np.abs(x - med) / max(p75 - p25, 1e-12)
        inside[:, j] = ok
        dist[:, j] = np.where(ok, dd / len(rng[c]), np.inf)
    best = np.argmin(dist, axis=1)
    pred = np.where(inside.any(axis=1), np.array(VALID_CLASSES)[best], -1)
    return pred, inside.sum(axis=1)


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
    return pd.DataFrame(rows, columns=["class", "cellule", "assegnate", "corrette",
                                       "efficienza", "purezza", "F1"])


def pick_width(sub, choice):
    """Prova le ampiezze WIDTHS e restituisce quella con l'F1 medio piu' alto, piu' le righe del confronto."""
    y = sub["class"].to_numpy()
    lines, best = [], None
    for lo_q, hi_q in WIDTHS:
        pred, nin = assign(sub, build_ranges(sub, choice, lo_q, hi_q))
        s = scores(y, pred)
        f1 = s["F1"].mean()
        lines.append(f"{f'P{lo_q:g}-P{hi_q:g}':<14}{np.mean(nin == 0):>9.1%}{np.mean(nin > 1):>12.1%}"
                     f"{s['efficienza'].mean():>12.1%}{s['purezza'].mean():>10.1%}{f1:>8.3f}")
        if best is None or f1 > best[0]:
            best = (f1, lo_q, hi_q)
    return best[1], best[2], lines


def fit(sub):
    """Tutto il metodo su un insieme di cellule: descrittori, ampiezza, range."""
    rho = sub[CANDIDATE_DESCRIPTORS].rank().corr()        # correlazione di Spearman
    choice = choose_descriptors(sub, rho)
    lo, hi, lines = pick_width(sub, choice)
    return choice, lo, hi, build_ranges(sub, choice, lo, hi), lines


def slide_folds(images, k=5, block=5):
    """Divide le immagini in k parti a blocchi di `block` immagini consecutive (stesso vetrino nella stessa parte)."""
    blocks = (np.asarray(images) - 1) // block
    ub = np.unique(blocks)
    fold_of = {b: i % k for i, b in enumerate(ub)}
    return np.array([fold_of[b] for b in blocks])


def main():
    here = Path(__file__).resolve().parent
    root = here.parent.parent
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", default=str(root / "results" / "train" / "cells_good.csv"))
    ap.add_argument("--out", default=None)
    a = ap.parse_args()
    csv_path = Path(a.input)
    if not csv_path.exists():
        raise SystemExit(f"ERRORE: non trovo {csv_path}")
    out = Path(a.out) if a.out else here / "risultati_training"
    out.mkdir(parents=True, exist_ok=True)

    df = pd.read_csv(csv_path)
    sub = df[df["class"].isin(VALID_CLASSES)].copy()
    if "motivo" in sub.columns:
        sub = sub[sub["motivo"].isna() | (sub["motivo"] == "")]
    sub["Convexity"] = sub["Convexity"].clip(upper=1.0)
    for d in CANDIDATE_DESCRIPTORS:
        sub[d] = sub[d].fillna(sub[d].median())
    y = sub["class"].to_numpy()
    print(f"Cellule usate: {len(sub)} (da {csv_path})")

    # 1) e 2) scelta dei descrittori e dell'ampiezza dei range, su tutto il training
    choice, LO, HI, rng, wlines = fit(sub)
    lines = ["SCELTA DELL'AMPIEZZA DEI RANGE (sulle cellule di training)", "",
             "Per ogni ampiezza: quota di cellule che non rientrano in nessun gruppo (ignote),",
             "che rientrano in piu' gruppi, ed efficienza, purezza e F1 medi sui 12 gruppi.", "",
             f"{'Range':<14}{'ignote':>9}{'piu gruppi':>12}{'efficienza':>12}{'purezza':>10}{'F1':>8}"]
    lines += wlines
    lines += ["", f"Scelta: P{LO:g}-P{HI:g} (F1 medio piu' alto).",
              "Attenzione: sono valori sul training, ottimistici, perche' i range sono",
              "costruiti su queste stesse cellule. Il giudizio vero e' sul test."]
    (out / "scelta_ampiezza.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))

    # prova su vetrini mai visti: si rifa' tutto il metodo su 4 parti del training e si prova sulla quinta
    fold = slide_folds(sub["image"])
    pred_cv = np.empty(len(sub), int)
    for k in range(5):
        tr, te = fold != k, fold == k
        _, _, _, rng_k, _ = fit(sub[tr])
        pred_cv[te] = assign(sub[te], rng_k)[0]
    s_cv = scores(y, pred_cv)

    pred, nin = assign(sub, rng)

    # 3) tabella dei range
    rows = []
    for c in VALID_CLASSES:
        for (d, role, sr, sp), (_, lo, p25, med, p75, hi) in zip(choice[c]["desc"], rng[c]):
            rows.append({
                "Classe_ID": c, "Tipologia_Cellula": CLASS_NAMES[c], "Ruolo_Descrittore": role,
                "Descrittore": d, f"P{LO:g}": round(lo, 4), "P25": round(p25, 4),
                "Mediana": round(med, 4), "P75": round(p75, 4), f"P{HI:g}": round(hi, 4),
                "Range": f"{lo:.4f} - {hi:.4f}",
                "Sep_vs_Resto": round(sr, 3), "Sep_vs_Vicino": round(sp, 3),
            })
    rules = pd.DataFrame(rows)
    rules.to_csv(out / "descrittori_range_per_classe.csv", index=False)
    head = (f"RANGE DEI DESCRITTORI PER GRUPPO (training, range P{LO:g}-P{HI:g})\n"
            "Regola: una cellula rispetta la regola di un gruppo se tutti i descrittori del gruppo sono nel Range.\n"
            "Se rispetta piu' regole va al gruppo con distanza minore dalle mediane (in unita' di P75-P25);\n"
            "se non ne rispetta nessuna e' ignota.\n"
            "Sep = separazione (0 = nulla, 1 = perfetta) dal resto dei gruppi e dal gruppo vicino.\n\n")
    (out / "descrittori_range_per_classe.txt").write_text(head + rules.to_string(index=False) + "\n", encoding="utf-8")

    # 4) prestazioni sul training e matrice di migrazione
    s = scores(y, pred)
    labels = VALID_CLASSES + [-1]
    mig = pd.crosstab(pd.Series(y, name="vero"), pd.Series(pred, name="assegnato")) \
            .reindex(index=VALID_CLASSES, columns=labels, fill_value=0)
    t = [f"PRESTAZIONI DEL METODO DEI RANGE (range P{LO:g}-P{HI:g})", "",
         "training: regole costruite e provate sulle stesse cellule (ottimistico);",
         "vetrini nuovi: regole costruite su 4/5 dei vetrini di training e provate sul restante 1/5,",
         "a turno (5 volte), con tutto il metodo rifatto ogni volta: e' la stima di cosa aspettarsi dal test.", "",
         f"{'':<18}{'':>8}{'--- training ---':>24}{'--- vetrini nuovi ---':>26}",
         f"{'Gruppo':<18}{'cellule':>8}{'efficienza':>12}{'purezza':>12}{'efficienza':>13}{'purezza':>13}"]
    for (_, r), (_, rc) in zip(s.iterrows(), s_cv.iterrows()):
        t.append(f"{str(int(r['class'])) + ' ' + CLASS_NAMES[int(r['class'])]:<18}{int(r['cellule']):>8}"
                 f"{r['efficienza']:>12.1%}{r['purezza']:>12.1%}{rc['efficienza']:>13.1%}{rc['purezza']:>13.1%}")
    t.append(f"{'Media':<18}{'':>8}{s['efficienza'].mean():>12.1%}{s['purezza'].mean():>12.1%}"
             f"{s_cv['efficienza'].mean():>13.1%}{s_cv['purezza'].mean():>13.1%}")
    t.append(f"{'F1 medio':<18}{'':>8}{s['F1'].mean():>24.3f}{s_cv['F1'].mean():>26.3f}")
    t += ["", f"Ignote: {np.mean(pred == -1):.1%} sul training, {np.mean(pred_cv == -1):.1%} sui vetrini nuovi; "
          f"in piu' gruppi prima della scelta (training): {np.mean(nin > 1):.1%}", "",
          "MATRICE DI MIGRAZIONE SUL TRAINING (righe = gruppo vero, colonne = gruppo assegnato, -1 = ignota)", "",
          mig.rename(index=lambda c: f"{c} {CLASS_NAMES[c]}").to_string()]
    (out / "prestazioni_training.txt").write_text("\n".join(t) + "\n", encoding="utf-8")

    # 5) grafici
    plt.rcParams.update({"font.size": 9, "axes.edgecolor": INK2, "axes.labelcolor": INK,
                         "xtick.color": INK2, "ytick.color": INK2, "axes.titlecolor": INK})

    # 5a) piano 1° x 2° descrittore per ogni gruppo
    fig, axes = plt.subplots(3, 4, figsize=(17, 12.5))
    rs = np.random.RandomState(42)
    for ax, c in zip(axes.flat, VALID_CLASSES):
        (dx, *_), (dy, *_) = choice[c]["desc"][0], choice[c]["desc"][1]
        nb = choice[c]["neighbour"]
        others = sub[~sub["class"].isin([c, nb])]
        oth = others.iloc[rs.choice(len(others), min(1500, len(others)), replace=False)]
        ax.scatter(oth[dx], oth[dy], s=4, color=C_OTHER, alpha=0.35, lw=0, label="altri gruppi")
        for cc, col, lab in [(nb, C_NEIGH, f"{nb} {CLASS_NAMES[nb]} (vicino)"), (c, C_GROUP, f"{c} {CLASS_NAMES[c]}")]:
            cd = sub[sub["class"] == cc]
            smp = cd.iloc[rs.choice(len(cd), min(400, len(cd)), replace=False)]
            ax.scatter(smp[dx], smp[dy], s=7, color=col, alpha=0.45, lw=0, label=lab)
        # rettangolo della regola del gruppo sui due descrittori
        (_, xlo, *_, xhi), (_, ylo, *_, yhi) = rng[c][0], rng[c][1]
        ax.add_patch(plt.Rectangle((xlo, ylo), xhi - xlo, yhi - ylo, fill=False,
                                   edgecolor=C_GROUP, lw=2))
        xs = sub[dx].quantile([0.005, 0.995]); ys = sub[dy].quantile([0.005, 0.995])
        padx = (xs.iloc[1] - xs.iloc[0]) * 0.05; pady = (ys.iloc[1] - ys.iloc[0]) * 0.05
        ax.set_xlim(min(xs.iloc[0], xlo) - padx, max(xs.iloc[1], xhi) + padx)
        ax.set_ylim(min(ys.iloc[0], ylo) - pady, max(ys.iloc[1], yhi) + pady)
        ax.set_xlabel(dx); ax.set_ylabel(dy)
        ax.set_title(f"{c} {CLASS_NAMES[c]}", fontsize=10.5, fontweight="bold", loc="left")
        ax.grid(True, color="#e6e6e6", lw=0.6); ax.set_axisbelow(True)
        for sp_ in ("top", "right"):
            ax.spines[sp_].set_visible(False)
        leg = ax.legend(loc="best", fontsize=7.5, markerscale=2.2, frameon=True, framealpha=0.9)
        leg.get_frame().set_edgecolor("#dddddd")
    fig.suptitle(f"Per ogni gruppo: 1° descrittore (asse x) e 2° descrittore (asse y). "
                 f"Il rettangolo blu e' il range P{LO:g}-P{HI:g} del gruppo.",
                 fontsize=11.5, color=INK, x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0, 1, 0.97))
    fig.savefig(out / "piani_2d_per_gruppo.png", dpi=150)
    plt.close(fig)

    # 5b) impronta: mediane per gruppo dei descrittori scelti, in z-score tra gruppi
    used = []
    for c in VALID_CLASSES:
        for d, *_ in choice[c]["desc"]:
            if d not in used:
                used.append(d)
    used = [d for d in CANDIDATE_DESCRIPTORS if d in used]
    med = sub.groupby("class")[used].median().reindex(VALID_CLASSES)
    z = (med - med.mean()) / med.std()
    div = LinearSegmentedColormap.from_list("div", ["#1757ac", "#efefef", "#c93a3b"])
    fig, ax = plt.subplots(figsize=(1.0 + 0.62 * len(used), 6.2))
    im = ax.imshow(z.values, cmap=div, vmin=-2.5, vmax=2.5, aspect="auto")
    ax.set_xticks(range(len(used))); ax.set_xticklabels(used, rotation=40, ha="right")
    ax.set_yticks(range(len(VALID_CLASSES)))
    ax.set_yticklabels([f"{c} {CLASS_NAMES[c]}" for c in VALID_CLASSES])
    for i in range(z.shape[0]):
        for j in range(z.shape[1]):
            v = z.values[i, j]
            ax.text(j, i, f"{v:+.1f}", ha="center", va="center", fontsize=7.5,
                    color="white" if abs(v) > 1.5 else INK)
    ax.set_title("Mediana di ogni gruppo rispetto agli altri gruppi (z-score), descrittori scelti",
                 loc="left", fontsize=10.5)
    cb = fig.colorbar(im, ax=ax, fraction=0.03, pad=0.02)
    cb.set_label("sotto la media dei gruppi  <-  0  ->  sopra")
    fig.tight_layout()
    fig.savefig(out / "impronta_mediane_classi.png", dpi=150)
    plt.close(fig)

    # 5c) matrice di migrazione in percentuale della riga
    pct = mig.div(mig.sum(axis=1), axis=0) * 100
    seq = LinearSegmentedColormap.from_list("seq", ["#ffffff", "#cce3fd", "#519ced", "#1757ac", "#0e3d7e"])
    fig, ax = plt.subplots(figsize=(11, 7.5))
    im = ax.imshow(pct.values, cmap=seq, vmin=0, vmax=100, aspect="auto")
    ax.set_xticks(range(len(labels)))
    ax.set_xticklabels([f"{c} {CLASS_NAMES[c]}" for c in VALID_CLASSES] + ["ignota"], rotation=40, ha="right")
    ax.set_yticks(range(len(VALID_CLASSES)))
    ax.set_yticklabels([f"{c} {CLASS_NAMES[c]}" for c in VALID_CLASSES])
    for i in range(pct.shape[0]):
        for j in range(pct.shape[1]):
            v = pct.values[i, j]
            if v >= 0.5:
                ax.text(j, i, f"{v:.0f}", ha="center", va="center", fontsize=7.5,
                        color="white" if v > 55 else INK)
    ax.set_xlabel("gruppo assegnato dalla regola"); ax.set_ylabel("gruppo vero (Chula)")
    ax.set_title(f"Training: dove finiscono le cellule di ogni gruppo (% della riga, range P{LO:g}-P{HI:g})",
                 loc="left", fontsize=10.5)
    fig.colorbar(im, ax=ax, fraction=0.03, pad=0.02).set_label("% delle cellule del gruppo vero")
    fig.tight_layout()
    fig.savefig(out / "matrice_migrazione_training.png", dpi=150)
    plt.close(fig)

    print(f"\nRisultati salvati in {out}")


if __name__ == "__main__":
    main()
