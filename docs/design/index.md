---
description: "The OpenSloper design window, where sewing patterns are drafted from points and edges placed by formulas."
---

# The design window

**opensloper-design** is where patterns are drafted. A pattern is built from
points and edges placed by formulas, then closed outlines become pieces.

## Parts of the window

- **Canvas**, in the middle: the pattern, on a grid in the pattern's unit, with
  rulers along the top and left (View → Rulers, Ctrl+R).
- **Tools**, down the left of the canvas: Select, Point, Line, Curve, Circle,
  Rectangle, Piece, Notch, Seam, Text and Callout, then commands such as Arc,
  Split Edge and Round Corner. The Tools menu lists them all.
- **Side panel**, on the right (View → Side Panel), with tabs, one open at a
  time: click a tab's icon, in the column down the panel's left, to open it;
  pointing at an icon names its tab. Click the open tab's icon to fold the
  panel down to its icons, giving the canvas the room, and any icon to open
  it again. With an icon focused, ++enter++ or ++space++ opens it and the
  arrow keys move to the next one. [Icons](../reference/icons.md#side-panel-tabs)
  shows each tab's icon:

    | Tab | What it shows |
    | --- | --- |
    | Files | The [example patterns](../getting-started/examples.md), to open as new patterns, and your files [in cloud storage](../getting-started/cloud.md) |
    | Properties | The selected object: its name, formulas and settings |
    | Objects | Every object, with its operation, value and state, searchable |
    | Garment | The pieces as sewn, darts closed and shaded, see [The Garment tab](garment.md) |
    | Variables | The pattern's `#` variables |
    | Measurements | The measurement file's values, with a slider to try a size up or down |
    | Lines | Which kinds of line are shown |
    | Materials | The materials pieces are cut from |
    | Features | Sewing details to add in one step, such as a zip, see [The Features tab](features.md) |
    | Claude | Ask Claude to change the pattern, see [Asking Claude](claude.md) |
    | Problems | Every problem in full; click one to show what it is about, see [When something goes wrong](formulas.md#when-something-goes-wrong) |

- **Status bar**, along the bottom: where the pointer is, what a click will
  make, and whether the pattern has problems.

## Tools and keys

| Tool | Key | Click to |
| --- | --- | --- |
| Select | ++s++ | Select points, edges and pieces; drag to move points |
| Zoom | ++z++ | Zoom in a step; ++shift++ and click zooms out, and dragging a box zooms to it |
| Point | ++p++ | Add a point |
| Line | ++l++ | Draw a straight edge between two points |
| Curve | ++c++ | Draw a curved edge between two points |
| Circle | ++o++ | Draw a circle from its centre and a point on it |
| Rectangle | ++r++ | Draw a rectangle from one corner to the opposite one |
| Piece | ++k++ | Make a piece from the closed outline around the click |
| Notch | ++t++ | Add a notch on a piece's edge, or remove one |
| Seam | ++e++ | Pick the edges of two pieces that are sewn together ([Seams](pieces.md#seams)) |
| Text | ++x++ | Add a note ([Notes and callouts](notes.md)) |
| Callout | ++a++ | Add a note with a line to what it is about |

++escape++ stops what a tool is doing, and pressed again returns to Select.

## Moving around

| To | Do |
| --- | --- |
| Zoom | ++ctrl+plus++ (or ++ctrl+equal++) and ++ctrl+minus++, or ++ctrl++ and the mouse wheel |
| Zoom to an area | The Zoom tool (++z++): drag a box around it |
| Pan | Drag with the middle button, or hold ++space++ and drag |
| Scroll | The mouse wheel; ++shift++ and the wheel scrolls sideways |
| See the whole pattern | ++ctrl+0++ (View → Fit Pattern) |
| See it at true size | ++ctrl+1++ (View → True Size) |

On a Mac, ++cmd++ takes the place of ++ctrl++. Every key is listed in
[Keyboard shortcuts](../reference/shortcuts.md).

## Selecting and editing

Click a point, edge or piece to select it; ++shift++ and click adds to the
selection. Drag on empty canvas to select everything inside a box. The
Properties tab shows the selected object, and a change there is made when you
press ++enter++ or leave the field.

## Copy and paste

Edit → Copy, Cut and Paste copy how objects are made, not where they are, so a
pasted object is placed by formulas like its original. Points, repeats and
edges are copied; anything else selected is left out, and the status bar says
so. Pasting is one undo step, and the copies are selected.

- **In the same pattern**, only the selected objects are added, and they use
  the same points and measurements as the originals. The main use is a second
  line on the same points, ready to be made a stitch or fold line. The copy is
  then independent; for a line that must keep following its source, use an
  [offset edge](shaping.md#offset-edges).
- **Into another pattern**, the copy brings everything it depends on, so a
  collar can be taken from one pattern into another. Variables come with the
  formulas that use them: one with the same name and formula is shared, and a
  different one is added as a copy, such as `ease2`. Measurements are matched
  by key.

Copies take the next free name when theirs is taken (`A` becomes `A2`), and the
status bar lists the renames. Patterns in different units cannot be pasted
into each other. While a text field has the focus, Cut, Copy and Paste work on
its text instead.

## Editing in the lists

The Variables and Measurements tabs are edited in their lists. Click a cell and
type, or press ++f2++ or ++enter++, to change it; ++enter++ or leaving the cell
makes the change, and ++escape++ puts the old text back. A value that cannot be
used keeps its text, with the cell in red and the reason in the status bar,
until you fix it or press ++escape++ on it. Formula cells offer names as you
type, as in the Properties tab. ++delete++ removes the row only when no cell is
open.

The Materials tab is a list to read: its Edit… button, a double-click on a
row, or Edit → Materials… opens the Materials window, where materials are
added, renamed, recoloured and deleted.

Every change is one step in Edit → Undo (++ctrl+z++) and Edit → Redo
(++ctrl+shift+z++). ++delete++ removes the selection, asking first when
[something else uses it](#deleting-what-is-in-use).

Labels follow View → Labels: Contextual shows the names of what you are working
with, and of the points and edges the formula suggestions in view name, All
shows every name, and None hides them. Hold ++n++ to see every name
for a moment.

View → All Sizes draws the pattern at every size of its size table behind the
one you work on (see [See every size](../measure/in-design.md#see-every-size)).

View → Fit Map colours the pieces by how they fitted when the pattern's own
drape was last draped in Blender: Stretch or Ease (see
[The fit on the pattern](../drape/blender.md#the-fit-on-the-pattern)).

## Deleting what is in use

When other objects use what you delete, a box asks what to do with them. It
lists what each choice deletes and keeps.

| Choice | What happens |
| --- | --- |
| Delete All | Everything that uses it is deleted too. Notes stay, made free. A piece stays unless its outline loses an edge |
| Detach | What uses it stays where it is, and what cannot do without it is deleted |
| Cancel | Nothing |

Detach changes each user as it needs:

- A point offset from a deleted point is offset from the point before that
  one, so a chain of lines still hangs together.
- Any other point becomes a free point.
- A formula keeps the value it read, as a number.
- A note becomes free.
- A piece loses the notches, markings and grainline that used it.
- A curve path that loses a point between its ends runs on without it.
- A line, curve or arc that loses an end or its centre is deleted. So are
  split parts, offsets, repeats and transforms that lose what they follow.

Detach is refused for an edge of a piece's outline, and for a piece that a
seam uses. Delete All removes that piece and its seams, but keeps the piece's
other lines. Both are refused while something locked uses it.

The Variables tab's Delete asks the same. Cut does not ask: it is refused while
something else uses the selection.

Each choice is one step to undo.
