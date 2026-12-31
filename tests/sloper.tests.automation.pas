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

// The design window's automation mode without the window: the listener on a
// document, the token, the endpoint files, and the connection serve --connect
// uses, with the window's hooks (undo labels, writes, open, ui_state, a
// change in progress). The listener runs its handler on its own thread here;
// the test thread waits on the connection meanwhile, so only one touches the
// document at a time.
unit Sloper.Tests.Automation;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, fpjson, Sloper.Tests.TestCase, Sloper.Document.PatternDocument, Sloper.API.Server, Sloper.API.Rpc,
  Sloper.API.Listener, Sloper.API.Connection;

type
  TTestAutomation = class(TOSTestCase)
  private
    FFolder: string;
    FDocument: TPatternDocument;
    FApi: TApiServer;
    FListener: TAutomationListener;
    FConnection: TApiConnection;
    FClientEvents: string;
    FWriteAllowed: boolean;
    // What the window answers instead of the API, when set
    FScriptedReply: string;
    function Request(const Line: string): string;
    procedure ClientChanged(Connected: boolean);
    function ConfirmWrite(const Path: string): boolean;
    function WindowState: TJSONObject;
    procedure Listen;
    // The method's result as JSON, or its error code as "error <code>"
    function Call(const Method: string; const Params: string = '{}'): string;
    // Waits for the listener's thread to report the client
    procedure WaitForEvents(const Expected: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTokens;
    procedure TestEndpointIsPrivate;
    procedure TestCallsReachTheDocument;
    procedure TestChangesAreLabelled;
    procedure TestWrongTokenRefused;
    procedure TestNoWindow;
    procedure TestReconnectsAfterDrop;
    procedure TestNotificationPassesThrough;
    procedure TestMcpThroughConnection;
    procedure TestBusyWhileUserEdits;
    // After New or Open in the window, the next call is told, since the IDs
    // and names it knows belong to the pattern that was open before
    procedure TestAnotherPatternIsReported;
    procedure TestWritesAsked;
    procedure TestOpenRefusedInWindow;
    procedure TestWindowState;
    procedure TestEndpointRemovedOnStop;
    procedure TestLongSocketPathRefused;
    procedure TestReplyNotJSON;
    procedure TestReplyWithoutResult;
    procedure TestErrorWithItsField;
    procedure TestLineThatDoesNotParse;
    procedure TestNoWindowAnswersTheLine;
    // An endpoint left by a window that closed without tidying up
    procedure TestStaleEndpointPassedOver;
    procedure TestWrongTokenEndpointPassedOver;
    // A connect that fails closes only its own socket: issue #401
    procedure TestFailedConnectClosesOnlyItsSocket;
  end;

implementation

uses
  Classes, ssockets, {$IFDEF UNIX} BaseUnix, Sockets, {$ENDIF} Sloper.Core.JSON, Sloper.Core.Version, Sloper.API.Endpoint, Sloper.API.MCP;

const
  ASSISTANT_PREFIX = 'Assistant: ';
  EVENT_WAIT_MS = 3000;
  EVENT_STEP_MS = 10;
  // A process with no window listening
  GONE_PID = 999999;

procedure TTestAutomation.SetUp;
begin
  FFolder := ConcatPaths([GetTempDir, 'opensloper-automation-test']);
  UseAutomationFolder(FFolder);
  FDocument := TPatternDocument.Create;
  FApi := TApiServer.CreateFor(FDocument);
  FApi.ChangePrefix := ASSISTANT_PREFIX;
  FApi.OpensFiles := False;
  FApi.OnConfirmWrite := @ConfirmWrite;
  FWriteAllowed := True;
  FScriptedReply := '';
  FClientEvents := '';
  FListener := nil;
  FConnection := TApiConnection.Create;
end;

procedure TTestAutomation.TearDown;
begin
  FreeAndNil(FConnection);
  FreeAndNil(FListener);
  FreeAndNil(FApi);
  FreeAndNil(FDocument);
  UseAutomationFolder('');
  RemoveDir(FFolder);
end;

function TTestAutomation.Request(const Line: string): string;
begin
  if FScriptedReply <> '' then
    Exit(FScriptedReply);
  Result := FApi.HandleLine(Line);
end;

procedure TTestAutomation.ClientChanged(Connected: boolean);
begin
  if Connected then
    FClientEvents := FClientEvents + '+'
  else
    FClientEvents := FClientEvents + '-';
end;

function TTestAutomation.ConfirmWrite(const Path: string): boolean;
begin
  Result := FWriteAllowed;
end;

function TTestAutomation.WindowState: TJSONObject;
begin
  Result := TJSONObject.Create(['selection', TJSONArray.Create]);
end;

procedure TTestAutomation.Listen;
var
  Err: string;
begin
  FListener := TAutomationListener.Start(@Request, @ClientChanged, False, Err);
  AssertTrue(Err, Assigned(FListener));
end;

function TTestAutomation.Call(const Method, Params: string): string;
var
  Data: TJSONData;
  Err: string;
  ParamObject: TJSONObject;
begin
  AssertTrue(Err, ParseJSONObject(Params, ParamObject, Err));
  try
    try
      Data := FConnection.CallMethod(Method, ParamObject);
      try
        Result := Data.AsJSON;
      finally
        FreeAndNil(Data);
      end;
    except
      on Failure: EApiError do
        Result := 'error ' + IntToStr(Failure.Code) + ': ' + Failure.Message;
    end;
  finally
    FreeAndNil(ParamObject);
  end;
end;

procedure TTestAutomation.WaitForEvents(const Expected: string);
var
  Waited: integer;
begin
  Waited := 0;
  while (FClientEvents <> Expected) and (Waited < EVENT_WAIT_MS) do
  begin
    Sleep(EVENT_STEP_MS);
    Inc(Waited, EVENT_STEP_MS);
  end;
  AssertEquals('client events', Expected, FClientEvents);
end;

procedure TTestAutomation.TestTokens;
var
  First, Second, Err: string;
  Index: integer;
begin
  AssertTrue(Err, NewAutomationToken(First, Err));
  AssertTrue(Err, NewAutomationToken(Second, Err));
  AssertEquals('32 bytes as hex', 64, Length(First));
  for Index := 1 to Length(First) do
    AssertTrue('hex', First[Index] in ['0' .. '9', 'a' .. 'f']);
  AssertFalse('new each time', First = Second);
  AssertTrue(SameToken(First, First));
  AssertFalse(SameToken(First, Second));
  AssertFalse('length differs', SameToken(First, Copy(First, 1, 63)));
  AssertFalse('empty never matches', SameToken('', ''));
end;

procedure TTestAutomation.TestEndpointIsPrivate;
var
  Endpoints: TAutomationEndpointArray;
  {$IFDEF UNIX}
  Info: TStat;
  {$ENDIF}
begin
  Listen;
  Endpoints := ReadAutomationEndpoints;
  AssertEquals('one window', 1, Length(Endpoints));
  AssertEquals('this process', integer(GetProcessID), Endpoints[0].Pid);
  AssertEquals('its token', FListener.Endpoint.Token, Endpoints[0].Token);
  {$IFDEF UNIX}
  AssertEquals(0, fpStat(FFolder, Info));
  AssertEquals('folder closed to others', 0, Info.st_mode and &077);
  AssertEquals(0, fpStat(Endpoints[0].InfoPath, Info));
  AssertEquals('token file the user''s only', &600, Info.st_mode and &777);
  AssertEquals(0, fpStat(Endpoints[0].SocketPath, Info));
  AssertEquals('socket the user''s only', 0, Info.st_mode and &077);
  {$ENDIF}
end;

procedure TTestAutomation.TestCallsReachTheDocument;
begin
  Listen;
  AssertTrue(Call('add_variable', '{"name": "ease", "formula": "12"}'), Pos('"ease"', Call('get_object', '{"name": "ease"}')) > 0);
  AssertTrue('an undo step in the window''s document', FDocument.CanUndo);
  FDocument.Undo;
  AssertTrue('gone with it', Call('get_object', '{"name": "ease"}').StartsWith('error'));
  WaitForEvents('+');
end;

procedure TTestAutomation.TestChangesAreLabelled;
begin
  Listen;
  Call('add_variable', '{"name": "ease", "formula": "12"}');
  AssertTrue(FDocument.UndoDescription, FDocument.UndoDescription.StartsWith(ASSISTANT_PREFIX));
end;

procedure TTestAutomation.TestWrongTokenRefused;
var
  Endpoint: TAutomationEndpoint;
  Lines: TSocketLines;
  Line: string;
begin
  Listen;
  Endpoint := FListener.Endpoint;
  Lines := TSocketLines.Create(ConnectAutomation(Endpoint));
  try
    Lines.WriteLine('{"jsonrpc": "2.0", "id": 1, "method": "authenticate", "params": {"token": "' + StringOfChar('0', 64) + '"}}');
    AssertEquals(Ord(lrLine), Ord(Lines.ReadLine(EVENT_WAIT_MS, AUTOMATION_LINE_LIMIT, Line)));
    AssertTrue('refused: ' + Line, Pos(IntToStr(RPC_REFUSED), Line) > 0);
    // And the window closes the connection
    AssertEquals('closed', Ord(lrClosed), Ord(Lines.ReadLine(EVENT_WAIT_MS, AUTOMATION_LINE_LIMIT, Line)));
  finally
    FreeAndNil(Lines);
  end;
  AssertEquals('never admitted', '', FClientEvents);
  // A request that is not authenticate first is refused too
  Lines := TSocketLines.Create(ConnectAutomation(Endpoint));
  try
    Lines.WriteLine('{"jsonrpc": "2.0", "id": 1, "method": "list_objects"}');
    AssertEquals(Ord(lrLine), Ord(Lines.ReadLine(EVENT_WAIT_MS, AUTOMATION_LINE_LIMIT, Line)));
    AssertTrue('refused: ' + Line, Pos(IntToStr(RPC_REFUSED), Line) > 0);
  finally
    FreeAndNil(Lines);
  end;
end;

procedure TTestAutomation.TestNoWindow;
begin
  AssertTrue(Call('list_objects').StartsWith('error ' + IntToStr(RPC_REFUSED)));
  AssertFalse(FConnection.Connected);
end;

procedure TTestAutomation.TestReconnectsAfterDrop;
begin
  Listen;
  AssertFalse(Call('list_objects').StartsWith('error'));
  WaitForEvents('+');
  FListener.Disconnect;
  WaitForEvents('+-');
  AssertTrue('the call that finds it gone fails', Call('list_objects').StartsWith('error'));
  AssertFalse('and the next connects again', Call('list_objects').StartsWith('error'));
  WaitForEvents('+-+');
end;

procedure TTestAutomation.TestNotificationPassesThrough;
begin
  Listen;
  AssertEquals('no reply waited for', '', FConnection.HandleLine('{"jsonrpc": "2.0", "method": "evaluate"}'));
  AssertTrue(Pos('"result"', FConnection.HandleLine('{"jsonrpc": "2.0", "id": 4, "method": "evaluate"}')) > 0);
end;

procedure TTestAutomation.TestMcpThroughConnection;
var
  Mcp: TMcpServer;
  Reply: string;
begin
  Listen;
  Mcp := TMcpServer.CreateFor(FConnection);
  FConnection := nil;
  try
    Reply := Mcp.HandleLine('{"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "add_variable", ' +
      '"arguments": {"name": "ease", "formula": "5"}}}');
    AssertTrue(Reply, Pos('"isError"', Reply) = 0);
    AssertTrue(FDocument.UndoDescription.StartsWith(ASSISTANT_PREFIX));
    // The handshake is answered here, without the window
    AssertTrue(Pos(APP_NAME_LOWER, Mcp.HandleLine('{"jsonrpc": "2.0", "id": 2, "method": "initialize", "params": {}}')) > 0);
  finally
    FreeAndNil(Mcp);
  end;
end;

procedure TTestAutomation.TestBusyWhileUserEdits;
begin
  Listen;
  Call('add_variable', '{"name": "ease", "formula": "12"}');
  FDocument.BeginChange('Drag');
  try
    AssertTrue('edits wait', Call('set_formula', '{"name": "ease", "field": "formula", "formula": "3"}').StartsWith(
      'error ' + IntToStr(RPC_REFUSED)));
    AssertTrue('so does saving', Call('save', '{"path": "x.sloper"}').StartsWith('error ' + IntToStr(RPC_REFUSED)));
    AssertFalse('reading does not', Call('get_object', '{"name": "ease"}').StartsWith('error'));
    AssertTrue('the user''s change is still open', FDocument.ChangeOpen);
  finally
    FDocument.CancelChange;
  end;
end;

procedure TTestAutomation.TestAnotherPatternIsReported;
var
  Reply: string;
begin
  Listen;
  Call('add_variable', '{"name": "ease", "formula": "12"}');
  FDocument.NewPattern(FDocument.Pattern.Units);
  Reply := Call('get_object', '{"name": "ease"}');
  AssertTrue(Reply, Reply.StartsWith('error ' + IntToStr(RPC_REFUSED)));
  AssertTrue(Reply, Pos(rsApiPatternReplaced, Reply) > 0);
  AssertFalse('then calls go on', Call('list_objects').StartsWith('error'));
end;

procedure TTestAutomation.TestWritesAsked;
var
  Path: string;
begin
  Listen;
  Path := ConcatPaths([FFolder, 'claude.sloper']);
  FWriteAllowed := False;
  AssertTrue('declined', Call('save', '{"path": "' + StringReplace(Path, '\', '\\', [rfReplaceAll]) + '"}').StartsWith('error'));
  AssertFalse(FileExists(Path));
  FWriteAllowed := True;
  AssertFalse('allowed', Call('save', '{"path": "' + StringReplace(Path, '\', '\\', [rfReplaceAll]) + '"}').StartsWith('error'));
  AssertTrue(FileExists(Path));
  DeleteFile(Path);
end;

procedure TTestAutomation.TestOpenRefusedInWindow;
begin
  Listen;
  AssertTrue(Call('open', '{"path": "anything.sloper"}').StartsWith('error ' + IntToStr(RPC_REFUSED)));
  AssertTrue(Call('import_pattern', '{"path": "anything.sm2d"}').StartsWith('error ' + IntToStr(RPC_REFUSED)));
end;

procedure TTestAutomation.TestWindowState;
begin
  Listen;
  AssertTrue('without the window', Call('ui_state').StartsWith('error ' + IntToStr(RPC_REFUSED)));
  FApi.OnWindowState := @WindowState;
  AssertEquals('{ "selection" : [] }', Call('ui_state'));
end;

procedure TTestAutomation.TestEndpointRemovedOnStop;
var
  Endpoint: TAutomationEndpoint;
begin
  Listen;
  Call('list_objects');
  Endpoint := FListener.Endpoint;
  FreeAndNil(FListener);
  AssertFalse('endpoint file', FileExists(Endpoint.InfoPath));
  {$IFDEF UNIX}
  AssertFalse('socket', FileExists(Endpoint.SocketPath));
  {$ENDIF}
  AssertEquals(0, Length(ReadAutomationEndpoints));
  AssertTrue('the connection finds it gone', Call('list_objects').StartsWith('error'));
end;

// A run folder too deep for a socket is reported, not a crash
procedure TTestAutomation.TestLongSocketPathRefused;
var
  Deep, Err: string;
begin
  {$IFDEF UNIX}
  Deep := ConcatPaths([FFolder, StringOfChar('d', 120)]);
  UseAutomationFolder(Deep);
  try
    FListener := TAutomationListener.Start(@Request, @ClientChanged, False, Err);
    AssertFalse('not started', Assigned(FListener));
    AssertTrue(Err, Pos('too long', Err) > 0);
  finally
    UseAutomationFolder(FFolder);
    RemoveDir(Deep);
  end;
  {$ENDIF}
end;

procedure TTestAutomation.TestReplyNotJSON;
begin
  Listen;
  FScriptedReply := 'not json';
  AssertTrue(Call('list_objects').StartsWith('error ' + IntToStr(RPC_INTERNAL_ERROR)));
end;

procedure TTestAutomation.TestReplyWithoutResult;
begin
  Listen;
  FScriptedReply := '{"jsonrpc": "2.0", "id": 1}';
  AssertEquals('error ' + IntToStr(RPC_INTERNAL_ERROR) + ': ' + rsConnectLost, Call('list_objects'));
end;

// The field and place of a formula's mistake come through, for the caller to show
procedure TTestAutomation.TestErrorWithItsField;
var
  Params: TJSONObject;
begin
  Listen;
  FScriptedReply := '{"jsonrpc": "2.0", "id": 1, "error": {"code": -32602, "message": "Bad formula", ' +
    '"data": {"field": "x", "position": 3}}}';
  Params := TJSONObject.Create;
  try
    try
      FConnection.CallMethod('set_formula', Params).Free;
      Fail('not refused');
    except
      on Failure: EApiError do
      begin
        AssertEquals(-32602, Failure.Code);
        AssertEquals('Bad formula', Failure.Message);
        AssertEquals('x', Failure.FieldName);
        AssertEquals(3, Failure.Position);
      end;
    end;
  finally
    FreeAndNil(Params);
  end;
end;

// Passed to the window, which answers it with a parse error
procedure TTestAutomation.TestLineThatDoesNotParse;
var
  Reply: string;
begin
  Listen;
  Reply := FConnection.HandleLine('{not json');
  AssertTrue(Reply, Pos('"error"', Reply) > 0);
  AssertTrue(Reply, Pos(IntToStr(RPC_PARSE_ERROR), Reply) > 0);
end;

procedure TTestAutomation.TestNoWindowAnswersTheLine;
var
  Reply: string;
begin
  Reply := FConnection.HandleLine('{"jsonrpc": "2.0", "id": 7, "method": "evaluate"}');
  AssertTrue(Reply, Pos('"error"', Reply) > 0);
  AssertTrue(Reply, Pos(IntToStr(RPC_REFUSED), Reply) > 0);
  AssertTrue('to its id: ' + Reply, Pos('7', Reply) > 0);
  AssertEquals('a notification gets no answer', '', FConnection.HandleLine('{"jsonrpc": "2.0", "method": "evaluate"}'));
end;

procedure TTestAutomation.TestStaleEndpointPassedOver;
var
  Stale: TAutomationEndpoint;
  Err: string;
begin
  Stale := AutomationEndpointFor(FFolder, 999999);
  Stale.Token := 'abc';
  AssertTrue(Err, ForceDirectories(FFolder));
  AssertTrue(Err, WriteAutomationEndpoint(Stale, Err));
  try
    AssertEquals('one endpoint', 1, Length(ReadAutomationEndpoints));
    AssertEquals('error ' + IntToStr(RPC_REFUSED) + ': ' + rsConnectNoWindow, Call('list_objects'));
    AssertFalse(FConnection.Connected);
  finally
    DeleteFile(Stale.InfoPath);
  end;
end;

procedure TTestAutomation.TestWrongTokenEndpointPassedOver;
var
  Wrong: TAutomationEndpoint;
  Err: string;
begin
  Listen;
  // The window's socket, but not its token, and its own endpoint file gone
  Wrong := AutomationEndpointFor(FFolder, 999999);
  Wrong.SocketPath := FListener.Endpoint.SocketPath;
  Wrong.Port := FListener.Endpoint.Port;
  Wrong.Token := StringOfChar('0', Length(FListener.Endpoint.Token));
  AssertTrue(Err, WriteAutomationEndpoint(Wrong, Err));
  AssertTrue(DeleteFile(FListener.Endpoint.InfoPath));
  try
    AssertEquals('error ' + IntToStr(RPC_REFUSED) + ': ' + rsConnectNoWindow, Call('list_objects'));
    AssertFalse(FConnection.Connected);
  finally
    DeleteFile(Wrong.InfoPath);
  end;
end;

// Descriptor 0 is free once a process closes standard input, and the next
// socket or file opened takes it: a window's own listening socket did in
// TTestAppLink.TestStaleEndpointSkipped. Here a pipe holds it.
procedure TTestAutomation.TestFailedConnectClosesOnlyItsSocket;
{$IFDEF UNIX}
var
  Kept, Unused, Next: cint;
  Pipe: TFilDes;
  Gone: TAutomationEndpoint;
  Connected: TSocketStream;
{$ENDIF}
begin
  {$IFDEF UNIX}
  // -1 when an earlier failed connect has closed it already
  Kept := fpDup(0);
  try
    fpClose(0);
    AssertEquals('pipe', 0, fpPipe(Pipe));
    try
      AssertEquals('the pipe holds descriptor 0', 0, Pipe[0]);
      // The number the failed connect's socket takes, free again afterwards
      Unused := fpSocket(AF_UNIX, SOCK_STREAM, 0);
      fpClose(Unused);
      Gone := AutomationEndpointFor(FFolder, GONE_PID);
      Connected := nil;
      try
        Connected := ConnectAutomation(Gone);
        Fail('connected to no window');
      except
        on ESocketError do ;
      end;
      FreeAndNil(Connected);
      AssertTrue('descriptor 0 still open', fpFcntl(0, F_GETFD) <> -1);
      Next := fpSocket(AF_UNIX, SOCK_STREAM, 0);
      fpClose(Next);
      AssertEquals('the failed socket closed', Unused, Next);
    finally
      fpClose(Pipe[1]);
      fpClose(Pipe[0]);
    end;
  finally
    if Kept >= 0 then
    begin
      fpDup2(Kept, 0);
      fpClose(Kept);
    end;
  end;
  {$ENDIF}
end;

initialization
  RegisterTest(TTestAutomation);
end.
