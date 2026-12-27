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

// The drape app's drape and cloud storage (issue #521), as TSourcesCloud. The
// body's own measurement file goes with it too.
unit Sloper.UI.DrapeCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.PatternSources, Sloper.Document.DrapeDocument, Sloper.Net.CloudSession, Sloper.Net.CloudTask, Sloper.UI.SourcesCloud;

type
  // Whether to replace the file of that name
  TCloudReplaceEvent = function(const FileName: string): boolean;

  TDrapeCloud = class(TSourcesCloud)
  private
    FDocument: TDrapeDocument;
    // The fit view being saved
    FFitView: TCloudDocument;
    FOnReplace: TCloudReplaceEvent;
    procedure SendFitView(const Listed: TCloudResult);
  protected
    function DocumentFile: string; override;
    function DocumentGeneration: integer; override;
    function Extension: string; override;
    function Sources: TPatternSourceList; override;
    function OwnSet: string; override;
    function UsedPaths: TStringArray; override;
    function ChangeOpen: boolean; override;
    function OpenHere(const FileName: string; out ErrorMessage: string): boolean; override;
    procedure NewForPattern(const PatternFile: string); override;
    function TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string; override;
    procedure SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray); override;
    function NotSavedText: string; override;
    function SnapshotText: string; override;
    function FileText: string; override;
    function OpenUnsaved(const FileName, Text: string; ReplacesOther: boolean; out ErrorMessage: string): boolean; override;
    procedure StartOther; override;
    procedure OtherDone(const Outcome: TCloudResult); override;
    function OtherPath: string; override;
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TDrapeDocument);
    function Modified: boolean; override;
    // Saves Text as the fit view beside the open drape, over one there only
    // when OnReplace agrees; aborted when it does not. False when the drape is
    // not kept in the cloud, or other work is under way.
    function SaveFitView(const Text: string): boolean;
    property OnReplace: TCloudReplaceEvent read FOnReplace write FOnReplace;
  end;

resourcestring
  rsCloudDrapeNotSaved = '%s was not saved: in cloud storage a drape''s patterns and measurement files must be ' +
    'in its folder';

implementation

uses
  Sloper.Core.DrapeFile, Sloper.Core.FitView, Sloper.Net.Host, Sloper.Net.Storage, Sloper.Net.CloudFiles, Sloper.UI.DocumentCloud;

constructor TDrapeCloud.Create(ADocument: TDrapeDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FDocument.Drape.UnnamedFolder := CloudFolder;
end;

function TDrapeCloud.DocumentFile: string;
begin
  Result := FDocument.Drape.FileName;
end;

function TDrapeCloud.DocumentGeneration: integer;
begin
  Result := FDocument.Generation;
end;

function TDrapeCloud.Extension: string;
begin
  Result := DRAPE_EXTENSION;
end;

function TDrapeCloud.Sources: TPatternSourceList;
begin
  Result := FDocument.Drape.Sources;
end;

function TDrapeCloud.OwnSet: string;
begin
  Result := FDocument.Drape.BodySetPath;
end;

function TDrapeCloud.UsedPaths: TStringArray;
begin
  Result := FDocument.Drape.UsedSourcePaths;
end;

function TDrapeCloud.ChangeOpen: boolean;
begin
  Result := FDocument.ChangeOpen;
end;

function TDrapeCloud.OpenHere(const FileName: string; out ErrorMessage: string): boolean;
begin
  Result := FDocument.Open(FileName, ErrorMessage);
end;

procedure TDrapeCloud.NewForPattern(const PatternFile: string);
begin
  FDocument.NewForPattern(PatternFile);
end;

function TDrapeCloud.TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string;
begin
  Result := FDocument.TextFor(FileName, FromFiles, ToFiles);
end;

procedure TDrapeCloud.SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray);
begin
  FDocument.SavedAs(FileName, Text, FromFiles, ToFiles);
end;

function TDrapeCloud.SnapshotText: string;
begin
  Result := FDocument.Drape.SaveToText;
end;

function TDrapeCloud.FileText: string;
begin
  Result := FDocument.FileText;
end;

function TDrapeCloud.OpenUnsaved(const FileName, Text: string; ReplacesOther: boolean; out ErrorMessage: string): boolean;
begin
  Result := FDocument.OpenUnsaved(FileName, Text, ReplacesOther, ErrorMessage);
end;

function TDrapeCloud.Modified: boolean;
begin
  Result := FDocument.Modified;
end;

function TDrapeCloud.NotSavedText: string;
begin
  Result := rsCloudDrapeNotSaved;
end;

function TDrapeCloud.SaveFitView(const Text: string): boolean;
begin
  if (Work <> cwNone) or not IsOpen then
    Exit(False);
  FFitView := Default(TCloudDocument);
  FFitView.Home := FHome.Home;
  FFitView.Home.Path := DrapeFitViewFile(FHome.Home.Path);
  FText := Text;
  Result := Start(cwFitView);
end;

function TDrapeCloud.OtherPath: string;
begin
  Result := FFitView.Home.Path;
end;

// What is there first: a fit view can be large, so it is sent only once
procedure TDrapeCloud.StartOther;
begin
  FWorker.List(CloudFolderOf(FFitView.Home.Path));
end;

procedure TDrapeCloud.OtherDone(const Outcome: TCloudResult);
begin
  if (Outcome.Job = cjList) and (Outcome.Answer = haDone) then
    SendFitView(Outcome)
  else
    EndWork(Outcome.Answer, Outcome.Message);
end;

procedure TDrapeCloud.SendFitView(const Listed: TCloudResult);
var
  Item: TStorageFile;
begin
  // The folder of whoever is signed in now, so nothing is asked about it
  if (Listed.Account.User <> FFitView.Home.User) or (Listed.Account.Origin <> FFitView.Home.Origin) then
  begin
    EndWork(haRefused, Format(rsCloudOtherUser, [FFitView.Home.Path, FFitView.Home.User, FFitView.Home.Origin]));
    Exit;
  end;
  for Item in Listed.Listing.Files do
    if Item.Path = FFitView.Home.Path then
      FFitView.Version := Item.Version;
  if FCancelled or ((FFitView.Version <> '') and not (Assigned(FOnReplace) and FOnReplace(ExtractFileName(FFitView.Home.Path)))) then
    EndWork(haAborted, '')
  else
    FWorker.Save(FFitView, FText);
end;

end.
