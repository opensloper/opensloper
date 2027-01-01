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

// Opens a Seamly2D pattern as a new pattern with its measurements, for the
// design app and the API, and the report a window shows after it (issue #607).
// The design is in documents/design/seamly-import.md.
unit Sloper.Editor.SeamlyImport;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.SeamlyPattern, Sloper.Document.PatternDocument;

type
  TSeamlyPatternFile = record
    // The pattern, as a file or, with no Path, as Text
    Path: string;
    Text: string;
    // The measurement file to use, ours or Seamly2D's; '' for the one beside Path
    Measurements: string;
    // A size in it; '' for its first
    Size: string;
  end;

  TSeamlyImport = record
    Report: TSeamlyPatternReport;
    // The measurement file used, or ''
    UsedMeasurements: string;
    // What changed in converting it
    MeasurementNotes: TStringArray;
    // Why the one beside the pattern was not used, or ''
    MeasurementError: string;
  end;

// Opens it in place of the document's pattern, unsaved and with no file name.
// Nothing is written: a converted measurement file is put beside the pattern
// on its first save. On failure the open pattern is unchanged.
function OpenSeamlyPattern(Document: TPatternDocument; const Source: TSeamlyPatternFile; out Import: TSeamlyImport;
  out ErrorMessage: string): boolean;
// Whether to ask the user for the measurement file: the pattern names one, which
// is not beside it, and needs it
function NeedsMeasurementFile(const Import: TSeamlyImport): boolean;
// What a window shows after the import, a line each: what was lost first, and
// the names changed, often the most, last
function SeamlyImportLines(const Import: TSeamlyImport): TStringArray;

resourcestring
  rsImportMeasurementNotes = 'Changed in the measurements: %d';
  rsImportAllDone = 'Everything in the pattern was imported.';
  rsImportMeasurementsUsed = 'Its measurements are from %s.';
  rsImportMeasurementsUnread = 'The measurement file beside it was not used: %s';
  rsImportMeasurementsNone = 'It was imported without its measurements, so the drawing could not be checked.';

implementation

uses
  Sloper.Core.AppPaths, Sloper.Core.Catalogue, Sloper.Core.FileLimits, Sloper.Core.JSON, Sloper.Core.Measurements, Sloper.Core.Pattern,
  Sloper.Core.PatternFile, Sloper.Core.SeamlyFormat, Sloper.Core.Version;

// The measurement file for an imported pattern, as the text of one of ours and
// the name the pattern gives it. Notes is what changed in converting one of
// Seamly2D's.
function ReadImportedSet(const FileName: string; Catalogue: TCatalogue; Measurements: TMeasurementSet; out SetName: string;
  out Notes: TStringArray; out ErrorMessage: string): boolean;
var
  Report: TImportReport;
  MultiSize: boolean;
begin
  Notes := nil;
  SetName := ExpandFileName(FileName);
  if not SeamlyFileKind(FileName, MultiSize) then
    Exit(Measurements.LoadFromFile(FileName, ErrorMessage));
  // Beside the pattern, wherever it is first saved
  SetName := ChangeFileExt(ExtractFileName(FileName), MEASUREMENT_FILE_EXT);
  Result := ImportSeamlyFile(FileName, Catalogue, Measurements, Report, ErrorMessage);
  if Result then
    Notes := Concat(Report.Corrected, Report.Notes);
end;

function OpenSeamlyPattern(Document: TPatternDocument; const Source: TSeamlyPatternFile; out Import: TSeamlyImport;
  out ErrorMessage: string): boolean;
var
  Text, SetFile, SetText, SetName: string;
  Catalogue: TCatalogue;
  Measurements: TMeasurementSet;
  Pattern: TPattern;
