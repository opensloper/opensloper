---
title: "Draft a trouser block from measurements"
description: "Draft a straight-leg trouser block from body measurements: crotch curves, inside legs that match in length, darts, mirrored pairs and seams."
---

<!-- tour {
  "title": "A trouser block",
  "description": "Draft a straight-leg trouser block from body measurements: crotch curves, inside legs that match in length, darts, mirrored pairs and seams.",
  "units": "cm",
  "measurements": "examples/measurements/size-table.slm"
} -->

# A trouser block

<!-- tour-step {
  "id": "welcome",
  "say": "This tour drafts a straight-leg trouser block for a woven fabric: a front and a back, each with one dart, cut in pairs. New here are a crotch curve that carries on smoothly from a straight edge, a compass step that makes two inside legs the same length, darts from the Features tab, and an edge sewn to its own mirror image.\n\nIt is longer than the skirt block, so take that tour first. Do each step yourself, or click Show me and the app does it."
} -->

This tutorial drafts a straight-leg trouser block for a woven fabric: a front
and a back, each with one dart, cut in pairs. It ends 5 cm above the floor.

It is longer than the [skirt block](skirt-block.md), so do that one first. New
here are:

- a crotch curve that carries on smoothly from a straight edge;
- a point found with a compass step, so that two inside legs are the same
  length;
- darts from the Features tab in a block of your own;
- an edge sewn to its own mirror image.

The finished pattern is in the documentation's examples:
[trouser-block.sloper](../examples/trouser-block/trouser-block.sloper). Open it
at any point to compare.

!!! note "A block to learn from"

    This is a starting point for learning, not a tested fit. It has no
    waistband, pockets or opening. Sew a test version in cheap fabric first,
    and check that you can sit and bend in it.

!!! note "Units"

    This tutorial works in centimetres. Before you start, set Edit →
    Preferences → Unit to Centimetres, so the new pattern is in cm.

!!! tip "Point names"

    The app names each new point with the next free letter. Make the points in
    the order the tutorial gives and their names match the text.

## 1. Measurements and variables

<!-- tour-step {
  "id": "measurements",
  "say": "The tour has given the pattern an example size table. Open the Measurements tab and set Size to 12, the size the tutorial uses. The trousers follow whichever size you choose.",
  "point": {"tab": "measurements"},
  "wait": {"tab": "measurements"},
  "do": [
    {"open": "measurements"}
  ],
  "more": [
    {"page": "measure/in-design.md#the-measurements-tab", "label": "The Measurements tab"}
  ]
} -->

1. Save [size-table.slm](../examples/measurements/size-table.slm) in a folder of
   its own.
2. Start a new pattern (File → New) and save it in the same folder as
   `trouser-block.sloper`.
3. Choose File → Measurements → Open Set… and open the size table. In the web
   app, Open Set… is in the *Measurements…* box on the toolbar.
4. In the Measurements tab, set **Size** to `12`.

The block uses eight measurements from it:

| Key | Size 12 | What it is |
| --- | --- | --- |
| `waist_circumference` | 74 cm | Around the natural waist |
| `hip_circumference` | 98 cm | Around the fullest part of the hips |
| `waist_to_hip_side` | 21 cm | Waist to hip line, at the side |
| `waist_to_knee` | 59 cm | Waist to knee, at the side |
| `rise` | 27.9 cm | From the waist to the chair, sitting down |
| `inside_leg` | 77.5 cm | From the crotch to the floor, inside the leg |
| `knee_circumference` | 37 cm | Around the knee |
| `ankle_circumference` | 23 cm | Around the ankle |

<!-- tour-step {
  "id": "variables",
  "say": "The block is worked out from sixteen variables: the ease, the widths at the knee and hem, and how the waist is taken in. In the Variables tab, add them as the tutorial's table gives them. Quicker, click Import… and choose the finished pattern, trouser-block.sloper, which Read more has to download; or click Show me.",
  "point": {"tab": "variables"},
  "wait": {"variables": ["hip_ease", "waist_ease", "crotch_ease", "knee_width", "hem_width", "leg_length", "crotch_depth", "front_hip", "back_hip", "front_fork", "back_fork", "suppression", "side_take", "front_dart", "back_dart", "leg_half"]},
  "do": [
    {"open": "variables"},
    {"method": "add_variable", "params": {"name": "hip_ease", "formula": "5", "description": "Ease added round the hips"}},
    {"method": "add_variable", "params": {"name": "waist_ease", "formula": "1", "description": "Ease added round the waist"}},
    {"method": "add_variable", "params": {"name": "crotch_ease", "formula": "1", "description": "How far the crotch is dropped below the sitting rise"}},
    {"method": "add_variable", "params": {"name": "knee_width", "formula": "@knee_circumference + 7", "description": "Round the finished leg at the knee"}},
    {"method": "add_variable", "params": {"name": "hem_width", "formula": "@ankle_circumference + 15", "description": "Round the finished leg at the hem"}},
    {"method": "add_variable", "params": {"name": "leg_length", "formula": "@rise + @inside_leg - 5", "description": "From the waist to the hem"}},
    {"method": "add_variable", "params": {"name": "crotch_depth", "formula": "@rise + #crotch_ease", "description": "From the waist to the crotch line"}},
    {"method": "add_variable", "params": {"name": "front_hip", "formula": "(@hip_circumference + #hip_ease) / 4 - 1", "description": "The front's width at the hips"}},
    {"method": "add_variable", "params": {"name": "back_hip", "formula": "(@hip_circumference + #hip_ease) / 4 + 1", "description": "The back's width at the hips: 2 cm more than the front"}},
    {"method": "add_variable", "params": {"name": "front_fork", "formula": "@hip_circumference / 20", "description": "How far the front runs past its centre at the crotch"}},
    {"method": "add_variable", "params": {"name": "back_fork", "formula": "@hip_circumference / 10", "description": "How far the back runs past its centre at the crotch"}},
    {"method": "add_variable", "params": {"name": "suppression", "formula": "(@hip_circumference + #hip_ease - @waist_circumference - #waist_ease) / 4", "description": "How much each quarter narrows from hips to waist"}},
    {"method": "add_variable", "params": {"name": "side_take", "formula": "#suppression * 0.4", "description": "Taken in at the side seam, on each piece"}},
    {"method": "add_variable", "params": {"name": "front_dart", "formula": "(#suppression - 1 - #side_take) * 0.7", "description": "Width of the front dart; the rest is taken in at the centre front"}},
    {"method": "add_variable", "params": {"name": "back_dart", "formula": "(#suppression + 1 - #side_take) * 0.55", "description": "Width of the back dart; the rest is taken in at the centre back"}},
    {"method": "add_variable", "params": {"name": "leg_half", "formula": "(#front_hip + #front_fork) / 2", "description": "From the crease to the side seam, at the crotch line, on the front"}}
  ],
  "more": [
    {"page": "design/formulas.md", "label": "Measurements and formulas"}
  ]
} -->

