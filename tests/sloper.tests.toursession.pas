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

// The editor_tour_ methods, as the web engine serves them: listing tours,
// starting one on the editor's pattern, its state, Next, going to a step and
// Show me
unit Sloper.Tests.TourSession;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, fpjson, Sloper.Tests.TestCase, Sloper.API.EditorServer;

type
  TTestTourSession = class(TOSTestCase)
  private
    FServer: TEditorApiServer;
    FReply: TJSONObject;
    procedure Call(const Method: string; Params: TJSONObject = nil);
    function Answer: TJSONObject;
    function ErrorCode: integer;
    function ErrorMessage: string;
    procedure Start(const Step: string = '');
    // Show me as the web editor does it, item by item; leaves the step's
    // state, or the refusal, as the reply
    procedure ShowMe;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestList;
    procedure TestListDoesNotPlay;
    procedure TestListProgress;
    procedure TestStartMakesANewPattern;
    procedure TestStartRefusesABadTour;
    procedure TestNextWaitsUntilDone;
    procedure TestShowMeAndUndo;
    procedure TestActLooksFirst;
    procedure TestGoToMakesThePatternAgain;
    procedure TestShowMeRefusedWhenSomethingIsMissing;
    procedure TestDiffersSaysHow;
    procedure TestStateGivesTheObjectsPlace;
    procedure TestStateGivesThePicture;
    procedure TestEndAndNotRunning;
    procedure TestNotOfferedAsTools;
    procedure TestActNeedsShowMe;
    procedure TestSteps;
    procedure TestWaitForMaterials;
  end;

implementation

uses
  SysUtils, Sloper.Core.JSON, Sloper.API.Rpc, Sloper.API.MCP, Sloper.Editor.Tour, Sloper.Core.Units, Sloper.Core.Draft,
  Sloper.API.TourSession, Sloper.Core.Tour;

const
  TOUR =
    '{"format": "tour", "version": 1, "units": "cm", "title": "Test", "description": "A test.", ' +
    '"tutorial": "tutorials/tote-bag.md", "steps": [' +
    '{"id": "intro", "say": "Hello"},' +
    '{"id": "tool", "say": "Line tool", "point": {"tool": "line"}, "wait": {"tool": "line"}, "picture": {"image": "t-tool.png"}},' +
    '{"id": "a", "say": "A", "wait": {"objects": ["A"], "match": "kind"},' +
    ' "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}]},' +
    '{"id": "b", "say": "B", "wait": {"objects": ["B"], "match": "kind"},' +
    ' "do": [{"method": "add_point", "params": {"type": "offsetPoint", "base": "A", "mode": "polar", "length": "30", "angle": "0"}}]},' +
    '{"id": "line", "say": "Line", "section": "2-the-body", "wait": {"objects": ["Line_A_B"], "match": "kind"},' +
    ' "do": [{"method": "add_edge", "params": {"type": "line", "start": "A", "end": "B"}}],' +
    ' "more": [{"page": "design/drawing.md#lines-and-curves", "label": "Lines and curves"}, {"page": "design/index.md", "label": "The window"}]},' +
    '{"id": "half", "say": "Half way", "wait": {"objects": ["C"], "match": "kind"},' +
    ' "do": [{"choose": "point"}, {"click": {"along": "Line_A_B", "at": 0.5}}],' +
    ' "picture": {"image": "t-half.png", "of": {"object": "Line_A_B"}, "when": "done", "margin": 0}},' +
    '{"id": "select", "say": "Select", "point": {"object": "Line_A_B"}, "wait": {"select": ["Line_A_B"]},' +
    ' "picture": {"image": "t-select.png", "of": {"canvas": true}}}]}';

procedure TTestTourSession.SetUp;
begin
  FServer := TEditorApiServer.Create;
end;

procedure TTestTourSession.TearDown;
begin
  FreeAndNil(FReply);
  FreeAndNil(FServer);
end;

// Params is freed here
procedure TTestTourSession.Call(const Method: string; Params: TJSONObject);
var
  Err, Text: string;
begin
  FreeAndNil(FReply);
  if Assigned(Params) then
  begin
    Text := Params.AsJSON;
    FreeAndNil(Params);
  end
  else
    Text := '{}';
  if not ParseJSONObject(FServer.HandleLine('{"jsonrpc": "2.0", "id": 1, "method": "' + Method + '", "params": ' + Text + '}'),
    FReply, Err) then
    Fail(Err);
