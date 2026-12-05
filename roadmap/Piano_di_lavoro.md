# Progetto Image Processing – Piano di lavoro

5 dicembre 2026 (versione finale; prima stesura 3 dicembre)

## Obiettivo

Individuare quali descrittori distinguono ciascun tipo di globulo rosso e valutare quanto bene la nostra pipeline li riconosce, usando come verità le etichette del dataset Chula-RBC-12.

## Dati: divisione in training e test

Uno script Python (`split_dataset.py`) divide le immagini in due cartelle, training e test, in modo che ogni gruppo abbia circa il 75% delle sue cellule nel training e il 25% nel test.

- Si scartano le immagini senza etichette: restano 621 immagini con 22.106 cellule etichettate.
- La divisione è per immagine, non per cellula: tutte le cellule di un'immagine finiscono nella stessa cartella.
- Le immagini consecutive vengono dallo stesso vetrino. Per non avere lo stesso vetrino in entrambe le cartelle, lo script sposta blocchi di 5 immagini consecutive.
- Risultato: 449 immagini di training (16.540 etichette) e 172 di test (5.566), con ogni gruppo tra il 73% e il 76% nel training.

## Fase 1: training

1. La macro (`Macros/rbc_training.ijm`) segmenta tutte le cellule delle immagini di training, indipendentemente dalla forma, e assegna a ognuna i descrittori e la classe di Chula. Si scartano le cellule la cui classe o i cui descrittori non sono affidabili (`roadmap/Criteri_di_esclusione.md`).
2. Sulle cellule buone si costruisce il modello che riconosce i gruppi: una **regressione logistica**, che per ogni gruppo calcola un punteggio come somma pesata di tutti i descrittori e lo trasforma in una probabilità (`analisi/logistica/METODO.md`). I pesi dicono quali descrittori identificano ogni gruppo. Sul training si sceglie anche la soglia sotto cui una cellula è ignota.

## Fase 2: test

1. La **stessa macro** gira sulle immagini di test, così segmentazione e descrittori sono identici per costruzione. Lo script di valutazione (`analisi/logistica/valuta_test.py`) assegna ogni cellula trovata al gruppo più probabile secondo il modello della Fase 1, senza ritoccarlo. L'assegnazione non è mai forzata: se nessun gruppo ha probabilità almeno pari alla soglia, la cellula è ignota.
2. Ogni etichetta di Chula ha uno di questi esiti:
    - **esclusa**: la sua cellula tocca il bordo dell'immagine (è tagliata dall'inquadratura) o il bastoncino (difetto dello strumento); non entra nel conteggio;
    - **non trovata**: il suo punto non cade in nessuna cellula segmentata, nemmeno entro 5 pixel;
    - **unita**: cade in una cellula segmentata che contiene anche un'altra etichetta;
    - **trovata e assegnata al gruppo giusto**;
    - **trovata e assegnata a un gruppo sbagliato, oppure classificata ignota**.
3. Le etichette snapped (appena fuori dal contorno) contano come trovate. Le cellule di classe 10 non hanno un gruppo giusto: sono un controllo (dovrebbero risultare ignote).
4. Le cellule trovate senza etichetta non si possono giudicare e si escludono.

Le regole complete, fissate prima di applicare il modello, sono in `roadmap/Criteri_di_esclusione.md`, sezione "Regole della fase di test".

## Valutazione

Per ogni gruppo si calcola, sommando i conteggi di tutte le immagini di test (non facendo la media delle percentuali per immagine):

- **Efficienza di segmentazione**: etichette trovate (non unite) / etichette valutate (escluse quelle su cellule al bordo o sul bastoncino).
- **Efficienza di identificazione**: cellule assegnate al gruppo giusto / cellule trovate.
- **Efficienza totale**: il prodotto delle due, cioè cellule assegnate al gruppo giusto / cellule etichettate.
- **Purezza**: tra le cellule etichettate assegnate a un gruppo (classe 10 compresa), quante appartengono davvero a quel gruppo.
- **Matrice di migrazione**: righe = gruppo vero, colonne = gruppo assegnato, più le colonne "ignota", "non trovata" e "unita".

Esempio: se il gruppo 8 ha 20 cellule e 15 sono assegnate correttamente, la riga del gruppo 8 della matrice dice quante delle 5 mancanti non sono state trovate, quante sono rimaste unite, quante sono ignote e in quale gruppo sono finite le altre.

