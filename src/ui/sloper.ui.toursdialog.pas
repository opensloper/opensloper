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
// bundled tours in data/tours, listed by title, with the one chosen
// described beside the list: its description, number of steps and how far
// the user went; and Start, Continue and Start from step… for it. A tour that fails to load or check is not offered. Also the list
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
  Classes, SysUtils, Types, Math, Controls, StdCtrls, ExtCtrls, ButtonPanel, Graphics, LCLType, LCLIntf, Sloper.Core.AppPaths, Sloper.Core.JSON,
  Sloper.Core.Settings, Sloper.Editor.Tour, Sloper.Editor.Captions, Sloper.API.TourCaller, Sloper.UI.Spacing;

const
  // At 96 dots to the inch
  LIST_WIDTH = 220;
  LIST_MIN_HEIGHT = 160;
  TEXT_WIDTH = 380;
  STEP_LIST_WIDTH = 720;
  STEP_LIST_HEIGHT = 360;

type
  TTourEntry = record
    Name, Title, Description, Text, Progress: string;
    Steps, ContinueAt: integer;
  end;
  TTourEntryArray = array of TTourEntry;

  // The dialog's controls and what was chosen while it is open
  TToursChooser = class(TComponent)
  public
    Dialog: TForm;
    Tours: TTourEntryArray;
    Chosen: TTourChoice;
    List: TListBox;
    Title, Description, Progress: TLabel;
    StartButton, ContinueButton, StartFromButton: TButton;
    // The tour chosen in the list, or -1
    function Selected: integer;
    procedure ListSelect(Sender: TObject; User: boolean);
    procedure ShowSelected;
    procedure Choose(Step: integer);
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

// Wrapped at TEXT_WIDTH, one under the other
function NewText(Parent: TWinControl; Order: integer): TLabel;
begin
  Result := TLabel.Create(Parent.Owner);
  Result.WordWrap := True;
  Result.AutoSize := True;
  Result.Align := alTop;
  Result.Top := Order * 1000;
  Result.BorderSpacing.Bottom := ControlGap;
  Result.Parent := Parent;
end;

// A button in the row along the bottom, after the ones before it
function NewButton(Row: TPanel; const ACaption, AHint: string; AAlign: TAlign): TButton;
begin
  Result := TButton.Create(Row.Owner);
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.ShowHint := AHint <> '';
  Result.AutoSize := True;
  Result.Left := Row.ControlCount * 1000;
  Result.Align := AAlign;
  Result.BorderSpacing.Right := ControlGap div 2;
  Result.Parent := Row;
end;

// How high Text is, wrapped at Width in Font
function WrappedHeight(Font: TFont; const Text: string; Width: integer): integer;
var
  Measure: TBitmap;
  Box: TRect;
