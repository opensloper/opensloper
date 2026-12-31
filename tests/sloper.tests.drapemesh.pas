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

// Seam pairing for draping: a drape's placed pieces meshed with both sides of
// each seam on paired vertices.
unit Sloper.Tests.DrapeMesh;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Math, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Draft, Sloper.Core.Pattern,
  Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.PatternSources, Sloper.Core.DrapePlacement, Sloper.Core.DrapeFile,
  Sloper.Core.Mesher, Sloper.Core.DrapeMesh;

const
  // Mesh area compared with the piece's, in mm²
  AREA_TOLERANCE = 1e-6;

type
  TTestDrapeMesh = class(TPatternTestCase)
  private
    FDrape: TDrape;
    FSource: TPatternSource;
    // A piece with straight edges between the points, as drafted
    function Side(const Pieces: array of TPieceObject; const EdgeKeys: array of string): TSeamSide;
    function Place(Piece: TPieceObject; Copy: integer; X: double): integer;
    // A front and a back, joined by a side seam 200 long
    procedure FrontAndBack(out Front, Back: TPieceObject; BackHeight: double = 200);
    // A piece of a straight edge 40 long at X and a tight curve over it,
    // returning the curve's key
    function Hump(const AName: string; X: double; out CurveKey: string): TPieceObject;
    function Vertex(const Meshing: TDrapeMeshing; Item, Index: integer): TVec2;
    // The area as drafted, within AreaTolerance (mm²): steps across a curve cut
    // a little off it
    procedure AssertMeshesWhole(const Meshing: TDrapeMeshing; AreaTolerance: double = AREA_TOLERANCE);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSideSeamPairsEvenly;
    procedure TestEaseSpreadsEvenly;
    procedure TestDartPairsFromTheApex;
    procedure TestSideOnTwoPieces;
    procedure TestEdgesListedAgainstTheSeam;
    procedure TestMirroredCopiesSewnByPlacement;
    procedure TestFoldHalvesEachSewn;
    procedure TestOpenSeamIsAProblem;
    procedure TestSeamProblemsWithoutMeshing;
    procedure TestOpenFoldHalvesListedOnce;
    procedure TestSameEdgeSewsTwoCopies;
    procedure TestOwnPieceSewnToNearestCopy;
    procedure TestAttachedEdgeVertices;
    procedure TestTightCurveSewnEvenly;
  end;

implementation

const
  SPACING = 10;

procedure TTestDrapeMesh.SetUp;
begin
  FDrape := TDrape.Create;
  FSource := FDrape.AddSource('dress.sloper', '', '');
  inherited SetUp;
  FSource.Pattern := FPattern;
end;

procedure TTestDrapeMesh.TearDown;
begin
  // The source owns the pattern
  FPattern := nil;
  inherited TearDown;
  FreeAndNil(FDrape);
end;

function TTestDrapeMesh.Side(const Pieces: array of TPieceObject; const EdgeKeys: array of string): TSeamSide;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Pieces));
  for Index := 0 to High(Pieces) do
  begin
    Result[Index].PieceKey := Pieces[Index].Key;
    Result[Index].EdgeKey := EdgeKeys[Index];
  end;
end;

function TTestDrapeMesh.Place(Piece: TPieceObject; Copy: integer; X: double): integer;
begin
  FDrape.Place(DrapePieceCopy(FSource.Id, Piece.Key, Copy), UprightPlacement(Vec3(X, 0, 1000)));
  Result := FDrape.IndexOf(DrapePieceCopy(FSource.Id, Piece.Key, Copy));
end;

procedure TTestDrapeMesh.FrontAndBack(out Front, Back: TPieceObject; BackHeight: double);
begin
  // Clockwise, as drafted: the side seam runs down both edges
  Front := AddShape('Front', [0, 120, 120, 0], [0, 0, 200, 200]);
  Back := AddShape('Back', [200, 300, 300, 200], [0, 0, BackHeight, BackHeight]);
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Side', Side([Front], [EdgeBetween(Front, Vec2(120, 0), Vec2(120, 200))]),
    Side([Back], [EdgeBetween(Back, Vec2(200, 0), Vec2(200, BackHeight))])));
  FPattern.Evaluate;
end;

