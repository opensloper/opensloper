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

// A host that keeps users' files, standing in for a real one in the tests of
// signing in from the desktop: a plain HTTP server on 127.0.0.1 that finds,
// exchanges, answers for and revokes keys as documents/design/web-version.md
// says. Its authorize page is not here: the test's browser answers for the user.
unit Sloper.Tests.StandInHost;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, ssockets;

type
  TStandInHost = class(TThread)
  private
    FServer: TInetServer;
    FPort: word;
    FLock: TCriticalSection;
    FRequests: TStringList;
    FChallenge, FRedirectUri, FCode, FKey: string;
    FDiscovery, FTokenAnswer: string;
    FTokenStatus, FDiscoveryStatus: integer;
    FMovedTo, FUser: string;
    FLoseAfter, FRetryAfter: integer;
    FNotOffered, FStall, FLoseAnswer: boolean;
    procedure Idle(Sender: TObject);
    procedure Connected(Sender: TObject; Data: TSocketStream);
    function Answer(const Method, Path, Headers, Body: string; out Status: integer): string;
    function ExchangeAnswer(const Body: string; out Status: integer): string;
  protected
    // Whether Headers have the key of a user offered storage; else the answer
    // that says why not
    function Allowed(const Headers: string; out Status: integer; out Refusal: string): boolean;
    // The storage API's, Request being what follows its address. Here only the
    // session; called on the host's thread.
    function StorageAnswer(const Method, Request, Headers, Body: string; out Status: integer): string; virtual;
    // The same for the assistant API; here there is none
    function AssistantAnswer(const Method, Request, Headers, Body: string; out Status: integer): string; virtual;
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    function Address: string;
    // As the authorize page does when the user chooses Allow: the code bound
    // to what the page was opened with
    function Allow(const AuthorizeUrl: string): string;
    // Every request so far, headers and body
    function Requests: string;
    function RequestCount: integer;
    // The key given, until it is revoked
    property Key: string read FKey write FKey;
    // Sent in place of the usual ones, when not ''
    property Discovery: string read FDiscovery write FDiscovery;
    property DiscoveryStatus: integer read FDiscoveryStatus write FDiscoveryStatus;
    property TokenAnswer: string read FTokenAnswer write FTokenAnswer;
    property TokenStatus: integer read FTokenStatus write FTokenStatus;
    // When not '', every request but the discovery is redirected there
    property MovedTo: string read FMovedTo write FMovedTo;
    // The user is signed in, but not offered cloud storage
    property NotOffered: boolean read FNotOffered write FNotOffered;
    // Read requests and never answer, until freed
    property Stall: boolean read FStall write FStall;
    // Do as asked, then hang up without answering, as a lost connection
    property LoseAnswer: boolean read FLoseAnswer write FLoseAnswer;
    // The same for every request after this many; 0 for none
    property LoseAfter: integer read FLoseAfter write FLoseAfter;
    // Sent as Retry-After, in seconds, when over 0
    property RetryAfter: integer read FRetryAfter write FRetryAfter;
    // Who the key belongs to; ada at first
    property User: string read FUser write FUser;
  end;

const
  // The code the page shows for typing
  STAND_IN_CODE = 'BCDF-GHJK';
  STAND_IN_KEY = 'stand-in-key-0123456789';
  STAND_IN_MESSAGE = 'Cloud storage comes with <Plus>';

// A value of an address's query or of a form, %XX read
function FormValue(const Text, Name: string): string;

implementation

uses
  Sockets, httpprotocol, Sloper.Net.SignIn;

const
  IDLE_MS = 20;
  READ_MS = 2000;
  LINE_BREAK = #13#10;
  STORAGE_PATH = '/storage/';
  ASSISTANT_PATH = '/assistant/';
  HOST_DISCOVERY = '{"name": "Stand-in Files", "api": "/storage/", "authorize": "/authorize", "token": "/token", "revoke": "/revoke", ' +
    '"typed_code": true, "later": 1}';

function FormValue(const Text, Name: string): string;
var
  Part: string;
begin
  Result := '';
  for Part in Copy(Text, Pos('?', Text) + 1, Length(Text)).Split(['&']) do
    if Part.StartsWith(Name + '=') then
      Exit(HTTPDecode(Copy(Part, Length(Name) + 2, Length(Part))));
