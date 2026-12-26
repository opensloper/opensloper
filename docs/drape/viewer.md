---
description: "Look at how a garment fits in the browser, from a fit view the drape app exports, with no Blender."
---

# The web drape viewer

The drape viewer shows how a draped garment fits, in the browser, at
[opensloper.com/drape/](https://www.opensloper.com/drape/). It needs no
Blender and nothing to install. Use it to share a fit with someone who does
not have the desktop apps.

!!! note "Experimental"
    The viewer is new, like draping itself. The fit view file and the fit's
    numbers may still change. See
    [issue #451](https://github.com/opensloper/opensloper/issues/451).

## Opening a fit view

The viewer opens a **fit view**, a file ending `.fitview.json`. The drape
app writes one with File → Export Fit View… once a drape has been draped in
Blender (see [Sharing the fit](blender.md#sharing-the-fit)). For a drape in
cloud storage, **Save fit view…** in its Files tab saves one there.

- **Open…** takes a fit view from your computer, or drop one anywhere on the page.
- On a site with cloud storage, the **Files** tab opens a fit view kept there.
  A link with `?open=` and the fit view's path opens it straight away.
- The **Files** tab's example is the skirt block tutorial's drape. It is also here to
  download: [skirt-block.fitview.json](../examples/skirt-block/skirt-block.fitview.json).
- The file is read in the browser. Nothing is uploaded.
- The viewer only shows a fit view. It cannot change or save one.
- A fit view holds no pattern, formulas or measurements. It may hold the
  body, if it was exported with one.

## The 3D view

The view shows the draped pieces on the body.

- **Drag** to turn the view round the body.
- **Drag with the middle button** to move it.
- **The wheel** zooms.
- **Fit Body**, **Zoom In** and **Zoom Out** are on the toolbar.
- **Front**, **Back**, **Left Side**, **Right Side**, **Top** and
  **Three-Quarter** turn the view to look from there, as in the drape app.
- **Body** shows or hides the body. It is there only when the file has one.

## Colours

**Colour by** chooses what the pieces' colours show. A legend in the corner
says what the colours mean.

| Colour by | What it shows |
| --- | --- |
| Stretch | White as drafted, red where the fabric stretches (+20% or more), blue where it bunches (−10% or more) |
| Ease | The room off the body: red on or inside it, yellow at 10 mm, green from 30 mm |
| Material | Each piece in its material's colour |

These are the colours of the design app's View → Fit Map, and of the fit in
Blender. Ease is there only when the drape had a body.

## Pieces

The list at the side gives each piece's colour and what the drape app's Fit
tab says about it: its stretch, its ease, and the seam or edge each is near.

Click a piece to choose it:

- The other pieces are dimmed in the 3D view.
- Its **flat map** shows under the list: the piece as drafted, in the same
  colours. It shows where on the pattern the fit is tight or loose.

Click it again to clear it.

## Offline

Once it has loaded, the viewer can be installed from the browser and works
offline, with its example.
