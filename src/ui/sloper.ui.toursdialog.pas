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
// bundled tours in data/tours, each with its title, description, number of
// steps and how far the user went, and Start, Continue and Start from
// step…. A tour that fails to load or check is not offered. Also the list
// of a tour's steps that Start from step… shows, here and in the bubble.
unit Sloper.UI.ToursDialog;

{$mode ObjFPC}{$H+}

interface

uses
  Forms, Sloper.Core.Tour;

type
  // The tour chosen: its bundled name, its file's text and the step to begin at
  TTourChoice = record
    Name, Text: string;
    Step: integer;
  end;

// The tour chosen and where to begin; False when the user closes the dialog
function ChooseTour(Owner: TCustomForm; out Choice: TTourChoice): boolean;
// A step of ATour to begin at, from a list of them with Current chosen;
// False when the user cancels
function ChooseTourStep(Owner: TCustomForm; ATour: TTour; Current: integer; out Index: integer): boolean;

implementation

uses
  Classes, SysUtils, Controls, StdCtrls, ExtCtrls, ButtonPanel, Sloper.Core.AppPaths, Sloper.Core.JSON,
  Sloper.Core.Settings, Sloper.Editor.Tour, Sloper.Editor.Captions, Sloper.API.TourCaller, Sloper.UI.Spacing;

const
  // At 96 dots to the inch
  TEXT_WIDTH = 380;
  STEP_LIST_WIDTH = 720;
  STEP_LIST_HEIGHT = 360;

type
  TTourEntry = record
    Name, Title, Description, Text, Progress: string;
    Steps, ContinueAt: integer;
  end;
  TTourEntryArray = array of TTourEntry;

  // Keeps what was chosen while the dialog is open; a button's Tag is its
  // tour's index
  TToursChooser = class(TComponent)
  public
    Dialog: TForm;
    Tours: TTourEntryArray;
    Chosen: TTourChoice;
    procedure StartClick(Sender: TObject);
    procedure ContinueClick(Sender: TObject);
    procedure StartFromClick(Sender: TObject);
  end;

  // Double-clicking a step starts from it
  TStepList = class(TListBox)
  public
    procedure ListDblClick(Sender: TObject);
  end;

// The bundled tours that load and check, in the order BUNDLED_TOURS gives,
// with the progress kept for each
function LoadTours: TTourEntryArray;
var
  Name, Text, Err: string;
  Tour: TTour;
  Caller: TApiTourCaller;
  Entry: TTourEntry;
  Kept: TTourProgressArray;
  Progress: TTourProgress;
  View: TTourProgressView;
  Index: integer;
begin
  Result := nil;
  Kept := UserTourProgress;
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
          Progress := Default(TTourProgress);
          Index := FindTourProgress(Kept, Name);
          if Index >= 0 then
            Progress := Kept[Index];
          View := TourProgressView(Tour, Progress);
          Entry.Name := Name;
          Entry.Title := Tour.Title;
          Entry.Description := Tour.Description;
          Entry.Steps := Length(Tour.Steps);
          Entry.Progress := View.Text;
          Entry.ContinueAt := View.ContinueAt;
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

// A holder that takes its grid cell, as tall as a tour's text beside it or
// as wide as the column, so the buttons in it keep their own size
function NewHolder(Dialog: TForm): TPanel;
begin
  Result := TPanel.Create(Dialog);
  Result.Parent := Dialog;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.AutoSize := True;
end;

// A button in Holder, below the ones before it
function NewButton(Holder: TPanel; const ACaption, AHint: string; AAlign: TAlign; ATag: integer): TButton;
begin
  Result := TButton.Create(Holder.Owner);
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.ShowHint := AHint <> '';
  Result.AutoSize := True;
  Result.Align := AAlign;
  Result.Tag := ATag;
  Result.BorderSpacing.Bottom := ControlGap div 2;
  Result.Top := Holder.ControlCount * 1000;
  Result.Parent := Holder;
end;

procedure TToursChooser.StartClick(Sender: TObject);
begin
  Chosen.Step := 0;
  Chosen.Name := Tours[TComponent(Sender).Tag].Name;
  Chosen.Text := Tours[TComponent(Sender).Tag].Text;
  Dialog.ModalResult := mrOk;
end;

procedure TToursChooser.ContinueClick(Sender: TObject);
begin
  StartClick(Sender);
  Chosen.Step := Tours[TComponent(Sender).Tag].ContinueAt;
end;

procedure TToursChooser.StartFromClick(Sender: TObject);
var
  Tour: TTour;
  Err: string;
  Index, Current: integer;
