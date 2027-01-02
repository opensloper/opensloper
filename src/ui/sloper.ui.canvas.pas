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

// The drafting canvas: shows the pattern (drawn by Sloper.UI.PatternPainter), pans and zooms
// (with the zoom tool's box too), selects points and edges, and drags points; the other tools are objects in
// Sloper.UI.CanvasTools, which the canvas hands its clicks, moves and keys.
// Objects are held by ID, since undo and redo replace the pattern's objects.
// Every edit goes through the document as a change; a drag is one change.
unit Sloper.UI.Canvas;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, StdCtrls, ExtCtrls, Menus, Graphics, LCLType, LMessages, Sloper.Core.Geometry,
  Sloper.Core.Draft, Sloper.Core.Drag, Sloper.Core.Piece, Sloper.Core.Pattern, Sloper.Core.Transform, Sloper.Core.Settings,
  Sloper.Core.Measurements, Sloper.Core.Units, Sloper.Core.Note, Sloper.Core.TextFields, Sloper.Core.Fragment,
  Sloper.Core.PatternCheck, Sloper.Document.PatternDocument, Sloper.Editor.View, Sloper.Editor.Snap,
  Sloper.Editor.Scene, Sloper.UI.CanvasInput, Sloper.Editor.SelectionEdits, Sloper.Editor.SelectionDrag, Sloper.Editor.PieceView,
  Sloper.UI.PatternPainter, Sloper.UI.CanvasTools, Sloper.Editor.ContextMenu,
  Sloper.Editor.EndGrips, Sloper.Editor.AllSizes, Sloper.Editor.Tools, Sloper.Editor.SuggestionGrade, Sloper.Editor.TransformPlace,
  Sloper.Core.Stamp, Sloper.Core.DrapeFit;

type
  TCursorMoveEvent = procedure(Sender: TObject; const ModelPos: TVec2) of object;
  TCanvasMessageEvent = procedure(Sender: TObject; const Text: string) of object;
  // A right-click with the Select tool on ClickedKey ('' for nothing), with
  // Here under the pointer, at ScreenAt; the selection is already what the
  // menu acts on (ContextSelection)
  TCanvasContextEvent = procedure(Sender: TObject; const Here: TStringArray; const ClickedKey: string;
    const ScreenAt: TPoint) of object;

  TPatternCanvas = class(TCustomControl)
  private
    FDocument: TPatternDocument;
    FView: TViewTransform;
    FPainter: TPatternPainter;
    // Tells the tool when the button has been held still long enough (StartHold)
    FHoldTimer: TTimer;
    FRoleStyles: TRoleDisplayStyles;
    FSelection: TStringArray;
    FHoverKey: string;
    FOutsideHoverKey: string;
    FInput: TCanvasInput;
    FPressPos, FLastPos: TPoint;
    FPressKey: string;
    // A drag adds to formulas rather than leave them alone (kcDragFormula)
    FKeepFormulas: boolean;
    // Where the last plain click selected something, for clicking again to
    // pick the next of the lines there
    FLastClickPos: TPoint;
    FHasLastClick: boolean;
    // Edges drawn in the same place as others, worked out for each paint
    FPickMenu: TPopupMenu;
    FDragOffset: TVec2;
    // The whole selection being dragged; nil for one point, note or handle
    FSelectionDrag: TSelectionDrag;
    // The press landed on a curve's handle, or the handle is being dragged
    FPressHandle, FDraggingHandle: boolean;
    FHandle: TCurveHandle;
    // The field that identifies the handle under the cursor, and its curve
    FHoverHandleField, FHoverHandleEdge: string;
    FTool: TCanvasTool;
    // One of each tool, and what they ask of the canvas
    FTools: TCanvasToolHandlers;
    FToolHost: TCanvasToolHost;
    // Each tool's key, worked out once
    FToolKeys: array[TCanvasTool] of TShortCut;
    // A press on a selected callout's tip, and the tip being dragged
    FPressTip, FTipDragging: boolean;
    // Where a dragged tip snaps, and where the cursor was when it did
    FTipSnap: TSnap;
    // What was selected alone before the last press that began a click, or ''
    FSelectedBefore: string;
    // A grip of the selected edge is pressed, or dragged, and where it snaps
    FPressGrip, FGripDragging: boolean;
    FGrip: TEndGrip;
    FGripSnap: TSnap;
    FTipSnapShown: boolean;
    FTipClick: TVec2;
    FLabelMode: TLabelMode;
    FExtraLabelKeys: TStringArray;
    FDrawRole: TEdgeRole;
    // Where a guided tour's Show me is about to click, in mm; NaN when hidden
    FTourPointer: TVec2;
    FShowPieceFills: boolean;
    FFitMapKind: TFitMapKind;
    FFitMap: TFitMap;
    FFitMapTitle: string;
    // The problems the overlay marks, worked out again after each change
    FShowProblems, FProblemsStale: boolean;
    FShowDependents: boolean;
    // The pattern at its other sizes, worked out again once its changes pause:
    // every size again for each movement of a drag or a slider would be too slow
    FShowAllSizes, FAllSizesStale: boolean;
    FAllSizes: TAllSizes;
    FAllSizesTimer: TTimer;
    FOnAllSizesChange: TNotifyEvent;
    // The note whose text is being typed in the properties, and what it shows
    FPreviewNoteKey, FPreviewNoteText: string;
    FOnNoteEdit: TNotifyEvent;
    FProblems: TPatternProblemArray;
    // The grid's spacing, in GridUnit
    FGridStep: double;
    FGridUnit: TMeasureUnit;
    // The hold-for-all-labels key is down
    FLabelsHeld: boolean;
    FHorzBar, FVertBar: TScrollBar;
    // A thumb is being dragged, so its bar is left alone until it lets go
    FThumbHeld: boolean;
    // A Rotate, Mirror or Move Copy being placed, what is picked so far, and
    // what the pointer would do now (#49)
    FPicking: boolean;
    FPlace: TTransformPlace;
    FAim: TTransformAim;
    // A copy being dragged to change its transform, with FAim its ghost (#287)
    FTransformDragging: boolean;
    FTransformDrag: TTransformDrag;
    // The document's generation, which changes when another pattern is opened
    FGeneration: integer;
    FOnToolChange: TNotifyEvent;
    FOnCursorMove: TCursorMoveEvent;
    FOnCursorLeave: TNotifyEvent;
    FOnViewChange: TNotifyEvent;
    // Set once drawn: before that, laying the window out places the canvas
    FPainted: boolean;
    // The view last reported through OnViewChange
    FReportedView: TViewTransform;
    FOnMessage: TCanvasMessageEvent;
    FOnContextMenu: TCanvasContextEvent;
    FOnSelectionChange: TNotifyEvent;
    FOnNoteAdded: TNotifyEvent;
    // The point and field a drag is locked to while its formula suggestions
    // are open, and where a suggestion being hovered would put the point
    FLockKey, FLockField: string;
    FGhostShown: boolean;
    FGhost: TVec2;
    // The suggestion's object at the smallest and largest sizes
    FGradeGhosts: TGradeGhostArray;
    function DragLocked: boolean;
    procedure DrawDragGuide;
    procedure DrawTourPointer;
    procedure TakeFocus;
    function NoteValues: TFieldValues;
    function NotesHere(X, Y: integer): TStringArray;
    function ActiveTool: TCanvasToolHandler;
    procedure UpdateTipSnap(X, Y: integer);
    procedure UpdateGripSnap(X, Y: integer);
    procedure FinishGripDrag;
    procedure FinishTipDrag;
    procedure BeginTransformDrag(X, Y: integer; Shift: TShiftState);
    procedure AimTransformDrag(X, Y: integer; Shift: TShiftState);
    procedure FinishTransformDrag(X, Y: integer; Shift: TShiftState);
    function ClickKey(X, Y: integer; Shift: TShiftState): string;
    procedure ShowPickMenu(X, Y: integer);
    procedure ShowContextMenu(X, Y: integer);
    procedure PickMenuClick(Sender: TObject);
    procedure SetDocument(ADocument: TPatternDocument);
    procedure DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
    procedure ShowMessageText(const AText: string);
    function PaintState: TPaintState;
    function ModelAt(X, Y: integer): TVec2;
    function ObjectKeyAt(X, Y: integer): string;
    function IsSelected(const Key: string): boolean;
    procedure SetSelection(const Keys: TStringArray);
    procedure StoreView;
    procedure PickHere(X, Y: integer; Shift: TShiftState);
    procedure AimAt(X, Y: integer; Shift: TShiftState);
    procedure EndPicking;
    procedure RevealCopies(const TransformKey: string; const Sources: TStringArray);
    procedure ToggleSelected(const Key: string);
    procedure SelectBox(X, Y: integer; Adding: boolean);
    procedure ZoomClick(X, Y: integer; ZoomingOut: boolean);
    procedure DropMissingSelection;
    procedure StartDrag;
    procedure StartHandleDrag;
    procedure StartSelectionDrag;
    // A drag from what is pressed moves the whole selection
    function PressDragsSelection: boolean;
    procedure DragTo(X, Y: integer);
    function UpdateHoverHandle(X, Y: integer): boolean;
    procedure CancelDrag;
    procedure HoldTimerFired(Sender: TObject);
    procedure Nudge(DX, DY: double);
    procedure SetTool(Value: TCanvasTool);
    procedure CMWantSpecialKey(var Message: TCMWantSpecialKey); message CM_WANTSPECIALKEY;
    procedure SetLabelMode(Value: TLabelMode);
    procedure SetShowPieceFills(Value: boolean);
    procedure SetFitMapKind(Value: TFitMapKind);
    procedure SetShowProblems(Value: boolean);
    procedure SetShowDependents(Value: boolean);
    procedure SetShowAllSizes(Value: boolean);
    function CurrentAllSizes: TAllSizes;
    procedure UpdateAllSizes;
    procedure AllSizesTimerFired(Sender: TObject);
    function DrawnBounds(out Bounds: TRect2): boolean;
    function Problems: TPatternProblemArray;
    // What is wrong with the object, in the overlay's words; empty when nothing is
    function ProblemText(const Key: string): string;
    procedure SetOutsideHoverKey(const Value: string);
    procedure SetLabelsHeld(Value: boolean);
    function ShownLabelMode: TLabelMode;
    procedure SetHorzBar(Value: TScrollBar);
    procedure SetVertBar(Value: TScrollBar);
    procedure BarScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: integer);
    procedure ShowOnBar(Bar: TScrollBar; const Axis: TScrollAxis);
    procedure UpdateScrollBars;
  protected
    procedure Paint; override;
    procedure DoSetBounds(ALeft, ATop, AWidth, AHeight: integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: integer; MousePos: TPoint): boolean; override;
    procedure KeyDown(var Key: word; Shift: TShiftState); override;
    procedure KeyUp(var Key: word; Shift: TShiftState); override;
    procedure MouseLeave; override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    // Selects what an edit says to and shows its message
    procedure ApplyEdit(const Edit: TSelectionEdit);
    destructor Destroy; override;
    procedure ZoomIn;
    procedure ZoomOut;
    // Shows the whole pattern
    procedure ZoomToFit;
    // 1 mm on screen is 1 mm
    procedure ZoomTrueSize;
    procedure SelectNone;
    // The pattern as it was last seen, or fitted
    procedure RestoreView;
    // The objects the canvas is naming now, for an export that matches it
    function ShownLabelKeys: TStringArray;
    // Selects these objects, as a click on the canvas would
    procedure SelectObjects(const Keys: TStringArray);
    // Brings the selection into view at the current zoom
    procedure RevealSelection;
    // Brings a place, in mm, into view at the current zoom, for a guided tour
    procedure RevealPlace(const At: TVec2);
    // The whole drawing in view, and At too when HasPlace: zooms out if they
    // do not fit, never in. As a tour's step begins, so the drawing never
    // runs off the canvas
    procedure ShowDrawing(HasPlace: boolean; const At: TVec2);
    // A place in mm on the canvas, in its client pixels
    function PlaceToClient(const At: TVec2): TPoint;
    // A guided tour's Show me pointer, drawn at a place in mm until hidden
    procedure ShowTourPointer(const At: TVec2);
    procedure HideTourPointer;
    procedure ZoomToSelection;
    // Copies the selection with a transform, placed by clicks on the canvas
    // with a ghost of the copies following the pointer
    procedure StartTransform(Kind: TTransformKind);
    // An arc about the selected point
    procedure AddArcHere;
    // A stamp of Drawing on the one point, edge or piece selected, or free in
    // the middle of the view, then selected
    procedure AddStamp(const Drawing: TStampDrawing; const AText: string);
    // A construction edge parallel to the selected edge, or to the run the
    // selected edges make
    procedure OffsetSelection(Side: TOffsetSide);
    // An edge inside or outside the selected piece, along its selected edges
    procedure OffsetSelectionInPiece(Inside: boolean);
    // Changes the selected edges to lines or curves in place, as one undo step
    procedure ConvertSelection(ToCurve: boolean);
    procedure InsertNodeSelection;
    procedure RemoveNodeSelection;
    procedure CornerNodeSelection(Corner: boolean);
    procedure ReplaceOutlineSelection(OtherWay: boolean);
    // Merges the selected points into one, as one undo step, and selects it
    // The first selected point to Conversion, from the other selected objects
    procedure ConvertPointSelection(Conversion: TPointConversion);
    procedure MergeSelection;
    procedure AddRepeatAtSelection;
    // Breaks the selected point into one for each edge meeting there, as one
    // undo step, and selects them
    procedure BreakSelection;
    // Hides, isolates or stacks the selected pieces
    procedure RunPieceView(Command: TPieceViewCommand);
    // Rounds the corner between the two selected edges
    procedure RoundSelectedCorner;
    // Selects the sources of the selected transform copies, or of a selected
    // transform, and brings them into view
    procedure GoToSource;
    // Locks or unlocks the selected objects
    procedure LockSelection(Lock: boolean);
    // While a field's formula suggestions are open, dragging or nudging the
    // point changes only that field; empty strings unlock
    procedure SetFieldLock(const Key, FieldName: string);
    // A dashed ghost of the point where a suggestion would put it, with
    // what it would make of its object at other sizes; a NaN position has
    // no point to show
    procedure ShowGhost(const Position: TVec2; const Sizes: TGradeGhostArray);
    procedure HideGhost;
    // Objects labelled besides the contextual ones, such as those the formula
    // suggestions in view read; none for the None mode, as ever
    procedure SetExtraLabelKeys(const Keys: TStringArray);
    // mkPoint makes the selected points and repeats holes, which join the
    // pieces they lie in; the others add a marking to the selected piece
    // from the edge (or, for mkLine, the marked point) selected with it
    procedure MarkSelection(Kind: TMarkingKind);
    // Removes the selected piece's markings on the point or edge selected with it
    procedure UnmarkSelection;
    // Deletes the selected objects, the dependents first, asking what to do
    // when any is in use
    procedure DeleteSelection;
    // The selected objects as a fragment for the clipboard; empty, with the
    // reason shown, when none can be copied
    function CopySelection: TFragmentCopy;
    // Copies the selected objects and deletes them, as one undo step. Empty,
    // with the reason shown, when any cannot be copied or deleted, and then
    // nothing is deleted.
    function CutSelection: TFragmentCopy;
    // Adds copied objects as one undo step and selects them; says why not otherwise
    procedure PasteFragmentText(const FragmentText: string);
    // Splits the selected edge at the selected point; says why not otherwise
    procedure SplitSelection;
    property Document: TPatternDocument read FDocument write SetDocument;
    // Keys of the selected objects
    property Selection: TStringArray read FSelection;
    property OnCursorMove: TCursorMoveEvent read FOnCursorMove write FOnCursorMove;
    property OnCursorLeave: TNotifyEvent read FOnCursorLeave write FOnCursorLeave;
    // After a paint that zoomed or panned, for the rulers
    property OnViewChange: TNotifyEvent read FOnViewChange write FOnViewChange;
    property View: TViewTransform read FView;
    // A hint or the reason something could not be done
    property OnMessage: TCanvasMessageEvent read FOnMessage write FOnMessage;
    property OnSelectionChange: TNotifyEvent read FOnSelectionChange write FOnSelectionChange;
    // A right-click with the Select tool; without it, the right-click lists
    // what is under the pointer to pick one
    property OnContextMenu: TCanvasContextEvent read FOnContextMenu write FOnContextMenu;
    // After the Text tool places a note, which is then selected, so its text
    // can be typed
    property OnNoteAdded: TNotifyEvent read FOnNoteAdded write FOnNoteAdded;
    property Tool: TCanvasTool read FTool write SetTool;
    property OnToolChange: TNotifyEvent read FOnToolChange write FOnToolChange;
    property LabelMode: TLabelMode read FLabelMode write SetLabelMode;
    // The role of the lines, curves, circles, arcs and rectangles drawn next
    property DrawRole: TEdgeRole read FDrawRole write FDrawRole;
    property ShowPieceFills: boolean read FShowPieceFills write SetShowPieceFills;
    // The fit map laid over the pieces it has, in place of their fills
    property FitMapKind: TFitMapKind read FFitMapKind write SetFitMapKind;
    // Laid over the pieces, by their keys, with a legend titled Title
    procedure SetFitMap(const Map: TFitMap; const Title: string);
    // Marks the objects with problems, and pointing at one says what is wrong
    property ShowProblems: boolean read FShowProblems write SetShowProblems;
    // Dependency arrows also go to what reads the hovered and selected objects
    property ShowDependents: boolean read FShowDependents write SetShowDependents;
    // Draws the pattern at every size of its size table, behind the size shown
    property ShowAllSizes: boolean read FShowAllSizes write SetShowAllSizes;
    // The pieces that fail at another size; none unless every size is shown
    function OtherSizeProblems: TPatternProblemArray;
    // After the other sizes are worked out again, often a moment after a change
    property OnAllSizesChange: TNotifyEvent read FOnAllSizesChange write FOnAllSizesChange;
    // Draws the note with NoteKey showing Typed, its text in display form as
    // it is being typed, until called with an empty key
    procedure PreviewNoteText(const NoteKey, Typed: string);
    // After a double-click on a note, which selected it, so its text can be typed
    property OnNoteEdit: TNotifyEvent read FOnNoteEdit write FOnNoteEdit;
    // An object pointed at somewhere else, such as a piece in the Garment
    // tab, shown as if hovered here while the pointer is not on the canvas
    property OutsideHoverKey: string read FOutsideHoverKey write SetOutsideHoverKey;
    // The grid's spacing in AUnit, from the preferences
    procedure SetGrid(Step: double; AUnit: TMeasureUnit);
    procedure SetRoleStyles(const Styles: TRoleDisplayStyles);
    // Scroll bars to keep in step with the view
    property HorzBar: TScrollBar read FHorzBar write SetHorzBar;
    property VertBar: TScrollBar read FVertBar write SetVertBar;
  end;

