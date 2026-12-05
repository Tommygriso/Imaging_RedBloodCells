// =====================================================================
//  STEP 1 - Pre-elaborazione: canale verde e correzione flat-field
//  (macro principale, sezione "1) canale verde + flat-field")
//
//  Per ogni immagine in passaggi_macro/immagini salva in step_1/output:
//    <n>_step1a_canale_verde.png    il canale verde, usato per tutta la segmentazione
//    <n>_step1b_sfondo_stimato.png  lo sfondo stimato con il rolling ball (raggio 50 px)
//    <n>_step1b_sfondo_stimato_contrasto.png  lo stesso, con il contrasto allargato per vedere
//                                   le variazioni di illuminazione (valori in step1_info)
//    <n>_step1c_flat_field.png      verde / sfondo x 200: illuminazione uniforme, sfondo a ~200
//    <n>_step1d_istogrammi.png      istogramma prima e dopo la correzione
//    <n>_step1_istogrammi.csv       i conteggi dei due istogrammi, per rifare il grafico
//    <n>_step1_info.txt             i valori numerici del passo
//  Si lancia senza scegliere niente: Plugins > Macros > Run... e selezionare questo file.
// =====================================================================

// ---------------------------------------------------------------------
//  Parametri: uguali a Macros/rbc_training.ijm (non cambiarli qui da soli)
// ---------------------------------------------------------------------
var ROLLING      = 50;    // raggio del rolling ball per lo sfondo (px)
var MIN_OBJ      = 200;   // area minima (px) per il calcolo della mediana
var CLUMP_K      = 1.5;   // ammasso = oggetto piu' grande di CLUMP_K * mediana
var AMIN_K       = 0.15;  // oggetti tenuti: da AMIN_K * mediana ...
var AMAX_K       = 3.0;   // ... ad AMAX_K * mediana
var SNAP_R       = 5;     // tolleranza (px) per le etichette appena fuori dal contorno
var CENTER_SCALE = 0.5;   // regione centrale per CenterRatio
var N_HARM       = 8;     // armoniche dei descrittori di Fourier
var FIBER_FIRST  = 1;     // immagini con il bastoncino: da FIBER_FIRST ...
var FIBER_LAST   = 49;    // ... a FIBER_LAST

// stato condiviso tra le funzioni comuni
var ROOT = "";  var FIBER_PATH = "";  var INFO = "";
var W = 0;  var H = 0;  var PEAK = 0;  var OTSU = 0;  var AMED = 0;  var NOBJ = 0;
var NCLUMP = 0;  var NALL = 0;  var FIBER_IMG = 0;
var IS_EDGE;  var ON_FIBER;  var NPTS;  var CLS;  var CELLSNAP;  var FLAGS;  var CELLMOT;
var LABX;  var LABY;  var LABC;  var LABV;  var LABS;
var MOT;  var QC_COL;  var CLASS_NAMES;

