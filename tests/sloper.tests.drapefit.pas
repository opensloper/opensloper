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

// The fit maps of a drape: the result Blender writes read and checked, the
// stretch of each triangle and the ease of each vertex, on hand-made meshes.
unit Sloper.Tests.DrapeFit;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Mesher,
  Sloper.Core.BodyForm, Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.DrapeFit;

type
  TTestDrapeFit = class(TPatternTestCase)
  private
    // A front 120 by 200 and a back beside it, their side seam down the
    // front's right edge
    function FrontAndBack(out Back: TPieceObject): TPieceObject;
    procedure AssertColour(const Msg: string; Red, Green, Blue: double; const Colour: TFitColour);
  published
    procedure TestUnstretched;
    procedure TestStretchedOneWay;
    procedure TestCompressed;
    procedure TestSheared;
    procedure TestGrainAtAnAngle;
    procedure TestFlatTriangleUnstretched;
    procedure TestGrainOfAPiece;
    procedure TestBoxDistances;
    procedure TestBodyFormSides;
    procedure TestReadsAResult;
    procedure TestRefusesWhatIsNotAResult;
    procedure TestRefusesOverTheLimits;
    procedure TestFitOfASquare;
    procedure TestRefusesAnotherExport;
    procedure TestStretchPercentile;
    procedure TestNearestSeamOrEdge;
    procedure TestNearestAcrossAFold;
    procedure TestSummary;
    procedure TestStretchColours;
    procedure TestEaseColours;
    procedure TestFitMapOfACopy;
    procedure TestFitMapHalfOnAFold;
  end;

implementation

uses
  Sloper.Core.FileLimits, Sloper.Core.FileInfo, Sloper.Core.OperationInfo, Sloper.Core.DrapeFile, Sloper.Core.Draft;

const
  HASH = '3f2a9c41d07be5f8a6e1c2d94b0f7a3e8c5d1b26';
  OTHER_HASH = '0000000000000000000000000000000000000000';
  // The box the body tests measure from: a cube of this side, from the origin
  BOX_SIDE = 100;
  // A square piece of this side, as two triangles
  SQUARE_SIDE = 10;

// Unchanged, as on the drafted page: x along x, y (down the page) along -z
function Lifted(const Point: TVec2): TVec3;
begin
  Result := Vec3(Point.X, 0, -Point.Y);
end;

// A cube from the origin to Side on each axis, with outward normals
function Box(Side: double): TBodyMesh;
const
  // The corners of each face, anticlockwise seen from outside; corner N is
  // at x = N and 1, y = N and 2, z = N and 4, times Side
  FACES: array[0..5, 0..3] of integer = ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5));
var
  Corner, Face: integer;
  Triangle: TBodyTriangle;
begin
  Result := Default(TBodyMesh);
  SetLength(Result.Vertices, 8);
  for Corner := 0 to 7 do
    Result.Vertices[Corner] := Vec3((Corner and 1) * Side, ((Corner shr 1) and 1) * Side, ((Corner shr 2) and 1) * Side);
  for Face := 0 to 5 do
  begin
    Triangle.First := FACES[Face, 0];
    Triangle.Second := FACES[Face, 1];
    Triangle.Third := FACES[Face, 2];
    Insert(Triangle, Result.Triangles, Length(Result.Triangles));
    Triangle.Second := FACES[Face, 2];
    Triangle.Third := FACES[Face, 3];
    Insert(Triangle, Result.Triangles, Length(Result.Triangles));
  end;
end;

// A square of SQUARE_SIDE as two triangles, its grain up the page
function SquarePiece: TFitPiece;
var
  Triangle: TMeshTriangle;
begin
  Result := Default(TFitPiece);
  Result.Mesh.Points := [Vec2(0, 0), Vec2(SQUARE_SIDE, 0), Vec2(SQUARE_SIDE, SQUARE_SIDE), Vec2(0, SQUARE_SIDE)];
  Result.Mesh.OutlineCount := 4;
  Result.Mesh.BoundaryCount := 4;
  Triangle.First := 0;
  Triangle.Second := 1;
  Triangle.Third := 2;
  Result.Mesh.Triangles := [Triangle];
  Triangle.Second := 2;
  Triangle.Third := 3;
  Insert(Triangle, Result.Mesh.Triangles, 1);
  Result.Grain := Vec2(0, -1);
