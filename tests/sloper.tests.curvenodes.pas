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

// Inserting and removing a curve's nodes, and making them corners.
unit Sloper.Tests.CurveNodes;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Draft, Sloper.Core.Geometry, Sloper.Core.Pattern;

type
  TTestCurveNodes = class(TPatternTestCase)
  private
    FA, FB, FC, FCurve: string;
    function Edge: TEdgeObject;
    function Path: TCurvePathObject;
    procedure UsePath;
    procedure Insert(Position: double);
    function Shape: TVec2Array;
    procedure AssertShape(const Before: TVec2Array; Tolerance: double = DEFAULT_TOLERANCE);
    procedure AssertRefused(const Message: string; Done: TCurvePathObject);
    procedure UseCornerPath;
    procedure Corner(const Key: string; Made: boolean = True);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestInsertInCurveKeepsShape;
    procedure TestInsertInPathKeepsShape;
    procedure TestInsertInInchesKeepsShape;
    procedure TestInsertNamesAndId;
    procedure TestInsertedPointIsOffset;
    procedure TestInsertKeepsFormulas;
    procedure TestCurveEndFormulaTurns;
    procedure TestInsertKeepsPieceAndPoints;
    procedure TestInsertTooNear;
    procedure TestInsertThroughPoint;
    procedure TestInsertThroughNode;
    procedure TestInsertThroughReader;
    procedure TestInsertPastEnd;
    procedure TestInsertRepeatPoint;
    procedure TestInsertNotACurve;
    procedure TestInsertLocked;
    procedure TestInsertCopy;
    procedure TestRemoveUndoesInsert;
    procedure TestRemoveUndoesInsertOfFormulas;
    procedure TestRemoveKeepsPointAndAngles;
    procedure TestRemoveSeveral;
    procedure TestRemoveEndRefused;
    procedure TestRemoveLeavesPairRefused;
    procedure TestRemoveFromCurveRefused;
    procedure TestRemoveZeroHandles;
    procedure TestDetachKeepsPath;
    procedure TestDetachEndTakesPath;
    procedure TestDetachFreezesFormulas;
    procedure TestDeleteAllTakesPath;
    procedure TestFormulasFollowInsert;
    procedure TestFormulasFollowRemove;
    procedure TestManyNodesRenumber;
    procedure TestDetachKeepsReadValue;
    procedure TestSavesAndLoads;
    procedure TestCornerKeepsShape;
    procedure TestCornerTurnsOneSide;
    procedure TestSmoothTurnsSideBefore;
    procedure TestCornerRefusals;
    procedure TestCornerFormulasRead;
    procedure TestCornerReaderKeepsValueWhenRemoved;
    procedure TestCornerStaysBesideInsertAndRemove;
    procedure TestExtendKeepsCorner;
    procedure TestCornerHandleTurnsAlone;
    procedure TestCornerSavesAndLoads;
    procedure TestCornerAtEndRefusedOnLoad;
    procedure TestOffsetAtCorner;
    procedure TestAllowanceAtCorner;
  end;

implementation

uses
  SysUtils, Sloper.Core.CurveNodes, Sloper.Core.DeleteInUse, Sloper.Core.Drag, Sloper.Core.EvalTypes, Sloper.Core.PatternFile, Sloper.Core.Piece,
  Sloper.Core.PieceDetect, Sloper.Core.Transform, Sloper.Core.Units;

procedure TTestCurveNodes.SetUp;
begin
  inherited SetUp;
  FA := AddPoint('A', 0, 0).Key;
  FB := AddPoint('B', 100, 20).Key;
  FC := AddPoint('C', 160, 90).Key;
  FCurve := FPattern.AddCurve(FA, FB, '50', '40', '200', '35', erOutline).Key;
  FPattern.Evaluate;
end;

procedure TTestCurveNodes.TearDown;
begin
  inherited TearDown;
end;

function TTestCurveNodes.Edge: TEdgeObject;
begin
  Result := TEdgeObject(FPattern.FindNode(FCurve));
end;

function TTestCurveNodes.Path: TCurvePathObject;
begin
  AssertTrue('a path', Edge is TCurvePathObject);
  Result := TCurvePathObject(Edge);
end;

// A to B to C
procedure TTestCurveNodes.UsePath;
var
  Made: TCurvePathObject;
