---
title: "Draft a bodice block from measurements"
description: "Draft a close-fitting bodice block from eight body measurements, with waist darts, curved armholes and seams checked for length."
---

<!-- tour {
  "title": "A bodice block",
  "description": "Draft a close-fitting bodice block from eight measurements, with waist darts, curved armholes and seams checked for length.",
  "units": "cm",
  "measurements": "examples/bodice-block/bodice.slm"
} -->

# A bodice block

<!-- tour-step {
  "id": "welcome",
  "say": "This tour drafts a close-fitting bodice block from eight measurements: half the back and half the front, each with a waist dart, cut on the fold. New here are points placed at an angle, curves that read the angle of a line, armholes made of two curves, seams checked for length, and notes.\n\nThe draft is simplified to show one idea a step: make a toile before cutting good cloth. Do each step yourself, or click Show me and the app does it."
} -->

This tutorial drafts a close-fitting bodice block from eight measurements: half
the back and half the front, each with a waist dart, cut on the fold. It builds
on the [straight skirt block](skirt-block.md), so do that one first. New here
are points placed at an angle, curves that read the angle of a line, armholes
made of two curves, seams checked for length, and notes.

The finished pattern is in the documentation's examples:
[bodice-block.sloper](../examples/bodice-block/bodice-block.sloper), with its
measurements in [bodice.slm](../examples/bodice-block/bodice.slm). Open it at
any point to compare.

!!! note "A block to learn from"

    The draft is simplified, so that each step shows one idea. It is a starting
    point for learning, not a tested fit: make a toile before cutting good
    cloth.

!!! note "Units"

    This tutorial works in centimetres. Before you start, set Edit →
    Preferences → Unit to Centimetres, so the new pattern is in cm. The
    measurement file is in millimetres, as all measurement files are; the
    pattern reads its values in centimetres.

## 1. Measurements and variables

<!-- tour-step {
  "id": "measurements",
  "say": "The tour has given the pattern the tutorial's eight measurements, named as in the measurement catalogue. Open the Measurements tab to see them. The file is in millimetres; the pattern reads them in centimetres.",
  "point": {"tab": "measurements"},
  "wait": {"tab": "measurements"},
  "do": [
    {"open": "measurements"}
  ],
  "more": [
    {"page": "measure/in-design.md#the-measurements-tab", "label": "The Measurements tab"}
  ]
} -->

<!-- tour-step {
  "id": "variables",
  "say": "In the Variables tab, add bust_ease, waist_ease, half_width, scye_depth, neck_width, shaping, side_shaping, dart and shoulder_ease, as the tutorial's table gives them.",
  "point": {"tab": "variables"},
  "wait": {"variables": ["bust_ease", "waist_ease", "half_width", "scye_depth", "neck_width", "shaping", "side_shaping", "dart", "shoulder_ease"]},
  "do": [
    {"open": "variables"},
    {"method": "add_variable", "params": {"name": "bust_ease", "formula": "8", "description": "Ease added round the bust"}},
    {"method": "add_variable", "params": {"name": "waist_ease", "formula": "4", "description": "Ease added round the waist"}},
    {"method": "add_variable", "params": {"name": "half_width", "formula": "@bust_circumference / 4 + #bust_ease / 4", "description": "Width of each half piece at the bust"}},
    {"method": "add_variable", "params": {"name": "scye_depth", "formula": "@bust_circumference / 8 + 9", "description": "From the back neck down to the underarm"}},
    {"method": "add_variable", "params": {"name": "neck_width", "formula": "@neck_circumference / 5 - 0.2", "description": "From the centre to the neck point"}},
    {"method": "add_variable", "params": {"name": "shaping", "formula": "#half_width - (@waist_circumference / 4 + #waist_ease / 4)", "description": "Taken out at the waist on each half, at the side and in the dart"}},
    {"method": "add_variable", "params": {"name": "side_shaping", "formula": "#shaping * 0.4", "description": "Taken in at each side seam"}},
    {"method": "add_variable", "params": {"name": "dart", "formula": "#shaping * 0.6", "description": "Width of each waist dart"}},
    {"method": "add_variable", "params": {"name": "shoulder_ease", "formula": "1", "description": "How much longer the back shoulder is than the front, eased in"}}
  ],
  "more": [
    {"page": "design/formulas.md#variables", "label": "Variables"}
  ]
} -->

Save [bodice.slm](../examples/bodice-block/bodice.slm) in a folder of its own.
Its measurements use the names in the measurement catalogue:

| Key | Value (mm) | What it is |
| --- | --- | --- |
| `bust_circumference` | 920 | Round the fullest part of the bust |
| `waist_circumference` | 740 | Round the natural waist |
| `neck_circumference` | 370 | Round the base of the neck |
| `shoulder_length` | 124 | Neck point to shoulder point |
| `across_back` | 350 | Across the back between the arm creases |
| `across_chest` | 330 | Across the chest between the arm creases |
| `bust_point_separation` | 190 | Between the bust points |
| `neck_back_to_waist` | 410 | Back neck to waist, at the centre back |