end;

function VertexText(const Point: TVec3): string;
var
  Formats: TFormatSettings;
begin
  Formats := DefaultFormatSettings;
  Formats.DecimalSeparator := '.';
  Result := Format('[%g, %g, %g]', [Point.X, Point.Y, Point.Z], Formats);
end;

// A result with one object of these vertices
function ResultText(const Hash: string; const Vertices: array of TVec3): string;
var
  Index: integer;
  Text: TStringBuilder;
begin
  Text := TStringBuilder.Create;
  try
    Text.Append('{"format": "blender-result", "version": 1, "units": "mm", "hash": "').Append(Hash).Append(
      '", "frame": 120, "objects": [{"name": "square 1", "vertices": [');
    for Index := 0 to High(Vertices) do
    begin
      if Index > 0 then
        Text.Append(', ');
      Text.Append(VertexText(Vertices[Index]));
    end;
    Text.Append(']}]}');
    Result := Text.ToString;
  finally
    FreeAndNil(Text);
  end;
end;

procedure TTestDrapeFit.TestUnstretched;
var
  Stretch: TTriangleStretch;
  Turn: TMat3;
begin
  // Turned and moved as a piece is placed, but not stretched
  Turn := Mat3TurnZ(30);
  Stretch := TriangleStretch(Vec2(0, 0), Vec2(10, 0), Vec2(0, 10), Turn.Apply(Lifted(Vec2(0, 0))) + Vec3(5, 6, 7),
    Turn.Apply(Lifted(Vec2(10, 0))) + Vec3(5, 6, 7), Turn.Apply(Lifted(Vec2(0, 10))) + Vec3(5, 6, 7), Vec2(0, -1));
  AssertNear('largest', 1, Stretch.Largest, FINE_TOLERANCE);
  AssertNear('smallest', 1, Stretch.Smallest, FINE_TOLERANCE);
  AssertNear('along', 1, Stretch.AlongGrain, FINE_TOLERANCE);
  AssertNear('across', 1, Stretch.AcrossGrain, FINE_TOLERANCE);
end;

// 10% longer across the page; the grain runs up it
procedure TTestDrapeFit.TestStretchedOneWay;
var
  Stretch: TTriangleStretch;
begin
  Stretch := TriangleStretch(Vec2(0, 0), Vec2(10, 0), Vec2(0, 10), Vec3(0, 0, 0), Vec3(11, 0, 0), Vec3(0, 0, -10), Vec2(0, -1));
  AssertNear('largest', 1.1, Stretch.Largest, FINE_TOLERANCE);
  AssertNear('smallest', 1, Stretch.Smallest, FINE_TOLERANCE);
  AssertNear('along the grain', 1, Stretch.AlongGrain, FINE_TOLERANCE);
  AssertNear('across the grain', 1.1, Stretch.AcrossGrain, FINE_TOLERANCE);
end;

// 20% shorter up the page: the fabric bunches
procedure TTestDrapeFit.TestCompressed;
var
  Stretch: TTriangleStretch;
begin
  Stretch := TriangleStretch(Vec2(0, 0), Vec2(10, 0), Vec2(0, 10), Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(0, 0, -8), Vec2(0, -1));
  AssertNear('largest', 1, Stretch.Largest, FINE_TOLERANCE);
  AssertNear('smallest', 0.8, Stretch.Smallest, FINE_TOLERANCE);
  AssertNear('along the grain', 0.8, Stretch.AlongGrain, FINE_TOLERANCE);
  AssertNear('across the grain', 1, Stretch.AcrossGrain, FINE_TOLERANCE);
end;

// Pushed over by half its height: F = [[1, 0.5], [0, 1]], whose FᵀF has the
// eigenvalues (9 ± √17) / 8
procedure TTestDrapeFit.TestSheared;
var
  Stretch: TTriangleStretch;
begin
  Stretch := TriangleStretch(Vec2(0, 0), Vec2(10, 0), Vec2(0, 10), Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(5, 0, -10), Vec2(1, 0));
  AssertNear('largest', Sqrt((9 + Sqrt(17)) / 8), Stretch.Largest, FINE_TOLERANCE);
  AssertNear('smallest', Sqrt((9 - Sqrt(17)) / 8), Stretch.Smallest, FINE_TOLERANCE);
  AssertNear('along the grain', 1, Stretch.AlongGrain, FINE_TOLERANCE);
  AssertNear('across the grain', Sqrt(1.25), Stretch.AcrossGrain, FINE_TOLERANCE);
