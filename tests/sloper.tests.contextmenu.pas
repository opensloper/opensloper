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

// The canvas's right-click menu: what it acts on, which commands it offers
// for each kind of selection, and that it never leaves out a command that
// would work
unit Sloper.Tests.ContextMenu;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Pattern, Sloper.Document.PatternDocument,
  Sloper.Editor.SelectionEdits, Sloper.Editor.PieceView, Sloper.Editor.ContextMenu;

type
  TTestContextMenu = class(TOSTestCase)
  private
    FDocument: TPatternDocument;
    // A 100 mm square piece, corners A (0, 0), B, C and D, outline edges
    // AB, BC, CD and DA; E a free point inside it; a curve FG below it and a
    // point H on its way
    FA, FB, FC, FD, FE, FAB, FBC, FCD, FDA, FPiece, FF, FG, FH, FFG: string;
    function Pattern: TPattern;
    function Menu(const Selection: TStringArray; const ClickedKey: string = ''; CanPaste: boolean = False): TContextMenu;
    function Offers(const Shown: TContextMenu; Command: TSelectionCommand): boolean;
    function OffersAction(const Shown: TContextMenu; Action: TContextAction): boolean;
    function OffersConversion(const Shown: TContextMenu; Conversion: TPointConversion): boolean;
    function OffersPieceView(const Shown: TContextMenu; Command: TPieceViewCommand): boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestRightClickOnSelectedKeepsSelection;
    procedure TestRightClickOnOtherActsOnIt;
    procedure TestRightClickPicksSelectedFirst;
    procedure TestRightClickOnNothingKeepsSelection;
    procedure TestOnePoint;
    procedure TestCornerPointBreaks;
    procedure TestTwoPoints;
    procedure TestPointConversionsInOrder;
    procedure TestOneEdge;
    procedure TestCornerEdges;
    procedure TestCurveAndPoint;
    procedure TestCopiedEdgeDoesNotChange;
    procedure TestPiece;
    procedure TestPieceAndEdge;
    procedure TestPieceAndNewEdge;
    procedure TestPlacementLineAttaches;
    procedure TestLockedOffersUnlock;
    procedure TestPasteOnlyOnNothing;
    procedure TestNothingSelected;
    procedure TestGroupsInMenuOrder;
    procedure TestConnectedToPoint;
    procedure TestConnectedToEdge;
    procedure TestCaptions;
    procedure TestLeftOutNeverWorks;
  end;

implementation

uses
  Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Piece, Sloper.Core.PieceDetect, Sloper.Core.Transform;

procedure TTestContextMenu.SetUp;
var
  Path: TPiecePath;
  ErrorMessage: string;
begin
  FDocument := TPatternDocument.Create;
  FA := Pattern.AddFreePoint('A', '0', '0').Key;
  FB := Pattern.AddFreePoint('B', '100', '0').Key;
  FC := Pattern.AddFreePoint('C', '100', '100').Key;
  FD := Pattern.AddFreePoint('D', '0', '100').Key;
  FE := Pattern.AddFreePoint('E', '50', '50').Key;
  FAB := Pattern.AddLine(FA, FB, erOutline).Key;
  FBC := Pattern.AddLine(FB, FC, erOutline).Key;
  FCD := Pattern.AddLine(FC, FD, erOutline).Key;
  FDA := Pattern.AddLine(FD, FA, erOutline).Key;
  FF := Pattern.AddFreePoint('F', '0', '200').Key;
  FG := Pattern.AddFreePoint('G', '100', '200').Key;
  FH := Pattern.AddFreePoint('H', '50', '190').Key;
  FFG := Pattern.AddCurve(FF, FG, '45', '30', '135', '30').Key;
  Pattern.Evaluate;
  AssertTrue(ErrorMessage, DetectPiecePath(Pattern, Vec2(50, 50), Path, ErrorMessage));
  FPiece := Pattern.AddPiece('Front', Path, '10').Key;
  Pattern.Evaluate;
end;

