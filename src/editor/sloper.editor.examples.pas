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

// The user guide's examples each desktop app lists in its Examples tab, by their
// place in the examples folder (TAppPaths.ExampleDir), and the captions the
// web apps show for them too (issue #504). The examples are never written to:
// an app opens one as a new file, or copies it with the files it reads.
unit Sloper.Editor.Examples;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Document.PatternDocument, Sloper.Document.MeasurementDocument;

resourcestring
  // The patterns, and the layouts and drapes of them
  rsExampleSkirtBlock = 'Skirt block (tutorial)';
  rsExampleSkirtDarts = 'Skirt block: darts';
  rsExampleSkirtZip = 'Skirt block: zip';
  rsExampleSkirtHem = 'Skirt block: hem';
  rsExampleBodiceBlock = 'Bodice block (tutorial)';
  rsExampleBodiceFacing = 'Bodice block: facing';
  rsExampleBodiceButtons = 'Bodice block: buttons';
  rsExampleBodiceCurvePaths = 'Bodice block with curve paths';
  rsExampleBodiceSleeve = 'Bodice and sleeve block';
  rsExampleTShirt = 'T-shirt';
  // The layout of every size over each other
  rsExampleTShirtSizes = 'T-shirt, sizes 8 to 16';
  rsExampleTrouserBlock = 'Trouser block';
  rsExampleCircleSkirt = 'Circle skirt';
  rsExampleToteBag = 'Tote bag';
  rsExampleCardWallet = 'Card wallet';
  // The measurement files
  rsMeasureExamplePerson = 'One person (Sam)';
  rsMeasureExampleSizeTable = 'Size table: women''s 8 to 16';
  rsMeasureExampleSkirt = 'Skirt block tutorial';
  rsMeasureExampleBodice = 'Bodice block tutorial';
  rsExampleOwnFolder = 'That is the folder the examples come from, which is never changed: choose another';

type
  TExample = record
    Caption: string;
    // Its place in the examples folder, with / on every system
    Path: string;
    // The files it reads, and those they read, in the same form
    Sources: TStringArray;
  end;

  TExampleArray = array of TExample;

// Patterns, for the design app
function PatternExamples: TExampleArray;
// Measurement files, for the measurements app
function MeasurementExamples: TExampleArray;
// Layouts, for the publish app
function LayoutExamples: TExampleArray;
// Drapes, for the drape app
function DrapeExamples: TExampleArray;
// The file at Path in the examples folder; '' when the folder is not there
function ExampleFile(const Path: string): string;
// Opens a pattern as a new file with no name and nothing to save yet. Its
// measurement file is given as text under its bare name, so the first save
// puts it beside the pattern. On failure the open pattern is unchanged.
function OpenPatternExample(Document: TPatternDocument; const Example: TExample; out ErrorMessage: string): boolean;
// The same for a measurement file
function OpenMeasurementExample(Document: TMeasurementDocument; const Example: TExample; out ErrorMessage: string): boolean;
// Copies an example and the files it reads into Folder, at their places in the
// examples folder, for a layout or drape, which finds its files by path.
// Target is the example's copy there. A file already there is never written
// over; Kept names those that differ from the example's. False when a file
// cannot be read, before any is written, or cannot be written, or when Folder
// is the examples' own.
function CopyExampleFiles(const Example: TExample; const Folder: string; out Target: string; out Kept: TStringArray;
  out ErrorMessage: string): boolean;

implementation

uses
  Sloper.Core.AppPaths, Sloper.Core.JSON, Sloper.Core.Measurements;

function Example(const Caption, Path: string; const Sources: array of string): TExample;
var
  Index: integer;
begin
  Result.Caption := Caption;
  Result.Path := Path;
  Result.Sources := nil;
  SetLength(Result.Sources, Length(Sources));
  for Index := 0 to High(Sources) do
    Result.Sources[Index] := Sources[Index];
end;

function PatternExamples: TExampleArray;
begin
  Result := [
    Example(rsExampleSkirtBlock, 'skirt-block/skirt-block.sloper', ['skirt-block/skirt.slm']),
    Example(rsExampleSkirtDarts, 'skirt-block/skirt-darts.sloper', ['skirt-block/skirt.slm']),
    Example(rsExampleSkirtZip, 'skirt-block/skirt-zip.sloper', ['skirt-block/skirt.slm']),
    Example(rsExampleSkirtHem, 'skirt-block/skirt-hem.sloper', ['skirt-block/skirt.slm']),
    Example(rsExampleBodiceBlock, 'bodice-block/bodice-block.sloper', ['bodice-block/bodice.slm']),
    Example(rsExampleBodiceFacing, 'bodice-block/bodice-facing.sloper', ['bodice-block/bodice.slm']),
    Example(rsExampleBodiceButtons, 'bodice-block/bodice-buttons.sloper', ['bodice-block/bodice.slm']),
    Example(rsExampleBodiceCurvePaths, 'bodice-curve-paths/bodice-curve-paths.sloper', ['measurements/size-table.slm']),
    Example(rsExampleBodiceSleeve, 'bodice-sleeve/bodice-sleeve.sloper', ['measurements/size-table.slm']),
    Example(rsExampleTShirt, 't-shirt/t-shirt.sloper', ['measurements/size-table.slm']),
    Example(rsExampleTrouserBlock, 'trouser-block/trouser-block.sloper', ['measurements/size-table.slm']),
    Example(rsExampleCircleSkirt, 'circle-skirt/circle-skirt.sloper', ['measurements/size-table.slm']),
    Example(rsExampleToteBag, 'tote-bag/tote-bag.sloper', []),
    Example(rsExampleCardWallet, 'card-wallet/card-wallet.sloper', [])];
