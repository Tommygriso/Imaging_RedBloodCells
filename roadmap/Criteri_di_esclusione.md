# Criteri di esclusione delle cellule

Il documento ha due parti: quali cellule si scartano nel **training** e perché (fino a "Un limite che resta"), e come si contano le etichette nel **test** (le ultime due sezioni).

Per costruire il modello che riconosce i gruppi (la regressione logistica, `analisi/logistica/`) usiamo solo cellule di cui conosciamo con certezza il gruppo e il cui contorno descrive davvero quella cellula. Una cellula entra nel training (`cells_good.csv`) solo se soddisfa entrambe le condizioni; le altre si scartano per uno dei sei motivi qui sotto.

Le due condizioni rispondono a due domande diverse:

- **La classe è affidabile?** Se non sappiamo a quale gruppo appartiene la cellula, o se il gruppo non ha una forma propria, la cellula non può insegnare niente su quel gruppo.
- **I descrittori sono affidabili?** Se il contorno contiene più di una cellula, è tagliato o è sporcato da qualcos'altro, i descrittori misurano un oggetto che non è la cellula etichettata.

Una cellula scartata nel training non è un errore della pipeline: è un esempio che non useremmo per costruire il modello. Includerlo insegnerebbe al modello valori dei descrittori che quel gruppo non ha, e renderebbe i gruppi più difficili da separare.

## I motivi di scarto

### 1. Senza etichetta

La cellula non contiene nessun punto di Chula.

- **Perché si scarta:** non sappiamo che cellula sia. Chula non ha etichettato tutte le cellule di ogni immagine, quindi una cellula senza etichetta può appartenere a qualsiasi gruppo. Inoltre tra gli oggetti segmentati ci sono anche piastrine, globuli bianchi, frammenti e detriti, che non sono globuli rossi.
- **Cosa succederebbe tenendola:** non sapremmo a quale gruppo assegnarla. Metterla in un gruppo a caso, o in un gruppo "sconosciuto", mescolerebbe forme diverse.

### 2. Classe 10 (non categorizzata)

L'ematologo di Chula l'ha etichettata come "uncategorised".

- **Perché si scarta:** non è un tipo di globulo rosso ma un contenitore per tutto ciò che non rientra negli altri gruppi: soprattutto cellule sovrapposte o appoggiate, cellule piegate e forme irregolari. Non ha una forma comune, quindi non ci sono valori tipici dei descrittori che la descrivano.
- **Cosa succederebbe tenendola:** come tredicesimo gruppo coprirebbe le forme di tutti gli altri e li confonderebbe tra loro.
- **Nel test:** una cellula di classe 10 dovrebbe finire tra le "ignote", perché non somiglia abbastanza a nessun gruppo. È un controllo utile della bontà del modello.

### 3. Cellule unite

Nello stesso contorno cadono due o più etichette di Chula.

- **Perché si scarta:** la segmentazione non ha separato cellule che si toccano. Il contorno racchiude più cellule, quindi area, forma, Fourier e texture descrivono l'insieme e non nessuna delle cellule. Le etichette possono anche essere di gruppi diversi, e allora la classe della cellula non è definita.
- **Cosa succederebbe tenendola:** ogni gruppo avrebbe una coda di oggetti grandi e allungati, che falserebbe soprattutto l'area e l'aspect ratio.

### 4. Bordo dell'immagine

Il contorno tocca il bordo dell'immagine.

- **Perché si scarta:** la cellula è tagliata dall'inquadratura. Il contorno ha un tratto dritto che non appartiene alla cellula, quindi l'area è sottostimata e i descrittori di forma sono falsati: il formfactor scende, l'aspect ratio sale e i descrittori di Fourier registrano una deformazione che la cellula non ha.
- **Verifica:** la macro calcola i descrittori anche per queste cellule (`cells_discarded.csv`), così si può mostrare il confronto con le cellule buone dello stesso gruppo.

### 5. Bastoncino

Nelle immagini 1–49 il contorno tocca la maschera del bastoncino, uno sporco fisso sull'ottica del microscopio.

- **Perché si scarta:** lo sporco è scuro come le cellule e si somma a quelle su cui passa. La segmentazione lo attacca al contorno della cellula, che diventa più lungo e irregolare, e l'intensità misurata dentro la cellula è falsata.
- **Come lo riconosciamo:** lo sporco resta nello stesso punto in tutte le immagini 1–49, mentre le cellule cambiano. La mediana pixel per pixel di quelle immagini cancella le cellule e lascia solo lo sporco, da cui si ricava la maschera fissa `Macros/fiber_mask.png`. Riconoscerlo dal colore non basta, perché in quelle immagini anche le cellule sono grigio-azzurre.

### 6. Snapped

L'etichetta di Chula cadeva appena fuori da ogni contorno ed è stata assegnata all'oggetto più vicino, entro 5 pixel.

- **Perché si scarta:** l'assegnazione non è certa. Di solito l'etichetta è solo cliccata sul bordo della cellula giusta, ma sulle cellule pallide (cellule a bersaglio, ipocromiche), segmentate come anelli aperti o in pezzi, l'oggetto più vicino può essere un frammento. In quel caso i descrittori sono quelli del frammento e non della cellula.
- **Perché teniamo comunque la tolleranza:** serve a distinguere un'etichetta "snapped" da una "non trovata". Senza tolleranza queste etichette risulterebbero cellule perse dalla segmentazione, il che non è vero.

