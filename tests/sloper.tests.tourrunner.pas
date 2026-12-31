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

// The tour runner: its references, each kind of wait, what it says when the
// user's object differs, Show me and the names a tour may use
unit Sloper.Tests.TourRunner;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Tour, Sloper.Document.PatternDocument, Sloper.Editor.Tour,
  Sloper.API.TourCaller;

type
  TTestTourRunner = class(TOSTestCase)
  private
    FTour: TTour;
    FCaller: TApiTourCaller;
    FRunner: TTourRunner;
    FDocument: TPatternDocument;
    procedure AtStep(const Id: string);
    procedure Call(const Method, Params: string);
    function CheckNow: TTourCheck;
    function CheckWith(const UI: TTourUIState): TTourCheck;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestStepsMakeTheReference;
    procedure TestNextCarriesTheReferenceOn;
    procedure TestToolAndTab;
    procedure TestSelection;
    procedure TestVariableNumbersMatchByValue;
    procedure TestKindMatchesTypeAndInputs;
    procedure TestAllMatchesFormulas;
    procedure TestEdgeByItsName;
    procedure TestMaterials;
    procedure TestShowMeIsLabelled;
    procedure TestReplayAndMatchesBefore;
    procedure TestCallerRefusesFilesAndReading;
    procedure TestTourNames;
    procedure TestClicksMakeTheReference;
    procedure TestClickChoosesBase;
    procedure TestShowMeItemByItem;
    procedure TestActionNamesChecked;
    procedure TestActionsRefused;
    procedure TestPlaces;
    procedure TestEveryBundledTourHasASuite;
    procedure TestTourGivesItsMeasurements;
    procedure TestTourStartsFromItsPattern;
    procedure TestShowMeDrawsAsTheTourDoes;
    procedure TestSetOpensProperties;
    procedure TestVariableFormulasIgnoreCase;
    procedure TestItemMessages;
    procedure TestBubblePlace;
    procedure TestSpeedDelay;
    procedure TestProgressView;
  end;

  // A bundled tour, followed as a user follows it: each tour is a suite of its
  // own, so the tests run the tours side by side (issue #414)
  TBundledTourTestCase = class(TOSTestCase)
  private
    FCaller: TApiTourCaller;
    FDocument: TPatternDocument;
  protected
    // Show me at the runner's step works on Document and ends it done
    procedure ShowMeIsDone(const TourName, StepId: string; Document: TPatternDocument; Runner: TTourRunner);
    procedure SetUp; override;
    procedure TearDown; override;
    // The tour, walked through and then jumped to its last step, gives its
    // example in docs/examples both ways
    procedure AssertTourGivesItsExample(const Name: string);
    // Each step's Show me is done at the size table's other sizes too
    procedure AssertShowMeAtOtherSizes(const Name: string);
  end;

  TTestToteBagTour = class(TBundledTourTestCase)
  published
    procedure TestGivesItsExample;
  end;

  TTestCardWalletTour = class(TBundledTourTestCase)
  published
    procedure TestGivesItsExample;
  end;

  TTestSkirtBlockTour = class(TBundledTourTestCase)
  published
    procedure TestGivesItsExample;
  end;

  TTestBodiceBlockTour = class(TBundledTourTestCase)
  published
    procedure TestGivesItsExample;
  end;

  TTestBodiceSleeveTour = class(TBundledTourTestCase)
  published
    procedure TestGivesItsExample;
    procedure TestShowMeAtOtherSizes;
  end;

  TTestTrouserBlockTour = class(TBundledTourTestCase)
  published
    procedure TestGivesItsExample;
    procedure TestShowMeAtOtherSizes;
  end;

implementation

uses
  SysUtils, Classes, Types, StrUtils, fpjson, Sloper.Core.JSON, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Draft, Sloper.Core.Geometry,
  Sloper.Core.Units;

const
  TOUR =
    '{"format": "tour", "version": 1, "units": "cm", "title": "Test", "steps": [' +
    '{"id": "vars", "say": "Variables", "point": {"tab": "variables"}, "wait": {"variables": ["width"]},' +
    ' "do": [{"method": "add_variable", "params": {"name": "width", "formula": "40"}}]},' +
    '{"id": "tool", "say": "Line tool", "point": {"tool": "line"}, "wait": {"tool": "line"}},' +
    '{"id": "a", "say": "A", "wait": {"objects": ["A"], "match": "kind"},' +
    ' "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}]},' +
    '{"id": "b", "say": "B", "wait": {"objects": ["B"], "match": "kind"},' +
    ' "do": [{"method": "add_point", "params": {"type": "offsetPoint", "base": "A", "mode": "polar", "length": "30", "angle": "0"}}]},' +
    '{"id": "line", "say": "Line", "wait": {"objects": ["Line_A_B"], "match": "kind"},' +
    ' "do": [{"method": "add_edge", "params": {"type": "line", "start": "A", "end": "B"}}]},' +
    '{"id": "len", "say": "Length", "point": {"property": "length"}, "wait": {"objects": ["B"]},' +
    ' "do": [{"method": "set_formula", "params": {"name": "B", "field": "length", "formula": "#width / 2"}}]},' +
    '{"id": "lining", "say": "Lining", "point": {"tab": "materials"}, "wait": {"materials": ["Lining"]},' +
    ' "do": [{"method": "add_material", "params": {"name": "Lining", "color": "#C9A66B", "fill": "hatch"}}]},' +
    '{"id": "select", "say": "Select", "wait": {"select": ["Line_A_B"]}},' +
    '{"id": "done", "say": "Done"}]}';

