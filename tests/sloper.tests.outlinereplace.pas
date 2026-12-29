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

// Tests of putting redrawn edges in a piece's outline
unit Sloper.Tests.OutlineReplace;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Draft, Sloper.Core.Geometry, Sloper.Core.Pattern, Sloper.Core.Piece,
  Sloper.Core.Seam;

type
  // The piece is 100 wide and 200 high from 0, 0: top, right, bottom and
  // left edges, clockwise, through the corners FCorners
  TTestOutlineReplace = class(TPatternTestCase)
  private
    FPiece: TPieceObject;
    FCorners, FOld: array[0..3] of string;
    FMade: TOutlineReplaced;
    function Line(const FromKey, ToKey: string): string;
    // A new corner outside the right edge, and the two lines past it
    procedure AddRightLines(out Upper, Lower: string);
    function AddOther: TPieceObject;
    function Seam(const PieceEdges: array of string): TSeamObject;
    procedure Replace(const Edges: array of string; OtherWay: boolean = False);
    procedure AssertRefused(const Message: string; const Edges: array of string; OtherWay: boolean = False);
    procedure AssertPath(const Edges: array of string);
    procedure AssertNotch(Index: integer; X, Y: double);
    procedure MovePoint(const Key, X, Y: string);
  protected
    procedure SetUp; override;
  published
    procedure TestOneForOne;
    procedure TestReversedEdge;
    procedure TestOneForMany;
    procedure TestManyForOneAcrossPathStart;
    procedure TestAnyOrder;
    procedure TestOtherWay;
    procedure TestEqualWaysDoNotDependOnDirection;
    procedure TestAllowanceOfOneGoesToEach;
    procedure TestAllowancesThatDiffer;
    procedure TestOtherAllowancesStayWithTheirEdges;
    procedure TestRole;
    procedure TestSharedOldEdgeKeepsRole;
    procedure TestLockedOldEdgeStays;
    procedure TestMarkingLineBecomesOutline;
    procedure TestNotchKeepsFormula;
    procedure TestNotchOnReversedEdge;
    procedure TestNotchOnLaterNewEdge;
    procedure TestNotchFromLaterOldEdge;
    procedure TestNotchInCentimetres;
    procedure TestNotchPastEndDropped;
    procedure TestPointNotches;
    procedure TestSeamSideA;
    procedure TestSeamSideB;
    procedure TestPartOfSeamRefused;
    procedure TestFoldMoves;
    procedure TestFoldRefused;
    procedure TestStitchHoles;
    procedure TestDartCap;
    procedure TestSettingsStay;
    procedure TestRefusals;
    procedure TestLockedRefused;
    procedure TestSavesAndLoads;
  end;

implementation

uses
  SysUtils, Sloper.Core.EvalTypes, Sloper.Core.OutlineReplace, Sloper.Core.PatternFile, Sloper.Core.Units;

procedure TTestOutlineReplace.SetUp;
var
  Index: integer;
begin
  inherited SetUp;
  FPiece := AddShape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  for Index := 0 to 3 do
  begin
    FOld[Index] := FPiece.Path[Index].EdgeKey;
    FCorners[Index] := TEdgeObject(FPattern.FindNode(FOld[Index])).StartKey;
  end;
end;

function TTestOutlineReplace.Line(const FromKey, ToKey: string): string;
begin
  Result := TEdgeObject(Check(FPattern.AddLine(FromKey, ToKey, erConstruction))).Key;
end;

procedure TTestOutlineReplace.AddRightLines(out Upper, Lower: string);
var
  Corner: string;
begin
  Corner := AddPoint('Out', 100, 80).Key;
  Upper := Line(FCorners[1], Corner);
  Lower := Line(Corner, FCorners[2]);
end;

function TTestOutlineReplace.AddOther: TPieceObject;
begin
  Result := AddShape('Back', [300, 400, 400, 300], [0, 0, 200, 200]);
end;

function TTestOutlineReplace.Seam(const PieceEdges: array of string): TSeamObject;
var
  Other: TPieceObject;
  Mine, Theirs: TSeamSide;
  Index: integer;
