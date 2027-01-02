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

unit Sloper.Tests.API;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, fpjson, Sloper.Tests.TestCase, Sloper.API.Server, Sloper.API.Rpc;

type
  TTestAPI = class(TOSTestCase)
  private
    FServer: TApiServer;
    FFolder, FPatternPath, FCopyPath, FSetPath: string;
    FReply: TJSONObject;
    FAskedToWrite, FAskedToRead: string;
    // An OnConfirmWrite that keeps the path and says no
    function DeclineWrite(const Path: string): boolean;
    function DeclineRead(const Path: string): boolean;
    // A window state naming the pattern's file in full
    function WindowWithFile: TJSONObject;
    procedure WriteFiles;
    procedure OpenTestPattern;
    // Replaces the set with a size table where waist has no value for M
    procedure WriteTable;
    procedure AddSquare;
    procedure Keep(const Reply: string);
    // Sends a request with id 1 and keeps the parsed reply for the test
    procedure Call(const Method: string; const Params: string = '{}');
    function Answer: TJSONObject;
    function InFolder(const FileName: string): string;
    procedure WriteSeamlyFiles;
    function ErrorCode: integer;
    function ErrorText: string;
    function ObjectNamed(const AName: string): TJSONObject;
    function FormulaOf(Item: TJSONObject; const FieldName: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestCircleArcAndCircleCircle;
    procedure TestRectangleCornerAndOffset;
    procedure TestInsertZip;
    procedure TestInsertDart;
    procedure TestInsertHem;
    procedure TestInsertFacing;
    procedure TestInsertButtons;
    procedure TestMarkings;
    procedure TestSetRole;
    procedure TestSetMarker;
    procedure TestSetLocked;
    procedure TestOffsetRun;
    procedure TestRenderHidesRoles;
    procedure TestMaterialMethods;
    procedure TestMaterialRefusals;
    procedure TestUntouchedMainById;
    // A method that fails after opening its change must not leave it open
    procedure TestFailedCallClosesChange;
    procedure TestPieceMaterialAndFill;
    procedure TestOpen;
    // For the web, files come and go as text: the pattern opens without a
    // file or measurements, which come as text after
    procedure TestOpenText;
    procedure TestSaveText;
    // The web drape viewer checks a fit view as opensloper-cli validate does
    procedure TestValidate;
    // A set given as text is never written: the file it names may not exist
    procedure TestMeasurementsTextNotWritten;
    procedure TestOpenNeedsPathOrText;
    procedure TestUseMeasurementsFromFile;
    // Given as text to a pattern opened from a file, the set is recorded
    // relative to the pattern's folder
    procedure TestUseMeasurementsTextBesideFile;
    // In the design window the user chooses the measurement file
    procedure TestUseMeasurementsRefusedInWindow;
    procedure TestInchPattern;
    procedure TestConvertUnits;
    procedure TestConvertUnitsAsksForMarks;
    procedure TestOpenMissingFile;
    procedure TestListObjects;
    procedure TestGetObject;
    procedure TestSetFormula;
    procedure TestSetFormulaRefusedSaysWhere;
    procedure TestSetFormulaOnVariable;
    procedure TestCycleRefused;
    procedure TestRenameKeepsReferences;
    procedure TestRenameRefused;
    procedure TestDeleteRefusedWhileUsed;
    procedure TestDeleteInUse;
    procedure TestReplaceInOutline;
    procedure TestReconnectEdge;
    procedure TestCurveNodes;
    procedure TestCornerNodes;
    procedure TestDelete;
    procedure TestUndoRedo;
    procedure TestNothingToUndo;
    procedure TestCheckReportsProblems;
    procedure TestEvaluate;
    procedure TestGetMeasurements;
    // In the design window, where what is read goes on to Claude, no folder
    // or measurement file name is given out, as either may name the person
    procedure TestFilesWithheld;
    procedure TestMeasurementsWithheld;
    procedure TestSetMeasurement;
    procedure TestSetMeasurementKeepsDescription;
    // The measurement file is written only when the window allows it
    procedure TestSetMeasurementAsksToWrite;
    procedure TestSizesInGetMeasurements;
    procedure TestOpenWithASize;
    // import_pattern: a Seamly2D pattern in place of the one open
    procedure TestImportPattern;
    procedure TestImportPatternSavedAgain;
    procedure TestImportPatternMeasurements;
    procedure TestImportPatternSize;
    procedure TestImportPatternText;
    procedure TestImportPatternRefused;
    procedure TestSetMeasurementInASize;
    procedure TestUnknownSizeRefused;
    procedure TestMissingMeasurements;
    procedure TestAddBetweenPoint;
    procedure TestArrangeAligns;
    procedure TestArrangeLeavesFormulasUnlessTold;
    procedure TestArrangeRefused;
    procedure TestArrangeRefusedForLockedPoint;
    // A change that would make a file the apps refuse to open is refused
    procedure TestChangeOverAFileLimitRefused;
    procedure TestAddRepeat;
    procedure TestRepeatPointAsAnInput;
    // A repeat point takes its ID inside the call's change: a call that fails
    // leaves the pattern as it was, undo takes the ID back, and copying gives none
    procedure TestRepeatPointUsedInsideTheChange;
    // An input given by an ID that does not exist is refused, never a crash
    procedure TestUnknownIdInputRefused;
    // The error for an unknown type lists every type the method takes
    procedure TestUnknownTypeListsAllTypes;
    procedure TestSave;
    procedure TestSaveNeedsAPath;
    procedure TestSaveReplacesOnlyPatterns;
    procedure TestBadJSON;
    procedure TestNotARequest;
    procedure TestUnknownMethod;
    procedure TestMissingParam;
    procedure TestParamsMustBeAnObject;
    procedure TestNotificationGetsNoReply;
    procedure TestIdIsEchoed;
    procedure TestReplyIsOneLine;
    procedure TestUnknownTarget;
    procedure TestRender;
    procedure TestRenderLabelsAndRegion;
    procedure TestRenderFollowsEdits;
    procedure TestRenderRefusals;
    procedure TestRenderPng;
    procedure TestRenderGarment;
    procedure TestRenderWithoutParams;
    procedure TestBuildFromNothing;
    procedure TestEveryPointType;
    procedure TestCurves;
    procedure TestSeams;
    procedure TestNotes;
    procedure TestStamps;
    procedure TestTransforms;
    procedure TestNoDraftsOrLayers;
    procedure TestExport;
    procedure TestSplitEdge;
    procedure TestCreatePiece;
    procedure TestCreatePieceRefusals;
    procedure TestEdgeAllowance;
    procedure TestGrainlineAndNotches;
    procedure TestCutAndFold;
    procedure TestAlignPoint;
    procedure TestConvertEdge;
    procedure TestConvertPoint;
    procedure TestMergePoints;
    procedure TestBreakPoint;
    procedure TestCopyAndPaste;
    procedure TestAddVariable;
    procedure TestImportVariables;
    procedure TestReservedNamesTold;
    procedure TestReadAsks;
    // What another file holds is not told by why it could not be read
    procedure TestUnreadableFileNotQuoted;
    // Looking whether a file is there can sign in to a network share
    procedure TestWriteOutsideAsksFirst;
    procedure TestWriteQuestion;
    procedure TestAddIsOneUndoStep;
    procedure TestAddRefusals;
    procedure TestRefusedAddLeavesNoChangeOpen;
    procedure TestInputsByIdOrName;
    procedure TestAddedPatternSavesAndReopens;
    procedure TestFailureBuildingAReplyLeaksNothing;
  end;

implementation

uses
  base64, Sloper.Output.Layout, Sloper.Core.Geometry, Sloper.Core.FileInfo, Sloper.Core.FitView, Sloper.API.Validate,
  Sloper.Core.Arrange, Sloper.Core.JSON, Sloper.Core.Measurements, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Variables,
  Sloper.Core.Draft, Sloper.Core.PieceDetect, Sloper.Core.Units, Sloper.Core.PatternMaterials, Sloper.Core.Features;

// A file's contents as the "text" parameter
function TextParams(const FileName: string): string;
var
  Text, Err: string;
  Params: TJSONObject;
begin
  if not ReadTextFile(FileName, Text, Err) then
    raise Exception.Create(Err);
  Params := TJSONObject.Create(['text', Text]);
  try
    Result := Params.AsJSON;
  finally
    FreeAndNil(Params);
  end;
end;

const
  SEAMLY_PATTERN = '<pattern><version>0.7.4</version><unit>cm</unit><measurements>people/sam.smis</measurements>' +
    '<draftBlock name="Front"><calculation><point id="1" type="single" name="A" x="0" y="0"/>' +
    '<point id="2" type="endLine" name="Ш" basePoint="1" length="waist_circ / 4" angle="0"/>' +
    '<spline id="3" type="simple"/></calculation></draftBlock></pattern>';
  SEAMLY_SET = '<smis><version>0.3.4</version><unit>cm</unit><body-measurements><m name="waist_circ" value="80"/></body-measurements></smis>';

function PathParams(const Path: string): string;
var
  Params: TJSONObject;
begin
  Params := TJSONObject.Create(['path', Path]);
  try
    Result := Params.AsJSON;
  finally
    FreeAndNil(Params);
  end;
end;

procedure TTestAPI.SetUp;
begin
  FServer := TApiServer.Create;
  FReply := nil;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-api-test']);
  ForceDirectories(FFolder);
  FPatternPath := ConcatPaths([FFolder, 'test.sloper']);
  FCopyPath := ConcatPaths([FFolder, 'copy.sloper']);
  FSetPath := ConcatPaths([FFolder, 'test.slm']);
  WriteFiles;
end;

procedure TTestAPI.TearDown;
var
  Imported: string;
begin
  FreeAndNil(FReply);
  FreeAndNil(FServer);
  DeleteFile(FPatternPath);
  DeleteFile(FSetPath);
  DeleteFile(FCopyPath);
  for Imported in TStringArray.Create('skirt.sm2d', 'sam.smis', 'sizes.smms', 'mine.slm', 'sam.slm', 'skirt.sloper') do
    DeleteFile(InFolder(Imported));
  RemoveDir(FFolder);
end;

// A at the origin, B a quarter of the waist plus #ease to the right, and a line
procedure TTestAPI.WriteFiles;
var
  Pattern: TPattern;
  MeasurementSet: TMeasurementSet;
  Err: string;
begin
  MeasurementSet := TMeasurementSet.Create;
  Pattern := TPattern.Create;
  try
    MeasurementSet.Add('waist', 800, 'Round the waist');
    if not MeasurementSet.SaveToFile(FSetPath, Err) then
      Fail(Err);
    Pattern.Measurements := MeasurementSet;
    Pattern.MeasurementFile := ExtractFileName(FSetPath);
    Pattern.AddVariable('ease', '10');
    Pattern.AddFreePoint('A', '0', '0');
    Pattern.AddOffsetPoint('B', Pattern.FindObject('A').Key, omPolar, '@waist / 4 + #ease', '0');
    Pattern.AddLine(Pattern.FindObject('A').Key, Pattern.FindObject('B').Key, erOutline, 'Hem');
    if not SavePatternToFile(Pattern, FPatternPath, Err) then
      Fail(Err);
  finally
    FreeAndNil(Pattern);
    FreeAndNil(MeasurementSet);
  end;
end;

procedure TTestAPI.Keep(const Reply: string);
var
  Err: string;
begin
  FreeAndNil(FReply);
  if not ParseJSONObject(Reply, FReply, Err) then
    Fail(Err + ': ' + Reply);
end;

procedure TTestAPI.Call(const Method, Params: string);
begin
  Keep(FServer.HandleLine('{"jsonrpc": "2.0", "id": 1, "method": "' + Method + '", "params": ' + Params + '}'));
end;

procedure TTestAPI.OpenTestPattern;
begin
  Call('open', PathParams(FPatternPath));
end;

function TTestAPI.Answer: TJSONObject;
begin
  if not Assigned(FReply.Find('result')) then
    Fail('Expected a result: ' + FReply.AsJSON);
  Result := TJSONObject(FReply.Find('result'));
end;

function AsJSONString(const Text: string): string;
var
  Value: TJSONString;
begin
  Value := TJSONString.Create(Text);
  try
    Result := Value.AsJSON;
  finally
    FreeAndNil(Value);
  end;
end;

procedure WriteLayoutFor(const PatternFile, LayoutFile: string);
var
  Layout: TLayout;
  Reason: string;
begin
  Layout := TLayout.Create;
  try
    Layout.FileName := LayoutFile;
    Layout.AddSource(ExtractFileName(PatternFile), '', '');
    Layout.LoadSources;
    Layout.PlaceNewPieces;
    if not Layout.SaveToFile(LayoutFile, Reason) then
      raise Exception.Create(Reason);
  finally
    FreeAndNil(Layout);
  end;
end;

function TTestAPI.ErrorCode: integer;
begin
  if not Assigned(FReply.Find('error')) then
    Fail('Expected an error: ' + FReply.AsJSON);
  Result := TJSONObject(FReply.Find('error')).Get('code', 0);
end;

function TTestAPI.ErrorText: string;
begin
  Result := TJSONObject(FReply.Find('error')).Get('message', '');
end;

function TTestAPI.ObjectNamed(const AName: string): TJSONObject;
var
  List: TJSONArray;
  Index: integer;
begin
  Call('list_objects');
  List := TJSONArray(Answer.Find('objects'));
  for Index := 0 to List.Count - 1 do
    if TJSONObject(List[Index]).Get('name', '') = AName then
      Exit(TJSONObject(List[Index]));
  Result := nil;
end;

function TTestAPI.FormulaOf(Item: TJSONObject; const FieldName: string): string;
begin
  Result := TJSONObject(Item.Find('formulas')).Get(FieldName, '');
end;

procedure TTestAPI.TestOpen;
begin
  OpenTestPattern;
  AssertEquals('objects', 3, Answer.Get('objects', 0));
  AssertEquals('variables', 1, Answer.Get('variables', 0));
  AssertEquals('measurements found beside it', FSetPath, Answer.Get('measurements', ''));
  AssertFalse('not modified', Answer.Get('modified', True));
  AssertEquals('units', 'mm', Answer.Get('units', ''));
end;

procedure TTestAPI.TestConvertUnits;
begin
  OpenTestPattern;
  Call('convert_units', '{"units": "cm"}');
  AssertTrue('converted', Answer.Get('converted', False));
  AssertEquals('cm', Answer.Get('units', ''));
  Call('get_object', '{"name": "ease"}');
  AssertEquals('ease in cm', '1', FormulaOf(Answer, 'formula'));
  AssertNear('B stays put', 210, ObjectNamed('B').Get('x', 0.0));
  Call('undo');
  Call('get_object', '{"name": "ease"}');
  AssertEquals('one undo step', '10', FormulaOf(Answer, 'formula'));
  Call('convert_units', '{"units": "ft"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('convert_units', '{"units": "mm"}');
  AssertEquals('already mm', RPC_REFUSED, ErrorCode);
end;

// An open number is listed, nothing changes, and a mark settles it
procedure TTestAPI.TestConvertUnitsAsksForMarks;
var
  Item: TJSONObject;
  Token: integer;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "C", "x": "400 * 2", "y": 0}');
  Call('convert_units', '{"units": "cm"}');
  AssertFalse('not converted', Answer.Get('converted', True));
  AssertEquals('400 and 2', 2, TJSONArray(Answer.Find('undecided')).Count);
  Item := TJSONObject(TJSONArray(Answer.Find('undecided'))[1]);
  AssertEquals('C', Item.Get('name', ''));
  AssertEquals('x', Item.Get('field', ''));
  AssertNear('the 2', 2, Item.Get('number', 0.0));
  AssertEquals('where it is', 7, Item.Get('position', 0));
  Token := Item.Get('token', -1);
  AssertFalse('nothing changed', FServer.Document.Pattern.Units = muCentimetre);
  Call('convert_units', Format('{"units": "cm", "marks": [{"name": "C", "field": "x", "token": %d, "role": "number"}]}', [Token]));
  AssertTrue('converted', Answer.Get('converted', False));
  AssertEquals('400 became 40', '40 * 2', FormulaOf(ObjectNamed('C'), 'x'));
  AssertNear('C stays put', 800, ObjectNamed('C').Get('x', 0.0));
  Call('convert_units', '{"units": "in", "marks": [{"name": "C"}]}');
  AssertEquals('a mark needs all its members', RPC_INVALID_PARAMS, ErrorCode);
end;

// Formulas and variable values in inches; reported positions stay mm
procedure TTestAPI.TestInchPattern;
var
  Pattern: TPattern;
  MeasurementSet: TMeasurementSet;
  Err: string;
begin
  MeasurementSet := TMeasurementSet.Create;
  Pattern := TPattern.Create;
  try
    MeasurementSet.Add('waist', 800);
    Pattern.Measurements := MeasurementSet;
    Pattern.Units := muInch;
    Pattern.MeasurementFile := ExtractFileName(FSetPath);
    Pattern.AddVariable('ease', '1');
    Pattern.AddFreePoint('A', '0', '0');
    if not Assigned(Pattern.AddOffsetPoint('B', Pattern.FindObject('A').Key, omPolar, '@waist / 4 + #ease', '0')) then
      Fail(Pattern.LastError);
    if not SavePatternToFile(Pattern, FCopyPath, Err) then
      Fail(Err);
  finally
    FreeAndNil(Pattern);
    FreeAndNil(MeasurementSet);
  end;
  Call('open', PathParams(FCopyPath));
  AssertEquals('units', 'in', Answer.Get('units', ''));
  AssertNear('a quarter of the waist plus an inch, in mm', 200 + 25.4, ObjectNamed('B').Get('x', 0.0));
  Call('get_object', '{"name": "ease"}');
  AssertNear('variable in inches', 1, Answer.Get('value', 0.0));
  Call('set_formula', '{"name": "B", "field": "length", "formula": "2"}');
  AssertNear('two inches', 50.8, Answer.Get('x', 0.0));
  Call('add_point', '{"type": "freePoint", "name": "C", "x": 1, "y": "2.54cm"}');
  AssertNear('x in inches', 25.4, ObjectNamed('C').Get('x', 0.0));
  AssertNear('suffix kept', 25.4, ObjectNamed('C').Get('y', 0.0));
end;

procedure TTestAPI.TestMarkings;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Flap"}');
  Call('add_point', '{"type": "freePoint", "name": "H", "x": 50, "y": 50}');
  Call('add_marking', '{"name": "Flap", "kind": "hole", "point": "H", "diameter": 4}');
  AssertEquals(1, Answer.Get('markings', 0));
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 10, "y": 80}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": 90, "y": 80}');
  Call('add_edge', '{"type": "line", "start": "P", "end": "Q", "name": "Stitch"}');
  Call('add_marking', '{"name": "Flap", "kind": "stitch", "edge": "Stitch", "spacing": 4, "size": 1}');
  AssertEquals(21, Answer.Get('holes', 0));
  Call('remove_marking', '{"name": "Flap", "marking": 1}');
  AssertEquals(1, Answer.Get('markings', 0));
  Call('remove_marking', '{"name": "Flap", "marking": 9}');
  AssertEquals(Format(rsPatternNoMarking, [9]), ErrorText);
