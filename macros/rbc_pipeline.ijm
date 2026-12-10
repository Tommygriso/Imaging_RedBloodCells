// =====================================================================
//  TRAINING MACRO v2 - Chula-RBC-12
//  For each image: segments all the cells, links the Chula labels,
//  computes for each cell the size, shape, Fourier and texture
//  descriptors (course definitions, Lecture 15) and decides which
//  cells are used to study the descriptors and which are discarded.
//
//  Pipeline (the test macro must use exactly the same segmentation):
//   1. green channel + flat-field correction (f = i*r): background ~ 200
//   2. Otsu threshold, filling of the central pallor (no opening:
//      it would erase the tails of the teardrop cells)
//   3. watershed ONLY on the clumps (area > CLUMP_K * median)
//   4. objects with area between AMIN_K and AMAX_K times the median
//   5. link with Label/N.txt, descriptors for ALL the cells
//      (also those on the edge) and discard reason
//
//  Discard reasons (if there is more than one, "reason" gets the first in this order):
//   unlabeled   no Chula point in the cell
//   class_10    labeled "uncategorised" (not a class with a common shape)
//   merged      two or more labels in the same cell (merged cells)
//   edge        the cell touches the image edge (cut contour)
//   fiber       the cell touches the fixed dirt on the optics (images 1-49)
//   snapped     the label was assigned with the tolerance of SNAP_R pixels
//
//  Input:  image folder (e.g. split/train/Dataset)
//          label folder (e.g. split/train/Label)
//          macros/fiber_mask.png (looked for next to the macro, otherwise asked for)
//  Output: cells_all.csv        all the segmented cells
//          cells_good.csv       only the good cells (empty reason): the ones to study
//          cells_discarded.csv  only the discarded cells
//          labels.csv           one row per Chula label, with outcome and reason
//          summary.csv          one row per image
//          discard_summary.txt how many cells are discarded and why, in total and per class
//          qc/N_qc.jpg          contours coloured by reason (see results/README.md)
// =====================================================================

// ---------- Parameters ----------
var ROLLING      = 50;    // rolling ball radius (px) to estimate the illumination
var MIN_OBJ      = 200;   // minimum area (px) of the objects used to estimate the median
var CLUMP_K      = 1.5;   // area > CLUMP_K * median -> clump -> watershed
var AMIN_K       = 0.15;  // area accepted from AMIN_K * median (0.15 keeps the small schistocytes)
var AMAX_K       = 3.0;   // ... to AMAX_K * median
var N_HARM       = 8;     // Fourier harmonics: u = -N_HARM..N_HARM
var CENTER_SCALE = 0.5;   // central region for CenterRatio: selection scaled by this factor
var SNAP_R       = 5;     // tolerance (px): a label outside every object is assigned
                          // to the nearest object within this distance (the cell is then discarded)
var FIBER_FIRST  = 1;     // images with the fiber: from FIBER_FIRST ...
var FIBER_LAST   = 49;    // ... to FIBER_LAST (number in the file name)
var SAVE_QC      = true;  // save the control images

var outDir = "";
var labDir = "";
var fiberPath = "";

// reasons: 0 = good, 1..6 = discard reasons in priority order
var REASON;
var QC_COL;
var CLASS_NAMES;
// counters for the summary
var segFirst;   // [7]      segmented cells per first reason (0 = good)
var segFlag;    // [7]      segmented cells with each problem, alone or together with others
var labCnt;     // [13*8]   labels per class: good, not_found, class_10, merged,
                //          edge, fiber, snapped, total
var nImgFiber = 0;

REASON = newArray("", "unlabeled", "class_10", "merged", "edge", "fiber", "snapped");
QC_COL = newArray("green", "yellow", "white", "magenta", "blue", "cyan", "orange");
CLASS_NAMES = newArray("Normal", "Macrocyte", "Microcyte", "Spherocyte", "Target cell",
                       "Stomatocyte", "Ovalocyte", "Teardrop", "Burr cell", "Schistocyte",
                       "Uncategorised", "Hypochromia", "Elliptocyte");
segFirst = newArray(7);
segFlag  = newArray(7);
labCnt   = newArray(13 * 8);

