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

// A window's document that reads patterns, a layout or a drape, and cloud
// storage (issue #521): what TDocumentCloud does, with the patterns, and the
// measurement files, kept in the document's folder, as the web does. A
// pattern there starts a new one.
unit Sloper.UI.SourcesCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Backups, Sloper.Core.PatternSources, Sloper.Editor.KeepTogether, Sloper.Net.Host, Sloper.Net.CloudFiles, Sloper.Net.CloudSession,
  Sloper.Net.CloudTask,
  Sloper.UI.DocumentCloud;

type
  // Here: the document is saved on this computer, else in the cloud
  TSourcesAskEvent = function(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;

  TSourcesCloud = class(TDocumentCloud)
  private
    // The document started for a pattern of the cloud: where its first save is
    // offered, and which document it was
    FNewHome: TCloudHome;
    FNewGeneration: integer;
    // The save under way: the files to go with it, those the document read
    // when it began, and those still to fetch or send, by index
    FKeep: TKeepTogether;
    FUsed: TStringArray;
    FNext: integer;
    FSending: boolean;
    FFromFiles, FToFiles: TStringArray;
    FHere: boolean;
    FOnAsk: TSourcesAskEvent;
    function Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
    function TargetPath(const FileName: string): string;
    procedure StartKeeping(const Folder: string; Filter: TKeepFilter);
    procedure NextStep;
    function NextFile: boolean;
    procedure Send;
    function KeepHere(const Folder: string; out ErrorMessage: string; out Declined: boolean): boolean;
  protected
    // The window's document, for a descendant to give: the extension of its
    // files, and what the document says of itself
    function Extension: string; virtual; abstract;
    function Sources: TPatternSourceList; virtual; abstract;
    // The measurement file it names itself, by its path here; '' for none
    function OwnSet: string; virtual;
    function UsedPaths: TStringArray; virtual; abstract;
    function ChangeOpen: boolean; virtual; abstract;
    function OpenHere(const FileName: string; out ErrorMessage: string): boolean; virtual; abstract;
    procedure NewForPattern(const PatternFile: string); virtual; abstract;
    function TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string; virtual; abstract;
    procedure SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray); virtual; abstract;
    // Why it was not saved, once its files were declined; %s is its name
    function NotSavedText: string; virtual; abstract;
    function SnapshotText: string; virtual; abstract;
    // The document's, as those of its class
    function FileText: string; virtual; abstract;
    function OpenUnsaved(const FileName, Text: string; ReplacesOther: boolean; out ErrorMessage: string): boolean; virtual; abstract;
    function LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean; override;
    function OpenFirst(const Path: string): string; override;
    procedure StartSave; override;
    procedure SaveStep(const Outcome: TCloudResult); override;
    procedure TakeSaved; override;
    function ReadWork(out Unsaved: TUnsavedWork): boolean; override;
    function LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean; override;
  public
    destructor Destroy; override;
    function NewPath: string; override;
    function SaveNew: boolean; override;
    // A file it uses is not in its folder yet
    function SaveAsks: boolean; override;
    // Saves the document on this computer, with copies beside it of the files
    // it uses from the cloud. Declined when the user does not want those.
    function SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
    property OnAsk: TSourcesAskEvent read FOnAsk write FOnAsk;
  end;

resourcestring
  rsCloudSourceChanged = '%s was changed in cloud storage meanwhile. Try again.';
  // A file the document uses, and why it was not saved
  rsCloudSourceRefused = '%s: %s';

implementation

uses
  Sloper.Core.JSON, Sloper.Core.UserFiles, Sloper.Document.PatternDocument;

destructor TSourcesCloud.Destroy;
begin
  inherited Destroy;
  FreeAndNil(FKeep);
end;

function TSourcesCloud.OwnSet: string;
begin
  Result := '';
end;

function TSourcesCloud.LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  Result := True;
  if SameText(ExtractFileExt(Opened.Document.Home.Path), Extension) then
    Exit(OpenHere(Opened.Document.LocalFile, ErrorMessage));
  // Known before the document tells the window of the new one
  FNewHome := Opened.Document.Home;
  FNewHome.Path := ChangeFileExt(FNewHome.Path, Extension);
  FNewGeneration := DocumentGeneration + 1;
  NewForPattern(Opened.Document.LocalFile);
end;

// The pattern's own, when it has one
function TSourcesCloud.OpenFirst(const Path: string): string;
begin
  Result := ChangeFileExt(Path, Extension);
end;

function TSourcesCloud.NewPath: string;
begin
  Result := '';
  if not IsOpen and (FNewHome.Path <> '') and (DocumentGeneration = FNewGeneration) and InCloudFolder(DocumentFile) then
    Result := FNewHome.Path;
end;