end;

// 20% longer across the page, with the grain on the bias
procedure TTestDrapeFit.TestGrainAtAnAngle;
var
  Stretch: TTriangleStretch;
begin
  Stretch := TriangleStretch(Vec2(0, 0), Vec2(10, 0), Vec2(0, 10), Vec3(0, 0, 0), Vec3(12, 0, 0), Vec3(0, 0, -10),
    Vec2(1, -1).Normalized);
  AssertNear('along the grain', Sqrt((Sqr(1.2) + 1) / 2), Stretch.AlongGrain, FINE_TOLERANCE);
  AssertNear('across the grain', Sqrt((Sqr(1.2) + 1) / 2), Stretch.AcrossGrain, FINE_TOLERANCE);
  AssertNear('largest', 1.2, Stretch.Largest, FINE_TOLERANCE);
end;

procedure TTestDrapeFit.TestFlatTriangleUnstretched;
var
  Stretch: TTriangleStretch;
begin
  Stretch := TriangleStretch(Vec2(0, 0), Vec2(10, 0), Vec2(20, 0), Vec3(0, 0, 0), Vec3(30, 0, 0), Vec3(0, 0, 40), Vec2(0, -1));
  AssertNear('largest', 1, Stretch.Largest, EXACT_TOLERANCE);
  AssertNear('smallest', 1, Stretch.Smallest, EXACT_TOLERANCE);
end;

procedure TTestDrapeFit.TestGrainOfAPiece;
var
  Piece: TPieceObject;
  Grain: TVec2;
begin
  Piece := AddShape('Band', [0, 200, 200, 0], [0, 0, 50, 50]);
  AssertPointsNear('none: up the page', Vec2(0, -1), FitGrain(Piece), EXACT_TOLERANCE);
  AssertTrue(FPattern.LastError, FPattern.SetGrainAngle(Piece, '0'));
  FPattern.Evaluate;
  Grain := FitGrain(Piece);
  AssertNear('across the page', 1, Abs(Grain.X), FINE_TOLERANCE);
  AssertNear('not up it', 0, Grain.Y, FINE_TOLERANCE);
  AssertTrue(FPattern.LastError, FPattern.SetGrainAngle(Piece, '45'));
  FPattern.Evaluate;
  Grain := FitGrain(Piece);
  AssertNear('on the bias', Abs(Grain.X), Abs(Grain.Y), FINE_TOLERANCE);
  AssertNear('length 1', 1, Grain.Length, FINE_TOLERANCE);
end;

procedure TTestDrapeFit.TestBoxDistances;
var
  Surface: TBodySurface;
begin
  AssertTrue('outward normals', MeshVolume(Box(BOX_SIDE)) > 0);
  Surface := TBodySurface.Create(Box(BOX_SIDE));
  try
    AssertNear('above', 50, Surface.SignedDistance(Vec3(50, 50, 150)), FINE_TOLERANCE);
    AssertNear('the middle, inside', -50, Surface.SignedDistance(Vec3(50, 50, 50)), FINE_TOLERANCE);
    AssertNear('just inside the top', -10, Surface.SignedDistance(Vec3(50, 50, 90)), FINE_TOLERANCE);
    AssertNear('just outside a side', 5, Surface.SignedDistance(Vec3(-5, 50, 50)), FINE_TOLERANCE);
    AssertNear('off an edge', Sqrt(2) * 50, Surface.SignedDistance(Vec3(150, 150, 50)), FINE_TOLERANCE);
    AssertNear('off a corner', Sqrt(3) * 50, Surface.SignedDistance(Vec3(150, 150, 150)), FINE_TOLERANCE);
    AssertNear('on the surface', 0, Surface.SignedDistance(Vec3(100, 30, 40)), FINE_TOLERANCE);
    // Well past the grid of cells
    AssertNear('far off', 900, Surface.SignedDistance(Vec3(1000, 50, 50)), FINE_TOLERANCE);
  finally
    FreeAndNil(Surface);
  end;
