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
// Tests of the work that is not saved in the measurements, publish and drape
// apps, offered again after a crash. What does not depend on the kind of
// document is in Sloper.Tests.WorkKeeper, with patterns.
unit Sloper.Tests.OtherWork;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, testregistry, Sloper.Core.Backups, Sloper.Document.MeasurementDocument, Sloper.Document.DrapeDocument, Sloper.Output.LayoutDocument,
  Sloper.UI.DocumentCloud, Sloper.UI.MeasurementCloud, Sloper.UI.LayoutCloud, Sloper.UI.DrapeCloud, Sloper.Tests.UnsavedWork;

type
  TTestMeasurementWork = class(TUnsavedWorkTestCase)
  private
    FDocument: TMeasurementDocument;
    FCloud: TMeasurementCloud;
    procedure SetWaist(Value: integer);
    procedure CheckWaist(const Msg: string; Expected: integer);
    // A file of waist 700 on this computer, open
    procedure OpenHere;
    // The same in the cloud
    procedure OpenThere;
    // The file watch takes a change in when it reads the same twice
    function Watch: TMeasurementFileCheck;
  protected
    function App: TBackupApp; override;
    function CreateDocument: TDocumentCloud; override;
    procedure FreeDocument; override;
  published
    procedure TestOpenedAgain;
    procedure TestNeverSaved;
    procedure TestImportTakesItsPlace;
    procedure TestNotDuringAChange;
    procedure TestChangeThereMerged;
    procedure TestChangeThereConflicts;
    procedure TestFileGone;
    procedure TestSavedJustBeforeCrash;
    procedure TestUnreadableChangesNothing;
    procedure TestCloudOffline;
    procedure TestCloudChangedElsewhere;
    procedure TestCloudCopyChangedNotTakenIn;
    procedure TestCloudCrashDuringSave;
    procedure TestCloudCrashDuringFirstSave;
    procedure TestCloudSaveFails;
  end;

  TTestLayoutWork = class(TUnsavedWorkTestCase)
  private
    FDocument: TLayoutDocument;
    FCloud: TLayoutCloud;
    procedure WriteFiles;
    procedure OpenHere;
    procedure PutThere;
    procedure CheckOpened(const Msg: string; Notes: integer);
  protected
    function App: TBackupApp; override;
    function CreateDocument: TDocumentCloud; override;
    procedure FreeDocument; override;
  published
    procedure TestOpenedAgain;
    procedure TestFileChangedSince;
    procedure TestNeverSaved;
    procedure TestNeverSavedWithAFileThere;
    procedure TestAnotherPatternTakesItsPlace;
    procedure TestNotDuringAChange;
    procedure TestUnreadableChangesNothing;
    procedure TestCloudOffline;
    procedure TestCloudNewForPattern;
    procedure TestCloudCrashDuringFirstSave;
    procedure TestCloudFirstSaveFails;
    procedure TestCloudPatternInLayoutHere;
  end;

  TTestDrapeWork = class(TUnsavedWorkTestCase)
  private
    FDocument: TDrapeDocument;
    FCloud: TDrapeCloud;
    procedure ChangeGap;
    procedure CheckOpened(const Msg: string);
  protected
    function App: TBackupApp; override;
    function CreateDocument: TDocumentCloud; override;
    procedure FreeDocument; override;
  published
    procedure TestOpenedAgain;
    procedure TestFileChangedSince;
    procedure TestUnreadableChangesNothing;
    procedure TestCloudOffline;
    procedure TestCloudNewForPattern;
  end;

implementation

uses
  Sloper.Core.JSON, Sloper.Core.Measurements, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.DrapeFile, Sloper.Editor.KeepTogether,
  Sloper.Net.Host, Sloper.Net.CloudFiles, Sloper.Output.Layout, Sloper.UI.WorkKeeper;

const
  SET_NAME = 'ada.slm';
  SET_PATH = 'mine/ada.slm';
  PATTERN_NAME = 'front.sloper';
  PATTERN_PATH = 'mine/front.sloper';
  LAYOUT_NAME = 'front.slayout';
  LAYOUT_PATH = 'mine/front.slayout';
  DRAPE_NAME = 'front.sdrape';
  DRAPE_PATH = 'mine/front.sdrape';
  BODY_NAME = 'body.slm';
  BODY_PATH = 'mine/body.slm';
  NEW_GAP = 12;