Then the variables. Take them from the finished pattern: save
[trouser-block.sloper](../examples/trouser-block/trouser-block.sloper) in
another folder, click Import… in the Variables tab and choose it. These are
added:

| Name | Formula | What it is |
| --- | --- | --- |
| `hip_ease` | `5` | Ease added round the hips |
| `waist_ease` | `1` | Ease added round the waist |
| `crotch_ease` | `1` | How far the crotch is dropped below the sitting rise |
| `knee_width` | `@knee_circumference + 7` | Round the finished leg at the knee |
| `hem_width` | `@ankle_circumference + 15` | Round the finished leg at the hem |
| `leg_length` | `@rise + @inside_leg - 5` | From the waist to the hem |
| `crotch_depth` | `@rise + #crotch_ease` | From the waist to the crotch line |
| `front_hip` | `(@hip_circumference + #hip_ease) / 4 - 1` | The front's width at the hips |
| `back_hip` | `(@hip_circumference + #hip_ease) / 4 + 1` | The back's width at the hips |
| `front_fork` | `@hip_circumference / 20` | How far the front runs past its centre at the crotch |
| `back_fork` | `@hip_circumference / 10` | How far the back runs past its centre at the crotch |
| `suppression` | `(@hip_circumference + #hip_ease - @waist_circumference - #waist_ease) / 4` | How much each quarter narrows from hips to waist |
| `side_take` | `#suppression * 0.4` | Taken in at the side seam, on each piece |
| `front_dart` | `(#suppression - 1 - #side_take) * 0.7` | Width of the front dart |
| `back_dart` | `(#suppression + 1 - #side_take) * 0.55` | Width of the back dart |
| `leg_half` | `(#front_hip + #front_fork) / 2` | From the crease to the side seam, at the crotch line, on the front |

Two of them give trousers their shape:

- The **fork** is the part that runs between the legs. The back's is twice the
  front's, as there is more body to go round at the back.
- The **suppression** is shared by the side seam, the dart and the centre seam.
  The dart gets most of what the side leaves, and the centre gets the rest.

## 2. The front's points

The centre front is on the left, with the side seam to its right.

### The top

<!-- tour-step {
  "id": "front-centre",
  "say": "The centre front is on the left. With the Point tool, click in open space for A, the waist, and set its X and Y to 0. Click straight below A, about 20 cm down, for B, the hips, Length @waist_to_hip_side. Click straight below B, about 8 cm down, for C, the crotch line, Length #crotch_depth - @waist_to_hip_side.",
  "point": {"tool": "point"},
  "wait": {"objects": ["A", "B", "C"]},
  "do": [
    {"choose": "point"},
    {"click": {"x": 0, "y": 0}},
    {"choose": "select"},
    {"select": ["A"]},
    {"set": "x", "value": "0"},
    {"set": "y", "value": "0"},
    {"choose": "point"},
    {"click": {"from": "A", "dx": 0, "dy": 20}},
    {"click": {"from": "B", "dx": 0, "dy": 8}},
    {"choose": "select"},
    {"select": ["B"]},
    {"set": "length", "value": "@waist_to_hip_side"},
    {"select": ["C"]},
    {"set": "length", "value": "#crotch_depth - @waist_to_hip_side"}
  ],
  "more": [
    {"page": "design/drawing.md#snapping-decides-the-operation", "label": "Snapping"}
  ]
} -->

<!-- tour-step {
  "id": "front-waist",
  "say": "Click level with B, about 23 cm to its right, for D, the hips at the side, Length #front_hip. Click level with A, about 19 cm to its right, for E, the waist at the side, Length #front_hip - #side_take. Click level with A again, about 5 cm to its right, for F, Length #suppression - 1 - #side_take - #front_dart. F is the waist at the centre, taken in, and moves close to A.",
  "point": {"tool": "point"},
  "wait": {"objects": ["D", "E", "F"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "B", "dx": 23, "dy": 0}},
    {"click": {"from": "A", "dx": 19, "dy": 0}},
    {"click": {"from": "A", "dx": 5, "dy": 0}},
    {"choose": "select"},
    {"select": ["D"]},
    {"set": "length", "value": "#front_hip"},
    {"select": ["E"]},
    {"set": "length", "value": "#front_hip - #side_take"},
    {"select": ["F"]},
    {"set": "length", "value": "#suppression - 1 - #side_take - #front_dart"}
  ]
} -->

1. With the Point tool (++p++), click in open space for **A**, the waist at
   the centre front. Set its X and Y to `0`.
2. Make five more points. Click where the table says, about that far away, then
   type the Length:

| Point | Click | Length | What it is |
| --- | --- | --- | --- |
| B | 20 cm below A | `@waist_to_hip_side` | The hips at the centre |
| C | 8 cm below B | `#crotch_depth - @waist_to_hip_side` | The crotch line |
| D | 23 cm right of B | `#front_hip` | The hips at the side |
| E | 19 cm right of A | `#front_hip - #side_take` | The waist at the side |
| F | 5 cm right of A | `#suppression - 1 - #side_take - #front_dart` | The waist at the centre, taken in |

Each click has to line up with the point it is measured from. The status bar
says which that is, as *New point … below B*. F moves to about 1 cm from A.

### The leg