function TTestDrapeMesh.Hump(const AName: string; X: double; out CurveKey: string): TPieceObject;
var
  A, B: string;
  Path: TPiecePath;
begin
  A := FPattern.AddFreePoint('', FloatToStr(X), '0').Key;
  B := FPattern.AddFreePoint('', FloatToStr(X + 40), '0').Key;
  Path := nil;
  SetLength(Path, 2);
  Path[0].EdgeKey := FPattern.AddLine(A, B, erOutline).Key;
  Path[0].Reversed := False;
  // Bulging up, about 19 high
  CurveKey := FPattern.AddCurve(A, B, '90', '25', '90', '25', erOutline).Key;
  Path[1].EdgeKey := CurveKey;
  Path[1].Reversed := True;
  FPattern.Evaluate;
  Result := FPattern.AddPiece(AName, Path, '10');
  AssertNotNull(FPattern.LastError, Result);
  FPattern.Evaluate;
end;

function TTestDrapeMesh.Vertex(const Meshing: TDrapeMeshing; Item, Index: integer): TVec2;
begin
  Result := Meshing.Meshes[Item].Points[Index];
end;

procedure TTestDrapeMesh.AssertMeshesWhole(const Meshing: TDrapeMeshing; AreaTolerance: double);
var
  Item: integer;
  Pair: TDrapeSeamPair;
  Piece: TPieceObject;
begin
  AssertEquals('a mesh per item', Length(FDrape.Items), Length(Meshing.Meshes));
  for Item := 0 to High(FDrape.Items) do
  begin
    AssertTrue('found', FDrape.FindPiece(FDrape.Items[Item].Piece, Piece));
    AssertNear('area', Abs(SignedArea(PlacedSeamLine(Piece))), MeshArea(Meshing.Meshes[Item]), AreaTolerance);
  end;
  for Pair in Meshing.Pairs do
  begin
    AssertTrue('first on the outline', (Pair.FirstVertex >= 0) and (Pair.FirstVertex < Meshing.Meshes[Pair.FirstItem].OutlineCount));
    AssertTrue('second on the outline', (Pair.SecondVertex >= 0) and (Pair.SecondVertex < Meshing.Meshes[Pair.SecondItem].OutlineCount));
  end;
end;

procedure TTestDrapeMesh.TestSideSeamPairsEvenly;
var
  Front, Back: TPieceObject;
  FrontItem, BackItem, Index: integer;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
  Heights: array of double;
  Own, Theirs: TVec2;
begin
  FrontAndBack(Front, Back);
  FrontItem := Place(Front, 1, -150);
  BackItem := Place(Back, 1, 150);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('problems', 0, Length(Meshing.Problems));
  AssertEquals('a pair every 10 mm, both ends', 21, Length(Meshing.Pairs));
  Heights := nil;
  for Pair in Meshing.Pairs do
  begin
    AssertEquals('side A on the front', FrontItem, Pair.FirstItem);
    AssertEquals('side B on the back', BackItem, Pair.SecondItem);
    Own := Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex);
    Theirs := Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex);
    AssertNear('front side seam', 120, Own.X);
    AssertNear('back side seam', 200, Theirs.X);
    AssertNear('level', Own.Y, Theirs.Y);
    Insert(Own.Y, Heights, Length(Heights));
  end;
  for Index := 0 to High(Heights) do
    AssertNear('from the top down', 10 * Index, Heights[Index]);
end;

procedure TTestDrapeMesh.TestEaseSpreadsEvenly;
var
  Front, Back: TPieceObject;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
begin
  FrontAndBack(Front, Back, 220);
  Place(Front, 1, -150);
  Place(Back, 1, 150);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('steps no longer than the spacing on the longer side', 23, Length(Meshing.Pairs));
  for Pair in Meshing.Pairs do
    AssertNear('same share of each side', Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex).Y / 200,
      Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex).Y / 220);
end;

procedure TTestDrapeMesh.TestDartPairsFromTheApex;
var
  Piece: TPieceObject;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
  Apex, Own, Theirs: TVec2;