out = inizia("step_1");
imgs = elencoImmagini();
for (f = 0; f < imgs.length; f++) {
    base = nomeBase(imgs[f]);
    orig = apri(imgs[f], "orig");
    preelabora(orig);
    infoInizio(1, "Pre-elaborazione: canale verde e correzione flat-field", base);

    // canale verde
    selectImage("green"); getStatistics(a, gMean, gMin, gMax, gSd);
    cG = istogramma("green");
    salva("green", out + base + "_step1a_canale_verde.png");

    // sfondo stimato
    selectImage("bg"); getStatistics(a, bMean, bMin, bMax, bSd);
    cB = istogramma("bg");
    bP2 = percentile(cB, 2); bP98 = percentile(cB, 98);
    salva("bg", out + base + "_step1b_sfondo_stimato.png");
    selectImage("bg"); run("Duplicate...", "title=bg_contrasto");
    setMinAndMax(bP2, bP98); run("Apply LUT");    // stesso sfondo, contrasto allargato tra il 2 e il 98 percentile
    saveAs("PNG", out + base + "_step1b_sfondo_stimato_contrasto.png"); close();

    // flat-field
    selectImage("flat"); getStatistics(a, fMean, fMin, fMax, fSd);
    cF = istogramma("flat");
    pF = piccoIstogramma(cF);
    salva("flat", out + base + "_step1c_flat_field.png");

    // istogrammi prima e dopo
    x = Array.getSequence(256);
    ymax = 0;
    for (i = 0; i < 256; i++) { if (cG[i] > ymax) ymax = cG[i]; if (cF[i] > ymax) ymax = cF[i]; }
    Plot.create("istogrammi", "livello di grigio", "numero di pixel");
    Plot.setFrameSize(640, 320);
    Plot.setLimits(0, 255, 0, ymax * 1.08);
    Plot.setColor("#2e7d32"); Plot.setLineWidth(2); Plot.add("line", x, cG);
    Plot.setColor("#1565c0"); Plot.setLineWidth(2); Plot.add("line", x, cF);
    Plot.setColor("#9e9e9e"); Plot.setLineWidth(1);
    Plot.drawLine(PEAK, 0, PEAK, ymax * 1.08);
    Plot.drawLine(pF, 0, pF, ymax * 1.08);
    Plot.setLegend("canale verde (picco dello sfondo " + PEAK + ")\tdopo il flat-field (picco dello sfondo " + pF + ")", "top-left");
    Plot.show();
    saveAs("PNG", out + base + "_step1d_istogrammi.png");
    close();
    csv = "livello,canale_verde,flat_field\n";
    for (i = 0; i < 256; i++) csv = csv + "" + i + "," + cG[i] + "," + cF[i] + "\n";
    File.saveString(csv, out + base + "_step1_istogrammi.csv");

    info("rolling_ball_raggio_px", ROLLING, "raggio della sfera che stima lo sfondo");
    info("verde_picco", PEAK, "livello piu' frequente del canale verde = sfondo; nella macro e' bg_peak_green");
    info("verde_min", gMin, "");
    info("verde_max", gMax, "");
    info("verde_media", d2s(gMean, 2), "");
    info("sfondo_min", bMin, "sfondo stimato: zona piu' scura");
    info("sfondo_max", bMax, "sfondo stimato: zona piu' chiara");
    info("sfondo_media", d2s(bMean, 2), "");
    info("sfondo_percentile_2", bP2, "");
    info("sfondo_percentile_98", bP98, "");
    info("sfondo_variazione", pct(bP98 - bP2, bMean), "(98 - 2 percentile) / media: quanto e' disuniforme l'illuminazione, senza i pixel estremi (es. bastoncino)");
    info("flat_formula", "verde / sfondo x 200", "poi convertita a 8 bit su 0-255");
    info("flat_picco", pF, "dopo la correzione lo sfondo sta intorno a 200 in tutta l'immagine");
    info("flat_min", fMin, "");
    info("flat_max", fMax, "");
    info("flat_media", d2s(fMean, 2), "");
    infoTesto("\nLa macro tiene anche una copia dell'immagine corretta (intens) per le misure di intensita' dei descrittori: e' identica a step1c.");
    infoSalva(out + base + "_step1_info.txt");
    run("Close All");
}
fine(1, imgs.length, out);

// livello sotto cui sta la percentuale q dei pixel
function percentile(c, q) {
    tot = 0; for (i = 0; i < 256; i++) tot += c[i];
    acc = 0;
    for (i = 0; i < 256; i++) { acc += c[i]; if (acc >= tot * q / 100) return i; }
    return 255;
}

// =====================================================================
//  FUNZIONI COMUNI
//  Questo blocco e' identico in tutti gli step. Le parti di elaborazione
//  (preelabora, segmenta, ammassi, oggetti, bordoBastoncino, etichette,
//  motivi, descrittori) sono copiate da Macros/rbc_training.ijm, nello
//  stesso ordine: se si cambia la macro principale vanno aggiornate qui,
//  in tutti gli step. verifica.py controlla che i risultati coincidano.
// =====================================================================

