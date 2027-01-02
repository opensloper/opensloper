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


// A pattern at several sizes of its size table (issue #625): a copy for each,
// with its own measurements, evaluated at that size, and where each size's
// piece goes so the sizes line up over each other. The pattern they are made
// from is never changed.
unit Sloper.Core.SizedPatterns;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Generics.Collections, Sloper.Core.Geometry, Sloper.Core.Measurements, Sloper.Core.Pattern;

type
  // The pattern at one size
  TSizedPattern = class
  private
    FSize, FProblem: string;
    FPattern: TPattern;
    FMeasurements: TMeasurementSet;
    procedure Load(Source: TPattern; const PatternText, SetText: string);
  public
    destructor Destroy; override;
    property Size: string read FSize;
    // nil when Problem says why there is none
    property Pattern: TPattern read FPattern;
    property Problem: string read FProblem;
  end;

  TSizedPatterns = class
  private
    FItems: specialize TObjectList<TSizedPattern>;
    function GetCount: integer;
    function GetItem(Index: integer): TSizedPattern;
  public
    // In the order of Sizes. They are as Pattern is now: make them again
    // when it or its measurements change.
    constructor Create(Pattern: TPattern; const Sizes: array of string);
    destructor Destroy; override;
    // Whether every size could be made
    function Complete: boolean;
    property Count: integer read GetCount;
    property Items[Index: integer]: TSizedPattern read GetItem; default;
  end;

  TSizeAlignment = (
    saAligned,
    // The piece fails at one of the sizes, so there is nothing to line up
    saNoPiece,
    // The fold runs another way at this size, so moving it cannot bring the
    // two fold lines together
    saFoldTurned
    );

// Every size of the pattern's size table, in its order; none without one
function PatternSizes(Pattern: TPattern): TStringArray;
// How far to move the piece as it is in Sized so it lines up with the one in
// Main: nowhere, as drafted; or so its align point falls where it is in Main.
// A piece on a fold moves so the fold lines coincide, and only along them for
// its align point. Offset is zero unless they are aligned.
function AlignSizedPiece(Main, Sized: TPattern; const PieceKey: string; out Offset: TVec2): TSizeAlignment;

resourcestring
  rsSizedNoSize = 'The size table has no size "%s"';

implementation

uses
  Sloper.Core.Draft, Sloper.Core.EvalTypes, Sloper.Core.Evaluator, Sloper.Core.PatternFile, Sloper.Core.Piece;

const
  // How far apart, in mm, the ends of two fold lines may be once one is moved
  // onto the other
  FOLD_TOLERANCE = 0.1;

  { TSizedPattern }

// The pattern reads its set, so it goes first
destructor TSizedPattern.Destroy;
begin
  FreeAndNil(FPattern);
  FreeAndNil(FMeasurements);
  inherited Destroy;
end;

procedure TSizedPattern.Load(Source: TPattern; const PatternText, SetText: string);
begin
  FMeasurements := TMeasurementSet.Create;
  if not FMeasurements.LoadFromText(SetText, FProblem) then
    Exit;
  if not FMeasurements.SelectSize(FSize) then
  begin
    FProblem := Format(rsSizedNoSize, [FSize]);
    Exit;
  end;
  FPattern := TPattern.Create;
  if not LoadPatternFromText(FPattern, PatternText, FProblem) then
  begin
    FreeAndNil(FPattern);
    Exit;
  end;
  // Loading may have something to say of a pattern it could load
  FProblem := '';
  FPattern.Measurements := FMeasurements;
  FPattern.MeasurementScale := Source.MeasurementScale;
  FPattern.Evaluate;
end;

{ TSizedPatterns }

constructor TSizedPatterns.Create(Pattern: TPattern; const Sizes: array of string);
var
  PatternText, SetText, Size: string;
  Item: TSizedPattern;
begin
  inherited Create;
  FItems := specialize TObjectList<TSizedPattern>.Create(True);
  PatternText := SavePatternToText(Pattern);
  if Assigned(Pattern.Measurements) then
    SetText := Pattern.Measurements.SaveToText;
  for Size in Sizes do
  begin
    Item := TSizedPattern.Create;
    FItems.Add(Item);
    Item.FSize := Size;
    if Assigned(Pattern.Measurements) then
      Item.Load(Pattern, PatternText, SetText)
    else
      Item.FProblem := Format(rsSizedNoSize, [Size]);
  end;
end;

destructor TSizedPatterns.Destroy;
begin
  FreeAndNil(FItems);
  inherited Destroy;
end;

function TSizedPatterns.GetCount: integer;
begin
  Result := FItems.Count;
end;

function TSizedPatterns.GetItem(Index: integer): TSizedPattern;
begin
  Result := FItems[Index];
end;

function TSizedPatterns.Complete: boolean;
var
  Item: TSizedPattern;
begin
  for Item in FItems do
    if not Assigned(Item.Pattern) then
      Exit(False);
  Result := True;
end;

function PatternSizes(Pattern: TPattern): TStringArray;
var
  Index: integer;
begin
  Result := nil;
  if not Assigned(Pattern.Measurements) then
    Exit;
  SetLength(Result, Pattern.Measurements.SizeCount);
  for Index := 0 to High(Result) do
    Result[Index] := Pattern.Measurements.Sizes[Index];
end;

// The piece, when it works at this size
function ValidPiece(Pattern: TPattern; const PieceKey: string): TPieceObject;
var
  Node: TEvalNode;
begin
  Result := nil;
  Node := Pattern.FindNode(PieceKey);
  if (Node is TPieceObject) and (Node.State = esValid) then
    Result := TPieceObject(Node);
end;

// A valid piece's inputs are valid, its align point with them
function AlignPosition(Pattern: TPattern; Piece: TPieceObject): TVec2;
begin
  Result := TPointObject(Pattern.FindNode(Piece.AlignPointKey)).Position;
end;

function AlignSizedPiece(Main, Sized: TPattern; const PieceKey: string; out Offset: TVec2): TSizeAlignment;
var
  MainPiece, SizedPiece: TPieceObject;
  Along, Across: TVec2;
begin
  Offset := Vec2(0, 0);
  MainPiece := ValidPiece(Main, PieceKey);
  SizedPiece := ValidPiece(Sized, PieceKey);
  if not Assigned(MainPiece) or not Assigned(SizedPiece) then
    Exit(saNoPiece);
  Result := saAligned;
  if MainPiece.AlignPointKey <> '' then
    Offset := AlignPosition(Main, MainPiece) - AlignPosition(Sized, SizedPiece);
  if not MainPiece.OnFold then
    Exit;
  Along := PolarPoint(Vec2(0, 0), 1, MainPiece.FoldLine.Angle);
  Across := LeftOf(Along);
  if Abs(Dot(SizedPiece.FoldLine.P2 - SizedPiece.FoldLine.P1, Across)) > FOLD_TOLERANCE then
  begin
    Offset := Vec2(0, 0);
    Exit(saFoldTurned);
  end;
  Offset := Along * Dot(Offset, Along) + Across * Dot(MainPiece.FoldLine.P1 - SizedPiece.FoldLine.P1, Across);
end;

end.
