---
title: "Draft a straight skirt block from measurements"
description: "Draft a straight skirt block from four body measurements, with darts, ready to print. A first tutorial in parametric pattern drafting."
---

<!-- tour {
  "title": "A straight skirt block",
  "description": "Draft a straight skirt block from four measurements, with darts, as two pieces ready to print.",
  "units": "mm",
  "measurements": "examples/skirt-block/skirt.slm"
} -->

# A straight skirt block

<!-- tour-step {
  "id": "welcome",
  "say": "This tour drafts a straight skirt block from four measurements: half the back and half the front, each with a dart, made into two pieces. On the way it covers points, lines and curves placed by formula, variables, splitting an edge, and pieces.\n\nDo each step yourself, or click Show me and the app does it."
} -->

This tutorial drafts a straight skirt block from four measurements: half the
back and half the front, each with a dart, made into two pieces ready to print.
On the way it covers points, lines and curves placed by formula, variables,
splitting an edge, and pieces.

The finished pattern is in the documentation's examples:
[skirt-block.sloper](../examples/skirt-block/skirt-block.sloper), with its
measurements in [skirt.slm](../examples/skirt-block/skirt.slm). Open it at any
point to compare.

!!! note "Units"

    This tutorial works in millimetres. Before you start, set Edit →
    Preferences → Unit to Millimetres, so the new pattern is in mm.

!!! tip "Point names"

    The app names each new point with the next free letter: A, B, C and so
    on. Make the points in the order the tutorial gives and their names match
    the text. Lines and curves are named after their ends, such as
    `Line_A_D`.

## 1. Measurements and variables

<!-- tour-step {
  "id": "measurements",
  "say": "The tour has given the pattern the tutorial's four measurements: waist, hip, waist_to_hip and skirt_length. Open the Measurements tab to see them. A formula reads one with @, as @hip.",
  "point": {"tab": "measurements"},
  "wait": {"tab": "measurements"},
  "do": [
    {"open": "measurements"}
  ],
  "more": [
    {"page": "measure/in-design.md#the-measurements-tab", "label": "The Measurements tab"}
  ]
} -->

Save [skirt.slm](../examples/skirt-block/skirt.slm) in a folder of its own. It
holds four measurements:

| Key | Value | What it is |
| --- | --- | --- |
| `waist` | 660 | Waist circumference |
| `hip` | 920 | Hip circumference at the fullest part |
| `waist_to_hip` | 200 | Waist to hip line, at the side |
| `skirt_length` | 600 | Waist to hem, at the side |

In opensloper-design, start a new pattern (File → New), choose the measurement
file (File → Measurements → Open Set…) and save the pattern beside it as
`skirt-block.sloper`.

<!-- tour-step {
  "id": "variables",
  "say": "The block is worked out from a few values that several points share, kept as variables. In the Variables tab, add hip_ease, waist_ease, half_hip, back_hip, front_hip, suppression, side_take, back_dart and front_dart, as the tutorial's table gives them.",
  "point": {"tab": "variables"},
  "wait": {"variables": ["hip_ease", "waist_ease", "half_hip", "back_hip", "front_hip", "suppression", "side_take", "back_dart", "front_dart"]},
  "do": [
    {"open": "variables"},
    {"method": "add_variable", "params": {"name": "hip_ease", "formula": "40", "description": "Ease added round the hip"}},
    {"method": "add_variable", "params": {"name": "waist_ease", "formula": "10", "description": "Ease added round the waist"}},
    {"method": "add_variable", "params": {"name": "half_hip", "formula": "@hip / 2 + #hip_ease / 2", "description": "Half the hip, with its ease: the width of the block"}},
    {"method": "add_variable", "params": {"name": "back_hip", "formula": "#half_hip / 2 - 10", "description": "The back's width at the hip; the side seam sits 10 mm towards the back"}},
    {"method": "add_variable", "params": {"name": "front_hip", "formula": "#half_hip - #back_hip", "description": "The front's width at the hip"}},
    {"method": "add_variable", "params": {"name": "suppression", "formula": "(@hip + #hip_ease - @waist - #waist_ease) / 2", "description": "How much the half skirt narrows from hip to waist"}},
    {"method": "add_variable", "params": {"name": "side_take", "formula": "#suppression / 4", "description": "Taken in at the side seam, on each piece"}},
    {"method": "add_variable", "params": {"name": "back_dart", "formula": "#suppression * 0.3", "description": "Width of the back dart"}},
    {"method": "add_variable", "params": {"name": "front_dart", "formula": "#suppression * 0.2", "description": "Width of the front dart"}}
  ],
  "more": [
    {"page": "design/formulas.md#variables", "label": "Variables"}
  ]
} -->