// ---- avvio: cartelle e impostazioni globali (come nella macro principale) ----
function inizia(cartellaStep) {
    requires("1.53");
    ROOT = cartellaPassaggi();
    FIBER_PATH = ROOT + ".." + File.separator + "Macros" + File.separator + "fiber_mask.png";
    if (!File.exists(FIBER_PATH)) {
        print("Attenzione: Macros/fiber_mask.png non trovata accanto a passaggi_macro: niente controllo del bastoncino.");
        FIBER_PATH = "";
    }
    MOT    = newArray("buona", "senza_etichetta", "classe_10", "unite", "bordo", "bastoncino", "snapped");
    QC_COL = newArray("green", "yellow", "white", "magenta", "blue", "cyan", "orange");
    CLASS_NAMES = newArray("Normale", "Macrocita", "Microcita", "Sferocita", "Bersaglio",
                           "Stomatocita", "Ovalocita", "Dacriocita", "Burr cell", "Schistocita",
                           "Non categorizzata", "Ipocromia", "Ellittocita");
    run("Close All");
    setBatchMode(true);
    setOption("BlackBackground", true);
    run("Conversions...", "scale");
    run("Set Measurements...", "area mean standard min centroid perimeter shape feret's skewness redirect=None decimal=4");
    run("Colors...", "foreground=white background=black selection=yellow");
    run("Options...", "iterations=1 count=1 black");
    roiManager("reset");
    run("Clear Results");
    out = ROOT + cartellaStep + File.separator + "output" + File.separator;
    File.makeDirectory(out);
    return out;
}

// cartella passaggi_macro: dall'argomento (esegui_tutti.ijm), altrimenti da dove sta la macro
function cartellaPassaggi() {
    d = getArgument();
    if (d == "" || !File.isDirectory(d)) {
        d = "";
        mp = getInfo("macro.filepath");
        if (mp != "" && mp != "null") d = File.getParent(File.getParent(mp));
    }
    if (d == "" || !File.isDirectory(d + File.separator + "immagini"))
        d = getDirectory("Scegli la cartella passaggi_macro");
    if (!endsWith(d, File.separator)) d = d + File.separator;
    return d;
}

function elencoImmagini() {
    l = getFileList(ROOT + "immagini");
    out = newArray(0);
    for (i = 0; i < l.length; i++) if (endsWith(toLowerCase(l[i]), ".jpg")) out = Array.concat(out, l[i]);
    return out;
}

function nomeBase(name) { return substring(name, 0, lastIndexOf(name, ".")); }

// apre l'immagine originale (RGB) e la rinomina
function apri(name, titolo) {
    open(ROOT + "immagini" + File.separator + name);
    rename(titolo);
    run("Set Scale...", "distance=0 known=0 unit=pixel");
    W = getWidth(); H = getHeight();
    return titolo;
}

function fine(nStep, nImg, out) {
    run("Close All");
    roiManager("reset");
    setBatchMode(false);
    print("Step " + nStep + ": " + nImg + " immagini, risultati in " + out);
}

// ---- 1) canale verde + flat-field (restano aperte: green, bg, flat) ----
function preelabora(orig) {
    selectImage(orig);
    run("Split Channels");
    selectImage(orig + " (red)");  close();
    selectImage(orig + " (blue)"); close();
    selectImage(orig + " (green)"); rename("green");
    getHistogram(values, counts, 256);
    PEAK = 0;
    for (i = 1; i < 256; i++) if (counts[i] > counts[PEAK]) PEAK = i;
    run("Duplicate...", "title=bg");
    run("Subtract Background...", "rolling=" + ROLLING + " light create");
    imageCalculator("Divide create 32-bit", "green", "bg");
    rename("flat");
    run("Multiply...", "value=200");
    setMinAndMax(0, 255);
    run("8-bit");
}

// ---- 2) soglia di Otsu + Fill Holes (restano: intens, otsu, mask) ----
function segmenta() {
    selectImage("flat");
    run("Duplicate...", "title=intens");     // copia per le misure di intensita'
    selectImage("flat");
    setAutoThreshold("Otsu");                 // senza "dark": oggetti scuri su sfondo chiaro
    getThreshold(lower, upper);
    OTSU = upper;
    run("Convert to Mask");
    rename("otsu");
    run("Duplicate...", "title=mask");
    run("Fill Holes");
    run("Clear Results");
    run("Analyze Particles...", "size=" + MIN_OBJ + "-Infinity display clear");
    NOBJ = nResults;
    AMED = 0;
    if (NOBJ > 0) {
        areas = newArray(NOBJ);
        for (i = 0; i < NOBJ; i++) areas[i] = getResult("Area", i);
        Array.sort(areas);
        AMED = areas[floor(NOBJ / 2)];
    }
}

