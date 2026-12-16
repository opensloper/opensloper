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

// Checks one file on its own, as the apps load it, with every check and
// limit and no other file: opensloper-cli validate and the Automation API's
// validate say the same through it. No LCL dependency.
unit Sloper.API.Validate;

{$mode ObjFPC}{$H+}

interface

// Loads Text as the apps load a file of this format, with every check and
// limit; ErrorMessage says why it is not valid
function ValidText(const FormatName, Text: string; out ErrorMessage: string): boolean;
// The format a file is in: by its extension, so the loader checks its size
// before reading it, or else by its format member. FileName may be '' for a
// text with no file
function FileFormatOf(const FileName, Text: string; out FormatName, ErrorMessage: string): boolean;

resourcestring
  rsValidateNoFormat = 'The file does not say which format it is in; use a .sloper, .slm, .slayout or .sdrape file';
  rsValidateUnknownFormat = 'The file''s format "%s" is not a pattern, measurements, layout, drape or fit view';

implementation

uses
  SysUtils, fpjson, Sloper.Core.JSON, Sloper.Core.Version, Sloper.Core.Measurements, Sloper.Core.Pattern,
  Sloper.Core.PatternFile, Sloper.Output.Layout, Sloper.Core.DrapeFile, Sloper.Core.FitView;

function ValidText(const FormatName, Text: string; out ErrorMessage: string): boolean;
var
  Pattern: TPattern;
  Measurements: TMeasurementSet;
  Layout: TLayout;
  Drape: TDrape;
  View: TFitView;
begin
  if FormatName = PATTERN_FORMAT then
  begin
    Pattern := TPattern.Create;
    try
      Result := LoadPatternFromText(Pattern, Text, ErrorMessage);
    finally
      FreeAndNil(Pattern);
    end;
  end
  else if FormatName = MEASUREMENT_FORMAT then
  begin
    Measurements := TMeasurementSet.Create;
    try
      Result := Measurements.LoadFromText(Text, ErrorMessage);
    finally
      FreeAndNil(Measurements);
    end;
  end
  else if FormatName = LAYOUT_FORMAT then
  begin
    Layout := TLayout.Create;
    try
      Result := Layout.LoadFromText(Text, ErrorMessage);
    finally
      FreeAndNil(Layout);
    end;
  end
  else if FormatName = DRAPE_FORMAT then
  begin
    Drape := TDrape.Create;
    try
      Result := Drape.LoadFromText(Text, ErrorMessage);
    finally
      FreeAndNil(Drape);
    end;
  end
  else if FormatName = FIT_VIEW_FORMAT then
    Result := ReadFitView(Text, View, ErrorMessage)
  else
  begin
    ErrorMessage := Format(rsValidateUnknownFormat, [FormatName]);
    Result := False;
  end;
end;

// The format a file is in: by its extension, so the loader checks its size
// before reading it, or else by its format member
function FileFormatOf(const FileName, Text: string; out FormatName, ErrorMessage: string): boolean;
var
  Root: TJSONObject;
  Extension: string;
begin
  Extension := LowerCase(ExtractFileExt(FileName));
  if Extension = PATTERN_FILE_EXT then
    FormatName := PATTERN_FORMAT
  else if Extension = MEASUREMENT_FILE_EXT then
    FormatName := MEASUREMENT_FORMAT
  else if Extension = LAYOUT_EXTENSION then
    FormatName := LAYOUT_FORMAT
  else if Extension = DRAPE_EXTENSION then
    FormatName := DRAPE_FORMAT
  else if LowerCase(FileName).EndsWith(FIT_VIEW_EXTENSION) then
    FormatName := FIT_VIEW_FORMAT
  else
    FormatName := '';
  if FormatName <> '' then
    Exit(True);
  Result := ParseJSONObject(Text, Root, ErrorMessage);
  if not Result then
    Exit;
  try
    Result := GetJSONString(Root, 'format', FormatName) and (FormatName <> '');
    if not Result then
      ErrorMessage := rsValidateNoFormat;
  finally
    FreeAndNil(Root);
  end;
end;

end.
