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

// Offset edges along a run of edges: mitred and trimmed corners, inside and
// outside a piece, failing when the offset collapses, and ends limited by
// edges.
unit Sloper.Tests.OffsetRun;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Pattern, Sloper.Core.Draft,
  Sloper.Core.Piece;

type
  TTestOffsetRun = class(TPatternTestCase)
  private
    FLoaded: TPattern;
    function Run(const Keys: array of string; const Reversed: array of boolean): TRunEdgeArray;
    // A (0, 0) to B (100, 0) to C (100, 100): right, then down the screen
    function Corner(out First, Second: string): TRunEdgeArray;
    function Square: TPieceObject;
    function RightmostX(Edge: TEdgeObject): double;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  public
    function Line(const A, B: string): string;
  published
    procedure TestOuterCornerMitres;
    procedure TestInnerCornerTrims;
    procedure TestReversedEdgeFollowsRun;
    procedure TestGapIsInvalid;
    procedure TestSharpCornerBevels;
    procedure TestInnerCornerTooTightCollapses;
    // A short part between two inner corners' offsets is left out, as the
    // step out to a button extension is under a facing
    procedure TestSwallowedPartIsLeftOut;
    procedure TestSwallowedCurveJoin;
    procedure TestTightCurveCollapses;
    procedure TestCurveWithRoomStaysValid;
    // A handle of zero length has no derivative at its end, but the curve
    // still has a direction there, so all of it is offset
    procedure TestZeroHandleOffsetAllAlong;
    procedure TestClosedRunJoinsAtItsStart;
    procedure TestFollowsMeasurements;
    procedure TestChainOrdersEdges;
    procedure TestChainRefusesBranch;
    procedure TestPieceRunInside;
    procedure TestPieceRunOutside;
    procedure TestPieceRunWrapsRound;
    procedure TestPieceRunNeedsOneStretch;
    procedure TestInsideStitchJoinsItsPiece;
    procedure TestRunRoundTrip;
    procedure TestSingleEdgeWrittenAsBefore;
    procedure TestLimitsTrimTheEnds;
    procedure TestLimitsCarryTheEndsOn;
    procedure TestLimitOnASlant;
    procedure TestLimitMissedIsInvalid;
    procedure TestLimitsRoundTrip;
  end;

implementation

uses
  Sloper.Core.EvalTypes, Sloper.Core.PatternFile, Sloper.Core.PieceDetect;

procedure TTestOffsetRun.SetUp;
begin
  inherited SetUp;
end;

procedure TTestOffsetRun.TearDown;
begin
  inherited TearDown;
  FreeAndNil(FLoaded);
end;

function TTestOffsetRun.Line(const A, B: string): string;
begin
  Result := FPattern.AddLine(A, B, erOutline).Key;
end;

function TTestOffsetRun.Run(const Keys: array of string; const Reversed: array of boolean): TRunEdgeArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Keys));
  for Index := 0 to High(Keys) do
  begin
    Result[Index].EdgeKey := Keys[Index];
    Result[Index].Reversed := Reversed[Index];
  end;
end;

function TTestOffsetRun.Corner(out First, Second: string): TRunEdgeArray;
var
  B: string;
begin
  B := AddPoint('B', 100, 0).Key;
  First := Line(AddPoint('A', 0, 0).Key, B);
  Second := Line(B, AddPoint('C', 100, 100).Key);
  Result := Run([First, Second], [False, False]);
end;

// 100 mm square from (0, 0), as a piece
function TTestOffsetRun.Square: TPieceObject;
var
  Edges: TRectangleEdges;
  Path: TPiecePath;
  Reason: string;
begin
  AssertTrue(FPattern.LastError, FPattern.AddRectangle(AddPoint('O', 0, 0).Key, '100', '100', erOutline, Edges));
  FPattern.Evaluate;
  AssertTrue(Reason, DetectPiecePath(FPattern, Vec2(50, 50), Path, Reason));
  Result := FPattern.AddPiece('Square', Path, '10');
  FPattern.Evaluate;
end;

function TTestOffsetRun.RightmostX(Edge: TEdgeObject): double;
var
  Point: TVec2;
begin
  Result := -1e9;
  for Point in Edge.Flatten(0.05) do
    if Point.X > Result then
      Result := Point.X;
