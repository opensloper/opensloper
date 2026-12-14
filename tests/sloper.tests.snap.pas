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

// Snapping: what a click finds, in priority order, and the operation it records.
// The drawing: A (0, 0), B (100, 0), C (50, -50), D (50, 50); Line_A_B
// along the x axis and Line_C_D crossing it at (50, 0).
unit Sloper.Tests.Snap;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Pattern, Sloper.Editor.Snap;

type
  TTestSnap = class(TOSTestCase)
  private
    FPattern: TPattern;
    function Snap(X, Y: double; const AnchorKey: string = ''): TSnap;
    procedure AssertMakes(const Msg: string; const ASnap: TSnap; const TypeName: string; X, Y: double);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPointComesFirst;
    procedure TestCrossing;
    procedure TestOnEdge;
    procedure TestOnEdgeFromNearerEnd;
    procedure TestHorizontal;
    procedure TestVertical;
    procedure TestAnchorComesFirst;
    procedure TestFree;
    // A line's end in open space is an offset across and down from its start
    procedure TestLineEndOffset;
    procedure TestLineEndKeepsOtherSnaps;
    procedure TestLineEndLevelWithUnmadeStart;
    procedure TestSplitPartsDoNotCross;
    procedure TestDescriptions;
    procedure TestObjectKeys;
    procedure TestCircleOnExistingPoint;
    procedure TestCircleMakesItsCentre;
    procedure TestCircleTooSmall;
    procedure TestRectangleFromCorner;
    procedure TestRectangleEitherWay;
    procedure TestRectangleTooThin;
    procedure TestInPatternUnit;
    procedure TestOutlineOverConstruction;
    // The snap ring's choices (#365)
    procedure TestChoicesLinedUp;
    procedure TestNoChoicesOnSomething;
    procedure TestChoicesForDrop;
    procedure TestDropLeavesOutWhatReadsIt;
    procedure TestDropSnapNeverOnItself;
    procedure TestChoicesAtMostEight;
    procedure TestChosenSnap;
    procedure TestChoicesBothWays;
    procedure TestRingSides;
    procedure TestRingSameSide;
    procedure TestRingNoSides;
    procedure TestRingHandleAt;
    procedure TestRingLeft;
    // The ring for a Line or Curve tool's end (#372)
    procedure TestLineEndChoicesStartFirst;
    procedure TestLineEndChoicesUnmadeStart;
    procedure TestLineEndChoicesOnSomething;
    procedure TestLineClickChoosesBase;
  end;

implementation

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Units, Sloper.Document.PatternDocument,
  Sloper.Editor.ToolEdits, Sloper.Editor.SelectionEdits;

const
  RADIUS = 2;

procedure TTestSnap.SetUp;
begin
  FPattern := TPattern.Create;
  FPattern.AddFreePoint('A', '0', '0');
  FPattern.AddFreePoint('B', '100', '0');
  FPattern.AddFreePoint('C', '50', '50');
  FPattern.AddFreePoint('D', '50', '-50');
  FPattern.AddLine('1', '2');
  FPattern.AddLine('3', '4');
  FPattern.Evaluate;
end;

procedure TTestSnap.TearDown;
begin
  FreeAndNil(FPattern);
end;

function TTestSnap.Snap(X, Y: double; const AnchorKey: string): TSnap;
begin
  Result := FindSnap(FPattern, Vec2(X, Y), RADIUS, AnchorKey);
end;

// The snap adds a point of the expected operation, which evaluates to X, Y
procedure TTestSnap.AssertMakes(const Msg: string; const ASnap: TSnap; const TypeName: string; X, Y: double);
var
  Key: string;
  Added: TPointObject;
begin
  Key := PointFromSnap(FPattern, ASnap);
  if Key = '' then
    Fail(Msg + ': refused: ' + FPattern.LastError);
  FPattern.Evaluate;
  Added := TPointObject(FPattern.FindNode(Key));
  AssertEquals(Msg + ' operation', TypeName, Added.ClassName);
  AssertPointsNear(Msg + ' position', Vec2(X, Y), Added.Position);
end;

procedure TTestSnap.TestPointComesFirst;
var
  Result: TSnap;
begin
  Result := Snap(99, 1);
  AssertTrue('point', Result.Kind = snPoint);
  AssertEquals('2', Result.PointKey);
  AssertEquals('reused, not added', '2', PointFromSnap(FPattern, Result));
  AssertEquals('nothing added', 6, FPattern.ObjectCount);
