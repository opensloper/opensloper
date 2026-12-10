---
title: "Draft a lined tote bag pattern"
description: "Draft a lined tote bag pattern with boxed corners, a patch pocket and straps, sized by variables so one number makes it bigger or smaller."
---

<!-- tour {
  "title": "A tote bag",
  "description": "Draft a lined tote bag with boxed corners, a patch pocket and straps, sized by variables.",
  "units": "cm"
} -->

# A tote bag

<!-- tour-step {
  "id": "welcome",
  "say": "This tour drafts a lined tote bag with boxed corners, a patch pocket and two straps. It needs no measurements: variables size the bag, so one number makes it bigger or smaller.\n\nDo each step yourself, or click Show me and the app does it."
} -->

This tutorial drafts a lined tote bag with boxed corners, a patch pocket and
two straps. It needs no measurements: the bag is sized by its variables, so
changing one number makes a bigger or smaller bag. On the way it covers
drawing an outline with the Line tool alone, re-pointing a point by dragging
it, placement lines, a moved copy for the lining, rounded corners, materials,
a piece on the fold, seams and notes.

The finished pattern is in the documentation's examples:
[tote-bag.sloper](../examples/tote-bag/tote-bag.sloper). Open it at any point
to compare. Do the [straight skirt block](skirt-block.md) first if you are new
to OpenSloper: this tutorial goes faster over the same steps.

!!! note "Units"

    This tutorial works in centimetres. Before you start, set Edit →
    Preferences → Unit to Centimetres, so the new pattern is in cm.

!!! tip "Point names"

    The app names each new point with the next free letter. Make the points
    in the order the tutorial gives and their names match the text. Lines and
    curves are named after their ends, such as `Line_B_C`.

## 1. Variables

<!-- tour-step {
  "id": "variables",
  "say": "The bag's sizes are variables. In the Variables tab, add width, height, gusset, pocket_width, pocket_height, strap_length, strap_width and handle_gap, as the tutorial's table gives them.",
  "point": {"tab": "variables"},
  "wait": {"variables": ["width", "height", "gusset", "pocket_width", "pocket_height", "strap_length", "strap_width", "handle_gap"]},
  "do": [
    {"open": "variables"},
    {"method": "add_variable", "params": {"name": "width", "formula": "40", "description": "Width of the bag at the top"}},
    {"method": "add_variable", "params": {"name": "height", "formula": "38", "description": "Height of a body piece, before the corners are boxed"}},
    {"method": "add_variable", "params": {"name": "gusset", "formula": "12", "description": "Depth of the boxed base; each corner cut-out is half of it square"}},
    {"method": "add_variable", "params": {"name": "pocket_width", "formula": "18", "description": "Width of the patch pocket"}},
    {"method": "add_variable", "params": {"name": "pocket_height", "formula": "16", "description": "Height of the finished pocket"}},
    {"method": "add_variable", "params": {"name": "strap_length", "formula": "65", "description": "Length of each strap"}},
    {"method": "add_variable", "params": {"name": "strap_width", "formula": "3", "description": "Finished width of each strap, cut four times as wide"}},
    {"method": "add_variable", "params": {"name": "handle_gap", "formula": "12", "description": "Distance between the ends of a strap on the bag"}}
  ],
  "more": [
    {"page": "design/formulas.md#variables", "label": "Variables"}
  ],
  "picture": {"image": "tote-variables.png"}
} -->

Start a new pattern (File → New) and save it as `tote-bag.sloper`.

The bag's sizes are variables. Save
[tote-bag.sloper](../examples/tote-bag/tote-bag.sloper) somewhere else, click
Import… in the Variables tab and choose it. These are added:

| Name | Formula | What it is |
| --- | --- | --- |
| `width` | `40` | Width of the bag at the top |
| `height` | `38` | Height of a body piece, before the corners are boxed |
| `gusset` | `12` | Depth of the boxed base; each corner cut-out is half of it square |
| `pocket_width` | `18` | Width of the patch pocket |
| `pocket_height` | `16` | Height of the finished pocket |
| `strap_length` | `65` | Length of each strap |
| `strap_width` | `3` | Finished width of each strap, cut four times as wide |
| `handle_gap` | `12` | Distance between the ends of a strap on the bag |

![The Variables tab](images/tote-variables.png){ .app }

## 2. The body

