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
  SysUtils, Sloper.Core.PatternSources, Sloper.Document.DrapeDocument, Sloper.UI.SourcesCloud;

type
  TDrapeCloud = class(TSourcesCloud)
  private
    FDocument: TDrapeDocument;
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
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TDrapeDocument);
  end;

resourcestring
  rsCloudDrapeNotSaved = '%s was not saved: in cloud storage a drape''s patterns and measurement files must be ' +
    'in its folder';

implementation

uses
  Sloper.Core.DrapeFile, Sloper.Net.CloudFiles;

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

function TDrapeCloud.NotSavedText: string;
begin
  Result := rsCloudDrapeNotSaved;
end;

end.