end;

procedure TTestSnap.TestCrossing;
var
  Result: TSnap;
begin
  Result := Snap(50.6, 0.7);
  AssertTrue('crossing', Result.Kind = snCrossing);
  AssertEquals('first edge', '5', Result.EdgeKey);
  AssertEquals('second edge', '6', Result.OtherEdgeKey);
  AssertEquals('pick', 1, Result.Pick);
  AssertMakes('crossing', Result, 'TIntersectPoint', 50, 0);
end;

procedure TTestSnap.TestOnEdge;
var
  Result: TSnap;
begin
  Result := Snap(20.04, 1);
  AssertTrue('edge', Result.Kind = snEdge);
  AssertEquals('5', Result.EdgeKey);
  AssertFalse('from the start', Result.FromEnd);
  AssertNear('distance', 20.04, Result.Distance);
  AssertMakes('on edge, rounded to 0.1 mm', Result, 'TAlongEdgePoint', 20, 0);
end;

procedure TTestSnap.TestOnEdgeFromNearerEnd;
var
  Result: TSnap;
begin
  Result := Snap(70, -1.5);
  AssertTrue('edge', Result.Kind = snEdge);
  AssertTrue('from the end', Result.FromEnd);
  AssertNear('distance', 30, Result.Distance);
  AssertMakes('from the end', Result, 'TAlongEdgePoint', 70, 0);
end;

procedure TTestSnap.TestHorizontal;
var
  Result: TSnap;
begin
  Result := Snap(130, 0.8);
  AssertTrue('level', Result.Kind = snHorizontal);
  AssertEquals('the nearer of A and B', '2', Result.PointKey);
  AssertNear('distance', 30, Result.Distance);
  AssertNear('to the right', 0, Result.Angle);
  AssertMakes('right of B', Result, 'TOffsetPoint', 130, 0);
  Result := Snap(-40, -1);
  AssertNear('to the left', 180, Result.Angle);
  AssertMakes('left of A', Result, 'TOffsetPoint', -40, 0);
end;

procedure TTestSnap.TestVertical;
var
  Result: TSnap;
begin
  Result := Snap(50.5, -80);
  AssertTrue('square', Result.Kind = snVertical);
  AssertEquals('above D', '4', Result.PointKey);
  AssertNear('distance', 30, Result.Distance);
  AssertNear('up', 90, Result.Angle);
  AssertMakes('above D', Result, 'TOffsetPoint', 50, -80);
end;

procedure TTestSnap.TestAnchorComesFirst;
var
  Result: TSnap;
begin
  // Square to A (0.9 mm off) and level with C (0.4 mm off): C lines up
  // better, but a line from A lines up with A first
  Result := Snap(0.9, 49.6, '1');
  AssertTrue('square to the anchor', Result.Kind = snVertical);
  AssertEquals('1', Result.PointKey);
  Result := Snap(0.9, 49.6);
  AssertTrue('level with C without an anchor', Result.Kind = snHorizontal);
  AssertEquals('3', Result.PointKey);
end;

procedure TTestSnap.TestFree;
var
  Result: TSnap;
begin
  Result := Snap(200.04, 200);
  AssertTrue('free', Result.Kind = snFree);
  AssertMakes('free, rounded', Result, 'TFreePoint', 200, 200);
end;

procedure TTestSnap.TestLineEndOffset;
var
  Start, Finish: TSnap;
  Added: TOffsetPoint;
begin
  Start := Snap(0.5, 0.5);
  Finish := LineEndSnap(Snap(200.04, 230, Start.PointKey), Start);
  AssertTrue('an offset', Finish.Kind = snOffset);
  AssertEquals('from the start point', '1', Finish.PointKey);
  AssertEquals(Format(rsSnapOffset, ['200', '230', 'A']), SnapDescription(FPattern, Finish));
  AssertMakes('across and down', Finish, 'TOffsetPoint', 200, 230);
  Added := TOffsetPoint(FPattern.Objects[FPattern.ObjectCount - 1]);
  AssertEquals('from A', '1', Added.Base);
  AssertTrue('across and down', Added.Mode = omCartesian);
  // A start in open space is not a point yet
  Start := Snap(300, 300);
  Finish := LineEndSnap(Snap(350, 280), Start);
  AssertTrue('an offset from the start to be made', Finish.Kind = snOffset);
  AssertEquals('no point yet', '', Finish.PointKey);
  AssertEquals(Format(rsSnapOffsetStart, ['50', '-20']), SnapDescription(FPattern, Finish));
