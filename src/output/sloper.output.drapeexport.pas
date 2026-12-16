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

// A drape exported for Blender's cloth simulation: the scene file
// (NAME.blender.json) lists each placed copy as an object with its placement,
// material, its fabric, colour and its vertices held to the body, and the pairs of
// vertices each seam sews; the meshes
// are OBJ files beside it, the pieces' (NAME.pieces.obj) and the body's
// (NAME.body.obj). The scene's hash is of the scene without it and both
// meshes, so a result the script writes (NAME.result.json, with the hash it
// was drawn from) can be matched to the export it belongs to. Each piece's mesh is in its own frame, its anchor at the
// origin (Sloper.Core.DrapePlacement), so its placement sets the Blender
// object's location and rotation_euler as they are; a mirrored copy is
// mirrored in its mesh, its triangles turned round so they face the right
// side of the fabric. The body is in the drape's frame. Everything is in mm,
// with Blender's axes; the texture coordinates are the piece's own, in metres.
// The script that drapes them in Blender (data/blender/drape.py) is copied
// beside them as NAME.blender.py. Described in the design document under "Drape app and Blender export".
unit Sloper.Output.DrapeExport;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpjson, Sloper.Core.Mesher, Sloper.Core.BodyForm, Sloper.Core.DrapeFile, Sloper.Core.DrapeMesh, Sloper.Core.DrapeFit;

type
  // The files of an export, all in one folder
  TDrapeExportFiles = record
    Scene, Pieces, Body, Script: string;
    // What the script saves once it has run, and the vertices it writes
    Blend, Draped: string;
  end;

  // What is written: the drape meshed and paired, the items that become
  // objects, in order, and the body when there is one
  TDrapeExport = record
    Meshing: TDrapeMeshing;
    // The drape's item for each object
    ObjectItems: array of integer;
    HasBody: boolean;
    Body: TBodyMesh;
    // The drape's problems, then the meshing's: what is left out or left open
    Problems: TDrapeProblemArray;
  end;

  // How a drape fits, from the result of its last export: a summary for each
  // object, in the export's order
  TDrapeFitCopy = record
    Name: string;
    // The drape's item it is a copy of
    Item: integer;
    // Its mesh as drafted, and its stretch on each triangle and ease at each
    // vertex, as the mesh was exported
    Mesh: TFlatMesh;
    Fit: TCopyFit;
    Summary: TCopyFitSummary;
  end;

  TDrapeFitReport = record
    // The frame of the simulation it is from
    Frame: integer;
    HasBody: boolean;
    Copies: array of TDrapeFitCopy;
  end;

// The scene file a drape file is exported to by default: NAME.blender.json
function DrapeExportTarget(const DrapeFile: string): string;
// The meshes' files beside the scene file
function DrapeExportFiles(const SceneFile: string): TDrapeExportFiles;
function BuildDrapeExport(Drape: TDrape; Spacing: double = DEFAULT_MESH_SPACING): TDrapeExport;
// Each object's name, as in both the scene and the pieces' OBJ, with any
// control characters made spaces
function DrapeObjectName(Drape: TDrape; Item: integer): string;
// The scene file's text, with its hash; PiecesFile and BodyFile are the
// meshes' file names, relative to its folder
function DrapeSceneText(Drape: TDrape; const Exported: TDrapeExport; const PiecesFile, BodyFile: string; Spacing: double): string;
function DrapePiecesOBJ(Drape: TDrape; const Exported: TDrapeExport): string;
function BodyOBJ(const Mesh: TBodyMesh): string;
// The hash of an export: SHA-1, in hex, of the scene's text without its hash
// and the meshes' texts ('' for no body)
function DrapeExportHash(const SceneText, PiecesText, BodyText: string): string;
// Writes the scene and its meshes, the body's only when there is one, and a
// copy of ScriptSource, the Blender script; with none (or '') the script is
// left out, with a problem. False, with a message, when a file cannot be
// written.
function ExportDrape(Drape: TDrape; const SceneFile: string; Spacing: double; const ScriptSource: string; out Problems: TDrapeProblemArray;
  out ErrorMessage: string): boolean;