The block is worked out from a few values that several points share, kept as
variables. Rather than type them, take them from the finished pattern: save
[skirt-block.sloper](../examples/skirt-block/skirt-block.sloper) somewhere
else, click Import… in the Variables tab and choose it. These are added:

| Name | Formula | What it is |
| --- | --- | --- |
| `hip_ease` | `40` | Ease added round the hip |
| `waist_ease` | `10` | Ease added round the waist |
| `half_hip` | `@hip / 2 + #hip_ease / 2` | Half the hip, with its ease: the width of the block |
| `back_hip` | `#half_hip / 2 - 10` | The back's width at the hip; the side seam sits 10 mm towards the back |
| `front_hip` | `#half_hip - #back_hip` | The front's width at the hip |
| `suppression` | `(@hip + #hip_ease - @waist - #waist_ease) / 2` | How much the half skirt narrows from hip to waist |
| `side_take` | `#suppression / 4` | Taken in at the side seam, on each piece |
| `back_dart` | `#suppression * 0.3` | Width of the back dart |
| `front_dart` | `#suppression * 0.2` | Width of the front dart |

The suppression is shared out: a quarter at each side seam, 30% in the back
dart and 20% in the front dart. To change one, click its Formula cell and
type; Add makes a new variable of your own.

## 2. The frame

<!-- tour-step {
  "id": "point-a",
  "say": "The frame is a rectangle as wide as the block and as long as the skirt. Choose the Point tool and click in open space for A, the waist at centre back. In the properties, set its X and Y to 0.",
  "point": {"tool": "point"},
  "wait": {"objects": ["A"]},
  "do": [
    {"choose": "point"},
    {"click": {"x": 0, "y": 0}},
    {"choose": "select"},
    {"select": ["A"]},
    {"set": "x", "value": "0"},
    {"set": "y", "value": "0"}
  ],
  "more": [
    {"page": "design/drawing.md#snapping-decides-the-operation", "label": "Snapping"}
  ]
} -->

<!-- tour-step {
  "id": "hip-hem",
  "say": "With the Point tool, click straight below A, about 200 mm down, for B, the hip at centre back. Click the wand at the right of its Length and choose @waist_to_hip. Then click straight below B, about 400 mm further down, for C, the hem. C is measured from B, the nearer point: type @skirt_length - @waist_to_hip in its Length.",
  "point": {"tool": "point"},
  "wait": {"objects": ["B", "C"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "A", "dx": 0, "dy": 200}},
    {"click": {"from": "B", "dx": 0, "dy": 400}},
    {"choose": "select"},
    {"select": ["B"]},
    {"set": "length", "value": "@waist_to_hip"},
    {"select": ["C"]},
    {"set": "length", "value": "@skirt_length - @waist_to_hip"}
  ],
  "more": [
    {"page": "design/formulas.md#formula-suggestions", "label": "Formula suggestions"}
  ]
} -->

<!-- tour-step {
  "id": "widths",
  "say": "Click level with A, to its right, for D, the waist at centre front, and type #half_hip in its Length: after # the field lists the variables. Then click straight below D, level with B, for E: D is nearer, so E is measured from D, with Length @waist_to_hip. Last, click straight below E, level with C, for F: E is nearer, so its Length is @skirt_length - @waist_to_hip, as C's.",
  "point": {"tool": "point"},
  "wait": {"objects": ["D", "E", "F"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "A", "dx": 480, "dy": 0}},
    {"click": {"from": "D", "dx": 0, "dy": 200}},
    {"click": {"from": "E", "dx": 0, "dy": 400}},
    {"choose": "select"},
    {"select": ["D"]},
    {"set": "length", "value": "#half_hip"},
    {"select": ["E"]},
    {"set": "length", "value": "@waist_to_hip"},
    {"select": ["F"]},
    {"set": "length", "value": "@skirt_length - @waist_to_hip"}
  ]
} -->

