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

// opensloper-cli's commands, run in the test program through RunCli with
// their output caught, on copies of the example patterns in a folder of
// their own: exit codes, what they print and the files they write
unit Sloper.Tests.CLI;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase;

type
  TTestCLI = class(TOSTestCase)
  private
    FFolder: string;
    // What the last command wrote to its output and its errors
    FOut, FErr: string;
    function Run(const Args: array of string): integer;
    // A copy of docs/examples/Example in the test folder; its path there
    function CopyExample(const Example: string): string;
    function InFolder(const FileName: string): string;
    procedure WriteFile(const FileName, Text: string);
    // skirt.sm2d, and the sam.smis it names, in the test folder
    procedure WriteSeamlyFiles;
    function OutLines: TStringArray;
    // The tote bag, with Main and Lining given a width in cm
    function SizedToteBag(MainWidth, LiningWidth: double): string;
    // A drape file of the bodice block with every piece placed by a guess
    function GuessedBodiceDrape: string;
    // What Blender would write for the drape's export, as Hash names it:
    // each piece flat and unstretched, half a metre in front of the body
    procedure WriteStandInResult(const DrapeFile, Hash: string);
    function SceneHash: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestVersion;
    procedure TestUnknownOptionIsUsageError;
    procedure TestCommandNeedsPattern;
    procedure TestMissingFile;
    procedure TestCheckClean;
    procedure TestCheckRenamed;
    procedure TestCheckProblems;
    procedure TestCheckJSON;
    procedure TestCheckUnknownSize;
    // validate: each kind of file on its own, valid or not, as text or JSON
    procedure TestValidate;
    procedure TestValidateInvalid;
    procedure TestValidateByFormatMember;
    procedure TestValidateNeedsAFile;
    // A Seamly2D pattern, with its measurements beside it, given, or neither
    procedure TestImport;
    procedure TestImportGivenMeasurements;
    procedure TestImportWithoutMeasurements;
    procedure TestImportNeverReplacesUnasked;
    procedure TestImportRefused;
    procedure TestLayoutThenExport;
    procedure TestExportNeedsLayout;
    procedure TestExportBadFormat;
    procedure TestPack;
    procedure TestDrape;
    procedure TestDrapeToteBag;
    procedure TestDrapeNeedsDrape;
    procedure TestDrapeBadSpacing;
    procedure TestDrapeBadFrames;
    procedure TestDrapeRunWithoutBlender;
    procedure TestDrapeRunInBlender;
    // drape --fit: the summary of the last export's result
    procedure TestDrapeFit;
    procedure TestDrapeFitJSON;
    procedure TestDrapeFitNeedsAResult;
    procedure TestDrapeFitOtherExport;
    procedure TestDrapeFitOptions;
    procedure TestDrapeFitView;
    procedure TestDrapeFromResult;
    procedure TestDrapeFromResultFallsBack;
    procedure TestDrapeSewingFrames;
    procedure TestDrapeFromResultInBlender;
    // Where Blender is installed: the fit maps the script stores on the cloth
    // are the ones OpenSloper works out from the result it wrote
    procedure TestDrapeMapsInBlender;
    procedure TestLayoutExtensionAnyCase;
    procedure TestLayoutSizes;
    procedure TestLayoutSizesRefused;
    procedure TestExportDraft;
    procedure TestExportDraftUpToUnknown;
    procedure TestLayoutMeasurementsFromHere;
    procedure TestLayoutMissingPattern;
    procedure TestMaterialsSaysWhatItLeftOut;
    procedure TestExportDraftUpToRepeatPoint;
    procedure TestExportDraftUpToTransform;
    procedure TestExportDraftBadWidth;
    procedure TestMaterialsOfPattern;
    procedure TestMaterialsOfLayout;
    procedure TestMaterialsJSON;
    procedure TestMeasurementsList;
    procedure TestMeasurementsSet;
    procedure TestMeasurementsSetBadNumber;
    procedure TestMeasurementsMissing;
    procedure TestMeasurementsUsage;
    procedure TestDocTopics;
    procedure TestDocUnknownTopic;
    procedure TestDocToFile;
    procedure TestDocTourFromPage;
    procedure TestCheckConnectionAnswered;
    procedure TestCheckConnectionUntrusted;
    procedure TestCheckConnectionMissingCaFile;
  end;

implementation

uses
  Classes, Math, Process, StreamIO, fpjson, jsonparser, Sloper.Core.Version, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Units, Sloper.API.Validate,
  Sloper.Core.PatternCheck, Sloper.Core.Measurements, Sloper.CLI.Arguments, Sloper.CLI.Commands, Sloper.Core.SeamlyPattern, Sloper.Output.Layout,
  Sloper.Core.PatternSources, Sloper.Output.LayoutExport, Sloper.Core.DrapeFile, Sloper.Core.BodyForm, Sloper.Core.AppPaths,
  Sloper.Output.BlenderRun, Sloper.Core.Settings,
  Sloper.Tests.TlsServer, Sloper.Core.JSON, Sloper.Docs.Tours, Sloper.Core.Geometry, Sloper.Output.DrapeExport,
  Sloper.Core.DrapeFit, Sloper.Core.Mesher, Sloper.Core.DrapeRestart, Sloper.Core.Geometry3, Sloper.Tests.DrapeExport, Sloper.Core.FitView;

function ExamplesFolder: string;
begin
  Result := ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples']);
end;

function ReadWholeFile(const FileName: string): rawbytestring;
var
  Stream: TFileStream;
begin
  Result := '';
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, Stream.Size);
    if Stream.Size > 0 then
      Stream.ReadBuffer(Result[1], Stream.Size);
  finally
    FreeAndNil(Stream);
  end;
end;

procedure CopyWholeFile(const Source, Target: string);
var
  Stream: TFileStream;
  Content: rawbytestring;
begin
  Content := ReadWholeFile(Source);
  Stream := TFileStream.Create(Target, fmCreate);
  try
    if Content <> '' then
      Stream.WriteBuffer(Content[1], Length(Content));
  finally
    FreeAndNil(Stream);
  end;
end;

procedure TTestCLI.SetUp;
begin
  inherited SetUp;
  FFolder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-cli-' + IntToStr(Random(MaxInt));
  ForceDirectories(FFolder);
end;

procedure TTestCLI.TearDown;
var
  Found: TSearchRec;
begin
  if FindFirst(ConcatPaths([FFolder, '*']), faAnyFile, Found) = 0 then
    repeat
      DeleteFile(ConcatPaths([FFolder, Found.Name]));
    until FindNext(Found) <> 0;
  FindClose(Found);
  RemoveDir(FFolder);
  inherited TearDown;
end;

function TTestCLI.Run(const Args: array of string): integer;
var
  OutStream, ErrStream: TStringStream;
  OutText, ErrText: Text;
begin
  OutStream := TStringStream.Create('');
  ErrStream := TStringStream.Create('');
  try
    AssignStream(OutText, OutStream);
    Rewrite(OutText);
    AssignStream(ErrText, ErrStream);
    Rewrite(ErrText);
    try
      Result := RunCli(Args, OutText, ErrText);
    finally
      CloseFile(OutText);
      CloseFile(ErrText);
    end;
    FOut := OutStream.DataString;
    FErr := ErrStream.DataString;
  finally
    FreeAndNil(OutStream);
    FreeAndNil(ErrStream);
  end;
end;

function TTestCLI.InFolder(const FileName: string): string;
begin
  Result := ConcatPaths([FFolder, FileName]);
end;

function TTestCLI.CopyExample(const Example: string): string;
begin
  Result := InFolder(ExtractFileName(Example));
  CopyWholeFile(ConcatPaths([ExamplesFolder, Example]), Result);
end;

function TTestCLI.OutLines: TStringArray;
begin
  Result := FOut.Trim.Split([LineEnding]);
end;

function TTestCLI.SizedToteBag(MainWidth, LiningWidth: double): string;
var
  Pattern: TPattern;
  Reason: string;
begin
  Result := CopyExample(ConcatPaths(['tote-bag', 'tote-bag.sloper']));
  Pattern := TPattern.Create;
  try
    AssertTrue(Reason, LoadPatternFromFile(Pattern, Result, Reason));
    AssertTrue(Pattern.LastError, Pattern.SetMaterialSize(Pattern.FindMaterialNamed('Main'), MainWidth, 0));
    AssertTrue(Pattern.LastError, Pattern.SetMaterialSize(Pattern.FindMaterialNamed('Lining'), LiningWidth, 0));
    AssertTrue(Reason, SavePatternToFile(Pattern, Result, Reason));
  finally
    FreeAndNil(Pattern);
  end;