function TSourcesCloud.SaveNew: boolean;
begin
  if (FWork <> cwNone) or (NewPath = '') then
    Exit(False);
  FTarget := Default(TCloudDocument);
  FTarget.Home := FNewHome;
  Result := Start(cwSave);
end;

function TSourcesCloud.Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
begin
  Result := Assigned(FOnAsk) and FOnAsk(Question, Names, FHere);
end;

function TSourcesCloud.TargetPath(const FileName: string): string;
begin
  Result := CloudPathIn(CloudFolderOf(FTarget.Home.Path), FileName);
end;

procedure TSourcesCloud.StartKeeping(const Folder: string; Filter: TKeepFilter);
begin
  FreeAndNil(FKeep);
  FKeep := TKeepTogether.Create(Sources, OwnSet, DocumentFile, Folder, Filter);
  FKeep.OnAsk := @Ask;
end;

function TSourcesCloud.SaveAsks: boolean;
begin
  if FWork <> cwNone then
    Exit(True);
  StartKeeping(ExtractFileDir(DocumentFile), nil);
  Result := not FKeep.Settled;
end;

procedure TSourcesCloud.StartSave;
begin
  FHere := False;
  FSending := False;
  FNext := 0;
  FUsed := UsedPaths;
  // A place this computer cannot hold is refused by the save
  StartKeeping(ExtractFileDir(CloudLocalFile(FTarget.Home)), nil);
  NextStep;
end;

procedure TSourcesCloud.NextStep;
var
  FileName, Text: string;
begin
  // Or another document was opened meanwhile
  if FCancelled or (DocumentGeneration <> FGeneration) then
  begin
    EndWork(haAborted, '');
    Exit;
  end;
  if FKeep.NextLook(FileName, Text) then
  begin
    FWorker.LookAt(TargetPath(FileName), Text);
    Exit;
  end;
  if (FNext = 0) and not FSending and not FKeep.AskToSave then
  begin
    EndWork(haRefused, Format(NotSavedText, [ExtractFileName(FTarget.Home.Path)]), False, True);
    Exit;
  end;
  if not NextFile then
    Send;
end;

// Fetches the files used as they are there, then sends the others: False once
// there are no more
function TSourcesCloud.NextFile: boolean;
var
  Kept: TKeptFile;
begin
  while (FNext < FKeep.Count) or not FSending do
  begin
    if FNext = FKeep.Count then
    begin
      FSending := True;
      FNext := 0;
      Continue;
    end;
    Kept := FKeep.Files[FNext];
    Inc(FNext);
    // One in its place has no text
    if (Kept.Text = '') or (Kept.Write <> FSending) then
      Continue;
    if FSending then
      FWorker.Save(NewCloudDocument(FAccount, TargetPath(Kept.Name)), Kept.Text)
    else
      FWorker.Open(TargetPath(Kept.Name));
    Exit(True);
  end;
  Result := False;
end;

procedure TSourcesCloud.Send;
var
  LocalFile: string;
begin
  if ChangeOpen then
  begin
    EndWork(haRefused, rsDocumentChangeOpen);
    Exit;
  end;
  // A file it has come to use since has no place there yet
  if string.Join(LineEnding, FUsed) <> string.Join(LineEnding, UsedPaths) then
  begin
    StartSave;
    Exit;
  end;
  LocalFile := CloudLocalFile(FTarget.Home);
  FKeep.GetMoves(ExtractFileDir(LocalFile), FFromFiles, FToFiles);
  FText := TextFor(LocalFile, FFromFiles, FToFiles);
  KeepWork;
  FWorker.Save(FTarget, FText);
end;

procedure TSourcesCloud.SaveStep(const Outcome: TCloudResult);
const
  STATES: array[TCloudPlaceState] of TKeepState = (ksFree, ksSameText, ksOtherText);
var
  FileName: string;
begin
  if (Outcome.Job = cjSave) and (Outcome.Document.Home.Path = FTarget.Home.Path) then
    Settle(Outcome)
  else if Outcome.Answer = haDone then
  begin
    if Outcome.Job = cjLook then
      FKeep.Found(STATES[Outcome.Place.State]);
    NextStep;
  end
  else if Outcome.Answer in [haSignedOut, haNotReached, haAborted] then
    EndWork(Outcome.Answer, Outcome.Message)
  else
  begin
    // About a file it uses, so not an answer about the document
    if Outcome.Job = cjSave then
      FileName := Outcome.Document.Home.Path
    else if Outcome.Job = cjLook then
      FileName := Outcome.Place.Path
    else
      FileName := FKeep.Files[FNext - 1].Name;
    FileName := ExtractFileName(FileName);
    if Outcome.Answer in [haChanged, haExists, haMissing, haFolderGone] then
      EndWork(haRefused, Format(rsCloudSourceChanged, [FileName]))
    else
      EndWork(haRefused, Format(rsCloudSourceRefused, [FileName, Outcome.Message]));
  end;
