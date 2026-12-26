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

// Keeping a host's access key: in the file, and in the system's own store.
// The user's own keyring or Keychain is never touched: on Linux libsecret
// keeps secrets in a file for the test, with the session's keyring out of
// reach, and on macOS the test makes a keychain of its own.
unit Sloper.Tests.KeyStore;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Net.KeyStore, Sloper.Net.SystemStore, Sloper.Tests.TestCase;

type
  TTestKeyStore = class(TOSTestCase)
  private
    FFolder: string;
    procedure CheckKey(const Msg, Origin, Expected: string);
    // What the system's store itself answers for HOST
    procedure CheckStoreAnswer(const Msg: string; Expected: TStoreAnswer);
    // The file's text; '' without one
    function FileText: string;
    // Turns the system's store to one of the test's own; False when this system has none
    function UseOwnSystemStore: boolean;
    procedure LeaveOwnSystemStore;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNoKey;
    procedure TestSaveReadDelete;
    procedure TestKeysKeptByHost;
    procedure TestFileIsPrivate;
    procedure TestFileKeptWhole;
    procedure TestBrokenFile;
    procedure TestCannotSave;
    // Before the other two: libsecret keeps the first store it opens for as
    // long as the program runs, and remembers no store it could not reach
    procedure TestNoKeyringRunning;
    procedure TestSystemStore;
    procedure TestSystemStoreTakesOver;
    procedure TestBrokenFileWithSystemStore;
    procedure TestClosedFileWithSystemStore;
  end;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF}{$IFDEF LINUX} dynlibs, {$ENDIF}{$IFDEF DARWIN} process, {$ENDIF} Sloper.Core.JSON;

const
  HOST = 'https://example.com';
  OTHER_HOST = 'https://other.example:8443';
  // With what a shell, JSON and the Keychain's tool would each trip on
  AWKWARD_KEY = 'key-"quoted"\slash/$HOME''+=~`!';

{$IFDEF LINUX}
type
  TSetEnvironment = function(Name, Value: pansichar; Overwrite: longint): longint; cdecl;
  TUnsetEnvironment = procedure(Name: pansichar); cdecl;

const
  BUS_VARIABLE = 'DBUS_SESSION_BUS_ADDRESS';
  BACKEND_VARIABLE = 'SECRET_BACKEND';
  BACKEND_PATH_VARIABLE = 'SECRET_FILE_TEST_PATH';
  BACKEND_PASSWORD_VARIABLE = 'SECRET_FILE_TEST_PASSWORD';

// The C library's environment, which libsecret reads; FPC keeps its own. An
// empty Value takes the name out.
procedure SetCEnvironment(const Name, Value: string);
var
  Glib: TLibHandle;
  SetIt: TSetEnvironment;
  UnsetIt: TUnsetEnvironment;
begin
  Glib := LoadLibrary('libglib-2.0.so.0');
  if Glib = NilHandle then
    Exit;
  Pointer(SetIt) := GetProcedureAddress(Glib, 'g_setenv');
  Pointer(UnsetIt) := GetProcedureAddress(Glib, 'g_unsetenv');
  if Value <> '' then
    SetIt(pansichar(Name), pansichar(Value), 1)
  else
    UnsetIt(pansichar(Name));
end;
{$ENDIF}

{$IFDEF DARWIN}
procedure RunSecurityTool(const Arguments: array of string);
var
  Output: string;
begin
  if not RunCommand('/usr/bin/security', Arguments, Output) then
    raise Exception.Create('security ' + Arguments[0] + ' failed: ' + Output);
end;
{$ENDIF}

procedure TTestKeyStore.SetUp;
begin
  inherited SetUp;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-key-store-test-' + IntToStr(GetProcessID)]);
  ForceDirectories(FFolder);
  UseHostKeyFolder(FFolder);
end;

procedure TTestKeyStore.TearDown;
var
  Found: TSearchRec;