end;

procedure TTestSnap.TestLineEndKeepsOtherSnaps;
var
  Start: TSnap;
begin
  Start := Snap(0.5, 0.5);
  AssertTrue('a point', LineEndSnap(Snap(99, 1, '1'), Start).Kind = snPoint);
  AssertTrue('an edge', LineEndSnap(Snap(70, -1.5, '1'), Start).Kind = snEdge);
  AssertTrue('level with the start', LineEndSnap(Snap(-60, 0.8, '1'), Start).Kind = snHorizontal);
end;

// A line begun in open space can end level with its start: a Length from
// the start once the click makes it, as the tutorials have it
procedure TTestSnap.TestLineEndLevelWithUnmadeStart;
var
  Start, Finish: TSnap;
  Document: TPatternDocument;
  Click: TToolClick;
  EndKey: string;
  Made: TDraftObject;
begin
  Start := Snap(300, 300);
  AssertTrue('the start is open space', Start.Kind = snFree);
  Finish := FindLineEndSnap(FPattern, Vec2(360, 300.8), RADIUS, Start);
  AssertTrue('level with the start', Finish.Kind = snHorizontal);
  AssertEquals('not a point yet', '', Finish.PointKey);
  AssertEquals(Format(rsSnapRight, ['60 mm', rsSnapTheStart]), SnapDescription(FPattern, Finish));
  // Level with B as well, at x 100: the start comes first
  Finish := FindLineEndSnap(FPattern, Vec2(100.5, 300.6), RADIUS, Start);
  AssertTrue('the start before B', (Finish.Kind = snHorizontal) and (Finish.PointKey = ''));
  Document := TPatternDocument.Create;
  try
    Click := Default(TToolClick);
    Click.Tool := 'line';
    Click.Radius := RADIUS;
    Click.HasStart := True;
    Click.Start := FindSnap(Document.Pattern, Vec2(0, 0), RADIUS);
    Click.StartAt := Vec2(0, 0);
    Click.At := Vec2(400, 0.8);
    AssertTrue('a line', ToolClickStep(Document, Click, EndKey).Done);
    Made := Document.Pattern.FindNode(EndKey) as TDraftObject;
    AssertTrue('an offset point', Made is TOffsetPoint);
    AssertTrue('a Length', TOffsetPoint(Made).Mode = omPolar);
    AssertEquals('from the start', Document.Pattern.FindObject('A').Key, TOffsetPoint(Made).Base);
    AssertEquals('400', Document.Pattern.FormulaText(Made, 'length'));
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestSnap.TestSplitPartsDoNotCross;
var
  First, Second: TSplitPart;
  Result: TSnap;
begin
  FPattern.AddAlongEdgePoint('F', '5', False, amLength, '25');
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge('5', FPattern.FindObject('F').Key, First, Second));
  FPattern.Evaluate;
  Result := Snap(12, 0.5);
  AssertTrue('on an edge, not a crossing of an edge with its own part', Result.Kind = snEdge);
end;

procedure TTestSnap.TestDescriptions;
begin
  AssertEquals(Format(rsSnapPoint, ['B']), SnapDescription(FPattern, Snap(99, 1)));
  AssertEquals(Format(rsSnapCrossing, ['Line_A_B', 'Line_C_D']), SnapDescription(FPattern, Snap(50.6, 0.7)));
  AssertEquals(Format(rsSnapEdge, ['Line_A_B', '30 mm', 'B']), SnapDescription(FPattern, Snap(70, -1.5)));
  AssertEquals(Format(rsSnapRight, ['30 mm', 'B']), SnapDescription(FPattern, Snap(130, 0.8)));
  AssertEquals(Format(rsSnapUp, ['30 mm', 'D']), SnapDescription(FPattern, Snap(50.5, -80)));
  AssertEquals(Format(rsSnapFree, ['200', '200']), SnapDescription(FPattern, Snap(200, 200)));
end;