// ---- 3) watershed solo sugli ammassi (restano: clumps_prima, clumps, singles, final) ----
function ammassi() {
    roiManager("reset");
    selectImage("mask");
    run("Analyze Particles...", "size=" + d2s(CLUMP_K * AMED, 0) + "-Infinity add");
    NCLUMP = roiManager("count");
    newImage("clumps", "8-bit black", W, H, 1);
    if (roiManager("count") > 0) { roiManager("deselect"); roiManager("Fill"); }
    run("Select None");
    imageCalculator("Subtract create", "mask", "clumps");
    rename("singles");
    selectImage("clumps");
    run("Duplicate...", "title=clumps_prima");
    selectImage("clumps");
    run("Watershed");
    imageCalculator("OR create", "singles", "clumps");
    rename("final");
}

// ---- 4) oggetti finali, bordo e mappa delle cellule (resta: cellmap) ----
function oggetti() {
    roiManager("reset");
    run("Clear Results");
    selectImage("final");
    run("Analyze Particles...", "size=" + d2s(AMIN_K * AMED, 0) + "-" + d2s(AMAX_K * AMED, 0) + " add");
    NALL = roiManager("count");
    IS_EDGE = newArray(NALL);
    newImage("cellmap", "16-bit black", W, H, 1);
    for (i = 0; i < NALL; i++) {
        roiManager("select", i);
        getSelectionBounds(bx, by, bw, bh);
        if (bx <= 0 || by <= 0 || bx + bw >= W || by + bh >= H) IS_EDGE[i] = 1;
        setColor(i + 1);
        fill();
    }
    run("Select None");
}

// ---- 4b) bastoncino: cellule che toccano la maschera (solo immagini FIBER_FIRST..FIBER_LAST) ----
function bastoncino(base) {
    ON_FIBER = newArray(NALL);
    FIBER_IMG = 0;
    num = parseInt(base);
    if (!isNaN(num) && num >= FIBER_FIRST && num <= FIBER_LAST && FIBER_PATH != "") {
        open(FIBER_PATH);
        rename("fmask");
        if (getWidth() == W && getHeight() == H) {
            FIBER_IMG = 1;
            for (i = 0; i < NALL; i++) {
                roiManager("select", i);
                getStatistics(sa, smean, smin, smax);
                if (smax > 0) ON_FIBER[i] = 1;
            }
            run("Select None");
        }
        selectImage("fmask"); close();
    }
    selectImage("cellmap");
}

// ---- 5a) etichette di Chula (chiude cellmap) ----
function etichette(base) {
    NPTS = newArray(NALL);
    CLS  = newArray(NALL); Array.fill(CLS, -1);      // -1 = nessuna etichetta, -2 = unite
    CELLSNAP = newArray(NALL);
    LABX = newArray(0); LABY = newArray(0); LABC = newArray(0); LABV = newArray(0); LABS = newArray(0);
    selectImage("cellmap");
    labPath = ROOT + "immagini" + File.separator + base + ".txt";
    if (File.exists(labPath)) {
        lines = split(File.openAsString(labPath), "\n");
        for (j = 0; j < lines.length; j++) {
            tok = split(lines[j]);
            if (tok.length < 3) continue;
            lx = parseInt(tok[0]); ly = parseInt(tok[1]); lc = parseInt(tok[2]);
            if (isNaN(lx) || isNaN(ly) || isNaN(lc)) continue;
            v = 0;
            if (lx >= 0 && ly >= 0 && lx < W && ly < H) v = getPixel(lx, ly);
            snapped = 0;
            if (v == 0 && SNAP_R > 0) {
                best = SNAP_R * SNAP_R + 1;
                for (dy = -SNAP_R; dy <= SNAP_R; dy++) {
                    for (dx = -SNAP_R; dx <= SNAP_R; dx++) {
                        d2 = dx * dx + dy * dy;
                        if (d2 > SNAP_R * SNAP_R || d2 >= best) continue;
                        px = lx + dx; py = ly + dy;
                        if (px < 0 || py < 0 || px >= W || py >= H) continue;
                        pv = getPixel(px, py);
                        if (pv > 0) { best = d2; v = pv; }
                    }
                }
                if (v > 0) snapped = 1;
            }
            LABX = Array.concat(LABX, lx); LABY = Array.concat(LABY, ly);
            LABC = Array.concat(LABC, lc); LABV = Array.concat(LABV, v);
            LABS = Array.concat(LABS, snapped);
            if (v > 0) {
                c = v - 1;
                NPTS[c] = NPTS[c] + 1;
                if (NPTS[c] == 1) CLS[c] = lc; else CLS[c] = -2;
                if (snapped == 1) CELLSNAP[c] = 1;
            }
        }
    } else {
        print("Etichette non trovate: " + labPath);
    }
    selectImage("cellmap"); close();
}

