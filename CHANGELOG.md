# Versioni del progetto

Ogni versione dice in breve cosa faceva e perché si è passati alla successiva. Le versioni sono segnate su GitHub con un'etichetta (`v1`, `v2`, …): dalla pagina del repository, menu dei branch → scheda *Tags*, si scarica il progetto com'era in quella versione.

Come teniamo le versioni:

- si lavora sempre nella stessa cartella, correggendo man mano;
- quando arriva una modifica importante (per esempio una nuova macro) si aggiunge una sezione qui e, dopo averla caricata, si mette su GitHub l'etichetta della nuova versione;
- i risultati vecchi restano in `results/Old results/` sul computer di chi li ha prodotti (non vanno su GitHub). Le immagini di controllo che servono per il paper si caricano come zip allegato all'etichetta della loro versione, nella pagina *Releases* del repository.

## Prima della v1: prove scartate

- La macro di partenza, usata come riferimento (`macros/macro_segmentation.txt`), non funziona sulle immagini di Chula: soglia nella direzione sbagliata e criteri pensati per altre immagini.
- Un filtro di circolarità e un'apertura morfologica toglievano rumore, ma tagliavano le code dei dacriociti e gli schistociti piccoli: scartati, perché eliminavano proprio le cellule malate che vogliamo studiare.
- Una soglia "media − 4σ" catturava gli aloni intorno alle cellule: sostituita da Otsu sull'immagine corretta.

## v1: prima macro di training (2 dicembre 2026)

**Cosa fa.** Lo script `split_dataset.py` divide le 621 immagini etichettate in training (449) e test (172), a blocchi di 5 immagini consecutive, con ogni gruppo tra il 73% e il 76% nel training. La macro `macros/rbc_pipeline.ijm` lavora sul canale verde con correzione flat-field, soglia di Otsu, riempimento dei buchi, watershed solo sugli ammassi e filtro sull'area (da 0,15 a 3 volte la mediana). Poi collega le etichette di Chula alle cellule e calcola i descrittori per le cellule che non toccano il bordo.