begin
  Made := FPattern.AddCurvePath([FA, FB, FC], ['50', '330', '260'], ['', '30', '25'], ['40', '20', '']);
  AssertNotNull(FPattern.LastError, Made);
  FCurve := Made.Key;
  FPattern.Evaluate;
end;

procedure TTestCurveNodes.Insert(Position: double);
begin
  AssertNotNull(FPattern.LastError, FPattern.InsertNodeAt(Edge, Position));
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
end;

// Places along the curve, for telling whether it moved
function TTestCurveNodes.Shape: TVec2Array;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, 41);
  for Index := 0 to 40 do
    Result[Index] := Edge.PointAtLength(Edge.Length * Index / 40);
end;

procedure TTestCurveNodes.AssertShape(const Before: TVec2Array; Tolerance: double);
var
  After: TVec2Array;
  Index: integer;
begin
  After := Shape;
  for Index := 0 to High(Before) do
    AssertPointsNear('place ' + IntToStr(Index), Before[Index], After[Index], Tolerance);
end;

procedure TTestCurveNodes.AssertRefused(const Message: string; Done: TCurvePathObject);
begin
  AssertNull('refused', Done);
  AssertEquals(Message, FPattern.LastError);
end;

procedure TTestCurveNodes.TestInsertInCurveKeepsShape;
var
  Before: TVec2Array;
  Position: integer;
begin
  Before := Shape;
  for Position in [40, 70, 20] do
    Insert(Position);
  AssertEquals(5, Length(Path.NodeKeys));
  AssertShape(Before);
end;

// K to L to M, straight, turning down at L, which is a corner
procedure TTestCurveNodes.UseCornerPath;
var
  Made: TCurvePathObject;
begin
  FA := AddPoint('K', 0, 0).Key;
  FB := AddPoint('L', 100, 0).Key;
  FC := AddPoint('M', 100, 100).Key;
  Made := FPattern.AddCurvePath([FA, FB, FC], ['0', '270', '270'], ['', '0', ''], ['', '30', '30'], ['30', '30', ''], erOutline);
  AssertNotNull(FPattern.LastError, Made);
  FCurve := Made.Key;
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
end;

procedure TTestCurveNodes.Corner(const Key: string; Made: boolean);
begin
  AssertNotNull(FPattern.LastError, FPattern.SetCorner(Edge, [Key], Made));
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
end;

procedure TTestCurveNodes.TestInsertInPathKeepsShape;
var
  Before: TVec2Array;
begin
  UsePath;
  Before := Shape;
  Insert(Edge.Length * 0.8);
  AssertEquals(FC, Path.NodeKeys[3]);
  Insert(30);
  AssertEquals(FB, Path.NodeKeys[2]);
  AssertShape(Before);
end;

procedure TTestCurveNodes.TestInsertInInchesKeepsShape;
var
  Before: TVec2Array;
begin
  FPattern.Units := muInch;
  FPattern.Evaluate;
  Before := Shape;
  Insert(Edge.Length / 3);
  AssertShape(Before, LOOSE_TOLERANCE);
end;

procedure TTestCurveNodes.TestInsertNamesAndId;
var
  Key: string;
begin
  Key := FCurve;
  Insert(40);
  AssertEquals(Key, Edge.Key);
  AssertTrue(Edge.Role = erOutline);
  AssertEquals('Path_A_B', Edge.DisplayName);
  AssertTrue(FPattern.Rename(Edge, 'Armhole'));
  Insert(20);
  AssertEquals('Armhole', Edge.DisplayName);
end;

procedure TTestCurveNodes.TestInsertedPointIsOffset;
var
  Place: TVec2;
  Point: TPointObject;
begin
  Place := Edge.PointAtLength(40);
  Insert(40);
  Point := TPointObject(FPattern.FindNode(Path.NodeKeys[1]));
  AssertTrue(Point is TOffsetPoint);
  AssertEquals(FA, TOffsetPoint(Point).Base);
  AssertPointsNear('on the curve', Place, Point.Position);
end;

procedure TTestCurveNodes.TestInsertKeepsFormulas;
var
  Before: TVec2Array;
  Text: string;