end;

procedure TTestOffsetRun.TestOuterCornerMitres;
var
  First, Second: string;
  Edge: TOffsetEdge;
begin
  // Left of travelling right is up; left of travelling down is to the right
  Edge := FPattern.AddOffsetRun(Corner(First, Second), '10', osLeft);
  AssertNotNull(FPattern.LastError, Edge);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertPointsNear('start', Vec2(0, -10), Edge.PointAtLength(0));
  AssertPointsNear('mitre', Vec2(110, -10), Edge.PointAtLength(110));
  AssertPointsNear('end', Vec2(110, 100), Edge.PointAtLength(Edge.Length));
  AssertEquals(220, Edge.Length, FINE_TOLERANCE);
end;

procedure TTestOffsetRun.TestInnerCornerTrims;
var
  First, Second: string;
  Edge: TOffsetEdge;
begin
  Edge := FPattern.AddOffsetRun(Corner(First, Second), '10', osRight);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertPointsNear('start', Vec2(0, 10), Edge.PointAtLength(0));
  AssertPointsNear('trimmed corner', Vec2(90, 10), Edge.PointAtLength(90));
  AssertPointsNear('end', Vec2(90, 100), Edge.PointAtLength(Edge.Length));
  AssertEquals(180, Edge.Length, FINE_TOLERANCE);
end;

procedure TTestOffsetRun.TestReversedEdgeFollowsRun;
var
  B: string;
  Edge: TOffsetEdge;
begin
  B := AddPoint('B', 100, 0).Key;
  // The second edge is drawn from C up to B
  Edge := FPattern.AddOffsetRun(Run([Line(AddPoint('A', 0, 0).Key, B), Line(AddPoint('C', 100, 100).Key, B)], [False, True]), '10', osLeft);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertPointsNear('end', Vec2(110, 100), Edge.PointAtLength(Edge.Length));
  AssertEquals(220, Edge.Length, FINE_TOLERANCE);
end;

procedure TTestOffsetRun.TestGapIsInvalid;
var
  Edge: TOffsetEdge;
begin
  Edge := FPattern.AddOffsetRun(Run([Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key), Line(AddPoint('C', 120, 0).Key, AddPoint('D', 120, 100).Key)],
    [False, False]), '10', osLeft);
  FPattern.Evaluate;
  AssertTrue(Edge.State = esInvalid);
  AssertEquals(Format(rsDraftRunGap, ['Line_A_B', 'Line_C_D']), Edge.Message);
end;

// Back almost the way it came: the mitre would reach far out, so it is cut off
procedure TTestOffsetRun.TestSharpCornerBevels;
var
  B: string;
  Edge: TOffsetEdge;
begin
  B := AddPoint('B', 100, 0).Key;
  Edge := FPattern.AddOffsetRun(Run([Line(AddPoint('A', 0, 0).Key, B), Line(B, AddPoint('C', 0, -5).Key)], [False, False]), '10', osRight);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  // A mitre would reach about 400 mm out; the second edge's own offset starts
  // half a millimetre past the corner
  AssertTrue('cut off at the corner, not out past it', RightmostX(Edge) <= 101);
end;

// A 5 mm first edge cannot take a 10 mm offset on its inner side
procedure TTestOffsetRun.TestInnerCornerTooTightCollapses;
var
  B: string;
  Edge: TOffsetEdge;
begin
  B := AddPoint('B', 5, 0).Key;
  Edge := FPattern.AddOffsetRun(Run([Line(AddPoint('A', 0, 0).Key, B), Line(B, AddPoint('C', 5, 100).Key)], [False, False]), '10', osRight);
  FPattern.Evaluate;
  AssertTrue(Edge.State = esInvalid);
  AssertEquals(Format(rsDraftOffsetCollapses, ['Line_B_C']), Edge.Message);
end;

procedure TTestOffsetRun.TestSwallowedPartIsLeftOut;
var
  B, C: string;
  Edge: TOffsetEdge;
