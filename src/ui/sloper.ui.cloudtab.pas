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

// Connects a window's document in cloud storage (TDocumentCloud) with the
// Cloud tab in its side panel: the tab's buttons, the save keys,
// waiting, and what to do after a save that was not done. What differs between
// the apps goes through events.
unit Sloper.UI.CloudTab;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, ActnList, LMessages, Sloper.Net.CloudTask, Sloper.UI.DocumentCloud, Sloper.UI.CloudBrowser,
  Sloper.UI.RecentMenu, Sloper.UI.SideTabs, Sloper.Core.RecentFiles;

type
  TCloudCheckEvent = function: boolean of object;
  // Waiting: the user cannot go on working during the save
  TCloudReadyEvent = function(Waiting: boolean): boolean of object;
  TCloudNoticeEvent = procedure of object;
  TCloudSayEvent = procedure(const Text: string) of object;
  TCloudNameEvent = function: string of object;

  TCloudTab = class
  private
    FForm: TCustomForm;
    FCloud: TDocumentCloud;
    FFiles: TCloudBrowser;
    // The list of the dialog for a second file, while it is open
    FChooser: TCloudBrowser;
    FAddress: string;
    FSaveAction, FSaveAsAction: TAction;
    // How the last work ended, for whoever waits for it
    FEnded: TCloudEnd;
    FWaiting: boolean;
    FRecent: TRecentMenu;
    FOpeningRecent: boolean;
    FSide: TSideTabs;
    // Whether Preferences shows the tab, and whether something led to it since
    FWanted, FLedTo: boolean;
    FOnDiscard, FOnSaveHere, FOnConnect: TCloudCheckEvent;
    FOnReady: TCloudReadyEvent;
    FOnOpening, FOnOpened, FOnMerged, FOnShowTab, FOnAccount: TCloudNoticeEvent;
    FOnSay: TCloudSayEvent;
    FOnName: TCloudNameEvent;
    procedure SetRecent(AValue: TRecentMenu);
    procedure SetWanted(AValue: boolean);
    procedure ShowIcon;
    procedure ShowTab;
    procedure OpenRecent(const Recent: TRecentFile);
    procedure Remember;
    procedure AppActivated(Sender: TObject);
    procedure ListFolder(Sender: TObject; const Folder: string);
    procedure Listed(const Outcome: TCloudResult);
    procedure OpenClick(Sender: TObject; const Path: string);
    procedure SaveClick(Sender: TObject);
    procedure SaveAsClick(Sender: TObject; const Path, Version: string);
    procedure ConnectClick(Sender: TObject);
    procedure StateChanged(Sender: TObject);
    procedure ChooserSignedIn(Sender: TObject);
    procedure WorkEnded(const Ended: TCloudEnd);
    procedure ShortCutKey(var Msg: TLMKey; var Handled: boolean);
    function OpenStarted(Started: boolean): boolean;
    procedure SayNotOpened;
    function SaveAgain: boolean;
    function SaveOutcome(const Ended: TCloudEnd): boolean;
    function MergeAndSave: boolean;
    procedure AskName;
    function KeysHere: boolean;
    function SaveWaiting(const Path, Version: string): boolean;
  public
    // The form and the rest are the window's, which frees this before Cloud.
    // The actions are its Save and Save As for this computer.
    constructor Create(AForm: TCustomForm; ACloud: TDocumentCloud; APanel: TCloudBrowser; ASave, ASaveAs: TAction);
    destructor Destroy; override;
    // As TCloudBrowser.SetHost
    procedure SetHost(const Address, Extension: string; const AlsoOpens: string = '');
    // Whether the user can see the tab: the host is asked only then
    procedure SetShown(Shown: boolean);
    // Preferences closed, perhaps with Cancel: what the host offers, or who is
    // signed in, may have been found to differ from what the tab shows
    procedure PreferencesClosed;
    // The document changed: Suggested is a name for it, '' while there is
    // nothing to save. The save keys follow where it is kept.
    procedure ShowDocument(const Suggested: string; Modified: boolean);
    // Each returns once it is done or was not, which the user has been told
    function Open(const Path: string): boolean;
    function OpenCopy(const LocalFile: string): boolean;
    function Save: boolean;
    // A document not saved yet, where its first save is offered
    function SaveNew: boolean;
    // A second file for the document to use, of the kind Extension. One kept in
    // the cloud, or started for a pattern there, asks there first, from where
    // the user can turn to this computer; any other asks with Dialog.
    function ChooseFile(Dialog: TOpenDialog; const Extension: string; out FileName: string): boolean;
    // Until nothing but a listing is under way
    procedure Wait;
    // As TCloudBrowser.AddFileButton
    function AddFileButton(const ACaption, AHint: string; OnPress: TNotifyEvent): TButton;
    // Shows the tab and Preferences, where the user signs in: whether they did
    function SignIn: boolean;
    // How the last work ended
    property Ended: TCloudEnd read FEnded;
    // The app's Open Recent, which then lists files in the cloud too
    property RecentFiles: TRecentMenu read FRecent write SetRecent;
    // The side panel the tab is in, whose title says who is signed in
    property SideTabs: TSideTabs read FSide write FSide;
    // Whether the user wants the tab in the side panel. It is there all the
    // same while the document is kept in the cloud, or once something leads to it.
    property Wanted: boolean read FWanted write SetWanted;
    // Opens Preferences on the host: whether the user is signed in after
    property OnConnect: TCloudCheckEvent read FOnConnect write FOnConnect;
    // Whether changes to the open document may be dropped
    property OnDiscard: TCloudCheckEvent read FOnDiscard write FOnDiscard;
    // Settles what is typed and not in the document yet; False stops the save
    property OnReady: TCloudReadyEvent read FOnReady write FOnReady;
    // Asks where on this computer, and saves there
    property OnSaveHere: TCloudCheckEvent read FOnSaveHere write FOnSaveHere;
    property OnOpening: TCloudNoticeEvent read FOnOpening write FOnOpening;
    property OnOpened: TCloudNoticeEvent read FOnOpened write FOnOpened;
    // A change made elsewhere was taken in, perhaps with conflicts to answer
    property OnMerged: TCloudNoticeEvent read FOnMerged write FOnMerged;
    // Brings the Cloud tab to the front
    property OnShowTab: TCloudNoticeEvent read FOnShowTab write FOnShowTab;
    // The user signed in, in the dialog for a second file, for the other apps to be told
    property OnAccount: TCloudNoticeEvent read FOnAccount write FOnAccount;
    property OnSay: TCloudSayEvent read FOnSay write FOnSay;
    // What the window calls its document
    property OnName: TCloudNameEvent read FOnName write FOnName;
  end;

