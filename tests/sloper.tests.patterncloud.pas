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

// Tests of opening and saving a window's pattern in cloud storage, against a
// stand-in storage server: its measurement file goes with it, and edits to
// that file reach the cloud.
unit Sloper.Tests.PatternCloud;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Document.PatternDocument, Sloper.Net.Host, Sloper.Net.CloudTask,
  Sloper.UI.DocumentCloud, Sloper.UI.PatternCloud,
  Sloper.Tests.DocumentCloud;

type
  TTestPatternCloud = class(TDocumentCloudTestCase)
  private
    FDocument: TPatternDocument;
    FCloud: TPatternCloud;
    FVariables: integer;
    // The questions asked, and those answered with yes
    FAsked: string;
    FAgree: set of TCloudQuestion;
    function Ask(Question: TCloudQuestion; const FileName: string): boolean;
    procedure AddChange;
    function ScratchFile(const FileName: string): string;
    function WriteScratch(const FileName, Text: string): string;
    // The pattern's set is a file on this computer
    function UseLocalSet(const Text: string): string;
    // Someone else signs in, to a storage of the same files
    procedure SignInOther;
    procedure CheckRecords(const Msg, Path, SetName: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestOpen;
    procedure TestOpenMissing;
    procedure TestOpenReadsNothingOutside;
    procedure TestListGivesWay;
    procedure TestSave;
    procedure TestChangedWhileSaving;
    procedure TestSaveNewPattern;
    procedure TestSaveSetWithIt;
    procedure TestSetInMemory;
    procedure TestSetDeclined;
    procedure TestSameSetThere;
    procedure TestOtherSetUsed;
    procedure TestOtherSetKept;
    procedure TestSaveAsInAnotherFolder;
    procedure TestMissingSet;
    procedure TestChangedElsewhere;
    procedure TestSaveAgain;
    procedure TestSaveAgainNotForAnother;
    procedure TestSaveHere;
    procedure TestSaveHereDeclined;
    procedure TestSaveHereOtherSet;
    // A set held in memory, as an import's, is asked about in the same way
    procedure TestSaveHereHeldSet;
    procedure TestSaveHereNotInCopies;
    procedure TestSetEdits;
    procedure TestSetEditsOnTheNewest;
    procedure TestSetEditsNotReached;
    procedure TestStop;
    procedure TestNoHostNoRequests;
    procedure TestFetchSet;
    procedure TestImportVariables;
    procedure TestLostAnswerThenRefused;
    procedure TestSaveAgainNotOnceSavedHere;
    procedure TestSetNotToOtherUser;
    procedure TestSameNameOfOtherUser;
    procedure TestAssistantMayWrite;
  end;

implementation

uses
  Sloper.Core.JSON, Sloper.Core.Measurements, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.VariableImport,
  Sloper.Editor.PanelEdits, Sloper.Net.CloudFiles, Sloper.Net.CloudSession, Sloper.Net.KeyStore, Sloper.Tests.StandInHost;

const
  SOON_MS = 5000;
  IDLE_MS = 10;
  START_MS = 300;
  SET_NAME = 'ada.slm';
  PATTERN_PATH = 'mine/shirt.sloper';
  SET_PATH = 'mine/ada.slm';

procedure TTestPatternCloud.SetUp;
begin
  inherited SetUp;
  FDocument := TPatternDocument.Create;
  FCloud := TPatternCloud.Create(FDocument);
  Connect(FCloud);
  FCloud.OnAsk := @Ask;
  FCloud.OnWait := @Wait;
  FVariables := 0;
  FAsked := '';
  FAgree := [];
end;

procedure TTestPatternCloud.TearDown;
begin
  FreeAndNil(FCloud);
  FreeAndNil(FDocument);
  inherited TearDown;
end;

function TTestPatternCloud.Ask(Question: TCloudQuestion; const FileName: string): boolean;
var
  Named: string;
begin
  WriteStr(Named, Question);
  FAsked := Trim(FAsked + ' ' + Named + ':' + FileName);
  Result := Question in FAgree;
end;

procedure TTestPatternCloud.AddChange;
begin
  FDocument.BeginChange('Variable');
  Inc(FVariables);
  FDocument.Pattern.AddVariable(Format('length%d', [FVariables]), '10');
  FDocument.EndChange;
end;

function TTestPatternCloud.ScratchFile(const FileName: string): string;
begin
  Result := ConcatPaths([FFolder, FileName]);
end;

function TTestPatternCloud.WriteScratch(const FileName, Text: string): string;
begin
  Result := ScratchFile(FileName);
  AssertTrue(FMessage, WriteTextFileAtomic(Result, Text, FMessage));
end;

function TTestPatternCloud.UseLocalSet(const Text: string): string;
begin
  Result := WriteScratch(SET_NAME, Text);
  AssertTrue(FMessage, FDocument.UseMeasurements(Result, FMessage));
end;

procedure TTestPatternCloud.CheckRecords(const Msg, Path, SetName: string);
begin
  AssertEquals(Msg, SetName, string.Join(' ', NamedFiles(Path, FServer.TextOf(Path))));
end;

procedure TTestPatternCloud.TestOpen;
begin
  FServer.Write(SET_PATH, SetText(700));
  UseLocalSet(SetText(700));
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(SET_NAME));
  Open(PATTERN_PATH);
  AssertTrue('From the cloud', FCloud.IsOpen);
  AssertEquals(PATTERN_PATH, FCloud.OpenPath);
  AssertTrue('With its set', FCloud.SetInCloud and Assigned(FDocument.Measurements));
  AssertFalse('Beside it', FCloud.SaveAsks);
  AssertFalse('Nothing to save', FDocument.Modified);
  FDocument.NewPattern;
  AssertFalse('Another pattern', FCloud.IsOpen);
  AssertFalse('Nowhere to save', FCloud.Save);
