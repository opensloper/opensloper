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

// How a draped garment fits: the result Blender writes after a drape
// (NAME.result.json, see the drape script), read and checked against the
// meshes it was draped from, and the two fit maps worked out from it.
// - Stretch, for each triangle: the flat triangle as drafted against the
//   draped one. F = Ds Dm^-1, where Dm holds the drafted edges and Ds the
//   draped ones; the principal stretches are the square roots of the
//   eigenvalues of FᵀF, and the stretch along a direction g is |F g|.
// - Ease, for each vertex: its distance to the body, signed by the body's
//   outward normals, so a vertex inside the body is negative.
// The meshes are the drape's flat meshes (Sloper.Core.DrapeMesh), in the order
// the export writes its objects, and the hash the caller works out for that
// export: a result of another export is refused, never shown on the wrong
// mesh. A summary of each copy gives its stretch at the 95th percentile by
// area, its most stretch and its least ease, each with the seam or edge it is
// nearest. Drafted coordinates, mm; the result and the body in Blender's
// axes, mm. No LCL dependency.
unit Sloper.Core.DrapeFit;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Mesher, Sloper.Core.BodyForm, Sloper.Core.Piece,
  Sloper.Core.Pattern;

const
  // The share of a copy's area the summary's stretch covers: 95% of it is
  // stretched no more
  FIT_STRETCH_SHARE = 0.95;
  // The fit maps' colours, as the drape script gives them. Stretch is white
  // as drafted, red at this strain or more and blue at this compression or
  // more.
  FIT_STRETCH_RED = 0.2;
  FIT_COMPRESSION_BLUE = 0.1;
  // Ease, mm: red at 0 or inside the body, yellow here, green from here on
  FIT_EASE_YELLOW = 10;
  FIT_EASE_GREEN = 30;

type
  // One object of a result: the draped vertices of one placed copy, in the
  // order of its mesh's points
  TDrapeResultObject = record
    Name: string;
    Vertices: TVec3Array;
  end;

  TDrapeResultObjectArray = array of TDrapeResultObject;

  TDrapeResult = record
    // The hash of the export it was draped from
    Hash: string;
    // The frame the vertices are from
    Frame: integer;
    Objects: TDrapeResultObjectArray;
  end;

  // A placed copy as it was exported: its flat mesh as drafted, and its grain
  // as a direction of length 1 in the same frame
  TFitPiece = record
    Mesh: TFlatMesh;
    Grain: TVec2;
  end;

  TFitPieceArray = array of TFitPiece;

  // How much a triangle is stretched, as a ratio of its drafted size: 1 is
  // as drafted, 1.05 is 5% longer, 0.9 is 10% shorter (compressed)
  TTriangleStretch = record
    // The principal stretches: the most and the least it is stretched in
    // any direction
    Largest, Smallest: double;
    // Along the grain and across it
    AlongGrain, AcrossGrain: double;
  end;

  TTriangleStretchArray = array of TTriangleStretch;

  // The fit maps of one placed copy
  TCopyFit = record
    // One for each triangle of its mesh, in order
    Stretch: TTriangleStretchArray;
    // One for each vertex, in mm: positive outside the body, negative
    // inside it; empty when the drape has no body
    Ease: array of double;
  end;

  TCopyFitArray = array of TCopyFit;

  // Where on a piece something is: by the seam its nearest edge is sewn in,
  // or by that edge when it is in no seam
  TFitPlaceKind = (fpNone, fpSeam, fpEdge);

  TFitPlace = record
    Kind: TFitPlaceKind;
    // The seam's or edge's name, as the pattern shows it
    Name: string;
    // How far from it, mm
    Distance: double;
  end;

  // A copy's fit in a few numbers. Stretches are ratios, 1 as drafted.
  TCopyFitSummary = record
    // No more stretched than this over FIT_STRETCH_SHARE of its area
    Stretch95: double;
    MostStretch: double;
    MostStretchNear: TFitPlace;
    // Without a body there is no ease
    HasEase: boolean;
    LeastEase: double;
    LeastEaseNear: TFitPlace;
  end;

  // A fit map's colour, each channel from 0 to 1
  TFitColour = record
    Red, Green, Blue: double;
  end;

  // A triangle of a fit map, as drafted, with its stretch and the ease at
  // each corner (mm; 0 when the drape has no body)
  TFitMapTriangle = record
    Corners: array[0..2] of TVec2;
    Ease: array[0..2] of double;
    Stretch: TTriangleStretch;
  end;

  TFitMapTriangleArray = array of TFitMapTriangle;

  // A copy's fit maps over its piece as drafted. On a fold the mesh is opened
  // out, so it is cut at the fold, keeping the half drafted.
  TFitMapPiece = record
    PieceKey: string;
    // Which copy of the piece it is, from 1, and the object's name
    Copy: integer;
    Name: string;
    Triangles: TFitMapTriangleArray;
  end;

  TFitMapPieceArray = array of TFitMapPiece;

  // The fit maps of a pattern's pieces, one copy of each
  TFitMap = record
    // The frame of the simulation it is from
    Frame: integer;
    HasBody: boolean;
    Pieces: TFitMapPieceArray;
    // The files it is read from, so a change to any is seen: the drape, its
    // patterns and measurements, its body's measurements, the scene and the
    // result
    Files: array of string;
  end;

  // The body's surface, for distances to it. Triangles are kept in a grid of
  // cells, so a distance looks only at the triangles nearby. A distance marks
  // the triangles it measures, so one surface serves one thread at a time.
  TBodySurface = class
  private
    FMesh: TBodyMesh;
    // Outward, length 1, one for each triangle
    FNormals: TVec3Array;
    FLowest: TVec3;
    FCellSize: double;
    FCounts: array[0..2] of integer;
    // The triangles each cell's box touches, the cells numbered x first
    FCells: array of array of integer;
    // The query each triangle was last measured in, so a triangle in several
    // cells is measured once
    FSeen: array of integer;
    FQuery: integer;
    function CellIndex(AX, AY, AZ: integer): integer;
    function CellOf(Value: double; Axis: integer): integer;
    // How far Point is from the cell's box, 0 inside it
    function CellDistance(const Point: TVec3; AX, AY, AZ: integer): double;
  public
    // Mesh must be watertight with outward normals, as BuildBodyForm makes it,
    // and have at least one triangle
    constructor Create(const Mesh: TBodyMesh);
    // How far Point is from the surface: positive outside, negative inside
    function SignedDistance(const Point: TVec3): double;
  end;

