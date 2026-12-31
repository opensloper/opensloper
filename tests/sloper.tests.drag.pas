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

// Dragging points: which can move, and the plain numbers a drag writes.
unit Sloper.Tests.Drag;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Measurements, Sloper.Core.Draft, Sloper.Core.Pattern;

type
  TTestDrag = class(TPatternTestCase)
  private
    FSet: TMeasurementSet;
    procedure Drag(Point: TPointObject; X, Y: double);
    // A drag that keeps formulas, worked out after
    procedure KeepDrag(Point: TPointObject; X, Y: double);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestFreePoint;
    procedure TestDragKeepsUnitSuffix;
    procedure TestHandleWithUnitAtAnchor;
    procedure TestOffsetPolar;
    procedure TestOffsetCartesian;
    procedure TestAlongEdge;
    procedure TestAlongEdgeStopsAtEnd;
    procedure TestAlongEdgeReachesEnd;
    procedure TestNegativeLiteralCanDrag;
    procedure TestFormulaIsLocked;
    procedure TestDragMovesOnlyPlainField;
    procedure TestDragAlongPlainPolarField;
    procedure TestPlacedPointCannotDrag;
    procedure TestCurveHandles;
    procedure TestDragStartHandle;
    procedure TestDragEndHandle;
    procedure TestHandleAtAnchorKeepsAngle;
    procedure TestFormulaHandleIsLocked;
    procedure TestPathHandles;
    procedure TestDragPathHandleRotatesBothSides;
    procedure TestOnlyCurvesHaveHandles;
    procedure TestSplitPartHasNoHandles;
    procedure TestKeepAddsNumber;
    procedure TestKeepChangesNumber;
    procedure TestKeepNumberGoesAtZero;
    procedure TestKeepOnlyChangesAnAddedNumber;
    procedure TestKeepNumberInItsUnit;
    procedure TestKeepInPatternUnit;
    procedure TestKeepPolar;
    procedure TestKeepAngleTurnsTheShortWay;
    procedure TestKeepOnBaseKeepsAngle;
    procedure TestKeepAlongEdge;
    procedure TestKeepStaysOnEdge;
    procedure TestKeepPlainNumbers;
    procedure TestKeepRefusals;
    procedure TestKeepHandle;
    procedure TestKeepHandleAtAnchor;
  end;

implementation

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Drag, Sloper.Core.Evaluator, Sloper.Core.EvalTypes, Sloper.Core.Units;

procedure TTestDrag.SetUp;
begin
  FSet := TMeasurementSet.Create;
  FSet.Add('waist', 720);
  inherited SetUp;
  FPattern.Measurements := FSet;
end;

procedure TTestDrag.TearDown;
begin
  inherited TearDown;
  FreeAndNil(FSet);
end;

procedure TTestDrag.Drag(Point: TPointObject; X, Y: double);
var
  Err: string;
begin
  if not DragPoint(FPattern, Point, Vec2(X, Y), Err) then
    Fail('Drag refused: ' + Err);
  FPattern.Evaluate;
end;

procedure TTestDrag.KeepDrag(Point: TPointObject; X, Y: double);
var
  Err: string;
begin
  if not DragPoint(FPattern, Point, Vec2(X, Y), Err, True) then
    Fail('Drag refused: ' + Err);
  FPattern.Evaluate;
end;

procedure TTestDrag.TestFreePoint;
var
  A: TPointObject;
begin
  A := AddPoint('A', '0', '0');
  FPattern.Evaluate;
  Drag(A, 12.345, -6.78);
  AssertEquals('rounded to 0.1 mm', '12.3', FPattern.FormulaText(A, 'x'));
  AssertEquals('-6.8', FPattern.FormulaText(A, 'y'));
  AssertPointsNear('moved', Vec2(12.3, -6.8), A.Position);
end;

procedure TTestDrag.TestOffsetPolar;
var
  B: TPointObject;
begin
  AddPoint('A', '10', '-10');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '5', '0')));
  FPattern.Evaluate;
  Drag(B, 40, -50);
  AssertEquals('length', '50', FPattern.FormulaText(B, 'length'));
  AssertEquals('angle', '53.1', FPattern.FormulaText(B, 'angle'));
end;

procedure TTestDrag.TestOffsetCartesian;
var
  B: TPointObject;