<!-- tour-step {
  "id": "line-tool",
  "say": "The body is a rectangle with a square cut from each bottom corner. Draw it in one go with the Line tool: each click makes a point and carries the line on from it.",
  "point": {"tool": "line"},
  "wait": {"tool": "line"},
  "do": [
    {"choose": "line"}
  ],
  "more": [
    {"page": "design/drawing.md#lines-and-curves", "label": "Lines and curves"}
  ],
  "picture": {"image": "tote-line-tool.png"}
} -->

The body is a rectangle with a square cut from each bottom corner. Sewn, each
cut-out's two sides are stitched together, which squares off the base: the
boxed corner.

Draw it in one go with the Line tool (++l++). Each click makes a point and
carries the line on from it. The status bar says what each click will make,
such as *New point 40 right of A*.

![The Line tool](images/tote-line-tool.png){ .app }

<!-- tour-step {
  "id": "body",
  "say": "Click in open space for A, the top left. Then click level with A, about 40 cm to its right, for B; below B, about 32 cm down, for C; left of C, about 6 cm, for D; below D, about 6 cm, for E; left of E, about 28 cm, for F; above F, level with D, for G; left of G, below A, for H. Click A to close the outline.",
  "wait": {"objects": ["A", "B", "C", "D", "E", "F", "G", "H", "Line_A_B", "Line_B_C", "Line_C_D", "Line_D_E", "Line_E_F", "Line_F_G", "Line_G_H", "Line_H_A"], "match": "kind"},
  "do": [
    {"choose": "line"},
    {"click": {"x": 0, "y": 0}},
    {"click": {"x": 40, "y": 0}},
    {"click": {"from": "B", "dx": 0, "dy": 32}},
    {"click": {"from": "C", "dx": -6, "dy": 0}},
    {"click": {"from": "D", "dx": 0, "dy": 6}},
    {"click": {"from": "E", "dx": -28, "dy": 0}},
    {"click": {"from": "F", "dx": 0, "dy": -6}},
    {"click": {"from": "G", "dx": -6, "dy": 0}},
    {"click": {"on": "A"}}
  ]
} -->

1. Click in open space for **A**, the top left.
2. Click level with A, about 40 cm to its right, for **B**.
3. Click below B, about 32 cm down, for **C**: where the right cut-out starts.
4. Click left of C, about 6 cm, for **D**.
5. Click below D, about 6 cm, for **E**: the base.
6. Click left of E, level with it, for **F**, about 6 cm from the left.
7. Click above F, level with D, for **G**.
8. Click left of G, below A, for **H**.
9. Click A to close the outline.

!!! tip "Level, or across and down"

    A click level with the point before, or straight above or below it, makes
    a point that distance from it, with a Length. A click anywhere else makes
    a point across and down from it, with an Across and a Down.

<!-- tour-step {
  "id": "body-sizes",
  "say": "Now give the points their sizes. With the Select tool, click each point and set it in the properties: A at X 0, Y 0; B #width; C #height - #gusset / 2; D and E #gusset / 2; F #width - #gusset; G and H #gusset / 2. The wand button at the right of a field chooses a variable or a formula.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["A", "B", "C", "D", "E", "F", "G", "H"]},
  "do": [
    {"choose": "select"},
    {"select": ["A"]},
    {"set": "x", "value": "0"},
    {"set": "y", "value": "0"},
    {"select": ["B"]},
    {"set": "length", "value": "#width"},
    {"select": ["C"]},
    {"set": "length", "value": "#height - #gusset / 2"},
    {"select": ["D"]},
    {"set": "length", "value": "#gusset / 2"},
    {"select": ["E"]},
    {"set": "length", "value": "#gusset / 2"},
    {"select": ["F"]},
    {"set": "length", "value": "#width - #gusset"},
    {"select": ["G"]},
    {"set": "length", "value": "#gusset / 2"},
    {"select": ["H"]},
    {"set": "length", "value": "#gusset / 2"}
  ],
  "more": [
    {"page": "design/formulas.md#formula-suggestions", "label": "Formula suggestions"}
  ]
} -->

Now give the points their sizes. With the Select tool (++s++), click each
point and set it in the properties. Click the wand button, **f**, at the
right of a field to choose a variable or a formula:

