# Open items

Part of the [OpenSloper design](../opensloper-design-document.md). Everything not built yet, so each can become a GitHub issue; the other design files describe only what is built. When an item gets an issue, put its number here; when it is built, take it out and describe it where it belongs.

## Roadmap

1. **Web version**: the engine in WebAssembly under a TypeScript editor (see [Web version](web-version.md)). The Design, Publish and Measurements apps are a beta at opensloper.com/design/, /publish/ and /measurements/. The web Publish app has every side panel tab but Claude's; its Patterns tab records an added file by its name rather than its path from the layout. Machine DXF stays a desktop export. The web editor's Save as into another folder keeps the measurement file's path as the pattern recorded it, where the desktop works it out again from the new place; the editor could do so when a granted folder holds both files.

A community release follows once the apps prove easy to use.

## To do

Agreed, but not built.

**General**

- **Translation**, for the community release (see Translation in the overview).
- **Limits in the file formats** (#349): fixed limits on every text member, every list and the whole file, and a check of one file on its own. Designed in [Data standards](data-standards.md).

**Web Measurements app**

- **Show in** kept between visits; it starts at mm each time.

**Design app**

- **Guided tours** (#292), desktop and web: a Tour panel and bubble that walk a new user through a tutorial, with Show me. Designed in [Tours](tours.md).
  - Steps: the tour file and its schema; the runner in `src/editor`; the tote bag and wallet tours (done); the skirt and bodice block tours, with the measurement set a tour starts with (done); the web bubble, chip and a first Tours dialog (done); the desktop bubble, chip and Tours dialog (done); progress, Continue and Start from step… in both dialogs (done); the first-use hint and the site's link (done); the Tour panel and the Tours dialog as a list, desktop and web (done); Show me's speed slider, desktop and web (done); the tutorial page as the tour's one source, with each step's Read more and other guide pages (done); a step's `picture` and making the pictures from the web app, for the tote bag and the card wallet only (done; see Tours).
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
    - `level`: a height on the body, as a formula in mm. The zone's named levels are its variables (`#waist - 50`), and the body's measurements its measurements (`@height_waist`). For an arm or leg, it is a distance along the limb's axis from the armhole or the crotch.
    - The named levels are the body's own rings, so they are always there (a missing measurement is estimated) and sit exactly on the body. Each zone offers only its own:
      - torso: `crotch`, `hip`, `high_hip`, `waist`, `bust`, `armpit`, `shoulder`, `neck`;
      - legs: `knee`, `calf`, `ankle`;
      - arms: `elbow`, `wrist`.
    - A level past the zone's ends is kept at the end: the torso runs from the crotch to the top of the neck, a leg from the crotch to the ankle, an arm from the armhole to the wrist.
    - `around`: the angle around the body from the zone's centre, in degrees, default 0, anticlockwise seen from above (from the shoulder for an arm). From the front, 90 reaches the body's left side.
    - `clearance`: the distance outside the body surface, default the drape's gap (20 mm).
    - `spin`: the piece's rotation in its own plane, in degrees, default 0, so a bias-cut piece can be placed on the bias.
    - `wrap`: true by default. The piece is curved around the body.
  - The anchor goes to the zone point at `level` and `around`, pushed out by `clearance` square to the ring. `Sloper.Core.BodyForm`'s `ZonePoint` gives it, with the ring there for the wrap.
  - Built so far (C1 to C7): the zones and their points, placements with a zone in the drape file and `set_placement`, the wrap in the export, the flat rest shape in Blender, the drape app's Properties tab and 3D view, which draws a wrapped piece curved, Guess Placements choosing torso zones (drape-app.md), and the user guide's Place a piece in a zone of the body, with a drape step in the skirt block tutorial.
    - A zone placement saves no `position` or `rotation`. The item's placement is worked out again whenever the body, its size or the gap changes.
    - The point of the piece on the zone point is its anchor, except on a fold: there it is the fold line level with the anchor, so the piece opened out is centred on the zone.
    - Without `wrap` the piece lies flat: that point on the zone point, the right side facing out, the top up the part, then turned by `spin`.
    - With `wrap`, `Sloper.Core.DrapeWrap` measures the ring grown out by the clearance at 2048 points. A point of the piece goes as far round it as it is across the piece, after `spin`. Past a quarter of the ring either way it goes on along the tangent.
    - A level that fails puts the piece halfway along its zone, and the problems list says why. So do a zone with no body, an arm zone on a body without arms, and a level past the zone's ends.
    - Moving, turning or aligning a piece places it freely again.
  - With `wrap`, the exporter bends the piece mesh around the ring at the anchor's level, grown outward by `clearance`.
    - Each vertex's drafted x becomes an arc length around that ellipse (found numerically). Drafted y stays vertical, or follows the limb's axis.
    - This is a cylinder bend, so lengths along and across the piece stay the same, and seam lengths do not change.
    - A piece wider than half the ring is bent only over the half facing the zone. The rest stays flat and tangent, so a full skirt does not overlap itself.
  - A wrapped copy is written in world coordinates with zero `location` and `rotation_euler`, and marked `"wrapped": true` in `NAME.blender.json`.
    - The flat mesh goes in as a shape key named `Flat`, and the cloth's rest shape key is set to it. Blender then treats the flat piece as the rest state and the curve only as the starting state.
      - The script makes it from the copy's UVs, which are the flat piece's frame in metres, as (u, 0, v). The copy's other vertices keep their places in it.
      - Blender 5.2 gives a new shape key a value of 1, so the script sets it to 0. Otherwise the cloth starts flat at the origin and falls.
      - The script's fit maps measure a wrapped copy against its `Flat` key, so they match `Sloper.Core.DrapeFit`'s. The Blender maps test wraps one bodice piece to check this.
    - The rest shape key gives the bending rest angles as well as the spring lengths: Blender works out both from each vertex's rest position, which the key sets. So a wrapped piece does not try to stay curved.
    - Tried in Blender 5.2 on a strip 400 by 100 mm bent round a 150 mm radius, with no gravity. With the flat shape as its rest key, a stiff strip (bending 150) opened out flat within 120 frames. A cotton one (0.5) straightened only slowly, so a soft fabric keeps the curve it starts with unless something pulls it. A flat strip given a bent rest key curled up.
    - Blender bug #115321 (open, since 3.6): the cloth ignores the rest shape key unless another modifier comes before it. The script puts a geometry nodes modifier that passes the mesh through unchanged before the cloth. A test where Blender is installed checks that a strip given a smaller rest key shrinks, so a fix or a new break shows.
    - UVs are still the flat piece frame.
  - Zones are computed, so a placement still fits after a measurement change, or for every size in a table.
  - Free placements stay for anything zones do not cover: bags, hats, a body with no arms.
  - **Guess Placements** chooses torso zones. Still to do:
    - Sleeves and trousers in the arm and leg zones.
    - The height fit is tried on the skirt and bodice blocks. A source whose zone origin would be past the torso's ends, such as a dress, stays a flat strip.
    - A flared source, such as a circle skirt, stays a flat strip: the wrap bends round a ring, and a flared piece hangs as a cone.
  - The 3D view draws a wrapped piece as bands in painter's order. From an oblique camera, a body triangle can be drawn over a band near a wrapped piece's edge: a band turned sideways round the body has a plane the body's far side can be in front of. Front, back and side views look right.
  - Pieces start close to their seam partners and already curved, so the gravity-off sewing phase should be able to get shorter. `--sewing-frames` stays so this can be tested.
    - Tried with Blender 5.2, at the 10 mm spacing. The bodice in `torso_front` and `torso_back`, wrapped, drapes as well with 20 sewing frames as with 40. With 10 its seams are not closed when gravity comes on, and it slides to the waist.
    - The skirt block's free placements with 20 slide below the waist, and a side seam opens. The default is the same for every drape, so it stays 40.
    - Look again now that Guess Placements chooses zones, as most drapes are wrapped.
- **Fit maps** (#202). The drape result comes back to OpenSloper as two maps for each copy.
  - Built so far: `drape.py --result` writes the draped vertices and stores the maps on the cloth, `Sloper.Core.DrapeFit` reads them, works out stretch and ease and sums up each copy, and `opensloper-cli drape --fit`, the drape app's Fit tab and the drape server's `fit_summary` give the summary, and the design app's View → Fit Map lays the maps over the pieces (The Blender script and Reading the result in drape-app.md).
  - **Stretch** is shown as strain in percent: the largest principal stretch. Along and across the grain tell "tight across the back" from "dragging down the front". Compression shows where fabric bunches.
  - **Ease** below 0 means the cloth sits inside the body: a bad drape rather than a tight fit.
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

**To try on real hardware**

- A print with the Leather output profile.
- Alt-click to cycle coincident lines on a real desktop, as some window managers take it.
- DXF-AAMA on a real cutting system, checking the layers and file-level text.
- Machine SVG and DXF on a real cutter, and whether labels need a single-stroke font.

## Open questions

- Should an output profile send roles to separate files or passes, one per laser operation?
- What values does each leather marking need (skive width and depth)?
- Leather hides: is there evidence the community needs them?
- Should seams join pieces of different patterns?
- Should the drape mesh spacing be set per material?
- Do game artists want the cloth mesh as even 10 mm triangles, or a coarser mesh that is easier to retopologise?
- Should fold markings become creases (stiffer bending along the line), and stitch markings a vertex group for topstitching detail in Blender?
- Is the generated body good enough to try the drape app on game characters, or does the user's own body (see To do) have to come first?
- What strain counts as too tight? Woven cotton and jersey differ a lot, so a fabric may need its own `stretch_limit` before the Fit tab can warn instead of only showing numbers. The Fit tab shows numbers only until this is settled.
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