begin
  Other := AddOther;
  Mine := nil;
  SetLength(Mine, Length(PieceEdges));
  for Index := 0 to High(PieceEdges) do
  begin
    Mine[Index].PieceKey := FPiece.Key;
    Mine[Index].EdgeKey := PieceEdges[Index];
  end;
  SetLength(Theirs, 1);
  Theirs[0].PieceKey := Other.Key;
  Theirs[0].EdgeKey := Other.Path[3].EdgeKey;
  Result := TSeamObject(Check(FPattern.AddSeam('', Mine, Theirs)));
end;

procedure TTestOutlineReplace.Replace(const Edges: array of string; OtherWay: boolean);
begin
  if not FPattern.ReplaceInOutline(FPiece, Edges, OtherWay, FMade) then
    Fail('Refused: ' + FPattern.LastError);
  FPattern.Evaluate;
  AssertTrue(FPiece.Message, FPiece.State = esValid);
end;

procedure TTestOutlineReplace.AssertRefused(const Message: string; const Edges: array of string; OtherWay: boolean);
var
  Before: string;
begin
  FPattern.Evaluate;
  Before := SavePatternToText(FPattern, False);
  AssertFalse('refused', FPattern.ReplaceInOutline(FPiece, Edges, OtherWay, FMade));
  AssertEquals(Message, FPattern.LastError);
  AssertEquals('unchanged', Before, SavePatternToText(FPattern, False));
end;

procedure TTestOutlineReplace.AssertPath(const Edges: array of string);
var
  Index: integer;
begin
  AssertEquals('edges', Length(Edges), Length(FPiece.Path));
  for Index := 0 to High(Edges) do
    AssertEquals(Format('edge %d', [Index + 1]), Edges[Index], FPiece.Path[Index].EdgeKey);
end;

procedure TTestOutlineReplace.AssertNotch(Index: integer; X, Y: double);
begin
  AssertPointsNear(Format('notch %d', [Index + 1]), Vec2(X, Y), FPiece.NotchMarks[Index].Seam);
end;

procedure TTestOutlineReplace.MovePoint(const Key, X, Y: string);
begin
  AssertTrue(FPattern.SetFormula(FPattern.FindNode(Key), 'x', X));
  AssertTrue(FPattern.SetFormula(FPattern.FindNode(Key), 'y', Y));
  FPattern.Evaluate;
end;

procedure TTestOutlineReplace.TestOneForOne;
var
  Added: string;
begin
  Added := Line(FCorners[1], FCorners[2]);
  Replace([Added]);
  AssertPath([FOld[0], Added, FOld[2], FOld[3]]);
  AssertEquals(1, Length(FMade.OldKeys));
  AssertEquals(FOld[1], FMade.OldKeys[0]);
  AssertEquals(0, Length(FMade.Dropped));
  AssertNotNull('the old edge stays', FPattern.FindNode(FOld[1]));
end;

procedure TTestOutlineReplace.TestReversedEdge;
begin
  Replace([Line(FCorners[2], FCorners[1])]);
  AssertTrue('turned', FPiece.Path[1].Reversed);
  AssertNear('area', 20000, Abs(FPiece.Area));
end;

procedure TTestOutlineReplace.TestOneForMany;
var
  Upper, Lower: string;
begin
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertPath([FOld[0], Upper, Lower, FOld[2], FOld[3]]);
end;

// The left edge and the top, the last in the path and the first
procedure TTestOutlineReplace.TestManyForOneAcrossPathStart;
var
  Added: string;
begin
  MovePoint(FCorners[2], '100', '300');
  Added := Line(FCorners[3], FCorners[1]);
  Replace([Added]);
  AssertPath([FOld[1], FOld[2], Added]);
  AssertEquals(FOld[3], FMade.OldKeys[0]);
  AssertEquals(FOld[0], FMade.OldKeys[1]);
end;

procedure TTestOutlineReplace.TestAnyOrder;
var
  Upper, Lower: string;
begin
  AddRightLines(Upper, Lower);
  Replace([Lower, Upper]);
  AssertPath([FOld[0], Upper, Lower, FOld[2], FOld[3]]);
end;

procedure TTestOutlineReplace.TestOtherWay;
var
  Added, Corner, Second: string;
begin
  Corner := AddPoint('Far', 300, 100).Key;
  Added := Line(FCorners[1], Corner);
  Second := Line(Corner, FCorners[2]);
  Replace([Added, Second], True);
  AssertPath([FOld[1], Second, Added]);
  AssertTrue('turned', FPiece.Path[1].Reversed and FPiece.Path[2].Reversed);
  AssertEquals(3, Length(FMade.OldKeys));
