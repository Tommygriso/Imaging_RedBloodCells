// =====================================================================
//  MACRO DI TRAINING - Chula-RBC-12
//  Per ogni immagine: segmenta tutte le cellule, collega le etichette di
//  Chula e calcola per ogni cellula i descrittori di dimensione, forma,
//  Fourier e texture (definizioni del corso, Lezione 15).
//
//  Pipeline (identica a quella che useremo nel test):
//   1. canale verde + correzione flat-field (f = i*r): sfondo ~ 200
//   2. soglia di Otsu, riempimento del pallore centrale (nessuna apertura:
//      cancellerebbe le code dei dacriociti)
//   3. watershed SOLO sugli ammassi (area > CLUMP_K * mediana)
//   4. oggetti con area tra AMIN_K e AMAX_K volte la mediana;
//      quelli che toccano il bordo sono marcati e non misurati
//   5. collegamento con Label/N.txt e calcolo dei descrittori
//
//  Input:  cartella immagini (es. split/train/Dataset)
//          cartella etichette (es. split/train/Label)
//  Output: cells.csv    una riga per cellula non sul bordo, con classe e descrittori
//          labels.csv   una riga per etichetta di Chula, con l'esito:
//                       found / merged / edge / not_found  (efficienza di segmentazione)
//                       e snapped = 1 se assegnata con la tolleranza di SNAP_R pixel
//          summary.csv  una riga per immagine
//          qc/N_qc.jpg  contorni: verde = con etichetta, giallo = senza etichetta,
//                       magenta = cellule unite, grigio = sul bordo (escluse);
//                       cerchio rosso = etichetta non trovata,
//                       cerchio arancione = etichetta assegnata con la tolleranza
// =====================================================================

// ---------- Parametri ----------
var ROLLING      = 50;    // raggio rolling ball (px) per stimare l'illuminazione
var MIN_OBJ      = 200;   // area minima (px) degli oggetti usati per stimare la mediana
var CLUMP_K      = 1.5;   // area > CLUMP_K * mediana -> ammasso -> watershed
var AMIN_K       = 0.15;  // area accettata da AMIN_K * mediana (0.15 tiene gli schistociti piccoli)
var AMAX_K       = 3.0;   // ... ad AMAX_K * mediana
var N_HARM       = 8;     // armoniche di Fourier: u = -N_HARM..N_HARM
var CENTER_SCALE = 0.5;   // regione centrale per CenterRatio: selezione scalata di questo fattore
var SNAP_R       = 5;     // tolleranza (px): un'etichetta fuori da ogni oggetto viene assegnata
                          // all'oggetto piu' vicino entro questa distanza (0 = nessuna tolleranza)
var SAVE_QC      = true;  // salva le immagini di controllo

var outDir = "";
var labDir = "";

inDir  = getDirectory("1/3 - Cartella con le immagini (es. split/train/Dataset)");
labDir = getDirectory("2/3 - Cartella con le etichette (es. split/train/Label)");
outDir = getDirectory("3/3 - Cartella dove salvare i risultati");
if (SAVE_QC) File.makeDirectory(outDir + "qc");

setBatchMode(true);
setOption("BlackBackground", true);
run("Conversions...", "scale");
run("Set Measurements...", "area mean standard centroid perimeter shape feret's skewness redirect=None decimal=4");
run("Colors...", "foreground=white background=black selection=yellow");
run("Options...", "iterations=1 count=1 black");
roiManager("reset");

hdr = "image,cell,class,snapped,X,Y,Area,Perimeter,EquivDiam,Feret,MinFeret," +
      "Formfactor,Roundness,AspectRatio,Convexity,Solidity,Compactness," +
      "Mean,StdDev,Skew,Roughness,Uniformity,Entropy,CenterRatio,FDdev";
for (u = 2; u <= N_HARM; u++) hdr = hdr + ",FDp" + u;
for (u = 1; u <= N_HARM; u++) hdr = hdr + ",FDm" + u;
File.saveString(hdr + "\n", outDir + "cells.csv");
File.saveString("image,x,y,class,outcome,cell,snapped\n", outDir + "labels.csv");
summaryText = "image,bg_peak_green,otsu_threshold,median_area_px,n_cells,n_cells_edge," +
              "n_labels,n_found,n_merged,n_edge,n_not_found\n";

