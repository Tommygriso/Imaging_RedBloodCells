# Imaging_RedBloodCells

Progetto di Image Processing (laurea magistrale): riconoscimento dei tipi di globuli rossi negli strisci di sangue del dataset **Chula-RBC-12**.

**Obiettivo:** individuare quali descrittori di dimensione, forma, Fourier e texture distinguono ciascun tipo di globulo rosso, e valutare quanto bene la nostra pipeline (segmentazione in ImageJ + criteri di selezione sui descrittori) li riconosce, usando come verità le etichette del dataset.

## Team

Michele, Rebecca, Anna, Caterina, Tommaso, Sofia, Lisa, Lorenzo, Ivan, Mila.

## Struttura della cartella

```
Imaging_RedBloodCells/
├── README.md                 questo file
├── split_dataset.py          divide le immagini in training e test
├── Original Dataset/         dataset di Chula: da scaricare (vedi Installazione), escluso da GitHub
│   └── Chula-RBC-12-Dataset-main/
│       ├── Dataset/          738 immagini .jpg (640x480)
│       └── Label/            un file .txt per immagine: righe "x y classe"
├── split/                    creata da split_dataset.py
│   ├── train/Dataset, train/Label
│   ├── test/Dataset,  test/Label
│   ├── split.csv             per ogni immagine: blocco, training o test, cellule per classe
│   └── report.txt            percentuali di cellule per classe nel training e nel test
├── Macros/
│   ├── rbc_training.ijm      macro ImageJ: segmentazione + etichette + descrittori
│   └── README.md             cosa fa la macro, passo per passo
├── results/
│   ├── README.md             come leggere i file dei risultati
│   ├── train/                risultati della macro sulle immagini di training
│   └── test/                 risultati sulle immagini di test
└── roadmap/
    ├── Piano_di_lavoro.md    obiettivi, fasi e prossimi passi
    └── Descrittori_globuli_rossi.md   descrittori scelti e valori attesi per classe
```

## Cosa serve

- **Python 3**, senza librerie esterne. Su Mac, se `python3` non c'è, il Terminale propone di installare gli strumenti per sviluppatori.
- **ImageJ** o **Fiji** aggiornato (Help > Update ImageJ).
- Il **dataset Chula-RBC-12** (circa 180 MB), che non è nel repository.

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

Con il seme predefinito (42) la divisione è sempre la stessa: 449 immagini di training e 172 di test, con ogni classe tra il 73% e il 76% nel training. È la divisione già documentata in `split/split.csv` e `split/report.txt`.

**Opzioni:**

| Opzione | Default | Significato |
| --- | --- | --- |
| `--dataset "percorso"` | ricerca automatica | cartella che contiene `Dataset/` e `Label/` |
| `--out "percorso"` | `split/` accanto allo script | cartella di uscita |
| `--train 0.75` | 0.75 | frazione di cellule nel training |
| `--block 5` | 5 | immagini consecutive per blocco |
| `--seed 42` | 42 | seme casuale: stesso seme, stessa divisione |
| `--dry-run` | – | calcola e stampa la divisione senza copiare nulla |

Se in `split/` esistono già le cartelle `train` e `test`, lo script si ferma senza sovrascrivere: per rifare la divisione, cancellatele prima (oppure usate `--out` con un'altra cartella). `split.csv` e `report.txt`, che sono nel repository, vengono semplicemente riscritti: con il seme predefinito risultano identici.

## Come proseguire

### Calcolare i descrittori sulle immagini di training

1. In ImageJ aprire `Macros/rbc_training.ijm` e lanciarla con **Macros > Run Macro** (⌘R su Mac, Ctrl+R su Windows).
2. Scegliere, nell'ordine: `split/train/Dataset`, `split/train/Label`, `results/train` (vuota).
3. Circa 15 minuti per 449 immagini. Il risultato principale è `results/train/cells.csv`: una riga per cellula, con la classe di Chula (colonna `class`) e tutti i descrittori.

Dettagli sulla macro in `Macros/README.md`, sui file prodotti in `results/README.md`.

### Prossimi passi

Scelta dei descrittori per ogni gruppo, criteri di selezione e applicazione al test: vedi `roadmap/Piano_di_lavoro.md`.

## Classi di Chula-RBC-12

| Classe | Tipo | Classe | Tipo |
| --- | --- | --- | --- |
| 0 | Normale | 7 | Dacriocita (teardrop) |
| 1 | Macrocita | 8 | Burr cell |
| 2 | Microcita | 9 | Schistocita |
| 3 | Sferocita | 10 | Non categorizzata (esclusa dall'analisi) |
| 4 | Cellula a bersaglio | 11 | Ipocromia |
| 5 | Stomatocita | 12 | Ellittocita |
| 6 | Ovalocita | | |

## Riferimenti

- Dataset: Chula-RBC-12, Chula PIC Lab, licenza MIT – <https://github.com/Chula-PIC-Lab/Chula-RBC-12-Dataset>
- K. Naruenatthanaset, T. H. Chalidabhongse, D. Palasuwan, N. Anantrasirichai, A. Palasuwan, *Red Blood Cell Segmentation with Overlapping Cell Separation and Classification on Imbalanced Dataset*, 2021, arXiv:2012.01321 – <https://arxiv.org/abs/2012.01321>