begin
  Import := Default(TSeamlyImport);
  Text := Source.Text;
  if Source.Path = '' then
    Result := CheckFileSize(Text, PATTERN_MAX_BYTES, rsLimitPattern, ErrorMessage)
  else
    Result := ReadTextFileWithin(Source.Path, PATTERN_MAX_BYTES, rsLimitPattern, Text, ErrorMessage);
  if not Result then
    Exit;
  Result := False;
  SetText := '';
  SetFile := Source.Measurements;
  Pattern := nil;
  Measurements := nil;
  Catalogue := TCatalogue.Create;
  try
    Measurements := TMeasurementSet.Create;
    Pattern := TPattern.Create;
    if not Catalogue.LoadFromFile(TAppPaths.CatalogueFile, ErrorMessage) or not
      ImportSeamlyPattern(Text, Catalogue, Pattern, Import.Report, ErrorMessage) then
      Exit;
    if SetFile <> '' then
    begin
      if not ReadImportedSet(SetFile, Catalogue, Measurements, SetName, Import.MeasurementNotes, ErrorMessage) then
        Exit;
    end
    else if Source.Path <> '' then
    begin
      SetFile := MeasurementsBesidePattern(Source.Path, Import.Report.MeasurementFile);
      // One not asked for is only said when it cannot be read
      if (SetFile <> '') and not ReadImportedSet(SetFile, Catalogue, Measurements, SetName, Import.MeasurementNotes, Import.MeasurementError) then
        SetFile := '';
    end;
    if (Source.Size <> '') and ((SetFile = '') or not Measurements.SelectSize(Source.Size)) then
    begin
      ErrorMessage := Format(rsMeasurementUnknownSize, [Source.Size]);
      Exit;
    end;
    if SetFile <> '' then
    begin
      // Again, as which crossing Seamly2D takes depends on the measurements
      Pattern.Measurements := Measurements;
      if not ImportSeamlyPattern(Text, Catalogue, Pattern, Import.Report, ErrorMessage) then
        Exit;
      Pattern.MeasurementFile := SetName;
      // A file of ours is read from where it is
      if SetName = ExtractFileName(SetName) then
        SetText := Measurements.SaveToText;
    end;
    if not Document.OpenUnsaved('', SavePatternToText(Pattern), SetText, ErrorMessage) then
      Exit;
  finally
    // The pattern reads the measurement set, so it goes first
    FreeAndNil(Pattern);
    FreeAndNil(Measurements);
    FreeAndNil(Catalogue);
  end;
  Import.UsedMeasurements := SetFile;
  if Source.Size <> '' then
    Document.SelectMeasurementSize(Source.Size);
  Result := True;
end;

function NeedsMeasurementFile(const Import: TSeamlyImport): boolean;
begin
  Result := (Import.UsedMeasurements = '') and (Import.MeasurementError = '') and (Import.Report.MeasurementFile <> '') and
    (Length(Import.Report.Missing) > 0);
end;

function SeamlyImportLines(const Import: TSeamlyImport): TStringArray;

  procedure Add(const Line: string);
  begin
    Insert(Line, Result, Length(Result));
  end;

  procedure AddSection(const Heading: string; const Lines: TStringArray);
  var
    Line: string;
  begin
    if Length(Lines) = 0 then
      Exit;
    Add('');
    Add(Format(Heading, [Length(Lines)]));
    for Line in Lines do
      Add('  ' + Line);
  end;

begin
  Result := nil;
  if Length(Import.Report.LeftOut) = 0 then
    Add(rsImportAllDone);
  if Import.UsedMeasurements <> '' then
    Add(Format(rsImportMeasurementsUsed, [ExtractFileName(Import.UsedMeasurements)]))
  else
  begin
    if Import.MeasurementError <> '' then
      Add(Format(rsImportMeasurementsUnread, [Import.MeasurementError]));
    if Length(Import.Report.Missing) > 0 then
      Add(rsImportMeasurementsNone);
  end;
  AddSection(rsImportLeftOut, Import.Report.LeftOut);
  AddSection(rsImportProblems, Import.Report.Problems);
  AddSection(rsImportNotes, Import.Report.Notes);
  // Without any, that is every one the pattern uses
  if Import.UsedMeasurements <> '' then
    AddSection(rsImportMissing, Import.Report.Missing);
  AddSection(rsImportMeasurementNotes, Import.MeasurementNotes);
  AddSection(rsImportRenamed, Import.Report.Renamed);
  // No blank line above the first section when nothing is said before it
  if (Length(Result) > 0) and (Result[0] = '') then
    Delete(Result, 0, 1);
end;

end.
