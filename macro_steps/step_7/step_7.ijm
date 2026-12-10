// =====================================================================
//  STEP 7 - Descriptors: how the shape and intensity of a cell are measured
//  (main macro, section "5d) descriptors")
//
//  Computes the descriptors of all the cells exactly as the main macro does and, for
//  a few good example cells (one per class present in the image), draws the
//  geometric elements they come from:
//    green   = outline of the cell                -> Area, Perimeter, Formfactor, Roundness
//    orange  = Feret diameter (Dmax)              -> Roundness, AspectRatio, Compactness
//    yellow  = convex hull                        -> Convexity, Solidity
//    magenta = central region (outline x0.5)      -> CenterRatio
//    cyan    = outline rebuilt from the first 8 Fourier harmonics -> FDp, FDm, FDdev
//  The intensities (Mean, StdDev, Skew, Roughness, Uniformity, Entropy) are measured inside
//  the green outline, on the corrected image of step 1.
//  Saves in step_7/output, for each image:
//    <n>_step7_examples.png           the tiles of the example cells, enlarged 4 times
//    <n>_step7_cell<id>_<class>.png   each tile on its own
//    <n>_step7_descriptors.csv        the descriptors of all the cells (as cells_all.csv)
//    <n>_step7_info.txt               the values of the example cells, with the formulas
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

var ZOOM = 4;          // enlargement of the tiles
var SIDE = 90;         // side of the tile (px of the original image)
var MAX_EXAMPLES = 6;

out = setup("step_7");
imgs = listImages();
names = newArray("X", "Y", "Area", "Perimeter", "EquivDiam", "Feret", "MinFeret", "Formfactor", "Roundness",
                 "AspectRatio", "Convexity", "Solidity", "Compactness", "Mean", "StdDev", "Skew", "Roughness",
                 "Uniformity", "Entropy", "CenterRatio", "FDdev");
for (u = 2; u <= N_HARM; u++) names = Array.concat(names, "FDp" + u);
for (u = 1; u <= N_HARM; u++) names = Array.concat(names, "FDm" + u);

