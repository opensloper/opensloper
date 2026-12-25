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

// Signing a desktop app in to a host through the user's browser: OAuth for
// native apps (RFC 8252), an authorization code with PKCE returned to a
// loopback address. The app never sees the user's password. The spec is in
// documents/design/web-version.md (Signing in from the desktop). Run waits
// for the user, so an app calls it on a thread. No LCL dependency.
unit Sloper.Net.SignIn;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Net.Host;

type
  TSignInResult = (
    srSignedIn,
    // Cancel was called
    srCancelled,
    // The user chose Cancel on the host's page
    srDenied,
    // The host does not offer this user cloud storage
    srNotOffered,
    // The browser never came back
    srTimedOut,
    srCannotListen,
    srFailed
    );

  // Opens Url in the browser; False when it could not. Called on Run's thread.
  TOpenBrowserEvent = function(const Url: string): boolean of object;

  TSignIn = class
  private
    FClient: THostClient;
    FHost: THostInfo;
    FMessage: string;
    FWaitMs: integer;
    FOnOpenBrowser: TOpenBrowserEvent;
    function GetTrustedFile: string;
    procedure SetTrustedFile(const AValue: string);
    function Failed(Answer: THostAnswer): TSignInResult;
    function AskUser(const State, Challenge, ComputerName: string; out Code, RedirectUri: string): TSignInResult;
  public
    constructor Create;
    destructor Destroy; override;
    // Signs in to the host at Address, waiting for the user in the browser;
    // Key is the access key. Once for each TSignIn.
    function Run(const Address, ComputerName: string; out Key: string): TSignInResult;
    // From another thread: Run ends soon, with srCancelled
    procedure Cancel;
    // The host found, once Run has found it
    property Host: THostInfo read FHost;
    // Why Run did not sign in, for the user; '' when it did or was cancelled.
    // Never holds a key.
    property Message: string read FMessage;
    // How long the browser has to come back
    property WaitMs: integer read FWaitMs write FWaitMs;
    property TrustedFile: string read GetTrustedFile write SetTrustedFile;
    property OnOpenBrowser: TOpenBrowserEvent read FOnOpenBrowser write FOnOpenBrowser;
  end;

// This computer's name, for the user to know its key by on the host's pages
function ThisComputerName: string;
// The PKCE challenge of a verifier: its SHA-256 in base64url without padding
function PkceChallenge(const Verifier: string; out Challenge, ErrorMessage: string): boolean;

resourcestring
  rsSignInDenied = 'Not signed in: it was not allowed in the browser';
  rsSignInTimedOut = 'Not signed in: there was no answer from the browser';
  rsSignInCannotListen = 'Not signed in: this computer does not let OpenSloper wait for the browser''s answer (%s)';
  rsSignInNoBrowser = 'Not signed in: the browser could not be opened';
  rsSignInNoRandom = 'Not signed in: the system''s random source could not be read';
  rsSignInHostError = 'Not signed in: %s';
  rsSignInPageDone = 'You can close this tab and go back to OpenSloper.';
  rsSignInPageNotDone = 'OpenSloper was not signed in. You can close this tab.';
  rsSignInPageOther = 'This address is only for signing in to OpenSloper.';

implementation

uses
  {$IFDEF UNIX} Unix, {$ENDIF} Sockets, ssockets, base64, Sloper.API.Endpoint, Sloper.Net.Https;

const
  LOOPBACK_ADDRESS = '127.0.0.1';
  CALLBACK_PATH = '/callback';
  DEFAULT_WAIT_MS = 5 * 60 * 1000;
  // How often the wait looks up, to stop; ms
  POLL_MS = 100;
  // How long a connection has to send its request. A browser may open one
  // ahead and send nothing, and the next waits behind it; ms
  REQUEST_WAIT_MS = 1000;
  REQUEST_LINE_LIMIT = 16 * 1024;
  REQUEST_LINES = 200;
  // The longest computer's name the host takes, in characters
  NAME_LIMIT = 100;
  STATUS_OK = '200 OK';
  STATUS_BAD = '400 Bad Request';
  STATUS_MISSING = '404 Not Found';