end;

procedure TTestCLI.TestVersion;
begin
  AssertEquals(0, Run(['--version']));
  AssertEquals(APP_NAME + ' ' + APP_VERSION, FOut.Trim);
end;

procedure TTestCLI.TestUnknownOptionIsUsageError;
begin
  AssertEquals(EXIT_FAILURE, Run(['check', 'a.sloper', '--nonsense']));
  AssertEquals('nothing on the output', '', FOut);
  AssertTrue('says why', FErr <> '');
end;

procedure TTestCLI.TestCommandNeedsPattern;
begin
  AssertEquals(EXIT_FAILURE, Run(['check']));
  AssertEquals(Format(rsNeedPattern, ['check']), FErr.Trim);
end;

procedure TTestCLI.TestMissingFile;
begin
  AssertEquals(EXIT_FAILURE, Run(['check', InFolder('none.sloper')]));
  AssertEquals(Format(rsFileNotFound, [InFolder('none.sloper')]), FErr.Trim);
end;

procedure TTestCLI.TestCheckClean;
var
  Pattern: string;
begin
  Pattern := CopyExample(ConcatPaths(['skirt-block', 'skirt-block.sloper']));
  CopyExample(ConcatPaths(['skirt-block', 'skirt.slm']));
  AssertEquals(FErr, 0, Run(['check', Pattern]));
  AssertTrue(FOut, FOut.StartsWith(Format(rsCheckWith, ['skirt-block.sloper', 'skirt.slm']) + ': '));
end;

procedure TTestCLI.TestCheckRenamed;
var
  Pattern, Err: string;
begin
  Pattern := InFolder('old.sloper');
  AssertTrue(Err, WriteTextFileAtomic(Pattern, '{"format": "pattern", "version": 1, "variables": [{"id": 1, "name": "round", "formula": "5"}]}',
    Err));
  AssertEquals(FErr, 0, Run(['check', Pattern]));
  AssertTrue(FOut, Pos('#round is now #round2', FOut) > 0);
  AssertEquals(0, Run(['check', Pattern, '--json']));
  AssertTrue(FOut, Pos('"newName": "round2"', FOut) > 0);
end;

// Main 40 cm wide is narrower than the body; the strap's grainline runs
// along it, so it lies 12 cm across and fits
procedure TTestCLI.TestCheckProblems;
begin
  AssertEquals(EXIT_PROBLEMS, Run(['check', SizedToteBag(40, 140)]));
  AssertEquals(Format(rsCheckProblems, [Format(rsCheckNoSet, ['tote-bag.sloper']), 1]), OutLines[0]);
  AssertTrue(FOut, Pos(Format(rsCheckWiderThanRoll, ['Body', '42 cm', 'Main', '40 cm']), FOut) > 0);
end;

procedure TTestCLI.TestCheckJSON;
var
  Report: TJSONData;
begin
  AssertEquals(0, Run(['check', SizedToteBag(150, 140), '--json']));
  Report := GetJSON(FOut);
  try
    AssertTrue(Report.JSONType = jtObject);
    AssertEquals('tote-bag.sloper', TJSONObject(Report).Get('pattern', ''));
  finally
    FreeAndNil(Report);
  end;
end;

procedure TTestCLI.TestCheckUnknownSize;
var
  Pattern: string;
begin
  Pattern := CopyExample(ConcatPaths(['skirt-block', 'skirt-block.sloper']));
  CopyExample(ConcatPaths(['skirt-block', 'skirt.slm']));
  AssertEquals(EXIT_FAILURE, Run(['check', Pattern, '-s', 'XXL']));
  AssertEquals(Format(rsMeasurementUnknownSize, ['XXL']), FErr.Trim);
end;

procedure TTestCLI.TestValidate;
var
  Pattern, Measurements: string;
  Report: TJSONData;
begin
  // A pattern needs no measurements to be valid
  Pattern := CopyExample(ConcatPaths(['skirt-block', 'skirt-block.sloper']));
  AssertEquals(FErr, 0, Run(['validate', Pattern]));
  AssertEquals(Format(rsValidateValid, ['skirt-block.sloper']), FOut.Trim);
  Measurements := CopyExample(ConcatPaths(['skirt-block', 'skirt.slm']));
  AssertEquals(FErr, 0, Run(['validate', Measurements]));
  AssertEquals(FErr, 0, Run(['layout', Pattern]));
  AssertEquals(FErr, 0, Run(['validate', InFolder('skirt-block.slayout')]));
  AssertEquals(FErr, 0, Run(['validate', GuessedBodiceDrape]));
  AssertEquals(FErr, 0, Run(['validate', Pattern, '--json']));
  Report := GetJSON(FOut);
  try
    AssertEquals('{ "valid" : true }', Report.AsJSON);
  finally
    FreeAndNil(Report);
  end;
end;

procedure TTestCLI.TestValidateInvalid;
const
  PROBLEM = 'The member name has 101 characters; the most is 100';
var
  Measurements, Err: string;
  Report: TJSONObject;
begin
  Measurements := InFolder('long.slm');
  AssertTrue(Err, WriteTextFile(Measurements, '{"format": "measurements", "version": 1, "name": "' + StringOfChar('n', 101) +
    '", "measurements": []}', Err));
  AssertEquals(EXIT_PROBLEMS, Run(['validate', Measurements]));
  AssertEquals(Format(rsValidateInvalid, ['long.slm', PROBLEM]), FOut.Trim);
  AssertEquals(EXIT_PROBLEMS, Run(['validate', Measurements, '--json']));
  Report := TJSONObject(GetJSON(FOut));
  try
    AssertFalse(Report.Booleans['valid']);
    AssertEquals(1, Report.Arrays['problems'].Count);
    AssertEquals(PROBLEM, Report.Arrays['problems'].Strings[0]);
  finally
    FreeAndNil(Report);
  end;
  // A pattern file holding something else is not a pattern
  AssertTrue(Err, WriteTextFile(InFolder('other.sloper'), '{"format": "measurements", "version": 1, "measurements": []}', Err));
  AssertEquals(EXIT_PROBLEMS, Run(['validate', InFolder('other.sloper')]));
end;

procedure TTestCLI.TestValidateByFormatMember;
var
  Err: string;
begin
  AssertTrue(Err, WriteTextFile(InFolder('set.json'), '{"format": "measurements", "version": 1, "measurements": []}', Err));
  AssertEquals(FErr, 0, Run(['validate', InFolder('set.json')]));
  AssertTrue(Err, WriteTextFile(InFolder('none.json'), '{"version": 1}', Err));
  AssertEquals(EXIT_PROBLEMS, Run(['validate', InFolder('none.json')]));
  AssertEquals(Format(rsValidateInvalid, ['none.json', rsValidateNoFormat]), FOut.Trim);
  AssertTrue(Err, WriteTextFile(InFolder('odd.json'), '{"format": "tour", "version": 1}', Err));
  AssertEquals(EXIT_PROBLEMS, Run(['validate', InFolder('odd.json')]));
  AssertEquals(Format(rsValidateInvalid, ['odd.json', Format(rsValidateUnknownFormat, ['tour'])]), FOut.Trim);
  AssertTrue(Err, WriteTextFile(InFolder('broken.json'), '{"format": ', Err));
  AssertEquals('not JSON is not valid', EXIT_PROBLEMS, Run(['validate', InFolder('broken.json')]));
end;

procedure TTestCLI.TestValidateNeedsAFile;
begin
  AssertEquals(EXIT_FAILURE, Run(['validate']));
  AssertEquals(Format(rsNeedFile, ['validate']), FErr.Trim);
  AssertEquals(EXIT_FAILURE, Run(['validate', InFolder('none.slm')]));
  AssertEquals(Format(rsFileNotFound, [InFolder('none.slm')]), FErr.Trim);
end;

procedure TTestCLI.WriteFile(const FileName, Text: string);
var
  Err: string;
begin
  if not WriteTextFile(FileName, Text, Err) then
    Fail(Err);
end;