<!-- tour-step {
  "id": "front-crease",
  "say": "The crease runs down the middle of the leg. Click level with C, about 10 cm to its right, for G, Length #leg_half - #front_fork. Click straight below G, about 25 cm down, for H, the knee, Length @waist_to_knee - #crotch_depth. Click straight below H, about 30 cm down, for I, the hem, Length #leg_length - @waist_to_knee.",
  "point": {"tool": "point"},
  "wait": {"objects": ["G", "H", "I"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "C", "dx": 10, "dy": 0}},
    {"click": {"from": "G", "dx": 0, "dy": 25}},
    {"click": {"from": "H", "dx": 0, "dy": 30}},
    {"choose": "select"},
    {"select": ["G"]},
    {"set": "length", "value": "#leg_half - #front_fork"},
    {"select": ["H"]},
    {"set": "length", "value": "@waist_to_knee - #crotch_depth"},
    {"select": ["I"]},
    {"set": "length", "value": "#leg_length - @waist_to_knee"}
  ]
} -->

<!-- tour-step {
  "id": "front-widths",
  "say": "The knee and hem are the same distance each side of the crease. Click level with H, about 10 cm to its right for J, then about 10 cm to its left for K, both with Length #knee_width / 4 - 0.5. Click level with I, about 8 cm to its right for L, then about 8 cm to its left for M, both with Length #hem_width / 4 - 0.5.",
  "point": {"tool": "point"},
  "wait": {"objects": ["J", "K", "L", "M"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "H", "dx": 10, "dy": 0}},
    {"click": {"from": "H", "dx": -10, "dy": 0}},
    {"click": {"from": "I", "dx": 8, "dy": 0}},
    {"click": {"from": "I", "dx": -8, "dy": 0}},
    {"choose": "select"},
    {"select": ["J"]},
    {"set": "length", "value": "#knee_width / 4 - 0.5"},
    {"select": ["K"]},
    {"set": "length", "value": "#knee_width / 4 - 0.5"},
    {"select": ["L"]},
    {"set": "length", "value": "#hem_width / 4 - 0.5"},
    {"select": ["M"]},
    {"set": "length", "value": "#hem_width / 4 - 0.5"}
  ]
} -->

The crease runs down the middle of the leg. The knee and hem are measured out
from it, the same each way.

| Point | Click | Length | What it is |
| --- | --- | --- | --- |
| G | 10 cm right of C | `#leg_half - #front_fork` | The crease, on the crotch line |
| H | 25 cm below G | `@waist_to_knee - #crotch_depth` | The crease at the knee |
| I | 30 cm below H | `#leg_length - @waist_to_knee` | The crease at the hem |
| J | 10 cm right of H | `#knee_width / 4 - 0.5` | The knee at the side |
| K | 10 cm left of H | `#knee_width / 4 - 0.5` | The knee inside the leg |
| L | 8 cm right of I | `#hem_width / 4 - 0.5` | The hem at the side |
| M | 8 cm left of I | `#hem_width / 4 - 0.5` | The hem inside the leg |

The front leg is 2 cm narrower than the back all the way down. That is 0.5 cm
less than a quarter on each side of the crease here, and 0.5 cm more on the
back.

## 3. The front's outline

### The leg

<!-- tour-step {
  "id": "front-lines",
  "say": "With the Line tool, draw G to I, name it Front_crease and set its Role to Construction: it is only a guide. Then draw J to L, K to M and M to L, and name them Front_side_lower, Front_inside_lower and Front_hem.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Front_crease", "Front_side_lower", "Front_inside_lower", "Front_hem"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "G"}},
    {"click": {"on": "I"}},
    {"choose": "select"},
    {"select": ["Line_G_I"]},
    {"set": "name", "value": "Front_crease"},
    {"set": "role", "value": "Construction"},
    {"choose": "line"},
    {"click": {"on": "J"}},
    {"click": {"on": "L"}},
    {"choose": "select"},
    {"select": ["Line_J_L"]},
    {"set": "name", "value": "Front_side_lower"},
    {"choose": "line"},
    {"click": {"on": "K"}},
    {"click": {"on": "M"}},
    {"choose": "select"},
    {"select": ["Line_K_M"]},
    {"set": "name", "value": "Front_inside_lower"},
    {"choose": "line"},
    {"click": {"on": "M"}},
    {"click": {"on": "L"}},
    {"choose": "select"},
    {"select": ["Line_M_L"]},
    {"set": "name", "value": "Front_hem"}
  ]
} -->

With the Line tool (++l++), draw these. Name each in its properties, and set
the first one's Role to Construction:

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Front_crease` | G | I | Construction |
| `Front_side_lower` | J | L | Outline |
| `Front_inside_lower` | K | M | Outline |
| `Front_hem` | M | L | Outline |

![The front's points and lower leg](images/trouser-1-leg.svg){ .draft }

### The side

<!-- tour-step {
  "id": "front-side",
  "say": "With the Curve tool, draw E to D and D to J. Name them Front_side_top and Front_side_upper, and set their handles as the tutorial's table gives them. The second curve's end angle is read from the line below it, so the seam stays smooth at the knee.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Front_side_top", "Front_side_upper"]},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "E"}},
    {"click": {"on": "D"}},
    {"choose": "select"},
    {"select": ["Curve_E_D"]},
    {"set": "name", "value": "Front_side_top"},
    {"set": "angle1", "value": "285"},
    {"set": "length1", "value": "@waist_to_hip_side / 3"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "@waist_to_hip_side / 3"},
    {"choose": "curve"},
    {"click": {"on": "D"}},
    {"click": {"on": "J"}},
    {"choose": "select"},
    {"select": ["Curve_D_J"]},
    {"set": "name", "value": "Front_side_upper"},
    {"set": "angle1", "value": "270"},
    {"set": "length1", "value": "(@waist_to_knee - @waist_to_hip_side) / 3"},
    {"set": "angle2", "value": "Front_side_lower.angle + 180"},
    {"set": "length2", "value": "(@waist_to_knee - @waist_to_hip_side) / 3"}
  ],
  "more": [
    {"page": "design/formulas.md#reading-objects", "label": "Reading objects"}
  ]
} -->

With the Curve tool (++c++), draw two curves. Name them and set their handles:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `Front_side_top` | E | D | `285` | `@waist_to_hip_side / 3` | `90` | `@waist_to_hip_side / 3` |
| `Front_side_upper` | D | J | `270` | `(@waist_to_knee - @waist_to_hip_side) / 3` | `Front_side_lower.angle + 180` | `(@waist_to_knee - @waist_to_hip_side) / 3` |

- At D both curves run straight up and down, so they join smoothly.
- At J the end angle is read from the line below it. An end angle points back
  along the curve, so it is the line's angle turned right round. The seam stays
  smooth at the knee, however wide the hem is.

### The inside leg

<!-- tour-step {
  "id": "front-fork",
  "say": "With the Point tool, click level with C, about 4.5 cm to its left, for N, the crotch point, Length #front_fork. With the Line tool, draw N to K, name it Front_leg_line and set its Role to Construction. The curve's handles, and later the back's crotch point, are worked out from it.",
  "point": {"tool": "point"},
  "wait": {"objects": ["N", "Front_leg_line"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "C", "dx": -4.5, "dy": 0}},
    {"choose": "select"},
    {"select": ["N"]},
    {"set": "length", "value": "#front_fork"},
    {"choose": "line"},
    {"click": {"on": "N"}},
    {"click": {"on": "K"}},
    {"choose": "select"},
    {"select": ["Line_N_K"]},
    {"set": "name", "value": "Front_leg_line"},
    {"set": "role", "value": "Construction"}
  ]
} -->

<!-- tour-step {
  "id": "front-inside",
  "say": "With the Curve tool, draw N to K and name it Front_inside_upper. Set Start angle Front_leg_line.angle + 4, End angle Front_inside_lower.angle + 180, and both handles Front_leg_line.length / 3.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Front_inside_upper"]},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "N"}},
    {"click": {"on": "K"}},
    {"choose": "select"},
    {"select": ["Curve_N_K"]},
    {"set": "name", "value": "Front_inside_upper"},
    {"set": "angle1", "value": "Front_leg_line.angle + 4"},
    {"set": "length1", "value": "Front_leg_line.length / 3"},
    {"set": "angle2", "value": "Front_inside_lower.angle + 180"},
    {"set": "length2", "value": "Front_leg_line.length / 3"}
  ]
} -->

1. With the Point tool, click level with C, about 4.5 cm to its left, for
   **N**, Length `#front_fork`. It is the crotch point.
