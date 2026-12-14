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

// Moving an edge's end to another point.
unit Sloper.Tests.Reconnect;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Draft, Sloper.Core.Geometry, Sloper.Core.Pattern, Sloper.Core.Piece;

type
  TTestReconnect = class(TPatternTestCase)
  private
    FA, FB, FC: string;
    FLine: TEdgeObject;
    procedure Reconnect(Edge: TEdgeObject; AtStart: boolean; const Point: string);
    procedure AssertRefused(const Message: string; Edge: TEdgeObject; AtStart: boolean; const Point: string);
    procedure AssertEnds(Edge: TEdgeObject; const StartKey, EndKey: string);
    procedure AssertLength(Expected: double; Edge: TEdgeObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestLineEnd;
    procedure TestLineStart;
    procedure TestOwnEndChangesNothing;
    procedure TestKeepsUsersAndRole;
    procedure TestGivenNameStays;
    procedure TestLaterPoint;
    procedure TestCurveKeepsHandles;
    procedure TestPathEnds;
    procedure TestPathNodeRefused;
    procedure TestSplitPart;
    procedure TestPartOfPart;
    procedure TestAtSplitRefused;
    procedure TestOffsetFollows;
    procedure TestCopyFollows;
    procedure TestCopyRefused;
    procedure TestCornerRefused;
    procedure TestOtherCornerEnd;
    procedure TestNoEndsRefused;
    procedure TestLockedRefused;
    procedure TestSameEndsRefused;
    procedure TestCircleRefused;
    procedure TestNotAPointRefused;
    procedure TestRefusalForNewPoint;
    procedure TestRepeatPoint;
    procedure TestPieceGapAndClosed;
    procedure TestSavesAndLoads;
  end;

implementation

uses
  SysUtils, Sloper.Core.EvalTypes, Sloper.Core.PatternFile, Sloper.Core.PieceDetect, Sloper.Core.Reconnect, Sloper.Core.Transform;

procedure TTestReconnect.SetUp;
begin
  inherited SetUp;
  FA := AddPoint('A', 0, 0).Key;
  FB := AddPoint('B', 100, 0).Key;
  FC := AddPoint('C', 0, 50).Key;
  FLine := FPattern.AddLine(FA, FB, erOutline);
  FPattern.Evaluate;
end;

procedure TTestReconnect.TearDown;
begin
  inherited TearDown;
end;

procedure TTestReconnect.Reconnect(Edge: TEdgeObject; AtStart: boolean; const Point: string);
begin
  AssertTrue(FPattern.LastError, FPattern.ReconnectEdge(Edge, AtStart, Point));
  FPattern.Evaluate;
end;

procedure TTestReconnect.AssertRefused(const Message: string; Edge: TEdgeObject; AtStart: boolean; const Point: string);
var
  Before: string;
begin
  FPattern.Evaluate;
  Before := SavePatternToText(FPattern, False);
  AssertEquals(Message, ReconnectRefusal(FPattern, Edge, AtStart, Point));
  AssertFalse('refused', FPattern.ReconnectEdge(Edge, AtStart, Point));
  AssertEquals(Message, FPattern.LastError);
  AssertEquals('unchanged', Before, SavePatternToText(FPattern, False));
end;

procedure TTestReconnect.AssertEnds(Edge: TEdgeObject; const StartKey, EndKey: string);
begin
  AssertEquals(Edge.DisplayName + ' start', StartKey, Edge.StartKey);
  AssertEquals(Edge.DisplayName + ' end', EndKey, Edge.EndKey);
end;

procedure TTestReconnect.AssertLength(Expected: double; Edge: TEdgeObject);
begin
  AssertTrue(Edge.Message, Edge.State = esValid);
  AssertNear(Edge.DisplayName, Expected, Edge.Length);
end;

procedure TTestReconnect.TestLineEnd;
begin
  Reconnect(FLine, False, FC);
  AssertEnds(FLine, FA, FC);
  AssertLength(50, FLine);
  AssertEquals('Line_A_C', FLine.DisplayName);
  AssertNotNull('the old point stays', FPattern.FindNode(FB));
end;

procedure TTestReconnect.TestLineStart;
begin
  Reconnect(FLine, True, FC);
  AssertEnds(FLine, FC, FB);
  AssertEquals('Line_C_B', FLine.DisplayName);
end;

procedure TTestReconnect.TestOwnEndChangesNothing;
var
  Before: string;
begin
  Before := SavePatternToText(FPattern, False);
  Reconnect(FLine, False, FB);
  AssertEquals(Before, SavePatternToText(FPattern, False));
end;

procedure TTestReconnect.TestKeepsUsersAndRole;
var
  Key, Along, Reader: string;
begin
  Key := FLine.Key;
  Along := FPattern.AddAlongEdgePoint('P', Key, False, amRatio, '0.5').Key;
  Reader := FPattern.AddFreePoint('R', 'Line_A_B.length', '0').Key;
  Reconnect(FLine, False, FC);
  AssertEquals(Key, FLine.Key);
  AssertTrue(FLine.Role = erOutline);
  AssertPointsNear('halfway', Vec2(0, 25), TPointObject(FPattern.FindNode(Along)).Position);
  AssertPointsNear('reads it', Vec2(50, 0), TPointObject(FPattern.FindNode(Reader)).Position);
  AssertEquals('Line_A_C.length', FPattern.FormulaText(FPattern.FindNode(Reader), 'x'));
end;

procedure TTestReconnect.TestGivenNameStays;
begin
  AssertTrue(FPattern.Rename(FLine, 'Hem'));
  Reconnect(FLine, False, FC);
  AssertEquals('Hem', FLine.DisplayName);
end;

// The file lists each object after its inputs
procedure TTestReconnect.TestLaterPoint;
var
  Later, Text, Err: string;
  Loaded: TPattern;
begin
  Later := AddPoint('L', 30, 40).Key;
  Reconnect(FLine, False, Later);
  AssertLength(50, FLine);
  Text := SavePatternToText(FPattern, False);
  Loaded := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromText(Loaded, Text, Err));
    AssertEquals(Text, SavePatternToText(Loaded, False));
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestReconnect.TestCurveKeepsHandles;
var
  Curve: TCurveObject;
