# Web version

Part of the [OpenSloper design](../opensloper-design-document.md). A web version runs in the browser with the same Pascal engine as the desktop apps, compiled to WebAssembly, under a new TypeScript editor. The apps are static files that any web server can host (see Hosting). opensloper.com hosts them, with an optional service of its own that is not part of this repository. The Design, Publish and Measurements apps are built, as a beta.

**Why it is possible.** The core has no LCL dependency, and the Automation API already exposes every document operation as JSON-RPC. So the web needs a new UI, not a new engine. Name rules, formula checks and undo are the same code everywhere.

| Part | Runs in | Language | Does |
| --- | --- | --- | --- |
| Engine | Browser (Web Worker) | Pascal, compiled to Wasm | Core, document and API layers: evaluation, undo, pieces, exports |
| Editor | Browser | TypeScript | Canvas, tools, panels; talks to the engine through the API |
| Host | Any web server | — | Serves the pages, scripts and `.wasm` files as static files |

The editor runs in the browser, since sending every drag to the server would make dragging lag. The server never takes part in drafting.

**Nothing leaves the browser** unless the host offers cloud storage. The apps open and save files on the user's machine and send nothing anywhere. Everything the engine does (evaluation, checks, exports) happens in the browser. A host may offer cloud storage behind Open and Save, and keep the user's settings (A storage server, below). Any such service is not part of this repository and has its own privacy notice.

**The drape app stays desktop-only**, as Machine DXF does.

- The browser cannot run Blender. A web drape would mean downloading the export, running Blender locally and uploading the result.
- Drape users need Blender installed, so they have the desktop app. The web beta is for sewists who want nothing to install.
- A 3D placement editor would be a large piece of TypeScript.
- Simulating cloth in the browser would break the rule that the apps have no cloth solver.
- So the design app's View → Fit Map, which reads a drape's result, is desktop-only too.
- A drape can still be looked at on the web: the drape viewer (below) shows a fit view file the drape app writes.

## Drape viewer

`/drape/` shows a drape's result and its fit maps, with no editing (#451). A designer can share how a garment fits with a sewist who has no Blender.

- **It opens a fit view file** (`NAME.fitview.json`, see [Drape app](drape-app.md)), not the drape's own files.
  - To work out the maps itself, the browser would need the drape file, every pattern and its measurements, the scene, the pieces OBJ, the result and the mesher.
  - A fit view holds what is needed to look, already worked out, and no pattern. So a fit can be shared without the pattern.
- **Opening.** Open… or a file dropped on the page. Nothing is uploaded.
  - Open… is this computer: the browser's file chooser, as the viewer never writes. The Files tab (below) has the example and, where the host offers cloud storage, the fit views kept there (issues #467 and #504).
  - `?open=PATH` opens a fit view in cloud storage, as in the other apps (Opening from an address, below).
  - It only reads: it has no Save and no Manage file….
  - A name's extension is matched on its end, as `.fitview.json` has two parts.
  - The engine checks the file's schema and limits with the Automation API's `validate`, which takes a file's `text` and answers as `opensloper-cli validate --json` does.
  - The page then reads the JSON itself, as it holds only meshes, numbers and text.
- **The 3D view** draws the draped copies and the body with WebGL: one shader with a colour for each vertex, and a depth buffer.
  - No library: three.js would add about 600 KB for one coloured mesh.
  - Drawing back to front on a 2D canvas, as the desktop does, is too slow at a fine spacing (160,000 vertices).
  - Lit from the camera, as the drape app's view: what faces the viewer is brightest.
  - Gestures as in the drape app: drag to orbit, middle button to pan, wheel to zoom, and the same fixed views. Fit Body, Zoom In and Zoom Out are on the toolbar.
  - The camera is a copy of the drape app's (`web/src/editor/drapeCamera.ts`), orthographic only, with a unit test.
  - Colour by stretch, by ease, or plain in each copy's material colour, with a legend. The legends' text is the design app's Fit Map legend, from `Sloper.Editor.Captions`.
  - The body can be shown or hidden. With no body in the file, there is no Body button. With no ease, Ease cannot be chosen.
  - Without WebGL, the page says so and shows only the pieces list.
- **The pieces list** at the side gives each copy's summary, as the Fit tab does. Clicking one highlights it in the view, dimming the others, and shows its flat map: its mesh as drafted, coloured as in the view.
  - The flat map is under the list, fitted to its panel, x right and y down as the design app shows a piece.
  - It is drawn with WebGL too, so ease blends across each triangle as on the design app's fit map.
  - The file has no outline, so the mesh's edge is the piece's.
- **Colours** come from one source: the stretch and ease scales are copied into `web/src/editor/fitColours.ts`, kept the same as `StretchColour` and `EaseColour`, and a web unit test checks them.
- A bundled example: the skirt block's drape, from a real Blender run (`docs/examples/skirt-block/skirt-block.fitview.json`), under Examples as in the other apps.
- It works offline once loaded, as the other apps. It keeps no work, so an update reloads at once.
- The user guide's page is `docs/drape/viewer.md`; Help → User Guide opens it.

## Engine

- **Compiler:** FPC's `wasm32-wasip1` target. It exists only in the development compiler (trunk 3.3.1), so the web build uses a self-built cross-compiler while the desktop stays on the stable one. The core must compile with both, which `opensloper-make.sh test` will check. pas2js was rejected: it has no pointers, which Clipper2 uses.
- **One entry point**, `handle(request) → response`. It takes and returns a JSON-RPC message as text, the same as `opensloper-cli serve`.
- **Editor methods.** Methods only a canvas needs are named `editor_`. They have their own table (`EditorMethods`) in `Sloper.API.EditorServer`, whose `TEditorApiServer` answers them on top of the Automation API. The engine and `opensloper-cli serve` both use it. The editor methods are not MCP tools: a mouse position means nothing to Claude, and its tool list stays short. Methods useful to both editors and automation, such as `open` with contents, go in the Automation API itself.
- **In the module:** `src/core`, `src/document`, `src/editor`, `src/api` and the PDF, SVG and DXF writers. There is no LCL and no BGRABitmap, so `render` gives SVG only. PNG must be reached through something the module can leave out.
- **Runs in a Web Worker**, so a slow evaluation never freezes the page.
  A worker reply or request failure includes the request ID. A worker-level
  error rejects every waiting call, and subsequent calls fail immediately.

### Shared editing logic

Editing logic is in `src/editor` (`Sloper.Editor.*`), a layer without the LCL between the document and the apps. It is not rewritten in TypeScript, and not put in `src/core`, which stays the pattern model. The order is core → document → editor → API and UI, and the check forbids the LCL in the editor layer as in core.

As much as possible goes there:

- The units of `src/ui` that already did without the LCL have moved: Scene, Snap, View, RulerTicks, Completion, ObjectList, Suggestion, SuggestionGrade, SelectionEdits, PanelEdits, PropertyText and Garment.
- The canvas tools' table (Tools: names, captions, hints, icons and keys) has left `Sloper.UI.CanvasTools`.
- The logic still inside LCL units follows as the web editor needs it: the canvas tools' drags, and the properties panel's piece and note sections.
- The properties panel's rows and edits are in `Sloper.Editor.PropertyRows`. It says which rows an object shows and in what order (`PropertyRows`, by section and place as the desktop's sections build them), the choices' items, the undo names, and the edits as steps on the document. The desktop's sections still build their own controls, so a row added to one is added to `PropertyRows` too.
- What a tool's click makes is `Sloper.Editor.ToolEdits`, which the desktop's tools and the editor methods both call: a point, a line or curve with its points, a curve carried on, a circle, a rectangle, a piece, a notch added or removed, a seam's sides picked and the seam made, a note, a callout, a callout's tip moved. The web editor keeps only a two-click tool's first click, and draws the preview.
- The edge roles' captions (`RoleCaption`) are in `Sloper.Editor.PropertyText`.

Layout helpers for desktop widgets (CanvasInput, GridColumns, SideTabsLayout) stay in `src/ui`.

**Label placement is copied**, as `web/src/editor/labelPlacement.ts`. It is screen arithmetic on every frame with the browser's text sizes, so the TypeScript places the labels with a copy of `Sloper.Core.LabelPlacement`, tested with its cases. View and RulerTicks are also pixel arithmetic run on every frame, so the TypeScript mirrors them rather than calling the worker, and tests compare the two.

### Behind the API

What needs the evaluated pattern goes behind the API: snapping, completion, the object lists, formula suggestions and selection edits. Where a method shares a step with the desktop, both call the same `src/editor` code, named in the table. A refused edit is an answer with its reason, not an error. A selection that only shows things (`editor_objects_at`, `editor_handles`, `editor_label_keys`, `editor_bounds`, `editor_garment_marks`) leaves out objects gone since, as an undo can take them while the canvas still holds them; an edit to the selection refuses them.

**Drawing and finding things**

| Method | Gives |
| --- | --- |
| `editor_scene` | Everything to draw, in drawing order: the pattern's unit (which the rulers and grid count in); pieces with their grainline, fold, marking and notch strokes, label and chevrons; edges; seams with their sides; notes ready to draw; markers and points. Each with its state, lock, dimming and copies, and the slots of edges lying on others. A note comes with its lines (fields filled in), size, line height, font, box, frame and leader |
| `editor_tables` | Tools, commands with icons and menus, shortcuts, roles and point types |
| `editor_snap` | The snap for a place |
| `editor_context_menu` | The canvas's right-click menu at a place (`BuildContextMenu` in `Sloper.Editor.ContextMenu`): the selection it acts on, which the canvas selects; its commands, each named as the method that runs it takes it, with caption, icon and group; and Select Here and Connected, each object with its caption |
| `editor_objects_at` | The objects at a place. Given the selection, also the selected callout's tip and curve's handle there, which lie over everything. For a `click` (first, again in the same place, or all), also what it selects, through the desktop's `ClickedKey` |
| `editor_objects_in_box` | The objects in a box |
| `editor_bounds` | The box round objects, to reveal or zoom to a selection |
| `editor_handles` | The selected curves' handles: anchor, end, length field, and whether a formula or lock keeps it from a drag. Also the line each end grip of the selected edge lies on; `web/src/editor/endGrips.ts` places the grips, as they follow the zoom |
| `editor_label_keys` | Which objects to label (`LabelKeys`). What is labelled depends on what reads what, so it stays in the engine |
| `editor_note_preview` | One note as the scene draws it, with its text as typed. The canvas shows a note's text while it is typed in the Properties tab, without the whole scene |
| `editor_export_draft` | The draft as SVG, labelled as the canvas labels it, for Export SVG |
| `editor_print` | A PDF to print, in Base64, with the warnings the publish app would show. A layout is made in memory with the pattern and its set as text (`TLayout.LoadSourceText`), every piece placed as in a new layout, and written by the publish app's `LayoutToPDF` |

**Tools and the selection**

| Method | Does |
| --- | --- |
| `editor_tool_snap`, `editor_tool_click` | A tool's snap and click (`ToolEdits`) |
| `editor_seam_pick`, `editor_seam_make` | The Seam tool |
| `editor_preferences` | The user's settings from the host, checked as the desktop's settings file is (`PreferencesFromText`), kept for the session and given back. The engine lights the Garment tab and prints with them itself |
| `editor_new` | File > New: an empty pattern in the unit given, with no file, measurements or history. Its button and box are `editor_tables`' `newPattern` |
| `editor_convert_plan`, `editor_convert_units` | Tools > Convert Pattern Units (`Sloper.Editor.UnitChoice`, which the desktop's box uses too): the units to convert to, the box's texts, and a row for each number the formulas leave open, its role as the user's `marks` settle it, asked again after each mark; then the conversion, one undo step. The item's caption is `editor_tables`' `convertUnits` |
| `editor_seam_suggestions`, `editor_add_seams` | Tools > Suggest Seams: the pairs `SuggestSeams` finds, worded as the desktop's list (`SuggestionCaption`), then those ticked added as one undo step and selected (`AddSuggestedSeams` in `Sloper.Editor.ToolEdits`, which the desktop runs too). The button's caption, hint and icon are `editor_tables`' `suggestSeams` |
| `editor_transform_aim`, `editor_transform_click` | Rotate, Mirror and Move Copy placed on the canvas, the gesture so far passed back on each call (`Sloper.Editor.TransformPlace`); `editor_tables`' `transforms` put them in the *Tools…* box |
| `editor_delete` | The Delete key (`DeleteSelection`). Refused, with the reason, while another object uses one deleted, unless `inUse` says what to do |
| `editor_edge_double_click` | A double-click on the selected edge: a node on a curve, or a straight edge split there (`EditEdgeAtPlace`) |
| `editor_delete_plan` | What the delete box says (`DeleteChoice`), for objects or a variable; changes nothing |
| `editor_nudge` | The arrow keys (`NudgeSelection`): the selection by `dx` and `dy`, a run of them one undo step; with `field`, that field of the one selected point |
| `editor_convert_point` | Tools > Points > Change To (`ConvertPointSelection`): the first selected point, placed from the rest. The type comes from the Properties tab's *Change to* box, filled from `editor_tables`' `pointTypes` |
| `editor_selection_command` | The Tools menu's commands that need only the selection (`RunSelectionCommand`): Arc, Split Edge, Round Corner, Change to Line and Curve, Replace in Outline and Other Way Round, the four Offsets, Merge and Break Point, Repeat Points, the Markings, Go to Source, and Edit > Lock and Unlock. Arc takes the *Draw as* box's `role`. Named, captioned and grouped in `editor_tables`' `selectionCommands`, which fill the toolbar's *Tools…* box |
| `editor_piece_view` | The View menu's piece commands (`RunPieceView` in `Sloper.Editor.PieceView`): Hide, Show All, Isolate, Bring to Front, Send to Back. Kept in the pattern's view; not undo steps. Named and captioned in `editor_tables`' `pieceViews` |
| `editor_show_annotations` | View > Annotations, kept in the pattern's view; not an undo step |
| `editor_copy`, `editor_cut`, `editor_paste` | Edit > Copy, Cut and Paste (`CopySelection`, `CutSelection`, `PasteFragmentText`), with the fragment's text in and out |
| `editor_drag_begin`, `editor_drag_to`, `editor_drag_end`, `editor_drag_cancel` | A drag: one undo step, worked out on every move, refusing other changes while it is open. It drags a point (free, or on one field, with the `guide` it keeps to), a note, a curve's handle (named by its length field) or a callout's tip. With `selection`, a selected edge or one of several selected objects moves them all (`TSelectionDrag`). `keepFormulas` is the desktop's Ctrl+drag. A tip snaps on each move and changes nothing until `editor_drag_end` hangs the callout from where it last snapped (`MoveCalloutTip`) |

**Panels**

| Method | Does |
| --- | --- |
| `editor_list_objects`, `editor_list_variables`, `editor_list_measurements` | The lists' rows. The measurements come with the tab's unsaved edits laid over the set (`TPendingMeasurements.Rows`), and the set's file, sizes, size used, test size, whether the set has any measurements (`hasMeasurements`, without which the test size is off) and count of edits |
| `editor_step` | Edit > Select Next and Previous (`StepKey`): the object the Objects tab, with its filter and search, lists after or before the selection |
| `editor_list_click` | The selection after a click, Ctrl+click or Shift+click on a list's row (`SelectionAfterClick`). Its keys are plain text (the `apTexts` kind), as a measurement's key is no object |
| `editor_complete` | Name completion. Caret and word are in characters, not UTF-8 bytes |
| `editor_variable_add`, `editor_variable_set`, `editor_variable_delete` | The Variables tab's edits (`AddVariableStep`, `CommitVariableCell`, `DeleteVariableStep` in PanelEdits) |
| `editor_variable_import` | The tab's Import…, from the other file's text and name (`ImportVariablesTextStep`), with the desktop's message and warning |
| `editor_measurement_add`, `editor_measurement_set` | The Measurements tab's edits. The editor server keeps them in a `TPendingMeasurements`, as the desktop's tab does, and drops them when another set is used |
| `editor_measurements_save`, `editor_measurements_revert` | Save makes the edits all at once (`TPendingMeasurements.Save`) and answers the set's new file, to download. With no set it makes one, named by the editor after the pattern, which the pattern records |
| `editor_measurements_move` | Records the set at another place, once its file is put there. The size and edits waiting stay |
| `editor_measurement_size`, `editor_measurement_scale` | Another size of a size table, and the test size. Both are refused while edits wait |
| `editor_properties`, `editor_property_set` | The Properties tab, from `PropertyRows` (below) |
| `editor_suggest` | Formula suggestions, worked out afresh each call. With a size table, each suggestion's values at the first and last sizes, from a grade check the server keeps for the field. It keeps it until the pattern changes other than by a drag, as making it copies the pattern for each size |
| `editor_suggest_preview` | Where a suggestion would put the point, and its object at the first and last sizes, for the canvas while a suggestion is hovered |
| `editor_materials`, `editor_material`, `editor_material_set`, `editor_material_add`, `editor_material_delete` | The Materials tab's list and the Materials dialog's edits, by the material's place in the list (`MaterialList`, `PanelEdits`) |
| `editor_features`, `editor_feature_apply` | The Features tab's forms and Apply (`FeatureForms`) |
| `editor_problems` | The Problems tab: `PatternProblemList` in words, each with what it is about (an object or variable by ID, or a measurement by key), and the count of blocked objects |
| `editor_all_sizes` | View > All Sizes: the pattern's lines at every size of its size table, each size's colour, and the pieces that fail at another size (`TAllSizes`). The server keeps them until the pattern or its measurements change, and during a drag |
| `editor_garment` | The Garment tab: the pieces as the canvas shows them, of one material or all, drawn as the desktop's SVG export draws them. With each piece's outline, the box round them, notes on what was left out and the materials to choose from. The server keeps a `TGarmentBuilder`, so only changed pieces are built again |
| `editor_garment_marks` | What a selection marks in the Garment tab: the selected pieces shown and the lines of selected seams (`Sloper.Editor.Garment`) |

**Tours**

| Method | Does |
| --- | --- |
| `editor_tour_list`, `editor_tour_start`, `editor_tour_state`, `editor_tour_next`, `editor_tour_goto`, `editor_tour_actions`, `editor_tour_act`, `editor_tour_steps`, `editor_tour_end` | A guided tour, from the tour file's text (`Sloper.API.TourSession`, on the runner in `Sloper.Editor.Tour`). See [Tours](tours.md) |

**The document**

| Method | Does |
| --- | --- |
| `editor_changes` | What changed since it last answered (see the proxy, below) |
| `editor_snapshot`, `editor_save_complete`, `editor_mark_unsaved` | File writes and work in progress (see Files and storage) |

**The Properties tab's rows.** `editor_properties` gives an object's rows as data. Each has its id, kind, caption and value, whether it can be changed now, and a number's range. The kinds are text, name, formula, choice, check, button, problem, number, long text, font and colour.

`editor_property_set` edits a row through `PropertyRows`' steps, as the desktop's sections do. It covers:

- the name, or a formula as typed, and the Locked box;
- an edge's type and role, a marker, a repeat's ends and a seam's flip;
- a piece's cut, mirroring, fold, dart caps, grainline, material, fill and colour;
- edges' own allowances (emptying one goes back to the piece's) and mirrored ends;
- a note's text, size, printing, lines, box, font, bold, italic and leader, and making it free.

