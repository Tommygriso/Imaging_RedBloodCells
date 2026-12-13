# Changelog

This file tells how the project evolved: what each version did, what we learned from it and why we moved on.

**Tags and releases.** Every version has a tag on GitHub (`v1`, `v2`, …). From the repository page, open the branch menu and the *Tags* tab to download the project as it was at that point.

**How we work.** We have always worked in the same folder, fixing things as we went. When something important changed, such as a new macro, we added a section here and tagged the new version once it was pushed.

**Old results.** These stayed on the computer of whoever produced them, in `macro_results/Old results/` (`results/Old results/` before v3.1), and never went on GitHub. The check images needed for the report are attached as zip files to the release of their version.

## Before v1: what didn't work

**The reference macro.** We started from the reference segmentation macro (`macros/macro_segmentation.txt`), but it doesn't work on the Chula images: the threshold goes the wrong way and its criteria were made for other pictures.

**Circularity filter and opening.** They cleaned up the noise, but they also cut the tails of the teardrop cells and removed the small schistocytes. We dropped them, because these are exactly the abnormal cells we want to study.

**"Mean − 4σ" threshold.** It picked up the halos around the cells, so we replaced it with Otsu on the flat-field corrected image.

**The split.** At first we had planned a 50/50 split between training and test. Since we have only one dataset for both phases, we decided to favour the training set and aim at 75/25 for every class.

## v1: first training macro (2 December 2026)

**The split.** `split_dataset.py` splits the 621 labelled images into training (449) and test (172). It moves blocks of 5 consecutive images, so that a slide doesn't end up on both sides, and every class ends up between 73% and 76% in the training set.

**The macro.** It is the one now in `macros/rbc_pipeline.ijm`. It works on the green channel with flat-field correction, Otsu threshold and hole filling. It applies the watershed only to clumps and keeps objects between 0.15 and 3 times the median area. Then it links the Chula labels to the cells and computes the descriptors of the cells that don't touch the edge.

**What happened to the 16,540 training labels:**

| Label outcome | Labels | % |
|---|---:|---:|
| found | 15,040 | 90.9 |
| on a cell at the edge | 925 | 5.6 |
| not found | 366 | 2.2 |
| merged with another cell | 209 | 1.3 |

These results were in `results/train` at the time. Today the `.csv` files can be recovered from the `v1` tag, and a full copy with the `qc` images is in `Old results/train 1°try`.

**What we learned:**
- **Labels just outside the cell.** Some labels fall a few pixels outside the cell, because the haematologist clicked on its edge. We added a 5 px tolerance (the `snapped` column), but this version was never run. Looking at the cases, a snapped label sometimes lands on a fragment, so from v2 onwards snapped cells are discarded in training.
- **The fiber.** In images 1–49 a piece of dirt on the optics overlaps the cells and spoils their contour. The cells it touches must be excluded.
- **Class 10.** This is the "uncategorised" class: mostly overlapping, folded or irregular cells. It has no common shape, so it can't be learned, and we leave it out of training.
- **Cells on the edge.** We also want their descriptors, to show in the report why they are thrown away.
- **Counting the discards.** For the report we needed to separate good cells from discarded ones, and count the discards by reason and by class.

**Problems we knew about and left for later:**
- some very pale target and hypochromic cells are segmented as open rings;
- the watershed sometimes splits a single cell in two;
- two merged cells with only one label can't be detected from the labels.

## v2: good and discarded cells (3 December 2026)

We ran the v2 macro on all 449 training images (about half an hour).

**The labels.** Of the 16,540 labels, 14,746 (89.2%) end up in a good cell. The others are in:
- class 10 cells (0.5%);
- merged cells (1.7%);
- cells on the edge (5.8%);
- cells on the fiber (1.2%);
- snapped cells (0.7%);
- or they were not found at all (1.0%).

The breakdown by class is in `macro_results/train/discard_summary.txt`.

**What changed in the macro:**
- **Cell files.** It writes three of them, `cells_all.csv`, `cells_good.csv` and `cells_discarded.csv`, with the reason for each discard.
- **Summary.** It writes a summary of the discards, in total and by class.
- **Edge cells.** It also computes the descriptors of the cells on the edge.
- **The fiber.** It handles it with a fixed mask, `macros/fiber_mask.png`, made by `macros/make_fiber_mask.py`. The script takes the pixel-by-pixel median of images 1–49, so the cells disappear and only the dirt is left.

We also wrote down the reasons behind each discard. They are now in the README, under "Which cells are excluded".

## After v2: two methods side by side (3–4 December 2026)

To recognise the classes from the good training cells, we tried two approaches and kept them both in `analysis/` for a day.
- **The range method**, proposed by the team: for each class, an interval on a few descriptors plus the area.
- **Logistic regression:** for each class, a score that is a weighted sum of all the descriptors, turned into a probability.