2. Draw a line from N to K. Name it **Front_leg_line** and set its Role to
   Construction. It is a guide: the curve's handles, and later the back's
   crotch point, are worked out from it.
3. Draw a curve from N to K:

| Curve | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- |
| `Front_inside_upper` | `Front_leg_line.angle + 4` | `Front_leg_line.length / 3` | `Front_inside_lower.angle + 180` | `Front_leg_line.length / 3` |

### The crotch and the waist

<!-- tour-step {
  "id": "front-crotch",
  "say": "Draw a line from F to B and name it Front_centre. Draw a curve from B to N, name it Front_crotch, and set Start angle Front_centre.angle, Start handle (#crotch_depth - @waist_to_hip_side) * 0.6, End angle 0 and End handle #front_fork * 0.6: it carries on from the centre front and ends level. Then draw a line from F to E and name it Front_waist. The front is a closed outline.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Front_centre", "Front_crotch", "Front_waist"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "F"}},
    {"click": {"on": "B"}},
    {"choose": "select"},
    {"select": ["Line_F_B"]},
    {"set": "name", "value": "Front_centre"},
    {"choose": "curve"},
    {"click": {"on": "B"}},
    {"click": {"on": "N"}},
    {"choose": "select"},
    {"select": ["Curve_B_N"]},
    {"set": "name", "value": "Front_crotch"},
    {"set": "angle1", "value": "Front_centre.angle"},
    {"set": "length1", "value": "(#crotch_depth - @waist_to_hip_side) * 0.6"},
    {"set": "angle2", "value": "0"},
    {"set": "length2", "value": "#front_fork * 0.6"},
    {"choose": "line"},
    {"click": {"on": "F"}},
    {"click": {"on": "E"}},
    {"choose": "select"},
    {"select": ["Line_F_E"]},
    {"set": "name", "value": "Front_waist"}
  ]
} -->

1. Draw a line from F to B and name it **Front_centre**.
2. Draw a curve from B to N:

    | Curve | Start angle | Start handle | End angle | End handle |
    | --- | --- | --- | --- | --- |
    | `Front_crotch` | `Front_centre.angle` | `(#crotch_depth - @waist_to_hip_side) * 0.6` | `0` | `#front_fork * 0.6` |

3. Draw a line from F to E and name it **Front_waist**.

The crotch curve starts at the angle of the centre front, so the two join
smoothly. It ends level, so the left and right legs join smoothly too.

![The front's outline](images/trouser-2-front.svg){ .draft }

## 4. The back's points

The back is drafted to the right of the front, the other way round: its centre
is on the right and its side seam on the left. The side seams face each other.

### The top

<!-- tour-step {
  "id": "back-centre",
  "say": "The back is drafted to the right of the front, the other way round: its centre is on the right. With the Point tool, click in open space about 40 cm to the right of E and a little above it for O. Set its X to #front_hip + #back_hip + 15 and its Y to 0. Click straight below O, about 20 cm down, for P, Length @waist_to_hip_side. Click straight below P, about 8 cm down, for Q, Length #crotch_depth - @waist_to_hip_side.",
  "point": {"tool": "point"},
  "wait": {"objects": ["O", "P", "Q"]},
  "do": [
    {"choose": "point"},
    {"click": {"x": 62, "y": -6}},
    {"choose": "select"},
    {"select": ["O"]},
    {"set": "x", "value": "#front_hip + #back_hip + 15"},
    {"set": "y", "value": "0"},
    {"choose": "point"},
    {"click": {"from": "O", "dx": 0, "dy": 20}},
    {"click": {"from": "P", "dx": 0, "dy": 8}},
    {"choose": "select"},
    {"select": ["P"]},
    {"set": "length", "value": "@waist_to_hip_side"},
    {"select": ["Q"]},
    {"set": "length", "value": "#crotch_depth - @waist_to_hip_side"}
  ]
} -->

<!-- tour-step {
  "id": "back-waist",
  "say": "Click near the point you measure from: a click further away would be measured from the front. Click level with P, about 10 cm to its left, for R, Length #back_hip. Click level with O, about 10 cm to its left for S, Length #back_hip - #side_take, then about 5 cm to its left for T, Length #suppression + 1 - #side_take - #back_dart. Click straight above T, about 5 cm up, for U, Length 2.5. U lifts the centre back, so the trousers stay up when you sit.",
  "point": {"tool": "point"},
  "wait": {"objects": ["R", "S", "T", "U"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "P", "dx": -10, "dy": 0}},
    {"click": {"from": "O", "dx": -10, "dy": 0}},
    {"click": {"from": "O", "dx": -5, "dy": 0}},
    {"click": {"from": "T", "dx": 0, "dy": -5}},
    {"choose": "select"},
    {"select": ["R"]},
    {"set": "length", "value": "#back_hip"},
    {"select": ["S"]},
    {"set": "length", "value": "#back_hip - #side_take"},
    {"select": ["T"]},
    {"set": "length", "value": "#suppression + 1 - #side_take - #back_dart"},
    {"select": ["U"]},
    {"set": "length", "value": "2.5"}
  ]
} -->