const
  // Drawn as the user would, with the canvas's tools
  CLICK_TOUR =
    '{"format": "tour", "version": 1, "units": "cm", "title": "Clicks", "steps": [' +
    '{"id": "outline", "say": "Outline", "wait": {"objects": ["A", "B", "C", "Line_A_B", "Line_B_C", "Line_C_A"], "match": "kind"},' +
    ' "do": [{"choose": "line"}, {"click": {"x": 0, "y": 0}}, {"click": {"x": 40, "y": 0}},' +
    ' {"click": {"from": "B", "dx": 0, "dy": 30}}, {"click": {"on": "A"}}]},' +
    '{"id": "length", "say": "Length", "wait": {"objects": ["B"]},' +
    ' "do": [{"choose": "select"}, {"select": ["B"]}, {"set": "length", "value": "30 + 10"}]},' +
    '{"id": "placement", "say": "Placement", "wait": {"objects": ["Line_A_D"], "match": "kind"},' +
    ' "do": [{"drawAs": "placement"}, {"choose": "line"}, {"click": {"on": "A"}}, {"click": {"along": "Line_B_C", "at": 0.5}}]},' +
    '{"id": "corner", "say": "Corner", "wait": {"select": ["Corner_A"]},' +
    ' "do": [{"drawAs": "outline"}, {"select": ["Line_C_A", "Line_A_B"]}, {"command": "roundCorner"}]},' +
    '{"id": "repoint", "say": "Re-point", "wait": {"objects": ["C"], "match": "kind"},' +
    ' "do": [{"choose": "point"}, {"drag": "C", "to": {"on": "A"}}]}]}';

// A tour of one step doing Actions, waiting for nothing it could not make
function OneStep(const Actions: string): string;
begin
  Result := '{"format": "tour", "version": 1, "units": "cm", "title": "T", "steps": [{"id": "s", "say": "S", ' +
    '"wait": {"tool": "select"}, "do": [' + Actions + ']}]}';
end;

procedure TTestTourRunner.SetUp;
var
  Err: string;
begin
  FTour := TTour.Create;
  if not FTour.LoadFromText(TOUR, Err) then
    raise Exception.Create(Err);
  FCaller := TApiTourCaller.Create;
  FRunner := TTourRunner.Create(FTour, FCaller);
  FDocument := TPatternDocument.Create;
end;

procedure TTestTourRunner.TearDown;
begin
  FreeAndNil(FRunner);
  FreeAndNil(FCaller);
  FreeAndNil(FTour);
  FreeAndNil(FDocument);
end;

// At step Id, with the user's pattern as the tour leaves it before the step
procedure TTestTourRunner.AtStep(const Id: string);
var
  Err: string;
begin
  AssertTrue(Err, FRunner.GoToStep(FTour.IndexOfStep(Id), Err));
  AssertTrue(Err, FRunner.Replay(FDocument, FRunner.StepIndex, Err));
end;

// The user doing something, through the API
procedure TTestTourRunner.Call(const Method, Params: string);
var
  Obj: TJSONObject;
  Err: string;
begin
  AssertTrue(Err, ParseJSONObject(Params, Obj, Err));
  try
    if not FCaller.Call(FDocument, Method, Obj, Err) then
      Fail(Method + ': ' + Err);
  finally
    FreeAndNil(Obj);
  end;
end;

function TTestTourRunner.CheckWith(const UI: TTourUIState): TTourCheck;
begin
  Result := FRunner.Check(FDocument, UI);
end;

function TTestTourRunner.CheckNow: TTourCheck;
begin
  Result := CheckWith(Default(TTourUIState));
end;

procedure TTestTourRunner.TestStepsMakeTheReference;
var
  Err: string;
begin
  AssertTrue(Err, FRunner.GoToStep(FTour.IndexOfStep('a'), Err));
  AssertNotNull('A after its step', FRunner.Reference.FindObject('A'));
  AssertNull('B not yet', FRunner.Reference.FindObject('B'));
  AssertTrue(Err, FRunner.GoToStep(FTour.IndexOfStep('done'), Err));
  AssertTrue(FRunner.IsLastStep);
  AssertNotNull(FRunner.Reference.FindObject('Line_A_B'));
  AssertEquals('#width / 2', FRunner.Reference.FormulaText(FRunner.Reference.FindObject('B'), 'length'));
  AssertFalse(FRunner.Next(Err));
  AssertFalse(FRunner.GoToStep(-1, Err));
end;

// The pattern as its file, without the identity each new pattern makes afresh
function Definitions(Pattern: TPattern): string;
var
  Lines: TStringArray;
  Line: string;