begin
  Curve := FPattern.AddCurve(FA, FB, '45', '20', '135', '30');
  Reconnect(Curve, False, FC);
  AssertEnds(Curve, FA, FC);
  AssertEquals('Curve_A_C', Curve.DisplayName);
  AssertEquals('135', FPattern.FormulaText(Curve, 'angle2'));
  AssertEquals('30', FPattern.FormulaText(Curve, 'length2'));
  AssertPointsNear('ends there', Vec2(0, 50), Curve.PointAtLength(Curve.Length), LOOSE_TOLERANCE);
end;

procedure TTestReconnect.TestPathEnds;
var
  Path: TCurvePathObject;
  D: string;
begin
  D := AddPoint('D', 100, 100).Key;
  Path := FPattern.AddCurvePath([FA, FC, FB], ['0', '0', '0'], ['', '10', '10'], ['10', '10', '']);
  AssertNotNull(FPattern.LastError, Path);
  Reconnect(Path, False, D);
  AssertEquals(D, Path.NodeKeys[2]);
  AssertEnds(Path, FA, D);
  Reconnect(Path, True, FB);
  AssertEquals(FB, Path.NodeKeys[0]);
  AssertPointsNear('starts there', Vec2(100, 0), Path.PointAtLength(0));
end;

procedure TTestReconnect.TestPathNodeRefused;
var
  Path: TCurvePathObject;
begin
  Path := FPattern.AddCurvePath([FA, FC, FB], ['0', '0', '0'], ['', '10', '10'], ['10', '10', '']);
  AssertRefused(Format(rsReconnectNode, [Path.DisplayName, 'C']), Path, False, FC);
end;

procedure TTestReconnect.TestSplitPart;
var
  First, Second: TSplitPart;
  Middle: string;
begin
  Middle := FPattern.AddAlongEdgePoint('M', FLine.Key, False, amRatio, '0.5').Key;
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge(FLine.Key, Middle, First, Second));
  Reconnect(Second, False, FC);
  AssertEnds(FLine, FA, FC);
  AssertEnds(First, FA, Middle);
  AssertEnds(Second, Middle, FC);
  AssertEquals('Line_M_C', Second.DisplayName);
  AssertLength(25, Second);
  Reconnect(FLine, True, FB);
  AssertEnds(First, FB, Middle);
