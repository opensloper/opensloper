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

// Claude through a host in the desktop apps: finding the host's assistant, and
// asking it, against a stand-in host that answers from a script. Nothing
// here calls Claude.
unit Sloper.Tests.HostAssistant;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Net.Host, Sloper.Assistant.HostAccess, Sloper.Assistant.Asker, Sloper.Tests.StandInHost,
  Sloper.Tests.TestCase;

type
  // Answers usage with Usage, and each messages with the next of Script,
  // '422 TEXT' being a refusal
  TStandInAssistant = class(TStandInHost)
  private
    FUsage: string;
    FUsageStatus: integer;
    FScript: TStringList;
  protected
    function AssistantAnswer(const Method, Request, Headers, Body: string; out Status: integer): string; override;
  public
    constructor Create;
    destructor Destroy; override;
    property Usage: string read FUsage write FUsage;
    property UsageStatus: integer read FUsageStatus write FUsageStatus;
    property Script: TStringList read FScript;
  end;

  TTestHostAssistant = class(TOSTestCase)
  private
    FFolder: string;
    FHost: TStandInAssistant;
    FClient: THostClient;
    FAsker: TAssistantAsker;
    FFound: THostAssistant;
    FDone: integer;
    procedure SignIn;
    function Look(WithUse: boolean = True): THostAssistant;
    function KeptKey: string;
    procedure CheckState(const Msg: string; Expected: THostAssistantState; const Found: THostAssistant);
    // An asker on the host's assistant, as the Design app's
    procedure MakeAsker;
    procedure TaskDone(const Found: THostAssistant);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestReady;
    procedure TestUseOnlyWhenAskedFor;
    procedure TestNoHost;
    procedure TestHostWithoutAnAssistant;
    procedure TestAssistantElsewhereLeftOut;
    procedure TestNotSignedIn;
    procedure TestRefusedKeyRemoved;
    procedure TestNotOffered;
    procedure TestUnavailable;
    procedure TestUsedUp;
    procedure TestNotReached;
    procedure TestHostInTrouble;
    procedure TestTask;
    procedure TestForgottenTaskSaysNothing;
    procedure TestQuestion;
    procedure TestRedirectNotFollowed;
    procedure TestRefusals;
    procedure TestBusyIsTriedAgain;
    procedure TestLongRefusalCut;
    procedure TestChoice;
  end;

implementation

uses
  testregistry, fpjson, Sloper.Core.JSON, Sloper.Core.Settings, Sloper.Net.KeyStore, Sloper.Assistant.Http,
  Sloper.Assistant.HostAnswers, Sloper.Assistant.Choice, Sloper.API.Methods, Sloper.Assistant.Conversation;

const
  SOON_MS = 10000;
  WAIT_MS = 10;
  WITH_ASSISTANT = '{"name": "Stand-in Files", "api": "/storage/", "authorize": "/authorize", "token": "/token", ' +
    '"revoke": "/revoke", "assistant": "%s"}';
  HELLO_ANSWER = 'event: message_start'#10'data: {"type": "message_start", "message": {"content": []}}'#10#10 +
    'event: content_block_start'#10'data: {"type": "content_block_start", "index": 0, "content_block": {"type": "text", "text": ""}}'#10#10 +
    'event: content_block_delta'#10'data: {"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": "Hello"}}'#10#10 +
    'event: content_block_stop'#10'data: {"type": "content_block_stop", "index": 0}'#10#10 +
    'event: message_delta'#10'data: {"type": "message_delta", "delta": {"stop_reason": "end_turn"}}'#10#10 +
    'event: message_stop'#10'data: {"type": "message_stop"}'#10#10;

constructor TStandInAssistant.Create;
begin
  FScript := TStringList.Create;
  FUsage := '{"available": true, "left": 0.8}';
  FUsageStatus := 200;
  inherited Create;
  Discovery := Format(WITH_ASSISTANT, ['/assistant/']);
end;

