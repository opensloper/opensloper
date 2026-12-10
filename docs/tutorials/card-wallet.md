---
title: "Draft a leather card wallet pattern"
description: "Draft a leather card wallet pattern: one piece, folded into a card pocket, with a thumb notch, rounded corners and saddle-stitched sides."
---

<!-- tour {
  "title": "A card wallet",
  "description": "Draft a leather card wallet: one piece, folded into a card pocket, with a thumb notch and saddle-stitched sides.",
  "units": "mm"
} -->

# A leather card wallet

<!-- tour-step {
  "id": "welcome",
  "say": "This tour drafts a leather card wallet: one piece, folded into a card pocket, with a thumb notch, rounded corners and saddle-stitched sides.\n\nDo each step yourself, or click Show me and the app does it."
} -->

This tutorial drafts a card wallet cut from leather: one piece, folded at the
bottom so a lower front makes a pocket for cards, with a thumb notch to push
them out and saddle-stitched sides. Leather is cut to the finished size and
its edges are left raw or burnished, so there is no seam allowance. On the way
it covers rounded corners, splitting an edge, a curve shaped by its handles,
a material with no allowance, stitch lines and a row of stitch holes made with
a repeat.

The finished pattern is in the documentation's examples:
[card-wallet.sloper](../examples/card-wallet/card-wallet.sloper). Open it at
any point to compare. Do the [straight skirt block](skirt-block.md) first if
you are new to OpenSloper.

!!! note "Units"

    This tutorial works in millimetres. Before you start, set Edit →
    Preferences → Unit to Millimetres, so the new pattern is in mm.

!!! tip "Point names"

    The app names each new point with the next free letter. Make the points
    in the order the tutorial gives and their names match the text. Lines and
    curves are named after their ends, such as `Line_A_B`.

## 1. Variables

<!-- tour-step {
  "id": "variables",
  "say": "The wallet's sizes are variables. In the Variables tab, add width, back_height, front_height, corner, thumb, inset and spacing, as the tutorial's table gives them.",
  "point": {"tab": "variables"},
  "wait": {"variables": ["width", "back_height", "front_height", "corner", "thumb", "inset", "spacing"]},
  "do": [
    {"open": "variables"},
    {"method": "add_variable", "params": {"name": "width", "formula": "100", "description": "Width of the wallet: a card, 86 mm, with room for the stitching either side"}},
    {"method": "add_variable", "params": {"name": "back_height", "formula": "75", "description": "Height of the back, from the fold to its top"}},
    {"method": "add_variable", "params": {"name": "front_height", "formula": "60", "description": "Height of the front pocket, from the fold to its open edge"}},
    {"method": "add_variable", "params": {"name": "corner", "formula": "8", "description": "Radius of the back's rounded top corners"}},
    {"method": "add_variable", "params": {"name": "thumb", "formula": "12", "description": "Half the width of the thumb notch in the front"}},
    {"method": "add_variable", "params": {"name": "inset", "formula": "4", "description": "How far in from the edge the stitching runs"}},
    {"method": "add_variable", "params": {"name": "spacing", "formula": "4", "description": "Distance between stitch holes: the pricking iron's"}}
  ],
  "more": [
    {"page": "design/formulas.md#variables", "label": "Variables"}
  ]
} -->

Start a new pattern (File → New) and save it as `card-wallet.sloper`. The
wallet's sizes are variables: save
[card-wallet.sloper](../examples/card-wallet/card-wallet.sloper) somewhere
else, click Import… in the Variables tab and choose it. These are added:

| Name | Formula | What it is |
| --- | --- | --- |
| `width` | `100` | Width of the wallet: a card, 86 mm, with room for the stitching either side |
| `back_height` | `75` | Height of the back, from the fold to its top |
| `front_height` | `60` | Height of the front pocket, from the fold to its open edge |
| `corner` | `8` | Radius of the back's rounded top corners |
| `thumb` | `12` | Half the width of the thumb notch in the front |
| `inset` | `4` | How far in from the edge the stitching runs |
| `spacing` | `4` | Distance between stitch holes: the pricking iron's |

## 2. The outline

