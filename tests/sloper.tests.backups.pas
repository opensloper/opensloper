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

// Backups of work not saved and earlier versions of files. Every folder is a
// temporary one of the test's own.
unit Sloper.Tests.Backups;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Core.Backups, Sloper.Document.PatternDocument, Sloper.UI.EarlierVersions;

type
  TBackupTestCase = class(TTestCase)
  protected
    FFolder, FChosen, FMessage: string;
    procedure SetUp; override;
    procedure TearDown; override;
    function PathOf(const Name: string): string;
    procedure WriteFile(const Path, Text: string);
    function ReadFile(const Path: string): string;
    // Another path to Folder: a link, on Windows a junction
    procedure MakeLink(const Link, Folder: string);
  end;

  TTestUnsavedWork = class(TBackupTestCase)
  private
    FBackup: TWorkBackup;
    function Work(const Name, Text: string; Minute: integer = 0): TUnsavedWork;
    procedure Write(const Name, Text: string; const Chosen: string = '');
    // As a crash leaves it: the lock let go, the backup there
    procedure Crash;
    function Found: TFoundWorkArray;
    function UnsavedFile(const Root: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOfferedAsItWas;
    procedure TestCloudWorkAsItWas;
    procedure TestOpenWorkNotOffered;
    procedure TestOtherAppsNotOffered;
    procedure TestOtherComputersNotOffered;
    procedure TestNewestFirst;
    procedure TestReplacedInPlace;
    procedure TestDeleted;
    procedure TestTakenOver;
    procedure TestTakenOnlyOnce;
    procedure TestDiscarded;
    procedure TestOpenWorkNotDiscarded;
    procedure TestUnreadable;
    procedure TestNewerVersionRefused;
    procedure TestHalfWrittenGoes;
    procedure TestOtherKindOfFileAskedAbout;
    procedure TestOddNamesPassedOver;
    procedure TestChosenFolder;
    procedure TestChosenFolderAway;
    procedure TestChosenFolderBack;
    procedure TestSameFolderByALink;
    procedure TestFailedWriteKeepsTheLast;
    procedure TestNothingLeftWhenNotWritten;
    procedure TestPrivate;
    procedure TestAfterKill;
  end;

  TTestEarlierVersions = class(TBackupTestCase)
  private
    FFile: string;
    function At(Second: integer): TDateTime;
    // As a save does
    procedure Save(const Text: string; Second: integer; Count: integer = 5);
    function Texts: string;
  protected
    procedure SetUp; override;
  published
    procedure TestKeepsWhatIsReplaced;
    procedure TestNamedByTime;
    procedure TestOldestGoesFirst;
    procedure TestSameTextNotKept;
    procedure TestSaveTriedAgain;
    procedure TestTwoInOneSecond;
    procedure TestClockSetBack;
    procedure TestClockStaysBack;
    {$IFDEF WINDOWS}
    procedure TestOtherCapitals;
    {$ENDIF}
    procedure TestNone;
    procedure TestUsersFilesStay;
    procedure TestHalfWrittenVersionGoes;
    procedure TestSameNameInTwoFolders;
    procedure TestLongName;
    procedure TestChosenFolderAway;
    procedure TestOwnFileUntouched;
  end;

  // Saving the apps' own documents, with the preferences in Preferences
  TTestVersionsOnSave = class(TBackupTestCase)
  private
    FVersions: TEarlierVersions;
    FSaid: TStringArray;
    procedure Say(const Text: string);
    // As the app does between events
    procedure ShowSaid;
    procedure AssertKept(Count: integer; const Path: string);
    procedure MakeSet(const Path: string);
    procedure Edit(Pattern: TPatternDocument; Value: double);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEachKindOfDocument;
    procedure TestSaveAsOverAnother;
    procedure TestTurnedOff;
    procedure TestNumberChanged;
    procedure TestFolderChanged;
    procedure TestMeasurementsTab;
    procedure TestAssistantSetsMeasurements;
    procedure TestAssistantAfterAnotherApp;
    procedure TestCloudCopyNotKept;
    procedure TestSaidOnce;
    procedure TestNothingKeptWithoutWindow;
    procedure TestCloudFolderRefused;
  end;

  TTestMoveBackups = class(TBackupTestCase)
  published
    procedure TestMoved;
    procedure TestOpenWorkStays;
    procedure TestNothingReplaced;
    procedure TestSameFolder;
    procedure TestSameFolderByALink;
    procedure TestIsSameFile;
    procedure TestLinkNotFollowed;
    {$IFDEF UNIX}
    procedure TestFileLinkNotFollowed;
    {$ENDIF}
    procedure TestFolderAway;
    procedure TestOldFolderAway;
    procedure TestCheckFolder;
  end;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ELSE} process, {$ENDIF} DateUtils, Sloper.Core.JSON, Sloper.Core.PrivateFiles, Sloper.Core.Measurements, Sloper.Core.Settings, Sloper.Document.DrapeDocument,
  Sloper.Document.MeasurementDocument, Sloper.Editor.PanelEdits, Sloper.Net.CloudFiles, Sloper.Output.LayoutDocument;

const
  ID_OF_OTHER = '0123456789abcdef0123456789abcdef';
  // The parts of a second are kept to a millisecond
  TIME_TOLERANCE = 1 / (24 * 60 * 60);

  { TBackupTestCase }

const
  // After the name of a private file while it is written
  HALF_WRITTEN = {$IFDEF UNIX} '.new' {$ELSE} '.tmp' {$ENDIF};

procedure TBackupTestCase.SetUp;
begin
  inherited SetUp;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-backup-test-' + IntToStr(GetProcessID)]);
  FChosen := PathOf('chosen');
  ForceDirectories(FChosen);
  UseBackupFolders(PathOf('standard'), PathOf('locks'));
end;

procedure TBackupTestCase.MakeLink(const Link, Folder: string);
{$IFDEF UNIX}
begin
  AssertEquals(0, fpSymlink(pansichar(Folder), pansichar(Link)));
end;
{$ELSE}
var
  Output: string;
begin
  AssertTrue(Output, RunCommand('cmd', ['/c', 'mklink', '/J', Link, Folder], Output));
end;
{$ENDIF}

procedure TBackupTestCase.TearDown;
begin
  UseBackupFolders('', '');
  DeleteTree(FFolder);
  inherited TearDown;
end;

