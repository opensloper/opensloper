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

// Tests of opening and saving a drape in cloud storage with the files it
// uses, against a stand-in storage server. What it shares with a layout is in
// Sloper.Tests.LayoutCloud.
unit Sloper.Tests.DrapeCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, testregistry, Sloper.Document.DrapeDocument, Sloper.Editor.KeepTogether, Sloper.UI.DrapeCloud, Sloper.Tests.DocumentCloud;

type
  TTestDrapeCloud = class(TDocumentCloudTestCase)
  private
    FDocument: TDrapeDocument;
    FCloud: TDrapeCloud;
    procedure WriteHere(const FileName, Text: string);
    procedure ChangeGap(Gap: double);
    // A drape of front.sloper, with its set ada.slm, on a body of body.slm
    procedure PutDrape;
    // The same on this computer, open, with the body's set in its own folder
    procedure OpenHere;
    procedure CheckFound(const Msg: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOpenAndSave;
    procedure TestMissingBodyNamedAlone;
    procedure TestFitProblemNamesNoCopy;
    procedure TestNewForPattern;
    procedure TestCopyOfPatternOpensItsDrape;
    procedure TestSaveSendsFiles;
    procedure TestSaveDeclined;
    procedure TestOtherBodySetKeptApart;
    procedure TestUndoAfterSaveAs;
    procedure TestSaveHere;
    procedure TestSaveFitView;
    procedure TestFitViewReplaced;
    procedure TestFitViewNotReplaced;
    procedure TestFitViewFailedThenTriedAgain;
    procedure TestFitViewNotToOtherUser;
    procedure TestFitViewNeedsCloudDrape;
    procedure TestOpenAt;
    procedure TestOpenAtOfOtherUser;
  end;

implementation

uses
  Classes, Sloper.Core.JSON, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.PatternSources, Sloper.Core.DrapeFile,
  Sloper.Net.Host, Sloper.Net.KeyStore, Sloper.Net.CloudFiles, Sloper.Output.DrapeExport, Sloper.Tests.StandInStorage;

const
  DRAPE_PATH = 'mine/front.sdrape';
  PATTERN_PATH = 'mine/front.sloper';
  SET_PATH = 'mine/ada.slm';
  BODY_PATH = 'mine/body.slm';
  NEW_GAP = 12;
  VIEW_PATH = 'mine/front.fitview.json';
  VIEW_TEXT = '{"format": "fit-view"}';
  OTHER_KEY = 'ben-key';
  OLD_VIEW = '{"format": "fit-view", "old": true}';

var
  Asked: string;
  Agree: set of TKeepQuestion;
  Replace: boolean;

function AskReplace(const FileName: string): boolean;
begin
  Asked := Trim(Asked + ' replace:' + FileName);
  Result := Replace;
end;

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

function PatternText: string;
var
  Pattern: TPattern;
begin
  Pattern := TPattern.Create;
  try
    Pattern.AddVariable('width', '10');
    Pattern.MeasurementFile := 'ada.slm';
    Result := SavePatternToText(Pattern);
  finally
    FreeAndNil(Pattern);
  end;
end;

function DrapeText(const BodySet: string): string;
var
  Drape: TDrape;
begin
  Drape := TDrape.Create;
  try
    Drape.AddSource('front.sloper', '', '');
    Drape.Body.MeasurementFile := BodySet;
    Result := Drape.SaveToText;
  finally
    FreeAndNil(Drape);
  end;
end;

procedure TTestDrapeCloud.SetUp;
begin
  inherited SetUp;
  FDocument := TDrapeDocument.Create;
  FCloud := TDrapeCloud.Create(FDocument);
  Connect(FCloud);
  FCloud.OnAsk := @Ask;
  FCloud.OnReplace := @AskReplace;
  Replace := True;
  Asked := '';
  Agree := [Low(TKeepQuestion)..High(TKeepQuestion)];
end;

procedure TTestDrapeCloud.TearDown;
begin
  FreeAndNil(FCloud);
  FreeAndNil(FDocument);
  Asked := '';
  inherited TearDown;
end;

procedure TTestDrapeCloud.WriteHere(const FileName, Text: string);
begin
  AssertTrue(FMessage, WriteTextFileAtomic(ConcatPaths([FFolder, FileName]), Text, FMessage));
end;

procedure TTestDrapeCloud.ChangeGap(Gap: double);
begin
  FDocument.BeginChange('Gap');
  FDocument.Drape.Gap := Gap;
  AssertTrue('a step', FDocument.EndChange);
end;

procedure TTestDrapeCloud.PutDrape;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(BODY_PATH, SetText(800));
  FServer.Write(PATTERN_PATH, PatternText);
  FServer.Write(DRAPE_PATH, DrapeText('body.slm'));
end;

procedure TTestDrapeCloud.OpenHere;
begin
  ForceDirectories(ConcatPaths([FFolder, 'bodies']));
  WriteHere('ada.slm', SetText(700));
  WriteHere(ConcatPaths(['bodies', 'body.slm']), SetText(800));
  WriteHere('front.sloper', PatternText);
  WriteHere('front.sdrape', DrapeText('bodies/body.slm'));
  AssertTrue(FMessage, FDocument.Open(ConcatPaths([FFolder, 'front.sdrape']), FMessage));
  CheckFound('here');
  SignIn;
end;

procedure TTestDrapeCloud.CheckFound(const Msg: string);
begin
  AssertEquals(Msg, '', FDocument.Drape.Sources[0].LoadError);
  AssertTrue(Msg + ', with its set', Assigned(FDocument.Drape.Sources[0].Measurements.Find('waist')));
  AssertTrue(Msg + ', and the body''s', FileExists(FDocument.Drape.BodySetPath));
end;

procedure TTestDrapeCloud.TestOpenAndSave;
var
  Writes: integer;
begin
  PutDrape;
  Open(DRAPE_PATH);
  AssertEquals(DRAPE_PATH, FCloud.OpenPath);
  CheckFound('all of it is here');
  AssertFalse('each is in place', FCloud.SaveAsks);
  ChangeGap(NEW_GAP);
  Writes := FServer.WriteCount;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
  AssertEquals('only the drape is sent', Writes + 1, FServer.WriteCount);
  AssertEquals('nothing asked', '', Asked);
  AssertFalse('saved', FDocument.Modified);
  AssertEquals(FDocument.Drape.SaveToText, FServer.TextOf(DRAPE_PATH));
end;

procedure TTestDrapeCloud.TestMissingBodyNamedAlone;
var
  Problem: TDrapeProblem;
  Texts: string;
begin
  PutDrape;
  FServer.Write(DRAPE_PATH, DrapeText('gone.slm'));
  Open(DRAPE_PATH);
  Texts := '';
  for Problem in FDocument.Drape.Problems do
    Texts := Texts + Problem.Text + LineEnding;
  AssertTrue(Texts, Pos(Format(rsPatternSourcesNoFile, ['gone.slm']), Texts) > 0);
  AssertEquals('not where the copies are', 0, Pos(CloudFolder, Texts));
end;

procedure TTestDrapeCloud.TestFitProblemNamesNoCopy;
var
  Report: TDrapeFitReport;
begin
  PutDrape;
  Open(DRAPE_PATH);
  AssertFalse(DrapeFitReport(FDocument.Drape, DrapeExportTarget(FDocument.Drape.FileName), Report, FMessage));
  AssertEquals(Format(rsDrapeFitNoExport, ['front.blender.json']), FMessage);
end;

procedure TTestDrapeCloud.TestNewForPattern;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText);
  Open(PATTERN_PATH);
  AssertFalse('nothing there yet', FCloud.IsOpen);
  AssertEquals('offered in its folder', DRAPE_PATH, FCloud.NewPath);
  AssertTrue('to be saved', FDocument.Modified);
  SaveAs('Saved', FCloud.NewPath);
  AssertEquals(DRAPE_PATH, FCloud.OpenPath);
  AssertEquals('all in place', '', Asked);
  AssertEquals('', FCloud.NewPath);