function PatternText: string;
var
  Pattern: TPattern;
begin
  Pattern := TPattern.Create;
  try
    Pattern.AddVariable('width', '10');
    Pattern.MeasurementFile := SET_NAME;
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
    Layout.AddSource(PATTERN_NAME, '', '');
    Result := Layout.SaveToText;
  finally
    FreeAndNil(Layout);
  end;
end;

function DrapeText: string;
var
  Drape: TDrape;
begin
  Drape := TDrape.Create;
  try
    Drape.AddSource(PATTERN_NAME, '', '');
    Drape.Body.MeasurementFile := BODY_NAME;
    Result := Drape.SaveToText;
  finally
    FreeAndNil(Drape);
  end;
end;

function AgreeToAll(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;
begin
  Result := True;
end;

{ TTestMeasurementWork }

function TTestMeasurementWork.App: TBackupApp;
begin
  Result := baMeasurements;
end;

function TTestMeasurementWork.CreateDocument: TDocumentCloud;
begin
  FDocument := TMeasurementDocument.Create;
  FCloud := TMeasurementCloud.Create(FDocument);
  FDocument.OnChange := @DocumentChanged;
  Result := FCloud;
end;

procedure TTestMeasurementWork.FreeDocument;
begin
  FreeAndNil(FDocument);
end;

procedure TTestMeasurementWork.SetWaist(Value: integer);
begin
  FDocument.SetValue(0, 0, Value);
end;

procedure TTestMeasurementWork.CheckWaist(const Msg: string; Expected: integer);
begin
  AssertEquals(Msg, Expected, Round(FDocument.Measurements.Find('waist').Value));
end;

procedure TTestMeasurementWork.OpenHere;
begin
  WriteHere(SET_NAME, SetText(700));
  AssertTrue(FMessage, FDocument.Open(PathOf(SET_NAME), FMessage));
end;

procedure TTestMeasurementWork.OpenThere;
begin
  FServer.Write(SET_PATH, SetText(700));
  Open(SET_PATH);
end;

function TTestMeasurementWork.Watch: TMeasurementFileCheck;
begin
  FDocument.CheckFile;
  Result := FDocument.CheckFile;
end;

procedure TTestMeasurementWork.TestOpenedAgain;
begin
  OpenHere;
  SetWaist(710);
  PassTime;
  Crash;
  AssertEquals('Nothing to tell', '', OfferedNote);
  AssertEquals(PathOf(SET_NAME), FoundWorkPlace(Offered('Offered', 1)[0]));
  OpenOffered;
  CheckWaist('The change', 710);
  AssertEquals('Where it was', PathOf(SET_NAME), FDocument.FileName);
  AssertEquals('Only a save writes it', SetText(700), ReadFile(PathOf(SET_NAME)));
  AssertTrue('As it was', Watch = fcSame);
  // What it is based on is known still
  Crash;
  AssertEquals('', OfferedNote);
  OpenOffered;
  AssertTrue(FMessage, FDocument.Save(FDocument.FileName, FMessage));
  AssertEquals(SetText(710), ReadFile(PathOf(SET_NAME)));
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestMeasurementWork.TestNeverSaved;
begin
  AssertTrue(FMessage, FDocument.AddKnown('hip', '', FMessage));
  FDocument.SetName('Ada');
  PassTime;
  Crash;
  AssertEquals('Known by its name', 'Ada', FoundWorkName(Offered('Offered', 1)[0]));
  OpenOffered;
  AssertEquals('No file yet', '', FDocument.FileName);
  AssertTrue('The change', Assigned(FDocument.Measurements.Find('hip')));
end;

// An import starts as not saved, so there is never a moment with nothing to keep
procedure TTestMeasurementWork.TestImportTakesItsPlace;
var
  Imported: TMeasurementSet;
begin
  OpenHere;
  SetWaist(710);
  PassTime;
  Imported := TMeasurementSet.Create;
  try
    FDocument.TakeImported(Imported);
  finally
    FreeAndNil(Imported);
  end;
  AssertEquals('The user let it go', '', KeptText);
  PassTime;
  AssertTrue('The import is kept', KeptText <> '');
end;

procedure TTestMeasurementWork.TestNotDuringAChange;
begin
  OpenHere;
  FDocument.BeginChange('Half');
  FDocument.Measurements[0].Description := 'half';
  PassTime;
  PassTime;
  AssertEquals('It waits', '', KeptText);
  FDocument.EndChange;
  FKeeper.Tick;
  AssertTrue('Then it is made', KeptText <> '');
end;

procedure TTestMeasurementWork.TestChangeThereMerged;
var
  Theirs: TMeasurementSet;
begin
  OpenHere;
  SetWaist(710);
  PassTime;
  Crash;
  Theirs := TMeasurementSet.Create;
  try
    Theirs.Add('waist', 700, '');
    Theirs.Add('hip', 900, '');
    WriteHere(SET_NAME, Theirs.SaveToText);
  finally
    FreeAndNil(Theirs);
  end;
  AssertEquals(rsWorkFileMerges, OfferedNote);
  OpenOffered;
  AssertTrue('As ever', Watch = fcMerged);
  CheckWaist('Mine', 710);
  AssertTrue('Theirs', Assigned(FDocument.Measurements.Find('hip')));
  AssertTrue(FMessage, FDocument.Save(FDocument.FileName, FMessage));
end;

procedure TTestMeasurementWork.TestChangeThereConflicts;
begin
  OpenHere;
  SetWaist(710);
  PassTime;
  Crash;
  WriteHere(SET_NAME, SetText(800));
  OpenOffered;
  AssertFalse('Never over it', FDocument.Save(FDocument.FileName, FMessage));
  AssertTrue('Asked about', Watch = fcConflict);
  FDocument.ResolveConflicts([]);
  CheckWaist('Mine', 710);
end;

procedure TTestMeasurementWork.TestFileGone;
begin
  OpenHere;
  SetWaist(710);
  PassTime;
  Crash;
  AssertTrue(DeleteFile(PathOf(SET_NAME)));
  AssertEquals(rsWorkFileGone, OfferedNote);
  OpenOffered;
  AssertTrue(FMessage, FDocument.Save(FDocument.FileName, FMessage));
  AssertEquals(SetText(710), ReadFile(PathOf(SET_NAME)));
end;

// The file has it all, though the backup was not deleted any more
procedure TTestMeasurementWork.TestSavedJustBeforeCrash;
begin
  OpenHere;
  SetWaist(710);
  PassTime;
  Crash;
  WriteHere(SET_NAME, SetText(710));
  OpenOffered;
  AssertTrue(Watch = fcMerged);
  AssertFalse('Nothing to save', FDocument.Modified);
  AssertEquals('So it goes', '', KeptText);
end;

procedure TTestMeasurementWork.TestUnreadableChangesNothing;
begin
  OpenHere;
  AssertFalse(FDocument.OpenUnsaved(PathOf('other.slm'), 'not a file', '', FMessage));
  AssertTrue('Says why', FMessage <> '');
  AssertEquals(PathOf(SET_NAME), FDocument.FileName);
  CheckWaist('As it was', 700);
  AssertFalse(FDocument.Modified);
end;

procedure TTestMeasurementWork.TestCloudOffline;
var
  Address: string;
begin
  OpenThere;
  SetWaist(710);
  PassTime;
  Crash;
  Address := FCloud.Address;
  FCloud.Address := '';
  OpenOffered;
  CheckWaist('The change', 710);
  AssertEquals(SET_PATH, FCloud.OpenPath);
  AssertTrue('Its storage has a name', FCloud.StorageName <> '');
  AssertTrue('The copy is as it was', Watch = fcSame);
  FCloud.Address := Address;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved there', haDone);
  AssertEquals(SetText(710), FServer.TextOf(SET_PATH));
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestMeasurementWork.TestCloudChangedElsewhere;
var
  Theirs: TMeasurementSet;
begin
  OpenThere;
  SetWaist(710);
  PassTime;
  Crash;
  Theirs := TMeasurementSet.Create;
  try
    Theirs.Add('waist', 700, '');
    Theirs.Add('hip', 900, '');
    FServer.Write(SET_PATH, Theirs.SaveToText);
  finally
    FreeAndNil(Theirs);
  end;
  OpenOffered;
  AssertTrue(FCloud.Save);
  CheckEnd('Never over it', haChanged);
  AssertTrue(FCloud.Merge);
  CheckEnd('Merged', haDone);
  AssertEquals('From what it was based on', 0, Length(FDocument.Conflicts));
  CheckWaist('Mine', 710);
  AssertTrue('Theirs', Assigned(FDocument.Measurements.Find('hip')));
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
end;

// The design app changed the file, and the watch had not taken that in: the
// backup must not say the work is based on it
procedure TTestMeasurementWork.TestCloudCopyChangedNotTakenIn;
var
  Files: TCloudFiles;
  LocalFile: string;
begin
  OpenThere;
  SetWaist(710);
  Files := TCloudFiles.Create;
  try
    AssertTrue(FMessage, Files.Write(FCloud.OpenHome, SetText(800), 'newer', LocalFile, FMessage));
  finally
    FreeAndNil(Files);
  end;
  FServer.Write(SET_PATH, SetText(800));
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals('What it was based on', SetText(700), FDocument.BaseText);
  AssertTrue(FCloud.Save);
  CheckEnd('Not over it', haChanged);
  AssertEquals(SetText(800), FServer.TextOf(SET_PATH));
end;

procedure TTestMeasurementWork.TestCloudCrashDuringSave;
begin
  OpenThere;
  SetWaist(710);
  AssertTrue(FCloud.Save);
  AssertTrue('Kept before it is sent', KeptText <> '');
  Crash;
  FServer.Write(SET_PATH, SetText(710));
  OpenOffered;
  SetWaist(720);
  AssertTrue(FCloud.Save);
  CheckEnd('Its own save, not another''s', haDone);
  AssertEquals(SetText(720), FServer.TextOf(SET_PATH));
end;

// It never arrived, and another file came there
procedure TTestMeasurementWork.TestCloudCrashDuringFirstSave;
begin
  SignIn;
  OpenHere;
  SetWaist(710);
  AssertTrue(FCloud.SaveAs(SET_PATH, ''));
  Crash;
  FServer.Write(SET_PATH, SetText(800));
  OpenOffered;
  AssertEquals(SET_PATH, FCloud.OpenPath);
  AssertTrue(FCloud.Save);
  Wait;
  AssertEquals('Not over it', SetText(800), FServer.TextOf(SET_PATH));
  AssertTrue(FCloud.CanMerge and FCloud.Merge);
  CheckEnd('Taken in', haDone);
  AssertEquals('Each difference is asked about', 'waist', string.Join(' ', FDocument.Conflicts));
end;

procedure TTestMeasurementWork.TestCloudSaveFails;
begin
  OpenThere;
  SetWaist(710);
  FServer.Write(SET_PATH, SetText(800));
  AssertTrue(FCloud.Save);
  CheckEnd('Not saved', haChanged);
  Crash;
  OpenOffered;
  CheckWaist('Nothing lost', 710);
end;

{ TTestLayoutWork }

function TTestLayoutWork.App: TBackupApp;
begin
  Result := baPublish;
end;

function TTestLayoutWork.CreateDocument: TDocumentCloud;
begin
  FDocument := TLayoutDocument.Create;
  FCloud := TLayoutCloud.Create(FDocument);
  FCloud.OnAsk := @AgreeToAll;
  FDocument.OnChange := @DocumentChanged;
  Result := FCloud;
end;

procedure TTestLayoutWork.FreeDocument;
begin
  FreeAndNil(FDocument);
end;

procedure TTestLayoutWork.WriteFiles;
begin
  WriteHere(SET_NAME, SetText(700));
  WriteHere(PATTERN_NAME, PatternText);
end;

procedure TTestLayoutWork.OpenHere;
begin
  WriteFiles;
  WriteHere(LAYOUT_NAME, LayoutText);
  AssertTrue(FMessage, FDocument.Open(PathOf(LAYOUT_NAME), FMessage));
end;

procedure TTestLayoutWork.PutThere;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText);
  FServer.Write(LAYOUT_PATH, LayoutText);