procedure TTestCLI.WriteSeamlyFiles;
begin
  WriteFile(InFolder('skirt.sm2d'), '<pattern><version>0.7.4</version><unit>cm</unit><measurements>../people/sam.smis</measurements>' +
    '<draftBlock name="Front"><calculation><point id="1" type="single" name="A" x="0" y="0"/>' +
    '<point id="2" type="endLine" name="Ш" basePoint="1" length="waist_circ / 4" angle="0"/>' +
    '<spline id="3" type="simple"/></calculation></draftBlock></pattern>');
  WriteFile(InFolder('sam.smis'), '<smis><version>0.3.4</version><unit>cm</unit><body-measurements><m name="waist_circ" value="80"/>' +
    '</body-measurements></smis>');
end;

procedure TTestCLI.TestImport;
begin
  WriteSeamlyFiles;
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d')]));
  AssertTrue(FOut, Pos(Format(rsImportRenamed, [2]), FOut) > 0);
  AssertTrue(FOut, Pos('Front -> Sh', FOut) > 0);
  AssertTrue(FOut, Pos(Format(rsImportLeftOut, [1]), FOut) > 0);
  AssertTrue('the measurements, as ours', FileExists(InFolder('sam.slm')));
  AssertEquals('found again by check', 0, Run(['check', InFolder('skirt.sloper'), '--json']));
  AssertTrue(FOut, Pos('"x": 200', FOut) > 0);
end;

procedure TTestCLI.TestImportGivenMeasurements;
var
  Before: string;
begin
  WriteSeamlyFiles;
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d'), '-o', InFolder('first.sloper')]));
  Before := ReadWholeFile(InFolder('sam.slm'));
  AssertEquals(0, Run(['measurements', 'set', InFolder('sam.slm'), 'waist_circumference', '1000']));
  AssertFalse(Before = ReadWholeFile(InFolder('sam.slm')));
  Before := ReadWholeFile(InFolder('sam.slm'));
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d'), '-o', InFolder('second.sloper'), '-m', InFolder('sam.smis')]));
  AssertTrue(FOut, Pos(Format(rsImportSetExists, [InFolder('sam.slm')]), FOut) > 0);
  AssertEquals('the user''s own values stay', Before, ReadWholeFile(InFolder('sam.slm')));
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d'), '-o', InFolder('third.sloper'), '-m', InFolder('sam.slm')]));
  AssertEquals(0, Run(['check', InFolder('third.sloper'), '--json']));
  AssertTrue(FOut, Pos('"x": 250', FOut) > 0);
end;

procedure TTestCLI.TestImportWithoutMeasurements;
begin
  WriteSeamlyFiles;
  AssertTrue(DeleteFile(InFolder('sam.smis')));
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d')]));
  AssertTrue(FOut, Pos(rsImportNoSet, FOut) > 0);
  AssertTrue(FileExists(InFolder('skirt.sloper')));
  // One that cannot be read is said, and the pattern is still made
  WriteFile(InFolder('sam.smis'), 'nothing');
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d'), '-o', InFolder('again.sloper')]));
  AssertTrue(FErr, Pos('was not used', FErr) > 0);
  AssertTrue(FileExists(InFolder('again.sloper')));
end;

procedure TTestCLI.TestImportNeverReplacesUnasked;
begin
  WriteSeamlyFiles;
  WriteFile(InFolder('skirt.sloper'), 'mine');
  AssertEquals(EXIT_FAILURE, Run(['import', InFolder('skirt.sm2d')]));
  AssertEquals(Format(rsImportExists, [InFolder('skirt.sloper')]), FErr.Trim);
  AssertEquals('mine', ReadWholeFile(InFolder('skirt.sloper')));
  AssertEquals(FErr, 0, Run(['import', InFolder('skirt.sm2d'), '-o', InFolder('skirt.sloper')]));
  AssertEquals(EXIT_FAILURE, Run(['import', InFolder('skirt.sm2d'), '-o', InFolder('skirt.sm2d')]));
  AssertEquals(Format(rsImportOverItself, [InFolder('skirt.sm2d')]), FErr.Trim);
end;

procedure TTestCLI.TestImportRefused;
begin
  WriteSeamlyFiles;
  AssertEquals(EXIT_FAILURE, Run(['import', InFolder('none.sm2d')]));
  AssertEquals(EXIT_FAILURE, Run(['import', InFolder('sam.smis')]));
  AssertTrue(FErr, Pos(rsSeamlyNotPattern, FErr) > 0);
  AssertFalse(FileExists(InFolder('sam.sloper')));
  AssertEquals(EXIT_FAILURE, Run(['import', InFolder('skirt.sm2d'), '-m', InFolder('skirt.sm2d')]));
  AssertFalse('nothing written', FileExists(InFolder('skirt.sloper')));
end;

procedure TTestCLI.TestLayoutThenExport;
var
  Pattern, Layout, Pdf: string;
begin
  Pattern := SizedToteBag(150, 140);
  Layout := InFolder('tote-bag.slayout');
  AssertEquals(FErr, 0, Run(['layout', Pattern]));
  AssertEquals(Format(rsWroteFile, [Layout]), OutLines[0]);
  AssertTrue('beside the pattern', FileExists(Layout));
  Pdf := InFolder('tote.pdf');
  AssertEquals(FErr, 0, Run(['export', Layout, '-o', Pdf]));
  AssertEquals(Format(rsWroteFile, [Pdf]), OutLines[0]);
  AssertEquals('a PDF', '%PDF', Copy(ReadWholeFile(Pdf), 1, 4));
end;

// -m is typed relative to here, and stored relative to the layout
procedure TTestCLI.TestLayoutMeasurementsFromHere;
var
  Err, Here: string;
  Layout: TLayout;
begin
  ForceDirectories(InFolder('work'));
  CopyWholeFile(ConcatPaths([ExamplesFolder, 'skirt-block', 'skirt-block.sloper']), InFolder(ConcatPaths(['work', 'skirt-block.sloper'])));
  CopyWholeFile(ConcatPaths([ExamplesFolder, 'skirt-block', 'skirt.slm']), InFolder(ConcatPaths(['work', 'sizes.slm'])));
  Here := GetCurrentDir;
  SetCurrentDir(FFolder);
  try
    AssertEquals(FErr, 0, Run(['layout', ConcatPaths(['work', 'skirt-block.sloper']), '-m', ConcatPaths(['work', 'sizes.slm'])]));
  finally
    SetCurrentDir(Here);
  end;
  Layout := TLayout.Create;
  try
    AssertTrue(Err, Layout.LoadFromFile(InFolder(ConcatPaths(['work', 'skirt-block.slayout'])), Err));
    AssertEquals('stored beside the layout', 'sizes.slm', Layout.Sources[0].MeasurementFile);
    Layout.LoadSources;
    AssertEquals('found', '', Layout.Sources[0].LoadError);
  finally
    FreeAndNil(Layout);
    DeleteFile(InFolder(ConcatPaths(['work', 'skirt-block.sloper'])));
    DeleteFile(InFolder(ConcatPaths(['work', 'sizes.slm'])));
    DeleteFile(InFolder(ConcatPaths(['work', 'skirt-block.slayout'])));
    RemoveDir(InFolder('work'));
  end;
end;

procedure TTestCLI.TestLayoutMissingPattern;
begin
  AssertEquals(EXIT_FAILURE, Run(['layout', InFolder('skirt.slopr')]));
  AssertEquals(Format(rsFileNotFound, [InFolder('skirt.slopr')]), FErr.Trim);
  AssertFalse('no layout written', FileExists(InFolder('skirt.slayout')));
end;

// An estimate that leaves out a pattern says so, and is not a success
procedure TTestCLI.TestMaterialsSaysWhatItLeftOut;
var
  Pattern: string;
begin
  Pattern := CopyExample(ConcatPaths(['skirt-block', 'skirt-block.sloper']));
  CopyExample(ConcatPaths(['skirt-block', 'skirt.slm']));
  AssertEquals(FErr, 0, Run(['layout', Pattern]));
  AssertTrue(DeleteFile(InFolder('skirt.slm')));
  AssertEquals(EXIT_FAILURE, Run(['materials', InFolder('skirt-block.slayout')]));
  AssertTrue(FErr, Pos(Format(rsPatternSourcesNoFile, [InFolder('skirt.slm')]), FErr) > 0);
