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

// HTTPS connections with the server's certificate checked: the assistant's to
// the Claude API, and the apps' to a host the user signs in to. FPC's HTTP
// client and OpenSSL do the work. FPC 3.2.2 looks only for OpenSSL 1.1 and
// older, so OpenSSL 3 is named before it loads: the libraries the Windows and
// macOS downloads ship, and libssl.so.3 on Linux. No LCL dependency.
unit Sloper.Net.Https;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, ssockets, fphttpclient;

type
  // Sends requests that another thread can end, one at a time
  TSecureConnection = class
  private
    FTrustedFile: string;
    // The connection Send is using, for Abort; FLock guards it, as Abort
    // comes from another thread
    FLock: TCriticalSection;
    FActive: TSocketHandler;
    FAborted: boolean;
    procedure GetSocketHandler(Sender: TObject; const UseSSL: boolean; out AHandler: TSocketHandler);
    // Called as the connection's handler is freed, before its socket closes
    procedure Forget(Handler: TSocketHandler);
  public
    constructor Create;
    destructor Destroy; override;
    // Sends the request set up in Client, any status being an answer. Follows
    // no redirect. Raises on a network failure, and EAbort after Abort.
    procedure Send(Client: TFPHTTPClient; const Method, Url: string; Response: TStream);
    // Shuts the connection's socket down, so a read waiting on a server that
    // has gone quiet ends now rather than at the read timeout. Every Send
    // from then on raises EAbort, until Reset.
    procedure Abort;
    procedure Reset;
    function Aborted: boolean;
    // A PEM file of the certificates to trust in place of the system's;
    // DefaultTrustedFile at first, '' for the system's
    property TrustedFile: string read FTrustedFile write FTrustedFile;
  end;

// Names OpenSSL 3 and loads it, if not loaded already; False with the reason
// when it cannot be loaded. A transport does this on its first connection.
function LoadOpenSSL(out ErrorMessage: string): boolean;
// The OpenSSL loaded, such as "OpenSSL 3.0.13 30 Jan 2024"; '' before it is
function OpenSSLVersionText: string;
// The certificates to trust: the file the download ships, unless
// SSL_CERT_FILE or SSL_CERT_DIR names others; '' for the system's
function DefaultTrustedFile: string;
// The SHA-256 of Text as its 32 bytes, by OpenSSL, as FPC 3.2.2 has none;
// False with the reason when OpenSSL cannot be loaded
function Sha256(const Text: rawbytestring; out Digest: rawbytestring; out ErrorMessage: string): boolean;

resourcestring
  rsHttpNoOpenSSL = 'OpenSSL 3 could not be loaded (%s), so no secure connection can be made';

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} dynlibs, ctypes, Sockets, SysConst, openssl, opensslsockets, Sloper.Core.AppPaths;

// A write to a connection the server has reset raises SIGPIPE, which ends
// the program, and OpenSSL writes to the socket itself, so no send flag can
// prevent it; once ignored, the write fails with EPIPE and the request with
// it. For the whole program, as Qt's networking does, once the first
// connection is made, so only programs that connect change.
procedure IgnoreBrokenPipes;
{$IFDEF UNIX}
var
  Action: SigActionRec;
{$ENDIF}
begin
  {$IFDEF UNIX}
  Action := Default(SigActionRec);
  Action.sa_handler := SigActionHandler(SIG_IGN);
  fpSigAction(SIGPIPE, @Action, nil);
{$ENDIF}
end;

{$IFDEF WINDOWS}
// Not in FPC 3.2.2's Windows unit
function CancelIoEx(Handle: THandle; Overlapped: Pointer): longbool; stdcall; external 'kernel32.dll' name 'CancelIoEx';
{$ENDIF}

// Ends a read blocked on the socket in another thread. Shutting the reading
// side does that on Unix; Windows needs the read cancelled too.
procedure EndBlockedRead(Handle: TSocket);
const
  SHUT_READING = 0;
  {$IFDEF WINDOWS}
  SHUT_BOTH = 2;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  fpShutdown(Handle, SHUT_BOTH);
  CancelIoEx(THandle(Handle), nil);
{$ELSE}
  fpShutdown(Handle, SHUT_READING);
{$ENDIF}
end;