begin
  Apex := Vec2(50, 60);
  Piece := AddShape('Skirt', [0, 40, Apex.X, 60, 100, 100, 0], [0, 0, Apex.Y, 0, 0, 150, 150]);
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Dart', Side([Piece], [EdgeBetween(Piece, Vec2(40, 0), Apex)]),
    Side([Piece], [EdgeBetween(Piece, Apex, Vec2(60, 0))])));
  FPattern.Evaluate;
  Place(Piece, 1, 0);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  // Legs about 61 long: seven steps, the apex not sewn to itself
  AssertEquals('pairs', 7, Length(Meshing.Pairs));
  for Pair in Meshing.Pairs do
  begin
    Own := Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex);
    Theirs := Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex);
    AssertTrue('left leg', Own.X < Apex.X);
    AssertTrue('right leg', Theirs.X > Apex.X);
    AssertNear('as far from the apex', Distance(Own, Apex), Distance(Theirs, Apex));
  end;
end;

procedure TTestDrapeMesh.TestSideOnTwoPieces;
var
  Cap, Front, Back: TPieceObject;
  CapItem, FrontItem, BackItem: integer;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
  AtMiddle: integer;
  Theirs: TVec2;
begin
  // A cap 200 long sewn to two edges 100 long, one after the other
  Cap := AddShape('Cap', [0, 200, 200, 0], [300, 300, 400, 400]);
  Front := AddShape('Front', [0, 100, 100, 0], [0, 0, 100, 100]);
  Back := AddShape('Back', [300, 400, 400, 300], [0, 0, 100, 100]);
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Armhole', Side([Cap], [EdgeBetween(Cap, Vec2(0, 300), Vec2(200, 300))]),
    Side([Front, Back], [EdgeBetween(Front, Vec2(0, 100), Vec2(100, 100)), EdgeBetween(Back, Vec2(300, 100), Vec2(400, 100))])));
  FPattern.Evaluate;
  CapItem := Place(Cap, 1, 0);
  FrontItem := Place(Front, 1, -100);
  BackItem := Place(Back, 1, 100);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('one more at the break', 22, Length(Meshing.Pairs));
  AtMiddle := 0;
  for Pair in Meshing.Pairs do
  begin
    AssertEquals('cap first', CapItem, Pair.FirstItem);
    Theirs := Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex);
    if PointsNear(Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex), Vec2(100, 300)) then
    begin
      Inc(AtMiddle);
      if Pair.SecondItem = FrontItem then
        AssertPointsNear('front ends', Vec2(100, 100), Theirs)
      else
      begin
        AssertEquals('back', BackItem, Pair.SecondItem);
        AssertPointsNear('back starts', Vec2(300, 100), Theirs);
      end;
    end;
  end;
  AssertEquals('the cap''s middle sewn to both', 2, AtMiddle);
end;

// A side seam in two edges, not quite as long on the back, sews level however
// its edges were listed: never the hem to the waist (issue #593)
procedure TTestDrapeMesh.TestEdgesListedAgainstTheSeam;
var
  Front, Back: TPieceObject;
  FrontUpper, FrontLower, BackUpper, BackLower: string;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;

  procedure Sew(const FirstA, SecondA, FirstB, SecondB: string);
  begin
    AssertNotNull(FPattern.LastError, FPattern.AddSeam('', Side([Front, Front], [FirstA, SecondA]), Side([Back, Back], [FirstB, SecondB])));
  end;

begin
  Front := AddShape('Front', [0, 100, 100, 100, 0], [0, 0, 100, 200, 200]);
  Back := AddShape('Back', [200, 300, 300, 200, 200], [0, 0, 200, 200, 100.1]);
  FrontUpper := EdgeBetween(Front, Vec2(100, 0), Vec2(100, 100));
  FrontLower := EdgeBetween(Front, Vec2(100, 100), Vec2(100, 200));
  BackUpper := EdgeBetween(Back, Vec2(200, 0), Vec2(200, 100.1));
  BackLower := EdgeBetween(Back, Vec2(200, 100.1), Vec2(200, 200));
  Sew(FrontUpper, FrontLower, BackUpper, BackLower);
  Sew(FrontLower, FrontUpper, BackLower, BackUpper);
  Sew(FrontUpper, FrontLower, BackLower, BackUpper);
  Sew(FrontLower, FrontUpper, BackUpper, BackLower);
  FPattern.Evaluate;
  Place(Front, 1, 0);
  Place(Back, 1, 200);
  Meshing := MeshDrape(FDrape, SPACING);
  // The four seams' pairs are the same, and kept once
  AssertEquals('pairs', 21, Length(Meshing.Pairs));
  for Pair in Meshing.Pairs do
    AssertTrue(FPattern.FindNode(Pair.SeamKey).DisplayName + ' is level', Abs(Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex).Y -
      Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex).Y) < 1);
