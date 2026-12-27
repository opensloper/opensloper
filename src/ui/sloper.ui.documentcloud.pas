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

// A window's document and cloud storage (issue #521): opening one kept there,
// saving to it, and listing its folders, one at a time. Each app has a
// descendant for its kind of document. Events tell the window how it went and
// ask what must be asked, so there are no windows here and tests can answer.
unit Sloper.UI.DocumentCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Backups, Sloper.Net.Host, Sloper.Net.CloudFiles, Sloper.Net.CloudSession, Sloper.Net.CloudTask;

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

  // cwChangeSet: edits to a pattern's measurement file. cwMerge: taking in a
  // change made elsewhere. cwFitView: saving a drape's fit view beside it.
  // cwFetch: a second file for the document to use.
  TCloudWork = (cwNone, cwOpen, cwSave, cwChangeSet, cwMerge, cwFitView, cwFetch);

  TCloudEnd = record
    Work: TCloudWork;
    Answer: THostAnswer;
    // For the user: why not done, or for a save done, what went wrong after
    Message: string;
    // The file's path in the cloud
    Path: string;
    // The file was gone there, and was put back
    Restored: boolean;
    // The document was kept somewhere else before
    Moved: boolean;
    // The user did not want its measurement file kept with it
    Declined: boolean;
  end;

  TCloudEndEvent = procedure(const Ended: TCloudEnd) of object;
  TCloudKeepEvent = procedure of object;

  TDocumentCloud = class
  private
    // The worker is on a listing, which an opening or a save stops
    FListing: boolean;
    FListWanted: boolean;
    FListFolder: string;
    FOpenPath: string;
    // The file whose working copy was asked for, when it was one and not a path
    FOpenHome: TCloudHome;
    FFetchPath, FFetched: string;
    FOnListed: TCloudDone;
    FOnEnded: TCloudEndEvent;
    FOnKeepWork: TCloudKeepEvent;
    function GetAddress: string;
    procedure SetAddress(const AValue: string);
    procedure WorkerDone(const Outcome: TCloudResult);
    procedure OpenDone(const Outcome: TCloudResult);
    procedure StartWork;
    procedure StartList;
  protected
    FWorker: TCloudWorker;
    FAccount: TCloudAccount;
    // The open document's place in the cloud, while its file is the copy of it
    FHome: TCloudDocument;
    FWork: TCloudWork;
    FCancelled: boolean;
    // The save under way, or the last one, to try again; and the text sent
    FTarget: TCloudDocument;
    FText: string;
    FGeneration: integer;
    // Where the document was kept when it began
    FSavedFrom: string;
    FMoved: boolean;
    // The window's document: its file, and a number that changes with each
    // document it opens
    function DocumentFile: string; virtual; abstract;
    function DocumentGeneration: integer; virtual; abstract;
    // Puts what was opened, whose working copy is written, in the document
    function LoadOpened(const Opened: TCloudOpened; out ErrorMessage: string): boolean; virtual; abstract;
    // Called with FTarget, and with FGeneration and FMoved set
    procedure StartSave; virtual; abstract;
    // The worker's answers to a save
    procedure SaveStep(const Outcome: TCloudResult); virtual; abstract;
    // The file to look for first when a working copy of Path is given; when
    // there is none, Path itself is opened
    function OpenFirst(const Path: string): string; virtual;
    // Any other work a descendant has
    procedure StartOther; virtual;
    procedure OtherDone(const Outcome: TCloudResult); virtual;
    function OtherPath: string; virtual;
    // The cloud has the document: from now on its file is the copy of that.
    // FHome is set, and it is still the document that was sent.
    procedure TakeSaved; virtual; abstract;
    procedure Settle(const Outcome: TCloudResult);
    // The document as a backup keeps it, with the files that would be gone
    // after a crash. False in the middle of a change. Its name may be left out.
    function ReadWork(out Unsaved: TUnsavedWork): boolean; virtual; abstract;
    // Opens it as the document of FileName, or as one never saved for '',
    // counted as not saved from the first notification on. FHome is set. On
    // failure the open document is unchanged.
    function LoadWork(const Unsaved: TUnsavedWork; const FileName: string; out ErrorMessage: string): boolean; virtual; abstract;
    // Call once FText is set, just before it is sent
    procedure KeepWork;
    // The document itself is on its way, or its answer is awaited
    function Sending: boolean;
    // For a backup: where the document is kept in the cloud, or is being saved
    // to, with the hash of a text perhaps saved. No Host when it is not there.
    function WorkPlace: TBackupCloud;
    // Adds the working copy LocalFile to Unsaved, unless it is no such file.
    // Work not in the cloud itself is given whose the file is, with no path.
    procedure AddCopy(var Unsaved: TUnsavedWork; const LocalFile: string);
    // Writes the working copies Unsaved holds again, where there are none, and
    // makes its place the document's. The host is not asked. FHome is
    // changed, also on failure.
    function PutBack(const Unsaved: TUnsavedWork; out ErrorMessage: string): boolean;
    function Start(Work: TCloudWork): boolean;
    procedure EndWork(Answer: THostAnswer; const Message: string; Restored: boolean = False; Declined: boolean = False);
  public
    constructor Create;
    // Stops what is under way
    destructor Destroy; override;
    // The answer comes to OnListed, after what is under way
    procedure List(const Folder: string);
    // Each is False, and does nothing, while another is under way; the end
    // comes to OnEnded. Opening replaces the window's document.
    function Open(const Path: string): boolean;
    // The cloud file that a working copy, as another app gives it, is of
    function OpenCopy(const LocalFile: string): boolean;
    // The file kept there, unless someone else is signed in now
    function OpenAt(const AHome: TCloudHome): boolean;
    // The newest version of another file, and of those it names, for the open
    // document to use; Fetched is then its working copy
    function Fetch(const Path: string): boolean;
    property Fetched: string read FFetched;
    // To where the open document is kept in the cloud
    function Save: boolean;
    // To Path, over Version of the file there when the user agreed to replace it
    function SaveAs(const Path, Version: string): boolean;
    // The first save of a document started for a file of the cloud: to NewPath,
    // in the storage of whoever that file belongs to
    function SaveNew: boolean; virtual;
    // The last save, which was not done, while its document is still open and
    // has not been saved somewhere else since
    function SaveAgain: boolean;
    // After a save refused as changed elsewhere: whether that change can be
    // taken into the document, and doing so
    function CanMerge: boolean; virtual;
    function Merge: boolean;
    procedure Stop;
    // Whether the document has changes that are not saved
    function Modified: boolean; virtual; abstract;
    // As DocumentGeneration
    function Generation: integer;
    // The document for a backup, and one a backup kept, opened as not saved
    // without asking the host. On failure the open one is unchanged.
    function GetWork(out Unsaved: TUnsavedWork): boolean;
    function OpenWork(const Unsaved: TUnsavedWork; out ErrorMessage: string): boolean;
    // What to call the storage the open document is in
    function StorageName: string;
    // Whether the open document is kept in the cloud, and its path there
    function IsOpen: boolean;
    function OpenPath: string;
    // Whether that is Path in the storage of whoever is signed in now
    function IsOpenAt(const Path: string): boolean;
    // Whose it is and where, while it is open
    property OpenHome: TCloudHome read FHome.Home;
    // Where to offer the first save of a document started for a file of the
    // cloud; '' for any other
    function NewPath: string; virtual;
    // Saving it means asking something first, so the user cannot go on working
    function SaveAsks: boolean; virtual;
    // The path in the cloud of the file the work under way is about
    function WorkPath: string;
    // cwNone when nothing but a listing is under way
    property Work: TCloudWork read FWork;
    property Account: TCloudAccount read FAccount;
    // The host's address in the settings; '' for none
    property Address: string read GetAddress write SetAddress;
    property OnListed: TCloudDone read FOnListed write FOnListed;
    property OnEnded: TCloudEndEvent read FOnEnded write FOnEnded;
    // Just before the document is sent, and again when it was not saved:
    // the time to back up what is not saved yet
    property OnKeepWork: TCloudKeepEvent read FOnKeepWork write FOnKeepWork;
  end;

