---
description: "Draw points and lines freely while OpenSloper records how each was placed, so the pattern follows the measurements when they change."
---

# Draw points and lines

You draw freely, and OpenSloper records *how* each point was placed: what it
was measured from and how far. When the measurements change, the point moves
with them.

## Snapping decides the operation

With the Point, Line or Curve tool, the pointer snaps to what is near it, and
that decides what kind of point a click makes. In order:

| Near | A click makes | Operation |
| --- | --- | --- |
| An existing point | Uses that point | — |
| Where two edges cross | A point at the crossing | Intersection of edges |
| An edge | A point on it, measured from its nearer end | Point along an edge |
| Level with a point, or straight above or below it | A point that distance from it | Offset point |
| Nothing, while drawing a line or curve | A point across and down from where it starts | Offset point |
| Nothing | A point where you click | Free point |

A marker shows the kind of snap, a dotted guide shows the point it lines up
with, and the status bar says what the click will make, such as *New point
30 mm right of B*. While drawing a line, its start point is lined up with first.

### Choosing the point it is measured from

A spot can line up with several points. A click measures from the nearest.
To measure from another, use the snap ring with the Point, Line or Curve tool:

1. Press on the spot and hold the button still.
2. After a moment a ring opens round the spot, with a handle for each point
   it lines up with. Each handle is on the side its point is on: a point
   above has its handle at the top.
3. Move onto a handle. It lights, a guide runs to its point, and the status
   bar says what letting go will make.
4. Let go on the handle.

Letting go anywhere else uses the nearest point, as a click does. Press
++escape++ to make nothing. These tools make their point when you let go of
the button, so a quick click works as before.

While drawing a line, the point it starts from is always offered first, as
*the start* until it is made. So a click level with the start measures from
it, and the ring can measure from another point instead.