end;

procedure TTestDrapeMesh.TestMirroredCopiesSewnByPlacement;
var
  Front, Back: TPieceObject;
  Left, Right, BackLeft, BackRight: integer;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
begin
  FrontAndBack(Front, Back);
  AssertTrue(FPattern.LastError, FPattern.SetCut(Front, 2, True));
  AssertTrue(FPattern.LastError, FPattern.SetCut(Back, 2, True));
  FPattern.Evaluate;
  // Each back placed by the other side's front: the side seams of the first
  // front and the second back, turned round, lie at X = -140
  Left := Place(Front, 1, -200);
  Right := Place(Front, 2, 600);
  BackRight := Place(Back, 1, 590);
  BackLeft := Place(Back, 2, -190);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('both seams', 42, Length(Meshing.Pairs));
  for Pair in Meshing.Pairs do
    if Pair.FirstItem = Left then
      AssertEquals('left with left', BackLeft, Pair.SecondItem)
    else
    begin
      AssertEquals('front', Right, Pair.FirstItem);
      AssertEquals('right with right', BackRight, Pair.SecondItem);
    end;
end;

procedure TTestDrapeMesh.TestFoldHalvesEachSewn;
var
  Front, Back: TPieceObject;
  FrontItem, Plain, Turned: integer;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
  Own: TVec2;
  Counts: array[boolean] of integer;
begin
  FrontAndBack(Front, Back);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Front, EdgeBetween(Front, Vec2(0, 0), Vec2(0, 200))));
  AssertTrue(FPattern.LastError, FPattern.SetCut(Back, 2, True));
  FPattern.Evaluate;
  FrontItem := Place(Front, 1, 0);
  Plain := Place(Back, 1, 400);
  Turned := Place(Back, 2, -400);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('both halves', 42, Length(Meshing.Pairs));
  Counts[False] := 0;
  Counts[True] := 0;
  for Pair in Meshing.Pairs do
  begin
    AssertEquals('front first', FrontItem, Pair.FirstItem);
    // The half as drafted is on the right once placed, nearer the first back
    Own := Vertex(Meshing, FrontItem, Pair.FirstVertex);
    AssertNear('a side seam', 120, Abs(Own.X));
    if Own.X > 0 then
      AssertEquals('the half nearer', Plain, Pair.SecondItem)
    else
      AssertEquals('the mirrored half', Turned, Pair.SecondItem);
    Inc(Counts[Own.X > 0]);
  end;
  AssertEquals('one half', 21, Counts[False]);
  AssertEquals('other half', 21, Counts[True]);
end;

procedure TTestDrapeMesh.TestOpenSeamIsAProblem;
var
  Front, Back: TPieceObject;
  Meshing: TDrapeMeshing;
begin
  FrontAndBack(Front, Back);
  AssertTrue(FPattern.LastError, FPattern.SetCut(Front, 2, True));
  FPattern.Evaluate;
  Place(Front, 1, -200);
  Place(Front, 2, 200);
  Place(Back, 1, 300);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertEquals('one front sewn', 21, Length(Meshing.Pairs));
  AssertEquals('problems', 1, Length(Meshing.Problems));
  AssertEquals('open', Format(rsDrapeSeamOpen, ['dress.sloper', 'Side', 'Front', 'Back']), Meshing.Problems[0].Text);
end;

// The drape app lists open seams as it changes, without meshing every piece
procedure TTestDrapeMesh.TestSeamProblemsWithoutMeshing;
var
  Front, Back: TPieceObject;
  Problems: TDrapeProblemArray;
  FirstFront: integer;
