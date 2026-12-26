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

// The working copies of cloud files: each cloud file open in an app is also a
// file in the apps' cache folder, so what reads files by path works on it
// unchanged. A copy is written only with text the cloud has, so it never holds
// the only copy of any work, and the folder can go at any time. The design is
// in documents/design/web-version.md (Cloud files in the desktop apps, The
// working copy). It asks the network for nothing. No LCL dependency.
unit Sloper.Net.CloudFiles;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, SyncObjs;

type
  // Whose file it is, and where in their storage
  TCloudHome = record
    // As HostOrigin gives it
    Origin: string;
    User: string;
    Path: string;
  end;

  // A window's hold on the working copies, which stay while any window of any
  // app has one. The system lets it go if the app crashes.
  TCloudFiles = class
  private
    FLock: TCriticalSection;
    FHold: THandle;
  public
    constructor Create;
    // Releases
    destructor Destroy; override;
    // Done also when held already. Without another hold, deletes first what a
    // crash left.
    function Hold(out ErrorMessage: string): boolean;
    // When it was the last, deletes the working copies
    procedure Release;
    // Keeps Text, which the cloud has as Version of the file, holding first.
    // LocalFile is its path here.
    function Write(const Home: TCloudHome; const Text, Version: string; out LocalFile, ErrorMessage: string): boolean;
    // For a file the cloud no longer has; nothing when it is not here
    procedure Remove(const Home: TCloudHome);
  end;

function CloudHome(const Origin, User, Path: string): TCloudHome;
// The folder of the working copies, which may not be there
function CloudFolder: string;
// For tests: in place of the user's; '' goes back to it
procedure UseCloudFolder(const Folder: string);
// Deletes what a crash left, when no window holds it. For an app's start.
procedure CleanCloudFolder;
// Whether Path is in the folder of the working copies, where only this unit
// keeps files
function InCloudFolder(const Path: string): boolean;
// Where the copy of a cloud file goes; '' when that cannot be told
function CloudLocalFile(const Home: TCloudHome): string;
// The cloud file LocalFile is the copy of; False for any other file
function FindCloudHome(const LocalFile: string; out Home: TCloudHome): boolean;
// The version of the cloud file LocalFile is the copy of, when Text is that
// version's text. '' when it is not, as when another window has written it
// since Text was read, or another program changed it: read it again.
function CloudVersion(const LocalFile, Text: string): string;
// Whether a cloud path can be a path here; False with the reason, as for CON
// on Windows
function CanKeepHere(const Path: string; out ErrorMessage: string): boolean;
// The same by the rules of Windows, or of the other systems
function IsLocalPath(const Path: string; WindowsRules: boolean): boolean;
// SHA-256 as hex
function TextHash(const Text: string; out Hash, ErrorMessage: string): boolean;

resourcestring
  rsCloudFilesBusy = 'Another OpenSloper window is using the folder of cloud files. Try again.';
  rsCloudFilesName = 'This computer cannot hold a file named %s. Rename it on the host''s own pages.';
  rsCloudFilesSameName = '%s and %s differ only in ways this computer does not tell apart. Rename one on the host''s own pages.';

implementation

uses
  fpjson, {$IFDEF UNIX} BaseUnix, {$ENDIF} Sloper.Core.AppPaths, Sloper.Core.JSON, Sloper.Net.Https, Sloper.Net.Storage, Sloper.Net.PrivateFiles;

const
  CLOUD_FOLDER_NAME = 'cloud';
  // Beside the folder, as it stays when the folder goes
  LOCK_SUFFIX = '.lock';
  LIST_SUFFIX = '.json';
  // Hex digits of an account's folder: 128 bits, and short, as a path on
  // Windows may be at most 260 characters
  ACCOUNT_ID_LENGTH = 32;
  // How long another window may take over its writing or deleting; ms
  LOCK_WAIT_MS = 5000;
  LOCK_RETRY_MS = 20;
  // Of one part of a path: most disks take 255, and a file is written under a
  // longer name first; bytes
  NAME_MAX_BYTES = 250;
  WINDOWS_BAD_LETTERS = ['<', '>', '"', '|', '?', '*'];
  // Devices, in any folder and with any extension
  WINDOWS_DEVICES: array[0..3] of string = ('CON', 'PRN', 'AUX', 'NUL');
  // With a digit from 1 to 9
  WINDOWS_PORTS: array[0..1] of string = ('COM', 'LPT');
  {$IFDEF UNIX}
  PRIVATE_FILE_MODE = &600;
  // Closed in a program this one starts; not in FPC's BaseUnix
  CLOSE_ON_EXEC = 1;
  {$ENDIF}

