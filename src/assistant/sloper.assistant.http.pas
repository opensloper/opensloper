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

// How the assistant reaches Claude: a POST of the request body with the
// response streamed into a sink, to the Claude API with the user's own key,
// or to a host with the key for it. Each has a transport of its own, so
// neither key can reach the other's server. Raw HTTPS (Sloper.Net.Https), since
// Pascal has no Anthropic SDK; tests put a transport of their own in its
// place. No LCL dependency.
unit Sloper.Assistant.Http;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fphttpclient, Sloper.Net.Https;

type
  TAssistantTransport = class
  public
    // Posts Body, writing a 2xx response into Sink as it arrives; anything
    // else is read whole into ErrorText. RetryAfter is the server's wait in
    // seconds, or 0. Raises on a network failure, and EAbort from the sink.
    function Post(const Body: string; Sink: TStream; out ErrorText: string; out RetryAfter: integer): integer; virtual; abstract;
    // From another thread: ends a Post in progress, which then raises
    procedure Abort; virtual;
  end;

  // Over a secure connection, following no redirect
  TStreamedTransport = class(TAssistantTransport)
  private
    FKey: string;
    FUrl: string;
    FConnection: TSecureConnection;
    function GetTrustedFile: string;
    procedure SetTrustedFile(const AValue: string);
  protected
    // The key's, and any other the server needs
    procedure AddHeaders(Client: TFPHTTPClient); virtual; abstract;
  public
    constructor Create(const AKey, AUrl: string);
    destructor Destroy; override;
    function Post(const Body: string; Sink: TStream; out ErrorText: string; out RetryAfter: integer): integer; override;
    // Shuts the connection's socket down, so a read waiting on a server that
    // has gone quiet ends now rather than at the read timeout
    procedure Abort; override;
    // A PEM file of the certificates to trust in place of the system's;
    // DefaultTrustedFile at first, '' for the system's
    property TrustedFile: string read GetTrustedFile write SetTrustedFile;
    // Read at each Post; not while one runs
    property Key: string read FKey write FKey;
  end;

  // To the Claude API, with the user's own Anthropic key
  THttpsTransport = class(TStreamedTransport)
  protected
    procedure AddHeaders(Client: TFPHTTPClient); override;
  public
    // Posts to Url, or to MessagesUrl when it is ''
    constructor Create(const AKey: string; const AUrl: string = '');
  end;

  // To a host's assistant, with the user's key for that host. AUrl is the
  // assistant API's address, ending in /, as THostClient.Find gives it.
  THostTransport = class(TStreamedTransport)
  protected
    procedure AddHeaders(Client: TFPHTTPClient); override;
  public
    constructor Create(const AKey, AUrl: string);
  end;

// The Messages endpoint: ANTHROPIC_BASE_URL, as the SDKs take it for a proxy, or the API's own
function MessagesUrl: string;
// The Messages endpoint of the API at BaseUrl, such as https://api.anthropic.com
function MessagesUrlAt(const BaseUrl: string): string;
// Posts an empty request to Url, without a key, to see that OpenSSL loads,
// the server's certificate is trusted and it answers; Status is its HTTP
// status. False with the reason when there was no answer.
function CheckConnection(const Url, TrustedFile: string; out Status: integer; out ErrorMessage: string): boolean;

const
  API_VERSION = '2026-10-21';
  // Refusal fallbacks, so a request a safety check declines is re-run on a
  // model chosen for the reason, in the same call
  API_BETAS = 'server-side-fallback-2026-07-01';

implementation

uses
  Math;

const
  DEFAULT_BASE_URL = 'https://api.anthropic.com';
  BASE_URL_ENVIRONMENT = 'ANTHROPIC_BASE_URL';
  MESSAGES_PATH = '/v1/messages';
  // Pings come every few seconds while Claude thinks, so a minute of silence
  // means the connection is gone; ms
  READ_TIMEOUT_MS = 60000;
  // The most kept of a refusal, in bytes; a real one is a few hundred
  ERROR_LIMIT = 64 * 1024;
  HOST_MESSAGES = 'messages';
  HTTP_OK_LOW = 200;
  HTTP_OK_HIGH = 299;

type
  // Sends a success to the sink and anything else to a string
  TStatusSplitter = class(TStream)
  private
    FClient: TFPHTTPClient;
    FSink: TStream;
    FError: rawbytestring;
  public
    function Write(const Buffer; Count: longint): longint; override;
    function Read(var Buffer; Count: longint): longint; override;
    function Seek(const Offset: int64; Origin: TSeekOrigin): int64; override;
  end;

function TStatusSplitter.Write(const Buffer; Count: longint): longint;
var
  Text: rawbytestring;