end;

function MeasurementExamples: TExampleArray;
begin
  Result := [
    Example(rsMeasureExamplePerson, 'measurements/person.slm', []),
    Example(rsMeasureExampleSizeTable, 'measurements/size-table.slm', []),
    Example(rsMeasureExampleSkirt, 'skirt-block/skirt.slm', []),
    Example(rsMeasureExampleBodice, 'bodice-block/bodice.slm', [])];
end;

function LayoutExamples: TExampleArray;
begin
  Result := [
    Example(rsExampleCircleSkirt, 'circle-skirt/circle-skirt.slayout', ['circle-skirt/circle-skirt.sloper', 'measurements/size-table.slm']),
    Example(rsExampleTShirtSizes, 't-shirt/t-shirt.slayout', ['t-shirt/t-shirt.sloper', 'measurements/size-table.slm'])];
end;

function DrapeExamples: TExampleArray;
begin
  Result := [
    Example(rsExampleSkirtBlock, 'skirt-block/skirt-block.sdrape', ['skirt-block/skirt-block.sloper', 'skirt-block/skirt.slm']),
    Example(rsExampleBodiceBlock, 'bodice-block/bodice-block.sdrape', ['bodice-block/bodice-block.sloper', 'bodice-block/bodice.slm']),
    Example(rsExampleBodiceCurvePaths, 'bodice-curve-paths/bodice-curve-paths.sdrape', ['bodice-curve-paths/bodice-curve-paths.sloper',
    'measurements/size-table.slm']),
    Example(rsExampleBodiceSleeve, 'bodice-sleeve/bodice-sleeve.sdrape', ['bodice-sleeve/bodice-sleeve.sloper', 'measurements/size-table.slm']),
    Example(rsExampleTShirt, 't-shirt/t-shirt.sdrape', ['t-shirt/t-shirt.sloper', 'measurements/size-table.slm']),
    Example(rsExampleTrouserBlock, 'trouser-block/trouser-block.sdrape', ['trouser-block/trouser-block.sloper', 'measurements/size-table.slm']),
    Example(rsExampleCircleSkirt, 'circle-skirt/circle-skirt.sdrape', ['circle-skirt/circle-skirt.sloper', 'measurements/size-table.slm']),
    Example(rsExampleToteBag, 'tote-bag/tote-bag.sdrape', ['tote-bag/tote-bag.sloper'])];
end;

function ExampleFile(const Path: string): string;
begin
  Result := TAppPaths.ExampleDir;
  if Result <> '' then
    Result := ConcatPaths([Result, SetDirSeparators(Path)]);
end;

function OpenPatternExample(Document: TPatternDocument; const Example: TExample; out ErrorMessage: string): boolean;
var
  Text, SetText, SetPath: string;
  Checked: TMeasurementSet;
begin
  if not ReadTextFile(ExampleFile(Example.Path), Text, ErrorMessage) then
    Exit(False);
  SetPath := '';
  SetText := '';
  if Length(Example.Sources) > 0 then
  begin
    SetPath := ExampleFile(Example.Sources[0]);
    // Read before the pattern opens, so a bad file leaves the open one alone
    Checked := TMeasurementSet.Create;
    try
      if not ReadTextFile(SetPath, SetText, ErrorMessage) or not Checked.LoadFromText(SetText, ErrorMessage) then
        Exit(False);
    finally
      FreeAndNil(Checked);
    end;
  end;
  if not Document.LoadFromText(Text, ErrorMessage) then
    Exit(False);
  Result := (SetPath = '') or Document.UseMeasurementsText(SetText, ExtractFileName(SetPath), ErrorMessage);
  // The set's new place is no change of the user's
  Document.MarkSaved;
end;

function OpenMeasurementExample(Document: TMeasurementDocument; const Example: TExample; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Result := ReadTextFile(ExampleFile(Example.Path), Text, ErrorMessage) and Document.OpenText(Text, ErrorMessage);
end;

function CopyExampleFiles(const Example: TExample; const Folder: string; out Target: string; out Kept: TStringArray;
  out ErrorMessage: string): boolean;
var
  Paths, Texts: TStringArray;
  Index: integer;
  Copied, ThereText, Reason: string;
begin
  Result := False;
  ErrorMessage := '';
  Kept := nil;
  Target := ConcatPaths([ExpandFileName(Folder), SetDirSeparators(Example.Path)]);
  if SameFileName(Target, ExpandFileName(ExampleFile(Example.Path))) then
  begin
    ErrorMessage := rsExampleOwnFolder;
    Exit;
  end;
  Paths := Concat(Example.Sources, [Example.Path]);
  Texts := nil;
  SetLength(Texts, Length(Paths));
  for Index := 0 to High(Paths) do
    if not ReadTextFile(ExampleFile(Paths[Index]), Texts[Index], ErrorMessage) then
      Exit;
  for Index := 0 to High(Paths) do
  begin
    Copied := ConcatPaths([ExpandFileName(Folder), SetDirSeparators(Paths[Index])]);
    if FileExists(Copied) then
    begin
      if not ReadTextFile(Copied, ThereText, Reason) or (ThereText <> Texts[Index]) then
        Insert(SetDirSeparators(Paths[Index]), Kept, Length(Kept));
    end
    else
    begin
      // A folder that cannot be made is reported by the write
      ForceDirectories(ExtractFileDir(Copied));
      if not WriteTextFileAtomic(Copied, Texts[Index], ErrorMessage) then
        Exit;
    end;
  end;
  Result := True;
end;

end.