const
  SHA256_BYTES = 32;
  CERT_FILE_ENVIRONMENT = 'SSL_CERT_FILE';
  CERT_DIR_ENVIRONMENT = 'SSL_CERT_DIR';
  // OpenSSL_version's argument for the version text
  OPENSSL_VERSION_TEXT = 0;
  {$IF DEFINED(WINDOWS)}
  SSL_LIBRARY = {$IFDEF WIN64}'libssl-3-x64.dll'{$ELSE}'libssl-3.dll'{$ENDIF};
  CRYPTO_LIBRARY = {$IFDEF WIN64}'libcrypto-3-x64.dll'{$ELSE}'libcrypto-3.dll'{$ENDIF};
{$ELSE}
  SSL_LIBRARY = 'libssl';
  CRYPTO_LIBRARY = 'libcrypto';
  OPENSSL3_SUFFIX = '.3';
{$ENDIF}
  {$IFDEF DARWIN}
  // Homebrew's OpenSSL 3, for programs run from the source tree
  HOMEBREW_OPENSSL_DIRS: array[0..1] of string = ('/opt/homebrew/opt/openssl@3/lib', '/usr/local/opt/openssl@3/lib');
{$ENDIF}

var
  // The library looked for, for the message when it is not there
  OpenSSLSought: string;
  // The assistant and a sign-in may each connect first, on threads of their own
  LoadLock: TRTLCriticalSection;

{$IFDEF DARWIN}
// The folder of OpenSSL 3: the app bundle's Frameworks, else Homebrew's;
// '' when neither has it
function OpenSSL3Folder: string;
var
  Index: integer;
begin
  Result := TAppPaths.LibraryDir;
  if not FileExists(ConcatPaths([Result, SSL_LIBRARY + OPENSSL3_SUFFIX + '.dylib'])) then
  begin
    Result := '';
    for Index := Low(HOMEBREW_OPENSSL_DIRS) to High(HOMEBREW_OPENSSL_DIRS) do
      if (Result = '') and FileExists(ConcatPaths([HOMEBREW_OPENSSL_DIRS[Index], SSL_LIBRARY + OPENSSL3_SUFFIX + '.dylib'])) then
        Result := HOMEBREW_OPENSSL_DIRS[Index];
  end;
end;
{$ENDIF}

{$IF FPC_FULLVERSION >= 30204}
// FPC 3.2.4 and later load the pair of libraries named. Without names they
// would try LibreSSL and OpenSSL versions too old to connect, and on macOS
// whatever a library search finds, so OpenSSL 3 is named.
function LoadOpenSSLPair(const SSLName, CryptoName: string): boolean;
begin
  OpenSSLSought := SSLName;
  Result := InitSSLInterface(SSLName, CryptoName);
end;

function LoadOpenSSL3: boolean;
{$IF DEFINED(WINDOWS)}
var
  Folder: string;
begin
  // Beside the program in the downloads; otherwise wherever Windows finds it
  Folder := TAppPaths.LibraryDir;
  if FileExists(ConcatPaths([Folder, SSL_LIBRARY])) then
    Result := LoadOpenSSLPair(ConcatPaths([Folder, SSL_LIBRARY]), ConcatPaths([Folder, CRYPTO_LIBRARY]))
  else
    Result := LoadOpenSSLPair(SSL_LIBRARY, CRYPTO_LIBRARY);
end;
  {$ELSEIF DEFINED(DARWIN)}
var
  Folder, SSLName, CryptoName: string;
begin
  Folder := OpenSSL3Folder;
  SSLName := SSL_LIBRARY + OPENSSL3_SUFFIX + '.dylib';
  CryptoName := CRYPTO_LIBRARY + OPENSSL3_SUFFIX + '.dylib';
  if Folder <> '' then
    Result := LoadOpenSSLPair(ConcatPaths([Folder, SSLName]), ConcatPaths([Folder, CryptoName]))
  else
    Result := LoadOpenSSLPair(SSLName, CryptoName);
end;
  {$ELSE}
begin
  // The system's: libssl.so.3 first, which is there without the development
  // files that give libssl.so, then those, then 1.1. Older ones lack
  // SSL_set1_host, so they could never connect.
  Result := LoadOpenSSLPair(SSL_LIBRARY + '.so' + OPENSSL3_SUFFIX, CRYPTO_LIBRARY + '.so' + OPENSSL3_SUFFIX) or
    LoadOpenSSLPair(SSL_LIBRARY + '.so', CRYPTO_LIBRARY + '.so') or
    LoadOpenSSLPair(SSL_LIBRARY + '.so.1.1', CRYPTO_LIBRARY + '.so.1.1');
  if not Result then
    OpenSSLSought := SSL_LIBRARY + '.so' + OPENSSL3_SUFFIX;
end;
{$ENDIF}
{$ELSE}
// FPC 3.2.2 tries only OpenSSL 1.1 and older, which are past their end of
// life, and on macOS a libcrypto.1.1 no Mac has; the system's unversioned
// one there ends the program when loaded
function LoadOpenSSL3: boolean;
var
  {$IF DEFINED(WINDOWS) OR DEFINED(DARWIN)}
  Folder: string;
  {$ENDIF}
  {$IFNDEF WINDOWS}
  Index: integer;
  {$ENDIF}
