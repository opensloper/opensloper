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

// The files each app opened or saved last, for File → Open Recent. They are
// kept in recent-files.json in the state folder, one list per app. The apps
// run at the same time, so every change reads the file afresh and writes it
// straight back, rather than keeping a copy that would overwrite the others'.
// A portable install keeps the files inside its own folder relative to it, so
// the list still works when the drive it is on gets another letter or mount
// point. A file kept in a host's cloud storage is listed by where it is there.
// No LCL dependency.
unit Sloper.Core.RecentFiles;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

type
  TRecentList = (rlPatterns, rlMeasurements, rlLayouts, rlDrapes);

const
  MAX_RECENT_FILES = 10;

type
  TRecentFile = record
    // On this computer the full path, else the path in the cloud storage of
    // User at Host, an origin; Storage is what the host calls it
    Path: string;
    Host, User, Storage: string;
  end;

  TRecentFileArray = array of TRecentFile;

  TRecentFiles = class
  private
    FLists: array[TRecentList] of TRecentFileArray;
    FNewerVersion: boolean;
    FBase: string;
    function GetFiles(List: TRecentList): TRecentFileArray;
  public
    procedure Clear;
    // Puts Recent first, moving it up if it is already listed
    procedure Add(List: TRecentList; const Recent: TRecentFile);
    procedure Remove(List: TRecentList; const Recent: TRecentFile);
    procedure ClearList(List: TRecentList);
    function SaveToText: string;
    // On failure the lists are empty and ErrorMessage says why
    function LoadFromText(const Text: string; out ErrorMessage: string): boolean;
    // A missing file is empty lists, not an error
    function LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
    function SaveToFile(const FileName: string; out ErrorMessage: string): boolean;
    property Files[List: TRecentList]: TRecentFileArray read GetFiles;
    // The last load found a file from a newer version, which is not overwritten
    property NewerVersion: boolean read FNewerVersion;
    // Files inside this folder are saved relative to it, and read back
    // against it; '' saves full paths
    property Base: string read FBase write FBase;
  end;

// A file on this computer, by its full path
function RecentFileHere(const FileName: string): TRecentFile;
// What the menu calls Files[Index]: its name, with its folder when another
// has the same name, and its storage when it is in the cloud
function RecentCaption(const Files: TRecentFileArray; Index: integer): string;

// Read and change the list in StoreFile (TAppPaths.RecentFilesFile in the
// apps), with files inside Base kept relative to it (TAppPaths.PortableRoot).
// Recent files are a convenience, so a problem is never reported: a file that
// cannot be read is replaced, except one from a newer version.
function ReadRecentFiles(const StoreFile: string; List: TRecentList; const Base: string = ''): TRecentFileArray;
procedure RememberRecentFile(const StoreFile: string; List: TRecentList; const Recent: TRecentFile; const Base: string = '');
procedure ForgetRecentFile(const StoreFile: string; List: TRecentList; const Recent: TRecentFile; const Base: string = '');
procedure ClearRecentFiles(const StoreFile: string; List: TRecentList; const Base: string = '');

resourcestring
  rsRecentWrongFormat = 'This is not an OpenSloper recent files list';
  rsRecentNewerVersion = 'This file was made by a newer version of OpenSloper (file version %d)';
  rsRecentInFolder = '%s  (%s)';

implementation

uses
  fpjson, Sloper.Core.JSON;

const
  RECENT_FORMAT = 'opensloper-recent-files';
  RECENT_VERSION = 1;
  LIST_NAMES: array[TRecentList] of string = ('design', 'measurements', 'publish', 'drape');
  // Between the folders of a relative path in the file, on every platform
  SAVED_DELIM = '/';
  PARENT_FOLDER = '..';
  // The members of a file in cloud storage
  HOST_MEMBER = 'host';
  USER_MEMBER = 'user';
  PATH_MEMBER = 'path';
  STORAGE_MEMBER = 'storage';

function RecentFileHere(const FileName: string): TRecentFile;
begin
  Result := Default(TRecentFile);
  Result.Path := ExpandFileName(FileName);
end;

function RecentCaption(const Files: TRecentFileArray; Index: integer): string;
var
  Other: integer;
  Folder, Place: string;
  Recent: TRecentFile;