// How the drape fits, from the result Blender wrote for its export to
// SceneFile. The export is made again in memory, at the scene's spacing, so a
// result is used only while the drape and its patterns are as they were
// exported. False, with a message, when there is no export or result, or the
// result is of another export.
function DrapeFitReport(Drape: TDrape; const SceneFile: string; out Report: TDrapeFitReport; out ErrorMessage: string): boolean;
// The drape file a pattern is draped in by default, as File -> Drape...
// opens it: NAME.sdrape beside the pattern
function PatternDrapeFile(const PatternFile: string): string;
// The fit maps of the pattern saved at PatternFile, from its drape's last
// result: for each of its pieces placed there, the copy most stretched over
// 95% of it. False, with a message, when the drape cannot be read or the
// result is not of it, as DrapeFitReport; a drape placing none of the
// pattern's pieces gives a map with none.
function PatternFitMap(const PatternFile: string; out Map: TFitMap; out ErrorMessage: string): boolean;
// Strain in percent from a stretch, 1 as drafted
function StrainPercent(Stretch: double): double;
// The summary's first line: the frame it is from
function DrapeFitFrameText(const Report: TDrapeFitReport): string;
// A copy's summary as lines of text: its stretch, then its ease when there is
// a body
function DrapeFitCopyLines(const Copy: TDrapeFitCopy): TStringArray;
// The summary as JSON, as opensloper-cli drape --fit --json and the drape
// server's fit_summary give it
function DrapeFitJSON(const Report: TDrapeFitReport): TJSONObject;

resourcestring
  rsDrapeExportNoScript = 'The Blender script is missing from the program''s data folder, so %s was not written';
  rsDrapeExportNotMeshed = '%s: %s (copy %d) could not be meshed, so it is left out';
  rsDrapeFitNoExport = 'The drape has not been exported to %s. Drape it in Blender first';
  rsDrapeFitBadScene = '%s is not a Blender scene of OpenSloper''s';
  rsDrapeFitNoResult = 'There is no drape result beside %s. Drape it in Blender first';
  rsFitMapNoDrape = 'There is no drape of this pattern: %s. Make one with File -> Drape..., then drape it in Blender';
  rsDrapeFitFrame = 'The drape at frame %d in Blender:';
  rsDrapeFitStretch = 'Stretch: %s%% over 95%% of it, %s%% at most%s';
  rsDrapeFitEase = 'Ease: %s mm at least%s';
  rsDrapeFitNearSeam = ', near seam %s (%s mm from it)';
  rsDrapeFitNearEdge = ', near edge %s (%s mm from it)';

implementation

uses
  Generics.Collections, sha1, Sloper.Core.JSON, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.EvalTypes, Sloper.Core.Evaluator,
  Sloper.Core.Piece, Sloper.Core.Seam,
  Sloper.Core.Materials, Sloper.Core.Garment, Sloper.Core.PatternSources, Sloper.Core.DrapePlacement, Sloper.Core.DrapeWrap;

const
  // Decimals of a coordinate in an OBJ file: mm to a thousandth
  OBJ_DECIMALS = 3;
  // Texture coordinates are in metres, so a texture can be made to the
  // fabric's real size
  UV_PER_MM = 0.001;
  UV_DECIMALS = 6;
  BLEND_EXTENSION = '.blend';
  OBJ_HEADER = '# OpenSloper drape export, in mm with Blender''s axes (x left of the body, y to its back, z up)';

function DrapeExportTarget(const DrapeFile: string): string;
begin
  Result := ChangeFileExt(DrapeFile, BLENDER_EXTENSION);
end;

function DrapeExportFiles(const SceneFile: string): TDrapeExportFiles;
var
  Base: string;
begin
  Base := SceneFile;
  if Base.EndsWith(BLENDER_EXTENSION, True) then
    SetLength(Base, Length(Base) - Length(BLENDER_EXTENSION))
  else
    Base := ChangeFileExt(Base, '');
  Result.Scene := SceneFile;
  Result.Pieces := Base + BLENDER_PIECES_EXTENSION;
  Result.Body := Base + BLENDER_BODY_EXTENSION;
  Result.Script := Base + BLENDER_SCRIPT_EXTENSION;
  Result.Blend := Base + BLEND_EXTENSION;
  Result.Draped := Base + BLENDER_RESULT_EXTENSION;
end;

function ObjNumber(Value: double; Decimals: integer): string;
var
  Settings: TFormatSettings;
