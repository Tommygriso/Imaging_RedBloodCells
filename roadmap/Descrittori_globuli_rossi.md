# Descrittori di forma e texture per la classificazione dei globuli rossi (Chula-RBC-12)

2 dicembre 2026 (rivisto il 5 dicembre)

Questo documento raccoglie le **ipotesi di partenza**: quali descrittori calcolare e cosa ci si aspetta per ogni classe. Il modello vero (regressione logistica) è stato costruito sui dati del training: i descrittori che pesano di più per ogni gruppo sono in `analisi/logistica/risultati_training/descrittori_per_gruppo.txt`, riassunti in `analisi/README.md`.

## Premessa: perché combinare dimensione, forma e texture

I descrittori di contorno da soli non bastano: oltre ai normociti, anche macrociti, microciti, sferociti, cellule a bersaglio e ipocromia hanno un contorno quasi circolare. Per separare tutte le classi si combinano tre famiglie di informazioni, misurate sul canale verde dopo la correzione flat-field (sfondo ≈ 200):

1. **Dimensione**: area in pixel e diametro equivalente. Tutte le immagini sono acquisite a 1000x con lo stesso microscopio, quindi l'area in pixel è confrontabile tra immagini. Nel modello si usa l'area in pixel; in questo documento i valori attesi sono espressi rispetto ad A_norm, l'area mediana delle cellule normali del training, un valore unico per tutto il dataset.
2. **Forma del contorno**: formfactor, roundness, compactness, aspect ratio, solidity, convexity e descrittori di Fourier.
3. **Intensità e texture interna**: mean, deviazione standard, uniformity, entropy, skew, roughness e CenterRatio (intensità della regione centrale rispetto a tutta la cellula). Il pallore centrale è una regione interna più chiara; il bordo è più scuro dove lo spessore di emoglobina è maggiore.

## Mappa dei descrittori per classe

Si usano tutte le classi del dataset tranne la 10 (non categorizzate), che per definizione non ha una forma tipica.

| Classe | Caratteristica visiva | Descrittori di forma e Fourier | Descrittori di intensità e texture |
| --- | --- | --- | --- |
| 0 Normale | Disco rotondo con pallore centrale equilibrato | Formfactor, roundness e compactness alti; AR ≈ 1; solidity e convexity alte; armoniche di Fourier oltre a(1) basse | Area e intensità vicine ai valori di riferimento; mean, deviazione standard ed entropy intermedie |
| 1 Macrocita, 2 Microcita | Più grande o più piccola del normocita | Area in pixel (o Area / A_norm) e diametro equivalente; forma ancora regolare. I descrittori di Fourier, normalizzati per la scala, non vedono la dimensione | Mean e uniformity simili al normocita |
| 3 Sferocita | Più compatto, pallore centrale ridotto o assente | Formfactor, compactness e solidity molto alti; AR ≈ 1; area spesso ridotta | Mean più scura; deviazione standard interna bassa |
| 4 Cellula a bersaglio, 11 Ipocromia | Struttura interna (anello o pallore ampio) con contorno quasi tondo | Contorno quasi circolare: i descrittori di contorno da soli non bastano | Decisivi mean, deviazione standard, uniformity, entropy, skew e CenterRatio |
| 5 Stomatocita | Fessura centrale allungata "a bocca" | Solidity e convexity possono calare se la fessura intacca la maschera | Forte variazione interna: deviazione standard, entropy e skew alte |
| 6 Ovalocita | Ovale, senza punta | AR > 1, roundness bassa; nei descrittori di Fourier pesa l'ellitticità, cioè \|a(−1)\|/\|a(1)\|, mentre le armoniche di asimmetria restano basse | Texture simile al normocita |
| 12 Ellittocita | Ellisse più allungata e regolare dell'ovalocita | AR molto alto, roundness molto bassa; \|a(−1)\|/\|a(1)\| molto alto; solidity alta | Texture simile al normocita; il pallore centrale può essere poco visibile |
| 7 Dacriocita | Corpo arrotondato con coda asimmetrica "a lacrima" | AR alto, solidity e convexity leggermente ridotte dalla coda; armoniche di Fourier 2–5 e FDdev alti (asimmetria) | Testa densa, coda più chiara. La coda non va arrotondata o tagliata in segmentazione (niente apertura) |
| 8 Burr cell | Contorno frastagliato con piccole punte | Convexity bassa (perimetro reale molto maggiore del perimetro convesso), formfactor ridotto; armoniche di Fourier alte (4–8) | Texture interna simile al normocita: la differenza sta nel contorno |
| 9 Schistocita | Frammento irregolare e asimmetrico | Area piccola; solidity, convexity e roundness basse o irregolari; spettro di Fourier irregolare | Intensità variabile a seconda del frammento |