end;

procedure TTestPatternCloud.TestOpenMissing;
begin
  AddChange;
  AssertTrue(FCloud.Open(PATTERN_PATH));
  CheckEnd('Not there', haMissing);
  AssertEquals('The pattern stays', 1, FDocument.Pattern.VariableCount);
  AssertTrue('Its changes too', FDocument.Modified);
end;

// A listing under way is stopped for a pattern, and made again after
procedure TTestPatternCloud.TestListGivesWay;
var
  Started: QWord;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  FCloud.List('mine');
  Open(PATTERN_PATH);
  Started := GetTickCount64;
  while (FListCount = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(IDLE_MS);
  AssertEquals('Listed once', 1, FListCount);
  AssertEquals('mine', FListed.Folder);
  AssertEquals(1, Length(FListed.Listing.Files));
end;

procedure TTestPatternCloud.TestSave;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
  AssertFalse('Nothing more to save', FDocument.Modified);
  AssertFalse('Where it was', FEnded.Moved);
  AssertEquals(FDocument.TextWithMeasurements(''), FServer.TextOf(PATTERN_PATH));
  AssertEquals('The copy too', FServer.TextOf(PATTERN_PATH), ReadFile(FDocument.FileName));
  AddChange;
  AssertTrue(FCloud.Save);
  CheckEnd('Again', haDone);
end;

procedure TTestPatternCloud.TestChangedWhileSaving;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  AssertTrue(FCloud.Save);
  AddChange;
  CheckEnd('Saved', haDone);
  AssertTrue('The second is not', FDocument.Modified);
  AssertTrue(FCloud.Save);
  CheckEnd('Then it is', haDone);
  AssertFalse(FDocument.Modified);
end;

procedure TTestPatternCloud.TestSaveNewPattern;
begin
  SignIn;
  AddChange;
  SaveAs('New', PATTERN_PATH);
  AssertTrue('Now there', FCloud.IsOpen and FEnded.Moved);
  AssertFalse('Saved', FDocument.Modified);
  AssertEquals('Nothing asked', '', FAsked);
  FDocument.NewPattern;
  AddChange;
  SaveAs('Another over it', PATTERN_PATH, haExists);
  AssertFalse('It stays a new one', FCloud.IsOpen);
end;

procedure TTestPatternCloud.TestSaveSetWithIt;
begin
  SignIn;
  UseLocalSet(SetText(700));
  FAgree := [cqSaveSet];
  AssertTrue('Asks', FCloud.SaveAsks);
  SaveAs('Saved', PATTERN_PATH);
  AssertEquals('cqSaveSet:ada.slm', FAsked);
  AssertEquals('The set', SetText(700), FServer.TextOf(SET_PATH));
  CheckRecords('Plainly', PATTERN_PATH, SET_NAME);
  AssertTrue('Its set is the cloud''s', FCloud.SetInCloud);
  AssertFalse('Beside it', FCloud.SaveAsks);
  AssertFalse('Saved', FDocument.Modified);
end;

// As an example's
procedure TTestPatternCloud.TestSetInMemory;
begin
  SignIn;
  AssertTrue(FDocument.UseMeasurementsText(SetText(700), SET_NAME, FMessage));
  FAgree := [cqSaveSet];
  SaveAs('Saved', PATTERN_PATH);
  AssertEquals('The set', SetText(700), FServer.TextOf(SET_PATH));
  AssertFalse('A file now', FDocument.MeasurementsInMemory);
end;

procedure TTestPatternCloud.TestSetDeclined;
var
  SetFile: string;
begin
  SignIn;
  SetFile := UseLocalSet(SetText(700));
  SaveAs('Declined', PATTERN_PATH, haRefused);
  AssertTrue('Said so', FEnded.Declined);
  AssertEquals('Nothing written', 0, Length(FServer.FileNames));
  AssertEquals('As it was', SetFile, FDocument.MeasurementPath);
  AssertTrue('Not saved', FDocument.Modified);
end;

procedure TTestPatternCloud.TestSameSetThere;
begin
  SignIn;
  FServer.Write(SET_PATH, SetText(700));
  UseLocalSet(SetText(700));
  SaveAs('Saved', PATTERN_PATH);
  AssertEquals('Nothing to ask', '', FAsked);
  AssertTrue('Used', FCloud.SetInCloud);
end;

procedure TTestPatternCloud.TestOtherSetUsed;
begin
  SignIn;
  FServer.Write(SET_PATH, SetText(800));
  UseLocalSet(SetText(700));
  FAgree := [cqUseOtherSet];
  SaveAs('Saved', PATTERN_PATH);
  AssertEquals('cqUseOtherSet:ada.slm', FAsked);
  AssertEquals('The other', SetText(800), FDocument.MeasurementText);
  AssertEquals('Left as it is', SetText(800), FServer.TextOf(SET_PATH));
  AssertFalse('Saved', FDocument.Modified);
end;

procedure TTestPatternCloud.TestOtherSetKept;
begin
  SignIn;
  FServer.Write(SET_PATH, SetText(800));
  FServer.Write('mine/ada2.slm', SetText(900));
  UseLocalSet(SetText(700));
  FAgree := [cqSaveSetAs];
  SaveAs('Saved', PATTERN_PATH);
  AssertEquals('cqUseOtherSet:ada.slm cqSaveSetAs:ada3.slm', FAsked);
  AssertEquals('A copy', SetText(700), FServer.TextOf('mine/ada3.slm'));
  CheckRecords('The copy', PATTERN_PATH, 'ada3.slm');
  AssertEquals('In use', SetText(700), FDocument.MeasurementText);
  AssertFalse('Saved', FDocument.Modified);
end;

procedure TTestPatternCloud.TestSaveAsInAnotherFolder;
begin
  SignIn;
  UseLocalSet(SetText(700));
  FAgree := [cqSaveSet];
  SaveAs('First', PATTERN_PATH);
  FAsked := '';
  SaveAs('Second', 'yours/shirt.sloper');
  AssertEquals('Its set goes along', 'cqSaveSet:ada.slm', FAsked);
  AssertEquals(SetText(700), FServer.TextOf('yours/ada.slm'));
  AssertEquals('Kept there now', 'yours/shirt.sloper', FCloud.OpenPath);
end;

procedure TTestPatternCloud.TestMissingSet;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements('../sets/ada.slm'));
  Open(PATTERN_PATH);
  AssertFalse('Missing', Assigned(FDocument.Measurements));
  AddChange;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
  AssertEquals('Nothing to ask', '', FAsked);
  CheckRecords('To be put beside it', PATTERN_PATH, SET_NAME);
  AssertFalse('Saved', FDocument.Modified);