begin
  FPattern.AddVariable('w', '80');
  AssertTrue(FPattern.SetFormula(Edge, 'length1', '#w / 2'));
  AssertTrue(FPattern.SetFormula(Edge, 'angle1', '#w - 30'));
  FPattern.Evaluate;
  Before := Shape;
  Insert(40);
  Text := FPattern.FormulaText(Path, 'node1.lengthOut');
  AssertTrue(Text, Pos('(#w / 2) * 0.', Text) = 1);
  AssertEquals('#w - 30', FPattern.FormulaText(Path, 'node1.angle'));
  AssertShape(Before);
  Insert(20);
  Text := FPattern.FormulaText(Path, 'node1.lengthOut');
  AssertTrue('multiplied once: ' + Text, Pos('(#w / 2) * 0.', Text) = 1);
  AssertShape(Before);
end;

procedure TTestCurveNodes.TestCurveEndFormulaTurns;
var
  Before: TVec2Array;
begin
  FPattern.AddVariable('turn', '200');
  AssertTrue(FPattern.SetFormula(Edge, 'angle2', '#turn'));
  FPattern.Evaluate;
  Before := Shape;
  Insert(40);
  AssertEquals('(#turn) + 180', FPattern.FormulaText(Path, 'node3.angle'));
  AssertShape(Before);
end;

procedure TTestCurveNodes.TestInsertKeepsPieceAndPoints;
var
  Pieces: TPiecePath;
  Err, Along: string;
  Piece: TPieceObject;
  Place: TVec2;
begin
  FPattern.AddLine(FB, FC, erOutline);
  FPattern.AddLine(FC, FA, erOutline);
  Along := FPattern.AddAlongEdgePoint('P', FCurve, False, amLength, '60').Key;
  FPattern.Evaluate;
  AssertTrue(Err, DetectPiecePath(FPattern, Vec2(80, 25), Pieces, Err));
  Piece := FPattern.AddPiece('Front', Pieces, '10');
  AssertTrue(FPattern.AddEdgeNotch(Piece, FCurve, '30'));
  FPattern.Evaluate;
  Place := TPointObject(FPattern.FindNode(Along)).Position;
  Insert(40);
  AssertTrue(Piece.Message, Piece.State = esValid);
  AssertEquals(1, Length(Piece.Notches));
  AssertPointsNear('the point stays', Place, TPointObject(FPattern.FindNode(Along)).Position);
end;

procedure TTestCurveNodes.TestInsertTooNear;
begin
  AssertRefused(Format(rsNodeTooNear, [Edge.DisplayName]), FPattern.InsertNodeAt(Edge, 0.2));
  AssertRefused(Format(rsNodeTooNear, [Edge.DisplayName]), FPattern.InsertNodeAt(Edge, Edge.Length));
end;

procedure TTestCurveNodes.TestInsertThroughPoint;
var
  Off, Reader: string;
begin
  Off := AddPoint('D', 50, -40).Key;
  FPattern.Evaluate;
  Reader := FPattern.AddAlongEdgePoint('P', FCurve, False, amRatio, '0.5').Key;
  AssertNotNull(FPattern.LastError, FPattern.InsertNode(Edge, Off));
  FPattern.Evaluate;
  AssertTrue(Path.Message, Path.State = esValid);
  AssertEquals(Off, Path.NodeKeys[1]);
  AssertEquals(3, Length(Path.NodeKeys));
  AssertPointsNear('runs through it', Vec2(50, -40), Path.Segments[0].Curve.P3);
  AssertTrue('its users follow', FPattern.FindNode(Reader).State = esValid);
end;

procedure TTestCurveNodes.TestInsertThroughNode;
begin
  AssertRefused(Format(rsNodeAlready, [Edge.DisplayName, 'B']), FPattern.InsertNode(Edge, FB));
end;

procedure TTestCurveNodes.TestInsertThroughReader;
var
  Along: string;
begin
  Along := FPattern.AddAlongEdgePoint('P', FCurve, False, amRatio, '0.5').Key;
  FPattern.Evaluate;
  AssertRefused(Format(rsNodeReads, ['P', Edge.DisplayName, Edge.DisplayName]), FPattern.InsertNode(Edge, Along));
end;

procedure TTestCurveNodes.TestInsertPastEnd;
var
  Far: string;