type
  TKeptFile = record
    Path, Version, Hash: string;
  end;

  // One account's list of working copies, in a file beside its folder. Locked
  // from Create to Destroy, as another window may be writing.
  TKeptList = class
  private
    FRoot, FId: string;
    FOrigin, FUser: string;
    FFiles: array of TKeptFile;
    FGuard: THandle;
    function ListFile: string;
    function IndexOf(const Path: string): integer;
  public
    constructor Create(const ARoot, AId: string);
    destructor Destroy; override;
    // False when another window kept it too long
    function Locked: boolean;
    function LocalFile(const Path: string): string;
    // The entry of a file here, however its path is written; -1 when none
    function IndexOfLocal(const Path: string): integer;
    function Save(out ErrorMessage: string): boolean;
    procedure Keep(const Path, Version, Hash: string);
    procedure Drop(Index: integer);
  end;

var
  FolderOverride: string;

function CloudFolder: string;
begin
  Result := FolderOverride;
  if Result = '' then
    Result := ConcatPaths([TAppPaths.CacheDir, CLOUD_FOLDER_NAME]);
end;

procedure UseCloudFolder(const Folder: string);
begin
  FolderOverride := Folder;
end;

function CloudHome(const Origin, User, Path: string): TCloudHome;
begin
  Result.Origin := Origin;
  Result.User := User;
  Result.Path := Path;
end;

function TextHash(const Text: string; out Hash, ErrorMessage: string): boolean;
var
  Digest: rawbytestring;
  Index: integer;
begin
  Hash := '';
  Result := Sha256(Text, Digest, ErrorMessage);
  for Index := 1 to Length(Digest) do
    Hash := Hash + LowerCase(IntToHex(Ord(Digest[Index]), 2));
end;

