// =====================================================================
//  STEP 7 - Descrittori: come si misurano forma e intensita' di una cellula
//  (macro principale, sezione "5d) descrittori")
//
//  Calcola i descrittori di tutte le cellule esattamente come la macro principale e, per
//  alcune cellule buone di esempio (una per classe presente nell'immagine), disegna gli
//  elementi geometrici da cui vengono:
//    verde     = contorno della cellula           -> Area, Perimeter, Formfactor, Roundness
//    arancione = diametro di Feret (Dmax)         -> Roundness, AspectRatio, Compactness
//    giallo    = involucro convesso               -> Convexity, Solidity
//    magenta   = regione centrale (contorno x0,5) -> CenterRatio
//    azzurro   = contorno ricostruito con le prime 8 armoniche di Fourier -> FDp, FDm, FDdev
//  Le intensita' (Mean, StdDev, Skew, Roughness, Uniformity, Entropy) si misurano dentro il
//  contorno verde, sull'immagine corretta dello step 1.
//  Salva in step_7/output, per ogni immagine:
//    <n>_step7_examples.png               i riquadri delle cellule di esempio, ingranditi 4 volte
//    <n>_step7_cell<id>_<class>.png   ogni riquadro da solo
//    <n>_step7_descriptors.csv          i descrittori di tutte le cellule (come cells_all.csv)
//    <n>_step7_info.txt                 i valori delle cellule di esempio, con le formule
// =====================================================================

// ---------------------------------------------------------------------
//  Parametri: uguali a macros/rbc_pipeline.ijm (non cambiarli qui da soli)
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

var ZOOM = 4;          // ingrandimento dei riquadri
var LATO = 90;         // lato del riquadro (px dell'immagine originale)
var MAX_ESEMPI = 6;

out = inizia("step_7");
imgs = elencoImmagini();
nomi = newArray("X", "Y", "Area", "Perimeter", "EquivDiam", "Feret", "MinFeret", "Formfactor", "Roundness",
                "AspectRatio", "Convexity", "Solidity", "Compactness", "Mean", "StdDev", "Skew", "Roughness",
                "Uniformity", "Entropy", "CenterRatio", "FDdev");
for (u = 2; u <= N_HARM; u++) nomi = Array.concat(nomi, "FDp" + u);
for (u = 1; u <= N_HARM; u++) nomi = Array.concat(nomi, "FDm" + u);

