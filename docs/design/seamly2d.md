---
description: "Open Seamly2D and Valentina sewing patterns (.sm2d, .val) in OpenSloper: what is imported, and what to check afterwards."
---

# Importing Seamly2D patterns

The desktop design app opens patterns made in Seamly2D, and older ones from
Valentina. The result is an OpenSloper pattern that still follows the
measurements: its points and lines keep their formulas.

| File | Program |
| --- | --- |
| `.sm2d` | Seamly2D |
| `.val` | Seamly2D or Valentina, up to Valentina's format 0.6.0. A later one is refused |

Your Seamly2D files are only read, never changed.

!!! note "In the web app"

    The web Design app does not import these files. Import the pattern in the
    desktop app and save it, then open the saved pattern in the web app.

## Import a pattern

1. Put the pattern and its measurement file in one folder, if you can.
2. Choose **File → Import Seamly2D Pattern…** and choose the pattern.
3. If the app asks for the measurement file, choose it. It asks when the file
   the pattern names is not in the pattern's folder.
4. Read the [report](#the-report), then close it.
5. Save the pattern. It is new, so the app asks where.

The measurement file can be one of Seamly2D's or Valentina's (`.smis`, `.smms`,
`.vit`, `.vst`) or one of ours (`.slm`). One of theirs is converted, and the
first save puts the converted file beside the pattern. If that folder already has
a measurement file of the same name with other values, the app asks whether to
use that one or to save yours under a new name.

It is best to give the measurements during the import. Some tools can cross a
line in two places, and the app needs the measurements to choose the same
crossing as Seamly2D. Without them it takes the first or the nearest, and lists
it to check.

## What is imported

| In Seamly2D | In OpenSloper |
| --- | --- |
| Points, lines, curves and arcs | The same, placed by formulas |
| Increments | [Variables](formulas.md#variables) |
| Several draft blocks | One drawing, each block in its place |
| Pieces | [Pieces](pieces.md), with their seam allowance, notches, grainline, internal paths, cut count and material |

Some things look different:

- **Lines drawn with a point** become construction lines.
- **Extra points** named `Help1`, `Help2` and so on are the import's own. A few
  tools need them.
- **Names** have only letters from A to Z, digits and underscores. `Ш` becomes
  `Sh`, and `A'` becomes `A_`. A name used twice gets a number. The formulas
  are changed to match.
- **Measurements** take our names where there is one, so `waist_circ` becomes
  `@waist_circumference`.

These are left out:

- line colours, widths and styles
- piece labels and letters, and the layout
- pieces made by uniting two others. The pieces they came from are imported, if
  the file still has them
- a seam allowance that follows its own path
- a move that turns without a centre chosen

Anything built on something left out is left out too.

## The report

| Heading | What to do |
| --- | --- |
| Left out | Draw it again, if you need it. Each line says why |
| In error | Select the object and mend its formula. The **Problems** tab lists these too, see [When something goes wrong](formulas.md#when-something-goes-wrong) |
| To check | Compare these with Seamly2D. They were imported, but may differ |
| Measurements missing | Add them to the measurement file |
| Changed in the measurements | What changed when the measurement file was converted |
| Names changed | Nothing. It helps you find things by their old names |

The report is not kept. To see it again, import the pattern again.

## Check the pattern

Compare the drawing with Seamly2D's before you cut fabric, with the same
measurements in both.

- Check the length of seams that are sewn together.
- Choose the fold edge of each piece cut on a fold. The report names them. See
  [Cut and fold](pieces.md#cut-and-fold).
- Try another size or person, to see that the pattern still follows.

## From the command line

`opensloper-cli import skirt.sm2d` makes `skirt.sloper` beside it and prints
the same report. See [Command line](../reference/cli.md).