resourcestring
  rsCloudNoFolderHere = 'That folder holds copies of cloud files and is emptied. Choose another.';
  rsCloudCopyGone = '%s could not be found in cloud storage. Open the pattern again.';

implementation

uses
  Sloper.Core.JSON, Sloper.Editor.Captions;

constructor TDocumentCloud.Create;
begin
  inherited Create;
  // The copies are personal, so what a crash left goes when an app starts
  CleanCloudFolder;
  FWorker := TCloudWorker.Create(@WorkerDone);
end;

destructor TDocumentCloud.Destroy;
begin
  FreeAndNil(FWorker);
  inherited Destroy;
end;

function TDocumentCloud.GetAddress: string;
begin
  Result := FWorker.Address;
end;

procedure TDocumentCloud.SetAddress(const AValue: string);
begin
  if AValue = FWorker.Address then
    Exit;
  FWorker.Address := AValue;
  FAccount := Default(TCloudAccount);
end;

function TDocumentCloud.IsOpen: boolean;
begin
  Result := (FHome.LocalFile <> '') and (FHome.LocalFile = DocumentFile);
end;

function TDocumentCloud.OpenPath: string;
begin
  Result := '';
  if IsOpen then
    Result := FHome.Home.Path;
end;

function TDocumentCloud.IsOpenAt(const Path: string): boolean;
begin
  Result := IsOpen and (Path = FHome.Home.Path) and (FAccount.Origin = FHome.Home.Origin) and (FAccount.User = FHome.Home.User);
