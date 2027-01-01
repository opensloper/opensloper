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

// The user's cloud storage in the Cloud tab, as in the web's Files tab: the file
// signed in, with the sign-in, the file open there with its Save buttons, and
// a folder's list. It asks nothing of the host itself: the window lists,
// opens and saves for it, and it is told the answers. With no host set, it has
// only Connect.
unit Sloper.UI.CloudBrowser;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, StdCtrls, ExtCtrls, Sloper.Net.Account, Sloper.Net.CloudSession, Sloper.Net.CloudTask, Sloper.Net.Storage,
  Sloper.UI.Spacing, Sloper.UI.TitledFrame;

type
  TCloudFolderEvent = procedure(Sender: TObject; const Folder: string) of object;
  TCloudPathCheck = function(const Path: string): boolean of object;
  TCloudPathEvent = procedure(Sender: TObject; const Path: string) of object;
  // Version is that of the file there, '' for a new one
  TCloudSaveAsEvent = procedure(Sender: TObject; const Path, Version: string) of object;

  TCloudBrowser = class(TPanel)
  private
    FAddress: string;
    FExtension, FAlsoOpens: string;
    // The name row is to show once the folder is listed
    FNameWanted: boolean;
    FStartPath: string;
    FAccount: TCloudAccount;
    FSignedIn: boolean;
    // The host has answered since it was set
    FAnswered: boolean;
    // The folder to show, and the one the list has, until its own arrives
    FFolder, FListedFolder: string;
    // The rows of the list: '..' in a folder, its folders, then its files
    FFolders: TStringArray;
    FFiles: array of TStorageFile;
    FShown: boolean;
    FChoosing: boolean;
    FOpenPath, FOpenName: string;
    FModified: boolean;
    FTask: TAccountTask;
    FTop: TPanel;
    FOpenGroup, FListGroup: TTitledFrame;
    FStorage, FWho, FOpenState, FNotes: TLabel;
    FAccountRow, FFileRow, FFolderRow, FNameRow: TButtonRow;
    FConnect, FSignIn, FCode, FRetry, FSave, FSaveAs, FManageFile, FOpen, FManage: TButton;
    FName: TEdit;
    FList: TListBox;
    FOnList: TCloudFolderEvent;
    FOnOpen: TCloudPathEvent;
    FOnSave, FOnConnect, FOnState: TNotifyEvent;
    FOnSaveAs: TCloudSaveAsEvent;
    FOnSignedIn: TNotifyEvent;
    FOnIsOpen: TCloudPathCheck;
    function AddGroup: TTitledFrame;
    function AddRow(Host: TWinControl): TButtonRow;
    function AddButton(Row: TButtonRow; const ACaption: string; OnPress: TNotifyEvent): TButton;
    function AddText(Host: TWinControl): TLabel;
    function Naming: boolean;
    procedure ShowNaming(Shown: boolean);
    function StorageName: string;
    function UpRows: integer;
    function ChosenFolder: integer;
    function ChosenFile: integer;
    function CanOpen: boolean;
    procedure ShowAccount;
    procedure ShowOpenFile;
    procedure ShowState;
    procedure StackRows(Host: TWinControl);
    procedure ShowFolder;
    procedure ListFolder(const Folder: string);
    procedure OpenManage(const Path: string);
    procedure ConnectClick(Sender: TObject);
    procedure SignInClick(Sender: TObject);
    procedure CodeClick(Sender: TObject);
    procedure RetryClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure SaveAsClick(Sender: TObject);
    procedure ManageFileClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure ManageClick(Sender: TObject);
    procedure NameSaveClick(Sender: TObject);
    procedure NameCancelClick(Sender: TObject);
    procedure NameKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure ListSelectionChange(Sender: TObject; User: boolean);
    procedure ListKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure ListDoubleClick(Sender: TObject);
    procedure Choose;
    procedure StartSignIn;
    function OpenBrowser(const Url: string): boolean;
    function AskCode(const Problem: string; out Code: string): boolean;
    procedure SignInDone(Task: TAccountAction; const Status: TAccountStatus);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The host's address in the settings, the kind of file saved and listed,
    // and another kind listed to open
    procedure SetHost(const Address, Extension: string; const AlsoOpens: string = '');
    // Whether the user can see it: nothing is asked of the host until then
    procedure SetShown(Shown: boolean);
    // Only to choose a file, in a dialog: without what is about the one open,
    // with Open in the dialog's row, and signing in here instead of Connect
    procedure ChooseOnly(Buttons: TButtonRow);
    // Lists the folder again, when it is seen
    procedure Refresh;
    // The answer to OnList
    procedure ShowListing(const Outcome: TCloudResult);
    // The file open: Path in the cloud, or '' when it is kept elsewhere; the
    // name to suggest for it, '' while there is nothing to save. StartPath is
    // where the first save of a new one is offered, whose folder is shown.
    procedure ShowFile(const Path, AName: string; Modified: boolean; const StartPath: string = '');
    // Shows the name row, to save in the folder shown
    procedure AskName;
    // Who is signed in, '' for nobody
    function UserName: string;
    // A button of the app's own after those for the file open
    function AddFileButton(const ACaption, AHint: string; OnPress: TNotifyEvent): TButton;
    // The user asks to set the host or sign in
    property OnConnect: TNotifyEvent read FOnConnect write FOnConnect;
    property OnList: TCloudFolderEvent read FOnList write FOnList;
    property OnOpen: TCloudPathEvent read FOnOpen write FOnOpen;
    property OnSave: TNotifyEvent read FOnSave write FOnSave;
    property OnSaveAs: TCloudSaveAsEvent read FOnSaveAs write FOnSaveAs;
    // The user signed in here, for the other apps to be told
    property OnSignedIn: TNotifyEvent read FOnSignedIn write FOnSignedIn;
    // What is shown changed, such as who is signed in
    property OnState: TNotifyEvent read FOnState write FOnState;
    // Whether a path of the account shown is the file open, not another
    // user's of that name: saving over any other is asked about
    property OnIsOpen: TCloudPathCheck read FOnIsOpen write FOnIsOpen;
  end;