Start a new pattern (File → New), choose the measurement file (File →
Measurements → Open Set…) and save the pattern beside it as
`bodice-block.sloper`. Then take the variables from the finished pattern, as
in the skirt tutorial: save
[bodice-block.sloper](../examples/bodice-block/bodice-block.sloper) somewhere
else, click Import… in the Variables tab and choose it. These are added:

| Name | Formula | What it is |
| --- | --- | --- |
| `bust_ease` | `8` | Ease added round the bust |
| `waist_ease` | `4` | Ease added round the waist |
| `half_width` | `@bust_circumference / 4 + #bust_ease / 4` | Width of each half piece at the bust |
| `scye_depth` | `@bust_circumference / 8 + 9` | From the back neck down to the underarm |
| `neck_width` | `@neck_circumference / 5 - 0.2` | From the centre to the neck point |
| `shaping` | `#half_width - (@waist_circumference / 4 + #waist_ease / 4)` | Taken out at the waist on each half |
| `side_shaping` | `#shaping * 0.4` | Taken in at each side seam |
| `dart` | `#shaping * 0.6` | Width of each waist dart |
| `shoulder_ease` | `1` | How much longer the back shoulder is than the front |

Each half piece is a quarter of the bust with its ease. At the waist it is
narrower by `shaping`: 40% of that goes at the side seam and 60% in the dart.

## 2. The back frame

<!-- tour-step {
  "id": "back-centre",
  "say": "The back has the centre back on the left. With the Point tool, make A and set X and Y to 0: the centre back neck. Click straight below A, about 20.5 cm down, for B, Length #scye_depth from the wand. Then click below B, about 20.5 cm further, for C, the waist: C is measured from B, the nearer point, so type @neck_back_to_waist - #scye_depth.",
  "point": {"tool": "point"},
  "wait": {"objects": ["A", "B", "C"]},
  "do": [
    {"choose": "point"},
    {"click": {"x": 0, "y": 0}},
    {"click": {"from": "A", "dx": 0, "dy": 20.5}},
    {"click": {"from": "B", "dx": 0, "dy": 20.5}},
    {"choose": "select"},
    {"select": ["A"]},
    {"set": "x", "value": "0"},
    {"set": "y", "value": "0"},
    {"select": ["B"]},
    {"set": "length", "value": "#scye_depth"},
    {"select": ["C"]},
    {"set": "length", "value": "@neck_back_to_waist - #scye_depth"}
  ],
  "more": [
    {"page": "design/formulas.md#formula-suggestions", "label": "Formula suggestions"}
  ]
} -->

<!-- tour-step {
  "id": "back-side",
  "say": "Click about 25 cm right of B for D, Length #half_width: the underarm at the side seam. Click right of C for E, Length #half_width - #side_shaping: the waist at the side seam.",
  "point": {"tool": "point"},
  "wait": {"objects": ["D", "E"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "B", "dx": 25, "dy": 0}},
    {"click": {"from": "C", "dx": 23, "dy": 0}},
    {"choose": "select"},
    {"select": ["D"]},
    {"set": "length", "value": "#half_width"},
    {"select": ["E"]},
    {"set": "length", "value": "#half_width - #side_shaping"}
  ]
} -->

The back is drafted with the centre back on the left, from the back neck at the
top to the waist at the bottom. As in the skirt, the app names the points in
the order you make them, so make them in the order given here.

1. With the Point tool (++p++), make **A** and set X and Y to `0`: the centre
   back neck.
2. Click straight below A, about 20.5 cm down, for **B**: the centre back at
   the underarm. Open the wand, **f**, beside its Length and choose
   `#scye_depth`. Click straight below B, about 20.5 cm further down, for
   **C**, the centre back waist. It lines up with A and B, and the nearer
   point wins, so C is measured from B: type
   `@neck_back_to_waist - #scye_depth` in Length, the back's length less the
   underarm's depth.
3. Click about 25 cm to the right of B for **D**, Length `#half_width`: the
   underarm at the side seam. Click right of C for **E**, Length
   `#half_width - #side_shaping`: the waist at the side seam.

If the formula you need is missing from the wand's list, leave the list open
and drag the point closer to where it goes, so the
[suggestions](../design/formulas.md#formula-suggestions) update. You can also
type the formula directly in Length.

<!-- tour-step {
  "id": "back-lines",
  "say": "With the Line tool, draw A to C and name it Centre_back: the piece is folded along it. Then draw B to D and C to E, and set their Role to Construction.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Centre_back", "Line_B_D", "Line_C_E"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "A"}},
    {"click": {"on": "C"}},
    {"choose": "line"},
    {"click": {"on": "B"}},
    {"click": {"on": "D"}},
    {"choose": "line"},
    {"click": {"on": "C"}},
    {"click": {"on": "E"}},
    {"choose": "select"},
    {"select": ["Line_A_C"]},
    {"set": "name", "value": "Centre_back"},
    {"select": ["Line_B_D"]},
    {"set": "role", "value": "Construction"},
    {"select": ["Line_C_E"]},
    {"set": "role", "value": "Construction"}
  ]
} -->

