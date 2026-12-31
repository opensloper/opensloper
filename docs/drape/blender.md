---
description: "Sew the placed pattern pieces round a body in Blender's cloth simulation and open the draped result."
---

# Drape in Blender

File → **Drape in Blender…** (the hanger on the toolbar) sews the placed
pieces round the body in [Blender](https://www.blender.org)'s cloth
simulation. It writes the files Blender needs beside the drape file (saving
a new drape first), then runs Blender in the background while a window shows
which frame it is at; **Cancel** stops it. When it is done, **Open in
Blender** opens the result, `skirt.blend`, to look round the garment. If
Blender stops with an error, the window shows its last lines.

Edit → Preferences → **Drape** sets which Blender to run (empty finds it on
the path, or where its installer puts it, and the tab says which it found),
the mesh spacing and how many frames to simulate. Without Blender the files
are still written, and the app says where.

From the command line, `opensloper-cli drape` writes the same files, beside
the drape file unless `-o` names the scene file, and `--run` runs Blender on
them:

```
opensloper-cli drape skirt.sdrape --run
```

| File | What it holds |
| --- | --- |
| `skirt.pieces.obj` | Each placed piece as a mesh of small, even triangles, made from its seam line (the seam allowance left out), opened out on a fold |
| `skirt.body.obj` | The body, when the drape has one |
| `skirt.blender.json` | Where each piece goes, its material and colour, its attached vertices, and which vertices each seam sews together |
| `skirt.blender.py` | The script that drapes them in Blender |
| `skirt.result.json` | Written by Blender once it has draped: where every point of the pieces ended up, for checking the fit |

`--spacing` sets how far apart the mesh's points are, 10 mm unless given:
smaller follows curves more closely but simulates more slowly. Both sides of
a seam get the same number of points, spread evenly, so any ease is spread
along the seam as easing would. Darts are left open, for the simulation to
sew shut.

Pieces that are not placed are left out, and a seam with a copy missing on
one side is left open; the command lists both as warnings, and the drape
window's Problems tab lists them as you place pieces. A copy is sewn to the
nearest copy of the piece across each seam, so a pair cut as a left and a
right is sewn left to left however you placed them; when one side has fewer
copies, the copy placed furthest from them is the one left open. Clicking the
problem selects it. The scene file is
described on the [File formats](../reference/files.md) page.

## Draping in Blender

The script is written for Blender 5.2, and may need changes for other
versions. The drape app and `--run` always run the program's own copy of the
script, with the scene file, so a changed `skirt.blender.py` beside it is
never run for you; it is there to run yourself. **Open in Blender** opens the
result with Blender's auto-run of Python scripts off, as the file needs none.
`--run` looks for Blender on the path, never in the current folder, and on Windows and macOS
where its installer puts it; `--blender` gives the program instead. To run
the script yourself:

```
blender --background --python skirt.blender.py
```

It joins each pattern's pieces into one cloth object, with an edge between
every pair of points a seam sews, and the body pushes the cloth away.
Attached edges are pinned: onto the body, or where they are placed. Frozen
pieces are pinned whole where they are placed, and a pattern frozen whole is
a solid object the others drape over (see
[Freeze a piece](placing.md#freeze-a-piece)). Each
piece drapes as its material's **Fabric** (see
[Material](../design/pieces.md#material)): heavier or stiffer for denim,
canvas or leather, softer for silk or jersey, cotton when none is set. A
pattern's pieces are one cloth in Blender, so their stiffness follows each
piece's fabric, and how much it is strengthened (see
[Strengthen a piece](placing.md#strengthen-a-piece)), but their weight is
the average of them all. For
the first 40 frames the seams close with no gravity, so the pieces do not
fall before they are sewn; then gravity comes on and the garment settles,
up to frame 120 (`--frames` changes this). Each piece keeps its own group
of vertices and its material's colour, and the texture coordinates are the
fabric's own size in metres, so a photo of the fabric can be laid on it at
its real scale. Open `skirt.blend` in Blender to look round the garment:
it opens at the last frame, and playing it back shows the pieces being
sewn.

Simulating takes a while: at the 10 mm spacing a bodice or a tote bag takes
about a minute and a half, a straight skirt two minutes and a full circle
skirt three and a half. A larger `--spacing` is quicker for a first look.

After `--` the script takes options of its own, such as
`--frames`, `--sewing-frames`, `--mass` (each vertex's, in kg, in place of the fabrics'),
`--quality`, `--no-simulate` (set up the scene without running it) and
`--result` (write `skirt.result.json`, as the drape app and `--run` always
do); `blender --background --python skirt.blender.py -- --help` lists them.

The result holds the scene file's `hash`, which changes whenever the pieces,
their placements, the seams or the body change, so a result is only ever
used with the files it was draped from.

## Draping again from the last result

After a small change, such as a little more ease or another size, the
garment does not need to be sewn up from the flat pieces again.
File → **Drape Again from Result** starts each piece where the last drape
left it, then drapes in Blender as **Drape in Blender…** does. From the
command line, `--from-result` does the same:

```
opensloper-cli drape skirt.sdrape --from-result --run
```

- Each point of the changed pieces starts on the draped cloth, where the
  same place of the fabric was. Where a piece has grown, the extra fabric
  carries on from its edge.
- The seams are sewn already, so it sews for only 10 frames before gravity
  comes on. `--sewing-frames` changes this.
- It needs the last drape's result, and the same pieces, copies and seams.
  When a piece or a seam has been added or taken away, or the result is from
  an earlier export, it says why. The drape app asks whether to drape from
  the placements instead; the command line just does.

## Checking the fit

After **Drape in Blender…** finishes, the drape app's **Fit** tab shows how
the garment fits, from the result Blender wrote. Click a piece there to
select it.

- It is read again when you open the drape, and whenever Blender writes a new
  result, even from the command line.
- After a change to the drape or its patterns, it says so in bold. Drape it in
  Blender again to see the fit now.

`--fit` prints the same from the command line:

```
opensloper-cli drape skirt.sdrape --fit
```

For each piece it gives:

- **Stretch over 95% of it**: no more than 95% of the piece's area is
  stretched more than this, in percent of its drafted size. A stray spot does
  not count here.
- **Stretch at most**: the most any part is stretched, and the seam or edge
  it is nearest, with how far from it.
- **Ease at least**: the smallest gap between the cloth and the body, in mm,
  and the seam or edge it is nearest. Below 0 the cloth sits inside the body:
  a sign the drape went wrong rather than a tight fit. A drape with no body
  has no ease.

```
The drape at frame 120 in Blender:
skirt Front 1
  Stretch: 1.8% over 95% of it, 6.4% at most, near seam Side (14.0 mm from it)
  Ease: 2.5 mm at least, near edge Waist (9.0 mm from it)
```

On its own, `--fit` reads the last export's result and writes nothing. It
works the export out again, at the scene file's spacing, and checks that it
is the same as the one Blender draped. After any change to the patterns,
the measurements or the drape, it says to drape again. With `--run` it
prints once Blender has finished. `--json` prints the same as JSON, for a
script, with stretch in percent and ease in mm.

## The fit on the pattern

In the design app, **View → Fit Map** lays the same colours over the pieces
as drafted, so you can see where to add or take out ease and change the
formula there. Choose **Stretch** or **Ease**; **Off** hides it. A legend in
the corner gives the scale.

- It reads the drape named after the pattern (`skirt.sdrape` beside
  `skirt.sloper`), the one File → Drape… opens, and the result Blender wrote
  for it.
- A piece cut twice shows the copy stretched more. The status bar names the
  copies shown.
- On a fold, the piece was draped opened out, and the map shows the half you
  drafted.
- It is read again whenever the pattern, its measurements, the drape or the
  result is saved. Once the pattern has changed since the drape, it says to
  drape again, and the map goes until you do.
- The map is of the saved pattern: unsaved changes are not draped.

## The fit in Blender

The script also stores the fit on the cloth, so you can see it in Blender.
Open `skirt.blend`, then in the viewport's header choose **Solid** shading
and, in its options, **Color: Attribute**.

- **`Stretch`** colours each small triangle:
  - white as drafted;
  - towards red as it stretches, fully red at 20%;
  - towards blue as it bunches up, fully blue at 10% shorter.
- **`Ease`** colours how far the cloth is from the body:
  - red at 0 mm, or inside the body;
  - yellow at 10 mm;
  - green from 30 mm.

`Stretch` is shown first. To see `Ease`, pick it in the cloth object's
**Object Data** properties, under **Color Attributes**. A drape without a
body has no `Ease`.

The numbers are there too, for shaders and scripts:

| Attribute | On | What it holds |
| --- | --- | --- |
| `stretch` | Faces | The most the triangle is stretched in any direction, in percent; below 0 where it is compressed every way |
| `stretch_along` | Faces | Its stretch along the piece's grain, in percent |
| `stretch_across` | Faces | Its stretch across the grain, in percent |
| `ease` | Points | The distance to the body, in mm; below 0 inside it |

They are worked out as `--fit` works them out, so they agree with what it
prints.

## Sharing the fit

File → **Export Fit View…** writes how the garment fits to one file,
`skirt.fitview.json`, for the [web drape viewer](viewer.md). Anyone can look
at it there, with no Blender and nothing to install.

- It holds the draped pieces, their stretch and ease, and the summary the
  Fit tab shows.
- It holds no pattern, formulas or measurements, so you can share a fit
  without sharing the pattern.
- It asks whether to include the body. The body is made from the drape's
  measurements, so leave it out when they are a client's. The ease still
  goes in.
- It is there once the Fit tab shows a result, and not after a change to the
  drape until you drape it again.

For a drape [in cloud storage](../getting-started/cloud.md#drapes-and-blender),
**Save fit view…** in the Cloud tab saves it beside the drape there.

From the command line, `--fit-view` writes the same file from the last
result, and `--without-body` leaves the body out:

```
opensloper-cli drape skirt.sdrape --fit-view=skirt.fitview.json
```

With `--run`, it writes the file once Blender has finished.

## Examples

Each [example pattern](../getting-started/examples.md) and tutorial pattern
in `docs/examples` has a drape file beside it, named like it, which File →
Drape… in the design app opens. The drape app's **Examples** tab has them too:

| Drape | How it is placed |
| --- | --- |
| Bodice block, bodice with curve paths | Front and back flat in front of and behind the body, at the shoulders; the simulation sews the shoulders, sides and darts |
| Bodice and sleeve block | The bodice as the others, and each sleeve wrapped round its arm, in an arm's [zone](placing.md#place-a-piece-in-a-zone-of-the-body) |
| T-shirt | Front, back and sleeves as the bodice and sleeve block's. The neckband is left out: it is sewn on folded double, and a drape does not fold pieces |
| Trouser block | Each front and back wrapped round its leg, in a leg's [zone](placing.md#place-a-piece-in-a-zone-of-the-body); the simulation sews the legs, the crotch and the darts |
| Skirt block | The front in front of the body and the two backs behind it, waist at the waist |
| Circle skirt | The two halves laid flat round the waist like a disc, waists attached, the figure without arms; the hem falls when gravity comes on. The waistband is left out |
| Tote bag | No body: the bag's front and back hang from their attached top edges, placed together as the sewn bag's top is, and the lining inside hangs from the seam round the top. The pocket and straps are left out |

The tote bag's outer material is canvas and its lining cotton.
