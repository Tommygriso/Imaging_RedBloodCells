# Progetto Image Processing – Piano di lavoro

3 dicembre 2026

## Obiettivo

Individuare quali descrittori distinguono ciascun tipo di globulo rosso e valutare quanto bene la nostra pipeline li riconosce, usando come verità le etichette del dataset Chula-RBC-12.

## Dati: divisione in training e test

Uno script Python divide le immagini in due cartelle, training e test, in modo che ogni gruppo abbia circa il 75% delle sue cellule nel training e il 25% nel test.

- Si scartano le immagini senza etichette: restano 621 immagini con 22.106 cellule etichettate.
- La divisione è per immagine, non per cellula: tutte le cellule di un'immagine finiscono nella stessa cartella.
- Le immagini consecutive vengono dallo stesso vetrino. Per non avere lo stesso vetrino in entrambe le cartelle, lo script sposta blocchi di 5 immagini consecutive. Una prova con blocchi di 5 dà tra il 73% e il 77% di ogni gruppo nel training.

## Fase 1: training

1. La macro di training segmenta tutte le cellule delle immagini di training, indipendentemente dalla forma, e assegna a ognuna i descrittori e la classe di Chula.
2. Per ogni gruppo si individuano i descrittori che lo distinguono dagli altri e si fissano i vincoli (soglie) su quei descrittori.

## Fase 2: test

1. La macro di test usa la stessa identica segmentazione sulle immagini di test e assegna ogni cellula trovata a un gruppo con i vincoli della Fase 1, senza ritoccarli. L'assegnazione non è mai forzata: una cellula che non rispetta i vincoli di nessun gruppo viene classificata come ignota.
2. Ogni cellula etichettata da Chula ha uno di quattro esiti:
    - **non trovata**: il suo punto non cade in nessuna cellula segmentata;
    - **unita**: cade in una cellula segmentata che contiene anche un'altra etichetta;
    - **trovata e assegnata al gruppo giusto**;
    - **trovata e assegnata a un gruppo sbagliato, oppure classificata ignota**.
3. Le cellule trovate senza etichetta non si possono giudicare e si escludono.
4. Le etichette su cellule che toccano il bordo dell'immagine si escludono dal conteggio, perché la macro scarta quelle cellule di proposito.

## Valutazione

Per ogni gruppo si calcola, sommando i conteggi di tutte le immagini di test (non facendo la media delle percentuali per immagine):

- **Efficienza di segmentazione**: cellule trovate (non unite) / cellule etichettate.
- **Efficienza di identificazione**: cellule assegnate al gruppo giusto / cellule trovate.
- **Efficienza totale**: il prodotto delle due, cioè cellule assegnate al gruppo giusto / cellule etichettate.
- **Purezza**: tra le cellule etichettate assegnate a un gruppo, quante appartengono davvero a quel gruppo.
- **Matrice di migrazione**: righe = gruppo vero, colonne = gruppo assegnato, più le colonne "ignota", "non trovata" e "unita".

Esempio: se il gruppo 8 ha 20 cellule e 15 sono assegnate correttamente, la riga del gruppo 8 della matrice dice quante delle 5 mancanti non sono state trovate, quante sono rimaste unite e in quale gruppo sono finite le altre.

Più i vincoli sono stretti, più cellule finiscono tra le ignote: la purezza dei gruppi sale e l'efficienza scende. Una cellula che rispetta i vincoli di più gruppi va assegnata con una regola fissata in anticipo, per esempio un ordine di priorità tra i gruppi.

## Risultato atteso

Una tabella che indica, per ogni tipo di cellula, i descrittori più efficaci, e una misura dell'accuratezza della pipeline completa.

## Decisioni prese

- **Classi**: tutte quelle del dataset.
- **Descrittori**: quelli del documento "Descrittori di forma e texture per la classificazione dei globuli rossi":
    - dimensione: area;
    - forma: formfactor, roundness, compactness, aspect ratio, solidity, convexity e descrittori di Fourier normalizzati;
    - intensità e texture sul canale verde: mean, deviazione standard, uniformity, entropy, skew, roughness e rapporto tra intensità centrale e media della cellula.

## Prossimi passi

- [x] Creare il repository GitHub del progetto.
- [x] Decidere quali classi includere.
- [x] Scrivere lo script Python che divide le immagini in training e test: 75/25 per ogni gruppo, a blocchi di 5 immagini consecutive, senza le immagini prive di etichette.
- [x] Scegliere i descrittori da calcolare.
- [x] Far girare la macro di training: per ogni cellula, i descrittori e la classe di Chula.
- [x] Etichette (tag) `v1` e `v2` create su GitHub, dalla pagina *Releases*.
- [x] Aggiornare la macro di training (`Macros/rbc_training.ijm`):
    - tre file di cellule: `cells_all.csv` (tutte), `cells_good.csv` (solo le buone, su cui studiare i descrittori) e `cells_discarded.csv` (solo le scartate);
    - in tutti e tre una colonna `motivo` (vuota per le buone) e una colonna 0/1 per ogni motivo di scarto: senza etichetta, classe 10, unite, bordo, bastoncino, snapped. Se una cellula ha più motivi, in `motivo` va il primo in quest'ordine;
    - descrittori calcolati anche per le cellule sul bordo, per mostrare nel paper perché si scartano;
    - le cellule snapped si scartano. La tolleranza di 5 px resta solo per sapere a quale cellula va l'etichetta, così nel riepilogo risultano "snapped" e non "non trovate";
    - bastoncino: maschera fissa `Macros/fiber_mask.png`, ricavata dalla mediana delle immagini 1–49 e applicata solo a quelle; si scarta ogni cellula che la tocca;
    - in `labels.csv` una colonna `motivo` per ogni etichetta: buona, non trovata, oppure il motivo della sua cellula;
    - un riepilogo `.txt`: sulle cellule trovate, quante sono senza etichetta e, tra le etichettate, quante si scartano per ciascun motivo; lo stesso dal lato delle etichette di Chula, comprese le non trovate. Tutto in totale e per gruppo, con la nota che le cellule unite con una sola etichetta non si possono contare.
