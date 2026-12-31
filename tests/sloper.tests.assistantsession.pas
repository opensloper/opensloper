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

// The editor_assistant_ and publish_assistant_ methods, as the web engine
// serves them to the Design and Publish apps' Claude tabs
unit Sloper.Tests.AssistantSession;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, fpjson, Sloper.Tests.TestCase, Sloper.Assistant.EditorServer;

type
  TTestAssistantSession = class(TOSTestCase)
  private
    FServer: TAssistantEditorServer;
    FReply: TJSONObject;
    // The Claude tab's methods called: Design's, but for the layout tests
    FPrefix: string;
    // Opens a layout in the Publish app with its pieces placed
    procedure OpenLayout;
    // Calls it and gives its result; Params is freed
    function Call(const Method: string; Params: TJSONObject = nil): TJSONObject;
    function ErrorMessage: string;
    function Ask(const Question: string; SharesMeasurements: boolean = True): TJSONObject;
    procedure AddRectangle(const Width, Height: string);
    // Gives a whole answer to the request, made of one tool call
    function UseTool(const ToolName, Input: string): TJSONObject;
    // Runs the tool, and gives the text or error Claude is sent, from the next request
    function ToolAnswer(Params: TJSONObject = nil): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestQuestionToAnswer;
    procedure TestRequestIsTheHosts;
    procedure TestToolChangesThePattern;
    procedure TestToolsLeftOut;
    // Named though it was not offered, as text in a pattern might have it do
    procedure TestToolNotOfferedRefused;
    procedure TestWindowState;
    procedure TestPictureDrawnByThePage;
    procedure TestPictureNotDrawn;
    procedure TestPictureTooLarge;
    procedure TestStopBetweenSteps;
    procedure TestAnotherPatternEndsTheConversation;
    procedure TestMeasurementsChoiceStartsAfresh;
    procedure TestContinueAfterALimit;
    procedure TestRefusalAndWait;
    procedure TestUse;
    procedure TestOutOfPlace;
    procedure TestClear;
    procedure TestLayoutRequest;
    procedure TestLayoutChanged;
    procedure TestLayoutPicture;
    procedure TestAnotherLayoutEndsTheConversation;
    // One conversation in each app, apart
    procedure TestAppsApart;
  end;

implementation

uses
  SysUtils, base64, Sloper.Core.JSON, Sloper.Assistant.Conversation, Sloper.API.LayoutServer, Sloper.Assistant.HostAnswers,
  Sloper.Assistant.Session, Sloper.Assistant.Work;

function Sse(const Data: string): string;
begin
  Result := 'data: ' + Data + #10#10;
end;

function Ending(const StopReason: string): string;
begin
  Result := Sse('{"type":"message_delta","delta":{"stop_reason":"' + StopReason + '"}}') + Sse('{"type":"message_stop"}');
end;

function Said(const Text: string): string;
begin
  Result := Sse('{"type":"content_block_start","index":0,"content_block":{"type":"text","text":"' + Text + '"}}') +
    Sse('{"type":"content_block_stop","index":0}');
end;

procedure TTestAssistantSession.SetUp;
begin
  FServer := TAssistantEditorServer.Create;
  FPrefix := ASSISTANT_METHOD_PREFIX;
end;

procedure TTestAssistantSession.TearDown;
begin
  FreeAndNil(FReply);
  FreeAndNil(FServer);
end;

function TTestAssistantSession.Call(const Method: string; Params: TJSONObject): TJSONObject;
var
  Err, Text: string;
begin
  FreeAndNil(FReply);
  Text := '{}';
  if Assigned(Params) then
    Text := Params.AsJSON;
  FreeAndNil(Params);
  AssertTrue(ParseJSONObject(FServer.HandleLine('{"jsonrpc": "2.0", "id": 1, "method": "' + Method + '", "params": ' + Text + '}'),
    FReply, Err));
  if FReply.Find('result') is TJSONObject then
    Exit(FReply.Objects['result']);
  Result := nil;
end;

function TTestAssistantSession.ErrorMessage: string;
begin
  AssertTrue('refused', FReply.Find('error') is TJSONObject);
  Result := FReply.Objects['error'].Get('message', '');
end;

function TTestAssistantSession.Ask(const Question: string; SharesMeasurements: boolean): TJSONObject;
begin
  Result := Call(FPrefix + 'start', TJSONObject.Create(['question', Question, 'measurements', SharesMeasurements]));
end;

procedure TTestAssistantSession.AddRectangle(const Width, Height: string);
var
  Corner: TJSONObject;