end;

// The body as a drape builds it: outside it above the head and in front of
// the waist, inside it on its centre line
procedure TTestDrapeFit.TestBodyFormSides;
var
  Measures: TBodyMeasures;
  Surface: TBodySurface;
begin
  Measures := DefaultBodyMeasures;
  Surface := TBodySurface.Create(BuildBodyForm(Measures));
  try
    AssertTrue('above the head', Surface.SignedDistance(Vec3(0, 0, Measures.Height + 100)) > 0);
    AssertTrue('in front of the waist', Surface.SignedDistance(Vec3(0, -500, Measures.WaistHeight)) > 0);
    AssertTrue('in the waist', Surface.SignedDistance(Vec3(0, 0, Measures.WaistHeight)) < 0);
    AssertTrue('in the chest', Surface.SignedDistance(Vec3(0, 0, Measures.BustHeight)) < 0);
  finally
    FreeAndNil(Surface);
  end;
end;

procedure TTestDrapeFit.TestReadsAResult;
var
  Draped: TDrapeResult;
  Err: string;
begin
  AssertTrue(Err, ReadDrapeResult(ResultText(HASH, [Vec3(1, 2, 3), Vec3(-4.5, 5, 6.25)]), Draped, Err));
  AssertEquals('hash', HASH, Draped.Hash);
  AssertEquals('frame', 120, Draped.Frame);
  AssertEquals('objects', 1, Length(Draped.Objects));
  AssertEquals('name', 'square 1', Draped.Objects[0].Name);
  AssertEquals('vertices', 2, Length(Draped.Objects[0].Vertices));
  AssertNear('x', -4.5, Draped.Objects[0].Vertices[1].X, EXACT_TOLERANCE);
  AssertNear('y', 5, Draped.Objects[0].Vertices[1].Y, EXACT_TOLERANCE);
  AssertNear('z', 6.25, Draped.Objects[0].Vertices[1].Z, EXACT_TOLERANCE);
end;

procedure TTestDrapeFit.TestRefusesWhatIsNotAResult;
var
  Draped: TDrapeResult;
  Err, Good: string;
begin
  Good := ResultText(HASH, [Vec3(1, 2, 3)]);
  AssertFalse('not JSON', ReadDrapeResult('{', Draped, Err));
  AssertFalse('a drape file', ReadDrapeResult(StringReplace(Good, 'blender-result', 'drape', []), Draped, Err));
  AssertEquals(rsDrapeResultWrongFormat, Err);
  AssertFalse('newer', ReadDrapeResult(StringReplace(Good, '"version": 1', '"version": 2', []), Draped, Err));
  AssertTrue(Err, Pos('newer', Err) > 0);
  AssertFalse('cm', ReadDrapeResult(StringReplace(Good, '"mm"', '"cm"', []), Draped, Err));
  AssertEquals(Format(rsDrapeResultUnits, ['cm']), Err);
  AssertFalse('no hash', ReadDrapeResult(StringReplace(Good, '"hash"', '"other"', []), Draped, Err));
  AssertFalse('two numbers', ReadDrapeResult(StringReplace(Good, '[1, 2, 3]', '[1, 2]', []), Draped, Err));
  AssertEquals(Format(rsDrapeResultBadVertex, [1, 1, DRAPE_MAX_NUMBER]), Err);
  AssertFalse('a word', ReadDrapeResult(StringReplace(Good, '[1, 2, 3]', '[1, "2", 3]', []), Draped, Err));
  // So large the fit's maths would overflow
  AssertFalse('huge', ReadDrapeResult(StringReplace(Good, '[1, 2, 3]', '[1e150, 2, 3]', []), Draped, Err));
  AssertEquals(Format(rsDrapeResultBadVertex, [1, 1, DRAPE_MAX_NUMBER]), Err);
  AssertFalse('no vertices', ReadDrapeResult(StringReplace(Good, '"vertices"', '"points"', []), Draped, Err));
  AssertEquals(Format(rsDrapeResultBadObject, [1]), Err);
  AssertEquals('left empty', 0, Length(Draped.Objects));
end;

// The reader checks the file table's limits; a list of vertices too long to
// read quickly in a test is left to the table
procedure TTestDrapeFit.TestRefusesOverTheLimits;
var
  Draped: TDrapeResult;
  Err: string;
  Info: TFileFormatInfo;
  Member: TOperationMember;
