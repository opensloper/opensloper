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

// The backups the desktop apps keep: work not saved yet, to offer after a
// crash, and earlier versions of the files a save replaces. The design is in
// documents/design/backups.md. Nothing here writes to the user's own files.
// No LCL dependency.
unit Sloper.Core.Backups;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

type
  TBackupApp = (baDesign, baMeasurements, baPublish, baDrape);

  // A file the work uses that would be gone after a crash
  TBackupFile = record
    Path: string;
    // In the cloud; '' for a file held only in memory
    Version: string;
    Text: string;
  end;
  TBackupFileArray = array of TBackupFile;

  // Where work from cloud storage came from
  TBackupCloud = record
    // An origin; '' for work not from the cloud
    Host: string;
    User, Path: string;
    // The version the work is based on
    Version: string;
    // Of each text sent to be saved whose answer has not come, with a space
    // between; '' for none
    PendingHash: string;
  end;

  TUnsavedWork = record
    // What to call it, as a file name or a new document's title
    Name: string;
    // Full path of the file it came from; '' for work never saved, or from the cloud
    FileName: string;
    // BackupHash of that file's text when it was read or last saved; '' when
    // it is only where the first save goes
    BaseHash: string;
    Cloud: TBackupCloud;
    // Local time
    Written: TDateTime;
    Text: string;
    Files: TBackupFileArray;
  end;

  TFoundWork = record
    App: TBackupApp;
    Id: string;
    // The backup, then older ones of the same work in other folders
    Paths: array of string;
    // Why it cannot be opened; '' when it can
    Problem: string;
    // Without Text and Files, which TakeOver reads. Only Written when there
    // is a Problem.
    Work: TUnsavedWork;
  end;
  TFoundWorkArray = array of TFoundWork;

  // The backup of the work in one window. While it has one it holds a lock, by
  // which the other windows know the work is open; a crash lets it go.
  TWorkBackup = class
  private
    FApp: TBackupApp;
    FId: string;
    FLock: THandle;
    // Where the backup is; more than one when an older one could not be deleted
    FPaths: array of string;
    function Hold(out ErrorMessage: string): boolean;
    procedure Release;
    function WriteIn(const Chosen, Text: string; out ErrorMessage: string): boolean;
    function GetHasBackup: boolean;
  public
    constructor Create(AnApp: TBackupApp);
    // Leaves the backup, to be offered at the next start: call Delete first
    // when the work is saved or not wanted
    destructor Destroy; override;
    // Replaces the backup, in Chosen, or in the standard folder when Chosen is
    // '' or cannot be written to. On failure the one before it stays.
    function Write(const Chosen: string; const Work: TUnsavedWork; out ErrorMessage: string): boolean;
    procedure Delete;
    // Makes Found this window's, in place of any it had, which is deleted.
    // False when another window has it, or it cannot be read.
    function TakeOver(const Found: TFoundWork; out Work: TUnsavedWork; out ErrorMessage: string): boolean;
    property HasBackup: boolean read GetHasBackup;
  end;

function StandardBackupFolder: string;
// The apps' own folder in Chosen, or the standard one for ''
function BackupFolderIn(const Chosen: string): string;
// For tests: in place of the user's; '' goes back to them
procedure UseBackupFolders(const Standard, Locks: string);
// Whether backups can be kept in Chosen, by making the apps' folder and
// writing in it; '' is the standard folder
function CheckBackupFolder(const Chosen: string; out ErrorMessage: string): boolean;
// Tells a changed text from the one before; SHA-1, as nothing secret rests on it
function BackupHash(const Text: string): string;

// The work of App that windows which crashed left on this computer, newest
// first: in the standard folder and in Chosen, when it is not ''
function FindUnsavedWork(App: TBackupApp; const Chosen: string): TFoundWorkArray;
// Whether the file Work came from has other contents now than it was based on.
// False when it is gone, or was never on this computer.
function WorkFileChanged(const Work: TUnsavedWork): boolean;
// Whether Path is on another computer, by its name: only to look at such a file
// is to call on that computer, which a backup others changed could name
function IsNetworkPath(const Path: string): boolean;
// Whether Work is in no file yet: neither its FileName nor its place in the
// cloud, which are then where its first save is offered
function WorkNeverSaved(const Work: TUnsavedWork): boolean;
// Deletes Found for good. False when another window has it.
function DiscardUnsavedWork(const Found: TFoundWork; out ErrorMessage: string): boolean;

// Call before a save writes NewText to FileName: keeps the text there now as
// an earlier version, then deletes the oldest past Count. Done also when there
// is nothing to keep: no file, the same text, or one kept already. A Count of
// 0 keeps none and deletes those there.
function KeepVersion(const Chosen, FileName, NewText: string; Count: integer; Moment: TDateTime; out ErrorMessage: string): boolean;
// The folder of FileName's earlier versions, which may not be there
function VersionFolder(const Chosen, FileName: string): string;
// The earlier versions kept, by name, oldest first
function KeptVersions(const Chosen, FileName: string): TStringArray;