resourcestring
  rsCanvasNothingSelected = 'Select the points and edges to copy first';
  rsCanvasHover = '%s: %s';
  rsCanvasPickItem = '%s (%s)';

implementation

uses
  Math, Forms, StrUtils, LCLIntf, Sloper.UI.Commands, Sloper.Core.Bounds, Sloper.Core.EvalTypes, Sloper.Core.Evaluator,
  Sloper.Core.DeleteInUse, Sloper.Editor.ObjectList, Sloper.Editor.ToolEdits, Sloper.UI.DeleteDialog;

const
  // How long after the last change the other sizes are worked out, in ms
  ALL_SIZES_PAUSE = 200;
  // Between an object's problems in the status bar
  PROBLEM_GAP = '; ';
  // Screen pixels
  POINT_HIT_RADIUS = 7;
  EDGE_HIT_RADIUS = 5;
  DRAG_THRESHOLD = 3;
  FIT_MARGIN = 40;
  // Around the whole drawing as a tour step begins: room for the labels
  // beside its outer lines too
  DRAWING_MARGIN = 80;
  // Show me's pointer in a guided tour: its radius in pixels at 96 dpi, and #2574D6
  TOUR_POINTER_RADIUS = 9;
  TOUR_POINTER_COLOR = $D67425;
  WHEEL_PAN_PIXELS = 60;
  // Arrow-key nudges in mm
  NUDGE_STEP = 1;
  NUDGE_STEP_LARGE = 10;
  // A click this many pixels around a note's text picks it
  NOTE_HIT_PIXELS = 2;

type
  // How the tools reach the canvas
  TCanvasHost = class(TCanvasToolHost)
  private
    FCanvas: TPatternCanvas;
  public
    constructor Create(ACanvas: TPatternCanvas);
    function Document: TPatternDocument; override;
    function View: TViewTransform; override;
    function DrawRole: TEdgeRole; override;
    procedure Select(const Keys: TStringArray); override;
    procedure ShowMessage(const AText: string); override;
    procedure Refresh; override;
    procedure NoteAdded; override;
    procedure StartHold(Milliseconds: integer); override;
    procedure StopHold; override;
  end;

constructor TCanvasHost.Create(ACanvas: TPatternCanvas);
begin
  inherited Create;
  FCanvas := ACanvas;
end;

function TCanvasHost.Document: TPatternDocument;
begin
  Result := FCanvas.FDocument;
end;

function TCanvasHost.View: TViewTransform;
begin
  Result := FCanvas.FView;
end;