Distances are rounded to a tenth of a millimetre (or 0.1 cm, 0.01 in in those
units), ready to be replaced by a formula in the Properties tab. When a snap
made the wrong kind of point, [change its type](points.md#changing-a-points-type)
instead of drawing it again.

## Lines and curves

Lines and curves take two clicks, and drawing carries on from the end. So
you can draft a whole outline with the Line or Curve tool alone:

- The first click in open space makes a free point.
- Each later click in open space makes a point across and down from the
  point before, such as *New point 120 across and 80 down from B*.
- A click level with the point before, or straight above or below it, makes
  a point that distance from it, with a Length. This works for the second
  click too, before the first point is made.
- Moving the first point moves the whole outline, and an across or down
  length can become a formula, such as `@waist / 4`.
- Click the first point again to close the outline.

With
the Curve tool, hold ++shift++ as you click to carry the last curve on through
the point instead, as one smooth [curve path](shaping.md#curve-paths). New
edges are outlines; choose another kind first in Tools → Draw As (in the web
app, the *Draw as* box in the Properties tab while a drawing tool is chosen),
or change an edge's role in its properties. Outlines are what pieces are made of;
construction lines are thin, grey and dashed, and are only guides.

In desktop Design, open **Preferences → Design → Line Styles** to choose a
colour, line pattern and width for each role. **Reset this role** restores
its defaults. The Lines tab shows the same styles.

A new curve starts straight. Select it to see its handles, and drag a handle's
end to shape it, or type its angles and lengths in the properties. Tools →
Edge → Change to Curve and Change to Line turn one into the other in place.
A line that is a piece's fold, or whose part is, stays a line: a fold has to
be straight.

## Moving an end to another point

A line's or curve's end can go to another point, without drawing it again.

1. With the Select tool, click the line, so it alone is selected. A small square
   shows just inside each end.
2. Drag a square. A dashed line shows the edge as it would be, and the status bar
   says what dropping it would do.
3. Drop it. ++escape++ on the way leaves it as it was.

| Dropped on | The end goes to |
| --- | --- |
| A point | That point |
| An edge or a crossing | A new point there |
| Open space | A new point, across and down from the edge's other end |
| Its own point | Nothing changes |

The Start and End rows in the Properties tab do the same, and help when points
lie on each other.

- The edge keeps its role, its formulas and everything that uses it. A curve's
  handles keep their angles and lengths.
- The point it left stays. Delete it if nothing needs it.
- Dragging the end point itself still moves the point, with all that uses it.
- An end of a piece's edge leaves a gap until the next edge's end goes to the
  same point. The status bar and the Problems tab say so meanwhile.
- An edge that looks very short has no squares: zoom in, or use the rows.
- It is refused for a point that is placed from the edge, for an end at a
  rounded corner or a split, and for an edge that a transform copies without
  the new point.

## Moving points

Drag a point with the Select tool, or nudge the selected points with the arrow
keys: 1 mm a press, 10 mm with ++shift++. Dragging one point moves it by
itself; see below for moving several. Only plain numbers change: a point
with one formula moves along its other number only, so a point whose x is a
formula moves up and down along a dashed guide. A point placed only by
formulas, or by other objects, stays put and the status bar says why. Change
its formulas in the Properties tab instead.

### Moving a line or a selection

Select a line, curve or circle and drag it to move it. Until it is selected, a
drag from it draws a selection box. To move several objects, select them and
drag any one of them, or use the arrow keys.

- An edge moves by the points it is drawn through: both ends of a line, every
  point of a curve path, the centre of a circle. Curves keep their shape, and
  edges that share those points stretch.
- The selection keeps its shape. What you drag lands on round numbers, and the
  rest moves exactly as far.
- A point that follows another selected point, such as an offset from it, moves
  with it and keeps its numbers.
- Crossings, midpoints and other points placed by objects follow what places
  them. A point along an edge that stays put slides along the edge.
- If one of them is locked, or placed by formulas, nothing moves and the status
  bar names it. With one formula, everything moves in the other direction only,
  along a dashed guide. ++ctrl++ (++cmd++ on a Mac) and drag adds to the
  formulas, as below.

### Keeping a formula

Hold ++ctrl++ (++cmd++ on a Mac) and drag to move what a formula places:

- The formula is kept, with a number added at its end. `@waist / 4` dragged
  12 mm to the right becomes `@waist / 4 + 12`.
- Dragging again changes that number, and it goes when it comes to 0. An ease
  you typed there yourself, as in `@waist / 4 + 10`, is changed the same way.
- A number with a unit, such as `+ 1cm`, stays in that unit.

This works for points, notes, curve handles and selections. Plain numbers move as
in any drag. A point placed by other objects, such as a crossing, still stays
put.

## Locking objects

Lock a finished part of a pattern so it can't be changed by accident: select
the objects and choose Edit → Lock, or tick Locked in the Properties tab. In
the web app, Lock and Unlock are in the *Tools…* box on the toolbar.
A locked object is drawn greyed. You can still select it, copy it and draw
from it, and its formulas still work: when a measurement or a variable it
uses changes, it moves as usual.

What you can't do is move it, change its formulas, name or settings, or
delete it; the Properties tab shows its values without letting you edit
them, and the status bar says why when something is refused. Anything else
that would change it is refused too, such as splitting one of a locked
piece's edges or adding a notch to it. A line drawn inside a locked piece
isn't added to it as a marking.

Edit → Unlock, or clearing Locked, makes it editable again. Locking and
unlocking are each one undo step, and the lock is saved with the pattern. A
pasted copy of a locked object starts unlocked.

## Bisecting a corner

Drafting instructions often say to bisect a corner and mark a distance along
the bisector, such as 2.5 cm into the corner of an armhole. There is no
separate command for it: make an offset point from the corner, and give it the
distance as its Length and the bisector's direction as its Angle.

The direction is `bisect` of the two sides' directions, which gives the
direction halfway between them. Each side must point away from the corner. A
line's angle runs from its start to its end, so add 180 to a line that ends
at the corner. For a corner at A between `Chest_line`, drawn from A, and
`Side_line`, drawn to A:

```
bisect(Chest_line.angle, Side_line.angle + 180)
```

The point stays on the bisector when the measurements move the lines.

Without lines there, use the points: `direction(A, B)` is the direction from A
to B. For a corner at A between B and C:

```
bisect(direction(A, B), direction(A, C))
```

## Other operations

| Command | Makes |
| --- | --- |
| Tools → Arc | An arc around a selected point |
| Tools → Edge → Split Edge | Two parts of an edge, split at a point on it; pieces and seams that used the edge take the parts. To split a line where there is no point yet, select it, then double-click it there: a point along the line is added and the line split at it |
| Tools → Edge → Replace in Outline | New edges in place of part of a piece's outline, and the piece keeps its settings and seams: see [Pieces](pieces.md#redraw-part-of-the-outline) |
| Tools → Edge → Round Corner | An arc rounding the corner where two selected edges meet |
| Tools → Offset | A line following an edge, or a run of edges, at a distance: stitch lines, facings |
| Tools → Points → Merge Points | One point from several, which everything that used them then uses |
| Tools → Points → Break Point | One point for each edge that meets at a point |
| Tools → Points → Change To | The first selected point placed another way, from the other selected objects; see [Point types](points.md#changing-a-points-type) |
| Tools → Points → Repeat Points | A row of evenly spaced points between two selected points or along a selected edge |
| Tools → Transform | Rotated, mirrored or moved copies, which follow their sources |

In the web app, Arc, the Edge, Offset and Markings commands, Merge Points,
Break Point, Repeat Points and Go to Source are in the *Tools…* box on the
toolbar, and Change To is the *Change to* box in the Properties tab, shown
while a point is selected. Select the objects first.

[Curves, copies and repeats](shaping.md) explains curve paths, offsets,
rounded corners, transforms and repeats. Every operation and its settings are
listed in
[Operations and objects](../reference/operations.md).

## The right-click menu

Right-click an object with the Select tool for the commands that fit it.
The desktop and web apps show the same menu.

- Right-clicking an object that isn't selected selects it first.
- Right-clicking one that is selected keeps the whole selection, so the menu
  offers what works on all of it: Merge Points for several points, Round
  Corner for two edges that meet.
- Right-clicking empty canvas keeps the selection, and offers Paste when
  there is something to paste.

The menu lists only what fits. A point offers Arc, Mark Hole, Break Point
where edges meet at it, and Change Point To when the other selected objects
can place it. An edge offers Change to Line or Change to Curve, Offset and
Repeat Points. A piece offers Hide, Isolate, Bring to Front and Send to Back.
Transforms, Lock or Unlock, and Cut, Copy and Delete follow.

Two submenus come last:

- **Select Here** lists everything under the pointer, to pick one where
  several lie together.
- **Connected** lists what the object reads and what reads it: a point's
  lines, a line's end points and pieces, a piece's edges. Choose one to
  select it.