begin
  AssertFalse('a long hash', ReadDrapeResult(ResultText(HASH + '0', [Vec3(1, 2, 3)]), Draped, Err));
  AssertTrue(Err, Pos(IntToStr(HASH_MAX_LENGTH), Err) > 0);
  AssertTrue(FindFileFormatInfo(BLENDER_RESULT_FORMAT, Info));
  AssertTrue(FindFileMember(Info, 'objects[].vertices', Member));
  AssertEquals('vertices', MESH_VERTICES_MAX_ITEMS, Member.MaxItems);
  AssertTrue(FindFileMember(Info, 'objects', Member));
  AssertEquals('objects', PLACEMENTS_MAX_ITEMS, Member.MaxItems);
  AssertEquals('file', DRAPE_RESULT_MAX_BYTES, Info.MaxBytes);
end;

// A square drafted 10 mm across, draped 10% wider and hanging 3 mm in front
// of a box
procedure TTestDrapeFit.TestFitOfASquare;
var
  Draped: TDrapeResult;
  Surface: TBodySurface;
  Fits: TCopyFitArray;
  Err: string;
  Index: integer;
begin
  AssertTrue(Err, ReadDrapeResult(ResultText(HASH, [Vec3(0, -3, 50), Vec3(11, -3, 50), Vec3(11, -3, 40), Vec3(0, -3, 40)]),
    Draped, Err));
  AssertTrue(Err, ComputeDrapeFit([SquarePiece], Draped, HASH, nil, Fits, Err));
  AssertEquals('one copy', 1, Length(Fits));
  AssertEquals('a stretch for each triangle', 2, Length(Fits[0].Stretch));
  for Index := 0 to 1 do
  begin
    AssertNear('largest', 1.1, Fits[0].Stretch[Index].Largest, FINE_TOLERANCE);
    AssertNear('along the grain', 1, Fits[0].Stretch[Index].AlongGrain, FINE_TOLERANCE);
    AssertNear('across the grain', 1.1, Fits[0].Stretch[Index].AcrossGrain, FINE_TOLERANCE);
  end;
  AssertEquals('no body, no ease', 0, Length(Fits[0].Ease));
  Surface := TBodySurface.Create(Box(BOX_SIDE));
  try
    AssertTrue(Err, ComputeDrapeFit([SquarePiece], Draped, HASH, Surface, Fits, Err));
    AssertEquals('an ease for each vertex', 4, Length(Fits[0].Ease));
    for Index := 0 to 3 do
      AssertNear('ease', 3, Fits[0].Ease[Index], FINE_TOLERANCE);
  finally
    FreeAndNil(Surface);
  end;
end;

procedure TTestDrapeFit.TestRefusesAnotherExport;
var
  Draped: TDrapeResult;
  Fits: TCopyFitArray;
  Err: string;
  Square: TFitPiece;
begin
  AssertTrue(Err, ReadDrapeResult(ResultText(HASH, [Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(10, 0, -10), Vec3(0, 0, -10)]),
    Draped, Err));
  AssertFalse('another hash', ComputeDrapeFit([SquarePiece], Draped, OTHER_HASH, nil, Fits, Err));
  AssertEquals(rsDrapeResultOtherExport, Err);
  AssertEquals('no maps', 0, Length(Fits));
  AssertFalse('another number of copies', ComputeDrapeFit([SquarePiece, SquarePiece], Draped, HASH, nil, Fits, Err));
  AssertEquals(Format(rsDrapeResultObjectCount, [1, 2]), Err);
  Square := SquarePiece;
  Square.Mesh.Points := Copy(Square.Mesh.Points, 0, 3);
  AssertFalse('another number of vertices', ComputeDrapeFit([Square], Draped, HASH, nil, Fits, Err));
  AssertEquals(Format(rsDrapeResultVertexCount, [1, 4, 3]), Err);
end;

function TTestDrapeFit.FrontAndBack(out Back: TPieceObject): TPieceObject;
var
  SideA, SideB: TSeamSide;