Then draw, with the Line tool (++l++), and name the centre back line
**Centre_back**, as the piece is folded along it:

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Centre_back` | A | C | Outline |
| `Line_B_D` | B | D | Construction |
| `Line_C_E` | C | E | Construction |

![The back frame](images/bodice-1-frame.svg){ .draft }

## 3. The back neck and shoulder

<!-- tour-step {
  "id": "neck-point",
  "say": "With the Point tool, click right of A for F, Length #neck_width, then straight above F for G, Length 2: the back neck point. Then click right of G for H, the shoulder point, with Length @shoulder_length + #shoulder_ease and Angle 342: 18° below level, the slope of the shoulder.",
  "point": {"tool": "point"},
  "wait": {"objects": ["F", "G", "H"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "A", "dx": 7, "dy": 0}},
    {"click": {"from": "F", "dx": 0, "dy": -2}},
    {"click": {"from": "G", "dx": 13, "dy": 0}},
    {"choose": "select"},
    {"select": ["F"]},
    {"set": "length", "value": "#neck_width"},
    {"select": ["G"]},
    {"set": "length", "value": "2"},
    {"select": ["H"]},
    {"set": "length", "value": "@shoulder_length + #shoulder_ease"},
    {"set": "angle", "value": "342"}
  ]
} -->

<!-- tour-step {
  "id": "back-shoulder",
  "say": "With the Line tool, draw G to H and name it Back_shoulder: other formulas read its angle.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Back_shoulder"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "G"}},
    {"click": {"on": "H"}},
    {"choose": "select"},
    {"select": ["Line_G_H"]},
    {"set": "name", "value": "Back_shoulder"}
  ]
} -->

The neck point is the neck's width from centre back and a little above A.

1. Click right of A for **F**, Length `#neck_width`, then straight above F for
   **G**, Length `2`: the back neck point. F is only a step on the way:
   points need no line.
2. Click right of G for **H**, the shoulder point. Set its Length to
   `@shoulder_length + #shoulder_ease` and its Angle to `342`. Angles count
   anticlockwise from pointing right, so 342 is 18° below level: the slope of
   the shoulder.
3. Draw the line from G to H and name it **Back_shoulder**: other formulas
   read its angle, and the name makes them easy to read.

<!-- tour-step {
  "id": "back-neck",
  "say": "The back neck curves from A up to G and meets the shoulder square. With the Curve tool, draw A to G, then set Start angle 0, Start handle #neck_width / 2, End angle Back_shoulder.angle + 270 and End handle 1.5. The curve reads the shoulder's angle, so the neck follows it.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Curve_A_G"]},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "A"}},
    {"click": {"on": "G"}},
    {"choose": "select"},
    {"select": ["Curve_A_G"]},
    {"set": "angle1", "value": "0"},
    {"set": "length1", "value": "#neck_width / 2"},
    {"set": "angle2", "value": "Back_shoulder.angle + 270"},
    {"set": "length2", "value": "1.5"}
  ],
  "more": [
    {"page": "design/formulas.md#reading-objects", "label": "Reading objects"}
  ]
} -->

The back neck curves from A, level at first, up to G, and should meet the
shoulder square, at a right angle. Rather than work that angle out, let the
curve read it from the shoulder. Draw the curve `Curve_A_G` from A to G with
the Curve tool (++c++), and set:

| Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- |
| `0` | `#neck_width / 2` | `Back_shoulder.angle + 270` | `1.5` |

`Back_shoulder.angle` is the shoulder line's direction, from G to H. The end
angle points back along the curve, so it is a quarter turn from the shoulder,
down into the neck. Change the shoulder's angle and the neck follows.

![The back neck and shoulder](images/bodice-2-shoulder.svg){ .draft }

## 4. The back armhole

