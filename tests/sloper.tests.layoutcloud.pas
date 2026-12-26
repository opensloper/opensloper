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

// Tests of opening and saving a layout in cloud storage with the files it
// uses, against a stand-in storage server
unit Sloper.Tests.LayoutCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, testregistry, Sloper.Output.LayoutDocument, Sloper.Editor.KeepTogether, Sloper.UI.LayoutCloud, Sloper.Tests.DocumentCloud;

type
  TTestLayoutCloud = class(TDocumentCloudTestCase)
  private
    FDocument: TLayoutDocument;
    FCloud: TLayoutCloud;
    procedure WriteHere(const FileName, Text: string);
    procedure AddNote;
    // A layout of front.sloper, with its set ada.slm, in the cloud's mine
    procedure PutLayout;
    // The same on this computer, open
    procedure OpenHere;
    procedure CheckFound(const Msg: string);
    procedure Save(const Msg: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOpenAndSave;
    procedure TestMissingNamedAlone;
    procedure TestNewForPattern;
    procedure TestCopyOfPatternOpensItsLayout;
    procedure TestCopyOfPatternWithoutLayout;
    procedure TestSaveSendsFiles;
    procedure TestSaveDeclined;
    procedure TestSaveUsesOther;
    procedure TestSaveKeepsBoth;
    procedure TestSaveAsInAnotherFolder;
    procedure TestSaveFailedChangesNothing;
    procedure TestChangedWhileSaving;
    procedure TestChangedElsewhere;
    procedure TestSaveHere;
    procedure TestSaveHereDeclined;
    procedure TestSaveHereNotInCopies;
    procedure TestStopped;
    procedure TestFetchPattern;
    procedure TestOpenReadsNothingOutside;
    procedure TestFetchNotDone;
    procedure TestNewSavedOnceSignedIn;
    procedure TestNewNotToOtherUser;
  end;

implementation

uses
  Classes, Sloper.Net.KeyStore, Sloper.Tests.StandInHost, Sloper.Core.JSON, Sloper.Core.Pattern, Sloper.Core.PatternFile,
  Sloper.Core.PatternSources, Sloper.Net.Host,
  Sloper.Net.CloudFiles, Sloper.Output.Layout;

const
  LAYOUT_PATH = 'mine/front.slayout';
  PATTERN_PATH = 'mine/front.sloper';
  SET_PATH = 'mine/ada.slm';

var
  Asked: string;
  Agree: set of TKeepQuestion;

function Ask(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;
var
  Named: string;
begin
  WriteStr(Named, Question);
  if Here then
    Named := Named + ' here';
  Asked := Trim(Asked + ' ' + Named + ':' + string.Join(',', Names));
  Result := Question in Agree;
end;

function PatternText(const SetName: string): string;
var
  Pattern: TPattern;
begin
  Pattern := TPattern.Create;
  try
    Pattern.AddVariable('width', '10');
    Pattern.MeasurementFile := SetName;
    Result := SavePatternToText(Pattern);
  finally
    FreeAndNil(Pattern);
  end;
end;

function LayoutText: string;
var
  Layout: TLayout;
begin
  Layout := TLayout.Create;
  try
    Layout.AddSource('front.sloper', '', '');
    Result := Layout.SaveToText;
  finally
    FreeAndNil(Layout);
  end;
end;

procedure TTestLayoutCloud.SetUp;
begin
  inherited SetUp;
  FDocument := TLayoutDocument.Create;
  FCloud := TLayoutCloud.Create(FDocument);
  Connect(FCloud);
  FCloud.OnAsk := @Ask;
  Asked := '';
  Agree := [Low(TKeepQuestion)..High(TKeepQuestion)];
end;

procedure TTestLayoutCloud.TearDown;
begin
  FreeAndNil(FCloud);
  FreeAndNil(FDocument);
  Asked := '';
  inherited TearDown;
end;

procedure TTestLayoutCloud.WriteHere(const FileName, Text: string);
begin
  AssertTrue(FMessage, WriteTextFileAtomic(ConcatPaths([FFolder, FileName]), Text, FMessage));
end;

procedure TTestLayoutCloud.AddNote;
begin
  FDocument.AddNote;
end;

procedure TTestLayoutCloud.PutLayout;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText('ada.slm'));
  FServer.Write(LAYOUT_PATH, LayoutText);
end;

procedure TTestLayoutCloud.OpenHere;
begin
  WriteHere('ada.slm', SetText(700));
  WriteHere('front.sloper', PatternText('ada.slm'));
  WriteHere('front.slayout', LayoutText);
  AssertTrue(FMessage, FDocument.Open(ConcatPaths([FFolder, 'front.slayout']), FMessage));
  SignIn;
end;

procedure TTestLayoutCloud.CheckFound(const Msg: string);
begin
  AssertEquals(Msg, '', FDocument.Layout.Sources[0].LoadError);
  AssertTrue(Msg + ', with its set', Assigned(FDocument.Layout.Sources[0].Measurements.Find('waist')));
end;

procedure TTestLayoutCloud.Save(const Msg: string);
begin
  AssertTrue(Msg, FCloud.Save);
  CheckEnd(Msg, haDone);
end;

procedure TTestLayoutCloud.TestOpenAndSave;
var
  Writes: integer;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  CheckFound('all of it is here');
  AssertFalse('each is in place', FCloud.SaveAsks);
  AddNote;
  Writes := FServer.WriteCount;
  Save('Saved');
  AssertEquals('only the layout is sent', Writes + 1, FServer.WriteCount);
  AssertEquals('nothing asked', '', Asked);
  AssertFalse('saved', FDocument.Modified);
  AssertEquals(FDocument.Layout.SaveToText, FServer.TextOf(LAYOUT_PATH));
end;

procedure TTestLayoutCloud.TestMissingNamedAlone;
begin
  FServer.Write(LAYOUT_PATH, LayoutText);
  Open(LAYOUT_PATH);
  AssertEquals('not where the copies are', Format(rsPatternSourcesNoFile, ['front.sloper']), FDocument.Layout.Sources[0].LoadError);
end;

procedure TTestLayoutCloud.TestNewForPattern;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText('ada.slm'));
  Open(PATTERN_PATH);
  AssertFalse('no file of its own yet', FCloud.IsOpen);
  AssertEquals('offered beside the pattern', LAYOUT_PATH, FCloud.NewPath);
  CheckFound('the pattern is here');
  SaveAs('First save', FCloud.NewPath);
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  AssertEquals('no longer new', '', FCloud.NewPath);
  AssertEquals('nothing asked', '', Asked);
