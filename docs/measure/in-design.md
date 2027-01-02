---
description: "See and change a pattern's measurements from the design app's Measurements tab, without leaving the pattern."
---

# Measurements in the design app

A pattern names the measurement file it was last drafted with. The design app
shows that file in the **Measurements** tab of the side panel, and lets you
make small changes to it without leaving the pattern.

## Choose a file

File → Measurements has:

| Command | What it does |
| --- | --- |
| New Set… | Make a new, empty measurement file for the pattern |
| Open Set… (++ctrl+m++) | Draft the pattern with another file |
| Edit in Measurements App… | Open the file in the measurements app, checked against the pattern |

In the web app these are in the *Measurements…* box on the toolbar. Edit in
Measurements App… opens the Measurements app in a new tab; when you save the
set there, the Design tab uses it again. New Set… asks where to save the
file where the browser can, else keeps it until the Measurements tab's Save
downloads it.

A pattern does not need a measurement file at all. Plain numbers and `#`
variables are enough to draft with, and only formulas that use an `@` key show
an error until there is a file with that key.

## The Measurements tab

The tab shows the file's name, the **Size** box for a size table, and a row for
each measurement. Values and descriptions can be edited in place, as in the
other lists: ++enter++ keeps a change and ++escape++ puts the old text back.

- **Missing**: keys the pattern uses that the file does not have are listed
  with Missing as their value. Type a value in the row to add the key.
- **Add**: adds a new key, ready to name.
- **Save** writes your edits to the file, all at once. Rows you have changed
  are bold and marked `*` until then, and the pattern keeps drawing with the
  values in the file.
- **Revert** drops your edits.

Opening another file or pattern, or closing the app, with edits not yet saved
asks whether to save them. These changes are not part of the pattern's undo,
since the file belongs to every pattern that uses it.

Everything else, such as sizes, reordering, imports and the catalogue, is done
in the measurements app.

## Try other sizes

**Test size** makes every measurement a little larger or smaller, 1% a step,
so you can see how the pattern grows and shrinks before you trust it with
other people's measurements. Nothing is saved, and **Reset** goes back to the
file's values. It is paused while edits are waiting to be saved.

## See every size

With a [size table](size-tables.md) of two sizes or more, **View → All Sizes**
draws the pattern at every size, behind the one chosen in the **Size** box. In
the web app it is the All Sizes button on the toolbar.

- Each size has its own colour. The key in the corner of the canvas names them.
- The lines are only to look at. You work on the chosen size as usual.
- While you drag, the other sizes wait, and follow a moment after you let go.
- The Problems tab also lists each piece that fails at another size, with the
  size's name. Choose it to select the piece.

Look for lines that step evenly from size to size. Lines that cross or bunch
up show where a formula does not grade well.

The sizes lie as they are drafted. To line a piece's sizes up at a point, such
as the shoulder, choose it under **Align sizes at** in the piece's properties.
A piece on a fold always lines up along its fold. They line up the same way when
you [print several sizes on one sheet](../publish/sizes.md).