A run of changes to a number is one undo step, as the desktop's spin boxes merge. A grainline between two points is set with both at once (`from` and `to`), as the desktop waits for both. A refused formula says where the problem is.

**Speed.** A frame of a drag on the skirt pattern takes about 4 ms in Wasm under Node: the move, its evaluation, the changes and the whole scene (about 10 KB). So the editor redraws from a fresh scene on every move. Snapping works on the evaluated pattern the engine already keeps, so a mouse move is one query. A cached scene is added only if timing shows the need.

### Spike and size

**Spike results** (`web/engine/`):

- FPC trunk compiles the core, document, API, output and Clipper2 unchanged, with its own Wasm linker.
- Every regression case gives the same objects, values, states and SVG as the desktop, and layout exports are byte for byte the same.
- A formula edit with the bodice block's full evaluation takes 3.7 ms in Wasm, against 1.7 ms native.
- In headless Chromium the engine is ready in about 45 ms, and an edit takes 3 to 18 ms at the median. Evaluating on every drag in a worker is affordable.
- Two fixes were needed. `Sloper.Core.AppPaths` treats WASI as neither Windows nor Unix. FPC trunk's WASI `ExpandFileName` doubles a leading `/` (patched locally, to report to FPC).

**Engine size.** A build of the full engine is 4.62 MB, 610 KB with Brotli.

- Its code is 45% core, 37% RTL and FCL, 10% output, 5% API, 3% Clipper2 and 1% document.
- The largest library cost is Variants and its helpers (about 200 KB of code), which come with `fpjson`.
- The linker already leaves out whatever the entry point does not reach, as it does the drape units. So moving units between folders does not change the size.

**The core is not split.** A drafting-only engine could leave out the output units, the font and deflate code they use, and UnitConvert, Garment, Arrange and OutputProfiles. That is about 620 KB of 3.5 MB of code, some 80 KB after Brotli. It does not pay for a second module, a hand-over of the pattern between the two, and a wait at the first export. The offline editor downloads the module only on the first visit and after an update, which makes the saving smaller still.

**Stripping names.** `-Xs` leaves the name section in. Stripping it takes the engine to 4.14 MB, 540 KB with Brotli, with no change to the code. `opensloper-make.sh web --strip-names` does it. It is off by default while the engine changes, as the names make a stack trace readable, and is to become the release build's default once the engine is stable.

## Files and storage

**The engine takes files as text.** The browser has no ordinary filesystem, so the engine does not open files by path:

- `open` takes the pattern file's `text`, and `save` with `text` gives the contents back without writing (`TPatternDocument.LoadFromText`, `SaveToText`).
- `use_measurements` takes the measurement file's `text` (`UseMeasurementsText`).
- A pattern opened from text has no file name and no measurement set. The reply's `measurementsFile` is the reference the pattern stores; the editor resolves it against the pattern's folder and supplies the file.
- References between files stay relative paths with `/`, resolved by whoever supplies the file. So a set of files moves between desktop and web unchanged.
- A set given as text is never read or written on disk, so file watching skips it. `ChangeMeasurements` changes it in memory (`TPatternDocument.MeasurementText`), for the editor to save as a download. `set_measurement` refuses it, as its reply could not hand the file back.
- A layout's sources are read from files given as text (`TSourceFiles`), not disk, once the layout document has them (`TLayoutDocument.SourceFiles`, `OpenText`). They are kept by path, relative to the layout and with `/`, so undo, redo and reloading read them again.
- A pattern's measurement file is looked for beside it, as on disk. A source whose file is not given names its path (`MissingFile`), for the editor to find and give.

File watching is dropped on the web. File formats do not change.

**The storage interface.** The apps open and save files through a storage (`Storage` in `ui/storage.ts`), so they need not know where files are kept (issue #331):

- A file is a `StoredFile`, which the apps keep to save to again, put in the work in progress and hand to another app's tab. They never look inside it: the storage gives its name (`nameOf`) and contents (`read`), and says whether two are the same file (`same`).
- The storage has the pickers (open a pattern, a layout, sources, a measurement file, choose where to save), asks leave to write (`mayWrite`), writes, and finds a file a pattern or layout names by its path from that file (`findBeside`, `pathBetween`, `grantFolder`).
- A write is written, refused, or refused because the file has changed since it was opened, so saving never overwrites a change made elsewhere. A written file is given back, as a server's version changes with each write.
- `createStorage` picks it as the app starts: cloud storage, on a storage server, below, when the host offers one; else the user's machine through File System Access (`FileAccess`); else none, and files are uploaded and downloaded.

**Opening and saving.** Files are opened and saved on the user's machine through the File System Access API where the browser has it (Chromium-based browsers; `FileAccess` in `ui/fileAccess.ts`). Elsewhere they are uploaded and downloaded. With the API:

- Open and Measurements… use the browser's pickers, which start beside the pattern.
- A pattern saves back to the file it came from (Save, Ctrl+S). Save as (Ctrl+Shift+S), or Save for a pattern from an example, asks for a file.
- Leave to write a file is asked while the user's click still counts, before the engine is.

**Finding the measurement file.** A pattern's measurement file is found from a folder the user grants once.

- When the pattern names a file that was not picked with it, the status bar offers Find it…. This asks for the folder, starting at the pattern's.
- The folder's handle is kept in IndexedDB. Later, the file is found by its path from the pattern as soon as the pattern opens (`resolve` gives the pattern's place in the folder).
- A folder the browser has stopped letting the page read is read again from the same button, as asking needs a click.
- A set chosen with Measurements… is recorded by its path from the pattern when a granted folder holds both, else by its name.
- The Measurements tab's Save writes to the set's file, found the same way, else chosen. The file is chosen before the edits are made, so cancelling keeps them waiting.