// Moves the earlier versions, and work a crash left, from one chosen folder to
// another; '' is the standard one. Work open in a window stays, as its window
// moves it. What cannot be moved stays too: False, with how much and why.
function MoveBackups(const FromChosen, ToChosen: string; out ErrorMessage: string): boolean;

resourcestring
  rsBackupFolderAway = 'The folder "%s" is not there';
  rsBackupTaken = 'Another window has opened this work, or it is no longer there';
  rsBackupLock = 'The lock file "%s" could not be opened';
  rsBackupWrongFormat = 'This is not an OpenSloper backup';
  rsBackupNewerVersion = 'This backup was made by a newer version of OpenSloper (file version %d)';
  rsBackupIncomplete = 'The backup has no %s';
  // As in 'the most a backup can be is 256 MB'
  rsBackupKind = 'backup';
  rsBackupNameTaken = '"%s" is there already, with other contents';
  rsBackupNotMoved = '%d backups could not be moved from "%s": %s';

implementation

uses
  fpjson, DateUtils, sha1, Sloper.Core.AppPaths, Sloper.Core.FileLimits, Sloper.Core.JSON, Sloper.Core.PrivateFiles, Sloper.Core.Version, Sloper.Core.DrapeFile;

const
  BACKUP_FORMAT = 'opensloper-backup';
  BACKUP_VERSION = 1;
  STANDARD_FOLDER_NAME = 'backups';
  CHOSEN_FOLDER_NAME = 'opensloper-backups';
  LOCK_FOLDER_NAME = 'backup-locks';
  UNSAVED_FOLDER_NAME = 'unsaved';
  VERSIONS_FOLDER_NAME = 'versions';
  // First in a backup's file name, so an app reads only its own
  APP_NAMES: array[TBackupApp] of string = ('design', 'measurements', 'publish', 'drape');
  BACKUP_EXTENSION = '.json';
  LOCK_EXTENSION = '.lock';
  // Of the files each app saves, in their order
  APP_FILE_EXTENSIONS: array[TBackupApp] of string = (PATTERN_FILE_EXT, MEASUREMENT_FILE_EXT, '.slayout', DRAPE_EXTENSION);
  // No text's, so the file is known to be another than the work is based on
  UNKNOWN_HASH = 'unknown';
  PROBE_FILE_NAME = 'write-test';
  // Of a random ID, in hex
  ID_LENGTH = 32;
  // A document with every file it uses
  BACKUP_MAX_BYTES = 256 * 1024 * 1024;
  // Another app's start may be looking at the lock for a moment
  TAKE_OVER_WAIT_MS = 500;
  // Letters of the path's hash that tell files of one name apart
  PATH_HASH_LENGTH = 8;
  {$IFDEF WINDOWS}
  // A whole path takes 260 letters there, and the name is in it twice: as its
  // folder's and as the version's
  STEM_MAX_BYTES = 60;
  {$ELSE}
  // Most disks take 255 bytes in a name, which also holds the time
  STEM_MAX_BYTES = 180;
  {$ENDIF}
  EXTENSION_MAX_BYTES = 20;
  STAMP_FORMAT = 'yyyy-mm-dd hh-nn-ss';
  // The same, a digit for each 0
  STAMP_SHAPE = '0000-00-00 00-00-00';
  UTF8_CONTINUATION_MASK = $C0;
  UTF8_CONTINUATION = $80;

type
  // One file's earlier versions
  TVersionStore = record
    Folder, Stem, Extension: string;
  end;

  // Counts what stays behind, with the first reason
  TMoveTally = record
    Left: integer;
    Reason: string;
  end;

var
  StandardOverride, LocksOverride: string;

function StandardBackupFolder: string;
begin
  Result := StandardOverride;
  if Result = '' then
    Result := ConcatPaths([TAppPaths.DataDir, STANDARD_FOLDER_NAME]);
end;

function BackupFolderIn(const Chosen: string): string;
begin
  if Chosen = '' then
    Result := StandardBackupFolder
  else
    Result := ConcatPaths([Chosen, CHOSEN_FOLDER_NAME]);
end;

procedure UseBackupFolders(const Standard, Locks: string);
begin
  StandardOverride := Standard;
  LocksOverride := Locks;
end;

// In the state folder and never in a chosen one, which may be on a network
// disk, where locks are not dependable
function LockFolder: string;
begin
  Result := LocksOverride;
  if Result = '' then
    Result := ConcatPaths([TAppPaths.StateDir, LOCK_FOLDER_NAME]);
end;

function LockFileOf(const Id: string): string;
begin
  Result := ConcatPaths([LockFolder, Id + LOCK_EXTENSION]);
end;

function UnsavedFolder(const Chosen: string): string;
begin
  Result := ConcatPaths([BackupFolderIn(Chosen), UNSAVED_FOLDER_NAME]);
end;