Più la soglia per l'ignota è alta, più cellule finiscono tra le ignote: la purezza dei gruppi sale e l'efficienza scende. La soglia (0,4) è stata scelta sul training, come compromesso tra le due (l'F1 medio più alto tra le soglie provate, `scelta_soglia.txt`). Una cellula va al gruppo più probabile, o è ignota se la probabilità più alta è sotto la soglia, quindi non serve una regola per le cellule che somigliano a più gruppi.

## Risultato

- **Quali descrittori identificano ogni gruppo:** `analisi/logistica/risultati_training/descrittori_per_gruppo.txt` (i pesi più forti per gruppo), riassunto in `analisi/README.md`.
- **Accuratezza della pipeline completa sul test:** `analisi/logistica/risultati_test/`, riassunta in `analisi/README.md`, con i grafici spiegati in `analisi/logistica/GRAFICI.md`. Medie sui 12 gruppi: efficienza di segmentazione 99,1%, di identificazione 65,1%, totale 64,6%, purezza 65,0%.

## Decisioni prese

- **Classi**: tutte le classi del dataset come gruppi (12), tranne la 10 (non categorizzata), che è esclusa dal training e nel test fa solo da controllo.
- **Descrittori**: quelli di `roadmap/Descrittori_globuli_rossi.md` (30 nel modello):
    - dimensione: area;
    - forma: formfactor, roundness, compactness, aspect ratio, solidity, convexity e descrittori di Fourier normalizzati;
    - intensità e texture sul canale verde: mean, deviazione standard, uniformity, entropy, skew, roughness e rapporto tra intensità centrale e media della cellula (CenterRatio).
- **Metodo**: regressione logistica (deciso il 5/12/2026). Era stato provato anche un metodo a intervalli sui descrittori, poi tolto (`VERSIONI.md`).
- **Segmentazione**: quella della v2 per training e test, senza la correzione delle cellule pallide (provata, migliora i risultati solo di circa mezzo punto).

## Passi fatti e da fare

- [x] Creare il repository GitHub del progetto.
- [x] Decidere quali classi includere.
- [x] Scrivere lo script Python che divide le immagini in training e test: 75/25 per ogni gruppo, a blocchi di 5 immagini consecutive, senza le immagini prive di etichette.
- [x] Scegliere i descrittori da calcolare.
- [x] Far girare la macro sulle immagini di training (v1): per ogni cellula, i descrittori e la classe di Chula.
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
- [x] Scrivere `roadmap/Criteri_di_esclusione.md`, richiamato dal README: perché nel training si escludono le cellule senza etichetta, di classe 10, unite, sul bordo, sul bastoncino e snapped; e perché nel test si escludono solo le etichette su cellule al bordo o sul bastoncino, mentre unite e non trovate contano come errori.
- [x] Scegliere per ogni gruppo i descrittori che lo identificano meglio, in due modi: un metodo a intervalli sui descrittori ("metodo dei range") e la regressione logistica (`analisi/logistica/`). Il metodo dei range è stato poi tolto (si recupera dall'etichetta `prima-del-lavoro-autonomo`).
- [x] Registrare la scelta del metodo: **regressione logistica** (decisa il 5/12/2026), in questo piano, `analisi/README.md` e `VERSIONI.md`. La cartella `analisi/range/` è stata cancellata.
- [x] Fissare le regole del test prima di applicare il modello al test, e scriverle (in `roadmap/Criteri_di_esclusione.md`, sezione "Regole della fase di test"): etichette snapped contate come trovate, classe 10 (controllo: dovrebbe risultare ignota), soglia per l'ignota (0,4, già salvata nel modello), segmentazione della v2 senza la correzione delle cellule pallide.
- [x] Far girare la stessa macro (`Macros/rbc_training.ijm`) sulle 172 immagini di `split/test`, con i risultati in `results/test`. Niente macro separata: così la segmentazione e i descrittori sono identici per costruzione, e alla regressione logistica servono comunque tutti i descrittori. Nel test `cells_good.csv`, `cells_discarded.csv` e `riepilogo_scarti.txt` non si usano, perché seguono le regole del training.
- [x] Scrivere lo script di valutazione `analisi/logistica/valuta_test.py`. Non impara niente dal test: legge `modello_logistico.json` (medie, deviazioni standard, pesi e soglia del training) e `results/test/cells_all.csv`, assegna ogni cellula al gruppo più probabile o all'ignota, e solo alla fine la confronta con le etichette di Chula. Scrive: un file con una riga per etichetta (gruppo vero, esito, gruppo assegnato e probabilità, probabilità del gruppo vero, secondo gruppo più probabile, snapped), le prestazioni per gruppo e la matrice di migrazione in `.csv`, e un riepilogo con l'efficienza di segmentazione, di identificazione e totale, la purezza per gruppo, la matrice di migrazione completa (colonne "ignota", "non trovata" e "unita"), le cellule di classe 10 finite tra le ignote e la probabilità media delle assegnazioni giuste e sbagliate.
- [x] Applicare il modello al test, una volta sola e senza ritocchi, e scrivere i risultati finali: `analisi/logistica/risultati_test/`, riassunti in `analisi/README.md` (medie sui 12 gruppi: efficienza di segmentazione 99,1%, di identificazione 65,1%, totale 64,6%, purezza 65,0%).
- [x] Grafici dei risultati sul test (`analisi/logistica/grafici_test.py`, spiegati in `analisi/logistica/GRAFICI.md`): matrice di migrazione, efficienza totale e purezza per gruppo, motivi degli errori per gruppo, descrittori responsabili della confusione principale di ogni gruppo.
- [x] Correggere tutti i documenti `.md` per la versione finale.
- [x] Immagini degli step della macro per il paper (`passaggi_macro/`): la macro divisa in 7 step (canale verde e flat-field, soglia di Otsu e Fill Holes, watershed sugli ammassi, filtro sull'area con bordo e bastoncino, etichette, motivi di scarto, descrittori), con le immagini intermedie e i valori di ogni passo sulle immagini 22 e 27, e `verifica.py` che controlla che i risultati coincidano con la macro principale.
- [ ] Pubblicare: unire il ramo `lavoro-autonomo` al `main`, mettere l'etichetta `v3` e caricare su GitHub il `main` e le etichette `v3` e `prima-del-lavoro-autonomo` (quando lo decidiamo).
- [ ] Per il paper: caricare lo zip con le immagini di controllo (`qc`) della v1, oggi in `results/Old results`, come allegato dell'etichetta `v1` nella pagina *Releases* di GitHub. Nel repository normale non entra, perché il `.gitignore` esclude i file `.zip` e la cartella `Old results`.