begin
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Settings.ThousandSeparator := #0;
  Result := FloatToStrF(Value, ffFixed, 15, Decimals, Settings);
  // Trailing zeros, then a bare point, go; -0 is 0
  if Pos('.', Result) > 0 then
  begin
    while Result.EndsWith('0') do
      SetLength(Result, Length(Result) - 1);
    if Result.EndsWith('.') then
      SetLength(Result, Length(Result) - 1);
  end;
  if Result = '-0' then
    Result := '0';
end;

function BuildDrapeExport(Drape: TDrape; Spacing: double): TDrapeExport;
var
  Item: integer;
  Piece: TPieceObject;
  Problem: TDrapeProblem;
begin
  Result := Default(TDrapeExport);
  Result.Problems := Drape.Problems;
  Result.Meshing := MeshDrape(Drape, Spacing);
  for Item := 0 to High(Drape.Items) do
    if Length(Result.Meshing.Meshes[Item].Triangles) > 0 then
      Insert(Item, Result.ObjectItems, Length(Result.ObjectItems))
    // A piece that is gone or failing is already a problem of the drape's
    else if Drape.FindPiece(Drape.Items[Item].Piece, Piece) and (Piece.State = esValid) then
    begin
      Problem.Text := Format(rsDrapeExportNotMeshed, [ExtractFileName(Drape.FindSource(Drape.Items[Item].Piece.SourceId).PatternFile),
        Piece.DisplayName, Drape.Items[Item].Piece.Copy]);
      Problem.Item := Item;
      Insert(Problem, Result.Problems, Length(Result.Problems));
    end;
  for Problem in Result.Meshing.Problems do
    Insert(Problem, Result.Problems, Length(Result.Problems));
  Result.HasBody := Drape.BodyMesh(Result.Body);
end;

function DrapeObjectName(Drape: TDrape; Item: integer): string;
var
  Piece: TPieceObject;
  Source: TPatternSource;
  PieceName: string;
  Index: integer;
begin
  Source := Drape.FindSource(Drape.Items[Item].Piece.SourceId);
  if Drape.FindPiece(Drape.Items[Item].Piece, Piece) then
    PieceName := Piece.DisplayName
  else
    PieceName := Drape.Items[Item].Piece.PieceKey;
  Result := Format('%s %s %d', [ChangeFileExt(ExtractFileName(Source.PatternFile), ''), PieceName, Drape.Items[Item].Piece.Copy]);
  // On one line, so the OBJ file's 'o' line cannot add lines of its own: a
  // file name can hold a line break on Linux
  for Index := 1 to Length(Result) do
    if Result[Index] < ' ' then
      Result[Index] := ' ';
end;

function Vec3ToJSON(const Value: TVec3): TJSONArray;
begin
  Result := TJSONArray.Create;
  Result.Add(JSONFloat(Value.X));
  Result.Add(JSONFloat(Value.Y));
  Result.Add(JSONFloat(Value.Z));
end;

// The object each item becomes, -1 for one left out
function ObjectIndexes(Drape: TDrape; const Exported: TDrapeExport): TMeshIndexArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Drape.Items));
  for Index := 0 to High(Result) do
    Result[Index] := -1;
  for Index := 0 to High(Exported.ObjectItems) do
    Result[Exported.ObjectItems[Index]] := Index;
end;

function SceneObject(Drape: TDrape; const Exported: TDrapeExport; Item: integer): TJSONObject;
var
  Piece: TPieceObject;
  Source: TPatternSource;
  Material: TPatternMaterial;
  Entry: TDrapeItem;
  Attached: TJSONArray;
  Vertex: integer;
  Wrap: TZoneWrap;
  Origin: TVec2;
