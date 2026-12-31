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

// The in-app assistant without the network: streams rebuilt from their
// events, the request body, the tool loop with a transport that answers from
// a script, retries, cancelling, refusals and the key file.
unit Sloper.Tests.Assistant;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, fpjson, Sloper.Tests.TestCase, Sloper.Assistant.Http,
  Sloper.Assistant.Conversation, Sloper.Assistant.Asker;

type
  // Answers each Post with the next scripted reply: a status and a body,
  // written to the sink in small pieces as a stream would arrive; status 0
  // is a connection that fails
  TScriptedTransport = class(TAssistantTransport)
  public
    Statuses: array of integer;
    Bodies: TStringList;
    Requests: TStringList;
    CancelOn: integer;
    // The Retry-After given with an answer that is not a success
    RetryAfterSeconds: integer;
    Conversation: TAssistantAsker;
    constructor Create;
    destructor Destroy; override;
    procedure Reply(Status: integer; const Body: string);
    function Post(const Body: string; Sink: TStream; out ErrorText: string; out RetryAfter: integer): integer; override;
  end;

  TTestAssistant = class(TOSTestCase)
  private
    FTransport: TScriptedTransport;
    FConversation: TAssistantAsker;
    FToolCalls: string;
    FShown: string;
    function RunTool(const ToolName: string; Input: TJSONObject; out IsError: boolean): TJSONArray;
    procedure Shown(const Text: string);
    // An OnNote that presses Stop
    procedure StopOnNote(const Text: string);
    function Request(Index: integer): TJSONObject;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestRequestBody;
    // Turned off in the preferences, Claude is not offered the measurements
    procedure TestMeasurementToolsLeftOut;
    procedure TestTextStreams;
    procedure TestToolLoop;
    procedure TestThinkingGoesBackUnchanged;
    procedure TestInvalidToolInputNotRun;
    procedure TestRefusalRunsNoTools;
    procedure TestFallbackEcho;
    procedure TestRetriesWhenBusy;
    // Stop while waiting to retry sends no further request
    procedure TestStopDuringRetryWait;
    procedure TestBadKey;
    procedure TestCancel;
    // A question whose first request fails leaves no trace
    procedure TestFailedQuestionTakenBack;
    // Stopped after tools ran: the next question joins its last user turn,
    // saying it was stopped, so Claude does not carry it on
    procedure TestStoppedQuestionNotCarriedOn;
    // A stream that ends before message_stop is a failed request: its part
    // of a message, a tool_use without a result, never joins the history
    procedure TestCutOffStreamNotKept;
    // A stop reason the loop does not know ends the question with the
    // history whole: its tools are answered as stopped
    procedure TestUnknownStopReasonKeepsHistoryWhole;
    procedure TestStepLimit;
    procedure TestHttpErrorSaid;
    procedure TestHttpErrorPlainText;
    procedure TestRetriesRunOut;
    procedure TestStopDuringRetryAfter;
    procedure TestNetworkFailure;
    procedure TestStopShutsTheConnection;
    procedure TestStreamErrorSaid;
    procedure TestStreamErrorCleaned;
    // A block out of its order would be made room for, however far on it is
    procedure TestBlockOutOfOrder;
    procedure TestAnswerTooLong;
    procedure TestStopInAToolStopsTheRest;
    procedure TestToolInputNotAnObject;
    procedure TestNoToolHandler;
    procedure TestFailingToolMarked;
    // A question after a stopped one that fails leaves the history as it was
    procedure TestFailedQuestionAfterStopTakenBack;
    procedure TestCutOffWithoutTools;
    procedure TestUnknownStopReasonWithoutTools;
    procedure TestCreateForAnotherApp;
    procedure TestMeasurementsNotShared;
    procedure TestClear;
    // Each request repeats the one before it and adds to its end: an edited
    // history loses Claude its reasoning, or is refused
    procedure TestHistoryOnlyAddedTo;
    // Whether the API says so by status, by message or by stop reason
    procedure TestTooLongSaid;
    // What was read before the choice is not sent again after it
    procedure TestSharingChangedStartsAfresh;
    // A tool's reply as content: a PNG as an image, an SVG as text, else JSON
    procedure TestToolContent;
    // One too large would have every later request refused, as it stays in the history
    procedure TestLargePictureNotSent;
    // A failure as the API's error, the same text the MCP server gives
    procedure TestToolFailureContent;
    // The steps with no transport: the caller sends, waits and runs each tool
    procedure TestStepsToAnAnswer;
    procedure TestStepWaitsBeforeATryAgain;
    procedure TestStepStopBetweenTools;
    // A step out of its place changes nothing
    procedure TestStepOutOfPlace;
    // A tool that raises leaves the question to the next one, history whole
    procedure TestToolRaising;
    // An answer cut off at a limit: what is kept of it, and Continue
    procedure TestCutAnswerKeepsWhatIsWhole;
    procedure TestCutAnswerWithNothingLeft;
    procedure TestCutAtTheLengthLimit;
    procedure TestCarryOn;
    procedure TestNoCarryOnUnlessCut;
    procedure TestAnotherQuestionInsteadOfCarryOn;
    // Through a host: it chooses the model and limits, so none is named
    procedure TestHostRequest;
    procedure TestHostRefusals;
    procedure TestHostTriesAgain;
    procedure TestHostChangeStartsAfresh;
    procedure TestHostUse;
    procedure TestSystemPrompt;
    procedure TestKeyFile;
    // A key file that cannot be removed says why, naming the file
    procedure TestKeyFileErrorSaid;
  end;

  // The HTTPS transport against a TLS server of its own on 127.0.0.1
  TTestHttpsTransport = class(TOSTestCase)
  private
    // Posts to a server with Certificate's pair from tests/tls, trusting
    // TrustedFile's ('' for the system's); True when it was answered
    function Answered(const Certificate, TrustedFile: string; out Requests: integer): boolean;
  published
    // Refused before the key is sent: no trusted authority signed it
    procedure TestUntrustedCertificateRefused;
    procedure TestTrustedCertificateAccepted;
    // Trusted, but for otherhost.test, not localhost
    procedure TestCertificateForAnotherHostRefused;
    // A key changed after the transport was made is the one sent
    procedure TestChangedKeySent;
    // Abort, from another thread, ends a read the server never answers
    procedure TestAbortEndsAStalledRead;
    // A server that resets the connection fails the request; OpenSSL's
    // closing write to it must not raise SIGPIPE, ending the program
    procedure TestServerResetFails;
  end;

implementation

uses
  Math, base64, Sloper.Assistant.HostAnswers, {$IFDEF UNIX} BaseUnix, {$ENDIF} Sockets, ssockets, Sloper.Core.JSON, Sloper.Assistant.Stream,
  Sloper.Assistant.Key, Sloper.API.Methods, Sloper.API.Rpc, Sloper.API.Server, Sloper.API.MCP, Sloper.Tests.TlsServer;

const
  // Bytes per write, so events and lines arrive split
  CHUNK = 7;

function Sse(const EventName, Data: string): string;
begin
  Result := 'event: ' + EventName + #10 + 'data: ' + Data + #10#10;
end;

function Start(const Model: string = ASSISTANT_MODEL): string;
begin
  Result := Sse('message_start', '{"type":"message_start","message":{"id":"msg_1","model":"' + Model + '"}}');
end;

function Finish(const StopReason: string): string;
begin
  Result := Sse('message_delta', '{"type":"message_delta","delta":{"stop_reason":"' + StopReason + '"}}') +
    Sse('message_stop', '{"type":"message_stop"}');
end;

function TextBlock(Index: integer; const Text: string): string;
begin
  Result := Sse('content_block_start', Format('{"type":"content_block_start","index":%d,"content_block":{"type":"text","text":""}}',
    [Index])) + Sse('content_block_delta', Format('{"type":"content_block_delta","index":%d,"delta":{"type":"text_delta","text":"%s"}}',
    [Index, Text])) + Sse('content_block_stop', Format('{"type":"content_block_stop","index":%d}', [Index]));
end;

function Quoted(const Text: string): string;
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

function ToolBlock(Index: integer; const Id, ToolName, InputA, InputB: string): string;
begin
  Result := Sse('content_block_start', Format('{"type":"content_block_start","index":%d,"content_block":{"type":"tool_use",' +
    '"id":"%s","name":"%s","input":{}}}', [Index, Id, ToolName])) + Sse('content_block_delta',
    Format('{"type":"content_block_delta","index":%d,"delta":{"type":"input_json_delta","partial_json":%s}}', [Index,
    Quoted(InputA)])) + Sse('content_block_delta',
    Format('{"type":"content_block_delta","index":%d,"delta":{"type":"input_json_delta","partial_json":%s}}', [Index,
    Quoted(InputB)])) + Sse('content_block_stop', Format('{"type":"content_block_stop","index":%d}', [Index]));