The frame is a rectangle as wide as the block and as long as the skirt, with
the waist at the top, the hip line and the hem.

1. Choose the Point tool (++p++) and click to make the first point, **A**. In
   the properties, set X and Y to `0`. It is the waist at centre back.
2. Click straight below A, about 200 mm down: the status bar says
   *New point … below A*. This makes **B**, an offset point measured from A,
   the hip at centre back. Its Length is the distance you clicked. Rather
   than type the formula, click the wand button, **f**, at the right of
   Length: a list opens of formulas close to that length. Choose
   `@waist_to_hip` and B moves to exactly 200 mm below A.

    If `@waist_to_hip` is missing from the list, keep the wand open and drag
    B closer to 200 mm below A. The suggestions update as you drag. See
    [Formula suggestions](../design/formulas.md#formula-suggestions).

3. Click straight below B, about 400 mm further down, for **C**, the hem at
   centre back. The click lines up with A and B, and the nearer point wins,
   so C is measured from B: type `@skirt_length - @waist_to_hip` in Length,
   the skirt's length less the hip's.
4. Click level with A, to its right, for **D**, the waist at centre front.
   Its length is a variable: type `#half_hip` in Length. After `#` the field
   lists the variables to choose from, so there is little to type.
5. Click straight below D, level with B, for **E**. It lines up with both,
   and D is nearer, so E is measured from D: take `@waist_to_hip` from the
   wand. Then click straight below E, level with C, for **F**: E is the
   nearer point, so F's Length is `@skirt_length - @waist_to_hip`, as C's.

!!! tip "The nearer point wins"

    When a click lines up with two points, the new point is measured from
    the nearer one. The status bar says which, as *New point … below B*.

<!-- tour-step {
  "id": "frame-lines",
  "say": "Now the lines. With the Line tool, click A then D, and set the line's Role to Construction: it is only a guide. Draw B to E as Construction too. Then draw A to C, D to F and C to F as outlines, and name the first two Centre_back and Centre_front.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Line_A_D", "Line_B_E", "Centre_back", "Centre_front", "Line_C_F"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "A"}},
    {"click": {"on": "D"}},
    {"choose": "line"},
    {"click": {"on": "B"}},
    {"click": {"on": "E"}},
    {"choose": "line"},
    {"click": {"on": "A"}},
    {"click": {"on": "C"}},
    {"choose": "line"},
    {"click": {"on": "D"}},
    {"click": {"on": "F"}},
    {"choose": "line"},
    {"click": {"on": "C"}},
    {"click": {"on": "F"}},
    {"choose": "select"},
    {"select": ["Line_A_D"]},
    {"set": "role", "value": "Construction"},
    {"select": ["Line_B_E"]},
    {"set": "role", "value": "Construction"},
    {"select": ["Line_A_C"]},
    {"set": "name", "value": "Centre_back"},
    {"select": ["Line_D_F"]},
    {"set": "name", "value": "Centre_front"}
  ],
  "more": [
    {"page": "design/drawing.md#lines-and-curves", "label": "Lines and curves"}
  ]
} -->

