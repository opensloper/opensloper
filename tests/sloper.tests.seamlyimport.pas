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

// Opening a Seamly2D pattern in a document, and the report shown after it. What
// the import makes of a pattern is tested in TTestSeamlyPattern.
unit Sloper.Tests.SeamlyImport;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Document.PatternDocument, Sloper.Editor.SeamlyImport;

type
  TTestSeamlyImport = class(TOSTestCase)
  private
    FFolder: string;
    FDocument: TPatternDocument;
    FSource: TSeamlyPatternFile;
    FImport: TSeamlyImport;
    function InFolder(const FileName: string): string;
    procedure WriteIn(const FileName, Text: string);
    procedure Open;
    procedure CheckLines(const Expected: array of string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOpensUnsaved;
    procedure TestSavedWithItsMeasurements;
    procedure TestAsksForMeasurementsNotBesideIt;
    procedure TestDoesNotAskWithoutNeed;
    procedure TestUnreadableMeasurementsBesideIt;
    procedure TestFailureKeepsTheOpenPattern;
    procedure TestLinesOfAWholeImport;
    procedure TestLinesInOrder;
  end;

implementation

uses
  SysUtils, FileUtil, Sloper.Core.JSON, Sloper.Core.SeamlyPattern;

const
  PATTERN_START = '<pattern><version>0.7.4</version><unit>cm</unit><measurements>C:\people\sam.smis</measurements><draftBlock name="Front"><calculation>' +
    '<point id="1" type="single" name="A" x="0" y="0"/>';
  PATTERN_END = '</calculation></draftBlock></pattern>';
  WAIST_POINT = '<point id="2" type="endLine" name="%s" basePoint="1" length="waist_circ / 4" angle="0"/>';
  // Listed after every pattern that uses it
  WAIST_RENAMED = '  waist_circ -> @waist_circumference';
  SAM = '<smis><version>0.3.4</version><unit>cm</unit><body-measurements><m name="waist_circ" value="80"/></body-measurements></smis>';

procedure TTestSeamlyImport.SetUp;
begin
  FFolder := ConcatPaths([GetTempDir, 'opensloper-seamly-import-test-' + IntToStr(GetProcessID)]);
  AssertTrue(ForceDirectories(FFolder));
  FDocument := TPatternDocument.Create;
  FSource := Default(TSeamlyPatternFile);
  FSource.Path := InFolder('skirt.sm2d');
  WriteIn('skirt.sm2d', PATTERN_START + Format(WAIST_POINT, ['B']) + PATTERN_END);
  WriteIn('sam.smis', SAM);
end;

procedure TTestSeamlyImport.TearDown;
begin
  FreeAndNil(FDocument);
  DeleteDirectory(FFolder, False);
end;

function TTestSeamlyImport.InFolder(const FileName: string): string;
begin
  Result := ConcatPaths([FFolder, FileName]);
end;

procedure TTestSeamlyImport.WriteIn(const FileName, Text: string);
var
  Err: string;
begin
  if not WriteTextFile(InFolder(FileName), Text, Err) then
    Fail(Err);
end;

procedure TTestSeamlyImport.Open;
var
  Err: string;
begin
  if not OpenSeamlyPattern(FDocument, FSource, FImport, Err) then
    Fail(Err);
end;

procedure TTestSeamlyImport.CheckLines(const Expected: array of string);
begin
  AssertEquals(string.Join(LineEnding, Expected), string.Join(LineEnding, SeamlyImportLines(FImport)));
end;

procedure TTestSeamlyImport.TestOpensUnsaved;
begin
  Open;
  AssertEquals('no file', '', FDocument.FileName);
  AssertTrue('to be saved', FDocument.Modified);
  AssertFalse('nothing to undo', FDocument.CanUndo);
  AssertEquals(InFolder('sam.smis'), FImport.UsedMeasurements);
  AssertFalse('nothing written', FileExists(InFolder('sam.slm')));
end;

procedure TTestSeamlyImport.TestSavedWithItsMeasurements;
var
  Err: string;
begin
  Open;
  AssertTrue(ForceDirectories(InFolder('mine')));
  if not FDocument.SaveToFile(ConcatPaths([FFolder, 'mine', 'skirt.sloper']), Err) then
    Fail(Err);
  AssertTrue(FileExists(ConcatPaths([FFolder, 'mine', 'sam.slm'])));
end;

// The one chosen is then used, and may be one of ours or theirs
procedure TTestSeamlyImport.TestAsksForMeasurementsNotBesideIt;
begin
  AssertTrue(ForceDirectories(InFolder('people')));
  AssertTrue(RenameFile(InFolder('sam.smis'), ConcatPaths([FFolder, 'people', 'sam.smis'])));
  Open;
  AssertTrue(NeedsMeasurementFile(FImport));
  CheckLines([rsImportAllDone, rsImportMeasurementsNone, '', Format(rsImportRenamed, [1]), WAIST_RENAMED]);
  FSource.Measurements := ConcatPaths([FFolder, 'people', 'sam.smis']);
  Open;
  AssertFalse(NeedsMeasurementFile(FImport));
  CheckLines([rsImportAllDone, Format(rsImportMeasurementsUsed, ['sam.smis']), '', Format(rsImportRenamed, [1]), WAIST_RENAMED]);
end;

// It names a file but uses no measurement
procedure TTestSeamlyImport.TestDoesNotAskWithoutNeed;
begin
  AssertTrue(DeleteFile(InFolder('sam.smis')));
  WriteIn('skirt.sm2d', PATTERN_START + PATTERN_END);
  Open;
  AssertFalse(NeedsMeasurementFile(FImport));
  CheckLines([rsImportAllDone]);
end;

procedure TTestSeamlyImport.TestUnreadableMeasurementsBesideIt;
begin
  WriteIn('sam.smis', 'nothing');
  Open;
  AssertTrue(FImport.MeasurementError <> '');
  AssertFalse('it is there, so choosing it again is no help', NeedsMeasurementFile(FImport));
  CheckLines([rsImportAllDone, Format(rsImportMeasurementsUnread, [FImport.MeasurementError]), rsImportMeasurementsNone,
    '', Format(rsImportRenamed, [1]), WAIST_RENAMED]);
end;

procedure TTestSeamlyImport.TestFailureKeepsTheOpenPattern;
var
  Err: string;
begin
  Open;
  AssertEquals(2, FDocument.Pattern.ObjectCount);
  FSource.Measurements := InFolder('none.smis');
  AssertFalse(OpenSeamlyPattern(FDocument, FSource, FImport, Err));
  AssertTrue(Err <> '');
  FSource.Measurements := '';
  WriteIn('skirt.sm2d', '<pattern/>');
  AssertFalse(OpenSeamlyPattern(FDocument, FSource, FImport, Err));
  AssertEquals(2, FDocument.Pattern.ObjectCount);
end;

procedure TTestSeamlyImport.TestLinesOfAWholeImport;
begin
  Open;
  CheckLines([rsImportAllDone, Format(rsImportMeasurementsUsed, ['sam.smis']), '', Format(rsImportRenamed, [1]), WAIST_RENAMED]);
end;

procedure TTestSeamlyImport.TestLinesInOrder;
begin
  WriteIn('skirt.sm2d', PATTERN_START + Format(WAIST_POINT, ['B' + #39]) + '<point id="3" type="unheardOf" name="C"/>' + PATTERN_END);
  Open;
  AssertEquals(1, Length(FImport.Report.LeftOut));
  AssertEquals(2, Length(FImport.Report.Renamed));
  FImport.Report.Problems := ['P'];
  FImport.Report.Notes := ['N', 'O'];
  FImport.Report.Missing := ['hip'];
  FImport.MeasurementNotes := ['M'];
  CheckLines([Format(rsImportMeasurementsUsed, ['sam.smis']),
    '', Format(rsImportLeftOut, [1]), '  ' + FImport.Report.LeftOut[0],
    '', Format(rsImportProblems, [1]), '  P',
    '', Format(rsImportNotes, [2]), '  N', '  O',
    '', Format(rsImportMissing, [1]), '  hip',
    '', Format(rsImportMeasurementNotes, [1]), '  M',
    '', Format(rsImportRenamed, [2]), '  ' + FImport.Report.Renamed[0], '  ' + FImport.Report.Renamed[1]]);
end;

initialization
  RegisterTest(TTestSeamlyImport);

end.