begin
  Result := '';
  Lines := SavePatternToText(Pattern, False).Split([#10]);
  for Line in Lines do
    if Pos('"identity"', Line) = 0 then
      Result := Result + Line + #10;
end;

procedure TTestTourRunner.TestNextCarriesTheReferenceOn;
var
  Err: string;
  Index: integer;
  Stepped: TStringArray;
begin
  Stepped := nil;
  AssertTrue(Err, FRunner.GoToStep(0, Err));
  repeat
    Insert(Definitions(FRunner.Reference), Stepped, Length(Stepped));
  until FRunner.IsLastStep or not FRunner.Next(Err);
  AssertEquals(Err, Length(FTour.Steps), Length(Stepped));
  // The same as going to each step afresh
  for Index := 0 to High(FTour.Steps) do
  begin
    AssertTrue(Err, FRunner.GoToStep(Index, Err));
    AssertEquals(FTour.Steps[Index].Id, Stepped[Index], Definitions(FRunner.Reference));
  end;
end;

procedure TTestTourRunner.TestToolAndTab;
var
  UI: TTourUIState;
begin
  AtStep('tool');
  UI := Default(TTourUIState);
  UI.Tool := 'select';
  AssertTrue(CheckWith(UI).Status = tsWaiting);
  UI.Tool := 'line';
  AssertTrue(CheckWith(UI).Status = tsDone);
  AtStep('done');
  AssertTrue('no wait: until Next', CheckWith(UI).Status = tsWaiting);
end;

procedure TTestTourRunner.TestSelection;
var
  UI: TTourUIState;
begin
  AtStep('select');
  UI := Default(TTourUIState);
  AssertTrue(CheckWith(UI).Status = tsWaiting);
  UI.Selection := [FDocument.Pattern.FindObject('Line_A_B').Key];
  AssertTrue(CheckWith(UI).Status = tsDone);
  UI.Selection := [FDocument.Pattern.FindObject('Line_A_B').Key, FDocument.Pattern.FindObject('A').Key];
  AssertTrue('and no others', CheckWith(UI).Status = tsWaiting);
end;

procedure TTestTourRunner.TestVariableNumbersMatchByValue;
var
  Outcome: TTourCheck;
begin
  AtStep('vars');
  AssertTrue(CheckNow.Status = tsWaiting);
  Call('add_variable', '{"name": "width", "formula": "41"}');
  Outcome := CheckNow;
  AssertTrue(Outcome.Status = tsDiffers);
  AssertEquals('#width''s formula should be 40, not 41', Outcome.Message);
  Call('set_formula', '{"name": "width", "field": "formula", "formula": "40.0"}');
  AssertTrue(CheckNow.Message, CheckNow.Status = tsDone);
end;

procedure TTestTourRunner.TestKindMatchesTypeAndInputs;
var
  Outcome: TTourCheck;
begin
  AtStep('b');
  Call('add_point', '{"type": "freePoint", "x": "30", "y": "0"}');
  Outcome := CheckNow;
  AssertTrue(Outcome.Status = tsDiffers);
  AssertEquals('B should be: Offset point (it is: Free point)', Outcome.Message);
  FDocument.Undo;
  AssertTrue(CheckNow.Status = tsWaiting);
  // A click puts it about there: the length is not compared
  Call('add_point', '{"type": "offsetPoint", "base": "A", "mode": "polar", "length": "27.5", "angle": "0"}');
  AssertTrue(CheckNow.Message, CheckNow.Status = tsDone);
  FDocument.Undo;
  Call('add_point', '{"type": "offsetPoint", "base": "A", "mode": "cartesian", "dx": "30", "dy": "0"}');
  Outcome := CheckNow;
  AssertTrue(Outcome.Status = tsDiffers);
  AssertEquals('B''s mode should be polar, not cartesian', Outcome.Message);
  // Placed from another point, said in words of its own
  FDocument.Undo;
  Call('add_point', '{"type": "freePoint", "name": "Z", "x": "0", "y": "50"}');
  Call('add_point', '{"type": "offsetPoint", "name": "B", "base": "Z", "mode": "polar", "length": "30", "angle": "0"}');
  Outcome := CheckNow;
  AssertTrue(Outcome.Status = tsDiffers);
  AssertEquals('B should be measured from A, not Z', Outcome.Message);
end;

procedure TTestTourRunner.TestAllMatchesFormulas;
var
  Outcome: TTourCheck;
begin
  AtStep('len');
  Outcome := CheckNow;
  AssertTrue(Outcome.Status = tsDiffers);
  AssertEquals('B''s length should be #width/2, not 30', Outcome.Message);
  Call('set_formula', '{"name": "B", "field": "length", "formula": "#width/2"}');
  AssertTrue('spaces do not count: ' + CheckNow.Message, CheckNow.Status = tsDone);
end;

procedure TTestTourRunner.TestEdgeByItsName;
var
  Outcome: TTourCheck;
begin
  AtStep('line');
  Call('add_edge', '{"type": "line", "start": "B", "end": "A"}');
  Outcome := CheckNow;
  AssertTrue('Line_B_A is another name', Outcome.Status = tsWaiting);
  FDocument.Undo;
  Call('add_edge', '{"type": "line", "start": "A", "end": "B"}');
  AssertTrue(CheckNow.Message, CheckNow.Status = tsDone);
end;

procedure TTestTourRunner.TestMaterials;
var
  Outcome: TTourCheck;
begin
  AtStep('lining');
  Call('add_material', '{"name": "Lining", "color": "#c9a66b", "fill": "tint"}');
  Outcome := CheckNow;
  AssertTrue(Outcome.Status = tsDiffers);
  AssertEquals('Lining''s fill should be hatch, not tint', Outcome.Message);
  Call('set_material', '{"material": "Lining", "fill": "hatch"}');
  AssertTrue('colours in any case: ' + CheckNow.Message, CheckNow.Status = tsDone);
end;

procedure TTestTourRunner.TestShowMeIsLabelled;
var
  Err: string;
  UI: TTourUIState;
begin
  AtStep('b');
  AssertTrue(Err, FRunner.ShowMe(FDocument, Default(TTourUIState), Err));
  AssertTrue(CheckNow.Status = tsDone);
  AssertTrue(FDocument.UndoDescription, FDocument.UndoDescription.StartsWith(rsTourChangePrefix));
  // A step with only a wait does nothing
  AtStep('tool');
  AssertTrue(Err, FRunner.ShowMe(FDocument, Default(TTourUIState), Err));
  UI := Default(TTourUIState);
  AssertTrue(CheckWith(UI).Status = tsWaiting);
end;

procedure TTestTourRunner.TestReplayAndMatchesBefore;
var
  Err: string;
begin
  AtStep('line');
  AssertTrue(Err, FRunner.MatchesBefore(FDocument, Err));
  Call('delete', '{"name": "B", "inUse": "delete"}');
  AssertFalse(FRunner.MatchesBefore(FDocument, Err));
  AssertTrue(Err, Pos('B is not in the pattern', Err) = 1);
  AssertFalse('Show me would fail', FRunner.ShowMe(FDocument, Default(TTourUIState), Err));
  AssertTrue(Err, Pos('Step "line"', Err) = 1);
  // Starting the step again puts it right
  AssertTrue(Err, FRunner.Replay(FDocument, FRunner.StepIndex, Err));
  AssertTrue(Err, FRunner.MatchesBefore(FDocument, Err));
  AssertFalse('a new pattern: nothing to undo', FDocument.CanUndo and not FDocument.UndoDescription.StartsWith(rsTourChangePrefix));
end;

procedure TTestTourRunner.TestCallerRefusesFilesAndReading;
const
  REFUSED: array[0..5] of string = ('open', 'save', 'export', 'import_variables', 'list_objects', 'no_such_method');
var
  Name, Err: string;
  Params: TJSONObject;
begin
  Params := TJSONObject.Create(['path', '/tmp/x.sloper']);
  try
    for Name in REFUSED do
    begin
      AssertFalse(Name, FCaller.Call(FDocument, Name, Params, Err));
      AssertEquals(Format(rsTourMethodRefused, [Name]), Err);
    end;
  finally
    FreeAndNil(Params);
  end;
  // A refused edit says why
  Params := TJSONObject.Create(['name', 'Nothing']);
  try
    AssertFalse(FCaller.Call(FDocument, 'delete', Params, Err));
    AssertTrue(Err <> '');
  finally
    FreeAndNil(Params);
  end;
end;

procedure TTestTourRunner.TestTourNames;
const
  BAD: array[0..7, 0..1] of string = (
    ('"point": {"tool": "pencil"}', 'tool there is not: pencil'),
    ('"picture": {"image": "a.png", "of": {"tool": "pencil"}}', 'tool there is not: pencil'),
    ('"picture": {"image": "a.png", "of": {"tab": "claude"}}', 'tab there is not: claude'),
    ('"wait": {"tool": "pencil"}', 'tool there is not: pencil'),
    ('"point": {"tab": "claude"}', 'tab there is not: claude'),
    ('"point": {"command": "explode"}', 'command there is not: explode'),
    ('"wait": {"objects": ["Z"]}, "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}]',
    'waits for Z'),
    ('"do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}]', 'Next would skip'));
var
  Err: string;
  Index: integer;
  Other: TTour;
begin
  AssertTrue(Err, CheckTourNames(FTour, FCaller, Err));
  Other := TTour.Create;
  try
    for Index := Low(BAD) to High(BAD) do
    begin
      AssertTrue(Err, Other.LoadFromText('{"format": "tour", "version": 1, "units": "mm", "title": "T", "steps": [' +
        '{"id": "s", "say": "S", ' + BAD[Index, 0] + '}]}', Err));
      AssertFalse(BAD[Index, 0], CheckTourNames(Other, FCaller, Err));
      AssertTrue(Err, Pos(BAD[Index, 1], Err) > 0);
    end;
    AssertTrue(Err, Other.LoadFromText('{"format": "tour", "version": 1, "units": "mm", "title": "T", "steps": [' +
      '{"id": "s", "say": "S", "wait": {"objects": ["A"]}, "do": [{"method": "save", "params": {"path": "x.sloper"}}]}]}', Err));
    AssertFalse(CheckTourNames(Other, FCaller, Err));
    AssertTrue(Err, Pos('may not call save', Err) > 0);
  finally
    FreeAndNil(Other);
  end;
end;

// Loads Text as the tour the runner runs, in place of the usual one
procedure UseTour(Tour: TTour; const Text: string);
var
  Err: string;
begin
  if not Tour.LoadFromText(Text, Err) then
    raise Exception.Create(Err);
end;

procedure TTestTourRunner.TestClicksMakeTheReference;
var
  Err: string;
  B, C: TDraftObject;
begin
  UseTour(FTour, CLICK_TOUR);
  AssertTrue(Err, CheckTourNames(FTour, FCaller, Err));
  AssertTrue(Err, FRunner.GoToStep(High(FTour.Steps), Err));
  AssertTrue('A in open space', FRunner.Reference.FindObject('A') is TFreePoint);
  B := FRunner.Reference.FindObject('B');
  AssertTrue('B level with A', B is TOffsetPoint);
  AssertEquals('placed from A', FRunner.Reference.FindObject('A').Key, TOffsetPoint(B).Base);
  AssertTrue('a Length, level with the start', TOffsetPoint(B).Mode = omPolar);
  AssertEquals('as typed', '30 + 10', FRunner.Reference.FormulaText(B, 'length'));
  AssertTrue('D on the edge', FRunner.Reference.FindObject('D') is TAlongEdgePoint);
  AssertTrue('a placement line', TEdgeObject(FRunner.Reference.FindObject('Line_A_D')).Role = erPlacement);
  AssertNotNull('the corner rounded', FRunner.Reference.FindObject('Corner_A'));
  C := FRunner.Reference.FindObject('C');
  AssertEquals('re-pointed onto A', FRunner.Reference.FindObject('A').Key, TOffsetPoint(C).Base);
end;

// A spot below A and level with B: the nearer, A, unless the click names B
procedure TTestTourRunner.TestClickChoosesBase;

  function BaseOfC(const Click: string): string;
  var
    Err: string;
    Other: TTour;
    Runner: TTourRunner;
    C: TDraftObject;
  begin
    Other := TTour.Create;
    Runner := nil;
    try
      UseTour(Other, '{"format": "tour", "version": 1, "units": "cm", "title": "T", "steps": [' +
        '{"id": "a", "say": "A", "wait": {"objects": ["A", "B"]}, "do": [' +
        '{"method": "add_point", "params": {"type": "freePoint", "name": "A", "x": "0", "y": "0"}},' +
        '{"method": "add_point", "params": {"type": "freePoint", "name": "B", "x": "40", "y": "30"}}]},' +
        '{"id": "c", "say": "C", "wait": {"objects": ["C"], "match": "kind"}, "do": [{"choose": "point"}, ' + Click + ']}]}');
      AssertTrue(Err, CheckTourNames(Other, FCaller, Err));
      // Written back as read
      AssertEquals('base kept', Pos('"base"', Click) > 0, Pos('"base"', Other.SaveToText) > 0);
      Runner := TTourRunner.Create(Other, FCaller);
      AssertTrue(Err, Runner.GoToStep(1, Err));
      C := Runner.Reference.FindObject('C');
      AssertTrue('an offset', C is TOffsetPoint);
      Result := Runner.Reference.FindNode(TOffsetPoint(C).Base).DisplayName;
    finally
      FreeAndNil(Runner);
      FreeAndNil(Other);
    end;
  end;

begin
  AssertEquals('the nearer', 'A', BaseOfC('{"click": {"from": "A", "dx": 0, "dy": 30}}'));
  AssertEquals('as named', 'B', BaseOfC('{"click": {"from": "A", "dx": 0, "dy": 30}, "base": "B"}'));
end;

procedure TTestTourRunner.TestShowMeItemByItem;
var
  Err: string;
  At: TVec2;
  Index: integer;
  UI: TTourUIState;
begin
  UseTour(FTour, CLICK_TOUR);
  AtStep('placement');
  AssertTrue(Err, FRunner.MatchesBefore(FDocument, Err));
  UI := Default(TTourUIState);
  UI.Tool := 'select';
  FRunner.BeginShowMe(UI);
  AssertFalse('choosing has no place', FRunner.ActionPlace(FDocument, 1, At));
  AssertTrue(FRunner.ActionPlace(FDocument, 3, At));
  AssertPointsNear('half way along B to C, in mm', Vec2(400, 150), At);
  for Index := 0 to High(FRunner.Step.Actions) do
    AssertTrue(Err, FRunner.DoAction(FDocument, Index, Err));
  FRunner.EndShowMe;
  AssertEquals('the window follows', 'line', FRunner.ShownUI.Tool);
  AssertEquals('placement', FRunner.ShownUI.DrawAs);
  AssertTrue(FDocument.UndoDescription, FDocument.UndoDescription.StartsWith(rsTourChangePrefix));
  AssertTrue(CheckNow.Message, CheckNow.Status = tsDone);
  // Replay leaves the window as the tour would have it
  AssertTrue(Err, FRunner.Replay(FDocument, FTour.IndexOfStep('corner'), Err));
  AssertEquals('placement', FRunner.ShownUI.DrawAs);
end;

procedure TTestTourRunner.TestActionNamesChecked;
const
  BAD: array[0..4, 0..1] of string = (
    ('{"choose": "pencil"}', 'tool there is not'),
    ('{"open": "claude"}', 'tab there is not'),
    ('{"command": "save"}', 'command there is not'),
    ('{"command": "move"}', 'command there is not'),
    ('{"drawAs": "glitter"}', 'role there is not'));
var
  Err: string;
  Index: integer;
  Other: TTour;
begin
  Other := TTour.Create;
  try
    for Index := Low(BAD) to High(BAD) do
    begin
      UseTour(Other, OneStep(BAD[Index, 0]));
      AssertFalse(BAD[Index, 0], CheckTourNames(Other, FCaller, Err));
      AssertTrue(Err, Pos(BAD[Index, 1], Err) > 0);
    end;
    UseTour(Other, OneStep('{"choose": "select"}, {"open": "variables"}, {"drawAs": "fold"}'));
    AssertTrue(Err, CheckTourNames(Other, FCaller, Err));
  finally
    FreeAndNil(Other);
  end;
end;

procedure TTestTourRunner.TestActionsRefused;
const
  // Each fails when run, saying why
  BAD: array[0..9, 0..1] of string = (
    ('{"choose": "line"}, {"click": {"on": "Z"}}', 'no point Z'),
    ('{"choose": "line"}, {"click": {"x": 0, "y": 5}, "base": "A"}', 'Only the Point tool''s click'),
    ('{"choose": "point"}, {"click": {"x": 0, "y": 5}, "base": "Z"}', 'no point Z to measure from'),
    ('{"choose": "point"}, {"click": {"x": 5, "y": 5}, "base": "A"}', 'not on or lined up'),
    ('{"choose": "line"}, {"click": {"along": "A", "at": 0.5}}', 'no edge A'),
    ('{"choose": "select"}, {"click": {"x": 0, "y": 0}}', 'select tool does not click'),
    ('{"choose": "line"}, {"drag": "A", "to": {"x": 5, "y": 5}}', 'Only the Point tool'),
    ('{"set": "x", "value": "1"}', 'one object selected'),
    ('{"select": ["A"]}, {"set": "type", "value": "Line"}', 'no row type'),
    ('{"select": ["Nobody"]}', 'no Nobody to select'));
var
  Err: string;
  Index: integer;
  Other: TTour;
  Runner: TTourRunner;
begin
  Other := TTour.Create;
  try
    for Index := Low(BAD) to High(BAD) do
    begin
      UseTour(Other, '{"format": "tour", "version": 1, "units": "cm", "title": "T", "steps": [' +
        '{"id": "a", "say": "A", "wait": {"objects": ["A"]}, "do": [{"method": "add_point", "params": {"type": "freePoint", ' +
        '"x": "0", "y": "0"}}]},' + '{"id": "s", "say": "S", "wait": {"tool": "select"}, "do": [' + BAD[Index, 0] + ']}]}');
      Runner := TTourRunner.Create(Other, FCaller);
      try
        AssertFalse(BAD[Index, 0], Runner.GoToStep(1, Err));
        AssertTrue(BAD[Index, 0] + ': ' + Err, Pos(BAD[Index, 1], Err) > 0);
      finally
        FreeAndNil(Runner);
      end;
    end;
  finally
    FreeAndNil(Other);
  end;
end;

procedure TTestTourRunner.TestPlaces;
var
  Place: TTourPlace;
  At: TVec2;
  Err: string;
begin
  AtStep('select');
  Place := Default(TTourPlace);
  Place.Kind := tpFrom;
  Place.Name := 'B';
  Place.DX := 1;
  Place.DY := -2;
  AssertTrue(Err, TourPlaceAt(FDocument.Pattern, Place, At, Err));
  AssertPointsNear('cm, y down', Vec2(210, -20), At);
  Place.Kind := tpAlong;
  Place.Name := 'Line_A_B';
  Place.At := 0.25;
  AssertTrue(Err, TourPlaceAt(FDocument.Pattern, Place, At, Err));
  AssertPointsNear('a quarter along', Vec2(50, 0), At);
  Place.Kind := tpAt;
  Place.DX := 3;
  Place.DY := 4;
  AssertTrue(Err, TourPlaceAt(FDocument.Pattern, Place, At, Err));
  AssertPointsNear('open space', Vec2(30, 40), At);
  Place.Kind := tpOn;
  Place.Name := 'Line_A_B';
  AssertFalse('not a point', TourPlaceAt(FDocument.Pattern, Place, At, Err));
end;

// The repository's folder, above the test program's
function RootFolder: string;
begin
  Result := ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0))));
