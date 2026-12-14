// =====================================================================
//  STEP 5 - Matching with the Chula labels
//  (main macro, section "5a) Chula labels")
//
//  Each label (x, y, class) goes to the cell its point falls in; if it falls just
//  outside, to the nearest cell within 5 pixels ("snapped" label).
//  Saves in step_5/output, for each image:
//    <n>_step5_label_matching.png
//        outlines: green = cell with 1 label, yellow = unlabeled,
//                  magenta = with 2 or more labels (merged cells)
//        points:   cyan = label inside the cell, orange circle = snapped,
//                  red circle = label not found
//    <n>_step5_labels.csv   one row per label, with the cell and the outcome (as labels.csv)
//    <n>_step5_info.txt
// =====================================================================

// ---------------------------------------------------------------------
//  Parameters: same as macros/rbc_pipeline.ijm (do not change them here alone)
// ---------------------------------------------------------------------
var ROLLING      = 50;    // rolling-ball radius for the background (px)
var MIN_OBJ      = 200;   // minimum area (px) for the median computation
var CLUMP_K      = 1.5;   // clump = object larger than CLUMP_K * median
var AMIN_K       = 0.15;  // objects kept: from AMIN_K * median ...
var AMAX_K       = 3.0;   // ... to AMAX_K * median
var SNAP_R       = 5;     // tolerance (px) for labels just outside the outline
var CENTER_SCALE = 0.5;   // central region for CenterRatio
var N_HARM       = 8;     // harmonics of the Fourier descriptors
var FIBER_FIRST  = 1;     // images with the fiber: from FIBER_FIRST ...
var FIBER_LAST   = 49;    // ... to FIBER_LAST

// state shared by the common functions
var ROOT = "";  var FIBER_PATH = "";  var INFO = "";
var W = 0;  var H = 0;  var PEAK = 0;  var OTSU = 0;  var AMED = 0;  var NOBJ = 0;
var NCLUMP = 0;  var NALL = 0;  var FIBER_IMG = 0;
var IS_EDGE;  var ON_FIBER;  var NPTS;  var CLS;  var CELLSNAP;  var FLAGS;  var CELLREASON;
var LABX;  var LABY;  var LABC;  var LABV;  var LABS;
var REASON;  var QC_COL;  var CLASS_NAMES;

out = setup("step_5");
imgs = listImages();
for (f = 0; f < imgs.length; f++) {
    base = baseName(imgs[f]);
    orig = openImage(imgs[f], "orig");
    pipeline(orig, base, 5);
    infoStart(5, "Matching with the Chula labels", base);

    col = newArray(NALL);
    n0 = 0; n1 = 0; n2 = 0;
    for (i = 0; i < NALL; i++) {
        if (NPTS[i] == 0)      { col[i] = "yellow";  n0++; }
        else if (NPTS[i] == 1) { col[i] = "green";   n1++; }
        else                   { col[i] = "magenta"; n2++; }
    }
    openImage(imgs[f], "vis");
    drawContours("vis", col, 1);
    drawLabelCircles("vis", true);
    saveWithOverlay("vis", out + base + "_step5_label_matching.png");

    csv = "x,y,class,cell,snapped,outcome\n";
    nIn = 0; nSnap = 0; nNot = 0;
    nOutcome = newArray(4);   // found, edge, merged, not_found
    perClass = newArray(13);
    for (j = 0; j < LABX.length; j++) {
        e = labelOutcome(j);
        if (e == "found") nOutcome[0] = nOutcome[0] + 1;
        if (e == "edge") nOutcome[1] = nOutcome[1] + 1;
        if (e == "merged") nOutcome[2] = nOutcome[2] + 1;
        if (e == "not_found") nOutcome[3] = nOutcome[3] + 1;
        if (LABV[j] == 0) nNot++; else if (LABS[j] == 1) nSnap++; else nIn++;
        if (LABC[j] >= 0 && LABC[j] <= 12) perClass[LABC[j]] = perClass[LABC[j]] + 1;
        cell = ""; if (LABV[j] > 0) cell = "" + LABV[j];
        csv = csv + "" + LABX[j] + "," + LABY[j] + "," + LABC[j] + "," + cell + "," + LABS[j] + "," + e + "\n";
    }
    File.saveString(csv, out + base + "_step5_labels.csv");

    info("labels", LABX.length, "points in the file " + base + ".txt");
    info("labels_inside_a_cell", nIn, "cyan dot");
    info("labels_snapped", nSnap, "orange circle: outside the outline, within " + SNAP_R + " px of a cell");
    info("labels_not_found", nNot, "red circle: no cell within " + SNAP_R + " px");
    info("cells", NALL, "");
    info("cells_with_1_label", n1, "green outline");
    info("cells_unlabeled", n0, "yellow outline: they cannot be judged");
    info("cells_with_several_labels", n2, "magenta outline: cells merged by the segmentation");
    infoText("\nOutcome of the labels (as the outcome column of labels.csv):");
    info("found", nOutcome[0], "in a cell with a single label, not on the edge");
    info("edge", nOutcome[1], "in a cell touching the edge");
    info("merged", nOutcome[2], "in a cell with other labels, not on the edge");
    info("not_found", nOutcome[3], "");
    infoText("\nLabels per class:");
    for (c = 0; c <= 12; c++) if (perClass[c] > 0) info("class_" + c, perClass[c], CLASS_NAMES[c]);
    infoSave(out + base + "_step5_info.txt");
    run("Close All");
    roiManager("reset");
}
finish(5, imgs.length, out);

