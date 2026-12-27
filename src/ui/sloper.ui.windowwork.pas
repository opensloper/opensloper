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
// Backs up the work in one window that is not saved, and offers what a crash
// left (issue #531): the keeper with its timer and the dialog, connected with
// the window's document through its cloud and Files tab, which every app has.
// The design is in documents/design/backups.md.
unit Sloper.UI.WindowWork;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, ExtCtrls, Sloper.Core.Backups, Sloper.UI.WorkKeeper, Sloper.UI.DocumentCloud, Sloper.UI.CloudTab;

type
  TWindowWork = class
  private
    FForm: TCustomForm;
    FApp: TBackupApp;
    FCloud: TDocumentCloud;
    FTab: TCloudTab;
    FKeeper: TWorkKeeper;
    FTimer: TTimer;
    procedure TimerTick(Sender: TObject);
    procedure Say(const Text: string);
    procedure OfferNow(Data: PtrInt);
    function OpenFound(const Found: TFoundWork; out ErrorMessage: string): boolean;
  public
    // The rest are the window's, which frees this first. Create it before the
    // document changes, once Tab has its events: work is opened through them,
    // as a cloud file is.
    constructor Create(AForm: TCustomForm; AnApp: TBackupApp; ACloud: TDocumentCloud; ATab: TCloudTab);
    // Leaves work that is not saved to be offered at the next start, unless
    // the user closed the window
    destructor Destroy; override;
    // Offers what a crash left, once the window is up
    procedure Offer;
    // Call at each change of the document
    procedure DocumentChanged;
    // Call when the preferences were changed, here or in another app
    procedure PreferencesChanged;
    // The user closes the window: what is not saved is not wanted. If it then
    // stays after all, as when a shutdown is called off, the next tick begins
    // again.
    procedure Closing;
  end;

implementation

uses
  Sloper.Core.Settings, Sloper.UI.WorkDialog;

constructor TWindowWork.Create(AForm: TCustomForm; AnApp: TBackupApp; ACloud: TDocumentCloud; ATab: TCloudTab);
begin
  inherited Create;
  FForm := AForm;
  FApp := AnApp;
  FCloud := ACloud;
  FTab := ATab;
  FKeeper := TWorkKeeper.Create(FApp, @UserPreferences);
  FKeeper.OnUnsaved := @FCloud.Modified;
  FKeeper.OnGeneration := @FCloud.Generation;
  FKeeper.OnGetWork := @FCloud.GetWork;
  FKeeper.OnOpenWork := @FCloud.OpenWork;
  FKeeper.OnSay := @Say;
  FCloud.OnKeepWork := @FKeeper.KeepNow;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := KEEP_TICK_MS;
  FTimer.OnTimer := @TimerTick;
end;

destructor TWindowWork.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  FCloud.OnKeepWork := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FKeeper);
  inherited Destroy;
end;

procedure TWindowWork.TimerTick(Sender: TObject);
begin
  FKeeper.Tick;
end;

procedure TWindowWork.Say(const Text: string);
begin
  FTab.OnSay(Text);
end;

procedure TWindowWork.Offer;
begin
  Application.QueueAsyncCall(@OfferNow, 0);
end;

procedure TWindowWork.OfferNow(Data: PtrInt);
begin
  if OfferUnsavedWork(FForm, FApp, UserPreferences.BackupFolder, @OpenFound) then
    FTab.OnOpened();
end;

function TWindowWork.OpenFound(const Found: TFoundWork; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  // The file the app was started with may have been worked on by an assistant
  Result := FTab.OnDiscard();
  if not Result then
    Exit;
  if FCloud.Work <> cwNone then
    FTab.Wait;
  FTab.OnOpening();
  Result := FKeeper.Open(Found, ErrorMessage);
end;

procedure TWindowWork.DocumentChanged;
begin
  FKeeper.DocumentChanged;
end;

procedure TWindowWork.PreferencesChanged;
begin
  FKeeper.PreferencesChanged;
end;

procedure TWindowWork.Closing;
begin
  FKeeper.Settled;
end;

end.