end;

// Every bundled tour checks, each step's Show me ends it done, and its last
// step gives its tutorial's example pattern
// The tours in data/tours are BUNDLED_TOURS, and each has a suite below
procedure TTestTourRunner.TestEveryBundledTourHasASuite;
const
  WITH_SUITES: array[0..5] of string = ('tote-bag', 'card-wallet', 'skirt-block', 'bodice-block', 'bodice-sleeve',
    'trouser-block');
var
  Search: TSearchRec;
  Name: string;
  Count: integer;
begin
  Count := 0;
  if FindFirst(ConcatPaths([RootFolder, 'data', 'tours', '*' + TOUR_FILE_SUFFIX]), faAnyFile, Search) = 0 then
  try
    repeat
      Inc(Count);
      Name := Copy(Search.Name, 1, Length(Search.Name) - Length(TOUR_FILE_SUFFIX));
      AssertTrue(Name + ' is in BUNDLED_TOURS, for the Tours dialog', AnsiMatchStr(Name, BUNDLED_TOURS));
      AssertTrue(Name + ' has a suite that follows it, such as TTestToteBagTour', AnsiMatchStr(Name, WITH_SUITES));
    until FindNext(Search) <> 0;
  finally
    FindClose(Search);
  end;
  AssertEquals('every bundled tour is there', Length(BUNDLED_TOURS), Count);
  AssertEquals('every bundled tour has a suite', Length(BUNDLED_TOURS), Length(WITH_SUITES));