end;

// Corner to corner, both ways are 300: the one first in the path goes,
// whichever way the new edge was drawn
procedure TTestOutlineReplace.TestEqualWaysDoNotDependOnDirection;
var
  Added: string;
begin
  Added := Line(FCorners[2], FCorners[0]);
  Replace([Added]);
  AssertPath([Added, FOld[2], FOld[3]]);
end;

procedure TTestOutlineReplace.TestAllowanceOfOneGoesToEach;
var
  Upper, Lower: string;
  Index: integer;
begin
  AssertTrue(FPattern.SetEdgeAllowance(FPiece, 1, '25'));
  AssertTrue(FPattern.SetAllowanceEnd(FPiece, 1, aeMirror));
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  for Index := 1 to 2 do
  begin
    AssertEquals('25', FPattern.FormulaText(FPiece, FPiece.OverrideField(Index)));
    AssertTrue('mirrored ends', FPiece.Path[Index].AllowanceEnd = aeMirror);
  end;
  AssertFalse('no other edge', FPiece.HasOverride(0) or FPiece.HasOverride(3) or FPiece.HasOverride(4));
end;

procedure TTestOutlineReplace.TestAllowancesThatDiffer;
var
  Index: integer;
begin
  AssertTrue(FPattern.SetEdgeAllowance(FPiece, 1, '25'));
  AssertTrue(FPattern.SetAllowanceEnd(FPiece, 1, aeMirror));
  Replace([Line(FCorners[0], FCorners[2])]);
  for Index := 0 to 2 do
    AssertFalse('the piece''s own', FPiece.HasOverride(Index));
  AssertTrue('plain ends', FPiece.Path[0].AllowanceEnd = aePlain);
end;

procedure TTestOutlineReplace.TestOtherAllowancesStayWithTheirEdges;
var
  Upper, Lower: string;
begin
  AssertTrue(FPattern.SetEdgeAllowance(FPiece, 0, '5'));
  AssertTrue(FPattern.SetEdgeAllowance(FPiece, 3, '30'));
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertEquals('5', FPattern.FormulaText(FPiece, FPiece.OverrideField(0)));
  AssertEquals('30', FPattern.FormulaText(FPiece, FPiece.OverrideField(4)));
  AssertFalse(FPiece.HasOverride(1) or FPiece.HasOverride(2) or FPiece.HasOverride(3));
  // Now across the path's start, which moves every other edge's place
  AssertTrue(FPattern.SetEdgeAllowance(FPiece, 3, '7'));
  Replace([Line(FCorners[3], FCorners[1])], True);
  AssertPath([Upper, Lower, FOld[2], FPiece.Path[3].EdgeKey]);
  AssertEquals('7', FPattern.FormulaText(FPiece, FPiece.OverrideField(2)));
  AssertFalse(FPiece.HasOverride(0) or FPiece.HasOverride(1) or FPiece.HasOverride(3));
end;

procedure TTestOutlineReplace.TestRole;
var
  Added: string;
begin
  Added := Line(FCorners[1], FCorners[2]);
  Replace([Added]);
  AssertTrue(TEdgeObject(FPattern.FindNode(Added)).Role = erOutline);
  AssertTrue('the old edge is a guide', TEdgeObject(FPattern.FindNode(FOld[1])).Role = erConstruction);
end;

// Another piece has the edge in its outline, or marked on it
procedure TTestOutlineReplace.TestSharedOldEdgeKeepsRole;
var
  Shared: TPiecePath;
  Far1, Far2: string;
begin
  Far1 := AddPoint('Far1', 200, 0).Key;
  Far2 := AddPoint('Far2', 200, 200).Key;
  Shared := nil;
  SetLength(Shared, 4);
  Shared[0].EdgeKey := Line(FCorners[1], Far1);
  Shared[1].EdgeKey := Line(Far1, Far2);
  Shared[2].EdgeKey := Line(Far2, FCorners[2]);
  Shared[3].EdgeKey := FOld[1];
  Shared[3].Reversed := True;
  FPattern.Evaluate;
  Check(FPattern.AddPiece('Next', Shared, '10'));
  Replace([Line(FCorners[1], FCorners[2])]);
  AssertTrue(TEdgeObject(FPattern.FindNode(FOld[1])).Role = erOutline);
end;

