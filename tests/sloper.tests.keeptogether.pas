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

// Tests of which files go with a layout saved elsewhere, and under what names
unit Sloper.Tests.KeepTogether;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, testregistry, Sloper.Output.LayoutDocument, Sloper.Editor.KeepTogether, Sloper.Tests.TestCase;

type
  TTestKeepTogether = class(TOSTestCase)
  private
    FFolder, FMessage: string;
    FDocument: TLayoutDocument;
    FKeep: TKeepTogether;
    FAsked: string;
    FAgree: set of TKeepQuestion;
    function Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
    function PathOf(const FileName: string): string;
    procedure WriteFile(const FileName, Text: string);
    procedure WritePattern(const FileName, SetName: string);
    // A layout of these patterns, in mine
    procedure MakeLayout(const Patterns: array of string);
    procedure Keep(const Folder: string);
    // Answers each look with what Folder has, and gives the names in order
    function LookAll(const Folder: string): string;
    function SetNamedIn(const FileName: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestInPlaceAsksNothing;
    procedure TestSetsFirstThenPatterns;
    procedure TestSameNamesKeptApart;
    procedure TestPatternNamesItsSetAnew;
    procedure TestSameTextUsed;
    procedure TestOtherUsed;
    procedure TestOtherKeptAsNextFree;
    procedure TestNextFreeNotOneInUse;
    procedure TestDeclined;
    procedure TestMissingOnlyRecorded;
    procedure TestFilter;
    procedure TestMovedSaveKeepsPaths;
    procedure TestUndoAfterMovedSave;
  end;

implementation

uses
  FileUtil, Sloper.Core.JSON, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.PatternSources, Sloper.Core.Measurements;

procedure TTestKeepTogether.SetUp;
begin
  FFolder := ConcatPaths([GetTempDir, 'sloper-keep-' + IntToStr(Random(MaxInt))]);
  ForceDirectories(PathOf('mine'));
  ForceDirectories(PathOf('sets'));
  ForceDirectories(PathOf('there'));
  FDocument := TLayoutDocument.Create;
  FAsked := '';
  FAgree := [Low(TKeepQuestion)..High(TKeepQuestion)];
end;

procedure TTestKeepTogether.TearDown;
begin
  FreeAndNil(FKeep);
  FreeAndNil(FDocument);
  DeleteDirectory(FFolder, False);
end;

function TTestKeepTogether.Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
var
  Named: string;
begin
  WriteStr(Named, Question);
  FAsked := Trim(FAsked + ' ' + Named + ':' + string.Join(',', Names));
  Result := Question in FAgree;
end;

function TTestKeepTogether.PathOf(const FileName: string): string;
begin
  Result := ConcatPaths([FFolder, SetDirSeparators(FileName)]);
end;

procedure TTestKeepTogether.WriteFile(const FileName, Text: string);
begin
  AssertTrue(FMessage, WriteTextFileAtomic(PathOf(FileName), Text, FMessage));
end;

procedure TTestKeepTogether.WritePattern(const FileName, SetName: string);
var
  Pattern: TPattern;
begin
  Pattern := TPattern.Create;
  try
    Pattern.AddVariable('width', '10');
    Pattern.MeasurementFile := SetName;
    WriteFile(FileName, SavePatternToText(Pattern));
  finally
    FreeAndNil(Pattern);
  end;
end;

function SetText(Waist: integer): string;
var
  Measurements: TMeasurementSet;
begin
  Measurements := TMeasurementSet.Create;
  try
    Measurements.Add('waist', Waist, '');
    Result := Measurements.SaveToText;
  finally
    FreeAndNil(Measurements);
  end;
end;

procedure TTestKeepTogether.MakeLayout(const Patterns: array of string);
var
  Path: string;
begin
  FDocument.Layout.FileName := PathOf('mine/all.slayout');
  for Path in Patterns do
    FDocument.AddPattern(Path);
  AssertTrue(FMessage, FDocument.Save(FDocument.Layout.FileName, FMessage));
end;

procedure TTestKeepTogether.Keep(const Folder: string);
begin
  FreeAndNil(FKeep);
  FKeep := TKeepTogether.Create(FDocument.Layout.Sources, '', FDocument.Layout.FileName, PathOf(Folder));
  FKeep.OnAsk := @Ask;
end;

function TTestKeepTogether.LookAll(const Folder: string): string;
var
  FileName, Text, There: string;
  State: TKeepState;
begin
  Result := '';
  while FKeep.NextLook(FileName, Text) do
  begin
    Result := Trim(Result + ' ' + FileName);
    State := ksFree;
    if FileExists(PathOf(Folder + '/' + FileName)) then
    begin
      AssertTrue(ReadTextFile(PathOf(Folder + '/' + FileName), There, FMessage));
      State := ksOtherText;
      if There = Text then
        State := ksSameText;
    end;
    FKeep.Found(State);
  end;
end;

function TTestKeepTogether.SetNamedIn(const FileName: string): string;
var
  Index: integer;
  Pattern: TPattern;
begin
  Result := '?';
  for Index := 0 to FKeep.Count - 1 do
    if FKeep.Files[Index].Name = FileName then
    begin
      Pattern := TPattern.Create;
      try
        AssertTrue(FMessage, LoadPatternFromText(Pattern, FKeep.Files[Index].Text, FMessage));
        Result := Pattern.MeasurementFile;
      finally
        FreeAndNil(Pattern);
      end;
    end;
end;

procedure TTestKeepTogether.TestInPlaceAsksNothing;
var
  FromFiles, ToFiles: TStringArray;
begin
  WriteFile('mine/ada.slm', SetText(700));
  WritePattern('mine/front.sloper', 'ada.slm');
  MakeLayout(['front.sloper']);
  Keep('mine');
  AssertTrue('in place', FKeep.Settled);
  AssertEquals('nothing to look at', '', LookAll('mine'));
  AssertTrue('nothing to ask', FKeep.AskToSave);
  AssertEquals('', FAsked);
  FKeep.GetMoves(PathOf('mine'), FromFiles, ToFiles);
  AssertEquals('nothing moves', 0, Length(FromFiles));
end;

procedure TTestKeepTogether.TestSetsFirstThenPatterns;
begin
  WriteFile('mine/ada.slm', SetText(700));
  WritePattern('mine/front.sloper', 'ada.slm');
  WritePattern('mine/back.sloper', '');
  MakeLayout(['front.sloper', 'back.sloper']);
  Keep('there');
  AssertFalse('not there yet', FKeep.Settled);
  AssertEquals('ada.slm front.sloper back.sloper', LookAll('there'));
  AssertTrue('agreed', FKeep.AskToSave);
  AssertEquals('one question', 'kqSaveCopies:ada.slm,front.sloper,back.sloper', FAsked);
end;

procedure TTestKeepTogether.TestSameNamesKeptApart;
begin
  WriteFile('sets/ada.slm', SetText(600));
  WriteFile('mine/ada.slm', SetText(700));
  WritePattern('mine/front.sloper', 'ada.slm');
  MakeLayout(['front.sloper', 'front.sloper']);
  FDocument.SetMeasurements(FDocument.Layout.Sources[1], '../sets/ada.slm');
  Keep('there');
  AssertEquals('the pattern once', 'ada.slm ada2.slm front.sloper', LookAll('there'));
  AssertEquals('ada.slm', SetNamedIn('front.sloper'));
end;

procedure TTestKeepTogether.TestPatternNamesItsSetAnew;
begin
  WriteFile('sets/ada.slm', SetText(700));
  WritePattern('mine/front.sloper', '../sets/ada.slm');
  MakeLayout(['front.sloper']);
  Keep('there');
  AssertEquals('ada.slm front.sloper', LookAll('there'));
  AssertEquals('named plainly', 'ada.slm', SetNamedIn('front.sloper'));
end;

procedure TTestKeepTogether.TestSameTextUsed;
begin
  WriteFile('mine/ada.slm', SetText(700));
  WriteFile('there/ada.slm', SetText(700));
  WritePattern('mine/front.sloper', 'ada.slm');
  MakeLayout(['front.sloper']);
  Keep('there');
  LookAll('there');
  FKeep.AskToSave;
  AssertEquals('only the pattern', 'kqSaveCopies:front.sloper', FAsked);
  AssertFalse('the one there is used', FKeep.Files[0].Write);
end;

procedure TTestKeepTogether.TestOtherUsed;
begin
  WriteFile('mine/ada.slm', SetText(700));
  WriteFile('there/ada.slm', SetText(600));
  WritePattern('mine/front.sloper', 'ada.slm');
  MakeLayout(['front.sloper']);
  Keep('there');
  LookAll('there');
  AssertEquals('kqUseOther:ada.slm', FAsked);
  AssertFalse('not written over', FKeep.Files[0].Write);
end;

procedure TTestKeepTogether.TestOtherKeptAsNextFree;
begin
  WriteFile('mine/ada.slm', SetText(700));
  WriteFile('there/ada.slm', SetText(600));
  WriteFile('there/ada2.slm', SetText(500));
  WritePattern('mine/front.sloper', 'ada.slm');
  MakeLayout(['front.sloper']);
  FAgree := [kqSaveAs, kqSaveCopies];
  Keep('there');
  AssertEquals('ada.slm ada2.slm ada3.slm front.sloper', LookAll('there'));
  AssertTrue(FKeep.AskToSave);
  AssertEquals('asked once about each', 'kqUseOther:ada.slm kqSaveAs:ada.slm,ada3.slm kqSaveCopies:front.sloper', FAsked);
  AssertEquals('the pattern follows it', 'ada3.slm', SetNamedIn('front.sloper'));
end;

procedure TTestKeepTogether.TestNextFreeNotOneInUse;
begin
  WriteFile('mine/ada.slm', SetText(700));
  WriteFile('mine/ada2.slm', SetText(650));
  WriteFile('there/ada.slm', SetText(600));
  WritePattern('mine/front.sloper', 'ada.slm');
  WritePattern('mine/back.sloper', 'ada2.slm');
  MakeLayout(['front.sloper', 'back.sloper']);
  FAgree := [kqSaveAs, kqSaveCopies];
  Keep('there');
  AssertEquals('ada.slm ada3.slm ada2.slm front.sloper back.sloper', LookAll('there'));
  AssertEquals('ada2.slm', SetNamedIn('back.sloper'));
end;

procedure TTestKeepTogether.TestDeclined;
begin
  WriteFile('there/front.sloper', '{}');
  WritePattern('mine/front.sloper', '');
  WritePattern('mine/back.sloper', '');
  MakeLayout(['front.sloper', 'back.sloper']);
  FAgree := [];
  Keep('there');
  AssertEquals('no more after it', 'front.sloper front2.sloper', LookAll('there'));
  AssertFalse('declined', FKeep.AskToSave);
  AssertEquals('kqUseOther:front.sloper kqSaveAs:front.sloper,front2.sloper', FAsked);
end;

procedure TTestKeepTogether.TestMissingOnlyRecorded;
var
  FromFiles, ToFiles: TStringArray;
begin
  WritePattern('mine/front.sloper', '');
  MakeLayout(['front.sloper', '../sets/gone.sloper']);
  Keep('there');
  AssertEquals('front.sloper', LookAll('there'));
  FKeep.GetMoves(PathOf('there'), FromFiles, ToFiles);
  AssertEquals('both', 2, Length(ToFiles));
  AssertEquals('to be put beside it later', PathOf('there/gone.sloper'), ToFiles[1]);
end;

function InSets(const Path: string): boolean;
begin
  Result := Pos(PathDelim + 'sets' + PathDelim, Path) > 0;
end;

procedure TTestKeepTogether.TestFilter;
begin
  WritePattern('sets/front.sloper', '');
  WritePattern('mine/back.sloper', '');
  MakeLayout(['../sets/front.sloper', 'back.sloper']);
  FKeep := TKeepTogether.Create(FDocument.Layout.Sources, '', FDocument.Layout.FileName, PathOf('there'), @InSets);
  AssertEquals('front.sloper', LookAll('there'));
end;

procedure TTestKeepTogether.TestMovedSaveKeepsPaths;
begin
  WriteFile('sets/ada.slm', SetText(700));
  WritePattern('mine/front.sloper', '');
  MakeLayout(['front.sloper']);
  FDocument.SetMeasurements(FDocument.Layout.Sources[0], '../sets/ada.slm');
  AssertTrue(FMessage, FDocument.Save(PathOf('sets/all.slayout'), FMessage));
  AssertEquals('../mine/front.sloper', FDocument.Layout.Sources[0].PatternFile);
  AssertEquals('ada.slm', FDocument.Layout.Sources[0].MeasurementFile);
  AssertEquals('found', '', FDocument.Layout.Sources[0].LoadError);
  AssertFalse('saved', FDocument.Modified);
  AssertTrue(FMessage, FDocument.Open(PathOf('sets/all.slayout'), FMessage));
  AssertEquals('found when opened', '', FDocument.Layout.Sources[0].LoadError);
end;

procedure TTestKeepTogether.TestUndoAfterMovedSave;
begin
  WritePattern('mine/front.sloper', '');
  WritePattern('mine/back.sloper', '');
  MakeLayout(['front.sloper']);
  FDocument.AddPattern('back.sloper');
  AssertTrue(FMessage, FDocument.Save(PathOf('there/all.slayout'), FMessage));
  FDocument.Undo;
  AssertEquals('one', 1, FDocument.Layout.Sources.Count);
  AssertEquals('found from there', '', FDocument.Layout.Sources[0].LoadError);
  AssertTrue('not as saved', FDocument.Modified);
  FDocument.Redo;
  AssertEquals('found again', '', FDocument.Layout.Sources[1].LoadError);
  AssertFalse('as saved', FDocument.Modified);
end;

initialization
  RegisterTest(TTestKeepTogether);
end.