<!-- tour-step {
  "id": "across-back",
  "say": "With the Point tool, click on Centre_back, nearer A, for I, and set its Distance or ratio to #scye_depth * 0.55. Then click level with I, to its right, for J, the across-back point, Length @across_back / 2.",
  "point": {"tool": "point"},
  "wait": {"objects": ["I", "J"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Centre_back", "at": 0.27}},
    {"choose": "select"},
    {"select": ["I"]},
    {"set": "value", "value": "#scye_depth * 0.55"},
    {"choose": "point"},
    {"click": {"from": "I", "dx": 17.5, "dy": 0}},
    {"choose": "select"},
    {"select": ["J"]},
    {"set": "length", "value": "@across_back / 2"}
  ]
} -->

The armhole runs from the shoulder point, in past the across-back point, and
round to the underarm. It is drawn as two curves that meet at the across-back
point, going straight down there, so the join is smooth.

1. Click on Centre_back, nearer A, for **I**, and set its Distance or ratio to
   `#scye_depth * 0.55`: the level of the across-back measurement.
2. Click level with I, to its right, for **J**, the across-back point, Length
   `@across_back / 2`.
3. Draw two curves, and the side seam:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `Curve_H_J` | H | J | `Back_shoulder.angle - 90` | `3` | `90` | `3` |
| `Curve_J_D` | J | D | `270` | `#scye_depth / 4` | `180` | `(#half_width - @across_back / 2) * 0.6` |

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Line_D_E` | D | E | Outline |

<!-- tour-step {
  "id": "back-armhole",
  "say": "The armhole is two curves that meet at J. With the Curve tool, draw H to J, then J to D. Then draw the side seam, D to E, with the Line tool.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Curve_H_J", "Curve_J_D", "Line_D_E"], "match": "kind"},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "H"}},
    {"click": {"on": "J"}},
    {"choose": "curve"},
    {"click": {"on": "J"}},
    {"click": {"on": "D"}},
    {"choose": "line"},
    {"click": {"on": "D"}},
    {"click": {"on": "E"}}
  ]
} -->

<!-- tour-step {
  "id": "back-armhole-handles",
  "say": "Set the curves' handles, as the tutorial's table gives them. Curve_H_J: Back_shoulder.angle - 90, 3, 90, 3. Curve_J_D: 270, #scye_depth / 4, 180, (#half_width - @across_back / 2) * 0.6.",
  "point": {"object": "Curve_H_J"},
  "wait": {"objects": ["Curve_H_J", "Curve_J_D"]},
  "do": [
    {"choose": "select"},
    {"select": ["Curve_H_J"]},
    {"set": "angle1", "value": "Back_shoulder.angle - 90"},
    {"set": "length1", "value": "3"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "3"},
    {"select": ["Curve_J_D"]},
    {"set": "angle1", "value": "270"},
    {"set": "length1", "value": "#scye_depth / 4"},
    {"set": "angle2", "value": "180"},
    {"set": "length2", "value": "(#half_width - @across_back / 2) * 0.6"}
  ]
} -->

The top curve leaves the shoulder square to it and arrives at J going straight
down (its end angle, 90, points back up). The bottom curve leaves J straight
down (270) and arrives at D going level, so the armhole turns smoothly into
the side seam.

![The back armhole](images/bodice-3-armhole.svg){ .draft }

## 5. The back dart

<!-- tour-step {
  "id": "back-dart",
  "say": "The back dart: with the Point tool, click on Line_C_E nearer C, a little away from each other, for K, L and M. Set their Distance or ratio to #half_width / 2, (#half_width - #dart) / 2 and (#half_width + #dart) / 2. Then click straight above K for N, the dart's point, Length @neck_back_to_waist - #scye_depth - 2.",
  "point": {"tool": "point"},
  "wait": {"objects": ["K", "L", "M", "N"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_C_E", "at": 0.3}},
    {"click": {"along": "Line_C_E", "at": 0.25}},
    {"click": {"along": "Line_C_E", "at": 0.35}},
    {"choose": "select"},
    {"select": ["K"]},
    {"set": "value", "value": "#half_width / 2"},
    {"select": ["L"]},
    {"set": "value", "value": "(#half_width - #dart) / 2"},
    {"select": ["M"]},
    {"set": "value", "value": "(#half_width + #dart) / 2"},
    {"choose": "point"},
    {"click": {"from": "K", "dx": 0, "dy": -18.5}},
    {"choose": "select"},
    {"select": ["N"]},
    {"set": "length", "value": "@neck_back_to_waist - #scye_depth - 2"}
  ]
} -->

The dart is centred on the back waist, its point 2 cm below the chest line.
Make three points on `Line_C_E`, each by clicking on the line nearer C and
typing its Distance or ratio, so all are measured from centre back:

| Point | Distance or ratio | What it is |
| --- | --- | --- |
| K | `#half_width / 2` | The dart's centre |
| L | `(#half_width - #dart) / 2` | Its side nearer centre back |
| M | `(#half_width + #dart) / 2` | Its side nearer the side seam |

Click a little away from points already there, or the click reuses them; the
point moves to its place when you type the distance. Then click straight above
K for **N**, the dart's point, with Length
`@neck_back_to_waist - #scye_depth - 2`.

<!-- tour-step {
  "id": "back-dart-lines",
  "say": "With the Line tool, draw the waist and the dart: C to L, L to N to M, and M to E. The back is now a closed outline.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Line_C_L", "Line_L_N", "Line_N_M", "Line_M_E"], "match": "kind"},
  "do": [
    {"choose": "line"},
    {"click": {"on": "C"}},
    {"click": {"on": "L"}},
    {"click": {"on": "N"}},
    {"click": {"on": "M"}},
    {"click": {"on": "E"}}
  ]
} -->

Draw the waist and the dart as outlines: C to L, the dart's sides L to N and
N to M, and M to E.

![The back with its dart](images/bodice-4-dart.svg){ .draft }

The back is complete: a closed outline from A round to C and back up.

## 6. The front

The front is drafted beside the back, mirrored, with the centre front on the
right. It follows the same steps, so this section lists them, with one
difference: the front's points line up with the back's, so some clicks find a
nearer point than the one wanted. Those points are tied to the right one by
dragging.

<!-- tour-step {
  "id": "front-top",
  "say": "The front goes beside the back, with the centre front on the right. A click level with A would line up with F, the nearer point, so place O by X and Y: with the Point tool, click in open space above the right of the back, then set X to #half_width * 2 + 10 and Y to 0.",
  "point": {"tool": "point"},
  "wait": {"objects": ["O"]},
  "do": [
    {"choose": "point"},
    {"click": {"x": 60, "y": -10}},
    {"choose": "select"},
    {"select": ["O"]},
    {"set": "x", "value": "#half_width * 2 + 10"},
    {"set": "y", "value": "0"}
  ]
} -->