resourcestring
  rsCloudStorage = 'Cloud Storage';
  rsCloudConnect = 'Connect...';
  rsCloudConnectHint = 'Choose a site that keeps your files for you, and sign in to it';
  rsCloudLooking = 'Looking...';
  rsCloudFolderRow = '%s/';
  rsCloudNoFile = 'No File';
  rsCloudFileSaved = 'Saved';
  rsCloudFileNotSaved = 'Has changes not saved yet';
  rsCloudFilesTop = 'Files: /';
  rsCloudFilesIn = 'Files: ./%s';

implementation

uses
  LCLType, LCLIntf, Dialogs, Sloper.Editor.Captions, Sloper.Net.Host, Sloper.UI.Preferences;

const
  LIST_MIN_HEIGHT96 = 90;
  UP_ROW = '..';

constructor TCloudBrowser.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  SpaceChildren(Self);
  // From the top down, the list taking what is left
  FTop := TPanel.Create(Self);
  FTop.Parent := Self;
  FTop.Align := alTop;
  FTop.BevelOuter := bvNone;
  FTop.AutoSize := True;
  FManage := TButton.Create(Self);
  FManage.Parent := FTop;
  FManage.Align := alRight;
  FManage.AutoSize := True;
  FManage.Caption := rsCloudManage;
  FManage.OnClick := @ManageClick;
  FStorage := AddText(FTop);
  FStorage.Align := alClient;
  FStorage.Layout := tlCenter;
  FWho := AddText(Self);
  FAccountRow := AddRow(Self);
  FConnect := AddButton(FAccountRow, rsCloudConnect, @ConnectClick);
  FConnect.Hint := rsCloudConnectHint;
  FConnect.ShowHint := True;
  FSignIn := AddButton(FAccountRow, rsPreferencesCloudSignIn, @SignInClick);
  FSignIn.Visible := False;
  FCode := AddButton(FAccountRow, rsPreferencesCloudUseCode, @CodeClick);
  FCode.Hint := rsPreferencesCloudUseCodeHint;
  FCode.ShowHint := True;
  FRetry := AddButton(FAccountRow, rsCloudTryAgain, @RetryClick);
  FRetry.Visible := False;
  FOpenGroup := AddGroup;
  FOpenGroup.Align := alTop;
  FOpenGroup.AutoSize := True;
  FOpenGroup.ShowHint := True;
  FOpenState := AddText(FOpenGroup);
  FFileRow := AddRow(FOpenGroup);
  FSave := AddButton(FFileRow, rsCloudSave, @SaveClick);
  FSaveAs := AddButton(FFileRow, rsCloudSaveAs, @SaveAsClick);
  FManageFile := AddButton(FFileRow, rsManageFile, @ManageFileClick);
  FListGroup := AddGroup;
  FListGroup.Align := alClient;
  FListGroup.ShowHint := True;
  FFolderRow := AddRow(FListGroup);
  FOpen := AddButton(FFolderRow, rsCloudOpen, @OpenClick);
  FNotes := AddText(FListGroup);
  FName := TEdit.Create(Self);
  FName.Parent := FListGroup;
  FName.Align := alBottom;
  FName.TextHint := rsCloudName;
  FName.OnKeyDown := @NameKeyDown;
  FNameRow := AddRow(FListGroup);
  FNameRow.Align := alBottom;
  AddButton(FNameRow, rsCloudSave, @NameSaveClick);
  AddButton(FNameRow, rsCloudCancel, @NameCancelClick);
  ShowNaming(False);
  FList := TListBox.Create(Self);
  FList.Parent := FListGroup;
  FList.Align := alClient;
  FList.Constraints.MinHeight := Scale96ToFont(LIST_MIN_HEIGHT96);
  FList.OnSelectionChange := @ListSelectionChange;
  FList.OnKeyDown := @ListKeyDown;
  FList.OnDblClick := @ListDoubleClick;
  ShowState;