begin
  Measure := TBitmap.Create;
  try
    Measure.SetSize(1, 1);
    Measure.Canvas.Font.Assign(Font);
    Box := Rect(0, 0, Width, 0);
    DrawText(Measure.Canvas.Handle, PChar(Text), Length(Text), Box, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Result := Box.Bottom;
  finally
    FreeAndNil(Measure);
  end;
end;

function TToursChooser.Selected: integer;
begin
  Result := List.ItemIndex;
  if (Result < 0) or (Result > High(Tours)) then
    Result := -1;
end;

procedure TToursChooser.ListSelect(Sender: TObject; User: boolean);
begin
  ShowSelected;
end;

// The tour chosen, with its buttons; with none, what the tours are
procedure TToursChooser.ShowSelected;
var
  Index: integer;
begin
  Index := Selected;
  if Index < 0 then
  begin
    Title.Caption := '';
    if Length(Tours) = 0 then
      Description.Caption := rsToursNone
    else
      Description.Caption := rsToursAbout;
    Progress.Caption := '';
  end
  else
  begin
    Title.Caption := Tours[Index].Title;
    Description.Caption := Tours[Index].Description;
    Progress.Caption := Format(rsToursSteps, [Tours[Index].Steps]) + ' · ' + Tours[Index].Progress;
  end;
  Title.Visible := Title.Caption <> '';
  Progress.Visible := Progress.Caption <> '';
  StartButton.Enabled := Index >= 0;
  ContinueButton.Enabled := (Index >= 0) and (Tours[Index].ContinueAt >= 0);
  StartFromButton.Enabled := Index >= 0;
end;

procedure TToursChooser.Choose(Step: integer);
begin
  Chosen.Name := Tours[Selected].Name;
  Chosen.Text := Tours[Selected].Text;
  Chosen.Step := Step;
  Dialog.ModalResult := mrOk;
end;

procedure TToursChooser.StartClick(Sender: TObject);
begin
  if Selected >= 0 then
    Choose(0);
end;

procedure TToursChooser.ContinueClick(Sender: TObject);
begin
  if (Selected >= 0) and (Tours[Selected].ContinueAt >= 0) then
    Choose(Tours[Selected].ContinueAt);
end;

procedure TToursChooser.StartFromClick(Sender: TObject);
var
  Tour: TTour;
  Err: string;
  Index, Current: integer;
begin
  if Selected < 0 then
    Exit;
  Tour := TTour.Create;
  try
    if not Tour.LoadFromText(Tours[Selected].Text, Err) then
      Exit;
    Current := Max(Tours[Selected].ContinueAt, 0);
    if not ChooseTourStep(Dialog, Tour, Current, Index) then
      Exit;
  finally
    FreeAndNil(Tour);
  end;
  Choose(Index);
end;

// The tours' titles in a list at the left, the one chosen described at the
// right, and the buttons in one row along the bottom. The text is as high as
// the longest description, so the dialog keeps its size whichever is chosen
function ChooseTour(Owner: TCustomForm; out Choice: TTourChoice): boolean;
var
  Chooser: TToursChooser;
  Dialog: TForm;
  Index, TextWidth, TextHeight: integer;
  Row, Info: TPanel;
  Close: TButton;
  BoldFont: TFont;
begin
  Choice := Default(TTourChoice);
  Chooser := TToursChooser.Create(nil);
  Dialog := TForm.CreateNew(Owner);
  BoldFont := TFont.Create;
  try
    Chooser.Tours := LoadTours;
    Chooser.Dialog := Dialog;
    Dialog.Caption := rsToursTitle;
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    SpaceChildren(Dialog);
    Row := TPanel.Create(Dialog);
    Row.BevelOuter := bvNone;
    Row.AutoSize := True;
    Row.Align := alBottom;
    Row.BorderSpacing.Top := ControlGap;
    Row.Parent := Dialog;
    Chooser.StartButton := NewButton(Row, rsTourStart, '', alLeft);
    Chooser.StartButton.OnClick := @Chooser.StartClick;
    Chooser.StartButton.Default := True;
    Chooser.ContinueButton := NewButton(Row, rsTourContinue, rsTourContinueHint, alLeft);
    Chooser.ContinueButton.OnClick := @Chooser.ContinueClick;
    Chooser.StartFromButton := NewButton(Row, rsTourStartFrom, rsTourStartFromHint, alLeft);
    Chooser.StartFromButton.OnClick := @Chooser.StartFromClick;
    Close := NewButton(Row, rsClose, '', alRight);
    Close.BorderSpacing.Right := 0;
    Close.ModalResult := mrCancel;
    Close.Cancel := True;
    Chooser.List := TListBox.Create(Dialog);
    Chooser.List.Align := alLeft;
    Chooser.List.Width := Dialog.Scale96ToScreen(LIST_WIDTH);
    Chooser.List.BorderSpacing.Right := ControlGap;
    Chooser.List.OnSelectionChange := @Chooser.ListSelect;
    for Index := 0 to High(Chooser.Tours) do
      Chooser.List.Items.Add(Chooser.Tours[Index].Title);
    Chooser.List.Parent := Dialog;
    TextWidth := Dialog.Scale96ToScreen(TEXT_WIDTH);
    Info := TPanel.Create(Dialog);
    Info.BevelOuter := bvNone;
    Info.Align := alLeft;
    Info.Width := TextWidth;
    Info.Left := Chooser.List.Left + Chooser.List.Width + 1;
    Info.Parent := Dialog;
    Chooser.Title := NewText(Info, 0);
    Chooser.Title.Font.Style := [fsBold];
    Chooser.Description := NewText(Info, 1);
    Chooser.Progress := NewText(Info, 2);
    // As high as the longest of the texts it can show, title and progress
    // included, and the list never shorter
    BoldFont.Assign(Dialog.Font);
    BoldFont.Style := [fsBold];
    TextHeight := WrappedHeight(Dialog.Font, rsToursAbout, TextWidth);
    for Index := 0 to High(Chooser.Tours) do
      TextHeight := Max(TextHeight, WrappedHeight(BoldFont, Chooser.Tours[Index].Title, TextWidth) +
        WrappedHeight(Dialog.Font, Chooser.Tours[Index].Description, TextWidth) + WrappedHeight(Dialog.Font, 'Ag', TextWidth) +
        3 * ControlGap);
    Chooser.List.Constraints.MinHeight := Max(TextHeight, Dialog.Scale96ToScreen(LIST_MIN_HEIGHT));
    Chooser.ShowSelected;
    Dialog.AutoSize := True;
    Dialog.ActiveControl := Chooser.List;
    Result := Dialog.ShowModal = mrOk;
    if Result then
      Choice := Chooser.Chosen;
  finally
    FreeAndNil(BoldFont);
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
