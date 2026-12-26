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

// The Files tab, first in an app's side panel: the user guide's examples for
// that app, which come with it. The toolbar and the File menu are for the
// user's own files. Above the examples is the user's cloud storage, in an app
// that calls ShowCloud and while a host is set (see The Files tab in the
// design). The panel knows nothing of documents: the window opens what is chosen.
unit Sloper.UI.FilesPanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, StdCtrls, ExtCtrls, Sloper.Editor.Examples, Sloper.UI.CloudBrowser;

type
  TExampleEvent = procedure(Sender: TObject; const Example: TExample) of object;

  TFilesPanel = class(TPanel)
  private
    FExamples: TExampleArray;
    FList: TListBox;
    FExamplesGroup: TGroupBox;
    FCloud: TCloudBrowser;
    FOpen: TButton;
    FOnOpenExample: TExampleEvent;
    procedure ListSelectionChange(Sender: TObject; User: boolean);
    procedure ListKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure ListDoubleClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure OpenChosen;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    // The app's examples, and what the list's hint says of them
    procedure SetExamples(const Examples: TExampleArray; const AHint: string);
    // Adds the cloud's part, for the window to connect; seen once it has a host
    function AddCloud: TCloudBrowser;
    // The host's address in the settings, '' for none, and the kind of file listed
    procedure SetHost(const Address, Extension: string; const AlsoOpens: string = '');
    // The user chose an example to open
    property OnOpenExample: TExampleEvent read FOnOpenExample write FOnOpenExample;
  end;

resourcestring
  rsFilesOpen = '&Open';
  rsFilesChooseFolder = 'Choose a folder to copy the example and its files into';
  rsFilesCopyFailed = 'Could not copy %s: %s';
  rsFilesKept = 'These files were in the folder already and differ from the example''s, so they were kept as they are:';

// Asks for a folder and copies the example there with the files it reads, for a
// layout or drape, saying which files already there were kept. Path is the copy
// to open; False when the user cancelled or it failed, which was said.
function AskExampleCopy(AOwner: TComponent; const Example: TExample; out Path: string): boolean;

implementation

uses
  LCLType, Math, Dialogs, Sloper.Core.AppPaths, Sloper.Editor.Captions, Sloper.UI.Spacing;

const
  EXAMPLES_MIN_HEIGHT96 = 130;
  EXAMPLES_SHARE = 4;

function AskExampleCopy(AOwner: TComponent; const Example: TExample; out Path: string): boolean;
var
  Dialog: TSelectDirectoryDialog;
  Kept: TStringArray;
  Reason: string;
begin
  Path := '';
  Dialog := TSelectDirectoryDialog.Create(AOwner);
  try
    Dialog.Title := rsFilesChooseFolder;
    Dialog.InitialDir := TAppPaths.DefaultDocumentsDir;
    if not Dialog.Execute then
      Exit(False);
    Result := CopyExampleFiles(Example, Dialog.FileName, Path, Kept, Reason);
  finally
    FreeAndNil(Dialog);
  end;
  if not Result then
    MessageDlg(Format(rsFilesCopyFailed, [Example.Caption, Reason]), mtError, [mbOK], 0)
  else if Length(Kept) > 0 then
    MessageDlg(rsFilesKept + LineEnding + LineEnding + string.Join(LineEnding, Kept), mtInformation, [mbOK], 0);
end;

constructor TFilesPanel.Create(AOwner: TComponent);
var
  Group: TGroupBox;
  Buttons: TButtonRow;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  SpaceChildren(Self);
  Group := TGroupBox.Create(Self);
  Group.Parent := Self;
  Group.Align := alClient;
  Group.Caption := rsFilesExamples;
  SpaceChildren(Group);
  FExamplesGroup := Group;
  Buttons := TButtonRow.Create(Self);
  Buttons.Parent := Group;
  Buttons.Align := alBottom;
  FOpen := TButton.Create(Self);
  FOpen.Parent := Buttons;
  FOpen.AutoSize := True;
  FOpen.Caption := rsFilesOpen;
  FOpen.Enabled := False;
  FOpen.OnClick := @OpenClick;
  FList := TListBox.Create(Self);
  FList.Parent := Group;
  FList.Align := alClient;
  FList.ShowHint := True;
  FList.OnSelectionChange := @ListSelectionChange;
  FList.OnKeyDown := @ListKeyDown;
  FList.OnDblClick := @ListDoubleClick;
end;

procedure TFilesPanel.SetExamples(const Examples: TExampleArray; const AHint: string);
var
  Example: TExample;
begin
  FExamples := Copy(Examples);
  FList.Hint := AHint;
  FList.Items.Clear;
  for Example in FExamples do
    FList.Items.Add(Example.Caption);
  FOpen.Enabled := False;
end;

function TFilesPanel.AddCloud: TCloudBrowser;
begin
  FCloud := TCloudBrowser.Create(Self);
  FCloud.Parent := Self;
  FCloud.Align := alClient;
  FCloud.Visible := False;
  Result := FCloud;
end;

procedure TFilesPanel.SetHost(const Address, Extension: string; const AlsoOpens: string);
begin
  if Address = '' then
  begin
    FCloud.SetHost('', Extension);
    FExamplesGroup.Align := alClient;
  end
  else
  begin
    FExamplesGroup.Align := alBottom;
    Resize;
    FCloud.SetHost(Address, Extension, AlsoOpens);
  end;
end;

// The examples are few, so the cloud's files get most of the tab
procedure TFilesPanel.Resize;
begin
  inherited Resize;
  if Assigned(FExamplesGroup) and (FExamplesGroup.Align = alBottom) then
    FExamplesGroup.Height := Max(Scale96ToFont(EXAMPLES_MIN_HEIGHT96), ClientHeight div EXAMPLES_SHARE);
end;

procedure TFilesPanel.ListSelectionChange(Sender: TObject; User: boolean);
begin
  FOpen.Enabled := FList.ItemIndex >= 0;
end;

procedure TFilesPanel.ListKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
  if (Key <> VK_RETURN) or (Shift <> []) then
    Exit;
  Key := 0;
  OpenChosen;
end;

// Not on the empty space under the last one
procedure TFilesPanel.ListDoubleClick(Sender: TObject);
begin
  if FList.ItemAtPos(FList.ScreenToClient(Mouse.CursorPos), True) >= 0 then
    OpenChosen;
end;

procedure TFilesPanel.OpenClick(Sender: TObject);
begin
  OpenChosen;
end;

procedure TFilesPanel.OpenChosen;
begin
  if (FList.ItemIndex >= 0) and Assigned(FOnOpenExample) then
    FOnOpenExample(Self, FExamples[FList.ItemIndex]);
end;

end.