// The result in Text, as the drape script writes it; False with a message
// when it is not one, or is over the result file's limits
function ReadDrapeResult(const Text: string; out DrapeResult: TDrapeResult; out ErrorMessage: string): boolean;
function LoadDrapeResult(const FileName: string; out DrapeResult: TDrapeResult; out ErrorMessage: string): boolean;
// The way the piece's grain runs in its drafted frame, length 1: along its
// grainline, or straight up the page when it has none, as GrainShape takes it.
// On a fold, the half opened out is the mirror image; its grain is taken to
// be the same, as it is for a fold along the grain.
function FitGrain(Piece: TPieceObject): TVec2;
// How the triangle drafted at Rest0..Rest2 is stretched when draped at
// Draped0..Draped2, Grain having length 1. A triangle with no area as drafted
// counts as unstretched.
function TriangleStretch(const Rest0, Rest1, Rest2: TVec2; const Draped0, Draped1, Draped2: TVec3;
  const Grain: TVec2): TTriangleStretch;
// The fit maps of each piece, from DrapeResult. False with a message when the
// result is not of this export: its hash is not ExpectedHash, or it has
// another number of objects, or an object another number of vertices. Body
// is nil when the drape has none, which leaves out the ease.
function ComputeDrapeFit(const Pieces: TFitPieceArray; const DrapeResult: TDrapeResult; const ExpectedHash: string;
  Body: TBodySurface; out Fits: TCopyFitArray; out ErrorMessage: string): boolean;

// The largest stretch that Share of the mesh's drafted area is stretched no
// more than, the triangles weighted by their area
function StretchPercentile(const Mesh: TFlatMesh; const Stretch: TTriangleStretchArray; Share: double): double;
// The seam or edge of the piece nearest Point, as drafted. On a fold, the half
// opened out is the mirror image of the piece, so its point is measured from
// across the fold too.
function NearestSeamOrEdge(Pattern: TPattern; Piece: TPieceObject; const Point: TVec2): TFitPlace;
// The summary of a copy of Piece, from its fit maps
function SummarizeCopyFit(Pattern: TPattern; Piece: TPieceObject; const FitPiece: TFitPiece; const Fit: TCopyFit): TCopyFitSummary;
// A triangle's colour on the stretch map: white as drafted, towards red as it
// stretches and towards blue as it bunches, whichever is further along
function StretchColour(const Stretch: TTriangleStretch): TFitColour;
// A point's colour on the ease map: red at 0 mm or inside the body, yellow at
// FIT_EASE_YELLOW, green from FIT_EASE_GREEN
function EaseColour(Ease: double): TFitColour;
// The fit maps of a copy of Piece, meshed as Mesh, over the piece as drafted;
// on a fold, cut at the fold, keeping the half drafted
function CopyFitMap(Piece: TPieceObject; Copy: integer; const Name: string; const Mesh: TFlatMesh; const Fit: TCopyFit): TFitMapPiece;

resourcestring
  rsDrapeResultWrongFormat = 'This is not a drape result';
  rsDrapeResultUnits = 'Units "%s" are not supported; use mm';
  rsDrapeResultBadObject = 'Object %d of the drape result is not valid';
  rsDrapeResultBadVertex = 'Vertex %d of object %d of the drape result is not three numbers from -%2:d to %2:d mm';
  rsDrapeResultOtherExport = 'The drape result is from another export of the drape. Drape it in Blender again';
  rsDrapeResultObjectCount = 'The drape result has %d objects, but the export has %d. Drape it in Blender again';
  rsDrapeResultVertexCount = 'Object %d of the drape result has %d vertices, but its mesh has %d. Drape it in Blender again';

implementation

uses
  SysUtils, Math, fpjson, Sloper.Core.JSON, Sloper.Core.DrapeFile, Sloper.Core.FileLimits, Sloper.Core.FileCheck,
  Sloper.Core.FileVersions, Sloper.Core.Draft, Sloper.Core.Seam, Sloper.Core.DrapePlacement;

