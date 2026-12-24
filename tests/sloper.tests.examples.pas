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

// The examples the desktop apps list: each is there, every file it reads is
// named with it, and it opens with no problems from a copy of just those.
unit Sloper.Tests.Examples;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Editor.Examples;

type
  TTestExamples = class(TOSTestCase)
  private
    FFolder: string;
    // Copies the example and its sources to the test's folder, emptied first,
    // at the same places; the example's path there
    function CopyExample(const Example: TExample): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestExampleDirInTheSourceTree;
    procedure TestExampleDirInADownload;
    procedure TestExampleDirMissing;
    procedure TestEveryExampleIsListed;
    procedure TestPatternsOpen;
    procedure TestMeasurementsOpen;
    procedure TestPatternOpensAsANewFile;
    procedure TestPatternSavedWithItsSet;
    procedure TestPatternMissingKeepsTheOpenOne;
    procedure TestMeasurementsOpenAsANewFile;
    procedure TestCopyKeepsWhatIsThere;
    procedure TestCopyRefusesTheExamplesFolder;
    procedure TestCopyMissingSourceWritesNothing;
    procedure TestCopyWhereItCannotWrite;
    procedure TestLayoutsOpen;
    procedure TestDrapesOpen;
  end;

implementation

uses
  SysUtils, FileUtil, Sloper.Core.AppPaths, Sloper.Core.JSON, Sloper.Core.PatternCheck, Sloper.Core.PatternSources,
  Sloper.Document.PatternDocument, Sloper.Document.MeasurementDocument, Sloper.Document.DrapeDocument,
  Sloper.Output.Layout, Sloper.Output.LayoutDocument;

procedure TTestExamples.SetUp;
begin
  FFolder := ConcatPaths([GetTempDir, 'opensloper-examples-test-' + IntToStr(GetProcessID)]);
end;

procedure TTestExamples.TearDown;
begin
  if DirectoryExists(FFolder) then
    DeleteDirectory(FFolder, False);
end;

function TTestExamples.CopyExample(const Example: TExample): string;
var
  Kept: TStringArray;
  Reason: string;
begin
  TearDown;
  if not CopyExampleFiles(Example, FFolder, Result, Kept, Reason) then
    Fail(Example.Path + ': ' + Reason);
  AssertEquals(Example.Path + ' keeps nothing in an empty folder', 0, Length(Kept));
end;

procedure TTestExamples.TestExampleDirInTheSourceTree;
var
  Root: string;
begin
  Root := ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0))));
  AssertEquals(ConcatPaths([Root, 'docs', 'examples']), TAppPaths.ExampleDir);
  AssertEquals('from an app', TAppPaths.ExampleDir, TAppPaths.ExampleDirIn(ConcatPaths([Root, 'src', 'design'])));
end;

// data/examples beside the programs comes before any docs folder
procedure TTestExamples.TestExampleDirInADownload;
var
  Shipped: string;
begin
  Shipped := ConcatPaths([FFolder, 'data', 'examples']);
  AssertTrue('made', ForceDirectories(Shipped) and ForceDirectories(ConcatPaths([FFolder, 'docs', 'examples'])));
  AssertEquals(ExpandFileName(Shipped), TAppPaths.ExampleDirIn(FFolder));
end;

procedure TTestExamples.TestExampleDirMissing;
begin
  AssertEquals('', TAppPaths.ExampleDirIn(ConcatPaths([FFolder, 'no-such-folder', 'bin'])));
end;

// An example added to docs/examples is listed in the app that opens it. Fit
// views are left out, as only the web's viewer opens them.
procedure TTestExamples.TestEveryExampleIsListed;
var
  Listed, Found: TStringList;
  FileName: string;

  procedure AddAll(const Examples: TExampleArray);
  var
    Example: TExample;
  begin
    for Example in Examples do
    begin
      AssertTrue(Example.Path + ' has a caption', Example.Caption <> '');
      Listed.Add(ExampleFile(Example.Path));
    end;
  end;

begin
  Listed := TStringList.Create;
  Found := nil;
  try
    AddAll(PatternExamples);
    AddAll(MeasurementExamples);
    AddAll(LayoutExamples);
    AddAll(DrapeExamples);
    Found := FindAllFiles(TAppPaths.ExampleDir, '*.sloper;*.slm;*.slayout;*.sdrape', True);
    AssertTrue('there are examples', Found.Count > 0);
    for FileName in Found do
      AssertTrue(FileName + ' is listed', Listed.IndexOf(FileName) >= 0);
    AssertEquals('each once, and no others', Found.Count, Listed.Count);
  finally
    FreeAndNil(Found);
    FreeAndNil(Listed);
  end;