procedure TTestSnap.TestObjectKeys;
begin
  AssertEquals('a point', '2', string.Join(' ', SnapObjectKeys(Snap(99, 0))));
  AssertEquals('a crossing', '5 6', string.Join(' ', SnapObjectKeys(Snap(50, 0.5))));
  AssertEquals('an edge', '5', string.Join(' ', SnapObjectKeys(Snap(25, 0.5))));
  AssertEquals('lines up with a point', '4', string.Join(' ', SnapObjectKeys(Snap(50, -60))));
  AssertEquals('free', '', string.Join(' ', SnapObjectKeys(Snap(200, 200))));
end;

procedure TTestSnap.TestCircleOnExistingPoint;
var
  Circle: TCircleObject;
  Count: integer;
begin
  Count := FPattern.ObjectCount;
  Circle := CircleFromSnap(FPattern, Snap(0.5, 0.5), Vec2(30.04, 40), erOutline);
  AssertNotNull(FPattern.LastError, Circle);
  AssertEquals('on A', '1', Circle.Centre);
  AssertEquals('rounded to 0.1 mm', '50', FPattern.FormulaText(Circle, 'radius'));
  AssertEquals('only the circle', Count + 1, FPattern.ObjectCount);
end;

procedure TTestSnap.TestCircleMakesItsCentre;
var
  Circle: TCircleObject;
begin
  Circle := CircleFromSnap(FPattern, Snap(200, 200), Vec2(200, 225), erStitch);
  AssertNotNull(FPattern.LastError, Circle);
  FPattern.Evaluate;
  AssertPointsNear('a new free point', Vec2(200, 200), TPointObject(FPattern.FindNode(Circle.Centre)).Position);
  AssertEquals(25, Circle.PropertyValue('radius'), EXACT_TOLERANCE);
  AssertTrue(Circle.Role = erStitch);
end;

procedure TTestSnap.TestCircleTooSmall;
var
  Count: integer;
begin
  Count := FPattern.ObjectCount;
  AssertNull(CircleFromSnap(FPattern, Snap(200, 200), Vec2(200.02, 200), erOutline));
  AssertEquals(rsSnapTooSmall, FPattern.LastError);
  AssertEquals('no centre left behind', Count, FPattern.ObjectCount);
end;

procedure TTestSnap.TestRectangleFromCorner;
var
  Edges: TRectangleEdges;
begin
  AssertTrue(FPattern.LastError, RectangleFromSnap(FPattern, Snap(200, 200), Vec2(320, 260.04), erOutline, Edges));
  FPattern.Evaluate;
  AssertPointsNear('across', Vec2(320, 200), Edges[0].PointAtLength(Edges[0].Length));
  AssertPointsNear('opposite', Vec2(320, 260), Edges[1].PointAtLength(Edges[1].Length));
end;

// Up and to the left of the corner works too
procedure TTestSnap.TestRectangleEitherWay;
var
  Edges: TRectangleEdges;
begin
  AssertTrue(FPattern.LastError, RectangleFromSnap(FPattern, Snap(200, 200), Vec2(150, 170), erOutline, Edges));
  FPattern.Evaluate;
  AssertPointsNear('opposite', Vec2(150, 170), Edges[1].PointAtLength(Edges[1].Length));
end;

procedure TTestSnap.TestRectangleTooThin;
var
  Edges: TRectangleEdges;
  Count: integer;
begin
  Count := FPattern.ObjectCount;
  AssertFalse(RectangleFromSnap(FPattern, Snap(200, 200), Vec2(300, 200.01), erOutline, Edges));
  AssertEquals(rsSnapTooSmall, FPattern.LastError);
  AssertEquals(Count, FPattern.ObjectCount);
end;

// In a cm pattern the read-outs and the formulas written are in cm
procedure TTestSnap.TestInPatternUnit;
var
  Key: string;
  Circle: TCircleObject;
begin
  FPattern.Units := muCentimetre;
  FPattern.Evaluate;
  // B is now at 1000 mm
  AssertEquals(Format(rsSnapEdge, ['Line_A_B', '30 cm', 'B']), SnapDescription(FPattern, Snap(700, -1.5)));
  Key := PointFromSnap(FPattern, Snap(700, -1.5));
  AssertEquals('length along, in cm', '30', FPattern.FormulaText(TDraftObject(FPattern.FindNode(Key)), 'value'));
  Circle := CircleFromSnap(FPattern, Snap(0.5, 0.5), Vec2(0, 123), erConstruction);
  AssertNotNull(FPattern.LastError, Circle);
  AssertEquals('radius to 0.1 cm', '12.3', FPattern.FormulaText(Circle, 'radius'));
  AssertNull('under 0.05 cm is nothing', CircleFromSnap(FPattern, Snap(0.5, 0.5), Vec2(0, 0.4), erConstruction));
