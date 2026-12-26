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

// Tests of a host's storage API as the desktop apps use it, against a server
// standing in for a real one: listing, reading and saving, each refusal, and
// answers no host should give.
unit Sloper.Tests.Storage;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Net.Host, Sloper.Net.Storage, Sloper.Tests.TestCase, Sloper.Tests.StandInStorage;

type
  TTestStorage = class(TOSTestCase)
  private
    FServer: TStandInStorage;
    FClient: TStorageClient;
    FMessage: string;
    procedure CheckAnswer(const Msg: string; Expected, Actual: THostAnswer);
    procedure CheckRead(const Path, ExpectedText, ExpectedVersion: string);
    // The version saved
    function Save(const Path, Text, BaseVersion: string): string;
    procedure CheckNotSaved(const Msg: string; Expected: THostAnswer; const Path, BaseVersion: string; Unsure: boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPaths;
    procedure TestFileLimits;
    procedure TestManagePage;
    procedure TestList;
    procedure TestListMissingFolder;
    procedure TestListLeavesOutBadNames;
    procedure TestRead;
    procedure TestReadEscapedText;
    procedure TestReadMissing;
    procedure TestReadRefusedBeforeAsking;
    procedure TestReadTooLarge;
    procedure TestSaveNew;
    procedure TestSaveAgain;
    procedure TestSaveLargeFile;
    procedure TestSaveNewWhereOneIs;
    procedure TestSaveChangedElsewhere;
    procedure TestSavePutsBack;
    procedure TestSaveFolderGone;
    procedure TestSaveRefusedByTheHost;
    procedure TestSaveAnswerLost;
    procedure TestSaveUnsureAnswers;
    procedure TestSignedOut;
    procedure TestNotOffered;
    procedure TestNotReached;
    procedure TestBadAnswers;
    procedure TestRedirectGetsNoKey;
    procedure TestAbort;
  end;

implementation

uses
  Sloper.Core.FileInfo, Sloper.Core.FileLimits, Sloper.Tests.StandInHost;

const
  SHIRT = 'mine/été & co/shirt.sloper';
  SHIRT_TEXT = '{"name": "Été \"1\" 😀",' + #10#9 + '"path": "a\\b"}' + #10;
  ABORT_AFTER_MS = 200;
  // Well under the client's own timeouts
  SOON_MS = 5000;

type
  TAbortThread = class(TThread)
  private
    FClient: THostClient;
  protected
    procedure Execute; override;
  public
    constructor Create(AClient: THostClient);
  end;

constructor TAbortThread.Create(AClient: THostClient);
begin
  FClient := AClient;
  inherited Create(False);
end;

procedure TAbortThread.Execute;
begin
  Sleep(ABORT_AFTER_MS);
  FClient.Abort;
end;

procedure TTestStorage.SetUp;
var
  Finder: THostClient;
  Info: THostInfo;
begin
  inherited SetUp;
  FServer := TStandInStorage.Create;
  FServer.Key := STAND_IN_KEY;
  Finder := THostClient.Create;
  try
    CheckAnswer('Found', haDone, Finder.Find(FServer.Address, Info, FMessage));
  finally
    FreeAndNil(Finder);
  end;
  FClient := TStorageClient.Create(Info, STAND_IN_KEY);
end;

procedure TTestStorage.TearDown;
begin
  FreeAndNil(FClient);
  FreeAndNil(FServer);
  inherited TearDown;
end;

// The key is in no message, whatever the answer
procedure TTestStorage.CheckAnswer(const Msg: string; Expected, Actual: THostAnswer);
var
  ExpectedName, ActualName: string;
begin
  WriteStr(ExpectedName, Expected);
  WriteStr(ActualName, Actual);
  AssertEquals(Msg + ': ' + FMessage, ExpectedName, ActualName);
  AssertEquals(Msg + ': a message unless done or stopped', not (Expected in [haDone, haAborted]), FMessage <> '');
  AssertEquals(Msg + ': no key in the message', 0, Pos(STAND_IN_KEY, FMessage));
  AssertEquals(Msg + ': the host alone, not the address asked', 0, Pos('/storage/', FMessage));
end;

procedure TTestStorage.CheckRead(const Path, ExpectedText, ExpectedVersion: string);
var
  Text, Version: string;
begin
  CheckAnswer(Path, haDone, FClient.Get(Path, Text, Version, FMessage));
  AssertTrue(Path + ': the text byte for byte', Text = ExpectedText);
  AssertEquals(Path, ExpectedVersion, Version);
end;

function TTestStorage.Save(const Path, Text, BaseVersion: string): string;
var
  Saved: TStorageSave;
begin
  CheckAnswer(Path, haDone, FClient.Put(Path, Text, BaseVersion, Saved, FMessage));
  AssertTrue('Version', Saved.Version <> '');
  AssertFalse('Restored', Saved.Restored);
  AssertFalse('Sure', Saved.Unsure);
  Result := Saved.Version;
end;

procedure TTestStorage.CheckNotSaved(const Msg: string; Expected: THostAnswer; const Path, BaseVersion: string; Unsure: boolean);
var
  Saved: TStorageSave;
begin
  CheckAnswer(Msg, Expected, FClient.Put(Path, '{"mine": 1}', BaseVersion, Saved, FMessage));
  AssertEquals(Msg + ': version', '', Saved.Version);
  AssertFalse(Msg + ': restored', Saved.Restored);
  AssertEquals(Msg + ': unsure', Unsure, Saved.Unsure);
end;

procedure TTestStorage.TestPaths;
const
  GOOD: array[0..4] of string = ('a', 'shirt.sloper', 'a/b/c.slm', 'été/a b', '.hidden/..a');
  BAD: array[0..14] of string = ('', '/', '/a', 'a/', 'a//b', '.', '..', '../a', 'a/../b', 'a/..', 'a/./b', 'a\b', 'C:a',
    'a'#10'b', 'a'#127);
var
  Path: string;
begin
  for Path in GOOD do
    AssertTrue(Path, IsStoragePath(Path));
  for Path in BAD do
    AssertFalse('"' + Path + '"', IsStoragePath(Path));
  AssertFalse('With a null', IsStoragePath('a'#0'b'));
  AssertTrue('Longest', IsStoragePath(StringOfChar('a', FILE_PATH_MAX_LENGTH)));
  AssertFalse('Too long', IsStoragePath(StringOfChar('a', FILE_PATH_MAX_LENGTH + 1)));
end;

// The client has a table of its own, which must not fall behind
procedure TTestStorage.TestFileLimits;
const
  OPENED: array[0..3] of string = ('.sloper', '.slm', '.slayout', '.sdrape');
var
  Info: TFileFormatInfo;
  Extension, KindName: string;
  MaxBytes, Matched: integer;
begin
  Matched := 0;
  for Extension in OPENED do
    for Info in FileFormatInfos do
      if Info.Extension = Extension then
      begin
        Inc(Matched);
        AssertTrue(Extension, StorageFileLimit('My FILE' + UpperCase(Extension), MaxBytes, KindName));
        AssertEquals(Extension, Info.MaxBytes, MaxBytes);
        AssertEquals(Extension, Info.KindName, KindName);
      end;
  AssertEquals('Each is a format', Length(OPENED), Matched);
  AssertFalse('Fit view', StorageFileLimit('a.fitview.json', MaxBytes, KindName));
  AssertFalse('No extension', StorageFileLimit('sloper', MaxBytes, KindName));
end;

procedure TTestStorage.TestManagePage;

  function ManageUrl(const Member: string): string;
  var
    Info: THostInfo;
  begin
    FServer.Discovery := '{"name": "Files", "api": "/storage/", "authorize": "/a", "token": "/t", "revoke": "/r"' + Member + '}';
    CheckAnswer(Member, haDone, FClient.Find(FServer.Address, Info, FMessage));
    Result := Info.ManageUrl;
  end;

begin
  AssertEquals('On the host', FServer.Address + '/files/', ManageUrl(', "manage": "/files/"'));
  AssertEquals('None', '', ManageUrl(''));
  AssertEquals('Elsewhere', '', ManageUrl(', "manage": "https://other.example/files/"'));
  AssertEquals('A query', '', ManageUrl(', "manage": "/files/?a=b"'));
  AssertEquals('No text', '', ManageUrl(', "manage": 1'));
end;

procedure TTestStorage.TestList;
var
  Listing: TStorageListing;
  Version: string;
begin
  CheckAnswer('Empty', haDone, FClient.List('', Listing, FMessage));
  AssertEquals('Nothing there', 0, Length(Listing.Folders) + Length(Listing.Files));
  Version := FServer.Write(SHIRT, '{}');
  FServer.Write('top.slm', '{}');
  CheckAnswer('Top', haDone, FClient.List('', Listing, FMessage));
  AssertEquals('One folder', 1, Length(Listing.Folders));
  AssertEquals('Folder', 'mine', Listing.Folders[0]);
  AssertEquals('One file', 1, Length(Listing.Files));
  AssertEquals('File', 'top.slm', Listing.Files[0].Path);
  CheckAnswer('Folder', haDone, FClient.List('mine/été & co', Listing, FMessage));
  AssertEquals('No folders', 0, Length(Listing.Folders));
  AssertEquals('One file there', 1, Length(Listing.Files));
  AssertEquals('Name', 'shirt.sloper', Listing.Files[0].Name);
  AssertEquals('Path', SHIRT, Listing.Files[0].Path);
  AssertEquals('Version', Version, Listing.Files[0].Version);
end;

procedure TTestStorage.TestListMissingFolder;
var
  Listing: TStorageListing;
begin
  FServer.RemoveFolder('gone');
  CheckAnswer('Gone', haMissing, FClient.List('gone', Listing, FMessage));
  AssertEquals('gone is not in Stand-in Files', FMessage);
end;

procedure TTestStorage.TestListLeavesOutBadNames;
var
  Listing: TStorageListing;
begin
  FServer.Force(200, '{"folders": ["good", "..", "", "a/b", "/etc", "C:", 1, null], "files": [' +
    '{"name": "a.sloper", "path": "mine/a.sloper", "version": "1"},' +
    '{"name": "b.sloper", "path": "mine/other.sloper", "version": "1"},' +
    '{"name": "b.sloper", "path": "../b.sloper", "version": "1"},' +
    '{"name": "../b.sloper", "path": "mine/../b.sloper", "version": "1"},' +
    '{"name": "..", "path": "mine/..", "version": "1"},' +
    '{"name": "a\\b.sloper", "path": "mine/a\\b.sloper", "version": "1"},' +
    '{"name": "b\u000a.sloper", "path": "mine/b\u000a.sloper", "version": "1"},' +
    '{"name": "b.sloper", "path": "mine/b.sloper", "version": ""},' +
    '{"name": "b.sloper", "path": "mine/b.sloper"}, "b.sloper", null]}');
  CheckAnswer('Listed', haDone, FClient.List('mine', Listing, FMessage));
  AssertEquals('Folders', 1, Length(Listing.Folders));
  AssertEquals('Folder', 'good', Listing.Folders[0]);
  AssertEquals('Files', 1, Length(Listing.Files));
  AssertEquals('File', 'mine/a.sloper', Listing.Files[0].Path);
end;

procedure TTestStorage.TestRead;
var
  Version: string;
begin
  Version := FServer.Write(SHIRT, SHIRT_TEXT);
  CheckRead(SHIRT, SHIRT_TEXT, Version);
  AssertTrue('The key is in the header', Pos('Authorization: Bearer ' + STAND_IN_KEY, FServer.Requests) > 0);
  AssertEquals('No cookies', 0, Pos('cookie:', LowerCase(FServer.Requests)));
end;

// A host may write any character as \uXXXX, those past \uFFFF as two
procedure TTestStorage.TestReadEscapedText;
begin
  FServer.Force(200, '{"version": "1", "text": "\u00e9\u4e2d\ud83d\ude00\u003c\/\r\n"}');
  CheckRead('a.sloper', 'é中😀</'#13#10, '1');
end;

procedure TTestStorage.TestReadMissing;
var
  Text, Version: string;
begin
  CheckAnswer('Missing', haMissing, FClient.Get('mine/a.slm', Text, Version, FMessage));
  AssertEquals('mine/a.slm is not in Stand-in Files', FMessage);
end;

procedure TTestStorage.TestReadRefusedBeforeAsking;
var
  Text, Version: string;
  Listing: TStorageListing;
  Asked: integer;
begin
  Asked := FServer.RequestCount;
  CheckAnswer('Path', haRefused, FClient.Get('../a.sloper', Text, Version, FMessage));
  CheckAnswer('Kind', haRefused, FClient.Get('a.exe', Text, Version, FMessage));
  CheckAnswer('Folder', haRefused, FClient.List('a/../..', Listing, FMessage));
  CheckNotSaved('Save', haRefused, '/a.sloper', '', False);
  AssertEquals('Nothing asked', Asked, FServer.RequestCount);
end;

procedure TTestStorage.TestReadTooLarge;
var
  Text, Version: string;
begin
  // Over the measurements' limit, within the answer's
  FServer.Write('a.slm', StringOfChar(' ', MEASUREMENTS_MAX_BYTES + 1));
  CheckAnswer('Too large', haRefused, FClient.Get('a.slm', Text, Version, FMessage));
  AssertTrue('Said so', Pos('the most a measurement file can be is', FMessage) > 0);
  AssertEquals('Nothing given', '', Text + Version);
  // Far more than the connection's buffers take once the client hangs up
  FServer.Write('a.slm', StringOfChar(' ', 8 * MEASUREMENTS_MAX_BYTES));
  CheckAnswer('Stopped as it arrives', haRefused, FClient.Get('a.slm', Text, Version, FMessage));
  AssertEquals('Nothing given', '', Text + Version);
  // At the limit is allowed
  FServer.Write('a.slm', StringOfChar(' ', MEASUREMENTS_MAX_BYTES));
  CheckAnswer('At the limit', haDone, FClient.Get('a.slm', Text, Version, FMessage));
end;

procedure TTestStorage.TestSaveNew;
var
  Version: string;
begin
  Version := Save(SHIRT, SHIRT_TEXT, '');
  AssertTrue('Kept byte for byte', FServer.TextOf(SHIRT) = SHIRT_TEXT);
  CheckRead(SHIRT, SHIRT_TEXT, Version);
end;

procedure TTestStorage.TestSaveAgain;
var
  First, Second: string;
begin
  First := Save('a.sloper', '{"a": 1}', '');
  Second := Save('a.sloper', '{"a": 2}', First);
  AssertTrue('A new version', First <> Second);
  AssertEquals('Kept', '{"a": 2}', FServer.TextOf('a.sloper'));
  Save('a.sloper', '{"a": 3}', Second);
end;

// Mostly quotes and line ends, as a real file is, each of which JSON escapes
procedure TTestStorage.TestSaveLargeFile;
const
  LINE = '  "A", "B",'#10;
  // Well past one read of the connection, and quick with the leak check, which
  // slows each of the escapes
  Lines = 30000;
var
  Text, Version: string;
  Index: integer;
begin
  SetLength(Text, Length(LINE) * Lines);
  for Index := 0 to Lines - 1 do
    Move(LINE[1], Text[Index * Length(LINE) + 1], Length(LINE));
  Text := '{"list": [' + Text + '"end"]}';
  Version := Save('a.sloper', Text, '');
  CheckRead('a.sloper', Text, Version);
end;

procedure TTestStorage.TestSaveNewWhereOneIs;
begin
  FServer.Write('a.sloper', '{"theirs": 1}');
  CheckNotSaved('Taken', haExists, 'a.sloper', '', False);
  AssertEquals('Theirs is kept', '{"theirs": 1}', FServer.TextOf('a.sloper'));
end;

procedure TTestStorage.TestSaveChangedElsewhere;
var
  Version: string;
begin
  Version := Save('a.sloper', '{}', '');
  FServer.Write('a.sloper', '{"theirs": 1}');
  CheckNotSaved('Changed', haChanged, 'a.sloper', Version, False);
  AssertEquals('Theirs is kept', '{"theirs": 1}', FServer.TextOf('a.sloper'));
end;

procedure TTestStorage.TestSavePutsBack;
var
  Version: string;
  Saved: TStorageSave;
begin
  Version := Save('mine/a.sloper', '{}', '');
  FServer.Remove('mine/a.sloper');
  CheckAnswer('Put back', haDone, FClient.Put('mine/a.sloper', '{"a": 1}', Version, Saved, FMessage));
  AssertTrue('Said so', Saved.Restored);
  AssertEquals('There again', '{"a": 1}', FServer.TextOf('mine/a.sloper'));
end;

procedure TTestStorage.TestSaveFolderGone;
var
  Version: string;
begin
  Version := Save('mine/a.sloper', '{}', '');
  FServer.RemoveFolder('mine');
  CheckNotSaved('Gone', haFolderGone, 'mine/a.sloper', Version, False);
  AssertEquals('Not put back', '', FServer.TextOf('mine/a.sloper'));
end;

procedure TTestStorage.TestSaveRefusedByTheHost;
begin
  FServer.Force(403, '{"error": "quota", "message": "Your storage\nis full"}');
  CheckNotSaved('Quota', haRefused, 'a.sloper', '', False);
  AssertTrue('Its own message, on a line', FMessage.EndsWith('Your storage is full'));
  FServer.Force(422, '{"error": "invalid", "message": "Not a pattern", "problems": ["x"]}');
  CheckNotSaved('Invalid', haRefused, 'a.sloper', '', False);
  AssertTrue('Its own message', FMessage.EndsWith('Not a pattern'));
  // As from a proxy, whose page is no JSON
  FServer.Force(413, '<html>');
  CheckNotSaved('Too large', haRefused, 'a.sloper', '', False);
  AssertTrue('The status', Pos('413', FMessage) > 0);
end;

procedure TTestStorage.TestSaveAnswerLost;
begin
  FServer.LoseAnswer := True;
  CheckNotSaved('Lost', haNotReached, 'a.sloper', '', True);
  AssertEquals('Yet it was saved', '{"mine": 1}', FServer.TextOf('a.sloper'));
end;

procedure TTestStorage.TestSaveUnsureAnswers;
begin
  FServer.Force(504, '<html>');
  CheckNotSaved('A proxy gave up', haRefused, 'a.sloper', '', True);
  FServer.Force(200, '{"path": "a.slo');
  CheckNotSaved('Cut short', haRefused, 'a.sloper', '', True);
  FServer.Force(200, '{"version": ""}');
  CheckNotSaved('No version', haRefused, 'a.sloper', '', True);
end;

procedure TTestStorage.TestSignedOut;
var
  Listing: TStorageListing;
  Text, Version: string;
begin
  // Revoked on the host's own pages
  FServer.Key := '';
  CheckAnswer('List', haSignedOut, FClient.List('', Listing, FMessage));
  CheckAnswer('Read', haSignedOut, FClient.Get('a.sloper', Text, Version, FMessage));
  CheckNotSaved('Save', haSignedOut, 'a.sloper', '', False);
end;

procedure TTestStorage.TestNotOffered;
var
  Listing: TStorageListing;
begin
  FServer.NotOffered := True;
  CheckAnswer('List', haNotOffered, FClient.List('', Listing, FMessage));
  AssertEquals('The host''s own message', STAND_IN_MESSAGE, FMessage);
  CheckNotSaved('Save', haNotOffered, 'a.sloper', '', False);
end;

// Told from missing, so a file is never taken as gone when offline
procedure TTestStorage.TestNotReached;
var
  Listing: TStorageListing;
  Text, Version: string;
begin
  FreeAndNil(FServer);
  CheckAnswer('List', haNotReached, FClient.List('', Listing, FMessage));
  CheckAnswer('Read', haNotReached, FClient.Get('a.sloper', Text, Version, FMessage));
  CheckNotSaved('Save', haNotReached, 'a.sloper', '', True);
end;

procedure TTestStorage.TestBadAnswers;
const
  ANSWERS: array[0..5] of string = ('', 'not JSON', '[]', '{}', '{"folders": {}, "files": 1, "text": 1, "version": "1"}',
    '{"folders": [], "text": "a", "version": ""}');
var
  Listing: TStorageListing;
  Answer, Text, Version: string;
begin
  for Answer in ANSWERS do
  begin
    FServer.Force(200, Answer);
    CheckAnswer('List ' + Answer, haRefused, FClient.List('', Listing, FMessage));
    CheckAnswer('Read ' + Answer, haRefused, FClient.Get('a.sloper', Text, Version, FMessage));
    AssertEquals('Nothing given', '', Text + Version);
  end;
  FServer.Force(500, '');
  CheckAnswer('In trouble', haRefused, FClient.List('', Listing, FMessage));
end;

procedure TTestStorage.TestRedirectGetsNoKey;
var
  Other: TStandInStorage;
  Listing: TStorageListing;
  Text, Version: string;
begin
  Other := TStandInStorage.Create;
  try
    FServer.MovedTo := Other.Address;
    CheckAnswer('List', haRefused, FClient.List('', Listing, FMessage));
    CheckAnswer('Read', haRefused, FClient.Get('a.sloper', Text, Version, FMessage));
    CheckNotSaved('Save', haRefused, 'a.sloper', '', False);
    AssertEquals('The other host was never asked', 0, Other.RequestCount);
  finally
    FreeAndNil(Other);
  end;
end;

procedure TTestStorage.TestAbort;
var
  Aborter: TAbortThread;
  Started: QWord;
begin
  FServer.Stall := True;
  Started := GetTickCount64;
  Aborter := TAbortThread.Create(FClient);
  try
    CheckNotSaved('Stopped', haAborted, 'a.sloper', '', True);
  finally
    Aborter.WaitFor;
    FreeAndNil(Aborter);
  end;
  AssertTrue('At once', GetTickCount64 - Started < SOON_MS);
  FServer.Stall := False;
  CheckNotSaved('Until reset', haAborted, 'a.sloper', '', True);
  FClient.Reset;
  Save('b.sloper', '{}', '');
end;

initialization
  RegisterTest(TTestStorage);
end.