end;

function TDocumentCloud.SaveNew: boolean;
begin
  Result := False;
end;

function TDocumentCloud.SaveAsks: boolean;
begin
  Result := False;
end;

function TDocumentCloud.NewPath: string;
begin
  Result := '';
end;

function TDocumentCloud.OpenFirst(const Path: string): string;
begin
  Result := Path;
end;

function TDocumentCloud.CanMerge: boolean;
begin
  Result := False;
end;

function TDocumentCloud.Merge: boolean;
begin
  Result := CanMerge and Start(cwMerge);
end;

procedure TDocumentCloud.StartOther;
begin
  EndWork(haRefused, '');
end;

procedure TDocumentCloud.OtherDone(const Outcome: TCloudResult);
begin
  EndWork(Outcome.Answer, Outcome.Message);
end;

function TDocumentCloud.OtherPath: string;
begin
  Result := FHome.Home.Path;
end;

procedure TDocumentCloud.List(const Folder: string);
begin
  FListFolder := Folder;
  FListWanted := True;
  if FListing then
    FWorker.Stop
  else if FWork = cwNone then
    StartList;
end;

procedure TDocumentCloud.StartList;
begin
  FListWanted := False;
  FListing := FWorker.List(FListFolder);
end;

function TDocumentCloud.Open(const Path: string): boolean;
begin
  if FWork <> cwNone then
    Exit(False);
  FOpenPath := Path;
  FOpenHome := Default(TCloudHome);
  Result := Start(cwOpen);
end;

function TDocumentCloud.OpenCopy(const LocalFile: string): boolean;
var
  Home: TCloudHome;
begin
  if (FWork <> cwNone) or not FindCloudHome(LocalFile, Home) then
    Exit(False);
  FOpenPath := OpenFirst(Home.Path);
  FOpenHome := Home;
  Result := Start(cwOpen);
end;

function TDocumentCloud.OpenAt(const AHome: TCloudHome): boolean;
begin
  if FWork <> cwNone then
    Exit(False);
  FOpenPath := AHome.Path;
  FOpenHome := AHome;
  Result := Start(cwOpen);
end;

function TDocumentCloud.Fetch(const Path: string): boolean;
begin
  if FWork <> cwNone then
    Exit(False);
  FFetchPath := Path;
  FFetched := '';
  Result := Start(cwFetch);
end;

function TDocumentCloud.Save: boolean;
begin
  if (FWork <> cwNone) or not IsOpen then
    Exit(False);
  FTarget := FHome;
  Result := Start(cwSave);
end;

function TDocumentCloud.SaveAs(const Path, Version: string): boolean;
begin
  if FWork <> cwNone then
    Exit(False);
  FTarget := NewCloudDocument(FAccount, Path, Version);
  // Over itself: from the version it is based on, so a change made elsewhere is kept
  if IsOpenAt(Path) then
    FTarget := FHome;
  Result := Start(cwSave);
end;

function TDocumentCloud.SaveAgain: boolean;
begin
  // Another document opened since must not go over that file
  Result := (FTarget.Home.Path <> '') and (DocumentGeneration = FGeneration) and (DocumentFile = FSavedFrom) and Start(cwSave);
end;

function TDocumentCloud.Start(Work: TCloudWork): boolean;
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

procedure TDocumentCloud.Stop;
begin
  if FWork = cwNone then
    Exit;
  FCancelled := True;
  FWorker.Stop;
end;

