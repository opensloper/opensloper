---
description: "Place pattern pieces round the body for draping, starting from a guess and adjusting each piece."
---

# Place pieces

A new drape places every piece by a guess, and Pieces → Guess Placements
(++ctrl+g++) does the same for pieces not yet placed:

1. The front of each pattern stands in front of the body. The front is the
   piece on a fold with the deepest neckline, or else the largest piece.
2. Each piece sewn to a placed piece goes beside it along their longest seam.
3. The second of a pair cut mirrored goes as the mirror image of the first,
   on the other side of the body.
4. The pieces are wrapped round the body, each in a zone of the torso:
   - a piece on a fold on the centre front or centre back;
   - its grainline hanging straight down;
   - a pattern's pieces at the height where they best fit the body's girth,
     such as a skirt from the waist.
5. Pieces with no seams wait in a row beside the body.

With no body, or for pieces that do not wrap round the torso, such as a circle
skirt, the pieces stay flat in front of the body. Check the guess, and
change what it got wrong. Click a piece to select it, then:

| To | Do this |
| --- | --- |
| Move it across the view | Drag it |
| Move it towards or away from you | ++shift++ and drag it |
| Take it round the body, facing out | ++ctrl++ and drag it sideways |
| Turn it | Drag it with the right button: across turns it about the vertical, up and down tips it |
| Turn it in 15° steps | ++shift++ and drag with the right button |
| Turn it to face the other way | Pieces → Flip |
| Leave it out | Pieces → Unplace, or ++delete++ |

Each drag is one step to undo. The Properties tab shows where the selected
piece is as numbers you can type: its **position** in mm (X to the body's
left, Y towards its back, Z up from the floor) and its **turn** in degrees
about X, then Y, then Z. These are the numbers Blender uses for an object's
rotation.

## Place a piece in a zone of the body

A piece can be placed in a **zone** of the body instead of at a position. It
then follows the body: change the measurements or the size, and the piece
moves with it. The guess places pieces in zones.

Select the piece, and on the Properties tab choose a zone under **Zone of the
body**:

| Zone | Where |
| --- | --- |
| Torso front, back, left and right | Round the torso, from the crotch to the neck |
| Left and right arm, front and back | Down an arm, from the armhole to the wrist |
| Left and right leg, front and back | Down a leg, from the crotch to the ankle |
| None: placed freely | Leaves the zone; the piece stays where its zone put it, flat |

Then set where in the zone it goes:

| Setting | What it does |
| --- | --- |
| **Level** | How high, in mm, as a formula. On the torso it is a height; on an arm or leg it is how far down the limb. The zone's named levels are its variables, such as `#waist - 50` |
| **Round the body** | Degrees round from the zone's centre. From the front, 90 reaches the body's left side |
| **Spin in its own plane** | Degrees the piece turns flat, as for a piece cut on the bias |
| **Clearance** | How far off the body the piece goes. Tick **The drape's gap** to use the gap from the Patterns tab |
| **Wrap round the body** | Curves the piece round the body; untick it to lay the piece flat |

Each zone has its own named levels, which are always on the body:

| Zone | Named levels |
| --- | --- |
| Torso | `#crotch`, `#hip`, `#high_hip`, `#waist`, `#bust`, `#armpit`, `#shoulder`, `#neck` |
| Arms | `#elbow`, `#wrist` |
| Legs | `#knee`, `#calf`, `#ankle` |

A level can also use the body's measurements, such as `@height_waist`. The
value in mm shows under the formula, or why it cannot be worked out.

The level and the angle place one point of the piece: the middle of its
grainline, or its middle if it has none. For a piece on a fold it is the
point on the fold level with that. So a piece on a
fold at 0° is centred on the zone.

A wrapped piece keeps its lengths, as fabric does. Past a quarter of the way
round the body it goes on flat, so a wide piece does not overlap itself. In
Blender the piece starts curved, but the flat piece is its shape at rest.

Dragging a piece in a zone, or typing its position or turn, places it freely
again, flat. Undo puts it back in the zone.

## Layers

When one garment goes over another, such as a jacket over a shirt, put the
outer one on a higher layer. Set **Layer** in the Properties tab's **Cloth**
group:

- 0 is next to the body, and is where every piece starts.
- Each layer out puts the piece further off the body by the **layer gap**,
  5 mm by default. Set it on the Patterns tab.
- So a jacket on layer 1 starts outside its shirt on layer 0, and the two do
  not begin tangled in Blender.

A layer moves only a piece in a zone. For a piece placed freely, the field is
greyed out: put it where you want it. A piece keeps its layer when it is
placed freely and back in a zone.

## Freeze a piece

Tick **Frozen** in the **Cloth** group to keep a piece's shape when it is
draped in Blender. It stays as placed, flat or curved round the body, and
does not fall:

- When some of a pattern's pieces are frozen, the others still drape and are
  sewn to them.
- When every piece of a pattern is frozen, the pattern is a solid object in
  Blender. Another pattern drapes over it, and it takes no time to simulate.

A frozen piece keeps the shape it starts in: as placed, or as it was last
draped when you use
[Drape Again from Result](blender.md#draping-again-from-the-last-result).

## Strengthen a piece

A collar, cuff or facing with interfacing is stiffer than its fabric. Set
**Strengthen** in the **Cloth** group to how many times stiffer it is:

- 1 is as its fabric, and is where every piece starts.
- Up to 10, in steps of 0.5. Try 2 or 3 for a light interfacing.
- It makes the piece harder to stretch and to bend in Blender. Its weight
  stays its fabric's.

The Problems tab lists a piece whose zone cannot be used:

- its level cannot be worked out, such as a name from another zone;
- its level is past the zone's end: the piece is kept at the end;
- it is on an arm and the body has no arms, or there is no body.

## Align to a seam

The Properties tab lists the seams that join the selected piece to placed
pieces. Choose one and click **Align to Seam** (or double-click it) to move the
piece so its edge lies along the other piece's edge, the gap apart, as the two
would lie sewn together and opened out. **Fold Over Seam** turns it over about
the seam instead, onto the other piece. Darts are left out: the simulation
sews them shut.

## Attach an edge to the body

A garment held up only by the body can slide off it in the simulation: a
skirt that is wide at the hip, such as a circle skirt, falls past the hips to
the floor. Attach its waist to hold it there. Select the piece, and on the
Properties tab tick the edge under **Attached to the body**. Attached edges
are drawn thick and green. Each tick is one step to undo.

In Blender an attached edge starts on the body's surface, at the nearest
point to where it is placed, and stays there while the rest of the garment
is sewn and falls. Attach both halves' waists, or every piece's, as the
garment is held. With no body, an attached edge is held where it is placed,
so a bag hangs from its top edges.

An attached edge cannot move, so place it where it is once sewn. Where a seam
ends on attached edges, as a bag's side seams end at its top, those ends stay
as far apart as you placed them: put the front's and back's tops together.
Attach an edge on one side of a seam only, such as the bag's top and not its
lining's, and let the seam pull the other side to it.

