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

unit Sloper.Tests.RecentFiles;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.RecentFiles;

type
  TTestRecentFiles = class(TOSTestCase)
  private
    FRecent: TRecentFiles;
    FFolder: string;
    function StoreFile: string;
    function Path(const Name: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEmptyAtFirst;
    procedure TestAddPutsNewestFirst;
    procedure TestAddAgainMovesToFront;
    procedure TestListIsCapped;
    procedure TestRelativeNameIsExpanded;
    procedure TestRemove;
    procedure TestListsAreSeparate;
    procedure TestTextRoundTrip;
    procedure TestBrokenTextIsEmpty;
    procedure TestWrongFormatIsRefused;
    procedure TestNewerVersionIsFlagged;
    procedure TestMissingFileIsEmpty;
    procedure TestRememberCreatesFolderAndFile;
    procedure TestRememberKeepsOtherApps;
    procedure TestForgetAndClear;
    procedure TestRememberLeavesNewerVersionAlone;
    procedure TestRememberReplacesBrokenFile;
    procedure TestPortableFilesFollowTheDrive;
    procedure TestCloudRoundTrip;
    procedure TestCloudFilesApart;
    procedure TestBadCloudFilesLeftOut;
    procedure TestCaptions;
  end;

implementation

uses
  Sloper.Core.JSON;

procedure TTestRecentFiles.SetUp;
begin
  FRecent := TRecentFiles.Create;
  FFolder := ConcatPaths([GetTempDir, 'opensloper-recent-test-' + IntToStr(GetProcessID)]);
end;

procedure TTestRecentFiles.TearDown;
begin
  FreeAndNil(FRecent);
  DeleteFile(StoreFile);
  RemoveDir(FFolder);
end;

function TTestRecentFiles.StoreFile: string;
begin
  Result := ConcatPaths([FFolder, 'recent-files.json']);
end;

function TTestRecentFiles.Path(const Name: string): string;
begin
  Result := ConcatPaths([GetTempDir, Name]);
end;

procedure TTestRecentFiles.TestEmptyAtFirst;
begin
  AssertEquals(0, Length(FRecent.Files[rlPatterns]));
  AssertEquals(0, Length(FRecent.Files[rlMeasurements]));
  AssertEquals(0, Length(FRecent.Files[rlLayouts]));
end;

procedure TTestRecentFiles.TestAddPutsNewestFirst;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  FRecent.Add(rlPatterns, RecentFileHere(Path('b.sloper')));
  AssertEquals(2, Length(FRecent.Files[rlPatterns]));
  AssertEquals(Path('b.sloper'), FRecent.Files[rlPatterns][0].Path);
  AssertEquals(Path('a.sloper'), FRecent.Files[rlPatterns][1].Path);
end;

procedure TTestRecentFiles.TestAddAgainMovesToFront;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  FRecent.Add(rlPatterns, RecentFileHere(Path('b.sloper')));
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  AssertEquals('no repeat', 2, Length(FRecent.Files[rlPatterns]));
  AssertEquals(Path('a.sloper'), FRecent.Files[rlPatterns][0].Path);
end;

procedure TTestRecentFiles.TestListIsCapped;
var
  Index: integer;
begin
  for Index := 1 to MAX_RECENT_FILES + 3 do
    FRecent.Add(rlLayouts, RecentFileHere(Path(Format('%d.layout', [Index]))));
  AssertEquals(MAX_RECENT_FILES, Length(FRecent.Files[rlLayouts]));
  AssertEquals('newest kept', Path(Format('%d.layout', [MAX_RECENT_FILES + 3])), FRecent.Files[rlLayouts][0].Path);
end;

procedure TTestRecentFiles.TestRelativeNameIsExpanded;
begin
  FRecent.Add(rlPatterns, RecentFileHere('shirt.sloper'));
  AssertEquals(ExpandFileName('shirt.sloper'), FRecent.Files[rlPatterns][0].Path);
end;

procedure TTestRecentFiles.TestRemove;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  FRecent.Add(rlPatterns, RecentFileHere(Path('b.sloper')));
  FRecent.Remove(rlPatterns, RecentFileHere(Path('a.sloper')));
  AssertEquals(1, Length(FRecent.Files[rlPatterns]));
  AssertEquals(Path('b.sloper'), FRecent.Files[rlPatterns][0].Path);
end;

procedure TTestRecentFiles.TestListsAreSeparate;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  FRecent.Add(rlMeasurements, RecentFileHere(Path('me.osm')));
  AssertEquals(1, Length(FRecent.Files[rlPatterns]));
  AssertEquals(1, Length(FRecent.Files[rlMeasurements]));
  AssertEquals(0, Length(FRecent.Files[rlLayouts]));
end;

procedure TTestRecentFiles.TestTextRoundTrip;
var
  Other: TRecentFiles;
  Err: string;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  FRecent.Add(rlPatterns, RecentFileHere(Path('b.sloper')));
  FRecent.Add(rlLayouts, RecentFileHere(Path('c.layout')));
  Other := TRecentFiles.Create;
  try
    AssertTrue(Err, Other.LoadFromText(FRecent.SaveToText, Err));
    AssertEquals(2, Length(Other.Files[rlPatterns]));
    AssertEquals('order kept', Path('b.sloper'), Other.Files[rlPatterns][0].Path);
    AssertEquals(Path('a.sloper'), Other.Files[rlPatterns][1].Path);
    AssertEquals(Path('c.layout'), Other.Files[rlLayouts][0].Path);
    AssertEquals(0, Length(Other.Files[rlMeasurements]));
  finally
    FreeAndNil(Other);
  end;
end;

procedure TTestRecentFiles.TestBrokenTextIsEmpty;
var
  Err: string;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  AssertFalse(FRecent.LoadFromText('{ not json', Err));
  AssertTrue('reports why', Err <> '');
  AssertEquals(0, Length(FRecent.Files[rlPatterns]));
end;

procedure TTestRecentFiles.TestWrongFormatIsRefused;
var
  Err: string;
begin
  AssertFalse(FRecent.LoadFromText('{"format": "opensloper-settings", "version": 1, "design": ["/a.sloper"]}', Err));
  AssertEquals(0, Length(FRecent.Files[rlPatterns]));
  AssertFalse('not newer', FRecent.NewerVersion);
end;

procedure TTestRecentFiles.TestNewerVersionIsFlagged;
var
  Err: string;
begin
  AssertFalse(FRecent.LoadFromText('{"format": "opensloper-recent-files", "version": 999, "design": ["/a.sloper"]}', Err));
  AssertTrue(FRecent.NewerVersion);
  AssertEquals(0, Length(FRecent.Files[rlPatterns]));
end;

procedure TTestRecentFiles.TestMissingFileIsEmpty;
var
  Err: string;
begin
  AssertTrue('a first run is not an error', FRecent.LoadFromFile(StoreFile, Err));
  AssertEquals(0, Length(FRecent.Files[rlPatterns]));
end;

procedure TTestRecentFiles.TestRememberCreatesFolderAndFile;
var
  Files: TRecentFileArray;
begin
  RememberRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('a.sloper')));
  AssertTrue('file written', FileExists(StoreFile));
  Files := ReadRecentFiles(StoreFile, rlPatterns);
  AssertEquals(1, Length(Files));
  AssertEquals(Path('a.sloper'), Files[0].Path);