begin
  B := AddPoint('B', 100, 0).Key;
  C := AddPoint('C', 110, 0).Key;
  Edge := FPattern.AddOffsetRun(Run([Line(AddPoint('A', 0, 0).Key, B), Line(B, C), Line(C, AddPoint('D', 110, 200).Key)], [False, False, False]), '30',
    osRight);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertPointsNear('starts as before', Vec2(0, 30), Edge.PointAtLength(0));
  AssertPointsNear('turns where the outer offsets cross', Vec2(80, 30), Edge.PointAtLength(80));
  AssertPointsNear('ends as before', Vec2(80, 200), Edge.PointAtLength(Edge.Length));
  AssertNear('without the short part', 250, Edge.Length);
end;

// A curve running into a short straight step, as a neckline into a button
// extension: the curve's offset is cut where the next long part's crosses it
procedure TTestOffsetRun.TestSwallowedCurveJoin;
var
  B, C: string;
  Curve: TCurveObject;
  Edge: TOffsetEdge;
begin
  B := AddPoint('B', 100, 100).Key;
  C := AddPoint('C', 110, 100).Key;
  // From the top, leaving straight down and arriving travelling right
  Curve := FPattern.AddCurve(AddPoint('A', 30, 0).Key, B, '270', '50', '180', '40', erOutline);
  Edge := FPattern.AddOffsetRun(Run([Curve.Key, Line(B, C), Line(C, AddPoint('D', 110, 300).Key)], [False, False, False]), '30', osRight);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertPointsNear('ends down the long part', Vec2(80, 300), Edge.PointAtLength(Edge.Length));
  AssertNear('the corner on the curve''s offset', 80, Edge.PointAtLength(Edge.Length - 170).X, LOOSE_TOLERANCE);
  AssertNear('level with the step''s offset', 130, Edge.PointAtLength(Edge.Length - 170).Y, 0.5);
end;

procedure TTestOffsetRun.TestTightCurveCollapses;
var
  Arc: TArcObject;
  Edge: TOffsetEdge;
begin
  Arc := FPattern.AddArc(AddPoint('O', 0, 0).Key, '5', '0', '180', erOutline);
  // Anticlockwise, the left side is towards the centre
  Edge := FPattern.AddOffsetEdge(Arc.Key, '10', osLeft);
  FPattern.Evaluate;
  AssertTrue(Edge.State = esInvalid);
  AssertEquals(Format(rsDraftOffsetCollapses, [Arc.DisplayName]), Edge.Message);
end;

procedure TTestOffsetRun.TestCurveWithRoomStaysValid;
var
  Arc: TArcObject;
  Edge: TOffsetEdge;
begin
  Arc := FPattern.AddArc(AddPoint('O', 0, 0).Key, '5', '0', '180', erOutline);
  Edge := FPattern.AddOffsetEdge(Arc.Key, '10', osRight);
  FPattern.Evaluate;
  AssertTrue('away from the centre', Edge.State = esValid);
  AssertEquals(15, Distance(Edge.PointAtLength(Edge.Length / 2), Vec2(0, 0)), LOOSE_TOLERANCE);
end;

procedure TTestOffsetRun.TestZeroHandleOffsetAllAlong;
var
  A, B: string;
  Curve: TCurveObject;
  Edge: TOffsetEdge;
  Index: integer;
  Along: double;
begin
  A := AddPoint('A', 0, 0).Key;
  B := AddPoint('B', 100, 0).Key;
  Curve := FPattern.AddCurve(A, B, '60', '0', '120', '0', erOutline);
  Edge := FPattern.AddOffsetEdge(Curve.Key, '10', osLeft);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertEquals('from the start', 10, Distance(Edge.PointAtLength(0), Vec2(0, 0)), LOOSE_TOLERANCE);
  AssertEquals('to the end', 10, Distance(Edge.PointAtLength(Edge.Length), Vec2(100, 0)), LOOSE_TOLERANCE);
  // Both handles are zero here, so the curve is the straight line
  for Index := 0 to 10 do
  begin
    Along := Edge.Length * Index / 10;
    AssertEquals('parallel', 10, Abs(Edge.PointAtLength(Along).Y), LOOSE_TOLERANCE);
  end;
end;

procedure TTestOffsetRun.TestClosedRunJoinsAtItsStart;
var
  Piece: TPieceObject;
  Keys: TStringArray;
  Index: integer;
  Edges: TRunEdgeArray;
  Side: TOffsetSide;
  Edge: TOffsetEdge;