1. With the Point tool, click in open space about 40 cm to the right of E and
   a little above it, for **O**. Set its X to
   `#front_hip + #back_hip + 15` and its Y to `0`.
2. Make these points:

| Point | Click | Length | What it is |
| --- | --- | --- | --- |
| P | 20 cm below O | `@waist_to_hip_side` | The hips at the centre |
| Q | 8 cm below P | `#crotch_depth - @waist_to_hip_side` | The crotch line |
| R | 10 cm left of P | `#back_hip` | The hips at the side |
| S | 10 cm left of O | `#back_hip - #side_take` | The waist at the side |
| T | 5 cm left of O | `#suppression + 1 - #side_take - #back_dart` | The waist at the centre, taken in |
| U | 5 cm above T | `2.5` | The centre back, raised |

U lifts the centre back, so the trousers stay up when you sit.

!!! tip "Click near the point you want"

    R and S end up further to the left, nearer the front's points. A click
    there would be measured from the front. Click near P and O, and the
    formula moves the point into place.

### The leg

<!-- tour-step {
  "id": "back-crease",
  "say": "The back's crease. Click level with Q, about 10 cm to its left, for V, Length #back_hip - #leg_half - 1. Click straight below V, about 25 cm down, for W, Length @waist_to_knee - #crotch_depth. Click straight below W, about 30 cm down, for X, Length #leg_length - @waist_to_knee.",
  "point": {"tool": "point"},
  "wait": {"objects": ["V", "W", "X"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "Q", "dx": -10, "dy": 0}},
    {"click": {"from": "V", "dx": 0, "dy": 25}},
    {"click": {"from": "W", "dx": 0, "dy": 30}},
    {"choose": "select"},
    {"select": ["V"]},
    {"set": "length", "value": "#back_hip - #leg_half - 1"},
    {"select": ["W"]},
    {"set": "length", "value": "@waist_to_knee - #crotch_depth"},
    {"select": ["X"]},
    {"set": "length", "value": "#leg_length - @waist_to_knee"}
  ]
} -->

<!-- tour-step {
  "id": "back-widths",
  "say": "Click level with W, about 10 cm to its left for Y, then about 10 cm to its right for Z, both with Length #knee_width / 4 + 0.5. Click level with X, about 8 cm to its left for AA, then about 8 cm to its right for AB, both with Length #hem_width / 4 + 0.5. The back leg is 2 cm wider than the front.",
  "point": {"tool": "point"},
  "wait": {"objects": ["Y", "Z", "AA", "AB"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "W", "dx": -10, "dy": 0}},
    {"click": {"from": "W", "dx": 10, "dy": 0}},
    {"click": {"from": "X", "dx": -8, "dy": 0}},
    {"click": {"from": "X", "dx": 8, "dy": 0}},
    {"choose": "select"},
    {"select": ["Y"]},
    {"set": "length", "value": "#knee_width / 4 + 0.5"},
    {"select": ["Z"]},
    {"set": "length", "value": "#knee_width / 4 + 0.5"},
    {"select": ["AA"]},
    {"set": "length", "value": "#hem_width / 4 + 0.5"},
    {"select": ["AB"]},
    {"set": "length", "value": "#hem_width / 4 + 0.5"}
  ]
} -->

| Point | Click | Length | What it is |
| --- | --- | --- | --- |
| V | 10 cm left of Q | `#back_hip - #leg_half - 1` | The crease, on the crotch line |
| W | 25 cm below V | `@waist_to_knee - #crotch_depth` | The crease at the knee |
| X | 30 cm below W | `#leg_length - @waist_to_knee` | The crease at the hem |
| Y | 10 cm left of W | `#knee_width / 4 + 0.5` | The knee at the side |
| Z | 10 cm right of W | `#knee_width / 4 + 0.5` | The knee inside the leg |
| AA | 8 cm left of X | `#hem_width / 4 + 0.5` | The hem at the side |
| AB | 8 cm right of X | `#hem_width / 4 + 0.5` | The hem inside the leg |

## 5. The back's outline

### The leg and the side

<!-- tour-step {
  "id": "back-lines",
  "say": "With the Line tool, draw V to X, name it Back_crease and set its Role to Construction. Then draw Y to AA, Z to AB and AB to AA, and name them Back_side_lower, Back_inside_lower and Back_hem.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Back_crease", "Back_side_lower", "Back_inside_lower", "Back_hem"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "V"}},
    {"click": {"on": "X"}},
    {"choose": "select"},
    {"select": ["Line_V_X"]},
    {"set": "name", "value": "Back_crease"},
    {"set": "role", "value": "Construction"},
    {"choose": "line"},
    {"click": {"on": "Y"}},
    {"click": {"on": "AA"}},
    {"choose": "select"},
    {"select": ["Line_Y_AA"]},
    {"set": "name", "value": "Back_side_lower"},
    {"choose": "line"},
    {"click": {"on": "Z"}},
    {"click": {"on": "AB"}},
    {"choose": "select"},
    {"select": ["Line_Z_AB"]},
    {"set": "name", "value": "Back_inside_lower"},
    {"choose": "line"},
    {"click": {"on": "AB"}},
    {"click": {"on": "AA"}},
    {"choose": "select"},
    {"select": ["Line_AB_AA"]},
    {"set": "name", "value": "Back_hem"}
  ]
} -->

