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
// Keeps the work in one window that is not saved: when it is backed up, and
// when that backup goes. The design is in documents/design/backups.md. It has
// no windows of its own and no LCL dependency; the window gives it the work.
unit Sloper.UI.WorkKeeper;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Backups, Sloper.Core.Settings;

const
  // The longest that work is without a backup, while it can be written
  KEEP_INTERVAL_MS = 5 * 60 * 1000;
  // How often a window calls Tick
  KEEP_TICK_MS = 10 * 1000;

type
  TKeeperCheck = function: boolean of object;
  TKeeperNumber = function: integer of object;
  // The work as it is now; False in the middle of a change
  TKeeperGetWork = function(out Work: TUnsavedWork): boolean of object;
  TKeeperOpenWork = function(const Work: TUnsavedWork; out ErrorMessage: string): boolean of object;
  TKeeperSay = procedure(const Text: string) of object;
  TKeeperPreferences = function: TPreferences;
  // Milliseconds that only go forward
  TKeeperClock = function: QWord of object;

  TWorkKeeper = class
  private
    FApp: TBackupApp;
    FBackup: TWorkBackup;
    FReadPreferences: TKeeperPreferences;
    FOnUnsaved: TKeeperCheck;
    FOnGeneration: TKeeperNumber;
    FOnGetWork: TKeeperGetWork;
    FOnOpenWork: TKeeperOpenWork;
    FOnSay: TKeeperSay;
    FClock: TKeeperClock;
    // When the next backup is made; 0 while there is nothing to keep
    FDue: QWord;
    // What the backup holds, and the folder chosen when it was made
    FKept: TUnsavedWork;
    FKeptIn: string;
    // As last known, to tell when the user turns them off
    FBackupsOn: boolean;
    // The file that work taken over came from, until it is saved, and its base
    FTakenFile, FTakenBase: string;
    // The document the work is in
    FGeneration: integer;
    // Work is being put in the window's document
    FOpening: boolean;
    // One failed and it was said, and none was made since
    FFailing: boolean;
    function CurrentMoment: QWord;
    procedure DropBackup;
  public
    constructor Create(AnApp: TBackupApp; AReadPreferences: TKeeperPreferences);
    // Leaves the backup, to be offered at the next start: call Settled first
    // when the work is saved or not wanted
    destructor Destroy; override;
    // Call every KEEP_TICK_MS: makes a backup when it is time
    procedure Tick;
    // Makes one at once, as just before a save to the cloud. Nothing when the
    // work is saved, or backups are off.
    procedure KeepNow;
    // Call when the document changed, was saved or was replaced: the backup
    // goes once nothing is left to save, or the work is another document's
    procedure DocumentChanged;
    // The user is done with the work: the backup goes, saved or not
    procedure Settled;
    // Turned off, the backup goes; another folder, it moves there
    procedure PreferencesChanged;
    // Opens Found in this window, through OnOpenWork, and keeps its backup as
    // this window's. When it cannot be opened it stays, to be offered again.
    function Open(const Found: TFoundWork; out ErrorMessage: string): boolean;
    // Whether the window has work that is not saved
    property OnUnsaved: TKeeperCheck read FOnUnsaved write FOnUnsaved;
    // A number that changes with each document the window opens
    property OnGeneration: TKeeperNumber read FOnGeneration write FOnGeneration;
    property OnGetWork: TKeeperGetWork read FOnGetWork write FOnGetWork;
    property OnOpenWork: TKeeperOpenWork read FOnOpenWork write FOnOpenWork;
    // Shows a line in the status bar
    property OnSay: TKeeperSay read FOnSay write FOnSay;
    // For tests; nil is the system's
    property Clock: TKeeperClock read FClock write FClock;
  end;

// What the dialog that offers Found shows: what it is called, where it came
// from, and what the user should know before opening it
function FoundWorkName(const Found: TFoundWork): string;
function FoundWorkPlace(const Found: TFoundWork): string;
function FoundWorkNote(const Found: TFoundWork): string;
// The question before it is discarded
function FoundWorkDiscard(const Found: TFoundWork): string;