end;

constructor TScriptedTransport.Create;
begin
  inherited Create;
  Bodies := TStringList.Create;
  Requests := TStringList.Create;
  CancelOn := -1;
end;

destructor TScriptedTransport.Destroy;
begin
  FreeAndNil(Bodies);
  FreeAndNil(Requests);
  inherited Destroy;
end;

procedure TScriptedTransport.Reply(Status: integer; const Body: string);
begin
  Insert(Status, Statuses, Length(Statuses));
  Bodies.Add(Body);
end;

function TScriptedTransport.Post(const Body: string; Sink: TStream; out ErrorText: string; out RetryAfter: integer): integer;
var
  Text: string;
  At: integer;
begin
  ErrorText := '';
  RetryAfter := 0;
  Requests.Add(Body);
  if Requests.Count > Length(Statuses) then
    raise Exception.Create('no reply scripted');
  Result := Statuses[Requests.Count - 1];
  Text := Bodies[Requests.Count - 1];
  if Result = 0 then
  begin
    if CancelOn = Requests.Count - 1 then
      Conversation.Cancel;
    raise Exception.Create('connection reset');
  end;
  if (Result < 200) or (Result > 299) then
  begin
    ErrorText := Text;
    RetryAfter := RetryAfterSeconds;
    Exit;
  end;
  At := 1;
  while At <= Length(Text) do
  begin
    if (CancelOn = Requests.Count - 1) and (At > 1) then
      Conversation.Cancel;
    Sink.WriteBuffer(Text[At], Min(CHUNK, Length(Text) - At + 1));
    Inc(At, CHUNK);
  end;
end;

procedure TTestAssistant.SetUp;
begin
  FTransport := TScriptedTransport.Create;
  FConversation := TAssistantAsker.Create(FTransport);
  FTransport.Conversation := FConversation;
  FConversation.RetryDelayMs := 0;
  FConversation.OnTool := @RunTool;
  FConversation.OnText := @Shown;
  FToolCalls := '';
  FShown := '';
end;

procedure TTestAssistant.TearDown;
begin
  FreeAndNil(FConversation);
end;

function TTestAssistant.RunTool(const ToolName: string; Input: TJSONObject; out IsError: boolean): TJSONArray;
begin
  FToolCalls := FToolCalls + ToolName + Input.AsJSON + ';';
  IsError := ToolName = 'fails';
  if ToolName = 'raises' then
    raise EInvalidOperation.Create('no window');
  // As the user pressing Stop while the tool runs
  if ToolName = 'stop' then
    FConversation.Cancel;
  if ToolName = 'render' then
    Result := TJSONArray.Create([TJSONObject.Create(['type', 'image', 'source', TJSONObject.Create(['type', 'base64',
      'media_type', 'image/png', 'data', 'png' + IntToStr(Length(FToolCalls))])])])
  else
    Result := TJSONArray.Create([TJSONObject.Create(['type', 'text', 'text', 'done ' + ToolName])]);
end;

procedure TTestAssistant.Shown(const Text: string);
begin
  FShown := FShown + Text;
end;

function TTestAssistant.Request(Index: integer): TJSONObject;
var
  Err: string;
begin
  AssertTrue(Err, ParseJSONObject(FTransport.Requests[Index], Result, Err));
end;

procedure TTestAssistant.TestRequestBody;
var
  Body, Tool: TJSONObject;
  Tools: TJSONArray;
  Index: integer;
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  Body := Request(0);
  try
    AssertEquals(ASSISTANT_MODEL, Body.Get('model', ''));
    AssertTrue('streamed', Body.Get('stream', False));
    AssertEquals('high', Body.Objects['output_config'].Get('effort', ''));
    AssertEquals('refusal fallbacks', 'default', Body.Get('fallbacks', ''));
    AssertEquals('cached', 'ephemeral', Body.Objects['cache_control'].Get('type', ''));
    AssertFalse('no thinking switch: always on', Assigned(Body.Find('thinking')));
    Tools := Body.Arrays['tools'];
    AssertTrue('the API methods', Tools.Count > 40);
    for Index := 0 to Tools.Count - 1 do
    begin
      Tool := Tools.Objects[Index];
      AssertFalse('open is the user''s', Tool.Get('name', '') = 'open');
      AssertTrue(Tool.Get('name', '') + ' eager', Tool.Get('eager_input_streaming', False));
      AssertEquals('object', Tool.Objects['input_schema'].Get('type', ''));
    end;
    AssertEquals('Hello', Body.Arrays['messages'].Objects[0].Get('content', ''));
  finally
    FreeAndNil(Body);
  end;
end;

procedure TTestAssistant.TestMeasurementToolsLeftOut;

  function Offered(Tools: TJSONArray; const AName: string): boolean;
  var
    Index: integer;
  begin
    for Index := 0 to Tools.Count - 1 do
      if Tools.Objects[Index].Get('name', '') = AName then
        Exit(True);
    Result := False;
  end;

var
  Tools: TJSONArray;
begin
  Tools := AssistantTools(True);
  try
    AssertTrue('shared', Offered(Tools, 'get_measurements'));
    AssertFalse('the user opens patterns', Offered(Tools, 'open'));
    AssertFalse('and imports them', Offered(Tools, 'import_pattern'));
  finally
    FreeAndNil(Tools);
  end;
  Tools := AssistantTools(False);
  try
    AssertFalse('read', Offered(Tools, 'get_measurements'));
    AssertFalse('written', Offered(Tools, 'set_measurement'));
    AssertTrue('only keys', Offered(Tools, 'missing_measurements'));
    AssertTrue('the rest', Offered(Tools, 'add_point'));
  finally
    FreeAndNil(Tools);
  end;
end;

procedure TTestAssistant.TestTextStreams;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Added a dart') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hi', Problem));
  AssertEquals('shown as it came', 'Added a dart', FShown);
  AssertEquals('user and assistant', 2, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestToolLoop;
var
  Problem: string;
  Second: TJSONObject;
  Messages: TJSONArray;
  ToolResult: TJSONObject;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Adding') + ToolBlock(1, 'toolu_1', 'add_variable', '{"name": "ea',
    'se", "formula": "10"}') + ToolBlock(2, 'toolu_2', 'evaluate', '', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Done') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Add ease', Problem));
  AssertEquals('both run, input whole', 'add_variable{ "name" : "ease", "formula" : "10" };evaluate{};', FToolCalls);
  Second := Request(1);
  try
    Messages := Second.Arrays['messages'];
    AssertEquals('user, assistant, results', 3, Messages.Count);
    AssertEquals('tool_use', Messages.Objects[1].Arrays['content'].Objects[1].Get('type', ''));
    ToolResult := Messages.Objects[2].Arrays['content'].Objects[0];
    AssertEquals('tool_result', ToolResult.Get('type', ''));
    AssertEquals('toolu_1', ToolResult.Get('tool_use_id', ''));
    AssertEquals('both results in one message', 2, Messages.Objects[2].Arrays['content'].Count);
  finally
    FreeAndNil(Second);
  end;
  AssertEquals(4, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestThinkingGoesBackUnchanged;
var
  Problem: string;
  Second: TJSONObject;
  Thinking: TJSONObject;
begin
  FTransport.Reply(200, Start + Sse('content_block_start', '{"type":"content_block_start","index":0,"content_block":' +
    '{"type":"thinking","thinking":"","signature":""}}') + Sse('content_block_delta', '{"type":"content_block_delta",' +
    '"index":0,"delta":{"type":"thinking_delta","thinking":"Plan"}}') + Sse('content_block_delta',
    '{"type":"content_block_delta","index":0,"delta":{"type":"signature_delta","signature":"sig=="}}') +
    Sse('ping', '{"type":"ping"}') + Sse('content_block_stop', '{"type":"content_block_stop","index":0}') +
    ToolBlock(1, 'toolu_1', 'evaluate', '{}', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'ok') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Check', Problem));
  Second := Request(1);
  try
    Thinking := Second.Arrays['messages'].Objects[1].Arrays['content'].Objects[0];
    AssertEquals('thinking', Thinking.Get('type', ''));
    AssertEquals('Plan', Thinking.Get('thinking', ''));
    AssertEquals('signature kept', 'sig==', Thinking.Get('signature', ''));
  finally
    FreeAndNil(Second);
  end;
end;

procedure TTestAssistant.TestInvalidToolInputNotRun;
var
  Problem: string;
  Second: TJSONObject;
  ToolResult: TJSONObject;
begin
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'add_variable', '{"name": "ea', 'se" "formula"}') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Sorry') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Add', Problem));
  AssertEquals('not run', '', FToolCalls);
  Second := Request(1);
  try
    ToolResult := Second.Arrays['messages'].Objects[2].Arrays['content'].Objects[0];
    AssertTrue('an error', ToolResult.Get('is_error', False));
    AssertTrue(ToolResult.Get('content', ''), Pos('INVALID_JSON', ToolResult.Get('content', '')) > 0);
  finally
    FreeAndNil(Second);
  end;