Now the lines. With the Line tool (++l++), click A then D: the clicks snap to
the points you made, and the line is named `Line_A_D`. Set its Role to
Construction in the properties, since it is only a guide. Then draw:

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Line_B_E` | B | E | Construction |
| `Centre_back` | A | C | Outline |
| `Centre_front` | D | F | Outline |
| `Line_C_F` | C | F | Outline |

Name the two centre lines **Centre_back** and **Centre_front** in the
properties: later steps fold and sew along them, and a name says which is
which.

![The frame](images/skirt-1-frame.svg){ .draft }

Change a measurement in the Measurements tab and click Save, or try the slider
at the bottom of it, and the frame follows.

## 3. The side seam

The side seam sits at the back's width from centre back, and goes in at the
waist by the side take.

<!-- tour-step {
  "id": "side-points",
  "say": "The side seam sits at the back's width from centre back. With the Point tool, click on Line_B_E a little left of its middle for G, and on Line_C_F for H, each with Distance or ratio #back_hip. On the waist line, Line_A_D, click nearer A for I, with #back_hip - #side_take, and nearer D for J, with #front_hip - #side_take.",
  "point": {"tool": "point"},
  "wait": {"objects": ["G", "H", "I", "J"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_B_E", "at": 0.45}},
    {"click": {"along": "Line_C_F", "at": 0.45}},
    {"click": {"along": "Line_A_D", "at": 0.4}},
    {"click": {"along": "Line_A_D", "at": 0.55}},
    {"choose": "select"},
    {"select": ["G"]},
    {"set": "value", "value": "#back_hip"},
    {"select": ["H"]},
    {"set": "value", "value": "#back_hip"},
    {"select": ["I"]},
    {"set": "value", "value": "#back_hip - #side_take"},
    {"select": ["J"]},
    {"set": "value", "value": "#front_hip - #side_take"}
  ]
} -->

With the Point tool, click on `Line_B_E` a little left of its middle, nearer
B. This makes **G**, a point along the edge, measured from its nearer end.
Open the wand beside its Distance or ratio and choose `#back_hip`. Do the
same on `Line_C_F` for **H**: type `#back_hip`, or take it from the wand.

On the waist line, `Line_A_D`, make **I** nearer A, with Distance or ratio
`#back_hip - #side_take`, and **J** nearer D, with `#front_hip - #side_take`.
J is measured from D, the end it is nearer, so the front is measured from
centre front.

<!-- tour-step {
  "id": "side-curves",
  "say": "With the Curve tool, draw a curve from I to G, the back's hip, and one from J to G, the front's. Then with the Line tool draw G to H down the side.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Curve_I_G", "Curve_J_G", "Line_G_H"], "match": "kind"},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "I"}},
    {"click": {"on": "G"}},
    {"choose": "curve"},
    {"click": {"on": "J"}},
    {"click": {"on": "G"}},
    {"choose": "line"},
    {"click": {"on": "G"}},
    {"click": {"on": "H"}}
  ]
} -->

<!-- tour-step {
  "id": "curve-handles",
  "say": "Select each curve and set its handles, so the seam curves out over the hip. Curve_I_G: Start angle 275, End angle 90. Curve_J_G: Start angle 265, End angle 90. Both handles of both are @waist_to_hip / 3.",
  "point": {"object": "Curve_I_G"},
  "wait": {"objects": ["Curve_I_G", "Curve_J_G"]},
  "do": [
    {"choose": "select"},
    {"select": ["Curve_I_G"]},
    {"set": "angle1", "value": "275"},
    {"set": "length1", "value": "@waist_to_hip / 3"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "@waist_to_hip / 3"},
    {"select": ["Curve_J_G"]},
    {"set": "angle1", "value": "265"},
    {"set": "length1", "value": "@waist_to_hip / 3"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "@waist_to_hip / 3"}
  ],
  "picture": {"image": "skirt-curve-handles.png", "of": {"property": "angle1"}, "when": "done", "margin": 220}
} -->

With the Curve tool (++c++), draw a curve from I to G, the back's hip, and one
from J to G, the front's. Select each and set its handles, so the seam curves
out over the hip and runs straight down below it:

| Curve | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- |
| `Curve_I_G` | `275` | `@waist_to_hip / 3` | `90` | `@waist_to_hip / 3` |
| `Curve_J_G` | `265` | `@waist_to_hip / 3` | `90` | `@waist_to_hip / 3` |

Angles point the way the handle goes: 270 is straight down, and the end angle
points back along the curve, so 90 is straight up. Finally draw the line
`Line_G_H` down the side.