end;

constructor TStandInHost.Create;
var
  SocketAddress: TInetSockAddr;
  AddressLength: TSockLen;
begin
  inherited Create(True);
  FLock := TCriticalSection.Create;
  FRequests := TStringList.Create;
  FUser := 'ada';
  FServer := TInetServer.Create('127.0.0.1', 0);
  FServer.Listen;
  AddressLength := SizeOf(SocketAddress);
  fpGetSockName(FServer.Socket, @SocketAddress, @AddressLength);
  FPort := NToHs(SocketAddress.sin_port);
  FServer.AcceptIdleTimeOut := IDLE_MS;
  FServer.OnIdle := @Idle;
  FServer.OnConnect := @Connected;
  Start;
end;

destructor TStandInHost.Destroy;
begin
  Terminate;
  WaitFor;
  FreeAndNil(FServer);
  FreeAndNil(FRequests);
  FreeAndNil(FLock);
  inherited Destroy;
end;

function TStandInHost.Address: string;
begin
  Result := Format('http://127.0.0.1:%d', [FPort]);
end;

function TStandInHost.Allow(const AuthorizeUrl: string): string;
begin
  FChallenge := FormValue(AuthorizeUrl, 'code_challenge');
  FRedirectUri := FormValue(AuthorizeUrl, 'redirect_uri');
  if FRedirectUri.StartsWith('http') then
  begin
    FCode := 'code+/=1';
    Exit(FCode);
  end;
  FCode := STAND_IN_CODE.Replace('-', '');
  Result := STAND_IN_CODE;
end;

function TStandInHost.Requests: string;
begin
  FLock.Enter;
  try
    Result := FRequests.Text;
  finally
    FLock.Leave;
  end;
end;

function TStandInHost.RequestCount: integer;
begin
  FLock.Enter;
  try
    Result := FRequests.Count;
  finally
    FLock.Leave;
  end;
end;

function TStandInHost.ExchangeAnswer(const Body: string; out Status: integer): string;
var
  Challenge, Err: string;
begin
  if FTokenAnswer <> '' then
  begin
    Status := FTokenStatus;
    Exit(FTokenAnswer);
  end;
  if (FCode <> '') and (FormValue(Body, 'code') = FCode) and (FormValue(Body, 'grant_type') = 'authorization_code') and
    (FormValue(Body, 'client_id') = 'opensloper') and (FormValue(Body, 'redirect_uri') = FRedirectUri) and
    PkceChallenge(FormValue(Body, 'code_verifier'), Challenge, Err) and (Challenge = FChallenge) then
  begin
    FCode := '';
    FKey := STAND_IN_KEY;
    Status := 200;
    Exit('{"access_token": "' + FKey + '", "token_type": "Bearer", "expires_in": 3600}');
  end;
  Status := 400;
  Result := '{"error": "invalid_grant", "error_description": "The code has expired"}';
end;

function TStandInHost.Allowed(const Headers: string; out Status: integer; out Refusal: string): boolean;
begin
  Result := False;
  if (FKey = '') or (Pos(LINE_BREAK + 'Authorization: Bearer ' + FKey + LINE_BREAK, Headers) = 0) then
  begin
    Status := 401;
    Refusal := '{"error": "signed_out", "message": "Sign in"}';
  end
  else if FNotOffered then
  begin
    Status := 403;
    Refusal := '{"error": "not_offered", "message": "' + STAND_IN_MESSAGE + '"}';
  end
  else
  begin
    Status := 200;
    Refusal := '';
    Result := True;
  end;
end;

function TStandInHost.StorageAnswer(const Method, Request, Headers, Body: string; out Status: integer): string;
begin
  if not Allowed(Headers, Status, Result) then
    Exit;
  if (Method = 'GET') and (Request = 'session') then
    Exit('{"user": "' + FUser + '"}');
  Status := 404;
  Result := '{}';
end;

function TStandInHost.AssistantAnswer(const Method, Request, Headers, Body: string; out Status: integer): string;
begin
  Status := 404;
  Result := '{}';
end;