function TCanvasHost.DrawRole: TEdgeRole;
begin
  Result := FCanvas.FDrawRole;
end;

procedure TCanvasHost.Select(const Keys: TStringArray);
begin
  FCanvas.SetSelection(Keys);
end;

procedure TCanvasHost.ShowMessage(const AText: string);
begin
  FCanvas.ShowMessageText(AText);
end;

procedure TCanvasHost.Refresh;
begin
  FCanvas.Invalidate;
end;

procedure TCanvasHost.NoteAdded;
begin
  if Assigned(FCanvas.FOnNoteAdded) then
    FCanvas.FOnNoteAdded(FCanvas);
end;

procedure TCanvasHost.StartHold(Milliseconds: integer);
begin
  FCanvas.FHoldTimer.Enabled := False;
  FCanvas.FHoldTimer.Interval := Milliseconds;
  FCanvas.FHoldTimer.Enabled := True;
end;

procedure TCanvasHost.StopHold;
begin
  FCanvas.FHoldTimer.Enabled := False;
end;

{ TPatternCanvas }

constructor TPatternCanvas.Create(AOwner: TComponent);
var
  KeyTool: TCanvasTool;
begin
  inherited Create(AOwner);
  FView := DefaultView;
  FTourPointer := Vec2(NaN, NaN);
  FShowPieceFills := True;
  FShowProblems := True;
  FProblemsStale := True;
  FDrawRole := erOutline;
  FGridUnit := muMillimetre;
  FGridStep := DEFAULT_GRID_STEPS[muMillimetre];
  FPainter := TPatternPainter.Create;
  FHoldTimer := TTimer.Create(Self);
  FHoldTimer.Enabled := False;
  FHoldTimer.OnTimer := @HoldTimerFired;
  FAllSizesTimer := TTimer.Create(Self);
  FAllSizesTimer.Enabled := False;
  FAllSizesTimer.Interval := ALL_SIZES_PAUSE;
  FAllSizesTimer.OnTimer := @AllSizesTimerFired;
  FToolHost := TCanvasHost.Create(Self);
  FTools := CreateCanvasTools(FToolHost);
  for KeyTool := Low(TCanvasTool) to High(TCanvasTool) do
    FToolKeys[KeyTool] := CommandShortCut(CanvasToolInfo(KeyTool).Command);
  TabStop := True;
  DoubleBuffered := False;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TPatternCanvas.Destroy;
begin
  SetDocument(nil);
  FreeAndNil(FSelectionDrag);
  FreeCanvasTools(FTools);
  FreeAndNil(FToolHost);
  FreeAndNil(FPainter);
  FreeAndNil(FAllSizes);
  inherited Destroy;
end;

function TPatternCanvas.ActiveTool: TCanvasToolHandler;
begin
  Result := FTools[FTool];
end;

procedure TPatternCanvas.SetDocument(ADocument: TPatternDocument);
begin
  if FDocument = ADocument then
    Exit;
  if Assigned(FDocument) then
    FDocument.RemoveListener(@DocumentChanged);
  FDocument := ADocument;
  FreeAndNil(FAllSizes);
  FAllSizesStale := True;
  FSelection := nil;
  FHoverKey := '';
  if Assigned(FDocument) then
  begin
    FGeneration := FDocument.Generation;
    FDocument.AddListener(@DocumentChanged);
  end;
  Invalidate;
end;

procedure TPatternCanvas.DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);

  function AllExist(const Keys: TStringArray): boolean;
  var
    Key: string;
  begin
    for Key in Keys do
      if not Assigned(Document.Pattern.FindNode(Key)) then
        Exit(False);
    Result := True;
  end;

begin
  if dcObjectsReplaced in Changes then
  begin
    DropMissingSelection;
    // Another pattern: IDs come back meaning other objects, so nothing
    // picked or part way through carries over
    if Document.Generation <> FGeneration then
    begin
      FGeneration := Document.Generation;
      FreeAndNil(FAllSizes);
      EndPicking;
      ActiveTool.Reset;
    end
    else
    begin
      // An undo can take what a transform was to copy
      if FPicking and not (AllExist(FPlace.Sources) and ((FPlace.PointKey = '') or AllExist([FPlace.PointKey])) and
        ((FPlace.BaseKey = '') or AllExist([FPlace.BaseKey]))) then
        EndPicking;
      ActiveTool.ObjectsReplaced;
    end;
    FTipSnapShown := False;
  end;
  FProblemsStale := True;
  if Changes * [dcPattern, dcObjectsReplaced, dcMeasurements] <> [] then
  begin
    FAllSizesStale := True;
    // From the start again, so it waits for the last of a run of changes
    FAllSizesTimer.Enabled := False;
    FAllSizesTimer.Enabled := FShowAllSizes;
  end;
  Invalidate;
end;

procedure TPatternCanvas.ShowMessageText(const AText: string);
begin
  if Assigned(FOnMessage) then
    FOnMessage(Self, AText);
end;

function TPatternCanvas.ModelAt(X, Y: integer): TVec2;
begin
  Result := FView.ToModel(Vec2(X, Y));
end;

// Points take precedence over edges, so a point on an edge can be picked, and
// edges over pieces, which fill the space around them
function TPatternCanvas.ObjectKeyAt(X, Y: integer): string;
var
  Notes: TStringArray;
  Point: TPointObject;
  Edge: TEdgeObject;
  Piece: TPieceObject;
begin
  Result := '';
  if not Assigned(FDocument) then
    Exit;
  // Notes are drawn over everything, so they are picked first
  Notes := NotesHere(X, Y);
  if Length(Notes) > 0 then
    Exit(Notes[0]);
  Point := PointAt(FDocument.Pattern, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS));
  if Assigned(Point) then
    Exit(Point.Key);
  Edge := EdgeAt(FDocument.Pattern, ModelAt(X, Y), FView.PixelsToMM(EDGE_HIT_RADIUS));
  if Assigned(Edge) then
    Exit(Edge.Key);
  Piece := PieceAt(FDocument.Pattern, ModelAt(X, Y));
  if Assigned(Piece) then
    Result := Piece.Key;
end;

// The fields notes show on the canvas
function TPatternCanvas.NoteValues: TFieldValues;
begin
  Result := PatternFieldValues(FDocument.Pattern, FDocument.FileName);
end;

function TPatternCanvas.NotesHere(X, Y: integer): TStringArray;
begin
  Result := NotesAt(FDocument.Pattern, ModelAt(X, Y), NoteValues, FView.PixelsToMM(NOTE_HIT_PIXELS));
end;

function TPatternCanvas.IsSelected(const Key: string): boolean;
var
  Selected: string;
begin
  for Selected in FSelection do
    if Selected = Key then
      Exit(True);
  Result := False;
end;

procedure TPatternCanvas.SetSelection(const Keys: TStringArray);
begin
  FSelection := Keys;
  Invalidate;
  if Assigned(FOnSelectionChange) then
    FOnSelectionChange(Self);
end;

procedure TPatternCanvas.SelectObjects(const Keys: TStringArray);
begin
  SetSelection(Keys);
end;

procedure TPatternCanvas.RestoreView;
begin
  if not Assigned(FDocument) then
    Exit;
  if FDocument.Pattern.View.HasView then
  begin
    FView.Scale := FDocument.Pattern.View.Zoom;
    FView.CentreOn(Vec2(FDocument.Pattern.View.CentreX, FDocument.Pattern.View.CentreY), ClientWidth, ClientHeight);
    Invalidate;
  end
  else
    ZoomToFit;
end;

// Kept on the pattern, which saves it with the file and keeps it through undo
procedure TPatternCanvas.StoreView;
var
  Centre: TVec2;
begin
  if not Assigned(FDocument) then
    Exit;
  Centre := FView.ToModel(Vec2(ClientWidth / 2, ClientHeight / 2));
  FDocument.Pattern.View.HasView := True;
  FDocument.Pattern.View.Zoom := FView.Scale;
  FDocument.Pattern.View.CentreX := Centre.X;
  FDocument.Pattern.View.CentreY := Centre.Y;
end;

procedure TPatternCanvas.RevealSelection;
var
  Bounds: TRect2;
begin
  if Assigned(FDocument) and ObjectsBounds(FDocument.Pattern, FSelection, Bounds) then
  begin
    FView.Reveal(Bounds, ClientWidth, ClientHeight, FIT_MARGIN);
    Invalidate;
  end;
end;

procedure TPatternCanvas.RevealPlace(const At: TVec2);
var
  Bounds: TRect2;
begin
  Bounds.MinX := At.X;
  Bounds.MaxX := At.X;
  Bounds.MinY := At.Y;
  Bounds.MaxY := At.Y;
  FView.Reveal(Bounds, ClientWidth, ClientHeight, FIT_MARGIN);
  Invalidate;
end;

procedure TPatternCanvas.ShowDrawing(HasPlace: boolean; const At: TVec2);
var
  Bounds: TRect2;
  Found: boolean;
begin
  if not Assigned(FDocument) then
    Exit;
  Found := PatternBounds(FDocument.Pattern, Bounds, not FDocument.Pattern.View.HideAnnotations);
  if HasPlace then
    if Found then
    begin
      Bounds.MinX := Min(Bounds.MinX, At.X);
      Bounds.MaxX := Max(Bounds.MaxX, At.X);
      Bounds.MinY := Min(Bounds.MinY, At.Y);
      Bounds.MaxY := Max(Bounds.MaxY, At.Y);
    end
    else
    begin
      Bounds.MinX := At.X;
      Bounds.MaxX := At.X;
      Bounds.MinY := At.Y;
      Bounds.MaxY := At.Y;
      Found := True;
    end;
  if not Found then
    Exit;
  FView.Show(Bounds, ClientWidth, ClientHeight, DRAWING_MARGIN);
  Invalidate;
end;

function TPatternCanvas.PlaceToClient(const At: TVec2): TPoint;
var
  Shown: TVec2;
begin
  Shown := FView.ToScreen(At);
  Result := Point(Round(Shown.X), Round(Shown.Y));
end;

procedure TPatternCanvas.ShowTourPointer(const At: TVec2);
begin
  FTourPointer := At;
  Invalidate;
end;

procedure TPatternCanvas.HideTourPointer;
begin
  if not IsNan(FTourPointer.X) then
  begin
    FTourPointer := Vec2(NaN, NaN);
    Invalidate;
  end;
end;

procedure TPatternCanvas.ZoomToSelection;
var
  Bounds: TRect2;
begin
  if Assigned(FDocument) and ObjectsBounds(FDocument.Pattern, FSelection, Bounds) then
  begin
    FView.Fit(Bounds, ClientWidth, ClientHeight, FIT_MARGIN);
    Invalidate;
  end;
end;