**O**, the top of the centre front, goes beside the back. A click level with
A would line up with F, which is nearer, so place O by X and Y instead: with
the Point tool, click in open space above the right of the back, then set X
to `#half_width * 2 + 10` and Y to `0`.

<!-- tour-step {
  "id": "front-centre",
  "say": "The centre front runs down from O, but a click below O lines up with every point already there, and the nearest wins. So for each of P, Q, R and S: click straight below O, then press on the new point with the Point tool, drag it onto O, and set Across 0 and Down as the tutorial's table gives: #neck_width + 1, @neck_back_to_waist, #scye_depth * 0.6 and #scye_depth.",
  "point": {"tool": "point"},
  "wait": {"objects": ["P", "Q", "R", "S"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "O", "dx": 0, "dy": 8.2}},
    {"drag": "P", "to": {"on": "O"}},
    {"choose": "select"},
    {"select": ["P"]},
    {"set": "dx", "value": "0"},
    {"set": "dy", "value": "#neck_width + 1"},
    {"choose": "point"},
    {"click": {"from": "P", "dx": 0, "dy": 32.8}},
    {"drag": "Q", "to": {"on": "O"}},
    {"choose": "select"},
    {"select": ["Q"]},
    {"set": "dx", "value": "0"},
    {"set": "dy", "value": "@neck_back_to_waist"},
    {"choose": "point"},
    {"click": {"from": "P", "dx": 0, "dy": 4.1}},
    {"drag": "R", "to": {"on": "O"}},
    {"choose": "select"},
    {"select": ["R"]},
    {"set": "dx", "value": "0"},
    {"set": "dy", "value": "#scye_depth * 0.6"},
    {"choose": "point"},
    {"click": {"from": "R", "dx": 0, "dy": 8.2}},
    {"drag": "S", "to": {"on": "O"}},
    {"choose": "select"},
    {"select": ["S"]},
    {"set": "dx", "value": "0"},
    {"set": "dy", "value": "#scye_depth"}
  ],
  "more": [
    {"page": "design/points.md#dragging-with-the-point-tool", "label": "Dragging with the Point tool"}
  ],
  "picture": {"image": "bodice-front-centre.png", "of": {"canvas": true}, "when": "done"}
} -->

The centre front runs down from O. A click below O lines up with every point
already on the line, and the nearest wins, so tie each point to O as you go:

1. Click straight below O for the point.
2. With the Point tool still chosen, press on the new point and drag it onto
   O. It becomes measured from O, Across and Down.
3. Set Across to `0` and Down as the table gives.

| Point | Down from O | What it is |
| --- | --- | --- |
| P | `#neck_width + 1` | The centre front neck |
| Q | `@neck_back_to_waist` | The centre front waist |
| R | `#scye_depth * 0.6` | The level of the across-chest measurement |
| S | `#scye_depth` | The centre front at the level of the underarm |

![The centre front, measured from O](images/bodice-front-centre.png){ .app }

<!-- tour-step {
  "id": "front-side",
  "say": "Click left of S for T, and left of Q for U. Each lines up with a nearer point on the back, D and E, so drag T onto S and U onto Q. Set Down to 0, and Across to -#half_width for T and -(#half_width - #side_shaping) for U.",
  "point": {"tool": "point"},
  "wait": {"objects": ["T", "U"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "S", "dx": -25, "dy": 0}},
    {"drag": "T", "to": {"on": "S"}},
    {"choose": "select"},
    {"select": ["T"]},
    {"set": "dx", "value": "-#half_width"},
    {"set": "dy", "value": "0"},
    {"choose": "point"},
    {"click": {"from": "Q", "dx": -23, "dy": 0}},
    {"drag": "U", "to": {"on": "Q"}},
    {"choose": "select"},
    {"select": ["U"]},
    {"set": "dx", "value": "-(#half_width - #side_shaping)"},
    {"set": "dy", "value": "0"}
  ]
} -->

Then the side seam. Click left of S for **T**, the underarm at the side seam,
and left of Q for **U**, the waist at the side seam. Each also lines up with
a point on the back, D and E, which are nearer. So drag T onto S and U onto
Q, and set Down to `0` and Across as below. Across is negative, as they lie to
the left:

| Point | From | Across |
| --- | --- | --- |
| T | S | `-#half_width` |
| U | Q | `-(#half_width - #side_shaping)` |

<!-- tour-step {
  "id": "front-lines",
  "say": "With the Line tool, draw P to Q and name it Centre_front. Then draw S to T and Q to U, and set their Role to Construction.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Centre_front", "Line_S_T", "Line_Q_U"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "P"}},
    {"click": {"on": "Q"}},
    {"choose": "line"},
    {"click": {"on": "S"}},
    {"click": {"on": "T"}},
    {"choose": "line"},
    {"click": {"on": "Q"}},
    {"click": {"on": "U"}},
    {"choose": "select"},
    {"select": ["Line_P_Q"]},
    {"set": "name", "value": "Centre_front"},
    {"select": ["Line_S_T"]},
    {"set": "role", "value": "Construction"},
    {"select": ["Line_Q_U"]},
    {"set": "role", "value": "Construction"}
  ]
} -->