for (f = 0; f < imgs.length; f++) {
    base = nomeBase(imgs[f]);
    orig = apri(imgs[f], "orig");
    pipeline(orig, base, 6);
    infoInizio(7, "Descrittori di forma e intensita'", base);

    // descrittori di tutte le cellule
    csv = "cella,classe,motivo";
    for (k = 0; k < nomi.length; k++) csv = csv + "," + nomi[k];
    csv = csv + "\n";
    tutti = newArray(0);
    for (i = 0; i < NALL; i++) {
        d = descrittori(i);
        tutti = Array.concat(tutti, d);
        riga = "" + (i + 1) + "," + CLS[i] + "," + MOT[CELLMOT[i]];
        for (k = 0; k < d.length; k++) riga = riga + "," + d2s(d[k], 6);
        csv = csv + riga + "\n";
    }
    File.saveString(csv, out + base + "_step7_descriptors.csv");
    nd = nomi.length;

    // cellule di esempio: la prima cellula buona di ogni classe presente
    esempi = newArray(0);
    for (c = 0; c <= 12; c++) {
        if (esempi.length >= MAX_ESEMPI) break;
        for (i = 0; i < NALL; i++) if (CELLMOT[i] == 0 && CLS[i] == c) { esempi = Array.concat(esempi, i); i = NALL; }
    }

    apri(imgs[f], "vis");
    run("Scale...", "x=" + ZOOM + " y=" + ZOOM + " interpolation=Bilinear average create title=big");
    bw = getWidth(); bh = getHeight();
    L = LATO * ZOOM;
    for (e = 0; e < esempi.length; e++) {
        i = esempi[e];
        selectImage("big"); Overlay.remove;
        // involucro convesso
        selectImage("intens"); roiManager("select", i); run("Convex Hull"); getSelectionCoordinates(hx, hy);
        disegna("big", "polygon", hx, hy, "#ffeb3b", 3);
        // regione centrale
        selectImage("intens"); roiManager("select", i);
        run("Scale... ", "x=" + CENTER_SCALE + " y=" + CENTER_SCALE + " centered"); getSelectionCoordinates(xs, ys);
        disegna("big", "polygon", xs, ys, "#ff40ff", 3);
        // ricostruzione di Fourier
        selectImage("intens"); roiManager("select", i); run("Interpolate", "interval=1 adjust");
        getSelectionCoordinates(xs, ys);
        r = fourierRicostruzione(xs, ys, N_HARM);
        K = xs.length;
        disegna("big", "polygon", Array.slice(r, 0, K), Array.slice(r, K, 2 * K), "#00e5ff", 2);
        // diametro di Feret: i due vertici piu' lontani dell'involucro convesso
        dmax = 0; ia = 0; ib = 0;
        for (a = 0; a < hx.length; a++) for (b = a + 1; b < hx.length; b++) {
            dd = (hx[a] - hx[b]) * (hx[a] - hx[b]) + (hy[a] - hy[b]) * (hy[a] - hy[b]);
            if (dd > dmax) { dmax = dd; ia = a; ib = b; }
        }
        disegna("big", "line", newArray(hx[ia], hx[ib]), newArray(hy[ia], hy[ib]), "#ff9100", 3);
        // contorno, per ultimo cosi' resta sopra agli altri
        selectImage("intens"); roiManager("select", i); getSelectionCoordinates(xs, ys);
        disegna("big", "polygon", xs, ys, "#00e676", 2);
        selectImage("intens"); run("Select None");

        // riquadro centrato sulla cellula, sempre dentro l'immagine
        cx = tutti[i * nd + 0] * ZOOM; cy = tutti[i * nd + 1] * ZOOM;
        x0 = round(cx - L / 2); y0 = round(cy - L / 2);
        if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
        if (x0 + L > bw) x0 = bw - L; if (y0 + L > bh) y0 = bh - L;
        selectImage("big");
        run("Flatten"); rename("piatta");
        makeRectangle(x0, y0, L, L);
        run("Duplicate...", "title=riquadro_" + e);
        selectImage("piatta"); close();
        selectImage("riquadro_" + e);
        nomeClasse = CLASS_NAMES[CLS[i]];
        setFont("SansSerif", 20, "bold antialiased"); setColor("white");
        drawString("cella " + (i + 1) + " - " + nomeClasse, 8, 28, "black");
        CLASS_FILE = newArray("Normal", "Macrocyte", "Microcyte", "Spherocyte", "Target_cell",
                              "Stomatocyte", "Ovalocyte", "Teardrop", "Burr_cell", "Schistocyte",
                              "Uncategorised", "Hypochromia", "Elliptocyte");
        saveAs("PNG", out + base + "_step7_cell" + (i + 1) + "_" + CLASS_FILE[CLS[i]] + ".png");
        rename("riquadro_" + e);

        // valori della cellula
        infoTesto("Cella " + (i + 1) + " - classe " + CLS[i] + " (" + nomeClasse + ")");
        for (k = 2; k < nd; k++) {
            if (k == 4 || k == 21) continue;
            if (k > 21) { if (k == 22 || k == 28) info("  " + nomi[k], d2s(tutti[i * nd + k], 4), ""); continue; }
            info("  " + nomi[k], d2s(tutti[i * nd + k], 4), "");
        }
        infoTesto("");
    }

    // tutti i riquadri affiancati, con la legenda dei colori
    if (esempi.length > 0) {
        if (esempi.length == 1) { selectImage("riquadro_0"); run("Duplicate...", "title=montaggio"); }
        else {
            run("Images to Stack", "name=pila title=riquadro_ use");
            run("Make Montage...", "columns=" + esempi.length + " rows=1 scale=1 border=6");
            rename("montaggio");
        }
        selectImage("montaggio");
        mw = getWidth(); mh = getHeight();
        run("Canvas Size...", "width=" + mw + " height=" + (mh + 44) + " position=Top-Center");
        setColor(255, 255, 255); fillRect(0, mh, mw, 44);
        setFont("SansSerif", 20, "antialiased");
        voci = newArray("contorno", "diametro di Feret", "involucro convesso", "regione centrale", "Fourier, 8 armoniche");
        colori = newArray("#00a152", "#e65100", "#c8a600", "#c000c0", "#0097a7");
        xx = 12;
        for (v = 0; v < voci.length; v++) {
            setColor(colori[v]); fillRect(xx, mh + 14, 26, 16); xx += 34;
            setColor(40, 40, 40); drawString(voci[v], xx, mh + 32); xx += getStringWidth(voci[v]) + 26;
        }
        saveAs("PNG", out + base + "_step7_examples.png");
    }

    infoTesto("Formule (A = area, P = perimetro, Dmax / Dmin = diametro di Feret massimo / minimo):");
    infoTesto("  Formfactor = 4 pi A / P^2;  Roundness = 4 A / (pi Dmax^2);  AspectRatio = Dmax / Dmin;");
    infoTesto("  Compactness = sqrt(4 A / pi) / Dmax;  Convexity = P involucro convesso / P;  Solidity = A / A involucro convesso;");
    infoTesto("  CenterRatio = intensita' media della regione centrale / intensita' media della cellula;");
    infoTesto("  Roughness = 1 - 1 / (1 + varianza / 255^2);  Uniformity = somma p^2;  Entropy = - somma p log2 p (p = istogramma normalizzato);");
    infoTesto("  FDp u / FDm u = |a(u)| / |a(1)| e |a(-u)| / |a(1)| (trasformata di Fourier del contorno x + iy);  FDdev = radice della somma dei loro quadrati.");
    infoTesto("Tutti i valori di tutte le cellule sono in " + base + "_step7_descriptors.csv.");
    infoSalva(out + base + "_step7_info.txt");
    run("Close All");
    roiManager("reset");
}
fine(7, imgs.length, out);

