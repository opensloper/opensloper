# Open items

Part of the [OpenSloper design](../opensloper-design-document.md). Everything not built yet, so each can become a GitHub issue; the other design files describe only what is built. When an item gets an issue, put its number here; when it is built, take it out and describe it where it belongs.

## Roadmap

1. **Web version**: the engine in WebAssembly under a TypeScript editor (see [Web version](web-version.md)). The Design, Publish and Measurements apps are a beta at opensloper.com/design/, /publish/ and /measurements/. The web Publish app has every side panel tab but Claude's; its Patterns tab records an added file by its name rather than its path from the layout. Machine DXF stays a desktop export. The web editor's Save as into another folder keeps the measurement file's path as the pattern recorded it, where the desktop works it out again from the new place; the editor could do so when a granted folder holds both files.

A community release follows once the apps prove easy to use.

## To do

Agreed, but not built.

**General**

- **Translation**, for the community release (see Translation in the overview).
- **Limits in the file formats** (#349): fixed limits on every text member, every list and the whole file, and a check of one file on its own. Designed in [Limits in the file formats](#limits-in-the-file-formats) below.

**Web Measurements app**

- **Show in** kept between visits; it starts at mm each time.

**Design app**

- **Guided tours** (#292), desktop and web: a Tour panel and bubble that walk a new user through a tutorial, with Show me. Designed in [Tours](tours.md).
  - Steps: the tour file and its schema; the runner in `src/editor`; the tote bag and wallet tours (done); the web bubble, chip and a first Tours dialog (done); the desktop bubble, chip and Tours dialog (done); progress, Continue and Start from step… in both dialogs (done); the first-use hint and the site's link (done); the Tour panel and the Tours dialog as a list, desktop and web (done); Show me's speed slider, desktop and web (done); the tutorial page as the tour's one source, with each step's Read more and other guide pages (done); a step's `picture` and making the pictures from the web app, for the tote bag and the card wallet only (done; see Tours).
- **Editing as in professional CAD.** Editing a drawn draft should be as direct as in a CAD program.
  - **Editing a piece's outline.** Swap an edge of a piece for a redrawn one, or a run of them, keeping the piece's allowances, notches, grainline, markings, cut, material and seams.
    - Now an outline changes only when an edge is split, a corner is rounded or a dart is added. Otherwise the piece is deleted and made again, losing its settings and seams.
    - `TPattern.ReplaceInPath`, which the Dart feature uses, does most of it.
- **How CAD items are built.**
  - The logic goes in the shared Pascal (`src/editor`, behind `editor_` methods), so the desktop and the web get it from one change.
  - Each CAD item ships in both apps in the same PR, or the PR says what the web still lacks.

- **Preferences in the web editor**: the grid's step per unit, whether the rulers show (for now they show at each start) and printer calibration.
  - They wait for web accounts (see Roadmap), as they are saved in the user's account. Until then the web apps have no preferences.

**Publish app**

- **`set_output` as the Output tab**: the layout server's `set_output` (the assistant and the API) should change the output through `TLayoutDocument.ChangeOutput`, as the desktop and web Output tabs do, so it also resets the pages left out and takes a material's size.
- **True-shape material needed**: the estimate still packs bounding boxes; nesting needs its fold halves and mirrored pairs as shapes.
- **Raising the publish window on Wayland** (#59), which needs an `xdg-activation` token Qt 5 cannot use.

**Drape app**

- **Attaching points** (a strap's end, a button) as well as edges.
- **The user's own body**: a mesh from MakeHuman / MPFB, a scan or a modelling app.
  - For a real person, scaling it so its height matches `height` is enough.
  - A game or film character is often stylised, so the body can also be measured to make a measurement set (see **Measure from mesh** under Future ideas), using the same mesh loader.
  - The pattern then fits the character, and the character's own mesh is the collision body in Blender.
- **UVs for game assets.** Texture coordinates are the piece's frame in metres. An export option sets them otherwise: `--uv=frame|grain|packed|udim` on `opensloper-cli drape`, and in the drape app's Preferences.
  - `grain` turns each piece's UVs so its grainline runs along V, so a fabric texture follows the grain.
  - `packed` also packs every copy into the 0–1 square with the publish app's packing. Every piece has one scale, so texel density is even.
  - `udim` gives each material its own UDIM tile.
  - Mirrored copies keep their own UV islands, so a texture is not mirrored on them.
- **Draping into the user's own scene.** An artist's character lives in their own `.blend`.
  - The script gains `--into FILE.blend` and `--body-object NAME`.
  - It opens that file with `--disable-autoexec` and uses the named object as the collision body, in place of `NAME.body.obj`.
  - It adds the cloth objects and saves to `--output`, never over the file it opened.
  - Nothing from the drape's folder is run, as before: the `.blend` is opened as data, and its Python does not run.
- **Re-draping in place.** After a pattern or measurement change, draping again into the same `.blend` replaces the cloth objects and keeps the materials the artist gave them. Cloth objects are matched by their source's name, as there is one per source, and materials by piece.
- **Every size at once.** `opensloper-cli drape DRAPE --sizes=all` drapes once per column of the body's size table, writing `NAME-SIZE` files.
  - It is for a crowd of characters, or a character creator's body types.
  - Placements carry over because anchors are computed.
  - A size where a seam is left open or a copy has failed is reported and skipped.
- **Arrangement zones** (#202). The generated body gives named zones, computed from the measurements like the body itself.
  - The zones: `torso_front`, `torso_back`, `torso_left`, `torso_right`, `arm_left_front`, `arm_left_back`, `arm_right_front`, `arm_right_back`, `leg_left_front`, `leg_left_back`, `leg_right_front`, `leg_right_back`.
  - A torso or leg zone is part of the lofted ellipse rings. An arm zone is the same around the arm's axis, which hangs at `ARM_ANGLE`.
  - A placement can name a zone instead of a free `position`, with:
    - `level`: a height on the body, as a formula (`@waist_height`, or a named body level; see Open questions). For an arm or leg, it is a distance along the limb's axis from the shoulder or the crotch.
    - `around`: the angle around the body from the zone's centre, in degrees, default 0.
    - `clearance`: the distance outside the body surface, default the drape's gap (20 mm).
    - `spin`: the piece's rotation in its own plane, in degrees, default 0, so a bias-cut piece can be placed on the bias.
    - `wrap`: true by default. The piece is curved around the body.
  - The anchor goes to the zone point at `level` and `around`, pushed out by `clearance`.
  - With `wrap`, the exporter bends the piece mesh around the ring at the anchor's level, grown outward by `clearance`.
    - Each vertex's drafted x becomes an arc length around that ellipse (found numerically). Drafted y stays vertical, or follows the limb's axis.
    - This is a cylinder bend, so lengths along and across the piece stay the same, and seam lengths do not change.
    - A piece wider than half the ring is bent only over the half facing the zone. The rest stays flat and tangent, so a full skirt does not overlap itself.
  - A wrapped copy is written in world coordinates with zero `location` and `rotation_euler`, and marked `"wrapped": true` in `NAME.blender.json`.
    - The flat mesh goes in as a shape key named `Flat`, and the cloth's rest shape key is set to it. Blender then treats the flat piece as the rest state and the curve only as the starting state.
    - UVs are still the flat piece frame.
  - Zones are computed, so a placement still fits after a measurement change, or for every size in a table.
  - Free placements stay for anything zones do not cover: bags, hats, a body with no arms.
  - **Guess Placements** chooses a zone for each copy instead of making a strip. Mirrored pairs go left and right. A piece sewn to both sides of the body goes front or back.
  - Pieces start close to their seam partners and already curved, so the gravity-off sewing phase should be able to get shorter. `--sewing-frames` stays so this can be tested.
- **Fit maps** (#202). The drape result comes back to OpenSloper as two maps for each copy.
  - **Stretch.** For each triangle, the rest triangle (2D, flat piece) is compared with the draped one (3D).
    - F = Ds·Dm⁻¹, where Dm is the 2×2 rest edge matrix and Ds the 3×2 draped one.
    - The principal stretches are the square roots of the eigenvalues of FᵀF. The map shows the largest as strain in percent.
    - Stretch along and across the grain is |F·g| and |F·g⊥|, where g is the grainline direction. So "tight across the back" and "dragging down the front" can be told apart.
    - Compression (a principal stretch below 1) shows where fabric bunches.
  - **Ease.** The distance from each vertex to the body surface, signed by the body's outward normals. Negative means the cloth sits inside the body: a bad drape rather than a tight fit.
  - `drape.py` gains `--result`. After the last frame it writes `NAME.result.json` next to the scene: each copy's final vertex positions in the order of `NAME.pieces.obj`, plus the format, version and a hash of the scene file.
  - The core (`Sloper.Core.DrapeFit`) reads it, checks the hash and the vertex counts, and computes both maps. A result whose hash does not match the current export is refused, never shown on the wrong mesh.
  - The script also stores the maps on the cloth objects as colour attributes named `Stretch` and `Ease`, to view in Blender.
  - The drape app shows a summary for each copy in a **Fit** tab: the area-weighted 95th percentile and the largest stretch, the smallest ease, and where each happens, by nearest seam or edge.
  - The design app gains **View → Fit Map**. It lays the latest result over the pieces in their drafted positions, so a sewist sees where to add or take out ease and changes the formula there.
  - The overlay only reads the file, so the design app does not depend on the drape app.
- **Layers, freeze and strengthen** (#202). Three placement options for a copy:
  - `layer`: an integer, 0 innermost. It adds `layer × layer_gap` (default 5 mm) to the clearance, so a jacket starts outside its shirt and the two do not begin intersecting.
  - `frozen`: the copy keeps its starting shape. A source whose copies are all frozen is exported as a collision object with no cloth modifier, which is quicker. For example, drape a shirt once, freeze it, and drape a jacket over it.
  - `strengthen`: a stiffness factor, default 1, for a piece with interfacing or a stiff collar. Blender has one maximum stiffness per cloth object, so the maximum becomes the highest fabric stiffness times its factor. Each vertex's weight in the stiffness group is scaled down from that.
  - The same options are in the drape app's Properties tab and in the drape server's `set_placement`.
- **Re-draping from the last result** (#202). After a variable or measurement change, the drape can start from the previous result instead of from the placements.
  - `opensloper-cli drape DRAPE --from-result`, and **Drape Again from Result** in the drape app.
  - Each new vertex is mapped onto the old result. Its rest position is found in the old flat mesh of the same piece and copy. Its starting position is the matching point (by barycentric coordinates) on the old draped triangle.
  - A vertex outside the old piece, where the piece has grown, uses the nearest old triangle.
  - The rest shape is still the new flat piece.
  - Sewn pairs may now be slightly apart, so a short sewing phase closes them (`--sewing-frames`, default 10 here).
  - It falls back to placements when copies are added or removed, a seam's pairing changes, or the result's hash does not match the previous export.
  - It works with **Re-draping in place** and the Blender add-on with a live link.
- **Curve tolerance in the mesher** (#202). Outline resampling also adds points where the chord leaves the curve by more than `tolerance` (default 0.5 mm).
  - A tight sleeve cap or neckline keeps its shape at 10 mm spacing without making the whole mesh finer.
  - At 10 mm spacing, a chord leaves a circle of radius 50 mm by about 0.25 mm, so this only adds points on tight curves.
  - On a seam, the finer spacing is used on both sides at the same fractions of length, so pairing stays even.
  - The interior grid does not change.

**To try on real hardware**

- A print with the Leather output profile.
- Alt-click to cycle coincident lines on a real desktop, as some window managers take it.
- DXF-AAMA on a real cutting system, checking the layers and file-level text.
- Machine SVG and DXF on a real cutter, and whether labels need a single-stroke font.

### Limits in the file formats

Planned (#349). Most text in the files has no limit now. A pattern can hold a 50 MB name or note, and every app loads it. Drawing it is then slow wherever the text is laid out. The limits become part of each format, so every app and the schemas agree on what a valid file is.

**What is limited.** Patterns, measurements, layouts and drapes, and the clipboard fragment, which is read as a pattern.

- Every text member has a length limit, in characters (code points), not bytes, as the tour loader counts.
- Every list has a limit on its items.
- Every file has a size limit, checked before it is parsed.
- The settings, recent files and catalogue are the apps' own files and keep no limits. Tours keep theirs (`TOUR_MAX_TEXT` and the others).

**Where the limits live.**

- One unit, `Sloper.Core.FileLimits`, holds the constants and the checks (`CheckTextLength`, `CheckListLength`), with their messages.
- `TOperationMember` gains `MaxLength` and `MaxItems`. The tables in `Sloper.Core.FileInfo` and `Sloper.Core.OperationInfo` give them from the constants.
- Formula members take the formula limit by their kind, so an operation's table does not repeat it.
- A test fails for a text or list member with no limit, so a new member cannot leave one out.
- The File formats page shows each member's limit. The schemas give `maxLength` and `maxItems`, and `check-schemas.py` then checks them too.

**Loading.**

- A file over a limit is refused, with a message naming the member, and the object's ID for a pattern: `Object 6's name has 80 characters; the most is 64`. Nothing is trimmed, as a trimmed name or formula would change the pattern.
- The size limit is checked on the bytes, before parsing: `The file is 40 MB; the most a pattern can be is 32 MB`.
- A formula is counted in ID form, as stored. Note text counts with its `{= }` fields in ID form too.

**Editing.** The apps never save a file they would refuse.

- Commands and the Automation API refuse a value over a limit, with the same message (`LastError`, `LastErrorField`).
- Adding past a list's limit is refused: `The pattern has 20,000 objects, the most it can hold`.
- The edit boxes stop typing and pasting at the limit: `MaxLength` on the desktop, `maxlength` on the web. The web takes the limits from the engine (`editor_tables`), so the TypeScript keeps no copy.
- A copy's name stays within the name limit. `NextFreeName` and a transform's `suffix` shorten the base so the whole name fits, then make it unique as now (`A`→`A2`).

**Imports.** They convert other files, so they shorten text rather than refuse it, and say so in the report.

- Seamly2D and Valentina measurement files: a description over the limit is shortened. A name over the name limit, which patterns would refer to, is left out and listed.
- SVG stamps keep `MAX_SVG_BYTES` and `MAX_STAMP_SEGMENTS`; a drawing whose path data is over the limit is refused.
- Import Variables reads patterns, which are already within the limits.

**The limits.** Starting points; a limit can be raised later, but lowering one could refuse files people have saved. The largest in the examples and regression patterns today is in brackets.

| Text | Members | Limit |
| --- | --- | --- |
| Names | an object's `name`, `variables[].name`, `materials[].name`, `measurements[].key` | 64 (26) |
| Copy suffix | a rotate's, mirror's or move's `suffix` | 16 |
| Sizes | `sizes[]`, `sources[].size`, `body.size` | 32 |
| Titles | the `name` of a measurement file, layout or drape | 100 (23) |
| Short settings | note `font`, `sheetNotes[].font`, `output.paper`, `output.profile`, `output.outputProfile`, `output.material`, `output.excludedPages[]` | 64 |
| Formulas | `variables[].formula` and every member an object takes as a formula | 1000 (47) |
| Descriptions | `variables[].description`, `measurements[].description` | 500 (75) |
| Note text | note `text`, `sheetNotes[].text` | 2000 (91) |
| Notes | `notes` of a pattern or measurement file | 10,000 (316) |
| File paths | `measurementFile`, `sources[].pattern`, `sources[].measurementFile`, `body.measurementFile` | 1024 (30) |
| Identity | a pattern's `identity` | 64 (36) |
| Drawing | a stamp's `paths[].d` | 1,000,000 |

Colours keep their `#rrggbb` pattern, which fixes their length.

| List | Limit |
| --- | --- |
| A pattern's `objects` | 20,000 (97) |
| `variables` | 2000 (13) |
| `materials` | 100 |
| A path's or curve path's points (`path`, `nodes`) | 2000 (14) |
| A piece's `notches`, `markings` | 500 each (5) |
| A note's `paths` | 1000 |
| A list of object IDs (a transform's objects, a seam's sides, `hiddenPieces`, `pieceOrder`) | 20,000, as `objects` |
| `measurements` | 2000 (72, the catalogue) |
| `sizes`, and so each measurement's `values` | 100 (5) |
| `sources` of a layout or drape | 100 (17) |
| `placements` of a layout or drape | 5000 (4) |
| `sheetNotes` | 200 |
| `output.excludedPages` | 1000 |
| Any other list | 1000 |

| File | Limit |
| --- | --- |
| Pattern, layout, drape | 32 MB |
| Measurements | 4 MB |

**Checking one file on its own.** `opensloper-cli check` evaluates a pattern with its measurements, so it needs both. A new command checks one file's validity alone:

- `opensloper-cli validate FILE [--json]` takes a `.sloper`, `.slm`, `.slayout` or `.sdrape`, by its `format`.
- It loads the file as the apps do, with every loader check and limit, and reads no other file. It does not evaluate the draft, so a pattern needs no measurements.
- It exits 0 for a valid file, 1 for an invalid one with its problems, 2 for a usage error or a file it cannot read, as `check` does.
- `--json` prints `{"valid": true}` or `{"valid": false, "problems": [...]}`.
- It is a separate command, not an option of `check`, because it answers a different question: whether the file is well formed, not whether the draft has problems.

**Steps.**

1. `Sloper.Core.FileLimits`, the members' limits in the tables, the File formats page and the schemas, with the test that every member has one.
2. The limits in the four loaders, with tests at and over each.
3. The limits in the commands, the Automation API, copy names and the edit boxes, desktop and web.
4. The imports.
5. `opensloper-cli validate`, with a test in `Sloper.Tests.CLI`.

When built, the rules move to Files in the overview, and `validate` to the Automation API and command line.

## Open questions

- Should an output profile send roles to separate files or passes, one per laser operation?
- What values does each leather marking need (skive width and depth)?
- Leather hides: is there evidence the community needs them?
- Should seams join pieces of different patterns?
- Should the drape mesh spacing be set per material?
- Do game artists want the cloth mesh as even 10 mm triangles, or a coarser mesh that is easier to retopologise?
- Should fold markings become creases (stiffer bending along the line), and stitch markings a vertex group for topstitching detail in Blender?
- Is the generated body good enough to try the drape app on game characters, or does the user's own body (see To do) have to come first?
- Does Blender's rest shape key cover bending angles as well as spring lengths? If not, a wrapped piece will try to stay curved, so either the bend has to be small or the bending rest state set another way. Test before building zones.
- Which body levels should `level` offer by name (bust, waist, high hip, hip, knee, elbow)? Should they read the catalogue's height measurements or the body's own rings?
- What strain counts as too tight? Woven cotton and jersey differ a lot, so a fabric may need its own `stretch_limit` before the Fit tab can warn instead of only showing numbers.
- Should Fit Map live in the design app, or should the drape app have its own flat view of the pieces? The design app is where the fix is made, but it then reads a drape file.
- Is 5 mm a good default `layer_gap` for a shirt and jacket, or should it come from fabric thickness?

## Future ideas

Outside the roadmap; each is taken up only when the core is solid or the community asks.

| Idea | Notes |
| --- | --- |
| Notions library | More features for the Features tab: hooks and eyes, snaps, eyelets, elastic and pockets, and a notions list for the information block |
| Multi-size output | Nested sizes on one sheet for published patterns, evaluating the pattern once per size, with a screen-only overlay for checking grading |
| Scaled body figure | The measurements app's figure scaled to the entered values, so unusual proportions and typos stand out |
| ISO 8559-1 check | Check catalogue definitions against the standard and add clause references |
| Spread tool | The chain of rotations for slash and spread in one step |
| Fabric textures | Photos of the actual fabric for fills and in Blender; nap direction for layouts |
| Leather hides | A hide's outline traced from a photo, with flaws to avoid: a sheet whose free space for nesting is its outline less its flaws |
| Materials app | An app like the measurements app keeping a list of materials and their specifications for the design and publish apps |
| Assembly instructions | An exploded arrangement of the pieces (the drape app's placements are a starting point), a list of sewing steps, and printed instructions in the manner of flat-pack furniture: a parts list, an overview and numbered line-art steps. The full plan is in commit `183e011`'s `documents/design-3d-preview-in-blender.md` |
| A feature as one object | A feature kept editable, with its settings, once the first features show which settings people change |
| Buttons at the bust | Buttonholes spaced from a fixed point, one on the bust line and the others from it, when someone asks |
| Blender add-on with a live link | A panel in Blender lists a drape's patterns, their variables and sizes. It talks to the drape app or `opensloper-cli serve` through the Automation API, with its usual token. Changing a variable calls `set_formula`, re-exports and re-drapes in the open scene. It is an add-on the user installs in their own Blender, separate from the fixed script, so the API still cannot run Blender. No other garment tool has a live parametric link |
| Base patterns for artists | A small set of blocks (tee, trousers, hoodie, skirt, jacket) with drapes ready to place, in `docs/examples/`. Game artists rarely draft from scratch: Marvelous Designer's template garments are what they start from now |
| More facings | An all-in-one neck and armhole facing (two runs, one piece) and understitching lines, when people ask for them. |
| Other generated bodies | Optional bodies with a realistic shape and a skeleton, from MakeHuman's CC0 base mesh or the Anny parametric body (Apache 2.0), beside the lofted body, which stays the default as it needs nothing extra. The body's shape settings are fitted to a measurement set by measuring girths as in Measure from mesh and changing the settings until they match. Zones then come from the skeleton instead of the rings. The model files are data, downloaded on request, not linked code. Animated bodies, so a drape can follow a walk, would come after this |
| Web drape viewer | A page showing a drape result and its fit maps from an uploaded file, with no editing. The draped garment in 3D, and stretch and ease on the pieces. A designer can share a drape with a sewist who has no Blender. Only after fit maps (#202) are built (#204) |
| Measure from mesh | Measure a body mesh (a scan, MakeHuman / MPFB, a game character) into a measurement file, in the measurements app. Making the scan is left to the user. See **Measure from mesh** below |

### Measure from mesh

Belongs in the measurements app, as *File → Measure from Mesh*, since its result is a measurement file and information flows one way (measurements → patterns → layouts). It sits beside the `.vit` and `.smis` imports and reports in the same way.

**Where the code lives.**

- **Core** (`Sloper.Core`): loading OBJ, PLY and STL; slicing a mesh with a plane; the convex hull of a slice; surface paths between two points. No UI, so the drape app uses the same loader for the user's own body and the CLI can use all of it.
- **Measurements app:** a 3D view of the body where landmarks are placed, the slices drawn as they are measured, and the results written into the open file.
- **CLI, later:** `opensloper-cli measure BODY.obj --landmarks BODY.landmarks.json --output NAME.slm`, so a scan with saved landmarks is measured again without the GUI.

**Steps.**

1. **Load and orient.** The mesh is loaded and the user confirms which axis is up (scans arrive Y-up or Z-up) and the units (metres, millimetres or none). The app then asks for one known value, the height or one tape-measured girth, and scales to it or warns when the scan disagrees by more than a set tolerance.
2. **Place landmarks.** The user clicks a short list of landmarks on the body: neck base (front, back, sides), shoulder tips, bust points, waist, hip, crotch, knee, ankle, wrist, elbow. The list is drawn from what the catalogue's measurements need, and each landmark is shown on the body figure before it is placed. When the mesh has an armature, its bones suggest starting positions that the user moves.
3. **Measure.** Each girth is the perimeter of the convex hull of the cut through the body at its landmark, where a tape measure would sit; horizontal unless the catalogue entry says otherwise (the neck base girth is tilted through its four landmarks). Each length is the shortest path along the surface between its landmarks, or a straight distance where the catalogue entry is one (height). Arms and legs are cut on their own: the slice is limited to the part of the mesh nearest the limb's landmarks, so a thigh cut does not include the other leg or a hand.
4. **Write.** Results go into the open file under the catalogue's keys: one person's set, or one column of a size table, so several scans or a cast of characters make one size table. Only measurements the file asks for are filled when it has any; otherwise every measurement the landmarks allow. A measurement that cannot be taken is left empty and listed, and the report lists every value written, as the other imports do. It is one undo step.

**Landmark file.** The landmarks are saved beside the mesh as `BODY.landmarks.json`, with the mesh's file name, its size and a hash, the up axis, the scale and each landmark as a point on the mesh. When catalogue entries are added, the same scan is measured again without placing anything. A landmark file whose hash does not match its mesh is refused with a message.

**Catalogue.** Each catalogue entry that can be measured from a mesh gains a `mesh` member saying how: `{ "girth": ["waist_left", "waist_right"] }` or `{ "length": ["neck_back", "waist_back"], "path": "surface" }`. Entries without it are listed as not measurable from a mesh. Adding a measurement stays a catalogue change, not a code change.

**Accuracy.** A scan is only as good as its capture: tight clothing, the A-pose held still, and a clean mesh. Published pipelines report average errors of about 2.5 mm to 16 mm depending on the measurement, with careful scanning. The help pages say so, and suggest checking a few values with a tape before trusting the rest.

**Open questions.**

- Should holes in a scan (under the arms, between the legs) be closed before slicing, or is the convex hull enough to bridge them?
- Is a surface path between landmarks close enough to how lengths are taken with a tape, or do some (back length over the shoulder blades) need the convex hull of a vertical cut instead?
- Should automatic landmark detection (from slice shape: narrowest waist, widest hip) be offered as a starting guess, once manual placement works?
