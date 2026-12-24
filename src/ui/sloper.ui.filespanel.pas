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
// user's own files. It knows nothing of documents: the window opens the
// example chosen. Cloud storage will go above the examples (see The Files tab
// in the design).
unit Sloper.UI.FilesPanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, StdCtrls, ExtCtrls, Sloper.Editor.Examples;

type
  TExampleEvent = procedure(Sender: TObject; const Example: TExample) of object;

  TFilesPanel = class(TPanel)
  private
    FExamples: TExampleArray;
    FList: TListBox;
    FOpen: TButton;
    FOnOpenExample: TExampleEvent;
    procedure ListSelectionChange(Sender: TObject; User: boolean);
    procedure ListKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure ListDoubleClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure OpenChosen;
  public
    constructor Create(AOwner: TComponent); override;
    // The app's examples, and what the list's hint says of them
    procedure SetExamples(const Examples: TExampleArray; const AHint: string);
    // The user chose an example to open
    property OnOpenExample: TExampleEvent read FOnOpenExample write FOnOpenExample;
  end;

resourcestring
  rsFilesOpen = '&Open';

implementation

uses
  LCLType, Sloper.Editor.Captions, Sloper.UI.Spacing;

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