begin
  Piece := Square;
  Keys := nil;
  for Index := 0 to High(Piece.Path) do
    Insert(Piece.Path[Index].EdgeKey, Keys, Length(Keys));
  AssertTrue(FPattern.LastError, FPattern.PieceRun(Piece, Keys, True, Edges, Side));
  Edge := FPattern.AddOffsetRun(Edges, '10', Side);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertEquals('an 80 mm square', 320, Edge.Length, FINE_TOLERANCE);
  AssertPointsNear('closed', Edge.PointAtLength(0), Edge.PointAtLength(Edge.Length));
end;

procedure TTestOffsetRun.TestFollowsMeasurements;
var
  First, Second: string;
  Edge: TOffsetEdge;
begin
  Edge := FPattern.AddOffsetRun(Corner(First, Second), '10', osLeft);
  FPattern.Evaluate;
  AssertTrue(FPattern.SetFormula(FPattern.FindObject('C'), 'y', '50'));
  FPattern.Evaluate;
  AssertEquals(170, Edge.Length, FINE_TOLERANCE);
end;

// Followed the way the first edge given is drawn, here C up to B
procedure TTestOffsetRun.TestChainOrdersEdges;
var
  AB, CB, CD: string;
  Edges: TRunEdgeArray;
begin
  AB := Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key);
  CB := Line(AddPoint('C', 100, 100).Key, FPattern.FindObject('B').Key);
  CD := Line(FPattern.FindObject('C').Key, AddPoint('D', 0, 100).Key);
  FPattern.Evaluate;
  AssertTrue(FPattern.LastError, FPattern.ChainRun([CB, CD, AB], Edges));
  AssertEquals(3, Length(Edges));
  AssertEquals('D to C', CD, Edges[0].EdgeKey);
  AssertTrue(Edges[0].Reversed);
  AssertEquals('C to B, as drawn', CB, Edges[1].EdgeKey);
  AssertFalse(Edges[1].Reversed);
  AssertEquals('B to A', AB, Edges[2].EdgeKey);
  AssertTrue(Edges[2].Reversed);
end;

procedure TTestOffsetRun.TestChainRefusesBranch;
var
  B: string;
  Edges: TRunEdgeArray;
begin
  B := AddPoint('B', 100, 0).Key;
  Line(AddPoint('A', 0, 0).Key, B);
  Line(AddPoint('C', 200, 0).Key, AddPoint('D', 300, 0).Key);
  // And a branch off B
  Line(B, AddPoint('E', 100, 50).Key);
  Line(B, AddPoint('F', 100, -50).Key);
  FPattern.Evaluate;
  AssertFalse('a gap', FPattern.ChainRun([FPattern.FindObject('Line_A_B').Key, FPattern.FindObject('Line_C_D').Key], Edges));
  AssertEquals(rsPatternRunNotJoined, FPattern.LastError);
  AssertFalse('a branch', FPattern.ChainRun([FPattern.FindObject('Line_A_B').Key, FPattern.FindObject('Line_B_E').Key,
    FPattern.FindObject('Line_B_F').Key], Edges));
  AssertEquals(rsPatternRunNotJoined, FPattern.LastError);
end;

procedure TTestOffsetRun.TestPieceRunInside;
var
  Piece: TPieceObject;
  Edges: TRunEdgeArray;
  Side: TOffsetSide;
  Edge: TOffsetEdge;
begin
  Piece := Square;
  AssertTrue(FPattern.LastError, FPattern.PieceRun(Piece, [Piece.Path[0].EdgeKey], True, Edges, Side));
  Edge := FPattern.AddOffsetRun(Edges, '10', Side);
  FPattern.Evaluate;
  AssertTrue('inside the seam line', PointInPolygon(Edge.PointAtLength(Edge.Length / 2), Piece.Outline));
end;

procedure TTestOffsetRun.TestPieceRunOutside;
var
  Piece: TPieceObject;
  Edges: TRunEdgeArray;
  Side: TOffsetSide;
  Edge: TOffsetEdge;
begin
  Piece := Square;
  AssertTrue(FPattern.PieceRun(Piece, [Piece.Path[1].EdgeKey], False, Edges, Side));
  Edge := FPattern.AddOffsetRun(Edges, '10', Side);
  FPattern.Evaluate;
  AssertFalse('outside the seam line', PointInPolygon(Edge.PointAtLength(Edge.Length / 2), Piece.Outline));