procedure TDocumentCloud.StartWork;
begin
  case FWork of
    cwOpen: FWorker.Open(FOpenPath);
    cwFetch: FWorker.Open(FFetchPath);
    cwSave:
    begin
      FGeneration := DocumentGeneration;
      FSavedFrom := DocumentFile;
      FMoved := not IsOpen or (FHome.Home.Path <> FTarget.Home.Path);
      StartSave;
    end;
    else
      StartOther;
  end;
end;

procedure TDocumentCloud.WorkerDone(const Outcome: TCloudResult);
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
    cwFetch:
    begin
      if Outcome.Answer = haDone then
        FFetched := Outcome.Opened.Document.LocalFile;
      EndWork(Outcome.Answer, Outcome.Message);
    end;
    cwSave:
      // Before anything is asked about the files that go with it, or sent
      if (Outcome.Answer = haDone) and ((Outcome.Account.User <> FTarget.Home.User) or (Outcome.Account.Origin <> FTarget.Home.Origin)) then
        EndWork(haRefused, Format(rsCloudOtherUser, [FTarget.Home.Path, FTarget.Home.User, FTarget.Home.Origin]))
      else
        SaveStep(Outcome);
    else
      OtherDone(Outcome);
  end;
end;

procedure TDocumentCloud.OpenDone(const Outcome: TCloudResult);
var
  Before: TCloudDocument;
  Err: string;
begin
  // Of the same path, but of whoever is signed in now
  if (FOpenHome.Path <> '') and (Outcome.Answer in [haDone, haMissing]) and
    ((Outcome.Account.User <> FOpenHome.User) or (Outcome.Account.Origin <> FOpenHome.Origin)) then
  begin
    EndWork(haRefused, Format(rsCloudOtherUser, [FOpenHome.Path, FOpenHome.User, FOpenHome.Origin]));
    Exit;
  end;
  if (Outcome.Answer = haMissing) and (FOpenHome.Path <> '') and (FOpenPath <> FOpenHome.Path) and not FCancelled then
  begin
    FOpenPath := FOpenHome.Path;
    FWorker.Open(FOpenPath);
    Exit;
  end;
  if Outcome.Answer <> haDone then
  begin
    EndWork(Outcome.Answer, Outcome.Message);
    Exit;
  end;
  // Known before the document tells the window of its new file
  Before := FHome;
  FHome := Outcome.Opened.Document;
  if LoadOpened(Outcome.Opened, Err) then
    EndWork(haDone, '')
  else
  begin
    FHome := Before;
    EndWork(haRefused, Err);
  end;
end;

// The answer to the save of the document itself, which ends the work
procedure TDocumentCloud.Settle(const Outcome: TCloudResult);
begin
  FTarget := Outcome.Document;
  // Also when not done: whether it was saved may have to be asked first, and
  // one before it may have been found to be, which gave a newer version
  if not FMoved and IsOpen then
  begin
    FHome.UnsureHash := FTarget.UnsureHash;
    FHome.Version := FTarget.Version;
  end;
  // Unless another was opened meanwhile, as by an assistant
  if (Outcome.Answer = haDone) and (DocumentGeneration = FGeneration) then
  begin
    FHome := FTarget;
    FHome.LocalFile := CloudLocalFile(FTarget.Home);
    TakeSaved;
  end;
  EndWork(Outcome.Answer, Outcome.Message, Outcome.Restored);
end;

procedure TDocumentCloud.KeepWork;
begin
  if Assigned(FOnKeepWork) then
    FOnKeepWork();
end;

function TDocumentCloud.Sending: boolean;
begin
  Result := (FWork = cwSave) and (FText <> '');
end;

function TDocumentCloud.WorkPlace: TBackupCloud;
var
  Kept: TCloudDocument;
  Hash, Err: string;
begin
  Result := Default(TBackupCloud);
  if Sending then
    Kept := FTarget
  else if IsOpen then
    Kept := FHome
  else
    Exit;
  Result.Host := Kept.Home.Origin;
  Result.User := Kept.Home.User;
  Result.Path := Kept.Home.Path;
  Result.Version := Kept.Version;
  Result.PendingHash := Kept.UnsureHash;
  // With the one before, which this save finds out about first
  if Sending and TextHash(FText, Hash, Err) then
    Result.PendingHash := AddHash(Kept.UnsureHash, Hash);
end;

procedure TDocumentCloud.AddCopy(var Unsaved: TUnsavedWork; const LocalFile: string);
var
  Home: TCloudHome;
  Used: TBackupFile;
  Err: string;
