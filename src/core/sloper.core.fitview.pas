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


unit Sloper.Core.FitView;

{$mode ObjFPC}{$H+}

// A drape's fit, worked out, to look at without its patterns or Blender: the
// draped copies, their meshes as drafted, the stretch and ease on them, and
// the body (#451). The web drape viewer opens it.

interface

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Mesher, Sloper.Core.BodyForm, Sloper.Core.Numeric;

const
  FIT_VIEW_FORMAT = 'fit-view';
  FIT_VIEW_VERSION = 1;
  FIT_VIEW_EXTENSION = '.fitview.json';

type
  TFitViewCopy = record
    Name: string;
    // Its material's colour, #rrggbb
    Color: string;
    // The Fit tab's lines about it
    Summary: TStringArray;
    // Where each vertex ended up in the drape, mm
    Vertices: TVec3Array;
    // Its mesh as drafted: the same vertices flat, and the triangles of both
    Mesh: TFlatMesh;
    // Each triangle's largest and smallest stretch, 1 as drafted
    Largest, Smallest: TDoubleArray;
    // Each vertex's ease in mm; empty without a body
    Ease: TDoubleArray;
  end;

  TFitView = record
    Name: string;
    // The frame of the simulation it is from
    Frame: integer;
    HasBody: boolean;
    Body: TBodyMesh;
    Copies: array of TFitViewCopy;
  end;

// The file's text: number lists on one line each, as a fine mesh has millions
function FitViewToText(const View: TFitView): string;
// Reads a fit view with every check and limit; False with why when it is not one
function ReadFitView(const Text: string; out View: TFitView; out ErrorMessage: string): boolean;
// The fit view a drape's is written to by default: NAME.fitview.json beside it
function DrapeFitViewFile(const DrapeFile: string): string;

resourcestring
  rsFitViewWrongFormat = 'This is not a fit view';
  rsFitViewUnits = 'Units "%s" are not supported; use mm';
  rsFitViewBadCopy = 'Copy %d of the fit view is not a valid mesh';
  rsFitViewBadBody = 'The body of the fit view is not a valid mesh';

implementation

uses
  Math, fpjson, Sloper.Core.JSON, Sloper.Core.FileLimits, Sloper.Core.FileCheck, Sloper.Core.FileVersions,
  Sloper.Core.Materials, Sloper.Core.DrapeFile;

const
  MM_UNITS = 'mm';
  // mm to a hundredth: far finer than a drape is worth
  COORDINATE_DECIMALS = 2;
  // A stretch to a hundredth of a percent
  STRETCH_DECIMALS = 4;
  // Numbers to a vertex, a flat point and a triangle in the lists
  VERTEX_NUMBERS = 3;
  POINT_NUMBERS = 2;
  TRIANGLE_NUMBERS = 3;
  STRETCH_NUMBERS = 2;

function FitViewVersions: TFormatVersions;
begin
  Result.Current := FIT_VIEW_VERSION;
  Result.Steps := [];
end;

function Quoted(const Text: string): string;
begin
  Result := '"' + StringToJSONString(Text) + '"';
end;

procedure AppendNumbers(Text: TStringBuilder; const Name: string; const Values: array of double; Decimals: integer; Last: boolean);
var
  Index: integer;
begin
  Text.Append(Quoted(Name)).Append(': [');
  for Index := 0 to High(Values) do
  begin
    if Index > 0 then
      Text.Append(', ');
    Text.Append(FixedNumberText(Values[Index], Decimals));
  end;
  Text.Append(']');
  if not Last then
    Text.Append(',');
  Text.Append(#10);
end;

function VertexNumbers(const Vertices: TVec3Array): TDoubleArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Vertices) * VERTEX_NUMBERS);
  for Index := 0 to High(Vertices) do
  begin
    Result[Index * VERTEX_NUMBERS] := Vertices[Index].X;
    Result[Index * VERTEX_NUMBERS + 1] := Vertices[Index].Y;
    Result[Index * VERTEX_NUMBERS + 2] := Vertices[Index].Z;
  end;
end;

function PointNumbers(const Points: TVec2Array): TDoubleArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Points) * POINT_NUMBERS);
  for Index := 0 to High(Points) do
  begin
    Result[Index * POINT_NUMBERS] := Points[Index].X;
    Result[Index * POINT_NUMBERS + 1] := Points[Index].Y;
  end;
end;