procedure TTestContextMenu.TearDown;
begin
  FreeAndNil(FDocument);
end;

function TTestContextMenu.Pattern: TPattern;
begin
  Result := FDocument.Pattern;
end;

function TTestContextMenu.Menu(const Selection: TStringArray; const ClickedKey: string; CanPaste: boolean): TContextMenu;
begin
  Result := BuildContextMenu(Pattern, Selection, [], ClickedKey, CanPaste);
end;

function TTestContextMenu.Offers(const Shown: TContextMenu; Command: TSelectionCommand): boolean;
var
  Item: TContextItem;
begin
  Result := False;
  for Item in Shown.Items do
    if (Item.Action = caSelectionCommand) and (Item.Command = Command) then
      Exit(True);
end;

function TTestContextMenu.OffersAction(const Shown: TContextMenu; Action: TContextAction): boolean;
var
  Item: TContextItem;
begin
  Result := False;
  for Item in Shown.Items do
    if Item.Action = Action then
      Exit(True);
end;

function TTestContextMenu.OffersConversion(const Shown: TContextMenu; Conversion: TPointConversion): boolean;
var
  Item: TContextItem;
begin
  Result := False;
  for Item in Shown.Items do
    if (Item.Action = caChangePoint) and (Item.Conversion = Conversion) then
      Exit(True);
end;

function TTestContextMenu.OffersPieceView(const Shown: TContextMenu; Command: TPieceViewCommand): boolean;
var
  Item: TContextItem;
begin
  Result := False;
  for Item in Shown.Items do
    if (Item.Action = caPieceView) and (Item.PieceView = Command) then
      Exit(True);
end;

procedure TTestContextMenu.TestRightClickOnSelectedKeepsSelection;
var
  Selection: TStringArray;
begin
  Selection := ContextSelection([FA, FB], FB);
  AssertEquals(2, Length(Selection));
  AssertEquals(FA, Selection[0]);
  AssertEquals(FB, Selection[1]);
  AssertTrue('merge offered for both', Offers(Menu([FA, FB], FB), scMergePoints));
end;

procedure TTestContextMenu.TestRightClickOnOtherActsOnIt;
var
  Selection: TStringArray;
begin
  Selection := ContextSelection([FA, FB], FAB);
  AssertEquals(1, Length(Selection));
  AssertEquals(FAB, Selection[0]);
  AssertFalse('no merge for one edge', Offers(Menu([FA, FB], FAB), scMergePoints));
end;

// Where a point lies on an edge: the one already selected, else the point, as a click picks
procedure TTestContextMenu.TestRightClickPicksSelectedFirst;
begin
  AssertEquals('the selected edge', FAB, ContextClickedKey(Pattern, [FA, FAB], [FAB]));
  AssertEquals('as a click picks', FA, ContextClickedKey(Pattern, [FA, FAB], []));
  AssertEquals('nothing there', '', ContextClickedKey(Pattern, [], [FAB]));
  AssertEquals('a point on a selected piece', FA, ContextClickedKey(Pattern, [FA, FAB, FPiece], [FPiece]));
  AssertEquals('inside a selected piece', FPiece, ContextClickedKey(Pattern, [FPiece], [FPiece]));
end;

procedure TTestContextMenu.TestRightClickOnNothingKeepsSelection;
begin
  AssertEquals(2, Length(ContextSelection([FA, FB], '')));
  AssertEquals(0, Length(Menu([FA, FB]).Connected));
end;

procedure TTestContextMenu.TestOnePoint;
var
  M: TContextMenu;
begin
  M := Menu([FE], FE);
  AssertTrue('arc', Offers(M, scArc));
  AssertTrue('hole', Offers(M, scMarkHole));
  AssertTrue('transform', OffersAction(M, caTransform));
  AssertTrue('lock', Offers(M, scLock));
  AssertFalse('already unlocked', Offers(M, scUnlock));
  AssertTrue('cut', OffersAction(M, caCut));
  AssertTrue('copy', OffersAction(M, caCopy));
  AssertTrue('delete', OffersAction(M, caDelete));
  AssertFalse('no edges to break apart', Offers(M, scBreakPoint));
  AssertFalse('one point to merge', Offers(M, scMergePoints));
  AssertFalse('free already', OffersConversion(M, pcFree));
  AssertFalse('no paste on an object', OffersAction(M, caPaste));
  AssertFalse('no piece', OffersAction(M, caPieceView));
