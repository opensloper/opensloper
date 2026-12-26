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

// A window's pattern and cloud storage (issue #521): opening one kept there,
// saving to it, and the edits to a measurement file there. It keeps a
// pattern's measurement file beside it, as the web does. What it needs to ask
// goes through events, so it has no windows of its own and tests can answer.
unit Sloper.UI.PatternCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Measurements, Sloper.Document.PatternDocument, Sloper.Net.Host, Sloper.Net.CloudSession, Sloper.Net.CloudTask;

type
  TCloudQuestion = (
    // Save the measurement file in the pattern's folder in the cloud
    cqSaveSet,
    // The folder has a different one of that name: use that one
    cqUseOtherSet,
    // If not, save it under this name
    cqSaveSetAs,
    // Copy it from the cloud beside a pattern saved on this computer
    cqCopySetHere
    );

  TCloudAskEvent = function(Question: TCloudQuestion; const FileName: string): boolean of object;

  TCloudWork = (cwNone, cwOpen, cwSave, cwChangeSet);

  TCloudEnd = record
    Work: TCloudWork;
    Answer: THostAnswer;
    // For the user: why not done, or for a save done, what went wrong after
    Message: string;
    // The file's path in the cloud
    Path: string;
    // The file was gone there, and was put back
    Restored: boolean;
    // The pattern was kept somewhere else before
    Moved: boolean;
    // The user did not want its measurement file kept with it
    Declined: boolean;
  end;

  TCloudEndEvent = procedure(const Ended: TCloudEnd) of object;

  TCloudWaitEvent = procedure of object;

  TPatternCloud = class
  private
    FDocument: TPatternDocument;
    FWorker: TCloudWorker;
    FAccount: TCloudAccount;
    // The open pattern's place in the cloud, while its file is the copy of it
    FHome: TCloudDocument;
    FWork: TCloudWork;
    // The worker is on a listing, which a pattern's opening or saving stops
    FListing: boolean;
    FCancelled: boolean;
    FListWanted: boolean;
    FListFolder: string;
    FOpenPath: string;
    // The save under way, or the last one, to try again
    FTarget: TCloudDocument;
    FGeneration: integer;
    // What the pattern records as its set, the set's file from the save on
    // ('' for as it is), and the text sent
    FReference, FSetFile, FText: string;
    FMoved: boolean;
    FChange: TCloudSetChange;
    FChangeMessage: string;
    FChangeDone: boolean;
    FOnAsk: TCloudAskEvent;
    FOnListed: TCloudDone;
    FOnEnded: TCloudEndEvent;
    FOnWait: TCloudWaitEvent;
    function GetAddress: string;
    procedure SetAddress(const AValue: string);
    procedure WorkerDone(const Outcome: TCloudResult);
    procedure OpenDone(const Outcome: TCloudResult);
    procedure LookDone(const Place: TCloudPlace);
    procedure SaveDone(const Outcome: TCloudResult);
    procedure TakeSaved;
    function Start(Work: TCloudWork): boolean;
    procedure StartWork;
    procedure StartSave;
    procedure Send;
    procedure StartList;
    procedure EndWork(Answer: THostAnswer; const Message: string; Restored: boolean = False; Declined: boolean = False);
    function PlaceSet(const Folder: string; out SetFile, ErrorMessage: string; out Declined: boolean): boolean;
    function WriteSet(const FileName, Size: string; const Edits: TMeasurementEditArray; out Changes: TMeasurementChangeArray;
      out SetText, ErrorMessage: string): boolean;
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TPatternDocument);
    // Stops what is under way
    destructor Destroy; override;
    // The answer comes to OnListed, after what is under way
    procedure List(const Folder: string);
    // Each is False, and does nothing, while another is under way; the end
    // comes to OnEnded. Opening replaces the document's pattern.
    function Open(const Path: string): boolean;
    // To where the open pattern is kept in the cloud
    function Save: boolean;
    // To Path, over Version of the file there when the user agreed to replace it
    function SaveAs(const Path, Version: string): boolean;
    // The last save, which was not done, while its pattern is still open
    function SaveAgain: boolean;
    procedure Stop;
    // Whether the open pattern is kept in the cloud, and its path there
    function IsOpen: boolean;
    function OpenPath: string;
    // Its set is a file of the cloud, so another app cannot save it yet
    function SetInCloud: boolean;
    // Saving it means asking about its measurement file, or copying it
    function MovesSet: boolean;
    // Saves the pattern on this computer, with a copy of a set that is in the
    // cloud beside it. Declined when the user does not want that.
    function SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
    // cwNone when nothing but a listing is under way
    property Work: TCloudWork read FWork;
    property Account: TCloudAccount read FAccount;
    // The host's address in the settings; '' for none
    property Address: string read GetAddress write SetAddress;
    property OnAsk: TCloudAskEvent read FOnAsk write FOnAsk;
    property OnListed: TCloudDone read FOnListed write FOnListed;
    property OnEnded: TCloudEndEvent read FOnEnded write FOnEnded;
    // Returns once Work is cwNone, with the window's messages handled meanwhile
    property OnWait: TCloudWaitEvent read FOnWait write FOnWait;
  end;