begin
  Recent := Files[Index];
  Result := ExtractFileName(Recent.Path);
  Place := Recent.Storage;
  for Other := 0 to High(Files) do
    if (Other <> Index) and SameFileName(ExtractFileName(Files[Other].Path), Result) then
    begin
      Folder := ExtractFileDir(Recent.Path);
      if (Recent.Host <> '') and (Folder <> '') then
        Place := Place + SAVED_DELIM + Folder
      else if Recent.Host = '' then
        Place := Folder;
      Break;
    end;
  if Place <> '' then
    Result := Format(rsRecentInFolder, [Result, Place]);
end;

function SameRecent(const First, Second: TRecentFile): boolean;
begin
  if First.Host = '' then
    Result := (Second.Host = '') and SameFileName(First.Path, Second.Path)
  else
    Result := (First.Host = Second.Host) and (First.User = Second.User) and (First.Path = Second.Path);
end;

// FileName relative to Base when it is inside it, else as it is
function SavedName(const Base, FileName: string): string;
var
  Relative: string;
begin
  if Base = '' then
    Exit(FileName);
  Relative := ExtractRelativePath(IncludeTrailingPathDelimiter(ExpandFileName(Base)), FileName);
  // Elsewhere: above Base, or on another drive
  if (Relative = '') or (Copy(Relative, 1, Length(PARENT_FOLDER)) = PARENT_FOLDER) or (ExtractFileDrive(Relative) <> '') or
    (Relative[1] = PathDelim) then
    Exit(FileName);
  Result := StringReplace(Relative, PathDelim, SAVED_DELIM, [rfReplaceAll]);
end;

// A name as saved, as a full path
function LoadedName(const Base, Saved: string): string;
var
  Name: string;
begin
  Name := Saved;
  DoDirSeparators(Name);
  if (Base <> '') and (ExtractFileDrive(Name) = '') and ((Name = '') or (Name[1] <> PathDelim)) then
    Result := ExpandFileName(ConcatPaths([Base, Name]))
  else
    Result := Name;
end;

function TRecentFiles.GetFiles(List: TRecentList): TRecentFileArray;
begin
  Result := Copy(FLists[List]);
end;

procedure TRecentFiles.Clear;
var
  List: TRecentList;
begin
  for List := Low(TRecentList) to High(TRecentList) do
    FLists[List] := nil;
  FNewerVersion := False;
end;

procedure TRecentFiles.Add(List: TRecentList; const Recent: TRecentFile);
begin
  if Recent.Path = '' then
    Exit;
  Remove(List, Recent);
  Insert(Recent, FLists[List], 0);
  if Length(FLists[List]) > MAX_RECENT_FILES then
    SetLength(FLists[List], MAX_RECENT_FILES);
end;

procedure TRecentFiles.Remove(List: TRecentList; const Recent: TRecentFile);
var
  Index: integer;
begin
  for Index := High(FLists[List]) downto 0 do
    if SameRecent(FLists[List][Index], Recent) then
      Delete(FLists[List], Index, 1);
end;

procedure TRecentFiles.ClearList(List: TRecentList);
begin
  FLists[List] := nil;
end;

// Freed by the caller, as part of what it is added to
function SavedCloudFile(const Recent: TRecentFile): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add(HOST_MEMBER, Recent.Host);
  Result.Add(USER_MEMBER, Recent.User);
  Result.Add(PATH_MEMBER, Recent.Path);
  Result.Add(STORAGE_MEMBER, Recent.Storage);
end;

// False for what is neither kind of file
function LoadedFile(const Base: string; Saved: TJSONData; out Recent: TRecentFile): boolean;
begin
  Recent := Default(TRecentFile);
  if Saved.JSONType = jtString then
  begin
    Result := Saved.AsString <> '';
    if Result then
      Recent := RecentFileHere(LoadedName(Base, Saved.AsString));
    Exit;
  end;
  Result := (Saved is TJSONObject) and GetJSONString(TJSONObject(Saved), HOST_MEMBER, Recent.Host) and
    GetJSONString(TJSONObject(Saved), USER_MEMBER, Recent.User) and GetJSONString(TJSONObject(Saved), PATH_MEMBER, Recent.Path) and
    GetJSONString(TJSONObject(Saved), STORAGE_MEMBER, Recent.Storage) and (Recent.Host <> '') and (Recent.Path <> '');
end;

function TRecentFiles.SaveToText: string;
var
  Obj: TJSONObject;
  Names: TJSONArray;
  List: TRecentList;
  Recent: TRecentFile;