begin
  {$IF DEFINED(WINDOWS)}
  // Beside the program in the downloads; otherwise wherever Windows finds it
  Folder := TAppPaths.LibraryDir;
  if FileExists(ConcatPaths([Folder, SSL_LIBRARY])) then
  begin
    DLLSSLName := ConcatPaths([Folder, SSL_LIBRARY]);
    DLLUtilName := ConcatPaths([Folder, CRYPTO_LIBRARY]);
  end
  else
  begin
    DLLSSLName := SSL_LIBRARY;
    DLLUtilName := CRYPTO_LIBRARY;
  end;
  OpenSSLSought := DLLSSLName;
  {$ELSEIF DEFINED(DARWIN)}
  Folder := OpenSSL3Folder;
  if Folder <> '' then
  begin
    DLLSSLName := ConcatPaths([Folder, SSL_LIBRARY]);
    DLLUtilName := ConcatPaths([Folder, CRYPTO_LIBRARY]);
  end;
  for Index := Low(DLLVersions) to High(DLLVersions) do
    DLLVersions[Index] := OPENSSL3_SUFFIX;
  OpenSSLSought := DLLSSLName + OPENSSL3_SUFFIX + '.dylib';
  {$ELSE}
  // The system's: libssl.so.3 first, which is there without the development
  // files that give libssl.so, then those, then 1.1. Older ones lack
  // SSL_set1_host, so they could never connect.
  Index := Low(DLLVersions);
  DLLVersions[Index] := OPENSSL3_SUFFIX;
  DLLVersions[Index + 1] := '';
  DLLVersions[Index + 2] := '.1.1';
  OpenSSLSought := SSL_LIBRARY + '.so' + OPENSSL3_SUFFIX;
  {$ENDIF}
  Result := InitSSLInterface;
end;
{$ENDIF}

