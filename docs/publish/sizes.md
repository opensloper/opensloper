---
description: "Print a multi-size sewing pattern: every size of a size table drawn over each other, each with its own line, so you cut along yours."
---

# Several sizes on one sheet

A pattern drafted with a [size table](../measure/size-tables.md) can print
several of its sizes at once, as bought patterns do. The sizes of each piece
are drawn over each other, as one **nest**, and you cut along the line of yours.

![The underarm corner of the T-shirt's front in sizes 8 to 16, each with its own dashes and colour, and its name along the line](images/nest.png){ width="760" }

## Choose the sizes

1. Open the layout, or start one for the pattern.
2. On the **Patterns** tab, select the pattern. Its measurements must be a
   size table.
3. Click **Sizes…**, and tick two sizes or more. **All** ticks every size.
4. Choose the main size in the **Size** box.
5. On the **Pieces** tab, click **Pack pieces**. A nest takes more room than one
   size, so pieces that fitted before may now overlap.

To go back to one size, tick only that one. Each change is one step to undo.

A nest moves, turns and flips as one piece.

## What prints

| Line or mark | Sizes |
| --- | --- |
| Cutting lines | Every size |
| Notches, darts, other marking lines, buttonholes and holes | Every size |
| Seam lines | None, or every size with **Seam lines in nests** on the Output tab |
| Grainline, fold mark, label and notes | The main size |

The output profile still chooses which of these print at all.

## Find your size

Three things tell the sizes apart:

- **Dashes.** The first size is a solid line, and each of the next has its own
  dashes. With more than eight sizes the dashes start again, so check the name too.
- **Names**, printed small along the outside of each cutting line.
- **Colour**, which you do not need: a black and white printer is enough.

A key shows each size's line. It is on the cover of tiled pages, and at the top
of a single sheet. Mark your size with a highlighter before you cut.

!!! tip "Print only your size"

    The PDF has a layer for each size. Open it in a viewer that shows layers,
    such as Acrobat Reader or Firefox, and turn the other sizes off before you
    print. Viewers in phones often have no layers, and print them all.

## Line up the sizes

The sizes lie as they are drafted, and a piece on a fold lines up along its
fold. To make a piece's sizes meet at a point, such as the shoulder, choose it
in the design app under
[**Align sizes at**](../design/pieces.md#lining-up-the-sizes).

To check how a pattern grades before you print it, see
[every size](../measure/in-design.md#see-every-size) in the design app.

## Material for each size

The Materials tab has a row for each size, such as "Jersey, size 12": how much to
buy to make that one size. The `{materialneeded}` field prints a line for each.
See [Material needed](printing.md#material-needed).

## When it does not print

A nest must be whole at every size. The Problems tab says which piece and size
is wrong when:

- a size has no value for a measurement the pattern needs
- a piece fails at one of its sizes
- a piece's fold runs another way at some size

A **Material sheet** and the exports for cutting machines need one size, as the
machine would cut every line.

## Other files

- **Export SVG…** has a group for each size.
- **Export DXF…** writes each size of a piece as its own block, for the cutting
  system to lay out.

## Try it with the T-shirt

The publish app's **Examples** tab has **T-shirt, sizes 8 to 16**: the
[T-shirt](../getting-started/examples.md#the-t-shirt) in five sizes, packed on
15 pages of A4 and a cover.

1. Double-click it, and choose a folder for its files. In the browser it is in
   the **Files** tab, and opens at once.
2. Look along the sides, where the sizes are furthest apart, and at the
   shoulder, where they come close together.
3. Open the **Materials** tab to see what each size takes.
4. On the **Patterns** tab, click **Sizes…** and untick the sizes you do not
   want, then pack the pieces again.

## From the command line

```
opensloper-cli layout t-shirt.sloper --sizes=8,10,12 --size=10
opensloper-cli pack t-shirt.slayout
opensloper-cli export t-shirt.slayout -o t-shirt.pdf
opensloper-cli materials t-shirt.slayout
```

- `--sizes=all` takes every size of the table.
- `--size` is the main size. Left out, it is the middle one.

`layout` starts the layout file afresh, so give `-o` another name to keep one
you have. See [Command line](../reference/cli.md).
