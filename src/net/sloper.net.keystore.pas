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

// Where a host's access key is kept, for all the apps: in the system's own
// store (Sloper.Net.SystemStore), else in a file of its own in the config
// folder that only the user can read. On Windows the file always holds it,
// encrypted for the user. Run from a stick (portable.ini), the apps leave
// nothing on the computer, so then too the file holds it. Never in settings.json, which is plain. Keys are
// kept by their host's origin, so one is never sent to another host. Calls may
// wait for the user to unlock the store, so an app makes them on a thread. No
// LCL dependency.
unit Sloper.Net.KeyStore;

{$mode ObjFPC}{$H+}

interface

// Origin is a host's, as HostOrigin gives it. True with Key '' when none is
// kept; False with the reason when a store could not be read, as when it
// stays locked.
function ReadHostKey(const Origin: string; out Key, ErrorMessage: string): boolean;
// In place of the host's key kept before, if any
function SaveHostKey(const Origin, Key: string; out ErrorMessage: string): boolean;
// Done also when none is kept
function DeleteHostKey(const Origin: string; out ErrorMessage: string): boolean;
// The file's path
function HostKeyFile: string;
// For tests: keys are kept in the file in Folder and never in the system's
// store, unless WithSystemStore; '' goes back to the user's
procedure UseHostKeyFolder(const Folder: string; WithSystemStore: boolean = False);

resourcestring
  rsKeyStoreRead = 'The sign-in kept on this computer could not be read: %s';
  rsKeyStoreSave = 'The sign-in could not be kept on this computer: %s';
  rsKeyStoreDelete = 'The sign-in could not be removed from this computer: %s';

implementation

uses
  SysUtils, fpjson, {$IFDEF UNIX} BaseUnix, {$ENDIF} Sloper.Core.AppPaths, Sloper.Core.JSON, Sloper.Net.SystemStore;

const
  HOST_KEY_FILE_NAME = 'host-keys';
  {$IFDEF UNIX}
  NEW_FILE_SUFFIX = '.new';
  PRIVATE_FILE_MODE = &600;
  {$ENDIF}

var
  FolderOverride: string;
  SystemStoreInTests: boolean;

function HostKeyFile: string;
var
  Folder: string;
begin
  Folder := FolderOverride;
  if Folder = '' then
    Folder := TAppPaths.ConfigDir;
  Result := ConcatPaths([Folder, HOST_KEY_FILE_NAME]);
end;

procedure UseHostKeyFolder(const Folder: string; WithSystemStore: boolean);
begin
  FolderOverride := Folder;
  SystemStoreInTests := WithSystemStore;
end;

function UsesSystemStore: boolean;
begin
  if FolderOverride <> '' then
    Result := SystemStoreInTests
  else
    Result := not TAppPaths.IsPortable;
end;

