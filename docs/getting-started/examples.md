---
description: "Finished parametric sewing patterns to download and open: skirt, bodice and sleeve blocks, a circle skirt, a tote bag and a card wallet."
---

# Example patterns

Finished patterns to download, open, try with other measurements, and take
apart to see how they are drafted. Each works out with no problems.

The apps come with them. In the design app, open the **Examples** tab in
the side panel, and double-click an example:

- It opens as a new pattern with its measurements, so you can change it freely.
- Save asks where to keep it, and puts its measurement file in the same folder.
- The tab has the patterns of the [tutorials](../tutorials/index.md) too.

The measurements app's **Examples** tab has the measurement files. The publish and
drape apps' have an example layout and drapes, which they copy to a folder you
choose. In the browser, the examples are in the **Files** tab. You can also
download the files here.

| Pattern | What it shows |
| --- | --- |
| [Bodice block with curve paths](../examples/bodice-curve-paths/bodice-curve-paths.sloper) | The [bodice block tutorial](../tutorials/bodice-block.md)'s block, with each armhole drafted as one curve path through the across-back or across-chest point instead of two curves. Curves square to the shoulder, darts, notches, and [seams](../design/pieces.md#seams) checked for length, with 1 cm of ease on the back shoulder |
| [Bodice and sleeve block](../examples/bodice-sleeve/bodice-sleeve.sloper) | The same block with a straight, wrist-length sleeve, drafted step by step in the [sleeve block tutorial](../tutorials/bodice-sleeve.md). The sleeve cap is drafted from the armhole's length, so it follows the bodice, and two seams check its ease. Pieces cut mirrored, and notches that tell front from back |
| [Circle skirt](../examples/circle-skirt/circle-skirt.sloper) | A knee-length full circle skirt and its buttoned waistband. Arcs drafted from the waist, a piece cut on the fold, a narrower hem allowance, notches placed by distance, and a button marker |
| [Tote bag](../examples/tote-bag/tote-bag.sloper) | A lined tote with boxed corners, a patch pocket and straps, sized by its variables rather than measurements, drafted step by step in the [tote bag tutorial](../tutorials/tote-bag.md). Materials, the lining as a moved copy of the body, rounded corners, placement lines, notches, seams and [notes](../design/notes.md) |

The bodices and the circle skirt use
[size-table.slm](../examples/measurements/size-table.slm), sizes 8 to 16, and
open in the first size: choose another in the Measurements tab. To try them on
one person, open [person.slm](../examples/measurements/person.slm) in its place.
The sizes are round figures for trying the patterns, not a published sizing
standard, and the bodices are a starting point for learning rather than a tested
fit.

## The sleeve block

Change these in the Variables tab:

| Variable | What it sets | Starts at |
| --- | --- | --- |
| `sleeve_ease` | Ease round the upper arm | 5 cm |
| `wrist_ease` | Ease round the wrist, so a hand goes through | 6 cm |
| `cap_ease` | How much longer the cap is than the armhole | 2.5 cm |

- A wider sleeve gets a lower cap, and a narrower one a higher cap, as the cap's
  length stays that of the armhole and its ease.
- `sleeve_ease` works up to about 10 cm. Past that the cap is too flat, and the
  Problems tab says the armhole seams no longer match.
- Match one notch at the front, two at the back, and the one at the top of the
  cap to the shoulder seam.
- For a firm fabric that does not ease well, make `cap_ease` smaller.
- It is a block to fit: sew a test version in cheap fabric first, and check that
  you can lift and bend your arms.

## Download them

Save each pattern you download in a folder of its own, beside a folder named `measurements`
holding the two measurement files, so the pattern finds its measurement file:

```
examples/
  bodice-curve-paths/bodice-curve-paths.sloper
  bodice-sleeve/bodice-sleeve.sloper
  circle-skirt/circle-skirt.sloper
  tote-bag/tote-bag.sloper
  measurements/size-table.slm
  measurements/person.slm
```

In the source they are already laid out this way, in `docs/examples`. From the
command line, in that folder:

```
opensloper-cli check bodice-curve-paths/bodice-curve-paths.sloper -s 16
opensloper-cli check circle-skirt/circle-skirt.sloper -m measurements/person.slm
opensloper-cli export-draft tote-bag/tote-bag.sloper --labels -o tote-bag.svg
```

The [tutorials](../tutorials/index.md) have patterns of their own, built step
by step, in the same folder.

Each pattern has a drape file beside it (`.sdrape`), with its pieces placed
round the body, for the [drape app](../drape/blender.md#examples) and Blender.