begin
  Result := AddShape('Front', [0, 120, 120, 0], [0, 0, 200, 200]);
  Back := AddShape('Back', [200, 300, 300, 200], [0, 0, 200, 200]);
  SideA := nil;
  SideB := nil;
  SetLength(SideA, 1);
  SetLength(SideB, 1);
  SideA[0].PieceKey := Result.Key;
  SideA[0].EdgeKey := EdgeBetween(Result, Vec2(120, 0), Vec2(120, 200));
  SideB[0].PieceKey := Back.Key;
  SideB[0].EdgeKey := EdgeBetween(Back, Vec2(200, 0), Vec2(200, 200));
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Side', SideA, SideB));
  FPattern.Evaluate;
end;

// 90 mm² as drafted unstretched, then two of 5 mm² stretched 20% and 40%
procedure TTestDrapeFit.TestStretchPercentile;
var
  Mesh: TFlatMesh;
  Stretch: TTriangleStretchArray;
  Triangle: TMeshTriangle;
  Index: integer;
begin
  Mesh := Default(TFlatMesh);
  Mesh.Points := [Vec2(0, 0), Vec2(30, 0), Vec2(0, 6), Vec2(100, 0), Vec2(110, 0), Vec2(100, 1), Vec2(200, 0), Vec2(210, 0),
    Vec2(200, 1)];
  Stretch := nil;
  SetLength(Stretch, 3);
  for Index := 0 to 2 do
  begin
    Triangle.First := 3 * Index;
    Triangle.Second := 3 * Index + 1;
    Triangle.Third := 3 * Index + 2;
    Insert(Triangle, Mesh.Triangles, Index);
    Stretch[Index].Largest := 1 + 0.2 * Index;
  end;
  AssertNear('95%', 1.2, StretchPercentile(Mesh, Stretch, 0.95), FINE_TOLERANCE);
  AssertNear('90%', 1, StretchPercentile(Mesh, Stretch, 0.9), FINE_TOLERANCE);
  AssertNear('all of it', 1.4, StretchPercentile(Mesh, Stretch, 1), FINE_TOLERANCE);
  AssertNear('no triangles', 1, StretchPercentile(Mesh, nil, 0.95), EXACT_TOLERANCE);
end;

procedure TTestDrapeFit.TestNearestSeamOrEdge;
var
  Front, Back: TPieceObject;
  Place: TFitPlace;
begin
  Front := FrontAndBack(Back);
  Place := NearestSeamOrEdge(FPattern, Front, Vec2(115, 100));
  AssertTrue('by the seam', Place.Kind = fpSeam);
  AssertEquals('Side', Place.Name);
  AssertNear('from it', 5, Place.Distance, FINE_TOLERANCE);
  Place := NearestSeamOrEdge(FPattern, Front, Vec2(60, 3));
  AssertTrue('by the edge, in no seam', Place.Kind = fpEdge);
  AssertEquals(TDraftObject(FPattern.FindNode(EdgeBetween(Front, Vec2(0, 0), Vec2(120, 0)))).DisplayName, Place.Name);
  AssertNear('from it', 3, Place.Distance, FINE_TOLERANCE);
  // The back's own edge is in the seam too
  AssertTrue('the back', NearestSeamOrEdge(FPattern, Back, Vec2(205, 100)).Kind = fpSeam);
end;

// The front cut on the fold down its left edge: a point in the half opened
// out is near the seam it mirrors
procedure TTestDrapeFit.TestNearestAcrossAFold;
var
  Front, Back: TPieceObject;
  Place: TFitPlace;
begin
  Front := FrontAndBack(Back);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Front, EdgeBetween(Front, Vec2(0, 200), Vec2(0, 0))));
  FPattern.Evaluate;
  AssertTrue('on the fold', Front.OnFold);
  Place := NearestSeamOrEdge(FPattern, Front, Vec2(-110, 100));
  AssertTrue('the seam it mirrors', Place.Kind = fpSeam);
  AssertNear('from it', 10, Place.Distance, FINE_TOLERANCE);
end;

procedure TTestDrapeFit.TestSummary;
var
  Piece: TPieceObject;
  Fit: TCopyFit;
  Summary: TCopyFitSummary;