end;

procedure TTestPatternCloud.TestChangedElsewhere;
var
  Before: string;
begin
  Before := FDocument.TextWithMeasurements('');
  FServer.Write(PATTERN_PATH, Before);
  Open(PATTERN_PATH);
  AddChange;
  FServer.Write(PATTERN_PATH, Before);
  AssertTrue(FCloud.Save);
  CheckEnd('Refused', haChanged);
  AssertTrue('Still to save', FDocument.Modified);
  AssertEquals('Left alone', Before, FServer.TextOf(PATTERN_PATH));
end;

procedure TTestPatternCloud.TestSaveAgain;
begin
  SignIn;
  AddChange;
  FServer.Force(500, '{}');
  AssertTrue(FCloud.SaveAs(PATTERN_PATH, ''));
  Wait;
  AssertTrue('Not saved', FEnded.Answer <> haDone);
  FServer.Force(0, '');
  AssertTrue(FCloud.SaveAgain);
  CheckEnd('Then saved', haDone);
  AssertEquals(PATTERN_PATH, FCloud.OpenPath);
end;

// The pattern that was not saved is no longer the one open
procedure TTestPatternCloud.TestSaveAgainNotForAnother;
var
  Before: string;
begin
  Before := FDocument.TextWithMeasurements('');
  FServer.Write(PATTERN_PATH, Before);
  Open(PATTERN_PATH);
  AddChange;
  FServer.Force(503, '{}');
  AssertTrue(FCloud.Save);
  Wait;
  FServer.Force(0, '');
  FDocument.NewPattern;
  AddChange;
  AssertFalse('Not over the other', FCloud.SaveAgain);
  Wait;
  AssertEquals('Left alone', Before, FServer.TextOf(PATTERN_PATH));
