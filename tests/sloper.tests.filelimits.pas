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

// Tests of the file formats' limits: counting characters, the checks' messages
// and each loader refusing a file over a limit.
unit Sloper.Tests.FileLimits;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase;

type
  TTestFileLimits = class(TOSTestCase)
  published
    procedure TestCharacterCount;
    procedure TestTextAtTheLimit;
    procedure TestTextOverTheLimit;
    procedure TestTextCountsCharactersNotBytes;
    procedure TestListLength;
    procedure TestFileSize;
    // A file over its limit is refused before it is read
    procedure TestReadFileWithin;
    // The loaders refuse a file over a limit, naming the member
    procedure TestPatternVariableName;
    procedure TestPatternObjectMembers;
    procedure TestPatternListInAnObject;
    procedure TestPatternAtTheLimits;
    procedure TestPatternTooLarge;
    procedure TestMeasurements;
    procedure TestLayout;
    procedure TestDrape;
    procedure TestPastedFragment;
    procedure TestFormatsWithoutLimits;
    // Editing: names and formulas are refused as they are set, the rest
    // when the change ends
    procedure TestNameTooLong;
    procedure TestFormulaCountedAsStored;
    procedure TestDocumentKeepsFilesWithinLimits;
    // Copies' names are shortened to make room for their number or suffix
    procedure TestCopyNumberFits;
    procedure TestTransformCopyNameFits;
    procedure TestSuffixTooLong;
    // Every kind of text limit by its name, for the web's edit boxes
    procedure TestTextLimitsByName;
    procedure TestShortenedText;
  end;

implementation

uses
  SysUtils, Classes, fpjson, Sloper.Core.JSON, Sloper.Core.FileLimits, Sloper.Core.FileCheck, Sloper.Core.Pattern,
  Sloper.Core.PatternFile, Sloper.Core.Measurements, Sloper.Core.DrapeFile, Sloper.Core.Fragment, Sloper.Output.Layout,
  Sloper.Core.Names, Sloper.Document.PatternDocument, Sloper.Core.Transform;

type
  // Names in use, for NextFreeName
  TTakenNames = class(TStringList)
  public
    function Taken(const Name: string): boolean;
  end;

const
  PATTERN_HEAD = '{"format": "pattern", "version": 1, "units": "mm", ';
  // Two bytes in UTF-8
  E_ACUTE = #$C3#$A9;
  // Four bytes in UTF-8
  THREAD_EMOJI = #$F0#$9F#$A7#$B5;

procedure TTestFileLimits.TestCharacterCount;
begin
  AssertEquals(0, CharacterCount(''));
  AssertEquals(5, CharacterCount('waist'));
  AssertEquals(4, CharacterCount('caf' + E_ACUTE));
  AssertEquals(2, CharacterCount(THREAD_EMOJI + 'a'));
end;

procedure TTestFileLimits.TestTextAtTheLimit;
var
  Message: string;
begin
  AssertTrue(CheckTextLength(StringOfChar('a', NAME_MAX_LENGTH), NAME_MAX_LENGTH, 'Object 6''s name', Message));
  AssertEquals('', Message);
  AssertTrue(CheckTextLength('', NAME_MAX_LENGTH, 'Object 6''s name', Message));
end;

procedure TTestFileLimits.TestTextOverTheLimit;
var
  Message: string;
begin
  AssertFalse(CheckTextLength(StringOfChar('a', 80), NAME_MAX_LENGTH, 'Object 6''s name', Message));
  AssertEquals('Object 6''s name has 80 characters; the most is 64', Message);
end;

procedure TTestFileLimits.TestTextCountsCharactersNotBytes;
var
  Message: string;
  Text: string;
begin
  // 64 characters in 256 bytes
  Text := '';
  while CharacterCount(Text) < NAME_MAX_LENGTH do
    Text := Text + THREAD_EMOJI;
  AssertTrue(CheckTextLength(Text, NAME_MAX_LENGTH, 'The name', Message));
  AssertFalse(CheckTextLength(Text + E_ACUTE, NAME_MAX_LENGTH, 'The name', Message));
  AssertEquals('The name has 65 characters; the most is 64', Message);
end;

procedure TTestFileLimits.TestListLength;
var
  Message: string;
