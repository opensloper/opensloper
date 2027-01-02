# Data standards

Part of the [OpenSloper design](../opensloper-design-document.md). The standards every file the apps read and write must meet, beside the rules in Files in the overview. Limits in the file formats (#349) are built.

## Limits in the file formats

Most text in the files has no limit now. A pattern can hold a 50 MB name or note, and every app loads it. Drawing it is then slow wherever the text is laid out. The limits become part of each format, so every app and the schemas agree on what a valid file is.

**What is limited.** Patterns, measurements, layouts and drapes, and the clipboard fragment, which is read as a pattern.

- Every text member has a length limit, in characters (code points), not bytes, as the tour loader counts.
- Every list has a limit on its items.
- Every file has a size limit, checked before it is parsed.
- The settings, recent files and catalogue are the apps' own files and keep no limits. Tours keep theirs (`TOUR_MAX_TEXT` and the others). The Blender file is only written, for Blender.
- `TFileFormatInfo.Limited` marks the four formats with limits.

**Where the limits live.** Built.

- One unit, `Sloper.Core.FileLimits`, holds the constants and the checks (`CheckTextLength`, `CheckListLength`), with their messages. `CharacterCount` counts code points.
- `TOperationMember` has `MaxLength` and `MaxItems`, 0 for none. The tables in `Sloper.Core.FileInfo` and `Sloper.Core.OperationInfo` give them from the constants, with `LimitLength` and `LimitItems` after a member.
- `SetDefaultLimits` gives formula members the formula limit by their kind, and a list the limit of any list, so a table gives only the others.
- A test fails for a text or list member with no limit, so a new member cannot leave one out (`TestEveryMemberHasItsLimit`).
- The File formats and Operations pages show each member's limit, apart from the formula limit, which the rules give once. The schemas give `maxLength` and `maxItems`, and `check-schemas.py` then checks them too.

**Loading.** Built.

- `CheckFileLimits` (`Sloper.Core.FileCheck`) walks the parsed file by its member tables, so the loaders check exactly what the reference pages and schemas give, from one source. Members the tables do not list, and objects of an unknown type, are left to the loader.
- Each loader runs it after the version check, before reading anything: patterns, measurements, layouts and drapes, and a pasted fragment, whose variables and objects become the pattern's.
- A file over a limit is refused, with a message naming the member: `Object 6's name has 80 characters; the most is 64` within a pattern's object, else its path with items numbered from 1, `The member sources[2].pattern has 1025 characters; the most is 1024`. Nothing is trimmed, as a trimmed name or formula would change the pattern.
- A layout's sources together print at most 200 sizes (`NEST_SIZES_MAX_ITEMS`), as each size of each source is a whole pattern to work out. `CheckFileLimits` counts them after the walk.
- The size limit is checked on the text, before parsing (`CheckFileSize`): `The file is 40.2 MB; the most a pattern can be is 32 MB`. Sizes are rounded up to a tenth of a megabyte, so a file just over never reads as the limit.
- A drape result, and the export read back to drape again, are checked by their size before they are read (`ReadTextFileWithin`), as they can be hundreds of megabytes.
- Every number in a drape file, its export and its result, in mm or degrees, is at most 1,000,000 either way (`DRAPE_MAX_NUMBER`). Larger ones are refused, as the placement and fit maths would overflow. The Automation API refuses them in a drape edit too.
- A formula is counted in ID form, as stored. Note text counts with its `{= }` fields in ID form too.

**Editing.** The apps never save a file they would refuse. Built.

- A pattern change that would make a file over a limit is refused when it ends. `TPatternDocument.EndChange` checks the change's text with `CheckFileTextLimits`, as it checks locked objects. The pattern goes back to before the change, `ChangeRefused` is set and `LastError` gives the loader's message, which the Automation API returns as its error. So undo, redo and saving always give a file that opens. This covers every text and list, whatever made the change.
- Names and formulas are refused as they are set, with the field, so the message comes at the box: `CheckName` refuses a name over the limit (`The name has 65 characters; the most is 64`), and the pattern refuses a formula whose stored form is over it (`CheckFormulaLength`). `TFormula` itself has no limit, as the code builds formulas of its own.
- The measurement, layout and drape documents refuse a change over a limit in the same way. Their `EndChange` is a function, False when refused; `LastRefusal` says why and `OnRefused` tells the window, which shows it in the status bar. A method that gives a reason (`AddSize`, `RenameKey`, `AddKnown`) gives the refusal as its reason, and `AddMeasurement` gives nil.
- Each app's API server forgets any earlier refusal before a call (`ForgetRefusal`) and turns one during it into the call's error, in a `CallMethod` round its dispatch, so every method is covered. The web apps show it as any other refusal.
- The design app writes a measurement file's edits itself (`ChangeMeasurementsInFile`). `TMeasurementSet.SaveToFile` and `ChangeMeasurementsInText` refuse a set over the limits, so it never writes one.
- The edit boxes stop typing and pasting at the limit: `MaxLength` on the desktop, `maxlength` on the web.
- Formula boxes have no limit. A formula is shown with names but limited as stored, with IDs, so the text shown can be longer than the limit while the formula is within it. A box limited by the stored length would cut such a formula (Qt cuts text set in a box) or stop typing in it. The pattern refuses a formula too long as stored, with the reason.
- `TTextLimit` in `Sloper.Core.FileLimits` names each kind of text (`name`, `formula`, `noteText` …), with its limit in `TEXT_LIMITS`.
- The desktop boxes take the constants: the Properties name rows, the list panels' name and description cells (`SetEditableColumns`), the material name, the font boxes, a note's text, the sheet note, and the Measurements app's name, notes and cells.
- Qt and Cocoa keep `MaxLength` only in one-line boxes, not in a memo. A note's text and a sheet note are memos, so there the document's refusal stops a text over the limit.
- Each app's tables method (`editor_tables`, `measurements_tables`, `publish_tables`) gives `limits`, each kind of text by its name, so the TypeScript keeps no copy. Each web page reads them at start (`readTextLimits` in `web/src/ui/limits.ts`), and `limitBox` sets a box's `maxlength` by its kind.
- The web's boxes are the same as the desktop's: the Properties name, note text and font rows, the list panels' and measurement grid's name and description cells, the material name, the canvas note editor, the sheet note and its font, and the Measurements page's name and notes.
- A browser counts `maxlength` in UTF-16 units, so a character outside the Basic Multilingual Plane counts as two. A web box can stop short of the file's limit, never past it.
- The size name prompts (`InputQuery`, `window.prompt`) cannot take a length. `AddSize` and `RenameSize` refuse a name over the limit, with the reason.
- A copy's name stays within the name limit. `NextFreeName` cuts a name to the limit and, for a copy number, shortens the name to make room for it (`ShortenedName`), then makes it unique as before (`A`→`A2`). A transform's copy keeps its whole suffix and shortens the source's name (`FreeCopyName`). Names are ASCII, so cutting never splits a character.
- A transform's `suffix` over its limit is refused as the transform is made, with the field.
- An edge named after its ends (`Line_A_B`) can be longer than the limit, as its name is worked out, never saved.

**Imports.** Built. They convert other files, so they shorten text rather than refuse it, and say so in the report.

- Seamly2D and Valentina measurement files:
  - The set's name and notes and a measurement's description over the limit are shortened (`ShortenedText`, by characters, never inside one), each with a line in the report's notes.
  - A name longer than a key can be is left out and listed, as patterns refer to a measurement by its key. Its value can still be used by the file's formulas.
  - A key numbered because it is taken (`FreeKey`) is shortened to make room for the number.
  - A file with more measurements than a set can hold stops at the limit, said once in the report.
- Seamly2D and Valentina patterns:
  - Notes and a variable's description over the limit are shortened, and said.
  - A formula over the limit leaves its object out, with the reason. Names are shortened to fit.
  - A file with more objects or variables than a pattern can hold stops at the limit.
  - Each list of the report stops at 1,000 lines and counts the rest.
- SVG stamps keep `MAX_SVG_BYTES` and `MAX_STAMP_SEGMENTS`. A drawing with more paths than a note can hold, or a path whose data is over the limit, is refused. So is one that is not in UTF-8.
- XML from anyone is looked at before it is parsed (`Sloper.Core.XMLCheck`): text that is not in UTF-8, or whose elements are nested deeper than its reader allows, is refused.
- Import Variables reads patterns, which are already within the limits. Copies' names fit (`NextFreeName`), and too many variables are refused by the pattern document.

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
| Colours | `materials[].color`, a piece's `fill.color`, a stamp path's `fill` and `stroke` | 7, as `#rrggbb` |
| Object type | every object's `type` | 64 |
| Drawing | a stamp's `paths[].d` | 1,000,000 |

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
| Drape result | 256 MB |
| Drape export's scene and pieces, read back to drape again | 256 MB |

**Checking one file on its own.** Built. `opensloper-cli check` evaluates a pattern with its measurements, so it needs both. A new command checks one file's validity alone:

- `opensloper-cli validate FILE [--json]` takes a `.sloper`, `.slm`, `.slayout` or `.sdrape`.
- It knows the format by the extension, so the loader checks the file's size before reading it. A file with another name is known by its `format` member.
- It loads the file as the apps do, with every loader check and limit, and reads no other file. It does not evaluate the draft, so a pattern needs no measurements.
- It exits 0 for a valid file and 1 for an invalid one, with its problem. That includes text that is not JSON, or a format it does not know. It exits 2 for a usage error, or a file that is missing or cannot be read, as `check` does.
- The loaders stop at the first problem, so `problems` holds one.
- `--json` prints `{"valid": true}` or `{"valid": false, "problems": [...]}`.
- It is a separate command, not an option of `check`, because it answers a different question: whether the file is well formed, not whether the draft has problems.

**Steps.**

1. `Sloper.Core.FileLimits`, the members' limits in the tables, the File formats page and the schemas, with the test that every member has one. (done)
2. The limits in the four loaders, with tests at and over each. (done)
3. The limits when editing:
   1. The pattern document, names and formulas. (done)
   2. The measurement, layout and drape documents. (done)
   3. Copy names. (done)
   4. The edit boxes, desktop and web. (done)
4. The imports. (done)
5. `opensloper-cli validate`, with a test in `Sloper.Tests.CLI`. (done)

`validate` is also described in the [Automation API and command line](automation-api.md).