end;

procedure TTestExamples.TestPatternsOpen;
var
  Example: TExample;
  Document: TPatternDocument;
  Reason: string;
  Blocked: integer;
begin
  for Example in PatternExamples do
  begin
    Document := TPatternDocument.Create;
    try
      if not Document.LoadFromFile(CopyExample(Example), Reason) then
        Fail(Example.Path + ': ' + Reason);
      AssertEquals(Example.Path + ' has its set', '', Document.MeasurementError);
      AssertEquals(Example.Path + ' names its set', Length(Example.Sources) > 0, Document.MeasurementPath <> '');
      AssertEquals(Example.Path, '', string.Join('; ', PatternProblems(Document.Pattern, Blocked)));
    finally
      FreeAndNil(Document);
    end;
  end;
end;

procedure TTestExamples.TestMeasurementsOpen;
var
  Example: TExample;
  Document: TMeasurementDocument;
  Reason: string;
begin
  for Example in MeasurementExamples do
  begin
    Document := TMeasurementDocument.Create;
    try
      if not Document.Open(CopyExample(Example), Reason) then
        Fail(Example.Path + ': ' + Reason);
    finally
      FreeAndNil(Document);
    end;
  end;
end;

// As the design app opens them: nothing of the file open before is left, and
// there is nothing to save until the user changes something
procedure TTestExamples.TestPatternOpensAsANewFile;
var
  Example: TExample;
  Document: TPatternDocument;
  Reason: string;
  Blocked: integer;
begin
  Document := TPatternDocument.Create;
  try
    // One document throughout, starting with a file and its set
    AssertTrue(Reason, Document.LoadFromFile(CopyExample(PatternExamples[0]), Reason));
    for Example in PatternExamples do
    begin
      if not OpenPatternExample(Document, Example, Reason) then
        Fail(Example.Path + ': ' + Reason);
      AssertEquals(Example.Path + ' has no name', '', Document.FileName);
      AssertFalse(Example.Path + ' has nothing to save', Document.Modified);
      AssertFalse(Example.Path + ' has nothing to undo', Document.CanUndo);
      AssertEquals(Example.Path + ' has its set', Length(Example.Sources) > 0, Assigned(Document.Measurements));
      if Length(Example.Sources) = 0 then
        AssertEquals(Example.Path + ' names no set', '', Document.MeasurementPath)
      else
        AssertEquals(Example.Path + ' names its set', ExtractFileName(SetDirSeparators(Example.Sources[0])), Document.MeasurementPath);
      AssertEquals(Example.Path, '', string.Join('; ', PatternProblems(Document.Pattern, Blocked)));
    end;
  finally
    FreeAndNil(Document);
  end;
end;

// The set goes beside the pattern on its first save, even one the example
// reads from another folder, and the pair opens again
procedure TTestExamples.TestPatternSavedWithItsSet;
var
  Example: TExample;
  Document: TPatternDocument;
  Target, Reason: string;
  Blocked: integer;
begin
  for Example in PatternExamples do
  begin
    TearDown;
    AssertTrue('made', ForceDirectories(FFolder));
    Target := ConcatPaths([FFolder, 'mine.sloper']);
    Document := TPatternDocument.Create;
    try
      if not OpenPatternExample(Document, Example, Reason) or not Document.SaveToFile(Target, Reason) or not
        Document.LoadFromFile(Target, Reason) then
        Fail(Example.Path + ': ' + Reason);
      AssertEquals(Example.Path + ' finds its set', '', Document.MeasurementError);
      if Length(Example.Sources) > 0 then
        AssertEquals(Example.Path + ' has it beside', ConcatPaths([FFolder, ExtractFileName(SetDirSeparators(Example.Sources[0]))]),
          Document.MeasurementPath);
      AssertEquals(Example.Path, '', string.Join('; ', PatternProblems(Document.Pattern, Blocked)));
    finally
      FreeAndNil(Document);
    end;
  end;
end;

procedure TTestExamples.TestPatternMissingKeepsTheOpenOne;
var
  Example: TExample;
  Document: TPatternDocument;
  FileName, Reason: string;
begin
  Document := TPatternDocument.Create;
  try
    AssertTrue(Reason, Document.LoadFromFile(CopyExample(PatternExamples[0]), Reason));
    FileName := Document.FileName;
    Example := PatternExamples[0];
    Example.Sources := ['skirt-block/no-such.slm'];
    AssertFalse('its set is missing', OpenPatternExample(Document, Example, Reason));
    AssertTrue('says why', Reason <> '');
    AssertEquals('still open', FileName, Document.FileName);
    AssertTrue('with its set', Assigned(Document.Measurements));
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestExamples.TestMeasurementsOpenAsANewFile;
var
  Example: TExample;
  Document: TMeasurementDocument;
  Reason: string;
