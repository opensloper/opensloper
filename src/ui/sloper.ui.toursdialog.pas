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

// Help → Tours… (issue #292), as web/src/ui/toursDialog.ts on the web: the
// bundled tours in data/tours, each with its title, description and number
// of steps, and Start. A tour that fails to load or check is not offered.
unit Sloper.UI.ToursDialog;

{$mode ObjFPC}{$H+}

interface

uses
  Forms;

// The text of the tour chosen; False when the user closes the dialog
function ChooseTour(Owner: TCustomForm; out TourText: string): boolean;

implementation

uses
  SysUtils, Controls, StdCtrls, ExtCtrls, Graphics, Sloper.Core.AppPaths, Sloper.Core.JSON, Sloper.Core.Tour,
  Sloper.Editor.Tour, Sloper.Editor.Captions, Sloper.API.TourCaller, Sloper.UI.Spacing;

const
  // At 96 dots to the inch
  TEXT_WIDTH = 380;

type
  TTourEntry = record
    Title, Description, Text: string;
    Steps: integer;
  end;
  TTourEntryArray = array of TTourEntry;

// The bundled tours that load and check, in the order BUNDLED_TOURS gives
function LoadTours: TTourEntryArray;
var
  Name, Text, Err: string;
  Tour: TTour;
  Caller: TApiTourCaller;
  Entry: TTourEntry;
begin
  Result := nil;
  Caller := TApiTourCaller.Create;
  try
    for Name in BUNDLED_TOURS do
    begin
      if (TAppPaths.TourDir = '') or not ReadTextFile(ConcatPaths([TAppPaths.TourDir, Name + TOUR_FILE_SUFFIX]), Text, Err) then
        Continue;
      Tour := TTour.Create;
      try
        if Tour.LoadFromText(Text, Err) and CheckTourNames(Tour, Caller, Err) then
        begin
          Entry.Title := Tour.Title;
          Entry.Description := Tour.Description;
          Entry.Steps := Length(Tour.Steps);
          Entry.Text := Text;
          Insert(Entry, Result, Length(Result));
        end;
      finally
        FreeAndNil(Tour);
      end;
    end;
  finally
    FreeAndNil(Caller);
  end;
end;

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

// A button that keeps its own size in its grid cell: the holder takes the
// cell's, as tall as a tour's text beside it or as wide as the column
function NewButton(Dialog: TForm; const ACaption: string; AResult: TModalResult; AAlign: TAlign): TButton;
var
  Holder: TPanel;
begin
  Holder := TPanel.Create(Dialog);
  Holder.Parent := Dialog;
  Holder.BevelOuter := bvNone;
  Holder.Caption := '';
  Holder.AutoSize := True;
  Result := TButton.Create(Dialog);
  Result.Parent := Holder;
  Result.Caption := ACaption;
  Result.AutoSize := True;
  Result.ModalResult := AResult;
  Result.Align := AAlign;
end;

function ChooseTour(Owner: TCustomForm; out TourText: string): boolean;
var
  Dialog: TForm;
  Tours: TTourEntryArray;
  Index: integer;
  Chosen: TModalResult;
  Close: TButton;
  Title: TLabel;
begin
  TourText := '';
  Tours := LoadTours;
  Dialog := TForm.CreateNew(Owner);
  try
    Dialog.Caption := rsToursTitle;
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    SpaceChildren(Dialog);
    Dialog.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
    Dialog.ChildSizing.ControlsPerLine := 2;
    NewText(Dialog, '').Constraints.MinWidth := 0;
    NewText(Dialog, rsToursAbout);
    // Each tour's Start gives its index above mrLast, so the dialog says which
    for Index := 0 to High(Tours) do
    begin
      NewButton(Dialog, rsTourStart, mrLast + 1 + Index, alTop);
      Title := NewText(Dialog, Tours[Index].Title + LineEnding + Tours[Index].Description + LineEnding +
        Format(rsToursSteps, [Tours[Index].Steps]));
      Title.Hint := Tours[Index].Title;
    end;
    if Length(Tours) = 0 then
    begin
      NewText(Dialog, '').Constraints.MinWidth := 0;
      NewText(Dialog, rsToursNone);
    end;
    NewText(Dialog, '').Constraints.MinWidth := 0;
    Close := NewButton(Dialog, rsClose, mrCancel, alRight);
    Close.Cancel := True;
    Dialog.AutoSize := True;
    Chosen := Dialog.ShowModal;
  finally
    FreeAndNil(Dialog);
  end;
  Index := Chosen - mrLast - 1;
  Result := (Index >= 0) and (Index <= High(Tours));
  if Result then
    TourText := Tours[Index].Text;
end;

end.