end;

procedure TTestReconnect.TestPartOfPart;
var
  First, Second, Inner, Outer: TSplitPart;
  Middle, Quarter: string;
begin
  Middle := FPattern.AddAlongEdgePoint('M', FLine.Key, False, amRatio, '0.5').Key;
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge(FLine.Key, Middle, First, Second));
  Quarter := FPattern.AddAlongEdgePoint('Q', Second.Key, False, amRatio, '0.5').Key;
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge(Second.Key, Quarter, Inner, Outer));
  Reconnect(Outer, False, FC);
  AssertEnds(FLine, FA, FC);
  AssertEnds(Second, Middle, FC);
  AssertEnds(Outer, Quarter, FC);
end;

procedure TTestReconnect.TestAtSplitRefused;
var
  First, Second: TSplitPart;
  Middle: string;
begin
  Middle := FPattern.AddAlongEdgePoint('M', FLine.Key, False, amRatio, '0.5').Key;
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge(FLine.Key, Middle, First, Second));
  AssertRefused(Format(rsReconnectAtSplit, [First.DisplayName]), First, False, FC);
  AssertRefused(Format(rsReconnectAtSplit, [Second.DisplayName]), Second, True, FC);
end;

procedure TTestReconnect.TestOffsetFollows;
var
  Offset: TOffsetEdge;
begin
  Offset := FPattern.AddOffsetEdge(FLine.Key, '5', osLeft);
  Reconnect(FLine, False, FC);
  AssertEnds(Offset, FA, FC);
  AssertLength(50, Offset);
end;

procedure TTestReconnect.TestCopyFollows;
var
  Spec: TTransformSpec;
  Transform: TTransformObject;
  Copied: TDraftObject;
  CopyOfC: string;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Sources := [FLine.Key, FC];
  Spec.DX := '0';
  Spec.DY := '200';
  Transform := FPattern.AddTransform(Spec);
  AssertNotNull(FPattern.LastError, Transform);
  CopyOfC := '';
  for Copied in FPattern.CopiesOf(Transform) do
    if (Copied is TPointCopy) and (TPointCopy(Copied).Source = FC) then
      CopyOfC := Copied.Key;
  Reconnect(FLine, False, FC);
  for Copied in FPattern.CopiesOf(Transform) do
    if Copied is TEdgeCopy then
    begin
      AssertEquals(CopyOfC, TEdgeCopy(Copied).EndKey);
      AssertLength(50, TEdgeCopy(Copied));
    end;
end;

procedure TTestReconnect.TestCopyRefused;
var
  Spec: TTransformSpec;
  Transform: TTransformObject;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Sources := [FLine.Key];
  Spec.DX := '0';
  Spec.DY := '200';
  Transform := FPattern.AddTransform(Spec);
  AssertRefused(Format(rsReconnectCopied, [Transform.DisplayName, FLine.DisplayName]), FLine, False, FC);
  AssertEquals('a new point is not copied either', Format(rsReconnectCopied, [Transform.DisplayName, FLine.DisplayName]),
    ReconnectRefusal(FPattern, FLine, False, ''));
end;

procedure TTestReconnect.TestCornerRefused;
var
  Arc: TCornerArc;
  Other: TLineObject;
begin
  Other := FPattern.AddLine(FB, AddPoint('D', 100, 100).Key);
  FPattern.Evaluate;
  Arc := FPattern.AddRoundCorner(FLine.Key, Other.Key, '10');
  AssertNotNull(FPattern.LastError, Arc);
  AssertRefused(Format(rsReconnectCorner, [Arc.DisplayName, FLine.DisplayName]), FLine, False, FC);
  AssertRefused(Format(rsReconnectCorner, [Arc.DisplayName, Other.DisplayName]), Other, True, FC);
end;

procedure TTestReconnect.TestOtherCornerEnd;
var
  Arc: TCornerArc;
begin
  Arc := FPattern.AddRoundCorner(FLine.Key, FPattern.AddLine(FB, AddPoint('D', 100, 100).Key).Key, '10');
  AssertNotNull(FPattern.LastError, Arc);
  Reconnect(FLine, True, FC);
  AssertEnds(FLine, FC, FB);
  AssertTrue(Arc.Message, Arc.State = esValid);