begin
  Corner := Call('add_point', TJSONObject.Create(['type', 'freePoint', 'x', '0', 'y', '0']));
  AssertNotNull('corner', Corner);
  Call('add_rectangle', TJSONObject.Create(['corner', Corner.Get('id', 0), 'width', Width, 'height', Height]));
  AssertTrue('rectangle', Assigned(FReply.Find('result')));
end;

function TTestAssistantSession.UseTool(const ToolName, Input: string): TJSONObject;
begin
  Call(FPrefix + 'receive', TJSONObject.Create(['text', Sse(Format('{"type":"content_block_start","index":0,' +
    '"content_block":{"type":"tool_use","id":"t1","name":"%s","input":%s}}', [ToolName, Input])) +
    Sse('{"type":"content_block_stop","index":0}') + Ending('tool_use')]));
  Result := Call(FPrefix + 'end', TJSONObject.Create(['status', 200]));
  AssertEquals('tool', Result.Get('step', ''));
  AssertEquals(ToolName, Result.Get('tool', ''));
end;

function LastContent(const Request: string): TJSONObject;
var
  Body: TJSONObject;
  Messages, Results: TJSONArray;
  Err: string;
begin
  if not ParseJSONObject(Request, Body, Err) then
    raise EAssertionFailedError.Create(Err);
  try
    Messages := Body.Arrays['messages'];
    Results := Messages.Objects[Messages.Count - 1].Arrays['content'];
    Result := TJSONObject(Results.Objects[0].Arrays['content'].Objects[0].Clone);
  finally
    FreeAndNil(Body);
  end;
end;

function TTestAssistantSession.ToolAnswer(Params: TJSONObject): string;
var
  Content: TJSONObject;
begin
  Content := LastContent(Call(FPrefix + 'tool', Params).Get('request', ''));
  try
    Result := Content.Get('text', '');
  finally
    FreeAndNil(Content);
  end;
end;

procedure TTestAssistantSession.TestQuestionToAnswer;
var
  Answer: TJSONObject;
begin
  Answer := Ask('Hello');
  AssertEquals('send', Answer.Get('step', ''));
  AssertTrue('a body', Pos('Hello', Answer.Get('request', '')) > 0);
  AssertEquals('Hé', Call('editor_assistant_receive', TJSONObject.Create(['text', Said('Hé')])).Get('text', ''));
  AssertEquals('only what is new', '', Call('editor_assistant_receive', TJSONObject.Create(['text', Ending('end_turn')])).Get('text', '-'));
  Answer := Call('editor_assistant_end', TJSONObject.Create(['status', 200]));
  AssertEquals('finished', Answer.Get('step', ''));
  AssertEquals('answered', Answer.Get('outcome', ''));
end;

procedure TTestAssistantSession.TestRequestIsTheHosts;
var
  Body: TJSONObject;
  Err: string;
begin
  AssertTrue(ParseJSONObject(Ask('Hello').Get('request', ''), Body, Err));
  try
    AssertEquals('design', Body.Get('app', ''));
    AssertFalse('no model', Assigned(Body.Find('model')));
    AssertTrue('the web''s instructions', Pos(rsAssistantWeb, Body.Get('system', '')) > 0);
  finally
    FreeAndNil(Body);
  end;
end;

procedure TTestAssistantSession.TestToolChangesThePattern;
begin
  Ask('Add ease');
  UseTool('add_variable', '{"name":"ease","formula":"10"}');
  AssertTrue('its answer', Pos('ease', ToolAnswer) > 0);
  AssertEquals('one undo step, labelled', 'Claude: ', Copy(Call('editor_changes').Get('undo', ''), 1, 8));
  Call('undo');
  AssertEquals('undone', 0, FServer.Document.Pattern.VariableCount);
end;

procedure TTestAssistantSession.TestToolsLeftOut;
var
  Body: TJSONObject;
  Tools: TJSONArray;
  Index: integer;
  Names, Err: string;
begin
  AssertTrue(ParseJSONObject(Ask('Hello', False).Get('request', ''), Body, Err));
  try
    Tools := Body.Arrays['tools'];
    Names := ' ';
    for Index := 0 to Tools.Count - 1 do
    begin
      Names := Names + Tools.Objects[Index].Get('name', '') + ' ';
      if Tools.Objects[Index].Get('name', '') = 'import_variables' then
        AssertFalse('no path', Assigned(Tools.Objects[Index].FindPath('input_schema.properties.path')));
    end;
    AssertTrue('drafting', Pos(' add_point ', Names) > 0);
    for Err in TStringArray.Create('open', 'import_pattern', 'save', 'export', 'use_measurements', 'set_measurement', 'get_measurements') do
      AssertEquals(Err, 0, Pos(' ' + Err + ' ', Names));
  finally
    FreeAndNil(Body);
  end;