end;

function TTestTourSession.Answer: TJSONObject;
begin
  if not Assigned(FReply.Find('result')) then
    Fail('Expected a result: ' + FReply.AsJSON);
  Result := TJSONObject(FReply.Find('result'));
end;

function TTestTourSession.ErrorCode: integer;
begin
  if not Assigned(FReply.Find('error')) then
    Fail('Expected an error: ' + FReply.AsJSON);
  Result := TJSONObject(FReply.Find('error')).Get('code', 0);
end;

function TTestTourSession.ErrorMessage: string;
begin
  ErrorCode;
  Result := TJSONObject(FReply.Find('error')).Get('message', '');
end;

procedure TTestTourSession.Start(const Step: string);
var
  Params: TJSONObject;
begin
  Params := TJSONObject.Create(['text', TOUR]);
  if Step <> '' then
    Params.Add('step', Step);
  Call('editor_tour_start', Params);
  Answer;
end;

procedure TTestTourSession.ShowMe;
var
  Count, Index: integer;
  UI: TJSONObject;
begin
  Call('editor_tour_actions');
  if Assigned(FReply.Find('error')) then
    Exit;
  Count := Answer.Arrays['actions'].Count;
  UI := nil;
  for Index := 0 to Count - 1 do
  begin
    Call('editor_tour_act', TJSONObject.Create(['index', Index]));
    if Assigned(FReply.Find('error')) then
    begin
      FreeAndNil(UI);
      Exit;
    end;
    FreeAndNil(UI);
    UI := TJSONObject(Answer.Objects['ui'].Clone);
  end;
  if Assigned(UI) then
    Call('editor_tour_state', UI)
  else
    Call('editor_tour_state');
end;

procedure TTestTourSession.TestList;
var
  Tours: TJSONArray;
begin
  Call('editor_tour_list', TJSONObject.Create(['texts', TJSONArray.Create([TOUR, '{"format": "pattern"}',
    StringReplace(TOUR, '"wait": {"tool": "line"}', '"wait": {"tool": "pencil"}', [])])]));
  Tours := Answer.Arrays['tours'];
  AssertEquals(3, Tours.Count);
  AssertEquals('Test', Tours.Objects[0].Strings['title']);
  AssertEquals('A test.', Tours.Objects[0].Strings['description']);
  AssertEquals('cm', Tours.Objects[0].Strings['units']);
  AssertEquals('tutorials/tote-bag.md', Tours.Objects[0].Strings['tutorial']);
  AssertEquals(7, Tours.Objects[0].Integers['steps']);
  AssertTrue('not a tour', Tours.Objects[1].Strings['error'] <> '');
  AssertTrue('no such tool', Pos('pencil', Tours.Objects[2].Strings['error']) > 0);
end;

// Playing every tour would make the list slow to open, so one whose steps fail
// is listed, and refused when it is started
procedure TTestTourSession.TestListDoesNotPlay;
const
  // The step waits for an object its calls do not make
  FAILING = '{"format": "tour", "version": 1, "units": "mm", "title": "T", "steps": [{"id": "s", "say": "S", ' +
    '"wait": {"objects": ["Z"]}, "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}]}]}';
begin
  Call('editor_tour_list', TJSONObject.Create(['texts', TJSONArray.Create([FAILING])]));
  AssertEquals('T', Answer.Arrays['tours'].Objects[0].Get('title', ''));
  Call('editor_tour_start', TJSONObject.Create(['text', FAILING]));
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  AssertTrue(ErrorMessage, Pos('waits for Z', ErrorMessage) > 0);
end;

// The progress given comes back as shown, with the step Continue goes to
procedure TTestTourSession.TestListProgress;
var
  Tours: TJSONArray;
begin
  Call('editor_tour_list', TJSONObject.Create(['texts', TJSONArray.Create([TOUR, TOUR, TOUR]), 'progress',
    TJSONArray.Create([TJSONObject.Create(['step', 'a']), TJSONNull.Create])]));
  Tours := Answer.Arrays['tours'];
  AssertEquals('At step 3 of 7', Tours.Objects[0].Strings['progress']);
  AssertEquals('a', Tours.Objects[0].Strings['continue']);
  AssertEquals('Not started', Tours.Objects[1].Strings['progress']);
  AssertTrue('nothing to continue', Tours.Objects[1].Nulls['continue']);
  AssertEquals('left out', 'Not started', Tours.Objects[2].Strings['progress']);
  AssertEquals(7, Tours.Objects[0].Arrays['stepList'].Count);
  AssertEquals('tool', Tours.Objects[0].Arrays['stepList'].Objects[1].Strings['id']);
  AssertEquals('Line tool', Tours.Objects[0].Arrays['stepList'].Objects[1].Strings['line']);