begin
  Obj := TJSONObject.Create;
  try
    Obj.Add('format', RECENT_FORMAT);
    Obj.Add('version', RECENT_VERSION);
    for List := Low(TRecentList) to High(TRecentList) do
    begin
      Names := TJSONArray.Create;
      Obj.Add(LIST_NAMES[List], Names);
      for Recent in FLists[List] do
        if Recent.Host = '' then
          Names.Add(SavedName(FBase, Recent.Path))
        else
          Names.Add(SavedCloudFile(Recent));
    end;
    Result := JSONToText(Obj);
  finally
    FreeAndNil(Obj);
  end;
end;

function TRecentFiles.LoadFromText(const Text: string; out ErrorMessage: string): boolean;
var
  Obj: TJSONObject;
  Names: TJSONData;
  TextValue: string;
  Version, Index: integer;
  List: TRecentList;
  Recent: TRecentFile;
begin
  Clear;
  if not ParseJSONObject(Text, Obj, ErrorMessage) then
    Exit(False);
  try
    if not GetJSONString(Obj, 'format', TextValue) or (TextValue <> RECENT_FORMAT) or not GetJSONInteger(Obj, 'version', Version) then
    begin
      ErrorMessage := rsRecentWrongFormat;
      Exit(False);
    end;
    if Version > RECENT_VERSION then
    begin
      FNewerVersion := True;
      ErrorMessage := Format(rsRecentNewerVersion, [Version]);
      Exit(False);
    end;
    // Read oldest first, so Add keeps the order and drops repeats and blanks
    for List := Low(TRecentList) to High(TRecentList) do
    begin
      Names := Obj.Find(LIST_NAMES[List]);
      if Names is TJSONArray then
        for Index := TJSONArray(Names).Count - 1 downto 0 do
          if LoadedFile(FBase, TJSONArray(Names)[Index], Recent) then
            Add(List, Recent);
    end;
    Result := True;
  finally
    FreeAndNil(Obj);
  end;
end;

function TRecentFiles.LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Clear;
  ErrorMessage := '';
  if not FileExists(FileName) then
    Exit(True);
  if not ReadTextFile(FileName, Text, ErrorMessage) then
    Exit(False);
  Result := LoadFromText(Text, ErrorMessage);
end;

function TRecentFiles.SaveToFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Folder: string;
begin
  Folder := ExtractFileDir(FileName);
  if (Folder <> '') and not ForceDirectories(Folder) then
  begin
    ErrorMessage := Format('%s: %s', [Folder, SysErrorMessage(GetLastOSError)]);
    Exit(False);
  end;
  Result := WriteTextFileAtomic(FileName, SaveToText, ErrorMessage);
end;

function ReadRecentFiles(const StoreFile: string; List: TRecentList; const Base: string): TRecentFileArray;
var
  Recent: TRecentFiles;
  Reason: string;
begin
  Recent := TRecentFiles.Create;
  try
    Recent.Base := Base;
    Recent.LoadFromFile(StoreFile, Reason);
    Result := Recent.Files[List];
  finally
    FreeAndNil(Recent);
  end;
end;

type
  TRecentChange = (rcRemember, rcForget, rcClear);

procedure ChangeRecentFiles(const StoreFile: string; List: TRecentList; Change: TRecentChange; const Changed: TRecentFile;
  const Base: string);
var
  Recent: TRecentFiles;
  Reason: string;
begin
  Recent := TRecentFiles.Create;
  try
    Recent.Base := Base;
    // Unreadable lists start again, which loses nothing that matters
    Recent.LoadFromFile(StoreFile, Reason);
    if Recent.NewerVersion then
      Exit;
    case Change of
      rcRemember: Recent.Add(List, Changed);
      rcForget: Recent.Remove(List, Changed);
      rcClear: Recent.ClearList(List);
    end;
    Recent.SaveToFile(StoreFile, Reason);
  finally
    FreeAndNil(Recent);
  end;
end;

procedure RememberRecentFile(const StoreFile: string; List: TRecentList; const Recent: TRecentFile; const Base: string);
begin
  ChangeRecentFiles(StoreFile, List, rcRemember, Recent, Base);
end;

procedure ForgetRecentFile(const StoreFile: string; List: TRecentList; const Recent: TRecentFile; const Base: string);
begin
  ChangeRecentFiles(StoreFile, List, rcForget, Recent, Base);
end;

procedure ClearRecentFiles(const StoreFile: string; List: TRecentList; const Base: string);
begin
  ChangeRecentFiles(StoreFile, List, rcClear, Default(TRecentFile), Base);
end;

end.