const
  // About how many cells the body's longest side is divided into
  BODY_GRID_CELLS = 32;
  // The smallest cell, mm, for a body that is barely there
  MIN_CELL_SIZE = 1;
  // Distances closer than this, mm, are the same: a point nearest an edge or
  // corner shared by several triangles
  DISTANCE_TIE = 1e-6;
  // A drafted triangle with less area than this, mm², has none
  MIN_REST_AREA = 1e-9;
  // A vertex's coordinates: x, y and z
  VERTEX_COORDINATES = 3;
  MM_UNITS = 'mm';
  // Halvings that find a percentile's stretch, far finer than it is shown
  PERCENTILE_STEPS = 60;

function DrapeResultVersions: TFormatVersions;
begin
  Result.Current := BLENDER_RESULT_VERSION;
  Result.Steps := [];
end;

function ReadVertex(Data: TJSONData; out Vertex: TVec3): boolean;
var
  Index: integer;
  Values: array[0..VERTEX_COORDINATES - 1] of double;
begin
  Vertex := Vec3(0, 0, 0);
  Result := (Data.JSONType = jtArray) and (Data.Count = VERTEX_COORDINATES);
  if not Result then
    Exit;
  for Index := 0 to VERTEX_COORDINATES - 1 do
  begin
    if Data.Items[Index].JSONType <> jtNumber then
      Exit(False);
    Values[Index] := Data.Items[Index].AsFloat;
  end;
  Vertex := Vec3(Values[0], Values[1], Values[2]);
end;

function ReadDrapeResult(const Text: string; out DrapeResult: TDrapeResult; out ErrorMessage: string): boolean;
var
  Root, Item: TJSONObject;
  Data, VertexList: TJSONData;
  TextValue: string;
  Version, Index, Vertex: integer;
  Entry: TDrapeResultObject;
begin
  DrapeResult := Default(TDrapeResult);
  ErrorMessage := '';
  if not CheckFileSize(Text, DRAPE_RESULT_MAX_BYTES, rsLimitDrapeResult, ErrorMessage) or not ParseJSONObject(Text, Root, ErrorMessage) then
    Exit(False);
  Result := False;
  try
    if not GetJSONString(Root, 'format', TextValue) or (TextValue <> BLENDER_RESULT_FORMAT) or not GetJSONInteger(Root, 'version', Version) then
    begin
      ErrorMessage := rsDrapeResultWrongFormat;
      Exit;
    end;
    if UpgradeFile(Root, Version, DrapeResultVersions, ErrorMessage) <> vcCurrent then
      Exit;
    if not CheckFileLimits(Root, BLENDER_RESULT_FORMAT, ErrorMessage) then
      Exit;
    if not GetJSONString(Root, 'units', TextValue) or (TextValue <> MM_UNITS) then
    begin
      ErrorMessage := Format(rsDrapeResultUnits, [TextValue]);
      Exit;
    end;
    if not GetJSONString(Root, 'hash', DrapeResult.Hash) or not GetJSONInteger(Root, 'frame', DrapeResult.Frame) then
    begin
      ErrorMessage := rsDrapeResultWrongFormat;
      Exit;
    end;
    Data := Root.Find('objects');
    if not Assigned(Data) or (Data.JSONType <> jtArray) then
    begin
      ErrorMessage := rsDrapeResultWrongFormat;
      Exit;
    end;
    SetLength(DrapeResult.Objects, Data.Count);
    for Index := 0 to Data.Count - 1 do
    begin
      Entry := Default(TDrapeResultObject);
      if Data.Items[Index].JSONType = jtObject then
      begin
        Item := TJSONObject(Data.Items[Index]);
        VertexList := Item.Find('vertices');
      end
      else
        VertexList := nil;
      if not Assigned(VertexList) or (VertexList.JSONType <> jtArray) or not GetJSONString(Item, 'name', Entry.Name) then
      begin
        ErrorMessage := Format(rsDrapeResultBadObject, [Index + 1]);
        Exit;
      end;
      SetLength(Entry.Vertices, VertexList.Count);
      for Vertex := 0 to VertexList.Count - 1 do
        // A number so large the fit's maths would overflow is not one Blender drapes to
        if not ReadVertex(VertexList.Items[Vertex], Entry.Vertices[Vertex]) or not ValidDrapeVector(Entry.Vertices[Vertex]) then
        begin
          ErrorMessage := Format(rsDrapeResultBadVertex, [Vertex + 1, Index + 1, DRAPE_MAX_NUMBER]);
          Exit;
        end;
      DrapeResult.Objects[Index] := Entry;
    end;
    Result := True;
  finally
    FreeAndNil(Root);
    if not Result then
      DrapeResult := Default(TDrapeResult);
  end;
end;