list = getFileList(inDir);
nDone = 0;
t0 = getTime();
for (f = 0; f < list.length; f++) {
    name = list[f];
    lname = toLowerCase(name);
    if (!(endsWith(lname, ".jpg") || endsWith(lname, ".jpeg") || endsWith(lname, ".png") || endsWith(lname, ".bmp") || endsWith(lname, ".tif")))
        continue;
    base = substring(name, 0, lastIndexOf(name, "."));
    line = processImage(inDir, name, base);
    if (line != "") {
        summaryText = summaryText + line + "\n";
        nDone++;
        File.saveString(summaryText, outDir + "summary.csv");
    }
    showProgress(f + 1, list.length);
}
File.saveString(summaryText, outDir + "summary.csv");
setBatchMode(false);
print("Fatto: " + nDone + " immagini in " + d2s((getTime() - t0) / 60000, 1) + " minuti. Risultati in " + outDir);


// =====================================================================
function processImage(dir, name, base) {
    open(dir + name);
    orig = getTitle();
    if (bitDepth() != 24) { print("Saltata (non RGB): " + name); close(); return ""; }
    run("Set Scale...", "distance=0 known=0 unit=pixel");
    w = getWidth(); h = getHeight();

    // ---- 1) canale verde + flat-field ----
    run("Split Channels");
    selectImage(orig + " (red)");  close();
    selectImage(orig + " (blue)"); close();
    selectImage(orig + " (green)"); rename("green");
    getHistogram(values, counts, 256);
    peak = 0;
    for (i = 1; i < 256; i++) if (counts[i] > counts[peak]) peak = i;

    run("Duplicate...", "title=bg");
    run("Subtract Background...", "rolling=" + ROLLING + " light create");
    imageCalculator("Divide create 32-bit", "green", "bg");
    rename("flat");
    run("Multiply...", "value=200");
    setMinAndMax(0, 255);
    run("8-bit");
    selectImage("bg");    close();
    selectImage("green"); close();
    selectImage("flat");
    run("Duplicate...", "title=intens");   // copia per le misure di intensita'

    // ---- 2) segmentazione ----
    selectImage("flat");
    setAutoThreshold("Otsu");               // senza "dark": oggetti scuri su sfondo chiaro
    getThreshold(lower, upper);
    run("Convert to Mask");
    rename("mask");
    run("Fill Holes");

    run("Clear Results");
    run("Analyze Particles...", "size=" + MIN_OBJ + "-Infinity display clear");
    n = nResults;
    if (n == 0) { run("Close All"); return base + "," + peak + "," + upper + ",0,0,0,0,0,0,0,0"; }
    areas = newArray(n);
    for (i = 0; i < n; i++) areas[i] = getResult("Area", i);
    Array.sort(areas);
    amed = areas[floor(n / 2)];

    // ---- 3) watershed solo sugli ammassi ----
    roiManager("reset");
    selectImage("mask");
    run("Analyze Particles...", "size=" + d2s(CLUMP_K * amed, 0) + "-Infinity add");
    newImage("clumps", "8-bit black", w, h, 1);
    if (roiManager("count") > 0) { roiManager("deselect"); roiManager("Fill"); }
    run("Select None");
    imageCalculator("Subtract create", "mask", "clumps");
    rename("singles");
    selectImage("clumps");
    run("Watershed");
    imageCalculator("OR create", "singles", "clumps");
    rename("final");

    // ---- 4) oggetti finali (compresi quelli sul bordo, marcati) ----
    roiManager("reset");
    run("Clear Results");
    selectImage("final");
    run("Analyze Particles...", "size=" + d2s(AMIN_K * amed, 0) + "-" + d2s(AMAX_K * amed, 0) + " add");
    nAll = roiManager("count");
    isEdge = newArray(nAll);
    newImage("cellmap", "16-bit black", w, h, 1);
    for (i = 0; i < nAll; i++) {
        roiManager("select", i);
        getSelectionBounds(bx, by, bw, bh);
        if (bx <= 0 || by <= 0 || bx + bw >= w || by + bh >= h) isEdge[i] = 1;
        setColor(i + 1);
        fill();
    }
    run("Select None");

    // ---- 5a) etichette di Chula ----
    nPts = newArray(nAll);
    cls  = newArray(nAll); Array.fill(cls, -1);       // -1 = nessuna etichetta
    cellSnap = newArray(nAll);                         // 1 = etichetta assegnata con la tolleranza
    labX = newArray(0); labY = newArray(0); labC = newArray(0); labV = newArray(0); labS = newArray(0);
    labPath = labDir + base + ".txt";
    if (File.exists(labPath)) {
        lines = split(File.openAsString(labPath), "\n");
        for (j = 0; j < lines.length; j++) {
            tok = split(lines[j]);
            if (tok.length < 3) continue;
            lx = parseInt(tok[0]); ly = parseInt(tok[1]); lc = parseInt(tok[2]);
            if (isNaN(lx) || isNaN(ly) || isNaN(lc)) continue;
            v = 0;
            if (lx >= 0 && ly >= 0 && lx < w && ly < h) v = getPixel(lx, ly);
            // tolleranza: se il punto cade fuori da ogni oggetto, si prende l'oggetto
            // piu' vicino entro SNAP_R pixel (etichette cliccate sul bordo della cellula)
            snapped = 0;
            if (v == 0 && SNAP_R > 0) {
                best = SNAP_R * SNAP_R + 1;
                for (dy = -SNAP_R; dy <= SNAP_R; dy++) {
                    for (dx = -SNAP_R; dx <= SNAP_R; dx++) {
                        d2 = dx * dx + dy * dy;
                        if (d2 > SNAP_R * SNAP_R || d2 >= best) continue;
                        px = lx + dx; py = ly + dy;
                        if (px < 0 || py < 0 || px >= w || py >= h) continue;
                        pv = getPixel(px, py);
                        if (pv > 0) { best = d2; v = pv; }
                    }
                }
                if (v > 0) snapped = 1;
            }
            labX = Array.concat(labX, lx); labY = Array.concat(labY, ly);
            labC = Array.concat(labC, lc); labV = Array.concat(labV, v);
            labS = Array.concat(labS, snapped);
            if (v > 0) {
                c = v - 1;
                nPts[c] = nPts[c] + 1;
                if (nPts[c] == 1) cls[c] = lc; else cls[c] = -2;   // -2 = unite
                if (snapped == 1) cellSnap[c] = 1;
            }
        }
    } else {
        print("Etichette non trovate per " + name);
    }
    selectImage("cellmap"); close();

    nFound = 0; nMerged = 0; nEdgeL = 0; nNot = 0;
    labText = "";
    for (j = 0; j < labX.length; j++) {
        v = labV[j];
        if (v == 0)                { out = "not_found"; cellId = ""; nNot++; }
        else if (isEdge[v - 1] == 1){ out = "edge";      cellId = ""; nEdgeL++; }
        else if (nPts[v - 1] > 1)  { out = "merged";    cellId = "" + v; nMerged++; }
        else                       { out = "found";     cellId = "" + v; nFound++; }
        labText = labText + base + "," + labX[j] + "," + labY[j] + "," + labC[j] + "," + out + "," + cellId + "," + labS[j] + "\n";
    }
    if (lengthOf(labText) > 0)
        File.append(substring(labText, 0, lengthOf(labText) - 1), outDir + "labels.csv");

    // ---- 5b) descrittori, solo per le cellule non sul bordo ----
    selectImage("intens");
    cellText = "";
    nCells = 0; nEdgeC = 0;
    for (i = 0; i < nAll; i++) {
        if (isEdge[i] == 1) { nEdgeC++; continue; }
        nCells++;
        roiManager("select", i);
        area  = getValue("Area");
        per   = getValue("Perim.");
        feret = getValue("Feret");
        minF  = getValue("MinFeret");
        circ  = getValue("Circ.");
        sol   = getValue("Solidity");
        mean  = getValue("Mean");
        sd    = getValue("StdDev");
        skew  = getValue("Skew");
        cx    = getValue("X");
        cy    = getValue("Y");

        // texture dall'istogramma dei livelli di grigio dentro la cellula (corso, Lezione 15)
        getHistogram(hv, hc, 256);
        tot = 0; for (k = 0; k < 256; k++) tot += hc[k];
        m = 0;   for (k = 0; k < 256; k++) m += k * hc[k] / tot;
        varz = 0; unif = 0; ent = 0;
        for (k = 0; k < 256; k++) {
            p = hc[k] / tot;
            varz += (k - m) * (k - m) * p;
            unif += p * p;
            if (p > 0) ent -= p * log(p) / log(2);
        }
        rough = 1 - 1 / (1 + varz / (255 * 255));   // varianza normalizzata a [0,1]

        // convexity: perimetro dell'involucro convesso / perimetro
        run("Convex Hull");
        cper = getValue("Perim.");

        // CenterRatio: intensita' media della regione centrale / intensita' media della cellula
        roiManager("select", i);
        run("Scale... ", "x=" + CENTER_SCALE + " y=" + CENTER_SCALE + " centered");
        cmean = getValue("Mean");

        // descrittori di Fourier del contorno ricampionato a passo ~1 px
        roiManager("select", i);
        run("Interpolate", "interval=1 adjust");
        getSelectionCoordinates(xs, ys);
        fd = fourierDescriptors(xs, ys, N_HARM);

        eqd = sqrt(4 * area / PI);
        row = base + "," + (i + 1) + "," + cls[i] + "," + cellSnap[i] + "," + d2s(cx, 2) + "," + d2s(cy, 2) + "," +
              area + "," + d2s(per, 3) + "," + d2s(eqd, 3) + "," + d2s(feret, 3) + "," + d2s(minF, 3) + "," +
              d2s(circ, 4) + "," +                              // Formfactor = 4*pi*A/P^2
              d2s(4 * area / (PI * feret * feret), 4) + "," +   // Roundness = 4A/(pi*Dmax^2)
              d2s(feret / minF, 4) + "," +                      // Aspect ratio = Dmax/Dmin
              d2s(cper / per, 4) + "," +                        // Convexity = Pconv/P
              d2s(sol, 4) + "," +                               // Solidity = A/Aconv
              d2s(eqd / feret, 4) + "," +                       // Compactness = sqrt(4A/pi)/Dmax
              d2s(mean, 3) + "," + d2s(sd, 3) + "," + d2s(skew, 4) + "," +
              d2s(rough, 5) + "," + d2s(unif, 5) + "," + d2s(ent, 4) + "," +
              d2s(cmean / mean, 4);
        for (q = 0; q < fd.length; q++) row = row + "," + d2s(fd[q], 5);
        cellText = cellText + row + "\n";
    }
    run("Select None");
    if (lengthOf(cellText) > 0)
        File.append(substring(cellText, 0, lengthOf(cellText) - 1), outDir + "cells.csv");

    // ---- immagine di controllo ----
    if (SAVE_QC) {
        open(dir + name);
        run("Set Scale...", "distance=0 known=0 unit=pixel");
        if (nAll > 0) {
            roiManager("deselect");
            roiManager("Set Line Width", 1);
            for (i = 0; i < nAll; i++) {
                roiManager("select", i);
                col = "yellow";
                if (cls[i] >= 0)  col = "green";
                if (cls[i] == -2) col = "magenta";
                if (isEdge[i] == 1) col = "gray";
                roiManager("Set Color", col);
            }
            roiManager("deselect");
            run("Select None");
            run("From ROI Manager");
        }
        for (j = 0; j < labX.length; j++) {
            if (labV[j] == 0) {
                makeOval(labX[j] - 8, labY[j] - 8, 16, 16);
                Overlay.addSelection("red", 2);
            } else if (labS[j] == 1) {
                makeOval(labX[j] - 6, labY[j] - 6, 12, 12);
                Overlay.addSelection("orange", 2);
            }
        }
        run("Select None");
        if (Overlay.size > 0) run("Flatten");
        saveAs("Jpeg", outDir + "qc" + File.separator + base + "_qc.jpg");
    }

    run("Close All");
    return base + "," + peak + "," + upper + "," + d2s(amed, 0) + "," + nCells + "," + nEdgeC + "," +
           labX.length + "," + nFound + "," + nMerged + "," + nEdgeL + "," + nNot;
}

