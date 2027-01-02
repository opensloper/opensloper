{
  OpenSloper - parametric sewing pattern drafting
  Copyright (C) 2026 The OpenSloper authors

  This program is free software: you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation, either version 3 of the License, or
  (at your option) any later version.

  This program is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
  GNU General Public License for more details.

  You should have received a copy of the GNU General Public License
  along with this program.  If not, see <https://www.gnu.org/licenses/>.
}

// The text the web apps show (issue #156), which the engine gives them by
// name (editor_strings). The linker leaves out a resourcestring no code
// reads, so WebText reads each one the web names: a string added to
// strings.ts is added here too, and web/tests/strings.test.ts names any
// that is missing.
unit Sloper.API.WebText;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

resourcestring
  rsOpenHint = 'Open a pattern, with its measurement file if you have it';
  rsOpenFileHint = 'Open a pattern on this computer, with its measurement file if you have it';
  rsMeasurements = 'Measurements…';
  rsMeasurementsHint = 'Choose the measurement file for the pattern';
  rsMeasurementsBoxHint = 'Open, start or edit the pattern''s measurement set';
  rsNewSetHint = 'Start an empty measurement set for the pattern, filled in the Measurements tab';
  rsEditSetHint = 'Open the measurement set in the Measurements app, in a new tab, checked against this pattern';
  rsNoSetToEdit = 'The pattern has no measurement set to edit: open or start one first';
  rsSaveSetEditsFirst = 'Save or revert the measurement edits in bold first';
  rsSetSavedElsewhere = '%s was saved in the Measurements app. Drop the measurement edits in bold here and use it?';
  rsSetReloaded = 'Measurements from %s, as the Measurements app saved it';
  rsSaveHint = 'Download the pattern file';
  rsSaveToFileHint = 'Save the pattern on this computer';
  rsSaveAs = 'Save as…';
  rsSaveAsHint = 'Save the pattern to another file on this computer';
  rsSaved = 'Saved %s';
  rsImportStamp = 'Import SVG Stamp…';
  rsStampAdded = 'Added the stamp %s';
  rsStampWarnings = 'The stamp was added, drawn differently from the file:'#10#10'%s';
  rsExportDraft = 'Export SVG';
  rsExportDraftHint = 'Download the draft as SVG, as the canvas shows it';
  rsExportedDraft = 'Downloaded %s';
  rsPrintHint = 'Print the pieces at full size, tiled on pages';
  rsPrintAbout =
    'Every piece is laid out and tiled on pages at full size, with a cover showing a test square and ' +
    'how the pages join, as the publish app prints a new layout. Print the PDF at 100% (actual size), ' +
    'and check the test square.';
  rsPrintOpen = 'Open to print';
  rsPrintOpenHint = 'Open the PDF in the browser, to print from there';
  rsPrintDownload = 'Download PDF';
  rsPrintDownloadHint = 'Download the PDF to print later or take to a print shop';
  rsPrintClose = 'Close';
  rsPrintMaking = 'Making the PDF…';
  rsPrintOpened = 'The PDF opened in a new tab: print it at 100% (actual size)';
  rsPrintDownloaded = 'Downloaded %s: print it at 100%% (actual size)';
  rsPrintBlocked = 'The browser would not open a tab, so %s was downloaded instead';
  rsWriteRefused = 'OpenSloper was not allowed to write %s';
  // Saving over a file that changed since it was opened
  rsFileChanged = '%s has changed since it was opened. Open it again, or save your edits as a different file.';
  // The cloud storage dialog, for a storage server the host offers
  rsCloudOpenTitle = 'Open from %s';
  rsCloudSaveTitle = 'Save to %s';
  rsCloudSignInAbout = 'Sign in to open and save files in %s, then try again.';
  rsCloudSignIn = 'Sign in';
  rsCloudUnreachable = '%s cannot be reached. Try again, or use a file on this computer.';
  rsCloudSignedOut = '%s was not saved: you are no longer signed in to cloud storage. Sign in, then save again.';
  rsCloudNotReached = '%s was not saved: cloud storage cannot be reached. Save again when it can be, or use Save as… ' +
    'in the toolbar to keep your work on this computer.';
  rsCloudMissing = '%s is no longer in cloud storage';
  rsCloudThisComputer = 'On this computer…';
  rsCloudThisComputerHint = 'Use a file on this computer instead';
  rsCloudManageHint = 'Open the cloud storage pages in a new tab, for folders, moving, deleting and earlier versions';
  rsManageFileHint = 'Open this file''s page in cloud storage in a new tab, for its earlier versions, moving and ' +
    'deleting';
  // A cloud storage file a link to the app names (?open=)
  rsOpenAddressMissing = '%s was not opened: it is not in cloud storage';
  rsOpenAddressNoCloud = '%s was not opened: this site has no cloud storage';
  rsOpenAddressSignedOut = 'Sign in to cloud storage to open %s';
  rsOpenAddressUnreachable = '%s was not opened: cloud storage cannot be reached';
  // A pattern's measurement file, which cloud storage keeps in the pattern's folder
  rsCloudSetNotBeside = '%s is not in the pattern''s folder, so the pattern cannot be saved to cloud storage ' +
    'with it until it is';
  rsCloudFindSet =
    'The pattern uses the measurement file %s, which is not in cloud storage: find it there or on this computer';
  rsCloudSetSignedOut = '%s was not read: you are no longer signed in to cloud storage. Sign in, then try again.';
  rsCloudSetUnreachable = '%s was not read: cloud storage cannot be reached';
  // A layout's patterns and measurement files, which cloud storage keeps in the layout's folder
  rsCloudSourceNotBeside = '%s is not in the layout''s folder, so the layout cannot be saved to cloud storage with ' +
    'it until it is';
  rsCloudFindSources = 'The layout needs %s, which cloud storage does not have: find them there or on this computer';
  // The kinds of file the pickers offer
  rsPatternFiles = 'OpenSloper pattern';
  rsMeasurementFiles = 'OpenSloper measurements';
  rsLayoutFileType = 'OpenSloper layout';
  // When the measurement file is not among those the browser lets the page read
  rsFindMeasurements =
    'The pattern uses the measurement file %s: find it in the folder that holds them, or choose it with ' +
    'Measurements…';
  rsFindMeasurementsButton = 'Find it…';
  // A new version of the app, which the service worker has ready
  rsUpdate = 'Update';
  rsUpdateHint = 'A new version of OpenSloper is ready: reload into it. Work not saved is kept and offered again.';
  // Work in progress a closed tab left
  rsWorkLeftOver = 'Unsaved work on %s from %s was kept';
  rsWorkOpen = 'Open it';
  rsWorkDiscard = 'Discard';
  rsWorkOpened = 'Opened the unsaved work on %s; save it to keep it';
  rsDiscardChanges = 'The pattern has changes not saved. Drop them?';
  rsCut = 'Cut';
  rsCutHint = 'Cut the selected points and edges (%s)';
  rsCopyHint = 'Copy the selected points and edges (%s)';
  rsPasteHint = 'Paste copies of what was copied (%s)';
  rsNothingToPaste = 'Nothing to paste: copy points and edges first';
  rsDeleteHint = 'Delete the selected objects (Delete)';
  rsAddSeams = 'Add Seams';
  rsNewPatternMade = 'New pattern in %s';
  rsPublishHint = 'Lay out and print the pattern in the Publish app, in a new tab';
  rsTabBlocked = 'The browser blocked the new tab: allow pop-ups for this site and try again';
  rsUndoStep = 'Undo %s';
  rsRedoStep = 'Redo %s';
  rsFit = 'Fit';
  rsTrueSizeHint = 'Show the pattern at its real size, by the browser''s idea of the screen';
  rsDependentsHint = 'Show arrows to objects that read the selection or hovered object';
  rsProblemHalos = 'Problem Marks';
  rsProblemHalosHint = 'Mark the objects with problems on the canvas';
  rsRulersHint = 'Show or hide the rulers (%s)';
  rsDrawAs = 'Draw as';
  rsChangeTo = 'Change to';
  rsLabelsHint = 'Which objects are labelled';
  rsSelectNextHint = 'Select the next object the Objects tab lists (%s)';
  rsSelectPreviousHint = 'Select the object before (%s)';
  rsPiecesBox = 'Pieces…';
  rsPiecesBoxHint = 'Hide, isolate or stack the selected pieces';
  rsPiecesBoxIsolated = '%s isolated';
  rsToolsBox = 'Tools…';
  rsToolsBoxHint = 'What can be done with the selected objects';
  rsChangePointTo = 'Change point to…';
  rsChangePointHint =
    'Change the first selected point to another type, placed from the other selected objects in the ' +
    'order you selected them';
  rsLabelsContextual = 'Labels: contextual';
  rsLabelsAll = 'Labels: all (hold %s)';
  rsLabelsNone = 'Labels: none';
  rsOpened = 'Opened %s: %d objects';
  rsNeedsMeasurements = 'The pattern uses the measurement file %s: choose it with Measurements…';
  rsMeasurementsUsed = 'Measurements from %s';
  rsNotAPattern = '%s is not a pattern file (.sloper)';
  // The Files tab: cloud storage, where the host offers it, and the examples.
  // The host's name for its storage is filled in.
  rsSavedInCloud = 'Saved %s in %s, where %s now saves it';
  rsSavedOnComputer = 'Saved %s on this computer, where %s now saves it';
  // A pattern saved on this computer whose measurement file is in cloud storage
  rsCloudSetLeft = 'Its measurement file %s is still in %s';
  rsSaveSetCopy = 'Save a copy…';
  rsMeasurementsSaveCloudHint = 'Save the edits to %s in %s';
  rsExampleMissing = 'The example %s could not be fetched';
  // The side panel's tabs
  rsShowSidePanel = 'Show side panel';
  rsHideSidePanel = 'Hide side panel';
  rsTabProblemsCount = 'Problems (%d)';
  rsGarmentExportHint = 'Download the Garment view as SVG or PNG';
  rsGarmentExportTitle = 'Export the Garment view';
  rsGarmentExportSVG = 'SVG, at true size';
  rsGarmentExportPNG = 'PNG image';
  rsGarmentPNGWidth = 'Width in pixels';
  rsGarmentExportButton = 'Export';
  rsGarmentExported = 'Downloaded %s';
  rsGarmentPNGFailed = 'The browser could not draw the picture as PNG';
  rsMaterialCutList = 'Cut list';
  rsMaterialEdit = 'Edit…';
  rsMaterialsWidth = 'Width';
  rsMaterialsLength = 'Length';
  rsMaterialsTurns = 'Allow quarter turns (no grain)';
  rsMaterialsFabric = 'Fabric';
  rsFeaturesApply = 'Apply';
  rsObjectsFilter = 'Which objects';
  rsVariablesAdd = 'Add';
  rsMeasurementsSetTitle = 'Measurement set';
  rsMeasurementsAdd = 'Add';
  rsMeasurementsSaveHint = 'Make the edits in bold to the measurement set and save its file';
  rsMeasurementsRevert = 'Revert';
  rsMeasurementsEdited = '%s *';
  // A new set's file, when the pattern has no name to give it
  rsMeasurementsNewFile = 'measurements';
  rsMeasurementsTestTitle = 'Test sizes';
  rsMeasurementsTest = 'Test size: %s';
  rsMeasurementsTestOn = '%s%%, editing paused';
  rsMeasurementsTestReset = 'Reset';
  rsSuggestNone = 'No formulas within %s; the nearest:';
  rsSuggestSizeRange = '%s–%s: %s';
  rsDiscardMeasurementEdits = 'The measurement edits in bold are not saved. Drop them?';
  rsPublishOpenHint = 'Open a layout with its patterns and measurement files, or patterns to start a layout';
  rsPublishOpenFileHint = 'Open a layout on this computer with its patterns and measurement files, or patterns ' +
    'to start a layout';
  rsLayoutFiles = 'OpenSloper layouts and patterns';
  rsNotALayout = '%s is not a layout (.slayout) or pattern file (.sloper)';
  rsLayoutOpened = 'Opened %s';
  rsLayoutStarted = 'Started a layout for %s';
  rsLayoutNeedsFiles = 'The layout needs %s: open them with the layout or pattern';
  rsFitPagesHint = 'Show every page';
  rsZoomInHint = 'Zoom in on the middle';
  rsZoomOutHint = 'Zoom out from the middle';
  rsLayoutSaveHint = 'Download the layout file';
  rsLayoutSaveToFileHint = 'Save the layout on this computer';
  rsLayoutSaveAsHint = 'Save the layout to another file on this computer';
  // A layout saved on this computer whose patterns and measurement files are in
  // cloud storage: its name and theirs
  rsCloudSourcesLeft = 'Still in %s: %s';
  rsSaveSourceCopies = 'Save copies…';
  rsSourceCopiesSaved = 'Saved copies of %s';
  rsSourceCopiesReplace = 'The layout''s folder already has a different %s. Replace with the copies from %s?';
  rsSourceCopiesKept = 'No copies were saved, as the layout''s folder has a different %s';
  rsSourceCopiesElsewhere = 'No copies were saved: the folder chosen does not hold %s';
  // When files the layout names are not among those the browser lets the page read
  rsLayoutFindFiles = 'The layout needs %s: find them in the folder that holds them, or open them with the layout';
  rsLayoutFindFilesButton = 'Find them…';
  rsLayoutDiscardChanges = 'The layout has changes not saved. Drop them?';
  rsExportPdf = 'Export PDF';
  rsExportPdfHint = 'Download the layout as a PDF';
  rsExportSvg = 'Export SVG';
  rsExportSvgHint = 'Download the layout as SVG: true size, pieces where they lie';
  rsExportDxf = 'Export DXF';
  rsExportDxfHint = 'Download the layout as DXF-AAMA, for pattern software';
  rsDownloaded = 'Downloaded %s';
  rsZoomAreaHint = 'Drag a box on the pages to zoom to it';
  // A hint with the command's keys, as the desktop's
  rsWithShortcut = '%s (%s)';
  rsAddPattern = 'Add pattern…';
  rsChooseSet = 'Choose measurements…';
  rsNoSet = 'None';
  rsSourceAdded = '%d new copies in the tray';
  rsNeedHow =
    'Every piece of the patterns is counted with its cut count, whatever is placed on the sheet. Each ' +
    'lies with its grainline along the material. A roll is cut folded in half lengthwise: pieces on a ' +
    'fold go on the fold, and a mirrored pair is cut from both layers at once. A sheet is cut single ' +
    'layer. Pieces are packed by their bounding boxes, 10 mm apart, so this is an estimate on the ' +
    'generous side. Sizes are set in the design app''s Materials window.';
  rsNoteHelp =
    'Fields: {pattern.name} {measurements.name} {size} {date} {page} {pages} {cutlist} {materials} ' +
    '{materialneeded}';
  rsMarksNone = 'None';
  rsFillNone = 'None';
  // The Publish app's Print…, as the desktop's
  rsLayoutPrintHint = 'Print the layout at full size from the browser';
  rsLayoutPrintAbout =
    'It prints at 100%, never scaled to fit: choose 100% or actual size in the print dialog, never fit ' +
    'to page. Measure the test square before you cut anything.';
  rsLayoutPrintPages =
    '%d pages. Page 1 is the cover with the test square: print it first and measure the square, then ' +
    'pages 2 to %d, choosing them in the print dialog.';
  rsLayoutPrintOneSheet = 'The one sheet, for a large format printer, a projector or a cutting machine.';
  rsTurnPieceHint = 'Turn the selected piece a quarter turn';
  rsFlipPieceHint = 'Turn the selected piece over';
  rsUnplacePieceHint = 'Take the selected piece off the pages, back to the tray';
  rsPlaceNewHint = 'Place the pieces waiting in the tray, in rows below the others';
  rsPlacedNew = 'Placed %d copies';
  rsPackPiecesHint = 'Arrange every piece close together, for the fewest pages or the shortest length';
  rsPackedPages = 'Packed %d copies on %d pages';
  rsPacked = 'Packed %d copies';
  rsPackLeftOut = '%s; %d did not fit on the sheet and were set below it';
  rsProblemCount = 'Problems: %d';
  rsProblemCountBlocking = 'Problems: %d, %d stop printing';
  rsDrapeViewTitle = 'OpenSloper Drape Viewer';
  rsDrapeViewSummary = 'How a garment fits, from a fit view the drape app exports.';
  rsDrapeViewOpenHint = 'Open a fit view (.fitview.json), which the drape app exports';
  rsDrapeViewEmpty = 'Open a fit view, or drop one here. The drape app exports one from File, Export Fit View.';
  rsDrapeViewNotAView = '%s is not a fit view (.fitview.json)';
  rsDrapeViewTooLarge = '%s is larger than %d MB, the most a fit view may be';
  rsDrapeViewOpened = 'Opened %s: %d pieces at frame %d';
  rsDrapeViewOpenFailed = 'Could not open %s: %s';
  rsDrapeViewPieceHint = 'Highlight this piece and show it as drafted';
  rsDrapeViewFront = 'Front';
  rsDrapeViewBack = 'Back';
  rsDrapeViewLeft = 'Left Side';
  rsDrapeViewRight = 'Right Side';
  rsDrapeViewTop = 'Top';
  rsDrapeViewThreeQuarter = 'Three-Quarter';
  rsDrapeViewTurnHint = 'Look from this side';
  rsDrapeViewColourBy = 'Colour by';
  rsDrapeViewColourByHint = 'What the pieces'' colours show: their stretch, their ease off the body, or their materials';
  rsDrapeViewStretch = 'Stretch';
  rsDrapeViewEase = 'Ease';
  rsDrapeViewMaterial = 'Material';
  rsDrapeViewBody = 'Body';
  rsDrapeViewBodyHint = 'Show or hide the body';
  rsDrapeViewGestures = 'Drag to turn the view, drag with the middle button to move it, and use the wheel to zoom';
  rsDrapeViewExamplesHint = 'Open a fit view from the user guide';
  rsDrapeViewExampleSkirt = 'Skirt block tutorial';
  rsDrapeViewFlatMap = 'As drafted: %s';
  rsDrapeViewNoWebGL = 'This browser cannot draw in 3D (WebGL is off or missing), so only the pieces list shows';
  rsMeasureOpenHint = 'Open a measurement set or size table (.slm)';
  rsMeasureSaveHint = 'Download the measurement file';
  rsMeasureSaveToFileHint = 'Save the measurement set to its file';
  rsMeasureSaveAsHint = 'Save the measurement set to another file';
  rsMeasureFileChanged = '%s changed on disk. Open it again or save your edits to a different file.';
  rsMeasureSaveRefused = 'Correct or dismiss the refused cell edits before saving.';
  rsMeasureFiles = 'OpenSloper measurements';
  rsMeasureNotASet = '%s is not a measurement file (.slm)';
  rsMeasureOpened = 'Opened %s';
  rsMeasureOpenFailed = 'Could not open %s: %s';
  rsMeasureEmpty = 'Open a measurement file (.slm) to see its measurements';
  rsMeasureAddHint = 'Add a measurement at the end, with its key to type';
  rsMeasureDeleteHint = 'Delete the measurement chosen';
  rsMeasureUpHint = 'Move the measurement chosen up';
  rsMeasureDownHint = 'Move the measurement chosen down';
  rsMeasureDeleteQuestion = 'Delete @%s? Patterns using it will show it as missing.';
  rsMeasureRenamed = 'Renamed to @%s. Patterns using @%s will show it as missing';
  rsMeasureDiscardChanges = 'The measurement set has changes that are not saved. Drop them?';
  rsCatalogueGroup = 'Group';
  rsCatalogueAddHint = 'Add the measurement chosen to the set, with its key and description';
  rsCatalogueRange = 'Typically %s to %s %s';
  rsCatalogueFailed = 'The measurement catalogue could not be read: %s';
  rsCheckingPattern = 'Checking against %s';
  rsMissingNone = '%s has everything it needs here';
  rsMissingSome = '%s needs these, which this file cannot give it:';
  rsMissingKey = '@%s';
  rsMissingSizes = '@%s: no value for size %s';
  rsMissingFixHint = 'Add the measurement chosen, or go to its empty value';
  rsMeasureAddSize = 'Add size…';
  rsMeasureAddSizeHint = 'Add a size at the end of the table';
  rsMeasureRenameSize = 'Rename size…';
  rsMeasureRenameSizeHint = 'Rename the size whose column the chosen cell is in';
  rsMeasureDeleteSizeHint = 'Delete the size whose column the chosen cell is in, with its values';
  rsMeasureSizeLeftHint = 'Move the size whose column the chosen cell is in left';
  rsMeasureSizeRightHint = 'Move the size whose column the chosen cell is in right';
  rsMeasureRenameSizePrompt = 'Rename size %s';
  rsMeasureDeleteSizeQuestion = 'Delete size %s and its values?';
  rsSeamlyImportHint = 'Open a Seamly2D or Valentina measurement file (.smis, .smms, .vit, .vst) as a new set';
  rsSeamlyNotAFile = '%s is not a Seamly2D or Valentina measurement file';
  rsSeamlyImported = 'Imported %s';
  rsSeamlyImportCounts = '%d measurements read: %d translated, %d kept, %d corrected.';
  rsSeamlyExportHint = 'Download the set as a Seamly2D or Valentina measurement file';
  rsSeamlyExportTitle = 'Export';
  rsSeamlyExportAbout = 'Download the set as a file Seamly2D and Valentina open.';
  rsSeamlyExport = 'Export';
  rsSeamlyExportFailed = 'Could not export %s: %s';
  rsSeamlyExported = 'Exported %s';
  // The Pieces… box's hint while pieces are hidden: one, or more
  rsPiecesBoxHiddenOne = '1 piece hidden';
  rsPiecesBoxHiddenMany = '%d pieces hidden';
  // The kinds of file Export… writes
  rsSeamlySmms = 'Seamly2D multi-size (.smms)';
  rsSeamlyVst = 'Valentina multi-size (.vst)';
  rsSeamlySmis = 'Seamly2D individual (.smis)';
  rsSeamlySmisSize = 'Seamly2D individual, size %s (.smis)';
  rsSeamlyVit = 'Valentina individual (.vit)';
  rsSeamlyVitSize = 'Valentina individual, size %s (.vit)';
  // The Help box at the end of each web app's toolbar
  rsHelpBox = 'Help…';
  rsHelpBoxHint = 'The user guide, and the version and licence';
  rsAboutSource = 'Source code on GitHub';
  // The Claude tab, through a host
  rsClaudePrivacyShared = 'What goes to %s, and from there to Anthropic: your questions, the pattern''s names, ' +
    'formulas, values and drawings, and the measurement values. Folders and the measurement file''s name are never sent. To keep the ' +
    'measurement values back, turn off "Let Claude read the measurements" below.';
  rsClaudePrivacyWithheld = 'What goes to %s, and from there to Anthropic: your questions and the pattern''s names, ' +
    'formulas, values and drawings. The measurement values are kept back, but the pattern''s sizes are worked out from them. Folders and ' +
    'the measurement file''s name are never sent.';
  rsClaudePrivacyLayout = 'What goes to %s, and from there to Anthropic: your questions, the layout''s settings and ' +
    'notes, its pieces'' names, places and sizes, and images of the sheet. File names are sent; folders, the ' +
    'measurement files and their values are never sent, though the pieces'' sizes are worked out from them.';
  rsClaudeQuestion = 'Your question';
  rsClaudeReadMeasurements = 'Let Claude read the measurements';
  rsClaudeReadMeasurementsHint = 'Lasts until the page is closed. A change starts a new conversation at your next question.';
  rsClaudeLeft = '%d%% of your share of Claude is left.';
  rsClaudeLeftResets = '%d%% of your share of Claude is left. It starts again %s.';
  rsClaudeResets = 'It starts again %s.';
  rsClaudeOffline = 'Claude needs a connection to the internet. The rest of the app works without one.';
  rsClaudeNoAnswer = '%s cannot be reached.';
  rsClaudeSilent = 'nothing was heard for a while';