end;

procedure TTestContextMenu.TestCornerPointBreaks;
begin
  AssertTrue('two edges meet at A', Offers(Menu([FA], FA), scBreakPoint));
end;

procedure TTestContextMenu.TestTwoPoints;
var
  M: TContextMenu;
begin
  M := Menu([FE, FA], FA);
  AssertTrue('merge', Offers(M, scMergePoints));
  AssertTrue('repeat', Offers(M, scRepeat));
  AssertTrue('offset from A', OffersConversion(M, pcOffset));
  AssertFalse('along needs an edge', OffersConversion(M, pcAlongEdge));
  AssertFalse('arc needs one point', Offers(M, scArc));
end;

procedure TTestContextMenu.TestPointConversionsInOrder;
var
  M: TContextMenu;
begin
  // The point first, then what it is placed from
  M := Menu([FE, FAB], FE);
  AssertTrue('along AB', OffersConversion(M, pcAlongEdge));
  M := Menu([FAB, FE], FE);
  AssertFalse('an edge cannot be placed', OffersConversion(M, pcAlongEdge));
  M := Menu([FE, FA, FB], FA);
  AssertTrue('between', OffersConversion(M, pcBetween));
  AssertTrue('circles', OffersConversion(M, pcCircleCircle));
  AssertFalse('intersect needs edges', OffersConversion(M, pcIntersect));
end;

procedure TTestContextMenu.TestOneEdge;
var
  M: TContextMenu;
begin
  M := Menu([FAB], FAB);
  AssertTrue('to curve', Offers(M, scToCurve));
  AssertFalse('a line already', Offers(M, scToLine));
  AssertTrue('offset', Offers(M, scOffsetLeft) and Offers(M, scOffsetRight));
  AssertTrue('repeat along', Offers(M, scRepeat));
  AssertFalse('split needs a point on it', Offers(M, scSplitEdge));
  AssertFalse('corner needs two edges', Offers(M, scRoundCorner));
  AssertTrue('transform', OffersAction(M, caTransform));
end;

procedure TTestContextMenu.TestCornerEdges;
var
  M: TContextMenu;
begin
  M := Menu([FAB, FBC], FBC);
  AssertTrue('round corner', Offers(M, scRoundCorner));
  AssertTrue('offset run', Offers(M, scOffsetLeft));
  AssertFalse('repeat needs one edge', Offers(M, scRepeat));
  M := Menu([FAB, FCD], FCD);
  AssertFalse('apart: no corner', Offers(M, scRoundCorner));
  AssertFalse('apart: no run to offset', Offers(M, scOffsetLeft));
end;

procedure TTestContextMenu.TestCurveAndPoint;
var
  M: TContextMenu;
begin
  M := Menu([FFG], FFG);
  AssertTrue('to line', Offers(M, scToLine));
  AssertFalse('a curve already', Offers(M, scToCurve));
  M := Menu([FFG, FH], FH);
  AssertTrue('insert node', Offers(M, scInsertNode));
  AssertFalse('not a node yet', Offers(M, scRemoveNode));
  AssertFalse('no corner to make', Offers(M, scCornerNode));
end;

