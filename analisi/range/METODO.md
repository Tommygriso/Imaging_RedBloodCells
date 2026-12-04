# Metodo dei range ("metodo semplice")

Per ogni gruppo si scelgono pochi descrittori e, per ciascuno, un intervallo di valori tipici del gruppo. Una cellula appartiene al gruppo se tutti i suoi descrittori cadono nei rispettivi intervalli. Il risultato si legge come una frase: "Dacriocita → FDm2 tra a e b, Area tra c e d, Compactness tra e e f".

- Script: `analisi/range/estrai_range_descrittori.py`
- Risultati sul training: `analisi/range/risultati_training/`
- Dati usati: `results/train/cells_good.csv`, cioè solo le cellule buone (vedi `roadmap/Criteri_di_esclusione.md`)

## Come si sceglie i descrittori di un gruppo

I candidati sono tutti i descrittori calcolati dalla macro, tranne le misure di dimensione che ripetono l'area (Perimeter, EquivDiam, Feret, MinFeret): in tutto 30. Per ogni gruppo lo script ne sceglie tre, più l'Area.

**Come si misura quanto un descrittore separa due insiemi di cellule.** Si usa l'AUC: la probabilità che una cellula presa a caso dal primo insieme abbia un valore più alto di una presa a caso dal secondo. Se il descrittore non distingue niente l'AUC vale 0,5, se separa perfettamente vale 0 o 1. Lo script la riporta come separazione = |AUC − 0,5| × 2, da 0 (nessuna) a 1 (perfetta). L'AUC non risente del fatto che i gruppi hanno numeri di cellule molto diversi.

I quattro descrittori di un gruppo:

1. **Filtro generale:** il descrittore che separa meglio il gruppo da tutte le altre cellule.
2. **Filtro fine:** si cerca il gruppo "vicino", cioè quello con la mediana più simile sul primo descrittore, e si sceglie il descrittore che separa meglio il gruppo dal vicino. È quello che risolve la confusione più probabile.
3. **Conferma:** tra i rimanenti, quello con il miglior punteggio complessivo (separazione dal resto + metà della separazione dal vicino).
4. **Area, sempre**, se non è già tra i tre. L'ingrandimento è lo stesso in tutto il dataset, quindi la dimensione in pixel è affidabile. Senza, un macrocita rotondo rispetterebbe la regola delle cellule normali.

I descrittori 2 e 3 non possono essere quasi uguali a quelli già scelti: due descrittori con correlazione di Spearman |ρ| ≥ 0,8 (per esempio Roundness e Compactness) misurano la stessa cosa, e il secondo restringerebbe la regola senza aggiungere informazione.

## Come si fissano gli intervalli

Per ogni descrittore scelto, l'intervallo del gruppo va da un percentile basso a uno alto dei valori delle sue cellule. L'ampiezza è un compromesso:
- intervalli stretti (P25–P75) lasciano fuori molte cellule del gruppo, che diventano ignote;
- intervalli larghi (P1–P99) fanno rientrare molte cellule in più gruppi insieme.

Lo script prova P25–P75, P10–P90, P5–P95, P2,5–P97,5 e P1–P99, e tiene l'ampiezza con l'F1 medio più alto sul training. L'F1 è la media armonica di efficienza e purezza, mediata sui 12 gruppi in modo che i gruppi piccoli contino quanto quelli grandi. Il confronto è in `scelta_ampiezza.txt`.

## Come si assegna una cellula

1. Si controlla, gruppo per gruppo, se la cellula rispetta la regola: tutti i descrittori del gruppo nei rispettivi intervalli.
2. **Nessun gruppo:** la cellula è **ignota**. L'assegnazione non è mai forzata.
3. **Un solo gruppo:** va a quel gruppo.
4. **Più gruppi:** va al gruppo di cui è più vicina alle mediane. La distanza da un gruppo è la media, sui suoi descrittori, di |valore − mediana| / (P75 − P25), cioè quanti "intervalli interquartili" la cellula dista dal centro del gruppo.

## Come si valuta

Lo script misura efficienza e purezza di ogni gruppo in due modi, scritti in `prestazioni_training.txt`:

- **Sul training:** le regole sono costruite e giudicate sulle stesse cellule, quindi il risultato è ottimista.
- **Su vetrini mai visti:** le immagini di training sono divise in 5 parti, a blocchi di 5 immagini consecutive, così un vetrino sta tutto in una parte. Si rifà tutto il metodo (descrittori, ampiezza, intervalli) su 4 parti e lo si prova sulla quinta, a turno. È la stima di cosa aspettarsi dal test.

Il test vero si usa una volta sola, alla fine, con le regole ottenute su tutto il training senza ritoccarle.

## File prodotti e a cosa servono

| File | Contenuto | A cosa serve |
| --- | --- | --- |
| `descrittori_range_per_classe.txt` / `.csv` | per ogni gruppo: descrittori, ruolo, percentili, intervallo scelto e separazione | **sono le regole da applicare al test**; servono anche a spiegare quali descrittori identificano ogni gruppo |
| `scelta_ampiezza.txt` | confronto tra le ampiezze provate | mostra perché è stata scelta quell'ampiezza degli intervalli |
| `prestazioni_training.txt` | efficienza e purezza per gruppo (training e vetrini mai visti) e matrice di migrazione sul training | **solo per farsi un'idea** e confrontare i metodi: non sono i risultati del progetto. I risultati finali verranno dal test, con la matrice di migrazione completa (anche le colonne "non trovata" e "unita") |

Lo script **non produce grafici**: quali grafici fare (per scegliere i descrittori e per il paper) è un punto ancora aperto, da decidere insieme (vedi `roadmap/Piano_di_lavoro.md`).

## Pregi e limiti

- **Pregi:** si capisce e si spiega facilmente; le regole si scrivono in una tabella e si possono applicare anche a mano; dichiara "ignota" una cellula che non somiglia a nessun gruppo.
- **Limiti:** ogni regola è una "scatola" allineata agli assi su pochi descrittori, quindi non sfrutta le combinazioni di descrittori. Gruppi che differiscono soprattutto per la distribuzione del pallore interno (Normale, Stomatocita, Ipocromia, Bersaglio) si separano male.

Per il confronto con un metodo che usa tutti i descrittori insieme vedi `analisi/logistica/METODO.md`.
