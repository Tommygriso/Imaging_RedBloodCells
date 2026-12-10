#!/usr/bin/env python3
"""
Splits the Chula-RBC-12 dataset into training (~75%) and test (~25%),
aiming at about 75% of the cells of EVERY class in the training set.

Rules:
- only the images with a non-empty label file are used;
- the split is per image (all the cells of an image go to the same folder);
- the images are moved in blocks of BLOCK consecutive images (default 5),
  because nearby images almost always come from the same slide.

The original images are NOT touched: the script COPIES them into
(<out> is the split/ folder next to this file, unless --out is given):
    <out>/train/Dataset   <out>/train/Label
    <out>/test/Dataset    <out>/test/Label
It also writes:
    <out>/split.csv    one row per image: block, set, cells per class
    <out>/report.txt   cells per class in the training and test sets

Usage (from a terminal, in the folder of this file):
    python3 split_dataset.py
Main options:
    --dataset  folder containing Dataset/ and Label/ (default: searched automatically
               in the subfolders, e.g. ./Original Dataset/Chula-RBC-12-Dataset-main)
    --out      output folder                           (default: ./split)
    --train    training fraction                       (default: 0.75)
    --block    consecutive images per block            (default: 5)
    --seed     random seed, to always get the same split (default: 42)
    --dry-run  computes and prints the split without copying the files

Only Python 3 is needed, no external libraries.
"""
import argparse
import csv
import os
import random
import shutil
import sys

CLASS_NAMES = {
    0: "Normal", 1: "Macrocyte", 2: "Microcyte", 3: "Spherocyte", 4: "Target cell",
    5: "Stomatocyte", 6: "Ovalocyte", 7: "Teardrop", 8: "Burr cell", 9: "Schistocyte",
    10: "Uncategorised", 11: "Hypochromia", 12: "Elliptocyte",
}
IMG_EXT = (".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff")


def read_labels(path):
    """Counts the cells per class in a label file (lines 'x y class')."""
    counts = {}
    with open(path) as f:
        for line in f:
            tok = line.split()
            if len(tok) < 3:
                continue
            try:
                c = int(tok[2])
            except ValueError:
                continue
            counts[c] = counts.get(c, 0) + 1
    return counts


def load_images(dataset_dir):
    img_dir = os.path.join(dataset_dir, "Dataset")
    lab_dir = os.path.join(dataset_dir, "Label")
    if not os.path.isdir(img_dir) or not os.path.isdir(lab_dir):
        sys.exit(f"Dataset/ and Label/ folders not found in: {dataset_dir}")
    images = []
    skipped = 0
    for name in os.listdir(img_dir):
        stem, ext = os.path.splitext(name)
        if ext.lower() not in IMG_EXT or not stem.isdigit():
            continue
        lab = os.path.join(lab_dir, stem + ".txt")
        if not os.path.exists(lab):
            skipped += 1
            continue
        counts = read_labels(lab)
        if not counts:
            skipped += 1
            continue
        images.append({"id": int(stem), "img": os.path.join(img_dir, name),
                       "lab": lab, "counts": counts})
    images.sort(key=lambda d: d["id"])
    return images, skipped


def make_blocks(images, block):
    blocks = {}
    for im in images:
        b = (im["id"] - 1) // block
        blocks.setdefault(b, []).append(im)
    out = []
    for b in sorted(blocks):
        counts = {}
        for im in blocks[b]:
            for c, n in im["counts"].items():
                counts[c] = counts.get(c, 0) + n
        out.append({"block": b, "images": blocks[b], "counts": counts})
    return out


def split_blocks(blocks, classes, total, frac, seed, restarts=200):
    """Local search: starts from random splits and moves one block at a time
    until the training fraction of every class gets no closer to `frac`."""
    rng = random.Random(seed)
    n = len(blocks)

    def cost(train_counts):
        # every class has the same weight, so the rare classes count too
        return sum((train_counts[c] / total[c] - frac) ** 2 for c in classes)

    best_cost, best_assign = None, None
    for _ in range(restarts):
        assign = [rng.random() < frac for _ in range(n)]
        tc = {c: 0 for c in classes}
        for i, b in enumerate(blocks):
            if assign[i]:
                for c, k in b["counts"].items():
                    tc[c] += k
        cur = cost(tc)
        improved = True
        while improved:
            improved = False
            for i in rng.sample(range(n), n):
                sign = -1 if assign[i] else 1
                for c, k in blocks[i]["counts"].items():
                    tc[c] += sign * k
                new = cost(tc)
                if new < cur - 1e-12:
                    assign[i] = not assign[i]
                    cur = new
                    improved = True
                else:
                    for c, k in blocks[i]["counts"].items():
                        tc[c] -= sign * k
        if best_cost is None or cur < best_cost:
            best_cost, best_assign = cur, assign[:]
    return best_assign


