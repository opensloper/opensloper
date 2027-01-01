# Tours

Part of the [OpenSloper design](../opensloper-design-document.md). The guided tours of the Design app, desktop and web (#292). Built: the tour file, the methods Show me may call, the runner with UI actions, the engine's methods, the tote bag, card wallet, skirt block, bodice block and sleeve block tours (`data/tours/*.tour.json`), with the measurement set a block tour starts with and the pattern the sleeve's starts from, and on the desktop and the web the Tour panel, the bubble, the Tours dialog and the progress kept, with Continue and Start from step…, and the first-use hint; and the site's link to the web app's Tours dialog; the tutorial page as the tour's one source, with each step's Read more and other guide pages; and pictures of a step, made from the web app, for the tote bag and the card wallet; and Point tool clicks that name the point measured from (`base`), which the bodice block uses.

A tour walks a new user through a tutorial inside the app. The Tour panel, above the canvas, says what to do next. A small bubble points at the tool, tab or field to use. The user does each step, or clicks **Show me** and the app does it. This saves switching between the user guide and the app, which matters most on the web, where new users arrive with nothing installed.

The bubble is not a pattern **callout** (a note with a leader, see Annotations in the [Design app](design-app.md)). The two never share code or names.

## The tour file

A tour is data, not code: a JSON file (`.tour.json`, `format` `tour`, `version` 1), read and written by `TTour` in `Sloper.Core.Tour` through `Sloper.Core.JSON`, like the other files.

| Member | Meaning |
| --- | --- |
| `title` | The tour's name in the Tours dialog, plain text |
| `description` | One sentence for the list, plain text |
| `units` | The unit of the new pattern the tour starts with: `mm`, `cm` or `in` |
| `tutorial` | The tutorial page it follows, a path under `docs/` (`tutorials/tote-bag.md`), for the link at the end |
| `pattern` | Optional: the pattern the tour starts from, in place of an empty one (below) |
| `measurements` | Optional: the measurement set the new pattern starts with (below) |
| `steps` | The steps, in order |

Each step:

| Member | Meaning |
| --- | --- |
| `id` | A name for the step, unique in the tour, for tests and for picking up where the user left off |
| `say` | The Tour panel's text, plain text. A blank line starts a paragraph |
| `section` | The anchor of the tutorial page's heading the step sits under, written from the page (see One source, below) |
| `point` | What the bubble points at (below); none shows no bubble |
| `wait` | What ends the step (below); none gives a **Next** button |
| `do` | What **Show me** does, in order: API calls and actions on named widgets and objects (below) |
| `more` | Up to three other pages of the guide the step offers beside Read more, each a `page` and a `label` (see Links to the guide, below) |

- It is in the file table (`Sloper.Core.FileInfo`), so the File formats page and `tour.schema.json` are written from it, and `check-schemas.py` checks the tours in `data/` against it.
- `point` and `wait` take exactly one member each (`wait` also `match`), which the loader checks, as the schema cannot.
- `do[].params` takes any members (`mkAnyObject`). The API checks them when the call runs.
- Loading is strict, since a tour should never half work:
  - Unknown members are refused, at the top, in a step and in a call, so a misspelt `wait` is never silently dropped.
  - Text is plain: no control characters but line ends in `say`. Step ids, tool, tab and command names are letters, digits, `-` and `_`. Row names are too, with `.` between parts, as a field's name has (`grainline.angle`). Object names are pattern names.
  - `tutorial` is a relative path of the guide ending in `.md`, with no `..`, so a tour cannot link elsewhere.
  - Limits: 500 steps, 200 calls a step, 200 names a wait, 2000 characters a `say`, 200 a title or name (`TOUR_MAX_*`).
- Loading checks only the file's shape. `CheckTourNames` checks that tools, tabs and commands exist (`CANVAS_TOOL_NAMES`, `TOUR_TAB_NAMES`, the selection commands, transforms, piece views and `suggestSeams`, `convertUnits`, `newPattern`), and the caller checks the methods. A Properties row depends on the object, so the front end checks it when it shows the step.
- The list of tours has each tour that loads and names tools, tabs and commands there are (`CheckTourControls`). It plays none, so that it opens quickly.
- Starting a tour runs `CheckTourNames`, which also plays the whole tour on a scratch pattern. One that fails is refused, with the reason. The tests do this for every bundled tour.

## A tour's start pattern

A tutorial can carry on from another's pattern, as the sleeve block does from the bodice block. A tour cannot open files. So the tour carries the pattern, in `pattern`, as a pattern file holds it.

- The loader loads it as a pattern file is loaded, with its checks and limits, and keeps it as that file's text (`TTour.PatternText`). It must be in the tour's unit.
- Its identity is dropped: each start makes a pattern of its own, with a new identity and no file.
- Its measurement file is dropped too. A tour whose pattern needs measurements gives them in `measurements`.
- The runner starts from it wherever it makes the tour's pattern, for the user and for the reference. So Replay, Start over and Start from step… give it too.
- What it holds counts as made before the first step: Show me is refused when the user's pattern has lost any of it.
- The tutorial page's tour comment names the example's file under `docs/` (`"pattern": "examples/bodice-block/bodice-block.sloper"`), and the generator puts the pattern in the tour file. When that example changes, `opensloper-make.sh docs` makes both tours again.

## A tour's measurements

A tutorial that drafts from measurements, as the skirt and bodice blocks do, needs its set in the pattern. A tour cannot read files, and `use_measurements` and `set_measurement` are not allowed. So the tour carries its set.

| `measurements` member | Meaning |
| --- | --- |
| `file` | The file name the pattern records for the set: letters, digits, `-` and `_`, then `.slm`, with no folder (`skirt.slm`) |
| `set` | The set, as a measurement file holds it |

- The loader loads `set` as a measurement file is loaded, with its checks and limits, and keeps it as that file's text (`TTour.MeasurementText`).
- Wherever the runner makes the tour's new pattern, for the user and for the reference, it attaches the set in memory under `file` (`UseMeasurementsText`). So Replay, Start over and Start from step… give it too.
- The set is never read from or written to disk while the tour runs. The Measurements tab shows it, and its edits change the set in memory.
- When the pattern is saved:
  - The web saves the set beside the pattern, as it saves any set given as text.
  - The desktop's first save puts it beside the pattern (`TPatternDocument.SaveToFile`). If a file of that name is there already, as when the reader saved the tutorial's file first, the pattern uses that file, as opening the pattern would. When it holds other measurements, the app asks first: use that file, or save the set under the next free name (`skirt2.slm`). Saying no to both saves nothing. Through the API, `save` is refused until its `measurements` says which. Otherwise the set is written there. From then on it is a file's.
  - This holds for any set given as text under a bare file name, such as one an Automation API client gives.
- The tutorial page's tour comment names the example's file under `docs/` (`"measurements": "examples/skirt-block/skirt.slm"`). The generator reads it and puts the set in the tour file, so the example's file stays the one source.

## What the bubble points at

The bubble points at something named, never at a place on the screen. The desktop and web layouts differ, and a window can be any size.

| `point` | Points at |
| --- | --- |
| `{"tool": "line"}` | A canvas tool's button, named as `CANVAS_TOOL_NAMES` names it |
| `{"command": "roundCorner"}` | A command, named as `editor_tables`' `selectionCommands`, `transforms` and commands name it |
| `{"tab": "variables"}` | A side panel tab |
| `{"property": "length"}` | A row of the Properties tab, by its id in `PropertyRows` |
| `{"drawAs": true}` | The *Draw as* box |
| `{"object": "B"}` | A pattern object by name, on the canvas, at its middle (`TourTargetPlace`): a point, an edge or a piece; the view scrolls to show it |

- Each front end keeps a table from these names to its own widgets: `Sloper.UI.TourAnchors` on the desktop, and on the web the attributes the widgets already have (`data-tool`, `data-tab`, `data-command`, a row's `data-row`, the boxes' ids), in `DesignApp.tourWindow`.
- An object's place comes from `TourTargetPlace` on both: the desktop calls it, and the web takes it from the step's `place`.
- A command can sit in a menu on the desktop and in the *Tools…* box on the web. So `say` never gives a menu path. The front end adds the way to reach the command on its own platform, such as *Tools → Edge → Round Corner*, from its command tables.
- A target that is not shown (a folded panel, a closed menu) is pointed at by what opens it.
- Shortcut keys are added the same way, from `Sloper.Core.Shortcuts`, so a changed key never makes a tour wrong.

## What ends a step

A step ends when the user has done what it asks, checked after each change and each tool, tab or selection change.

| `wait` | Ends when |
| --- | --- |
| none | The user clicks **Next**. A step with `do` must have a wait, or Next would skip its calls |
| `{"tool": "line"}` | That tool is chosen |
| `{"tab": "materials"}` | That tab is shown |
| `{"select": ["Top"]}` | Those objects, and no others, are selected |
| `{"objects": ["B", "C"], "match": "kind"}` | Those objects exist and match the reference (below) |
| `{"variables": ["width"]}` | Those variables exist and match the reference |
| `{"materials": ["Lining"]}` | Those materials exist and match the reference |

**The reference.** The runner keeps two hidden patterns of the tour's unit: the tour's own calls up to the step, and through it. They are never shown. The user's objects are compared with the second by name, so a tour writes what it expects only once, in `do`.

- **Next** carries both on by one step's calls; going to any other step makes them again.
- An object is compared as the pattern file writes it, its ID, name and lock left out. The operations table (`Sloper.Core.OperationInfo`) gives each member's kind.
- `match` `kind` compares the type, what the object is placed from (its points, edges, pieces and materials, by name) and its choices and flags, such as an offset's mode or an edge's role. A click's numbers never match exactly, so steps that make points by clicking use it.
- `match` `all`, the default, also compares formulas and numbers. Formulas are compared in name form with spaces left out, and a plain number by value, so `#width / 2` matches `#width/2` and `8` matches `8.0`.
- Variables are compared by formula. Materials by everything the file writes but the name, so colour, fill, fabric and sizes; a colour in any case.
- Everything is compared by name, not ID: a user who made and deleted a point has different IDs from the reference.
- When the user's object exists but differs, the check says how, for the Tour panel: *B should be: Offset point (it is: Free point)*, *B's length should be #width/2, not 30*. The panel offers Undo and **Show me**.
- A wait for objects, variables or materials the tour's calls do not make by then is an error in the tour (`CheckTourNames`).

## Show me

**Show me** does the step's `do` items on the user's pattern, one after another. An item is an API call or a UI action.

**UI actions** do what the user would: choose the tool, click where the tutorial says, pick the command, type into the row. The window shows each one as it is done, so the user sees the gesture, not only its result. API calls are for what has no gesture worth showing, or where a gesture is fiddly: a seam's sides, a transform, a whole table of variables.

| Item | Does |
| --- | --- |
| `{"method": "add_point", "params": {…}}` | An Automation API call |
| `{"choose": "line"}` | Chooses a canvas tool |
| `{"open": "variables"}` | Shows a side panel tab |
| `{"select": ["Top", "L"]}` | Selects those objects, and no others |
| `{"click": PLACE}` | Clicks with the chosen tool at a place; `"shift": true` for Shift+click; `"base": "O"` for a Point tool click measured from O (below) |
| `{"drag": "R", "to": PLACE}` | Drags from a point with the chosen tool and drops it at a place: the Point tool's re-pointing |
| `{"command": "roundCorner"}` | Runs a selection command on the selection, as `SELECTION_COMMAND_NAMES` names it: never a File, Edit or View command |
| `{"set": "length", "value": "#width / 2"}` | Types into a row of the Properties tab for the one selected object, by the row's id: a name, formula, choice (as shown), box (`true` or `false`), number, long text, font or colour. Never a button. The window opens the Properties tab first, as the user would |
| `{"drawAs": "placement"}` | Chooses a role in the *Draw as* box |

**Places** are worked out from names, never screen positions:

| `PLACE` | Is |
| --- | --- |
| `{"on": "A"}` | On the point A |
| `{"from": "A", "dx": 40, "dy": 0}` | Across and down from the point A, in the pattern's unit, y down: *level with A, 40 cm to its right* |
| `{"along": "Top", "at": 0.3}` | On the edge Top, that far along it from its start (0 to 1) |
| `{"x": 0, "y": 40}` | In open space, in the pattern's unit, y down |

- Offsets and places are at most `TOUR_MAX_OFFSET` (10000) units from where they are measured from.
- A Line or Curve tool's first click in open space, or level with a point, only starts the line: its point is made with the edge, at the second click, as for the user. So the second click cannot be placed from it. It is placed from another point, or in open space. A second click level with the start still makes a Length from it, as for the user.

- **Choosing the point measured from** (issue #373). A spot can line up with several points, and a click measures from the nearest. A Point tool click may name another as `base`, as the user chooses it in the snap ring (see Choosing the snap target in the [Design app](design-app.md)).
  - `base` sits beside the click, as `shift` does: `{"click": {"from": "O", "dx": 0, "dy": 8.2}, "base": "O"}`. It is a point's name.
  - It must be one of the ring's choices at the place (`SnapChoices`). Otherwise the click is refused (`rsToolNotAChoice`), which fails the tour's test.
  - Only the Point tool takes it. A `base` on another tool's click is an error in the tour.
  - Show me makes the point from `base` (`TToolClick.Base`). It moves the pointer to the place as for any click, and does not draw the ring.
  - The step's `say` tells the user to hold the button still and let go on that point's handle. It also says that **From** in Properties does the same after a plain click.
  - The step's wait already checks it: both `match` kinds compare what the point is placed from. The difference reads *P should be measured from O, not E*, a message of its own for an offset's base, in place of the general *P's base should be O, not E*.
  - Before it, the tutorials clicked and then dragged the new point onto the one wanted. The bodice block's front-centre and front-side steps use `base` instead.
- A click snaps as the user's would, with a fixed radius in mm (`TOUR_SNAP_RADIUS`), the same in the reference, on the desktop and on the web, whatever the zoom. So a click level with A makes an offset from A, as the tutorial says.
- The Line and Curve tools carry on from click to click within a step, as they do for the user. Choosing a tool, or the step's end, stops them.
- `select`, `choose`, `open` and `drawAs` change only the window, not the pattern. Without a window, as for the reference and the tests, the runner keeps them as its own state, so a `command` or `set` after a `select` works there too.
- Each UI action that changes the pattern is one undo step, labelled `Tour: <description>` through the document's `ChangePrefix`, as an API call is through the server's.

**Who does what.** The runner does every item, so the reference, the desktop and the web give the same pattern.

- The click's dispatch, from tool and snap to the edit (`ToolClick`), moves from the engine's `editor_tool_click` into `Sloper.Editor.ToolEdits`, which both use. Commands are `RunSelectionCommand`, and rows `PropertyRows`' commits, as the editors already use.
- Show me goes item by item, so the window can show each one. `TTourRunner` starts it with `BeginShowMe`, from the tool and *Draw as* the tour's earlier steps leave and the window's tab and selection, so Show me makes what the step checks for; `ActionPlace` gives an item's place in mm, `DoAction` does it, and `ShownUI` is the window after it. The window moves a pointer to the place, or lights up the tool, tab, command or row, then asks the runner to do it. It then follows the tool, tab, selection and *Draw as* role the runner reports.
- The engine offers the same as `editor_tour_actions`, which checks `MatchesBefore` and begins Show me, and `editor_tour_act`, refused until it has begun. Show me ends at its last item, on a failure, and when the step changes. With `look`, `editor_tour_act` only gives the place, so the window can move the pointer there first; otherwise it does the item and gives the window's state after it (`tool`, `tab`, `selection`, `drawAs`).

**Checks.** `CheckTourNames` also checks the actions' tools, tabs, commands, rows' kinds and roles, and that each place's names exist when the item runs. So does a click's `base`, and that its tool is the Point tool. A click that makes nothing, or makes something other than what the step waits for, fails the tour's test, as a failing API call does.

**The allowlist** still covers API calls only. UI actions can do no more than the user can with the mouse, and only through the same document edits.

- Only document edits are allowed: the methods that go through undo commands. The allowlist is a flag in the methods table (`TourAllowed`, set by `ForTours` in `Sloper.API.Methods`), off by default, so a new method is never allowed by accident.
- Never allowed: `open`, `import_pattern`, `save`, `export`, `use_measurements`, `set_measurement`, `import_variables`, `undo`, `redo`, anything with a file path, and the read-only methods, which a tour has no need of. A tour's measurements come with the tour instead (see A tour's measurements).
- `TTestTour` checks that no allowed method only reads, is one of those, or has a file parameter.
- The calls are made by `TApiTourCaller` (`Sloper.API.TourCaller`), which refuses any other method before the server sees it. The runner gets the caller from the API layer, as `src/editor` may not use `src/api`.
- Each call is one undo step, labelled `Tour: <description>`, through the server's `ChangePrefix`, as the assistant's are.
- A call that fails stops the step and shows the API's message, after `Step "<id>" could not be done:`. The tour stays at the step, so the user can undo and try again.
- Before running, the front end asks the runner whether the user's pattern has what the step needs (`MatchesBefore`): every variable, material and object the tour made before the step, of the same kind. If not, it offers to rebuild the pattern from the start of this step.

## Moving through a tour

Choosing a tour is one choice, made once, so it is a dialog. A running tour has the Tour panel and the bubble.

- **The Tour panel** holds the step's text, its check and every control of the tour. It sits across the top of the canvas, between the toolbar and the rulers, so it never covers the canvas or the side panel.
  - A floating bubble with all of it was always in the way of the drafting.
  - A tab in the side panel would be hidden whenever the step's work is on another tab (Variables, Properties, Features), and the user would miss the step's check.
- **The bubble** is small: it points at what the step uses, beside it, with the step's number and the way to reach it (*Step 11: Tools → Transform → Move Copy…*).

**Choosing a tour.** Help → Tours… on the desktop, and *Tours…* in the *Help…* box on the web, open the Tours dialog.

- It lists the bundled tours by title, at the left. Beside the list it shows the tour chosen: its title, description, number of steps and progress (*Not started*, *At step 4 of 12* or *Finished*). With none chosen, it says what the tours are.
- Its buttons are in one row along the bottom: **Start**, **Continue** and **Start from step…** for the tour chosen, and **Close**. The tour's buttons are enabled only while a tour is chosen, and Continue only when it is offered (below).
- It is as high as the longest description, so it keeps its size whichever tour is chosen. On the web, every description is laid out in one cell with only the chosen one seen.
- **Start** begins at the first step. **Continue** picks up at the step reached. **Start from step…** lists the steps, by number and the first line of `say` (`TourStepLine`, cut to 80 bytes), with the step reached chosen.
- Continue is offered from the second step to the one before the last (`TourProgressView`). A tour at its last step shows *Finished*. So does one finished before and now at its first step.
- Starting is like File → New: the window asks to save unsaved work, then makes the pattern as at that step, in the tour's unit, with no file.

**The Tour panel**, top to bottom:

| Row | Holds |
| --- | --- |
| Heading | The tour's title and *Step 4 of 12*, and the close button |
| Text | The step's `say`, three lines high; longer text scrolls |
| Speed | A slider for how fast Show me goes, with its value in per cent |
| Status | One line: *Status:*, then its value as plain text, with its buttons (Undo, *Start this step again*, Tutorial page, Save) |
| Buttons | **Back**, **⋯** and **Hide marker** at the left, **Show me** and **Next** at the right |

- It is shown while a tour runs and hidden when it ends. Its height stays the same from step to step, so the canvas below does not move.
- The status's value says where the step is, so the user always sees why Next is or is not enabled:
  - *Read this, then click Next*, for a step with no wait;
  - *Not done yet*;
  - *Done.*;
  - how the user's object differs, with Undo;
  - a refusal, with *Start this step again*;
  - the end of the tour, with Tutorial page and Save.
- A value too long for its line is cut short, and shown whole as its tooltip.

**The panel's controls.**

| Control | Does |
| --- | --- |
| **Next** | The next step, once this one is done (or at once, when it has no wait) |
| **Show me** | Does the step for the user, item by item |
| **Back** | The step before, rebuilding the pattern |
| **Hide marker** | Hides the bubble, or shows it again (**Show marker**) |
| **⋯** menu | **Start over**, **Start from step…** and **Tutorial page** |
| Close | Leaves the tour. The pattern stays, so the user can carry on alone or save it |

- **Back**, **Start over** and **Start from step…** rebuild the pattern: a fresh pattern, then every earlier step's `do`. This always gives the state the step expects, whatever the user did. They ask first when the user has changed the pattern since the tour's last step.
- At the end the status links to the tutorial page and offers File → Save.
- On the web the ⋯ menu is a *More* box, as the toolbar's other menus are. On the desktop it is a *More ▾* button with a popup menu.
- There is no Pause: the panel covers nothing, so there is nothing to fold away.

**The bubble.**

- It sits beside what the step points at, to its right if there is room, else left, below or above (`PlaceTourBubble` in `Sloper.Editor.Tour`, `placeBubble` in `web/src/editor/tour.ts`), with an arrow to it. A blue frame lights up the widget.
- It stays level with what it points at, even when that puts it over the Tour panel, as beside a toolbar tool.
- The panel's **Hide marker** button hides it, so the text under it can be read, and **Show marker** brings it back. A click on the bubble hides it too.
- Hide marker is enabled only when there is a bubble to hide or show. A new step shows the bubble again.
- It shows *Step 4*, and after it the way to reach the target when there is one (above).
- It shows again whenever a step begins, also when the same step begins again.
- It is hidden when the step points at nothing, at an object off the screen, while Show me runs, and once the step is done.
- As a step begins, the whole drawing comes into view, with the object the step points at. The canvas zooms out if they do not fit, never in, with room for the labels beside the outer lines.
- The bubble follows the canvas as it pans or zooms.
- The drawing stays where it is on the screen as the panel shows or hides: the view pans by as much as the canvas moves.

**Both front ends** check the step on every change to the pattern, tool, tab, selection and *Draw as* box. Show me moves a pointer to each click's place, scrolling it into view, or lights up the tool, tab, row or command an item uses, waits a moment, then does it. A refusal, as Show me's when the pattern lacks what the step needs, stays in the status until a step begins, with *Start this step again*.

- *Start this step again* makes the pattern again without asking: the pattern already lacks what the step needs.
- It counts as the step beginning, so the refusal goes and the bubble shows again.
- Show me stops when its tour ends or another starts, so it never acts on another tour. The desktop stops its Show me timer as the tour ends; the web's Show me checks a run number before each item.

**Show me's speed.**

- The panel's Speed slider runs from 0 to 100 %, in steps of 10. The default, 50 %, is the pace Show me always had.
- It scales Show me's wait before each item (700 ms at 50 %): four times as long at 0 %, a quarter at 100 % (`TourSpeedDelay` in `Sloper.Editor.Tour`). A change counts from Show me's next item.
- On the web it scales the pointer's move and its rest (450 and 250 ms at 50 %), as `tourDelay` in `web/src/editor/tour.ts`.
- It is kept between tours and runs: `tourSpeed` in the settings file, written only when not the default; `opensloper-tour-speed` in the browser's storage.

**The web** (`TourController` in `web/src/ui/tourPanel.ts`):

- The panel is the first row of the canvas host's grid, across the rulers and the canvas. The canvas and rulers follow its size through their resize observers.
- The step's text is set with `textContent`, a paragraph each, in a box three lines high that scrolls.
- The bubble is fixed over the page and lets clicks through, so it never blocks what it points at. Its arrow is a CSS triangle, level with the target.
- On a narrow screen the buttons wrap.

**The desktop** (`Sloper.UI.TourPanel`):

- The panel is docked at the top of the canvas area, above the rulers. The bubble and the frame float over the main window, as panels of the form, so they never take focus from the canvas or a field.
- The step's text is a read-only memo, so it scrolls and never takes markup.
- The bubble's arrow is a triangle in its text, on the side facing the target.
- The canvas draws the Show me pointer, a blue dot, at each click's place.
- It checks the step after each change has settled.

**Picking up again.** The step reached is kept for each tour, by its id, and whether the user ever reached the last step. The Tours dialog shows it as the tour's progress and offers Continue.

- The desktop keeps it in the settings file, as `tours` (`TAppSettings.TourProgress`). It is saved as each step begins.
- The web keeps it in the browser's storage, under `opensloper-tour-progress`, and gives it to `editor_tour_list`. So both word the progress the same way, from `TourProgressView`.
- A step the tour no longer has, after an update, counts as not started.

- Leaving, File → New and File → Open end the tour, and keep the step for Continue.

**Finding the tours.** A new user is offered the first tour without looking for it; an experienced one never sees the offer again.

- The first time the Design app opens with an empty pattern, the canvas shows a hint: *New here? Take the tote bag tour*, with **Start** and a close button.
- Its **Start** hides it only once the tour starts, so cancelling the question about saving first leaves it there.
- Closing it, or starting any tour, hides it for good. It is a kept flag, not a preference: `tourHintClosed` in the settings file, `opensloper-tour-hint-closed` in the browser's storage. Any tour's progress also hides it.
- Changing the pattern, as drawing or opening a file does, hides it until the app next opens.
- On the desktop, a pattern given when the app starts means no hint.
- On the web it stays inside the canvas, so on a narrow screen it never covers the side panel.
- The site's home page links to the web app with the tour named (`/design/?tour=tote-bag`), which opens the Tours dialog at that tour rather than starting it. Only a bundled tour's name is taken; any other is ignored. The address loses the parameter, so reloading does not open the dialog again.

**Other windows.** While a tour runs, the Claude tab and the automation socket still work, and edit the same pattern. The tour checks what it finds.

## Where the code goes

| Part | Where |
| --- | --- |
| The tour file: loading, checking and the schema's table | `Sloper.Core.Tour`, no LCL |
| The runner: step, references, waits, matching, Show me, and the names a tour may use | `TTourRunner` and `CheckTourNames` in `Sloper.Editor.Tour`, no LCL. It takes the UI state (tool, tab, selection keys) from the front end on each check, and makes the calls through a `TTourCaller` |
| The calls | `TApiTourCaller` in `Sloper.API.TourCaller`, which keeps to `TourAllowed` |
| The engine's methods | `TTourSession` in `Sloper.API.TourSession`, which `TEditorApiServer` hands the `editor_tour_` methods; not MCP tools. See below |
| The desktop's Tour panel, bubble and anchors | `Sloper.UI.TourPanel`, `Sloper.UI.TourAnchors` |
| The desktop's Tours dialog | `Sloper.UI.ToursDialog` |
| The web's Tour panel and bubble | `TourController` in `web/src/ui/tourPanel.ts`; the widgets it points at come from `DesignApp.tourWindow`. Its copies of `PlaceTourBubble`, `TourSpeedDelay` and `TourGuidePage` are in `web/src/editor/tour.ts` |
| The web's Tours dialog | `web/src/ui/toursDialog.ts` |
| Bundled tours | `data/tours/*.json`, read through `TAppPaths`; the web build copies them into the app and passes the text to the engine |
| A tour from its tutorial page | `TourFromPage` in `Sloper.Docs.Tours`, run by `opensloper-cli doc docs/tutorials/NAME.md` |

## The engine's methods

The web editor runs a tour through these, with the tour file's text; the desktop calls the runner directly.

| Method | Does |
| --- | --- |
| `editor_tour_list` | Each tour's title, description, unit, tutorial, number of steps and step lines, from the texts given, or why it cannot be offered (it fails to load or `CheckTourControls`). With the progress kept, also the progress as shown and the step Continue goes to |
| `editor_tour_start` | Loads and checks the tour, then makes the pattern as at the step given (the first by default): a new pattern in the tour's unit and the earlier steps' calls. Like File → New, so the editor asks to save first |
| `editor_tour_state` | The step and its check, with `place`: the middle of the object the step points at, in mm, or null |
| `editor_tour_next` | The next step. Refused until the step is done, unless it has no wait, and at the last step |
| `editor_tour_goto` | A step by its id, making the pattern again: Back and Start from step |
| `editor_tour_actions`, `editor_tour_act` | Show me, item by item: the step's items with their places in mm, then one done. The first is refused, with `MatchesBefore`'s reason, when the pattern lacks what the step needs |
| `editor_tour_steps` | Every step's `id`, `say` and first line, in order: for Back, Start over and Start from step |
| `editor_tour_end` | Leaves the tour; the pattern stays |

- Every method but list, steps and end answers the step: `index`, `count`, `id`, `say`, `point` and `wait` as the file writes them (null for none), `showMe` when the step has calls, `last`, and `status` (`waiting`, `done`, `differs`) with `message`. Also the tour's `title` and `tutorial`, and the step's links, each under the guide's address: `readMore`, the tutorial at the step's section (`''` for a tour with no tutorial), and `more`, a `label` and a `link` for each other page. The front end adds the guide's address and takes no link from the file.
- The window's state comes with each call: `tool`, `tab` and `selection`. The engine cannot see them.
- Start, go to and Show me are refused while a change is open, such as a drag.
- A tour that fails to start leaves no tour running. One whose own call fails on Next is ended, with the reason.

## Security

A tour can do no more than edit the pattern, and Undo reverses that.

- `do` runs only allowlisted methods (above), so a tour cannot read or write files, start programs or reach the network.
- UI actions are a closed list: no keys, menus or dialogs. Commands are the selection's only, tabs leave out the Claude tab, and rows leave out buttons. The window never fakes a click or a key: it lights up the target and the runner makes the change, so a tour cannot reach a dialog, a file chooser or another app.
- Text is plain text. The web bubble sets it with `textContent`, never as HTML. The desktop panel shows it in a read-only memo, with no markup. The only links are to the guide: the tutorial's and a step's other pages. The app makes each from a checked path and anchor and the documentation's address, never a whole address from the file.
- The assistant's API key and the automation token are not reachable through the API, so not from a tour.
- A link to the web app (`?tour=`) can only name a bundled tour. It opens the Tours dialog, so it never starts a tour or changes the pattern without the user.
- Only the bundled tours are offered. If tours can be loaded later, they are marked untrusted, say so before starting, and keep the same allowlist.
- The loader limits the file as the others do (nesting, numbers), and also the number of steps and the length of each text.
- Progress kept in the browser's storage is read for the bundled tours' names only, so no other key (such as `__proto__`) is taken.
- Before tours can be loaded from outside the app, two gaps found in the security review must be closed:
  - The file has no limit on its total size, and a call's `params` none on theirs. Only counts, nesting and text lengths are limited.
  - Plain text allows Unicode direction controls (such as U+202E), which can make text read differently from what it is. The check should refuse them.

## Tours and the tutorials

- The tote bag tour comes first. Its example pattern was built through the API in the tutorial's click order, so the tour's `do` calls are those calls and its points get the tutorial's names. Then the card wallet, the same way.
- Then the skirt block and the bodice block, which start with their tutorial's measurement set.
- Each tutorial's text and example are written as the clicks make them:
  - A click that lines up with more than one point is measured from the nearer one, so the skirt's C, E and F and the bodice's C are measured from the point just above.
  - Where that is not the point wanted, the tutorial ties the new point to it by dragging, as the bodice's front points are dragged onto O, then given Across and Down.
- Then the sleeve block, which starts from the bodice block with the example size table. The user chooses a size in it, so a test does its Show me at other sizes too.
- Then the trouser block, which starts empty with the same size table and is tested at the same sizes. A seam is compared edge by edge, so its steps say what order to click the edges in, though the app takes any.
- The Tours dialog offers them in `BUNDLED_TOURS`' order: the tote bag, the card wallet, the skirt block, the bodice block, the sleeve block, the trouser block. The first-use hint and the site's link start the tote bag, which needs no measurements.
- A test replays every bundled tour and compares the result with its example pattern, `docs/examples/<name>/<name>.sloper`, object by object (`PatternDifferences`), so a tour that drifts from its tutorial fails. It also checks that each step's Show me ends with the step done.
- Tours are in English, as the user guide is. When the apps are translated, a tour's texts are translated with them, a file per language beside the English one (`tote-bag.de.json`, its `say` only).

## One source: the tutorial page

Built for the tote bag, the card wallet, the skirt block, the bodice block, the sleeve block and the trouser block. The feature tutorials (zip, dart, hem, facing, buttons) keep no tour.

The tutorial page holds its tour. Each step is an HTML comment beside the prose it follows, so the writer edits one file and the two cannot drift apart.

- The page is the source: `docs/tutorials/tote-bag.md`. Zensical renders it as now; a comment shows nowhere on the page, only in its HTML source.
- `data/tours/tote-bag.tour.json` is generated from it by `opensloper-make.sh docs`, as the reference pages are. It is never edited by hand. The apps read it as now.
- `opensloper-make.sh docs` writes a tour for each file in `data/tours`, from the page of the same name in `docs/tutorials`.
- A test fails while a committed tour is out of date with its page, as for the reference pages. The replay test then checks it against the example pattern, as now.

**The comments.**

| Comment | Holds |
| --- | --- |
| `<!-- tour {…} -->` | Once, before any step: `title`, `description`, `units` and, for a tour that needs them, `pattern` and `measurements`, a pattern and a measurement file under `docs/`, and nothing else. `tutorial` is the page's own path, `tutorials/NAME.md` |
| `<!-- tour-step {…} -->` | A step: the members of a step in the tour file (`id`, `say`, `point`, `wait`, `do`, `more`, `picture`) as JSON; the generator adds `section` |

- The tour's `title` and `description` are its own, not the front matter's. The front matter's are written for search engines. The Tours dialog wants a short name and one sentence.
- A comment starts a line with `<!-- tour` or `<!-- tour-step`, and its `-->` ends a line. It can run over several lines.
- A step's comment goes where its part of the prose begins. A step can cover several numbered items, as `body` covers the outline's nine clicks.
- A comment between two items of a numbered list would end the list. So the comments of steps that begin inside a list go just before the list, in order.
- Steps are in the page's order.
- `say` stays written out. The panel's text is shorter than the page's, and plain text, with no tables or keys.
- The JSON is checked as the tour file is: the generator loads the result with `TTour` and `CheckTourNames`, and refuses a page whose comments fail.
- A comment cannot hold `--`, so the generator refuses one that does, rather than end it early.
- Comments and headings in the front matter and in fenced code blocks are not read.
- A step before the page's first `##` heading, under its title, has no `section`.
- The generator is in `src/docs` (`Sloper.Docs.Tours`), run by `opensloper-cli doc`, and writes through `Sloper.Core.JSON`.

**Links to the guide.** Each step links to more on the page it came from, and can link to other pages of the guide.

| Step member | Meaning |
| --- | --- |
| `section` | The anchor of the page's heading the step sits under, such as `2-the-body`. Written by the generator, never by hand: it refuses a step comment that gives one |
| `more` | Optional: up to three other guide pages, each a `page`, a path under `docs/` with an optional anchor (`design/shaping.md#rounded-corners`), and a short `label` |

- The Tour panel's status row has **Read more**, on every step. It opens the tutorial page at the step's section, or at its top for a step with none.
- The step's `more` pages are offered beside it, by their labels. On the web they open in a new tab; on the desktop through the guide, as Tutorial page does.
- On the desktop, a page of the offline guide is opened by its `file:` address with the anchor. Some systems drop the anchor and open the page at its top.
- The ⋯ menu's **Tutorial page** stays, and opens the page at its top.
- The generator makes anchors as the site does (Python-Markdown's `toc` slugs: lower case, punctuation dropped, spaces to `-`, and `_1`, `_2` on a repeated heading). It drops letters beyond ASCII, where the site keeps an accented letter's base letter, so headings over steps keep to ASCII.
- A test fails if a `more` page is missing, or has no heading with that anchor, or a step's section is not a heading of its tutorial page. So a renamed heading breaks the test, not the link.
- The status row's situational buttons (Start this step again, Undo, Tutorial page, Save) come after the links.
- A link is built as `tutorial` is: the guide's address, then the path through `TourGuidePage`, then `#` and the anchor (`TourGuideLink`). A file never gives a whole address.
- Paths are checked as `tutorial` is: relative, `.md`, no `..`. Anchors are letters, digits, `-` and `_`. A label is plain text, at most 60 characters.

## Pictures from a step

A step can ask for a picture of the app at that step, for its tutorial page. Pictures are made by a script, never taken by hand, so they can be made again after the app changes.

| `picture` member | Meaning |
| --- | --- |
| `image` | The file, under `docs/tutorials/images/`, ending `.png`: letters, digits and `-` |
| `of` | What to frame, as `point` names it (`{"tool": "line"}`, `{"tab": "variables"}`, `{"object": "B"}`), or `{"canvas": true}` for the drawing. Default: the step's `point` |
| `when` | `start`: as the step begins, with the bubble. `done`: after Show me, without it. Default `start` |
| `margin` | Room round what is framed, in CSS pixels, 0 to 400. Default 120 |

**How a picture is made.**

- The pictures come from the web app, so they look the same whoever makes them: one window size (1280 × 800), Show me at full speed. The web app has only a light theme.
- `web/tools/pictures.ts` drives the built web app in headless Chromium through each tour that names a picture. It uses puppeteer-core and the helpers of the browser tests (`web/tests/browser.ts`).
- It serves the tours from `data/tours/`, so they are the ones just written from their pages, not the web build's copies.
- At each step with a picture, the Tour panel hides, so the picture shows the app with only the bubble and the lit button.
- The frame is what `of` names and the bubble, with the margin, inside the window. The drawing without the bubble stays inside the canvas.
- The engine gives the step's `picture`, with what it frames resolved (`of`, or the step's point) and that object's `place`.
- The web Tour panel works out the frame. It keeps it in the body's data, `tourPicture`, only while the step is as the picture wants it: begun, or done once Show me is over. The script waits until the frame stays the same, then saves the crop.

**Running it.**

- It runs only on request, `opensloper-make.sh docs --pictures`, as it needs a browser and the web build (`opensloper-make.sh web`). The PNGs are committed.
- The writer puts the picture on the page with a normal image link, `{ .app }`, at the end of the step's prose. The class gives it a thin border.
- A test fails if a picture a tour names is missing. It cannot tell a stale one; they are made again before a release.

**Checks.**

- The apps ignore `picture`. The loader checks its shape, as the rest of the file.
- Each picture of a tour has its own file.
- A picture must frame something: a step with no `point` gives `of`.
- Draft pictures stay as they are, drawn from `images.list`.