const
  CLOUD_SECTION = 'cloud';
  EXAMPLES_SECTION = 'examples';

// Leaves out the Cloud and Examples tabs the user hides in Preferences, and
// opens the tab KeptKey. Without it, as at a first run, the examples are open
// until there is something to work on in NextKey.
procedure StartSideTabs(Tabs: TSideTabs; CloudFiles, Examples: TWinControl; const KeptKey, NextKey: string);

resourcestring
  rsCloudTabOf = 'Cloud - %s';
  rsCloudOpening = 'Opening...';
  rsCloudSaving = 'Saving %s...';
  rsCloudSaved = 'Saved %s in %s';
  rsCloudOpenFailed = 'Could not open %s:'#10'%s';

implementation

uses
  Menus, LCLType, LCLProc, Sloper.Core.Settings, Sloper.Core.Shortcuts, Sloper.Core.IconSet, Sloper.Editor.Captions, Sloper.Net.Host, Sloper.Net.CloudFiles,
  Sloper.UI.Commands, Sloper.UI.Spacing, Sloper.UI.CloudPrompts, Sloper.UI.CloudFileDialog;

procedure StartSideTabs(Tabs: TSideTabs; CloudFiles, Examples: TWinControl; const KeptKey, NextKey: string);
var
  Preferences: TPreferences;
begin
  Preferences := UserPreferences;
  Tabs.SetSectionShown(CloudFiles.Parent, Preferences.ShowCloudTab);
  Tabs.SetSectionShown(Examples.Parent, Preferences.ShowExamplesTab);
  Tabs.ActiveKey := KeptKey;
  if Tabs.ActiveKey <> KeptKey then
    Tabs.StartWith(EXAMPLES_SECTION, NextKey);
end;