end;

procedure TTestLayoutCloud.TestCopyOfPatternOpensItsLayout;
begin
  PutLayout;
  AssertTrue('Handed over', FCloud.OpenCopy(CloudLocalFile(CloudHome(FServer.Address, 'ada', PATTERN_PATH))) = False);
  Open(PATTERN_PATH);
  AssertTrue('Handed over', FCloud.OpenCopy(CloudLocalFile(CloudHome(FCloud.Account.Origin, 'ada', PATTERN_PATH))));
  CheckEnd('Opened', haDone);
  AssertEquals('its layout', LAYOUT_PATH, FCloud.OpenPath);
end;

procedure TTestLayoutCloud.TestCopyOfPatternWithoutLayout;
begin
  FServer.Write(PATTERN_PATH, PatternText(''));
  Open(PATTERN_PATH);
  AssertTrue('Handed over', FCloud.OpenCopy(CloudLocalFile(CloudHome(FCloud.Account.Origin, 'ada', PATTERN_PATH))));
  CheckEnd('Opened', haDone);
  AssertEquals('a new one', LAYOUT_PATH, FCloud.NewPath);
  AssertEquals('of the pattern', 1, FDocument.Layout.Sources.Count);
end;

procedure TTestLayoutCloud.TestSaveSendsFiles;
begin
  OpenHere;
  SaveAs('Saved there', LAYOUT_PATH);
  AssertEquals('kqSaveCopies:ada.slm,front.sloper', Asked);
  AssertEquals('the set', SetText(700), FServer.TextOf(SET_PATH));
  AssertEquals('the pattern', PatternText('ada.slm'), FServer.TextOf(PATTERN_PATH));
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  AssertTrue('read from the copy', InCloudFolder(FDocument.Layout.Sources[0].PatternPath));
  CheckFound('found there');
  AssertFalse('saved', FDocument.Modified);
end;

procedure TTestLayoutCloud.TestSaveDeclined;
begin
  OpenHere;
  Agree := [];
  SaveAs('Declined', LAYOUT_PATH, haRefused);
  AssertTrue('as the user chose', FEnded.Declined);
  AssertEquals('nothing sent', 0, Length(FServer.FileNames));
  AssertFalse('still here', FCloud.IsOpen);
  CheckFound('as it was');
end;

procedure TTestLayoutCloud.TestSaveUsesOther;
begin
  OpenHere;
  FServer.Write(SET_PATH, SetText(600));
  SaveAs('Saved', LAYOUT_PATH);
  AssertEquals('kqUseOther:ada.slm kqSaveCopies:front.sloper', Asked);
  AssertEquals('left as it was', SetText(600), FServer.TextOf(SET_PATH));
  AssertEquals('and read', 600, Round(FDocument.Layout.Sources[0].Measurements.Find('waist').Value));