function MeshTriangleNumbers(const Triangles: TMeshTriangleArray): TDoubleArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Triangles) * TRIANGLE_NUMBERS);
  for Index := 0 to High(Triangles) do
  begin
    Result[Index * TRIANGLE_NUMBERS] := Triangles[Index].First;
    Result[Index * TRIANGLE_NUMBERS + 1] := Triangles[Index].Second;
    Result[Index * TRIANGLE_NUMBERS + 2] := Triangles[Index].Third;
  end;
end;

function BodyTriangleNumbers(const Triangles: TBodyTriangleArray): TDoubleArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Triangles) * TRIANGLE_NUMBERS);
  for Index := 0 to High(Triangles) do
  begin
    Result[Index * TRIANGLE_NUMBERS] := Triangles[Index].First;
    Result[Index * TRIANGLE_NUMBERS + 1] := Triangles[Index].Second;
    Result[Index * TRIANGLE_NUMBERS + 2] := Triangles[Index].Third;
  end;
end;

function StretchNumbers(const Copy: TFitViewCopy): TDoubleArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Copy.Largest) * STRETCH_NUMBERS);
  for Index := 0 to High(Copy.Largest) do
  begin
    Result[Index * STRETCH_NUMBERS] := Copy.Largest[Index];
    Result[Index * STRETCH_NUMBERS + 1] := Copy.Smallest[Index];
  end;
end;

function FitViewToText(const View: TFitView): string;
var
  Text: TStringBuilder;
  Index, Line: integer;
  Copy: TFitViewCopy;
