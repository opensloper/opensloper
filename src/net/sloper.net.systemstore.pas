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

// The system's own store for a host's access key: libsecret on Linux, for the
// keyrings of GNOME, KDE and others, and the Keychain on macOS. Windows has
// none to look things up in; there DPAPI encrypts what a file keeps, for the
// user signed in to Windows. Sloper.Net.KeyStore chooses between them. A
// call may wait for the user, as the system asks to unlock the store, so an
// app makes it on a thread. No LCL dependency.
unit Sloper.Net.SystemStore;

{$mode ObjFPC}{$H+}

interface

type
  TStoreAnswer = (
    saDone,
    // The store has no key for the host
    saMissing,
    // This system has no store, or none is running
    saNoStore,
    // The store is there but refused, as when it stays locked
    saFailed
    );

// Origin is a host's, as HostOrigin gives it
function StoreSystemKey(const Origin, Key: string; out ErrorMessage: string): TStoreAnswer;
function ReadSystemKey(const Origin: string; out Key, ErrorMessage: string): TStoreAnswer;
function ClearSystemKey(const Origin: string; out ErrorMessage: string): TStoreAnswer;

{$IFDEF DARWIN}
// For tests: a keychain file of their own; '' goes back to the user's
procedure UseKeychainFile(const Path: string);
{$ENDIF}
{$IFDEF WINDOWS}
// Encrypted for this Windows user, in base64, and back; False with the reason
function ProtectText(const Text: string; out Hidden, ErrorMessage: string): boolean;
function UnprotectText(const Hidden: string; out Text, ErrorMessage: string): boolean;
{$ENDIF}

implementation

uses
  SysUtils
  {$IFDEF LINUX}, Math, ctypes, dynlibs {$ENDIF}
  {$IFDEF DARWIN}, Classes, process {$ENDIF}
  {$IFDEF WINDOWS}, Windows, base64 {$ENDIF};

{$IFDEF LINUX}
const
  SECRET_LIBRARY = 'libsecret-1.so.0';
  GLIB_LIBRARY = 'libglib-2.0.so.0';
  SCHEMA_NAME = 'com.opensloper.HostKey';
  HOST_ATTRIBUTE = 'host';
  KEY_LABEL = 'OpenSloper: ';
  SCHEMA_ATTRIBUTES = 32;
  SCHEMA_RESERVED = 7;
  // GLib's error domains and codes that mean there is no store to ask: no
  // session bus, or nothing on it that keeps secrets
  DBUS_ERRORS = 'g-dbus-error-quark';
  DBUS_SERVICE_UNKNOWN = 2;
  DBUS_NAME_HAS_NO_OWNER = 3;
  IO_ERRORS = 'g-io-error-quark';
  IO_CANCELLED = 19;
  IO_TIMED_OUT = 24;

type
  {$PACKRECORDS C}
  TSecretSchemaAttribute = record
    Name: pansichar;
    // SECRET_SCHEMA_ATTRIBUTE_STRING is 0
    Kind: cint;
  end;

  TSecretSchema = record
    Name: pansichar;
    Flags: cint;
    Attributes: array[0..SCHEMA_ATTRIBUTES - 1] of TSecretSchemaAttribute;
    Reserved: cint;
    ReservedPointers: array[0..SCHEMA_RESERVED - 1] of Pointer;
  end;

  TGError = record
    Domain: cuint32;
    Code: cint;
    Message: pansichar;
  end;
  {$PACKRECORDS DEFAULT}
  PGError = ^TGError;

  // libsecret's calls that take a table, as FPC cannot call the ones with a
  // variable number of arguments through a pointer
  TSecretLibrary = record
    HashTableNew: function(Hash, Equal: Pointer): Pointer; cdecl;
    HashTableInsert: function(Table, Key, Value: Pointer): cint; cdecl;
    HashTableUnref: procedure(Table: Pointer); cdecl;
    ErrorFree: procedure(Error: PGError); cdecl;
    QuarkToString: function(Quark: cuint32): pansichar; cdecl;
    StringHash, StringEqual: Pointer;
    Store: function(Schema: Pointer; Attributes: Pointer; Collection, ItemLabel, Password: pansichar; Cancellable: Pointer;
      Error: Pointer): cint; cdecl;
    Lookup: function(Schema: Pointer; Attributes: Pointer; Cancellable: Pointer; Error: Pointer): pansichar; cdecl;
    Clear: function(Schema: Pointer; Attributes: Pointer; Cancellable: Pointer; Error: Pointer): cint; cdecl;
    PasswordFree: procedure(Password: pansichar); cdecl;
  end;

  TSecretCall = (scStore, scLookup, scClear);