function LoadOpenSSL(out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  EnterCriticalSection(LoadLock);
  try
    Result := IsSSLloaded or LoadOpenSSL3;
  finally
    LeaveCriticalSection(LoadLock);
  end;
  if not Result then
    ErrorMessage := Format(rsHttpNoOpenSSL, [OpenSSLSought]);
end;

function OpenSSLVersionText: string;
begin
  Result := '';
  if IsSSLloaded then
    Result := OpenSSLGetVersion(OPENSSL_VERSION_TEXT);
end;

function DefaultTrustedFile: string;
begin
  Result := '';
  if (GetEnvironmentVariable(CERT_FILE_ENVIRONMENT) = '') and (GetEnvironmentVariable(CERT_DIR_ENVIRONMENT) = '') then
    Result := TAppPaths.TrustedCertificatesFile;
end;

type
  // OpenSSL with the server's certificate checked, which FPC 3.2's handler
  // leaves off: the chain against trusted roots and the name against the
  // host, both in the handshake, so the key is never sent to a server that
  // merely claims to be the host
  TVerifyingSSLHandler = class(TOpenSSLSocketHandler)
  private
    FTrustedFile: string;
    FOwner: TSecureConnection;
  protected
    function InitContext(NeedCertificate: boolean): boolean; override;
  public
    constructor Create; override;
    destructor Destroy; override;
  end;

  // A plain connection, without TLS, that Abort can end
  TPlainHandler = class(TSocketHandler)
  private
    FOwner: TSecureConnection;
  public
    destructor Destroy; override;
  end;

  TSslGetSslCtx = function(Ssl: PSSL): PSSL_CTX; cdecl;
  TSslCtxSetDefaultVerifyPaths = function(Ctx: PSSL_CTX): cint; cdecl;
  TSslSet1Host = function(Ssl: PSSL; HostName: pansichar): cint; cdecl;

constructor TVerifyingSSLHandler.Create;
begin
  inherited Create;
  VerifyPeerCert := True;
end;

destructor TVerifyingSSLHandler.Destroy;
begin
  if Assigned(FOwner) then
    FOwner.Forget(Self);
  inherited Destroy;
end;

destructor TPlainHandler.Destroy;
begin
  if Assigned(FOwner) then
    FOwner.Forget(Self);
  inherited Destroy;
end;

// After the context is made and before the handshake. OpenSSL 1.1 or later,
// for SSL_set1_host; without it, or without trusted roots, no connection.
function TVerifyingSSLHandler.InitContext(NeedCertificate: boolean): boolean;
var
  GetSslCtx: TSslGetSslCtx;
  SetDefaultVerifyPaths: TSslCtxSetDefaultVerifyPaths;
  Set1Host: TSslSet1Host;
  Ctx: PSSL_CTX;
begin
  Result := inherited InitContext(NeedCertificate);
  if not Result then
    Exit;
  Result := False;
  if not (Socket is TInetSocket) then
    Exit;
  Pointer(GetSslCtx) := GetProcedureAddress(SSLLibHandle, 'SSL_get_SSL_CTX');
  Pointer(SetDefaultVerifyPaths) := GetProcedureAddress(SSLLibHandle, 'SSL_CTX_set_default_verify_paths');
  Pointer(Set1Host) := GetProcedureAddress(SSLLibHandle, 'SSL_set1_host');
  if not Assigned(GetSslCtx) or not Assigned(SetDefaultVerifyPaths) or not Assigned(Set1Host) then
    Exit;
  Ctx := GetSslCtx(SSL.FSSL);
  if FTrustedFile <> '' then
    Result := SslCtxLoadVerifyLocations(Ctx, FTrustedFile, '') = 1
  else
    // The system's roots, or those SSL_CERT_FILE and SSL_CERT_DIR name
    Result := SetDefaultVerifyPaths(Ctx) = 1;
  Result := Result and (Set1Host(SSL.FSSL, pansichar(ansistring(TInetSocket(Socket).Host))) = 1);
end;

type
  TSha256 = function(Data: pansichar; Count: csize_t; Digest: pansichar): pansichar; cdecl;

function Sha256(const Text: rawbytestring; out Digest: rawbytestring; out ErrorMessage: string): boolean;
var
  Hash: TSha256;
begin
  Digest := '';
  if not LoadOpenSSL(ErrorMessage) then
    Exit(False);
  Pointer(Hash) := GetProcedureAddress(SSLUtilHandle, 'SHA256');
  Result := Assigned(Hash);
  if not Result then
  begin
    ErrorMessage := Format(rsHttpNoOpenSSL, [OpenSSLSought]);
    Exit;
  end;
  SetLength(Digest, SHA256_BYTES);
  Hash(pansichar(Text), Length(Text), pansichar(Digest));
end;

constructor TSecureConnection.Create;
begin
  inherited Create;
  IgnoreBrokenPipes;
  FLock := TCriticalSection.Create;
  FTrustedFile := DefaultTrustedFile;
end;

destructor TSecureConnection.Destroy;
begin
  FreeAndNil(FLock);
  inherited Destroy;
end;

function TSecureConnection.Aborted: boolean;
begin
  FLock.Enter;
  try
    Result := FAborted;
  finally
    FLock.Leave;
  end;
end;

procedure TSecureConnection.Reset;
begin
  FLock.Enter;
  try
    FAborted := False;
  finally
    FLock.Leave;
  end;
end;

procedure TSecureConnection.Send(Client: TFPHTTPClient; const Method, Url: string; Response: TStream);
begin
  Client.OnGetSocketHandler := @GetSocketHandler;
  Client.AllowRedirect := False;
  try
    Client.HTTPMethod(Method, Url, Response, []);
  except
    if Aborted then
      raise EAbort.Create(SAbortError);
    raise;
  end;
  // A read ended by Abort looks to the client like the end of the response
  if Aborted then
    raise EAbort.Create(SAbortError);
end;

procedure TSecureConnection.GetSocketHandler(Sender: TObject; const UseSSL: boolean; out AHandler: TSocketHandler);
var
  Secure: TVerifyingSSLHandler;
  Plain: TPlainHandler;
  Err: string;
begin
  // Abort came before the connection was made
  if Aborted then
    raise EAbort.Create(SAbortError);
  if UseSSL then
  begin
    // Rather than FPC's own message, which does not say what is missing
    if not LoadOpenSSL(Err) then
      raise EInOutError.Create(Err);
    Secure := TVerifyingSSLHandler.Create;
    Secure.FTrustedFile := FTrustedFile;
    Secure.FOwner := Self;
    AHandler := Secure;
  end
  else
  begin
    Plain := TPlainHandler.Create;
    Plain.FOwner := Self;
    AHandler := Plain;
  end;
  FLock.Enter;
  try
    FActive := AHandler;
  finally
    FLock.Leave;
  end;
end;

procedure TSecureConnection.Forget(Handler: TSocketHandler);
begin
  FLock.Enter;
  try
    if FActive = Handler then
      FActive := nil;
  finally
    FLock.Leave;
  end;
end;

// The socket is still open: a handler is freed before its socket is closed,
// and Forget waits for the lock. Only reading is shut down, which wakes the
// read; writing stays open, since OpenSSL's closing write to a socket shut
// both ways would raise SIGPIPE and end the program
procedure TSecureConnection.Abort;
begin
  FLock.Enter;
  try
    FAborted := True;
    if Assigned(FActive) and Assigned(FActive.Socket) then
      EndBlockedRead(FActive.Socket.Handle);
  finally
    FLock.Leave;
  end;
end;

initialization
  InitCriticalSection(LoadLock);

finalization
  DoneCriticalSection(LoadLock);

end.
