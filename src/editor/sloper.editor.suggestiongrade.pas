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

// The grade check of formula suggestions (issue #26): with a size table, what
// each suggestion comes to at every size, and the shape its object would
// have at the smallest and largest sizes, so a formula that matches only by
// coincidence at the size shown is easy to spot. It works on copies of the
// pattern, one for each size, so the pattern itself is never changed. Kept
// free of the LCL so it can be unit-tested.
unit Sloper.Editor.SuggestionGrade;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Generics.Collections, Sloper.Core.Geometry, Sloper.Core.Evaluator, Sloper.Core.Pattern, Sloper.Core.SizedPatterns, Sloper.Core.Units,
  Sloper.Editor.Suggestion;

type
  TPolylineArray = array of TVec2Array;

  // What the field's object would look like at one size: the outlines of the
  // pieces that use it, or else the edges that do, and the point itself
  TGradeGhost = record
    Lines: TPolylineArray;
    HasPoint: boolean;
    Point: TVec2;
  end;
  TGradeGhostArray = array of TGradeGhost;

  TSizeValues = array of double;

  TGradeCheck = class
  private
    // The pattern at every size, or nil when there is nothing to check
    FSized: TSizedPatterns;
    FNodeKey, FFieldName, FOriginal: string;
    FKind: TSuggestionKind;
    FCache: specialize TDictionary<string, TSizeValues>;
    function GetSizeCount: integer;
    function GetSize(Index: integer): string;
    function GhostAt(SizeIndex: integer; const FormulaText: string): TGradeGhost;
  public
    // Nothing to check unless the pattern's measurements are a table of
    // more than one size
    constructor Create(Pattern: TPattern; Node: TEvalNode; const FieldName: string);
    destructor Destroy; override;
    // What the formula comes to at each size, in the table's order, as the
    // field takes it (mm, degrees or a ratio); NaN where it cannot be worked out
    function Values(const FormulaText: string): TSizeValues;
    // The object with FormulaText in the field, at the first and last sizes of
    // the table, which are taken to be the smallest and largest
    function Ghosts(const FormulaText: string): TGradeGhostArray;
    // False when there is only one size
    function Available: boolean;
    property SizeCount: integer read GetSizeCount;
    property Sizes[Index: integer]: string read GetSize;
  end;

// "34: 158, 36: 162.5 ..." for a row's tooltip
function SizeValuesText(Grade: TGradeCheck; const Values: TSizeValues; Kind: TSuggestionKind; Units: TMeasureUnit): string;
// "158–174": the first and last sizes' values, or '' when either is missing
function SizeRangeText(const Values: TSizeValues; Kind: TSuggestionKind; Units: TMeasureUnit): string;

resourcestring
  // A size and what a formula comes to at it
  rsGradeSizeValue = '%s: %s';
  rsGradeNoValue = '-';
  // The first and last sizes' values
  rsGradeRange = '%s–%s';

implementation

uses
  Math, Sloper.Core.EvalTypes, Sloper.Core.Draft, Sloper.Core.Piece;

const
  // How closely an edge's ghost follows a curve, in mm
  GHOST_FLATNESS = 0.5;

constructor TGradeCheck.Create(Pattern: TPattern; Node: TEvalNode; const FieldName: string);
var
  TableSizes: TStringArray;
begin
  inherited Create;
  FCache := specialize TDictionary<string, TSizeValues>.Create;
  FNodeKey := Node.Key;
  FFieldName := FieldName;
  FKind := SuggestionKind(Node, FieldName);
  TableSizes := PatternSizes(Pattern);
  if Length(TableSizes) < 2 then
    Exit;
  FOriginal := Pattern.FormulaText(Node, FieldName);
  FSized := TSizedPatterns.Create(Pattern, TableSizes);
  // A copy that cannot be made leaves nothing to check
  if not FSized.Complete then
    FreeAndNil(FSized);
end;

destructor TGradeCheck.Destroy;
begin
  FreeAndNil(FSized);
  FreeAndNil(FCache);
  inherited Destroy;
end;

function TGradeCheck.Available: boolean;
begin
  Result := Assigned(FSized);
end;

function TGradeCheck.GetSizeCount: integer;
begin
  Result := 0;
  if Assigned(FSized) then
    Result := FSized.Count;
end;