procedure TTestOutlineReplace.TestLockedOldEdgeStays;
begin
  AssertTrue(FPattern.SetLocked(FPattern.FindNode(FOld[1]), True));
  Replace([Line(FCorners[1], FCorners[2])]);
  AssertTrue(TEdgeObject(FPattern.FindNode(FOld[1])).Role = erOutline);
end;

procedure TTestOutlineReplace.TestMarkingLineBecomesOutline;
var
  Added: TEdgeObject;
begin
  Added := TEdgeObject(Check(FPattern.AddLine(FCorners[1], FCorners[2], erPlacement)));
  if FPiece.LineMarkingOf(Added.Key) < 0 then
    AssertTrue(FPattern.LastError, FPattern.AddLineMarking(FPiece, Added.Key));
  Replace([Added.Key]);
  AssertEquals(-1, FPiece.LineMarkingOf(Added.Key));
end;

procedure TTestOutlineReplace.TestNotchKeepsFormula;
begin
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '20 * 2'));
  Replace([Line(FCorners[1], FCorners[2])]);
  AssertEquals('20 * 2', FPattern.FormulaText(FPiece, FPiece.NotchField(0)));
  AssertNotch(0, 100, 40);
end;

procedure TTestOutlineReplace.TestNotchOnReversedEdge;
var
  Added, Again: string;
begin
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '40'));
  Added := Line(FCorners[2], FCorners[1]);
  Replace([Added]);
  AssertNotch(0, 100, 40);
  // Its position is from the bottom now, so it follows the bottom corner
  Again := Line(FCorners[2], FCorners[1]);
  Replace([Again]);
  AssertNotch(0, 100, 40);
end;

procedure TTestOutlineReplace.TestNotchOnLaterNewEdge;
var
  Upper, Lower: string;
begin
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '120'));
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertEquals(Lower, FPiece.Notches[0].EdgeKey);
  AssertNotch(0, 100, 120);
  // Still 120 along when the corner between the new edges moves
  MovePoint(TEdgeObject(FPattern.FindNode(Upper)).EndKey, '100', '60');
  AssertNotch(0, 100, 120);
end;

procedure TTestOutlineReplace.TestNotchFromLaterOldEdge;
var
  Upper, Lower, Added: string;
begin
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertTrue(FPattern.AddEdgeNotch(FPiece, Lower, '10'));
  Added := Line(FCorners[1], FCorners[2]);
  Replace([Added]);
  AssertEquals(Added, FPiece.Notches[0].EdgeKey);
  AssertNotch(0, 100, 90);
end;

procedure TTestOutlineReplace.TestNotchInCentimetres;
var
  Upper, Lower: string;
begin
  FPattern.Units := muCentimetre;
  MovePoint(FCorners[1], '10', '0');
  MovePoint(FCorners[2], '10', '20');
  MovePoint(FCorners[3], '0', '20');
  AssertTrue(FPattern.SetFormula(FPiece, PIECE_ALLOWANCE_FIELD, '1'));
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '12'));
  Upper := AddPoint('Out', 10, 8).Key;
  Lower := Line(Upper, FCorners[2]);
  Upper := Line(FCorners[1], Upper);
  Replace([Upper, Lower]);
  AssertEquals(Lower, FPiece.Notches[0].EdgeKey);
  AssertNotch(0, 100, 120);
end;

// Two notches off the shorter new edge go, and the one between them stays
procedure TTestOutlineReplace.TestNotchPastEndDropped;
begin
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '190'));
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[0], '10'));
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '195'));
  // The top and right, 300 long, become a line of 223.6
  Replace([Line(FCorners[0], FCorners[2])]);
  AssertEquals('dropped', 2, Length(FMade.Dropped));
  AssertEquals(Format(rsReplaceNotchDropped, [1]), FMade.Dropped[0]);
  AssertEquals(Format(rsReplaceNotchDropped, [3]), FMade.Dropped[1]);
  AssertEquals('kept', 1, Length(FPiece.Notches));
  AssertEquals('10', FPattern.FormulaText(FPiece, FPiece.NotchField(0)));
end;

procedure TTestOutlineReplace.TestPointNotches;
var
  Upper, Lower, OnBoth, OnOld: string;
