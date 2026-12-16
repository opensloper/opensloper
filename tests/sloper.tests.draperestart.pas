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

// Re-draping from the last result: new vertices mapped onto an old drape, on
// hand-made meshes draped flat in space or round a cylinder, and what is
// refused.
unit Sloper.Tests.DrapeRestart;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Mesher,
  Sloper.Core.DrapeFit, Sloper.Core.DrapeRestart;

type
  TTestDrapeRestart = class(TOSTestCase)
  private
    procedure AssertVecNear3(const Msg: string; const Expected, Actual: TVec3; Tolerance: double = FINE_TOLERANCE);
    // An export of two copies of piece 5, the second copy beside the first,
    // with seam 9 sewing them together
    function TwoCopies(const Mesh: TFlatMesh): TRestartExport;
    // The result of draping Export, each copy flat in space, the second
    // 500 mm to the side of the first
    function FlatInSpace(const Export: TRestartExport): TDrapeResult;
    procedure AssertRefused(const Msg: string; const Old, New: TRestartExport; const Draped: TDrapeResult; const Expected: string);
  published
    procedure TestUnchangedGivesTheResult;
    procedure TestFlatDrapeCarriesGrowth;
    procedure TestRoundACylinder;
    procedure TestMatchedByCopyNotOrder;
    procedure TestSeamEitherWayRound;
    procedure TestThousandsOfPoints;
    procedure TestRefusesAnotherExport;
    procedure TestRefusesOtherVertices;
    procedure TestRefusesCopiesAddedOrRemoved;
    procedure TestRefusesSeamSewingOthers;
    // A mesh wide and flat, however wide, is found in a grid of a few cells
    procedure TestFlatWideMeshFewCells;
  end;

implementation

const
  HASH = 'abc';
  PIECE = '5';
  SEAM = '9';
  SOURCE_ID = 1;
  // mm between the two copies as draped
  BESIDE = 500;
  // The cylinder's radius, mm
  CYLINDER_RADIUS = 100;

// A rectangle Width by Height from Left, Top, in squares Step across, each
// cut into two triangles
function GridMesh(Left, Top, Width, Height, Step: double): TFlatMesh;
var
  Across, Down, Column, Row, Corner: integer;

  function At(AColumn, ARow: integer): integer;
  begin
    Result := ARow * (Across + 1) + AColumn;
  end;

  procedure AddTriangle(First, Second, Third: integer);
  var
    Triangle: TMeshTriangle;
  begin
    Triangle.First := First;
    Triangle.Second := Second;
    Triangle.Third := Third;
    Insert(Triangle, Result.Triangles, Length(Result.Triangles));
  end;

begin
  Result := Default(TFlatMesh);
  Across := Round(Width / Step);
  Down := Round(Height / Step);
  SetLength(Result.Points, (Across + 1) * (Down + 1));
  for Row := 0 to Down do
    for Column := 0 to Across do
    begin
      Corner := At(Column, Row);
      Result.Points[Corner] := Vec2(Left + Width * Column / Across, Top + Height * Row / Down);
    end;
  for Row := 0 to Down - 1 do
    for Column := 0 to Across - 1 do
    begin
      AddTriangle(At(Column, Row), At(Column + 1, Row), At(Column + 1, Row + 1));
      AddTriangle(At(Column, Row), At(Column + 1, Row + 1), At(Column, Row + 1));
    end;
end;

// A flat point laid in space by a turn and a move: across stays across, down
// slopes back
function InSpace(const Point: TVec2; Offset: double): TVec3;
begin
  Result := Vec3(Point.X + Offset, 0.6 * Point.Y + 200, -0.8 * Point.Y + 300);
end;

// A flat point wrapped round a cylinder about the z axis, keeping its lengths
function RoundCylinder(const Point: TVec2): TVec3;
begin
  Result := Vec3(CYLINDER_RADIUS * Sin(Point.X / CYLINDER_RADIUS), -CYLINDER_RADIUS * Cos(Point.X / CYLINDER_RADIUS), -Point.Y);
end;

function Grown(const Mesh: TFlatMesh; Factor: double; const Centre: TVec2): TFlatMesh;
var
  Index: integer;
