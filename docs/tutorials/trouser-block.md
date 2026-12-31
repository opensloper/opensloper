---
title: "Draft a trouser block from measurements"
description: "Draft a straight-leg trouser block from body measurements: crotch curves, inside legs that match in length, darts, mirrored pairs and seams."
---

# A trouser block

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

Draw the lines as you did on the front:

| Line | From | To | Role |
| --- | --- | --- | --- |
| `Back_crease` | V | X | Construction |
| `Back_side_lower` | Y | AA | Outline |
| `Back_inside_lower` | Z | AB | Outline |
| `Back_hem` | AB | AA | Outline |

Then the two side curves. The handles are the same lengths as the front's, so
the side seams match:

| Curve | From | To | Start angle | Start handle | End angle | End handle |
| --- | --- | --- | --- | --- | --- | --- |
| `Back_side_top` | S | R | `255` | `@waist_to_hip_side / 3` | `90` | `@waist_to_hip_side / 3` |
| `Back_side_upper` | R | Y | `270` | `(@waist_to_knee - @waist_to_hip_side) / 3` | `Back_side_lower.angle + 180` | `(@waist_to_knee - @waist_to_hip_side) / 3` |

### The crotch point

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

To colour the pieces, click Edit… in the Materials tab. Set Main's colour to
`#8C7B9E` and its fabric to Cotton.

### Notches

With the Notch tool (++t++), click these places:

1. On the front: B, J and K.
2. On the back: P, Y and Z.
3. On Back_crotch, a little less than halfway from P to AE.

Then select Back and set **Notch 4 position** to `1`. The front crotch now has
one notch and the back crotch two, so you can tell them apart. The others match
the legs at the knee.

## 7. The darts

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