function TBackupTestCase.PathOf(const Name: string): string;
begin
  Result := ConcatPaths([FFolder, Name]);
end;

procedure TBackupTestCase.WriteFile(const Path, Text: string);
var
  Err: string;
begin
  ForceDirectories(ExtractFileDir(Path));
  AssertTrue(Path, WriteTextFile(Path, Text, Err));
end;

function TBackupTestCase.ReadFile(const Path: string): string;
var
  Err: string;
begin
  AssertTrue(Path, ReadTextFile(Path, Result, Err));
end;

{ TTestUnsavedWork }

procedure TTestUnsavedWork.SetUp;
begin
  inherited SetUp;
  FBackup := TWorkBackup.Create(baDesign);
end;

procedure TTestUnsavedWork.TearDown;
begin
  FreeAndNil(FBackup);
  inherited TearDown;
end;

function TTestUnsavedWork.Work(const Name, Text: string; Minute: integer): TUnsavedWork;
begin
  Result := Default(TUnsavedWork);
  Result.Name := Name;
  Result.Text := Text;
  Result.Written := EncodeDateTime(2026, 12, 26, 14, Minute, 5, 0);
end;

procedure TTestUnsavedWork.Write(const Name, Text, Chosen: string);
begin
  AssertTrue(FMessage, FBackup.Write(Chosen, Work(Name, Text), FMessage));
end;

procedure TTestUnsavedWork.Crash;
begin
  FreeAndNil(FBackup);
  FBackup := TWorkBackup.Create(baDesign);
end;

function TTestUnsavedWork.Found: TFoundWorkArray;
begin
  Result := FindUnsavedWork(baDesign, FChosen);
end;

// The one backup in Root; '' when there is none
function TTestUnsavedWork.UnsavedFile(const Root: string): string;
var
  Listed: TSearchRec;
begin
  Result := '';
  if FindFirst(ConcatPaths([Root, 'unsaved', '*.json']), faAnyFile, Listed) = 0 then
    Result := ConcatPaths([Root, 'unsaved', Listed.Name]);
  FindClose(Listed);
end;

procedure TTestUnsavedWork.TestOfferedAsItWas;
const
  Text = '{"name": "Blüse 👗", "note": "a\tb"}' + #10 + #9 + '"é\"' + #13#10;
var
  Given, Taken: TUnsavedWork;
  List: TFoundWorkArray;
begin
  Given := Work('bodice.sloper', Text);
  Given.FileName := PathOf('bodice.sloper');
  Given.BaseHash := BackupHash('before');
  AssertTrue(FMessage, FBackup.Write('', Given, FMessage));
  Crash;
  List := Found;
  AssertEquals(1, Length(List));
  AssertEquals('', List[0].Problem);
  AssertEquals('bodice.sloper', List[0].Work.Name);
  AssertEquals(Given.Written, List[0].Work.Written, TIME_TOLERANCE);
  AssertTrue(FMessage, FBackup.TakeOver(List[0], Taken, FMessage));
  AssertEquals(Text, Taken.Text);
  AssertEquals(Given.FileName, Taken.FileName);
  AssertEquals(Given.BaseHash, Taken.BaseHash);
  AssertEquals('Not from the cloud', '', Taken.Cloud.Host);
  AssertEquals(0, Length(Taken.Files));
end;

procedure TTestUnsavedWork.TestCloudWorkAsItWas;
var
  Given, Taken: TUnsavedWork;
begin
  Given := Work('shirt.sloper', 'mine');
  Given.Cloud.Host := 'https://example.com';
  Given.Cloud.User := 'ada';
  Given.Cloud.Path := 'shirts/shirt.sloper';
  Given.Cloud.Version := 'v3';
  Given.Cloud.PendingHash := 'abc';
  SetLength(Given.Files, 2);
  Given.Files[0].Path := 'shirts/ada.slm';
  Given.Files[0].Version := 'v1';
  Given.Files[0].Text := 'sizes';
  Given.Files[1].Path := 'example.slm';
  AssertTrue(FMessage, FBackup.Write('', Given, FMessage));
  Crash;
  AssertTrue(FMessage, FBackup.TakeOver(Found[0], Taken, FMessage));
  AssertEquals('https://example.com', Taken.Cloud.Host);
  AssertEquals('ada', Taken.Cloud.User);
  AssertEquals('shirts/shirt.sloper', Taken.Cloud.Path);
  AssertEquals('v3', Taken.Cloud.Version);
  AssertEquals('abc', Taken.Cloud.PendingHash);
  AssertEquals(2, Length(Taken.Files));
  AssertEquals('shirts/ada.slm', Taken.Files[0].Path);
  AssertEquals('v1', Taken.Files[0].Version);
  AssertEquals('sizes', Taken.Files[0].Text);
  AssertEquals('Held in memory', '', Taken.Files[1].Version);
end;

procedure TTestUnsavedWork.TestOpenWorkNotOffered;
begin
  Write('open.sloper', 'open');
  AssertTrue(FBackup.HasBackup);
  AssertEquals(0, Length(Found));
end;

procedure TTestUnsavedWork.TestOtherAppsNotOffered;
begin
  Write('mine.sloper', 'mine');
  Crash;
  AssertEquals(0, Length(FindUnsavedWork(baPublish, '')));
  AssertEquals(1, Length(FindUnsavedWork(baDesign, '')));
end;

// Its lock is on the other computer, where it may be open
procedure TTestUnsavedWork.TestOtherComputersNotOffered;
begin
  Write('theirs.sloper', 'theirs', FChosen);
  Crash;
  DeleteTree(PathOf('locks'));
  AssertEquals(0, Length(Found));
  AssertTrue('Left alone', UnsavedFile(BackupFolderIn(FChosen)) <> '');
  AssertFalse('No lock made for it', DirectoryExists(PathOf('locks')));
end;

procedure TTestUnsavedWork.TestNewestFirst;
const
  MINUTES: array[0..2] of integer = (10, 30, 20);
var
  Minute: integer;
  List: TFoundWorkArray;
begin
  for Minute in MINUTES do
  begin
    AssertTrue(FMessage, FBackup.Write('', Work(IntToStr(Minute), 'text', Minute), FMessage));
    Crash;
  end;
  List := Found;
  AssertEquals(3, Length(List));
  AssertEquals('30', List[0].Work.Name);
  AssertEquals('20', List[1].Work.Name);
  AssertEquals('10', List[2].Work.Name);