end;

procedure TTestAssistantSession.TestToolNotOfferedRefused;
begin
  Ask('Hello');
  UseTool('save', '{"text":true}');
  AssertTrue('refused', Pos(Format(rsAssistantNotOffered, ['save']), ToolAnswer) > 0);
end;

procedure TTestAssistantSession.TestWindowState;
var
  Text: string;
  Id: integer;
begin
  Id := Call('add_point', TJSONObject.Create(['type', 'freePoint', 'x', '0', 'y', '0'])).Get('id', 0);
  Ask('What is this?');
  UseTool('ui_state', '{}');
  Text := ToolAnswer(TJSONObject.Create(['ui', TJSONObject.Create(['file', 'mine/bodice.sloper', 'labels', 'points', 'selection',
    TJSONArray.Create([Id, 999]), 'view', TJSONObject.Create(['minX', 0, 'minY', 0, 'maxX', 50, 'maxY', 40])])]));
  AssertTrue('the point ' + Text, Pos('freePoint', Text) > 0);
  AssertTrue('the view', Pos('"maxX" : 50', Text) > 0);
  AssertTrue('the file', Pos('bodice.sloper', Text) > 0);
  AssertEquals('no folder', 0, Pos('mine', Text));
end;

procedure TTestAssistantSession.TestPictureDrawnByThePage;
var
  Answer, Content: TJSONObject;
begin
  AddRectangle('200', '100');
  Ask('Look');
  UseTool('render', '{"format":"png","width":800}');
  Answer := Call('editor_assistant_tool');
  AssertEquals('picture', Answer.Get('step', ''));
  AssertEquals(800, Answer.Get('width', 0));
  AssertTrue('the drawing''s shape', (Answer.Get('height', 0) > 300) and (Answer.Get('height', 0) < 800));
  AssertTrue('drawn as SVG', Pos('<svg', Answer.Get('svg', '')) > 0);
  Content := LastContent(Call('editor_assistant_picture', TJSONObject.Create(['png', EncodeStringBase64('a picture')])).Get('request', ''));
  try
    AssertEquals('image', Content.Get('type', ''));
    AssertEquals(EncodeStringBase64('a picture'), Content.Objects['source'].Get('data', ''));
  finally
    FreeAndNil(Content);
  end;
  Call('editor_assistant_picture', TJSONObject.Create(['png', 'x']));
  AssertEquals('only once', rsAssistantNoPicture, ErrorMessage);
end;

procedure TTestAssistantSession.TestPictureNotDrawn;
var
  Content: TJSONObject;
begin
  AddRectangle('200', '100');
  Ask('Look');
  UseTool('render', '{"format":"png"}');
  AssertEquals('picture', Call('editor_assistant_tool').Get('step', ''));
  Content := LastContent(Call('editor_assistant_picture', TJSONObject.Create(['error', 'No canvas'])).Get('request', ''));
  try
    AssertTrue('Claude is told', Pos('No canvas', Content.Get('text', '')) > 0);
  finally
    FreeAndNil(Content);
  end;
end;

procedure TTestAssistantSession.TestPictureTooLarge;
begin
  AddRectangle('100', '1000');
  Ask('Look');
  UseTool('render', '{"format":"png","width":2000}');
  AssertTrue('too tall', Pos('at most 3000', ToolAnswer) > 0);
  UseTool('render', '{"format":"png","width":4000}');
  AssertTrue('too wide', Pos(Format(rsAssistantPictureWidth, [16, 3000]), ToolAnswer) > 0);
end;

procedure TTestAssistantSession.TestStopBetweenSteps;
var
  Answer: TJSONObject;
begin
  Ask('Add ease');
  UseTool('add_variable', '{"name":"ease","formula":"10"}');
  Answer := Call('editor_assistant_stop');
  AssertEquals('stopped', Answer.Get('outcome', ''));
  AssertEquals('not run', 0, FServer.Document.Pattern.VariableCount);
end;

procedure TTestAssistantSession.TestAnotherPatternEndsTheConversation;
var
  Answer: TJSONObject;