// ---------- Folders ----------
arg = getArgument();
if (arg != "") {                       // command-line use: "images|labels|results"
    a = split(arg, "|");
    inDir = a[0]; labDir = a[1]; outDir = a[2];
} else {
    inDir  = getDirectory("1/3 - Folder with the images (e.g. split/train/Dataset)");
    labDir = getDirectory("2/3 - Folder with the labels (e.g. split/train/Label)");
    outDir = getDirectory("3/3 - Folder where the results are saved");
}
mp = getInfo("macro.filepath");
if (mp != "" && mp != "null") {
    cand = File.getDirectory(mp) + "fiber_mask.png";
    if (File.exists(cand)) fiberPath = cand;
}
if (fiberPath == "")
    fiberPath = File.openDialog("Select macros/fiber_mask.png (fiber mask)");
if (SAVE_QC) File.makeDirectory(outDir + "qc");

setBatchMode(true);
setOption("BlackBackground", true);
run("Conversions...", "scale");
run("Set Measurements...", "area mean standard min centroid perimeter shape feret's skewness redirect=None decimal=4");
run("Colors...", "foreground=white background=black selection=yellow");
run("Options...", "iterations=1 count=1 black");
roiManager("reset");

hdr = "image,cell,class,reason,unlabeled,class_10,merged,edge,fiber,snapped," +
      "X,Y,Area,Perimeter,EquivDiam,Feret,MinFeret," +
      "Formfactor,Roundness,AspectRatio,Convexity,Solidity,Compactness," +
      "Mean,StdDev,Skew,Roughness,Uniformity,Entropy,CenterRatio,FDdev";
for (u = 2; u <= N_HARM; u++) hdr = hdr + ",FDp" + u;
for (u = 1; u <= N_HARM; u++) hdr = hdr + ",FDm" + u;
File.saveString(hdr + "\n", outDir + "cells_all.csv");
File.saveString(hdr + "\n", outDir + "cells_good.csv");
File.saveString(hdr + "\n", outDir + "cells_discarded.csv");
File.saveString("image,x,y,class,outcome,reason,cell,snapped\n", outDir + "labels.csv");
summaryText = "image,bg_peak_green,otsu_threshold,median_area_px,n_cells,n_good,n_discarded," +
              "n_cells_edge,n_cells_fiber,fiber_image,n_labels,n_found,n_merged,n_edge,n_not_found\n";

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
File.saveString(makeReport(nDone, inDir), outDir + "discard_summary.txt");
setBatchMode(false);
print("Done: " + nDone + " images in " + d2s((getTime() - t0) / 60000, 1) + " minutes. Results in " + outDir);