begin
  Far := AddPoint('Far', -60, 60).Key;
  AssertRefused(Format(rsNodeNoPlace, ['Far']), FPattern.InsertNode(Edge, Far));
  FPattern.Evaluate;
  AssertRefused(Format(rsNodeAtEnd, ['Far', Edge.DisplayName]), FPattern.InsertNode(Edge, Far));
end;

procedure TTestCurveNodes.TestInsertRepeatPoint;
var
  Made: TRepeatObject;
begin
  Made := FPattern.AddRepeatBetween('R', AddPoint('D', 20, -50).Key, AddPoint('E', 80, -50).Key, '3', False);
  FPattern.Evaluate;
  AssertNotNull(FPattern.LastError, FPattern.InsertNode(Edge, Made.Item(2).Key));
  FPattern.Evaluate;
  AssertTrue(Path.Message, Path.State = esValid);
end;

procedure TTestCurveNodes.TestInsertNotACurve;
var
  Line: TLineObject;
begin
  Line := FPattern.AddLine(FA, FC);
  FPattern.Evaluate;
  AssertRefused(Format(rsNodeNotACurve, [Line.DisplayName]), FPattern.InsertNodeAt(Line, 20));
end;

procedure TTestCurveNodes.TestInsertLocked;
begin
  AssertTrue(FPattern.SetLocked(Edge, True));
  AssertRefused(Format(rsPatternLocked, [Edge.DisplayName]), FPattern.InsertNodeAt(Edge, 40));
end;

procedure TTestCurveNodes.TestInsertCopy;
var
  Spec: TTransformSpec;
  Transform: TTransformObject;
  Item: TDraftObject;
  Copied: TEdgeCopy;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Sources := [FCurve];
  Spec.DX := '0';
  Spec.DY := '200';
  Transform := FPattern.AddTransform(Spec);
  FPattern.Evaluate;
  Copied := nil;
  for Item in FPattern.CopiesOf(Transform) do
    if Item is TEdgeCopy then
      Copied := TEdgeCopy(Item);
  AssertRefused(Format(rsPatternCopyOfTransform, [Copied.DisplayName, Transform.DisplayName]), FPattern.InsertNodeAt(Copied, 40));
  Insert(40);
  AssertTrue('the copy follows', Copied.State = esValid);
  AssertPointsNear('with its shape', Edge.PointAtLength(30) + Vec2(0, 200), Copied.PointAtLength(30));
end;

procedure TTestCurveNodes.TestRemoveUndoesInsert;
var
  Before: TVec2Array;
begin
  UsePath;
  Before := Shape;
  Insert(50);
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [Path.NodeKeys[1]]));
  FPattern.Evaluate;
  AssertEquals(3, Length(Path.NodeKeys));
  AssertShape(Before, 0.005);
end;

procedure TTestCurveNodes.TestRemoveUndoesInsertOfFormulas;
begin
  FPattern.AddVariable('w', '80');
  AssertTrue(FPattern.SetFormula(Edge, 'length1', '#w / 2'));
  AssertTrue(FPattern.SetFormula(Edge, 'length2', '(#w + 1) * (3 / 8)'));
  FPattern.Evaluate;
  Insert(40);
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [Path.NodeKeys[1]]));
  AssertEquals('#w / 2', FPattern.FormulaText(Path, 'node1.lengthOut'));
  AssertEquals('(#w + 1) * (3 / 8)', FPattern.FormulaText(Path, 'node2.lengthIn'));
end;

procedure TTestCurveNodes.TestRemoveKeepsPointAndAngles;
begin
  UsePath;
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [FB]));
  FPattern.Evaluate;
  AssertEquals(2, Length(Path.NodeKeys));
  AssertEquals('50', FPattern.FormulaText(Path, 'node1.angle'));
  AssertEquals('260', FPattern.FormulaText(Path, 'node2.angle'));
  AssertNear('longer, by 30 in and 20 out', 40 / 0.6, StrToFloat(FPattern.FormulaText(Path, 'node1.lengthOut')));
  AssertNear('and the next', 25 / 0.4, StrToFloat(FPattern.FormulaText(Path, 'node2.lengthIn')));
  AssertNotNull('the point stays', FPattern.FindNode(FB));
end;

procedure TTestCurveNodes.TestRemoveSeveral;
var
  Before: TVec2Array;