<!-- tour-step {
  "id": "outline",
  "say": "The piece is drafted flat: the back at the top, then the fold, then the front. With the Line tool, click in open space for A; level with A, about 100 mm to its right, for B; below B, about 135 mm down, for C; left of C, below A, for D; and A again to close the outline.",
  "point": {"tool": "line"},
  "wait": {"objects": ["A", "B", "C", "D", "Line_A_B", "Line_B_C", "Line_C_D", "Line_D_A"], "match": "kind"},
  "do": [
    {"choose": "line"},
    {"click": {"x": 0, "y": 0}},
    {"click": {"x": 100, "y": 0}},
    {"click": {"from": "B", "dx": 0, "dy": 135}},
    {"click": {"from": "C", "dx": -100, "dy": 0}},
    {"click": {"on": "A"}}
  ],
  "more": [
    {"page": "design/drawing.md#lines-and-curves", "label": "Lines and curves"}
  ]
} -->

The piece is drafted flat: the back at the top, then the fold, then the front
below it, its open edge at the bottom.

Draw it in one go with the Line tool (++l++). Each click makes a point and
carries the line on from it:

1. Click in open space for **A**, the back's top left.
2. Click level with A, about 100 mm to its right, for **B**.
3. Click below B, about 135 mm down, for **C**: the front's open edge.
4. Click left of C, level with it and below A, for **D**.
5. Click A to close the outline.

<!-- tour-step {
  "id": "outline-sizes",
  "say": "With the Select tool, set each point in the properties: A at X 0, Y 0; B #width; C #back_height + #front_height; D #width.",
  "point": {"tab": "properties"},
  "wait": {"objects": ["A", "B", "C", "D"]},
  "do": [
    {"choose": "select"},
    {"select": ["A"]},
    {"set": "x", "value": "0"},
    {"set": "y", "value": "0"},
    {"select": ["B"]},
    {"set": "length", "value": "#width"},
    {"select": ["C"]},
    {"set": "length", "value": "#back_height + #front_height"},
    {"select": ["D"]},
    {"set": "length", "value": "#width"}
  ]
} -->

With the Select tool (++s++), click each point and set it in the properties.
Click the wand button, **f**, at the right of a field to choose a variable or
a formula:

| Point | X and Y, or Length |
| --- | --- |
| A | X `0`, Y `0` |
| B | `#width` |
| C | `#back_height + #front_height` |
| D | `#width` |