// The file's keys by origin; empty when there is no file
function ReadKeys(out Keys: TJSONObject; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  ErrorMessage := '';
  Keys := nil;
  if not FileExists(HostKeyFile) then
  begin
    Keys := TJSONObject.Create;
    Exit(True);
  end;
  Result := ReadTextFile(HostKeyFile, Text, ErrorMessage) and ParseJSONObject(Text, Keys, ErrorMessage);
end;

// Through a new file and a rename, so it is never half written; the new file
// is the user's only from the start
function WritePrivateFile(const Path, Text: string; out ErrorMessage: string): boolean;
{$IFDEF UNIX}
var
  NewPath: string;
  Handle: cint;
  Written: boolean;
begin
  ErrorMessage := '';
  NewPath := Path + NEW_FILE_SUFFIX;
  // Left by a program that ended half way
  DeleteFile(NewPath);
  Handle := fpOpen(NewPath, O_WRONLY or O_CREAT or O_EXCL, PRIVATE_FILE_MODE);
  Result := Handle >= 0;
  if Result then
  begin
    Written := fpWrite(Handle, Text[1], Length(Text)) = Length(Text);
    Result := (fpClose(Handle) = 0) and Written and (fpRename(NewPath, Path) = 0);
  end;
  if not Result then
  begin
    ErrorMessage := Format(rsFileWrite, [Path, SysErrorMessage(fpGetErrno)]);
    DeleteFile(NewPath);
  end;
end;
  {$ELSE}
begin
  Result := WriteTextFileAtomic(Path, Text, ErrorMessage);
end;
{$ENDIF}

function WriteKeys(Keys: TJSONObject; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  if Keys.Count > 0 then
  begin
    ForceDirectories(ExtractFileDir(HostKeyFile));
    Exit(WritePrivateFile(HostKeyFile, JSONToText(Keys), ErrorMessage));
  end;
  Result := not FileExists(HostKeyFile) or DeleteFile(HostKeyFile);
  if not Result then
    ErrorMessage := Format(rsFileWrite, [HostKeyFile, SysErrorMessage(GetLastOSError)]);
end;

function SaveInFile(const Origin, Key: string; out ErrorMessage: string): boolean;
var
  Keys: TJSONObject;
  Kept: string;
begin
  Kept := Key;
  {$IFDEF WINDOWS}
  if not ProtectText(Key, Kept, ErrorMessage) then
    Exit(False);
  {$ENDIF}
  // A file that cannot be read holds nothing worth keeping
  if not ReadKeys(Keys, ErrorMessage) then
    Keys := TJSONObject.Create;
  try
    Keys.Strings[Origin] := Kept;
    Result := WriteKeys(Keys, ErrorMessage);
  finally
    FreeAndNil(Keys);
  end;
end;

// Found says whether the file had one
function DeleteFromFile(const Origin: string; out Found: boolean; out ErrorMessage: string): boolean;
var
  Keys: TJSONObject;
begin
  Found := False;
  if not ReadKeys(Keys, ErrorMessage) then
    Exit(False);
  try
    Found := Assigned(Keys.Find(Origin));
    if Found then
      Keys.Delete(Origin);
    Result := not Found or WriteKeys(Keys, ErrorMessage);
  finally
    FreeAndNil(Keys);
  end;
end;

// The file first: a key is there only when the system's store would not take
// it, and that store may still have an older one
function ReadHostKey(const Origin: string; out Key, ErrorMessage: string): boolean;
var
  Keys: TJSONObject;
  Kept: string;
begin
  Key := '';
  Result := ReadKeys(Keys, ErrorMessage);
  if Result then
  try
    if GetJSONString(Keys, Origin, Kept) then
    begin
      {$IFDEF WINDOWS}
      Result := UnprotectText(Kept, Key, ErrorMessage);
      {$ELSE}
      Key := Kept;
      {$ENDIF}
    end;
  finally
    FreeAndNil(Keys);
  end;
  if Result and (Key = '') and UsesSystemStore then
    Result := ReadSystemKey(Origin, Key, ErrorMessage) <> saFailed;
  if Result then
    ErrorMessage := ''
  else
    ErrorMessage := Format(rsKeyStoreRead, [ErrorMessage]);
end;

function SaveHostKey(const Origin, Key: string; out ErrorMessage: string): boolean;
var
  Found: boolean;
begin
  if UsesSystemStore and (StoreSystemKey(Origin, Key, ErrorMessage) = saDone) then
    // One left in the file would be read first
    Result := DeleteFromFile(Origin, Found, ErrorMessage)
  else
    Result := SaveInFile(Origin, Key, ErrorMessage);
  if not Result then
    ErrorMessage := Format(rsKeyStoreSave, [ErrorMessage]);
end;

function DeleteHostKey(const Origin: string; out ErrorMessage: string): boolean;
var
  Found: boolean;
  Err: string;
begin
  Result := DeleteFromFile(Origin, Found, ErrorMessage);
  // The key in use was the file's when it had one, so then an older one the
  // system's store would not give up is no failure
  if UsesSystemStore and (ClearSystemKey(Origin, Err) = saFailed) and Result and not Found then
  begin
    Result := False;
    ErrorMessage := Err;
  end;
  if Result then
    ErrorMessage := ''
  else
    ErrorMessage := Format(rsKeyStoreDelete, [ErrorMessage]);
end;

end.
