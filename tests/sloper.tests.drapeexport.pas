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

// The drape exported for Blender: the scene file, and the pieces' and body's
// OBJ meshes it names.
unit Sloper.Tests.DrapeExport;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, fpjson, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Draft,
  Sloper.Core.Pattern, Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.PatternSources, Sloper.Core.DrapePlacement, Sloper.Core.DrapeFile,
  Sloper.Core.BodyForm, Sloper.Core.Materials, Sloper.Output.DrapeExport, Sloper.Output.BlenderRun;

type
  // The objects of an OBJ file: their names, vertices and triangles, which
  // count vertices from 0 within the object, as Blender's do
  TObjObject = record
    Name: string;
    Vertices: TVec3Array;
    Triangles: array of array[0..2] of integer;
  end;

  TObjObjectArray = array of TObjObject;

  TTestDrapeExport = class(TPatternTestCase)
  private
    FDrape: TDrape;
    FSource: TPatternSource;
    procedure FrontAndBack(out Front, Back: TPieceObject);
    function Scene(const Exported: TDrapeExport): TJSONObject;
    // A triangle's normal in its object's frame
    function Normal(const Item: TObjObject; Triangle: integer): TVec3;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestFileNames;
    procedure TestSceneListsObjectsAndSeams;
    procedure TestSceneHash;
    procedure TestSceneSewingFrames;
    procedure TestRestartExportReadBack;
    procedure TestCanStartFromLastResult;
    procedure TestPairsMeetWhenPlaced;
    procedure TestMeshesFaceTheRightSide;
    procedure TestMirroredCopyMirrored;
    // Each object's grain, in its own frame as its vertices are, mirrored
    // with a mirrored copy
    procedure TestSceneGrain;
    procedure TestSceneFrozen;
    procedure TestBody;
    procedure TestNoBody;
    procedure TestUnplacedLeftOut;
    procedure TestObjectNamesOnOneLine;
    procedure TestScriptFound;
    procedure TestBlenderParameters;
    procedure TestOpenParameters;
    procedure TestFindBlenderNotInCurrentFolder;
    procedure TestBlenderProgress;
    procedure TestRunReadsLinesAndCode;
    procedure TestRunStops;
    // The skirt block's fit map from its own drape: its back, cut twice, from
    // the copy stretched more, and its front, on a fold, over the half drafted
    procedure TestPatternFitMap;
    procedure TestPatternFitMapNoDrape;
    // The fit view: the report's copies as draped, flat and fitted, and the
    // body, unless left out
    procedure TestFitView;
    // Issue #202: a piece in a zone with wrap curved round the body, every
    // edge and the seam as long as drafted, its right side out
    procedure TestWrappedKeepsLengths;
    procedure TestWrappedFoldPieceCentred;
    procedure TestUnwrappedZoneStaysFlat;
    // Where Blender is installed: the cloth takes a wrapped copy's flat shape
    // key as its rest shape, which Blender bug #115321 can stop. A strip given
    // a smaller rest shape than it starts with shrinks.
    procedure TestRestShapeInBlender;
    // Where Blender is installed: a frozen copy keeps its starting shape,
    // pinned in its pattern's cloth, and a pattern frozen whole has no cloth
    procedure TestFrozenInBlender;
    // Where Blender is installed: a strengthened copy's stiffness is its
    // fabric's times its factor, the most in the cloth, the others the least
    procedure TestStrengthenInBlender;
  end;

  // Keeps the lines a run passes on
  TLineCatcher = class
  public
    Lines: TStringArray;
    procedure Line(const Text: string);
  end;

// Reads the OBJ text the export writes
function ParseObj(const Text: string): TObjObjectArray;
// The text of a drape result for the drape's export at Spacing, with Hash: each
// copy flat as drafted, upright and in front of the body, so nothing is
// stretched and the ease is positive
function StandInDrapeResult(Drape: TDrape; Spacing: double; const Hash: string): string;
// The hash in an exported scene file
function SceneFileHash(const SceneFile: string): string;

implementation

uses
  {$IFDEF UNIX}
  BaseUnix,
  {$ENDIF}
  Classes, Math, Process, jsonparser, Sloper.Core.JSON, Sloper.Core.Mesher, Sloper.Core.AppPaths, Sloper.Core.Settings, Sloper.Core.DrapeFit,
  Sloper.Core.Numeric, Sloper.Core.DrapeRestart, Sloper.Core.FitView;

const
  SPACING = 10;
  // mm: OBJ coordinates are written to a thousandth
  OBJ_TOLERANCE = 1e-3;

const
  // How far in front of the body the stand-in result hangs, mm, and how high
  STAND_IN_FRONT = 500;
  STAND_IN_TOP = 1500;

function StandInDrapeResult(Drape: TDrape; Spacing: double; const Hash: string): string;
var
  Exported: TDrapeExport;
  Root, Entry: TJSONObject;
  Objects, Vertices: TJSONArray;
  Item: integer;
  Point: TVec2;
begin
  Objects := TJSONArray.Create;
  Root := TJSONObject.Create(['format', BLENDER_RESULT_FORMAT, 'version', BLENDER_RESULT_VERSION, 'units', 'mm', 'hash', Hash,
    'frame', DEFAULT_DRAPE_FRAMES, 'objects', Objects]);
  try
    Exported := BuildDrapeExport(Drape, Spacing);
    for Item in Exported.ObjectItems do
    begin
      Vertices := TJSONArray.Create;
      Entry := TJSONObject.Create(['name', DrapeObjectName(Drape, Item), 'vertices', Vertices]);
      Objects.Add(Entry);
      for Point in Exported.Meshing.Meshes[Item].Points do
        Vertices.Add(TJSONArray.Create([JSONFloat(Point.X), -STAND_IN_FRONT, JSONFloat(STAND_IN_TOP - Point.Y)]));
    end;
    Result := JSONToText(Root);
  finally
    FreeAndNil(Root);
  end;
end;

function SceneFileHash(const SceneFile: string): string;
var
  Text, Err: string;
  Scene: TJSONData;
begin
  if not ReadTextFile(SceneFile, Text, Err) then
    raise Exception.Create(Err);
  Scene := GetJSON(Text);
  try
    Result := Scene.FindPath('hash').AsString;
  finally
    FreeAndNil(Scene);
  end;
end;

function ParseObj(const Text: string): TObjObjectArray;
var
  Line, Corner: string;
  Parts: TStringArray;
  Base, Index: integer;
  Settings: TFormatSettings;
  Triangle: array[0..2] of integer;
  Current: integer;
