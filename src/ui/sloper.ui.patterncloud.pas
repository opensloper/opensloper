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

// A window's pattern and cloud storage (issue #521): what TDocumentCloud does,
// with the pattern's measurement file kept beside it, as the web does, and the
// edits to a measurement file there.
unit Sloper.UI.PatternCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Backups, Sloper.Core.Measurements, Sloper.Document.PatternDocument, Sloper.Net.Host, Sloper.Net.CloudSession, Sloper.Net.CloudTask,
  Sloper.UI.DocumentCloud;

type
  TCloudWaitEvent = procedure of object;

  TPatternCloud = class(TDocumentCloud)
  private
    FDocument: TPatternDocument;
    // What the pattern records as its set, and the set's file from the save on
    // ('' for as it is)
    FReference, FSetFile: string;
    FChange: TCloudSetChange;
    FChangeMessage: string;
    FChangeDone: boolean;
    FOnAsk: TCloudAskEvent;
    FOnWait: TCloudWaitEvent;
    procedure LookDone(const Place: TCloudPlace);
    procedure Send;
    // Asks about a set held in memory, when the folder FileName is saved in has
    // another of its name. False when the user wants neither.
    function SettleHeldSet(const FileName: string): boolean;
    function PlaceSet(const Folder: string; out SetFile, ErrorMessage: string; out Declined: boolean): boolean;
    function WriteSet(const FileName, Size: string; const Edits: TMeasurementEditArray; out Changes: TMeasurementChangeArray;
      out SetText, ErrorMessage: string): boolean;
  protected
    function DocumentFile: string; override;
    function DocumentGeneration: integer; override;
    function LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean; override;
    procedure StartSave; override;
    procedure SaveStep(const Outcome: TCloudResult); override;
    procedure StartOther; override;
    procedure OtherDone(const Outcome: TCloudResult); override;
    function OtherPath: string; override;
    procedure TakeSaved; override;
    function ReadWork(out Unsaved: TUnsavedWork): boolean; override;
    function LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean; override;
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TPatternDocument);
    destructor Destroy; override;
    // Its set is a file of the cloud, so another app cannot save it yet
    function SetInCloud: boolean;
    // Its measurement file is to be asked about, or copied
    function SaveAsks: boolean; override;
    // Saves the pattern on this computer, with a copy of a set that is in the
    // cloud beside it. One held in memory goes beside it too, and is asked
    // about when another is there. Declined when the user does not want that.
    function SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
    function Modified: boolean; override;
    property OnAsk: TCloudAskEvent read FOnAsk write FOnAsk;
    // Returns once Work is cwNone, with the window's messages handled meanwhile
    property OnWait: TCloudWaitEvent read FOnWait write FOnWait;
  end;

// The document's measurement set is a file of the cloud
function UsesCloudSet(Document: TPatternDocument): boolean;
// Whether an assistant may write Path, and why not: the user decides what goes
// to the cloud, and a pattern saved here must not name a set that is there
function AssistantMayWrite(Document: TPatternDocument; const Path: string; out ErrorMessage: string): boolean;

resourcestring
  rsAssistantCloudFile = 'That file is kept in cloud storage, which only the user can save to. Ask them to save it.';
  rsAssistantCloudSet = 'The pattern''s measurement file is kept in cloud storage, so only the user can save the pattern ' +
    'on this computer. Ask them to save it.';
  rsCloudStopped = 'Stopped before it was saved';

implementation

uses
  Sloper.Core.JSON, Sloper.Core.UserFiles, Sloper.Core.Version, Sloper.Core.PatternSources, Sloper.Editor.Captions, Sloper.Net.CloudFiles;

function UsesCloudSet(Document: TPatternDocument): boolean;
begin
  Result := (Document.MeasurementPath <> '') and not Document.MeasurementsInMemory and InCloudFolder(Document.MeasurementPath);
end;