begin
  AddPoint('A', '10', '10');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omCartesian, '5', '0')));
  FPattern.Evaluate;
  Drag(B, 40, -5);
  AssertEquals('dx', '30', FPattern.FormulaText(B, 'dx'));
  AssertEquals('dy', '-15', FPattern.FormulaText(B, 'dy'));
end;

// A point along an edge slides along it, measured from its own end
procedure TTestDrag.TestAlongEdge;
var
  Edge: TLineObject;
  FromStart, FromEnd, Ratio: TPointObject;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '200', '0');
  Edge := TLineObject(Check(FPattern.AddLine('1', '2')));
  FromStart := TPointObject(Check(FPattern.AddAlongEdgePoint('C', Edge.Key, False, amLength, '10')));
  FromEnd := TPointObject(Check(FPattern.AddAlongEdgePoint('D', Edge.Key, True, amLength, '10')));
  Ratio := TPointObject(Check(FPattern.AddAlongEdgePoint('E', Edge.Key, False, amRatio, '0.1')));
  FPattern.Evaluate;
  Drag(FromStart, 50, 30);
  AssertEquals('from start', '50', FPattern.FormulaText(FromStart, 'value'));
  AssertPointsNear('stays on the edge', Vec2(50, 0), FromStart.Position);
  Drag(FromEnd, 50, -30);
  AssertEquals('from end', '150', FPattern.FormulaText(FromEnd, 'value'));
  Drag(Ratio, 50, 0);
  AssertEquals('ratio', '0.25', FPattern.FormulaText(Ratio, 'value'));
end;

// #238: the rounded distance is never longer than the edge
procedure TTestDrag.TestAlongEdgeStopsAtEnd;

  procedure AssertStops(const Formula, Expected: string; FromEnd, KeepFormulas: boolean; X: double);
  var
    Along: TPointObject;
    Err: string;
  begin
    Along := TPointObject(Check(FPattern.AddAlongEdgePoint('', '3', FromEnd, amLength, Formula)));
    FPattern.Evaluate;
    AssertTrue(Err, DragPoint(FPattern, Along, Vec2(X, 0), Err, KeepFormulas));
    FPattern.Evaluate;
    AssertEquals(Formula, Expected, FPattern.FormulaText(Along, 'value'));
    AssertTrue(Formula + ' is valid: ' + Along.Message, Along.State = esValid);
  end;

begin
  AddPoint('A', '0', '0');
  AddPoint('B', '177.77', '0');
  Check(FPattern.AddLine('1', '2'));
  AssertStops('50', '177.7', False, False, 300);
  AssertStops('50', '177.7', True, False, -300);
  AssertStops('5cm', '17.7cm', False, False, 300);
  AssertStops('2in', '6.99in', False, False, 300);
  AssertStops('50', '177.7', False, True, 300);
end;

// An edge as long as a step of the drag is reached to its end
procedure TTestDrag.TestAlongEdgeReachesEnd;
var
  Plain, Formula: TPointObject;
begin
  AddPoint('A', '0.1', '0');
  AddPoint('B', '177.8', '0');
  Check(FPattern.AddLine('1', '2'));
  Plain := TPointObject(Check(FPattern.AddAlongEdgePoint('C', '3', False, amLength, '50')));
  Formula := TPointObject(Check(FPattern.AddAlongEdgePoint('D', '3', False, amLength, '@waist / 8')));
  FPattern.Evaluate;
  Drag(Plain, 300, 0);
  AssertEquals('177.7', FPattern.FormulaText(Plain, 'value'));
  KeepDrag(Formula, 300, 0);
  AssertEquals('@waist / 8 + 87.7', FPattern.FormulaText(Formula, 'value'));
end;

procedure TTestDrag.TestNegativeLiteralCanDrag;
var
  A: TPointObject;
  Err: string;
begin
  A := AddPoint('A', '-5', '-0.5');
  AssertTrue(Err, CanDrag(FPattern, A, Err));
end;

procedure TTestDrag.TestFormulaIsLocked;
var
  B: TPointObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '@waist / 4', '90 - 90')));
  FPattern.Evaluate;
  AssertFalse(CanDrag(FPattern, B, Err));
  AssertEquals(Format(rsDragFormula, ['B']), Err);
  AssertFalse('drag refused', DragPoint(FPattern, B, Vec2(1, 1), Err));
  AssertEquals('formula kept', '@waist / 4', FPattern.FormulaText(B, 'length'));