// =====================================================================
function processImage(dir, name, base) {
    open(dir + name);
    orig = getTitle();
    if (bitDepth() != 24) { print("Skipped (not RGB): " + name); close(); return ""; }
    run("Set Scale...", "distance=0 known=0 unit=pixel");
    w = getWidth(); h = getHeight();

    // ---- 1) green channel + flat-field ----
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
    run("Duplicate...", "title=intens");   // copy for the intensity measurements

    // ---- 2) segmentation ----
    selectImage("flat");
    setAutoThreshold("Otsu");               // without "dark": dark objects on a light background
    getThreshold(lower, upper);
    run("Convert to Mask");
    rename("mask");
    run("Fill Holes");

    run("Clear Results");
    run("Analyze Particles...", "size=" + MIN_OBJ + "-Infinity display clear");
    n = nResults;
    if (n == 0) { run("Close All"); return base + "," + peak + "," + upper + ",0,0,0,0,0,0,0,0,0,0,0,0"; }
    areas = newArray(n);
    for (i = 0; i < n; i++) areas[i] = getResult("Area", i);
    Array.sort(areas);
    amed = areas[floor(n / 2)];

    // ---- 3) watershed only on the clumps ----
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

    // ---- 4) final objects (including those on the edge) ----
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

    // ---- 4b) fiber: cells that touch the mask (only images FIBER_FIRST..FIBER_LAST) ----
    onFiber = newArray(nAll);
    fiberImg = 0;
    num = parseInt(base);
    if (!isNaN(num) && num >= FIBER_FIRST && num <= FIBER_LAST) {
        if (fiberPath != "" && File.exists(fiberPath)) {
            open(fiberPath);
            rename("fmask");
            if (getWidth() == w && getHeight() == h) {
                fiberImg = 1;
                nImgFiber++;
                for (i = 0; i < nAll; i++) {
                    roiManager("select", i);
                    getStatistics(sa, smean, smin, smax);
                    if (smax > 0) onFiber[i] = 1;
                }
                run("Select None");
            } else {
                print("Fiber mask of a different size from image " + name + ": not applied");
            }
            selectImage("fmask"); close();
        } else {
            print("Fiber mask not found: image " + name + " without the fiber check");
        }
    }
    selectImage("cellmap");

    // ---- 5a) Chula labels ----
    nPts = newArray(nAll);
    cls  = newArray(nAll); Array.fill(cls, -1);       // -1 = no label
    cellSnap = newArray(nAll);                         // 1 = label assigned with the tolerance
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
            // tolerance: if the point falls outside every object, take the nearest
            // object within SNAP_R pixels (labels clicked on the edge of the cell)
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
                if (nPts[c] == 1) cls[c] = lc; else cls[c] = -2;   // -2 = merged
                if (snapped == 1) cellSnap[c] = 1;
            }
        }
    } else {
        print("Labels not found for " + name);
    }
    selectImage("cellmap"); close();

    // ---- 5b) discard reason of each cell ----
    //   flags[i*7 + k] = 1 if cell i has problem k (k = 1..6, as in REASON)
    flags = newArray(nAll * 7);
    cellReason = newArray(nAll);                             // first reason, 0 = good
    nGood = 0; nDisc = 0; nEdgeC = 0; nFibC = 0;
    for (i = 0; i < nAll; i++) {
        if (cls[i] == -1) flags[i * 7 + 1] = 1;
        if (cls[i] == 10) flags[i * 7 + 2] = 1;
        if (cls[i] == -2) flags[i * 7 + 3] = 1;
        if (isEdge[i] == 1)   flags[i * 7 + 4] = 1;
        if (onFiber[i] == 1)  flags[i * 7 + 5] = 1;
        if (cellSnap[i] == 1) flags[i * 7 + 6] = 1;
        m = 0;
        for (k = 6; k >= 1; k--) if (flags[i * 7 + k] == 1) m = k;   // the first in the order
        cellReason[i] = m;
        segFirst[m] = segFirst[m] + 1;
        for (k = 1; k <= 6; k++) segFlag[k] = segFlag[k] + flags[i * 7 + k];
        if (m == 0) nGood++; else nDisc++;
        nEdgeC += isEdge[i];
        nFibC  += onFiber[i];
    }

    // ---- 5c) outcome of each label ----
    nFound = 0; nMerged = 0; nEdgeL = 0; nNot = 0;
    labText = "";
    for (j = 0; j < labX.length; j++) {
        v = labV[j];
        if (v == 0)                 { out = "not_found"; nNot++; }
        else if (isEdge[v - 1] == 1){ out = "edge";      nEdgeL++; }
        else if (nPts[v - 1] > 1)   { out = "merged";    nMerged++; }
        else                        { out = "found";     nFound++; }
        if (v == 0) { lm = "not_found"; jj = 1; cellId = ""; }
        else {
            m = cellReason[v - 1];
            cellId = "" + v;
            if (m == 0) { lm = "good"; jj = 0; } else { lm = REASON[m]; jj = m; }
        }
        lc = labC[j];
        if (lc >= 0 && lc <= 12) {
            labCnt[lc * 8 + jj] = labCnt[lc * 8 + jj] + 1;
            labCnt[lc * 8 + 7]  = labCnt[lc * 8 + 7] + 1;
        }
        labText = labText + base + "," + labX[j] + "," + labY[j] + "," + lc + "," + out + "," + lm + "," + cellId + "," + labS[j] + "\n";
    }
    if (lengthOf(labText) > 0)
        File.append(substring(labText, 0, lengthOf(labText) - 1), outDir + "labels.csv");

    // ---- 5d) descriptors, for ALL the cells (also on the edge) ----
    selectImage("intens");
    allText = ""; goodText = ""; discText = "";
    for (i = 0; i < nAll; i++) {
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

        // texture from the grey-level histogram inside the cell (course, Lecture 15)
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
        rough = 1 - 1 / (1 + varz / (255 * 255));   // variance normalised to [0,1]

        // convexity: perimeter of the convex hull / perimeter
        run("Convex Hull");
        cper = getValue("Perim.");

        // CenterRatio: mean intensity of the central region / mean intensity of the cell
        roiManager("select", i);
        run("Scale... ", "x=" + CENTER_SCALE + " y=" + CENTER_SCALE + " centered");
        cmean = getValue("Mean");

        // Fourier descriptors of the contour resampled at a step of ~1 px
        roiManager("select", i);
        run("Interpolate", "interval=1 adjust");
        getSelectionCoordinates(xs, ys);
        fd = fourierDescriptors(xs, ys, N_HARM);

        eqd = sqrt(4 * area / PI);
        row = base + "," + (i + 1) + "," + cls[i] + "," + REASON[cellReason[i]];
        for (k = 1; k <= 6; k++) row = row + "," + flags[i * 7 + k];
        row = row + "," + d2s(cx, 2) + "," + d2s(cy, 2) + "," +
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
        allText = allText + row + "\n";
        if (cellReason[i] == 0) goodText = goodText + row + "\n";
        else                    discText = discText + row + "\n";
    }
    run("Select None");
    appendRows(allText,  outDir + "cells_all.csv");
    appendRows(goodText, outDir + "cells_good.csv");
    appendRows(discText, outDir + "cells_discarded.csv");

    // ---- control image ----
    if (SAVE_QC) {
        open(dir + name);
        qcImg = getTitle();
        run("Set Scale...", "distance=0 known=0 unit=pixel");
        if (nAll > 0) {
            roiManager("deselect");
            roiManager("Set Line Width", 1);
            for (i = 0; i < nAll; i++) {
                roiManager("select", i);
                roiManager("Set Color", QC_COL[cellReason[i]]);
            }
            roiManager("deselect");
            run("Select None");
            run("From ROI Manager");
        }
        if (fiberImg == 1) {                       // contour of the fiber mask
            open(fiberPath);
            rename("fmask");
            setThreshold(128, 255);
            run("Create Selection");
            Roi.copy();
            selectImage(qcImg);
            Roi.paste();
            Overlay.addSelection("cyan", 1);
            run("Select None");
            selectImage("fmask"); close();
            selectImage(qcImg);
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
    return base + "," + peak + "," + upper + "," + d2s(amed, 0) + "," + nAll + "," + nGood + "," + nDisc + "," +
           nEdgeC + "," + nFibC + "," + fiberImg + "," +
           labX.length + "," + nFound + "," + nMerged + "," + nEdgeL + "," + nNot;
}

function appendRows(txt, path) {
    if (lengthOf(txt) > 0) File.append(substring(txt, 0, lengthOf(txt) - 1), path);
}

// ---------------------------------------------------------------------
//  Discard summary (discard_summary.txt)
// ---------------------------------------------------------------------
function makeReport(nImg, inDir) {
    getDateAndTime(yy, mo, dw, dd, hh, mi, ss, ms);
    nl = "\n";
    r = "DISCARD SUMMARY - training macro v2" + nl;
    r = r + "Date: " + dd + "/" + (mo + 1) + "/" + yy + "   Images: " + nImg +
            "   (with the fiber check: " + nImgFiber + ")" + nl;
    r = r + "Image folder: " + inDir + nl + nl;

    // ---- 1) segmented cells ----
    tot = 0; for (k = 0; k <= 6; k++) tot += segFirst[k];
    nNoLab = segFirst[1];
    nLab = tot - nNoLab;
    nDiscLab = nLab - segFirst[0];
    r = r + "1) CELLS SEGMENTED BY THE MACRO" + nl + nl;
    r = r + padR("Segmented objects", 34) + padL(tot, 8) + nl;
    r = r + padR("  unlabeled (discarded)", 34) + padL(nNoLab, 8) + padL(pct(nNoLab, tot), 9) + "  of the objects" + nl;
    r = r + padR("  labeled", 34) + padL(nLab, 8) + padL(pct(nLab, tot), 9) + "  of the objects" + nl + nl;
    r = r + "Of the " + nLab + " labeled cells:" + nl;
    r = r + padR("  good (cells_good.csv)", 34) + padL(segFirst[0], 8) + padL(pct(segFirst[0], nLab), 9) + nl;
    r = r + padR("  discarded", 34) + padL(nDiscLab, 8) + padL(pct(nDiscLab, nLab), 9) + nl;
    for (k = 2; k <= 6; k++)
        r = r + padR("    " + REASON[k], 34) + padL(segFirst[k], 8) + padL(pct(segFirst[k], nLab), 9) + nl;
    r = r + nl + "Each cell is counted only once, under the first reason in this order:" + nl;
    r = r + "unlabeled, class_10, merged, edge, fiber, snapped." + nl + nl;
    r = r + "Segmented cells with each problem, alone or together with others:" + nl;
    for (k = 1; k <= 6; k++)
        r = r + padR("  " + REASON[k], 34) + padL(segFlag[k], 8) + padL(pct(segFlag[k], tot), 9) + "  of the objects" + nl;
    r = r + nl;

    // ---- 2) Chula labels per class ----
    cols = newArray("good", "not_found", "class_10", "merged", "edge", "fiber", "snapped", "total");
    order = newArray(7, 0, 1, 3, 4, 5, 6, 2);      // total, good, not found, merged, edge, fiber, snapped, class 10
    r = r + "2) CHULA LABELS PER CLASS (number of labels)" + nl + nl;
    r = r + reportTable(cols, order, false);
    r = r + nl + "   The same rows as a percentage of the labels of the class" + nl + nl;
    r = r + reportTable(cols, order, true);
    r = r + nl;

    // ---- 3) notes ----
    r = r + "NOTES" + nl;
    r = r + "- good: the label is the only one in a cell that has no discard reason;" + nl;
    r = r + "  there are as many good labels as rows in cells_good.csv." + nl;
    r = r + "- not_found: the Chula point falls in no cell, not even with the tolerance of " + SNAP_R + " px." + nl;
    r = r + "- The other columns give the discard reason of the cell the label falls in," + nl;
    r = r + "  with the same priority order as in section 1." + nl;
    r = r + "- merged: section 1 counts the cells (a merged cell contains 2 or more labels)," + nl;
    r = r + "  section 2 counts the labels." + nl;
    r = r + "- Two cells merged in a single contour with a single label cannot be recognised" + nl;
    r = r + "  from the labels: they end up among the good or the unlabeled cells and are not counted here." + nl;
    return r;
}

function reportTable(cols, order, asPct) {
    nl = "\n";
    t = padR("Class", 22);
    for (q = 0; q < order.length; q++) t = t + padL(cols[order[q]], 10);
    t = t + nl;
    sums = newArray(8);
    for (c = 0; c <= 12; c++) {
        t = t + padR("" + c + " " + CLASS_NAMES[c], 22);
        for (q = 0; q < order.length; q++) {
            jj = order[q];
            val = labCnt[c * 8 + jj];
            sums[jj] = sums[jj] + val;
            if (asPct && jj != 7) t = t + padL(pct(val, labCnt[c * 8 + 7]), 10);
            else                  t = t + padL(val, 10);
        }
        t = t + nl;
    }
    t = t + padR("Total", 22);
    for (q = 0; q < order.length; q++) {
        jj = order[q];
        if (asPct && jj != 7) t = t + padL(pct(sums[jj], sums[7]), 10);
        else                  t = t + padL(sums[jj], 10);
    }
    return t + nl;
}

function pct(a, b) {
    if (b == 0) return "-";
    return d2s(100 * a / b, 1) + "%";
}
function padL(s, n) { s = "" + s; while (lengthOf(s) < n) s = " " + s; return s; }
function padR(s, n) { s = "" + s; while (lengthOf(s) < n) s = s + " "; return s; }

// ---------------------------------------------------------------------
//  Fourier descriptors of the contour s(k) = x(k) + i y(k), k = 0..K-1
//  a(u) = sum_k s(k) exp(-j 2 pi u k / K), u = -M..M, u != 0
//  - a(0) excluded       -> invariance to translation
//  - moduli |a(u)|       -> invariance to rotation and starting point
//  - divided by |a(1)|   -> invariance to scale
//  - if |a(-1)| > |a(1)| the contour is traversed backwards: u and -u are swapped
//  Returns [FDdev, |a(2)|..|a(M)|, |a(-1)|..|a(-M)|], normalised.
//  FDdev = square root of the sum of the squares of all |a(u)|/|a(1)| with u != 0, 1
//          (0 for a perfect circle).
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
