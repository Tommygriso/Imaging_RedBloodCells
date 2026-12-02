# Macro di training – `rbc_training.ijm`

Macro ImageJ che, per ogni immagine di una cartella, segmenta tutti i globuli rossi, li collega alle etichette di Chula-RBC-12 e calcola per ognuno i descrittori di dimensione, forma, Fourier e texture. È la base della Fase 1 (training) del progetto; la macro di test userà la stessa identica segmentazione.

## Come si lancia

1. In ImageJ: **File > Open** su `rbc_training.ijm` (oppure trascinarla sulla barra di ImageJ).
2. **Macros > Run Macro** (⌘R su Mac, Ctrl+R su Windows).
3. Scegliere, nell'ordine, le tre cartelle richieste:
    1. immagini: `split/train/Dataset`
    2. etichette: `split/train/Label`
    3. risultati: `results/train` (vuota)
4. A fine lavoro la finestra **Log** scrive quante immagini ha elaborato e in quanti minuti.

Per fermarla: **Esc** sulla barra di ImageJ, oppure **Macros > Abort Macro** nella finestra della macro.

## Cosa fa, passo per passo (per ogni immagine)

### 1. Pre-elaborazione
- Apre l'immagine e imposta le misure in pixel.
- Separa i canali RGB e tiene solo il **verde**, dove l'emoglobina dà il massimo contrasto con lo sfondo.
- Calcola il picco dell'istogramma (livello dello sfondo): è solo un'informazione salvata in `summary.csv`.
- **Correzione flat-field**: stima l'illuminazione di fondo con la rolling ball (raggio 50 px) e divide l'immagine per questa stima (modello f = i·r). Lo sfondo diventa uniforme, a circa 200.
- Tiene una copia dell'immagine corretta per le misure di intensità.