function TGradeCheck.GetSize(Index: integer): string;
begin
  Result := FSized[Index].Size;
end;

// A candidate never reads the field's object, so its values do not change
// while the field does, and are kept
function TGradeCheck.Values(const FormulaText: string): TSizeValues;
var
  Index: integer;
  Value: double;
begin
  if FCache.TryGetValue(FormulaText, Result) then
    Exit;
  Result := nil;
  SetLength(Result, SizeCount);
  for Index := 0 to High(Result) do
    if FSized[Index].Pattern.EvaluateText(FormulaText, Value) and not IsNan(Value) and not IsInfinite(Value) then
    begin
      if FKind = skLength then
        Value := Value * MILLIMETRES_PER_UNIT[FSized[Index].Pattern.Units];
      Result[Index] := Value;
    end
    else
      Result[Index] := NaN;
  FCache.Add(FormulaText, Result);
end;

// A piece's seam line does not repeat its first point
function ClosedOutline(const Outline: TVec2Array): TVec2Array;
begin
  Result := Copy(Outline);
  Insert(Outline[0], Result, Length(Result));
end;

// The copy is put back afterwards, so it stays as the pattern is
function TGradeCheck.GhostAt(SizeIndex: integer; const FormulaText: string): TGradeGhost;
var
  Copied: TPattern;
  Node: TEvalNode;
  Index: integer;
  Other: TDraftObject;
  UsedByPiece: boolean;
begin
  Result := Default(TGradeGhost);
  Copied := FSized[SizeIndex].Pattern;
  Node := Copied.FindNode(FNodeKey);
  if not Assigned(Node) or not Copied.SetFormula(Node, FFieldName, FormulaText) then
    Exit;
  try
    Copied.Evaluate;
    if (Node is TPointObject) and (Node.State = esValid) then
    begin
      Result.HasPoint := True;
      Result.Point := TPointObject(Node).Position;
    end;
    UsedByPiece := False;
    for Index := 0 to Copied.ObjectCount - 1 do
    begin
      Other := Copied.Objects[Index];
      if (Other is TPieceObject) and (Other.State = esValid) and Copied.Reaches(Other, Node) and (Length(TPieceObject(Other).Outline) > 0) then
      begin
        UsedByPiece := True;
        Insert(ClosedOutline(TPieceObject(Other).Outline), Result.Lines, Length(Result.Lines));
      end;
    end;
    if UsedByPiece then
      Exit;
    for Index := 0 to Copied.ObjectCount - 1 do
    begin
      Other := Copied.Objects[Index];
      if (Other is TEdgeObject) and (Other.State = esValid) and ((Other = Node) or Copied.Reaches(Other, Node)) then
        Insert(TEdgeObject(Other).Flatten(GHOST_FLATNESS), Result.Lines, Length(Result.Lines));
    end;
  finally
    Copied.SetFormula(Node, FFieldName, FOriginal);
    Copied.Evaluate;
  end;
end;

function TGradeCheck.Ghosts(const FormulaText: string): TGradeGhostArray;
begin
  Result := nil;
  if not Available then
    Exit;
  Result := [GhostAt(0, FormulaText), GhostAt(SizeCount - 1, FormulaText)];
end;

function ValueText(Value: double; Kind: TSuggestionKind; Units: TMeasureUnit): string;
begin
  if IsNan(Value) then
    Result := rsGradeNoValue
  else
    Result := SuggestionValueText(Value, Kind, Units);
end;

function SizeValuesText(Grade: TGradeCheck; const Values: TSizeValues; Kind: TSuggestionKind; Units: TMeasureUnit): string;
var
  Index: integer;
begin
  Result := '';
  for Index := 0 to Min(High(Values), Grade.SizeCount - 1) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Format(rsGradeSizeValue, [Grade.Sizes[Index], ValueText(Values[Index], Kind, Units)]);
  end;
end;

function SizeRangeText(const Values: TSizeValues; Kind: TSuggestionKind; Units: TMeasureUnit): string;
begin
  Result := '';
  if (Length(Values) < 2) or IsNan(Values[0]) or IsNan(Values[High(Values)]) then
    Exit;
  Result := Format(rsGradeRange, [ValueText(Values[0], Kind, Units), ValueText(Values[High(Values)], Kind, Units)]);
end;

end.