end;

procedure TTestCLI.TestExportNeedsLayout;
begin
  AssertEquals(EXIT_FAILURE, Run(['export', SizedToteBag(150, 140)]));
  AssertEquals(Format(rsExportNeedsLayout, [LAYOUT_EXTENSION]), FErr.Trim);
end;

procedure TTestCLI.TestExportBadFormat;
begin
  AssertEquals(0, Run(['layout', SizedToteBag(150, 140)]));
  AssertEquals(EXIT_FAILURE, Run(['export', InFolder('tote-bag.slayout'), '--format=gif']));
  AssertEquals(rsExportBadFormat, FErr.Trim);
end;

procedure TTestCLI.TestPack;
var
  Layout: string;
begin
  AssertEquals(0, Run(['layout', SizedToteBag(150, 140)]));
  Layout := InFolder('tote-bag.slayout');
  AssertEquals(FErr, 0, Run(['pack', Layout]));
  AssertTrue(FOut, FOut.StartsWith('Packed '));
  AssertTrue(FOut, FOut.Trim.EndsWith(Layout));
end;

function TTestCLI.GuessedBodiceDrape: string;
var
  Drape: TDrape;
  Reason: string;
begin
  CopyExample(ConcatPaths(['bodice-block', 'bodice.slm']));
  CopyExample(ConcatPaths(['bodice-block', 'bodice-block.sloper']));
  Result := InFolder('bodice.sdrape');
  Drape := TDrape.Create;
  try
    Drape.FileName := Result;
    Drape.Name := 'Bodice';
    Drape.AddSource('bodice-block.sloper', '', '');
    Drape.LoadSources;
    AssertTrue('placed', Drape.GuessPlacements > 0);
    AssertTrue(Reason, Drape.SaveToFile(Result, Reason));
  finally
    FreeAndNil(Drape);
  end;
end;

procedure TTestCLI.TestDrape;
var
  Root: TJSONData;
begin
  AssertEquals(FErr, 0, Run(['drape', GuessedBodiceDrape]));
  AssertEquals('no warnings', '', FErr);
  AssertEquals(5, Length(OutLines));
  AssertEquals(Format(rsWroteFile, [InFolder('bodice.pieces.obj')]), OutLines[0]);
  AssertEquals(Format(rsWroteFile, [InFolder('bodice.body.obj')]), OutLines[1]);
  AssertEquals(Format(rsWroteFile, [InFolder('bodice.blender.json')]), OutLines[2]);
  AssertEquals(Format(rsWroteFile, [InFolder('bodice.blender.py')]), OutLines[3]);
  AssertEquals(Format(rsDrapeHowToRun, [InFolder('bodice.blender.py')]), OutLines[4]);
  AssertEquals('the script as the program has it', ReadWholeFile(TAppPaths.BlenderScriptFile), ReadWholeFile(InFolder('bodice.blender.py')));
  AssertTrue('body', FileExists(InFolder('bodice.body.obj')));
  Root := GetJSON(ReadWholeFile(InFolder('bodice.blender.json')));
  try
    AssertEquals('blender', Root.FindPath('format').AsString);
    AssertEquals('bodice.pieces.obj', Root.FindPath('pieces').AsString);
    AssertEquals('the back and front, opened out', 2, Root.FindPath('objects').Count);
    AssertTrue('the darts sewn', Root.FindPath('seams').Count > 0);
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestCLI.TestDrapeToteBag;
var
  DrapeFile: string;
  Scene: TJSONData;
begin
  CopyExample(ConcatPaths(['tote-bag', 'tote-bag.sloper']));
  DrapeFile := CopyExample(ConcatPaths(['tote-bag', 'tote-bag.sdrape']));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile]));
  Scene := GetJSON(ReadWholeFile(InFolder('tote-bag.blender.json')));
  try
    AssertTrue('placed pieces', Scene.FindPath('objects').Count > 0);
    AssertTrue('paired seams', Scene.FindPath('seams').Count > 0);
  finally
    FreeAndNil(Scene);
  end;
end;

procedure TTestCLI.TestDrapeNeedsDrape;
begin
  AssertEquals(EXIT_FAILURE, Run(['drape', CopyExample(ConcatPaths(['bodice-block', 'bodice-block.sloper']))]));
  AssertEquals(Format(rsDrapeNeedsDrape, ['.sdrape']), FErr.Trim);
end;

procedure TTestCLI.TestDrapeBadSpacing;
begin
  AssertEquals(EXIT_FAILURE, Run(['drape', GuessedBodiceDrape, '--spacing=0.5']));
  AssertEquals(Format(rsDrapeSpacing, ['2', '100']), FErr.Trim);
  AssertFalse('nothing written', FileExists(InFolder('bodice.blender.json')));
end;

procedure TTestCLI.TestDrapeBadFrames;
begin
  AssertEquals(EXIT_FAILURE, Run(['drape', GuessedBodiceDrape, '--frames=0']));
  AssertEquals(Format(rsDrapeFrames, [MIN_DRAPE_FRAMES, MAX_DRAPE_FRAMES]), FErr.Trim);
end;

procedure TTestCLI.TestDrapeRunWithoutBlender;
begin
  AssertEquals(EXIT_FAILURE, Run(['drape', GuessedBodiceDrape, '--run', '--blender=' + InFolder('no-blender')]));
  AssertEquals(Format(rsDrapeNoBlender, [BLENDER_SCRIPT_VERSION]), FErr.Trim);
  AssertTrue('the files are written', FileExists(InFolder('bodice.blender.py')));
end;

// Only where Blender is installed: CI has none
procedure TTestCLI.TestDrapeRunInBlender;
var
  Scene, Draped: TJSONData;
  Index: integer;
begin
  if FindBlender('') = '' then
    Exit;
  AssertEquals(FErr, 0, Run(['drape', GuessedBodiceDrape, '--run', '--frames=2', '--spacing=40']));
  AssertTrue(FOut, Pos('frame 2 of 2', FOut) > 0);
  AssertTrue('says where', OutLines[High(OutLines)].EndsWith(InFolder('bodice.blend')));
  AssertTrue('saved', FileExists(InFolder('bodice.blend')));
  // The draped vertices, for the export they were draped from
  AssertTrue('says where the result is', Pos(InFolder('bodice.result.json'), FOut) > 0);
  Scene := GetJSON(ReadWholeFile(InFolder('bodice.blender.json')));
  Draped := GetJSON(ReadWholeFile(InFolder('bodice.result.json')));
  try
    AssertEquals(BLENDER_RESULT_FORMAT, Draped.FindPath('format').AsString);
    AssertEquals(BLENDER_RESULT_VERSION, Draped.FindPath('version').AsInteger);
    AssertEquals('mm', Draped.FindPath('units').AsString);
    AssertEquals('the last frame', 2, Draped.FindPath('frame').AsInteger);
    AssertEquals('the scene''s hash', Scene.FindPath('hash').AsString, Draped.FindPath('hash').AsString);
    AssertEquals('every object', Scene.FindPath('objects').Count, Draped.FindPath('objects').Count);
    for Index := 0 to Scene.FindPath('objects').Count - 1 do
    begin
      AssertEquals('in order', Scene.FindPath(Format('objects[%d].name', [Index])).AsString,
        Draped.FindPath(Format('objects[%d].name', [Index])).AsString);
      AssertEquals('every vertex', Scene.FindPath(Format('objects[%d].vertices', [Index])).AsInteger,
        Draped.FindPath(Format('objects[%d].vertices', [Index])).Count);
      AssertEquals('x, y and z', 3, Draped.FindPath(Format('objects[%d].vertices[0]', [Index])).Count);
    end;
  finally
    FreeAndNil(Draped);
    FreeAndNil(Scene);
  end;
end;

const
  // Coarse, so the bodice meshes quickly
  FIT_SPACING = 40;

procedure TTestCLI.WriteStandInResult(const DrapeFile, Hash: string);
var
  Drape: TDrape;
  Err: string;
begin
  Drape := TDrape.Create;
  try
    AssertTrue(Err, Drape.LoadFromFile(DrapeFile, Err));
    Drape.LoadSources;
    AssertTrue(Err, WriteTextFile(InFolder('bodice.result.json'), StandInDrapeResult(Drape, FIT_SPACING, Hash), Err));
  finally
    FreeAndNil(Drape);
  end;