end;

// A free point whose x is a formula moves only up and down, keeping the formula
procedure TTestDrag.TestDragMovesOnlyPlainField;
var
  E: TPointObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('D', '100', '0');
  E := AddPoint('E', '(A.x + D.x)/2', '134');
  FPattern.Evaluate;
  AssertTrue(Err, CanDrag(FPattern, E, Err));
  AssertEquals('the field it drags', 'y', PartialDragField(E));
  Drag(E, 80, 150);
  AssertEquals('x keeps its formula', '(A.x + D.x)/2', FPattern.FormulaText(E, 'x'));
  AssertEquals('y follows', '150', FPattern.FormulaText(E, 'y'));
  AssertPointsNear('moved straight down', Vec2(50, 150), E.Position);
end;

// A polar offset whose angle is a formula slides along that angle
procedure TTestDrag.TestDragAlongPlainPolarField;
var
  B: TPointObject;
begin
  AddPoint('A', '0', '0');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '10', '90 - 90')));
  FPattern.Evaluate;
  Drag(B, 40, 25);
  AssertEquals('length', '40', FPattern.FormulaText(B, 'length'));
  AssertEquals('angle kept', '90 - 90', FPattern.FormulaText(B, 'angle'));
  AssertPointsNear('on its angle', Vec2(40, 0), B.Position);
end;

procedure TTestDrag.TestPlacedPointCannotDrag;
var
  Crossing: TPointObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '10', '10');
  AddPoint('C', '0', '10');
  AddPoint('D', '10', '0');
  Check(FPattern.AddLine('1', '2'));
  Check(FPattern.AddLine('3', '4'));
  Crossing := TPointObject(Check(FPattern.AddIntersectPoint('X', '5', '6', False, False, 1)));
  AssertFalse(CanDrag(FPattern, Crossing, Err));
  AssertEquals(Format(rsDragPlaced, ['X']), Err);
end;

procedure TTestDrag.TestCurveHandles;
var
  Curve: TCurveObject;
  Handles: TCurveHandleArray;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '30', '90', '40')));
  FPattern.Evaluate;
  Handles := CurveHandles(Curve);
  AssertEquals(2, Length(Handles));
  AssertPointsNear('start anchor', Vec2(0, 0), Handles[0].Anchor);
  AssertPointsNear('start handle', Vec2(0, -30), Handles[0].Position);
  AssertPointsNear('end anchor', Vec2(100, 0), Handles[1].Anchor);
  AssertPointsNear('end handle', Vec2(100, -40), Handles[1].Position);
end;

procedure TTestDrag.TestDragStartHandle;
var
  Curve: TCurveObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '30', '90', '40')));
  FPattern.Evaluate;
  AssertTrue(Err, DragHandle(FPattern, Curve, CurveHandles(Curve)[0], Vec2(30, -40), Err));
  FPattern.Evaluate;
  AssertEquals('length', '50', FPattern.FormulaText(Curve, 'length1'));
  AssertEquals('angle', '53.1', FPattern.FormulaText(Curve, 'angle1'));
  AssertEquals('other handle untouched', '40', FPattern.FormulaText(Curve, 'length2'));
end;

procedure TTestDrag.TestDragEndHandle;
var
  Curve: TCurveObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '30', '90', '40')));
  FPattern.Evaluate;
  AssertTrue(Err, DragHandle(FPattern, Curve, CurveHandles(Curve)[1], Vec2(100, 25), Err));
  FPattern.Evaluate;
  AssertEquals('below the end, angles stay positive', '270', FPattern.FormulaText(Curve, 'angle2'));
  AssertPointsNear('handle follows', Vec2(100, 25), CurveHandles(Curve)[1].Position);
end;

procedure TTestDrag.TestHandleAtAnchorKeepsAngle;
var
  Curve: TCurveObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '30', '90', '40')));
  FPattern.Evaluate;
  AssertTrue(Err, DragHandle(FPattern, Curve, CurveHandles(Curve)[0], Vec2(0.01, 0), Err));
  AssertEquals('length', '0', FPattern.FormulaText(Curve, 'length1'));
  AssertEquals('angle kept', '90', FPattern.FormulaText(Curve, 'angle1'));