function TStandInHost.Answer(const Method, Path, Headers, Body: string; out Status: integer): string;
begin
  Status := 200;
  if (Method = 'GET') and (Path = '/.well-known/opensloper.json') then
  begin
    Result := FDiscovery;
    if Result = '' then
      Result := HOST_DISCOVERY;
    if FDiscoveryStatus <> 0 then
      Status := FDiscoveryStatus;
  end
  else if FMovedTo <> '' then
  begin
    Status := 307;
    Result := '{}';
  end
  else if (Method = 'POST') and (Path = '/token') then
    Result := ExchangeAnswer(Body, Status)
  else if Path.StartsWith(STORAGE_PATH) then
    Result := StorageAnswer(Method, Copy(Path, Length(STORAGE_PATH) + 1, Length(Path)), Headers, Body, Status)
  else if Path.StartsWith(ASSISTANT_PATH) then
    Result := AssistantAnswer(Method, Copy(Path, Length(ASSISTANT_PATH) + 1, Length(Path)), Headers, Body, Status)
  else if (Method = 'POST') and (Path = '/revoke') then
  begin
    if FormValue(Body, 'token') = FKey then
      FKey := '';
    Result := '';
  end
  else
  begin
    Status := 404;
    Result := '{}';
  end;
end;

procedure TStandInHost.Connected(Sender: TObject; Data: TSocketStream);
var
  Buffer: array[0..4095] of byte;
  Received, Headers, Body, Reply, Extra: string;
  Parts: TStringArray;
  Count, HeadersEnd, LengthAt, BodyLength, Status: integer;
begin
  try
    Data.IOTimeout := READ_MS;
    Received := '';
    HeadersEnd := 0;
    BodyLength := 0;
    repeat
      Count := Data.Read(Buffer, SizeOf(Buffer));
      if Count > 0 then
        Received := Received + Copy(PChar(@Buffer[0]), 1, Count);
      if HeadersEnd = 0 then
      begin
        HeadersEnd := Pos(LINE_BREAK + LINE_BREAK, Received);
        LengthAt := Pos('content-length: ', LowerCase(Received));
        if (HeadersEnd > 0) and (LengthAt > 0) then
          BodyLength := StrToIntDef(Copy(Received, LengthAt + 16, Pos(LINE_BREAK, Received, LengthAt) - LengthAt - 16), 0);
      end;
    until (Count <= 0) or (HeadersEnd > 0) and (Length(Received) >= HeadersEnd + 3 + BodyLength);
    FLock.Enter;
    try
      FRequests.Add(Received);
    finally
      FLock.Leave;
    end;
    while FStall and not Terminated do
      Sleep(IDLE_MS);
    if Terminated or (HeadersEnd = 0) then
      Exit;
    Headers := Copy(Received, 1, HeadersEnd + 1);
    Body := Copy(Received, HeadersEnd + 4, Length(Received));
    Parts := Received.Split([' ']);
    Reply := Answer(Parts[0], Parts[1], Headers, Body, Status);
    if FLoseAnswer or ((FLoseAfter > 0) and (RequestCount > FLoseAfter)) then
      Exit;
    Extra := '';
    if FRetryAfter > 0 then
      Extra := 'Retry-After: ' + IntToStr(FRetryAfter) + LINE_BREAK;
    Reply := Format('HTTP/1.1 %d Answer', [Status]) + LINE_BREAK + 'Content-Length: ' + IntToStr(Length(Reply)) + LINE_BREAK +
      'Location: ' + FMovedTo + Parts[1] + LINE_BREAK + Extra + 'Connection: close' + LINE_BREAK + LINE_BREAK + Reply;
    try
      Data.WriteBuffer(Reply[1], Length(Reply));
    except
      on EStreamError do
        // The client hung up part-way, as from an answer too long; the next
        // request is still to be answered
    end;
  finally
    FreeAndNil(Data);
    if Terminated then
      FServer.StopAccepting;
  end;
end;

procedure TStandInHost.Idle(Sender: TObject);
begin
  if Terminated then
    FServer.StopAccepting;
end;

procedure TStandInHost.Execute;
begin
  try
    FServer.StartAccepting;
  except
    // The client hung up, as after Cancel
  end;
end;

end.