// Only plain lines, curves and arcs change type; a transform's copy follows its source
procedure TTestContextMenu.TestCopiedEdgeDoesNotChange;
var
  Spec: TTransformSpec;
  Index: integer;
  Copied: string;
  M: TContextMenu;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Sources := [FAB];
  Spec.DX := '200';
  Spec.DY := '0';
  AssertTrue(Pattern.LastError, Assigned(Pattern.AddTransform(Spec)));
  Pattern.Evaluate;
  Copied := '';
  for Index := 0 to Pattern.ObjectCount - 1 do
    if Pattern.Objects[Index] is TEdgeCopy then
      Copied := Pattern.Objects[Index].Key;
  M := Menu([Copied], Copied);
  AssertFalse('not to a line', Offers(M, scToLine));
  AssertFalse('not to a curve', Offers(M, scToCurve));
  AssertTrue('go to its source', Offers(M, scGoToSource));
  M := Menu([FAB, FFG], FFG);
  AssertFalse('a line and a curve: not all to a line', Offers(M, scToLine));
  AssertFalse('nor all to a curve', Offers(M, scToCurve));
end;

procedure TTestContextMenu.TestPiece;
var
  M: TContextMenu;
begin
  M := Menu([FPiece], FPiece);
  AssertTrue('hide', OffersPieceView(M, pvHide));
  AssertTrue('isolate', OffersPieceView(M, pvIsolate));
  AssertTrue('front', OffersPieceView(M, pvBringToFront));
  AssertTrue('back', OffersPieceView(M, pvSendToBack));
  AssertFalse('show all is the View menu''s', OffersPieceView(M, pvShowAll));
  AssertTrue('delete', OffersAction(M, caDelete));
  AssertFalse('a piece cannot be copied', OffersAction(M, caCopy));
  AssertFalse('nor transformed', OffersAction(M, caTransform));
end;

procedure TTestContextMenu.TestPieceAndEdge;
var
  M: TContextMenu;
begin
  M := Menu([FPiece, FAB], FAB);
  AssertTrue('offset inside', Offers(M, scOffsetInside));
  AssertTrue('offset outside', Offers(M, scOffsetOutside));
  AssertFalse('an outline edge is not attached', Offers(M, scAttachMarking));
  AssertTrue('stitch', Offers(M, scStitchHoles));
  AssertFalse('nothing to remove', Offers(M, scRemoveMarking));
  AssertTrue('copy the edge', OffersAction(M, caCopy));
  AssertFalse('cut would lose the piece', OffersAction(M, caCut));
  AssertTrue(Pattern.LastError, Pattern.AddStitchMarking(Pattern.FindNode(FPiece) as TPieceObject, FAB, '4', '1'));
  Pattern.Evaluate;
  AssertTrue('now one to remove', Offers(Menu([FPiece, FAB], FAB), scRemoveMarking));
end;

procedure TTestContextMenu.TestPieceAndNewEdge;
var
  Diagonal: string;
  M: TContextMenu;
begin
  Diagonal := Pattern.AddLine(FA, FC).Key;
  Pattern.Evaluate;
  M := Menu([FPiece, Diagonal], Diagonal);
  AssertTrue('replace', Offers(M, scReplaceInOutline));
  AssertTrue('the other way', Offers(M, scReplaceOtherWay));
  M := Menu([FPiece, FAB], FAB);
  AssertFalse('in the outline already', Offers(M, scReplaceInOutline));
  M := Menu([Diagonal], Diagonal);
  AssertFalse('no piece', Offers(M, scReplaceInOutline));
end;

procedure TTestContextMenu.TestPlacementLineAttaches;
var
  Line: string;
begin
  Line := Pattern.AddLine(FE, FC, erPlacement).Key;
  Pattern.Evaluate;
  AssertTrue('a placement line inside', Offers(Menu([FPiece, Line], Line), scAttachMarking));
  AssertFalse('a point without a marker', Offers(Menu([FPiece, FE], FE), scAttachMarking));
  AssertTrue(Pattern.SetMarker(FE, pmButton));
  Pattern.Evaluate;
  AssertTrue('a button', Offers(Menu([FPiece, FE], FE), scAttachMarking));
end;

procedure TTestContextMenu.TestLockedOffersUnlock;
var
  M: TContextMenu;
