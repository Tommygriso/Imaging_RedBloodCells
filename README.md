# Imaging_RedBloodCells

Progetto di Image Processing (laurea magistrale): riconoscimento dei tipi di globuli rossi negli strisci di sangue del dataset **Chula-RBC-12**.

**Obiettivo:** individuare quali descrittori di dimensione, forma, Fourier e texture distinguono ciascun tipo di globulo rosso, e valutare quanto bene la nostra pipeline li riconosce (segmentazione in ImageJ, poi regressione logistica sui descrittori), usando come verità le etichette dell'ematologo del dataset.

## Percorso: riprodurre il progetto passo per passo

**Solo i risultati?** Sono già nel repository: leggi `analisi/README.md` (riassunto e conclusioni) e `analisi/logistica/GRAFICI.md` (come leggere i grafici in `analisi/logistica/risultati_test/grafici/`). Non serve lanciare niente.

**Per rifare tutto**, nell'ordine:

1. **Capire il progetto.**
    - Leggi `roadmap/Piano_di_lavoro.md`: obiettivo, fasi, come si valuta e le decisioni prese.
    - Leggi `VERSIONI.md`: come ci si è arrivati, versione per versione, e le strade provate e scartate.
2. **Preparare.** Scarica il progetto e il dataset di Chula: sezione *Installazione* qui sotto.
3. **Dividere le immagini in training e test.**
    - Lancia `python3 split_dataset.py` (dettagli e opzioni nella sezione *Installazione*, punto 3).
    - Guarda `split/report.txt`: 449 immagini di training e 172 di test, ogni classe tra il 73% e il 76% nel training.
4. **Capire la macro prima di lanciarla.**
    - `Macros/README.md`: cosa fa, passo per passo, e come calcola ogni descrittore.
    - `passaggi_macro/README.md`: la stessa macro divisa in 7 step, con le immagini intermedie e i valori di ogni tecnica (flat-field, Otsu, Fill Holes, watershed, filtri, etichette, descrittori) su due immagini di esempio. Si lancia con `passaggi_macro/esegui_tutti.ijm`, senza scegliere niente; gli output sono già nel repository.
    - `roadmap/Descrittori_globuli_rossi.md`: perché proprio quei descrittori (ipotesi di partenza).
    - `roadmap/Criteri_di_esclusione.md`, fino a "Un limite che resta": quali cellule si scartano nel training e perché.
