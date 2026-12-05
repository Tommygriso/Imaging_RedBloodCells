# Come leggere i grafici dei risultati sul test

I grafici sono in `analisi/logistica/risultati_test/grafici/` e si rigenerano con

```
python3 analisi/logistica/grafici_test.py
```

dopo `valuta_test.py`. Servono pandas, numpy e matplotlib. Tutti riguardano il **test**: il modello costruito sul training applicato una volta sola, con le regole di `roadmap/Criteri_di_esclusione.md` (sezione "Regole della fase di test"). Le etichette escluse (cellula sul bordo o sul bastoncino) non compaiono; la classe 10 è solo un controllo e non è nei grafici (il risultato è in `riepilogo_test.txt`).

## 1. Matrice di migrazione (`1_matrice_migrazione.png`)

**Cosa mostra:** dove finiscono le etichette di ogni gruppo, come in una matrice di confusione standard.

- **Righe:** il gruppo vero secondo Chula.
- **Colonne:** a sinistra della linea nera, il gruppo assegnato dal modello; a destra, gli esiti senza gruppo: **ignota** (nessun gruppo con probabilità almeno 0,4), **non trovata** e **unita** (errori della segmentazione).
- **Numeri:** il **numero di etichette** in ogni casella; le caselle vuote valgono 0.
- **Totale (vere)**, colonna a destra: quante etichette di quel gruppo ci sono nel test.
- **Totale assegnate**, riga in basso: quante cellule il modello ha assegnato a quel gruppo (o all'ignota, o quante sono non trovate e unite).
- **Colore:** la frazione della riga, cioè delle etichette di quel gruppo vero. Serve a leggere allo stesso modo i gruppi piccoli (Dacriocita, 75 etichette) e quelli grandi (Normale, 1.519): con il colore legato al numero assoluto le cellule normali renderebbero quasi bianco tutto il resto.

**Come si legge:**

- la **diagonale** (in grassetto) sono le cellule assegnate al gruppo giusto: diviso per il totale della riga dà l'**efficienza totale**, diviso per il totale della colonna dà circa la **purezza** (la purezza in `prestazioni_test.csv` conta anche le cellule di classe 10 assegnate al gruppo, che qui non compaiono);
- una casella fuori diagonale con un numero alto è una **confusione**: per esempio riga Bersaglio, colonna Stomatocita, 171 cellule a bersaglio scambiate per stomatociti;
- le confusioni presenti in tutti e due i versi (Ellittocita ↔ Ovalocita, Bersaglio ↔ Stomatocita) indicano due gruppi che il modello fatica a separare; la colonna "ignota" dice quanto spesso il modello non si sbilancia.

Gli stessi numeri sono in `matrice_migrazione_test.csv`.

## 2. Efficienza totale e purezza (`2_efficienza_purezza.png`)

**Cosa mostra:** per ogni gruppo, due barre.

- **Efficienza totale** (blu): delle etichette del gruppo, quante sono state trovate dalla segmentazione **e** assegnate al gruppo giusto.
- **Purezza** (arancione): delle cellule che il modello ha assegnato a quel gruppo, quante lo erano davvero.
- Le due linee verticali sono le **medie sui 12 gruppi** (ogni gruppo pesa uguale): tratteggiata per l'efficienza totale, punteggiata per la purezza.
- I gruppi sono ordinati per efficienza, dal migliore al peggiore.

**Come si legge:** le due misure dicono cose diverse.

- **Efficienza alta e purezza bassa** (Macrocita, Microcita): il modello riconosce molte cellule del gruppo (Macrocita 91%, Microcita 71%), ma assegna al gruppo anche molte cellule di altri gruppi. Nei gruppi piccoli la purezza si abbassa facilmente: bastano pochi errori dei gruppi grandi.
- **Efficienza bassa e purezza alta** (Normale, Bersaglio): il modello perde molte cellule del gruppo, ma quando dice quel gruppo ha ragione nella maggior parte dei casi (Normale 87%, Bersaglio 72%).

L'efficienza di segmentazione non c'è perché è tra il 96% e il 100% in tutti i gruppi (media 99,1%): è in `riepilogo_test.txt`.

## 3. Motivi degli errori (`3_motivi_errore.png`)

**Cosa mostra:** per ogni gruppo, come si dividono le etichette **non** assegnate al gruppo giusto.

- **Lunghezza della barra:** la percentuale di errori del gruppo, cioè 100% − efficienza totale (scritta a destra). I gruppi sono ordinati da quello con più errori.
- **Pezzi della barra**, in percentuale delle etichette del gruppo:
  - **blu:** il gruppo sbagliato più frequente;
  - **arancione:** il secondo gruppo sbagliato più frequente (nei pezzi blu e arancione il nome del gruppo è scritto dentro, quando c'è spazio);
  - **verde acqua:** tutti gli altri gruppi sbagliati insieme;
  - **grigio:** ignota;
  - **giallo:** errori della segmentazione (non trovata o unita).

**Come si legge:** dice subito di che tipo è il problema di ogni gruppo. Una barra con un grosso pezzo blu ha **una confusione dominante** (Bersaglio → Stomatocita, Ellittocita → Ovalocita); un grosso pezzo grigio vuol dire che il modello **resta incerto** (Normale); il giallo, quasi sempre piccolo, mostra che la segmentazione pesa poco.

È la stessa informazione della matrice di migrazione, riorganizzata per rispondere alla domanda "dove sbaglia questo gruppo?". Quando un nome non ci sta nella barra, si trova nella riga corrispondente della matrice.

## 4. Descrittori responsabili delle confusioni (`4_descrittori_confusioni.png`)

**Cosa mostra:** un pannello per gruppo. Ogni pannello riguarda la **confusione più frequente** di quel gruppo (titolo: "gruppo vero → gruppo assegnato al posto", con quante cellule e che percentuale del gruppo) e mostra i **5 descrittori che hanno contato di più** in quelle assegnazioni sbagliate.

**Da dove vengono i numeri.** Il modello assegna una cellula al gruppo con il punteggio più alto. Per una cellula del gruppo A finita nel gruppo B, la differenza tra il punteggio di B e quello di A si scompone esattamente in una costante (b_B − b_A) più un pezzo per ogni descrittore: (peso del descrittore per B − peso per A) × valore standardizzato del descrittore. Confrontando con una **cellula tipica del gruppo A nel training** la costante si cancella: ogni barra è la **media**, sulle cellule A finite in B, di (peso per B − peso per A) × (valore standardizzato − valore della cellula tipica di A). In pratica dice: "rispetto a una cellula A normale, in queste cellule questo descrittore ha spinto verso B di tanto".

- **Barra arancione, verso destra:** il descrittore ha un valore che **somiglia al gruppo sbagliato** e ha spinto la cellula verso B.
- **Barra blu, verso sinistra:** il descrittore tirava verso il gruppo giusto, ma non è bastato.
- **Unità:** punti di punteggio del modello. Conta il confronto tra le barre dello stesso pannello: una barra di +3 pesa il triplo di una di +1.

**Descrittori sommati.** Alcuni descrittori sono quasi identici (correlazione di Spearman, in valore assoluto, ≥ 0,9 sulle cellule buone del training) e il modello divide il peso tra loro in modo quasi arbitrario, a volte con segni opposti. Per questo le loro barre sono sommate (l'elenco è nella nota in fondo alla figura):

- **Allungamento** = AspectRatio, Roundness, Compactness, FDm1, FDdev;
- **StdDev / Roughness**;
- **Uniformity / Entropy**.

**Come si legge, con due esempi:**

- *Ellittocita → Ovalocita:* la barra più lunga è l'Allungamento. Gli ellittociti scambiati per ovalociti sono **meno allungati** di un ellittocita tipico: hanno la forma di un ovalocita. Probabilmente alcune sono al confine anche per l'ematologo.
- *Sferocita → Normale:* la barra più lunga è CenterRatio. Questi sferociti hanno un **pallore centrale** che uno sferocita tipico non ha, quindi somigliano a cellule normali.

Con pochi casi (Macrocita, Microcita, Dacriocita: 5 cellule ciascuno; Burr cell: 8) le barre sono medie su poche cellule e vanno lette con cautela. I numeri dei pannelli sono anche in `4_descrittori_confusioni.csv`.