end;

procedure TTestLayoutWork.CheckOpened(const Msg: string; Notes: integer);
begin
  AssertEquals(Msg + ': its notes', Notes, Length(FDocument.Layout.Notes));
  AssertEquals(Msg + ': its pattern', 1, FDocument.Layout.Sources.Count);
  AssertEquals(Msg + ': found', '', FDocument.Layout.Sources[0].LoadError);
  AssertTrue(Msg + ': with its set', Assigned(FDocument.Layout.Sources[0].Measurements.Find('waist')));
end;

procedure TTestLayoutWork.TestOpenedAgain;
begin
  OpenHere;
  FDocument.AddNote;
  PassTime;
  Crash;
  AssertEquals('', OfferedNote);
  OpenOffered;
  CheckOpened('Opened', 1);
  AssertEquals(PathOf(LAYOUT_NAME), FDocument.Layout.FileName);
  AssertFalse('As it was', FDocument.ReplacesOther);
  FDocument.AddNote;
  PassTime;
  Crash;
  AssertEquals('What it is based on is known still', '', OfferedNote);
  OpenOffered;
  CheckOpened('Again', 2);
  AssertEquals('Only a save writes it', LayoutText, ReadFile(PathOf(LAYOUT_NAME)));
  AssertTrue(FMessage, FDocument.Save(FDocument.Layout.FileName, FMessage));
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestLayoutWork.TestFileChangedSince;
begin
  OpenHere;
  FDocument.AddNote;
  PassTime;
  Crash;
  WriteHere(LAYOUT_NAME, 'Another');
  AssertEquals(rsWorkFileChanged, OfferedNote);
  OpenOffered;
  AssertTrue('Asked about first', FDocument.ReplacesOther);
  AssertTrue(FMessage, FDocument.Save(FDocument.Layout.FileName, FMessage));
  AssertFalse('Only once', FDocument.ReplacesOther);