Make all these points before drawing the centre front line, so the clicks find
points and not the line. Then draw the centre front from P to Q as an outline
and name it **Centre_front**, and `Line_S_T` and `Line_Q_U` as construction.

<!-- tour-step {
  "id": "front-neck",
  "say": "The neck and shoulder. With the Point tool, click left of O for V, Length #neck_width, then above V for W, Length 2: the front neck point. Click left of W for X, the shoulder point, with Length @shoulder_length and Angle 202: 22° below level, going left.",
  "point": {"tool": "point"},
  "wait": {"objects": ["V", "W", "X"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "O", "dx": -7, "dy": 0}},
    {"click": {"from": "V", "dx": 0, "dy": -2}},
    {"click": {"from": "W", "dx": -12, "dy": 0}},
    {"choose": "select"},
    {"select": ["V"]},
    {"set": "length", "value": "#neck_width"},
    {"select": ["W"]},
    {"set": "length", "value": "2"},
    {"select": ["X"]},
    {"set": "length", "value": "@shoulder_length"},
    {"set": "angle", "value": "202"}
  ]
} -->

<!-- tour-step {
  "id": "front-shoulder",
  "say": "Draw W to X and name it Front_shoulder. Then draw the curve from W to P, with Start angle Front_shoulder.angle + 90, Start handle #neck_width / 2, End angle 180 and End handle #neck_width / 2.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Front_shoulder", "Curve_W_P"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "W"}},
    {"click": {"on": "X"}},
    {"choose": "select"},
    {"select": ["Line_W_X"]},
    {"set": "name", "value": "Front_shoulder"},
    {"choose": "curve"},
    {"click": {"on": "W"}},
    {"click": {"on": "P"}},
    {"choose": "select"},
    {"select": ["Curve_W_P"]},
    {"set": "angle1", "value": "Front_shoulder.angle + 90"},
    {"set": "length1", "value": "#neck_width / 2"},
    {"set": "angle2", "value": "180"},
    {"set": "length2", "value": "#neck_width / 2"}
  ]
} -->

The neck and shoulder:

1. Click left of O for **V**, Length `#neck_width`, then above V for **W**,
   Length `2`: the front neck point.
2. Click left of W for **X**, the shoulder point, Length `@shoulder_length`
   and Angle `202`: 22° below level, going left. The front shoulder slopes
   more than the back.
3. Draw the line from W to X and name it **Front_shoulder**, and the curve
   `Curve_W_P` from W to P, with Start angle `Front_shoulder.angle + 90`,
   Start handle `#neck_width / 2`, End angle `180` and End handle
   `#neck_width / 2`. It leaves the shoulder square and arrives at the centre
   front level.

<!-- tour-step {
  "id": "front-armhole",
  "say": "The armhole. Click level with R, to its left, for Y, Length @across_chest / 2. Draw the curves X to Y and Y to T, and the side seam T to U, then set the curves' handles as the tutorial's table gives them.",
  "point": {"tool": "point"},
  "wait": {"objects": ["Y", "Curve_X_Y", "Curve_Y_T", "Line_T_U"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "R", "dx": -16.5, "dy": 0}},
    {"choose": "select"},
    {"select": ["Y"]},
    {"set": "length", "value": "@across_chest / 2"},
    {"choose": "curve"},
    {"click": {"on": "X"}},
    {"click": {"on": "Y"}},
    {"choose": "curve"},
    {"click": {"on": "Y"}},
    {"click": {"on": "T"}},
    {"choose": "line"},
    {"click": {"on": "T"}},
    {"click": {"on": "U"}},
    {"choose": "select"},
    {"select": ["Curve_X_Y"]},
    {"set": "angle1", "value": "Front_shoulder.angle + 90"},
    {"set": "length1", "value": "3"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "3"},
    {"select": ["Curve_Y_T"]},
    {"set": "angle1", "value": "270"},
    {"set": "length1", "value": "#scye_depth / 4"},
    {"set": "angle2", "value": "0"},
    {"set": "length2", "value": "(#half_width - @across_chest / 2) * 0.6"}
  ]
} -->

The armhole, from X past the across-chest point:

