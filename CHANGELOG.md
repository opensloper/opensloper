# Changelog

What changed in each version of OpenSloper. Changes are added under
Unreleased until the release; `opensloper-make.sh bump` then names the
section with the version chosen from them, and the release workflow puts that
version's section in the notes of its GitHub release. A version left without
notes here gets the list of its commits since the last release instead
(`opensloper-make.sh release`). Issue numbers (#3) link to GitHub.

The layout follows [Keep a Changelog](https://keepachangelog.com): Added,
Changed, Fixed and Removed under each version.


## Unreleased

- **View → All Sizes**, or the All Sizes button in the web Design app, draws the pattern at every size of its size table behind the size you work on, each in its own colour, so you can check how it grades. The Problems tab then also lists the pieces that fail at another size (#625).
- A piece can name one point that its sizes line up at, under **Align sizes at** in its properties. Without one they lie as drafted. A piece on a fold always lines up along its fold (#625).
- The Publish app, on the desktop and the web, can print several sizes over each other, as one nest. Choose them with **Sizes…** in the Patterns tab. Each size has its own dashes, colour and name along its cutting line, and a key lists them. The PDF has a layer for each size, SVG a group and DXF-AAMA a block. **Seam lines in nests**, in the Output tab, shows their seam lines too (#625).
- The Publish app has an example layout of the T-shirt in sizes 8 to 16, and the user guide a page on printing several sizes (#625).
- With a nest, the Materials tab, the `{materialneeded}` field and `opensloper-cli materials` give the amount for each size (#625).
- `opensloper-cli layout` has `--sizes`, with a list such as `8,10,12`, or `all` (#625).
- A layout's patterns together can have at most 200 sizes (#625).
- A line break in a name can no longer add lines of its own to a DXF file (#625).
- A piece's grainline can run between points of a repeat that nothing else uses yet. Choosing one was refused (#625).
- On a large format or material sheet, a long information block no longer prints over the pieces: the space above them grows to hold it (#625).

## 0.17.0 — 2027-01-01

- Part of a piece's outline can be redrawn without making the piece again. Draw the new edges between two corners of the outline, select them with the piece and choose **Tools → Edge → Replace in Outline**, in both Design apps. The piece keeps its allowances, notches, grainline, markings, cut, material and seams. **Replace Other Way Round** replaces the other side of the outline. The API has `replace_in_outline` (#575).
- A new example pattern, the **Bodice and sleeve block**: the bodice block with a straight sleeve whose cap is drafted from the armhole. It has a drape with the sleeves on the arms. The example size table and person have arm measurements (#578).
- A new tutorial, **A sleeve block**, drafts that sleeve step by step from the bodice block (#578).
- That tutorial has a guided tour, in **Help → Tours…**, desktop and web. A tour can now start from a pattern: this one opens the bodice block with the example size table (#578).
- A new example pattern, the **T-shirt**: a close, short-sleeved T-shirt for a stretch knit, with its neckband drafted from the neckline and how far the knit stretches. It has a drape on the body (#578).
- A new example pattern, the **Trouser block**: a straight-leg front and back with a dart each, and an inside leg on the back drafted to the front's length. It has a drape on the body. The example size table and person have leg measurements (#578).
- A new tutorial, **A trouser block**, drafts it step by step: crotch curves, inside legs that match in length, darts and seams (#578).
- That tutorial has a guided tour, in **Help → Tours…**, desktop and web (#578).
- In the desktop Measurements app, drag the splitter between the table and the side panel to make either wider, as in the other apps (#585).
- In the desktop apps' Preferences, the settings for AI assistants have a page of their own, **General → AI Assistants**, beside Cloud Storage and Backup. The Claude tab's **Preferences…** opens it (#588).
- The desktop Publish and Drape apps have an **Assistance** menu, as the Design app does, with **Ask Claude** and **Assistant Settings…**, which opens **General → AI Assistants** in Preferences. In the Design app it replaces **Anthropic API Key…** (#587).
- The desktop apps' **Cloud** and **Examples** tabs can be hidden, with **Show the Cloud tab** and **Show the Examples tab** in **Preferences → General**. Both are shown to start with, and the choice is for all the apps. The Cloud tab stays while you are signed in to a host, or have a file from its cloud storage open (#586).
- A seam over several edges of a piece no longer tangles the drape when the edges were picked in another order, or after **Flip**. Patterns already saved are right too. A seam between an edge and its own mirror image, such as a centre back, is made the right way round, and the **Problems** tab lists one that is not (#593).
- Formulas can choose between values: `@hip > 100 ? 3 : 2` gives 3 when the hip is more than 100, and 2 when it is not. Compare with `<`, `>`, `<=`, `>=`, `==` and `!=`, and join comparisons with `&&` and `||`. **Convert Pattern Units** converts the lengths compared (#599).
- A pattern with a name that is also a formula function, such as a point called `round`, opens instead of being refused. The name is changed, here to `round2`, and you are told. Formulas keep working, and the file changes only when you save it. Measurement keys can now be function names (#599).
- New formula functions: `atan`, `sign`, `sum`, `avg`, `floor`, `ceil`, `mod`, `exp`, `ln` and `log10`, and the constant `PI`. `round` takes a step, so `round(@waist / 4, 0.5)` is to the nearest half (#599).
- Formulas can measure between two points with no edge between them: `distance(A, B)` is how far it is from A to B, and `direction(A, B)` is which way, in degrees (#599).
- In the Publish apps, output changes Claude makes follow the same rules as the **Output** tab. Margins that leave nothing to print on are refused: a layout saved with them could not be opened again. Choosing a material takes its size, and pages left out of the print are forgotten when the paper changes (#598).
- Seamly2D patterns (`.sm2d`, and older Valentina `.val`) can be imported in the desktop Design app, with **File → Import Seamly2D Pattern…**, and on the command line, where `opensloper-cli import skirt.sm2d` makes `skirt.sloper`. The pattern still follows the measurements. It takes the drawing, the variables, and the pieces with their seam allowances, notches, grainlines, internal paths, cut counts and materials, with the measurement file beside the pattern. The app asks for that file when it is somewhere else. The user guide has a page on it, **Importing Seamly2D patterns**. It lists everything it left out or renamed. The API has `import_pattern` (#607).
- Importing a Seamly2D measurement file writes the user's own names in Latin letters, so `@Сб` becomes `Sb`. Before, every letter of another alphabet became an underscore (#607).
- In the desktop apps' **Cloud** tab, **Try again** shows that it is looking each time, and the tab asks the host again when Preferences closes. Preferences says when a host you are signed in to does not offer cloud storage, rather than that it could not be checked (#612).
- An SVG stamp has to be in UTF-8, as nearly all drawings are. One in UTF-16 is refused, and the message says to save it again (#618).
- The first save of a pattern from a tour, an example or an import asks before it uses a measurement file of the same name that is already in the folder with other values. You can use that file, or save the pattern's own under a new name. Before, that file was used without a word. In the API, `save` has `measurements` to say which (#618).
- A Seamly2D measurement file larger than 4 MB is refused, as one of ours is (#618).
- **Help → Tours…** opens much faster, above all in the web Design app. A tour is played through to check it when you start it, no longer each time the list opens (#623).

## 0.16.0 — 2026-12-28

- In the web Design app, **Open**, **Save** and **Save as…** in the toolbar are always for this computer. A new **Files** tab, first in the side panel, has the examples and, on a site with cloud storage, the cloud's own Open, Save, Save as… and Manage file…, with its folders. The title says when the pattern open is in the cloud. Ctrl+S saves a pattern to where it was opened from or last saved to. A pattern from the cloud saved on this computer offers a copy of its measurement file too (#504).
- The web Publish app has the **Files** tab too, with the example layout, and its **Open**, **Save** and **Save as…** in the toolbar are always for this computer. Ctrl+S saves a layout to where it was opened from or last saved to, and one started for a pattern in the cloud beside that pattern. A layout from the cloud saved on this computer offers **Save copies…**, which puts its patterns and measurement files beside it (#504).
- The web Measurements app's side panel has tabs, as the other apps' do: **Body**, with the body figure and Add From the Catalogue, and **Files**, with the examples and, on a site with cloud storage, the files kept there. Its **Open**, **Save** and **Save as…** in the toolbar are always for this computer, and Ctrl+S saves a measurement file to where it was opened from or last saved to (#504).
- The web drape viewer has the tabs **Pieces** and **Files**, and its **Open…** is always for this computer. On a phone the pieces list shows each piece's name again, and the view buttons fit the screen (#504).
- In the web Publish app, a new layout started for a pattern whose measurement file is in another folder has its pieces placed on the pages, where they were left in the tray (#508).
- The desktop design app has an **Examples** tab in the side panel, with the user guide's example patterns. One opens as a new pattern with its measurements: Save asks where to keep it, and puts the measurement file beside it. The app starts on this tab the first time, and turns to Properties once there is a pattern to work on (#504).
- The desktop measurements app's side panel has tabs: **Examples**, with example measurement files, and **Body**, with the body figure and Add From the Catalogue. It folds down to its icons, as in the other apps (#504).
- In the design app, **Edit in Measurements App…** on a pattern from a tour that was never saved asks to save it first, where the measurements app opened with no file (#504).
- The desktop publish and drape apps have an **Examples** tab too, with the example layout and the example drapes. Opening one asks for a folder, copies it there with its pattern and measurement file, and opens the copy. Files already in the folder are kept, and you are told which differ from the example's. Each app starts on this tab the first time, and turns to Patterns once a file is open (#504).
- When a file open in a web app was moved, renamed or deleted in cloud storage meanwhile, saving it puts it back under its old name and says so. Only when its folder is gone too is it not saved, with **Save as…** to keep your work (#501).
- When a save is not done, the web Design, Publish and Measurements apps say so in a dialog, not only in the status bar, with **Save as…** and, for a file changed in cloud storage, **Open that version**. When cloud storage cannot be reached, the message says that, where it was a bare error (#502).
- Large patterns open much faster, in every app and with `opensloper-cli`: one of 20,000 objects takes about 1 second to read, where it took from 6 to 12. Adding, renaming and pasting objects in them is quicker too (#476).
- **Edit → Preferences → General → Cloud Storage** in the desktop apps can sign in to a site that keeps your files, on its own page in your browser. You sign in once for all the apps, and they never see your password. The key is kept in your system's own store. If the browser cannot get back to the app, the site can show a code to type instead (#520).
- The desktop design app opens and saves patterns in cloud storage. The **Cloud** tab, first in the side panel, has **Connect…** to set up a site and sign in. Then its title says who is signed in, and it has the file you have open, with Save, Save as… and, where the host has pages for your files, Manage file…, above your folders, with Open. Ctrl+S saves a pattern to where it was opened from or last saved to, and the title says when that is the cloud. Its measurement file goes with it: saving asks to put a copy in the pattern's folder, and edits in the Measurements tab are saved to the cloud. The toolbar and the File menu stay this computer's. When a save is not done, a dialog says why and what you can do (#521).
- The desktop measurements app opens and saves measurement files in cloud storage in the same way. When a file was changed elsewhere since you opened it, **Merge** takes that change in with yours, asking only about a measurement changed in both. Edit in Measurements App… in the design app works for a pattern in cloud storage (#521).
- The desktop publish app opens and saves layouts in cloud storage in the same way, and starts a layout for a pattern there. The patterns and measurement files a layout uses go with it: saving asks to put copies in its folder, and saving a cloud layout on this computer asks to put copies beside it. Publish… in the design app works for a pattern in cloud storage (#521).
- The desktop drape app opens and saves drapes in cloud storage in the same way, and starts a drape for a pattern there. The patterns and measurement files it uses, the body's too, go with it. What Blender makes stays on this computer and is not kept when the app closes: save the drape on this computer to keep it. **Save fit view…** in the Cloud tab saves how the garment fits beside the drape, for the web drape viewer, and closing a drape asks when that is not done. Drape… in the design app works for a pattern in cloud storage (#521).
- In the desktop publish and drape apps, saving a layout or a drape in another folder keeps its patterns and measurement files. They were looked for in the new folder and not found (#521).
- **File → Open Recent** in the desktop apps lists files in cloud storage too, with the site's name for its storage (#521).
- For a pattern, layout or drape in cloud storage, the desktop apps choose its measurement file, the patterns to add and the pattern to import variables from in cloud storage too, with **On this computer...** for a file of your own (#521).
- The desktop measurements app no longer loses a value you are still typing when you press Ctrl+S (#521).
- Files written by other programs with letters as `\u` codes, as Python writes them, are read correctly. Two such letters side by side, as é and 中, or one before an emoji, could lose the second (#521).
- The desktop apps keep earlier versions of your files. When you save over a pattern, measurement file, layout or drape on this computer, the version it replaces is kept in a backup folder, 5 for each file. **Edit → Preferences → General → Backup** turns this off, or changes the number (0 to 10) or the folder. To use an earlier version, copy it beside the original and open it there (#531).
- The desktop apps back up work you have not saved, every 5 minutes while there are changes and just before each save to cloud storage. If the app or the computer stops, it offers the work when you next start it, to open or discard. The backup is made on this computer, so it works offline too, and your own file is changed only when you save. **Edit → Preferences → General → Backup** turns it off (#531).
- A layout or drape that cannot be read no longer empties the one you have open in the desktop apps (#531).
- The desktop apps' Claude tabs use Claude Opus 5.6, where they used Opus 5.5. Anthropic keeps what is sent to it for 30 days, and may refuse an account set to keep no data (#503).
- In a long conversation in the Claude tab, Claude keeps every picture of the draft it has looked at, and its own reasoning, where it kept the last three pictures. A conversation too long to go on says so and points to **New Conversation** (#503).
- Changing **Let AI assistants read the measurements** starts a new conversation in the Claude tab at your next question, so values Claude has already read are not sent again (#503).
- When Claude reaches a limit before it has finished, in the length of an answer or the number of steps, the desktop apps' Claude tabs offer **Continue**, which has it carry on from there. What it had written and changed so far stays (#503).
- The web Design app has a **Claude** tab, last in the side panel, on a site that offers Claude: ask it to draft or change the pattern, or why something is wrong. No Anthropic API key is needed; the site limits how much you can use, and the tab shows how much is left. Each change is one step you can undo. Claude cannot save files or change measurements there, and **Let Claude read the measurements** keeps the measurement values back (#503).
- The web Publish app has a **Claude** tab too, on a site that offers Claude: ask it to arrange the layout, or why something is wrong. Each change is one step you can undo. Claude cannot save, export or print (#503).
- The desktop apps' Claude tabs can go through a site you are signed in to that offers Claude, with no Anthropic API key of your own. **Claude uses**, above the question box when you have both and in **Edit → Preferences → General**, chooses between the site and your own key, and never changes by itself. Through a site, the tab shows how much of your share is left, or why it cannot be used. Your key only ever goes to Anthropic. **Assistance → Ask Claude** opens the tab without a key too, and the tab says how to set Claude up (#503).
- When a site is down for a moment, as when it restarts, the desktop apps say that it cannot answer for now, where they said it does not offer cloud storage (#503).
- Assistants ask before they read a file outside the pattern's folder, and before they replace any file but the open pattern and its measurements (#503).
- The macOS download's OpenSSL is built for macOS 11, the earliest macOS the download is for. It was built for macOS 26, so signing in to a site, cloud storage and Claude might not have worked on an older Mac (#571).

## 0.15.0 — 2026-12-21

- The Preferences window lists General, Design, Publish and Drape in a tree on its left, with their groups under them, and shows the one chosen on its right, in place of tabs. Its new **Apply** button saves the changes and shows them in the apps without closing the window; Cancel then drops only what changed since (#480).
- In the web Design app, saving a pattern to cloud storage offers to save a copy of its measurement file in the same folder, so the pattern opens again with its measurements instead of as a single point, and the folder can be moved or copied with nothing left behind. Save as into another folder takes the measurement file along. If the folder already has a different file of that name, you choose that one or a copy under the next free name. Declined, the pattern is not saved there. When a pattern in cloud storage lacks its measurement file, **Find it…** chooses one there or on the computer and copies it beside the pattern (#456, #464).
- In the web Publish app, saving a layout to cloud storage offers to save copies of its patterns and measurement files in the same folder, so the layout opens again with them, and the folder can be moved or copied with nothing left behind. Save as into another folder takes them along. If the folder already has a different file of a name, you choose that one or a copy under the next free name. Declined, the layout is not saved there. When a layout in cloud storage lacks a file, **Find them…** chooses one there or on the computer and copies it beside the layout (#456, #464).
- The web apps say cloud storage where they said library.
- On a site with cloud storage, a link to a web app with `?open=` and a file's path in cloud storage opens that file, so the site's own pages can link to your files. Signed out, the app offers to sign in and then opens it (#465).
- On a site with cloud storage and pages of its own for your files, the web apps link to those pages: **Manage files…** in the cloud storage dialog, at the folder shown, and **Manage file…** in each app's toolbar, at the file open, for its earlier versions, moving and deleting (#466).
- On Linux, a number field in the drape and publish apps that was turned off and on again, such as Round the body when a zone is chosen, could keep the grey text of a field turned off (#439).
- On a site with cloud storage, the web drape viewer opens fit views kept there, from **Open…** or a link with `?open=`, and cloud storage can keep a garment's drape files and fit views beside its patterns (#467).
- When a file open in a web app was moved, renamed, deleted or changed in cloud storage meanwhile, saving it says so and offers **Save as…** to keep your work, and, for a file changed there, **Open that version** (#466).
- In the design app's Lines tab, Show All and Hide All share one width, as do Save As… and Delete under Presets, each pair from the left with the standard gap, and both groups keep the standard spacing (#174).
- In the design app's Variables, Measurements, Materials, Features, Garment and Claude tabs, the buttons of a row share one width, at least that of OK and Cancel, from the left with the standard gap. In the Claude tab, New Conversation stands apart on the right (#174).
- The buttons of the Tours, Materials, Delete, Output and Machine Profiles and Drape in Blender windows share one width in each group, at least that of OK and Cancel, with the standard gap; About's OK and Materials' Close and Choose… take that width too. The Delete window's buttons stay a button high beside long text (#174).
- In the measurements app, the measurement buttons and the size buttons each share one width, and the size buttons go onto a second line when the window is too narrow for both. Add to the file and Add or go to it take the width of OK and Cancel, and the import and export reports' Close sits on the right (#174).
- In the publish and drape apps, the side panel's buttons sit in rows from the left, each group one width, as many to a line as fit. The side panel starts as wide as the design app's (#174).
- On a site that keeps your settings in your account, the web Design, Publish and Measurements apps start with them when you are signed in: the unit for new patterns and measurement tables, the grid spacing, the line styles, the printer calibration and the Garment tab's shading. They are changed on the site's own page (#485).

## 0.14.0 — 2026-12-17

- On Linux and macOS, an app that found a file left by a window that had crashed could close one of its own files or connections by mistake, so Publish… could miss the publish window already open, and a window could stop hearing from the other apps. Now it closes only its own failed connection (#401).
- The web Measurements app works on a phone: the page fits the screen, the toolbar shows only icons, and the side panel starts hidden and shows under the table, with a button at its foot to hide it again. On any screen a button at the end of the bar over the table hides or shows the side panel, which narrows on a tablet to keep beside the table (#385).

### Experimental: draping in Blender (#202)

These are experimental: the drape file, the Blender scene and result files, and the fit's numbers may still change, and the fit is not yet checked against real garments.

- The drape app's File menu has **Drape Again from Result**: after a small change, each piece starts in Blender where the last drape left it, as `opensloper-cli drape --from-result` does. When it cannot, because pieces or seams have changed or the result is from an earlier export, it asks whether to drape from the placements instead (#202).
- `opensloper-cli drape DRAPE --from-result` drapes again from the last result: after a small change, each piece starts where the last drape left it, with any fabric it has gained carrying on from its edge, and the seams are sewn for 10 frames instead of 40. When pieces or seams have been added or removed, or there is no result, it says why and starts from the placements. `--sewing-frames` sets the frames sewn before gravity comes on. The Blender scene file's `wrapped` is now `curved`, and it has `sewingFrames` and `draftHash` (#202).
- A piece in a drape can be **strengthened**, for interfacing or a stiff collar: in Blender its fabric's stretch, shear and bending stiffness are multiplied by its factor, from 1 to 10. Set it in the drape app's Properties tab, in the Cloth group; the drape server's `set_placement` takes `strengthen` (#202).
- A piece in a drape can be **Frozen**: in Blender it keeps the shape it is placed in, flat or curved round the body. When every piece of a pattern is frozen, the pattern is a solid object for another to drape over, and takes no time to simulate. Tick it in the drape app's Properties tab, in the Cloth group; the drape server's `set_placement` takes `frozen` (#202).
- A drape can put one garment over another: each piece in a zone has a **Layer**, 0 next to the body, and each layer out places it a **layer gap** (5 mm by default) further off the body, so a jacket starts outside its shirt. Set the layer in the drape app's Properties tab, in its new Cloth group, and the layer gap on the Patterns tab; the drape server's `set_placement` takes `layer` and `set_gap` takes `layerGap` (#202).
- A drape can place a piece in a zone of the body instead of at a position: `torso_front`, `torso_back`, `torso_left`, `torso_right`, and each arm's and leg's front and back. A `level` formula says where (`#waist - 50`, `#knee`, `@height_waist`), with `around`, `clearance`, `spin` and `wrap`. The piece then follows the body when the measurements or size change. With `wrap`, the drape for Blender curves the piece round the body there, keeping its lengths; past half way round it goes on flat, so a wide piece does not overlap itself. Blender starts it curved but takes the flat piece as its shape at rest, so it does not try to stay curved. A piece on a fold is centred on the zone. Guess Placements wraps the pieces round the body in the torso zones: the front, told by its deeper neckline, on the centre front, its grain hanging straight, and each pattern's pieces at the height where they fit the body's girth best. The drape app's Properties tab sets the zone and its settings, starting at the zone's level nearest the piece; the app shows the piece curved round the body and lists the problems with one; the drape server's `set_placement` takes the zone. Dragging, turning or aligning it places it freely again (#202).
- The **web drape viewer**, at opensloper.com/drape/, shows how a draped garment fits, with no Blender and nothing to install. It opens a fit view: the drape app's new File → **Export Fit View…**, or `opensloper-cli drape DRAPE --fit-view=FILE`, writes one from the last result. A fit view holds the draped pieces, their stretch and ease and the Fit tab's summary, and the body unless `--without-body` or the export's question leaves it out; it holds no pattern, formulas or measurements, so a fit can be shared without the pattern. The viewer draws the pieces and the body in 3D, turned, moved and zoomed as in the drape app, coloured by stretch, ease or material with a legend. Clicking a piece in its list shows it as drafted in the same colours. It has the skirt block's drape as an example, and works offline once loaded. The Automation API's `validate` takes a file's `text` too (#451).
- **View → Fit Map** in the design app colours the pieces by how they fitted when the pattern's own drape was last draped in Blender: Stretch (white as drafted, red where it stretches, blue where it bunches) or Ease (red on the body, through yellow, to green with room to spare), with a legend. A piece cut twice shows the copy stretched more, and a piece on a fold shows the half drafted. It updates when the pattern, the drape or the result is saved (#202).
- The drape app has a **Fit** tab: after Drape in Blender… it shows how each piece fitted, its stretch and its ease off the body, each with the seam or edge it is near. Click a piece there to select it. It reads a drape from the command line too, and says when the drape or its patterns have changed since. Claude in the drape app can read it, and the drape server's `fit_summary` gives it as `opensloper-cli drape --fit --json` does, which now gives each piece's `index` too (#202).
- A drape in Blender now shows its fit: the cloth keeps colour attributes `Stretch` (white as drafted, red where it stretches, blue where it bunches) and `Ease` (red on the body, through yellow, to green with room to spare), and the values themselves as `stretch`, `stretch_along`, `stretch_across` and `ease`. In Blender, choose Solid shading and Color: Attribute to see them (#202).
- `opensloper-cli drape DRAPE --fit` prints how a draped garment fits, from the result Blender wrote: for each piece, its stretch over 95% of it and at most, and its least ease off the body, each with the seam or edge it is near. Alone it reads the last export's result without exporting again; with `--run` it prints once Blender has finished; `--json` prints it for scripts. A result from before a change to the patterns, measurements or drape is refused, with a message to drape again (#202).
- Draping in Blender also writes `NAME.result.json`: every point of the draped garment at the last frame, for the coming fit maps. The Blender scene file has a `hash` of the export, which the result carries, so a result is only used with the meshes it came from (#202).
- Drape meshes follow tight curves, such as a small sleeve cap or a neckline: the outline gets extra points where a step would cut across the curve by more than 0.5 mm, without making the rest of the mesh finer. On a seam, both sides get the extra points at the same shares of their length, so every point is sewn (#202).

## 0.13.0 — 2026-12-12

- The snap ring works with the Line and Curve tools too: hold the button still where a line's point lines up with several points to choose the one it is measured from. While drawing, the line's start is offered first, as *the start* until it is made. These tools now make their point when the button is let go. Desktop and web (#372).
- With the Point tool, a point dragged and let go level with, or straight above or below, another point is placed from that point, across and down, instead of becoming a free point. Where the drop lines up with several points, the nearest wins (#365).
- An offset point's **From** in Properties is now a box of points: choose another to place the point from it, without dragging. It stays where it is and keeps its offset mode (#365).
- A tour's Point tool click can name the point the new point is measured from (`base`), as chosen in the snap ring. The bodice block tutorial and tour now measure the front's points from O, S and Q with the ring, as Length and angle, instead of dragging each new point onto them; its example files match. A step whose point is measured from the wrong one says *P should be measured from O, not E* (#373).
- The snap ring: with the Point tool, hold the button still on a spot that lines up with several points, or a drop onto several, to choose the point the new or dropped point is placed from. The Point tool now makes its point when the button is let go. Desktop and web (#365).
- Guided tours for the straight skirt block and the bodice block tutorials, in Help → Tours…, desktop and web. A tour can now start its pattern with a measurement set, which the desktop's first save writes beside the pattern, or takes from the file already there (#362).
- The skirt block and bodice block tutorials and their examples measure each point from the one a click actually lines up with first, the nearer point; the bodice's front points are tied to O by dragging (#362).
- The file formats have limits: each text has a most characters, each list a most items, and each file a most size, given on the File formats page and in the schemas. The apps refuse to open a file over them, refuse an edit that would go over them with the reason, and stop their edit boxes at them; imported Seamly2D and Valentina measurements are shortened to fit, with a note in the report (#349).
- `opensloper-cli validate FILE [--json]` checks that one pattern, measurement, layout or drape file is well formed and within the limits, without its measurements or evaluating it (#349).
- Each step of a guided tour has Read more, which opens the tutorial at that part, and some steps offer other pages of the user guide beside it, such as Rounded corners or Seams (#337).
- The tote bag and card wallet tutorials show pictures of the app at some steps, with the tour's bubble pointing at the tool or box to use, made from the web app by `opensloper-make.sh docs --pictures` (#337).
- The web apps can open and save files in a library on a storage server the site hosting them offers, with the computer's own files a click away; without one they work as before (#331).
- The web Design app's Measurements tab says when saving the set's file was refused, instead of that it was saved (#331).
- In the web Design app, the ghost of a Rotate, Mirror or Move Copy being placed follows a pointer that moves on straight after the first click, instead of staying where it was clicked until the next move (#333).
- The opensloper.com site (`site/`) has moved to its own repository. The web apps in `web/` stay here and can be hosted by any web server (see Hosting in `documents/design/web-version.md`).

## 0.12.0 — 2026-12-08

### Added

- Guided tours in the Design app, desktop and web: Help → Tours… starts the
  tote bag or card wallet tour. A Tour panel above the canvas says what to
  do at each step and whether it is done, and a small marker points at the
  tool, tab, field or object to use. Show me does the step for you, at the
  speed you choose. The dialog remembers how far you got, with Continue and
  Start from step…. A new user is offered the tote bag tour on the empty
  canvas, and the site's home page links to it (#292).
- Right-clicking an object in the Design app, desktop and web, offers the commands that fit
  what is selected, with Select Here and Connected submenus to pick the
  objects under the pointer or those linked to the one clicked (#283).
- Dragging a copy made by Rotate, Mirror or Move Copy changes its transform,
  with the same ghost and snapping as placing it, in the desktop and web
  Design apps (#287).

### Fixed

- Drape no longer crashes on Windows when pairing the pieces of a seam (#299).
- On Windows, PDFs with an embedded font have their text again: it was
  empty, so it would not print or copy (#302).
- On Windows, layouts and drapes store the paths of their patterns and
  measurement files with `/`, as on other systems; files already saved with
  `\` still open (#308).
- On Windows, an unsaved pattern keeps its measurement file's path as given,
  rather than with `\` turned into `/` (#302).
- On Windows, stopping the Claude tab's answer ends it at once, rather than
  after a minute (#302).
- The Main material's ID 0, as `list_materials` gives it before Main is
  changed, now names it in the API's material methods, which refused it.
- A line's second click lines up with its first even before that is a
  point, so a line begun in open space can end level with its start (#292).
- A click where a construction line and an outline drawn over it meet goes on
  the outline, as tutorials name it (#292).

## 0.11.1 — 2026-12-04

### Fixed

- The Windows CLI includes relocation data so it can start under Windows
  sandbox policies that require image relocation (#278).
- The Automation API uses UTF-8 for requests and replies even when the
  Windows console uses a different code page (#280).
- The apps start listening for each other only once their window is up, as a
  possible fix for crashes at start on some Linux systems (#266).

## 0.11.0 — 2026-12-03

### Added

- The web Design app's toolbar has a Tools box with the desktop's Split Edge,
  Arc, Round Corner, Change to Line, Change to Curve, Offset, Merge Points,
  Break Point, Repeat Points, Markings and Go to Source commands (#222).
- The web Design app draws pieces in their material's colour, as the desktop
  does, and has Piece Fills, Annotations and Problem Marks buttons (#222).
- The web Design app has Lock and Unlock in its Tools box, and Select Next and
  Select Previous buttons (#222).
- The web Design app has a Pieces box to hide, isolate and stack pieces, as
  the desktop's View menu (#222).
- The web Design app has the Zoom tool, and Zoom In, Zoom Out and True Size
  buttons and keys (#222).
- In the web Design app, clicking again where lines lie on each other selects
  the next of them, and Alt+click the next of everything there (#222).
- Every web app has a Help… box at the end of its toolbar: User Guide opens
  the app's part of the guide, and About shows the version and licence, as
  the desktop's Help menu (#222).
- The web Design app has New, which asks for the new pattern's unit, and
  Convert Pattern Units… and Suggest Seams… in its Tools box, as the desktop's
  (#222).
- The web Design app's Publish… button opens the pattern as it stands, unsaved
  edits too, in the Publish app. Its Measurements… box opens a set, starts a
  new one the pattern uses at once, or edits it in the Measurements app
  (#222).
- The web Design app's Properties tab has Draw as, Pieces and Change to rows,
  shown where they apply (#253).
- The web Design app's tools and commands are one list down the left, going on
  in a second column when the window is short (#254).

- Dragging with Ctrl held (Cmd on a Mac) moves a point, note or curve handle
  that formulas place: each formula is kept, with a number added at its end,
  in both Design apps (#220).
- Dragging a selected line, or one of several selected objects, moves the
  whole selection, keeping its shape, in both Design apps (#219).
- In the web Design app the arrow keys move the selection 1 mm, or 10 mm with
  Shift. In both apps they move selected lines too (#219, #222).
- Deleting an object that others use asks what to do, in both Design apps:
  delete them too, or detach them, which keeps them where they are. The API's
  `delete` takes the same choice as `inUse` and lists what it deleted and
  detached (#216).
- A line's, curve's or curve path's end can go to another point: drag the
  square just inside it, or choose the point in the Properties tab's Start and
  End rows, in both Design apps, or use the API's `reconnect_edge` (#217).
- Curves can be given more points and lose them, in both Design apps: a
  double-click on a selected curve adds one, keeping its shape, and Insert Node
  and Remove Node run it through a selected point or take one out. The API has
  `insert_node` and `remove_node`. Detach keeps a curve path when a point
  between its ends is deleted (#218).
- A curve path can turn sharply at a point between its ends: a corner, whose
  handles turn apart. Tick its Corner box in the Properties tab, or use Tools →
  Edge → Corner Node and Smooth Node, in both Design apps. Formulas read its
  angle in as `node2.angleIn`; the API has `set_corner_node`, and `add_edge`
  takes `angleIn` (#218).
- The web Design app has buttons beside its tools for the commands the desktop
  has on its toolbar down the left, from Arc to Move Copy (#222).
- A double-click on a selected line splits it in two there, adding a point
  along it, in both Design apps (#249).
- Rotate, Mirror and Move Copy are placed on the canvas with a ghost of the
  copies following the pointer, in both Design apps; the web app has them in
  its Tools box. Rotate snaps so a copied point lands on the line to another
  point, as when closing a dart, and Move from one point onto another keeps
  formulas that follow both (#49).

### Changed

- Move Copy no longer puts the copies beside the sources at once: click the
  point to move from, then where it goes, or the same point again to put them
  beside (#49).
- A transform's undo step is named after its command, as Rotate Copy (#49).

### Fixed

- Formulas can read a curve path's nodes, as `Armhole.node2.angle`,
  `node2.lengthIn` and `node2.lengthOut`, as the guide says (#245).
- A rotated, mirrored or moved copy of a point with a buttonhole no longer
  fails: it has the buttonhole's angle and offset, and its slot turns with the
  copy (#75).
- Changing the type of a point with a buttonhole keeps the buttonhole's angle
  and offset (#216).
- The arrow keys no longer move a point twice when the point it is offset from
  is selected too (#219).
- A click on the web Design app's canvas takes the keys from the list or tab
  clicked before, so Delete and the arrows act on the canvas (#219).
- A point along an edge dragged to the edge's end no longer rounds past it and
  becomes invalid (#238).
- Ctrl+Plus zooms in the web Publish app on keyboards that type + with Shift.
- A Seamly2D or Valentina measurement file with a document type is refused,
  as those apps never write one (#90).
- A web app's service worker no longer fails on a malformed address; the
  request goes to the network (#90).

## 0.10.0

### Added

- The Measurements app runs in the browser too, as a beta at
  opensloper.com/measurements/, linked from the home page (#84). It opens a
  measurement set or size table on the same engine as the desktop app, with
  the desktop's table, size buttons, Name and Notes, Show in, body figure,
  catalogue, Check Against Pattern and keys. It imports and exports
  Seamly2D and Valentina files. Chrome and Edge save sets back to their
  files. Work not yet saved is kept in the browser, and once loaded the app
  can be installed and works offline.
- Web Publish can open a packed circle skirt layout from its Examples menu
  (#179).
- Web Measurements can open the user guide's measurement files from its
  Examples menu: one person, the size table and the skirt and bodice
  tutorials' sets (#210).
- Publish can create, rename and edit named output and machine profiles from
  the Edit menu (#57).
- Web Design shows a faint red halo around objects listed in Problems
  (#162).
- Web Design draws the dependency arrows: blue to what the hovered or
  selected object reads, and with Dependents on, purple to what reads it
  (#161).
- A point along an edge or between points has a *Measure by* row, to switch
  between a length and a ratio, and a point along an edge a *Measured from*
  choice of the edge's ends. It stays where it is; its formula becomes a plain
  number, which Undo brings back. `convert_point` takes `mode` and `end`
  (#158, #159).
- The user guide has a Development page: getting the code, building, testing,
  and links to the Pascal source documentation (#47).

### Changed

- Desktop Design dims outline strokes while the Lines panel shows a subset
  of the other line roles (#176).

### Fixed

- The homepage's Open Publish buttons match the Open Design buttons (#178).
- The Test Sizes slider in Design is disabled when there are no measurements
  to scale, in the desktop and web apps (#175).
- Shortcut hints in web Design show Ctrl or Cmd for the current platform
  (#160).
- Native builds preserve decimal round trips and report out-of-range draft
  coordinates on Apple silicon (#193).

## 0.9.0

### Added

- The Publish app runs in the browser too, as a beta at
  opensloper.com/publish/, linked from the home page (#85). It opens a
  layout with its patterns and measurement files, or patterns to start one,
  on the same engine as the desktop app. Pieces and notes are dragged,
  turned, flipped, placed from the tray and packed, and pages left out. Its
  side panel has the desktop's tabs but Claude's: Patterns, Pieces,
  Materials, Information Block, Notes, Output and Problems, with the
  desktop's keys. It prints through the browser and exports PDF, SVG and
  DXF-AAMA; Machine DXF stays on the desktop. Chrome and Edge save layouts
  back to their files and find a layout's files in a chosen folder. Work not
  yet saved is kept in the browser, and once loaded the app can be
  installed and works offline.
- An offset point's Properties have an *Offset by* row, to switch it between
  a length and angle and across and down. It stays where it is; its formulas
  become plain numbers, which Undo brings back. `convert_point` in the
  Automation API takes the same choice as `mode` (#146).

### Changed

- The design canvas's dependency arrows are solid and wider, with larger
  heads, so an arrow along an outline, such as from an offset point to the
  point it starts from, shows over the line. A piece's direction chevrons
  grow to match, on the desktop and the web (#145).
- Importing an SVG stamp never reads a document type's external files or
  expands its entities. A plain document type, as Illustrator writes, is
  ignored; one with an internal subset, or one that cannot be read, is
  refused with a message saying to save the drawing again without it (#90).

### Fixed

- A new, empty publish window no longer lists "Nothing is placed" as a
  problem; printing and exporting an empty layout are still refused (#152).
- In the web Design app, a drag or click right after an undo no longer fails
  with "There is no object or variable with ID …" when the undo took away a
  selected object (#133).

## 0.8.0

### Added

- The Properties tab shows what a point is placed from, after its name, for
  reading only: an offset point's base, the edge a point lies along and the
  end it is measured from, and so on (#116).
- A free or offset point can be placed from another point by dragging it
  with the Point tool: dropped on a point it is offset across and down from
  that point, and dropped in open space it becomes free, staying where it is
  (#115).
- Round Corner can fit an arc between a line and a curve or between two
  curves that share an endpoint (#54).
- Design Preferences can override the canvas colour, line pattern and width
  for each role, with a reset to restore that role's defaults (#56).
- A point's type can be changed in place, when it was placed the wrong
  way: select it, then what it is to be placed from, and choose the type
  in Tools → Points → Change To, or the *Change point to…* box in the web
  version. It becomes a free point, an offset, a point along an edge or
  between points, an intersection, a circle and edge, two circles or a
  projection, keeping its name, marker and everything that uses it. It
  stays where it is, or moves at most 10 mm onto its new edge or crossing,
  and the status bar says how far; formulas it had become plain numbers,
  which the formula suggestions can turn back into formulas.
  `convert_point` does the same in the Automation API (#81).
- The web editor imports SVG stamps at their original size. A stamp can
  hang from a selected point, edge or piece, or sit in the middle of the
  view. The drawing is saved in the pattern (#89).
- The web version's side panel has a Garment tab, as the desktop's: the
  pieces as sewn, darts closed and folds opened, shaded, of one material
  or all. Zoom with the wheel, drag to pan, double-click to fit, or follow
  the canvas; point at a piece to see it on the canvas, click it to select
  it there, and a selected piece or seam is marked. Export… downloads the
  view as SVG or as a PNG of the width you choose (#92).
- The web version's side panel has a Problems tab at the foot of its
  column, as on the desktop, with the number of problems on its icon.
  Choosing a problem selects what it is about on the canvas, or opens the
  Variables or Measurements tab at its row; pointing at one highlights it,
  and a double-click zooms to it (#93).
- The user guide explains formula suggestions, the wand beside a length,
  angle or ratio in the Properties tab (#80).
- Two tutorials that are not garments (#94). A tote bag: a lined bag sized
  by its variables, with boxed corners, a patch pocket and straps, a moved
  copy for the lining, rounded corners, placement lines and materials. A
  leather card wallet: one folded piece with no seam allowance, a thumb
  notch shaped by a curve's handles, and stitch holes made with a repeat.
  The wallet's pattern is among the examples, and in the web version's
  Examples list.
- A formula function, `bisect(a, b)`, gives the direction halfway between
  two directions, the shorter way round, so a point on a corner's bisector
  is `bisect(Chest_line.angle, Side_line.angle + 180)` rather than a long
  `atan2` formula. Two opposite directions are an error.

### Changed

- The Line and Curve tools draft a whole outline on their own (#114). After
  the first click, a click in open space makes a point across and down from
  the point before, not a free point, so the outline moves with its first
  point and each length can become a formula.
- The tote bag and card wallet tutorials draw their outlines with the Line
  tool alone, then set each point's length, and the tote bag ties its
  pocket to the body by dragging a point with the Point tool (#122). The
  finished patterns are the same; some points take other letters.
- The skirt and bodice block tutorials are simpler. Points take the names
  the app gives them, A, B, C and so on, in the order the steps make them,
  so you no longer name each one; most lines and curves keep their
  automatic names too. The variables come from Import… on the finished
  pattern, and a few lengths are taken from the formula suggestions rather
  than typed. The example patterns and the Features tutorials follow the
  new names (#80).
- The tote bag example is drafted in the order of its new tutorial, so its
  points have the app's names and its lining's copies end in `_t1` (#94).

### Fixed

- The web Design app starts with its side panel folded on narrow screens.
  The side panel button shows or hides it and remembers the selected tab (#91).
- Cancelling or leaving the web Seam tool clears pending edge picks (#97).
- An interrupted touch drag in the web editor rolls back without moving
  the object on the next click (#96).
- A failed file write in the web editor keeps the pattern dirty and preserves
  its recovery copy (#95).
- The web engine reports a worker call failure to the request that caused
  it. If the worker stops, pending requests report the failure instead of
  leaving controls waiting indefinitely.
- `opensloper-cli export-draft --upto` stopping before a transform, or at
  it, no longer fails on the transform's copies: they are left out or kept
  with it (#94).

## 0.7.0

### Added

- Import Variables: the Variables tab's Import… button, or File → Import
  Variables…, adds the variables of another pattern file in one undo step,
  so values set up once, such as your usual eases, need not be typed again.
  A variable the pattern already has is kept, never overwritten, with a
  warning when the file's formula differs: delete it and import again to
  take the file's. Both patterns must be in the same unit.
  `import_variables` does the same in the Automation API, from a path or
  the file's contents (#79).
- The skirt and bodice block tutorials can import their variables from the
  example pattern instead of typing them in (#79).
- While a field's formula suggestions are open, with Contextual labels the
  canvas also labels the points and edges the suggestions in view name,
  such as `Side_seam` in `Side_seam.angle`; scrolling the list changes
  them. None still shows no labels (#82).
- In the Automation API, `open` takes a pattern file's contents as `text`
  in place of a path, `save` can give the contents back as `text` instead
  of writing a file, `use_measurements` takes a measurement file's
  contents, and the document's details give `measurementsFile`, the
  measurement file's name as the pattern records it.
- A first preview of the web version of the design app (#78), built from
  the source with `opensloper-make.sh web`; it is not hosted yet. The
  pattern engine runs in the browser as WebAssembly, and files stay on
  your computer. It draws and edits patterns with the desktop's tools,
  side panel tabs (Properties, Objects, Variables, Measurements,
  Materials and Features), formula completion and suggestions, undo and
  redo; opens and saves files in place where the browser allows, keeps
  unsaved work in the browser, works offline as an installable app, opens
  the user guide's examples, exports the draft as SVG and prints tiled
  PDFs.

## 0.6.0

### Added

- A dart in the Features tab: choose an edge of a piece, and a point to run
  to if you like, and Apply adds the dart's points and legs in place of the
  edge between them, a seam closing it, notches, a hole near the point and
  the centre line as a fold, in one undo step. Its seam allowance has a
  cap, the shape of the dart pressed to one side, so it sews into the seam;
  a dart drawn by hand can have one too, under Cap on in the piece's
  properties. `feature_dart` and `set_dart_cap` do the same in the
  Automation API (#72).
- A hem in the Features tab: select the edges to hem, on one piece or
  several, choose single, double, narrow or blind, and Apply gives them the
  hem's allowance, topstitching inside the piece and a notch where it turns
  up, in one undo step. The depth is `#hem_depth`, which every hem shares.
  The hem's allowance ends mirror the edges beside it, so a flared hem lies
  flat turned up; any edge can have mirrored ends under Mirrored ends in the
  piece's properties. `feature_hem` and `set_allowance_end` do the same in
  the Automation API (#73).
- A tutorial, Adding a hem, hems the skirt block's front and back from the
  Features tab in one step (#73).
- A facing in the Features tab: select a neckline, an armhole or an
  opening, on one piece or several, and Apply adds the facing's inner edge
  at its width, the facing piece cut as the piece is, a seam joining it to
  the piece, the piece's notches along it and a seam between facings where
  their pieces are seamed, such as at the shoulder, in one undo step. The
  facing can be drawn over the piece or beside it, with an interfacing if
  you like. The width is `#facing_width`, which every facing shares.
  `feature_facing` does the same in the Automation API (#74).
- An offset edge's ends can be limited by edges: each is cut back to where
  it crosses its edge, or carried on straight to it (#74).
- A tutorial, Adding a facing, faces the bodice block's front and back
  necklines from the Features tab in one step (#74).
- Buttons in the Features tab: select a front opening's edge, and the other
  front's too if they are separate pieces, and Apply adds the first and
  last buttons' points, a repeat of buttonholes and one of buttons between
  them, and an extension past the edge if you like, the edge staying as a
  placement line, in one undo step. The size, thickness and count are
  `#button_size`, `#button_thickness` and `#button_count`, so changing the
  count moves and adds buttons and holes. `feature_buttons` does the same
  in the Automation API (#75).
- A buttonhole point marker: a slot its size long with bar tacks, at an
  angle and moved along it by an offset, cut as a slit by machines
  (#75).
- A tutorial, Adding buttons, opens the bodice block's front and buttons
  it from the Features tab, with a facing behind the buttons (#75).
- A facing can go behind a button extension: its inner edge leaves out a
  short step the width swallows, and runs on past a short edge within the
  width, which the facing takes whole, to the edge it meets (#75).
- A tutorial, Adding a dart, puts a second dart in the skirt block's back
  from the Features tab and caps every dart (#72).

- A tutorial, Adding a zip, puts a zip in the skirt block's centre back
  from the Features tab (#76).

## 0.5.0

### Added

- Privacy for the Claude tab and any AI assistant connected to the design
  window: they are never given a folder or the measurement file's name, so
  nothing sent puts a name to the measurements, and **Let AI assistants read
  the measurements** in Edit → Preferences → Design keeps the measurement
  values back. The Claude tab says what is sent before the first question,
  and the user guide's Asking Claude and Scripting pages have a Privacy
  section (#60).

- A Problems tab at the foot of the side panel, in the design and publish
  apps, lists every problem in full with the count on its icon. Clicking
  one selects the object, piece or note it is about; in the design app
  pointing at one lights its object and double-clicking zooms to it.
  Clicking the status bar's problems count opens the tab (#61).

- Formula suggestions for a free point's x or y now offer another point's
  coordinate (`B.x`) and the point halfway between two points
  (`(B.x + C.x)/2`), the ends of an edge first.
- While the suggestion list is open, a point can be dragged along a field
  that holds a formula: the drag puts a plain number in its place, in the
  same undo step, so moving the point finds a better formula.
- An Icons page in the user guide's reference lists every command each app
  shows an icon for, with its menu, keys and what it does (#46).
- The Drawing page shows how to bisect a corner with an offset point.
- Piece and size fields in note text (#50): a note that prints with a piece
  can show `{piece.name}`, `{piece.cut}` ("cut 2 on fold") and
  `{piece.material}`, and any note or sheet note the size chosen from a size
  table, `{size}`, so a note can be a piece label of your own.
- Once a pattern has a piece, an outline edge that no piece uses is listed
  as a problem, since it does not print (#51).
- Problems are drawn on the canvas (#51): every object with a problem has a
  faint red halo, and pointing at it says what is wrong. View → Problems turns
  the halos off and on.
- Dependency arrows (#52): pointing at or selecting a point or edge draws
  faint arrows to the points and edges it is built from, and, with View →
  Dependents on, to those built from it.
- A note on the canvas follows its text as it is typed, values worked out,
  and double-clicking a note goes to its text, opening the side panel if it
  was hidden (#53).
- The Garment tab draws fold lines, such as pleats, as lines on the pieces
  (#55).
- A Features tab in the design app's side panel adds sewing details in one
  step. Its first is a zip along a piece's edge, centred, invisible, lapped
  or fly front: Apply adds the stop point, splits the edge there, widens the
  opening's allowance, notches the stop and adds the style's topstitching,
  with a fly shield piece for a fly front, as ordinary objects that one Undo
  takes off. Its length is the `#zip_length` variable, so zips can share it.
  Scripts and assistants add one with the API's `feature_zip` (#63).
- Developer documentation of the code, made by PasDoc from the comments in
  the sources with `./opensloper-make.sh devdocs`; it is built locally and
  not yet published (#47).
- Pack pieces nests the pieces by their shapes rather than the rectangles
  round them, so a small piece can go in the curve or notch of a larger one,
  at least 10 mm apart; the circle skirt example tiles on 20 A4 pages rather
  than 23. Material needed still packs rectangles (#58).
- A Claude tab in the publish and drape apps. In publish, Claude places,
  turns, flips and packs pieces, sets what the layout prints on and adds
  notes and the information block; in drape, it places, turns, flips and
  aligns pieces round the body and guesses placements. It can look at the
  sheet or the body as a picture, each change is one step to undo, and it
  cannot save, export, print or run Blender. The tab says what is sent to
  Anthropic before the first question (#64).
- The drape app, `opensloper-drape`, places the pieces of one or more
  patterns round a figure built from the measurements, and drapes them in
  Blender's cloth simulation (File → Drape in Blender…, or
  `opensloper-cli drape --run`). Open it from the design app with File →
  Drape… (Ctrl+D). An edge can be attached to the body, so a skirt's
  waist holds it up, and with no body an attached edge holds a bag up where
  it is placed; the figure's arms can be left out, so a full skirt does not
  catch on them. Every example pattern has seams and a drape file to start
  from (#11).
- Materials have a **Fabric**, cotton, silk, jersey, wool, denim, canvas or
  leather, which sets how their pieces drape in Blender: their weight and
  how stiff they are. It is in the Materials window and the API's
  `add_material` and `set_material`; a material without one drapes as
  cotton. The tote bag example is canvas, lined with cotton (#11).

### Changed

- The Anthropic API key and **Let AI assistants read the measurements** are
  on the General tab of Edit → Preferences rather than Design, since every
  app's Claude tab uses them. Assistance → Anthropic API Key… in the design
  app opens that tab (#64).

- Move Copy starts with the copies just right of the originals, rather than
  hidden on top of them, and after any transform the canvas brings the
  originals and copies into view (#49).
- The publish app's side panel is in the order it is used: Patterns,
  Pieces, Materials, Info and Notes, then Output just above Problems.
- The side panels of the design and publish apps have a column of tab icons
  down their left instead of a header for each tab, so the open tab has the
  panel's full height, under a title with its icon and name. The Problems
  icon stays at the foot with the count on it, and clicking the open tab's
  icon folds the panel down to its icons (#62). The Icons page lists each
  tab's icon under Side panel tabs.

## 0.4.0

### Added

- Formula suggestions (#26): a wand beside a field holding a plain number
  or a formula lists formulas that give about the same value, such as
  `@waist/4` for an offset of 175 mm, built from measurements, variables and
  other edges' lengths and angles, closest and simplest first. Hovering one
  shows where it would put the point; choosing one writes it into the field.
  While the list is open on a plain number, dragging the point or nudging it
  with the arrow keys changes only that field, along a guide line, and the
  list follows the value.
- With a size table, each suggestion also shows its values at the smallest
  and largest sizes and, in its tooltip, at every size, and hovering it
  outlines the pieces at those two sizes, so a formula that matches only by
  chance stands out (#26).
- The Python client has `OpenSloper.create_pattern_file`, which writes a new,
  empty pattern file to open, in a chosen unit and with a measurement file,
  so a script no longer writes the file's JSON itself (#44).

- Ctrl+Tab and Ctrl+Shift+Tab, also Edit → Select Next and Select
  Previous, step through the objects the Objects tab lists, keeping the
  cursor in the field being edited, so formulas can be looked through
  without the mouse (#39).

### Changed

- A unit is refused where no unit belongs (#33): `45mm` as an angle, or
  `@waist / 4 + 1in` as a share along an edge, now says why instead of being
  taken. Lengths that cancel out, such as `Hem.length / 10cm`, are still fine,
  and patterns already saved open as before.
- Pattern, measurement and layout files are versioned (#42): the apps read a
  file of any older version, bringing it up to date as it loads, and save it
  at the current version. A file claiming a version below 1 is refused with
  the reason. All three formats are still at version 1.
- The user guide has moved to <https://docs.opensloper.com>; Help → User
  Guide, the Python client and the file schemas link there (#43).


## 0.3.0

### Added

- Installers: a `.deb` for Debian and Ubuntu, a `.dmg` for macOS and a
  `setup.exe` for Windows, each registering the pattern, measurement and
  layout files with their apps (#17). The `.tar.gz` and Windows `.zip` stay
  for running from a folder; the macOS `.zip` is replaced by the `.dmg`.
- Every download has the user guide to read offline, and Help → User Guide in
  each app opens it, or the website when the guide is not there (#17).
- A change of preferences reaches the apps already open, without a restart
  (#29).
- A portable install: with a `portable.ini` beside the programs (beside
  `OpenSloper.app` on macOS), settings, recent files and cache are kept in a
  `user` folder beside them and documents in `documents`, and recent files
  there are still found when the drive gets another letter (#30).

- The Claude assistant works on Windows and macOS: their downloads bring
  OpenSSL 3 and Mozilla's root certificates (#31). On Linux it finds the
  system's OpenSSL 3 without the development files, and the `.deb` depends on
  it.
- `opensloper-cli check-connection` says whether the assistant can reach the
  API: that OpenSSL loads, the server's certificate is trusted and it answers
  (#31). The release jobs run it from each download.

### Changed

- The Automation API's `export` refuses to replace a file already there, and
  `set_measurement` asks before it writes the measurement file.
- The Claude assistant checks the server's certificate before sending the API
  key.
- The assistant's conversation ends when another pattern is opened.
- The assistant keeps only its last three draft images in the conversation.
- A tiled print is capped at 10,000 pages; past that the layout has a problem.
- A draft PNG is capped in height, and an empty area is refused.
- Pieces that packing cannot fit are set below the packed ones.
- `opensloper-cli materials` warns about each pattern it could not read and
  exits 2.
- `opensloper-cli layout` refuses a pattern file that is not there.
- Patterns, layouts, measurements and settings are written atomically.
- The measurement and layout undo keep the latest 500 steps.
- File → Save As starts in the pattern's own folder.
- Files ending `.SLOPER` or `.SLAYOUT` are known whatever their case.
- The evaluation graph is built in linear time, and formula references are
  looked up rather than compared with every object.
- An edge is measured once for a repeat, and once when finding coincident
  edges.
- A layout's pieces are placed once when listing its problems, and a garment
  piece is fingerprinted without flattening its edges again.
- The list panels rebuild once a drag ends, and the publish Materials tab
  only when the patterns change.
- Unit conversion tries a number's plain fit once.
- Messages name an input of the wrong kind rather than give its ID.
- The test square's printed size is translatable.
- The design window's actions and toolbars are built with the code the other
  apps share.
- The MCP server and the assistant share their tool result code.
- One array type and one vector normalising function serve all the geometry.
- The design form's `ui_state` answer is named `UIStateJSON`, so it no longer
  hides the form's own `WindowState`.

- The design app's Claude commands are in a new Assistance menu: Ask Claude,
  Anthropic API Key…, Allow Assistants to Connect and Disconnect Assistant.
  Any MCP client can connect, so the window, its consent prompt and its undo
  steps say "assistant" for them; the Claude tab keeps Claude's name, and its
  question box and buttons are off until an API key is set (#37).

### Fixed

- An API edit left open by a method that fails is cancelled.
- A malformed API request without an id gets no reply.
- An API call's repeat point gets its ID inside the call's change.
- An API input given by an ID that does not exist is refused.
- `set_material` names the parameter in its number errors, and `add_point`
  lists every point type.
- An assistant question stopped before any answer is taken back.
- An assistant stream cut off before its end is treated as failed.
- A key changed in Preferences is used on the assistant's next question.
- Stop ends the assistant's request at once.
- The assistant says why its key file could not be saved or removed.
- A reset connection to the Claude API no longer ends the design app.
- JSON nested too deep to parse safely is refused.
- Numbers past a double's range are refused in files, formulas and imported
  measurements.
- IDs from files are kept within 32 bits.
- A transform's sources are read as IDs, not any number.
- A fragment's odd selection or needs is refused instead of raising.
- How deep an imported Seamly formula is worked out is limited.
- A pasted ID from another pattern that the copy does not hold is refused.
- A node is made invalid when a number too large raises as it computes.
- A repeat's count is checked before it is rounded.
- A curve is offset all along when a handle has zero length.
- Two close crossings of large circles are told from a touch.
- Every perpendicular foot on a curve is found, not only the nearest point.
- A curve's crossings are found however close, and where it only touches.
- A repeat is collected once when a piece uses several of its points.
- A point keeps its marker when its operation is changed.
- A point given twice is arranged once.
- A marking a piece's formula also reads cannot be deleted.
- A transform whose copy a piece only marks can be deleted.
- A round corner given the same edge twice is refused.
- A mirror's second axis point is checked when it is made.
- A mirror's axis line cannot be turned into a curve.
- A projector sheet draws in white again after a profile-coloured line.
- The sheet and its pages are sized for the notes printed with pieces.
- Each material and measurement set is listed once, matched whole.
- Nothing is placed for a tray item whose piece has gone.
- New pieces wrap at the roll or material width.
- A fold piece keeps its half when opening it out encloses nothing.
- A repeat is deleted when one of its points is selected.
- Align says why it did nothing when a locked point would move.
- Hidden and dimmed pieces are left out of click choices.
- A pending pick and tool state are dropped when another pattern opens.
- The Garment tab keeps its material and view through undo.
- The formula caret is right with letters beyond ASCII.
- A piece's colour choice starts on its own material's colour.
- `--upto` draws up to a repeat when it names one of its points.
- A layout's `-m` path is stored relative to the layout.
- A pending measurement conflict is dropped when another file is opened.
- Only text names are read from the catalogue's name lists.
- The measurement text that was loaded is remembered, not read a second time.
- The Lines panel no longer outlives the document when the design
  window closes.
- A publish drag no longer loses the piece it moves.
- A header or cell edit is finished before switching measurement files.
- The title fields keep their order when one is ticked or cleared.
- A plain bracket before a link no longer garbles the Python client's
  docstrings.

### Removed

- The hidden Align tab of the design app. Points are lined up and spaced out
  by their formulas and by Tools → Points → Repeat Points; the Automation
  API's `arrange` stays (#36).

## 0.2.0

### Added

- The Garment tab in the side panel shows the pieces as sewn (#4): darts made
  seams are closed, pieces cut on the fold are opened, and each piece is shaded
  as if round a body, arranged as on the canvas. Hovering a piece shows it on
  the canvas and a click selects it there; a selected seam is marked on both
  its sides. It exports SVG and PNG, the Automation API's `render` draws it
  with `garment`, and Preferences set its light.
- Objects can be locked (#16) with Edit → Lock and Unlock, or Locked in the
  Properties tab. A locked object is drawn greyed and cannot be moved, edited
  or deleted, but it can still be selected and used, and its formulas still
  run. The lock is saved with the pattern and is one undo step; the
  Automation API has `set_locked`.
- Overlapping pieces can be hidden, isolated and stacked (#10), from the View
  menu. Hide Piece takes a piece off the canvas with what only it uses; Isolate
  Piece dims everything the piece does not use and puts it out of reach; Bring
  to Front and Send to Back change the drawing order. They are saved with the
  pattern, outside undo, and the Garment tab and Export Draft follow them;
  every piece still prints.
- Notes and sheet notes have a font, bold and italic (#7). The canvas draws
  the font, SVG names it, and PDF embeds it from its TrueType file, cut down to
  the letters used. A font that cannot be embedded prints in the default font,
  with a warning.
- Materials have a size and the material needed is worked out (#19). A
  material can have a width (a roll) or a width and length (a sheet), and can
  allow quarter turns when it has no grain. A piece too big to cut from its
  material is a problem in the design app, `check`, the CLI and the API, each
  piece measured along its grainline. The publish app works out how much of
  each material the layout's patterns take, a roll cut folded in half
  lengthwise and a sheet single layer, and shows it on a new Materials tab, in
  the information block's Material needed line and the `{materialneeded}`
  field; `opensloper-cli materials` prints it. Choosing a material for a
  material sheet takes that material's size. The Automation API's
  `set_material` takes `width`, `length` and `allowTurns`.

### Changed

- The development scripts are one, `opensloper-make.sh`, with the commands
  `test`, `build`, `check`, `format`, `docs`, `package` and `release` in place
  of `run-tests.sh`, `build.sh`, `check-standards.sh`, `format.sh`,
  `build-docs.sh`, `package.sh` and `release-notes.sh` (#22).
- File → Publish… in the design app brings the publish window already showing
  the pattern's layout to the front, rather than opening another each time
  (#18). Only when none shows it is a new one started.
- Menu and toolbar commands are greyed out while they cannot be used (#24),
  in all three apps. A new, empty file has nothing to save, export, print or
  publish; Save waits for a change; and the commands that work on a
  selection, a measurement row or a size column wait for one. Cut, Copy and
  Paste stay on, as they also work in text fields.
- The publish app's Notes tab is two (#14): Information Block, the title
  block renamed, whose Show box turns it on, and Notes. The pages show the
  information block where it prints, with the cover drawn left of the tiles.
  Sheet notes have a frame round them on screen, so they are easy to find,
  and clicking one opens its details on the Notes tab.

### Fixed

- Angles worked out from points (`AngleBetween`, `NormalizeAngle`) were only
  good to about seven figures, as Free Pascal's `FMod` took its
  single-precision form.
- PDF prints text outside Latin-1, such as Greek or Cyrillic, in sheet notes,
  piece labels and notes, in the bundled Noto Sans; it used to print `?`.
- The publish app's Print dialog sizes itself to its contents once shown; with
  a larger font its note was cut off at the bottom.
- The Preferences dialog sizes itself to its contents once shown, within the
  screen, and each tab scrolls when the screen is too small (#12); with a
  larger font the bottom of the Design tab was cut off.
- The publish preview drew sheet notes a quarter larger than they print, and
  their lines further apart.

## 0.1.0

The first release, for trying out: features and file formats may still change.

### Added

- **opensloper-measurements**: one person's measurements or a size table, from
  a catalogue of measurements with body figures.
- **opensloper-design**: points, lines, curves, circles and rectangles placed by
  formulas, in mm, cm or inches; pieces with seam allowances, seams, notches,
  markings, grainlines and materials; transforms, notes and callouts; full undo.
- **opensloper-publish**: pieces laid out on tiled pages, a large sheet, a
  projector or a material width, printed at true size or exported as PDF, SVG
  or DXF.
- **opensloper-cli**: checks and exports patterns and layouts, and serves the
  Automation API, also as an MCP server, so scripts and Claude can draft.
- Ask Claude about the open pattern from the design window's side panel.
- A Zoom tool (Z) in the design window and Zoom Area in the publish window:
  drag a box to zoom to it (#3).
- Zoom In and Zoom Out in the publish window, and Ctrl++ for Zoom In in both;
  Ctrl+= still works (#3).
- Scroll bars on the publish preview (#6).
- Downloads for Linux (x86_64), macOS (Apple silicon) and Windows (x86_64).
