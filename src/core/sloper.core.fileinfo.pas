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

// The members of each kind of user file outside a pattern's objects, which
// Sloper.Core.OperationInfo lists, for the file format documentation and
// JSON Schemas. Tests hold it to the code: every member a saved file has must
// be listed, every listed member must be written by some file, and each
// example must load. No LCL dependency.
unit Sloper.Core.FileInfo;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.OperationInfo;

const
  // As in Sloper.Output.Layout, which the core cannot use
  LAYOUT_FORMAT_NAME = 'layout';

type
  TFileFormatInfo = record
    // The "format" member of the file
    FormatName: string;
    Extension: string;
    Version: integer;
    Title: string;
    Summary: string;
    Members: TOperationMemberArray;
    // Whether its text and lists have limits (Sloper.Core.FileLimits); the
    // tour file keeps its own, and the Blender file is only written
    Limited: boolean;
    // With limits, the largest file in bytes, and the words naming the kind
    // of file in a message (rsLimitPattern)
    MaxBytes: integer;
    KindName: string;
    // A short file of this kind, as the program writes it
    Example: string;
  end;
  TFileFormatInfoArray = array of TFileFormatInfo;

// The pattern, measurement, layout and drape files, then the Blender scene the
// drape is exported to and the result Blender writes back, then the Design
// app's tours, in that order
function FileFormatInfos: TFileFormatInfoArray;
function FindFileFormatInfo(const FormatName: string; out Info: TFileFormatInfo): boolean;
// The member with this name, such as sources[].id, or a list of values named
// with [] after it; False when not listed
function FindFileMember(const Info: TFileFormatInfo; const AName: string; out Member: TOperationMember): boolean;