// ---------------------------------------------------------------------
//  Descrittori di Fourier del contorno s(k) = x(k) + i y(k), k = 0..K-1
//  a(u) = sum_k s(k) exp(-j 2 pi u k / K), u = -M..M, u != 0
//  - a(0) escluso        -> invarianza alla traslazione
//  - moduli |a(u)|       -> invarianza a rotazione e punto di partenza
//  - diviso per |a(1)|   -> invarianza alla scala
//  - se |a(-1)| > |a(1)| il contorno e' percorso al contrario: si scambiano u e -u
//  Restituisce [FDdev, |a(2)|..|a(M)|, |a(-1)|..|a(-M)|], normalizzati.
//  FDdev = radice della somma dei quadrati di tutti i |a(u)|/|a(1)| con u != 0, 1
//          (0 per un cerchio perfetto).
// ---------------------------------------------------------------------
function fourierDescriptors(xs, ys, M) {
    K = xs.length;
    mag = newArray(2 * M + 1);
    for (u = -M; u <= M; u++) {
        if (u == 0) continue;
        sr = 0; si = 0;
        for (k = 0; k < K; k++) {
            ang = -2 * PI * u * k / K;
            cs = cos(ang); sn = sin(ang);
            sr += xs[k] * cs - ys[k] * sn;
            si += xs[k] * sn + ys[k] * cs;
        }
        mag[u + M] = sqrt(sr * sr + si * si);
    }
    if (mag[M - 1] > mag[M + 1]) {
        for (u = 1; u <= M; u++) { tmp = mag[M + u]; mag[M + u] = mag[M - u]; mag[M - u] = tmp; }
    }
    a1 = mag[M + 1];
    out = newArray(1 + (M - 1) + M);
    dev = 0;
    p = 1;
    for (u = 2; u <= M; u++) { v = mag[M + u] / a1; out[p] = v; p++; dev += v * v; }
    for (u = 1; u <= M; u++) { v = mag[M - u] / a1; out[p] = v; p++; dev += v * v; }
    out[0] = sqrt(dev);
    return out;
}
