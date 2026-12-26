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

// Keeps an earlier version of each file a desktop app saves over, as
// Preferences → General → Backup says. The design is in
// documents/design/backups.md. No LCL dependency.
unit Sloper.UI.EarlierVersions;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Settings, Sloper.Core.UserFiles;

type
  TVersionSay = procedure(const Text: string) of object;
  TReadPreferences = function: TPreferences;

  TEditedFile = record
    Path: string;
    // BackupHash of the text the last edit wrote
    Hash: string;
  end;

  // One for an app's window, from its start to its end
  TEarlierVersions = class
  private
    FOnSay: TVersionSay;
    FReadPreferences: TReadPreferences;
    FEdited: array of TEditedFile;
    // To be said once the save has said its own
    FProblem: string;
    // One was said, and no version kept since
    FFailing: boolean;
    procedure BeforeWrite(const FileName, NewText: string; Kind: TUserWrite);
    function FollowsEdit(const Path, NewText: string): boolean;
    procedure SayProblem;
  public
    // OnSay shows a line in the status bar. ReadPreferences is asked at each
    // save, so a change made in another app counts at once.
    constructor Create(AOnSay: TVersionSay; AReadPreferences: TReadPreferences);
    destructor Destroy; override;
    // The next measurement an assistant sets keeps a version again
    procedure DocumentOpened;
  end;

// Whether backups can be kept in Chosen, a folder the user picked
function CheckChosenBackupFolder(const Chosen: string; out ErrorMessage: string): boolean;

resourcestring
  rsVersionNotKept = 'No backup was kept of the version before this save: %s';
  rsBackupInCloudFolder = 'The apps empty this folder when they close';

implementation

uses
  Classes, SysUtils, Sloper.Core.Backups, Sloper.Core.JSON, Sloper.Net.CloudFiles;

function CheckChosenBackupFolder(const Chosen: string; out ErrorMessage: string): boolean;
begin
  if (Chosen <> '') and InCloudFolder(ConcatPaths([Chosen, 'x'])) then
  begin
    ErrorMessage := rsBackupInCloudFolder;
    Exit(False);
  end;
  Result := CheckBackupFolder(Chosen, ErrorMessage);
end;

constructor TEarlierVersions.Create(AOnSay: TVersionSay; AReadPreferences: TReadPreferences);
begin
  inherited Create;
  FOnSay := AOnSay;
  FReadPreferences := AReadPreferences;
  SetBeforeUserWrite(@BeforeWrite);
end;

destructor TEarlierVersions.Destroy;
begin
  SetBeforeUserWrite(nil);
  TThread.RemoveQueuedEvents(@SayProblem);
  inherited Destroy;
end;

procedure TEarlierVersions.DocumentOpened;
begin
  FEdited := [];
end;

// Whether the file holds what this window's last edit wrote. Then the version
// worth keeping was kept before the first edit: one for each value set would
// soon push it out. Notes this edit for the next.
function TEarlierVersions.FollowsEdit(const Path, NewText: string): boolean;
var
  Index: integer;
  There, Err: string;
begin
  for Index := 0 to High(FEdited) do
    if FEdited[Index].Path = Path then
    begin
      Result := ReadTextFile(Path, There, Err) and (BackupHash(There) = FEdited[Index].Hash);
      FEdited[Index].Hash := BackupHash(NewText);
      Exit;
    end;
  SetLength(FEdited, Length(FEdited) + 1);
  FEdited[High(FEdited)].Path := Path;
  FEdited[High(FEdited)].Hash := BackupHash(NewText);
  Result := False;
end;

procedure TEarlierVersions.BeforeWrite(const FileName, NewText: string; Kind: TUserWrite);
var
  Preferences: TPreferences;
  Path, Reason: string;
begin
  Path := ExpandFileName(FileName);
  Preferences := FReadPreferences();
  // The copy of a cloud file goes when the apps close, and leaves nothing here
  if not Preferences.Backups or InCloudFolder(Path) then
    Exit;
  if (Kind = uwEdit) and FollowsEdit(Path, NewText) then
    Exit;
  if KeepVersion(Preferences.BackupFolder, Path, NewText, Preferences.BackupVersions, Now, Reason) then
    FFailing := False
  else if not FFailing then
  begin
    FFailing := True;
    FProblem := Format(rsVersionNotKept, [Reason]);
    // Queued only once the program has had a second thread, as the apps have
    // for their link; before that it is said at once
    TThread.ForceQueue(nil, @SayProblem);
  end;
end;

procedure TEarlierVersions.SayProblem;
begin
  FOnSay(FProblem);
end;

end.