end;

procedure TTestDrag.TestFormulaHandleIsLocked;
var
  Curve: TCurveObject;
  Handles: TCurveHandleArray;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '@waist / 6', '90', '40')));
  FPattern.Evaluate;
  Handles := CurveHandles(Curve);
  AssertFalse('a formula locks it', CanDragHandle(FPattern, Curve, Handles[0], Err));
  AssertEquals(Format(rsDragHandleFormula, [Curve.DisplayName]), Err);
  AssertFalse('drag refused', DragHandle(FPattern, Curve, Handles[0], Vec2(5, 5), Err));
  AssertEquals('formula kept', '@waist / 6', FPattern.FormulaText(Curve, 'length1'));
  AssertTrue('the other handle is free', CanDragHandle(FPattern, Curve, Handles[1], Err));
end;

procedure TTestDrag.TestPathHandles;
var
  Path: TCurvePathObject;
  Handles: TCurveHandleArray;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '-100');
  AddPoint('C', '200', '0');
  Path := TCurvePathObject(Check(FPattern.AddCurvePath(['1', '2', '3'], ['90', '0', '270'], ['', '50', '20'], ['30', '40', ''])));
  FPattern.Evaluate;
  Handles := CurveHandles(Path);
  AssertEquals('none beyond the ends', 4, Length(Handles));
  AssertPointsNear('out of A', Vec2(0, -30), Handles[0].Position);
  AssertPointsNear('into B, back along the tangent', Vec2(50, -100), Handles[1].Position);
  AssertPointsNear('out of B', Vec2(140, -100), Handles[2].Position);
  AssertPointsNear('into C', Vec2(200, -20), Handles[3].Position);
  AssertEquals('node2.lengthIn', Handles[1].LengthField);
end;

procedure TTestDrag.TestDragPathHandleRotatesBothSides;
var
  Path: TCurvePathObject;
  Err: string;
  Handles: TCurveHandleArray;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '-100');
  AddPoint('C', '200', '0');
  Path := TCurvePathObject(Check(FPattern.AddCurvePath(['1', '2', '3'], ['90', '0', '270'], ['', '50', '20'], ['30', '40', ''])));
  FPattern.Evaluate;
  // The handle into B, dragged to directly above B
  AssertTrue(Err, DragHandle(FPattern, Path, CurveHandles(Path)[1], Vec2(100, -160), Err));
  FPattern.Evaluate;
  AssertEquals('the shared tangent turns', '270', FPattern.FormulaText(Path, 'node2.angle'));
  AssertEquals('this length', '60', FPattern.FormulaText(Path, 'node2.lengthIn'));
  AssertEquals('the other length stays', '40', FPattern.FormulaText(Path, 'node2.lengthOut'));
  Handles := CurveHandles(Path);
  AssertPointsNear('dragged', Vec2(100, -160), Handles[1].Position);
  AssertPointsNear('the other side stays opposite', Vec2(100, -60), Handles[2].Position);
end;

procedure TTestDrag.TestOnlyCurvesHaveHandles;
var
  Line: TLineObject;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Line := TLineObject(Check(FPattern.AddLine('1', '2')));
  FPattern.Evaluate;
  AssertEquals(0, Length(CurveHandles(Line)));
end;

procedure TTestDrag.TestSplitPartHasNoHandles;
var
  Curve: TCurveObject;
  Middle: TPointObject;
  First, Second: TSplitPart;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '30', '90', '40')));
  Middle := TPointObject(Check(FPattern.AddAlongEdgePoint('M', Curve.Key, False, amRatio, '0.5')));
  AssertTrue(FPattern.LastError, FPattern.SplitEdge(Curve.Key, Middle.Key, First, Second));
  FPattern.Evaluate;
  AssertEquals(0, Length(CurveHandles(First)));
end;

procedure TTestDrag.TestDragKeepsUnitSuffix;
var
  A, B: TPointObject;