end;

procedure TTestUnsavedWork.TestReplacedInPlace;
var
  Taken: TUnsavedWork;
begin
  Write('a.sloper', 'one');
  Write('a.sloper', 'two');
  Crash;
  AssertEquals(1, Length(Found));
  AssertTrue(FMessage, FBackup.TakeOver(Found[0], Taken, FMessage));
  AssertEquals('two', Taken.Text);
end;

procedure TTestUnsavedWork.TestDeleted;
begin
  Write('a.sloper', 'one');
  FBackup.Delete;
  AssertFalse(FBackup.HasBackup);
  AssertEquals('', UnsavedFile(StandardBackupFolder));
  AssertEquals('Not offered', 0, Length(Found));
  FBackup.Delete;
  Write('a.sloper', 'again');
  AssertTrue('Written anew', UnsavedFile(StandardBackupFolder) <> '');
end;

procedure TTestUnsavedWork.TestTakenOver;
var
  Taken: TUnsavedWork;
begin
  Write('a.sloper', 'one');
  Crash;
  AssertTrue(FMessage, FBackup.TakeOver(Found[0], Taken, FMessage));
  AssertTrue('Still there until it is saved', UnsavedFile(StandardBackupFolder) <> '');
  AssertEquals('Open in this window now', 0, Length(Found));
  Crash;
  AssertEquals('Offered after a second crash', 1, Length(Found));
  AssertTrue(FMessage, FBackup.TakeOver(Found[0], Taken, FMessage));
  FBackup.Delete;
  AssertEquals('', UnsavedFile(StandardBackupFolder));
end;

procedure TTestUnsavedWork.TestTakenOnlyOnce;
var
  List: TFoundWorkArray;
  Other: TWorkBackup;
  Taken: TUnsavedWork;
begin
  Write('a.sloper', 'one');
  Crash;
  // Both windows list it before either opens it
  List := Found;
  Other := TWorkBackup.Create(baDesign);
  try
    AssertTrue(FMessage, Other.TakeOver(List[0], Taken, FMessage));
    AssertFalse('Open there', FBackup.TakeOver(List[0], Taken, FMessage));
    AssertEquals(rsBackupTaken, FMessage);
    Other.Delete;
    AssertFalse('Saved there', FBackup.TakeOver(List[0], Taken, FMessage));
    AssertEquals(rsBackupTaken, FMessage);
  finally
    FreeAndNil(Other);
  end;
end;

procedure TTestUnsavedWork.TestDiscarded;
begin
  Write('a.sloper', 'one');
  Crash;
  AssertTrue(FMessage, DiscardUnsavedWork(Found[0], FMessage));
  AssertEquals(0, Length(Found));
  AssertEquals('', UnsavedFile(StandardBackupFolder));
end;

procedure TTestUnsavedWork.TestOpenWorkNotDiscarded;
var
  List: TFoundWorkArray;
  Taken: TUnsavedWork;
begin
  Write('a.sloper', 'one');
  Crash;
  List := Found;
  AssertTrue(FMessage, FBackup.TakeOver(List[0], Taken, FMessage));
  AssertFalse(DiscardUnsavedWork(List[0], FMessage));
  AssertEquals(rsBackupTaken, FMessage);
  AssertTrue(UnsavedFile(StandardBackupFolder) <> '');
end;

procedure TTestUnsavedWork.TestUnreadable;
var
  List: TFoundWorkArray;
  Taken: TUnsavedWork;
begin
  Write('a.sloper', 'one');
  Crash;
  WriteFile(UnsavedFile(StandardBackupFolder), '{"format": "opensloper-back');
  List := Found;
  AssertEquals(1, Length(List));
  AssertTrue('Says why', List[0].Problem <> '');
  AssertTrue('When it was written', List[0].Work.Written > 0);
  AssertFalse(FBackup.TakeOver(List[0], Taken, FMessage));
  AssertEquals('Offered still', 1, Length(Found));
  AssertTrue(FMessage, DiscardUnsavedWork(List[0], FMessage));
  AssertEquals(0, Length(Found));
end;

// By a crash in the middle: it may hold measurements, and nothing reads it
procedure TTestUnsavedWork.TestHalfWrittenGoes;
var
  Left: string;
begin
  Write('a.sloper', 'one');
  Left := UnsavedFile(StandardBackupFolder) + HALF_WRITTEN;
  WriteFile(Left, 'half');
  AssertEquals('Open still', 0, Length(Found));
  AssertTrue('Its window may be writing it', FileExists(Left));
  Crash;
  AssertEquals(1, Length(Found));
  AssertFalse('Gone once its window is', FileExists(Left));
  WriteFile(Left, 'half');
  AssertTrue(FMessage, DiscardUnsavedWork(Found[0], FMessage));
  AssertFalse('With its backup', FileExists(Left));
end;

// In a folder others can write to, a backup may be made to name any file, with
// the right hash
procedure TTestUnsavedWork.TestOtherKindOfFileAskedAbout;
var
  Kept, Taken: TUnsavedWork;
begin
  Kept := Work('letter', 'one');
  Kept.FileName := PathOf('letter.txt');
  WriteFile(Kept.FileName, 'mine');
  Kept.BaseHash := BackupHash('mine');
  AssertTrue(FMessage, FBackup.Write('', Kept, FMessage));
  Crash;
  AssertTrue('Said in the list', WorkFileChanged(Found[0].Work));
  AssertTrue(FMessage, FBackup.TakeOver(Found[0], Taken, FMessage));
  AssertEquals('Nothing is lost', 'one', Taken.Text);
  AssertEquals(Kept.FileName, Taken.FileName);
  AssertTrue('Save asks', WorkFileChanged(Taken));
end;

procedure TTestUnsavedWork.TestNewerVersionRefused;
begin
  Write('a.sloper', 'one');
  Crash;
  WriteFile(UnsavedFile(StandardBackupFolder), '{"format": "opensloper-backup", "version": 2}');
  AssertEquals(Format(rsBackupNewerVersion, [2]), Found[0].Problem);
end;

// Its name becomes a lock's path
procedure TTestUnsavedWork.TestOddNamesPassedOver;
const
  ODD: array[0..3] of string = ('design-1.json', 'notes.txt', 'design-' + ID_OF_OTHER + '.json.new',
    'design-0123456789ABCDEF0123456789abcdef.json');
var
  Name: string;