Draw the lines as you did on the front:

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Back_crease` | V | X | Construction |
| `Back_side_lower` | Y | AA | Outline |
| `Back_inside_lower` | Z | AB | Outline |
| `Back_hem` | AB | AA | Outline |

<!-- tour-step {
  "id": "back-side",
  "say": "With the Curve tool, draw S to R and R to Y. Name them Back_side_top and Back_side_upper, and set their handles as the tutorial's table gives them. The handles are as long as the front's, so the side seams match.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Back_side_top", "Back_side_upper"]},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "S"}},
    {"click": {"on": "R"}},
    {"choose": "select"},
    {"select": ["Curve_S_R"]},
    {"set": "name", "value": "Back_side_top"},
    {"set": "angle1", "value": "255"},
    {"set": "length1", "value": "@waist_to_hip_side / 3"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "@waist_to_hip_side / 3"},
    {"choose": "curve"},
    {"click": {"on": "R"}},
    {"click": {"on": "Y"}},
    {"choose": "select"},
    {"select": ["Curve_R_Y"]},
    {"set": "name", "value": "Back_side_upper"},
    {"set": "angle1", "value": "270"},
    {"set": "length1", "value": "(@waist_to_knee - @waist_to_hip_side) / 3"},
    {"set": "angle2", "value": "Back_side_lower.angle + 180"},
    {"set": "length2", "value": "(@waist_to_knee - @waist_to_hip_side) / 3"}
  ]
} -->

Then the two side curves. The handles are the same lengths as the front's, so
the side seams match:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `Back_side_top` | S | R | `255` | `@waist_to_hip_side / 3` | `90` | `@waist_to_hip_side / 3` |
| `Back_side_upper` | R | Y | `270` | `(@waist_to_knee - @waist_to_hip_side) / 3` | `Back_side_lower.angle + 180` | `(@waist_to_knee - @waist_to_hip_side) / 3` |

### The crotch point

<!-- tour-step {
  "id": "back-fork",
  "say": "The back's fork is longer, so its inside leg slopes more. Its crotch point is lowered until the inside leg is as long as the front's. First, the line it lies on. With the Point tool, click level with Q, about 9 cm to its right, for AC, Length #back_fork. Click straight below AC, about 5 cm down, for AD, Length 5. With the Line tool, draw AC to AD, name it Fork_line and set its Role to Construction.",
  "point": {"tool": "point"},
  "wait": {"objects": ["AC", "AD", "Fork_line"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "Q", "dx": 9, "dy": 0}},
    {"click": {"from": "AC", "dx": 0, "dy": 5}},
    {"choose": "select"},
    {"select": ["AC"]},
    {"set": "length", "value": "#back_fork"},
    {"select": ["AD"]},
    {"set": "length", "value": "5"},
    {"choose": "line"},
    {"click": {"on": "AC"}},
    {"click": {"on": "AD"}},
    {"choose": "select"},
    {"select": ["Line_AC_AD"]},
    {"set": "name", "value": "Fork_line"},
    {"set": "role", "value": "Construction"}
  ]
} -->

<!-- tour-step {
  "id": "back-compass",
  "say": "Now a compass step from the knee. With the Point tool, click on the middle of Fork_line for AE. With the Select tool, click AE, then Z and Fork_line with Shift held, and change it to Circle and edge. Then select AE alone and set Radius to Front_leg_line.length - 0.1. AE moves up to a little below AC.",
  "point": {"tool": "point"},
  "wait": {"objects": ["AE"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Fork_line", "at": 0.5}},
    {"choose": "select"},
    {"select": ["AE", "Z", "Fork_line"]},
    {"method": "convert_point", "params": {"name": "AE", "type": "circleEdgePoint", "from": ["Z", "Fork_line"]}},
    {"select": ["AE"]},
    {"set": "radius", "value": "Front_leg_line.length - 0.1"}
  ],
  "more": [
    {"page": "design/points.md", "label": "Point types"}
  ]
} -->

The back's fork is longer, so its inside leg slopes more. If its crotch point
were on the crotch line, the back's inside leg would be longer than the front's.
So the point is lowered until the two match, as you would swing a compass from
the knee.

1. With the Point tool, click level with Q, about 9 cm to its right, for
   **AC**, Length `#back_fork`.
2. Click straight below AC, about 5 cm down, for **AD**, Length `5`.
3. Draw a line from AC to AD. Name it **Fork_line** and set its Role to
   Construction. The crotch point is somewhere on it.
4. With the Point tool, click on the middle of Fork_line for **AE**.
5. With the Select tool, click AE. Hold ++shift++ and click Z, then Fork_line.
6. Choose Tools → Points → Change To → **Circle and edge**. In the web app, use
   the *Change to* box in the Properties tab.
7. Select AE alone and set its **Radius** to `Front_leg_line.length - 0.1`.

AE is now where a compass set to that length, with its point on Z, crosses
Fork_line. It moves up to a little below AC. The 0.1 cm allows for the back's
curve, which bends a little more than the front's.

### The inside leg, the crotch and the waist

<!-- tour-step {
  "id": "back-inside",
  "say": "With the Line tool, draw AE to Z, name it Back_leg_line and set its Role to Construction. With the Curve tool, draw AE to Z and name it Back_inside_upper. Set Start angle Back_leg_line.angle - 2, End angle Back_inside_lower.angle + 180, and both handles Back_leg_line.length / 3.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Back_leg_line", "Back_inside_upper"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "AE"}},
    {"click": {"on": "Z"}},
    {"choose": "select"},
    {"select": ["Line_AE_Z"]},
    {"set": "name", "value": "Back_leg_line"},
    {"set": "role", "value": "Construction"},
    {"choose": "curve"},
    {"click": {"on": "AE"}},
    {"click": {"on": "Z"}},
    {"choose": "select"},
    {"select": ["Curve_AE_Z"]},
    {"set": "name", "value": "Back_inside_upper"},
    {"set": "angle1", "value": "Back_leg_line.angle - 2"},
    {"set": "length1", "value": "Back_leg_line.length / 3"},
    {"set": "angle2", "value": "Back_inside_lower.angle + 180"},
    {"set": "length2", "value": "Back_leg_line.length / 3"}
  ]
} -->