**Risultati** (allora in `results/train`; oggi i `.csv` si recuperano dall'etichetta `v1`, e una copia completa con le immagini di controllo `qc` è in `results/Old results/train 1°try`), sulle 16.540 etichette del training:

| Esito dell'etichetta | Etichette | % |
|---|---:|---:|
| trovata | 15.040 | 90,9 |
| su una cellula al bordo | 925 | 5,6 |
| non trovata | 366 | 2,2 |
| unita a un'altra cellula | 209 | 1,3 |

**Cosa abbiamo capito, e perché si passa alla v2.**

- **Etichette appena fuori dal contorno.** Alcuni punti di Chula cadono qualche pixel fuori dalla cellula, cliccati sul bordo. È stata aggiunta alla macro una tolleranza di 5 px (colonna `snapped`), ma questa versione non è mai stata fatta girare. In una parte dei casi l'etichetta si aggancia a un frammento: nella v2 le cellule snapped si scartano.
- **Bastoncino.** Nelle immagini 1–49 c'è uno sporco fisso sull'ottica che si sovrappone alle cellule e ne falsa il contorno: le cellule che lo toccano vanno escluse.
- **Classe 10.** È la classe "uncategorised" di Chula: soprattutto cellule sovrapposte, piegate o irregolari. Non ha una forma comune, quindi non si possono definire regole per riconoscerla: si esclude dal training.
- **Cellule sul bordo.** Servono anche i loro descrittori, per mostrare nel paper perché si scartano.
- **Conteggi per il paper.** Serviva separare le cellule buone da quelle scartate e contare gli scarti per motivo e per gruppo.

**Problemi noti, non risolti nella v2.** Alcune cellule bersaglio e ipocromiche molto chiare vengono segmentate come anelli aperti; il watershed a volte divide in due una cellula; due cellule unite con una sola etichetta non si possono riconoscere dalle etichette.

## v2: cellule buone e scartate (3 dicembre 2026)

La macro v2 ha girato su tutte le 449 immagini di training (`results/train`, circa mezz'ora). Delle 16.540 etichette di Chula, 14.746 (89,2%) finiscono in una cellula buona; le altre sono in cellule di classe 10 (0,5%), in cellule unite (1,7%), sul bordo (5,8%), sul bastoncino (1,2%), snapped (0,7%) o non trovate (1,0%). Il dettaglio per gruppo è in `results/train/discard_summary.txt`.

Cosa cambia:

- la macro scrive tre file di cellule (`cells_all.csv`, `cells_good.csv`, `cells_discarded.csv`), con il motivo di ogni scarto;
- scrive un riepilogo `.txt` degli scarti, in totale e per gruppo;
- calcola i descrittori anche per le cellule sul bordo;
- esclude il bastoncino con una maschera fissa (`macros/fiber_mask.png`, ottenuta da `macros/make_fiber_mask.py` come mediana delle immagini 1–49);
- la spiegazione degli scarti va in `roadmap/exclusion_criteria.md`.

## Dopo la v2: due metodi provati (3–4 dicembre 2026)

Sulle cellule buone del training abbiamo costruito le regole per riconoscere i gruppi in due modi, tenuti per un giorno uno accanto all'altro in `analysis/`:

- **metodo dei range**, proposto dal gruppo: per ogni gruppo alcuni descrittori più l'Area, ciascuno con un intervallo;
- **regressione logistica**: un punteggio per gruppo, somma pesata di tutti i descrittori, trasformato in una probabilità.

È stata scelta la regressione logistica (vedi v3), perché classificava molto meglio. Usa tutti i descrittori insieme, quindi separa anche i gruppi che differiscono per una combinazione di caratteristiche, mentre gli intervalli di pochi descrittori si sovrapponevano tra gruppi simili. Inoltre dà una probabilità, che permette di dichiarare ignota una cellula incerta, e resta spiegabile con una tabella di pesi. Il metodo dei range è stato tolto, e si recupera dall'etichetta `prima-del-lavoro-autonomo`.

## v3: regressione logistica e risultati sul test (5 dicembre 2026)

Parte dal commit con l'etichetta `prima-del-lavoro-autonomo` (uguale al `main` su GitHub del 4/12) ed è stata sviluppata sul ramo `lavoro-autonomo`, un commit per ogni cambiamento. L'8 dicembre 2026 il ramo è stato unito al `main` e pubblicato con l'etichetta `v3`.

- **Metodo scelto: regressione logistica** (`analysis/`, spiegata in `METHOD.md`): 30 descrittori standardizzati, pesi imparati sulle cellule buone del training, soglia per l'ignota 0,4 scelta sul training.
- **Regole della fase di test fissate prima di applicare il modello** (`roadmap/exclusion_criteria.md`): etichette su cellule al bordo o sul bastoncino escluse, unite e non trovate contate come errori della segmentazione, snapped contate come trovate, classe 10 come controllo, segmentazione della v2 senza la correzione delle cellule pallide. La correzione è stata provata: recupera circa un terzo delle cellule pallide perse, ma migliora i risultati solo di circa mezzo punto.
- **Test**: la stessa macro del training è stata fatta girare sulle 172 immagini di test (`results/test`) e il modello è stato applicato una volta sola con `analysis/evaluate_test.py`. Medie sui 12 gruppi: efficienza di segmentazione 99,1%, di identificazione 65,1%, totale 64,6%, purezza 65,0% (dettaglio in `analysis/test_results/`, riassunto in `analysis/README.md`).
- **Grafici dei risultati sul test** (`analysis/plot_test_results.py`, spiegati in `analysis/FIGURES.md`): matrice di migrazione, efficienza e purezza per gruppo, motivi degli errori e descrittori responsabili delle confusioni.
- **Documenti** rivisti per la versione finale.
- **Passaggi della macro per il paper** (`macro_steps/`): la macro divisa in 7 step da un membro del gruppo, poi sistemata. Ogni step salva le immagini intermedie e un file con i valori della sua tecnica, su due immagini di esempio (22 e 27) incluse nella cartella, senza chiedere niente. Uno step nuovo mostra come si misurano i descrittori. `verify.py` controlla che gli step diano esattamente i risultati della macro principale.

Le immagini di controllo della macro, sul training e sul test, sono nello zip `qc_v3_train_test.zip` allegato alla release `v3`.

## v3.1: English translation and cleanup (December 2026)

The results are the same as in v3: same macro, same model, same numbers.

- Files, folders, outputs (CSV columns and values, reports, figures), code comments and documentation translated into English. The folder `analisi/logistica/` became `analysis/`.
- The model `analysis/training_results/logistic_model.json` was converted, not retrained: only the key names changed, every number is the one of v3. Retraining on another computer gives slightly different weights and results (up to about one point per group), because the numerical libraries round differently.
- The content of `roadmap/` moved into the README; the roadmap PDFs were removed (they are still in the `v3` tag).
- `VERSIONS.md` renamed to `CHANGELOG.md`.
- The software versions used are listed in `requirements.txt` and in the README.

## Etichette su GitHub

| Etichetta | Commit | Cosa segna | Immagini di controllo allegate |
| --- | --- | --- | --- |
| `v1` | `804cdaa` | prima macro di training | `qc_v1_train.zip` |
| `v2` | `3d0495f` | cellule buone e scartate, maschera del bastoncino, risultati del training | `qc_v2_train.zip` |
| `prima-del-lavoro-autonomo` | `191c2ca` | due metodi di analisi a confronto; punto di partenza della v3 | – |
| `v3` | l'ultimo commit del `main` all'8 dicembre 2026 | versione finale: regressione logistica, risultati sul test, passaggi della macro | `qc_v3_train_test.zip` (training e test) |
| `v3.1` | l'ultimo commit del `main` dopo l'unione del ramo `cleanup` | traduzione in inglese, risultati invariati | – |

Le immagini di controllo della v2 e della v3 sul training sono le stesse, perché la macro non è cambiata; la v3 aggiunge quelle del test.

Un'etichetta si crea dalla pagina del repository: *Releases* → *Draft a new release* → *Choose a tag*, si scrive il nome, si sceglie come *Target* il commit indicato e si pubblica.