end;

function TTestCLI.SceneHash: string;
begin
  Result := SceneFileHash(InFolder('bodice.blender.json'));
end;

procedure TTestCLI.TestDrapeFit;
var
  DrapeFile, Scene: string;
  Lines: TStringArray;
  Index: integer;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING)]));
  WriteStandInResult(DrapeFile, SceneHash);
  Scene := ReadWholeFile(InFolder('bodice.blender.json'));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--fit']));
  Lines := OutLines;
  AssertEquals(FOut, Format(rsDrapeFitFrame, [DEFAULT_DRAPE_FRAMES]), Lines[0]);
  // The back and the front, each with its stretch and ease
  AssertEquals(FOut, 7, Length(Lines));
  for Index := 0 to 1 do
  begin
    AssertTrue(Lines[1 + 3 * Index], Lines[1 + 3 * Index].StartsWith('bodice-block '));
    AssertTrue(Lines[2 + 3 * Index], Lines[2 + 3 * Index].StartsWith('  Stretch: 0.0% over 95% of it, 0.0% at most, near '));
    AssertTrue(Lines[3 + 3 * Index], Lines[3 + 3 * Index].StartsWith('  Ease: '));
  end;
  AssertEquals('not exported again', Scene, ReadWholeFile(InFolder('bodice.blender.json')));
end;

procedure TTestCLI.TestDrapeFitJSON;
var
  DrapeFile: string;
  Root: TJSONData;
  Index: integer;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING)]));
  WriteStandInResult(DrapeFile, SceneHash);
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--fit', '--json']));
  Root := GetJSON(FOut);
  try
    AssertEquals('frame', DEFAULT_DRAPE_FRAMES, Root.FindPath('frame').AsInteger);
    AssertTrue('a body', Root.FindPath('body').AsBoolean);
    AssertEquals('copies', 2, Root.FindPath('copies').Count);
    for Index := 0 to 1 do
    begin
      AssertNear('unstretched', 0, Root.FindPath(Format('copies[%d].stretch95', [Index])).AsFloat, LOOSE_TOLERANCE);
      AssertNear('nowhere', 0, Root.FindPath(Format('copies[%d].mostStretch', [Index])).AsFloat, LOOSE_TOLERANCE);
      AssertTrue('in front of the body', Root.FindPath(Format('copies[%d].leastEase', [Index])).AsFloat > 0);
      AssertTrue('near a seam or an edge', Pos(Root.FindPath(Format('copies[%d].leastEaseNear.kind', [Index])).AsString,
        'seam edge') > 0);
    end;
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestCLI.TestDrapeFitNeedsAResult;
var
  DrapeFile: string;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit']));
  AssertEquals(Format(rsDrapeFitNoExport, [InFolder('bodice.blender.json')]), FErr.Trim);
  AssertFalse('nothing exported', FileExists(InFolder('bodice.blender.json')));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING)]));
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit']));
  AssertEquals(Format(rsDrapeFitNoResult, [InFolder('bodice.blender.json')]), FErr.Trim);
end;

// A result of an export since changed, as when the pattern has changed
procedure TTestCLI.TestDrapeFitOtherExport;
var
  DrapeFile: string;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING)]));
  WriteStandInResult(DrapeFile, StringOfChar('0', Length(SceneHash)));
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit']));
  AssertEquals(rsDrapeResultOtherExport, FErr.Trim);
end;

procedure TTestCLI.TestDrapeMapsInBlender;
const
  // Quick: a coarse mesh and a few frames, enough for the seams to pull
  MAPS_SPACING = 60;
  MAPS_FRAMES = '3';
  // The script measures the draped points as Blender holds them, OpenSloper
  // as the result rounds them, to a hundredth of a mm. A point off by that
  // much changes a triangle's stretch by about that over its height, in
  // percent here, more on a small triangle than a large one.
  RESULT_STEP = 0.01;
  STRETCH_TOLERANCE = 0.01;
  EASE_TOLERANCE = 0.05;
  WRAP_LEVEL = '#bust - 60';
  // Prints each fit attribute of the cloth to a file, in order
  DUMP = 'import bpy, json, sys; ' +
    'mesh = [o for o in bpy.data.objects if "Cloth" in o.modifiers][0].data; ' +
    'json.dump({n: [d.value for d in mesh.attributes[n].data] for n in ("stretch", "stretch_along", "stretch_across", "ease")}, ' +
    'open(sys.argv[-1], "w"))';
var
  Blender, DrapeFile, Dumped, Output, Err: string;
  Drape: TDrape;
  Report: TDrapeFitReport;
  Root: TJSONData;
  Exported: TDrapeExport;
  Mesh: TFlatMesh;
  Copy: integer;
  FirstFace, FirstVertex, Face, Index: integer;
  Most, Allowed: double;

  function Stored(const Name: string; At: integer): double;
  begin
    Result := TJSONArray(Root.FindPath(Name)).Floats[At];
  end;

  // The least height of a drafted triangle: twice its area over its longest side
  function LeastHeight(const Triangle: TMeshTriangle): double;
  var
    A, B, C: TVec2;
  begin
    A := Mesh.Points[Triangle.First];
    B := Mesh.Points[Triangle.Second];
    C := Mesh.Points[Triangle.Third];
    Result := Abs(Cross(B - A, C - A)) / Max(Max(Distance(A, B), Distance(B, C)), Distance(C, A));
  end;

begin
  Blender := FindBlender('');
  if Blender = '' then
    Ignore('Blender is not installed');
  DrapeFile := GuessedBodiceDrape;
  // One copy wrapped round the body, so its drafted shape in the script is
  // the flat shape key the cloth rests in
  Drape := TDrape.Create;
  try
    AssertTrue(Err, Drape.LoadFromFile(DrapeFile, Err));
    Drape.LoadSources;
    if Drape.Items[0].Placement.Position.Y < 0 then
      Drape.PlaceInZone(Drape.Items[0].Piece, ZonePlacementAt(bzTorsoFront, WRAP_LEVEL))
    else
      Drape.PlaceInZone(Drape.Items[0].Piece, ZonePlacementAt(bzTorsoBack, WRAP_LEVEL));
    AssertTrue(Err, Drape.SaveToFile(DrapeFile, Err));
  finally
    FreeAndNil(Drape);
  end;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--run', '--blender=' + Blender, '--spacing=' + IntToStr(MAPS_SPACING),
    '--frames=' + MAPS_FRAMES]));
  Dumped := InFolder('maps.json');
  AssertTrue('read the maps back', RunCommand(Blender, ['--background', '--factory-startup', InFolder('bodice.blend'),
    '--python-exit-code', '1', '--python-expr', DUMP, '--', Dumped], Output));
  Drape := TDrape.Create;
  Root := nil;
  try
    AssertTrue(Err, Drape.LoadFromFile(DrapeFile, Err));
    Drape.LoadSources;
    AssertTrue(Err, DrapeFitReport(Drape, InFolder('bodice.blender.json'), Report, Err));
    Exported := BuildDrapeExport(Drape, MAPS_SPACING);
    AssertEquals('copies', Length(Exported.ObjectItems), Length(Report.Copies));
    Root := GetJSON(ReadWholeFile(Dumped));
    // The pieces are one cloth, their faces and vertices one after another
    FirstFace := 0;
    FirstVertex := 0;
    Most := 0;
    for Copy := 0 to High(Report.Copies) do
      with Report.Copies[Copy].Fit do
      begin
        Mesh := Exported.Meshing.Meshes[Exported.ObjectItems[Copy]];
        for Index := 0 to High(Stretch) do
        begin
          Face := FirstFace + Index;
          Allowed := STRETCH_TOLERANCE + 100 * 2 * RESULT_STEP / LeastHeight(Mesh.Triangles[Index]);
          AssertNear('stretch', (Stretch[Index].Largest - 1) * 100, Stored('stretch', Face), Allowed);
          AssertNear('along the grain', (Stretch[Index].AlongGrain - 1) * 100, Stored('stretch_along', Face), Allowed);
          AssertNear('across the grain', (Stretch[Index].AcrossGrain - 1) * 100, Stored('stretch_across', Face), Allowed);
          Most := Max(Most, Abs(Stored('stretch', Face)));
        end;
        for Index := 0 to High(Ease) do
          AssertNear('ease', Ease[Index], Stored('ease', FirstVertex + Index), EASE_TOLERANCE);
        Inc(FirstFace, Length(Stretch));
        Inc(FirstVertex, Length(Ease));
      end;
    AssertEquals('every face', FirstFace, TJSONArray(Root.FindPath('stretch')).Count);
    AssertEquals('every vertex', FirstVertex, TJSONArray(Root.FindPath('ease')).Count);
    // Not as drafted everywhere, so the comparison means something
    AssertTrue('stretched somewhere', Most > 1);
  finally
    FreeAndNil(Root);
    FreeAndNil(Drape);
  end;
