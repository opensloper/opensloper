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

// The measurements window's file and cloud storage (issue #521): what
// TDocumentCloud does, and taking in a change made elsewhere, merged by key.
unit Sloper.UI.MeasurementCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Backups, Sloper.Document.MeasurementDocument, Sloper.Net.Host, Sloper.Net.CloudSession, Sloper.Net.CloudTask, Sloper.UI.DocumentCloud;

type
  TMeasurementCloud = class(TDocumentCloud)
  private
    FDocument: TMeasurementDocument;
    // The text that is FHome's version of the file
    FVersionText: string;
    function FindVersion: boolean;
  protected
    function DocumentFile: string; override;
    function DocumentGeneration: integer; override;
    function LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean; override;
    procedure StartSave; override;
    procedure SaveStep(const Outcome: TCloudResult); override;
    procedure StartOther; override;
    procedure OtherDone(const Outcome: TCloudResult); override;
    procedure TakeSaved; override;
    function ReadWork(out Unsaved: TUnsavedWork): boolean; override;
    function LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean; override;
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TMeasurementDocument);
    function Modified: boolean; override;
    // The end of a merge may leave the document with conflicts to answer
    function CanMerge: boolean; override;
    // Saves on this computer, which is then the file's home
    function SaveHere(const FileName: string; out ErrorMessage: string): boolean;
  end;

implementation

uses
  Sloper.Net.CloudFiles;

constructor TMeasurementCloud.Create(ADocument: TMeasurementDocument);
begin
  inherited Create;
  FDocument := ADocument;
end;

function TMeasurementCloud.DocumentFile: string;
begin
  Result := FDocument.FileName;
end;

function TMeasurementCloud.DocumentGeneration: integer;
begin
  Result := FDocument.Generation;
end;

function TMeasurementCloud.LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean;
begin
  Result := FDocument.Open(Opened.Document.LocalFile, ErrorMessage);
  if Result then
    FVersionText := Opened.Text;
end;

// The version the document is based on. The window takes in a change of the
// working copy, as the design app's edits make, so it is not always the one
// opened. False when the copy has changed and that is not taken in yet.
function TMeasurementCloud.FindVersion: boolean;
var
  Version: string;
begin
  if FDocument.BaseText = FVersionText then
    Exit(True);
  Version := CloudVersion(FHome.LocalFile, FDocument.BaseText);
  Result := Version <> '';
  if not Result then
    Exit;
  FHome.Version := Version;
  FVersionText := FDocument.BaseText;
end;

procedure TMeasurementCloud.StartSave;
begin
  if not FMoved then
  begin
    if not FindVersion then
    begin
      EndWork(haChanged, '');
      Exit;
    end;
    FTarget := FHome;
  end;
  FText := FDocument.SnapshotText;
  KeepWork;
  FWorker.Save(FTarget, FText);
end;

procedure TMeasurementCloud.SaveStep(const Outcome: TCloudResult);
begin
  Settle(Outcome);
end;

procedure TMeasurementCloud.TakeSaved;
begin
  FVersionText := FText;
  FDocument.SavedAs(FHome.LocalFile, FText);
end;

function TMeasurementCloud.Modified: boolean;
begin
  Result := FDocument.Modified;
end;

// With the file as the work is based on it, here as in the cloud, so that what
// was changed there since can be merged by key once it is open again
function TMeasurementCloud.ReadWork(out Unsaved: TUnsavedWork): boolean;
var
  Base: TBackupFile;
begin
  Unsaved := Default(TUnsavedWork);
  Result := not FDocument.ChangeOpen;
  if not Result then
    Exit;
  Base := Default(TBackupFile);
  // When the copy's change is newer than that, the version before it stays,
  // with its own text
  if IsOpen then
    FindVersion;
  Unsaved.Cloud := WorkPlace;
  Unsaved.Name := FDocument.Measurements.Name;
  Unsaved.Text := FDocument.SnapshotText;
  if Unsaved.Cloud.Host <> '' then
  begin
    // On its way to another place, whose file it is not based on
    if not IsOpen or (Sending and FMoved) then
      Exit;
    Base.Path := FHome.Home.Path;
    Base.Version := FHome.Version;
    Base.Text := FVersionText;
  end
  else if FDocument.FileName <> '' then
  begin
    Unsaved.FileName := ExpandFileName(FDocument.FileName);
    Unsaved.BaseHash := BackupHash(FDocument.BaseText);
    Base.Path := Unsaved.FileName;
    Base.Text := FDocument.BaseText;
  end
  else
    Exit;
  Unsaved.Files := [Base];
end;

function TMeasurementCloud.LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean;
var
  BaseText: string;
begin
  BaseText := '';
  if Length(Unsaved.Files) > 0 then
    BaseText := Unsaved.Files[0].Text;
  Result := FDocument.OpenUnsaved(FileName, Unsaved.Text, BaseText, ErrorMessage);
  if Result then
    FVersionText := BaseText;
end;

function TMeasurementCloud.CanMerge: boolean;
begin
  Result := IsOpen and (FTarget.Home.Path = FHome.Home.Path);
end;

procedure TMeasurementCloud.StartOther;
begin
  FWorker.Open(FHome.Home.Path);
end;

procedure TMeasurementCloud.OtherDone(const Outcome: TCloudResult);
var
  Check: TMeasurementFileCheck;
  Err: string;
begin
  if Outcome.Answer <> haDone then
    EndWork(Outcome.Answer, Outcome.Message)
  else if Outcome.Opened.Document.LocalFile <> FHome.LocalFile then
    EndWork(haRefused, Format(rsCloudOtherUser, [FHome.Home.Path, FHome.Home.User, FHome.Home.Origin]))
  else if not FDocument.TakeNewer(Outcome.Opened.Text, Check, Err) then
    EndWork(haRefused, Err)
  else
  begin
    FHome := Outcome.Opened.Document;
    FVersionText := Outcome.Opened.Text;
    EndWork(haDone, '');
  end;
end;

function TMeasurementCloud.SaveHere(const FileName: string; out ErrorMessage: string): boolean;
begin
  Result := not InCloudFolder(ExpandFileName(FileName));
  if Result then
    Result := FDocument.Save(FileName, ErrorMessage)
  else
    ErrorMessage := rsCloudNoFolderHere;
end;

end.