begin
  OnBoth := AddPoint('OnBoth', 100, 0).Key;
  OnOld := AddPoint('OnOld', 100, 60).Key;
  AssertTrue(FPattern.AddPointNotch(FPiece, OnOld));
  AssertTrue(FPattern.AddPointNotch(FPiece, OnBoth));
  AddRightLines(Upper, Lower);
  MovePoint(TEdgeObject(FPattern.FindNode(Upper)).EndKey, '120', '80');
  Replace([Upper, Lower]);
  AssertEquals(1, Length(FMade.Dropped));
  AssertEquals(1, Length(FPiece.Notches));
  AssertEquals(OnBoth, FPiece.Notches[0].PointKey);
end;

procedure TTestOutlineReplace.TestSeamSideA;
var
  Upper, Lower: string;
  Sewn: TSeamObject;
begin
  Sewn := Seam([FOld[1]]);
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertEquals(2, Length(Sewn.SideA));
  AssertEquals(Upper, Sewn.SideA[0].EdgeKey);
  AssertEquals(Lower, Sewn.SideA[1].EdgeKey);
  AssertTrue(Sewn.Message, Sewn.State = esValid);
  AssertNear('length', 200, Sewn.LengthA);
  // And both back to one
  Replace([Line(FCorners[1], FCorners[2])]);
  AssertEquals(1, Length(Sewn.SideA));
  AssertTrue(Sewn.Message, Sewn.State = esValid);
end;

// Side B runs against its piece's path
procedure TTestOutlineReplace.TestSeamSideB;
var
  Upper, Lower: string;
  Other: TPieceObject;
  Mine, Theirs: TSeamSide;
  Sewn: TSeamObject;
begin
  Other := AddOther;
  Mine := nil;
  SetLength(Mine, 1);
  Mine[0].PieceKey := FPiece.Key;
  Mine[0].EdgeKey := FOld[1];
  Theirs := nil;
  SetLength(Theirs, 1);
  Theirs[0].PieceKey := Other.Key;
  Theirs[0].EdgeKey := Other.Path[3].EdgeKey;
  Sewn := TSeamObject(Check(FPattern.AddSeam('', Theirs, Mine)));
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertEquals(2, Length(Sewn.SideB));
  AssertEquals(Lower, Sewn.SideB[0].EdgeKey);
  AssertEquals(Upper, Sewn.SideB[1].EdgeKey);
end;

procedure TTestOutlineReplace.TestPartOfSeamRefused;
var
  Sewn: TSeamObject;
begin
  Sewn := Seam([FOld[1]]);
  AssertRefused(Format(rsReplacePartOfSeam, [Sewn.DisplayName]), [Line(FCorners[0], FCorners[2])]);
end;

procedure TTestOutlineReplace.TestFoldMoves;
var
  Added: string;
begin
  AssertTrue(FPattern.SetFoldEdge(FPiece, FOld[3]));
  Added := Line(FCorners[0], FCorners[3]);
  Replace([Added]);
  AssertEquals(Added, FPiece.FoldEdgeKey);
end;

procedure TTestOutlineReplace.TestFoldRefused;
var
  Corner, Upper, Lower, Curve, Message: string;
begin
  AssertTrue(FPattern.SetFoldEdge(FPiece, FOld[3]));
  Message := Format(rsReplaceFold, [FPattern.FindNode(FOld[3]).DisplayName, 'Front']);
  Corner := AddPoint('Out', -20, 100).Key;
  Upper := Line(FCorners[0], Corner);
  Lower := Line(Corner, FCorners[3]);
  AssertRefused(Message, [Upper, Lower]);
  Curve := TEdgeObject(Check(FPattern.AddCurve(FCorners[0], FCorners[3], '225', '50', '135', '50', erConstruction))).Key;
  AssertRefused(Message, [Curve]);
end;

procedure TTestOutlineReplace.TestStitchHoles;
var
  Added, Upper, Lower: string;
begin
  AssertTrue(FPattern.AddStitchMarking(FPiece, FOld[1], '10', '1'));
  Added := Line(FCorners[1], FCorners[2]);
  Replace([Added]);
  AssertEquals('moved', Added, FPiece.Markings[0].EdgeKey);
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  AssertEquals(0, Length(FPiece.Markings));
  AssertEquals(1, Length(FMade.Dropped));
end;

procedure TTestOutlineReplace.TestDartCap;
var
  Shape: TPieceObject;
  First, Second, Added: string;