resourcestring
  rsFileFormat = 'What the file is; a file with another value does not load';
  rsFileVersion = 'The version of the format, from 1. The apps read every older version and always write the current one; ' +
    'they refuse a file newer than they know';
  rsFileUnitsMM = 'Always mm: values in this file are millimetres';

  rsFilePatternTitle = 'Pattern';
  rsFilePatternSummary = 'Made by opensloper-design. It holds the definitions only: the formula for each point and ' +
    'line, and which edges make each piece. Positions are worked out again every time it opens.';
  rsFilePatternUnits = 'The unit of the numbers in formulas';
  rsFilePatternNotes = 'Notes about the pattern';
  rsFilePatternMeasurementFile = 'The measurement file last used with it, relative to the pattern''s folder unless ' +
    'absolute, with / between folders; empty when there is none';
  rsFilePatternIdentity = 'Tells the pattern from others when objects are pasted; made when the pattern is';
  rsFilePatternNextId = 'The next ID to hand out, above every ID in the file, so deleted IDs are never reused; ' +
    'when left out, one above the highest ID';
  rsFilePatternVariables = 'The # variables, in the order they were made';
  rsFileVariableId = 'The variable''s ID; IDs are unique across variables, materials and objects';
  rsFileVariableName = 'The name formulas use after #';
  rsFileVariableFormula = 'Its value, in ID form: another object is written {12}';
  rsFileVariableDescription = 'What it is for';
  rsFilePatternObjects = 'The points, edges, transforms, pieces, seams and notes, in the order they were made, each ' +
    'after every object it uses; their members are on the Operations and objects page';
  rsFilePatternMaterials = 'The materials pieces are cut from; left out while the only one is the untouched Main';
  rsFileMaterialId = 'The material''s ID';
  rsFileMaterialName = 'Its name, unique in the pattern';
  rsFileMaterialColor = 'Its colour, as #RRGGBB';
  rsFileMaterialFill = 'How its pieces are filled on screen and in print';
  rsFileMaterialAllowance = 'The seam allowance of its pieces, in the pattern''s unit, when it has its own';
  rsFileMaterialWidth = 'How wide it is, in the pattern''s unit; a width alone is a roll. Pieces wider are problems';
  rsFileMaterialLength = 'How long a sheet of it is, in the pattern''s unit, with a width; left out for a roll';
  rsFileMaterialAllowTurns = 'Whether pieces may lie a quarter turn round on it, for material with no grain';
  rsFileMaterialFabric = 'How it drapes in Blender, from the drape app; left out, it drapes as cotton';
  rsFilePatternView = 'How the design app last showed the pattern; not part of undo';
  rsFileViewZoom = 'The zoom';
  rsFileViewCentre = 'The point in the middle of the window, as x and y in mm';
  rsFileViewHiddenRoles = 'The kinds of line hidden on the canvas';
  rsFileViewHideAnnotations = 'Whether notes are hidden';
  rsFileViewHiddenPieces = 'Pieces hidden on the canvas, by ID, with what only they use; they still print';
  rsFileViewIsolate = 'The piece worked on alone on the canvas, by ID; everything it does not use is dimmed';
  rsFileViewPieceOrder = 'Pieces in drawing order on the canvas, lowest first, by ID; a piece not listed goes on top';

  rsFileMeasurementsTitle = 'Measurements';
  rsFileMeasurementsSummary = 'Made by opensloper-measurements: one person''s measurements, with a value each, or a ' +
    'size table, with a value for each size. Patterns refer to a measurement by its key, as @waist.';
  rsFileMeasurementsName = 'Whose measurements, or the name of the size table';
  rsFileMeasurementsNotes = 'Notes, such as how they were taken';
  rsFileMeasurementsSizes = 'A size table''s sizes, as named; left out for one person''s set';
  rsFileMeasurementsList = 'The measurements, in the order shown';
  rsFileMeasurementKey = 'The name patterns use after @; letters, digits and underscore';
  rsFileMeasurementValue = 'The value, in a set with no sizes';
  rsFileMeasurementValues = 'In a size table, one value for each size in order; null for a size with no value';
  rsFileMeasurementDescription = 'What is measured';

  rsFileLayoutTitle = 'Layout';
  rsFileLayoutSummary = 'Made by opensloper-publish: where the pieces of one or more patterns go on the pages, roll or ' +
    'material, and how they print. Positions are plain numbers in mm, from the top left, y down.';
  rsFileLayoutName = 'The layout''s name, for the title block';
  rsFileLayoutNextId = 'The next source ID to hand out';
  rsFileLayoutSources = 'The patterns laid out, each with the measurements to draw it with';
  rsFileSourceId = 'The source''s ID, which placements refer to';
  rsFileSourcePattern = 'The pattern file, relative to the layout''s folder, with / between folders';
  rsFileSourceMeasurementFile = 'The measurement file, relative to the layout''s folder, with / between folders; the pattern''s own when ' +
    'left out';
  rsFileSourceSize = 'The size, for a size table; its first size when left out';
  rsFileSourceSizes = 'The sizes each piece is drawn at, over each other as one nest, for a size table; fewer than two are a ' +
    'single size. `size` is then the main one, which must be listed; the middle one when left out. All the sources together have at most 200';
  rsFileLayoutOutput = 'What the layout prints on and how';
  rsFileOutputKind = 'tiled: pages taped together; large: a roll; projector: shown on the material; material: a ' +
    'sheet of material for a cutting machine';
  rsFileOutputRollWidth = 'The roll''s width, for large';
  rsFileOutputPaper = 'The paper size, A4, A3 or Letter, or a name of your own with its width and height';
  rsFileOutputPaperWidth = 'The paper''s width, for a size of your own';
  rsFileOutputPaperHeight = 'The paper''s height, for a size of your own';
  rsFileOutputMargin = 'The edge of the paper left blank';
  rsFileOutputOverlap = 'How far tiles overlap';
  rsFileOutputMarks = 'The marks for lining up tiles';
  rsFileOutputFill = 'How pieces are filled; none when left out';
  rsFileOutputNestSeamLines = 'Whether a nest shows the seam line of each of its sizes; when left out it does not';
  rsFileOutputProfile = 'The cutting machine profile, from the settings';
  rsFileOutputOutputProfile = 'The output profile, from the settings, which chooses what prints';
  rsFileOutputMaterialWidth = 'The material''s width, for material';
  rsFileOutputMaterialLength = 'The material''s length, for material; 0 or left out for as long as needed';
  rsFileOutputAllowTurns = 'Whether a piece may lie across the grain, for material';
  rsFileOutputMaterial = 'Only pieces cut from this material, by name';
  rsFileOutputExcludedPages = 'Pages left out of the print, by their captions';
  rsFileLayoutPlacements = 'Where each copy of each piece lies';
  rsFilePlacementSource = 'The source the piece is from';
  rsFilePlacementPiece = 'The piece''s ID in that source''s pattern';
  rsFilePlacementCopy = 'Which copy, from 1, for a piece cut more than once';
  rsFilePlacementX = 'The left of the piece''s cutting line, after turning and flipping';
  rsFilePlacementY = 'The top of the piece''s cutting line, after turning and flipping';
  rsFilePlacementRotation = 'The turn in degrees, a multiple of 90, anticlockwise';
  rsFilePlacementFlipped = 'Whether the piece is flipped over, before it is turned';
  rsFileLayoutSheetNotes = 'Text placed on the sheet, not on a piece';
  rsFileSheetNoteText = 'The text; it may hold fields such as {date}';
  rsFileSheetNoteX = 'Its left';
  rsFileSheetNoteY = 'Its top';
  rsFileSheetNoteSize = 'Its size in points';
  rsFileSheetNoteAlign = 'How its lines line up';
  rsFileSheetNoteBox = 'Whether it has a white box behind it';
  rsFileSheetNoteFont = 'The font family it prints in; left out for the default sans-serif';
  rsFileSheetNoteBold = 'Whether it is bold';
  rsFileSheetNoteItalic = 'Whether it is italic';
  rsFileLayoutTitleBlock = 'The title block; no title block when left out';
  rsFileTitleCorner = 'The corner of the page it sits in';
  rsFileTitleFields = 'What it shows, in order';
  rsFileTitleEveryPage = 'Whether it is on every page, not only the first';

  rsFileDrapeTitle = 'Drape';
  rsFileDrapeSummary = 'Made by opensloper-drape: the pieces of one or more patterns placed round a body in 3D, for ' +
    'draping in Blender. Positions are in mm: x to the body''s left, y towards its back, z up, the body facing -y ' +
    'with its feet at z = 0.';
  rsFileDrapeName = 'The drape''s name';
  rsFileDrapeSources = 'The patterns placed, each with the measurements to draw it with';
  rsFileDrapeBody = 'The body the pieces are placed on';
  rsFileDrapeBodyKind = 'measurements: a generic body built from a measurement set; none: no body, for accessories';
  rsFileDrapeBodyMeasurementFile = 'The body''s measurement file, relative to the drape file''s folder, with / between folders; the first ' +
    'source''s when left out';
  rsFileDrapeBodySize = 'The body''s size, for a size table; the first source''s when left out';
  rsFileDrapeBodyArms = 'Whether the figure has its arms, true when left out; false leaves them and the hands out, so a ' +
    'full skirt does not catch on them';
  rsFileDrapeAttached = 'The IDs of the piece''s edges held to the body in Blender, as a waist or a strap''s end, or ' +
    'held where they are placed when there is no body';
  rsFileDrapeGap = 'How far pieces are placed off the body and apart across a seam';
  rsFileDrapeLayerGap = 'How far each layer out adds to a zone placement''s clearance; 5 when left out';
  rsFileDrapePlacements = 'Where each copy of each piece is placed; a copy not listed is left out';
  rsFileDrapePosition = 'Where the piece''s anchor goes: x, y and z. The anchor is the middle of its grainline, else ' +
    'the middle of its seam line''s extent. Needed unless the piece is placed in a zone';
  rsFileDrapeRotation = 'The turns in degrees about x, then y, then z, anticlockwise looking from the positive end ' +
    'of each axis: Blender''s XYZ Euler angles. Unturned, a piece stands upright facing -y, as drawn. Needed unless ' +
    'the piece is placed in a zone';
  rsFileDrapeZone = 'The part of the body the piece is placed on, instead of a position and rotation. Its anchor goes ' +
    'on the body there, the right side facing out and the top up the part, so it follows the body when the ' +
    'measurements change';
  rsFileDrapeLevel = 'Needed with a zone: where on the zone, as a formula in mm. On the torso it is a height; on an arm ' +
    'or a leg a distance down it from the armhole or the crotch. The zone''s levels are its variables: #crotch, #hip, ' +
    '#high_hip, #waist, #bust, #armpit, #shoulder and #neck on the torso, #knee, #calf and #ankle on a leg, #elbow and ' +
    '#wrist on an arm. The body''s measurements can be used too, as @height_waist';
  rsFileDrapeAround = 'Degrees round the body from the zone''s centre, anticlockwise seen from above (from the ' +
    'shoulder for an arm); 0 when left out. From the front, 90 reaches the body''s left side';
  rsFileDrapeClearance = 'How far out from the body the anchor is placed; the gap when left out';
  rsFileDrapeSpin = 'The piece''s turn in degrees in its own plane, anticlockwise seen from its right side, as for a ' +
    'piece on the bias; 0 when left out';
  rsFileDrapeLayer = 'The copy''s layer, 0 innermost to 20; 0 when left out. In a zone, each layer adds the layer gap to the clearance';
  rsFileBlenderFrozen = 'Whether the object keeps its starting shape: pinned in its pattern''s cloth, or a collision ' +
    'object with no cloth when every object of its pattern is frozen; false when left out';
  rsFileDrapeStrengthen = 'How many times stiffer than its fabric the copy is, from 1 to 10, as with interfacing; 1 when ' +
    'left out';
  rsFileBlenderStrengthen = 'How many times its fabric''s stretch, shear and bending stiffness the object has; 1 when left out';
  rsFileDrapeFrozen = 'Whether the copy keeps its starting shape in the simulation; false when left out';
  rsFileDrapeWrap = 'Whether the piece is curved round the body; true when left out. False places it flat';

  rsFileBlenderTitle = 'Blender scene';
  rsFileBlenderSummary = 'Written by opensloper-cli drape from a drape file, for Blender''s cloth simulation, and never ' +
    'read back. Its meshes are OBJ files beside it, in mm with the drape''s axes: the pieces'', each in its own frame ' +
    'with its anchor at the origin and the right side of the fabric facing -y, and the body''s, as placed. Vertices ' +
    'are counted from 0 within each object, in the order the OBJ file lists them.';
  rsFileBlenderVersion = 'The version of the format, from 1';
  rsFileBlenderName = 'The drape''s name';
  rsFileBlenderPieces = 'The pieces'' OBJ file, relative to this file''s folder: one object for each entry of objects, ' +
    'in the same order and with the same names';
  rsFileBlenderBody = 'The body''s OBJ file, relative to this file''s folder; left out when the drape has no body';
  rsFileBlenderSpacing = 'About how far apart the meshes'' points are';
  rsFileBlenderHash = 'SHA-1 of this file without its hash and draftHash, and of both OBJ files, as 40 lowercase hex digits with no 0x: ' +
    'the script copies it into the result it writes, so a result is only ever laid on the meshes it was draped from';
  rsFileBlenderObjects = 'Every placed copy of a piece that could be meshed';
  rsFileBlenderObjectName = 'Its object''s name in the OBJ file: the pattern file''s name, the piece''s and the copy';
  rsFileBlenderSource = 'The drape file''s source the piece is from';
  rsFileBlenderPiece = 'The piece''s ID in its pattern';
  rsFileBlenderCopy = 'Which copy of the piece, from 1';
  rsFileBlenderMirrored = 'Whether the copy is cut mirrored, as the left of a pair; its mesh is mirrored already';
  rsFileBlenderMaterial = 'The name of the material it is cut from; left out when it has none';
  rsFileBlenderFabric = 'The fabric of its material, which sets how it drapes; left out, it drapes as cotton';
  rsFileBlenderColor = 'The colour to show it in, as #RRGGBB';
  rsFileBlenderVertices = 'How many vertices its mesh has';
  rsFileBlenderAttached = 'Its vertices held to the body, or where they are placed when there is no body: those of its ' +
    'attached edges, from 0';
  rsFileBlenderPosition = 'Where its origin goes: the object''s location';
  rsFileBlenderCurved = 'True for a piece whose points in the pieces file are where it starts, in the scene''s frame, ' +
    'and whose position and rotation are 0: one placed in a zone of the body with wrap, curved round the body, or one ' +
    're-draped from the last result. Its UVs are still the flat piece''s, in its own frame, its shape at rest';
  rsFileBlenderSewingFrames = 'The frames the seams are sewn in before gravity comes on: 40, or 10 when re-draped from ' +
    'the last result, as its seams are sewn already. The script''s --sewing-frames overrides it';
  rsFileBlenderDraftHash = 'The hash this export would have with every piece placed and the sewing frames 40: the same as ' +
    'hash unless it was re-draped from the last result or given other sewing frames. OpenSloper checks a drape against it, ' +
    'to read the fit of a drape however it started';
  rsFileBlenderRotation = 'Its turns in degrees, in Blender''s XYZ Euler order: the object''s rotation_euler';
  rsFileBlenderGrain = 'The way its grain runs, length 1, in its own frame as its OBJ vertices are: along its grainline, or ' +
    'straight up the piece when it has none. The script turns it with the object, to work out stretch along and across the grain';
  rsFileBlenderSeams = 'The seams between placed copies, each with the vertices it sews together';
  rsFileBlenderSeamSource = 'The source the seam is from';
  rsFileBlenderSeam = 'The seam''s ID in its pattern';
  rsFileBlenderSeamName = 'The seam''s name';
  rsFileBlenderPairs = 'Pairs of vertices to sew together, each an object (its place in objects, from 0) and a vertex of it';
  rsFileBlenderFirst = 'The first vertex''s object, from 0';
  rsFileBlenderFirstVertex = 'The first vertex, from 0';
  rsFileBlenderSecond = 'The second vertex''s object, from 0';
  rsFileBlenderSecondVertex = 'The second vertex, from 0';

  rsFileDrapeResultTitle = 'Drape result';
  rsFileDrapeResultSummary = 'Written by the drape script beside the Blender scene once Blender has draped it, ' +
    'and read for the fit maps: where every vertex of each piece ended up. A result is used only with the export it ' +
    'was draped from, which its hash names.';
  rsFileDrapeResultHash = 'The hash of the Blender scene it was draped from, as that file gives it';
  rsFileDrapeResultFrame = 'The frame of the simulation the vertices are from: its last';
  rsFileDrapeResultObjects = 'Each object of the Blender scene, in the same order';
  rsFileDrapeResultObjectName = 'The object''s name, as the Blender scene gives it';
  rsFileDrapeResultVertices = 'Where each vertex of the object ended up, in the order the pieces'' OBJ file lists them, ' +
    'in mm with Blender''s axes';

  rsFileFitViewTitle = 'Fit view';
  rsFileFitViewSummary = 'A drape''s fit, worked out, for the web drape viewer: each draped piece, its mesh as drafted, ' +
    'the stretch and ease on it, and the body. Written by the drape app''s File -> Export Fit View... and ' +
    'opensloper-cli drape --fit-view. It holds no pattern, formulas or measurements. Meshes are lists of numbers, ' +
    'three to a vertex or triangle.';
  rsFileFitViewName = 'The drape''s name';
  rsFileFitViewFrame = 'The frame of the simulation it is from: its last';
  rsFileFitViewCopies = 'Each draped copy of a piece';
  rsFileFitViewCopyName = 'The copy''s name, as the Blender scene gives it';
  rsFileFitViewColor = 'Its material''s colour, #rrggbb';
  rsFileFitViewSummaryLines = 'Its fit in words, as the drape app''s Fit tab gives it';
  rsFileFitViewVertices = 'Where each vertex ended up, x, y and z in turn, in mm with Blender''s axes';
  rsFileFitViewPoints = 'Each vertex as drafted, x and y in turn, in mm: the piece''s mesh, a piece on a fold opened out';
  rsFileFitViewTriangles = 'Each triangle''s three vertices in turn, from 0';
  rsFileFitViewStretch = 'Each triangle''s largest and smallest stretch in turn, 1 as drafted, below 1 squeezed';
  rsFileFitViewEase = 'Each vertex''s distance from the body in mm, below 0 inside it; left out without a body';
  rsFileFitViewBody = 'The body the drape is on; left out when it has none, or when the body was not to be shared';
  rsFileFitViewBodyVertices = 'Each vertex of the body, x, y and z in turn, in mm with Blender''s axes';
  rsFileFitViewBodyTriangles = 'Each triangle of the body''s three vertices in turn, from 0';

  rsFileTourTitle = 'Tour';
  rsFileTourSummary = 'A guided tour of the Design app, bundled with it: each step says what to do, points at a tool, ' +
    'tab, field or object by name, waits until it is done and lists the Automation API calls Show me makes. Only ' +
    'methods that edit the pattern are allowed, and text is plain text.';
  rsFileTourUnits = 'The unit of the new pattern the tour starts with';
  rsFileTourTitleMember = 'The tour''s name in the list of tours';
  rsFileTourDescription = 'One sentence for the list of tours';
  rsFileTourTutorial = 'The page of the user guide the tour follows, relative to the guide, as tutorials/tote-bag.md';
  rsFileTourPattern = 'The pattern the tour starts from, as a pattern file holds it, for a tour that carries on from another; ' +
    'an empty pattern when left out';
  rsFileTourMeasurements = 'The measurement set the new pattern starts with, for a tour whose pattern takes measurements';
  rsFileTourMeasurementsFile = 'The file name the pattern records for the set, beside it: letters, digits, - and _, ' +
    'then .slm, as skirt.slm';
  rsFileTourMeasurementsSet = 'The set, as a measurement file holds it';
  rsFileTourSteps = 'The steps, in order';
  rsFileTourStepId = 'The step''s name, unique in the tour: letters, digits, - and _';
  rsFileTourStepSay = 'What the bubble says, plain text; a blank line starts a paragraph';
  rsFileTourStepMore = 'Up to three other pages of the user guide the step offers beside Read more';
  rsFileTourMorePage = 'The page, relative to the guide, as design/shaping.md, with # and a heading''s anchor if it likes: ' +
    'design/shaping.md#rounded-corners';
  rsFileTourMoreLabel = 'The link''s label, plain text of at most 60 characters';
  rsFileTourStepPicture = 'A picture of the web app at the step, for its tutorial page, made by opensloper-make.sh docs ' +
    '--pictures; the apps ignore it';
  rsFileTourPictureImage = 'The file under docs/tutorials/images/: letters, digits and -, then .png, as tote-body.png';
  rsFileTourPictureOf = 'What to frame, by one member as point names it, or canvas for the drawing; the step''s point when left out';
  rsFileTourPictureCanvas = 'The drawing on the canvas; always true';
  rsFileTourPictureWhen = 'start: as the step begins, with the bubble. done: after Show me, without it';
  rsFileTourPictureMargin = 'Room round what is framed, in CSS pixels, 0 to 400; 120 when left out';
  rsFileTourStepSection = 'The anchor of the tutorial page''s heading the step sits under, as 2-the-body; written from the page, ' +
    'never by hand';
  rsFileTourStepPoint = 'What the bubble points at, by one member; the corner of the canvas when left out';
  rsFileTourPointTool = 'A canvas tool, such as line';
  rsFileTourPointCommand = 'A command, as the editor''s tables name it, such as roundCorner';
  rsFileTourPointTab = 'A tab of the side panel, such as variables';
  rsFileTourPointProperty = 'A row of the Properties tab, such as length';
  rsFileTourPointDrawAs = 'The Draw as box; always true';
  rsFileTourPointObject = 'An object of the pattern, by name';
  rsFileTourStepWait = 'What ends the step, by one member, with match for a list; a Next button when left out';
  rsFileTourWaitTool = 'That tool is chosen';
  rsFileTourWaitTab = 'That tab is shown';
  rsFileTourWaitSelect = 'Those objects, and no others, are selected';
  rsFileTourWaitObjects = 'Those objects are in the pattern as the tour''s own calls make them';
  rsFileTourWaitVariables = 'Those variables are in the pattern as the tour''s own calls make them';
  rsFileTourWaitMaterials = 'Those materials are in the pattern as the tour''s own calls make them';
  rsFileTourWaitMatch = 'all, the default, compares everything; kind only the type and what an object is placed from, ' +
    'for objects made by clicking';
  rsFileTourStepDo = 'What Show me does, in order: each an Automation API call (method and params) or one of the ' +
    'actions the user would take (choose, open, select, click, drag, command, set or drawAs)';
  rsFileTourCallMethod = 'An Automation API call''s method, such as add_point';
  rsFileTourCallParams = 'Its parameters, as the Automation API page lists them';
  rsFileTourActionChoose = 'Chooses a canvas tool, such as line';
  rsFileTourActionOpen = 'Shows a tab of the side panel, such as variables';
  rsFileTourActionSelect = 'Selects these objects, and no others; an empty list selects nothing';
  rsFileTourActionClick = 'Clicks with the chosen tool at a place: on a point, from a point, along an edge, or at x and y';
  rsFileTourActionShift = 'Whether Shift is held for the click';
  rsFileTourActionBase = 'A Point tool click''s point to measure from, as chosen in the snap ring: one the place lines ' +
    'up with. Without it, the nearest';
  rsFileTourActionDrag = 'Drags this point with the chosen tool, dropping it at to: the Point tool''s re-pointing';
  rsFileTourActionTo = 'Where the dragged point is dropped, as a click''s place';
  rsFileTourPlaceOn = 'On this point';
  rsFileTourPlaceFrom = 'From this point, dx across and dy down';
  rsFileTourPlaceDX = 'How far across from the point, in the pattern''s unit, right positive';
  rsFileTourPlaceDY = 'How far down from the point, in the pattern''s unit, down positive';
  rsFileTourPlaceAlong = 'On this edge, at along it';
  rsFileTourPlaceAt = 'How far along the edge from its start, from 0 to 1';
  rsFileTourPlaceX = 'In open space: how far across in the pattern, in its unit, with y';
  rsFileTourPlaceY = 'In open space: how far down in the pattern, in its unit, with x';
  rsFileTourActionCommand = 'Runs a command on the selection, such as roundCorner';
  rsFileTourActionSet = 'Types value into this row of the Properties tab for the one selected object, such as length';
  rsFileTourActionValue = 'What is typed: a formula, a name, text, a choice as shown, a number, or true or false for a box';
  rsFileTourActionDrawAs = 'Chooses this role in the Draw as box';