end;

procedure TTestCLI.TestDrapeFitView;
var
  DrapeFile, Scene, ViewFile, Text, Err: string;
  View: TFitView;
begin
  DrapeFile := GuessedBodiceDrape;
  ViewFile := InFolder('bodice' + FIT_VIEW_EXTENSION);
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING)]));
  WriteStandInResult(DrapeFile, SceneHash);
  Scene := ReadWholeFile(InFolder('bodice.blender.json'));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--fit-view=' + ViewFile]));
  AssertEquals(Format(rsWroteFile, [ViewFile]), FOut.Trim);
  AssertEquals('not exported again', Scene, ReadWholeFile(InFolder('bodice.blender.json')));
  AssertTrue(Err, ReadTextFile(ViewFile, Text, Err));
  AssertTrue(Err, ReadFitView(Text, View, Err));
  AssertEquals('the back and the front', 2, Length(View.Copies));
  AssertTrue('the body', View.HasBody);
  AssertEquals(FErr, 0, Run(['validate', ViewFile]));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--fit-view=' + ViewFile, '--without-body']));
  AssertTrue(Err, ReadTextFile(ViewFile, Text, Err));
  AssertTrue(Err, ReadFitView(Text, View, Err));
  AssertFalse('no body', View.HasBody);
  // With --fit, both
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--fit', '--fit-view=' + ViewFile]));
  AssertTrue(FOut, FOut.StartsWith(Format(rsDrapeFitFrame, [DEFAULT_DRAPE_FRAMES])));
  AssertTrue(FOut, Pos(Format(rsWroteFile, [ViewFile]), FOut) > 0);
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--without-body']));
  AssertEquals(rsDrapeWithoutBody, FErr.Trim);
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit-view=' + ViewFile, '--spacing=20']));
  AssertEquals(rsDrapeFitSpacing, FErr.Trim);
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit-view=' + ViewFile, '--from-result']));
  AssertEquals(rsDrapeFitFromResult, FErr.Trim);
end;

procedure TTestCLI.TestDrapeFitOptions;
var
  DrapeFile: string;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit', '--spacing=20']));
  AssertEquals(rsDrapeFitSpacing, FErr.Trim);
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit', '--run', '--json']));
  AssertEquals(rsDrapeFitJSONRun, FErr.Trim);
end;

// The OBJ vertices of the pieces file, in order
function PiecesVertices(const PiecesFile: string): TVec3Array;
var
  Lines: TStringList;
  Line: string;
  Parts: TStringArray;
  Settings: TFormatSettings;
begin
  Result := nil;
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(PiecesFile);
    for Line in Lines do
      if Line.StartsWith('v ') then
      begin
        Parts := Line.Split([' ']);
        Insert(Vec3(StrToFloat(Parts[1], Settings), StrToFloat(Parts[2], Settings), StrToFloat(Parts[3], Settings)), Result,
          Length(Result));
      end;
  finally
    FreeAndNil(Lines);
  end;
end;

// The vertices of the result file, every object's in turn
function ResultVertices(const ResultFile: string): TVec3Array;
var
  Root: TJSONData;
  Objects, Vertices: TJSONData;
  Index, Vertex: integer;
begin
  Result := nil;
  Root := GetJSON(ReadWholeFile(ResultFile));
  try
    Objects := Root.FindPath('objects');
    for Index := 0 to Objects.Count - 1 do
    begin
      Vertices := Objects.Items[Index].FindPath('vertices');
      for Vertex := 0 to Vertices.Count - 1 do
        Insert(Vec3(Vertices.Items[Vertex].Items[0].AsFloat, Vertices.Items[Vertex].Items[1].AsFloat,
          Vertices.Items[Vertex].Items[2].AsFloat), Result, Length(Result));
    end;
  finally
    FreeAndNil(Root);
  end;
end;

// An unchanged drape starts where the last result left it, and its fit is
// still read once draped again
procedure TTestCLI.TestDrapeFromResult;
const
  // mm: the result's points are exact, the OBJ's written to a thousandth
  START_TOLERANCE = 0.01;
var
  DrapeFile: string;
  Scene: TJSONData;
  Starts, Draped: TVec3Array;
  Index: integer;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING)]));
  WriteStandInResult(DrapeFile, SceneHash);
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING), '--from-result']));
  AssertEquals('no warnings', '', FErr);
  AssertEquals(FOut, rsDrapeRestarted, OutLines[0]);
  Draped := ResultVertices(InFolder('bodice.result.json'));
  Starts := PiecesVertices(InFolder('bodice.pieces.obj'));
  AssertEquals('every vertex', Length(Draped), Length(Starts));
  for Index := 0 to High(Starts) do
    AssertTrue(Format('vertex %d where it was draped', [Index]), Distance3(Draped[Index], Starts[Index]) < START_TOLERANCE);
  Scene := GetJSON(ReadWholeFile(InFolder('bodice.blender.json')));
  try
    AssertEquals('sewn already', RESTART_SEWING_FRAMES, Scene.FindPath('sewingFrames').AsInteger);
    AssertFalse('another export', Scene.FindPath('hash').AsString = Scene.FindPath('draftHash').AsString);
    for Index := 0 to Scene.FindPath('objects').Count - 1 do
    begin
      AssertTrue('curved', Scene.FindPath(Format('objects[%d].curved', [Index])).AsBoolean);
      AssertEquals('placed by its points', 0, Scene.FindPath(Format('objects[%d].position[2]', [Index])).AsFloat);
    end;
  finally
    FreeAndNil(Scene);
  end;
  // The old result is of the old export; one of this export fits
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit']));
  AssertEquals(rsDrapeResultOtherExport, FErr.Trim);
  WriteStandInResult(DrapeFile, SceneHash);
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--fit']));
  AssertEquals(FOut, Format(rsDrapeFitFrame, [DEFAULT_DRAPE_FRAMES]), OutLines[0]);
end;

procedure TTestCLI.TestDrapeFromResultFallsBack;
var
  DrapeFile: string;
  Scene: TJSONData;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING), '--from-result']));
  AssertEquals(Format(rsWarning, [Format(rsRestartFromPlacements, [rsRestartNoExport])]), FErr.Trim);
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING), '--from-result']));
  AssertEquals(Format(rsWarning, [Format(rsRestartFromPlacements, [rsRestartNoResult])]), FErr.Trim);
  AssertFalse(FOut, Pos(rsDrapeRestarted, FOut) > 0);
  // A result of another export
  WriteStandInResult(DrapeFile, StringOfChar('0', Length(SceneHash)));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING), '--from-result']));
  AssertEquals(Format(rsWarning, [Format(rsRestartFromPlacements, [rsRestartOtherExport])]), FErr.Trim);
  Scene := GetJSON(ReadWholeFile(InFolder('bodice.blender.json')));
  try
    AssertEquals('sewn from the placements', DEFAULT_SEWING_FRAMES, Scene.FindPath('sewingFrames').AsInteger);
    AssertEquals('placed', Scene.FindPath('hash').AsString, Scene.FindPath('draftHash').AsString);
  finally
    FreeAndNil(Scene);
  end;
end;

procedure TTestCLI.TestDrapeSewingFrames;
var
  DrapeFile: string;
  Scene: TJSONData;
