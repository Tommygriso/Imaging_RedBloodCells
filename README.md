# Imaging_RedBloodCells

Image Processing project (Master's degree). We wanted to see whether a tool built from the descriptors seen in the course can recognise the types of red blood cells in blood smears, imitating the haematologist who labelled the **Chula-RBC-12** dataset.

The work has two phases.
- **Training.** We segment the cells with an ImageJ macro, link each one to the haematologist's label and learn which size, shape, Fourier and texture descriptors characterise each class.
- **Test.** We apply what we learned to images the model has never seen, and compare its answers with the labels.

The labels are our ground truth. One thing to keep in mind: the haematologist only labelled the cells they could classify with confidence, by clicking on them. So in some images many cells have no label at all (image 477 has only two), and the click is not always exactly inside the cell.

Contents: [Results](#results) · [Reproducing the project](#reproducing-the-project) · [Repository layout](#repository-layout) · [Installation](#installation) · [The macro](#the-macro) · [Which cells are excluded](#which-cells-are-excluded) · [Logistic regression](#logistic-regression) · [Evaluation on the test set](#evaluation-on-the-test-set) · [Output files](#output-files) · [Reading the figures](#reading-the-figures) · [Macro steps](#macro-steps) · [Choice of the descriptors](#choice-of-the-descriptors) · [Known limitations](#known-limitations) · [Classes](#chula-rbc-12-classes)

How we got here, and what we tried and dropped along the way, is in [`CHANGELOG.md`](CHANGELOG.md).

## Results

The model is a logistic regression built on the good cells of the training set. We applied it once to the 172 test images (5/12/2026) and did not touch it afterwards. Averaged over the 12 classes:

| Segmentation efficiency | Identification efficiency | Total efficiency | Purity |
| ---: | ---: | ---: | ---: |
| 99.1% | 65.1% | 64.6% | 65.0% |

**Errors.** The segmentation finds 99% of the labelled cells, so almost all the errors come from identification, not from losing cells.

**Best classes.** The classes recognised best are:
- Macrocyte, 91% total efficiency;
- Teardrop, 76%;
- Microcyte, 71%;
- Ovalocyte, 70%.

The purest are Spherocyte (90%) and Normal (87%).

**Hardest classes.**
- Target cells reach 39%: a quarter of them (26%) are taken for stomatocytes.
- Normal cells reach 45%: the model often refuses to decide on them. 27% are left unknown and 10% go to the stomatocytes.

**Main confusions.**
- Elliptocyte and Ovalocyte: 31% of the elliptocytes end up as ovalocytes. Elongation changes gradually from one class to the other, so there is no clean cut.
- Target cell, Stomatocyte and Hypochromia, which differ mostly in their central pallor.

**Probabilities.** Correct answers come with a mean probability of 0.69, wrong ones with 0.58. When the model is wrong, the true class is its second choice 66% of the time.

**Class 10.** Uncategorised cells are only a control. Of the 33 that were found, 9 (27%) came out unknown.

**Excluded labels.** 277 labels were left out because their cell touches the edge of the image. None were excluded for the fiber, because images 1–49 all fell in the training set.

Before the test we had estimated, on training slides the model had not seen, an identification efficiency of 71% and a purity of 66%. That was close, if a bit optimistic on efficiency (71% against 65%).

The table below lists, for each class, the four descriptors with the strongest weight in the model. It comes from `analysis_results/train/top_descriptors_per_class.txt`; the full table is in `weights_per_class.csv`.
- **What a number means:** how much the score of the class goes up when that descriptor goes up by one standard deviation.
- **The sign:** a **+** means high values push towards the class, a **−** pushes away from it.
- **Correlated descriptors:** pairs like StdDev and Roughness, or Roundness and Compactness, end up sharing their weight more or less at random. Read them together.

| Class | 1st | 2nd | 3rd | 4th |
| --- | --- | --- | --- | --- |
| Normal | Entropy −0.78 | CenterRatio +0.78 | Roundness +0.56 | Solidity +0.55 |
| Macrocyte | Area +2.93 | CenterRatio +1.39 | Mean −1.01 | StdDev −0.73 |
| Microcyte | Area −3.41 | Entropy −0.70 | Convexity −0.61 | Roundness +0.60 |
| Spherocyte | CenterRatio −2.72 | Mean −1.92 | Area −0.99 | StdDev −0.78 |
| Target cell | CenterRatio −2.13 | Mean +1.72 | Roughness +1.46 | Area +1.07 |
| Stomatocyte | StdDev +2.32 | Mean +1.02 | CenterRatio −0.85 | Skew +0.77 |
| Ovalocyte | Mean −1.66 | Roundness −0.86 | Formfactor +0.71 | Skew −0.64 |
| Teardrop | Compactness −1.65 | Roundness −1.46 | FDm2 +0.95 | Entropy +0.78 |
| Burr cell | Formfactor −2.18 | Solidity −1.37 | FDp2 −1.20 | FDdev −1.14 |
| Schistocyte | Area −2.34 | Convexity +1.08 | Formfactor −1.07 | Entropy +0.88 |
| Hypochromia | Mean +3.67 | CenterRatio +2.54 | Skew −0.84 | Area +0.58 |
| Elliptocyte | StdDev −1.57 | CenterRatio +1.49 | Roundness −1.18 | Skew +1.07 |

Most of it makes biological sense.
- **Area** separates macrocytes from microcytes.
- **CenterRatio** (how bright the centre is compared with the whole cell) tells apart cells with and without a central pallor.
- **Formfactor and Solidity** catch the jagged contour of burr cells.

The detailed numbers are in `analysis_results/test/test_summary.txt`, and the four figures are in `analysis_results/test/figures/` (see [Reading the figures](#reading-the-figures)).

## Reproducing the project

If you only want the results, you don't need to run anything: everything is already in the repository. To redo the whole thing, follow these steps in order:

1. **Get the data.** Download the project and the Chula dataset ([Installation](#installation)).
2. **Split the images.** Run `python3 split_dataset.py`. `split/report.txt` should show 449 training and 172 test images, with every class between 73% and 76% in the training set.
3. **Run the macro on the training set.** Use `macros/rbc_pipeline.ijm` in Fiji with the folders of `split/train`, saving into `macro_results/train` ([how](#running-the-macro)). Then have a look at `macro_results/train/discard_summary.txt` and at the images in `macro_results/train/qc/`.
4. **Run the macro on the test set.** Same thing with `split/test`, saving into `macro_results/test`.
5. **Build the model.** Run `python3 analysis/logistic_regression.py` (about a minute).
6. **Apply it to the test set.** Run `python3 analysis/evaluate_test.py`, then read `analysis_results/test/test_summary.txt`.
7. **Draw the figures.** Run `python3 analysis/plot_test_results.py`.

You can skip steps 3 and 4, since their output is already in `macro_results/`. Running the macro again only makes sense to get the check images, or if you change it. In that case steps 5–7 must be redone too, and with another version of ImageJ a few cells may come out slightly different.

Steps 5–7 always give the same numbers on the same computer. On a different one the model can move a little (up to about 1.5 points in some classes), because the numerical libraries round differently. On Windows, type `py` instead of `python3`.

## Repository layout

```
Imaging_RedBloodCells/
├── README.md                 this file
├── CHANGELOG.md              the versions of the project and why each one led to the next
├── split_dataset.py          splits the images into training and test
├── Original Dataset/         Chula dataset: to be downloaded (see Installation), not on GitHub
│   └── Chula-RBC-12-Dataset-main/
│       ├── Dataset/          738 .jpg images (640x480)
│       └── Label/            one .txt file per image: lines "x y class"
├── split/                    created by split_dataset.py (not on GitHub)
│   ├── train/Dataset, train/Label
│   ├── test/Dataset,  test/Label
│   ├── split.csv             for each image: block, training or test, cells per class
│   └── report.txt            percentage of cells per class in training and test
├── macros/                   the macro (segmentation, labels, descriptors, discards)
│   ├── rbc_pipeline.ijm      the ImageJ macro, used on both training and test
│   ├── fiber_mask.png        mask of the "fiber", the dirt on the optics in images 1–49
│   ├── make_fiber_mask.py    how the mask was made (no need to run it)
│   └── macro_segmentation.txt  reference segmentation macro, our starting point
├── macro_results/            what the macro writes
│   ├── train/                on the training images
│   ├── test/                 on the test images (same macro)
│   └── Old results/          results of earlier versions, only local (not on GitHub)
├── analysis/                 the scripts that go from the descriptors to the classes
│   ├── logistic_regression.py  builds the model on the training set
│   ├── evaluate_test.py      applies it once to the test set
│   └── plot_test_results.py  draws the figures of the test results
├── analysis_results/         what the scripts write
│   ├── train/                the model and its tables
│   └── test/                 final results on the test set, with figures/
└── macro_steps/              the macro split into 7 steps, with images and values of each step
    ├── run_all.ijm           runs all the steps; step_1/ … step_7/ hold each macro and its output
    ├── verify.py             checks that the steps give the same results as the macro
    └── images/               images 22 and 27 with their labels
```

Some things are not in the repository, either because they are too heavy or because they can be regenerated:
- **The Chula images** (180 MB): download them from the Chula GitHub ([Installation](#2-add-the-dataset)).
- **`split/`:** recreated by `split_dataset.py`.
- **The `qc/` check images:** you get them by running the macro, or as zips attached to the GitHub releases:
  - `qc_v1_train.zip` in `v1`;
  - `qc_v2_train.zip` in `v2`;
  - `qc_v3_train_test.zip` in `v3`.
- **Older results:** the `.csv` files of v1 and v2 can be found in `results/train/` of the tags `v1` and `v2` (the folder was called `results/` until v3).

## Installation

You need Python 3.
- **`split_dataset.py`** uses no external library. On a Mac, if `python3` is missing, the Terminal offers to install the developer tools.
- **The scripts in `analysis/`** need `pandas` and `numpy` (`pip install pandas numpy`), plus `matplotlib` for the figures.
- **Remaking the fiber mask**, which you don't need to do, also requires `scipy` and `Pillow`.

To run the macro you also need an up-to-date ImageJ or Fiji (Help › Update ImageJ) and the Chula-RBC-12 dataset.

### 1. Get the project

```
git clone https://github.com/Tommygriso/Imaging_RedBloodCells.git
```

or, on GitHub, **Code › Download ZIP**.

### 2. Add the dataset

Download the dataset from <https://github.com/Chula-PIC-Lab/Chula-RBC-12-Dataset> (**Code › Download ZIP**), extract it and put the folder inside the project, like this:

```
Original Dataset/Chula-RBC-12-Dataset-main/
├── Dataset/    738 .jpg images
└── Label/      one .txt file per image
```

**The folder name.** The script doesn't care about it. The name matters because `.gitignore` excludes `Original Dataset`: under any other name, the 180 MB of images would end up on GitHub at the first `git add`.

**How the script finds the dataset.** It looks for a folder containing `Dataset/` and `Label/`, up to three levels below itself. It only works if there is exactly one such folder. If you keep the dataset somewhere else, pass its path with `--dataset`.

### 3. Split the images into training and test

```
python3 split_dataset.py
```

On Windows: `py split_dataset.py`.

You can launch it from any folder. On a Mac, type `python3 ` and drag the file into the Terminal window. It always creates `split/` next to itself. It prints the path of the dataset it found and a table with the cells of each class in training and test.

**The idea.** We wanted every class to be represented in the same proportion on both sides. At first we thought of a 50/50 split, then chose 75/25 to give the training set more examples, since we only have one dataset for both phases.

**Why a perfect split is impossible.** Cells cannot be moved one by one: an image carries all its cells with it, often of different classes. On top of that, consecutive images almost always come from the same slide. To avoid having the same slide on both sides, the script moves **blocks of 5 consecutive images** (1–5, 6–10, …).

**What the script does:**
1. It keeps only the 621 images that have at least one label, out of 738.
2. It starts from random splits and moves one block at a time, as long as the percentages get closer to 75% for every class. Rare classes count as much as common ones.
3. It **copies** the images and labels into `split/train` and `split/test`. The original dataset is left untouched.

**The result.** With the default seed (42) the split is always the same:
- 449 training images (16,540 labels);
- 172 test images (5,566 labels);
- every class between 73% and 76% in the training set.

The script also writes `split/split.csv` (which side each image went to) and `split/report.txt`.

<details>
<summary>Options of <code>split_dataset.py</code></summary>

| Option | Default | Meaning |
| --- | --- | --- |
| `--dataset "path"` | automatic search | folder that contains `Dataset/` and `Label/` |
| `--out "path"` | `split/` next to the script | output folder |
| `--train 0.75` | 0.75 | fraction of cells in the training set |
| `--block 5` | 5 | consecutive images per block |
| `--seed 42` | 42 | random seed: same seed, same split |
| `--dry-run` | – | computes and prints the split without copying anything |

If `split/` already contains `train` or `test`, the script stops rather than overwrite them. Delete the folder, or use `--out`, to redo the split.

</details>

## The macro

`macros/rbc_pipeline.ijm` processes every image of a folder in four stages:
1. it segments the red blood cells;
2. it links each cell to the haematologist's labels;
3. it computes the size, shape, Fourier and texture descriptors of each cell;
4. it decides which cells are good enough to learn from.

We use the **same macro for training and test**, so the segmentation and the descriptors are identical by construction.

**Leftovers from v2.** You'll still find the words "training macro v2" in the header of the macro and in the title of `discard_summary.txt` (the test one too). Two comments still talk about a "test macro" and about snapped cells being "then discarded". These are leftovers from v2, when the macro ran only on the training set and was called `rbc_training.ijm`. The behaviour is the same.

The `macros/` folder also contains:
- `fiber_mask.png`, the mask of the fiber, which the macro reads by itself;
- `make_fiber_mask.py`, which shows how we made the mask;
- `macro_segmentation.txt`, the reference segmentation macro we started from. It doesn't work on the Chula images (see `CHANGELOG.md`), and we keep it only for reference.

### Running the macro

**1. Start it.** In Fiji choose **Plugins › Macros › Run…** and select `macros/rbc_pipeline.ijm`. Started this way, it finds `fiber_mask.png` by itself. If you run it from the editor instead, it may ask you where the mask is.

**2. Choose the three folders it asks for.** Put the old results somewhere else first (for example in `macro_results/Old results/`).

| Folder | Training | Test |
| --- | --- | --- |
| images | `split/train/Dataset` | `split/test/Dataset` |
| labels | `split/train/Label` | `split/test/Label` |
| results (empty) | `macro_results/train` | `macro_results/test` |

**3. Wait.**
- **How long:** the training set takes between a quarter of an hour and half an hour, depending on the computer, and the test set about a third of that.
- **Progress:** `summary.csv` grows by one row per image, so you can see how far it has got. At the end the Log window says "Done: … images in … minutes".
- **Stopping it:** click on the main Fiji window and press **Esc**. In that case `discard_summary.txt` is not written, because it is only created at the end.

### What it does, for each image

**1. Green channel and flat-field correction.** Red blood cells look red because they absorb green light almost completely. So in the green channel they are much darker than the background, and that is the channel we keep.

The microscope lamp does not light the slide evenly: the image gets darker towards the borders (vignetting). What the camera measures is roughly I(x, y) = i(x, y) · r(x, y):
- i(x, y) is the illumination;
- r(x, y) is the transparency of the sample, about 1 on empty glass and lower where a cell absorbs.

With a picture of an empty slide we would have i directly. We don't have one, so we estimate i with ImageJ's rolling ball (radius 50 px).

Think of the image as a landscape: the bright background is a plateau, the cells are holes in it. A ball wider than a cell rolls over the plateau without falling into the holes, so the surface it touches follows the lamp's light but not the cells.

Dividing the green channel by this estimate gives r. We multiply r by 200 rather than 255, to leave some room for values slightly above 1, and go back to 8 bits. After this the background sits at about 200 in every image. We also keep a copy of this corrected image for the intensity measurements later on.

**2. Segmentation.**
- **Otsu threshold.** It separates the dark cells from the light background.
- **Fill Holes.** Many cells look like doughnuts, because the central pallor is almost as bright as the background. Fill Holes turns them into solid regions.
- **No morphological opening.** It would clean up some noise, but it would also cut off the thin tails of the teardrop cells.
- **Reference size.** We then compute the median area of the objects larger than 200 px, which gives the typical size of a cell in that image.

**3. Separating touching cells.** Objects larger than 1.5 times the median area are treated as clumps, and the watershed is applied only to them.

Why 1.5? Most objects are single cells, with areas around the median. Two cells stuck together can reach up to twice the median. 1.5 sits between the two populations. It is still an arbitrary choice, and macrocytes are the awkward case, since their area falls right in between.

It works reasonably well because the watershed only cuts where there is a narrowing in the shape. A large single cell above the threshold has no narrowing, so it is not cut. Applying the watershed everywhere would instead split some single cells in two.

**4. Final objects.**
- **Area filter.** We keep objects between 0.15 and 3 times the median area. The lower limit is that low so as not to lose the small schistocytes.
- **Edge and fiber.** Objects touching the edge of the image, or the fiber mask in images 1–49, are kept but marked.
- **The cell map.** Each object is painted into a 16-bit "cell map" with grey value equal to its number plus one (0 is the background). Looking up which cell a label falls in then means reading a single pixel. With 16 bits there is room for 65,535 cells per image; 8 bits would stop at 255.

**5. Linking the labels.** For each line of `Label/N.txt` (`x y class`), we read the cell map at that point.
- **One label in a cell:** the cell takes that class.
- **Two or more labels in the same cell:** the segmentation merged real cells, and the cell gets class −2.
- **No label:** the cell keeps class −1.

**Snapped labels.** Some labels fall just outside the cell, because the haematologist clicked on its edge. When a point lands on the background, the macro looks for the nearest cell within 5 px (`SNAP_R`) and links the label to it, marking it as `snapped`.

On pale cells, which are sometimes segmented as open rings, that nearest object can be a fragment. This is why snapped cells are discarded in training. In the test set they count as found, because the segmentation did find something there.

Overall the coordinates agree well with our cells. Labels fall on average about a quarter of a radius from the centre, with a negligible shift of about 2 px upwards.

**6. Discard reason.** Each cell gets one 0/1 column per possible problem. In practice they live in an array of 7 slots per cell, because ImageJ only has one-dimensional arrays. Keeping them as separate flags means a cell with several problems doesn't lose any of them.

The `reason` column holds only the first problem, in the order explained in [Which cells are excluded](#which-cells-are-excluded); it is empty for a good cell. The same order decides the colour of the contour in the `qc` images, which can only show one colour per cell.

**7. Descriptors.** They are measured for all cells, discarded ones included. This lets us show, for example, how a cut contour on the edge distorts the shape. Intensities are measured on the corrected image from step 1, not on the cell map.

**8. Output.**
- **Cell rows:** each goes to `cells_all.csv` and, depending on the reason, also to `cells_good.csv` or `cells_discarded.csv`.
- **Labels:** one row per label in `labels.csv`.
- **Images:** one row per image in `summary.csv`, and an image with coloured contours in `qc/`.
- **At the end:** `discard_summary.txt`.

See [Output files](#output-files) for the columns.

<details>
<summary>The 36 descriptors and how they are computed</summary>

These are the definitions from the course (Lecture 15). Intensities are measured on the corrected green channel, inside the contour of the cell.

| Family | Descriptor | Definition |
| --- | --- | --- |
| Size | Area | number of pixels |
| | Perimeter | contour length (px) |
| | EquivDiam | √(4·Area/π) |
| | Feret, MinFeret | maximum and minimum diameter |
| Shape | Formfactor | 4π·Area / Perimeter² |
| | Roundness | 4·Area / (π·Feret²) |
| | AspectRatio | Feret / MinFeret |
| | Convexity | convex hull perimeter / Perimeter (values just above 1 come from the way ImageJ measures the perimeter; the analysis scripts clip them to 1) |
| | Solidity | Area / convex hull area |
| | Compactness | √(4·Area/π) / Feret |
| Intensity and texture | Mean, StdDev | mean and standard deviation of the grey levels |
| | Skew | histogram skewness (μ₃/σ³) |
| | Roughness | 1 − 1/(1 + σ²), with σ² normalised by (L−1)² = 255² |
| | Uniformity | Σ p(z)² |
| | Entropy | −Σ p(z) log₂ p(z), in bits |
| | CenterRatio | mean intensity of the central region (the contour scaled by 0.5 around the centre: half the size, a quarter of the area) / mean intensity of the cell |
| Fourier | FDp2…FDp8, FDm1…FDm8 | \|a(u)\| / \|a(1)\| for u = 2…8 and u = −1…−8 |
| | FDdev | √(sum of the squares of \|a(u)\|/\|a(1)\| for u = −8…8, u ≠ 0, 1): 0 for a circle |

**Texture descriptors.** These start from the histogram of the grey levels inside the cell. Dividing each count by the number of pixels turns it into a probability distribution p(z): if you pick a random pixel of the cell, p(z) is the probability that its grey level is z.
- **Roughness** grows with the spread of the levels.
- **Uniformity** is high when the cell has only a few tones.
- **Entropy** measures how unpredictable the level of a pixel is.

Together with Mean, StdDev and Skew they tell a smooth, uniform cell apart from a grainy one or one with a hole of pallor in the middle.

**Fourier descriptors.** The contour is resampled at about 1 px steps and read as a complex signal s(k) = x(k) + i·y(k). Then:
- a(0) is dropped (position);
- only the moduli are kept (rotation and starting point);
- everything is divided by |a(1)| (scale);
- if the contour runs the other way round (|a(−1)| > |a(1)|), u and −u are swapped.

</details>

<details>
<summary>Parameters (at the top of the macro)</summary>

| Parameter | Value | Meaning |
| --- | --- | --- |
| `ROLLING` | 50 | rolling ball radius (px), larger than a cell |
| `MIN_OBJ` | 200 | minimum area (px) of the objects used for the median |
| `CLUMP_K` | 1.5 | an object larger than this × median is a clump |
| `AMIN_K`, `AMAX_K` | 0.15 – 3 | accepted area range (× median) |
| `N_HARM` | 8 | Fourier harmonics computed (u = −8…8) |
| `CENTER_SCALE` | 0.5 | size of the central region for CenterRatio |
| `SNAP_R` | 5 | tolerance (px) for a label that falls just outside a cell (0 = none) |
| `FIBER_FIRST`, `FIBER_LAST` | 1 – 49 | images where the fiber mask is applied (number in the file name) |
| `SAVE_QC` | true | save the check images |

</details>

<details>
<summary>How the fiber mask was made</summary>

In images 1–49 there is a long piece of dirt on the optics (we call it "the fiber"). It is as dark as the cells. Where it crosses a cell, the segmentation glues the two together, and both the contour and the intensity of the cell are spoiled.

Recognising it by colour doesn't work, because in those images the cells are grey-blue too. What gives it away is that it doesn't move, while the cells change from one image to the next.

So `make_fiber_mask.py` works like this:
1. It takes the green channel of images 1–49 and normalises each image to its background peak.
2. It computes the median, pixel by pixel, over the 49 images. A given pixel shows background far more often than a cell, because cells are scattered and change position, so the median is the background value. Only the fiber survives.
3. It divides by a wide median filter (41 px), to remove the slow changes in illumination.
4. It keeps the pixels at least 12% darker than their surroundings that belong to long objects (more than 120 px).
5. It closes them, fills the holes and dilates by 2 px to leave some margin.

**Why there are two strips.** The fiber actually moves once: it is in one position in images 1–25 and in another in images 26–49. The mask covers both, so it is a bit generous. In each image it also throws away the cells lying where the fiber is not at that moment. Two separate masks would be a cleaner solution.

</details>

## Which cells are excluded

To build the model we only want cells whose class we are sure of and whose contour really describes that cell. A cell that fails either condition is not an error of the pipeline. It is simply a bad example, and learning from it would teach the model values that the class doesn't actually have.

### Training: discard reasons

A cell can have several problems. The `reason` column shows the first one in this order:

| # | Reason | When | Why we leave it out |
| --- | --- | --- | --- |
| 1 | `unlabeled` | no label in the cell | we don't know what it is: the haematologist didn't label every cell, and there are also platelets, white cells, fragments and debris |
| 2 | `class_10` | labelled "uncategorised" | it is not a cell type but a bin for everything else (overlapping, folded, irregular cells); as a 13th class it would overlap with all the others |
| 3 | `merged` | two or more labels in the same contour | the contour holds more than one cell, so the descriptors describe none of them, and the labels may even disagree |
| 4 | `edge` | the contour touches the edge of the image | the cell is cut by the frame: smaller area, lower formfactor, higher aspect ratio, and a deformation the Fourier descriptors pick up |
| 5 | `fiber` | the contour touches the fiber mask (images 1–49) | the dirt is glued to the cell and spoils its contour and intensity |
| 6 | `snapped` | the label was linked with the 5 px tolerance | on pale cells the linked object may be a fragment |

**The order.** It goes from doubts about the class to doubts about the contour. If we don't know what a cell is, its other problems hardly matter. A snapped label is the mildest doubt, so it comes last.

**Why we keep the snap tolerance anyway.** Without it, those labels would count as cells the segmentation missed, which isn't true.

**What we never discard.** No cell is discarded because of its shape: no circularity filters, no opening. Those would remove exactly the abnormal cells we want to study. The area filter also starts low (0.15 times the median), so that small schistocytes stay in.

### Training and test treat the discards differently

In training we want clean examples. In the test we want to measure the whole pipeline, mistakes included. So the same problem can be handled differently:

| Reason | Training | Test |
| --- | --- | --- |
| unlabeled | discarded | excluded: there is nothing to compare with |
| class 10 | discarded | kept as a control: it should come out "unknown" |
| merged | discarded | counts as a segmentation error ("merged") |
| edge | discarded | excluded: the cell is cut by the frame, not by us |
| fiber | discarded | excluded: a defect of the instrument |
| snapped | discarded | counted as found |
| not found (labels only) | – | counts as a segmentation error ("not found") |

### Test-phase rules

We wrote these rules on 5/12/2026, before applying the model to the test set, and didn't change them after seeing the results.

**1. Snapped labels count as found.** A snapped label lies 1–5 px outside a contour, almost always because the click landed on the edge of the cell, and the segmentation did find an object there. So the object is classified like any other.

If it turns out to be a fragment (which happens with pale cells), it will probably be misclassified, and the mistake shows up as an identification error. In training we discard snapped cells for a different reason: there we need reliable descriptors.

**2. Class 10 is a control.** Uncategorised cells have no right answer, so they stay out of the efficiencies of the 12 classes.

We count how many come out unknown: the more, the better the model recognises things that look like nothing it knows. If they are assigned to a class, they count against that class's purity. Since the model only knows 12 classes and tends to pick the closest one, it's normal for many of them to be assigned anyway.

**3. The unknown threshold is 0.4, the same for every class.** A cell goes to its most probable class, unless that probability is below 0.4, in which case it is unknown. The threshold was chosen on the training set and is stored in `analysis_results/train/logistic_model.json`.

**4. The segmentation is that of v2, without the pale-cell correction.** We tried closing and filling each piece of the open rings separately. It improved the results by only about half a point, which wasn't worth the extra complexity. The pale cells we lose remain a known limitation.

In short, each test label of classes 0–12 is counted like this:

| What happens to the label | How it counts |
| --- | --- |
| its cell touches the edge or the fiber | excluded |
| it falls in no cell, not even within 5 px | **not found** (segmentation error) |
| its cell contains other labels too | **merged** (segmentation error) |
| anything else, snapped included | **found**: the model classifies the cell (right class, wrong class or unknown) |

Cells found without any label can't be judged and are left out.

## Logistic regression

**How to run it.** The three scripts in `analysis/` are run from the main folder, in this order, because each one uses what the previous one wrote:

```
python3 analysis/logistic_regression.py   # builds the model on the training set
python3 analysis/evaluate_test.py         # applies it to the test set (macro_results/test)
python3 analysis/plot_test_results.py     # draws the figures of the test results
```

They read `macro_results/train` and `macro_results/test`, which are already in the repository. The first takes about a minute, the others a few seconds.

**The idea.** Picture each cell as a point in a 30-dimensional space, one axis per descriptor. For each class the model defines a score, a weighted sum of the descriptors:

score_c = b_c + w_c,1·z_1 + w_c,2·z_2 + … + w_c,30·z_30

With only two descriptors it is easy to see.
- **One class:** its score is a tilted plane above the floor where the cells live. The weights set the slope of the plane along each axis, and b sets its height at the origin.
- **Several classes:** each has its own plane, and a cell goes to the class whose plane is highest above it.
- **The boundaries:** where two planes cross, the two classes are tied. Projected onto the floor, these crossings are straight lines that cut the space into regions, one per class.

With 30 descriptors the lines become hyperplanes, but the logic is the same.

**Compared with fixed ranges.** This is what we gained over our first idea, giving each class a range on each descriptor. Ranges cut the space into boxes with walls parallel to the axes. The logistic boundaries can be slanted, so one descriptor can make up for another.

Here is a toy example with made-up numbers. Suppose a teardrop cell is a bit stubby (aspect ratio z = +0.8) but has a perfect tail (FDdev z = +2.2).
- **With ranges:** a rule like "both above +1.0" throws it out.
- **With the model:** weights of, say, +1.5 and +1.8 and a constant of −1.0 give a score of −1.0 + 1.5·0.8 + 1.8·2.2 = 4.16. The strong tail makes up for the stubby shape, and the cell is recognised.

**The steps:**

1. **Same scale for every descriptor.** Area is in hundreds of pixels while Convexity is close to 1, so each descriptor is standardised: z = (value − mean) / standard deviation, using the mean and standard deviation of the training set.
   - **The 30 descriptors:** all those computed by the macro except Perimeter, EquivDiam, Feret and MinFeret. Those grow together with the area and would only add redundancy.
   - **Convexity** is clipped to 1 first, here and in the test.
2. **Scores to probabilities.** The softmax function turns the 12 scores into probabilities: p_c = exp(score_c) / Σ_k exp(score_k).
   - It keeps the order: the highest plane gets the highest probability, and the probabilities add up to 1.
   - It also gives the scores a meaning: if one class beats another by 1 point, it is e ≈ 2.7 times more likely; by 3 points, about 20 times.
3. **Assignment.** The cell goes to the most probable class. If even that probability is below the threshold, the model refuses to guess and the cell is **unknown**. These cells sit close to the boundaries, where several classes are almost tied.

**Learning the weights.** We start with all weights at zero: every plane is flat and every class has the same probability, 1/12. Then, 3000 times, the script does three things:
1. It classifies all the training cells with the current weights.
2. It measures how far the probabilities are from the haematologist's answers. This is the cross-entropy, the average of −log(probability given to the right class).
3. It nudges the weights in the direction that reduces the error, using the Adam method.

Two details matter here.
- **Every class weighs the same.** Normal cells are far more numerous than the others, and otherwise the model would learn to call almost everything normal.
- **A small L2 penalty on the weights.** It keeps them from blowing up and makes the model more stable.

**Choosing the unknown threshold.** A higher threshold leaves more cells unknown: purity goes up, efficiency goes down. The script tries 0, 0.3, 0.4, 0.5, 0.6 and 0.7 and keeps the one with the best mean F1 on the training set. That is 0.4, with F1 0.693 against 0.691 at 0.3. The comparison is in `threshold_choice.txt`.

**Reading the weights.** A weight says how much the score of a class rises when the descriptor rises by one standard deviation.
- **Positive weight:** high values push towards the class (Area for macrocytes).
- **Negative weight:** they push away from it (Area for microcytes).
- **Near zero:** the descriptor hardly matters for that class.

We tried to drop correlated descriptors, but some correlation is left. In those cases the weight gets split between them, sometimes with opposite signs, so they should be read together.

**Checking before the test.** `training_performance.txt` gives two estimates:
- **On the training cells themselves.** This is optimistic, since the model is judged on what it learned from.
- **On unseen slides.** The training images are split into 5 parts (in blocks of 5 consecutive images). Everything is redone on 4 parts and tested on the fifth, in turn.

These numbers are only an indication; the real results are those on the test set. `logistic_model.json` holds everything needed to apply the model: means, standard deviations, weights, constants and threshold.

**Strengths and limits.** The model uses all the descriptors together, stays readable as a table of weights, and can say "I don't know". On the other hand:
- the rule is a weighted sum rather than something like "Area between a and b";
- correlated descriptors are hard to read one at a time;
- the boundaries are straight, so a more flexible method could probably do a little better.

## Evaluation on the test set

`analysis/evaluate_test.py` applies the model to the test set without learning anything from it:
1. It reads the model and the descriptors of the test cells (`macro_results/test/cells_all.csv`).
2. It standardises them with the means and standard deviations **of the training set**, then assigns each cell to the most probable class or to unknown.
3. Only at the end does it look at the labels (`macro_results/test/labels.csv`) and count, following the [test-phase rules](#test-phase-rules).

For each class we add up the counts of all the test images, instead of averaging per-image percentages:

| Measure | What it is |
| --- | --- |
| Segmentation efficiency | labels found (and not merged) / labels evaluated (those on edge or fiber cells excluded) |
| Identification efficiency | cells assigned to the right class / cells found |
| Total efficiency | the product of the two: cells assigned to the right class / labelled cells |
| Purity | of the labelled cells the model assigned to a class (class 10 included), how many really belong to it |
| Migration matrix | rows = true class, columns = assigned class, plus "unknown", "not found" and "merged" |

For example, if class 8 has 20 cells and 15 are assigned correctly, row 8 of the matrix tells you where the other 5 went: how many were not found, how many were merged, how many are unknown, and which classes took the rest.

## Output files

The `.csv` files open in Excel, Numbers or pandas. If your Excel uses the decimal comma, import them with **Data › From Text/CSV**, choosing comma as separator and dot as decimal point.

### Macro results (`macro_results/train`, `macro_results/test`)

`macro_results/train/` holds the macro output on the 449 training images, and its `cells_good.csv` is what the model is built on. `macro_results/test/` holds the output of the same macro on the 172 test images.

In the test set only `cells_all.csv` and `labels.csv` are used. The other files follow the training rules. The labels excluded in the test are counted in `analysis_results/test/test_summary.txt`.

| File | What's in it | What it is for |
| --- | --- | --- |
| `cells_good.csv` | the good cells | building the model and studying the descriptors |
| `cells_discarded.csv` | the discarded cells, with the reason | seeing what gets thrown away and why |
| `cells_all.csv` | all the segmented cells | both of the above; in the test set, the file that gets classified |
| `labels.csv` | one row per Chula label | counts per class and, in the test set, the comparison with the labels |
| `summary.csv` | one row per image | checking an image that looks odd |
| `discard_summary.txt` | how many cells are discarded and why, in total and per class | the numbers for the report (training only) |
| `qc/` | images with coloured contours | checking by eye |

<details>
<summary><code>cells_all.csv</code>, <code>cells_good.csv</code>, <code>cells_discarded.csv</code> (one row per cell)</summary>

| Column | Meaning |
| --- | --- |
| `image` | image number |
| `cell` | number of the object in the image (the same as in `labels.csv` and in the `qc` images) |
| `class` | Chula class (0–12); −1 = no label, −2 = two or more labels (merged cells) |
| `reason` | first discard reason, empty for good cells |
| `unlabeled`, `class_10`, `merged`, `edge`, `fiber`, `snapped` | 1 if the cell has that problem (a cell can have several) |
| `X`, `Y` | centroid (px) |
| `Area`, `Perimeter`, `EquivDiam`, `Feret`, `MinFeret` | size (px) |
| `Formfactor`, `Roundness`, `AspectRatio`, `Convexity`, `Solidity`, `Compactness` | shape |
| `Mean`, `StdDev`, `Skew`, `Roughness`, `Uniformity`, `Entropy`, `CenterRatio` | intensity and texture on the corrected green channel (background ≈ 200) |
| `FDdev` | overall Fourier deviation from a circle (0 = circle) |
| `FDp2` … `FDp8` | \|a(u)\|/\|a(1)\| for u = 2…8 |
| `FDm1` … `FDm8` | \|a(−u)\|/\|a(1)\| for u = 1…8 (`FDm1` measures the elliptical elongation) |

</details>

<details>
<summary><code>labels.csv</code> (one row per Chula label)</summary>

| Column | Meaning |
| --- | --- |
| `image` | image number |
| `x`, `y` | position of the label (px) |
| `class` | Chula class |
| `outcome` | `found`, `merged`, `edge` or `not_found` (see below) |
| `reason` | `good`, `not_found`, or the discard reason of the cell it falls in |
| `cell` | the cell it falls in (empty if not found) |
| `snapped` | 1 if it was linked with the 5 px tolerance |

| `outcome` | Meaning |
| --- | --- |
| `found` | in a cell with no other label, not on the edge |
| `merged` | in a cell that also holds other labels, not on the edge |
| `edge` | in a cell that touches the edge (even with other labels) |
| `not_found` | in no cell, not even within 5 px: missed by the segmentation |

**Consistency check:** there are as many labels with `reason` = `good` as there are rows in `cells_good.csv`.

**Snapped labels** take the outcome of the cell they are linked to (usually `found`).

**In the test set** `evaluate_test.py` doesn't use `outcome` or `reason`. It looks up the linked cell in `cells_all.csv` and checks its `edge`, `fiber` and `merged` columns.

</details>

<details>
<summary><code>summary.csv</code> (one row per image)</summary>

| Column | Meaning |
| --- | --- |
| `image` | image number |
| `bg_peak_green` | peak of the green histogram before the correction (the background) |
| `otsu_threshold` | Otsu threshold, on the corrected image |
| `median_area_px` | median area of the objects (used only for the filters) |
| `n_cells` | segmented objects, edge ones included |
| `n_good`, `n_discarded` | good and discarded cells |
| `n_cells_edge`, `n_cells_fiber` | objects touching the edge and the fiber |
| `fiber_image` | 1 if the fiber mask was applied |
| `n_labels` | labels in the image |
| `n_found`, `n_merged`, `n_edge`, `n_not_found` | labels per `outcome` |

</details>

<details>
<summary><code>discard_summary.txt</code> and the <code>qc/</code> images</summary>

`discard_summary.txt` is written at the end of the run. After a header (date, number of images, image folder) it has three parts.
1. **Segmented cells.** How many have no label, and how many of the labelled ones are good or discarded for each reason. Each cell is counted once, under its first reason. Below that, how many cells have each problem, alone or together with others.
2. **Chula labels per class.** For each class, how many labels end up in a good cell, how many are not found, and how many end up in a discarded cell (per reason). First as counts, then as percentages.
3. **Notes** on reading the tables.

The `qc/` images show the original picture with the contours found and the number of each object. The colour is that of the first discard reason:

| Colour | Meaning |
| --- | --- |
| green | good cell |
| yellow | unlabeled |
| white | class 10 |
| magenta | merged cells (several labels in one contour) |
| blue | touches the edge |
| cyan | touches the fiber; in images 1–49 the outline of the mask is drawn in cyan too |
| orange | label linked with the tolerance (`snapped`) |
| red circle | label not found by the segmentation |
| orange circle | position of a snapped label |

</details>

### Analysis results (`analysis_results/train`, `analysis_results/test`)

<details>
<summary>What <code>logistic_regression.py</code> writes (<code>analysis_results/train/</code>)</summary>

| File | What's in it |
| --- | --- |
| `logistic_model.json` | means, standard deviations, weights, constants and threshold: **the model applied to the test set** |
| `top_descriptors_per_class.txt` | the strongest weights for each class |
| `weights_per_class.csv` | all the weights, class by descriptor |
| `threshold_choice.txt` | why the unknown threshold is 0.4 |
| `training_performance.txt` | efficiency and purity on the training set and on unseen slides, and the training migration matrix (only an indication) |

This script draws no figures.

</details>

<details>
<summary>What <code>evaluate_test.py</code> writes (<code>analysis_results/test/</code>): the results of the project</summary>

| File | What's in it |
| --- | --- |
| `per_label_results.csv` | one row per label: position, true class, outcome, assigned class and its probability, probability of the true class, second choice and its probability, snapped. Outcomes: `correct`, `wrong class`, `unknown`, `not found`, `merged`, `excluded (edge)`, `excluded (fiber)` and, for class 10, `class 10 assigned to a class` |
| `test_performance.csv` | per class: segmentation, identification and total efficiency, purity |
| `migration_matrix.csv` | rows = true class (plus class 10 as a control); columns = assigned class, "unknown", "not found", "merged" |
| `test_summary.txt` | all of the above in readable form, plus the checks on class 10 and on the probabilities |

</details>

## Reading the figures

The four figures in `analysis_results/test/figures/` are drawn by `python3 analysis/plot_test_results.py`, after `evaluate_test.py`. They all refer to the test set. Excluded labels (edge or fiber) don't appear. Class 10 doesn't either, since it is only a control; its numbers are in `test_summary.txt`.

<details>
<summary>1. Migration matrix (<code>1_migration_matrix.png</code>)</summary>

This is a confusion matrix: where the labels of each class end up.
- **Rows** are the true class.
- **Columns** left of the black line are the class assigned by the model. To the right there are the outcomes without a class: **unknown** (no class reached 0.4), **not found** and **merged**.
- **The numbers** are label counts; empty cells mean 0.
- **The totals** are in the "Total (true)" column and the "Total assigned" row.

The colour shows the fraction of the row, not the count. That way a small class like Teardrop (75 labels) reads the same as Normal (1,519). With colour tied to counts, the normal cells would wash out everything else.

How to read it:
- **The bold diagonal** holds the right answers. Divided by the row total it gives the total efficiency. Divided by the column total it gives roughly the purity (the exact purity in `test_performance.csv` also counts the class 10 cells assigned to the class, which aren't shown here).
- **A large number off the diagonal is a confusion.** For instance, 171 target cells were taken for stomatocytes.
- **Confusions that go both ways** (Elliptocyte ↔ Ovalocyte, Target cell ↔ Stomatocyte) mark pairs of classes the model struggles to separate.
- **The unknown column** shows how often the model wouldn't commit.

The same numbers are in `migration_matrix.csv`.

</details>

<details>
<summary>2. Total efficiency and purity (<code>2_efficiency_purity.png</code>)</summary>

Two bars per class.
- **Blue, total efficiency:** of the labels of the class, how many were found and assigned correctly.
- **Orange, purity:** of the cells the model put in that class, how many really belonged there.

The vertical lines are the averages over the 12 classes (dashed for efficiency, dotted for purity). Classes are sorted from best to worst efficiency.

The two measures tell different stories.
- **High efficiency, low purity** (Macrocyte, Microcyte): the model finds most of these cells (91% and 71%) but also puts many other cells in the same class. Small classes lose purity easily, because a few mistakes from the big classes are enough.
- **Low efficiency, high purity** (Normal, Target cell): the model misses many of them, but when it says "normal" or "target cell" it is usually right (87% and 72%).

Segmentation efficiency isn't shown because it is between 96% and 100% everywhere (99.1% on average); it is in `test_summary.txt`.

</details>

<details>
<summary>3. Error reasons (<code>3_error_breakdown.png</code>)</summary>

For each class, how the labels **not** assigned correctly are split. The length of the bar is the share of errors (100% minus the total efficiency), and classes are sorted from the one with the most errors. The pieces, as a percentage of the labels of the class, are:
- **blue:** the most common wrong class;
- **orange:** the second most common wrong class (names are written inside when they fit);
- **teal:** all other wrong classes;
- **grey:** unknown;
- **yellow:** segmentation errors (not found or merged).

It answers the question "what goes wrong with this class?".
- **A big blue piece** means one dominant confusion (Target cell → Stomatocyte, Elliptocyte → Ovalocyte).
- **A big grey piece** means the model stays undecided (Normal).
- **The yellow piece** is almost always tiny: the segmentation is not the problem.

When a name doesn't fit in the bar, look at the same row of the migration matrix.

</details>

<details>
<summary>4. Descriptors behind the confusions (<code>4_confusion_descriptors.png</code>)</summary>

One panel per class, about its most common confusion. The title reads "true class → class assigned instead", with how many cells and what share of the class. The panel shows the 5 descriptors that counted most in those mistakes.

**Where the numbers come from.** Take a cell of class A that ended up in class B. The gap between the scores of B and A splits exactly into a constant (b_B − b_A) plus one term per descriptor: (weight for B − weight for A) × standardised value. If we compare with a typical class-A cell of the training set, the constant cancels out. Each bar is then the average, over the A cells that went to B, of:

(weight for B − weight for A) × (value − value of the typical A cell)

In words: compared with an ordinary A cell, how much did this descriptor push these cells towards B?
- **Orange bars to the right:** the descriptor looked like the wrong class and pushed the cell towards it.
- **Blue bars to the left:** the descriptor pulled towards the right class, but not enough.

The units are points of score, so compare the bars within a panel: +3 weighs three times +1.

**Summed bars.** Some descriptors are nearly identical (Spearman correlation of at least 0.9 in absolute value on the good training cells). The model splits the weight between them almost at random, sometimes with opposite signs, so their bars are added up (the list is in the note at the bottom of the figure):
- **Elongation:** AspectRatio, Roundness, Compactness, FDm1 and FDdev;
- **StdDev / Roughness**;
- **Uniformity / Entropy**.

Two examples:
- **Elliptocyte → Ovalocyte:** the longest bar is Elongation. These elliptocytes are less elongated than usual and actually have the shape of an ovalocyte. Some are probably borderline for the haematologist too.
- **Spherocyte → Normal:** the longest bar is CenterRatio. These spherocytes show a central pallor, which a typical spherocyte doesn't have, so they look normal.

Some confusions involve only a handful of cells (Macrocyte, Microcyte and Teardrop have 5 each, Burr cell 8). Those bars are averages over very few cells, so don't read too much into them. The numbers are also in `4_confusion_descriptors.csv`.

</details>

## Macro steps

`macro_steps/` shows the main macro one step at a time, on two example images, for the figures and numbers of the report. The idea and the first version came from a team member; this is the cleaned-up and checked version.

To run it, choose **Plugins › Macros › Run…** → `macro_steps/run_all.ijm` in Fiji. It runs all 7 steps in a few seconds without asking anything; you can also run a single `step_N/step_N.ijm`.
- **Output:** each step writes its images and a text file of values to `step_N/output/` (already in the repository).
- **Folder position:** it must stay next to `macros/`, because the steps read `macros/fiber_mask.png`. Run from the Fiji editor, a step may ask once where `macro_steps` is.

The two images in `images/` come from the training set, with their labels.
- **Image 22** is tidy and shows almost every case: different cell types, central pallors, clumps, cells on the edge, the fiber and a class 10 cell.
- **Image 27** is more crowded and shows everything, including merged cells, snapped labels and labels that were not found.

To try another image, copy its `.jpg` and `.txt` into `images/`.

<details>
<summary>What each step shows</summary>

Each step also writes `<n>_stepN_info.txt` (where `<n>` is the image number), with lines like `key = value (explanation)`.

| Step | Technique | Images and files | Main values |
| --- | --- | --- | --- |
| 1 | **Green channel and flat-field**: the rolling ball (50 px) estimates the background, then green / background × 200 | `1a_green_channel`, `1b_background`, `1b_background_stretched` (same with more contrast, to see the illumination), `1c_flat_field`, `1d_histograms` (before and after), `_histograms.csv` | background peak before and after (about 200), how uneven the illumination is |
| 2 | **Otsu and Fill Holes** | `2a_threshold_histogram`, `2b_otsu_threshold`, `2c_fill_holes`, `2d_filled_holes` (pixels added by Fill Holes in red) | threshold, pixels before and after Fill Holes, median area |
| 3 | **Watershed only on clumps** (objects above 1.5 × median) | `3a_single_objects`, `3b_clumps_before_ws`, `3c_clumps_after_ws`, `3d_final_mask`, `3e_watershed_cuts` (clumps yellow, cuts red) | clump threshold, clumps and pieces after the watershed |
| 4 | **Area filter, edge and fiber** | `4_final_objects`: green kept, blue on the edge, cyan on the fiber (thin outline = mask), red removed by the area filter | area range, objects kept and removed, on the edge, on the fiber |
| 5 | **Linking the labels** | `5_label_matching`: green outline 1 label, yellow none, magenta more than one; cyan dot inside, orange circle snapped, red circle not found. `_labels.csv`: one row per label | direct, snapped and not-found labels |
| 6 | **Discard reason** | `6_discard_reason` (same colours as the `qc` images), `_discard_reasons.csv` | good and discarded cells per reason |
| 7 | **Descriptors** | `7_examples` (one good cell per class present, enlarged 4×), `7_cell<id>_<class>` (each tile alone), `_descriptors.csv` (all cells, like `cells_all.csv`) | the descriptors of the example cells, with the formulas |

**Colours in step 7:**
- green: the contour (Area, Perimeter, Formfactor);
- orange: the Feret diameter (Roundness, AspectRatio, Compactness);
- yellow: the convex hull (Convexity, Solidity);
- magenta: the central region (CenterRatio);
- cyan: the contour rebuilt from the first 8 Fourier harmonics.

On regular cells the contour, the hull and the Fourier reconstruction almost overlap. On irregular ones, like the schistocyte in image 27, they come apart.

The "stretched" background in step 1 looks like it has steps. This is because the estimated background spans only a few grey levels (128 to 142 for image 22), and each step is one level.

</details>

**Staying in line with the main macro.** Each step ends with a block of SHARED FUNCTIONS, the same in all seven. It is copied from `macros/rbc_pipeline.ijm`, with the same parameters, settings and order; the steps only add the saving and counting.

`python3 macro_steps/verify.py` compares the step outputs with the macro results in `macro_results/train/`:
- the background peak, threshold, median area and cell counts;
- every label;
- every cell, with all 36 descriptors.

Right now everything matches for both images. If you change the main macro, you need to:
1. update the shared block in all seven steps;
2. run the steps and the macro again;
3. run `verify.py` to check.

## Choice of the descriptors

Before building the model we wrote down which descriptors we expected to matter for each class. These were hypotheses, not rules: the model learned its weights directly from the data (see [Results](#results) for what actually counts).

**Why the contour isn't enough.** Normal cells, macrocytes, microcytes, spherocytes, target cells and hypochromic cells all have an almost round contour. So we combine three kinds of information, all measured on the corrected green channel:

1. **Size.** We use the area in pixels. All images were taken at 1000x with the same microscope, so pixels are comparable across images.

   An early draft normalised the area by the median of each image. We dropped it, because slides are collected by type: in a macrocyte image the median is about 1640 px, in a normal one about 1180 px. Normalised per image, a macrocyte surrounded by macrocytes would look normal.
2. **Contour shape.** Formfactor, roundness, compactness, aspect ratio, solidity, convexity and the Fourier descriptors.
3. **Intensity and texture inside the cell.** Mean, standard deviation, uniformity, entropy, skew, roughness and CenterRatio. The central pallor is brighter, and the rim is darker where the cell is thicker.

**Where the Fourier descriptors help.** They don't depend on position, rotation, starting point or scale.
- **Teardrops:** the tail breaks the symmetry and raises harmonics 2–5, as long as the segmentation doesn't cut the tail off.
- **Ovalocytes and elliptocytes:** they separate a regular elongation (\|a(−1)\|/\|a(1)\|) from a lopsided teardrop.
- **Burr cells:** the spiky contour moves energy to the high harmonics.
- **Schistocytes:** irregular fragments have spectra unlike both circles and ellipses.

**Where they don't help.** Because they ignore scale, they can't tell normal cells from macrocytes and microcytes (the area does that). They also can't see the difference between target cells, hypochromic cells and spherocytes, which is inside the cell.

<details>
<summary>What we expected for each class</summary>

Class 10 is left out, since it has no typical shape by definition.

| Class | What it looks like | Shape and Fourier | Intensity and texture |
| --- | --- | --- | --- |
| 0 Normal | round disc with a balanced central pallor | high formfactor, roundness and compactness; AR ≈ 1; high solidity and convexity; low harmonics beyond a(1) | intermediate mean, standard deviation and entropy |
| 1 Macrocyte, 2 Microcyte | larger or smaller than normal | area and equivalent diameter; regular shape; Fourier can't see size | similar to normal |
| 3 Spherocyte | more compact, little or no pallor | very high formfactor, compactness and solidity; AR ≈ 1; often smaller | darker mean, low internal standard deviation |
| 4 Target cell, 11 Hypochromia | ring or wide pallor inside an almost round contour | the contour alone isn't enough | mean, standard deviation, uniformity, entropy, skew and CenterRatio decide |
| 5 Stomatocyte | elongated, mouth-like slit in the middle | solidity and convexity may drop if the slit reaches the edge of the mask | strong internal variation: high standard deviation, entropy and skew |
| 6 Ovalocyte | oval, no tip | AR > 1, low roundness; high \|a(−1)\|/\|a(1)\|, low asymmetry harmonics | like normal |
| 12 Elliptocyte | longer and more regular than an ovalocyte | very high AR, very low roundness, very high \|a(−1)\|/\|a(1)\|; high solidity | like normal; pallor may be barely visible |
| 7 Teardrop | round body with a tail | high AR; solidity and convexity slightly lower; high harmonics 2–5 and FDdev | dense head, lighter tail (no opening, or the tail is lost) |
| 8 Burr cell | jagged contour with small spikes | low convexity and formfactor; high harmonics 4–8 | like normal: the difference is in the contour |
| 9 Schistocyte | irregular fragment | small area; low, irregular solidity, convexity and roundness; irregular spectrum | variable |

Two pairs we expected to be tricky.
- **Microcytes and spherocytes** both look "small and round". The microcyte keeps its central pallor, while the spherocyte is more compact and uniform inside. Area, roundness, internal standard deviation, entropy and CenterRatio should separate them.
- **Macrocytes, hypochromic cells and target cells** are all round.
  - The macrocyte is simply bigger.
  - The hypochromic cell is paler, with a wide pallor and little contrast.
  - The target cell has a dark centre, a light ring and a dark rim, so its grey levels are more spread out.

</details>

<details>
<summary>Expected values per class (guesses made before looking at the data)</summary>

Area is given relative to A_norm, the median area of the normal training cells. Mean is on the corrected green channel (background ≈ 200).

| Class | Area / A_norm | Formfactor | Roundness | AR | Solidity | Fourier |
| --- | --- | --- | --- | --- | --- | --- |
| Normal | 0.8–1.2 | 0.85–0.95 | 0.85–0.98 | 1.0–1.15 | 0.95–0.99 | minimal FDdev, a(1) dominates |
| Macrocyte | > 1.3–1.5 | 0.80–0.95 | 0.80–0.95 | 1.0–1.2 | 0.93–0.98 | low, as for normal |
| Microcyte | < 0.7 | 0.80–0.95 | 0.80–0.95 | 1.0–1.2 | 0.93–0.98 | low, as for normal |
| Spherocyte | 0.6–0.9 | 0.90–0.98 | 0.90–0.98 | 1.0–1.1 | 0.96–0.99 | very low |
| Target cell, hypochromia | 0.9–1.3 | 0.80–0.95 | 0.80–0.95 | 1.0–1.2 | 0.94–0.98 | low |
| Stomatocyte | 0.8–1.2 | 0.70–0.90 | 0.75–0.92 | 1.05–1.3 | 0.85–0.96 | medium-low |
| Ovalocyte | 0.9–1.3 | 0.65–0.85 | 0.45–0.70 | 1.4–2.2 | 0.94–0.98 | high \|a(−1)\|/\|a(1)\|, low higher harmonics |
| Elliptocyte | 0.9–1.3 | 0.55–0.80 | 0.30–0.55 | 1.8–3.0 | 0.95–0.98 | very high \|a(−1)\|/\|a(1)\| |
| Teardrop | 0.8–1.3 | 0.50–0.78 | 0.45–0.72 | 1.4–2.2 | 0.86–0.94 | high harmonics 2–5 and FDdev |
| Burr cell | 0.8–1.2 | 0.35–0.70 | 0.70–0.95 | 1.1–1.4 | 0.65–0.88 | very high harmonics 4–8 and FDdev |
| Schistocyte | < 0.6–0.7 | 0.35–0.70 | 0.35–0.80 | > 1.5 | 0.65–0.88 | irregular spectrum, high FDdev |

| Class | Mean | Internal standard deviation | Entropy / uniformity |
| --- | --- | --- | --- |
| Normal | intermediate (≈ 130–160) | medium (pallor present) | intermediate |
| Macrocyte, microcyte | like normal | medium | intermediate |
| Spherocyte | low (< 130), no pallor | low (uniform inside) | lower entropy, higher uniformity |
| Target cell | intermediate | high (dark centre, light ring, dark rim) | high entropy |
| Hypochromia | high (> 155–175) | medium or low (washed out) | high uniformity |
| Stomatocyte | intermediate or high (light slit) | high (slit against rim) | high entropy |
| Ovalocyte, elliptocyte | like normal | medium | intermediate |
| Teardrop | intermediate (dense head, lighter tail) | medium | intermediate |
| Burr cell | intermediate | medium | intermediate |
| Schistocyte | dark or variable | low or medium | variable |

</details>

## Known limitations

The segmentation is good but not perfect, and looking through the `qc` images you'll run into these cases:

- **Pale cells.** Very pale target and hypochromic cells are sometimes segmented as C-shaped open rings or in pieces.
- **Teardrop tails.** The tip of a teardrop tail is lighter than the body and can fall above the threshold, so it gets lost.
- **Clumps the watershed misses.** Strongly overlapping cells can stay below 1.5 times the median area, or have too shallow a narrowing, so they are never split.
- **Single cells cut in two.** A cell touching another can end up in a clump and be cut by the watershed.
- **Fragments stuck to a cell.** A small fragment attached to a cell doesn't push it over the clump threshold, so the watershed never sees it. If the cell has a label, it ends up among the good cells with a slightly wrong perimeter, circularity and Fourier spectrum.
- **Merged cells with one label.** Two cells merged into one contour with only one label can't be detected from the labels, and stay among the good (or unlabeled) cells.
- **Objects that are not red blood cells.** White cells, platelets, debris and scale bars get segmented too. They have no label, so they stay out of the analysis.

## Chula-RBC-12 classes

| Class | Type | Class | Type |
| --- | --- | --- | --- |
| 0 | Normal | 7 | Teardrop (dacrocyte) |
| 1 | Macrocyte | 8 | Burr cell |
| 2 | Microcyte | 9 | Schistocyte |
| 3 | Spherocyte | 10 | Uncategorised (left out of training; a control in the test set) |
| 4 | Target cell | 11 | Hypochromia |
| 5 | Stomatocyte | 12 | Elliptocyte |
| 6 | Ovalocyte | | |

## Team

Michele, Rebecca, Anna, Caterina, Tommaso, Sofia, Lisa, Lorenzo, Ivan, Mila.

## References

- Dataset: Chula-RBC-12, Chula PIC Lab, MIT licence – <https://github.com/Chula-PIC-Lab/Chula-RBC-12-Dataset>
- K. Naruenatthanaset, T. H. Chalidabhongse, D. Palasuwan, N. Anantrasirichai, A. Palasuwan, *Red Blood Cell Segmentation with Overlapping Cell Separation and Classification on Imbalanced Dataset*, 2021, arXiv:2012.01321 – <https://arxiv.org/abs/2012.01321>