destructor TStandInAssistant.Destroy;
begin
  inherited Destroy;
  FreeAndNil(FScript);
end;

function TStandInAssistant.AssistantAnswer(const Method, Request, Headers, Body: string; out Status: integer): string;
begin
  if not Allowed(Headers, Status, Result) then
    Exit;
  if (Method = 'GET') and (Request = 'usage') then
  begin
    Status := FUsageStatus;
    Exit(FUsage);
  end;
  if (Method <> 'POST') or (Request <> 'messages') or (FScript.Count = 0) then
  begin
    Status := 404;
    Exit('{}');
  end;
  Result := FScript[0];
  FScript.Delete(0);
  if Result.StartsWith('event:') then
    Exit;
  Status := StrToInt(Copy(Result, 1, 3));
  Result := Copy(Result, 5, Length(Result));
end;

procedure TTestHostAssistant.SetUp;
begin
  inherited SetUp;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-host-assistant-test-' + IntToStr(GetProcessID)]);
  ForceDirectories(FFolder);
  UseHostKeyFolder(FFolder);
  FHost := TStandInAssistant.Create;
  FClient := THostClient.Create;
  FDone := 0;
end;

procedure TTestHostAssistant.TearDown;
begin
  FreeAndNil(FAsker);
  FreeAndNil(FClient);
  FreeAndNil(FHost);
  DeleteFile(HostKeyFile);
  UseHostKeyFolder('');
  RemoveDir(FFolder);
  inherited TearDown;
end;

procedure TTestHostAssistant.SignIn;
var
  Err: string;
begin
  FHost.Key := STAND_IN_KEY;
  AssertTrue(Err, SaveHostKey(FHost.Address, STAND_IN_KEY, Err));
end;

function TTestHostAssistant.Look(WithUse: boolean): THostAssistant;
begin
  Result := FindHostAssistant(FClient, FHost.Address, WithUse);
  AssertEquals('no key in the message', 0, Pos(STAND_IN_KEY, Result.Message));
end;

function TTestHostAssistant.KeptKey: string;
var
  Err: string;
begin
  AssertTrue(Err, ReadHostKey(FHost.Address, Result, Err));
end;

procedure TTestHostAssistant.CheckState(const Msg: string; Expected: THostAssistantState; const Found: THostAssistant);
begin
  AssertEquals(Msg, Ord(Expected), Ord(Found.State));
end;

procedure TTestHostAssistant.TaskDone(const Found: THostAssistant);
begin
  FFound := Found;
  Inc(FDone);
end;

procedure TTestHostAssistant.TestReady;
var
  Found: THostAssistant;
begin
  SignIn;
  Found := Look;
  CheckState('signed in', hsSignedIn, Found);
  AssertEquals('Stand-in Files', Found.Name);
  AssertEquals(FHost.Address + '/assistant/', Found.Url);
  AssertEquals(STAND_IN_KEY, Found.Key);
  AssertTrue('can be asked', Found.HasUse and Found.Use.Available);
  AssertNear('the share left', 0.8, Found.Use.Left);
  AssertEquals('nothing to say', '', Found.Message);
end;

procedure TTestHostAssistant.TestUseOnlyWhenAskedFor;
var
  Found: THostAssistant;
begin
  SignIn;
  Found := Look(False);
  CheckState('signed in', hsSignedIn, Found);
  AssertFalse('not known', Found.HasUse);
  AssertEquals('not asked', 0, Pos('/assistant/', FHost.Requests));
end;

procedure TTestHostAssistant.TestNoHost;
var
  Found: THostAssistant;
begin
  Found := FindHostAssistant(FClient, '', True);
  CheckState('none', hsNone, Found);
  AssertEquals(rsHostAssistantNoHost, Found.Message);
end;

procedure TTestHostAssistant.TestHostWithoutAnAssistant;
var
  Found: THostAssistant;
  Info: THostInfo;
  User, Err: string;
