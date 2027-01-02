---
description: "OpenSloper's file formats: patterns, measurement files, layouts and drapes as JSON, each with a JSON Schema and an example."
---

# File formats

!!! note

    This page is generated from the program by `opensloper-cli doc files`; do not edit it by hand.

The apps keep their files as JSON text, so other programs, scripts and assistants such as Claude can read and write them. Each kind of file is described here, and by a JSON Schema that a validator can check a file against.

## Rules for every file

- The file is UTF-8 JSON with one object at the top. Its `format` says what kind of file it is and its `version` which version of that format; a program refuses a file newer than it knows.
- Lengths in measurement and layout files are millimetres. A pattern's formulas are in the pattern's own `units`; a number may also carry its unit, as `2in`.
- Objects have IDs, whole numbers above 0 that never change and are never reused. Other objects and formulas refer to them by ID: a member such as `base` holds the number, and formula text writes it in braces, `{12}`. Names are for people: letters, digits and underscore, not starting with a digit.
- File names inside a file are relative to that file's folder unless absolute, and written with `/`.
- The apps write every member in a fixed order, two spaces to a level, with numbers in the shortest form that reads back exactly and `.` as the decimal point, so files compare well in version control.
- Members marked required must be there for the file to load. Others may be left out of a file written by hand, and take their defaults. A file that does not load says why, and nothing of it is used.
- The schemas list exactly the members the apps write. The apps also read a few members older files have, which the schemas leave out.
- Every file has a `version`. The apps read a file of any version from 1 up to the one they write, bringing an older file up to date as they load it, and save it at the current version; they refuse a file newer than they know, made by a later release.
- Text and lists have limits, given with each member of a pattern, measurement, layout, drape, drape result or fit view file. A formula holds at most 1000 characters, as stored, with IDs. Characters are counted as Unicode code points, not bytes. A pattern, layout or drape file is at most 32 MB, a measurement file 4 MB and a drape result or fit view 256 MB. A file over a limit does not load, and the message names the member.

## Pattern (`.sloper`)

Made by opensloper-design. It holds the definitions only: the formula for each point and line, and which edges make each piece. Positions are worked out again every time it opens.