begin
  Entry := Drape.Items[Item];
  Drape.FindPiece(Entry.Piece, Piece);
  Source := Drape.FindSource(Entry.Piece.SourceId);
  Result := TJSONObject.Create;
  Result.Add('name', DrapeObjectName(Drape, Item));
  Result.Add('source', Entry.Piece.SourceId);
  Result.Add('piece', StrToInt(Entry.Piece.PieceKey));
  Result.Add('copy', Entry.Piece.Copy);
  Result.Add('mirrored', CopyIsMirrored(Piece, Entry.Piece.Copy));
  Material := Source.Pattern.MaterialOf(Piece);
  if Assigned(Material) then
  begin
    Result.Add('material', Material.Name);
    if Material.Fabric <> fbNone then
      Result.Add('fabric', FABRIC_NAMES[Ord(Material.Fabric)]);
  end;
  Result.Add('color', MaterialColorText(GarmentBaseColor(Source.Pattern.PieceLook(Piece))));
  Result.Add('vertices', Length(Exported.Meshing.Meshes[Item].Points));
  // A wrapped piece's points are already on the body
  if Drape.ItemWrap(Item, Wrap, Origin) then
  begin
    Result.Add('position', Vec3ToJSON(Vec3(0, 0, 0)));
    Result.Add('rotation', Vec3ToJSON(Vec3(0, 0, 0)));
    Result.Add('wrapped', True);
  end
  else
  begin
    Result.Add('position', Vec3ToJSON(Entry.Placement.Position));
    Result.Add('rotation', Vec3ToJSON(Entry.Placement.Rotation));
  end;
  // A direction in the piece's frame, as its points are, so the script can
  // turn it with the piece
  Result.Add('grain', Vec3ToJSON(PieceFramePoint(FitGrain(Piece), Vec2(0, 0), CopyIsMirrored(Piece, Entry.Piece.Copy))));
  if Length(Exported.Meshing.Attached[Item]) > 0 then
  begin
    Attached := TJSONArray.Create;
    Result.Add('attached', Attached);
    for Vertex in Exported.Meshing.Attached[Item] do
      Attached.Add(Vertex);
  end;
  if Entry.Frozen then
    Result.Add('frozen', True);
  if Entry.Strengthen <> DEFAULT_STRENGTHEN then
    Result.Add('strengthen', JSONFloat(Entry.Strengthen));
end;

function SceneSeams(Drape: TDrape; const Exported: TDrapeExport): TJSONArray;
type
  TSeamIndex = specialize TDictionary<string, TJSONArray>;
var
  ObjectOf: TMeshIndexArray;
  Seams: TSeamIndex;
  Pair: TDrapeSeamPair;
  SeamKey: string;
  Pairs: TJSONArray;
  Seam: TJSONObject;
  Sewn: TJSONObject;
  Found: TEvalNode;
begin
  ObjectOf := ObjectIndexes(Drape, Exported);
  Result := TJSONArray.Create;
  Seams := TSeamIndex.Create;
  try
    for Pair in Exported.Meshing.Pairs do
    begin
      if (ObjectOf[Pair.FirstItem] < 0) or (ObjectOf[Pair.SecondItem] < 0) then
        Continue;
      SeamKey := Format('%d:%s', [Pair.SourceId, Pair.SeamKey]);
      if not Seams.TryGetValue(SeamKey, Pairs) then
      begin
        Seam := TJSONObject.Create;
        Result.Add(Seam);
        Seam.Add('source', Pair.SourceId);
        Seam.Add('seam', StrToInt(Pair.SeamKey));
        Found := Drape.FindSource(Pair.SourceId).Pattern.FindNode(Pair.SeamKey);
        if Found is TSeamObject then
          Seam.Add('name', TSeamObject(Found).DisplayName);
        Pairs := TJSONArray.Create;
        Seam.Add('pairs', Pairs);
        Seams.Add(SeamKey, Pairs);
      end;
      Sewn := TJSONObject.Create;
      Pairs.Add(Sewn);
      Sewn.Add('first', ObjectOf[Pair.FirstItem]);
      Sewn.Add('firstVertex', Pair.FirstVertex);
      Sewn.Add('second', ObjectOf[Pair.SecondItem]);
      Sewn.Add('secondVertex', Pair.SecondVertex);
    end;
  finally
    FreeAndNil(Seams);
  end;
end;

// The scene's text, with Hash unless it is ''
function SceneText(Drape: TDrape; const Exported: TDrapeExport; const PiecesFile, BodyFile: string; Spacing: double;
  const Hash: string): string;
var
  Root: TJSONObject;
  Objects: TJSONArray;
  Item: integer;