for (f = 0; f < imgs.length; f++) {
    base = baseName(imgs[f]);
    orig = openImage(imgs[f], "orig");
    pipeline(orig, base, 6);
    infoStart(7, "Shape and intensity descriptors", base);

    // descriptors of all the cells
    csv = "cell,class,reason";
    for (k = 0; k < names.length; k++) csv = csv + "," + names[k];
    csv = csv + "\n";
    all = newArray(0);
    for (i = 0; i < NALL; i++) {
        d = descriptors(i);
        all = Array.concat(all, d);
        row = "" + (i + 1) + "," + CLS[i] + "," + REASON[CELLREASON[i]];
        for (k = 0; k < d.length; k++) row = row + "," + d2s(d[k], 6);
        csv = csv + row + "\n";
    }
    File.saveString(csv, out + base + "_step7_descriptors.csv");
    nd = names.length;

    // example cells: the first good cell of each class present
    examples = newArray(0);
    for (c = 0; c <= 12; c++) {
        if (examples.length >= MAX_EXAMPLES) break;
        for (i = 0; i < NALL; i++) if (CELLREASON[i] == 0 && CLS[i] == c) { examples = Array.concat(examples, i); i = NALL; }
    }

    openImage(imgs[f], "vis");
    run("Scale...", "x=" + ZOOM + " y=" + ZOOM + " interpolation=Bilinear average create title=big");
    bw = getWidth(); bh = getHeight();
    L = SIDE * ZOOM;
    for (e = 0; e < examples.length; e++) {
        i = examples[e];
        selectImage("big"); Overlay.remove;
        // convex hull
        selectImage("intens"); roiManager("select", i); run("Convex Hull"); getSelectionCoordinates(hx, hy);
        drawShape("big", "polygon", hx, hy, "#ffeb3b", 3);
        // central region
        selectImage("intens"); roiManager("select", i);
        run("Scale... ", "x=" + CENTER_SCALE + " y=" + CENTER_SCALE + " centered"); getSelectionCoordinates(xs, ys);
        drawShape("big", "polygon", xs, ys, "#ff40ff", 3);
        // Fourier reconstruction
        selectImage("intens"); roiManager("select", i); run("Interpolate", "interval=1 adjust");
        getSelectionCoordinates(xs, ys);
        r = fourierReconstruction(xs, ys, N_HARM);
        K = xs.length;
        drawShape("big", "polygon", Array.slice(r, 0, K), Array.slice(r, K, 2 * K), "#00e5ff", 2);
        // Feret diameter: the two farthest vertices of the convex hull
        dmax = 0; ia = 0; ib = 0;
        for (a = 0; a < hx.length; a++) for (b = a + 1; b < hx.length; b++) {
            dd = (hx[a] - hx[b]) * (hx[a] - hx[b]) + (hy[a] - hy[b]) * (hy[a] - hy[b]);
            if (dd > dmax) { dmax = dd; ia = a; ib = b; }
        }
        drawShape("big", "line", newArray(hx[ia], hx[ib]), newArray(hy[ia], hy[ib]), "#ff9100", 3);
        // outline, drawn last so it stays on top of the others
        selectImage("intens"); roiManager("select", i); getSelectionCoordinates(xs, ys);
        drawShape("big", "polygon", xs, ys, "#00e676", 2);
        selectImage("intens"); run("Select None");

        // tile centred on the cell, always inside the image
        cx = all[i * nd + 0] * ZOOM; cy = all[i * nd + 1] * ZOOM;
        x0 = round(cx - L / 2); y0 = round(cy - L / 2);
        if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
        if (x0 + L > bw) x0 = bw - L; if (y0 + L > bh) y0 = bh - L;
        selectImage("big");
        run("Flatten"); rename("flattened");
        makeRectangle(x0, y0, L, L);
        run("Duplicate...", "title=tile_" + e);
        selectImage("flattened"); close();
        selectImage("tile_" + e);
        className = CLASS_NAMES[CLS[i]];
        setFont("SansSerif", 20, "bold antialiased"); setColor("white");
        drawString("cell " + (i + 1) + " - " + className, 8, 28, "black");
        CLASS_FILE = newArray("Normal", "Macrocyte", "Microcyte", "Spherocyte", "Target_cell",
                              "Stomatocyte", "Ovalocyte", "Teardrop", "Burr_cell", "Schistocyte",
                              "Uncategorised", "Hypochromia", "Elliptocyte");
        saveAs("PNG", out + base + "_step7_cell" + (i + 1) + "_" + CLASS_FILE[CLS[i]] + ".png");
        rename("tile_" + e);

        // values of the cell
        infoText("Cell " + (i + 1) + " - class " + CLS[i] + " (" + className + ")");
        for (k = 2; k < nd; k++) {
            if (k == 4 || k == 21) continue;
            if (k > 21) { if (k == 22 || k == 28) info("  " + names[k], d2s(all[i * nd + k], 4), ""); continue; }
            info("  " + names[k], d2s(all[i * nd + k], 4), "");
        }
        infoText("");
    }

    // all the tiles side by side, with the colour legend
    if (examples.length > 0) {
        if (examples.length == 1) { selectImage("tile_0"); run("Duplicate...", "title=montage"); }
        else {
            run("Images to Stack", "name=tiles title=tile_ use");
            run("Make Montage...", "columns=" + examples.length + " rows=1 scale=1 border=6");
            rename("montage");
        }
        selectImage("montage");
        mw = getWidth(); mh = getHeight();
        run("Canvas Size...", "width=" + mw + " height=" + (mh + 44) + " position=Top-Center");
        setColor(255, 255, 255); fillRect(0, mh, mw, 44);
        setFont("SansSerif", 20, "antialiased");
        items = newArray("outline", "Feret diameter", "convex hull", "central region", "Fourier, 8 harmonics");
        colors = newArray("#00a152", "#e65100", "#c8a600", "#c000c0", "#0097a7");
        xx = 12;
        for (v = 0; v < items.length; v++) {
            setColor(colors[v]); fillRect(xx, mh + 14, 26, 16); xx += 34;
            setColor(40, 40, 40); drawString(items[v], xx, mh + 32); xx += getStringWidth(items[v]) + 26;
        }
        saveAs("PNG", out + base + "_step7_examples.png");
    }

    infoText("Formulas (A = area, P = perimeter, Dmax / Dmin = maximum / minimum Feret diameter):");
    infoText("  Formfactor = 4 pi A / P^2;  Roundness = 4 A / (pi Dmax^2);  AspectRatio = Dmax / Dmin;");
    infoText("  Compactness = sqrt(4 A / pi) / Dmax;  Convexity = convex hull P / P;  Solidity = A / convex hull A;");
    infoText("  CenterRatio = mean intensity of the central region / mean intensity of the cell;");
    infoText("  Roughness = 1 - 1 / (1 + variance / 255^2);  Uniformity = sum p^2;  Entropy = - sum p log2 p (p = normalised histogram);");
    infoText("  FDp u / FDm u = |a(u)| / |a(1)| and |a(-u)| / |a(1)| (Fourier transform of the outline x + iy);  FDdev = square root of the sum of their squares.");
    infoText("All the values of all the cells are in " + base + "_step7_descriptors.csv.");
    infoSave(out + base + "_step7_info.txt");
    run("Close All");
    roiManager("reset");
}
finish(7, imgs.length, out);

// draws a shape (coordinates of the original image) on the enlarged image
function drawShape(target, type, xs, ys, color, lineWidth) {
    selectImage(target);
    n = xs.length;
    sx = newArray(n); sy = newArray(n);
    for (k = 0; k < n; k++) { sx[k] = xs[k] * ZOOM; sy[k] = ys[k] * ZOOM; }
    makeSelection(type, sx, sy);
    Overlay.addSelection(color, lineWidth);
    run("Select None");
}

// outline rebuilt from the harmonics -M to M (u = 0 gives the position)
function fourierReconstruction(xs, ys, M) {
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