begin
  if (FClient.ResponseStatusCode >= HTTP_OK_LOW) and (FClient.ResponseStatusCode <= HTTP_OK_HIGH) then
    Exit(FSink.Write(Buffer, Count));
  Result := Count;
  if (Count <= 0) or (Length(FError) >= ERROR_LIMIT) then
    Exit;
  Text := '';
  SetLength(Text, Min(Count, ERROR_LIMIT - Length(FError)));
  Move(Buffer, Text[1], Length(Text));
  FError := FError + Text;
end;

function TStatusSplitter.Read(var Buffer; Count: longint): longint;
begin
  Result := 0;
end;

function TStatusSplitter.Seek(const Offset: int64; Origin: TSeekOrigin): int64;
begin
  Result := 0;
end;

procedure TAssistantTransport.Abort;
begin
end;

function MessagesUrl: string;
begin
  Result := GetEnvironmentVariable(BASE_URL_ENVIRONMENT);
  if Result = '' then
    Result := DEFAULT_BASE_URL;
  Result := MessagesUrlAt(Result);
end;

function MessagesUrlAt(const BaseUrl: string): string;
begin
  Result := BaseUrl;
  while Result.EndsWith('/') do
    SetLength(Result, Length(Result) - 1);
  Result := Result + MESSAGES_PATH;
end;

function CheckConnection(const Url, TrustedFile: string; out Status: integer; out ErrorMessage: string): boolean;
var
  Transport: THttpsTransport;
  Sink: TStringStream;
  RetryAfter: integer;
begin
  Status := 0;
  Transport := THttpsTransport.Create('', Url);
  Sink := TStringStream.Create('');
  try
    Transport.TrustedFile := TrustedFile;
    try
      Status := Transport.Post('{}', Sink, ErrorMessage, RetryAfter);
      ErrorMessage := '';
      Result := True;
    except
      on Failure: Exception do
      begin
        ErrorMessage := Failure.Message;
        Result := False;
      end;
    end;
  finally
    FreeAndNil(Sink);
    FreeAndNil(Transport);
  end;
end;

constructor THttpsTransport.Create(const AKey: string; const AUrl: string);
begin
  if AUrl = '' then
    inherited Create(AKey, MessagesUrl)
  else
    inherited Create(AKey, AUrl);
end;

procedure THttpsTransport.AddHeaders(Client: TFPHTTPClient);
begin
  Client.AddHeader('x-api-key', Key);
  Client.AddHeader('anthropic-version', API_VERSION);
  Client.AddHeader('anthropic-beta', API_BETAS);
end;

constructor THostTransport.Create(const AKey, AUrl: string);
begin
  inherited Create(AKey, AUrl + HOST_MESSAGES);
end;

procedure THostTransport.AddHeaders(Client: TFPHTTPClient);
begin
  Client.AddHeader('Accept', 'text/event-stream');
  Client.AddHeader('Authorization', 'Bearer ' + Key);
end;

constructor TStreamedTransport.Create(const AKey, AUrl: string);
begin
  inherited Create;
  FConnection := TSecureConnection.Create;
  FKey := AKey;
  FUrl := AUrl;
end;

destructor TStreamedTransport.Destroy;
begin
  FreeAndNil(FConnection);
  inherited Destroy;
end;

function TStreamedTransport.GetTrustedFile: string;
begin
  Result := FConnection.TrustedFile;
end;

procedure TStreamedTransport.SetTrustedFile(const AValue: string);
begin
  FConnection.TrustedFile := AValue;
end;

procedure TStreamedTransport.Abort;
begin
  FConnection.Abort;
end;

function TStreamedTransport.Post(const Body: string; Sink: TStream; out ErrorText: string; out RetryAfter: integer): integer;
var
  Client: TFPHTTPClient;
  Splitter: TStatusSplitter;
  Request: TStringStream;
begin
  ErrorText := '';
  RetryAfter := 0;
  FConnection.Reset;
  Client := TFPHTTPClient.Create(nil);
  Splitter := TStatusSplitter.Create;
  Request := TStringStream.Create(Body);
  try
    Splitter.FClient := Client;
    Splitter.FSink := Sink;
    Client.IOTimeout := READ_TIMEOUT_MS;
    Client.AddHeader('content-type', 'application/json');
    AddHeaders(Client);
    Client.RequestBody := Request;
    try
      FConnection.Send(Client, 'POST', FUrl, Splitter);
    finally
      Client.RequestBody := nil;
    end;
    Result := Client.ResponseStatusCode;
    ErrorText := Splitter.FError;
    RetryAfter := StrToIntDef(Client.GetHeader(Client.ResponseHeaders, 'retry-after'), 0);
  finally
    FreeAndNil(Request);
    FreeAndNil(Splitter);
    FreeAndNil(Client);
  end;
end;

end.