end;

procedure TTestDrapeCloud.TestCopyOfPatternOpensItsDrape;
var
  LocalFile: string;
begin
  PutDrape;
  Open(PATTERN_PATH);
  LocalFile := FDocument.Drape.Sources[0].PatternPath;
  AssertTrue(FCloud.OpenCopy(LocalFile));
  CheckEnd('Opened', haDone);
  AssertEquals('not a new one', DRAPE_PATH, FCloud.OpenPath);
end;

procedure TTestDrapeCloud.TestSaveSendsFiles;
begin
  OpenHere;
  SaveAs('Saved', DRAPE_PATH);
  AssertEquals('one question', 'kqSaveCopies:ada.slm,body.slm,front.sloper', Asked);
  AssertEquals('the body''s set', SetText(800), FServer.TextOf(BODY_PATH));
  AssertEquals('the pattern', PatternText, FServer.TextOf(PATTERN_PATH));
  AssertEquals('each named plainly', DrapeText('body.slm'), FServer.TextOf(DRAPE_PATH));
  AssertFalse('saved', FDocument.Modified);
  CheckFound('read from there');
  AssertTrue('the body too', InCloudFolder(FDocument.Drape.BodySetPath));
end;

procedure TTestDrapeCloud.TestSaveDeclined;
var
  Before: string;