Version 1. JSON Schema, for files of this version: [pattern.schema.json](schemas/pattern.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `pattern` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1. The apps read every older version and always write the current one; they refuse a file newer than they know |
| `units` | one of: `mm`, `cm`, `in` |  | The unit of the numbers in formulas |
| `notes` | text, at most 10000 characters |  | Notes about the pattern |
| `measurementFile` | text, at most 1024 characters |  | The measurement file last used with it, relative to the pattern's folder unless absolute, with / between folders; empty when there is none |
| `identity` | text, at most 64 characters |  | Tells the pattern from others when objects are pasted; made when the pattern is |
| `nextId` | whole number |  | The next ID to hand out, above every ID in the file, so deleted IDs are never reused; when left out, one above the highest ID |
| `variables` | list, at most 2000 items |  | The # variables, in the order they were made |
| `variables[].id` | whole number | yes | The variable's ID; IDs are unique across variables, materials and objects |
| `variables[].name` | text, at most 64 characters | yes | The name formulas use after # |
| `variables[].formula` | formula | yes | Its value, in ID form: another object is written {12} |
| `variables[].description` | text, at most 500 characters |  | What it is for |
| `objects[]` | list of at most 20000 items, each object |  | The points, edges, transforms, pieces, seams and notes, in the order they were made, each after every object it uses; their members are on the Operations and objects page |
| `materials` | list, at most 100 items |  | The materials pieces are cut from; left out while the only one is the untouched Main |
| `materials[].id` | whole number | yes | The material's ID |
| `materials[].name` | text, at most 64 characters | yes | Its name, unique in the pattern |
| `materials[].color` | text, at most 7 characters | yes | Its colour, as #RRGGBB |
| `materials[].fill` | one of: `tint`, `hatch` |  | How its pieces are filled on screen and in print |
| `materials[].allowance` | number |  | The seam allowance of its pieces, in the pattern's unit, when it has its own |
| `materials[].width` | number |  | How wide it is, in the pattern's unit; a width alone is a roll. Pieces wider are problems |
| `materials[].length` | number |  | How long a sheet of it is, in the pattern's unit, with a width; left out for a roll |
| `materials[].allowTurns` | true or false |  | Whether pieces may lie a quarter turn round on it, for material with no grain |
| `materials[].fabric` | one of: `cotton`, `silk`, `jersey`, `wool`, `denim`, `canvas`, `leather` |  | How it drapes in Blender, from the drape app; left out, it drapes as cotton |
| `view` | group |  | How the design app last showed the pattern; not part of undo |
| `view.zoom` | number |  | The zoom |
| `view.centre[]` | list of at most 1000 items, each number |  | The point in the middle of the window, as x and y in mm |
| `view.hiddenRoles[]` | list of at most 1000 items, each one of: `construction`, `outline`, `placement`, `stitch`, `fold`, `cut`, `skive`, `edgeFinish` |  | The kinds of line hidden on the canvas |
| `view.hideAnnotations` | true or false |  | Whether notes are hidden |
| `view.hiddenPieces[]` | list of at most 20000 items, each whole number |  | Pieces hidden on the canvas, by ID, with what only they use; they still print |
| `view.isolate` | whole number |  | The piece worked on alone on the canvas, by ID; everything it does not use is dimmed |
| `view.pieceOrder[]` | list of at most 20000 items, each whole number |  | Pieces in drawing order on the canvas, lowest first, by ID; a piece not listed goes on top |

Each entry in `objects` is an object whose members depend on its `type`; they are listed on [Operations and objects](operations.md).

### Example

```json
{
  "format": "pattern",
  "version": 1,
  "units": "cm",
  "notes": "",
  "measurementFile": "bill.slm",
  "nextId": 6,
  "variables": [
    {
      "id": 1,
      "name": "ease",
      "formula": "2",
      "description": "Ease at the waist"
    }
  ],
  "objects": [
    {
      "id": 2,
      "type": "freePoint",
      "name": "A",
      "x": "0",
      "y": "0"
    },
    {
      "id": 3,
      "type": "offsetPoint",
      "name": "B",
      "base": 2,
      "mode": "polar",
      "length": "@waist / 4 + {1}",
      "angle": "0"
    },
    {
      "id": 4,
      "type": "line",
      "start": 2,
      "end": 3,
      "role": "outline"
    }
  ],
  "materials": [
    {
      "id": 5,
      "name": "Main",
      "color": "#5B8DB8",
      "fill": "tint",
      "allowance": 1.5
    }
  ]
}
```

## Measurements (`.slm`)

Made by opensloper-measurements: one person's measurements, with a value each, or a size table, with a value for each size. Patterns refer to a measurement by its key, as @waist.

Version 1. JSON Schema, for files of this version: [measurements.schema.json](schemas/measurements.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `measurements` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1. The apps read every older version and always write the current one; they refuse a file newer than they know |
| `units` | one of: `mm` |  | Always mm: values in this file are millimetres |
| `name` | text, at most 100 characters |  | Whose measurements, or the name of the size table |
| `notes` | text, at most 10000 characters |  | Notes, such as how they were taken |
| `sizes[]` | list of at most 100 items, each text, at most 32 characters |  | A size table's sizes, as named; left out for one person's set |
| `measurements` | list, at most 2000 items | yes | The measurements, in the order shown |
| `measurements[].key` | text, at most 64 characters | yes | The name patterns use after @; letters, digits and underscore |
| `measurements[].value` | number |  | The value, in a set with no sizes |
| `measurements[].values[]` | list of at most 100 items, each number or null |  | In a size table, one value for each size in order; null for a size with no value |
| `measurements[].description` | text, at most 500 characters |  | What is measured |

### Example

```json
{
  "format": "measurements",
  "version": 1,
  "units": "mm",
  "name": "Block sizes",
  "notes": "",
  "sizes": [
    "36",
    "38"
  ],
  "measurements": [
    {
      "key": "waist",
      "values": [
        700,
        740
      ],
      "description": "Waist circumference"
    },
    {
      "key": "back_length",
      "values": [
        405,
        null
      ],
      "description": "Nape to waist"
    }
  ]
}
```

## Layout (`.slayout`)

Made by opensloper-publish: where the pieces of one or more patterns go on the pages, roll or material, and how they print. Positions are plain numbers in mm, from the top left, y down.

Version 1. JSON Schema, for files of this version: [layout.schema.json](schemas/layout.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `layout` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1. The apps read every older version and always write the current one; they refuse a file newer than they know |
| `units` | one of: `mm` |  | Always mm: values in this file are millimetres |
| `name` | text, at most 100 characters |  | The layout's name, for the title block |
| `nextId` | whole number |  | The next source ID to hand out |
| `sources` | list, at most 100 items | yes | The patterns laid out, each with the measurements to draw it with |
| `sources[].id` | whole number | yes | The source's ID, which placements refer to |
| `sources[].pattern` | text, at most 1024 characters | yes | The pattern file, relative to the layout's folder, with / between folders |
| `sources[].measurementFile` | text, at most 1024 characters |  | The measurement file, relative to the layout's folder, with / between folders; the pattern's own when left out |
| `sources[].size` | text, at most 32 characters |  | The size, for a size table; its first size when left out |
| `sources[].sizes[]` | list of at most 100 items, each text, at most 32 characters |  | The sizes each piece is drawn at, over each other as one nest, for a size table; fewer than two are a single size. `size` is then the main one, which must be listed; the middle one when left out. All the sources together have at most 200 |
| `output` | group |  | What the layout prints on and how |
| `output.kind` | one of: `tiled`, `large`, `projector`, `material` |  | tiled: pages taped together; large: a roll; projector: shown on the material; material: a sheet of material for a cutting machine |
| `output.rollWidth` | number |  | The roll's width, for large |
| `output.paper` | text, at most 64 characters |  | The paper size, A4, A3 or Letter, or a name of your own with its width and height |
| `output.paperWidth` | number |  | The paper's width, for a size of your own |
| `output.paperHeight` | number |  | The paper's height, for a size of your own |
| `output.margin` | number |  | The edge of the paper left blank |
| `output.overlap` | number |  | How far tiles overlap |
| `output.marks` | one of: `diamond`, `none`, `halfCircle` |  | The marks for lining up tiles |
| `output.fill` | one of: `none`, `tint`, `hatch` |  | How pieces are filled; none when left out |
| `output.nestSeamLines` | true or false |  | Whether a nest shows the seam line of each of its sizes; when left out it does not |
| `output.profile` | text, at most 64 characters |  | The cutting machine profile, from the settings |
| `output.outputProfile` | text, at most 64 characters |  | The output profile, from the settings, which chooses what prints |
| `output.materialWidth` | number |  | The material's width, for material |
| `output.materialLength` | number |  | The material's length, for material; 0 or left out for as long as needed |
| `output.allowTurns` | true or false |  | Whether a piece may lie across the grain, for material |
| `output.material` | text, at most 64 characters |  | Only pieces cut from this material, by name |
| `output.excludedPages[]` | list of at most 1000 items, each text, at most 64 characters |  | Pages left out of the print, by their captions |
| `placements` | list, at most 5000 items |  | Where each copy of each piece lies |
| `placements[].source` | whole number | yes | The source the piece is from |
| `placements[].piece` | whole number | yes | The piece's ID in that source's pattern |
| `placements[].copy` | whole number |  | Which copy, from 1, for a piece cut more than once |
| `placements[].x` | number | yes | The left of the piece's cutting line, after turning and flipping |
| `placements[].y` | number | yes | The top of the piece's cutting line, after turning and flipping |
| `placements[].rotation` | whole number |  | The turn in degrees, a multiple of 90, anticlockwise |
| `placements[].flipped` | true or false |  | Whether the piece is flipped over, before it is turned |
| `sheetNotes` | list, at most 200 items |  | Text placed on the sheet, not on a piece |
| `sheetNotes[].text` | text, at most 2000 characters | yes | The text; it may hold fields such as {date} |
| `sheetNotes[].x` | number | yes | Its left |
| `sheetNotes[].y` | number | yes | Its top |
| `sheetNotes[].size` | number |  | Its size in points |
| `sheetNotes[].align` | one of: `left`, `centre`, `right` |  | How its lines line up |
| `sheetNotes[].box` | true or false |  | Whether it has a white box behind it |
| `sheetNotes[].font` | text, at most 64 characters |  | The font family it prints in; left out for the default sans-serif |
| `sheetNotes[].bold` | true or false |  | Whether it is bold |
| `sheetNotes[].italic` | true or false |  | Whether it is italic |
| `titleBlock` | group |  | The title block; no title block when left out |
| `titleBlock.corner` | one of: `bottomRight`, `bottomLeft`, `topRight` |  | The corner of the page it sits in |
| `titleBlock.fields[]` | list of at most 1000 items, each one of: `pattern.name`, `measurements.name`, `layout.name`, `date`, `cutlist`, `materials`, `materialneeded` |  | What it shows, in order |
| `titleBlock.everyPage` | true or false |  | Whether it is on every page, not only the first |

### Example

```json
{
  "format": "layout",
  "version": 1,
  "units": "mm",
  "name": "Skirt, A4",
  "nextId": 2,
  "sources": [
    {
      "id": 1,
      "pattern": "skirt.sloper",
      "measurementFile": "sizes.slm",
      "size": "38"
    }
  ],
  "output": {
    "kind": "tiled",
    "rollWidth": 914,
    "paper": "A4",
    "margin": 6,
    "overlap": 10,
    "marks": "diamond"
  },
  "placements": [
    {
      "source": 1,
      "piece": 42,
      "copy": 1,
      "x": 20,
      "y": 20,
      "rotation": 0,
      "flipped": false
    }
  ],
  "titleBlock": {
    "corner": "bottomRight",
    "fields": [
      "pattern.name",
      "measurements.name",
      "date"
    ],
    "everyPage": false
  }
}
```

## Drape (`.sdrape`)

Made by opensloper-drape: the pieces of one or more patterns placed round a body in 3D, for draping in Blender. Positions are in mm: x to the body's left, y towards its back, z up, the body facing -y with its feet at z = 0.

Version 1. JSON Schema, for files of this version: [drape.schema.json](schemas/drape.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `drape` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1. The apps read every older version and always write the current one; they refuse a file newer than they know |
| `units` | one of: `mm` |  | Always mm: values in this file are millimetres |
| `name` | text, at most 100 characters |  | The drape's name |
| `nextId` | whole number |  | The next source ID to hand out |
| `sources` | list, at most 100 items | yes | The patterns placed, each with the measurements to draw it with |
| `sources[].id` | whole number | yes | The source's ID, which placements refer to |
| `sources[].pattern` | text, at most 1024 characters | yes | The pattern file, relative to the layout's folder, with / between folders |
| `sources[].measurementFile` | text, at most 1024 characters |  | The measurement file, relative to the layout's folder, with / between folders; the pattern's own when left out |
| `sources[].size` | text, at most 32 characters |  | The size, for a size table; its first size when left out |
| `body` | group |  | The body the pieces are placed on |
| `body.kind` | one of: `measurements`, `none` | yes | measurements: a generic body built from a measurement set; none: no body, for accessories |
| `body.measurementFile` | text, at most 1024 characters |  | The body's measurement file, relative to the drape file's folder, with / between folders; the first source's when left out |
| `body.size` | text, at most 32 characters |  | The body's size, for a size table; the first source's when left out |
| `body.arms` | true or false |  | Whether the figure has its arms, true when left out; false leaves them and the hands out, so a full skirt does not catch on them |
| `gap` | number |  | How far pieces are placed off the body and apart across a seam |
| `layerGap` | number |  | How far each layer out adds to a zone placement's clearance; 5 when left out |
| `placements` | list, at most 5000 items |  | Where each copy of each piece is placed; a copy not listed is left out |
| `placements[].source` | whole number | yes | The source the piece is from |
| `placements[].piece` | whole number | yes | The piece's ID in that source's pattern |
| `placements[].copy` | whole number |  | Which copy, from 1, for a piece cut more than once |
| `placements[].position[]` | list of at most 1000 items, each number |  | Where the piece's anchor goes: x, y and z. The anchor is the middle of its grainline, else the middle of its seam line's extent. Needed unless the piece is placed in a zone |
| `placements[].rotation[]` | list of at most 1000 items, each number |  | The turns in degrees about x, then y, then z, anticlockwise looking from the positive end of each axis: Blender's XYZ Euler angles. Unturned, a piece stands upright facing -y, as drawn. Needed unless the piece is placed in a zone |
| `placements[].zone` | one of: `torso_front`, `torso_back`, `torso_left`, `torso_right`, `arm_left_front`, `arm_left_back`, `arm_right_front`, `arm_right_back`, `leg_left_front`, `leg_left_back`, `leg_right_front`, `leg_right_back` |  | The part of the body the piece is placed on, instead of a position and rotation. Its anchor goes on the body there, the right side facing out and the top up the part, so it follows the body when the measurements change |
| `placements[].level` | formula |  | Needed with a zone: where on the zone, as a formula in mm. On the torso it is a height; on an arm or a leg a distance down it from the armhole or the crotch. The zone's levels are its variables: #crotch, #hip, #high_hip, #waist, #bust, #armpit, #shoulder and #neck on the torso, #knee, #calf and #ankle on a leg, #elbow and #wrist on an arm. The body's measurements can be used too, as @height_waist |
| `placements[].around` | number |  | Degrees round the body from the zone's centre, anticlockwise seen from above (from the shoulder for an arm); 0 when left out. From the front, 90 reaches the body's left side |
| `placements[].clearance` | number |  | How far out from the body the anchor is placed; the gap when left out |
| `placements[].spin` | number |  | The piece's turn in degrees in its own plane, anticlockwise seen from its right side, as for a piece on the bias; 0 when left out |
| `placements[].wrap` | true or false |  | Whether the piece is curved round the body; true when left out. False places it flat |
| `placements[].layer` | whole number |  | The copy's layer, 0 innermost to 20; 0 when left out. In a zone, each layer adds the layer gap to the clearance |
| `placements[].frozen` | true or false |  | Whether the copy keeps its starting shape in the simulation; false when left out |
| `placements[].strengthen` | number |  | How many times stiffer than its fabric the copy is, from 1 to 10, as with interfacing; 1 when left out |
| `placements[].attached[]` | list of at most 1000 items, each whole number |  | The IDs of the piece's edges held to the body in Blender, as a waist or a strap's end, or held where they are placed when there is no body |

### Example

```json
{
  "format": "drape",
  "version": 1,
  "units": "mm",
  "name": "Skirt",
  "nextId": 2,
  "sources": [
    {
      "id": 1,
      "pattern": "skirt.sloper",
      "measurementFile": "sizes.slm",
      "size": "38"
    }
  ],
  "body": {
    "kind": "measurements"
  },
  "gap": 20,
  "placements": [
    {
      "source": 1,
      "piece": 42,
      "copy": 1,
      "position": [
        0,
        -170,
        900
      ],
      "rotation": [
        0,
        0,
        0
      ],
      "attached": [
        12
      ]
    }
  ]
}
```

## Blender scene (`.blender.json`)

Written by opensloper-cli drape from a drape file, for Blender's cloth simulation, and never read back. Its meshes are OBJ files beside it, in mm with the drape's axes: the pieces', each in its own frame with its anchor at the origin and the right side of the fabric facing -y, and the body's, as placed. Vertices are counted from 0 within each object, in the order the OBJ file lists them.

Version 1. JSON Schema, for files of this version: [blender.schema.json](schemas/blender.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `blender` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1 |
| `units` | one of: `mm` | yes | Always mm: values in this file are millimetres |
| `name` | text |  | The drape's name |
| `pieces` | text | yes | The pieces' OBJ file, relative to this file's folder: one object for each entry of objects, in the same order and with the same names |
| `body` | text |  | The body's OBJ file, relative to this file's folder; left out when the drape has no body |
| `spacing` | number | yes | About how far apart the meshes' points are |
| `sewingFrames` | whole number | yes | The frames the seams are sewn in before gravity comes on: 40, or 10 when re-draped from the last result, as its seams are sewn already. The script's --sewing-frames overrides it |
| `hash` | text | yes | SHA-1 of this file without its hash and draftHash, and of both OBJ files, as 40 lowercase hex digits with no 0x: the script copies it into the result it writes, so a result is only ever laid on the meshes it was draped from |
| `draftHash` | text | yes | The hash this export would have with every piece placed and the sewing frames 40: the same as hash unless it was re-draped from the last result or given other sewing frames. OpenSloper checks a drape against it, to read the fit of a drape however it started |
| `objects` | list | yes | Every placed copy of a piece that could be meshed |
| `objects[].name` | text | yes | Its object's name in the OBJ file: the pattern file's name, the piece's and the copy |
| `objects[].source` | whole number | yes | The drape file's source the piece is from |
| `objects[].piece` | whole number | yes | The piece's ID in its pattern |
| `objects[].copy` | whole number | yes | Which copy of the piece, from 1 |
| `objects[].mirrored` | true or false | yes | Whether the copy is cut mirrored, as the left of a pair; its mesh is mirrored already |
| `objects[].material` | text |  | The name of the material it is cut from; left out when it has none |
| `objects[].fabric` | one of: `cotton`, `silk`, `jersey`, `wool`, `denim`, `canvas`, `leather` |  | The fabric of its material, which sets how it drapes; left out, it drapes as cotton |
| `objects[].color` | text | yes | The colour to show it in, as #RRGGBB |
| `objects[].vertices` | whole number | yes | How many vertices its mesh has |
| `objects[].position[]` | list, each number | yes | Where its origin goes: the object's location |
| `objects[].rotation[]` | list, each number | yes | Its turns in degrees, in Blender's XYZ Euler order: the object's rotation_euler |
| `objects[].curved` | true or false |  | True for a piece whose points in the pieces file are where it starts, in the scene's frame, and whose position and rotation are 0: one placed in a zone of the body with wrap, curved round the body, or one re-draped from the last result. Its UVs are still the flat piece's, in its own frame, its shape at rest |
| `objects[].grain` | three numbers: [x, y, z] | yes | The way its grain runs, length 1, in its own frame as its OBJ vertices are: along its grainline, or straight up the piece when it has none. The script turns it with the object, to work out stretch along and across the grain |
| `objects[].attached[]` | list, each whole number |  | Its vertices held to the body, or where they are placed when there is no body: those of its attached edges, from 0 |
| `objects[].frozen` | true or false |  | Whether the object keeps its starting shape: pinned in its pattern's cloth, or a collision object with no cloth when every object of its pattern is frozen; false when left out |
| `objects[].strengthen` | number |  | How many times its fabric's stretch, shear and bending stiffness the object has; 1 when left out |
| `seams` | list | yes | The seams between placed copies, each with the vertices it sews together |
| `seams[].source` | whole number | yes | The source the seam is from |
| `seams[].seam` | whole number | yes | The seam's ID in its pattern |
| `seams[].name` | text |  | The seam's name |
| `seams[].pairs` | list | yes | Pairs of vertices to sew together, each an object (its place in objects, from 0) and a vertex of it |
| `seams[].pairs[].first` | whole number | yes | The first vertex's object, from 0 |
| `seams[].pairs[].firstVertex` | whole number | yes | The first vertex, from 0 |
| `seams[].pairs[].second` | whole number | yes | The second vertex's object, from 0 |
| `seams[].pairs[].secondVertex` | whole number | yes | The second vertex, from 0 |

### Example

```json
{
  "format": "blender",
  "version": 1,
  "units": "mm",
  "name": "Skirt",
  "pieces": "skirt.pieces.obj",
  "body": "skirt.body.obj",
  "spacing": 10,
  "sewingFrames": 40,
  "hash": "3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26",
  "draftHash": "3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26",
  "objects": [
    {
      "name": "skirt Front 1",
      "source": 1,
      "piece": 42,
      "copy": 1,
      "mirrored": false,
      "material": "Main",
      "fabric": "cotton",
      "color": "#5B8DB8",
      "vertices": 412,
      "position": [
        0,
        -170,
        900
      ],
      "rotation": [
        0,
        0,
        0
      ],
      "grain": [
        0,
        0,
        1
      ],
      "attached": [
        0,
        1,
        2
      ]
    }
  ],
  "seams": [
    {
      "source": 1,
      "seam": 57,
      "name": "Side",
      "pairs": [
        {
          "first": 0,
          "firstVertex": 12,
          "second": 1,
          "secondVertex": 40
        }
      ]
    }
  ]
}
```

## Drape result (`.result.json`)

Written by the drape script beside the Blender scene once Blender has draped it, and read for the fit maps: where every vertex of each piece ended up. A result is used only with the export it was draped from, which its hash names.

Version 1. JSON Schema, for files of this version: [blender-result.schema.json](schemas/blender-result.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `blender-result` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1 |
| `units` | one of: `mm` | yes | Always mm: values in this file are millimetres |
| `hash` | text, at most 40 characters | yes | The hash of the Blender scene it was draped from, as that file gives it |
| `frame` | whole number | yes | The frame of the simulation the vertices are from: its last |
| `objects` | list, at most 5000 items | yes | Each object of the Blender scene, in the same order |
| `objects[].name` | text, at most 1104 characters | yes | The object's name, as the Blender scene gives it |
| `objects[].vertices[]` | list of at most 200000 items, each three numbers: [x, y, z] | yes | Where each vertex of the object ended up, in the order the pieces' OBJ file lists them, in mm with Blender's axes |

### Example

```json
{
  "format": "blender-result",
  "version": 1,
  "units": "mm",
  "hash": "3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26",
  "frame": 120,
  "objects": [
    {
      "name": "skirt Front 1",
      "vertices": [
        [
          -152.4,
          -118.07,
          982.5
        ],
        [
          -141.9,
          -121.33,
          981.76
        ]
      ]
    }
  ]
}
```

## Fit view (`.fitview.json`)

A drape's fit, worked out, for the web drape viewer: each draped piece, its mesh as drafted, the stretch and ease on it, and the body. Written by the drape app's File -> Export Fit View... and opensloper-cli drape --fit-view. It holds no pattern, formulas or measurements. Meshes are lists of numbers, three to a vertex or triangle.

Version 1. JSON Schema, for files of this version: [fit-view.schema.json](schemas/fit-view.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `fit-view` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1. The apps read every older version and always write the current one; they refuse a file newer than they know |
| `units` | one of: `mm` | yes | Always mm: values in this file are millimetres |
| `name` | text, at most 100 characters | yes | The drape's name |
| `frame` | whole number | yes | The frame of the simulation it is from: its last |
| `copies` | list, at most 5000 items | yes | Each draped copy of a piece |
| `copies[].name` | text, at most 1104 characters | yes | The copy's name, as the Blender scene gives it |
| `copies[].color` | text, at most 7 characters | yes | Its material's colour, #rrggbb |
| `copies[].summary[]` | list of at most 10 items, each text, at most 2000 characters |  | Its fit in words, as the drape app's Fit tab gives it |
| `copies[].vertices[]` | list of at most 600000 items, each number | yes | Where each vertex ended up, x, y and z in turn, in mm with Blender's axes |
| `copies[].points[]` | list of at most 400000 items, each number | yes | Each vertex as drafted, x and y in turn, in mm: the piece's mesh, a piece on a fold opened out |
| `copies[].triangles[]` | list of at most 1200000 items, each whole number | yes | Each triangle's three vertices in turn, from 0 |
| `copies[].stretch[]` | list of at most 800000 items, each number | yes | Each triangle's largest and smallest stretch in turn, 1 as drafted, below 1 squeezed |
| `copies[].ease[]` | list of at most 200000 items, each number |  | Each vertex's distance from the body in mm, below 0 inside it; left out without a body |
| `body` | group |  | The body the drape is on; left out when it has none, or when the body was not to be shared |
| `body.vertices[]` | list of at most 600000 items, each number | yes | Each vertex of the body, x, y and z in turn, in mm with Blender's axes |
| `body.triangles[]` | list of at most 1200000 items, each whole number | yes | Each triangle of the body's three vertices in turn, from 0 |

### Example

```json
{
  "format": "fit-view",
  "version": 1,
  "units": "mm",
  "name": "Skirt",
  "frame": 120,
  "copies": [
    {
      "name": "skirt Front 1",
      "color": "#4f7fb0",
      "summary": ["Stretch: 2.1% over 95% of it, 4.8% at most"],
      "vertices": [-152.4, -118.07, 982.5, -141.9, -121.33, 981.76, -147, -119.5, 960.2],
      "points": [0, 0, 10, 0, 5, 20],
      "triangles": [0, 1, 2],
      "stretch": [1.021, 0.987],
      "ease": [12.5, 11.8, 14]
    }
  ],
  "body": {
    "vertices": [0, 0, 0, 100, 0, 0, 0, 100, 0],
    "triangles": [0, 1, 2]
  }
}
```

## Tour (`.tour.json`)

A guided tour of the Design app, bundled with it: each step says what to do, points at a tool, tab, field or object by name, waits until it is done and lists the Automation API calls Show me makes. Only methods that edit the pattern are allowed, and text is plain text.

Version 1. JSON Schema, for files of this version: [tour.schema.json](schemas/tour.schema.json).

| Member | Value | Required | Description |
| --- | --- | --- | --- |
| `format` | one of: `tour` | yes | What the file is; a file with another value does not load |
| `version` | whole number | yes | The version of the format, from 1. The apps read every older version and always write the current one; they refuse a file newer than they know |
| `units` | one of: `mm`, `cm`, `in` | yes | The unit of the new pattern the tour starts with |
| `title` | text | yes | The tour's name in the list of tours |
| `description` | text |  | One sentence for the list of tours |
| `tutorial` | text |  | The page of the user guide the tour follows, relative to the guide, as tutorials/tote-bag.md |
| `pattern` | object |  | The pattern the tour starts from, as a pattern file holds it, for a tour that carries on from another; an empty pattern when left out |
| `measurements` | group |  | The measurement set the new pattern starts with, for a tour whose pattern takes measurements |
| `measurements.file` | text | yes | The file name the pattern records for the set, beside it: letters, digits, - and _, then .slm, as skirt.slm |
| `measurements.set` | object | yes | The set, as a measurement file holds it |
| `steps` | list | yes | The steps, in order |
| `steps[].id` | text | yes | The step's name, unique in the tour: letters, digits, - and _ |
| `steps[].say` | text | yes | What the bubble says, plain text; a blank line starts a paragraph |
| `steps[].section` | text |  | The anchor of the tutorial page's heading the step sits under, as 2-the-body; written from the page, never by hand |
| `steps[].point` | group |  | What the bubble points at, by one member; the corner of the canvas when left out |
| `steps[].point.tool` | text |  | A canvas tool, such as line |
| `steps[].point.command` | text |  | A command, as the editor's tables name it, such as roundCorner |
| `steps[].point.tab` | text |  | A tab of the side panel, such as variables |
| `steps[].point.property` | text |  | A row of the Properties tab, such as length |
| `steps[].point.drawAs` | true or false |  | The Draw as box; always true |
| `steps[].point.object` | text |  | An object of the pattern, by name |
| `steps[].wait` | group |  | What ends the step, by one member, with match for a list; a Next button when left out |
| `steps[].wait.tool` | text |  | That tool is chosen |
| `steps[].wait.tab` | text |  | That tab is shown |
| `steps[].wait.select[]` | list, each text |  | Those objects, and no others, are selected |
| `steps[].wait.objects[]` | list, each text |  | Those objects are in the pattern as the tour's own calls make them |
| `steps[].wait.variables[]` | list, each text |  | Those variables are in the pattern as the tour's own calls make them |
| `steps[].wait.materials[]` | list, each text |  | Those materials are in the pattern as the tour's own calls make them |
| `steps[].wait.match` | one of: `all`, `kind` |  | all, the default, compares everything; kind only the type and what an object is placed from, for objects made by clicking |
| `steps[].do` | list |  | What Show me does, in order: each an Automation API call (method and params) or one of the actions the user would take (choose, open, select, click, drag, command, set or drawAs) |
| `steps[].do[].method` | text |  | An Automation API call's method, such as add_point |
| `steps[].do[].params` | object |  | Its parameters, as the Automation API page lists them |
| `steps[].do[].choose` | text |  | Chooses a canvas tool, such as line |
| `steps[].do[].open` | text |  | Shows a tab of the side panel, such as variables |
| `steps[].do[].select[]` | list, each text |  | Selects these objects, and no others; an empty list selects nothing |
| `steps[].do[].click` | group |  | Clicks with the chosen tool at a place: on a point, from a point, along an edge, or at x and y |
| `steps[].do[].click.on` | text |  | On this point |
| `steps[].do[].click.from` | text |  | From this point, dx across and dy down |
| `steps[].do[].click.dx` | number |  | How far across from the point, in the pattern's unit, right positive |
| `steps[].do[].click.dy` | number |  | How far down from the point, in the pattern's unit, down positive |
| `steps[].do[].click.along` | text |  | On this edge, at along it |
| `steps[].do[].click.at` | number |  | How far along the edge from its start, from 0 to 1 |
| `steps[].do[].click.x` | number |  | In open space: how far across in the pattern, in its unit, with y |
| `steps[].do[].click.y` | number |  | In open space: how far down in the pattern, in its unit, with x |
| `steps[].do[].shift` | true or false |  | Whether Shift is held for the click |
| `steps[].do[].base` | text |  | A Point tool click's point to measure from, as chosen in the snap ring: one the place lines up with. Without it, the nearest |
| `steps[].do[].drag` | text |  | Drags this point with the chosen tool, dropping it at to: the Point tool's re-pointing |
| `steps[].do[].to` | group |  | Where the dragged point is dropped, as a click's place |
| `steps[].do[].to.on` | text |  | On this point |
| `steps[].do[].to.from` | text |  | From this point, dx across and dy down |
| `steps[].do[].to.dx` | number |  | How far across from the point, in the pattern's unit, right positive |
| `steps[].do[].to.dy` | number |  | How far down from the point, in the pattern's unit, down positive |
| `steps[].do[].to.along` | text |  | On this edge, at along it |
| `steps[].do[].to.at` | number |  | How far along the edge from its start, from 0 to 1 |
| `steps[].do[].to.x` | number |  | In open space: how far across in the pattern, in its unit, with y |
| `steps[].do[].to.y` | number |  | In open space: how far down in the pattern, in its unit, with x |
| `steps[].do[].command` | text |  | Runs a command on the selection, such as roundCorner |
| `steps[].do[].set` | text |  | Types value into this row of the Properties tab for the one selected object, such as length |
| `steps[].do[].value` | text |  | What is typed: a formula, a name, text, a choice as shown, a number, or true or false for a box |
| `steps[].do[].drawAs` | one of: `construction`, `outline`, `placement`, `stitch`, `fold`, `cut`, `skive`, `edgeFinish` |  | Chooses this role in the Draw as box |
| `steps[].more` | list |  | Up to three other pages of the user guide the step offers beside Read more |
| `steps[].more[].page` | text | yes | The page, relative to the guide, as design/shaping.md, with # and a heading's anchor if it likes: design/shaping.md#rounded-corners |
| `steps[].more[].label` | text | yes | The link's label, plain text of at most 60 characters |
| `steps[].picture` | group |  | A picture of the web app at the step, for its tutorial page, made by opensloper-make.sh docs --pictures; the apps ignore it |
| `steps[].picture.image` | text | yes | The file under docs/tutorials/images/: letters, digits and -, then .png, as tote-body.png |
| `steps[].picture.of` | group |  | What to frame, by one member as point names it, or canvas for the drawing; the step's point when left out |
| `steps[].picture.of.tool` | text |  | A canvas tool, such as line |
| `steps[].picture.of.command` | text |  | A command, as the editor's tables name it, such as roundCorner |
| `steps[].picture.of.tab` | text |  | A tab of the side panel, such as variables |
| `steps[].picture.of.property` | text |  | A row of the Properties tab, such as length |
| `steps[].picture.of.drawAs` | true or false |  | The Draw as box; always true |
| `steps[].picture.of.object` | text |  | An object of the pattern, by name |
| `steps[].picture.of.canvas` | true or false |  | The drawing on the canvas; always true |
| `steps[].picture.when` | one of: `start`, `done` |  | start: as the step begins, with the bubble. done: after Show me, without it |
| `steps[].picture.margin` | whole number |  | Room round what is framed, in CSS pixels, 0 to 400; 120 when left out |

### Example

```json
{
  "format": "tour",
  "version": 1,
  "title": "A tote bag",
  "description": "Draft a lined tote bag.",
  "units": "cm",
  "tutorial": "tutorials/tote-bag.md",
  "steps": [
    {
      "id": "line-tool",
      "say": "Choose the Line tool.",
      "section": "2-the-body",
      "point": {
        "tool": "line"
      },
      "wait": {
        "tool": "line"
      },
      "picture": {
        "image": "tote-line-tool.png"
      }
    },
    {
      "id": "first-point",
      "say": "Click in open space for A.",
      "wait": {
        "objects": [
          "A"
        ],
        "match": "kind"
      },
      "do": [
        {
          "method": "add_point",
          "params": {
            "type": "freePoint",
            "x": "0",
            "y": "0"
          }
        }
      ],
      "more": [
        {
          "page": "design/drawing.md#lines-and-curves",
          "label": "Lines and curves"
        }
      ]
    }
  ]
}
```