begin
  for Name in ODD do
    WriteFile(ConcatPaths([StandardBackupFolder, 'unsaved', Name]), '{}');
  WriteFile(PathOf('locks' + PathDelim + '1.lock'), '');
  WriteFile(PathOf('locks' + PathDelim + ID_OF_OTHER + '.lock'), '');
  AssertEquals(0, Length(Found));
end;

procedure TTestUnsavedWork.TestChosenFolder;
begin
  Write('a.sloper', 'one', FChosen);
  AssertTrue('In a folder of its own', UnsavedFile(ConcatPaths([FChosen, 'opensloper-backups'])) <> '');
  AssertEquals('', UnsavedFile(StandardBackupFolder));
  // Changed in Preferences
  Write('a.sloper', 'two');
  AssertEquals('', UnsavedFile(BackupFolderIn(FChosen)));
  AssertTrue(UnsavedFile(StandardBackupFolder) <> '');
end;

procedure TTestUnsavedWork.TestChosenFolderAway;
begin
  DeleteTree(FChosen);
  Write('a.sloper', 'one', FChosen);
  AssertFalse('Not made', DirectoryExists(FChosen));
  Crash;
  AssertEquals(1, Length(Found));
end;

// The stick is put back after a crash: both hold the work, one of them older
procedure TTestUnsavedWork.TestChosenFolderBack;
var
  List: TFoundWorkArray;
  Taken: TUnsavedWork;
begin
  AssertTrue(FMessage, FBackup.Write(FChosen, Work('a.sloper', 'old', 10), FMessage));
  AssertTrue(RenameFile(FChosen, FChosen + '-away'));
  AssertTrue(FMessage, FBackup.Write(FChosen, Work('a.sloper', 'new', 20), FMessage));
  Crash;
  AssertTrue(RenameFile(FChosen + '-away', FChosen));
  List := Found;
  AssertEquals('Offered once', 1, Length(List));
  AssertTrue(FMessage, FBackup.TakeOver(List[0], Taken, FMessage));
  AssertEquals('new', Taken.Text);
  FBackup.Delete;
  AssertEquals('Both go', '', UnsavedFile(BackupFolderIn(FChosen)) + UnsavedFile(StandardBackupFolder));
end;

// Another path to the folder it is in already
procedure TTestUnsavedWork.TestSameFolderByALink;
var
  Link: string;
begin
  Link := PathOf('link');
  MakeLink(Link, FChosen);
  Write('a.sloper', 'one', FChosen);
  Write('a.sloper', 'two', Link);
  AssertTrue('Still there', UnsavedFile(BackupFolderIn(FChosen)) <> '');
  FBackup.Delete;
  AssertEquals('Then it goes', '', UnsavedFile(BackupFolderIn(FChosen)));
end;


procedure TTestUnsavedWork.TestFailedWriteKeepsTheLast;
var
  Taken: TUnsavedWork;
  Path: string;
begin
  Write('a.sloper', 'one');
  // A folder has the new file's name, so it cannot be written
  Path := UnsavedFile(StandardBackupFolder);
  ForceDirectories(ConcatPaths([Path + '.new', 'in the way']));
  ForceDirectories(ConcatPaths([Path + '.tmp', 'in the way']));
  AssertFalse(FBackup.Write('', Work('a.sloper', 'two'), FMessage));
  AssertTrue('Says why', FMessage <> '');
  Crash;
  AssertTrue(FMessage, FBackup.TakeOver(Found[0], Taken, FMessage));
  AssertEquals('one', Taken.Text);
end;

procedure TTestUnsavedWork.TestNothingLeftWhenNotWritten;
var
  Listed: TSearchRec;
begin
  // A file has the folder's name
  WriteFile(StandardBackupFolder, '');
  AssertFalse(FBackup.Write('', Work('a.sloper', 'one'), FMessage));
  Crash;
  AssertTrue('No lock', FindFirst(ConcatPaths([PathOf('locks'), '*.lock']), faAnyFile, Listed) <> 0);
  FindClose(Listed);
end;

procedure TTestUnsavedWork.TestPrivate;
{$IFDEF UNIX}
var
  Info: stat;
begin
  Write('a.sloper', 'one');
  AssertEquals(0, fpStat(UnsavedFile(StandardBackupFolder), Info));
  AssertEquals(&600, Info.st_mode and &777);
  AssertEquals(0, fpStat(StandardBackupFolder, Info));
  AssertEquals(&700, Info.st_mode and &777);
end;
{$ELSE}
begin
  Ignore('The user''s own folders are private on Windows');
end;
{$ENDIF}

// A program that ends without warning, as in a crash
procedure TTestUnsavedWork.TestAfterKill;
{$IFDEF UNIX}
const
  // For the other program to start and write
  WAIT_MS = 5000;
  STEP_MS = 10;
var
  Child: TPid;
  ExitStatus: cint;
  Waited: integer;
begin
  Child := fpFork;
  AssertTrue('Started', Child >= 0);
  if Child = 0 then
  begin
    if FBackup.Write('', Work('a.sloper', 'one'), FMessage) then
      while True do
        fpPause;
    fpKill(fpGetPid, SIGKILL);
  end;
  try
    Waited := 0;
    while (UnsavedFile(StandardBackupFolder) = '') and (Waited < WAIT_MS) do
    begin
      Sleep(STEP_MS);
      Inc(Waited, STEP_MS);
    end;
    AssertTrue('Written', UnsavedFile(StandardBackupFolder) <> '');
    AssertEquals('Open there', 0, Length(Found));
  finally
    fpKill(Child, SIGKILL);
    ExitStatus := 0;
    fpWaitPid(Child, ExitStatus, 0);
  end;
  AssertEquals('Offered', 1, Length(Found));
end;
{$ELSE}
begin
  Ignore('Uses fork');
end;
{$ENDIF}

{ TTestEarlierVersions }

procedure TTestEarlierVersions.SetUp;
begin
  inherited SetUp;
  FFile := PathOf('bodice.sloper');
end;

function TTestEarlierVersions.At(Second: integer): TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 26, 14, 30, Second, 0);
end;

procedure TTestEarlierVersions.Save(const Text: string; Second, Count: integer);
begin
  AssertTrue(FMessage, KeepVersion('', FFile, Text, Count, At(Second), FMessage));
  WriteFile(FFile, Text);
end;

// Those kept, oldest first
function TTestEarlierVersions.Texts: string;
var
  Name: string;
