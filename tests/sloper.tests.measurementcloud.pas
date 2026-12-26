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

// Tests of opening and saving a measurement file in cloud storage, against a
// stand-in storage server: changes made by the design app and on other
// computers are taken in, never overwritten.
unit Sloper.Tests.MeasurementCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, testregistry, Sloper.Document.MeasurementDocument, Sloper.Net.Host, Sloper.UI.DocumentCloud, Sloper.UI.MeasurementCloud,
  Sloper.Tests.DocumentCloud;

type
  TTestMeasurementCloud = class(TDocumentCloudTestCase)
  private
    FDocument: TMeasurementDocument;
    FCloud: TMeasurementCloud;
    procedure SetWaist(Value: integer);
    procedure AddHip;
    procedure CheckWaist(const Msg: string; Expected: integer);
    procedure OpenSet(Waist: integer);
    procedure Save(const Msg: string; Expected: THostAnswer = haDone);
    procedure Merge(const Msg: string; Expected: THostAnswer = haDone);
    // The file watch takes a change in when it reads the same twice
    function Watch: TMeasurementFileCheck;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOpenAndSave;
    procedure TestOpenUnreadable;
    procedure TestSaveNewFile;
    procedure TestSaveNothingAsked;
    procedure TestChangedWhileSaving;
    procedure TestMerge;
    procedure TestMergeConflict;
    procedure TestMergeNotReached;
    procedure TestMergeUnreadable;
    procedure TestNoMergeForAnotherPath;
    procedure TestSaveAfterAnotherWindow;
    procedure TestSaveBeforeWatch;
    procedure TestOpenCopy;
    procedure TestOpenCopyOfAnotherUser;
    procedure TestSaveAgainNotForAnother;
    procedure TestSaveHere;
    procedure TestSaveHereNotInCopies;
    procedure TestCleansAfterCrash;
  end;

implementation

uses
  Classes, Sloper.Core.JSON, Sloper.Core.Measurements, Sloper.Net.CloudFiles;

const
  SET_PATH = 'mine/ada.slm';

procedure TTestMeasurementCloud.SetUp;
begin
  inherited SetUp;
  FDocument := TMeasurementDocument.Create;
  FCloud := TMeasurementCloud.Create(FDocument);
  Connect(FCloud);
end;

procedure TTestMeasurementCloud.TearDown;
begin
  FreeAndNil(FCloud);
  FreeAndNil(FDocument);
  inherited TearDown;
end;

procedure TTestMeasurementCloud.SetWaist(Value: integer);
begin
  FDocument.SetValue(0, 0, Value);
end;

procedure TTestMeasurementCloud.AddHip;
begin
  AssertTrue(FMessage, FDocument.AddKnown('hip', '', FMessage));
end;

procedure TTestMeasurementCloud.CheckWaist(const Msg: string; Expected: integer);
var
  Measurements: TMeasurementSet;
begin
  Measurements := TMeasurementSet.Create;
  try
    AssertTrue(FMessage, Measurements.LoadFromText(FServer.TextOf(SET_PATH), FMessage));
    AssertEquals(Msg, Expected, Round(Measurements.Find('waist').Value));
  finally
    FreeAndNil(Measurements);
  end;
end;

procedure TTestMeasurementCloud.OpenSet(Waist: integer);
begin
  FServer.Write(SET_PATH, SetText(Waist));
  Open(SET_PATH);
end;

procedure TTestMeasurementCloud.Save(const Msg: string; Expected: THostAnswer);
begin
  AssertTrue(Msg, FCloud.Save);
  CheckEnd(Msg, Expected);
end;

procedure TTestMeasurementCloud.Merge(const Msg: string; Expected: THostAnswer);
begin
  AssertTrue(Msg, FCloud.Merge);
  CheckEnd(Msg, Expected);
end;

function TTestMeasurementCloud.Watch: TMeasurementFileCheck;
begin
  FDocument.CheckFile;
  Result := FDocument.CheckFile;
end;

procedure TTestMeasurementCloud.TestOpenAndSave;
begin
  OpenSet(700);
  AssertTrue('From the cloud', FCloud.IsOpen);
  AssertEquals(SET_PATH, FCloud.OpenPath);
  AssertFalse('Nothing to save', FDocument.Modified);
  SetWaist(710);
  Save('Saved');
  AssertFalse('Nothing more to save', FDocument.Modified);
  CheckWaist('There', 710);
  AssertEquals('The copy too', FServer.TextOf(SET_PATH), ReadFile(FDocument.FileName));
  AssertTrue('Not a change of the file', Watch = fcSame);
  SetWaist(720);
  Save('Again');
  CheckWaist('There again', 720);
  AssertTrue('Undo is kept', FDocument.CanUndo);