5. **Far girare la macro sul training.**
    - Lancia `Macros/rbc_training.ijm` in Fiji con le cartelle di `split/train`, risultati in `results/train`: sezione *Far girare la macro* qui sotto (circa mezz'ora).
    - Guarda `results/train/riepilogo_scarti.txt` (quante cellule si scartano e perché) e le immagini in `results/train/qc/`.
    - Come leggere ogni file e ogni colonna: `results/README.md`.
6. **Far girare la stessa macro sul test.** Uguale al passo 5, con le cartelle di `split/test` e risultati in `results/test` (10–15 minuti).
7. **Costruire il modello sul training.**
    - Leggi `analisi/logistica/METODO.md`: come funziona la regressione logistica e come si sceglie la soglia per l'ignota.
    - Lancia `python3 analisi/logistica/regressione_logistica.py` (circa un minuto).
    - Guarda in `analisi/logistica/risultati_training/`: `descrittori_per_gruppo.txt` (quali descrittori identificano ogni gruppo), `scelta_soglia.txt` (perché 0,4), `prestazioni_training.txt` (solo una stima).
8. **Applicare il modello al test.**
    - Leggi `roadmap/Criteri_di_esclusione.md`, sezione "Regole della fase di test": come si conta ogni etichetta, regole fissate prima di guardare il test.
    - Lancia `python3 analisi/logistica/valuta_test.py`.
    - Guarda `analisi/logistica/risultati_test/riepilogo_test.txt`: efficienze, purezza, matrice di migrazione, controllo sulla classe 10. Cosa contiene ogni file: `METODO.md`, sezione "Valutazione sul test".
9. **Disegnare i grafici.**
    - Lancia `python3 analisi/logistica/grafici_test.py`.
    - Guarda `analisi/logistica/risultati_test/grafici/` e leggi `analisi/logistica/GRAFICI.md` per capirli.
10. **Conclusioni.** `analisi/README.md`: riassunto dei risultati e descrittori più forti per gruppo.

I passi 5 e 6 si possono saltare: i loro risultati sono già nel repository, e i passi 7–9 danno esattamente i risultati salvati. Se invece si rifà girare la macro, con un'altra versione di ImageJ qualche cellula può cambiare di poco, e i passi 7–9 vanno rifatti. Su Windows, negli script, `py` al posto di `python3`.

## Cosa c'è già nel repository

**I risultati sono già inclusi**: per guardarli, analizzarli o far girare gli script di `analisi/` non serve scaricare il dataset né far girare la macro.

- `results/train/`: i risultati della macro sulle 449 immagini di training (`cells_good.csv`, `cells_discarded.csv`, `cells_all.csv`, `labels.csv`, `summary.csv`, `riepilogo_scarti.txt`);
- `results/test/`: gli stessi file per le 172 immagini di test, prodotti dalla stessa macro;
- `analisi/logistica/risultati_training/`: il modello della regressione logistica e le sue tabelle;
- `analisi/logistica/risultati_test/`: i risultati finali sul test, con i grafici in `grafici/`;
- codice, macro, maschera del bastoncino e documenti.

**Non sono nel repository**, perché pesano troppo o si rigenerano:

| Cosa | Come si ottiene |
| --- | --- |
| le immagini del dataset di Chula (180 MB) | si scaricano dal loro GitHub (vedi *Installazione*) |
| la cartella `split/` (immagini divise in training e test) | `python3 split_dataset.py`, pochi secondi |
| le immagini di controllo `qc/` | facendo girare la macro (circa mezz'ora per il training), oppure da gli zip allegati alle release su GitHub: `qc_v1_train.zip` (release `v1`), `qc_v2_train.zip` (`v2`), `qc_v3_train_test.zip` (`v3`, training e test) |
| i risultati vecchi (`results/Old results/`) | i file `.csv` della v1 e della v2 sono nelle versioni salvate su GitHub con le etichette (tag) `v1` e `v2`, in `results/train/`; le immagini `qc` no (vedi `VERSIONI.md`) |

**Far girare la macro serve solo** per vedere le immagini di controllo o se si cambia qualcosa nella macro. In quel caso servono il dataset e `split/`, e dopo la macro vanno rifatti anche il modello e la valutazione sul test (`analisi/README.md`).

## Team

Michele, Rebecca, Anna, Caterina, Tommaso, Sofia, Lisa, Lorenzo, Ivan, Mila.

## Struttura della cartella

```
Imaging_RedBloodCells/
├── README.md                 questo file
├── VERSIONI.md               le versioni del progetto e perché si è passati alla successiva
├── split_dataset.py          divide le immagini in training e test
├── Original Dataset/         dataset di Chula: da scaricare (vedi Installazione), escluso da GitHub
│   └── Chula-RBC-12-Dataset-main/
│       ├── Dataset/          738 immagini .jpg (640x480)
│       └── Label/            un file .txt per immagine: righe "x y classe"
├── split/                    creata da split_dataset.py (non è su GitHub)
│   ├── train/Dataset, train/Label
│   ├── test/Dataset,  test/Label
│   ├── split.csv             per ogni immagine: blocco, training o test, cellule per classe
│   └── report.txt            percentuali di cellule per classe nel training e nel test
├── Macros/
│   ├── rbc_training.ijm      la macro ImageJ, usata sia sul training sia sul test: segmentazione, etichette, descrittori, scarti
│   ├── fiber_mask.png        maschera del "bastoncino", lo sporco fisso sull'ottica (immagini 1–49)
│   ├── make_fiber_mask.py    come è stata ottenuta la maschera (non serve lanciarlo)
│   ├── macro_segmentation.txt  macro di partenza del corso, tenuta solo come riferimento
│   └── README.md             cosa fa la macro, passo per passo
├── passaggi_macro/           la macro divisa in 7 step, con immagini e valori di ogni passo (per il paper)
│   ├── README.md             cosa mostra ogni step e come si lancia
│   ├── esegui_tutti.ijm      lancia tutti gli step; step_1/ … step_7/ con macro e output
│   ├── verifica.py           controlla che gli step diano gli stessi risultati della macro
│   └── immagini/             le immagini 22 e 27 con le loro etichette
├── analisi/                  dai descrittori ai gruppi
│   ├── README.md             metodo scelto, come si lanciano gli script, risultati sul test
│   └── logistica/
│       ├── regressione_logistica.py   costruisce il modello sul training
│       ├── valuta_test.py             lo applica una volta sola al test
│       ├── grafici_test.py            disegna i grafici dei risultati sul test
│       ├── METODO.md                  come funziona il metodo e cosa produce ogni script
│       ├── GRAFICI.md                 come leggere i grafici
│       ├── risultati_training/        modello e tabelle del training
│       └── risultati_test/            risultati finali sul test, con grafici/
├── results/
│   ├── README.md             come leggere i file dei risultati
│   ├── train/                risultati della macro sulle immagini di training
│   ├── test/                 risultati della stessa macro sulle immagini di test
│   └── Old results/          risultati delle versioni precedenti, solo in locale (esclusa da GitHub)
└── roadmap/
    ├── Piano_di_lavoro.md    obiettivo, fasi, decisioni e passi fatti o da fare
    ├── Criteri_di_esclusione.md   quali cellule si escludono nel training e nel test, e regole del test
    └── Descrittori_globuli_rossi.md   descrittori scelti e valori attesi per classe (ipotesi iniziali)
    (accanto a ogni .md c'è la sua versione in PDF)
```

## Cosa serve

- **Python 3**. Per `split_dataset.py` non servono librerie esterne. Su Mac, se `python3` non c'è, il Terminale propone di installare gli strumenti per sviluppatori.
- Per gli script di `analisi/`: le librerie Python `pandas` e `numpy` (`pip install pandas numpy`), e `matplotlib` per i grafici.
- Solo per rifare la maschera del bastoncino, cosa che non serve: anche `scipy` e `Pillow`.
- Solo per far girare la macro: **ImageJ** o **Fiji** aggiornato (Help > Update ImageJ) e il **dataset Chula-RBC-12** (circa 180 MB), che non è nel repository.

## Installazione

### 1. Scaricare il progetto

```
git clone https://github.com/Tommygriso/Imaging_RedBloodCells.git
```

(oppure, su GitHub, **Code > Download ZIP**).

### 2. Aggiungere il dataset

Scaricare il dataset da <https://github.com/Chula-PIC-Lab/Chula-RBC-12-Dataset> (**Code > Download ZIP**), estrarlo e mettere la cartella estratta **dentro la cartella del progetto**. La posizione consigliata è:

```
Original Dataset/Chula-RBC-12-Dataset-main/
├── Dataset/    738 immagini .jpg
└── Label/      un file .txt per immagine
```

Il nome `Original Dataset` non è richiesto dallo script, ma è quello escluso dal `.gitignore`: con un altro nome il dataset (180 MB) finirebbe su GitHub al primo `git add`. Lo script trova da solo qualsiasi cartella che contenga `Dataset/` e `Label/`, purché stia dentro la cartella del progetto (fino a tre livelli sotto lo script) e ce ne sia una sola. Se il dataset è altrove, si indica con `--dataset`.

### 3. Dividere le immagini in training e test

```
python3 split_dataset.py
```

Su Windows, nel Prompt dei comandi o in PowerShell: `py split_dataset.py` (oppure `python split_dataset.py`).

Lo script si può lanciare da qualunque cartella del Terminale, indicando il suo percorso (su Mac si scrive `python3 ` e si trascina il file nella finestra). Cerca il dataset e crea la cartella `split/` accanto a sé, non nella cartella da cui viene lanciato.

In pochi secondi stampa il percorso del dataset usato e una tabella con le cellule di ogni classe nel training e nel test.

**Come divide le immagini:**

1. Usa solo le immagini con un file di etichette non vuoto (621 su 738; le altre 117 sono scartate).
2. Raggruppa le immagini in **blocchi di 5 consecutive** (1–5, 6–10, …): immagini vicine vengono quasi sempre dallo stesso vetrino, e così uno stesso vetrino non finisce sia nel training sia nel test. Un blocco va tutto da una parte.
3. Cerca la divisione in cui **ogni classe** ha circa il **75% delle sue cellule nel training** e il 25% nel test. Parte da divisioni casuali e sposta un blocco alla volta finché le percentuali migliorano; ogni classe pesa allo stesso modo, così anche le classi rare contano.
4. **Copia** (non sposta) immagini ed etichette in `split/train` e `split/test`. Il dataset originale non viene toccato.

Con il seme predefinito (42) la divisione è sempre la stessa: 449 immagini di training e 172 di test (16.540 e 5.566 etichette), con ogni classe tra il 73% e il 76% nel training. Lo script scrive anche `split/split.csv` (per ogni immagine: training o test) e `split/report.txt` (la tabella delle percentuali).

**Opzioni:**

| Opzione | Default | Significato |
| --- | --- | --- |
| `--dataset "percorso"` | ricerca automatica | cartella che contiene `Dataset/` e `Label/` |
| `--out "percorso"` | `split/` accanto allo script | cartella di uscita |
| `--train 0.75` | 0.75 | frazione di cellule nel training |
| `--block 5` | 5 | immagini consecutive per blocco |
| `--seed 42` | 42 | seme casuale: stesso seme, stessa divisione |
| `--dry-run` | – | calcola e stampa la divisione senza copiare nulla |

Se esiste già una cartella `split/` con dentro `train` o `test`, lo script si ferma senza sovrascrivere: per rifare la divisione, cancellatela (oppure usate `--out` con un'altra cartella).

## Far girare la macro

La stessa macro, `Macros/rbc_training.ijm`, si usa sia sul training sia sul test: così segmentazione e descrittori sono identici per costruzione.

1. In Fiji (o ImageJ) scegliere **Plugins › Macros › Run…** e selezionare `Macros/rbc_training.ijm`. Lanciata così, la macro trova da sola `Macros/fiber_mask.png`; se invece la si apre nell'editor e la si lancia da lì, può chiedere dove si trova la maschera: basta selezionarla nella cartella `Macros`.
2. Scegliere, nell'ordine, le tre cartelle della tabella qui sotto. Prima di rilanciarla, i file vecchi della cartella dei risultati vanno spostati altrove (per esempio in `results/Old results/`).
3. Per le 449 immagini di training serve circa mezz'ora, per le 172 di test circa 10–15 minuti. Il file `summary.csv` si aggiorna dopo ogni immagine, quindi mostra a che punto è; alla fine la finestra *Log* scrive "Fatto: … immagini in … minuti". Per fermarla: cliccare sulla finestra principale di Fiji e premere **Esc**.

| Cartella | Training | Test |
| --- | --- | --- |
| immagini | `split/train/Dataset` | `split/test/Dataset` |
| etichette | `split/train/Label` | `split/test/Label` |
| risultati (vuota) | `results/train` | `results/test` |

Cosa si ottiene, in breve:

- `cells_good.csv`: le cellule buone, una riga per cellula con la classe di Chula (colonna `class`) e tutti i descrittori. Nel training sono quelle su cui si costruisce il modello;
- `cells_discarded.csv`: le cellule scartate, con il motivo (colonna `motivo`); `cells_all.csv` le contiene tutte, ed è il file che si usa nel test;
- `labels.csv`: una riga per etichetta di Chula, con la cellula in cui cade;
- `riepilogo_scarti.txt`: quante cellule si scartano e perché, in totale e per gruppo;
- `qc/`: le immagini con i contorni colorati per motivo, per controllare a occhio.

Dettagli sulla macro in `Macros/README.md`, sui file prodotti in `results/README.md`.

## Risultati

Il modello (regressione logistica, costruito sulle cellule buone del training) è stato applicato una volta sola alle 172 immagini di test. Medie sui 12 gruppi: efficienza di segmentazione 99,1%, di identificazione 65,1%, totale 64,6%, purezza 65,0%. La segmentazione trova quasi tutte le cellule; gli errori sono quasi tutti di identificazione, soprattutto tra gruppi simili (Ellittocita e Ovalocita; Bersaglio, Stomatocita e Ipocromia). Dettagli in `analisi/README.md`.

Il progetto è completo e pubblicato come versione `v3` (vedi `VERSIONI.md`).

## Classi di Chula-RBC-12

| Classe | Tipo | Classe | Tipo |
| --- | --- | --- | --- |
| 0 | Normale | 7 | Dacriocita (teardrop) |
| 1 | Macrocita | 8 | Burr cell |
| 2 | Microcita | 9 | Schistocita |
| 3 | Sferocita | 10 | Non categorizzata (esclusa dal training; nel test solo controllo) |
| 4 | Cellula a bersaglio | 11 | Ipocromia |
| 5 | Stomatocita | 12 | Ellittocita |
| 6 | Ovalocita | | |

## Riferimenti

- Dataset: Chula-RBC-12, Chula PIC Lab, licenza MIT – <https://github.com/Chula-PIC-Lab/Chula-RBC-12-Dataset>
- K. Naruenatthanaset, T. H. Chalidabhongse, D. Palasuwan, N. Anantrasirichai, A. Palasuwan, *Red Blood Cell Segmentation with Overlapping Cell Separation and Classification on Imbalanced Dataset*, 2021, arXiv:2012.01321 – <https://arxiv.org/abs/2012.01321>