end;

procedure TTestLayoutWork.TestNeverSaved;
begin
  WriteFiles;
  FDocument.NewForPattern(PathOf(PATTERN_NAME));
  FDocument.AddNote;
  PassTime;
  Crash;
  AssertEquals(rsWorkNeverSaved, FoundWorkPlace(Offered('Offered', 1)[0]));
  AssertEquals('Not a file that is gone', '', OfferedNote);
  OpenOffered;
  CheckOpened('Opened', 1);
  AssertEquals('Where it is to go', PathOf(LAYOUT_NAME), FDocument.Layout.FileName);
  AssertFalse(FDocument.ReplacesOther);
end;

procedure TTestLayoutWork.TestNeverSavedWithAFileThere;
begin
  WriteFiles;
  FDocument.NewForPattern(PathOf(PATTERN_NAME));
  PassTime;
  Crash;
  WriteHere(LAYOUT_NAME, LayoutText);
  AssertEquals(Format(rsWorkFileThere, [PathOf(LAYOUT_NAME)]), OfferedNote);
  OpenOffered;
  AssertTrue('Asked about first', FDocument.ReplacesOther);
end;

// A new layout starts as not saved, so there is never a moment with nothing to keep
procedure TTestLayoutWork.TestAnotherPatternTakesItsPlace;
begin
  OpenHere;
  FDocument.AddNote;
  PassTime;
  AssertTrue('Kept', KeptText <> '');
  WriteHere('back.sloper', PatternText);
  FDocument.NewForPattern(PathOf('back.sloper'));
  AssertEquals('The user let it go', '', KeptText);
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals('The new one', PathOf('back.slayout'), FDocument.Layout.FileName);
end;