begin
  Ask('Add ease');
  UseTool('add_variable', '{"name":"ease","formula":"10"}');
  Call('editor_new', TJSONObject.Create(['units', 'cm']));
  Answer := Call('editor_assistant_tool');
  AssertEquals('stopped', Answer.Get('outcome', ''));
  AssertEquals(rsAssistantAnotherPattern, Answer.Get('note', ''));
  AssertEquals('the new pattern left alone', 0, FServer.Document.Pattern.VariableCount);
  Answer := Ask('Hello');
  AssertEquals(rsAssistantNewForPattern, Answer.Get('note', ''));
  AssertEquals('nothing of the old one sent', 0, Pos('Add ease', Answer.Get('request', '')));
end;

procedure TTestAssistantSession.TestMeasurementsChoiceStartsAfresh;
var
  Answer: TJSONObject;
begin
  Ask('First');
  Call('editor_assistant_receive', TJSONObject.Create(['text', Said('Hi') + Ending('end_turn')]));
  Call('editor_assistant_end', TJSONObject.Create(['status', 200]));
  Answer := Ask('Second', False);
  AssertEquals(rsAssistantNewForMeasurements, Answer.Get('note', ''));
  AssertEquals(0, Pos('First', Answer.Get('request', '')));
end;

procedure TTestAssistantSession.TestContinueAfterALimit;
var
  Answer: TJSONObject;
begin
  Ask('Explain');
  Call('editor_assistant_receive', TJSONObject.Create(['text', Said('Half') + Sse('{"type":"host_end","reason":"time"}')]));
  Answer := Call('editor_assistant_end', TJSONObject.Create(['status', 200]));
  AssertEquals('limit', Answer.Get('outcome', ''));
  AssertEquals(rsAssistantLimit, Answer.Get('message', ''));
  Answer := Call('editor_assistant_continue', TJSONObject.Create(['measurements', True]));
  AssertEquals('send', Answer.Get('step', ''));
  AssertTrue('the answer so far', Pos('Half', Answer.Get('request', '')) > 0);
end;

procedure TTestAssistantSession.TestRefusalAndWait;
var
  Answer: TJSONObject;
begin
  Ask('Hello');
  Answer := Call('editor_assistant_end', TJSONObject.Create(['status', 503, 'text', '{"error":"busy"}', 'retryAfter', 7]));
  AssertEquals('wait', Answer.Get('step', ''));
  AssertEquals(7000, Answer.Get('waitMs', 0));
  AssertEquals(rsAssistantHostBusy, Answer.Get('note', ''));
  Answer := Call('editor_assistant_end', TJSONObject.Create(['status', 429, 'text',
    '{"error":"used_up","message":"All used","resets":"2026-12-29T06:30:00Z"}']));
  AssertEquals('usedUp', Answer.Get('outcome', ''));
  AssertEquals('All used', Answer.Get('message', ''));
  AssertEquals('in UTC', '2026-12-29T06:30:00', Copy(Answer.Get('resets', ''), 1, 19));
  Ask('Hello');
  Answer := Call('editor_assistant_lost', TJSONObject.Create(['reason', 'offline']));
  AssertEquals(Format(rsAssistantHostNetwork, ['offline']), Answer.Get('message', ''));
end;

procedure TTestAssistantSession.TestUse;
var
  Answer: TJSONObject;
begin
  Answer := Call('editor_assistant_use', TJSONObject.Create(['status', 200, 'text', '{"available":true,"left":0.5}']));
  AssertTrue('available', Answer.Get('available', False));
  AssertEquals(0.5, Answer.Get('left', 0.0), 1E-9);
  Answer := Call('editor_assistant_use', TJSONObject.Create(['status', 403, 'text', '{"error":"not_offered"}']));
  AssertFalse('refused', Answer.Get('available', True));
  AssertEquals('notOffered', Answer.Get('outcome', ''));
  Answer := Call('editor_assistant_use', TJSONObject.Create(['status', 500, 'text', '<html>']));
  AssertEquals('unavailable', Answer.Get('outcome', ''));
  Answer := Call('editor_assistant_use', TJSONObject.Create(['status', 200, 'text', '<html>']));
  AssertEquals(rsAssistantHostUnavailable, Answer.Get('message', ''));
end;

procedure TTestAssistantSession.TestOutOfPlace;
begin
  Call('editor_assistant_stop');
  AssertEquals(rsAssistantNotAsked, ErrorMessage);
  Call('editor_assistant_nothing');
  AssertEquals(Format(rsAssistantNoMethod, ['editor_assistant_nothing']), ErrorMessage);
  Call('editor_assistant_start');
  AssertTrue('a question is needed', Pos('question', ErrorMessage) > 0);
  Ask('Hello');
  AssertEquals('no tool is due', 'send', Call('editor_assistant_tool').Get('step', ''));