### 2. Segmentazione
- **Soglia di Otsu**: i pixel più scuri della soglia sono "cellula", gli altri "sfondo".
- **Fill Holes**: riempie il pallore centrale, così ogni cellula è una regione piena.
- Nessuna apertura morfologica: cancellerebbe le code sottili dei dacriociti.
- Calcola l'area mediana degli oggetti dell'immagine (usata solo per i filtri sull'area).

### 3. Separazione delle cellule a contatto
- Gli oggetti con area maggiore di 1,5 volte la mediana sono considerati ammassi.
- Il **watershed** viene applicato solo agli ammassi; le cellule singole non vengono toccate.

### 4. Oggetti finali
- Tiene gli oggetti con area tra 0,15 e 3 volte la mediana (0,15 per non perdere gli schistociti piccoli).
- Gli oggetti che toccano il bordo dell'immagine vengono **marcati**: non si misurano, ma servono per contare le etichette che cadono sul bordo.

### 5. Collegamento con le etichette di Chula
Legge `Label/N.txt` (righe `x y classe`) e, per ogni etichetta, guarda in quale oggetto cade:
- `found`: in una cellula con una sola etichetta → la cellula prende quella classe;
- `merged`: in una cellula che contiene due o più etichette (cellule rimaste unite) → classe −2;
- `edge`: in una cellula che tocca il bordo → esclusa;
- `not_found`: in nessun oggetto, nemmeno entro 5 pixel (vedi sotto) → cellula persa dalla segmentazione.

Le cellule senza nessuna etichetta hanno classe −1.

**Tolleranza sulla posizione delle etichette.** Alcune etichette di Chula sono cliccate sul bordo della cellula e cadono appena fuori dal contorno segmentato (per esempio l'etichetta (302, 52) dell'immagine 1, sul bordo superiore di una cellula sovrapposta a un'altra). Se un'etichetta non cade in nessun oggetto, la macro la assegna all'oggetto più vicino entro `SNAP_R` = 5 pixel (circa un quarto del raggio di una cellula). Queste etichette sono marcate con `snapped = 1` sia in `labels.csv` sia in `cells.csv`, e nelle immagini di controllo hanno un cerchio arancione.

Le coordinate di Chula sono coerenti con le nostre: le etichette trovate cadono in media a un quarto di raggio dal centro della cellula, con uno spostamento sistematico di circa 2 pixel verso l'alto, trascurabile.

Attenzione: sulle cellule a bersaglio pallide, segmentate come anelli aperti, la tolleranza può assegnare l'etichetta a un frammento dell'anello. Su una stima con il prototipo Python, delle circa 190 etichette recuperate nel training circa 70 finiscono su oggetti piccoli (meno di 0,6 volte la mediana), soprattutto cellule a bersaglio e schistociti. Per questo nell'analisi dei descrittori conviene escludere le cellule con `snapped = 1`, o almeno controllarle a parte.

### 6. Descrittori (solo cellule non sul bordo)
Definizioni del corso (Lezione 15). Le misure di intensità sono fatte sul canale verde corretto, dentro il contorno della cellula.

| Gruppo | Descrittore | Definizione |
| --- | --- | --- |
| Dimensione | Area | numero di pixel |
| | Perimeter | lunghezza del contorno (px) |
| | EquivDiam | √(4·Area/π) |
| | Feret, MinFeret | diametro massimo e minimo |
| Forma | Formfactor | 4π·Area / Perimeter² |
| | Roundness | 4·Area / (π·Feret²) |
| | AspectRatio | Feret / MinFeret |
| | Convexity | perimetro dell'involucro convesso / Perimeter |
| | Solidity | Area / area dell'involucro convesso |
| | Compactness | √(4·Area/π) / Feret |
| Intensità e texture | Mean, StdDev | media e deviazione standard dei livelli di grigio |
| | Skew | asimmetria dell'istogramma (μ₃/σ³) |
| | Roughness | 1 − 1/(1 + σ²), con σ² normalizzata a (L−1)² |
| | Uniformity | Σ p(z)² |
| | Entropy | −Σ p(z) log₂ p(z) |
| | CenterRatio | intensità media della metà centrale / intensità media della cellula |
| Fourier | FDp2…FDp8, FDm1…FDm8 | \|a(u)\| / \|a(1)\| per u = 2…8 e u = −1…−8 |
| | FDdev | √(somma dei quadrati di tutti i \|a(u)\|/\|a(1)\|, u ≠ 0, 1): 0 per un cerchio |

Descrittori di Fourier: il contorno viene ricampionato a passo di circa 1 px e trattato come s(k) = x(k) + i·y(k). Si esclude a(0) (invarianza alla traslazione), si prendono i moduli (rotazione e punto di partenza) e si divide per |a(1)| (scala). Se il contorno è percorso al contrario (|a(−1)| > |a(1)|) si scambiano u e −u.

### 7. Immagine di controllo
Riapre l'immagine originale, disegna i contorni colorati e la salva in `qc/` (i colori sono spiegati in `results/README.md`).

## Parametri (in cima alla macro)

| Parametro | Valore | Significato |
| --- | --- | --- |
| `ROLLING` | 50 | raggio della rolling ball (px), maggiore del raggio di una cellula |
| `MIN_OBJ` | 200 | area minima (px) degli oggetti usati per la mediana |
| `CLUMP_K` | 1,5 | soglia per considerare un oggetto un ammasso (× mediana) |
| `AMIN_K`, `AMAX_K` | 0,15 – 3 | intervallo di area accettato (× mediana) |
| `N_HARM` | 8 | armoniche di Fourier calcolate (u = −8…8) |
| `CENTER_SCALE` | 0,5 | dimensione della regione centrale per CenterRatio |
| `SNAP_R` | 5 | tolleranza (px) per assegnare un'etichetta che cade appena fuori da un oggetto (0 = nessuna tolleranza) |
| `SAVE_QC` | true | salva le immagini di controllo |

## Limiti noti
- La punta della coda dei dacriociti, più chiara del corpo, può finire sopra la soglia e venire persa.
- Se una cellula tocca un'altra, può finire tra gli ammassi e il watershed può tagliarla.
- Oggetti che non sono globuli rossi (globuli bianchi, piastrine, detriti, barre di scala, capelli) vengono segmentati, ma non hanno etichetta (classe −1) e restano fuori dall'analisi.