begin
  A := AddPoint('A', '1in', '2cm');
  FPattern.Evaluate;
  AssertPointsNear('read in mm', Vec2(25.4, 20), A.Position);
  Drag(A, 50.9, 33.33);
  AssertEquals('inches, to 0.01 in', '2in', FPattern.FormulaText(A, 'x'));
  AssertEquals('centimetres, to 0.1 cm', '3.3cm', FPattern.FormulaText(A, 'y'));
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '1in', '0')));
  FPattern.Evaluate;
  Drag(B, 50.8 + 50.8, 33);
  AssertEquals('polar length', '2in', FPattern.FormulaText(B, 'length'));
end;

procedure TTestDrag.TestHandleWithUnitAtAnchor;
var
  Curve: TCurveObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '100', '0');
  Curve := TCurveObject(Check(FPattern.AddCurve('1', '2', '90', '1in', '90', '40')));
  FPattern.Evaluate;
  AssertTrue(Err, DragHandle(FPattern, Curve, CurveHandles(Curve)[0], Vec2(0.01, 0), Err));
  AssertEquals('length', '0in', FPattern.FormulaText(Curve, 'length1'));
  AssertEquals('angle kept', '90', FPattern.FormulaText(Curve, 'angle1'));
end;

procedure TTestDrag.TestKeepAddsNumber;
var
  A: TPointObject;
begin
  A := AddPoint('A', '@waist / 4', '10');
  FPattern.Evaluate;
  KeepDrag(A, 192.04, 25);
  AssertEquals('added', '@waist / 4 + 12', FPattern.FormulaText(A, 'x'));
  AssertEquals('a plain number is replaced', '25', FPattern.FormulaText(A, 'y'));
  AssertPointsNear('there', Vec2(192, 25), A.Position);
  A := AddPoint('B', '@waist / 4', '@waist / 8');
  FPattern.Evaluate;
  KeepDrag(A, 170, 80);
  AssertEquals('taken off', '@waist / 4 - 10', FPattern.FormulaText(A, 'x'));
  AssertEquals('both fields', '@waist / 8 - 10', FPattern.FormulaText(A, 'y'));
end;

procedure TTestDrag.TestKeepChangesNumber;
var
  A: TPointObject;
begin
  A := AddPoint('A', '@waist / 4 + 12', '0');
  FPattern.Evaluate;
  KeepDrag(A, 195, 0);
  AssertEquals('changed', '@waist / 4 + 15', FPattern.FormulaText(A, 'x'));
  KeepDrag(A, 177, 0);
  AssertEquals('past nothing', '@waist / 4 - 3', FPattern.FormulaText(A, 'x'));
  KeepDrag(A, 180.5, 0);
  AssertEquals('and back', '@waist / 4 + 0.5', FPattern.FormulaText(A, 'x'));
end;

procedure TTestDrag.TestKeepNumberGoesAtZero;
var
  A: TPointObject;
begin
  A := AddPoint('A', '@waist / 4 + 12', '0');
  FPattern.Evaluate;
  KeepDrag(A, 180.02, 0);
  AssertEquals('gone', '@waist / 4', FPattern.FormulaText(A, 'x'));
  KeepDrag(A, 180, 0);
  AssertEquals('not moved, not changed', '@waist / 4', FPattern.FormulaText(A, 'x'));
end;

// A number that multiplies, or is inside brackets, or has a sign of its own,
// is part of the formula
procedure TTestDrag.TestKeepOnlyChangesAnAddedNumber;

  procedure AssertKept(const Formula, Expected: string; X: double);
  var
    A: TPointObject;
  begin
    A := AddPoint('', Formula, '0');
    FPattern.Evaluate;
    KeepDrag(A, X, 0);
    AssertEquals(Formula, Expected, FPattern.FormulaText(A, 'x'));
    AssertPointsNear(Formula, Vec2(X, 0), A.Position);
  end;

begin
  AssertKept('@waist * 2', '@waist * 2 + 10', 1450);
  AssertKept('@waist / -2', '@waist / -2 + 10', -350);
  AssertKept('(@waist + 5)', '(@waist + 5) + 10', 735);
  AssertKept('@waist - -5', '@waist - -5 + 10', 735);
  AssertKept('(@waist) - 5', '(@waist) + 5', 725);
  AssertKept('@waist - @waist / 2 + 5', '@waist - @waist / 2 + 15', 375);
  AssertKept('-@waist', '-@waist + 10', -710);
  // Added to the whole value, not to the last choice
  AssertKept('@waist > 1 ? @waist : 5', '(@waist > 1 ? @waist : 5) + 10', 730);
  AssertKept('@waist > 1 ? @waist : 5 + 3', '(@waist > 1 ? @waist : 5 + 3) + 10', 730);
  AssertKept('(@waist > 1 ? @waist : 5) + 3', '(@waist > 1 ? @waist : 5) + 10', 730);
  AssertKept('@waist > 1 ? @waist : 5', '@waist > 1 ? @waist : 5', 720);