end;

procedure TTestPatternCloud.TestSaveHere;
var
  Target: string;
  Declined: boolean;
begin
  TestSaveSetWithIt;
  FAgree := [cqCopySetHere];
  FAsked := '';
  Target := ScratchFile('here' + PathDelim + 'shirt.sloper');
  ForceDirectories(ExtractFileDir(Target));
  AssertTrue(FMessage, FCloud.SaveHere(Target, FMessage, Declined));
  AssertEquals('cqCopySetHere:ada.slm', FAsked);
  AssertFalse('Here now', FCloud.IsOpen or FCloud.SetInCloud);
  AssertEquals('Its set', SetText(700), ReadFile(ConcatPaths([ExtractFileDir(Target), SET_NAME])));
  AssertFalse('Saved', FDocument.Modified);
  AssertTrue('Opens again', FDocument.LoadFromFile(Target, FMessage) and Assigned(FDocument.Measurements));
end;

procedure TTestPatternCloud.TestSaveHereDeclined;
var
  Target: string;
  Declined: boolean;
begin
  TestSaveSetWithIt;
  Target := ScratchFile('here' + PathDelim + 'shirt.sloper');
  ForceDirectories(ExtractFileDir(Target));
  AssertFalse(FCloud.SaveHere(Target, FMessage, Declined));
  AssertTrue('Declined', Declined);
  AssertFalse('Not written', FileExists(Target));
  AssertTrue('Still the cloud''s', FCloud.IsOpen);
