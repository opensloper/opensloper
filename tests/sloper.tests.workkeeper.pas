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
// Tests of keeping a window's work that is not saved, and of opening it again
// after a crash: when a backup is made and goes, and that the work comes back
// as it was, from this computer and from cloud storage. A crash is a window
// let go of without the user having closed it.
unit Sloper.Tests.WorkKeeper;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Core.Backups, Sloper.Core.Settings, Sloper.Document.PatternDocument,
  Sloper.Net.Host, Sloper.UI.DocumentCloud, Sloper.UI.PatternCloud, Sloper.UI.WorkKeeper, Sloper.Tests.DocumentCloud;

type
  TTestWorkKeeper = class(TDocumentCloudTestCase)
  private
    FDocument: TPatternDocument;
    FCloud: TPatternCloud;
    FKeeper: TWorkKeeper;
    FMoment: QWord;
    FSaid: string;
    FVariables: integer;
    FRefuseWork: boolean;
    FAgree: boolean;
    function Moment: QWord;
    function Unsaved: boolean;
    function GetWork(out Work: TUnsavedWork): boolean;
    function OpenWork(const Work: TUnsavedWork; out ErrorMessage: string): boolean;
    procedure Say(const Text: string);
    procedure Changed(Document: TPatternDocument; Changes: TDocumentChanges);
    function Ask(Question: TCloudQuestion; const FileName: string): boolean;
    procedure StartWindow;
    procedure EndWindow;
    // The window goes, and another starts
    procedure Crash;
    procedure AddChange;
    procedure PassTime;
    function PathOf(const Name: string): string;
    function WritePattern(const Name: string): string;
    // What a crash left, which must be Count
    function Offered(const Msg: string; Count: integer): TFoundWorkArray;
    // The one work kept, though its window is open
    function KeptText: string;
    procedure OpenOffered;
    procedure CheckVariables(const Msg: string; Count: integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryFiveMinutes;
    procedure TestNothingChanged;
    procedure TestNotDuringAChange;
    procedure TestGoesWhenSaved;
    procedure TestGoesWhenUndone;
    procedure TestGoesWhenReplaced;
    procedure TestGoesWhenNotWanted;
    procedure TestLeavesTheFile;
    procedure TestOpenedAgain;
    procedure TestNeverSaved;
    procedure TestSetHere;
    procedure TestSetInMemory;
    procedure TestFileChangedSince;
    procedure TestCrashTwice;
    procedure TestCannotBeOpened;
    procedure TestTurnedOff;
    procedure TestOtherFolder;
    procedure TestFailsOnce;
    procedure TestCloudOffline;
    procedure TestCloudChangedElsewhere;
    procedure TestCloudCrashDuringSave;
    procedure TestCloudSaveFails;
    procedure TestCloudFirstSaveFails;
    procedure TestCloudGoesOnceSaved;
    procedure TestCloudCopiesOfAnotherWindow;
    procedure TestNewWithCloudSet;
    procedure TestNotes;
  end;

implementation

uses
  Sloper.Core.JSON, Sloper.Core.Pattern, Sloper.Net.CloudFiles, Sloper.Net.CloudSession, Sloper.Net.KeyStore, Sloper.Tests.StandInHost;

const
  PATTERN_PATH = 'mine/shirt.sloper';
  SET_PATH = 'mine/ada.slm';
  SET_NAME = 'ada.slm';

var
  // What the user has chosen, as the keeper reads it with a plain function
  Chosen: TPreferences;

function ReadChosen: TPreferences;
begin
  Result := Chosen;
end;

procedure TTestWorkKeeper.SetUp;
begin
  inherited SetUp;
  UseBackupFolders(PathOf('standard'), PathOf('locks'));
  Chosen := DefaultPreferences;
  FMoment := 1000;
  FSaid := '';
  FVariables := 0;
  FRefuseWork := False;
  FAgree := False;
  StartWindow;
end;

procedure TTestWorkKeeper.TearDown;
begin
  EndWindow;
  UseBackupFolders('', '');
  Chosen := Default(TPreferences);
  inherited TearDown;
end;

procedure TTestWorkKeeper.StartWindow;
begin
  FDocument := TPatternDocument.Create;
  FCloud := TPatternCloud.Create(FDocument);
  Connect(FCloud);
  FCloud.OnAsk := @Ask;
  FCloud.OnWait := @Wait;
  FKeeper := TWorkKeeper.Create(baDesign, @ReadChosen);
  FKeeper.Clock := @Moment;
  FKeeper.OnUnsaved := @Unsaved;
  FKeeper.OnGetWork := @GetWork;
  FKeeper.OnOpenWork := @OpenWork;
  FKeeper.OnSay := @Say;
  FCloud.OnKeepWork := @FKeeper.KeepNow;
  FDocument.AddListener(@Changed);
end;

procedure TTestWorkKeeper.EndWindow;
begin
  FreeAndNil(FCloud);
  FreeAndNil(FKeeper);
  FreeAndNil(FDocument);
end;

procedure TTestWorkKeeper.Crash;
begin
  EndWindow;
  StartWindow;
end;

procedure TTestWorkKeeper.Changed(Document: TPatternDocument; Changes: TDocumentChanges);
begin
  FKeeper.DocumentChanged;
end;

function TTestWorkKeeper.Moment: QWord;
begin
  Result := FMoment;
end;

function TTestWorkKeeper.Unsaved: boolean;
begin
  Result := FDocument.Modified;
end;

function TTestWorkKeeper.GetWork(out Work: TUnsavedWork): boolean;
begin
  Result := FCloud.GetWork(Work);
  Work.Name := 'Work';
end;

function TTestWorkKeeper.OpenWork(const Work: TUnsavedWork; out ErrorMessage: string): boolean;
begin
  if FRefuseWork then
  begin
    ErrorMessage := 'Refused';
    Exit(False);
  end;
  Result := FCloud.OpenWork(Work, ErrorMessage);
end;

procedure TTestWorkKeeper.Say(const Text: string);
begin
  FSaid := FSaid + Text;
end;

function TTestWorkKeeper.Ask(Question: TCloudQuestion; const FileName: string): boolean;
begin
  Result := FAgree;
end;

procedure TTestWorkKeeper.AddChange;
begin
  FDocument.BeginChange('Variable');
  Inc(FVariables);
  FDocument.Pattern.AddVariable(Format('length%d', [FVariables]), '10');
  FDocument.EndChange;
end;

procedure TTestWorkKeeper.PassTime;
begin
  Inc(FMoment, KEEP_INTERVAL_MS);
  FKeeper.Tick;
end;

function TTestWorkKeeper.PathOf(const Name: string): string;
begin
  Result := ConcatPaths([FFolder, Name]);
end;

function TTestWorkKeeper.WritePattern(const Name: string): string;
begin
  Result := PathOf(Name);
  AssertTrue(FMessage, FDocument.SaveToFile(Result, FMessage));
end;

function TTestWorkKeeper.Offered(const Msg: string; Count: integer): TFoundWorkArray;
begin
  Result := FindUnsavedWork(baDesign, Chosen.BackupFolder);
  AssertEquals(Msg, Count, Length(Result));
end;

function TTestWorkKeeper.KeptText: string;
var
  Found: TSearchRec;
  Folder: string;
begin
  Result := '';
  Folder := ConcatPaths([BackupFolderIn(Chosen.BackupFolder), 'unsaved']);
  if FindFirst(ConcatPaths([Folder, '*.json']), faAnyFile, Found) = 0 then
  begin
    AssertTrue(FMessage, ReadTextFile(ConcatPaths([Folder, Found.Name]), Result, FMessage));
    AssertTrue('Only one', FindNext(Found) <> 0);
  end;
  FindClose(Found);
end;

procedure TTestWorkKeeper.OpenOffered;
begin
  AssertTrue(FMessage, FKeeper.Open(Offered('Offered', 1)[0], FMessage));
  AssertTrue('Not saved', FDocument.Modified);
end;

procedure TTestWorkKeeper.CheckVariables(const Msg: string; Count: integer);
begin
  AssertEquals(Msg, Count, FDocument.Pattern.VariableCount);
end;

procedure TTestWorkKeeper.TestEveryFiveMinutes;
var
  First: string;
begin
  AddChange;
  FKeeper.Tick;
  AssertEquals('Not at once', '', KeptText);
  Inc(FMoment, KEEP_INTERVAL_MS - 1);
  FKeeper.Tick;
  AssertEquals('Not before', '', KeptText);
  Inc(FMoment);
  FKeeper.Tick;
  First := KeptText;
  AssertTrue('Then', First <> '');
  AddChange;
  FKeeper.Tick;
  AssertEquals('Not at the next change', First, KeptText);
  PassTime;
  AssertTrue('Five minutes on', KeptText <> First);
  Crash;
  OpenOffered;
  CheckVariables('Both', 2);
end;

procedure TTestWorkKeeper.TestNothingChanged;
var
  First: string;
begin
  PassTime;
  PassTime;
  AssertEquals('Nothing to keep', '', KeptText);
  AddChange;
  PassTime;
  First := KeptText;
  // Its time would differ if it were written again
  Sleep(5);
  PassTime;
  AssertEquals('Kept already', First, KeptText);
end;

procedure TTestWorkKeeper.TestNotDuringAChange;
begin
  AddChange;
  FDocument.BeginChange('Drag');
  FDocument.Pattern.AddVariable('half', '1');
  PassTime;
  AssertEquals('It waits', '', KeptText);
  FDocument.CancelChange;
  FKeeper.Tick;
  AssertTrue('Then at the next tick', KeptText <> '');
end;

procedure TTestWorkKeeper.TestGoesWhenSaved;
begin
  AddChange;
  PassTime;
  AssertTrue('Kept', KeptText <> '');
  WritePattern('shirt.sloper');
  AssertEquals('Gone', '', KeptText);
  Crash;
  Offered('Nothing', 0);
end;

procedure TTestWorkKeeper.TestGoesWhenUndone;
begin
  AddChange;
  PassTime;
  FDocument.Undo;
  AssertEquals('As saved again', '', KeptText);
end;

procedure TTestWorkKeeper.TestGoesWhenReplaced;
begin
  AddChange;
  PassTime;
  FDocument.NewPattern;
  AssertEquals('The user chose not to save', '', KeptText);
end;

procedure TTestWorkKeeper.TestGoesWhenNotWanted;
begin
  AddChange;
  PassTime;
  FKeeper.Settled;
  AssertEquals('Closed without saving', '', KeptText);
  FKeeper.Tick;
  PassTime;
  AssertTrue('The window stayed after all', KeptText <> '');
end;

procedure TTestWorkKeeper.TestLeavesTheFile;
var
  FileName, Before: string;
begin
  FileName := WritePattern('shirt.sloper');
  Before := ReadFile(FileName);
  AddChange;
  PassTime;
  Crash;
  OpenOffered;
  AddChange;
  PassTime;
  AssertEquals('Only a save writes it', Before, ReadFile(FileName));
end;

procedure TTestWorkKeeper.TestOpenedAgain;
var
  FileName: string;
begin
  FileName := WritePattern('shirt.sloper');
  AddChange;
  PassTime;
  Offered('Not while the window has it', 0);
  Crash;
  OpenOffered;
  CheckVariables('The change', 1);
  AssertEquals('Where it was', FileName, FDocument.FileName);
  AssertFalse('Its file is as it was', FDocument.ReplacesOther);
  AssertTrue('Kept until it is saved', KeptText <> '');
  Offered('This window has it now', 0);
  WritePattern('shirt.sloper');
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestWorkKeeper.TestNeverSaved;
begin
  AddChange;
  PassTime;
  Crash;
  OpenOffered;
  CheckVariables('The change', 1);
  AssertEquals('No file yet', '', FDocument.FileName);
end;

// The set is a file, which is still there
procedure TTestWorkKeeper.TestSetHere;
var
  SetFile: string;
begin
  SetFile := PathOf(SET_NAME);
  AssertTrue(FMessage, WriteTextFileAtomic(SetFile, SetText(700), FMessage));
  AssertTrue(FMessage, FDocument.UseMeasurements(SetFile, FMessage));
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals('For one never saved', SetFile, FDocument.MeasurementPath);
  AssertTrue('Loaded', Assigned(FDocument.Measurements));
  WritePattern('shirt.sloper');
  AddChange;
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals('For one with a file', SetFile, FDocument.MeasurementPath);
  AssertTrue('Loaded', Assigned(FDocument.Measurements));
  AssertFalse('From there', FDocument.MeasurementsInMemory);
end;

// As an example's
procedure TTestWorkKeeper.TestSetInMemory;
begin
  AssertTrue(FDocument.UseMeasurementsText(SetText(700), SET_NAME, FMessage));
  AddChange;
  PassTime;
  Crash;
  OpenOffered;
  AssertTrue('In memory', FDocument.MeasurementsInMemory);
  AssertEquals('Its text', SetText(700), FDocument.MeasurementText);
  AssertEquals('Its name', SET_NAME, FDocument.MeasurementPath);
  WritePattern('shirt.sloper');
  AssertEquals('Saved beside the pattern', SetText(700), ReadFile(PathOf(SET_NAME)));
end;

procedure TTestWorkKeeper.TestFileChangedSince;
var
  FileName: string;
begin
  FileName := WritePattern('shirt.sloper');
  AddChange;
  PassTime;
  Crash;
  AssertTrue(FMessage, WriteTextFileAtomic(FileName, 'Another', FMessage));
  AssertEquals(rsWorkFileChanged, FoundWorkNote(Offered('Offered', 1)[0]));
  OpenOffered;
  AssertTrue('Asked about first', FDocument.ReplacesOther);
  WritePattern('shirt.sloper');
  AssertFalse('Only once', FDocument.ReplacesOther);
end;

// What the work was based on is known still, though its file was never read
procedure TTestWorkKeeper.TestCrashTwice;
var
  FileName: string;
begin
  FileName := WritePattern('shirt.sloper');
  AddChange;
  PassTime;
  Crash;
  OpenOffered;
  AddChange;
  PassTime;
  Crash;
  AssertEquals('As it was', '', FoundWorkNote(Offered('Offered', 1)[0]));
  OpenOffered;
  CheckVariables('Both changes', 2);
  AssertFalse(FDocument.ReplacesOther);
  AssertEquals(FileName, FDocument.FileName);
end;

// It is all there is of the work, so it stays
procedure TTestWorkKeeper.TestCannotBeOpened;
begin
  AddChange;
  PassTime;
  Crash;
  FRefuseWork := True;
  AssertFalse(FKeeper.Open(Offered('Offered', 1)[0], FMessage));
  AssertEquals('Refused', FMessage);
  FKeeper.Tick;
  PassTime;
  FRefuseWork := False;
  OpenOffered;
  CheckVariables('Later', 1);
end;

procedure TTestWorkKeeper.TestTurnedOff;
begin
  AddChange;
  PassTime;
  Crash;
  AddChange;
  PassTime;
  Chosen.Backups := False;
  FKeeper.PreferencesChanged;
  PassTime;
  FKeeper.KeepNow;
  Crash;
  Offered('That of the crash alone', 1);
  OpenOffered;
  PassTime;
  Crash;
  Offered('Kept until it is saved', 1);
end;

procedure TTestWorkKeeper.TestOtherFolder;
begin
  AddChange;
  PassTime;
  AssertTrue(CreateDir(PathOf('other')));
  Chosen.BackupFolder := PathOf('other');
  FKeeper.PreferencesChanged;
  AssertTrue('There now', KeptText <> '');
  Chosen.BackupFolder := '';
  AssertEquals('No longer here', '', KeptText);
end;

procedure TTestWorkKeeper.TestFailsOnce;
begin
  // A file where the folder should be
  AssertTrue(FMessage, WriteTextFileAtomic(PathOf('standard'), 'x', FMessage));
  AddChange;
  PassTime;
  AssertTrue('Said', FSaid <> '');
  FSaid := '';
  PassTime;
  AssertEquals('Once', '', FSaid);
  AssertTrue(DeleteFile(PathOf('standard')));
  PassTime;
  AssertTrue('Tried again', KeptText <> '');
end;

procedure TTestWorkKeeper.TestCloudOffline;
var
  Address: string;
begin
  FServer.Write(SET_PATH, SetText(700));
  AssertTrue(FDocument.UseMeasurementsText(SetText(700), SET_NAME, FMessage));
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(SET_NAME));
  Open(PATTERN_PATH);
  AddChange;
  PassTime;
  Crash;
  Address := FCloud.Address;
  FCloud.Address := '';
  OpenOffered;
  CheckVariables('The change', 1);
  AssertTrue('In the cloud', FCloud.IsOpen);
  AssertEquals(PATTERN_PATH, FCloud.OpenPath);
  AssertTrue('With its set', FCloud.SetInCloud and Assigned(FDocument.Measurements));
  FCloud.Address := Address;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved there', haDone);
  AssertEquals(FDocument.TextWithMeasurements(SET_NAME), FServer.TextOf(PATTERN_PATH));
  AssertEquals('Then it goes', '', KeptText);