resourcestring
  rsWorkNotKept = 'Your unsaved work could not be backed up: %s';
  rsWorkTitle = 'Unsaved Work';
  rsWorkAbout = 'OpenSloper closed before this work was saved. Open it to go on from the backup.';
  rsWorkColumnName = 'Name';
  rsWorkColumnPlace = 'From';
  rsWorkColumnWhen = 'Backed up';
  rsWorkOpen = 'Open';
  rsWorkDiscard = 'Discard...';
  rsWorkNotNow = 'Not Now';
  rsWorkDiscardAsk = 'Discard the unsaved work in %s? There is no other copy of it.';
  rsWorkDiscardUnreadable = 'Discard this backup? There is no other copy of the work in it.';
  rsWorkOpenFailed = 'Could not open the unsaved work in %s:'#10'%s';
  rsWorkUnreadable = 'Unreadable backup';
  rsWorkNeverSaved = 'Never saved';
  rsWorkInCloud = '%s in cloud storage (%s)';
  rsWorkProblem = 'This backup cannot be opened: %s';
  rsWorkFileChanged = 'The file has been changed since. Save asks before replacing it.';
  rsWorkFileMerges = 'The file has been changed since. Those changes are merged with this work once it is open.';
  rsWorkFileThere = 'There is a file at %s already. Save asks before replacing it.';
  rsWorkFileNetwork = 'The file is on a network disk, and is looked at once this work is open. You are asked before a file changed since is replaced.';
  rsWorkFileGone = 'The file is no longer there. Save writes it again.';

implementation

uses
  SysUtils;

function SameFiles(const Files, Others: TBackupFileArray): boolean;
var
  Index: integer;
begin
  Result := Length(Files) = Length(Others);
  if Result then
    for Index := 0 to High(Files) do
      Result := Result and (Files[Index].Path = Others[Index].Path) and (Files[Index].Version = Others[Index].Version) and
        (Files[Index].Text = Others[Index].Text);
end;

// All but when it was written
function SameWork(const Work, Other: TUnsavedWork): boolean;
begin
  Result := (Work.Name = Other.Name) and (Work.FileName = Other.FileName) and (Work.BaseHash = Other.BaseHash) and
    (Work.Cloud.Host = Other.Cloud.Host) and (Work.Cloud.User = Other.Cloud.User) and (Work.Cloud.Path = Other.Cloud.Path) and
    (Work.Cloud.Version = Other.Cloud.Version) and (Work.Cloud.PendingHash = Other.Cloud.PendingHash) and
    (Work.Text = Other.Text) and SameFiles(Work.Files, Other.Files);
end;

constructor TWorkKeeper.Create(AnApp: TBackupApp; AReadPreferences: TKeeperPreferences);
begin
  inherited Create;
  FApp := AnApp;
  FReadPreferences := AReadPreferences;
  FBackupsOn := FReadPreferences().Backups;
  FBackup := TWorkBackup.Create(AnApp);
end;

destructor TWorkKeeper.Destroy;
begin
  FreeAndNil(FBackup);
  inherited Destroy;
end;

function TWorkKeeper.CurrentMoment: QWord;
begin
  if Assigned(FClock) then
    Result := FClock()
  else
    Result := GetTickCount64;
end;

function FoundWorkName(const Found: TFoundWork): string;
begin
  if Found.Problem <> '' then
    Result := rsWorkUnreadable
  else
    Result := Found.Work.Name;
end;

function FoundWorkPlace(const Found: TFoundWork): string;
begin
  if Found.Problem <> '' then
    Result := Found.Paths[0]
  else if WorkNeverSaved(Found.Work) then
    Result := rsWorkNeverSaved
  else if Found.Work.Cloud.Path <> '' then
    Result := Format(rsWorkInCloud, [Found.Work.Cloud.Path, Found.Work.Cloud.Host])
  else
    Result := Found.Work.FileName;
end;

function FoundWorkNote(const Found: TFoundWork): string;
begin
  if Found.Problem <> '' then
    Result := Format(rsWorkProblem, [Found.Problem])
  // Not before the user has seen where it is, and chosen Open
  else if IsNetworkPath(Found.Work.FileName) then
    Result := rsWorkFileNetwork
  else if WorkFileChanged(Found.Work) then
  begin
    if WorkNeverSaved(Found.Work) then
      Result := Format(rsWorkFileThere, [Found.Work.FileName])
    else if Found.App = baMeasurements then
      Result := rsWorkFileMerges
    else
      Result := rsWorkFileChanged;
  end
  else if not WorkNeverSaved(Found.Work) and (Found.Work.FileName <> '') and not FileExists(Found.Work.FileName) then
    Result := rsWorkFileGone
  else
    Result := '';
