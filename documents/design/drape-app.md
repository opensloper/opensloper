# Drape app

Part of the [OpenSloper design](../opensloper-design-document.md). `opensloper-drape` places pattern pieces round a body in 3D and drapes them in Blender's cloth simulation. The user pages (Drape) describe it as used. It serves sewists checking fit before cutting, and game, film and animation artists who need garments for characters. What those artists still need is in [Open items](open-items.md).

**A separate app.** The design app stays a 2D drafting app, and a garment is often made from several patterns, so placing pieces in 3D is a fourth app, not a tab of the design app. Like the publish app it imports one or more patterns, each with a measurement set and size, keeps in step with their saved files and owns its own file; nothing is written back to a pattern, so no 3D data is stored in one. The Garment tab is the quick flat look at one pattern; the drape app is for fit and drape.

**Blender does the simulation.** Writing a cloth simulator (sewing constraints, body and self-collision) is a multi-year effort, so the app writes what Blender needs and runs it: triangulated piece meshes and the body (OBJ), a JSON scene with placements, seam pairs, materials and fabrics, and a fixed Python script. The placement maths, body, mesher, seam pairing and writer are core and output code, so the CLI writes and runs the same files (`opensloper-cli drape DRAPE [-o FILE] [--spacing=MM] [--run] [--fit]`).

## Placement

The 3D frame has Blender's axes, so the export needs only a scale from mm to m: X to the body's left, Y towards its back, Z up, in mm, right-handed; the body faces −Y, stands on Z = 0 with its centre line on the Z axis. Turns are anticlockwise looking from the positive end of an axis, as in Blender; this differs from the 2D convention on purpose, as it is not screen space (`Sloper.Core.Geometry3`, `Sloper.Core.DrapePlacement`).

- **A piece's frame**: drafted x along X, drafted y (down) along −Z, the fabric's right side facing −Y, so an unturned piece faces the viewer as on the canvas. Its origin, the **anchor**, is the middle of the grainline, else of the seam line's extent; it is computed, so placements survive measurement changes. A fold piece is placed opened out.
- **A placement** is `position` (the anchor) and `rotation` (degrees about X, then Y, then Z, fixed axes): Blender's XYZ Euler, so the numbers set `rotation_euler` as they are. Quaternions were rejected as unreadable in the file.
- **A mirrored copy** has its frame's x turned round; by default it is its partner's mirror image across the YZ plane.
- **The camera** orbits a target: yaw about Z (turntable, so up stays up), pitch up to 90° looking down; orthographic by default. Front, Back, Left, Right, Top and Three-quarter are fixed views.

**Align to Seam** places a copy so its side of a seam lies along the placed partner's: flat, beside it the gap apart, as sewn and opened out; or folded over onto it. A copy on the same side of the body is preferred as partner.

**Guess Placements** first lays each source out as a strip in front of the body, then wraps the strip round the body in the torso zones.

- The strip: the front of each source stands upright in front of the body, each copy sewn to a placed one along its longest seam, the other of each mirrored pair as its mirror image, and the rest in a row beside the body.
  - The front is the piece on a fold whose neckline dips most, at least 20 mm, below its highest point. Failing that it is the largest piece.
  - Its zone origin, the fold on a fold, is on the body's centre line, so mirrored pairs lie alike either side.
- The wrap, when there is a body: each piece of the strip goes in a zone, wrapped.
  - Its zone and `around` come from how far across the strip its zone origin is, measured round the body from the centre front. Within 45° of a zone's centre is that zone.
  - A fold is the centre front or the centre back, so a piece on a fold goes on its zone's centre line.
  - Its `spin` hangs its grainline straight down, as a piece hangs in a garment.
  - A source's pieces hang from one top line, such as a skirt's waist. They move up or down together, to where a line round them, level once wrapped, holds fabric most evenly in step with the body's girth, with every zone origin on the torso. Of heights that fit alike, the one nearest the waist wins.
    - Below the torso the girth is the torso's foot, as a skirt hangs round both legs.
    - Above the armpits only too much fabric counts, as the arms fill a bodice's armholes.
  - Its `level` is the zone's nearest named level and the rest in mm, such as `#bust + 16`.
- A source stays a flat strip, for the user to wrap, when:
  - there is no body;
  - its fabric does not follow the girth at any height, the share's variance above 0.05, as on a circle skirt: it hangs as a cone, not round a ring;
  - no height puts every zone origin on the torso, as on a dress.
- The guess puts nothing in the arm or leg zones yet.