end;

procedure TTestWorkKeeper.TestCloudChangedElsewhere;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  PassTime;
  Crash;
  FServer.Write(PATTERN_PATH, 'Another');
  OpenOffered;
  AssertTrue(FCloud.Save);
  CheckEnd('Never over it', haChanged);
  AssertEquals('Another', FServer.TextOf(PATTERN_PATH));
  AssertTrue('Kept', KeptText <> '');
end;

// The file arrived there, and the app crashed before it knew
procedure TTestWorkKeeper.TestCloudCrashDuringSave;
var
  Sent: string;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  Sent := FDocument.SnapshotText;
  AssertTrue(FCloud.Save);
  AssertTrue('Kept before it is sent', KeptText <> '');
  Crash;
  FServer.Write(PATTERN_PATH, Sent);
  OpenOffered;
  AddChange;
  AssertTrue(FCloud.Save);
  CheckEnd('Its own save, not another''s', haDone);
  AssertEquals(FDocument.SnapshotText, FServer.TextOf(PATTERN_PATH));
end;

procedure TTestWorkKeeper.TestCloudSaveFails;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  FServer.Write(PATTERN_PATH, 'Another');
  AssertTrue(FCloud.Save);
  CheckEnd('Not saved', haChanged);
  Crash;
  OpenOffered;
  CheckVariables('Nothing lost', 1);