begin
  Result := Mesh;
  Result.Points := Copy(Mesh.Points);
  for Index := 0 to High(Result.Points) do
    Result.Points[Index] := Vec2(Centre.X + (Mesh.Points[Index].X - Centre.X) * Factor, Centre.Y + (Mesh.Points[Index].Y - Centre.Y) * Factor);
end;

procedure TTestDrapeRestart.AssertVecNear3(const Msg: string; const Expected, Actual: TVec3; Tolerance: double);
begin
  AssertNear(Msg + ' x', Expected.X, Actual.X, Tolerance);
  AssertNear(Msg + ' y', Expected.Y, Actual.Y, Tolerance);
  AssertNear(Msg + ' z', Expected.Z, Actual.Z, Tolerance);
end;

function TTestDrapeRestart.TwoCopies(const Mesh: TFlatMesh): TRestartExport;
var
  CopyNumber: integer;
begin
  Result := Default(TRestartExport);
  SetLength(Result.Objects, 2);
  for CopyNumber := 1 to 2 do
  begin
    Result.Objects[CopyNumber - 1].Name := Format('Front %d', [CopyNumber]);
    Result.Objects[CopyNumber - 1].Source := SOURCE_ID;
    Result.Objects[CopyNumber - 1].PieceKey := PIECE;
    Result.Objects[CopyNumber - 1].Copy := CopyNumber;
    Result.Objects[CopyNumber - 1].Mesh := Mesh;
  end;
  SetLength(Result.Seams, 1);
  Result.Seams[0].Name := 'Centre';
  Result.Seams[0].Source := SOURCE_ID;
  Result.Seams[0].SeamKey := SEAM;
  Result.Seams[0].First := 0;
  Result.Seams[0].Second := 1;
end;

function TTestDrapeRestart.FlatInSpace(const Export: TRestartExport): TDrapeResult;
var
  Item, Index: integer;
begin
  Result := Default(TDrapeResult);
  Result.Hash := HASH;
  SetLength(Result.Objects, Length(Export.Objects));
  for Item := 0 to High(Export.Objects) do
  begin
    Result.Objects[Item].Name := Export.Objects[Item].Name;
    SetLength(Result.Objects[Item].Vertices, Length(Export.Objects[Item].Mesh.Points));
    for Index := 0 to High(Export.Objects[Item].Mesh.Points) do
      Result.Objects[Item].Vertices[Index] := InSpace(Export.Objects[Item].Mesh.Points[Index], Item * BESIDE);
  end;
end;

procedure TTestDrapeRestart.AssertRefused(const Msg: string; const Old, New: TRestartExport; const Draped: TDrapeResult;
  const Expected: string);
var
  Starts: TVec3Arrays;
  Err: string;
begin
  AssertFalse(Msg, RestartStarts(Old, New, Draped, HASH, Starts, Err));
  AssertEquals(Msg, Format(rsRestartFromPlacements, [Expected]), Err);
  AssertEquals(Msg + ': no starts', 0, Length(Starts));
end;

procedure TTestDrapeRestart.TestUnchangedGivesTheResult;
var
  Old: TRestartExport;
  Draped: TDrapeResult;
  Starts: TVec3Arrays;
  Err: string;
  Item, Index: integer;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  // Round a cylinder, so the cloth is curved
  for Index := 0 to High(Old.Objects[0].Mesh.Points) do
    Draped.Objects[0].Vertices[Index] := RoundCylinder(Old.Objects[0].Mesh.Points[Index]);
  AssertTrue(Err, RestartStarts(Old, Old, Draped, HASH, Starts, Err));
  AssertEquals('each copy', 2, Length(Starts));
  for Item := 0 to 1 do
    for Index := 0 to High(Starts[Item]) do
      AssertVecNear3(Format('copy %d vertex %d', [Item + 1, Index]), Draped.Objects[Item].Vertices[Index], Starts[Item][Index]);
end;