## Come distinguere le cellule più simili

### Microciti e sferociti

Entrambi sembrano "piccoli e tondi"; si distinguono per dimensione e per l'aspetto interno.

- **Microcita**: area nettamente inferiore ad A_norm; conserva il pallore centrale del disco biconcavo.
- **Sferocita**: forma più compatta, pallore centrale ridotto o assente; interno più uniforme, senza il contrasto "anello scuro + centro chiaro".
- **Descrittori migliori**: area, roundness e formfactor; deviazione standard, entropy e uniformity interne; CenterRatio. A parità di area, il microcita ha il centro più chiaro dell'anello, lo sferocita è omogeneo.

### Macrociti, ipocromia e cellule a bersaglio

Il contorno è quasi circolare in tutti e tre i casi, quindi servono area e statistiche dell'intensità.

- **Macrocita**: area nettamente maggiore di A_norm, forma regolare (solidity e roundness alte).
- **Ipocromia**: meno emoglobina, quindi cellula più chiara (mean più alta) con pallore centrale allargato e poco contrasto con il bordo.
- **Cellula a bersaglio**: struttura concentrica, cioè centro scuro, anello chiaro e bordo scuro. I livelli di grigio interni sono bimodali e più variabili che nell'ipocromia.
- **Descrittori migliori**:
    - macrocita: area, solidity e convexity;
    - ipocromia: mean, uniformity e skew;
    - cellula a bersaglio: deviazione standard, entropy, roughness e CenterRatio (centro più scuro del pallore che lo circonda).

## Pacchetto di feature e uso dei descrittori di Fourier

Per ogni cellula la macro calcola due blocchi di feature:

- **Geometrico e spettrale**: area in pixel, diametro equivalente, formfactor, roundness, compactness, aspect ratio, solidity, convexity e descrittori di Fourier normalizzati (\|a(u)\|/\|a(1)\| per u da 2 a 8 e da −1 a −8, più FDdev).
- **Fotometrico e di texture** (canale verde dentro la maschera della cellula): mean, deviazione standard, uniformity, entropy, skew, roughness e rapporto tra intensità centrale e intensità media della cellula.

### Dove i descrittori di Fourier sono utili

Descrivono le deformazioni del contorno indipendentemente da posizione, rotazione, punto di partenza e scala.

- **Dacriociti**: la coda rompe la simmetria e alza le armoniche 2–5, purché la segmentazione non la tagli.
- **Ovalociti ed ellittociti**: separano un allungamento regolare, misurato da \|a(−1)\|/\|a(1)\|, da una forma asimmetrica a lacrima.
- **Burr cell**: il contorno frastagliato sposta energia verso le armoniche alte.
- **Schistociti**: i frammenti irregolari hanno spettri lontani da cerchio ed ellisse.
- **Normali**: confermano che il contorno sia regolare.

### Dove non bastano

- **Normali, macrociti e microciti**: la normalizzazione per la scala cancella la dimensione, quindi serve l'area.
- **Cellule a bersaglio, ipocromia e sferociti**: il contorno è quasi circolare; la differenza sta nell'intensità interna.