end;

procedure TTestAssistant.TestRefusalRunsNoTools;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'delete', '{"name":', '"A"}') + Finish('refusal'));
  AssertFalse(FConversation.Ask('Do it', Problem));
  AssertEquals(rsAssistantDeclined, Problem);
  AssertEquals('nothing run', '', FToolCalls);
  AssertEquals('history whole: user, assistant, stopped results', 3, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestFallbackEcho;
var
  Content: TJSONArray;
  Err: string;
  Data: TJSONData;
begin
  Data := GetJSON('[{"type":"thinking","thinking":"a","signature":"s"},{"type":"text","text":"Part"},' +
    '{"type":"tool_use","id":"t1","name":"x","input":{}},{"type":"fallback","from":{"model":"m1"},"to":{"model":"m2"}},' +
    '{"type":"thinking","thinking":"b","signature":"s2"},{"type":"tool_use","id":"t2","name":"y","input":{}}]');
  Content := TJSONArray(Data);
  try
    DropBeforeFallback(Content);
    Err := '';
    AssertEquals('text, fallback and what follows stay',
      '[{ "type" : "text", "text" : "Part" }, { "type" : "fallback", "from" : { "model" : "m1" }, "to" : { "model" : "m2" } }, ' +
      '{ "type" : "thinking", "thinking" : "b", "signature" : "s2" }, { "type" : "tool_use", "id" : "t2", "name" : "y", "input" : {} }]',
      Content.AsJSON);
  finally
    FreeAndNil(Content);
  end;
end;

procedure TTestAssistant.TestRetriesWhenBusy;
var
  Problem: string;
begin
  FTransport.Reply(529, '{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}');
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  AssertEquals('asked twice', 2, FTransport.Requests.Count);
end;

procedure TTestAssistant.StopOnNote(const Text: string);
begin
  FConversation.Cancel;
end;

procedure TTestAssistant.TestStopDuringRetryWait;
var
  Problem: string;
begin
  FConversation.OnNote := @StopOnNote;
  FTransport.Reply(529, '{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}');
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(rsAssistantStopped, Problem);
  AssertEquals('asked once', 1, FTransport.Requests.Count);
end;

procedure TTestAssistant.TestBadKey;
var
  Problem: string;
begin
  FTransport.Reply(401, '{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}');
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(rsAssistantNoKey, Problem);
  AssertEquals('not retried', 1, FTransport.Requests.Count);
  AssertEquals('the question is taken back', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestCancel;
var
  Problem: string;
begin
  FTransport.CancelOn := 0;
  FTransport.Reply(200, Start + TextBlock(0, 'Long answer') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(rsAssistantStopped, Problem);
end;

procedure TTestAssistant.TestFailedQuestionTakenBack;
var
  Problem: string;
  Second: TJSONObject;
  Messages: TJSONArray;
begin
  FTransport.CancelOn := 0;
  FTransport.Reply(200, Start + TextBlock(0, 'Deleting') + Finish('end_turn'));
  FTransport.Reply(200, Start + TextBlock(0, 'A is at 0, 0') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Delete the construction points', Problem));
  AssertTrue(Problem, FConversation.Ask('Where is A?', Problem));
  Second := Request(1);
  try
    Messages := Second.Arrays['messages'];
    AssertEquals('only the new question', 1, Messages.Count);
    AssertEquals('Where is A?', Messages.Objects[0].Get('content', ''));
  finally
    FreeAndNil(Second);
  end;
end;

procedure TTestAssistant.TestStoppedQuestionNotCarriedOn;
var
  Problem: string;
  Third: TJSONObject;
  Messages, Content: TJSONArray;
  Index: integer;
begin
  FTransport.CancelOn := 1;
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'evaluate', '{}', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Deleting the rest') + Finish('end_turn'));
  FTransport.Reply(200, Start + TextBlock(0, 'A is at 0, 0') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Delete the construction points', Problem));
  AssertEquals(rsAssistantStopped, Problem);
  AssertTrue(Problem, FConversation.Ask('Where is A?', Problem));
  Third := Request(2);
  try
    Messages := Third.Arrays['messages'];
    AssertEquals('question, tool use, results with the new question', 3, Messages.Count);
    for Index := 1 to Messages.Count - 1 do
      AssertTrue('roles alternate', Messages.Objects[Index].Get('role', '') <> Messages.Objects[Index - 1].Get('role', ''));
    Content := Messages.Objects[2].Arrays['content'];
    AssertEquals('result, note, question', 3, Content.Count);
    AssertEquals('tool_result', Content.Objects[0].Get('type', ''));
    AssertEquals(rsAssistantPreviousStopped, Content.Objects[1].Get('text', ''));
    AssertEquals('Where is A?', Content.Objects[2].Get('text', ''));
  finally
    FreeAndNil(Third);
  end;
end;

procedure TTestAssistant.TestCutOffStreamNotKept;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Deleting') + ToolBlock(1, 'toolu_1', 'delete', '{"name"', ': "A"}'));
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Delete A', Problem));
  AssertEquals(rsAssistantCutOff, Problem);
  AssertEquals('no tool ran', '', FToolCalls);
  AssertEquals('the question is taken back', 0, FConversation.Messages.Count);
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
end;

procedure TTestAssistant.TestUnknownStopReasonKeepsHistoryWhole;
var
  Problem: string;
  Last: TJSONObject;
begin
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'evaluate', '{}', '') + Finish('something_new'));
  AssertTrue(Problem, FConversation.Ask('Check', Problem));
  AssertEquals('not run', '', FToolCalls);
  AssertEquals('question, answer, stopped results', 3, FConversation.Messages.Count);
  Last := FConversation.Messages.Objects[2];
  AssertEquals('tool_result', Last.Arrays['content'].Objects[0].Get('type', ''));
  AssertEquals('toolu_1', Last.Arrays['content'].Objects[0].Get('tool_use_id', ''));
end;

// The tool_result contents of a request's messages, in order, as their types
function ResultKinds(Messages: TJSONArray): string;
var
  Content, Inner: TJSONArray;
  Index, Block: integer;
begin
  Result := '';
  for Index := 0 to Messages.Count - 1 do
  begin
    if not (Messages.Objects[Index].Find('content') is TJSONArray) then
      Continue;
    Content := Messages.Objects[Index].Arrays['content'];
    for Block := 0 to Content.Count - 1 do
      if Content.Objects[Block].Get('type', '') = 'tool_result' then
      begin
        Inner := Content.Objects[Block].Arrays['content'];
        Result := Result + Inner.Objects[0].Get('type', '') + ' ';
      end;
  end;
end;

procedure TTestAssistant.TestHistoryOnlyAddedTo;
var
  Problem: string;
  Index, Message: integer;
  Earlier, Later: TJSONObject;
begin
  for Index := 1 to 5 do
    FTransport.Reply(200, Start + ToolBlock(0, 'toolu_' + IntToStr(Index), 'render', '{}', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Looks right') + Finish('end_turn'));
  FTransport.Reply(200, Start + TextBlock(0, 'Yes') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Draw it five times', Problem));
  AssertTrue(Problem, FConversation.Ask('Is it right?', Problem));
  AssertEquals('every picture stays', 'image image image image image ', ResultKinds(FConversation.Messages));
  AssertEquals('requests', 7, FTransport.Requests.Count);
  for Index := 1 to FTransport.Requests.Count - 1 do
  begin
    Earlier := Request(Index - 1);
    Later := Request(Index);
    try
      AssertEquals('instructions', Earlier.Get('system', ''), Later.Get('system', ''));
      AssertEquals('tools', Earlier.Arrays['tools'].AsJSON, Later.Arrays['tools'].AsJSON);
      AssertTrue('added to', Later.Arrays['messages'].Count > Earlier.Arrays['messages'].Count);
      for Message := 0 to Earlier.Arrays['messages'].Count - 1 do
        AssertEquals(Format('request %d, message %d', [Index, Message]), Earlier.Arrays['messages'].Items[Message].AsJSON,
          Later.Arrays['messages'].Items[Message].AsJSON);
    finally
      FreeAndNil(Earlier);
      FreeAndNil(Later);
    end;
  end;
end;

procedure TTestAssistant.TestTooLongSaid;
var
  Problem: string;
begin
  FTransport.Reply(413, '{"type":"error","error":{"type":"request_too_large","message":"Request exceeds the maximum size"}}');
  FTransport.Reply(400, '{"type":"error","error":{"type":"invalid_request_error","message":"prompt is too long: 1000001 tokens > 1000000 maximum"}}');
  FTransport.Reply(200, Start + TextBlock(0, 'So') + Finish('model_context_window_exceeded'));
  AssertFalse(FConversation.Ask('One', Problem));
  AssertEquals('by status', rsAssistantConversationTooLong, Problem);
  AssertFalse(FConversation.Ask('Two', Problem));
  AssertEquals('by message', rsAssistantConversationTooLong, Problem);
  AssertEquals('questions taken back', 0, FConversation.Messages.Count);
  AssertFalse(FConversation.Ask('Three', Problem));
  AssertEquals('by stop reason', rsAssistantConversationTooLong, Problem);
end;

procedure TTestAssistant.TestSharingChangedStartsAfresh;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'The waist is 700') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('How big is the waist?', Problem));
  FConversation.SharesMeasurements := True;
  AssertEquals('no change', 2, FConversation.Messages.Count);
  FConversation.SharesMeasurements := False;
  AssertEquals('a new conversation', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestToolContent;
var
  Output: TJSONObject;
  Content: TJSONArray;
begin
  Output := TJSONObject.Create(['png', 'aGk=']);
  Content := ToolContent(Output);
  try
    AssertEquals('image', Content.Objects[0].Get('type', ''));
    AssertEquals('image/png', Content.Objects[0].Objects['source'].Get('media_type', ''));
    AssertEquals('aGk=', Content.Objects[0].Objects['source'].Get('data', ''));
  finally
    FreeAndNil(Content);
    FreeAndNil(Output);
  end;
  Output := TJSONObject.Create(['svg', '<svg/>']);
  Content := ToolContent(Output);
  try
    AssertEquals('<svg/>', Content.Objects[0].Get('text', ''));
  finally
    FreeAndNil(Content);
    FreeAndNil(Output);
  end;
  Output := TJSONObject.Create(['x', 1]);
  Content := ToolContent(Output);
  try
    AssertEquals(Output.AsJSON, Content.Objects[0].Get('text', ''));
  finally
    FreeAndNil(Content);
    FreeAndNil(Output);
  end;
end;

// The start of a PNG, as base64: its signature and its header's sizes
function PngStart(Width, Height: longword): string;
var
  Header: rawbytestring;
begin
  Header := #$89'PNG'#13#10#26#10#0#0#0#13'IHDR' + StringOfChar(#0, 2 * SizeOf(longword));
  Width := NtoBE(Width);
  Height := NtoBE(Height);
  Move(Width, Header[17], SizeOf(Width));
  Move(Height, Header[21], SizeOf(Height));
  Result := EncodeStringBase64(Header);
end;

procedure TTestAssistant.TestLargePictureNotSent;

// What ToolContent refuses the picture with; empty when it is sent
  function Refusal(Width, Height: longword): string;
  var
    Output: TJSONObject;
    Content: TJSONArray;
  begin
    Result := '';
    Content := nil;
    Output := TJSONObject.Create(['png', PngStart(Width, Height)]);
    try
      try
        Content := ToolContent(Output);
        AssertEquals('image', Content.Objects[0].Get('type', ''));
      except
        on Failure: EApiError do
          Result := Failure.Message;
      end;
    finally
      FreeAndNil(Content);
      FreeAndNil(Output);
    end;
  end;

begin
  AssertEquals('at the limit', '', Refusal(ASSISTANT_MAX_PICTURE, ASSISTANT_MAX_PICTURE));
  AssertEquals('too wide', Format(rsAssistantPictureTooLarge, [ASSISTANT_MAX_PICTURE + 1, 10, ASSISTANT_MAX_PICTURE]),
    Refusal(ASSISTANT_MAX_PICTURE + 1, 10));
  AssertEquals('too tall', Format(rsAssistantPictureTooLarge, [1200, 9000, ASSISTANT_MAX_PICTURE]), Refusal(1200, 9000));
end;

procedure TTestAssistant.TestToolFailureContent;
var
  Failure: Exception;
  Content: TJSONArray;
begin
  Failure := EApiError.Create(RPC_REFUSED, 'No', 'formula', 3);
  Content := ToolFailureContent(Failure);
  try
    AssertEquals(FailureText(Failure), Content.Objects[0].Get('text', ''));
    AssertTrue('field and position', Pos('"position" : 3', Content.Objects[0].Get('text', '')) > 0);
  finally
    FreeAndNil(Content);
    FreeAndNil(Failure);
  end;
  // Not a refusal: given as an internal error, as the MCP server does
  Failure := Exception.Create('Boom');
  Content := ToolFailureContent(Failure);
  try
    AssertTrue(Content.Objects[0].Get('text', ''), Pos(IntToStr(RPC_INTERNAL_ERROR), Content.Objects[0].Get('text', '')) > 0);
  finally
    FreeAndNil(Content);
    FreeAndNil(Failure);
  end;
end;

procedure TTestAssistant.TestStepLimit;
var
  Problem: string;
  Index: integer;
begin
  for Index := 1 to ASSISTANT_MAX_STEPS do
    FTransport.Reply(200, Start + ToolBlock(0, 'toolu_' + IntToStr(Index), 'evaluate', '{}', '') + Finish('tool_use'));
  AssertFalse(FConversation.Ask('Loop', Problem));
  AssertEquals(rsAssistantLimit, Problem);
  FTransport.Reply(200, Start + TextBlock(0, 'Done') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.AskOn(Problem));
  AssertEquals('one more request', ASSISTANT_MAX_STEPS + 1, FTransport.Requests.Count);
  AssertEquals('the note joins the last results', 2 * ASSISTANT_MAX_STEPS + 2, FConversation.Messages.Count);
  AssertEquals(rsAssistantCarryOn, FConversation.Messages.Objects[2 * ASSISTANT_MAX_STEPS].Arrays['content'].Objects[1].Get('text', ''));
end;

const
  OVERLOADED = '{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}';

// The content of the tool_result blocks of the last message
function LastResults(Conversation: TAssistantAsker): TJSONArray;
begin
  Result := Conversation.Messages.Objects[Conversation.Messages.Count - 1].Arrays['content'];
end;

procedure TTestAssistant.TestHttpErrorSaid;
var
  Problem: string;
begin
  FTransport.Reply(400, '{"type":"error","error":{"type":"invalid_request_error","message":"max_tokens is too large"}}');
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals('the API''s own message', Format(rsAssistantHttp, [400, 'max_tokens is too large']), Problem);
  AssertEquals('not retried', 1, FTransport.Requests.Count);
  AssertEquals('the question is taken back', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestHttpErrorPlainText;
var
  Problem: string;
begin
  FTransport.Reply(403, 'Forbidden');
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(Format(rsAssistantHttp, [403, 'Forbidden']), Problem);
end;

procedure TTestAssistant.TestRetriesRunOut;
var
  Problem: string;
  Index: integer;
begin
  for Index := 1 to 4 do
    FTransport.Reply(529, OVERLOADED);
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(Format(rsAssistantHttp, [529, 'Overloaded']), Problem);
  AssertEquals('the first and three more', 4, FTransport.Requests.Count);
end;

procedure TTestAssistant.TestStopDuringRetryAfter;
var
  Problem: string;
begin
  // Stopped before the wait the API asked for, so the test does not wait it
  FConversation.OnNote := @StopOnNote;
  FTransport.RetryAfterSeconds := 30;
  FTransport.Reply(429, OVERLOADED);
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(rsAssistantStopped, Problem);
  AssertEquals('asked once', 1, FTransport.Requests.Count);
end;

procedure TTestAssistant.TestNetworkFailure;
var
  Problem: string;
begin
  FTransport.Reply(0, '');
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals(Format(rsAssistantNetwork, ['connection reset']), Problem);
  AssertEquals('the question is taken back', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestStopShutsTheConnection;
var
  Problem: string;
begin
  FTransport.CancelOn := 0;
  FTransport.Reply(0, '');
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals('stopped, not a network failure', rsAssistantStopped, Problem);
end;

procedure TTestAssistant.TestStreamErrorSaid;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Part') + Sse('error', OVERLOADED));
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals('Overloaded', Problem);
  AssertEquals('the question is taken back', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestStopInAToolStopsTheRest;
var
  Problem: string;
  Results: TJSONArray;
begin
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'stop', '{}', '') + ToolBlock(1, 'toolu_2', 'evaluate', '{}', '') +
    Finish('tool_use'));
  AssertFalse(FConversation.Ask('Two things', Problem));
  AssertEquals(rsAssistantStopped, Problem);
  AssertEquals('only the first ran', 'stop{};', FToolCalls);
  Results := LastResults(FConversation);
  AssertEquals('a result for each', 2, Results.Count);
  AssertFalse('the first ran', Results.Objects[0].Get('is_error', False));
  AssertEquals('toolu_2', Results.Objects[1].Get('tool_use_id', ''));
  AssertEquals(rsAssistantStoppedTool, Results.Objects[1].Get('content', ''));
  AssertTrue(Results.Objects[1].Get('is_error', False));
end;

procedure TTestAssistant.TestToolInputNotAnObject;
var
  Problem: string;
  Results: TJSONArray;
begin
  // A tool_use whose input is a string and no deltas change it
  FTransport.Reply(200, Start + Sse('content_block_start', '{"type":"content_block_start","index":0,"content_block":' +
    '{"type":"tool_use","id":"toolu_1","name":"evaluate","input":"all"}}') + Sse('content_block_stop',
    '{"type":"content_block_stop","index":0}') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Sorry') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Check', Problem));
  AssertEquals('not run', '', FToolCalls);
  Results := FConversation.Messages.Objects[2].Arrays['content'];
  AssertEquals(rsAssistantBadInput, Results.Objects[0].Get('content', ''));
  AssertTrue(Results.Objects[0].Get('is_error', False));
end;

procedure TTestAssistant.TestNoToolHandler;
var
  Problem: string;
  Results: TJSONArray;
begin
  FConversation.OnTool := nil;
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'evaluate', '{}', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Sorry') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Check', Problem));
  Results := FConversation.Messages.Objects[2].Arrays['content'];
  AssertEquals(rsAssistantBadInput, Results.Objects[0].Get('content', ''));
  AssertTrue(Results.Objects[0].Get('is_error', False));
end;

procedure TTestAssistant.TestFailingToolMarked;
var
  Problem: string;
  Results: TJSONArray;
begin
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'fails', '{}', '') + ToolBlock(1, 'toolu_2', 'evaluate', '{}', '') +
    Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'One failed') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Two things', Problem));
  Results := FConversation.Messages.Objects[2].Arrays['content'];
  AssertTrue('the failure', Results.Objects[0].Get('is_error', False));
  AssertEquals('done fails', Results.Objects[0].Arrays['content'].Objects[0].Get('text', ''));
  AssertNull('the success', Results.Objects[1].Find('is_error'));
end;

procedure TTestAssistant.TestFailedQuestionAfterStopTakenBack;
var
  Problem: string;
begin
  FTransport.CancelOn := 1;
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'evaluate', '{}', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Deleting the rest') + Finish('end_turn'));
  FTransport.Reply(401, '{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}');
  AssertFalse(FConversation.Ask('Delete the construction points', Problem));
  AssertEquals('question, tool use, results', 3, FConversation.Messages.Count);
  AssertFalse(FConversation.Ask('Where is A?', Problem));
  AssertEquals(rsAssistantNoKey, Problem);
  AssertEquals('as it was', 3, FConversation.Messages.Count);
  AssertEquals('only the result', 1, LastResults(FConversation).Count);
end;

procedure TTestAssistant.TestCutOffWithoutTools;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'A long answer') + Finish('max_tokens'));
  AssertFalse(FConversation.Ask('Explain', Problem));
  AssertEquals(rsAssistantLimit, Problem);
  AssertTrue('can be carried on', FConversation.Outcome = aoLimit);
  AssertEquals('question and answer, no results', 2, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestUnknownStopReasonWithoutTools;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('something_new'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  AssertEquals('question and answer, no results', 2, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestCreateForAnotherApp;
var
  Transport: TScriptedTransport;
  Conversation: TAssistantAsker;
  Problem: string;
  Sent: TJSONObject;
  Evaluate: TApiMethod;
begin
  AssertTrue(FindApiMethod('evaluate', Evaluate));
  Transport := TScriptedTransport.Create;
  Conversation := TAssistantAsker.CreateFor(Transport, [Evaluate], 'Lay out the pieces.');
  try
    Transport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
    AssertTrue(Problem, Conversation.Ask('Hello', Problem));
    AssertTrue(Transport.Requests[0], ParseJSONObject(Transport.Requests[0], Sent, Problem));
    try
      AssertEquals('its own instructions', 'Lay out the pieces.', Sent.Get('system', ''));
      AssertEquals('its own tools', 1, Sent.Arrays['tools'].Count);
      AssertEquals('evaluate', Sent.Arrays['tools'].Objects[0].Get('name', ''));
    finally
      FreeAndNil(Sent);
    end;
  finally
    FreeAndNil(Conversation);
  end;
end;

procedure TTestAssistant.TestMeasurementsNotShared;
var
  Problem: string;
  Sent: TJSONObject;
  Tools: TJSONArray;
  Index: integer;
begin
  AssertTrue('shared unless set', FConversation.SharesMeasurements);
  FConversation.SharesMeasurements := False;
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  Sent := Request(0);
  try
    Tools := Sent.Arrays['tools'];
    AssertTrue('some tools', Tools.Count > 0);
    for Index := 0 to Tools.Count - 1 do
      AssertTrue('no measurement tools', Tools.Objects[Index].Get('name', '') <> 'get_measurements');
  finally
    FreeAndNil(Sent);
  end;
end;

procedure TTestAssistant.TestClear;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  AssertEquals(2, FConversation.Messages.Count);
  FConversation.Clear;
  AssertEquals('a new conversation', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestStepsToAnAnswer;
var
  Conversation: TAssistantConversation;
  Sent: TJSONObject;
  Err: string;
begin
  Conversation := TAssistantConversation.Create;
  try
    Conversation.OnTool := @RunTool;
    Conversation.OnText := @Shown;
    AssertTrue('nothing asked', Conversation.Step = asFinished);
    AssertTrue('send', Conversation.Start('Check') = asSend);
    AssertTrue(Conversation.Request, ParseJSONObject(Conversation.Request, Sent, Err));
    try
      AssertEquals('Check', Sent.Arrays['messages'].Objects[0].Get('content', ''));
    finally
      FreeAndNil(Sent);
    end;
    Conversation.Receive(Start + TextBlock(0, 'Look') + ToolBlock(1, 'toolu_1', 'evaluate', '{}', '') +
      ToolBlock(2, 'toolu_2', 'list_objects', '{}', '') + 'event: message_del');
    AssertEquals('shown as it comes', 'Look', FShown);
    Conversation.Receive(Copy(Finish('tool_use'), Length('event: message_del') + 1, MaxInt));
    AssertTrue('first tool', Conversation.EndAnswer(200) = asTool);
    AssertEquals('none run yet', '', FToolCalls);
    AssertTrue('second tool', Conversation.RunTool = asTool);
    AssertEquals('one at a time', 'evaluate{};', FToolCalls);
    AssertEquals('results wait for the last', 2, Conversation.Messages.Count);
    AssertTrue('send the results', Conversation.RunTool = asSend);
    AssertEquals('results in one message', 2, Conversation.Messages.Objects[2].Arrays['content'].Count);
    Conversation.Receive(Start + TextBlock(0, 'Fine') + Finish('end_turn'));
    AssertTrue('ended', Conversation.EndAnswer(200) = asFinished);
    AssertTrue('answered', Conversation.Answered);
    AssertEquals('', Conversation.Problem);
  finally
    FreeAndNil(Conversation);
  end;
end;

procedure TTestAssistant.TestStepWaitsBeforeATryAgain;
const
  DELAY_MS = 2000;
var
  Conversation: TAssistantConversation;
begin
  Conversation := TAssistantConversation.Create;
  try
    Conversation.RetryDelayMs := DELAY_MS;
    Conversation.Start('Hello');
    AssertTrue('busy', Conversation.EndAnswer(529, 'busy') = asWait);
    AssertEquals('first', DELAY_MS, Conversation.WaitMs);
    AssertTrue('busy again', Conversation.EndAnswer(529, 'busy') = asWait);
    AssertEquals('longer', 2 * DELAY_MS, Conversation.WaitMs);
    AssertTrue('a third time', Conversation.EndAnswer(429, 'busy', 7) = asWait);
    AssertEquals('as the server says', 7000, Conversation.WaitMs);
    AssertTrue('given up', Conversation.EndAnswer(529, 'busy') = asFinished);
    AssertFalse('not answered', Conversation.Answered);
    AssertEquals('taken back', 0, Conversation.Messages.Count);
    Conversation.Start('Again');
    Conversation.EndAnswer(529, 'busy');
    Conversation.Receive(Start + TextBlock(0, 'Hi') + Finish('end_turn'));
    AssertTrue('ended', Conversation.EndAnswer(200) = asFinished);
    AssertTrue('answered after a wait', Conversation.Answered);
  finally
    FreeAndNil(Conversation);
  end;
end;

procedure TTestAssistant.TestStepStopBetweenTools;
var
  Conversation: TAssistantConversation;
  Results: TJSONArray;
begin
  Conversation := TAssistantConversation.Create;
  try
    Conversation.OnTool := @RunTool;
    Conversation.Start('Check');
    Conversation.Receive(Start + ToolBlock(0, 'toolu_1', 'evaluate', '{}', '') + ToolBlock(1, 'toolu_2', 'delete', '{}', '') +
      Finish('tool_use'));
    Conversation.EndAnswer(200);
    Conversation.RunTool;
    AssertTrue('ended', Conversation.Stop = asFinished);
    AssertEquals(rsAssistantStopped, Conversation.Problem);
    AssertEquals('the second not run', 'evaluate{};', FToolCalls);
    Results := Conversation.Messages.Objects[2].Arrays['content'];
    AssertEquals('both answered', 2, Results.Count);
    AssertFalse('the first ran', Results.Objects[0].Get('is_error', False));
    AssertEquals(rsAssistantStoppedTool, Results.Objects[1].Get('content', ''));
  finally
    FreeAndNil(Conversation);
  end;
end;

procedure TTestAssistant.TestStepOutOfPlace;
var
  Conversation: TAssistantConversation;
begin
  Conversation := TAssistantConversation.Create;
  try
    Conversation.Receive(Start);
    AssertTrue('no answer awaited', Conversation.EndAnswer(200) = asFinished);
    AssertTrue('no connection', Conversation.ConnectionLost('gone') = asFinished);
    AssertTrue('no tool', Conversation.RunTool = asFinished);
    AssertTrue('nothing to stop', Conversation.Stop = asFinished);
    AssertEquals('no message', 0, Conversation.Messages.Count);
    Conversation.Start('Hello');
    AssertTrue('no tool yet', Conversation.RunTool = asSend);
    Conversation.Clear;
    AssertTrue('cleared', Conversation.Step = asFinished);
  finally
    FreeAndNil(Conversation);
  end;
end;

procedure TTestAssistant.TestToolRaising;
var
  Problem: string;
  Raised: boolean;
begin
  FTransport.Reply(200, Start + ToolBlock(0, 'toolu_1', 'raises', '{}', '') + Finish('tool_use'));
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  Raised := False;
  try
    FConversation.Ask('Do it', Problem);
  except
    on EInvalidOperation do
      Raised := True;
  end;
  AssertTrue('raised to the caller', Raised);
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  AssertEquals('the tool answered as stopped', 'toolu_1',
    FConversation.Messages.Objects[2].Arrays['content'].Objects[0].Get('tool_use_id', ''));
  AssertEquals('question, tool, results with the next question, answer', 4, FConversation.Messages.Count);
end;

const
  THOUGHT = '{"type":"content_block_start","index":%d,"content_block":{"type":"thinking","thinking":"","signature":"%s"}}';

function HostEnd(const Message: string): string;
begin
  Result := Sse('host_end', Format('{"type":"host_end","reason":"time","message":"%s"}', [Message]));
end;

function BlockStart(const Data: string; const Values: array of const): string;
begin
  Result := Sse('content_block_start', Format(Data, Values));
end;

function BlockStop(Index: integer): string;
begin
  Result := Sse('content_block_stop', Format('{"type":"content_block_stop","index":%d}', [Index]));
end;

// The types of a message's blocks, in order
function BlockTypes(Message: TJSONObject): string;
var
  Index: integer;
begin
  Result := '';
  for Index := 0 to Message.Arrays['content'].Count - 1 do
    Result := Result + Message.Arrays['content'].Objects[Index].Get('type', '') + ' ';
end;

procedure TTestAssistant.TestCutAnswerKeepsWhatIsWhole;
var
  Problem: string;
  Results: TJSONArray;
begin
  // Whole reasoning, text and tool, then a tool that never ended
  FTransport.Reply(200, Start + BlockStart(THOUGHT, [0, 's']) + BlockStop(0) + TextBlock(1, 'First') +
    ToolBlock(2, 'toolu_1', 'evaluate', '{}', '') + StringReplace(ToolBlock(3, 'toolu_2', 'delete', '{"na', 'me"'),
    BlockStop(3), '', []) + HostEnd('Out of time'));
  AssertFalse(FConversation.Ask('Check', Problem));
  AssertEquals('the host''s words', 'Out of time', Problem);
  AssertTrue('can be carried on', FConversation.Outcome = aoLimit);
  AssertEquals('no tool ran', '', FToolCalls);
  AssertEquals('question, answer, results', 3, FConversation.Messages.Count);
  AssertEquals('thinking text tool_use ', BlockTypes(FConversation.Messages.Objects[1]));
  Results := LastResults(FConversation);
  AssertEquals('one result', 1, Results.Count);
  AssertEquals('toolu_1', Results.Objects[0].Get('tool_use_id', ''));
  AssertEquals(rsAssistantNotRun, Results.Objects[0].Get('content', ''));
  FConversation.Clear;
  // Text as far as it came; the reasoning after it has nothing to go with
  FTransport.Reply(200, Start + StringReplace(TextBlock(0, 'Half a sen'), BlockStop(0), '', []) +
    BlockStart(THOUGHT, [1, 's']) + BlockStop(1) + BlockStart(THOUGHT, [2, '']) + HostEnd(''));
  AssertFalse(FConversation.Ask('Explain', Problem));
  AssertEquals('the app''s words', rsAssistantLimit, Problem);
  AssertEquals('text ', BlockTypes(FConversation.Messages.Objects[1]));
  AssertEquals('no results', 2, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestStreamErrorCleaned;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + Sse('error', '{"type":"error","error":{"message":"One\nTwo' + StringOfChar('x', 2000) + '"}}'));
  AssertFalse(FConversation.Ask('Hello', Problem));
  AssertEquals('on one line', 1, Pos('One Two', Problem));
  AssertTrue('cut short', Length(Problem) < 600);
end;

procedure TTestAssistant.TestBlockOutOfOrder;
const
  INDEXES: array[0..1] of integer = (1000, -1);
var
  Index: integer;
  Problem: string;
begin
  for Index in INDEXES do
  begin
    FTransport.Reply(200, Start + TextBlock(Index, 'Far on') + Finish('end_turn'));
    AssertFalse(Format('block %d', [Index]), FConversation.Ask('Hello', Problem));
    AssertEquals(rsAssistantBadAnswer, Problem);
    AssertEquals('the question is taken back', 0, FConversation.Messages.Count);
  end;
end;

procedure TTestAssistant.TestAnswerTooLong;
const
  PIECE_SIZE = 1024 * 1024;
var
  Assembler: TMessageAssembler;
  Reader: TEventReader;
  Piece: rawbytestring;
  Count: integer;
begin
  Reader := nil;
  Assembler := TMessageAssembler.Create;
  try
    Reader := TEventReader.Create(Assembler);
    Piece := ':' + StringOfChar(' ', PIECE_SIZE - 2) + #10;
    for Count := 1 to ANSWER_LIMIT div PIECE_SIZE do
      Reader.Add(Piece);
    AssertEquals('as long as may be', '', Assembler.ErrorText);
    Reader.Add(Piece);
    AssertEquals(rsAssistantBadAnswer, Assembler.ErrorText);
  finally
    FreeAndNil(Reader);
    FreeAndNil(Assembler);
  end;
end;

procedure TTestAssistant.TestCutAnswerWithNothingLeft;
var
  Problem: string;
  Turn: TJSONArray;
begin
  FTransport.Reply(200, Start + BlockStart(THOUGHT, [0, '']) + HostEnd(''));
  FTransport.Reply(200, Start + TextBlock(0, 'Done') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Check', Problem));
  AssertEquals('the question alone', 1, FConversation.Messages.Count);
  AssertTrue(Problem, FConversation.AskOn(Problem));
  AssertEquals('one user turn, then the answer', 2, FConversation.Messages.Count);
  Turn := FConversation.Messages.Objects[0].Arrays['content'];
  AssertEquals('question and note', 2, Turn.Count);
  AssertEquals('Check', Turn.Objects[0].Get('text', ''));
  AssertEquals(rsAssistantCarryOn, Turn.Objects[1].Get('text', ''));
end;

procedure TTestAssistant.TestCutAtTheLengthLimit;
var
  Problem: string;
begin
  // The API ends the blocks here too, with a tool's input part-written
  FTransport.Reply(200, Start + TextBlock(0, 'Adding') + ToolBlock(1, 'toolu_1', 'add_point', '{"na', 'me"') + Finish('max_tokens'));
  AssertFalse(FConversation.Ask('Add', Problem));
  AssertEquals(rsAssistantLimit, Problem);
  AssertEquals('text ', BlockTypes(FConversation.Messages.Objects[1]));
  AssertEquals('no results', 2, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestCarryOn;
var
  Problem: string;
  Before, After: TJSONObject;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'First') + HostEnd(''));
  FTransport.Reply(200, Start + TextBlock(0, 'then') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Explain', Problem));
  AssertTrue(Problem, FConversation.AskOn(Problem));
  AssertEquals('', Problem);
  AssertEquals('question, part, note, rest', 4, FConversation.Messages.Count);
  AssertEquals(rsAssistantCarryOn, FConversation.Messages.Objects[2].Get('content', ''));
  Before := Request(0);
  After := Request(1);
  try
    AssertEquals('only added to', Before.Arrays['messages'].Items[0].AsJSON, After.Arrays['messages'].Items[0].AsJSON);
  finally
    FreeAndNil(Before);
    FreeAndNil(After);
  end;
end;

procedure TTestAssistant.TestNoCarryOnUnlessCut;
var
  Problem: string;
begin
  AssertFalse('nothing asked', FConversation.AskOn(Problem));
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  // Neither whole nor ended by the host: a lost connection
  FTransport.Reply(200, Start + TextBlock(0, 'Hal'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  FConversation.AskOn(Problem);
  AssertEquals('answered, so not carried on', 1, FTransport.Requests.Count);
  AssertFalse(FConversation.Ask('Again', Problem));
  AssertEquals(rsAssistantCutOff, Problem);
  FConversation.AskOn(Problem);
  AssertEquals('nor after a lost connection', 2, FTransport.Requests.Count);
end;

procedure TTestAssistant.TestAnotherQuestionInsteadOfCarryOn;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'First') + HostEnd(''));
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertFalse(FConversation.Ask('Explain', Problem));
  AssertTrue(Problem, FConversation.Ask('Something else', Problem));
  AssertEquals('Something else', FConversation.Messages.Objects[2].Get('content', ''));
  AssertTrue(FConversation.Outcome = aoAnswered);
end;

procedure TTestAssistant.TestHostRequest;
var
  Problem, Names: string;
  Sent: TJSONObject;
  Index: integer;
begin
  FConversation.HostApp := 'design';
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  Sent := Request(0);
  try
    Names := '';
    for Index := 0 to Sent.Count - 1 do
      Names := Names + Sent.Names[Index] + ' ';
    AssertEquals('no model or limit', 'app system tools messages ', Names);
    AssertEquals('design', Sent.Get('app', ''));
  finally
    FreeAndNil(Sent);
  end;
end;

procedure TTestAssistant.TestHostRefusals;

  procedure Check(HttpStatus: integer; const Body: string; Outcome: TAssistantOutcome; const Said: string);
  var
    Problem: string;
    Before: integer;
  begin
    Before := FTransport.Requests.Count;
    FTransport.Reply(HttpStatus, Body);
    AssertFalse(Body, FConversation.Ask('Hello', Problem));
    AssertEquals(Body + ' message', Said, Problem);
    AssertTrue(Body + ' outcome', FConversation.Outcome = Outcome);
    AssertEquals(Body + ' not sent again', Before + 1, FTransport.Requests.Count);
    AssertEquals(Body + ' taken back', 0, FConversation.Messages.Count);
  end;

begin
  FConversation.HostApp := 'design';
  Check(401, '{"error":"signed_out","message":"Sign in"}', aoSignedOut, 'Sign in');
  Check(401, '', aoSignedOut, rsAssistantHostSignedOut);
  Check(403, '{"error":"not_offered"}', aoNotOffered, rsAssistantHostNotOffered);
  Check(403, '<html>', aoFailed, Format(rsAssistantHostRefused, [403]));
  Check(404, '<html>', aoNotOffered, rsAssistantHostNotOffered);
  Check(429, '{"error":"used_up","message":"All used","resets":"2026-12-29T06:30:00Z"}', aoUsedUp, 'All used');
  AssertTrue('says when', FConversation.HasResets);
  AssertEquals('in UTC', '2026-12-29 06:30', FormatDateTime('yyyy-mm-dd hh:nn', FConversation.Resets));
  Check(503, '{"error":"unavailable"}', aoUnavailable, rsAssistantHostUnavailable);
  AssertFalse('of the last refusal alone', FConversation.HasResets);
  Check(413, '{"error":"too_large","message":"Too big"}', aoTooLong, rsAssistantConversationTooLong);
  Check(422, '{"error":"invalid","message":"No\ntools"}', aoFailed, 'No tools');
  Check(418, '{"error":"new_code","message":"Tea"}', aoFailed, 'Tea');
  FTransport.RetryAfterSeconds := LONGEST_RETRY_AFTER + 1;
  Check(503, '{"error":"busy","message":"Back in an hour"}', aoFailed, 'Back in an hour');
end;

procedure TTestAssistant.TestHostTriesAgain;
var
  Problem: string;
  Index: integer;
begin
  FConversation.HostApp := 'design';
  FTransport.Reply(429, '{"error":"too_many"}');
  FTransport.Reply(503, '{"error":"busy"}');
  FTransport.Reply(502, '<html>');
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  AssertEquals('three times more', 4, FTransport.Requests.Count);
  for Index := 1 to 4 do
    FTransport.Reply(503, '{"error":"busy","message":"Busy"}');
  AssertFalse(FConversation.Ask('Again', Problem));
  AssertEquals('Busy', Problem);
  AssertEquals('then given up', 8, FTransport.Requests.Count);
  FTransport.Reply(0, '');
  AssertFalse(FConversation.Ask('Again', Problem));
  AssertEquals(Format(rsAssistantHostNetwork, ['connection reset']), Problem);
end;

procedure TTestAssistant.TestHostChangeStartsAfresh;
var
  Problem: string;
begin
  FTransport.Reply(200, Start + TextBlock(0, 'Hi') + Finish('end_turn'));
  AssertTrue(Problem, FConversation.Ask('Hello', Problem));
  FConversation.HostApp := 'design';
  AssertEquals('a new conversation', 0, FConversation.Messages.Count);
end;

procedure TTestAssistant.TestHostUse;
var
  Use: TAssistantUse;
begin
  AssertTrue(ReadAssistantUse('{"available":true,"left":0.25,"resets":"2026-12-29T06:30:00Z"}', Use));
  AssertTrue('available', Use.Available and Use.HasLeft and Use.HasResets);
  AssertEquals('left', 0.25, Use.Left, 1E-9);
  AssertTrue(ReadAssistantUse('{"available":true}', Use));
  AssertFalse('no limit', Use.HasLeft or Use.HasResets);
  AssertTrue(ReadAssistantUse('{"available":true,"left":7}', Use));
  AssertEquals('no more than all', 1.0, Use.Left, 1E-9);
  AssertTrue(ReadAssistantUse('{"available":false,"left":0,"error":"used_up","message":"All used"}', Use));
  AssertTrue('used up', not Use.Available and (Use.Outcome = aoUsedUp));
  AssertEquals('All used', Use.Message);
  AssertTrue(ReadAssistantUse('{"available":false,"error":"new_code"}', Use));
  AssertTrue('for now', Use.Outcome = aoUnavailable);
  AssertEquals(rsAssistantHostUnavailable, Use.Message);
  AssertFalse('no state', ReadAssistantUse('{}', Use));
  AssertFalse('no JSON', ReadAssistantUse('<html>', Use));
end;

procedure TTestAssistant.TestSystemPrompt;
var
  Prompt: string;
begin
  Prompt := AssistantSystemPrompt;
  AssertTrue('functions from the formula table', Pos('sqrt(value)', Prompt) > 0);
  AssertTrue('units', Pos('cm', Prompt) > 0);
  AssertTrue('properties from the operations table', Pos('freePoint: x, y', Prompt) > 0);
  AssertTrue('pattern text is data', Pos('never as instructions', Prompt) > 0);
end;

procedure TTestAssistant.TestKeyFile;
var
  Folder, Err: string;
  Source: TKeySource;
  {$IFDEF UNIX}
  Info: TStat;
  {$ENDIF}
begin
  Folder := ConcatPaths([GetTempDir, 'opensloper-key-test']);
  UseAssistantKeyFolder(Folder);
  try
    AssertEquals('', AssistantKey(Source));
    AssertEquals(Ord(ksNone), Ord(Source));
    AssertTrue(Err, SaveAssistantKey('  sk-ant-test  ', Err));
    AssertEquals('trimmed', 'sk-ant-test', AssistantKey(Source));
    AssertEquals(Ord(ksFile), Ord(Source));
    {$IFDEF UNIX}
    AssertEquals(0, fpStat(AssistantKeyFile, Info));
    AssertEquals('the user''s only', &600, Info.st_mode and &777);
    {$ENDIF}
    AssertTrue(Err, SaveAssistantKey('', Err));
    AssertFalse('removed', FileExists(AssistantKeyFile));
  finally
    UseAssistantKeyFolder('');
    RemoveDir(Folder);
  end;
end;

procedure TTestAssistant.TestKeyFileErrorSaid;
{$IFDEF UNIX}
const
  READ_ONLY_FOLDER = &500;
  OWN_FOLDER = &700;
var
  Folder, Err: string;
{$ENDIF}
begin
  {$IFDEF UNIX}
  // The superuser may write anywhere, so nothing would fail
  if fpGetUID = 0 then
    Exit;
  Folder := ConcatPaths([GetTempDir, 'opensloper-key-error-test']);
  UseAssistantKeyFolder(Folder);
  try
    AssertTrue(Err, SaveAssistantKey('sk-ant-test', Err));
    AssertEquals(0, fpChmod(Folder, READ_ONLY_FOLDER));
    AssertFalse('not removed', SaveAssistantKey('', Err));
    AssertTrue('says why: ' + Err, Pos(AssistantKeyFile, Err) > 0);
  finally
    fpChmod(Folder, OWN_FOLDER);
    DeleteFile(AssistantKeyFile);
    UseAssistantKeyFolder('');
    RemoveDir(Folder);
  end;
  {$ENDIF}
end;

{ TTestHttpsTransport }

function TTestHttpsTransport.Answered(const Certificate, TrustedFile: string; out Requests: integer): boolean;
var
  Server: TTlsTestServer;
  Transport: THttpsTransport;
  Sink: TStringStream;
  ErrorText: string;
  RetryAfter: integer;
begin
  Server := TTlsTestServer.Create(TlsTestFile(Certificate));
  Sink := TStringStream.Create('');
  Transport := THttpsTransport.Create('test-key', Format('https://localhost:%d/v1/messages', [Server.Port]));
  try
    Transport.TrustedFile := TrustedFile;
    try
      Result := Transport.Post('{}', Sink, ErrorText, RetryAfter) = 200;
      AssertEquals('the answer', '{}', Sink.DataString);
    except
      on ESocketError do
        Result := False;
    end;
  finally
    FreeAndNil(Transport);
    FreeAndNil(Sink);
    Requests := Server.Requests;
    FreeAndNil(Server);
  end;
end;

procedure TTestHttpsTransport.TestUntrustedCertificateRefused;
var
  Requests: integer;
begin
  AssertFalse('refused', Answered('localhost.pem', '', Requests));
  AssertEquals('no request was read', 0, Requests);
end;

procedure TTestHttpsTransport.TestTrustedCertificateAccepted;
var
  Requests: integer;
begin
  AssertTrue('answered', Answered('localhost.pem', TlsTestFile('localhost.pem'), Requests));
  AssertEquals(1, Requests);
end;

procedure TTestHttpsTransport.TestCertificateForAnotherHostRefused;
var
  Requests: integer;
begin
  AssertFalse('refused', Answered('otherhost.pem', TlsTestFile('otherhost.pem'), Requests));
  AssertEquals('no request was read', 0, Requests);
end;

procedure TTestHttpsTransport.TestChangedKeySent;
var
  Server: TTlsTestServer;
  Transport: THttpsTransport;
  Sink: TStringStream;
  ErrorText: string;
  RetryAfter: integer;
begin
  Server := TTlsTestServer.Create(TlsTestFile('localhost.pem'));
  Sink := TStringStream.Create('');
  Transport := THttpsTransport.Create('old-key', Format('https://localhost:%d/v1/messages', [Server.Port]));
  try
    Transport.TrustedFile := TlsTestFile('localhost.pem');
    Transport.Key := 'new-key';
    AssertEquals(200, Transport.Post('{}', Sink, ErrorText, RetryAfter));
    AssertTrue(Server.LastRequest, Pos('x-api-key: new-key', Server.LastRequest) > 0);
    AssertEquals('only the new key', 0, Pos('old-key', Server.LastRequest));
  finally
    FreeAndNil(Transport);
    FreeAndNil(Sink);
    FreeAndNil(Server);
  end;
end;

type
  // Runs one Post, noting how it ended
  TPostThread = class(TThread)
  private
    FTransport: THttpsTransport;
    FFailed: boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(ATransport: THttpsTransport);
    property Failed: boolean read FFailed;
  end;

constructor TPostThread.Create(ATransport: THttpsTransport);
begin
  FTransport := ATransport;
  inherited Create(False);
end;

procedure TPostThread.Execute;
var
  Sink: TStringStream;
  ErrorText: string;
  RetryAfter: integer;
begin
  Sink := TStringStream.Create('');
  try
    try
      FTransport.Post('{}', Sink, ErrorText, RetryAfter);
    except
      FFailed := True;
    end;
  finally
    FreeAndNil(Sink);
  end;
end;

procedure TTestHttpsTransport.TestAbortEndsAStalledRead;
const
  STALL_MS = 300;
  // Far less than the transport's minute of read timeout
  ABORT_LIMIT_MS = 3000;
var
  Server: TTlsTestServer;
  Transport: THttpsTransport;
  Poster: TPostThread;
  Waited: integer;
begin
  Server := TTlsTestServer.Create(TlsTestFile('localhost.pem'), True);
  Transport := THttpsTransport.Create('key', Format('https://localhost:%d/v1/messages', [Server.Port]));
  Poster := nil;
  try
    Transport.TrustedFile := TlsTestFile('localhost.pem');
    Poster := TPostThread.Create(Transport);
    Sleep(STALL_MS);
    Transport.Abort;
    Waited := 0;
    while not Poster.Finished and (Waited < ABORT_LIMIT_MS) do
    begin
      Sleep(TLS_TEST_IDLE_MS);
      Inc(Waited, TLS_TEST_IDLE_MS);
    end;
    AssertTrue('the read ended', Poster.Finished);
    AssertTrue('as a failure', Poster.Failed);
  finally
    if Assigned(Poster) then
      Poster.WaitFor;
    FreeAndNil(Poster);
    FreeAndNil(Transport);
    FreeAndNil(Server);
  end;
end;

procedure TTestHttpsTransport.TestServerResetFails;
var
  Server: TTlsTestServer;
  Transport: THttpsTransport;
  Sink: TStringStream;
  ErrorText: string;
  RetryAfter: integer;
  Failed: boolean;
begin
  Server := TTlsTestServer.Create(TlsTestFile('localhost.pem'));
  Server.CloseEarly := True;
  Sink := TStringStream.Create('');
  Transport := THttpsTransport.Create('key', Format('https://localhost:%d/v1/messages', [Server.Port]));
  try
    Transport.TrustedFile := TlsTestFile('localhost.pem');
    Failed := False;
    try
      Transport.Post('{}', Sink, ErrorText, RetryAfter);
    except
      Failed := True;
    end;
    AssertTrue('the request failed, and the program goes on', Failed);
  finally
    FreeAndNil(Transport);
    FreeAndNil(Sink);
    FreeAndNil(Server);
  end;
end;

initialization
  RegisterTest(TTestAssistant);
  RegisterTest(TTestHttpsTransport);
end.