end;

// A marking role puts the line on the piece it lies in, which the reply lists
procedure TTestAPI.TestSetRole;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Flap"}');
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 10, "y": 80}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": 90, "y": 80}');
  Call('add_edge', '{"type": "line", "start": "P", "end": "Q", "name": "Pocket"}');
  Call('set_role', '{"name": "Pocket", "role": "placement"}');
  AssertEquals('placement', Answer.Get('role', ''));
  AssertEquals('on the piece', 'Flap', TJSONArray(Answer.Find('pieces')).Strings[0]);
  Call('get_object', '{"name": "Flap"}');
  AssertEquals('a marking now', 1, Answer.Get('markings', 0));
  Call('set_role', '{"name": "Pocket", "role": "construction"}');
  AssertEquals('taken off', 0, TJSONArray(Answer.Find('pieces')).Count);
  Call('set_role', '{"name": "Pocket", "role": "hem"}');
  AssertEquals('no such role', RPC_INVALID_PARAMS, ErrorCode);
  Call('set_role', '{"name": "Flap", "role": "stitch"}');
  AssertEquals('not an edge', RPC_REFUSED, ErrorCode);
  Call('add_edge', '{"type": "line", "start": "P", "end": "Q", "name": "Topstitch", "role": "stitch"}');
  AssertEquals('stitch', Answer.Get('role', ''));
  Call('get_object', '{"name": "Flap"}');
  AssertEquals('a new stitch line joins too', 1, Answer.Get('markings', 0));
end;

// Like set_role: a marker puts the point on the piece it lies in
procedure TTestAPI.TestSetMarker;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Flap"}');
  Call('add_point', '{"type": "freePoint", "name": "Btn", "x": 50, "y": 50}');
  Call('set_marker', '{"name": "Btn", "marker": "button", "size": 12}');
  AssertEquals('button', Answer.Get('marker', ''));
  AssertEquals('12', FormulaOf(Answer, MARKER_SIZE_FIELD));
  AssertEquals('on the piece', 'Flap', TJSONArray(Answer.Find('pieces')).Strings[0]);
  Call('get_object', '{"name": "Flap"}');
  AssertEquals(1, Answer.Get('markings', 0));
  Call('undo', '{}');
  Call('get_object', '{"name": "Btn"}');
  AssertEquals('undone', '', Answer.Get('marker', ''));
  Call('set_marker', '{"name": "Btn", "marker": "match"}');
  AssertEquals('3', FormulaOf(Answer, MARKER_SIZE_FIELD));
  Call('set_marker', '{"name": "Btn", "marker": "plain"}');
  AssertEquals('taken off', 0, TJSONArray(Answer.Find('pieces')).Count);
  Call('set_marker', '{"name": "Btn", "marker": "star"}');
  AssertEquals('no such marker', RPC_INVALID_PARAMS, ErrorCode);
  Call('set_marker', '{"name": "Flap", "marker": "hole"}');
  AssertEquals('not a point', RPC_REFUSED, ErrorCode);
end;

// Two sides of the square, stitched 6 mm inside, join the piece as a marking
procedure TTestAPI.TestOffsetRun;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Flap"}');
  Call('add_edge', '{"type": "offsetEdge", "edges": ["Line_B_C", "Line_A_B"], "distance": 6, "side": "inside", "piece": "Flap", "role": "stitch", "name": "Topstitch"}');
  AssertEquals('valid', Answer.Get('state', ''));
  AssertEquals('94 and 94 mm, trimmed at the corner', 188, Answer.Get('length', 0.0), FINE_TOLERANCE);
  Call('get_object', '{"name": "Flap"}');
  AssertEquals('on the piece', 1, Answer.Get('markings', 0));
  Call('add_edge', '{"type": "offsetEdge", "edges": ["Line_A_B", "Line_B_C"], "distance": 5, "side": "left"}');
  AssertEquals('outside the corner, mitred', 210, Answer.Get('length', 0.0), FINE_TOLERANCE);
  Call('add_edge', '{"type": "offsetEdge", "edges": ["Line_A_B", "Line_C_D"], "distance": 5, "side": "left"}');
  AssertEquals(rsPatternRunNotJoined, ErrorText);
  Call('add_edge', '{"type": "offsetEdge", "edges": ["Line_A_B"], "distance": 5, "side": "inside"}');
  AssertEquals('inside needs the piece', RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestRectangleCornerAndOffset;
var
  Edges: TJSONArray;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 200, "height": 100, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result'));
  AssertEquals(4, Edges.Count);
  Call('round_corner', Format('{"edgeA": "%s", "edgeB": "%s", "radius": 20}', [Edges.Objects[0].Get('name', ''), Edges.Objects[1].Get('name', '')]));
  AssertEquals('valid', Answer.Get('state', ''));
  Call('add_edge', '{"type": "offsetEdge", "edge": "Line_B_O", "distance": 5, "side": "right", "role": "construction"}');
  AssertEquals('Offset_B_O', Answer.Get('name', ''));
  Call('create_piece', '{"x": 100, "y": 50, "name": "Flap"}');
  AssertEquals('valid', Answer.Get('state', ''));
  Call('add_material', '{"name": "Leather"}');
  Call('set_material', '{"material": "Leather", "allowance": 0}');
  AssertEquals(0, TJSONArray(Answer.Find('materials')).Objects[1].Get('allowance', -1.0), EXACT_TOLERANCE);
end;

// The Features tab's zip, in one call and one undo step
procedure TTestAPI.TestInsertZip;
var
  Edges: TJSONArray;
  Right: string;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 100, "height": 300, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result'));
  Right := Edges.Objects[1].Get('name', '');
  Call('create_piece', '{"x": 50, "y": 150, "name": "Front"}');
  Call('feature_zip', Format('{"edge": "%s", "style": "sideways"}', [Right]));
  AssertEquals('an unknown style', RPC_INVALID_PARAMS, ErrorCode);
  Call('feature_zip', Format('{"edge": "%s", "length": 400}', [Right]));
  AssertTrue(ErrorText, Pos('does not fit', ErrorText) > 0);
  Call('feature_zip', Format('{"edge": "%s", "style": "flyFront"}', [Right]));
  AssertEquals(ZIP_STOP_NAME, TJSONObject(Answer.Find('stop')).Get('name', ''));
  AssertEquals('valid', TJSONObject(Answer.Find('opening')).Get('state', ''));
  AssertEquals('the J', 2, TJSONArray(Answer.Find('stitching')).Count);
  AssertEquals('the front', 1, TJSONArray(Answer.Find('pieces')).Count);
  AssertEquals(FLY_SHIELD_NAME, TJSONObject(Answer.Find('shield')).Get('name', ''));
  AssertFalse('no seam to another edge', Answer.Get('otherSide', True));
  Call('get_object', '{"name": "Front"}');
  Call('undo', '{}');
  Call('get_object', Format('{"name": "%s"}', [ZIP_STOP_NAME]));
  AssertTrue('one undo takes it all off', ErrorCode <> 0);
end;

// The Features tab's dart, in one call and one undo step, and its cap
procedure TTestAPI.TestInsertDart;
var
  Edges, Legs: TJSONArray;
  Top, First, Second: string;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 100, "height": 300, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result'));
  Top := Edges.Objects[0].Get('name', '');
  Call('create_piece', '{"x": 50, "y": 150, "name": "Front"}');
  Call('feature_dart', Format('{"edge": "%s", "depth": 400}', [Top]));
  AssertTrue(ErrorText, Pos('is not inside', ErrorText) > 0);
  Call('feature_dart', Format('{"edge": "%s", "fold": "end", "width": 16}', [Top]));
  AssertEquals(DART_MID_NAME, TJSONObject(Answer.Find('mid')).Get('name', ''));
  AssertEquals(DART_APEX_NAME, TJSONObject(Answer.Find('apex')).Get('name', ''));
  AssertEquals(DART_SEAM_NAME, TJSONObject(Answer.Find('seam')).Get('name', ''));
  AssertEquals('valid', TJSONObject(Answer.Find('seam')).Get('state', ''));
  AssertNotNull('a hole', Answer.Find('hole'));
  AssertNotNull('a centre line', Answer.Find('centre'));
  Legs := TJSONArray(Answer.Find('legs'));
  AssertEquals('two legs', 2, Legs.Count);
  First := Legs.Objects[0].Get('name', '');
  Second := Legs.Objects[1].Get('name', '');
  Call('set_dart_cap', Format('{"name": "Front", "first": "%s", "second": "%s", "towards": "first"}', [First, Second]));
  AssertEquals('valid', Answer.Get('state', ''));
  Call('set_dart_cap', Format('{"name": "Front", "first": "%s", "second": "%s", "towards": "none"}', [First, Top]));
  AssertTrue(ErrorText, ErrorCode <> 0);
  Call('undo', '{}');
  Call('undo', '{}');
  Call('get_object', Format('{"name": "%s"}', [DART_MID_NAME]));
  AssertTrue('one undo takes it all off', ErrorCode <> 0);
end;

procedure TTestAPI.TestInsertHem;
var
  Edges, List: TJSONArray;
  Bottom, Stitch: string;

// The bottom's entry in the piece's path, as get_object gives it
  function BottomEntry: TJSONObject;
  var
    Index: integer;
  begin
    Call('get_object', '{"name": "Front"}');
    List := TJSONArray(Answer.Find('path'));
    for Index := 0 to List.Count - 1 do
      if List.Objects[Index].Get('edge', 0) = Edges.Objects[2].Get('id', 0) then
        Exit(List.Objects[Index]);
    Result := nil;
  end;

begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 100, "height": 300, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result').Clone);
  try
    Bottom := Edges.Objects[2].Get('name', '');
    Call('create_piece', '{"x": 50, "y": 150, "name": "Front"}');
    Call('feature_hem', '{"edges": ["Nowhere"]}');
    AssertTrue('no such edge', ErrorCode <> 0);
    Call('feature_hem', Format('{"edges": ["%s"], "style": "double", "depth": 30}', [Bottom]));
    AssertEquals('one piece', 1, TJSONArray(Answer.Find('pieces')).Count);
    AssertEquals('two notches', 2, TJSONArray(Answer.Find('notches')).Count);
    AssertEquals('no problems', 0, TJSONArray(Answer.Find('problems')).Count);
    List := TJSONArray(Answer.Find('stitching'));
    AssertEquals('topstitched', 1, List.Count);
    Stitch := List.Objects[0].Get('name', '');
    AssertEquals('mirrored ends', 'mirror', BottomEntry.Get('allowanceEnd', ''));
    Call('set_allowance_end', Format('{"name": "Front", "edge": "%s", "end": "plain"}', [Bottom]));
    AssertEquals('valid', Answer.Get('state', ''));
    AssertEquals('plain again', '', BottomEntry.Get('allowanceEnd', ''));
    Call('undo', '{}');
    Call('undo', '{}');
    Call('get_object', Format('{"name": "%s"}', [Stitch]));
    AssertTrue('one undo takes it all off', ErrorCode <> 0);
  finally
    FreeAndNil(Edges);
  end;
end;

procedure TTestAPI.TestInsertFacing;
var
  Edges: TJSONArray;
  Top, Facing: string;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 100, "height": 300, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result').Clone);
  try
    Top := Edges.Objects[0].Get('name', '');
    Call('create_piece', '{"x": 50, "y": 150, "name": "Front"}');
    Call('feature_facing', '{"edges": ["Nowhere"]}');
    AssertTrue('no such edge', ErrorCode <> 0);
    Call('feature_facing', Format('{"edges": ["%s"], "width": 50, "interfacing": "Interfacing"}', [Top]));
    AssertEquals('one piece faced', 1, TJSONArray(Answer.Find('pieces')).Count);
    AssertEquals('one facing', 1, TJSONArray(Answer.Find('facings')).Count);
    AssertEquals('one interfacing', 1, TJSONArray(Answer.Find('interfacings')).Count);
    AssertEquals('one inner edge', 1, TJSONArray(Answer.Find('inner')).Count);
    AssertEquals('seamed to the piece', 1, TJSONArray(Answer.Find('seams')).Count);
    Facing := TJSONArray(Answer.Find('facings')).Objects[0].Get('name', '');
    AssertEquals('Facing_Front', Facing);
    Call('get_object', Format('{"name": "%s"}', [Facing]));
    AssertEquals('valid', Answer.Get('state', ''));
    Call('undo', '{}');
    Call('get_object', Format('{"name": "%s"}', [Facing]));
    AssertTrue('one undo takes it all off', ErrorCode <> 0);
  finally
    FreeAndNil(Edges);
  end;
end;

procedure TTestAPI.TestInsertButtons;
var
  Edges: TJSONArray;
  Left, Holes: string;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 200, "height": 400, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result').Clone);
  try
    Left := Edges.Objects[3].Get('name', '');
    Call('create_piece', '{"x": 100, "y": 200, "name": "Front"}');
    Call('feature_buttons', '{"edge": "Nowhere"}');
    AssertTrue('no such edge', ErrorCode <> 0);
    Call('feature_buttons', Format('{"edge": "%s", "count": 6, "extension": 15, "direction": "vertical"}', [Left]));
    AssertEquals('extended', 3, TJSONArray(Answer.Find('extension')).Count);
    AssertEquals('no problems', 0, TJSONArray(Answer.Find('problems')).Count);
    Holes := TJSONObject(Answer.Find('holes')).Get('name', '');
    AssertEquals('Buttonhole', Holes);
    Call('get_object', Format('{"name": "%s"}', [Holes]));
    AssertEquals('buttonhole', Answer.Get('marker', ''));
    Call('set_marker', Format('{"name": "%s", "marker": "buttonhole", "angle": 45, "offset": 2}', [Holes]));
    AssertEquals('valid', Answer.Get('state', ''));
    Call('set_marker', Format('{"name": "%s", "marker": "button", "angle": 45}', [Holes]));
    AssertTrue('only a buttonhole has an angle', ErrorCode <> 0);
    Call('undo', '{}');
    Call('undo', '{}');
    Call('get_object', Format('{"name": "%s"}', [Holes]));
    AssertTrue('one undo takes it all off', ErrorCode <> 0);
  finally
    FreeAndNil(Edges);
  end;
end;

procedure TTestAPI.TestCircleArcAndCircleCircle;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 60, "y": 0}');
  Call('add_edge', '{"type": "circle", "centre": "O", "radius": 50, "role": "outline"}');
  AssertEquals('Circle_O', Answer.Get('name', ''));
  Call('add_edge', '{"type": "arc", "centre": "O", "radius": 30, "angle1": 0, "angle2": 90, "name": "Flap"}');
  AssertEquals('Flap', Answer.Get('name', ''));
  Call('add_point', '{"type": "circleCirclePoint", "name": "C", "centreA": "O", "radiusA": 50, "centreB": "P", "radiusB": 50, "pick": 1}');
  Call('get_object', '{"name": "C"}');
  AssertEquals(30, Answer.Get('x', 0.0), FINE_TOLERANCE);
  AssertEquals('up, on the left going from O to P', -40, Answer.Get('y', 0.0), FINE_TOLERANCE);
  Call('create_piece', '{"x": -40, "y": 0, "name": "Base"}');
  AssertEquals('valid', Answer.Get('state', ''));
