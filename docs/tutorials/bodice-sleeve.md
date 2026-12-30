---
title: "Draft a sleeve block to fit an armhole"
description: "Draft a straight sleeve block whose cap is worked out from the bodice's armhole, with ease, notches and seams checked for length."
---

# A sleeve block

This tutorial adds a straight, wrist-length sleeve to the
[bodice block](bodice-block.md), so do that one first. The sleeve's cap is
drafted from the armhole's length: change the bodice, and the sleeve still
fits it.

New here are:

- points placed with two compass steps;
- a first try at a curve, measured to correct the real one;
- a piece cut as a mirrored pair;
- seams that run over two edges, with ease.

The finished pattern is in the documentation's examples:
[bodice-sleeve.sloper](../examples/bodice-sleeve/bodice-sleeve.sloper). Open it
at any point to compare.

!!! note "A block to learn from"

    Like the bodice, this is a starting point for learning, not a tested fit.
    Sew a test version in cheap fabric first, and check that you can lift and
    bend your arms.

## 1. Start from the bodice block

Open the bodice block you drafted in its tutorial, or download
[bodice-block.sloper](../examples/bodice-block/bodice-block.sloper) and
[bodice.slm](../examples/bodice-block/bodice.slm) into a folder of their own
and open the pattern. Save it as `bodice-sleeve.sloper` in the same folder
(File → Save As…), so the block stays as it was.

The bodice's measurement file has no arm measurements, so change to one that
does:

1. Download [size-table.slm](../examples/measurements/size-table.slm) into the
   same folder.
2. Choose File → Measurements → Open Set… and open it. In the web app, Open Set…
   is in the *Measurements…* box on the toolbar.
3. In the Measurements tab, set **Size** to `12`. Its body measurements are
   the ones the bodice was drafted with, so nothing moves.

The sleeve uses four measurements from it:

| Key | Size 12 | What it is |
| --- | --- | --- |
| `arm_length` | 59 cm | Shoulder tip to wrist, arm straight |
| `shoulder_to_elbow` | 34.1 cm | Shoulder tip to the elbow |
| `upper_arm_circumference` | 29.5 cm | Around the fullest part of the upper arm |
| `wrist_circumference` | 16.5 cm | Around the wrist |

Then add three variables in the Variables tab:

| Name | Formula | What it is |
| --- | --- | --- |
| `sleeve_ease` | `5` | Ease added round the upper arm |
| `wrist_ease` | `6` | Ease added round the wrist, so a hand goes through |
| `cap_ease` | `2.5` | How much longer the sleeve cap is than the armhole, eased in |

## 2. The biceps line

The sleeve is drafted to the right of the front, with its back edge on the
left. The biceps line runs across it at the underarm, level with the bodice's.

1. With the Point tool (++p++), click in open space above the right of the
   front for **AD**. Set its X to `#half_width * 2 + 20` and its Y to
   `#scye_depth`.
2. Click about 32 cm to the right of AD for **AE**, Length
   `@upper_arm_circumference + #sleeve_ease`.
3. With the Line tool (++l++), draw AD to AE. Name it **Biceps** and set its
   Role to Construction.

## 3. A first cap

The cap is the curved top of the sleeve, sewn into the armhole. It is two
curves that meet at the top, one for the back and one for the front. Each
should be as long as its half of the armhole, and a little longer for ease.

A formula can set where a curve ends, but not how long it comes out. So the
cap is made twice:

- The first cap is a guess, drawn as construction lines.
- The second is corrected by how far out the first one's length was.

### The top of the cap

The top is a known distance from each end of the biceps line, like a point
found with a pair of compasses.

1. With the Point tool, click above Biceps, about 15 cm to the right of AD and
   14 cm up, for **AF**. It only needs to be near.
2. With the Select tool, click AF. Hold ++shift++ and click AD, then AE.
3. Choose Tools → Points → Change To → **Circle and circle**. In the web app,
   use the *Change to* box in the Properties tab.
4. Select AF alone, and set:

| Row | Formula |
| --- | --- |
| Radius from A | `(Curve_H_J.length + Curve_J_D.length + #cap_ease * 0.6) / 1.06` |
| Radius from B | `(Curve_X_Y.length + Curve_Y_T.length + #cap_ease * 0.4) / 1.06` |

`Curve_H_J` and `Curve_J_D` are the back armhole's two curves, and `Curve_X_Y`
and `Curve_Y_T` the front's. The back gets 60% of the ease and the front 40%.
A curve is longer than the straight line between its ends, here by about 6%,
so dividing by 1.06 gives the straight distance.

### The first cap's curves

With the Curve tool (++c++), draw AD to AF, then AF to AE. Name them, set their
Role to Construction, and set their handles:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `First_back_cap` | AD | AF | `0` | `(AF.x - AD.x) * 0.5` | `180` | `(AF.x - AD.x) * 0.55` |
| `First_front_cap` | AF | AE | `0` | `(AE.x - AF.x) * 0.5` | `180` | `(AE.x - AF.x) * 0.6` |

All the angles are level, so the cap is smooth over the top and runs smoothly
into the underarm.

![The biceps line and the first cap](images/sleeve-1-cap.svg){ .draft }

## 4. The cap itself

The real cap is made the same way. Its top ends up less than a millimetre from
AF, too close to click on. So draw it a little away, and type its two
distances last: it then drops into place.

1. With the Point tool, click about 3 cm to the left of AF and 5 cm above it,
   for **AG**.
2. Select AG, then AD and AE with ++shift++, and change it to **Circle and
   circle** as before. Leave its distances for now.
