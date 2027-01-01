# Importing Seamly2D patterns

Part of the [OpenSloper design](../opensloper-design-document.md). Built for the desktop, the CLI and the API (issue #607). What our own formulas needed for it is built too: see [Design app](design-app.md).

A user opens a Seamly2D pattern (`.sm2d`, or the older `.val`) and gets an OpenSloper pattern that still follows the measurements. Nothing is flattened to fixed coordinates. What cannot be carried over is listed.

- [What the patterns use](#what-the-patterns-use)
- [Decisions](#decisions)
- [Drawing tools](#drawing-tools)
- [Formulas](#formulas)
- [Names](#names)
- [Measurements](#measurements)
- [Pieces](#pieces)
- [The report](#the-report)
- [Where the code goes](#where-the-code-goes)
- [Testing](#testing)
- [Steps](#steps)

## What the patterns use

Counted in the 54 readable patterns in Seamly2D's repository. They are samples and test files, so real patterns may differ.

| | |
| --- | --- |
| File versions | 0.2.0 to 0.7.4, 23 of them 0.2.4 |
| Size | 78 drawn objects in the middle one, 348 in the largest |
| Tools | 48 patterns use only tools in the first table below |
| Pieces | 235, in 45 patterns |
| Draft blocks | More than one in 28 patterns |
| Measurement file | Named by 44: 27 individual, 17 multi-size |

## Decisions

| Question | Decision | Why |
| --- | --- | --- |
| What the result is | A new pattern with no file name, so Save asks where | The Seamly2D file is never written to |
| One thing that cannot be mapped | It is left out with what is built on it, and listed. The rest is imported | Most of a pattern is worth having |
| A file that cannot be read | Refused, with nothing changed | As a measurement file is |
| Points Seamly2D places from pairs of points | Construction lines are added where no line is drawn | Our crossings and feet are on edges |
| Several draft blocks | One draft. Each block keeps its place | We have one canvas |
| Exporting to Seamly2D | Not planned | Our features have no match there |
| Patterns from Valentina | Read up to the version the two programs share. A later one is refused, saying so | Valentina's format has moved on since |

## Drawing tools

Every tool maps to operations we have. The number is how often it is used.

| Seamly2D tool | Used | Ours |
| --- | --- | --- |
| `alongLine` | 1,209 | Point between points by ratio, when the length is a share of the line. Otherwise an offset at `direction(A, B)`, which may go past the ends, as theirs may |
| `line` | 1,043 | Line |
| `endLine` | 992 | Offset point, polar |
| `normal` | 432 | Offset at `direction(A, B) + 90`, plus its own angle |
| `simple` curve | 152 | Curve. Each handle is `distance(A, B) * 0.3905` times its two factors |
| `simpleInteractive` curve | 97 | Curve, angles and lengths as they are |
| `pointOfIntersection`, `intersectXY` | 172 | Free point at `A.x`, `B.y` |
| `path`, `pathInteractive` | 144 | Curve path. A node whose two handles are not in line is a corner |
| `single` | 110 | Free point |
| `lineIntersect` | 102 | Intersection, both edges extended |
| `cutSpline`, `cutSplinePath`, `cutArc` | 106 | Point along the edge, and its two split parts |
| `curveIntersectAxis`, `lineIntersectAxis` | 75 | Point projected at an angle |
| `height` | 36 | Point projected square to the edge |
| `cubicBezier`, `cubicBezierPath` | 25 | Curve or curve path, its handles read from the control points with `distance` and `direction` |
| `bisector` | 19 | Offset at `bisect(direction(B, A), direction(B, C))`. Of a straight line, a quarter turn on from the first direction, and listed |
| `pointOfContact`, `shoulder` | 33 | Circle and edge, extended |
| `rotation`, `moving`, `flippingByLine`, `flippingByAxis` | 22 | Rotate, move, mirror, with the same suffix. More than 100 things copied at once are several operations |
| `simple` arc, `arcWithLength` | 19 | Arc, always anticlockwise, so the end angle is the start plus the turn to it. The second's is worked out from its length |
| `pointOfIntersectionCircles`, `pointOfIntersectionArcs` | 5 | Circle and circle; intersection of the two arcs |

These are rare, and need several objects each:

| Seamly2D tool | Used | Ours |
| --- | --- | --- |
| `triangle` | 5 | The circle on the two points as diameter, crossing the axis, extended |
| `trueDarts` | 2 | One base point turned about the dart's tip, a crossing with the dart's leg, and the crossing turned back. It names two points |
| `pointFromCircleAndTangent` | 2 | Circle and circle, the second circle having the point and the centre as its diameter |
| `pointFromArcAndTangent` | 1 | That circle and the arc |
| `pointOfIntersectionCurves` | 1 | Intersection |
| `elArc` | 1 | Curve path through points on the ellipse |

An elliptical arc as a curve path:

- It is one edge, so its length, a cut and a piece work as for any curve.
- A curve for a quarter is within 0.03% of the larger radius, so under 0.1 mm at 300 mm. An arc whose ends are on the axes has a curve for each quarter. Any other has four, whatever its turn.
- The ends of the two radii are points, and so are the nodes. Their formulas use those two points, so the arc follows the measurements.
- A handle points the way of the ellipse's point a quarter turn on, seen from the centre. A whole ellipse so needs only four points.
- The start and end angles are directions from the centre, before the rotation. Seamly2D starts its drawn arc a little away from that direction when it is not on an axis, though it places its start point there. Ours starts in the direction, and is listed.

Points the import adds for itself are named `Help1`, `Help2` and so on, never as one of the pattern's own.

Rules for all of them:

- **A line drawn with a point** (`typeLine`) becomes a construction line. With `none`, no line is made.
- **Which crossing.** Where there are two, Seamly2D picks by a rule, such as the nearest. The import works the pattern out as it goes, and sets `pick` to the crossing that rule gives at the values now.
    - `pointOfContact` takes the crossing between the line's two points. When both or neither are, it takes the one nearer the first point, and of two as near, the one towards the second.
    - `shoulder` takes the crossing past the line's second point. When there is none, Seamly2D uses that second point. Ours stays on the circle, and is listed.
    - The circles of `pointOfIntersectionCircles` cross first on the right in Seamly2D, and on the left in ours.
    - `pointOfIntersectionArcs` and `pointFromArcAndTangent` take the crossing that is on the arcs. When both are, their first is on the right, going from the first centre to the second, or from the point to the centre.
    - `pointOfIntersectionCurves` takes the highest or the lowest, and of two as high, the one furthest left or right.
    - `triangle` takes the crossing ahead along the axis. Seamly2D finds it in steps of a quarter of a millimetre, and ours is exact. When the axis does not cross between the two points there is no right angle, and ours is an error.
    - `curveIntersectAxis` looks ahead along its angle first, and behind only when nothing is there. Ours takes the nearest either way. Where they differ, the point is made where a line crosses the curve.
- **A cut** past an end of its curve is kept 1 mm inside, as theirs is, and listed. Only a cut that needs it at the values now has this in its formula. Without measurements that cannot be told, so the cut is listed.
- **The two parts of a cut** are made when a formula, a tool or a piece uses one. Seamly2D does not draw them, and unused ones would hide the curve.
    - Files refer to them by the point's ID plus 1 and 2. Formulas read them by the names of their ends.
- **A full circle** starts at 0° in ours. One that starts elsewhere is listed, as cuts are measured from the start.
- **A move that turns with no centre chosen** turns about the middle of what it moves. It is left out.
- **Two points in one place** have no direction. A point placed from them is an error in ours, where Seamly2D puts it somewhere. It is listed.
- **Line colours, widths and styles** are left out.

## Formulas

The formulas are read as Seamly2D reads them and written in ours. They are never copied as they are: `sin(30)` is valid in both and means different things.

| Seamly2D | Ours |
| --- | --- |
| `waist_circ`, `@custom` | `@waist_circumference`, `@custom` |
| `#ease` | `#ease` |
| `Line_A_B`, `AngleLine_A_B` | `distance(A, B)`, `direction(A, B)` |
| `CurrentLength` | `distance` of the line's two points. All 86 uses are in `alongLine`; `CurrentLength / 2` becomes the ratio 0.5 |
| `Spl_A_B`, `SplPath_A_B`, `Arc_A` | The edge's `.length` |
| `Angle1Spl_A_B`, `RadiusArc_A` and the like | The edge's `.angle1`, `.angle2`, `.radius`. An arc's angles are its own formulas, as theirs are measured from the centre. The end angle is as they wrote it, without the turns ours adds |
| `C1LengthSpl_A_B` | The curve's handle length formula, written out: ours has no such property |
| `SplPath_A_B_Seg_4`, one part of a curve path | The `.length` of a curve drawn along that part, with the path's own handles, as ours has only the whole length. It is made when a formula reads it |
| `sinD(x)`, `asinD(x)` | `sin(x)`, `asin(x)` |
| `sin(x)`, `atan(x)`, in radians | `sin(x * 180 / PI)`, `atan(x) * PI / 180` |
| `fmod(x; y)` | `sign(x) * mod(abs(x), abs(y))`, as the two differ for negative numbers |
| `rint` | `round`. They differ only for a negative half: `rint(-2.5)` is -2, and ours is -3 |
| `max(a; b)` | `max(a, b)`. With one value, the value itself, as ours takes two or more |
| `a < b < c` | `(a < b) < c`, which is how theirs works it out |
| `log2`, the hyperbolic functions, `degTorad`, `radTodeg`, `_e` | Written out with `ln`, `exp` and `PI` |

- A number is in the pattern's unit in both programs, and we have the same units: mm, cm and in.
- Seamly2D's variables (increments) read only measurements and other variables, as ours do.
- `height` is a measurement in some files and the size table's own height in others. Fourteen patterns read it.

## Names

Ours are letters, digits and underscore, and `a` is the same as `A`. Three things need changing:

| Problem | In | What happens |
| --- | --- | --- |
| Letters we do not allow, such as Cyrillic or `ä` | 21 patterns, 18 of them with Cyrillic | Written in Latin letters: `ä` becomes `a`, `Ш` becomes `Sh` |
| The same name in two draft blocks | 12 patterns | The second takes the next free number |
| `a` and `A` both used | 2 patterns | The same |

- Writing names in Latin letters is for now. Allowing any alphabet belongs with translating the apps (see [Open items](open-items.md)), and the import then keeps such names as they are.
- Latin letters with accents, Greek, Cyrillic and Armenian ones have a match. A letter with none is left out. A name with none at all is `P`, `P2` and so on.
- Any other character, as in `A'`, becomes an underscore.
- A name that can stay does, even when an earlier one would become the same: with `А` in Cyrillic and `A` in Latin letters, the Latin one keeps its name.
- Names of functions and `PI` are numbered as when any pattern opens.
- Formulas hold IDs, so a changed name breaks nothing.
- Seamly2D's formulas use names, and the last one drawn counts. When that one was left out, so is what reads it: an earlier point or curve of the same name is never used instead.
- A curve is given its Seamly2D name, `Spl_A_B`, so the user finds it.
- A copy is named as Seamly2D names it, its source's name with the suffix, and follows the same rules.

## Measurements

- A key is translated with the catalogue, by the same code that imports a measurement file, so the two always agree.
- A name the catalogue does not know is written in Latin letters, as a point's is. One that is a valid key already stays, even `_1`, which has no letter. Two names may then have one key, as with `@reach` and `@réach`. Each import numbers them in the order it meets them, so the report asks the user to check.
- When the measurement file the pattern names is beside it, the import converts it too, and the first save puts it beside the pattern. When a file of that name with other measurements is there by then, as after an earlier import, the user chooses which to use (see [Tours](tours.md#a-tours-measurements)). When the one it names is not there, the desktop app asks for it.
- Only the pattern's own folder is looked in, by the file's name. A pattern from someone else never makes the import read a file elsewhere.
- Without it the pattern still opens. Its measurements are missing, as for any pattern. The crossings cannot be chosen then, so the first is taken, or for a curve and an axis the nearest, and the report says so.

## Pieces

A Seamly2D piece lists points and curves, in order round it.

| Seamly2D | Ours |
| --- | --- |
| Two points in a row | The line between them. 434 of about 1,100 such sides are not drawn, so an outline line is added |
| A curve | The edge, reversed when it is marked so |
| A curve with the node next to it partway along | The split part. Seamly2D uses the curve only from or to that node |
| An arc that meets nothing at an end | A point is made at that end, for the line to the next node |
| Part of a cut curve | The split part |
| Seam allowance width | The piece's allowance, or none when it is turned off |
| Width before and after a node | The edge's own allowance. An edge with two different widths takes the first, and is listed |
| Notch on a node | Notch at the point. Its shape is ours |
| Grainline, when shown | Grainline at its angle, or between its two anchor points. When not shown, upright, as for any new piece |
| Internal paths | Marking lines: cut lines when marked so, and otherwise placement lines |
| Quantity, material | Cut count, and a material named as theirs: fabric, lining, interfacing, interlining. A piece cut from several takes the first, and is listed |
| On fold | Listed, for the user to choose the fold edge |
| Seam allowance that follows its own path, or is part of the outline already | Left out, and listed |
| Labels, letter, place in the layout | Left out |

- Edges round a piece are outlines, and other edges construction.
- Whether two nodes meet is measured at the values now. Without measurements it is worked out from the points the edges end at, and the piece is listed to check when that is not enough.
- A piece is not made, and is listed, when:
    - something on its outline was left out
    - it uses one edge twice, as for a line out and back
- United pieces are not made, as their outline is not in the drawing. The pieces they came from are, when the file still has them.
- A line on a piece's outline cannot be a marking line too, so that part of an internal path is left out.
- Every edge is cut and drawn before the first piece is made, as cutting an edge changes the pieces already on it.

## The report

The import ends with a report, in the form the measurement import has. It lists:

- names changed, old and new
- what was left out, and why, with the rest of a file that has more than a pattern can hold
- what the user should check: crossings chosen without measurements, a fold to set, points in one place
- objects that are in error once evaluated
- measurements the pattern uses and its file does not have

In a window, what was left out comes first. Names changed come last, as there are often many.

## Where the code goes

| Unit | What it does |
| --- | --- |
| `Sloper.Core.SeamlyFormula` | One formula from theirs to ours |
| `Sloper.Core.SeamlyNames` | Names in Latin letters, made unique |
| `Sloper.Core.SeamlyPattern` | Reads the file and builds the pattern |
| `Sloper.Core.SeamlyXML` | Reads their XML, for both imports. `Sloper.Core.XMLCheck` looks at it first, as it does for SVG stamps |
| `Sloper.Core.SeamlyFormat` | The measurement import. The pattern import shares its key translation |
| `Sloper.Editor.SeamlyImport` | Opens one in a document with its measurements, and writes the report's lines. The windows and the API use it |
| `Sloper.UI.ReportWindow` | The desktop's report window, for measurement files too |

- **Safety.** The file comes from anyone, so it is read with the limits of [Data standards](data-standards.md) and no external entities, as measurement files are. Elements more than 100 deep are refused, as freeing them would run out of stack. So is text that is not in UTF-8, whose depth is not checked.
    - A formula of theirs has at most 2,000 bytes, and a pattern reads at most as many measurements as a measurement file can hold. What is over is left out, and the report says so.
    - Names made from other names, such as a copy's, are cut at 256 characters.
    - A measurement file of theirs is at most as large as one of ours, 4 MB.
- **Desktop:** **File → Import Seamly2D Pattern…**
    - The pattern takes the place of the one open, which is saved first if the user wants.
    - It is new and has no file, so Save asks where.
    - The measurement file beside it is used. When the one it names is not there, the user is asked to choose it, as the drawing and the choice of crossings need it.
    - The report is shown at the end.
- **Web:** not offered, until someone asks for it.
    - Seamly2D is a desktop app, so its users have a desktop.
    - An import is done once, and mended after. That is easier there.
    - The saved pattern opens in the web app like any other, and the user guide says so.
    - `Sloper.Editor.SeamlyImport` has what the web would share. It would still need the catalogue in the engine, a way to choose the files, and the report window. The **Files** tab could have it, so the toolbar gets no button.
- **CLI:** `opensloper-cli import PATTERN --output NAME.sloper`, which prints the report.
    - It converts the measurement file beside the pattern, or the one given with `-m`, and saves it beside the new pattern.
    - A converted file already there is used as it is, since the user may have changed it.
    - Without `--output`, a pattern already there is not replaced.
- **API:** `import_pattern`, from a path or text, in place of the pattern open.
    - The result is unsaved, and the answer has the report.
    - It uses the measurement file beside the pattern, or the one given.
    - A converted file is held in memory and written beside the pattern on the first save (`OpenUnsaved`), so importing writes nothing.
    - As with `open`, a window refuses it, and the app's own assistant is not offered it.
    - The web engine has no catalogue file, so there it is refused.

## Testing

- A small file of our own for each tool, with coordinates worked out from the tool's definition.
- Whole patterns, compared with what Seamly2D itself exports. Its samples are not copied into our repository, as their authors and terms are not stated. They are checked by hand.
- Broken, huge and hostile files.

## Steps

Each is one pull request.

1. Formulas and names, with their tests. Nothing to see yet. **Built.**
2. Points and lines, measurements, the report, and the CLI and API, in two parts:
    1. The import itself and the CLI's `import`. Something to try. **Built.**
    2. The API's `import_pattern`. **Built.**
3. Curves, cuts, arcs and transforms. **Built.**
4. Pieces. **Built.**
5. The rare tools. **Built.**
6. The desktop app. **Built.**
7. The user guide. **Built.**