end;

procedure TTestTourSession.TestStartMakesANewPattern;
begin
  Call('add_variable', TJSONObject.Create(['name', 'old', 'formula', '1']));
  Start;
  AssertEquals(0, Answer.Integers['index']);
  AssertEquals(7, Answer.Integers['count']);
  AssertEquals('intro', Answer.Strings['id']);
  AssertEquals('Hello', Answer.Strings['say']);
  AssertTrue('no point', Answer.Nulls['point']);
  AssertTrue('no wait', Answer.Nulls['wait']);
  AssertFalse(Answer.Booleans['showMe']);
  AssertEquals('waiting', Answer.Strings['status']);
  AssertEquals('no section: the tutorial''s top', 'tutorials/tote-bag/', Answer.Strings['readMore']);
  AssertEquals('no other pages', 0, Answer.Arrays['more'].Count);
  AssertTrue(FServer.Document.Pattern.Units = muCentimetre);
  AssertEquals('the old pattern is gone', 0, FServer.Document.Pattern.VariableCount);
  // Started at a step, with what comes before it
  Start('line');
  AssertEquals(4, Answer.Integers['index']);
  AssertNotNull(FServer.Document.Pattern.FindObject('B'));
  AssertNull(FServer.Document.Pattern.FindObject('Line_A_B'));
  AssertTrue(Answer.Booleans['showMe']);
  AssertEquals('Line_A_B', Answer.Objects['wait'].Arrays['objects'].Strings[0]);
  AssertEquals('kind', Answer.Objects['wait'].Strings['match']);
  // The links, under the guide's address
  AssertEquals('tutorials/tote-bag/#2-the-body', Answer.Strings['readMore']);
  AssertEquals(2, Answer.Arrays['more'].Count);
  AssertEquals('Lines and curves', Answer.Arrays['more'].Objects[0].Strings['label']);
  AssertEquals('design/drawing/#lines-and-curves', Answer.Arrays['more'].Objects[0].Strings['link']);
  AssertEquals('design/', Answer.Arrays['more'].Objects[1].Strings['link']);
end;

procedure TTestTourSession.TestStartRefusesABadTour;
begin
  Call('editor_tour_start', TJSONObject.Create(['text', '{"format": "tour"}']));
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('editor_tour_start', TJSONObject.Create(['text', TOUR, 'step', 'nothing']));
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
  Call('editor_tour_state');
  AssertEquals('no tour left running', RPC_REFUSED, ErrorCode);
end;

procedure TTestTourSession.TestNextWaitsUntilDone;
begin
  Start;
  Call('editor_tour_next');
  AssertEquals('a step with no wait goes on', 'tool', Answer.Strings['id']);
  AssertEquals('line', Answer.Objects['point'].Strings['tool']);
  Call('editor_tour_next', TJSONObject.Create(['tool', 'select']));
  AssertEquals(RPC_REFUSED, ErrorCode);
  Call('editor_tour_state', TJSONObject.Create(['tool', 'line']));
  AssertEquals('done', Answer.Strings['status']);
  Call('editor_tour_next', TJSONObject.Create(['tool', 'line']));
  AssertEquals('a', Answer.Strings['id']);
end;

procedure TTestTourSession.TestShowMeAndUndo;
begin
  Start('a');
  ShowMe;
  AssertEquals('done', Answer.Strings['status']);
  AssertNotNull(FServer.Document.Pattern.FindObject('A'));
  AssertTrue(FServer.Document.UndoDescription.StartsWith(rsTourChangePrefix));
  Call('undo');
  Call('editor_tour_state');
  AssertEquals('waiting', Answer.Strings['status']);
  ShowMe;
  Call('editor_tour_next');
  AssertEquals('b', Answer.Strings['id']);
end;

procedure TTestTourSession.TestActLooksFirst;
var
  Undos: string;