end;

// A tour with a set starts its pattern with it, in memory under its name
procedure TTestTourRunner.TestTourGivesItsMeasurements;
const
  MEASURED_TOUR = '{"format": "tour", "version": 1, "units": "cm", "title": "Measured", "measurements": {"file": "mini.slm", ' +
    '"set": {"format": "measurements", "version": 1, "units": "mm", "measurements": [{"key": "waist", "value": 660}]}}, ' +
    '"steps": [{"id": "a", "say": "A", "wait": {"objects": ["A"]},' +
    ' "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "@waist / 4", "y": "0"}}]}, {"id": "done", "say": "Done"}]}';
begin
  UseTour(FTour, MEASURED_TOUR);
  AtStep('done');
  AssertTrue('in memory', FDocument.MeasurementsInMemory);
  AssertEquals('under its name', 'mini.slm', FDocument.Pattern.MeasurementFile);
  AssertTrue('read, in the pattern''s unit', Abs(TPointObject(FDocument.Pattern.FindObject('A')).Position.X - 165) < 0.01);
end;

// A tour that carries on from a pattern starts every time with a copy of it,
// a pattern of its own with no file
procedure TTestTourRunner.TestTourStartsFromItsPattern;
const
  IDENTITY = 'a9d27dd4-466a-4988-a917-5754d4ea4b19';
  STARTED_TOUR = '{"format": "tour", "version": 1, "units": "cm", "title": "Started", "pattern": {"format": "pattern", ' +
    '"version": 1, "units": "cm", "identity": "' + IDENTITY + '", "nextId": 2, "variables": [{"id": 1, "name": "width", ' +
    '"formula": "40"}]}, "steps": [{"id": "a", "say": "A", "wait": {"objects": ["A"]},' +
    ' "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "#width / 4", "y": "0"}}]}, {"id": "done", "say": "Done"}]}';
