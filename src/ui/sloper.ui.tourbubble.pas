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

// A guided tour on the desktop (issue #292), as TourController in
// web/src/ui/tourBubble.ts on the web: the bubble that says what to do,
// floating over the window beside the tool, tab or row to use, with a frame
// round it; its buttons; and the chip it folds into when paused. The runner
// (Sloper.Editor.Tour) runs the tour on the window's document; this shows it,
// checks the step on every change the main form reports, and shows Show me
// item by item: the canvas's pointer at each click's place, or the frame
// round the widget an item uses, then the runner does the item and the
// window follows. A tour's text is shown in labels, never as markup.
unit Sloper.UI.TourBubble;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, Forms, ExtCtrls, StdCtrls, Buttons, Menus, Graphics, Sloper.Core.Geometry, Sloper.Core.Tour,
  Sloper.Document.PatternDocument, Sloper.Editor.Tour, Sloper.API.TourCaller, Sloper.UI.Canvas, Sloper.UI.TourAnchors;

type
  TTourUIEvent = function: TTourUIState of object;

  // Text wrapped at the control's width. A control of its own, so that it is
  // drawn whole whenever the bubble is, which a label drawn by the bubble
  // was not while the canvas below repainted
  TBubbleText = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

  TTourFollowEvent = procedure(const UI: TTourUIState) of object;

  TTourBubble = class(TComponent)
  private
    FForm: TCustomForm;
    FDocument: TPatternDocument;
    FAnchors: TTourAnchors;
    FCanvas: TPatternCanvas;
    FCaller: TApiTourCaller;
    FTour: TTour;
    // The bundled tour's name, for its progress; '' keeps none
    FTourName: string;
    FRunner: TTourRunner;
    FCheck: TTourCheck;
    FPaused: boolean;
    // Show me, or a step being changed: the buttons wait
    FBusy: boolean;
    // Why the last button's action was refused, shown until the step changes
    FRefusal: string;
    // Changes to the pattern, and how many there were when the step began, so
    // going back asks first only when the user has changed something since
    FChanges, FChangesAtStep: integer;
    FCheckQueued: boolean;
    // Show me's item to do next, and its timer
    FShowIndex: integer;
    FShowTimer: TTimer;
    FLit: TControl;
    FBubble, FStatus, FChip, FTopRow, FButtonRow: TPanel;
    FHeading: TLabel;
    FText, FWay, FStatusText: TBubbleText;
    FBackButton, FMoreButton, FPauseButton, FShowMeButton, FNextButton: TButton;
    FStepAgainButton, FUndoButton, FTutorialButton, FSaveButton: TButton;
    FChipButton: TButton;
    // The first-use hint on the canvas, offering the first tour
    FHint: TPanel;
    FOnHintStart: TNotifyEvent;
    FMoreMenu: TPopupMenu;
    FFrame: array[0..3] of TPanel;
    FButtonOrder: integer;
    // Measures wrapped text, off the screen
    FMeasure: TBitmap;
    FOnGetUI: TTourUIEvent;
    FOnFollow: TTourFollowEvent;
    FOnSave, FOnUndo, FOnStarted: TNotifyEvent;
    function NewButton(AParent: TWinControl; const ACaption, AHint: string; AAlign: TAlign; AHandler: TNotifyEvent): TButton;
    procedure CreateBubble;
    procedure CreateChip;
    procedure CreateHint;
    procedure PlaceHint;
    procedure HintStartClick(Sender: TObject);
    procedure HintCloseClick(Sender: TObject);
    function UI: TTourUIState;
    procedure Follow(const AUI: TTourUIState);
    procedure Stop;
    procedure DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
    procedure CheckDue(Data: PtrInt);
    procedure Check;
    procedure Refuse(const Reason: string);
    procedure MarkStep;
    procedure StepBegan;
    function GoToStep(Index: integer): boolean;
    procedure Render;
    procedure SetText(ALabel: TBubbleText; const Text: string);
    procedure KeepOrder(const Controls: array of TControl; Vertical: boolean = False);
    procedure Place;
    procedure PlaceChip;
    procedure Light(Control: TControl);
    function BoxOf(Control: TControl): TRect;
    function CanvasBox: TRect;
    procedure ShowItem;
    procedure EndShowMe;
    procedure ShowTimerTick(Sender: TObject);
    procedure NextClick(Sender: TObject);
    procedure BackClick(Sender: TObject);
    procedure MoreClick(Sender: TObject);
    procedure StartOverClick(Sender: TObject);
    procedure StartFromClick(Sender: TObject);
    procedure TutorialClick(Sender: TObject);
    procedure PauseClick(Sender: TObject);
    procedure ShowMeClick(Sender: TObject);
    procedure LeaveClick(Sender: TObject);
    procedure ChipClick(Sender: TObject);
    procedure StepAgainClick(Sender: TObject);
    procedure UndoClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
  public
    // The bubble, chip and frame float over Form
    constructor Create(AForm: TCustomForm; ADocument: TPatternDocument; AAnchors: TTourAnchors;
      ACanvas: TPatternCanvas); reintroduce;
    destructor Destroy; override;
    // Starts the tour from its file's text, as File → New does: the pattern
    // as at step StepIndex, from 0. TourName is the bundled tour's, whose step
    // reached is kept in the settings. False, saying why, when it cannot be
    // run; the caller asks to save first
    function Start(const TourName, Text: string; StepIndex: integer; out ErrorMessage: string): boolean;
    // Leaves the tour, keeping the pattern, as File → New and Open do
    procedure Finish;
    // The hint on the canvas offering the first tour, until the user starts
    // it, closes it for good or changes the pattern; OnHintStart starts it
    procedure ShowFirstHint;
    function Running: boolean;
    // The tool, tab, selection or Draw as box changed: the step is checked again
    procedure WindowChanged;
    // The window was resized or laid out again
    procedure Reposition;
    // What the window shows, which the runner cannot see
    property OnGetUI: TTourUIEvent read FOnGetUI write FOnGetUI;
    // The window follows Show me: its tool, tab, selection and Draw as
    property OnFollow: TTourFollowEvent read FOnFollow write FOnFollow;
    property OnSave: TNotifyEvent read FOnSave write FOnSave;
    property OnUndo: TNotifyEvent read FOnUndo write FOnUndo;
    // After the pattern is made for the first step: the view is put back
    property OnHintStart: TNotifyEvent read FOnHintStart write FOnHintStart;
    property OnStarted: TNotifyEvent read FOnStarted write FOnStarted;
  end;