end;

procedure TTestReconnect.TestNoEndsRefused;
var
  Circle: TCircleObject;
  Offset: TOffsetEdge;
begin
  Circle := FPattern.AddCircle(FA, '10');
  Offset := FPattern.AddOffsetEdge(FLine.Key, '5', osLeft);
  AssertRefused(Format(rsReconnectNoEnds, [Circle.DisplayName]), Circle, False, FC);
  AssertRefused(Format(rsReconnectNoEnds, [Offset.DisplayName]), Offset, False, FC);
end;

procedure TTestReconnect.TestLockedRefused;
begin
  AssertTrue(FPattern.SetLocked(FLine, True));
  AssertRefused(Format(rsPatternLocked, [FLine.DisplayName]), FLine, False, FC);
end;

procedure TTestReconnect.TestSameEndsRefused;
begin
  AssertRefused(Format(rsReconnectSameEnds, [FLine.DisplayName, 'A']), FLine, False, FA);
end;

procedure TTestReconnect.TestCircleRefused;
var
  OnLine: string;
begin
  OnLine := FPattern.AddAlongEdgePoint('P', FLine.Key, False, amRatio, '0.5').Key;
  AssertRefused(Format(rsPatternCycle, [FLine.DisplayName, 'P', 'P', FLine.DisplayName]), FLine, False, OnLine);
end;

procedure TTestReconnect.TestNotAPointRefused;
begin
  AssertTrue(ReconnectRefusal(FPattern, FLine, False, FLine.Key) <> '');
  AssertFalse(FPattern.ReconnectEdge(FLine, False, FLine.Key));
end;

procedure TTestReconnect.TestRefusalForNewPoint;
begin
  AssertEquals('', ReconnectRefusal(FPattern, FLine, False, ''));
end;

procedure TTestReconnect.TestRepeatPoint;
var
  Made: TRepeatObject;
begin
  Made := FPattern.AddRepeatBetween('R', FA, FC, '1', False);
  FPattern.Evaluate;
  Reconnect(FLine, False, Made.Item(1).Key);
  AssertLength(25, FLine);
end;

// Moving one side of a corner opens the outline until the next is moved too
procedure TTestReconnect.TestPieceGapAndClosed;
var
  Next: TEdgeObject;
  Path: TPiecePath;
  Err, D: string;
  Piece: TPieceObject;
begin
  Next := FPattern.AddLine(FB, FC, erOutline);
  FPattern.AddLine(FC, FA, erOutline);
  FPattern.Evaluate;
  AssertTrue(Err, DetectPiecePath(FPattern, Vec2(20, 10), Path, Err));
  Piece := FPattern.AddPiece('Front', Path, '10');
  AssertTrue(FPattern.AddEdgeNotch(Piece, FLine.Key, '20'));
  D := AddPoint('D', 80, -10).Key;
  Reconnect(FLine, False, D);
  AssertTrue('a gap', Piece.State = esInvalid);
  Reconnect(Next, True, D);
  AssertTrue(Piece.Message, Piece.State = esValid);
  AssertEquals('keeps its notch', 1, Length(Piece.Notches));
end;

procedure TTestReconnect.TestSavesAndLoads;
var
  First, Second: TSplitPart;
  Middle, Text, Err: string;
  Loaded: TPattern;
  Part: TEdgeObject;
begin
  Middle := FPattern.AddAlongEdgePoint('M', FLine.Key, False, amRatio, '0.5').Key;
  FPattern.AddOffsetEdge(FLine.Key, '5', osLeft);
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge(FLine.Key, Middle, First, Second));
  Reconnect(FLine, False, FC);
  Text := SavePatternToText(FPattern, False);
  Loaded := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromText(Loaded, Text, Err));
    AssertEquals(Text, SavePatternToText(Loaded, False));
    Part := TEdgeObject(Loaded.FindNode(Second.Key));
    AssertEnds(Part, Second.StartKey, Second.EndKey);
  finally
    FreeAndNil(Loaded);
  end;
end;

initialization
  RegisterTest(TTestReconnect);

end.
