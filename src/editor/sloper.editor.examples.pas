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

// The user guide's examples each desktop app lists in its Files tab, by their
// place in the examples folder (TAppPaths.ExampleDir), and the captions the
// web apps show for them too (issue #504). The examples are never written to:
// an app opens one as a new file, or copies it with the files it reads.
unit Sloper.Editor.Examples;

{$mode ObjFPC}{$H+}

interface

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
  rsExampleCircleSkirt = 'Circle skirt';
  rsExampleToteBag = 'Tote bag';
  rsExampleCardWallet = 'Card wallet';
  // The measurement files
  rsMeasureExamplePerson = 'One person (Sam)';
  rsMeasureExampleSizeTable = 'Size table: women''s 8 to 16';
  rsMeasureExampleSkirt = 'Skirt block tutorial';
  rsMeasureExampleBodice = 'Bodice block tutorial';

type
  TExample = record
    Caption: string;
    // Its place in the examples folder, with / on every system
    Path: string;
    // The files it reads, and those they read, in the same form
    Sources: array of string;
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

implementation

uses
  SysUtils, Sloper.Core.AppPaths;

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
    Example(rsExampleCircleSkirt, 'circle-skirt/circle-skirt.slayout', ['circle-skirt/circle-skirt.sloper', 'measurements/size-table.slm'])];
end;

function DrapeExamples: TExampleArray;
begin
  Result := [
    Example(rsExampleSkirtBlock, 'skirt-block/skirt-block.sdrape', ['skirt-block/skirt-block.sloper', 'skirt-block/skirt.slm']),
    Example(rsExampleBodiceBlock, 'bodice-block/bodice-block.sdrape', ['bodice-block/bodice-block.sloper', 'bodice-block/bodice.slm']),
    Example(rsExampleBodiceCurvePaths, 'bodice-curve-paths/bodice-curve-paths.sdrape', ['bodice-curve-paths/bodice-curve-paths.sloper',
    'measurements/size-table.slm']),
    Example(rsExampleCircleSkirt, 'circle-skirt/circle-skirt.sdrape', ['circle-skirt/circle-skirt.sloper', 'measurements/size-table.slm']),
    Example(rsExampleToteBag, 'tote-bag/tote-bag.sdrape', ['tote-bag/tote-bag.sloper'])];
end;

function ExampleFile(const Path: string): string;
begin
  Result := TAppPaths.ExampleDir;
  if Result <> '' then
    Result := ConcatPaths([Result, SetDirSeparators(Path)]);
end;

end.