// ---- 5b) motivo di scarto: il primo nell'ordine di MOT ----
function motivi() {
    FLAGS = newArray(NALL * 7);
    CELLMOT = newArray(NALL);
    for (i = 0; i < NALL; i++) {
        if (CLS[i] == -1)      FLAGS[i * 7 + 1] = 1;
        if (CLS[i] == 10)      FLAGS[i * 7 + 2] = 1;
        if (CLS[i] == -2)      FLAGS[i * 7 + 3] = 1;
        if (IS_EDGE[i] == 1)   FLAGS[i * 7 + 4] = 1;
        if (ON_FIBER[i] == 1)  FLAGS[i * 7 + 5] = 1;
        if (CELLSNAP[i] == 1)  FLAGS[i * 7 + 6] = 1;
        m = 0;
        for (k = 6; k >= 1; k--) if (FLAGS[i * 7 + k] == 1) m = k;
        CELLMOT[i] = m;
    }
}

// esito di un'etichetta, come in labels.csv
function esitoEtichetta(j) {
    v = LABV[j];
    if (v == 0) return "not_found";
    if (IS_EDGE[v - 1] == 1) return "edge";
    if (NPTS[v - 1] > 1) return "merged";
    return "found";
}

// tutta la pipeline fino al punto richiesto (1 = flat-field ... 6 = motivi)
function pipeline(orig, base, finoA) {
    preelabora(orig);
    if (finoA >= 2) segmenta();
    if (finoA >= 3) ammassi();
    if (finoA >= 4) { oggetti(); bastoncino(base); }
    if (finoA >= 5) etichette(base);
    if (finoA >= 6) motivi();
}

// ---- 5d) descrittori della cellula i, misurati su "intens" (come nella macro principale) ----
//  restituisce: X, Y, Area, Perimeter, EquivDiam, Feret, MinFeret, Formfactor, Roundness,
//  AspectRatio, Convexity, Solidity, Compactness, Mean, StdDev, Skew, Roughness, Uniformity,
//  Entropy, CenterRatio, FDdev, FDp2..FDp8, FDm1..FDm8
function descrittori(i) {
    selectImage("intens");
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
    getHistogram(hv, hc, 256);
    tot = 0; for (k = 0; k < 256; k++) tot += hc[k];
    mm = 0;  for (k = 0; k < 256; k++) mm += k * hc[k] / tot;
    varz = 0; unif = 0; ent = 0;
    for (k = 0; k < 256; k++) {
        p = hc[k] / tot;
        varz += (k - mm) * (k - mm) * p;
        unif += p * p;
        if (p > 0) ent -= p * log(p) / log(2);
    }
    rough = 1 - 1 / (1 + varz / (255 * 255));
    run("Convex Hull");
    cper = getValue("Perim.");
    roiManager("select", i);
    run("Scale... ", "x=" + CENTER_SCALE + " y=" + CENTER_SCALE + " centered");
    cmean = getValue("Mean");
    roiManager("select", i);
    run("Interpolate", "interval=1 adjust");
    getSelectionCoordinates(xs, ys);
    fd = fourierDescriptors(xs, ys, N_HARM);
    run("Select None");
    eqd = sqrt(4 * area / PI);
    d = newArray(cx, cy, area, per, eqd, feret, minF, circ,
                 4 * area / (PI * feret * feret), feret / minF, cper / per, sol, eqd / feret,
                 mean, sd, skew, rough, unif, ent, cmean / mean);
    return Array.concat(d, fd);
}

// Descrittori di Fourier (copiata dalla macro principale): [FDdev, |a(2)|..|a(M)|, |a(-1)|..|a(-M)|] / |a(1)|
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