<!-- tour-step {
  "id": "back-crotch",
  "say": "Draw a line from U to P and name it Back_centre. Draw a curve from P to AE, name it Back_crotch, and set Start angle Back_centre.angle, Start handle (#crotch_depth - @waist_to_hip_side) * 0.6, End angle 180 and End handle #back_fork * 0.6. Then draw a line from U to S and name it Back_waist. The back is a closed outline.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Back_centre", "Back_crotch", "Back_waist"]},
  "do": [
    {"choose": "line"},
    {"click": {"on": "U"}},
    {"click": {"on": "P"}},
    {"choose": "select"},
    {"select": ["Line_U_P"]},
    {"set": "name", "value": "Back_centre"},
    {"choose": "curve"},
    {"click": {"on": "P"}},
    {"click": {"on": "AE"}},
    {"choose": "select"},
    {"select": ["Curve_P_AE"]},
    {"set": "name", "value": "Back_crotch"},
    {"set": "angle1", "value": "Back_centre.angle"},
    {"set": "length1", "value": "(#crotch_depth - @waist_to_hip_side) * 0.6"},
    {"set": "angle2", "value": "180"},
    {"set": "length2", "value": "#back_fork * 0.6"},
    {"choose": "line"},
    {"click": {"on": "U"}},
    {"click": {"on": "S"}},
    {"choose": "select"},
    {"select": ["Line_U_S"]},
    {"set": "name", "value": "Back_waist"}
  ]
} -->

Draw these in order, as the curves' angles are read from the lines before them:

1. A line from AE to Z. Name it **Back_leg_line** and set its Role to
   Construction.
2. A curve from AE to Z:

    | Curve | Start angle | Start handle | End angle | End handle |
    | --- | --- | --- | --- | --- |
    | `Back_inside_upper` | `Back_leg_line.angle - 2` | `Back_leg_line.length / 3` | `Back_inside_lower.angle + 180` | `Back_leg_line.length / 3` |

3. A line from U to P, named **Back_centre**.
4. A curve from P to AE:

    | Curve | Start angle | Start handle | End angle | End handle |
    | --- | --- | --- | --- | --- |
    | `Back_crotch` | `Back_centre.angle` | `(#crotch_depth - @waist_to_hip_side) * 0.6` | `180` | `#back_fork * 0.6` |

5. A line from U to S, named **Back_waist**.

![The front and back outlines](images/trouser-3-back.svg){ .draft }

## 6. The pieces

<!-- tour-step {
  "id": "pieces",
  "say": "With the Piece tool, click inside the front and name it Front. Then click inside the back and name it Back.",
  "point": {"tool": "piece"},
  "wait": {"objects": ["Front", "Back"], "match": "kind"},
  "do": [
    {"choose": "piece"},
    {"click": {"from": "H", "dx": 2, "dy": -5}},
    {"set": "name", "value": "Front"},
    {"click": {"from": "W", "dx": 2, "dy": -5}},
    {"set": "name", "value": "Back"}
  ],
  "more": [
    {"page": "design/pieces.md#make-a-piece", "label": "Pieces"}
  ]
} -->

<!-- tour-step {
  "id": "piece-settings",
  "say": "Select each piece. Set Cut to 2, tick Mirrored, for a left and a right leg, and set Seam allowance to 1.5. For Grainline, choose Between two points: G and I for the front, V and X for the back. It then runs down the crease, so the leg hangs straight.",
  "point": {"object": "Front"},
  "wait": {"objects": ["Front", "Back"]},
  "do": [
    {"choose": "select"},
    {"select": ["Front"]},
    {"set": "cut", "value": "2"},
    {"set": "mirrored", "value": "true"},
    {"set": "allowance", "value": "1.5"},
    {"method": "set_grainline", "params": {"name": "Front", "start": "G", "end": "I"}},
    {"select": ["Back"]},
    {"set": "cut", "value": "2"},
    {"set": "mirrored", "value": "true"},
    {"set": "allowance", "value": "1.5"},
    {"method": "set_grainline", "params": {"name": "Back", "start": "V", "end": "X"}}
  ],
  "more": [
    {"page": "design/pieces.md#grainline", "label": "Grainline"}
  ]
} -->

1. With the Piece tool (++k++), click inside the front and name it **Front**.
   Click inside the back and name it **Back**.
2. Select each piece and set:

| Row | Front | Back |
| --- | --- | --- |
| Cut | `2` | `2` |
| Mirrored | Ticked | Ticked |
| Seam allowance | `1.5` | `1.5` |
| Grainline | Between two points | Between two points |
| Grainline from | G | V |
| Grainline to | I | X |

The grainline runs down the crease, which is what makes a trouser leg hang
straight.

<!-- tour-step {
  "id": "material",
  "say": "In the Materials tab, click Edit…. Set the colour of Main to #8C7B9E and its fabric to Cotton.",
  "point": {"tab": "materials"},
  "wait": {"materials": ["Main"]},
  "do": [
    {"open": "materials"},
    {"method": "set_material", "params": {"material": "Main", "color": "#8C7B9E", "fabric": "cotton"}}
  ],
  "more": [
    {"page": "design/pieces.md#material", "label": "Materials"}
  ]
} -->

To colour the pieces, click Edit… in the Materials tab. Set Main's colour to
`#8C7B9E` and its fabric to Cotton.

### Notches

<!-- tour-step {
  "id": "notches",
  "say": "With the Notch tool, click B, J and K on the front, in that order, then P, Y and Z on the back. Then click on Back_crotch, a little less than halfway from P to AE. Select Back and set Notch 4 position to 1. The front crotch now has one notch and the back's has two, so you can tell them apart.",
  "point": {"tool": "notch"},
  "wait": {"objects": ["Front", "Back"]},
  "do": [
    {"choose": "notch"},
    {"click": {"on": "B"}},
    {"click": {"on": "J"}},
    {"click": {"on": "K"}},
    {"click": {"on": "P"}},
    {"click": {"on": "Y"}},
    {"click": {"on": "Z"}},
    {"click": {"along": "Back_crotch", "at": 0.4}},
    {"choose": "select"},
    {"select": ["Back"]},
    {"set": "notch4.position", "value": "1"}
  ],
  "more": [
    {"page": "design/pieces.md#notches", "label": "Notches"}
  ]
} -->

With the Notch tool (++t++), click these places:

1. On the front: B, J and K.
2. On the back: P, Y and Z.
3. On Back_crotch, a little less than halfway from P to AE.

Then select Back and set **Notch 4 position** to `1`. The front crotch now has
one notch and the back crotch two, so you can tell them apart. The others match
the legs at the knee.

## 7. The darts

