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

// Re-draping from the last result (issue #202): after a change to the
// patterns or the body, each new vertex starts where the old drape put the
// same place of the fabric, instead of where the placements put it.
// - The old export and the new are described alike: each copy's flat mesh in
//   the piece's own frame (its anchor at the origin, a mirrored copy
//   mirrored), and which copies each seam sews together.
// - A new vertex inside the old flat piece takes its barycentric coordinates
//   in the old triangle there, applied to that triangle's draped corners.
// - A vertex outside it, where the piece has grown, takes its coordinates in
//   the nearest old triangle, extended past it rather than held to its edge,
//   so the growth carries on along the draped cloth there.
// - It is refused, with what changed, when the result is not of the old
//   export, or copies were added or removed, or a seam sews other copies.
// The caller works out the old export's hash and reads its files, so this
// unit needs no files and no hashing.
unit Sloper.Core.DrapeRestart;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Mesher, Sloper.Core.DrapeFit;

type
  // One placed copy of an export
  TRestartObject = record
    // Its name, as the scene and messages give it
    Name: string;
    Source, Copy: integer;
    PieceKey: string;
    // Its flat mesh in the piece's own frame, mm
    Mesh: TFlatMesh;
  end;

  TRestartObjectArray = array of TRestartObject;

  // A seam sewing two copies of an export together
  TRestartSeam = record
    Name: string;
    Source: integer;
    SeamKey: string;
    // The copies it sews, as indexes into the export's objects
    First, Second: integer;
  end;

  TRestartSeamArray = array of TRestartSeam;

  TRestartExport = record
    Objects: TRestartObjectArray;
    Seams: TRestartSeamArray;
  end;

  TVec3Arrays = array of TVec3Array;

// Each new object's vertices where the drape starts them: on the old
// export's result, Draped, matched by source, piece and copy. False, with
// what changed, when Draped is not of the old export (ExpectedHash is its
// hash), its vertices do not match the old meshes, copies were added or
// removed, or a seam sews other copies than it did.
function RestartStarts(const Old, New: TRestartExport; const Draped: TDrapeResult; const ExpectedHash: string;
  out Starts: TVec3Arrays; out ErrorMessage: string): boolean;
// Each of Points placed as Mesh's flat triangles map onto Draped, its
// vertices draped: inside a triangle by its barycentric coordinates there,
// outside the mesh by those in the nearest triangle, extended
function MapOntoDraped(const Mesh: TFlatMesh; const Draped: TVec3Array; const Points: TVec2Array): TVec3Array;
// The cells of the grid MapOntoDraped finds Mesh's triangles in, for tests
function RestartGridCells(const Mesh: TFlatMesh): integer;

resourcestring
  rsRestartOtherExport = 'The last result is from an earlier export';
  rsRestartObjectCount = 'The last result has %d objects, but its export has %d';
  rsRestartVertexCount = 'Object %d of the last result has %d vertices, but its mesh has %d';
  rsRestartCopyAdded = '%s is placed now but was not when it was last draped';
  rsRestartCopyRemoved = '%s was draped last time but is not placed now';
  rsRestartSeamChanged = 'Seam %s sews other pieces than when it was last draped';
  rsRestartFromPlacements = '%s, so the drape starts from the placements';

implementation

uses
  SysUtils, Math;

const
  // A triangle with less area than this, mm², has none and places nothing
  MIN_AREA = 1e-9;
  // How far outside a triangle, as a barycentric coordinate, a point still
  // counts as in it: one on an edge shared by two
  INSIDE_SLACK = 1e-9;
  // About how many triangles share a cell of the grid
  TRIANGLES_PER_CELL = 2;
  // The most cells for each triangle, however wide and flat the mesh
  CELLS_PER_TRIANGLE = 4;

type
  TIndexArray = array of integer;

  // The old mesh's triangles by where they are, so the one under a point is
  // found among a few
  TTriangleGrid = record
    Lowest: TVec2;
    Size: double;
    Across, Down: integer;
    Cells: array of TIndexArray;
  end;

function ObjectKey(const Item: TRestartObject): string;
begin
  Result := Format('%d:%s:%d', [Item.Source, Item.PieceKey, Item.Copy]);
end;

function SeamKey(const Export: TRestartExport; const Seam: TRestartSeam): string;
var
  First, Second: string;
begin
  First := ObjectKey(Export.Objects[Seam.First]);
  Second := ObjectKey(Export.Objects[Seam.Second]);
  // Sewn either way round, it is the same seam
  if First > Second then
    Result := Format('%d:%s:%s:%s', [Seam.Source, Seam.SeamKey, Second, First])
  else
    Result := Format('%d:%s:%s:%s', [Seam.Source, Seam.SeamKey, First, Second]);
