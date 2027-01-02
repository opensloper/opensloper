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

// The limits of the file formats: the most characters a text member holds,
// the most items in a list and the largest file, for patterns, measurements,
// layouts and drapes, with the checks that refuse a value over one. The
// member tables (Sloper.Core.FileInfo, Sloper.Core.OperationInfo) give each
// member its limit from here, so the reference pages and schemas show them.
// See Data standards in the design. No LCL dependency.
unit Sloper.Core.FileLimits;

{$mode ObjFPC}{$H+}

interface

uses
  fpjson;

const
  // Text, in characters (code points)
  NAME_MAX_LENGTH = 64;
  SUFFIX_MAX_LENGTH = 16;
  SIZE_NAME_MAX_LENGTH = 32;
  TITLE_MAX_LENGTH = 100;
  // A font, paper, profile or material name, or a page's caption
  SHORT_TEXT_MAX_LENGTH = 64;
  // A formula as stored, in ID form
  FORMULA_MAX_LENGTH = 1000;
  DESCRIPTION_MAX_LENGTH = 500;
  NOTE_TEXT_MAX_LENGTH = 2000;
  NOTES_MAX_LENGTH = 10000;
  FILE_PATH_MAX_LENGTH = 1024;
  IDENTITY_MAX_LENGTH = 64;
  // #rrggbb
  COLOR_MAX_LENGTH = 7;
  // A stamp's path data
  DRAWING_DATA_MAX_LENGTH = 1000000;
  // A drape export's hash: SHA-1 in hex
  HASH_MAX_LENGTH = 40;
  // A drape object's name: the pattern file's name, the piece's and its copy
  DRAPE_OBJECT_NAME_MAX_LENGTH = FILE_PATH_MAX_LENGTH + NAME_MAX_LENGTH + SUFFIX_MAX_LENGTH;

  // Lists, in items
  OBJECTS_MAX_ITEMS = 20000;
  VARIABLES_MAX_ITEMS = 2000;
  MATERIALS_MAX_ITEMS = 100;
  // A piece's outline, a curve path's points or an offset edge's run
  PATH_MAX_ITEMS = 2000;
  // A piece's notches, markings or darts
  MARKS_MAX_ITEMS = 500;
  DRAWING_PATHS_MAX_ITEMS = 1000;
  // A list of object IDs, which can name every object
  ID_LIST_MAX_ITEMS = OBJECTS_MAX_ITEMS;
  MEASUREMENTS_MAX_ITEMS = 2000;
  SIZES_MAX_ITEMS = 100;
  // Sizes of all a layout's sources together, as each is a pattern to work out
  NEST_SIZES_MAX_ITEMS = 2 * SIZES_MAX_ITEMS;
  SOURCES_MAX_ITEMS = 100;
  PLACEMENTS_MAX_ITEMS = 5000;
  SHEET_NOTES_MAX_ITEMS = 200;
  EXCLUDED_PAGES_MAX_ITEMS = 1000;
  // The vertices of one object of a drape result
  MESH_VERTICES_MAX_ITEMS = 200000;
  // The triangles of one mesh: a flat mesh has fewer than two a vertex
  MESH_TRIANGLES_MAX_ITEMS = 2 * MESH_VERTICES_MAX_ITEMS;
  // The lines of a copy's fit summary
  FIT_SUMMARY_MAX_ITEMS = 10;
  // Any list without a limit of its own
  LIST_MAX_ITEMS = 1000;

  // Whole files, in bytes
  PATTERN_MAX_BYTES = 32 * 1024 * 1024;
  LAYOUT_MAX_BYTES = PATTERN_MAX_BYTES;
  DRAPE_MAX_BYTES = PATTERN_MAX_BYTES;
  MEASUREMENTS_MAX_BYTES = 4 * 1024 * 1024;
  // What Blender writes after a drape: every vertex, as text
  DRAPE_RESULT_MAX_BYTES = 256 * 1024 * 1024;
  // A drape export's scene or pieces, read back to drape again: as large
  DRAPE_EXPORT_MAX_BYTES = DRAPE_RESULT_MAX_BYTES;
  // A drape's fit, to look at on the web: its meshes, worked out
  FIT_VIEW_MAX_BYTES = DRAPE_RESULT_MAX_BYTES;

  // The largest number, mm or degrees, either way from 0, that a drape file,
  // its export, its result or an edit to a drape may hold: far beyond any
  // body, and small enough that the placement maths cannot overflow
  DRAPE_MAX_NUMBER = 1000000;

type
  // The kinds of text an edit box can hold, for its most characters
  TTextLimit = (tlName, tlSuffix, tlSizeName, tlTitle, tlShortText, tlFormula, tlDescription, tlNoteText, tlNotes, tlFilePath);

const
  // The names the apps' tables methods give the limits by, for the web's boxes
  TEXT_LIMIT_NAMES: array[TTextLimit] of string = ('name', 'suffix', 'sizeName', 'title', 'shortText', 'formula',
    'description', 'noteText', 'notes', 'filePath');
  TEXT_LIMITS: array[TTextLimit] of integer = (NAME_MAX_LENGTH, SUFFIX_MAX_LENGTH, SIZE_NAME_MAX_LENGTH, TITLE_MAX_LENGTH,
    SHORT_TEXT_MAX_LENGTH, FORMULA_MAX_LENGTH, DESCRIPTION_MAX_LENGTH, NOTE_TEXT_MAX_LENGTH, NOTES_MAX_LENGTH,
    FILE_PATH_MAX_LENGTH);