implementation

uses
  SysUtils, Sloper.Core.Draft, Sloper.Core.Materials, Sloper.Core.Note, Sloper.Core.Units, Sloper.Core.TextFields,
  Sloper.Core.PatternFile, Sloper.Core.Measurements, Sloper.Core.DrapeFile, Sloper.Core.Tour, Sloper.Core.FileLimits,
  Sloper.Core.BodyForm, Sloper.Core.FitView;

const
  // As the apps name them; Sloper.Output.Layout is outside the core, so a test
  // holds the layout's to it
  LAYOUT_FORMAT_VERSION = 1;
  LAYOUT_EXTENSION_NAME = '.slayout';
  PATTERN_EXTENSION_NAME = '.sloper';
  MEASUREMENT_EXTENSION_NAME = '.slm';

  PATTERN_EXAMPLE =
    '{' + LineEnding +
    '  "format": "pattern",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "cm",' + LineEnding +
    '  "notes": "",' + LineEnding +
    '  "measurementFile": "bill.slm",' + LineEnding +
    '  "nextId": 6,' + LineEnding +
    '  "variables": [' + LineEnding +
    '    {' + LineEnding +
    '      "id": 1,' + LineEnding +
    '      "name": "ease",' + LineEnding +
    '      "formula": "2",' + LineEnding +
    '      "description": "Ease at the waist"' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "objects": [' + LineEnding +
    '    {' + LineEnding +
    '      "id": 2,' + LineEnding +
    '      "type": "freePoint",' + LineEnding +
    '      "name": "A",' + LineEnding +
    '      "x": "0",' + LineEnding +
    '      "y": "0"' + LineEnding +
    '    },' + LineEnding +
    '    {' + LineEnding +
    '      "id": 3,' + LineEnding +
    '      "type": "offsetPoint",' + LineEnding +
    '      "name": "B",' + LineEnding +
    '      "base": 2,' + LineEnding +
    '      "mode": "polar",' + LineEnding +
    '      "length": "@waist / 4 + {1}",' + LineEnding +
    '      "angle": "0"' + LineEnding +
    '    },' + LineEnding +
    '    {' + LineEnding +
    '      "id": 4,' + LineEnding +
    '      "type": "line",' + LineEnding +
    '      "start": 2,' + LineEnding +
    '      "end": 3,' + LineEnding +
    '      "role": "outline"' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "materials": [' + LineEnding +
    '    {' + LineEnding +
    '      "id": 5,' + LineEnding +
    '      "name": "Main",' + LineEnding +
    '      "color": "#5B8DB8",' + LineEnding +
    '      "fill": "tint",' + LineEnding +
    '      "allowance": 1.5' + LineEnding +
    '    }' + LineEnding +
    '  ]' + LineEnding +
    '}';

  MEASUREMENTS_EXAMPLE =
    '{' + LineEnding +
    '  "format": "measurements",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "mm",' + LineEnding +
    '  "name": "Block sizes",' + LineEnding +
    '  "notes": "",' + LineEnding +
    '  "sizes": [' + LineEnding +
    '    "36",' + LineEnding +
    '    "38"' + LineEnding +
    '  ],' + LineEnding +
    '  "measurements": [' + LineEnding +
    '    {' + LineEnding +
    '      "key": "waist",' + LineEnding +
    '      "values": [' + LineEnding +
    '        700,' + LineEnding +
    '        740' + LineEnding +
    '      ],' + LineEnding +
    '      "description": "Waist circumference"' + LineEnding +
    '    },' + LineEnding +
    '    {' + LineEnding +
    '      "key": "back_length",' + LineEnding +
    '      "values": [' + LineEnding +
    '        405,' + LineEnding +
    '        null' + LineEnding +
    '      ],' + LineEnding +
    '      "description": "Nape to waist"' + LineEnding +
    '    }' + LineEnding +
    '  ]' + LineEnding +
    '}';

  LAYOUT_EXAMPLE =
    '{' + LineEnding +
    '  "format": "layout",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "mm",' + LineEnding +
    '  "name": "Skirt, A4",' + LineEnding +
    '  "nextId": 2,' + LineEnding +
    '  "sources": [' + LineEnding +
    '    {' + LineEnding +
    '      "id": 1,' + LineEnding +
    '      "pattern": "skirt.sloper",' + LineEnding +
    '      "measurementFile": "sizes.slm",' + LineEnding +
    '      "size": "38"' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "output": {' + LineEnding +
    '    "kind": "tiled",' + LineEnding +
    '    "rollWidth": 914,' + LineEnding +
    '    "paper": "A4",' + LineEnding +
    '    "margin": 6,' + LineEnding +
    '    "overlap": 10,' + LineEnding +
    '    "marks": "diamond"' + LineEnding +
    '  },' + LineEnding +
    '  "placements": [' + LineEnding +
    '    {' + LineEnding +
    '      "source": 1,' + LineEnding +
    '      "piece": 42,' + LineEnding +
    '      "copy": 1,' + LineEnding +
    '      "x": 20,' + LineEnding +
    '      "y": 20,' + LineEnding +
    '      "rotation": 0,' + LineEnding +
    '      "flipped": false' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "titleBlock": {' + LineEnding +
    '    "corner": "bottomRight",' + LineEnding +
    '    "fields": [' + LineEnding +
    '      "pattern.name",' + LineEnding +
    '      "measurements.name",' + LineEnding +
    '      "date"' + LineEnding +
    '    ],' + LineEnding +
    '    "everyPage": false' + LineEnding +
    '  }' + LineEnding +
    '}';

  DRAPE_EXAMPLE =
    '{' + LineEnding +
    '  "format": "drape",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "mm",' + LineEnding +
    '  "name": "Skirt",' + LineEnding +
    '  "nextId": 2,' + LineEnding +
    '  "sources": [' + LineEnding +
    '    {' + LineEnding +
    '      "id": 1,' + LineEnding +
    '      "pattern": "skirt.sloper",' + LineEnding +
    '      "measurementFile": "sizes.slm",' + LineEnding +
    '      "size": "38"' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "body": {' + LineEnding +
    '    "kind": "measurements"' + LineEnding +
    '  },' + LineEnding +
    '  "gap": 20,' + LineEnding +
    '  "placements": [' + LineEnding +
    '    {' + LineEnding +
    '      "source": 1,' + LineEnding +
    '      "piece": 42,' + LineEnding +
    '      "copy": 1,' + LineEnding +
    '      "position": [' + LineEnding +
    '        0,' + LineEnding +
    '        -170,' + LineEnding +
    '        900' + LineEnding +
    '      ],' + LineEnding +
    '      "rotation": [' + LineEnding +
    '        0,' + LineEnding +
    '        0,' + LineEnding +
    '        0' + LineEnding +
    '      ],' + LineEnding +
    '      "attached": [' + LineEnding +
    '        12' + LineEnding +
    '      ]' + LineEnding +
    '    }' + LineEnding +
    '  ]' + LineEnding +
    '}';

  DRAPE_RESULT_EXAMPLE =
    '{' + LineEnding +
    '  "format": "blender-result",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "mm",' + LineEnding +
    '  "hash": "3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26",' + LineEnding +
    '  "frame": 120,' + LineEnding +
    '  "objects": [' + LineEnding +
    '    {' + LineEnding +
    '      "name": "skirt Front 1",' + LineEnding +
    '      "vertices": [' + LineEnding +
    '        [' + LineEnding +
    '          -152.4,' + LineEnding +
    '          -118.07,' + LineEnding +
    '          982.5' + LineEnding +
    '        ],' + LineEnding +
    '        [' + LineEnding +
    '          -141.9,' + LineEnding +
    '          -121.33,' + LineEnding +
    '          981.76' + LineEnding +
    '        ]' + LineEnding +
    '      ]' + LineEnding +
    '    }' + LineEnding +
    '  ]' + LineEnding +
    '}';

  FIT_VIEW_EXAMPLE =
    '{' + LineEnding +
    '  "format": "fit-view",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "mm",' + LineEnding +
    '  "name": "Skirt",' + LineEnding +
    '  "frame": 120,' + LineEnding +
    '  "copies": [' + LineEnding +
    '    {' + LineEnding +
    '      "name": "skirt Front 1",' + LineEnding +
    '      "color": "#4f7fb0",' + LineEnding +
    '      "summary": ["Stretch: 2.1% over 95% of it, 4.8% at most"],' + LineEnding +
    '      "vertices": [-152.4, -118.07, 982.5, -141.9, -121.33, 981.76, -147, -119.5, 960.2],' + LineEnding +
    '      "points": [0, 0, 10, 0, 5, 20],' + LineEnding +
    '      "triangles": [0, 1, 2],' + LineEnding +
    '      "stretch": [1.021, 0.987],' + LineEnding +
    '      "ease": [12.5, 11.8, 14]' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "body": {' + LineEnding +
    '    "vertices": [0, 0, 0, 100, 0, 0, 0, 100, 0],' + LineEnding +
    '    "triangles": [0, 1, 2]' + LineEnding +
    '  }' + LineEnding +
    '}';

  BLENDER_EXAMPLE =
    '{' + LineEnding +
    '  "format": "blender",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "units": "mm",' + LineEnding +
    '  "name": "Skirt",' + LineEnding +
    '  "pieces": "skirt.pieces.obj",' + LineEnding +
    '  "body": "skirt.body.obj",' + LineEnding +
    '  "spacing": 10,' + LineEnding +
    '  "sewingFrames": 40,' + LineEnding +
    '  "hash": "3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26",' + LineEnding +
    '  "draftHash": "3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26",' + LineEnding +
    '  "objects": [' + LineEnding +
    '    {' + LineEnding +
    '      "name": "skirt Front 1",' + LineEnding +
    '      "source": 1,' + LineEnding +
    '      "piece": 42,' + LineEnding +
    '      "copy": 1,' + LineEnding +
    '      "mirrored": false,' + LineEnding +
    '      "material": "Main",' + LineEnding +
    '      "fabric": "cotton",' + LineEnding +
    '      "color": "#5B8DB8",' + LineEnding +
    '      "vertices": 412,' + LineEnding +
    '      "position": [' + LineEnding +
    '        0,' + LineEnding +
    '        -170,' + LineEnding +
    '        900' + LineEnding +
    '      ],' + LineEnding +
    '      "rotation": [' + LineEnding +
    '        0,' + LineEnding +
    '        0,' + LineEnding +
    '        0' + LineEnding +
    '      ],' + LineEnding +
    '      "grain": [' + LineEnding +
    '        0,' + LineEnding +
    '        0,' + LineEnding +
    '        1' + LineEnding +
    '      ],' + LineEnding +
    '      "attached": [' + LineEnding +
    '        0,' + LineEnding +
    '        1,' + LineEnding +
    '        2' + LineEnding +
    '      ]' + LineEnding +
    '    }' + LineEnding +
    '  ],' + LineEnding +
    '  "seams": [' + LineEnding +
    '    {' + LineEnding +
    '      "source": 1,' + LineEnding +
    '      "seam": 57,' + LineEnding +
    '      "name": "Side",' + LineEnding +
    '      "pairs": [' + LineEnding +
    '        {' + LineEnding +
    '          "first": 0,' + LineEnding +
    '          "firstVertex": 12,' + LineEnding +
    '          "second": 1,' + LineEnding +
    '          "secondVertex": 40' + LineEnding +
    '        }' + LineEnding +
    '      ]' + LineEnding +
    '    }' + LineEnding +
    '  ]' + LineEnding +
    '}';

  TOUR_EXAMPLE =
    '{' + LineEnding +
    '  "format": "tour",' + LineEnding +
    '  "version": 1,' + LineEnding +
    '  "title": "A tote bag",' + LineEnding +
    '  "description": "Draft a lined tote bag.",' + LineEnding +
    '  "units": "cm",' + LineEnding +
    '  "tutorial": "tutorials/tote-bag.md",' + LineEnding +
    '  "steps": [' + LineEnding +
    '    {' + LineEnding +
    '      "id": "line-tool",' + LineEnding +
    '      "say": "Choose the Line tool.",' + LineEnding +
    '      "section": "2-the-body",' + LineEnding +
    '      "point": {' + LineEnding +
    '        "tool": "line"' + LineEnding +
    '      },' + LineEnding +
    '      "wait": {' + LineEnding +
    '        "tool": "line"' + LineEnding +
    '      },' + LineEnding +
    '      "picture": {' + LineEnding +
    '        "image": "tote-line-tool.png"' + LineEnding +
    '      }' + LineEnding +
    '    },' + LineEnding +
    '    {' + LineEnding +
    '      "id": "first-point",' + LineEnding +
    '      "say": "Click in open space for A.",' + LineEnding +
    '      "wait": {' + LineEnding +
    '        "objects": [' + LineEnding +
    '          "A"' + LineEnding +
    '        ],' + LineEnding +
    '        "match": "kind"' + LineEnding +
    '      },' + LineEnding +
    '      "do": [' + LineEnding +
    '        {' + LineEnding +
    '          "method": "add_point",' + LineEnding +
    '          "params": {' + LineEnding +
    '            "type": "freePoint",' + LineEnding +
    '            "x": "0",' + LineEnding +
    '            "y": "0"' + LineEnding +
    '          }' + LineEnding +
    '        }' + LineEnding +
    '      ],' + LineEnding +
    '      "more": [' + LineEnding +
    '        {' + LineEnding +
    '          "page": "design/drawing.md#lines-and-curves",' + LineEnding +
    '          "label": "Lines and curves"' + LineEnding +
    '        }' + LineEnding +
    '      ]' + LineEnding +
    '    }' + LineEnding +
    '  ]' + LineEnding +
    '}';

var
  Table: TFileFormatInfoArray;
  Building: integer;

function Joined(const Names: array of string): string;
begin
  Result := string.Join(', ', Names);
end;

function RoleChoices: string;
var
  Role: TEdgeRole;
begin
  Result := '';
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + EDGE_ROLE_NAMES[Role];
  end;
end;

function UnitChoices: string;
var
  MeasureUnit: TMeasureUnit;
begin
  Result := '';
  for MeasureUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + MEASURE_UNIT_NAMES[MeasureUnit];
  end;
end;

// AMaxBytes is 0 for a format without limits
procedure FileFormat(const AFormatName, AExtension: string; AVersion: integer; const ATitle, ASummary, AExample: string;
  AMaxBytes: integer = 0; const AKindName: string = '');
begin
  Building := Length(Table);
  SetLength(Table, Building + 1);
  Table[Building].FormatName := AFormatName;
  Table[Building].Extension := AExtension;
  Table[Building].Version := AVersion;
  Table[Building].Title := ATitle;
  Table[Building].Summary := ASummary;
  Table[Building].Example := AExample;
  Table[Building].Limited := AMaxBytes > 0;
  Table[Building].MaxBytes := AMaxBytes;
  Table[Building].KindName := AKindName;
end;

procedure M(const AName: string; AKind: TMemberKind; const ADescription: string; const AChoices: string = '';
  ARequired: boolean = False);
var
  Member: TOperationMember;
begin
  Member := Default(TOperationMember);
  Member.Name := AName;
  Member.Kind := AKind;
  Member.Description := ADescription;
  Member.Choices := AChoices;
  Member.Required := ARequired;
  if Table[Building].Limited then
    SetDefaultLimits(Member);
  Insert(Member, Table[Building].Members, Length(Table[Building].Members));
end;

// A required member
procedure R(const AName: string; AKind: TMemberKind; const ADescription: string; const AChoices: string = '');
begin
  M(AName, AKind, ADescription, AChoices, True);
end;

// The last member added holds at most MaxLength characters
procedure LimitLength(MaxLength: integer);
begin
  Table[Building].Members[High(Table[Building].Members)].MaxLength := MaxLength;
end;

// The last member added, a list, holds at most MaxItems items
procedure LimitItems(MaxItems: integer);
begin
  Table[Building].Members[High(Table[Building].Members)].MaxItems := MaxItems;
end;

procedure BuildTable;
begin
  Table := nil;
  FileFormat(PATTERN_FORMAT, PATTERN_EXTENSION_NAME, PATTERN_VERSION, rsFilePatternTitle, rsFilePatternSummary, PATTERN_EXAMPLE,
    PATTERN_MAX_BYTES, rsLimitPattern);
  R('format', mkChoice, rsFileFormat, PATTERN_FORMAT);
  R('version', mkWhole, rsFileVersion);
  M('units', mkChoice, rsFilePatternUnits, UnitChoices);
  M('notes', mkText, rsFilePatternNotes);
  LimitLength(NOTES_MAX_LENGTH);
  M('measurementFile', mkText, rsFilePatternMeasurementFile);
  LimitLength(FILE_PATH_MAX_LENGTH);
  M('identity', mkText, rsFilePatternIdentity);
  LimitLength(IDENTITY_MAX_LENGTH);
  M('nextId', mkWhole, rsFilePatternNextId);
  M('variables', mkList, rsFilePatternVariables);
  LimitItems(VARIABLES_MAX_ITEMS);
  R('variables[].id', mkWhole, rsFileVariableId);
  R('variables[].name', mkText, rsFileVariableName);
  LimitLength(NAME_MAX_LENGTH);
  R('variables[].formula', mkFormula, rsFileVariableFormula);
  M('variables[].description', mkText, rsFileVariableDescription);
  LimitLength(DESCRIPTION_MAX_LENGTH);
  M('objects[]', mkPatternObject, rsFilePatternObjects);
  LimitItems(OBJECTS_MAX_ITEMS);
  M('materials', mkList, rsFilePatternMaterials);
  LimitItems(MATERIALS_MAX_ITEMS);
  R('materials[].id', mkWhole, rsFileMaterialId);
  R('materials[].name', mkText, rsFileMaterialName);
  LimitLength(NAME_MAX_LENGTH);
  R('materials[].color', mkText, rsFileMaterialColor);
  LimitLength(COLOR_MAX_LENGTH);
  M('materials[].fill', mkChoice, rsFileMaterialFill, Joined(MATERIAL_FILL_NAMES));
  M('materials[].allowance', mkSize, rsFileMaterialAllowance);
  M('materials[].width', mkSize, rsFileMaterialWidth);
  M('materials[].length', mkSize, rsFileMaterialLength);
  M('materials[].allowTurns', mkFlag, rsFileMaterialAllowTurns);
  M('materials[].fabric', mkChoice, rsFileMaterialFabric, FabricNameList);
  M('view', mkGroup, rsFilePatternView);
  M('view.zoom', mkSize, rsFileViewZoom);
  M('view.centre[]', mkSize, rsFileViewCentre);
  M('view.hiddenRoles[]', mkChoice, rsFileViewHiddenRoles, RoleChoices);
  M('view.hideAnnotations', mkFlag, rsFileViewHideAnnotations);
  M('view.hiddenPieces[]', mkWhole, rsFileViewHiddenPieces);
  LimitItems(ID_LIST_MAX_ITEMS);
  M('view.isolate', mkWhole, rsFileViewIsolate);
  M('view.pieceOrder[]', mkWhole, rsFileViewPieceOrder);
  LimitItems(ID_LIST_MAX_ITEMS);

  FileFormat(MEASUREMENT_FORMAT, MEASUREMENT_EXTENSION_NAME, MEASUREMENT_VERSION, rsFileMeasurementsTitle, rsFileMeasurementsSummary,
    MEASUREMENTS_EXAMPLE,
    MEASUREMENTS_MAX_BYTES, rsLimitMeasurements);
  R('format', mkChoice, rsFileFormat, MEASUREMENT_FORMAT);
  R('version', mkWhole, rsFileVersion);
  M('units', mkChoice, rsFileUnitsMM, 'mm');
  M('name', mkText, rsFileMeasurementsName);
  LimitLength(TITLE_MAX_LENGTH);
  M('notes', mkText, rsFileMeasurementsNotes);
  LimitLength(NOTES_MAX_LENGTH);
  M('sizes[]', mkText, rsFileMeasurementsSizes);
  LimitLength(SIZE_NAME_MAX_LENGTH);
  LimitItems(SIZES_MAX_ITEMS);
  R('measurements', mkList, rsFileMeasurementsList);
  LimitItems(MEASUREMENTS_MAX_ITEMS);
  R('measurements[].key', mkText, rsFileMeasurementKey);
  LimitLength(NAME_MAX_LENGTH);
  M('measurements[].value', mkSize, rsFileMeasurementValue);
  M('measurements[].values[]', mkSizeOrNull, rsFileMeasurementValues);
  LimitItems(SIZES_MAX_ITEMS);
  M('measurements[].description', mkText, rsFileMeasurementDescription);
  LimitLength(DESCRIPTION_MAX_LENGTH);

  FileFormat(LAYOUT_FORMAT_NAME, LAYOUT_EXTENSION_NAME, LAYOUT_FORMAT_VERSION, rsFileLayoutTitle, rsFileLayoutSummary, LAYOUT_EXAMPLE,
    LAYOUT_MAX_BYTES, rsLimitLayout);
  R('format', mkChoice, rsFileFormat, LAYOUT_FORMAT_NAME);
  R('version', mkWhole, rsFileVersion);
  M('units', mkChoice, rsFileUnitsMM, 'mm');
  M('name', mkText, rsFileLayoutName);
  LimitLength(TITLE_MAX_LENGTH);
  M('nextId', mkWhole, rsFileLayoutNextId);
  R('sources', mkList, rsFileLayoutSources);
  LimitItems(SOURCES_MAX_ITEMS);
  R('sources[].id', mkWhole, rsFileSourceId);
  R('sources[].pattern', mkText, rsFileSourcePattern);
  LimitLength(FILE_PATH_MAX_LENGTH);
  M('sources[].measurementFile', mkText, rsFileSourceMeasurementFile);
  LimitLength(FILE_PATH_MAX_LENGTH);
  M('sources[].size', mkText, rsFileSourceSize);
  LimitLength(SIZE_NAME_MAX_LENGTH);
  M('sources[].sizes[]', mkText, rsFileSourceSizes);
  LimitLength(SIZE_NAME_MAX_LENGTH);
  LimitItems(SIZES_MAX_ITEMS);
  M('output', mkGroup, rsFileLayoutOutput);
  M('output.kind', mkChoice, rsFileOutputKind, 'tiled, large, projector, material');
  M('output.rollWidth', mkSize, rsFileOutputRollWidth);
  M('output.paper', mkText, rsFileOutputPaper);
  LimitLength(SHORT_TEXT_MAX_LENGTH);
  M('output.paperWidth', mkSize, rsFileOutputPaperWidth);
  M('output.paperHeight', mkSize, rsFileOutputPaperHeight);
  M('output.margin', mkSize, rsFileOutputMargin);
  M('output.overlap', mkSize, rsFileOutputOverlap);
  M('output.marks', mkChoice, rsFileOutputMarks, 'diamond, none, halfCircle');
  M('output.fill', mkChoice, rsFileOutputFill, 'none, tint, hatch');
  M('output.nestSeamLines', mkFlag, rsFileOutputNestSeamLines);
  M('output.profile', mkText, rsFileOutputProfile);
  LimitLength(SHORT_TEXT_MAX_LENGTH);
  M('output.outputProfile', mkText, rsFileOutputOutputProfile);
  LimitLength(SHORT_TEXT_MAX_LENGTH);
  M('output.materialWidth', mkSize, rsFileOutputMaterialWidth);
  M('output.materialLength', mkSize, rsFileOutputMaterialLength);
  M('output.allowTurns', mkFlag, rsFileOutputAllowTurns);
  M('output.material', mkText, rsFileOutputMaterial);
  LimitLength(SHORT_TEXT_MAX_LENGTH);
  M('output.excludedPages[]', mkText, rsFileOutputExcludedPages);
  LimitLength(SHORT_TEXT_MAX_LENGTH);
  LimitItems(EXCLUDED_PAGES_MAX_ITEMS);
  M('placements', mkList, rsFileLayoutPlacements);
  LimitItems(PLACEMENTS_MAX_ITEMS);
  R('placements[].source', mkWhole, rsFilePlacementSource);
  R('placements[].piece', mkWhole, rsFilePlacementPiece);
  M('placements[].copy', mkWhole, rsFilePlacementCopy);
  R('placements[].x', mkSize, rsFilePlacementX);
  R('placements[].y', mkSize, rsFilePlacementY);
  M('placements[].rotation', mkWhole, rsFilePlacementRotation);
  M('placements[].flipped', mkFlag, rsFilePlacementFlipped);
  M('sheetNotes', mkList, rsFileLayoutSheetNotes);
  LimitItems(SHEET_NOTES_MAX_ITEMS);
  R('sheetNotes[].text', mkText, rsFileSheetNoteText);
  LimitLength(NOTE_TEXT_MAX_LENGTH);
  R('sheetNotes[].x', mkSize, rsFileSheetNoteX);
  R('sheetNotes[].y', mkSize, rsFileSheetNoteY);
  M('sheetNotes[].size', mkSize, rsFileSheetNoteSize);
  M('sheetNotes[].align', mkChoice, rsFileSheetNoteAlign, Joined(TEXT_ALIGN_NAMES));
  M('sheetNotes[].box', mkFlag, rsFileSheetNoteBox);
  M('sheetNotes[].font', mkText, rsFileSheetNoteFont);
  LimitLength(SHORT_TEXT_MAX_LENGTH);
  M('sheetNotes[].bold', mkFlag, rsFileSheetNoteBold);
  M('sheetNotes[].italic', mkFlag, rsFileSheetNoteItalic);
  M('titleBlock', mkGroup, rsFileLayoutTitleBlock);
  M('titleBlock.corner', mkChoice, rsFileTitleCorner, 'bottomRight, bottomLeft, topRight');
  M('titleBlock.fields[]', mkChoice, rsFileTitleFields, Joined([FIELD_PATTERN_NAME, FIELD_MEASUREMENTS_NAME, FIELD_LAYOUT_NAME,
    FIELD_DATE, FIELD_CUT_LIST, FIELD_MATERIALS, FIELD_MATERIAL_NEEDED]));
  M('titleBlock.everyPage', mkFlag, rsFileTitleEveryPage);

  FileFormat(DRAPE_FORMAT, DRAPE_EXTENSION, DRAPE_VERSION, rsFileDrapeTitle, rsFileDrapeSummary, DRAPE_EXAMPLE,
    DRAPE_MAX_BYTES, rsLimitDrape);
  R('format', mkChoice, rsFileFormat, DRAPE_FORMAT);
  R('version', mkWhole, rsFileVersion);
  M('units', mkChoice, rsFileUnitsMM, 'mm');
  M('name', mkText, rsFileDrapeName);
  LimitLength(TITLE_MAX_LENGTH);
  M('nextId', mkWhole, rsFileLayoutNextId);
  R('sources', mkList, rsFileDrapeSources);
  LimitItems(SOURCES_MAX_ITEMS);
  R('sources[].id', mkWhole, rsFileSourceId);
  R('sources[].pattern', mkText, rsFileSourcePattern);
  LimitLength(FILE_PATH_MAX_LENGTH);
  M('sources[].measurementFile', mkText, rsFileSourceMeasurementFile);
  LimitLength(FILE_PATH_MAX_LENGTH);
  M('sources[].size', mkText, rsFileSourceSize);
  LimitLength(SIZE_NAME_MAX_LENGTH);
  M('body', mkGroup, rsFileDrapeBody);
  R('body.kind', mkChoice, rsFileDrapeBodyKind, 'measurements, none');
  M('body.measurementFile', mkText, rsFileDrapeBodyMeasurementFile);
  LimitLength(FILE_PATH_MAX_LENGTH);
  M('body.size', mkText, rsFileDrapeBodySize);
  LimitLength(SIZE_NAME_MAX_LENGTH);
  M('body.arms', mkFlag, rsFileDrapeBodyArms);
  M('gap', mkSize, rsFileDrapeGap);
  M('layerGap', mkSize, rsFileDrapeLayerGap);
  M('placements', mkList, rsFileDrapePlacements);
  LimitItems(PLACEMENTS_MAX_ITEMS);
  R('placements[].source', mkWhole, rsFilePlacementSource);
  R('placements[].piece', mkWhole, rsFilePlacementPiece);
  M('placements[].copy', mkWhole, rsFilePlacementCopy);
  M('placements[].position[]', mkSize, rsFileDrapePosition);
  M('placements[].rotation[]', mkSize, rsFileDrapeRotation);
  M('placements[].zone', mkChoice, rsFileDrapeZone, Joined(BODY_ZONE_NAMES));
  M('placements[].level', mkFormula, rsFileDrapeLevel);
  M('placements[].around', mkSize, rsFileDrapeAround);
  M('placements[].clearance', mkSize, rsFileDrapeClearance);
  M('placements[].spin', mkSize, rsFileDrapeSpin);
  M('placements[].wrap', mkFlag, rsFileDrapeWrap);
  M('placements[].layer', mkWhole, rsFileDrapeLayer);
  M('placements[].frozen', mkFlag, rsFileDrapeFrozen);
  M('placements[].strengthen', mkSize, rsFileDrapeStrengthen);
  M('placements[].attached[]', mkWhole, rsFileDrapeAttached);

  FileFormat(BLENDER_FORMAT, BLENDER_EXTENSION, BLENDER_VERSION, rsFileBlenderTitle, rsFileBlenderSummary, BLENDER_EXAMPLE);
  R('format', mkChoice, rsFileFormat, BLENDER_FORMAT);
  R('version', mkWhole, rsFileBlenderVersion);
  R('units', mkChoice, rsFileUnitsMM, 'mm');
  M('name', mkText, rsFileBlenderName);
  R('pieces', mkText, rsFileBlenderPieces);
  M('body', mkText, rsFileBlenderBody);
  R('spacing', mkSize, rsFileBlenderSpacing);
  R('sewingFrames', mkWhole, rsFileBlenderSewingFrames);
  R('hash', mkText, rsFileBlenderHash);
  R('draftHash', mkText, rsFileBlenderDraftHash);
  R('objects', mkList, rsFileBlenderObjects);
  R('objects[].name', mkText, rsFileBlenderObjectName);
  R('objects[].source', mkWhole, rsFileBlenderSource);
  R('objects[].piece', mkWhole, rsFileBlenderPiece);
  R('objects[].copy', mkWhole, rsFileBlenderCopy);
  R('objects[].mirrored', mkFlag, rsFileBlenderMirrored);
  M('objects[].material', mkText, rsFileBlenderMaterial);
  M('objects[].fabric', mkChoice, rsFileBlenderFabric, FabricNameList);
  R('objects[].color', mkText, rsFileBlenderColor);
  R('objects[].vertices', mkWhole, rsFileBlenderVertices);
  R('objects[].position[]', mkSize, rsFileBlenderPosition);
  R('objects[].rotation[]', mkSize, rsFileBlenderRotation);
  M('objects[].curved', mkFlag, rsFileBlenderCurved);
  R('objects[].grain', mkVector, rsFileBlenderGrain);
  M('objects[].attached[]', mkWhole, rsFileBlenderAttached);
  M('objects[].frozen', mkFlag, rsFileBlenderFrozen);
  M('objects[].strengthen', mkSize, rsFileBlenderStrengthen);
  R('seams', mkList, rsFileBlenderSeams);
  R('seams[].source', mkWhole, rsFileBlenderSeamSource);
  R('seams[].seam', mkWhole, rsFileBlenderSeam);
  M('seams[].name', mkText, rsFileBlenderSeamName);
  R('seams[].pairs', mkList, rsFileBlenderPairs);
  R('seams[].pairs[].first', mkWhole, rsFileBlenderFirst);
  R('seams[].pairs[].firstVertex', mkWhole, rsFileBlenderFirstVertex);
  R('seams[].pairs[].second', mkWhole, rsFileBlenderSecond);
  R('seams[].pairs[].secondVertex', mkWhole, rsFileBlenderSecondVertex);

  FileFormat(BLENDER_RESULT_FORMAT, BLENDER_RESULT_EXTENSION, BLENDER_RESULT_VERSION, rsFileDrapeResultTitle,
    rsFileDrapeResultSummary, DRAPE_RESULT_EXAMPLE, DRAPE_RESULT_MAX_BYTES, rsLimitDrapeResult);
  R('format', mkChoice, rsFileFormat, BLENDER_RESULT_FORMAT);
  R('version', mkWhole, rsFileBlenderVersion);
  R('units', mkChoice, rsFileUnitsMM, 'mm');
  R('hash', mkText, rsFileDrapeResultHash);
  LimitLength(HASH_MAX_LENGTH);
  R('frame', mkWhole, rsFileDrapeResultFrame);
  R('objects', mkList, rsFileDrapeResultObjects);
  LimitItems(PLACEMENTS_MAX_ITEMS);
  R('objects[].name', mkText, rsFileDrapeResultObjectName);
  LimitLength(DRAPE_OBJECT_NAME_MAX_LENGTH);
  R('objects[].vertices[]', mkVector, rsFileDrapeResultVertices);
  LimitItems(MESH_VERTICES_MAX_ITEMS);

  FileFormat(FIT_VIEW_FORMAT, FIT_VIEW_EXTENSION, FIT_VIEW_VERSION, rsFileFitViewTitle, rsFileFitViewSummary, FIT_VIEW_EXAMPLE,
    FIT_VIEW_MAX_BYTES, rsLimitFitView);
  R('format', mkChoice, rsFileFormat, FIT_VIEW_FORMAT);
  R('version', mkWhole, rsFileVersion);
  R('units', mkChoice, rsFileUnitsMM, 'mm');
  R('name', mkText, rsFileFitViewName);
  LimitLength(TITLE_MAX_LENGTH);
  R('frame', mkWhole, rsFileFitViewFrame);
  R('copies', mkList, rsFileFitViewCopies);
  LimitItems(PLACEMENTS_MAX_ITEMS);
  R('copies[].name', mkText, rsFileFitViewCopyName);
  LimitLength(DRAPE_OBJECT_NAME_MAX_LENGTH);
  R('copies[].color', mkText, rsFileFitViewColor);
  LimitLength(COLOR_MAX_LENGTH);
  M('copies[].summary[]', mkText, rsFileFitViewSummaryLines);
  LimitItems(FIT_SUMMARY_MAX_ITEMS);
  LimitLength(NOTE_TEXT_MAX_LENGTH);
  R('copies[].vertices[]', mkSize, rsFileFitViewVertices);
  LimitItems(3 * MESH_VERTICES_MAX_ITEMS);
  R('copies[].points[]', mkSize, rsFileFitViewPoints);
  LimitItems(2 * MESH_VERTICES_MAX_ITEMS);
  R('copies[].triangles[]', mkWhole, rsFileFitViewTriangles);
  LimitItems(3 * MESH_TRIANGLES_MAX_ITEMS);
  R('copies[].stretch[]', mkSize, rsFileFitViewStretch);
  LimitItems(2 * MESH_TRIANGLES_MAX_ITEMS);
  M('copies[].ease[]', mkSize, rsFileFitViewEase);
  LimitItems(MESH_VERTICES_MAX_ITEMS);
  M('body', mkGroup, rsFileFitViewBody);
  R('body.vertices[]', mkSize, rsFileFitViewBodyVertices);
  LimitItems(3 * MESH_VERTICES_MAX_ITEMS);
  R('body.triangles[]', mkWhole, rsFileFitViewBodyTriangles);
  LimitItems(3 * MESH_TRIANGLES_MAX_ITEMS);

  FileFormat(TOUR_FORMAT, TOUR_EXTENSION, TOUR_VERSION, rsFileTourTitle, rsFileTourSummary, TOUR_EXAMPLE);
  R('format', mkChoice, rsFileFormat, TOUR_FORMAT);
  R('version', mkWhole, rsFileVersion);
  R('units', mkChoice, rsFileTourUnits, UnitChoices);
  R('title', mkText, rsFileTourTitleMember);
  M('description', mkText, rsFileTourDescription);
  M('tutorial', mkText, rsFileTourTutorial);
  M('pattern', mkAnyObject, rsFileTourPattern);
  M('measurements', mkGroup, rsFileTourMeasurements);
  R('measurements.file', mkText, rsFileTourMeasurementsFile);
  R('measurements.set', mkAnyObject, rsFileTourMeasurementsSet);
  R('steps', mkList, rsFileTourSteps);
  R('steps[].id', mkText, rsFileTourStepId);
  R('steps[].say', mkText, rsFileTourStepSay);
  M('steps[].section', mkText, rsFileTourStepSection);
  M('steps[].point', mkGroup, rsFileTourStepPoint);
  M('steps[].point.tool', mkText, rsFileTourPointTool);
  M('steps[].point.command', mkText, rsFileTourPointCommand);
  M('steps[].point.tab', mkText, rsFileTourPointTab);
  M('steps[].point.property', mkText, rsFileTourPointProperty);
  M('steps[].point.drawAs', mkFlag, rsFileTourPointDrawAs);
  M('steps[].point.object', mkText, rsFileTourPointObject);
  M('steps[].wait', mkGroup, rsFileTourStepWait);
  M('steps[].wait.tool', mkText, rsFileTourWaitTool);
  M('steps[].wait.tab', mkText, rsFileTourWaitTab);
  M('steps[].wait.select[]', mkText, rsFileTourWaitSelect);
  M('steps[].wait.objects[]', mkText, rsFileTourWaitObjects);
  M('steps[].wait.variables[]', mkText, rsFileTourWaitVariables);
  M('steps[].wait.materials[]', mkText, rsFileTourWaitMaterials);
  M('steps[].wait.match', mkChoice, rsFileTourWaitMatch, Joined(TOUR_MATCH_NAMES));
  M('steps[].do', mkList, rsFileTourStepDo);
  M('steps[].do[].method', mkText, rsFileTourCallMethod);
  M('steps[].do[].params', mkAnyObject, rsFileTourCallParams);
  M('steps[].do[].choose', mkText, rsFileTourActionChoose);
  M('steps[].do[].open', mkText, rsFileTourActionOpen);
  M('steps[].do[].select[]', mkText, rsFileTourActionSelect);
  M('steps[].do[].click', mkGroup, rsFileTourActionClick);
  M('steps[].do[].click.on', mkText, rsFileTourPlaceOn);
  M('steps[].do[].click.from', mkText, rsFileTourPlaceFrom);
  M('steps[].do[].click.dx', mkSize, rsFileTourPlaceDX);
  M('steps[].do[].click.dy', mkSize, rsFileTourPlaceDY);
  M('steps[].do[].click.along', mkText, rsFileTourPlaceAlong);
  M('steps[].do[].click.at', mkSize, rsFileTourPlaceAt);
  M('steps[].do[].click.x', mkSize, rsFileTourPlaceX);
  M('steps[].do[].click.y', mkSize, rsFileTourPlaceY);
  M('steps[].do[].shift', mkFlag, rsFileTourActionShift);
  M('steps[].do[].base', mkText, rsFileTourActionBase);
  M('steps[].do[].drag', mkText, rsFileTourActionDrag);
  M('steps[].do[].to', mkGroup, rsFileTourActionTo);
  M('steps[].do[].to.on', mkText, rsFileTourPlaceOn);
  M('steps[].do[].to.from', mkText, rsFileTourPlaceFrom);
  M('steps[].do[].to.dx', mkSize, rsFileTourPlaceDX);
  M('steps[].do[].to.dy', mkSize, rsFileTourPlaceDY);
  M('steps[].do[].to.along', mkText, rsFileTourPlaceAlong);
  M('steps[].do[].to.at', mkSize, rsFileTourPlaceAt);
  M('steps[].do[].to.x', mkSize, rsFileTourPlaceX);
  M('steps[].do[].to.y', mkSize, rsFileTourPlaceY);
  M('steps[].do[].command', mkText, rsFileTourActionCommand);
  M('steps[].do[].set', mkText, rsFileTourActionSet);
  M('steps[].do[].value', mkText, rsFileTourActionValue);
  M('steps[].do[].drawAs', mkChoice, rsFileTourActionDrawAs, RoleChoices);
  M('steps[].more', mkList, rsFileTourStepMore);
  R('steps[].more[].page', mkText, rsFileTourMorePage);
  R('steps[].more[].label', mkText, rsFileTourMoreLabel);
  M('steps[].picture', mkGroup, rsFileTourStepPicture);
  R('steps[].picture.image', mkText, rsFileTourPictureImage);
  M('steps[].picture.of', mkGroup, rsFileTourPictureOf);
  M('steps[].picture.of.tool', mkText, rsFileTourPointTool);
  M('steps[].picture.of.command', mkText, rsFileTourPointCommand);
  M('steps[].picture.of.tab', mkText, rsFileTourPointTab);
  M('steps[].picture.of.property', mkText, rsFileTourPointProperty);
  M('steps[].picture.of.drawAs', mkFlag, rsFileTourPointDrawAs);
  M('steps[].picture.of.object', mkText, rsFileTourPointObject);
  M('steps[].picture.of.canvas', mkFlag, rsFileTourPictureCanvas);
  M('steps[].picture.when', mkChoice, rsFileTourPictureWhen, Joined(TOUR_PICTURE_WHEN_NAMES));
  M('steps[].picture.margin', mkWhole, rsFileTourPictureMargin);
end;

function FileFormatInfos: TFileFormatInfoArray;
begin
  if Length(Table) = 0 then
    BuildTable;
  Result := Table;
end;

function FindFileFormatInfo(const FormatName: string; out Info: TFileFormatInfo): boolean;
var
  Candidate: TFileFormatInfo;
begin
  Info := Default(TFileFormatInfo);
  for Candidate in FileFormatInfos do
    if Candidate.FormatName = FormatName then
    begin
      Info := Candidate;
      Exit(True);
    end;
  Result := False;
end;

function FindFileMember(const Info: TFileFormatInfo; const AName: string; out Member: TOperationMember): boolean;
var
  Candidate: TOperationMember;
begin
  Member := Default(TOperationMember);
  for Candidate in Info.Members do
    if (Candidate.Name = AName) or (Candidate.Name = AName + '[]') then
    begin
      Member := Candidate;
      Exit(True);
    end;
  Result := False;
end;

end.