end;

function FindObject(const Export: TRestartExport; const Key: string): integer;
begin
  for Result := 0 to High(Export.Objects) do
    if ObjectKey(Export.Objects[Result]) = Key then
      Exit;
  Result := -1;
end;

function HasSeam(const Export: TRestartExport; const Key: string): boolean;
var
  Seam: TRestartSeam;
begin
  for Seam in Export.Seams do
    if SeamKey(Export, Seam) = Key then
      Exit(True);
  Result := False;
end;

// Point's barycentric coordinates in the triangle Corner0, Corner1, Corner2;
// False for one with no area
function Barycentric(const Point, Corner0, Corner1, Corner2: TVec2; out Weight0, Weight1, Weight2: double): boolean;
var
  Area: double;
begin
  Weight0 := 0;
  Weight1 := 0;
  Weight2 := 0;
  Area := (Corner1.X - Corner0.X) * (Corner2.Y - Corner0.Y) - (Corner2.X - Corner0.X) * (Corner1.Y - Corner0.Y);
  if Abs(Area) < 2 * MIN_AREA then
    Exit(False);
  Weight1 := ((Point.X - Corner0.X) * (Corner2.Y - Corner0.Y) - (Corner2.X - Corner0.X) * (Point.Y - Corner0.Y)) / Area;
  Weight2 := ((Corner1.X - Corner0.X) * (Point.Y - Corner0.Y) - (Point.X - Corner0.X) * (Corner1.Y - Corner0.Y)) / Area;
  Weight0 := 1 - Weight1 - Weight2;
  Result := True;
end;

function SegmentDistance(const Point, Start, Finish: TVec2): double;
var
  Along, Span: double;
  Edge: TVec2;
begin
  Edge := Vec2(Finish.X - Start.X, Finish.Y - Start.Y);
  Span := Edge.X * Edge.X + Edge.Y * Edge.Y;
  if Span <= 0 then
    Exit(Distance(Point, Start));
  Along := EnsureRange(((Point.X - Start.X) * Edge.X + (Point.Y - Start.Y) * Edge.Y) / Span, 0, 1);
  Result := Distance(Point, Vec2(Start.X + Edge.X * Along, Start.Y + Edge.Y * Along));
end;

function TriangleDistance(const Point, Corner0, Corner1, Corner2: TVec2): double;
var
  Weight0, Weight1, Weight2: double;
begin
  if Barycentric(Point, Corner0, Corner1, Corner2, Weight0, Weight1, Weight2) and (Weight0 >= -INSIDE_SLACK) and
    (Weight1 >= -INSIDE_SLACK) and (Weight2 >= -INSIDE_SLACK) then
    Exit(0);
  Result := Min(SegmentDistance(Point, Corner0, Corner1), Min(SegmentDistance(Point, Corner1, Corner2), SegmentDistance(Point, Corner2, Corner0)));
end;

function CellAt(const Grid: TTriangleGrid; const Point: TVec2; out Column, Row: integer): boolean;
begin
  Column := Floor((Point.X - Grid.Lowest.X) / Grid.Size);
  Row := Floor((Point.Y - Grid.Lowest.Y) / Grid.Size);
  Result := (Column >= 0) and (Column < Grid.Across) and (Row >= 0) and (Row < Grid.Down);
end;

function BuildGrid(const Mesh: TFlatMesh): TTriangleGrid;
var
  Highest, Corner: TVec2;
  Triangle: TMeshTriangle;
  Index, Column, Row, FirstColumn, LastColumn, FirstRow, LastRow, Cell: integer;
  Width, Height: double;
  Corners: array[0..2] of TVec2;