end;

procedure TTestMeasurementCloud.TestOpenUnreadable;
begin
  OpenSet(700);
  SetWaist(710);
  FServer.Write('mine/bad.slm', 'not a file');
  AssertTrue(FCloud.Open('mine/bad.slm'));
  CheckEnd('Not opened', haRefused);
  AssertEquals('The file before stays', SET_PATH, FCloud.OpenPath);
  AssertTrue('With its change', FDocument.Modified);
end;

procedure TTestMeasurementCloud.TestSaveNewFile;
begin
  SignIn;
  AddHip;
  AssertFalse('No home yet', FCloud.Save);
  SaveAs('New', SET_PATH);
  AssertTrue('Now there', FCloud.IsOpen and FEnded.Moved);
  AssertFalse('Saved', FDocument.Modified);
  FDocument.New;
  AddHip;
  SaveAs('Another over it', SET_PATH, haExists);
  AssertFalse('It stays a new one', FCloud.IsOpen);
  AssertFalse('Nothing to merge', FCloud.CanMerge);
end;

procedure TTestMeasurementCloud.TestSaveNothingAsked;
begin
  OpenSet(700);
  AssertFalse('The user can go on', FCloud.SaveAsks);
end;

procedure TTestMeasurementCloud.TestChangedWhileSaving;
begin
  OpenSet(700);
  SetWaist(710);
  AssertTrue(FCloud.Save);
  SetWaist(720);
  CheckEnd('Saved', haDone);
  CheckWaist('The first', 710);
  AssertTrue('The second is not', FDocument.Modified);
  Save('Then it is');
  CheckWaist('The second', 720);
end;

procedure TTestMeasurementCloud.TestMerge;
begin
  OpenSet(700);
  AddHip;
  FServer.Write(SET_PATH, SetText(800));
  Save('Changed elsewhere', haChanged);
  AssertTrue('Can be merged', FCloud.CanMerge);
  Merge('Merged');
  AssertEquals('Nothing to answer', 0, Length(FDocument.Conflicts));
  AssertTrue('Not saved yet', FDocument.Modified);
  Save('Saved');
  CheckWaist('Theirs', 800);
  AssertTrue('And this one', Pos('hip', FServer.TextOf(SET_PATH)) > 0);
end;

procedure TTestMeasurementCloud.TestMergeConflict;
begin
  OpenSet(700);
  SetWaist(710);
  FServer.Write(SET_PATH, SetText(800));
  Save('Changed elsewhere', haChanged);
  Merge('Read');
  AssertEquals('Asked', 'waist', string.Join(' ', FDocument.Conflicts));
  FDocument.ResolveConflicts([]);
  Save('Saved');
  CheckWaist('Kept', 710);
end;

procedure TTestMeasurementCloud.TestMergeNotReached;
begin
  OpenSet(700);
  SetWaist(710);
  FServer.Write(SET_PATH, SetText(800));
  Save('Changed elsewhere', haChanged);
  FServer.Force(503, '{}');
  AssertTrue(FCloud.Merge);
  Wait;
  AssertFalse('Not merged', FEnded.Answer = haDone);
  FServer.Force(0, '');
  AssertTrue('The change is kept', FDocument.Modified);
  AssertTrue(FCloud.SaveAgain);
  CheckEnd('Still the older version', haChanged);
  CheckWaist('Not overwritten', 800);
end;

procedure TTestMeasurementCloud.TestMergeUnreadable;
begin
  OpenSet(700);
  SetWaist(710);
  FServer.Write(SET_PATH, 'not a file');
  Save('Changed elsewhere', haChanged);
  Merge('Not taken in', haRefused);
  AssertTrue('With a reason', FEnded.Message <> '');
  Save('Nor overwritten', haChanged);
end;

procedure TTestMeasurementCloud.TestNoMergeForAnotherPath;
begin
  OpenSet(700);
  FServer.Write('mine/eve.slm', SetText(800));
  SaveAs('A name in use', 'mine/eve.slm', haExists);
  AssertFalse(FCloud.CanMerge);
end;

// The design app edits the file, which changes the cloud and the copy
procedure TTestMeasurementCloud.TestSaveAfterAnotherWindow;
var
  OtherDocument: TMeasurementDocument;
  Other: TMeasurementCloud;