begin
  SignIn;
  // The stand-in's usual file, which names none
  FHost.Discovery := '';
  Found := Look;
  CheckState('none', hsNone, Found);
  AssertEquals(Format(rsHostAssistantNone, ['Stand-in Files']), Found.Message);
  AssertEquals('no key given', '', Found.Key);
  AssertEquals('still signed in', STAND_IN_KEY, KeptKey);
  AssertTrue('its storage works', (FClient.Find(FHost.Address, Info, Err) = haDone) and
    (FClient.Session(Info, STAND_IN_KEY, User, Err) = haDone));
end;

procedure TTestHostAssistant.TestAssistantElsewhereLeftOut;
const
  ADDRESSES: array[0..3] of string = ('https://other.example/assistant/', '//other.example/', '/assistant', '/assistant/?a=1/');
var
  Address, Err: string;
  Info: THostInfo;
begin
  SignIn;
  for Address in ADDRESSES do
  begin
    FHost.Discovery := Format(WITH_ASSISTANT, [Address]);
    CheckState(Address, hsNone, Look);
    AssertTrue('the rest still counts', FClient.Find(FHost.Address, Info, Err) = haDone);
  end;
end;

procedure TTestHostAssistant.TestNotSignedIn;
var
  Found: THostAssistant;
begin
  Found := Look;
  CheckState('signed out', hsSignedOut, Found);
  AssertEquals(Format(rsHostAssistantSignIn, ['Stand-in Files']), Found.Message);
  AssertEquals('not asked', 0, Pos('/assistant/', FHost.Requests));
end;

procedure TTestHostAssistant.TestRefusedKeyRemoved;
var
  Found: THostAssistant;
begin
  SignIn;
  // Revoked on the host's own pages
  FHost.Key := '';
  Found := Look;
  CheckState('signed out', hsSignedOut, Found);
  AssertEquals('no key to ask with', '', Found.Key);
  AssertEquals('removed', '', KeptKey);
end;

procedure TTestHostAssistant.TestNotOffered;
var
  Found: THostAssistant;
begin
  SignIn;
  FHost.NotOffered := True;
  Found := Look;
  CheckState('still signed in', hsSignedIn, Found);
  AssertTrue(Found.Use.Outcome = aoNotOffered);
  AssertEquals('the host''s own message', STAND_IN_MESSAGE, Found.Message);
  AssertEquals('kept', STAND_IN_KEY, KeptKey);
end;

procedure TTestHostAssistant.TestUnavailable;
var
  Found: THostAssistant;
begin
  SignIn;
  FHost.UsageStatus := 503;
  FHost.Usage := '{"error": "unavailable", "message": "Back on Monday"}';
  Found := Look;
  CheckState('still signed in', hsSignedIn, Found);
  AssertTrue(Found.Use.Outcome = aoUnavailable);
  AssertEquals('Back on Monday', Found.Message);
  FHost.UsageStatus := 200;
  FHost.Usage := 'not JSON';
  Found := Look;
  AssertFalse(Found.Use.Available);
  AssertEquals(rsAssistantHostUnavailable, Found.Message);
end;

procedure TTestHostAssistant.TestUsedUp;
var
  Found: THostAssistant;
begin
  SignIn;
  FHost.Usage := '{"available": false, "left": 0, "resets": "2026-12-29T09:00:00Z", "error": "used_up"}';
  Found := Look;
  AssertTrue(Found.Use.Outcome = aoUsedUp);
  AssertTrue('when it starts again', Found.Use.HasResets);
  AssertEquals(rsAssistantHostUsedUp, Found.Message);
end;

procedure TTestHostAssistant.TestNotReached;
var
  Found: THostAssistant;
begin
  SignIn;
  FHost.LoseAnswer := True;
  Found := Look;
  CheckState('not known', hsNotReached, Found);
  AssertTrue('says why', Found.Message <> '');
  AssertEquals('kept', STAND_IN_KEY, KeptKey);
  // The file came, but no answer about the use
  FHost.LoseAnswer := False;
  FHost.LoseAfter := FHost.RequestCount + 1;
  Found := Look;
  CheckState('signed in', hsSignedIn, Found);
  AssertTrue(Found.Use.Outcome = aoUnavailable);
  AssertEquals('kept still', STAND_IN_KEY, KeptKey);