![A curve's handles in the properties](images/skirt-curve-handles.png){ .app }

<!-- tour-step {
  "id": "split",
  "say": "A piece is made of whole edges, so split the hem where the side seam meets it. Select Line_C_F and H, and choose Split Edge. The hem becomes Line_C_H and Line_H_F.",
  "point": {"command": "splitEdge"},
  "wait": {"objects": ["Line_C_H", "Line_H_F"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_C_F", "H"]},
    {"command": "splitEdge"}
  ]
} -->

The hem is still one edge, and a piece is made of whole edges, so split it
where the side seam meets it: select `Line_C_F` and H, then Tools → Edge →
Split Edge. The hem is now two parts, `Line_C_H` and `Line_H_F`.

![The side seam](images/skirt-2-side.svg){ .draft }

## 4. The darts and the waist

Each dart is centred on its half of the waist, with its two sides half the
dart's width either side of the centre. All six points are on the waist line,
measured from centre back (A) for the back dart and centre front (D) for the
front: click nearer the end they are measured from.

<!-- tour-step {
  "id": "back-dart",
  "say": "The back dart: with the Point tool, click on Line_A_D nearer A, a little away from the points there, for K, L and M. Set their Distance or ratio to (#back_hip - #side_take) / 2 for K, the dart's centre, (#back_hip - #side_take - #back_dart) / 2 for L and (#back_hip - #side_take + #back_dart) / 2 for M. Then click straight below K for N, the dart's point, with Length 140.",
  "point": {"tool": "point"},
  "wait": {"objects": ["K", "L", "M", "N"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_A_D", "at": 0.2}},
    {"click": {"along": "Line_A_D", "at": 0.15}},
    {"click": {"along": "Line_A_D", "at": 0.25}},
    {"choose": "select"},
    {"select": ["K"]},
    {"set": "value", "value": "(#back_hip - #side_take) / 2"},
    {"select": ["L"]},
    {"set": "value", "value": "(#back_hip - #side_take - #back_dart) / 2"},
    {"select": ["M"]},
    {"set": "value", "value": "(#back_hip - #side_take + #back_dart) / 2"},
    {"choose": "point"},
    {"click": {"from": "K", "dx": 0, "dy": 140}},
    {"choose": "select"},
    {"select": ["N"]},
    {"set": "length", "value": "140"}
  ]
} -->

Make the back dart first, its three points on the waist and then its point:

| Point | Distance or ratio | Measured from |
| --- | --- | --- |
| K, the back dart's centre | `(#back_hip - #side_take) / 2` | A |
| L | `(#back_hip - #side_take - #back_dart) / 2` | A |
| M | `(#back_hip - #side_take + #back_dart) / 2` | A |

Click a little away from points already there, or the click reuses them, and
then type the distance. Then click straight below K for **N**, the dart's
point, with Length `140`.

<!-- tour-step {
  "id": "front-dart",
  "say": "The front dart the same way, measured from D: click on Line_A_D nearer D for O, P and Q, with (#front_hip - #side_take) / 2, (#front_hip - #side_take - #front_dart) / 2 and (#front_hip - #side_take + #front_dart) / 2. Then click straight below O for R, with Length 90.",
  "point": {"tool": "point"},
  "wait": {"objects": ["O", "P", "Q", "R"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_A_D", "at": 0.78}},
    {"click": {"along": "Line_A_D", "at": 0.81}},
    {"click": {"along": "Line_A_D", "at": 0.75}},
    {"choose": "select"},
    {"select": ["O"]},
    {"set": "value", "value": "(#front_hip - #side_take) / 2"},
    {"select": ["P"]},
    {"set": "value", "value": "(#front_hip - #side_take - #front_dart) / 2"},
    {"select": ["Q"]},
    {"set": "value", "value": "(#front_hip - #side_take + #front_dart) / 2"},
    {"choose": "point"},
    {"click": {"from": "O", "dx": 0, "dy": 90}},
    {"choose": "select"},
    {"select": ["R"]},
    {"set": "length", "value": "90"}
  ]
} -->

The front dart the same way:

| Point | Distance or ratio | Measured from |
| --- | --- | --- |
| O, the front dart's centre | `(#front_hip - #side_take) / 2` | D |
| P | `(#front_hip - #side_take - #front_dart) / 2` | D |
| Q | `(#front_hip - #side_take + #front_dart) / 2` | D |

and **R** straight below O, Length `90`.

<!-- tour-step {
  "id": "dart-lines",
  "say": "With the Line tool, draw the darts' sides: L to N to M at the back, P to R to Q at the front. Then the waist between the darts: A to L, M to I, J to Q and P to D.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Line_L_N", "Line_N_M", "Line_P_R", "Line_R_Q", "Line_A_L", "Line_M_I", "Line_J_Q", "Line_P_D"], "match": "kind"},
  "do": [
    {"choose": "line"},
    {"click": {"on": "L"}},
    {"click": {"on": "N"}},
    {"click": {"on": "M"}},
    {"choose": "line"},
    {"click": {"on": "P"}},
    {"click": {"on": "R"}},
    {"click": {"on": "Q"}},
    {"choose": "line"},
    {"click": {"on": "A"}},
    {"click": {"on": "L"}},
    {"choose": "line"},
    {"click": {"on": "M"}},
    {"click": {"on": "I"}},
    {"choose": "line"},
    {"click": {"on": "J"}},
    {"click": {"on": "Q"}},
    {"choose": "line"},
    {"click": {"on": "P"}},
    {"click": {"on": "D"}}
  ]
} -->

Draw the dart's sides as outlines, L to N and N to M at the back, P to R and
R to Q at the front, then the waist between the darts:

| Line | From | To |
| --- | --- | --- |
| `Line_A_L` | A | L |
| `Line_M_I` | M | I |
| `Line_J_Q` | J | Q |
| `Line_P_D` | P | D |

![The darts and the waist](images/skirt-3-darts.svg){ .draft }

## 5. Pieces

<!-- tour-step {
  "id": "pieces",
  "say": "With the Piece tool, click inside the back, then inside the front. Each piece is made from the outlines round the click. Name them Back and Front.",
  "point": {"tool": "piece"},
  "wait": {"objects": ["Back", "Front"], "match": "kind"},
  "do": [
    {"choose": "piece"},
    {"click": {"from": "A", "dx": 100, "dy": 400}},
    {"set": "name", "value": "Back"},
    {"click": {"from": "D", "dx": -100, "dy": 400}},
    {"set": "name", "value": "Front"}
  ],
  "more": [
    {"page": "design/pieces.md#make-a-piece", "label": "Pieces"}
  ]
} -->

<!-- tour-step {
  "id": "piece-settings",
  "say": "The back is cut twice, as a left and a right: select Back, set Cut to 2 and tick Mirrored. The front is cut once on the fold: select Front and choose Centre_front under Fold.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["Back", "Front"]},
  "do": [
    {"choose": "select"},
    {"select": ["Back"]},
    {"set": "cut", "value": "2"},
    {"set": "mirrored", "value": "true"},
    {"select": ["Front"]},
    {"set": "fold", "value": "Centre_front"}
  ],
  "more": [
    {"page": "design/pieces.md#cut-and-fold", "label": "Cut and fold"}
  ],
  "picture": {"image": "skirt-fold.png", "of": {"property": "fold"}, "when": "done", "margin": 220}
} -->

<!-- tour-step {
  "id": "notch",
  "say": "Mark the hip on the side seam: with the Notch tool, click on G, just where it meets Line_G_H. The notch goes on both pieces, so they match when sewn.",
  "point": {"tool": "notch"},
  "wait": {"objects": ["Back", "Front"]},
  "do": [
    {"choose": "notch"},
    {"click": {"along": "Line_G_H", "at": 0.002}}
  ],
  "more": [
    {"page": "design/pieces.md#notches", "label": "Notches"}
  ]
} -->

Choose the Piece tool (++k++) and click inside the back, then inside the
front. Each piece is made from the outlines around the click; the construction
lines are left out. Name them **Back** and **Front** in the properties: the
names are printed on the pieces.

- The back is cut twice, as a left and a right: select Back and set Cut to `2`
  and tick Mirrored.
- The front is cut once on the fold at centre front: select Front and choose
  Centre_front under Fold. Its allowance there drops to nothing and the label
  reads *Front, cut 1 on fold*.
- Mark the hip on the side seam: choose the Notch tool (++t++) and click on G
  where it meets `Line_G_H`. The notch goes on both pieces, so they match when
  sewn.

Both pieces start with a 10 mm seam allowance and a grainline straight down.

![The front on the fold](images/skirt-fold.png){ .app }

![The finished pieces](images/skirt-4-pieces.svg){ .draft }

## 6. Seams

Seams say which edges are sewn together, so the app checks their lengths and
the [drape app](../drape/index.md) knows what to sew.

<!-- tour-step {
  "id": "seams",
  "say": "Seams say which edges are sewn together, so the app checks their lengths. With the Seam tool, click side A, press Tab, click side B and press Enter. Make Side, Centre_back_seam, Back_dart and Front_dart, as the tutorial gives them, and press Flip in Centre_back_seam's properties.",
  "point": {"tool": "seam"},
  "wait": {"objects": ["Side", "Centre_back_seam", "Back_dart", "Front_dart"]},
  "do": [
    {"choose": "seam"},
    {"method": "add_seam", "params": {"name": "Side", "sideA": [{"piece": "Front", "edge": "Curve_J_G"}, {"piece": "Front", "edge": "Line_G_H"}], "sideB": [{"piece": "Back", "edge": "Curve_I_G"}, {"piece": "Back", "edge": "Line_G_H"}]}},
    {"method": "add_seam", "params": {"name": "Centre_back_seam", "sideA": [{"piece": "Back", "edge": "Centre_back"}], "sideB": [{"piece": "Back", "edge": "Centre_back"}]}},
    {"method": "flip_seam", "params": {"name": "Centre_back_seam"}},
    {"method": "add_seam", "params": {"name": "Back_dart", "sideA": [{"piece": "Back", "edge": "Line_L_N"}], "sideB": [{"piece": "Back", "edge": "Line_N_M"}]}},
    {"method": "add_seam", "params": {"name": "Front_dart", "sideA": [{"piece": "Front", "edge": "Line_R_Q"}], "sideB": [{"piece": "Front", "edge": "Line_P_R"}]}}
  ],
  "more": [
    {"page": "design/pieces.md#seams", "label": "Seams"}
  ]
} -->

Choose the Seam tool (++e++). The side seam runs over two edges on each piece,
the hip curve and the straight edge below it, and the straight edge is shared:
click on its front side to pick the front.

- Side seam: click `Curve_J_G`, then `Line_G_H` on the front side, press
  ++tab++, click `Curve_I_G`, then `Line_G_H` on the back side, and press
  ++enter++. Name it **Side** in the Objects tab.
- Centre back: the two backs are sewn along Centre_back. Click Centre_back,
  press ++tab++, click it again, and press ++enter++; name it
  **Centre_back_seam**. Both copies' edges run the same way, from the waist
  down, so press **Flip** in its properties to pair waist with waist.
- Darts: each dart is a seam between its two legs. Click `Line_L_N`, ++tab++,
  `Line_N_M`, ++enter++ for **Back_dart**, and `Line_R_Q`, ++tab++,
  `Line_P_R`, ++enter++ for **Front_dart**.

Every side matches its partner, so the status bar shows no problems.

## 7. Drape it

Save the pattern and choose File → Drape… (++ctrl+d++). The drape app opens
with the skirt guessed onto the body:

- the front on the centre front, its fold down the middle;
- the two backs either side of the centre back, meeting there;
- the waist just below the body's waist.

Turn the view round the body, or use View → Back, to see the backs.

Click the front, and open the Properties tab. Under **Zone of the body** it is
in **Torso front**, at a level such as `#crotch + 5`: the middle of its fold is
5 mm above the body's crotch line. The two backs are in **Torso back**, at the
same level, about 45° either side of the centre.

Because the pieces are placed in zones, they follow the body. Change the
skirt's measurements, save them, and the drape moves the pieces to the new
body. See [Place a piece in a zone of the body](../drape/placing.md#place-a-piece-in-a-zone-of-the-body)
for each setting, and [Drape in Blender](../drape/blender.md) to see it hang.

## What next

<!-- tour-step {
  "id": "done",
  "say": "The skirt block is drafted. Change a measurement or the ease and watch the whole block follow. Save the pattern to keep it: the measurements are saved beside it as skirt.slm."
} -->

- Change the measurements, or the ease, and watch the whole block follow.
- Open File → Publish… to lay the pieces out and print them.
- Drape the example's skirt in Blender: its drape file, beside the pattern,
  has the pieces placed already.
- Read [Measurements and formulas](../design/formulas.md) and
  [Pieces](../design/pieces.md) for more on each step.