end;

procedure TTestAPI.TestMaterialMethods;
var
  List: TJSONArray;
begin
  OpenTestPattern;
  Call('list_materials');
  List := TJSONArray(Answer.Find('materials'));
  AssertEquals(1, List.Count);
  AssertEquals('Main', List.Objects[0].Get('name', ''));
  AssertEquals('no ID yet', 0, List.Objects[0].Get('id', -1));
  Call('add_material', '{"name": "Lining", "color": "#C9A227", "fill": "hatch"}');
  List := TJSONArray(Answer.Find('materials'));
  AssertEquals(2, List.Count);
  AssertEquals('hatch', List.Objects[1].Get('fill', ''));
  Call('rename_material', '{"material": "Lining", "name": "Silk"}');
  Call('set_material', '{"material": "Silk", "color": "#112233", "fill": "tint"}');
  List := TJSONArray(Answer.Find('materials'));
  AssertEquals('Silk', List.Objects[1].Get('name', ''));
  AssertEquals('#112233', List.Objects[1].Get('color', ''));
  AssertEquals('tint', List.Objects[1].Get('fill', ''));
  Call('set_material', '{"material": "Silk", "width": 1400, "length": 600, "allowTurns": true}');
  List := TJSONArray(Answer.Find('materials'));
  AssertEquals(1400, List.Objects[1].Get('width', 0.0), EXACT_TOLERANCE);
  AssertEquals(600, List.Objects[1].Get('length', 0.0), EXACT_TOLERANCE);
  AssertTrue(List.Objects[1].Get('allowTurns', False));
  AssertFalse('Main has no size', Assigned(List.Objects[0].Find('width')));
  Call('set_material', '{"material": "Silk", "width": 0}');
  List := TJSONArray(Answer.Find('materials'));
  AssertFalse('no width clears the length', Assigned(List.Objects[1].Find('length')));
  Call('set_material', '{"material": "Silk", "fabric": "silk"}');
  List := TJSONArray(Answer.Find('materials'));
  AssertEquals('silk', List.Objects[1].Get('fabric', ''));
  AssertFalse('Main has none', Assigned(List.Objects[0].Find('fabric')));
  Call('set_material', '{"material": "Silk", "fabric": "none"}');
  AssertFalse('taken away', Assigned(TJSONArray(Answer.Find('materials')).Objects[1].Find('fabric')));
  Call('add_material', '{"name": "Shell", "fabric": "denim"}');
  AssertEquals('added with one', 'denim', TJSONArray(Answer.Find('materials')).Objects[2].Get('fabric', ''));
  Call('undo');
  Call('delete_material', '{"material": "Silk"}');
  AssertEquals(1, TJSONArray(Answer.Find('materials')).Count);
  Call('undo');
  Call('list_materials');
  AssertEquals('undo brings it back', 2, TJSONArray(Answer.Find('materials')).Count);
end;

procedure TTestAPI.TestMaterialRefusals;
begin
  OpenTestPattern;
  Call('delete_material', '{"material": "Main"}');
  AssertEquals(rsPatternLastMaterial, ErrorText);
  Call('add_material', '{"name": "Main"}');
  AssertEquals(Format(rsPatternMaterialTaken, ['Main']), ErrorText);
  Call('add_material', '{"color": "blue"}');
  AssertEquals(Format(rsPatternMaterialBadColor, ['blue']), ErrorText);
  Call('rename_material', '{"material": "Nothing", "name": "X"}');
  AssertEquals(Format(rsApiNoMaterial, ['Nothing']), ErrorText);
  Call('set_material', '{"material": "Main", "length": 500}');
  AssertEquals(rsMaterialLengthWithoutWidth, ErrorText);
  // A number given as text names the parameter, not the last refusal
  Call('set_material', '{"material": "Main", "width": "150"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  AssertEquals(Format(rsApiMissingParam, ['width']), ErrorText);
  Call('set_material', '{"material": "Main", "width": 1500, "length": "2m"}');
  AssertEquals(Format(rsApiMissingParam, ['length']), ErrorText);
  Call('set_material', '{"material": "Main", "allowance": "10"}');
  AssertEquals(Format(rsApiMissingParam, ['allowance']), ErrorText);
end;

// list_materials gives the untouched Main ID 0, as it has none yet; that ID
// names it until a change gives it one of its own
procedure TTestAPI.TestUntouchedMainById;
var
  List: TJSONArray;
  MainId: integer;
begin
  OpenTestPattern;
  Call('set_material', '{"material": 0, "fabric": "canvas"}');
  List := TJSONArray(Answer.Find('materials'));
  AssertEquals('canvas', List.Objects[0].Get('fabric', ''));
  MainId := List.Objects[0].Get('id', 0);
  AssertTrue('an ID of its own now', MainId > 0);
  Call('set_material', '{"material": 0, "fabric": "silk"}');
  AssertEquals('0 no longer names it', Format(rsApiNoMaterial, ['0']), ErrorText);
  Call('set_material', Format('{"material": %d, "fabric": "silk"}', [MainId]));
  AssertEquals('silk', TJSONArray(Answer.Find('materials')).Objects[0].Get('fabric', ''));
end;

procedure TTestAPI.TestFailedCallClosesChange;

  procedure CheckNotBusy;
  begin
    Call('add_point', '{"type": "freePoint", "x": 5, "y": 5}');
    AssertNull('A later edit is refused: ' + FReply.AsJSON, FReply.Find('error'));
    Call('undo');
  end;

begin
  AddSquare;
  Call('add_transform', '{"type": "rotate", "pivot": "A", "angle": 90, "sources": ["NoSuchPoint"]}');
  AssertTrue('The call is refused', ErrorCode <> 0);
  CheckNotBusy;
  Call('set_material', '{"material": "Main", "fill": "stripes"}');
  AssertTrue('The call is refused', ErrorCode <> 0);
  CheckNotBusy;
  Call('add_rectangle', '{"corner": "A", "width": 10, "height": 10, "role": "seamline"}');
  AssertTrue('The call is refused', ErrorCode <> 0);
  CheckNotBusy;
end;

procedure TTestAPI.TestPieceMaterialAndFill;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  AssertEquals('Main', Answer.Get('material', ''));
  Call('add_material', '{"name": "Lining"}');
  Call('set_piece_material', '{"name": "Front", "material": "Lining"}');
  AssertEquals('Lining', Answer.Get('material', ''));
  Call('set_piece_fill', '{"name": "Front", "color": "#123456", "style": "hatch"}');
  AssertEquals('#123456', Answer.Get('fillColor', ''));
  AssertEquals('hatch', Answer.Get('fillStyle', ''));
  Call('list_materials');
  AssertTrue(Pos('Lining: Front', Answer.Get('cutList', '')) > 0);
  Call('delete_material', '{"material": "Lining"}');
  AssertEquals(Format(rsPatternMaterialInUse, ['Lining', 'Front']), ErrorText);
  Call('set_piece_material', '{"name": "Front", "none": true}');
  AssertEquals('none', '', Answer.Get('material', ''));
  Call('set_piece_material', '{"name": "Front"}');
  AssertEquals(rsApiMaterialOrNone, ErrorText);
end;

procedure TTestAPI.TestOpenMissingFile;
begin
  Call('open', '{"path": "/no/such/file.sloper"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertTrue('names the file', Pos('file.sloper', ErrorText) > 0);
end;

procedure TTestAPI.TestListObjects;
var
  Point: TJSONObject;
begin
  OpenTestPattern;
  Point := ObjectNamed('B');
  AssertNotNull(Point);
  AssertEquals('type', 'offsetPoint', Point.Get('type', ''));
  AssertEquals('state', 'valid', Point.Get('state', ''));
  AssertNear('x', 210, Point.Get('x', 0.0));
  AssertEquals('formula with names', '@waist / 4 + #ease', FormulaOf(Point, 'length'));
  AssertEquals('variables too', 'ease', TJSONObject(TJSONArray(Answer.Find('variables'))[0]).Get('name', ''));
  AssertNear('line length', 210, ObjectNamed('Hem').Get('length', 0.0));
end;

procedure TTestAPI.TestGetObject;
begin
  OpenTestPattern;
  Call('get_object', '{"name": "B"}');
  AssertEquals('by name', 'B', Answer.Get('name', ''));
  Call('get_object', Format('{"id": %d}', [Answer.Get('id', 0)]));
  AssertEquals('by id', 'B', Answer.Get('name', ''));
  Call('get_object', '{"name": "ease"}');
  AssertEquals('a variable', 'variable', Answer.Get('type', ''));
end;

procedure TTestAPI.TestSetFormula;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "B", "field": "length", "formula": "@waist / 2"}');
  AssertNear('re-evaluated', 400, Answer.Get('x', 0.0));
  AssertEquals('stored', '@waist / 2', FormulaOf(Answer, 'length'));
  AssertTrue('the pattern changed', FServer.Document.Modified);
end;

procedure TTestAPI.TestSetFormulaRefusedSaysWhere;
var
  Data: TJSONObject;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "B", "field": "length", "formula": "1 + @chest"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Data := TJSONObject(TJSONObject(FReply.Find('error')).Find('data'));
  AssertNotNull('where', Data);
  AssertEquals('field', 'length', Data.Get('field', ''));
  AssertEquals('position', 5, Data.Get('position', 0));
  Call('get_object', '{"name": "B"}');
  AssertEquals('unchanged', '@waist / 4 + #ease', FormulaOf(Answer, 'length'));
  AssertFalse('left no change open', FServer.Document.ChangeOpen);
end;

procedure TTestAPI.TestSetFormulaOnVariable;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "ease", "field": "formula", "formula": "30"}');
  AssertNear('value', 30, Answer.Get('value', 0.0));
  AssertNear('what reads it follows', 230, ObjectNamed('B').Get('x', 0.0));
end;

procedure TTestAPI.TestCycleRefused;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "A", "field": "x", "formula": "B.x"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestRenameKeepsReferences;
begin
  OpenTestPattern;
  Call('rename', '{"name": "ease", "newName": "waist_ease"}');
  AssertEquals('waist_ease', Answer.Get('name', ''));
  AssertEquals('formulas follow', '@waist / 4 + #waist_ease', FormulaOf(ObjectNamed('B'), 'length'));
end;