begin
  Document := TMeasurementDocument.Create;
  try
    AssertTrue(Reason, Document.Open(CopyExample(MeasurementExamples[0]), Reason));
    for Example in MeasurementExamples do
    begin
      if not OpenMeasurementExample(Document, Example, Reason) then
        Fail(Example.Path + ': ' + Reason);
      AssertEquals(Example.Path + ' has no name', '', Document.FileName);
      AssertFalse(Example.Path + ' has nothing to save', Document.Modified);
      AssertTrue(Example.Path + ' has measurements', Document.Measurements.Count > 0);
    end;
  finally
    FreeAndNil(Document);
  end;
end;

// A file the user changed is kept and named; the same text again is not news
procedure TTestExamples.TestCopyKeepsWhatIsThere;
var
  Example: TExample;
  Target, Changed, Text, Reason: string;
  Kept: TStringArray;
begin
  Example := LayoutExamples[0];
  Target := CopyExample(Example);
  AssertTrue(Reason, CopyExampleFiles(Example, FFolder, Target, Kept, Reason));
  AssertEquals('all the same', 0, Length(Kept));
  Changed := ConcatPaths([FFolder, SetDirSeparators(Example.Sources[0])]);
  AssertTrue(Reason, WriteTextFile(Changed, 'mine', Reason));
  AssertTrue(DeleteFile(Target));
  AssertTrue(Reason, CopyExampleFiles(Example, FFolder, Target, Kept, Reason));
  AssertEquals('one kept', SetDirSeparators(Example.Sources[0]), string.Join('; ', Kept));
  AssertTrue(Reason, ReadTextFile(Changed, Text, Reason));
  AssertEquals('as it was', 'mine', Text);
  AssertTrue('the missing one is copied', FileExists(Target));
end;

procedure TTestExamples.TestCopyRefusesTheExamplesFolder;
var
  Target, Reason: string;
  Kept: TStringArray;
begin
  AssertFalse(CopyExampleFiles(LayoutExamples[0], TAppPaths.ExampleDir, Target, Kept, Reason));
  AssertEquals(rsExampleOwnFolder, Reason);
end;

procedure TTestExamples.TestCopyMissingSourceWritesNothing;
var
  Example: TExample;
  Target, Reason: string;
  Kept: TStringArray;
begin
  Example := LayoutExamples[0];
  Example.Sources := [Example.Sources[0], 'measurements/no-such.slm'];
  AssertFalse(CopyExampleFiles(Example, FFolder, Target, Kept, Reason));
  AssertTrue('says why', Reason <> '');
  AssertFalse('nothing written', DirectoryExists(FFolder));
end;

// The folder is a file
procedure TTestExamples.TestCopyWhereItCannotWrite;
var
  FileName, Target, Reason: string;
  Kept: TStringArray;
begin
  FileName := GetTempFileName(GetTempDir, 'ose');
  try
    AssertTrue(Reason, WriteTextFile(FileName, 'a file', Reason));
    AssertFalse(CopyExampleFiles(LayoutExamples[0], FileName, Target, Kept, Reason));
    AssertTrue('says why', Reason <> '');
  finally
    DeleteFile(FileName);
  end;
end;

procedure TTestExamples.TestLayoutsOpen;
var
  Example: TExample;
  Document: TLayoutDocument;
  Problem: TLayoutProblem;
  Reason: string;
begin
  for Example in LayoutExamples do
  begin
    Document := TLayoutDocument.Create;
    try
      if not Document.Open(CopyExample(Example), Reason) then
        Fail(Example.Path + ': ' + Reason);
      for Problem in Document.Layout.Problems do
        Fail(Example.Path + ': ' + Problem.Text);
    finally
      FreeAndNil(Document);
    end;
  end;
end;

// A drape may leave a piece out, as the circle skirt's does its waistband, so
// only its files are checked
procedure TTestExamples.TestDrapesOpen;
var
  Example: TExample;
  Document: TDrapeDocument;
  Source: TPatternSource;
  Reason: string;
begin
  for Example in DrapeExamples do
  begin
    Document := TDrapeDocument.Create;
    try
      if not Document.Open(CopyExample(Example), Reason) then
        Fail(Example.Path + ': ' + Reason);
      for Source in Document.Drape.Sources do
        AssertEquals(Example.Path + ' has its files', '', Source.LoadError);
    finally
      FreeAndNil(Document);
    end;
  end;
end;

initialization
  RegisterTest(TTestExamples);

end.
