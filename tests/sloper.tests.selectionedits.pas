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

// Edits to the canvas selection: which selections each accepts, that each is
// one undo step, and what it selects and says afterwards
unit Sloper.Tests.SelectionEdits;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Piece,
  Sloper.Core.Pattern, Sloper.Core.Fragment, Sloper.Document.PatternDocument, Sloper.Editor.SelectionEdits;

type
  TTestSelectionEdits = class(TOSTestCase)
  private
    FDocument: TPatternDocument;
    // A 100 mm square piece, corners A (0, 0), B, C and D, outline edges
    // AB, BC, CD and DA; E a free point inside it
    FA, FB, FC, FD, FE, FAB, FBC, FCD, FDA, FPiece: string;
    function Pattern: TPattern;
    function PointX(const Key: string): double;
    function Edge(const Key: string): TEdgeObject;
    function Piece: TPieceObject;
    // The edit was refused with Message, changing nothing and leaving no change open
    procedure AssertRefused(const Msg: string; const Edit: TSelectionEdit; const Message: string);
    // The edit was made as one undo step named Description
    procedure AssertOneStep(const Msg: string; const Edit: TSelectionEdit; const Description: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNudgeMovesPointsAndKeepsSelection;
    procedure TestNudgesMerge;
    procedure TestNudgeMovesOffsetPointOnce;
    procedure TestNudgeMovesEdges;
    procedure TestNudgeRefusedPointSaysWhy;
    procedure TestDeleteClearsSelection;
    procedure TestDeleteRefusedWhenUsed;
    procedure TestInsertNode;
    procedure TestInsertNodeNeedsCurveAndPoint;
    procedure TestRemoveNode;
    procedure TestCornerNode;
    procedure TestReplaceInOutline;
    procedure TestReplaceOtherWay;
    procedure TestReplaceInOutlineNeedsPieceAndEdges;
    procedure TestReplaceInOutlineSaysWhatWasDropped;
    procedure TestInsertNodeAtPlace;
    procedure TestSplitAtPlace;
    procedure TestDeleteDetaches;
    procedure TestDeleteTakesUsers;
    procedure TestDeleteChoice;
    procedure TestDeleteChoiceCountsTheRest;
    procedure TestCutInUseSaysDelete;
    procedure TestDeleteNothingSelected;
    procedure TestDeleteRepeatPointTakesRepeat;
    procedure TestCopyLeavesOutPiece;
    procedure TestCopyNothingCopyable;
    procedure TestCopyNothingSelected;
    procedure TestCutRefusedWhenSomethingLeftOut;
    procedure TestCutCopiesAndDeletes;
    procedure TestPasteSelectsCopies;
    procedure TestSplitSelectsParts;
    procedure TestSplitNeedsEdgeAndPoint;
    procedure TestArcAboutPoint;
    procedure TestArcNeedsOnePoint;
    procedure TestOffsetEdge;
    procedure TestOffsetNeedsOnlyEdges;
    procedure TestOffsetInsidePieceIsStitch;
    procedure TestOffsetInPieceNeedsPiece;
    procedure TestConvertKeepsSelection;
    procedure TestConvertNeedsEdges;
    procedure TestConvertPointKeepsSelection;
    procedure TestConvertPointSaysMovedAndFormulasReplaced;
    procedure TestConvertPointNeedsPointFirst;
    procedure TestConvertPointRefusedSaysWhy;
    procedure TestConvertLockedPointRefused;
    procedure TestMergeSelectsKept;
    procedure TestBreakNeedsOnePoint;
    procedure TestRoundCorner;
    procedure TestRoundCornerRefusedSaysWhy;
    procedure TestRoundCornerOfPieceIsOneStep;
    procedure TestRoundCornerNeedsTwoEdges;
    procedure TestRepeatBetweenPoints;
    procedure TestRepeatAlongEdge;
    procedure TestRepeatFromRepeatPoint;
    procedure TestRepeatNeedsTwoPointsOrOneEdge;
    procedure TestMarkPoint;
    procedure TestMarkNeedsPieceAndTarget;
    procedure TestMarkHoles;
    procedure TestMarkHolesNeedsPoints;
    procedure TestUnmark;
    procedure TestUnmarkNothingMarked;
    procedure TestTransformSelectsIt;
    procedure TestObjectNames;
    procedure TestGoToSource;
  end;

implementation

uses
  Sloper.Core.CurveNodes, Sloper.Core.OutlineReplace, Sloper.Core.DeleteInUse, Sloper.Core.EvalTypes, Sloper.Core.Evaluator,
  Sloper.Editor.DeleteChoice, Sloper.Core.PieceDetect,
  Sloper.Core.Transform, Sloper.Core.TypeChange,
  Sloper.Core.Units;

procedure TTestSelectionEdits.SetUp;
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
  Pattern.Evaluate;
  AssertTrue(ErrorMessage, DetectPiecePath(Pattern, Vec2(50, 50), Path, ErrorMessage));
  FPiece := Pattern.AddPiece('Front', Path, '10').Key;
  Pattern.Evaluate;
end;

procedure TTestSelectionEdits.TearDown;
begin
  FreeAndNil(FDocument);
end;

function TTestSelectionEdits.Pattern: TPattern;
begin
  Result := FDocument.Pattern;
end;

function TTestSelectionEdits.PointX(const Key: string): double;
begin
  Result := TPointObject(Pattern.FindNode(Key)).Position.X;
end;

function TTestSelectionEdits.Edge(const Key: string): TEdgeObject;
begin
  Result := Pattern.FindNode(Key) as TEdgeObject;
end;

function TTestSelectionEdits.Piece: TPieceObject;
begin
  Result := Pattern.FindNode(FPiece) as TPieceObject;
end;

procedure TTestSelectionEdits.AssertRefused(const Msg: string; const Edit: TSelectionEdit; const Message: string);
begin
  AssertFalse(Msg + ': not done', Edit.Done);
  AssertFalse(Msg + ': selection stays', Edit.Reselect);
  AssertEquals(Msg + ': message', Message, Edit.Message);
  AssertFalse(Msg + ': no change left open', FDocument.ChangeOpen);
  AssertFalse(Msg + ': nothing to undo', FDocument.CanUndo);
end;

procedure TTestSelectionEdits.AssertOneStep(const Msg: string; const Edit: TSelectionEdit; const Description: string);
begin
  AssertTrue(Msg + ': done, else ' + Edit.Message, Edit.Done);
  AssertFalse(Msg + ': no change left open', FDocument.ChangeOpen);
  AssertEquals(Msg + ': undo step', Description, FDocument.UndoDescription);
  AssertTrue(Msg + ': undo', FDocument.Undo);
  AssertFalse(Msg + ': one step', FDocument.CanUndo);
  AssertTrue(Msg + ': redo', FDocument.Redo);
end;

procedure TTestSelectionEdits.TestNudgeMovesPointsAndKeepsSelection;
var
  Edit: TSelectionEdit;
begin
  Edit := NudgeSelection(FDocument, [FA, FB], Vec2(1, 0));
  AssertNear('A moved', 1, PointX(FA));
  AssertNear('B moved', 101, PointX(FB));
  AssertFalse('selection stays', Edit.Reselect);
  AssertEquals('', Edit.Message);
  AssertOneStep('nudge', Edit, rsSelectionNudge);
end;

procedure TTestSelectionEdits.TestNudgesMerge;
begin
  NudgeSelection(FDocument, [FA], Vec2(1, 0));
  NudgeSelection(FDocument, [FA], Vec2(1, 0));
  AssertNear('moved twice', 2, PointX(FA));
  AssertTrue(FDocument.Undo);
  AssertFalse('a run of nudges is one step', FDocument.CanUndo);
  AssertNear('back at the start', 0, PointX(FA));
end;

procedure TTestSelectionEdits.TestNudgeMovesOffsetPointOnce;
var
  Offset: string;
begin
  Offset := Pattern.AddOffsetPoint('F', FA, omCartesian, '20', '30').Key;
  Pattern.Evaluate;
  AssertTrue(NudgeSelection(FDocument, [FA, Offset], Vec2(1, 0)).Done);
  AssertNear('A moved', 1, PointX(FA));
  AssertNear('F moved with A, once', 21, PointX(Offset));
  // Selected the other way round
  AssertTrue(NudgeSelection(FDocument, [Offset, FA], Vec2(1, 0)).Done);
  AssertNear('A moved again', 2, PointX(FA));
  AssertNear('F moved once again', 22, PointX(Offset));
end;

procedure TTestSelectionEdits.TestNudgeMovesEdges;
begin
  AssertTrue('an edge', NudgeSelection(FDocument, [FAB], Vec2(1, 0)).Done);
  AssertNear('its start', 1, PointX(FA));
  AssertNear('its end', 101, PointX(FB));
  AssertNear('not the others', 100, PointX(FC));
  AssertTrue(FDocument.Undo);
  AssertRefused('only a piece', NudgeSelection(FDocument, [FPiece], Vec2(1, 0)), '');
  AssertRefused('nothing', NudgeSelection(FDocument, [], Vec2(1, 0)), '');
end;

procedure TTestSelectionEdits.TestNudgeRefusedPointSaysWhy;
var
  Mid: string;
  Edit: TSelectionEdit;
begin
  // Placed by a formula, so it cannot be dragged
  Mid := Pattern.AddAlongEdgePoint('M', FAB, False, amRatio, '0.25 + 0.25').Key;
  Pattern.Evaluate;
  Edit := NudgeSelection(FDocument, [FA, Mid], Vec2(1, 0));
  AssertFalse(Edit.Done);
  AssertTrue('names it', Pos('M ', Edit.Message) = 1);
  AssertNear('A put back', 0, PointX(FA));
  AssertFalse(FDocument.ChangeOpen);
  AssertFalse(FDocument.CanUndo);
end;

procedure TTestSelectionEdits.TestDeleteClearsSelection;
var
  Edit: TSelectionEdit;
begin
  Edit := DeleteSelection(FDocument, [FE], rsSelectionDelete);
  AssertNull('deleted', Pattern.FindNode(FE));
  AssertTrue(Edit.Reselect);
  AssertEquals('nothing selected', 0, Length(Edit.Selection));
  AssertOneStep('delete', Edit, rsSelectionDelete);
end;

// A repeat is picked by its points, so deleting one of them deletes it
procedure TTestSelectionEdits.TestDeleteRepeatPointTakesRepeat;
var
  Edit: TSelectionEdit;
  Added: TRepeatObject;
  Key: string;
begin
  Added := Pattern.AddRepeatBetween('R', FA, FC, '3', False);
  AssertNotNull(Pattern.LastError, Added);
  Key := Added.Key;
  Pattern.Evaluate;
  Edit := DeleteSelection(FDocument, [Added.Item(2).Key], rsSelectionDelete);
  AssertTrue(Edit.Message, Edit.Done);
  AssertNull('the repeat deleted', Pattern.FindNode(Key));
  AssertOneStep('delete', Edit, rsSelectionDelete);
end;

procedure TTestSelectionEdits.TestDeleteRefusedWhenUsed;
var
  Edit: TSelectionEdit;
begin
  Edit := DeleteSelection(FDocument, [FE, FA], rsSelectionDelete);
  AssertFalse(Edit.Done);
  AssertTrue('says why', Edit.Message <> '');
  AssertNotNull('E put back', Pattern.FindNode(FE));
  AssertFalse(FDocument.ChangeOpen);
  AssertFalse(FDocument.CanUndo);
end;

procedure TTestSelectionEdits.TestInsertNode;
var
  Edit: TSelectionEdit;
  Curve, First, Second: string;
begin
  Curve := Pattern.AddCurve(FA, FB, '50', '40', '130', '40').Key;
  First := Pattern.AddFreePoint('N', '30', '-30').Key;
  Second := Pattern.AddFreePoint('O', '70', '-30').Key;
  Pattern.Evaluate;
  Edit := InsertNodeSelection(FDocument, [Curve, First, Second]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals(Curve, Edit.Selection[0]);
  AssertEquals('in their order along it', First, TCurvePathObject(Pattern.FindNode(Curve)).NodeKeys[1]);
  AssertEquals(Second, TCurvePathObject(Pattern.FindNode(Curve)).NodeKeys[2]);
  AssertOneStep('insert', Edit, rsSelectionInsertNode);
end;

procedure TTestSelectionEdits.TestInsertNodeNeedsCurveAndPoint;
begin
  AssertRefused('nothing', InsertNodeSelection(FDocument, []), rsSelectionPickCurveAndPoint);
  AssertRefused('no point', InsertNodeSelection(FDocument, [FAB]), rsSelectionPickCurveAndPoint);
  AssertRefused('two edges', InsertNodeSelection(FDocument, [FAB, FBC, FE]), rsSelectionPickCurveAndPoint);
  AssertRefused('a piece', RemoveNodeSelection(FDocument, [FPiece, FE]), rsSelectionPickCurveAndPoint);
  AssertRefused('a line', InsertNodeSelection(FDocument, [FAB, FE]), Format(rsNodeNotACurve, ['Line_A_B']));
  AssertFalse(FDocument.ChangeOpen);
end;

procedure TTestSelectionEdits.TestRemoveNode;
var
  Edit: TSelectionEdit;
  Path: string;
begin
  Path := Pattern.AddCurvePath([FA, FE, FC], ['50', '330', '260'], ['', '30', '25'], ['40', '20', '']).Key;
  Pattern.Evaluate;
  AssertRefused('an end', RemoveNodeSelection(FDocument, [Path, FA]), Format(rsNodeNotInner, ['A', 'Path_A_C']));
  Edit := RemoveNodeSelection(FDocument, [FE, Path]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals(2, Length(TCurvePathObject(Pattern.FindNode(Path)).NodeKeys));
  AssertNotNull(Pattern.FindNode(FE));
  AssertOneStep('remove', Edit, rsSelectionRemoveNode);
end;

procedure TTestSelectionEdits.TestCornerNode;
var
  Edit: TSelectionEdit;
  Path: string;
begin
  Path := Pattern.AddCurvePath([FA, FE, FC], ['50', '330', '260'], ['', '30', '25'], ['40', '20', '']).Key;
  Pattern.Evaluate;
  AssertRefused('an end', CornerNodeSelection(FDocument, [Path, FA], True), Format(rsNodeNotInner, ['A', 'Path_A_C']));
  AssertRefused('smooth already', CornerNodeSelection(FDocument, [Path, FE], False), Format(rsNodeAlreadySmooth, ['E', 'Path_A_C']));
  Edit := RunSelectionCommand(FDocument, [FE, Path], scCornerNode, erConstruction);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals(Path, Edit.Selection[0]);
  AssertTrue('a corner', TCurvePathObject(Pattern.FindNode(Path)).IsCorner(1));
  AssertOneStep('corner', Edit, rsSelectionCornerNode);
  Edit := RunSelectionCommand(FDocument, [Path, FE], scSmoothNode, erConstruction);
  AssertTrue(Edit.Message, Edit.Done);
  AssertFalse('smooth', TCurvePathObject(Pattern.FindNode(Path)).IsCorner(1));
  AssertTrue('undo', FDocument.Undo);
  AssertTrue('a corner again', TCurvePathObject(Pattern.FindNode(Path)).IsCorner(1));
end;

procedure TTestSelectionEdits.TestSplitAtPlace;
var
  Edit: TSelectionEdit;
  First, Second: TEdgeObject;
  Point: TPointObject;
begin
  Edit := EditEdgeAtPlace(FDocument, FAB, Vec2(30, 2));
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals('both parts selected', 2, Length(Edit.Selection));
  First := TEdgeObject(Pattern.FindNode(Edit.Selection[0]));
  Second := TEdgeObject(Pattern.FindNode(Edit.Selection[1]));
  AssertTrue('parts', (First is TSplitPart) and (Second is TSplitPart));
  AssertEquals('to the place nearest', 30, First.Length, DEFAULT_TOLERANCE);
  AssertEquals(70, Second.Length, DEFAULT_TOLERANCE);
  Point := TPointObject(Pattern.FindNode(First.EndKey));
  AssertTrue('a point along the line', Point is TAlongEdgePoint);
  AssertEquals('30', Pattern.FormulaText(Point, 'value'));
  AssertOneStep('split', Edit, rsSelectionSplit);
  Edit := SplitAtPlace(FDocument, FBC, Vec2(100, 0));
  AssertFalse('at an end', Edit.Done);
  AssertEquals(Format(rsSelectionSplitNearEnd, ['Line_B_C']), Edit.Message);
  AssertFalse(FDocument.ChangeOpen);
end;

procedure TTestSelectionEdits.TestReplaceInOutline;
var
  Edit: TSelectionEdit;
  Upper, Lower: string;
begin
  Upper := Pattern.AddLine(FA, FE).Key;
  Lower := Pattern.AddLine(FE, FB).Key;
  Pattern.Evaluate;
  Edit := RunSelectionCommand(FDocument, [Lower, FPiece, Upper], scReplaceInOutline, erConstruction);
  AssertTrue(Edit.Message, Edit.Done);
  AssertFalse('the selection stays', Edit.Reselect);
  AssertEquals(Format(rsSelectionReplaced, ['Line_A_B', Piece.DisplayName]), Edit.Message);
  AssertTrue('in the outline', (Piece.PathIndexOf(Upper) >= 0) and (Piece.PathIndexOf(Lower) >= 0));
  AssertEquals(-1, Piece.PathIndexOf(FAB));
  AssertTrue('a guide now', Edge(FAB).Role = erConstruction);
  AssertOneStep('replace', Edit, rsSelectionReplaceInOutline);
end;

procedure TTestSelectionEdits.TestReplaceOtherWay;
var
  Edit: TSelectionEdit;
  Upper, Lower: string;
begin
  Upper := Pattern.AddLine(FA, FE).Key;
  Lower := Pattern.AddLine(FE, FB).Key;
  Pattern.Evaluate;
  Edit := RunSelectionCommand(FDocument, [FPiece, Upper, Lower], scReplaceOtherWay, erConstruction);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals('the other three went', 3, Length(Piece.Path));
  AssertTrue(Piece.PathIndexOf(FAB) >= 0);
end;

procedure TTestSelectionEdits.TestReplaceInOutlineNeedsPieceAndEdges;
var
  Upper: string;
begin
  Upper := Pattern.AddLine(FA, FE).Key;
  Pattern.Evaluate;
  AssertRefused('no piece', ReplaceOutlineSelection(FDocument, [Upper], False), rsSelectionPickPieceAndNewEdges);
  AssertRefused('no edge', ReplaceOutlineSelection(FDocument, [FPiece], False), rsSelectionPickPieceAndNewEdges);
  AssertRefused('a point too', ReplaceOutlineSelection(FDocument, [FPiece, Upper, FA], False), rsSelectionPickPieceAndNewEdges);
  AssertRefused('ends inside', ReplaceOutlineSelection(FDocument, [FPiece, Upper], False),
    Format(rsReplaceOffCorner, ['Line_A_E', Piece.DisplayName]));
end;

// Either way round from A to C is 200 long, and the diagonal 141: of the
// notches 90 along its edges, the diagonal has room for the nearer
procedure TTestSelectionEdits.TestReplaceInOutlineSaysWhatWasDropped;
var
  Edit: TSelectionEdit;
  Diagonal, EdgeKey: string;
  Index: integer;
  Said: boolean;
begin
  for EdgeKey in TStringArray.Create(FAB, FBC, FCD, FDA) do
    AssertTrue(Pattern.LastError, Pattern.AddEdgeNotch(Piece, EdgeKey, '90'));
  Diagonal := Pattern.AddLine(FA, FC).Key;
  Pattern.Evaluate;
  Edit := ReplaceOutlineSelection(FDocument, [FPiece, Diagonal], False);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals('one taken off', 3, Length(Piece.Notches));
  Said := False;
  for Index := 1 to 4 do
    Said := Said or Edit.Message.StartsWith(Format(rsReplaceNotchDropped, [Index]) + '. ');
  AssertTrue(Edit.Message, Said);
end;

procedure TTestSelectionEdits.TestInsertNodeAtPlace;
var
  Edit: TSelectionEdit;
  Curve: string;
begin
  Curve := Pattern.AddCurve(FA, FB, '50', '40', '130', '40').Key;
  Pattern.Evaluate;
  Edit := InsertNodeAtPlace(FDocument, FAB, Vec2(50, 0));
  AssertFalse('a line has none', Edit.Done);
  AssertEquals('', Edit.Message);
  AssertTrue('a line is split', EditsAtPlace(Pattern, FAB));
  AssertFalse('a piece is not', EditsAtPlace(Pattern, FPiece));
  Edit := InsertNodeAtPlace(FDocument, Curve, Vec2(50, -20));
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue(HasNodes(Pattern, Curve));
  AssertEquals(3, Length(TCurvePathObject(Pattern.FindNode(Curve)).NodeKeys));
  AssertOneStep('insert', Edit, rsSelectionInsertNode);
end;

procedure TTestSelectionEdits.TestDeleteDetaches;
var
  Edit: TSelectionEdit;
  User: string;
begin
  User := Pattern.AddOffsetPoint('U', FE, omCartesian, '5', '0').Key;
  Pattern.Evaluate;
  Edit := DeleteSelection(FDocument, [FE], rsSelectionDelete, iuDetach);
  AssertTrue(Edit.Message, Edit.Done);
  AssertNull(Pattern.FindNode(FE));
  AssertTrue(Pattern.FindNode(User) is TFreePoint);
  AssertOneStep('delete', Edit, rsSelectionDelete);
  // Refused, changing nothing, for the piece's outline
  Edit := DeleteSelection(FDocument, [FA], rsSelectionDelete, iuDetach);
  AssertFalse(Edit.Done);
  AssertTrue(Edit.Message, Pos('Front', Edit.Message) = 1);
  AssertFalse(FDocument.ChangeOpen);
end;

procedure TTestSelectionEdits.TestDeleteTakesUsers;
var
  Edit: TSelectionEdit;
begin
  Edit := DeleteSelection(FDocument, [FA], rsSelectionDelete, iuDelete);
  AssertTrue(Edit.Message, Edit.Done);
  AssertNull(Pattern.FindNode(FPiece));
  AssertNull(Pattern.FindNode(FAB));
  AssertNotNull(Pattern.FindNode(FBC));
  AssertOneStep('delete', Edit, rsSelectionDelete);
end;

procedure TTestSelectionEdits.TestDeleteChoice;
var
  Choice: TDeleteChoice;
begin
  AssertFalse('nothing uses it', DeleteChoice(Pattern, [FE]).InUse);
  AssertFalse('nothing selected', DeleteChoice(Pattern, nil).InUse);
  AssertFalse('gone', DeleteChoice(Pattern, ['999']).InUse);
  Choice := DeleteChoice(Pattern, [FAB]);
  AssertTrue(Choice.InUse);
  AssertEquals(Format(rsDeleteQuestion, ['Line_A_B']), Choice.Question);
  AssertEquals(Format(rsDeleteAlso, ['Front']), Choice.DeleteAll.Text);
  AssertEquals('', Choice.DeleteAll.Refusal);
  AssertEquals(Format(rsDeleteOutline, ['Front', 'Line_A_B']), Choice.Detach.Refusal);
  Pattern.AddOffsetPoint('U', FE, omCartesian, '5', '0');
  Pattern.Evaluate;
  Choice := DeleteChoice(Pattern, [FE]);
  AssertEquals(Format(rsDeleteAlso, ['U']), Choice.DeleteAll.Text);
  AssertEquals(Format(rsDeleteKeeps, ['U']), Choice.Detach.Text);
end;

procedure TTestSelectionEdits.TestDeleteChoiceCountsTheRest;
var
  Index: integer;
begin
  for Index := 1 to 12 do
    Pattern.AddOffsetPoint('U' + IntToStr(Index), FE, omCartesian, '5', '0');
  Pattern.Evaluate;
  AssertEquals(Format(rsDeleteKeeps, [Format(rsDeleteMore, ['U1, U2, U3, U4, U5, U6, U7, U8, U9, U10', 2])]),
    DeleteChoice(Pattern, [FE]).Detach.Text);
end;

procedure TTestSelectionEdits.TestCutInUseSaysDelete;
var
  Copied: TFragmentCopy;
  Edit: TSelectionEdit;
begin
  Edit := CutSelection(FDocument, [FA], Copied);
  AssertFalse(Edit.Done);
  AssertTrue(Edit.Message, Pos(rsSelectionDelete, Edit.Message) > 0);
  AssertEquals('', Copied.Text);
  AssertFalse(FDocument.CanUndo);
end;

procedure TTestSelectionEdits.TestDeleteNothingSelected;
begin
  AssertRefused('nothing', DeleteSelection(FDocument, [], rsSelectionDelete), '');
end;

procedure TTestSelectionEdits.TestCopyLeavesOutPiece;
var
  Copied: TFragmentCopy;
  Edit: TSelectionEdit;
begin
  Edit := CopySelection(FDocument, [FE, FPiece], Copied);
  AssertTrue(Edit.Done);
  AssertTrue(Copied.Text <> '');
  AssertEquals(Format(rsSelectionCopiedLeftOut, ['E', 'Front']), Edit.Message);
  AssertFalse('a copy changes nothing', FDocument.CanUndo);
end;

procedure TTestSelectionEdits.TestCopyNothingCopyable;
var
  Copied: TFragmentCopy;
begin
  AssertRefused('piece only', CopySelection(FDocument, [FPiece], Copied), Format(rsSelectionCannotCopy, ['Front']));
  AssertEquals('', Copied.Text);
end;

procedure TTestSelectionEdits.TestCopyNothingSelected;
var
  Copied: TFragmentCopy;
begin
  AssertRefused('nothing', CopySelection(FDocument, [], Copied), rsSelectionPickToCopy);
end;

procedure TTestSelectionEdits.TestCutRefusedWhenSomethingLeftOut;
var
  Copied: TFragmentCopy;
begin
  AssertRefused('with piece', CutSelection(FDocument, [FE, FPiece], Copied), Format(rsSelectionCannotCut, ['Front']));
  AssertEquals('nothing to paste', '', Copied.Text);
  AssertNotNull('E kept', Pattern.FindNode(FE));
end;

procedure TTestSelectionEdits.TestCutCopiesAndDeletes;
var
  Copied: TFragmentCopy;
  Edit: TSelectionEdit;
begin
  Edit := CutSelection(FDocument, [FE], Copied);
  AssertTrue(Copied.Text <> '');
  AssertNull('deleted', Pattern.FindNode(FE));
  AssertEquals(Format(rsSelectionCutDone, ['E']), Edit.Message);
  AssertOneStep('cut', Edit, rsSelectionCut);
end;

procedure TTestSelectionEdits.TestPasteSelectsCopies;
var
  Copied: TFragmentCopy;
  Edit: TSelectionEdit;
begin
  CopySelection(FDocument, [FE], Copied);
  Edit := PasteFragmentText(FDocument, Copied.Text);
  AssertTrue(Edit.Reselect);
  AssertEquals(1, Length(Edit.Selection));
  AssertTrue('a new copy', Edit.Selection[0] <> FE);
  AssertEquals(Format(rsSelectionPastedRenamed, ['E2', 'E → E2']), Edit.Message);
  AssertOneStep('paste', Edit, rsSelectionPaste);
end;

procedure TTestSelectionEdits.TestSplitSelectsParts;
var
  Mid: string;
  Edit: TSelectionEdit;
begin
  Mid := Pattern.AddAlongEdgePoint('M', FAB, False, amRatio, '0.5').Key;
  Pattern.Evaluate;
  Edit := SplitSelection(FDocument, [FAB, Mid]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals('both parts selected', 2, Length(Edit.Selection));
  AssertTrue(Pattern.FindNode(Edit.Selection[0]) is TSplitPart);
  AssertOneStep('split', Edit, rsSelectionSplit);
end;

procedure TTestSelectionEdits.TestSplitNeedsEdgeAndPoint;
var
  Edit: TSelectionEdit;
begin
  Edit := SplitSelection(FDocument, [FE]);
  AssertFalse(Edit.Done);
  AssertTrue('says why', Edit.Message <> '');
  AssertFalse(FDocument.CanUndo);
end;

procedure TTestSelectionEdits.TestArcAboutPoint;
var
  Edit: TSelectionEdit;
begin
  Edit := AddArcAtSelection(FDocument, [FE], erStitch);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue(Pattern.FindNode(Edit.Selection[0]) is TArcObject);
  AssertTrue('takes the drawing role', Edge(Edit.Selection[0]).Role = erStitch);
  AssertOneStep('arc', Edit, rsSelectionAddArc);
end;

procedure TTestSelectionEdits.TestArcNeedsOnePoint;
begin
  AssertRefused('two points', AddArcAtSelection(FDocument, [FA, FB], erConstruction), rsSelectionPickCentre);
  AssertRefused('an edge', AddArcAtSelection(FDocument, [FAB], erConstruction), rsSelectionPickCentre);
end;

procedure TTestSelectionEdits.TestOffsetEdge;
var
  Edit: TSelectionEdit;
begin
  Edit := OffsetSelection(FDocument, [FAB], osLeft);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue(Pattern.FindNode(Edit.Selection[0]) is TOffsetEdge);
  AssertTrue(Edge(Edit.Selection[0]).Role = erConstruction);
  AssertOneStep('offset', Edit, rsSelectionAddOffset);
end;

procedure TTestSelectionEdits.TestOffsetNeedsOnlyEdges;
begin
  AssertRefused('edge and point', OffsetSelection(FDocument, [FAB, FE], osLeft), rsSelectionPickEdgeToOffset);
  AssertRefused('nothing', OffsetSelection(FDocument, [], osLeft), rsSelectionPickEdgeToOffset);
end;

procedure TTestSelectionEdits.TestOffsetInsidePieceIsStitch;
var
  Edit: TSelectionEdit;
begin
  Edit := OffsetSelectionInPiece(FDocument, [FPiece, FAB], True);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue(Edge(Edit.Selection[0]).Role = erStitch);
  AssertOneStep('offset inside', Edit, rsSelectionAddOffset);
end;

procedure TTestSelectionEdits.TestOffsetInPieceNeedsPiece;
begin
  AssertRefused('no piece', OffsetSelectionInPiece(FDocument, [FAB], True), rsSelectionPickPieceEdges);
  AssertRefused('a point too', OffsetSelectionInPiece(FDocument, [FPiece, FAB, FE], True), rsSelectionPickPieceEdges);
end;

procedure TTestSelectionEdits.TestConvertKeepsSelection;
var
  Edit: TSelectionEdit;
begin
  Edit := ConvertSelection(FDocument, [FAB, FE], True);
  AssertTrue(Edit.Message, Edit.Done);
  AssertFalse('selection stays', Edit.Reselect);
  AssertTrue('same ID, now a curve', Pattern.FindNode(FAB) is TCurveObject);
  AssertOneStep('convert', Edit, rsSelectionConvertToCurve);
end;

procedure TTestSelectionEdits.TestConvertNeedsEdges;
begin
  AssertRefused('a point', ConvertSelection(FDocument, [FE], False), rsSelectionPickEdgesToConvert);
end;

procedure TTestSelectionEdits.TestConvertPointKeepsSelection;
var
  Edit: TSelectionEdit;
begin
  // E is on the diagonal from A to C, so it stays put
  Edit := ConvertPointSelection(FDocument, [FE, FA, FC], pcBetween);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue('same ID, now between points', Pattern.FindNode(FE) is TBetweenPoint);
  AssertEquals('the point stays selected', 1, Length(Edit.Selection));
  AssertEquals(FE, Edit.Selection[0]);
  AssertEquals(Format(rsSelectionPointConverted, ['E', PointConversionName(pcBetween)]), Edit.Message);
  AssertOneStep('convert point', Edit, rsSelectionConvertPoint);
end;

procedure TTestSelectionEdits.TestConvertPointSaysMovedAndFormulasReplaced;
var
  Near: string;
  Edit: TSelectionEdit;
begin
  // 3 mm below AB, by a formula
  Near := Pattern.AddFreePoint('F', '50', '1+2').Key;
  Pattern.Evaluate;
  Edit := ConvertPointSelection(FDocument, [Near, FAB], pcAlongEdge);
  AssertTrue(Edit.Message, Edit.Done);
  AssertNear('onto AB', 0, TPointObject(Pattern.FindNode(Near)).Position.Y);
  AssertEquals(Format(rsSelectionFormulasReplaced, [Format(rsSelectionPointMoved,
    [Format(rsSelectionPointConverted, ['F', PointConversionName(pcAlongEdge)]), LengthWithUnit(3, Pattern.Units)])]), Edit.Message);
end;

procedure TTestSelectionEdits.TestConvertPointNeedsPointFirst;
begin
  AssertRefused('nothing', ConvertPointSelection(FDocument, [], pcFree), rsSelectionPickPointToConvert);
  AssertRefused('an edge first', ConvertPointSelection(FDocument, [FAB, FE], pcAlongEdge), rsSelectionPickPointToConvert);
end;

procedure TTestSelectionEdits.TestConvertPointRefusedSaysWhy;
var
  Edit: TSelectionEdit;
begin
  Edit := ConvertPointSelection(FDocument, [FE, FAB], pcIntersect);
  AssertFalse('needs two edges', Edit.Done);
  AssertTrue('the pattern says why: ' + Edit.Message, Pos('E', Edit.Message) > 0);
  AssertFalse('nothing to undo', FDocument.CanUndo);
  AssertTrue('still free', Pattern.FindNode(FE) is TFreePoint);
end;

procedure TTestSelectionEdits.TestConvertLockedPointRefused;
var
  Edit: TSelectionEdit;
begin
  AssertTrue(Pattern.SetLocked(Pattern.FindNode(FE), True));
  Edit := ConvertPointSelection(FDocument, [FE, FA, FC], pcBetween);
  AssertFalse('locked', Edit.Done);
  AssertTrue('says why', Edit.Message <> '');
  AssertTrue('still free', Pattern.FindNode(FE) is TFreePoint);
  AssertFalse('nothing to undo', FDocument.CanUndo);
end;

procedure TTestSelectionEdits.TestMergeSelectsKept;
var
  Other: string;
  Edit: TSelectionEdit;
begin
  Other := Pattern.AddFreePoint('F', '60', '50').Key;
  Pattern.Evaluate;
  Edit := MergeSelection(FDocument, [FE, Other, FAB]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals(1, Length(Edit.Selection));
  AssertEquals('edges are not merged', Format(rsSelectionMerged, [2, 'E']), Edit.Message);
  AssertOneStep('merge', Edit, rsSelectionMergePoints);
end;

procedure TTestSelectionEdits.TestBreakNeedsOnePoint;
begin
  AssertRefused('two points', BreakSelection(FDocument, [FA, FB]), rsSelectionPickPointToBreak);
  AssertRefused('an edge', BreakSelection(FDocument, [FAB]), rsSelectionPickPointToBreak);
end;

procedure TTestSelectionEdits.TestRoundCorner;
var
  Corner, First, Second: string;
  Edit: TSelectionEdit;
begin
  Corner := Pattern.AddFreePoint('H', '300', '0').Key;
  First := Pattern.AddLine(Pattern.AddFreePoint('G', '200', '0').Key, Corner).Key;
  Second := Pattern.AddLine(Corner, Pattern.AddFreePoint('I', '300', '100').Key).Key;
  Pattern.Evaluate;
  Edit := RoundSelectedCorner(FDocument, [First, Second]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue(Pattern.FindNode(Edit.Selection[0]) is TCornerArc);
  AssertOneStep('round', Edit, rsSelectionRoundCorner);
end;

// The pattern's own refusal comes back as the message
// A piece's fold has to stay one straight edge
procedure TTestSelectionEdits.TestRoundCornerRefusedSaysWhy;
var
  Edit: TSelectionEdit;
begin
  AssertTrue(Pattern.LastError, Pattern.SetFoldEdge(Piece, FBC));
  Edit := RoundSelectedCorner(FDocument, [FAB, FBC]);
  AssertFalse(Edit.Done);
  AssertTrue('names the piece', Pos('Front', Edit.Message) > 0);
  AssertFalse(FDocument.ChangeOpen);
  AssertFalse(FDocument.CanUndo);
end;

// Rounding a piece's corner rounds the piece, in one step that undoes whole
procedure TTestSelectionEdits.TestRoundCornerOfPieceIsOneStep;
var
  Edit: TSelectionEdit;
begin
  Edit := RoundSelectedCorner(FDocument, [FAB, FBC]);
  AssertTrue(Edit.Message, Edit.Done);
  Pattern.Evaluate;
  AssertEquals('four lines and the arc', 5, Length(Piece.Path));
  AssertTrue(Piece.Message, Piece.State = esValid);
  AssertTrue(FDocument.CanUndo);
  FDocument.Undo;
  Pattern.Evaluate;
  AssertEquals('back to the sharp corner', 4, Length(Piece.Path));
  AssertEquals(10000, Piece.Area, FINE_TOLERANCE);
end;

procedure TTestSelectionEdits.TestRoundCornerNeedsTwoEdges;
begin
  AssertRefused('one edge', RoundSelectedCorner(FDocument, [FAB]), rsSelectionPickCornerEdges);
  AssertRefused('edge and point', RoundSelectedCorner(FDocument, [FAB, FB]), rsSelectionPickCornerEdges);
end;

// The repeat's first point is selected, where its count is edited
procedure TTestSelectionEdits.TestRepeatBetweenPoints;
var
  Edit: TSelectionEdit;
  Item: TRepeatPoint;
  Added: TRepeatObject;
begin
  Edit := AddRepeatAtSelection(FDocument, [FA, FPiece, FC]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue('reselects', Edit.Reselect);
  AssertEquals(1, Length(Edit.Selection));
  Item := Pattern.FindNode(Edit.Selection[0]) as TRepeatPoint;
  Added := Item.Source;
  AssertEquals('first point', 1, Item.Index);
  AssertEquals('between A and C', FA, Added.FirstPoint);
  AssertEquals(FC, Added.LastPoint);
  AssertEquals('three points to start with', 3, Added.Count);
  AssertTrue('ends have their own points', Added.IncludeEnds);
  AssertEquals(Format(rsSelectionRepeatAdded, [Added.DisplayName]), Edit.Message);
  AssertOneStep('repeat', Edit, rsSelectionAddRepeat);
end;

procedure TTestSelectionEdits.TestRepeatAlongEdge;
var
  Edit: TSelectionEdit;
begin
  Edit := AddRepeatAtSelection(FDocument, [FAB]);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals('along AB', FAB, (Pattern.FindNode(Edit.Selection[0]) as TRepeatPoint).Source.Edge);
  AssertOneStep('repeat', Edit, rsSelectionAddRepeat);
end;

// A repeat's own point can be an end, and is given an ID for it
procedure TTestSelectionEdits.TestRepeatFromRepeatPoint;
var
  First, Second: TSelectionEdit;
  Middle: string;
begin
  First := AddRepeatAtSelection(FDocument, [FA, FB]);
  AssertTrue(First.Message, First.Done);
  Middle := TRepeatPoint(Pattern.FindNode(First.Selection[0])).Source.Item(2).Key;
  Second := AddRepeatAtSelection(FDocument, [Middle, FE]);
  AssertTrue(Second.Message, Second.Done);
  AssertTrue('the middle point is used', not TRepeatPoint(Pattern.FindNode(TRepeatPoint(Pattern.FindNode(First.Selection[0])).Source.Item(2).Key)).IsVirtual);
  AssertNear('starts at the middle of AB', 50, TRepeatPoint(Pattern.FindNode(Second.Selection[0])).Position.X);
  FDocument.Undo;
  AssertTrue('undo frees the ID again', TRepeatPoint(Pattern.FindNode(First.Selection[0])).Source.Item(2).IsVirtual);
end;

procedure TTestSelectionEdits.TestRepeatNeedsTwoPointsOrOneEdge;
begin
  AssertRefused('one point', AddRepeatAtSelection(FDocument, [FA]), rsSelectionPickRepeat);
  AssertRefused('three points', AddRepeatAtSelection(FDocument, [FA, FB, FC]), rsSelectionPickRepeat);
  AssertRefused('two edges', AddRepeatAtSelection(FDocument, [FAB, FBC]), rsSelectionPickRepeat);
  AssertRefused('points and an edge', AddRepeatAtSelection(FDocument, [FA, FC, FAB]), rsSelectionPickRepeat);
  AssertRefused('only a piece', AddRepeatAtSelection(FDocument, [FPiece]), rsSelectionPickRepeat);
end;

procedure TTestSelectionEdits.TestMarkPoint;
var
  Edit: TSelectionEdit;
begin
  // A marked point needs a marker
  AssertTrue(Pattern.SetMarker(FE, pmButton));
  Edit := MarkSelection(FDocument, [FPiece, FE], mkLine);
  AssertTrue(Edit.Message, Edit.Done);
  AssertFalse('selection stays', Edit.Reselect);
  AssertEquals(1, Length(Piece.Markings));
  AssertEquals(FE, Piece.Markings[0].PointKey);
  AssertOneStep('mark', Edit, rsSelectionAddMarking);
end;

procedure TTestSelectionEdits.TestMarkNeedsPieceAndTarget;
begin
  AssertRefused('no piece', MarkSelection(FDocument, [FE], mkLine), rsSelectionPickLine);
  AssertRefused('a point is no edge', MarkSelection(FDocument, [FPiece, FE], mkStitchHoles), rsSelectionPickMarkingEdge);
  AssertRefused('three objects', MarkSelection(FDocument, [FPiece, FAB, FE], mkStitchHoles), rsSelectionPickMarkingEdge);
end;

procedure TTestSelectionEdits.TestMarkHoles;
var
  Edit: TSelectionEdit;
begin
  Edit := MarkSelection(FDocument, [FE, FAB], mkPoint);
  AssertTrue(Edit.Message, Edit.Done);
  AssertTrue(TPointObject(Pattern.FindNode(FE)).Marker = pmHole);
  AssertOneStep('holes', Edit, rsSelectionAddMarking);
end;

procedure TTestSelectionEdits.TestMarkHolesNeedsPoints;
begin
  AssertRefused('an edge', MarkSelection(FDocument, [FAB], mkPoint), rsSelectionPickHole);
  MarkSelection(FDocument, [FE], mkPoint);
  AssertEquals('already a hole', rsSelectionPickHole, MarkSelection(FDocument, [FE], mkPoint).Message);
end;

procedure TTestSelectionEdits.TestUnmark;
var
  Edit: TSelectionEdit;
begin
  AssertTrue(Pattern.SetMarker(FE, pmButton));
  AssertTrue(MarkSelection(FDocument, [FPiece, FE], mkLine).Done);
  Edit := UnmarkSelection(FDocument, [FE, FPiece]);
  AssertTrue(Edit.Done);
  AssertEquals(0, Length(Piece.Markings));
  AssertEquals(rsSelectionRemoveMarking, FDocument.UndoDescription);
end;

procedure TTestSelectionEdits.TestUnmarkNothingMarked;
begin
  AssertRefused('not marked', UnmarkSelection(FDocument, [FPiece, FE]), rsSelectionPickMarkingToRemove);
  AssertRefused('no piece', UnmarkSelection(FDocument, [FE]), rsSelectionPickMarkingToRemove);
end;

procedure TTestSelectionEdits.TestTransformSelectsIt;
var
  Spec: TTransformSpec;
  Edit: TSelectionEdit;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Name := 'Back';
  Spec.Sources := [FE];
  Spec.DX := '10';
  Spec.DY := '0';
  Edit := AddTransform(FDocument, Spec);
  AssertTrue(Edit.Message, Edit.Done);
  AssertEquals(1, Length(Edit.Selection));
  AssertOneStep('transform', Edit, Format(rsSelectionTransform, ['Back']));
end;

procedure TTestSelectionEdits.TestObjectNames;
begin
  AssertEquals('A, B, Front', ObjectNames(Pattern, [FA, FB, 'missing', FPiece]));
end;

// A copy goes to what it follows, a transform to what it copies, and
// nothing in the pattern changes
procedure TTestSelectionEdits.TestGoToSource;
var
  Spec: TTransformSpec;
  Transform: string;
  CopyA, CopyAB: string;
  Index: integer;
  Edit: TSelectionEdit;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Name := 'Back';
  Spec.Sources := [FAB];
  Spec.DX := '200';
  Spec.DY := '0';
  Transform := AddTransform(FDocument, Spec).Selection[0];
  CopyA := '';
  CopyAB := '';
  for Index := 0 to Pattern.ObjectCount - 1 do
    if (Pattern.Objects[Index] is TPointCopy) and (TPointCopy(Pattern.Objects[Index]).Source = FA) then
      CopyA := Pattern.Objects[Index].Key
    else if Pattern.Objects[Index] is TEdgeCopy then
      CopyAB := Pattern.Objects[Index].Key;
  AssertTrue('copies made', (CopyA <> '') and (CopyAB <> ''));

  Edit := GoToSource(FDocument, [CopyA]);
  AssertTrue('a point copy', Edit.Done and Edit.Reselect);
  AssertEquals('its source', FA, string.Join(' ', Edit.Selection));
  AssertEquals('says so', Format(rsSelectionSourceOf, [Pattern.FindNode(CopyA).DisplayName, 'A']), Edit.Message);
  AssertEquals('an edge copy', FAB, string.Join(' ', GoToSource(FDocument, [CopyAB]).Selection));
  AssertEquals('a transform, what it copies with the edge''s ends', string.Join(' ', [FA, FB, FAB]),
    string.Join(' ', GoToSource(FDocument, [Transform]).Selection));
  AssertEquals('others left out, each source once', FA, string.Join(' ', GoToSource(FDocument, [FB, CopyA, CopyA]).Selection));
  Edit := GoToSource(FDocument, [FA, FPiece]);
  AssertFalse('no copy: not done', Edit.Done or Edit.Reselect);
  AssertEquals('no copy: says what to select', rsSelectionPickCopy, Edit.Message);
  AssertFalse('no change left open', FDocument.ChangeOpen);
end;

initialization
  RegisterTest(TTestSelectionEdits);

end.
