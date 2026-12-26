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

// A window's layout and cloud storage (issue #521): what TDocumentCloud does,
// with the patterns the layout reads, and their measurement files, kept in the
// layout's folder, as the web does. A pattern there starts a new layout.
unit Sloper.UI.LayoutCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Output.LayoutDocument, Sloper.Editor.KeepTogether, Sloper.Net.Host, Sloper.Net.CloudSession, Sloper.Net.CloudTask,
  Sloper.UI.DocumentCloud;

type
  // Here: the layout is saved on this computer, else in the cloud
  TLayoutAskEvent = function(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;

  TLayoutCloud = class(TDocumentCloud)
  private
    FDocument: TLayoutDocument;
    // The layout started for a pattern of the cloud: where its first save is
    // offered, and which document it was
    FNewPath: string;
    FNewGeneration: integer;
    // The save under way: the files to go with it, those the document read
    // when it began, and those still to fetch or send, by index
    FKeep: TKeepTogether;
    FUsed: TStringArray;
    FNext: integer;
    FSending: boolean;
    FFromFiles, FToFiles: TStringArray;
    FHere: boolean;
    FOnAsk: TLayoutAskEvent;
    function Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
    function TargetPath(const FileName: string): string;
    procedure StartKeeping(const Folder: string; Filter: TKeepFilter);
    procedure NextStep;
    function NextFile: boolean;
    procedure Send;
    function KeepHere(const Folder: string; out ErrorMessage: string; out Declined: boolean): boolean;
  protected
    function DocumentFile: string; override;
    function DocumentGeneration: integer; override;
    function LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean; override;
    function OpenFirst(const Path: string): string; override;
    procedure StartSave; override;
    procedure SaveStep(const Outcome: TCloudResult); override;
    procedure TakeSaved; override;
  public
    // The document is the window's, which frees this first
    constructor Create(ADocument: TLayoutDocument);
    destructor Destroy; override;
    function NewPath: string; override;
    // A file it uses is not in its folder yet
    function SaveAsks: boolean; override;
    // Saves the layout on this computer, with copies beside it of the files
    // it uses from the cloud. Declined when the user does not want those.
    function SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
    property OnAsk: TLayoutAskEvent read FOnAsk write FOnAsk;
  end;

resourcestring
  rsCloudSourceChanged = '%s was changed in cloud storage meanwhile. Try again.';
  // A file the layout uses, and why it was not saved
  rsCloudSourceRefused = '%s: %s';

implementation

uses
  Sloper.Core.JSON, Sloper.Document.PatternDocument, Sloper.Editor.Captions, Sloper.Net.CloudFiles, Sloper.Output.Layout;

constructor TLayoutCloud.Create(ADocument: TLayoutDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FDocument.Layout.UnnamedFolder := CloudFolder;
end;

destructor TLayoutCloud.Destroy;
begin
  inherited Destroy;
  FreeAndNil(FKeep);
end;

function TLayoutCloud.DocumentFile: string;
begin
  Result := FDocument.Layout.FileName;
end;

function TLayoutCloud.DocumentGeneration: integer;
begin
  Result := FDocument.Generation;
end;

function TLayoutCloud.LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  Result := True;
  if SameText(ExtractFileExt(Opened.Document.Home.Path), LAYOUT_EXTENSION) then
    Exit(FDocument.Open(Opened.Document.LocalFile, ErrorMessage));
  // Known before the document tells the window of its new layout
  FNewPath := ChangeFileExt(Opened.Document.Home.Path, LAYOUT_EXTENSION);
  FNewGeneration := FDocument.Generation + 1;
  FDocument.NewForPattern(Opened.Document.LocalFile);
end;

// The pattern's layout, when it has one
function TLayoutCloud.OpenFirst(const Path: string): string;
begin
  Result := ChangeFileExt(Path, LAYOUT_EXTENSION);
end;

function TLayoutCloud.NewPath: string;
begin
  Result := '';
  if not IsOpen and (FNewPath <> '') and (FDocument.Generation = FNewGeneration) and InCloudFolder(DocumentFile) then
    Result := FNewPath;
end;

function TLayoutCloud.Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
begin
  Result := Assigned(FOnAsk) and FOnAsk(Question, Names, FHere);
end;

function TLayoutCloud.TargetPath(const FileName: string): string;
begin
  Result := CloudPathIn(CloudFolderOf(FTarget.Home.Path), FileName);
end;

procedure TLayoutCloud.StartKeeping(const Folder: string; Filter: TKeepFilter);
begin
  FreeAndNil(FKeep);
  FKeep := TKeepTogether.Create(FDocument.Layout.Sources, DocumentFile, Folder, Filter);
  FKeep.OnAsk := @Ask;
end;

function TLayoutCloud.SaveAsks: boolean;
begin
  if FWork <> cwNone then
    Exit(True);
  StartKeeping(ExtractFileDir(DocumentFile), nil);
  Result := not FKeep.Settled;
end;

procedure TLayoutCloud.StartSave;
begin
  FHere := False;
  FSending := False;
  FNext := 0;
  FUsed := FDocument.Layout.UsedSourcePaths;
  // A place this computer cannot hold is refused by the save
  StartKeeping(ExtractFileDir(CloudLocalFile(FTarget.Home)), nil);
  NextStep;
end;

procedure TLayoutCloud.NextStep;
var
  FileName, Text: string;
begin
  // Or another layout was opened meanwhile
  if FCancelled or (FDocument.Generation <> FGeneration) then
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
    EndWork(haRefused, Format(rsCloudSourcesNotSaved, [ExtractFileName(FTarget.Home.Path)]), False, True);
    Exit;
  end;
  if not NextFile then
    Send;
end;

// Fetches the files used as they are there, then sends the others: False once
// there are no more
function TLayoutCloud.NextFile: boolean;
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

procedure TLayoutCloud.Send;
var
  LocalFile: string;
begin
  if FDocument.ChangeOpen then
  begin
    EndWork(haRefused, rsDocumentChangeOpen);
    Exit;
  end;
  // A file it has come to use since has no place there yet
  if string.Join(LineEnding, FUsed) <> string.Join(LineEnding, FDocument.Layout.UsedSourcePaths) then
  begin
    StartSave;
    Exit;
  end;
  LocalFile := CloudLocalFile(FTarget.Home);
  FKeep.GetMoves(ExtractFileDir(LocalFile), FFromFiles, FToFiles);
  FText := FDocument.TextFor(LocalFile, FFromFiles, FToFiles);
  FWorker.Save(FTarget, FText);
end;

procedure TLayoutCloud.SaveStep(const Outcome: TCloudResult);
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
    // About a file it uses, so not an answer about the layout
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

procedure TLayoutCloud.TakeSaved;
begin
  FDocument.SavedAs(FHome.LocalFile, FText, FFromFiles, FToFiles);
end;

// Writes what FKeep says is to be written in Folder, on this computer
function TLayoutCloud.KeepHere(const Folder: string; out ErrorMessage: string; out Declined: boolean): boolean;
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
      Result := WriteTextFileAtomic(ConcatPaths([Folder, Kept.Name]), Kept.Text, ErrorMessage);
  end;
end;

function TLayoutCloud.SaveHere(const FileName: string; out ErrorMessage: string; out Declined: boolean): boolean;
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
  Text := FDocument.TextFor(FullName, FromFiles, ToFiles);
  Result := WriteTextFileAtomic(FullName, Text, ErrorMessage);
  if Result then
    FDocument.SavedAs(FullName, Text, FromFiles, ToFiles);
end;

end.