var
  LoadLock: TRTLCriticalSection;
  LoadTried, Loaded: boolean;
  Secrets: TSecretLibrary;

// Loaded once and kept: GLib cannot be unloaded
function LoadSecrets: boolean;
var
  Glib, Secret: TLibHandle;

  function Find(Handle: TLibHandle; const Name: string; out Address: Pointer): boolean;
  begin
    Address := GetProcedureAddress(Handle, Name);
    Result := Assigned(Address);
  end;

begin
  EnterCriticalSection(LoadLock);
  try
    if not LoadTried then
    begin
      LoadTried := True;
      Glib := LoadLibrary(GLIB_LIBRARY);
      Secret := LoadLibrary(SECRET_LIBRARY);
      Loaded := (Glib <> NilHandle) and (Secret <> NilHandle) and Find(Glib, 'g_hash_table_new', Pointer(Secrets.HashTableNew)) and
        Find(Glib, 'g_hash_table_insert', Pointer(Secrets.HashTableInsert)) and
        Find(Glib, 'g_hash_table_unref', Pointer(Secrets.HashTableUnref)) and
        Find(Glib, 'g_error_free', Pointer(Secrets.ErrorFree)) and
        Find(Glib, 'g_quark_to_string', Pointer(Secrets.QuarkToString)) and
        Find(Glib, 'g_str_hash', Secrets.StringHash) and Find(Glib, 'g_str_equal', Secrets.StringEqual) and
        Find(Secret, 'secret_password_storev_sync', Pointer(Secrets.Store)) and
        Find(Secret, 'secret_password_lookupv_sync', Pointer(Secrets.Lookup)) and
        Find(Secret, 'secret_password_clearv_sync', Pointer(Secrets.Clear)) and
        Find(Secret, 'secret_password_free', Pointer(Secrets.PasswordFree));
    end;
    Result := Loaded;
  finally
    LeaveCriticalSection(LoadLock);
  end;
end;

function IsNoStore(const Error: TGError): boolean;
var
  Domain: string;
begin
  Domain := Secrets.QuarkToString(Error.Domain);
  Result := (Domain = DBUS_ERRORS) and (Error.Code in [DBUS_SERVICE_UNKNOWN, DBUS_NAME_HAS_NO_OWNER]) or
    (Domain = IO_ERRORS) and not (Error.Code in [IO_CANCELLED, IO_TIMED_OUT]);
end;

function CallSecrets(Call: TSecretCall; const Origin: string; var Key: string; out ErrorMessage: string): TStoreAnswer;
var
  Schema: TSecretSchema;
  Attributes: Pointer;
  Error: PGError;
  Found: pansichar;
  Mask: TFPUExceptionMask;
  Done: boolean;
begin
  ErrorMessage := '';
  if not LoadSecrets then
    Exit(saNoStore);
  Schema := Default(TSecretSchema);
  Schema.Name := SCHEMA_NAME;
  Schema.Attributes[0].Name := HOST_ATTRIBUTE;
  Error := nil;
  Done := False;
  // C code expects floating point errors to give infinities, not signals
  Mask := SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);
  Attributes := Secrets.HashTableNew(Secrets.StringHash, Secrets.StringEqual);
  try
    Secrets.HashTableInsert(Attributes, pansichar(HOST_ATTRIBUTE), pansichar(Origin));
    case Call of
      scStore: Done := Secrets.Store(@Schema, Attributes, nil, pansichar(KEY_LABEL + Origin), pansichar(Key), nil, @Error) <> 0;
      scLookup:
      begin
        Found := Secrets.Lookup(@Schema, Attributes, nil, @Error);
        Done := Assigned(Found);
        if Done then
        begin
          Key := Found;
          Secrets.PasswordFree(Found);
        end;
      end;
      scClear: Done := Secrets.Clear(@Schema, Attributes, nil, @Error) <> 0;
    end;
    if Assigned(Error) then
    begin
      ErrorMessage := Error^.Message;
      if IsNoStore(Error^) then
        Result := saNoStore
      else
        Result := saFailed;
      Secrets.ErrorFree(Error);
    end
    else if Done then
      Result := saDone
    else
      Result := saMissing;
  finally
    Secrets.HashTableUnref(Attributes);
    SetExceptionMask(Mask);
  end;
