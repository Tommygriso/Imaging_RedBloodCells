# Passaggi della macro, uno per uno

Questa cartella mostra cosa fa la macro principale (`Macros/rbc_training.ijm`) un passo alla volta, con le immagini e i numeri di ogni tecnica di imaging usata. Serve per il paper: per ogni passo ci sono le immagini da mettere nelle figure e un file di testo con i valori da citare. L'idea e la prima versione sono di un membro del gruppo; questa è la versione sistemata e controllata.

Ogni step rifà la stessa elaborazione della macro principale, con gli stessi parametri e nello stesso ordine, e i risultati coincidono esattamente con quelli della macro (vedi *Fedeltà alla macro principale* qui sotto).

## Come si lancia

Non bisogna scegliere né cartelle né immagini.

1. In Fiji (o ImageJ): **Plugins › Macros › Run…** e selezionare `passaggi_macro/esegui_tutti.ijm`. Fa tutti e 7 gli step in pochi secondi.
2. In alternativa si lancia un solo step, selezionando `passaggi_macro/step_N/step_N.ijm`.
3. Ogni step scrive le sue immagini e i suoi valori in `step_N/output/`, sovrascrivendo quelli che ci sono.

La cartella deve stare nella cartella principale del progetto, accanto a `Macros/`: gli step usano `Macros/fiber_mask.png` per il bastoncino. Se la si apre nell'editor di Fiji e la si lancia da lì, la macro può chiedere una volta dove si trova la cartella `passaggi_macro`.

Gli output sono già nel repository: per vederli non serve lanciare niente.

## Le immagini

In `immagini/` ci sono due immagini del training con le loro etichette di Chula (`.jpg` e `.txt`), copiate dal dataset:

| Immagine | Perché |
| --- | --- |
| **22** | immagine ordinata con quasi tutti i casi: cellule normali e di vari gruppi, pallori centrali, ammassi, cellule sul bordo, il bastoncino, una cellula di classe 10. Non ha cellule unite né etichette non trovate |
| **27** | ha **tutti** i casi, anche cellule unite, etichette snapped ed etichette non trovate; è più affollata |

Per usare un'altra immagine basta copiare in `immagini/` il suo `.jpg` e il suo `.txt`: gli step elaborano tutte le immagini della cartella.

## Gli step

`<n>` è il numero dell'immagine (22 o 27). Ogni step scrive anche `<n>_stepN_info.txt`: righe `chiave = valore (spiegazione)` con i numeri del passo.

| Step | Tecnica (sezione della macro) | Immagini e file | Valori principali in `_info.txt` |
| --- | --- | --- | --- |
| 1 | **Canale verde e correzione flat-field** (1): si usa il canale verde, il più contrastato; il rolling ball (raggio 50 px) stima lo sfondo, e verde / sfondo × 200 rende l'illuminazione uniforme | `1a_canale_verde`, `1b_sfondo_stimato`, `1b_sfondo_stimato_contrasto` (lo stesso con il contrasto allargato, per vedere le variazioni di illuminazione), `1c_flat_field`, `1d_istogrammi` (prima e dopo), `_istogrammi.csv` (i conteggi, per rifare il grafico) | picco dello sfondo prima e dopo (circa 200), quanto varia l'illuminazione |
| 2 | **Soglia di Otsu e Fill Holes** (2): la soglia separa le cellule (scure) dallo sfondo; Fill Holes riempie il pallore centrale, che altrimenti resterebbe un buco | `2a_istogramma_soglia` (istogramma con la soglia), `2b_soglia_otsu`, `2c_fill_holes`, `2d_buchi_riempiti` (in rosso i pixel aggiunti da Fill Holes) | soglia, pixel prima e dopo Fill Holes, area mediana della cellula |
| 3 | **Watershed solo sugli ammassi** (3): gli oggetti più grandi di 1,5 volte l'area mediana sono ammassi e solo quelli vengono separati, così le cellule singole non vengono tagliate | `3a_singoli`, `3b_ammassi_prima_ws`, `3c_ammassi_dopo_ws`, `3d_maschera_finale`, `3e_tagli_watershed` (ammassi in giallo, tagli in rosso) | soglia per l'ammasso, numero di ammassi e di pezzi dopo il watershed |
| 4 | **Filtro sull'area, bordo e bastoncino** (4, 4b): si tengono gli oggetti tra 0,15 e 3 volte l'area mediana; si segnano quelli sul bordo e, nelle immagini 1–49, quelli sul bastoncino | `4_oggetti_finali`: verde = tenuto, blu = sul bordo, azzurro = sul bastoncino (contorno sottile = maschera), rosso = scartato dal filtro sull'area | intervallo di area, oggetti tenuti e scartati, sul bordo, sul bastoncino |
| 5 | **Collegamento con le etichette** (5a): ogni etichetta va alla cellula in cui cade, o alla più vicina entro 5 px (snapped) | `5_collegamento_etichette`: contorno verde = 1 etichetta, giallo = nessuna, magenta = più di una (unite); punto azzurro = etichetta dentro, cerchio arancione = snapped, cerchio rosso = non trovata. `_etichette.csv`: una riga per etichetta | etichette dirette, snapped, non trovate; esiti come in `labels.csv` |
| 6 | **Motivo di scarto** (5b): il primo problema nell'ordine senza etichetta, classe 10, unite, bordo, bastoncino, snapped | `6_motivo_scarto` (come le immagini `qc` della macro: verde = buona, giallo, bianco, magenta, blu, azzurro, arancione), `_motivi.csv` (una riga per cellula) | cellule buone e scartate per motivo |
| 7 | **Descrittori** (5d): forma, intensità e Fourier di ogni cellula | `7_esempi` (cellule buone di esempio, una per classe presente, ingrandite 4 volte), `7_cella<id>_<classe>` (ogni riquadro da solo), `_descrittori.csv` (tutti i descrittori di tutte le cellule, come `cells_all.csv`) | i descrittori delle cellule di esempio, con le formule |