**Scelta fatta**: un unico vettore di 30 descrittori (area, forma classica, Fourier, intensità e texture; esclusi Perimeter, EquivDiam, Feret e MinFeret, che ripetono l'area), usato dalla regressione logistica (`analisi/logistica/METODO.md`).

## Valori attesi per classe

Questi intervalli sono **ipotesi a priori**, non misure, e non sono stati usati come regole: il modello è stato costruito direttamente sui dati del training. L'area è espressa come Area / A_norm, con A_norm = area mediana delle cellule normali del training (un unico valore per tutto il dataset). I valori di mean si riferiscono al canale verde dopo il flat-field (sfondo ≈ 200).

### Dimensione e forma

| Classe | Area / A_norm | Formfactor | Roundness | AR | Solidity | Fourier |
| --- | --- | --- | --- | --- | --- | --- |
| Normale | 0,8–1,2 | 0,85–0,95 | 0,85–0,98 | 1,0–1,15 | 0,95–0,99 | FDdev minimo, domina a(1) |
| Macrocita | > 1,3–1,5 | 0,80–0,95 | 0,80–0,95 | 1,0–1,2 | 0,93–0,98 | Basse, come il normale |
| Microcita | < 0,7 | 0,80–0,95 | 0,80–0,95 | 1,0–1,2 | 0,93–0,98 | Basse, come il normale |
| Sferocita | 0,6–0,9 | 0,90–0,98 | 0,90–0,98 | 1,0–1,1 | 0,96–0,99 | Molto basse |
| Bersaglio, ipocromia | 0,9–1,3 | 0,80–0,95 | 0,80–0,95 | 1,0–1,2 | 0,94–0,98 | Basse |
| Stomatocita | 0,8–1,2 | 0,70–0,90 | 0,75–0,92 | 1,05–1,3 | 0,85–0,96 | Medio-basse |
| Ovalocita | 0,9–1,3 | 0,65–0,85 | 0,45–0,70 | 1,4–2,2 | 0,94–0,98 | \|a(−1)\|/\|a(1)\| alto, armoniche superiori basse |
| Ellittocita | 0,9–1,3 | 0,55–0,80 | 0,30–0,55 | 1,8–3,0 | 0,95–0,98 | \|a(−1)\|/\|a(1)\| molto alto |
| Dacriocita | 0,8–1,3 | 0,50–0,78 | 0,45–0,72 | 1,4–2,2 | 0,86–0,94 | Armoniche 2–5 e FDdev alti |
| Burr cell | 0,8–1,2 | 0,35–0,70 | 0,70–0,95 | 1,1–1,4 | 0,65–0,88 | Armoniche 4–8 e FDdev molto alti |
| Schistocita | < 0,6–0,7 | 0,35–0,70 | 0,35–0,80 | > 1,5 | 0,65–0,88 | Spettro irregolare, FDdev alto |

### Intensità e texture

| Classe | Mean | Deviazione standard interna | Entropy / uniformity |
| --- | --- | --- | --- |
| Normale | Intermedia (≈ 130–160) | Media (pallore centrale presente) | Intermedie |
| Macrocita, microcita | Simile al normale | Media | Intermedie |
| Sferocita | Bassa (< 130), niente pallore | Bassa (interno uniforme) | Entropy più bassa, uniformity più alta |
| Cellula a bersaglio | Intermedia | Alta (centro scuro, anello chiaro, bordo scuro) | Entropy alta |
| Ipocromia | Alta (> 155–175) | Media o bassa (cellula slavata) | Uniformity alta |
| Stomatocita | Intermedia o alta (fessura chiara) | Alta (salto tra fessura e bordo) | Entropy alta |
| Ovalocita, ellittocita | Simile al normale | Media | Intermedie |
| Dacriocita | Intermedia (testa densa, coda più chiara) | Media | Intermedie |
| Burr cell | Intermedia | Media | Intermedie |
| Schistocita | Scura o variabile | Bassa o media | Variabili |

## Correzioni rispetto alla versione precedente

- **Area**: non più normalizzata sulla mediana di ogni immagine, ma in pixel o rispetto ad A_norm, unico per il dataset. L'ingrandimento è costante (1000x), mentre la mediana di un'immagine dipende dal tipo di cellule che contiene: nelle immagini di macrociti è circa 1640 px, in quelle di cellule normali circa 1180 px. I vetrini sono raccolti per tipo, quindi normalizzando per immagine un macrocita in un'immagine di macrociti risulterebbe "normale".
- **Ellittociti (classe 12)**: aggiunti; mancavano.
- **Non categorizzate (classe 10)**: escluse, perché non hanno una forma tipica.
- **Ovalociti nei descrittori di Fourier**: l'ellitticità corrisponde a \|a(−1)\|/\|a(1)\|, non a una generica "2ª armonica".
- **Burr cell**: la differenza sta nel contorno (convexity bassa, armoniche alte), non nella texture interna. La roughness è una misura dei livelli di grigio, non del contorno.
- **Valori numerici**: presentati come ipotesi da verificare sul training, non come risultati.
