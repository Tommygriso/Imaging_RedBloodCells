# Risultati

- `train/`: risultati della macro di training (`Macros/rbc_training.ijm`) sulle immagini di `split/train`.
- `test/`: risultati della macro di test sulle immagini di `split/test` (più avanti).

Ogni cartella contiene `cells.csv`, `labels.csv`, `summary.csv` e la cartella `qc/`. I file si aprono con Excel, Numbers o Python (pandas). Con Excel in italiano usare **Dati > Da testo/CSV** con separatore "virgola" e separatore decimale "punto".

## `cells.csv` – una riga per cellula

Contiene tutte le cellule segmentate che **non toccano il bordo**, con o senza etichetta. Per l'analisi si usano solo le righe con `class` ≥ 0.

| Colonna | Significato |
| --- | --- |
| `image` | numero dell'immagine |
| `cell` | numero dell'oggetto nell'immagine (lo stesso di `labels.csv`) |
| `class` | classe di Chula (0–12); **−1** = nessuna etichetta, **−2** = due o più etichette (cellule unite) |
| `snapped` | 1 se l'etichetta è stata assegnata con la tolleranza di 5 px (punto appena fuori dal contorno), 0 altrimenti. Nell'analisi dei descrittori conviene escludere queste cellule: possono essere frammenti di cellule pallide |
| `X`, `Y` | centroide (px) |
| `Area`, `Perimeter`, `EquivDiam`, `Feret`, `MinFeret` | dimensione (px) |
| `Formfactor`, `Roundness`, `AspectRatio`, `Convexity`, `Solidity`, `Compactness` | forma |
| `Mean`, `StdDev`, `Skew`, `Roughness`, `Uniformity`, `Entropy`, `CenterRatio` | intensità e texture sul canale verde corretto (sfondo ≈ 200) |
| `FDdev` | deviazione complessiva dal cerchio secondo Fourier (0 = cerchio) |
| `FDp2` … `FDp8` | \|a(u)\|/\|a(1)\| per u = 2…8 |
| `FDm1` … `FDm8` | \|a(−u)\|/\|a(1)\| per u = 1…8 (`FDm1` misura l'allungamento ellittico) |

Le definizioni esatte dei descrittori sono in `Macros/README.md`.

Classi: 0 normale, 1 macrocita, 2 microcita, 3 sferocita, 4 cellula a bersaglio, 5 stomatocita, 6 ovalocita, 7 dacriocita, 8 burr cell, 9 schistocita, 10 non categorizzata, 11 ipocromia, 12 ellittocita.

## `labels.csv` – una riga per etichetta di Chula

Serve a calcolare l'**efficienza di segmentazione** per ogni classe.

| Colonna | Significato |
| --- | --- |
| `image` | numero dell'immagine |
| `x`, `y` | posizione dell'etichetta (px) |
| `class` | classe di Chula |
| `outcome` | `found`, `merged`, `edge` o `not_found` (vedi sotto) |
| `cell` | numero della cellula in cui cade (vuoto per `edge` e `not_found`) |
| `snapped` | 1 se il punto cadeva fuori da ogni oggetto ed è stato assegnato all'oggetto più vicino entro 5 px, 0 altrimenti |

| `outcome` | Significato |
| --- | --- |
| `found` | cade in una cellula segmentata con una sola etichetta |
| `merged` | cade in una cellula che contiene anche altre etichette |
| `edge` | cade in una cellula che tocca il bordo: si esclude dai conteggi |
| `not_found` | non cade in nessuna cellula, nemmeno entro 5 px: persa dalla segmentazione |

Efficienza di segmentazione della classe c = `found` / (`found` + `merged` + `not_found`), contando solo le righe di classe c e sommando su tutte le immagini. Conviene riportarla in due versioni: con tutte le etichette `found`, e contando come perse quelle con `snapped = 1`. La differenza mostra quanto pesa la tolleranza.

## `summary.csv` – una riga per immagine

| Colonna | Significato |
| --- | --- |
| `image` | numero dell'immagine |
| `bg_peak_green` | picco dell'istogramma del verde prima della correzione (livello dello sfondo) |
| `otsu_threshold` | soglia di Otsu usata, sull'immagine corretta |
| `median_area_px` | area mediana degli oggetti (usata solo per i filtri) |
| `n_cells` | cellule segmentate non sul bordo |
| `n_cells_edge` | oggetti che toccano il bordo |
| `n_labels` | etichette di Chula nell'immagine |
| `n_found`, `n_merged`, `n_edge`, `n_not_found` | etichette per esito |

## `qc/` – immagini di controllo

L'immagine originale con i contorni trovati:

| Colore | Significato |
| --- | --- |
| verde | cellula con un'etichetta |
| giallo | cellula senza etichetta |
| magenta | cellule unite (più etichette nello stesso contorno) |
| grigio | oggetto che tocca il bordo (escluso) |
| cerchio rosso | etichetta di Chula non trovata dalla segmentazione |
| cerchio arancione | etichetta assegnata con la tolleranza di 5 px (`snapped = 1`) |