**Colori dello step 7:** verde = contorno (Area, Perimeter, Formfactor); arancione = diametro di Feret, la distanza massima tra due punti del contorno (Roundness, AspectRatio, Compactness); giallo = involucro convesso (Convexity, Solidity); magenta = regione centrale, cioè il contorno rimpicciolito a metà intorno al centro (CenterRatio); azzurro = contorno ricostruito con le prime 8 armoniche di Fourier (FDp, FDm, FDdev). Le intensità (Mean, StdDev, Skew, Roughness, Uniformity, Entropy) si misurano dentro il contorno, sull'immagine corretta dello step 1. Nelle cellule regolari contorno, involucro convesso e ricostruzione di Fourier quasi coincidono; si separano nelle cellule irregolari, come lo schistocita dell'immagine 27.

Lo sfondo "con contrasto" dello step 1 appare a gradini perché lo sfondo stimato occupa pochi livelli di grigio (per la 22 tra 128 e 142): i gradini sono i singoli livelli.

## Fedeltà alla macro principale

Ogni step contiene, in fondo, un blocco **FUNZIONI COMUNI** identico in tutti e sette: le parti di elaborazione sono copiate da `Macros/rbc_training.ijm`, con gli stessi parametri, le stesse impostazioni di ImageJ e lo stesso ordine. Gli step si limitano a salvare le immagini intermedie e a contare.

Lo script `verifica.py` lo controlla sulle immagini del training, confrontando gli output degli step con i risultati della macro in `results/train/`:
- picco dello sfondo, soglia di Otsu, area mediana, numero di cellule, cellule sul bordo e sul bastoncino (`summary.csv`);
- cella, snapped ed esito di ogni etichetta (`labels.csv`);
- classe, motivo e problemi di ogni cellula, e tutti i 36 descrittori (`cells_all.csv`).

```
python3 passaggi_macro/verifica.py
```

Oggi tutto coincide, per entrambe le immagini. **Se si cambia la macro principale**, il blocco comune va aggiornato allo stesso modo in tutti e sette gli step, poi si rifanno girare gli step e la macro e si rilancia `verifica.py`: se qualcosa non torna, lo segnala.

## Struttura

```
passaggi_macro/
├── README.md          questo file
├── esegui_tutti.ijm   lancia gli step da 1 a 7
├── verifica.py        confronta gli output con i risultati della macro principale
├── immagini/          22.jpg, 22.txt, 27.jpg, 27.txt
└── step_1/ … step_7/  step_N.ijm e output/
```
