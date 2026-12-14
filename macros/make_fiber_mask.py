"""
Recreates macros/fiber_mask.png, the mask of the "fiber": a fixed piece of dirt
on the microscope optics that appears in images 1-49 of Chula-RBC-12.

There is no need to run it: the mask is already in the macros folder. The script
is here to show how it was obtained and to be able to redo it.

Idea: the dirt is always in the same place, the cells are not. Taking the
pixel-by-pixel median of images 1-49 (green channel, normalised to the
background peak) the cells disappear and only the dirt is left.
Steps:
  1. median of the 49 images;
  2. division by a wide median filter (41 px), to remove the slow
     illumination changes;
  3. threshold at 0.88: pixels at least 12% darker than their surroundings;
  4. only the long objects are kept (extent > 120 px);
  5. closing (4 iterations), hole filling, 2 px dilation.

Requires: numpy, scipy, Pillow  (pip install numpy scipy pillow)
Usage:    python3 make_fiber_mask.py --dataset "<folder with Dataset/1.jpg ...>"
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

FIRST, LAST = 1, 49
THRESH = 0.88
MIN_EXTENT = 120


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[1])
    ap.add_argument("--dataset", required=True,
                    help="folder of the Chula dataset (the one containing Dataset/)")
    ap.add_argument("--out", default=os.path.join(here, "fiber_mask.png"))
    a = ap.parse_args()

    stack = []
    for n in range(FIRST, LAST + 1):
        g = np.asarray(Image.open(os.path.join(a.dataset, "Dataset", f"{n}.jpg")))[..., 1].astype(float)
        hist = np.bincount(g.astype(int).ravel(), minlength=256)
        peak = hist[1:].argmax() + 1                     # background peak
        stack.append(g / peak)
    med = np.median(np.array(stack), axis=0)

    ratio = med / ndi.median_filter(med, size=41)
    lab, n = ndi.label(ratio < THRESH)
    keep = []
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        if np.hypot(np.ptp(xs), np.ptp(ys)) > MIN_EXTENT:
            keep.append(i)
    mask = np.isin(lab, keep)
    mask = ndi.binary_closing(mask, iterations=4)
    mask = ndi.binary_fill_holes(mask)
    mask = ndi.binary_dilation(mask, iterations=2)

    Image.fromarray((mask * 255).astype(np.uint8), mode="L").save(a.out)
    ys, xs = np.where(mask)
    print(f"Mask saved in {a.out}: {mask.sum()} pixels, "
          f"x {xs.min()}-{xs.max()}, y {ys.min()}-{ys.max()}")


if __name__ == "__main__":
    main()