end;

procedure TTestRecentFiles.TestRememberKeepsOtherApps;
begin
  RememberRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('a.sloper')));
  RememberRecentFile(StoreFile, rlMeasurements, RecentFileHere(Path('me.osm')));
  RememberRecentFile(StoreFile, rlLayouts, RecentFileHere(Path('c.layout')));
  AssertEquals(Path('a.sloper'), ReadRecentFiles(StoreFile, rlPatterns)[0].Path);
  AssertEquals(Path('me.osm'), ReadRecentFiles(StoreFile, rlMeasurements)[0].Path);
  AssertEquals(Path('c.layout'), ReadRecentFiles(StoreFile, rlLayouts)[0].Path);
end;

procedure TTestRecentFiles.TestForgetAndClear;
begin
  RememberRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('a.sloper')));
  RememberRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('b.sloper')));
  RememberRecentFile(StoreFile, rlLayouts, RecentFileHere(Path('c.layout')));
  ForgetRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('b.sloper')));
  AssertEquals(1, Length(ReadRecentFiles(StoreFile, rlPatterns)));
  ClearRecentFiles(StoreFile, rlPatterns);
  AssertEquals(0, Length(ReadRecentFiles(StoreFile, rlPatterns)));
  AssertEquals('other list kept', 1, Length(ReadRecentFiles(StoreFile, rlLayouts)));
end;

procedure TTestRecentFiles.TestRememberLeavesNewerVersionAlone;
var
  Newer, Text, Err: string;
begin
  Newer := '{"format": "opensloper-recent-files", "version": 999}';
  ForceDirectories(FFolder);
  AssertTrue(Err, WriteTextFile(StoreFile, Newer, Err));
  RememberRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('a.sloper')));
  AssertTrue(Err, ReadTextFile(StoreFile, Text, Err));
  AssertEquals(Newer, Text);
end;

procedure TTestRecentFiles.TestRememberReplacesBrokenFile;
var
  Err: string;
begin
  ForceDirectories(FFolder);
  AssertTrue(Err, WriteTextFile(StoreFile, '{ not json', Err));
  RememberRecentFile(StoreFile, rlPatterns, RecentFileHere(Path('a.sloper')));
  AssertEquals(1, Length(ReadRecentFiles(StoreFile, rlPatterns)));
end;