// Everything wholly inside the box from the press to (X, Y); Adding keeps
// what was selected, as Shift does for a click
procedure TPatternCanvas.SelectBox(X, Y: integer; Adding: boolean);
var
  Corner1, Corner2: TVec2;
  Box: TRect2;
  Keys: TStringArray;
  Key: string;
begin
  Corner1 := ModelAt(FPressPos.X, FPressPos.Y);
  Corner2 := ModelAt(X, Y);
  Box.MinX := Min(Corner1.X, Corner2.X);
  Box.MaxX := Max(Corner1.X, Corner2.X);
  Box.MinY := Min(Corner1.Y, Corner2.Y);
  Box.MaxY := Max(Corner1.Y, Corner2.Y);
  Keys := nil;
  if Adding then
    Keys := Copy(FSelection, 0, Length(FSelection));
  for Key in ObjectsInBox(FDocument.Pattern, Box) do
    if not Adding or not IsSelected(Key) then
      Insert(Key, Keys, Length(Keys));
  SetSelection(Keys);
end;

procedure TPatternCanvas.ToggleSelected(const Key: string);
var
  Kept: TStringArray;
  Selected: string;
begin
  if not IsSelected(Key) then
  begin
    Kept := Copy(FSelection, 0, Length(FSelection));
    Insert(Key, Kept, Length(Kept));
  end
  else
  begin
    Kept := nil;
    for Selected in FSelection do
      if Selected <> Key then
        Insert(Selected, Kept, Length(Kept));
  end;
  SetSelection(Kept);
end;

procedure TPatternCanvas.SelectNone;
begin
  if Length(FSelection) > 0 then
    SetSelection(nil);
end;

// After undo or redo some selected objects may be gone
procedure TPatternCanvas.DropMissingSelection;
var
  Kept: TStringArray;
  Selected: string;
begin
  Kept := nil;
  for Selected in FSelection do
    if Assigned(FDocument.Pattern.FindNode(Selected)) then
      Insert(Selected, Kept, Length(Kept));
  if Length(Kept) <> Length(FSelection) then
    SetSelection(Kept);
  if (FHoverKey <> '') and not Assigned(FDocument.Pattern.FindNode(FHoverKey)) then
    FHoverKey := '';
end;

procedure TPatternCanvas.ZoomIn;
begin
  FView.ZoomAt(ZOOM_STEP, Vec2(ClientWidth / 2, ClientHeight / 2));
  Invalidate;
end;

procedure TPatternCanvas.ZoomOut;
begin
  FView.ZoomAt(1 / ZOOM_STEP, Vec2(ClientWidth / 2, ClientHeight / 2));
  Invalidate;
end;

// A step about the point clicked, as the wheel zooms
procedure TPatternCanvas.ZoomClick(X, Y: integer; ZoomingOut: boolean);
begin
  if ZoomingOut then
    FView.ZoomAt(1 / ZOOM_STEP, Vec2(X, Y))
  else
    FView.ZoomAt(ZOOM_STEP, Vec2(X, Y));
  Invalidate;
end;

// Everything drawn, the other sizes too
function TPatternCanvas.DrawnBounds(out Bounds: TRect2): boolean;
var
  Sizes: TAllSizes;
begin
  Bounds := Default(TRect2);
  Result := Assigned(FDocument) and PatternBounds(FDocument.Pattern, Bounds, not FDocument.Pattern.View.HideAnnotations);
  if not Result then
    Exit;
  Sizes := CurrentAllSizes;
  if Assigned(Sizes) then
    Sizes.IncludeIn(Bounds);
end;

procedure TPatternCanvas.ZoomToFit;
var
  Bounds: TRect2;
begin
  UpdateAllSizes;
  if DrawnBounds(Bounds) then
    FView.Fit(Bounds, ClientWidth, ClientHeight, FIT_MARGIN)
  else
    FView := DefaultView;
  Invalidate;
end;

procedure TPatternCanvas.ZoomTrueSize;
begin
  FView.ZoomAt(TrueScale(Font.PixelsPerInch) / FView.Scale, Vec2(ClientWidth / 2, ClientHeight / 2));
  Invalidate;
end;

{ Dragging }

procedure TPatternCanvas.StartDrag;
var
  Node: TEvalNode;
  Point: TPointObject;
  Reason: string;
begin
  Node := FDocument.Pattern.FindNode(FPressKey);
  if Node is TNoteObject then
  begin
    if not CanDragNote(FDocument.Pattern, TNoteObject(Node), Reason, FKeepFormulas) then
    begin
      ShowMessageText(Reason);
      FInput.Mode := cmRefused;
      Exit;
    end;
    FDragOffset := TNoteObject(Node).Position - ModelAt(FPressPos.X, FPressPos.Y);
    FDocument.BeginChange(rsToolMoveNote);
    FInput.Mode := cmDragging;
    Exit;
  end;
  Point := TPointObject(Node);
  if (DragLocked and not CanDragField(FDocument.Pattern, Point, FLockField, Reason)) or
    (not DragLocked and not CanDrag(FDocument.Pattern, Point, Reason, FKeepFormulas)) then
  begin
    ShowMessageText(Reason);
    FInput.Mode := cmRefused;
    Exit;
  end;
  FDragOffset := Point.Position - ModelAt(FPressPos.X, FPressPos.Y);
  FDocument.BeginChange(rsToolMovePoint);
  FInput.Mode := cmDragging;
end;

// A locked field's point moves by that field alone
function TPatternCanvas.PressDragsSelection: boolean;
begin
  Result := not DragLocked and DragsSelection(FDocument.Pattern, FSelection, FPressKey);
end;

procedure TPatternCanvas.StartSelectionDrag;
var
  Reason: string;
begin
  FDocument.BeginChange(rsSelectionMove);
  FreeAndNil(FSelectionDrag);
  FSelectionDrag := TSelectionDrag.Create(FDocument.Pattern);
  if FSelectionDrag.Start(FSelection, FPressKey, FKeepFormulas, Reason) then
  begin
    FInput.Mode := cmDragging;
    Exit;
  end;
  FreeAndNil(FSelectionDrag);
  FDocument.CancelChange;
  ShowMessageText(Reason);
  FInput.Mode := cmRefused;
end;

procedure TPatternCanvas.StartHandleDrag;
var
  Reason: string;
begin
  if not CanDragHandle(FDocument.Pattern, TEdgeObject(FDocument.Pattern.FindNode(FHandle.EdgeKey)), FHandle, Reason, FKeepFormulas) then
  begin
    ShowMessageText(Reason);
    FInput.Mode := cmRefused;
    Exit;
  end;
  FDragOffset := FHandle.Position - ModelAt(FPressPos.X, FPressPos.Y);
  FDocument.BeginChange(rsToolMoveHandle);
  FDraggingHandle := True;
  FInput.Mode := cmDragging;
end;

procedure TPatternCanvas.DragTo(X, Y: integer);
var
  Node: TEvalNode;
  Point: TPointObject;
  Reason: string;
  Done: boolean;
begin
  if Assigned(FSelectionDrag) then
  begin
    if FSelectionDrag.MoveTo(ModelAt(X, Y) - ModelAt(FPressPos.X, FPressPos.Y), Reason) then
      FDocument.LiveUpdate
    else
      ShowMessageText(Reason);
    Invalidate;
    Exit;
  end;
  if FDraggingHandle then
  begin
    if DragHandle(FDocument.Pattern, TEdgeObject(FDocument.Pattern.FindNode(FHandle.EdgeKey)), FHandle, ModelAt(X, Y) + FDragOffset, Reason, FKeepFormulas) then
      FDocument.LiveUpdate
    else
      ShowMessageText(Reason);
    Exit;
  end;
  Node := FDocument.Pattern.FindNode(FPressKey);
  if Node is TNoteObject then
  begin
    if DragNote(FDocument.Pattern, TNoteObject(Node), ModelAt(X, Y) + FDragOffset, Reason, FKeepFormulas) then
      FDocument.LiveUpdate
    else
      ShowMessageText(Reason);
    Exit;
  end;
  Point := TPointObject(Node);
  if DragLocked then
    Done := DragPointField(FDocument.Pattern, Point, FLockField, ModelAt(X, Y) + FDragOffset, Reason)
  else
    Done := DragPoint(FDocument.Pattern, Point, ModelAt(X, Y) + FDragOffset, Reason, FKeepFormulas);
  if Done then
  begin
    FDocument.LiveUpdate;
    // The guide follows the point
    if DragLocked or (not FKeepFormulas and (PartialDragField(Point) <> '')) then
      Invalidate;
  end
  else
    ShowMessageText(Reason);
end;

// A blue disc ringed in white, as the web's tour pointer
procedure TPatternCanvas.DrawTourPointer;
var
  At: TPoint;
  Radius: integer;
begin
  At := PlaceToClient(FTourPointer);
  Radius := Scale96ToForm(TOUR_POINTER_RADIUS);
  Canvas.Pen.Color := clWhite;
  Canvas.Pen.Width := Scale96ToForm(2);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TOUR_POINTER_COLOR;
  Canvas.Ellipse(At.X - Radius, At.Y - Radius, At.X + Radius + 1, At.Y + Radius + 1);
end;

// The path the dragged point keeps to: the locked field's, or the plain
// field's of a point whose other field is a formula
procedure TPatternCanvas.DrawDragGuide;
var
  Node: TEvalNode;
begin
  if FDraggingHandle then
    Exit;
  if Assigned(FSelectionDrag) then
  begin
    FPainter.DrawFieldGuide(FSelectionDrag.Guide);
    Exit;
  end;
  if DragLocked then
  begin
    Node := FDocument.Pattern.FindNode(FLockKey);
    if Node is TPointObject then
      FPainter.DrawFieldGuide(FieldGuide(FDocument.Pattern, TPointObject(Node), FLockField));
    Exit;
  end;
  Node := FDocument.Pattern.FindNode(FPressKey);
  if not FKeepFormulas and (Node is TPointObject) and (PartialDragField(TPointObject(Node)) <> '') then
    FPainter.DrawFieldGuide(FieldGuide(FDocument.Pattern, TPointObject(Node), PartialDragField(TPointObject(Node))));
end;

// The point being pressed or dragged is the one whose field is locked
function TPatternCanvas.DragLocked: boolean;
begin
  Result := (FLockKey <> '') and (FPressKey = FLockKey);
end;

procedure TPatternCanvas.SetFieldLock(const Key, FieldName: string);
begin
  FLockKey := Key;
  FLockField := FieldName;
  if Key = '' then
    FGhostShown := False;
  Invalidate;
end;

procedure TPatternCanvas.ShowGhost(const Position: TVec2; const Sizes: TGradeGhostArray);
begin
  FGhostShown := True;
  FGhost := Position;
  FGradeGhosts := Sizes;
  Invalidate;
end;