## Più motivi insieme

Una cellula può avere più problemi, per esempio essere sul bordo e toccare il bastoncino. Nei file ogni problema ha la sua colonna 0/1, e nella colonna `motivo` va il primo in quest'ordine:

1. senza etichetta
2. classe 10
3. unite
4. bordo
5. bastoncino
6. snapped

L'ordine va dal problema sulla classe a quelli sul contorno. Se non sappiamo che cellula sia, gli altri problemi contano poco; se il contorno contiene più cellule, che sia anche sul bordo è secondario. Lo snapped è ultimo perché è il dubbio più lieve.

## Cosa non scartiamo

- **Nessuna cellula si scarta per la sua forma.** Non usiamo filtri di circolarità né aperture morfologiche: eliminerebbero proprio le cellule patologiche che vogliamo studiare, come le code dei dacriociti e gli schistociti piccoli.
- **Le cellule piccole restano.** Il filtro sull'area parte da 0,15 volte l'area mediana dell'immagine, per non perdere gli schistociti.

## Un limite che resta

Due cellule unite in un solo contorno con una sola etichetta non si possono riconoscere dalle etichette, perché il contorno ne contiene una sola. Restano tra le buone o tra le senza etichetta. Sono poche, ma vanno citate come limite.

## Training e test trattano gli scarti in modo diverso

Nel training scartiamo tutto ciò che renderebbe incerti la classe o i descrittori, perché vogliamo un modello costruito su esempi puliti. Nel test invece misuriamo come si comporta la pipeline completa, quindi:

| Motivo | Training | Test |
| --- | --- | --- |
| senza etichetta | scartata | esclusa: non si può giudicare |
| classe 10 | scartata | entra nella valutazione come controllo: dovrebbe risultare "ignota" |
| unite | scartata | conta come errore della segmentazione ("unita") |
| bordo | scartata | esclusa: la cellula è tagliata dall'inquadratura, non è un errore della pipeline |
| bastoncino | scartata | esclusa: è un difetto dello strumento, non un errore della pipeline |
| snapped | scartata | contata come trovata (vedi sotto) |
| non trovata (solo etichette) | – | conta come errore della segmentazione ("non trovata") |

Così le efficienze del test tengono conto di tutti gli errori della pipeline, e non solo di quelli sulle cellule facili.

## Regole della fase di test

Questi criteri valgono **per la fase di test** e sono stati fissati il 5/12/2026, prima di applicare il modello al test. Non si cambiano dopo aver visto i risultati. Il metodo scelto è la regressione logistica (`analisi/logistica/`).

1. **Etichette snapped: contate come trovate.** Un'etichetta snapped cade 1–5 pixel fuori dal contorno, quasi sempre perché l'ematologo ha cliccato sul bordo della cellula; la segmentazione ha comunque trovato un oggetto lì. Quindi non è un errore di segmentazione: l'oggetto collegato viene classificato come le altre cellule trovate. Se l'oggetto è un frammento (succede con le cellule pallide), con ogni probabilità viene classificato male, e l'errore compare come errore di identificazione. Nel training invece le snapped si scartano per un altro motivo: lì servono descrittori sicuri per costruire il modello.
2. **Classe 10: controllo.** Le cellule di classe 10 ("uncategorised") non hanno un gruppo giusto, quindi non entrano nelle efficienze dei 12 gruppi. Si conta quante finiscono tra le ignote: più sono, meglio il modello riconosce ciò che non somiglia a nessun gruppo. Se vengono assegnate a un gruppo, contano come errori nella purezza di quel gruppo. Poiché il modello è costruito sui 12 gruppi e tende ad assegnare ogni cellula al più simile, è normale che molte vengano assegnate a qualche gruppo.
3. **Soglia per l'ignota: 0,4, uguale per tutti i gruppi.** Il modello dà a ogni cellula una probabilità per ciascun gruppo e la assegna al più probabile. Se la probabilità più alta è sotto 0,4, la cellula è ignota. La soglia è stata scelta sul training ed è salvata in `analisi/logistica/risultati_training/modello_logistico.json`.
4. **Segmentazione: quella della v2, senza la correzione delle cellule pallide.** La correzione è stata provata (ogni pezzo di anello chiuso e riempito da solo), ma migliora i risultati di circa mezzo punto: non vale la complessità in più. Le cellule pallide perse restano un limite noto, da citare nel paper.

Riassunto di come si conta ogni etichetta di Chula del test (gruppi 0–12):

| Esito | Come si conta |
| --- | --- |
| la sua cellula tocca il bordo o il bastoncino | esclusa dal conteggio |
| non cade in nessuna cellula, nemmeno entro 5 px | **non trovata** (errore di segmentazione) |
| la sua cellula contiene altre etichette | **unita** (errore di segmentazione) |
| altrimenti, snapped comprese | **trovata**: la cellula viene classificata dal modello (gruppo giusto, gruppo sbagliato o ignota) |