begin
  Result := Default(TTriangleGrid);
  if Length(Mesh.Points) = 0 then
    Exit;
  Result.Lowest := Mesh.Points[0];
  Highest := Mesh.Points[0];
  for Corner in Mesh.Points do
  begin
    Result.Lowest := Vec2(Min(Result.Lowest.X, Corner.X), Min(Result.Lowest.Y, Corner.Y));
    Highest := Vec2(Max(Highest.X, Corner.X), Max(Highest.Y, Corner.Y));
  end;
  Width := Max(Highest.X - Result.Lowest.X, MIN_AREA);
  Height := Max(Highest.Y - Result.Lowest.Y, MIN_AREA);
  Result.Size := Max(Sqrt(Width * Height * TRIANGLES_PER_CELL / Max(1, Length(Mesh.Triangles))), MIN_AREA);
  // A mesh wide and flat would need cells by the million, or more than an
  // integer counts: larger cells keep them few
  while (Int(Width / Result.Size) + 1) * (Int(Height / Result.Size) + 1) > Max(1, Length(Mesh.Triangles)) * CELLS_PER_TRIANGLE do
    Result.Size := Result.Size * 2;
  Result.Across := Max(1, Ceil(Width / Result.Size));
  Result.Down := Max(1, Ceil(Height / Result.Size));
  SetLength(Result.Cells, Result.Across * Result.Down);
  for Index := 0 to High(Mesh.Triangles) do
  begin
    Triangle := Mesh.Triangles[Index];
    Corners[0] := Mesh.Points[Triangle.First];
    Corners[1] := Mesh.Points[Triangle.Second];
    Corners[2] := Mesh.Points[Triangle.Third];
    FirstColumn := EnsureRange(Floor((MinValue([Corners[0].X, Corners[1].X, Corners[2].X]) - Result.Lowest.X) / Result.Size), 0,
      Result.Across - 1);
    LastColumn := EnsureRange(Floor((MaxValue([Corners[0].X, Corners[1].X, Corners[2].X]) - Result.Lowest.X) / Result.Size), 0,
      Result.Across - 1);
    FirstRow := EnsureRange(Floor((MinValue([Corners[0].Y, Corners[1].Y, Corners[2].Y]) - Result.Lowest.Y) / Result.Size), 0,
      Result.Down - 1);
    LastRow := EnsureRange(Floor((MaxValue([Corners[0].Y, Corners[1].Y, Corners[2].Y]) - Result.Lowest.Y) / Result.Size), 0,
      Result.Down - 1);
    for Row := FirstRow to LastRow do
      for Column := FirstColumn to LastColumn do
      begin
        Cell := Row * Result.Across + Column;
        Insert(Index, Result.Cells[Cell], Length(Result.Cells[Cell]));
      end;
  end;
end;

// The triangle Point is in, by the grid, or -1
function ContainingTriangle(const Mesh: TFlatMesh; const Grid: TTriangleGrid; const Point: TVec2): integer;
var
  Column, Row: integer;
  Triangle: TMeshTriangle;
  Weight0, Weight1, Weight2: double;
begin
  if not CellAt(Grid, Point, Column, Row) then
    Exit(-1);
  for Result in Grid.Cells[Row * Grid.Across + Column] do
  begin
    Triangle := Mesh.Triangles[Result];
    if Barycentric(Point, Mesh.Points[Triangle.First], Mesh.Points[Triangle.Second], Mesh.Points[Triangle.Third], Weight0, Weight1, Weight2) and
      (Weight0 >= -INSIDE_SLACK) and (Weight1 >= -INSIDE_SLACK) and (Weight2 >= -INSIDE_SLACK) then
      Exit;
  end;
  Result := -1;
end;

// How far Point is from the grid's cell, 0 inside it
function CellDistance(const Grid: TTriangleGrid; const Point: TVec2; Column, Row: integer): double;
var
  Left, Top: double;
begin
  Left := Grid.Lowest.X + Column * Grid.Size;
  Top := Grid.Lowest.Y + Row * Grid.Size;
  Result := Hypot(Max(0, Max(Left - Point.X, Point.X - (Left + Grid.Size))), Max(0, Max(Top - Point.Y, Point.Y - (Top + Grid.Size))));
end;

// The triangle with area nearest Point, or -1 when none has any: the grid's
// cells searched in rings outward from the one nearest Point, until a whole
// ring is further away than the nearest triangle found
function NearestTriangle(const Mesh: TFlatMesh; const Grid: TTriangleGrid; const Point: TVec2): integer;
var
  Centre, Middle, Column, Row, Ring, Index: integer;
  Triangle: TMeshTriangle;
  Gap, Least, Weight0, Weight1, Weight2: double;
  Nearer: boolean;