var
  First, Err: string;
begin
  UseTour(FTour, STARTED_TOUR);
  AtStep('a');
  AssertTrue('its variable', Assigned(FDocument.Pattern.FindVariable('width')));
  First := FDocument.Pattern.Identity;
  AssertTrue('an identity of its own', (First <> '') and (First <> IDENTITY));
  AssertEquals('no file', '', FDocument.FileName);
  AssertFalse('nothing to undo', FDocument.CanUndo);
  AtStep('done');
  AssertTrue('built on', Abs(TPointObject(FDocument.Pattern.FindObject('A')).Position.X - 100) < 0.01);
  AssertTrue(Err, FRunner.Replay(FDocument, 0, Err));
  AssertFalse('started again from the pattern', Assigned(FDocument.Pattern.FindObject('A')));
  AssertTrue('with its variable', Assigned(FDocument.Pattern.FindVariable('width')));
  // The user's pattern lacks what the tour started with
  FDocument.NewPattern(muCentimetre);
  AssertFalse(FRunner.MatchesBefore(FDocument, Err));
end;

// The window's Draw as is the user's, not the tour's: Show me draws as the
// tour does, so its result passes the step's check
procedure TTestTourRunner.TestShowMeDrawsAsTheTourDoes;
var
  Err: string;
  UI: TTourUIState;
  Done: boolean;
begin
  UseTour(FTour, CLICK_TOUR);
  AtStep('outline');
  UI := Default(TTourUIState);
  UI.Tool := 'select';
  UI.DrawAs := 'fold';
  UI.Tab := 'objects';
  Done := FRunner.ShowMe(FDocument, UI, Err);
  AssertTrue(Err, Done);
  AssertEquals('the window''s tab stays', 'objects', FRunner.ShownUI.Tab);
  AssertTrue('an outline', TEdgeObject(FDocument.Pattern.FindObject('Line_A_B')).Role = erOutline);
  AssertTrue(CheckWith(FRunner.ShownUI).Message, CheckWith(FRunner.ShownUI).Status = tsDone);
end;

// Typing into a row needs the Properties tab, so the window follows to it
procedure TTestTourRunner.TestSetOpensProperties;
var
  Err: string;
  UI: TTourUIState;
begin
  UseTour(FTour, CLICK_TOUR);
  AtStep('length');
  UI := Default(TTourUIState);
  UI.Tool := 'line';
  UI.Tab := 'variables';
  AssertTrue(Err, FRunner.ShowMe(FDocument, UI, Err));
  AssertEquals('properties', FRunner.ShownUI.Tab);
  AssertTrue(CheckWith(FRunner.ShownUI).Message, CheckWith(FRunner.ShownUI).Status = tsDone);
end;

// Names in formulas are compared ignoring case, for variables as for objects
procedure TTestTourRunner.TestVariableFormulasIgnoreCase;
const
  ROOT_TOUR = '{"format": "tour", "version": 1, "units": "cm", "title": "T", "steps": [{"id": "v", "say": "V", ' +
    '"wait": {"variables": ["w"]}, "do": [{"method": "add_variable", "params": {"name": "w", "formula": "Sqrt(16)"}}]}]}';
begin
  UseTour(FTour, ROOT_TOUR);
  AtStep('v');
  Call('add_variable', '{"name": "w", "formula": "sqrt(16)"}');
  AssertTrue(CheckNow.Message, CheckNow.Status = tsDone);