begin
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Result := nil;
  Current := -1;
  // OBJ indexes count from 1 across the file
  Base := 1;
  for Line in Text.Split([#10]) do
  begin
    Parts := Line.Split([' ']);
    if Length(Parts) = 0 then
      Continue;
    if Parts[0] = 'o' then
    begin
      if Current >= 0 then
        Inc(Base, Length(Result[Current].Vertices));
      SetLength(Result, Length(Result) + 1);
      Current := High(Result);
      Result[Current].Name := Copy(Line, 3, MaxInt);
    end
    else if Parts[0] = 'v' then
      Insert(Vec3(StrToFloat(Parts[1], Settings), StrToFloat(Parts[2], Settings), StrToFloat(Parts[3], Settings)), Result[Current].Vertices,
        Length(Result[Current].Vertices))
    else if Parts[0] = 'f' then
    begin
      for Index := 0 to 2 do
      begin
        Corner := Parts[Index + 1];
        if Pos('/', Corner) > 0 then
          Corner := Copy(Corner, 1, Pos('/', Corner) - 1);
        Triangle[Index] := StrToInt(Corner) - Base;
      end;
      SetLength(Result[Current].Triangles, Length(Result[Current].Triangles) + 1);
      Result[Current].Triangles[High(Result[Current].Triangles)] := Triangle;
    end;
  end;
end;

procedure TTestDrapeExport.SetUp;
begin
  FDrape := TDrape.Create;
  FDrape.Name := 'Dress';
  FSource := FDrape.AddSource('dress.sloper', '', '');
  inherited SetUp;
  FSource.Pattern := FPattern;
end;

procedure TTestDrapeExport.TearDown;
begin
  // The source owns the pattern
  FPattern := nil;
  inherited TearDown;
  FreeAndNil(FDrape);
end;

procedure TTestDrapeExport.FrontAndBack(out Front, Back: TPieceObject);
var
  SideA, SideB: TSeamSide;
begin
  Front := AddShape('Front', [0, 120, 120, 0], [0, 0, 200, 200]);
  Back := AddShape('Back', [200, 300, 300, 200], [0, 0, 200, 200]);
  SideA := nil;
  SetLength(SideA, 1);
  SideA[0].PieceKey := Front.Key;
  SideA[0].EdgeKey := EdgeBetween(Front, Vec2(120, 0), Vec2(120, 200));
  SideB := nil;
  SetLength(SideB, 1);
  SideB[0].PieceKey := Back.Key;
  SideB[0].EdgeKey := EdgeBetween(Back, Vec2(200, 0), Vec2(200, 200));
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Side', SideA, SideB));
  FPattern.Evaluate;
  FDrape.Place(DrapePieceCopy(FSource.Id, Front.Key, 1), UprightPlacement(Vec3(-150, -200, 1000)));
  // Round to the side, as a back sewn to the front's side would go
  FDrape.Place(DrapePieceCopy(FSource.Id, Back.Key, 1), RoundBodyPlacement(UprightPlacement(Vec3(0, -200, 1000)), 90));
end;

function TTestDrapeExport.Scene(const Exported: TDrapeExport): TJSONObject;
var
  Err: string;
begin
  AssertTrue(Err, ParseJSONObject(DrapeSceneText(FDrape, Exported, 'dress.pieces.obj', 'dress.body.obj', SPACING), Result, Err));
end;

function TTestDrapeExport.Normal(const Item: TObjObject; Triangle: integer): TVec3;
var
  A, B, C: TVec3;
begin
  A := Item.Vertices[Item.Triangles[Triangle][0]];
  B := Item.Vertices[Item.Triangles[Triangle][1]];
  C := Item.Vertices[Item.Triangles[Triangle][2]];
  Result := Cross3(B - A, C - A);
end;

procedure TTestDrapeExport.TestFileNames;
var
  Files: TDrapeExportFiles;
begin
  AssertEquals(ConcatPaths(['out', 'skirt.blender.json']), DrapeExportTarget(ConcatPaths(['out', 'skirt.sdrape'])));
  Files := DrapeExportFiles(ConcatPaths(['out', 'skirt.blender.json']));
  AssertEquals(ConcatPaths(['out', 'skirt.pieces.obj']), Files.Pieces);
  AssertEquals(ConcatPaths(['out', 'skirt.body.obj']), Files.Body);
  AssertEquals(ConcatPaths(['out', 'skirt.result.json']), Files.Draped);
  // Any other name loses its extension
  Files := DrapeExportFiles('scene.json');
  AssertEquals('scene.pieces.obj', Files.Pieces);
end;

// The hash covers the scene and both meshes, so a result is never laid on
// meshes that have changed, even with as many vertices
procedure TTestDrapeExport.TestSceneHash;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Root: TJSONObject;
  Hash, Pieces, Body: string;
  Index: integer;
begin
  FrontAndBack(Front, Back);
  Exported := BuildDrapeExport(FDrape, SPACING);
  Root := Scene(Exported);
  try
    Hash := Root.Get('hash', '');
    AssertEquals('SHA-1 in hex', 40, Length(Hash));
    for Index := 1 to Length(Hash) do
      AssertTrue('lowercase hex, no 0x', Hash[Index] in ['0'..'9', 'a'..'f']);
    AssertEquals('placed, its hash as placed', Hash, Root.Get('draftHash', ''));
    Root.Delete('hash');
    Root.Delete('draftHash');
    Pieces := DrapePiecesOBJ(FDrape, Exported);
    if Exported.HasBody then
      Body := BodyOBJ(Exported.Body)
    else
      Body := '';
    AssertEquals('the scene without it and the meshes', DrapeExportHash(JSONToText(Root), Pieces, Body), Hash);
    AssertTrue('a mesh moved', DrapeExportHash(JSONToText(Root), Pieces + ' ', Body) <> Hash);
    AssertTrue('the body changed', DrapeExportHash(JSONToText(Root), Pieces, Body + ' ') <> Hash);
    AssertTrue('the texts run together otherwise', DrapeExportHash('a', 'b', '') <> DrapeExportHash('', 'ab', ''));
  finally
    FreeAndNil(Root);
  end;
  Root := Scene(BuildDrapeExport(FDrape, SPACING));
  try
    AssertEquals('the same drape, the same hash', Hash, Root.Get('hash', ''));
  finally
    FreeAndNil(Root);
  end;
  FDrape.Place(DrapePieceCopy(FSource.Id, Front.Key, 1), UprightPlacement(Vec3(-160, -200, 1000)));
  Root := Scene(BuildDrapeExport(FDrape, SPACING));
  try
    AssertTrue('placed elsewhere', Hash <> Root.Get('hash', ''));
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestSceneSewingFrames;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Root: TJSONObject;
  Placement: string;
begin
  FrontAndBack(Front, Back);
  Exported := BuildDrapeExport(FDrape, SPACING);
  Root := Scene(Exported);
  try
    AssertEquals('as the script takes them', DEFAULT_SEWING_FRAMES, Root.Get('sewingFrames', 0));
    Placement := Root.Get('draftHash', '');
  finally
    FreeAndNil(Root);
  end;
  Exported.SewingFrames := RESTART_SEWING_FRAMES;
  Root := Scene(Exported);
  try
    AssertEquals(RESTART_SEWING_FRAMES, Root.Get('sewingFrames', 0));
    AssertTrue('another export', Root.Get('hash', '') <> Placement);
    AssertEquals('the same as placed', Placement, Root.Get('draftHash', ''));
  finally
    FreeAndNil(Root);
  end;
end;

// What the restart reads of an export is what was written: each copy's flat
// piece, in mm, and the copies each seam sews
procedure TTestDrapeExport.TestRestartExportReadBack;
const
  // mm: UVs are written to a thousandth of a mm
  UV_TOLERANCE = 2e-3;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Read: TRestartExport;
  Hash, Err, SceneText, Pieces: string;
  Root: TJSONObject;
  Index, Item: integer;
  Drafted: TFlatMesh;
  Triangle: TMeshTriangle;
begin
  FrontAndBack(Front, Back);
  Exported := BuildDrapeExport(FDrape, SPACING);
  SceneText := DrapeSceneText(FDrape, Exported, 'dress.pieces.obj', 'dress.body.obj', SPACING);
  AssertTrue(Err, RestartExportFromTexts(SceneText, DrapePiecesOBJ(FDrape, Exported), Read, Hash, Err));
  Root := Scene(Exported);
  try
    AssertEquals('the scene''s hash', Root.Get('hash', ''), Hash);
  finally
    FreeAndNil(Root);
  end;
  AssertEquals('every copy', Length(Exported.ObjectItems), Length(Read.Objects));
  for Index := 0 to High(Read.Objects) do
  begin
    Item := Exported.ObjectItems[Index];
    AssertEquals(DrapeObjectName(FDrape, Item), Read.Objects[Index].Name);
    AssertEquals('source', FSource.Id, Read.Objects[Index].Source);
    AssertEquals('piece', FDrape.Items[Item].Piece.PieceKey, Read.Objects[Index].PieceKey);
    AssertEquals('copy', FDrape.Items[Item].Piece.Copy, Read.Objects[Index].Copy);
    Drafted := Exported.Meshing.Meshes[Item];
    AssertEquals('every point', Length(Drafted.Points), Length(Read.Objects[Index].Mesh.Points));
    AssertEquals('every triangle', Length(Drafted.Triangles), Length(Read.Objects[Index].Mesh.Triangles));
    // The same piece in its own frame: its edges as long as drafted
    for Triangle in Read.Objects[Index].Mesh.Triangles do
      AssertNear('edge in mm', Distance(Drafted.Points[Triangle.First], Drafted.Points[Triangle.Second]),
        Distance(Read.Objects[Index].Mesh.Points[Triangle.First], Read.Objects[Index].Mesh.Points[Triangle.Second]), UV_TOLERANCE);
  end;
  AssertTrue('the side seam', Length(Read.Seams) > 0);
  for Index := 0 to High(Read.Seams) do
    AssertTrue('sews two copies', Read.Seams[Index].First <> Read.Seams[Index].Second);
  AssertFalse('pieces of another scene', RestartExportFromTexts(SceneText, '', Read, Hash, Err));
  AssertEquals(rsRestartBadExport, Err);
  // A texture coordinate so large the grid it is mapped with would overflow
  Pieces := DrapePiecesOBJ(FDrape, Exported);
  Index := Pos(#10'vt ', Pieces);
  Pieces := Copy(Pieces, 1, Index) + 'vt 1e200 0' + Copy(Pieces, Pos(#10, Copy(Pieces, Index + 1, MaxInt)) + Index, MaxInt);
  AssertFalse('a huge UV', RestartExportFromTexts(SceneText, Pieces, Read, Hash, Err));
  AssertEquals(rsRestartBadExport, Err);
end;

procedure TTestDrapeExport.TestSceneListsObjectsAndSeams;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Root: TJSONObject;
  Objects, Seams: TJSONArray;
  Item: TJSONObject;
begin
  FrontAndBack(Front, Back);
  Exported := BuildDrapeExport(FDrape, SPACING);
  AssertEquals('problems', 0, Length(Exported.Problems));
  Root := Scene(Exported);
  try
    AssertEquals(BLENDER_FORMAT, Root.Get('format', ''));
    AssertEquals('Dress', Root.Get('name', ''));
    AssertEquals('dress.pieces.obj', Root.Get('pieces', ''));
    AssertEquals('dress.body.obj', Root.Get('body', ''));
    Objects := Root.Arrays['objects'];
    AssertEquals(2, Objects.Count);
    Item := Objects.Objects[0];
    AssertEquals('dress Front 1', Item.Get('name', ''));
    AssertEquals(StrToInt(Front.Key), Item.Get('piece', 0));
    AssertEquals(1, Item.Get('copy', 0));
    AssertFalse(Item.Get('mirrored', True));
    AssertEquals(Length(Exported.Meshing.Meshes[0].Points), Item.Get('vertices', 0));
    AssertNear('position', -150, Item.Arrays['position'].Floats[0]);
    Seams := Root.Arrays['seams'];
    AssertEquals(1, Seams.Count);
    AssertEquals('Side', Seams.Objects[0].Get('name', ''));
    AssertEquals('a pair every 10 mm, both ends', 21, Seams.Objects[0].Arrays['pairs'].Count);
  finally
    FreeAndNil(Root);
  end;
end;

// Each pair's two vertices, placed as the scene says, are where the drape
// places them: on the two pieces' seam edges, level with each other
procedure TTestDrapeExport.TestPairsMeetWhenPlaced;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Root: TJSONObject;
  Objects: TObjObjectArray;
  Pairs: TJSONArray;
  Index: integer;
  Pair: TJSONObject;
  First, Second: TVec3;

  function Placed(ObjectIndex, Vertex: integer): TVec3;
  var
    Placement: TDrapePlacement;
    Item: TJSONObject;
  begin
    Item := Root.Arrays['objects'].Objects[ObjectIndex];
    Placement.Position := Vec3(Item.Arrays['position'].Floats[0], Item.Arrays['position'].Floats[1], Item.Arrays['position'].Floats[2]);
    Placement.Rotation := Vec3(Item.Arrays['rotation'].Floats[0], Item.Arrays['rotation'].Floats[1], Item.Arrays['rotation'].Floats[2]);
    Result := PlacementMatrix(Placement).Apply(Objects[ObjectIndex].Vertices[Vertex]) + Placement.Position;
  end;

begin
  FrontAndBack(Front, Back);
  Exported := BuildDrapeExport(FDrape, SPACING);
  Objects := ParseObj(DrapePiecesOBJ(FDrape, Exported));
  AssertEquals(2, Length(Objects));
  AssertEquals('dress Back 1', Objects[1].Name);
  Root := Scene(Exported);
  try
    Pairs := Root.Arrays['seams'].Objects[0].Arrays['pairs'];
    for Index := 0 to Pairs.Count - 1 do
    begin
      Pair := Pairs.Objects[Index];
      First := Placed(Pair.Get('first', -1), Pair.Get('firstVertex', -1));
      Second := Placed(Pair.Get('second', -1), Pair.Get('secondVertex', -1));
      AssertTrue('placed as the drape places it', PointsNear3(First, PlacePoint(
        Exported.Meshing.Meshes[Pair.Get('first', -1)].Points[Pair.Get('firstVertex', -1)], PieceAnchor(Front), False,
        FDrape.Items[0].Placement), OBJ_TOLERANCE * 2));
      AssertNear('level', First.Z, Second.Z, OBJ_TOLERANCE * 2);
    end;
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestMeshesFaceTheRightSide;
var
  Front, Back: TPieceObject;
  Objects: TObjObjectArray;
  Item: TObjObject;
  Triangle: integer;
begin
  FrontAndBack(Front, Back);
  Objects := ParseObj(DrapePiecesOBJ(FDrape, BuildDrapeExport(FDrape, SPACING)));
  for Item in Objects do
  begin
    AssertTrue('triangles', Length(Item.Triangles) > 0);
    for Triangle := 0 to High(Item.Triangles) do
    begin
      AssertNear('flat in its frame', 0, Item.Vertices[Item.Triangles[Triangle][0]].Y, OBJ_TOLERANCE);
      AssertTrue('right side towards -y', Normal(Item, Triangle).Y < 0);
    end;
  end;
end;

procedure TTestDrapeExport.TestMirroredCopyMirrored;
var
  Piece: TPieceObject;
  Objects: TObjObjectArray;
  Root: TJSONObject;
  Index, Triangle: integer;
begin
  Piece := AddShape('Sleeve', [0, 100, 140, 0], [0, 0, 160, 200]);
  Piece.CutCount := 2;
  Piece.Mirrored := True;
  FPattern.Evaluate;
  FDrape.Place(DrapePieceCopy(FSource.Id, Piece.Key, 1), UprightPlacement(Vec3(-200, -200, 1000)));
  FDrape.Place(DrapePieceCopy(FSource.Id, Piece.Key, 2), MirroredPlacement(FDrape.Items[0].Placement));
  Objects := ParseObj(DrapePiecesOBJ(FDrape, BuildDrapeExport(FDrape, SPACING)));
  AssertEquals(2, Length(Objects));
  AssertEquals(Length(Objects[0].Vertices), Length(Objects[1].Vertices));
  for Index := 0 to High(Objects[0].Vertices) do
  begin
    AssertNear('mirrored', -Objects[0].Vertices[Index].X, Objects[1].Vertices[Index].X, OBJ_TOLERANCE);
    AssertNear('same height', Objects[0].Vertices[Index].Z, Objects[1].Vertices[Index].Z, OBJ_TOLERANCE);
  end;
  for Triangle := 0 to High(Objects[1].Triangles) do
    AssertTrue('turned round to face the right side', Normal(Objects[1], Triangle).Y < 0);
  Root := Scene(BuildDrapeExport(FDrape, SPACING));
  try
    AssertTrue('second mirrored', Root.Arrays['objects'].Objects[1].Get('mirrored', False));
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestSceneGrain;
var
  Piece: TPieceObject;
  Root: TJSONObject;
  Grain: TVec2;

  function SceneGrain(Index: integer): TVec3;
  var
    Item: TJSONArray;
  begin
    Item := Root.Arrays['objects'].Objects[Index].Arrays['grain'];
    AssertEquals('x, y and z', 3, Item.Count);
    Result := Vec3(Item.Floats[0], Item.Floats[1], Item.Floats[2]);
  end;

begin
  Piece := AddShape('Sleeve', [0, 100, 140, 0], [0, 0, 160, 200]);
  Piece.CutCount := 2;
  Piece.Mirrored := True;
  AssertTrue(FPattern.LastError, FPattern.SetGrainAngle(Piece, '60'));
  FPattern.Evaluate;
  Grain := FitGrain(Piece);
  FDrape.Place(DrapePieceCopy(FSource.Id, Piece.Key, 1), UprightPlacement(Vec3(-200, -200, 1000)));
  FDrape.Place(DrapePieceCopy(FSource.Id, Piece.Key, 2), MirroredPlacement(FDrape.Items[0].Placement));
  Root := Scene(BuildDrapeExport(FDrape, SPACING));
  try
    // The page's y runs down and the frame's z up, as the vertices'
    AssertTrue('as drafted', PointsNear3(Vec3(Grain.X, 0, -Grain.Y), SceneGrain(0), OBJ_TOLERANCE));
    AssertTrue('mirrored', PointsNear3(Vec3(-Grain.X, 0, -Grain.Y), SceneGrain(1), OBJ_TOLERANCE));
    AssertTrue('slanted, so mirroring shows', Abs(Grain.X) > OBJ_TOLERANCE);
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestSceneFrozen;
var
  Front, Back: TPieceObject;
  Root: TJSONObject;
begin
  FrontAndBack(Front, Back);
  FDrape.Place(DrapePieceCopy(FSource.Id, Front.Key, 1), UprightPlacement(Vec3(-200, -200, 1000)));
  FDrape.Place(DrapePieceCopy(FSource.Id, Back.Key, 1), UprightPlacement(Vec3(200, -200, 1000)));
  FDrape.Items[1].Frozen := True;
  FDrape.Items[1].Strengthen := 4;
  Root := Scene(BuildDrapeExport(FDrape, SPACING));
  try
    AssertNull('left out when not frozen', Root.Arrays['objects'].Objects[0].Find('frozen'));
    AssertTrue('frozen', Root.Arrays['objects'].Objects[1].Get('frozen', False));
    AssertNull('left out as its fabric', Root.Arrays['objects'].Objects[0].Find('strengthen'));
    AssertNear('strengthened', 4, Root.Arrays['objects'].Objects[1].Get('strengthen', 0.0), EXACT_TOLERANCE);
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestBody;
var
  Exported: TDrapeExport;
  Objects: TObjObjectArray;
begin
  Exported := BuildDrapeExport(FDrape, SPACING);
  AssertTrue('a body', Exported.HasBody);
  Objects := ParseObj(BodyOBJ(Exported.Body));
  AssertEquals(1, Length(Objects));
  AssertEquals('body', Objects[0].Name);
  AssertEquals(Length(Exported.Body.Vertices), Length(Objects[0].Vertices));
  AssertEquals(Length(Exported.Body.Triangles), Length(Objects[0].Triangles));
  AssertEquals(Exported.Body.Triangles[0].Second, Objects[0].Triangles[0][1]);
end;

procedure TTestDrapeExport.TestNoBody;
var
  Exported: TDrapeExport;
  Root: TJSONObject;
begin
  FDrape.Body.Kind := bkNone;
  Exported := BuildDrapeExport(FDrape, SPACING);
  AssertFalse('no body', Exported.HasBody);
  Root := Scene(Exported);
  try
    AssertNull('no body file', Root.Find('body'));
    AssertEquals('no objects', 0, Root.Arrays['objects'].Count);
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestUnplacedLeftOut;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Root: TJSONObject;
begin
  FrontAndBack(Front, Back);
  FDrape.Unplace(DrapePieceCopy(FSource.Id, Back.Key, 1));
  Exported := BuildDrapeExport(FDrape, SPACING);
  AssertEquals('the back is not placed', 1, Length(Exported.Problems));
  Root := Scene(Exported);
  try
    AssertEquals(1, Root.Arrays['objects'].Count);
    AssertEquals('nothing to sew', 0, Root.Arrays['seams'].Count);
  finally
    FreeAndNil(Root);
  end;
end;

// A pattern file's name can hold a line break on Linux; written into the OBJ
// file as it is, it would add lines of its own
procedure TTestDrapeExport.TestObjectNamesOnOneLine;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Objects: TObjObjectArray;
  Text: string;
begin
  FSource.PatternFile := 'dress' + #10 + 'mtllib evil.mtl' + #13 + #9 + '.sloper';
  FrontAndBack(Front, Back);
  Exported := BuildDrapeExport(FDrape, SPACING);
  AssertEquals('dress mtllib evil.mtl   Front 1', DrapeObjectName(FDrape, Exported.ObjectItems[0]));
  Text := DrapePiecesOBJ(FDrape, Exported);
  AssertEquals('no line of its own', 0, Pos(#10 + 'mtllib', Text));
  Objects := ParseObj(Text);
  AssertEquals(2, Length(Objects));
end;

procedure TLineCatcher.Line(const Text: string);
begin
  Insert(Text, Lines, Length(Lines));
end;

procedure TTestDrapeExport.TestScriptFound;
var
  Script, Err: string;
  Index: integer;
  Point: TFormatSettings;
begin
  AssertTrue('in data/blender', TAppPaths.BlenderScriptFile <> '');
  AssertTrue(Err, ReadTextFile(TAppPaths.BlenderScriptFile, Script, Err));
  // The script reads the files the export names, by the names it gives them
  AssertTrue('scene format', Pos('SCENE_FORMAT = "' + BLENDER_FORMAT + '"', Script) > 0);
  AssertTrue('scene version', Pos('SCENE_VERSION = ' + IntToStr(BLENDER_VERSION), Script) > 0);
  AssertTrue('script name', Pos('SCRIPT_SUFFIX = "' + BLENDER_SCRIPT_EXTENSION + '"', Script) > 0);
  AssertTrue('scene name', Pos('SCENE_SUFFIX = "' + BLENDER_EXTENSION + '"', Script) > 0);
  AssertTrue('result format', Pos('RESULT_FORMAT = "' + BLENDER_RESULT_FORMAT + '"', Script) > 0);
  AssertTrue('result version', Pos('RESULT_VERSION = ' + IntToStr(BLENDER_RESULT_VERSION), Script) > 0);
  AssertTrue('result name', Pos('RESULT_SUFFIX = "' + BLENDER_RESULT_EXTENSION + '"', Script) > 0);
  AssertTrue('frames', Pos('DEFAULT_FRAMES = ' + IntToStr(DEFAULT_DRAPE_FRAMES), Script) > 0);
  AssertTrue('sewing frames', Pos('SEWING_FRAMES = ' + IntToStr(DEFAULT_SEWING_FRAMES), Script) > 0);
  AssertTrue('the scene''s sewing frames', Pos('scene.get("sewingFrames", SEWING_FRAMES)', Script) > 0);
  AssertTrue('Blender version', Pos('BLENDER_VERSION = (' + StringReplace(BLENDER_SCRIPT_VERSION, '.', ', ', []) + ')', Script) > 0);
  // Cloth settings for every fabric a material can take, and cotton for none
  for Index := 1 to High(FABRIC_NAMES) do
    AssertTrue('fabric ' + FABRIC_NAMES[Index], Pos('"' + FABRIC_NAMES[Index] + '": (', Script) > 0);
  AssertTrue('the default', Pos('DEFAULT_FABRIC = "' + FABRIC_NAMES[Ord(fbCotton)] + '"', Script) > 0);
  // The meshes are read from the scene's folder only, whatever it names
  AssertTrue('pieces beside the scene', Pos('beside(folder, scene["pieces"])', Script) > 0);
  AssertTrue('body beside the scene', Pos('beside(folder, scene["body"])', Script) > 0);
  // The fit maps turn each object's grain as the object is turned
  AssertTrue('the grain', Pos('Vector(entry["grain"])', Script) > 0);
  // The fit maps' colours, as the design app's Fit Map draws them
  Point := DefaultFormatSettings;
  Point.DecimalSeparator := '.';
  AssertTrue('stretch red', Pos('STRETCH_RED = ' + FloatToStr(FIT_STRETCH_RED, Point), Script) > 0);
  AssertTrue('compression blue', Pos('COMPRESSION_BLUE = ' + FloatToStr(FIT_COMPRESSION_BLUE, Point), Script) > 0);
  AssertTrue('ease yellow', Pos('EASE_YELLOW = ' + IntToStr(FIT_EASE_YELLOW), Script) > 0);
  AssertTrue('ease green', Pos('EASE_GREEN = ' + IntToStr(FIT_EASE_GREEN), Script) > 0);
end;

// A folder of the skirt block's pattern, measurements and drape, exported
// coarsely, with a stand-in result whose second copy of the back is
// stretched 5% across
function SkirtWithResult(out Folder: string): string;
const
  FIT_SPACING = 40;
  WIDER = 1.05;
  // The objects: the front, then the back's two copies
  SECOND_BACK = 2;
var
  Name, Text, Err: string;
  Drape: TDrape;
  Problems: TDrapeProblemArray;
  Root: TJSONData;
  Vertices: TJSONArray;
  Index: integer;
begin
  Folder := ConcatPaths([GetTempDir, 'opensloper-fit-map-' + IntToStr(GetProcessID)]);
  ForceDirectories(Folder);
  for Name in TStringArray.Create('skirt-block.sloper', 'skirt-block.sdrape', 'skirt.slm') do
    if not ReadTextFile(ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', 'skirt-block', Name]), Text, Err) or
      not WriteTextFile(ConcatPaths([Folder, Name]), Text, Err) then
      raise Exception.Create(Err);
  Result := ConcatPaths([Folder, 'skirt-block.sloper']);
  Drape := TDrape.Create;
  try
    if not Drape.LoadFromFile(PatternDrapeFile(Result), Err) then
      raise Exception.Create(Err);
    Drape.LoadSources;
    if not ExportDrape(Drape, DrapeExportTarget(Drape.FileName), FIT_SPACING, '', Problems, Err) then
      raise Exception.Create(Err);
    Root := GetJSON(StandInDrapeResult(Drape, FIT_SPACING, SceneFileHash(DrapeExportTarget(Drape.FileName))));
    try
      Vertices := TJSONArray(Root.FindPath(Format('objects[%d].vertices', [SECOND_BACK])));
      for Index := 0 to Vertices.Count - 1 do
        Vertices.Arrays[Index].Floats[0] := Vertices.Arrays[Index].Floats[0] * WIDER;
      if not WriteTextFile(DrapeExportFiles(DrapeExportTarget(Drape.FileName)).Draped, JSONToText(Root), Err) then
        raise Exception.Create(Err);
    finally
      FreeAndNil(Root);
    end;
  finally
    FreeAndNil(Drape);
  end;
end;

procedure RemoveFolder(const Folder: string);
var
  Found: TSearchRec;
begin
  if FindFirst(ConcatPaths([Folder, '*']), faAnyFile, Found) = 0 then
  try
    repeat
      if (Found.Attr and faDirectory) = 0 then
        DeleteFile(ConcatPaths([Folder, Found.Name]));
    until FindNext(Found) <> 0;
  finally
    FindClose(Found);
  end;
  RemoveDir(Folder);
end;

// Whether a drape can start from its last result is told without writing
// anything, so the last export and its result stay
procedure TTestDrapeExport.TestCanStartFromLastResult;
var
  Front, Back: TPieceObject;
  Folder, SceneFile, Reason, Err, Written, Kept: string;
  Problems: TDrapeProblemArray;
  Files: TDrapeExportFiles;
begin
  FrontAndBack(Front, Back);
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-start-again-' + IntToStr(Random(MaxInt));
  AssertTrue(ForceDirectories(Folder));
  try
    SceneFile := ConcatPaths([Folder, 'dress' + BLENDER_EXTENSION]);
    Files := DrapeExportFiles(SceneFile);
    AssertFalse('no export', CanStartFromLastResult(FDrape, SceneFile, SPACING, Reason));
    AssertEquals(Format(rsRestartFromPlacements, [rsRestartNoExport]), Reason);
    AssertFalse('nothing written', FileExists(Files.Scene));
    AssertTrue(Err, ExportDrape(FDrape, SceneFile, SPACING, '', Problems, Err));
    AssertFalse('no result', CanStartFromLastResult(FDrape, SceneFile, SPACING, Reason));
    AssertEquals(Format(rsRestartFromPlacements, [rsRestartNoResult]), Reason);
    AssertTrue(Err, WriteTextFile(Files.Draped, StandInDrapeResult(FDrape, SPACING, SceneFileHash(SceneFile)), Err));
    AssertTrue(Err, ReadTextFile(SceneFile, Written, Err));
    AssertTrue(Reason, CanStartFromLastResult(FDrape, SceneFile, SPACING, Reason));
    AssertTrue(Err, ReadTextFile(SceneFile, Kept, Err));
    AssertEquals('the last export kept', Written, Kept);
  finally
    RemoveFolder(Folder);
  end;
end;

function HasFile(const Files: TStringArray; const FileName: string): boolean;
var
  Each: string;
begin
  for Each in Files do
    if SameFileName(ExpandFileName(Each), ExpandFileName(FileName)) then
      Exit(True);
  Result := False;
end;

procedure TTestDrapeExport.TestPatternFitMap;
const
  FRONT_KEY = '47';
  BACK_KEY = '46';
var
  Folder, PatternFile, Err: string;
  Map: TFitMap;
  Piece: TFitMapPiece;
  Triangle: TFitMapTriangle;
  Drape: TDrape;
  Exported: TDrapeExport;
  Front: TPieceObject;
  FoldX: double;
  Corner: integer;
begin
  PatternFile := SkirtWithResult(Folder);
  Drape := TDrape.Create;
  try
    AssertTrue(Err, PatternFitMap(PatternFile, Map, Err));
    AssertEquals('the frame', DEFAULT_DRAPE_FRAMES, Map.Frame);
    AssertTrue('a body', Map.HasBody);
    AssertEquals('the front and back', 2, Length(Map.Pieces));
    AssertTrue(Err, Drape.LoadFromFile(PatternDrapeFile(PatternFile), Err));
    Drape.LoadSources;
    // Every file the map was read from, so a change to any is seen
    AssertTrue('the pattern', HasFile(Map.Files, Drape.Sources[0].PatternPath));
    AssertTrue('its measurements', HasFile(Map.Files, Drape.Sources[0].MeasurementPath));
    AssertTrue('the drape', HasFile(Map.Files, PatternDrapeFile(PatternFile)));
    AssertTrue('the scene', HasFile(Map.Files, DrapeExportTarget(PatternDrapeFile(PatternFile))));
    AssertTrue('the result', HasFile(Map.Files, DrapeExportFiles(DrapeExportTarget(PatternDrapeFile(PatternFile))).Draped));
    Exported := BuildDrapeExport(Drape, 40);
    AssertTrue('the front', Drape.FindPiece(DrapePieceCopy(1, FRONT_KEY, 1), Front));
    FoldX := Front.FoldLine.P1.X;
    AssertNear('a straight centre front', FoldX, Front.FoldLine.P2.X, FINE_TOLERANCE);
    for Piece in Map.Pieces do
    begin
      if Piece.PieceKey = BACK_KEY then
      begin
        AssertEquals('the copy stretched', 2, Piece.Copy);
        AssertTrue('stretched', Piece.Triangles[0].Stretch.Largest > 1.04);
      end
      else
      begin
        AssertEquals(FRONT_KEY, Piece.PieceKey);
        // The front is drafted to the left of its fold, the centre front
        for Triangle in Piece.Triangles do
          for Corner := 0 to 2 do
            AssertTrue('the half drafted', Triangle.Corners[Corner].X <= FoldX + OBJ_TOLERANCE);
        AssertTrue('meshed opened out', Length(Exported.Meshing.Meshes[0].Triangles) > 0);
      end;
    end;
  finally
    FreeAndNil(Drape);
    RemoveFolder(Folder);
  end;
end;

procedure TTestDrapeExport.TestWrappedKeepsLengths;
var
  Front, Back: TPieceObject;
  Exported: TDrapeExport;
  Objects: TObjObjectArray;
  Root, Entry, Pair: TJSONObject;
  Pairs: TJSONArray;
  Flat: TVec2Array;
  Index, Corner, Triangle: integer;
  A, B: integer;
  FlatLength, WrappedLength, Outward: double;
  Middle: TVec3;
begin
  FrontAndBack(Front, Back);
  FDrape.PlaceInZone(DrapePieceCopy(FSource.Id, Front.Key, 1), ZonePlacementAt(bzTorsoFront, '#waist'));
  FDrape.PlaceInZone(DrapePieceCopy(FSource.Id, Back.Key, 1), ZonePlacementAt(bzTorsoLeft, '#waist'));
  Exported := BuildDrapeExport(FDrape, SPACING);
  Objects := ParseObj(DrapePiecesOBJ(FDrape, Exported));
  for Index := 0 to High(Objects) do
  begin
    Flat := Exported.Meshing.Meshes[Exported.ObjectItems[Index]].Points;
    AssertTrue('curved, not flat', Abs(Objects[Index].Vertices[0].Y - Objects[Index].Vertices[High(Flat)].Y) +
      Abs(Objects[Index].Vertices[0].X - Objects[Index].Vertices[High(Flat)].X) > 0);
    for Triangle := 0 to High(Objects[Index].Triangles) do
    begin
      for Corner := 0 to 2 do
      begin
        A := Objects[Index].Triangles[Triangle][Corner];
        B := Objects[Index].Triangles[Triangle][(Corner + 1) mod 3];
        AssertNear('edge length', Distance(Flat[A], Flat[B]), Distance3(Objects[Index].Vertices[A], Objects[Index].Vertices[B]), 0.02);
      end;
      // Out from the body's centre line, square to the ring
      Middle := (Objects[Index].Vertices[Objects[Index].Triangles[Triangle][0]] + Objects[Index].Vertices[Objects[Index].Triangles[Triangle][1]] +
        Objects[Index].Vertices[Objects[Index].Triangles[Triangle][2]]) * (1 / 3);
      Outward := Dot3(Normal(Objects[Index], Triangle), Vec3(Middle.X, Middle.Y, 0));
      AssertTrue('right side out', Outward > 0);
    end;
  end;
  Root := Scene(Exported);
  try
    for Index := 0 to 1 do
    begin
      Entry := Root.Arrays['objects'].Objects[Index];
      AssertTrue('curved', Entry.Get('curved', False));
      AssertNear('at the origin', 0, Abs(Entry.Arrays['position'].Floats[0]) + Abs(Entry.Arrays['position'].Floats[1]) +
        Abs(Entry.Arrays['position'].Floats[2]), EXACT_TOLERANCE);
    end;
    // The side seam, on each piece, as long as drafted
    Pairs := Root.Arrays['seams'].Objects[0].Arrays['pairs'];
    FlatLength := 0;
    WrappedLength := 0;
    for Index := 1 to Pairs.Count - 1 do
    begin
      Pair := Pairs.Objects[Index];
      A := Pairs.Objects[Index - 1].Get('firstVertex', 0);
      B := Pair.Get('firstVertex', 0);
      Flat := Exported.Meshing.Meshes[Exported.ObjectItems[0]].Points;
      FlatLength := FlatLength + Distance(Flat[A], Flat[B]);
      WrappedLength := WrappedLength + Distance3(Objects[0].Vertices[A], Objects[0].Vertices[B]);
    end;
    AssertTrue('a seam', FlatLength > 100);
    AssertNear('seam length', FlatLength, WrappedLength, 0.05);
  finally
    FreeAndNil(Root);
  end;
end;

// Opened out, a piece on a fold is centred on the zone: the fold on the
// body's centre front
procedure TTestDrapeExport.TestWrappedFoldPieceCentred;
var
  Front: TPieceObject;
  Objects: TObjObjectArray;
  Vertex: TVec3;
  Least, Most: double;
  Zone: TDrapeZonePlacement;
begin
  Front := AddShape('Front', [0, 120, 120, 0], [0, 0, 200, 200]);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Front, EdgeBetween(Front, Vec2(0, 200), Vec2(0, 0))));
  FPattern.Evaluate;
  Zone := ZonePlacementAt(bzTorsoFront, '#waist');
  FDrape.PlaceInZone(DrapePieceCopy(FSource.Id, Front.Key, 1), Zone);
  Objects := ParseObj(DrapePiecesOBJ(FDrape, BuildDrapeExport(FDrape, SPACING)));
  Least := MaxDouble;
  Most := -MaxDouble;
  for Vertex in Objects[0].Vertices do
  begin
    Least := Min(Least, Vertex.X);
    Most := Max(Most, Vertex.X);
  end;
  AssertNear('centred when wrapped', -Least, Most, 2 * OBJ_TOLERANCE);
  Zone.Wrap := False;
  FDrape.PlaceInZone(DrapePieceCopy(FSource.Id, Front.Key, 1), Zone);
  AssertNear('centred flat', 0, PlacePoint(Vec2(0, 100), PieceAnchor(Front), False, FDrape.Items[0].Placement).X, FINE_TOLERANCE);
end;

procedure TTestDrapeExport.TestUnwrappedZoneStaysFlat;
var
  Front, Back: TPieceObject;
  Zone: TDrapeZonePlacement;
  Root: TJSONObject;
  Item: TObjObject;
begin
  FrontAndBack(Front, Back);
  Zone := ZonePlacementAt(bzTorsoFront, '#bust');
  Zone.Wrap := False;
  FDrape.PlaceInZone(DrapePieceCopy(FSource.Id, Front.Key, 1), Zone);
  for Item in ParseObj(DrapePiecesOBJ(FDrape, BuildDrapeExport(FDrape, SPACING))) do
    AssertNear('flat in its frame', 0, Item.Vertices[0].Y, OBJ_TOLERANCE);
  Root := Scene(BuildDrapeExport(FDrape, SPACING));
  try
    AssertNull('not curved', Root.Arrays['objects'].Objects[0].Find('curved'));
  finally
    FreeAndNil(Root);
  end;
end;

procedure TTestDrapeExport.TestFitView;
const
  // mm: the file's coordinates are to a hundredth
  WRITTEN_TOLERANCE = 0.005;
var
  Folder, PatternFile, ViewFile, Text, Err: string;
  Drape: TDrape;
  Report: TDrapeFitReport;
  View: TFitView;
  Index, Vertex: integer;
  Lines: TStringArray;
begin
  PatternFile := SkirtWithResult(Folder);
  Drape := TDrape.Create;
  try
    AssertTrue(Err, Drape.LoadFromFile(PatternDrapeFile(PatternFile), Err));
    Drape.LoadSources;
    AssertTrue(Err, DrapeFitReport(Drape, DrapeExportTarget(Drape.FileName), Report, Err));
    ViewFile := ConcatPaths([Folder, 'skirt' + FIT_VIEW_EXTENSION]);
    AssertTrue(Err, ExportDrapeFitView(Drape, DrapeExportTarget(Drape.FileName), ViewFile, True, Err));
    AssertTrue(Err, ReadTextFile(ViewFile, Text, Err));
    AssertTrue(Err, ReadFitView(Text, View, Err));
    AssertEquals('the drape''s name', Drape.Name, View.Name);
    AssertEquals('the frame', Report.Frame, View.Frame);
    AssertEquals('the front and two backs', 3, Length(View.Copies));
    AssertTrue('the body', View.HasBody);
    AssertEquals('every body vertex', Length(Report.Body.Vertices), Length(View.Body.Vertices));
    for Index := 0 to High(View.Copies) do
    begin
      AssertEquals('name', Report.Copies[Index].Name, View.Copies[Index].Name);
      AssertTrue('a colour', View.Copies[Index].Color.StartsWith('#'));
      Lines := DrapeFitCopyLines(Report.Copies[Index]);
      AssertEquals('the summary', string.Join('|', Lines), string.Join('|', View.Copies[Index].Summary));
      AssertEquals('every vertex', Length(Report.Copies[Index].Draped), Length(View.Copies[Index].Vertices));
      AssertEquals('one flat point each', Length(View.Copies[Index].Vertices), Length(View.Copies[Index].Mesh.Points));
      AssertEquals('every triangle', Length(Report.Copies[Index].Mesh.Triangles), Length(View.Copies[Index].Mesh.Triangles));
      AssertEquals('a stretch each', Length(View.Copies[Index].Mesh.Triangles), Length(View.Copies[Index].Largest));
      AssertEquals('an ease each', Length(View.Copies[Index].Vertices), Length(View.Copies[Index].Ease));
      for Vertex := 0 to High(View.Copies[Index].Vertices) do
      begin
        AssertNear('draped', Report.Copies[Index].Draped[Vertex].Z, View.Copies[Index].Vertices[Vertex].Z, WRITTEN_TOLERANCE);
        AssertNear('flat', Report.Copies[Index].Mesh.Points[Vertex].X, View.Copies[Index].Mesh.Points[Vertex].X, WRITTEN_TOLERANCE);
      end;
    end;
    // The stand-in result widened the second back
    AssertTrue('stretched', View.Copies[2].Largest[0] > 1.04);
    // A client's body left out; the ease stays, as it was worked out
    AssertTrue(Err, ExportDrapeFitView(Drape, DrapeExportTarget(Drape.FileName), ViewFile, False, Err));
    AssertTrue(Err, ReadTextFile(ViewFile, Text, Err));
    AssertTrue(Err, ReadFitView(Text, View, Err));
    AssertFalse('no body', View.HasBody);
    AssertTrue('the ease', Length(View.Copies[0].Ease) > 0);
    // No result, no view
    AssertTrue('result gone', DeleteFile(DrapeExportFiles(DrapeExportTarget(Drape.FileName)).Draped));
    AssertFalse('no result', ExportDrapeFitView(Drape, DrapeExportTarget(Drape.FileName), ViewFile, True, Err));
    AssertEquals(Format(rsDrapeFitNoResult, [DrapeExportTarget(Drape.FileName)]), Err);
  finally
    FreeAndNil(Drape);
    RemoveFolder(Folder);
  end;
end;

procedure TTestDrapeExport.TestPatternFitMapNoDrape;
var
  Map: TFitMap;
  Err: string;
begin
  AssertFalse('no drape', PatternFitMap(ConcatPaths([GetTempDir, 'no-such-pattern.sloper']), Map, Err));
  AssertEquals(Format(rsFitMapNoDrape, ['no-such-pattern.sdrape']), Err);
end;

procedure TTestDrapeExport.TestBlenderParameters;
var
  Parameters: TStringArray;
begin
  // The program's own script, not the copy beside the scene, which anyone
  // who can write to that folder could change
  Parameters := BlenderParameters(ConcatPaths(['data', 'drape.py']), 'skirt.blender.json', 80);
  AssertEquals('in the background', '--background', Parameters[0]);
  AssertTrue('the script', string.Join(' ', Parameters).Contains('--python ' + ConcatPaths(['data', 'drape.py']) +
    ' -- --scene skirt.blender.json --frames 80'));
  AssertTrue('a failing script fails Blender', string.Join(' ', Parameters).Contains('--python-exit-code 1'));
  AssertTrue('without the user''s add-ons', string.Join(' ', Parameters).Contains('--factory-startup'));
  AssertEquals('the draped vertices written', '--result', Parameters[High(Parameters)]);
end;

procedure TTestDrapeExport.TestOpenParameters;
var
  Parameters: TStringArray;
begin
  Parameters := BlenderOpenParameters('skirt.blend');
  AssertEquals(2, Length(Parameters));
  AssertEquals('no scripts in the file run', '--disable-autoexec', Parameters[0]);
  AssertEquals('skirt.blend', Parameters[1]);
end;

// A program called blender in the current folder, such as one beside a
// downloaded drape, is never the Blender run
procedure TTestDrapeExport.TestFindBlenderNotInCurrentFolder;
var
  Folder, Fake, Name, Err, Previous: string;
begin
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-find-blender-' + IntToStr(Random(MaxInt));
  AssertTrue(ForceDirectories(Folder));
  Name := 'sloper-planted-blender';
  Fake := ConcatPaths([Folder, Name]);
  AssertTrue(Err, WriteTextFile(Fake, '#!/bin/sh' + #10, Err));
  {$IFDEF UNIX}
  AssertEquals(0, FpChmod(Fake, &755));
  {$ENDIF}
  Previous := GetCurrentDir;
  try
    AssertTrue(SetCurrentDir(Folder));
    AssertEquals('a name is looked for on the path only', '', FindBlender(Name));
    AssertEquals('a path is taken as given', Fake, FindBlender(Fake));
    AssertEquals('a relative path is from the current folder', ConcatPaths([GetCurrentDir, Name]),
      FindBlender(ConcatPaths(['.', Name])));
  finally
    SetCurrentDir(Previous);
    DeleteFile(Fake);
    RemoveDir(Folder);
  end;
end;

procedure TTestDrapeExport.TestBlenderProgress;
var
  Text: string;
  Frame, Total: integer;
begin
  AssertTrue(BlenderProgress('OpenSloper: frame 3 of 120', Text));
  AssertEquals('frame 3 of 120', Text);
  AssertFalse(BlenderProgress('Blender 5.2.2 LTS', Text));
  AssertTrue(BlenderFrame('frame 3 of 120', Frame, Total));
  AssertEquals(3, Frame);
  AssertEquals(120, Total);
  AssertFalse('not a frame', BlenderFrame('importing the pieces', Frame, Total));
end;

// A stand-in for Blender, a shell script, shows how lines and the exit code come back
procedure TTestDrapeExport.TestRunReadsLinesAndCode;
{$IFDEF UNIX}
var
  Fake, Err: string;
  Catcher: TLineCatcher;
  Outcome: TBlenderRun;
begin
  Fake := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-fake-blender-' + IntToStr(Random(MaxInt));
  AssertTrue(Err, WriteTextFile(Fake, '#!/bin/sh' + #10 + 'echo "Blender 5.2"' + #10 + 'echo "OpenSloper: frame 1 of 2"' + #10 +
    'echo "Traceback" >&2' + #10 + 'printf "last"' + #10 + 'exit 3' + #10, Err));
  Catcher := TLineCatcher.Create;
  try
    AssertEquals(0, FpChmod(Fake, &755));
    AssertTrue(Err, RunBlender(Fake, 'skirt.blender.py', 'skirt.blender.json', 2, @Catcher.Line, nil, Outcome, Err));
    AssertEquals('code', 3, Outcome.ExitCode);
    AssertEquals('every line, the last without an end', 4, Length(Catcher.Lines));
    AssertEquals('OpenSloper: frame 1 of 2', Catcher.Lines[1]);
    AssertEquals('the rest kept to show', 3, Length(Outcome.Tail));
    AssertEquals('last', Outcome.Tail[2]);
  finally
    FreeAndNil(Catcher);
    DeleteFile(Fake);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

// The window's Cancel ends a Blender that would run on
procedure TTestDrapeExport.TestRunStops;
{$IFDEF UNIX}
var
  Fake, Err: string;
  Outcome: TBlenderRun;
  Stop: boolean;
  Started: QWord;
begin
  Fake := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-slow-blender-' + IntToStr(Random(MaxInt));
  AssertTrue(Err, WriteTextFile(Fake, '#!/bin/sh' + #10 + 'sleep 30' + #10, Err));
  try
    AssertEquals(0, FpChmod(Fake, &755));
    Stop := True;
    Started := GetTickCount64;
    AssertTrue(Err, RunBlender(Fake, 'skirt.blender.py', 'skirt.blender.json', 2, nil, @Stop, Outcome, Err));
    AssertTrue('stopped', Outcome.Stopped);
    AssertTrue('at once', GetTickCount64 - Started < 5000);
  finally
    DeleteFile(Fake);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTestDrapeExport.TestRestShapeInBlender;
const
  // The strip, 400 by 100 mm, as the script's metres, and its rest shape this
  // much smaller
  STRIP_TEST = 'import argparse, importlib.util, json, sys' + #10 +
    'import bpy' + #10 +
    'from mathutils import Vector' + #10 +
    'script, out = sys.argv[-2:]' + #10 +
    'spec = importlib.util.spec_from_file_location("drape", script)' + #10 +
    'drape = importlib.util.module_from_spec(spec)' + #10 +
    'spec.loader.exec_module(drape)' + #10 +
    'bpy.ops.wm.read_factory_settings(use_empty=True)' + #10 +
    'across, up = 20, 5' + #10 +
    'points = [(0.4 * i / across, 0, 0.1 * j / up) for j in range(up + 1) for i in range(across + 1)]' + #10 +
    'faces = [(j * (across + 1) + i, j * (across + 1) + i + 1, (j + 1) * (across + 1) + i + 1, (j + 1) * (across + 1) + i)' + #10 +
    '         for j in range(up) for i in range(across)]' + #10 +
    'mesh = bpy.data.meshes.new("Strip")' + #10 +
    'mesh.from_pydata(points, [], faces)' + #10 +
    'strip = bpy.data.objects.new("Strip", mesh)' + #10 +
    'bpy.context.scene.collection.objects.link(strip)' + #10 +
    'drape.add_flat_shape(strip, {index: Vector(point) * %s for index, point in enumerate(points)})' + #10 +
    'options = argparse.Namespace(mass=None, quality=drape.CLOTH_QUALITY, sewing_force=drape.SEWING_FORCE,' + #10 +
    '                             sewing_frames=drape.SEWING_FRAMES, frames=%d)' + #10 +
    'drape.add_cloth(strip, [drape.DEFAULT_FABRIC] * len(points), options, False, None)' + #10 +
    'widths = []' + #10 +
    'for frame in (1, options.frames):' + #10 +
    '    bpy.context.scene.frame_set(frame)' + #10 +
    '    evaluated = strip.evaluated_get(bpy.context.evaluated_depsgraph_get())' + #10 +
    '    shape = evaluated.to_mesh()' + #10 +
    '    widths.append((shape.vertices[across].co - shape.vertices[0].co).length / drape.METRES_PER_MM)' + #10 +
    '    evaluated.to_mesh_clear()' + #10 +
    'json.dump(widths, open(out, "w"))' + #10;
  // Rest shape and frames: with no gravity while it sews, the strip shrinks
  // most of the way to its rest width
  REST_SCALE = '0.8';
  FRAMES = 20;
  STRIP_WIDTH = 400;
  SHRUNK = 360;
var
  Blender, Folder, Test, Widths, Output, Text, Err: string;
  Read: TJSONData;
begin
  Blender := FindBlender('');
  if Blender = '' then
    Ignore('Blender is not installed');
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-rest-shape-' + IntToStr(Random(MaxInt));
  AssertTrue(ForceDirectories(Folder));
  Test := ConcatPaths([Folder, 'strip.py']);
  Widths := ConcatPaths([Folder, 'widths.json']);
  Read := nil;
  try
    AssertTrue(Err, WriteTextFile(Test, Format(STRIP_TEST, [REST_SCALE, FRAMES]), Err));
    AssertTrue(Output, RunCommand(Blender, ['--background', '--factory-startup', '--python-exit-code', '1', '--python', Test,
      '--', TAppPaths.BlenderScriptFile, Widths], Output));
    AssertTrue(Err, ReadTextFile(Widths, Text, Err));
    Read := GetJSON(Text);
    // The script's metres in single precision, back in mm
    AssertNear('starts as its basis shape', STRIP_WIDTH, Read.Items[0].AsFloat, LOOSE_TOLERANCE);
    AssertTrue(Format('shrinks towards its rest shape: %.1f mm', [Read.Items[1].AsFloat]), Read.Items[1].AsFloat < SHRUNK);
  finally
    FreeAndNil(Read);
    DeleteFile(Test);
    DeleteFile(Widths);
    RemoveDir(Folder);
  end;
end;

procedure TTestDrapeExport.TestFrozenInBlender;
const
  // Coarse and short, so Blender is quick, with gravity on after two frames
  FROZEN_SPACING = 40;
  FROZEN_FRAMES = '10';
  SEWING_FRAMES = '2';
  // mm: the OBJ's thousandths in Blender's single precision, and the
  // result's hundredths
  KEPT_TOLERANCE = 0.05;
  // mm an unfrozen copy moves at least
  LEAST_MOVE = 1;
var
  Blender, Folder, SceneFile, Output, Err: string;
  Drape: TDrape;
  Problems: TDrapeProblemArray;

// How far each object's vertices moved from where they were exported, at
// most, in the scene's order
  function Moves: TDoubleArray;
  var
    Exported: TDrapeExport;
    Read: TJSONData;
    Text: string;
    Started: TVec3Array;
    Vertices: TJSONArray;
    Index, Vertex: integer;
  begin
    Result := nil;
    AssertTrue(Output, RunCommand(Blender, ['--background', '--factory-startup', '--python-exit-code', '1', '--python',
      TAppPaths.BlenderScriptFile, '--', '--scene', SceneFile, '--frames', FROZEN_FRAMES, '--sewing-frames', SEWING_FRAMES,
      '--result'], Output));
    AssertTrue(Err, ReadTextFile(DrapeExportFiles(SceneFile).Draped, Text, Err));
    Read := GetJSON(Text);
    try
      Exported := BuildDrapeExport(Drape, FROZEN_SPACING);
      SetLength(Result, Length(Exported.ObjectItems));
      for Index := 0 to High(Exported.ObjectItems) do
      begin
        Started := Drape.ItemPoints(Exported.ObjectItems[Index], Exported.Meshing.Meshes[Exported.ObjectItems[Index]].Points);
        Vertices := TJSONObject(Read).Arrays['objects'].Objects[Index].Arrays['vertices'];
        AssertEquals('every vertex', Length(Started), Vertices.Count);
        Result[Index] := 0;
        for Vertex := 0 to High(Started) do
          Result[Index] := Max(Result[Index], Distance3(Started[Vertex], Vec3(Vertices.Arrays[Vertex].Floats[0],
            Vertices.Arrays[Vertex].Floats[1], Vertices.Arrays[Vertex].Floats[2])));
      end;
    finally
      FreeAndNil(Read);
    end;
  end;

  procedure ExportIt;
  begin
    AssertTrue(Err, ExportDrape(Drape, SceneFile, FROZEN_SPACING, TAppPaths.BlenderScriptFile, Problems, Err));
  end;

var
  Moved: TDoubleArray;
  Index: integer;
  Files: TDrapeExportFiles;
  Each: string;
begin
  Blender := FindBlender('');
  if Blender = '' then
    Ignore('Blender is not installed');
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-frozen-' + IntToStr(Random(MaxInt));
  AssertTrue(ForceDirectories(Folder));
  SceneFile := ConcatPaths([Folder, 'bodice' + BLENDER_EXTENSION]);
  Drape := TDrape.Create;
  try
    Drape.FileName := ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', 'bodice-block',
      'bodice.sdrape']);
    Drape.AddSource('bodice-block.sloper', '', '');
    Drape.LoadSources;
    AssertTrue('placed', Drape.GuessPlacements > 1);
    Drape.Items[0].Frozen := True;
    ExportIt;
    Moved := Moves;
    AssertTrue(Format('the frozen copy kept its shape: %.3f mm', [Moved[0]]), Moved[0] < KEPT_TOLERANCE);
    AssertTrue(Format('the others draped: %.3f mm', [MaxValue(Moved[1..High(Moved)])]), MaxValue(Moved[1..High(Moved)]) > LEAST_MOVE);
    AssertFalse('the pattern still cloth', Output.Contains('collision object without cloth'));
    for Index := 0 to High(Drape.Items) do
      Drape.Items[Index].Frozen := True;
    ExportIt;
    Moved := Moves;
    AssertTrue('a collision object', Output.Contains('collision object without cloth'));
    for Index := 0 to High(Moved) do
      AssertTrue(Format('every copy kept its shape: %.3f mm', [Moved[Index]]), Moved[Index] < KEPT_TOLERANCE);
  finally
    FreeAndNil(Drape);
    Files := DrapeExportFiles(SceneFile);
    for Each in [Files.Scene, Files.Pieces, Files.Body, Files.Script, Files.Blend, Files.Draped] do
      DeleteFile(Each);
    RemoveDir(Folder);
  end;
end;

procedure TTestDrapeExport.TestStrengthenInBlender;
const
  // Reads the saved scene's cloth: its stiffnesses, least and most, and each
  // stiffness group's weight on the first vertex of each copy
  READ_CLOTH = 'import json, sys' + #10 +
    'import bpy' + #10 +
    'out, starts = sys.argv[-1], json.loads(sys.argv[-2])' + #10 +
    'garment = next(item for item in bpy.data.objects if "Cloth" in item.modifiers)' + #10 +
    'settings = garment.modifiers["Cloth"].settings' + #10 +
    'names = ["tension_stiffness", "tension_stiffness_max", "compression_stiffness", "compression_stiffness_max",' + #10 +
    '         "shear_stiffness", "shear_stiffness_max", "bending_stiffness", "bending_stiffness_max"]' + #10 +
    'found = {name: getattr(settings, name) for name in names}' + #10 +
    'for group in ("Stretch", "Shear", "Bending"):' + #10 +
    '    index = garment.vertex_groups[group].index' + #10 +
    '    found[group] = [sum(g.weight for g in garment.data.vertices[start].groups if g.group == index) for start in starts]' + #10 +
    'json.dump(found, open(out, "w"))' + #10;
  STRENGTH_SPACING = 40;
  FACTOR = 3;
  // Cotton's stretch, shear and bending stiffness in drape.py
  COTTON_STRETCH = 15;
  COTTON_SHEAR = 5;
  COTTON_BENDING = 0.5;
  // Blender keeps its settings in single precision
  SETTING_TOLERANCE = 1e-4;
var
  Blender, Folder, SceneFile, Test, Found, Blend, Output, Text, Err, Each: string;
  Drape: TDrape;
  Problems: TDrapeProblemArray;
  Exported: TDrapeExport;
  Starts: TJSONArray;
  Start, Index: integer;
  Read: TJSONObject;
  Files: TDrapeExportFiles;
  Group: string;
begin
  Blender := FindBlender('');
  if Blender = '' then
    Ignore('Blender is not installed');
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-strengthen-' + IntToStr(Random(MaxInt));
  AssertTrue(ForceDirectories(Folder));
  SceneFile := ConcatPaths([Folder, 'bodice' + BLENDER_EXTENSION]);
  Test := ConcatPaths([Folder, 'read.py']);
  Found := ConcatPaths([Folder, 'found.json']);
  Blend := DrapeExportFiles(SceneFile).Blend;
  Drape := TDrape.Create;
  Starts := TJSONArray.Create;
  Read := nil;
  try
    Drape.FileName := ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', 'bodice-block',
      'bodice.sdrape']);
    Drape.AddSource('bodice-block.sloper', '', '');
    Drape.LoadSources;
    AssertTrue('placed', Drape.GuessPlacements > 1);
    Drape.Items[0].Strengthen := FACTOR;
    AssertTrue(Err, ExportDrape(Drape, SceneFile, STRENGTH_SPACING, TAppPaths.BlenderScriptFile, Problems, Err));
    // Where each copy's vertices start in the one cloth of the pattern
    Exported := BuildDrapeExport(Drape, STRENGTH_SPACING);
    Start := 0;
    for Index in Exported.ObjectItems do
    begin
      Starts.Add(Start);
      Inc(Start, Length(Exported.Meshing.Meshes[Index].Points));
    end;
    AssertTrue(Output, RunCommand(Blender, ['--background', '--factory-startup', '--python-exit-code', '1', '--python',
      TAppPaths.BlenderScriptFile, '--', '--scene', SceneFile, '--no-simulate'], Output));
    AssertTrue(Err, WriteTextFile(Test, READ_CLOTH, Err));
    AssertTrue(Output, RunCommand(Blender, ['--background', '--factory-startup', '--disable-autoexec', Blend, '--python-exit-code', '1',
      '--python', Test, '--', Starts.AsJSON, Found], Output));
    AssertTrue(Err, ReadTextFile(Found, Text, Err));
    AssertTrue(Err, ParseJSONObject(Text, Read, Err));
    AssertNear('the least stretch, cotton''s', COTTON_STRETCH, Read.Get('tension_stiffness', 0.0), SETTING_TOLERANCE);
    AssertNear('the most stretch', COTTON_STRETCH * FACTOR, Read.Get('tension_stiffness_max', 0.0), SETTING_TOLERANCE);
    AssertNear('the most compression', COTTON_STRETCH * FACTOR, Read.Get('compression_stiffness_max', 0.0), SETTING_TOLERANCE);
    AssertNear('the most shear', COTTON_SHEAR * FACTOR, Read.Get('shear_stiffness_max', 0.0), SETTING_TOLERANCE);
    AssertNear('the most bending', COTTON_BENDING * FACTOR, Read.Get('bending_stiffness_max', 0.0), SETTING_TOLERANCE);
    for Group in TStringArray.Create('Stretch', 'Shear', 'Bending') do
    begin
      AssertNear(Group + ': the strengthened copy the most', 1, Read.Arrays[Group].Floats[0], SETTING_TOLERANCE);
      for Index := 1 to Read.Arrays[Group].Count - 1 do
        AssertNear(Group + ': the others the least', 0, Read.Arrays[Group].Floats[Index], SETTING_TOLERANCE);
    end;
  finally
    FreeAndNil(Read);
    FreeAndNil(Starts);
    FreeAndNil(Drape);
    Files := DrapeExportFiles(SceneFile);
    for Each in [Files.Scene, Files.Pieces, Files.Body, Files.Script, Files.Blend, Files.Draped, Test, Found] do
      DeleteFile(Each);
    RemoveDir(Folder);
  end;
end;

initialization
  RegisterTest(TTestDrapeExport);

end.