end;

procedure TSourcesCloud.TakeSaved;
begin
  SavedAs(FHome.LocalFile, FText, FFromFiles, FToFiles);
end;

function TSourcesCloud.ReadWork(out Unsaved: TUnsavedWork): boolean;

  // Where a file it uses is to be, once it is sent
  function PlaceOf(const Path: string): string;
  var
    Index: integer;
  begin
    Result := Path;
    if Sending then
      for Index := 0 to High(FFromFiles) do
        if SameFileName(FFromFiles[Index], ExpandFileName(Path)) then
          Result := FToFiles[Index];
  end;

var
  Place, Path: string;
begin
  Unsaved := Default(TUnsavedWork);
  Result := not ChangeOpen;
  if not Result then
    Exit;
  Unsaved.Cloud := WorkPlace;
  if Unsaved.Cloud.Host <> '' then
  begin
    Place := CloudLocalFile(CloudHome(Unsaved.Cloud.Host, Unsaved.Cloud.User, Unsaved.Cloud.Path));
    AddCopy(Unsaved, Place);
  end
  // With no version, so it is known to be new
  else if NewPath <> '' then
  begin
    Unsaved.Cloud.Host := FNewHome.Origin;
    Unsaved.Cloud.User := FNewHome.User;
    Unsaved.Cloud.Path := FNewHome.Path;
  end
  else if (DocumentFile <> '') and not InCloudFolder(DocumentFile) then
  begin
    Unsaved.FileName := ExpandFileName(DocumentFile);
    if FileText <> '' then
      Unsaved.BaseHash := BackupHash(FileText);
  end;
  // As it is sent, but with what was changed since
  if Sending then
    Unsaved.Text := TextFor(Place, FFromFiles, FToFiles)
  else
    Unsaved.Text := SnapshotText;
  for Path in UsedPaths do
    AddCopy(Unsaved, PlaceOf(Path));
end;

function TSourcesCloud.LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean;
var
  HomeBefore: TCloudHome;
  GenerationBefore: integer;
begin
  HomeBefore := FNewHome;
  GenerationBefore := FNewGeneration;
  // Known before the document tells the window of its new file
  if (Unsaved.Cloud.Path <> '') and WorkNeverSaved(Unsaved) then
  begin
    FNewHome := FHome.Home;
    FNewGeneration := DocumentGeneration + 1;
    FHome := Default(TCloudDocument);
  end;
  Result := OpenUnsaved(FileName, Unsaved.Text, WorkFileChanged(Unsaved), ErrorMessage);
  if Result then
    Exit;
  FNewHome := HomeBefore;
  FNewGeneration := GenerationBefore;
end;

// Writes what FKeep says is to be written in Folder, on this computer
function TSourcesCloud.KeepHere(const Folder: string; out ErrorMessage: string; out Declined: boolean): boolean;
var
  FileName, Text, There: string;
  State: TKeepState;
  Index: integer;
  Kept: TKeptFile;
begin
  ErrorMessage := '';
  while FKeep.NextLook(FileName, Text) do
  begin
    FileName := ConcatPaths([Folder, FileName]);
    State := ksOtherText;
    if not FileExists(FileName) then
      State := ksFree
    else if ReadTextFile(FileName, There, ErrorMessage) and (There = Text) then
      State := ksSameText;
    FKeep.Found(State);
  end;
  ErrorMessage := '';
  Declined := not FKeep.AskToSave;
  Result := not Declined;
  for Index := 0 to FKeep.Count - 1 do
  begin
    Kept := FKeep.Files[Index];
    if Result and Kept.Write then
      Result := WriteUserFile(ConcatPaths([Folder, Kept.Name]), Kept.Text, ErrorMessage);
  end;
end;

function TSourcesCloud.SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
var
  FullName, Folder, Text: string;
  FromFiles, ToFiles: TStringArray;
begin
  Declined := False;
  FullName := ExpandFileName(FileName);
  if InCloudFolder(FullName) then
  begin
    ErrorMessage := rsCloudNoFolderHere;
    Exit(False);
  end;
  FHere := True;
  Folder := ExtractFileDir(FullName);
  StartKeeping(Folder, @InCloudFolder);
  Result := KeepHere(Folder, ErrorMessage, Declined);
  if not Result then
    Exit;
  FKeep.GetMoves(Folder, FromFiles, ToFiles);
  Text := TextFor(FullName, FromFiles, ToFiles);
  Result := WriteUserFile(FullName, Text, ErrorMessage);
  if Result then
    SavedAs(FullName, Text, FromFiles, ToFiles);
end;

end.