begin
  Result := '';
  for Name in KeptVersions('', FFile) do
    Result := Result + ReadFile(ConcatPaths([VersionFolder('', FFile), Name])) + ' ';
  Result := TrimRight(Result);
end;

procedure TTestEarlierVersions.TestKeepsWhatIsReplaced;
begin
  Save('one', 1);
  AssertEquals('Nothing replaced', '', Texts);
  AssertFalse('Nothing made', DirectoryExists(StandardBackupFolder));
  Save('two', 2);
  Save('three', 3);
  AssertEquals('one two', Texts);
end;

procedure TTestEarlierVersions.TestNamedByTime;
begin
  Save('one', 1);
  Save('two', 2);
  AssertEquals('bodice 2026-12-26 14-30-02.sloper', KeptVersions('', FFile)[0]);
end;

procedure TTestEarlierVersions.TestOldestGoesFirst;
var
  Index: integer;
begin
  for Index := 1 to 8 do
    Save(IntToStr(Index), Index, 3);
  AssertEquals('5 6 7', Texts);
  Save('9', 9, 1);
  AssertEquals('A lower number', '8', Texts);
end;

procedure TTestEarlierVersions.TestSameTextNotKept;
begin
  Save('one', 1);
  Save('one', 2);
  AssertEquals('', Texts);
end;

procedure TTestEarlierVersions.TestSaveTriedAgain;
var
  Index: integer;
begin
  Save('one', 1);
  Save('two', 2);
  for Index := 3 to 9 do
    AssertTrue(FMessage, KeepVersion('', FFile, 'three', 5, At(Index), FMessage));
  AssertEquals('one two', Texts);
end;

procedure TTestEarlierVersions.TestTwoInOneSecond;
begin
  Save('one', 1);
  Save('two', 1);
  Save('three', 1);
  AssertEquals('one two', Texts);
end;

procedure TTestEarlierVersions.TestClockSetBack;
begin
  Save('one', 1);
  Save('two', 50);
  Save('three', 51, 2);
  Save('four', 5, 2);
  AssertTrue('The one just replaced is there', Pos('three', Texts) > 0);
  AssertEquals(2, Length(KeptVersions('', FFile)));
end;

// As in the hour after summer time ends: each save is still newer than the last
procedure TTestEarlierVersions.TestClockStaysBack;
begin
  Save('one', 10, 3);
  Save('two', 20, 3);
  Save('three', 30, 3);
  Save('four', 40, 3);
  AssertEquals('one two three', Texts);
  Save('five', 5, 3);
  AssertEquals('two three four', Texts);
  Save('six', 6, 3);
  AssertEquals('three four five', Texts);
  AssertTrue(FMessage, KeepVersion('', FFile, 'seven', 3, At(7), FMessage));
  AssertTrue(FMessage, KeepVersion('', FFile, 'seven', 3, At(8), FMessage));
  AssertEquals('Tried again', 'four five six', Texts);
end;

{$IFDEF WINDOWS}
// One file there, so its versions are counted together
procedure TTestEarlierVersions.TestOtherCapitals;
begin
  Save('one', 1);
  Save('two', 2);
  Save('three', 3);
  FFile := PathOf('BODICE.Sloper');
  Save('four', 4, 2);
  AssertEquals('two three', Texts);
  Save('five', 5, 0);
  AssertEquals('', Texts);
end;

{$ENDIF}

procedure TTestEarlierVersions.TestNone;
begin
  Save('one', 1);
  Save('two', 2);
  Save('three', 3, 0);
  AssertEquals('', Texts);
  AssertFalse(DirectoryExists(VersionFolder('', FFile)));
end;

procedure TTestEarlierVersions.TestUsersFilesStay;
var
  Folder: string;
begin
  Save('one', 1);
  Save('two', 2);
  Folder := VersionFolder('', FFile);
  AssertTrue(RenameFile(ConcatPaths([Folder, KeptVersions('', FFile)[0]]), ConcatPaths([Folder, 'bodice good.sloper'])));
  Save('three', 3, 1);
  Save('four', 4, 1);
  AssertEquals('three', Texts);
  Save('five', 5, 0);
  AssertEquals('one', ReadFile(ConcatPaths([Folder, 'bodice good.sloper'])));
end;

procedure TTestEarlierVersions.TestHalfWrittenVersionGoes;
var
  Left: string;
begin
  Save('one', 1);
  Save('two', 2);
  Left := ConcatPaths([VersionFolder('', FFile), KeptVersions('', FFile)[0] + HALF_WRITTEN]);
  WriteFile(Left, 'half');
  Save('three', 3);
  AssertFalse(FileExists(Left));
  AssertEquals('one two', Texts);
end;

procedure TTestEarlierVersions.TestSameNameInTwoFolders;
var
  Other: string;
begin
  Other := PathOf('other' + PathDelim + 'bodice.sloper');
  WriteFile(Other, 'other');
  AssertTrue(FMessage, KeepVersion('', Other, 'new', 5, At(1), FMessage));
  Save('one', 1);
  Save('two', 2);
  AssertEquals('one', Texts);
  AssertEquals(1, Length(KeptVersions('', Other)));
end;

procedure TTestEarlierVersions.TestLongName;
const
  // Two bytes
  LETTER: string = 'é';
  CUT_AT = {$IFDEF WINDOWS} 60 {$ELSE} 180 {$ENDIF};
var
  Name: string;
  Index: integer;
begin
  Name := '';
  for Index := 1 to 120 do
    Name := Name + LETTER;
  FFile := PathOf(Name + '.sloper');
  Save('one', 1);
  Save('two', 2);
  AssertEquals('one', Texts);
  // Never inside a letter
  AssertEquals(LETTER + ' 2026', Copy(KeptVersions('', FFile)[0], CUT_AT - Length(LETTER) + 1, 7));
end;

procedure TTestEarlierVersions.TestChosenFolderAway;
begin
  WriteFile(FFile, 'one');
  DeleteTree(FChosen);
  AssertFalse(KeepVersion(FChosen, FFile, 'two', 5, At(1), FMessage));
  AssertEquals(Format(rsBackupFolderAway, [FChosen]), FMessage);
  AssertFalse('Not made', DirectoryExists(FChosen));
end;

procedure TTestEarlierVersions.TestOwnFileUntouched;
begin
  WriteFile(FFile, 'one');
  AssertTrue(FMessage, KeepVersion('', FFile, 'two', 5, At(1), FMessage));
  AssertEquals('one', ReadFile(FFile));