// ---- strumenti per le immagini di documentazione ----

// salva una copia della finestra come PNG, senza rinominare l'originale
function salva(titolo, file) {
    selectImage(titolo);
    run("Select None");
    run("Duplicate...", "title=tmp_salva");
    saveAs("PNG", file);
    close();
}

// contorni delle ROI (colore per ROI), senza numeri
function contorni(target, colori, spessore) {
    selectImage(target);
    for (i = 0; i < NALL; i++) {
        roiManager("select", i);
        Overlay.addSelection(colori[i], spessore);
    }
    run("Select None");
    Overlay.drawLabels(false);
}

// disegna in overlay i pixel bianchi di una maschera binaria (contorno o riempimento)
function sovrapponiMaschera(maschera, target, colore, spessore, riempimento) {
    selectImage(maschera);
    setThreshold(128, 255);
    run("Create Selection");
    resetThreshold();
    if (selectionType() != -1) {
        Roi.copy();
        selectImage(target);
        Roi.paste();
        if (riempimento != "") Overlay.addSelection("", 0, riempimento);
        else Overlay.addSelection(colore, spessore);
        run("Select None");
    }
    selectImage(maschera);
    run("Select None");
}

// contorno della maschera del bastoncino, se l'immagine e' tra quelle con il bastoncino
function contornoBastoncino(target) {
    if (FIBER_IMG == 1) {
        open(FIBER_PATH);
        rename("fmask_vis");
        sovrapponiMaschera("fmask_vis", target, "cyan", 1, "");
        selectImage("fmask_vis"); close();
    }
}

// cerchi sulle etichette: rosse = non trovate, arancioni = snapped (come nelle immagini qc)
function cerchiEtichette(target, ancheDirette) {
    selectImage(target);
    for (j = 0; j < LABX.length; j++) {
        if (LABV[j] == 0) {
            makeOval(LABX[j] - 8, LABY[j] - 8, 16, 16);
            Overlay.addSelection("red", 2);
        } else if (LABS[j] == 1) {
            makeOval(LABX[j] - 6, LABY[j] - 6, 12, 12);
            Overlay.addSelection("orange", 2);
        } else if (ancheDirette) {
            makeOval(LABX[j] - 2, LABY[j] - 2, 5, 5);
            Overlay.addSelection("", 0, "cyan");
        }
    }
    run("Select None");
}

// appiattisce l'overlay su una copia RGB e la salva
function salvaConOverlay(target, file) {
    selectImage(target);
    Overlay.drawLabels(false);
    run("Flatten");
    saveAs("PNG", file);
    close();
}

// istogramma (conteggi) di una finestra 8-bit
function istogramma(titolo) {
    selectImage(titolo);
    run("Select None");
    getHistogram(v, c, 256);
    return c;
}

function piccoIstogramma(c) {
    p = 0;
    for (i = 1; i < 256; i++) if (c[i] > c[p]) p = i;
    return p;
}

// numero di pixel bianchi di una maschera binaria
function pixelBianchi(titolo) {
    c = istogramma(titolo);
    return c[255];
}

// numero di oggetti in una maschera binaria, con area nell'intervallo dato (non tocca il ROI Manager)
function contaOggetti(titolo, amin, amax) {
    selectImage(titolo);
    run("Select None");
    run("Clear Results");
    run("Analyze Particles...", "size=" + amin + "-" + amax + " display clear");
    n = nResults;
    run("Clear Results");
    return n;
}

// righe del file info: "chiave = valore   (spiegazione)"
function infoInizio(nStep, titolo, base) {
    INFO = "STEP " + nStep + " - " + titolo + "\nImmagine: " + base + ".jpg (" + W + " x " + H + " pixel)\n" +
           "Ogni riga: chiave = valore   (spiegazione)\n\n";
}
function info(chiave, valore, spiegazione) {
    s = chiave + " = " + valore;
    if (spiegazione != "") s = s + "   (" + spiegazione + ")";
    INFO = INFO + s + "\n";
}
function infoTesto(t) { INFO = INFO + t + "\n"; }
function infoSalva(file) { File.saveString(INFO, file); }

function pct(a, b) { if (b == 0) return "0%"; return d2s(100 * a / b, 1) + "%"; }