end;

procedure TTestDrag.TestKeepNumberInItsUnit;
var
  A: TPointObject;
begin
  A := AddPoint('A', '@waist / 4 + 1cm', '0');
  FPattern.Evaluate;
  KeepDrag(A, 205, 0);
  AssertEquals('still centimetres', '@waist / 4 + 2.5cm', FPattern.FormulaText(A, 'x'));
  AssertPointsNear('there', Vec2(205, 0), A.Position);
end;

procedure TTestDrag.TestKeepInPatternUnit;
var
  A: TPointObject;
begin
  FPattern.Units := muInch;
  A := AddPoint('A', '@waist / 4', '0');
  FPattern.Evaluate;
  KeepDrag(A, A.Position.X + 12.7, 0);
  AssertEquals('inches', '@waist / 4 + 0.5', FPattern.FormulaText(A, 'x'));
  AssertPointsNear('there', Vec2(192.7, 0), A.Position);
end;

procedure TTestDrag.TestKeepPolar;
var
  B: TPointObject;
begin
  AddPoint('A', '0', '0');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '@waist / 4', '90 - 90')));
  FPattern.Evaluate;
  KeepDrag(B, 0, -200);
  AssertEquals('length', '@waist / 4 + 20', FPattern.FormulaText(B, 'length'));
  AssertEquals('only numbers, so the last changes', '90', FPattern.FormulaText(B, 'angle'));
  AssertPointsNear('there', Vec2(0, -200), B.Position);
end;

procedure TTestDrag.TestKeepAngleTurnsTheShortWay;
var
  B: TPointObject;
begin
  AddPoint('A', '0', '0');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '100', '@waist * 0')));
  FPattern.Evaluate;
  KeepDrag(B, 0, 100);
  AssertEquals('not 270', '@waist * 0 - 90', FPattern.FormulaText(B, 'angle'));
  AssertPointsNear('there', Vec2(0, 100), B.Position);
end;

procedure TTestDrag.TestKeepOnBaseKeepsAngle;
var
  B: TPointObject;
begin
  AddPoint('A', '0', '0');
  B := TPointObject(Check(FPattern.AddOffsetPoint('B', '1', omPolar, '@waist / 4', '@waist / 10')));
  FPattern.Evaluate;
  KeepDrag(B, 0, 0);
  AssertEquals('no length', '@waist / 4 - 180', FPattern.FormulaText(B, 'length'));
  AssertEquals('angle kept', '@waist / 10', FPattern.FormulaText(B, 'angle'));
end;

procedure TTestDrag.TestKeepAlongEdge;
var
  Edge: TDraftObject;
  Distance, Ratio: TPointObject;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '200', '0');
  Edge := TDraftObject(Check(FPattern.AddLine('1', '2')));
  Distance := TPointObject(Check(FPattern.AddAlongEdgePoint('C', Edge.Key, True, amLength, '@waist / 8')));
  Ratio := TPointObject(Check(FPattern.AddAlongEdgePoint('D', Edge.Key, False, amRatio, '@waist / 1440')));
  FPattern.Evaluate;
  KeepDrag(Distance, 100, 30);
  AssertEquals('from the end', '@waist / 8 + 10', FPattern.FormulaText(Distance, 'value'));
  AssertPointsNear('stays on the edge', Vec2(100, 0), Distance.Position);
  KeepDrag(Ratio, 50, 0);
  AssertEquals('ratio', '@waist / 1440 - 0.25', FPattern.FormulaText(Ratio, 'value'));
end;