- [x] Provare la macro v2 su poche immagini (8 immagini di training, 5 delle quali tra 1 e 49 per controllare il bastoncino) e correggere gli eventuali errori.
- [x] Rilanciare la macro aggiornata sulle immagini di training.
- [x] Aggiornare i README (quello principale, `Macros/README.md` e `results/README.md`) con i nuovi file e le nuove colonne; nel README principale aggiungere il rimando a `VERSIONI.md`.
- [x] Scrivere `roadmap/Criteri_di_esclusione.md`, richiamato dal README: perché nel training si escludono le cellule senza etichetta, di classe 10, unite, sul bordo, sul bastoncino e snapped; e perché nel test si escludono solo bordo e bastoncino, mentre unite e non trovate contano come errori.
- [x] Scegliere per ogni gruppo i descrittori che lo identificano meglio, in due modi: metodo dei range e regressione logistica (`analisi/logistica/`), ognuno con un `METODO.md`. Il metodo dei range è stato poi tolto (si recupera dall'etichetta `prima-del-lavoro-autonomo`).
- [x] Calcolare gli intervalli dei descrittori scelti per ogni gruppo (percentili, ampiezza scelta sul training) e la regola per le cellule che rientrano in più gruppi (la più vicina alle mediane).
- [x] Scrivere i criteri di selezione, del tipo "gruppo 7 → FDm2 tra x e y e Area tra z e k" (metodo dei range, poi tolto).
- [x] Registrare la scelta del metodo: **regressione logistica** (decisa il 5/12/2026), in questo piano, `analisi/README.md` e `VERSIONI.md`. La cartella `analisi/range/` è stata cancellata.
- [x] Fissare le regole del test prima di applicarlo, e scriverle (in `roadmap/Criteri_di_esclusione.md`, sezione "Regole della fase di test"): etichette snapped contate come trovate, classe 10 (controllo: dovrebbe risultare ignota), soglia per l'ignota (0,4, già salvata nel modello), segmentazione della v2 senza la correzione delle cellule pallide.
- [x] Far girare la macro di training (`Macros/rbc_training.ijm`) sulle 172 immagini di `split/test`, con i risultati in `results/test`. Niente macro separata: così la segmentazione e i descrittori sono identici per costruzione, e alla regressione logistica servono comunque tutti i descrittori. Nel test `cells_good.csv` e `cells_discarded.csv` non si usano; `riepilogo_scarti.txt` serve a dire quante cellule del test sono escluse e perché.
- [x] Scrivere lo script di valutazione `analisi/logistica/valuta_test.py`. Non impara niente dal test: legge `modello_logistico.json` (medie, deviazioni standard, pesi e soglia del training) e `results/test/cells_all.csv`, assegna ogni cellula al gruppo più probabile o all'ignota, e solo alla fine la confronta con le etichette di Chula. Scrive: un file con una riga per etichetta (gruppo vero, esito, gruppo assegnato e probabilità, probabilità del gruppo vero, secondo gruppo più probabile, snapped) e un riepilogo con l'efficienza di segmentazione, di identificazione e totale, la purezza per gruppo, la matrice di migrazione completa (colonne "ignota", "non trovata" e "unita"), le cellule di classe 10 finite tra le ignote e la probabilità media delle assegnazioni giuste e sbagliate.
- [x] Applicare il modello al test, una volta sola e senza ritocchi, e scrivere i risultati finali: `analisi/logistica/risultati_test/`, riassunti in `analisi/README.md` (medie sui 12 gruppi: efficienza totale 64,6%, purezza 65,0%).
- [x] Grafici dei risultati sul test (`analisi/logistica/grafici_test.py`, spiegati in `analisi/logistica/GRAFICI.md`): matrice di migrazione, efficienza totale e purezza per gruppo, motivi degli errori per gruppo, descrittori responsabili della confusione principale di ogni gruppo.
- [ ] (In futuro) Generare le immagini che mostrano gli step della segmentazione della macro (canale verde, correzione flat-field, soglia di Otsu, Fill Holes, watershed sugli ammassi, contorni finali), da usare nel paper.
- [ ] Pubblicare: unire il ramo `lavoro-autonomo` al `main`, mettere l'etichetta `v3` e caricare su GitHub (quando lo decidiamo).
- [ ] Per il paper: caricare lo zip con le immagini di controllo (`qc`) della v1, oggi in `results/Old results`, come allegato dell'etichetta `v1` nella pagina *Releases* di GitHub. Nel repository normale non entra, perché il `.gitignore` esclude i file `.zip` e la cartella `Old results`.