begin
  Root := TJSONObject.Create;
  try
    Root.Add('format', BLENDER_FORMAT);
    Root.Add('version', BLENDER_VERSION);
    Root.Add('units', 'mm');
    Root.Add('name', Drape.Name);
    Root.Add('pieces', PiecesFile);
    if Exported.HasBody then
      Root.Add('body', BodyFile);
    Root.Add('spacing', JSONFloat(Spacing));
    if Hash <> '' then
      Root.Add('hash', Hash);
    Objects := TJSONArray.Create;
    Root.Add('objects', Objects);
    for Item in Exported.ObjectItems do
      Objects.Add(SceneObject(Drape, Exported, Item));
    Root.Add('seams', SceneSeams(Drape, Exported));
    Result := JSONToText(Root);
  finally
    FreeAndNil(Root);
  end;
end;

function DrapeExportHash(const SceneText, PiecesText, BodyText: string): string;
begin
  // Each text ends at a zero, so no two sets of texts run together the same
  Result := SHA1Print(SHA1String(SceneText + #0 + PiecesText + #0 + BodyText + #0));
end;

// The meshes' texts and the scene's, with the hash of all three
procedure ExportTexts(Drape: TDrape; const Exported: TDrapeExport; const PiecesFile, BodyFile: string; Spacing: double;
  out Scene, Pieces, Body: string);
begin
  Pieces := DrapePiecesOBJ(Drape, Exported);
  if Exported.HasBody then
    Body := BodyOBJ(Exported.Body)
  else
    Body := '';
  Scene := SceneText(Drape, Exported, PiecesFile, BodyFile, Spacing,
    DrapeExportHash(SceneText(Drape, Exported, PiecesFile, BodyFile, Spacing, ''), Pieces, Body));
end;

function DrapeSceneText(Drape: TDrape; const Exported: TDrapeExport; const PiecesFile, BodyFile: string; Spacing: double): string;
var
  Pieces, Body: string;
begin
  ExportTexts(Drape, Exported, PiecesFile, BodyFile, Spacing, Result, Pieces, Body);
end;

function ObjVertex(const Point: TVec3): string;
begin
  Result := 'v ' + ObjNumber(Point.X, OBJ_DECIMALS) + ' ' + ObjNumber(Point.Y, OBJ_DECIMALS) + ' ' + ObjNumber(Point.Z, OBJ_DECIMALS);
end;

function DrapePiecesOBJ(Drape: TDrape; const Exported: TDrapeExport): string;
var
  Lines: TStringBuilder;
  Item, Index, Base, First, Third: integer;
  Piece: TPieceObject;
  Mesh: TFlatMesh;
  Anchor: TVec2;
  Mirrored: boolean;
  Frame: TVec3Array;
  Triangle: TMeshTriangle;
  Wrapped: boolean;
  Wrap: TZoneWrap;
  Origin: TVec2;
begin
  Lines := TStringBuilder.Create;
  try
    Lines.Append(OBJ_HEADER).Append(#10);
    Lines.Append('# Each piece in its own frame, its placement in the scene file, or curved round the body when wrapped').Append(#10);
    // OBJ counts vertices from 1 across the whole file
    Base := 1;
    for Item in Exported.ObjectItems do
    begin
      Drape.FindPiece(Drape.Items[Item].Piece, Piece);
      Mesh := Exported.Meshing.Meshes[Item];
      Anchor := PieceAnchor(Piece);
      Mirrored := CopyIsMirrored(Piece, Drape.Items[Item].Piece.Copy);
      Wrapped := Drape.ItemWrap(Item, Wrap, Origin);
      Lines.Append('o ').Append(DrapeObjectName(Drape, Item)).Append(#10);
      Frame := nil;
      SetLength(Frame, Length(Mesh.Points));
      for Index := 0 to High(Mesh.Points) do
      begin
        Frame[Index] := PieceFramePoint(Mesh.Points[Index], Anchor, Mirrored);
        if Wrapped then
          Lines.Append(ObjVertex(WrapPoint(Wrap, PieceFramePoint(Mesh.Points[Index], Origin, Mirrored)))).Append(#10)
        else
          Lines.Append(ObjVertex(Frame[Index])).Append(#10);
      end;
      // The flat piece's frame, wrapped or not, seen from the right side of
      // the fabric, as it would be worn
      for Index := 0 to High(Frame) do
        Lines.Append('vt ').Append(ObjNumber(Frame[Index].X * UV_PER_MM, UV_DECIMALS)).Append(' ').Append(
          ObjNumber(Frame[Index].Z * UV_PER_MM, UV_DECIMALS)).Append(#10);
      for Triangle in Mesh.Triangles do
      begin
        First := Triangle.First;
        Third := Triangle.Third;
        // The right side faces -Y in the piece's frame: anticlockwise seen from there
        if Cross3(Frame[Triangle.Second] - Frame[First], Frame[Third] - Frame[First]).Y > 0 then
        begin
          First := Triangle.Third;
          Third := Triangle.First;
        end;
        Lines.Append(Format('f %0:d/%0:d %1:d/%1:d %2:d/%2:d', [Base + First, Base + Triangle.Second, Base + Third])).Append(#10);
      end;
      Inc(Base, Length(Mesh.Points));
    end;
    Result := Lines.ToString;
  finally
    FreeAndNil(Lines);
  end;
end;

function BodyOBJ(const Mesh: TBodyMesh): string;
var
  Lines: TStringBuilder;
  Point: TVec3;
  Triangle: TBodyTriangle;
begin
  Lines := TStringBuilder.Create;
  try
    Lines.Append(OBJ_HEADER).Append(#10);
    Lines.Append('o body').Append(#10);
    for Point in Mesh.Vertices do
      Lines.Append(ObjVertex(Point)).Append(#10);
    for Triangle in Mesh.Triangles do
      Lines.Append(Format('f %d %d %d', [Triangle.First + 1, Triangle.Second + 1, Triangle.Third + 1])).Append(#10);
    Result := Lines.ToString;
  finally
    FreeAndNil(Lines);
  end;
end;

function ExportDrape(Drape: TDrape; const SceneFile: string; Spacing: double; const ScriptSource: string; out Problems: TDrapeProblemArray;
  out ErrorMessage: string): boolean;
var
  Files: TDrapeExportFiles;
  Exported: TDrapeExport;
  Script, Scene, Pieces, Body: string;
  Problem: TDrapeProblem;
begin
  Files := DrapeExportFiles(SceneFile);
  Exported := BuildDrapeExport(Drape, Spacing);
  Problems := Exported.Problems;
  ErrorMessage := '';
  ExportTexts(Drape, Exported, ExtractFileName(Files.Pieces), ExtractFileName(Files.Body), Spacing, Scene, Pieces, Body);
  Result := WriteTextFile(Files.Pieces, Pieces, ErrorMessage) and (not Exported.HasBody or WriteTextFile(Files.Body, Body, ErrorMessage)) and
    WriteTextFile(Files.Scene, Scene, ErrorMessage);
  if not Result then
    Exit;
  if (ScriptSource = '') or not FileExists(ScriptSource) then
  begin
    Problem.Text := Format(rsDrapeExportNoScript, [ExtractFileName(Files.Script)]);
    Problem.Item := -1;
    Insert(Problem, Problems, Length(Problems));
  end
  else
    Result := ReadTextFile(ScriptSource, Script, ErrorMessage) and WriteTextFile(Files.Script, Script, ErrorMessage);
end;

// The spacing the scene at SceneFile was meshed at
function SceneSpacing(const SceneFile: string; out Spacing: double; out ErrorMessage: string): boolean;
var
  Text, FormatName: string;
  Root: TJSONObject;
begin
  Spacing := DEFAULT_MESH_SPACING;
  Result := ReadTextFile(SceneFile, Text, ErrorMessage) and ParseJSONObject(Text, Root, ErrorMessage);
  if not Result then
    Exit;
  try
    Result := GetJSONString(Root, 'format', FormatName) and (FormatName = BLENDER_FORMAT) and
      GetJSONNumber(Root, 'spacing', Spacing) and (Spacing > 0);
    if not Result then
      ErrorMessage := Format(rsDrapeFitBadScene, [SceneFile]);
  finally
    FreeAndNil(Root);
  end;
end;

function DrapeFitReport(Drape: TDrape; const SceneFile: string; out Report: TDrapeFitReport; out ErrorMessage: string): boolean;
var
  Files: TDrapeExportFiles;
  Spacing: double;
  Exported: TDrapeExport;
  Pieces, Body, Hash: string;
  FitPieces: TFitPieceArray;
  Draped: TDrapeResult;
  Surface: TBodySurface;
  Fits: TCopyFitArray;
  Index, Item: integer;
  Piece: TPieceObject;
begin
  Report := Default(TDrapeFitReport);
  ErrorMessage := '';
  Files := DrapeExportFiles(SceneFile);
  if not FileExists(Files.Scene) then
  begin
    ErrorMessage := Format(rsDrapeFitNoExport, [Files.Scene]);
    Exit(False);
  end;
  if not FileExists(Files.Draped) then
  begin
    ErrorMessage := Format(rsDrapeFitNoResult, [Files.Scene]);
    Exit(False);
  end;
  if not SceneSpacing(Files.Scene, Spacing, ErrorMessage) or not LoadDrapeResult(Files.Draped, Draped, ErrorMessage) then
    Exit(False);
  Exported := BuildDrapeExport(Drape, Spacing);
  Pieces := DrapePiecesOBJ(Drape, Exported);
  Body := '';
  if Exported.HasBody then
    Body := BodyOBJ(Exported.Body);
  // As ExportTexts works it out for the files written
  Hash := DrapeExportHash(SceneText(Drape, Exported, ExtractFileName(Files.Pieces), ExtractFileName(Files.Body), Spacing, ''),
    Pieces, Body);
  FitPieces := nil;
  SetLength(FitPieces, Length(Exported.ObjectItems));
  for Index := 0 to High(Exported.ObjectItems) do
  begin
    Item := Exported.ObjectItems[Index];
    Drape.FindPiece(Drape.Items[Item].Piece, Piece);
    FitPieces[Index].Mesh := Exported.Meshing.Meshes[Item];
    FitPieces[Index].Grain := FitGrain(Piece);
  end;
  Surface := nil;
  if Exported.HasBody then
    Surface := TBodySurface.Create(Exported.Body);
  try
    Result := ComputeDrapeFit(FitPieces, Draped, Hash, Surface, Fits, ErrorMessage);
  finally
    FreeAndNil(Surface);
  end;
  if not Result then
    Exit;
  Report.Frame := Draped.Frame;
  Report.HasBody := Exported.HasBody;
  SetLength(Report.Copies, Length(Exported.ObjectItems));
  for Index := 0 to High(Exported.ObjectItems) do
  begin
    Item := Exported.ObjectItems[Index];
    Drape.FindPiece(Drape.Items[Item].Piece, Piece);
    Report.Copies[Index].Name := DrapeObjectName(Drape, Item);
    Report.Copies[Index].Item := Item;
    Report.Copies[Index].Mesh := FitPieces[Index].Mesh;
    Report.Copies[Index].Fit := Fits[Index];
    Report.Copies[Index].Summary := SummarizeCopyFit(Drape.FindSource(Drape.Items[Item].Piece.SourceId).Pattern, Piece,
      FitPieces[Index], Fits[Index]);
  end;
end;

function PatternDrapeFile(const PatternFile: string): string;
begin
  Result := ChangeFileExt(PatternFile, DRAPE_EXTENSION);
end;

function PatternFitMap(const PatternFile: string; out Map: TFitMap; out ErrorMessage: string): boolean;
var
  Drape: TDrape;
  DrapeFile: string;
  Report: TDrapeFitReport;
  Copy: TDrapeFitCopy;
  Source: TPatternSource;
  Piece: TPieceObject;
  Worst: array of double;
  Index, Found: integer;
begin
  Map := Default(TFitMap);
  ErrorMessage := '';
  DrapeFile := PatternDrapeFile(PatternFile);
  if not FileExists(DrapeFile) then
  begin
    ErrorMessage := Format(rsFitMapNoDrape, [ExtractFileName(DrapeFile)]);
    Exit(False);
  end;
  Drape := TDrape.Create;
  try
    Result := Drape.LoadFromFile(DrapeFile, ErrorMessage);
    if not Result then
      Exit;
    Drape.LoadSources;
    Result := DrapeFitReport(Drape, DrapeExportTarget(DrapeFile), Report, ErrorMessage);
    if not Result then
      Exit;
    Map.Frame := Report.Frame;
    Map.HasBody := Report.HasBody;
    Worst := nil;
    for Copy in Report.Copies do
    begin
      Source := Drape.FindSource(Drape.Items[Copy.Item].Piece.SourceId);
      if not Assigned(Source) or not SameFileName(ExpandFileName(Source.PatternPath), ExpandFileName(PatternFile)) or not
        Drape.FindPiece(Drape.Items[Copy.Item].Piece, Piece) then
        Continue;
      Found := -1;
      for Index := 0 to High(Map.Pieces) do
        if Map.Pieces[Index].PieceKey = Piece.Key then
          Found := Index;
      if Found < 0 then
      begin
        Found := Length(Map.Pieces);
        SetLength(Map.Pieces, Found + 1);
        SetLength(Worst, Found + 1);
        Worst[Found] := -1;
      end;
      if Copy.Summary.Stretch95 > Worst[Found] then
      begin
        Worst[Found] := Copy.Summary.Stretch95;
        Map.Pieces[Found] := CopyFitMap(Piece, Drape.Items[Copy.Item].Piece.Copy, Copy.Name, Copy.Mesh, Copy.Fit);
      end;
    end;
  finally
    FreeAndNil(Drape);
  end;
end;

const
  PERCENT_PER_STRETCH = 100;
  FIT_PLACE_KIND_NAMES: array[TFitPlaceKind] of string = ('', 'seam', 'edge');

// One decimal, with a point whatever the locale
function OneDecimal(Value: double): string;
var
  Settings: TFormatSettings;
begin
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Result := FormatFloat('0.0', Value, Settings);
end;

function StrainPercent(Stretch: double): double;
begin
  Result := (Stretch - 1) * PERCENT_PER_STRETCH;
end;

function NearText(const Place: TFitPlace): string;
begin
  case Place.Kind of
    fpSeam: Result := Format(rsDrapeFitNearSeam, [Place.Name, OneDecimal(Place.Distance)]);
    fpEdge: Result := Format(rsDrapeFitNearEdge, [Place.Name, OneDecimal(Place.Distance)]);
    else
      Result := '';
  end;
end;

function NearJSON(const Place: TFitPlace): TJSONObject;
begin
  Result := TJSONObject.Create(['kind', FIT_PLACE_KIND_NAMES[Place.Kind], 'name', Place.Name, 'distance',
    JSONFloat(Place.Distance)]);
end;

function DrapeFitFrameText(const Report: TDrapeFitReport): string;
begin
  Result := Format(rsDrapeFitFrame, [Report.Frame]);
end;

function DrapeFitCopyLines(const Copy: TDrapeFitCopy): TStringArray;
begin
  Result := nil;
  Insert(Format(rsDrapeFitStretch, [OneDecimal(StrainPercent(Copy.Summary.Stretch95)),
    OneDecimal(StrainPercent(Copy.Summary.MostStretch)), NearText(Copy.Summary.MostStretchNear)]), Result, Length(Result));
  if Copy.Summary.HasEase then
    Insert(Format(rsDrapeFitEase, [OneDecimal(Copy.Summary.LeastEase), NearText(Copy.Summary.LeastEaseNear)]), Result,
      Length(Result));
end;

function DrapeFitJSON(const Report: TDrapeFitReport): TJSONObject;
var
  Copy: TDrapeFitCopy;
  Entry: TJSONObject;
  Copies: TJSONArray;
begin
  Copies := TJSONArray.Create;
  Result := TJSONObject.Create(['frame', Report.Frame, 'body', Report.HasBody, 'copies', Copies]);
  for Copy in Report.Copies do
  begin
    Entry := TJSONObject.Create(['name', Copy.Name, 'index', Copy.Item, 'stretch95', JSONFloat(StrainPercent(Copy.Summary.Stretch95)),
      'mostStretch', JSONFloat(StrainPercent(Copy.Summary.MostStretch))]);
    Copies.Add(Entry);
    if Copy.Summary.MostStretchNear.Kind <> fpNone then
      Entry.Add('mostStretchNear', NearJSON(Copy.Summary.MostStretchNear));
    if Copy.Summary.HasEase then
    begin
      Entry.Add('leastEase', JSONFloat(Copy.Summary.LeastEase));
      if Copy.Summary.LeastEaseNear.Kind <> fpNone then
        Entry.Add('leastEaseNear', NearJSON(Copy.Summary.LeastEaseNear));
    end;
  end;
end;

end.