3. With the Curve tool, draw AD to AG, then AG to AE. Name them and set their
   handles. Leave their Role as Outline:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `Back_cap` | AD | AG | `0` | `(AG.x - AD.x) * 0.5` | `180` | `(AG.x - AD.x) * 0.55` |
| `Front_cap` | AG | AE | `0` | `(AE.x - AG.x) * 0.5` | `180` | `(AE.x - AG.x) * 0.6` |

Now select AG and type its distances. **Radius from A**:

```
(Curve_H_J.length + Curve_J_D.length + #cap_ease * 0.6) / 1.06 * (Curve_H_J.length + Curve_J_D.length + #cap_ease * 0.6) / First_back_cap.length
```

**Radius from B**:

```
(Curve_X_Y.length + Curve_Y_T.length + #cap_ease * 0.4) / 1.06 * (Curve_X_Y.length + Curve_Y_T.length + #cap_ease * 0.4) / First_front_cap.length
```

Each is the first cap's distance, multiplied by the length wanted over the
length the first curve came out at. If the first was 1% short, this one is 1%
further.

The two caps now lie almost on each other. To select one of them, click its
name in the Objects tab.

## 5. The wrist and the elbow

1. With the Point tool, click near the middle of Biceps for **AH**. Set
   **Measure by** to Ratio and Distance or ratio to `0.5`: the middle.
2. Click straight below AH, about 45 cm down, for **AI**, Length
   `@arm_length - (AH.y - AG.y)`. The arm's length is measured from the top of
   the cap, so the cap's height is taken off.
3. Click left of AI for **AJ** and right of AI for **AK**, each about 11 cm
   away. Set both Lengths to `(@wrist_circumference + #wrist_ease) / 2`.
4. With the Line tool, draw and name the other three sides:

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Back_underarm` | AD | AJ | Outline |
| `Wrist` | AJ | AK | Outline |
| `Front_underarm` | AE | AK | Outline |

The elbow line helps you place the sleeve on the arm. It is the same share of
the way down both underarm edges:

1. With the Point tool, click on Back_underarm, nearer AD, for **AL**, and on
   Front_underarm, nearer AE, for **AM**.
2. For both, set Measure by to Ratio and Distance or ratio to
   `(@shoulder_to_elbow - (AH.y - AG.y)) / (@arm_length - (AH.y - AG.y))`.

![The sleeve's outline](images/sleeve-2-outline.svg){ .draft }

## 6. The piece

1. With the Piece tool (++k++), click inside the sleeve, below the biceps
   line. Name it **Sleeve**.
2. Set **Cut** to `2` and tick **Mirrored**, for a left and a right sleeve.
3. Set its seam allowance to `1.5`, as the bodice's.
4. With the Line tool, draw AL to AM. Name it **Elbow** and set its Role to
   Placement. It lies in the sleeve, so it is marked on the piece.

### Notches

Notches show which edge of the sleeve goes to the front. The usual way is one
at the front and two at the back. The bodice has one of each already, at Y and
J.

With the Notch tool (++t++), click these places, in this order. Click at least
2 cm from another notch, as clicking on a notch takes it off:

1. AG, the top of the cap, which meets the shoulder seam.
2. Front_cap, about halfway along.
3. Back_cap, twice: about halfway along, then a little nearer the top.
4. On the back's armhole, Curve_J_D, a little below J.

Then select the pieces and set where the notches go:

| Piece | Row | Formula |
| --- | --- | --- |
| Sleeve | Notch 2 position | `Front_cap.length - Curve_Y_T.length` |
| Sleeve | Notch 3 position | `Curve_J_D.length` |
| Sleeve | Notch 4 position | `Curve_J_D.length - 1` |
| Back | Notch 2 position | `1` |

A position is measured from the start of its edge. From the underarm up to the
notch, the sleeve and the armhole are the same length, so the ease all goes in
above the notches, over the top of the shoulder.

## 7. Seams

The armhole is two edges on each half of the bodice, sewn to one on the
sleeve. A seam can hold them all.

With the Seam tool (++e++), for each row: click side A's edges in order, press
++tab++, click side B's, and press ++enter++. Then select each seam in the
Objects tab to name it and set its **Ease**:

| Seam | Side A | Side B | Ease |
| --- | --- | --- | --- |
| `Back_armhole` | Curve_H_J, Curve_J_D | Back_cap | `#cap_ease * 0.6` |
| `Front_armhole` | Curve_Y_T, Curve_X_Y | Front_cap | `#cap_ease * 0.4` |
| `Underarm_seam` | Front_underarm | Back_underarm | `0` |

All three match, and the status bar shows no problems. This is the check on
the correction in step 4: each half of the cap is as long as its half of the
armhole and its ease, to within a millimetre.

## 8. A note

With the Text tool (++x++), click on AH. Type `Ease the cap into the armhole`
on one line and `by {=#cap_ease} cm` on the next. Set Lines to Centred, Across
to `-4` and Down to `-6`, so it sits in the cap.

![The bodice and its sleeve](images/sleeve-3-pieces.svg){ .draft }

## Try it

- Choose each size in the Measurements tab. The armhole changes, the cap
  follows it, and the seams still match.
- Change `sleeve_ease` to `8`. The sleeve gets wider and its cap lower, as the
  cap's length has to stay the same.
- Change `sleeve_ease` to `12`. The cap is now so flat that one correction is
  not enough, and the Problems tab says the armhole seams do not match.
- For a firm fabric that does not ease well, make `cap_ease` smaller.

## What next

- See the sleeve on a body: the
  [example drape](../drape/blender.md) has it wrapped round the arms.
- Read [Point types](../design/points.md) for the other ways to place a
  point, and [Seams](../design/pieces.md#seams) for more on ease.
- Look through the [example patterns](../getting-started/examples.md).
