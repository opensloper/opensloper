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
// Offers the work a crash left, at an app's start: a list of it, newest first,
// to open, discard or leave for the next start. The design is in
// documents/design/backups.md.
unit Sloper.UI.WorkDialog;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, Forms, ComCtrls, StdCtrls, Sloper.Core.Backups;

type
  // Opens Found in the window; False with why not, or with no message when
  // the user was asked something and changed their mind
  TOpenFoundWork = function(const Found: TFoundWork; out ErrorMessage: string): boolean of object;

  TWorkDialog = class(TForm)
  private
    FApp: TBackupApp;
    FChosen: string;
    FOnOpenWork: TOpenFoundWork;
    FFound: TFoundWorkArray;
    FList: TListView;
    FNote: TLabel;
    FOpenButton, FDiscardButton: TButton;
    procedure ReadList;
    procedure SelectFirst;
    procedure ShowSelected;
    function Selected: integer;
    procedure ListSelect(Sender: TObject; Item: TListItem; IsSelected: boolean);
    procedure OpenClick(Sender: TObject);
    procedure DiscardClick(Sender: TObject);
    procedure ListResize(Sender: TObject);
    procedure DialogShown(Sender: TObject);
  public
    constructor CreateFor(AOwner: TComponent; AnApp: TBackupApp; const Chosen: string; AOnOpenWork: TOpenFoundWork);
    property Found: TFoundWorkArray read FFound;
  end;

// Shows the dialog when a crash left work of App, in the standard folder or in
// Chosen. True when some was opened.
function OfferUnsavedWork(AOwner: TComponent; App: TBackupApp; const Chosen: string; OnOpenWork: TOpenFoundWork): boolean;

implementation

uses
  SysUtils, Math, Controls, Dialogs, Sloper.UI.Spacing, Sloper.UI.WorkKeeper;

const
  DIALOG_WIDTH96 = 720;
  DIALOG_HEIGHT96 = 340;
  NAME_WIDTH96 = 180;
  WHEN_WIDTH96 = 160;
  // Beside the columns: the frame and a scroll bar
  LIST_EDGE96 = 28;
  // Room for the longest note, so the list keeps its height
  NOTE_HEIGHT96 = 54;

function OfferUnsavedWork(AOwner: TComponent; App: TBackupApp; const Chosen: string; OnOpenWork: TOpenFoundWork): boolean;
var
  Dialog: TWorkDialog;
begin
  Dialog := TWorkDialog.CreateFor(AOwner, App, Chosen, OnOpenWork);
  try
    Result := (Length(Dialog.Found) > 0) and (Dialog.ShowModal = mrOk);
  finally
    FreeAndNil(Dialog);
  end;
end;