end;

destructor TCloudBrowser.Destroy;
begin
  // It may still wait for the browser, so it is left to end by itself
  if Assigned(FTask) then
    FTask.Forget;
  inherited Destroy;
end;

// A frame, whose title is a path
function TCloudBrowser.AddGroup: TTitledFrame;
begin
  Result := TTitledFrame.Create(Self);
  Result.Parent := Self;
end;

function TCloudBrowser.AddRow(Host: TWinControl): TButtonRow;
begin
  Result := TButtonRow.Create(Self);
  Result.Parent := Host;
  Result.Align := alTop;
end;

function TCloudBrowser.AddButton(Row: TButtonRow; const ACaption: string; OnPress: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Row;
  Result.AutoSize := True;
  Result.Caption := ACaption;
  Result.OnClick := OnPress;
end;

function TCloudBrowser.AddText(Host: TWinControl): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Host;
  Result.Align := alTop;
  Result.WordWrap := True;
  // It shows file names and the host's own text
  Result.ShowAccelChar := False;
end;

function TCloudBrowser.Naming: boolean;
begin
  Result := FName.Visible;
end;

procedure TCloudBrowser.ShowNaming(Shown: boolean);
begin
  FName.Visible := Shown;
  FNameRow.Visible := Shown;
end;

function TCloudBrowser.StorageName: string;
begin
  Result := FAccount.StorageName;
  if Result = '' then
    Result := rsCloudStorage;
end;

procedure TCloudBrowser.SetHost(const Address, Extension: string; const AlsoOpens: string);
begin
  FAlsoOpens := AlsoOpens;
  FExtension := Extension;
  if Address <> FAddress then
  begin
    FAddress := Address;
    FAccount := Default(TCloudAccount);
    FFolder := '';
    FListedFolder := '';
    FSignedIn := False;
    FAnswered := False;
    FFolders := nil;
    FFiles := nil;
    FList.Items.Clear;
    FWho.Caption := '';
    FNotes.Caption := '';
    ShowNaming(False);
    if Assigned(FTask) then
      FTask.Cancel;
  end;
  ShowState;
  Refresh;
end;

procedure TCloudBrowser.SetShown(Shown: boolean);
var
  Appeared: boolean;
begin
  Appeared := Shown and not FShown;
  FShown := Shown;
  if Appeared then
    Refresh;
end;

procedure TCloudBrowser.ChooseOnly(Buttons: TButtonRow);
begin
  FChoosing := True;
  FOpen.Parent := Buttons;
  ShowState;
end;

procedure TCloudBrowser.Refresh;
begin
  if FShown then
    ListFolder(FFolder);
end;

procedure TCloudBrowser.ListFolder(const Folder: string);
begin
  if (FAddress = '') or Assigned(FTask) or not Assigned(FOnList) then
    Exit;
  if not FAnswered then
  begin
    FWho.Caption := rsCloudLooking;
    ShowState;
  end;
  FOnList(Self, Folder);
end;

procedure TCloudBrowser.ShowListing(const Outcome: TCloudResult);

  function Opens(const FileName: string): boolean;
  var
    Extension: string;
  begin
    Extension := ExtractFileExt(FileName);
    Result := SameText(Extension, FExtension) or ((FAlsoOpens <> '') and SameText(Extension, FAlsoOpens));
  end;

var
  Item: TStorageFile;
  First: boolean;
begin
  // Stopped for something else, which lists again after
  if Outcome.Answer = haAborted then
    Exit;
  FAnswered := True;
  FAccount := Outcome.Account;
  FNotes.Caption := '';
  First := not FSignedIn;
  FSignedIn := Outcome.Account.User <> '';
  if Outcome.Answer = haDone then
  begin
    FFolder := Outcome.Folder;
    FFolders := Outcome.Listing.Folders;
    FFiles := nil;
    for Item in Outcome.Listing.Files do
      if Opens(Item.Name) then
        Insert(Item, FFiles, Length(FFiles));
    ShowFolder;
  end
  else if (Outcome.Answer = haMissing) and (Outcome.Folder <> '') then
  begin
    // A folder gone since: the top instead
    FFolder := '';
    ShowState;
    ListFolder('');
    Exit;
  end
  else if FSignedIn then
    FNotes.Caption := Outcome.Message;
  if FSignedIn then
    FWho.Caption := Format(rsCloudSignedInAs, [FAccount.User])
  else if (Outcome.Answer = haSignedOut) and not FChoosing then
    // Connect says it
    FWho.Caption := ''
  else
    FWho.Caption := Outcome.Message;
  FRetry.Visible := not (Outcome.Answer in [haDone, haSignedOut]);
  FSignIn.Visible := (Outcome.Answer = haSignedOut) and FChoosing;
  ShowState;
  if FNameWanted and (Outcome.Answer = haDone) then
    AskName
  else if FChoosing and First and FList.CanFocus then
    FList.SetFocus;
end;

// What was chosen stays chosen when it is still there
procedure TCloudBrowser.ShowFolder;
var
  Rows: TStringList;
  FolderName, Chosen: string;
  Item: TStorageFile;
begin
  Chosen := '';
  if FList.ItemIndex >= 0 then
    Chosen := FList.Items[FList.ItemIndex];
  Rows := TStringList.Create;
  try
    FListedFolder := FFolder;
    if FListedFolder <> '' then
      Rows.Add(UP_ROW);
    for FolderName in FFolders do
      Rows.Add(Format(rsCloudFolderRow, [FolderName]));
    for Item in FFiles do
      Rows.Add(Item.Name);
    if Rows.Count = UpRows then
      Rows.Add(rsCloudEmpty);
    if not FList.Items.Equals(Rows) then
    begin
      FList.Items.Assign(Rows);
      FList.ItemIndex := Rows.IndexOf(Chosen);
    end;
  finally
    FreeAndNil(Rows);
  end;
end;

// How many rows '..' takes
function TCloudBrowser.UpRows: integer;
begin
  Result := Ord(FListedFolder <> '');
end;

// The index in FFolders of the row chosen, or -1
function TCloudBrowser.ChosenFolder: integer;
begin
  Result := FList.ItemIndex - UpRows;
  if (Result < 0) or (Result > High(FFolders)) then
    Result := -1;
end;

// The index in FFiles of the row chosen, or -1
function TCloudBrowser.ChosenFile: integer;
begin
  Result := FList.ItemIndex - UpRows - Length(FFolders);
  if (Result < 0) or (Result > High(FFiles)) then
    Result := -1;
end;

function TCloudBrowser.CanOpen: boolean;
begin
  Result := not Naming and ((FList.ItemIndex >= 0) and (FList.ItemIndex < UpRows) or (ChosenFolder >= 0) or (ChosenFile >= 0));
end;

function TCloudBrowser.UserName: string;
begin
  Result := '';
  if FSignedIn then
    Result := FAccount.User;
end;

// Whose storage it is or, while nobody is signed in, how to
procedure TCloudBrowser.ShowAccount;
begin
  FTop.Visible := FSignedIn;
  FStorage.Caption := StorageName;
  FManage.Visible := FAccount.ManageUrl <> '';
  // The tab's title says who is signed in
  FWho.Visible := (FAddress <> '') and (FWho.Caption <> '') and (FChoosing or not FSignedIn);
  FConnect.Visible := not FSignedIn and not FChoosing and (FAnswered or (FAddress = ''));
  if Assigned(FTask) then
    FSignIn.Caption := rsPreferencesCloudStop
  else
    FSignIn.Caption := rsPreferencesCloudSignIn;
  FCode.Visible := Assigned(FTask);
  FSignIn.Visible := FSignIn.Visible or Assigned(FTask);
  FRetry.Visible := (FAddress <> '') and FRetry.Visible and not Assigned(FTask);
  FAccountRow.Visible := FConnect.Visible or FSignIn.Visible or FRetry.Visible;
end;

procedure TCloudBrowser.ShowOpenFile;
begin
  FOpenGroup.Visible := FSignedIn and not FChoosing;
  FOpenState.Visible := FOpenPath <> '';
  if FOpenPath = '' then
    FOpenGroup.Caption := rsCloudNoFile
  else
    FOpenGroup.Caption := FOpenPath;
  FOpenGroup.Hint := FOpenPath;
  if FModified then
    FOpenState.Caption := rsCloudFileNotSaved
  else
    FOpenState.Caption := rsCloudFileSaved;
  FSave.Enabled := (FOpenName <> '') and not Naming;
  FSave.Hint := Format(rsFilesSaveHint, [StorageName]);
  FSave.ShowHint := True;
  FSaveAs.Enabled := (FOpenName <> '') and not Naming;
  FSaveAs.Hint := Format(rsFilesSaveAsHint, [StorageName]);
  FSaveAs.ShowHint := True;
  FManageFile.Visible := (FAccount.ManageUrl <> '') and (FOpenPath <> '');
end;

procedure TCloudBrowser.ShowState;
begin
  ShowAccount;
  ShowOpenFile;
  FListGroup.Visible := FSignedIn;
  if FFolder = '' then
    FListGroup.Caption := rsCloudFilesTop
  else
    FListGroup.Caption := Format(rsCloudFilesIn, [FFolder]);
  FListGroup.Hint := FFolder;
  FFolderRow.Visible := not FChoosing;
  FOpen.Enabled := CanOpen;
  FNotes.Visible := FNotes.Caption <> '';
  StackRows(FOpenGroup);
  StackRows(FListGroup);
  StackRows(Self);
  FAccountRow.MatchWidths;
  FFileRow.MatchWidths;
  FFolderRow.MatchWidths;
  if Assigned(FOnState) then
    FOnState(Self);
end;

// Host's rows from the top down in the order they were made: aligned ones are
// ordered by where they are, which one hidden and shown again has lost
procedure TCloudBrowser.StackRows(Host: TWinControl);
var
  Index, Below: integer;
begin
  Host.DisableAlign;
  try
    Below := 0;
    for Index := 0 to ComponentCount - 1 do
      if (Components[Index] is TControl) and (TControl(Components[Index]).Parent = Host) and
        (TControl(Components[Index]).Align = alTop) then
      begin
        TControl(Components[Index]).Top := Below;
        Inc(Below, TControl(Components[Index]).Height + 1);
      end;
    if Host = FName.Parent then
    begin
      FName.Top := Host.Height;
      FNameRow.Top := FName.Top + FName.Height + 1;
    end;
  finally
    Host.EnableAlign;
  end;
end;

procedure TCloudBrowser.ShowFile(const Path, AName: string; Modified: boolean; const StartPath: string);
var
  Place: string;
  Moved: boolean;
begin
  Place := Path;
  Moved := (Path <> '') and (Path <> FOpenPath);
  if Path = '' then
  begin
    Place := StartPath;
    Moved := (StartPath <> '') and (StartPath <> FStartPath);
  end;
  FStartPath := StartPath;
  // Save as was asked of the file shown before
  if Naming and ((Path <> FOpenPath) or (AName <> FOpenName)) then
    ShowNaming(False);
  FOpenPath := Path;
  FOpenName := AName;
  FModified := Modified;
  if Moved then
    FFolder := CloudFolderOf(Place);
  ShowState;
  if Moved then
    Refresh;
end;

procedure TCloudBrowser.AskName;
begin
  // When the tab has just appeared, its folder is not listed yet
  FNameWanted := not FSignedIn and (FOpenName <> '');
  if not FSignedIn or (FOpenName = '') then
    Exit;
  ShowNaming(True);
  FNameRow.MatchWidths;
  FName.Text := FOpenName;
  ShowState;
  if FName.CanFocus then
    FName.SetFocus;
  FName.SelectAll;
end;

procedure TCloudBrowser.NameSaveClick(Sender: TObject);
var
  Path, Version: string;
  Item: TStorageFile;
begin
  Path := Trim(FName.Text);
  if (Path <> '') and not SameText(ExtractFileExt(Path), FExtension) then
    Path := Path + FExtension;
  Path := CloudPathIn(FFolder, Path);
  if (Trim(FName.Text) = '') or not IsStoragePath(Path) or (LastDelimiter('*?"<>|', Path) > 0) then
  begin
    FNotes.Caption := rsCloudBadName;
    ShowState;
    Exit;
  end;
  Version := '';
  for Item in FFiles do
    if Item.Path = Path then
      Version := Item.Version;
  if (Version <> '') and not (Assigned(FOnIsOpen) and FOnIsOpen(Path)) and
    (MessageDlg(Format(rsCloudReplace, [ExtractFileName(Path)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  NameCancelClick(nil);
  if Assigned(FOnSaveAs) then
    FOnSaveAs(Self, Path, Version);
end;

procedure TCloudBrowser.NameCancelClick(Sender: TObject);
begin
  ShowNaming(False);
  FNotes.Caption := '';
  ShowState;
end;

procedure TCloudBrowser.NameKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  if Key = VK_RETURN then
    NameSaveClick(nil)
  else if Key = VK_ESCAPE then
    NameCancelClick(nil)
  else
    Exit;
  Key := 0;
end;

procedure TCloudBrowser.SaveClick(Sender: TObject);
begin
  if FOpenPath = '' then
    AskName
  else if Assigned(FOnSave) then
    FOnSave(Self);
end;

procedure TCloudBrowser.SaveAsClick(Sender: TObject);
begin
  AskName;
end;

// The host's page for the user's files, at a folder or file
procedure TCloudBrowser.OpenManage(const Path: string);
var
  Join: string;
begin
  Join := '?';
  if Pos('?', FAccount.ManageUrl) > 0 then
    Join := '&';
  OpenURL(FAccount.ManageUrl + Join + 'path=' + EncodeParameter(Path));
end;

procedure TCloudBrowser.ManageFileClick(Sender: TObject);
begin
  OpenManage(FOpenPath);
end;

procedure TCloudBrowser.ManageClick(Sender: TObject);
begin
  OpenManage(FFolder);
end;

procedure TCloudBrowser.OpenClick(Sender: TObject);
begin
  Choose;
end;

// Says so each time, as the answer may be the same again
procedure TCloudBrowser.RetryClick(Sender: TObject);
begin
  if FSignedIn then
    FNotes.Caption := rsCloudLooking
  else
    FWho.Caption := rsCloudLooking;
  ShowState;
  Refresh;
end;

procedure TCloudBrowser.ListSelectionChange(Sender: TObject; User: boolean);
begin
  if Naming and (ChosenFile >= 0) then
    FName.Text := FFiles[ChosenFile].Name;
  FOpen.Enabled := CanOpen;
end;

procedure TCloudBrowser.ListKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
  if (Key <> VK_RETURN) or (Shift <> []) then
    Exit;
  Key := 0;
  Choose;
end;

// Not on the empty space under the last one
procedure TCloudBrowser.ListDoubleClick(Sender: TObject);
begin
  if FList.ItemAtPos(FList.ScreenToClient(Mouse.CursorPos), True) >= 0 then
    Choose;
end;

procedure TCloudBrowser.Choose;
begin
  if (FList.ItemIndex >= 0) and (FList.ItemIndex < UpRows) then
    ListFolder(CloudFolderOf(FListedFolder))
  else if ChosenFolder >= 0 then
    ListFolder(CloudPathIn(FListedFolder, FFolders[ChosenFolder]))
  else if (ChosenFile >= 0) and Naming then
    NameSaveClick(nil)
  else if (ChosenFile >= 0) and Assigned(FOnOpen) then
    FOnOpen(Self, FFiles[ChosenFile].Path);
end;

procedure TCloudBrowser.StartSignIn;
begin
  if Assigned(FTask) or (FAddress = '') then
    Exit;
  FWho.Caption := rsPreferencesCloudWaiting;
  FTask := TAccountTask.Create(acSignIn, FAddress, @SignInDone, @OpenBrowser, @AskCode);
  FCode.Enabled := False;
  ShowState;
end;

function TCloudBrowser.AddFileButton(const ACaption, AHint: string; OnPress: TNotifyEvent): TButton;
begin
  Result := AddButton(FFileRow, ACaption, OnPress);
  Result.Hint := AHint;
  Result.ShowHint := True;
end;

procedure TCloudBrowser.ConnectClick(Sender: TObject);
begin
  if Assigned(FOnConnect) then
    FOnConnect(Self);
end;

procedure TCloudBrowser.SignInClick(Sender: TObject);
begin
  if Assigned(FTask) then
    FTask.Cancel
  else
    StartSignIn;
end;

function TCloudBrowser.OpenBrowser(const Url: string): boolean;
begin
  Result := OpenURL(Url);
  FCode.Enabled := Result and FTask.CanTypeCode;
end;

function TCloudBrowser.AskCode(const Problem: string; out Code: string): boolean;
begin
  FCode.Enabled := False;
  Result := AskSignInCode(Problem, Code);
end;

procedure TCloudBrowser.CodeClick(Sender: TObject);
begin
  FCode.Enabled := False;
  FTask.UseTypedCode;
end;

procedure TCloudBrowser.SignInDone(Task: TAccountAction; const Status: TAccountStatus);
begin
  FTask := nil;
  FWho.Caption := Status.Text;
  FSignIn.Visible := not Status.SignedIn;
  ShowState;
  if not Status.SignedIn then
    Exit;
  Refresh;
  if Assigned(FOnSignedIn) then
    FOnSignedIn(Self);
end;

end.