constructor TCloudTab.Create(AForm: TCustomForm; ACloud: TDocumentCloud; APanel: TCloudBrowser; ASave, ASaveAs: TAction);
begin
  inherited Create;
  FForm := AForm;
  FCloud := ACloud;
  FFiles := APanel;
  FFiles.BorderSpacing.Around := ControlGap;
  FSaveAction := ASave;
  FSaveAsAction := ASaveAs;
  FWanted := UserPreferences.ShowCloudTab;
  FCloud.OnListed := @Listed;
  FCloud.OnEnded := @WorkEnded;
  FFiles.OnList := @ListFolder;
  FFiles.OnOpen := @OpenClick;
  FFiles.OnSave := @SaveClick;
  FFiles.OnSaveAs := @SaveAsClick;
  FFiles.OnConnect := @ConnectClick;
  FFiles.OnState := @StateChanged;
  FFiles.OnIsOpen := @FCloud.IsOpenAt;
  FForm.OnShortCut := @ShortCutKey;
  Application.AddOnActivateHandler(@AppActivated);
end;

destructor TCloudTab.Destroy;
begin
  Application.RemoveOnActivateHandler(@AppActivated);
  FForm.OnShortCut := nil;
  inherited Destroy;
end;

procedure TCloudTab.SetHost(const Address, Extension: string; const AlsoOpens: string);
var
  Origin, Err: string;
begin
  if not HostOrigin(Address, Origin, Err) then
    Origin := '';
  if Assigned(FRecent) then
    FRecent.Host := Origin;
  FAddress := Address;
  FCloud.Address := Address;
  FFiles.SetHost(Address, Extension, AlsoOpens);
end;

procedure TCloudTab.SetWanted(AValue: boolean);
begin
  FWanted := AValue;
  FLedTo := False;
  ShowIcon;
end;

procedure TCloudTab.ShowIcon;
begin
  if Assigned(FSide) then
    FSide.SetSectionShown(FFiles.Parent, FWanted or FLedTo or not KeysHere);
end;

procedure TCloudTab.ShowTab;
begin
  FLedTo := True;
  ShowIcon;
  FOnShowTab;
end;

procedure TCloudTab.SetShown(Shown: boolean);
begin
  FFiles.SetShown(Shown);
end;

procedure TCloudTab.PreferencesClosed;
begin
  FFiles.Refresh;
end;

// While the document is kept in the cloud, the save keys save it there: the
// menu and the toolbar, which are this computer's, let go of them
procedure TCloudTab.ShowDocument(const Suggested: string; Modified: boolean);
var
  SaveKey, SaveAsKey: TShortCut;
begin
  ShowIcon;
  FFiles.ShowFile(FCloud.OpenPath, Suggested, Modified, FCloud.NewPath);
  SaveKey := 0;
  SaveAsKey := 0;
  if KeysHere then
  begin
    SaveKey := CommandShortCut(kcSave);
    SaveAsKey := CommandShortCut(kcSaveAs);
  end;
  if FSaveAction.ShortCut = SaveKey then
    Exit;
  FSaveAction.ShortCut := SaveKey;
  FSaveAsAction.ShortCut := SaveAsKey;
  SetActionHint(FSaveAction);
  SetActionHint(FSaveAsAction);
end;

// The save keys are this computer's
function TCloudTab.KeysHere: boolean;
begin
  Result := not FCloud.IsOpen and (FCloud.NewPath = '');
end;

procedure TCloudTab.ShortCutKey(var Msg: TLMKey; var Handled: boolean);
var
  Pressed: TShortCut;
begin
  if KeysHere then
    Exit;
  Pressed := KeyToShortCut(Msg.CharCode, KeyDataToShiftState(Msg.KeyData));
  Handled := (Pressed = CommandShortCut(kcSave)) or (Pressed = CommandShortCut(kcSaveAs));
  if (Pressed = CommandShortCut(kcSave)) and FCloud.IsOpen then
    SaveClick(nil)
  else if Handled then
    AskName;
end;

procedure TCloudTab.AskName;
begin
  ShowTab;
  FFiles.AskName;
end;

// Back from the host's pages, the folder may have changed
procedure TCloudTab.AppActivated(Sender: TObject);
begin
  if Assigned(FChooser) then
    FChooser.Refresh
  else
    FFiles.Refresh;
end;

procedure TCloudTab.ListFolder(Sender: TObject; const Folder: string);
begin
  // The tab lists again once the dialog is closed
  if not Assigned(FChooser) or (Sender = FChooser) then
    FCloud.List(Folder);
end;

procedure TCloudTab.Listed(const Outcome: TCloudResult);
begin
  if Assigned(FChooser) then
    FChooser.ShowListing(Outcome)
  else
    FFiles.ShowListing(Outcome);
end;

procedure TCloudTab.WorkEnded(const Ended: TCloudEnd);
begin
  FEnded := Ended;
  // The rest is answered by what started it
  if (Ended.Work = cwSave) and not FWaiting then
    SaveOutcome(Ended);