end;

function StoreSystemKey(const Origin, Key: string; out ErrorMessage: string): TStoreAnswer;
var
  Given: string;
begin
  Given := Key;
  Result := CallSecrets(scStore, Origin, Given, ErrorMessage);
end;

function ReadSystemKey(const Origin: string; out Key, ErrorMessage: string): TStoreAnswer;
begin
  Key := '';
  Result := CallSecrets(scLookup, Origin, Key, ErrorMessage);
end;

function ClearSystemKey(const Origin: string; out ErrorMessage: string): TStoreAnswer;
var
  Unused: string;
begin
  Unused := '';
  Result := CallSecrets(scClear, Origin, Unused, ErrorMessage);
end;
{$ENDIF}

{$IFDEF DARWIN}
// Through the system's security tool, which the Keychain then takes to be the
// one asking. Items made by the apps themselves are tied to each program's
// signature, and the downloads are signed ad hoc, so macOS would ask the user
// again for each app and after every update.
const
  SECURITY_TOOL = '/usr/bin/security';
  KEYCHAIN_SERVICE = 'OpenSloper';
  // errSecItemNotFound, as the tool's exit code
  EXIT_NOT_FOUND = 44;
  // The tool cuts a command line longer than 4096 into two
  COMMAND_LIMIT = 4000;
  WAIT_STEP_MS = 5;

var
  KeychainFile: string;

procedure UseKeychainFile(const Path: string);
begin
  KeychainFile := Path;
end;

// Input goes to the tool, which is not on its command line, where any program could read it
function RunSecurity(const Arguments: array of string; const Input: string; out Output, ErrorMessage: string): integer;
var
  Tool: TProcess;
  Argument: string;

  function ReadAll(Source: TStream): string;
  var
    Buffer: array[0..1023] of byte;
    Count: integer;
    Part: string;
  begin
    Result := '';
    repeat
      Count := Source.Read(Buffer, SizeOf(Buffer));
      if Count > 0 then
      begin
        SetString(Part, pansichar(@Buffer[0]), Count);
        Result := Result + Part;
      end;
    until Count <= 0;
    Result := Trim(Result);
  end;

begin
  Output := '';
  ErrorMessage := '';
  Tool := TProcess.Create(nil);
  try
    try
      Tool.Executable := SECURITY_TOOL;
      for Argument in Arguments do
        Tool.Parameters.Add(Argument);
      if KeychainFile <> '' then
        if Input = '' then
          Tool.Parameters.Add(KeychainFile);
      Tool.Options := [poUsePipes];
      Tool.Execute;
      if Input <> '' then
        Tool.Input.WriteBuffer(Input[1], Length(Input));
      Tool.CloseInput;
      // Both are a line or two, far less than a pipe holds
      Output := ReadAll(Tool.Output);
      ErrorMessage := ReadAll(Tool.Stderr);
      // Not WaitOnExit: ExitCode is wrong after it (documents/known-issues.md)
      while Tool.Running do
        Sleep(WAIT_STEP_MS);
      Result := Tool.ExitCode;
    except
      on Failure: Exception do
      begin
        ErrorMessage := Failure.Message;
        Result := -1;
      end;
    end;
  finally
    FreeAndNil(Tool);
  end;
end;

function AnswerFor(ExitCode: integer): TStoreAnswer;
begin
  case ExitCode of
    0: Result := saDone;
    EXIT_NOT_FOUND: Result := saMissing;
    else
      Result := saFailed;
  end;
end;

function StoreSystemKey(const Origin, Key: string; out ErrorMessage: string): TStoreAnswer;
var
  Command, Hex, Output, Stored: string;
  Letter: char;