type
  // Waits on a loopback address for the browser to come back with State.
  // Any other request gets an error and changes nothing, so another page or
  // program cannot end the sign-in.
  TCallbackListener = class
  private
    FServer: TInetServer;
    FClient: THostClient;
    FState: string;
    FUntil: QWord;
    FAnswered: boolean;
    FCode, FError, FDescription: string;
    function GetRedirectUri: string;
    procedure ServerIdle(Sender: TObject);
    procedure ServerConnect(Sender: TObject; Data: TSocketStream);
    function ReadRequest(Lines: TSocketLines; out Target: string): boolean;
    procedure Reply(Lines: TSocketLines; const Status, Text: string);
    procedure Handle(Lines: TSocketLines; const Target: string);
    procedure StopIfOver;
  public
    // Listening from here on; raises when it cannot. Client says when Cancel came.
    constructor Create(AClient: THostClient; const AState: string);
    destructor Destroy; override;
    // True once the answer came; False when cancelled or out of time
    function Wait(TimeoutMs: integer): boolean;
    property RedirectUri: string read GetRedirectUri;
    property Code: string read FCode;
    property Error: string read FError;
    property Description: string read FDescription;
  end;

constructor TCallbackListener.Create(AClient: THostClient; const AState: string);
begin
  inherited Create;
  FClient := AClient;
  FState := AState;
  FServer := TInetServer.Create(LOOPBACK_ADDRESS, 0);
  FServer.Listen;
  FServer.AcceptIdleTimeOut := POLL_MS;
  FServer.OnIdle := @ServerIdle;
  FServer.OnConnect := @ServerConnect;
end;

destructor TCallbackListener.Destroy;
begin
  FreeAndNil(FServer);
  inherited Destroy;
end;

function TCallbackListener.GetRedirectUri: string;
var
  Address: TInetSockAddr;
  AddressLength: TSockLen;
begin
  Address := Default(TInetSockAddr);
  AddressLength := SizeOf(Address);
  if fpGetSockName(FServer.Socket, @Address, @AddressLength) <> 0 then
    raise Exception.Create(SysErrorMessage(SocketError));
  Result := Format('http://%s:%d%s', [LOOPBACK_ADDRESS, NToHs(Address.sin_port), CALLBACK_PATH]);
end;

function TCallbackListener.Wait(TimeoutMs: integer): boolean;
begin
  FUntil := GetTickCount64 + QWord(TimeoutMs);
  FServer.StartAccepting;
  Result := FAnswered;
end;

procedure TCallbackListener.StopIfOver;
begin
  if FAnswered or FClient.Aborted or (GetTickCount64 >= FUntil) then
    FServer.StopAccepting;
end;

procedure TCallbackListener.ServerIdle(Sender: TObject);
begin
  StopIfOver;
end;

procedure TCallbackListener.ServerConnect(Sender: TObject; Data: TSocketStream);
var
  Lines: TSocketLines;
  Target: string;
begin
  Lines := TSocketLines.Create(Data);
  try
    try
      if ReadRequest(Lines, Target) then
        Handle(Lines, Target);
    except
      // The browser went away before the reply; an answer already read counts
      on Exception do ;
    end;
  finally
    FreeAndNil(Lines);
  end;
  StopIfOver;
end;

// The whole request, so closing after the reply does not reset the
// connection; Target is what a GET asks for, '' for another method
function TCallbackListener.ReadRequest(Lines: TSocketLines; out Target: string): boolean;
var
  Line: string;
  Parts: TStringArray;
  Count: integer;
  Deadline: QWord;
begin
  Result := False;
  Target := '';
  Deadline := GetTickCount64 + REQUEST_WAIT_MS;
  Count := 0;
  repeat
    case Lines.ReadLine(POLL_MS, REQUEST_LINE_LIMIT, Line) of
      lrLine:
      begin
        Inc(Count);
        if Line = '' then
          Exit(Count > 1);
        if Count = 1 then
        begin
          Parts := Line.Split([' ']);
          if (Length(Parts) = 3) and (Parts[0] = 'GET') then
            Target := Parts[1];
        end;
      end;
      lrWaiting: ;
      else
        Exit;
    end;
  until (Count >= REQUEST_LINES) or (GetTickCount64 >= Deadline) or FClient.Aborted;