end;

// It is still a file of this computer
procedure TTestWorkKeeper.TestCloudFirstSaveFails;
var
  FileName: string;
begin
  FileName := WritePattern('shirt.sloper');
  AddChange;
  FServer.Write(PATTERN_PATH, 'Another');
  SignIn;
  SaveAs('Another is there', PATTERN_PATH, haExists);
  Crash;
  OpenOffered;
  AssertFalse(FCloud.IsOpen);
  AssertEquals(FileName, FDocument.FileName);
  CheckVariables('The change', 1);
end;

procedure TTestWorkKeeper.TestCloudGoesOnceSaved;
begin
  SignIn;
  AddChange;
  AssertTrue(FCloud.SaveAs(PATTERN_PATH, ''));
  AssertTrue('Kept', KeptText <> '');
  CheckEnd('Saved', haDone);
  AssertEquals('Gone', '', KeptText);
end;

// It may be newer than the one the backup has
procedure TTestWorkKeeper.TestCloudCopiesOfAnotherWindow;
var
  Other: TCloudFiles;
  Home: TCloudHome;
  Copied, Newer: string;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  Home := FCloud.OpenHome;
  AddChange;
  Newer := FDocument.SnapshotText;
  PassTime;
  Other := TCloudFiles.Create;
  try
    AssertTrue(FMessage, Other.Write(Home, Newer, '9', Copied, FMessage));
    Crash;
    OpenOffered;
    AssertEquals('Left as it is', Newer, ReadFile(Copied));
    AssertEquals('With its version', '9', CloudVersion(Copied, Newer));
  finally
    FreeAndNil(Other);
  end;
  AssertTrue('Held by this window too', FileExists(Copied));