procedure TTestLayoutWork.TestNotDuringAChange;
begin
  OpenHere;
  FDocument.BeginChange('Drag');
  FDocument.Layout.Name := 'Half';
  FDocument.LiveUpdate;
  PassTime;
  AssertEquals('It waits', '', KeptText);
  FDocument.EndChange;
  FKeeper.Tick;
  AssertTrue('Then at the next tick', KeptText <> '');
end;

procedure TTestLayoutWork.TestUnreadableChangesNothing;
begin
  OpenHere;
  FDocument.AddNote;
  AssertFalse(FDocument.OpenUnsaved(PathOf('other.slayout'), 'not a file', False, FMessage));
  CheckOpened('A backup', 1);
  WriteHere('bad.slayout', 'not a file');
  AssertFalse(FDocument.Open(PathOf('bad.slayout'), FMessage));
  AssertTrue('Says why', FMessage <> '');
  CheckOpened('A file', 1);
  AssertEquals(PathOf(LAYOUT_NAME), FDocument.Layout.FileName);
  AssertTrue('Undo is kept', FDocument.CanUndo);
end;

procedure TTestLayoutWork.TestCloudOffline;
var
  Address: string;
begin
  PutThere;
  Open(LAYOUT_PATH);
  FDocument.AddNote;
  PassTime;
  Crash;
  Address := FCloud.Address;
  FCloud.Address := '';
  OpenOffered;
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  CheckOpened('With its files', 1);
  FCloud.Address := Address;
  AssertFalse('Each is in place', FCloud.SaveAsks);
  AssertTrue(FCloud.Save);
  CheckEnd('Saved there', haDone);
  AssertEquals(FDocument.Layout.SaveToText, FServer.TextOf(LAYOUT_PATH));
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestLayoutWork.TestCloudNewForPattern;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText);
  Open(PATTERN_PATH);
  FDocument.AddNote;
  PassTime;
  Crash;
  AssertEquals(rsWorkNeverSaved, FoundWorkPlace(Offered('Offered', 1)[0]));
  AssertEquals(LAYOUT_NAME, FoundWorkName(Offered('Offered', 1)[0]));
  OpenOffered;
  CheckOpened('With its files', 1);
  AssertFalse('No file of its own yet', FCloud.IsOpen);
  AssertEquals('Offered beside the pattern still', LAYOUT_PATH, FCloud.NewPath);
  AssertTrue(FCloud.SaveNew);
  CheckEnd('Saved', haDone);
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  AssertEquals('Then it goes', '', KeptText);
end;