// The characters of UTF-8 text: its code points, not its bytes
function CharacterCount(const Text: string): integer;
// Text cut to its first MaxLength characters, never inside one
function ShortenedText(const Text: string; MaxLength: integer): string;
// True when Text has at most MaxLength characters; else Message says so,
// naming the member as What gives it ("Object 6's name")
function CheckTextLength(const Text: string; MaxLength: integer; const What: string; out Message: string): boolean;
// True when a list of Count items is within MaxItems; else Message says so
function CheckListLength(Count, MaxItems: integer; const What: string; out Message: string): boolean;
// True when a file's Text is at most MaxBytes; else Message says so, naming
// the kind of file as KindName gives it (rsLimitPattern)
function CheckFileSize(const Text: string; MaxBytes: integer; const KindName: string; out Message: string): boolean;
// The text of FileName, when it is at most MaxBytes; else False with a
// message as CheckFileSize gives it, before any of it is read
function ReadTextFileWithin(const FileName: string; MaxBytes: integer; const KindName: string; out Text: string;
  out Message: string): boolean;
// Each text limit by its name in TEXT_LIMIT_NAMES: {"name": 64, …}
function TextLimitsToJSON: TJSONObject;

resourcestring
  rsLimitTextLength = '%s has %d characters; the most is %d';
  rsLimitListLength = '%s has %d items; the most is %d';
  rsLimitFileSize = 'The file is %s; the most a %s can be is %s';
  rsLimitMegabytes = '%s MB';
  rsLimitPattern = 'pattern';
  rsLimitMeasurements = 'measurement file';
  rsLimitLayout = 'layout';
  rsLimitDrape = 'drape';
  rsLimitDrapeResult = 'drape result';
  rsLimitDrapeExport = 'drape export';
  rsLimitFitView = 'fit view';

implementation

uses
  SysUtils, Math, Sloper.Core.JSON;

const
  // The top two bits of a byte that continues a UTF-8 character
  UTF8_CONTINUATION_MASK = $C0;
  UTF8_CONTINUATION = $80;
  BYTES_PER_MEGABYTE = 1024 * 1024;
  // Sizes are given to a tenth of a megabyte, rounded up, so a file just
  // over a limit never reads as the limit
  MEGABYTE_TENTHS = 10;

function CharacterCount(const Text: string): integer;
var
  Index: integer;
begin
  Result := 0;
  for Index := 1 to Length(Text) do
    if (Ord(Text[Index]) and UTF8_CONTINUATION_MASK) <> UTF8_CONTINUATION then
      Inc(Result);
end;

function ShortenedText(const Text: string; MaxLength: integer): string;
var
  Index, Count: integer;
begin
  Count := 0;
  for Index := 1 to Length(Text) do
    if (Ord(Text[Index]) and UTF8_CONTINUATION_MASK) <> UTF8_CONTINUATION then
    begin
      Inc(Count);
      if Count > MaxLength then
        Exit(Copy(Text, 1, Index - 1));
    end;
  Result := Text;
end;

function CheckTextLength(const Text: string; MaxLength: integer; const What: string; out Message: string): boolean;
var
  Count: integer;
begin
  Message := '';
  // A character is at least one byte, so short text needs no counting
  if Length(Text) <= MaxLength then
    Exit(True);
  Count := CharacterCount(Text);
  Result := Count <= MaxLength;
  if not Result then
    Message := Format(rsLimitTextLength, [What, Count, MaxLength]);
end;

function CheckListLength(Count, MaxItems: integer; const What: string; out Message: string): boolean;
begin
  Message := '';
  Result := Count <= MaxItems;
  if not Result then
    Message := Format(rsLimitListLength, [What, Count, MaxItems]);
end;


function MegabytesText(Bytes: int64): string;
begin
  Result := Format(rsLimitMegabytes, [FormatFloat('0.#', Ceil(Bytes / BYTES_PER_MEGABYTE * MEGABYTE_TENTHS) /
    MEGABYTE_TENTHS)]);
end;

function CheckFileSize(const Text: string; MaxBytes: integer; const KindName: string; out Message: string): boolean;
begin
  Message := '';
  Result := Length(Text) <= MaxBytes;
  if not Result then
    Message := Format(rsLimitFileSize, [MegabytesText(Length(Text)), KindName, MegabytesText(MaxBytes)]);
end;

function ReadTextFileWithin(const FileName: string; MaxBytes: integer; const KindName: string; out Text: string;
  out Message: string): boolean;
var
  Found: TSearchRec;
begin
  Text := '';
  Message := '';
  if FindFirst(FileName, faAnyFile, Found) = 0 then
  try
    if Found.Size > MaxBytes then
    begin
      Message := Format(rsLimitFileSize, [MegabytesText(Found.Size), KindName, MegabytesText(MaxBytes)]);
      Exit(False);
    end;
  finally
    FindClose(Found);
  end;
  // Checked again, as the file may have grown since
  Result := ReadTextFile(FileName, Text, Message) and CheckFileSize(Text, MaxBytes, KindName, Message);
  if not Result then
    Text := '';
end;

function TextLimitsToJSON: TJSONObject;
var
  Limit: TTextLimit;
begin
  Result := TJSONObject.Create;
  for Limit in TTextLimit do
    Result.Integers[TEXT_LIMIT_NAMES[Limit]] := TEXT_LIMITS[Limit];
end;

end.