begin
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--sewing-frames=-1']));
  AssertEquals(Format(rsDrapeSewingFrames, [MIN_SEWING_FRAMES, MAX_DRAPE_FRAMES]), FErr.Trim);
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit', '--from-result']));
  AssertEquals(rsDrapeFitFromResult, FErr.Trim);
  AssertEquals(EXIT_FAILURE, Run(['drape', DrapeFile, '--fit', '--sewing-frames=5']));
  AssertEquals(rsDrapeFitFromResult, FErr.Trim);
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--spacing=' + IntToStr(FIT_SPACING), '--sewing-frames=25']));
  Scene := GetJSON(ReadWholeFile(InFolder('bodice.blender.json')));
  try
    AssertEquals(25, Scene.FindPath('sewingFrames').AsInteger);
    AssertFalse('not as placed', Scene.FindPath('hash').AsString = Scene.FindPath('draftHash').AsString);
  finally
    FreeAndNil(Scene);
  end;
end;

// Draped in Blender, then again from its result: the second drape's result
// is read as its fit
procedure TTestCLI.TestDrapeFromResultInBlender;
var
  DrapeFile: string;
begin
  if FindBlender('') = '' then
    Exit;
  DrapeFile := GuessedBodiceDrape;
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--run', '--frames=2', '--spacing=40']));
  AssertEquals(FErr, 0, Run(['drape', DrapeFile, '--run', '--frames=2', '--spacing=40', '--from-result', '--fit']));
  AssertEquals(FOut, rsDrapeRestarted, OutLines[0]);
  AssertTrue(FOut, Pos('frame 2 of 2', FOut) > 0);
  AssertTrue(FOut, Pos(Format(rsDrapeFitFrame, [2]), FOut) > 0);
end;

// Windows and macOS keep a file's name as typed, .SLAYOUT included
procedure TTestCLI.TestLayoutExtensionAnyCase;
var
  Layout: string;
begin
  Layout := InFolder('Tote.SLAYOUT');
  AssertEquals(FErr, 0, Run(['layout', SizedToteBag(150, 140), '-o', Layout]));
  AssertEquals(FErr, 0, Run(['pack', Layout]));
  AssertEquals(FErr, 0, Run(['export', Layout, '-o', InFolder('tote.pdf')]));
end;

// Every size of the table, or those listed, printed over each other
procedure TTestCLI.TestLayoutSizes;
var
  Pattern, Table, Layout: string;
begin
  Pattern := CopyExample(ConcatPaths(['t-shirt', 't-shirt.sloper']));
  Table := CopyExample(ConcatPaths(['measurements', 'size-table.slm']));
  Layout := ChangeFileExt(Pattern, LAYOUT_EXTENSION);
  AssertEquals(FErr, 0, Run(['layout', Pattern, '-m', Table, '--sizes=all']));
  AssertTrue('saved', Pos('"sizes"', ReadWholeFile(Layout)) > 0);
  AssertEquals(FErr, 0, Run(['materials', Layout]));
  AssertEquals('a line a size', 5, Length(FOut.Split([', size '])) - 1);
  AssertTrue(FOut, FOut.Contains('Jersey, size 16'));
  AssertEquals(FErr, 0, Run(['layout', Pattern, '-m', Table, '--sizes=12, 8', '--size=8']));
  AssertEquals(FErr, 0, Run(['export', Layout, '-o', InFolder('nest.svg')]));
  AssertTrue('8', Pos('data-size="8"', ReadWholeFile(InFolder('nest.svg'))) > 0);
  AssertTrue('12', Pos('data-size="12"', ReadWholeFile(InFolder('nest.svg'))) > 0);
  AssertEquals('only those', 0, Pos('data-size="10"', ReadWholeFile(InFolder('nest.svg'))));
  AssertEquals(FErr, 0, Run(['layout', Pattern, '-m', Table, '--sizes=12']));
  AssertEquals('one is a single size', 0, Pos('"sizes"', ReadWholeFile(Layout)));
end;

procedure TTestCLI.TestLayoutSizesRefused;
var
  Pattern, Table: string;
begin
  Pattern := CopyExample(ConcatPaths(['t-shirt', 't-shirt.sloper']));
  Table := CopyExample(ConcatPaths(['measurements', 'size-table.slm']));
  AssertEquals(EXIT_FAILURE, Run(['layout', Pattern, '-m', Table, '--sizes=8,XL']));
  AssertEquals(Format(rsMeasurementUnknownSize, ['XL']), FErr.Trim);
  AssertEquals('the main size must be one', EXIT_FAILURE, Run(['layout', Pattern, '-m', Table, '--sizes=8,10', '--size=16']));
  AssertEquals(Format(rsPatternSourcesMainSize, ['16', '8, 10']), FErr.Trim);
  AssertEquals('no table', EXIT_FAILURE, Run(['layout', SizedToteBag(150, 140), '--sizes=all']));
  AssertFalse('nothing written', FileExists(InFolder('tote-bag.slayout')));
end;

procedure TTestCLI.TestExportDraft;
var
  Svg: string;
begin
  Svg := InFolder('draft.svg');
  AssertEquals(FErr, 0, Run(['export-draft', SizedToteBag(150, 140), '-o', Svg, '--labels']));
  AssertEquals(Format(rsWroteFile, [Svg]), OutLines[0]);
  AssertTrue('an SVG', Pos('<svg', ReadWholeFile(Svg)) > 0);
end;

procedure TTestCLI.TestExportDraftUpToUnknown;
begin
  AssertEquals(EXIT_FAILURE, Run(['export-draft', SizedToteBag(150, 140), '--upto=Nothing']));
  AssertEquals(Format(rsUpToUnknown, ['Nothing']), FErr.Trim);
end;

// A repeat's point stands for its repeat, which is what the file lists
procedure TTestCLI.TestExportDraftUpToRepeatPoint;
var
  Pattern: TPattern;
  Path, Svg, Err: string;
begin
  Path := InFolder('buttons.sloper');
  Pattern := TPattern.Create;
  try
    Pattern.AddRepeatBetween('R', Pattern.AddFreePoint('A', '0', '0').Key, Pattern.AddFreePoint('B', '100', '0').Key, '3', False);
    Pattern.AddFreePoint('Later', '50', '50');
    AssertTrue(Err, SavePatternToFile(Pattern, Path, Err));
  finally
    FreeAndNil(Pattern);
  end;
  Svg := InFolder('upto.svg');
  AssertEquals(FErr, 0, Run(['export-draft', Path, '-o', Svg, '--upto=R[2]']));
  AssertTrue('drawn', Pos('<svg', ReadWholeFile(Svg)) > 0);
end;

// Copies are made with their transform, so they are left out or kept with
// it: the tote bag's lining is a moved copy of its body
procedure TTestCLI.TestExportDraftUpToTransform;
var
  Path, Svg, UpTo: string;
begin
  Path := SizedToteBag(150, 140);
  Svg := InFolder('upto.svg');
  for UpTo in TStringArray.Create('Line_Q_N', 'Move', 'Top_t1') do
  begin
    AssertEquals(UpTo + ': ' + FErr, 0, Run(['export-draft', Path, '-o', Svg, '--labels', '--upto=' + UpTo]));
    AssertTrue(UpTo + ': the body drawn', Pos('>Line_H_A<', ReadWholeFile(Svg)) > 0);
    AssertEquals(UpTo + ': the lining drawn only from the transform', UpTo <> 'Line_Q_N', Pos('>Line_H_A_t1<', ReadWholeFile(Svg)) > 0);
    AssertEquals(UpTo + ': nothing after it', 0, Pos('>Pocket_top<', ReadWholeFile(Svg)));
  end;
end;

procedure TTestCLI.TestExportDraftBadWidth;
begin
  AssertEquals(EXIT_FAILURE, Run(['export-draft', SizedToteBag(150, 140), '--format=png', '--width=wide']));
  AssertEquals(rsDraftWidth, FErr.Trim);
end;

// In the pattern's material order, each with its size, what it needs and how
// many pieces; the pocket's fold runs across its grain
procedure TTestCLI.TestMaterialsOfPattern;
var
  Lines: TStringArray;
begin
  AssertEquals(FErr, 0, Run(['materials', SizedToteBag(150, 140)]));
  Lines := OutLines;
  AssertEquals(3, Length(Lines));
  AssertTrue(Lines[0], Lines[0].StartsWith('Main, 150 cm roll: '));
  AssertTrue(Lines[0], Lines[0].EndsWith(' (5 pieces)'));
  AssertTrue(Lines[1], Lines[1].StartsWith('  Main: the fold of Pocket'));
  AssertTrue(Lines[2], Lines[2].StartsWith('Lining, 140 cm roll: '));
  AssertTrue(Lines[2], Lines[2].EndsWith(' (2 pieces)'));