// A portable install's files are kept relative to its folder, so they are
// found when the drive comes back at another place; others keep their path
procedure TTestRecentFiles.TestPortableFilesFollowTheDrive;
var
  Stick, Moved, Inside, Outside, Text, Err: string;
  Again: TRecentFiles;
begin
  Stick := Path('stick');
  Moved := Path('moved');
  Inside := ConcatPaths([Stick, 'documents', 'a.sloper']);
  Outside := Path('b.sloper');
  FRecent.Base := Stick;
  FRecent.Add(rlPatterns, RecentFileHere(Outside));
  FRecent.Add(rlPatterns, RecentFileHere(Inside));
  Text := FRecent.SaveToText;
  AssertTrue('relative, with / between folders', Pos('"documents/a.sloper"', Text) > 0);
  Again := TRecentFiles.Create;
  try
    Again.Base := Moved;
    AssertTrue(Err, Again.LoadFromText(Text, Err));
    AssertEquals('inside, at its new place', ConcatPaths([Moved, 'documents', 'a.sloper']), Again.Files[rlPatterns][0].Path);
    AssertEquals('outside, as it was', Outside, Again.Files[rlPatterns][1].Path);
  finally
    FreeAndNil(Again);
  end;
end;

function CloudFile(const User, Path: string): TRecentFile;
begin
  Result.Host := 'https://example.com';
  Result.User := User;
  Result.Path := Path;
  Result.Storage := 'Ada''s Files';
end;

procedure TTestRecentFiles.TestCloudRoundTrip;
var
  Text, Err: string;
begin
  // A portable install keeps its own files relative to it, but not these
  FRecent.Base := Path('stick');
  FRecent.Add(rlDrapes, RecentFileHere(Path('a.sdrape')));
  FRecent.Add(rlDrapes, CloudFile('ada', 'mine/a.sdrape'));
  Text := FRecent.SaveToText;
  AssertTrue(Err, FRecent.LoadFromText(Text, Err));
  AssertEquals(2, Length(FRecent.Files[rlDrapes]));
  AssertEquals('mine/a.sdrape', FRecent.Files[rlDrapes][0].Path);
  AssertEquals('https://example.com', FRecent.Files[rlDrapes][0].Host);
  AssertEquals('ada', FRecent.Files[rlDrapes][0].User);
  AssertEquals('Ada''s Files', FRecent.Files[rlDrapes][0].Storage);
  AssertEquals('this computer''s', '', FRecent.Files[rlDrapes][1].Host);
  AssertEquals('stable', Text, FRecent.SaveToText);
end;

procedure TTestRecentFiles.TestCloudFilesApart;
begin
  FRecent.Add(rlPatterns, CloudFile('ada', 'a.sloper'));
  FRecent.Add(rlPatterns, CloudFile('ben', 'a.sloper'));
  FRecent.Add(rlPatterns, RecentFileHere('a.sloper'));
  FRecent.Add(rlPatterns, CloudFile('ada', 'a.sloper'));
  AssertEquals('another user''s, and this computer''s', 3, Length(FRecent.Files[rlPatterns]));
  AssertEquals('moved to the front', 'ada', FRecent.Files[rlPatterns][0].User);
  FRecent.Remove(rlPatterns, CloudFile('ada', 'a.sloper'));
  AssertEquals(2, Length(FRecent.Files[rlPatterns]));
  AssertEquals('', FRecent.Files[rlPatterns][0].Host);
end;

procedure TTestRecentFiles.TestBadCloudFilesLeftOut;
var
  Err: string;
begin
  AssertTrue(Err, FRecent.LoadFromText('{"format": "opensloper-recent-files", "version": 1, "design": [5, null, {}, ' +
    '{"host": "https://example.com", "user": "ada", "path": 3, "storage": "x"}, ' +
    '{"host": "", "user": "ada", "path": "a.sloper", "storage": "x"}]}', Err));
  AssertEquals(0, Length(FRecent.Files[rlPatterns]));
end;

procedure TTestRecentFiles.TestCaptions;
begin
  FRecent.Add(rlPatterns, RecentFileHere(Path('a.sloper')));
  FRecent.Add(rlPatterns, CloudFile('ada', 'mine/b.sloper'));
  AssertEquals('says where it is', 'b.sloper  (Ada''s Files)', RecentCaption(FRecent.Files[rlPatterns], 0));
  AssertEquals('alone', 'a.sloper', RecentCaption(FRecent.Files[rlPatterns], 1));
  FRecent.Add(rlPatterns, CloudFile('ada', 'mine/a.sloper'));
  AssertEquals('with its folder', 'a.sloper  (Ada''s Files/mine)', RecentCaption(FRecent.Files[rlPatterns], 0));
  AssertEquals('here too', Format('a.sloper  (%s)', [ExtractFileDir(Path('a.sloper'))]), RecentCaption(FRecent.Files[rlPatterns], 2));
end;

initialization
  RegisterTest(TTestRecentFiles);

end.