begin
  // A dart 20 wide in the top edge
  Shape := AddShape('Bodice', [500, 540, 550, 560, 600, 600, 500], [0, 0, 60, 0, 0, 200, 200]);
  First := Shape.Path[1].EdgeKey;
  Second := Shape.Path[2].EdgeKey;
  AssertTrue(FPattern.LastError, FPattern.SetDartCap(Shape, First, Second, dpFirst));
  FPiece := Shape;
  Added := Line(TEdgeObject(FPattern.FindNode(First)).StartKey, TEdgeObject(FPattern.FindNode(First)).EndKey);
  Replace([Added]);
  AssertEquals('follows its leg', 0, Shape.DartOf(Added, Second));
  Replace([Line(TEdgeObject(FPattern.FindNode(First)).StartKey, TEdgeObject(FPattern.FindNode(Second)).EndKey)]);
  AssertEquals(0, Length(Shape.Darts));
  AssertEquals(1, Length(FMade.Dropped));
end;

procedure TTestOutlineReplace.TestSettingsStay;
var
  Hole: TFreePoint;
  Key, Material: string;
begin
  AssertTrue(FPattern.SetCut(FPiece, 2, True));
  AssertTrue(FPattern.SetGrainAngle(FPiece, '45'));
  Hole := AddPoint('Hole', 50, 100);
  AssertTrue(FPattern.SetMarker(Hole.Key, pmHole, '4'));
  FPattern.Evaluate;
  Key := FPiece.Key;
  Material := FPiece.MaterialKey;
  Replace([Line(FCorners[1], FCorners[2])]);
  AssertEquals(Key, FPiece.Key);
  AssertEquals(2, FPiece.CutCount);
  AssertTrue(FPiece.Mirrored);
  AssertEquals('45', FPattern.FormulaText(FPiece, GRAIN_ANGLE_FIELD));
  AssertEquals(0, FPiece.PointMarkingOf(Hole.Key));
  AssertEquals(Material, FPiece.MaterialKey);
end;

procedure TTestOutlineReplace.TestRefusals;
var
  Upper, Lower, Middle, Inside, Loose, Branch: string;
begin
  AddRightLines(Upper, Lower);
  Inside := AddPoint('Inside', 50, 50).Key;
  Middle := AddPoint('Middle', 0, 100).Key;
  AssertRefused(rsReplaceNoEdges, []);
  AssertRefused(Format(rsPatternPieceRepeats, [FPattern.FindNode(FOld[0]).DisplayName]), [FOld[0]]);
  AssertRefused(Format(rsPatternPieceRepeats, [FPattern.FindNode(Upper).DisplayName]), [Upper, Upper]);
  Loose := Line(Inside, Middle);
  AssertRefused(rsReplaceNotJoined, [Upper, Loose]);
  Branch := Line(TEdgeObject(FPattern.FindNode(Upper)).EndKey, Inside);
  AssertRefused(rsReplaceNotJoined, [Upper, Lower, Branch]);
  AssertRefused(rsReplaceClosed, [Upper, Lower, Line(FCorners[1], FCorners[2])]);
  // On the outline, but not at a corner of it
  Loose := Line(FCorners[0], Middle);
  AssertRefused(Format(rsReplaceOffCorner, [FPattern.FindNode(Loose).DisplayName, 'Front']), [Loose]);
end;

procedure TTestOutlineReplace.TestLockedRefused;
var
  Added: string;
begin
  Added := Line(FCorners[1], FCorners[2]);
  AssertTrue(FPattern.SetLocked(FPiece, True));
  AssertRefused(Format(rsPatternLocked, ['Front']), [Added]);
end;

procedure TTestOutlineReplace.TestSavesAndLoads;
var
  Upper, Lower, Saved, Err: string;
  Loaded: TPattern;
begin
  Seam([FOld[1]]);
  AssertTrue(FPattern.AddEdgeNotch(FPiece, FOld[1], '120'));
  AssertTrue(FPattern.SetEdgeAllowance(FPiece, 1, '25'));
  AddRightLines(Upper, Lower);
  Replace([Upper, Lower]);
  Saved := SavePatternToText(FPattern, False);
  Loaded := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromText(Loaded, Saved, Err));
    AssertEquals(Saved, SavePatternToText(Loaded, False));
  finally
    FreeAndNil(Loaded);
  end;
end;

initialization
  RegisterTest(TTestOutlineReplace);
end.