function LoadDrapeResult(const FileName: string; out DrapeResult: TDrapeResult; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  DrapeResult := Default(TDrapeResult);
  Result := ReadTextFileWithin(FileName, DRAPE_RESULT_MAX_BYTES, rsLimitDrapeResult, Text, ErrorMessage) and
    ReadDrapeResult(Text, DrapeResult, ErrorMessage);
end;

function FitGrain(Piece: TPieceObject): TVec2;
var
  Line: TLine2;
begin
  Result := Vec2(0, -1);
  if Piece.GrainKind = gkNone then
    Exit;
  Line := Piece.Grainline;
  if Line.Length > 0 then
    Result := (Line.P2 - Line.P1).Normalized;
end;

function TriangleStretch(const Rest0, Rest1, Rest2: TVec2; const Draped0, Draped1, Draped2: TVec3;
  const Grain: TVec2): TTriangleStretch;
var
  RestEdge1, RestEdge2: TVec2;
  DrapedEdge1, DrapedEdge2, ColumnX, ColumnY: TVec3;
  Determinant, Mean, Spread, CrossTerm: double;
begin
  Result.Largest := 1;
  Result.Smallest := 1;
  Result.AlongGrain := 1;
  Result.AcrossGrain := 1;
  RestEdge1 := Rest1 - Rest0;
  RestEdge2 := Rest2 - Rest0;
  Determinant := RestEdge1.X * RestEdge2.Y - RestEdge2.X * RestEdge1.Y;
  if Abs(Determinant) / 2 < MIN_REST_AREA then
    Exit;
  DrapedEdge1 := Draped1 - Draped0;
  DrapedEdge2 := Draped2 - Draped0;
  // The columns of F: where the drafted x and y directions go when draped
  ColumnX := (DrapedEdge1 * RestEdge2.Y - DrapedEdge2 * RestEdge1.Y) * (1 / Determinant);
  ColumnY := (DrapedEdge2 * RestEdge1.X - DrapedEdge1 * RestEdge2.X) * (1 / Determinant);
  // FᵀF is [[a, b], [b, d]]; its eigenvalues are Mean ± Spread
  CrossTerm := Dot3(ColumnX, ColumnY);
  Mean := (Dot3(ColumnX, ColumnX) + Dot3(ColumnY, ColumnY)) / 2;
  Spread := Sqrt(Sqr((Dot3(ColumnX, ColumnX) - Dot3(ColumnY, ColumnY)) / 2) + Sqr(CrossTerm));
  Result.Largest := Sqrt(Mean + Spread);
  Result.Smallest := Sqrt(Max(Mean - Spread, 0));
  Result.AlongGrain := (ColumnX * Grain.X + ColumnY * Grain.Y).Length;
  Result.AcrossGrain := (ColumnX * -Grain.Y + ColumnY * Grain.X).Length;
end;

// The point of the triangle Corner0..Corner2 nearest Point (Ericson, Real-Time
// Collision Detection, 5.1.5)
function NearestOnTriangle(const Point, Corner0, Corner1, Corner2: TVec3): TVec3;
var
  Edge01, Edge02, ToPoint, FromCorner1, FromCorner2: TVec3;
  D1, D2, D3, D4, D5, D6, VA, VB, VC, Along, Denominator: double;
begin
  Edge01 := Corner1 - Corner0;
  Edge02 := Corner2 - Corner0;
  ToPoint := Point - Corner0;
  D1 := Dot3(Edge01, ToPoint);
  D2 := Dot3(Edge02, ToPoint);
  if (D1 <= 0) and (D2 <= 0) then
    Exit(Corner0);
  FromCorner1 := Point - Corner1;
  D3 := Dot3(Edge01, FromCorner1);
  D4 := Dot3(Edge02, FromCorner1);
  if (D3 >= 0) and (D4 <= D3) then
    Exit(Corner1);
  VC := D1 * D4 - D3 * D2;
  if (VC <= 0) and (D1 >= 0) and (D3 <= 0) then
    Exit(Corner0 + Edge01 * (D1 / (D1 - D3)));
  FromCorner2 := Point - Corner2;
  D5 := Dot3(Edge01, FromCorner2);
  D6 := Dot3(Edge02, FromCorner2);
  if (D6 >= 0) and (D5 <= D6) then
    Exit(Corner2);
  VB := D5 * D2 - D1 * D6;
  if (VB <= 0) and (D2 >= 0) and (D6 <= 0) then
    Exit(Corner0 + Edge02 * (D2 / (D2 - D6)));
  VA := D3 * D6 - D5 * D4;
  if (VA <= 0) and (D4 - D3 >= 0) and (D5 - D6 >= 0) then
  begin
    Along := (D4 - D3) / ((D4 - D3) + (D5 - D6));
    Exit(Corner1 + (Corner2 - Corner1) * Along);
  end;
  Denominator := 1 / (VA + VB + VC);
  Result := Corner0 + Edge01 * (VB * Denominator) + Edge02 * (VC * Denominator);
end;

constructor TBodySurface.Create(const Mesh: TBodyMesh);
var
  Highest, Lowest, Corner: TVec3;
  Triangle: TBodyTriangle;
  Index, Axis, CellX, CellY, CellZ, Cell: integer;
  FirstCell, LastCell: array[0..2] of integer;
  Size: double;

  function Coordinate(const Point: TVec3; Which: integer): double;
  begin
    case Which of
      0: Result := Point.X;
      1: Result := Point.Y;
      else
        Result := Point.Z;
    end;
  end;

begin
  inherited Create;
  FMesh := Mesh;
  Lowest := Mesh.Vertices[0];
  Highest := Mesh.Vertices[0];
  for Corner in Mesh.Vertices do
  begin
    Lowest := Vec3(Min(Lowest.X, Corner.X), Min(Lowest.Y, Corner.Y), Min(Lowest.Z, Corner.Z));
    Highest := Vec3(Max(Highest.X, Corner.X), Max(Highest.Y, Corner.Y), Max(Highest.Z, Corner.Z));
  end;
  FLowest := Lowest;
  Size := Max(Max(Highest.X - Lowest.X, Highest.Y - Lowest.Y), Highest.Z - Lowest.Z);
  FCellSize := Max(Size / BODY_GRID_CELLS, MIN_CELL_SIZE);
  for Axis := 0 to 2 do
    FCounts[Axis] := Floor((Coordinate(Highest, Axis) - Coordinate(Lowest, Axis)) / FCellSize) + 1;
  SetLength(FCells, FCounts[0] * FCounts[1] * FCounts[2]);
  SetLength(FNormals, Length(Mesh.Triangles));
  SetLength(FSeen, Length(Mesh.Triangles));
  FQuery := 0;
  for Index := 0 to High(Mesh.Triangles) do
  begin
    Triangle := Mesh.Triangles[Index];
    // Anticlockwise seen from outside, so the cross product points out
    FNormals[Index] := Cross3(Mesh.Vertices[Triangle.Second] - Mesh.Vertices[Triangle.First],
      Mesh.Vertices[Triangle.Third] - Mesh.Vertices[Triangle.First]).Normalized;
    for Axis := 0 to 2 do
    begin
      FirstCell[Axis] := CellOf(Min(Min(Coordinate(Mesh.Vertices[Triangle.First], Axis), Coordinate(Mesh.Vertices[Triangle.Second],
        Axis)), Coordinate(Mesh.Vertices[Triangle.Third], Axis)), Axis);
      LastCell[Axis] := CellOf(Max(Max(Coordinate(Mesh.Vertices[Triangle.First], Axis), Coordinate(Mesh.Vertices[Triangle.Second],
        Axis)), Coordinate(Mesh.Vertices[Triangle.Third], Axis)), Axis);
    end;
    for CellX := FirstCell[0] to LastCell[0] do
      for CellY := FirstCell[1] to LastCell[1] do
        for CellZ := FirstCell[2] to LastCell[2] do
        begin
          Cell := CellIndex(CellX, CellY, CellZ);
          Insert(Index, FCells[Cell], Length(FCells[Cell]));
        end;
  end;
end;

function TBodySurface.CellIndex(AX, AY, AZ: integer): integer;
begin
  Result := (AZ * FCounts[1] + AY) * FCounts[0] + AX;
end;

// The cell along Axis that holds Value, the nearest one for a value outside
function TBodySurface.CellOf(Value: double; Axis: integer): integer;
var
  Lowest: double;
begin
  case Axis of
    0: Lowest := FLowest.X;
    1: Lowest := FLowest.Y;
    else
      Lowest := FLowest.Z;
  end;
  Result := EnsureRange(Floor((Value - Lowest) / FCellSize), 0, FCounts[Axis] - 1);
end;

function TBodySurface.CellDistance(const Point: TVec3; AX, AY, AZ: integer): double;

  function Gap(Value, Lowest: double; Cell: integer): double;
  var
    Lower: double;
  begin
    Lower := Lowest + Cell * FCellSize;
    Result := Max(Max(Lower - Value, Value - (Lower + FCellSize)), 0);
  end;

begin
  Result := Sqrt(Sqr(Gap(Point.X, FLowest.X, AX)) + Sqr(Gap(Point.Y, FLowest.Y, AY)) + Sqr(Gap(Point.Z, FLowest.Z, AZ)));
end;

function TBodySurface.SignedDistance(const Point: TVec3): double;
var
  Centre: array[0..2] of integer;
  Ring, Farthest, Axis, CellX, CellY, CellZ, Cell, Index: integer;
  Best, BestAlignment, BestSign, Distance, Alignment, Facing: double;
  Found: boolean;
  Triangle: TBodyTriangle;
  Offset: TVec3;
begin
  Inc(FQuery);
  Centre[0] := CellOf(Point.X, 0);
  Centre[1] := CellOf(Point.Y, 1);
  Centre[2] := CellOf(Point.Z, 2);
  Farthest := 0;
  for Axis := 0 to 2 do
    Farthest := Max(Farthest, Max(Centre[Axis], FCounts[Axis] - 1 - Centre[Axis]));
  Found := False;
  Best := 0;
  BestAlignment := 0;
  BestSign := 1;
  // Rings of cells outwards, until no unseen cell can hold a nearer triangle:
  // every cell past ring R is at least R cells away
  for Ring := 0 to Farthest do
  begin
    for CellZ := Max(Centre[2] - Ring, 0) to Min(Centre[2] + Ring, FCounts[2] - 1) do
      for CellY := Max(Centre[1] - Ring, 0) to Min(Centre[1] + Ring, FCounts[1] - 1) do
        for CellX := Max(Centre[0] - Ring, 0) to Min(Centre[0] + Ring, FCounts[0] - 1) do
        begin
          if Max(Max(Abs(CellX - Centre[0]), Abs(CellY - Centre[1])), Abs(CellZ - Centre[2])) <> Ring then
            Continue;
          // Nothing in a cell farther off than the nearest found can be nearer
          if Found and (CellDistance(Point, CellX, CellY, CellZ) > Best + DISTANCE_TIE) then
            Continue;
          Cell := CellIndex(CellX, CellY, CellZ);
          for Index in FCells[Cell] do
          begin
            if FSeen[Index] = FQuery then
              Continue;
            FSeen[Index] := FQuery;
            Triangle := FMesh.Triangles[Index];
            Offset := Point - NearestOnTriangle(Point, FMesh.Vertices[Triangle.First], FMesh.Vertices[Triangle.Second],
              FMesh.Vertices[Triangle.Third]);
            Distance := Offset.Length;
            Facing := Dot3(Offset, FNormals[Index]);
            if Distance > 0 then
              Alignment := Abs(Facing) / Distance
            else
              Alignment := 1;
            // Nearest an edge or corner, several triangles are as near: the
            // one the point is most squarely in front of or behind says which
            // side it is on
            if not Found or (Distance < Best - DISTANCE_TIE) or ((Distance <= Best + DISTANCE_TIE) and
              (Alignment > BestAlignment)) then
            begin
              if not Found or (Distance < Best) then
                Best := Distance;
              BestAlignment := Alignment;
              if Facing < 0 then
                BestSign := -1
              else
                BestSign := 1;
              Found := True;
            end;
          end;
        end;
    if Found and (Best <= Ring * FCellSize) then
      Break;
  end;
  Result := BestSign * Best;
end;

function ComputeDrapeFit(const Pieces: TFitPieceArray; const DrapeResult: TDrapeResult; const ExpectedHash: string;
  Body: TBodySurface; out Fits: TCopyFitArray; out ErrorMessage: string): boolean;
var
  Item, Index: integer;
  Mesh: TFlatMesh;
  Draped: TVec3Array;
  Triangle: TMeshTriangle;
begin
  Fits := nil;
  ErrorMessage := '';
  if DrapeResult.Hash <> ExpectedHash then
  begin
    ErrorMessage := rsDrapeResultOtherExport;
    Exit(False);
  end;
  if Length(DrapeResult.Objects) <> Length(Pieces) then
  begin
    ErrorMessage := Format(rsDrapeResultObjectCount, [Length(DrapeResult.Objects), Length(Pieces)]);
    Exit(False);
  end;
  for Item := 0 to High(Pieces) do
    if Length(DrapeResult.Objects[Item].Vertices) <> Length(Pieces[Item].Mesh.Points) then
    begin
      ErrorMessage := Format(rsDrapeResultVertexCount, [Item + 1, Length(DrapeResult.Objects[Item].Vertices),
        Length(Pieces[Item].Mesh.Points)]);
      Exit(False);
    end;
  SetLength(Fits, Length(Pieces));
  for Item := 0 to High(Pieces) do
  begin
    Mesh := Pieces[Item].Mesh;
    Draped := DrapeResult.Objects[Item].Vertices;
    SetLength(Fits[Item].Stretch, Length(Mesh.Triangles));
    for Index := 0 to High(Mesh.Triangles) do
    begin
      Triangle := Mesh.Triangles[Index];
      Fits[Item].Stretch[Index] := TriangleStretch(Mesh.Points[Triangle.First], Mesh.Points[Triangle.Second],
        Mesh.Points[Triangle.Third], Draped[Triangle.First], Draped[Triangle.Second], Draped[Triangle.Third], Pieces[Item].Grain);
    end;
    if Assigned(Body) then
    begin
      SetLength(Fits[Item].Ease, Length(Draped));
      for Index := 0 to High(Draped) do
        Fits[Item].Ease[Index] := Body.SignedDistance(Draped[Index]);
    end;
  end;
  Result := True;
end;

function TriangleArea(const Mesh: TFlatMesh; const Triangle: TMeshTriangle): double;
var
  First, Second: TVec2;
begin
  First := Mesh.Points[Triangle.Second] - Mesh.Points[Triangle.First];
  Second := Mesh.Points[Triangle.Third] - Mesh.Points[Triangle.First];
  Result := Abs(First.X * Second.Y - Second.X * First.Y) / 2;
end;

function StretchPercentile(const Mesh: TFlatMesh; const Stretch: TTriangleStretchArray; Share: double): double;
var
  Index, Step: integer;
  Total, Below, Lowest, Highest, Middle: double;
  Areas: array of double;
begin
  if Length(Stretch) = 0 then
    Exit(1);
  Areas := nil;
  SetLength(Areas, Length(Stretch));
  Total := 0;
  Lowest := Stretch[0].Largest;
  Highest := Stretch[0].Largest;
  for Index := 0 to High(Stretch) do
  begin
    Areas[Index] := TriangleArea(Mesh, Mesh.Triangles[Index]);
    Total := Total + Areas[Index];
    Lowest := Min(Lowest, Stretch[Index].Largest);
    Highest := Max(Highest, Stretch[Index].Largest);
  end;
  // The area at or below a stretch only grows with it, so halving the range
  // closes in on the least stretch that has Share of the area at or below it
  for Step := 1 to PERCENTILE_STEPS do
  begin
    Middle := (Lowest + Highest) / 2;
    Below := 0;
    for Index := 0 to High(Stretch) do
      if Stretch[Index].Largest <= Middle then
        Below := Below + Areas[Index];
    if Below >= Share * Total then
      Highest := Middle
    else
      Lowest := Middle;
  end;
  Result := Highest;
end;

// The edge's or seam's name for the edge at PathIndex of the piece's path
function PlaceOf(Pattern: TPattern; Piece: TPieceObject; PathIndex: integer; Distance: double): TFitPlace;
var
  Index: integer;
  Seam: TSeamObject;
  Entry: TSeamEntry;
  EdgeKey: string;
  Node: TObject;
begin
  Result.Distance := Distance;
  EdgeKey := Piece.Path[PathIndex].EdgeKey;
  for Index := 0 to Pattern.ObjectCount - 1 do
    if Pattern.Objects[Index] is TSeamObject then
    begin
      Seam := TSeamObject(Pattern.Objects[Index]);
      for Entry in Concat(Seam.SideA, Seam.SideB) do
        if (Entry.PieceKey = Piece.Key) and (Entry.EdgeKey = EdgeKey) then
        begin
          Result.Kind := fpSeam;
          Result.Name := Seam.DisplayName;
          Exit;
        end;
    end;
  Result.Kind := fpEdge;
  Node := Pattern.FindNode(EdgeKey);
  if Node is TDraftObject then
    Result.Name := TDraftObject(Node).DisplayName
  else
    Result.Name := EdgeKey;
end;

function NearestSeamOrEdge(Pattern: TPattern; Piece: TPieceObject; const Point: TVec2): TFitPlace;
var
  Outline: TVec2Array;
  Starts: TPieceEdgeStarts;
  Points: array of TVec2;
  PathIndex, Segment, Last: integer;
  Distance, Best: double;
  Edge: TLine2;
  Measured: TVec2;
begin
  Result := Default(TFitPlace);
  Outline := Piece.Outline;
  Starts := Piece.EdgeStarts;
  if (Length(Outline) < 2) or (Length(Starts) <> Length(Piece.Path)) then
    Exit;
  Points := [Point];
  if Piece.OnFold then
    Insert(MirrorPoint(Point, Piece.FoldLine.P1, Piece.FoldLine.P2), Points, 1);
  Best := Infinity;
  for PathIndex := 0 to High(Starts) do
  begin
    if PathIndex < High(Starts) then
      Last := Starts[PathIndex + 1]
    else
      Last := Length(Outline);
    for Segment := Starts[PathIndex] to Last - 1 do
    begin
      Edge := Line2(Outline[Segment], Outline[(Segment + 1) mod Length(Outline)]);
      for Measured in Points do
      begin
        Distance := (Measured - Edge.ClosestPoint(Measured, False)).Length;
        if Distance < Best then
        begin
          Best := Distance;
          Result := PlaceOf(Pattern, Piece, PathIndex, Distance);
        end;
      end;
    end;
  end;
end;

function SummarizeCopyFit(Pattern: TPattern; Piece: TPieceObject; const FitPiece: TFitPiece; const Fit: TCopyFit): TCopyFitSummary;
var
  Index, Most, Least: integer;
  Triangle: TMeshTriangle;
  Middle: TVec2;
begin
  Result := Default(TCopyFitSummary);
  Result.Stretch95 := StretchPercentile(FitPiece.Mesh, Fit.Stretch, FIT_STRETCH_SHARE);
  Result.MostStretch := 1;
  Most := -1;
  for Index := 0 to High(Fit.Stretch) do
    if (Most < 0) or (Fit.Stretch[Index].Largest > Result.MostStretch) then
    begin
      Most := Index;
      Result.MostStretch := Fit.Stretch[Index].Largest;
    end;
  if Most >= 0 then
  begin
    Triangle := FitPiece.Mesh.Triangles[Most];
    Middle := (FitPiece.Mesh.Points[Triangle.First] + FitPiece.Mesh.Points[Triangle.Second] +
      FitPiece.Mesh.Points[Triangle.Third]) * (1 / 3);
    Result.MostStretchNear := NearestSeamOrEdge(Pattern, Piece, Middle);
  end;
  Result.HasEase := Length(Fit.Ease) > 0;
  if not Result.HasEase then
    Exit;
  Least := 0;
  for Index := 1 to High(Fit.Ease) do
    if Fit.Ease[Index] < Fit.Ease[Least] then
      Least := Index;
  Result.LeastEase := Fit.Ease[Least];
  Result.LeastEaseNear := NearestSeamOrEdge(Pattern, Piece, FitPiece.Mesh.Points[Least]);
end;

function FitColour(Red, Green, Blue: double): TFitColour;
begin
  Result.Red := Red;
  Result.Green := Green;
  Result.Blue := Blue;
end;

function StretchColour(const Stretch: TTriangleStretch): TFitColour;
var
  Strain, Compression: double;
begin
  Strain := Min(Max(Stretch.Largest - 1, 0) / FIT_STRETCH_RED, 1);
  Compression := Min(Max(1 - Stretch.Smallest, 0) / FIT_COMPRESSION_BLUE, 1);
  if Compression > Strain then
    Result := FitColour(1 - Compression, 1 - Compression, 1)
  else
    Result := FitColour(1, 1 - Strain, 1 - Strain);
end;

function EaseColour(Ease: double): TFitColour;
begin
  if Ease <= 0 then
    Result := FitColour(1, 0, 0)
  else if Ease < FIT_EASE_YELLOW then
    Result := FitColour(1, Ease / FIT_EASE_YELLOW, 0)
  else
    Result := FitColour(1 - Min((Ease - FIT_EASE_YELLOW) / (FIT_EASE_GREEN - FIT_EASE_YELLOW), 1), 1, 0);
end;

// Which side of the line a point is: positive on the left, going from P1 to P2
function SideOf(const Line: TLine2; const Point: TVec2): double;
begin
  Result := Cross(Line.P2 - Line.P1, Point - Line.P1);
end;

// The part of the triangle on the side of Line that Keep (+1 or -1) gives,
// as triangles fanned from its first corner; the ease along a cut edge is
// in proportion
procedure AddClipped(const Triangle: TFitMapTriangle; const Line: TLine2; Keep: double; var Triangles: TFitMapTriangleArray);
var
  Points: array of TVec2;
  Eases: array of double;
  Sides: array[0..2] of double;
  Corner, Next, Fan: integer;
  Share: double;
  Part: TFitMapTriangle;
begin
  Points := nil;
  Eases := nil;
  for Corner := 0 to 2 do
    Sides[Corner] := SideOf(Line, Triangle.Corners[Corner]) * Keep;
  for Corner := 0 to 2 do
  begin
    Next := (Corner + 1) mod 3;
    if Sides[Corner] >= 0 then
    begin
      Insert(Triangle.Corners[Corner], Points, Length(Points));
      Insert(Triangle.Ease[Corner], Eases, Length(Eases));
    end;
    if (Sides[Corner] >= 0) <> (Sides[Next] >= 0) then
    begin
      Share := Sides[Corner] / (Sides[Corner] - Sides[Next]);
      Insert(Triangle.Corners[Corner] + (Triangle.Corners[Next] - Triangle.Corners[Corner]) * Share, Points, Length(Points));
      Insert(Triangle.Ease[Corner] + (Triangle.Ease[Next] - Triangle.Ease[Corner]) * Share, Eases, Length(Eases));
    end;
  end;
  Part := Triangle;
  for Fan := 1 to Length(Points) - 2 do
  begin
    Part.Corners[0] := Points[0];
    Part.Corners[1] := Points[Fan];
    Part.Corners[2] := Points[Fan + 1];
    Part.Ease[0] := Eases[0];
    Part.Ease[1] := Eases[Fan];
    Part.Ease[2] := Eases[Fan + 1];
    Insert(Part, Triangles, Length(Triangles));
  end;
end;

// The mean of the points; for a piece's half on a fold, a point on its side
function MeanPoint(const Points: array of TVec2): TVec2;
var
  Point: TVec2;
begin
  Result := Vec2(0, 0);
  for Point in Points do
    Result := Result + Point;
  if Length(Points) > 0 then
    Result := Result * (1 / Length(Points));
end;

function CopyFitMap(Piece: TPieceObject; Copy: integer; const Name: string; const Mesh: TFlatMesh; const Fit: TCopyFit): TFitMapPiece;
var
  Index, Corner: integer;
  Corners: array[0..2] of integer;
  Fold: TLine2;
  Keep: double;
  OnFold: boolean;
  Triangle: TFitMapTriangle;
begin
  Result := Default(TFitMapPiece);
  Result.PieceKey := Piece.Key;
  Result.Copy := Copy;
  Result.Name := Name;
  // The half drafted is on the side of the fold its outline's middle is
  OnFold := PlacedFoldStart(Piece) >= 0;
  Keep := 1;
  if OnFold then
  begin
    Fold := Piece.FoldLine;
    Keep := Sign(SideOf(Fold, MeanPoint(Piece.Outline)));
  end;
  for Index := 0 to High(Mesh.Triangles) do
  begin
    Corners[0] := Mesh.Triangles[Index].First;
    Corners[1] := Mesh.Triangles[Index].Second;
    Corners[2] := Mesh.Triangles[Index].Third;
    Triangle := Default(TFitMapTriangle);
    for Corner := 0 to 2 do
    begin
      Triangle.Corners[Corner] := Mesh.Points[Corners[Corner]];
      if Length(Fit.Ease) = Length(Mesh.Points) then
        Triangle.Ease[Corner] := Fit.Ease[Corners[Corner]];
    end;
    Triangle.Stretch := Fit.Stretch[Index];
    if OnFold then
      AddClipped(Triangle, Fold, Keep, Result.Triangles)
    else
      Insert(Triangle, Result.Triangles, Length(Result.Triangles));
  end;
end;

end.