resourcestring
  // The last step's button, as File → Save
  rsTourSave = 'Save';

implementation

uses
  Types, Math, Dialogs, LCLType, LCLIntf, Sloper.Core.Settings, Sloper.API.TourSession, Sloper.UI.Help, Sloper.UI.ToursDialog,
  Sloper.Editor.Captions;

const
  // The bubble's width and the frame's line, in pixels at 96 dpi
  BUBBLE_WIDTH = 400;
  BUBBLE_PADDING = 12;
  STATUS_PADDING = 6;
  FRAME_WIDTH = 2;
  // How long Show me rests on what an item uses before doing it, in ms
  SHOW_ME_REST = 700;
  TOUR_BLUE = $D67425;
  DONE_COLOR = $E4F3E4;
  DIFFERS_COLOR = $E0EEFB;

procedure TBubbleText.Paint;
var
  Box: TRect;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  Canvas.Brush.Style := bsClear;
  Box := ClientRect;
  DrawText(Canvas.Handle, PChar(Caption), Length(Caption), Box, DT_WORDBREAK or DT_NOPREFIX);
end;

constructor TTourBubble.Create(AForm: TCustomForm; ADocument: TPatternDocument; AAnchors: TTourAnchors;
  ACanvas: TPatternCanvas);
var
  Side: integer;
begin
  inherited Create(AForm);
  FForm := AForm;
  FDocument := ADocument;
  FAnchors := AAnchors;
  FCanvas := ACanvas;
  FCaller := TApiTourCaller.Create;
  FMeasure := TBitmap.Create;
  FMeasure.SetSize(1, 1);
  FShowTimer := TTimer.Create(Self);
  FShowTimer.Enabled := False;
  FShowTimer.OnTimer := @ShowTimerTick;
  for Side := 0 to High(FFrame) do
  begin
    FFrame[Side] := TPanel.Create(Self);
    FFrame[Side].BevelOuter := bvNone;
    FFrame[Side].Color := TOUR_BLUE;
    FFrame[Side].Visible := False;
    FFrame[Side].Parent := FForm;
  end;
  CreateBubble;
  CreateChip;
  CreateHint;
  FDocument.AddListener(@DocumentChanged);
end;

destructor TTourBubble.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  FDocument.RemoveListener(@DocumentChanged);
  FreeAndNil(FRunner);
  FreeAndNil(FTour);
  FreeAndNil(FCaller);
  FreeAndNil(FMeasure);
  inherited Destroy;
