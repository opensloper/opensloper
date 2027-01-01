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

// Signing a desktop app in to a host: the addresses taken, the browser's way
// back, the key, and signing out, against a host standing in for a real one.
unit Sloper.Tests.SignIn;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Net.Host, Sloper.Net.SignIn, Sloper.Net.Account, Sloper.Tests.TestCase, Sloper.Tests.StandInHost;

type
  TTestHostAddresses = class(TOSTestCase)
  published
    procedure TestTypedAddresses;
    procedure TestAddressesRefused;
    procedure TestHostUrlsStayOnTheHost;
    procedure TestHostTextIsOneShortLine;
    procedure TestPkceChallenge;
  end;

  // Asks for each address in turn, as a browser on its way back would
  TTestBrowser = class(TThread)
  private
    FUrls: TStringList;
    FStatuses: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const Urls: array of string);
    destructor Destroy; override;
    // The statuses answered, as '400 200'; waits for them
    function Statuses: string;
  end;

  // What the user does on the host's page
  TPageChoice = (pcAllow, pcCancel, pcNotOffered, pcServerError, pcStrangersFirst, pcNothing, pcNoBrowser, pcCancelInApp);

  TTestSignIn = class(TOSTestCase)
  private
    FHost: TStandInHost;
    FSignIn: TSignIn;
    FBrowser: TTestBrowser;
    FChoice: TPageChoice;
    FAuthorizeUrl: string;
    function OpenBrowser(const Url: string): boolean;
    function Run(Choice: TPageChoice; out Key: string): TSignInResult;
    procedure CheckResult(Expected, Actual: TSignInResult);
    // Signed in, with its key
    function SignedIn: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSignIn;
    procedure TestAuthorizeAddress;
    procedure TestCancelOnThePage;
    procedure TestNotOfferedOnThePage;
    procedure TestErrorOnThePage;
    procedure TestOtherRequestsChangeNothing;
    procedure TestNoAnswerFromTheBrowser;
    procedure TestNoBrowser;
    procedure TestCancelInTheApp;
    procedure TestCancelWhileTheHostStalls;
    procedure TestCodeRefused;
    procedure TestNotOfferedInTheExchange;
    procedure TestBadTokenAnswersRefused;
    procedure TestHostsNotOffering;
    procedure TestHostNotReached;
    procedure TestSession;
    procedure TestRevokedKey;
    procedure TestSessionNotOffered;
    procedure TestSignOut;
    procedure TestSignOutOffline;
    procedure TestRedirectGetsNoKey;
    procedure TestUntrustedCertificateRefused;
  end;

  // The code the host's page shows, for when the browser cannot come back
  TTestTypedCode = class(TOSTestCase)
  private
    FHost: TStandInHost;
    FSignIn: TSignIn;
    FShown, FAuthorizeUrl, FProblems: string;
    FAsked, FOpened, FWrongFirst: integer;
    FCancel: boolean;
    function OpenBrowser(const Url: string): boolean;
    function AskCode(const Problem: string; out Code: string): boolean;
    procedure Start(ASignIn: TSignIn);
    procedure CheckRun(Expected: TSignInResult; const ExpectedKey, ExpectedMessage: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAskedForWhileWaiting;
    procedure TestComputerThatCannotListen;
    procedure TestHostWithoutCodes;
    procedure TestWrongCodeAskedAgain;
    procedure TestTooManyWrongCodes;
    procedure TestCancelled;
  end;

  // The key kept on the computer, and what the user is told
  TTestAccount = class(TOSTestCase)
  private
    FHost: TStandInHost;
    FSignIn: TSignIn;
    FClient: THostClient;
    FBrowser: TTestBrowser;
    FFolder, FAddress: string;
    FDone: integer;
    FStatus: TAccountStatus;
    function OpenBrowser(const Url: string): boolean;
    procedure TaskDone(Action: TAccountAction; const Account: TAccountStatus);
    procedure RunTask(Action: TAccountAction);
    procedure CheckStatus(const Msg: string; SignedIn: boolean; const Text: string; const Account: TAccountStatus);
    function KeptKey: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSignInKeepsTheKey;
    procedure TestNobodySignedIn;
    procedure TestSignOutRevokes;
    procedure TestSignOutWithTheHostAway;
    procedure TestSignOutWithAnUnreadableKey;
    procedure TestRevokedKeyIsRemoved;
    procedure TestHostAwayKeepsTheKey;
    procedure TestNotOfferedKeepsTheKey;
    procedure TestHostWithoutStorageKeepsTheKey;
    procedure TestKeyThatCannotBeKeptIsRevoked;
    procedure TestTasks;
    procedure TestForgottenTaskSaysNothing;
    procedure TestForgottenOnceSignedIn;
  end;

implementation

uses
  Sloper.Core.HostText, fphttpclient, Sloper.Core.JSON, Sloper.Net.KeyStore, Sloper.Tests.TlsServer;

const
  // Enough for the stand-in host, and short to wait out in a test; ms
  SHORT_WAIT_MS = 300;
  CANCEL_AFTER_MS = 200;
  // Well under the client's own timeouts
  SOON_MS = 5000;

type
  // Cancels the sign-in from another thread, as a button would
  TCancelThread = class(TThread)
  private
    FSignIn: TSignIn;
  protected
    procedure Execute; override;
  public
    constructor Create(ASignIn: TSignIn);
  end;

constructor TCancelThread.Create(ASignIn: TSignIn);
begin
  FSignIn := ASignIn;
  inherited Create(False);
end;

procedure TCancelThread.Execute;
begin
  Sleep(CANCEL_AFTER_MS);
  FSignIn.Cancel;
end;

{ TTestHostAddresses }

procedure TTestHostAddresses.TestTypedAddresses;

  procedure Check(const Typed, Expected: string);
  var
    Origin, Err: string;
  begin
    AssertTrue(Typed, HostOrigin(Typed, Origin, Err));
    AssertEquals(Typed, Expected, Origin);
  end;

begin
  Check('example.com', 'https://example.com');
  Check('  HTTPS://Example.COM/ ', 'https://example.com');
  Check('https://example.com:443', 'https://example.com');
  Check('example.com:8443', 'https://example.com:8443');
  Check('http://127.0.0.1:8000', 'http://127.0.0.1:8000');
end;

procedure TTestHostAddresses.TestAddressesRefused;
const
  REFUSED: array[0..15] of string = ('', ' ', 'http://example.com', 'http://localhost:80', 'http://127.0.0.1.example.com',
    'ftp://example.com', 'https://user@example.com', 'https://example.com@other.example', 'example.com/files',
    'https://example.com?next=x', 'https://example.com#top', 'https://exa mple.com', 'https://example.com:0',
    'https://example.com:70000', 'https://example.com:', 'https://example.com\.other.example');
var
  Address, Origin, Err: string;
begin
  for Address in REFUSED do
  begin
    AssertFalse(Address, HostOrigin(Address, Origin, Err));
    AssertEquals(Address, '', Origin);
    AssertTrue(Address, Err <> '');
  end;
end;

procedure TTestHostAddresses.TestHostUrlsStayOnTheHost;
const
  HERE = 'https://example.com';
  ELSEWHERE: array[0..9] of string = ('', '//other.example/token', 'https://other.example/token', 'http://example.com/token',
    'https://example.com:8443/token', 'https://example.com.other.example/token', 'https://example.com@other.example/token',
    '/token?a=b', '/token#a', '/to'#13#10'ken');
var
  Address, Url: string;
begin
  AssertTrue('Path', HostUrl(HERE, '/token', Url));
  AssertEquals('Path', 'https://example.com/token', Url);
  AssertTrue('Relative', HostUrl(HERE, 'token', Url));
  AssertEquals('Relative', 'https://example.com/token', Url);
  AssertTrue('Whole', HostUrl(HERE, 'https://Example.com:443/a/Token', Url));
  AssertEquals('Whole', 'https://example.com/a/Token', Url);
  for Address in ELSEWHERE do
    AssertFalse(Address, HostUrl(HERE, Address, Url));
end;

procedure TTestHostAddresses.TestHostTextIsOneShortLine;
var
  Long: string;
begin
  AssertEquals('Line breaks', 'one  two', HostText(' one'#13#10'two'#7));
  // An é of two bytes across the limit of 500 bytes goes whole
  Long := StringOfChar('a', 499) + 'é' + 'more';
  AssertEquals('Cut', StringOfChar('a', 499) + '…', HostText(Long));
end;

// The example in RFC 7636, appendix B
procedure TTestHostAddresses.TestPkceChallenge;
var
  Challenge, Err: string;
begin
  AssertTrue(Err, PkceChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk', Challenge, Err));
  AssertEquals('E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM', Challenge);
end;

{ TTestBrowser }

constructor TTestBrowser.Create(const Urls: array of string);
var
  Url: string;
begin
  FUrls := TStringList.Create;
  for Url in Urls do
    FUrls.Add(Url);
  inherited Create(False);
end;

destructor TTestBrowser.Destroy;
begin
  WaitFor;
  FreeAndNil(FUrls);
  inherited Destroy;
end;

procedure TTestBrowser.Execute;
var
  Url: string;
  Client: TFPHTTPClient;
  Answer: TStringStream;
begin
  for Url in FUrls do
  begin
    Client := TFPHTTPClient.Create(nil);
    Answer := TStringStream.Create('');
    try
      try
        Client.HTTPMethod('GET', Url, Answer, []);
        FStatuses := Trim(FStatuses + ' ' + IntToStr(Client.ResponseStatusCode));
      except
        on Failure: Exception do
          FStatuses := Trim(FStatuses + ' ' + Failure.Message);
      end;
    finally
      FreeAndNil(Answer);
      FreeAndNil(Client);
    end;
  end;
end;

function TTestBrowser.Statuses: string;
begin
  WaitFor;
  Result := FStatuses;
end;

{ TTestSignIn }

procedure TTestSignIn.SetUp;
begin
  inherited SetUp;
  FHost := TStandInHost.Create;
  FSignIn := TSignIn.Create;
  FSignIn.OnOpenBrowser := @OpenBrowser;
  FAuthorizeUrl := '';
end;

procedure TTestSignIn.TearDown;
begin
  FreeAndNil(FBrowser);
  FreeAndNil(FSignIn);
  FreeAndNil(FHost);
  inherited TearDown;
end;

function TTestSignIn.OpenBrowser(const Url: string): boolean;
var
  Back, State: string;
begin
  FAuthorizeUrl := Url;
  Back := FormValue(Url, 'redirect_uri');
  State := '&state=' + FormValue(Url, 'state');
  Result := True;
  case FChoice of
    pcAllow: FBrowser := TTestBrowser.Create([Back + '?code=' + EncodeParameter(FHost.Allow(Url)) + State]);
    pcCancel: FBrowser := TTestBrowser.Create([Back + '?error=access_denied' + State]);
    pcNotOffered: FBrowser := TTestBrowser.Create([Back + '?error=not_offered&error_description=Only+for%20members' + State]);
    pcServerError: FBrowser := TTestBrowser.Create([Back + '?error=server_error' + State]);
    pcStrangersFirst: FBrowser := TTestBrowser.Create([Back.Replace('/callback', '/favicon.ico'), Back,
        Back + '?code=theirs&state=wrong', Back + '?error=access_denied', Back + '?x=1' + State,
        Back + '?code=' + EncodeParameter(FHost.Allow(Url)) + State]);
    pcNoBrowser: Result := False;
    pcCancelInApp: FSignIn.Cancel;
    pcNothing: ;
  end;
end;

function TTestSignIn.Run(Choice: TPageChoice; out Key: string): TSignInResult;
begin
  FChoice := Choice;
  Result := FSignIn.Run(FHost.Address, 'Ada''s & sewing room', Key);
end;

procedure TTestSignIn.CheckResult(Expected, Actual: TSignInResult);
var
  ExpectedName, ActualName: string;
begin
  WriteStr(ExpectedName, Expected);
  WriteStr(ActualName, Actual);
  AssertEquals(FSignIn.Message, ExpectedName, ActualName);
end;

function TTestSignIn.SignedIn: string;
begin
  CheckResult(srSignedIn, Run(pcAllow, Result));
end;

procedure TTestSignIn.TestSignIn;
var
  Key: string;
begin
  Key := SignedIn;
  AssertEquals('Key', STAND_IN_KEY, Key);
  AssertEquals('No message', '', FSignIn.Message);
  AssertEquals('Storage', 'Stand-in Files', FSignIn.Host.StorageName);
  AssertEquals('API', FHost.Address + '/storage/', FSignIn.Host.ApiUrl);
  AssertEquals('The browser was answered', '200', FBrowser.Statuses);
  AssertEquals('Finding the host and the exchange only', 2, FHost.RequestCount);
end;

procedure TTestSignIn.TestAuthorizeAddress;
var
  First, Challenge: string;
  Second: TSignIn;
begin
  SignedIn;
  First := FAuthorizeUrl;
  AssertTrue('Page', First.StartsWith(FHost.Address + '/authorize?response_type=code&client_id=opensloper&'));
  AssertTrue('Redirect', FormValue(First, 'redirect_uri').StartsWith('http://127.0.0.1:'));
  AssertTrue('Redirect path', FormValue(First, 'redirect_uri').EndsWith('/callback'));
  AssertEquals('Method', 'S256', FormValue(First, 'code_challenge_method'));
  AssertEquals('Computer', 'Ada''s & sewing room', FormValue(First, 'device_name'));
  AssertEquals('No quote for a shell to read', 0, Pos('''', First));
  Challenge := FormValue(First, 'code_challenge');
  AssertEquals('A SHA-256 in base64url', 43, Length(Challenge));
  // New for each sign-in
  FreeAndNil(FBrowser);
  Second := FSignIn;
  FSignIn := TSignIn.Create;
  FreeAndNil(Second);
  FSignIn.OnOpenBrowser := @OpenBrowser;
  SignedIn;
  AssertTrue('State', FormValue(First, 'state') <> FormValue(FAuthorizeUrl, 'state'));
  AssertTrue('Challenge', Challenge <> FormValue(FAuthorizeUrl, 'code_challenge'));
end;

procedure TTestSignIn.TestCancelOnThePage;
var
  Key: string;
begin
  CheckResult(srDenied, Run(pcCancel, Key));
  AssertEquals('Key', '', Key);
  AssertEquals('Message', rsSignInDenied, FSignIn.Message);
  AssertEquals('Nothing exchanged', 1, FHost.RequestCount);
end;

procedure TTestSignIn.TestNotOfferedOnThePage;
var
  Key: string;
begin
  CheckResult(srNotOffered, Run(pcNotOffered, Key));
  AssertEquals('The host''s own message', 'Only for members', FSignIn.Message);
end;

procedure TTestSignIn.TestErrorOnThePage;
var
  Key: string;
begin
  CheckResult(srFailed, Run(pcServerError, Key));
  AssertEquals('Message', Format(rsSignInHostError, ['server_error']), FSignIn.Message);
end;

procedure TTestSignIn.TestOtherRequestsChangeNothing;
var
  Key: string;
begin
  CheckResult(srSignedIn, Run(pcStrangersFirst, Key));
  AssertEquals('Key', STAND_IN_KEY, Key);
  AssertEquals('Answers', '404 404 400 400 400 200', FBrowser.Statuses);
end;

procedure TTestSignIn.TestNoAnswerFromTheBrowser;
var
  Key: string;
begin
  FSignIn.WaitMs := SHORT_WAIT_MS;
  CheckResult(srTimedOut, Run(pcNothing, Key));
  AssertEquals('Message', rsSignInTimedOut, FSignIn.Message);
end;

procedure TTestSignIn.TestNoBrowser;
var
  Key: string;
begin
  CheckResult(srFailed, Run(pcNoBrowser, Key));
  AssertEquals('Message', rsSignInNoBrowser, FSignIn.Message);
end;

procedure TTestSignIn.TestCancelInTheApp;
var
  Key: string;
  Started: QWord;
begin
  Started := GetTickCount64;
  CheckResult(srCancelled, Run(pcCancelInApp, Key));
  AssertTrue('At once', GetTickCount64 - Started < SOON_MS);
  AssertEquals('No message', '', FSignIn.Message);
end;

procedure TTestSignIn.TestCancelWhileTheHostStalls;
var
  Key: string;
  Started: QWord;
  Canceller: TCancelThread;
begin
  FHost.Stall := True;
  Started := GetTickCount64;
  Canceller := TCancelThread.Create(FSignIn);
  try
    CheckResult(srCancelled, Run(pcAllow, Key));
  finally
    Canceller.WaitFor;
    FreeAndNil(Canceller);
  end;
  AssertTrue('At once', GetTickCount64 - Started < SOON_MS);
end;

procedure TTestSignIn.TestCodeRefused;
var
  Key: string;
begin
  FHost.TokenStatus := 400;
  FHost.TokenAnswer := '{"error": "invalid_grant", "error_description": "The code has expired"}';
  CheckResult(srFailed, Run(pcAllow, Key));
  AssertEquals('Key', '', Key);
  AssertTrue('Why', FSignIn.Message.EndsWith('The code has expired'));
end;

procedure TTestSignIn.TestNotOfferedInTheExchange;
var
  Key: string;
begin
  FHost.TokenStatus := 403;
  FHost.TokenAnswer := '{"error": "not_offered", "error_description": "' + STAND_IN_MESSAGE + '"}';
  CheckResult(srNotOffered, Run(pcAllow, Key));
  AssertEquals('The host''s own message', STAND_IN_MESSAGE, FSignIn.Message);
end;

procedure TTestSignIn.TestBadTokenAnswersRefused;
const
  ANSWERS: array[0..5] of string = ('not JSON', '{}', '{"access_token": "", "token_type": "Bearer"}',
    '{"access_token": "secret-key", "token_type": "mac"}', '{"access_token": "secret-key"}',
    '{"access_token": "secret-key\r\nX-Other: 1", "token_type": "Bearer"}');
var
  Client: THostClient;
  Info: THostInfo;
  Answer, Key, Err: string;
begin
  Client := THostClient.Create;
  try
    AssertTrue('Found', Client.Find(FHost.Address, Info, Err) = haDone);
    FHost.TokenStatus := 200;
    for Answer in ANSWERS do
    begin
      FHost.TokenAnswer := Answer;
      AssertTrue(Answer, Client.Exchange(Info, 'code', 'verifier', 'http://127.0.0.1:1/callback', Key, Err) = haRefused);
      AssertEquals(Answer, '', Key);
      AssertEquals('The key is not in the message', 0, Pos('secret-key', Err));
    end;
    FHost.TokenAnswer := StringOfChar(' ', 300 * 1024);
    AssertTrue('Too long', Client.Exchange(Info, 'code', 'verifier', 'http://127.0.0.1:1/callback', Key, Err) = haRefused);
    AssertTrue('Said so', Err.EndsWith('could not be read'));
  finally
    FreeAndNil(Client);
  end;
end;

procedure TTestSignIn.TestHostsNotOffering;
const
  ANSWERS: array[0..5] of string = ('not JSON', '{}', '[]',
    // No revoke
    '{"name": "Files", "api": "/api/", "authorize": "/a", "token": "/t"}',
    // The exchange on another host
    '{"name": "Files", "api": "/api/", "authorize": "/a", "token": "https://other.example/t", "revoke": "/r"}',
    // The API's address without its last /
    '{"name": "Files", "api": "/api", "authorize": "/a", "token": "/t", "revoke": "/r"}');
var
  Answer, Key: string;
begin
  for Answer in ANSWERS do
  begin
    FHost.Discovery := Answer;
    CheckResult(srFailed, Run(pcAllow, Key));
    AssertTrue(Answer, Pos('does not offer cloud storage', FSignIn.Message) > 0);
    AssertEquals('The browser was not opened', '', FAuthorizeUrl);
  end;
end;

procedure TTestSignIn.TestHostNotReached;
var
  Key, Address: string;
begin
  Address := FHost.Address;
  FreeAndNil(FHost);
  FChoice := pcAllow;
  CheckResult(srFailed, FSignIn.Run(Address, '', Key));
  AssertTrue('Said so', Pos('could not be reached', FSignIn.Message) > 0);
end;

procedure TTestSignIn.TestSession;
var
  Client: THostClient;
  Key, User, Err: string;
begin
  Key := SignedIn;
  Client := THostClient.Create;
  try
    AssertTrue(Err, Client.Session(FSignIn.Host, Key, User, Err) = haDone);
    AssertEquals('User', 'ada', User);
    AssertEquals('No cookies', 0, Pos('cookie:', LowerCase(FHost.Requests)));
  finally
    FreeAndNil(Client);
  end;
end;

procedure TTestSignIn.TestRevokedKey;
var
  Client: THostClient;
  Key, User, Err: string;
begin
  Key := SignedIn;
  // On the host's own pages
  FHost.Key := '';
  Client := THostClient.Create;
  try
    AssertTrue('Signed out', Client.Session(FSignIn.Host, Key, User, Err) = haSignedOut);
    AssertEquals('User', '', User);
    AssertTrue('Said so', Err <> '');
    AssertEquals('The key is not in the message', 0, Pos(Key, Err));
  finally
    FreeAndNil(Client);
  end;
end;

procedure TTestSignIn.TestSessionNotOffered;
var
  Client: THostClient;
  Key, User, Err: string;
begin
  Key := SignedIn;
  FHost.NotOffered := True;
  Client := THostClient.Create;
  try
    AssertTrue('Told from signed out', Client.Session(FSignIn.Host, Key, User, Err) = haNotOffered);
    AssertEquals('The host''s own message', STAND_IN_MESSAGE, Err);
  finally
    FreeAndNil(Client);
  end;
end;

procedure TTestSignIn.TestSignOut;
var
  Client: THostClient;
  Key, Err: string;
begin
  Key := SignedIn;
  Client := THostClient.Create;
  try
    AssertTrue(Err, Client.Revoke(FSignIn.Host, Key, Err) = haDone);
    AssertEquals('Gone from the host', '', FHost.Key);
    AssertTrue('Twice is no error', Client.Revoke(FSignIn.Host, Key, Err) = haDone);
  finally
    FreeAndNil(Client);
  end;
end;

procedure TTestSignIn.TestSignOutOffline;
var
  Client: THostClient;
  Key, Err: string;
begin
  Key := SignedIn;
  FreeAndNil(FHost);
  Client := THostClient.Create;
  try
    AssertTrue('Not reached', Client.Revoke(FSignIn.Host, Key, Err) = haNotReached);
    AssertEquals('The key is not in the message', 0, Pos(Key, Err));
  finally
    FreeAndNil(Client);
  end;
end;

procedure TTestSignIn.TestRedirectGetsNoKey;
var
  Other: TStandInHost;
  Client: THostClient;
  Key, User, Err: string;
begin
  Key := SignedIn;
  Other := TStandInHost.Create;
  Client := THostClient.Create;
  try
    FHost.MovedTo := Other.Address;
    AssertTrue('Session', Client.Session(FSignIn.Host, Key, User, Err) = haRefused);
    AssertTrue('Exchange', Client.Exchange(FSignIn.Host, 'code', 'verifier', 'http://127.0.0.1:1/callback', User, Err) = haRefused);
    AssertTrue('Revoke', Client.Revoke(FSignIn.Host, Key, Err) = haRefused);
    AssertEquals('The other host was never asked', 0, Other.RequestCount);
  finally
    FreeAndNil(Client);
    FreeAndNil(Other);
  end;
end;

procedure TTestSignIn.TestUntrustedCertificateRefused;
var
  Server: TTlsTestServer;
  Client: THostClient;
  Info: THostInfo;
  Err: string;
begin
  Server := TTlsTestServer.Create(TlsTestFile('localhost.pem'));
  Client := THostClient.Create;
  try
    AssertTrue('Refused', Client.Find(Format('https://localhost:%d', [Server.Port]), Info, Err) = haNotReached);
    AssertEquals('Nothing was asked', '', Server.LastRequest);
  finally
    FreeAndNil(Client);
    FreeAndNil(Server);
  end;
end;

{ TTestTypedCode }

type
  TDeafSignIn = class(TSignIn)
  protected
    procedure BeforeListen; override;
  end;

procedure TDeafSignIn.BeforeListen;
begin
  raise Exception.Create('Permission denied');
end;

procedure TTestTypedCode.SetUp;
begin
  inherited SetUp;
  FHost := TStandInHost.Create;
  Start(TSignIn.Create);
  FShown := '';
  FProblems := '';
  FAsked := 0;
  FOpened := 0;
  FWrongFirst := 0;
  FCancel := False;
end;

procedure TTestTypedCode.TearDown;
begin
  FreeAndNil(FSignIn);
  FreeAndNil(FHost);
  inherited TearDown;
end;

procedure TTestTypedCode.Start(ASignIn: TSignIn);
begin
  FreeAndNil(FSignIn);
  FSignIn := ASignIn;
  FSignIn.OnOpenBrowser := @OpenBrowser;
  FSignIn.OnAskCode := @AskCode;
end;

// The browser never comes back; the user then asks for a code
function TTestTypedCode.OpenBrowser(const Url: string): boolean;
begin
  Inc(FOpened);
  FAuthorizeUrl := Url;
  FShown := FHost.Allow(Url);
  FSignIn.UseTypedCode;
  Result := True;
end;

function TTestTypedCode.AskCode(const Problem: string; out Code: string): boolean;
begin
  Inc(FAsked);
  FProblems := FProblems + Problem;
  if FAsked <= FWrongFirst then
    Code := 'BBBB-BBBB'
  else
    // As a user may type it
    Code := ' ' + LowerCase(FShown);
  Result := not FCancel or (FAsked <= FWrongFirst);
end;

procedure TTestTypedCode.CheckRun(Expected: TSignInResult; const ExpectedKey, ExpectedMessage: string);
var
  Key, ExpectedName, ActualName: string;
begin
  FSignIn.WaitMs := SOON_MS;
  WriteStr(ExpectedName, Expected);
  WriteStr(ActualName, FSignIn.Run(FHost.Address, 'Sewing room', Key));
  AssertEquals(FSignIn.Message, ExpectedName, ActualName);
  AssertEquals('Key', ExpectedKey, Key);
  AssertEquals('Message', ExpectedMessage, FSignIn.Message);
end;

procedure TTestTypedCode.TestAskedForWhileWaiting;
begin
  CheckRun(srSignedIn, STAND_IN_KEY, '');
  AssertEquals('The page again, for its code', 2, FOpened);
  AssertEquals('Nowhere to go back to', 'urn:ietf:wg:oauth:2.0:oob', FormValue(FAuthorizeUrl, 'redirect_uri'));
  AssertEquals('Asked once', 1, FAsked);
end;

procedure TTestTypedCode.TestComputerThatCannotListen;
begin
  Start(TDeafSignIn.Create);
  CheckRun(srSignedIn, STAND_IN_KEY, '');
  AssertEquals('Only the page with the code', 1, FOpened);
end;

procedure TTestTypedCode.TestHostWithoutCodes;
begin
  FHost.Discovery := '{"name": "Old Files", "api": "/storage/", "authorize": "/authorize", "token": "/token", "revoke": "/revoke"}';
  Start(TDeafSignIn.Create);
  CheckRun(srCannotListen, '', Format(rsSignInCannotListen, ['Permission denied']));
  // Wanting a code does not end the wait
  Start(TSignIn.Create);
  FSignIn.WaitMs := SHORT_WAIT_MS;
  AssertTrue('Out of time', FSignIn.Run(FHost.Address, '', FShown) = srTimedOut);
  AssertEquals('Message', rsSignInTimedOut, FSignIn.Message);
  AssertEquals('Never asked', 0, FAsked);
end;

procedure TTestTypedCode.TestWrongCodeAskedAgain;
begin
  FWrongFirst := 2;
  CheckRun(srSignedIn, STAND_IN_KEY, '');
  AssertEquals('Asked', 3, FAsked);
  AssertEquals('Said why', rsSignInWrongCode + rsSignInWrongCode, FProblems);
end;

procedure TTestTypedCode.TestTooManyWrongCodes;
begin
  FWrongFirst := MaxInt;
  CheckRun(srFailed, '', rsSignInWrongCodes);
  AssertEquals('Asked', 5, FAsked);
end;

procedure TTestTypedCode.TestCancelled;
begin
  FCancel := True;
  CheckRun(srCancelled, '', '');
  AssertEquals('Nothing exchanged', 1, FHost.RequestCount);
  // After a wrong one, whose message is not left behind
  Start(TSignIn.Create);
  FAsked := 0;
  FWrongFirst := 1;
  CheckRun(srCancelled, '', '');
end;

{ TTestAccount }

type
  // Counts those that ended, as a task frees itself
  TCountedTask = class(TAccountTask)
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

procedure TTestAccount.SetUp;
begin
  inherited SetUp;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-account-test-' + IntToStr(GetProcessID)]);
  ForceDirectories(FFolder);
  UseHostKeyFolder(FFolder);
  FHost := TStandInHost.Create;
  FAddress := FHost.Address;
  FClient := THostClient.Create;
  FSignIn := TSignIn.Create;
  FSignIn.OnOpenBrowser := @OpenBrowser;
  FDone := 0;
end;

procedure TTestAccount.TearDown;
begin
  FreeAndNil(FBrowser);
  FreeAndNil(FSignIn);
  FreeAndNil(FClient);
  FreeAndNil(FHost);
  UseHostKeyFolder(FFolder);
  DeleteFile(HostKeyFile);
  UseHostKeyFolder('');
  DeleteFile(ConcatPaths([FFolder, 'taken']));
  RemoveDir(FFolder);
  inherited TearDown;
end;

// The user chooses Allow
function TTestAccount.OpenBrowser(const Url: string): boolean;
begin
  FreeAndNil(FBrowser);
  FBrowser := TTestBrowser.Create([FormValue(Url, 'redirect_uri') + '?code=' + EncodeParameter(FHost.Allow(Url)) + '&state=' +
    FormValue(Url, 'state')]);
  Result := True;
end;

procedure TTestAccount.TaskDone(Action: TAccountAction; const Account: TAccountStatus);
begin
  Inc(FDone);
  FStatus := Account;
end;

// Through a task, answering its calls to the main thread as an app's loop does
procedure TTestAccount.RunTask(Action: TAccountAction);
var
  Started: QWord;
begin
  FDone := 0;
  TAccountTask.Create(Action, FAddress, @TaskDone, @OpenBrowser);
  Started := GetTickCount64;
  while (FDone = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(TLS_TEST_IDLE_MS);
  AssertEquals('Done once', 1, FDone);
end;

procedure TTestAccount.CheckStatus(const Msg: string; SignedIn: boolean; const Text: string; const Account: TAccountStatus);
begin
  AssertEquals(Msg, Text, Account.Text);
  AssertEquals(Msg, SignedIn, Account.SignedIn);
  AssertEquals(Msg + ': no key in the text', 0, Pos(STAND_IN_KEY, Account.Text));
end;

function TTestAccount.KeptKey: string;
var
  Err: string;
begin
  AssertTrue(Err, ReadHostKey(FAddress, Result, Err));
end;

procedure TTestAccount.TestSignInKeepsTheKey;
begin
  CheckStatus('Signed in', True, Format(rsAccountSignedIn, ['Stand-in Files', 'ada']), SignInAccount(FSignIn, FClient, FAddress));
  AssertEquals('Kept', STAND_IN_KEY, KeptKey);
  // As another app finds it
  CheckStatus('Checked', True, Format(rsAccountSignedIn, ['Stand-in Files', 'ada']), CheckAccount(FClient, FAddress + '/'));
end;

procedure TTestAccount.TestNobodySignedIn;
begin
  CheckStatus('No key', False, rsAccountSignedOut, CheckAccount(FClient, FAddress));
  CheckStatus('No host', False, rsAccountSignedOut, CheckAccount(FClient, ''));
  AssertEquals('The host is not asked for nothing', 0, FHost.RequestCount);
end;

procedure TTestAccount.TestSignOutRevokes;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  CheckStatus('Signed out', False, rsAccountSignedOut, SignOutAccount(FClient, FAddress));
  AssertEquals('Gone from the host', '', FHost.Key);
  AssertEquals('Gone from the computer', '', KeptKey);
end;

procedure TTestAccount.TestSignOutWithTheHostAway;
var
  Account: TAccountStatus;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  FreeAndNil(FHost);
  Account := SignOutAccount(FClient, FAddress);
  AssertFalse('Signed out', Account.SignedIn);
  AssertTrue('Said so: ' + Account.Text, Pos('the host was not told', Account.Text) > 0);
  AssertEquals('Gone from the computer', '', KeptKey);
end;

// The host cannot be told of a key nobody can read, which it still takes
procedure TTestAccount.TestSignOutWithAnUnreadableKey;
var
  Account: TAccountStatus;
  Err: string;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  AssertTrue(Err, WriteTextFile(HostKeyFile, 'not JSON', Err));
  Account := SignOutAccount(FClient, FAddress);
  AssertFalse('Signed out', Account.SignedIn);
  AssertTrue('Said so: ' + Account.Text, Pos('the host was not told', Account.Text) > 0);
  AssertTrue('Still valid there', FHost.Key <> '');
end;

procedure TTestAccount.TestRevokedKeyIsRemoved;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  FHost.Key := '';
  CheckStatus('Revoked', False, rsAccountRefused, CheckAccount(FClient, FAddress));
  AssertEquals('Gone from the computer', '', KeptKey);
end;

procedure TTestAccount.TestHostAwayKeepsTheKey;
var
  Account: TAccountStatus;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  FreeAndNil(FHost);
  Account := CheckAccount(FClient, FAddress);
  AssertTrue('Still signed in', Account.SignedIn);
  AssertTrue('Said so: ' + Account.Text, Pos('could not be reached', Account.Text) > 0);
  AssertEquals('Kept', STAND_IN_KEY, KeptKey);
end;

procedure TTestAccount.TestNotOfferedKeepsTheKey;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  FHost.NotOffered := True;
  CheckStatus('The host''s own message', True, STAND_IN_MESSAGE, CheckAccount(FClient, FAddress));
  AssertEquals('Kept', STAND_IN_KEY, KeptKey);
end;

// It answers, so nothing was left unchecked
procedure TTestAccount.TestHostWithoutStorageKeepsTheKey;
begin
  SignInAccount(FSignIn, FClient, FAddress);
  FHost.DiscoveryStatus := 404;
  CheckStatus('Not offered', True, Format(rsAccountNoStorage, [Format(rsHostNotOffering, [Copy(FAddress, Length('http://') + 1, Length(FAddress))])]),
    CheckAccount(FClient, FAddress));
  AssertEquals('Kept', STAND_IN_KEY, KeptKey);
end;

procedure TTestAccount.TestKeyThatCannotBeKeptIsRevoked;
var
  Account: TAccountStatus;
  Err: string;
begin
  // A file where the folder should be
  AssertTrue(Err, WriteTextFile(ConcatPaths([FFolder, 'taken']), '', Err));
  UseHostKeyFolder(ConcatPaths([FFolder, 'taken']));
  Account := SignInAccount(FSignIn, FClient, FAddress);
  AssertFalse('Not signed in', Account.SignedIn);
  AssertTrue('Said why', Account.Text <> '');
  AssertEquals('Not left on the host', '', FHost.Key);
end;

procedure TTestAccount.TestTasks;
begin
  RunTask(acSignIn);
  CheckStatus('Signed in', True, Format(rsAccountSignedIn, ['Stand-in Files', 'ada']), FStatus);
  RunTask(acCheck);
  CheckStatus('Checked', True, Format(rsAccountSignedIn, ['Stand-in Files', 'ada']), FStatus);
  RunTask(acSignOut);
  CheckStatus('Signed out', False, rsAccountSignedOut, FStatus);
end;

// As when the dialog closes meanwhile
procedure TTestAccount.TestForgottenTaskSaysNothing;
var
  Task: TAccountTask;
  Started: QWord;
begin
  FHost.Stall := True;
  TasksEnded := 0;
  Task := TCountedTask.Create(acSignIn, FAddress, @TaskDone, @OpenBrowser);
  Started := GetTickCount64;
  while (FHost.RequestCount = 0) and (GetTickCount64 - Started < SOON_MS) do
    Sleep(TLS_TEST_IDLE_MS);
  Task.Forget;
  Started := GetTickCount64;
  while (TasksEnded = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(TLS_TEST_IDLE_MS);
  AssertEquals('Ended soon', 1, TasksEnded);
  AssertEquals('Said nothing', 0, FDone);
end;

// The dialog closes after the host has given the key, before the app hears
procedure TTestAccount.TestForgottenOnceSignedIn;
var
  Task: TAccountTask;
  Started: QWord;
begin
  TasksEnded := 0;
  Task := TCountedTask.Create(acSignIn, FAddress, @TaskDone, @OpenBrowser);
  Started := GetTickCount64;
  while not Assigned(FBrowser) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(TLS_TEST_IDLE_MS);
  while (Pos('/storage/session', FHost.Requests) = 0) and (GetTickCount64 - Started < SOON_MS) do
    Sleep(TLS_TEST_IDLE_MS);
  AssertEquals('Signed in', STAND_IN_KEY, FHost.Key);
  Task.Forget;
  while (TasksEnded = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(TLS_TEST_IDLE_MS);
  AssertEquals('Ended soon', 1, TasksEnded);
  AssertEquals('Said nothing', 0, FDone);
  AssertEquals('Gone from the host', '', FHost.Key);
  AssertEquals('Gone from the computer', '', KeptKey);
end;

initialization
  RegisterTest(TTestHostAddresses);
  RegisterTest(TTestSignIn);
  RegisterTest(TTestTypedCode);
  RegisterTest(TTestAccount);

end.