end;

procedure TCloudTab.Wait;
begin
  if FCloud.Work in [cwOpen, cwFetch] then
    WaitForCloud(FForm, FCloud, rsCloudOpening)
  else if FCloud.Work = cwFitView then
    WaitForCloud(FForm, FCloud, Format(rsCloudSaving, [ExtractFileName(FCloud.WorkPath)]))
  else
    WaitForCloud(FForm, FCloud, Format(rsCloudSaving, [FOnName()]));
end;

function TCloudTab.AddFileButton(const ACaption, AHint: string; OnPress: TNotifyEvent): TButton;
begin
  Result := FFiles.AddFileButton(ACaption, AHint, OnPress);
end;

function TCloudTab.SignIn: boolean;
begin
  ShowTab;
  Result := FOnConnect();
end;

procedure TCloudTab.ConnectClick(Sender: TObject);
begin
  FOnConnect();
end;

procedure TCloudTab.StateChanged(Sender: TObject);
begin
  if not Assigned(FSide) then
    Exit;
  if FFiles.UserName = '' then
    FSide.SetSectionCaption(FFiles.Parent, rsIconTabCloud)
  else
    FSide.SetSectionCaption(FFiles.Parent, Format(rsCloudTabOf, [FFiles.UserName]));
end;

procedure TCloudTab.OpenClick(Sender: TObject; const Path: string);
begin
  if FOnDiscard() then
    Open(Path);
end;

function TCloudTab.Open(const Path: string): boolean;
begin
  FOnOpening;
  Result := OpenStarted(FCloud.Open(Path));
end;

function TCloudTab.OpenCopy(const LocalFile: string): boolean;
begin
  FOnOpening;
  Result := OpenStarted(FCloud.OpenCopy(LocalFile));
end;

function TCloudTab.OpenStarted(Started: boolean): boolean;
begin
  if not Started then
    Exit(False);
  Wait;
  Result := FEnded.Answer = haDone;
  if Result then
  begin
    Remember;
    FOnOpened;
  end
  // One gone from Open Recent is taken off it
  else if not (FOpeningRecent and (FEnded.Answer = haMissing)) then
    SayNotOpened;
end;

procedure TCloudTab.SayNotOpened;
begin
  if FEnded.Answer = haAborted then
    Exit;
  MessageDlg(Format(rsCloudOpenFailed, [FEnded.Path, FEnded.Message]), mtError, [mbOK], 0);
  // Where the user signs in
  if FEnded.Answer = haSignedOut then
    ShowTab;
end;

function TCloudTab.ChooseFile(Dialog: TOpenDialog; const Extension: string; out FileName: string): boolean;
var
  Chooser: TCloudFileDialog;
  Chosen: integer;
  Path, StartPath: string;
begin
  FileName := '';
  Chosen := mrOnComputer;
  if not KeysHere and (FAddress <> '') then
  begin
    if FCloud.Work <> cwNone then
      Wait;
    StartPath := FCloud.OpenPath;
    if StartPath = '' then
      StartPath := FCloud.NewPath;
    Chooser := TCloudFileDialog.CreateFor(FForm, Dialog.Title);
    try
      FChooser := Chooser.Browser;
      FChooser.OnList := @ListFolder;
      FChooser.OnSignedIn := @ChooserSignedIn;
      Chooser.Start(FAddress, Extension, StartPath);
      Chosen := Chooser.ShowModal;
      Path := Chooser.Path;
    finally
      FChooser := nil;
      FreeAndNil(Chooser);
    end;
    // What it asked for meanwhile was not listed
    FFiles.Refresh;
  end;
  if Chosen = mrOnComputer then
  begin
    Result := Dialog.Execute;
    FileName := Dialog.FileName;
    Exit;
  end;
  if (Chosen <> mrOk) or not FCloud.Fetch(Path) then
    Exit(False);
  Wait;
  Result := FEnded.Answer = haDone;
  FileName := FCloud.Fetched;
  if not Result then
    SayNotOpened;
end;

// Signed in, the tab is wanted, as after signing in from Preferences
procedure TCloudTab.ChooserSignedIn(Sender: TObject);
var
  Reason: string;
begin
  if not FWanted then
  begin
    SaveUserSignedInHost(FAddress, Reason);
    Wanted := True;
  end;
  FOnAccount;
end;

procedure TCloudTab.SetRecent(AValue: TRecentMenu);
begin
  FRecent := AValue;
  FRecent.OnOpenCloud := @OpenRecent;