// Laid flat in space, the old drape is one move and turn of the flat piece, so
// every new vertex, grown past the old outline or not, goes by the same
procedure TTestDrapeRestart.TestFlatDrapeCarriesGrowth;
var
  Old, New: TRestartExport;
  Draped: TDrapeResult;
  Starts: TVec3Arrays;
  Err: string;
  Item, Index, Outside: integer;
  Point: TVec2;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  // A finer mesh of the piece grown by a tenth about its middle
  New := TwoCopies(Grown(GridMesh(0, 0, 150, 80, 7.5), 1.1, Vec2(75, 40)));
  AssertTrue(Err, RestartStarts(Old, New, Draped, HASH, Starts, Err));
  Outside := 0;
  for Item := 0 to 1 do
    for Index := 0 to High(Starts[Item]) do
    begin
      Point := New.Objects[Item].Mesh.Points[Index];
      if (Point.X < 0) or (Point.X > 150) or (Point.Y < 0) or (Point.Y > 80) then
        Inc(Outside);
      AssertVecNear3(Format('copy %d vertex %d', [Item + 1, Index]), InSpace(Point, Item * BESIDE), Starts[Item][Index]);
    end;
  AssertTrue('some grown past the old outline', Outside > 0);
end;

// Round a cylinder, a vertex inside the old piece lies on the cloth, between
// its chords and the cylinder; one past its edge carries on along the last
// triangle, about as far again
procedure TTestDrapeRestart.TestRoundACylinder;
const
  CYLINDER_WIDTH = 150;
  CYLINDER_GROWTH = 15;
  CYLINDER_STEP = 10;
var
  Old, New: TRestartExport;
  Draped: TDrapeResult;
  Starts: TVec3Arrays;
  Err: string;
  Index: integer;
  Point: TVec2;
  Start, Edge: TVec3;
  Radius: double;
begin
  Old := TwoCopies(GridMesh(0, 0, CYLINDER_WIDTH, 80, CYLINDER_STEP));
  Draped := FlatInSpace(Old);
  for Index := 0 to High(Old.Objects[0].Mesh.Points) do
    Draped.Objects[0].Vertices[Index] := RoundCylinder(Old.Objects[0].Mesh.Points[Index]);
  New := TwoCopies(GridMesh(0, 0, CYLINDER_WIDTH + CYLINDER_GROWTH, 80, 5));
  AssertTrue(Err, RestartStarts(Old, New, Draped, HASH, Starts, Err));
  for Index := 0 to High(Starts[0]) do
  begin
    Point := New.Objects[0].Mesh.Points[Index];
    Start := Starts[0][Index];
    Radius := Sqrt(Sqr(Start.X) + Sqr(Start.Y));
    AssertNear(Format('vertex %d keeps its height', [Index]), -Point.Y, Start.Z, FINE_TOLERANCE);
    if Point.X <= CYLINDER_WIDTH then
      AssertTrue(Format('vertex %d on the cloth: %.4f mm from the axis', [Index, Radius]),
        (Radius >= CYLINDER_RADIUS * Cos(CYLINDER_STEP / 2 / CYLINDER_RADIUS) - FINE_TOLERANCE) and (Radius <= CYLINDER_RADIUS + FINE_TOLERANCE))
    else
    begin
      Edge := RoundCylinder(Vec2(CYLINDER_WIDTH, Point.Y));
      AssertNear(Format('vertex %d as far past the edge', [Index]), Point.X - CYLINDER_WIDTH, Distance3(Edge, Start), 0.01 * CYLINDER_GROWTH);
      AssertTrue(Format('vertex %d off the cylinder, along it: %.4f mm from the axis', [Index, Radius]), Radius > CYLINDER_RADIUS);
    end;
  end;
end;

procedure TTestDrapeRestart.TestMatchedByCopyNotOrder;
var
  Old, New: TRestartExport;
  Draped: TDrapeResult;
  Starts: TVec3Arrays;
  Err: string;
  Swapped: TRestartObject;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  New := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Swapped := New.Objects[0];
  New.Objects[0] := New.Objects[1];
  New.Objects[1] := Swapped;
  AssertTrue(Err, RestartStarts(Old, New, Draped, HASH, Starts, Err));
  AssertVecNear3('copy 2 first, where it was', InSpace(Vec2(0, 0), BESIDE), Starts[0][0]);
  AssertVecNear3('copy 1 second, where it was', InSpace(Vec2(0, 0), 0), Starts[1][0]);
end;