begin
  OpenSet(700);
  OtherDocument := TMeasurementDocument.Create;
  Other := TMeasurementCloud.Create(OtherDocument);
  try
    Connect(Other);
    Open(SET_PATH);
    OtherDocument.SetValue(0, 0, 800);
    AssertTrue(Other.Save);
    CheckEnd('Saved there', haDone);
  finally
    FreeAndNil(Other);
    FreeAndNil(OtherDocument);
  end;
  Connect(FCloud);
  AddHip;
  AssertTrue('Seen by the watch', Watch = fcMerged);
  Save('On the new version');
  CheckWaist('Theirs', 800);
end;

// Saved before the watch has taken the copy's change in
procedure TTestMeasurementCloud.TestSaveBeforeWatch;
var
  Home: TCloudHome;
  Files: TCloudFiles;
  LocalFile: string;
begin
  OpenSet(700);
  SetWaist(710);
  Save('Saved');
  AssertTrue(FindCloudHome(FDocument.FileName, Home));
  Files := TCloudFiles.Create;
  try
    AssertTrue(Files.Write(Home, SetText(800), 'newer', LocalFile, FMessage));
  finally
    FreeAndNil(Files);
  end;
  FServer.Write(SET_PATH, SetText(800));
  SetWaist(720);
  Save('Not over it', haChanged);
  CheckWaist('Theirs', 800);
end;

// A copy that another app hands over
procedure TTestMeasurementCloud.TestOpenCopy;
var
  LocalFile: string;
begin
  OpenSet(700);
  LocalFile := FDocument.FileName;
  FDocument.New;
  FServer.Write(SET_PATH, SetText(800));
  AssertTrue(FCloud.OpenCopy(LocalFile));
  CheckEnd('Opened', haDone);
  AssertEquals('The newest', SetText(800), FDocument.SnapshotText);
  AssertEquals(SET_PATH, FCloud.OpenPath);
  AssertFalse('Not a copy', FCloud.OpenCopy(ConcatPaths([FFolder, 'ada.slm'])));
end;

procedure TTestMeasurementCloud.TestOpenCopyOfAnotherUser;
var
  Files: TCloudFiles;
  LocalFile: string;
begin
  FServer.Write(SET_PATH, SetText(700));
  Files := TCloudFiles.Create;
  try
    AssertTrue(FMessage, Files.Write(CloudHome('https://example.org', 'eve', SET_PATH), SetText(800), 'v', LocalFile, FMessage));
    AssertTrue(FCloud.OpenCopy(LocalFile));
    CheckEnd('Not ada''s in its place', haRefused);
    AssertTrue(FEnded.Message, Pos('eve', FEnded.Message) > 0);
    AssertEquals('Nothing opened', '', FDocument.FileName);
  finally
    FreeAndNil(Files);
  end;
end;

procedure TTestMeasurementCloud.TestSaveAgainNotForAnother;
begin
  OpenSet(700);
  SetWaist(710);
  FServer.Force(503, '{}');
  AssertTrue(FCloud.Save);
  Wait;
  FServer.Force(0, '');
  FDocument.New;
  AddHip;
  AssertFalse('Not over the other', FCloud.SaveAgain);
  CheckWaist('Left alone', 700);
end;

procedure TTestMeasurementCloud.TestSaveHere;
var
  FileName: string;
begin
  OpenSet(700);
  SetWaist(710);
  FileName := ConcatPaths([FFolder, 'here.slm']);
  AssertTrue(FMessage, FCloud.SaveHere(FileName, FMessage));
  AssertFalse('No longer the cloud''s', FCloud.IsOpen);
  AssertFalse('Saved', FDocument.Modified);
  AssertEquals(SetText(710), ReadFile(FileName));
  CheckWaist('As it was there', 700);
end;

procedure TTestMeasurementCloud.TestSaveHereNotInCopies;
begin
  OpenSet(700);
  AssertFalse(FCloud.SaveHere(FDocument.FileName, FMessage));
  AssertEquals(rsCloudNoFolderHere, FMessage);
end;

procedure TTestMeasurementCloud.TestCleansAfterCrash;
var
  Left: string;
  Other: TMeasurementCloud;
begin
  AssertTrue(ForceDirectories(CloudFolder));
  Left := ConcatPaths([CloudFolder, 'left.slm']);
  AssertTrue(FMessage, WriteTextFileAtomic(Left, SetText(700), FMessage));
  FreeAndNil(FCloud);
  FCloud := TMeasurementCloud.Create(FDocument);
  Connect(FCloud);
  AssertFalse('Gone at the start', FileExists(Left));
  OpenSet(700);
  Other := TMeasurementCloud.Create(FDocument);
  FreeAndNil(Other);
  AssertTrue('Not while a window has one open', FileExists(FDocument.FileName));
end;

initialization
  RegisterTest(TTestMeasurementCloud);
end.
