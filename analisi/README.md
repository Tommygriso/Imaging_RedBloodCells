# Analisi: dai descrittori ai gruppi

Il metodo scelto per riconoscere il gruppo di Chula dai descrittori delle cellule buone (`results/train/cells_good.csv`) è la **regressione logistica**: per ogni gruppo un punteggio, somma pesata di tutti i descrittori, trasformato in una probabilità. È in `logistica/`, con lo script, un `METODO.md` che spiega come funziona e la cartella `risultati_training/` con le tabelle e il modello da applicare al test.

**Attenzione:** efficienze, purezze e matrice di migrazione in `logistica/risultati_training/prestazioni_training.txt` sono **stime sul training, solo per farsi un'idea**. Non sono i risultati del progetto: quelli verranno dall'applicazione del modello al test, con le regole scritte in `roadmap/Criteri_di_esclusione.md` (sezione "Regole della fase di test"). Lo script non produce grafici: quali fare è un punto aperto.

## Come si lancia

Dalla cartella principale del progetto. Lo script legge `results/train/cells_good.csv`, che è già nel repository: non serve far girare la macro.

```
python3 analisi/logistica/regressione_logistica.py
```

Su Windows: `py` al posto di `python3`. Servono pandas e numpy (`pip install pandas numpy`). Impiega meno di un minuto.

## Perché la regressione logistica

Abbiamo confrontato due metodi sulle stesse cellule buone, con la stessa prova su vetrini del training mai visti dal metodo (le immagini di training divise in 5 parti a blocchi di 5 immagini consecutive; il metodo costruito su 4 parti e provato sulla quinta, a turno):

| Metodo | Efficienza media | Purezza media | Ignote |
| --- | ---: | ---: | ---: |
| Metodo dei range: per ogni gruppo 3 descrittori più l'Area, ciascuno con un intervallo (proposto dal gruppo) | 46,2% | 44,4% | 5,8% |
| **Regressione logistica** | **70,6%** | **65,9%** | 11,1% |

Il metodo dei range è più semplice da leggere ("gruppo 7 → FDm2 tra a e b, Area tra c e d, …"), ma ogni regola è una "scatola" su pochi descrittori e non sfrutta le loro combinazioni: gruppi che differiscono soprattutto per il pallore interno (Normale, Stomatocita, Ipocromia, Bersaglio) si separano male. La regressione logistica usa tutti i descrittori insieme, migliora efficienza e purezza di circa 20–25 punti e resta spiegabile con una tabella di pesi per gruppo.

Il metodo dei range è stato tolto dal progetto il 5/12/2026. Script, spiegazione e risultati restano nella storia di git, all'etichetta `prima-del-lavoro-autonomo` (cartella `analisi/range/`).

## Prossimo passo

Applicare al test, una volta sola e senza ritocchi, il modello ottenuto su tutto il training (`logistica/risultati_training/modello_logistico.json`). Prima servono la macro di test e lo script di valutazione (vedi `roadmap/Piano_di_lavoro.md`).
