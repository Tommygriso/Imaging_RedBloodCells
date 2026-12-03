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
- [ ] Etichette (tag) `v1` e `v2` su GitHub: il commit della v2 è caricato, le etichette vanno create dalla pagina *Releases* (vedi `VERSIONI.md`).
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
- [x] Valutare quali grafici fare con i dati di `cells_good.csv` del training: piani a due descrittori per gruppo, mediane per gruppo, pesi, matrici di migrazione (in `analisi/`).
- [x] Scegliere per ogni gruppo i descrittori che lo identificano meglio, in due modi: metodo dei range (`analisi/range/`) e regressione logistica (`analisi/logistica/`); ognuno ha un `METODO.md`.
- [x] Calcolare gli intervalli dei descrittori scelti per ogni gruppo (percentili, ampiezza scelta sul training) e la regola per le cellule che rientrano in più gruppi (la più vicina alle mediane).
- [x] Scrivere i criteri di selezione, del tipo "gruppo 7 → FDm2 tra x e y e Area tra z e k": `analisi/range/risultati_training/descrittori_range_per_classe.txt`.
- [ ] Decidere se tenere tutti e due i metodi (range come metodo principale e logistica come confronto) o uno solo: confronto in `analisi/README.md`.
- [ ] Scrivere la macro di test: la stessa identica segmentazione del training, con i descrittori che servono ai metodi scelti (alla regressione logistica servono tutti).
- [ ] Applicare i criteri al test, una volta sola e senza ritocchi, e calcolare per ogni gruppo le efficienze, la purezza e la matrice di migrazione.
- [ ] Per il paper: caricare lo zip con le immagini di controllo (`qc`) della v1, oggi in `results/Old results`, come allegato dell'etichetta `v1` nella pagina *Releases* di GitHub. Nel repository normale non entra, perché il `.gitignore` esclude i file `.zip` e la cartella `Old results`.