begin
  Text := TStringBuilder.Create;
  try
    Text.Append('{'#10);
    Text.Append('  "format": ').Append(Quoted(FIT_VIEW_FORMAT)).Append(','#10);
    Text.Append('  "version": ').Append(IntToStr(FIT_VIEW_VERSION)).Append(','#10);
    Text.Append('  "units": ').Append(Quoted(MM_UNITS)).Append(','#10);
    Text.Append('  "name": ').Append(Quoted(View.Name)).Append(','#10);
    Text.Append('  "frame": ').Append(IntToStr(View.Frame)).Append(','#10);
    Text.Append('  "copies": [');
    for Index := 0 to High(View.Copies) do
    begin
      Copy := View.Copies[Index];
      if Index > 0 then
        Text.Append(',');
      Text.Append(#10'    {'#10);
      Text.Append('      "name": ').Append(Quoted(Copy.Name)).Append(','#10);
      Text.Append('      "color": ').Append(Quoted(Copy.Color)).Append(','#10);
      Text.Append('      "summary": [');
      for Line := 0 to High(Copy.Summary) do
      begin
        if Line > 0 then
          Text.Append(', ');
        Text.Append(Quoted(Copy.Summary[Line]));
      end;
      Text.Append('],'#10);
      Text.Append('      ');
      AppendNumbers(Text, 'vertices', VertexNumbers(Copy.Vertices), COORDINATE_DECIMALS, False);
      Text.Append('      ');
      AppendNumbers(Text, 'points', PointNumbers(Copy.Mesh.Points), COORDINATE_DECIMALS, False);
      Text.Append('      ');
      AppendNumbers(Text, 'triangles', MeshTriangleNumbers(Copy.Mesh.Triangles), 0, False);
      Text.Append('      ');
      AppendNumbers(Text, 'stretch', StretchNumbers(Copy), STRETCH_DECIMALS, Length(Copy.Ease) = 0);
      if Length(Copy.Ease) > 0 then
      begin
        Text.Append('      ');
        AppendNumbers(Text, 'ease', Copy.Ease, COORDINATE_DECIMALS, True);
      end;
      Text.Append('    }');
    end;
    if Length(View.Copies) > 0 then
      Text.Append(#10'  ');
    Text.Append(']');
    if View.HasBody then
    begin
      Text.Append(','#10'  "body": {'#10'    ');
      AppendNumbers(Text, 'vertices', VertexNumbers(View.Body.Vertices), COORDINATE_DECIMALS, False);
      Text.Append('    ');
      AppendNumbers(Text, 'triangles', BodyTriangleNumbers(View.Body.Triangles), 0, True);
      Text.Append('  }');
    end;
    Text.Append(#10'}'#10);
    Result := Text.ToString;
  finally
    FreeAndNil(Text);
  end;
end;

// A list of numbers, each one a drape may hold; nil when the member is absent
function ReadNumbers(Root: TJSONObject; const Name: string; out Values: TDoubleArray): boolean;
var
  Data: TJSONData;
  Index: integer;
begin
  Values := nil;
  Data := Root.Find(Name);
  if not Assigned(Data) then
    Exit(True);
  if Data.JSONType <> jtArray then
    Exit(False);
  SetLength(Values, Data.Count);
  for Index := 0 to Data.Count - 1 do
  begin
    if Data.Items[Index].JSONType <> jtNumber then
      Exit(False);
    Values[Index] := Data.Items[Index].AsFloat;
    if not ValidDrapeNumber(Values[Index]) then
      Exit(False);
  end;
  Result := True;
end;

function ReadVertices(const Values: TDoubleArray; out Vertices: TVec3Array): boolean;
var
  Index: integer;
begin
  Vertices := nil;
  Result := Length(Values) mod VERTEX_NUMBERS = 0;
  if not Result then
    Exit;
  SetLength(Vertices, Length(Values) div VERTEX_NUMBERS);
  for Index := 0 to High(Vertices) do
    Vertices[Index] := Vec3(Values[Index * VERTEX_NUMBERS], Values[Index * VERTEX_NUMBERS + 1], Values[Index * VERTEX_NUMBERS + 2]);
end;

// A corner: a whole number naming one of Count vertices
function ReadCorner(Value: double; Count: integer; out Corner: integer): boolean;
begin
  Result := (Frac(Value) = 0) and (Value >= 0) and (Value < Count);
  if Result then
    Corner := Round(Value)
  else
    Corner := 0;
end;

function ReadMeshTriangles(const Values: TDoubleArray; Count: integer; out Triangles: TMeshTriangleArray): boolean;
var
  Index: integer;
begin
  Triangles := nil;
  Result := Length(Values) mod TRIANGLE_NUMBERS = 0;
  if not Result then
    Exit;
  SetLength(Triangles, Length(Values) div TRIANGLE_NUMBERS);
  for Index := 0 to High(Triangles) do
    if not ReadCorner(Values[Index * TRIANGLE_NUMBERS], Count, Triangles[Index].First) or not
      ReadCorner(Values[Index * TRIANGLE_NUMBERS + 1], Count, Triangles[Index].Second) or not
      ReadCorner(Values[Index * TRIANGLE_NUMBERS + 2], Count, Triangles[Index].Third) then
      Exit(False);
end;

function ReadBodyTriangles(const Values: TDoubleArray; Count: integer; out Triangles: TBodyTriangleArray): boolean;
var
  Index: integer;
begin
  Triangles := nil;
  Result := Length(Values) mod TRIANGLE_NUMBERS = 0;
  if not Result then
    Exit;
  SetLength(Triangles, Length(Values) div TRIANGLE_NUMBERS);
  for Index := 0 to High(Triangles) do
    if not ReadCorner(Values[Index * TRIANGLE_NUMBERS], Count, Triangles[Index].First) or not
      ReadCorner(Values[Index * TRIANGLE_NUMBERS + 1], Count, Triangles[Index].Second) or not
      ReadCorner(Values[Index * TRIANGLE_NUMBERS + 2], Count, Triangles[Index].Third) then
      Exit(False);
end;

function ReadCopy(Item: TJSONObject; out Copy: TFitViewCopy): boolean;
var
  Values: TDoubleArray;
  Lines: TJSONData;
  Index: integer;
begin
  Copy := Default(TFitViewCopy);
  if not GetJSONString(Item, 'name', Copy.Name) or not GetJSONString(Item, 'color', Copy.Color) or not
    IsMaterialColor(Copy.Color) then
    Exit(False);
  Lines := Item.Find('summary');
  if Assigned(Lines) then
  begin
    if Lines.JSONType <> jtArray then
      Exit(False);
    SetLength(Copy.Summary, Lines.Count);
    for Index := 0 to Lines.Count - 1 do
    begin
      if Lines.Items[Index].JSONType <> jtString then
        Exit(False);
      Copy.Summary[Index] := Lines.Items[Index].AsString;
    end;
  end;
  if not ReadNumbers(Item, 'vertices', Values) or not ReadVertices(Values, Copy.Vertices) then
    Exit(False);
  // The flat points, one for each vertex
  if not ReadNumbers(Item, 'points', Values) or (Length(Values) <> Length(Copy.Vertices) * POINT_NUMBERS) then
    Exit(False);
  SetLength(Copy.Mesh.Points, Length(Copy.Vertices));
  for Index := 0 to High(Copy.Mesh.Points) do
    Copy.Mesh.Points[Index] := Vec2(Values[Index * POINT_NUMBERS], Values[Index * POINT_NUMBERS + 1]);
  if not ReadNumbers(Item, 'triangles', Values) or not ReadMeshTriangles(Values, Length(Copy.Vertices), Copy.Mesh.Triangles) then
    Exit(False);
  // Two stretches for each triangle
  if not ReadNumbers(Item, 'stretch', Values) or (Length(Values) <> Length(Copy.Mesh.Triangles) * STRETCH_NUMBERS) then
    Exit(False);
  SetLength(Copy.Largest, Length(Copy.Mesh.Triangles));
  SetLength(Copy.Smallest, Length(Copy.Mesh.Triangles));
  for Index := 0 to High(Copy.Largest) do
  begin
    Copy.Largest[Index] := Values[Index * STRETCH_NUMBERS];
    Copy.Smallest[Index] := Values[Index * STRETCH_NUMBERS + 1];
  end;
  // An ease for each vertex, or none
  if not ReadNumbers(Item, 'ease', Values) or ((Length(Values) <> 0) and (Length(Values) <> Length(Copy.Vertices))) then
    Exit(False);
  Copy.Ease := Values;
  Result := True;
end;

function ReadBody(Item: TJSONObject; out Body: TBodyMesh): boolean;
var
  Values: TDoubleArray;
begin
  Body := Default(TBodyMesh);
  Result := ReadNumbers(Item, 'vertices', Values) and ReadVertices(Values, Body.Vertices) and
    ReadNumbers(Item, 'triangles', Values) and ReadBodyTriangles(Values, Length(Body.Vertices), Body.Triangles);
end;

function ReadFitView(const Text: string; out View: TFitView; out ErrorMessage: string): boolean;
var
  Root: TJSONObject;
  Data: TJSONData;
  TextValue: string;
  Version, Index: integer;
begin
  View := Default(TFitView);
  ErrorMessage := '';
  if not CheckFileSize(Text, FIT_VIEW_MAX_BYTES, rsLimitFitView, ErrorMessage) or not ParseJSONObject(Text, Root, ErrorMessage) then
    Exit(False);
  Result := False;
  try
    if not GetJSONString(Root, 'format', TextValue) or (TextValue <> FIT_VIEW_FORMAT) or not GetJSONInteger(Root, 'version', Version) then
    begin
      ErrorMessage := rsFitViewWrongFormat;
      Exit;
    end;
    if UpgradeFile(Root, Version, FitViewVersions, ErrorMessage) <> vcCurrent then
      Exit;
    if not CheckFileLimits(Root, FIT_VIEW_FORMAT, ErrorMessage) then
      Exit;
    if not GetJSONString(Root, 'units', TextValue) or (TextValue <> MM_UNITS) then
    begin
      ErrorMessage := Format(rsFitViewUnits, [TextValue]);
      Exit;
    end;
    Data := Root.Find('copies');
    if not GetJSONString(Root, 'name', View.Name) or not GetJSONInteger(Root, 'frame', View.Frame) or not Assigned(Data) or
      (Data.JSONType <> jtArray) then
    begin
      ErrorMessage := rsFitViewWrongFormat;
      Exit;
    end;
    SetLength(View.Copies, Data.Count);
    for Index := 0 to Data.Count - 1 do
      if (Data.Items[Index].JSONType <> jtObject) or not ReadCopy(TJSONObject(Data.Items[Index]), View.Copies[Index]) then
      begin
        ErrorMessage := Format(rsFitViewBadCopy, [Index + 1]);
        Exit;
      end;
    Data := Root.Find('body');
    View.HasBody := Assigned(Data);
    if View.HasBody and ((Data.JSONType <> jtObject) or not ReadBody(TJSONObject(Data), View.Body)) then
    begin
      ErrorMessage := rsFitViewBadBody;
      Exit;
    end;
    Result := True;
  finally
    FreeAndNil(Root);
    if not Result then
      View := Default(TFitView);
  end;
end;

function DrapeFitViewFile(const DrapeFile: string): string;
begin
  Result := ChangeFileExt(DrapeFile, FIT_VIEW_EXTENSION);
end;

end.
