---
description: "Turn closed outlines into pattern pieces with seam allowance, grainline, notches, the number to cut and material."
---

# Pieces

A piece is a closed outline of edges, with everything needed to cut it: seam
allowance, grainline, notches, how many to cut, and its material.

## Make a piece

Choose the Piece tool (++k++) and click inside a closed outline. The piece is
made from the outline edges around the click, whichever way they were drawn;
construction lines are left out. The tool stays on for the next piece until
++escape++.

A piece is made of whole edges. If its outline uses only part of an edge, such
as a hem drawn once under both front and back, the piece is refused and the
status bar names the edge: split it at the point where the pieces meet (select
the edge and the point, then Tools → Edge → Split Edge) and click again.
Splitting an edge that pieces already use moves them onto the parts.

Once the pattern has a piece, an outline edge that no piece uses is a problem,
since it does not print: often an edge added after its piece was made, or one
left out of the piece by mistake. Make the piece again to take it in, or set
the edge to Construction if it is only a guide.

## Redraw part of the outline

You can swap edges of a piece for new ones without making the piece again. It
keeps its allowances, notches, grainline, markings, cut, material and seams.

1. Draw the new edges with the Line or Curve tool, between two corners of the
   piece's outline. To start or end partway along an edge, split that edge there
   first.
2. Select the piece, then add the new edges with ++shift++ and a click.
3. Choose Tools → Edge → Replace in Outline, or right-click for the same
   command. In the web app it is in the Tools box.

The two corners decide which edges go. An outline runs both ways between them,
and the shorter way is replaced. If that is the wrong part, undo and choose
**Replace Other Way Round**.

| What | What happens to it |
| --- | --- |
| Old edges | They stay as construction lines, unless another piece uses them. Delete them if nothing else needs them |
| Allowance, mirrored ends and line type | The new edges take them from the old ones. Where the old edges differ from each other, the new ones have the piece's allowance |
| Notches | Each stays the same distance along the outline. One that no longer fits is taken off |
| Seams | The new edges are sewn in place of the old. The seam's **Difference** shows if the length has changed |
| Fold | One straight edge can replace a fold edge; anything else is refused |
| Stitch holes and dart caps | They stay when one edge replaces one, and are taken off otherwise |

The status bar says what was taken off, if anything, and what was replaced. If a seam sews
only some of the edges you are replacing, the change is refused: replace that
part on its own, or delete the seam first.

## Seam allowance

A new piece starts with the allowance in its properties; type a formula to
change it. To give one edge its own allowance, choose the edge under
**Own allowance**: it gets a row of its own, named after the edge. Empty that
row to go back to the piece's allowance.