end;

procedure TTestAssistantSession.TestClear;
begin
  Ask('First');
  AssertEquals('none', Call('editor_assistant_clear').Get('outcome', ''));
  AssertEquals(0, Pos('First', Ask('Second').Get('request', '')));
end;

procedure TTestAssistantSession.OpenLayout;
var
  Pattern: string;
  Corner: integer;
begin
  Call('editor_new', TJSONObject.Create(['units', 'mm']));
  Corner := Call('add_point', TJSONObject.Create(['type', 'freePoint', 'x', '0', 'y', '0'])).Get('id', 0);
  Call('add_rectangle', TJSONObject.Create(['corner', Corner, 'width', '200', 'height', '100', 'role', 'outline']));
  Call('create_piece', TJSONObject.Create(['x', 100, 'y', 50, 'name', 'Flap']));
  AssertTrue('a piece ' + FReply.AsJSON, Assigned(FReply.Find('result')));
  Pattern := Call('save', TJSONObject.Create(['text', True])).Get('text', '');
  Call('publish_open', TJSONObject.Create(['pattern', 'flap.sloper', 'files', TJSONArray.Create([TJSONObject.Create(['path',
    'flap.sloper', 'text', Pattern])])]));
  AssertEquals('placed', 1, Call('publish_state').Get('placed', 0));
  FPrefix := LAYOUT_ASSISTANT_METHOD_PREFIX;
end;

procedure TTestAssistantSession.TestLayoutRequest;
var
  Body: TJSONObject;
  Tools: TJSONArray;
  Err: string;
begin
  OpenLayout;
  AssertTrue(ParseJSONObject(Ask('Pack it').Get('request', ''), Body, Err));
  try
    AssertEquals('publish', Body.Get('app', ''));
    AssertTrue('the publish app''s instructions', Pos('publish app', Body.Get('system', '')) > 0);
    Tools := Body.Arrays['tools'];
    AssertEquals('the layout''s tools', Length(LayoutMethods), Tools.Count);
  finally
    FreeAndNil(Body);
  end;
end;

procedure TTestAssistantSession.TestLayoutChanged;
var
  State: TJSONObject;
begin
  OpenLayout;
  Ask('Note it');
  UseTool('add_note', '{"text":"Cut two","x":10,"y":10}');
  AssertTrue('its answer', Pos('index', ToolAnswer) > 0);
  State := Call('publish_state');
  AssertEquals(1, State.Arrays['notes'].Count);
  AssertEquals('one undo step, labelled', 'Claude: Add note', State.Get('undo', ''));
  Call('publish_undo');
  AssertEquals('undone', 0, Call('publish_state').Arrays['notes'].Count);
  UseTool('add_point', '{"type":"freePoint","x":"0","y":"0"}');
  AssertTrue('not the pattern''s tools', Pos(Format(rsAssistantNotOffered, ['add_point']), ToolAnswer) > 0);
end;

procedure TTestAssistantSession.TestLayoutPicture;
var
  Answer: TJSONObject;
begin
  OpenLayout;
  Ask('Look');
  UseTool('render', '{"width":600}');
  Answer := Call('publish_assistant_tool');
  AssertEquals('picture', Answer.Get('step', ''));
  AssertEquals(600, Answer.Get('width', 0));
  AssertTrue('the sheet with the piece''s index', Pos('>0</text>', Answer.Get('svg', '')) > 0);
  AssertEquals('send', Call('publish_assistant_picture', TJSONObject.Create(['png', EncodeStringBase64('a picture')])).Get('step', ''));
end;

procedure TTestAssistantSession.TestAnotherLayoutEndsTheConversation;
var
  Answer: TJSONObject;
begin
  OpenLayout;
  Ask('Pack it');
  UseTool('pack', '{}');
  OpenLayout;
  Answer := Call('publish_assistant_tool');
  AssertEquals('stopped', Answer.Get('outcome', ''));
  AssertEquals(rsAssistantAnotherPattern, Answer.Get('note', ''));
end;

procedure TTestAssistantSession.TestAppsApart;
begin
  OpenLayout;
  Ask('About the layout');
  FPrefix := ASSISTANT_METHOD_PREFIX;
  AssertEquals(0, Pos('About the layout', Ask('About the pattern').Get('request', '')));
  AssertEquals('stopped', Call('editor_assistant_stop').Get('outcome', ''));
  FPrefix := LAYOUT_ASSISTANT_METHOD_PREFIX;
  UseTool('pack', '{}');
end;

initialization
  RegisterTest(TTestAssistantSession);

end.
