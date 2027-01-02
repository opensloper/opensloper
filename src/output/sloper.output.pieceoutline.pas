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
  end;

  TSizedOutlineArray = array of TSizedOutline;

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
function NestOutline(const Nest: TSizedOutlineArray): TVec2Array;
// Why the source's other sizes of Piece, which is valid, cannot print with it;
// none for a single size
function NestProblems(Source: TPatternSource; Piece: TPieceObject): TStringArray;
// The outline as Clipper takes it
function ClipperPaths(const Points: TVec2Array): TPathsD;

resourcestring
  rsNestPieceFails = '%s cannot be printed at size %s: %s';
  rsNestFoldTurned = '%s: its fold runs another way at size %s than at size %s, so the two cannot be nested';

implementation

uses
  Clipper, Sloper.Core.EvalTypes, Sloper.Core.PatternCheck, Sloper.Core.SizedPatterns;

const
  // Clipper rounds to this many decimals, and a cut line deserves better than 0.01 mm
  OUTLINE_KEPT_DECIMALS = 4;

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

// The source's pattern at a size of its nest other than the main one; its
// Pattern is nil when that size could not be read
function OtherSize(Source: TPatternSource; const Size: string): TSizedPattern;
var
  Index: integer;
begin
  for Index := 0 to Source.OtherSizes.Count - 1 do
    if Source.OtherSizes[Index].Size = Size then
      Exit(Source.OtherSizes[Index]);
  Result := nil;
end;

function NestOutlines(Source: TPatternSource; Piece: TPieceObject; Whole: boolean; const Profile: TOutputProfile): TSizedOutlineArray;
var
  Size: string;
  Sized: TSizedPattern;
  Outline: TSizedOutline;
  SizedPiece: TPieceObject;
  Offset: TVec2;
  Index: integer;
begin
  Result := nil;
  for Size in Source.NestSizes do
  begin
    Outline.Size := Size;
    Sized := OtherSize(Source, Size);
    if not Assigned(Sized) then
      Outline.CutLine := PieceCutLine(Piece, Whole, Profile)
    else
    begin
      if not Assigned(Sized.Pattern) then
        Continue;
      SizedPiece := TPieceObject(Sized.Pattern.FindNode(Piece.Key));
      if SizedPiece.State <> esValid then
        Continue;
      AlignSizedPiece(Source.Pattern, Sized.Pattern, Piece.Key, Offset);
      // A copy, as the piece keeps its own
      Outline.CutLine := Copy(PieceCutLine(SizedPiece, Whole, Profile));
      for Index := 0 to High(Outline.CutLine) do
        Outline.CutLine[Index] := Outline.CutLine[Index] + Offset;
    end;
    Insert(Outline, Result, Length(Result));
  end;
end;

function NestOutline(const Nest: TSizedOutlineArray): TVec2Array;
var
  Lines, Joined: TPathsD;
  Path: TPathD;
  Every: TVec2Array;
  Index, Outer: integer;
begin
  if Length(Nest) = 1 then
    Exit(Nest[0].CutLine);
  Lines := nil;
  SetLength(Lines, Length(Nest));
  for Index := 0 to High(Nest) do
  begin
    Lines[Index] := ClipperPaths(Nest[Index].CutLine)[0];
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
  for Index := 0 to High(Nest) do
    Every := Concat(Every, Nest[Index].CutLine);
  Result := ConvexHull(Every);
end;

function NestProblems(Source: TPatternSource; Piece: TPieceObject): TStringArray;
var
  Size: string;
  Sized: TSizedPattern;
  SizedPiece: TPieceObject;
  Offset: TVec2;
  Text: string;
begin
  Result := nil;
  for Size in Source.NestSizes do
  begin
    Sized := OtherSize(Source, Size);
    if not Assigned(Sized) or not Assigned(Sized.Pattern) then
      Continue;
    SizedPiece := TPieceObject(Sized.Pattern.FindNode(Piece.Key));
    if SizedPiece.State <> esValid then
      Text := Format(rsNestPieceFails, [Piece.DisplayName, Size, FailureText(SizedPiece)])
    else if AlignSizedPiece(Source.Pattern, Sized.Pattern, Piece.Key, Offset) = saFoldTurned then
      Text := Format(rsNestFoldTurned, [Piece.DisplayName, Size, Source.Measurements.SizeName])
    else
      Continue;
    Insert(Text, Result, Length(Result));
  end;
end;

end.