begin
  AssertTrue(CheckListLength(OBJECTS_MAX_ITEMS, OBJECTS_MAX_ITEMS, 'The list of objects', Message));
  AssertEquals('', Message);
  AssertFalse(CheckListLength(OBJECTS_MAX_ITEMS + 1, OBJECTS_MAX_ITEMS, 'The list of objects', Message));
  AssertEquals('The list of objects has 20001 items; the most is 20000', Message);
end;

procedure TTestFileLimits.TestFileSize;
var
  Message: string;
begin
  AssertTrue(CheckFileSize(StringOfChar(' ', MEASUREMENTS_MAX_BYTES), MEASUREMENTS_MAX_BYTES, rsLimitMeasurements, Message));
  AssertFalse(CheckFileSize(StringOfChar(' ', MEASUREMENTS_MAX_BYTES + 1), MEASUREMENTS_MAX_BYTES, rsLimitMeasurements,
    Message));
  AssertEquals('The file is 4.1 MB; the most a measurement file can be is 4 MB', Message);
end;

procedure TTestFileLimits.TestReadFileWithin;
const
  BYTES_PER_MB = 1024 * 1024;
var
  FileName, Text, Message: string;
begin
  FileName := ConcatPaths([GetTempDir, 'opensloper-within-' + IntToStr(GetProcessID) + '.txt']);
  AssertTrue(Message, WriteTextFile(FileName, StringOfChar(' ', BYTES_PER_MB + BYTES_PER_MB div 10), Message));
  try
    AssertTrue(Message, ReadTextFileWithin(FileName, 2 * BYTES_PER_MB, rsLimitDrapeExport, Text, Message));
    AssertEquals('read whole', BYTES_PER_MB + BYTES_PER_MB div 10, Length(Text));
    // Refused before it is read
    AssertFalse(ReadTextFileWithin(FileName, BYTES_PER_MB, rsLimitDrapeExport, Text, Message));
    AssertEquals('The file is 1.1 MB; the most a drape export can be is 1 MB', Message);
    AssertEquals('nothing read', '', Text);
    AssertFalse('missing', ReadTextFileWithin(FileName + '.gone', BYTES_PER_MB, rsLimitDrapeExport, Text, Message));
    AssertTrue('says why', Message <> '');
  finally
    DeleteFile(FileName);
  end;
end;

// The message loading Text as a pattern gives; it must fail
function PatternRefusal(const Text: string): string;
var
  Pattern: TPattern;
begin
  Pattern := TPattern.Create;
  try
    TAssert.AssertFalse('refused', LoadPatternFromText(Pattern, Text, Result));
  finally
    FreeAndNil(Pattern);
  end;
end;

// A formula of Count characters
function LongFormula(Count: integer): string;
begin
  Result := '1' + StringOfChar(' ', Count - 1);
end;

procedure TTestFileLimits.TestPatternVariableName;
begin
  AssertEquals('The member variables[2].name has 65 characters; the most is 64', PatternRefusal(PATTERN_HEAD +
    '"variables": [{"id": 1, "name": "a", "formula": "1"}, {"id": 2, "name": "' + StringOfChar('b', 65) +
    '", "formula": "1"}]}'));
end;

procedure TTestFileLimits.TestPatternObjectMembers;
begin
  AssertEquals('Object 7''s name has 65 characters; the most is 64', PatternRefusal(PATTERN_HEAD +
    '"objects": [{"id": 7, "type": "freePoint", "name": "' + StringOfChar('A', 65) + '", "x": "0", "y": "0"}]}'));
  AssertEquals('Object 7''s x has 1001 characters; the most is 1000', PatternRefusal(PATTERN_HEAD +
    '"objects": [{"id": 7, "type": "freePoint", "name": "A", "x": "' + LongFormula(FORMULA_MAX_LENGTH + 1) +
    '", "y": "0"}]}'));
  AssertEquals('Object 8''s text has 2001 characters; the most is 2000', PatternRefusal(PATTERN_HEAD +
    '"objects": [{"id": 8, "type": "note", "x": "0", "y": "0", "text": "' + StringOfChar('t', NOTE_TEXT_MAX_LENGTH + 1) +
    '"}]}'));
end;

procedure TTestFileLimits.TestPatternListInAnObject;
var
  Path: string;
  Index: integer;