// One that is there is left as it is: a disk may not take its modes, and the
// user may have put a link in its place
function MakeFolder(const Folder: string; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  Result := DirectoryExists(Folder) or MakePrivateFolder(Folder, ErrorMessage);
end;

// Makes Names, each in the one before, in the apps' folder in Chosen, which is
// not made: a disk taken out would be given a folder in its place
function MakeBackupFolder(const Chosen: string; const Names: array of string; out Folder, ErrorMessage: string): boolean;
var
  Name: string;
begin
  Folder := BackupFolderIn(Chosen);
  if Chosen = '' then
    ForceDirectories(ExtractFileDir(Folder))
  else if not DirectoryExists(Chosen) then
  begin
    ErrorMessage := Format(rsBackupFolderAway, [Chosen]);
    Exit(False);
  end;
  Result := MakeFolder(Folder, ErrorMessage);
  for Name in Names do
    if Result then
    begin
      Folder := ConcatPaths([Folder, Name]);
      Result := MakeFolder(Folder, ErrorMessage);
    end;
end;

function CheckBackupFolder(const Chosen: string; out ErrorMessage: string): boolean;
var
  Folder, Probe: string;
begin
  if not MakeBackupFolder(Chosen, [], Folder, ErrorMessage) then
    Exit(False);
  Probe := ConcatPaths([Folder, PROBE_FILE_NAME]);
  Result := WritePrivateFile(Probe, '', ErrorMessage);
  DeleteFile(Probe);
end;

function BackupHash(const Text: string): string;
begin
  Result := SHA1Print(SHA1String(Text));
end;

// Every file in Folder; none when it is not there. No link, which another user
// of a shared folder may have put there to a file of this one.
function FilesIn(const Folder: string): TStringArray;
var
  Found: TSearchRec;
begin
  Result := [];
  if FindFirst(ConcatPaths([Folder, AllFilesMask]), faAnyFile, Found) = 0 then
  try
    repeat
      if (Found.Attr and faDirectory = 0) and not IsLink(ConcatPaths([Folder, Found.Name])) then
        Insert(Found.Name, Result, Length(Result));
    until FindNext(Found) <> 0;
  finally
    FindClose(Found);
  end;
end;

{ Work not saved: its file }

function CloudToJSON(const Cloud: TBackupCloud): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('host', Cloud.Host);
  Result.Add('user', Cloud.User);
  Result.Add('path', Cloud.Path);
  Result.Add('version', Cloud.Version);
  if Cloud.PendingHash <> '' then
    Result.Add('pending', Cloud.PendingHash);
end;

function WorkToText(const Work: TUnsavedWork): string;
var
  Root, Item: TJSONObject;
  Listed: TJSONArray;
  Used: TBackupFile;
begin
  Root := TJSONObject.Create;
  try
    Root.Add('format', BACKUP_FORMAT);
    Root.Add('version', BACKUP_VERSION);
    Root.Add('name', Work.Name);
    if Work.FileName <> '' then
      Root.Add('file', Work.FileName);
    if Work.BaseHash <> '' then
      Root.Add('base', Work.BaseHash);
    if Work.Cloud.Host <> '' then
      Root.Add('cloud', CloudToJSON(Work.Cloud));
    Root.Add('written', DateToISO8601(LocalTimeToUniversal(Work.Written), True));
    Root.Add('text', Work.Text);
    if Length(Work.Files) > 0 then
    begin
      Listed := TJSONArray.Create;
      Root.Add('files', Listed);
      for Used in Work.Files do
      begin
        Item := TJSONObject.Create;
        Listed.Add(Item);
        Item.Add('path', Used.Path);
        if Used.Version <> '' then
          Item.Add('version', Used.Version);
        Item.Add('text', Used.Text);
      end;
    end;
    Result := JSONToText(Root);
  finally
    FreeAndNil(Root);
  end;
end;

function Incomplete(const Member: string; out ErrorMessage: string): boolean;
begin
  ErrorMessage := Format(rsBackupIncomplete, [Member]);
  Result := False;
end;

function CloudFromJSON(Root: TJSONObject; out Cloud: TBackupCloud; out ErrorMessage: string): boolean;
var
  Data: TJSONData;
  Item: TJSONObject;
begin
  Cloud := Default(TBackupCloud);
  Data := Root.Find('cloud');
  if not Assigned(Data) then
    Exit(True);
  if not (Data is TJSONObject) then
    Exit(Incomplete('cloud', ErrorMessage));
  Item := TJSONObject(Data);
  if not GetJSONString(Item, 'host', Cloud.Host) or not GetJSONString(Item, 'user', Cloud.User) or not
    GetJSONString(Item, 'path', Cloud.Path) or not GetJSONString(Item, 'version', Cloud.Version) then
    Exit(Incomplete('cloud', ErrorMessage));
  GetJSONString(Item, 'pending', Cloud.PendingHash);
  Result := True;
end;

function FilesFromJSON(Root: TJSONObject; out Files: TBackupFileArray; out ErrorMessage: string): boolean;
var
  Data: TJSONData;
  Item: TJSONObject;
  Index: integer;
begin
  Files := [];
  Data := Root.Find('files');
  if not Assigned(Data) then
    Exit(True);
  if not (Data is TJSONArray) then
    Exit(Incomplete('files', ErrorMessage));
  SetLength(Files, Data.Count);
  for Index := 0 to Data.Count - 1 do
  begin
    if not (Data.Items[Index] is TJSONObject) then
      Exit(Incomplete('files', ErrorMessage));
    Item := TJSONObject(Data.Items[Index]);
    if not GetJSONString(Item, 'path', Files[Index].Path) or not GetJSONString(Item, 'text', Files[Index].Text) then
      Exit(Incomplete('files', ErrorMessage));
    GetJSONString(Item, 'version', Files[Index].Version);
  end;
  Result := True;
end;

function WorkFromText(const Text: string; out Work: TUnsavedWork; out ErrorMessage: string): boolean;
var
  Root: TJSONObject;
  FormatName, Written: string;
  Version: integer;
  Moment: TDateTime;
begin
  Work := Default(TUnsavedWork);
  if not ParseJSONObject(Text, Root, ErrorMessage) then
    Exit(False);
  try
    Result := False;
    if not GetJSONString(Root, 'format', FormatName) or (FormatName <> BACKUP_FORMAT) or not GetJSONInteger(Root, 'version', Version) or (Version < 1) then
      ErrorMessage := rsBackupWrongFormat
    else if Version > BACKUP_VERSION then
      ErrorMessage := Format(rsBackupNewerVersion, [Version])
    else if not GetJSONString(Root, 'name', Work.Name) then
      Incomplete('name', ErrorMessage)
    else if not GetJSONString(Root, 'written', Written) or not TryISO8601ToDate(Written, Moment, True) then
      Incomplete('written', ErrorMessage)
    else if not GetJSONString(Root, 'text', Work.Text) then
      Incomplete('text', ErrorMessage)
    else
      Result := CloudFromJSON(Root, Work.Cloud, ErrorMessage) and FilesFromJSON(Root, Work.Files, ErrorMessage);
    if not Result then
      Exit;
    Work.Written := UniversalTimeToLocal(Moment);
    GetJSONString(Root, 'file', Work.FileName);
    GetJSONString(Root, 'base', Work.BaseHash);
  finally
    FreeAndNil(Root);
  end;
end;

// In a shared folder others may have changed the backup, to name any file as the
// one it came from. One this app would not have made is asked about before a
// save replaces it, whatever the backup says; nothing of the work is lost.
procedure DistrustOtherKind(App: TBackupApp; var Work: TUnsavedWork);
begin
  if (Work.FileName = '') or SameText(ExtractFileExt(Work.FileName), APP_FILE_EXTENSIONS[App]) then
    Exit;
  if Work.BaseHash <> '' then
    Work.BaseHash := UNKNOWN_HASH;
  // Its base text: with none, every difference is asked about
  if App = baMeasurements then
    Work.Files := [];
end;

function ReadWork(App: TBackupApp; const Path: string; out Work: TUnsavedWork; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Work := Default(TUnsavedWork);
  Result := ReadTextFileWithin(Path, BACKUP_MAX_BYTES, rsBackupKind, Text, ErrorMessage) and WorkFromText(Text, Work, ErrorMessage);
  if Result then
    DistrustOtherKind(App, Work);
end;

{ Work not saved: finding it }

function NewBackupId: string;
var
  Guid: TGUID;
begin
  CreateGUID(Guid);
  Result := LowerCase(StringReplace(Copy(GUIDToString(Guid), 2, 36), '-', '', [rfReplaceAll]));
end;

function BackupFileName(App: TBackupApp; const Id: string): string;
begin
  Result := APP_NAMES[App] + '-' + Id + BACKUP_EXTENSION;
end;

// The ID in a name BackupFileName gives; False for any other file. It becomes
// part of a path, so only hex digits pass.
function IdInFileName(App: TBackupApp; const Name: string; out Id: string): boolean;
var
  Letter: char;
begin
  Id := Copy(Name, Length(APP_NAMES[App]) + 2, ID_LENGTH);
  Result := (Length(Id) = ID_LENGTH) and (Name = BackupFileName(App, Id));
  for Letter in Id do
    Result := Result and (Letter in ['0'..'9', 'a'..'f']);
end;

// Whether a window of this computer made it and has gone. No lock file is
// another computer's work, in a folder they share. The lock is shared, so two
// apps looking at once both see it.
function LeftByCrash(const Id: string): boolean;
var
  Lock: THandle;
begin
  if not FileExists(LockFileOf(Id)) then
    Exit(False);
  Lock := TryLockFile(LockFileOf(Id), False);
  Result := Lock <> THandle(feInvalidHandle);
  if Result then
    FileClose(Lock);
end;

function ReadFound(App: TBackupApp; const Id, Path: string): TFoundWork;
begin
  Result := Default(TFoundWork);
  Result.App := App;
  Result.Id := Id;
  Insert(Path, Result.Paths, 0);
  if ReadWork(App, Path, Result.Work, Result.Problem) then
  begin
    Result.Work.Text := '';
    Result.Work.Files := [];
  end
  else
  begin
    Result.Work := Default(TUnsavedWork);
    FileAge(Path, Result.Work.Written);
  end;
end;

// The same work may be in both folders, when the chosen one was away for a
// while: the newer is offered, one that can be read before one that cannot
procedure JoinFound(var Known: TFoundWork; const Found: TFoundWork);
begin
  if (Found.Problem = '') and ((Known.Problem <> '') or (Found.Work.Written > Known.Work.Written)) then
  begin
    Known.Work := Found.Work;
    Known.Problem := '';
    Insert(Found.Paths[0], Known.Paths, 0);
  end
  else
    Insert(Found.Paths[0], Known.Paths, Length(Known.Paths));
end;

procedure AddFound(var List: TFoundWorkArray; const Found: TFoundWork);
var
  Index: integer;
begin
  for Index := 0 to High(List) do
    if List[Index].Id = Found.Id then
    begin
      JoinFound(List[Index], Found);
      Exit;
    end;
  Insert(Found, List, Length(List));
end;

procedure SortNewestFirst(var List: TFoundWorkArray);
var
  Index, Place: integer;
  Moving: TFoundWork;
begin
  for Index := 1 to High(List) do
  begin
    Moving := List[Index];
    Place := Index;
    while (Place > 0) and (List[Place - 1].Work.Written < Moving.Work.Written) do
    begin
      List[Place] := List[Place - 1];
      Dec(Place);
    end;
    List[Place] := Moving;
  end;
end;

procedure FindIn(const Folder: string; App: TBackupApp; var List: TFoundWorkArray);
var
  Name, Whole, Id: string;
  Found: TFoundWork;
begin
  for Name in FilesIn(Folder) do
    if IsHalfWritten(Name, Whole) then
    begin
      // Of no use, and it may hold measurements
      if IdInFileName(App, Whole, Id) and LeftByCrash(Id) then
        DeleteFile(ConcatPaths([Folder, Name]));
    end
    else if IdInFileName(App, Name, Id) and LeftByCrash(Id) then
    begin
      Found := ReadFound(App, Id, ConcatPaths([Folder, Name]));
      // Another window may have just discarded it
      if FileExists(Found.Paths[0]) then
        AddFound(List, Found);
    end;
end;

function FindUnsavedWork(App: TBackupApp; const Chosen: string): TFoundWorkArray;
begin
  Result := [];
  FindIn(UnsavedFolder(''), App, Result);
  if Chosen <> '' then
    FindIn(UnsavedFolder(Chosen), App, Result);
  SortNewestFirst(Result);
end;

function WorkFileChanged(const Work: TUnsavedWork): boolean;
var
  There, Err: string;
begin
  // One that cannot be read may hold anything
  Result := (Work.FileName <> '') and FileExists(Work.FileName) and not (ReadTextFile(Work.FileName, There, Err) and (BackupHash(There) = Work.BaseHash));
end;

function IsNetworkPath(const Path: string): boolean;
begin
  Result := (Length(Path) >= 2) and (Path[1] in ['/', '\']) and (Path[2] in ['/', '\']);
end;

function WorkNeverSaved(const Work: TUnsavedWork): boolean;
begin
  if Work.Cloud.Path <> '' then
    Result := (Work.Cloud.Version = '') and (Work.Cloud.PendingHash = '')
  else
    Result := (Work.FileName = '') or (Work.BaseHash = '');
end;

function DiscardUnsavedWork(const Found: TFoundWork; out ErrorMessage: string): boolean;
var
  Backup: TWorkBackup;
  Path: string;
begin
  Backup := TWorkBackup.Create(Found.App);
  try
    Backup.FId := Found.Id;
    Result := FileExists(LockFileOf(Found.Id)) and Backup.Hold(ErrorMessage);
    if not Result then
    begin
      ErrorMessage := rsBackupTaken;
      Exit;
    end;
    for Path in Found.Paths do
      Insert(Path, Backup.FPaths, Length(Backup.FPaths));
    Backup.Delete;
  finally
    FreeAndNil(Backup);
  end;
end;

{ TWorkBackup }

constructor TWorkBackup.Create(AnApp: TBackupApp);
begin
  inherited Create;
  FApp := AnApp;
  FLock := THandle(feInvalidHandle);
end;

destructor TWorkBackup.Destroy;
begin
  // A lock with no backup, as when the first could not be written
  if not HasBackup then
    Delete;
  Release;
  inherited Destroy;
end;

function TWorkBackup.GetHasBackup: boolean;
begin
  Result := Length(FPaths) > 0;
end;

// Takes the lock of FId, a new one when it has none
function TWorkBackup.Hold(out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  if FLock <> THandle(feInvalidHandle) then
    Exit(True);
  ForceDirectories(ExtractFileDir(LockFolder));
  if not MakeFolder(LockFolder, ErrorMessage) then
    Exit(False);
  if FId = '' then
    FId := NewBackupId;
  FLock := WaitLockFile(LockFileOf(FId), True, TAKE_OVER_WAIT_MS);
  Result := FLock <> THandle(feInvalidHandle);
  if not Result then
    ErrorMessage := Format(rsBackupLock, [LockFileOf(FId)]);
end;

procedure TWorkBackup.Release;
begin
  if FLock <> THandle(feInvalidHandle) then
    FileClose(FLock);
  FLock := THandle(feInvalidHandle);
end;

function TWorkBackup.WriteIn(const Chosen, Text: string; out ErrorMessage: string): boolean;
var
  Folder, Path: string;
  Index: integer;
  Same: boolean;
begin
  Result := MakeBackupFolder(Chosen, [UNSAVED_FOLDER_NAME], Folder, ErrorMessage);
  if not Result then
    Exit;
  Path := ConcatPaths([Folder, BackupFileName(FApp, FId)]);
  Result := WritePrivateFile(Path, Text, ErrorMessage);
  if not Result then
    Exit;
  for Index := High(FPaths) downto 0 do
  begin
    // Also by another path, as through a link
    Same := (FPaths[Index] = Path) or IsSameFile(FPaths[Index], Path);
    if not Same then
      DeletePrivateFile(FPaths[Index]);
    // One on a disk taken out does not exist either, and is forgotten: its
    // lock goes with this work, so it is never offered
    if Same or not FileExists(FPaths[Index]) then
      System.Delete(FPaths, Index, 1);
  end;
  Insert(Path, FPaths, 0);
end;

function TWorkBackup.Write(const Chosen: string; const Work: TUnsavedWork; out ErrorMessage: string): boolean;
var
  Text, StandardError: string;
begin
  if not Hold(ErrorMessage) then
    Exit(False);
  Text := WorkToText(Work);
  Result := WriteIn(Chosen, Text, ErrorMessage);
  if not Result and (Chosen <> '') then
    Result := WriteIn('', Text, StandardError);
  if Result then
    ErrorMessage := '';
end;

procedure TWorkBackup.Delete;
var
  Path: string;
begin
  for Path in FPaths do
    DeletePrivateFile(Path);
  FPaths := [];
  if FLock = THandle(feInvalidHandle) then
    Exit;
  // Closed first, as Windows deletes no open file. A window that takes it in
  // between finds the work gone.
  Release;
  DeleteFile(LockFileOf(FId));
  FId := '';
end;

function TWorkBackup.TakeOver(const Found: TFoundWork; out Work: TUnsavedWork; out ErrorMessage: string): boolean;
var
  Taken: TWorkBackup;
  Path: string;
begin
  Work := Default(TUnsavedWork);
  Taken := TWorkBackup.Create(FApp);
  try
    Taken.FId := Found.Id;
    if not FileExists(LockFileOf(Found.Id)) or not Taken.Hold(ErrorMessage) or not FileExists(Found.Paths[0]) then
    begin
      ErrorMessage := rsBackupTaken;
      Exit(False);
    end;
    if not ReadWork(FApp, Found.Paths[0], Work, ErrorMessage) then
    begin
      // The lock file stays, so the work can still be listed and discarded
      Taken.Release;
      Exit(False);
    end;
    Delete;
    FId := Taken.FId;
    FLock := Taken.FLock;
    Taken.FLock := THandle(feInvalidHandle);
    for Path in Found.Paths do
      Insert(Path, FPaths, Length(FPaths));
    Result := True;
  finally
    FreeAndNil(Taken);
  end;
end;

{ Earlier versions }

// Its first MaxBytes bytes, never ending inside a letter
function CutText(const Text: string; MaxBytes: integer): string;
var
  Count: integer;
begin
  if Length(Text) <= MaxBytes then
    Exit(Text);
  Count := MaxBytes;
  while (Count > 0) and (Ord(Text[Count + 1]) and UTF8_CONTINUATION_MASK = UTF8_CONTINUATION) do
    Dec(Count);
  Result := Copy(Text, 1, Count);
end;

function VersionStore(const Chosen, FileName: string): TVersionStore;
var
  Path: string;
begin
  Path := ExpandFileName(FileName);
  Result.Extension := CutText(ExtractFileExt(Path), EXTENSION_MAX_BYTES);
  Result.Stem := CutText(ChangeFileExt(ExtractFileName(Path), ''), STEM_MAX_BYTES);
  {$IFDEF WINDOWS}
  // One file there, however its letters are written
  Path := UTF8Encode(UnicodeLowerCase(UTF8Decode(Path)));
  {$ENDIF}
  Result.Folder := ConcatPaths([BackupFolderIn(Chosen), VERSIONS_FOLDER_NAME, Result.Stem + Result.Extension +
    '-' + Copy(BackupHash(Path), 1, PATH_HASH_LENGTH)]);
end;

function VersionFolder(const Chosen, FileName: string): string;
begin
  Result := VersionStore(Chosen, FileName).Folder;
end;

function VersionName(const Store: TVersionStore; Moment: TDateTime): string;
begin
  Result := Store.Stem + ' ' + FormatDateTime(STAMP_FORMAT, Moment) + Store.Extension;
end;

// The time in a name VersionName gave
function StampIn(const Store: TVersionStore; const Name: string): string;
begin
  Result := Copy(Name, Length(Name) - Length(Store.Extension) - Length(STAMP_SHAPE) + 1, Length(STAMP_SHAPE));
end;

function TryStampToDateTime(const Stamp: string; out Moment: TDateTime): boolean;

  function Part(Index, Count: integer): word;
  begin
    Result := StrToIntDef(Copy(Stamp, Index, Count), 0);
  end;

begin
  Result := TryEncodeDateTime(Part(1, 4), Part(6, 2), Part(9, 2), Part(12, 2), Part(15, 2), Part(18, 2), 0, Moment);
end;

function IsSameName(const First, Second: string): boolean;
begin
  {$IFDEF WINDOWS}
  // The file may have been saved with other capitals, as in VersionStore
  Result := UnicodeSameText(UTF8Decode(First), UTF8Decode(Second));
  {$ELSE}
  Result := First = Second;
  {$ENDIF}
end;

// Whether VersionName gave Name. One the user renamed to keep it is theirs.
function IsVersionName(const Store: TVersionStore; const Name: string): boolean;
var
  Stamp: string;
  Index: integer;
begin
  Stamp := StampIn(Store, Name);
  Result := (Length(Stamp) = Length(STAMP_SHAPE)) and IsSameName(Name, Store.Stem + ' ' + Stamp + Store.Extension);
  if Result then
    for Index := 1 to Length(Stamp) do
      if STAMP_SHAPE[Index] = '0' then
        Result := Result and (Stamp[Index] in ['0'..'9'])
      else
        Result := Result and (Stamp[Index] = STAMP_SHAPE[Index]);
end;

// Oldest first, as the time in the name sorts
function VersionsIn(const Store: TVersionStore): TStringArray;
var
  Name: string;
  Place: integer;
begin
  Result := [];
  for Name in FilesIn(Store.Folder) do
    if IsVersionName(Store, Name) then
    begin
      Place := Length(Result);
      while (Place > 0) and (CompareStr(StampIn(Store, Result[Place - 1]), StampIn(Store, Name)) > 0) do
        Dec(Place);
      Insert(Name, Result, Place);
    end;
end;

function KeptVersions(const Chosen, FileName: string): TStringArray;
begin
  Result := VersionsIn(VersionStore(Chosen, FileName));
end;

// Moment, or just after the newest version when the clock was set back, as when
// summer time ends: the order of the names is the order of the saves
function VersionMoment(const Store: TVersionStore; Moment: TDateTime): TDateTime;
var
  Names: TStringArray;
  Newest: TDateTime;
begin
  Result := Moment;
  Names := VersionsIn(Store);
  if (Length(Names) > 0) and TryStampToDateTime(StampIn(Store, Names[High(Names)]), Newest) and (Newest >= RecodeMilliSecond(Moment, 0)) then
    Result := IncSecond(Newest);
end;

// Leaves Count versions. Just is never the one to go, even when it sorts first,
// as after a name whose time cannot be read.
procedure DropOldest(const Store: TVersionStore; Count: integer; const Just: string);
var
  Names: TStringArray;
  Name, Whole: string;
  Excess: integer;
begin
  // What a crash left of one is of no use
  for Name in FilesIn(Store.Folder) do
    if IsHalfWritten(Name, Whole) and IsVersionName(Store, Whole) then
      DeleteFile(ConcatPaths([Store.Folder, Name]));
  Names := VersionsIn(Store);
  Excess := Length(Names) - Count;
  for Name in Names do
    if (Excess > 0) and (Name <> Just) then
    begin
      DeleteFile(ConcatPaths([Store.Folder, Name]));
      Dec(Excess);
    end;
end;

// A save that failed and is tried again would keep the same text each time
function IsNewestVersion(const Store: TVersionStore; const Text: string): boolean;
var
  Names: TStringArray;
  Newest, Err: string;
begin
  Names := VersionsIn(Store);
  Result := (Length(Names) > 0) and ReadTextFile(ConcatPaths([Store.Folder, Names[High(Names)]]), Newest, Err) and (Newest = Text);
end;

function KeepVersion(const Chosen, FileName, NewText: string; Count: integer; Moment: TDateTime; out ErrorMessage: string): boolean;
var
  Store: TVersionStore;
  OldText, Folder, Name: string;
begin
  ErrorMessage := '';
  Store := VersionStore(Chosen, FileName);
  if Count <= 0 then
  begin
    DropOldest(Store, 0, '');
    // Stays when the user has a file of their own in it
    if DirectoryExists(Store.Folder) then
      RemoveDir(Store.Folder);
    Exit(True);
  end;
  if not FileExists(FileName) then
    Exit(True);
  if not ReadTextFileWithin(FileName, BACKUP_MAX_BYTES, rsBackupKind, OldText, ErrorMessage) then
    Exit(False);
  Name := '';
  if (OldText <> NewText) and not IsNewestVersion(Store, OldText) then
  begin
    if not MakeBackupFolder(Chosen, [VERSIONS_FOLDER_NAME, ExtractFileName(Store.Folder)], Folder, ErrorMessage) then
      Exit(False);
    Moment := VersionMoment(Store, Moment);
    Name := VersionName(Store, Moment);
    // Something else has the name
    while FileExists(ConcatPaths([Folder, Name])) do
    begin
      Moment := IncSecond(Moment);
      Name := VersionName(Store, Moment);
    end;
    if not WritePrivateFile(ConcatPaths([Folder, Name]), OldText, ErrorMessage) then
      Exit(False);
  end;
  DropOldest(Store, Count, Name);
  Result := True;
end;

{ Another folder }

procedure CountLeft(var Tally: TMoveTally; const Reason: string);
begin
  if Tally.Left = 0 then
    Tally.Reason := Reason;
  Inc(Tally.Left);
end;

// Copied, then deleted, as a rename does not reach another disk. Another file
// of that name there is never replaced.
procedure MoveFile(const FromPath, ToPath: string; var Tally: TMoveTally);
var
  Text, There, Err: string;
begin
  if not ReadTextFile(FromPath, Text, Err) then
    CountLeft(Tally, Err)
  else if FileExists(ToPath) and not (ReadTextFile(ToPath, There, Err) and (There = Text)) then
    CountLeft(Tally, Format(rsBackupNameTaken, [ToPath]))
  else if not FileExists(ToPath) and not WritePrivateFile(ToPath, Text, Err) then
    CountLeft(Tally, Err)
  else if not DeleteFile(FromPath) then
    CountLeft(Tally, Format(rsFileWrite, [FromPath, SysErrorMessage(GetLastOSError)]));
end;

// No link, as in FilesIn
function FoldersIn(const Folder: string): TStringArray;
var
  Found: TSearchRec;
begin
  Result := [];
  if FindFirst(ConcatPaths([Folder, AllFilesMask]), faDirectory, Found) = 0 then
  try
    repeat
      if (Found.Attr and faDirectory <> 0) and (Found.Name <> '.') and (Found.Name <> '..') and not IsLink(ConcatPaths([Folder, Found.Name])) then
        Insert(Found.Name, Result, Length(Result));
    until FindNext(Found) <> 0;
  finally
    FindClose(Found);
  end;
end;

// Whether Name ends as VersionStore's folders do; any other is the user's
function IsVersionFolderName(const Name: string): boolean;
var
  Index: integer;
begin
  Result := (Length(Name) > PATH_HASH_LENGTH) and (Name[Length(Name) - PATH_HASH_LENGTH] = '-');
  for Index := Length(Name) - PATH_HASH_LENGTH + 1 to Length(Name) do
    Result := Result and (Name[Index] in ['0'..'9', 'a'..'f']);
end;

procedure MoveVersions(const FromChosen, ToChosen: string; var Tally: TMoveTally);
var
  FromRoot, FromFolder, ToFolder, Name, FileName, Err: string;
begin
  FromRoot := ConcatPaths([BackupFolderIn(FromChosen), VERSIONS_FOLDER_NAME]);
  for Name in FoldersIn(FromRoot) do
  begin
    if not IsVersionFolderName(Name) then
      Continue;
    FromFolder := ConcatPaths([FromRoot, Name]);
    if MakeBackupFolder(ToChosen, [VERSIONS_FOLDER_NAME, Name], ToFolder, Err) then
      for FileName in FilesIn(FromFolder) do
        MoveFile(ConcatPaths([FromFolder, FileName]), ConcatPaths([ToFolder, FileName]), Tally)
    else
      CountLeft(Tally, Err);
    // Only when empty
    RemoveDir(FromFolder);
  end;
end;

procedure MoveUnsaved(const FromChosen, ToChosen: string; var Tally: TMoveTally);
var
  App: TBackupApp;
  Lock: THandle;
  FromFolder, ToFolder, Name, Id, Err: string;
begin
  FromFolder := UnsavedFolder(FromChosen);
  for Name in FilesIn(FromFolder) do
    for App in TBackupApp do
    begin
      if not IdInFileName(App, Name, Id) or not FileExists(LockFileOf(Id)) then
        Continue;
      Lock := TryLockFile(LockFileOf(Id), True);
      // Open in a window
      if Lock = THandle(feInvalidHandle) then
        Continue;
      try
        if MakeBackupFolder(ToChosen, [UNSAVED_FOLDER_NAME], ToFolder, Err) then
          MoveFile(ConcatPaths([FromFolder, Name]), ConcatPaths([ToFolder, Name]), Tally)
        else
          CountLeft(Tally, Err);
      finally
        FileClose(Lock);
      end;
    end;
end;

function MoveBackups(const FromChosen, ToChosen: string; out ErrorMessage: string): boolean;
var
  Tally: TMoveTally;
  Folder: string;
begin
  ErrorMessage := '';
  if (FromChosen <> '') and not DirectoryExists(FromChosen) then
  begin
    ErrorMessage := Format(rsBackupFolderAway, [FromChosen]);
    Exit(False);
  end;
  if not DirectoryExists(BackupFolderIn(FromChosen)) then
    Exit(True);
  if not MakeBackupFolder(ToChosen, [], Folder, ErrorMessage) then
    Exit(False);
  if IsSameFile(BackupFolderIn(FromChosen), Folder) then
    Exit(True);
  Tally := Default(TMoveTally);
  MoveVersions(FromChosen, ToChosen, Tally);
  MoveUnsaved(FromChosen, ToChosen, Tally);
  // Each only when empty
  RemoveDir(ConcatPaths([BackupFolderIn(FromChosen), VERSIONS_FOLDER_NAME]));
  RemoveDir(UnsavedFolder(FromChosen));
  RemoveDir(BackupFolderIn(FromChosen));
  Result := Tally.Left = 0;
  if not Result then
    ErrorMessage := Format(rsBackupNotMoved, [Tally.Left, BackupFolderIn(FromChosen), Tally.Reason]);
end;

end.