end;

procedure TTestLayoutCloud.TestSaveKeepsBoth;
begin
  OpenHere;
  FServer.Write(SET_PATH, SetText(600));
  Agree := [kqSaveAs, kqSaveCopies];
  SaveAs('Saved', LAYOUT_PATH);
  AssertEquals('left as it was', SetText(600), FServer.TextOf(SET_PATH));
  AssertEquals('beside it', SetText(700), FServer.TextOf('mine/ada2.slm'));
  AssertEquals('named by the pattern', PatternText('ada2.slm'), FServer.TextOf(PATTERN_PATH));
  AssertEquals('and read', 700, Round(FDocument.Layout.Sources[0].Measurements.Find('waist').Value));
end;

procedure TTestLayoutCloud.TestSaveAsInAnotherFolder;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  SaveAs('Saved', 'yours/front.slayout');
  AssertEquals('its files go along', PatternText('ada.slm'), FServer.TextOf('yours/front.sloper'));
  AssertEquals('read from there', CloudLocalFile(CloudHome(FCloud.Account.Origin, 'ada', 'yours/front.sloper')),
    FDocument.Layout.Sources[0].PatternPath);
end;

procedure TTestLayoutCloud.TestSaveFailedChangesNothing;
var
  Before: string;
begin
  OpenHere;
  FServer.Write(LAYOUT_PATH, LayoutText);
  AddNote;
  Before := FDocument.Layout.SaveToText;
  AssertTrue(FCloud.SaveAs(LAYOUT_PATH, 'old'));
  CheckEnd('Another is there', haChanged);
  AssertEquals('the layout as it was', Before, FDocument.Layout.SaveToText);
  AssertEquals('its place too', ConcatPaths([FFolder, 'front.slayout']), FDocument.Layout.FileName);
  AssertTrue('not saved', FDocument.Modified);
end;

procedure TTestLayoutCloud.TestChangedWhileSaving;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  AddNote;
  AssertTrue(FCloud.Save);
  AddNote;
  CheckEnd('Saved', haDone);
  AssertTrue('the second is not', FDocument.Modified);
  AssertEquals('both are kept', 2, Length(FDocument.Layout.Notes));
end;

procedure TTestLayoutCloud.TestChangedElsewhere;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  FServer.Write(LAYOUT_PATH, LayoutText);
  AddNote;
  AssertTrue(FCloud.Save);
  CheckEnd('Not over it', haChanged);
  AssertTrue('not saved', FDocument.Modified);
end;

procedure TTestLayoutCloud.TestSaveHere;
var
  Declined: boolean;
  Text: string;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  AssertTrue(FMessage, FCloud.SaveHere(ConcatPaths([FFolder, 'front.slayout']), FMessage, Declined));
  AssertEquals('kqSaveCopies here:ada.slm,front.sloper', Asked);
  AssertFalse('kept here now', FCloud.IsOpen);
  AssertFalse('reads the copy here', InCloudFolder(FDocument.Layout.Sources[0].PatternPath));
  CheckFound('found here');
  AssertTrue(FMessage, ReadTextFile(ConcatPaths([FFolder, 'front.slayout']), Text, FMessage));
  AssertEquals('nothing names the copies', 0, Pos('cloud', Text));
end;

procedure TTestLayoutCloud.TestSaveHereDeclined;
var
  Declined: boolean;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  Agree := [];
  AssertFalse(FCloud.SaveHere(ConcatPaths([FFolder, 'front.slayout']), FMessage, Declined));
  AssertTrue('as the user chose', Declined);
  AssertFalse('nothing written', FileExists(ConcatPaths([FFolder, 'front.slayout'])));
  AssertTrue('still there', FCloud.IsOpen);
end;

procedure TTestLayoutCloud.TestSaveHereNotInCopies;
var
  Declined: boolean;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  AssertFalse(FCloud.SaveHere(FDocument.Layout.FileName, FMessage, Declined));
  AssertFalse('refused, not declined', Declined);
  AssertTrue('says why', FMessage <> '');
end;

procedure TTestLayoutCloud.TestStopped;
begin
  OpenHere;
  AssertTrue(FCloud.SaveAs(LAYOUT_PATH, ''));
  FCloud.Stop;
  CheckEnd('Stopped', haAborted);
  AssertEquals('no layout there', '', FServer.TextOf(LAYOUT_PATH));
  CheckFound('as it was');
end;