end;

function EscapeHtml(const Text: string): string;
begin
  Result := Text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
end;

procedure TCallbackListener.Reply(Lines: TSocketLines; const Status, Text: string);
const
  LINE_BREAK = #13#10;
var
  Page, Whole: rawbytestring;
begin
  Page := '<!DOCTYPE html><html><head><meta charset="utf-8"><title>OpenSloper</title></head><body><p>' + EscapeHtml(Text) +
    '</p></body></html>';
  Whole := 'HTTP/1.1 ' + Status + LINE_BREAK + 'Content-Type: text/html; charset=utf-8' + LINE_BREAK + 'Content-Length: ' +
    IntToStr(Length(Page)) + LINE_BREAK + 'Cache-Control: no-store' + LINE_BREAK + 'Referrer-Policy: no-referrer' + LINE_BREAK +
    'Content-Security-Policy: default-src ''none''' + LINE_BREAK + 'Connection: close' + LINE_BREAK + LINE_BREAK + Page;
  Lines.Stream.WriteBuffer(Whole[1], Length(Whole));
end;

// A query's value, %XX and + read; '' when it has none of that name
function QueryValue(const Query, Name: string): string;
var
  Part, Raw: string;
  Index, Value: integer;
begin
  Result := '';
  for Part in Query.Split(['&']) do
  begin
    if not Part.StartsWith(Name + '=') then
      Continue;
    Raw := Copy(Part, Length(Name) + 2, Length(Part));
    Index := 1;
    while Index <= Length(Raw) do
    begin
      if (Raw[Index] = '%') and (Index + 2 <= Length(Raw)) and TryStrToInt('$' + Copy(Raw, Index + 1, 2), Value) then
      begin
        Result := Result + Chr(Value);
        Inc(Index, 2);
      end
      else if Raw[Index] = '+' then
        Result := Result + ' '
      else
        Result := Result + Raw[Index];
      Inc(Index);
    end;
    Exit;
  end;
end;

procedure TCallbackListener.Handle(Lines: TSocketLines; const Target: string);
var
  Query, AnswerCode, AnswerError: string;
begin
  if not Target.StartsWith(CALLBACK_PATH + '?') then
  begin
    Reply(Lines, STATUS_MISSING, rsSignInPageOther);
    Exit;
  end;
  Query := Copy(Target, Length(CALLBACK_PATH) + 2, Length(Target));
  AnswerCode := QueryValue(Query, 'code');
  AnswerError := QueryValue(Query, 'error');
  if not SameToken(QueryValue(Query, 'state'), FState) or ((AnswerCode = '') and (AnswerError = '')) then
  begin
    Reply(Lines, STATUS_BAD, rsSignInPageOther);
    Exit;
  end;
  // Before the reply, which the browser may not wait for
  FAnswered := True;
  FError := AnswerError;
  FDescription := HostText(QueryValue(Query, 'error_description'));
  if FError = '' then
  begin
    FCode := AnswerCode;
    Reply(Lines, STATUS_OK, rsSignInPageDone);
  end
  else
    Reply(Lines, STATUS_OK, rsSignInPageNotDone);
end;

function ThisComputerName: string;
begin
  {$IFDEF UNIX}
  Result := GetHostName;
  {$ELSE}
  Result := SysUtils.GetEnvironmentVariable('COMPUTERNAME');
  {$ENDIF}
  // Without its domain, as macOS's NAME.local
  if Pos('.', Result) > 1 then
    SetLength(Result, Pos('.', Result) - 1);
end;

function PkceChallenge(const Verifier: string; out Challenge, ErrorMessage: string): boolean;
var
  Digest: rawbytestring;
begin
  Challenge := '';
  Result := Sha256(Verifier, Digest, ErrorMessage);
  if Result then
    Challenge := string(EncodeStringBase64(Digest)).Replace('+', '-').Replace('/', '_').Replace('=', '');
end;

constructor TSignIn.Create;
begin
  inherited Create;
  FClient := THostClient.Create;
  FWaitMs := DEFAULT_WAIT_MS;
end;

destructor TSignIn.Destroy;
begin
  FreeAndNil(FClient);
  inherited Destroy;
end;

