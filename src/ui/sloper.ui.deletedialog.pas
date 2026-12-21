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

// The box that asks what to do with the users of an object being deleted:
// delete them too, detach them, or cancel.
unit Sloper.UI.DeleteDialog;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Forms, Sloper.Core.DeleteInUse, Sloper.Core.Pattern;

// False when the user cancels. Asks nothing, with InUse iuRefuse, when there
// is no choice to make.
function AskDelete(Owner: TCustomForm; Pattern: TPattern; const Keys: TStringArray; out InUse: TInUseChoice): boolean;

implementation

uses
  Controls, StdCtrls, ExtCtrls, Sloper.Editor.DeleteChoice, Sloper.UI.Spacing;

const
  // At 96 dots to the inch
  TEXT_WIDTH = 380;
  DELETE_RESULT = mrYes;
  DETACH_RESULT = mrNo;

function NewText(Dialog: TForm; const Text: string): TLabel;
begin
  Result := TLabel.Create(Dialog);
  Result.Parent := Dialog;
  Result.Caption := Text;
  Result.WordWrap := True;
  Result.AutoSize := True;
  Result.Constraints.MinWidth := Dialog.Scale96ToScreen(TEXT_WIDTH);
  Result.Constraints.MaxWidth := Dialog.Scale96ToScreen(TEXT_WIDTH);
end;

// A button at the top of its cell, as wide as the column but only as high as
// a button, however many lines the text beside it takes
function NewButton(Dialog: TForm; const ACaption: string; AResult: TModalResult): TButton;
var
  Cell: TPanel;
begin
  Cell := TPanel.Create(Dialog);
  Cell.Parent := Dialog;
  Cell.BevelOuter := bvNone;
  Cell.AutoSize := True;
  Result := TButton.Create(Dialog);
  Result.Parent := Cell;
  Result.Align := alTop;
  Result.Caption := ACaption;
  Result.AutoSize := True;
  Result.ModalResult := AResult;
end;

// A button with what it does beside it
procedure AddOption(Dialog: TForm; const ACaption: string; const Option: TDeleteOption; AResult: TModalResult);
var
  Button: TButton;
begin
  Button := NewButton(Dialog, ACaption, AResult);
  Button.Enabled := Option.Refusal = '';
  if Button.Enabled then
    NewText(Dialog, Option.Text)
  else
    NewText(Dialog, Option.Refusal);
end;

function AskDelete(Owner: TCustomForm; Pattern: TPattern; const Keys: TStringArray; out InUse: TInUseChoice): boolean;
var
  Dialog: TForm;
  Choice: TDeleteChoice;
  Cancel: TButton;
begin
  InUse := iuRefuse;
  Choice := DeleteChoice(Pattern, Keys);
  if not Choice.InUse then
    Exit(True);
  Dialog := TForm.CreateNew(Owner);
  try
    Dialog.Caption := rsDeleteTitle;
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    SpaceChildren(Dialog);
    Dialog.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
    Dialog.ChildSizing.ControlsPerLine := 2;
    // Beside the question, as it goes over the options' texts
    NewText(Dialog, '').Constraints.MinWidth := 0;
    NewText(Dialog, Choice.Question);
    AddOption(Dialog, rsDeleteAll, Choice.DeleteAll, DELETE_RESULT);
    AddOption(Dialog, rsDeleteDetach, Choice.Detach, DETACH_RESULT);
    Cancel := NewButton(Dialog, rsDeleteCancel, mrCancel);
    Cancel.Default := True;
    Cancel.Cancel := True;
    Dialog.ActiveControl := Cancel;
    Dialog.AutoSize := True;
    case Dialog.ShowModal of
      DELETE_RESULT: InUse := iuDelete;
      DETACH_RESULT: InUse := iuDetach;
    end;
  finally
    FreeAndNil(Dialog);
  end;
  Result := InUse <> iuRefuse;
end;

end.