begin
  OpenHere;
  Before := FDocument.Drape.SaveToText;
  Agree := [];
  AssertTrue(FCloud.SaveAs(DRAPE_PATH, ''));
  CheckEnd('Declined', haRefused);
  AssertTrue('as the user chose', FEnded.Declined);
  AssertTrue('says which', Pos('front.sdrape', FEnded.Message) > 0);
  AssertEquals('nothing sent', '', FServer.TextOf(BODY_PATH));
  AssertEquals('as it was', Before, FDocument.Drape.SaveToText);
end;

procedure TTestDrapeCloud.TestOtherBodySetKeptApart;
begin
  OpenHere;
  FServer.Write(BODY_PATH, SetText(600));
  Agree := [kqSaveAs, kqSaveCopies];
  SaveAs('Saved', DRAPE_PATH);
  AssertEquals('left as it was', SetText(600), FServer.TextOf(BODY_PATH));
  AssertEquals('beside it', SetText(800), FServer.TextOf('mine/body2.slm'));
  AssertEquals('named by the drape', 'body2.slm', FDocument.Drape.Body.MeasurementFile);
end;

procedure TTestDrapeCloud.TestUndoAfterSaveAs;
begin
  OpenHere;
  ChangeGap(NEW_GAP);
  SaveAs('Saved', DRAPE_PATH);
  FDocument.Undo;
  AssertTrue('not as saved', FDocument.Modified);
  CheckFound('undone');
  AssertTrue('from there', InCloudFolder(FDocument.Drape.BodySetPath));
  FDocument.Redo;
  AssertFalse('as saved', FDocument.Modified);
end;

procedure TTestDrapeCloud.TestSaveHere;
var
  Declined: boolean;
  Text: string;
begin
  PutDrape;
  Open(DRAPE_PATH);
  AssertTrue(FMessage, FCloud.SaveHere(ConcatPaths([FFolder, 'front.sdrape']), FMessage, Declined));
  AssertEquals('kqSaveCopies here:ada.slm,body.slm,front.sloper', Asked);
  AssertFalse('kept here now', FCloud.IsOpen);
  CheckFound('found here');
  AssertFalse('the body''s too', InCloudFolder(FDocument.Drape.BodySetPath));
  AssertTrue(FMessage, ReadTextFile(ConcatPaths([FFolder, 'front.sdrape']), Text, FMessage));
  AssertEquals('nothing names the copies', DrapeText('body.slm'), Text);
end;

procedure TTestDrapeCloud.TestSaveFitView;
var
  Before: string;
begin
  PutDrape;
  Open(DRAPE_PATH);
  ChangeGap(NEW_GAP);
  Before := FServer.TextOf(DRAPE_PATH);
  AssertTrue(FCloud.SaveFitView(VIEW_TEXT));
  AssertEquals('for the wait to name', VIEW_PATH, FCloud.WorkPath);
  AssertFalse('one at a time', FCloud.SaveFitView(VIEW_TEXT));
  CheckEnd('Saved', haDone);
  AssertEquals(VIEW_PATH, FEnded.Path);
  AssertEquals('beside the drape', VIEW_TEXT, FServer.TextOf(VIEW_PATH));
  AssertEquals('nothing asked', '', Asked);
  AssertEquals('the drape is not sent', Before, FServer.TextOf(DRAPE_PATH));
  AssertTrue('nor taken as saved', FDocument.Modified);
  AssertEquals('still that drape', DRAPE_PATH, FCloud.OpenPath);
  AssertFalse('no copy of it here', FileExists(ChangeFileExt(FDocument.Drape.FileName, '.fitview.json')));