end;

// A failing item says what is wrong, once, with the step's id
procedure TTestTourRunner.TestItemMessages;
var
  Err: string;
begin
  UseTour(FTour, OneStep('{"command": "nothing"}'));
  AssertFalse(FRunner.GoToStep(0, Err));
  AssertEquals(Format(rsTourCallFailed, ['s', Format(rsTourNoCommand, ['nothing'])]), Err);
  UseTour(FTour, OneStep('{"method": "add_note", "params": {"text": "Hi", "x": "0", "y": "0"}}, {"select": ["Note"]}, ' +
    '{"set": "noteSize", "value": "big"}'));
  AssertFalse(FRunner.GoToStep(0, Err));
  AssertEquals(Format(rsTourCallFailed, ['s', Format(rsTourNotANumber, ['big'])]), Err);
end;

// As the web's placeBubble tests: right of a tool, left of a side tab, below
// a wide target, and above one at the foot, always in the window
// Continue is offered between the first and last steps; the last, or a
// tour once finished, is Finished; a step the tour lost is not started
procedure TTestTourRunner.TestProgressView;
const
  FOUR_STEPS = '{"format": "tour", "version": 1, "units": "cm", "title": "T", "steps": [' +
    '{"id": "a", "say": "A"}, {"id": "b", "say": "B"}, {"id": "c", "say": "C"}, {"id": "d", "say": "D"}]}';
var
  Tour: TTour;
  Err: string;
  Progress: TTourProgress;
  View: TTourProgressView;
begin
  Tour := TTour.Create;
  try
    AssertTrue(Err, Tour.LoadFromText(FOUR_STEPS, Err));
    Progress := Default(TTourProgress);
    View := TourProgressView(Tour, Progress);
    AssertEquals('Not started', View.Text);
    AssertEquals(-1, View.ContinueAt);
    Progress.Name := 'four';
    Progress.Step := 'b';
    View := TourProgressView(Tour, Progress);
    AssertEquals('At step 2 of 4', View.Text);
    AssertEquals(1, View.ContinueAt);
    Progress.Step := 'd';
    View := TourProgressView(Tour, Progress);
    AssertEquals('Finished', View.Text);
    AssertEquals(-1, View.ContinueAt);
    Progress.Step := 'a';
    Progress.Finished := True;
    AssertEquals('Finished', TourProgressView(Tour, Progress).Text);
    Progress.Step := 'gone';
    Progress.Finished := False;
    AssertEquals('Not started', TourProgressView(Tour, Progress).Text);
  finally
    FreeAndNil(Tour);
  end;
end;

// Show me's pace: the default as it always was, four times as long at the
// slowest, a quarter at the fastest, and out of range taken as the end
procedure TTestTourRunner.TestSpeedDelay;
begin
  AssertEquals('the default', 700, TourSpeedDelay(700, TOUR_SPEED_DEFAULT));
  AssertEquals('slowest', 2800, TourSpeedDelay(700, TOUR_SPEED_MIN));
  AssertEquals('fastest', 175, TourSpeedDelay(700, TOUR_SPEED_MAX));
  AssertEquals('a step slower', 1400, TourSpeedDelay(700, 25));
  AssertEquals('below the range', 2800, TourSpeedDelay(700, -10));
  AssertEquals('above the range', 175, TourSpeedDelay(700, 250));
end;

procedure TTestTourRunner.TestBubblePlace;
const
  SIZE: TSize = (cx: 300; cy: 200);
  SMALL: TSize = (cx: 100; cy: 30);
  WINDOW: TSize = (cx: 1000; cy: 700);
var
  Side: TTourBubbleSide;
  At: TPoint;
begin
  At := PlaceTourBubble(Rect(10, 100, 40, 130), SIZE, WINDOW, 14, 8, Side);
  AssertTrue('right of a tool', Side = tbsLeft);
  AssertTrue(At.X > 40);
  AssertTrue((At.Y >= 8) and (At.Y + SIZE.cy <= WINDOW.cy));
  At := PlaceTourBubble(Rect(960, 100, 990, 130), SIZE, WINDOW, 14, 8, Side);
  AssertTrue('left of a side tab', Side = tbsRight);
  AssertTrue(At.X + SIZE.cx < 960);
  At := PlaceTourBubble(Rect(0, 0, 1000, 40), SIZE, WINDOW, 14, 8, Side);
  AssertTrue('below a wide target', Side = tbsTop);
  AssertTrue((At.X >= 8) and (At.X + SIZE.cx <= WINDOW.cx - 8));
  At := PlaceTourBubble(Rect(0, 600, 1000, 690), SIZE, WINDOW, 14, 8, Side);
  AssertTrue('above one at the foot', Side = tbsBottom);
  AssertTrue(At.Y >= 8);
  // A tool beside the Tour panel: level with it, over the panel
  At := PlaceTourBubble(Rect(10, 100, 40, 130), SMALL, WINDOW, 14, 8, Side);
  AssertTrue('right of the tool', Side = tbsLeft);
  AssertEquals('beside it', 54, At.X);
  AssertEquals('level with it', 100, At.Y);
end;

procedure TBundledTourTestCase.SetUp;
begin
  FCaller := TApiTourCaller.Create;
  FDocument := TPatternDocument.Create;
end;

procedure TBundledTourTestCase.TearDown;
begin
  FreeAndNil(FCaller);
  FreeAndNil(FDocument);
end;

procedure TBundledTourTestCase.ShowMeIsDone(const TourName, StepId: string; Document: TPatternDocument; Runner: TTourRunner);
var
  Err: string;
  Done: boolean;
  Checked: TTourCheck;
begin
  Done := Runner.ShowMe(Document, Runner.ShownUI, Err);
  AssertTrue(TourName + ', ' + StepId + ': ' + Err, Done);
  Checked := Runner.Check(Document, Runner.ShownUI);
  AssertTrue(TourName + ', ' + StepId + ' is done: ' + Checked.Message, Checked.Status = tsDone);
end;

procedure TBundledTourTestCase.AssertTourGivesItsExample(const Name: string);
var
  Text, Err: string;
  Tour: TTour;
  Runner: TTourRunner;
  Example: TPattern;
  Index: integer;
  Done: boolean;
