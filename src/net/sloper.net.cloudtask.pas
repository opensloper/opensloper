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

// Runs a window's TCloudSession on a thread, so that no request freezes the
// window: one at a time, each with a way to stop it, and its result given on
// the main thread. No LCL dependency.
unit Sloper.Net.CloudTask;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Net.Host, Sloper.Net.Storage, Sloper.Net.CloudFiles, Sloper.Net.CloudSession;

type
  TCloudJob = (cjList, cjOpen, cjSave, cjLook, cjChangeSet);

  TCloudResult = record
    Job: TCloudJob;
    // haAborted after Stop
    Answer: THostAnswer;
    // For the user: why not done, or for a save done, what went wrong after
    Message: string;
    Account: TCloudAccount;
    // cjList: the folder asked for, and what is in it
    Folder: string;
    Listing: TStorageListing;
    // cjOpen
    Opened: TCloudOpened;
    // cjSave: to be kept whether it was saved or not
    Document: TCloudDocument;
    Restored: boolean;
    // cjLook
    Place: TCloudPlace;
    // cjChangeSet
    SetChange: TCloudSetChange;
  end;

  TCloudDone = procedure(const Outcome: TCloudResult) of object;

  // A window's requests for cloud files. Used on the main thread alone.
  TCloudWorker = class
  private
    FAddress: string;
    FFiles: TCloudFiles;
    FSession: TCloudSession;
    FThread: TThread;
    FBusy: boolean;
    FOnDone: TCloudDone;
    // What the thread is asked, and gives back; the main thread's when not busy
    FOutcome: TCloudResult;
    FText: string;
    function Start(const Asked: TCloudResult; const Text: string): boolean;
    // On the thread
    procedure Run;
    procedure CallDone;
  public
    constructor Create(AOnDone: TCloudDone);
    // Stops what is under way, waits for it to end and says nothing of it,
    // then lets go of the working copies. A window that is saving asks first.
    destructor Destroy; override;
    // Each is False, and does nothing, while another is under way
    function List(const Folder: string): boolean;
    function Open(const Path: string): boolean;
    function Save(const Document: TCloudDocument; const Text: string): boolean;
    // As TCloudSession.LookAt and ChangeSet
    function LookAt(const Path, Text: string): boolean;
    function ChangeSet(const Change: TCloudSetChange): boolean;
    procedure Stop;
    // Until just before OnDone is called, which may start the next
    property Busy: boolean read FBusy;
    // The host's address in the settings; taken up by the next request
    property Address: string read FAddress write FAddress;
    // For an app that is given a working copy to open
    property Files: TCloudFiles read FFiles;
  end;

implementation

type
  TCloudThread = class(TThread)
  private
    FWorker: TCloudWorker;
  protected
    procedure Execute; override;
  public
    constructor Create(AWorker: TCloudWorker);
  end;

constructor TCloudThread.Create(AWorker: TCloudWorker);
begin
  FWorker := AWorker;
  inherited Create(False);
end;

procedure TCloudThread.Execute;
begin
  FWorker.Run;
  // Not Synchronize: the call may start the next request, which first waits
  // for this thread to end
  Queue(Self, @FWorker.CallDone);
end;

constructor TCloudWorker.Create(AOnDone: TCloudDone);
begin
  inherited Create;
  FOnDone := AOnDone;
  FFiles := TCloudFiles.Create;
  FSession := TCloudSession.Create(FFiles);
end;

destructor TCloudWorker.Destroy;
begin
  // Waiting for the thread runs the calls it has queued
  FOnDone := nil;
  Stop;
  FreeAndNil(FThread);
  FreeAndNil(FSession);
  FreeAndNil(FFiles);
  inherited Destroy;
end;

function TCloudWorker.Start(const Asked: TCloudResult; const Text: string): boolean;
begin
  Result := not FBusy;
  if not Result then
    Exit;
  // The last one's, which has done its work
  FreeAndNil(FThread);
  FBusy := True;
  FOutcome := Asked;
  FText := Text;
  FSession.Address := FAddress;
  FSession.Reset;
  FThread := TCloudThread.Create(Self);
end;

function TCloudWorker.List(const Folder: string): boolean;
var
  Asked: TCloudResult;
begin
  Asked := Default(TCloudResult);
  Asked.Job := cjList;
  Asked.Folder := Folder;
  Result := Start(Asked, '');
end;

function TCloudWorker.Open(const Path: string): boolean;
var
  Asked: TCloudResult;
begin
  Asked := Default(TCloudResult);
  Asked.Job := cjOpen;
  Asked.Opened.Document.Home.Path := Path;
  Result := Start(Asked, '');
end;

function TCloudWorker.Save(const Document: TCloudDocument; const Text: string): boolean;
var
  Asked: TCloudResult;
begin
  Asked := Default(TCloudResult);
  Asked.Job := cjSave;
  Asked.Document := Document;
  Result := Start(Asked, Text);
end;

function TCloudWorker.LookAt(const Path, Text: string): boolean;
var
  Asked: TCloudResult;
begin
  Asked := Default(TCloudResult);
  Asked.Job := cjLook;
  Asked.Place.Path := Path;
  Result := Start(Asked, Text);
end;

function TCloudWorker.ChangeSet(const Change: TCloudSetChange): boolean;
var
  Asked: TCloudResult;
begin
  Asked := Default(TCloudResult);
  Asked.Job := cjChangeSet;
  Asked.SetChange := Change;
  Result := Start(Asked, '');
end;

procedure TCloudWorker.Stop;
begin
  if FBusy then
    FSession.Abort;
end;

procedure TCloudWorker.Run;
var
  Path: string;
begin
  try
    case FOutcome.Job of
      cjList: FOutcome.Answer := FSession.List(FOutcome.Folder, FOutcome.Listing, FOutcome.Message);
      cjOpen:
      begin
        Path := FOutcome.Opened.Document.Home.Path;
        FOutcome.Answer := FSession.Open(Path, FOutcome.Opened, FOutcome.Message);
      end;
      cjSave: FOutcome.Answer := FSession.Save(FOutcome.Document, FText, FOutcome.Restored, FOutcome.Message);
      cjLook:
      begin
        Path := FOutcome.Place.Path;
        FOutcome.Answer := FSession.LookAt(Path, FText, FOutcome.Place, FOutcome.Message);
      end;
      cjChangeSet: FOutcome.Answer := FSession.ChangeSet(FOutcome.SetChange, FOutcome.Message);
    end;
  except
    on Failure: Exception do
    begin
      FOutcome.Answer := haRefused;
      FOutcome.Message := Failure.Message;
    end;
  end;
  FOutcome.Account := FSession.Account;
end;

procedure TCloudWorker.CallDone;
var
  Outcome: TCloudResult;
begin
  // A copy, as the call may start the next
  Outcome := FOutcome;
  FOutcome := Default(TCloudResult);
  FText := '';
  FBusy := False;
  if Assigned(FOnDone) then
    FOnDone(Outcome);
end;

end.