// =====================================================================
//  SHARED FUNCTIONS
//  This block is identical in all the steps. The processing parts
//  (preprocess, segment, splitClumps, findObjects, checkFiber, matchLabels,
//  discardReasons, descriptors) are copied from macros/rbc_pipeline.ijm, in the
//  same order: if the main macro changes they must be updated here,
//  in every step. verify.py checks that the results match.
// =====================================================================

// ---- start: folders and global settings (as in the main macro) ----
function setup(stepFolder) {
    requires("1.53");
    ROOT = stepsFolder();
    FIBER_PATH = ROOT + ".." + File.separator + "macros" + File.separator + "fiber_mask.png";
    if (!File.exists(FIBER_PATH)) {
        print("Warning: macros/fiber_mask.png not found next to macro_steps: no fiber check.");
        FIBER_PATH = "";
    }
    REASON = newArray("good", "unlabeled", "class_10", "merged", "edge", "fiber", "snapped");
    QC_COL = newArray("green", "yellow", "white", "magenta", "blue", "cyan", "orange");
    CLASS_NAMES = newArray("Normal", "Macrocyte", "Microcyte", "Spherocyte", "Target cell",
                           "Stomatocyte", "Ovalocyte", "Teardrop", "Burr cell", "Schistocyte",
                           "Uncategorised", "Hypochromia", "Elliptocyte");
    run("Close All");
    setBatchMode(true);
    setOption("BlackBackground", true);
    run("Conversions...", "scale");
    run("Set Measurements...", "area mean standard min centroid perimeter shape feret's skewness redirect=None decimal=4");
    run("Colors...", "foreground=white background=black selection=yellow");
    run("Options...", "iterations=1 count=1 black");
    roiManager("reset");
    run("Clear Results");
    out = ROOT + stepFolder + File.separator + "output" + File.separator;
    File.makeDirectory(out);
    return out;
}

// macro_steps folder: from the argument (run_all.ijm), otherwise from where the macro is
function stepsFolder() {
    d = getArgument();
    if (d == "" || !File.isDirectory(d)) {
        d = "";
        mp = getInfo("macro.filepath");
        if (mp != "" && mp != "null") d = File.getParent(File.getParent(mp));
    }
    if (d == "" || !File.isDirectory(d + File.separator + "images"))
        d = getDirectory("Choose the macro_steps folder");
    if (!endsWith(d, File.separator)) d = d + File.separator;
    return d;
}

function listImages() {
    l = getFileList(ROOT + "images");
    out = newArray(0);
    for (i = 0; i < l.length; i++) if (endsWith(toLowerCase(l[i]), ".jpg")) out = Array.concat(out, l[i]);
    return out;
}