end;

procedure TTestCLI.TestMaterialsOfLayout;
var
  FromPattern: string;
begin
  AssertEquals(0, Run(['materials', SizedToteBag(150, 140)]));
  FromPattern := FOut;
  AssertEquals(0, Run(['layout', InFolder('tote-bag.sloper')]));
  AssertEquals(FErr, 0, Run(['materials', InFolder('tote-bag.slayout')]));
  AssertEquals('the same as for its pattern', FromPattern, FOut);
end;

procedure TTestCLI.TestMaterialsJSON;
var
  Report: TJSONData;
  Main: TJSONObject;
begin
  AssertEquals(FErr, 0, Run(['materials', SizedToteBag(150, 140), '--json']));
  Report := GetJSON(FOut);
  try
    Main := TJSONObject(Report).Arrays['materials'].Objects[0];
    AssertEquals('Main', Main.Get('name', ''));
    AssertEquals('roll', Main.Get('kind', ''));
    AssertEquals('in mm', 1500, Main.Get('width', 0.0), EXACT_TOLERANCE);
    AssertEquals(5, Main.Get('pieces', 0));
    AssertTrue('a length', Main.Get('needed', 0.0) > 0);
    AssertEquals(1, Main.Arrays['notes'].Count);
  finally
    FreeAndNil(Report);
  end;
end;

procedure TTestCLI.TestMeasurementsList;
begin
  AssertEquals(FErr, 0, Run(['measurements', 'list', CopyExample(ConcatPaths(['measurements', 'person.slm']))]));
  AssertTrue(FOut, Pos('waist_circumference', FOut) > 0);
  AssertEquals(0, Run(['measurements', 'list', InFolder('person.slm'), '--json']));
  AssertTrue('the file itself', FOut.TrimLeft.StartsWith('{'));
end;

procedure TTestCLI.TestMeasurementsSet;
var
  FileName: string;
  Measurements: TMeasurementSet;
  Reason: string;
begin
  Reason := '';
  FileName := CopyExample(ConcatPaths(['measurements', 'person.slm']));
  AssertEquals(FErr, 0, Run(['measurements', 'set', FileName, 'waist_circumference', '700']));
  AssertEquals(Format(rsMeasurementChanged, ['waist_circumference', '712', '700', 'person.slm']), FOut.Trim);
  AssertEquals(0, Run(['measurements', 'set', FileName, 'wrist', '160', '-d', 'Around the wrist']));
  AssertEquals(Format(rsMeasurementAdded, ['wrist', '160', 'person.slm']), FOut.Trim);
  Measurements := TMeasurementSet.Create;
  try
    AssertTrue(Reason, Measurements.LoadFromFile(FileName, Reason));
    AssertEquals('written to the file', 700, Measurements.Find('waist_circumference').Value, EXACT_TOLERANCE);
  finally
    FreeAndNil(Measurements);
  end;
end;

procedure TTestCLI.TestMeasurementsSetBadNumber;
begin
  AssertEquals(EXIT_FAILURE, Run(['measurements', 'set', CopyExample(ConcatPaths(['measurements', 'person.slm'])), 'waist', 'lots']));
  AssertEquals(rsMeasurementBadNumber, FErr.Trim);
end;

// The skirt's own set has all it needs; one person's set for the bodice lacks
// the skirt's four
procedure TTestCLI.TestMeasurementsMissing;
var
  Pattern: string;
begin
  Pattern := CopyExample(ConcatPaths(['skirt-block', 'skirt-block.sloper']));
  AssertEquals(FErr, 0, Run(['measurements', 'missing', CopyExample(ConcatPaths(['skirt-block', 'skirt.slm'])), Pattern]));
  AssertEquals(Format(rsNothingMissing, ['skirt.slm', 'skirt-block.sloper']), FOut.Trim);
  AssertEquals(EXIT_PROBLEMS, Run(['measurements', 'missing', CopyExample(ConcatPaths(['measurements', 'person.slm'])), Pattern]));
  AssertEquals(Format(rsMissingCount, ['person.slm', 4, 'skirt-block.sloper']), OutLines[0]);
  AssertEquals(Format(rsMissingKey, ['hip']), OutLines[1]);
end;

procedure TTestCLI.TestMeasurementsUsage;
begin
  AssertEquals(EXIT_FAILURE, Run(['measurements', 'remove', 'a.slm']));
  AssertEquals(rsMeasurementsUsage, FErr.Trim);
end;

procedure TTestCLI.TestDocTopics;
begin
  AssertEquals(0, Run(['doc']));
  AssertTrue(FOut, Pos('cli', FOut) > 0);
end;

procedure TTestCLI.TestDocUnknownTopic;
begin
  AssertEquals(EXIT_FAILURE, Run(['doc', 'nothing']));
  AssertTrue(FErr, FErr.StartsWith(Format(rsUnknownTopic, ['nothing', ''])));
end;

procedure TTestCLI.TestDocToFile;
var
  Page: string;
begin
  Page := InFolder('cli.md');
  AssertEquals(FErr, 0, Run(['doc', 'cli', '-o', Page]));
  AssertTrue('names the materials command', Pos('materials LAYOUT|PATTERN', ReadWholeFile(Page)) > 0);
end;

// A tutorial page as the topic writes the tour it holds, or says why not
procedure TTestCLI.TestDocTourFromPage;
const
  PAGE_TEXT = '<!-- tour {"title": "Mini", "units": "mm"} -->' + LineEnding + LineEnding + '## 1. First' + LineEnding + LineEnding +
    '<!-- tour-step {"id": "first", "say": "Hello"} -->' + LineEnding;
var
  Page, Tour, Err: string;
begin
  Page := InFolder('mini.md');
  AssertTrue(Err, WriteTextFile(Page, PAGE_TEXT, Err));
  Tour := InFolder('mini.tour.json');
  AssertEquals(FErr, 0, Run(['doc', Page, '-o', Tour]));
  AssertTrue('the step''s section', Pos('"section": "1-first"', ReadWholeFile(Tour)) > 0);
  AssertTrue('the page it follows', Pos('"tutorial": "tutorials/mini.md"', ReadWholeFile(Tour)) > 0);
  AssertTrue(Err, WriteTextFile(Page, '## No tour' + LineEnding, Err));
  AssertEquals(EXIT_FAILURE, Run(['doc', Page]));
  AssertEquals('mini.md: ' + rsTourPageNoTour, FErr.Trim);
end;

// Through the test server, whose certificate is trusted only when given
procedure TTestCLI.TestCheckConnectionAnswered;
var
  Server: TTlsTestServer;
begin
  Server := TTlsTestServer.Create(TlsTestFile('localhost.pem'));
  try
    AssertEquals(FErr, EXIT_SUCCESS, Run(['check-connection', Format('--url=https://localhost:%d', [Server.Port]),
      '--ca-file=' + TlsTestFile('localhost.pem')]));
    AssertTrue('which OpenSSL', Pos('Using OpenSSL', FOut) > 0);
    AssertTrue('which certificates', Pos(TlsTestFile('localhost.pem'), FOut) > 0);
    AssertTrue(FOut, Pos('answered with HTTP 200', FOut) > 0);
    AssertTrue('no key sent', Pos('x-api-key: ' + #13#10, Server.LastRequest) > 0);
  finally
    FreeAndNil(Server);
  end;
end;

procedure TTestCLI.TestCheckConnectionUntrusted;
var
  Server: TTlsTestServer;
begin
  Server := TTlsTestServer.Create(TlsTestFile('localhost.pem'));
  try
    AssertEquals(EXIT_FAILURE, Run(['check-connection', Format('--url=https://localhost:%d', [Server.Port]),
      '--ca-file=' + TlsTestFile('otherhost.pem')]));
    AssertTrue(FErr, Pos('Could not connect to https://localhost', FErr) > 0);
    AssertEquals('no request was read', 0, Server.Requests);
  finally
    FreeAndNil(Server);
  end;
end;

procedure TTestCLI.TestCheckConnectionMissingCaFile;
begin
  AssertEquals(EXIT_FAILURE, Run(['check-connection', '--ca-file=' + InFolder('none.pem')]));
  AssertTrue(FErr, Pos('none.pem', FErr) > 0);
end;

initialization
  RegisterTest(TTestCLI);
end.