begin
  Path := '{"edge": 1}';
  for Index := 2 to PATH_MAX_ITEMS + 1 do
    Path := Path + ', {"edge": 1}';
  AssertEquals('Object 9''s path has 2001 items; the most is 2000', PatternRefusal(PATTERN_HEAD +
    '"objects": [{"id": 9, "type": "piece", "path": [' + Path + ']}]}'));
  AssertEquals('Object 9''s path[2].allowance has 1001 characters; the most is 1000', PatternRefusal(PATTERN_HEAD +
    '"objects": [{"id": 9, "type": "piece", "path": [{"edge": 1}, {"edge": 1, "allowance": "' +
    LongFormula(FORMULA_MAX_LENGTH + 1) + '"}]}]}'));
end;

procedure TTestFileLimits.TestPatternAtTheLimits;
var
  Pattern: TPattern;
  Message: string;
begin
  Pattern := TPattern.Create;
  try
    AssertTrue(Message, LoadPatternFromText(Pattern, PATTERN_HEAD + '"notes": "' + StringOfChar('n', NOTES_MAX_LENGTH) +
      '", "variables": [{"id": 1, "name": "' + StringOfChar('v', NAME_MAX_LENGTH) + '", "formula": "' +
      LongFormula(FORMULA_MAX_LENGTH) + '"}]}', Message));
  finally
    FreeAndNil(Pattern);
  end;
end;

procedure TTestFileLimits.TestPatternTooLarge;
begin
  AssertEquals('The file is 32.1 MB; the most a pattern can be is 32 MB', PatternRefusal(StringOfChar(' ',
    PATTERN_MAX_BYTES + 1)));
end;

procedure TTestFileLimits.TestMeasurements;
var
  MeasurementSet: TMeasurementSet;
  Message, Sizes: string;
  Index: integer;
begin
  Sizes := '"1"';
  for Index := 2 to SIZES_MAX_ITEMS + 1 do
    Sizes := Sizes + ', "' + IntToStr(Index) + '"';
  MeasurementSet := TMeasurementSet.Create;
  try
    AssertFalse(MeasurementSet.LoadFromText('{"format": "measurements", "version": 1, "measurements": [{"key": "' +
      StringOfChar('k', 65) + '", "value": 1}]}', Message));
    AssertEquals('The member measurements[1].key has 65 characters; the most is 64', Message);
    AssertFalse(MeasurementSet.LoadFromText('{"format": "measurements", "version": 1, "sizes": [' + Sizes +
      '], "measurements": []}', Message));
    AssertEquals('The member sizes has 101 items; the most is 100', Message);
    AssertFalse(MeasurementSet.LoadFromText(StringOfChar(' ', MEASUREMENTS_MAX_BYTES + 1), Message));
    AssertEquals('The file is 4.1 MB; the most a measurement file can be is 4 MB', Message);
  finally
    FreeAndNil(MeasurementSet);
  end;
end;

procedure TTestFileLimits.TestLayout;
var
  Layout: TLayout;
  Message: string;
begin
  Layout := TLayout.Create;
  try
    AssertFalse(Layout.LoadFromText('{"format": "layout", "version": 1, "sources": [{"id": 1, "pattern": "' +
      StringOfChar('p', FILE_PATH_MAX_LENGTH + 1) + '"}]}', Message));
    AssertEquals('The member sources[1].pattern has 1025 characters; the most is 1024', Message);
  finally
    FreeAndNil(Layout);
  end;
end;

procedure TTestFileLimits.TestDrape;
var
  Drape: TDrape;
  Message: string;
begin
  Drape := TDrape.Create;
  try
    AssertFalse(Drape.LoadFromText('{"format": "drape", "version": 1, "name": "' + StringOfChar('d', TITLE_MAX_LENGTH + 1) +
      '", "sources": []}', Message));
    AssertEquals('The member name has 101 characters; the most is 100', Message);
  finally
    FreeAndNil(Drape);
  end;
end;

procedure TTestFileLimits.TestPastedFragment;
var
  Source, Target: TPattern;
  Root: TJSONObject;
  Key, Message, Text: string;
  Pasted: TFragmentPaste;
