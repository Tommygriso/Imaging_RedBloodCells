# Analisi: dai descrittori ai gruppi

Il metodo scelto per riconoscere il gruppo di Chula dai descrittori delle cellule buone (`results/train/cells_good.csv`) è la **regressione logistica**: per ogni gruppo un punteggio, somma pesata di tutti i descrittori, trasformato in una probabilità. È in `logistica/`, con lo script, un `METODO.md` che spiega come funziona e la cartella `risultati_training/` con le tabelle e il modello da applicare al test.

**Attenzione:** efficienze, purezze e matrice di migrazione in `logistica/risultati_training/prestazioni_training.txt` sono **stime sul training, solo per farsi un'idea**. Non sono i risultati del progetto: quelli verranno dall'applicazione del modello al test, con le regole scritte in `roadmap/Criteri_di_esclusione.md` (sezione "Regole della fase di test"). Lo script non produce grafici: quali fare è un punto aperto.

## Come si lancia

Dalla cartella principale del progetto. Lo script legge `results/train/cells_good.csv`, che è già nel repository: non serve far girare la macro.

```
python3 analisi/logistica/regressione_logistica.py     # costruisce il modello sul training
python3 analisi/logistica/valuta_test.py               # lo applica al test (results/test)
```

Su Windows: `py` al posto di `python3`. Servono pandas e numpy (`pip install pandas numpy`). Ognuno impiega meno di un minuto. Il secondo script è spiegato in `logistica/METODO.md`, sezione "Valutazione sul test".

## Perché la regressione logistica

Abbiamo confrontato due metodi sulle stesse cellule buone, con la stessa prova su vetrini del training mai visti dal metodo (le immagini di training divise in 5 parti a blocchi di 5 immagini consecutive; il metodo costruito su 4 parti e provato sulla quinta, a turno):

| Metodo | Efficienza media | Purezza media | Ignote |
| --- | ---: | ---: | ---: |
| Metodo dei range: per ogni gruppo 3 descrittori più l'Area, ciascuno con un intervallo (proposto dal gruppo) | 46,2% | 44,4% | 5,8% |
| **Regressione logistica** | **70,6%** | **65,9%** | 11,1% |

Il metodo dei range è più semplice da leggere ("gruppo 7 → FDm2 tra a e b, Area tra c e d, …"), ma ogni regola è una "scatola" su pochi descrittori e non sfrutta le loro combinazioni: gruppi che differiscono soprattutto per il pallore interno (Normale, Stomatocita, Ipocromia, Bersaglio) si separano male. La regressione logistica usa tutti i descrittori insieme, migliora efficienza e purezza di circa 20–25 punti e resta spiegabile con una tabella di pesi per gruppo.

Il metodo dei range è stato tolto dal progetto il 5/12/2026. Script, spiegazione e risultati restano nella storia di git, all'etichetta `prima-del-lavoro-autonomo` (cartella `analisi/range/`).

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

## Prossimo passo

Decidere quali grafici fare per il paper (vedi `roadmap/Piano_di_lavoro.md`).
