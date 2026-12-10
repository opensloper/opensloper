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
// web/src/ui/tourPanel.ts on the web: the Tour panel above the canvas, with
// the step's text, its check and the buttons; the small bubble beside the
// tool, tab, row or object to use, with a frame round a widget. The runner
// (Sloper.Editor.Tour) runs the tour on the window's document; this shows it,
// checks the step on every change the main form reports, and shows Show me
// item by item: the canvas's pointer at each click's place, or the frame
// round the widget an item uses, then the runner does the item and the
// window follows. A tour's text is shown as plain text, never as markup.
unit Sloper.UI.TourPanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, Forms, ExtCtrls, StdCtrls, ComCtrls, Buttons, Menus, Graphics, Sloper.Core.Geometry, Sloper.Core.Tour,
  Sloper.Document.PatternDocument, Sloper.Editor.Tour, Sloper.API.TourCaller, Sloper.UI.Canvas, Sloper.UI.TourAnchors;

type
  TTourUIEvent = function: TTourUIState of object;

  // One line of text, centred in the control's height and cut short with an
  // ellipsis when it does not fit
  TTourText = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

  // The bubble beside what the step points at: the step's number and the way
  // to reach it, with an arrow towards it
  TTourMarker = class(TCustomControl)
  protected
    procedure Paint; override;
  public
    // Shown, sized to AText, with the arrow on Side, the side facing the target
    procedure ShowText(const AText: string; Side: TTourBubbleSide);
    // A click hides it, so the text under it can be read
    property OnClick;
  end;

  TTourFollowEvent = procedure(const UI: TTourUIState) of object;

  TTourPanel = class(TComponent)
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
    FPanel, FButtonRow, FSpeedRow, FStatus, FStatusButtons, FShowMeHolder: TPanel;
    FHeading, FStatusLabel, FSpeedValue: TLabel;
    FSpeedBar: TTrackBar;
    // Show me's speed in per cent, kept in the settings
    FSpeed: integer;
    FText: TMemo;
    FStatusText: TTourText;
    FMarker: TTourMarker;
    FBackButton, FMoreButton, FMarkerButton, FShowMeButton, FNextButton: TButton;
    // The user hid the bubble, until the step changes
    FMarkerHidden: boolean;
    FStepAgainButton, FUndoButton, FTutorialButton, FSaveButton: TButton;
    // The tutorial at the step's section, and the step's other guide pages
    FReadMoreButton: TButton;
    FLinkButtons: array[0..TOUR_MAX_MORE - 1] of TButton;
    // The first-use hint on the canvas, offering the first tour
    FHint: TPanel;
    FOnHintStart: TNotifyEvent;
    FMoreMenu: TPopupMenu;
    FFrame: array[0..3] of TPanel;
    FButtonOrder: integer;
    FOnGetUI: TTourUIEvent;
    FOnFollow: TTourFollowEvent;
    FOnSave, FOnUndo, FOnStarted: TNotifyEvent;
    function NewButton(AParent: TWinControl; const ACaption, AHint: string; AAlign: TAlign; AHandler: TNotifyEvent): TButton;
    procedure CreatePanel(Host: TWinControl);
    procedure CreateHint;
    procedure PlaceHint;
    procedure HintStartClick(Sender: TObject);
    procedure HintCloseClick(Sender: TObject);
    function UI: TTourUIState;
    procedure Follow(const AUI: TTourUIState);
    procedure ShowPanel;
    procedure Stop;
    procedure DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
    procedure CheckDue(Data: PtrInt);
    procedure Check;
    procedure Refuse(const Reason: string);
    procedure MarkStep;
    procedure StepBegan;
    function GoToStep(Index: integer): boolean;
    procedure Render;
    procedure KeepOrder(const Controls: array of TControl);
    procedure Place;
    procedure Light(Control: TControl);
    function BoxOf(Control: TControl): TRect;
    function CanvasBox: TRect;
    procedure ShowItem;
    procedure EndShowMe;
    procedure ShowTimerTick(Sender: TObject);
    procedure NextClick(Sender: TObject);
    procedure BackClick(Sender: TObject);
    procedure MoreClick(Sender: TObject);
    procedure MarkerButtonClick(Sender: TObject);
    procedure MarkerClick(Sender: TObject);
    procedure SpeedChange(Sender: TObject);
    procedure StartOverClick(Sender: TObject);
    procedure StartFromClick(Sender: TObject);
    procedure TutorialClick(Sender: TObject);
    procedure ReadMoreClick(Sender: TObject);
    procedure LinkClick(Sender: TObject);
    procedure ShowMeClick(Sender: TObject);
    procedure LeaveClick(Sender: TObject);
    procedure StepAgainClick(Sender: TObject);
    procedure UndoClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
  public
    // The panel goes at the top of Host, above the rulers; the bubble, frame
    // and hint float over Form
    constructor Create(AForm: TCustomForm; Host: TWinControl; ADocument: TPatternDocument; AAnchors: TTourAnchors;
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
  // Spacing in the panel, the bubble's and the frame's lines, in pixels at 96 dpi
  PANEL_PADDING = 8;
  PANEL_GAP = 4;
  MARKER_PADDING = 6;
  FRAME_WIDTH = 2;
  // The lines of the step's text the panel shows; longer text scrolls
  PANEL_TEXT_LINES = 3;
  MEMO_MARGINS = 16;
  // How long Show me rests on what an item uses before doing it, in ms, at
  // the default speed
  SHOW_ME_REST = 700;
  SPEED_BAR_WIDTH = 160;
  TOUR_BLUE = $D67425;
  // The bubble's arrow on each side, the side facing the target
  MARKER_ARROWS: array[TTourBubbleSide] of string = ('◀ ', ' ▶', '▲ ', '▼ ');

procedure TTourText.Paint;
var
  Box: TRect;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  Canvas.Brush.Style := bsClear;
  Box := ClientRect;
  DrawText(Canvas.Handle, PChar(Caption), Length(Caption), Box, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TTourMarker.Paint;
begin
  Canvas.Brush.Color := TOUR_BLUE;
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  Canvas.Brush.Style := bsClear;
  Canvas.TextOut(Scale96ToForm(MARKER_PADDING), (ClientHeight - Canvas.TextHeight(Caption)) div 2, Caption);
end;

procedure TTourMarker.ShowText(const AText: string; Side: TTourBubbleSide);
var
  Measure: TBitmap;
  Size: TSize;
begin
  if Side = tbsRight then
    Caption := AText + MARKER_ARROWS[Side]
  else
    Caption := MARKER_ARROWS[Side] + AText;
  Measure := TBitmap.Create;
  try
    Measure.SetSize(1, 1);
    Measure.Canvas.Font.Assign(Font);
    Size := Measure.Canvas.TextExtent(Caption);
  finally
    FreeAndNil(Measure);
  end;
  SetBounds(Left, Top, Size.cx + 2 * Scale96ToForm(MARKER_PADDING), Size.cy + Scale96ToForm(MARKER_PADDING));
  Visible := True;
  Invalidate;
end;

constructor TTourPanel.Create(AForm: TCustomForm; Host: TWinControl; ADocument: TPatternDocument; AAnchors: TTourAnchors;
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
  FMarker := TTourMarker.Create(Self);
  FMarker.Visible := False;
  FMarker.Font.Color := clWhite;
  FMarker.Font.Style := [fsBold];
  FMarker.Cursor := crHandPoint;
  FMarker.Hint := rsTourMarkerHint;
  FMarker.ShowHint := True;
  FMarker.OnClick := @MarkerClick;
  FMarker.Parent := FForm;
  CreatePanel(Host);
  CreateHint;
  FDocument.AddListener(@DocumentChanged);
end;

destructor TTourPanel.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  FDocument.RemoveListener(@DocumentChanged);
  FreeAndNil(FRunner);
  FreeAndNil(FTour);
  FreeAndNil(FCaller);
  inherited Destroy;
end;

function TTourPanel.NewButton(AParent: TWinControl; const ACaption, AHint: string; AAlign: TAlign; AHandler: TNotifyEvent): TButton;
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
  Result.BorderSpacing.Right := FForm.Scale96ToForm(PANEL_GAP);
  Result.OnClick := AHandler;
  Result.Parent := AParent;
end;

// Top to bottom: the heading and close button, the step's text, Show me's
// speed, the check with its buttons, then Back, More, Hide marker, Show me and Next
procedure TTourPanel.CreatePanel(Host: TWinControl);
var
  Top, Buttons, Left: TPanel;
  Close: TSpeedButton;
  Item: TMenuItem;
  Measure: TBitmap;
  LineHeight, Index: integer;
  SpeedLabel: TLabel;

  function Row(AParent: TWinControl; AAlign: TAlign): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.BevelOuter := bvNone;
    Result.AutoSize := True;
    Result.Align := AAlign;
    Result.ParentColor := True;
    Result.Parent := AParent;
  end;

begin
  FPanel := TPanel.Create(Self);
  FPanel.Visible := False;
  FPanel.BevelOuter := bvNone;
  FPanel.BorderStyle := bsSingle;
  FPanel.Color := clWindow;
  FPanel.AutoSize := True;
  FPanel.Align := alTop;
  FPanel.ChildSizing.LeftRightSpacing := FForm.Scale96ToForm(PANEL_PADDING);
  FPanel.ChildSizing.TopBottomSpacing := FForm.Scale96ToForm(PANEL_GAP);
  FPanel.Parent := Host;
  Top := Row(FPanel, alTop);
  Top.Top := 0;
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
  // A few lines high whatever the step says, so the canvas below never
  // moves from step to step; a longer text scrolls
  Measure := TBitmap.Create;
  try
    Measure.SetSize(1, 1);
    Measure.Canvas.Font.Assign(FForm.Font);
    LineHeight := Measure.Canvas.TextHeight('Ag');
  finally
    FreeAndNil(Measure);
  end;
  FText := TMemo.Create(Self);
  FText.ReadOnly := True;
  FText.TabStop := False;
  FText.WordWrap := True;
  FText.ScrollBars := ssAutoVertical;
  FText.BorderStyle := bsNone;
  FText.ParentColor := True;
  FText.Align := alTop;
  FText.Top := 1000;
  // The memo's own margins above and below come on top of the lines
  FText.Height := PANEL_TEXT_LINES * LineHeight + FForm.Scale96ToForm(MEMO_MARGINS);
  FText.BorderSpacing.Top := FForm.Scale96ToForm(PANEL_GAP);
  FText.Parent := FPanel;
  // Show me's speed: its name, the slider, then its value. Sized by hand
  // when shown, as the status line is
  FSpeedRow := TPanel.Create(Self);
  FSpeedRow.BevelOuter := bvNone;
  FSpeedRow.ParentColor := True;
  FSpeedRow.Align := alTop;
  FSpeedRow.Top := 1500;
  FSpeedRow.BorderSpacing.Top := FForm.Scale96ToForm(PANEL_GAP);
  FSpeedRow.Parent := FPanel;
  SpeedLabel := TLabel.Create(Self);
  SpeedLabel.Caption := rsTourSpeed;
  SpeedLabel.Layout := tlCenter;
  SpeedLabel.Align := alLeft;
  SpeedLabel.Left := 0;
  SpeedLabel.BorderSpacing.Right := FForm.Scale96ToForm(PANEL_GAP);
  SpeedLabel.Parent := FSpeedRow;
  FSpeed := UserTourSpeed;
  FSpeedBar := TTrackBar.Create(Self);
  FSpeedBar.Min := TOUR_SPEED_MIN;
  FSpeedBar.Max := TOUR_SPEED_MAX;
  FSpeedBar.Frequency := TOUR_SPEED_STEP;
  FSpeedBar.LineSize := TOUR_SPEED_STEP;
  FSpeedBar.PageSize := TOUR_SPEED_STEP;
  FSpeedBar.TickStyle := tsNone;
  FSpeedBar.Position := FSpeed;
  FSpeedBar.Hint := rsTourSpeedHint;
  FSpeedBar.ShowHint := True;
  FSpeedBar.Width := FForm.Scale96ToForm(SPEED_BAR_WIDTH);
  FSpeedBar.Align := alLeft;
  FSpeedBar.Left := 1000;
  FSpeedBar.OnChange := @SpeedChange;
  FSpeedBar.Parent := FSpeedRow;
  FSpeedValue := TLabel.Create(Self);
  FSpeedValue.Caption := Format(rsTourSpeedValue, [FSpeed]);
  FSpeedValue.Layout := tlCenter;
  FSpeedValue.Align := alLeft;
  FSpeedValue.Left := 2000;
  FSpeedValue.BorderSpacing.Left := FForm.Scale96ToForm(PANEL_GAP);
  FSpeedValue.Parent := FSpeedRow;
  // The step's status, with its buttons.
  // One line, always there, so the panel keeps its height; sized to the
  // buttons when shown, as autosizing stretched them
  FStatus := TPanel.Create(Self);
  FStatus.BevelOuter := bvNone;
  FStatus.ParentColor := True;
  FStatus.Align := alTop;
  FStatus.Top := 2000;
  FStatus.BorderSpacing.Top := FForm.Scale96ToForm(PANEL_GAP);
  FStatus.Parent := FPanel;
  FStatusButtons := Row(FStatus, alRight);
  FStatusButtons.Visible := False;
  FReadMoreButton := NewButton(FStatusButtons, rsTourReadMore, rsTourReadMoreHint, alLeft, @ReadMoreClick);
  for Index := 0 to High(FLinkButtons) do
  begin
    FLinkButtons[Index] := NewButton(FStatusButtons, '', '', alLeft, @LinkClick);
    FLinkButtons[Index].Tag := Index;
  end;
  FStepAgainButton := NewButton(FStatusButtons, rsTourStepAgain, rsTourStepAgainHint, alLeft, @StepAgainClick);
  FUndoButton := NewButton(FStatusButtons, rsTourUndo, '', alLeft, @UndoClick);
  FTutorialButton := NewButton(FStatusButtons, rsTourTutorial, '', alLeft, @TutorialClick);
  FSaveButton := NewButton(FStatusButtons, rsTourSave, '', alLeft, @SaveClick);
  FSaveButton.BorderSpacing.Right := 0;
  // Back, More and Hide marker at the left, Show me and Next at the right
  Buttons := Row(FPanel, alTop);
  Buttons.AutoSize := False;
  FButtonRow := Buttons;
  Buttons.Top := 3000;
  Buttons.BorderSpacing.Top := FForm.Scale96ToForm(PANEL_GAP);
  Left := Row(Buttons, alLeft);
  FBackButton := NewButton(Left, rsTourBack, rsTourBackHint, alLeft, @BackClick);
  FMoreButton := NewButton(Left, rsTourMore + ' ▾', '', alLeft, @MoreClick);
  FMarkerButton := NewButton(Left, rsTourHideMarker, rsTourMarkerHint, alLeft, @MarkerButtonClick);
  FMarkerButton.Enabled := False;
  FShowMeHolder := Row(Buttons, alRight);
  FShowMeButton := NewButton(FShowMeHolder, rsTourShowMe, rsTourShowMeHint, alLeft, @ShowMeClick);
  FNextButton := NewButton(FShowMeHolder, rsTourNext, rsTourNextHint, alLeft, @NextClick);
  FNextButton.BorderSpacing.Right := 0;
  FNextButton.Font.Style := [fsBold];
  // Its name, then its value
  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Caption := rsTourStatus;
  FStatusLabel.Layout := tlCenter;
  FStatusLabel.Align := alLeft;
  FStatusLabel.BorderSpacing.Right := FForm.Scale96ToForm(PANEL_GAP);
  FStatusLabel.Parent := FStatus;
  FStatusText := TTourText.Create(Self);
  FStatusText.ParentColor := True;
  FStatusText.ShowHint := True;
  FStatusText.Align := alClient;
  FStatusText.Parent := FStatus;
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

procedure TTourPanel.CreateHint;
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
  FHint.ChildSizing.LeftRightSpacing := FForm.Scale96ToForm(PANEL_PADDING);
  FHint.ChildSizing.TopBottomSpacing := FForm.Scale96ToForm(PANEL_PADDING);
  FHint.Parent := FForm;
  Text := TLabel.Create(Self);
  Text.Caption := rsTourHint;
  Text.Layout := tlCenter;
  Text.Align := alLeft;
  Text.BorderSpacing.Right := FForm.Scale96ToForm(PANEL_PADDING);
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

procedure TTourPanel.ShowFirstHint;
begin
  if Assigned(FRunner) then
    Exit;
  FHint.Visible := True;
  PlaceHint;
end;

// Centred near the canvas's top
procedure TTourPanel.PlaceHint;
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

// The hint stays until the tour starts (Start hides it), so it is still
// offered should the user cancel the question about saving first
procedure TTourPanel.HintStartClick(Sender: TObject);
begin
  if Assigned(FOnHintStart) then
    FOnHintStart(Self);
end;

// Closed for good; a settings file that cannot be written offers it next time
procedure TTourPanel.HintCloseClick(Sender: TObject);
var
  Err: string;
begin
  FHint.Visible := False;
  SaveUserTourHintClosed(Err);
end;

function TTourPanel.UI: TTourUIState;
begin
  if Assigned(FOnGetUI) then
    Result := FOnGetUI()
  else
    Result := Default(TTourUIState);
end;

procedure TTourPanel.Follow(const AUI: TTourUIState);
begin
  if Assigned(FOnFollow) then
    FOnFollow(AUI);
end;

function TTourPanel.Running: boolean;
begin
  Result := Assigned(FRunner);
end;

// Above the rulers: shown, an aligned control goes last, so it is put first
procedure TTourPanel.ShowPanel;
var
  ButtonWidth, ButtonHeight: integer;
begin
  if FPanel.Visible then
    Exit;
  FPanel.Visible := True;
  FNextButton.GetPreferredSize(ButtonWidth, ButtonHeight, True);
  FStatus.Height := ButtonHeight;
  FSpeedRow.Height := ButtonHeight;
  FButtonRow.Height := ButtonHeight;
  FPanel.Top := -FPanel.Height;
end;

function TTourPanel.Start(const TourName, Text: string; StepIndex: integer; out ErrorMessage: string): boolean;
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
  // Shown before the view is put back, so the view fits the canvas left
  ShowPanel;
  if Assigned(FOnStarted) then
    FOnStarted(Self);
  Follow(FRunner.ShownUI);
  StepBegan;
end;

procedure TTourPanel.Stop;
var
  Side: integer;
begin
  FShowTimer.Enabled := False;
  FBusy := False;
  FreeAndNil(FRunner);
  FreeAndNil(FTour);
  FPanel.Visible := False;
  FMarker.Visible := False;
  for Side := 0 to High(FFrame) do
    FFrame[Side].Visible := False;
  FLit := nil;
  FCanvas.HideTourPointer;
end;

procedure TTourPanel.Finish;
begin
  if Assigned(FRunner) then
    Stop;
end;

procedure TTourPanel.DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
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

procedure TTourPanel.WindowChanged;
begin
  if Assigned(FRunner) and not FBusy and not FCheckQueued then
  begin
    FCheckQueued := True;
    Application.QueueAsyncCall(@CheckDue, 0);
  end;
end;

procedure TTourPanel.CheckDue(Data: PtrInt);
begin
  FCheckQueued := False;
  if Assigned(FRunner) and not FBusy then
    Check;
end;

procedure TTourPanel.Check;
begin
  FCheck := FRunner.Check(FDocument, UI);
  Render;
end;

procedure TTourPanel.Refuse(const Reason: string);
begin
  FBusy := False;
  FRefusal := Reason;
  Render;
end;

procedure TTourPanel.MarkStep;
begin
  FChangesAtStep := FChanges;
end;

// A new step: no refusal, its text from the top, the whole drawing and an
// object it points at brought into view once
procedure TTourPanel.StepBegan;
var
  Anchor: TTourAnchor;
  Err: string;
begin
  FRefusal := '';
  FBusy := False;
  // A new step's bubble points somewhere new, so it is shown again
  FMarkerHidden := False;
  MarkStep;
  // Kept for Continue; a settings file that cannot be written loses only that
  if FTourName <> '' then
    SaveUserTourProgress(FTourName, FRunner.Step.Id, FRunner.IsLastStep, Err);
  FText.Lines.Text := FRunner.Step.Say;
  FText.SelStart := 0;
  // The whole drawing in view, zooming out as the pattern grows
  Anchor := FAnchors.Target(FRunner.Step.Point);
  FCanvas.ShowDrawing(Anchor.HasPlace, Anchor.Place);
  Check;
end;

// Back, Start over and Start this step again make the pattern again, so
// they ask first when the user has changed it since the step began
function TTourPanel.GoToStep(Index: integer): boolean;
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

// Showing a hidden aligned control puts it last; this puts them back in order
procedure TTourPanel.KeepOrder(const Controls: array of TControl);
var
  Index: integer;
begin
  for Index := 0 to High(Controls) do
    Controls[Index].Left := Index * Controls[Index].Parent.Width;
end;

procedure TTourPanel.Render;
var
  Step: TTourStep;
  Done, Waits: boolean;
  Status: string;
  Index: integer;
begin
  if not Assigned(FRunner) then
    Exit;
  Step := FRunner.Step;
  FHeading.Caption := FTour.Title + ' · ' + Format(rsTourStepOf, [FRunner.StepIndex + 1, Length(FTour.Steps)]);
  Waits := Step.Wait.Kind <> twNext;
  Done := (FCheck.Status = tsDone) or not Waits;
  FStepAgainButton.Visible := False;
  FUndoButton.Visible := False;
  FTutorialButton.Visible := False;
  FSaveButton.Visible := False;
  FReadMoreButton.Visible := FTour.Tutorial <> '';
  for Index := 0 to High(FLinkButtons) do
  begin
    FLinkButtons[Index].Visible := Index < Length(Step.More);
    if FLinkButtons[Index].Visible then
    begin
      // A label's & is shown, not taken as a shortcut
      FLinkButtons[Index].Caption := StringReplace(Step.More[Index].Caption, '&', '&&', [rfReplaceAll]);
      FLinkButtons[Index].Hint := Format(rsTourGuideLinkHint, [Step.More[Index].Caption]);
    end;
  end;
  if FRefusal <> '' then
  begin
    Status := FRefusal;
    FStepAgainButton.Visible := True;
  end
  else if FRunner.IsLastStep and Done then
  begin
    Status := rsTourFinished;
    FTutorialButton.Visible := True;
    FSaveButton.Visible := True;
  end
  else if FCheck.Status = tsDiffers then
  begin
    Status := FCheck.Message;
    FUndoButton.Visible := True;
  end
  else if (FCheck.Status = tsDone) and Waits then
    Status := rsTourDone
  else if Waits then
    Status := rsTourWaiting
  else
    Status := rsTourReadOn;
  FStatusText.Caption := Status;
  // The whole message, should it not fit
  FStatusText.Hint := Status;
  FStatusText.Invalidate;
  FBackButton.Enabled := not FBusy and (FRunner.StepIndex > 0);
  FMoreButton.Enabled := not FBusy;
  FShowMeButton.Visible := Length(Step.Actions) > 0;
  FShowMeButton.Enabled := not FBusy and (FCheck.Status <> tsDone);
  FNextButton.Visible := not FRunner.IsLastStep;
  FNextButton.Enabled := not FBusy and Done;
  KeepOrder([FReadMoreButton, FLinkButtons[0], FLinkButtons[1], FLinkButtons[2], FStepAgainButton, FUndoButton, FTutorialButton,
    FSaveButton]);
  // Empty, it would keep a height of its own and stretch the row
  FStatusButtons.Visible := FReadMoreButton.Visible or FLinkButtons[0].Visible or FStepAgainButton.Visible or FUndoButton.Visible or
    FTutorialButton.Visible or FSaveButton.Visible;
  KeepOrder([FShowMeButton, FNextButton]);
  ShowPanel;
  if not FBusy then
    Light(FAnchors.Target(Step.Point).Control);
  Place;
end;

// A control's box in the form's client pixels
function TTourPanel.BoxOf(Control: TControl): TRect;
var
  TopLeft: TPoint;
begin
  TopLeft := FForm.ScreenToClient(Control.ClientToScreen(Point(0, 0)));
  Result := Rect(TopLeft.X, TopLeft.Y, TopLeft.X + Control.Width, TopLeft.Y + Control.Height);
end;

function TTourPanel.CanvasBox: TRect;
begin
  Result := BoxOf(FCanvas);
end;

// The bubble beside what the step points at, level with it even over the
// panel. None while Show me runs, once the step is done, when it points at
// nothing or at a place out of sight, or when the user hid it; Hide marker
// is offered only when there is one to hide or show
procedure TTourPanel.Place;
var
  Anchor: TTourAnchor;
  Target, Canvas: TRect;
  At: TPoint;
  Side: TTourBubbleSide;
  Found: boolean;
  Text: string;
begin
  if not Assigned(FRunner) then
    Exit;
  Anchor := FAnchors.Target(FRunner.Step.Point);
  // Show me lights up each item instead, and a step done needs no pointing at
  if FBusy or (FCheck.Status = tsDone) then
    Found := False
  else if Assigned(Anchor.Control) then
  begin
    Target := BoxOf(Anchor.Control);
    Found := IsShownControl(Anchor.Control);
  end
  else if Anchor.HasPlace then
  begin
    Canvas := CanvasBox;
    At := FCanvas.PlaceToClient(Anchor.Place);
    Found := PtInRect(Rect(0, 0, FCanvas.ClientWidth, FCanvas.ClientHeight), At);
    At := Point(At.X + Canvas.Left, At.Y + Canvas.Top);
    Target := Rect(At.X, At.Y, At.X, At.Y);
  end
  else
    Found := False;
  FMarkerButton.Enabled := Found;
  if FMarkerHidden then
    Text := rsTourShowMarker
  else
    Text := rsTourHideMarker;
  // Set only when it changes, as the button sizes itself to it
  if FMarkerButton.Caption <> Text then
    FMarkerButton.Caption := Text;
  if not Found or FMarkerHidden then
  begin
    FMarker.Visible := False;
    Exit;
  end;
  Text := Format(rsTourMarker, [FRunner.StepIndex + 1]);
  if Anchor.Way <> '' then
    Text := Text + ': ' + Anchor.Way;
  // Sized for its side first, then placed, then given the side it got
  FMarker.ShowText(Text, tbsLeft);
  At := PlaceTourBubble(Target, Size(FMarker.Width, FMarker.Height), Size(FForm.ClientWidth, FForm.ClientHeight),
    FForm.Scale96ToForm(TOUR_BUBBLE_GAP), FForm.Scale96ToForm(TOUR_BUBBLE_MARGIN), Side);
  FMarker.ShowText(Text, Side);
  FMarker.SetBounds(At.X, At.Y, FMarker.Width, FMarker.Height);
  FMarker.BringToFront;
end;

// A frame round Control, or none
procedure TTourPanel.Light(Control: TControl);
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

procedure TTourPanel.Reposition;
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
procedure TTourPanel.ShowMeClick(Sender: TObject);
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

procedure TTourPanel.ShowItem;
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
    FShowTimer.Interval := TourSpeedDelay(SHOW_ME_REST, FSpeed)
  else
    FShowTimer.Interval := 1;
  FShowTimer.Enabled := True;
end;

procedure TTourPanel.ShowTimerTick(Sender: TObject);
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

procedure TTourPanel.EndShowMe;
begin
  FShowTimer.Enabled := False;
  FRunner.EndShowMe;
  FCanvas.HideTourPointer;
  FBusy := False;
  Light(nil);
  MarkStep;
end;

procedure TTourPanel.NextClick(Sender: TObject);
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

procedure TTourPanel.BackClick(Sender: TObject);
begin
  if Assigned(FRunner) and (FRunner.StepIndex > 0) then
    GoToStep(FRunner.StepIndex - 1);
end;

procedure TTourPanel.MoreClick(Sender: TObject);
var
  At: TPoint;
begin
  At := FMoreButton.ClientToScreen(Point(0, FMoreButton.Height));
  FMoreMenu.PopUp(At.X, At.Y);
end;

procedure TTourPanel.MarkerButtonClick(Sender: TObject);
begin
  FMarkerHidden := not FMarkerHidden;
  Place;
end;

procedure TTourPanel.MarkerClick(Sender: TObject);
begin
  FMarkerHidden := True;
  Place;
end;

// Snapped to its steps, and kept for the next tour; a settings file that
// cannot be written loses only that
procedure TTourPanel.SpeedChange(Sender: TObject);
var
  Speed: integer;
  Err: string;
begin
  Speed := Round(FSpeedBar.Position / TOUR_SPEED_STEP) * TOUR_SPEED_STEP;
  if FSpeedBar.Position <> Speed then
  begin
    FSpeedBar.Position := Speed;
    Exit;
  end;
  FSpeedValue.Caption := Format(rsTourSpeedValue, [Speed]);
  if Speed = FSpeed then
    Exit;
  FSpeed := Speed;
  SaveUserTourSpeed(Speed, Err);
end;

procedure TTourPanel.StartOverClick(Sender: TObject);
begin
  GoToStep(0);
end;

procedure TTourPanel.StartFromClick(Sender: TObject);
var
  Index: integer;
begin
  if Assigned(FRunner) and ChooseTourStep(FForm, FTour, FRunner.StepIndex, Index) then
    GoToStep(Index);
end;

procedure TTourPanel.TutorialClick(Sender: TObject);
begin
  if Assigned(FTour) then
    ShowGuidePage(TourGuidePage(FTour.Tutorial));
end;

procedure TTourPanel.ReadMoreClick(Sender: TObject);
begin
  if Assigned(FRunner) then
    ShowGuidePage(TourGuidePage(FTour.Tutorial), FRunner.Step.Section);
end;

procedure TTourPanel.LinkClick(Sender: TObject);
var
  Index: integer;
begin
  if not Assigned(FRunner) then
    Exit;
  Index := TComponent(Sender).Tag;
  if Index < Length(FRunner.Step.More) then
    ShowGuidePage(TourGuidePage(FRunner.Step.More[Index].Page), FRunner.Step.More[Index].Anchor);
end;

procedure TTourPanel.LeaveClick(Sender: TObject);
begin
  Finish;
end;

procedure TTourPanel.StepAgainClick(Sender: TObject);
begin
  if Assigned(FRunner) then
  begin
    // The pattern lacks what the step needs, so it is made again as it was
    FChangesAtStep := FChanges;
    GoToStep(FRunner.StepIndex);
  end;
end;

procedure TTourPanel.UndoClick(Sender: TObject);
begin
  if Assigned(FOnUndo) then
    FOnUndo(Self);
end;

procedure TTourPanel.SaveClick(Sender: TObject);
begin
  if Assigned(FOnSave) then
    FOnSave(Self);
end;

end.