end;

procedure TTestPatternCloud.TestSaveHereOtherSet;
var
  Target: string;
  Declined: boolean;
begin
  TestSaveSetWithIt;
  WriteScratch(SET_NAME, SetText(800));
  FAgree := [cqSaveSetAs];
  Target := ScratchFile('shirt.sloper');
  AssertTrue(FMessage, FCloud.SaveHere(Target, FMessage, Declined));
  AssertEquals('The other stays', SetText(800), ReadFile(ScratchFile(SET_NAME)));
  AssertEquals('A copy', ScratchFile('ada2.slm'), FDocument.MeasurementPath);
end;

procedure TTestPatternCloud.TestSaveHereHeldSet;
var
  Target: string;
  Declined: boolean;

  procedure Hold(Waist: integer);
  begin
    FDocument.NewPattern;
    AddChange;
    AssertTrue(FMessage, FDocument.UseMeasurementsText(SetText(Waist), SET_NAME, FMessage));
    FAsked := '';
  end;

begin
  Target := ScratchFile('shirt.sloper');
  Hold(700);
  AssertTrue(FMessage, FCloud.SaveHere(Target, FMessage, Declined));
  AssertEquals('Nothing there yet', '', FAsked);
  Hold(700);
  AssertTrue(FMessage, FCloud.SaveHere(Target, FMessage, Declined));
  AssertEquals('The same there', '', FAsked);
  Hold(800);
  FAgree := [];
  AssertFalse(FCloud.SaveHere(Target, FMessage, Declined));
  AssertTrue('Declined', Declined);
  AssertEquals('cqUseOtherSet:ada.slm cqSaveSetAs:ada2.slm', FAsked);
  AssertEquals('Kept', SetText(800), FDocument.MeasurementText);
  AssertTrue('Not saved', FDocument.Modified and (FDocument.FileName = ''));
  FAgree := [cqSaveSetAs];
  AssertTrue(FMessage, FCloud.SaveHere(Target, FMessage, Declined));
  AssertEquals('The other stays', SetText(700), ReadFile(ScratchFile(SET_NAME)));
  AssertEquals('Its own', SetText(800), ReadFile(ScratchFile('ada2.slm')));
  AssertEquals('ada2.slm', FDocument.Pattern.MeasurementFile);
  Hold(800);
  FAgree := [cqUseOtherSet];
  AssertTrue(FMessage, FCloud.SaveHere(Target, FMessage, Declined));
  AssertEquals('The one there', SetText(700), FDocument.MeasurementText);
  AssertEquals('ada.slm', FDocument.Pattern.MeasurementFile);
end;

procedure TTestPatternCloud.TestSaveHereNotInCopies;
var
  Declined: boolean;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AssertFalse('Emptied', FCloud.SaveHere(FDocument.FileName + '2', FMessage, Declined));
  AssertTrue('Said why', FMessage <> '');
end;

procedure TTestPatternCloud.TestSetEdits;
var
  Change: TMeasurementChange;
begin
  TestSaveSetWithIt;
  AssertTrue(FMessage, FDocument.ChangeMeasurement('waist', 750, '', Change, FMessage));
  AssertEquals('In the cloud', SetText(750), FServer.TextOf(SET_PATH));
  AssertEquals('Here', SetText(750), FDocument.MeasurementText);
  AssertFalse('Read already', FDocument.MeasurementFileChanged);
end;

// Another key was changed elsewhere meanwhile
procedure TTestPatternCloud.TestSetEditsOnTheNewest;
var
  Change: TMeasurementChange;
  Newer: TMeasurementSet;