def find_dataset(root, max_depth=3):
    """Searches, under `root`, for a folder containing both Dataset/ and Label/.
    Skips the output folder 'split' so as not to find an already split copy."""
    found = []
    root_depth = root.rstrip(os.sep).count(os.sep)
    for d, subdirs, _ in os.walk(root, followlinks=True):
        depth = d.count(os.sep) - root_depth
        subdirs[:] = [s for s in subdirs if not s.startswith(".") and s != "split"]
        if depth >= max_depth:
            subdirs[:] = []
        if os.path.isdir(os.path.join(d, "Dataset")) and os.path.isdir(os.path.join(d, "Label")):
            found.append(d)
            subdirs[:] = []
    if not found:
        sys.exit(f"No folder with Dataset/ and Label/ found under {root}. "
                 f"Give it with --dataset \"path\".")
    if len(found) > 1:
        sys.exit("Found more than one folder with Dataset/ and Label/:\n  " + "\n  ".join(found) +
                 "\nGive the right one with --dataset \"path\".")
    return found[0]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser(description="Training/test split of Chula-RBC-12")
    ap.add_argument("--dataset", default=None)
    ap.add_argument("--out", default=os.path.join(here, "split"))
    ap.add_argument("--train", type=float, default=0.75)
    ap.add_argument("--block", type=int, default=5)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    if a.dataset is None:
        a.dataset = find_dataset(here)
    print(f"Dataset: {a.dataset}")
    images, skipped = load_images(a.dataset)
    if not images:
        sys.exit("No image with labels found.")
    blocks = make_blocks(images, a.block)
    total = {}
    for im in images:
        for c, n in im["counts"].items():
            total[c] = total.get(c, 0) + n
    classes = sorted(total)

    assign = split_blocks(blocks, classes, total, a.train, a.seed)

    train_c = {c: 0 for c in classes}
    n_img = {"train": 0, "test": 0}
    rows = []
    for b, is_train in zip(blocks, assign):
        s = "train" if is_train else "test"
        for im in b["images"]:
            n_img[s] += 1
            if is_train:
                for c, n in im["counts"].items():
                    train_c[c] += n
            rows.append([im["id"], b["block"], s] + [im["counts"].get(c, 0) for c in classes])

    lines = [
        f"Images with labels: {len(images)} (skipped without labels: {skipped})",
        f"Blocks of {a.block} images: {len(blocks)}   seed: {a.seed}",
        f"Images in the training set: {n_img['train']}   in the test set: {n_img['test']}",
        "",
        f"{'class':<16}{'total':>8}{'training':>10}{'test':>8}{'% training':>12}",
    ]
    for c in classes:
        tr = train_c[c]
        lines.append(f"{str(c) + ' ' + CLASS_NAMES.get(c, '?'):<16}{total[c]:>8}{tr:>10}"
                     f"{total[c] - tr:>8}{100 * tr / total[c]:>11.1f}%")
    tot_all = sum(total.values())
    tr_all = sum(train_c.values())
    lines.append(f"{'TOTAL':<16}{tot_all:>8}{tr_all:>10}{tot_all - tr_all:>8}{100 * tr_all / tot_all:>11.1f}%")
    report = "\n".join(lines)
    print(report)

    if a.dry_run:
        print("\n--dry-run: no file copied.")
        return

    # stop only if the image folders already exist
    # (split.csv and report.txt, if present, are rewritten)
    existing = [s for s in ("train", "test") if os.path.exists(os.path.join(a.out, s))]
    if existing:
        sys.exit(f"\nThe folders {', '.join(existing)} already exist in {a.out}: "
                 f"delete them to redo the split, or choose another folder with --out.")
    for s in ("train", "test"):
        os.makedirs(os.path.join(a.out, s, "Dataset"), exist_ok=True)
        os.makedirs(os.path.join(a.out, s, "Label"), exist_ok=True)
    for b, is_train in zip(blocks, assign):
        s = "train" if is_train else "test"
        for im in b["images"]:
            shutil.copy2(im["img"], os.path.join(a.out, s, "Dataset"))
            shutil.copy2(im["lab"], os.path.join(a.out, s, "Label"))

    with open(os.path.join(a.out, "split.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["image", "block", "set"] + [f"class_{c}" for c in classes])
        w.writerows(sorted(rows))
    with open(os.path.join(a.out, "report.txt"), "w") as f:
        f.write(report + "\n")
    print(f"\nDone. Files copied to: {a.out}")


if __name__ == "__main__":
    main()