begin
  AssertTrue(Err, ReadTextFile(ConcatPaths([RootFolder, 'data', 'tours', Name + TOUR_FILE_SUFFIX]), Text, Err));
  Tour := TTour.Create;
  Runner := nil;
  Example := TPattern.Create;
  try
    Done := Tour.LoadFromText(Text, Err);
    AssertTrue(Name + ': ' + Err, Done);
    Done := CheckTourNames(Tour, FCaller, Err);
    AssertTrue(Name + ': ' + Err, Done);
    Runner := TTourRunner.Create(Tour, FCaller);
    Done := LoadPatternFromFile(Example, ConcatPaths([RootFolder, 'docs', 'examples', Name, Name + '.sloper']), Err);
    AssertTrue(Err, Done);
    // Through the tour once, as a user follows it: each step's Show me works
    // on the pattern the step before left
    Done := Runner.GoToStep(0, Err) and Runner.Replay(FDocument, 0, Err);
    AssertTrue(Name + ': ' + Err, Done);
    for Index := 0 to High(Tour.Steps) do
    begin
      if Index > 0 then
      begin
        Done := Runner.Next(Err);
        AssertTrue(Name + ': ' + Err, Done);
      end;
      if Length(Tour.Steps[Index].Actions) > 0 then
        ShowMeIsDone(Name, Tour.Steps[Index].Id, FDocument, Runner);
    end;
    AssertEquals(Name + ' gives its example', '', string.Join(LineEnding, PatternDifferences(Example, Runner.Reference)));
    AssertEquals(Name + ' gives the user its example', '', string.Join(LineEnding, PatternDifferences(Example, FDocument.Pattern)));
    // A jump to the last step replays the steps before it from the start
    Index := High(Tour.Steps);
    Done := Runner.GoToStep(Index, Err) and Runner.Replay(FDocument, Index, Err);
    AssertTrue(Name + ': ' + Err, Done);
    if Length(Tour.Steps[Index].Actions) > 0 then
      ShowMeIsDone(Name, Tour.Steps[Index].Id, FDocument, Runner);
    AssertEquals(Name + ' gives its example after a jump', '', string.Join(LineEnding, PatternDifferences(Example, Runner.Reference)));
  finally
    FreeAndNil(Runner);
    FreeAndNil(Example);
    FreeAndNil(Tour);
  end;
end;

procedure TTestToteBagTour.TestGivesItsExample;
begin
  AssertTourGivesItsExample('tote-bag');
end;

procedure TTestCardWalletTour.TestGivesItsExample;
begin
  AssertTourGivesItsExample('card-wallet');
end;

procedure TTestSkirtBlockTour.TestGivesItsExample;
begin
  AssertTourGivesItsExample('skirt-block');
end;

procedure TTestBodiceBlockTour.TestGivesItsExample;
begin
  AssertTourGivesItsExample('bodice-block');
end;

procedure TTestBodiceSleeveTour.TestGivesItsExample;
begin
  AssertTourGivesItsExample('bodice-sleeve');
end;

// The user chooses a size as the tour begins, which moves the points the
// clicks are placed from. The tour's own starts at the smallest, so this does
// the tutorial's size and the largest, both against one runner
procedure TBundledTourTestCase.AssertShowMeAtOtherSizes(const Name: string);
const
  SIZE_NAMES: array[0..1] of string = ('12', '16');
var
  Tour: TTour;
  Runner: TTourRunner;
  Documents: array[0..High(SIZE_NAMES)] of TPatternDocument;
  Index, Step: integer;
  Err: string;
  Done: boolean;
begin
  for Index := 0 to High(Documents) do
    Documents[Index] := nil;
  Runner := nil;
  Tour := TTour.Create;
  try
    Done := Tour.LoadFromFile(ConcatPaths([RootFolder, 'data', 'tours', Name + TOUR_FILE_SUFFIX]), Err);
    AssertTrue(Err, Done);
    Runner := TTourRunner.Create(Tour, FCaller);
    Done := Runner.GoToStep(0, Err);
    AssertTrue(Err, Done);
    for Index := 0 to High(Documents) do
    begin
      Documents[Index] := TPatternDocument.Create;
      Done := Runner.Replay(Documents[Index], 0, Err);
      AssertTrue(Err, Done);
      AssertTrue(SIZE_NAMES[Index], Documents[Index].SelectMeasurementSize(SIZE_NAMES[Index]));
    end;
    for Step := 0 to High(Tour.Steps) do
    begin
      if Step > 0 then
      begin
        Done := Runner.Next(Err);
        AssertTrue(Err, Done);
      end;
      if Length(Tour.Steps[Step].Actions) > 0 then
        for Index := 0 to High(Documents) do
          ShowMeIsDone('size ' + SIZE_NAMES[Index], Tour.Steps[Step].Id, Documents[Index], Runner);
    end;
    for Index := 0 to High(Documents) do
      AssertEquals(SIZE_NAMES[Index], '', string.Join(LineEnding, PatternDifferences(Runner.Reference, Documents[Index].Pattern)));
  finally
    for Index := 0 to High(Documents) do
      FreeAndNil(Documents[Index]);
    FreeAndNil(Runner);
    FreeAndNil(Tour);
  end;
end;

procedure TTestBodiceSleeveTour.TestShowMeAtOtherSizes;
begin
  AssertShowMeAtOtherSizes('bodice-sleeve');
end;

procedure TTestTrouserBlockTour.TestGivesItsExample;
begin
  AssertTourGivesItsExample('trouser-block');
end;

procedure TTestTrouserBlockTour.TestShowMeAtOtherSizes;
begin
  AssertShowMeAtOtherSizes('trouser-block');
end;

initialization
  RegisterTest(TTestTourRunner);
  RegisterTest(TTestToteBagTour);
  RegisterTest(TTestCardWalletTour);
  RegisterTest(TTestSkirtBlockTour);
  RegisterTest(TTestBodiceBlockTour);
  RegisterTest(TTestBodiceSleeveTour);
  RegisterTest(TTestTrouserBlockTour);

end.