// Its files are there already, and the layout names them there
procedure TTestLayoutWork.TestCloudCrashDuringFirstSave;
begin
  SignIn;
  OpenHere;
  FDocument.AddNote;
  AssertTrue(FCloud.SaveAs(LAYOUT_PATH, ''));
  while KeptText = '' do
    CheckSynchronize(1);
  AssertTrue('On its way', FCloud.Work = cwSave);
  Crash;
  OpenOffered;
  AssertEquals(LAYOUT_PATH, FCloud.OpenPath);
  CheckOpened('With its files', 1);
  AssertTrue('Those there', InCloudFolder(FDocument.Layout.Sources[0].PatternPath));
  FDocument.AddNote;
  AssertTrue(FCloud.Save);
  CheckEnd('Its own save, not another''s', haDone);
  AssertEquals(FDocument.Layout.SaveToText, FServer.TextOf(LAYOUT_PATH));
end;

// It is still a file of this computer
procedure TTestLayoutWork.TestCloudFirstSaveFails;
begin
  SignIn;
  OpenHere;
  FDocument.AddNote;
  FServer.Write(LAYOUT_PATH, 'Another');
  SaveAs('Another is there', LAYOUT_PATH, haExists);
  Crash;
  OpenOffered;
  AssertFalse(FCloud.IsOpen);
  AssertEquals(PathOf(LAYOUT_NAME), FDocument.Layout.FileName);
  CheckOpened('With its files here', 1);
end;

procedure TTestLayoutWork.TestCloudPatternInLayoutHere;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText);
  OpenHere;
  AssertTrue(FCloud.Fetch(PATTERN_PATH));
  CheckEnd('Fetched', haDone);
  FDocument.AddPattern(FDocument.Layout.StoredPath(FCloud.Fetched));
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals('A file here', PathOf(LAYOUT_NAME), FDocument.Layout.FileName);
  AssertEquals('Both', 2, FDocument.Layout.Sources.Count);
  AssertEquals('The cloud''s is here again', '', FDocument.Layout.Sources[1].LoadError);
