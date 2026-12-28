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

// A host that keeps users' files in cloud storage, as a desktop app reaches
// it: where its addresses are, exchanging a sign-in's code for an access key,
// who a key belongs to, and revoking it. The spec is in
// documents/design/web-version.md (Signing in from the desktop). Every
// address must be on the host's own origin and no redirect is followed, so a
// key never reaches another host. Messages never hold a key, a code or a
// verifier. No LCL dependency.
unit Sloper.Net.Host;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Net.Https;

type
  THostInfo = record
    // The host's address, as https://example.com
    Origin: string;
    // What the host calls its storage
    StorageName: string;
    ApiUrl, AuthorizeUrl, TokenUrl, RevokeUrl: string;
    // The host's page for the user's files; '' when it gives none
    ManageUrl: string;
    // The assistant API's, ending in /; '' when the host has no assistant
    AssistantUrl: string;
    // Its page can show a code to type, for an app the browser cannot come back to
    TypedCode: boolean;
  end;

  THostAnswer = (
    haDone,
    // The key is unknown, expired or revoked
    haSignedOut,
    // The host does not offer this user cloud storage; the key still holds
    haNotOffered,
    // The sign-in code is unknown, expired or used
    haWrongCode,
    // From the storage API (Sloper.Net.Storage): no such file or folder
    haMissing,
    // The file is no longer the version a save was based on
    haChanged,
    // The file to save is gone, and its folder too
    haFolderGone,
    // A new file's path is taken
    haExists,
    // Any other refusal, or an answer that breaks the spec
    haRefused,
    // Offline, no secure connection, no answer in time, or a host in trouble
    // when asked what it offers
    haNotReached,
    // Abort was called
    haAborted
    );

  THostRequest = record
    Method, Url: string;
    // '' to send none
    Key: string;
    // Sent only with a body
    ContentType, Body: string;
    // The longest answer read, in bytes
    AnswerLimit: int64;
  end;

  // One request at a time; Abort may come from another thread
  THostClient = class
  private
    FConnection: TSecureConnection;
    function GetTrustedFile: string;
    procedure SetTrustedFile(const AValue: string);
  protected
    // haDone for any answer, whatever its status
    function Send(const Request: THostRequest; out Status: integer; out Text, ErrorMessage: string): THostAnswer;
    // What an answer that is not the one asked for means
    function Refusal(Status: integer; const Url, Text: string; out ErrorMessage: string): THostAnswer;
  public
    constructor Create;
    destructor Destroy; override;
    // The host at Address, as the user types it: example.com, or a whole address
    function Find(const Address: string; out Info: THostInfo; out ErrorMessage: string): THostAnswer;
    function Exchange(const Info: THostInfo; const Code, Verifier, RedirectUri: string; out Key, ErrorMessage: string): THostAnswer;
    // Who the key belongs to
    function Session(const Info: THostInfo; const Key: string; out User, ErrorMessage: string): THostAnswer;
    // The state of the user's use of the host's assistant, as it came:
    // haDone for any answer, whatever its Status
    function AssistantUse(const Info: THostInfo; const Key: string; out Status: integer; out Text, ErrorMessage: string): THostAnswer;
    // Done also for a key the host does not know
    function Revoke(const Info: THostInfo; const Key: string; out ErrorMessage: string): THostAnswer;
    // Ends the request in progress; every request after it answers haAborted, until Reset
    procedure Abort;
    procedure Reset;
    function Aborted: boolean;
    // As TSecureConnection.TrustedFile
    property TrustedFile: string read GetTrustedFile write SetTrustedFile;
  end;

const
  // Public, for every desktop app: it proves nothing about who is asking
  HOST_CLIENT_ID = 'opensloper';

// A request with no body, its answer at most a few hundred kilobytes
function HostRequest(const Method, Url: string; const Key: string = ''): THostRequest;
// Any of the statuses that say a request was done
function IsSuccess(Status: integer): boolean;
// The origin of the host's address as typed: https unless it is http to
// 127.0.0.1, for tests. False with the reason when it is no address.
function HostOrigin(const Address: string; out Origin, ErrorMessage: string): boolean;
// An address the host gives, whole or relative to Origin; False unless it is on Origin
function HostUrl(const Origin, Address: string; out Url: string): boolean;
// Text for an address's query or a form: all but letters, digits and -._~ as %XX
function EncodeParameter(const Text: string): string;