begin
  AssertTrue(Pattern.SetLocked(Pattern.FindNode(FE), True));
  M := Menu([FE], FE);
  AssertTrue('unlock', Offers(M, scUnlock));
  AssertFalse('locked already', Offers(M, scLock));
  // Some of each
  M := Menu([FE, FA], FA);
  AssertTrue('unlock E', Offers(M, scUnlock));
  AssertTrue('lock A', Offers(M, scLock));
end;

procedure TTestContextMenu.TestPasteOnlyOnNothing;
begin
  AssertTrue('on nothing', OffersAction(Menu([], '', True), caPaste));
  AssertFalse('nothing to paste', OffersAction(Menu([], '', False), caPaste));
  AssertFalse('on an object', OffersAction(Menu([], FE, True), caPaste));
end;

procedure TTestContextMenu.TestNothingSelected;
begin
  AssertEquals(0, Length(Menu([]).Items));
end;

procedure TTestContextMenu.TestGroupsInMenuOrder;
var
  M: TContextMenu;
  Index: integer;
begin
  M := Menu([FPiece, FAB], FAB);
  AssertTrue(Length(M.Items) > 3);
  for Index := 1 to High(M.Items) do
    AssertTrue('in order at ' + IntToStr(Index), M.Items[Index - 1].Group <= M.Items[Index].Group);
  AssertTrue('edit last', M.Items[High(M.Items)].Group = cgEdit);
end;

procedure TTestContextMenu.TestConnectedToPoint;
var
  Connected: TStringArray;
begin
  Connected := Menu([FA], FA).Connected;
  AssertEquals(2, Length(Connected));
  AssertEquals(FAB, Connected[0]);
  AssertEquals(FDA, Connected[1]);
end;

procedure TTestContextMenu.TestConnectedToEdge;
var
  Connected: TStringArray;
begin
  Connected := ConnectedKeys(Pattern, FAB);
  AssertEquals(3, Length(Connected));
  AssertEquals(FA, Connected[0]);
  AssertEquals(FB, Connected[1]);
  AssertEquals(FPiece, Connected[2]);
  AssertEquals(0, Length(ConnectedKeys(Pattern, 'missing')));
end;

procedure TTestContextMenu.TestCaptions;
var
  Item: TContextItem;
begin
  Item := Default(TContextItem);
  Item.Action := caSelectionCommand;
  Item.Command := scSplitEdge;
  AssertEquals(SelectionCommandCaption(scSplitEdge), ContextItemCaption(Item));
  Item.Action := caTransform;
  Item.Transform := tkMirror;
  AssertEquals(rsTransformMirrorCopy, ContextItemCaption(Item));
  Item.Action := caCopy;
  AssertEquals(rsContextCopy, ContextItemCaption(Item));
end;

// A command the menu leaves out, for any of these selections, refuses when
// run: hiding it never hides something that would have worked
procedure TTestContextMenu.TestLeftOutNeverWorks;
var
  Selections: array of TStringArray;
  Selection: TStringArray;
  Command: TSelectionCommand;
  Edit: TSelectionEdit;
  Fits: boolean;
begin
  Selections := [[FA], [FE], [FH], [FA, FE], [FA, FB], [FE, FA, FB], [FAB], [FFG], [FAB, FBC], [FAB, FCD], [FAB, FA],
    [FAB, FE], [FFG, FH], [FFG, FF], [FPiece], [FPiece, FAB], [FPiece, FA], [FPiece, FE], [FPiece, FAB, FBC], [FA, FAB, FPiece], [FAB, FFG], [FFG, FH, FF]];
  for Selection in Selections do
    for Command := Low(TSelectionCommand) to High(TSelectionCommand) do
    begin
      Fits := SelectionCommandFits(Pattern, Selection, Command);
      Edit := RunSelectionCommand(FDocument, Selection, Command);
      if not Fits then
        AssertFalse(Format('%s on %s', [SelectionCommandCaption(Command), ObjectNames(Pattern, Selection)]), Edit.Done);
      if FDocument.CanUndo then
        FDocument.Undo;
      Pattern.Evaluate;
    end;
end;

initialization
  RegisterTest(TTestContextMenu);

end.