end;

type
  // Does nothing: the program has had a second thread, as the apps have
  TIdleThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TIdleThread.Execute;
begin
end;

{ TTestVersionsOnSave }

var
  Preferences: TPreferences;

function TestPreferences: TPreferences;
begin
  Result := Preferences;
end;

procedure TTestVersionsOnSave.SetUp;
var
  Idle: TIdleThread;
begin
  inherited SetUp;
  Idle := TIdleThread.Create(False);
  Idle.WaitFor;
  FreeAndNil(Idle);
  Preferences := DefaultPreferences;
  UseCloudFolder(PathOf('cloud'));
  FVersions := TEarlierVersions.Create(@Say, @TestPreferences);
end;

procedure TTestVersionsOnSave.TearDown;
begin
  FreeAndNil(FVersions);
  UseCloudFolder('');
  inherited TearDown;
end;

procedure TTestVersionsOnSave.Say(const Text: string);
begin
  Insert(Text, FSaid, Length(FSaid));
end;

procedure TTestVersionsOnSave.ShowSaid;
begin
  CheckSynchronize;
end;

procedure TTestVersionsOnSave.AssertKept(Count: integer; const Path: string);
begin
  AssertEquals(Path, Count, Length(KeptVersions(Preferences.BackupFolder, Path)));
end;

// A set with a waist
procedure TTestVersionsOnSave.MakeSet(const Path: string);
var
  Changes: TMeasurementChangeArray;
  Edits: TMeasurementEditArray;
begin
  AssertTrue(FMessage, CreateMeasurementFile(Path, FMessage));
  SetLength(Edits, 1);
  Edits[0] := Default(TMeasurementEdit);
  Edits[0].Key := 'waist';
  Edits[0].Value := 700;
  AssertTrue(FMessage, ChangeMeasurementsInFile(Path, Edits, Changes, FMessage));
end;

procedure TTestVersionsOnSave.Edit(Pattern: TPatternDocument; Value: double);
var
  Change: TMeasurementChange;
begin
  AssertTrue(FMessage, Pattern.ChangeMeasurement('waist', Value, '', Change, FMessage));
end;

procedure TTestVersionsOnSave.TestEachKindOfDocument;
const
  // Not what any of them writes
  OLD_TEXT = '{"old": true}';
  NAMES: array[0..3] of string = ('a.sloper', 'a.slayout', 'a.sdrape', 'a.slm');
var
  Pattern: TPatternDocument;
  Layout: TLayoutDocument;
  Drape: TDrapeDocument;
  Measurements: TMeasurementDocument;
  Path: string;
begin
  Pattern := nil;
  Layout := nil;
  Drape := nil;
  Measurements := nil;
  for Path in NAMES do
    WriteFile(PathOf(Path), OLD_TEXT);
  try
    Pattern := TPatternDocument.Create;
    Layout := TLayoutDocument.Create;
    Drape := TDrapeDocument.Create;
    Measurements := TMeasurementDocument.Create;
    AssertTrue(FMessage, Pattern.SaveToFile(PathOf('a.sloper'), FMessage));
    AssertTrue(FMessage, Layout.Save(PathOf('a.slayout'), FMessage));
    AssertTrue(FMessage, Drape.Save(PathOf('a.sdrape'), FMessage));
    AssertTrue(FMessage, Measurements.Save(PathOf('a.slm'), FMessage));
  finally
    FreeAndNil(Pattern);
    FreeAndNil(Layout);
    FreeAndNil(Drape);
    FreeAndNil(Measurements);
  end;
  for Path in NAMES do
  begin
    AssertKept(1, PathOf(Path));
    AssertEquals(OLD_TEXT, ReadFile(ConcatPaths([VersionFolder('', PathOf(Path)), KeptVersions('', PathOf(Path))[0]])));
  end;
  ShowSaid;
  AssertEquals('Nothing said', 0, Length(FSaid));
end;

procedure TTestVersionsOnSave.TestSaveAsOverAnother;
var
  Pattern: TPatternDocument;
begin
  WriteFile(PathOf('b.sloper'), 'other');
  Pattern := TPatternDocument.Create;
  try
    AssertTrue(FMessage, Pattern.SaveToFile(PathOf('a.sloper'), FMessage));
    AssertTrue(FMessage, Pattern.SaveToFile(PathOf('b.sloper'), FMessage));
  finally
    FreeAndNil(Pattern);
  end;
  AssertKept(0, PathOf('a.sloper'));
  AssertKept(1, PathOf('b.sloper'));
end;

procedure TTestVersionsOnSave.TestTurnedOff;
begin
  WriteFile(PathOf('a.slm'), 'old');
  Preferences.Backups := False;
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  AssertFalse('Nothing written', DirectoryExists(StandardBackupFolder));
end;

procedure TTestVersionsOnSave.TestNumberChanged;
var
  Index: integer;
begin
  for Index := 1 to 4 do
  begin
    WriteFile(PathOf('a.slm'), IntToStr(Index));
    AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  end;
  AssertKept(4, PathOf('a.slm'));
  Preferences.BackupVersions := 2;
  WriteFile(PathOf('a.slm'), 'five');
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  AssertKept(2, PathOf('a.slm'));
end;

procedure TTestVersionsOnSave.TestFolderChanged;
begin
  WriteFile(PathOf('a.slm'), 'old');
  Preferences.BackupFolder := FChosen;
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  AssertKept(1, PathOf('a.slm'));
  AssertFalse(DirectoryExists(StandardBackupFolder));
end;

// Its Save writes the edits waiting, and is a save as any other
procedure TTestVersionsOnSave.TestMeasurementsTab;
var
  Pattern: TPatternDocument;
  Pending: TPendingMeasurements;
  Changes: TMeasurementChangeArray;
  NewKey, Value: string;
begin
  MakeSet(PathOf('a.slm'));
  Pattern := nil;
  Pending := nil;
  try
    Pattern := TPatternDocument.Create;
    Pending := TPendingMeasurements.Create;
    AssertTrue(FMessage, Pattern.UseMeasurements(PathOf('a.slm'), FMessage));
    AssertKept(1, PathOf('a.slm'));
    for Value in ['710', '720', '730'] do
    begin
      AssertTrue(FMessage, Pending.CommitCell(Pattern.Measurements, 'waist', mcValue, Value, NewKey, FMessage));
      AssertTrue(FMessage, Pending.Save(Pattern, Changes, FMessage));
      Pending.Clear;
    end;
    AssertKept(4, PathOf('a.slm'));
  finally
    FreeAndNil(Pattern);
    FreeAndNil(Pending);
  end;
