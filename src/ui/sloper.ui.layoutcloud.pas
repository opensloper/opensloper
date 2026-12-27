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

// The publish app's layout and cloud storage (issue #521), as TSourcesCloud
unit Sloper.UI.LayoutCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.PatternSources, Sloper.Output.LayoutDocument, Sloper.UI.SourcesCloud;

type
  TLayoutCloud = class(TSourcesCloud)
  private
    FDocument: TLayoutDocument;
  protected
    function DocumentFile: string; override;
    function DocumentGeneration: integer; override;
    function Extension: string; override;
    function Sources: TPatternSourceList; override;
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
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TLayoutDocument);
    function Modified: boolean; override;
  end;

implementation

uses
  Sloper.Editor.Captions, Sloper.Net.CloudFiles, Sloper.Output.Layout;

constructor TLayoutCloud.Create(ADocument: TLayoutDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FDocument.Layout.UnnamedFolder := CloudFolder;
end;

function TLayoutCloud.DocumentFile: string;
begin
  Result := FDocument.Layout.FileName;
end;

function TLayoutCloud.DocumentGeneration: integer;
begin
  Result := FDocument.Generation;
end;

function TLayoutCloud.Extension: string;
begin
  Result := LAYOUT_EXTENSION;
end;

function TLayoutCloud.Sources: TPatternSourceList;
begin
  Result := FDocument.Layout.Sources;
end;

function TLayoutCloud.UsedPaths: TStringArray;
begin
  Result := FDocument.Layout.UsedSourcePaths;
end;

function TLayoutCloud.ChangeOpen: boolean;
begin
  Result := FDocument.ChangeOpen;
end;

function TLayoutCloud.OpenHere(const FileName: string; out ErrorMessage: string): boolean;
begin
  Result := FDocument.Open(FileName, ErrorMessage);
end;

procedure TLayoutCloud.NewForPattern(const PatternFile: string);
begin
  FDocument.NewForPattern(PatternFile);
end;

function TLayoutCloud.TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string;
begin
  Result := FDocument.TextFor(FileName, FromFiles, ToFiles);
end;

procedure TLayoutCloud.SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray);
begin
  FDocument.SavedAs(FileName, Text, FromFiles, ToFiles);
end;

function TLayoutCloud.SnapshotText: string;
begin
  Result := FDocument.Layout.SaveToText;
end;

function TLayoutCloud.FileText: string;
begin
  Result := FDocument.FileText;
end;

function TLayoutCloud.OpenUnsaved(const FileName, Text: string; ReplacesOther: boolean; out ErrorMessage: string): boolean;
begin
  Result := FDocument.OpenUnsaved(FileName, Text, ReplacesOther, ErrorMessage);
end;

function TLayoutCloud.Modified: boolean;
begin
  Result := FDocument.Modified;
end;

function TLayoutCloud.NotSavedText: string;
begin
  Result := rsCloudSourcesNotSaved;
end;

end.