begin
  Before := Shape;
  Insert(30);
  Insert(60);
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [Path.NodeKeys[1], Path.NodeKeys[2]]));
  FPattern.Evaluate;
  AssertEquals(2, Length(Path.NodeKeys));
  AssertShape(Before, LOOSE_TOLERANCE);
end;

procedure TTestCurveNodes.TestRemoveEndRefused;
begin
  UsePath;
  AssertRefused(Format(rsNodeNotInner, ['A', Edge.DisplayName]), FPattern.RemoveNodes(Edge, [FA]));
  AssertRefused(Format(rsNodeNotInner, ['C', Edge.DisplayName]), FPattern.RemoveNodes(Edge, [FC]));
end;

procedure TTestCurveNodes.TestRemoveLeavesPairRefused;
begin
  FCurve := FPattern.AddCurvePath([FA, FB, FA], ['0', '90', '180'], ['', '30', '30'], ['30', '30', '']).Key;
  FPattern.Evaluate;
  AssertRefused(Format(rsNodeLeavesPair, [Edge.DisplayName, 'A']), FPattern.RemoveNodes(Edge, [FB]));
end;

procedure TTestCurveNodes.TestRemoveFromCurveRefused;
begin
  AssertRefused(Format(rsNodeNotInner, ['A', Edge.DisplayName]), FPattern.RemoveNodes(Edge, [FA]));
end;

procedure TTestCurveNodes.TestRemoveZeroHandles;
begin
  FCurve := FPattern.AddCurvePath([FA, FB, FC], ['50', '330', '260'], ['', '0', '25'], ['40', '0', '']).Key;
  FPattern.Evaluate;
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [FB]));
  FPattern.Evaluate;
  AssertTrue(Path.Message, Path.State = esValid);
end;

procedure TTestCurveNodes.TestDetachKeepsPath;
var
  Plan: TDeletePlan;
  Middle: string;
  Before: TVec2Array;
begin
  Before := Shape;
  Insert(40);
  Middle := Path.NodeKeys[1];
  Plan := PlanDelete(FPattern, [Middle], iuDetach);
  AssertEquals('', Plan.Refusal);
  AssertEquals(0, Length(Plan.AlsoDeleted));
  AssertEquals(FCurve, Plan.Detached[0]);
  AssertTrue(FPattern.LastError, ApplyDelete(FPattern, Plan));
  FPattern.Evaluate;
  AssertNull(FPattern.FindNode(Middle));
  AssertEquals(2, Length(Path.NodeKeys));
  AssertShape(Before, 0.005);
end;

procedure TTestCurveNodes.TestDetachEndTakesPath;
var
  Plan: TDeletePlan;
begin
  UsePath;
  Plan := PlanDelete(FPattern, [FC], iuDetach);
  AssertEquals(1, Length(Plan.AlsoDeleted));
  AssertEquals(FCurve, Plan.AlsoDeleted[0]);
end;

procedure TTestCurveNodes.TestDetachFreezesFormulas;
var
  Plan: TDeletePlan;
begin
  UsePath;
  AssertTrue(FPattern.SetFormula(Edge, 'node1.angle', 'B.x / 2'));
  FPattern.Evaluate;
  Plan := PlanDelete(FPattern, [FB], iuDetach);
  AssertEquals('', Plan.Refusal);
  AssertTrue(FPattern.LastError, ApplyDelete(FPattern, Plan));
  AssertEquals('100 / 2', FPattern.FormulaText(Path, 'node1.angle'));
end;

procedure TTestCurveNodes.TestDeleteAllTakesPath;
var
  Plan: TDeletePlan;
begin
  UsePath;
  Plan := PlanDelete(FPattern, [FB], iuDelete);
  AssertTrue(ApplyDelete(FPattern, Plan));
  AssertNull(FPattern.FindNode(FCurve));
end;

procedure TTestCurveNodes.TestFormulasFollowInsert;
var
  Reader: TFreePoint;
begin
  UsePath;
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node3.angle + Path_A_C.node2.lengthOut', 'Path_A_C.node1.angle');
  AssertNotNull(FPattern.LastError, Reader);
  FPattern.Evaluate;
  AssertPointsNear('before', Vec2(280, 50), Reader.Position);
  Insert(40);
  AssertEquals('Path_A_C.node4.angle + Path_A_C.node3.lengthOut', FPattern.FormulaText(Reader, 'x'));
  AssertEquals('Path_A_C.node1.angle', FPattern.FormulaText(Reader, 'y'));
  AssertPointsNear('the same', Vec2(280, 50), Reader.Position);