function TSignIn.GetTrustedFile: string;
begin
  Result := FClient.TrustedFile;
end;

procedure TSignIn.SetTrustedFile(const AValue: string);
begin
  FClient.TrustedFile := AValue;
end;

procedure TSignIn.Cancel;
begin
  FClient.Abort;
end;

function TSignIn.Failed(Answer: THostAnswer): TSignInResult;
begin
  case Answer of
    haAborted: Result := srCancelled;
    haNotOffered: Result := srNotOffered;
    else
      Result := srFailed;
  end;
end;

// Opens the host's page and waits for its answer; srSignedIn with the code
function TSignIn.AskUser(const State, Challenge, ComputerName: string; out Code, RedirectUri: string): TSignInResult;
var
  Listener: TCallbackListener;
  Url: string;
begin
  Code := '';
  RedirectUri := '';
  Listener := nil;
  try
    try
      Listener := TCallbackListener.Create(FClient, State);
      RedirectUri := Listener.RedirectUri;
    except
      on Failure: Exception do
      begin
        FMessage := Format(rsSignInCannotListen, [Failure.Message]);
        Exit(srCannotListen);
      end;
    end;
    Url := FHost.AuthorizeUrl + '?response_type=code&client_id=' + HOST_CLIENT_ID + '&redirect_uri=' +
      EncodeParameter(RedirectUri) + '&state=' + State + '&code_challenge=' + Challenge + '&code_challenge_method=S256';
    if ComputerName <> '' then
      Url := Url + '&device_name=' + EncodeParameter(string(Copy(UTF8Decode(ComputerName), 1, NAME_LIMIT)));
    if not Assigned(FOnOpenBrowser) or not FOnOpenBrowser(Url) then
    begin
      FMessage := rsSignInNoBrowser;
      Exit(srFailed);
    end;
    try
      if not Listener.Wait(FWaitMs) then
      begin
        if FClient.Aborted then
          Exit(srCancelled);
        FMessage := rsSignInTimedOut;
        Exit(srTimedOut);
      end;
    except
      on Failure: Exception do
      begin
        FMessage := Format(rsSignInCannotListen, [Failure.Message]);
        Exit(srCannotListen);
      end;
    end;
    Code := Listener.Code;
    case Listener.Error of
      '': Result := srSignedIn;
      'access_denied':
      begin
        FMessage := rsSignInDenied;
        Result := srDenied;
      end;
      'not_offered':
      begin
        FMessage := Listener.Description;
        if FMessage = '' then
          FMessage := Format(rsHostNotOffered, [FHost.StorageName]);
        Result := srNotOffered;
      end;
      else
      begin
        FMessage := Listener.Description;
        if FMessage = '' then
          FMessage := HostText(Listener.Error);
        FMessage := Format(rsSignInHostError, [FMessage]);
        Result := srFailed;
      end;
    end;
  finally
    FreeAndNil(Listener);
  end;
end;

function TSignIn.Run(const Address, ComputerName: string; out Key: string): TSignInResult;
var
  State, Verifier, Challenge, Code, RedirectUri, Err: string;
  Answer: THostAnswer;
begin
  Key := '';
  FMessage := '';
  Answer := FClient.Find(Address, FHost, FMessage);
  if Answer <> haDone then
    Exit(Failed(Answer));
  // 64 hex digits each, which both state and a PKCE verifier may be
  if not NewAutomationToken(State, Err) or not NewAutomationToken(Verifier, Err) then
  begin
    FMessage := rsSignInNoRandom;
    Exit(srFailed);
  end;
  if not PkceChallenge(Verifier, Challenge, FMessage) then
    Exit(srFailed);
  Result := AskUser(State, Challenge, ComputerName, Code, RedirectUri);
  if Result <> srSignedIn then
    Exit;
  Answer := FClient.Exchange(FHost, Code, Verifier, RedirectUri, Key, FMessage);
  if Answer <> haDone then
    Exit(Failed(Answer));
  // Cancelled as the key came: the user expects no key left on the host
  if FClient.Aborted then
  begin
    FClient.Reset;
    FClient.Revoke(FHost, Key, Err);
    Key := '';
    Exit(srCancelled);
  end;
end;

end.