begin
  Piece := AddShape('Square', [0, SQUARE_SIDE, SQUARE_SIDE, 0], [0, 0, SQUARE_SIDE, SQUARE_SIDE]);
  Fit := Default(TCopyFit);
  SetLength(Fit.Stretch, 2);
  Fit.Stretch[0].Largest := 1.3;
  Fit.Stretch[1].Largest := 1.1;
  Summary := SummarizeCopyFit(FPattern, Piece, SquarePiece, Fit);
  AssertNear('over 95% of it: the half stretched more', 1.3, Summary.Stretch95, FINE_TOLERANCE);
  AssertNear('most', 1.3, Summary.MostStretch, EXACT_TOLERANCE);
  // The first triangle's middle is a third of the way down from the top
  AssertTrue('near the top', Summary.MostStretchNear.Kind = fpEdge);
  AssertEquals(TDraftObject(FPattern.FindNode(EdgeBetween(Piece, Vec2(0, 0), Vec2(SQUARE_SIDE, 0)))).DisplayName,
    Summary.MostStretchNear.Name);
  AssertNear('from it', SQUARE_SIDE / 3, Summary.MostStretchNear.Distance, FINE_TOLERANCE);
  AssertFalse('no body', Summary.HasEase);
  Fit.Ease := [4, -2, 6, 8];
  Summary := SummarizeCopyFit(FPattern, Piece, SquarePiece, Fit);
  AssertTrue('a body', Summary.HasEase);
  AssertNear('least', -2, Summary.LeastEase, EXACT_TOLERANCE);
  AssertNear('at a corner', 0, Summary.LeastEaseNear.Distance, FINE_TOLERANCE);
end;

function Stretched(Largest, Smallest: double): TTriangleStretch;
begin
  Result := Default(TTriangleStretch);
  Result.Largest := Largest;
  Result.Smallest := Smallest;
end;

procedure TTestDrapeFit.AssertColour(const Msg: string; Red, Green, Blue: double; const Colour: TFitColour);
begin
  AssertNear(Msg + ': red', Red, Colour.Red, FINE_TOLERANCE);
  AssertNear(Msg + ': green', Green, Colour.Green, FINE_TOLERANCE);
  AssertNear(Msg + ': blue', Blue, Colour.Blue, FINE_TOLERANCE);
end;

// As the drape script colours its Stretch attribute
procedure TTestDrapeFit.TestStretchColours;
begin
  AssertColour('as drafted', 1, 1, 1, StretchColour(Stretched(1, 1)));
  AssertColour('half way to red', 1, 0.5, 0.5, StretchColour(Stretched(1.1, 1)));
  AssertColour('red', 1, 0, 0, StretchColour(Stretched(1.2, 1)));
  AssertColour('no redder', 1, 0, 0, StretchColour(Stretched(1.5, 1)));
  AssertColour('half way to blue', 0.5, 0.5, 1, StretchColour(Stretched(1, 0.95)));
  AssertColour('blue', 0, 0, 1, StretchColour(Stretched(1, 0.9)));
  // Stretched one way and bunched the other: whichever is further along
  AssertColour('more bunched', 0, 0, 1, StretchColour(Stretched(1.1, 0.9)));
  AssertColour('more stretched', 1, 0, 0, StretchColour(Stretched(1.2, 0.95)));
end;

procedure TTestDrapeFit.TestEaseColours;
begin
  AssertColour('inside the body', 1, 0, 0, EaseColour(-3));
  AssertColour('on it', 1, 0, 0, EaseColour(0));
  AssertColour('half way to yellow', 1, 0.5, 0, EaseColour(FIT_EASE_YELLOW / 2));
  AssertColour('yellow', 1, 1, 0, EaseColour(FIT_EASE_YELLOW));
  AssertColour('half way to green', 0.5, 1, 0, EaseColour((FIT_EASE_YELLOW + FIT_EASE_GREEN) / 2));
  AssertColour('green', 0, 1, 0, EaseColour(FIT_EASE_GREEN));
  AssertColour('no greener', 0, 1, 0, EaseColour(2 * FIT_EASE_GREEN));
end;

// A mesh of two triangles, one each side of x = 0: at x 10 to 20 and at x
// -10 to -20
function TwoSides: TFlatMesh;
var
  Triangle: TMeshTriangle;