end;

// What read the node keeps its value
procedure TTestCurveNodes.TestFormulasFollowRemove;
var
  Reader: TFreePoint;
begin
  UsePath;
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node2.lengthIn * 2 + Path_A_C.node2.angle', 'Path_A_C.node3.angle');
  FPattern.Evaluate;
  AssertPointsNear('before', Vec2(390, 260), Reader.Position);
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [FB]));
  FPattern.Evaluate;
  AssertEquals('30 * 2 + 330', FPattern.FormulaText(Reader, 'x'));
  AssertEquals('Path_A_C.node2.angle', FPattern.FormulaText(Reader, 'y'));
  AssertPointsNear('the same', Vec2(390, 260), Reader.Position);
end;

// node1 is not node12
procedure TTestCurveNodes.TestManyNodesRenumber;
var
  Reader: TFreePoint;
  Index: integer;
  Last: double;
begin
  UsePath;
  for Index := 1 to 10 do
    Insert(Edge.Length * Index / 11);
  AssertEquals(13, Length(Path.NodeKeys));
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node1.angle + Path_A_C.node12.angle', 'Path_A_C.node11.angle');
  FPattern.Evaluate;
  Last := Reader.Position.Y;
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [Path.NodeKeys[1]]));
  FPattern.Evaluate;
  AssertEquals('Path_A_C.node1.angle + Path_A_C.node11.angle', FPattern.FormulaText(Reader, 'x'));
  AssertEquals('Path_A_C.node10.angle', FPattern.FormulaText(Reader, 'y'));
  AssertNear('the same', Last, Reader.Position.Y);
end;

procedure TTestCurveNodes.TestDetachKeepsReadValue;
var
  Reader: TFreePoint;
begin
  UsePath;
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node2.lengthIn', '0');
  FPattern.Evaluate;
  AssertTrue(FPattern.LastError, ApplyDelete(FPattern, PlanDelete(FPattern, [FB], iuDetach)));
  AssertEquals('30', FPattern.FormulaText(Reader, 'x'));
end;

procedure TTestCurveNodes.TestSavesAndLoads;
var
  Text, Err: string;
  Loaded: TPattern;
begin
  Insert(40);
  Text := SavePatternToText(FPattern, False);
  Loaded := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromText(Loaded, Text, Err));
    AssertEquals(Text, SavePatternToText(Loaded, False));
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestCurveNodes.TestCornerKeepsShape;
var
  Before: TVec2Array;
begin
  UsePath;
  Before := Shape;
  AssertFalse('smooth', Path.IsCorner(1));
  Corner(FB);
  AssertTrue('a corner', Path.IsCorner(1));
  AssertEquals('starts as the angle', '330', FPattern.FormulaText(Edge, 'node2.angleIn'));
  AssertShape(Before);
end;

procedure TTestCurveNodes.TestCornerTurnsOneSide;
var
  Second: TVec2Array;
  Index: integer;
begin
  UsePath;
  Corner(FB);
  Second := nil;
  SetLength(Second, 4);
  Second[0] := Edge.Segments[1].Curve.P0;
  Second[1] := Edge.Segments[1].Curve.P1;
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '0'));
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  // The handle in points back along 0 degrees, to the left of B
  AssertPointsNear('handle in', Vec2(70, 20), Edge.Segments[0].Curve.P2);
  AssertPointsNear('the side after stays', Second[1], Edge.Segments[1].Curve.P1);
  for Index := 0 to 1 do
    AssertPointsNear('B', Second[0], Edge.Segments[Index * 1].Curve.PointAt(1 - Index));
  AssertEquals(0, Edge.PropertyValue('node2.angleIn'), EXACT_TOLERANCE);
  AssertEquals(330, Edge.PropertyValue('node2.angle'), EXACT_TOLERANCE);
end;

procedure TTestCurveNodes.TestSmoothTurnsSideBefore;
var
  Before: TVec2Array;