## Zones

The generated body gives named zones, computed from the measurements like the body itself (`Sloper.Core.BodyForm`, #202). Zones are computed, so a placement still fits after a measurement change, or for every size in a table. Free placements stay for anything zones do not cover: bags, hats, a body with no arms.

- **The zones**: `torso_front`, `torso_back`, `torso_left`, `torso_right`, `arm_left_front`, `arm_left_back`, `arm_right_front`, `arm_right_back`, `leg_left_front`, `leg_left_back`, `leg_right_front`, `leg_right_back`.
  - A torso or leg zone is part of the lofted ellipse rings. An arm zone is the same around the arm's axis, which hangs at `ARM_ANGLE`.
- **A zone placement** names a zone instead of a free `position`, with:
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
- **The anchor** goes to the zone point at `level` and `around`, pushed out by `clearance` square to the ring. `ZonePoint` gives it, with the ring there for the wrap.
  - A zone placement saves no `position` or `rotation`. The item's placement is worked out again whenever the body, its size or the gap changes.
  - The point of the piece on the zone point is its anchor, except on a fold: there it is the fold line level with the anchor, so the piece opened out is centred on the zone.
  - Without `wrap` the piece lies flat: that point on the zone point, the right side facing out, the top up the part, then turned by `spin`.
  - A level that fails puts the piece halfway along its zone, and the problems list says why. So do a zone with no body, an arm zone on a body without arms, and a level past the zone's ends.
  - Moving, turning or aligning a piece places it freely again.
- **The wrap.** `Sloper.Core.DrapeWrap` measures the ring at the anchor's level, grown out by the clearance, at 2048 points.
  - A point of the piece goes as far round it as it is across the piece, after `spin`; drafted y stays vertical, or follows the limb's axis. This is a cylinder bend, so lengths along and across the piece stay the same, and seam lengths do not change.
  - Past a quarter of the ring either way it goes on along the tangent, so a piece wider than half the ring is bent only over the half facing the zone, and a full skirt does not overlap itself.
- **A wrapped copy in the export** is written in world coordinates with zero `location` and `rotation_euler`, and marked `"wrapped": true` in `NAME.blender.json`. UVs stay the flat piece's frame.
  - The flat mesh goes in as a shape key named `Flat`, and the cloth's rest shape key is set to it (Curved copies, under The Blender script). Blender then treats the flat piece as the rest state and the curve only as the starting state.
    - The script makes it from the copy's UVs, as (u, 0, v). The copy's other vertices keep their places in it.
    - Blender 5.2 gives a new shape key a value of 1, so the script sets it to 0. Otherwise the cloth starts flat at the origin and falls.
    - The script's fit maps measure a wrapped copy against its `Flat` key, so they match `Sloper.Core.DrapeFit`'s. The Blender maps test wraps one bodice piece to check this.
  - The rest shape key gives the bending rest angles as well as the spring lengths, as Blender works out both from each vertex's rest position. So a wrapped piece does not try to stay curved.
    - On a strip 400 by 100 mm bent round a 150 mm radius, with no gravity, a stiff strip (bending 150) opens out flat within 120 frames. A cotton one (0.5) straightens only slowly, so a soft fabric keeps the curve it starts with unless something pulls it.
  - Blender bug #115321: the cloth ignores the rest shape key unless another modifier comes before it. The script puts a geometry nodes modifier that passes the mesh through unchanged before the cloth. A test where Blender is installed checks that a strip given a smaller rest key shrinks, so a fix or a new break shows.
- **The 3D view** draws a wrapped piece curved, as bands in painter's order.
- **Sewing frames.** Pieces start close to their seam partners and already curved, which could let the gravity-off sewing phase be shorter; `--sewing-frames` stays so this can be tried. The bodice in `torso_front` and `torso_back`, wrapped, drapes as well with 20 sewing frames as with 40, but with 10 its seams are not closed when gravity comes on, and it slides to the waist. The skirt block's free placements with 20 slide below the waist, and a side seam opens. The default is the same for every drape, so it stays 40.

## The drape file

`.sdrape`, format `drape` (`Sloper.Core.DrapeFile`): the sources (as a layout's, `Sloper.Core.PatternSources`), the body (`measurements`, defaulting to the first source's set and size, or `none`; `arms: false` leaves the arms out), the gap (20 mm, how far pieces sit off the body and apart across a seam), the layer gap (`layerGap`, 5 mm, written only when it differs), and placements: source, piece ID, copy, `position`, `rotation`, `layer` (written only when above 0) and `attached` edge IDs. A copy with no placement is left out of the export, with a problem; a placement whose piece has gone is a problem, never dropped silently. As in the publish app, the even copies of a piece cut mirrored are the mirrored ones.

## The body

A whole figure (`Sloper.Core.BodyForm`), so sleeves and trousers have arms and legs to go round, standing on Z = 0 facing −Y: a torso lofted through horizontal ellipses at the measured heights (crotch, hip, high hip, waist, bust, armpit, shoulders, neck), each sized so its ring has the measured circumference exactly; legs through ankle, calf, knee and thigh; arms hanging 20° out (`ARM_ANGLE`) through upper arm, elbow and wrist, ending in flat hands; feet pointing forwards, which shows the front from any side; and an ellipsoid head. Each part is a closed mesh facing out, overlapping where they join, which is enough for drawing and for Blender's collision.

A measurement the set lacks is a fixed share of the height (an average adult's when that is missing too), so there is always a whole figure. `neck_back_to_waist` places the waist from the neck, or the other way round, when the set measures only one. **Without arms**, the figure is a dress form with legs, for full skirts, which cannot close their side seams round arms hanging out. The user's own body shape is for later.

## The window

A 3D view beside side tabs, as the publish app: Cloud and Examples (see The Cloud and Examples tabs in the [Design app](design-app.md)), Patterns (sources, body, Arms, gap, layer gap), Pieces (every copy; double-click places one by a guess), Properties (the zone and its settings, the Cloth group's Layer, Frozen and Strengthen, position and turns as numbers, the seams to placed pieces with Align to Seam and Fold Over Seam, and **Attached to the body** with a tick per edge), Fit (see Reading the result), Claude and Problems.

- **Drawing** (`Sloper.Core.DrapeScene`) is flat polygons on the LCL canvas, so no OpenGL is needed. Pieces go by the depth of their middles, and each body triangle after every piece whose plane it lies on the viewer's side of, which is exact for a piece clear of the body (sorting everything by middles drew the body over a large tilted piece). A piece seen from its wrong side is paler; each seam between placed copies is three thin lines across it; attached edges are thick and green.
- **The Properties tab's zone.** A Zone box, None first, then the level formula with its value in mm or why it fails, Around, Spin, Clearance with a tick for the drape's gap, and Wrap.
  - Choosing a zone keeps the piece's settings when its level works there (`TDrape.ZonePlacementFor`). Otherwise it starts at the zone's named level nearest the piece, along the zone's way up (`NearestZoneLevel`), wrapped, with the gap.
  - None places it freely where its zone put it. Editing the position or turns does too, as dragging does.
  - A number's steps merge into one undo step; a tick or a level is a step of its own.
- **Layers.** Each copy has a `layer`, 0 innermost to 20 (`DRAPE_MAX_LAYER`).
  - In a zone, the piece goes its zone's clearance plus `layer × layerGap` off the body (`TDrape.ItemClearance`), and wraps round a ring grown as far. So a jacket starts outside its shirt.
  - A free placement is where the user put it, so its layer moves nothing. The Properties tab greys Layer out for it; the drape server's `set_placement` refuses a layer for it.
  - A copy keeps its layer when placed freely or in a zone again. Guess Placements gives a new copy layer 0.
- **Frozen.** Any placed copy, free or in a zone, can be `frozen`: it keeps its starting shape in Blender, as placed, flat or wrapped.
  - The file writes `frozen: true` only when set, and so does the Blender scene's object.
  - The starting shape is the placement, or where the last drape left it when draping again from the result, so a draped shirt can be frozen as draped.
  - Frozen copies stay in the result and the fit maps.
  - `set_placement` takes `frozen`. It, `layer` and `strengthen`, given alone, never move the piece. `list_pieces` reports all three.
- **Strengthen.** Any placed copy has a stiffness factor, `strengthen`, from 1 (as its fabric) to 10 (`DRAPE_MAX_STRENGTHEN`), for interfacing or a stiff collar.
  - It multiplies the fabric's stretch, shear and bending stiffness, not its mass: interfacing adds stiffness more than weight.
  - The file writes it only when it is not 1, and so does the Blender scene's object.
  - The Properties tab's field steps by 0.5; each step merges into one undo step.
- **A wrapped piece** is drawn curved round the body, where the export puts it (`TDrape.ItemPoints`).
  - It is cut into bands 20 mm across the wrap (`WrapBands`), each a face facing out from the body, so it shades and sorts as the body does.
  - Only the piece's own edges are drawn. An edge lying on a cut is drawn once, in the band its inside is in.
  - Seam lines and attached edges follow the curve.
- **Gestures:** dragging the background turns the view, the middle button pans, the wheel zooms. Dragging a piece moves it across the view (Shift towards or away); with the modifier a sideways drag takes it round the body, facing out; a right-button drag turns it (Shift in 15° steps). Right-drag rather than Alt-drag, which Linux window managers take. Each drag is one undo step.
  - Dragging a piece in a zone places it freely, from where its zone put it, flat. Undo puts it back in the zone.
- Undo keeps the file's text before each change. The app keeps its tab as `drapeTab`, its recent files under `drape`, and listens on the apps' link as kind `drape`. **File → Drape…** in the design app (Ctrl+D) works as Publish… does, showing the pattern's `.sdrape` in a drape window already open or starting one.

## The mesher

`Sloper.Core.Mesher` (our own: Clipper2's triangulation does not compile with FPC 3.2.2). Cloth simulation needs even, well-shaped triangles, so a piece's seam line (opened on a fold) is resampled at an even spacing, 10 mm by default, keeping corners over 20° and any point the caller pins. A step that strays from the curve by more than 0.5 mm (`MESH_TOLERANCE`) is divided again, so a tight sleeve cap or neckline keeps its shape without a finer mesh everywhere; the inside is a hexagonal grid at the same spacing. Points are triangulated by Delaunay's rule (Bowyer-Watson), outline edges the triangulation misses are split until they appear, so the outline is kept exactly, and three rounds of smoothing follow, never folding a triangle. The outline's points come first in the mesh, so an exporter finds them by index. Triangles run anticlockwise on screen, facing the right side out once placed.

## Seam pairing

`MeshDrape` (`Sloper.Core.DrapeMesh`) meshes every placed copy with its seams' points pinned, and lists the vertex pairs to sew.

- A side's edges are taken in the order the seam runs (`TSeamObject.Walk`, see [Seams](design-app.md#seams)), however they are listed.
- Both sides get points at the same fractions of their lengths, so ease is spread evenly. Every edge end is a break; between breaks points are no further apart than the spacing on the longer side. A dart pairs from the apex out.
- A step that strays by more than the mesher's tolerance on either side is divided on both, at the same fractions, so a tight sleeve cap and its armhole stay paired point for point.
- **Which copies sew together goes by placement:** each copy of the piece with the most on the seam takes the nearest unused copy of each other piece, so left sews to left however they were placed, and when there are too few, the copy left open is the one furthest away. A piece on both sides of a seam may sew a copy to itself (a dart, a sleeve's underarm) unless the sides share an edge (a centre back on a mirrored pair).
- A copy without a partner is a problem ("seam … is left open on a copy of …"). `DrapeSeamProblems` finds these without meshing, so the Problems tab lists them after every change.

## The export

`Sloper.Output.DrapeExport` writes three files beside the scene file, by default named after the drape: `NAME.blender.json`, `NAME.pieces.obj` and `NAME.body.obj`, plus a copy of the script as `NAME.blender.py`.

- **The scene** (format `blender`, with a schema, read by no app) names the OBJ files, lists each placed copy as an object (name, source, piece, copy, mirrored, material, colour, fabric, vertex count, `position`, `rotation`, `grain`, `attached` vertices) and each seam's vertex pairs.
  - `grain` is the copy's grain direction (`FitGrain`), length 1, in its own frame as its vertices are, so the script turns it with the copy. A mirrored copy's grain is mirrored too.
- **The scene's `hash`** is SHA-1 of the scene without its hash and `draftHash`, and of both OBJ files, as 40 lowercase hex digits with no `0x`. Readers compare it as text, exactly.
  - The same drape exports with the same hash. A change to a mesh, a placement, a seam or the body gives a new one, even when the vertex counts stay the same.
  - It ties a draped result to the meshes it was draped from.
- **`draftHash`** is the hash the export would have as placed: no starts from a result and 40 sewing frames. It is the same as `hash` for an ordinary export.
  - The fit checks the drape as it is now against it, so a drape started from a result still has its fit read (Reading the result).
- **`sewingFrames`**, the frames sewn before gravity comes on: 40, or 10 when the drape starts from the last result, as its seams are sewn already. The script takes it unless given `--sewing-frames`.
- **Each piece is in its own frame**, its anchor at the origin, so the placement sets the Blender object's `location` and `rotation_euler` unchanged and the piece can be moved in Blender as in the app. A mirrored copy's mesh is mirrored and its triangles reversed.
- The OBJ files are in mm with Blender's axes, imported with forward Y and up Z; vertices are in the mesher's order, which Blender's importer keeps per object, so the pairs hold. Texture coordinates are the piece's frame in metres, so a fabric photo can be laid on at real scale. Object names have control characters made spaces, so a file name cannot add lines to the OBJ.
- Unplaced copies and open seams are warnings; the files are still written.

## The Blender script

`data/blender/drape.py`, one fixed script rather than text generated per export, written for Blender 5.2.

- It imports the pieces and body, and builds **one cloth object per source** from the pieces as placed, with a loose edge per sewn pair, since Blender's sewing springs act only within one mesh; each piece keeps a vertex group, its UVs and a material of its colour. Several sources (a top and a skirt) also collide with each other.
- **Sewing goes first, without gravity:** gravity is keyed 0 for the scene's `sewingFrames` (40 by default) and 1 after, up to 120, as pieces with gravity from the start slid off before they were sewn. The frames are baked, so the saved `NAME.blend` opens at its last frame.
- **Fabrics.** Each material's fabric has its cloth settings in the script (mass, tension, shear, bending, from Blender's presets), so the numbers live with the simulator they are for. Blender's stiffness can vary per vertex but its mass cannot, so each stiffness is the least of the cloth's fabrics with a vertex group raising it to the most, and the mass is the average. A strengthened copy's stiffnesses are its fabric's times its factor before the least and the most are found, so the most can be a strengthened copy's, and every other vertex's weight is scaled down from it.
- **Curved copies.** A copy marked `curved` starts where its OBJ vertices are, its mesh's `Basis`, and rests flat: a `Flat` shape key made from its UVs is the cloth's rest shape key. A pass-through geometry nodes modifier before the cloth is needed for Blender to use it (bug #115321).
  - A wrapped copy is curved round the body. A copy re-draped from the last result starts where that drape left it.
- **Attachments.** An attached edge's vertices go in an `Attached` group; on a body a Shrinkwrap puts them on its surface first, so a waist stays on the hips while the rest falls. With no body they are pinned where placed, so a bag hangs from its top. An attached edge cannot move, so it is placed where it sits once sewn.
- **Frozen copies.** The cloth's pin group is `Pinned`: the attached vertices and every vertex of a frozen copy, which so stays where it starts. `Attached` alone drives the Shrinkwrap, so frozen vertices are not pulled onto the body.
  - A source whose copies are all frozen gets no cloth, only a Collision modifier, so another source drapes over it and no time goes on simulating it. Its frames have nothing to bake.
- Progress lines start `OpenSloper:`. It refuses a scene of another format or a newer version. Options after `--` include `--frames`, `--sewing-frames`, `--mass`, `--quality`, `--sewing-force`, `--output`, `--no-simulate` and `--result`.
- **The result.** With `--result`, after the last frame and before saving, it writes `NAME.result.json` beside the scene, for the fit maps.
  - Format `blender-result`, version 1, `units` mm, the scene's `hash`, the last `frame`, and `objects`: each object's `name` and `vertices`.
  - Objects are in the scene's order, which is the pieces' OBJ's. Vertices are in the OBJ's order within each object, as `[x, y, z]` in mm with Blender's axes, to 0.01 mm.
  - Any older result is deleted when the run starts, and the new one is written to a `.part` file and renamed. A failed run never leaves a stale result, and a reader never sees half a file.
  - `RunBlender` always passes `--result`, so Drape in Blender… and `opensloper-cli drape --run` both write it.
- **The fit maps on the cloth.** After the last frame, the script works out the maps as `Sloper.Core.DrapeFit` does, and stores them on each cloth object, so they can be seen in Blender.
  - It works them out itself, in Python, rather than OpenSloper running Blender again to store them. One run is quicker, and the script already holds the drafted and draped shapes.
    - Stretch uses the same F = Ds·Dm⁻¹: the cloth's base mesh is the drafted piece, turned and moved, and the draped one is the last frame.
    - Ease is the signed distance to the body from Blender's `BVHTree`, signed by the nearest face's normal. It can differ from OpenSloper's only where a point is nearest an edge or corner of the body and inside it.
    - A test, where Blender is installed, checks the stored maps against OpenSloper's on the same drape, allowing for the result's rounding.
  - The attributes:
    - `Stretch`, a colour on face corners, so each triangle is one colour: white as drafted, red from 20% stretch, blue from 10% compression, whichever is further along. It is the active colour attribute.
    - `Ease`, a colour on points: red at 0 mm or inside the body, yellow at 10 mm, green from 30 mm. Not written without a body.
    - `stretch`, `stretch_along` and `stretch_across` the grain, in percent on faces, and `ease`, in mm on points, for shaders and scripts.
  - Colours are on points and face corners because those are what the viewport's Color: Attribute shows. The ranges are constants in the script until fabrics get a stretch limit.
  - They are stored after the frames are baked, as changing the mesh before would throw the simulated frames away.
- **Reading the result** (`Sloper.Core.DrapeFit`). It reads the result and works out two fit maps for each copy.
  - The result file has a schema and limits, as the drape file does: at most 5000 objects, 200,000 vertices an object, 256 MB, and coordinates within 1,000,000 mm (`DRAPE_MAX_NUMBER`).
  - A result is refused unless its hash is the current export's, and its objects and their vertices are as many as the export's. It is never shown on the wrong mesh.
  - The caller passes in the flat meshes (`MeshDrape`) and the export's hash (`DrapeExportHash`). So the core never reads the OBJ files or uses the output units.
  - **Stretch, for each triangle.** The drafted triangle is compared with the draped one.
    - F = Ds·Dm⁻¹, where Dm holds the drafted edges (2×2) and Ds the draped ones (3×2).
    - The largest and smallest principal stretches are the square roots of the eigenvalues of FᵀF. Below 1 is compression.
    - Stretch along and across the grain is |F·g| and |F·g⊥|.
    - g is the grainline's direction in the drafted frame. A piece with no grainline has its grain straight up the page, as layouts take it. A mirrored copy needs nothing more, since a mirror keeps lengths.
    - A triangle with no area as drafted counts as unstretched.
  - **Ease, for each vertex.** The distance to the body, negative inside it.
    - The nearest point on the body's triangles, found through a grid of cells, about 32 along the body's longest side.
    - The sign comes from the nearest triangle's outward normal. Where several triangles are as near (an edge or corner), the one the vertex is most squarely in front of or behind decides.
    - A drape with no body has no ease.
  - **The summary, for each copy** (`SummarizeCopyFit`). Stretch is the largest principal stretch.
    - Stretch over 95% of the area: the least stretch that 95% of the drafted area is at or below, each triangle weighted by its area.
    - The most stretch, placed at its triangle's middle, and the least ease, at its vertex.
    - Each is placed by the nearest seam or edge (`NearestSeamOrEdge`): the piece's outline edge nearest the point, by the seam it is sewn in, else by the edge's own name, with the distance.
    - On a fold, the half opened out mirrors the piece, so the point is measured from across the fold too.
  - **From the files** (`DrapeFitReport`, in `Sloper.Output.DrapeExport`). It reads the spacing from the scene file, makes the export again in memory at that spacing, works out its hash as placed, and loads the result beside the scene.
    - The hash as placed must be the scene's `draftHash`, and the result's hash the scene's `hash`. So the fit reads a drape however it started.
    - The summary's text (`DrapeFitFrameText`, `DrapeFitCopyLines`) and JSON (`DrapeFitJSON`) are there too, so the CLI, the Fit tab and the API say the same.
    - The JSON gives each copy's `index`, as the drape server's tools number placed pieces.
  - **The Fit tab** in the drape app shows the summary: a line with the frame, then a group for each copy with its stretch and ease lines.
    - Clicking a copy selects its piece.
    - It is read after Drape in Blender… (which then opens the tab when Blender saved), when a drape is opened, new or reloaded, and when the watch timer sees the result file change, so a run from the CLI shows too.
    - With no saved drape, no export or no matching result, it shows the reason instead.
    - It is not read again on every edit: the hash no longer matches after one. Instead a bold note says the drape has changed since, while the drape's text differs from when it was read, or a pattern has been reloaded since. Undo back to it and the note goes.
    - Numbers only, no warnings: what strain is too tight is still an open question.
  - **View → Fit Map** in the design app lays a fit map over the pieces as drafted, desktop only, as the drape app is.
    - A submenu: Off, Stretch, Ease. The colours are the drape script's (`StretchColour`, `EaseColour` in `Sloper.Core.DrapeFit`; a test checks the script's constants), with a legend in the canvas's corner. Ease without a body draws nothing.
    - `PatternFitMap` (`Sloper.Output.DrapeExport`) reads the pattern's own drape, `NAME.sdrape` beside it (as File → Drape… opens), through `DrapeFitReport`. It keeps the copies of this pattern's pieces. For a piece cut more than once it takes the copy with the highest stretch over 95%. The status bar names the copies drawn.
    - `CopyFitMap` (`Sloper.Core.DrapeFit`) gives each copy's triangles as drafted, with their stretch and the ease at each corner. A piece on a fold was meshed opened out, so each triangle is cut at the fold line and the half drafted is kept, the ease along a cut edge in proportion.
    - The design app reads it when Fit Map is chosen, then on its one-second watch whenever the age of the pattern file, its measurements, the drape file or the result changes, or of any file the map was last read from (`TFitMap.Files`): the drape's other patterns and their measurements, the body's measurements and the scene. A failure (no drape, no result, another export) is a status message, and the map and legend go.
    - The map is of the saved pattern. The pieces are matched by key, so unsaved edits move the outline but not the map.
    - Drawn in place of the piece fills, under the lines, opaque: stretch one colour a triangle, ease shaded between corners.
  - **`fit_summary`**, a read-only drape server method, gives the JSON of `drape --fit --json`. It is refused, with the same messages, when the drape is not saved or there is no matching result; a message names the file without its folder.
  - **`opensloper-cli drape DRAPE --fit`** prints the summary.
    - Alone, it reads the last export's result and writes nothing. `--spacing` is refused, as the scene file gives it.
    - With `--run`, it prints once Blender has finished.
    - `--json` prints it as JSON, stretch in percent and ease in mm. It is refused with `--run`, as Blender's progress is printed too.
    - No export, no result, or a result of another export: a message saying to drape it in Blender, and exit code 1.
- **The fit view file** (#451), for the web drape viewer. It holds what is needed to look at a drape's fit, already worked out, and no pattern.
  - `NAME.fitview.json`, format `fit-view`, with a schema and limits as the result has: 256 MB, at most 5000 copies, 200,000 vertices a copy, and numbers within `DRAPE_MAX_NUMBER`.
  - Top level: the drape's `name`, the result's `frame`, and `units` mm.
  - Each copy: its `name` and material `color`; its draped `vertices` (as the result gives them); its flat `points` as drafted (the mesh, a fold piece opened out); its `triangles`, indexes into both; the `stretch` of each triangle, largest and smallest; the `ease` at each vertex, left out without a body; and its `summary`, the Fit tab's lines as text.
  - Meshes are flat lists of numbers, three to a vertex or triangle, two to a flat point or a triangle's stretch, so they read straight into WebGL's buffers. Each list is one line: a fine mesh has millions of numbers, too many for `JSONToText`'s one a line.
  - Coordinates and ease are to a hundredth of a mm, stretch to four decimals (`FitViewToText`, `ReadFitView` in `Sloper.Core.FitView`). The reader checks every count and index, as well as the schema's limits.
  - `body`: the body's `vertices` and `triangles`, in the same frame. Left out when the drape has no body, or when asked to, as a body made from a client's measurements is personal.
  - It holds no formulas, patterns or measurement values.
  - Written from `DrapeFitReport`, so it is refused, with the same messages, when there is no matching result.
  - **The drape app**: File → Export Fit View…, enabled while the Fit tab shows a result and the drape is as it was then (no bold note). It offers `NAME.fitview.json` beside the drape (`DrapeFitViewFile`); a name typed without the double extension gets it. First it asks whether to include the body, when there is one: Include, Leave Out or Cancel. The status bar names the file written. A drape in cloud storage has **Save fit view…** in the Cloud tab too ([Web version](web-version.md#cloud-files-in-the-desktop-apps)).
  - **`opensloper-cli drape DRAPE --fit-view=FILE`** writes it from the last result, as `--fit` reads it; `--without-body` leaves the body out.
  - Read by the web drape viewer ([Web version](web-version.md)), and checked by `opensloper-cli validate`.
- **Re-draping from the last result** (`Sloper.Core.DrapeRestart`, #202). After a change, each new vertex starts where the old drape put the same place of the fabric.
  - The old export and the new are described alike (`TRestartExport`): each copy's source, piece and copy, its flat mesh in the piece's own frame (anchor at the origin, a mirrored copy mirrored, as the OBJ's UVs give it), and which copies each seam sews.
  - `RestartStarts` matches the new copies to the old by source, piece and copy, not by order, and gives each new copy's starting vertices.
  - **Inside the old flat piece**, a new vertex takes its barycentric coordinates in the old triangle there, applied to that triangle's draped corners. A grid of cells, about two triangles each, finds the triangle.
  - **Outside it**, where the piece has grown, the vertex takes its coordinates in the nearest old triangle, extended rather than held to its edge. So 10 mm of growth starts 10 mm on along the draped cloth, not squashed onto the old edge. The grid is searched in rings outward until a whole ring is further than the nearest triangle found.
  - **Refused**, with what changed and that the drape starts from the placements: the result is not of the old export (the caller passes its hash, as for the fit), its objects or vertices are not the old export's, a copy was added or removed, or a seam sews other copies (either way round is the same).
  - As for the fit, the caller reads the old export's files and passes its hash, so the core needs no files or hashing.
  - A copy's rest shape stays its new flat mesh.
  - **The export** (`ExportDrapeFrom`, in `Sloper.Output.DrapeExport`) reads the last export before writing over it.
    - The old scene gives each object's source, piece, copy and vertex count, and the copies each seam sews, one for each two copies; the old pieces OBJ gives each object's UVs, back in mm, and triangles (`RestartExportFromTexts`).
    - The new export is described from the texts it writes, the same way, so both sides are rounded alike.
    - The starts become each copy's OBJ vertices, marked `curved` with no position or rotation, as a wrapped copy is. drape.py needs nothing new.
    - It sews for 10 frames, unless given other sewing frames.
    - When it cannot restart (no export, no result, or a refusal), the reason is a warning and the drape starts from the placements.
  - **`opensloper-cli drape DRAPE --from-result`**, with or without `--run`, prints that each piece starts where the last drape left it, or the warning. `--sewing-frames=N` sets the scene's sewing frames. Neither goes with `--fit` alone, which exports nothing.

Simulating takes a minute or more at the 10 mm spacing. Tests check the script's constants against the program's, the runner on a stand-in shell script, and a two-frame run where Blender is installed (CI has none), which also checks the result against the scene.

## Saving in another folder

The paths of the drape's patterns, their measurement files and the body's are worked out again from there (`TDrape.MoveTo`), in its undo steps too, so its files are still found. A drape kept in cloud storage has its files beside it: see [Cloud files in the desktop apps](web-version.md#cloud-files-in-the-desktop-apps).

## Running Blender

File → **Drape in Blender…** saves a drape with no file first, or one started for a pattern in cloud storage, writes the export with the Preferences' spacing, finds Blender and runs it in `Sloper.Drape.BlenderDialog`: a modal window whose thread runs `RunBlender` (`Sloper.Output.BlenderRun`), showing the step or "Simulating frame N of M". Cancel ends Blender. Done, it offers **Open in Blender**; failed, it shows Blender's last lines. Without Blender the files are still written and the app says where. The Blender program, spacing and frames are preferences, not drape file settings; the CLI keeps its own options and uses the preferred Blender only without `--blender`.

File → **Drape Again from Result** does the same from the last result (`ExportDrapeFrom`, Re-draping from the last result).

- It is enabled while the drape has pieces placed and a result beside its export, as the Fit tab's watch sees it.
- It checks first, writing nothing (`CanStartFromLastResult`). When the drape cannot start from the result, it asks whether to drape from the placements: **Drape** or **Cancel**. Cancel keeps the last export and result, and so the Fit tab.
- Restarted, the status bar says each piece starts where the last drape left it. It is cleared when a drape starts.

**Security.** Running Blender runs Python, so what is run must not come from a drape's folder, which may be downloaded or shared.

- Blender is started from an argument list, never a shell; nothing from a drape or pattern goes into it but the scene's path and the frame count. `--factory-startup` leaves the user's add-ons and startup file out.
- **It runs the program's own script** (`TAppPaths.BlenderScriptFile`) with `--scene`, never the `NAME.blender.py` copy, which is for running by hand and which anyone who can write to the folder could change. Blender 5.2 puts neither the script's folder, the current folder nor `PYTHONPATH` on `sys.path`, so a module planted beside a drape is not imported.
- **Finding Blender never looks in the current folder** nor in a relative folder on the path (FPC's `ExeSearch` looks in the current folder first on Windows). A configured name is looked for on the path; a configured path is taken as given.
- **The script reads only the scene's folder**, taking the meshes by file name alone; it uses no `eval`, `exec` or `pickle`.
- **Open in Blender** passes `--disable-autoexec`, so no Python in the `.blend` runs.
- The Claude tab and the Automation API cannot run Blender, set the Blender program or write the script.
