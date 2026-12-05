# Regressione logistica

Per ogni gruppo si calcola un punteggio come somma pesata di **tutti** i descrittori. I punteggi dei 12 gruppi si trasformano in probabilità, e la cellula va al gruppo più probabile. Se nessun gruppo è abbastanza probabile, la cellula è ignota. Il risultato si legge come una tabella di pesi: per ogni gruppo, quali descrittori spingono verso quel gruppo e quali lo allontanano.

| Script | Cosa fa | Scrive in |
| --- | --- | --- |
| `regressione_logistica.py` | costruisce il modello sulle cellule buone del training (`results/train/cells_good.csv`, vedi `roadmap/Criteri_di_esclusione.md`) | `risultati_training/` |
| `valuta_test.py` | applica il modello, una volta sola, alle cellule del test | `risultati_test/` |
| `grafici_test.py` | disegna i grafici dei risultati sul test | `risultati_test/grafici/` |

I primi due richiedono pandas e numpy, il terzo anche matplotlib. Si lanciano dalla cartella principale del progetto, in quest'ordine (vedi `analisi/README.md`).

## Come funziona

**1. Descrittori sulla stessa scala.** I descrittori hanno unità molto diverse (l'Area vale centinaia di pixel, la Convexity è vicina a 1). Ognuno viene standardizzato: z = (valore − media) / deviazione standard, con media e deviazione standard calcolate sul training. Si usano 30 descrittori: tutti quelli calcolati dalla macro, tranne le misure di dimensione che ripetono l'area (Perimeter, EquivDiam, Feret, MinFeret). La Convexity viene prima tagliata a 1, perché i valori appena sopra 1 sono solo un effetto del modo in cui ImageJ misura il perimetro; lo stesso taglio si fa sul test.

**2. Un punteggio per gruppo.**

punteggio del gruppo c = b_c + w_c,1 · z_1 + w_c,2 · z_2 + … + w_c,30 · z_30

Ogni gruppo ha i suoi 30 pesi w e una costante b.

**3. Dai punteggi alle probabilità.** La funzione softmax trasforma i 12 punteggi in probabilità positive che sommano a 1:

p_c = exp(punteggio_c) / Σ_k exp(punteggio_k)

Più un punteggio è alto rispetto agli altri, più la probabilità di quel gruppo è vicina a 1.

**4. Assegnazione.** La cellula va al gruppo con la probabilità più alta. Se la probabilità più alta è sotto una soglia, la cellula è **ignota**: l'assegnazione non è mai forzata.

## Come si imparano i pesi

I pesi sono scelti in modo che, sulle cellule di training, la probabilità assegnata al gruppo giusto sia la più alta possibile. Si minimizza l'entropia incrociata, cioè la media di −log(probabilità del gruppo giusto). Due accorgimenti:

- **ogni gruppo pesa allo stesso modo:** le cellule dei gruppi piccoli contano di più, così il modello non si limita a dare ragione alle cellule normali, che sono molte di più;
- **penalità sui pesi (L2):** si aggiunge una piccola penalità proporzionale alla somma dei quadrati dei pesi, che impedisce pesi enormi e rende il modello più stabile.

La ricerca dei pesi è una discesa del gradiente: si parte da pesi nulli e si correggono a piccoli passi nella direzione che riduce l'errore (3000 passi, metodo Adam).

## Come si sceglie la soglia per l'"ignota"

Una soglia alta lascia più cellule ignote: la purezza sale, l'efficienza scende. Lo script prova le soglie 0; 0,3; 0,4; 0,5; 0,6 e 0,7, e tiene quella con l'F1 medio più alto sul training: è stata scelta 0,4 (F1 medio 0,693, contro 0,691 con 0,3). Il confronto è in `scelta_soglia.txt`.

## Come si leggono i pesi

Il peso standardizzato w_c,d dice di quanto sale il punteggio del gruppo c se il descrittore d sale di una deviazione standard:

- **positivo:** valori alti del descrittore spingono verso il gruppo (per esempio Area per i macrociti);
- **negativo:** valori alti allontanano dal gruppo (per esempio Area per i microciti);
- **vicino a 0:** il descrittore conta poco per quel gruppo.

`descrittori_per_gruppo.txt` riporta per ogni gruppo i 4 descrittori con il peso più forte: è la risposta di questo metodo alla domanda "quali descrittori identificano ogni gruppo". La tabella completa è in `pesi_per_gruppo.csv`.

Attenzione: tra descrittori molto correlati (per esempio StdDev e Roughness, o Roundness e Compactness) il peso si divide in modo quasi arbitrario. Vanno letti insieme, non uno alla volta.

## Come si valuta

In `prestazioni_training.txt`:

- **sul training:** modello costruito e giudicato sulle stesse cellule, quindi ottimista;
- **su vetrini mai visti:** le immagini di training sono divise in 5 parti, a blocchi di 5 immagini consecutive. Si rifà tutto (standardizzazione, pesi, soglia) su 4 parti e lo si prova sulla quinta, a turno. È la stima di cosa aspettarsi dal test.

Il test vero si usa una volta sola, alla fine, con il modello ottenuto su tutto il training: `modello_logistico.json` contiene medie, deviazioni standard, pesi, costanti e soglia, cioè tutto quello che serve per applicarlo.

## File prodotti sul training (`risultati_training/`)

| File | Contenuto | A cosa serve |
| --- | --- | --- |
| `modello_logistico.json` | medie, deviazioni standard, pesi, costanti e soglia | **è il modello da applicare al test** |
| `descrittori_per_gruppo.txt` | per ogni gruppo i descrittori con i pesi più forti | spiega quali descrittori identificano ogni gruppo |
| `pesi_per_gruppo.csv` | tutti i pesi, gruppo per descrittore | la tabella completa dietro al file precedente |
| `scelta_soglia.txt` | confronto tra le soglie per l'ignota | mostra perché è stata scelta quella soglia |
| `prestazioni_training.txt` | efficienza e purezza per gruppo (training e vetrini mai visti) e matrice di migrazione sul training | **solo per farsi un'idea**: non sono i risultati del progetto. I risultati finali sono quelli del test (`risultati_test/`), con la matrice di migrazione completa (anche le colonne "non trovata" e "unita") |

Lo script sul training **non produce grafici**. I grafici dei risultati sul test li disegna `grafici_test.py` (vedi la sezione "Valutazione sul test" e `GRAFICI.md`).

## Valutazione sul test (`valuta_test.py`)

Lo script `analisi/logistica/valuta_test.py` applica al test il modello costruito sul training, **senza imparare niente dal test**:

1. legge `risultati_training/modello_logistico.json`;
2. legge i descrittori delle cellule del test (`results/test/cells_all.csv`, prodotto dalla stessa macro del training);
3. li standardizza con le medie e le deviazioni standard **del training**, calcola le probabilità dei 12 gruppi e assegna ogni cellula al gruppo più probabile, o all'ignota se la probabilità più alta è sotto la soglia;
4. solo alla fine confronta con le etichette di Chula (`results/test/labels.csv`), seguendo le regole di `roadmap/Criteri_di_esclusione.md` (sezione "Regole della fase di test").

Si lancia dalla cartella principale con `python3 analisi/logistica/valuta_test.py` e scrive in `analisi/logistica/risultati_test/`:

| File | Contenuto |
| --- | --- |
| `risultati_per_etichetta.csv` | una riga per etichetta di Chula: posizione, gruppo vero, esito (`corretta`, `gruppo sbagliato`, `ignota`, `non trovata`, `unita`, `esclusa (bordo)`, `esclusa (bastoncino)`, e per la classe 10 `classe 10 assegnata a un gruppo`), gruppo assegnato e sua probabilità, probabilità del gruppo vero, secondo gruppo più probabile e sua probabilità, snapped |
| `prestazioni_test.csv` | per gruppo: efficienza di segmentazione, di identificazione e totale, e purezza |
| `matrice_migrazione_test.csv` | righe = gruppo vero (più una riga per la classe 10, il controllo); colonne = gruppo assegnato, "ignota", "non trovata", "unita" |
| `riepilogo_test.txt` | tutto quanto sopra in forma leggibile, più il controllo sulla classe 10 (quante finiscono tra le ignote) e sulle probabilità (quella media delle assegnazioni corrette e di quelle sbagliate) |

**Questi sono i risultati del progetto**, riassunti in `analisi/README.md`. Il test è stato usato una volta sola: dopo aver visto i risultati il modello non è stato ritoccato.

I grafici dei risultati si disegnano con `python3 analisi/logistica/grafici_test.py` (serve anche matplotlib) e vanno in `risultati_test/grafici/`: matrice di migrazione, efficienza totale e purezza per gruppo, motivi degli errori per gruppo, descrittori responsabili della confusione principale di ogni gruppo. Come leggerli: `GRAFICI.md`.

## Pregi e limiti

- **Pregi:** usa tutti i descrittori insieme, quindi distingue anche gruppi che differiscono per una combinazione di caratteristiche; resta spiegabile con una tabella di pesi; dà una probabilità, quindi può dichiarare una cellula ignota.
- **Limiti:** la regola non si scrive come "descrittore tra a e b", ma come somma pesata; i pesi dei descrittori correlati sono difficili da interpretare uno per uno; i confini tra i gruppi sono dritti (lineari), quindi metodi più complessi possono fare ancora un po' meglio.