begin
  Start('half');
  Call('editor_tour_actions', TJSONObject.Create(['tool', 'select']));
  AssertEquals(2, Answer.Arrays['actions'].Count);
  AssertEquals('point', Answer.Arrays['actions'].Objects[0].Strings['choose']);
  Call('editor_tour_act', TJSONObject.Create(['index', 1, 'look', True]));
  AssertNear('half way along A to B, in mm', 150, Answer.Objects['place'].Floats['x']);
  AssertNull('only looked', FServer.Document.Pattern.FindObject('C'));
  Call('editor_tour_act', TJSONObject.Create(['index', 0]));
  AssertTrue('choosing has no place', Answer.Nulls['place']);
  AssertEquals('the window follows', 'point', Answer.Objects['ui'].Strings['tool']);
  Call('editor_tour_act', TJSONObject.Create(['index', 1]));
  AssertNotNull('clicked', FServer.Document.Pattern.FindObject('C'));
  AssertTrue('on the edge', FServer.Document.Pattern.FindObject('C') is TAlongEdgePoint);
  AssertTrue('labelled', FServer.Document.UndoDescription.StartsWith(rsTourChangePrefix));
  Undos := FServer.Document.UndoDescription;
  AssertEquals('selected', 1, Answer.Objects['ui'].Arrays['selection'].Count);
  Call('editor_tour_state');
  AssertEquals(Undos, 'done', Answer.Strings['status']);
  Call('editor_tour_act', TJSONObject.Create(['index', 0]));
  AssertEquals('Show me has ended', rsTourNotShowing, ErrorMessage);
  Call('editor_tour_actions');
  Call('editor_tour_act', TJSONObject.Create(['index', 2]));
  AssertEquals('no such item', RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestTourSession.TestGoToMakesThePatternAgain;
begin
  Start('select');
  Call('delete', TJSONObject.Create(['name', 'Line_A_B']));
  Call('editor_tour_goto', TJSONObject.Create(['step', 'select']));
  AssertEquals(6, Answer.Integers['index']);
  AssertNotNull('made again', FServer.Document.Pattern.FindObject('Line_A_B'));
  Call('editor_tour_state', TJSONObject.Create(['selection', TJSONArray.Create([FServer.Document.Pattern.FindObject('Line_A_B').Key])]));
  AssertEquals('done', Answer.Strings['status']);
  AssertTrue(Answer.Booleans['last']);
  Call('editor_tour_next');
  AssertEquals('the end', RPC_REFUSED, ErrorCode);
  Call('editor_tour_goto', TJSONObject.Create(['step', 'b']));
  AssertNull('back', FServer.Document.Pattern.FindObject('B'));
  Call('editor_tour_goto', TJSONObject.Create(['step', 'nothing']));
  AssertEquals(RPC_INVALID_PARAMS, ErrorCode);
end;

procedure TTestTourSession.TestShowMeRefusedWhenSomethingIsMissing;
begin
  Start('line');
  Call('delete', TJSONObject.Create(['name', 'B']));
  ShowMe;
  AssertTrue(ErrorMessage, Pos('B is not in the pattern', ErrorMessage) = 1);
  AssertNull('nothing made', FServer.Document.Pattern.FindObject('Line_A_B'));
end;

procedure TTestTourSession.TestDiffersSaysHow;
begin
  Start('b');
  Call('add_point', TJSONObject.Create(['type', 'freePoint', 'x', '30', 'y', '0']));
  Call('editor_tour_state');
  AssertEquals('differs', Answer.Strings['status']);
  AssertEquals('B should be: Offset point (it is: Free point)', Answer.Strings['message']);
end;

// An object the step points at is placed at its middle, an edge as a
// point, so the web's bubble finds it as the desktop's does (#292)
procedure TTestTourSession.TestStateGivesTheObjectsPlace;
var
  Place: TJSONObject;
begin
  Start('tool');
  AssertTrue('a tool has no place', Answer.Find('place') is TJSONNull);
  Start('select');
  Place := Answer.Objects['place'];
  AssertEquals('x', 150, Place.Floats['x'], FINE_TOLERANCE);
  AssertEquals('y', 0, Place.Floats['y'], FINE_TOLERANCE);
  Call('rename', TJSONObject.Create(['name', 'Line_A_B', 'newName', 'Top']));
  Answer;
  Call('editor_tour_state');
  AssertTrue('none once it is not there', Answer.Find('place') is TJSONNull);
end;

procedure TTestTourSession.TestStateGivesThePicture;
var
  Picture: TJSONObject;
begin
  Start;
  AssertTrue('none for a step without one', Answer.Find('picture') is TJSONNull);
  // The step's point, as it begins, with the usual margin
  Start('tool');
  Picture := Answer.Objects['picture'];
  AssertEquals('t-tool.png', Picture.Strings['image']);
  AssertFalse(Picture.Booleans['canvas']);
  AssertEquals('line', Picture.Objects['of'].Strings['tool']);
  AssertEquals('start', Picture.Strings['when']);
  AssertEquals(TOUR_PICTURE_MARGIN, Picture.Integers['margin']);
  AssertTrue('a tool has no place', Picture.Find('place') is TJSONNull);
  // An object of its own, with its place
  Start('half');
  Picture := Answer.Objects['picture'];
  AssertEquals('Line_A_B', Picture.Objects['of'].Strings['object']);
  AssertEquals('done', Picture.Strings['when']);
  AssertEquals(0, Picture.Integers['margin']);
  AssertEquals('x', 150, Picture.Objects['place'].Floats['x'], FINE_TOLERANCE);
  // The canvas, framing no target
  Start('select');
  Picture := Answer.Objects['picture'];
  AssertTrue(Picture.Booleans['canvas']);
  AssertTrue(Picture.Find('of') is TJSONNull);
end;

procedure TTestTourSession.TestEndAndNotRunning;
begin
  Call('editor_tour_state');
  AssertEquals(RPC_REFUSED, ErrorCode);
  Start('b');
  Call('editor_tour_end');
  AssertTrue(Answer.Booleans['ended']);
  AssertNotNull('the pattern stays', FServer.Document.Pattern.FindObject('A'));
  ShowMe;
  AssertEquals(RPC_REFUSED, ErrorCode);
end;

procedure TTestTourSession.TestNotOfferedAsTools;
var
  Tools: TJSONArray;
  Index: integer;
  ToolName: string;
begin
  Tools := McpTools;
  try
    for Index := 0 to Tools.Count - 1 do
    begin
      ToolName := Tools.Objects[Index].Strings['name'];
      AssertFalse(ToolName, ToolName.StartsWith('editor_tour'));
    end;
  finally
    FreeAndNil(Tools);
  end;
end;

// Show me's items are done only after editor_tour_actions has begun it, and
// moving to a step ends it
procedure TTestTourSession.TestActNeedsShowMe;
begin
  Start('half');
  Call('editor_tour_act', TJSONObject.Create(['index', 0]));
  AssertEquals('not begun', rsTourNotShowing, ErrorMessage);
  Call('editor_tour_actions');
  Call('editor_tour_act', TJSONObject.Create(['index', 0]));
  Answer;
  Call('editor_tour_goto', TJSONObject.Create(['step', 'half']));
  Call('editor_tour_act', TJSONObject.Create(['index', 1]));
  AssertEquals('ended by going to a step', rsTourNotShowing, ErrorMessage);
  AssertNull('nothing clicked', FServer.Document.Pattern.FindObject('C'));
end;

// Every step's id and text, for Back and Start from step
procedure TTestTourSession.TestSteps;
begin
  Call('editor_tour_steps');
  AssertEquals('no tour', RPC_REFUSED, ErrorCode);
  Start('b');
  Call('editor_tour_steps');
  AssertEquals(7, Answer.Arrays['steps'].Count);
  AssertEquals('intro', Answer.Arrays['steps'].Objects[0].Strings['id']);
  AssertEquals('Line tool', Answer.Arrays['steps'].Objects[1].Strings['say']);
end;

// A step that waits for a material, as the tote bag's Materials step: the
// tour starts at it, and the check compares the materials
procedure TTestTourSession.TestWaitForMaterials;
const
  MATERIAL_TOUR =
    '{"format": "tour", "version": 1, "units": "cm", "title": "M", "steps": [{"id": "a", "say": "a"}, ' +
    '{"id": "m", "say": "m", "wait": {"materials": ["Main"]}, ' +
    '"do": [{"method": "set_material", "params": {"material": "Main", "fabric": "canvas"}}]}]}';
begin
  Call('editor_tour_start', TJSONObject.Create(['text', MATERIAL_TOUR, 'step', 'm']));
  AssertEquals('differs', Answer.Strings['status']);
  Call('set_material', TJSONObject.Create(['material', 'Main', 'fabric', 'canvas']));
  Call('editor_tour_state');
  AssertEquals('done', Answer.Strings['status']);
end;

initialization
  RegisterTest(TTestTourSession);
end.