end;

// The last edge of the path and the first are one stretch
procedure TTestOffsetRun.TestPieceRunWrapsRound;
var
  Piece: TPieceObject;
  Edges: TRunEdgeArray;
  Side: TOffsetSide;
begin
  Piece := Square;
  AssertTrue(FPattern.LastError, FPattern.PieceRun(Piece, [Piece.Path[0].EdgeKey, Piece.Path[3].EdgeKey], True, Edges, Side));
  AssertEquals(Piece.Path[3].EdgeKey, Edges[0].EdgeKey);
  AssertEquals(Piece.Path[0].EdgeKey, Edges[1].EdgeKey);
end;

procedure TTestOffsetRun.TestPieceRunNeedsOneStretch;
var
  Piece: TPieceObject;
  Edges: TRunEdgeArray;
  Side: TOffsetSide;
begin
  Piece := Square;
  AssertFalse(FPattern.PieceRun(Piece, [Piece.Path[0].EdgeKey, Piece.Path[2].EdgeKey], True, Edges, Side));
  AssertEquals(rsPatternRunNotJoined, FPattern.LastError);
  AssertFalse('not on the piece', FPattern.PieceRun(Piece, [Line(AddPoint('P', 500, 500).Key, AddPoint('Q', 600, 500).Key)], True, Edges, Side));
end;

// The offset reads only the edges, so a stitch line inside its own piece
// makes no circular reference
procedure TTestOffsetRun.TestInsideStitchJoinsItsPiece;
var
  Piece: TPieceObject;
  Edges: TRunEdgeArray;
  Side: TOffsetSide;
  Edge: TOffsetEdge;
begin
  Piece := Square;
  AssertTrue(FPattern.PieceRun(Piece, [Piece.Path[0].EdgeKey, Piece.Path[1].EdgeKey], True, Edges, Side));
  Edge := FPattern.AddOffsetRun(Edges, '6', Side, erStitch);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertTrue(Piece.Message, Piece.State = esValid);
  AssertEquals(0, Piece.LineMarkingOf(Edge.Key));
end;

procedure TTestOffsetRun.TestRunRoundTrip;
var
  Reason: string;
  Edge, Back: TOffsetEdge;
begin
  Edge := FPattern.AddOffsetRun(Run([Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key), Line(AddPoint('C', 100, 100).Key, FPattern.FindObject('B').Key)],
    [False, True]), '10', osLeft);
  FPattern.Evaluate;
  FLoaded := TPattern.Create;
  AssertTrue(Reason, LoadPatternFromText(FLoaded, SavePatternToText(FPattern), Reason));
  FLoaded.Evaluate;
  Back := TOffsetEdge(FLoaded.FindNode(Edge.Key));
  AssertEquals(2, Length(Back.Run));
  AssertTrue(Back.Run[1].Reversed);
  AssertEquals(Edge.Length, Back.Length, EXACT_TOLERANCE);
  AssertEquals(SavePatternToText(FPattern), SavePatternToText(FLoaded));
  AssertTrue('the run is written out', Pos('"edges"', SavePatternToText(FPattern)) > 0);
end;

procedure TTestOffsetRun.TestSingleEdgeWrittenAsBefore;
begin
  FPattern.AddOffsetEdge(Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key), '10', osLeft);
  AssertEquals(0, Pos('"edges"', SavePatternToText(FPattern)));
end;

// A vertical line at X from Top to Bottom
function VerticalLimit(Test: TTestOffsetRun; X, Top, Bottom: double): string;
begin
  Result := Test.Line(Test.AddPoint('', X, Top).Key, Test.AddPoint('', X, Bottom).Key);
end;

procedure TTestOffsetRun.TestLimitsTrimTheEnds;
var
  Edge: TOffsetEdge;
  Source, StartLimit, EndLimit: string;