begin
  FrontAndBack(Front, Back);
  AssertTrue(FPattern.LastError, FPattern.SetCut(Front, 2, True));
  FPattern.Evaluate;
  FirstFront := Place(Front, 1, -200);
  Place(Front, 2, 200);
  Place(Back, 1, 300);
  Problems := DrapeSeamProblems(FDrape);
  AssertEquals('problems', 1, Length(Problems));
  AssertEquals('open', Format(rsDrapeSeamOpen, ['dress.sloper', 'Side', 'Front', 'Back']), Problems[0].Text);
  AssertEquals('on the front far from the back', FirstFront, Problems[0].Item);
  Place(Back, 1, -300);
  AssertEquals('the other front open once the back moves', 1, Length(DrapeSeamProblems(FDrape)));
  AssertEquals('the other front', FirstFront + 1, DrapeSeamProblems(FDrape)[0].Item);
end;

// Both halves of a copy on a fold may be left open; the copy is listed once
procedure TTestDrapeMesh.TestOpenFoldHalvesListedOnce;
var
  Front, Back: TPieceObject;
  Problems: TDrapeProblemArray;
  First, Second: integer;
begin
  FrontAndBack(Front, Back);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Front, EdgeBetween(Front, Vec2(0, 0), Vec2(0, 200))));
  AssertTrue(FPattern.LastError, FPattern.SetCut(Front, 2, False));
  FPattern.Evaluate;
  First := Place(Front, 1, 0);
  Second := Place(Front, 2, 1000);
  Place(Back, 1, 300);
  Problems := DrapeSeamProblems(FDrape);
  AssertEquals('one for each front', 2, Length(Problems));
  AssertEquals('the half far from the back', First, Problems[0].Item);
  AssertEquals('the other front', Second, Problems[1].Item);
end;

// A centre back: the same edge on both sides, sewn between the copies, never
// a copy to itself
procedure TTestDrapeMesh.TestSameEdgeSewsTwoCopies;
var
  Back: TPieceObject;
  Seam: TSeamObject;
  Centre: string;
  Left, Right: integer;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
begin
  Back := AddShape('Back', [0, 100, 100, 0], [0, 0, 200, 200]);
  Centre := EdgeBetween(Back, Vec2(0, 0), Vec2(0, 200));
  Seam := FPattern.AddSeam('Centre', Side([Back], [Centre]), Side([Back], [Centre]));
  AssertNotNull(FPattern.LastError, Seam);
  Seam.Reversed := True;
  AssertTrue(FPattern.LastError, FPattern.SetCut(Back, 2, True));
  FPattern.Evaluate;
  Left := Place(Back, 1, 60);
  Right := Place(Back, 2, -60);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('problems', 0, Length(Meshing.Problems));
  AssertEquals('once along the seam', 21, Length(Meshing.Pairs));
  for Pair in Meshing.Pairs do
  begin
    AssertTrue('between the copies', Pair.FirstItem <> Pair.SecondItem);
    AssertTrue('first a copy', (Pair.FirstItem = Left) or (Pair.FirstItem = Right));
    AssertNear('at the same height', Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex).Y,
      Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex).Y);
  end;
end;

// A bag's front and back cut from one piece: each copy's left side is sewn to
// the right side of the copy placed beside it, not to its own as a sleeve's is
procedure TTestDrapeMesh.TestOwnPieceSewnToNearestCopy;
var
  Body: TPieceObject;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
begin
  Body := AddShape('Body', [0, 100, 100, 0], [0, 0, 200, 200]);
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Sides', Side([Body], [EdgeBetween(Body, Vec2(0, 0), Vec2(0, 200))]),
    Side([Body], [EdgeBetween(Body, Vec2(100, 0), Vec2(100, 200))])));
  AssertTrue(FPattern.LastError, FPattern.SetCut(Body, 2, False));
  FPattern.Evaluate;
  // The back's right side 10 mm from the front's left
  Place(Body, 1, 0);
  Place(Body, 2, -110);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('problems', 0, Length(Meshing.Problems));
  AssertEquals('both sides', 42, Length(Meshing.Pairs));
  for Pair in Meshing.Pairs do
  begin
    AssertTrue('between the copies', Pair.FirstItem <> Pair.SecondItem);
    AssertNear('a left side first', 0, Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex).X);
    AssertNear('to a right side', 100, Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex).X);
  end;
  // Placed apart, a copy is sewn into a tube of its own
  Place(Body, 2, 1000);
  Meshing := MeshDrape(FDrape, SPACING);
  for Pair in Meshing.Pairs do
    AssertEquals('its own sides', Pair.FirstItem, Pair.SecondItem);
end;

