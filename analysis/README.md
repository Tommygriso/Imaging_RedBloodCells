# Analisi: dai descrittori ai gruppi

Il metodo scelto per riconoscere il gruppo di Chula dai descrittori delle cellule buone (`results/train/cells_good.csv`) è la **regressione logistica**: per ogni gruppo un punteggio, somma pesata di tutti i descrittori, trasformato in una probabilità. In questa cartella ci sono i tre script, `METHOD.md` (come funziona), `FIGURES.md` (come leggere i grafici) e le cartelle `training_results/` (il modello e le sue tabelle) e `test_results/` (i risultati finali).

**Attenzione:** efficienze, purezze e matrice di migrazione in `training_results/training_performance.txt` sono **stime sul training, solo per farsi un'idea**. Non sono i risultati del progetto: quelli vengono dall'applicazione del modello al test, con le regole scritte in `roadmap/exclusion_criteria.md` (sezione "Regole della fase di test"), e sono in `test_results/`.

## Come si lancia

Dalla cartella principale del progetto, in quest'ordine (ognuno usa i file scritti dal precedente). Tutto quello che leggono è già nel repository (`results/train`, `results/test`): non serve far girare la macro. Rilanciati sullo stesso computer danno sempre gli stessi risultati; su un computer diverso il modello può cambiare di poco (fino a circa un punto e mezzo su qualche gruppo) per gli arrotondamenti nei calcoli.

```
python3 analysis/logistic_regression.py   # costruisce il modello sul training
python3 analysis/evaluate_test.py         # lo applica al test (results/test)
python3 analysis/plot_test_results.py     # disegna i grafici dei risultati sul test
```

Su Windows: `py` al posto di `python3`. Servono pandas e numpy (`pip install pandas numpy`), e matplotlib per i grafici. Il primo impiega circa un minuto, gli altri pochi secondi. Cosa fa e cosa scrive ogni script è spiegato in `METHOD.md`.

## Quali descrittori identificano ogni gruppo

Per ogni gruppo, i 4 descrittori con il peso più forte nel modello (da `training_results/top_descriptors_per_class.txt`; tabella completa in `weights_per_class.csv`). Il segno dice il verso: **+** valori alti spingono verso il gruppo, **−** lo allontanano. Tra descrittori molto correlati (per esempio StdDev e Roughness, o Roundness e Compactness) il peso si divide in modo quasi arbitrario, quindi vanno letti insieme e non uno alla volta.

| Gruppo | 1° | 2° | 3° | 4° |
| --- | --- | --- | --- | --- |
| Normale | Entropy −0,78 | CenterRatio +0,78 | Roundness +0,56 | Solidity +0,55 |
| Macrocita | Area +2,93 | CenterRatio +1,39 | Mean −1,01 | StdDev −0,73 |
| Microcita | Area −3,41 | Entropy −0,70 | Convexity −0,61 | Roundness +0,60 |
| Sferocita | CenterRatio −2,72 | Mean −1,92 | Area −0,99 | StdDev −0,78 |
| Bersaglio | CenterRatio −2,13 | Mean +1,72 | Roughness +1,46 | Area +1,07 |
| Stomatocita | StdDev +2,32 | Mean +1,02 | CenterRatio −0,85 | Skew +0,77 |
| Ovalocita | Mean −1,66 | Roundness −0,86 | Formfactor +0,71 | Skew −0,64 |
| Dacriocita | Compactness −1,65 | Roundness −1,46 | FDm2 +0,95 | Entropy +0,78 |
| Burr cell | Formfactor −2,18 | Solidity −1,37 | FDp2 −1,20 | FDdev −1,14 |
| Schistocita | Area −2,34 | Convexity +1,08 | Formfactor −1,07 | Entropy +0,88 |
| Ipocromia | Mean +3,67 | CenterRatio +2,54 | Skew −0,84 | Area +0,58 |
| Ellittocita | StdDev −1,57 | CenterRatio +1,49 | Roundness −1,18 | Skew +1,07 |

I numeri dicono di quanto sale (o scende) il punteggio del gruppo quando il descrittore sale di una deviazione standard.

## Risultati sul test

Il modello costruito sul training è stato applicato una volta sola alle 172 immagini di test, senza ritocchi (5/12/2026). Il dettaglio è in `test_results/` (`test_summary.txt` per leggerlo, i `.csv` per elaborarlo). Medie sui 12 gruppi:

| Efficienza di segmentazione | Efficienza di identificazione | Efficienza totale | Purezza |
| ---: | ---: | ---: | ---: |
| 99,1% | 65,1% | 64,6% | 65,0% |

- **La segmentazione non è il limite:** trova il 99% delle cellule. Gli errori sono quasi tutti di identificazione.
- **Gruppi riconosciuti meglio:** Macrocita (91% di efficienza totale), Dacriocita (76%), Microcita (71%), Ovalocita (70%). Purezza più alta: Sferocita (90%) e Normale (87%).
- **Gruppi più difficili:** Bersaglio (39%: il 26% finisce tra gli stomatociti) e Normale (45%: il 27% finisce tra le ignote, il 10% tra gli stomatociti).
- **Confusioni principali:** Ellittocita e Ovalocita (31% degli ellittociti assegnati agli ovalociti: l'allungamento varia con continuità tra i due gruppi); Bersaglio, Stomatocita e Ipocromia, che differiscono soprattutto per il pallore interno.
- **Probabilità:** le assegnazioni corrette hanno probabilità media 0,69, quelle sbagliate 0,58; negli errori il gruppo vero è il secondo più probabile nel 66% dei casi.
- **Classe 10 (controllo):** delle 33 cellule trovate, 9 (27%) risultano ignote.
- **Etichette escluse:** 277 su cellule al bordo; nessuna sul bastoncino, perché le immagini 1–49 sono tutte nel training.

Le stime sui vetrini mai visti del training (efficienza di identificazione 71%, purezza 66%) erano vicine a questi risultati, un po' ottimistiche per l'efficienza (71% contro 65%).

I quattro grafici dei risultati (matrice di migrazione, efficienza e purezza per gruppo, motivi degli errori, descrittori responsabili delle confusioni) sono in `test_results/figures/`; come leggerli è spiegato in `FIGURES.md`.

## Stato

Il progetto è completo e pubblicato come versione `v3` (vedi `CHANGELOG.md`).