1. Click level with R, to its left, for **Y**, Length `@across_chest / 2`.
2. Draw the curves and the side seam:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `Curve_X_Y` | X | Y | `Front_shoulder.angle + 90` | `3` | `90` | `3` |
| `Curve_Y_T` | Y | T | `270` | `#scye_depth / 4` | `0` | `(#half_width - @across_chest / 2) * 0.6` |

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Line_T_U` | T | U | Outline |

<!-- tour-step {
  "id": "front-dart",
  "say": "The front dart, under the bust point. Click on Line_Q_U nearer Q for Z, AA and AB, with @bust_point_separation / 2, (@bust_point_separation - #dart) / 2 and (@bust_point_separation + #dart) / 2. Click straight above Z for AC, the bust point, Length @neck_back_to_waist - #scye_depth - 3. Then draw Q to AA, AA to AC to AB, and AB to U.",
  "point": {"tool": "point"},
  "wait": {"objects": ["Z", "AA", "AB", "AC", "Line_Q_AA", "Line_AA_AC", "Line_AC_AB", "Line_AB_U"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_Q_U", "at": 0.3}},
    {"click": {"along": "Line_Q_U", "at": 0.25}},
    {"click": {"along": "Line_Q_U", "at": 0.35}},
    {"choose": "select"},
    {"select": ["Z"]},
    {"set": "value", "value": "@bust_point_separation / 2"},
    {"select": ["AA"]},
    {"set": "value", "value": "(@bust_point_separation - #dart) / 2"},
    {"select": ["AB"]},
    {"set": "value", "value": "(@bust_point_separation + #dart) / 2"},
    {"choose": "point"},
    {"click": {"from": "Z", "dx": 0, "dy": -15.5}},
    {"choose": "select"},
    {"select": ["AC"]},
    {"set": "length", "value": "@neck_back_to_waist - #scye_depth - 3"},
    {"choose": "line"},
    {"click": {"on": "Q"}},
    {"click": {"on": "AA"}},
    {"click": {"on": "AC"}},
    {"click": {"on": "AB"}},
    {"click": {"on": "U"}}
  ]
} -->

The front dart is under the bust point, half the bust point separation from
centre front. Make three points on `Line_Q_U`, clicking nearer Q so they are
measured from centre front. After Z the app goes on to two letters:

| Point | Distance or ratio |
| --- | --- |
| Z | `@bust_point_separation / 2` |
| AA | `(@bust_point_separation - #dart) / 2` |
| AB | `(@bust_point_separation + #dart) / 2` |

Click straight above Z for **AC**, the bust point and the dart's point, with
Length `@neck_back_to_waist - #scye_depth - 3`. Draw the waist and the dart
as outlines: Q to AA, the dart's sides AA to AC and AC to AB, and AB to U.

![The front](images/bodice-5-front.svg){ .draft }

## 7. Pieces

<!-- tour-step {
  "id": "pieces",
  "say": "With the Piece tool, click inside the back, then inside the front, and name them Back and Front.",
  "point": {"tool": "piece"},
  "wait": {"objects": ["Back", "Front"], "match": "kind"},
  "do": [
    {"choose": "piece"},
    {"click": {"from": "A", "dx": 6, "dy": 30}},
    {"set": "name", "value": "Back"},
    {"click": {"from": "O", "dx": -6, "dy": 30}},
    {"set": "name", "value": "Front"}
  ],
  "more": [
    {"page": "design/pieces.md#make-a-piece", "label": "Pieces"}
  ]
} -->

<!-- tour-step {
  "id": "piece-settings",
  "say": "Each piece is cut once, on the fold: choose Centre_back under Back's Fold, and Centre_front under Front's. Set both pieces' seam allowance to 1.5. Then, with the Notch tool, click on J on the back's armhole and on Y on the front's.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["Back", "Front"]},
  "do": [
    {"choose": "select"},
    {"select": ["Back"]},
    {"set": "fold", "value": "Centre_back"},
    {"set": "allowance", "value": "1.5"},
    {"select": ["Front"]},
    {"set": "fold", "value": "Centre_front"},
    {"set": "allowance", "value": "1.5"},
    {"choose": "notch"},
    {"click": {"on": "J"}},
    {"click": {"on": "Y"}}
  ],
  "more": [
    {"page": "design/pieces.md#cut-and-fold", "label": "Cut and fold"},
    {"page": "design/pieces.md#notches", "label": "Notches"}
  ],
  "picture": {"image": "bodice-fold.png", "of": {"property": "fold"}, "when": "done", "margin": 220}
} -->

With the Piece tool (++k++), click inside the back, then inside the front, and
name them **Back** and **Front**. Then, for each:

- Put it on the fold: choose Centre_back, or Centre_front, under Fold. Each
  piece is cut once, on the fold, so it opens out to the whole back or front.
- Set its seam allowance to `1.5`.
- Mark the across-back and across-chest points, where a sleeve will match:
  with the Notch tool (++t++), click on J on the back's armhole and on Y on
  the front's.

![The front on the fold](images/bodice-fold.png){ .app }

## 8. Seams

The shoulders and the side seams are sewn together, so their lengths should
match. The app checks them once it knows they are seams.

<!-- tour-step {
  "id": "seams",
  "say": "With the Seam tool, click Front_shoulder, press Tab, click Back_shoulder and press Enter; then Line_T_U, Tab, Line_D_E, Enter. Name them Shoulder_seam and Side_seam. The back shoulder is 1 cm longer on purpose, to be eased in: select Shoulder_seam and set its Ease to #shoulder_ease.",
  "point": {"tool": "seam"},
  "wait": {"objects": ["Shoulder_seam", "Side_seam"]},
  "do": [
    {"choose": "seam"},
    {"method": "add_seam", "params": {"name": "Shoulder_seam", "sideA": [{"piece": "Front", "edge": "Front_shoulder"}], "sideB": [{"piece": "Back", "edge": "Back_shoulder"}]}},
    {"method": "add_seam", "params": {"name": "Side_seam", "sideA": [{"piece": "Front", "edge": "Line_T_U"}], "sideB": [{"piece": "Back", "edge": "Line_D_E"}]}},
    {"choose": "select"},
    {"select": ["Shoulder_seam"]},
    {"set": "ease", "value": "#shoulder_ease"}
  ],
  "more": [
    {"page": "design/pieces.md#seams", "label": "Seams"}
  ]
} -->

Choose the Seam tool (++e++). Click Front_shoulder for side A, press ++tab++,
click Back_shoulder for side B, and press ++enter++. Do the same for the side
seam: `Line_T_U`, ++tab++, `Line_D_E`, ++enter++. Seams are not drawn on the
canvas: select each in the Objects tab and name them **Shoulder_seam** and
**Side_seam**.

The side seam matches. The shoulder does not: the back is 1 cm longer, on
purpose, so it can be eased in over the shoulder blade. Select the shoulder
seam and set its **Ease** to `#shoulder_ease`, the 1 cm it
should be longer by. Its Difference is now within its tolerance, and the status
bar shows no problems. Change `shoulder_ease` to `0` and the shoulder seam
becomes a problem, until the back shoulder is shortened to match.

<!-- tour-step {
  "id": "dart-seams",
  "say": "Each dart is a seam too. With the Seam tool, click Line_L_N, Tab, Line_N_M, Enter, and on the front Line_AA_AC, Tab, Line_AC_AB, Enter. Name them Back_dart and Front_dart.",
  "point": {"tool": "seam"},
  "wait": {"objects": ["Back_dart", "Front_dart"]},
  "do": [
    {"choose": "seam"},
    {"method": "add_seam", "params": {"name": "Back_dart", "sideA": [{"piece": "Back", "edge": "Line_L_N"}], "sideB": [{"piece": "Back", "edge": "Line_N_M"}]}},
    {"method": "add_seam", "params": {"name": "Front_dart", "sideA": [{"piece": "Front", "edge": "Line_AA_AC"}], "sideB": [{"piece": "Front", "edge": "Line_AC_AB"}]}}
  ],
  "more": [
    {"page": "design/garment.md", "label": "The Garment tab"}
  ]
} -->

Each dart is a seam too, its two sides sewn to each other. With the Seam tool,
click `Line_L_N`, press ++tab++, click `Line_N_M` and press ++enter++; do
the same on the front with `Line_AA_AC` and `Line_AC_AB`, and name them
**Back_dart** and **Front_dart**. Their sides are the same length, so they
match, and the [Garment tab](../design/garment.md) now shows both pieces with
their darts closed.

## 9. Notes

<!-- tour-step {
  "id": "notes",
  "say": "Notes put instructions on the pattern. With the Text tool, click on H and type Ease the back shoulder, then by {=#shoulder_ease} cm on the next line. Set Lines to Centred, Across to -4 and Down to 4. Then with the Callout tool, click on AC, then a little above and to its right, and type Bust point; set Across to 2 and Down to -4.",
  "point": {"tool": "text"},
  "wait": {"objects": ["Note", "Note2"]},
  "do": [
    {"choose": "text"},
    {"click": {"on": "H"}},
    {"set": "noteText", "value": "Ease the back shoulder\nby {=#shoulder_ease} cm"},
    {"set": "noteAlign", "value": "Centred"},
    {"set": "dx", "value": "-4"},
    {"set": "dy", "value": "4"},
    {"choose": "callout"},
    {"click": {"on": "AC"}},
    {"click": {"from": "AC", "dx": 2, "dy": -4}},
    {"set": "noteText", "value": "Bust point"},
    {"set": "dx", "value": "2"},
    {"set": "dy", "value": "-4"}
  ],
  "more": [
    {"page": "design/notes.md#add-a-note", "label": "Notes"},
    {"page": "design/notes.md#values-from-the-draft", "label": "Values from the draft"}
  ]
} -->

Notes put instructions on the pattern, and print with their piece.

- With the Text tool (++x++), click on H. The note hangs from the shoulder
  point. Type its text, `Ease the back shoulder` on one line and
  `by {=#shoulder_ease} cm` on the next, set Lines to Centred, and set Across
  to `-4` and Down to `4`, to move it inside the back. The `{= }` part is worked out from the
  pattern, so it reads *by 1 cm*.
- With the Callout tool (++a++), click on AC, then a little above and to the
  right of it, and type `Bust point`. The callout points at it with an arrow.

![The finished pieces](images/bodice-6-pieces.svg){ .draft }

## What next

<!-- tour-step {
  "id": "done",
  "say": "The bodice block is drafted. Change bust_ease, or the dart's share of shaping, and watch both pieces and the seams follow. Save the pattern to keep it: the measurements are saved beside it as bodice.slm."
} -->

- Try the other example measurements: the
  [example patterns](../getting-started/examples.md) include a size table, and
  a bodice block whose armholes are each one curve path.
- Change `bust_ease` or the dart's share of `shaping`, and watch both pieces
  and the seams follow.
- Read [Seams](../design/pieces.md#seams) and
  [Notes and callouts](../design/notes.md) for more on the last two steps.