function baseName(name) { return substring(name, 0, lastIndexOf(name, ".")); }

// opens the original (RGB) image and renames it
function openImage(name, title) {
    open(ROOT + "images" + File.separator + name);
    rename(title);
    run("Set Scale...", "distance=0 known=0 unit=pixel");
    W = getWidth(); H = getHeight();
    return title;
}

function finish(nStep, nImg, out) {
    run("Close All");
    roiManager("reset");
    setBatchMode(false);
    print("Step " + nStep + ": " + nImg + " images, results in " + out);
}

// ---- 1) green channel + flat-field (left open: green, bg, flat) ----
function preprocess(orig) {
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

// ---- 2) Otsu threshold + Fill Holes (left open: intens, otsu, mask) ----
function segment() {
    selectImage("flat");
    run("Duplicate...", "title=intens");     // copy for the intensity measurements
    selectImage("flat");
    setAutoThreshold("Otsu");                 // without "dark": dark objects on a light background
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

// ---- 3) watershed on the clumps only (left open: clumps_before, clumps, singles, final) ----
function splitClumps() {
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
    run("Duplicate...", "title=clumps_before");
    selectImage("clumps");
    run("Watershed");
    imageCalculator("OR create", "singles", "clumps");
    rename("final");
}

// ---- 4) final objects, edge and cell map (left open: cellmap) ----
function findObjects() {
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

// ---- 4b) fiber: cells touching the mask (only images FIBER_FIRST..FIBER_LAST) ----
function checkFiber(base) {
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

// ---- 5a) Chula labels (closes cellmap) ----
function matchLabels(base) {
    NPTS = newArray(NALL);
    CLS  = newArray(NALL); Array.fill(CLS, -1);      // -1 = no label, -2 = merged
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
        print("Labels not found: " + labPath);
    }
    selectImage("cellmap"); close();
}

// ---- 5b) discard reason: the first one in the order of REASON ----
function discardReasons() {
    FLAGS = newArray(NALL * 7);
    CELLREASON = newArray(NALL);
    for (i = 0; i < NALL; i++) {
        if (CLS[i] == -1)      FLAGS[i * 7 + 1] = 1;
        if (CLS[i] == 10)      FLAGS[i * 7 + 2] = 1;
        if (CLS[i] == -2)      FLAGS[i * 7 + 3] = 1;
        if (IS_EDGE[i] == 1)   FLAGS[i * 7 + 4] = 1;
        if (ON_FIBER[i] == 1)  FLAGS[i * 7 + 5] = 1;
        if (CELLSNAP[i] == 1)  FLAGS[i * 7 + 6] = 1;
        m = 0;
        for (k = 6; k >= 1; k--) if (FLAGS[i * 7 + k] == 1) m = k;
        CELLREASON[i] = m;
    }
}

// outcome of a label, as in labels.csv
function labelOutcome(j) {
    v = LABV[j];
    if (v == 0) return "not_found";
    if (IS_EDGE[v - 1] == 1) return "edge";
    if (NPTS[v - 1] > 1) return "merged";
    return "found";
}

// the whole pipeline up to the requested point (1 = flat-field ... 6 = discard reasons)
function pipeline(orig, base, upTo) {
    preprocess(orig);
    if (upTo >= 2) segment();
    if (upTo >= 3) splitClumps();
    if (upTo >= 4) { findObjects(); checkFiber(base); }
    if (upTo >= 5) matchLabels(base);
    if (upTo >= 6) discardReasons();
}

// ---- 5d) descriptors of cell i, measured on "intens" (as in the main macro) ----
//  returns: X, Y, Area, Perimeter, EquivDiam, Feret, MinFeret, Formfactor, Roundness,
//  AspectRatio, Convexity, Solidity, Compactness, Mean, StdDev, Skew, Roughness, Uniformity,
//  Entropy, CenterRatio, FDdev, FDp2..FDp8, FDm1..FDm8
function descriptors(i) {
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

// Fourier descriptors (copied from the main macro): [FDdev, |a(2)|..|a(M)|, |a(-1)|..|a(-M)|] / |a(1)|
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

// ---- tools for the documentation images ----

// saves a copy of the window as PNG, without renaming the original
function saveCopy(title, file) {
    selectImage(title);
    run("Select None");
    run("Duplicate...", "title=tmp_copy");
    saveAs("PNG", file);
    close();
}

// outlines of the ROIs (one colour per ROI), without numbers
function drawContours(target, colors, lineWidth) {
    selectImage(target);
    for (i = 0; i < NALL; i++) {
        roiManager("select", i);
        Overlay.addSelection(colors[i], lineWidth);
    }
    run("Select None");
    Overlay.drawLabels(false);
}

// draws the white pixels of a binary mask as an overlay (outline or fill)
function overlayMask(maskTitle, target, color, lineWidth, fillColor) {
    selectImage(maskTitle);
    setThreshold(128, 255);
    run("Create Selection");
    resetThreshold();
    if (selectionType() != -1) {
        Roi.copy();
        selectImage(target);
        Roi.paste();
        if (fillColor != "") Overlay.addSelection("", 0, fillColor);
        else Overlay.addSelection(color, lineWidth);
        run("Select None");
    }
    selectImage(maskTitle);
    run("Select None");
}

// outline of the fiber mask, if the image is one of those with the fiber
function drawFiberOutline(target) {
    if (FIBER_IMG == 1) {
        open(FIBER_PATH);
        rename("fmask_vis");
        overlayMask("fmask_vis", target, "cyan", 1, "");
        selectImage("fmask_vis"); close();
    }
}

// circles on the labels: red = not found, orange = snapped (as in the qc images)
function drawLabelCircles(target, alsoInside) {
    selectImage(target);
    for (j = 0; j < LABX.length; j++) {
        if (LABV[j] == 0) {
            makeOval(LABX[j] - 8, LABY[j] - 8, 16, 16);
            Overlay.addSelection("red", 2);
        } else if (LABS[j] == 1) {
            makeOval(LABX[j] - 6, LABY[j] - 6, 12, 12);
            Overlay.addSelection("orange", 2);
        } else if (alsoInside) {
            makeOval(LABX[j] - 2, LABY[j] - 2, 5, 5);
            Overlay.addSelection("", 0, "cyan");
        }
    }
    run("Select None");
}

// flattens the overlay onto an RGB copy and saves it
function saveWithOverlay(target, file) {
    selectImage(target);
    Overlay.drawLabels(false);
    run("Flatten");
    saveAs("PNG", file);
    close();
}

// histogram (counts) of an 8-bit window
function histogram(title) {
    selectImage(title);
    run("Select None");
    getHistogram(v, c, 256);
    return c;
}

function histogramPeak(c) {
    p = 0;
    for (i = 1; i < 256; i++) if (c[i] > c[p]) p = i;
    return p;
}

// number of white pixels of a binary mask
function whitePixels(title) {
    c = histogram(title);
    return c[255];
}

// number of objects in a binary mask, with area in the given range (does not touch the ROI Manager)
function countObjects(title, amin, amax) {
    selectImage(title);
    run("Select None");
    run("Clear Results");
    run("Analyze Particles...", "size=" + amin + "-" + amax + " display clear");
    n = nResults;
    run("Clear Results");
    return n;
}

// lines of the info file: "key = value   (explanation)"
function infoStart(nStep, title, base) {
    INFO = "STEP " + nStep + " - " + title + "\nImage: " + base + ".jpg (" + W + " x " + H + " pixels)\n" +
           "Each line: key = value   (explanation)\n\n";
}
function info(key, value, note) {
    s = key + " = " + value;
    if (note != "") s = s + "   (" + note + ")";
    INFO = INFO + s + "\n";
}
function infoText(t) { INFO = INFO + t + "\n"; }
function infoSave(file) { File.saveString(INFO, file); }

function pct(a, b) { if (b == 0) return "0%"; return d2s(100 * a / b, 1) + "%"; }