constructor TWorkDialog.CreateFor(AOwner: TComponent; AnApp: TBackupApp; const Chosen: string; AOnOpenWork: TOpenFoundWork);
var
  Buttons: TButtonRow;
  About: TLabel;
  NotNow: TButton;

  function AddButton(const ACaption: string; OnPress: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Buttons;
    Result.AutoSize := True;
    Result.Caption := ACaption;
    Result.OnClick := OnPress;
  end;

  procedure AddColumn(const ACaption: string; Width96: integer);
  var
    Column: TListColumn;
  begin
    Column := FList.Columns.Add;
    Column.Caption := ACaption;
    Column.Width := Scale96ToFont(Width96);
  end;

begin
  inherited CreateNew(AOwner);
  FApp := AnApp;
  FChosen := Chosen;
  FOnOpenWork := AOnOpenWork;
  Caption := rsWorkTitle;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poOwnerFormCenter;
  Width := Scale96ToFont(DIALOG_WIDTH96);
  Height := Scale96ToFont(DIALOG_HEIGHT96);
  Constraints.MinWidth := Width;
  Constraints.MinHeight := Height;
  SpaceChildren(Self);
  About := TLabel.Create(Self);
  About.Parent := Self;
  About.Align := alTop;
  About.WordWrap := True;
  About.Caption := rsWorkAbout;
  Buttons := TButtonRow.Create(Self);
  Buttons.Parent := Self;
  Buttons.Align := alBottom;
  FOpenButton := AddButton(rsWorkOpen, @OpenClick);
  FOpenButton.Default := True;
  FDiscardButton := AddButton(rsWorkDiscard, @DiscardClick);
  NotNow := AddButton(rsWorkNotNow, nil);
  NotNow.ModalResult := mrCancel;
  NotNow.Cancel := True;
  FNote := TLabel.Create(Self);
  FNote.Parent := Self;
  FNote.AutoSize := False;
  FNote.WordWrap := True;
  FNote.Height := Scale96ToFont(NOTE_HEIGHT96);
  FNote.Align := alBottom;
  // Below the note
  Buttons.Top := Height;
  FList := TListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.ViewStyle := vsReport;
  FList.ScrollBars := ssAutoBoth;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  AddColumn(rsWorkColumnName, NAME_WIDTH96);
  AddColumn(rsWorkColumnPlace, 0);
  AddColumn(rsWorkColumnWhen, WHEN_WIDTH96);
  FList.OnResize := @ListResize;
  FList.OnSelectItem := @ListSelect;
  FList.OnDblClick := @OpenClick;
  OnShow := @DialogShown;
  ReadList;
end;

procedure TWorkDialog.DialogShown(Sender: TObject);
begin
  FList.SetFocus;
  SelectFirst;
end;

// The place takes what the others leave, as a path is the longest
procedure TWorkDialog.ListResize(Sender: TObject);
begin
  FList.Columns[1].Width := Max(FList.Columns[0].Width, FList.Width - FList.Columns[0].Width - FList.Columns[2].Width -
    Scale96ToFont(LIST_EDGE96));
end;

// Only once the list has a widget, which keeps what is selected
procedure TWorkDialog.SelectFirst;
begin
  if FList.Items.Count > 0 then
    FList.Selected := FList.Items[0];
  ShowSelected;
end;

procedure TWorkDialog.ReadList;
var
  Work: TFoundWork;
  Item: TListItem;
begin
  FFound := FindUnsavedWork(FApp, FChosen);
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for Work in FFound do
    begin
      Item := FList.Items.Add;
      Item.Caption := FoundWorkName(Work);
      Item.SubItems.Add(FoundWorkPlace(Work));
      Item.SubItems.Add(DateTimeToStr(Work.Work.Written));
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

function TWorkDialog.Selected: integer;
begin
  Result := FList.ItemIndex;
  if Result > High(FFound) then
    Result := -1;
end;

procedure TWorkDialog.ShowSelected;
var
  Index: integer;
begin
  Index := Selected;
  FNote.Caption := '';
  if Index >= 0 then
    FNote.Caption := FoundWorkNote(FFound[Index]);
  FOpenButton.Enabled := (Index >= 0) and (FFound[Index].Problem = '');
  FDiscardButton.Enabled := Index >= 0;
end;

procedure TWorkDialog.ListSelect(Sender: TObject; Item: TListItem; IsSelected: boolean);
begin
  ShowSelected;
end;

procedure TWorkDialog.OpenClick(Sender: TObject);
var
  Index: integer;
  Err: string;
begin
  Index := Selected;
  if (Index < 0) or (FFound[Index].Problem <> '') then
    Exit;
  if FOnOpenWork(FFound[Index], Err) then
    ModalResult := mrOk
  else if Err <> '' then
  begin
    MessageDlg(Format(rsWorkOpenFailed, [FoundWorkName(FFound[Index]), Err]), mtError, [mbOK], 0);
    // Another window may have taken it
    ReadList;
    SelectFirst;
  end;
end;

procedure TWorkDialog.DiscardClick(Sender: TObject);
var
  Index: integer;
  Err: string;
begin
  Index := Selected;
  if (Index < 0) or (MessageDlg(FoundWorkDiscard(FFound[Index]), mtWarning, [mbYes, mbNo], 0, mbNo) <> mrYes) then
    Exit;
  if not DiscardUnsavedWork(FFound[Index], Err) then
    MessageDlg(Err, mtError, [mbOK], 0);
  ReadList;
  SelectFirst;
  if Length(FFound) = 0 then
    ModalResult := mrCancel;
end;

end.