begin
  Result := Default(TFlatMesh);
  Result.Points := [Vec2(10, 10), Vec2(20, 10), Vec2(10, 20), Vec2(-10, 10), Vec2(-20, 10), Vec2(-10, 20)];
  Triangle.First := 0;
  Triangle.Second := 1;
  Triangle.Third := 2;
  Result.Triangles := [Triangle];
  Triangle.First := 3;
  Triangle.Second := 4;
  Triangle.Third := 5;
  Insert(Triangle, Result.Triangles, 1);
end;

function TwoSidesFit: TCopyFit;
begin
  Result := Default(TCopyFit);
  Result.Stretch := [Stretched(1.1, 1), Stretched(1.3, 1)];
  Result.Ease := [1, 2, 3, 4, 5, 6];
end;

procedure TTestDrapeFit.TestFitMapOfACopy;
var
  Front, Back: TPieceObject;
  Map: TFitMapPiece;
begin
  Front := FrontAndBack(Back);
  Map := CopyFitMap(Front, 2, 'Front 2', TwoSides, TwoSidesFit);
  AssertEquals(Front.Key, Map.PieceKey);
  AssertEquals(2, Map.Copy);
  AssertEquals('Front 2', Map.Name);
  AssertEquals('not on a fold: every triangle', 2, Length(Map.Triangles));
  AssertPointsNear('its corners', Vec2(-20, 10), Map.Triangles[1].Corners[1], EXACT_TOLERANCE);
  AssertNear('its stretch', 1.3, Map.Triangles[1].Stretch.Largest, EXACT_TOLERANCE);
  AssertNear('its ease', 5, Map.Triangles[1].Ease[1], EXACT_TOLERANCE);
end;

// Meshed opened out, but drawn over the half drafted: x from 0 to 120, the
// fold along x = 0
procedure TTestDrapeFit.TestFitMapHalfOnAFold;
var
  Front, Back: TPieceObject;
  Map: TFitMapPiece;
  Mesh: TFlatMesh;
  Fit: TCopyFit;
  Triangle: TMeshTriangle;
  Part: TFitMapTriangle;
  Area: double;
  Corner: integer;
begin
  Front := FrontAndBack(Back);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Front, EdgeBetween(Front, Vec2(0, 200), Vec2(0, 0))));
  FPattern.Evaluate;
  Map := CopyFitMap(Front, 1, 'Front 1', TwoSides, TwoSidesFit);
  AssertEquals('the half drafted', 1, Length(Map.Triangles));
  AssertPointsNear('as it is', Vec2(10, 10), Map.Triangles[0].Corners[0], EXACT_TOLERANCE);
  AssertNear('its own stretch', 1.1, Map.Triangles[0].Stretch.Largest, EXACT_TOLERANCE);
  // A triangle across the fold, from x -10 to 30: cut at x = 0, its ease
  // in proportion
  Mesh := Default(TFlatMesh);
  Mesh.Points := [Vec2(-10, 0), Vec2(30, 0), Vec2(-10, 40)];
  Triangle.First := 0;
  Triangle.Second := 1;
  Triangle.Third := 2;
  Mesh.Triangles := [Triangle];
  Fit := Default(TCopyFit);
  Fit.Stretch := [Stretched(1.2, 1)];
  Fit.Ease := [0, 40, 0];
  Map := CopyFitMap(Front, 1, 'Front 1', Mesh, Fit);
  AssertEquals('a triangle left', 1, Length(Map.Triangles));
  Area := 0;
  for Part in Map.Triangles do
  begin
    Area := Area + Abs(Cross(Part.Corners[1] - Part.Corners[0], Part.Corners[2] - Part.Corners[0])) / 2;
    for Corner := 0 to 2 do
    begin
      AssertTrue('on the half drafted', Part.Corners[Corner].X >= -EXACT_TOLERANCE);
      // The ease runs from 0 at x -10 to 40 at x 30 along y = 0
      if Abs(Part.Corners[Corner].Y) < EXACT_TOLERANCE then
        AssertNear('in proportion', Part.Corners[Corner].X + 10, Part.Ease[Corner], FINE_TOLERANCE);
    end;
  end;
  // x from 0 to 30 under the slope from (30, 0) to (0, 30)
  AssertNear('its area', 30 * 30 / 2, Area, FINE_TOLERANCE);
end;

initialization
  RegisterTest(TTestDrapeFit);
end.
