---
description: "The four OpenSloper apps and their files: patterns, measurement files, layouts and drapes, and how they point to one another."
---

# The apps and their files

Each app works on its own kind of file, and the files point to one another:

```mermaid
flowchart LR
  M[Measurements<br>.slm] --> P[Pattern<br>.sloper]
  P --> L[Layout<br>.slayout]
  L --> O[PDF, SVG or DXF]
  P --> D[Drape<br>.sdrape]
```

| File | Made by | Holds |
| --- | --- | --- |
| Measurements `.slm` | opensloper-measurements | One person's measurements, or a size table with a value for each size |
| Pattern `.sloper` | opensloper-design | The formulas that place every point and line, and the pieces, seams, markings and notes |
| Layout `.slayout` | opensloper-publish | Where each piece goes on the pages or roll, for one or more patterns |
| Drape `.sdrape` | opensloper-drape | Where each piece goes round a body in 3D, for one or more patterns |

## Measurements

A measurement file holds values by key, such as `waist` or `hip`. Values are
always stored in millimetres; the measurements app shows them in the unit you
choose. A pattern names the measurement file it uses, and you can swap in
another person's file or another size to redraw the pattern for them.

## Patterns

A pattern stores only its definitions: the formula for each point and line, and
which edges make each piece. The positions are worked out again every time it
opens, so a pattern always fits the measurements it is given. Each pattern has
its own unit, mm, cm or inches, and the numbers in its formulas are in it.

The desktop design app also [imports Seamly2D patterns](../design/seamly2d.md).

## Layouts

A layout places the pieces of one or more patterns on printed pages, a plotter
roll or a cutting machine's bed. It reads the patterns when it opens, so a
change to a pattern shows in its layouts.

## Drapes

A drape places the pieces of one or more patterns round a body built
from a measurement set, for draping in Blender; see [The drape
window](../drape/index.md). Like a layout, it reads the patterns when it opens.

## Saving in the desktop apps

Files are saved on your computer. With a site that keeps files for you set in
Preferences, the **Cloud** tab opens and saves those too. See
[Files in cloud storage](cloud.md).

The apps back up unsaved work and offer it after a crash. They also keep
earlier versions of the files you save over. See [Backups](backups.md).

## Saving in the web app

In the web Design, Publish and Measurements apps the toolbar's **Open…**, **Save**
and **Save as…** use files on your computer. On a site that keeps files for you in the cloud, the
**Files** tab, first in the side panel, has its own **Open**, **Save** and
**Save as…** for those, with your folders there.

- The title shows where the file is kept: `shirt.sloper` is on your
  computer, and `shirt.sloper (…)`, with the site's name for its storage, is in
  the cloud.
- **Ctrl+S** (**Cmd+S** on a Mac) saves it there. A new pattern or an example is
  saved on your computer.
- A layout started for a pattern in the cloud is the exception: Ctrl+S asks for
  a name and saves it beside the pattern.
- Saving it to the other place keeps it there from then on. The file you had
  before stays as it was last saved.
- A pattern from the cloud saved on your computer still uses its measurement
  file in the cloud, until you choose **Save a copy…** in the status bar.
- A layout from the cloud saved on your computer leaves its patterns and
  measurement files in the cloud. Choose **Save copies…** in the status bar,
  then the layout's folder, to put them beside it. Browsers other than Chrome
  and Edge download them.
- Each save offers these copies again until you have made them.

The tab also has the [examples](examples.md), with or without the cloud, as it
does in the desktop apps. The web
[drape viewer](../drape/viewer.md) has the tab too, but only opens files.

## Inside the files

The files are JSON text, so scripts and other programs can read and write them.
[File formats](../reference/files.md) lists every member of each file, with a
JSON Schema to check a file against.