begin
  TestSaveSetWithIt;
  Newer := TMeasurementSet.Create;
  try
    Newer.Add('waist', 700, '');
    Newer.Add('hip', 990, '');
    FServer.Write(SET_PATH, Newer.SaveToText);
    AssertTrue(FMessage, FDocument.ChangeMeasurement('waist', 750, '', Change, FMessage));
    Newer.Find('waist').Value := 750;
    AssertEquals('Both', Newer.SaveToText, FServer.TextOf(SET_PATH));
  finally
    FreeAndNil(Newer);
  end;
  AssertEquals('Here too', FServer.TextOf(SET_PATH), FDocument.MeasurementText);
end;

procedure TTestPatternCloud.TestSetEditsNotReached;
var
  Change: TMeasurementChange;
begin
  TestSaveSetWithIt;
  FServer.Force(503, '{}');
  AssertFalse(FDocument.ChangeMeasurement('waist', 750, '', Change, FMessage));
  AssertTrue('Said why', FMessage <> '');
  AssertEquals('As it was', SetText(700), FDocument.MeasurementText);
  AssertEquals('The copy too', SetText(700), ReadFile(FDocument.MeasurementPath));
end;

procedure TTestPatternCloud.TestStop;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  FServer.Stall := True;
  AssertTrue(FCloud.Save);
  AssertFalse('One at a time', FCloud.Save);
  Sleep(START_MS);
  FCloud.Stop;
  CheckEnd('Stopped', haAborted);
  AssertTrue('Still to save', FDocument.Modified);
  FServer.Stall := False;
  AssertTrue(FCloud.Save);
  CheckEnd('Then saved', haDone);
end;

procedure TTestPatternCloud.TestNoHostNoRequests;
var
  Declined: boolean;
begin
  FCloud.Address := '';
  UseLocalSet(SetText(700));
  AssertTrue(FMessage, FCloud.SaveHere(ScratchFile('shirt.sloper'), FMessage, Declined));
  AssertEquals('Nothing asked of the host', 0, FServer.RequestCount);
  AssertFalse('No folder', IsThere);
end;

procedure TTestPatternCloud.TestFetchSet;
begin
  TestSaveSetWithIt;
  FServer.Write('mine/ben.slm', SetText(800));
  FAsked := '';
  AssertTrue(FCloud.Fetch('mine/ben.slm'));
  CheckEnd('Fetched', haDone);
  AssertTrue(FMessage, FDocument.UseMeasurements(FCloud.Fetched, FMessage));
  AssertTrue('Kept there', FCloud.SetInCloud);
  AssertTrue('Still open there', FCloud.IsOpen);
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
  AssertEquals('In its folder already', '', FAsked);
  AssertEquals(SetText(800), FDocument.MeasurementText);
end;

procedure TTestPatternCloud.TestImportVariables;
const
  OTHER_PATH = 'other/trousers.sloper';
var
  Other: TPattern;
  Imported: TVariableImport;
  Message: string;
  Warning: boolean;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Other := TPattern.Create;
  try
    Other.AddVariable('rise', '260');
    FServer.Write(OTHER_PATH, SavePatternToText(Other));
  finally
    FreeAndNil(Other);
  end;
  Open(PATTERN_PATH);
  AssertTrue(FCloud.Fetch(OTHER_PATH));
  CheckEnd('Fetched', haDone);
  AssertTrue(Message, ImportVariablesStep(FDocument, FCloud.Fetched, Imported, Message, Warning));
  AssertEquals('Names the file alone', Format(rsPanelImportedOne, ['trousers.sloper']), Message);
  AssertEquals('Still this one', PATTERN_PATH, FCloud.OpenPath);
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
  AssertTrue('With it', Pos('rise', FServer.TextOf(PATTERN_PATH)) > 0);
end;

procedure TTestPatternCloud.SignInOther;
const
  OTHER_KEY = 'ben-key';
begin
  FServer.User := 'ben';
  FServer.Key := OTHER_KEY;
  AssertTrue(SaveHostKey(FServer.Address, OTHER_KEY, FMessage));
end;