begin
  UsePath;
  Before := Shape;
  Corner(FB);
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '0'));
  FPattern.Evaluate;
  Corner(FB, False);
  AssertFalse('smooth', Path.IsCorner(1));
  AssertNull('no field', Edge.Field('node2.angleIn'));
  AssertShape(Before);
  AssertEquals('still read', 330, Edge.PropertyValue('node2.angleIn'), EXACT_TOLERANCE);
end;

procedure TTestCurveNodes.TestCornerRefusals;
begin
  AssertRefused(Format(rsNodeNotAPath, ['Curve_A_B']), FPattern.SetCorner(Edge, [FA], True));
  UsePath;
  AssertRefused(Format(rsNodeNotInner, ['A', 'Path_A_C']), FPattern.SetCorner(Edge, [FA], True));
  AssertRefused(Format(rsNodeNotInner, ['C', 'Path_A_C']), FPattern.SetCorner(Edge, [FC], True));
  AssertRefused(Format(rsNodeAlreadySmooth, ['B', 'Path_A_C']), FPattern.SetCorner(Edge, [FB], False));
  Corner(FB);
  AssertRefused(Format(rsNodeAlreadyCorner, ['B', 'Path_A_C']), FPattern.SetCorner(Edge, [FB], True));
end;

// node2.angleIn reads the angle of a smooth node, and its own at a corner
procedure TTestCurveNodes.TestCornerFormulasRead;
var
  Reader: TFreePoint;
begin
  UsePath;
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node2.angleIn', '0');
  AssertNotNull(FPattern.LastError, Reader);
  FPattern.Evaluate;
  AssertEquals(330, Reader.Position.X, EXACT_TOLERANCE);
  Corner(FB);
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '10'));
  FPattern.Evaluate;
  AssertEquals(10, Reader.Position.X, EXACT_TOLERANCE);
  AssertEquals('Path_A_C.node2.angleIn', FPattern.FormulaText(Reader, 'x'));
  // Back to smooth, it reads the angle again
  Corner(FB, False);
  FPattern.Evaluate;
  AssertEquals(330, Reader.Position.X, EXACT_TOLERANCE);
  AssertNull('no angle in at an end', FPattern.AddFreePoint('S', 'Path_A_C.node1.angleIn', '0'));
end;

procedure TTestCurveNodes.TestCornerReaderKeepsValueWhenRemoved;
var
  Reader: TFreePoint;
begin
  UsePath;
  Corner(FB);
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '10'));
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node2.angleIn + 1', '0');
  FPattern.Evaluate;
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [FB]));
  FPattern.Evaluate;
  AssertEquals('10 + 1', FPattern.FormulaText(Reader, 'x'));
end;

procedure TTestCurveNodes.TestCornerStaysBesideInsertAndRemove;
var
  Before: TVec2Array;
  Reader: TFreePoint;
begin
  UsePath;
  Corner(FB);
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '10'));
  Reader := FPattern.AddFreePoint('R', 'Path_A_C.node2.angleIn', '0');
  FPattern.Evaluate;
  Before := Shape;
  Insert(30);
  AssertEquals(FB, Path.NodeKeys[2]);
  AssertTrue('still a corner', Path.IsCorner(2));
  AssertFalse('the new node is smooth', Path.IsCorner(1));
  AssertEquals('10', FPattern.FormulaText(Edge, 'node3.angleIn'));
  AssertEquals('follows', 'Path_A_C.node3.angleIn', FPattern.FormulaText(Reader, 'x'));
  AssertShape(Before);
  AssertNotNull(FPattern.LastError, FPattern.RemoveNodes(Edge, [Path.NodeKeys[1]]));
  FPattern.Evaluate;
  AssertTrue('a corner after removing', Path.IsCorner(1));
  AssertEquals('Path_A_C.node2.angleIn', FPattern.FormulaText(Reader, 'x'));
  AssertShape(Before);
end;

procedure TTestCurveNodes.TestExtendKeepsCorner;
begin
  UsePath;
  Corner(FB);
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '10'));
  AssertNotNull(FPattern.LastError, FPattern.ExtendCurve(Edge, AddPoint('D', 200, 200).Key));
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertTrue('kept', Path.IsCorner(1));
  AssertFalse('the old end is smooth', Path.IsCorner(2));
  AssertEquals('10', FPattern.FormulaText(Edge, 'node2.angleIn'));