end;

procedure TTestWorkKeeper.TestNewWithCloudSet;
begin
  FServer.Write(SET_PATH, SetText(700));
  AssertTrue(FCloud.Fetch(SET_PATH));
  CheckEnd('Fetched', haDone);
  AssertTrue(FMessage, FDocument.UseMeasurements(FCloud.Fetched, FMessage));
  PassTime;
  Crash;
  OpenOffered;
  AssertEquals('Never saved', '', FDocument.FileName);
  AssertTrue('Its set', FCloud.SetInCloud and Assigned(FDocument.Measurements));
end;

procedure TTestWorkKeeper.TestNotes;
var
  Found: TFoundWork;
begin
  Found := Default(TFoundWork);
  Found.Work.Name := 'shirt.sloper';
  AssertEquals(rsWorkNeverSaved, FoundWorkPlace(Found));
  AssertEquals('', FoundWorkNote(Found));
  Found.Work.FileName := PathOf('gone.sloper');
  AssertEquals(PathOf('gone.sloper'), FoundWorkPlace(Found));
  AssertEquals(rsWorkFileGone, FoundWorkNote(Found));
  Found.Work.FileName := '';
  Found.Work.Cloud.Host := 'https://host.example';
  Found.Work.Cloud.Path := PATTERN_PATH;
  AssertEquals('mine/shirt.sloper in cloud storage (https://host.example)', FoundWorkPlace(Found));
  Found.Problem := 'Broken';
  Found.Paths := ['x.json'];
  AssertEquals(rsWorkUnreadable, FoundWorkName(Found));
  AssertEquals(rsWorkDiscardUnreadable, FoundWorkDiscard(Found));
  AssertEquals('x.json', FoundWorkPlace(Found));
  AssertEquals('This backup cannot be opened: Broken', FoundWorkNote(Found));
end;

initialization
  RegisterTest(TTestWorkKeeper);
end.