function AssistantMayWrite(Document: TPatternDocument; const Path: string; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  if InCloudFolder(Path) then
    ErrorMessage := rsAssistantCloudFile
  else if SameText(ExtractFileExt(Path), PATTERN_FILE_EXT) and UsesCloudSet(Document) then
    ErrorMessage := rsAssistantCloudSet;
  Result := ErrorMessage = '';
end;

constructor TPatternCloud.Create(ADocument: TPatternDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FDocument.OnWriteMeasurements := @WriteSet;
end;

destructor TPatternCloud.Destroy;
begin
  FDocument.OnWriteMeasurements := nil;
  inherited Destroy;
end;

function TPatternCloud.DocumentFile: string;
begin
  Result := FDocument.FileName;
end;

function TPatternCloud.DocumentGeneration: integer;
begin
  Result := FDocument.Generation;
end;

function TPatternCloud.LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean;
begin
  Result := FDocument.LoadFromFile(Opened.Document.LocalFile, ErrorMessage);
end;

function TPatternCloud.SetInCloud: boolean;
begin
  Result := UsesCloudSet(FDocument);
end;

function TPatternCloud.SaveAsks: boolean;
begin
  Result := Assigned(FDocument.Measurements) and not (IsOpen and SetInCloud and
    SameFileName(ExtractFileDir(FDocument.FileName), ExtractFileDir(FDocument.MeasurementPath)));
end;

// The set first, when it is not in the pattern's folder there yet
procedure TPatternCloud.StartSave;
var
  SetPath: string;
begin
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
  KeepWork;
  FWorker.Save(FTarget, FText);
end;

procedure TPatternCloud.SaveStep(const Outcome: TCloudResult);
begin
  if (Outcome.Job = cjSave) and (Outcome.Document.Home.Path = FTarget.Home.Path) then
    Settle(Outcome)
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

procedure TPatternCloud.TakeSaved;
var
  SetText, Err: string;
begin
  // The user chose the folder's own set
  if (FSetFile <> '') and Assigned(FDocument.Measurements) and ReadTextFile(FSetFile, SetText, Err) and
    (SetText <> FDocument.MeasurementText) then
    FDocument.ReplaceMeasurementsFile(FSetFile, Err);
  FDocument.SavedAs(FHome.LocalFile, FSetFile, FText);
end;

procedure TPatternCloud.StartOther;
begin
  FWorker.ChangeSet(FChange);
end;

procedure TPatternCloud.OtherDone(const Outcome: TCloudResult);
begin
  FChange := Outcome.SetChange;
  FChangeDone := Outcome.Answer = haDone;
  FChangeMessage := Outcome.Message;
  EndWork(Outcome.Answer, Outcome.Message);
end;

function TPatternCloud.OtherPath: string;
begin
  Result := FChange.Home.Path;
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

function TPatternCloud.Modified: boolean;
begin
  Result := FDocument.Modified;
end;

function TPatternCloud.ReadWork(out Unsaved: TUnsavedWork): boolean;
var
  SetFile: string;
  Used: TBackupFile;
begin
  Unsaved := Default(TUnsavedWork);
  Result := not FDocument.ChangeOpen;
  if not Result then
    Exit;
  Unsaved.Cloud := WorkPlace;
  SetFile := FDocument.MeasurementPath;
  // As it is sent, but with what was changed since
  if Sending then
  begin
    Unsaved.Text := FDocument.TextWithMeasurements(FReference);
    if FSetFile <> '' then
      SetFile := FSetFile;
  end
  else
    Unsaved.Text := FDocument.SnapshotText;
  if Unsaved.Cloud.Host <> '' then
    AddCopy(Unsaved, CloudLocalFile(CloudHome(Unsaved.Cloud.Host, Unsaved.Cloud.User, Unsaved.Cloud.Path)))
  else if not InCloudFolder(FDocument.FileName) then
  begin
    Unsaved.FileName := FDocument.FileName;
    if FDocument.FileText <> '' then
      Unsaved.BaseHash := BackupHash(FDocument.FileText);
  end;
  if FDocument.MeasurementsInMemory and not Sending then
  begin
    if not Assigned(FDocument.Measurements) then
      Exit;
    Used := Default(TBackupFile);
    Used.Path := FDocument.MeasurementPath;
    Used.Text := FDocument.MeasurementText;
    Unsaved.Files := [Used];
  end
  else if SetFile <> '' then
    AddCopy(Unsaved, SetFile);
end;

function TPatternCloud.LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean;
var
  SetText: string;
begin
  SetText := '';
  // The one file such work has is a set held in memory
  if (Unsaved.Cloud.Host = '') and (Length(Unsaved.Files) > 0) then
    SetText := Unsaved.Files[0].Text;
  Result := FDocument.OpenUnsaved(FileName, Unsaved.Text, SetText, ErrorMessage);
  if Result then
    FDocument.ReplacesOther := WorkFileChanged(Unsaved);
end;

function TPatternCloud.SettleHeldSet(const FileName: string): boolean;
var
  Other, Own: string;
begin
  Other := FDocument.OtherSetBeside(FileName);
  if (Other = '') or (Assigned(FOnAsk) and FOnAsk(cqUseOtherSet, ExtractFileName(Other))) then
    Exit(True);
  Own := ExtractFileName(FDocument.OwnSetName(Other));
  Result := Assigned(FOnAsk) and FOnAsk(cqSaveSetAs, Own) and FDocument.MoveMeasurementsText(Own);
end;

// The set's file for a pattern in Folder on this computer, copied there when
// the user agrees. One of the same text there already is used.
function TPatternCloud.PlaceSet(const Folder: string; out SetFile, ErrorMessage: string; out Declined: boolean): boolean;

  function Ask(Question: TCloudQuestion): boolean;
  begin
    Result := Assigned(FOnAsk) and FOnAsk(Question, ExtractFileName(SetFile));
  end;

var
  Named: string;
begin
  ErrorMessage := '';
  Declined := False;
  Named := ConcatPaths([Folder, ExtractFileName(FDocument.MeasurementPath)]);
  SetFile := Named;
  if not Assigned(FDocument.Measurements) or FDocument.HoldsSet(SetFile) then
    Exit(True);
  if not FileExists(SetFile) then
    Declined := not Ask(cqCopySetHere)
  else
  begin
    if Ask(cqUseOtherSet) then
      Exit(True);
    SetFile := FDocument.OwnSetName(Named);
    Declined := not Ask(cqSaveSetAs);
  end;
  Result := not Declined and (FDocument.HoldsSet(SetFile) or WriteTextFileAtomic(SetFile, FDocument.MeasurementText, ErrorMessage));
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
  begin
    Declined := not SettleHeldSet(FullName);
    Exit(not Declined and FDocument.SaveToFile(FullName, ErrorMessage));
  end;
  Result := PlaceSet(ExtractFileDir(FullName), SetFile, ErrorMessage, Declined);
  if not Result then
    Exit;
  Text := FDocument.TextWithMeasurements(ExtractFileName(SetFile));
  Result := WriteUserFile(FullName, Text, ErrorMessage);
  if not Result then
    Exit;
  if Assigned(FDocument.Measurements) and ReadTextFile(SetFile, SetText, ErrorMessage) and (SetText <> FDocument.MeasurementText) then
    FDocument.ReplaceMeasurementsFile(SetFile, ErrorMessage);
  ErrorMessage := '';
  FDocument.SavedAs(FullName, SetFile, Text);
end;

end.