procedure TTestDrapeRestart.TestSeamEitherWayRound;
var
  Old, New: TRestartExport;
  Starts: TVec3Arrays;
  Err: string;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  New := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  New.Seams[0].First := 1;
  New.Seams[0].Second := 0;
  AssertTrue(Err, RestartStarts(Old, New, FlatInSpace(Old), HASH, Starts, Err));
end;

// A piece as large as a skirt panel at 5 mm, grown a twentieth: every vertex
// placed, as the flat drape gives it, in well under a second
procedure TTestDrapeRestart.TestThousandsOfPoints;
var
  Old, New: TRestartExport;
  Draped: TDrapeResult;
  Starts: TVec3Arrays;
  Err: string;
  Index: integer;
begin
  Old := TwoCopies(GridMesh(0, 0, 400, 300, 5));
  Draped := FlatInSpace(Old);
  New := TwoCopies(Grown(GridMesh(0, 0, 400, 300, 5), 1.05, Vec2(200, 150)));
  AssertTrue('thousands', Length(New.Objects[0].Mesh.Points) > 4000);
  AssertTrue(Err, RestartStarts(Old, New, Draped, HASH, Starts, Err));
  for Index := 0 to High(Starts[1]) do
    AssertVecNear3(Format('vertex %d', [Index]), InSpace(New.Objects[1].Mesh.Points[Index], BESIDE), Starts[1][Index]);
end;

procedure TTestDrapeRestart.TestRefusesAnotherExport;
var
  Old: TRestartExport;
  Draped: TDrapeResult;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  Draped.Hash := 'def';
  AssertRefused('another export', Old, Old, Draped, rsRestartOtherExport);
end;

procedure TTestDrapeRestart.TestRefusesOtherVertices;
var
  Old: TRestartExport;
  Draped: TDrapeResult;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  SetLength(Draped.Objects[1].Vertices, 3);
  AssertRefused('vertices', Old, Old, Draped, Format(rsRestartVertexCount, [2, 3, Length(Old.Objects[1].Mesh.Points)]));
  SetLength(Draped.Objects, 1);
  AssertRefused('objects', Old, Old, Draped, Format(rsRestartObjectCount, [1, 2]));
end;

procedure TTestDrapeRestart.TestRefusesCopiesAddedOrRemoved;
var
  Old, New: TRestartExport;
  Draped: TDrapeResult;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  New := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  SetLength(New.Objects, 3);
  New.Objects[2] := New.Objects[1];
  New.Objects[2].Copy := 3;
  New.Objects[2].Name := 'Front 3';
  AssertRefused('added', Old, New, Draped, Format(rsRestartCopyAdded, ['Front 3']));
  New := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  SetLength(New.Objects, 1);
  New.Seams := nil;
  AssertRefused('removed', Old, New, Draped, Format(rsRestartCopyRemoved, ['Front 2']));
end;

procedure TTestDrapeRestart.TestRefusesSeamSewingOthers;
var
  Old, New: TRestartExport;
  Draped: TDrapeResult;
begin
  Old := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  Draped := FlatInSpace(Old);
  New := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  New.Seams[0].Second := 0;
  AssertRefused('other copies', Old, New, Draped, Format(rsRestartSeamChanged, ['Centre']));
  New := TwoCopies(GridMesh(0, 0, 150, 80, 10));
  New.Seams := nil;
  AssertRefused('no longer sewn', Old, New, Draped, Format(rsRestartSeamChanged, ['Centre']));
end;

procedure TTestDrapeRestart.TestFlatWideMeshFewCells;
const
  // The most cells a one-triangle mesh needs
  FEW_CELLS = 16;
var
  Mesh: TFlatMesh;
begin
  Mesh := Default(TFlatMesh);
  Mesh.Points := [Vec2(-1e6, 0), Vec2(1e6, 0), Vec2(0, 0)];
  SetLength(Mesh.Triangles, 1);
  Mesh.Triangles[0].First := 0;
  Mesh.Triangles[0].Second := 1;
  Mesh.Triangles[0].Third := 2;
  AssertTrue('few cells', RestartGridCells(Mesh) <= FEW_CELLS);
end;

initialization
  RegisterTest(TTestDrapeRestart);

end.