// An attached edge gives the outline vertices along it, its corners too, and
// on a fold those of both halves
procedure TTestDrapeMesh.TestAttachedEdgeVertices;
var
  Front: TPieceObject;
  Item, Index: integer;
  Meshing: TDrapeMeshing;
  Point: TVec2;
  Lowest, Highest: double;
begin
  Front := AddShape('Front', [0, 120, 120, 0], [0, 0, 200, 200]);
  Item := Place(Front, 1, 0);
  FDrape.SetAttached(Item, EdgeBetween(Front, Vec2(0, 0), Vec2(120, 0)), True);
  Meshing := MeshDrape(FDrape, SPACING);
  AssertMeshesWhole(Meshing);
  AssertEquals('every 10 mm, both ends', 13, Length(Meshing.Attached[Item]));
  for Index in Meshing.Attached[Item] do
  begin
    AssertTrue('on the outline', Index < Meshing.Meshes[Item].OutlineCount);
    AssertNear('along the top', 0, Vertex(Meshing, Item, Index).Y);
  end;
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Front, EdgeBetween(Front, Vec2(0, 0), Vec2(0, 200))));
  FPattern.Evaluate;
  Meshing := MeshDrape(FDrape, SPACING);
  AssertEquals('both halves, the fold''s point once', 25, Length(Meshing.Attached[Item]));
  Lowest := 0;
  Highest := 0;
  for Index in Meshing.Attached[Item] do
  begin
    Point := Vertex(Meshing, Item, Index);
    AssertNear('along the top', 0, Point.Y);
    Lowest := Min(Lowest, Point.X);
    Highest := Max(Highest, Point.X);
  end;
  AssertNear('the half as drafted', 120, Highest);
  AssertNear('the mirrored half', -120, Lowest);
end;

procedure TTestDrapeMesh.TestTightCurveSewnEvenly;
var
  Cap, Hole: TPieceObject;
  CapCurve, HoleCurve: string;
  CapItem, HoleItem, Index, Count: integer;
  Meshing: TDrapeMeshing;
  Pair: TDrapeSeamPair;
  Sewn: array of boolean;
  CapPoint, HolePoint: TVec2;
begin
  Cap := Hump('Cap', 0, CapCurve);
  Hole := Hump('Hole', 100, HoleCurve);
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Head', Side([Cap], [CapCurve]), Side([Hole], [HoleCurve])));
  FPattern.Evaluate;
  CapItem := Place(Cap, 1, -150);
  HoleItem := Place(Hole, 1, 150);
  Meshing := MeshDrape(FDrape, SPACING);
  // Each step cuts off at most the tolerance across the curve, about 64 long
  AssertMeshesWhole(Meshing, 64 * MESH_TOLERANCE);
  AssertEquals('problems', 0, Length(Meshing.Problems));
  // The curve is about 64 long: 8 steps at the spacing, each divided on the curve
  AssertTrue('more pairs than at the spacing', Length(Meshing.Pairs) > 9);
  Sewn := nil;
  SetLength(Sewn, Meshing.Meshes[CapItem].OutlineCount);
  for Pair in Meshing.Pairs do
  begin
    AssertEquals('side A on the cap', CapItem, Pair.FirstItem);
    AssertEquals('side B on the hole', HoleItem, Pair.SecondItem);
    CapPoint := Vertex(Meshing, Pair.FirstItem, Pair.FirstVertex);
    HolePoint := Vertex(Meshing, Pair.SecondItem, Pair.SecondVertex);
    // The same symmetric curve 100 along, sewn end to end the other way, so
    // the matching point is the mirror of the cap's
    AssertPointsNear('same fraction', Vec2(140 - CapPoint.X, CapPoint.Y), HolePoint, FINE_TOLERANCE);
    Sewn[Pair.FirstVertex] := True;
  end;
  // Every outline point on the curve, above the straight edge, is sewn
  Count := 0;
  for Index := 0 to Meshing.Meshes[CapItem].OutlineCount - 1 do
    if Vertex(Meshing, CapItem, Index).Y < -0.01 then
    begin
      AssertTrue(Format('point %d sewn', [Index]), Sewn[Index]);
      Inc(Count);
    end;
  AssertEquals('points on the curve', Length(Meshing.Pairs) - 2, Count);
end;

initialization
  RegisterTest(TTestDrapeMesh);

end.
