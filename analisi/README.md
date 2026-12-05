# Analisi: dai descrittori ai gruppi

Il metodo scelto per riconoscere il gruppo di Chula dai descrittori delle cellule buone (`results/train/cells_good.csv`) è la **regressione logistica**: per ogni gruppo un punteggio, somma pesata di tutti i descrittori, trasformato in una probabilità. È in `logistica/`, con lo script, un `METODO.md` che spiega come funziona e la cartella `risultati_training/` con le tabelle e il modello da applicare al test.

**Attenzione:** efficienze, purezze e matrice di migrazione in `logistica/risultati_training/prestazioni_training.txt` sono **stime sul training, solo per farsi un'idea**. Non sono i risultati del progetto: quelli vengono dall'applicazione del modello al test, con le regole scritte in `roadmap/Criteri_di_esclusione.md` (sezione "Regole della fase di test"), e sono in `logistica/risultati_test/`.

## Come si lancia

Dalla cartella principale del progetto. Lo script legge `results/train/cells_good.csv`, che è già nel repository: non serve far girare la macro.

```
python3 analisi/logistica/regressione_logistica.py     # costruisce il modello sul training
python3 analisi/logistica/valuta_test.py               # lo applica al test (results/test)
python3 analisi/logistica/grafici_test.py              # disegna i grafici dei risultati sul test
```

Su Windows: `py` al posto di `python3`. Servono pandas e numpy (`pip install pandas numpy`), e matplotlib per i grafici. Ognuno impiega meno di un minuto. Il secondo script è spiegato in `logistica/METODO.md`, sezione "Valutazione sul test".

## Risultati sul test

Il modello costruito sul training è stato applicato una volta sola alle 172 immagini di test, senza ritocchi (5/12/2026). Il dettaglio è in `logistica/risultati_test/` (`riepilogo_test.txt` per leggerlo, i `.csv` per elaborarlo). Medie sui 12 gruppi:

| Efficienza di segmentazione | Efficienza di identificazione | Efficienza totale | Purezza |
| ---: | ---: | ---: | ---: |
| 99,1% | 65,1% | 64,6% | 65,0% |

- **La segmentazione non è il limite:** trova il 99% delle cellule. Gli errori sono quasi tutti di identificazione.
- **Gruppi riconosciuti meglio:** Macrocita (91% di efficienza totale), Dacriocita (76%), Microcita (71%), Ovalocita (70%). Purezza più alta: Sferocita (90%) e Normale (87%).
- **Gruppi più difficili:** Bersaglio (39%: il 26% finisce tra gli stomatociti) e Normale (45%: il 27% finisce tra le ignote, il 10% tra gli stomatociti).
- **Confusioni principali:** Ellittocita e Ovalocita (31% degli ellittociti assegnati agli ovalociti: l'allungamento varia con continuità tra i due gruppi); Bersaglio, Stomatocita e Ipocromia, che differiscono soprattutto per il pallore interno.
- **Probabilità:** le assegnazioni corrette hanno probabilità media 0,69, quelle sbagliate 0,58; negli errori il gruppo vero è il secondo più probabile nel 66% dei casi.
- **Classe 10 (controllo):** delle 33 cellule trovate, 9 (27%) risultano ignote.
- **Bastoncino:** nessuna cellula esclusa, perché le immagini 1–49 sono tutte nel training.

Le stime sui vetrini mai visti del training (efficienza di identificazione 71%, purezza 66%) erano vicine a questi risultati.

I quattro grafici dei risultati (matrice di migrazione, efficienza e purezza per gruppo, motivi degli errori, descrittori responsabili delle confusioni) sono in `logistica/risultati_test/grafici/`; come leggerli è spiegato in `logistica/GRAFICI.md`.

## Prossimo passo

Pubblicare su GitHub (vedi `roadmap/Piano_di_lavoro.md`).