begin
  UseHostKeyFolder('');
  if FindFirst(ConcatPaths([FFolder, '*']), faAnyFile, Found) = 0 then
  try
    repeat
      if Found.Attr and faDirectory = 0 then
        DeleteFile(ConcatPaths([FFolder, Found.Name]));
    until FindNext(Found) <> 0;
  finally
    FindClose(Found);
  end;
  RemoveDir(FFolder);
  inherited TearDown;
end;

function TTestKeyStore.UseOwnSystemStore: boolean;
  {$IFDEF DARWIN}
const
  PASSWORD = 'test';
var
  Path: string;
  {$ENDIF}
begin
  Result := False;
  {$IFDEF LINUX}
  SetCEnvironment(BUS_VARIABLE, 'unix:path=' + ConcatPaths([FFolder, 'no-bus']));
  SetCEnvironment(BACKEND_VARIABLE, 'file');
  SetCEnvironment(BACKEND_PATH_VARIABLE, ConcatPaths([FFolder, 'test.keyring']));
  SetCEnvironment(BACKEND_PASSWORD_VARIABLE, 'test');
  Result := True;
  {$ENDIF}
  {$IFDEF DARWIN}
  Path := ConcatPaths([FFolder, 'test.keychain-db']);
  RunSecurityTool(['create-keychain', '-p', PASSWORD, Path]);
  RunSecurityTool(['unlock-keychain', '-p', PASSWORD, Path]);
  UseKeychainFile(Path);
  Result := True;
  {$ENDIF}
  UseHostKeyFolder(FFolder, Result);
end;

procedure TTestKeyStore.LeaveOwnSystemStore;
begin
  UseHostKeyFolder(FFolder);
  {$IFDEF LINUX}
  SetCEnvironment(BUS_VARIABLE, GetEnvironmentVariable(BUS_VARIABLE));
  SetCEnvironment(BACKEND_VARIABLE, '');
  SetCEnvironment(BACKEND_PATH_VARIABLE, '');
  SetCEnvironment(BACKEND_PASSWORD_VARIABLE, '');
  {$ENDIF}
  {$IFDEF DARWIN}
  UseKeychainFile('');
  RunSecurityTool(['delete-keychain', ConcatPaths([FFolder, 'test.keychain-db'])]);
  {$ENDIF}
end;

procedure TTestKeyStore.CheckKey(const Msg, Origin, Expected: string);
var
  Key, Err: string;
begin
  AssertTrue(Msg + ': ' + Err, ReadHostKey(Origin, Key, Err));
  AssertEquals(Msg, Expected, Key);
end;

procedure TTestKeyStore.CheckStoreAnswer(const Msg: string; Expected: TStoreAnswer);
var
  Key, Err, ExpectedName, ActualName: string;
begin
  WriteStr(ActualName, ReadSystemKey(HOST, Key, Err));
  WriteStr(ExpectedName, Expected);
  AssertEquals(Msg + ' (' + Err + ')', ExpectedName, ActualName);
end;

function TTestKeyStore.FileText: string;
var
  Err: string;
begin
  if not FileExists(HostKeyFile) or not ReadTextFile(HostKeyFile, Result, Err) then
    Result := '';
end;

procedure TTestKeyStore.TestNoKey;
var
  Err: string;
begin
  CheckKey('None yet', HOST, '');
  AssertTrue('Deleting none is no error', DeleteHostKey(HOST, Err));
  AssertFalse('No file made', FileExists(HostKeyFile));
end;

procedure TTestKeyStore.TestSaveReadDelete;
var
  Err: string;
begin
  AssertTrue(Err, SaveHostKey(HOST, 'first', Err));
  AssertTrue(Err, SaveHostKey(HOST, AWKWARD_KEY, Err));
  CheckKey('The last saved', HOST, AWKWARD_KEY);
  AssertTrue(Err, DeleteHostKey(HOST, Err));
  CheckKey('Deleted', HOST, '');
  AssertFalse('No empty file left', FileExists(HostKeyFile));
end;

procedure TTestKeyStore.TestKeysKeptByHost;
var
  Err: string;
begin
  AssertTrue(Err, SaveHostKey(HOST, 'one', Err));
  CheckKey('Not another host''s', OTHER_HOST, '');
  AssertTrue(Err, SaveHostKey(OTHER_HOST, 'two', Err));
  AssertTrue(Err, DeleteHostKey(HOST, Err));
  CheckKey('The other stays', OTHER_HOST, 'two');