// disegna una forma (coordinate dell'immagine originale) sull'immagine ingrandita
function disegna(target, tipo, xs, ys, colore, spessore) {
    selectImage(target);
    n = xs.length;
    sx = newArray(n); sy = newArray(n);
    for (k = 0; k < n; k++) { sx[k] = xs[k] * ZOOM; sy[k] = ys[k] * ZOOM; }
    makeSelection(tipo, sx, sy);
    Overlay.addSelection(colore, spessore);
    run("Select None");
}

// contorno ricostruito con le armoniche da -M a M (u = 0 da' la posizione)
function fourierRicostruzione(xs, ys, M) {
    K = xs.length;
    ar = newArray(2 * M + 1); ai = newArray(2 * M + 1);
    for (u = -M; u <= M; u++) {
        sr = 0; si = 0;
        for (k = 0; k < K; k++) {
            ang = -2 * PI * u * k / K;
            cs = cos(ang); sn = sin(ang);
            sr += xs[k] * cs - ys[k] * sn;
            si += xs[k] * sn + ys[k] * cs;
        }
        ar[u + M] = sr; ai[u + M] = si;
    }
    rx = newArray(K); ry = newArray(K);
    for (k = 0; k < K; k++) {
        x = 0; y = 0;
        for (u = -M; u <= M; u++) {
            ang = 2 * PI * u * k / K;
            cs = cos(ang); sn = sin(ang);
            x += ar[u + M] * cs - ai[u + M] * sn;
            y += ar[u + M] * sn + ai[u + M] * cs;
        }
        rx[k] = x / K; ry[k] = y / K;
    }
    return Array.concat(rx, ry);
}

// =====================================================================
//  FUNZIONI COMUNI
//  Questo blocco e' identico in tutti gli step. Le parti di elaborazione
//  (preelabora, segmenta, ammassi, oggetti, bordoBastoncino, etichette,
//  motivi, descrittori) sono copiate da macros/rbc_pipeline.ijm, nello
//  stesso ordine: se si cambia la macro principale vanno aggiornate qui,
//  in tutti gli step. verify.py controlla che i risultati coincidano.
// =====================================================================

// ---- avvio: cartelle e impostazioni globali (come nella macro principale) ----
function inizia(cartellaStep) {
    requires("1.53");
    ROOT = cartellaPassaggi();
    FIBER_PATH = ROOT + ".." + File.separator + "macros" + File.separator + "fiber_mask.png";
    if (!File.exists(FIBER_PATH)) {
        print("Attenzione: macros/fiber_mask.png non trovata accanto a macro_steps: niente controllo del bastoncino.");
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

// cartella macro_steps: dall'argomento (run_all.ijm), altrimenti da dove sta la macro
function cartellaPassaggi() {
    d = getArgument();
    if (d == "" || !File.isDirectory(d)) {
        d = "";
        mp = getInfo("macro.filepath");
        if (mp != "" && mp != "null") d = File.getParent(File.getParent(mp));
    }
    if (d == "" || !File.isDirectory(d + File.separator + "images"))
        d = getDirectory("Scegli la cartella macro_steps");
    if (!endsWith(d, File.separator)) d = d + File.separator;
    return d;
}

function elencoImmagini() {
    l = getFileList(ROOT + "images");
    out = newArray(0);
    for (i = 0; i < l.length; i++) if (endsWith(toLowerCase(l[i]), ".jpg")) out = Array.concat(out, l[i]);
    return out;
}

function nomeBase(name) { return substring(name, 0, lastIndexOf(name, ".")); }

// apre l'immagine originale (RGB) e la rinomina
function apri(name, titolo) {
    open(ROOT + "images" + File.separator + name);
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
    labPath = ROOT + "images" + File.separator + base + ".txt";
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