end;

// An assistant sets one value at a time, and only the first keeps a version
procedure TTestVersionsOnSave.TestAssistantSetsMeasurements;
var
  Pattern: TPatternDocument;
begin
  MakeSet(PathOf('a.slm'));
  Pattern := TPatternDocument.Create;
  try
    AssertTrue(FMessage, Pattern.UseMeasurements(PathOf('a.slm'), FMessage));
    FVersions.DocumentOpened;
    AssertKept(1, PathOf('a.slm'));
    Edit(Pattern, 710);
    AssertKept(2, PathOf('a.slm'));
    Edit(Pattern, 720);
    Edit(Pattern, 730);
    AssertKept(2, PathOf('a.slm'));
    FVersions.DocumentOpened;
    Edit(Pattern, 740);
    AssertKept(3, PathOf('a.slm'));
  finally
    FreeAndNil(Pattern);
  end;
end;

procedure TTestVersionsOnSave.TestAssistantAfterAnotherApp;
var
  Pattern: TPatternDocument;
  Theirs: string;
begin
  MakeSet(PathOf('a.slm'));
  Pattern := TPatternDocument.Create;
  try
    AssertTrue(FMessage, Pattern.UseMeasurements(PathOf('a.slm'), FMessage));
    FVersions.DocumentOpened;
    Edit(Pattern, 710);
    Theirs := StringReplace(ReadFile(PathOf('a.slm')), '710', '999', []);
    WriteFile(PathOf('a.slm'), Theirs);
    Edit(Pattern, 720);
  finally
    FreeAndNil(Pattern);
  end;
  AssertKept(3, PathOf('a.slm'));
  AssertEquals(Theirs, ReadFile(ConcatPaths([VersionFolder('', PathOf('a.slm')), KeptVersions('', PathOf('a.slm'))[2]])));
end;

procedure TTestVersionsOnSave.TestCloudCopyNotKept;
var
  Path: string;
begin
  Path := PathOf(ConcatPaths(['cloud', 'ada', 'a.slm']));
  WriteFile(Path, 'old');
  AssertTrue(FMessage, CreateMeasurementFile(Path, FMessage));
  AssertFalse('Nothing written', DirectoryExists(StandardBackupFolder));
end;

procedure TTestVersionsOnSave.TestSaidOnce;
begin
  DeleteTree(FChosen);
  Preferences.BackupFolder := FChosen;
  WriteFile(PathOf('a.slm'), 'old');
  AssertTrue('Saved all the same', CreateMeasurementFile(PathOf('a.slm'), FMessage));
  AssertEquals('After the save', 0, Length(FSaid));
  WriteFile(PathOf('a.slm'), 'older');
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  ShowSaid;
  AssertEquals(1, Length(FSaid));
  AssertEquals(Format(rsVersionNotKept, [Format(rsBackupFolderAway, [FChosen])]), FSaid[0]);
  // Back, then away again
  ForceDirectories(FChosen);
  WriteFile(PathOf('a.slm'), 'old');
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  DeleteTree(FChosen);
  WriteFile(PathOf('a.slm'), 'old');
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  ShowSaid;
  AssertEquals(2, Length(FSaid));
end;

// As opensloper-cli
procedure TTestVersionsOnSave.TestNothingKeptWithoutWindow;
begin
  FreeAndNil(FVersions);
  WriteFile(PathOf('a.slm'), 'old');
  AssertTrue(FMessage, CreateMeasurementFile(PathOf('a.slm'), FMessage));
  AssertFalse(DirectoryExists(StandardBackupFolder));
end;

procedure TTestVersionsOnSave.TestCloudFolderRefused;
begin
  ForceDirectories(PathOf(ConcatPaths(['cloud', 'ada'])));
  AssertFalse(CheckChosenBackupFolder(PathOf('cloud'), FMessage));
  AssertEquals(rsBackupInCloudFolder, FMessage);
  AssertFalse(CheckChosenBackupFolder(PathOf(ConcatPaths(['cloud', 'ada'])), FMessage));
  AssertTrue(FMessage, CheckChosenBackupFolder(FChosen, FMessage));
  AssertTrue(FMessage, CheckChosenBackupFolder('', FMessage));
end;

{ TTestMoveBackups }

procedure TTestMoveBackups.TestMoved;
var
  Backup: TWorkBackup;
  Work: TUnsavedWork;
  FileName: string;
begin
  FileName := PathOf('a.sloper');
  WriteFile(FileName, 'one');
  AssertTrue(FMessage, KeepVersion('', FileName, 'two', 5, Now, FMessage));
  Work := Default(TUnsavedWork);
  Work.Name := 'left';
  Work.Written := Now;
  Backup := TWorkBackup.Create(baDrape);
  try
    AssertTrue(FMessage, Backup.Write('', Work, FMessage));
  finally
    FreeAndNil(Backup);
  end;
  AssertTrue(FMessage, MoveBackups('', FChosen, FMessage));
  AssertEquals(1, Length(KeptVersions(FChosen, FileName)));
  AssertEquals(0, Length(KeptVersions('', FileName)));
  AssertEquals('Gone from the standard folder', 0, Length(FindUnsavedWork(baDrape, '')));
  AssertFalse('Nothing left there', DirectoryExists(StandardBackupFolder));
  AssertEquals(1, Length(FindUnsavedWork(baDrape, FChosen)));
end;

procedure TTestMoveBackups.TestOpenWorkStays;
var
  Backup: TWorkBackup;
  Taken: TUnsavedWork;
begin
  Backup := TWorkBackup.Create(baDrape);
  try
    AssertTrue(FMessage, Backup.Write('', Default(TUnsavedWork), FMessage));
    AssertTrue(FMessage, MoveBackups('', FChosen, FMessage));
    FreeAndNil(Backup);
    Backup := TWorkBackup.Create(baDrape);
    AssertTrue(FMessage, Backup.TakeOver(FindUnsavedWork(baDrape, '')[0], Taken, FMessage));
  finally
    FreeAndNil(Backup);
  end;
end;