end;

procedure TTestCurveNodes.TestCornerHandleTurnsAlone;
var
  Handles: TCurveHandleArray;
  Err: string;
begin
  UsePath;
  AssertEquals('smooth', 'node2.angle', CurveHandles(Edge)[1].AngleField);
  Corner(FB);
  Handles := CurveHandles(Edge);
  AssertEquals('node2.angleIn', Handles[1].AngleField);
  AssertEquals('node2.angle', Handles[2].AngleField);
  // Dragged to the left of B, so the curve arrives heading right
  AssertTrue(Err, DragHandle(FPattern, Edge, Handles[1], Vec2(80, 20), Err, False));
  FPattern.Evaluate;
  AssertEquals('0', FPattern.FormulaText(Edge, 'node2.angleIn'));
  AssertEquals('330', FPattern.FormulaText(Edge, 'node2.angle'));
end;

procedure TTestCurveNodes.TestCornerSavesAndLoads;
var
  Text, Err: string;
  Loaded: TPattern;
begin
  UsePath;
  Corner(FB);
  AssertTrue(FPattern.LastError, FPattern.SetFormula(Edge, 'node2.angleIn', '10'));
  Text := SavePatternToText(FPattern, False);
  AssertTrue('saved', Pos('"angleIn"', Text) > 0);
  Loaded := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromText(Loaded, Text, Err));
    AssertEquals(Text, SavePatternToText(Loaded, False));
    AssertTrue('a corner', TCurvePathObject(Loaded.FindNode(FCurve)).IsCorner(1));
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestCurveNodes.TestCornerAtEndRefusedOnLoad;
var
  Text, Err: string;
  Loaded: TPattern;
begin
  UsePath;
  Text := SavePatternToText(FPattern, False);
  Text := StringReplace(Text, '"angle": "50"', '"angle": "50", "angleIn": "40"', []);
  AssertTrue('changed', Pos('"angleIn"', Text) > 0);
  Loaded := TPattern.Create;
  try
    AssertFalse('refused', LoadPatternFromText(Loaded, Text, Err));
    AssertTrue(Err, Pos(rsPatternPathEndCorner, Err) > 0);
  finally
    FreeAndNil(Loaded);
  end;
end;

// The offset mitres round the corner outside and trims inside
procedure TTestCurveNodes.TestOffsetAtCorner;
var
  Left, Right: TOffsetEdge;
begin
  UseCornerPath;
  Left := FPattern.AddOffsetEdge(FCurve, '10', osLeft);
  Right := FPattern.AddOffsetEdge(FCurve, '10', osRight);
  FPattern.Evaluate;
  AssertTrue(Left.Message, Left.State = esValid);
  AssertTrue(Right.Message, Right.State = esValid);
  // Turning down on screen is turning right, so the left is outside
  AssertEquals('outside', 220, Left.Length, LOOSE_TOLERANCE);
  AssertEquals('inside', 180, Right.Length, LOOSE_TOLERANCE);
  AssertPointsNear('mitre', Vec2(110, -10), Left.PointAtLength(110), LOOSE_TOLERANCE);
  AssertPointsNear('trimmed', Vec2(90, 10), Right.PointAtLength(90), LOOSE_TOLERANCE);
end;

procedure TTestCurveNodes.TestAllowanceAtCorner;
var
  Pieces: TPiecePath;
  Err: string;
  Piece: TPieceObject;
  Point: TVec2;
  Nearest: double;
begin
  UseCornerPath;
  FPattern.AddLine(FC, FA, erOutline);
  FPattern.Evaluate;
  AssertTrue(Err, DetectPiecePath(FPattern, Vec2(70, 20), Pieces, Err));
  Piece := FPattern.AddPiece('Front', Pieces, '10');
  FPattern.Evaluate;
  AssertTrue(Piece.Message, Piece.State = esValid);
  Nearest := 1e9;
  for Point in Piece.CutLine do
    if Distance(Point, Vec2(110, -10)) < Nearest then
      Nearest := Distance(Point, Vec2(110, -10));
  AssertEquals('mitred at the corner', 0, Nearest, LOOSE_TOLERANCE);
end;

initialization
  RegisterTest(TTestCurveNodes);

end.