end;

// A construction line and an outline part over it are equally near: the
// click goes on the outline, as the user sees it and a tutorial names it
procedure TTestSnap.TestOutlineOverConstruction;
var
  Result: TSnap;
  Part: TDraftObject;
begin
  FPattern.AddFreePoint('E', '60', '0');
  Part := FPattern.AddLine('1', FPattern.FindObject('E').Key, erOutline);
  FPattern.Evaluate;
  Result := Snap(30, 0.5);
  AssertTrue('on an edge', Result.Kind = snEdge);
  AssertEquals('the outline', Part.Key, Result.EdgeKey);
end;

// Below C and D: both are offered, the nearer first, as FindSnap picks it
procedure TTestSnap.TestChoicesLinedUp;
var
  Choices: TSnapArray;
begin
  Choices := SnapChoices(FPattern, Vec2(50.5, 200), RADIUS);
  AssertEquals('two', 2, Length(Choices));
  AssertEquals('C first', '3', Choices[0].PointKey);
  AssertEquals('then D', '4', Choices[1].PointKey);
  AssertEquals('the first is FindSnap''s', Snap(50.5, 200).PointKey, Choices[0].PointKey);
  AssertTrue('square', Choices[1].Kind = snVertical);
  AssertNear('from D', 250, Choices[1].Distance);
  AssertMakes('below D', Choices[1], 'TOffsetPoint', 50, 200);
  AssertEquals('from D', '4', TOffsetPoint(FPattern.Objects[FPattern.ObjectCount - 1]).Base);
  // Level with A and B, beyond Line_A_B's end
  Choices := SnapChoices(FPattern, Vec2(300, 0.5), RADIUS);
  AssertEquals('both', 2, Length(Choices));
  AssertEquals('B first', '2', Choices[0].PointKey);
  AssertTrue('level', Choices[0].Kind = snHorizontal);
end;

// A point, an edge or a crossing wins outright, and open space offers nothing
procedure TTestSnap.TestNoChoicesOnSomething;
begin
  AssertEquals('on a point', 0, Length(SnapChoices(FPattern, Vec2(99, 1), RADIUS)));
  AssertEquals('on an edge', 0, Length(SnapChoices(FPattern, Vec2(20, 1), RADIUS)));
  AssertEquals('on a crossing', 0, Length(SnapChoices(FPattern, Vec2(50.6, 0.7), RADIUS)));
  AssertEquals('in open space', 0, Length(SnapChoices(FPattern, Vec2(300, 300), RADIUS)));
end;

// A drop offers the points on the spot, the last of equals first, as
// FindSnap picks it; the dragged point is left out
procedure TTestSnap.TestChoicesForDrop;
var
  Choices: TSnapArray;
begin
  FPattern.AddFreePoint('B2', '100', '0');
  FPattern.AddFreePoint('E', '0', '30');
  FPattern.Evaluate;
  Choices := SnapChoices(FPattern, Vec2(100.3, 0), RADIUS, '8');
  AssertEquals('B and B2', 2, Length(Choices));
  AssertEquals('B2 first', '7', Choices[0].PointKey);
  AssertEquals('as FindSnap', Snap(100.3, 0).PointKey, Choices[0].PointKey);
  AssertEquals('then B', '2', Choices[1].PointKey);
  AssertTrue('on it', Choices[1].Kind = snPoint);
  // Below A and E: E is the one dragged
  Choices := SnapChoices(FPattern, Vec2(0.5, 300), RADIUS, '8');
  AssertEquals('A only', 1, Length(Choices));
  AssertEquals('A', '1', Choices[0].PointKey);
  // Back on itself, nothing to choose
  AssertEquals('on itself', 0, Length(SnapChoices(FPattern, Vec2(0.5, 30), RADIUS, '8')));
end;

procedure TTestSnap.TestDropLeavesOutWhatReadsIt;
var
  Choices: TSnapArray;
