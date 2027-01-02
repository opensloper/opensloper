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

// The outlines a layout places: a piece's cutting line, and its nest, which is
// its cutting lines at several sizes, lined up over each other.
unit Sloper.Output.PieceOutline;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Clipper.Core, Sloper.Core.Geometry, Sloper.Core.OutputProfiles, Sloper.Core.PatternSources, Sloper.Core.Piece;

type
  // A cutting line at one size of a nest
  TSizedOutline = record
    Size: string;
    CutLine: TVec2Array;
    // The piece at that size, and how far it is moved to line up; CutLine is
    // moved already
    Piece: TPieceObject;
    Offset: TVec2;
  end;

  TSizedOutlineArray = array of TSizedOutline;
  TPolylineArray = array of TVec2Array;

// A half piece with its mirror image across the fold, joined into one
// outline; the half as it is when the two enclose nothing
function WholeOutline(const Points: TVec2Array; const Fold: TLine2): TVec2Array;
// What is cut: the piece's cutting line, or its seam line with the profile's
// allowance none, both halves of a fold piece when Whole
function PieceCutLine(Piece: TPieceObject; Whole: boolean; const Profile: TOutputProfile): TVec2Array;
// PieceCutLine at each size of the source's nest, in its order, in the
// coordinates of Piece, which is at the main size. Sizes the piece fails at
// are left out; one that cannot be lined up is as drafted. None for a source
// at a single size.
function NestOutlines(Source: TPatternSource; Piece: TPieceObject; Whole: boolean; const Profile: TOutputProfile): TSizedOutlineArray;
// One outline round them all: their union, or the convex hull when they do
// not all touch
function NestOutline(const CutLines: TPolylineArray): TVec2Array;
// Why the source's other sizes of Piece, which is valid, cannot print with it;
// none for a single size
function NestProblems(Source: TPatternSource; Piece: TPieceObject): TStringArray;
// A half piece's cutting line without its fold edge, as open lines in Runs;
// none when nothing of it lies on Fold. Along, its two ends, is made long
// enough for this fold edge as well.
procedure SplitAtFold(const Points: TVec2Array; const Fold: TLine2; out Runs: TPolylineArray; var Along: TVec2Array);
// The outline as Clipper takes it
function ClipperPaths(const Points: TVec2Array): TPathsD;

resourcestring
  rsNestPieceFails = '%s cannot be printed at size %s: %s';
  rsNestFoldTurned = '%s: its fold runs another way at size %s than at size %s, so the two cannot be nested';

implementation

uses
  Clipper, Sloper.Core.EvalTypes, Sloper.Core.Pattern, Sloper.Core.PatternCheck, Sloper.Core.SizedPatterns;

const
  // Clipper rounds to this many decimals, and a cut line deserves better than 0.01 mm
  OUTLINE_KEPT_DECIMALS = 4;
  // In mm: points this near the fold lie on it
  ON_FOLD = 0.01;

function ClipperPaths(const Points: TVec2Array): TPathsD;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, 1);
  SetLength(Result[0], Length(Points));
  for Index := 0 to High(Points) do
  begin
    Result[0][Index].X := Points[Index].X;
    Result[0][Index].Y := Points[Index].Y;
  end;
end;

function VectorPath(const Path: TPathD): TVec2Array;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Path));
  for Index := 0 to High(Path) do
    Result[Index] := Vec2(Path[Index].X, Path[Index].Y);
end;

function WholeOutline(const Points: TVec2Array; const Fold: TLine2): TVec2Array;
var
  Mirrored: TVec2Array;
  Joined: TPathsD;
  Index, Best: integer;
begin
  Mirrored := nil;
  SetLength(Mirrored, Length(Points));
  for Index := 0 to High(Points) do
    Mirrored[Index] := MirrorPoint(Points[Index], Fold.P1, Fold.P2);
  Joined := Union(ClipperPaths(Points), ClipperPaths(Mirrored), frNonZero, OUTLINE_KEPT_DECIMALS);
  if Length(Joined) = 0 then
    Exit(Copy(Points));
  Best := 0;
  for Index := 1 to High(Joined) do
    if Abs(Area(Joined[Index])) > Abs(Area(Joined[Best])) then
      Best := Index;
  Result := VectorPath(Joined[Best]);
end;

function PieceCutLine(Piece: TPieceObject; Whole: boolean; const Profile: TOutputProfile): TVec2Array;
begin
  Result := Piece.CutLine;
  if Profile.Allowance = apNone then
    Result := Piece.Outline;
  if Whole and Piece.OnFold then
    Result := WholeOutline(Result, Piece.FoldLine);
end;

function NestOutlines(Source: TPatternSource; Piece: TPieceObject; Whole: boolean; const Profile: TOutputProfile): TSizedOutlineArray;
var
  Size: string;
  Pattern: TPattern;
  Outline: TSizedOutline;
  Index: integer;