| Point | X and Y, or Length | What it is |
| --- | --- | --- |
| A | X `0`, Y `0` | The top left |
| B | `#width` | The top |
| C | `#height - #gusset / 2` | The right side, down to the cut-out |
| D | `#gusset / 2` | Across the cut-out |
| E | `#gusset / 2` | Down to the base |
| F | `#width - #gusset` | The base |
| G | `#gusset / 2` | Up the left cut-out |
| H | `#gusset / 2` | Across to the left side |

<!-- tour-step {
  "id": "top",
  "say": "Select the line from A to B and name it Top: later steps measure along it.",
  "point": {"object": "Line_A_B"},
  "wait": {"objects": ["Top"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_A_B"]},
    {"set": "name", "value": "Top"}
  ]
} -->

Each point is placed from the one before, so the outline follows as you go.
Select the line from A to B and name it **Top** in the properties: later
steps measure along it.

![The body](images/tote-1-body.svg){ .draft }

## 3. Marks on the body

<!-- tour-step {
  "id": "marks",
  "say": "The straps are stitched to the top either side of the middle. With the Point tool, click on Top nearer A for I, nearer B for J, and a little left of the middle for K. Set I's and J's distance to (#width - #handle_gap) / 2, and K's to #width / 2.",
  "point": {"tool": "point"},
  "wait": {"objects": ["I", "J", "K"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Top", "at": 0.35}},
    {"click": {"along": "Top", "at": 0.65}},
    {"click": {"along": "Top", "at": 0.48}},
    {"choose": "select"},
    {"select": ["I"]},
    {"set": "value", "value": "(#width - #handle_gap) / 2"},
    {"select": ["J"]},
    {"set": "value", "value": "(#width - #handle_gap) / 2"},
    {"select": ["K"]},
    {"set": "value", "value": "#width / 2"}
  ]
} -->

The straps are stitched to the top either side of the middle, a magnetic snap
goes in the middle, and the pocket is sewn on below it.

With the Point tool, click on Top:

| Point | Click | Distance or ratio |
| --- | --- | --- |
| I | nearer A | `(#width - #handle_gap) / 2` |
| J | nearer B | `(#width - #handle_gap) / 2` |
| K | a little left of the middle, so it is measured from A | `#width / 2` |

<!-- tour-step {
  "id": "snap",
  "say": "With the Point tool, click below K for L, Length 4: the magnetic snap. Then click below L for M, Length 6: the top of the pocket, in the middle.",
  "point": {"tool": "point"},
  "wait": {"objects": ["L", "M"]},
  "do": [
    {"choose": "point"},
    {"click": {"from": "K", "dx": 0, "dy": 4}},
    {"click": {"from": "L", "dx": 0, "dy": 6}},
    {"choose": "select"},
    {"select": ["L"]},
    {"set": "length", "value": "4"},
    {"select": ["M"]},
    {"set": "length", "value": "6"}
  ]
} -->

I and J are where the straps' ends go. K is the middle of the top. Click below
K for **L**, Length `4`: the snap. Then click below L for **M**, Length `6`:
the top of the pocket, in the middle.

<!-- tour-step {
  "id": "placement",
  "say": "The pocket's outline on the body is a placement line, which prints on the piece to show where the pocket goes. Choose Placement in Draw as, and with the Line tool click left of M, level with it, for N; right of N, past M, for O; below O for P; left of P for Q; and N again to close it. Then choose Outline again.",
  "point": {"drawAs": true},
  "wait": {"objects": ["N", "O", "P", "Q", "Line_N_O", "Line_O_P", "Line_P_Q", "Line_Q_N"], "match": "kind"},
  "do": [
    {"drawAs": "placement"},
    {"choose": "line"},
    {"click": {"from": "M", "dx": -9, "dy": 0}},
    {"click": {"from": "M", "dx": 9, "dy": 0}},
    {"click": {"from": "O", "dx": 0, "dy": 16}},
    {"click": {"from": "P", "dx": -18, "dy": 0}},
    {"click": {"on": "N"}},
    {"drawAs": "outline"}
  ],
  "more": [
    {"page": "design/pieces.md#markings", "label": "Markings"}
  ],
  "picture": {"image": "tote-placement.png"}
} -->

The pocket's outline on the body is a placement line, which prints on the piece
to show where the pocket goes. Choose Tools → Draw As → Placement, and with
the Line tool:

1. Click left of M, level with it, for **N**.
2. Click right of N, level with it and past M, for **O**.
3. Click below O for **P**, then left of P, level with it, for **Q**.
4. Click N to close the outline.

![The Draw as box](images/tote-placement.png){ .app }

<!-- tour-step {
  "id": "placement-sizes",
  "say": "Set the corners' lengths: N #pocket_width / 2, from M; O #pocket_width; P #pocket_height; Q #pocket_width.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["N", "O", "P", "Q"]},
  "do": [
    {"choose": "select"},
    {"select": ["N"]},
    {"set": "length", "value": "#pocket_width / 2"},
    {"select": ["O"]},
    {"set": "length", "value": "#pocket_width"},
    {"select": ["P"]},
    {"set": "length", "value": "#pocket_height"},
    {"select": ["Q"]},
    {"set": "length", "value": "#pocket_width"}
  ]
} -->

Choose Draw As → Outline again before the next step. Then set the corners'
lengths:

| Point | Length |
| --- | --- |
| N | `#pocket_width / 2`, from M |
| O | `#pocket_width` |
| P | `#pocket_height` |
| Q | `#pocket_width` |

![The marks on the body](images/tote-2-marks.svg){ .draft }

## 4. The lining

<!-- tour-step {
  "id": "lining",
  "say": "The lining is the same shape as the body. Rather than draw it again, make a moved copy, which follows the body when a variable changes. Select Top, the body's seven other outline edges and L, and choose Move Copy. Set Across to #width + 8 and Down to 0.",
  "point": {"command": "move"},
  "wait": {"objects": ["Move", "Top_t1", "L_t1"]},
  "do": [
    {"choose": "select"},
    {"select": ["Top", "Line_B_C", "Line_C_D", "Line_D_E", "Line_E_F", "Line_F_G", "Line_G_H", "Line_H_A", "L"]},
    {"method": "add_transform", "params": {"type": "move", "sources": ["A", "B", "C", "D", "E", "F", "G", "H", "L", "Top", "Line_B_C", "Line_C_D", "Line_D_E", "Line_E_F", "Line_F_G", "Line_G_H", "Line_H_A"], "suffix": "_t1", "dx": "#width + 8", "dy": "0"}}
  ],
  "more": [
    {"page": "design/shaping.md#copies-that-follow-transforms", "label": "Transforms"}
  ],
  "picture": {"image": "tote-move.png"}
} -->

The lining is the same shape as the body. Rather than draw it again, make a
moved copy, which follows the body when a variable changes.

1. With the Select tool, click Top, then hold ++shift++ and click the body's
   seven other outline edges and point L. The copy takes the edges' end points
   with them.
2. Choose Tools → Transform → Move Copy…. The copies appear beside the body,
   named after their sources with `_t1`, such as `Top_t1` and `L_t1`.
3. In the transform's properties, set **Across** to `#width + 8` and
   **Down** to `0`.

![Move in the Tools box](images/tote-move.png){ .app }

<!-- tour-step {
  "id": "hole",
  "say": "The lining has the snap's other half. Select L_t1 and choose Hole as its Marker, with Size 1.5.",
  "point": {"object": "L_t1"},
  "wait": {"objects": ["L_t1"]},
  "do": [
    {"choose": "select"},
    {"select": ["L_t1"]},
    {"set": "marker", "value": "Hole"},
    {"set": "markerSize", "value": "1.5"}
  ]
} -->

The lining has the snap's other half, so mark it: select `L_t1` and choose
Hole as its Marker, with Size `1.5`.

![The lining](images/tote-3-lining.svg){ .draft }

## 5. The pocket and the strap

<!-- tour-step {
  "id": "pocket",
  "say": "The pocket is cut on the fold at its top. With the Line tool, click in open space below the body for R, then right of R for S, below S for T, left of T for U, and R again to close it.",
  "point": {"tool": "line"},
  "wait": {"objects": ["R", "S", "T", "U", "Line_R_S", "Line_S_T", "Line_T_U", "Line_U_R"], "match": "kind"},
  "do": [
    {"choose": "line"},
    {"click": {"x": 0, "y": 46}},
    {"click": {"x": 18, "y": 46}},
    {"click": {"from": "S", "dx": 0, "dy": 16}},
    {"click": {"from": "T", "dx": -18, "dy": 0}},
    {"click": {"on": "R"}}
  ]
} -->

The pocket is cut on the fold at its top, so it opens out to twice its
height, with its two bottom corners rounded.

<!-- tour-step {
  "id": "pocket-sizes",
  "say": "Set the lengths: S #pocket_width, T #pocket_height, U #pocket_width. Name the line from R to S Pocket_top.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["S", "T", "U", "Pocket_top"]},
  "do": [
    {"choose": "select"},
    {"select": ["S"]},
    {"set": "length", "value": "#pocket_width"},
    {"select": ["T"]},
    {"set": "length", "value": "#pocket_height"},
    {"select": ["U"]},
    {"set": "length", "value": "#pocket_width"},
    {"select": ["Line_R_S"]},
    {"set": "name", "value": "Pocket_top"}
  ]
} -->

<!-- tour-step {
  "id": "tie-pocket",
  "say": "R is a free point, so the pocket would stay put if the body grew. Tie it to the body: with the Point tool, press on R and drag it onto A. Then set its Across to 0 and its Down to #height + 8.",
  "point": {"object": "R"},
  "wait": {"objects": ["R"]},
  "do": [
    {"choose": "point"},
    {"drag": "R", "to": {"on": "A"}},
    {"choose": "select"},
    {"select": ["R"]},
    {"set": "dx", "value": "0"},
    {"set": "dy", "value": "#height + 8"}
  ],
  "more": [
    {"page": "design/points.md#dragging-with-the-point-tool", "label": "Dragging with the Point tool"}
  ]
} -->

<!-- tour-step {
  "id": "corner-t",
  "say": "Round the pocket's bottom corners. Select Line_S_T and Line_T_U and choose Round Corner. Set the arc's Radius to 3.",
  "point": {"command": "roundCorner"},
  "wait": {"objects": ["Corner_T", "V", "W"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_S_T", "Line_T_U"]},
    {"command": "roundCorner"},
    {"set": "radius", "value": "3"}
  ],
  "more": [
    {"page": "design/shaping.md#rounded-corners", "label": "Rounded corners"}
  ],
  "picture": {"image": "tote-round-corner.png"}
} -->

![Round Corner](images/tote-round-corner.png){ .app }

<!-- tour-step {
  "id": "corner-u",
  "say": "Do the same at U with Line_W_U and Line_U_R, and set its Radius to 3 too.",
  "point": {"command": "roundCorner"},
  "wait": {"objects": ["Corner_U", "X", "Y"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_W_U", "Line_U_R"]},
    {"command": "roundCorner"},
    {"set": "radius", "value": "3"}
  ]
} -->

1. With the Line tool, click in open space below the body for **R**, then
   right of R for **S**, below S for **T**, left of T for **U**, and R again
   to close it.
2. Set the lengths: S `#pocket_width`, T `#pocket_height`, U
   `#pocket_width`. Name the line from R to S **Pocket_top**.
3. R is a free point, so the pocket would stay put if the body grew. Tie it
   to the body: with the Point tool (++p++), press on R and drag it onto A.
   R stays where it is, but is now placed across and down from A. Set its
   Across to `0` and its Down to `#height + 8`.
4. Select `Line_S_T` and `Line_T_U` and choose Tools → Edge → Round Corner.
   An arc, `Corner_T`, replaces the corner, with points **V** and **W** where
   it meets the edges. Set its Radius to `3`.
5. Do the same at U with `Line_W_U` and `Line_U_R`, which makes
   `Corner_U` and points **X** and **Y**. Set its Radius to `3` too.

<!-- tour-step {
  "id": "strap",
  "say": "The strap is a long strip, cut four times its finished width. With the Line tool, click level with S, about 8 cm to its right, for Z. Then click right of Z for AA, below AA for AB, left of AB for AC, and Z again to close it.",
  "point": {"tool": "line"},
  "wait": {"objects": ["Z", "AA", "AB", "AC", "Line_Z_AA", "Line_AA_AB", "Line_AB_AC", "Line_AC_Z"], "match": "kind"},
  "do": [
    {"choose": "line"},
    {"click": {"from": "S", "dx": 8, "dy": 0}},
    {"click": {"from": "S", "dx": 73, "dy": 0}},
    {"click": {"from": "AA", "dx": 0, "dy": 12}},
    {"click": {"from": "AB", "dx": -65, "dy": 0}},
    {"click": {"on": "Z"}}
  ]
} -->

The strap is a long strip, cut four times its finished width, folded in to the
middle and in half again:

<!-- tour-step {
  "id": "strap-sizes",
  "say": "Set the lengths: Z 8, AA #strap_length, AB #strap_width * 4 and AC #strap_length.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["Z", "AA", "AB", "AC"]},
  "do": [
    {"choose": "select"},
    {"select": ["Z"]},
    {"set": "length", "value": "8"},
    {"select": ["AA"]},
    {"set": "length", "value": "#strap_length"},
    {"select": ["AB"]},
    {"set": "length", "value": "#strap_width * 4"},
    {"select": ["AC"]},
    {"set": "length", "value": "#strap_length"}
  ]
} -->

<!-- tour-step {
  "id": "strap-fold",
  "say": "With the Point tool, click on Line_AC_Z just above its middle for AD, and on Line_AA_AB just above its middle for AE, each with Distance or ratio #strap_width * 2. Then choose Fold in Draw as, draw AD to AE with the Line tool, and go back to Outline.",
  "point": {"tool": "point"},
  "wait": {"objects": ["AD", "AE", "Line_AD_AE"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_AC_Z", "at": 0.6}},
    {"click": {"along": "Line_AA_AB", "at": 0.4}},
    {"choose": "select"},
    {"select": ["AD"]},
    {"set": "value", "value": "#strap_width * 2"},
    {"select": ["AE"]},
    {"set": "value", "value": "#strap_width * 2"},
    {"drawAs": "fold"},
    {"choose": "line"},
    {"click": {"on": "AD"}},
    {"click": {"on": "AE"}},
    {"drawAs": "outline"}
  ]
} -->

1. With the Line tool, click level with S, about 8 cm to its right, for
   **Z**. After Z the app goes on to two letters. Click right of Z for
   **AA**, below AA for **AB**, left of AB for **AC**, and Z again to close it.
2. Set the lengths: Z `8`, AA `#strap_length`, AB `#strap_width * 4` and AC
   `#strap_length`.
3. With the Point tool, click on `Line_AC_Z` just above its middle for
   **AD**, and on `Line_AA_AB` just above its middle for **AE**, each with
   Distance or ratio `#strap_width * 2`: they are measured from Z and AA.
5. Choose Draw As → Fold, draw AD to AE, and go back to Outline.

![The pocket and the strap](images/tote-4-pocket.svg){ .draft }

## 6. Materials and pieces

<!-- tour-step {
  "id": "materials",
  "say": "The bag is cut from canvas, and the lining from a lighter cotton. In the Materials tab, click Edit…. Choose Canvas as Main's fabric. Then add a material named Lining, colour #C9A66B, fill Hatch, fabric Cotton.",
  "point": {"tab": "materials"},
  "wait": {"materials": ["Main", "Lining"]},
  "do": [
    {"open": "materials"},
    {"method": "set_material", "params": {"material": "Main", "fabric": "canvas"}},
    {"method": "add_material", "params": {"name": "Lining", "color": "#C9A66B", "fill": "hatch", "fabric": "cotton"}}
  ],
  "more": [
    {"page": "design/pieces.md#material", "label": "Materials"}
  ],
  "picture": {"image": "tote-materials.png"}
} -->

The bag is cut from canvas, and the lining from a lighter cotton. In the
Materials tab, click Edit…:

- Select **Main** and choose Canvas as its fabric, for draping.
- Click New for a second material. Name it **Lining**, colour `#C9A66B`, fill
  Hatch, fabric Cotton.

![The Materials tab](images/tote-materials.png){ .app }

<!-- tour-step {
  "id": "pieces",
  "say": "With the Piece tool, click inside the body, the lining, the pocket and the strap, and name them Body, Lining, Pocket and Strap. Each starts with a 1 cm seam allowance.",
  "point": {"tool": "piece"},
  "wait": {"objects": ["Body", "Lining", "Pocket", "Strap"], "match": "kind"},
  "do": [
    {"choose": "piece"},
    {"click": {"from": "A", "dx": 20, "dy": 16}},
    {"set": "name", "value": "Body"},
    {"click": {"from": "A_t1", "dx": 20, "dy": 16}},
    {"set": "name", "value": "Lining"},
    {"click": {"from": "R", "dx": 9, "dy": 6}},
    {"set": "name", "value": "Pocket"},
    {"click": {"from": "Z", "dx": 30, "dy": 6}},
    {"set": "name", "value": "Strap"}
  ],
  "more": [
    {"page": "design/pieces.md#make-a-piece", "label": "Pieces"}
  ],
  "picture": {"image": "tote-piece-tool.png"}
} -->

With the Piece tool (++k++), click inside the body, the lining, the pocket and
the strap, and name them **Body**, **Lining**, **Pocket** and **Strap**. Each
starts with a 1 cm seam allowance. Then, in each piece's properties:

![The Piece tool](images/tote-piece-tool.png){ .app }

<!-- tour-step {
  "id": "piece-settings",
  "say": "In each piece's properties: Body, Cut 2. Lining, Cut 2 and Material Lining. Pocket, Fold Pocket_top. Strap, Cut 2, Allowance 0 and Grainline angle 0, along the strap.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["Body", "Lining", "Pocket", "Strap"]},
  "do": [
    {"choose": "select"},
    {"select": ["Body"]},
    {"set": "cut", "value": "2"},
    {"select": ["Lining"]},
    {"set": "cut", "value": "2"},
    {"set": "material", "value": "Lining"},
    {"select": ["Pocket"]},
    {"set": "fold", "value": "Pocket_top"},
    {"select": ["Strap"]},
    {"set": "cut", "value": "2"},
    {"set": "allowance", "value": "0"},
    {"set": "grainline.angle", "value": "0"}
  ],
  "more": [
    {"page": "design/pieces.md#cut-and-fold", "label": "Cut and fold"},
    {"page": "design/pieces.md#grainline", "label": "Grainline"},
    {"page": "design/pieces.md#seam-allowance", "label": "Seam allowance"}
  ]
} -->

| Piece | Set |
| --- | --- |
| Body | Cut `2` |
| Lining | Cut `2`, Material Lining |
| Pocket | Fold: Pocket_top. Its label reads *Pocket, cut 1 on fold* |
| Strap | Cut `2`, Allowance `0`, Grainline angle `0`, along the strap |

<!-- tour-step {
  "id": "notches",
  "say": "With the Notch tool, click on I and on J on the body's top, so the straps' ends are marked on the cutting line.",
  "point": {"tool": "notch"},
  "wait": {"objects": ["Body"]},
  "do": [
    {"choose": "notch"},
    {"click": {"on": "I"}},
    {"click": {"on": "J"}}
  ],
  "more": [
    {"page": "design/pieces.md#notches", "label": "Notches"}
  ]
} -->

The placement lines inside the body and the fold line down the strap become
the pieces' markings by themselves, and the hole marks the lining. With the
Notch tool (++t++), click on I and on J on the body's top, so the straps'
ends are marked on the cutting line.

## 7. Seams

<!-- tour-step {
  "id": "seams",
  "say": "Seams say which edges are sewn together, so the app checks their lengths. With the Seam tool, click side A, press Tab, click side B and press Enter, then name each seam as the tutorial's table gives them.",
  "point": {"tool": "seam"},
  "wait": {"objects": ["Sides", "Base_seam", "Corner_left", "Corner_right", "Top_seam", "Lining_sides", "Lining_base", "Lining_corner_left", "Lining_corner_right"]},
  "do": [
    {"choose": "seam"},
    {"method": "add_seam", "params": {"name": "Sides", "sideA": [{"piece": "Body", "edge": "Line_H_A"}], "sideB": [{"piece": "Body", "edge": "Line_B_C"}]}},
    {"method": "add_seam", "params": {"name": "Base_seam", "sideA": [{"piece": "Body", "edge": "Line_E_F"}], "sideB": [{"piece": "Body", "edge": "Line_E_F"}]}},
    {"method": "add_seam", "params": {"name": "Corner_left", "sideA": [{"piece": "Body", "edge": "Line_F_G"}], "sideB": [{"piece": "Body", "edge": "Line_G_H"}]}},
    {"method": "add_seam", "params": {"name": "Corner_right", "sideA": [{"piece": "Body", "edge": "Line_C_D"}], "sideB": [{"piece": "Body", "edge": "Line_D_E"}]}},
    {"method": "add_seam", "params": {"name": "Top_seam", "sideA": [{"piece": "Body", "edge": "Top"}], "sideB": [{"piece": "Lining", "edge": "Top_t1"}]}},
    {"method": "add_seam", "params": {"name": "Lining_sides", "sideA": [{"piece": "Lining", "edge": "Line_H_A_t1"}], "sideB": [{"piece": "Lining", "edge": "Line_B_C_t1"}]}},
    {"method": "add_seam", "params": {"name": "Lining_base", "sideA": [{"piece": "Lining", "edge": "Line_E_F_t1"}], "sideB": [{"piece": "Lining", "edge": "Line_E_F_t1"}]}},
    {"method": "add_seam", "params": {"name": "Lining_corner_left", "sideA": [{"piece": "Lining", "edge": "Line_F_G_t1"}], "sideB": [{"piece": "Lining", "edge": "Line_G_H_t1"}]}},
    {"method": "add_seam", "params": {"name": "Lining_corner_right", "sideA": [{"piece": "Lining", "edge": "Line_C_D_t1"}], "sideB": [{"piece": "Lining", "edge": "Line_D_E_t1"}]}}
  ],
  "more": [
    {"page": "design/pieces.md#seams", "label": "Seams"}
  ],
  "picture": {"image": "tote-seam-tool.png"}
} -->

Seams say which edges are sewn together, so the app checks their lengths and
the [drape app](../drape/index.md) knows what to sew. With the Seam tool
(++e++), click side A, press ++tab++, click side B, press ++enter++, and name
each seam in the Objects tab:

| Seam | Side A | Side B |
| --- | --- | --- |
| Sides | `Line_H_A` | `Line_B_C` |
| Base_seam | `Line_E_F` | `Line_E_F` |
| Corner_left | `Line_F_G` | `Line_G_H` |
| Corner_right | `Line_C_D` | `Line_D_E` |
| Top_seam | `Top` | `Top_t1` |

The two body pieces are sewn to each other at the sides and base, so each
edge is sewn to its copy on the other piece. The corners are each sewn across,
and the top of the bag is sewn to the top of the lining. Make the lining's
own seams the same way, from its copies: **Lining_sides**,
**Lining_base**, **Lining_corner_left** and **Lining_corner_right**.

Every seam's sides match, so the status bar shows no problems.

![The Seam tool](images/tote-seam-tool.png){ .app }

## 8. Notes

<!-- tour-step {
  "id": "notes",
  "say": "With the Text tool, click inside each piece and type its note, as the tutorial gives them. Each hangs from its piece and prints with it.",
  "point": {"tool": "text"},
  "wait": {"objects": ["Note", "Note2", "Note3", "Note4"], "match": "kind"},
  "do": [
    {"choose": "text"},
    {"click": {"from": "A", "dx": 20, "dy": 23}},
    {"set": "noteText", "value": "Finished size\n{=#width} × {=#height - #gusset / 2} × {=#gusset} cm"},
    {"click": {"from": "A_t1", "dx": 20, "dy": 23}},
    {"set": "noteText", "value": "Magnetic snap at the hole"},
    {"click": {"from": "R", "dx": 9, "dy": 12}},
    {"set": "noteText", "value": "Turn in the sides and base,\nfold at the top and topstitch\nto the bag at the placement lines"},
    {"click": {"from": "Z", "dx": 32.5, "dy": 10}},
    {"set": "noteText", "value": "Fold the long edges to the centre line, then in half, and topstitch"}
  ],
  "more": [
    {"page": "design/notes.md#add-a-note", "label": "Notes"},
    {"page": "design/notes.md#values-from-the-draft", "label": "Values from the draft"}
  ]
} -->

With the Text tool (++x++), click inside each piece and type its note. Each
hangs from its piece and prints with it:

| Piece | Note |
| --- | --- |
| Body | `Finished size` and, on the next line, `{=#width} × {=#height - #gusset / 2} × {=#gusset} cm` |
| Lining | `Magnetic snap at the hole` |
| Pocket | `Turn in the sides and base,`, `fold at the top and topstitch` and `to the bag at the placement lines`, on three lines |
| Strap | `Fold the long edges to the centre line, then in half, and topstitch` |

The `{= }` parts are worked out from the pattern, so the body's note reads
*40 × 32 × 12 cm* and follows the variables.

![The finished pieces](images/tote-5-pieces.svg){ .draft }

## What next

<!-- tour-step {
  "id": "done",
  "say": "The tote bag is drafted. Change width, height or gusset and watch every piece follow. Save the pattern to keep it."
} -->

- Change `width`, `height` or `gusset` and watch every piece, the pocket's
  place and the finished size follow.
- Open File → Publish… to lay the pieces out on the canvas and the lining,
  and print them.
- Open File → Drape… to see the bag sewn up: the example's drape file, beside
  the pattern, has the pieces placed already.
- Read [Shaping](../design/shaping.md) for more on transforms and rounded
  corners, and [Pieces](../design/pieces.md) for folds and seams.