resourcestring
  rsHostNoAddress = 'Enter the host''s address, such as example.com';
  rsHostBadAddress = '%s is not a host''s address, such as example.com';
  rsHostNotSecure = '%s is not a secure address: it must start with https://';
  rsHostNotOffering = '%s does not offer cloud storage to the desktop apps';
  rsHostNotReached = '%s could not be reached: %s';
  rsHostTrouble = '%s cannot answer for now (HTTP status %d)';
  rsHostNoAnswer = 'the connection closed without an answer';
  rsHostRefused = '%s refused the request: %s';
  rsHostRefusedStatus = '%s refused the request (HTTP status %d)';
  rsHostBadAnswer = '%s gave an answer that could not be read';
  rsHostNotOffered = '%s does not offer you cloud storage';
  rsHostSignedOut = 'You are signed out of %s';

implementation

uses
  fpjson, fphttpclient, Sloper.Core.HostText, Sloper.Core.JSON;

const
  DISCOVERY_PATH = '/.well-known/opensloper.json';
  SECURE_SCHEME = 'https://';
  PLAIN_SCHEME = 'http://';
  SECURE_PORT = ':443';
  // The one host that may be asked without TLS
  LOOPBACK_HOST = '127.0.0.1';
  HIGHEST_PORT = 65535;
  PORT_DIGITS = 5;
  // ms
  CONNECT_TIMEOUT_MS = 15000;
  READ_TIMEOUT_MS = 20000;
  // The longest answer read unless a request says otherwise, in bytes; those
  // here are a few hundred
  ANSWER_LIMIT = 256 * 1024;
  KEY_LIMIT = 4096;
  FORM_TYPE = 'application/x-www-form-urlencoded';
  NOT_OFFERED = 'not_offered';
  WRONG_CODE = 'invalid_grant';
  HTTP_OK = 200;
  HTTP_REDIRECTION = 300;
  HTTP_BAD_REQUEST = 400;
  HTTP_UNAUTHORIZED = 401;
  HTTP_FORBIDDEN = 403;
  HTTP_TOO_MANY = 429;
  HTTP_SERVER_ERROR = 500;

type
  EAnswerTooLong = class(Exception);

  // Refuses an answer over its limit as it arrives. Bytes, not a string
  // stream, which would convert text between encodings.
  TAnswerStream = class(TMemoryStream)
  private
    FLimit: int64;
  public
    constructor Create(ALimit: int64);
    function Write(const Buffer; Count: longint): longint; override;
    function Text: string;
  end;

constructor TAnswerStream.Create(ALimit: int64);
begin
  inherited Create;
  FLimit := ALimit;
end;

function TAnswerStream.Write(const Buffer; Count: longint): longint;
begin
  if Size + Count > FLimit then
    raise EAnswerTooLong.Create(IntToStr(Size + Count));
  Result := inherited Write(Buffer, Count);
end;

function TAnswerStream.Text: string;
begin
  SetString(Result, pansichar(Memory), Size);
end;

function HostRequest(const Method, Url: string; const Key: string): THostRequest;
begin
  Result := Default(THostRequest);
  Result.Method := Method;
  Result.Url := Url;
  Result.Key := Key;
  Result.AnswerLimit := ANSWER_LIMIT;
end;

// A form to post
function FormRequest(const Url, Form: string): THostRequest;
begin
  Result := HostRequest('POST', Url);
  Result.ContentType := FORM_TYPE;
  Result.Body := Form;
end;

function IsSuccess(Status: integer): boolean;
begin
  Result := (Status >= HTTP_OK) and (Status < HTTP_REDIRECTION);
end;

function EncodeParameter(const Text: string): string;
var
  Letter: char;
begin
  Result := '';
  for Letter in Text do
    if Letter in ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~'] then
      Result := Result + Letter
    else
      Result := Result + '%' + IntToHex(Ord(Letter), 2);
end;

// Splits an address into its origin, in lower case and without the port that
// goes without saying, and the rest, '' or from the first /. Strict, as the
// HTTP client's own parser takes much that is not an address.
function SplitAddress(const Address: string; out Origin, Rest: string): boolean;
var
  Scheme, Host, PortText: string;
  SlashAt, ColonAt, Port: integer;
  Letter: char;