end;

function FoundWorkDiscard(const Found: TFoundWork): string;
begin
  if Found.Problem <> '' then
    Result := rsWorkDiscardUnreadable
  else
    Result := Format(rsWorkDiscardAsk, [Found.Work.Name]);
end;

procedure TWorkKeeper.DropBackup;
begin
  FBackup.Delete;
  FKept := Default(TUnsavedWork);
  FKeptIn := '';
end;

procedure TWorkKeeper.Settled;
begin
  DropBackup;
  FDue := 0;
  FTakenFile := '';
  FTakenBase := '';
end;

procedure TWorkKeeper.DocumentChanged;
begin
  if FOpening then
    Exit;
  // One not saved may take the place of another, as a layout started for a
  // pattern, and the user let the other go
  if FOnGeneration() <> FGeneration then
  begin
    Settled;
    FGeneration := FOnGeneration();
  end;
  if not FOnUnsaved() then
    Settled
  else if FDue = 0 then
    FDue := CurrentMoment + KEEP_INTERVAL_MS;
end;

procedure TWorkKeeper.Tick;
begin
  DocumentChanged;
  if (FDue <> 0) and (CurrentMoment >= FDue) then
    KeepNow;
end;

procedure TWorkKeeper.KeepNow;
var
  Preferences: TPreferences;
  Work: TUnsavedWork;
  Reason: string;
begin
  if not FOnUnsaved() then
    Exit;
  Preferences := FReadPreferences();
  // Work opened from a backup keeps that one until it is saved, though none
  // are made: deleting it is for when the user turns them off
  if not Preferences.Backups then
  begin
    FDue := CurrentMoment + KEEP_INTERVAL_MS;
    Exit;
  end;
  FBackupsOn := True;
  // In the middle of a change: at the next tick
  if not FOnGetWork(Work) then
  begin
    FDue := CurrentMoment;
    Exit;
  end;
  FDue := CurrentMoment + KEEP_INTERVAL_MS;
  // Read only when it was opened from a backup, so the base is that one's
  if (Work.BaseHash = '') and (Work.FileName <> '') and (Work.FileName = FTakenFile) then
    Work.BaseHash := FTakenBase;
  if FBackup.HasBackup and (FKeptIn = Preferences.BackupFolder) and SameWork(Work, FKept) then
    Exit;
  Work.Written := Now;
  if FBackup.Write(Preferences.BackupFolder, Work, Reason) then
  begin
    FKept := Work;
    FKeptIn := Preferences.BackupFolder;
    FFailing := False;
  end
  else if not FFailing then
  begin
    FFailing := True;
    FOnSay(Format(rsWorkNotKept, [Reason]));
  end;
end;

procedure TWorkKeeper.PreferencesChanged;
var
  Preferences: TPreferences;
  TurnedOff: boolean;
begin
  Preferences := FReadPreferences();
  TurnedOff := FBackupsOn and not Preferences.Backups;
  FBackupsOn := Preferences.Backups;
  if not FBackup.HasBackup then
    Exit;
  // Work opened while they are off keeps its backup at any other change
  if TurnedOff then
    DropBackup
  else if Preferences.Backups and (Preferences.BackupFolder <> FKeptIn) then
    KeepNow;
end;

function TWorkKeeper.Open(const Found: TFoundWork; out ErrorMessage: string): boolean;
var
  Work: TUnsavedWork;
begin
  Result := False;
  if not FBackup.TakeOver(Found, Work, ErrorMessage) then
    Exit;
  FOpening := True;
  try
    Result := FOnOpenWork(Work, ErrorMessage);
  finally
    FOpening := False;
    // Let go of and not deleted, as it is all there is of the work
    if not Result then
    begin
      FreeAndNil(FBackup);
      FBackup := TWorkBackup.Create(FApp);
      FKept := Default(TUnsavedWork);
    end;
  end;
  if not Result then
    Exit;
  FGeneration := FOnGeneration();
  FKept := Work;
  FKeptIn := FReadPreferences().BackupFolder;
  FTakenFile := Work.FileName;
  FTakenBase := Work.BaseHash;
  FDue := CurrentMoment + KEEP_INTERVAL_MS;
end;

end.