// The rounded number never puts the point past an end of its edge
procedure TTestDrag.TestKeepStaysOnEdge;
var
  Edge: TDraftObject;
  Distance, Ratio: TPointObject;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '177.77', '0');
  Edge := TDraftObject(Check(FPattern.AddLine('1', '2')));
  Distance := TPointObject(Check(FPattern.AddAlongEdgePoint('C', Edge.Key, False, amLength, '@waist / 8')));
  Ratio := TPointObject(Check(FPattern.AddAlongEdgePoint('D', Edge.Key, False, amRatio, '@waist / 2161')));
  FPattern.Evaluate;
  KeepDrag(Distance, 300, 0);
  AssertEquals('just inside', '@waist / 8 + 87.7', FPattern.FormulaText(Distance, 'value'));
  AssertTrue('the distance works', Distance.State = esValid);
  KeepDrag(Ratio, 300, 0);
  AssertTrue('the end, as a ratio', Ratio.State = esValid);
  KeepDrag(Ratio, -300, 0);
  AssertTrue('the start, as a ratio', Ratio.State = esValid);
end;

procedure TTestDrag.TestKeepPlainNumbers;
var
  A: TPointObject;
begin
  A := AddPoint('A', '5', '1cm');
  FPattern.Evaluate;
  KeepDrag(A, 12.3, 25);
  AssertEquals('as any drag', '12.3', FPattern.FormulaText(A, 'x'));
  AssertEquals('in its unit', '2.5cm', FPattern.FormulaText(A, 'y'));
end;

procedure TTestDrag.TestKeepRefusals;
var
  A, Crossing: TPointObject;
  Err: string;
begin
  A := AddPoint('A', '@waist / 4', '0');
  AddPoint('B', '10', '10');
  AddPoint('C', '0', '10');
  AddPoint('D', '10', '0');
  Check(FPattern.AddLine('1', '2'));
  Check(FPattern.AddLine('3', '4'));
  Crossing := TPointObject(Check(FPattern.AddIntersectPoint('X', '5', '6', False, False, 1)));
  FPattern.Evaluate;
  AssertFalse('placed by others', CanDrag(FPattern, Crossing, Err, True));
  AssertEquals(Format(rsDragPlaced, ['X']), Err);
  AssertTrue('its formula works', CanDrag(FPattern, A, Err, True));
  FPattern.Measurements := nil;
  FPattern.Evaluate;
  AssertFalse('no measurement', CanDrag(FPattern, A, Err, True));
  AssertEquals(Format(rsDragFormulaFails, ['A']), Err);
  FPattern.Measurements := FSet;
  FPattern.Evaluate;
  Check(A);
  AssertTrue(FPattern.SetLocked(A, True));
  AssertFalse('locked', CanDrag(FPattern, A, Err, True));
  AssertEquals(Format(rsDragLocked, ['A']), Err);
end;

procedure TTestDrag.TestKeepHandle;
var
  Curve: TEdgeObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '300', '0');
  Curve := TEdgeObject(Check(FPattern.AddCurve('1', '2', '@waist / 16', '@waist / 8', '180', '50')));
  FPattern.Evaluate;
  AssertTrue(Err, DragHandle(FPattern, Curve, CurveHandles(Curve)[0], Vec2(0, -100), Err, True));
  FPattern.Evaluate;
  AssertEquals('angle', '@waist / 16 + 45', FPattern.FormulaText(Curve, 'angle1'));
  AssertEquals('length', '@waist / 8 + 10', FPattern.FormulaText(Curve, 'length1'));
  AssertPointsNear('there', Vec2(0, -100), CurveHandles(Curve)[0].Position);
end;

procedure TTestDrag.TestKeepHandleAtAnchor;
var
  Curve: TEdgeObject;
  Err: string;
begin
  AddPoint('A', '0', '0');
  AddPoint('B', '300', '0');
  Curve := TEdgeObject(Check(FPattern.AddCurve('1', '2', '@waist / 16', '@waist / 8', '180', '50')));
  FPattern.Evaluate;
  AssertTrue(Err, DragHandle(FPattern, Curve, CurveHandles(Curve)[0], Vec2(0.01, 0), Err, True));
  AssertEquals('angle kept', '@waist / 16', FPattern.FormulaText(Curve, 'angle1'));
  AssertEquals('no length', '@waist / 8 - 90', FPattern.FormulaText(Curve, 'length1'));
end;

initialization
  RegisterTest(TTestDrag);

end.