procedure TPatternCanvas.HideGhost;
begin
  if not FGhostShown then
    Exit;
  FGhostShown := False;
  Invalidate;
end;

procedure TPatternCanvas.CancelDrag;
begin
  // A tip or an end being dragged has changed nothing yet
  if FTipDragging then
  begin
    FTipDragging := False;
    FTipSnapShown := False;
    Invalidate;
  end
  else if FGripDragging then
  begin
    FGripDragging := False;
    ShowMessageText('');
    Invalidate;
  end
  else if FTransformDragging then
  begin
    FTransformDragging := False;
    FAim := Default(TTransformAim);
    ShowMessageText('');
    Invalidate;
  end
  else if FInput.Mode = cmDragging then
    FDocument.CancelChange
  else if FInput.Mode = cmToolDrag then
    ActiveTool.Cancel;
  FInput.Mode := cmIdle;
  FDraggingHandle := False;
  FreeAndNil(FSelectionDrag);
end;

// Only while the tool's drag still holds the button
procedure TPatternCanvas.HoldTimerFired(Sender: TObject);
begin
  FHoldTimer.Enabled := False;
  if (FInput.Mode = cmToolDrag) and Assigned(FDocument) then
    ActiveTool.HoldElapsed;
end;

// True when the cursor moved on or off a handle, or to another one
function TPatternCanvas.UpdateHoverHandle(X, Y: integer): boolean;
var
  Found: TCurveHandle;
  FieldName, EdgeKey: string;
begin
  FieldName := '';
  EdgeKey := '';
  if HandleAt(FDocument.Pattern, FSelection, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS), Found) then
  begin
    FieldName := Found.LengthField;
    EdgeKey := Found.EdgeKey;
  end;
  Result := (FieldName <> FHoverHandleField) or (EdgeKey <> FHoverHandleEdge);
  FHoverHandleField := FieldName;
  FHoverHandleEdge := EdgeKey;
end;

procedure TPatternCanvas.ApplyEdit(const Edit: TSelectionEdit);
begin
  if Edit.Reselect then
    SetSelection(Edit.Selection);
  if Edit.Message <> '' then
    ShowMessageText(Edit.Message);
  Invalidate;
end;

procedure TPatternCanvas.Nudge(DX, DY: double);
begin
  if not Assigned(FDocument) then
    Exit;
  if (FLockKey <> '') and (Length(FSelection) = 1) and (FSelection[0] = FLockKey) then
    ApplyEdit(NudgeField(FDocument, FLockKey, FLockField, Vec2(DX, DY)))
  else
    ApplyEdit(NudgeSelection(FDocument, FSelection, Vec2(DX, DY)));
end;

procedure TPatternCanvas.DeleteSelection;
var
  InUse: TInUseChoice;
begin
  if Assigned(FDocument) and AskDelete(GetParentForm(Self), FDocument.Pattern, FSelection, InUse) then
    ApplyEdit(Sloper.Editor.SelectionEdits.DeleteSelection(FDocument, FSelection, rsSelectionDelete, InUse));
end;

function TPatternCanvas.CopySelection: TFragmentCopy;
begin
  Result := Default(TFragmentCopy);
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.CopySelection(FDocument, FSelection, Result));
end;

function TPatternCanvas.CutSelection: TFragmentCopy;
begin
  Result := Default(TFragmentCopy);
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.CutSelection(FDocument, FSelection, Result));
end;

procedure TPatternCanvas.PasteFragmentText(const FragmentText: string);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.PasteFragmentText(FDocument, FragmentText));
end;

procedure TPatternCanvas.SplitSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.SplitSelection(FDocument, FSelection));
end;

{ Transforms }

procedure TPatternCanvas.EndPicking;
begin
  if FPicking then
    Invalidate;
  FPicking := False;
  FPlace := Default(TTransformPlace);
  FAim := Default(TTransformAim);
  if FTool = ctSelect then
    Cursor := crDefault;
end;

procedure TPatternCanvas.AddArcHere;
begin
  if Assigned(FDocument) then
    ApplyEdit(AddArcAtSelection(FDocument, FSelection, FDrawRole));
end;

procedure TPatternCanvas.AddStamp(const Drawing: TStampDrawing; const AText: string);
begin
  if Assigned(FDocument) then
    ApplyEdit(AddStampStep(FDocument, Drawing, AText, FSelection, FView.ToModel(Vec2(ClientWidth / 2, ClientHeight / 2))));
end;

procedure TPatternCanvas.OffsetSelection(Side: TOffsetSide);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.OffsetSelection(FDocument, FSelection, Side));
end;

procedure TPatternCanvas.OffsetSelectionInPiece(Inside: boolean);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.OffsetSelectionInPiece(FDocument, FSelection, Inside));
end;

procedure TPatternCanvas.ConvertSelection(ToCurve: boolean);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.ConvertSelection(FDocument, FSelection, ToCurve));
end;

procedure TPatternCanvas.InsertNodeSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.InsertNodeSelection(FDocument, FSelection));
end;

procedure TPatternCanvas.CornerNodeSelection(Corner: boolean);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.CornerNodeSelection(FDocument, FSelection, Corner));
end;

procedure TPatternCanvas.ReplaceOutlineSelection(OtherWay: boolean);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.ReplaceOutlineSelection(FDocument, FSelection, OtherWay));
end;

procedure TPatternCanvas.RemoveNodeSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.RemoveNodeSelection(FDocument, FSelection));
end;

procedure TPatternCanvas.ConvertPointSelection(Conversion: TPointConversion);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.ConvertPointSelection(FDocument, FSelection, Conversion));
end;

procedure TPatternCanvas.MergeSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.MergeSelection(FDocument, FSelection));
end;

procedure TPatternCanvas.AddRepeatAtSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.AddRepeatAtSelection(FDocument, FSelection));
end;

procedure TPatternCanvas.BreakSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.BreakSelection(FDocument, FSelection));
end;

procedure TPatternCanvas.LockSelection(Lock: boolean);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.LockSelection(FDocument, FSelection, Lock));
end;

procedure TPatternCanvas.GoToSource;
var
  Edit: TSelectionEdit;
begin
  if not Assigned(FDocument) then
    Exit;
  Edit := Sloper.Editor.SelectionEdits.GoToSource(FDocument, FSelection);
  ApplyEdit(Edit);
  if Edit.Done then
    RevealSelection;
end;

procedure TPatternCanvas.RunPieceView(Command: TPieceViewCommand);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.PieceView.RunPieceView(FDocument, FSelection, Command));
end;

procedure TPatternCanvas.RoundSelectedCorner;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.RoundSelectedCorner(FDocument, FSelection));
end;

procedure TPatternCanvas.MarkSelection(Kind: TMarkingKind);
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.MarkSelection(FDocument, FSelection, Kind));
end;

procedure TPatternCanvas.UnmarkSelection;
begin
  if Assigned(FDocument) then
    ApplyEdit(Sloper.Editor.SelectionEdits.UnmarkSelection(FDocument, FSelection));
end;

procedure TPatternCanvas.StartTransform(Kind: TTransformKind);
begin
  if not Assigned(FDocument) then
    Exit;
  if Length(FSelection) = 0 then
  begin
    ShowMessageText(rsCanvasNothingSelected);
    Exit;
  end;
  EndPicking;
  FPicking := True;
  FPlace := StartTransformPlace(Kind, FSelection);
  Cursor := crCross;
  ShowMessageText(TransformStartMessage(Kind));
end;

// Brings the sources and their new copies into view, zooming out if they do
// not fit
procedure TPatternCanvas.RevealCopies(const TransformKey: string; const Sources: TStringArray);
var
  Keys: TStringArray;
  Index: integer;
  Bounds: TRect2;
  Pattern: TPattern;
begin
  Pattern := FDocument.Pattern;
  Keys := Copy(Sources);
  for Index := 0 to Pattern.ObjectCount - 1 do
    if CopyTransformKey(Pattern.Objects[Index]) = TransformKey then
      Insert(Pattern.Objects[Index].Key, Keys, Length(Keys));
  if not ObjectsBounds(Pattern, Keys, Bounds) then
    Exit;
  FView.Show(Bounds, ClientWidth, ClientHeight, FIT_MARGIN);
  Invalidate;
end;

// Ctrl turns snapping off, Shift turns in steps of 15 degrees
procedure TPatternCanvas.PickHere(X, Y: integer; Shift: TShiftState);
var
  Edit: TSelectionEdit;
  Message: string;
  Sources: TStringArray;
begin
  Sources := FPlace.Sources;
  case TransformClick(FDocument, FPlace, ModelAt(X, Y), FView.PixelsToMM(SNAP_RADIUS), ssModifier in Shift, ssShift in Shift,
      Edit, Message) of
    tcMade:
    begin
      EndPicking;
      // The aim's message goes; the edit's own, if any, takes its place
      ShowMessageText('');
      ApplyEdit(Edit);
      if Edit.Done and (Length(Edit.Selection) = 1) then
        RevealCopies(Edit.Selection[0], Sources);
    end;
    tcPicked:
    begin
      ShowMessageText(Message);
      AimAt(X, Y, Shift);
    end;
    else
      ShowMessageText(Message);
  end;
end;

procedure TPatternCanvas.AimAt(X, Y: integer; Shift: TShiftState);
begin
  FAim := TransformAim(FDocument.Pattern, FPlace, ModelAt(X, Y), FView.PixelsToMM(SNAP_RADIUS), ssModifier in Shift,
    ssShift in Shift);
  ShowMessageText(FAim.Message);
  Invalidate;
end;

{ Drawing tools }

procedure TPatternCanvas.SetTool(Value: TCanvasTool);
begin
  EndPicking;
  ActiveTool.Reset;
  FTipSnapShown := False;
  if FInput.Mode in [cmDragging, cmToolDrag] then
    CancelDrag;
  FTool := Value;
  ActiveTool.Reset;
  if FTool <> ctSelect then
    FHoverKey := '';
  if FTool = ctSelect then
    Cursor := crDefault
  else
    Cursor := crCross;
  ShowMessageText(ActiveTool.Hint);
  Invalidate;
  if Assigned(FOnToolChange) then
    FOnToolChange(Self);
end;

// Where a dragged callout tip would hang from
procedure TPatternCanvas.UpdateTipSnap(X, Y: integer);
begin
  FTipSnap := FindSnap(FDocument.Pattern, ModelAt(X, Y), FView.PixelsToMM(SNAP_RADIUS));
  FTipClick := ModelAt(X, Y);
  FTipSnapShown := True;
  ShowMessageText(CalloutSnapDescription(FDocument.Pattern, FTipSnap, FTipClick));
  Invalidate;
end;