end;

// A host that restarts, or its proxy meanwhile, says nothing of what it offers
procedure TTestHostAssistant.TestHostInTrouble;
const
  STATUSES: array[0..2] of integer = (502, 503, 429);
var
  Known, Found: THostAssistant;
  HttpStatus: integer;
begin
  SignIn;
  Known := Look;
  for HttpStatus in STATUSES do
  begin
    FHost.DiscoveryStatus := HttpStatus;
    Found := Look;
    CheckState(Format('not known, %d', [HttpStatus]), hsNotReached, Found);
    AssertTrue('says why: ' + Found.Message, Pos(IntToStr(HttpStatus), Found.Message) > 0);
    CheckState('what was known stays', hsSignedIn, LatestAnswer(Known, Found));
  end;
  AssertEquals('kept', STAND_IN_KEY, KeptKey);
  // One that has no such file offers nothing
  FHost.DiscoveryStatus := 404;
  CheckState('no file', hsNone, Look);
end;

procedure TTestHostAssistant.TestTask;
var
  Started: QWord;
begin
  SignIn;
  THostAssistantTask.Create(FHost.Address, True, @TaskDone);
  Started := GetTickCount64;
  while (FDone = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(WAIT_MS);
  AssertEquals('done once', 1, FDone);
  CheckState('found', hsSignedIn, FFound);
end;

type
  // Counts those that ended, as a task frees itself
  TCountedTask = class(THostAssistantTask)
  public
    destructor Destroy; override;
  end;

var
  TasksEnded: longint;

destructor TCountedTask.Destroy;
begin
  inherited Destroy;
  InterlockedIncrement(TasksEnded);
end;

// As when the window closes meanwhile
procedure TTestHostAssistant.TestForgottenTaskSaysNothing;
var
  Task: THostAssistantTask;
  Started: QWord;
begin
  FHost.Stall := True;
  TasksEnded := 0;
  Task := TCountedTask.Create(FHost.Address, True, @TaskDone);
  Started := GetTickCount64;
  while (FHost.RequestCount = 0) and (GetTickCount64 - Started < SOON_MS) do
    Sleep(WAIT_MS);
  Task.Forget;
  while (TasksEnded = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(WAIT_MS);
  AssertEquals('ended soon', 1, TasksEnded);
  AssertEquals('said nothing', 0, FDone);
end;

procedure TTestHostAssistant.MakeAsker;
begin
  FreeAndNil(FAsker);
  FAsker := TAssistantAsker.CreateFor(THostTransport.Create(STAND_IN_KEY, FHost.Address + '/assistant/'), ApiMethods, 'Instructions');
  FAsker.HostApp := 'design';
  FAsker.RetryDelayMs := 1;
end;

procedure TTestHostAssistant.TestQuestion;
var
  Reason, Sent, Err: string;
  Body: TJSONObject;
begin
  SignIn;
  MakeAsker;
  FHost.Script.Add(HELLO_ANSWER);
  AssertTrue(Reason, FAsker.Ask('Hi', Reason));
  Sent := FHost.Requests;
  AssertTrue('where', Pos('POST /assistant/messages ', Sent) > 0);
  AssertTrue('the host''s key', Pos('bearer ' + LowerCase(STAND_IN_KEY), LowerCase(Sent)) > 0);
  AssertEquals('not Anthropic''s header', 0, Pos('x-api-key', LowerCase(Sent)));
  AssertEquals('nor its version', 0, Pos('anthropic-', LowerCase(Sent)));
  AssertTrue(Err, ParseJSONObject(Copy(Sent, Pos(#13#10#13#10, Sent) + 4, Length(Sent)).Trim, Body, Err));
  try
    AssertEquals('only what the host takes', 4, Body.Count);
    AssertEquals('design', Body.Get('app', ''));
  finally
    FreeAndNil(Body);
  end;
end;

// The key never goes on to another address
procedure TTestHostAssistant.TestRedirectNotFollowed;
var
  Other: TStandInAssistant;
  Reason: string;
begin
  SignIn;
  MakeAsker;
  Other := TStandInAssistant.Create;
  try
    FHost.MovedTo := Other.Address;
    AssertFalse(FAsker.Ask('Hi', Reason));
    AssertEquals('not asked', 0, Other.RequestCount);
  finally
    FreeAndNil(Other);
  end;
end;

procedure TTestHostAssistant.TestRefusals;

  procedure Check(const Answer: string; Expected: TAssistantOutcome; const Message: string);
  var
    Reason: string;
  begin
    MakeAsker;
    FHost.Script.Add(Answer);
    AssertFalse(Answer, FAsker.Ask('Hi', Reason));
    AssertEquals(Answer, Ord(Expected), Ord(FAsker.Outcome));
    AssertEquals(Message, Reason);
  end;

begin
  SignIn;
  Check('429 {"error": "used_up", "message": "Used up"}', aoUsedUp, 'Used up');
  Check('403 {"error": "not_offered", "message": "Not for you"}', aoNotOffered, 'Not for you');
  Check('503 {"error": "unavailable"}', aoUnavailable, rsAssistantHostUnavailable);
  Check('413 {"error": "too_large"}', aoTooLong, rsAssistantConversationTooLong);
  Check('422 {"error": "invalid", "message": "Bad tools"}', aoFailed, 'Bad tools');
  FHost.Key := '';
  Check('200 {}', aoSignedOut, 'Sign in');
end;

procedure TTestHostAssistant.TestBusyIsTriedAgain;
var
  Reason: string;
begin
  SignIn;
  MakeAsker;
  FHost.Script.Add('503 {"error": "busy"}');
  FHost.Script.Add(HELLO_ANSWER);
  AssertTrue(Reason, FAsker.Ask('Hi', Reason));
  AssertEquals('twice', 2, FHost.RequestCount);
  // Too long to wait for
  MakeAsker;
  FHost.RetryAfter := LONGEST_RETRY_AFTER + 1;
  FHost.Script.Add('503 {"error": "busy", "message": "Come back later"}');
  AssertFalse(FAsker.Ask('Hi', Reason));
  AssertEquals('Come back later', Reason);
end;

procedure TTestHostAssistant.TestLongRefusalCut;
var
  Transport: THostTransport;
  Sink: TStringStream;
  ErrorText: string;
  RetryAfter: integer;
begin
  SignIn;
  FHost.Script.Add('422 ' + StringOfChar('x', 200000));
  Sink := TStringStream.Create('');
  Transport := THostTransport.Create(STAND_IN_KEY, FHost.Address + '/assistant/');
  try
    AssertEquals(422, Transport.Post('{}', Sink, ErrorText, RetryAfter));
    AssertEquals(64 * 1024, Length(ErrorText));
  finally
    FreeAndNil(Transport);
    FreeAndNil(Sink);
  end;
end;

procedure TTestHostAssistant.TestChoice;

  procedure Check(const Msg: string; Expected, Choice: TAssistantThrough; HasKey, HostHasAssistant: boolean);
  begin
    AssertEquals(Msg, Ord(Expected), Ord(AssistantThroughNow(Choice, HasKey, HostHasAssistant)));
  end;

begin
  Check('the key first', atKey, atUnset, True, True);
  Check('else the host', atHost, atUnset, False, True);
  Check('neither', atKey, atUnset, False, False);
  Check('the host chosen', atHost, atHost, True, True);
  Check('and kept when it cannot be used', atHost, atHost, True, False);
  Check('the key chosen and removed', atKey, atKey, False, True);
end;

initialization
  RegisterTest(TTestHostAssistant);

end.
