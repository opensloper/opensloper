# Multi-size output

Part of the [OpenSloper design](../opensloper-design-document.md). Built (issue #625).

A pattern is seen and printed at every size of its size table together:

- In the **Design apps**, all sizes are drawn behind the selected one, to check how the pattern grades.
- In the **Publish apps**, each piece prints as a **nest**: its sizes drawn over each other, so the sewer cuts along theirs.

The sizes come from the formulas and the size table, as now. There is no grading by increments.

- [Decisions](#decisions)
- [Evaluating every size](#evaluating-every-size)
- [How the sizes line up](#how-the-sizes-line-up)
- [All Sizes in the Design apps](#all-sizes-in-the-design-apps)
- [Nests in a layout](#nests-in-a-layout)
- [What a nest draws](#what-a-nest-draws)
- [Telling the sizes apart](#telling-the-sizes-apart)
- [Exports](#exports)
- [Material needed](#material-needed)
- [In the apps, the API and the command line](#in-the-apps-the-api-and-the-command-line)
- [Testing](#testing)
- [To try](#to-try)
- [Steps](#steps)

## Decisions

| Question | Decision |
| --- | --- |
| How do the sizes line up? | As drafted. A piece may name one point that all sizes share. Fold pieces always share their fold line |
| Which lines repeat? | Cutting lines, notches, darts and other markings, buttonholes and holes. The grainline, text and notes come from one size |
| Are seam lines drawn? | Not in a nest, unless the layout asks for them |
| How do size styles fit output profiles? | The profile says what prints, and a marking's colour and width. The size gives the dashes |
| What does piece text say? | The size field lists the nest's sizes |
| How is it saved? | A list of sizes on the layout's source, beside its one size |
| What does Material needed show? | An amount for each size |

**Rejected:** a source for each size, with a link between them. Every move, turn and flip would have to be kept the same in all of them, and a pattern with eight sizes would fill the Patterns tab.

## Evaluating every size

The core unit `Sloper.Core.SizedPatterns` holds a copy of a pattern for each size asked for, each with its own measurement set at that size, evaluated. It never changes the pattern it was made from. `AlignSizedPiece` in the same unit says how far to move each size.

`TGradeCheck` uses it for the formula suggestions.

- A size that cannot be loaded, or is not in the table, gives a reason for that size. The others still work.
- The copies take the pattern's test size (`MeasurementScale`), as the grade check's do.
- The owner makes the copies again when the pattern or its measurements change.

## How the sizes line up

Each size is moved, never turned or scaled. So one size cut from a nest is the same shape as that size printed alone.

1. **As drafted**, to start with: every size stays at its own coordinates. A block drafted from a fixed first point nests well like this.
2. **At a shared point**, when the piece names one (`alignPoint`, a point's ID). Each size is moved so that point falls where it is at the main size.
3. **On the fold**, for a piece on a fold. Each size is moved square to the fold line until the fold lines coincide. A shared point then moves it only along the fold.

- The point belongs to the piece, in the pattern file, as it is part of how the pattern grades. The Design apps' view and every layout then agree.
- It is a row in the piece's properties, **Align sizes at**, with **As drafted** first. The API has `set_align_point`. It may be any point of the pattern, not only a corner of the piece.
- It counts as a use of the point, so deleting, merging and copying treat it as they do the piece's other points.
- The piece reads the point, as it does its grainline's. Where the point fails at a size, the piece fails at that size, which is a problem already.
- Where a fold line lies in another direction at some size, moving cannot bring the two together. That is a problem for the nest, as half the piece would be wrong.

## All Sizes in the Design apps

**View → All Sizes** draws the pattern at every size of the table, behind the selected size.

- **What is drawn:** each piece's cutting line and seam line. Outline edges in no piece are drawn too, so a draft can be checked before its pieces are made.
- **Looks:** thin lines, in colours that run from the first size to the last. A small key in the canvas's corner names them. The selected size keeps its usual look.
- **Only to look at.** The other sizes cannot be hovered, selected or snapped to. Zoom to Fit takes them in. Export Draft SVG leaves them out.
- **Off** without a size table of two or more sizes. The command is then disabled.
- **While dragging,** the other sizes stay as they were. They are worked out again a fifth of a second after the last change: five sizes of the T-shirt take a few tenths of a second, too slow for each movement of the pointer, of the test slider or of a nudge. Switching the command on and Zoom to Fit do not wait.
- **Problems:** while it is on, the Problems tab also lists each piece that fails at another size, with the size's name. Selecting the problem selects the piece. A piece that waits for something else gives that object's reason. A fold that runs another way at some size is listed too, as the sizes then do not line up.
- **With the piece:** hiding or isolating a piece does the same to its other sizes. A piece that fails at the selected size has nothing to line up with, so its other sizes are drawn as drafted.
- The choice is kept as the other View choices are: in the desktop's settings (`showAllSizes`), and for the session on the web.

The outlines come from `TAllSizes` in `Sloper.Editor.AllSizes`, so both editors draw the same. The web gets them from `editor_all_sizes`, asked for only when the pattern, its measurements, the pieces shown or the choice changes. The engine keeps the sizes until the pattern or its measurements change, so hiding a piece works nothing out again. On the web it is a button that stays pressed, and the scene's `otherSizes` says when it is enabled.

## Nests in a layout

A source in a layout (`.slayout`) has an optional list, `sizes`, beside `size`:

```json
{ "id": 1, "pattern": "t-shirt.sloper", "size": "12", "sizes": ["8", "10", "12", "14", "16"] }
```

- **`sizes`** is what the nest draws, in the table's order whatever order the file has. With fewer than two it is left out, and the source is a single size as now.
- **`size`** is the **main size**: the one the grainline, text and notes come from, and the one the others line up with. It must be in the list. When it is taken out of the list, or the file leaves it out, the middle size is the main one: the lower of two. Choosing a main size that is not in the list adds it.
- All the sources of a layout together have at most 200 sizes. More is refused, in a file and as an edit.
- Choosing another measurement file clears `sizes`, as it clears `size`.
- The layout's file version stays 1. A layout without `sizes` is written exactly as before.
- Drape files share the source's code, but not this member. A drape is one size.

**One placement is one nest.** It is placed, turned and flipped as one.

- A placement's position is the top left of the box round every size's cutting line. For a single size that is today's rule.
- So adding or removing a size can move the pieces within a nest's box. The placement's numbers stay.
- Overlaps, pieces off the sheet, notes over pieces and Pack Pieces use the nest's outline: the union of its sizes' cutting lines. When they do not touch, it is their convex hull.
- The number of copies, and which are mirrored, is the same for every size.

**Problems.** A nest blocks export when:

- a size is not in the table, or has no value for a measurement the pattern needs
- a piece fails at one of its sizes
- its fold lines cannot be brought together
- the output is for cutting as it lies: a material sheet, or a machine export. A cutter needs one size

Each names the piece and the size, except the last, which is about the whole pattern.

**In the code.** `TPatternSource` holds the sizes and, in `OtherSizes`, the pattern at each size but the main one, read again with the source. `Sloper.Output.PieceOutline` lines the cutting lines up and makes the outline round them. A placed piece has both (`Sizes`, `Outline`), and each of its sizes has its own seam line, notches and marking lines. `Sloper.Core.SizeStyles` has the colours and dashes, and `Sloper.Output.NestStyle` the key and where the names go.

## What a nest draws

| Line or mark | Sizes |
| --- | --- |
| Cutting line | Every |
| Notches | Every |
| Darts and other marking lines | Every |
| Point markers, buttonholes, holes and stitch holes | Every |
| Seam line | None, or every size with **Seam lines in nests** |
| Fold bracket | Main |
| Grainline | Main |
| Piece label, notes, callouts and stamps | Main |

- The output profile still decides what prints at all. A profile without marking lines leaves them out at every size.
- With an allowance of `none`, the cutting line is the seam line at every size, as now.
- **Seam lines in nests** is in the Output tab (`output.nestSeamLines`), off to start with. With five sizes, seam lines double the lines along every edge.
- The size field gives all the sizes: `8, 10, 12, 14, 16`. Three or more that follow each other in the table are shortened to `8–16`.

## Telling the sizes apart

A nest has to be readable from a black and white printer. So three things say which size a line is:

1. **Dashes.** There are eight patterns, in a fixed order, the first size solid. The ninth size starts again from the first.
2. **Its name**, written small along the cutting line on the outside, several times round the piece. Names are placed clear of each other where there is room. This tells two sizes with the same dashes apart. A projector sheet has larger names.
3. **Colour**, for a screen or a colour printer. It is never the only difference.

Repeated markings follow the role and the size together:

- The role, or the profile's style for it, gives the colour and width.
- The size gives the dashes.
- Notches and point markers are too short for dashes. They are solid, in the size's colour, and start on their own size's line.

**The fold edge** is the same line at every size, so it is drawn once, solid, as long as the longest.

**A key** shows each size's name beside its line, whenever the layout has a nest. It prints on the cover of tiled output, and above a single sheet, in the same header as the test square. SVG has no header, so there it goes below the pieces, where it moves none of them.

- It lists the sizes the layout's nests use, in the order of their size table.
- A size's dashes and colour go by its place in the key. So size 12 looks the same on every piece of a layout.
- Nests from different size tables share the key. A name that both tables have is listed once, and the second table's other sizes follow the first's.
- On the cover it goes beside the test square. Where the title block is in the way, it goes to the first clear place beside or below it.
- On a roll or material too narrow for it beside the title block, it has a row of its own above the pieces, and the header is longer by it (`SheetHeaderHeight`). The header also grows for a title block longer than the test square.
- A long key's rows draw closer together, so that it stays on an A4 cover. Past 29 sizes it takes a second column, which A4 has no room for.

## Exports

| Export | A nest |
| --- | --- |
| PDF | Yes, with a layer per size |
| SVG | Yes, with a group per size inside each copy's group |
| Projector PDF | Yes, with the same layers |
| DXF-AAMA | Each size is written as its own blocks, as sizes are now, named with the size |
| Machine SVG and DXF | Refused, with a message to choose one size |
| Print… | As the PDF |

**PDF layers** are optional content groups, one per size, named `Size 12`, all on to start with. A viewer that shows layers can turn the others off before printing.

- What belongs to no one size is in no layer: the grainline, text, page marks, test square and key. It always shows.
- They need PDF 1.5. A layout without a nest is still written as PDF 1.4, byte for byte as before.
- Not every viewer has layers. Browsers and phones often show them all, so the dashes and names have to be enough without them.

Empty pages are worked out from every size. A sewer who turns sizes off may print a page with nothing on it.

## Material needed

A nest's own area means nothing to someone buying fabric. So the amount is worked out for each size, as if the layout held only that size.

- The Materials tab has a row for each size under each material, such as `Main, size 12`.
- `{materialneeded}` gives a line for each size. In the information block they go under a line with the field's name.
- `opensloper-cli materials` lists them, and its JSON has the size with each amount.
- In a layout with several patterns, the amount for a size takes that size from every nest that has it, and all of the patterns with a single size. A nest without that size is left out, with a note.

## In the apps, the API and the command line

- **Patterns tab.** The source's size box stays. Beside it, **Sizes…** opens a list of the table's sizes to tick, with All and None. The size box then chooses the main size from those ticked. Ticking one size, or none, is a single size again. Each change is one undo step.
- **Preview.** A nest shows every size, in the colours and dashes it prints with. The dashes keep their length on the screen at any zoom. The selected piece is drawn in the selection colour, and its dashes still tell the sizes apart.
- **Output tab.** **Seam lines in nests**, which applies when the layout has a nest.
- **API.** `publish_set_sizes` sets the list, empty for a single size. `publish_patterns` gives it back as `nest`. `publish_materials` has a `patternSize` with each amount, and `publish_set_output` takes `nestSeamLines`. `editor_all_sizes` is above.
- **Command line.** `opensloper-cli layout PATTERN --sizes=all`, or `--sizes=8,10,12`, makes a layout with a nest. `--size` is then the main size, and must be one of them; the middle one when left out. `export` and `pack` need no new option, as the layout holds the sizes.

## Testing

- **One size from a nest is that size alone.** For each size of the T-shirt, its cutting line in the nest, moved back, is the cutting line of a layout with only that size.
- **Nothing changes for one size.** PDF, SVG and DXF of the layouts tested now are the same bytes as before.
- Lining up: as drafted, at a point, on a fold, and on a fold with a point. Each also flipped and turned.
- A size that fails, one not in the table, and a fold in another direction, each with its problem.
- The nest's outline when its sizes do not touch.
- The PDF's layers opened in another program, as the PDF tests do for its pages.
- The web engine gives the same outlines as the desktop (`compare.py`).
- How long All Sizes takes with the largest example and the whole example size table, on the desktop and the web.

## To try

- **Notches** of neighbouring sizes still need looking at on paper: they may be too close together to read.

The line styles stay as they are. Choosing them in Preferences is in [Open items](open-items.md).

## Steps

One pull request each:

1. This design (built).
2. `Sloper.Core.SizedPatterns`, taken from `TGradeCheck`, and lining the sizes up, with `alignPoint` in the pattern file and the piece's properties (built).
3. All Sizes in the desktop Design app (built).
4. All Sizes in the web Design app (built).
5. Nests in the layout: `sizes` in the file, bounds, placing, packing and problems (built).
6. Nests in PDF and SVG, with the styles, names, key and layers, and DXF-AAMA's blocks (built).
7. The Patterns and Materials tabs in the desktop Publish app, the command line and the API (built).
8. The same in the web Publish app (built).
9. The user guide, with the T-shirt as a nested layout (built).
