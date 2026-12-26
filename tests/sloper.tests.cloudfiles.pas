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

// Tests of cloud files in the desktop apps, below their windows: the working
// copies, opening and saving through them against a stand-in storage server,
// and the thread that runs both.
unit Sloper.Tests.CloudFiles;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Net.Host, Sloper.Net.Storage, Sloper.Net.CloudFiles, Sloper.Net.CloudSession,
  Sloper.Net.CloudTask, Sloper.Tests.TestCase, Sloper.Tests.StandInStorage;

type
  // With a cloud folder and a key store of its own
  TCloudTestCase = class(TOSTestCase)
  protected
    FFolder: string;
    FMessage: string;
    procedure SetUp; override;
    procedure TearDown; override;
    function ReadFile(const Path: string): string;
    function IsThere: boolean;
  end;

  TTestWorkingCopies = class(TCloudTestCase)
  private
    FFiles: TCloudFiles;
    function Write(const Path, Text, Version: string; const User: string = 'ada'): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestWriteAndFind;
    procedure TestVersionNeedsTheText;
    procedure TestAccountsAreApart;
    procedure TestPrivate;
    procedure TestSameTextIsLeftAlone;
    procedure TestLongPath;
    procedure TestLastWindowDeletes;
    procedure TestCrashIsCleanedUp;
    procedure TestNothingMadeWithoutCloudFiles;
    procedure TestProgramStartedHoldsNothing;
    procedure TestBadPathsRefused;
    procedure TestLinksNotFollowed;
    procedure TestFolderThatIsALink;
    procedure TestNamesDifferingInCase;
    procedure TestInCloudFolder;
    procedure TestRemove;
    procedure TestDamagedList;
    procedure TestWindowsNames;
  end;

  TTestCloudSession = class(TCloudTestCase)
  private
    FServer: TStandInStorage;
    FFiles: TCloudFiles;
    FSession: TCloudSession;
    procedure CheckAnswer(const Msg: string; Expected, Actual: THostAnswer);
    function Open(const Path: string): TCloudOpened;
    procedure CheckSave(const Msg: string; Expected: THostAnswer; var Document: TCloudDocument; const Text: string);
    procedure CheckSame(const Msg, Expected, Path: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNamedFiles;
    procedure TestResolveNamedFile;
    procedure TestNoHost;
    procedure TestNobodySignedIn;
    procedure TestList;
    procedure TestOpenPatternWithItsMeasurements;
    procedure TestOpenLayoutWithAllItReads;
    procedure TestOpenNamesMissingFiles;
    procedure TestOpenKeepsNamesInside;
    procedure TestOpenTooManyFiles;
    procedure TestLookAtGivesUp;
    procedure TestOpenRemovesCopyOfMissingFile;
    procedure TestOpenNotReachedChangesNothing;
    procedure TestOpenGetsTheNewest;
    procedure TestSave;
    procedure TestSaveNewFile;
    procedure TestSaveChangedElsewhere;
    procedure TestSavePutsBack;
    procedure TestLostAnswerIsNoChange;
    procedure TestLostAnswerThenMoreEdits;
    procedure TestLostAnswerThenChangedElsewhere;
    procedure TestLostAnswerNotTaken;
    procedure TestSaveOffline;
    procedure TestRevokedKeyIsRemoved;
    procedure TestOtherUser;
    procedure TestTwoWindows;
  end;

  TTestCloudWorker = class(TCloudTestCase)
  private
    FServer: TStandInStorage;
    FWorker: TCloudWorker;
    FOutcome: TCloudResult;
    FDone: integer;
    FNextText: string;
    procedure Done(const Outcome: TCloudResult);
    procedure WaitDone(Count: integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOneAtATime;
    procedure TestSaveFromTheResult;
    procedure TestStop;
    procedure TestClosedWhileBusy;
    procedure TestFreedWhenDoneNotCalled;
  end;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} process, Sloper.Core.JSON, Sloper.Net.Account, Sloper.Net.KeyStore, Sloper.Core.PrivateFiles, Sloper.Tests.StandInHost;

const
  HERE = 'https://example.com';
  SHIRT = '{"name": "shirt", "measurementFile": "ada.slm"}';
  // Well under the client's own timeouts
  SOON_MS = 5000;
  IDLE_MS = 10;
  // Enough for a program to start, and for a request to reach the server
  START_MS = 300;

  { TCloudTestCase }

procedure TCloudTestCase.SetUp;
begin
  inherited SetUp;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-cloud-test-' + IntToStr(GetProcessID)]);
  ForceDirectories(FFolder);
  UseCloudFolder(ConcatPaths([FFolder, 'cloud']));
  UseHostKeyFolder(FFolder);
end;

procedure TCloudTestCase.TearDown;
begin
  UseHostKeyFolder('');
  UseCloudFolder('');
  DeleteTree(FFolder);
  inherited TearDown;
end;

function TCloudTestCase.ReadFile(const Path: string): string;
var
  Err: string;
begin
  AssertTrue(Path, ReadTextFile(Path, Result, Err));
end;

function TCloudTestCase.IsThere: boolean;
begin
  Result := DirectoryExists(CloudFolder);
end;

{ TTestWorkingCopies }

procedure TTestWorkingCopies.SetUp;
begin
  inherited SetUp;
  FFiles := TCloudFiles.Create;
end;

procedure TTestWorkingCopies.TearDown;
begin
  FreeAndNil(FFiles);
  inherited TearDown;
end;

function TTestWorkingCopies.Write(const Path, Text, Version: string; const User: string): string;
begin
  FMessage := '';
  AssertTrue(Path + ' ' + FMessage, FFiles.Write(CloudHome(HERE, User, Path), Text, Version, Result, FMessage));
end;

procedure TTestWorkingCopies.TestWriteAndFind;
var
  LocalFile: string;
  Home: TCloudHome;
begin
  LocalFile := Write('mine/été/shirt.sloper', SHIRT, 'v1');
  AssertEquals('Text', SHIRT, ReadFile(LocalFile));
  AssertEquals('Its own name', 'shirt.sloper', ExtractFileName(LocalFile));
  AssertTrue('Found', FindCloudHome(LocalFile, Home));
  AssertEquals('Host', HERE, Home.Origin);
  AssertEquals('User', 'ada', Home.User);
  AssertEquals('Path', 'mine/été/shirt.sloper', Home.Path);
  // As another app may be given it
  AssertTrue('Written another way', FindCloudHome(ConcatPaths([ExtractFileDir(LocalFile), '..', 'été', 'shirt.sloper']), Home));
  // The references between files work as on disk
  AssertEquals('Beside', ConcatPaths([ExtractFileDir(LocalFile), 'ada.slm']), Write('mine/été/ada.slm', '{}', 'v1'));
  AssertFalse('Not one of them', FindCloudHome(ConcatPaths([ExtractFileDir(LocalFile), 'other.sloper']), Home));
  AssertFalse('Outside', FindCloudHome(ConcatPaths([FFolder, 'shirt.sloper']), Home));
end;

procedure TTestWorkingCopies.TestVersionNeedsTheText;
var
  LocalFile: string;
begin
  LocalFile := Write('a.sloper', 'one', 'v1');
  AssertEquals('v1', CloudVersion(LocalFile, 'one'));
  // Another window saves; this one still has the text it read
  Write('a.sloper', 'two', 'v2');
  AssertEquals('Its text is of no version', '', CloudVersion(LocalFile, 'one'));
  AssertEquals('v2', CloudVersion(LocalFile, 'two'));
  // Another program changes it
  AssertTrue(WriteTextFile(LocalFile, 'three', FMessage));
  AssertEquals('Changed by another program', '', CloudVersion(LocalFile, ReadFile(LocalFile)));
  Write('a.sloper', 'two', 'v2');
  AssertEquals('Read from the cloud again', 'two', ReadFile(LocalFile));
end;

procedure TTestWorkingCopies.TestAccountsAreApart;
var
  First, Second: string;
begin
  First := Write('a.sloper', 'ada''s', 'v1');
  Second := Write('a.sloper', 'bea''s', 'v1', 'bea');
  AssertTrue('Two files', First <> Second);
  AssertEquals('ada''s', ReadFile(First));
  AssertEquals('No name in the path', 0, Pos('ada', ExtractFileDir(First)) + Pos('example', First));
end;

procedure TTestWorkingCopies.TestPrivate;
{$IFDEF UNIX}

  procedure CheckMode(const Path: string; Expected: integer);
  var
    Info: stat;
  begin
    AssertEquals(Path, 0, fpStat(Path, Info));
    AssertEquals(Path, Expected, Info.st_mode and &777);
  end;

var
  LocalFile, Id: string;
begin
  LocalFile := Write('mine/a.slm', '{}', 'v1');
  Id := ExtractFileDir(ExtractFileDir(LocalFile));
  CheckMode(LocalFile, &600);
  CheckMode(ExtractFileDir(LocalFile), &700);
  CheckMode(Id, &700);
  CheckMode(Id + '.json', &600);
  CheckMode(CloudFolder, &700);
end;
{$ELSE}
begin
  Ignore('The user''s own folders are private on Windows');
end;
{$ENDIF}

procedure TTestWorkingCopies.TestSameTextIsLeftAlone;
var
  LocalFile: string;
  Before: longint;
begin
  LocalFile := Write('a.slm', 'one', 'v1');
  Before := DateTimeToFileDate(EncodeDate(2020, 1, 1));
  FileSetDate(LocalFile, Before);
  Write('a.slm', 'one', 'v2');
  AssertEquals('Not written, so no window sees a change', Before, FileAge(LocalFile));
  AssertEquals('v2', CloudVersion(LocalFile, 'one'));
end;

procedure TTestWorkingCopies.TestLongPath;
var
  Long, LocalFile: string;
  Home: TCloudHome;
begin
  {$IFDEF WINDOWS}
  Ignore('Paths on Windows are shorter');
  {$ENDIF}
  // Past the 255 bytes fpjson keeps of an object's names
  Long := StringOfChar('a', 150) + '/' + StringOfChar('b', 150) + '/';
  LocalFile := Write(Long + 'one.slm', 'one', 'v1');
  Write(Long + 'two.slm', 'two', 'v2');
  AssertTrue('Found', FindCloudHome(LocalFile, Home));
  AssertEquals(Long + 'one.slm', Home.Path);
  AssertEquals('v1', CloudVersion(LocalFile, 'one'));
end;

procedure TTestWorkingCopies.TestLastWindowDeletes;
var
  Second: TCloudFiles;
  LocalFile: string;
begin
  LocalFile := Write('a.sloper', 'one', 'v1');
  Second := TCloudFiles.Create;
  try
    AssertTrue(Second.Hold(FMessage));
    AssertTrue('Twice is no error', Second.Hold(FMessage));
    FFiles.Release;
    AssertTrue('The other window has it still', FileExists(LocalFile));
    CleanCloudFolder;
    AssertTrue('As when a third app starts', FileExists(LocalFile));
  finally
    FreeAndNil(Second);
  end;
  AssertFalse('Gone with the last', IsThere);
end;

procedure TTestWorkingCopies.TestCrashIsCleanedUp;
var
  Old: string;
begin
  // Left with no lock held
  Old := ConcatPaths([CloudFolder, 'old', 'mine']);
  AssertTrue(ForceDirectories(Old));
  AssertTrue(WriteTextFile(ConcatPaths([Old, 'a.slm']), '{}', FMessage));
  AssertTrue(FFiles.Hold(FMessage));
  AssertFalse('Cleaned before the first use', DirectoryExists(ConcatPaths([CloudFolder, 'old'])));
  FFiles.Release;
  AssertTrue(ForceDirectories(Old));
  CleanCloudFolder;
  AssertFalse('Cleaned as an app starts', IsThere);
end;

procedure TTestWorkingCopies.TestNothingMadeWithoutCloudFiles;
var
  Home: TCloudHome;
begin
  CleanCloudFolder;
  FFiles.Remove(CloudHome(HERE, 'ada', 'a.slm'));
  AssertFalse(FindCloudHome(ConcatPaths([FFolder, 'a.slm']), Home));
  AssertEquals('', CloudVersion(ConcatPaths([FFolder, 'a.slm']), ''));
  AssertFalse(InCloudFolder(FFolder));
  FFiles.Release;
  AssertFalse('No folder', IsThere);
  AssertFalse('No lock', FileExists(CloudFolder + '.lock'));
end;

// A program the app starts would otherwise keep the lock, as Blender
procedure TTestWorkingCopies.TestProgramStartedHoldsNothing;
var
  Started: TProcess;
begin
  {$IFDEF WINDOWS}
  Ignore('Handles are not inherited on Windows');
  {$ENDIF}
  Write('a.sloper', 'one', 'v1');
  Started := TProcess.Create(nil);
  try
    Started.Executable := '/bin/sleep';
    Started.Parameters.Add('30');
    Started.Execute;
    try
      // It has the lock until it is sleep, not a copy of this program
      Sleep(START_MS);
      FFiles.Release;
      AssertFalse('Deleted while it runs', IsThere);
    finally
      Started.Terminate(0);
      Started.WaitOnExit;
    end;
  finally
    FreeAndNil(Started);
  end;
end;

procedure TTestWorkingCopies.TestBadPathsRefused;
const
  BAD: array[0..5] of string = ('../a.slm', 'a/../../b.slm', '/etc/a.slm', '', 'C:a.slm', 'a\b.slm');
var
  Path, LocalFile: string;
begin
  for Path in BAD do
  begin
    AssertFalse(Path, FFiles.Write(CloudHome(HERE, 'ada', Path), '{}', 'v1', LocalFile, FMessage));
    AssertTrue('Why', FMessage <> '');
    AssertEquals('', LocalFile);
  end;
  AssertFalse('Too long a name', FFiles.Write(CloudHome(HERE, 'ada', StringOfChar('a', 252) + '.slm'), '{}', 'v1', LocalFile, FMessage));
  AssertFalse('Nothing made', IsThere);
end;

procedure TTestWorkingCopies.TestLinksNotFollowed;
{$IFDEF UNIX}
var
  Elsewhere, Mine, LocalFile: string;
begin
  Elsewhere := ConcatPaths([FFolder, 'elsewhere']);
  ForceDirectories(Elsewhere);
  AssertTrue(WriteTextFile(ConcatPaths([Elsewhere, 'a.slm']), 'theirs', FMessage));
  Mine := ExtractFileDir(Write('mine/a.slm', 'mine', 'v1'));
  DeleteTree(Mine);
  AssertEquals(0, fpSymlink(pansichar(Elsewhere), pansichar(Mine)));
  AssertFalse('A folder that is a link', FFiles.Write(CloudHome(HERE, 'ada', 'mine/a.slm'), 'mine', 'v2', LocalFile, FMessage));
  AssertEquals('theirs', ReadFile(ConcatPaths([Elsewhere, 'a.slm'])));
  // Deleting takes the link, not what it leads to
  FFiles.Release;
  AssertFalse(IsThere);
  AssertEquals('theirs', ReadFile(ConcatPaths([Elsewhere, 'a.slm'])));
end;
{$ELSE}
begin
  Ignore('Links need rights of their own on Windows');
end;
{$ENDIF}

// As when the user keeps the cache on another disk
procedure TTestWorkingCopies.TestFolderThatIsALink;
{$IFDEF UNIX}
var
  Elsewhere: string;
begin
  Elsewhere := ConcatPaths([FFolder, 'elsewhere']);
  ForceDirectories(Elsewhere);
  AssertTrue(WriteTextFile(ConcatPaths([Elsewhere, 'a.slm']), 'theirs', FMessage));
  AssertEquals(0, fpSymlink(pansichar(Elsewhere), pansichar(CloudFolder)));
  CleanCloudFolder;
  AssertEquals('What it leads to stays', 'theirs', ReadFile(ConcatPaths([Elsewhere, 'a.slm'])));
  AssertFalse('The link goes', IsThere);
  Write('mine/a.slm', 'mine', 'v1');
  AssertFalse('Not kept there', DirectoryExists(ConcatPaths([Elsewhere, 'mine'])));
end;
{$ELSE}
begin
  Ignore('Links need rights of their own on Windows');
end;
{$ENDIF}

procedure TTestWorkingCopies.TestNamesDifferingInCase;
var
  First, Second: string;
  Home: TCloudHome;
begin
  First := Write('a.slm', 'one', 'v1');
  if FileExists(ConcatPaths([ExtractFileDir(First), 'A.slm'])) then
  begin
    // This disk does not tell them apart
    AssertFalse('Refused', FFiles.Write(CloudHome(HERE, 'ada', 'A.slm'), 'two', 'v2', Second, FMessage));
    AssertEquals('The first is kept', 'one', ReadFile(First));
    Exit;
  end;
  Second := Write('A.slm', 'two', 'v2');
  AssertEquals('one', ReadFile(First));
  AssertTrue(FindCloudHome(Second, Home));
  AssertEquals('A.slm', Home.Path);
end;

procedure TTestWorkingCopies.TestInCloudFolder;
var
  LocalFile: string;
begin
  LocalFile := Write('mine/a.sloper', '{}', 'v1');
  AssertTrue('A copy', InCloudFolder(LocalFile));
  AssertTrue('A new file there', InCloudFolder(ConcatPaths([ExtractFileDir(LocalFile), 'new.sloper'])));
  AssertTrue('The folder', InCloudFolder(CloudFolder));
  AssertTrue('Through ..', InCloudFolder(ConcatPaths([FFolder, 'x', '..', 'cloud', 'b.sloper'])));
  AssertFalse('Beside it', InCloudFolder(ConcatPaths([FFolder, 'cloudy', 'a.sloper'])));
  AssertFalse('Above it', InCloudFolder(FFolder));
  {$IFDEF UNIX}
  AssertEquals(0, fpSymlink(pansichar(CloudFolder), pansichar(ConcatPaths([FFolder, 'link']))));
  AssertTrue('Through a link', InCloudFolder(ConcatPaths([FFolder, 'link', 'new.sloper'])));
  {$ENDIF}
end;

procedure TTestWorkingCopies.TestRemove;
var
  LocalFile: string;
  Home: TCloudHome;
begin
  LocalFile := Write('a.slm', 'one', 'v1');
  Write('b.slm', 'two', 'v1');
  FFiles.Remove(CloudHome(HERE, 'ada', 'a.slm'));
  AssertFalse('Gone', FileExists(LocalFile));
  AssertFalse('Not listed', FindCloudHome(LocalFile, Home));
  AssertTrue('The other is kept', FindCloudHome(ConcatPaths([ExtractFileDir(LocalFile), 'b.slm']), Home));
end;

procedure TTestWorkingCopies.TestDamagedList;
var
  LocalFile: string;
  Home: TCloudHome;
begin
  LocalFile := Write('a.slm', 'one', 'v1');
  AssertTrue(WriteTextFile(ExtractFileDir(LocalFile) + '.json', '{"files": [1, {"path"', FMessage));
  AssertFalse('Not known', FindCloudHome(LocalFile, Home));
  Write('a.slm', 'one', 'v2');
  AssertEquals('Made again', 'v2', CloudVersion(LocalFile, 'one'));
end;

procedure TTestWorkingCopies.TestWindowsNames;
const
  REFUSED: array[0..9] of string = ('CON', 'con.slm', 'mine/Aux/a.slm', 'com1.slm', 'LPT9', 'a./b.slm', 'a /b.slm', 'a?.slm',
    'a<b.slm', 'nul .slm');
  ALLOWED: array[0..5] of string = ('console.slm', 'com.slm', 'com0.slm', 'com10.slm', 'a.b/c d.slm', 'été.slm');
var
  Path: string;
begin
  for Path in REFUSED do
  begin
    AssertFalse(Path, IsLocalPath(Path, True));
    AssertTrue(Path + ' elsewhere', IsLocalPath(Path, False));
  end;
  for Path in ALLOWED do
    AssertTrue(Path, IsLocalPath(Path, True));
end;

{ TTestCloudSession }

procedure TTestCloudSession.SetUp;
begin
  inherited SetUp;
  FServer := TStandInStorage.Create;
  FServer.Key := STAND_IN_KEY;
  AssertTrue(SaveHostKey(FServer.Address, STAND_IN_KEY, FMessage));
  FFiles := TCloudFiles.Create;
  FSession := TCloudSession.Create(FFiles);
  FSession.Address := FServer.Address;
end;

procedure TTestCloudSession.TearDown;
begin
  FreeAndNil(FSession);
  FreeAndNil(FFiles);
  FreeAndNil(FServer);
  inherited TearDown;
end;

procedure TTestCloudSession.CheckAnswer(const Msg: string; Expected, Actual: THostAnswer);
var
  ExpectedName, ActualName: string;
begin
  WriteStr(ExpectedName, Expected);
  WriteStr(ActualName, Actual);
  AssertEquals(Msg + ': ' + FMessage, ExpectedName, ActualName);
  AssertEquals(Msg + ': a message unless done', Expected <> haDone, FMessage <> '');
end;

function TTestCloudSession.Open(const Path: string): TCloudOpened;
begin
  CheckAnswer(Path, haDone, FSession.Open(Path, Result, FMessage));
end;

procedure TTestCloudSession.CheckSave(const Msg: string; Expected: THostAnswer; var Document: TCloudDocument; const Text: string);
var
  Restored: boolean;
begin
  CheckAnswer(Msg, Expected, FSession.Save(Document, Text, Restored, FMessage));
  AssertFalse(Msg + ': restored', Restored);
end;

procedure TTestCloudSession.CheckSame(const Msg, Expected, Path: string);
begin
  AssertEquals(Msg, Expected, FServer.TextOf(Path));
end;

procedure TTestCloudSession.TestNamedFiles;

  procedure Check(const Path, Text, Expected: string);
  begin
    AssertEquals(Path, Expected, string.Join(' ', NamedFiles(Path, Text)));
  end;

const
  SOURCES = '"sources": [{"pattern": "a.sloper"}, {"pattern": "b.sloper", "measurementFile": "b.slm"}, {"pattern": "a.sloper"}, 1]';
begin
  Check('x.sloper', SHIRT, 'ada.slm');
  Check('x.sloper', '{"measurementFile": ""}', '');
  Check('x.slm', '{"measurementFile": "a.slm"}', '');
  Check('x.slayout', '{' + SOURCES + '}', 'a.sloper b.sloper b.slm');
  Check('x.SDRAPE', '{' + SOURCES + ', "body": {"measurementFile": "me.slm"}}', 'a.sloper b.sloper b.slm me.slm');
  Check('x.slayout', 'not JSON', '');
end;

procedure TTestCloudSession.TestResolveNamedFile;
var
  Resolved: string;

  procedure Check(const Path, FileName, Expected: string);
  begin
    AssertTrue(FileName, ResolveNamedFile(Path, FileName, Resolved));
    AssertEquals(FileName, Expected, Resolved);
  end;

begin
  Check('a.sloper', 'b.slm', 'b.slm');
  Check('mine/a.sloper', 'b.slm', 'mine/b.slm');
  Check('mine/a.sloper', './sets/b.slm', 'mine/sets/b.slm');
  Check('mine/a.sloper', '../b.slm', 'b.slm');
  AssertFalse('Out of the storage', ResolveNamedFile('mine/a.sloper', '../../b.slm', Resolved));
  AssertFalse('On a disk', ResolveNamedFile('a.sloper', '/home/ada/b.slm', Resolved));
  AssertFalse('On Windows', ResolveNamedFile('a.sloper', 'C:\sets\b.slm', Resolved));
end;

procedure TTestCloudSession.TestNoHost;
var
  Listing: TStorageListing;
begin
  FSession.Address := '';
  CheckAnswer('No host', haRefused, FSession.List('', Listing, FMessage));
  AssertEquals('Nothing asked', 0, FServer.RequestCount);
  AssertFalse('No folder', IsThere);
end;

procedure TTestCloudSession.TestNobodySignedIn;
var
  Listing: TStorageListing;
begin
  AssertTrue(DeleteHostKey(FServer.Address, FMessage));
  CheckAnswer('Signed out', haSignedOut, FSession.List('', Listing, FMessage));
  AssertEquals('Nothing asked', 0, FServer.RequestCount);
end;

procedure TTestCloudSession.TestList;
var
  Listing: TStorageListing;
  Asked: integer;
begin
  FServer.Write('mine/a.sloper', '{}');
  CheckAnswer('Listed', haDone, FSession.List('mine', Listing, FMessage));
  AssertEquals(1, Length(Listing.Files));
  AssertEquals('User', 'ada', FSession.Account.User);
  AssertEquals('Name', 'Stand-in Files', FSession.Account.StorageName);
  // Who is signed in is asked once
  Asked := FServer.RequestCount;
  CheckAnswer('Again', haDone, FSession.List('', Listing, FMessage));
  AssertEquals('One request', Asked + 1, FServer.RequestCount);
end;

procedure TTestCloudSession.TestOpenPatternWithItsMeasurements;
var
  Opened: TCloudOpened;
  Version: string;
begin
  Version := FServer.Write('mine/shirt.sloper', SHIRT);
  FServer.Write('mine/ada.slm', '{"set": 1}');
  Opened := Open('mine/shirt.sloper');
  AssertEquals('Text', SHIRT, Opened.Text);
  AssertEquals('Version', Version, Opened.Document.Version);
  AssertEquals('User', 'ada', Opened.Document.Home.User);
  AssertEquals('Missing', 0, Length(Opened.Missing));
  AssertEquals('Copy', SHIRT, ReadFile(Opened.Document.LocalFile));
  AssertEquals('Set beside it', '{"set": 1}', ReadFile(ConcatPaths([ExtractFileDir(Opened.Document.LocalFile), 'ada.slm'])));
end;

procedure TTestCloudSession.TestOpenLayoutWithAllItReads;
var
  Opened: TCloudOpened;
  Folder, Name: string;
begin
  FServer.Write('all.slayout', '{"sources": [{"pattern": "shirt.sloper"}, {"pattern": "skirt.sloper", "measurementFile": "bea.slm"}]}');
  FServer.Write('shirt.sloper', SHIRT);
  FServer.Write('skirt.sloper', SHIRT);
  FServer.Write('ada.slm', '{}');
  FServer.Write('bea.slm', '{}');
  Opened := Open('all.slayout');
  AssertEquals('Missing', 0, Length(Opened.Missing));
  Folder := ExtractFileDir(Opened.Document.LocalFile);
  for Name in FServer.FileNames do
    AssertTrue(Name, FileExists(ConcatPaths([Folder, Name])));
end;

procedure TTestCloudSession.TestOpenNamesMissingFiles;
var
  Opened: TCloudOpened;
begin
  FServer.Write('mine/all.slayout', '{"sources": [{"pattern": "shirt.sloper"}, {"pattern": "/home/ada/b.sloper"}, {"pattern": "../../c.sloper"}, ' +
    '{"pattern": "d.exe"}]}');
  Opened := Open('mine/all.slayout');
  AssertEquals('mine/d.exe mine/shirt.sloper mine/b.sloper mine/c.sloper', string.Join(' ', Opened.Missing));
end;

// Opened before with its set, which is then deleted in the cloud
procedure TTestCloudSession.TestOpenRemovesCopyOfMissingFile;
var
  Opened: TCloudOpened;
begin
  FServer.Write('shirt.sloper', SHIRT);
  FServer.Write('ada.slm', '{}');
  Open('shirt.sloper');
  FServer.Remove('ada.slm');
  Opened := Open('shirt.sloper');
  AssertEquals('ada.slm', string.Join(' ', Opened.Missing));
  AssertFalse('No old copy', FileExists(ConcatPaths([ExtractFileDir(Opened.Document.LocalFile), 'ada.slm'])));
end;

procedure TTestCloudSession.TestOpenNotReachedChangesNothing;
var
  Opened: TCloudOpened;
begin
  FServer.Write('shirt.sloper', SHIRT);
  FServer.Write('ada.slm', '{}');
  // The pattern is read, then the connection is lost
  FServer.LoseAfter := 3;
  CheckAnswer('Part-way', haNotReached, FSession.Open('shirt.sloper', Opened, FMessage));
  AssertEquals('Three answered', 4, FServer.RequestCount);
  AssertEquals('Nothing given', '', Opened.Text + Opened.Document.LocalFile);
  AssertFalse('Nothing kept', IsThere);
end;

procedure TTestCloudSession.TestOpenGetsTheNewest;
var
  Opened: TCloudOpened;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Open('a.slm');
  FServer.Write('a.slm', '{"a": 2}');
  Opened := Open('a.slm');
  AssertEquals('{"a": 2}', Opened.Text);
  AssertEquals('{"a": 2}', ReadFile(Opened.Document.LocalFile));
  CheckAnswer('Missing', haMissing, FSession.Open('none.slm', Opened, FMessage));
end;

procedure TTestCloudSession.TestSave;
var
  Opened: TCloudOpened;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  CheckSave('Saved', haDone, Opened.Document, '{"a": 2}');
  CheckSame('In the cloud', '{"a": 2}', 'a.slm');
  AssertEquals('And here', '{"a": 2}', ReadFile(Opened.Document.LocalFile));
  AssertEquals('Its version', Opened.Document.Version, CloudVersion(Opened.Document.LocalFile, '{"a": 2}'));
  CheckSave('Again', haDone, Opened.Document, '{"a": 3}');
end;

procedure TTestCloudSession.TestSaveNewFile;
var
  Document: TCloudDocument;
begin
  CheckAnswer('Connected', haDone, FSession.Connect(FMessage));
  Document := NewCloudDocument(FSession.Account, 'new/a.slm');
  CheckSave('New', haDone, Document, '{}');
  AssertEquals('Copy', '{}', ReadFile(Document.LocalFile));
  Document := NewCloudDocument(FSession.Account, 'new/a.slm');
  CheckSave('Taken', haExists, Document, '{"b": 1}');
  AssertEquals('No copy', '', Document.LocalFile);
end;

procedure TTestCloudSession.TestSaveChangedElsewhere;
var
  Opened: TCloudOpened;
  Version: string;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.Write('a.slm', '{"theirs": 1}');
  Version := Opened.Document.Version;
  CheckSave('Changed', haChanged, Opened.Document, '{"mine": 1}');
  CheckSame('Theirs is kept', '{"theirs": 1}', 'a.slm');
  AssertEquals('The copy is as it was', '{"a": 1}', ReadFile(Opened.Document.LocalFile));
  AssertEquals('Based on what it was', Version, Opened.Document.Version);
  CheckSave('However often', haChanged, Opened.Document, '{"mine": 1}');
end;

procedure TTestCloudSession.TestSavePutsBack;
var
  Opened: TCloudOpened;
  Restored: boolean;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.Remove('a.slm');
  CheckAnswer('Saved', haDone, FSession.Save(Opened.Document, '{"a": 2}', Restored, FMessage));
  AssertTrue('Said so', Restored);
end;

// The user must not be told of a change that was their own
procedure TTestCloudSession.TestLostAnswerIsNoChange;
var
  Opened: TCloudOpened;
  Writes: integer;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.LoseAnswer := True;
  CheckSave('Lost', haNotReached, Opened.Document, '{"a": 2}');
  CheckSame('Yet taken', '{"a": 2}', 'a.slm');
  AssertEquals('The copy is not ahead of what is known', '{"a": 1}', ReadFile(Opened.Document.LocalFile));
  FServer.LoseAnswer := False;
  Writes := FServer.WriteCount;
  CheckSave('Tried again', haDone, Opened.Document, '{"a": 2}');
  AssertEquals('Not written twice', Writes, FServer.WriteCount);
  AssertEquals('{"a": 2}', ReadFile(Opened.Document.LocalFile));
  CheckSave('And on', haDone, Opened.Document, '{"a": 3}');
end;

procedure TTestCloudSession.TestLostAnswerThenMoreEdits;
var
  Opened: TCloudOpened;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.LoseAnswer := True;
  CheckSave('Lost', haNotReached, Opened.Document, '{"a": 2}');
  // Still lost while finding out
  CheckSave('Lost again', haNotReached, Opened.Document, '{"a": 3}');
  FServer.LoseAnswer := False;
  CheckSave('Saved over its own', haDone, Opened.Document, '{"a": 3}');
  CheckSame('The latest', '{"a": 3}', 'a.slm');
end;

procedure TTestCloudSession.TestLostAnswerThenChangedElsewhere;
var
  Opened: TCloudOpened;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.LoseAnswer := True;
  CheckSave('Lost', haNotReached, Opened.Document, '{"a": 2}');
  FServer.LoseAnswer := False;
  FServer.Write('a.slm', '{"theirs": 1}');
  CheckSave('Theirs is not overwritten', haChanged, Opened.Document, '{"a": 2}');
  CheckSame('Kept', '{"theirs": 1}', 'a.slm');
end;

// The request itself was lost, for a new file
procedure TTestCloudSession.TestLostAnswerNotTaken;
var
  Document: TCloudDocument;
begin
  CheckAnswer('Connected', haDone, FSession.Connect(FMessage));
  Document := NewCloudDocument(FSession.Account, 'a.slm');
  FServer.Force(504, '');
  CheckSave('A proxy gave up', haRefused, Document, '{}');
  AssertTrue('Unsure', Document.UnsureHash <> '');
  FServer.Force(0, '');
  CheckSave('Saved', haDone, Document, '{}');
  AssertEquals('Settled', '', Document.UnsureHash);
end;

procedure TTestCloudSession.TestSaveOffline;
var
  Opened: TCloudOpened;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FreeAndNil(FServer);
  CheckSave('Offline', haNotReached, Opened.Document, '{"a": 2}');
  AssertEquals('{"a": 1}', ReadFile(Opened.Document.LocalFile));
end;

procedure TTestCloudSession.TestRevokedKeyIsRemoved;
var
  Opened: TCloudOpened;
  Key: string;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.Key := '';
  CheckSave('Revoked', haSignedOut, Opened.Document, '{"a": 2}');
  AssertTrue(ReadHostKey(FServer.Address, Key, FMessage));
  AssertEquals('Removed', '', Key);
  // Signed in again, as by another app
  FServer.Key := 'another-key';
  AssertTrue(SaveHostKey(FServer.Address, 'another-key', FMessage));
  CheckSave('Saved now', haDone, Opened.Document, '{"a": 2}');
end;

procedure TTestCloudSession.TestOtherUser;
var
  Opened: TCloudOpened;
begin
  FServer.Write('a.slm', '{"a": 1}');
  Opened := Open('a.slm');
  FServer.User := 'bea';
  FServer.Key := 'bea-key';
  AssertTrue(SaveHostKey(FServer.Address, 'bea-key', FMessage));
  CheckSave('Not to hers', haRefused, Opened.Document, '{"a": 2}');
  AssertTrue('Said whose', Pos('belongs to ada', FMessage) > 0);
  CheckSame('Not written', '{"a": 1}', 'a.slm');
end;

procedure TTestCloudSession.TestTwoWindows;
var
  First, Second: TCloudOpened;
  OtherFiles: TCloudFiles;
  Other: TCloudSession;
  Restored: boolean;
  Text: string;
begin
  FServer.Write('a.slm', '{"a": 1}');
  First := Open('a.slm');
  OtherFiles := TCloudFiles.Create;
  Other := TCloudSession.Create(OtherFiles);
  try
    Other.Address := FServer.Address;
    CheckAnswer('Second window', haDone, Other.Open('a.slm', Second, FMessage));
    AssertEquals('One working copy', First.Document.LocalFile, Second.Document.LocalFile);
    CheckAnswer('It saves', haDone, Other.Save(Second.Document, '{"a": 2}', Restored, FMessage));
    CheckSave('The first is out of date', haChanged, First.Document, '{"mine": 1}');
    // Its file watch reads the copy, with its version
    Text := ReadFile(First.Document.LocalFile);
    First.Document.Version := CloudVersion(First.Document.LocalFile, Text);
    AssertEquals('The other''s', Second.Document.Version, First.Document.Version);
    CheckSave('Based on it', haDone, First.Document, '{"mine": 1}');
  finally
    FreeAndNil(Other);
    FreeAndNil(OtherFiles);
  end;
end;

{ TTestCloudWorker }

procedure TTestCloudWorker.SetUp;
begin
  inherited SetUp;
  FServer := TStandInStorage.Create;
  FServer.Key := STAND_IN_KEY;
  AssertTrue(SaveHostKey(FServer.Address, STAND_IN_KEY, FMessage));
  FWorker := TCloudWorker.Create(@Done);
  FWorker.Address := FServer.Address;
  FDone := 0;
  FNextText := '';
end;

procedure TTestCloudWorker.TearDown;
begin
  FreeAndNil(FWorker);
  FreeAndNil(FServer);
  FOutcome := Default(TCloudResult);
  inherited TearDown;
end;

procedure TTestCloudWorker.Done(const Outcome: TCloudResult);
begin
  Inc(FDone);
  AssertEquals('On the main thread', PtrUInt(MainThreadID), PtrUInt(GetCurrentThreadId));
  FOutcome := Outcome;
  if FNextText <> '' then
    AssertTrue('Started from the result', FWorker.Save(Outcome.Opened.Document, FNextText));
  FNextText := '';
end;

procedure TTestCloudWorker.WaitDone(Count: integer);
var
  Started: QWord;
begin
  Started := GetTickCount64;
  while (FDone < Count) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(IDLE_MS);
  AssertEquals('Done', Count, FDone);
end;

procedure TTestCloudWorker.TestOneAtATime;
begin
  FServer.Write('mine/a.slm', '{}');
  AssertTrue('Started', FWorker.List('mine'));
  AssertTrue('Busy', FWorker.Busy);
  AssertFalse('No second', FWorker.Open('mine/a.slm'));
  WaitDone(1);
  AssertFalse('Free', FWorker.Busy);
  AssertTrue('Listed', FOutcome.Answer = haDone);
  AssertEquals('Folder', 'mine', FOutcome.Folder);
  AssertEquals('Files', 1, Length(FOutcome.Listing.Files));
  AssertEquals('User', 'ada', FOutcome.Account.User);
end;

procedure TTestCloudWorker.TestSaveFromTheResult;
begin
  FServer.Write('a.slm', '{"a": 1}');
  FNextText := '{"a": 2}';
  AssertTrue(FWorker.Open('a.slm'));
  WaitDone(2);
  AssertTrue('A save', FOutcome.Job = cjSave);
  AssertTrue(FOutcome.Message, FOutcome.Answer = haDone);
  AssertEquals('{"a": 2}', FServer.TextOf('a.slm'));
end;

procedure TTestCloudWorker.TestStop;
var
  Document: TCloudDocument;
begin
  FWorker.Stop;
  FServer.Write('a.slm', '{"a": 1}');
  AssertTrue(FWorker.Open('a.slm'));
  WaitDone(1);
  Document := FOutcome.Opened.Document;
  FServer.Stall := True;
  AssertTrue(FWorker.Save(Document, '{"a": 2}'));
  Sleep(START_MS);
  FWorker.Stop;
  WaitDone(2);
  AssertTrue('Stopped', FOutcome.Answer = haAborted);
  FServer.Stall := False;
  AssertTrue(FWorker.Save(FOutcome.Document, '{"a": 3}'));
  WaitDone(3);
  AssertTrue(FOutcome.Message, FOutcome.Answer = haDone);
end;

procedure TTestCloudWorker.TestClosedWhileBusy;
var
  Started: QWord;
begin
  FServer.Stall := True;
  AssertTrue(FWorker.List(''));
  Sleep(START_MS);
  Started := GetTickCount64;
  FreeAndNil(FWorker);
  AssertTrue('At once', GetTickCount64 - Started < SOON_MS);
  AssertEquals('Nothing said', 0, FDone);
  AssertFalse('Nothing left', IsThere);
end;

// Its result is still waiting for the main thread
procedure TTestCloudWorker.TestFreedWhenDoneNotCalled;
begin
  FServer.Write('a.slm', '{}');
  AssertTrue(FWorker.Open('a.slm'));
  Sleep(START_MS);
  FreeAndNil(FWorker);
  CheckSynchronize(IDLE_MS);
  AssertEquals('Nothing said', 0, FDone);
  AssertFalse('Nothing left', IsThere);
end;

// The apps read what a copy names from the disk, so none may name a file
// elsewhere on it, whatever kind of file it says it is
procedure TTestCloudSession.TestOpenKeepsNamesInside;

  procedure Check(const Msg, Path, Text, Expected: string);
  var
    Opened: TCloudOpened;
  begin
    FServer.Write(Path, Text);
    Opened := Open(Path);
    AssertEquals(Msg, Expected, Trim(string.Join(' ', NamedFiles('a.sloper', Opened.Text)) + ' ' + string.Join(' ', NamedFiles('a.slayout', Opened.Text))));
    AssertEquals(Msg + ': the copy', Opened.Text, ReadFile(Opened.Document.LocalFile));
    AssertEquals(Msg + ': its version', Opened.Document.Version, CloudVersion(Opened.Document.LocalFile, Opened.Text));
  end;

begin
  Check('Rooted', 'mine/a.sloper', '{"measurementFile": "/home/ada/ada.slm"}', 'ada.slm');
  Check('Above', 'mine/a.sloper', '{"measurementFile": "../../ada.slm"}', 'ada.slm');
  Check('A drive', 'mine/a.sloper', '{"measurementFile": "C:\\sets\\ada.slm"}', 'ada.slm');
  Check('A network folder', 'mine/a.sloper', '{"measurementFile": "\\\\server\\sets\\ada.slm"}', 'ada.slm');
  Check('No name', 'mine/a.sloper', '{"measurementFile": "../.."}', 'missing');
  Check('In the storage', 'mine/a.sloper', '{"measurementFile": "../sets/ada.slm"}', '../sets/ada.slm');
  Check('Sources and body', 'mine/a.sdrape', '{"sources": [{"pattern": "/b.sloper", "measurementFile": "/c.slm"}], ' +
    '"body": {"measurementFile": "/d.slm"}}', 'b.sloper c.slm d.slm');
  Check('A pattern said to be a set', 'mine/a.slm', '{"measurementFile": "/home/ada/ada.slm"}', 'ada.slm');
end;

procedure TTestCloudSession.TestOpenTooManyFiles;
const
  PER_LAYOUT = 100;
  LAYOUTS = 4;
var
  Opened: TCloudOpened;
  Text: string;
  Layout, Index: integer;
begin
  // Each names the next and a hundred patterns, which no layout does
  for Layout := 1 to LAYOUTS do
  begin
    Text := Format('{"sources": [{"pattern": "l%d.slayout"}', [Layout + 1]);
    for Index := 2 to PER_LAYOUT do
      Text := Text + Format(', {"pattern": "p%d-%d.sloper"}', [Layout, Index]);
    FServer.Write(Format('l%d.slayout', [Layout]), Text + ']}');
  end;
  CheckAnswer('Refused', haRefused, FSession.Open('l1.slayout', Opened, FMessage));
  AssertEquals('Nothing given', '', Opened.Text + Opened.Document.LocalFile);
  AssertFalse('Nothing kept', IsThere);
end;

procedure TTestCloudSession.TestLookAtGivesUp;
const
  THERE = 110;
var
  Place: TCloudPlace;
  Index: integer;
begin
  FServer.Write('ada.slm', 'other');
  for Index := 2 to THERE do
    FServer.Write(Format('ada%d.slm', [Index]), 'other');
  CheckAnswer('No free name', haRefused, FSession.LookAt('ada.slm', 'mine', Place, FMessage));
end;

initialization
  RegisterTest(TTestWorkingCopies);
  RegisterTest(TTestCloudSession);
  RegisterTest(TTestCloudWorker);
end.
