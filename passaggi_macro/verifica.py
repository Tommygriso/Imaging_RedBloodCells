"""Controlla che gli step di passaggi_macro diano gli stessi risultati della macro principale.

Gli step ripetono la segmentazione di Macros/rbc_training.ijm. Questo script confronta i loro
output con i risultati della macro principale in results/train (le immagini di
passaggi_macro/immagini sono tutte del training):
  - step 1: picco del canale verde              <-> summary.csv (bg_peak_green)
  - step 2: soglia di Otsu e area mediana       <-> summary.csv
  - step 4: cellule, cellule sul bordo e sul bastoncino <-> summary.csv
  - step 5: ogni etichetta (cella, snapped, esito) <-> labels.csv
  - step 6: classe, motivo e problemi di ogni cellula <-> cells_all.csv
  - step 7: tutti i descrittori di ogni cellula  <-> cells_all.csv

Si lancia dalla cartella principale del progetto, dopo aver fatto girare gli step:
    python3 passaggi_macro/verifica.py
Se qualcosa non torna, la macro principale e gli step non fanno piu' la stessa cosa.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

PASSAGGI = Path(__file__).resolve().parent
RISULTATI = PASSAGGI.parent / "results" / "train"
MOTIVI = ["senza_etichetta", "classe_10", "unite", "bordo", "bastoncino", "snapped"]
DESCRITTORI = ["X", "Y", "Area", "Perimeter", "EquivDiam", "Feret", "MinFeret", "Formfactor", "Roundness",
               "AspectRatio", "Convexity", "Solidity", "Compactness", "Mean", "StdDev", "Skew", "Roughness",
               "Uniformity", "Entropy", "CenterRatio", "FDdev"] + \
              [f"FDp{u}" for u in range(2, 9)] + [f"FDm{u}" for u in range(1, 9)]


def leggi_info(path):
    """Righe 'chiave = valore   (spiegazione)' -> dizionario."""
    d = {}
    for riga in path.read_text(encoding="utf-8").splitlines():
        if " = " in riga and not riga.startswith(" "):
            k, v = riga.split(" = ", 1)
            d[k.strip()] = v.split("   (")[0].split(" (")[0].strip()
    return d


def main():
    summary = pd.read_csv(RISULTATI / "summary.csv")
    labels = pd.read_csv(RISULTATI / "labels.csv")
    cells = pd.read_csv(RISULTATI / "cells_all.csv")
    for df in (summary, labels, cells):
        df["image"] = df["image"].astype(str)

    immagini = sorted(p.stem for p in (PASSAGGI / "immagini").glob("*.jpg"))
    errori = []

    def controlla(nome, ok, dettaglio=""):
        print(f"  {'ok ' if ok else 'NO '} {nome}" + (f": {dettaglio}" if dettaglio and not ok else ""))
        if not ok:
            errori.append(f"{img}: {nome}")

    for img in immagini:
        print(f"Immagine {img}")
        s = summary[summary.image == img]
        if s.empty:
            print("  (non e' nei risultati del training: niente confronto)")
            continue
        s = s.iloc[0]
        out = lambda n: PASSAGGI / f"step_{n}" / "output"

        i1 = leggi_info(out(1) / f"{img}_step1_info.txt")
        controlla("step 1, picco del canale verde", int(i1["verde_picco"]) == s.bg_peak_green)
        i2 = leggi_info(out(2) / f"{img}_step2_info.txt")
        controlla("step 2, soglia di Otsu", int(i2["soglia_otsu"]) == s.otsu_threshold)
        controlla("step 2, area mediana", int(float(i2["area_mediana_px"])) == s.median_area_px)
        i4 = leggi_info(out(4) / f"{img}_step4_info.txt")
        controlla("step 4, numero di cellule", int(i4["oggetti_tenuti"]) == s.n_cells)
        controlla("step 4, cellule sul bordo", int(i4["cellule_sul_bordo"]) == s.n_cells_edge)
        controlla("step 4, cellule sul bastoncino", int(i4["cellule_sul_bastoncino"]) == s.n_cells_fiber)

        e5 = pd.read_csv(out(5) / f"{img}_step5_etichette.csv")
        l = labels[labels.image == img].reset_index(drop=True)
        ok = len(e5) == len(l) and (e5.x.values == l.x.values).all() and (e5.y.values == l.y.values).all() \
            and (e5.classe.values == l["class"].values).all() and (e5.snapped.values == l.snapped.values).all() \
            and (e5.esito.values == l.outcome.values).all() \
            and np.array_equal(e5.cella.fillna(0).values, l.cell.fillna(0).values)
        controlla(f"step 5, {len(e5)} etichette (cella, snapped, esito)", ok)

        m6 = pd.read_csv(out(6) / f"{img}_step6_motivi.csv")
        c = cells[cells.image == img].sort_values("cell").reset_index(drop=True)
        mot_macro = c.motivo.fillna("buona").replace("", "buona").values
        ok = len(m6) == len(c) and (m6.cella.values == c.cell.values).all() \
            and (m6.classe.values == c["class"].values).all() and (m6.motivo.values == mot_macro).all() \
            and all((m6[k].values == c[k].values).all() for k in MOTIVI)
        controlla(f"step 6, {len(m6)} cellule (classe, motivo, problemi)", ok)

        d7 = pd.read_csv(out(7) / f"{img}_step7_descrittori.csv")
        ok = len(d7) == len(c)
        peggiore = ""
        if ok:
            diff = np.abs(d7[DESCRITTORI].values - c[DESCRITTORI].values)
            tol = 1e-3 * np.maximum(1, np.abs(c[DESCRITTORI].values))   # la macro scrive 2-5 decimali
            ok = bool((diff <= tol).all())
            j = np.unravel_index(np.argmax(diff / tol), diff.shape)
            peggiore = f"{DESCRITTORI[j[1]]} della cella {j[0] + 1}: {d7[DESCRITTORI].values[j]} contro {c[DESCRITTORI].values[j]}"
        controlla(f"step 7, {len(DESCRITTORI)} descrittori di {len(d7)} cellule", ok, peggiore)

    print()
    if errori:
        print("ATTENZIONE: gli step non coincidono con la macro principale in:")
        for e in errori:
            print("  -", e)
        sys.exit(1)
    print("Tutto coincide: gli step fanno esattamente quello che fa la macro principale.")


if __name__ == "__main__":
    main()