begin
  FPattern.AddFreePoint('E', '200', '0');
  FPattern.AddOffsetPoint('F', '7', omCartesian, '0', '100');
  FPattern.Evaluate;
  // Below E and F, dragging E: F reads it
  Choices := SnapChoices(FPattern, Vec2(200.5, 300), RADIUS, '7');
  AssertEquals('nothing left', 0, Length(Choices));
  // Dragging A, both are offered
  AssertEquals('both', 2, Length(SnapChoices(FPattern, Vec2(200.5, 300), RADIUS, '1')));
end;

// Lined up only with itself, a drop is in open space
procedure TTestSnap.TestDropSnapNeverOnItself;
var
  Drop: TSnap;
begin
  FPattern.AddFreePoint('E', '300', '300');
  FPattern.Evaluate;
  Drop := FindDropSnap(FPattern, Vec2(300.5, 500), RADIUS, '7');
  AssertTrue('free', Drop.Kind = snFree);
  Drop := FindDropSnap(FPattern, Vec2(50.5, 200), RADIUS, '7');
  AssertTrue('square to C', Drop.Kind = snVertical);
  AssertEquals('C', '3', Drop.PointKey);
end;

procedure TTestSnap.TestChoicesAtMostEight;
var
  Index: integer;
  Choices: TSnapArray;
begin
  for Index := 0 to 9 do
    FPattern.AddFreePoint('P' + IntToStr(Index), '500', IntToStr(Index * 100));
  FPattern.Evaluate;
  Choices := SnapChoices(FPattern, Vec2(500.5, 2000), RADIUS);
  AssertEquals('eight', SNAP_CHOICES_MAX, Length(Choices));
  AssertEquals('the nearest first', 'P9', FPattern.FindNode(Choices[0].PointKey).DisplayName);
  AssertEquals('the furthest kept', 'P2', FPattern.FindNode(Choices[7].PointKey).DisplayName);
end;

procedure TTestSnap.TestChosenSnap;
var
  Chosen: TSnap;
begin
  AssertTrue('D is one', ChosenSnap(SnapChoices(FPattern, Vec2(50.5, 200), RADIUS), '4', Chosen));
  AssertEquals('D', '4', Chosen.PointKey);
  AssertFalse('A is not', ChosenSnap(SnapChoices(FPattern, Vec2(50.5, 200), RADIUS), '1', Chosen));
end;

// Where the line through two points crosses the level of a third, the ring
// offers all three
procedure TTestSnap.TestChoicesBothWays;
var
  Pattern: TPattern;
  Choices: TSnapArray;
begin
  Pattern := TPattern.Create;
  try
    Pattern.AddFreePoint('A', '30', '17.5');
    Pattern.AddFreePoint('B', '38.5', '127.5');
    Pattern.AddFreePoint('C', '138.5', '240');
    Pattern.AddFreePoint('E', '30', '157');
    Pattern.Evaluate;
    Choices := SnapChoices(Pattern, Vec2(30.5, 128), RADIUS, '3');
    AssertEquals('A, E and B', 3, Length(Choices));
    // Off B's level, only the line through A and E
    Choices := SnapChoices(Pattern, Vec2(30.5, 140), RADIUS, '3');
    AssertEquals('A and E', 2, Length(Choices));
  finally
    FreeAndNil(Pattern);
  end;
end;

// Choices lined up with points at Bases, from the spot At
function LinedUp(const At: TVec2; const Bases: array of TVec2): TSnapArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Bases));
  for Index := 0 to High(Bases) do
  begin
    if Abs(Bases[Index].X - At.X) < Abs(Bases[Index].Y - At.Y) then
    begin
      Result[Index].Kind := snVertical;
      Result[Index].Position := Vec2(Bases[Index].X, At.Y);
    end
    else
    begin
      Result[Index].Kind := snHorizontal;
      Result[Index].Position := Vec2(At.X, Bases[Index].Y);
    end;
    Result[Index].Base := Bases[Index];
  end;
end;

// Each on the side its point is on, as seen on screen with y down: the
// nearest first, here a point below, then one above and one to the left
procedure TTestSnap.TestRingSides;
var
  Angles: TSnapRingAngles;