<!-- tour-step {
  "id": "darts",
  "say": "The Features tab makes a whole dart in one step. Choose Dart there and click Front_waist. Leave Middle empty, set Width to #front_dart and Depth to 9, choose the F end for Pressed towards, and click Apply. Then click Back_waist and do the same, with Width #back_dart, Depth 12 and the U end.",
  "point": {"tab": "features"},
  "wait": {"objects": ["Front", "Back", "DartMid", "DartLeg", "DartLeg2", "DartApex", "Dart", "DartMid2", "DartLeg3", "DartLeg4", "DartApex2", "Dart2"]},
  "do": [
    {"open": "features"},
    {"method": "feature_dart", "params": {"edge": "Front_waist", "width": "#front_dart", "depth": "9", "fold": "start"}},
    {"method": "feature_dart", "params": {"edge": "Back_waist", "width": "#back_dart", "depth": "12", "fold": "start"}}
  ],
  "more": [
    {"page": "design/features.md#dart", "label": "The Dart feature"}
  ]
} -->

Add the darts when the outlines are finished, as they split the waist. The
Features tab makes a whole dart in one step.

1. Open the **Features** tab and choose **Dart**.
2. Click Front_waist, set the front's column below and click **Apply**.
3. Click Back_waist, set the back's column and click **Apply**.

| Setting | Front | Back |
| --- | --- | --- |
| Middle | empty | empty |
| Width | `#front_dart` | `#back_dart` |
| Depth | `9` | `12` |
| Hole back from the point | `1` | `1` |
| Pressed towards | The F end | The U end |

With Middle empty, each dart is halfway along its waist. Both are pressed
towards the centre. [Adding a dart](darts.md) explains what Apply makes.

## 8. Seams

<!-- tour-step {
  "id": "leg-seams",
  "say": "One seam can hold several edges. With the Seam tool, click Front_side_top, Front_side_upper and Front_side_lower, press Tab, click the same three on the back and press Enter. Name it Side_seam. Then click Front_inside_lower and Front_inside_upper, press Tab, click the same two on the back and press Enter. Name it Inside_leg_seam. Click the edges in this order, so the tour can check them. Both seams match.",
  "point": {"tool": "seam"},
  "wait": {"objects": ["Side_seam", "Inside_leg_seam"]},
  "do": [
    {"choose": "seam"},
    {"method": "add_seam", "params": {"name": "Side_seam", "sideA": [{"piece": "Front", "edge": "Front_side_top"}, {"piece": "Front", "edge": "Front_side_upper"}, {"piece": "Front", "edge": "Front_side_lower"}], "sideB": [{"piece": "Back", "edge": "Back_side_top"}, {"piece": "Back", "edge": "Back_side_upper"}, {"piece": "Back", "edge": "Back_side_lower"}]}},
    {"method": "add_seam", "params": {"name": "Inside_leg_seam", "sideA": [{"piece": "Front", "edge": "Front_inside_lower"}, {"piece": "Front", "edge": "Front_inside_upper"}], "sideB": [{"piece": "Back", "edge": "Back_inside_lower"}, {"piece": "Back", "edge": "Back_inside_upper"}]}}
  ],
  "more": [
    {"page": "design/pieces.md#seams", "label": "Seams"}
  ]
} -->

<!-- tour-step {
  "id": "crotch-seams",
  "say": "Each crotch seam joins the left piece to the right, so both its sides are the same edges. With the Seam tool, click Front_crotch and Front_centre, press Tab, click them again and press Enter. Name it Front_crotch_seam. Do the same with Back_centre and Back_crotch for Back_crotch_seam. The pieces are mirrored pairs, so the app pairs waist with waist.",
  "point": {"tool": "seam"},
  "wait": {"objects": ["Front_crotch_seam", "Back_crotch_seam"]},
  "do": [
    {"choose": "seam"},
    {"method": "add_seam", "params": {"name": "Front_crotch_seam", "sideA": [{"piece": "Front", "edge": "Front_crotch"}, {"piece": "Front", "edge": "Front_centre"}], "sideB": [{"piece": "Front", "edge": "Front_crotch"}, {"piece": "Front", "edge": "Front_centre"}]}},
    {"method": "add_seam", "params": {"name": "Back_crotch_seam", "sideA": [{"piece": "Back", "edge": "Back_centre"}, {"piece": "Back", "edge": "Back_crotch"}], "sideB": [{"piece": "Back", "edge": "Back_centre"}, {"piece": "Back", "edge": "Back_crotch"}]}}
  ]
} -->

A leg's edges are in several parts, and a seam can hold them all. With the Seam
tool (++e++), for each row: click side A's edges, press ++tab++, click side B's,
and press ++enter++. Then name the seam in the Objects tab.

| Seam | Side A | Side B |
| --- | --- | --- |
| `Side_seam` | Front_side_top, Front_side_upper, Front_side_lower | Back_side_top, Back_side_upper, Back_side_lower |
| `Inside_leg_seam` | Front_inside_lower, Front_inside_upper | Back_inside_lower, Back_inside_upper |
| `Front_crotch_seam` | Front_crotch, Front_centre | Front_crotch, Front_centre |
| `Back_crotch_seam` | Back_centre, Back_crotch | Back_centre, Back_crotch |

- You can click one piece's edges in any order.
- Each crotch seam joins the left piece to the right, so both sides are the same
  edges. The pieces are mirrored pairs, so the app pairs waist with waist.

The status bar shows no problems: the side seams match, and so do the inside
legs you drafted with the compass step.

![The finished pieces](images/trouser-4-pieces.svg){ .draft }

## Try it

<!-- tour-step {
  "id": "done",
  "say": "The trouser block is drafted. Choose another size in the Measurements tab, or change hem_width to @ankle_circumference + 25 for a wider leg, and watch the block follow. Save the pattern to keep it: the measurements are saved beside it as size-table.slm."
} -->

- Choose each size in the Measurements tab. The seams still match.
- Change `hem_width` to `@ankle_circumference + 25` for a wider leg. The side
  and inside leg stay smooth at the knee.
- Change `leg_length` to `@waist_to_knee + 15` for cropped trousers.
- Change `crotch_ease` to `2` for a lower crotch. AE moves with it, and the
  inside legs still match.

## What next

- See the trousers on a body: the [example drape](../drape/blender.md) has the
  pieces wrapped round the legs.
- Read [Seams](../design/pieces.md#seams) for more on sewing edges together.
- Look through the [example patterns](../getting-started/examples.md).