end;

procedure TTestKeyStore.TestFileIsPrivate;
var
  Err: string;
  {$IFDEF UNIX}
  Info: TStat;
  {$ENDIF}
begin
  AssertTrue(Err, SaveHostKey(HOST, 'plain-to-see', Err));
  {$IFDEF UNIX}
  AssertEquals(0, fpStat(HostKeyFile, Info));
  AssertEquals('The user''s only', &600, Info.st_mode and &777);
  {$ENDIF}
  {$IFDEF WINDOWS}
  AssertTrue('In the file', FileText <> '');
  AssertEquals('Encrypted', 0, Pos('plain-to-see', FileText));
  {$ENDIF}
end;

// A save that cannot finish leaves the keys as they were
procedure TTestKeyStore.TestFileKeptWhole;
var
  Err: string;
begin
  AssertTrue(Err, SaveHostKey(HOST, 'one', Err));
  AssertTrue(Err, SaveHostKey(OTHER_HOST, 'two', Err));
  AssertFalse('No new file left', FileExists(HostKeyFile + '.new'));
  // Left by a program that ended half way
  AssertTrue(Err, WriteTextFile(HostKeyFile + '.new', '{', Err));
  AssertTrue(Err, SaveHostKey(HOST, 'three', Err));
  CheckKey('Saved', HOST, 'three');
  CheckKey('Kept', OTHER_HOST, 'two');
end;

procedure TTestKeyStore.TestBrokenFile;
var
  Key, Err: string;
begin
  AssertTrue(Err, WriteTextFile(HostKeyFile, 'secret-text not JSON', Err));
  AssertFalse('Not read', ReadHostKey(HOST, Key, Err));
  AssertEquals('No key', '', Key);
  AssertTrue('Said so', Err <> '');
  AssertEquals('The file''s text is not in the message', 0, Pos('secret-text', Err));
  AssertTrue('Signing in again mends it: ' + Err, SaveHostKey(HOST, 'new', Err));
  CheckKey('Mended', HOST, 'new');
  AssertTrue(Err, WriteTextFile(HostKeyFile, 'secret-text not JSON', Err));
  AssertTrue('Signing out clears it: ' + Err, DeleteHostKey(HOST, Err));
  AssertFalse('No text left', FileExists(HostKeyFile));
end;

procedure TTestKeyStore.TestCannotSave;
var
  Err: string;
begin
  // A file where the folder should be
  AssertTrue(Err, WriteTextFile(ConcatPaths([FFolder, 'taken']), '', Err));
  UseHostKeyFolder(ConcatPaths([FFolder, 'taken']));
  AssertFalse('Not saved', SaveHostKey(HOST, 'secret-key', Err));
  AssertTrue('Said so', Err <> '');
  AssertEquals('The key is not in the message', 0, Pos('secret-key', Err));
end;

procedure TTestKeyStore.TestSystemStore;
var
  Key, Err: string;
begin
  if not UseOwnSystemStore then
    Exit;
  try
    // A Linux without libsecret has only the file
    if ReadSystemKey(HOST, Key, Err) = saNoStore then
    begin
      Ignore('No system store: ' + Err);
      Exit;
    end;
    CheckStoreAnswer('None yet', saMissing);
    AssertTrue(Err, SaveHostKey(HOST, 'first', Err));
    AssertTrue(Err, SaveHostKey(HOST, AWKWARD_KEY, Err));
    AssertFalse('Not in a file of ours', FileExists(HostKeyFile));
    CheckKey('The last saved', HOST, AWKWARD_KEY);
    CheckKey('Not another host''s', OTHER_HOST, '');
    AssertTrue(Err, DeleteHostKey(HOST, Err));
    CheckKey('Deleted', HOST, '');
    CheckStoreAnswer('Out of the store', saMissing);
    AssertTrue('None to clear', ClearSystemKey(HOST, Err) = saMissing);
    AssertTrue('Deleting none is no error: ' + Err, DeleteHostKey(HOST, Err));
  finally
    LeaveOwnSystemStore;
  end;