begin
  Source := TPattern.Create;
  Target := TPattern.Create;
  try
    Source.Identity := NewPatternIdentity;
    Target.Identity := NewPatternIdentity;
    Key := Source.AddFreePoint('A', '0', '0').Key;
    Source.Evaluate;
    AssertTrue(ParseJSONObject(CopyFragment(Source, [Key]).Text, Root, Message));
    try
      Root.Arrays['objects'].Objects[0].Strings['name'] := StringOfChar('A', 65);
      Text := JSONToText(Root);
    finally
      FreeAndNil(Root);
    end;
    AssertFalse(PasteFragment(Target, Text, Pasted, Message));
    AssertEquals(Format('Object %s''s name has 65 characters; the most is 64', [Key]), Message);
  finally
    FreeAndNil(Target);
    FreeAndNil(Source);
  end;
end;

procedure TTestFileLimits.TestFormatsWithoutLimits;
var
  Root: TJSONObject;
  Message: string;
begin
  AssertTrue(ParseJSONObject('{"format": "tour", "title": "' + StringOfChar('t', 5000) + '"}', Root, Message));
  try
    AssertTrue(CheckFileLimits(Root, 'tour', Message));
    AssertTrue(CheckFileLimits(Root, 'nothing', Message));
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestFileLimits.TestNameTooLong;
var
  Message: string;
  Pattern: TPattern;
begin
  AssertTrue(CheckName(StringOfChar('a', NAME_MAX_LENGTH), Message));
  AssertFalse(CheckName(StringOfChar('a', NAME_MAX_LENGTH + 1), Message));
  AssertEquals('The name has 65 characters; the most is 64', Message);
  Pattern := TPattern.Create;
  try
    AssertNull(Pattern.AddFreePoint(StringOfChar('A', NAME_MAX_LENGTH + 1), '0', '0'));
    AssertEquals('The name has 65 characters; the most is 64', Pattern.LastError);
  finally
    FreeAndNil(Pattern);
  end;
end;

procedure TTestFileLimits.TestFormulaCountedAsStored;
var
  Pattern: TPattern;
  LongName, Formula: string;
  Index: integer;
begin
  Pattern := TPattern.Create;
  try
    AssertNull(Pattern.AddVariable('a', LongFormula(FORMULA_MAX_LENGTH + 1), ''));
    AssertEquals('The formula has 1001 characters; the most is 1000', Pattern.LastError);
    AssertNotNull(Pattern.LastError, Pattern.AddVariable('b', LongFormula(FORMULA_MAX_LENGTH), ''));
    // Written with names it is longer than the limit; stored with IDs, well within
    LongName := StringOfChar('v', NAME_MAX_LENGTH);
    AssertNotNull(Pattern.LastError, Pattern.AddVariable(LongName, '1', ''));
    Formula := '#' + LongName;
    for Index := 2 to 20 do
      Formula := Formula + ' + #' + LongName;
    AssertTrue(Length(Formula) > FORMULA_MAX_LENGTH);
    AssertNotNull(Pattern.LastError, Pattern.AddVariable('c', Formula, ''));
  finally
    FreeAndNil(Pattern);
  end;
end;

procedure TTestFileLimits.TestDocumentKeepsFilesWithinLimits;
var
  Document: TPatternDocument;
begin
  Document := TPatternDocument.Create;
  try
    Document.BeginChange('Variable');
    AssertNotNull(Document.Pattern.AddVariable('a', '1', StringOfChar('d', DESCRIPTION_MAX_LENGTH + 1)));
    AssertFalse('refused', Document.Commit(True));
    AssertEquals('The member variables[1].description has 501 characters; the most is 500', Document.Pattern.LastError);
    AssertEquals('taken back', 0, Document.Pattern.VariableCount);
    AssertFalse('not an undo step', Document.CanUndo);
    Document.BeginChange('Variable');
    AssertNotNull(Document.Pattern.AddVariable('a', '1', StringOfChar('d', DESCRIPTION_MAX_LENGTH)));
    AssertTrue('at the limit', Document.Commit(True));
    AssertTrue(Document.Undo);
    AssertTrue('and back', Document.Redo);
    AssertEquals(1, Document.Pattern.VariableCount);
  finally
    FreeAndNil(Document);
  end;
end;

function TTakenNames.Taken(const Name: string): boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