// Where a dragged end would go
procedure TPatternCanvas.UpdateGripSnap(X, Y: integer);
begin
  FGripSnap := ReconnectSnap(FDocument.Pattern, FGrip.EdgeKey, FGrip.AtStart, ModelAt(X, Y), FView.PixelsToMM(SNAP_RADIUS));
  ShowMessageText(ReconnectDescription(FDocument.Pattern, FGrip.EdgeKey, FGrip.AtStart, FGripSnap));
  Invalidate;
end;

procedure TPatternCanvas.FinishGripDrag;
begin
  FGripDragging := False;
  ApplyEdit(ReconnectStep(FDocument, FGrip.EdgeKey, FGrip.AtStart, FGripSnap));
end;

procedure TPatternCanvas.SetLabelMode(Value: TLabelMode);
begin
  FLabelMode := Value;
  Invalidate;
end;

procedure TPatternCanvas.SetFitMapKind(Value: TFitMapKind);
begin
  FFitMapKind := Value;
  Invalidate;
end;

procedure TPatternCanvas.SetFitMap(const Map: TFitMap; const Title: string);
begin
  FFitMap := Map;
  FFitMapTitle := Title;
  Invalidate;
end;

procedure TPatternCanvas.SetShowPieceFills(Value: boolean);
begin
  FShowPieceFills := Value;
  Invalidate;
end;

procedure TPatternCanvas.SetShowProblems(Value: boolean);
begin
  FShowProblems := Value;
  Invalidate;
end;

procedure TPatternCanvas.SetShowDependents(Value: boolean);
begin
  FShowDependents := Value;
  Invalidate;
end;

procedure TPatternCanvas.SetShowAllSizes(Value: boolean);
begin
  FShowAllSizes := Value;
  UpdateAllSizes;
  Invalidate;
end;

// nil when they are off, or there is only one size
function TPatternCanvas.CurrentAllSizes: TAllSizes;
begin
  Result := nil;
  if FShowAllSizes and Assigned(FDocument) and HasOtherSizes(FDocument.Pattern) then
    Result := FAllSizes;
end;

// At once, if they are out of date. During a change, such as a drag, they stay
// as they were.
procedure TPatternCanvas.UpdateAllSizes;
begin
  if not FShowAllSizes or not FAllSizesStale or not Assigned(FDocument) or FDocument.ChangeOpen or not HasOtherSizes(FDocument.Pattern) then
    Exit;
  FAllSizesTimer.Enabled := False;
  FreeAndNil(FAllSizes);
  FAllSizes := TAllSizes.Create(FDocument.Pattern);
  FAllSizesStale := False;
  Invalidate;
  if Assigned(FOnAllSizesChange) then
    FOnAllSizesChange(Self);
end;

// Goes on ticking until a change under way has ended
procedure TPatternCanvas.AllSizesTimerFired(Sender: TObject);
begin
  if Assigned(FDocument) and FDocument.ChangeOpen then
    Exit;
  FAllSizesTimer.Enabled := False;
  UpdateAllSizes;
end;

function TPatternCanvas.OtherSizeProblems: TPatternProblemArray;
var
  Sizes: TAllSizes;
begin
  Result := nil;
  Sizes := CurrentAllSizes;
  if Assigned(Sizes) then
    Result := Sizes.Problems;
end;

procedure TPatternCanvas.PreviewNoteText(const NoteKey, Typed: string);
begin
  FPreviewNoteKey := NoteKey;
  FPreviewNoteText := '';
  if (NoteKey <> '') and Assigned(FDocument) then
    FPreviewNoteText := NotePreviewText(FDocument.Pattern, Typed);
  Invalidate;
end;

function TPatternCanvas.Problems: TPatternProblemArray;
var
  BlockedCount: integer;
begin
  if not Assigned(FDocument) then
    Exit(nil);
  if FProblemsStale then
  begin
    FProblems := PatternProblemList(FDocument.Pattern, BlockedCount);
    FProblemsStale := False;
  end;
  Result := FProblems;
end;

function TPatternCanvas.ProblemText(const Key: string): string;
var
  Problem: TPatternProblem;
begin
  Result := '';
  if Key = '' then
    Exit;
  for Problem in Problems do
    if Problem.Key = Key then
    begin
      if Result <> '' then
        Result := Result + PROBLEM_GAP;
      Result := Result + Problem.Text;
    end;
end;

procedure TPatternCanvas.SetGrid(Step: double; AUnit: TMeasureUnit);
begin
  if Step <= 0 then
    Exit;
  FGridStep := Step;
  FGridUnit := AUnit;
  Invalidate;
end;

procedure TPatternCanvas.SetLabelsHeld(Value: boolean);
begin
  if Value = FLabelsHeld then
    Exit;
  FLabelsHeld := Value;
  Invalidate;
end;

function TPatternCanvas.ShownLabelMode: TLabelMode;
begin
  if FLabelsHeld then
    Result := lmAll
  else
    Result := FLabelMode;
end;

function TPatternCanvas.ShownLabelKeys: TStringArray;
begin
  Result := nil;
  if Assigned(FDocument) then
    Result := LabelKeys(FDocument.Pattern, ShownLabelMode, FSelection, FHoverKey, Concat(ActiveTool.LabelKeys, FExtraLabelKeys,
      FAim.Keys));
end;

procedure TPatternCanvas.SetExtraLabelKeys(const Keys: TStringArray);
begin
  FExtraLabelKeys := Keys;
  Invalidate;
end;

// The dropped tip hangs the callout from what it snaps to; its text stays put
procedure TPatternCanvas.FinishTipDrag;
var
  Node: TEvalNode;
  Edit: TSelectionEdit;
begin
  FTipDragging := False;
  FTipSnapShown := False;
  Node := FDocument.Pattern.FindNode(FPressKey);
  if not (Node is TNoteObject) then
    Exit;
  Edit := MoveCalloutTip(FDocument, TNoteObject(Node), FTipSnap, FTipClick);
  if not Edit.Done then
    ShowMessageText(Edit.Message);
  Invalidate;
end;

// Dragging a copy changes its transform; nothing changes until the drop.
// Ctrl turns snapping off, Shift turns in steps of 15 degrees.
procedure TPatternCanvas.BeginTransformDrag(X, Y: integer; Shift: TShiftState);
var
  Reason: string;
begin
  if not StartTransformDrag(FDocument.Pattern, FPressKey, ModelAt(FPressPos.X, FPressPos.Y), FTransformDrag, Reason) then
  begin
    ShowMessageText(Reason);
    FInput.Mode := cmRefused;
    Exit;
  end;
  FTransformDragging := True;
  FInput.Mode := cmDragging;
  AimTransformDrag(X, Y, Shift);
end;

procedure TPatternCanvas.AimTransformDrag(X, Y: integer; Shift: TShiftState);
begin
  FAim := TransformDragAim(FDocument.Pattern, FTransformDrag, ModelAt(X, Y), FView.PixelsToMM(SNAP_RADIUS), ssModifier in Shift,
    ssShift in Shift);
  ShowMessageText(FAim.Message);
  Invalidate;
end;

procedure TPatternCanvas.FinishTransformDrag(X, Y: integer; Shift: TShiftState);
var
  Edit: TSelectionEdit;
begin
  FTransformDragging := False;
  FAim := Default(TTransformAim);
  Edit := TransformDragDrop(FDocument, FTransformDrag, ModelAt(X, Y), FView.PixelsToMM(SNAP_RADIUS), ssModifier in Shift,
    ssShift in Shift);
  // The aim's message goes; the edit's own, if any, takes its place
  ShowMessageText('');
  ApplyEdit(Edit);
  if not IsSelected(FPressKey) then
    SetSelection([FPressKey]);
  Invalidate;
end;

// Tab would otherwise move the focus to the next control
procedure TPatternCanvas.CMWantSpecialKey(var Message: TCMWantSpecialKey);
begin
  if (Message.CharCode = VK_TAB) and ActiveTool.HandlesKey(VK_TAB) then
    Message.Result := 1
  else
    inherited;
end;

{ Mouse and keys }

// SetFocus does nothing while the canvas is already the form's active
// control, even when the keyboard has gone elsewhere: on Qt a menu closed with
// Escape leaves the menu bar holding it, and no shortcut then works. So ask
// the widgetset directly when the canvas does not really have it.
procedure TPatternCanvas.TakeFocus;
begin
  SetFocus;
  if HandleAllocated and not Focused then
    LCLIntf.SetFocus(Handle);
end;

function CanvasButton(Button: TMouseButton): TCanvasButton;
begin
  case Button of
    mbLeft: Result := cbLeft;
    mbMiddle: Result := cbMiddle;
    mbRight: Result := cbRight;
    else
      Result := cbOther;
  end;
end;

procedure TPatternCanvas.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  Pressed: TCanvasButton;
begin
  inherited MouseDown(Button, Shift, X, Y);
  TakeFocus;
  Pressed := CanvasButton(Button);
  // The release of the button that began the gesture never came
  if FInput.Holds(Pressed) then
  begin
    CancelDrag;
    Invalidate;
  end;
  // One gesture at a time: a drag holds an open change until its release
  if FInput.Press(Pressed) = paIgnore then
    Exit;
  FPressPos := Point(X, Y);
  FLastPos := FPressPos;
  if FInput.Mode = cmPanning then
    Exit;
  if not Assigned(FDocument) then
    Exit;
  if FPicking then
  begin
    if Button = mbLeft then
      PickHere(X, Y, Shift);
    Exit;
  end;
  // The zoom tool's box is the select tool's, with nothing under it to drag
  if FTool = ctZoom then
  begin
    if Button = mbLeft then
    begin
      FPressKey := '';
      FPressTip := False;
      FPressGrip := False;
      FPressHandle := False;
      FInput.Mode := cmPressed;
    end;
    Exit;
  end;
  if FTool <> ctSelect then
  begin
    ActiveTool.Press(Pressed, Shift, X, Y);
    // The tool's drag holds the button until its release
    if ActiveTool.Holds then
      FInput.Mode := cmToolDrag;
    Exit;
  end;
  if Button = mbRight then
  begin
    if Assigned(FOnContextMenu) then
      ShowContextMenu(X, Y)
    else
      ShowPickMenu(X, Y);
    Exit;
  end;
  if Button <> mbLeft then
    Exit;
  // Double-clicking a copy, which its first click selected, goes to its
  // source; the press starts nothing, so its release does not cycle on
  if (ssDouble in Shift) and (Length(FSelection) = 1) and (CopyTransformKey(FDocument.Pattern.FindNode(FSelection[0])) <> '') then
  begin
    GoToSource;
    Exit;
  end;
  // Double-clicking a note, which its first click selected, goes to its text
  if (ssDouble in Shift) and (Length(FSelection) = 1) and (FDocument.Pattern.FindNode(FSelection[0]) is TNoteObject) and
    (ObjectKeyAt(X, Y) = FSelection[0]) then
  begin
    if Assigned(FOnNoteEdit) then
      FOnNoteEdit(Self);
    Exit;
  end;
  // Double-clicking a curve that was selected already adds a node there, and
  // a line is split there; its first click may have gone on to another edge
  // lying there
  if (ssDouble in Shift) and (FSelectedBefore <> '') and (Length(FSelection) = 1) and (FSelection[0] = FSelectedBefore) and
    (ObjectKeyAt(X, Y) = FSelectedBefore) and EditsAtPlace(FDocument.Pattern, FSelectedBefore) then
  begin
    ApplyEdit(EditEdgeAtPlace(FDocument, FSelectedBefore, ModelAt(X, Y)));
    Exit;
  end;
  if not (ssDouble in Shift) then
  begin
    FSelectedBefore := '';
    if Length(FSelection) = 1 then
      FSelectedBefore := FSelection[0];
  end;
  FKeepFormulas := ssModifier in Shift;
  // A callout's tip, a curve's handle or an end's grip lies over whatever else is there
  FPressKey := CalloutTipAt(FDocument.Pattern, FSelection, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS));
  FPressTip := FPressKey <> '';
  FPressHandle := not FPressTip and HandleAt(FDocument.Pattern, FSelection, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS), FHandle);
  FPressGrip := not FPressTip and not FPressHandle and GripAt(FDocument.Pattern, FSelection, ModelAt(X, Y),
    FView.PixelsToMM(POINT_HIT_RADIUS), FView.PixelsToMM(GRIP_GAP), FGrip);
  if FPressHandle then
    FPressKey := FHandle.EdgeKey
  else if FPressGrip then
    FPressKey := FGrip.EdgeKey
  else if not FPressTip then
    FPressKey := ObjectKeyAt(X, Y);
  FInput.Mode := cmPressed;