end;

procedure TCloudTab.OpenRecent(const Recent: TRecentFile);
begin
  if not FOnDiscard() then
    Exit;
  FOnOpening;
  FOpeningRecent := True;
  try
    if not OpenStarted(FCloud.OpenAt(CloudHome(Recent.Host, Recent.User, Recent.Path))) and (FEnded.Answer = haMissing) then
      FRecent.Forget(Recent);
  finally
    FOpeningRecent := False;
  end;
end;

// Not a document started for a file there, which has none of its own yet
procedure TCloudTab.Remember;
var
  Recent: TRecentFile;
begin
  if not Assigned(FRecent) or not FCloud.IsOpen then
    Exit;
  Recent.Path := FCloud.OpenHome.Path;
  Recent.Host := FCloud.OpenHome.Origin;
  Recent.User := FCloud.OpenHome.User;
  Recent.Storage := FCloud.Account.StorageName;
  FRecent.RememberCloud(Recent);
end;

// The user can go on working, unless something has to be asked first
procedure TCloudTab.SaveClick(Sender: TObject);
begin
  if FCloud.SaveAsks then
    Save
  else if FOnReady(False) then
  begin
    // Before it starts, as it may end at once
    FOnSay(Format(rsCloudSaving, [FOnName()]));
    FCloud.Save;
  end;
end;

procedure TCloudTab.SaveAsClick(Sender: TObject; const Path, Version: string);
begin
  SaveWaiting(Path, Version);
end;

function TCloudTab.SaveNew: boolean;
begin
  Result := SaveWaiting('', '');
end;

// To Path, or a new one where its first save is offered when that is ''
function TCloudTab.SaveWaiting(const Path, Version: string): boolean;
var
  Started: boolean;
begin
  if FCloud.Work <> cwNone then
    Wait;
  if not FOnReady(True) then
    Exit(False);
  FWaiting := True;
  try
    if Path = '' then
      Started := FCloud.SaveNew
    else
      Started := FCloud.SaveAs(Path, Version);
    if not Started then
      Exit(False);
    Wait;
  finally
    FWaiting := False;
  end;
  Result := SaveOutcome(FEnded);
end;

function TCloudTab.Save: boolean;
begin
  if FCloud.Work <> cwNone then
    Wait;
  if not FOnReady(True) then
    Exit(False);
  FWaiting := True;
  try
    if not FCloud.Save then
      Exit(False);
    Wait;
  finally
    FWaiting := False;
  end;
  Result := SaveOutcome(FEnded);
end;

function TCloudTab.SaveAgain: boolean;
begin
  FWaiting := True;
  try
    if not FCloud.SaveAgain then
      Exit(False);
    Wait;
  finally
    FWaiting := False;
  end;
  Result := SaveOutcome(FEnded);
end;

function TCloudTab.MergeAndSave: boolean;
begin
  if not FCloud.Merge then
    Exit(False);
  Wait;
  if FEnded.Answer <> haDone then
    Exit(SaveOutcome(FEnded));
  FOnMerged;
  Result := Save;
end;

// Says how a save went and, when it was not done, does what the user chooses.
// True once the document is saved somewhere.
function TCloudTab.SaveOutcome(const Ended: TCloudEnd): boolean;
var
  SavedName, Said: string;
begin
  Result := Ended.Answer = haDone;
  SavedName := ExtractFileName(Ended.Path);
  FFiles.Refresh;
  if Result then
  begin
    Remember;
    if Ended.Restored then
      Said := Format(rsSavedPutBack, [SavedName])
    else if Ended.Message <> '' then
      Said := Ended.Message
    else
      Said := Format(rsCloudSaved, [SavedName, FCloud.Account.StorageName]);
    FOnSay(Said);
    Exit;
  end;
  FOnSay('');
  if Ended.Answer = haAborted then
    Exit;
  if Ended.Declined then
  begin
    MessageDlg(Ended.Message, mtInformation, [mbOK], 0);
    Exit;
  end;
  case AskSaveFailed(SavedName, Ended.Message, Ended.Answer, FCloud.CanMerge) of
    fcOpenThere: Open(Ended.Path);
    fcMerge: Result := MergeAndSave;
    fcTryAgain: Result := SaveAgain;
    fcSaveAsHere: Result := FOnSaveHere();
    fcSaveAsCloud: AskName;
    fcSignIn:
      if SignIn then
        Result := SaveAgain;
  end;
end;

end.