begin
  Result := -1;
  Least := MaxDouble;
  CellAt(Grid, Point, Centre, Middle);
  Centre := EnsureRange(Centre, 0, Grid.Across - 1);
  Middle := EnsureRange(Middle, 0, Grid.Down - 1);
  for Ring := 0 to Max(Grid.Across, Grid.Down) do
  begin
    Nearer := False;
    for Row := Max(0, Middle - Ring) to Min(Grid.Down - 1, Middle + Ring) do
      for Column := Max(0, Centre - Ring) to Min(Grid.Across - 1, Centre + Ring) do
      begin
        // Only the ring's own cells: those inside it were searched before
        if (Abs(Row - Middle) <> Ring) and (Abs(Column - Centre) <> Ring) then
          Continue;
        if CellDistance(Grid, Point, Column, Row) >= Least then
          Continue;
        Nearer := True;
        for Index in Grid.Cells[Row * Grid.Across + Column] do
        begin
          Triangle := Mesh.Triangles[Index];
          if not Barycentric(Point, Mesh.Points[Triangle.First], Mesh.Points[Triangle.Second], Mesh.Points[Triangle.Third], Weight0, Weight1, Weight2) then
            Continue;
          Gap := TriangleDistance(Point, Mesh.Points[Triangle.First], Mesh.Points[Triangle.Second], Mesh.Points[Triangle.Third]);
          if Gap < Least then
          begin
            Least := Gap;
            Result := Index;
          end;
        end;
      end;
    if not Nearer and (Result >= 0) then
      Break;
  end;
end;

function MapOntoDraped(const Mesh: TFlatMesh; const Draped: TVec3Array; const Points: TVec2Array): TVec3Array;
var
  Grid: TTriangleGrid;
  Index, Found: integer;
  Triangle: TMeshTriangle;
  Weight0, Weight1, Weight2: double;
begin
  Result := nil;
  SetLength(Result, Length(Points));
  Grid := BuildGrid(Mesh);
  for Index := 0 to High(Points) do
  begin
    Found := ContainingTriangle(Mesh, Grid, Points[Index]);
    if Found < 0 then
      Found := NearestTriangle(Mesh, Grid, Points[Index]);
    if Found < 0 then
    begin
      // A mesh with no area to place by: its first vertex, as near as any
      if Length(Draped) > 0 then
        Result[Index] := Draped[0];
      Continue;
    end;
    Triangle := Mesh.Triangles[Found];
    Barycentric(Points[Index], Mesh.Points[Triangle.First], Mesh.Points[Triangle.Second], Mesh.Points[Triangle.Third], Weight0, Weight1, Weight2);
    Result[Index] := Draped[Triangle.First] * Weight0 + Draped[Triangle.Second] * Weight1 + Draped[Triangle.Third] * Weight2;
  end;
end;

function RestartStarts(const Old, New: TRestartExport; const Draped: TDrapeResult; const ExpectedHash: string;
  out Starts: TVec3Arrays; out ErrorMessage: string): boolean;

  function Refuse(const Why: string): boolean;
  begin
    ErrorMessage := Format(rsRestartFromPlacements, [Why]);
    Starts := nil;
    Result := False;
  end;

var
  Index, Before: integer;
  Seam: TRestartSeam;
begin
  Starts := nil;
  ErrorMessage := '';
  if Draped.Hash <> ExpectedHash then
    Exit(Refuse(rsRestartOtherExport));
  if Length(Draped.Objects) <> Length(Old.Objects) then
    Exit(Refuse(Format(rsRestartObjectCount, [Length(Draped.Objects), Length(Old.Objects)])));
  for Index := 0 to High(Old.Objects) do
    if Length(Draped.Objects[Index].Vertices) <> Length(Old.Objects[Index].Mesh.Points) then
      Exit(Refuse(Format(rsRestartVertexCount, [Index + 1, Length(Draped.Objects[Index].Vertices),
        Length(Old.Objects[Index].Mesh.Points)])));
  for Index := 0 to High(New.Objects) do
    if FindObject(Old, ObjectKey(New.Objects[Index])) < 0 then
      Exit(Refuse(Format(rsRestartCopyAdded, [New.Objects[Index].Name])));
  for Index := 0 to High(Old.Objects) do
    if FindObject(New, ObjectKey(Old.Objects[Index])) < 0 then
      Exit(Refuse(Format(rsRestartCopyRemoved, [Old.Objects[Index].Name])));
  for Seam in New.Seams do
    if not HasSeam(Old, SeamKey(New, Seam)) then
      Exit(Refuse(Format(rsRestartSeamChanged, [Seam.Name])));
  for Seam in Old.Seams do
    if not HasSeam(New, SeamKey(Old, Seam)) then
      Exit(Refuse(Format(rsRestartSeamChanged, [Seam.Name])));
  SetLength(Starts, Length(New.Objects));
  for Index := 0 to High(New.Objects) do
  begin
    Before := FindObject(Old, ObjectKey(New.Objects[Index]));
    Starts[Index] := MapOntoDraped(Old.Objects[Before].Mesh, Draped.Objects[Before].Vertices, New.Objects[Index].Mesh.Points);
  end;
  Result := True;
end;

function RestartGridCells(const Mesh: TFlatMesh): integer;
begin
  Result := Length(BuildGrid(Mesh).Cells);
end;

end.
