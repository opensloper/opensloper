# Design app

Part of the [OpenSloper design](../opensloper-design-document.md). `opensloper-design` drafts patterns. The user pages (Design) and the generated reference pages describe it as used; this file keeps the decisions.

## Evaluator

`Sloper.Core.Evaluator` turns definitions into coordinates in dependency order and records why anything fails instead of crashing.

**Graph.** Measurements (`@key`), variables and draft objects (by ID) are nodes. A node depends on its direct inputs and every reference in its formulas. Nodes are sorted topologically (Kahn's algorithm) and evaluated in order. Patterns are small, so `Evaluate` rebuilds and recomputes everything on every change.

**Cycles.** `TPattern.SetFormula` refuses an edit that would make a cycle, naming both nodes. A loaded file can still hold one: nodes on it become errors and their readers are blocked, told apart in one pass (`TEvaluator.MarkCycles`, Tarjan's algorithm with its own stacks). Graph walks use explicit lists rather than recursion, since a file can make a chain as long as it likes.

| State | Meaning | Example | Display |
| --- | --- | --- | --- |
| Valid | Computed fine |  | Normal |
| Error | Formula problem | Unknown name, divide by zero, a measurement the set lacks | Red, message on hover |
| Invalid | Geometry impossible | Parallel lines, a distance past the end of a curve | Red, message on hover |
| Blocked | An input failed | Depends on an invalid point | Faded orange, "blocked by point C" |

Each node keeps its last good value, drawn ghosted while it fails, so the drawing has no sudden holes. A math error inside one node (an overflow as cm becomes mm) makes that node invalid and never ends the evaluation.

**Editing API.** `TPattern` (`Add…`, `SetFormula`, `Rename`, `Delete`) reports refusals in `LastError`, `LastErrorField` and `LastErrorPos`; `Delete` is refused while others use the object; `Sloper.Core.DeleteInUse` deletes them too, or detaches them. `TPattern` is the one entry point; operations that rework existing objects live in their own units behind its methods (`Sloper.Core.TypeChange`, `Sloper.Core.PointMerge`, through a small editing kernel at the end of the class), and the materials are a `TPatternMaterials`. Operations that make new objects stay in `TPattern`.

**Edges as segments.** Every edge keeps its geometry as straight or cubic segments, so length, positions along it, splitting and crossings work the same for every kind. An extended edge adds a ray off each end along its tangent. Curve–line crossings solve the cubic; curve–circle splits the curve where its distance from the centre turns; curve–curve halves both while near enough to meet, down to 0.0001 mm.

## Names and IDs

References are stored as IDs and shown as names, so renaming changes one field and never breaks a formula.

**Formulas.** The user types names (`Line_A_B.length + @waist/4 + #ease`) with completion; on commit the ID form is stored (`{12}.length + @waist/4 + {3}`). Unknown names are refused as typed.

**IDs** are positive integers from one counter per pattern, shared by every kind of object. The counter is saved as `nextId` and only goes up, so an ID is never reused, not after delete, undo, save or reopen; layouts and drapes refer to pieces by ID, and a reused one would quietly put another piece in its place. IDs are read as 32-bit integers up to `JSON_MAX_ID`; only a file made to sit at that limit gets the lowest free ID for a new object. Pasted and imported objects get fresh IDs. UUIDs were rejected: only needed across files, and they would make formulas long and unreadable. Measurements are referred to by key, so any file with the same keys works.

**Name rules:** letters, digits and underscore, not starting with a digit (dashes and dots clash with formulas); names of functions and `PI` reserved, except as measurement keys; case kept but compared case-insensitively; unique per namespace (draft objects, `#` variables, `@` measurements, materials). Automatic names count like spreadsheet columns (`A` … `Z`, `AA` …) and never contain digits, so a trailing number always means a copy. An edge is named after its ends (`Line_A_B`) unless named. Clashes from paste or import append the next free number (`A` → `A2`, a copy of `A2` is `A3`) and are reported. Undo and redo never fail or prompt.

**A new function takes a name away**, so a file may hold a name that is now reserved.

- It is renamed as the pattern opens, to the next free number, as a copy is: `round` becomes `round2`. This is done to the file's data before anything is built, so a later `round2` in the file keeps its name.
- Formulas hold IDs, so they keep working. The file changes only when it is saved.
- `TPattern.Renamed` lists the names. The Design apps show them as the pattern opens, and `opensloper-cli check`, the API's `open` and importing variables report them. Publish and Drape only read the pattern, so they say nothing.
- A copy's number skips a function's name too: the copy of `atan` is `atan3`.
- A measurement key may be a function's name. It is always written with `@`, so `@round` cannot be taken for `round(...)`, and renaming it would break other patterns that use the file.

A pattern keeps its objects by name (`Sloper.Core.NameIndex`), so a name is found, and the next free number given, without going through every object. Each object keeps its own name there up to date (`TDraftObject.Name`), so code that sets a name has nothing else to do.

## Formula engine

A small recursive-descent parser of our own (`Sloper.Core.Formula`, on `Sloper.Core.FormulaLexer`): our syntax is small enough that it is less code than wrapping TFPExpressionParser, whose error positions, accepted syntax and exceptions did not fit.

**Syntax.** Numbers with `.` and an optional unit (`2in`), `+ - * /`, `^` (right-associative, tighter than unary minus, so `-2^2 = -4`), brackets, comparisons and conditions, the constant `PI` (in any letter case), the functions on the generated Formula functions page, and references `@measurement`, `#variable`, `Object.property`, `Repeat[index].property`. Angles are degrees.

**Points in formulas.** `distance(A, B)` and `direction(A, B)` are the only functions that take points (`POINT_FUNCTIONS`).

- A point is named alone there, and stored as `{12}` with no property. Anywhere else a name with no property is an error, and `{12}` is a variable.
- It is a reference of its own kind, `rkPoint`, so order, circles, renaming, merging and pasting work as for a property.
- `direction` is 0 to 360, as a line's `.angle` is. Two points in the same place are an error.
- When a point is deleted and what reads it is kept, the whole call becomes its value, not the point alone.

**Rounding.** `round`, `floor`, `ceil`, `mod` and `sign` count a value within `COMPARE_TOLERANCE` of a whole number as that number, as comparisons do. A worked-out length of 79.9999999999 so holds ten eights, not nine. `round` goes half away from zero, and its step must be above 0. `mod` has the divisor's sign, so an angle wraps to 0–360.

**Conditions** are written as Seamly2D writes them, `@hip > 100 ? 3 : 2`, with `<` `>` `<=` `>=` `==` `!=` `&&` `||`.

- They bind looser than `+`, in C's order: `? :`, then `||`, `&&`, and the comparisons.
- A comparison gives 1 or 0, and anything but 0 counts as true.
- Values within `COMPARE_TOLERANCE` (0.000001) are equal for every comparison, so exactly one of `<`, `==` and `>` holds.
- `1 < x < 3` is refused: it would compare 3 with the answer to `1 < x`.
- Only the value chosen is worked out. Every part still counts as read, for the order of evaluation and for cycles, so an object with an error in the part not chosen still blocks the formula.
- A comparison or condition whose value is not a finite number is an error, as it would otherwise pass for false.
- Code that adds to a formula's text puts it through `FormulaTerm`, which brackets a condition, so the whole value changes and not one choice.

**Failures are states.** A parse error gives a message and position in the text as typed; evaluation errors set `ErrorMessage` and `ErrorPos`. FPU exceptions are masked and infinite or NaN results become errors. A formula that fails to parse keeps its text.

**Depth is limited** to 256 levels (`MAX_FORMULA_DEPTH`), since the parser, evaluation and freeing recurse and a crafted file could otherwise overflow the stack.

## Pattern units

**A pattern has one unit, mm, cm or inches, and every number in its formulas is in that unit.** In an inch pattern `@waist/4 + 1` adds one inch. The unit is the file's `units`, taken from Preferences when the pattern is made.

**Formulas are worked out in the pattern unit.** Every length a formula reads arrives in it: measurements (stored in mm, converted as read), variables and properties such as `.length`. Angles are never converted. Where a result becomes geometry it is scaled to mm, so **geometry, computed state, the canvas and every export stay in mm**. In code, the context's `LengthScale` converts lengths as read, and length fields are read with `EvalLength`.

**What the user sees.** Properties, status bar, rulers, grid, read-outs and drag rounding (0.1 mm, 0.1 cm, 0.01 in) use the pattern unit, and new objects start at round values per unit (`STARTING_LENGTHS`). In the Automation API formulas are in the pattern unit and reported positions in mm. The Measurements tab stays in mm, since it edits the measurement file.

**Unit suffixes.** `400mm`, `1.5cm` or `2in` keep their meaning in any pattern and are never rewritten by a conversion. **A unit where none belongs is refused** (`Sloper.Core.UnitCheck`): a suffixed length in an angle or plain-number field (`45mm`), inside `sin` and the like, added to or compared with a plain number, or as one choice of a condition whose other is a plain number. A formula's power of length is worked out from what is certain (suffixed numbers, measurements, length properties); only formulas with a suffix are judged, and loading a file does not check.

**Converting a pattern** (Tools → Convert Pattern Units…, `Sloper.Core.UnitConvert`) rewrites only lengths (`400` mm → `15.75` in), so each plain number's power of length must be known: the field fixes the result's power (`FieldUnitKind`), and the expression tree gives linear equations between the unknowns, solved by Gauss–Jordan elimination. Numbers still open (`400 * 2` in a length field) are listed for the user to choose; the rows, their captions and what the marks settle are `Sloper.Editor.UnitChoice`'s, shared with the web. A number in a comparison keeps enough decimals to compare as before (`@hip > 100` cm becomes `39.370079` in, not `39.37`), so a measurement exactly on the limit stays on its side. A limit held in a variable is rounded as other lengths are. One undo step; geometry moves only by rounding.

## Operations

Nine point operations and the edge types cover bodice, skirt and trouser blocks; circles, arcs, rounded corners and offset edges were added for accessories. Many of Valentina's ~30 tools become special cases once formulas read properties such as `{4}.angle`. Every operation, its members and properties are on the generated Operations and objects page, from `Sloper.Core.OperationInfo`, which tests hold to the code.

**Round Corner** keeps the closed-form construction for two straight edges. When a curve is involved, the engine starts with the corner's end tangents and searches for an intersection of the two inward offsets at the requested radius. Contact must be within both edges. The arc splits the edges at those contacts and the existing piece, seam and notch handling takes over.

**Conventions:**

- Geometry in mm, formula numbers in the pattern unit.
- x right and y down, as on screen and in Valentina and Seamly2D. Angles in degrees, 0° right, positive anticlockwise on screen, so 90° points up. PDF and DXF, which are y up, flip on export.
- Points read `.x`, `.y`; every edge `.length`, `.angle1` (start handle) and `.angle2` (end handle, pointing back); straight edges also `.angle`. A curve path's nodes have `.node2.angle`, `.node2.lengthIn` and `.node2.lengthOut`, numbered from 1, those its node has as fields (#245). Every inner node also has `.node2.angleIn`: a corner's own field, else its angle. An angle is read from 0 up to 360.
- Curve handles are formulas (`length1 = @neck/6`). A curve path shares one tangent per node, keeping joins smooth. Shift+click with the Curve tool carries the curve on through the next point (`TPattern.ExtendCurve`), keeping the edge's ID.

**Crossings.** `extend` runs an edge on past its ends, so construction lines are not needed just to find a crossing. `pick` stores which crossing, counted along the first edge, so the result stays the same crossing when measurements change.

**Split edge** makes two parametric parts for dart rotation and slash-and-spread; the source becomes construction, and pieces and seams that used it take the parts in the same step (`TPattern.FollowSplit`).

**Repeat.** N evenly spaced points between two points or along an edge, for buttons, pleats and notch rows. `count` is a formula, so the points are virtual: only the repeat is stored, its points named `Btn[1]` … `Btn[6]`. A point gets an ID the first time something uses it (`TPattern.UsePoint`), recorded against its index in `points[]`, so it keeps that ID when the count changes; references to indices that disappear become errors, and come back when the count rises.

## Transforms

One operation that makes parametric copies of points and edges, so rotated, mirrored or moved copies follow measurement changes: dart rotation, slash and spread, mirroring a half, moving a section aside to develop it. Rotate turns about a pivot by a formula angle; Mirror reflects in a straight edge, two points, or a point and an angle; Move shifts and can turn.

- **Copies are real objects**, with IDs and names made once (`A_r1`), recording source and transform. Their geometry is computed, so dragging one changes its transform instead (below), and they can be inputs to anything. A copy transforms its source's segments exactly. Pieces are not copied: clicking inside a copied outline makes a new piece.
- **In the graph** the transform works out one `TAffine2`, and each copy depends on the transform and its own source, so a failing source blocks only its copy.
- **Behaviour.** One undo step. A source cannot be deleted while copied; deleting a transform takes its copies unless something else uses them. Cut on fold is a piece property applied at output; Mirror is for geometry the draft needs.
- **Placing on the canvas** (#49, `Sloper.Editor.TransformPlace`). Tools → Transform has Rotate Copy, Mirror Copy and Move Copy, placed by clicks with a dashed ghost of the copies following the pointer. Nothing changes until the last click.
  - The gesture so far is a `TTransformPlace` the canvas keeps; `TransformAim` gives the ghost, the snap mark and the status text, and `TransformClick` picks or makes. The web passes it back on each call (`editor_transform_aim`, `editor_transform_click`), as the seam tool does its sides.
  - Rotate: the pivot, then the sources' bounding-box centre turns to face the pointer. It snaps, within the snap radius at the pointer, to the turn that puts a copied point on the line from the pivot to another point, or a copied straight edge along another; a point wins a tie. Otherwise whole degrees, 15 with Shift.
  - Move: a base (`FindSnap`), then the target. Point onto point writes `dx` and `dy` as formulas of both (`C.x - B.x`), names allowing; otherwise rounded numbers. The base clicked again puts the copies beside the sources (`MoveAsideText`).
  - Mirror: a straight edge, or two points; the ghost follows the pointer after the first point.
  - Ctrl (Cmd on macOS) turns snapping off. The undo step is named after the command.
- **Changing one by dragging a copy** (#287, `TTransformDrag` in the same unit). Pressing a copy, a point or an edge, and dragging changes its transform, with the same ghost and snapping. Nothing changes until the drop, one undo step ("Change Rotate_1"); Escape cancels.
  - Rotate: the angle turns by as much as the pointer turns about the pivot, snapping as when placing. What follows the transform, its own copies among them, is left out of the snapping.
  - Move: the offset follows the pointer, the copy snapping with `FindSnap`, but not to what follows the transform. A point copy dropped onto a point writes formulas of both, as when placing, unless the move is polar or turns. A polar move gets its length and angle.
  - Mirror: only one in a line through a point at an angle. The line turns half as far as the pointer, in whole degrees or 15. One in an edge or two points is refused: its axis places it.
  - Refused while a field it sets holds a formula, or the copy or transform is locked; the status bar says why. Ctrl does not keep formulas here: it turns snapping off.
  - The web calls `editor_drag_begin` with `transform`, `x` and `y` (the press), then `editor_drag_to` with `noSnap` and `coarse`, answering as `editor_transform_aim`.
- **Separating front and back**: draft them overlapping, Move Copy the back's outline aside, make the back-only originals construction and click inside each outline. A measurement change moves both, and the overlapped draft stays the master.

Code: `Sloper.Core.Transform` (`TTransformObject`, `TPointCopy`, `TEdgeCopy`).

## One canvas

A pattern is one drafting area, drawn in pattern order with pieces under edges and edges under points. There are no drafts or layers (an older file's `drafts` and `layer` are passed over): they added rules for little use, and front and back share points and lines that would have to belong to one layer. Isolating, hiding and stacking pieces cover what layers were wanted for.

**One garment or product per file.** Garments that share no geometry are separate files, brought together in the publish and drape apps. Pieces whose geometry depends on each other (a sleeve cap from the armhole) stay in one file. References between files are not planned: they would need a dependency graph across files and IDs unique beyond one file.

**View state is kept out of undo.** Zoom, centre, hidden roles, hidden annotations and the piece view options are saved in the pattern's `view` but left out of undo snapshots and the modified flag.

## Drafting experience

**What a point is placed from** (issue #116) shows in the Properties tab after its name, as read-only rows: an offset's base, the edge a point lies along and the end it is measured from, a between point's two points, a crossing's edges, a compass step's centre and edge, a projection's point and edge, a corner end's arc, a repeat point's repeat and a copy's source. `PointInputs` in `Sloper.Editor.PropertyRows` lists them for both editors.

**Re-pointing with the Point tool** (issue #115). A drag from a free or offset point with the Point tool places it from where it is dropped, through `ConvertPointSelection`, so it stays put and is one undo step.

- **From in Properties.** An offset point's From row is a box of the points it can be placed from (`OffsetBaseKeys` in `Sloper.Editor.PropertyRows`): every point but itself and those that read it. Choosing one (`SetOffsetBaseStep`, row `base`) converts it to an offset from that point with the mode it has, so it stays put, as one undo step. Both apps, the web through `editor_property_set`.

- On another point it becomes an offset across and down from that point. Dropped in open space level with or square to a point, it becomes an offset from that point too (#365). In open space lined up with no point, a free point. Formulas it had become numbers, as with Change To.
- An edge, a crossing, the point itself, other point types, and a point placed from the dragged one are refused or ignored, with the reason in the status bar.
- `RebasePointStep` and `RebaseDescription` in `Sloper.Editor.ToolEdits` decide it for both editors: the desktop canvas's `cmToolDrag` mode hands the drag to the tool (`Holds`, `Release`); the web canvas's `toolDragging` mode does the same (`dragStart`, `dragMove`, `dragEnd`) through `editor_rebase_snap` and `editor_rebase_point`. A press that moves without starting on a point stays a click, as before.

**Changing a point's type** (issue #81, `TPattern.ConvertPoint` in `Sloper.Core.TypeChange`). Snapping still decides the type when a point is made; changing it afterwards is a correction, offered only where the design allows it. A point can become a free point, an offset (across and down from a point), a point along an edge, between two points, a crossing of two edges, a compass step onto an edge, two compass steps or a projection onto an edge, reading the inputs `POINT_CONVERSION_INPUTS` gives. It keeps its ID, name, marker and users, so nothing that reads it changes. Its numbers are plain, worked out from where it is now, so it stays put: lengths from the nearer end or the first point, as the Point tool measures, radii from the centres, a projection square to the edge when the point is the foot of the perpendicular and otherwise at the angle it lies at. Where the new type puts it on an edge, line, circle or crossing it moves to the nearest such place (a crossing beyond an edge's end only when nearer), and is refused beyond `MAX_CONVERT_MOVE` (10 mm). Formulas it had are replaced, so the formula suggestions can turn the numbers back into formulas. Refused for a repeat's points, copies and a rounded corner's ends, which belong to what made them; for inputs that read the point; and for the type and inputs it already has. In the apps the point is the first selected and the inputs the other selected points and edges, in selection order: Tools → Points → Change To on the desktop, the *Change to* box in the web Properties tab (`editor_convert_point`, the types from `editor_tables`), both through `ConvertPointSelection` in `Sloper.Editor.SelectionEdits`, one undo step whose status message says how far the point moved, that its formulas became numbers, and, for a free point while a size table is used, that it stays put in every size. The Automation API's `convert_point` names the type as the pattern file does and takes the inputs as `from`.

**An offset point's mode** (issue #146). The Properties tab's *Offset by* row (`offsetMode`, in `PropertyRows` after the inputs) switches an offset point between length and angle (`omPolar`) and across and down (`omCartesian`).
- It is `ConvertPoint` to an offset from the same base, with the mode, so the point keeps its ID, name and users, and stays put.
- Its formulas become plain numbers: a length in the pattern's unit and an angle to 0.01°, or across and down.
- One undo step, *Change offset*. Undo brings the formulas back.
- The API's `convert_point` takes `mode` (`polar` or `cartesian`, the default) for `offsetPoint`; the same mode from the same base is refused as already so.

**How a point along an edge or between points is measured** (issues #158 and #159). The Properties tab's *Measure by* row (`measureMode`) switches a point along an edge or between points between a length (`amLength`) and a ratio (`amRatio`). A point along an edge has a *Measured from* row too (`measureEnd`), a choice of the edge's start and end, each named by its point.
- It is `ConvertPoint` to the same type and inputs, with `TPointMeasureMode` and `TPointMeasureEnd`, so the point keeps its ID, name and users, and stays put.
- The new number comes from the formula's value, not from locating the point again, so a point on a self-crossing edge stays on the same stretch (`ReplanAlong`).
- It is a plain number: a length rounded as a drag rounds it, in the pattern's unit, or a ratio to four places (`RATIO_DECIMALS`). The other end gives the rest of the edge, or 1 − the ratio.
- A ratio needs a length above zero, and a point between points must lie between them.
- One undo step, *Change point measurement*. Undo brings the formula back.
- The API's `convert_point` takes `mode` (`length` or `ratio`) for `alongEdgePoint` and `betweenPoint`, and `end` (`start` or `end`) for `alongEdgePoint`. The same mode and end are refused as already so.

**Choosing the snap target** (issue #365). A spot can line up with several points, and the nearest wins. The snap ring lets the user pick another. It works with the Point tool, when placing a point and when re-pointing one by dragging. It works with the Line and Curve tools too, for each point they place (issue #372).

- **Candidates** (`SnapChoices` in `Sloper.Editor.Snap`), nearest first, so the first is what a plain click or drop gives:
  - Placing: the points a spot lines up with, level or square, when nothing nearer wins (a point, a crossing or an edge, as `FindSnap` orders them).
  - Dropping: the points on the spot, within the snap radius. With none, and no edge or crossing there, the points the spot lines up with.
  - A drop leaves out the dragged point and what `RebasePointStep` would refuse, such as a point placed from it.
  - At most eight; the nearest are kept.
  - A plain drop lands as `FindDropSnap` says: the first candidate, else what `FindSnap` finds, in open space where that lines up only with a point left out.
  - A line's end, given its start (Line and Curve tools): the points the spot lines up with, as for placing, and the start among them, first. The first is `FindLineEndSnap`'s.
    - The start comes first even when it is not a point yet: a line begun in open space can end level with its start. Its handle is labelled *the start*, as the status bar names it.
    - "Across and down from the start", what open space makes, is not a candidate. A spot lined up with one other point snaps to it, as now, and opens no ring.
  - A line's first click has no start, so it offers what placing does.
- **Opening the ring.** The user holds the button still on a spot with two or more candidates for `SNAP_RING_HOLD_MS` (400 ms): pressed there to place a point, or paused there while dragging one. A quick click or drop works as before.
  - The desktop Point, Line and Curve tools place a point when the button is let go, not pressed, so a hold can open the ring. The other tools are unchanged.
  - The hold, the ring and placing on release live in `TRingTool`, a `TSnapTool` that `TPointTool` and `TEdgeTool` build on. Each gives its candidates (`RingChoices`). The Point tool adds the drag, and what a drop makes. The shape, text and callout tools still act on press. The web's `SnapTool` already serves all three.
- **The ring.** Round the spot, one handle per candidate, each labelled with its point's name. The snap mark stays on the spot, drawn over the ring.
  - Each handle is on the side its point is on (`SnapRingAngles`): a point above has its handle at the top, one to the left on the left. So each handle points the way its guide runs.
  - Handles on the same side sit side by side round it, `SNAP_RING_SPACING` (45°) apart. Nearest first, each takes the free place nearest its side.
  - Points on the spot itself, for a drop onto several, have no side. Their handles are spread evenly, the first at the top.
  - Its size and hit areas are shared (`SnapRingHandle`, `SnapRingHandleAt`, `SnapRingLeft` in `Sloper.Editor.Snap`): radius `SNAP_RING_RADIUS` (56 px). The pointer is on the handle nearest in angle, within 45°, from half the radius out to one and a half, so it is easy to hit.
  - Desktop: the canvas's hold timer (`StartHold`, `HoldElapsed` in `Sloper.UI.CanvasTools`) and `TPatternPainter.DrawSnapRing`.
  - Web: `SnapTool` in `canvasTools.ts` times the hold itself, from the canvas's `press`, for the Point, Line and Curve tools. A Line or Curve press that moves is still a click, where it is let go. It draws with `drawSnapRing` in `patternPainter.ts`. `web/src/editor/snapRing.ts` copies the hit areas, and the engine gives each handle's `angle` and point `name` in `editor_snap_choices`.
  - The handle under the pointer lights. A line runs from the spot to its point, and the status bar says what letting go there makes.
  - Let go on a handle: that candidate. Let go anywhere else: the first, the nearest, as a plain click or drop. Escape: nothing is made or changed.
  - While dragging, moving the pointer more than twice the ring's radius from the spot closes it, and the drag goes on.
- **One candidate.** No ring. A drop lined up with one point re-links to it, as above.
- **Both apps.** The shared Pascal decides the candidates and what each makes. The web asks for them with `editor_snap_choices`. `editor_tool_click` and `editor_rebase_point` take the chosen point as `base`, refused when it is not a candidate of the spot.
  - For a line's end, `editor_snap_choices` takes `start`, the line's start as `editor_tool_click` gives it. A start in open space has no point, so its choice has no `id`.
  - A line's first click chosen in the ring sends `base` too. The web keeps it in the `start` group it sends with each later call, so the start stays the choice and is not snapped again to the nearest. A base no longer a choice there is refused.
  - `editor_tool_click` takes `base` for the `line` and `curve` tools too. Leaving it out gives the first candidate, which is the start whenever the spot lines up with it. So a start not yet a point needs no name.
- **Curve tool's Shift+click**, which carries the last curve on, works as before. Shift decides which edge the new end joins; the ring decides what the end is placed from.

The canvas feels like Inkscape, but every point records how it was placed relative to others. Inkscape itself was rejected as the drawing tool: it stores absolute coordinates.

**Snap-inferred operations.** The snap target decides the operation recorded: a point level with A at 250 mm becomes an offset from A with `250` ready to change to `@waist/4`; a crossing becomes an intersection; empty space a free point. This is construction-based, not constraint-based like FreeCAD's Sketcher, so no solver is needed. Snapping (`Sloper.Editor.Snap`) looks within 8 pixels, in order: a point, a crossing, a place on an edge, a spot level with or square to a point, else a free point. The status bar says what a click will make.

**Drafting with the Line and Curve tools** (issue #114). A whole outline can be drawn with the Line or Curve tool alone, without placing points first.

- The first click in open space makes a free point.
- A later click in open space makes an offset point across and down from the line's start, the point before (`LineEndSnap`, snap kind `offset`). The chain hangs together: moving the first point moves the outline.
- Clicks on a point, crossing or edge, or level with or square to the start, snap as above; level and square ones stay offsets by length and angle.
- Lining up with the start comes first, also while the start is still open space and not yet a point (`FindLineEndSnap`). So a line begun in open space can end level with its start, as an offset by length from it.
- A spot that lines up with the start and with other points opens the snap ring on a hold, to measure from another (see Choosing the snap target, issue #372). A quick click still takes the start.
- Each point reads the one before, so changing an offset moves every point after it. Detaching a deleted point in the middle places the next from the one before. Changing which point an offset is from is issue #115.

**Canvas** (`Sloper.UI.Canvas`, with the LCL-free `Sloper.Editor.View`, `Sloper.Editor.Scene`, `Sloper.UI.CanvasInput`, `Sloper.Core.Drag`):

- **Edits to the selection** (`Sloper.Editor.SelectionEdits`): each checks the selection fits, makes one undo step and returns what to select and show, so the rules are tested without the LCL.
- **Drawing** (`Sloper.UI.PatternPainter`) draws what it is handed and decides nothing. Outlines solid, construction thin, grey and dashed; errors red, blocked orange, failing objects faded at their last good result.
- **Selection.** Points win over edges, both over pieces; Shift adds; a box selects what is wholly inside.
- **Dragging** changes only plain-number fields, rounded to the unit's step: a point with one field a formula moves along its other field only (`PartialDragField`), drawing that field's guide (a free point whose x is a formula moves up and down), and one with no plain field refuses, saying why. Handles with a formula are drawn hollow and refuse. A drag begun with Ctrl (Cmd on macOS, `kcDragFormula`) held keeps formulas instead: `KeptFormulaText` adds a number at the formula's end or changes the one added or subtracted there, in its own unit, and drops it at 0, for points, notes and handles. The number is kept inside the edge for a point along one, and an angle turns the shorter way.
- **Moving a selection** (`TSelectionDrag` in `Sloper.Editor.SelectionDrag`): a drag from a selected edge, or from one of several selected objects, moves them all as one shape. Arrow keys move the selection the same way, 1 mm (10 with Shift).
  - An unselected edge starts a selection box, so a box can start over a line. Pieces are not moved.
  - An edge moves the points it is drawn through; a split part, its whole edge. Offset edges, corner arcs and copies of edges only follow.
  - At the start everything is moved a little and put back. An item that had already moved when its turn came follows the others and is left alone, so nothing moves twice. Items go in evaluation order.
  - Points placed by objects are left to follow. A point along an edge slides when its edge does not move with it.
  - All or nothing: a locked object, or one whose formulas would have to change, refuses the move, naming it, as moving the rest would distort the draft. One formula keeps the whole move to the other axis, with the guide. Ctrl keeps formulas, as above.
  - The move is rounded, so that the number of what was pressed (an edge's first point) lands on the drag step. The rest take exactly that move, unrounded; a polar offset's length and angle are written to four places. Added to a formula, the number is rounded as in any drag.
  - With one point or note to move, it is dragged as on its own.
- **Deleting what is in use** (#216, `Sloper.Core.DeleteInUse`). Deleting an object others use asks: Delete All, Detach or Cancel. Nothing is asked when only the selection uses it, or a piece only marks it.
  - `PlanDelete` works out what goes, what is kept and why it is refused, changing nothing. `ApplyDelete` carries the plan out. Both apps and the API use it.
  - **Delete All** takes everything that reads what goes, at any depth. A note stays, made free. A piece stays unless its outline loses an edge.
  - **Detach** keeps each user where it is:

    | User | Becomes |
    | --- | --- |
    | Offset point | An offset from the first base left, across and down. Formulas are added up when all the offsets are across and down, else it takes numbers |
    | Any other point, or no base left | A free point |
    | Formula | The same, with the value of what it read |
    | Note | A free note |
    | Piece | The same, without the notch, marking or point grainline |
    | Curve path, losing inner nodes only | The same, without them |
    | Anything else: an edge, a repeat, a transform | Deleted, and the same rules for what reads it |

  - Detach is refused for an edge of a piece's outline, a seam's piece, and a user with no place or value to keep. Both are refused for a locked user. Refusing the outline means detaching never removes a piece or its allowances.
  - The box's words are `Sloper.Editor.DeleteChoice`'s, for both apps. Cut takes only what goes on the clipboard, so it offers no choice and is refused.
  - The API's `delete` takes `inUse`, refuse unless given, so scripts are not surprised.
- **Deleting** from the keyboard: only Delete or Backspace deletes; Shift+Delete means Cut elsewhere, so it does nothing here.
- **One gesture at a time** (`Sloper.UI.CanvasInput`): a drag holds an open document change until its button is released, so other buttons and editing keys are ignored meanwhile; Escape cancels.
- **Changing an edge's type** (`ConvertToLine`, `ConvertToCurve`) keeps its ID, role and users. Refused where straightness matters (a fold, a mirror axis, a line whose `.angle` a formula reads).
- **Curve nodes** (#218, `Sloper.Core.CurveNodes`): `TPattern.InsertNode`, `InsertNodeAt` and `RemoveNodes`. The edge keeps its ID, name and users; a curve becomes a curve path.
  - On the curve, the cubic is cut there (de Casteljau), so the shape stays within a thousandth of a mm. The new point is an offset from the node before, as a point along the edge would make it read itself.
  - Through a point off the curve, it is cut at the nearest place and bends to the point.
  - A number handle either side becomes a number; a formula is kept and multiplied, `(F) * 0.42`. Multiplying again changes the factor, and a factor back at 1 gives `F` again.
  - Removing reads where the node divided its neighbours from its own handles, so it undoes an insertion. Only inner nodes; an end is moved by its grip. The point stays.
  - Refused: copies, parts and other edges, a locked edge, a point that reads the curve or is a node, a place at an end, and a removal that would leave a point next to itself.
  - Formulas that read a node go on reading it under its new number; one that read a removed node keeps its value. A handle an insertion shortens is read at its new length.
  - Double-clicking a curve that was selected before inserts there, so one not selected is only selected; Tools → Edge has Insert Node and Remove Node.
  - Double-clicking a straight edge selected before splits it there instead (#249, `SplitAtPlace`): a point along the edge, by length from its start, then Split Edge at it, as one step, with both parts selected. Refused within 0.5 mm of an end. `EditEdgeAtPlace` picks one or the other for both apps.
- **Corner nodes** (#218, `TPattern.SetCorner` in `Sloper.Core.CurveNodes`): an inner node of a curve path with an angle on each side.
  - The node gets the field `node2.angleIn`, only while it is a corner, saved as `angleIn` on the node. The segment arriving uses it; the angle is the direction leaving.
  - A new corner's angle in is the angle's formula text, so nothing moves. Back to smooth drops the field, and the side before turns to the angle.
  - Like insertion, it replaces the edge (`ReplaceEdge`), keeping its ID, name and users. Inserting, removing and extending keep the other nodes' corners; a new node is smooth.
  - Refused: an edge not a curve path, an end node, a locked edge, and a node already so. A file with `angleIn` on an end node does not load.
  - The handle in drags `angleIn` at a corner (`CurveHandles`).
  - Offset edges and allowances need nothing new: they already join each segment to the next with a mitre outside and a trim inside.
  - Tools → Edge has Corner Node and Smooth Node; the Properties tab has a Corner box before each inner node's handle in (`PROPERTY_ROW_CORNER`), in both apps. The API has `set_corner_node`, and `add_edge` takes `angleIn`.
- **Reconnecting an end** (#217, `TPattern.ReconnectEdge` in `Sloper.Core.Reconnect`) moves one end of a line, curve or curve path to another point.
  - The edge keeps its ID, role, formulas and users. Curve handles keep their angles and lengths. The old point stays.
  - A split part's outer end moves its whole edge's. The parts and offsets that remember the end follow, and so does a transform's copy, to its copy of the new point.
  - Refused: an end at a split or a rounded corner, an edge with no ends of its own, a locked edge, a point that reads the edge, the other end, a path's own node, and a copied edge whose transform does not copy the point.
  - A gap in a piece is allowed, and said, as the next edge is moved after. The piece is valid again once it closes.
  - **Grips** (`Sloper.Editor.EndGrips`): when one edge alone is selected, a square just inside each end, so pressing the end still drags its point. A drop makes a point as the Line tool does, from the other end. Nothing changes until the drop, which is one undo step. The edge itself is not snapped to.
  - Properties has Start and End rows, for the keyboard and for points that lie on each other.
- **Replacing in the outline** (#575, `TPattern.ReplaceInOutline` in `Sloper.Core.OutlineReplace`) puts redrawn edges in a piece's outline.
  - Tools → Edge has Replace in Outline and Replace Other Way Round (`ReplaceOutlineSelection`), in both apps and their right-click menus, for one piece selected with the new edges. The selection stays, so after an undo the other way can be chosen at once. The API has `replace_in_outline`.
  - The new edges, in any order, join end to end between two corners of the outline. An end elsewhere on the outline is refused: the edge there is split first.
  - The outline between the two corners is replaced the shorter way round, or the longer with `OtherWay`. The piece keeps its ID.
  - The old edges stay in the pattern as construction lines. One that another piece uses, or that is locked, keeps its role.
  - **Role, allowance and allowance ends** go to the new edges when all the old ones have the same. Otherwise the new edges keep their role and take the piece's allowance.
  - **Notches along an edge** keep their distance from the end of the replaced edges that their position is measured from.
    - The formula is kept, with the lengths of the edges between put in, as `FollowSplit` does.
    - A notch past the new edges' length is taken off, as is one on a point no longer on the outline.
  - **Seams** take the new edges in place of the old. Refused when a seam sews only some of the old edges, as there is no telling which new edges it sews.
  - **The fold** moves only when one straight edge replaces it alone.
  - **Stitch holes and dart caps** move when one edge replaces one, and are taken off otherwise.
  - `TOutlineReplaced.Dropped` says what was taken off, for the message.
- **Merging points** (`TPattern.MergePoints`) keeps one definition and moves every user to it; **breaking a point** (`TPattern.BreakPoint`) gives each edge its own point at an offset of 0, 0.
- **Labels** are hidden by default and appear when they help (View → Labels: Contextual, All or None; N shows all). They print only when turned on. Notes stay where they are put, and a label moves out of their way: `Sloper.Core.LabelPlacement` tries each label round its point, along its line or above and below its piece's middle, and keeps the first place clear of notes, points and the labels placed before it (pieces' first, then points', then lines'), or the least covered. The canvas and the draft SVG place them alike; the SVG also keeps them inside the drawing.
- **Zoom tool** (Z), as Inkscape's. The publish preview has the same as View → Zoom Area.
- **Tools** (`Sloper.UI.CanvasTools`): each drawing tool is a `TCanvasToolHandler` with its own handlers and state, reaching the canvas only through `TCanvasToolHost`. A new tool is a class and a row in `CanvasToolInfo`, the table of keys, icons and captions the canvas and Tools menu share.
- **Locked objects.** Edit → Lock saves `locked` on the object: drawn greyed, still selectable, copyable and usable as an input, formulas still run, but it cannot be moved, edited or deleted. Besides the checks in drags and `TPattern`, the document records each locked object's definition at `BeginChange` and undoes any change that alters one (`ChangeRefused`), so no path gets round it. Unit conversion turns the check off for its own change.
- **Copies** are drawn as small neutral diamonds; hovering one draws a faint dashed line to its source (`CopyLinks`), and Go to Source selects it. The web gets the lines as `copyLinks` from `editor_label_keys`. A copy being dragged counts as hovered.

**Toolbars and icons.** Every command is a `TAction` shared by menu and toolbar (through `TCommandSet` in the measurements and publish apps). Keys come from `Sloper.Core.Shortcuts`, which also writes the shortcuts page. Qt names the `=`/`+` key `=`, so Zoom In is set as the keypad's Plus and `SetActionShortCut` adds Ctrl+= as a secondary key. Tooltips appear above the pointer (`Sloper.UI.HintPlacement`). Icons are Tabler SVGs in `data/icons`, drawn by `Sloper.UI.Icons` in the theme's text colour; which icon each command shows is `APP_ICON_NAMES` in `Sloper.Core.IconSet`, whose `IconCommands` also makes the Icons page. Qt draws dividers too faint on dark themes, so the app draws its own.

**Properties panel** (`Sloper.UI.Properties`): one row per field, name left and value right, so the selection fits a narrow panel. Enter or leaving commits one undo step; Escape reverts; a refused formula keeps its text, shows the reason under the field and puts the cursor at the problem. The rows come from **section objects** (common, edge, marker, repeat, piece, seam, note) made per selection, so no control can outlive its rows; changes that add or remove rows run after the handler returns. Text worked out for the panel is in the LCL-free `Sloper.Editor.PropertyText`.

**Formula completion** (`Sloper.UI.FormulaCompleter`, `Sloper.Editor.Completion`): `@` lists measurements, `#` variables, a dot an object's properties, a bare word everything.

**Formula suggestions** (`Sloper.UI.FormulaSuggest`, `Sloper.Editor.Suggestion`). A wand beside a field opens a list of formulas whose value is close to the field's (`@waist/4` for a `dx` of 175), shown as a row under the field rather than a popup, so the point can be dragged while it updates.

- **Candidates:** a brute-force search over a few shapes (`TSuggestionSource`): `@m/k`, `@m/k ± c` (round amounts or a variable), `(@a - @b)/k`, `#v/k`, `Edge.length/k`, other points' coordinates and midpoints; multiples of 45° and edge angles for angles; fractions for ratios. Objects that read the field's object are left out, so no candidate moves while the point is dragged.
- **Ranking:** closeness, then a cost favouring the simple and likely (a measurement running the field's way, one the pattern already uses), then length. Within 5 mm, 1° or 0.01; at most 6 rows show.
- **Drag locked to the field:** while the list is open, dragging or nudging the point changes only that field, constrained to its direction (`CanDragField`, `DragPointField`, `NudgeField`), even when it holds a formula, which the drag replaces with a number in the same step.
- **Grade check:** with a size table each row shows its values at the smallest and largest sizes, and hovering ghosts the pieces at those sizes, so a formula that matches by coincidence stands out. It works on copies of the pattern, one per size, never the pattern itself.
- Hovering a row ghosts the point where the formula would put it; choosing one writes it as one undo step. Alt+Down opens the list.
- **Names on the canvas:** with Contextual labels, the canvas also labels the objects the rows in view read (`SuggestionObjectKeys`), so `C.x` or `Hem.length/2` can be found on it; scrolling the list changes them. None still shows no labels, as the user chose.

**Spacing** (`Sloper.UI.Spacing`). Every app lays controls out on one gap, 8 pixels at 96 dpi scaled to the screen, between neighbours and from a container's edge, set through `ChildSizing` (`SpaceChildren`, `SpaceBetween`, `SpaceButtons`). A group of buttons is a `TButtonRow`: from the left, the gap between, each as wide as the widest and at least as wide as a dialog's OK, measured when the row is shown. A row as wide as its panel puts as many on a line as fit. A button on its own gets that least width too (`CommonButtonWidth`). Dialogs fit their contents when shown, then keep that size.

**Frames.** The theme draws a group box's line, and a dark theme may draw it too dark to see. The Cloud tab's frames are `TTitledFrame` (`Sloper.UI.TitledFrame`), whose line is a mix of the theme's text and background colours, so it shows on a light and a dark theme.

**Side panel tabs** (`Sloper.UI.SideTabs`). A column of tab icons down the panel's left, as in Blender, with one tab open beside it under its title. Clicking the open tab's icon folds the panel to the column; any icon, or anything that opens a tab, opens it again. Layout is in the LCL-free `Sloper.UI.SideTabsLayout`. The other apps use the same control. Each app keeps its open tab in the settings by key (`sideTab`, `publishTab`, `drapeTab`, `measurementsTab`), not position, so reordering tabs never opens the wrong one. Every app's panel but the measurements app's ends with a **Problems** tab (`Sloper.UI.ProblemsPanel`, which knows no document), its icon at the foot showing the count.

**The Cloud and Examples tabs** come first in the side panel of each desktop app (issues #504, #549). The web apps have both in one tab (see The Files tab in [Web version](web-version.md)). The toolbar and the File menu are always this computer.

- **Cloud** (`Sloper.UI.CloudBrowser`) has the user's cloud storage: [Cloud files in the desktop apps](web-version.md#cloud-files-in-the-desktop-apps) (#521). With no host set it has only **Connect…**, which opens Preferences on its Cloud Storage page (`EditCloudPreferences`).
- **Examples** (`Sloper.UI.ExamplesPanel`) has the user guide's examples and **Open**. The last part below is about them.

**Hiding them** (issue #586). Preferences → General → Side Panel has a box for each, shared by the four desktop apps. Both are on to start with.

- Hiding a tab leaves out its icon (`TSideTabs.SetSectionShown`). If it was open, another tab opens. A folded panel stays folded.
- **Signed in to a host, the Cloud box is ticked and greyed**, and also while Preferences is still finding out. Signing in ticks it and saves that at once (`SaveUserSignedInHost`), so a hidden Cloud tab always means signed out.
- **A hidden Cloud tab comes back when it is needed** (`TCloudTab`), as it is where the file is saved and the user signs in:
  - While the open file is kept in the cloud, or was started for one there. It goes again with that file.
  - When something leads to it, such as a file from Open Recent that needs signing in. It then stays until the preferences are next applied or the app is closed.
- The web apps have no such setting, as both are in their Files tab.

**The examples:**

- **The examples are bundled**, so they work offline. `docs/examples` stays the one source: the downloads ship a copy in `data/examples`, and the source tree reads `docs/examples` (`TAppPaths.ExampleDir`). Fit views are left out, as only the web viewer opens them.
- Which examples each app lists is in the LCL-free `Sloper.Editor.Examples`, with the captions the web shows and the files each example reads. A test checks that every file is listed, and that each opens with no problems from a copy of only the files listed with it.
- **The bundled files are never written to**, and an installed app's folder may not be writable. So an example is not opened in place:
  - Design and Measurements open it from its text, as a new file with no name, so Save asks where (`OpenPatternExample`, `OpenMeasurementExample`). A pattern's set is given as text too, by its bare name, and the first save puts it beside the pattern, as a tour's is (see [Tours](tours.md)).
  - It has no changes to lose, so opening another or closing asks nothing. Save is on all the same, as it has no file of the user's yet. It is not a recent file.
  - Edit in Measurements App… saves such a pattern first, as Publish… does, since the set is not a file until then.
  - Publish and Drape need the files a layout or drape names. They ask for a folder, copy the example's files into it at the same places under `docs/examples`, and open the copy (`AskExampleCopy`, `CopyExampleFiles`). A file already there is kept, and the user is told of any that differs from the example's. The examples' own folder is refused.
- Opening one asks before changes not saved are dropped.
- With no open tab in the settings yet, an app starts with Examples open (`TSideTabs.StartWith`). It then gives way, as on the web (`GiveWay`):
  - In Design, to Properties, once a pattern opens or changes, a drawing tool is chosen or something is selected.
  - In Measurements, to Body, once a file is opened, imported or started with New.
  - In Publish and Drape, to Patterns, once a file is opened.
  - With Examples hidden, the app starts on that tab at once.
  - A tab the user opens, Examples included, stays. Closed before any of these, the app keeps no tab, so the next start is the same.
- The desktop Measurements app has side tabs for them, and Body, with the figure and the catalogue.

**Editable lists** (`Sloper.UI.ListPanel`): a search box over a list, with the selection held by key. Values are edited in the grid where they fit a cell (F2, Enter or typing; Escape reverts); a refused value keeps its text with the cell red. Commits go by the row's key after the cell closes, in the LCL-free `Sloper.Editor.PanelEdits`. Materials is the exception, edited in a dialog, since colour and fill do not fit a cell.

- **Variables** are edited in the grid, one undo step per cell.
- **Importing variables** (#79, `Sloper.Core.VariableImport`): the Variables tab's Import… and File → Import Variables… add the variables of another pattern file, so values set up once (eases, standard amounts) and a tutorial's variables need not be typed again. One undo step; the other file is read into a scratch pattern and only its variables are taken, with new IDs. A name this pattern has is kept, never overwritten: the user deletes it and imports again for the file's one. Kept names whose formula differs are a warning, the same ones only noted; an imported formula reading a kept variable reads this pattern's one. Different units are refused, as for paste, since a formula's plain numbers are in its pattern's unit. The API's `import_variables` takes a path or the file's text; the design window allows a path, since reading a file loses no work.
- **Measurements** edits are held until Save (see [Measurements app](measurements-app.md)).
- **Test size** scales every measurement the pattern reads by 1% a step, up to 20% either way (`TPattern.MeasurementScale`): session state, never saved, and the set cannot be edited until it is back at 0%.

**Pieces.** The Piece tool makes a piece with one click inside a closed outline; a region with a piece selects it. A notch click adds a notch to every piece on that edge, so both sides of a seam match.

**Automatic piece detection** (`Sloper.Core.PieceDetect`): build a planar graph from outline edges split where they cross, walk faces taking the next edge clockwise, pick the face holding the click and set each edge's reversed flag so the path runs clockwise, so nothing is drawn in a particular direction. A piece refers to whole edges, so a face bounded by part of one is refused, naming the edge to split. Where panels overlap, a second pass treats edges as whole and finds the smallest simple closed path round the click.

**Piece details** (`Sloper.Core.Piece`, `Sloper.Core.SeamAllowance`):

- **Grainline**: an angle or two points; new pieces start at 90°.
- **Notches** on a point on the seam line or at a position along an edge, drawn as a 6 mm mark square to the edge.
- **Cut and fold**: a cut count, a mirrored flag and `foldEdge`, a straight edge with no allowance and a bracket. The draft stays half a piece; output opens it.
- **Seam allowance**: the piece's width and an edge's own (`edge2.allowance`). Clipper2 offsets with one width per path, so `OffsetOutline` builds the raw offset with a width per segment (mitred, bevelled past four times the allowance) and Clipper2's union removes the loops.
- **Mirrored ends**: a path entry's `allowanceEnd` is `mirror` for an edge whose allowance ends mirror its neighbours', as a hem's do so they lie along the side seams turned up (`TAllowanceEnd`, `SetAllowanceEnd`); plain is left out of the file. At a convex corner between a mirrored segment and one that is not, `OffsetOutline` runs the neighbour's cutting line on to the mirrored segment's line and back as its reflection to that segment's cutting line, in place of the mitre; square to it the two are the same. Only the segments at the corner are used, so a curved side is mirrored by its tangent there. Splitting an edge keeps the setting on both parts, and joining keeps it when either had it.
- **Dart caps**: a piece lists its capped darts (`darts[]`: the two leg edges, neighbours in its path meeting at the apex, and the leg whose side it is pressed towards; `TPieceDart`, `SetDartCap`). A capped dart's legs have no allowance; instead `OffsetOutline` unions a fan from the apex that covers the dart's opening and its cap. The cap is worked out as by hand: the side not pressed to turns about the apex until its leg lies on the other (the dart closed), the outline round the dart in that state is offset with the same rules as any outline, and its cutting line between the folded centre line and the leg is the cap, mirrored in that leg for the half beside it and turned back for the other half; the cutting line past the leg, turned back, covers the corner on the other side. The properties offer a cap for each seam joining two neighbouring edges of the piece (the darts the Garment tab closes).
- A piece is a node whose inputs are its edges; a gap over 0.01 mm makes it invalid.

**Overlapping pieces.** View-state options on the selected pieces, kept out of undo:

- **Hide Piece** takes it off the canvas with everything only hidden pieces use (`DependencyKeys`); a line shared with a shown piece stays. Hidden pieces still print and export: only Export Draft follows the screen.
- **Isolate Piece** draws everything else faint and unclickable.
- **Bring to Front** and **Send to Back** change only the drawing order; a click still picks the smallest piece.

The core works these out (`TPattern.IsHidden`, `IsDimmed`, `IsActive`, `PiecesInDrawOrder`); the canvas, snapping, painter and Garment tab only ask. The commands are `RunPieceView` in `Sloper.Editor.PieceView`, shared with the web.

**Align and distribute** (`Sloper.Core.Arrange`) is in the Automation API only (`arrange`): each action rewrites the points' definitions (`{A}.x`, Between points, Along edge points) so the arrangement holds when measurements change. In the app the same is written as formulas or with Repeat Points, which say what they mean.

## Copy and paste

Edit → Copy, Cut and Paste copy definitions, not positions, so a pasted object stays parametric. The main use is a second line on the same points: a pasted edge joins the same points, ready to become a stitch or fold line.

- **In the same pattern** only the selected objects are added; references outside the selection stay on the originals. **In another pattern** the selection brings the whole chain it depends on, so a collar can be taken from one pattern to another. The pattern's `identity`, a random value made with it, tells the two apart.
- Variables come with formulas that use them; in another pattern one with the same name and formula is reused, a different one copied (`ease2`). Measurements match by key.
- Pasted objects take fresh IDs and free names, as one undo step. Only points, repeats and edges are copied; what the chain needs but cannot copy is listed in `needs` and refused in another pattern. Pasting between patterns of different units is refused.
- When a text field has focus, Cut, Copy and Paste act on its text.

The fragment (`opensloperFragment`) holds `identity`, `units`, `selection`, `variables`, `objects` and `needs`, with the names as plain text beside it for formula fields. `Sloper.Core.Fragment` builds and pastes without the LCL; `copy_objects` and `paste_objects` do the same in the API.

## Links and problems

Direction and dependency marks appear only on hover or selection, never permanently.

| Link | Shown when | Form |
| --- | --- | --- |
| Piece direction | Hovering or selecting a piece | Chevrons at each edge's middle |
| Copy source | Hovering or selecting a copy or its transform | Faint dashed line to the highlighted source |
| Inputs | Hovering or selecting a point or edge | Solid blue arrow to each point and edge it reads, over the lines |
| Dependents | As inputs, with View → Dependents on | Solid purple arrow to each point and edge that reads it |

Arrowheads and chevrons are one size on screen, whatever the zoom; the grainline, fold and leader arrows are in mm, as printed. Dependency arrows (`DependencyLinks`) use the evaluator's graph, so formula references count as inputs do. Only points and edges are linked; an edge's own ends and copies are left out, and a selection over 10 objects gets none.

**Problems** (`Sloper.Core.PatternCheck`) are listed in plain words and counted in the status bar: failing objects, gaps where a piece no longer closes, seams out of tolerance, pieces too big for their material, markings outside their piece, and outline edges in no piece. Each carries the key of its object (`PatternProblemList`). The canvas draws a faint red halo under each object with a problem (View → Problems, `showProblems`). The same list is the Problems tab, the Objects tab's filter, `check` in the CLI and the API.

**Objects tab.** Every point, edge, piece and note with its name, operation, formulas, value and state, with search (names, operations, formulas and note text) and a filter. Edit → Select Next and Previous (Ctrl+Tab, Control on macOS too) step through it, keeping the cursor in the same field of the next object, so a run of formulas can be checked without the mouse (`StepKey`).

## Markings

Internal markings (placement, stitch and fold lines, holes, buttons) are drawn like any line or point and given a role or marker, and the app attaches them to the right piece itself. Seamly2D and Valentina make the user add each internal path to a piece; markings must belong to a piece to move with it in layouts, and overlapping pieces make that ambiguous, so OpenSloper resolves it automatically.

### Edge roles

| Role | What | On paper |
| --- | --- | --- |
| Construction | Thin dashed guide | Never |
| Outline | Piece boundary | The cutting line |
| Placement | Pockets, trims, button bands | Thin, solid |
| Stitch | Topstitching or an internal seam | 1 mm dashes |
| Fold | Fold or pleat line | Dash-dot |
| Cut | Slit or internal cut | Solid |
| Skive | How far a leather edge is thinned | 4 mm dashes |
| Edge finish | How far edge paint, burnishing or binding runs | Dotted |

Roles are a fixed list, like KiCad's technical layers, so output settings can rely on them. On screen each marking role has its own colour, clear of red and orange, which mean problems; on paper they are black (`ROLE_DASHES`). For machines fold is a score line and cut is cut; DXF-AAMA writes markings on layer 8. Where lines coincide the higher role draws on top (`ROLE_PRIORITIES`). Tools → Draw As, shown on the command bar, chooses the role of lines drawn next.

Preferences → Design → Line Styles sets the screen colour, line pattern and width for each role. The Design canvas and Lines tab use these settings.

### Point markers

| Marker | Use | Drawn as | Starting size |
| --- | --- | --- | --- |
| Plain | Ordinary point; not printed | | |
| Hole | Dart points, pocket corners, rivets, snaps, eyelets | A circle, cut as a hole | 4 mm |
| Button | Button and buttonhole positions | A circle with a cross | 15 mm |
| Match dot | Matching points between pieces | A small dot | 3 mm |
| Buttonhole | Buttonholes | A slot its size long with a bar tack across each end; cut as a slit by machines; hidden under its button in the Garment tab | 18 mm |

The marker and its size (`markerSize`, a formula) belong to the point, not its pieces. A buttonhole also has `markerAngle`, the way its slot runs, and `markerOffset`, how far along that its middle is from the point, so a horizontal hole can start just past the centre front; both are formulas, start at 0 (across, centred) and exist only while the marker is a buttonhole. Buttonholes are a marker rather than an edge role so that a repeat carries them, and the number of buttons stays a formula. A repeat's marker applies to all its points; a copy keeps its source's. A copied buttonhole has its own formulas, starting as its source's, and its slot turns with the transform: `markerAngle` is the way it runs before that. A hole on a fold line makes the piece invalid.

### Automatic piece assignment

A line with a marking role or a point with a marker joins every piece it lies inside (a line when more than half of nine sampled points are, `LiesInside`). Inside several overlapping pieces it joins them all and the user takes it off the extra ones; inside none it is reported ("does not print"). The assignment is stored in the piece's `markings[]`, not recalculated, so markings never jump between pieces silently; one a measurement change moves outside is reported. Position is known only once computed, so `TPattern` queues new markings and `Evaluate` assigns them. Tools → Markings changes it by hand.

### Several lines in the same place

Any number of edges can join the same two points, each with its own role (`Line_A_B2`). Coinciding edges are drawn 3 px apart on screen only. A click picks points first, then the nearest edge (highest role on top), then the smallest piece; clicking again or Alt-click cycles through what is there, and the right-click menu's Select Here lists it (`ObjectsAt`, `CoincidentEdges`, `NextKey`).

### Right-click menu

A right-click on the canvas with the Select tool opens a menu of what can be done to the selection (#283). `Sloper.Editor.ContextMenu` builds it without the LCL, so the desktop and web apps show the same menu. The desktop's items are the main menu's own actions, with their icons and keys; a canvas without `OnContextMenu` lists what is under the pointer instead. The web canvas asks `editor_context_menu` for the menu, draws it in the page, and runs its items as its boxes and buttons do.

- **What it acts on.** Right-clicking an object outside the selection selects that object alone. Right-clicking one in the selection keeps the whole selection. A selected piece lies under its own points and edges, so a right-click on one of those picks it out; inside the piece, away from them, keeps the piece. Right-clicking empty canvas keeps the selection and adds Paste when there is something to paste.
- **What it offers.** Only the commands that fit the selection; the rest are left out, not greyed. Each Tools command has a check of what it needs (`SelectionCommandFits`, `PointConversionFits`). A command can still refuse, saying why, for where things lie; a command the check leaves out never works.
- **Order.** The Tools menu's groups, each with a divider: Arc; Edge; Offset; Points, with Change Point To as a submenu; Markings; Transform; then the View menu's piece commands, Lock or Unlock, and Cut, Copy, Paste and Delete.
- **Select Here.** A submenu of everything under the pointer, to pick one, shown where more than one object lies.
- **Connected.** A submenu of what the object clicked reads and what reads it: a point's edges, an edge's end points and pieces, a piece's edges.

**Offset edge.** Topstitching runs a fixed distance from an edge, so an offset edge makes it from one edge or a run joined end to end, following its sources. Outer corners mitre as allowance does, inner corners trim. Inside or outside a piece is worked out once and stored as left or right, so the offset reads only its edges, never the piece (which would be circular). Tools → Offset → Inside Piece makes a stitch line that joins the piece. Where an inner corner leaves no room for a part, so the mitre falls past its end, the parts either side are joined where they cross, carried on straight if need be (`CrossJoin`); a short part swallowed whole between its neighbours, as the step out to a button extension under a facing's width, is left out (`JoinAll`), and only a run whose first part is swallowed collapses. Either end can be **limited** by an edge (`startLimit`, `endLimit`): the offset is cut back to where it crosses that edge, or carried on straight along its end's direction to it, the crossing nearest that end, and its end is moved exactly onto the crossing so a point there can split the limit. A facing's inner edge meets the shoulder and centre front this way whatever the width or the angle at the corner; a limit it cannot reach makes it invalid.

A fold on the piece's own edge is not a line but the piece's `foldEdge`.

### Role visibility

The Lines tab (`Sloper.UI.RolesPanel`) shows or hides Construction and each marking role, with Solo, Show All, Hide All and presets. When only some of those roles show, desktop Design dims the outline strokes. Selected outlines keep their selection colour. It changes the view only: hidden lines are still stored, evaluated, printed and checked, and the status bar says how many kinds are hidden. Saved as `hiddenRoles` in `view`; presets are the user's, in `settings.json`. Which markings reach paper is the publish app's choice.

## Seams

A seam records that edges are sewn together. It is its own object, since nearly every outline edge is sewn and a role could not name the partner. The app cannot work seams out (a sleeve cap is meant to be longer than its armhole, and a shared edge need not be sewn), so the user makes them and the app suggests them.

- **The object.** `sideA[]` and `sideB[]` each list `piece` and `edge` in order. A side can span pieces and have gaps; both sides may use one piece (dart legs) or one edge (a centre back on a mirrored piece); several seams may use one edge.
- **Whole edges only.** Splitting an edge moves its pieces and seams onto the parts in the same step (`TPattern.FollowSplit`), so lengths are unchanged.
- **Direction.** Each edge runs the way its piece's clockwise path does, so sewn edges normally run opposite ways and side B pairs from its far end; `reversed` flips it, mostly for mirrored pieces.
- **Order** (issue #593). The pieces of a side are in order along the seam, as listed. The edges of one piece may be listed in any order: `TSeamObject.Walk` puts them in the order the seam runs.
  - They go round the outline, and leave out the largest gap between them. So the seam crosses a dart, but never jumps from the hem to the waist.
  - The order listed stands unless another at least halves the gaps, as all round a pocket, where any start will do.
  - It is worked out when the seam is walked, not stored, so seams in older files are right too. The drape uses it.
  - Flipping also turns round the list of side B (`Flip`), so a side on several pieces stays joined.
- **Mirror image.** An edge sewn to itself on a mirrored pair, or on the halves of a fold, must be `reversed`, as the same ends meet (`SewsMirrorImage`). `AddSeam` sets it. One left wrong, as when the piece is mirrored later, is a problem. Copies that are not mirrored, as a tote bag's, meet the usual way.
- **Length check.** `ease` (what side B has over side A) and `tolerance` (1 mm) are formulas, so gathers follow the pattern. A mismatch is a problem, not a state. Unsewn edges are not reported, since a hem cannot be told from a forgotten seam.

A seam's inputs are its pieces. Seams have no place on the canvas, so they are selected from the Objects tab. The Seam tool (E) clicks edges onto side A, Tab to side B, Enter to make it; a selected seam shows chevrons and Flip. **Suggest Seams** lists likely pairs, none ticked: shared edges first, then edges within 1 mm of each other's length.

## Materials

Pieces are coloured by the material they are cut from, so colour carries meaning. They are called materials, not fabrics, because leather, foam and stiffener go in the same list.

- **The list.** Each material has an ID, a name (its own namespace), a colour, a fill (tint or hatching), an optional default allowance, size and fabric. Changes are undo steps. The last material, or one in use, cannot be deleted.
- **Size.** A width alone is a roll, width and length a sheet, neither no check; `allowTurns` is for material with no grain. Each valid piece is measured as it lies on the material, turned so its grainline runs along the length and opened out on a fold; one wider than a roll or past a sheet is a problem (`AddMaterialFitProblems`, `GrainShape`). Whether all pieces fit together is the publish app's Material needed.
- **Fabric** (cotton, silk, jersey, wool, denim, canvas, leather; `TFabric`) says how it drapes in Blender; none drapes as cotton. Named fabrics rather than numbers, since a pattern maker knows the fabric, not Blender's units.
- **Assignment.** Each piece is on a material and takes its fill from it, with an optional per-piece override, and takes the material's allowance when put on it (not following later changes). A piece with no material is unfilled and reported.
- **Starting out.** A new pattern has one material, Main, which has no ID and is not written until the list first changes, so simple files stay simple.
- **Display.** Fills are semi-transparent and under every line; the palette stays distinguishable for colour-blind users, and the name is in the piece label, so colour is never the only cue. Hatching angles go by place in the list, so hatched materials differ in black and white. Printing fills is off by default.
- **Cut list** grouped by material ("Main: Front ×1 on fold, Back ×2 · Lining: …"), the `{cutlist}` field.

Code: `Sloper.Core.Materials`, `Sloper.Core.PatternMaterials`, with `TPattern` answering `MaterialOf`, `PieceLook`, `PieceCaption` and `CutList`, so the canvas and every export ask the same place. The Materials tab is read-only (`Sloper.UI.MaterialPanel`); editing is in `Sloper.UI.MaterialDialog`, each field one undo step applied at once. The list's rows and the fill and fabric captions are in the LCL-free `Sloper.Editor.MaterialList` and the edits in `Sloper.Editor.PanelEdits`, so the web editor shares them through `editor_materials`, `editor_material`, `editor_material_set`, `editor_material_add` and `editor_material_delete`.

## Annotations

Notes, callouts and information blocks print with the pattern, a gap found in practice with Seamly2D.

| Kind | Lives in | Anchored to | Typical use |
| --- | --- | --- | --- |
| Note | Pattern | A point, edge position or piece, plus an offset; or free | "Stay-stitch neckline" |
| Callout | Pattern | Text anywhere, leader tip on a point, edge position or piece | Pointing at a notch or dart |
| Stamp | Pattern | As a note | A logo, a folding or assembly diagram |
| Piece label | Pattern | Its piece | Name, cut count, on fold |
| Information block | Layout | A page corner | Pattern, measurements, size, date |
| Sheet note | Layout | A place on the printed layout | Instructions, notions |

**Anchored, so notes stay parametric.** A note stores its anchor's ID and an offset (`dx`, `dy`, formulas), so it moves with the geometry; a free note has `x`, `y`. Its anchor is its input: it is blocked while the anchor fails, and the anchor cannot be deleted while used. Make Free turns a note free where it is. `print` false keeps a drafting note on screen only. View → Annotations shows or hides them all.

**Fields.** Text can hold document fields (`{pattern.name}`, `{measurements.name}`, `{size}`, `{date}`, `{page}`, `{pages}`, `{cutlist}`, `{materials}`, `{materialneeded}`), filled by `Sloper.Core.TextFields`, and draft values such as `{=Line_A_B.length}`, each a formula field of the note (stored inline in ID form). A note that prints with exactly one piece also fills `{piece.name}`, `{piece.cut}` and `{piece.material}`, so a note can be a custom piece label; in a layout each placed copy fills its own.

**Callouts** are notes with a `leader` (`arrow`, `dot`, `line`): one object and one file type. Dragging the tip re-anchors it (`SetNoteAnchor`). `align` and a white `box` work alike for pattern and sheet notes.

**Stamps** are notes with a `drawing`: an SVG drawing from another app, drawn in place of the text, which only names it in lists (the file's name to start with). One object and one file type, as callouts are, so anchoring, dragging, Make Free, the leader, the box, printing with a piece and the layout come with it.

- **Reading** (`Sloper.Core.SvgImport`): paths and the basic shapes (rect, circle, ellipse, line, polyline, polygon), through groups, nested `svg` and every transform, with fill, stroke, stroke width, fill rule and `currentColor` from attributes and the `style` attribute, inherited down groups. Arcs and quadratics become cubics. Text (`text`, `tspan`, `textPath`, `flowRoot`) is refused with a message asking for it to be converted to paths, which keeps fonts out of patterns; bitmaps (`image`, `foreignObject`) and clones (`use`) are refused too. Elements of other namespaces (Inkscape's, Sodipodi's), `defs` and the like are skipped, as is what is hidden. Gradients are drawn black; style sheets, clipping, masks and opacity are left out; each with a warning.
- **True size** from the root's `width`, `height` and `viewBox` (fitted whole, keeping its shape). Without a real unit (mm, cm, in, pt, pc) the size is in pixels, taken at 96 to the inch, with a warning. `scale` (0.01 to 100, a plain value) makes it bigger or smaller.
- **Kept in the pattern** (`Sloper.Core.Stamp`) as path data in mm from the drawing's top left, only `M`, `L`, `C` and `Z`, absolute, to a thousandth of a mm, with each path's fill and stroke as `#rrggbb` and its stroke width, so the pattern does not depend on the file. At most 50,000 segments. The drawing is a value nothing changes; another drawing replaces it.
- **Drawn** in its own colours everywhere: the canvas and the publish preview (`DrawStampOn`, BGRABitmap), the draft and layout SVG (`StampElements`), the layout PDF (paths with `f`, `f*` or `B`; all in ink on a projector), and the web canvas (`Path2D` from the scene's `stamp` paths). Faded as text would be when dimmed or screen-only. In a layout it stays upright with its piece, as text does. Not written to DXF, as notes are not.
- **Adding** (`AddStampStep`): File → Import SVG Stamp... centres it on the one point, edge (its middle) or piece selected, or free in the middle of the view; in the API, `add_note` and `set_text` take `svg` and `scale`, and reply with the warnings. Its rows are the name text, Scale, Print, Box and what it hangs from.

**Typing.** Text is typed in the properties: the Text tool and a double-click on a note put the cursor there, and the canvas previews the note as it is typed (`PreviewNoteText`), with no undo step until the field is left. A text box over the canvas was rejected: it would have to follow zoom and scroll and switch between formulas and values.

**Fonts.** A family (`font`), `bold` and `italic` on pattern and sheet notes alike (`TTextStyle`); names are checked so they cannot break a font list, a file or an SVG attribute.

- **Finding a font** (`Sloper.Output.Fonts`): the bundled fonts first, then the system's (`TAppPaths.SystemFontDirs`), read with FCL's TrueType parser in a fixed order so the same machine always picks the same file; answers cached behind a lock.
- **Measuring.** A named font's real widths are used everywhere (canvas, SVG, PDF, layout checks). The default font is estimated from Helvetica's average width, so layouts do not move.
- **PDF.** A named font, or the bundled Noto Sans for text Helvetica cannot print, is embedded as a CIDFontType2 with a ToUnicode map, subset by our own `Sloper.Output.FontSubset` (glyph numbers kept, tag from a checksum, so the same text gives the same bytes). A missing style is drawn (stroked bold, slanted italic). A font that is missing, CFF, or forbids embedding prints in the default font with a warning.
- **PNG** draws with the bundled fonts only.

## Accessories

The same parametric core drafts bags, pouches, wallets, hats and belts in fabric and leather. A bag is driven by product dimensions (`#width`) or a size table of them; nothing in a measurement file assumes a body.

- **Circles and arcs**, for round bases, crowns and brims that need exact lengths. Stored as cubic segments of at most 45° like every edge, with `.length` and `.radius` from the exact formulas. Their ends are not points: an along-edge point joins a line to one.
- **Rectangle tool** (R): three offset points and four lines from `width` and `height` formulas, in one step.
- **Rounded corners** replace the corner between two straight edges with an arc of a formula radius (`cornerArc`), trimming both at tangent points (`cornerPoint`); the original corner stays as construction, and pieces, notches and seams follow onto the arc (`TPattern.FollowCorner`).
- **Stitch holes** along an edge take a spacing formula and size, spread evenly between the ends; `.holes` counts them.
- **Leather** is usually cut with no allowance: an edge's allowance can be 0, a material can carry a default, and an output profile can cut on the seam line.

Fashion drawing is left to Inkscape and Krita; hardware sizes are variables.

## Features

The **Features** tab (`Sloper.UI.FeaturesPanel`) applies a sewing detail (zips, darts, hems, facings and buttons now; pockets later) in one step. **A feature is not an object**: Apply adds ordinary objects through the pattern's own methods, in one undo step, and nothing is saved as a feature, so the file format, evaluator and API stay as they are and the objects are the user's to edit. Changing a feature means undoing and applying it again; a feature kept as one editable object may follow once it is clear which settings people change. The features are in the LCL-free `Sloper.Core.Features`. The tab's forms are in `Sloper.Editor.FeatureForms`: each feature's fields (always the same ones in the same order, so the panel builds its controls once), their captions in the pattern's unit, choices (an edge's ends, the materials), starting values and whether they apply now, worked out from the selection and the values so far, as text (a choice's index, `1` or `0` for a box); the values that follow a change (another style starts again at its own widths, a hem's topstitching follows its depth until it is typed in itself); and Apply, one undo step with the message the status bar shows. The desktop panel builds its controls from them, and the web editor reads them through `editor_features` and `editor_feature_apply`.

**Dart** (`InsertDart`, `TDartSpec`, `DefaultDart`) in one selected outline edge of one piece, optionally to a selected point:

- `DartMid` along the edge at the position (halfway when none is given), from the start or the end, and a `DartLeg` either side at ± width / 2 along the edge (`AddAlongEdgePoint`, so they follow a curve).
- `DartApex` at the depth from `DartMid`, square to the chord between the legs and into the piece; a picked point is used as it is, so the dart follows it.
- The legs as outline lines; the edge is split at both legs (`FollowSplit`), the part between becomes construction, and `ReplaceInPath` puts the legs in its place in the piece's path. Notches on that part go, and seams that sewed it leave it out, as a dart's legs are not sewn to what the edge was.
- A seam `Dart` between the legs (the Garment tab closes it), a notch at each leg, a Hole marker on a point back along the centre line from the apex, the centre line as a Fold marking, and the dart cap pressed towards the chosen end.
- Refused: an edge in no piece or in more than one, a fold, a width of 0 or one running past an end, a depth of 0 or less, an apex outside the piece, and legs that would cross another edge of it.

**Hem** (`InsertHem`, `THemSpec`, `DefaultHem`) along one or more selected edges, on one or more pieces, single, double, narrow or blind:

- Each piece's selected edges are one run (`PieceRun`); a piece whose edges do not join end to end is refused, as are an edge in no piece and a piece's fold.
- Each edge gets its own allowance, the depth or the depth plus the turn-under, and mirrored ends (`SetAllowanceEnd`).
- The depth is `#hem_depth`, a variable the first hem adds, so hems on several pieces share it; a narrow hem starts with a number of its own. The topstitching starts 3 mm short of the depth (`HemStitchDistance`), an offset run inside each piece (`AddOffsetRun`), none for blind.
- A notch at each end of the run, in the neighbouring edge at its end (`AddEdgeNotch`), unless turned off or the neighbour is the fold.
- A hem at least as deep as the piece is tall above the line between its ends is made but reported (`THemMade.Problems`), since a deep hem can be a facing.
- A double hem's inner fold is not marked: it lies in the allowance, outside the piece, where markings cannot go, and the allowance already includes the turn-under.

**Facing** (`InsertFacing`, `TFacingSpec`, `DefaultFacing`) along one or more selected edges, on one or more pieces, such as a neckline, an armhole or a front opening:

- Each piece's selected edges are one run (`PieceRun`); edges in no piece, edges that do not join end to end, a run with the piece's fold in it, one all round the piece (a lining) and one with the same edge at both ends are refused.
- The inner edge is an outline offset run inside the piece at the width, limited by the edges before and after the run in the path: going on round the path from each end, the first edge its ends, carried on straight, reach (`OffsetLimitCrossing`). An edge passed on the way must lie within the width of the run at both ends (`WithinFacing`), as the step back in from a button extension does; the facing takes it whole. A shoulder further from the neck than the width stops the walk, so a facing too wide for the piece is still refused. An Along edge point at each end splits those edges (`FollowSplit`), so the piece keeps its shape and its seams take both parts. An inner edge that cannot reach a neighbour, or reaches it at its far end, is refused as wider than the piece there.
- The facing piece, `Facing_` and the piece's name, runs along the run, the part of the edge after it, the inner edge back and the part of the edge before it. It takes the piece's allowance (and its edges' own), grain (an angle, or the angle between grain points as a formula), material, cut count and mirroring, and is cut on the fold along the fold's part when a neighbour is the piece's fold.
- A `FacingSeam` joins the run on the piece to the run on the facing, both along their paths (`Reversed`), and where a seam joins neighbouring parts of two faced pieces (the shoulder), a seam joins the facings' parts too. The piece's notches on the facing's edges are copied.
- The width is `#facing_width`, a variable the first facing adds at 60 mm, 6 cm or 2.5 in, so the front's and back's match.
- **Moved aside**, the facing's edges and notch points are copied by a Move Copy the piece's cutting line's width and a gap to the right (`MoveAsideWidthText`), the facing is made of the copies, and the inner edge on the piece becomes construction, showing where the facing goes.
- An **interfacing**, `Interfacing_` and the piece's name, has the facing's path and is cut from the material named, which is added if the pattern has none of that name.
- The run is not a detected face: the facing is a piece path given outright, so an outline edge inside the garment does not change it.

**Buttons** (`InsertButtons`, `TButtonsSpec`, `DefaultButtons`) along an opening's edge, on one piece cut twice or on two fronts:

- `ButtonTop` and `ButtonBottom` along the edge at `first` from its start and `last` from its end; a **Buttonhole** repeat between them, ends included, with the buttonhole marker, its length the size plus the thickness; and a **Button** repeat with the button marker at the size. The count is a formula, so changing `#button_count` moves and adds both with no new apply.
- Horizontal holes run square to the line from `ButtonTop` to `ButtonBottom`, into the piece (tried before an extension widens it), their middle `length / 2 - 3 mm` along so they start 3 mm past the centre front; vertical holes run along it, centred.
- `#button_size`, `#button_thickness` and `#button_count` (15 mm, 3 mm, 5) are variables the first buttons add.
- With a **buttons edge** on another piece, the buttons go along it, measured from whichever end lies nearer the holes' first (`RunsBackwards`), as on a mirrored copy; each repeat is then taken off the other piece if they overlap. Both pieces get the extension.
- An **extension** offsets the edge outwards at its width, joins it with lines at the ends and puts the three in the edge's place in the path (`ReplaceInPath`, seams leaving it out); the edge becomes a Placement line, so the centre front still prints, with the buttons on it. One narrower than half a button is made and reported (`TButtonsMade.Problems`).
- Refused: an edge in no piece or in more than one, a fold, a count under 1, and first and last leaving no room.

**Zip** (`InsertZip`, `TZipSpec`) along one selected edge of one or more pieces, in four styles, each with its own starting widths (`DefaultZip`):

- It adds `ZipStop` at the zip's length from the chosen end, splits the edge there (`FollowSplit`), gives the opening its own allowance, notches the stop, and adds the style's stitching inside each piece (`PieceRun`, `AddOffsetRun`).
- The length is `#zip_length`, a variable the first zip adds, so both sides of a seam share it.
- **Centred** stitches round the opening, **invisible** has none, **lapped** is the opening's offset plus a line across to the stop, and **fly front** a J (an offset at the fly's width with a curve into the stop, square to the opening) plus a **FlyShield** piece cut on the fold, following `#zip_length`.
- A zip as long as its edge is refused. When the edge is sewn to one without a zip, the status bar says the other side needs one too.
- In the Automation API features are methods named `feature_` and the feature (`feature_zip`, `feature_dart`, `feature_hem`, `feature_facing`, `feature_buttons`), in a Features group; `set_dart_cap` caps a dart drawn by hand and `set_allowance_end` mirrors any edge's allowance ends.

## Garment view

The **Garment** tab shows each piece as sewn, darts closed and folds opened, shaded to look slightly rounded, to glance at while drafting. It shows proportions and shaping, not how pieces join, fit or drape, which is the [drape app](drape-app.md)'s. It is read-only and saves nothing.

**Pieces side by side, not front and back.** Each piece is shown on its own, arranged as on the canvas, so the tab needs no front or back setting per piece and works on any pattern. Joining pieces into front and back views would need that setting, seam welding and registration of the two views, and the assembled look belongs to the drape app.

**The tab.**

- Each piece keeps its drafted place, turned so its grainline is upright, as it hangs. Overlapping pieces are drawn overlapping in the canvas's order, not pushed apart. It follows the canvas's hidden, isolated and stacked pieces; the API's `render` with `garment` shows every piece.
- A material filter shows one material's pieces or all, starting on the first material.
- The drawing fits the panel; the wheel zooms, a drag pans, a double-click fits. **Follow canvas** uses the canvas's zoom and centre.
- It is rebuilt after each change while showing, and only the pieces whose fingerprint (everything their finished shape follows from) changed are rebuilt (`TGarmentBuilder`).
- Hovering names and highlights a piece on the canvas too; a click selects it there. A selected seam is marked on both sides (which lines a selection marks is `Sloper.Editor.Garment`, shared with the web editor).
- Notes under it say what was left out (a dart left open and why, a failing piece).
- **Export…** saves SVG or PNG; `render` with `garment` gives the same.

**Building a piece** (`Sloper.Core.Garment`, from the evaluated pattern):

1. **Close the darts.** A dart is a seam whose two sides are neighbouring edges of one piece, meeting at the apex. Each is closed by turning the piece about its apex (`Sloper.Core.Warp`): a point at angle α from the opening's bisector moves to 180° + (α − 180°) × 360° / (360° − θ), so each leg turns half the opening θ onto the bisector and the side opposite does not move; legs of different lengths meet halfway. A dart is left open, with a note, when a leg is curved, it opens past 90°, or its inside is inside the piece.
2. **Place.** A piece with darts keeps still the outline point furthest from every apex; a fold piece keeps its fold where it was.
3. **Open the fold**, mirroring across it.
4. **Turn upright** by the grainline.

Everything on the piece goes through the same warp, so outline, stitch lines, markings and grainline all follow the darts.

**Drawing.** The core hands one scene (`TGarmentScene`) to one renderer, `Sloper.Output.GarmentPNG`, for the tab, the PNG export and the API, and `Sloper.Output.GarmentSVG` draws it as SVG, so they match.

- Outlines are seam lines; sewn edges have a fine dashed line just inside. Allowance, notches, labels, grainlines and construction are left out; buttons, holes, stitching and fold lines (as plain lines) are drawn.
- Fill is the material's colour at full strength; a piece with no material is grey.
- **Shading:** each row of a piece follows a half cylinder between its left and right sides (`GarmentShade`, a pure function tested without the LCL), lit a little from the upper left, with side widths smoothed over nearby rows (`GarmentSpans`) so a sloping hem does not make it jump. A long narrow piece lying across (a waistband) is shaded down its columns instead. Seams get a soft shadow and highlight; each piece a drop shadow. Light direction and strength are preferences.

**Limits.** Pieces never bend beyond the dart warp, so flares, gathers and drape are not shown.