**A storage server** (issue #331) lets a host keep users' files in cloud storage of its own (`CloudStorage` in `ui/cloudStorage.ts`). The apps name no particular service; a host turns it on, and other hosts are unaffected.

- **Turning it on.** The host replaces the `storage.json` beside each app's `index.html`. The build's own holds `{}`, no cloud storage, and the apps work as above. The service worker never keeps it: it comes from the network, and offline the answer is `{}`, so the apps work on the machine. One not all there within 5 seconds counts as none, so a stalled host never keeps an app from opening. It holds `api`, the storage API's address on the same origin, ending in `/`; `name`, what the apps call the storage; and `signIn`, the page that signs the user in, to which the app adds `?next=` and its own address.
- **The host's pages.** Managing files (folders, moving, deleting, earlier versions) is the host's job, on pages of its own, so the dialog stays Open and Save (issue #466). An optional `manage` in `storage.json` gives the address of the host's page for the user's files. It must be on the same origin, as `signIn` must; without it, or on another origin, the apps show no link to it. The apps add `?path=` and a folder's or file's path, and open it in a new tab.
- **The user's settings** (issue #485). An optional `settings` in `storage.json` gives the address where the host serves the user's settings, so Design, Publish and Measurements start the same on any machine the user signs in on. The Drape viewer leaves them out.
  - It must be on the same origin, as `signIn` must. Without it, or on another origin, the apps use their own defaults and ask nothing.
  - Each app reads them once as it opens (`ui/userSettings.ts`), with the site's cookies, and hands them to the engine (`editor_preferences`). A change on the host's page applies at the app's next open.
  - Signed out, offline, or a refused, malformed or over-long answer (over 256 KB, which stops the reading), or none within 5 seconds: the apps work as without settings, with no error shown. So a stalled host never keeps an app from opening.
  - Read only: the apps never send settings back. A change made in an app, such as Show in or the Rulers button, lasts for the session, and the next open starts from the host's settings again.
  - Settings are changed only on the host's own page. Keeping changes made in the web apps would mean storing them in the browser (cookies or the like), which needs the user's agreement before the apps are used.
  - The service worker answers only for the app's own files, so it never keeps the answer.
- **Claude.** An optional `assistant` in `storage.json` gives the address of the host's assistant, and Design and Publish then have a Claude tab ([Claude in the web apps and through a host](claude-through-a-host.md)). Without it there is no tab.
- **Same origin.** Requests carry the site's own cookies, so its sign-in serves the apps, and the page's `connect-src 'self'` already allows them. Each request that changes something sends the `X-CSRFToken` header with the token `session` gives. A desktop app has no cookies, and sends a key instead ([Signing in from the desktop](#signing-in-from-the-desktop)).
- **Paths** are relative to the top of the user's cloud storage, with `/`, no `.` or `..` parts and no leading `/`, as the references between files are. So a pattern finds its measurement file by the path it records, as on disk, and the files move between cloud storage, the desktop and the web unchanged.
- **Versions** are opaque strings that change with every write. A write names the version it was based on, and is refused when that is no longer the latest, so a change made elsewhere is never lost.
- **Files are checked.** The server accepts only the OpenSloper files their extension names (`.sloper`, `.slm`, `.slayout`, `.sdrape`, `.fitview.json`) and stores them as they are.
- **A garment's whole folder** (issue #467). Drape files (`.sdrape`) and fit views (`.fitview.json`) are kept, so a folder holds the drape and its fit too.
  - Nothing on the web opens a `.sdrape`. It is kept so the folder is complete, and opened in the desktop drape app.
  - The drape viewer opens fit views from cloud storage.
  - A server may keep only a fit view's newest version, as it can be exported again.
  - A fit view can be large (the viewer takes up to 256 MB), so a server's size limit for them may need to be higher than for patterns.
- **One folder.** A file and the files it names are kept in one folder, so a folder can be copied, moved or exported with no link broken (issue #464). A server may refuse a file whose references have a folder in them or are absolute, with 422 `invalid`. The apps show its message. Files on the computer may still name files anywhere, and the file formats do not change.

The storage API, at the address `api` gives. Bodies are JSON; an error is a status with `{"error": code, "message": text}`.

| Request | Answer |
| --- | --- |
| `GET session` | `{"user", "csrfToken"}`, without `csrfToken` when asked with a key; 401 when not signed in |
| `GET files?folder=PATH` | The folder's `folders` (names) and `files`, each `{"name", "path", "version", "modified", "size"}`; the top is `folder=` |
| `GET file?path=PATH` | `{"path", "version", "modified", "text"}`; with `&version=V`, that version from its history; 404 when there is none |
| `PUT file` with `{"path", "text", "baseVersion"}` | `{"path", "version", "modified"}`, with `"restored": true` when it put a file back (below). `baseVersion` is the version the edit was based on, or `null` for a new file. 409 `changed` with `current` (`version`, `modified`) when it is not the latest, or `current` `null` when the file and its folder are no longer there; 409 `exists` for a new file whose path is taken; 422 `invalid` with `problems` when it is not a valid file of its kind; 403 `unverified` or `quota`; 413 when too large |
| `POST move` with `{"from", "to", "baseVersion"}` | `{"path", "version"}`: renamed or moved; 409 as for `PUT` |
| `DELETE file?path=PATH&baseVersion=V` | 204; 409 `changed` when V is not the latest; 404 when there is no file there |
| `GET history?path=PATH` | `{"versions"}`, newest first, each `{"version", "modified", "size"}` |

**Putting a file back** (issue #501). A `PUT` with a `baseVersion` may name a path where there is no longer a file, as it was moved, renamed or deleted:

- Its folder is still there: the file is made again at that path, as a new file, and the answer has `"restored": true`. The host's limits on new files apply. A file renamed or moved stays as it is under its new name.
- Its folder is gone too: 409 `changed` with `current` `null`.
- Another file is there by now, as one deleted and made again: 409 `changed` with its version.
- The top of cloud storage is always there. A folder whose last file was moved or deleted is still there, until the folder itself is moved, renamed or deleted.
- `restored` is optional: without it the app says only that the file was saved.
- With `baseVersion` `null` nothing changes: a new file may name new folders, which are made.
- `move` and `DELETE` put nothing back, whether or not the folder is there. For a file no longer there, `move` answers 409 `changed` with `current` `null`, and `DELETE` answers 404.

A file in cloud storage is a `StoredFile` of its path, name and the version it was read or written at, so the work in progress and other tabs keep it as they keep a file handle.

The user's settings, at the address `settings` gives: `GET` answers a JSON object, 401 when not signed in. The answer is the signed-in user's own, so the host sends it with `Cache-Control: private, no-store`, keeping it out of shared caches, and never to another user or origin. Its names, ranges and defaults are the desktop's settings file's (`Sloper.Core.Settings`), so a host can keep the desktop's file as it is. An unknown key is left alone, and a value out of range takes its default. The web uses:

| Key | Value | Used for |
| --- | --- | --- |
| `measureUnit` | `mm`, `cm` or `in`; default `mm` | New patterns, and Measurements' Show in. The rulers count in the pattern's unit, as on the desktop |
| `gridSteps` | `{"mm", "cm", "in"}`, each unit's step in its own numbers, at least 0.1 mm, 0.01 cm and 0.0001 in, as Preferences offers, and at most 1000 mm; default 5, 0.5 and 0.125 | The Design canvas's grid in a pattern of that unit |
| `roleStyles` | By edge role (`construction`, `outline`, `placement`, `stitch`, `fold`, `cut`, `skive`, `edgeFinish`), each `{"color", "dash", "width"}`: `#RRGGBB`; `default`, `solid`, `dash`, `dot` or `dashDot`; pixels from 0.1 to 8. Each is optional, and one left out keeps the role's own | Edges on the Design canvas |
| `calibrationX`, `calibrationY` | Both or neither, each 0.5 to 2; default 1 | Printing at true size, in Design and Publish |
| `garmentShading`, `garmentLightAngle`, `garmentShadeStrength` | `true` or `false`; degrees, 135 the upper left; 0 to 1. Defaults `true`, 135 and 0.5 | The Garment tab's lighting |
| `assistantMeasurements` | `true` or `false`; default `true` | Whether Claude may read the measurements, as Design's Claude tab starts |

The desktop-only ones (`blenderProgram`, `drapeSpacing`, `drapeFrames`) and the rest of the desktop's file are left alone.

**The cloud storage dialog** (`ui/cloudDialog.ts`) is Open and Save as for a second file, such as a pattern's measurement set. The file an app has open is opened and saved in its Files tab (below):

- It says who is signed in. Signed out, it links to the host's sign-in page in a new tab, coming back to the app, and has Try again.
- It lists a folder's folders and the files of the kinds asked for, with Up. Open takes the file chosen; it is read at the version it was listed at, so a later save conflicts only with a real change.
- Save as takes a name, which may name new folders below the one shown (`copies/copy`), and adds the extension. A file already there is replaced only when the user agrees, from its latest version.
- It starts in the folder of the file open, else the one last used.
- **Manage files…** opens the host's pages at the folder shown, where `manage` is given. Coming back to the tab, an open dialog lists its folder again, so a change made there shows.
- **On this computer…** turns to the user's machine: File System Access where the browser has it, else uploading and downloading (`BrowserFiles` in `ui/browserFiles.ts`), so the machine stays a click away.
- A pattern opened from cloud storage finds its measurement file by its path, and a layout its sources, with no folder to grant.
- A save refused says why: changed elsewhere, signed out, or the server's own message (a quota, a file it does not accept).
- **A file changed on the host's pages while it is open** (issue #466). A file moved, renamed or deleted is put back by its Save (issue #501), and the status bar says so (`savedText` in `ui/storage.ts`), as after a rename there are two files. Otherwise the server refuses the Save with 409 `changed`, and the app can tell only what `current` says (`saveFailed` in `ui/storage.ts`):
  - `current` is `null`: its folder is gone too. The status bar says so, with Save as.
    A layout's Save asks first to copy its patterns and sets there again. Agreed, they make the folder, and the layout is put back in it.
  - `current` has a version: changed or restored. The status bar has Open that version and Save as. Opening it asks first when there are changes not saved.
  - Nothing else is known: the app says why, as signed out, the server's own message, or cloud storage not reached.
  - This is for each app's own Save: the pattern, the layout and the set. Copies saved with them, and the Design Measurements tab, say why in the status bar only.

**A save not done** opens a dialog (issue #502; `ui/saveFailedDialog.ts`) in Design, Publish and Measurements, as the status bar alone is easy to miss:

- It says what the status bar says, and has the same buttons with Cancel, or OK when there are none. Save as is the default, as it never leads to dropping work.
- The status bar keeps the message and its buttons, so they can be used after Cancel or Escape.
- It opens for each app's own Save, wherever it was pressed: to cloud storage or this computer, and also when a file that goes with it could not be written or looked for.
- A save that worked, and one the user stopped, as by declining to save the measurement file, are said in the status bar only. So are cell edits the Measurements table refused, which the table marks.
- The window's own shortcuts do nothing while it is open.

**Manage file…**, in the Files tab, opens the host's pages at the file open (`managePage`), for its earlier versions, moving and deleting. It is there only for a file open from cloud storage, where `manage` is given.

**Opening from an address** (issue #465; `ui/openFromAddress.ts`). A host's own pages link to a file in cloud storage with `?open=PATH` on an app's page, as `/design/?open=mine/shirt.sloper`:

- The file opens at its latest version, as the dialog's Open does. The files it names are found beside it.
- Design takes a pattern, Measurements a measurement file, and Publish a layout or a pattern to start a layout for. A file of another kind is refused with a message.
- `open` is removed from the address once read, as `handoff` and `tour` are, so a reload does not open it again.
- The path comes from a link, so it is untrusted. One that breaks the rules of paths is taken as missing and never asked for; any other goes to the storage API only as a path, and is shown as text.
- Signed out, the status bar has Sign in, in the same tab. Its `next` keeps `?open=`, so the file opens after signing in. When cloud storage cannot be reached, it has Try again.
- A file not there, or a host with no cloud storage, is said in the status bar, and the app starts as usual.
- Once the file is open, work a closed tab left is offered as at any start. When the file was not opened, its message stays, and the work is offered at the next start.
- Handed files (`handoff`) come first in Publish and Measurements.

**A pattern's measurement file in cloud storage** is a file of the pattern's folder, which the pattern names plainly, as `bodice.slm` (issues #456 and #464; `keepSetWith` in `design/main.ts`). When a pattern is saved there, or a set is chosen for one there:

| The set | What happens |
| --- | --- |
| Already in the pattern's folder | It is used |
| A file of the same text is there | It is used |
| Not there, as an example's, one from the machine or one in another folder | The app asks to save a copy there, which the pattern names. It is written before the pattern |
| A different file of that name is there | The app asks whether to use that one. If not, it asks to save the set under the next free name (`bodice2.slm`), or uses that name's file when it holds the same text |
| The pattern names a set it has not got | The pattern names it plainly, to be put beside it later |

- Declined, the pattern is not saved there, and the status bar says why. Each save asks again.
- A set chosen and declined is still used, and the status bar says the pattern cannot be saved there until it is beside it.
- `editor_measurements_move` records the new name, also for a set the pattern names but has not got. The size in use and the edits waiting stay.
- Save as into another folder takes the set along in the same way.
- A pattern opened without its set says so. Find it… opens the cloud storage dialog, and a set chosen there or on the computer is offered to be copied beside the pattern.
- Signed out or unreachable is said as such, with Try again: the file is not taken as missing, and the pattern is not saved.

**A layout's files in cloud storage** are files of the layout's folder in the same way, each named plainly (issues #456 and #464; `keepSourcesWith` in `publish/main.ts`). When a layout is saved there, each pattern and measurement file its sources read (`used` in `publish_snapshot`) is treated as the table above treats a set:

- Each is recorded by its file name, all in one `publish_files_move`, so a pattern and its set move together and the copy of the pattern names its set anew. Two of one name, as two sets from different folders, are kept apart by the next free name.
- Measurement files are compared first, then patterns, as a pattern's text names its set.
- A different file of a name in the folder: the app asks whether to use that one, else to save under the next free name.
- The files to save are listed in one question. They are written before the layout, sets first. Declined, the layout is not saved there, and the status bar says why.
- `publish_files_move` records the new paths, and they are put back when the layout is not saved. The texts stay given under the old paths too, so an undo that brings those back still finds them.
- Find them… opens the cloud storage dialog for the first file missing. For a layout in cloud storage, the file chosen there or on the computer is offered to be copied beside it.
- Not handled: a source whose layout names its own measurement file, while its pattern names another in a folder. The server refuses the pattern's copy, and the app shows its message.

**Work in progress** is kept in browser storage, so a closed tab loses nothing. It never leaves the machine (`Autosave` in `ui/autosave.ts`).

- A second after each change, while the pattern is not saved, `editor_snapshot` gives the pattern file's text, without counting it saved, and the measurement set's text.
- When writing directly to a browser file, Save takes the same snapshot. After the write completes, `editor_save_complete` marks it saved only if the document still has that revision. A failed write leaves recovery in place.
- Both are written to the page's private file system (OPFS) under the tab's own id. A record in IndexedDB keeps when, the file name and the handles of the files they came from. Where the page cannot write OPFS files (some browsers allow it only in workers), the texts go in the record.
- Saving removes them.
- Each tab holds a Web Lock while it is open, so work whose lock is free was left by a tab that closed. On starting, the app offers the newest such work in the status bar, to open again or discard, then the next.
- Opened again, it is the pattern as it was, counted as not saved (`editor_mark_unsaved`), and saving goes to the file it came from.
- The Measurements tab's edits waiting in bold are not kept, as they live in the editor server, not the document.
- Open and Examples ask before replacing a pattern with changes not saved, which the tab's work in progress would otherwise lose.

### Signing in from the desktop

The spec for signing a desktop app in to a storage server (issue #520). The flow is in `src/net` (`Sloper.Net.Host`, `Sloper.Net.SignIn`), and Preferences offers it in every desktop app. As with the storage API, any host can serve it, and the apps name no particular service.

The web apps use the site's own cookies, which a desktop app does not have. It gets an access key instead, through the user's browser. This is OAuth for native apps (RFC 8252): an authorization code with PKCE (RFC 7636), returned to a loopback address. The app never sees the user's password.

1. The app reads the host's addresses (Finding the host, below).
2. It listens on a loopback address, on a random free port. It makes a random `state` and a PKCE verifier, new for each sign-in.
3. It opens the host's authorize page in the browser.
4. The host signs the user in if needed, as it does on the web, and asks whether to allow OpenSloper on that computer.
5. The browser returns to the app's address with a code, or an error.
6. The app checks `state`, exchanges the code and the verifier for a key, and stops listening.

**Finding the host.** The host's address is an origin, as `https://example.com`. The app asks it for `GET /.well-known/opensloper.json`, with no key or cookies. The answer is a JSON object:

| Member | Value |
| --- | --- |
| `name` | What the apps call the storage, as in `storage.json` |
| `api` | The storage API's address, ending in `/` |
| `authorize` | The page that asks the user |
| `token` | Where a code is exchanged for a key |
| `revoke` | Where a key is revoked |
| `typed_code` | Optional: `true` when the authorize page can show a code to type (The typed code, below) |
| `manage` | Optional: the host's page for the user's files, as in `storage.json`. No app uses it yet (#521) |
| `assistant` | Optional: the assistant API's address, ending in `/` ([Claude through a host](claude-through-a-host.md)) |

- The first five are needed. An address may be relative to the host's.
- Each address must be on the host's own origin, and have no query or fragment. Otherwise the app takes the host as not offering cloud storage, as it does when the file is missing or malformed. A `manage` or `assistant` that breaks this is only left out.
- An unknown member is left alone, so more can be added later.
- It is a file of its own, not `storage.json`, as that belongs to a web app's page and a host need not serve the web apps.

**HTTPS only.** Every address is `https`, with its certificate checked. The one exception is a host on a loopback address, for tests. The app follows no redirect from any address here or from the storage API, so a key, code or verifier never reaches another host.

**The authorize page.** The app opens `authorize` with these in the query:

| Parameter | Value |
| --- | --- |
| `response_type` | `code` |
| `client_id` | `opensloper`, for every desktop app. It is public, and proves nothing about who is asking |
| `redirect_uri` | `http://127.0.0.1:PORT/callback` or `http://[::1]:PORT/callback`, or the typed code's, below |
| `state` | Random, at least 128 bits, base64url |
| `code_challenge` | The SHA-256 of the verifier, base64url without padding |
| `code_challenge_method` | `S256`. A host refuses `plain` |
| `device_name` | The computer's name, for the user to know the key by. Optional, at most 100 characters |

The host's side of it:

- It checks `client_id` and `redirect_uri` first. When either is wrong it shows an error page and **does not redirect**.
- `redirect_uri` must be exactly one of the two loopback forms, with any port, or the typed code's where the host has it. `localhost`, another path, a user name, a query or a fragment is refused.
- The parameters are kept while the user signs in.
- It always asks, even when the user has allowed this computer before, as any program on the computer can open the page.
- The page names the account, OpenSloper and the computer, and says to allow it only if the user has just chosen to sign in from the app.
- `device_name` is untrusted, so it is shown as text.
- Allow is a form post with the site's own protection against forged requests. The page is not framed by other sites, and is sent with `Cache-Control: no-store` and `Referrer-Policy: same-origin`.
- The page's policy is not `no-referrer`: browsers then send `Origin: null` with the form, which the host's check for forged requests can refuse. The redirect back to the app can have `no-referrer`.

The host then redirects to `redirect_uri` with `state` as it was given, and one of:

| Query | When |
| --- | --- |
| `code` | The user chose Allow |
| `error=access_denied` | The user chose Cancel |
| `error=not_offered` | The host does not offer this user cloud storage |
| `error=invalid_request`, or another of OAuth's codes | Another parameter is missing or wrong |

An error may have `error_description`, the host's own message.

**The app's listener** listens on the loopback address only, never on the network.

- It takes one answer: a `GET /callback` with the right `state`. The tab then says that it can be closed.
- Any other request gets an error and changes nothing, so another page or program cannot end the sign-in. The app goes on waiting.
- It shows `error_description` only from an answer with the right `state`, as plain text.

**The key exchange.** The app sends `POST` to `token`, as `application/x-www-form-urlencoded`, with no cookies:

| Parameter | Value |
| --- | --- |
| `grant_type` | `authorization_code` |
| `code` | The code |
| `redirect_uri` | The same as before |
| `client_id` | `opensloper` |
| `code_verifier` | The verifier: 43 to 128 characters, as PKCE sets |

- The answer is `{"access_token", "token_type": "Bearer"}`, with `Cache-Control: no-store`. An optional `expires_in` gives the seconds the key lasts.
- There are no refresh tokens. When a key expires the user signs in again.
- A code lasts at most one minute and gives one key. It is bound to the user, the `redirect_uri` and the challenge.
- A code sent again is refused, and the key it gave is revoked, as someone else may have it.

An error is OAuth's, `{"error", "error_description"}`, not the storage API's:

| Status | `error` | When |
| --- | --- | --- |
| 400 | `invalid_grant` | The code is unknown, expired or used, or the verifier or `redirect_uri` does not match |
| 400 | `invalid_request`, `invalid_client` or `unsupported_grant_type` | A parameter is missing or wrong |
| 403 | `not_offered` | The host does not offer this user cloud storage |

**The typed code** is for when the browser cannot come back to the app: the app cannot listen, or the browser is in a sandbox or on another computer. The host's page shows a short code, and the user types it into the app. A host need not have it.

- The app opens `authorize` as before, with `redirect_uri=urn:ietf:wg:oauth:2.0:oob`, and a new `state` and verifier.
- The page asks as before. It also says to type the code only into OpenSloper on the user's own computer, and to give it to nobody.
- Allow shows the code on a page of the host's own, with no redirect. Cancel, or any error, is told there too, and the app hears nothing.
- The code is 8 letters from `BCDFGHJKLMNPQRSTVWXZ`, shown as `BCDF-GHJK`. With no vowels it spells no words, and with no digits none is mistaken for a letter.
- The app takes it in either case, with or without the hyphen and spaces. It sends the 8 capitals alone.
- The exchange is the same, with the same `redirect_uri` as the page was given.
- The code lasts at most ten minutes, as it is typed by hand. It is bound to the challenge as any code is, so it is no use to anyone without the verifier.
- The host finds the page by the challenge that `code_verifier` gives. After five wrong codes for one page it refuses that page's code too. A wrong code does not use up the right one before then.
- The app asks again after `invalid_grant`, five times at most.

**The key** is an opaque string of at least 128 random bits.

- Each sign-in gives a key of its own. The host's pages list the user's keys by computer and when each was allowed, and can revoke one without the others.
- It serves the storage API only. It does not open the host's pages or change the account.
- The host keeps only a hash of it.

**The storage API with a key.** The requests and answers are those of the storage API above, except:

- Each request sends `Authorization: Bearer KEY`, and no cookies. The key is never in an address.
- No `X-CSRFToken` is needed, as a page on another site cannot send the key.
- `GET session` answers `{"user"}`, with no `csrfToken`.
- A key that is unknown, expired or revoked answers 401, as signed out does. A host never falls back to cookies on a request with an `Authorization` header.
- Any request may answer 403 `not_offered`, when the host does not offer, or no longer offers, this user cloud storage. The user is still signed in, so the app keeps the key and shows `message` as it is.

**Keeping the key.** The desktop apps share one key for a host (`Sloper.Net.KeyStore`). It is never in `settings.json`, a log or a message. Keys are kept by the host's origin, so one is never sent to another host.

| System | Where |
| --- | --- |
| Linux | The keyring (GNOME, KDE and others) through `libsecret`, loaded only when a key is needed |
| macOS | The Keychain, through the system's `security` tool. The key goes to its input, never its command line |
| Windows | `host-keys` in the config folder, encrypted for the Windows user with DPAPI |
| Linux or macOS whose store is missing or refuses, or run in portable mode | `host-keys` in the config folder, mode `0600` |

- **The `security` tool**, not the Keychain's own calls: those tie an item to each program's signature. The downloads are signed ad hoc, so macOS would ask the user again for each app and after every update.
- The file is read before the system's store. A key is in it only when the store would not take it, and the store may still hold an older one.
- A damaged file is passed over for the store's key, and deleted on signing in or out. It may have had the key, so without one in the store the app says it could not be read.
- The system may ask the user to unlock the store, so the apps read it off the main thread.
- The tests never touch the user's own keyring or Keychain (`Sloper.Tests.KeyStore`).

**In the apps** (`Sloper.Net.Account`, and Preferences → General → Cloud Storage):

- The host's address is the preference `hostAddress`. `DEFAULT_HOST_ADDRESS` fills it in for a new user. It is empty until a host offers the desktop apps cloud storage, so no download offers a button that leads nowhere.
- Opening Preferences asks the host who is signed in, only when a key is kept for it.
- Signing in and out happen at once, not with Apply. Signing in saves the address too, as Cancel would otherwise leave the user signed in to a host the settings do not have.
- The address cannot be changed while signed in, so no key is left behind on the old host.
- A key the host answers 401 to is removed, and shows as signed out. One that cannot be checked, or a user not offered storage, stays signed in.
- A key that cannot be kept on the computer is revoked again.
- Each action runs on a thread of its own (`TAccountTask`). Closing the dialog cancels a sign-in under way.
- **Use a code…** is there while the app waits for the browser, where the host has `typed_code`. An app that cannot listen asks for the code by itself.
- The other open apps are told as for any change of preferences, and one with Preferences open shows the change.

**Signing out.** The app sends `POST` to `revoke` with `token=KEY`, as `application/x-www-form-urlencoded` (RFC 7009). Having the key is enough to revoke it. The host answers 200, also for a key it does not know, so signing out twice is no error. When the key cannot be read, or the host not reached, the app says the host was not told.

### The Files tab

Every web app has it (issue #504), and every desktop app, with the examples only.

**The toolbar is this computer; the Files tab is the cloud.** So a button always goes to the same place, and an app connected to cloud storage can use both without more buttons in the toolbar.

| Command | Where it goes |
| --- | --- |
| Open, Save and Save as in the toolbar | This computer: File System Access where the browser has it, else uploading and downloading |
| Open, Save, Save as… and Manage file… in the Files tab | Cloud storage |
| Ctrl+S, Ctrl+Shift+S | The file's home, below |
| Ctrl+O | This computer |
| Examples in the Files tab | The user guide's examples, which come with the app |

Examples and Manage file… leave the toolbar.

**The tab** (`FilesPanel` in `ui/filesPanel.ts`) comes first in the side panel, with two parts:

- **Cloud**, headed with the host's name for it, only where the host offers cloud storage:
  - Who is signed in. Signed out, it has Sign in and Try again, as the dialog does.
  - The file open, by its path, with the modified mark, when its home is there. Under it are Save, Save as… and Manage file….
  - The folder shown, with Up and Manage files…, and its folders and files of the kinds the app opens. Open, or a double-click, opens the file chosen, as it now is: it may have been saved elsewhere since the folder was listed.
  - Save as… shows a name box in the tab and saves to the folder shown. The dialog's rules for names and for replacing a file hold. Opening another file closes the box, so its name is never the last file's.
  - It asks the server nothing until the tab first shows. It lists the folder again after a save, and on coming back to the page.
- **Examples**, always: the app's examples, one a row. With no cloud storage, this is all the tab has.

Opening from either part asks before changes not saved are dropped.

**When it is open.**

- An app that starts with nothing to open (no `?open=`, handed files, tour in the address or work left over) starts with the tab open, so a new user finds the examples. The web apps keep no settings in the browser, so they cannot tell a first start from a later one.
- Opened so, it gives way to the app's main tab (Properties, Patterns, Body or Pieces) once a file opens or the user starts to work, as by choosing a drawing tool or an object. Opened by the user, it stays.
- On a narrow screen the panel still starts folded. The drape viewer's starts open, as it is under the view.

**A file's home** is the place it was opened from or last saved to.

- It is the `StoredFile` the app already keeps, whose kind says whether it is in cloud storage. So work in progress and files handed to another app keep it with nothing new to store.
- The title and the tab show it: `shirt.sloper (Cloud)`, with the host's name for its storage. A file on this computer shows only its name.
- Ctrl+S saves to the home, and Ctrl+Shift+S is Save as there. A file with no home yet, as a new pattern or an example, is saved to this computer.
- A layout started for a pattern in cloud storage has no file yet either, but Ctrl+S opens the tab's name box in the pattern's folder, so the first save does not part the two. The toolbar's Save is still this computer.
- Each Save button goes to its own place. When the home is the other place, or there is none, it asks where, as Save as does.
- Saving to the other place moves the home there, and the status bar says so. The file at the old home stays as it was last saved.
- A button's hint names Ctrl+S or Ctrl+Shift+S only while the keys do what it does.

One home, not one in each place: with two, a Save would leave the other copy behind without saying so.

**The files that go with it.**

- Saved to cloud storage, a pattern's measurement file and a layout's sources are kept beside it, as above.
- Saved from cloud storage to this computer, they cannot be written beside it unasked, as a page may write only where the user has chosen. The status bar says which are still in cloud storage, with a button to copy them. Any later message takes the button away, so every save offers again until they are copied, and so does a copy that fails:
  - Design has one, the measurement file. **Save a copy…** asks where, starting beside the pattern, which then uses the copy. If the copy is given another name, the pattern records it, and has a change to save.
  - Publish may have several. **Save copies…** puts them beside the layout (`writeBeside`), and else downloads them:
    - The save itself records each by its file name, as in cloud storage, so the copies need no change to the layout.
    - It uses a folder granted before that holds the layout, and else asks for one, which may be a folder over it. One that does not hold the layout is refused, and nothing is written.
    - A file there of the same text is left, and an empty one replaced. Different ones are replaced after one question; declined, nothing is written.
    - Until then the sources' files are looked for in cloud storage (`sourcesHandle`), not beside the layout.
- Until then the app goes on using the cloud's files, and the Measurements tab's Save still writes to the set there. Its hint says so.

**Choosing a second file** keeps the cloud storage dialog, with On this computer… in it: Measurements…, a layout's added patterns and measurement files, importing variables, Find it… and Find them…. These are asked for by what the user is doing, not by place.

**In the code.**

- The list of folders and files, the sign-in row and Up move from `CloudDialog` to `CloudBrowser` (`ui/cloudBrowser.ts`), which the dialog and the tab both hold.
- `CloudStorage` gives its storage for the machine as `computer` (`ComputerStorage`, which alone opens a first pattern or layout), which the toolbar's commands call, and the host's cloud storage as `cloud`, for the tab. Reading, writing and `same` go on by the file's kind, so the rest of an app does not ask where a file is.
- Each app gives `FilesPanel` its examples, the kinds it opens, and what to do for Open, Save, Save as and an example. The panel knows no document.

**By app.**

| App | The tab |
| --- | --- |
| Design, Publish | The first of the side tabs |
| Measurements | Side tabs: Body, with the figure and Add From the Catalogue, and Files. On a narrow screen the panel is under the table, its icons in a row, and folds away whole |
| Drape viewer | Side tabs: Pieces, with the list and the flat map, and Files. On a narrow screen they are under the view. It only reads, so it has no Save, Save as… or Manage file… |
| Desktop apps | See [Design app](design-app.md). Cloud storage is in all four: [Cloud files in the desktop apps](#cloud-files-in-the-desktop-apps) |

### Cloud files in the desktop apps

The design for opening and saving cloud files from the desktop apps' Cloud tab (issue #521). Built: the storage client, the working copies, opening and saving on a thread, and the Cloud tab of the four apps. It uses the storage API as it is, with the key from [Signing in from the desktop](#signing-in-from-the-desktop). A host that serves both needs nothing new; one with pages for the user's files can add their address (`manage`, below).

**What stays the same as on the web:** the toolbar and the File menu are this computer, the tab is the cloud, and each file has one home. The rules are in [The Files tab](#the-files-tab); this part has only what differs.

**The tab** is Cloud, first in the side panel (issue #549). The examples have a tab of their own. Signing in is only in Preferences, so every app does it in one place.

| State | What it shows |
| --- | --- |
| No host set | Only **Connect…**, which opens Preferences on its Cloud Storage page. The app asks the network nothing |
| Signed out | Only **Connect…** |
| Not reached | Why, with **Connect…** and **Try again** |
| Not offered | The host's own message, with the same buttons |
| Signed in | The title names the account, as `Cloud - ada@example.com`. Then the host's name for its storage with **Manage files…**, and two frames |

The frames:

- **The file open**, titled with its path, or **No File**. It has whether the changes are saved, **Save**, **Save as…** and **Manage file…**, and in Drape **Save fit view…**.
- **The list**, titled with the folder: `Files: /`, or `Files: ./patterns`. It has **Open**, then the folder's folders and the files the app opens. In a folder the first row is `..`, which goes up. A double-click or **Open** works on every row.

About the tab:

- The key is read, and the host asked, only when the tab first shows. A system's key store may ask the user to unlock it then.
- The folder is listed again after a save, on coming back to the window with the tab open, and when Preferences closes. The apps do not ask in between.
- Manage file… opens the host's page in the browser. `/.well-known/opensloper.json` gets an optional `manage` for its address, with the rules `storage.json` has for it. Without it the button is not there.
- Signing in or out in one app shows in the others, as a change of preferences does.

**The working copy.** A cloud file open in an app is also a file on this computer, in the apps' cache folder. So is each file it names.

- **Why on disk.** Publish and Drape read their sources by path, every app watches its measurement file, the apps hand each other paths, and Blender runs on files. With a copy on disk all of that works unchanged. Held only in memory, each would need a second way in, and one window would not see another's save.
- **It never holds the only copy of any work.** It is written when a file is read from the cloud, and after the cloud has taken a save, never before. So it can be deleted at any time and nothing is lost. Work not saved is in the window, as for any file.
- **Where:** `cloud/` in the cache folder (`TAppPaths.CacheDir`), then a folder for the account, named by a hash of the host's origin and the user, then the file's path in the cloud. So the references between files work as they are.
- **Private:** folders are mode `0700` and files `0600`, as measurements are personal data. The cache folder is one that backups usually leave out.
- **Shared by the apps.** Two windows with one file open have one working copy. A save in Design reaches Publish through the file watch it already has.
- **Versions.** Beside each account's folder, a list keeps each file's version and the SHA-256 of its text. An app takes a version only for the text it read, so a file written by another window meanwhile is never saved from the wrong version.
- **When it goes.** Each window with a cloud file open holds a lock (`cloud.lock`, beside the folder), which the system lets go if the app crashes. A program the app starts, as Blender, does not hold it. When the last window closes, `cloud/` is deleted. An app that starts and finds no lock held deletes what a crash left. If `cloud/` is a link, only the link is deleted.
- **Nothing else writes there.** A file changed by another program is not sent to the cloud; it is read from the cloud again. Save as in the toolbar refuses the folder.

**Names from the host are untrusted.** A path becomes a place on the disk, so it is checked first:

- No empty, `.` or `..` part, no `\`, `:` or control character, and nothing that leads outside the account's folder. No link is followed.
- A name this computer cannot hold, as `CON` or one ending in a dot on Windows, or two names that differ only in case where the disk does not tell them apart, is listed but not opened. The message says to rename it on the host's pages.
- A file over its format's size limit is not read ([Data standards](data-standards.md)).
- A list's entries that break the first rule, or whose path is not in the folder listed, are left out.
- The files a file names are checked too, as the apps read them by the paths in the working copy (`KeepNamesInside`):
  - One outside the user's storage, as `/home/ada/a.slm`, is named `a.slm` in the working copy. So it is looked for beside the file, and nothing else on the computer is read.
  - The file in the cloud changes only when the user saves.
- A file that uses more files than the largest layout can (302) is not opened. Nor are more than 100 names tried for a copy. So a host cannot keep an app asking without end.

**Opening** reads the file, then the files it names, then opens the working copy:

| App | Opens | And reads |
| --- | --- | --- |
| Design | Patterns | The measurement file |
| Measurements | Measurement files | Nothing more |
| Publish | Layouts, and a pattern to start one for | The patterns, and their and the layout's measurement files |
| Drape | Drape files, and a pattern to start one for | The patterns, their measurement files and the body's |

- Opening asks before changes not saved are dropped.
- A file it names that is not there is missing, as on disk. When the cloud could not be reached, the file is not opened, so a missing file is never confused with a lost connection.
- Opening again reads the newest versions. While a file is open, a change made on another computer is not seen until it is saved or opened again.

**Saving** never overwrites a change made elsewhere:

1. The app takes the file's text and the document's revision.
2. The files that go with it are settled (below) and saved.
3. The text is sent with the version it was based on.
4. Accepted, the working copy and its version are written, and the document counts as saved if it has not changed since step 1.

| Answer | What the app does |
| --- | --- |
| Saved | Says so, and when the file was put back (`restored`) |
| Changed elsewhere | A dialog with **Open that version** and **Save as…** |
| Its folder is gone too | A dialog with **Save as…** |
| Signed out | A dialog with **Sign in…**, which then saves, and **Save as…** |
| Not reached | A dialog with **Try again** and **Save as…** |
| Any other refusal | A dialog with the host's own message and **Save as…** |

- Save as… there offers the cloud or this computer. The work stays open and not saved until one succeeds.
- **No answer to a save.** The connection may be lost after the host has taken it, or a proxy may answer 5xx for it. The storage client says so (`Unsure`). So before saving that file again the app reads it: when the cloud has the very text sent, it was saved, and its version is taken. Otherwise the user would be told of a change that was their own.
- **Another user signed in.** The home of a file has the host and the user. Signed in as someone else, Save is refused, with Save as…, so a file never goes to another person's storage by itself.
  - Nor do the files that go with it, and nothing is asked about them.
  - A layout or drape started for a cloud pattern is first saved to the storage the pattern is in.
  - Save as over a file of the same path in the other account asks before replacing it.
- **Sign in…** after a save not done opens Preferences on its Cloud Storage page, and saves when that closes with the user signed in. Not if another document was opened meanwhile.
- **Measurement files** have one more step, as on disk they are read again just before each write:
  - Edits in Design's Measurements tab are made by key on the newest version, and tried again when it changed in between, three times at most.
  - In the Measurements app a file changed elsewhere can be taken in, which merges by key and asks only where both changed ([Measurements app](measurements-app.md)). Its dialog has **Merge** in place of Open that version.

**The files that go with it** follow the web's table above (A pattern's measurement file in cloud storage), in both directions:

- **Saved to the cloud,** a pattern's measurement file, a layout's sources or a drape's sources are kept in its folder, each named plainly. One question lists the files to save.
- **Saved from the cloud to this computer,** they are put beside it in the same way. The web cannot write there unasked, so it leaves them in the cloud; a desktop app can.
- Declined, the file is not saved there. A saved file must never name one in the working copy, which will be deleted.
- The document's own paths change only once the cloud has the file, so a save that fails leaves nothing to put back. A layout's or a drape's text for its new place is made without changing it (`TextFor`), then `SavedAs` moves its paths, its earlier steps' too, so undo still finds its files.
- For a layout or a drape (`Sloper.Editor.KeepTogether`):
  - Measurement files come first, as a pattern names its own and may have to name it anew. That changes the copy only, never the file it came from.
  - A file already in the folder is left alone, so a plain Save sends only the layout or the drape.
  - A different file of a name there is asked about: use that one, or else save it under the next free name.
  - The rest are listed in one question. Nothing is written before every question is answered.
  - The files to use from there are read first, then the others are sent, then the layout or the drape. One changed there in between stops the save.
  - A file that is missing is recorded by its name, to be put beside it later.
  - A drape's body may have a measurement file of its own. It goes along as the patterns' do.

**Choosing a second file,** as a measurement file, a pattern to add or one to import variables from: for a file whose home is the cloud, a dialog with the same list as the tab, and **On this computer…**. For any other file it is the system's dialog, as now.

- A layout or a drape started for a cloud pattern counts as kept there.
- It lists the one kind of file, and starts in the document's folder. Signed out, it has **Sign in…**, with **Stop** and **Use a code…** while it waits, so choosing the file can go on.
- The file is read at its newest version, with those it names, as opening reads it.
- One from another folder is used from there until the next save, which asks to put a copy beside the document. A pattern variables are imported from is only read.

**Requests never freeze the window.**

- Each runs on a thread of its own (as `TAccountTask`), one at a time in a window. The status bar says what is happening, with a way to stop it.
- The user can go on working during a save. A change made meanwhile leaves the document not saved.
- Closing the window during a save waits for it, and says so. Stopped, the window stays open with the work.

**Between the apps.** They go on handing each other a path. One in the working copy is a cloud file, so the app given it knows its home, asks the cloud for the newest version, and saves back there. No key is ever on a command line.

- **Publish…** and **Drape…** first ask the cloud for the layout or drape of the pattern's name. When there is one it is opened, else a new one is started, whose first save is offered in the pattern's folder.
- **Edit in Measurements App…** hands over the set. Its save reaches Design through the file watch.
- Given a path from an account not signed in, an app offers to sign in.

**Drape and Blender.**

- **Drape in Blender…** writes its files in the working copy. A drape started for a pattern there is saved to the cloud first.
- No message names the working copy's folder. Without Blender, the app does not say where the files for it are, as they will not last.
- The host keeps only OpenSloper's own files, so the scene, the `.blend` file and the result do not go to the cloud. They go with the working copy.
- So closing a drape whose result is newer than its fit view asks: **Save fit view** to the cloud, **Close**, or **Cancel**. To keep the `.blend` file, use Save as on this computer and drape again there.
  - Opening another file closes the drape too, so it asks then as well. It comes after the question about changes not saved.
  - A fit view exported to this computer counts as saved.
  - It is not asked once the drape or its patterns have changed since the result, as no fit view can be made of it then. So changes made after draping and not saved lose the result unasked.
- **Export Fit View…** goes on writing to this computer. The Cloud tab has **Save fit view…**, to the drape's folder, replacing one of that name after asking.
  - It is enabled as Export Fit View… is, while the drape is kept in the cloud, and asks about the body in the same way.
  - The folder is listed first, so a large file is sent only once. It gets no working copy, as no desktop app reads it.
  - Not saved, a dialog says why, with **Try again** (signed out, **Sign in…**), **Save on this computer…** and **Close**.

**Exports** (PDF, SVG, DXF and the draft) go to this computer. Their dialogs start in the last folder used, never in the working copy.

**Recent files.** A cloud file is kept in `recent-files.json` as an object with `host`, `user`, `path` and `storage`, beside the plain paths of files on the computer.

- `storage` is the host's name for its storage. The menu shows it, before the host is asked anything.
- It is listed once it is opened or saved there, and not while another host is set. A layout or a drape only started for a cloud pattern is not listed until it is saved.
- Chosen signed out, it says so and shows the tab with **Connect…**. Another user's is refused, with whose it is.
- One no longer there is taken off the list, as on disk. One that could not be reached stays.

**Recovery.** The desktop apps back up work not saved, for files in the cloud as on the computer, and offer it after a crash. It opens again without the host ([Backups](backups.md)).

**Offline.** A cloud file already open can be edited, and saved to this computer. Keeping cloud files for use offline is not part of this: it would need merging, and working copies that hold work.

**Assistants and the CLI.**

- The design window's `save` is refused for a cloud file, and for a copy on this computer while its measurement file is in the cloud. The message says to ask the user to save it. The user decides what leaves the computer.
- What an assistant is told of file names is as now. The working copy's folder is never named.
- `opensloper-cli` works on files on the computer only.

**In the code.** Nothing in `src/core` or `src/document` learns of the cloud, but that `Sloper.Core.RecentFiles` keeps where a file there is.

| Unit | Does |
| --- | --- |
| `Sloper.Net.Storage` | The storage API's requests (list, read, save), with `THostClient`'s checks. No files, no threads |
| `Sloper.Net.CloudFiles` | The working copy: its folder, names, versions and locks, and which paths are in it (`TCloudFiles`, a window's hold on it) |
| `Sloper.Net.CloudSession` | Opening a file with those it names, and saving one, each with its working copy. It settles a save that had no answer. No threads |
| `Sloper.Net.CloudTask` | A window's session on a thread, one request at a time, with the results on the main thread (`TCloudWorker`) |
| `Sloper.Core.PrivateFiles` | Files and folders only the user may read, and locks, for these, the key store and the backups |
| `Sloper.UI.DocumentCloud` | A window's opening, saving and listing, one at a time, for any kind of document. What it asks goes through events, so tests run it without a window. Each app has a descendant |
| `Sloper.UI.PatternCloud` | The design app's: a pattern with its measurement file, edits to that file, and saving from the cloud to this computer |
| `Sloper.UI.MeasurementCloud` | The measurements app's: the version follows what the file watch takes in, and a change made elsewhere is merged |
| `Sloper.UI.SourcesCloud` | What the next two share: a document with the files it uses, a new one for a pattern there, and saving from the cloud to this computer |
| `Sloper.UI.LayoutCloud`, `Sloper.UI.DrapeCloud` | The publish app's and the drape app's: each gives its document, and the drape app's saves a fit view |
| `Sloper.UI.CloudTab` | Connects those with the tab's part: its buttons, the save keys, waiting, what follows a save not done, Open Recent, and choosing a second file (`ChooseFile`). What differs between the apps goes through events |
| `Sloper.UI.CloudBrowser` | The Cloud tab's contents: the sign-in, the file open, and the list. The dialog for a second file holds its list, with a sign-in |
| `Sloper.UI.CloudFileDialog` | The dialog for a second file |
| `Sloper.UI.CloudPrompts` | The wait with Stop, the box for a save not done, and the questions about a measurement file |
| `Sloper.Editor.KeepTogether` | Which files go with a layout's or a drape's save, and under what names. It is given what the folder has, so it needs no network |

**A layout or a drape started for a cloud pattern** has no file yet. Ctrl+S opens the name box in the pattern's folder, as on the web. The toolbar's Save asks where on this computer. Closing the window and choosing to save it saves it beside the pattern, and one already there of its name is not replaced.

**Saving in the desktop apps:**

- A plain Save goes on while the user works. One that has to ask about the files that go with it, Save as and Open wait, with a Stop button once they take longer than a moment.
- Ctrl+S and Ctrl+Shift+S are the cloud's while the pattern's home is there. The menu and the toolbar then show no keys.
- Merge saves too, once the questions are answered. It is offered only for a save to where the file is open from.
- A working copy given on the command line is opened from the cloud. One of an account not signed in is refused, with who it belongs to; signed out, the tab with Connect… is shown.
- Whether a pattern changed during a save is told by comparing its text with the text sent.

- Text both the web and the desktop show moves to `Sloper.Editor.Captions`, so it is written once.
- Tests use a stand-in storage server beside the sign-in's stand-in host. They check each answer above, a lost answer, two windows on one file, a crash's leftovers and every kind of bad name.
- With no host set, a test checks that the apps make no request and no `cloud/` folder.

## Editor

A TypeScript single-page app per job, as on the desktop, sharing one engine module. Each is its own page, built into `web/out/design`, `web/out/measurements` and `web/out/publish`, and the drape viewer into `web/out/drape`. opensloper.com serves them at `/design/`, `/measurements/`, `/publish/` and `/drape/`. Drafting comes first, opening measurement files the user supplies. The measurements editor follows on the same structure, then publish. There are no measurement forms on the server.

- The canvas draws from the computed geometry the engine reports (Canvas2D, WebGL if needed), not from `render`'s SVG.
- Tools, shortcuts, snapping, undo steps and colours match the desktop, following these design files.
- Output is written by the engine and downloaded. Printing goes through the browser's PDF viewer.
- Anything a subscription gates is checked when online, with a grace period offline.

**It works offline**, as an installable web app. A service worker caches the editor and the `.wasm` file, the only things it fetches, so it installs from the browser and runs without a connection.

- `sw.js` (`src/design/serviceWorker.ts`) keeps every file of the app in a cache named after the build: the page, its scripts, the engine, the icons and the guide's examples. It answers from the cache before the network.
- The bundler gives it the list of files and a version made from their contents. It starts from an empty `out/design`, so no file an older build left is kept.
- The first worker takes the page over at once. A new build's worker installs beside the running one and waits. An Update button at the toolbar's end reloads into it, first writing the work not saved to the browser, which the reloaded page offers back. The old build's cache goes once the new one takes over.
- `manifest.webmanifest` lets the browser install it, with the app's icon as SVG and as PNGs at 192 and 512 px (`resources/web`, from `make-icons.sh`).
- Registering the worker is a convenience, so a browser without service workers runs the app as before.

### The Design editor

The design app's page is built (`web/`, see its README). The TypeScript is one npm project in `web/`, with the spike's page.

**The canvas** is drawn with Canvas2D from `editor_scene`.

- Wheel zoom and middle-button pan.
- Rulers along the top and left, as on the desktop (`CanvasRulers` in `ui/ruler.ts`): ticks and numbers in the pattern's unit, the unit named in the corner, the pointer marked on both. They show at first, and the Rulers button or key hides and shows them, for the session.
- A grid in the pattern's unit, at the user's step for that unit when the host gives their settings (The user's settings, below), else the desktop's default steps.
- Click and box selection.
- Drags of points and of the selection, through the drag methods, and the arrow keys (`editor_nudge`). A press on the canvas takes the focus from the side panel's lists and tabs, so the keys are the canvas's.
- The Point, Line, Curve (Shift+click carries it on), Circle, Rectangle, Piece, Notch, Seam, Text and Callout tools. The role their edges get is chosen in the *Draw as* box.
- Notes drawn and dragged. A note's text is typed in a field over the canvas, after Text or Callout or by double-clicking it.
- Labels: contextual, all or none, and all while N is held.
- Dependency arrows, as the desktop's: blue to what the hovered or selected objects read, and with the Dependents button on, purple to what reads them. `editor_label_keys` gives them with `links` (and `dependents`), from the shared `DependencyLinks`, since they follow the same selection and hover as the labels.
- Selected seams, and pieces' direction.
- Piece fills: tints and hatching of the piece's own colour or its material's, as the desktop's, from the look the scene gives each piece. The Piece Fills button hides and shows them, and Export SVG leaves them out while hidden.
- The Zoom tool: a box, a click or a Shift+click. Zoom In, Zoom Out and True Size, by button and key. A browser tab may keep Ctrl+1, and True Size goes by the browser's 96 pixels an inch.
- A click again in the same place goes on to the next edge there, and Alt+click to the next of everything there. The status bar says which it is of how many.
- The right-click menu, as the desktop's (`ui/contextMenu.ts`, from `editor_context_menu`), with the Select tool: the commands that fit, Change Point To, Select Here and Connected. Its submenus open on hover or a click. With a drawing tool, a right-click stops it, as on the desktop.
- Problem halos: a faint red halo under each object the Problems tab lists, as the desktop's, under the hover and selection paint. The Problem Marks button hides and shows them.
- The All Sizes button draws the pattern at every size of its size table behind it, with the key in the corner, as the desktop's (see [Multi-size output](multi-size.md)). The canvas asks for `editor_all_sizes` a fifth of a second after the last change, and not during a drag. The Problems tab lists the pieces that fail at another size after the pattern's own problems.
- The Annotations button hides and shows the notes. It is kept in the pattern's view, as on the desktop (`editor_show_annotations`), and follows the scene's `annotations`. The other buttons last for the session.
- Notes are drawn in the browser's sans-serif, as the desktop canvas uses the system's font. Their boxes come from the engine, which in Wasm has no font files and estimates text widths, so a box may be a little wider or narrower than its text.

**Commands:**

- Delete or Backspace deletes the selection, as do the Objects tab and the Delete button, disabled while nothing is selected. What is in use is asked about in a box (`ui/deleteDialog.ts`), as on the desktop; the Variables tab's Delete asks too.
- The *Tools…* box on the toolbar runs the desktop's Arc and its Tools > Edge, Offset, Points and Markings commands on the selection, grouped as the menu is, with Go to Source, which brings what it selects into view (double-clicking a copy does it too), and Edit > Lock and Unlock. Its commands on the selection are disabled while nothing is selected, and it goes back to its caption once a command is chosen. Convert Pattern Units… is last and needs no selection; it opens a box like the desktop's (`ui/convertDialog.ts`).
- After the tools, in the same list down the left, come the commands the desktop has on its toolbar down the left (issue #254). The list goes on in a second column when the window is too short for it (a grid filled column by column), and a line parts each group: Arc, Split Edge, Round Corner, the two Offsets, Merge and Break Point, Repeat Points, the Markings, and Rotate, Mirror and Move Copy, grouped as the Tools menu. `editor_tables` marks them (`button`, with each command's `icon`). They are disabled while nothing is selected.
- Suggest Seams is last in that list, in a group of its own, and works with nothing selected. It opens a box listing the pairs, none ticked (`ui/seamsDialog.ts`); Add Seams adds those ticked. With no pairs, the status bar says so.
- Three boxes sit over the Properties tab's rows, laid out as rows, as the desktop's choice rows (issue #253). Each shows only while it applies (`showBoxes` in `design/main.ts`):
  - *Draw as*: the role new edges get. Shown while the Line, Curve, Circle or Rectangle tool is chosen.
  - *Pieces*: the View menu's piece commands. Shown while a piece is selected, or while pieces are hidden or one is isolated, so Show All stays at hand.
  - *Change to*: Tools > Points > Change To. Shown while a point is selected.
  - Their items come from `editor_tables` (`roles`, `pieceViews`, `pointTypes`). The desktop keeps them on its toolbar and menus.
- The *Pieces* box runs the View menu's piece commands on the selected pieces. It is marked while pieces are hidden or one is isolated, and its hint says how many or which (`hiddenPieces` and `isolated` in the scene). Escape with nothing selected leaves an isolated piece, as on the desktop.
- Select Next and Previous, by button, or by the desktop's Ctrl+Tab where the browser passes it on: a browser tab keeps it, an installed app's window may not. They commit the field being typed in, stay on the object when it is refused, and put the cursor in the same row of the next object.
- The toolbar's Edit buttons, zooms, View toggles and these two show only their icons, so it keeps to two rows.
- Cut, Copy and Paste, by key and button. The fragment goes on the clipboard as text, so another tab or the desktop app (which takes a fragment from plain text) can paste it. The app keeps it too, for a browser that refuses the write. The paste key reads the clipboard from its paste event, the Paste button through the clipboard API, which the browser may ask about. In a text field they work on the text.
- New starts an empty pattern (`editor_new`, `TPatternDocument.NewPattern`). It asks before dropping changes not saved, then for the unit in a small box (`ui/newPatternDialog.ts`), preset to the user's unit when the host gives their settings, else to the open pattern's. It forgets the pattern's file, measurement file and folder. Browsers keep Ctrl+N, so it is the button only.
- Publish… opens the Publish app in a new tab, given the pattern as it stands, unsaved edits and all, and its measurement file, so Publish starts a layout for them (issue #222). They are handed over by `ui/appHandoff.ts`:
  - The Design page opens `../publish/?handoff=1` while the click counts; a blocked tab is said in the status bar.
  - The new page says it is ready (`postMessage`, same origin only), and is sent each file's name, text and, with File System Access, its handle. So Publish saves the layout beside the pattern and finds its files, as when it opens them itself.
  - The address loses `handoff`, so reloading the page does not wait again. Work left by a closed tab is offered only when nothing was handed over.
- The *Measurements…* box has File > Measurements' Open Set…, New Set… and Edit in Measurements App… (issue #222):
  - New Set… is the desktop's: an empty set (`editor_measurements_empty`) the pattern uses at once, filled in the Measurements tab, which opens. With File System Access it is written where the user chooses; else it is kept in memory, named after the pattern, until the tab's Save downloads it.
  - Edit in Measurements App… hands the set and the pattern to the Measurements app in a new tab, as Publish… does, with a link id. It opens the set and checks the pattern against it. It is refused while the Measurements tab has edits not saved.
  - When a page saves a set it says so to the site's other pages (`announceSaved`, a `BroadcastChannel`), with the set's name, text, handle and link. The Design page takes the set again when it is the pattern's: the same file by handle, or, without handles, the set it handed over by link. Edits not saved in its Measurements tab are dropped only when the user agrees, as the desktop's file watch asks.
- Open takes the pattern and measurement file together from this computer, matched by the name the pattern records. Then Save (in place or a download, as Files and storage says), Save as, Undo, Redo and Fit.
- Examples, in the Files tab, opens the user guide's example patterns. They are copied from `docs/examples` into the site at build time and fetched with the measurement file each names beside it. They are our files, not users', so the site may hold them.
- Export SVG downloads the draft as the canvas shows it, as the desktop's Export Draft SVG.
- Print… (`PrintDialog`) asks for the paper: A4, A3 or Letter, starting at Letter where that is the usual paper. It makes the publish app's tiled print of a new layout of the pattern as it is open, unsaved edits included: the pages with their captions, overlaps and marks, and the cover with the test square, the reminder to print at 100% and the page map. Open to print shows it in the browser's PDF viewer, in a tab opened while the click counts (a blocked tab downloads it instead). Download PDF saves it. Placing pieces by hand, leaving pages out and other kinds of output are the publish app's. It prints with the user's calibration when the host gives their settings, else at exactly 100%.
- The *Help…* box ends the toolbar of each web app, Design, Publish and Measurements, as the desktop's Help menu (`ui/help.ts`, issue #222):
  - User Guide opens the app's section of the guide in a new tab: `design/`, `publish/` or `measure/` under the guide's address.
  - Tours… (Design only) opens the Tours dialog, as the desktop's Help → Tours… will. So far it lists the tours with Start; progress, Continue and Start from step… are to come. See [Tours](tours.md).
  - About shows the desktop's About box: the logo, the app's name, the version, what it does, the licence, and a link to the source code.
  - The version and both addresses come from `editor_about`; the texts are the desktop's, from `Sloper.Editor.Captions`.
  - The box is as wide as its caption, so it fits at the end of a full toolbar.

**SVG stamps.** The toolbar reads the chosen SVG file locally and passes it as text to `editor_import_stamp`. The engine uses the desktop importer and the same one-step placement edit. It centres the stamp on the selection or in the canvas, stores the paths in the pattern and returns any import warnings. Files over the importer's size limit are refused before reading.

**The side panel's tabs** (`SideTabs`). A button above the tabs shows or hides the panel and reopens the last selected tab. The editor starts with the panel folded on narrow screens. A tab can sit at the foot of the column, and show a count on its icon.

- **Lists.** Objects, Variables and Measurements are lists on the shared `ListPanel`: search, rows by key, and the selection kept and painted by the list. A hidden tab builds its rows only once it shows.
- **Objects** follows the canvas selection, reveals what it selects, and zooms to it on a double-click.
- **Variables** is edited in the grid: name, formula and description. A formula has name completion from `editor_complete`, in a `FormulaCompleter` floating under the cell. A refused value stays in its cell in red, with the reason, as on the desktop. Add, Delete and Import… are below it. Import… reads another pattern file the user chooses and adds its variables, keeping those this pattern has. It selects the new ones and says what it kept, in a dialog too when one was kept or nothing came, as on the desktop.
- **Measurements** is edited in the grid, as on the desktop: values and descriptions, and a key only on a row Add made. Edits show in bold until Save makes them to the set and downloads its file, or Revert drops them. The size box and the test size pause while edits wait. Opening another pattern or set asks before dropping edits.
- **Properties** (`PropertiesPanel` in `ui/properties.ts`) comes first, as on the desktop. It draws the rows `editor_properties` gives for the selection as captions and controls. It builds them again only when the rows change, so a field being typed in keeps its text through a refresh, unless undo replaced the objects.
  - Names and formulas commit on Enter or leaving the field, with completion in formulas. Escape puts them back. A refused one keeps its text, with the reason under it in red.
  - Choices, boxes (with their caption beside them), numbers, colours and buttons commit at once. A colour is the material's, or its own from a colour box.
  - A note's text takes several lines: Enter adds one, and Ctrl+Enter or leaving commits. A font is typed, empty for the default. The note's text shows on the canvas as it is typed.
  - Choosing a grainline between two points enables the point boxes, and commits once both are chosen.
  - Giving an edge its own allowance puts the cursor in its new row.
  - A locked object's rows are read-only, apart from the Locked box.
- **Formula suggestions.** A formula row holding a value a formula could give (`suggest` on the row) has a wand at its right. The wand, or Alt+Down in the field, opens the suggestions under the row (`FormulaSuggestList` in `ui/formulaSuggest.ts`).
  - Each shows its value and how far off it is. With a size table it shows its values at the first and last sizes on a second line, and at every size in its tooltip. When none is close, a line above the nearest says so.
  - The field keeps the keyboard and passes the list Up, Down and Enter. Escape closes it. Taking one commits it as the field's formula.
  - While the list is open, dragging the point on the canvas changes only that field, along a dashed guide, and the list follows the drag.
  - Hovering or choosing a suggestion shows on the canvas where it would put the point and, with a size table, its object at the smallest and largest sizes.
  - With Contextual labels the canvas also labels the objects the rows in view read: `objects` on each of `editor_suggest`'s items, passed back to `editor_label_keys` as `suggestions`.
- **Materials** (`MaterialsPanel`) lists the materials and the cut list. `MaterialGrid` shows each material's swatch: a tint, or hatching at its angle. Edit or a double-click opens the Materials dialog (`MaterialsDialog`, a modal `<dialog>`).
  - New, Delete and each field are an undo step at once.
  - Typed fields commit on Enter or leaving them, and Escape puts them back. A refusal shows in red, with the reason.
  - Undo and Redo work inside the dialog, unless a field holds typing not committed. While it is open the window takes no other keys.
- **Features** (`FeaturesPanel` in `ui/featuresPanel.ts`) lists the features. It shows the chosen one's form for the canvas's selection, as the engine gives it: what it goes along, its fields and what Apply adds. Each feature keeps its values while another is shown, until another pattern is opened. A choice, a box, or a field left after typing asks the engine for the values that follow.
- **Garment** (`GarmentPanel` in `ui/garmentPanel.ts`) shows the engine's SVG as it comes.
  - The SVG sits in a shadow root, so its gradients' and filters' names meet no others on the page.
  - It zooms and pans by changing the SVG's view box, with a `ViewTransform` as the canvas uses. It starts fitted and on the first material. The wheel zooms about the pointer, a drag pans, and a double-click fits again. Follow canvas takes the canvas's zoom and centre.
  - Over the drawing it marks the selection as the desktop does: selected pieces outlined in blue, selected seams in orange, at a fixed width in pixels. The piece under the pointer gets a light tint, and the canvas highlights it too (`showOutsideHover`).
  - A click selects the piece on the canvas. Pieces are found by transparent copies of their outlines over the drawing.
  - Export… downloads the SVG at true size, or a PNG of the width asked for. The browser draws the PNG from the SVG, so its shading is the SVG's gradients rather than the desktop PNG's.
  - Light and shading strength are the user's when the host gives their settings, else the defaults.
- **Problems** (`ProblemsPanel` in `ui/problemsPanel.ts`) is at the foot of the column, as in every desktop app. Its title and icon count the problems, and it follows every change while hidden, for the count.
  - As `Sloper.UI.ProblemsPanel`, it knows nothing of documents and is shared by every app's page. Each app fills it with problems keyed by what they are about, and is told which key is chosen, pointed at or double-clicked. Those that stop printing are red.
  - The design page fills it from `editor_problems`, keying each by its object, variable or measurement.
  - The side panel's and the Problems tab's styles are in `ui/sidePanel.css`, which each page links.
  - Choosing a problem, by a click or Up and Down, selects its object on the canvas and brings it into view.
  - For a variable or measurement it opens that tab at its row (`chooseKeys`, which scrolls the row into view once it is listed).
  - Pointing at a problem highlights its object on the canvas. A double-click zooms to it.

**Talking to the engine.** Tools, shortcuts, and edge role colours and dashes come from `editor_tables`. The user's role styles, from the host, are drawn over them as the desktop's are. `PatternDocument` asks `editor_changes` after every call, and reloads the scene when the pattern changed. Mouse moves go through a latest-only queue, so a slow answer never piles up requests.

**The browser test** drives the built app in headless Chromium. It:

- opens the skirt, chooses from the lists and searches them;
- adds a variable, names it, has a formula refused and then taken, opens the completion list and deletes the variable;
- has a measurement's value refused and then taken, saves the set and reads the downloaded file, adds and reverts a measurement, and tries a test size;
- adds a point, drags it and undoes, nudges it, and drags a selected line;
- draws a line, a curve whose handle it drags, a rectangle made a piece with a notch, a circle and a seam;
- writes a note and a callout, and moves the note and the callout's tip;
- labels everything;
- changes a line to a curve, repeats points along it, locks and unlocks it from the Tools box and has a split refused;
- steps to the next object and back with the cursor in its name;
- isolates the new piece, leaves it with Escape, hides it and brings it back;
- edits in the Properties tab the added point (renamed, a formula refused and put back, another taken, a marker chosen, locked and unlocked), the new piece (cut twice, folded, given its own colour) and the note (its text retyped on two lines, made bold);
- selects a piece in the Garment tab and exports it, and chooses a problem in the Problems tab;
- checks that every listed example is on the site, and opens one.

### Structure

**Plain TypeScript, no UI library**, with the structure of the desktop UI copied. Each `src/ui` unit the web needs becomes a module of the same name (`Sloper.UI.ListPanel` → `ui/listPanel.ts`), with the same classes and hierarchy:

- a list panel base, with the objects, variables and measurements panels;
- property sections for the properties panel;
- tool handlers, with the snap tool under the point, edge and shape tools;
- a canvas host.

A fix or feature then lands in the same place in both. Names follow TypeScript's conventions (no `T` prefix, camelCase members) but are otherwise unchanged. The differences are kept where the platforms differ:

- **The document is a proxy.** `PatternDocument` in TypeScript sends JSON-RPC to the worker. It gets back the same change set as the desktop (`pattern`, `objectsReplaced`, `measurements`, `history`, `file`, `view`), and passes it to listeners as the desktop's `AddListener` does. The engine's editor server listens to its document and gathers the changes. `editor_changes` gives what gathered since it last answered, with the undo and redo names and the modified flag. The worker asks after each call, so every answer is followed by its changes without the API's replies changing shape. Every call is asynchronous; during a drag only the latest request counts, and older answers are dropped.
- **Widgets are ours.** A small control base wraps a DOM element, standing in for the LCL's `TCustomControl` and `TPanel`. The list grid is our own, on a table. Nothing from npm is in the shipped editor.
- **No `Free`, but listeners are removed** when a panel goes, through a `dispose` method, so a closed panel is never kept alive by the document.
- **Shared tables come from the engine**, not copied. Shortcuts, commands and their captions are read from it as JSON, so the two editors cannot drift. User-visible text sits in one strings module (`ui/strings.ts`), with one source with the desktop's (issue #156):
  - An entry names the Pascal `resourcestring` that holds its text, as `Unit.rsName`. `loadStrings` asks the engine for every OpenSloper resourcestring (`editor_strings`, from the RTL's own tables by `SetResourceStrings`) and puts the text in place of the names, wherever they sit, before the app shows anything.
  - A template is a function that calls `fill(name, …)`, which fills `%s`, `%d`, `%n:s` and `%.ng` as Pascal's `Format` does. A list is joined, and a plural chosen between two resourcestrings, in that function.
  - Captions in tables built when a module loads would keep the names, so those tables are functions, built when used.
  - The linker leaves out a resourcestring no engine code reads, so `Sloper.API.WebText` reads every one the web names; `web/tests/strings.test.ts` runs the engine under Node and names any that is missing.
  - Text both apps show that the desktop kept in its LCL units (its panels, dialogs and the publish and measurements windows) is in `Sloper.Editor.Captions`, which the desktop's units use and the engine compiles. A string is shared only when its meaning is the same, not just its words.
  - Text only the web shows is declared in `Sloper.API.WebText` beside its list, named after its `STRINGS` key (`openHint` is `rsOpenHint`), grouped as `strings.ts` groups it. A plural is two resourcestrings (`rsPiecesBoxHiddenOne`, `rsPiecesBoxHiddenMany`).
  - Only the text shown before the engine loads (Loading…, a failure to load, the app's name) and the title's mark for changes not saved stay written in TypeScript.
  - `web/tests/strings.test.ts` also checks each `fill` is given as many values as its text has placeholders.
  - An Oxlint rule of the project's own, `opensloper/user-text` (`web/lint/userText.ts`), reports text written where it is shown instead of in `strings.ts`, also when it is one part of a value (joined with `+`, chosen with `? :` or `??`), as `opensloper-make.sh check` does for Pascal text outside a `resourcestring`.

### The Publish editor

The Publish app's page is at `/publish/` (`src/publish/`, as `Sloper.Publish.MainForm`), built in small steps (#85), and a beta like the Design app.

- **Open** takes a layout with its patterns and measurement files, or patterns alone, which start a layout as the desktop's Open does.
- `LayoutDocument` (`document/layoutDocument.ts`) is the open layout, as the desktop's `TLayoutDocument`.
- The engine says which files the sources still need, by their paths from the layout. The chosen files have names only, so each is matched by name and given. A pattern found may name a measurement file, which is looked for in turn.
- The title names the layout. The status bar has a message and the problems' count, as on the desktop, with how many stop printing. After each change the message sums up the pages, blank and left out, or the one sheet's size, or the material used (`PreviewSummary`), unless a command says what it did.
- **The preview** (`PreviewCanvas` in `ui/previewCanvas.ts`, as `Sloper.Publish.PreviewCanvas`) is drawn with Canvas2D from `publish_scene`: the cover, the pages (blank ones grey, left-out ones crossed), the pieces with their tint, seam line, marks, lines and label (a nest with each size in its own colour and dashes, which the engine gives), and the information block's boxes, with its text once it is large enough to read.
- Fit Pages, Zoom In, Zoom Out and Zoom Area are on the toolbar. The wheel zooms about the pointer, and the middle button or Space with a drag pans. A new layout is fitted.
  - Zoom Area zooms to a box dragged, in on a click, out on a Shift+click; pieces cannot be pressed while it is on. Escape or its key turns it off.
- **Keys** come from the engine's tables (`publish_tables`, the desktop's `saPublish` shortcuts), as the design page's do:
  - The toolbar's commands (Open, Save, Save As, Export PDF, Undo, Redo, the zooms and Zoom Area) click their button, so a disabled one does nothing. Each button's hint names its keys, with Mod as Ctrl, or Cmd on macOS (`shortcutText`).
  - A field being typed in keeps its own Undo, Redo and letters.
  - Away from fields, as the desktop's preview takes them: Delete or Backspace sends the selected piece back to the tray or deletes the selected note; Escape lets go of a drag, a box, Zoom Area or the selection, the first there is.
  - Print waits for step 11; Reload has nothing to read again on the web.
- A press selects the piece under it, outlined in blue, as `publish_press` finds it. Dragging moves it, one undo step:
  - The engine moves it (`publish_drag`), on the desktop's 0.5 mm grid, and the scene is read again after each move. Only the newest move waits to be sent.
  - Letting go ends the step (`publish_release`). A drag the browser takes away puts the piece back (`publish_cancel`).
  - The press, the drag and the drop are `TPreviewDrag` (`Sloper.Output.Preview`), which the desktop's preview uses too.
- Sheet notes are drawn over the pieces, each in a dotted frame, as the desktop's `DrawNotes`: the leader, the white box, then the drawing or the text in its size and font, a tint when too small to read. The pattern notes printing with the pieces are drawn too, without a frame. The engine gives each in the design editor's scene shape (`SceneNote`).
  - A press on a note chooses it, outlined in blue, and opens the Notes tab. It lies over pieces, so it is found first. Dragging moves it, one undo step, as a piece.
- **The toolbar** has the desktop's commands in its order: Open, Save, Undo, Redo, Zoom In, Zoom Out, Fit Pages, Zoom Area, then Print…, Export PDF, SVG and DXF.
  - Where the browser has File System Access, Open uses its picker, and Save writes the layout back to the file it came from; Save As, shown only there, writes another. A new layout's first Save asks where. Only the text written counts as saved (`publish_text`, then `publish_saved`), so a failed write or a change made meanwhile keeps the layout marked.
  - The files the sources still need are looked for by their paths from the layout, or from the pattern a new layout was started for, in a folder the user has granted (`FileAccess.findBeside`), round after round, as a pattern found may name a measurement file. A folder the page may not read yet needs a click on Find them…, which asks for it. A layout started before its pattern's files were found is started again with them, so every piece is placed, as on the desktop.
  - Elsewhere Save downloads the layout file and counts it saved, and Open uploads.
  - The title marks a layout not saved, and leaving or opening another asks first.
  - Work not saved is kept in the browser as the design page's is (`Autosave`): the layout's text and every file its sources were given (`publish_snapshot`), with the files it came from, so it still saves to them. Another tab offers it once the tab that kept it has closed; opened again it counts as not saved (`publish_mark_unsaved`). Each app's work is its own, as both share the site.
- **Offline**: the page has a service worker and manifest of its own, as the design page has (`ui/serviceWorker.ts`, `ui/offline.ts`), with its own cache, and an Update button when a new build is ready.
  - Not yet as the desktop: a pattern or measurement file added in the Patterns tab is recorded by its name, beside the layout, where the desktop records its path from the layout; Save As into another folder keeps the paths the sources had.
  - Undo names the step it would take, as the desktop's menu does.
  - Print… (`publish/printDialog.ts`, as `Sloper.Publish.PrintDialog`) opens the PDF Export PDF writes in the browser's viewer, in a tab opened while the click counts, or downloads it, as the design page's Print… does (`deliverPdf`). The browser's print dialog chooses the printer, copies and pages, so this one says which to print first: the cover with the test square, then the rest. It is refused while a problem stops printing.
  - It prints with the user's calibration when the host gives their settings, else at exactly 100%.
  - Exports are downloads, refused while a problem stops printing.
  - Machine DXF, for cutting machines, is the desktop's only, with the machine profiles it needs. The web stops at PDF, SVG and DXF-AAMA.
- **The side panel** (`SideTabs`) has the desktop's tabs in its order. The Patterns tab (`publish/patternsTab.ts`) comes first:
  - The patterns in the layout, each captioned with its size once one is chosen, in red when it cannot be read.
  - Add pattern… and Remove pattern. Choosing a pattern adds it with its copies in the tray, one undo step each, and says how many.
  - For the pattern chosen: its measurement file, Choose measurements…, Use the pattern's own, and its size.
  - **Sizes…** (`ui/sizesDialog.ts`) opens the sizes of its table to tick, with All and None, as the desktop's does. Two or more are laid out as one nest, and the size then chooses the main one.
  - Files come from the browser's file picker and are given to the engine by name, as Open gives them. A pattern added may name a measurement file the layout lacks; one chosen with it is found by name, else the engine says it is missing.
  - The edits are `TLayoutDocument`'s (`AddPattern`, `RemovePattern`, `SetMeasurements`, `SetSize`, `SetSizes`), which the desktop calls too.
- The Materials tab (`publish/materialsTab.ts`), as the desktop's: a row for each material the patterns need, or for each size of a nest, with its size, pieces and how much, then each material's notes and how the estimate is made. It only reads (`LayoutMaterialNeeds`).
- The Info tab (`publish/infoTab.ts`), as the desktop's Information Block tab: Show, the fields it shows, On every page and the corner.
  - The fields are greyed while the block is hidden; the corner and every page while the output is not tiled (`OutputSettingUsed`).
  - A field shown anew prints last (`TitleFieldsWith`). Each change is `TLayoutDocument.ChangeTitle`, one undo step, which the desktop calls too.
- The Notes tab (`publish/notesTab.ts`), as the desktop's:
  - Add note puts one at the left below the pieces, chosen, its text ready to type over.
  - The chosen note's text with fields, size, lines, white box, font, bold and italic, and Delete note.
  - Typing sends the newest text once the one before is answered. Changes to one note within a second join one undo step.
  - A font name the engine cannot use (`CheckFontName`) is refused, said in the status bar and put back.
  - The edits are `TLayoutDocument`'s (`AddNote`, `ChangeNote`, `DeleteNote`), which the desktop calls too.
- Then the Pieces tab (`publish/piecesTab.ts`), as the desktop's:
  - Selected Piece: Turn 90°, Flip and Back to tray, for the piece selected on the pages.
  - Arrange: Place new pieces and Pack pieces. Pack fits the view and says what it did in the status bar.
  - Tray: the copies waiting to be placed. One dragged onto the pages is placed centred where it is let go, kept on the sheet (`publish_drop_copy`). A double-click or Enter places one in the rows below the others. Either way it is selected. A copy whose piece has a problem in the pattern is greyed and cannot be placed.
  - The edits are `TLayoutDocument`'s (`TurnPiece`, `FlipPiece`, `UnplacePiece`, `PlaceCopy`), which the desktop calls too, so both name the undo steps alike.
- The Output tab (`publish/outputTab.ts`), last above Problems, as on the desktop:
  - Output: tiled pages, large format, projector or material sheet, with the roll's or material's sizes and quarter turns.
  - Paper: A4, A3, Letter or a custom size, the margin, the overlap and the alignment marks.
  - Content: the piece fill, **Seam lines in nests**, the output profile and the material the layout is limited to.
  - Export: PDF, SVG and DXF, as on the toolbar. Print joins them once the web can print.
  - Settings that do not apply to the kind of output are greyed (`OutputSettingUsed`). A number is sent once typed or stepped.
  - Each change is `TLayoutDocument.ChangeOutput`, as the desktop's: changes within a second join one undo step; pages left out are forgotten once the page grid moves; a new material or kind takes its material's size. A change leaving nothing to print on is refused, said in the status bar and put back.
  - The machine profile is left out: it is only for Machine DXF, which the web does not offer.
- A right-click on a page leaves it out of the print, or puts it back (`TLayoutDocument.TogglePage`), whatever is on it.
- The side panel has the Problems tab at its foot, filled from `publish_state`'s problems, the blocking ones red. Clicking the status bar's count opens it. Choosing a problem about a placement selects that piece, as on the desktop.
- The view is `ViewTransform` (`editor/view.ts`), as the design canvas's. The desktop's preview has its own copy (`TPreviewView`), which zooms in only to 20 px per mm.

**Its methods** are named `publish_`, in their own table (`PublishMethods` in `Sloper.API.PublishServer`). The editor server passes them to a `TPublishApiServer`, which holds the layout document, so both pages use one engine module. They are not MCP tools.

| Method | Does |
| --- | --- |
| `publish_tables` | The Publish app's shortcuts, as `editor_tables` gives the design app's |
| `publish_open` | Opens a layout from its text, or starts one for a pattern among the files, with the files given (`OpenText`, `NewForPattern`) |
| `publish_add_files` | Gives more files, and reads the sources again. Not an undo step |
| `publish_files_move` | Records files at other paths, once they are put there. Not an undo step |
| `publish_state` | `layout_state`'s answer, with `missing`: the files the sources need and were not given; `tray`: the copies waiting, each with its caption and whether it can be placed; and `summary`, the status bar's |
| `publish_patterns` | The Patterns tab's list: each pattern's source id, caption, measurement file, whether the layout chose it, its size and sizes, and its problem |
| `publish_add_pattern` | Adds a pattern by its path, with files for it to read; one undo step |
| `publish_remove_pattern`, `publish_set_size` | Removes a pattern, or reads it at another size, by its source id; one undo step |
| `publish_set_sizes` | Lays a pattern out at several sizes, as one nest, by its source id; one undo step |
| `publish_set_measurements` | Reads a pattern with another measurement file, given with it, or its own for an empty path; one undo step |
| `publish_add_note`, `publish_delete_note` | Adds a sheet note below the pieces, or deletes one by its index; one undo step |
| `publish_note` | A sheet note as typed, for the Notes tab |
| `publish_set_note` | Changes a sheet note's text, size, lines, box, font, bold or italic; refuses a font name that cannot be used |
| `publish_materials` | What each material the patterns need, as the Materials tab lists it |
| `publish_title` | The information block: whether it shows, its fields, every field there is, its corner, every page, and whether the corner and every page apply |
| `publish_set_title` | Shows or hides it or one field, or changes its corner or every page; one undo step |
| `publish_output` | The Output tab's settings, which apply (`used`), and the papers, materials and output profiles to choose from |
| `publish_set_output` | Changes them, as the desktop's tab does (`ChangeOutput`); refused when nothing is left to print on |
| `publish_toggle_page` | Leaves the page at a point out of the print, or puts it back; one undo step |
| `publish_scene` | What the preview draws, worked out as the desktop's preview does (`PlacedPieces`, `Pages`, `PreviewCover`, `PreviewTitleBoxes`), with the sheet notes and the pattern notes printing with pieces |
| `publish_press` | Holds the sheet note at a point, or else the smallest placed piece (`ShapeAt`), for a drag; changes nothing |
| `publish_drag` | Moves what the press holds; the first move opens one undo step |
| `publish_release`, `publish_cancel` | Ends the drag's step, or puts back what it moved |
| `publish_drop_copy` | Places one copy from the tray centred on a point (`PlaceCopyAt`), one undo step |
| `publish_undo`, `publish_redo`, `publish_place_pieces`, `publish_pack` | The layout methods of the same names (`Sloper.API.LayoutServer`), each one undo step |
| `publish_turn`, `publish_flip`, `publish_unplace` | Turn 90°, Flip and Back to tray for a placed piece, by its placement index; each one undo step |
| `publish_place_copy` | Places one copy from the tray, by its index there, in the rows below the others; refused when its piece cannot be placed |
| `publish_save` | The layout file's text, counted as saved (`TLayoutDocument.SaveText`), to download |
| `publish_snapshot`, `publish_mark_unsaved` | The layout's text and the files its sources were given, kept as work in progress, with the paths they read now; and counting work opened again as not saved |
| `publish_text`, `publish_saved` | The layout file's text, to write to a file, and then that it was written (`TLayoutDocument.MarkSaved`): only that text counts as saved |
| `publish_export` | The layout as PDF, SVG or DXF-AAMA, in Base64, refused as the desktop's export is (`LayoutBytes`) |

The replies of the first three are `publish_state`'s, which also gives the undo state and whether the layout is modified. `LayoutDocument` asks for it after every change and tells its listeners.

### The Measurements editor

The Measurements app's page is at `/measurements/` (`src/measurements/`, as `Sloper.Measurements.MainForm`), a beta linked from the site, as Design and Publish are (#84).

- **The toolbar** has Open, Save, Save As, Undo and Redo, with shortcuts from the engine. Open takes a measurement set or size table (`.slm`). A refused open keeps the set and says why. Changes not saved are dropped only when the user agrees.
- **Examples** follows Open, as in Design and Publish. It opens the user guide's measurement files: one person, the size table, and the skirt and bodice tutorials' sets.
  - `measurements/examples.ts` lists them. The bundler copies them from `docs/examples` into the app, so they work offline.
  - One opens as a file without a handle, so Save asks where to put it. Changes not saved are dropped only when the user agrees.
- **Import…** and **Export…** follow, as on the desktop (`measurements/seamlyDialogs.ts`). The engine reads and writes the files with the desktop's `Sloper.Core.SeamlyFormat`.
  - Import… takes a Seamly2D or Valentina file (`.smis`, `.smms`, `.vit`, `.vst`), read in the browser and given to the engine as text.
  - The file becomes a new set, named after it as `.slm`, not saved and with nothing to undo. Changes not saved are dropped only when the user agrees.
  - A dialog reports what was read, renamed to the catalogue's keys, kept, corrected and noted, as the desktop's report window.
  - A file that is not one, or does not read, is refused with the reason, and the set open stays.
  - Export… commits the cell being edited, then asks which kind, as the desktop's save dialog's filter: multi-size (`.smms`, `.vst`) for a size table, or individual (`.smis`, `.vit`) of the size whose column the chosen cell is in.
  - The file is downloaded, and the set does not change. A refusal, such as sizes Seamly2D cannot take, stays in the dialog, so another kind can be chosen.
  - What could not be carried over exactly is reported in the same dialog as Import's.
- **Check Against Pattern…** and **Stop Checking** follow on the toolbar; the desktop has Stop Checking in its File menu, which the page has none of.
  - Check Against Pattern takes a pattern (`.sloper`), read in the browser and given to the engine as text. A file that is not one, or does not read as one, is refused with the reason, and the check before stays.
  - **Pattern Check** shows under the table while checking (`PatternCheck` in `measurements/patternCheck.ts`). It says the pattern has everything it needs, or lists what the set cannot give it: a key it lacks, or a key with no value for some sizes.
  - Choosing one shows its details beside the table. **Add or go to it**, a double-click or Enter adds a key the set lacks, with the catalogue's description, or goes to the empty value at its first size.
  - The pattern is not read again when it changes, as the desktop's is, since the page has only the text it was given.
  - It stays while another set is opened, as on the desktop.
- **Saving** writes the set to its file in browsers with File System Access. Save As picks another file, and Save downloads where the browser has no file picker. A set in cloud storage is saved there from the Files tab or with Ctrl+S (The Files tab, above). The page refuses to overwrite a set that changed on disk since it was read or written.
- **Work in progress and offline use** use the same browser storage and service worker as Design and Publish. A closed tab's unsaved set can be recovered and saved to the file it came from.
- **The title** names the file, with the modified mark while it has changes. **The status bar** has a message.
- **Narrow screens** (640 px or less, as a phone's; issue #385). Measurements are most likely typed on a phone, so this page must work there:
  - The page never scrolls sideways. The toolbar, Name and Notes and the bar over the table wrap; a table wider than the screen scrolls in its own box.
  - The toolbar's buttons show only their icons. Their captions stay their names (`aria-label`), and their hints their tooltips.
  - The side panel starts hidden, folded whole. The button at the end of the bar over the table shows it under the table, which keeps the screen's height, and the page scrolls down to it.
  - **Hide side panel** at the panel's foot hides it again and scrolls back to the table, so the button over the table need not be scrolled back to. Wider screens show neither button.
- **Name and Notes** are above the table, as on the desktop.
  - Enter, or leaving the field, commits it, as the desktop's `EditingDone`. Each change is one undo step; unchanged text makes none.
  - Escape puts back the set's text.
  - A field with text not yet committed keeps it when the set changes, until another set is opened. Opening another set commits it first, so the user is asked before it is dropped.
  - They are off until a set is open.
- **The table** (`MeasurementGrid` in `measurements/measurementGrid.ts`) is the shared `ListPanel`, as the desktop's grid: the key, a value column a size, or one Value column for a set without sizes, and the description, at the desktop's widths. It chooses one row at a time and has no search.
  - Every cell is edited in the grid, as the Design page's lists are, each edit one undo step. A key is renamed, and the status bar says patterns using the old key will show it as missing. A value is a number in the unit shown, a comma taken as the point, or blank to clear it in a size table. A refused edit stays red with the reason. An unchanged cell is not committed, so going through a table in inches does not round it.
  - **Add**, **Delete**, **Up** and **Down** are over the table, on the left, as on the desktop. Add opens the new row's key to type. Delete, or the Delete key, asks first. A moved row stays chosen.
  - **The size buttons** follow them, as on the desktop: Add size…, Rename size…, Delete size, Size left and Size right.
    - All but Add size act on the size whose column the chosen cell is in, and are off elsewhere.
    - Add size and Rename size ask for the name. A name that is empty or in use is refused, with the reason in the status bar.
    - Add size puts the size at the end. In a set without sizes, the first size takes the values, so the set becomes a size table.
    - Delete size asks first. The last size cannot be deleted.
    - A size moved left or right takes its values, and the chosen cell goes with it.
  - `ListPanel` takes any document that reads (`ListDocument`). It follows a `PatternDocument`'s changes itself; the measurements page tells its table when to build the rows again. `setColumns` gives it a column a size. When a rename changes the chosen row's key, its owner hears of the new selection.
  - The current cell keeps its column when the columns change, while that column can still be edited. Its owner hears when it moves to another column (`columnChanged`).
  - The grid's styles are in `ui/listPanel.css`, which the design page links too.
- **Show in**, over the table at its end as on the desktop, chooses mm, cm or inches. The engine formats the values in it (`FormatMeasure`), so they read as the desktop shows them. It starts at the user's unit when the host gives their settings, else at mm. A change lasts for the session.
- **The side panel** is on the right, as on the desktop, beside Name and Notes, the bar and the table. It is side tabs (`SideTabs`), Files and Body. In Body the figure fills the tab over **Add From the Catalogue**, which is at its foot (`CatalogueBrowser` in `measurements/catalogueBrowser.ts`).
  - It folds to its icons, as in the other apps. Its tab is 390 px wide on a wide screen, and narrows to 240 px with the window, so a tablet keeps it beside the table.
  - A group, a search, and the catalogue's measurements the set does not have yet, as the desktop lists them.
  - Under the list, the details of the measurement chosen in it, else of the table's row: its name, description, how to take it, and its typical range in the unit shown.
  - **Add to the file**, a double-click or Enter adds the one chosen at the end, with its key and description. Its row is chosen at its value, ready to type, and the list's choice is cleared.
  - A value outside its typical range is kept, as on the desktop. The status bar says so and its cell is tinted, but not on the chosen row.
  - **The body figure** (`BodyFigure` in `measurements/bodyFigure.ts`) shows where the set's measurements are taken, on front, back and side outlines, as the desktop's.
    - The engine draws it as SVG at the panel's size (`Sloper.Output.BodyFigureSVG`), and the page shows it as an image. The outlines are the desktop's curve, BGRABitmap's crossing spline worked out in Pascal, so the Wasm needs no BGRABitmap.
    - The measurement whose details show is highlighted on it; the table's row under the pointer is highlighted over that.
    - The pointer on a measurement's line shows its details, and a click chooses its row at its value. The engine says which line a point is on (`measurements_figure_at`).
  - The page fetches `measurement-catalogue.json`, which the build copies beside it, and gives it to the engine. Without it the table still works, and the status bar says why.
- `MeasurementDocument` (`document/measurementDocument.ts`) is the proxy of the engine's set, as `LayoutDocument` is of the layout.

**Its methods** are named `measurements_`, in their own table (`MeasurementsMethods` in `Sloper.API.MeasurementsServer`). The editor server passes them to a `TMeasurementsApiServer`, which holds a `TMeasurementDocument` of its own, apart from the design page's pattern and measurements. They are not MCP tools.

| Method | Does |
| --- | --- |
| `measurements_open` | Opens a set from its `.slm` text (`TMeasurementDocument.OpenText`): no file to watch, nothing to undo, not modified. Text that cannot be read is refused, and the set open stays |
| `measurements_state` | The set open, as its `.slm` file holds it (`SnapshotText`), without counting it as saved; an empty set before one is opened |
| `measurements_set` | A cell as typed, by the measurement's `key` and the `column` (key, value with its `size`, or description), as the desktop window commits it (`RenameKey` trimmed, `SetValueText` in the unit, `SetDescription`). A refused edit answers `done` false with the `reason`; `key` is the measurement's afterwards |
| `measurements_add` | A measurement at the end with a free key (`AddMeasurement`), answering its `key` |
| `measurements_delete`, `measurements_move` | Deletes a measurement, or moves it to `index`, by its key |
| `measurements_set_name`, `measurements_set_notes` | The set's name or notes, as typed (`SetName`, `SetNotes`); no undo step when unchanged |
| `measurements_add_size` | A size at the end, by its `name` (`AddSize`). A set without sizes becomes a size table. A name empty or in use is refused with the reason |
| `measurements_rename_size` | The `size`, by its index, renamed to `name` (`RenameSize`), refused as Add size is |
| `measurements_delete_size` | The `size` and its values (`DeleteSize`); refused for the last size |
| `measurements_move_size` | The `size` moved to the column `index` (`MoveSize`), with its values |
| `measurements_catalogue` | Loads the catalogue from its text (`TCatalogue.LoadFromText`). One that cannot be read is refused, and the one loaded stays |
| `measurements_catalogue_list` | The catalogue's measurements the set lacks, by `group` and `search` (`TCatalogue.Search`), each with `key` and `name` |
| `measurements_catalogue_entry` | An entry's name, description, how to take it and typical range in the unit; `found` false when there is none |
| `measurements_add_known` | A catalogue measurement at the end, with its key and description (`AddKnown`). A key the set has, or one not in the catalogue, is refused |
| `measurements_figure` | The body figure as SVG, `width` by `height` pixels, with the set's measurements and the `highlight` |
| `measurements_figure_at` | The set's measurement whose line is within a few pixels of `x`, `y` on a figure of that size, else empty |
| `measurements_check_pattern` | Checks the set against a pattern from its `name` and `text` (`UsePatternText`, `PatternTextMeasurementKeys`). One that does not read is refused, and the check before stays |
| `measurements_stop_check` | Stops checking |
| `measurements_add_missing` | A key the pattern needs at the end, with the catalogue's description when it has one (`AddKnown`) |
| `measurements_import` | A Seamly2D or Valentina file in place of the set, from its `name` and `text` (`ImportSeamly`, `TakeImported`): new, not saved, nothing to undo. Answers the `report`: `count`, and the lines `translated`, `kept`, `corrected` and `notes`. A file that does not read is refused, and the set open stays |
| `measurements_export` | The set as a Seamly2D or Valentina file of the `kind` (smis, vit, smms or vst; `ExportSeamly`), with the `notes` on what could not be carried over. An individual file from a size table holds the `size` given by its index, else the selected one. Written from a copy, so the set does not change |
| `measurements_undo`, `measurements_redo` | The document's Undo and Redo; refused when there is nothing to take |

Every one takes `unit`, the table's: mm (the default), cm or in; a bad one is refused before the set changes. Every one answers with `set`, and with the table as the page shows it: `unit`, `sizes`, and `rows`, each with its `key`, `values` (one a size, or the one value, as text in the unit, empty where there is none), `outside` (for each value, whether it is outside its catalogue entry's typical range) and `description`; `measurements_set` adds the `warning` for such a value; `pattern`, the pattern checked against, and `missing`, each with its `key` and the `sizes` with no value; and with `modified`, `canUndo`, `canRedo` and `undo`, the step Undo would take. Each edit is one undo step of the document's own history. `measurements_export` answers only its `text` and `notes`.

## Hosting

The apps are the files in `web/out/design`, `web/out/publish`, `web/out/measurements` and `web/out/drape`. They are plain static files, so any web server can host them, and the GPL lets anyone do so.

- `.wasm` files must be sent as `application/wasm`.
- A host should send the security headers the apps are built for:
  - a Content Security Policy that allows only the apps' own files, Wasm, inline styles, and `blob:` and `data:` pictures;
  - no framing by other sites (`frame-ancestors 'none'`);
  - `nosniff`, a referrer policy and HSTS.
- The service worker needs the apps served over HTTPS, or from `localhost` while developing.

opensloper.com's own site and services are kept in a separate repository and are not part of OpenSloper.