begin
  Angles := SnapRingAngles(LinedUp(Vec2(0, 0), [Vec2(0, 20), Vec2(0, -100), Vec2(-50, 0)]));
  AssertEquals(3, Length(Angles));
  AssertNear('below at the bottom', 180, Angles[0]);
  AssertNear('above at the top', 0, Angles[1]);
  AssertNear('left on the left', 270, Angles[2]);
  AssertNear('top is up', -SNAP_RING_RADIUS, SnapRingHandle(Angles[1]).Y);
  AssertNear('left is left', -SNAP_RING_RADIUS, SnapRingHandle(Angles[2]).X);
end;

// Two on the same side sit side by side round it, the nearer on it
procedure TTestSnap.TestRingSameSide;
var
  Angles: TSnapRingAngles;
begin
  Angles := SnapRingAngles(LinedUp(Vec2(0, 0), [Vec2(0, -20), Vec2(0, -100), Vec2(0, -200)]));
  AssertNear('nearest on top', 0, Angles[0]);
  AssertNear('next clockwise', SNAP_RING_SPACING, Angles[1]);
  AssertNear('then anticlockwise', 360 - SNAP_RING_SPACING, Angles[2]);
end;

// Points on the spot have no side: spread evenly
procedure TTestSnap.TestRingNoSides;
var
  Choices: TSnapArray;
  Angles: TSnapRingAngles;
begin
  Choices := nil;
  SetLength(Choices, 2);
  Choices[0].Kind := snPoint;
  Choices[1].Kind := snPoint;
  Angles := SnapRingAngles(Choices);
  AssertNear('first on top', 0, Angles[0]);
  AssertNear('second opposite', 180, Angles[1]);
end;

procedure TTestSnap.TestRingHandleAt;
var
  Angles: TSnapRingAngles;
begin
  Angles := nil;
  SetLength(Angles, 3);
  Angles[0] := 180;
  Angles[1] := 0;
  Angles[2] := 270;
  AssertEquals('on the bottom', 0, SnapRingHandleAt(Angles, SnapRingHandle(180)));
  AssertEquals('on the top', 1, SnapRingHandleAt(Angles, SnapRingHandle(0)));
  AssertEquals('near the left', 2, SnapRingHandleAt(Angles, SnapRingHandle(250)));
  // Just left of straight up is still the top's
  AssertEquals('wraps round', 1, SnapRingHandleAt(Angles, Vec2(-10, -SNAP_RING_RADIUS)));
  AssertEquals('right is none of them', -1, SnapRingHandleAt(Angles, SnapRingHandle(90)));
  AssertEquals('the centre is none', -1, SnapRingHandleAt(Angles, Vec2(2, 2)));
  AssertEquals('too far out is none', -1, SnapRingHandleAt(Angles, Vec2(0, -2 * SNAP_RING_RADIUS)));
  AssertEquals('no handles', -1, SnapRingHandleAt(nil, SnapRingHandle(0)));
end;

procedure TTestSnap.TestRingLeft;
begin
  AssertFalse('on a handle', SnapRingLeft(SnapRingHandle(90)));
  AssertFalse('just inside', SnapRingLeft(Vec2(0, 2 * SNAP_RING_RADIUS - 1)));
  AssertTrue('past twice the radius', SnapRingLeft(Vec2(2 * SNAP_RING_RADIUS + 1, 0)));
end;

// The start comes first, though B lines up more closely, as FindLineEndSnap
// gives it; a start that does not line up keeps the nearest first
procedure TTestSnap.TestLineEndChoicesStartFirst;
var
  Start: TSnap;
  Choices: TSnapArray;
begin
  Start := Snap(0, 0);
  AssertTrue('the start is A', (Start.Kind = snPoint) and (Start.PointKey = '1'));
  // Level with A and B, beyond Line_A_B's end
  Choices := LineEndChoices(FPattern, Vec2(300, 0.5), RADIUS, Start);
  AssertEquals('both', 2, Length(Choices));
  AssertEquals('A first', '1', Choices[0].PointKey);
  AssertEquals('then B', '2', Choices[1].PointKey);
  AssertEquals('the first is FindLineEndSnap''s', FindLineEndSnap(FPattern, Vec2(300, 0.5), RADIUS, Start).PointKey,
    Choices[0].PointKey);
  // Square to B and level with C; A lines up with neither
  Choices := LineEndChoices(FPattern, Vec2(100.5, 50.8), RADIUS, Start);
  AssertEquals('B and C', 2, Length(Choices));
  AssertEquals('B first, the nearer', '2', Choices[0].PointKey);
  // With C the start, C comes first
  Choices := LineEndChoices(FPattern, Vec2(100.5, 50.8), RADIUS, Snap(50, 50));
  AssertEquals('C first', '3', Choices[0].PointKey);
  AssertEquals('then B', '2', Choices[1].PointKey);
  // Lined up with the start alone: one choice, so no ring
  AssertEquals('only A', 1, Length(LineEndChoices(FPattern, Vec2(0.5, 200), RADIUS, Start)));