procedure TTestMoveBackups.TestNothingReplaced;
var
  FileName, Name: string;
begin
  FileName := PathOf('a.sloper');
  WriteFile(FileName, 'one');
  AssertTrue(FMessage, KeepVersion('', FileName, 'two', 5, Now, FMessage));
  Name := KeptVersions('', FileName)[0];
  WriteFile(ConcatPaths([VersionFolder(FChosen, FileName), Name]), 'other');
  AssertFalse(MoveBackups('', FChosen, FMessage));
  AssertTrue('Says why', FMessage <> '');
  AssertEquals('other', ReadFile(ConcatPaths([VersionFolder(FChosen, FileName), Name])));
  AssertEquals('one', ReadFile(ConcatPaths([VersionFolder('', FileName), Name])));
end;

procedure TTestMoveBackups.TestSameFolder;
var
  FileName: string;
begin
  FileName := PathOf('a.sloper');
  WriteFile(FileName, 'one');
  AssertTrue(FMessage, KeepVersion(FChosen, FileName, 'two', 5, Now, FMessage));
  AssertTrue(FMessage, MoveBackups(FChosen, IncludeTrailingPathDelimiter(FChosen), FMessage));
  AssertEquals(1, Length(KeptVersions(FChosen, FileName)));
end;

// Nothing is to be moved, and nothing may be deleted as moved
procedure TTestMoveBackups.TestSameFolderByALink;
var
  FileName, Link: string;
begin
  FileName := PathOf('a.sloper');
  Link := PathOf('link');
  MakeLink(Link, FChosen);
  WriteFile(FileName, 'one');
  AssertTrue(FMessage, KeepVersion(FChosen, FileName, 'two', 5, Now, FMessage));
  AssertTrue(FMessage, MoveBackups(FChosen, Link, FMessage));
  AssertEquals(1, Length(KeptVersions(FChosen, FileName)));
  AssertTrue(FMessage, MoveBackups(Link, FChosen, FMessage));
  AssertEquals(1, Length(KeptVersions(FChosen, FileName)));
end;

// Planted in a folder others can write to
procedure TTestMoveBackups.TestLinkNotFollowed;
var
  Mine: string;
begin
  Mine := PathOf('documents');
  WriteFile(ConcatPaths([Mine, 'letter.txt']), 'mine');
  ForceDirectories(ConcatPaths([FChosen, 'opensloper-backups', 'versions']));
  MakeLink(ConcatPaths([FChosen, 'opensloper-backups', 'versions', 'a.sloper-12345678']), Mine);
  // Nor a folder the apps did not make
  WriteFile(ConcatPaths([FChosen, 'opensloper-backups', 'versions', 'photos', 'b.txt']), 'mine');
  MoveBackups(FChosen, '', FMessage);
  AssertTrue('Not a backup, so not moved', FileExists(ConcatPaths([Mine, 'letter.txt'])));
  AssertTrue('Nor this', FileExists(ConcatPaths([FChosen, 'opensloper-backups', 'versions', 'photos', 'b.txt'])));
end;

{$IFDEF UNIX}
procedure TTestMoveBackups.TestFileLinkNotFollowed;
var
  Mine, Folder: string;
begin
  Mine := PathOf('secret.txt');
  WriteFile(Mine, 'secret');
  Folder := ConcatPaths(['opensloper-backups', 'versions', 'a.sloper-12345678']);
  ForceDirectories(ConcatPaths([FChosen, Folder]));
  AssertEquals(0, fpSymlink(pansichar(Mine), pansichar(ConcatPaths([FChosen, Folder, 'x']))));
  MoveBackups(FChosen, '', FMessage);
  AssertFalse('Not copied', FileExists(ConcatPaths([StandardBackupFolder, 'versions', 'a.sloper-12345678', 'x'])));
end;

{$ENDIF}

procedure TTestMoveBackups.TestIsSameFile;
var
  Link: string;
begin
  Link := PathOf('link');
  MakeLink(Link, FChosen);
  WriteFile(ConcatPaths([FChosen, 'one']), 'text');
  WriteFile(ConcatPaths([FChosen, 'two']), 'text');
  AssertTrue('A folder', IsSameFile(FChosen, IncludeTrailingPathDelimiter(FChosen)));
  AssertTrue('By a link', IsSameFile(FChosen, Link));
  AssertTrue('A file in it', IsSameFile(ConcatPaths([FChosen, 'one']), ConcatPaths([Link, 'one'])));
  AssertFalse('Another with the same text', IsSameFile(ConcatPaths([FChosen, 'one']), ConcatPaths([Link, 'two'])));
  AssertFalse('Another folder', IsSameFile(FChosen, FFolder));
  AssertFalse('Not there', IsSameFile(PathOf('nowhere'), PathOf('nowhere')));
end;

procedure TTestMoveBackups.TestFolderAway;
var
  FileName: string;
begin
  FileName := PathOf('a.sloper');
  WriteFile(FileName, 'one');
  AssertTrue(FMessage, KeepVersion('', FileName, 'two', 5, Now, FMessage));
  AssertFalse(MoveBackups('', PathOf('nowhere'), FMessage));
  AssertEquals(1, Length(KeptVersions('', FileName)));
end;

// On a disk taken out: what is there cannot be moved, and that is said
procedure TTestMoveBackups.TestOldFolderAway;
begin
  AssertFalse(MoveBackups(PathOf('nowhere'), FChosen, FMessage));
  AssertEquals(Format(rsBackupFolderAway, [PathOf('nowhere')]), FMessage);
end;

procedure TTestMoveBackups.TestCheckFolder;
begin
  AssertTrue(FMessage, CheckBackupFolder('', FMessage));
  AssertTrue(FMessage, CheckBackupFolder(FChosen, FMessage));
  AssertFalse(CheckBackupFolder(PathOf('nowhere'), FMessage));
  AssertEquals(Format(rsBackupFolderAway, [PathOf('nowhere')]), FMessage);
  // Something else has the folder's name
  DeleteTree(BackupFolderIn(FChosen));
  WriteFile(BackupFolderIn(FChosen), '');
  AssertFalse(CheckBackupFolder(FChosen, FMessage));
  AssertTrue('Says why', FMessage <> '');
end;

initialization
  RegisterTest(TTestUnsavedWork);
  RegisterTest(TTestEarlierVersions);
  RegisterTest(TTestVersionsOnSave);
  RegisterTest(TTestMoveBackups);
end.