end;

{ TTestDrapeWork }

function TTestDrapeWork.App: TBackupApp;
begin
  Result := baDrape;
end;

function TTestDrapeWork.CreateDocument: TDocumentCloud;
begin
  FDocument := TDrapeDocument.Create;
  FCloud := TDrapeCloud.Create(FDocument);
  FCloud.OnAsk := @AgreeToAll;
  FDocument.OnChange := @DocumentChanged;
  Result := FCloud;
end;

procedure TTestDrapeWork.FreeDocument;
begin
  FreeAndNil(FDocument);
end;

procedure TTestDrapeWork.ChangeGap;
begin
  FDocument.BeginChange('Gap');
  FDocument.Drape.Gap := NEW_GAP;
  FDocument.EndChange;
end;

procedure TTestDrapeWork.CheckOpened(const Msg: string);
begin
  AssertEquals(Msg + ': its gap', NEW_GAP, Round(FDocument.Drape.Gap));
  AssertEquals(Msg + ': its pattern', '', FDocument.Drape.Sources[0].LoadError);
  AssertTrue(Msg + ': its body''s set', FileExists(FDocument.Drape.BodySetPath));
end;

procedure TTestDrapeWork.TestOpenedAgain;
begin
  WriteHere(SET_NAME, SetText(700));
  WriteHere(BODY_NAME, SetText(800));
  WriteHere(PATTERN_NAME, PatternText);
  WriteHere(DRAPE_NAME, DrapeText);
  AssertTrue(FMessage, FDocument.Open(PathOf(DRAPE_NAME), FMessage));
  ChangeGap;
  PassTime;
  Crash;
  AssertEquals('', OfferedNote);
  OpenOffered;
  CheckOpened('Opened');
  AssertFalse(FDocument.ReplacesOther);
  AssertTrue(FMessage, FDocument.Save(PathOf(DRAPE_NAME), FMessage));
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestDrapeWork.TestFileChangedSince;
begin
  WriteHere(DRAPE_NAME, DrapeText);
  AssertTrue(FMessage, FDocument.Open(PathOf(DRAPE_NAME), FMessage));
  ChangeGap;
  PassTime;
  Crash;
  WriteHere(DRAPE_NAME, 'Another');
  OpenOffered;
  AssertTrue('Asked about first', FDocument.ReplacesOther);
  FDocument.NewEmpty;
  AssertFalse('Of that one alone', FDocument.ReplacesOther);
end;

procedure TTestDrapeWork.TestUnreadableChangesNothing;
begin
  WriteHere(DRAPE_NAME, DrapeText);
  AssertTrue(FMessage, FDocument.Open(PathOf(DRAPE_NAME), FMessage));
  ChangeGap;
  WriteHere('bad.sdrape', 'not a file');
  AssertFalse(FDocument.Open(PathOf('bad.sdrape'), FMessage));
  AssertFalse(FDocument.OpenUnsaved('', 'not a file', False, FMessage));
  AssertEquals('As it was', NEW_GAP, Round(FDocument.Drape.Gap));
  AssertEquals(PathOf(DRAPE_NAME), FDocument.Drape.FileName);
end;

procedure TTestDrapeWork.TestCloudOffline;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(BODY_PATH, SetText(800));
  FServer.Write(PATTERN_PATH, PatternText);
  FServer.Write(DRAPE_PATH, DrapeText);
  Open(DRAPE_PATH);
  ChangeGap;
  PassTime;
  Crash;
  FCloud.Address := '';
  OpenOffered;
  AssertEquals(DRAPE_PATH, FCloud.OpenPath);
  CheckOpened('With its files');
end;

procedure TTestDrapeWork.TestCloudNewForPattern;
begin
  FServer.Write(SET_PATH, SetText(700));
  FServer.Write(PATTERN_PATH, PatternText);
  Open(PATTERN_PATH);
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals(DRAPE_PATH, FCloud.NewPath);
  AssertEquals('', FDocument.Drape.Sources[0].LoadError);
end;

initialization
  RegisterTest(TTestMeasurementWork);
  RegisterTest(TTestLayoutWork);
  RegisterTest(TTestDrapeWork);
end.