The logistic regression classified much better.
- **Why ranges fall short.** A set of ranges is a box in descriptor space. If a cell falls just outside one of them it is lost, even when the other descriptors are spot on, and the boxes of similar classes overlapped.
- **Why the weighted sum does better.** It lets one descriptor make up for another.
- **Two more advantages.** It gives a probability, so an uncertain cell can be called unknown, and it can still be read as a table of weights.

We removed the range method, which can be recovered from the tag `prima-del-lavoro-autonomo` ("before the autonomous work").

## v3: logistic regression and test results (5 December 2026)

**Where it was developed.** v3 starts from the commit tagged `prima-del-lavoro-autonomo` (the same as `main` on GitHub on 4/12). It was developed on the branch `lavoro-autonomo`, one commit per change. On 8 December 2026 the branch was merged into `main` and tagged `v3`.

**The chosen method: logistic regression** (`analysis/`, explained in the README under "Logistic regression"):
- 30 standardised descriptors;
- weights learned on the good training cells;
- an unknown threshold of 0.4, chosen on the training set.

**Test rules, written before touching the test set** (README, "Test-phase rules"):
- labels on edge or fiber cells are excluded;
- merged and not-found labels count as segmentation errors;
- snapped labels count as found;
- class 10 is a control.

We kept the v2 segmentation without the pale-cell correction. The correction does recover about a third of the lost pale cells, but it improves the results by only about half a point.

**The test.** We ran the same macro on the 172 test images and applied the model once with `analysis/evaluate_test.py`. Averaged over the 12 classes:
- segmentation efficiency 99.1%;
- identification efficiency 65.1%;
- total efficiency 64.6%;
- purity 65.0%.

The details are in `analysis_results/test/`.

**Figures** (`analysis/plot_test_results.py`): the migration matrix, efficiency and purity by class, the reasons for the errors, and the descriptors behind the main confusions.

**Documentation.** All the documents were revised for the final version.

**Macro steps for the report** (`macro_steps/`):
- **Origin.** A team member split the macro into 7 steps, and we then tidied them up.
- **What each step saves.** The intermediate images and a file with the values of its technique, on two example images (22 and 27) included in the folder.
- **A new step** shows how the descriptors are measured.
- **The check.** `verify.py` checks that the steps give exactly the same results as the main macro.

**Check images.** The `qc` images of training and test are in `qc_v3_train_test.zip`, attached to the `v3` release.

## v3.1: English translation and cleanup (December 2026)

The results are the same as in v3: same macro, same model, same numbers.

**Translation.** We translated everything into English: files, folders, outputs (CSV columns and values, reports, figures), code comments and documentation. `analisi/logistica/` became `analysis/`, `Macros/` became `macros/` and `passaggi_macro/` became `macro_steps/`.

**Folders.** We also separated code from results, so that each code folder has its results next to it:
- `results/` became `macro_results/` (with `train/` and `test/` as before);
- the model and the test results moved out of the scripts folder, from `analysis/training_results/` and `analysis/test_results/` to `analysis_results/train/` and `analysis_results/test/`.

If you keep old results in `results/Old results/`, move them to `macro_results/Old results/`. Git now ignores both, so nothing gets uploaded by mistake.

**The model.** We did not retrain it: in `analysis_results/train/logistic_model.json` only the key names changed, and every number is the one from v3. Retraining on another computer gives slightly different weights and results (up to about 1.5 points in some classes), because the numerical libraries round differently.

**Documentation.** The documents in `roadmap/` and the READMEs of the subfolders are now merged into a single `README.md`, with the long tables in collapsible sections. The roadmap PDFs were removed; they are still in the `v3` tag.

**Macro.** The header of `discard_summary.txt` no longer has the date and the image folder (which was a path on the computer of whoever ran the macro), and the title no longer says "training macro v2". We also fixed three comments left over from v2, when the macro ran only on the training set. The segmentation, the descriptors and every number are unchanged; in the two `discard_summary.txt` files already in the repository we removed the same header lines by hand.

**Renamed.** `VERSIONS.md` is now `CHANGELOG.md`.

## Tags on GitHub

| Tag | Commit | What it marks | Check images attached |
| --- | --- | --- | --- |
| `v1` | `804cdaa` | first training macro | `qc_v1_train.zip` |
| `v2` | `3d0495f` | good and discarded cells, fiber mask, training results | `qc_v2_train.zip` |
| `prima-del-lavoro-autonomo` | `191c2ca` | the two analysis methods side by side; starting point of v3 | – |
| `v3` | last commit of `main` on 8 December 2026 | final version: logistic regression, test results, macro steps | `qc_v3_train_test.zip` (training and test) |
| `v3.1` | merge commit of the `cleanup` branch into `main` | English translation, same results | – |

The v2 and v3 check images of the training set are the same, because the macro didn't change; v3 adds those of the test set.

**Creating a tag from the repository page:**
1. Open *Releases*.
2. Choose *Draft a new release* › *Choose a tag* and type the name.
3. Pick the commit as *Target*.
4. Publish.