procedure TTestLayoutCloud.TestFetchPattern;
const
  OTHER_SET = 'other/ben.slm';
  OTHER_PATTERN = 'other/back.sloper';
begin
  PutLayout;
  FServer.Write(OTHER_SET, SetText(800));
  FServer.Write(OTHER_PATTERN, PatternText('ben.slm'));
  Open(LAYOUT_PATH);
  AssertTrue(FCloud.Fetch(OTHER_PATTERN));
  CheckEnd('Fetched', haDone);
  AssertEquals('The layout stays open', LAYOUT_PATH, FCloud.OpenPath);
  AssertFalse('and as it was', FDocument.Modified);
  FDocument.AddPattern(FDocument.Layout.StoredPath(FCloud.Fetched));
  AssertEquals('found', '', FDocument.Layout.Sources[1].LoadError);
  AssertTrue('with its set', Assigned(FDocument.Layout.Sources[1].Measurements));
  Save('Saved with both');
  AssertEquals('asked for the new ones alone', 'kqSaveCopies:ben.slm,back.sloper', Asked);
  AssertEquals('copied to its folder', SetText(800), FServer.TextOf('mine/ben.slm'));
  AssertTrue('the pattern too', FServer.TextOf('mine/back.sloper') <> '');
end;

procedure TTestLayoutCloud.TestFetchNotDone;
begin
  PutLayout;
  Open(LAYOUT_PATH);
  AssertTrue(FCloud.Fetch(PATTERN_PATH));
  CheckEnd('Fetched', haDone);
  AssertTrue(FCloud.Fetch('mine/gone.sloper'));
  AssertFalse('One at a time', FCloud.Fetch(PATTERN_PATH));
  CheckEnd('Gone', haMissing);
  AssertEquals('Which one', 'mine/gone.sloper', FEnded.Path);
  AssertEquals('Not the one before', '', FCloud.Fetched);
  AssertTrue('Still open', FCloud.IsOpen);
end;

// Also when the tab has found out that nobody is signed in
procedure TTestLayoutCloud.TestNewSavedOnceSignedIn;
begin
  FServer.Write(PATTERN_PATH, PatternText(''));
  Open(PATTERN_PATH);
  AssertTrue(DeleteHostKey(FServer.Address, FMessage));
  FCloud.List('');
  while FListCount = 0 do
    CheckSynchronize(IDLE_MS);
  AssertEquals('Signed out', '', FCloud.Account.User);
  AssertTrue(FCloud.SaveNew);
  CheckEnd('Not yet', haSignedOut);
  AssertTrue(SaveHostKey(FServer.Address, STAND_IN_KEY, FMessage));
  AssertTrue(FCloud.SaveAgain);
  CheckEnd('Signed in again', haDone);
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  AssertFalse('No longer new', FCloud.SaveNew);
end;

procedure TTestLayoutCloud.TestNewNotToOtherUser;
const
  OTHER_KEY = 'ben-key';
begin
  FServer.Write(PATTERN_PATH, PatternText(''));
  Open(PATTERN_PATH);
  FServer.User := 'ben';
  FServer.Key := OTHER_KEY;
  AssertTrue(SaveHostKey(FServer.Address, OTHER_KEY, FMessage));
  AssertTrue(FCloud.SaveNew);
  CheckEnd('Refused', haRefused);
  AssertTrue('Says whose it is', Pos('ada', FEnded.Message) > 0);
  AssertEquals('Nothing sent', '', FServer.TextOf(LAYOUT_PATH));
end;

// Neither a pattern the layout names nor the set such a pattern names
procedure TTestLayoutCloud.TestOpenReadsNothingOutside;
var
  Outside, SetFile: string;
  Layout: TLayout;
begin
  Outside := ConcatPaths([FFolder, 'private.sloper']);
  SetFile := ConcatPaths([FFolder, 'private.slm']);
  AssertTrue(WriteTextFile(Outside, PatternText(''), FMessage));
  AssertTrue(WriteTextFile(SetFile, SetText(700), FMessage));
  FServer.Write(PATTERN_PATH, PatternText(SetFile));
  Layout := TLayout.Create;
  try
    Layout.AddSource('front.sloper', '', '');
    Layout.AddSource(Outside, '', '');
    FServer.Write(LAYOUT_PATH, Layout.SaveToText);
  finally
    FreeAndNil(Layout);
  end;
  Open(LAYOUT_PATH);
  AssertTrue('The set', InCloudFolder(FDocument.Layout.Sources[0].MissingFile));
  AssertTrue('The pattern', InCloudFolder(FDocument.Layout.Sources[1].MissingFile));
end;

initialization
  RegisterTest(TTestLayoutCloud);
end.