begin
  Result := nil;
  for Size in Source.NestSizes do
  begin
    Pattern := Source.PatternAt(Size);
    if not Assigned(Pattern) then
      Continue;
    Outline.Size := Size;
    Outline.Piece := TPieceObject(Pattern.FindNode(Piece.Key));
    Outline.Offset := Vec2(0, 0);
    if Outline.Piece <> Piece then
    begin
      if Outline.Piece.State <> esValid then
        Continue;
      AlignSizedPiece(Source.Pattern, Pattern, Piece.Key, Outline.Offset);
    end;
    // A copy, as the piece keeps its own
    Outline.CutLine := Copy(PieceCutLine(Outline.Piece, Whole, Profile));
    for Index := 0 to High(Outline.CutLine) do
      Outline.CutLine[Index] := Outline.CutLine[Index] + Outline.Offset;
    Insert(Outline, Result, Length(Result));
  end;
end;

function NestOutline(const CutLines: TPolylineArray): TVec2Array;
var
  Lines, Joined: TPathsD;
  Path: TPathD;
  Every: TVec2Array;
  Index, Outer: integer;
begin
  if Length(CutLines) = 1 then
    Exit(CutLines[0]);
  Lines := nil;
  SetLength(Lines, Length(CutLines));
  for Index := 0 to High(CutLines) do
  begin
    Lines[Index] := ClipperPaths(CutLines[Index])[0];
    // All one way round, or one would cancel another where they overlap
    if Area(Lines[Index]) < 0 then
      Lines[Index] := ReversePath(Lines[Index]);
  end;
  Joined := Union(Lines, nil, frNonZero, OUTLINE_KEPT_DECIMALS);
  // What runs the other way is a hole between them
  Outer := 0;
  Result := nil;
  for Path in Joined do
    if Area(Path) > 0 then
    begin
      Inc(Outer);
      Result := VectorPath(Path);
    end;
  if Outer = 1 then
    Exit;
  Every := nil;
  for Index := 0 to High(CutLines) do
    Every := Concat(Every, CutLines[Index]);
  Result := ConvexHull(Every);
end;

function NestProblems(Source: TPatternSource; Piece: TPieceObject): TStringArray;
var
  Size: string;
  Pattern: TPattern;
  SizedPiece: TPieceObject;
  Offset: TVec2;
  Text: string;
begin
  Result := nil;
  for Size in Source.NestSizes do
  begin
    Pattern := Source.PatternAt(Size);
    if not Assigned(Pattern) or (Pattern = Source.Pattern) then
      Continue;
    SizedPiece := TPieceObject(Pattern.FindNode(Piece.Key));
    if SizedPiece.State <> esValid then
      Text := Format(rsNestPieceFails, [Piece.DisplayName, Size, FailureText(SizedPiece)])
    else if AlignSizedPiece(Source.Pattern, Pattern, Piece.Key, Offset) = saFoldTurned then
      Text := Format(rsNestFoldTurned, [Piece.DisplayName, Size, Source.Measurements.SizeName])
    else
      Continue;
    Insert(Text, Result, Length(Result));
  end;
end;

procedure SplitAtFold(const Points: TVec2Array; const Fold: TLine2; out Runs: TPolylineArray; var Along: TVec2Array);
var
  Index, Start, Count: integer;
  Run: TVec2Array;

  function OnFold(Place: integer): boolean;
  begin
    Result := Distance(Points[Place mod Count], Fold.ClosestPoint(Points[Place mod Count], True)) < ON_FOLD;
  end;

  // Along runs from the point furthest back to the one furthest on
  procedure Reach(const Point: TVec2);
  var
    Direction: TVec2;
  begin
    if Length(Along) = 0 then
      Along := TVec2Array.Create(Point, Point);
    Direction := Fold.P2 - Fold.P1;
    if Dot(Point - Along[0], Direction) < 0 then
      Along[0] := Point;
    if Dot(Point - Along[1], Direction) > 0 then
      Along[1] := Point;
  end;

begin
  Runs := nil;
  Count := Length(Points);
  // A stretch off the fold that comes after one on it
  Start := 0;
  while (Start < Count) and not (OnFold(Start) and OnFold(Start + Count - 1) and not OnFold(Start + 1)) do
    Inc(Start);
  if Start = Count then
    Exit;
  Run := nil;
  for Index := Start to Start + Count - 1 do
    if OnFold(Index) and OnFold(Index + 1) then
    begin
      Reach(Points[Index mod Count]);
      Reach(Points[(Index + 1) mod Count]);
      if Length(Run) > 0 then
        Insert(Run, Runs, Length(Runs));
      Run := nil;
    end
    else
    begin
      if Length(Run) = 0 then
        Insert(Points[Index mod Count], Run, 0);
      Insert(Points[(Index + 1) mod Count], Run, Length(Run));
    end;
  if Length(Run) > 0 then
    Insert(Run, Runs, Length(Runs));
end;

end.
