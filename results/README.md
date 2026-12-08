# Risultati

- `train/`: risultati della macro (`Macros/rbc_training.ijm`) sulle 449 immagini di `split/train`. Le cellule buone (`cells_good.csv`) sono quelle su cui si costruisce il modello (`analisi/logistica/regressione_logistica.py`).
- `test/`: risultati della **stessa macro** (`Macros/rbc_training.ijm`) sulle 172 immagini di `split/test`. Si usa la stessa macro perché segmentazione e descrittori devono essere identici a quelli del training. I file sono gli stessi di `train/`, ma nel test si usano solo `cells_all.csv` e `labels.csv`, che legge lo script di valutazione (`analisi/logistica/valuta_test.py`). `cells_good.csv`, `cells_discarded.csv` e `riepilogo_scarti.txt` seguono le regole del training e nel test non servono: le etichette escluse nel test sono contate in `analisi/logistica/risultati_test/riepilogo_test.txt`. Come si contano le etichette nel test: `roadmap/Criteri_di_esclusione.md`, sezione "Regole della fase di test".
- `Old results/`: risultati delle versioni precedenti, solo sul computer di chi li ha prodotti (non sono su GitHub; vedi `VERSIONI.md`).

Le immagini di controllo `qc/` non sono nel repository: si ottengono facendo girare la macro, oppure si scaricano dagli zip allegati alle release su GitHub (`qc_v3_train_test.zip` nella release `v3`, per training e test).

I file `.csv` si aprono con Excel, Numbers o Python (pandas). Con Excel in italiano usare **Dati > Da testo/CSV** con separatore "virgola" e separatore decimale "punto".

## Quale file usare

| File | Contenuto | Quando serve |
| --- | --- | --- |
| `cells_good.csv` | solo le cellule buone | nel training, **per costruire il modello** e studiare i descrittori |
| `cells_discarded.csv` | solo le cellule scartate, con il motivo | per vedere cosa si scarta (per esempio i descrittori falsati delle cellule sul bordo) |
| `cells_all.csv` | tutte le cellule segmentate | le due precedenti insieme; nel test è il file che lo script di valutazione classifica |
| `labels.csv` | una riga per etichetta di Chula | per i conteggi per gruppo e, nel test, per confrontare le assegnazioni con le etichette |
| `summary.csv` | una riga per immagine | per controllare un'immagine che sembra strana |
| `riepilogo_scarti.txt` | quante cellule si scartano e perché, in totale e per gruppo | per il paper (solo nel training) |
| `qc/` | immagini con i contorni colorati | per controllare a occhio |

## `cells_all.csv`, `cells_good.csv`, `cells_discarded.csv` – una riga per cellula

I tre file hanno le stesse colonne.