begin
  if not FindCloudHome(LocalFile, Home) or not ReadTextFile(LocalFile, Used.Text, Err) then
    Exit;
  if Unsaved.Cloud.Host = '' then
  begin
    Unsaved.Cloud.Host := Home.Origin;
    Unsaved.Cloud.User := Home.User;
  end;
  if (Unsaved.Cloud.Host <> Home.Origin) or (Unsaved.Cloud.User <> Home.User) then
    Exit;
  Used.Path := Home.Path;
  Used.Version := CloudVersion(LocalFile, Used.Text);
  Insert(Used, Unsaved.Files, Length(Unsaved.Files));
end;

function TDocumentCloud.PutBack(const Unsaved: TUnsavedWork; out ErrorMessage: string): boolean;
var
  Used: TBackupFile;
  Unused: string;
begin
  ErrorMessage := '';
  if Unsaved.Cloud.Host = '' then
    Exit(True);
  for Used in Unsaved.Files do
    if not FWorker.Files.WriteMissing(CloudHome(Unsaved.Cloud.Host, Unsaved.Cloud.User, Used.Path), Used.Text, Used.Version, Unused, ErrorMessage) then
      Exit(False);
  if Unsaved.Cloud.Path = '' then
    Exit(True);
  // Its place must be one this computer can hold, also when no copy of the
  // document was kept, as before its first save there
  Result := CanKeepHere(Unsaved.Cloud.Path, ErrorMessage) and FWorker.Files.Hold(ErrorMessage);
  if not Result then
    Exit;
  FHome := Default(TCloudDocument);
  FHome.Home := CloudHome(Unsaved.Cloud.Host, Unsaved.Cloud.User, Unsaved.Cloud.Path);
  FHome.Version := Unsaved.Cloud.Version;
  FHome.LocalFile := CloudLocalFile(FHome.Home);
  FHome.UnsureHash := Unsaved.Cloud.PendingHash;
end;

function TDocumentCloud.Generation: integer;
begin
  Result := DocumentGeneration;
end;

function TDocumentCloud.GetWork(out Unsaved: TUnsavedWork): boolean;
begin
  Result := ReadWork(Unsaved);
  if DocumentFile <> '' then
    Unsaved.Name := ExtractFileName(DocumentFile)
  else if Unsaved.Cloud.Path <> '' then
    Unsaved.Name := ExtractFileName(SetDirSeparators(Unsaved.Cloud.Path))
  else if Unsaved.Name = '' then
    Unsaved.Name := rsUntitled;
end;

function TDocumentCloud.OpenWork(const Unsaved: TUnsavedWork; out ErrorMessage: string): boolean;
var
  Before: TCloudDocument;
  FileName: string;
begin
  ErrorMessage := '';
  if FWork <> cwNone then
    Exit(False);
  Before := FHome;
  Result := PutBack(Unsaved, ErrorMessage);
  if Result then
  begin
    FileName := Unsaved.FileName;
    if Unsaved.Cloud.Path <> '' then
      FileName := FHome.LocalFile;
    Result := LoadWork(Unsaved, FileName, ErrorMessage);
  end;
  if not Result then
    FHome := Before;
end;

function TDocumentCloud.StorageName: string;
begin
  Result := FAccount.StorageName;
  // Work opened from a backup, before the host has been asked
  if Result = '' then
    Result := FHome.Home.Origin;
end;

function TDocumentCloud.WorkPath: string;
begin
  case FWork of
    cwNone: Result := '';
    cwOpen: Result := FOpenPath;
    cwFetch: Result := FFetchPath;
    cwSave: Result := FTarget.Home.Path;
    else
      Result := OtherPath;
  end;
end;

procedure TDocumentCloud.EndWork(Answer: THostAnswer; const Message: string; Restored: boolean; Declined: boolean);
var
  Ended: TCloudEnd;
begin
  Ended := Default(TCloudEnd);
  Ended.Work := FWork;
  Ended.Answer := Answer;
  Ended.Message := Message;
  Ended.Path := WorkPath;
  Ended.Restored := Restored;
  Ended.Moved := FMoved and (FWork = cwSave);
  Ended.Declined := Declined;
  FWork := cwNone;
  FText := '';
  if (Ended.Work = cwSave) and (Answer <> haDone) then
    KeepWork;
  if Assigned(FOnEnded) then
    FOnEnded(Ended);
  if FListWanted and (FWork = cwNone) and not FListing then
    StartList;
end;

end.