end;

procedure TPatternCanvas.MouseMove(Shift: TShiftState; X, Y: integer);
var
  Key: string;
  Node: TEvalNode;
begin
  inherited MouseMove(Shift, X, Y);
  if Assigned(FOnCursorMove) then
    FOnCursorMove(Self, ModelAt(X, Y));
  if FPicking and (FInput.Mode = cmIdle) and Assigned(FDocument) then
    AimAt(X, Y, Shift);
  case FInput.Mode of
    cmPanning:
    begin
      FView.Pan(X - FLastPos.X, Y - FLastPos.Y);
      Invalidate;
    end;
    cmPressed:
      if Max(Abs(X - FPressPos.X), Abs(Y - FPressPos.Y)) >= DRAG_THRESHOLD then
        if FPressTip and FDocument.Pattern.IsLocked(FDocument.Pattern.FindNode(FPressKey)) then
        begin
          ShowMessageText(Format(rsPatternLocked, [FDocument.Pattern.FindNode(FPressKey).DisplayName]));
          FInput.Mode := cmRefused;
        end
        else if FPressTip then
        begin
          FTipDragging := True;
          FInput.Mode := cmDragging;
          UpdateTipSnap(X, Y);
        end
        else if FPressGrip then
        begin
          FGripDragging := True;
          FInput.Mode := cmDragging;
          UpdateGripSnap(X, Y);
        end
        else if FPressHandle then
        begin
          StartHandleDrag;
          if FInput.Mode = cmDragging then
            DragTo(X, Y);
        end
        else if (FPressKey <> '') and (CopyTransformKey(FDocument.Pattern.FindNode(FPressKey)) <> '') then
          BeginTransformDrag(X, Y, Shift)
        else if PressDragsSelection then
        begin
          StartSelectionDrag;
          if FInput.Mode = cmDragging then
            DragTo(X, Y);
        end
        else if (FPressKey <> '') and ((FDocument.Pattern.FindNode(FPressKey) is TPointObject) or (FDocument.Pattern.FindNode(FPressKey) is TNoteObject)) then
        begin
          StartDrag;
          if FInput.Mode = cmDragging then
            DragTo(X, Y);
        end
        else
        begin
          FInput.Mode := cmBoxing;
          Invalidate;
        end;
    cmDragging:
      if FTipDragging then
        UpdateTipSnap(X, Y)
      else if FGripDragging then
        UpdateGripSnap(X, Y)
      else if FTransformDragging then
        AimTransformDrag(X, Y, Shift)
      else
        DragTo(X, Y);
    cmBoxing:
      Invalidate;
    cmToolDrag:
      ActiveTool.Move(X, Y);
    cmIdle:
      if Assigned(FDocument) and (FTool <> ctSelect) then
        ActiveTool.Move(X, Y)
      else if Assigned(FDocument) then
      begin
        if UpdateHoverHandle(X, Y) then
          Invalidate;
        Key := ObjectKeyAt(X, Y);
        if Key <> FHoverKey then
        begin
          FHoverKey := Key;
          Invalidate;
          Node := FDocument.Pattern.FindNode(Key);
          if FShowProblems and (ProblemText(Key) <> '') then
            ShowMessageText(ProblemText(Key))
          else if Assigned(Node) and (Node.State <> esValid) then
            ShowMessageText(Format(rsCanvasHover, [Node.DisplayName, Node.Message]))
          else
            ShowMessageText('');
        end;
      end;
  end;
  FLastPos := Point(X, Y);
end;

procedure TPatternCanvas.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  // Another button let go mid-gesture leaves it running
  if not FInput.Holds(CanvasButton(Button)) then
    Exit;
  case FInput.Mode of
    cmDragging:
      if FTipDragging then
        FinishTipDrag
      else if FGripDragging then
        FinishGripDrag
      else if FTransformDragging then
        FinishTransformDrag(X, Y, Shift)
      else
      begin
        FDocument.EndChange;
        FDraggingHandle := False;
        FreeAndNil(FSelectionDrag);
        if not IsSelected(FPressKey) then
          SetSelection([FPressKey]);
      end;
    cmBoxing:
    begin
      if FTool = ctZoom then
        FView.ZoomToBox(Vec2(FPressPos.X, FPressPos.Y), Vec2(X, Y), ClientWidth, ClientHeight)
      else
        SelectBox(X, Y, ssShift in Shift);
      Invalidate;
    end;
    cmToolDrag:
      ActiveTool.Release(X, Y);
    cmPressed:
      if FTool = ctZoom then
        ZoomClick(X, Y, ssShift in Shift)
      // A click on a handle or a callout's tip leaves the selection as it is.
      // So does one on a grip.
      else if not FPressHandle and not FPressTip and not FPressGrip then
        if FPressKey = '' then
        begin
          if not (ssShift in Shift) then
            SelectNone;
        end
        else if ssShift in Shift then
          ToggleSelected(FPressKey)
        else
          SetSelection([ClickKey(X, Y, Shift)]);
  end;
  FInput.Mode := cmIdle;
end;

// What a plain click selects (ClickedKey); the status bar says which it is
// of several
function TPatternCanvas.ClickKey(X, Y: integer; Shift: TShiftState): string;
var
  Here: TStringArray;
  Kind: TClickKind;
  Message: string;
begin
  Here := Concat(NotesHere(X, Y), ObjectsAt(FDocument.Pattern, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS), FView.PixelsToMM(EDGE_HIT_RADIUS)));
  if ssAlt in Shift then
    Kind := ckAll
  else if FHasLastClick and (Max(Abs(X - FLastClickPos.X), Abs(Y - FLastClickPos.Y)) < DRAG_THRESHOLD) then
    Kind := ckAgain
  else
    Kind := ckFirst;
  FLastClickPos := Point(X, Y);
  FHasLastClick := True;
  Result := ClickedKey(FDocument.Pattern, Here, FSelection, Kind, Message);
  // Released a little off what was pressed
  if Result = '' then
    Result := FPressKey;
  if Message <> '' then
    ShowMessageText(Message);
end;

// Everything under the pointer, to pick one where several lie together
procedure TPatternCanvas.ShowPickMenu(X, Y: integer);
var
  Here: TStringArray;
  Key: string;
  Item: TMenuItem;
  Node: TEvalNode;
  Screen: TPoint;
begin
  Here := Concat(NotesHere(X, Y), ObjectsAt(FDocument.Pattern, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS), FView.PixelsToMM(EDGE_HIT_RADIUS)));
  if Length(Here) = 0 then
    Exit;
  if not Assigned(FPickMenu) then
    FPickMenu := TPopupMenu.Create(Self);
  FPickMenu.Items.Clear;
  for Key in Here do
  begin
    Node := FDocument.Pattern.FindNode(Key);
    Item := TMenuItem.Create(FPickMenu);
    Item.Caption := Format(rsCanvasPickItem, [Node.DisplayName, TypeCaption(Node)]);
    Item.Hint := Key;
    Item.Checked := IsSelected(Key);
    Item.OnClick := @PickMenuClick;
    FPickMenu.Items.Add(Item);
  end;
  Screen := ClientToScreen(Point(X, Y));
  FPickMenu.PopUp(Screen.X, Screen.Y);
end;

// Selects what the menu acts on, then asks for the menu
procedure TPatternCanvas.ShowContextMenu(X, Y: integer);
var
  Here, Acting: TStringArray;
  Clicked: string;