end;

// A start in open space comes first, with no point
procedure TTestSnap.TestLineEndChoicesUnmadeStart;
var
  Start: TSnap;
  Choices: TSnapArray;
  Angles: TSnapRingAngles;
begin
  Start := Snap(300, 300);
  Choices := LineEndChoices(FPattern, Vec2(100.5, 300.6), RADIUS, Start);
  AssertEquals('the start and B', 2, Length(Choices));
  AssertTrue('level with the start', Choices[0].Kind = snHorizontal);
  AssertEquals('not a point yet', '', Choices[0].PointKey);
  AssertTrue('square to B', (Choices[1].Kind = snVertical) and (Choices[1].PointKey = '2'));
  // The start's handle is on its side, the right; B's at the top
  Angles := SnapRingAngles(Choices);
  AssertNear('the start on the right', 90, Angles[0]);
  AssertNear('B on top', 0, Angles[1]);
end;

procedure TTestSnap.TestLineEndChoicesOnSomething;
var
  Start: TSnap;
begin
  Start := Snap(300, 300);
  AssertEquals('on a point', 0, Length(LineEndChoices(FPattern, Vec2(99, 1), RADIUS, Start)));
  AssertEquals('on an edge', 0, Length(LineEndChoices(FPattern, Vec2(20, 1), RADIUS, Start)));
  AssertEquals('in open space', 0, Length(LineEndChoices(FPattern, Vec2(200, 200), RADIUS, Start)));
end;

// A line's end placed from the point chosen, not the start; a point that is
// not a choice is refused
procedure TTestSnap.TestLineClickChoosesBase;
var
  Document: TPatternDocument;
  Click: TToolClick;
  Edit: TSelectionEdit;
  EndKey: string;
  Made: TDraftObject;
begin
  Document := TPatternDocument.Create;
  try
    Document.Pattern.AddFreePoint('A', '0', '0');
    Document.Pattern.AddFreePoint('B', '100', '0');
    Document.Pattern.AddFreePoint('C', '200', '-100');
    Document.Pattern.Evaluate;
    Click := Default(TToolClick);
    Click.Tool := 'line';
    Click.Radius := RADIUS;
    Click.HasStart := True;
    Click.Start := FindSnap(Document.Pattern, Vec2(0, 0), RADIUS);
    Click.StartAt := Vec2(0, 0);
    // Level with A and straight below C
    Click.At := Vec2(200.5, 0);
    Click.Base := '3';
    Edit := ToolClickStep(Document, Click, EndKey);
    AssertTrue('a line', Edit.Done);
    Made := Document.Pattern.FindNode(EndKey) as TDraftObject;
    AssertTrue('an offset point', Made is TOffsetPoint);
    AssertEquals('from C, not the start', '3', TOffsetPoint(Made).Base);
    AssertPointsNear('below C, level with A', Vec2(200, 0), TPointObject(Made).Position);
    // Without a base, from the start
    Click.Start := FindSnap(Document.Pattern, Vec2(0, 0), RADIUS);
    Click.At := Vec2(300.5, 0.8);
    Click.Base := '';
    AssertTrue('a line', ToolClickStep(Document, Click, EndKey).Done);
    AssertEquals('from the start', '1', TOffsetPoint(Document.Pattern.FindNode(EndKey)).Base);
    // B is not lined up with this spot
    Click.At := Vec2(400.5, 300.8);
    Click.Base := '2';
    Edit := ToolClickStep(Document, Click, EndKey);
    AssertFalse('refused', Edit.Done);
    AssertEquals('says why', Format(rsToolNotAChoice, ['B']), Edit.Message);
  finally
    FreeAndNil(Document);
  end;
end;

initialization
  RegisterTest(TTestSnap);

end.