// The user must not be told of a change that was their own
procedure TTestPatternCloud.TestLostAnswerThenRefused;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AddChange;
  FServer.LoseAnswer := True;
  AssertTrue(FCloud.Save);
  Wait;
  FServer.LoseAnswer := False;
  AssertTrue('Lost', FEnded.Answer <> haDone);
  AddChange;
  FServer.Full := True;
  AssertTrue(FCloud.Save);
  CheckEnd('No room', haRefused);
  FServer.Full := False;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved over its own', haDone);
end;

// Signing in later is not to bring it back to the cloud
procedure TTestPatternCloud.TestSaveAgainNotOnceSavedHere;
var
  Declined: boolean;
  Before: string;
begin
  Before := FDocument.TextWithMeasurements('');
  FServer.Write(PATTERN_PATH, Before);
  Open(PATTERN_PATH);
  AddChange;
  FServer.Force(503, '{}');
  AssertTrue(FCloud.Save);
  Wait;
  FServer.Force(0, '');
  AssertTrue(FMessage, FCloud.SaveHere(ScratchFile('shirt.sloper'), FMessage, Declined));
  AssertFalse('Kept here now', FCloud.SaveAgain);
  Wait;
  AssertEquals('Left alone', Before, FServer.TextOf(PATTERN_PATH));
  AssertFalse(FCloud.IsOpen);
end;

procedure TTestPatternCloud.TestSetNotToOtherUser;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  UseLocalSet(SetText(700));
  SignInOther;
  FAgree := [cqSaveSet];
  AssertTrue(FCloud.Save);
  CheckEnd('Refused', haRefused);
  AssertTrue('Says whose it is', Pos('ada', FEnded.Message) > 0);
  AssertEquals('Nothing asked', '', FAsked);
  AssertEquals('Nor sent', 1, Length(FServer.FileNames));
end;

// Saving over that one is to be asked about
procedure TTestPatternCloud.TestSameNameOfOtherUser;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(''));
  Open(PATTERN_PATH);
  AssertTrue(FCloud.IsOpenAt(PATTERN_PATH));
  AssertFalse('Another file', FCloud.IsOpenAt('mine/other.sloper'));
  SignInOther;
  FListCount := 0;
  FCloud.List('');
  while FListCount = 0 do
    CheckSynchronize(IDLE_MS);
  AssertEquals('ben', FCloud.Account.User);
  AssertEquals('Open as before', PATTERN_PATH, FCloud.OpenPath);
  AssertFalse('Not the one in this storage', FCloud.IsOpenAt(PATTERN_PATH));
end;

procedure TTestPatternCloud.TestAssistantMayWrite;
var
  Reason: string;
begin
  AssertTrue(AssistantMayWrite(FDocument, ScratchFile('shirt.sloper'), Reason));
  TestSaveSetWithIt;
  AssertFalse('To the copy', AssistantMayWrite(FDocument, FDocument.FileName, Reason));
  AssertEquals(rsAssistantCloudFile, Reason);
  AssertFalse('Naming the set''s copy', AssistantMayWrite(FDocument, ScratchFile('shirt.sloper'), Reason));
  AssertEquals(rsAssistantCloudSet, Reason);
  AssertTrue('An export names none', AssistantMayWrite(FDocument, ScratchFile('shirt.svg'), Reason));
end;

procedure TTestPatternCloud.TestOpenReadsNothingOutside;
begin
  FServer.Write(PATTERN_PATH, FDocument.TextWithMeasurements(WriteScratch('private.slm', SetText(700))));
  Open(PATTERN_PATH);
  AssertFalse('Not read', Assigned(FDocument.Measurements));
  AssertTrue('Looked for beside it', FCloud.SetInCloud);
  AddChange;
  AssertTrue(FCloud.Save);
  CheckEnd('Saved', haDone);
  AssertEquals('Nothing to ask', '', FAsked);
  AssertEquals('Only the pattern', PATTERN_PATH, string.Join(' ', FServer.FileNames));
end;

initialization
  RegisterTest(TTestPatternCloud);
end.