A hem's allowance can end as a mirror image of the edges beside it, so it
lies flat when turned up: choose the edge under **Mirrored ends**. The
[Features tab's hem](features.md#hem) does this for you.

## Grainline

New pieces have a grainline at 90°, straight up and down the piece. Under
**Grainline** choose At an angle and type the angle, or Between two points and
choose the two points under Grainline from and Grainline to, or None.

## Notches

Choose the Notch tool (++t++) and click on a piece's edge. On a point the
notch follows the point; elsewhere it is placed a distance along the edge. A
notch on an edge two pieces share goes on both, so they match. Click a notch
to remove it.

## Cut and fold

**Cut** says how many to cut, and **Mirrored** whether every other one is
turned over, as for a left and a right. **Fold** puts a piece on the fold of
one of its straight edges: that edge has no allowance and shows a fold mark,
and the label reads *Front, cut 1 on fold*.

## Lining up the sizes

**Align sizes at** chooses a point that every size of the piece shares when
[every size is drawn](../measure/in-design.md#see-every-size) or
[printed on one sheet](../publish/sizes.md). Without one the sizes lie as they are drafted. A piece on a fold always lines up along its
fold; a point then only moves the sizes along it.

## Material

Each piece is cut from a material, which gives it its colour on screen and puts
it on that material's cut list. The Materials tab lists them with the cut
list; Edit… opens the Materials window, which adds, renames, recolours and
deletes materials, switches one between a tint and hatching, and can give one
a seam allowance: new pieces start with the first material's. Each change is
one undo step and shows at once on the canvas.

A material can also have a size, in the pattern's unit. A width alone is a
roll, such as fabric 150 cm wide; a width and a length are a sheet, such as a
board or a remnant. A piece that cannot be cut from it is listed under
Problems. A piece is measured by its cutting line, opened out if it is cut on a
fold, turned so its grainline runs along the material, as you would lay it to
cut. For material with no grain,
such as felt or foam, tick Allow quarter turns, and a piece also fits if it
fits turned. Only one piece at a time is checked: how much material they all
need together is on the publish app's Materials tab.

**Fabric** says how the material drapes when its pieces are
[draped in Blender](../drape/blender.md): cotton, silk,
jersey, wool, denim, canvas or leather. Each has its own weight and
stiffness, so silk falls in soft folds and canvas stands stiffer. A
material with no fabric set drapes as cotton.

## Markings

Points and lines inside a piece can be marked on it: a point with a marker
(hole, button, match dot or buttonhole) and a line drawn as a placement, stitch, fold, cut,
skive or edge-finish line are added to the pieces they lie in. Tools → Markings
adds them by hand, and stitch holes along an edge.

## Overlapping pieces

Front and back are usually drafted over each other, as on paper. The View
menu has ways to see one at a time without moving anything. None of them
changes the pattern or is an undo step, and every piece still prints.

| Command | What it does |
| --- | --- |
| Hide Piece | Takes the selected pieces off the canvas, with the lines and points only they use. Lines another piece shares, and construction lines, stay. The status bar says how many pieces are hidden |
| Show All Pieces | Brings every hidden piece back |
| Isolate Piece | Works on the selected piece alone: everything it doesn't use is shown faintly and can't be clicked or snapped to. Choose it again, or press ++escape++ with nothing selected, to see everything |
| Bring to Front, Send to Back | Draws the selected pieces over or under the others |

In the web app these are in the *Pieces* box in the Properties tab. It shows
while a piece is selected or pieces are out of sight, and is marked while
pieces are hidden or one is isolated; its hint says how many or which.

Hidden pieces, an isolated piece and the drawing order are saved with the
pattern, so it opens as you left it. File → Export Draft and the
[Garment tab](garment.md) leave hidden pieces out, as the canvas does; the
publish app always lays out every piece.

## Seams

A seam says which edges are sewn together, so their lengths can be checked: a
side seam front to back, a shoulder with the back eased in, a sleeve cap to its
armhole. The app cannot tell which edges are sewn from the shapes alone, so
you make seams yourself, or accept the ones it suggests.

Choose the Seam tool (++e++) and click the edges of side A; then press ++tab++
and click the edges of side B. A piece's edges can be clicked in any order. A
side may run over several pieces, such as a sleeve cap sewn to a front and a back
armhole; click those in order along the seam. It may skip a dart. On an edge two pieces share, the side of the edge you click
picks the piece, and clicking an edge again takes it off. The status bar shows each side's length and the difference as
you go; ++enter++ makes the seam, and ++escape++ drops it. An edge that is a
piece's fold cannot be in a seam.

**Tools → Suggest Seams…** lists likely pairs, none ticked: edges two pieces
share first, then edges of different pieces within 1 mm of the same length.
Tick the ones that are sewn; accepting them is one undo step. In the web app,
Suggest Seams is the last button in the list down the left.

Seams are not drawn on the canvas: select one in the Objects tab, under Pieces.
Its properties show:

| Row | Meaning |
| --- | --- |
| Side A, Side B | The edges of each side, with the pieces they are on |
| Ease | How much longer side B should be than side A, as a formula: `10mm` for an eased back shoulder, `@waist * 0.5` for gathers. 0 for edges that match |
| Tolerance | How far the difference may be from the ease before it is a problem; 1 mm unless you change it |
| Lengths, Difference | Each side's length on the seam line, and how far apart they are |
| Flip | Turns side B round, so its other end meets side A's start |

Sewn edges usually run opposite ways round their pieces, so side B is paired
from its far end. When that pairs the wrong ends, press Flip.

An edge sewn to its own mirror image, such as the centre back of a piece cut as a
mirrored pair or a side of one cut on the fold, is paired the right way when you
make the seam. If the piece is mirrored or put on the fold later, the Problems
tab says to flip the seam.

A seam between a dart's two legs, one leg as side A and the other as side B,
checks that the legs match, and lets [the Garment tab](garment.md) close the
dart. Such a dart can then have a cap on its seam allowance, chosen under
**Cap on** in the piece's properties (see
[The dart's cap](features.md#the-darts-cap)); the
[Dart feature](features.md#dart) adds all of it in one step.

A seam whose difference is outside its tolerance is a problem: the status bar
counts it, the Objects tab's Problems filter lists it, and `opensloper-cli
check` reports both lengths. The seam itself stays valid, so nothing else
stops working. Edges in no seam are never reported, since a hem or an opening
looks just like a forgotten seam.

Splitting an edge a seam uses gives the seam both parts, so its lengths do not
change. Deleting a piece a seam uses [asks first](index.md#deleting-what-is-in-use),
as the seam goes with it. A seam is one object with both its sides, so it is
deleted once, and its pieces stay.