begin
  Tour := TTour.Create;
  try
    if not Tour.LoadFromText(Tours[TComponent(Sender).Tag].Text, Err) then
      Exit;
    Current := Tours[TComponent(Sender).Tag].ContinueAt;
    if Current < 0 then
      Current := 0;
    if not ChooseTourStep(Dialog, Tour, Current, Index) then
      Exit;
  finally
    FreeAndNil(Tour);
  end;
  StartClick(Sender);
  Chosen.Step := Index;
end;

function ChooseTour(Owner: TCustomForm; out Choice: TTourChoice): boolean;
var
  Chooser: TToursChooser;
  Dialog: TForm;
  Index: integer;
  Holder: TPanel;
  Close: TButton;
begin
  Choice := Default(TTourChoice);
  Chooser := TToursChooser.Create(nil);
  Dialog := TForm.CreateNew(Owner);
  try
    Chooser.Tours := LoadTours;
    Chooser.Dialog := Dialog;
    Dialog.Caption := rsToursTitle;
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    SpaceChildren(Dialog);
    Dialog.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
    Dialog.ChildSizing.ControlsPerLine := 2;
    NewText(Dialog, '').Constraints.MinWidth := 0;
    NewText(Dialog, rsToursAbout);
    for Index := 0 to High(Chooser.Tours) do
    begin
      Holder := NewHolder(Dialog);
      NewButton(Holder, rsTourStart, '', alTop, Index).OnClick := @Chooser.StartClick;
      if Chooser.Tours[Index].ContinueAt >= 0 then
        NewButton(Holder, rsTourContinue, rsTourContinueHint, alTop, Index).OnClick := @Chooser.ContinueClick;
      NewButton(Holder, rsTourStartFrom, rsTourStartFromHint, alTop, Index).OnClick := @Chooser.StartFromClick;
      NewText(Dialog, Chooser.Tours[Index].Title + LineEnding + Chooser.Tours[Index].Description + LineEnding +
        Format(rsToursSteps, [Chooser.Tours[Index].Steps]) + ' · ' + Chooser.Tours[Index].Progress);
    end;
    if Length(Chooser.Tours) = 0 then
    begin
      NewText(Dialog, '').Constraints.MinWidth := 0;
      NewText(Dialog, rsToursNone);
    end;
    NewText(Dialog, '').Constraints.MinWidth := 0;
    Close := NewButton(NewHolder(Dialog), rsClose, '', alRight, -1);
    Close.ModalResult := mrCancel;
    Close.Cancel := True;
    Close.BorderSpacing.Bottom := 0;
    Dialog.AutoSize := True;
    Result := Dialog.ShowModal = mrOk;
    if Result then
      Choice := Chooser.Chosen;
  finally
    FreeAndNil(Dialog);
    FreeAndNil(Chooser);
  end;
end;

procedure TStepList.ListDblClick(Sender: TObject);
begin
  if ItemIndex >= 0 then
    GetParentForm(Self).ModalResult := mrOk;
end;

function ChooseTourStep(Owner: TCustomForm; ATour: TTour; Current: integer; out Index: integer): boolean;
var
  Dialog: TForm;
  List: TStepList;
  Buttons: TButtonPanel;
  Step: integer;
begin
  Index := -1;
  Dialog := TForm.CreateNew(Owner);
  try
    Dialog.Caption := rsTourChooseStep;
    Dialog.Position := poOwnerFormCenter;
    Dialog.BorderStyle := bsSizeable;
    Dialog.Width := Dialog.Scale96ToScreen(STEP_LIST_WIDTH);
    Dialog.Height := Dialog.Scale96ToScreen(STEP_LIST_HEIGHT);
    Buttons := TButtonPanel.Create(Dialog);
    Buttons.Parent := Dialog;
    Buttons.ShowButtons := [pbOK, pbCancel];
    Buttons.OKButton.Caption := rsTourStart;
    SpaceButtons(Buttons);
    List := TStepList.Create(Dialog);
    List.Parent := Dialog;
    List.Align := alClient;
    List.BorderSpacing.Around := ControlGap;
    List.OnDblClick := @List.ListDblClick;
    for Step := 0 to High(ATour.Steps) do
      List.Items.Add(Format(rsTourStepChoice, [Step + 1, TourStepLine(ATour.Steps[Step].Say)]));
    if (Current >= 0) and (Current < List.Count) then
      List.ItemIndex := Current
    else
      List.ItemIndex := 0;
    Dialog.ActiveControl := List;
    Result := (Dialog.ShowModal = mrOk) and (List.ItemIndex >= 0);
    if Result then
      Index := List.ItemIndex;
  finally
    FreeAndNil(Dialog);
  end;
end;

end.
