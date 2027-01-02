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

// Text the desktop's windows and the web apps both show (issue #156), kept
// out of the LCL units so the engine compiles it and gives it to the web
// (editor_strings, Sloper.API.WebText). The desktop's windows use it from here.
unit Sloper.Editor.Captions;

{$mode ObjFPC}{$H+}

interface

resourcestring
  // From the design window's panels and dialogs
  rsUntitled = 'Untitled';
  rsProblemsNone = 'No problems';
  rsGarmentAllMaterials = 'All materials';
  rsGarmentFollow = 'Follow canvas';
  rsGarmentNoPieces = 'No pieces to show. Make pieces on the canvas to see them here as sewn.';
  rsGarmentNoPiecesOfMaterial = 'No pieces of this material.';
  rsGarmentMaterialHint = 'Which material''s pieces to show';
  rsGarmentFollowHint = 'Use the canvas''s zoom and pan';
  rsMaterialEditHint = 'Add, rename, recolour or delete materials';
  rsMaterialsNewHint = 'Add a material';
  rsMaterialsDeleteHint = 'Delete this material, if no piece is cut from it';
  rsMaterialsAllowanceHint = 'The seam allowance a piece takes when it goes on this material; empty for none';
  rsMaterialsWidthHint = 'How wide the material is; empty for no size. A piece wider than this is a problem';
  rsMaterialsLengthHint = 'How long a sheet of it is, with a width; empty for a roll';
  rsMaterialsTurnsHint = 'Pieces may lie a quarter turn round on it, as on felt, foam or most leather boards';
  rsMaterialsFabricHint = 'How it drapes in Blender, from the drape app: its weight and how stiff it is';
  // The fit maps' legends, in the design app's canvas and the web drape viewer
  rsFitMapStretchTitle = 'Stretch';
  rsFitMapEaseTitle = 'Ease off the body';
  rsFitLegendStretchLow = '-10%';
  rsFitLegendStretchMiddle = 'as drafted';
  rsFitLegendStretchHigh = '+20%';
  rsFitLegendEaseLow = '0 mm';
  rsFitLegendEaseMiddle = '10';
  rsFitLegendEaseHigh = '30 mm';
  rsMaterialsClose = 'Close';
  rsListSearch = 'Search';
  rsObjectsAll = 'All objects';
  rsObjectsEdges = 'Edges';
  rsColumnOperation = 'Operation';
  rsColumnValue = 'Value';
  rsColumnState = 'State';
  rsColumnFormulas = 'Formulas';
  rsColumnDescription = 'Description';
  rsVariablesImportHint = 'Import the variables of another pattern file, keeping those this pattern has';
  rsMeasurementsKey = 'Key';
  rsMeasurementsValue = 'Value (mm)';
  rsMeasurementsMissing = 'Missing';
  rsMeasurementsNoSet = 'No measurement set';
  rsMeasurementsSize = 'Size';
  rsMeasurementsRevertHint = 'Drop the edits in bold';
  rsMeasurementsTestHint = 'Tries the pattern with every measurement larger or smaller, 1% a step. Nothing is saved.';
  rsMeasurementsTestOff = '0%';
  rsMeasurementsTestPaused = 'Save or revert the edits to try other sizes';
  rsPropSuggestHint = 'Suggest formulas that give this value (Alt+Down)';

  // The Files tab's examples
  rsFilesExamples = 'Examples';
  rsExamplesHint = 'Open an example pattern from the user guide, with its measurements';
  rsMeasureExamplesHint = 'Open an example measurement file from the user guide';
  rsPublishExamplesHint = 'Open an example layout';
  rsDrapeExamplesHint = 'Open an example drape from the user guide';

  // Cloud storage, in the web's Files tab and the desktop's Cloud tab, and round saving to it. The host's name for it is filled in.
  rsFileGone = '%s was not saved: its folder is no longer in cloud storage, as it was moved, renamed or deleted there. ' +
    'Save as to keep your work.';
  rsFileChangedThere = '%s was not saved: it was changed in cloud storage since it was opened. Open that version, ' +
    'or Save as to keep your work.';
  rsOpenThatVersion = 'Open that version';
  rsCloudSignedInAs = 'Signed in as %s';
  rsCloudTryAgain = 'Try again';
  rsSaveFailedTitle = 'Not saved';
  rsCloudUp = 'Up';
  rsCloudUpHint = 'The folder this one is in';
  rsCloudEmpty = 'Nothing here yet';
  rsCloudName = 'Name';
  rsCloudOpen = 'Open';
  rsCloudSave = 'Save';
  rsCloudSaveAs = 'Save as…';
  rsCloudCancel = 'Cancel';
  rsCloudReplace = '%s is already there. Replace it?';
  rsCloudManage = 'Manage files…';
  rsManageFile = 'Manage file…';
  rsCloudBadName = 'Give a name, without \ : * ? " < > | and without . or .. as a folder';
  rsCloudSaveSet =
    'In cloud storage the pattern needs its measurement file %s in its own folder. Save a copy there?';
  rsCloudUseOtherSet = 'The pattern''s folder already has a different %s. Use that one for the pattern?';
  rsCloudSaveSetAs = 'Save the pattern''s measurement file beside it as %s instead?';
  rsCloudSetNotSaved = '%s was not saved: in cloud storage a pattern''s measurement file must be in its folder';
  rsCloudSaveSources = 'In cloud storage the layout needs %s in its own folder. Save copies there?';
  rsCloudUseOtherSource = 'The layout''s folder already has a different %s. Use that one for the layout?';
  rsCloudSaveSourceAs = 'Save the layout''s %s beside it as %s instead?';
  rsCloudSourcesNotSaved = '%s was not saved: in cloud storage a layout''s patterns and measurement files must be ' +
    'in its folder';
  rsFilesOpenNow = 'Open now: %s';
  rsFilesNoneOpen = 'No file from %s is open';
  rsFilesSaveHint = 'Save to %s';
  rsFilesSaveAsHint = 'Save to another file in %s, in the folder shown';
  rsFileInCloud = '%s (%s)';
  rsSavedPutBack = 'Saved %s. It had been moved, renamed or deleted in cloud storage, so it was put back';

  // From the publish window
  rsPrintTitle = 'Print';
  rsPaper = 'Paper';
  rsPublishTitle = 'OpenSloper Publish';
  rsNoProblems = 'No problems';
  rsProblemsHint = 'Click to list the problems';
  rsPreviewCover = 'Cover';
  rsPreviewZoomAreaHint = 'Zoom Area: drag a box to zoom to it, click to zoom in, Shift+click to zoom out';
  rsPatternsLabel = 'Patterns in This Layout';
  rsPatternSet = 'Use the pattern''s own';
  rsSourceSize = 'Size';
  rsChooseSizes = 'Sizes…';
  rsSizesTitle = 'Sizes to Lay Out';
  rsSizesHelp = 'Two sizes or more are placed over each other as one nest, each with its own line.';
  rsSizesAll = 'All';
  rsSizesNone = 'None';
  rsNeedSize = 'Size';
  rsNeedNeeded = 'Needed';
  rsNeedNothing = 'No pieces';
  rsShowTitleBlock = 'Show';
  rsEveryPage = 'On every page';
  rsCorner = 'Corner';
  rsCornerBottomRight = 'Bottom right';
  rsCornerBottomLeft = 'Bottom left';
  rsCornerTopRight = 'Top right';
  rsFieldPattern = 'Pattern';
  rsFieldLayout = 'Layout name';
  rsFieldDate = 'Date';
  rsFieldCutList = 'Cut list';
  rsFieldMaterialNeeded = 'Material needed';
  rsChooseNote = 'Click a note on the pages to change it.';
  rsSheetNote = 'Sheet note';
  rsNoteSize = 'Text size (pt)';
  rsOutputTiled = 'Tiled pages';
  rsOutputLarge = 'Large format';
  rsOutputProjector = 'Projector';
  rsOutputMaterial = 'Material sheet';
  rsRollWidth = 'Roll width (mm)';
  rsMaterialWidth = 'Material width (mm)';
  rsMaterialLength = 'Material length (mm), 0 for a roll';
  rsAllowTurns = 'Allow quarter turns (no grain)';
  rsPaperCustom = 'Custom';
  rsPaperWidth = 'Paper width (mm)';
  rsPaperHeight = 'Paper height (mm)';
  rsMargin = 'Margin (mm)';
  rsOverlap = 'Overlap (mm)';
  rsMarks = 'Alignment marks';
  rsMarksDiamond = 'Diamonds';
  rsMarksHalfCircle = 'Half circles';
  rsContent = 'Content';
  rsFill = 'Piece fill';
  rsFillTint = 'Light tint';
  rsNestSeamLines = 'Seam lines in nests';
  rsOutputProfile = 'Output profile';
  rsMaterialLimit = 'Material';
  rsMaterialAll = 'All materials';
  rsExportGroup = 'Print and Export';
  rsSelectedPiece = 'Selected Piece';
  rsTurn = 'Turn 90°';
  rsRemove = 'Back to tray';
  rsArrange = 'Arrange';
  rsTrayGroup = 'Tray';
  rsTray = 'Unplaced: drag onto the pages';
  rsTrayEmpty = 'Every piece is placed';
  rsTrayNoPieces = 'No pieces to place';
  rsPlaceNew = 'Place new pieces';

  // From the design window
  rsDrawRoleHint = 'The role of the lines and shapes drawn next';

  // From the measurements window
  rsMeasurementsTitle = 'OpenSloper Measurements';
  rsShowIn = 'Show in';
  rsColumnKey = 'Key';
  rsAdd = 'Add';
  rsUp = 'Up';
  rsDown = 'Down';
  rsCatalogueTitle = 'Add From the Catalogue';
  rsAllGroups = 'All groups';
  rsAddKnown = 'Add to the file';
  rsMissingTitle = 'Pattern Check';
  rsMissingFix = 'Add or go to it';
  rsSizeLeft = 'Size left';
  rsSizeRight = 'Size right';
  rsSizePrompt = 'Size name';
  rsImportNotes = 'Notes:';
  rsImportCorrected = 'Had to change:';
  rsImportKept = 'Kept as custom keys:';
  rsImportTranslated = 'Renamed to our keys:';
  rsClose = 'Close';

  // The measurement catalogue's groups, as the measurements window lists them
  rsGroupHeights = 'Heights and lengths';
  rsGroupCircumferences = 'Circumferences';
  rsGroupWidths = 'Widths';
  rsGroupArm = 'Arm';
  rsGroupLeg = 'Leg';
  rsGroupCrotch = 'Crotch';
  rsGroupHead = 'Head';
  rsGroupHand = 'Hand';
  rsGroupFoot = 'Foot';

  // The About box of every app, desktop and web
  rsAboutTitle = 'About %s';
  rsAboutVersion = 'Version %s';
  rsAboutOK = 'OK';
  rsAboutLicence = 'This program is free software: you can redistribute it and/or modify ' +
    'it under the terms of the GNU General Public License as published by ' + 'the Free Software Foundation, either version 3 of the License, or ' +
    '(at your option) any later version.'#10#10 + 'This program comes with ABSOLUTELY NO WARRANTY.'#10#10 +
    'Icons from Tabler Icons (tabler.io), MIT licence.';
  rsDesignSummary = 'Parametric sewing pattern drafting.';
  rsPublishSummary = 'Pattern layouts and printing.';
  rsMeasurementsSummary = 'Measurement sets and size tables.';

  // Guided tours (issue #292): the Tours dialog, the Tour panel and its bubble
  rsTours = 'Tours…';
  rsToursHint = 'Guided tours that draft a pattern with you, step by step';
  rsToursTitle = 'Tours';
  rsToursAbout = 'Each tour drafts a tutorial''s pattern with you. Do each step yourself, or click Show me and the app does it.';
  rsToursSteps = '%d steps';
  rsToursNone = 'No tours could be loaded';
  rsTourStart = 'Start';
  rsTourContinue = 'Continue';
  rsTourContinueHint = 'Pick up the tour at the step you reached';
  rsTourStartFrom = 'Start from step…';
  rsTourStartFromHint = 'Choose a step to begin at; the pattern is made as the tour has it before that step';
  rsTourChooseStep = 'Start from step';
  rsTourStepChoice = '%d. %s';
  rsTourNotStarted = 'Not started';
  rsTourHint = 'New here? Take the tote bag tour';
  rsTourHintStartHint = 'A guided tour that drafts a tote bag with you, step by step';
  rsTourHintClose = 'Don''t show this again; the tours stay in Help';
  rsTourAtStep = 'At step %d of %d';
  rsTourFinishedState = 'Finished';
  rsTourStepOf = 'Step %d of %d';
  // The bubble beside what a step points at, before the way to reach it
  rsTourMarker = 'Step %d';
  // The Tour panel's button that hides the bubble, or shows it again; a
  // click on the bubble hides it too
  rsTourHideMarker = 'Hide marker';
  rsTourShowMarker = 'Show marker';
  rsTourMarkerHint = 'Hide the blue marker to read what is under it, or show it again. Clicking the marker hides it too';
  rsTourNext = 'Next';
  rsTourNextHint = 'Go on to the next step';
  rsTourShowMe = 'Show me';
  rsTourShowMeHint = 'The app does this step for you, one action at a time';
  rsTourBack = 'Back';
  rsTourBackHint = 'Go back a step, making the pattern again as it was then';
  rsTourMore = 'More';
  rsTourStartOver = 'Start over';
  rsTourStepAgain = 'Start this step again';
  rsTourStepAgainHint = 'Make the pattern again as the tour has it before this step';
  rsTourTutorial = 'Tutorial page';
  // Opens the tutorial at the step's part; a step's other pages follow it
  rsTourReadMore = 'Read more';
  rsTourReadMoreHint = 'Open the tutorial at this step, in the user guide';
  rsTourGuideLinkHint = 'Open %s in the user guide';
  rsTourLeave = 'Leave the tour';
  rsTourLeaveHint = 'Leave the tour; the pattern stays, to carry on with or save';
  rsTourDone = 'Done.';
  // The Tour panel's status line: its name, and its value while the step waits
  rsTourStatus = 'Status:';
  // The Tour panel's slider for how fast Show me goes, and its value
  rsTourSpeed = 'Speed:';
  rsTourSpeedHint = 'How fast Show me goes: slower to follow each action, faster to get on';
  rsTourSpeedValue = '%d%%';
  rsTourWaiting = 'Not done yet';
  // A step with nothing to do but read
  rsTourReadOn = 'Read this, then click Next';
  rsTourUndo = 'Undo';
  rsTourFinished = 'That is the end of the tour. Save the pattern to keep it, or read the tutorial page.';
  rsTourRebuild = 'This makes the pattern again as at step %d, so your changes since are lost. Go on?';
  // The way to a tool or command the bubble points at, under its text
  rsTourWayTool = 'The %s tool (%s)';
  rsTourWayToolNoKey = 'The %s tool';
  rsTourWayCommand = '%s, in the tools down the left';
  rsTourWayMenu = '%s → %s';
  // The Claude tab
  rsAssistantSend = 'Ask';
  rsAssistantStop = 'Stop';
  rsAssistantContinue = 'Continue';
  rsAssistantNew = 'New Conversation';
  rsAssistantWelcome = 'Ask Claude to draft or change the pattern, or why something is wrong: "add 2 cm ease at the hip", ' +
    '"why is point C invalid?". Each change is one step you can undo.';
  rsLayoutWelcome = 'Ask Claude to arrange the layout, or why something is wrong: "pack the pieces on 150 cm material", ' +
    '"why does the front overlap the facing?". Each change is one step you can undo. Claude cannot save, export or print.';
  rsAssistantYou = 'You: %s';
  rsAssistantClaude = 'Claude: ';
  rsAssistantTool = '  › %s';
  rsAssistantProblem = '(%s)';

implementation

end.