// Every resourcestring the web apps show, in the order web/src/ui/strings.ts
// names them; reading them here keeps them in the engine, which the linker
// would otherwise leave out where no other code reads them
function WebText: TStringArray;

implementation

uses
  Sloper.API.LayoutServer, Sloper.Core.IconSet, Sloper.Core.OutputProfiles, Sloper.Core.Shortcuts,
  Sloper.Core.SvgImport, Sloper.Document.MeasurementDocument, Sloper.Editor.Captions, Sloper.Editor.ContextMenu, Sloper.Editor.DeleteChoice,
  Sloper.Editor.Examples,
  Sloper.Editor.MaterialList, Sloper.Editor.ObjectList, Sloper.Editor.PropertyRows, Sloper.Editor.SelectionEdits,
  Sloper.Editor.SuggestionGrade, Sloper.Editor.ToolEdits, Sloper.Output.DraftPNG, Sloper.Output.Layout, Sloper.Output.LayoutDocument;

function WebText: TStringArray;
begin
  Result := [
    Sloper.Editor.Captions.rsUntitled, Sloper.Core.IconSet.rsIconOpen, Sloper.API.WebText.rsOpenHint,
    Sloper.API.WebText.rsOpenFileHint,
    Sloper.API.WebText.rsMeasurements, Sloper.API.WebText.rsMeasurementsHint,
    Sloper.API.WebText.rsMeasurementsBoxHint, Sloper.Core.IconSet.rsIconOpenSet, Sloper.Core.IconSet.rsIconNewSet,
    Sloper.API.WebText.rsNewSetHint, Sloper.Core.IconSet.rsIconEditSet, Sloper.API.WebText.rsEditSetHint,
    Sloper.API.WebText.rsNoSetToEdit, Sloper.API.WebText.rsSaveSetEditsFirst, Sloper.API.WebText.rsSetSavedElsewhere,
    Sloper.API.WebText.rsSetReloaded, Sloper.Core.IconSet.rsIconSave, Sloper.API.WebText.rsSaveHint,
    Sloper.API.WebText.rsSaveToFileHint, Sloper.API.WebText.rsSaveAs, Sloper.API.WebText.rsSaveAsHint,
    Sloper.API.WebText.rsSaved, Sloper.API.WebText.rsImportStamp, Sloper.Core.SvgImport.rsSvgTooLarge,
    Sloper.API.WebText.rsStampAdded, Sloper.API.WebText.rsStampWarnings, Sloper.API.WebText.rsExportDraft,
    Sloper.API.WebText.rsExportDraftHint, Sloper.API.WebText.rsExportedDraft, Sloper.Core.IconSet.rsIconPrint,
    Sloper.API.WebText.rsPrintHint, Sloper.Editor.Captions.rsPrintTitle, Sloper.API.WebText.rsPrintAbout,
    Sloper.Editor.Captions.rsPaper, Sloper.API.WebText.rsPrintOpen, Sloper.API.WebText.rsPrintOpenHint,
    Sloper.API.WebText.rsPrintDownload, Sloper.API.WebText.rsPrintDownloadHint, Sloper.API.WebText.rsPrintClose,
    Sloper.API.WebText.rsPrintMaking, Sloper.API.WebText.rsPrintOpened, Sloper.API.WebText.rsPrintDownloaded,
    Sloper.API.WebText.rsPrintBlocked, Sloper.API.WebText.rsWriteRefused, Sloper.API.WebText.rsFileChanged, Sloper.Editor.Captions.rsFileGone,
    Sloper.Editor.Captions.rsFileChangedThere, Sloper.Editor.Captions.rsOpenThatVersion, Sloper.API.WebText.rsCloudOpenTitle,
    Sloper.API.WebText.rsCloudSaveTitle, Sloper.Editor.Captions.rsCloudSignedInAs, Sloper.API.WebText.rsCloudSignInAbout,
    Sloper.API.WebText.rsCloudSignIn, Sloper.Editor.Captions.rsCloudTryAgain, Sloper.API.WebText.rsCloudUnreachable,
    Sloper.API.WebText.rsCloudSignedOut, Sloper.API.WebText.rsCloudMissing, Sloper.API.WebText.rsCloudNotReached,
    Sloper.Editor.Captions.rsSaveFailedTitle, Sloper.Editor.Captions.rsCloudUp,
    Sloper.Editor.Captions.rsCloudUpHint, Sloper.Editor.Captions.rsCloudEmpty, Sloper.Editor.Captions.rsCloudName, Sloper.Editor.Captions.rsCloudOpen,
    Sloper.Editor.Captions.rsCloudSave, Sloper.Editor.Captions.rsCloudCancel, Sloper.API.WebText.rsCloudThisComputer,
    Sloper.API.WebText.rsCloudThisComputerHint, Sloper.Editor.Captions.rsCloudReplace, Sloper.Editor.Captions.rsCloudBadName,
    Sloper.Editor.Captions.rsCloudManage, Sloper.API.WebText.rsCloudManageHint, Sloper.Editor.Captions.rsManageFile,
    Sloper.API.WebText.rsManageFileHint,
    Sloper.API.WebText.rsOpenAddressMissing, Sloper.API.WebText.rsOpenAddressNoCloud,
    Sloper.API.WebText.rsOpenAddressSignedOut, Sloper.API.WebText.rsOpenAddressUnreachable,
    Sloper.Editor.Captions.rsCloudSaveSet, Sloper.Editor.Captions.rsCloudUseOtherSet,
    Sloper.Editor.Captions.rsCloudSaveSetAs, Sloper.Editor.Captions.rsCloudSetNotSaved,
    Sloper.API.WebText.rsCloudSetNotBeside, Sloper.API.WebText.rsCloudFindSet,
    Sloper.API.WebText.rsCloudSetSignedOut, Sloper.API.WebText.rsCloudSetUnreachable,
    Sloper.Editor.Captions.rsCloudSaveSources, Sloper.Editor.Captions.rsCloudUseOtherSource,
    Sloper.Editor.Captions.rsCloudSaveSourceAs, Sloper.Editor.Captions.rsCloudSourcesNotSaved,
    Sloper.API.WebText.rsCloudSourceNotBeside,
    Sloper.API.WebText.rsCloudFindSources, Sloper.API.WebText.rsPatternFiles,
    Sloper.API.WebText.rsMeasurementFiles, Sloper.API.WebText.rsLayoutFileType, Sloper.API.WebText.rsFindMeasurements,
    Sloper.API.WebText.rsFindMeasurementsButton, Sloper.API.WebText.rsUpdate, Sloper.API.WebText.rsUpdateHint,
    Sloper.API.WebText.rsWorkLeftOver, Sloper.API.WebText.rsWorkOpen, Sloper.API.WebText.rsWorkDiscard,
    Sloper.API.WebText.rsWorkOpened, Sloper.API.WebText.rsDiscardChanges, Sloper.Core.IconSet.rsIconUndo,
    Sloper.Core.IconSet.rsIconRedo, Sloper.Editor.SelectionEdits.rsSelectionDelete, Sloper.API.WebText.rsCut,
    Sloper.API.WebText.rsCutHint, Sloper.Core.IconSet.rsIconCopy, Sloper.API.WebText.rsCopyHint,
    Sloper.Editor.SelectionEdits.rsSelectionPaste, Sloper.API.WebText.rsPasteHint,
    Sloper.API.WebText.rsNothingToPaste, Sloper.API.WebText.rsDeleteHint, Sloper.Editor.DeleteChoice.rsDeleteAll,
    Sloper.Editor.DeleteChoice.rsDeleteDetach, Sloper.Editor.DeleteChoice.rsDeleteCancel,
    Sloper.API.WebText.rsAddSeams, Sloper.API.WebText.rsNewPatternMade, Sloper.Core.IconSet.rsIconPublish,
    Sloper.API.WebText.rsPublishHint, Sloper.API.WebText.rsTabBlocked, Sloper.API.WebText.rsUndoStep,
    Sloper.API.WebText.rsRedoStep, Sloper.API.WebText.rsFit, Sloper.Core.Shortcuts.rsKeyFit,
    Sloper.Core.IconSet.rsIconTrueSize, Sloper.API.WebText.rsTrueSizeHint, Sloper.Core.IconSet.rsIconRulers,
    Sloper.Core.IconSet.rsIconDependents, Sloper.API.WebText.rsDependentsHint,
    Sloper.Core.IconSet.rsIconAllSizes, Sloper.Core.IconSet.rsIconAllSizesText, Sloper.Core.IconSet.rsIconPieceFills,
    Sloper.Core.IconSet.rsIconPieceFillsText, Sloper.Core.IconSet.rsIconAnnotations,
    Sloper.Core.IconSet.rsIconAnnotationsText, Sloper.API.WebText.rsProblemHalos,
    Sloper.API.WebText.rsProblemHalosHint, Sloper.API.WebText.rsRulersHint, Sloper.API.WebText.rsDrawAs,
    Sloper.Core.IconSet.rsIconMenuPieces, Sloper.API.WebText.rsChangeTo, Sloper.Editor.Captions.rsDrawRoleHint,
    Sloper.API.WebText.rsLabelsHint, Sloper.Core.IconSet.rsIconSelectNext, Sloper.API.WebText.rsSelectNextHint,
    Sloper.Core.IconSet.rsIconSelectPrevious, Sloper.API.WebText.rsSelectPreviousHint, Sloper.API.WebText.rsPiecesBox,
    Sloper.API.WebText.rsPiecesBoxHint, Sloper.API.WebText.rsPiecesBoxHiddenOne,
    Sloper.API.WebText.rsPiecesBoxHiddenMany, Sloper.API.WebText.rsPiecesBoxIsolated, Sloper.API.WebText.rsToolsBox,
    Sloper.API.WebText.rsToolsBoxHint, Sloper.API.WebText.rsChangePointTo, Sloper.API.WebText.rsChangePointHint,
    Sloper.Editor.ContextMenu.rsContextSelectHere, Sloper.Editor.ContextMenu.rsContextConnected,
    Sloper.Editor.ContextMenu.rsContextChangeTo,
    Sloper.API.WebText.rsLabelsContextual, Sloper.API.WebText.rsLabelsAll, Sloper.API.WebText.rsLabelsNone,
    Sloper.API.WebText.rsOpened, Sloper.API.WebText.rsNeedsMeasurements, Sloper.API.WebText.rsMeasurementsUsed,
    Sloper.API.WebText.rsNotAPattern, Sloper.Core.IconSet.rsIconTabFiles, Sloper.Editor.Captions.rsFilesExamples,
    Sloper.Editor.Captions.rsFilesOpenNow, Sloper.Editor.Captions.rsFilesNoneOpen, Sloper.Editor.Captions.rsFilesSaveHint,
    Sloper.Editor.Captions.rsFilesSaveAsHint, Sloper.Editor.Captions.rsFileInCloud, Sloper.API.WebText.rsSavedInCloud,
    Sloper.Editor.Captions.rsSavedPutBack,
    Sloper.API.WebText.rsSavedOnComputer, Sloper.API.WebText.rsCloudSetLeft, Sloper.API.WebText.rsSaveSetCopy,
    Sloper.API.WebText.rsMeasurementsSaveCloudHint, Sloper.Editor.Captions.rsExamplesHint,
    Sloper.Editor.Examples.rsExampleSkirtBlock, Sloper.Editor.Examples.rsExampleSkirtDarts,
    Sloper.Editor.Examples.rsExampleSkirtZip, Sloper.Editor.Examples.rsExampleSkirtHem,
    Sloper.Editor.Examples.rsExampleBodiceBlock, Sloper.Editor.Examples.rsExampleBodiceFacing,
    Sloper.Editor.Examples.rsExampleBodiceButtons, Sloper.Editor.Examples.rsExampleBodiceCurvePaths,
    Sloper.Editor.Examples.rsExampleBodiceSleeve, Sloper.Editor.Examples.rsExampleTShirt,
    Sloper.Editor.Examples.rsExampleTShirtSizes,
    Sloper.Editor.Examples.rsExampleTrouserBlock,
    Sloper.Editor.Examples.rsExampleCircleSkirt, Sloper.Editor.Examples.rsExampleToteBag,
    Sloper.Editor.Examples.rsExampleCardWallet, Sloper.API.WebText.rsExampleMissing, Sloper.API.WebText.rsShowSidePanel,
    Sloper.API.WebText.rsHideSidePanel, Sloper.Core.IconSet.rsIconTabProperties, Sloper.Core.IconSet.rsIconTabObjects,
    Sloper.Core.IconSet.rsIconTabVariables, Sloper.Core.IconSet.rsIconTabMeasurements,
    Sloper.Core.IconSet.rsIconTabFeatures, Sloper.Core.IconSet.rsIconTabMaterials,
    Sloper.Core.IconSet.rsIconTabGarment, Sloper.Core.IconSet.rsIconProblems, Sloper.API.WebText.rsTabProblemsCount,
    Sloper.Editor.Captions.rsProblemsNone, Sloper.Editor.Captions.rsGarmentAllMaterials,
    Sloper.Editor.Captions.rsGarmentMaterialHint, Sloper.Editor.Captions.rsGarmentFollow,
    Sloper.Editor.Captions.rsGarmentFollowHint, Sloper.Core.IconSet.rsIconExport,
    Sloper.API.WebText.rsGarmentExportHint, Sloper.API.WebText.rsGarmentExportTitle,
    Sloper.API.WebText.rsGarmentExportSVG, Sloper.API.WebText.rsGarmentExportPNG,
    Sloper.API.WebText.rsGarmentPNGWidth, Sloper.Output.DraftPNG.rsPngWidth, Sloper.API.WebText.rsGarmentExportButton,
    Sloper.API.WebText.rsGarmentExported, Sloper.API.WebText.rsGarmentPNGFailed,
    Sloper.Editor.Captions.rsGarmentNoPieces, Sloper.Editor.Captions.rsGarmentNoPiecesOfMaterial,
    Sloper.Editor.MaterialList.rsMaterialColour, Sloper.Editor.MaterialList.rsMaterialName,
    Sloper.Editor.MaterialList.rsMaterialFill, Sloper.Editor.MaterialList.rsMaterialAllowance,
    Sloper.Editor.MaterialList.rsMaterialSize, Sloper.API.WebText.rsMaterialCutList,
    Sloper.API.WebText.rsMaterialEdit, Sloper.Editor.Captions.rsMaterialEditHint, Sloper.Core.IconSet.rsIconNew,
    Sloper.Editor.Captions.rsMaterialsNewHint, Sloper.Editor.Captions.rsMaterialsDeleteHint,
    Sloper.Editor.PropertyRows.rsPropName, Sloper.Editor.Captions.rsMaterialsAllowanceHint,
    Sloper.API.WebText.rsMaterialsWidth, Sloper.Editor.Captions.rsMaterialsWidthHint,
    Sloper.API.WebText.rsMaterialsLength, Sloper.Editor.Captions.rsMaterialsLengthHint,
    Sloper.API.WebText.rsMaterialsTurns, Sloper.Editor.Captions.rsMaterialsTurnsHint,
    Sloper.API.WebText.rsMaterialsFabric, Sloper.Editor.Captions.rsMaterialsFabricHint,
    Sloper.Editor.Captions.rsMaterialsClose, Sloper.API.WebText.rsFeaturesApply, Sloper.Editor.Captions.rsListSearch,
    Sloper.API.WebText.rsObjectsFilter, Sloper.Editor.Captions.rsObjectsAll,
    Sloper.Editor.SelectionEdits.rsSelectionGroupPoints, Sloper.Editor.Captions.rsObjectsEdges,
    Sloper.Core.IconSet.rsIconTabNotes, Sloper.Editor.Captions.rsColumnOperation,
    Sloper.Editor.Captions.rsColumnValue, Sloper.Editor.Captions.rsColumnState,
    Sloper.Editor.Captions.rsColumnFormulas, Sloper.Editor.ObjectList.rsFieldFormula,
    Sloper.Editor.Captions.rsColumnDescription, Sloper.API.WebText.rsVariablesAdd, Sloper.Core.IconSet.rsIconImport,
    Sloper.Editor.Captions.rsVariablesImportHint, Sloper.Editor.Captions.rsMeasurementsKey,
    Sloper.Editor.Captions.rsMeasurementsValue, Sloper.Editor.Captions.rsMeasurementsMissing,
    Sloper.API.WebText.rsMeasurementsSetTitle, Sloper.Editor.Captions.rsMeasurementsNoSet,
    Sloper.Editor.Captions.rsMeasurementsSize, Sloper.API.WebText.rsMeasurementsAdd,
    Sloper.API.WebText.rsMeasurementsSaveHint, Sloper.API.WebText.rsMeasurementsRevert,
    Sloper.Editor.Captions.rsMeasurementsRevertHint, Sloper.API.WebText.rsMeasurementsEdited,
    Sloper.API.WebText.rsMeasurementsNewFile, Sloper.API.WebText.rsMeasurementsTestTitle,
    Sloper.Editor.Captions.rsMeasurementsTestHint, Sloper.API.WebText.rsMeasurementsTest,
    Sloper.Editor.Captions.rsMeasurementsTestOff, Sloper.API.WebText.rsMeasurementsTestOn,
    Sloper.Editor.Captions.rsMeasurementsTestPaused, Sloper.API.WebText.rsMeasurementsTestReset,
    Sloper.Editor.Captions.rsPropSuggestHint, Sloper.API.WebText.rsSuggestNone, Sloper.API.WebText.rsSuggestSizeRange,
    Sloper.Editor.SuggestionGrade.rsGradeNoValue, Sloper.API.WebText.rsDiscardMeasurementEdits,
    Sloper.Editor.Captions.rsPublishTitle, Sloper.API.WebText.rsPublishOpenHint,
    Sloper.API.WebText.rsPublishOpenFileHint, Sloper.API.WebText.rsLayoutFiles,
    Sloper.API.WebText.rsNotALayout, Sloper.API.WebText.rsLayoutOpened, Sloper.Editor.Captions.rsPublishExamplesHint,
    Sloper.API.WebText.rsLayoutStarted,
    Sloper.API.WebText.rsLayoutNeedsFiles, Sloper.Editor.Captions.rsNoProblems, Sloper.Editor.Captions.rsProblemsHint,
    Sloper.Editor.Captions.rsPreviewCover, Sloper.Core.IconSet.rsIconFitPages, Sloper.API.WebText.rsFitPagesHint,
    Sloper.Core.IconSet.rsIconZoomIn, Sloper.API.WebText.rsZoomInHint, Sloper.Core.IconSet.rsIconZoomOut,
    Sloper.API.WebText.rsZoomOutHint, Sloper.API.WebText.rsLayoutSaveHint, Sloper.API.WebText.rsLayoutSaveToFileHint,
    Sloper.API.WebText.rsCloudSourcesLeft, Sloper.API.WebText.rsSaveSourceCopies,
    Sloper.API.WebText.rsSourceCopiesSaved, Sloper.API.WebText.rsSourceCopiesReplace,
    Sloper.API.WebText.rsSourceCopiesKept, Sloper.API.WebText.rsSourceCopiesElsewhere,
    Sloper.API.WebText.rsLayoutSaveAsHint, Sloper.API.WebText.rsLayoutFindFiles,
    Sloper.API.WebText.rsLayoutFindFilesButton, Sloper.API.WebText.rsLayoutDiscardChanges,
    Sloper.Core.IconSet.rsIconUndoText, Sloper.Core.IconSet.rsIconRedoText, Sloper.API.WebText.rsExportPdf,
    Sloper.API.WebText.rsExportPdfHint, Sloper.API.WebText.rsExportSvg, Sloper.API.WebText.rsExportSvgHint,
    Sloper.API.WebText.rsExportDxf, Sloper.API.WebText.rsExportDxfHint, Sloper.API.WebText.rsDownloaded,
    Sloper.Core.IconSet.rsIconZoomArea, Sloper.API.WebText.rsZoomAreaHint,
    Sloper.Editor.Captions.rsPreviewZoomAreaHint, Sloper.API.WebText.rsWithShortcut,
    Sloper.Core.IconSet.rsIconTabPatterns, Sloper.Editor.Captions.rsPatternsLabel, Sloper.API.WebText.rsAddPattern,
    Sloper.Output.LayoutDocument.rsLayoutRemovePattern, Sloper.API.WebText.rsChooseSet,
    Sloper.Editor.Captions.rsPatternSet, Sloper.Editor.Captions.rsSourceSize, Sloper.API.WebText.rsNoSet,
    Sloper.Editor.Captions.rsChooseSizes, Sloper.Editor.Captions.rsSizesTitle, Sloper.Editor.Captions.rsSizesHelp,
    Sloper.Editor.Captions.rsSizesAll, Sloper.Editor.Captions.rsSizesNone, Sloper.Output.Layout.rsLayoutSetAndSize,
    Sloper.API.WebText.rsSourceAdded, Sloper.Editor.Captions.rsNeedSize, Sloper.Editor.Captions.rsNeedNeeded,
    Sloper.Editor.Captions.rsNeedNothing, Sloper.API.WebText.rsNeedHow, Sloper.Core.IconSet.rsIconTabInfo,
    Sloper.Editor.Captions.rsShowTitleBlock, Sloper.Editor.Captions.rsEveryPage, Sloper.Editor.Captions.rsCorner,
    Sloper.Editor.Captions.rsCornerBottomRight, Sloper.Editor.Captions.rsCornerBottomLeft,
    Sloper.Editor.Captions.rsCornerTopRight, Sloper.Editor.Captions.rsFieldPattern,
    Sloper.Editor.Captions.rsFieldLayout, Sloper.Editor.Captions.rsFieldDate, Sloper.Editor.Captions.rsFieldCutList,
    Sloper.Editor.Captions.rsFieldMaterialNeeded, Sloper.Editor.ToolEdits.rsToolAddNote,
    Sloper.Editor.Captions.rsChooseNote, Sloper.Editor.Captions.rsSheetNote, Sloper.API.WebText.rsNoteHelp,
    Sloper.Editor.Captions.rsNoteSize, Sloper.Editor.PropertyRows.rsPropNoteAlign,
    Sloper.Editor.PropertyRows.rsPropNoteAlignLeft, Sloper.Editor.PropertyRows.rsPropNoteAlignCentre,
    Sloper.Editor.PropertyRows.rsPropNoteAlignRight, Sloper.Editor.PropertyRows.rsPropNoteBoxCaption,
    Sloper.Editor.PropertyRows.rsPropNoteFont, Sloper.Editor.PropertyRows.rsPropFontDefault,
    Sloper.Editor.PropertyRows.rsPropNoteBold, Sloper.Editor.PropertyRows.rsPropNoteItalic,
    Sloper.Output.LayoutDocument.rsLayoutDeleteNote, Sloper.Core.IconSet.rsIconTabOutput,
    Sloper.Editor.Captions.rsOutputTiled, Sloper.Editor.Captions.rsOutputLarge,
    Sloper.Editor.Captions.rsOutputProjector, Sloper.Editor.Captions.rsOutputMaterial,
    Sloper.Editor.Captions.rsRollWidth, Sloper.Editor.Captions.rsMaterialWidth,
    Sloper.Editor.Captions.rsMaterialLength, Sloper.Editor.Captions.rsAllowTurns,
    Sloper.Editor.Captions.rsPaperCustom, Sloper.Editor.Captions.rsPaperWidth, Sloper.Editor.Captions.rsPaperHeight,
    Sloper.Editor.Captions.rsMargin, Sloper.Editor.Captions.rsOverlap, Sloper.Editor.Captions.rsMarks,
    Sloper.Editor.Captions.rsMarksDiamond, Sloper.API.WebText.rsMarksNone, Sloper.Editor.Captions.rsMarksHalfCircle,
    Sloper.Editor.Captions.rsContent, Sloper.Editor.Captions.rsNestSeamLines, Sloper.Editor.Captions.rsFill, Sloper.API.WebText.rsFillNone,
    Sloper.Editor.Captions.rsFillTint, Sloper.Editor.MaterialList.rsMaterialFillHatch,
    Sloper.Editor.Captions.rsOutputProfile, Sloper.Core.OutputProfiles.rsOutputProfileAll,
    Sloper.Editor.Captions.rsMaterialLimit, Sloper.Editor.Captions.rsMaterialAll,
    Sloper.Editor.Captions.rsExportGroup, Sloper.API.WebText.rsLayoutPrintHint, Sloper.API.WebText.rsLayoutPrintAbout,
    Sloper.API.WebText.rsLayoutPrintPages, Sloper.API.WebText.rsLayoutPrintOneSheet,
    Sloper.Editor.Captions.rsSelectedPiece, Sloper.Editor.Captions.rsTurn, Sloper.API.WebText.rsTurnPieceHint,
    Sloper.Editor.PropertyRows.rsPropFlip, Sloper.API.WebText.rsFlipPieceHint, Sloper.Editor.Captions.rsRemove,
    Sloper.API.WebText.rsUnplacePieceHint, Sloper.Editor.Captions.rsArrange, Sloper.Editor.Captions.rsTrayGroup,
    Sloper.Editor.Captions.rsTray, Sloper.Editor.Captions.rsTrayEmpty, Sloper.Editor.Captions.rsTrayNoPieces,
    Sloper.Output.LayoutDocument.rsLayoutCannotPlace, Sloper.Editor.Captions.rsPlaceNew,
    Sloper.API.WebText.rsPlaceNewHint, Sloper.API.WebText.rsPlacedNew, Sloper.API.LayoutServer.rsLayoutChangePack,
    Sloper.API.WebText.rsPackPiecesHint, Sloper.API.WebText.rsPackedPages, Sloper.API.WebText.rsPacked,
    Sloper.API.WebText.rsPackLeftOut, Sloper.API.WebText.rsProblemCount, Sloper.API.WebText.rsProblemCountBlocking,
    Sloper.Editor.Captions.rsMeasurementsTitle, Sloper.API.WebText.rsMeasureOpenHint,
    Sloper.Core.IconSet.rsIconTabBody, Sloper.Editor.Captions.rsMeasureExamplesHint, Sloper.Editor.Examples.rsMeasureExamplePerson,
    Sloper.Editor.Examples.rsMeasureExampleSizeTable, Sloper.Editor.Examples.rsMeasureExampleSkirt,
    Sloper.Editor.Examples.rsMeasureExampleBodice, Sloper.API.WebText.rsMeasureSaveHint,
    Sloper.API.WebText.rsMeasureSaveToFileHint, Sloper.API.WebText.rsMeasureSaveAsHint,
    Sloper.API.WebText.rsMeasureFileChanged, Sloper.API.WebText.rsMeasureSaveRefused,
    Sloper.API.WebText.rsMeasureFiles, Sloper.API.WebText.rsMeasureNotASet, Sloper.API.WebText.rsMeasureOpened,
    Sloper.API.WebText.rsMeasureOpenFailed, Sloper.Editor.Captions.rsShowIn, Sloper.Editor.Captions.rsColumnKey,
    Sloper.API.WebText.rsMeasureEmpty, Sloper.Editor.Captions.rsAdd, Sloper.API.WebText.rsMeasureAddHint,
    Sloper.API.WebText.rsMeasureDeleteHint, Sloper.Editor.Captions.rsUp, Sloper.API.WebText.rsMeasureUpHint,
    Sloper.Editor.Captions.rsDown, Sloper.API.WebText.rsMeasureDownHint, Sloper.API.WebText.rsMeasureDeleteQuestion,
    Sloper.API.WebText.rsMeasureRenamed, Sloper.API.WebText.rsMeasureDiscardChanges,
    Sloper.Editor.Captions.rsCatalogueTitle, Sloper.API.WebText.rsCatalogueGroup, Sloper.Editor.Captions.rsAllGroups,
    Sloper.Editor.Captions.rsGroupHeights, Sloper.Editor.Captions.rsGroupCircumferences,
    Sloper.Editor.Captions.rsGroupWidths, Sloper.Editor.Captions.rsGroupArm, Sloper.Editor.Captions.rsGroupLeg,
    Sloper.Editor.Captions.rsGroupCrotch, Sloper.Editor.Captions.rsGroupHead, Sloper.Editor.Captions.rsGroupHand,
    Sloper.Editor.Captions.rsGroupFoot, Sloper.Editor.Captions.rsAddKnown, Sloper.API.WebText.rsCatalogueAddHint,
    Sloper.API.WebText.rsCatalogueRange, Sloper.API.WebText.rsCatalogueFailed, Sloper.Core.IconSet.rsIconCheck,
    Sloper.Core.IconSet.rsIconCheckText, Sloper.Core.IconSet.rsIconStopCheck, Sloper.Core.IconSet.rsIconStopCheckText,
    Sloper.API.WebText.rsCheckingPattern, Sloper.Editor.Captions.rsMissingTitle, Sloper.API.WebText.rsMissingNone,
    Sloper.API.WebText.rsMissingSome, Sloper.API.WebText.rsMissingKey, Sloper.API.WebText.rsMissingSizes,
    Sloper.Editor.Captions.rsMissingFix, Sloper.API.WebText.rsMissingFixHint, Sloper.API.WebText.rsMeasureAddSize,
    Sloper.API.WebText.rsMeasureAddSizeHint, Sloper.API.WebText.rsMeasureRenameSize,
    Sloper.API.WebText.rsMeasureRenameSizeHint, Sloper.Document.MeasurementDocument.rsChangeDeleteSize,
    Sloper.API.WebText.rsMeasureDeleteSizeHint, Sloper.Editor.Captions.rsSizeLeft,
    Sloper.API.WebText.rsMeasureSizeLeftHint, Sloper.Editor.Captions.rsSizeRight,
    Sloper.API.WebText.rsMeasureSizeRightHint, Sloper.Editor.Captions.rsSizePrompt,
    Sloper.API.WebText.rsMeasureRenameSizePrompt, Sloper.API.WebText.rsMeasureDeleteSizeQuestion,
    Sloper.API.WebText.rsSeamlyImportHint, Sloper.API.WebText.rsSeamlyNotAFile, Sloper.API.WebText.rsSeamlyImported,
    Sloper.API.WebText.rsSeamlyImportCounts, Sloper.Editor.Captions.rsImportNotes,
    Sloper.Editor.Captions.rsImportCorrected, Sloper.Editor.Captions.rsImportKept,
    Sloper.Editor.Captions.rsImportTranslated, Sloper.API.WebText.rsSeamlyExportHint,
    Sloper.API.WebText.rsSeamlyExportTitle, Sloper.API.WebText.rsSeamlyExportAbout, Sloper.API.WebText.rsSeamlyExport,
    Sloper.Editor.Captions.rsClose, Sloper.API.WebText.rsSeamlySmms, Sloper.API.WebText.rsSeamlyVst,
    Sloper.API.WebText.rsSeamlySmis, Sloper.API.WebText.rsSeamlySmisSize, Sloper.API.WebText.rsSeamlyVit,
    Sloper.API.WebText.rsSeamlyVitSize, Sloper.API.WebText.rsSeamlyExportFailed, Sloper.API.WebText.rsSeamlyExported,
    Sloper.API.WebText.rsHelpBox, Sloper.API.WebText.rsHelpBoxHint, Sloper.Core.IconSet.rsIconUserGuide,
    Sloper.Core.IconSet.rsIconUserGuideText, Sloper.Editor.Captions.rsAboutTitle, Sloper.Core.IconSet.rsIconAboutText,
    Sloper.Editor.Captions.rsAboutVersion, Sloper.Editor.Captions.rsAboutLicence, Sloper.API.WebText.rsAboutSource,
    Sloper.Editor.Captions.rsAboutOK, Sloper.Editor.Captions.rsDesignSummary, Sloper.Editor.Captions.rsPublishSummary,
    Sloper.Editor.Captions.rsMeasurementsSummary, Sloper.Editor.Captions.rsTours, Sloper.Editor.Captions.rsToursHint,
    Sloper.Editor.Captions.rsToursTitle, Sloper.Editor.Captions.rsToursAbout, Sloper.Editor.Captions.rsToursNone,
    Sloper.Editor.Captions.rsToursSteps, Sloper.Editor.Captions.rsTourStart, Sloper.Editor.Captions.rsTourContinue,
    Sloper.Editor.Captions.rsTourContinueHint, Sloper.Editor.Captions.rsTourStartFrom, Sloper.Editor.Captions.rsTourStartFromHint,
    Sloper.Editor.Captions.rsTourChooseStep, Sloper.Editor.Captions.rsTourStepChoice,
    Sloper.Editor.Captions.rsTourHint, Sloper.Editor.Captions.rsTourHintStartHint, Sloper.Editor.Captions.rsTourHintClose, Sloper.Editor.Captions.rsTourStepOf,
    Sloper.Editor.Captions.rsTourNext, Sloper.Editor.Captions.rsTourNextHint, Sloper.Editor.Captions.rsTourShowMe,
    Sloper.Editor.Captions.rsTourShowMeHint, Sloper.Editor.Captions.rsTourBack, Sloper.Editor.Captions.rsTourBackHint,
    Sloper.Editor.Captions.rsTourMore,
    Sloper.Editor.Captions.rsTourStartOver, Sloper.Editor.Captions.rsTourStepAgain, Sloper.Editor.Captions.rsTourStepAgainHint,
    Sloper.Editor.Captions.rsTourTutorial, Sloper.Editor.Captions.rsTourReadMore, Sloper.Editor.Captions.rsTourReadMoreHint,
    Sloper.Editor.Captions.rsTourGuideLinkHint, Sloper.Editor.Captions.rsTourLeave, Sloper.Editor.Captions.rsTourLeaveHint,
    Sloper.Editor.Captions.rsTourDone, Sloper.Editor.Captions.rsTourUndo, Sloper.Editor.Captions.rsTourStatus,
    Sloper.Editor.Captions.rsTourWaiting, Sloper.Editor.Captions.rsTourReadOn, Sloper.Editor.Captions.rsTourMarker,
    Sloper.Editor.Captions.rsTourHideMarker, Sloper.Editor.Captions.rsTourShowMarker, Sloper.Editor.Captions.rsTourMarkerHint,
    Sloper.Editor.Captions.rsTourSpeed, Sloper.Editor.Captions.rsTourSpeedHint, Sloper.Editor.Captions.rsTourSpeedValue,
    Sloper.Editor.Captions.rsTourFinished, Sloper.Editor.Captions.rsTourRebuild, Sloper.Editor.Captions.rsTourWayTool,
    Sloper.Editor.Captions.rsTourWayToolNoKey, Sloper.Editor.Captions.rsTourWayCommand, Sloper.Editor.Captions.rsTourWayMenu, Sloper.Editor.Captions.rsClose,
    Sloper.API.WebText.rsDrapeViewTitle, Sloper.API.WebText.rsDrapeViewSummary, Sloper.API.WebText.rsDrapeViewOpenHint,
    Sloper.API.WebText.rsDrapeViewEmpty, Sloper.API.WebText.rsDrapeViewNotAView,
    Sloper.API.WebText.rsDrapeViewTooLarge,
    Sloper.API.WebText.rsDrapeViewOpened, Sloper.API.WebText.rsDrapeViewOpenFailed,
    Sloper.API.WebText.rsDrapeViewPieceHint, Sloper.API.WebText.rsDrapeViewFront, Sloper.API.WebText.rsDrapeViewBack,
    Sloper.API.WebText.rsDrapeViewLeft, Sloper.API.WebText.rsDrapeViewRight, Sloper.API.WebText.rsDrapeViewTop,
    Sloper.API.WebText.rsDrapeViewThreeQuarter, Sloper.API.WebText.rsDrapeViewTurnHint, Sloper.API.WebText.rsDrapeViewColourBy,
    Sloper.API.WebText.rsDrapeViewColourByHint, Sloper.API.WebText.rsDrapeViewStretch, Sloper.API.WebText.rsDrapeViewEase,
    Sloper.API.WebText.rsDrapeViewMaterial, Sloper.API.WebText.rsDrapeViewBody, Sloper.API.WebText.rsDrapeViewBodyHint,
    Sloper.API.WebText.rsDrapeViewGestures, Sloper.API.WebText.rsDrapeViewNoWebGL, Sloper.API.WebText.rsDrapeViewFlatMap,
    Sloper.API.WebText.rsDrapeViewExamplesHint,
    Sloper.API.WebText.rsDrapeViewExampleSkirt, Sloper.Core.IconSet.rsIconFitBody,
    Sloper.Core.IconSet.rsIconFitBodyText, Sloper.Editor.Captions.rsFitMapStretchTitle, Sloper.Editor.Captions.rsFitMapEaseTitle,
    Sloper.Editor.Captions.rsFitLegendStretchLow, Sloper.Editor.Captions.rsFitLegendStretchMiddle,
    Sloper.Editor.Captions.rsFitLegendStretchHigh, Sloper.Editor.Captions.rsFitLegendEaseLow,
    Sloper.Editor.Captions.rsFitLegendEaseMiddle, Sloper.Editor.Captions.rsFitLegendEaseHigh,
    Sloper.Core.IconSet.rsIconTabClaude, Sloper.Editor.Captions.rsAssistantSend,
    Sloper.Editor.Captions.rsAssistantStop, Sloper.Editor.Captions.rsAssistantContinue,
    Sloper.Editor.Captions.rsAssistantNew, Sloper.Editor.Captions.rsAssistantWelcome,
    Sloper.Editor.Captions.rsAssistantYou, Sloper.Editor.Captions.rsAssistantClaude,
    Sloper.Editor.Captions.rsAssistantTool, Sloper.Editor.Captions.rsAssistantProblem,
    Sloper.API.WebText.rsClaudePrivacyShared, Sloper.API.WebText.rsClaudePrivacyWithheld,
    Sloper.Editor.Captions.rsLayoutWelcome, Sloper.API.WebText.rsClaudePrivacyLayout,
    Sloper.API.WebText.rsClaudeQuestion, Sloper.API.WebText.rsClaudeReadMeasurements,
    Sloper.API.WebText.rsClaudeReadMeasurementsHint, Sloper.API.WebText.rsClaudeLeft,
    Sloper.API.WebText.rsClaudeLeftResets, Sloper.API.WebText.rsClaudeResets, Sloper.API.WebText.rsClaudeOffline,
    Sloper.API.WebText.rsClaudeNoAnswer, Sloper.API.WebText.rsClaudeSilent];
end;

end.