end;

function TTourBubble.NewButton(AParent: TWinControl; const ACaption, AHint: string; AAlign: TAlign;
  AHandler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.ShowHint := AHint <> '';
  Result.AutoSize := True;
  // Aligned controls keep the order of their positions: each after the last
  Inc(FButtonOrder);
  Result.Left := FButtonOrder * 1000;
  Result.Align := AAlign;
  Result.BorderSpacing.Right := FForm.Scale96ToForm(4);
  Result.OnClick := AHandler;
  Result.Parent := AParent;
end;

// Top to bottom: the heading and close button, the text, the way to the
// target, the status with its buttons, then Back, More, Pause, Show me, Next
procedure TTourBubble.CreateBubble;
var
  Top, Buttons, StatusButtons, Right: TPanel;
  Close: TSpeedButton;
  Item: TMenuItem;
  Order: integer;

  function Row(AParent: TWinControl): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.BevelOuter := bvNone;
    Result.AutoSize := True;
    Result.Align := alTop;
    Inc(Order);
    Result.Top := Order * 1000;
    Result.Parent := AParent;
  end;

  // Sized by SetText at a fixed width, as autosizing wrapped text is unreliable
  function TextLabel(AParent: TWinControl; Inset: integer): TBubbleText;
  begin
    Result := TBubbleText.Create(Self);
    Result.ParentColor := True;
    Result.Width := FForm.Scale96ToForm(BUBBLE_WIDTH - 2 * (BUBBLE_PADDING + Inset) - 2);
    Result.Align := alTop;
    Result.BorderSpacing.Top := FForm.Scale96ToForm(6);
    Inc(Order);
    Result.Top := Order * 1000;
    Result.Parent := AParent;
  end;

begin
  Order := 0;
  FBubble := TPanel.Create(Self);
  FBubble.Visible := False;
  FBubble.BevelOuter := bvNone;
  FBubble.BorderStyle := bsSingle;
  FBubble.Color := clWindow;
  FBubble.AutoSize := True;
  FBubble.Constraints.MinWidth := FForm.Scale96ToForm(BUBBLE_WIDTH);
  FBubble.Constraints.MaxWidth := FBubble.Constraints.MinWidth;
  FBubble.ChildSizing.LeftRightSpacing := FForm.Scale96ToForm(BUBBLE_PADDING);
  FBubble.ChildSizing.TopBottomSpacing := FForm.Scale96ToForm(8);
  FBubble.Parent := FForm;
  Top := Row(FBubble);
  FTopRow := Top;
  FHeading := TLabel.Create(Self);
  FHeading.Align := alClient;
  FHeading.Layout := tlCenter;
  FHeading.Font.Color := clGrayText;
  FHeading.Parent := Top;
  Close := TSpeedButton.Create(Self);
  Close.Caption := '×';
  Close.Flat := True;
  Close.Hint := rsTourLeaveHint;
  Close.ShowHint := True;
  Close.Align := alRight;
  Close.Width := FForm.Scale96ToForm(24);
  Close.OnClick := @LeaveClick;
  Close.Parent := Top;
  FText := TextLabel(FBubble, 0);
  FWay := TextLabel(FBubble, 0);
  FWay.Font.Color := TOUR_BLUE;
  FStatus := Row(FBubble);
  FStatus.BorderSpacing.Top := FForm.Scale96ToForm(6);
  FStatus.ChildSizing.LeftRightSpacing := FForm.Scale96ToForm(STATUS_PADDING);
  FStatus.ChildSizing.TopBottomSpacing := FForm.Scale96ToForm(4);
  FStatusText := TextLabel(FStatus, STATUS_PADDING);
  FStatusText.BorderSpacing.Top := 0;
  StatusButtons := Row(FStatus);
  StatusButtons.BorderSpacing.Top := FForm.Scale96ToForm(4);
  StatusButtons.ParentColor := True;
  FStepAgainButton := NewButton(StatusButtons, rsTourStepAgain, rsTourStepAgainHint, alLeft, @StepAgainClick);
  FUndoButton := NewButton(StatusButtons, rsTourUndo, '', alLeft, @UndoClick);
  FTutorialButton := NewButton(StatusButtons, rsTourTutorial, '', alLeft, @TutorialClick);
  FSaveButton := NewButton(StatusButtons, rsTourSave, '', alLeft, @SaveClick);
  Buttons := Row(FBubble);
  FButtonRow := Buttons;
  Buttons.BorderSpacing.Top := FForm.Scale96ToForm(8);
  FBackButton := NewButton(Buttons, rsTourBack, rsTourBackHint, alLeft, @BackClick);
  FMoreButton := NewButton(Buttons, rsTourMore + ' ▾', '', alLeft, @MoreClick);
  FPauseButton := NewButton(Buttons, rsTourPause, rsTourPauseHint, alLeft, @PauseClick);
  // Show me and Next at the right, in that order
  Right := TPanel.Create(Self);
  Right.BevelOuter := bvNone;
  Right.AutoSize := True;
  Right.Align := alRight;
  Right.Parent := Buttons;
  FShowMeButton := NewButton(Right, rsTourShowMe, rsTourShowMeHint, alLeft, @ShowMeClick);
  FNextButton := NewButton(Right, rsTourNext, rsTourNextHint, alLeft, @NextClick);
  FNextButton.BorderSpacing.Right := 0;
  FNextButton.Font.Style := [fsBold];
  FMoreMenu := TPopupMenu.Create(Self);
  Item := TMenuItem.Create(FMoreMenu);
  Item.Caption := rsTourStartOver;
  Item.OnClick := @StartOverClick;
  FMoreMenu.Items.Add(Item);
  Item := TMenuItem.Create(FMoreMenu);
  Item.Caption := rsTourStartFrom;
  Item.Hint := rsTourStartFromHint;
  Item.OnClick := @StartFromClick;
  FMoreMenu.Items.Add(Item);
  Item := TMenuItem.Create(FMoreMenu);
  Item.Caption := rsTourTutorial;
  Item.OnClick := @TutorialClick;
  FMoreMenu.Items.Add(Item);
end;

// The bubble folded: "Tour: step 4 of 12" to open it again, and × to leave
procedure TTourBubble.CreateChip;
var
  Close: TButton;
begin
  FChip := TPanel.Create(Self);
  FChip.Visible := False;
  FChip.BevelOuter := bvNone;
  FChip.AutoSize := True;
  FChip.Parent := FForm;
  FChipButton := NewButton(FChip, '', rsTourChipHint, alLeft, @ChipClick);
  FChipButton.BorderSpacing.Right := 0;
  Close := NewButton(FChip, '×', rsTourLeaveHint, alLeft, @LeaveClick);
  Close.BorderSpacing.Right := 0;
end;

procedure TTourBubble.CreateHint;
var
  Text: TLabel;
  Close: TSpeedButton;
begin
  FHint := TPanel.Create(Self);
  FHint.Visible := False;
  FHint.BevelOuter := bvNone;
  FHint.BorderStyle := bsSingle;
  FHint.Color := clWindow;
  FHint.AutoSize := True;
  FHint.ChildSizing.LeftRightSpacing := FForm.Scale96ToForm(BUBBLE_PADDING);
  FHint.ChildSizing.TopBottomSpacing := FForm.Scale96ToForm(8);
  FHint.Parent := FForm;
  Text := TLabel.Create(Self);
  Text.Caption := rsTourHint;
  Text.Layout := tlCenter;
  Text.Align := alLeft;
  Text.BorderSpacing.Right := FForm.Scale96ToForm(BUBBLE_PADDING);
  Inc(FButtonOrder);
  Text.Left := FButtonOrder * 1000;
  Text.Parent := FHint;
  NewButton(FHint, rsTourStart, rsTourHintStartHint, alLeft, @HintStartClick).Font.Style := [fsBold];
  Close := TSpeedButton.Create(Self);
  Close.Caption := '×';
  Close.Flat := True;
  Close.Hint := rsTourHintClose;
  Close.ShowHint := True;
  Close.AutoSize := True;
  Inc(FButtonOrder);
  Close.Left := FButtonOrder * 1000;
  Close.Align := alLeft;
  Close.OnClick := @HintCloseClick;
  Close.Parent := FHint;
end;

procedure TTourBubble.ShowFirstHint;
begin
  if Assigned(FRunner) then
    Exit;
  FHint.Visible := True;
  PlaceHint;
end;

// Centred near the canvas's top
procedure TTourBubble.PlaceHint;
var
  Canvas: TRect;
begin
  if not FHint.Visible then
    Exit;
  Canvas := CanvasBox;
  FHint.SetBounds(Max(Canvas.Left, (Canvas.Left + Canvas.Right - FHint.Width) div 2),
    Canvas.Top + 3 * FForm.Scale96ToForm(TOUR_BUBBLE_MARGIN), FHint.Width, FHint.Height);
  FHint.BringToFront;
end;

procedure TTourBubble.HintStartClick(Sender: TObject);
begin
  FHint.Visible := False;
  if Assigned(FOnHintStart) then
    FOnHintStart(Self);
end;

// Closed for good; a settings file that cannot be written offers it next time
procedure TTourBubble.HintCloseClick(Sender: TObject);
var
  Err: string;
begin
  FHint.Visible := False;
  SaveUserTourHintClosed(Err);
end;

function TTourBubble.UI: TTourUIState;
begin
  if Assigned(FOnGetUI) then
    Result := FOnGetUI()
  else
    Result := Default(TTourUIState);
end;

procedure TTourBubble.Follow(const AUI: TTourUIState);
begin
  if Assigned(FOnFollow) then
    FOnFollow(AUI);
end;

function TTourBubble.Running: boolean;
begin
  Result := Assigned(FRunner);
end;

function TTourBubble.Start(const TourName, Text: string; StepIndex: integer; out ErrorMessage: string): boolean;
begin
  Finish;
  FHint.Visible := False;
  if FDocument.ChangeOpen then
  begin
    ErrorMessage := rsTourBusy;
    Exit(False);
  end;
  FTour := TTour.Create;
  Result := FTour.LoadFromText(Text, ErrorMessage) and CheckTourNames(FTour, FCaller, ErrorMessage);
  if Result then
  begin
    FTourName := TourName;
    if (StepIndex < 0) or (StepIndex > High(FTour.Steps)) then
      StepIndex := 0;
    FRunner := TTourRunner.Create(FTour, FCaller);
    Result := FRunner.Replay(FDocument, StepIndex, ErrorMessage) and FRunner.GoToStep(StepIndex, ErrorMessage);
  end;
  if not Result then
  begin
    Stop;
    Exit;
  end;
  if Assigned(FOnStarted) then
    FOnStarted(Self);
  Follow(FRunner.ShownUI);
  FPaused := False;
  StepBegan;
end;

procedure TTourBubble.Stop;
var
  Side: integer;
begin
  FShowTimer.Enabled := False;
  FBusy := False;
  FreeAndNil(FRunner);
  FreeAndNil(FTour);
  FBubble.Visible := False;
  FChip.Visible := False;
  for Side := 0 to High(FFrame) do
    FFrame[Side].Visible := False;
  FLit := nil;
  FCanvas.HideTourPointer;
end;

procedure TTourBubble.Finish;
begin
  if Assigned(FRunner) then
    Stop;
end;

procedure TTourBubble.DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
begin
  // The user is drafting, or opened a pattern: the hint is in the way
  if FHint.Visible and (Changes * [dcPattern, dcObjectsReplaced] <> []) then
    FHint.Visible := False;
  if not Assigned(FRunner) then
    Exit;
  if Changes * [dcPattern, dcObjectsReplaced] <> [] then
    Inc(FChanges);
  WindowChanged;
end;

procedure TTourBubble.WindowChanged;
begin
  if Assigned(FRunner) and not FBusy and not FCheckQueued then
  begin
    FCheckQueued := True;
    Application.QueueAsyncCall(@CheckDue, 0);
  end;
end;

procedure TTourBubble.CheckDue(Data: PtrInt);
begin
  FCheckQueued := False;
  if Assigned(FRunner) and not FBusy then
    Check;
end;

procedure TTourBubble.Check;
begin
  FCheck := FRunner.Check(FDocument, UI);
  Render;
end;

procedure TTourBubble.Refuse(const Reason: string);
begin
  FBusy := False;
  FRefusal := Reason;
  Render;
end;

procedure TTourBubble.MarkStep;
begin
  FChangesAtStep := FChanges;
end;

// A new step: no refusal, an object it points at brought into view once
procedure TTourBubble.StepBegan;
var
  Anchor: TTourAnchor;
  Err: string;
begin
  FRefusal := '';
  FBusy := False;
  MarkStep;
  // Kept for Continue; a settings file that cannot be written loses only that
  if FTourName <> '' then
    SaveUserTourProgress(FTourName, FRunner.Step.Id, FRunner.IsLastStep, Err);
  Anchor := FAnchors.Target(FRunner.Step.Point);
  if Anchor.HasPlace then
    FCanvas.RevealPlace(Anchor.Place);
  Check;
end;

// Back, Start over and Start this step again make the pattern again, so
// they ask first when the user has changed it since the step began
function TTourBubble.GoToStep(Index: integer): boolean;
var
  Err: string;
begin
  Result := False;
  if not Assigned(FRunner) or FBusy then
    Exit;
  if FDocument.ChangeOpen then
  begin
    Refuse(rsTourBusy);
    Exit;
  end;
  if (FChanges <> FChangesAtStep) and (MessageDlg(Format(rsTourRebuild, [Index + 1]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  FBusy := True;
  if not FRunner.Replay(FDocument, Index, Err) or not FRunner.GoToStep(Index, Err) then
  begin
    Stop;
    MessageDlg(Err, mtError, [mbOK], 0);
    Exit;
  end;
  Follow(FRunner.ShownUI);
  StepBegan;
  Result := True;
end;

// The label's text, and its height for the text wrapped at its width
procedure TTourBubble.SetText(ALabel: TBubbleText; const Text: string);
var
  Box: TRect;
begin
  ALabel.Caption := Text;
  Box := Rect(0, 0, ALabel.Width, 0);
  if Text <> '' then
  begin
    FMeasure.Canvas.Font.Assign(ALabel.Font);
    DrawText(FMeasure.Canvas.Handle, PChar(Text), Length(Text), Box, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  end;
  ALabel.Height := Box.Bottom;
  ALabel.Invalidate;
end;

// Showing a hidden aligned control puts it last; this puts them back in order
procedure TTourBubble.KeepOrder(const Controls: array of TControl; Vertical: boolean);
var
  Index: integer;
begin
  for Index := 0 to High(Controls) do
    if Vertical then
      Controls[Index].Top := Index * Controls[Index].Parent.Height
    else
      Controls[Index].Left := Index * Controls[Index].Parent.Width;
end;

procedure TTourBubble.Render;
var
  Step: TTourStep;
  Done, Waits: boolean;
  Anchor: TTourAnchor;
begin
  if not Assigned(FRunner) then
    Exit;
  Step := FRunner.Step;
  FChipButton.Caption := Format(rsTourChip, [FRunner.StepIndex + 1, Length(FTour.Steps)]);
  FHeading.Caption := FTour.Title + ' · ' + Format(rsTourStepOf, [FRunner.StepIndex + 1, Length(FTour.Steps)]);
  SetText(FText, Step.Say);
  Anchor := FAnchors.Target(Step.Point);
  SetText(FWay, Anchor.Way);
  FWay.Visible := Anchor.Way <> '';
  Waits := Step.Wait.Kind <> twNext;
  Done := (FCheck.Status = tsDone) or not Waits;
  FStepAgainButton.Visible := False;
  FUndoButton.Visible := False;
  FTutorialButton.Visible := False;
  FSaveButton.Visible := False;
  FStatus.Color := clWindow;
  if FRefusal <> '' then
  begin
    SetText(FStatusText, FRefusal);
    FStatus.Color := DIFFERS_COLOR;
    FStepAgainButton.Visible := True;
  end
  else if FRunner.IsLastStep and Done then
  begin
    SetText(FStatusText, rsTourFinished);
    FStatus.Color := DONE_COLOR;
    FTutorialButton.Visible := True;
    FSaveButton.Visible := True;
  end
  else if FCheck.Status = tsDiffers then
  begin
    SetText(FStatusText, FCheck.Message);
    FStatus.Color := DIFFERS_COLOR;
    FUndoButton.Visible := True;
  end
  else if (FCheck.Status = tsDone) and Waits then
  begin
    SetText(FStatusText, rsTourDone);
    FStatus.Color := DONE_COLOR;
  end
  else
    SetText(FStatusText, '');
  FStatus.Visible := FStatusText.Caption <> '';
  FBackButton.Enabled := not FBusy and (FRunner.StepIndex > 0);
  FMoreButton.Enabled := not FBusy;
  FShowMeButton.Visible := Length(Step.Actions) > 0;
  FShowMeButton.Enabled := not FBusy and (FCheck.Status <> tsDone);
  FNextButton.Visible := not FRunner.IsLastStep;
  FNextButton.Enabled := not FBusy and Done;
  KeepOrder([FStepAgainButton, FUndoButton, FTutorialButton, FSaveButton]);
  KeepOrder([FShowMeButton, FNextButton]);
  KeepOrder([FTopRow, FText, FWay, FStatus, FButtonRow], True);
  FBubble.Visible := not FPaused;
  FChip.Visible := FPaused;
  if not FBusy then
    if FPaused then
      Light(nil)
    else
      Light(Anchor.Control);
  Place;
end;

// A control's box in the form's client pixels
function TTourBubble.BoxOf(Control: TControl): TRect;
var
  TopLeft: TPoint;
begin
  TopLeft := FForm.ScreenToClient(Control.ClientToScreen(Point(0, 0)));
  Result := Rect(TopLeft.X, TopLeft.Y, TopLeft.X + Control.Width, TopLeft.Y + Control.Height);
end;

function TTourBubble.CanvasBox: TRect;
begin
  Result := BoxOf(FCanvas);
end;

// Beside what the step points at, or in the canvas's top left corner when
// it points at nothing or at a place scrolled out of sight
procedure TTourBubble.Place;
var
  Anchor: TTourAnchor;
  Target, Canvas: TRect;
  At: TPoint;
  Side: TTourBubbleSide;
  Found: boolean;
begin
  if not Assigned(FRunner) then
    Exit;
  PlaceChip;
  if FPaused then
    Exit;
  Canvas := CanvasBox;
  Anchor := FAnchors.Target(FRunner.Step.Point);
  Found := False;
  if Assigned(Anchor.Control) then
  begin
    Target := BoxOf(Anchor.Control);
    Found := True;
  end
  else if Anchor.HasPlace then
  begin
    At := FCanvas.PlaceToClient(Anchor.Place);
    Found := PtInRect(Rect(0, 0, FCanvas.ClientWidth, FCanvas.ClientHeight), At);
    At := Point(At.X + Canvas.Left, At.Y + Canvas.Top);
    Target := Rect(At.X, At.Y, At.X, At.Y);
  end;
  if Found then
    At := PlaceTourBubble(Target, Size(FBubble.Width, FBubble.Height), Size(FForm.ClientWidth, FForm.ClientHeight),
      FForm.Scale96ToForm(TOUR_BUBBLE_GAP), FForm.Scale96ToForm(TOUR_BUBBLE_MARGIN), Side)
  else
    At := Point(Canvas.Left + FForm.Scale96ToForm(TOUR_BUBBLE_GAP), Canvas.Top + FForm.Scale96ToForm(TOUR_BUBBLE_GAP));
  FBubble.SetBounds(At.X, At.Y, FBubble.Width, FBubble.Height);
  FBubble.BringToFront;
  // Its labels are drawn on it, and a move can leave part of them undrawn
  FBubble.Invalidate;
end;

// In the canvas's bottom left corner
procedure TTourBubble.PlaceChip;
var
  Canvas: TRect;
  Margin: integer;
begin
  if not FChip.Visible then
    Exit;
  Canvas := CanvasBox;
  Margin := FForm.Scale96ToForm(TOUR_BUBBLE_MARGIN);
  FChip.SetBounds(Canvas.Left + Margin, Canvas.Bottom - Margin - FChip.Height, FChip.Width, FChip.Height);
  FChip.BringToFront;
end;

// A frame round Control, or none
procedure TTourBubble.Light(Control: TControl);
var
  Box: TRect;
  Line, Side: integer;
begin
  FLit := Control;
  if not Assigned(Control) or not IsShownControl(Control) then
  begin
    for Side := 0 to High(FFrame) do
      FFrame[Side].Visible := False;
    Exit;
  end;
  Line := FForm.Scale96ToForm(FRAME_WIDTH);
  Box := BoxOf(Control);
  Box.Inflate(Line, Line);
  FFrame[0].SetBounds(Box.Left, Box.Top, Box.Width, Line);
  FFrame[1].SetBounds(Box.Left, Box.Bottom - Line, Box.Width, Line);
  FFrame[2].SetBounds(Box.Left, Box.Top, Line, Box.Height);
  FFrame[3].SetBounds(Box.Right - Line, Box.Top, Line, Box.Height);
  for Side := 0 to High(FFrame) do
  begin
    FFrame[Side].Visible := True;
    FFrame[Side].BringToFront;
  end;
end;

procedure TTourBubble.Reposition;
begin
  PlaceHint;
  if Assigned(FRunner) then
  begin
    Light(FLit);
    Place;
  end;
end;

// Show me: each item in turn, the pointer at its place or the frame round
// the widget it uses, a rest, then the runner does it and the window follows
procedure TTourBubble.ShowMeClick(Sender: TObject);
var
  Err: string;
begin
  if not Assigned(FRunner) or FBusy then
    Exit;
  if FDocument.ChangeOpen then
  begin
    Refuse(rsTourBusy);
    Exit;
  end;
  if not FRunner.MatchesBefore(FDocument, Err) then
  begin
    Refuse(Err);
    Exit;
  end;
  FRunner.BeginShowMe(UI);
  FRefusal := '';
  FBusy := True;
  FShowIndex := 0;
  Render;
  ShowItem;
end;

procedure TTourBubble.ShowItem;
var
  At: TVec2;
  Control: TControl;
  Shown: boolean;
begin
  if FShowIndex > High(FRunner.Step.Actions) then
  begin
    EndShowMe;
    Check;
    Exit;
  end;
  Shown := FRunner.ActionPlace(FDocument, FShowIndex, At);
  if Shown then
  begin
    Light(nil);
    FCanvas.RevealPlace(At);
    FCanvas.ShowTourPointer(At);
  end
  else
  begin
    FCanvas.HideTourPointer;
    Control := FAnchors.ItemControl(FRunner.Step.Actions[FShowIndex]);
    Light(Control);
    Shown := Assigned(Control);
  end;
  if Shown then
    FShowTimer.Interval := SHOW_ME_REST
  else
    FShowTimer.Interval := 1;
  FShowTimer.Enabled := True;
end;

procedure TTourBubble.ShowTimerTick(Sender: TObject);
var
  Err: string;
begin
  FShowTimer.Enabled := False;
  if not Assigned(FRunner) then
    Exit;
  if FDocument.ChangeOpen then
  begin
    EndShowMe;
    Refuse(rsTourBusy);
    Exit;
  end;
  if not FRunner.DoAction(FDocument, FShowIndex, Err) then
  begin
    EndShowMe;
    Refuse(Err);
    Exit;
  end;
  Follow(FRunner.ShownUI);
  Inc(FShowIndex);
  ShowItem;
end;

procedure TTourBubble.EndShowMe;
begin
  FShowTimer.Enabled := False;
  FRunner.EndShowMe;
  FCanvas.HideTourPointer;
  FBusy := False;
  Light(nil);
  MarkStep;
end;

procedure TTourBubble.NextClick(Sender: TObject);
var
  Err: string;
begin
  if not Assigned(FRunner) or FBusy or FRunner.IsLastStep then
    Exit;
  Check;
  if not FNextButton.Enabled then
    Exit;
  if not FRunner.Next(Err) then
  begin
    Stop;
    MessageDlg(Err, mtError, [mbOK], 0);
    Exit;
  end;
  StepBegan;
end;

procedure TTourBubble.BackClick(Sender: TObject);
begin
  if Assigned(FRunner) and (FRunner.StepIndex > 0) then
    GoToStep(FRunner.StepIndex - 1);
end;

procedure TTourBubble.MoreClick(Sender: TObject);
var
  At: TPoint;
begin
  At := FMoreButton.ClientToScreen(Point(0, FMoreButton.Height));
  FMoreMenu.PopUp(At.X, At.Y);
end;

procedure TTourBubble.StartOverClick(Sender: TObject);
begin
  GoToStep(0);
end;

procedure TTourBubble.StartFromClick(Sender: TObject);
var
  Index: integer;
begin
  if Assigned(FRunner) and ChooseTourStep(FForm, FTour, FRunner.StepIndex, Index) then
    GoToStep(Index);
end;

procedure TTourBubble.TutorialClick(Sender: TObject);
begin
  if Assigned(FTour) then
    ShowGuidePage(TourGuidePage(FTour.Tutorial));
end;

procedure TTourBubble.PauseClick(Sender: TObject);
begin
  FPaused := True;
  Render;
end;

procedure TTourBubble.ChipClick(Sender: TObject);
begin
  FPaused := False;
  Check;
end;

procedure TTourBubble.LeaveClick(Sender: TObject);
begin
  Finish;
end;

procedure TTourBubble.StepAgainClick(Sender: TObject);
begin
  if Assigned(FRunner) then
  begin
    // The pattern lacks what the step needs, so it is made again as it was
    FChangesAtStep := FChanges;
    GoToStep(FRunner.StepIndex);
  end;
end;

procedure TTourBubble.UndoClick(Sender: TObject);
begin
  if Assigned(FOnUndo) then
    FOnUndo(Self);
end;

procedure TTourBubble.SaveClick(Sender: TObject);
begin
  if Assigned(FOnSave) then
    FOnSave(Self);
end;

end.