begin
  Hex := '';
  for Letter in Key do
    Hex := Hex + IntToHex(Ord(Letter), 2);
  Command := Format('add-generic-password -U -s "%s" -a "%s" -X %s', [KEYCHAIN_SERVICE, Origin, Hex]);
  if KeychainFile <> '' then
    Command := Command + ' "' + KeychainFile + '"';
  ErrorMessage := '';
  if Length(Command) > COMMAND_LIMIT then
    Exit(saNoStore);
  Result := AnswerFor(RunSecurity(['-i'], Command + LineEnding, Output, ErrorMessage));
  // Taking commands from its input, the tool does not always say one failed
  if (Result = saDone) and ((ReadSystemKey(Origin, Stored, Output) <> saDone) or (Stored <> Key)) then
    Result := saFailed;
end;

function ReadSystemKey(const Origin: string; out Key, ErrorMessage: string): TStoreAnswer;
begin
  Result := AnswerFor(RunSecurity(['find-generic-password', '-s', KEYCHAIN_SERVICE, '-a', Origin, '-w'], '', Key, ErrorMessage));
  if Result <> saDone then
    Key := '';
end;

function ClearSystemKey(const Origin: string; out ErrorMessage: string): TStoreAnswer;
var
  Output: string;
begin
  Result := AnswerFor(RunSecurity(['delete-generic-password', '-s', KEYCHAIN_SERVICE, '-a', Origin], '', Output, ErrorMessage));
end;
{$ENDIF}

{$IF NOT DEFINED(LINUX) AND NOT DEFINED(DARWIN)}
function StoreSystemKey(const Origin, Key: string; out ErrorMessage: string): TStoreAnswer;
begin
  ErrorMessage := '';
  Result := saNoStore;
end;

function ReadSystemKey(const Origin: string; out Key, ErrorMessage: string): TStoreAnswer;
begin
  Key := '';
  ErrorMessage := '';
  Result := saNoStore;
end;

function ClearSystemKey(const Origin: string; out ErrorMessage: string): TStoreAnswer;
begin
  ErrorMessage := '';
  Result := saNoStore;
end;
{$ENDIF}

{$IFDEF WINDOWS}
const
  // CRYPTPROTECT_UI_FORBIDDEN: fail rather than ask
  NO_PROMPT = 1;

type
  TDataBlob = record
    Size: DWORD;
    Data: pansichar;
  end;

function CryptProtectData(const Input: TDataBlob; Description: pwidechar; Entropy, Reserved, Prompt: Pointer; Flags: DWORD;
  out Output: TDataBlob): longbool; stdcall; external 'crypt32.dll' name 'CryptProtectData';
function CryptUnprotectData(const Input: TDataBlob; Description, Entropy, Reserved, Prompt: Pointer; Flags: DWORD;
  out Output: TDataBlob): longbool; stdcall; external 'crypt32.dll' name 'CryptUnprotectData';

// Copies what Windows allocated, and frees it
function TakeBlob(const Blob: TDataBlob): rawbytestring;
begin
  SetString(Result, Blob.Data, Blob.Size);
  LocalFree(HLOCAL(Blob.Data));
end;

function ProtectText(const Text: string; out Hidden, ErrorMessage: string): boolean;
var
  Input, Output: TDataBlob;
begin
  Hidden := '';
  ErrorMessage := '';
  Input.Size := Length(Text);
  Input.Data := pansichar(Text);
  Result := CryptProtectData(Input, nil, nil, nil, nil, NO_PROMPT, Output);
  if Result then
    Hidden := EncodeStringBase64(TakeBlob(Output))
  else
    ErrorMessage := SysErrorMessage(GetLastOSError);
end;

function UnprotectText(const Hidden: string; out Text, ErrorMessage: string): boolean;
var
  Input, Output: TDataBlob;
  Bytes: rawbytestring;
begin
  Text := '';
  ErrorMessage := '';
  try
    Bytes := DecodeStringBase64(Hidden);
  except
    // Not base64: the file was changed by hand
    on Failure: Exception do
    begin
      ErrorMessage := Failure.Message;
      Exit(False);
    end;
  end;
  Input.Size := Length(Bytes);
  Input.Data := pansichar(Bytes);
  Result := CryptUnprotectData(Input, nil, nil, nil, nil, NO_PROMPT, Output);
  if Result then
    Text := TakeBlob(Output)
  else
    ErrorMessage := SysErrorMessage(GetLastOSError);
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  InitCriticalSection(LoadLock);

finalization
  DoneCriticalSection(LoadLock);
{$ENDIF}

end.