begin
  Here := Concat(NotesHere(X, Y), ObjectsAt(FDocument.Pattern, ModelAt(X, Y), FView.PixelsToMM(POINT_HIT_RADIUS), FView.PixelsToMM(EDGE_HIT_RADIUS)));
  Clicked := ContextClickedKey(FDocument.Pattern, Here, FSelection);
  Acting := ContextSelection(FSelection, Clicked);
  if string.Join(#0, Acting) <> string.Join(#0, FSelection) then
    SetSelection(Acting);
  FOnContextMenu(Self, Here, Clicked, ClientToScreen(Point(X, Y)));
end;

procedure TPatternCanvas.PickMenuClick(Sender: TObject);
begin
  SetSelection([TMenuItem(Sender).Hint]);
  Invalidate;
end;

function TPatternCanvas.DoMouseWheel(Shift: TShiftState; WheelDelta: integer; MousePos: TPoint): boolean;
var
  Steps: double;
begin
  Result := True;
  Steps := WheelDelta / 120;
  if ssModifier in Shift then
    FView.ZoomAt(Power(ZOOM_STEP, Steps), Vec2(MousePos.X, MousePos.Y))
  else if ssShift in Shift then
    FView.Pan(Steps * WHEEL_PAN_PIXELS, 0)
  else
    FView.Pan(0, Steps * WHEEL_PAN_PIXELS);
  Invalidate;
end;

procedure TPatternCanvas.KeyDown(var Key: word; Shift: TShiftState);
var
  Step: double;
  KeyTool: TCanvasTool;
begin
  inherited KeyDown(Key, Shift);
  // The tool keys come from the shortcuts table. None of the keys that change
  // the tool or the pattern act mid-gesture: a drag holds an open change.
  if FInput.TakesKeys then
    for KeyTool := Low(TCanvasTool) to High(TCanvasTool) do
      if (Key <> 0) and (FToolKeys[KeyTool] = ShortCut(Key, Shift)) then
      begin
        SetTool(KeyTool);
        Key := 0;
        Exit;
      end;
  if ssShift in Shift then
    Step := NUDGE_STEP_LARGE
  else
    Step := NUDGE_STEP;
  case Key of
    VK_SPACE:
      FInput.SpaceDown := True;
    VK_ESCAPE:
      if FInput.Mode in [cmDragging, cmToolDrag] then
        CancelDrag
      else if FInput.Mode = cmBoxing then
      begin
        FInput.Mode := cmIdle;
        Invalidate;
      end
      else if FPicking then
      begin
        EndPicking;
        ShowMessageText('');
      end
      // First what the tool is part way through, then the tool, then the selection
      else if not ActiveTool.Cancel then
      begin
        if FTool <> ctSelect then
          SetTool(ctSelect)
        // Last, with nothing selected, it leaves an isolated piece
        else if (Length(FSelection) = 0) and Assigned(FDocument) and Assigned(FDocument.Pattern.IsolatedPiece) then
        begin
          FDocument.Pattern.View.Isolated := '';
          FDocument.ViewChanged;
          Invalidate;
        end
        else
          SelectNone;
      end;
    VK_DELETE, VK_BACK:
    begin
      // Shift+Delete means Cut elsewhere; deleting would lose what was meant to be kept
      if not IsPlainKey(Shift) then
        Exit;
      if FInput.TakesKeys then
        DeleteSelection;
    end;
    VK_TAB, VK_RETURN:
    begin
      if not ActiveTool.HandlesKey(Key) then
        Exit;
      if FInput.TakesKeys then
        ActiveTool.KeyDown(Key, Shift);
    end;
    VK_N:
    begin
      if not IsPlainKey(Shift) then
        Exit;
      SetLabelsHeld(True);
    end;
    VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN:
      if FInput.TakesKeys then
        case Key of
          VK_LEFT: Nudge(-Step, 0);
          VK_RIGHT: Nudge(Step, 0);
          VK_UP: Nudge(0, -Step);
          VK_DOWN: Nudge(0, Step);
        end;
    else
      Exit;
  end;
  Key := 0;
end;

procedure TPatternCanvas.MouseLeave;
begin
  inherited MouseLeave;
  if Assigned(FOnCursorLeave) then
    FOnCursorLeave(Self);
  // Both, so the snap goes whichever was shown
  if ActiveTool.Leave or FTipSnapShown then
  begin
    FTipSnapShown := False;
    Invalidate;
  end;
end;

// The key-up goes elsewhere once focus has moved
procedure TPatternCanvas.DoExit;
begin
  inherited DoExit;
  SetLabelsHeld(False);
  FInput.LoseFocus;
end;

procedure TPatternCanvas.KeyUp(var Key: word; Shift: TShiftState);
begin
  inherited KeyUp(Key, Shift);
  if Key = VK_SPACE then
    FInput.SpaceDown := False
  else if Key = VK_N then
    SetLabelsHeld(False);
end;

procedure TPatternCanvas.SetHorzBar(Value: TScrollBar);
begin
  FHorzBar := Value;
  FHorzBar.Kind := sbHorizontal;
  FHorzBar.OnScroll := @BarScroll;
  FHorzBar.SmallChange := WHEEL_PAN_PIXELS;
  FHorzBar.TabStop := False;
end;

procedure TPatternCanvas.SetVertBar(Value: TScrollBar);
begin
  FVertBar := Value;
  FVertBar.Kind := sbVertical;
  FVertBar.OnScroll := @BarScroll;
  FVertBar.SmallChange := WHEEL_PAN_PIXELS;
  FVertBar.TabStop := False;
end;

// The bars are moved by hand only, so the view follows them, and the keys go
// back to the canvas afterwards
procedure TPatternCanvas.BarScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: integer);
var
  Moved: integer;
begin
  Moved := TScrollBar(Sender).Position - ScrollPos;
  if Sender = FHorzBar then
    FView.Pan(Moved, 0)
  else
    FView.Pan(0, Moved);
  FThumbHeld := ScrollCode = scTrack;
  TScrollBar(Sender).Position := ScrollPos;
  if ScrollCode = scEndScroll then
    TakeFocus;
  Invalidate;
end;

procedure TPatternCanvas.ShowOnBar(Bar: TScrollBar; const Axis: TScrollAxis);
begin
  Bar.Enabled := Axis.Active;
  if not Axis.Active then
    Exit;
  Bar.Min := 0;
  Bar.Max := Axis.Extent - 1;
  Bar.PageSize := Axis.Page;
  Bar.LargeChange := Axis.Page;
  Bar.Position := Axis.Position;
end;

// The pattern and a margin round it, or just the view when it is empty
procedure TPatternCanvas.UpdateScrollBars;
var
  Bounds: TRect2;
  TopLeft, BottomRight: TVec2;
begin
  if not Assigned(FHorzBar) or not Assigned(FVertBar) or FThumbHeld then
    Exit;
  if DrawnBounds(Bounds) then
  begin
    TopLeft := FView.ToScreen(Vec2(Bounds.MinX, Bounds.MinY));
    BottomRight := FView.ToScreen(Vec2(Bounds.MaxX, Bounds.MaxY));
    ShowOnBar(FHorzBar, ScrollAxisFor(TopLeft.X - FIT_MARGIN, BottomRight.X + FIT_MARGIN, ClientWidth));
    ShowOnBar(FVertBar, ScrollAxisFor(TopLeft.Y - FIT_MARGIN, BottomRight.Y + FIT_MARGIN, ClientHeight));
  end
  else
  begin
    ShowOnBar(FHorzBar, ScrollAxisFor(0, ClientWidth, ClientWidth));
    ShowOnBar(FVertBar, ScrollAxisFor(0, ClientHeight, ClientHeight));
  end;
end;

procedure TPatternCanvas.SetOutsideHoverKey(const Value: string);
begin
  if Value = FOutsideHoverKey then
    Exit;
  FOutsideHoverKey := Value;
  Invalidate;
end;

{ Drawing }

// What the painter needs to know of the canvas
procedure TPatternCanvas.SetRoleStyles(const Styles: TRoleDisplayStyles);
begin
  FRoleStyles := Styles;
  Invalidate;
end;

function TPatternCanvas.PaintState: TPaintState;
var
  Problem: TPatternProblem;
begin
  Result := Default(TPaintState);
  Result.View := FView;
  Result.RoleStyles := FRoleStyles;
  Result.Selection := FSelection;
  Result.HoverKey := FHoverKey;
  if Result.HoverKey = '' then
    Result.HoverKey := FOutsideHoverKey;
  Result.ShowPieceFills := FShowPieceFills;
  Result.FitMapKind := FFitMapKind;
  Result.FitMap := FFitMap;
  Result.FitMapTitle := FFitMapTitle;
  Result.ShowDependents := FShowDependents;
  Result.AllSizes := CurrentAllSizes;
  Result.PreviewNoteKey := FPreviewNoteKey;
  Result.PreviewNoteText := FPreviewNoteText;
  if FShowProblems then
    for Problem in Problems do
      Insert(Problem.Key, Result.ProblemKeys, Length(Result.ProblemKeys));
  Result.SmallPoints := ShownLabelMode = lmNone;
  if FTipDragging then
  begin
    Result.DraggedTipKey := FPressKey;
    Result.DraggedTip := FTipSnap.Position;
  end;
  Result.TipHandles := FTool = ctSelect;
  ActiveTool.AddToPaintState(Result);
end;

// Moved in the window, as when the Tour panel or the rulers show above it:
// the view pans back, so the drawing stays where it was on the screen
procedure TPatternCanvas.DoSetBounds(ALeft, ATop, AWidth, AHeight: integer);
begin
  if FPainted and ((ALeft <> Left) or (ATop <> Top)) then
  begin
    FView.Pan(Left - ALeft, Top - ATop);
    Invalidate;
  end;
  inherited DoSetBounds(ALeft, ATop, AWidth, AHeight);
end;

procedure TPatternCanvas.Paint;
var
  Pattern: TPattern;
  Ghost: TGradeGhost;
begin
  FPainted := True;
  Pattern := nil;
  if Assigned(FDocument) then
    Pattern := FDocument.Pattern;
  FPainter.BeginFrame(Pattern, ClientWidth, ClientHeight, PaintState);
  FPainter.DrawGrid(FGridStep, FGridUnit);
  if Assigned(FDocument) then
  begin
    FPainter.DrawPattern;
    FPainter.DrawNotes(NoteValues);
    if FTool = ctSelect then
    begin
      FPainter.DrawHandles(FHoverHandleField, FHoverHandleEdge);
      if not FGripDragging then
        FPainter.DrawEndGrips(EndGrips(FDocument.Pattern, FSelection, FView.PixelsToMM(GRIP_GAP)));
    end;
    FPainter.DrawLabels(ShownLabelKeys);
    ActiveTool.Paint(FPainter);
    if FPicking or FTransformDragging then
      FPainter.DrawTransformGhost(FAim.Lines, FAim.Points, FAim.HasMark, FAim.Mark);
    if FTipDragging and FTipSnapShown then
      FPainter.DrawSnap(FTipSnap, spNone, FTipSnap.Position);
    if FGripDragging then
    begin
      FPainter.DrawReconnect(ReconnectPreview(FDocument.Pattern, FGrip.EdgeKey, FGrip.AtStart, FGripSnap.Position));
      FPainter.DrawSnap(FGripSnap, spNone, FGripSnap.Position);
    end;
    if FInput.Mode = cmBoxing then
      FPainter.DrawBox(FPressPos, FLastPos);
    if FInput.Mode = cmDragging then
      DrawDragGuide;
    if FGhostShown then
    begin
      for Ghost in FGradeGhosts do
        FPainter.DrawGradeGhost(Ghost);
      if not IsNan(FGhost.X) then
        FPainter.DrawGhost(FGhost);
    end;
    FPainter.DrawFitLegend;
    FPainter.DrawSizeKey;
  end;
  FPainter.EndFrame(Canvas);
  if not IsNan(FTourPointer.X) then
    DrawTourPointer;
  UpdateScrollBars;
  StoreView;
  // Any change at all moves the rulers, so this is not a tolerance compare
  if Assigned(FOnViewChange) and ((FView.Scale <> FReportedView.Scale) or (FView.OriginX <> FReportedView.OriginX) or
    (FView.OriginY <> FReportedView.OriginY)) then
  begin
    FReportedView := FView;
    FOnViewChange(Self);
  end;
end;

end.
