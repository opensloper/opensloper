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

// The Sizes dialog: which sizes of a pattern's size table are laid out over
// each other as one nest.
unit Sloper.Publish.SizesDialog;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils;

// The sizes of Table ticked, starting from Chosen; False when cancelled
function ChooseLayoutSizes(AOwner: TComponent; const Table, Chosen: TStringArray; out Ticked: TStringArray): boolean;

implementation

uses
  Math, StrUtils, Forms, Controls, StdCtrls, ExtCtrls, CheckLst, ButtonPanel, Sloper.Editor.Captions, Sloper.UI.Spacing;

const
  // At 96 dpi
  DIALOG_WIDTH = 320;
  // More sizes than this scroll
  MAX_ROWS = 14;
  MIN_ROWS = 4;

type
  TSizesDialog = class(TForm)
  private
    FHelp: TLabel;
    FList: TCheckListBox;
    FTickRow: TPanel;
    FButtons: TButtonPanel;
    procedure AllClick(Sender: TObject);
    procedure NoneClick(Sender: TObject);
    function AddTickButton(const ACaption: string; AHandler: TNotifyEvent): TButton;
    // Sizes the dialog to its contents, which it then keeps
    procedure FitContents;
  protected
    procedure DoShow; override;
  public
    constructor Create(AOwner: TComponent; const Table, Chosen: TStringArray); reintroduce;
  end;

constructor TSizesDialog.Create(AOwner: TComponent; const Table, Chosen: TStringArray);
var
  Size: string;
  Before: TButton;
begin
  inherited CreateNew(AOwner);
  Caption := rsSizesTitle;
  Position := poOwnerFormCenter;
  BorderStyle := bsDialog;
  Width := Scale96ToForm(DIALOG_WIDTH);
  FButtons := TButtonPanel.Create(Self);
  FButtons.Parent := Self;
  FButtons.ShowButtons := [pbOK, pbCancel];
  SpaceButtons(FButtons);
  FHelp := TLabel.Create(Self);
  FHelp.Parent := Self;
  FHelp.Align := alTop;
  FHelp.BorderSpacing.Around := ControlGap;
  FHelp.WordWrap := True;
  FHelp.Caption := rsSizesHelp;
  FTickRow := TPanel.Create(Self);
  FTickRow.Parent := Self;
  FTickRow.Align := alBottom;
  FTickRow.BevelOuter := bvNone;
  FTickRow.AutoSize := True;
  FTickRow.BorderSpacing.Around := ControlGap;
  Before := AddTickButton(rsSizesAll, @AllClick);
  AddTickButton(rsSizesNone, @NoneClick).AnchorToNeighbour(akLeft, ControlGap, Before);
  FList := TCheckListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.BorderSpacing.Left := ControlGap;
  FList.BorderSpacing.Right := ControlGap;
  for Size in Table do
  begin
    FList.Items.Add(Size);
    FList.Checked[FList.Count - 1] := IndexText(Size, Chosen) >= 0;
  end;
  ActiveControl := FList;
end;

function TSizesDialog.AddTickButton(const ACaption: string; AHandler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FTickRow;
  Result.AutoSize := True;
  Result.Caption := ACaption;
  Result.OnClick := AHandler;
end;

procedure TSizesDialog.AllClick(Sender: TObject);
begin
  FList.CheckAll(cbChecked);
end;

procedure TSizesDialog.NoneClick(Sender: TObject);
begin
  FList.CheckAll(cbUnchecked);
end;

// The rows' height is only known once the list is shown with its real font
procedure TSizesDialog.FitContents;
var
  Rows: integer;
begin
  Rows := EnsureRange(FList.Count, MIN_ROWS, MAX_ROWS);
  // Half a row more, for the list's own frame
  ClientHeight := ClientHeight + (2 * Rows + 1) * FList.ItemRect(0).Height div 2 - FList.Height;
end;

procedure TSizesDialog.DoShow;
begin
  inherited DoShow;
  FitContents;
  MoveToDefaultPosition;
end;

function ChooseLayoutSizes(AOwner: TComponent; const Table, Chosen: TStringArray; out Ticked: TStringArray): boolean;
var
  Dialog: TSizesDialog;
  Index: integer;
begin
  Ticked := nil;
  Dialog := TSizesDialog.Create(AOwner, Table, Chosen);
  try
    Result := Dialog.ShowModal = mrOk;
    for Index := 0 to High(Table) do
      if Dialog.FList.Checked[Index] then
        Insert(Table[Index], Ticked, Length(Ticked));
  finally
    FreeAndNil(Dialog);
  end;
end;

end.