procedure TTestFileLimits.TestCopyNumberFits;
var
  Names: TTakenNames;
  Long: string;
  Index: integer;
begin
  Names := TTakenNames.Create;
  try
    Names.CaseSensitive := False;
    Long := StringOfChar('a', NAME_MAX_LENGTH);
    AssertEquals('free, but cut to the limit', Long, NextFreeName(Long + 'bc', @Names.Taken));
    Names.Add(Long);
    AssertEquals('room made for the number', StringOfChar('a', NAME_MAX_LENGTH - 1) + '2', NextFreeName(Long, @Names.Taken));
    for Index := 2 to 9 do
      Names.Add(StringOfChar('a', NAME_MAX_LENGTH - 1) + IntToStr(Index));
    AssertEquals('and for two digits', StringOfChar('a', NAME_MAX_LENGTH - 2) + '10', NextFreeName(Long, @Names.Taken));
    Names.Add('A');
    AssertEquals('short names as before', 'A2', NextFreeName('A', @Names.Taken));
  finally
    FreeAndNil(Names);
  end;
end;

function MoveSpec(const Key, Suffix: string): TTransformSpec;
begin
  Result := Default(TTransformSpec);
  Result.Kind := tkMove;
  Result.DX := '100';
  Result.DY := '0';
  Result.Suffix := Suffix;
  Result.Sources := [Key];
end;

procedure TTestFileLimits.TestTransformCopyNameFits;
var
  Document: TPatternDocument;
  Long: string;
begin
  Long := StringOfChar('P', NAME_MAX_LENGTH);
  Document := TPatternDocument.Create;
  try
    Document.BeginChange('Point');
    AssertNotNull(Document.Pattern.LastError, Document.Pattern.AddFreePoint(Long, '0', '0'));
    AssertTrue(Document.Commit(True));
    Document.BeginChange('Move');
    AssertNotNull(Document.Pattern.LastError, Document.Pattern.AddTransform(MoveSpec(Document.Pattern.FindObject(Long).Key, '')));
    AssertTrue('kept: the copy''s name fits', Document.Commit(True));
    AssertNotNull('the suffix kept, the name shortened', Document.Pattern.FindObject(StringOfChar('P', NAME_MAX_LENGTH - 3) +
      '_t1'));
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestFileLimits.TestSuffixTooLong;
var
  Pattern: TPattern;
  Key: string;
begin
  Pattern := TPattern.Create;
  try
    Key := Pattern.AddFreePoint('P', '0', '0').Key;
    AssertNull(Pattern.AddTransform(MoveSpec(Key, StringOfChar('s', SUFFIX_MAX_LENGTH + 1))));
    AssertEquals('The suffix has 17 characters; the most is 16', Pattern.LastError);
    AssertEquals('suffix', Pattern.LastErrorField);
    AssertNotNull(Pattern.LastError, Pattern.AddTransform(MoveSpec(Key, StringOfChar('s', SUFFIX_MAX_LENGTH))));
  finally
    FreeAndNil(Pattern);
  end;
end;

procedure TTestFileLimits.TestTextLimitsByName;
var
  Limits: TJSONObject;
  Limit: TTextLimit;
begin
  Limits := TextLimitsToJSON;
  try
    AssertEquals('every kind', Ord(High(TTextLimit)) + 1, Limits.Count);
    for Limit in TTextLimit do
      AssertEquals(TEXT_LIMIT_NAMES[Limit], TEXT_LIMITS[Limit], Limits.Get(TEXT_LIMIT_NAMES[Limit], -1));
    AssertEquals(NAME_MAX_LENGTH, Limits.Integers['name']);
    AssertEquals(NOTE_TEXT_MAX_LENGTH, Limits.Integers['noteText']);
  finally
    FreeAndNil(Limits);
  end;
end;

procedure TTestFileLimits.TestShortenedText;
begin
  AssertEquals('as it is', 'abc', ShortenedText('abc', 3));
  AssertEquals('ab', ShortenedText('abc', 2));
  AssertEquals('by characters, not bytes', 'aé', ShortenedText('aéü', 2));
  AssertEquals('a four-byte character whole', 'a😀', ShortenedText('a😀b', 2));
  AssertEquals('', ShortenedText('abc', 0));
end;

initialization
  RegisterTest(TTestFileLimits);
end.