end;

// A key in the file, from when there was no store, does not hide a newer one
procedure TTestKeyStore.TestSystemStoreTakesOver;
var
  Key, Err: string;
begin
  AssertTrue(Err, SaveHostKey(HOST, 'old', Err));
  if not UseOwnSystemStore then
    Exit;
  try
    if ReadSystemKey(HOST, Key, Err) = saNoStore then
    begin
      Ignore('No system store: ' + Err);
      Exit;
    end;
    CheckKey('The file''s until then', HOST, 'old');
    AssertTrue(Err, SaveHostKey(HOST, 'new', Err));
    CheckKey('The new one', HOST, 'new');
    AssertEquals('Out of the file', '', FileText);
    AssertTrue(Err, DeleteHostKey(HOST, Err));
    CheckKey('None left', HOST, '');
  finally
    LeaveOwnSystemStore;
  end;
end;

// The file is only for what the store would not take, so a damaged one stops nothing
procedure TTestKeyStore.TestBrokenFileWithSystemStore;
var
  Key, Err: string;
begin
  if not UseOwnSystemStore then
    Exit;
  try
    if ReadSystemKey(HOST, Key, Err) = saNoStore then
    begin
      Ignore('No system store: ' + Err);
      Exit;
    end;
    AssertTrue(Err, WriteTextFile(HostKeyFile, 'not JSON', Err));
    AssertFalse('It may have had the key', ReadHostKey(HOST, Key, Err));
    AssertTrue('Kept: ' + Err, SaveHostKey(HOST, 'new', Err));
    AssertFalse('The damaged file goes', FileExists(HostKeyFile));
    AssertTrue(Err, WriteTextFile(HostKeyFile, 'not JSON', Err));
    CheckKey('The store''s', HOST, 'new');
    AssertTrue(Err, DeleteHostKey(HOST, Err));
    CheckKey('None left', HOST, '');
  finally
    LeaveOwnSystemStore;
  end;
end;

// Not kept is said, so the key is not left in the store either
procedure TTestKeyStore.TestClosedFileWithSystemStore;
{$IFDEF UNIX}
var
  Key, Err: string;
begin
  if fpGetEUid = 0 then
  begin
    Ignore('Nothing is closed to root');
    Exit;
  end;
  if not UseOwnSystemStore then
    Exit;
  try
    if ReadSystemKey(HOST, Key, Err) = saNoStore then
    begin
      Ignore('No system store: ' + Err);
      Exit;
    end;
    AssertTrue(Err, WriteTextFile(HostKeyFile, '{}', Err));
    AssertEquals(0, fpChmod(HostKeyFile, 0));
    AssertFalse('Not kept', SaveHostKey(HOST, 'new', Err));
    CheckStoreAnswer('Nor in the store', saMissing);
  finally
    LeaveOwnSystemStore;
  end;
end;
{$ELSE}
begin
  Ignore('Only the file keeps keys on Windows');
end;
{$ENDIF}

// libsecret without a session bus to reach a keyring on: the file is used,
// and the user is not told of a failure
procedure TTestKeyStore.TestNoKeyringRunning;
{$IFDEF LINUX}
var
  Err: string;
{$ENDIF}
begin
  {$IFDEF LINUX}
  UseHostKeyFolder(FFolder, True);
  SetCEnvironment(BUS_VARIABLE, 'unix:path=' + ConcatPaths([FFolder, 'no-bus']));
  try
    CheckStoreAnswer('No store', saNoStore);
    CheckKey('None yet', HOST, '');
    AssertTrue(Err, SaveHostKey(HOST, 'kept', Err));
    AssertTrue('In the file', FileExists(HostKeyFile));
    CheckKey('Kept', HOST, 'kept');
    AssertTrue(Err, DeleteHostKey(HOST, Err));
    CheckKey('Deleted', HOST, '');
  finally
    LeaveOwnSystemStore;
  end;
  {$ENDIF}
end;

initialization
  RegisterTest(TTestKeyStore);

end.