procedure TTestAPI.TestRenameRefused;
begin
  OpenTestPattern;
  Call('rename', '{"name": "A", "newName": "B"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestDeleteRefusedWhileUsed;
begin
  OpenTestPattern;
  Call('delete', '{"name": "A"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertTrue('says what uses it', Pos('B', ErrorText) > 0);
  AssertNotNull(ObjectNamed('A'));
end;

procedure TTestAPI.TestCurveNodes;
begin
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": 100, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "R", "x": 60, "y": -50}');
  Call('add_edge', '{"type": "curve", "start": "P", "end": "Q", "angle1": 50, "length1": 40, "angle2": 130, "length2": 40, "name": "Arm"}');
  Call('insert_node', '{"name": "Arm", "position": 30}');
  AssertEquals('curvePath', Answer.Strings['type']);
  Call('insert_node', '{"name": "Arm", "point": "R"}');
  AssertEquals('Arm', Answer.Strings['name']);
  Call('insert_node', '{"name": "Arm", "point": "R"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('insert_node', '{"name": "Arm"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('insert_node', '{"name": "Arm", "point": "R", "position": 3}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('remove_node', '{"name": "Arm", "point": "R"}');
  AssertEquals('Arm', Answer.Strings['name']);
  Call('remove_node', '{"name": "Arm", "point": "P"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('remove_node', '{"name": "P", "point": "R"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestCornerNodes;
begin
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": 100, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "R", "x": 100, "y": 100}');
  Call('add_edge', '{"type": "curvePath", "name": "Arm", "nodes": [{"point": "P", "angle": 0, "lengthOut": 30}, ' +
    '{"point": "Q", "angleIn": 0, "angle": 270, "lengthIn": 30, "lengthOut": 30}, {"point": "R", "angle": 270, "lengthIn": 30}]}');
  AssertEquals('0', Answer.Objects['formulas'].Strings['node2.angleIn']);
  AssertEquals('the corner keeps its length', 200, Answer.Floats['length'], LOOSE_TOLERANCE);
  Call('set_corner_node', '{"name": "Arm", "point": "Q", "corner": false}');
  AssertFalse('smooth', Assigned(Answer.Objects['formulas'].Find('node2.angleIn')));
  Call('set_corner_node', '{"name": "Arm", "point": "Q", "corner": false}');
  AssertEquals('smooth already', RPC_REFUSED, ErrorCode);
  Call('set_corner_node', '{"name": "Arm", "point": "P", "corner": true}');
  AssertEquals('an end', RPC_REFUSED, ErrorCode);
  Call('set_corner_node', '{"name": "Arm", "point": "Q"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('set_corner_node', '{"name": "Arm", "point": "Q", "corner": true}');
  AssertEquals('starts as the angle', '270', Answer.Objects['formulas'].Strings['node2.angleIn']);
  Call('add_edge', '{"type": "curvePath", "nodes": [{"point": "P", "angle": 0, "angleIn": 5, "lengthOut": 30}, ' +
    '{"point": "Q", "angle": 270, "lengthIn": 30}]}');
  AssertFalse('no corner at an end', Assigned(Answer.Objects['formulas'].Find('node1.angleIn')));
end;

procedure TTestAPI.TestReplaceInOutline;
var
  Edges: TJSONArray;
  Top: string;
begin
  Call('add_point', '{"type": "freePoint", "name": "O", "x": 0, "y": 0}');
  Call('add_rectangle', '{"corner": "O", "width": 100, "height": 300, "role": "outline"}');
  Edges := TJSONArray(FReply.Find('result'));
  Top := IntToStr(Edges.Objects[0].Get('id', 0));
  Call('create_piece', '{"x": 50, "y": 150, "name": "Front"}');
  Call('add_notch', Format('{"name": "Front", "edge": %s, "position": 95}', [Top]));
  Call('add_edge', '{"type": "curve", "name": "NewTop", "start": "O", "end": "A", "angle1": -10, "length1": 30, "angle2": 190, "length2": 30}');
  AssertEquals('valid', Answer.Get('state', ''));
  Call('replace_in_outline', '{"name": "Front", "edges": []}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('replace_in_outline', '{"name": "Front", "edges": ["NewTop"]}');
  AssertEquals('valid', Answer.Get('state', ''));
  AssertEquals('[' + Top + ']', StringReplace(Answer.Find('replaced').AsJSON, ' ', '', [rfReplaceAll]));
  AssertEquals('nothing dropped', 0, Answer.Find('dropped').Count);
  Call('get_object', Format('{"id": %s}', [Top]));
  AssertEquals('the old edge is a guide', 'construction', Answer.Get('role', ''));
  Call('undo');
  Call('replace_in_outline', '{"name": "Front", "edges": ["NewTop"], "otherWay": true}');
  AssertEquals('the other three', 3, Answer.Find('replaced').Count);
end;

procedure TTestAPI.TestReconnectEdge;
begin
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": 10, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "R", "x": 20, "y": 0}');
  Call('add_edge', '{"type": "line", "start": "P", "end": "Q"}');
  Call('reconnect_edge', '{"name": "Line_P_Q", "end": "end", "point": "R"}');
  AssertEquals('Line_P_R', Answer.Strings['name']);
  Call('reconnect_edge', '{"name": "Line_P_R", "end": "start", "point": "R"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('reconnect_edge', '{"name": "P", "end": "start", "point": "R"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('reconnect_edge', '{"name": "Line_P_R", "point": "Q"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('reconnect_edge', '{"name": "Line_P_R", "end": "middle", "point": "Q"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('undo');
  AssertNotNull(ObjectNamed('Line_P_Q'));
end;

procedure TTestAPI.TestDeleteInUse;
begin
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 0, "y": 0}');
  Call('add_point', '{"type": "offsetPoint", "name": "Q", "base": "P", "mode": "cartesian", "dx": 5, "dy": 0}');
  Call('add_edge', '{"type": "line", "start": "P", "end": "Q"}');
  Call('delete', '{"name": "P", "inUse": "detach"}');
  AssertEquals('the point and its line', 2, Answer.Arrays['deleted'].Count);
  AssertEquals('P', Answer.Arrays['deleted'].Objects[0].Strings['name']);
  AssertEquals(1, Answer.Arrays['detached'].Count);
  AssertEquals('Q', Answer.Arrays['detached'].Objects[0].Strings['name']);
  Call('undo');
  Call('delete', '{"name": "P", "inUse": "delete"}');
  AssertEquals(3, Answer.Arrays['deleted'].Count);
  Call('add_point', '{"type": "freePoint", "name": "R", "x": 0, "y": 0}');
  Call('delete', '{"name": "R"}');
  AssertEquals('R', Answer.Arrays['deleted'].Objects[0].Strings['name']);
  Call('add_point', '{"type": "freePoint", "name": "S", "x": 0, "y": 0}');
  Call('delete', '{"name": "S", "inUse": "maybe"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestSetLocked;
begin
  OpenTestPattern;
  Call('set_locked', '{"name": "A", "locked": true}');
  AssertTrue('locked', Answer.Get('locked', False));
  Call('rename', '{"name": "A", "newName": "Start"}');
  AssertEquals('rename refused', RPC_REFUSED, ErrorCode);
  AssertTrue('says it is locked', Pos('locked', ErrorText) > 0);
  // B reads A but is not locked itself
  Call('set_formula', '{"name": "B", "field": "angle", "formula": "10"}');
  AssertEquals('10', FormulaOf(Answer, 'angle'));
  // The role has no check of its own; the document refuses it
  Call('set_locked', '{"name": "Hem", "locked": true}');
  Call('set_role', '{"name": "Hem", "role": "construction"}');
  AssertEquals('role refused', RPC_REFUSED, ErrorCode);
  AssertEquals('outline', ObjectNamed('Hem').Get('role', ''));
  Call('set_locked', '{"name": "A", "locked": false}');
  AssertFalse('unlocked', Answer.Get('locked', True));
  Call('set_formula', '{"name": "A", "field": "x", "formula": "5"}');
  AssertNotNull('editable again', FReply.Find('result'));
  Call('set_locked', '{"name": "ease", "locked": true}');
  AssertEquals('a variable cannot be locked', RPC_REFUSED, ErrorCode);
  Call('set_locked', '{"name": "A"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestDelete;
begin
  OpenTestPattern;
  Call('delete', '{"name": "Hem"}');
  AssertEquals(2, Answer.Get('objects', 0));
end;

procedure TTestAPI.TestUndoRedo;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "A", "field": "x", "formula": "5"}');
  Call('undo');
  AssertNear('undone', 0, ObjectNamed('A').Get('x', 99.0));
  Call('redo');
  AssertNear('redone', 5, ObjectNamed('A').Get('x', 99.0));
end;

procedure TTestAPI.TestNothingToUndo;
begin
  Call('undo');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(rsApiNothingToUndo, ErrorText);
  Call('redo');
  AssertEquals(rsApiNothingToRedo, ErrorText);
end;

procedure TTestAPI.TestCheckReportsProblems;
begin
  OpenTestPattern;
  Call('check');
  AssertEquals('clean', 0, TJSONArray(Answer.Find('problems')).Count);
  AssertNotNull('the full report', Answer.Find('report'));
  Call('set_formula', '{"name": "ease", "field": "formula", "formula": "1 / 0"}');
  Call('check');
  AssertEquals('one problem', 1, TJSONArray(Answer.Find('problems')).Count);
  AssertTrue('what it blocks is counted', Answer.Get('blocked', 0) > 0);
end;

procedure TTestAPI.TestEvaluate;
begin
  OpenTestPattern;
  Call('evaluate');
  AssertEquals(0, TJSONArray(Answer.Find('problems')).Count);
  AssertNull('no report', Answer.Find('report'));
end;

procedure TTestAPI.TestGetMeasurements;
begin
  OpenTestPattern;
  Call('get_measurements');
  AssertEquals('path', FSetPath, Answer.Get('path', ''));
  AssertEquals('waist', TJSONObject(TJSONArray(Answer.Find('measurements'))[0]).Get('key', ''));
end;

function TTestAPI.WindowWithFile: TJSONObject;
begin
  Result := TJSONObject.Create(['file', FPatternPath, 'selection', TJSONArray.Create]);
end;

procedure TTestAPI.TestOpenText;
begin
  Call('open', TextParams(FPatternPath));
  AssertEquals('objects', 3, Answer.Get('objects', 0));
  AssertEquals('no file', '', Answer.Get('path', 'x'));
  AssertEquals('the measurement file it names', ExtractFileName(FSetPath), Answer.Get('measurementsFile', ''));
  AssertFalse('not modified', Answer.Get('modified', True));
  Call('get_object', '{"name": "B"}');
  AssertTrue('no measurements yet', Answer.Get('state', '') <> 'valid');
  Call('use_measurements', TextParams(FSetPath));
  AssertEquals('still named the same', ExtractFileName(FSetPath), Answer.Get('measurementsFile', ''));
  AssertFalse('so not modified', Answer.Get('modified', True));
  Call('get_object', '{"name": "B"}');
  AssertEquals('worked out', 'valid', Answer.Get('state', ''));
  AssertNear('waist / 4 + ease', 210, Answer.Get('x', 0.0), EXACT_TOLERANCE);
end;

procedure TTestAPI.TestSaveText;
var
  Text: string;
begin
  Call('open', TextParams(FPatternPath));
  Call('set_formula', '{"name": "ease", "field": "formula", "formula": "20"}');
  Answer;
  Call('save', '{"text": true}');
  AssertFalse('counted as saved', Answer.Get('modified', True));
  Text := Answer.Get('text', '');
  AssertTrue('the measurement file kept', Pos('"' + ExtractFileName(FSetPath) + '"', Text) > 0);
  Call('open', '{"text": "' + StringToJSONString(Text) + '"}');
  Call('get_object', '{"name": "ease"}');
  AssertNear('the edit kept', 20, Answer.Get('value', 0.0), EXACT_TOLERANCE);
  AssertTrue('the file untouched', ReadTextFile(FPatternPath, Text, FAskedToWrite));
  AssertEquals('still ten', 0, Pos('"20"', Text));
end;

procedure TTestAPI.TestValidate;

  procedure CheckProblem(const Params, Problem: string);
  begin
    Call('validate', Params);
    AssertFalse('not valid: ' + Params, Answer.Get('valid', True));
    AssertEquals('one problem', 1, Answer.Arrays['problems'].Count);
    AssertEquals(Problem, Answer.Arrays['problems'].Strings[0]);
  end;

var
  Text, Err: string;
  Info: TFileFormatInfo;
begin
  AssertTrue(FindFileFormatInfo(FIT_VIEW_FORMAT, Info));
  Call('validate', '{"text": "' + StringToJSONString(Info.Example) + '"}');
  AssertTrue('the example', Answer.Get('valid', False));
  AssertNull('no problems', Answer.Find('problems'));
  // A pattern says its format too; given it, the text need not say
  AssertTrue(ReadTextFile(FPatternPath, Text, Err));
  Call('validate', '{"text": "' + StringToJSONString(Text) + '", "format": "pattern"}');
  AssertTrue('the pattern', Answer.Get('valid', False));
  CheckProblem('{"text": "{}"}', rsValidateNoFormat);
  CheckProblem('{"text": "' + StringToJSONString('{"format": "tour"}') + '"}', Format(rsValidateUnknownFormat, ['tour']));
  CheckProblem('{"text": "' + StringToJSONString(StringReplace(Info.Example, '"mm"', '"cm"', [])) + '"}',
    Format(rsFitViewUnits, ['cm']));
  Call('validate', '{}');
  AssertEquals('text is needed', RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestMeasurementsTextNotWritten;
var
  Before, After, Err: string;
begin
  AssertTrue(ReadTextFile(FSetPath, Before, Err));
  Call('open', TextParams(FPatternPath));
  Call('use_measurements', TextParams(FSetPath));
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  AssertEquals('refused', RPC_REFUSED, ErrorCode);
  AssertTrue(ReadTextFile(FSetPath, After, Err));
  AssertEquals('unchanged', Before, After);
end;

procedure TTestAPI.TestOpenNeedsPathOrText;
begin
  Call('open', '{}');
  AssertEquals('neither', RPC_INVALID_PARAMS, ErrorCode);
  Call('open', '{"path": "a.sloper", "text": "{}"}');
  AssertEquals('both', RPC_INVALID_PARAMS, ErrorCode);
  Call('open', '{"text": "{}", "measurements": "a.slm"}');
  AssertEquals('measurements come through use_measurements', RPC_INVALID_PARAMS, ErrorCode);
  Call('open', '{"text": "not json"}');
  AssertEquals('a bad file', RPC_REFUSED, ErrorCode);
  Call('use_measurements', '{}');
  AssertEquals('neither for measurements', RPC_INVALID_PARAMS, ErrorCode);
  Call('use_measurements', '{"text": "not json"}');
  AssertEquals('a bad set', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestUseMeasurementsFromFile;
begin
  Call('open', TextParams(FPatternPath));
  Call('use_measurements', PathParams(FSetPath));
  AssertEquals('the file', ExpandFileName(FSetPath), Answer.Get('measurements', ''));
  Call('get_object', '{"name": "B"}');
  AssertEquals('worked out', 'valid', Answer.Get('state', ''));
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  Answer;
end;

procedure TTestAPI.TestUseMeasurementsTextBesideFile;
begin
  OpenTestPattern;
  Call('use_measurements', StringReplace(TextParams(FSetPath), '{', '{"file": "sizes/other.slm", ', []));
  AssertEquals('recorded as given', 'sizes/other.slm', Answer.Get('measurementsFile', ''));
  AssertTrue('a new file is a change', Answer.Get('modified', False));
  AssertEquals('found beside the pattern', ExpandFileName(ConcatPaths([FFolder, 'sizes', 'other.slm'])),
    Answer.Get('measurements', ''));
end;

procedure TTestAPI.TestUseMeasurementsRefusedInWindow;
begin
  OpenTestPattern;
  FServer.OpensFiles := False;
  Call('use_measurements', TextParams(FSetPath));
  AssertEquals('text', RPC_REFUSED, ErrorCode);
  Call('use_measurements', PathParams(FSetPath));
  AssertEquals('path', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestFilesWithheld;
begin
  FServer.WithholdsFiles := True;
  OpenTestPattern;
  AssertEquals('the pattern by its name alone', ExtractFileName(FPatternPath), Answer.Get('path', ''));
  AssertEquals('the measurement file not at all', API_WITHHELD, Answer.Get('measurements', ''));
  AssertEquals('nor the name the pattern records', API_WITHHELD, Answer.Get('measurementsFile', ''));
  Call('get_measurements');
  AssertEquals(API_WITHHELD, Answer.Get('path', ''));
  Call('check');
  AssertEquals('report', API_WITHHELD, TJSONObject(Answer.Find('report')).Get('measurements', ''));
  FServer.OnWindowState := @WindowWithFile;
  Call('ui_state');
  AssertEquals('window', ExtractFileName(FPatternPath), Answer.Get('file', ''));
  FServer.OnConfirmWrite := @DeclineWrite;
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals('the window is still told where', ExpandFileName(FSetPath), FAskedToWrite);
  AssertEquals('the reason names no file', 0, Pos(ExtractFileName(FSetPath), ErrorText));
end;

procedure TTestAPI.TestMeasurementsWithheld;
var
  Before, After, Err: string;
begin
  FServer.SharesMeasurements := False;
  OpenTestPattern;
  AssertTrue(Err, ReadTextFile(FSetPath, Before, Err));
  Call('get_measurements');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(rsApiMeasurementsWithheld, ErrorText);
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertTrue(Err, ReadTextFile(FSetPath, After, Err));
  AssertEquals('the file is not written', Before, After);
  Call('missing_measurements');
  AssertEquals('only keys, so still answered', 0, TJSONArray(Answer.Find('missing')).Count);
end;

function TTestAPI.DeclineRead(const Path: string): boolean;
begin
  FAskedToRead := Path;
  Result := False;
end;

procedure TTestAPI.TestReadAsks;
begin
  OpenTestPattern;
  FServer.WithholdsFiles := True;
  FServer.OnConfirmRead := @DeclineRead;
  Call('import_variables', Format('{"path": %s}', [AsJSONString(FPatternPath)]));
  AssertEquals('import', RPC_REFUSED, ErrorCode);
  AssertEquals(ExpandFileName(FPatternPath), FAskedToRead);
  AssertEquals(Format(rsApiReadDeclined, [ExtractFileName(FPatternPath)]), ErrorText);
  AssertFalse('no change open', FServer.Document.ChangeOpen);
  FAskedToRead := '';
  Call('export', Format('{"layout": %s, "path": %s}', [AsJSONString(ConcatPaths([FFolder, 'a.slayout'])),
    AsJSONString(ConcatPaths([FFolder, 'a.pdf']))]));
  AssertEquals('export', RPC_REFUSED, ErrorCode);
  AssertEquals(ExpandFileName(ConcatPaths([FFolder, 'a.slayout'])), FAskedToRead);
end;

procedure TTestAPI.TestUnreadableFileNotQuoted;
var
  Notes, Err: string;
begin
  OpenTestPattern;
  FServer.WithholdsFiles := True;
  Notes := ConcatPaths([FFolder, 'notes.txt']);
  try
    AssertTrue(WriteTextFile(Notes, 'SECRET_TOKEN=abc', Err));
    Call('import_variables', Format('{"path": %s}', [AsJSONString(Notes)]));
    AssertEquals(RPC_REFUSED, ErrorCode);
    AssertEquals(Format(rsApiNotReadable, ['notes.txt']), ErrorText);
    Call('export', Format('{"layout": %s, "path": %s}', [AsJSONString(Notes), AsJSONString(ConcatPaths([FFolder, 'a.pdf']))]));
    AssertEquals(RPC_REFUSED, ErrorCode);
    AssertEquals(Format(rsApiNotReadable, ['notes.txt']), ErrorText);
  finally
    DeleteFile(Notes);
  end;
end;

procedure TTestAPI.TestWriteOutsideAsksFirst;
var
  Folder, Target, Err: string;
begin
  OpenTestPattern;
  FServer.OnConfirmWrite := @DeclineWrite;
  Folder := ConcatPaths([FFolder, 'other']);
  Target := ConcatPaths([Folder, 'notes.sloper']);
  AssertTrue(ForceDirectories(Folder));
  try
    AssertTrue(WriteTextFile(Target, 'Not a pattern', Err));
    Call('save', Format('{"path": %s}', [AsJSONString(Target)]));
    AssertEquals(ExpandFileName(Target), FAskedToWrite);
    AssertEquals('nothing said of the file', Format(rsApiWriteDeclined, [Target]), ErrorText);
    AssertTrue(DeleteFile(Target));
    Target := ConcatPaths([Folder, 'a.pdf']);
    AssertTrue(WriteTextFile(Target, 'An export', Err));
    Call('export', Format('{"layout": "a.slayout", "path": %s}', [AsJSONString(Target)]));
    AssertEquals(ExpandFileName(Target), FAskedToWrite);
    AssertEquals(Format(rsApiWriteDeclined, [Target]), ErrorText);
  finally
    DeleteFile(Target);
    RemoveDir(Folder);
  end;
end;

procedure TTestAPI.TestWriteQuestion;
var
  Another, Err: string;
begin
  AssertTrue('never saved', WriteQuestion(FServer.Document, FPatternPath) = fqOutside);
  OpenTestPattern;
  Another := ConcatPaths([FFolder, 'another.sloper']);
  AssertTrue('the pattern', WriteQuestion(FServer.Document, FPatternPath) = fqNone);
  AssertTrue('its measurements', WriteQuestion(FServer.Document, FSetPath) = fqNone);
  AssertTrue('a new file', WriteQuestion(FServer.Document, Another) = fqNone);
  try
    AssertTrue(WriteTextFile(Another, '{}', Err));
    AssertTrue('a file there', WriteQuestion(FServer.Document, Another) = fqReplace);
  finally
    DeleteFile(Another);
  end;
  AssertTrue('a folder up', WriteQuestion(FServer.Document, ConcatPaths([FFolder, '..', 'a.sloper'])) = fqOutside);
  AssertTrue('a network share', WriteQuestion(FServer.Document, PathDelim + PathDelim + ConcatPaths(['host', 'share', 'a.sloper'])) = fqOutside);
end;

function TTestAPI.DeclineWrite(const Path: string): boolean;
begin
  FAskedToWrite := Path;
  Result := False;
end;

procedure TTestAPI.TestSetMeasurementAsksToWrite;
var
  Before, After, Err: string;
begin
  OpenTestPattern;
  AssertTrue(Err, ReadTextFile(FSetPath, Before, Err));
  FServer.OnConfirmWrite := @DeclineWrite;
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(ExpandFileName(FSetPath), FAskedToWrite);
  AssertTrue(Err, ReadTextFile(FSetPath, After, Err));
  AssertEquals('the file is not written', Before, After);
  AssertNear('the pattern keeps the old value', 210, ObjectNamed('B').Get('x', 0.0));
end;

procedure TTestAPI.TestSetMeasurement;
begin
  OpenTestPattern;
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  AssertNear('old', 800, Answer.Get('oldValue', 0.0));
  AssertFalse('not added', Answer.Get('added', True));
  AssertNear('pattern follows', 260, ObjectNamed('B').Get('x', 0.0));
  AssertFalse('the pattern itself did not change', FServer.Document.Modified);
  Call('set_measurement', '{"key": "chest", "value": 900}');
  AssertTrue('added', Answer.Get('added', False));
  Call('set_measurement', '{"key": "2 bad", "value": 1}');
  AssertEquals(RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.WriteTable;
var
  Table: TMeasurementSet;
  Err: string;
begin
  Table := TMeasurementSet.Create;
  try
    AssertTrue(Err, Table.LoadFromText('{"format": "measurements", "version": 1, "sizes": ["S", "M"], ' +
      '"measurements": [{"key": "waist", "values": [700, null]}]}', Err));
    AssertTrue(Err, Table.SaveToFile(FSetPath, Err));
  finally
    FreeAndNil(Table);
  end;
end;

procedure TTestAPI.TestSizesInGetMeasurements;
begin
  WriteTable;
  OpenTestPattern;
  Call('get_measurements');
  AssertEquals('the first until another is chosen', 'S', Answer.Get('size', ''));
  AssertEquals(2, TJSONArray(Answer.Find('sizes')).Count);
end;

// skirt.sm2d, and the sam.smis it names, in the test folder
procedure TTestAPI.WriteSeamlyFiles;
var
  Err: string;
begin
  if not WriteTextFile(InFolder('skirt.sm2d'), SEAMLY_PATTERN, Err) or not WriteTextFile(InFolder('sam.smis'), SEAMLY_SET, Err) then
    Fail(Err);
end;

function TTestAPI.InFolder(const FileName: string): string;
begin
  Result := ConcatPaths([FFolder, FileName]);
end;

procedure TTestAPI.TestImportPattern;
var
  Report: TJSONObject;
begin
  WriteSeamlyFiles;
  Call('import_pattern', PathParams(InFolder('skirt.sm2d')));
  AssertEquals('no file yet', '', Answer.Get('path', 'x'));
  AssertTrue('so not saved', Answer.Get('modified', False));
  AssertEquals('cm', Answer.Get('units', ''));
  AssertEquals('sam.slm', Answer.Get('measurementsFile', ''));
  Report := Answer.Objects['report'];
  AssertEquals('people/sam.smis', Report.Get('measurementFile', ''));
  AssertEquals(2, Report.Arrays['renamed'].Count);
  AssertEquals(1, Report.Arrays['leftOut'].Count);
  AssertEquals(0, Report.Arrays['missing'].Count);
  AssertEquals(0, Report.Arrays['problems'].Count);
  AssertNear('a quarter of the waist', 200, ObjectNamed('Sh').Get('x', 0.0));
  AssertFalse('nothing written yet', FileExists(InFolder('sam.slm')));
  Call('save', PathParams(InFolder('skirt.sloper')));
  AssertTrue('its measurements with it', FileExists(InFolder('sam.slm')));
  Call('open', PathParams(InFolder('skirt.sloper')));
  AssertNear('found again', 200, ObjectNamed('Sh').Get('x', 0.0));
end;

// Importing again does not use what the user may have changed since unasked
procedure TTestAPI.TestImportPatternSavedAgain;

  procedure Save(const Measurements: string);
  begin
    Call('import_pattern', PathParams(InFolder('skirt.sm2d')));
    Call('save', Format('{"path": %s%s}', [AsJSONString(InFolder('skirt.sloper')), Measurements]));
  end;

begin
  WriteSeamlyFiles;
  Save('');
  Save('');
  AssertEquals('the same measurements', 'sam.slm', Answer.Get('measurementsFile', ''));
  Call('set_measurement', '{"key": "waist_circumference", "value": 1000}');
  Save('');
  AssertEquals('refused', RPC_REFUSED, ErrorCode);
  Save(', "measurements": "there"');
  AssertEquals('sam.slm', Answer.Get('measurementsFile', ''));
  AssertNear('a quarter of theirs', 250, ObjectNamed('Sh').Get('x', 0.0));
  Save(', "measurements": "new"');
  AssertEquals('sam2.slm', Answer.Get('measurementsFile', ''));
  AssertNear('a quarter of its own', 200, ObjectNamed('Sh').Get('x', 0.0));
end;

procedure TTestAPI.TestImportPatternMeasurements;
var
  Err: string;
begin
  WriteSeamlyFiles;
  AssertTrue(DeleteFile(InFolder('sam.smis')));
  Call('import_pattern', PathParams(InFolder('skirt.sm2d')));
  AssertEquals('waist_circumference', Answer.Objects['report'].Arrays['missing'].Strings[0]);
  // One of ours, which is read from where it is
  if not WriteTextFile(InFolder('mine.slm'), '{"format": "measurements", "version": 1, "name": "Me", "measurements": ' +
    '[{"key": "waist_circumference", "value": 1000}]}', Err) then
    Fail(Err);
  Call('import_pattern', Format('{"path": %s, "measurements": %s}', [AsJSONString(InFolder('skirt.sm2d')), AsJSONString(InFolder('mine.slm'))]));
  AssertEquals(ExpandFileName(InFolder('mine.slm')), Answer.Get('measurements', ''));
  AssertNear('a quarter of the waist', 250, ObjectNamed('Sh').Get('x', 0.0));
  // One beside the pattern that cannot be read is said, and the pattern is still made
  if not WriteTextFile(InFolder('sam.smis'), 'nothing', Err) then
    Fail(Err);
  Call('import_pattern', PathParams(InFolder('skirt.sm2d')));
  AssertTrue(Answer.Get('measurementError', '') <> '');
  AssertEquals(2, Answer.Get('objects', 0));
end;

procedure TTestAPI.TestImportPatternSize;
var
  Err: string;
begin
  WriteSeamlyFiles;
  if not WriteTextFile(InFolder('sizes.smms'), '<smms><version>0.4.5</version><unit>cm</unit><size base="50"/><height base="176"/>' +
    '<body-measurements><m name="waist_circ" base="80" size_increase="4" height_increase="0"/></body-measurements></smms>', Err) then
    Fail(Err);
  Call('import_pattern', Format('{"path": %s, "measurements": %s, "size": "52"}', [AsJSONString(InFolder('skirt.sm2d')), AsJSONString(InFolder('sizes.smms'))]));
  AssertTrue('its heights are said', Answer.Objects['report'].Arrays['measurementNotes'].Count > 0);
  AssertNear('a quarter of 84 cm', 210, ObjectNamed('Sh').Get('x', 0.0));
  Call('import_pattern', Format('{"path": %s, "measurements": %s, "size": "53"}', [AsJSONString(InFolder('skirt.sm2d')), AsJSONString(InFolder('sizes.smms'))]));
  AssertEquals('no such size', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestImportPatternText;
begin
  Call('import_pattern', Format('{"text": %s}', [AsJSONString(SEAMLY_PATTERN)]));
  AssertEquals(2, Answer.Get('objects', 0));
  AssertEquals('waist_circumference', Answer.Objects['report'].Arrays['missing'].Strings[0]);
end;

// The pattern open stays as it was
procedure TTestAPI.TestImportPatternRefused;
begin
  WriteSeamlyFiles;
  Call('open', PathParams(FPatternPath));
  Call('import_pattern', '{}');
  AssertEquals('neither', RPC_INVALID_PARAMS, ErrorCode);
  Call('import_pattern', '{"path": "a.sm2d", "text": "<pattern/>"}');
  AssertEquals('both', RPC_INVALID_PARAMS, ErrorCode);
  Call('import_pattern', '{"text": "<pattern/>"}');
  AssertEquals('not a pattern', RPC_REFUSED, ErrorCode);
  Call('import_pattern', PathParams(InFolder('none.sm2d')));
  AssertEquals('no such file', RPC_REFUSED, ErrorCode);
  Call('import_pattern', Format('{"path": %s, "measurements": %s}', [AsJSONString(InFolder('skirt.sm2d')), AsJSONString(InFolder('none.slm'))]));
  AssertEquals('no such measurements', RPC_REFUSED, ErrorCode);
  AssertEquals('still open', ExpandFileName(FPatternPath), FServer.Document.FileName);
end;

procedure TTestAPI.TestOpenWithASize;
begin
  WriteTable;
  Call('open', '{"path": "' + StringToJSONString(FPatternPath) + '", "size": "M"}');
  Call('get_measurements');
  AssertEquals('M', Answer.Get('size', ''));
  AssertTrue('no value there', TJSONObject(TJSONArray(Answer.Find('measurements'))[0]).Find('value').IsNull);
end;

procedure TTestAPI.TestSetMeasurementInASize;
begin
  WriteTable;
  OpenTestPattern;
  Call('set_measurement', '{"key": "waist", "value": 800, "size": "M"}');
  Call('get_measurements');
  AssertEquals('M', Answer.Get('size', ''));
  AssertNear('that size', 800, TJSONObject(TJSONArray(Answer.Find('measurements'))[0]).Get('value', 0.0));
end;

procedure TTestAPI.TestUnknownSizeRefused;
begin
  WriteTable;
  OpenTestPattern;
  Call('set_measurement', '{"key": "waist", "value": 800, "size": "XL"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(Format(rsMeasurementUnknownSize, ['XL']), ErrorText);
end;

procedure TTestAPI.TestAddBetweenPoint;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "0", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "100", "y": "0"}');
  Call('add_point', '{"type": "betweenPoint", "name": "R", "a": "P", "b": "Q", "mode": "ratio", "value": "0.25"}');
  AssertNear('x', 25, ObjectNamed('R').Get('x', 0.0));
end;

procedure TTestAPI.TestArrangeAligns;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "70", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "10", "y": "5"}');
  Call('arrange', '{"action": "alignVertical", "points": ["P", "Q"], "reference": "P"}');
  AssertEquals('Q', TJSONArray(Answer.Find('changed')).Strings[0]);
  AssertNear('x', 70, ObjectNamed('Q').Get('x', 0.0));
  AssertTrue(FServer.Document.CanUndo);
end;

procedure TTestAPI.TestArrangeLeavesFormulasUnlessTold;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "70", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "10 + 5", "y": "5"}');
  Call('arrange', '{"action": "alignVertical", "points": ["P", "Q"], "reference": "P"}');
  AssertEquals('Q', TJSONArray(Answer.Find('asked')).Strings[0]);
  AssertNear('left', 15, ObjectNamed('Q').Get('x', 0.0));
  Call('arrange', '{"action": "alignVertical", "points": ["P", "Q"], "reference": "P", "replace": ["Q"]}');
  AssertNear('replaced', 70, ObjectNamed('Q').Get('x', 0.0));
end;

// The document refuses moving a locked point, and nothing is changed
procedure TTestAPI.TestArrangeRefusedForLockedPoint;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "70", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "10", "y": "5"}');
  Call('set_locked', '{"name": "Q", "locked": true}');
  Call('arrange', '{"action": "alignVertical", "points": ["P", "Q"], "reference": "P"}');
  AssertEquals('refused', RPC_REFUSED, ErrorCode);
  AssertEquals(Format(rsPatternLocked, ['Q']), ErrorText);
  AssertNear('not moved', 10, ObjectNamed('Q').Get('x', 0.0));
end;

procedure TTestAPI.TestChangeOverAFileLimitRefused;
begin
  OpenTestPattern;
  Call('add_variable', '{"name": "' + StringOfChar('v', 65) + '", "formula": "1"}');
  AssertEquals('name', RPC_REFUSED, ErrorCode);
  AssertEquals('The name has 65 characters; the most is 64', ErrorText);
  Call('add_variable', '{"name": "extra", "formula": "1", "description": "' + StringOfChar('d', 501) + '"}');
  AssertEquals('description', RPC_REFUSED, ErrorCode);
  // Named by its place among the pattern's variables
  AssertTrue(ErrorText, ErrorText.StartsWith('The member variables['));
  AssertTrue(ErrorText, ErrorText.EndsWith('].description has 501 characters; the most is 500'));
  AssertFalse('nothing added', FServer.Document.CanUndo);
end;

procedure TTestAPI.TestAddRepeat;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "0", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "300", "y": "0"}');
  Call('add_repeat', '{"name": "Btn", "a": "P", "b": "Q", "count": "4", "ends": "include"}');
  AssertEquals('Btn', Answer.Get('name', ''));
  Call('get_object', '{"name": "Btn[3]"}');
  AssertNear('x', 200, Answer.Get('x', 0.0));
  AssertTrue(FServer.Document.CanUndo);
end;

procedure TTestAPI.TestRepeatPointAsAnInput;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "0", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "300", "y": "0"}');
  Call('add_repeat', '{"name": "Btn", "a": "P", "b": "Q", "count": "4", "ends": "include"}');
  Call('add_point', '{"type": "betweenPoint", "name": "R", "a": "Btn[2]", "b": "Q", "mode": "ratio", "value": "0.5"}');
  AssertNear('x', 200, ObjectNamed('R').Get('x', 0.0));
end;

procedure TTestAPI.TestRepeatPointUsedInsideTheChange;
var
  Before: string;
begin
  OpenTestPattern;
  Call('add_point', '{"type": "freePoint", "name": "P", "x": "0", "y": "0"}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": "300", "y": "0"}');
  Call('add_repeat', '{"name": "Btn", "a": "P", "b": "Q", "count": "4", "ends": "include"}');
  Before := SavePatternToText(FServer.Document.Pattern, False);
  Call('add_edge', '{"type": "line", "start": "Btn[2]", "end": "Typo"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals('a failed call changes nothing', Before, SavePatternToText(FServer.Document.Pattern, False));
  Call('add_edge', '{"type": "line", "start": "Btn[2]", "end": "Q"}');
  AssertNull('the edge is added: ' + FReply.AsJSON, FReply.Find('error'));
  Call('undo');
  AssertEquals('undo takes the ID back', Before, SavePatternToText(FServer.Document.Pattern, False));
  Call('copy_objects', '{"objects": ["Btn[2]", "Q"]}');
  AssertTrue('copied: ' + FReply.AsJSON, Answer.Get('fragment', '') <> '');
  AssertEquals('copying changes nothing', Before, SavePatternToText(FServer.Document.Pattern, False));
end;

procedure TTestAPI.TestUnknownIdInputRefused;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  Call('set_edge_allowance', '{"name": "Front", "edge": 99999, "allowance": 5}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(Format(rsApiUnknownId, [99999]), ErrorText);
  Call('add_edge', '{"type": "offsetEdge", "edge": "Line_A_B", "distance": 5, "side": "inside", "piece": 99999}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(Format(rsApiUnknownId, [99999]), ErrorText);
  Call('add_point', '{"type": "offsetPoint", "base": 99999, "mode": "cartesian", "dx": 1, "dy": 1}');
  AssertEquals(Format(rsApiUnknownId, [99999]), ErrorText);
end;

procedure TTestAPI.TestUnknownTypeListsAllTypes;
begin
  Call('add_point', '{"type": "midPoint"}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  AssertEquals(Format(rsApiUnknownType, ['midPoint', 'freePoint, offsetPoint, alongEdgePoint, betweenPoint, intersectPoint, ' +
    'circleEdgePoint, circleCirclePoint, projectPoint']), ErrorText);
  Call('add_edge', '{"type": "spline"}');
  AssertEquals(Format(rsApiUnknownType, ['spline', 'line, curve, curvePath, circle, arc, offsetEdge']), ErrorText);
end;

procedure TTestAPI.TestArrangeRefused;
begin
  OpenTestPattern;
  Call('arrange', '{"action": "distribute", "points": ["A"]}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(rsArrangeTooFewToDistribute, ErrorText);
end;

procedure TTestAPI.TestMissingMeasurements;
var
  Item: TJSONObject;
begin
  OpenTestPattern;
  Call('missing_measurements');
  AssertEquals('all there', 0, TJSONArray(Answer.Find('missing')).Count);
  WriteTable;
  Call('open', '{"path": "' + StringToJSONString(FPatternPath) + '", "size": "M"}');
  Call('missing_measurements');
  AssertEquals(1, TJSONArray(Answer.Find('missing')).Count);
  Item := TJSONObject(TJSONArray(Answer.Find('missing'))[0]);
  AssertEquals('waist', Item.Get('key', ''));
  AssertEquals('M', TJSONArray(Item.Find('sizes')).Strings[0]);
end;

procedure TTestAPI.TestSetMeasurementKeepsDescription;
begin
  OpenTestPattern;
  Call('set_measurement', '{"key": "waist", "value": 1000}');
  Call('get_measurements');
  AssertEquals('Round the waist', TJSONObject(TJSONArray(Answer.Find('measurements'))[0]).Get('description', ''));
end;

procedure TTestAPI.TestSave;
var
  Copy: TPattern;
  Err: string;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "A", "field": "x", "formula": "5"}');
  Call('save', PathParams(FCopyPath));
  AssertFalse('saved', Answer.Get('modified', True));
  Copy := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromFile(Copy, FCopyPath, Err));
    AssertEquals('5', Copy.FormulaText(Copy.FindObject('A'), 'x'));
  finally
    FreeAndNil(Copy);
  end;
end;

procedure TTestAPI.TestSaveNeedsAPath;
begin
  Call('save');
  AssertEquals(RPC_REFUSED, ErrorCode);
  AssertEquals(rsApiNoFileName, ErrorText);
end;

// A client may be steered by text in a shared pattern, so save writes only
// pattern files and never replaces another kind of file
procedure TTestAPI.TestSaveReplacesOnlyPatterns;

  procedure AssertRefused(const FileName, Msg: string);
  var
    Path, Text, Err: string;
  begin
    Path := ConcatPaths([FFolder, FileName]);
    AssertTrue(Err, WriteTextFile(Path, '{"format": "layout", "version": 1}', Err));
    try
      Call('save', PathParams(Path));
      AssertEquals(FileName, RPC_REFUSED, ErrorCode);
      AssertEquals(FileName, Format(Msg, [FileName]), ErrorText);
      AssertTrue(Err, ReadTextFile(Path, Text, Err));
      AssertEquals(FileName + ' kept', '{"format": "layout", "version": 1}', Text);
    finally
      DeleteFile(Path);
    end;
  end;

begin
  OpenTestPattern;
  AssertRefused('notes.txt', rsApiSaveExtension);
  AssertRefused('layout.sloper', rsApiNotAPattern);
  Call('save', PathParams(ConcatPaths([FFolder, 'nothing.json'])));
  AssertEquals('a new file needs the extension', RPC_REFUSED, ErrorCode);
  AssertFalse(FileExists(ConcatPaths([FFolder, 'nothing.json'])));
  Call('save', PathParams(ChangeFileExt(FCopyPath, '.SLOPER')));
  Answer;
  DeleteFile(ChangeFileExt(FCopyPath, '.SLOPER'));
  Call('save', PathParams(FPatternPath));
  AssertFalse('a pattern is replaced', Answer.Get('modified', True));
end;

procedure TTestAPI.TestBadJSON;
begin
  Keep(FServer.HandleLine('{nope'));
  AssertEquals(RPC_PARSE_ERROR, ErrorCode);
  AssertTrue('id is null', FReply.Find('id').JSONType = jtNull);
end;

procedure TTestAPI.TestNotARequest;
begin
  Keep(FServer.HandleLine('{"id": 7}'));
  AssertEquals(RPC_INVALID_REQUEST, ErrorCode);
  AssertEquals('id kept', 7, FReply.Get('id', 0));
end;

procedure TTestAPI.TestUnknownMethod;
begin
  Call('fly');
  AssertEquals(RPC_METHOD_NOT_FOUND, ErrorCode);
end;

procedure TTestAPI.TestMissingParam;
begin
  Call('open');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestParamsMustBeAnObject;
begin
  Call('open', '[1]');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestNotificationGetsNoReply;
begin
  AssertEquals('', FServer.HandleLine('{"jsonrpc": "2.0", "method": "evaluate"}'));
  // Not even when it fails: an MCP client sends notifications the API does not know
  AssertEquals('unknown method', '', FServer.HandleLine('{"jsonrpc": "2.0", "method": "notifications/initialized"}'));
  AssertEquals('refused', '', FServer.HandleLine('{"jsonrpc": "2.0", "method": "get_object", "params": {"name": "nothing"}}'));
  // Nor when it is malformed: serve --connect reads no reply to a line without
  // an id, so one sent would be taken as the answer to the next request
  AssertEquals('params not an object', '', FServer.HandleLine('{"jsonrpc": "2.0", "method": "render", "params": [1]}'));
  AssertEquals('no method', '', FServer.HandleLine('{"jsonrpc": "2.0", "params": {}}'));
end;

procedure TTestAPI.TestIdIsEchoed;
begin
  Keep(FServer.HandleLine('{"jsonrpc": "2.0", "id": "abc", "method": "evaluate"}'));
  AssertEquals('abc', FReply.Get('id', ''));
  AssertEquals('2.0', FReply.Get('jsonrpc', ''));
end;

procedure TTestAPI.TestReplyIsOneLine;
begin
  OpenTestPattern;
  AssertEquals(0, Pos(#10, FServer.HandleLine('{"jsonrpc": "2.0", "id": 1, "method": "check"}')));
end;

procedure TTestAPI.TestUnknownTarget;
begin
  Call('get_object', '{"id": 999}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('get_object', '{"name": "Nothing"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('get_object');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestRender;
var
  Svg: string;
begin
  OpenTestPattern;
  Call('render');
  AssertEquals('svg', Answer.Get('format', ''));
  Svg := Answer.Get('svg', '');
  AssertTrue('an svg', Pos('<svg', Svg) = 1);
  AssertTrue('has the point', Pos('data-name="B"', Svg) > 0);
  AssertTrue('no labels by default', Pos('<text', Svg) = 0);
end;

procedure TTestAPI.TestRenderLabelsAndRegion;
var
  Svg: string;
begin
  OpenTestPattern;
  Call('render', '{"labels": true, "region": {"minX": 0, "minY": -10, "maxX": 50, "maxY": 10}}');
  Svg := Answer.Get('svg', '');
  AssertTrue('labels', Pos('>B</text>', Svg) > 0);
  AssertTrue('region', Pos('viewBox="0 -10 50 20"', Svg) > 0);
end;

procedure TTestAPI.TestRenderHidesRoles;
begin
  AddSquare;
  Call('add_edge', '{"type": "line", "start": "A", "end": "C", "role": "stitch", "name": "Diagonal"}');
  Call('render');
  AssertTrue('shown', Pos('data-name="Diagonal"', Answer.Get('svg', '')) > 0);
  Call('render', '{"hiddenRoles": ["stitch"]}');
  AssertEquals('hidden', 0, Pos('data-name="Diagonal"', Answer.Get('svg', '')));
  Call('render', '{"hiddenRoles": ["seam"]}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestAPI.TestRenderFollowsEdits;
begin
  OpenTestPattern;
  Call('set_formula', '{"name": "B", "field": "length", "formula": "300"}');
  Call('render');
  AssertTrue('drawn where it now is', Pos('cx="300"', Answer.Get('svg', '')) > 0);
end;

procedure TTestAPI.TestRenderRefusals;
begin
  Call('render', '{"format": "jpeg"}');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('render', '{"format": "png", "width": 3}');
  AssertEquals('too narrow', RPC_REFUSED, ErrorCode);
  Call('render', '{"format": "png", "width": 100000}');
  AssertEquals('too wide', RPC_REFUSED, ErrorCode);
  Call('render', '{"region": {"minX": 5, "minY": 0, "maxX": 1, "maxY": 1}}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('render', '{"region": 3}');
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

// The PNG comes as base64, PNG_MIN_WIDTH to PNG_MAX_WIDTH pixels across
procedure TTestAPI.TestRenderPng;
var
  Png: string;
begin
  OpenTestPattern;
  Call('render', '{"format": "png", "width": 400, "labels": true}');
  AssertEquals('png', Answer.Get('format', ''));
  AssertEquals(400, Answer.Get('width', 0));
  Png := DecodeStringBase64(Answer.Get('png', ''));
  AssertEquals('a PNG file', #137'PNG', Copy(Png, 1, 4));
  AssertEquals('as wide as asked', 400, BEtoN(PLongWord(@Png[17])^));
end;

procedure TTestAPI.TestRenderGarment;
var
  Png: string;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Flap"}');
  Call('render', '{"garment": true}');
  AssertTrue('svg', Pos('<svg', Answer.Get('svg', '')) = 1);
  AssertTrue('the piece', Pos('data-piece="Flap"', Answer.Get('svg', '')) > 0);
  Call('render', '{"garment": true, "material": "Main"}');
  AssertTrue('of its material', Pos('data-piece="Flap"', Answer.Get('svg', '')) > 0);
  Call('render', '{"garment": true, "material": "Nothing"}');
  AssertTrue('refused', Assigned(FReply.Find('error')));
  Call('render', '{"garment": true, "format": "png", "width": 300}');
  Png := DecodeStringBase64(Answer.Get('png', ''));
  AssertEquals('a PNG file', #137'PNG', Copy(Png, 1, 4));
  AssertEquals('as wide as asked', 300, BEtoN(PLongWord(@Png[17])^));
end;

procedure TTestAPI.TestRenderWithoutParams;
begin
  Keep(FServer.HandleLine('{"jsonrpc": "2.0", "id": 1, "method": "render"}'));
  AssertTrue(Pos('<svg', Answer.Get('svg', '')) = 1);
end;

procedure TTestAPI.TestBuildFromNothing;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  AssertEquals('A', Answer.Get('name', ''));
  Call('add_point', '{"type": "offsetPoint", "name": "B", "base": "A", "length": 100, "angle": 0}');
  AssertNear('placed', 100, Answer.Get('x', 0.0));
  Call('add_edge', '{"type": "line", "start": "A", "end": "B", "role": "outline"}');
  AssertEquals('derived name', 'Line_A_B', Answer.Get('name', ''));
  AssertNear('length', 100, Answer.Get('length', 0.0));
  Call('render');
  AssertTrue('drawn', Pos('Line_A_B', Answer.Get('svg', '')) > 0);
end;

procedure TTestAPI.TestEveryPointType;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": "0", "y": "0"}');
  Call('add_point', '{"type": "offsetPoint", "name": "B", "base": "A", "mode": "cartesian", "dx": 100, "dy": 0}');
  Call('add_point', '{"type": "offsetPoint", "name": "C", "base": "A", "dx": 1, "length": 50, "angle": 90}');
  Call('add_point', '{"type": "freePoint", "name": "D", "x": 50, "y": 20}');
  Call('add_edge', '{"type": "line", "name": "Base", "start": "A", "end": "B"}');
  Call('add_edge', '{"type": "line", "name": "Up", "start": "D", "end": "C"}');
  Call('add_point', '{"type": "alongEdgePoint", "name": "E", "edge": "Base", "from": "end", "mode": "ratio", "value": 0.25}');
  AssertNear('along', 75, Answer.Get('x', 0.0));
  Call('add_point', '{"type": "intersectPoint", "name": "F", "edgeA": "Base", "edgeB": "Up"}');
  AssertEquals('crosses', 'valid', Answer.Get('state', ''));
  Call('add_point', '{"type": "circleEdgePoint", "name": "G", "centre": "A", "radius": 30, "edge": "Base"}');
  AssertNear('compass', 30, Answer.Get('x', 0.0));
  Call('add_point', '{"type": "projectPoint", "name": "H", "point": "D", "edge": "Base"}');
  AssertNear('square onto it', 50, Answer.Get('x', 0.0));
  Call('add_point', '{"type": "projectPoint", "name": "J", "point": "D", "edge": "Base", "direction": "angle", "angle": 45}');
  AssertNear('at an angle', 70, Answer.Get('x', 0.0));
end;

procedure TTestAPI.TestCurves;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "B", "x": 100, "y": 100}');
  Call('add_point', '{"type": "freePoint", "name": "C", "x": 200, "y": 0}');
  Call('add_edge', '{"type": "curve", "name": "Arch", "start": "A", "end": "C", "angle1": 90, "length1": 50, "angle2": 90, "length2": 50, "role": "outline"}');
  AssertEquals('curve', Answer.Get('type', ''));
  AssertEquals('valid', Answer.Get('state', ''));
  Call('add_edge', '{"type": "curvePath", "start": "A", "nodes": [' +
    '{"point": "A", "angle": 90, "lengthOut": 30},' +
    '{"point": "B", "angle": 0, "lengthIn": 50, "lengthOut": 40},' +
    '{"point": "C", "angle": 270, "lengthIn": 20}]}');
  AssertEquals('curvePath', Answer.Get('type', ''));
  AssertEquals('Path_A_C', Answer.Get('name', ''));
  AssertEquals('valid', Answer.Get('state', ''));
end;

procedure TTestAPI.AddSquare;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "B", "x": 100, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "C", "x": 100, "y": 100}');
  Call('add_point', '{"type": "freePoint", "name": "D", "x": 0, "y": 100}');
  Call('add_edge', '{"type": "line", "start": "A", "end": "B", "role": "outline"}');
  Call('add_edge', '{"type": "line", "start": "B", "end": "C", "role": "outline"}');
  Call('add_edge', '{"type": "line", "start": "C", "end": "D", "role": "outline"}');
  Call('add_edge', '{"type": "line", "start": "D", "end": "A", "role": "outline"}');
end;

procedure TTestAPI.TestCreatePiece;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front", "allowance": 15}');
  AssertEquals('Front', Answer.Get('name', ''));
  AssertEquals('piece', Answer.Get('type', ''));
  AssertEquals('valid', Answer.Get('state', ''));
  AssertNear('area', 10000, Answer.Get('area', 0.0));
  AssertNear('perimeter', 400, Answer.Get('perimeter', 0.0));
  AssertEquals('path', 4, Answer.Arrays['path'].Count);
  AssertEquals('15', FormulaOf(Answer, 'allowance'));
  Call('undo', '{}');
  Call('list_objects', '{}');
  AssertNull('one undo step', ObjectNamed('Front'));
end;

procedure TTestAPI.TestCreatePieceRefusals;
begin
  AddSquare;
  Call('create_piece', '{"x": 500, "y": 50}');
  AssertEquals('refused', RPC_REFUSED, ErrorCode);
  AssertEquals(rsDetectNoRegion, ErrorText);
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  Call('create_piece', '{"x": 50, "y": 50}');
  AssertEquals('one piece per region', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('create_piece', '{"y": 50}');
  AssertEquals('no x', RPC_INVALID_PARAMS, ErrorCode);
  Call('create_piece', '{"x": 50, "y": 50, "allowance": "1 +"}');
  AssertEquals('bad formula', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestEdgeAllowance;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  AssertEquals('10', FormulaOf(Answer, 'allowance'));
  Call('set_edge_allowance', '{"name": "Front", "edge": "Line_A_B", "allowance": 30}');
  AssertEquals('state', 'valid', Answer.Get('state', ''));
  AssertEquals('allowance, grainline, edge', 3, Answer.Objects['formulas'].Count);
  Call('set_edge_allowance', '{"name": "Front", "edge": "Line_A_B"}');
  AssertEquals('allowance and grainline', 2, Answer.Objects['formulas'].Count);
  Call('set_edge_allowance', '{"name": "A", "edge": "Line_A_B"}');
  AssertEquals('not a piece', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestGrainlineAndNotches;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  AssertEquals('90', FormulaOf(Answer, 'grainline.angle'));
  Call('set_grainline', '{"name": "Front", "angle": 45}');
  AssertEquals('45', FormulaOf(Answer, 'grainline.angle'));
  Call('set_grainline', '{"name": "Front", "start": "A", "end": "C"}');
  AssertEquals('between points', 'valid', Answer.Get('state', ''));
  AssertEquals('field gone', 1, Answer.Objects['formulas'].Count);
  Call('set_grainline', '{"name": "Front"}');
  AssertEquals('nothing given', RPC_INVALID_PARAMS, ErrorCode);
  Call('set_grainline', '{"name": "Front", "none": true}');
  AssertEquals('cleared', 'valid', Answer.Get('state', ''));

  Call('add_notch', '{"name": "Front", "edge": "Line_A_B", "position": 30}');
  AssertEquals('notches', 1, Answer.Get('notches', 0));
  AssertEquals('30', FormulaOf(Answer, 'notch1.position'));
  Call('add_notch', '{"name": "Front", "point": "A"}');
  AssertEquals('notches', 2, Answer.Get('notches', 0));
  Call('add_notch', '{"name": "Front"}');
  AssertEquals('nothing given', RPC_INVALID_PARAMS, ErrorCode);
  Call('remove_notch', '{"name": "Front", "notch": 1}');
  AssertEquals('notches', 1, Answer.Get('notches', 0));
  Call('remove_notch', '{"name": "Front", "notch": 9}');
  AssertEquals('no such notch', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "Front"}');
  AssertEquals('undone', 2, Answer.Get('notches', 0));
end;

// The piece keeps its edge, now a curve, and undo brings the line back
procedure TTestAPI.TestConvertEdge;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  Call('convert_edge', '{"name": "Line_C_D", "to": "curve"}');
  AssertEquals('curve', Answer.Get('type', ''));
  AssertEquals('named for its type', 'Curve_C_D', Answer.Get('name', ''));
  Call('get_object', '{"name": "Front"}');
  AssertEquals('the piece is fine', 'valid', Answer.Get('state', ''));
  Call('convert_edge', '{"name": "Curve_C_D", "to": "curve"}');
  AssertEquals('already one', RPC_REFUSED, ErrorCode);
  Call('convert_edge', '{"name": "Curve_C_D", "to": "spiral"}');
  AssertEquals('no such type', RPC_INVALID_PARAMS, ErrorCode);
  Call('convert_edge', '{"name": "Front", "to": "line"}');
  AssertEquals('not an edge', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "Line_C_D"}');
  AssertEquals('back to a line', 'line', Answer.Get('type', ''));
end;

// The point keeps its name and the line from it, and undo brings it back free
procedure TTestAPI.TestConvertPoint;
begin
  AddSquare;
  Call('add_point', '{"type": "freePoint", "name": "M", "x": 50, "y": 2}');
  Call('add_edge', '{"type": "line", "start": "M", "end": "C"}');
  Call('convert_point', '{"name": "M", "type": "alongEdgePoint", "from": ["Line_A_B"]}');
  AssertEquals('alongEdgePoint', Answer.Get('type', ''));
  AssertEquals('keeps its name', 'M', Answer.Get('name', ''));
  Call('get_object', '{"name": "Line_M_C"}');
  AssertEquals('the line stays', 'valid', Answer.Get('state', ''));
  Call('convert_point', '{"name": "M", "type": "intersectPoint", "from": ["Line_A_B"]}');
  AssertEquals('needs two edges', RPC_REFUSED, ErrorCode);
  Call('convert_point', '{"name": "M", "type": "spiralPoint"}');
  AssertEquals('no such type', RPC_INVALID_PARAMS, ErrorCode);
  Call('convert_point', '{"name": "Line_A_B", "type": "freePoint"}');
  AssertEquals('not a point', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "M"}');
  AssertEquals('free again', 'freePoint', Answer.Get('type', ''));
  // An offset by length and angle, then across and down from the same base
  Call('convert_point', '{"name": "M", "type": "offsetPoint", "from": ["A"], "mode": "polar"}');
  AssertEquals('offsetPoint', Answer.Get('type', ''));
  AssertTrue('a length', Assigned(TJSONObject(Answer.Find('formulas')).Find('length')));
  Call('convert_point', '{"name": "M", "type": "offsetPoint", "from": ["A"], "mode": "polar"}');
  AssertEquals('already polar', RPC_REFUSED, ErrorCode);
  Call('convert_point', '{"name": "M", "type": "offsetPoint", "from": ["A"]}');
  AssertTrue('across', Assigned(TJSONObject(Answer.Find('formulas')).Find('dx')));
  Call('get_object', '{"name": "M"}');
  AssertEquals('stays across', 50, Answer.Get('x', 0.0), 0.1);
  AssertEquals('and down', 2, Answer.Get('y', 0.0), 0.1);
  Call('convert_point', '{"name": "M", "type": "offsetPoint", "from": ["A"], "mode": "spiral"}');
  AssertEquals('no such mode', RPC_INVALID_PARAMS, ErrorCode);
end;

// The line from Corner now starts at the kept point, under the user's name
procedure TTestAPI.TestMergePoints;
begin
  AddSquare;
  Call('add_point', '{"type": "freePoint", "name": "Corner", "x": 1, "y": 0}');
  Call('add_edge', '{"type": "line", "start": "Corner", "end": "C"}');
  Call('merge_points', '{"points": ["A", "Corner"]}');
  AssertEquals('the user''s name', 'Corner', Answer.Get('name', ''));
  Call('get_object', '{"name": "Line_Corner_C"}');
  AssertEquals('the line stays', 'line', Answer.Get('type', ''));
  Call('get_object', '{"name": "A"}');
  AssertEquals('A is merged away', RPC_REFUSED, ErrorCode);
  Call('merge_points', '{"points": ["B"]}');
  AssertEquals('one point', RPC_REFUSED, ErrorCode);
  Call('merge_points', '{}');
  AssertEquals('no points', RPC_INVALID_PARAMS, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "A"}');
  AssertEquals('undone', 'freePoint', Answer.Get('type', ''));
end;

procedure TTestAPI.TestBreakPoint;
var
  Points: TJSONArray;
begin
  AddSquare;
  Call('break_point', '{"name": "A"}');
  Points := Answer.Arrays['points'];
  AssertEquals('one for each edge', 2, Points.Count);
  AssertEquals('A1', TJSONObject(Points[0]).Get('name', ''));
  AssertEquals('A2', TJSONObject(Points[1]).Get('name', ''));
  Call('break_point', '{"name": "A2"}');
  AssertEquals('one edge only', RPC_REFUSED, ErrorCode);
  Call('break_point', '{"name": "Line_A1_B"}');
  AssertEquals('not a point', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "A"}');
  AssertEquals('undone', 'freePoint', Answer.Get('type', ''));
end;

procedure TTestAPI.TestCopyAndPaste;
var
  Params: TJSONObject;
  Objects: TJSONArray;
begin
  AddSquare;
  Call('copy_objects', '{"objects": ["Line_A_B"]}');
  AssertEquals('Line_A_B', Answer.Get('names', ''));
  Params := TJSONObject.Create(['fragment', Answer.Get('fragment', '')]);
  try
    Call('paste_objects', Params.AsJSON);
  finally
    FreeAndNil(Params);
  end;
  Objects := Answer.Arrays['objects'];
  AssertEquals(1, Objects.Count);
  AssertEquals('a second line on the same points', 'Line_A_B2', TJSONObject(Objects[0]).Get('name', ''));
  Call('copy_objects', '{"objects": []}');
  AssertEquals('nothing to copy', RPC_REFUSED, ErrorCode);
  Call('paste_objects', '{"fragment": "Line_A_B"}');
  AssertEquals('not a copy', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "Line_A_B2"}');
  AssertEquals('undone', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestCutAndFold;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  AssertEquals('default', 1, Answer.Get('cutCount', 0));
  Call('set_cut', '{"name": "Front", "count": 2, "mirrored": true}');
  AssertEquals(2, Answer.Get('cutCount', 0));
  AssertTrue(Answer.Get('mirrored', False));
  Call('set_cut', '{"name": "Front", "count": 3}');
  AssertTrue('keeps mirrored', Answer.Get('mirrored', False));
  Call('set_cut', '{"name": "Front", "count": 0}');
  AssertEquals('refused', RPC_REFUSED, ErrorCode);
  Call('set_fold', '{"name": "Front", "edge": "Line_D_A"}');
  AssertTrue(Answer.Get('onFold', False));
  Call('set_fold', '{"name": "Front"}');
  AssertEquals('nothing given', RPC_INVALID_PARAMS, ErrorCode);
  Call('set_fold', '{"name": "Front", "none": true}');
  AssertFalse(Answer.Get('onFold', True));
end;

procedure TTestAPI.TestAlignPoint;
begin
  AddSquare;
  Call('create_piece', '{"x": 50, "y": 50, "name": "Front"}');
  AssertFalse('as drafted', Assigned(Answer.Find('alignPoint')));
  Call('set_align_point', '{"name": "Front", "point": "A"}');
  AssertEquals('A', Answer.Get('alignPoint', ''));
  Call('set_align_point', '{"name": "Front"}');
  AssertEquals('nothing given', RPC_INVALID_PARAMS, ErrorCode);
  Call('set_align_point', '{"name": "Front", "point": "Line_D_A"}');
  AssertEquals('not a point', RPC_REFUSED, ErrorCode);
  Call('set_align_point', '{"name": "Front", "none": true}');
  AssertFalse('cleared', Assigned(Answer.Find('alignPoint')));
end;

procedure TTestAPI.TestTransforms;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 10, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "P", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "Q", "x": 0, "y": -50}');
  Call('add_transform', '{"type": "rotate", "sources": ["A"], "pivot": "P", "angle": 90}');
  AssertEquals('rotate', 'rotate', Answer.Get('type', ''));
  AssertEquals('angle', '90', FormulaOf(Answer, 'angle'));
  Call('get_object', '{"name": "A_r1"}');
  AssertEquals('copy', 'pointCopy', Answer.Get('type', ''));
  AssertEquals('x', 0, Answer.Get('x', 99.0), DEFAULT_TOLERANCE);
  AssertEquals('y, a quarter anticlockwise is up', -10, Answer.Get('y', 99.0), DEFAULT_TOLERANCE);
  Call('add_transform', '{"type": "mirror", "sources": ["A"], "axis": {"a": "P", "b": "Q"}}');
  AssertEquals('mirror', 'mirror', Answer.Get('type', ''));
  Call('get_object', '{"name": "A_m1"}');
  AssertEquals('across', -10, Answer.Get('x', 99.0), DEFAULT_TOLERANCE);
  Call('add_transform', '{"type": "move", "sources": ["A"], "dx": 5, "dy": 6}');
  Call('get_object', '{"name": "A_t1"}');
  AssertEquals('moved', 15, Answer.Get('x', 99.0), DEFAULT_TOLERANCE);
  Call('add_transform', '{"type": "mirror", "sources": ["A"]}');
  AssertEquals('no axis', RPC_INVALID_PARAMS, ErrorCode);
  Call('add_transform', '{"type": "turn", "sources": ["A"]}');
  AssertEquals('no such type', RPC_INVALID_PARAMS, ErrorCode);
  Call('add_transform', '{"type": "move", "sources": []}');
  AssertEquals('nothing to copy', RPC_REFUSED, ErrorCode);
  Call('delete', '{"name": "A_r1"}');
  AssertEquals('copy alone', RPC_REFUSED, ErrorCode);
  Call('delete', '{"name": "Rotate"}');
  Call('get_object', '{"name": "A_r1"}');
  AssertEquals('gone with it', RPC_REFUSED, ErrorCode);
  Call('undo');
  Call('get_object', '{"name": "A_r1"}');
  AssertEquals('back', 'pointCopy', Answer.Get('type', ''));
end;

// A pattern is one canvas: the draft and layer methods have gone
procedure TTestAPI.TestNoDraftsOrLayers;
begin
  Call('list_drafts');
  AssertEquals('no drafts', RPC_METHOD_NOT_FOUND, ErrorCode);
  Call('add_layer', '{"name": "Dart"}');
  AssertEquals('no layers', RPC_METHOD_NOT_FOUND, ErrorCode);
end;

procedure TTestAPI.TestExport;
var
  Pattern, Layout, Target: string;
begin
  AddSquare;
  Call('create_piece', '{"name": "Front", "x": 50, "y": 50}');
  Pattern := GetTempFileName(GetTempDir, 'sloper') + '.sloper';
  Layout := ChangeFileExt(Pattern, '.slayout');
  Target := ChangeFileExt(Pattern, '.dxf');
  try
    Call('save', Format('{"path": %s}', [AsJSONString(Pattern)]));
    Answer;
    AssertEquals('layout refused', True, FileExists(Pattern));
    Call('export', Format('{"layout": %s, "path": %s}', [AsJSONString(Layout), AsJSONString(Target)]));
    AssertEquals('no layout yet', RPC_REFUSED, ErrorCode);
    Call('export', Format('{"layout": %s, "path": "a.png"}', [AsJSONString(Layout)]));
    AssertEquals('unknown format', RPC_INVALID_PARAMS, ErrorCode);
    Call('export', Format('{"layout": %s, "path": %s, "format": "pdf"}', [AsJSONString(Layout), AsJSONString(Target)]));
    AssertEquals('a PDF needs .pdf', RPC_REFUSED, ErrorCode);
    AssertEquals(Format(rsApiExportExtension, ['pdf', '.pdf']), ErrorText);
    Call('export', Format('{"layout": %s, "path": %s, "format": "machine-dxf"}', [AsJSONString(Layout),
      AsJSONString(ChangeFileExt(Target, '.txt'))]));
    AssertEquals('a machine DXF needs .dxf', Format(rsApiExportExtension, ['machine-dxf', '.dxf']), ErrorText);
    WriteLayoutFor(Pattern, Layout);
    Call('export', Format('{"layout": %s, "path": %s}', [AsJSONString(Layout), AsJSONString(Target)]));
    AssertEquals('path', Target, Answer.Get('path', ''));
    AssertTrue('written', FileExists(Target));
    // A file already there, perhaps not an export at all, is kept unless asked
    Call('export', Format('{"layout": %s, "path": %s}', [AsJSONString(Layout), AsJSONString(Target)]));
    AssertEquals('exists', RPC_REFUSED, ErrorCode);
    AssertEquals(Format(rsApiExportExists, [Target]), ErrorText);
    Call('export', Format('{"layout": %s, "path": %s, "overwrite": true}', [AsJSONString(Layout), AsJSONString(Target)]));
    AssertEquals('replaced', Target, Answer.Get('path', ''));
  finally
    DeleteFile(Pattern);
    DeleteFile(Layout);
    DeleteFile(Target);
  end;
end;

procedure TTestAPI.TestSeams;
begin
  AddSquare;
  Call('create_piece', '{"name": "Front", "x": 50, "y": 50}');
  Call('add_seam', '{"sideA": [{"piece": "Front", "edge": "Line_A_B"}], "sideB": [{"piece": "Front", "edge": "Line_C_D"}], "name": "Hem", "ease": 5}');
  AssertEquals('type', 'seam', Answer.Get('type', ''));
  AssertEquals('lengths', Answer.Get('lengthA', 0.0), Answer.Get('lengthB', -1.0), DEFAULT_TOLERANCE);
  AssertTrue('5 mm of ease is out of tolerance', Answer.Get('outOfTolerance', False));
  AssertEquals('ease formula', '5', FormulaOf(Answer, 'ease'));
  Call('flip_seam', '{"name": "Hem"}');
  AssertTrue('flipped', Answer.Get('reversed', False));
  Call('undo');
  Call('get_object', '{"name": "Hem"}');
  AssertFalse('undone', Answer.Get('reversed', True));
  Call('flip_seam', '{"name": "Front"}');
  AssertEquals('not a seam', RPC_REFUSED, ErrorCode);
  Call('add_seam', '{"sideA": [{"piece": "Front", "edge": "Line_A_B"}], "sideB": []}');
  AssertEquals('empty side', RPC_REFUSED, ErrorCode);
  Call('add_seam', '{"sideA": [{"piece": "Front", "edge": "Line_A_B"}]}');
  AssertEquals('no side', RPC_INVALID_PARAMS, ErrorCode);
  Call('delete', '{"name": "Front"}');
  AssertEquals('piece in use', RPC_REFUSED, ErrorCode);
  Call('suggest_seams');
  AssertEquals('one piece has no pairs', 0, Answer.Arrays['suggestions'].Count);
end;

// add_note with svg makes a stamp, its text optional, with warnings for what
// was drawn differently; set_text changes its scale and drawing
procedure TTestAPI.TestStamps;
const
  LOGO = '<svg xmlns="http://www.w3.org/2000/svg" width="20mm" height="10mm" viewBox="0 0 20 10">' +
    '<rect width="20" height="10" fill="#ff0000"/></svg>';
  IN_PIXELS = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><circle cx="48" cy="48" r="48"/></svg>';
var
  Stamp: TJSONObject;
begin
  AddSquare;
  Call('add_note', '{"svg": "' + StringToJSONString(LOGO) + '", "anchor": {"point": "A"}, "name": "Logo"}');
  AssertEquals('added', 'note', Answer.Get('type', ''));
  Stamp := Answer.Objects['stamp'];
  AssertEquals('width', 20, Stamp.Get('width', 0.0), DEFAULT_TOLERANCE);
  AssertEquals('height', 10, Stamp.Get('height', 0.0), DEFAULT_TOLERANCE);
  AssertEquals('one path', 1, Stamp.Get('paths', 0));
  AssertNull('no warnings', Answer.Find('warnings'));
  Call('set_text', '{"name": "Logo", "scale": 2}');
  AssertEquals('scaled', 40, Answer.Objects['stamp'].Get('width', 0.0), DEFAULT_TOLERANCE);
  Call('set_text', '{"name": "Logo", "scale": 0}');
  AssertEquals('bad scale', RPC_REFUSED, ErrorCode);
  Call('set_text', '{"name": "Logo", "svg": "' + StringToJSONString(IN_PIXELS) + '"}');
  AssertEquals('new drawing at the scale kept', 50.8, Answer.Objects['stamp'].Get('width', 0.0), DEFAULT_TOLERANCE);
  AssertEquals('pixels warned', 1, Answer.Arrays['warnings'].Count);
  Call('render');
  AssertTrue('drawn as paths', Pos('fill="#000000"', Answer.Get('svg', '')) > 0);
  Call('add_note', '{"svg": "<svg xmlns=\"http://www.w3.org/2000/svg\"><text>Logo</text></svg>", "x": 0, "y": 0}');
  AssertEquals('text refused', RPC_REFUSED, ErrorCode);
  Call('add_note', '{"svg": "not a drawing", "x": 0, "y": 0}');
  AssertEquals('not SVG', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestNotes;
begin
  AddSquare;
  Call('add_note', '{"text": "Stay-stitch", "anchor": {"point": "A"}, "dx": 5, "dy": "-3", "name": "Stay"}');
  AssertEquals('type', 'note', Answer.Get('type', ''));
  AssertEquals('x', 5, Answer.Get('x', 0.0), DEFAULT_TOLERANCE);
  AssertEquals('y', -3, Answer.Get('y', 0.0), DEFAULT_TOLERANCE);
  AssertEquals('anchor', 'point', Answer.Get('anchor', ''));
  AssertTrue('prints', Answer.Get('print', False));
  Call('add_note', '{"text": "Ease", "anchor": {"edge": "Line_A_B", "position": 0.5}, "dy": 10, "size": 14, "print": false}');
  AssertEquals('halfway', 50, Answer.Get('x', 0.0), DEFAULT_TOLERANCE);
  AssertEquals('size', 14, Answer.Get('size', 0.0), DEFAULT_TOLERANCE);
  Call('add_note', '{"text": "Free", "x": 7, "y": 8}');
  AssertEquals('free', 'free', Answer.Get('anchor', ''));
  Call('set_text', '{"name": "Stay", "text": "Stay-stitch neckline", "size": 12}');
  AssertEquals('text', 'Stay-stitch neckline', Answer.Get('text', ''));
  AssertEquals('new size', 12, Answer.Get('size', 0.0), DEFAULT_TOLERANCE);
  Call('set_formula', '{"name": "Stay", "field": "dx", "formula": "20"}');
  AssertEquals('offset through set_formula', 20, Answer.Get('x', 0.0), DEFAULT_TOLERANCE);
  Call('render');
  AssertTrue('drawn', Pos('Stay-stitch neckline', Answer.Get('svg', '')) > 0);
  AssertEquals('screen-only left out', 0, Pos('>Ease<', Answer.Get('svg', '')));
  Call('render', '{"annotations": false}');
  AssertEquals('hidden', 0, Pos('Stay-stitch neckline', Answer.Get('svg', '')));
  Call('delete', '{"name": "A"}');
  AssertEquals('anchor in use', RPC_REFUSED, ErrorCode);
  Call('set_text', '{"name": "Stay", "size": 0}');
  AssertEquals('bad size', RPC_REFUSED, ErrorCode);
  Call('set_text', '{"name": "A", "text": "x"}');
  AssertEquals('not a note', RPC_REFUSED, ErrorCode);
  Call('add_note', '{"text": "x", "anchor": {"edge": "Line_A_B"}}');
  AssertEquals('edge needs a position', RPC_INVALID_PARAMS, ErrorCode);
  Call('add_note', '{"text": "x", "anchor": {"point": "Line_A_B"}}');
  AssertEquals('wrong kind', RPC_REFUSED, ErrorCode);
  Call('add_note', '{"anchor": {"point": "A"}}');
  AssertEquals('no text', RPC_INVALID_PARAMS, ErrorCode);
  // Stage 2: callouts, draft values, alignment and the box
  Call('add_note', '{"text": "Top {=Line_A_B.length} mm", "anchor": {"point": "B"}, "dx": 10, "dy": 10, "leader": "arrow", ' +
    '"align": "right", "box": true, "name": "Top"}');
  AssertEquals('leader', 'arrow', Answer.Get('leader', ''));
  AssertEquals('align', 'right', Answer.Get('align', ''));
  AssertTrue('box', Answer.Get('box', False));
  AssertEquals('shown', 'Top 100 mm', Answer.Get('shownText', ''));
  AssertEquals('with names', 'Top {=Line_A_B.length} mm', Answer.Get('text', ''));
  Call('set_text', '{"name": "Top", "text": "{=Nope.x}"}');
  AssertEquals('bad draft value', RPC_REFUSED, ErrorCode);
  Call('get_object', '{"name": "Top"}');
  AssertEquals('unchanged', 'Top 100 mm', Answer.Get('shownText', ''));
  Call('set_text', '{"name": "Top", "leader": "dot", "align": "middle"}');
  AssertEquals('unknown alignment', RPC_INVALID_PARAMS, ErrorCode);
  Call('set_text', '{"name": "Top", "leader": "dot", "box": false}');
  AssertEquals('dot', 'dot', Answer.Get('leader', ''));
  AssertFalse('no box', Answer.Get('box', True));
  Call('add_note', '{"text": "x", "x": 1, "y": 1, "leader": "arrow"}');
  AssertEquals('free callout', RPC_REFUSED, ErrorCode);
  Call('delete', '{"name": "Line_A_B"}');
  AssertEquals('a draft value reads it', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestSplitEdge;
var
  Parts: TJSONArray;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "B", "x": 100, "y": 0}');
  Call('add_edge', '{"type": "line", "start": "A", "end": "B"}');
  Call('add_point', '{"type": "alongEdgePoint", "name": "M", "edge": "Line_A_B", "value": 30}');
  Call('split_edge', '{"edge": "Line_A_B", "point": "M"}');
  Parts := TJSONArray(FReply.Find('result'));
  AssertEquals(2, Parts.Count);
  AssertNear('first', 30, TJSONObject(Parts[0]).Get('length', 0.0));
  AssertNear('second', 70, TJSONObject(Parts[1]).Get('length', 0.0));
end;

procedure TTestAPI.TestAddVariable;
begin
  Call('add_variable', '{"name": "ease", "formula": "5 * 2", "description": "Some ease"}');
  AssertNear('value', 10, Answer.Get('value', 0.0));
  Call('add_point', '{"type": "freePoint", "name": "A", "x": "#ease", "y": 0}');
  AssertNear('used', 10, Answer.Get('x', 0.0));
end;

// Names a function has taken since are changed as a file opens, and told
procedure TTestAPI.TestReservedNamesTold;
const
  RESERVED = '{\"format\": \"pattern\", \"version\": 1, \"variables\": [{\"id\": 1, \"name\": \"round\", \"formula\": \"5\"}]}';
  EXPECTED = '[{"kind":"variable","name":"round","newName":"round2"}]';
begin
  Call('import_variables', '{"text": "' + RESERVED + '"}');
  AssertEquals('imported', EXPECTED, StringReplace(Answer.Find('renamed').AsJSON, ' ', '', [rfReplaceAll]));
  Call('open', '{"text": "' + RESERVED + '"}');
  AssertEquals('opened', EXPECTED, StringReplace(Answer.Find('renamed').AsJSON, ' ', '', [rfReplaceAll]));
  AssertTrue('for the user', Pos('#round is now #round2', Answer.Get('message', '')) > 0);
  Call('open', '{"text": "' + StringReplace(RESERVED, 'round', 'ease', []) + '"}');
  AssertNull('nothing to tell', Answer.Find('renamed'));
end;

procedure TTestAPI.TestImportVariables;
var
  Other: TPattern;
  Params: TJSONObject;
  Text: string;
begin
  Other := TPattern.Create;
  try
    Other.AddVariable('ease', '20');
    Other.AddVariable('seam', '15');
    Other.AddVariable('hem', '#seam + #ease');
    Text := SavePatternToText(Other);
  finally
    FreeAndNil(Other);
  end;
  Call('add_variable', '{"name": "ease", "formula": "10"}');
  Params := TJSONObject.Create(['text', Text]);
  try
    Call('import_variables', Params.AsJSON);
  finally
    FreeAndNil(Params);
  end;
  AssertEquals('added', 2, TJSONArray(Answer.Find('variables')).Count);
  AssertEquals('kept', '["ease"]', Answer.Find('kept').AsJSON);
  AssertNear('reads the one here', 25, TJSONObject(TJSONArray(Answer.Find('variables'))[1]).Get('value', 0.0));
  Call('undo');
  AssertEquals('one undo step', 1, FServer.Document.Pattern.VariableCount);
  Call('import_variables', '{"text": "{}"}');
  AssertEquals('not a pattern', RPC_REFUSED, ErrorCode);
  Call('import_variables', '{}');
  AssertEquals('neither', RPC_INVALID_PARAMS, ErrorCode);
  AssertFalse('no change open', FServer.Document.ChangeOpen);
end;

procedure TTestAPI.TestAddIsOneUndoStep;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "B", "x": 1, "y": 0}');
  Call('undo');
  AssertNull('B went', ObjectNamed('B'));
  AssertNotNull('A stayed', ObjectNamed('A'));
  Call('redo');
  AssertNotNull('B back', ObjectNamed('B'));
end;

procedure TTestAPI.TestAddRefusals;
var
  Data: TJSONObject;
begin
  Call('add_point', '{"type": "wobble"}');
  AssertEquals('unknown type', RPC_INVALID_PARAMS, ErrorCode);
  AssertTrue('lists the choices', Pos('freePoint', ErrorText) > 0);
  Call('add_point', '{"type": "freePoint", "x": 0}');
  AssertEquals('missing field', RPC_INVALID_PARAMS, ErrorCode);
  Call('add_point', '{"type": "offsetPoint", "base": "Nothing", "length": 1, "angle": 0}');
  AssertEquals('unknown input', RPC_REFUSED, ErrorCode);
  Call('add_point', '{"type": "offsetPoint", "base": 99, "length": 1, "angle": 0}');
  AssertEquals('unknown ID', RPC_REFUSED, ErrorCode);
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  Call('add_point', '{"type": "freePoint", "name": "a", "x": 0, "y": 0}');
  AssertEquals('name taken', RPC_REFUSED, ErrorCode);
  Call('add_point', '{"type": "freePoint", "x": "1 +", "y": 0}');
  AssertEquals('bad formula', RPC_REFUSED, ErrorCode);
  Data := TJSONObject(TJSONObject(FReply.Find('error')).Find('data'));
  AssertEquals('says which field', 'x', Data.Get('field', ''));
  Call('add_point', '{"type": "offsetPoint", "base": "A", "mode": "sideways", "length": 1, "angle": 0}');
  AssertEquals('bad choice', RPC_INVALID_PARAMS, ErrorCode);
  Call('add_edge', '{"type": "line", "start": "A", "end": "A"}');
  AssertEquals('an edge to itself is a state, not a refusal', 'invalid', Answer.Get('state', ''));
  Call('delete', '{"name": "Line_A_A"}');
  Call('add_edge', '{"type": "curvePath"}');
  AssertEquals('no nodes', RPC_INVALID_PARAMS, ErrorCode);
  Call('add_variable', '{"name": "2 bad", "formula": "1"}');
  AssertEquals('bad name', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestRefusedAddLeavesNoChangeOpen;
begin
  Call('add_point', '{"type": "freePoint", "x": "1 +", "y": 0}');
  AssertFalse(FServer.Document.ChangeOpen);
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 0, "y": 0}');
  AssertEquals('the next call still works', 'A', Answer.Get('name', ''));
  Call('undo');
  Call('undo');
  AssertEquals('a refused add is not a step', RPC_REFUSED, ErrorCode);
end;

procedure TTestAPI.TestInputsByIdOrName;
var
  Id: integer;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 5, "y": 0}');
  Id := Answer.Get('id', 0);
  Call('add_point', Format('{"type": "offsetPoint", "name": "B", "base": %d, "length": 10, "angle": 0}', [Id]));
  AssertNear('by ID', 15, Answer.Get('x', 0.0));
  Call('add_point', '{"type": "offsetPoint", "name": "C", "base": "a", "length": 20, "angle": 0}');
  AssertNear('by name, ignoring case', 25, Answer.Get('x', 0.0));
end;

procedure TTestAPI.TestAddedPatternSavesAndReopens;
begin
  Call('add_point', '{"type": "freePoint", "name": "A", "x": 5, "y": 0}');
  Call('add_point', '{"type": "offsetPoint", "name": "B", "base": "A", "length": 10, "angle": 0}');
  Call('save', PathParams(FCopyPath));
  Call('open', PathParams(FCopyPath));
  AssertEquals(2, Answer.Get('objects', 0));
  AssertNear('evaluates after reopening', 15, ObjectNamed('B').Get('x', 0.0));
end;

// A key that is not a number makes the ID conversion raise partway through
// building each reply. heaptrc fails the run if anything built so far leaks.
procedure TTestAPI.TestFailureBuildingAReplyLeaksNothing;
begin
  OpenTestPattern;
  FServer.Document.Pattern.InsertVariable(TVariable.Create('bad'));
  Call('list_objects');
  AssertEquals('list', RPC_INTERNAL_ERROR, ErrorCode);
  Call('get_object', '{"name": "ease"}');
  AssertEquals('other objects still work', 'ease', Answer.Get('name', ''));
  Call('check');
  AssertEquals('check', RPC_INTERNAL_ERROR, ErrorCode);
  Call('save');
  AssertEquals('save', RPC_INTERNAL_ERROR, ErrorCode);
  AssertFalse('no change left open', FServer.Document.ChangeOpen);
end;

initialization
  RegisterTest(TTestAPI);

end.