function AccountId(const Home: TCloudHome; out Id, ErrorMessage: string): boolean;
begin
  Result := TextHash(Home.Origin + #10 + Home.User, Id, ErrorMessage);
  SetLength(Id, ACCOUNT_ID_LENGTH);
end;

// Opens the lock file at Path, shared or alone; feInvalidHandle when another
// has it. FileOpen's share modes are a lock on every system, let go when the
// file is closed or the program ends.
function TryLock(const Path: string; Alone: boolean): THandle;
  {$IFDEF UNIX}
var
  Made: cint;
begin
  Made := fpOpen(Path, O_RDONLY or O_CREAT, PRIVATE_FILE_MODE);
  if Made >= 0 then
    fpClose(Made);
  {$ELSE}
var
  Made: THandle;
begin
  if not FileExists(Path) then
  begin
    Made := FileCreate(Path);
    if Made <> THandle(feInvalidHandle) then
      FileClose(Made);
  end;
  {$ENDIF}
  if Alone then
    Result := FileOpen(Path, fmOpenRead or fmShareExclusive)
  else
    Result := FileOpen(Path, fmOpenRead or fmShareDenyWrite);
  {$IFDEF UNIX}
  // Else a program the app starts, as Blender, would have the lock too, and
  // keep it once the app has closed
  if Result <> THandle(feInvalidHandle) then
    fpFcntl(Result, F_SETFD, CLOSE_ON_EXEC);
  {$ENDIF}
end;

function WaitLock(const Path: string; Alone: boolean): THandle;
var
  Started: QWord;
begin
  Started := GetTickCount64;
  Result := TryLock(Path, Alone);
  while (Result = THandle(feInvalidHandle)) and (GetTickCount64 - Started < LOCK_WAIT_MS) do
  begin
    Sleep(LOCK_RETRY_MS);
    Result := TryLock(Path, Alone);
  end;
end;

procedure CleanCloudFolder;
var
  Alone: THandle;
begin
  // Never makes anything for a user with no cloud files
  if not DirectoryExists(CloudFolder) then
    Exit;
  Alone := TryLock(CloudFolder + LOCK_SUFFIX, True);
  if Alone = THandle(feInvalidHandle) then
    Exit;
  try
    DeleteTree(CloudFolder);
  finally
    FileClose(Alone);
  end;
end;

{ TKeptList }

constructor TKeptList.Create(const ARoot, AId: string);
var
  Text, Err: string;
  Root, Item: TJSONObject;
  Listed: TJSONData;
  Kept: TKeptFile;
  Index: integer;
begin
  inherited Create;
  FRoot := ARoot;
  FId := AId;
  FGuard := WaitLock(ListFile + LOCK_SUFFIX, True);
  if not Locked or not FileExists(ListFile) or not ReadTextFile(ListFile, Text, Err) or not ParseJSONObject(Text, Root, Err) then
    Exit;
  try
    GetJSONString(Root, 'host', FOrigin);
    GetJSONString(Root, 'user', FUser);
    // A list, as an object's names are cut at 255 bytes when read
    Listed := Root.Find('files');
    if not (Listed is TJSONArray) then
      Exit;
    for Index := 0 to Listed.Count - 1 do
    begin
      if not (Listed.Items[Index] is TJSONObject) then
        Continue;
      Item := TJSONObject(Listed.Items[Index]);
      if GetJSONString(Item, 'path', Kept.Path) and GetJSONString(Item, 'version', Kept.Version) and
        GetJSONString(Item, 'sha256', Kept.Hash) then
        Keep(Kept.Path, Kept.Version, Kept.Hash);
    end;
  finally
    FreeAndNil(Root);
  end;
end;

destructor TKeptList.Destroy;
begin
  if Locked then
    FileClose(FGuard);
  inherited Destroy;
end;

function TKeptList.Locked: boolean;
begin
  Result := FGuard <> THandle(feInvalidHandle);
end;

function TKeptList.ListFile: string;
begin
  Result := ConcatPaths([FRoot, FId + LIST_SUFFIX]);
end;

function TKeptList.LocalFile(const Path: string): string;
begin
  Result := ConcatPaths([FRoot, FId, SetDirSeparators(Path)]);
end;

function TKeptList.IndexOf(const Path: string): integer;
begin
  for Result := 0 to High(FFiles) do
    if FFiles[Result].Path = Path then
      Exit;
  Result := -1;
end;

function TKeptList.IndexOfLocal(const Path: string): integer;
begin
  for Result := 0 to High(FFiles) do
    if LocalFile(FFiles[Result].Path) = Path then
      Exit;
  for Result := 0 to High(FFiles) do
    if IsSameFile(LocalFile(FFiles[Result].Path), Path) then
      Exit;
  Result := -1;
end;

procedure TKeptList.Keep(const Path, Version, Hash: string);
var
  Index: integer;
begin
  Index := IndexOf(Path);
  if Index < 0 then
  begin
    Index := Length(FFiles);
    SetLength(FFiles, Index + 1);
  end;
  FFiles[Index].Path := Path;
  FFiles[Index].Version := Version;
  FFiles[Index].Hash := Hash;
end;

procedure TKeptList.Drop(Index: integer);
begin
  Delete(FFiles, Index, 1);
end;

function TKeptList.Save(out ErrorMessage: string): boolean;
var
  Root: TJSONObject;
  Listed: TJSONArray;
  Kept: TKeptFile;
begin
  Root := TJSONObject.Create(['host', FOrigin, 'user', FUser]);
  try
    Listed := TJSONArray.Create;
    Root.Add('files', Listed);
    for Kept in FFiles do
      Listed.Add(TJSONObject.Create(['path', Kept.Path, 'version', Kept.Version, 'sha256', Kept.Hash]));
    Result := WritePrivateFile(ListFile, JSONToText(Root), ErrorMessage);
  finally
    FreeAndNil(Root);
  end;
end;

{ TCloudFiles }

constructor TCloudFiles.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FHold := THandle(feInvalidHandle);
end;

destructor TCloudFiles.Destroy;
begin
  Release;
  FreeAndNil(FLock);
  inherited Destroy;
end;

function TCloudFiles.Hold(out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  FLock.Enter;
  try
    if FHold <> THandle(feInvalidHandle) then
      Exit(True);
    CleanCloudFolder;
    ForceDirectories(ExtractFileDir(CloudFolder));
    FHold := WaitLock(CloudFolder + LOCK_SUFFIX, False);
    Result := FHold <> THandle(feInvalidHandle);
    if not Result then
      ErrorMessage := rsCloudFilesBusy
    else if not MakePrivateFolder(CloudFolder, ErrorMessage) then
    begin
      FileClose(FHold);
      FHold := THandle(feInvalidHandle);
      Result := False;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TCloudFiles.Release;
begin
  FLock.Enter;
  try
    if FHold = THandle(feInvalidHandle) then
      Exit;
    FileClose(FHold);
    FHold := THandle(feInvalidHandle);
    CleanCloudFolder;
  finally
    FLock.Leave;
  end;
end;

function CloudLocalFile(const Home: TCloudHome): string;
var
  Id, Err: string;
begin
  Result := '';
  if AccountId(Home, Id, Err) then
    Result := ConcatPaths([CloudFolder, Id, SetDirSeparators(Home.Path)]);
end;

// The folders of Path below Root, each made or checked in turn, so none is a
// link that leads elsewhere
function MakeFolders(const Root, Id, Path: string; out ErrorMessage: string): boolean;
var
  Folder: string;
  Parts: TStringArray;
  Index: integer;
begin
  Folder := ConcatPaths([Root, Id]);
  Result := MakePrivateFolder(Folder, ErrorMessage);
  Parts := Path.Split(['/']);
  for Index := 0 to High(Parts) - 1 do
  begin
    Folder := ConcatPaths([Folder, Parts[Index]]);
    Result := Result and MakePrivateFolder(Folder, ErrorMessage);
  end;
end;

function TCloudFiles.Write(const Home: TCloudHome; const Text, Version: string; out LocalFile, ErrorMessage: string): boolean;
var
  List: TKeptList;
  Id, Hash, Before, Err: string;
  Other: integer;
begin
  LocalFile := '';
  Result := False;
  if not IsStoragePath(Home.Path) then
    ErrorMessage := Format(rsStorageBadPath, [Home.Path])
  else
    Result := CanKeepHere(Home.Path, ErrorMessage) and TextHash(Text, Hash, ErrorMessage) and
      AccountId(Home, Id, ErrorMessage) and Hold(ErrorMessage);
  if not Result then
    Exit;
  Result := False;
  List := TKeptList.Create(CloudFolder, Id);
  try
    if not List.Locked then
    begin
      ErrorMessage := rsCloudFilesBusy;
      Exit;
    end;
    List.FOrigin := Home.Origin;
    List.FUser := Home.User;
    LocalFile := List.LocalFile(Home.Path);
    Other := List.IndexOfLocal(LocalFile);
    if (Other >= 0) and (List.FFiles[Other].Path <> Home.Path) then
    begin
      ErrorMessage := Format(rsCloudFilesSameName, [Home.Path, List.FFiles[Other].Path]);
      Exit;
    end;
    if not MakeFolders(CloudFolder, Id, Home.Path, ErrorMessage) then
      Exit;
    // Left alone when it has the text, so no window takes it as changed
    if not FileExists(LocalFile) or not ReadTextFile(LocalFile, Before, Err) or (Before <> Text) then
      if not WritePrivateFile(LocalFile, Text, ErrorMessage) then
        Exit;
    // Last: a crash between the two leaves a hash that is not the text's,
    // which has no version, and never a wrong one
    List.Keep(Home.Path, Version, Hash);
    Result := List.Save(ErrorMessage);
  finally
    FreeAndNil(List);
  end;
end;

procedure TCloudFiles.Remove(const Home: TCloudHome);
var
  List: TKeptList;
  Id, Err: string;
  Index: integer;
begin
  if not DirectoryExists(CloudFolder) or not AccountId(Home, Id, Err) or not Hold(Err) then
    Exit;
  List := TKeptList.Create(CloudFolder, Id);
  try
    Index := List.IndexOf(Home.Path);
    if not List.Locked or (Index < 0) then
      Exit;
    DeleteFile(List.LocalFile(Home.Path));
    List.Drop(Index);
    List.Save(Err);
  finally
    FreeAndNil(List);
  end;
end;

// The folder just below the working copies' that Path is in; '' when it is
// not there. Up from Path, so another way of writing it is known too.
function AccountFolderOf(const Path: string): string;
var
  Folder, Above, Root: string;
begin
  Root := CloudFolder;
  Folder := ExpandFileName(Path);
  Above := ExtractFileDir(Folder);
  while (Above <> '') and (Above <> Folder) do
  begin
    if (Above = Root) or IsSameFile(Above, Root) then
      Exit(ExtractFileName(Folder));
    Folder := Above;
    Above := ExtractFileDir(Folder);
  end;
  Result := '';
end;

function InCloudFolder(const Path: string): boolean;
begin
  Result := (AccountFolderOf(Path) <> '') or IsSameFile(Path, CloudFolder);
end;

// Calls for the list LocalFile is in, if any; the caller frees it
function ListOf(const LocalFile: string; out Index: integer): TKeptList;
var
  Id: string;
begin
  Result := nil;
  Index := -1;
  Id := AccountFolderOf(LocalFile);
  if (Id = '') or not FileExists(ConcatPaths([CloudFolder, Id + LIST_SUFFIX])) then
    Exit;
  Result := TKeptList.Create(CloudFolder, Id);
  if Result.Locked then
    Index := Result.IndexOfLocal(ExpandFileName(LocalFile));
  if Index < 0 then
    FreeAndNil(Result);
end;

function FindCloudHome(const LocalFile: string; out Home: TCloudHome): boolean;
var
  List: TKeptList;
  Index: integer;
begin
  Home := Default(TCloudHome);
  List := ListOf(LocalFile, Index);
  Result := Assigned(List);
  if Result then
  try
    Home := CloudHome(List.FOrigin, List.FUser, List.FFiles[Index].Path);
  finally
    FreeAndNil(List);
  end;
end;

function CloudVersion(const LocalFile, Text: string): string;
var
  List: TKeptList;
  Index: integer;
  Hash, Err: string;
begin
  Result := '';
  if not TextHash(Text, Hash, Err) then
    Exit;
  List := ListOf(LocalFile, Index);
  if Assigned(List) then
  try
    if List.FFiles[Index].Hash = Hash then
      Result := List.FFiles[Index].Version;
  finally
    FreeAndNil(List);
  end;
end;

// A part of a path Windows keeps for a device, as CON or com1.txt
function IsDeviceName(const Part: string): boolean;
var
  Stem, Name: string;
begin
  Stem := UpperCase(TrimRight(Part.Split(['.'])[0]));
  for Name in WINDOWS_DEVICES do
    if Stem = Name then
      Exit(True);
  for Name in WINDOWS_PORTS do
    if (Length(Stem) = Length(Name) + 1) and Stem.StartsWith(Name) and (Stem[Length(Stem)] in ['1'..'9']) then
      Exit(True);
  Result := False;
end;

function IsLocalPath(const Path: string; WindowsRules: boolean): boolean;
var
  Part: string;
  Letter: char;
begin
  Result := IsStoragePath(Path);
  if not Result then
    Exit;
  for Part in Path.Split(['/']) do
  begin
    if Length(Part) > NAME_MAX_BYTES then
      Exit(False);
    if not WindowsRules then
      Continue;
    if (Part[Length(Part)] in ['.', ' ']) or IsDeviceName(Part) then
      Exit(False);
    for Letter in Part do
      if Letter in WINDOWS_BAD_LETTERS then
        Exit(False);
  end;
end;

function CanKeepHere(const Path: string; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  Result := IsLocalPath(Path, {$IFDEF WINDOWS} True {$ELSE} False {$ENDIF});
  if not Result then
    ErrorMessage := Format(rsCloudFilesName, [Path]);
end;

end.