resourcestring
  rsCloudNoFolderHere = 'That folder holds copies of cloud files and is emptied. Choose another.';
  rsCloudCopyGone = '%s could not be found in cloud storage. Open the pattern again.';
  rsCloudStopped = 'Stopped before it was saved';

implementation

uses
  Sloper.Core.JSON, Sloper.Editor.Captions, Sloper.Net.CloudFiles;

constructor TPatternCloud.Create(ADocument: TPatternDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FDocument.OnWriteMeasurements := @WriteSet;
  FWorker := TCloudWorker.Create(@WorkerDone);
end;

destructor TPatternCloud.Destroy;
begin
  FreeAndNil(FWorker);
  FDocument.OnWriteMeasurements := nil;
  inherited Destroy;
end;

function TPatternCloud.GetAddress: string;
begin
  Result := FWorker.Address;
end;

procedure TPatternCloud.SetAddress(const AValue: string);
begin
  if AValue = FWorker.Address then
    Exit;
  FWorker.Address := AValue;
  FAccount := Default(TCloudAccount);
end;

function TPatternCloud.IsOpen: boolean;
begin
  Result := (FHome.LocalFile <> '') and (FHome.LocalFile = FDocument.FileName);
end;

function TPatternCloud.OpenPath: string;
begin
  Result := '';
  if IsOpen then
    Result := FHome.Home.Path;
end;

function TPatternCloud.SetInCloud: boolean;
begin
  Result := (FDocument.MeasurementPath <> '') and not FDocument.MeasurementsInMemory and InCloudFolder(FDocument.MeasurementPath);
end;

function TPatternCloud.MovesSet: boolean;
begin
  Result := Assigned(FDocument.Measurements) and not (IsOpen and SetInCloud and
    SameFileName(ExtractFileDir(FDocument.FileName), ExtractFileDir(FDocument.MeasurementPath)));
end;

procedure TPatternCloud.List(const Folder: string);
begin
  FListFolder := Folder;
  FListWanted := True;
  if FListing then
    FWorker.Stop
  else if FWork = cwNone then
    StartList;
end;

procedure TPatternCloud.StartList;
begin
  FListWanted := False;
  FListing := FWorker.List(FListFolder);
end;

function TPatternCloud.Open(const Path: string): boolean;
begin
  if FWork <> cwNone then
    Exit(False);
  FOpenPath := Path;
  Result := Start(cwOpen);
end;

function TPatternCloud.Save: boolean;
begin
  if (FWork <> cwNone) or not IsOpen then
    Exit(False);
  FTarget := FHome;
  Result := Start(cwSave);
end;

function TPatternCloud.SaveAs(const Path, Version: string): boolean;
begin
  if FWork <> cwNone then
    Exit(False);
  FTarget := NewCloudDocument(FAccount, Path, Version);
  // Over itself: from the version it is based on, so a change made elsewhere is kept
  if IsOpen and (FTarget.Home.Origin = FHome.Home.Origin) and (FTarget.Home.User = FHome.Home.User) and (Path = FHome.Home.Path) then
    FTarget := FHome;
  Result := Start(cwSave);
end;

function TPatternCloud.SaveAgain: boolean;
begin
  // Another pattern opened since must not go over that file
  Result := (FTarget.Home.Path <> '') and (FDocument.Generation = FGeneration) and Start(cwSave);
end;

function TPatternCloud.Start(Work: TCloudWork): boolean;
begin
  Result := FWork = cwNone;
  if not Result then
    Exit;
  FWork := Work;
  FCancelled := False;
  if not FListing then
    StartWork
  else
  begin
    FListWanted := True;
    FWorker.Stop;
  end;
end;

procedure TPatternCloud.Stop;
begin
  if FWork = cwNone then
    Exit;
  FCancelled := True;
  FWorker.Stop;
end;

procedure TPatternCloud.StartWork;
begin
  case FWork of
    cwOpen: FWorker.Open(FOpenPath);
    cwSave: StartSave;
    cwChangeSet: FWorker.ChangeSet(FChange);
  end;
end;

// The set first, when it is not in the pattern's folder there yet
procedure TPatternCloud.StartSave;
var
  SetPath: string;
begin
  FGeneration := FDocument.Generation;
  FMoved := not IsOpen or (FHome.Home.Path <> FTarget.Home.Path);
  FSetFile := '';
  FReference := ExtractFileName(FDocument.MeasurementPath);
  if FReference = '' then
  begin
    Send;
    Exit;
  end;
  SetPath := CloudPathIn(CloudFolderOf(FTarget.Home.Path), FReference);
  FSetFile := CloudLocalFile(CloudHome(FTarget.Home.Origin, FTarget.Home.User, SetPath));
  if not FDocument.MeasurementsInMemory and SameFileName(FSetFile, FDocument.MeasurementPath) then
  begin
    FSetFile := '';
    Send;
  end
  // One that is missing is looked for beside the pattern
  else if not Assigned(FDocument.Measurements) then
    Send
  else
    FWorker.LookAt(SetPath, FDocument.MeasurementText);
end;

procedure TPatternCloud.LookDone(const Place: TCloudPlace);

  function Ask(Question: TCloudQuestion; const Path: string): boolean;
  begin
    Result := Assigned(FOnAsk) and FOnAsk(Question, ExtractFileName(Path));
  end;

  procedure UseThere(const Path: string);
  begin
    FReference := ExtractFileName(Path);
    FWorker.Open(Path);
  end;

  procedure SendSet(const Path: string);
  begin
    FReference := ExtractFileName(Path);
    FWorker.Save(NewCloudDocument(FAccount, Path), FDocument.MeasurementText);
  end;

begin
  if Place.State = cpSameText then
    UseThere(Place.Path)
  else if (Place.State = cpFree) and Ask(cqSaveSet, Place.Path) then
    SendSet(Place.Path)
  else if (Place.State = cpOtherText) and Ask(cqUseOtherSet, Place.Path) then
    UseThere(Place.Path)
  else if (Place.State = cpOtherText) and Ask(cqSaveSetAs, Place.CopyPath) then
    if Place.CopyIsThere then
      UseThere(Place.CopyPath)
    else
      SendSet(Place.CopyPath)
  else
    EndWork(haRefused, Format(rsCloudSetNotSaved, [ExtractFileName(FTarget.Home.Path)]), False, True);
end;

procedure TPatternCloud.Send;
begin
  if FDocument.ChangeOpen then
  begin
    EndWork(haRefused, rsDocumentChangeOpen);
    Exit;
  end;
  FText := FDocument.TextWithMeasurements(FReference);
  FWorker.Save(FTarget, FText);
end;

procedure TPatternCloud.WorkerDone(const Outcome: TCloudResult);
begin
  if Outcome.Account.Origin <> '' then
    FAccount := Outcome.Account;
  if FListing then
  begin
    FListing := False;
    if FCancelled and (FWork <> cwNone) then
      EndWork(haAborted, '')
    else if FWork <> cwNone then
      StartWork
    else if FListWanted then
      StartList
    else if Assigned(FOnListed) then
      FOnListed(Outcome);
    Exit;
  end;
  case FWork of
    cwOpen: OpenDone(Outcome);
    cwSave: SaveDone(Outcome);
    cwChangeSet:
    begin
      FChange := Outcome.SetChange;
      FChangeDone := Outcome.Answer = haDone;
      FChangeMessage := Outcome.Message;
      EndWork(Outcome.Answer, Outcome.Message);
    end;
  end;
end;

procedure TPatternCloud.OpenDone(const Outcome: TCloudResult);
var
  Before: TCloudDocument;
  Err: string;
begin
  if Outcome.Answer <> haDone then
  begin
    EndWork(Outcome.Answer, Outcome.Message);
    Exit;
  end;
  // Known before the document tells the window of its new file
  Before := FHome;
  FHome := Outcome.Opened.Document;
  if FDocument.LoadFromFile(FHome.LocalFile, Err) then
    EndWork(haDone, '')
  else
  begin
    FHome := Before;
    EndWork(haRefused, Err);
  end;
end;

procedure TPatternCloud.SaveDone(const Outcome: TCloudResult);
begin
  if (Outcome.Job = cjSave) and (Outcome.Document.Home.Path = FTarget.Home.Path) then
  begin
    FTarget := Outcome.Document;
    // Also when not done: whether it was saved may have to be asked first
    if not FMoved and IsOpen then
      FHome.UnsureHash := FTarget.UnsureHash;
    if Outcome.Answer = haDone then
      TakeSaved;
    EndWork(Outcome.Answer, Outcome.Message, Outcome.Restored);
  end
  else if Outcome.Answer <> haDone then
    EndWork(Outcome.Answer, Outcome.Message)
  else if FCancelled then
    EndWork(haAborted, '')
  else if Outcome.Job = cjLook then
    LookDone(Outcome.Place)
  else
  begin
    if Outcome.Job = cjOpen then
      FSetFile := Outcome.Opened.Document.LocalFile
    else
      FSetFile := CloudLocalFile(Outcome.Document.Home);
    Send;
  end;
end;

// The cloud has the pattern: from now on its file is the copy of that
procedure TPatternCloud.TakeSaved;
var
  SetText, Err: string;
begin
  // Another pattern was opened meanwhile, as by an assistant
  if FDocument.Generation <> FGeneration then
    Exit;
  FHome := FTarget;
  FHome.LocalFile := CloudLocalFile(FTarget.Home);
  // The user chose the folder's own set
  if (FSetFile <> '') and Assigned(FDocument.Measurements) and ReadTextFile(FSetFile, SetText, Err) and
    (SetText <> FDocument.MeasurementText) then
    FDocument.ReplaceMeasurementsFile(FSetFile, Err);
  FDocument.SavedAs(FHome.LocalFile, FSetFile, FText);
end;

procedure TPatternCloud.EndWork(Answer: THostAnswer; const Message: string; Restored: boolean; Declined: boolean);
var
  Ended: TCloudEnd;
begin
  Ended := Default(TCloudEnd);
  Ended.Work := FWork;
  Ended.Answer := Answer;
  Ended.Message := Message;
  case FWork of
    cwOpen: Ended.Path := FOpenPath;
    cwSave: Ended.Path := FTarget.Home.Path;
    cwChangeSet: Ended.Path := FChange.Home.Path;
  end;
  Ended.Restored := Restored;
  Ended.Moved := FMoved and (FWork = cwSave);
  Ended.Declined := Declined;
  FWork := cwNone;
  FText := '';
  if Assigned(FOnEnded) then
    FOnEnded(Ended);
  if FListWanted and (FWork = cwNone) and not FListing then
    StartList;
end;

function TPatternCloud.WriteSet(const FileName, Size: string; const Edits: TMeasurementEditArray; out Changes: TMeasurementChangeArray;
  out SetText, ErrorMessage: string): boolean;
var
  Home: TCloudHome;
begin
  Changes := nil;
  SetText := '';
  ErrorMessage := '';
  Result := InCloudFolder(FileName);
  if not Result then
    Exit;
  if FWork <> cwNone then
    FOnWait;
  if not FindCloudHome(FileName, Home) then
  begin
    ErrorMessage := Format(rsCloudCopyGone, [ExtractFileName(FileName)]);
    Exit;
  end;
  FChange := Default(TCloudSetChange);
  FChange.Home := Home;
  FChange.Edits := Copy(Edits);
  FChange.Size := Size;
  FChangeDone := False;
  Start(cwChangeSet);
  FOnWait;
  if FChangeDone then
  begin
    Changes := FChange.Changes;
    SetText := FChange.Text;
  end
  else
  begin
    ErrorMessage := FChangeMessage;
    if ErrorMessage = '' then
      ErrorMessage := rsCloudStopped;
  end;
end;

// The set's file for a pattern in Folder on this computer, copied there when
// the user agrees. One of the same text there already is used.
function TPatternCloud.PlaceSet(const Folder: string; out SetFile, ErrorMessage: string; out Declined: boolean): boolean;

  function Holds(const FileName: string): boolean;
  var
    Text, Err: string;
  begin
    Result := FileExists(FileName) and ReadTextFile(FileName, Text, Err) and (Text = FDocument.MeasurementText);
  end;

  function Ask(Question: TCloudQuestion): boolean;
  begin
    Result := Assigned(FOnAsk) and FOnAsk(Question, ExtractFileName(SetFile));
  end;

var
  Named: string;
  Number: integer;
begin
  ErrorMessage := '';
  Declined := False;
  Named := ConcatPaths([Folder, ExtractFileName(FDocument.MeasurementPath)]);
  SetFile := Named;
  if not Assigned(FDocument.Measurements) or Holds(SetFile) then
    Exit(True);
  if not FileExists(SetFile) then
    Declined := not Ask(cqCopySetHere)
  else
  begin
    if Ask(cqUseOtherSet) then
      Exit(True);
    Number := 1;
    repeat
      Inc(Number);
      SetFile := NumberedFileName(Named, Number);
    until Holds(SetFile) or not FileExists(SetFile);
    Declined := not Ask(cqSaveSetAs);
  end;
  Result := not Declined and (Holds(SetFile) or WriteTextFileAtomic(SetFile, FDocument.MeasurementText, ErrorMessage));
end;

function TPatternCloud.SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
var
  FullName, SetFile, SetText, Text: string;
begin
  Declined := False;
  FullName := ExpandFileName(FileName);
  if InCloudFolder(FullName) then
  begin
    ErrorMessage := rsCloudNoFolderHere;
    Exit(False);
  end;
  if not SetInCloud then
    Exit(FDocument.SaveToFile(FullName, ErrorMessage));
  Result := PlaceSet(ExtractFileDir(FullName), SetFile, ErrorMessage, Declined);
  if not Result then
    Exit;
  Text := FDocument.TextWithMeasurements(ExtractFileName(SetFile));
  Result := WriteTextFileAtomic(FullName, Text, ErrorMessage);
  if not Result then
    Exit;
  if Assigned(FDocument.Measurements) and ReadTextFile(SetFile, SetText, ErrorMessage) and (SetText <> FDocument.MeasurementText) then
    FDocument.ReplaceMeasurementsFile(SetFile, ErrorMessage);
  ErrorMessage := '';
  FDocument.SavedAs(FullName, SetFile, Text);
end;

end.