| Colonna | Significato |
| --- | --- |
| `image` | numero dell'immagine |
| `cell` | numero dell'oggetto nell'immagine (lo stesso di `labels.csv` e dei numeri nelle immagini `qc`) |
| `class` | classe di Chula (0–12); **−1** = nessuna etichetta, **−2** = due o più etichette (cellule unite) |
| `motivo` | primo motivo di scarto, vuoto per le cellule buone (vedi sotto) |
| `senza_etichetta`, `classe_10`, `unite`, `bordo`, `bastoncino`, `snapped` | 1 se la cellula ha quel problema, 0 altrimenti (una cellula può averne più d'uno) |
| `X`, `Y` | centroide (px) |
| `Area`, `Perimeter`, `EquivDiam`, `Feret`, `MinFeret` | dimensione (px) |
| `Formfactor`, `Roundness`, `AspectRatio`, `Convexity`, `Solidity`, `Compactness` | forma |
| `Mean`, `StdDev`, `Skew`, `Roughness`, `Uniformity`, `Entropy`, `CenterRatio` | intensità e texture sul canale verde corretto (sfondo ≈ 200) |
| `FDdev` | deviazione complessiva dal cerchio secondo Fourier (0 = cerchio) |
| `FDp2` … `FDp8` | \|a(u)\|/\|a(1)\| per u = 2…8 |
| `FDm1` … `FDm8` | \|a(−u)\|/\|a(1)\| per u = 1…8 (`FDm1` misura l'allungamento ellittico) |

Le definizioni esatte dei descrittori sono in `Macros/README.md`.

**Motivi di scarto**, nell'ordine in cui si sceglie il primo:

| `motivo` | Significato |
| --- | --- |
| `senza_etichetta` | nessun punto di Chula nella cellula |
| `classe_10` | etichettata "uncategorised" (classe 10) |
| `unite` | due o più etichette nella stessa cellula |
| `bordo` | la cellula tocca il bordo dell'immagine |
| `bastoncino` | la cellula tocca lo sporco fisso sull'ottica (immagini 1–49) |
| `snapped` | l'etichetta è stata assegnata con la tolleranza di 5 px |

Perché si scartano: `roadmap/Criteri_di_esclusione.md`.

Classi: 0 normale, 1 macrocita, 2 microcita, 3 sferocita, 4 cellula a bersaglio, 5 stomatocita, 6 ovalocita, 7 dacriocita, 8 burr cell, 9 schistocita, 10 non categorizzata, 11 ipocromia, 12 ellittocita.

## `labels.csv` – una riga per etichetta di Chula

| Colonna | Significato |
| --- | --- |
| `image` | numero dell'immagine |
| `x`, `y` | posizione dell'etichetta (px) |
| `class` | classe di Chula |
| `outcome` | esito della segmentazione: `found`, `merged`, `edge` o `not_found` (vedi sotto) |
| `motivo` | `buona`, `non_trovata`, oppure il motivo di scarto della cellula in cui cade |
| `cell` | numero della cellula in cui cade (vuoto se non trovata) |
| `snapped` | 1 se il punto cadeva fuori da ogni oggetto ed è stato assegnato all'oggetto più vicino entro 5 px, 0 altrimenti |

| `outcome` | Significato |
| --- | --- |
| `found` | cade in una cellula segmentata con una sola etichetta, non sul bordo |
| `merged` | cade in una cellula che contiene anche altre etichette, non sul bordo |
| `edge` | cade in una cellula che tocca il bordo (anche se contiene altre etichette) |
| `not_found` | non cade in nessuna cellula, nemmeno entro 5 px: persa dalla segmentazione |

Le etichette con `motivo` = `buona` sono tante quante le righe di `cells_good.csv`. Un'etichetta snapped prende l'`outcome` della cellula a cui è assegnata (di solito `found`, ma anche `edge` o `merged`): la tolleranza serve a non contarla come `not_found`. Nel test lo script di valutazione non usa `outcome` né `motivo`: prende la cellula collegata (`cell`) e ne guarda le colonne `bordo`, `bastoncino` e `unite` in `cells_all.csv` (regole in `roadmap/Criteri_di_esclusione.md`).

## `summary.csv` – una riga per immagine

| Colonna | Significato |
| --- | --- |
| `image` | numero dell'immagine |
| `bg_peak_green` | picco dell'istogramma del verde prima della correzione (livello dello sfondo) |
| `otsu_threshold` | soglia di Otsu usata, sull'immagine corretta |
| `median_area_px` | area mediana degli oggetti (usata solo per i filtri) |
| `n_cells` | oggetti segmentati, compresi quelli sul bordo |
| `n_good`, `n_discarded` | cellule buone e scartate |
| `n_cells_edge`, `n_cells_fiber` | oggetti che toccano il bordo e oggetti che toccano il bastoncino |
| `fiber_image` | 1 se sull'immagine è stata applicata la maschera del bastoncino |
| `n_labels` | etichette di Chula nell'immagine |
| `n_found`, `n_merged`, `n_edge`, `n_not_found` | etichette per esito (`outcome`) |

## `riepilogo_scarti.txt`

Scritto alla fine del giro: un'intestazione (data, numero di immagini, cartella delle immagini) e tre parti:

1. **Cellule segmentate:** quante sono senza etichetta e, tra quelle con etichetta, quante sono buone e quante scartate per ciascun motivo (ogni cellula contata una volta, sotto il primo motivo). Sotto, quante cellule hanno ciascun problema anche insieme ad altri.
2. **Etichette di Chula per gruppo:** per ogni gruppo, quante etichette finiscono in una cellula buona, quante non sono trovate e quante finiscono in una cellula scartata, per motivo; prima in numeri, poi in percentuale.
3. **Note** su come leggere le tabelle.

## `qc/` – immagini di controllo

L'immagine originale con i contorni trovati e il numero di ogni oggetto (`cell`):

| Colore | Significato |
| --- | --- |
| verde | cellula buona |
| giallo | senza etichetta |
| bianco | classe 10 |
| magenta | cellule unite (più etichette nello stesso contorno) |
| blu | tocca il bordo |
| azzurro | tocca il bastoncino; nelle immagini 1–49 è azzurro anche il contorno della maschera |
| arancione | etichetta assegnata con la tolleranza (`snapped`) |
| cerchio rosso | etichetta di Chula non trovata dalla segmentazione |
| cerchio arancione | punto dell'etichetta assegnata con la tolleranza |

Il colore del contorno è quello del primo motivo di scarto.