<!-- tour-step {
  "id": "corner-a",
  "say": "The back's top corners are rounded, so they wear well. Select Line_D_A and Line_A_B and choose Round Corner. Set the arc's Radius to #corner.",
  "point": {"command": "roundCorner"},
  "wait": {"objects": ["Corner_A", "E", "F"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_D_A", "Line_A_B"]},
    {"command": "roundCorner"},
    {"set": "radius", "value": "#corner"}
  ],
  "more": [
    {"page": "design/shaping.md#rounded-corners", "label": "Rounded corners"}
  ]
} -->

The back's top corners are rounded, so they wear well:

<!-- tour-step {
  "id": "corner-b",
  "say": "Do the same at B with Line_F_B and Line_B_C, Radius #corner.",
  "point": {"command": "roundCorner"},
  "wait": {"objects": ["Corner_B", "G", "H"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_F_B", "Line_B_C"]},
    {"command": "roundCorner"},
    {"set": "radius", "value": "#corner"}
  ]
} -->

1. Select `Line_D_A` and `Line_A_B` and choose Tools → Edge → Round Corner.
   An arc, `Corner_A`, replaces the corner, with points **E** and **F** where
   it meets the edges, which are cut back to them. Set its Radius to
   `#corner`.
2. Do the same at B with `Line_F_B` and `Line_B_C`, which makes `Corner_B`
   and points **G** and **H**, Radius `#corner`.

The sharp corners stay behind as construction lines, as guides.

![The outline](images/wallet-1-outline.svg){ .draft }

## 3. The fold

<!-- tour-step {
  "id": "fold",
  "say": "The fold runs across where the front ends. With the Point tool, click on Line_D_E nearer D for I, and on Line_H_C nearer C for J, each with Distance or ratio #front_height. Then choose Fold in Draw as, draw I to J with the Line tool, and go back to Outline.",
  "point": {"tool": "point"},
  "wait": {"objects": ["I", "J", "Line_I_J"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_D_E", "at": 0.45}},
    {"click": {"along": "Line_H_C", "at": 0.55}},
    {"choose": "select"},
    {"select": ["I"]},
    {"set": "value", "value": "#front_height"},
    {"select": ["J"]},
    {"set": "value", "value": "#front_height"},
    {"drawAs": "fold"},
    {"choose": "line"},
    {"click": {"on": "I"}},
    {"click": {"on": "J"}},
    {"drawAs": "outline"}
  ]
} -->

The fold runs across where the front ends when it is folded up. With the
Point tool (++p++), click on `Line_D_E`, the left side below the corner,
nearer D, for **I**: open the wand beside its Distance or ratio and choose
`#front_height`. Click on `Line_H_C` nearer C for **J**, Distance or ratio
`#front_height`. Then choose Tools → Draw As → Fold, draw I to J, and go back
to Outline.

## 4. The thumb notch

<!-- tour-step {
  "id": "notch-points",
  "say": "The thumb notch is a dip in the front's open edge. With the Point tool, click on Line_C_D nearer C for K, and nearer D for L, each with Distance or ratio #width / 2 - #thumb.",
  "point": {"tool": "point"},
  "wait": {"objects": ["K", "L"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_C_D", "at": 0.35}},
    {"click": {"along": "Line_C_D", "at": 0.65}},
    {"choose": "select"},
    {"select": ["K"]},
    {"set": "value", "value": "#width / 2 - #thumb"},
    {"select": ["L"]},
    {"set": "value", "value": "#width / 2 - #thumb"}
  ]
} -->

The notch is a dip in the front's open edge, so a thumb can push the cards up.
The edge is split either side of it, and a curve takes the middle part's
place.

<!-- tour-step {
  "id": "split",
  "say": "Split the edge either side of the notch. Select Line_C_D and K and choose Split Edge. Then select Line_K_D and L and split it again. Select Line_K_L and set its Role to Construction: a curve replaces it.",
  "point": {"command": "splitEdge"},
  "wait": {"objects": ["Line_C_K", "Line_K_L", "Line_L_D"]},
  "do": [
    {"choose": "select"},
    {"select": ["Line_C_D", "K"]},
    {"command": "splitEdge"},
    {"select": ["Line_K_D", "L"]},
    {"command": "splitEdge"},
    {"select": ["Line_K_L"]},
    {"set": "role", "value": "Construction"}
  ],
  "picture": {"image": "wallet-split.png"}
} -->

![Split Edge](images/wallet-split.png){ .app }

<!-- tour-step {
  "id": "notch-curve",
  "say": "With the Curve tool, draw a curve from K to L. Set its start angle and end angle to 90 and both handles to #thumb, so it dips into the front.",
  "point": {"tool": "curve"},
  "wait": {"objects": ["Curve_K_L"]},
  "do": [
    {"choose": "curve"},
    {"click": {"on": "K"}},
    {"click": {"on": "L"}},
    {"choose": "select"},
    {"select": ["Curve_K_L"]},
    {"set": "angle1", "value": "90"},
    {"set": "length1", "value": "#thumb"},
    {"set": "angle2", "value": "90"},
    {"set": "length2", "value": "#thumb"}
  ],
  "more": [
    {"page": "design/drawing.md#lines-and-curves", "label": "Lines and curves"}
  ]
} -->

1. Click on `Line_C_D` nearer C for **K**, and nearer D for **L**, each with
   Distance or ratio `#width / 2 - #thumb`.
2. Select `Line_C_D` and K, and choose Tools → Edge → Split Edge. The edge is
   now `Line_C_K` and `Line_K_D`.
3. Select `Line_K_D` and L, and split it again, into `Line_K_L` and
   `Line_L_D`.
4. Select `Line_K_L` and set its Role to Construction: the curve replaces it.
5. With the Curve tool (++c++), draw a curve from K to L, and set its handles:

| Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- |
| `90` | `#thumb` | `90` | `#thumb` |

The curve leaves K straight up, into the front, and arrives at L coming
straight down: its end angle points back along it, up. Change `thumb` and the
notch grows or shrinks.

![The fold and the thumb notch](images/wallet-2-notch.svg){ .draft }

## 5. Leather, with no allowance

<!-- tour-step {
  "id": "leather",
  "say": "In the Materials tab, click Edit…. Rename Main to Leather, give it the colour #8B5A2B and the fabric Leather, and set its Allowance to 0, so its pieces have no seam allowance.",
  "point": {"tab": "materials"},
  "wait": {"materials": ["Leather"]},
  "do": [
    {"open": "materials"},
    {"method": "rename_material", "params": {"material": "Main", "name": "Leather"}},
    {"method": "set_material", "params": {"material": "Leather", "color": "#8B5A2B", "fabric": "leather", "allowance": 0}}
  ],
  "more": [
    {"page": "design/pieces.md#material", "label": "Materials"}
  ]
} -->

In the Materials tab, click Edit…. Rename **Main** to **Leather**, give it
the colour `#8B5A2B` and the fabric Leather, and set its Allowance to `0`.
Pieces cut from it start with no seam allowance: the cutting line is the
outline.

<!-- tour-step {
  "id": "piece",
  "say": "With the Piece tool, click inside the outline and name the piece Sleeve. Its cutting line is its outline, and the fold line is marked on it.",
  "point": {"tool": "piece"},
  "wait": {"objects": ["Sleeve"], "match": "kind"},
  "do": [
    {"choose": "piece"},
    {"click": {"from": "A", "dx": 50, "dy": 40}},
    {"set": "name", "value": "Sleeve"}
  ],
  "more": [
    {"page": "design/pieces.md#make-a-piece", "label": "Pieces"}
  ]
} -->

With the Piece tool (++k++), click inside the outline and name the piece
**Sleeve**. Its cutting line is its outline, and the fold line is marked on
it.

## 6. The stitching

<!-- tour-step {
  "id": "stitch-points",
  "say": "The stitching runs #inset in from each side, the same distance either side of the fold. With the Point tool, click on the fold line near I for M, Distance or ratio #inset, then below M for N and above M for O, each Length #front_height - #inset. Do the same near J for P, Q and R.",
  "point": {"tool": "point"},
  "wait": {"objects": ["M", "N", "O", "P", "Q", "R"]},
  "do": [
    {"choose": "point"},
    {"click": {"along": "Line_I_J", "at": 0.05}},
    {"click": {"from": "M", "dx": 0, "dy": 40}},
    {"click": {"from": "M", "dx": 0, "dy": -40}},
    {"click": {"along": "Line_I_J", "at": 0.95}},
    {"click": {"from": "P", "dx": 0, "dy": 40}},
    {"click": {"from": "P", "dx": 0, "dy": -40}},
    {"choose": "select"},
    {"select": ["M"]},
    {"set": "value", "value": "#inset"},
    {"select": ["P"]},
    {"set": "value", "value": "#inset"},
    {"select": ["N"]},
    {"set": "length", "value": "#front_height - #inset"},
    {"select": ["O"]},
    {"set": "length", "value": "#front_height - #inset"},
    {"select": ["Q"]},
    {"set": "length", "value": "#front_height - #inset"},
    {"select": ["R"]},
    {"set": "length", "value": "#front_height - #inset"}
  ]
} -->

Each side is stitched through both layers, from the front's open edge down to
the fold and up the back the same distance, so the holes meet when the piece
is folded. The stitch line runs `inset` in from the edge.

<!-- tour-step {
  "id": "stitch-lines",
  "say": "Choose Stitch in Draw as, draw O to N and R to Q with the Line tool, and go back to Outline.",
  "point": {"drawAs": true},
  "wait": {"objects": ["Line_O_N", "Line_R_Q"]},
  "do": [
    {"drawAs": "stitch"},
    {"choose": "line"},
    {"click": {"on": "O"}},
    {"click": {"on": "N"}},
    {"choose": "line"},
    {"click": {"on": "R"}},
    {"click": {"on": "Q"}},
    {"drawAs": "outline"}
  ],
  "more": [
    {"page": "design/pieces.md#markings", "label": "Markings"}
  ]
} -->

1. Click on the fold line near I for **M**, Distance or ratio `#inset`: on
   the fold, in from the left edge.
2. Click below M for **N** and above M for **O**, each with Length
   `#front_height - #inset`.
3. Click on the fold line near J for **P**, Distance or ratio `#inset`, then
   below P for **Q** and above P for **R**, each with Length
   `#front_height - #inset`.
4. Choose Draw As → Stitch, draw O to N and R to Q, and go back to Outline.

<!-- tour-step {
  "id": "holes-left",
  "say": "The holes are a repeat: points evenly spaced between two points. Select O, then N, and choose Repeat Points. Set its Count to round(Line_O_N.length / #spacing) + 1, and choose Hole as its Marker, with Size 1.",
  "point": {"command": "repeat"},
  "wait": {"objects": ["S"]},
  "do": [
    {"choose": "select"},
    {"select": ["O", "N"]},
    {"command": "repeat"},
    {"select": ["S"]},
    {"set": "count", "value": "round(Line_O_N.length / #spacing) + 1"},
    {"set": "marker", "value": "Hole"},
    {"set": "markerSize", "value": "1"}
  ],
  "more": [
    {"page": "design/shaping.md#repeats", "label": "Repeats"}
  ],
  "picture": {"image": "wallet-holes.png", "of": {"canvas": true}, "when": "done"}
} -->

The holes are a repeat: points evenly spaced between two points, all
marked as holes.

![The stitching holes, a repeat](images/wallet-holes.png){ .app }

<!-- tour-step {
  "id": "holes-right",
  "say": "Do the same from R to Q for T, with Count round(Line_R_Q.length / #spacing) + 1.",
  "point": {"command": "repeat"},
  "wait": {"objects": ["T"]},
  "do": [
    {"choose": "select"},
    {"select": ["R", "Q"]},
    {"command": "repeat"},
    {"select": ["T"]},
    {"set": "count", "value": "round(Line_R_Q.length / #spacing) + 1"},
    {"set": "marker", "value": "Hole"},
    {"set": "markerSize", "value": "1"}
  ]
} -->

1. Select O, then hold ++shift++ and select N, and choose Tools → Points →
   Repeat Points. The repeat, **S**, has its first and last points on O and
   N.
2. Set its **Count** to `round(Line_O_N.length / #spacing) + 1`, so the holes
   are about `spacing` apart however long the side is.
3. Choose Hole as its Marker, with Size `1`.
4. Do the same from R to Q for **T**, with Count
   `round(Line_R_Q.length / #spacing) + 1`.

The two halves of each row are the same length either side of the fold, so
the holes on the back meet those on the front when the wallet is folded.

## 7. A note

<!-- tour-step {
  "id": "note",
  "say": "With the Text tool, click inside the piece and type its note: Punch the holes, fold on the fold line and saddle stitch both sides, on three lines.",
  "point": {"tool": "text"},
  "wait": {"objects": ["Note"], "match": "kind"},
  "do": [
    {"choose": "text"},
    {"click": {"from": "A", "dx": 50, "dy": 52.5}},
    {"set": "noteText", "value": "Punch the holes,\nfold on the fold line\nand saddle stitch both sides"}
  ],
  "more": [
    {"page": "design/notes.md#add-a-note", "label": "Notes"}
  ],
  "picture": {"image": "wallet-text-tool.png"}
} -->

With the Text tool (++x++), click inside the piece and type
`Punch the holes,`, `fold on the fold line` and
`and saddle stitch both sides`, on three lines. It prints with the piece.

![The Text tool](images/wallet-text-tool.png){ .app }

![The finished wallet](images/wallet-3-sleeve.svg){ .draft }

## What next

<!-- tour-step {
  "id": "done",
  "say": "The card wallet is drafted. Change width or front_height and watch the fold, the notch and the stitch holes follow. Save the pattern to keep it."
} -->

- Change `width` for a wider wallet, or `front_height` for a shallower
  pocket, and watch the fold, the notch and the stitch holes follow.
- Set `spacing` to your pricking iron's spacing: the count of holes changes to
  keep them evenly spaced.
- Open File → Publish… to print the piece at full size, and cut round it.
- Read [Shaping](../design/shaping.md) for more on rounded corners and
  repeats, and [Material](../design/pieces.md#material) for materials.