end;

procedure TTestDrapeCloud.TestFitViewReplaced;
begin
  PutDrape;
  FServer.Write(VIEW_PATH, OLD_VIEW);
  Open(DRAPE_PATH);
  AssertTrue(FCloud.SaveFitView(VIEW_TEXT));
  CheckEnd('Saved', haDone);
  AssertEquals('replace:front.fitview.json', Asked);
  AssertEquals(VIEW_TEXT, FServer.TextOf(VIEW_PATH));
end;

procedure TTestDrapeCloud.TestFitViewNotReplaced;
begin
  PutDrape;
  FServer.Write(VIEW_PATH, OLD_VIEW);
  Open(DRAPE_PATH);
  Replace := False;
  AssertTrue(FCloud.SaveFitView(VIEW_TEXT));
  CheckEnd('Left', haAborted);
  AssertEquals(OLD_VIEW, FServer.TextOf(VIEW_PATH));
end;

procedure TTestDrapeCloud.TestFitViewFailedThenTriedAgain;
const
  TOO_LARGE = 413;
begin
  PutDrape;
  Open(DRAPE_PATH);
  FServer.Force(TOO_LARGE, '{"error": "too-large", "message": "Too large for this site"}');
  AssertTrue(FCloud.SaveFitView(VIEW_TEXT));
  CheckEnd('Refused', haRefused);
  AssertTrue(FEnded.Message, Pos('Too large for this site', FEnded.Message) > 0);
  FServer.Force(0, '');
  AssertTrue(FCloud.SaveFitView(VIEW_TEXT));
  CheckEnd('Saved', haDone);
  AssertEquals(VIEW_TEXT, FServer.TextOf(VIEW_PATH));
end;

procedure TTestDrapeCloud.TestFitViewNotToOtherUser;
begin
  PutDrape;
  FServer.Write(VIEW_PATH, OLD_VIEW);
  Open(DRAPE_PATH);
  FServer.User := 'ben';
  FServer.Key := OTHER_KEY;
  AssertTrue(SaveHostKey(FServer.Address, OTHER_KEY, FMessage));
  AssertTrue(FCloud.SaveFitView(VIEW_TEXT));
  CheckEnd('Refused', haRefused);
  AssertTrue('says whose it is', Pos('ada', FEnded.Message) > 0);
  AssertEquals('nothing asked', '', Asked);
  AssertEquals(OLD_VIEW, FServer.TextOf(VIEW_PATH));
end;

procedure TTestDrapeCloud.TestFitViewNeedsCloudDrape;
begin
  OpenHere;
  AssertFalse(FCloud.SaveFitView(VIEW_TEXT));
end;

procedure TTestDrapeCloud.TestOpenAt;
begin
  PutDrape;
  AssertTrue(FCloud.OpenAt(CloudHome(FServer.Address, 'ada', DRAPE_PATH)));
  CheckEnd('Opened', haDone);
  AssertEquals(DRAPE_PATH, FCloud.OpenPath);
  AssertEquals('whose it is', 'ada', FCloud.OpenHome.User);
  FServer.Remove(DRAPE_PATH);
  AssertTrue(FCloud.OpenAt(CloudHome(FServer.Address, 'ada', DRAPE_PATH)));
  CheckEnd('Gone', haMissing);
end;

procedure TTestDrapeCloud.TestOpenAtOfOtherUser;
begin
  PutDrape;
  AssertTrue(FCloud.OpenAt(CloudHome(FServer.Address, 'ben', DRAPE_PATH)));
  CheckEnd('Refused', haRefused);
  AssertTrue('says whose it is', Pos('ben', FEnded.Message) > 0);
  AssertFalse('not ada''s in its place', FCloud.IsOpen);
  // Nor taken for one that is gone, which would leave the list
  AssertTrue(FCloud.OpenAt(CloudHome(FServer.Address, 'ben', 'mine/other.sdrape')));
  CheckEnd('Also refused', haRefused);
end;

initialization
  RegisterTest(TTestDrapeCloud);
end.