begin
  Result := False;
  Origin := '';
  Rest := '';
  if LowerCase(Copy(Address, 1, Length(SECURE_SCHEME))) = SECURE_SCHEME then
    Scheme := SECURE_SCHEME
  else if LowerCase(Copy(Address, 1, Length(PLAIN_SCHEME))) = PLAIN_SCHEME then
    Scheme := PLAIN_SCHEME
  else
    Exit;
  Host := Copy(Address, Length(Scheme) + 1, Length(Address));
  SlashAt := Pos('/', Host);
  if SlashAt > 0 then
  begin
    Rest := Copy(Host, SlashAt, Length(Host));
    SetLength(Host, SlashAt - 1);
  end;
  Host := LowerCase(Host);
  PortText := '';
  ColonAt := Pos(':', Host);
  if ColonAt > 0 then
  begin
    PortText := Copy(Host, ColonAt + 1, Length(Host));
    SetLength(Host, ColonAt - 1);
    if (PortText = '') or (Length(PortText) > PORT_DIGITS) then
      Exit;
    for Letter in PortText do
      if not (Letter in ['0'..'9']) then
        Exit;
    Port := StrToInt(PortText);
    if (Port < 1) or (Port > HIGHEST_PORT) then
      Exit;
    PortText := ':' + IntToStr(Port);
  end;
  if (Host = '') or (Host[1] in ['.', '-']) then
    Exit;
  for Letter in Host do
    if not (Letter in ['a'..'z', '0'..'9', '.', '-']) then
      Exit;
  // Printable, with nothing after the path
  for Letter in Rest do
    if not (Letter in ['!'..'~']) or (Letter in ['?', '#', '\']) then
      Exit;
  if (Scheme = SECURE_SCHEME) and (PortText = SECURE_PORT) then
    PortText := '';
  Origin := Scheme + Host + PortText;
  Result := True;
end;

// https, or http to this computer
function IsSafeOrigin(const Origin: string): boolean;
begin
  Result := Origin.StartsWith(SECURE_SCHEME) or (Origin = PLAIN_SCHEME + LOOPBACK_HOST) or
    Origin.StartsWith(PLAIN_SCHEME + LOOPBACK_HOST + ':');
end;

function HostOrigin(const Address: string; out Origin, ErrorMessage: string): boolean;
var
  Whole, Rest: string;
begin
  Origin := '';
  ErrorMessage := '';
  Whole := Trim(Address);
  if Whole = '' then
  begin
    ErrorMessage := rsHostNoAddress;
    Exit(False);
  end;
  if Pos('://', Whole) = 0 then
    Whole := SECURE_SCHEME + Whole;
  Result := SplitAddress(Whole, Origin, Rest) and ((Rest = '') or (Rest = '/'));
  if not Result then
    ErrorMessage := Format(rsHostBadAddress, [HostText(Address)])
  else if not IsSafeOrigin(Origin) then
  begin
    ErrorMessage := Format(rsHostNotSecure, [HostText(Address)]);
    Result := False;
  end;
  if not Result then
    Origin := '';
end;

function HostUrl(const Origin, Address: string; out Url: string): boolean;
var
  Whole, Its, Rest: string;
begin
  Url := '';
  // //other.example is another host's address
  if (Address = '') or Address.StartsWith('//') then
    Exit(False);
  if Pos('://', Address) > 0 then
    Whole := Address
  else if Address[1] = '/' then
    Whole := Origin + Address
  else
    Whole := Origin + '/' + Address;
  Result := SplitAddress(Whole, Its, Rest) and (Its = Origin);
  if Result then
    Url := Its + Rest;
end;

constructor THostClient.Create;
begin
  inherited Create;
  FConnection := TSecureConnection.Create;
end;

destructor THostClient.Destroy;
begin
  FreeAndNil(FConnection);
  inherited Destroy;
end;

function THostClient.GetTrustedFile: string;
begin
  Result := FConnection.TrustedFile;
end;

procedure THostClient.SetTrustedFile(const AValue: string);
begin
  FConnection.TrustedFile := AValue;
end;

procedure THostClient.Abort;
begin
  FConnection.Abort;
end;

procedure THostClient.Reset;
begin
  FConnection.Reset;
end;

function THostClient.Aborted: boolean;
begin
  Result := FConnection.Aborted;
end;

// The host's name in messages, without https://. A request's query is not
// part of an address the host gives, so it is left off first.
function ShownHost(const Url: string): string;
var
  Origin, Rest: string;
begin
  if not SplitAddress(Url.Split(['?'])[0], Origin, Rest) then
    Origin := Url;
  Result := Copy(Origin, Pos('://', Origin) + Length('://'), Length(Origin));
end;

function THostClient.Send(const Request: THostRequest; out Status: integer; out Text, ErrorMessage: string): THostAnswer;
var
  Client: TFPHTTPClient;
  Answer: TAnswerStream;
  Body: TMemoryStream;
begin
  Status := 0;
  Text := '';
  ErrorMessage := '';
  Body := nil;
  Answer := nil;
  Client := TFPHTTPClient.Create(nil);
  try
    Answer := TAnswerStream.Create(Request.AnswerLimit);
    Client.ConnectTimeout := CONNECT_TIMEOUT_MS;
    Client.IOTimeout := READ_TIMEOUT_MS;
    Client.AddHeader('Accept', 'application/json');
    if Request.Key <> '' then
      Client.AddHeader('Authorization', 'Bearer ' + Request.Key);
    if Request.Body <> '' then
    begin
      Client.AddHeader('Content-Type', Request.ContentType);
      Body := TMemoryStream.Create;
      Body.WriteBuffer(Request.Body[1], Length(Request.Body));
      // The client sends it from where it stands
      Body.Position := 0;
      Client.RequestBody := Body;
    end;
    try
      FConnection.Send(Client, Request.Method, Request.Url, Answer);
      Status := Client.ResponseStatusCode;
      Text := Answer.Text;
      Result := haDone;
      // The client takes a connection closed before any answer as one of status 0
      if Status = 0 then
      begin
        ErrorMessage := Format(rsHostNotReached, [ShownHost(Request.Url), rsHostNoAnswer]);
        Result := haNotReached;
      end;
    except
      on EAbort do
        Result := haAborted;
      on EAnswerTooLong do
      begin
        ErrorMessage := Format(rsHostBadAnswer, [ShownHost(Request.Url)]);
        Result := haRefused;
      end;
      on Failure: Exception do
      begin
        ErrorMessage := Format(rsHostNotReached, [ShownHost(Request.Url), HostText(Failure.Message)]);
        Result := haNotReached;
      end;
    end;
  finally
    Client.RequestBody := nil;
    FreeAndNil(Body);
    FreeAndNil(Answer);
    FreeAndNil(Client);
  end;
end;

// What an answer that is not the one asked for means. The storage API says
// why in message, OAuth in error_description.
function THostClient.Refusal(Status: integer; const Url, Text: string; out ErrorMessage: string): THostAnswer;
var
  Answer: TJSONObject;
  Code, Reason, Err: string;
begin
  Code := '';
  Reason := '';
  if ParseJSONObject(Text, Answer, Err) then
  try
    GetJSONString(Answer, 'error', Code);
    if not GetJSONString(Answer, 'message', Reason) then
      GetJSONString(Answer, 'error_description', Reason);
    Reason := HostText(Reason);
  finally
    FreeAndNil(Answer);
  end;
  if Status = HTTP_UNAUTHORIZED then
  begin
    ErrorMessage := Format(rsHostSignedOut, [ShownHost(Url)]);
    Exit(haSignedOut);
  end;
  if (Status = HTTP_FORBIDDEN) and (Code = NOT_OFFERED) then
  begin
    // The host's own message, as it is
    ErrorMessage := Reason;
    if ErrorMessage = '' then
      ErrorMessage := Format(rsHostNotOffered, [ShownHost(Url)]);
    Exit(haNotOffered);
  end;
  if (Status = HTTP_BAD_REQUEST) and (Code = WRONG_CODE) then
    Result := haWrongCode
  else
    Result := haRefused;
  if IsSuccess(Status) then
    ErrorMessage := Format(rsHostBadAnswer, [ShownHost(Url)])
  else if Reason <> '' then
    ErrorMessage := Format(rsHostRefused, [ShownHost(Url), Reason])
  else
    ErrorMessage := Format(rsHostRefusedStatus, [ShownHost(Url), Status]);
end;

function THostClient.Find(const Address: string; out Info: THostInfo; out ErrorMessage: string): THostAnswer;
var
  Text, Err: string;
  Status: integer;
  Answer: TJSONObject;

  function ReadUrl(const Member: string; out Url: string): boolean;
  var
    Given: string;
  begin
    Url := '';
    Result := GetJSONString(Answer, Member, Given) and HostUrl(Info.Origin, Given, Url);
  end;

begin
  Info := Default(THostInfo);
  if not HostOrigin(Address, Info.Origin, ErrorMessage) then
    Exit(haRefused);
  Result := Send(HostRequest('GET', Info.Origin + DISCOVERY_PATH), Status, Text, ErrorMessage);
  if Result <> haDone then
    Exit;
  // The host, or a proxy before it while it restarts, says nothing of what it offers
  if (Status = HTTP_TOO_MANY) or (Status >= HTTP_SERVER_ERROR) then
  begin
    ErrorMessage := Format(rsHostTrouble, [ShownHost(Info.Origin), Status]);
    Exit(haNotReached);
  end;
  Result := haRefused;
  if (Status = HTTP_OK) and ParseJSONObject(Text, Answer, Err) then
  try
    if GetJSONString(Answer, 'name', Info.StorageName) and ReadUrl('api', Info.ApiUrl) and
      ReadUrl('authorize', Info.AuthorizeUrl) and ReadUrl('token', Info.TokenUrl) and ReadUrl('revoke', Info.RevokeUrl) then
    begin
      Info.StorageName := HostText(Info.StorageName);
      // Optional, and left out when it is not on the host
      ReadUrl('manage', Info.ManageUrl);
      if not ReadUrl('assistant', Info.AssistantUrl) or not Info.AssistantUrl.EndsWith('/') then
        Info.AssistantUrl := '';
      // Optional, and so False unless it is true
      if not GetJSONBoolean(Answer, 'typed_code', Info.TypedCode) then
        Info.TypedCode := False;
      if (Info.StorageName <> '') and Info.ApiUrl.EndsWith('/') then
        Result := haDone;
    end;
  finally
    FreeAndNil(Answer);
  end;
  if Result <> haDone then
    ErrorMessage := Format(rsHostNotOffering, [ShownHost(Info.Origin)]);
end;

// A key goes in a header, so nothing that could end the line
function IsKey(const Key: string): boolean;
var
  Letter: char;
begin
  Result := (Key <> '') and (Length(Key) <= KEY_LIMIT);
  for Letter in Key do
    Result := Result and (Letter in ['!'..'~']);
end;

function THostClient.Exchange(const Info: THostInfo; const Code, Verifier, RedirectUri: string; out Key, ErrorMessage: string): THostAnswer;
var
  Text, Err, Kind: string;
  Status: integer;
  Answer: TJSONObject;
begin
  Key := '';
  Result := Send(FormRequest(Info.TokenUrl, 'grant_type=authorization_code&code=' + EncodeParameter(Code) +
    '&redirect_uri=' + EncodeParameter(RedirectUri) + '&client_id=' + HOST_CLIENT_ID + '&code_verifier=' +
    EncodeParameter(Verifier)), Status, Text, ErrorMessage);
  if Result <> haDone then
    Exit;
  if (Status = HTTP_OK) and ParseJSONObject(Text, Answer, Err) then
  try
    if GetJSONString(Answer, 'access_token', Key) and IsKey(Key) and GetJSONString(Answer, 'token_type', Kind) and
      SameText(Kind, 'Bearer') then
      Exit;
    Key := '';
  finally
    FreeAndNil(Answer);
  end;
  Result := Refusal(Status, Info.TokenUrl, Text, ErrorMessage);
end;

function THostClient.Session(const Info: THostInfo; const Key: string; out User, ErrorMessage: string): THostAnswer;
var
  Url, Text, Err: string;
  Status: integer;
  Answer: TJSONObject;
begin
  User := '';
  Url := Info.ApiUrl + 'session';
  Result := Send(HostRequest('GET', Url, Key), Status, Text, ErrorMessage);
  if Result <> haDone then
    Exit;
  if (Status = HTTP_OK) and ParseJSONObject(Text, Answer, Err) then
  try
    if GetJSONString(Answer, 'user', User) then
      User := HostText(User);
    if User <> '' then
      Exit;
  finally
    FreeAndNil(Answer);
  end;
  Result := Refusal(Status, Url, Text, ErrorMessage);
end;

function THostClient.AssistantUse(const Info: THostInfo; const Key: string; out Status: integer; out Text, ErrorMessage: string): THostAnswer;
begin
  Result := Send(HostRequest('GET', Info.AssistantUrl + 'usage', Key), Status, Text, ErrorMessage);
end;

function THostClient.Revoke(const Info: THostInfo; const Key: string; out ErrorMessage: string): THostAnswer;
var
  Text: string;
  Status: integer;
begin
  Result := Send(FormRequest(Info.RevokeUrl, 'token=' + EncodeParameter(Key)), Status, Text, ErrorMessage);
  if (Result = haDone) and (Status <> HTTP_OK) then
    Result := Refusal(Status, Info.RevokeUrl, Text, ErrorMessage);
end;

end.