begin
  // One statement each: the order a call's arguments are made in is not
  // Pascal's to give, and the limits' points would take the names A and B
  Source := Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key);
  StartLimit := VerticalLimit(Self, 20, -50, 50);
  EndLimit := VerticalLimit(Self, 80, -50, 50);
  Edge := FPattern.AddOffsetRun(Run([Source], [False]), '10', osLeft, erOutline, '', StartLimit, EndLimit);
  AssertNotNull(FPattern.LastError, Edge);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertNear('trimmed at both ends', 60, Edge.Length);
  AssertNear('starts on the start limit', 20, Edge.PointAtLength(0).X);
  AssertNear('ends on the end limit', 80, Edge.PointAtLength(Edge.Length).X);
end;

procedure TTestOffsetRun.TestLimitsCarryTheEndsOn;
var
  Edge: TOffsetEdge;
  Source, StartLimit, EndLimit: string;
begin
  // One statement each: the order a call's arguments are made in is not
  // Pascal's to give, and the limits' points would take the names A and B
  Source := Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key);
  StartLimit := VerticalLimit(Self, -20, -50, 50);
  EndLimit := VerticalLimit(Self, 130, -50, 50);
  Edge := FPattern.AddOffsetRun(Run([Source], [False]), '10', osLeft, erOutline, '', StartLimit, EndLimit);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertNear('carried on at both ends', 150, Edge.Length);
  AssertNear('back to the start limit', -20, Edge.PointAtLength(0).X);
  AssertNear('on to the end limit', 130, Edge.PointAtLength(Edge.Length).X);
  AssertTrue('still straight', Edge.IsStraight);
end;

// The end is exactly on the limit, so a point there can split it
procedure TTestOffsetRun.TestLimitOnASlant;
var
  Edge: TOffsetEdge;
  Limit: TEdgeObject;
  Source: string;
  Position, Offset: double;
begin
  Source := Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key);
  Limit := TEdgeObject(FPattern.FindNode(Line(AddPoint('', 90, -50).Key, AddPoint('', 120, 50).Key)));
  Edge := FPattern.AddOffsetRun(Run([Source], [False]), '10', osLeft, erOutline, '', '', Limit.Key);
  FPattern.Evaluate;
  AssertTrue(Edge.Message, Edge.State = esValid);
  Limit.Locate(Edge.PointAtLength(Edge.Length), Position, Offset);
  AssertTrue('on the limit', Offset < 1e-6);
  AssertNear('the start as it was', 0, Edge.PointAtLength(0).X);
end;

procedure TTestOffsetRun.TestLimitMissedIsInvalid;
var
  Edge: TOffsetEdge;
  Source, EndLimit: string;
begin
  Source := Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key);
  EndLimit := VerticalLimit(Self, 130, 30, 50);
  Edge := FPattern.AddOffsetRun(Run([Source], [False]), '10', osLeft, erOutline, '', '', EndLimit);
  FPattern.Evaluate;
  AssertTrue('invalid', Edge.State = esInvalid);
  AssertTrue(Edge.Message, Pos('does not reach', Edge.Message) > 0);
end;

procedure TTestOffsetRun.TestLimitsRoundTrip;
var
  Reason, Source, StartLimit, EndLimit: string;
  Edge, Back: TOffsetEdge;
begin
  // One statement each: the order a call's arguments are made in is not
  // Pascal's to give, and the limits' points would take the names A and B
  Source := Line(AddPoint('A', 0, 0).Key, AddPoint('B', 100, 0).Key);
  StartLimit := VerticalLimit(Self, 20, -50, 50);
  EndLimit := VerticalLimit(Self, 80, -50, 50);
  Edge := FPattern.AddOffsetRun(Run([Source], [False]), '10', osLeft, erOutline, '', StartLimit, EndLimit);
  FPattern.Evaluate;
  FLoaded := TPattern.Create;
  AssertTrue(Reason, LoadPatternFromText(FLoaded, SavePatternToText(FPattern), Reason));
  FLoaded.Evaluate;
  Back := TOffsetEdge(FLoaded.FindNode(Edge.Key));
  AssertEquals('start limit', Edge.StartLimit, Back.StartLimit);
  AssertEquals('end limit', Edge.EndLimit, Back.EndLimit);
  AssertNear('the same length', Edge.Length, Back.Length);
  AssertEquals(SavePatternToText(FPattern), SavePatternToText(FLoaded));
end;

initialization
  RegisterTest(TTestOffsetRun);
end.
