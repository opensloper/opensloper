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


// View → All Sizes (issue #625): the pattern's outlines at every size of its
// size table, lined up with the size shown, for the canvas to draw behind it;
// and the pieces that fail at another size, for the Problems tab. Kept free
// of the LCL so that the web engine can offer it too.
unit Sloper.Editor.AllSizes;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Pattern, Sloper.Core.PatternCheck, Sloper.Core.SizedPatterns;

type
  // The red, green and blue a size is drawn in
  TSizeColour = record
    Red, Green, Blue: byte;
  end;

  // A line of a piece, or an outline edge in no piece
  TSizeLine = record
    // The piece or edge it is of, the same key as in the pattern shown
    Key: string;
    // It runs back to its first point, which Points does not repeat
    Closed: boolean;
    Points: TVec2Array;
  end;
  TSizeLineArray = array of TSizeLine;

  TSizeOutlines = record
    Size: string;
    Colour: TSizeColour;
    // The size the pattern is shown at, which has no lines of its own here
    Shown: boolean;
    Lines: TSizeLineArray;
  end;
  TSizeOutlinesArray = array of TSizeOutlines;

  TAllSizes = class
  private
    FSizes: TSizeOutlinesArray;
    FProblems: TPatternProblemArray;
    FBounds: TRect2;
    FHasBounds: boolean;
    procedure AddLine(var Lines: TSizeLineArray; const Key: string; Closed: boolean; const Points: TVec2Array; const Offset: TVec2);
    procedure AddProblem(const Key, Text: string);
    procedure AddPieces(Main: TPattern; Sized: TSizedPattern; var Lines: TSizeLineArray);
    procedure AddLooseEdges(Sized: TSizedPattern; const Keys: TStringArray; var Lines: TSizeLineArray);
  public
    // As the pattern and its measurements are now: make it again when either
    // changes
    constructor Create(Pattern: TPattern);
    // Widens Bounds to take in every size
    procedure IncludeIn(var Bounds: TRect2);
    // In the size table's order
    property Sizes: TSizeOutlinesArray read FSizes;
    // Each with the key of the piece it is about, or none when a whole size
    // could not be made
    property Problems: TPatternProblemArray read FProblems;
  end;

// The pattern has a size table of two sizes or more
function HasOtherSizes(Pattern: TPattern): boolean;
// The colour of size Index of Count: from purple for the first, through
// green, to orange for the last
function SizeColour(Index, Count: integer): TSizeColour;
// As #RRGGBB, for the web
function SizeColourText(const Colour: TSizeColour): string;

resourcestring
  rsAllSizesPieceFails = '%s at size %s: %s';
  rsAllSizesPieceFoldTurned = '%s at size %s: its fold runs another way than at size %s, so the two do not line up';
  rsAllSizesSizeFails = 'Size %s: %s';

implementation

uses
  Math, Sloper.Core.Draft, Sloper.Core.EvalTypes, Sloper.Core.Evaluator, Sloper.Core.Piece, Sloper.Editor.Scene;

const
  // How closely curves are followed, in mm
  OUTLINE_TOLERANCE = 0.1;
  // Dark enough to read as thin lines on the canvas's paper, and away from
  // the blue of what is selected and the red of what fails
  RAMP_COLOURS: array[0..2] of TSizeColour = ((Red: 120; Green: 60; Blue: 170), (Red: 0; Green: 140; Blue: 110), (Red: 205; Green: 110; Blue: 0));

function HasOtherSizes(Pattern: TPattern): boolean;
begin
  Result := Assigned(Pattern.Measurements) and (Pattern.Measurements.SizeCount > 1);
end;

function SizeColour(Index, Count: integer): TSizeColour;
var
  Place, Share: double;
  First: integer;

  function Mixed(FromValue, ToValue: byte): byte;
  begin
    Result := Round(FromValue + Share * (ToValue - FromValue));
  end;

begin
  if Count < 2 then
    Exit(RAMP_COLOURS[0]);
  Place := Index / (Count - 1) * High(RAMP_COLOURS);
  First := Min(Trunc(Place), High(RAMP_COLOURS) - 1);
  Share := Place - First;
  Result.Red := Mixed(RAMP_COLOURS[First].Red, RAMP_COLOURS[First + 1].Red);
  Result.Green := Mixed(RAMP_COLOURS[First].Green, RAMP_COLOURS[First + 1].Green);
  Result.Blue := Mixed(RAMP_COLOURS[First].Blue, RAMP_COLOURS[First + 1].Blue);
end;

function SizeColourText(const Colour: TSizeColour): string;
begin
  Result := '#' + IntToHex(Colour.Red, 2) + IntToHex(Colour.Green, 2) + IntToHex(Colour.Blue, 2);
end;

// What a failing object fails for: a blocked one waits for another, so that
// one's message says more
function FailureText(Node: TEvalNode): string;
var
  Dep, Blocker: TEvalNode;
begin
  while Node.State = esBlocked do
  begin
    Blocker := nil;
    for Dep in Node.Deps do
      if Dep.State <> esValid then
      begin
        Blocker := Dep;
        Break;
      end;
    if not Assigned(Blocker) then
      Break;
    Node := Blocker;
  end;
  Result := Node.Message;
end;

{ TAllSizes }

constructor TAllSizes.Create(Pattern: TPattern);
var
  Names, LooseKeys: TStringArray;
  Sized: TSizedPatterns;
  Edge: TEdgeObject;
  Index: integer;
begin
  inherited Create;
  if not HasOtherSizes(Pattern) then
    Exit;
  Names := PatternSizes(Pattern);
  LooseKeys := nil;
  for Edge in LooseOutlineEdges(Pattern) do
    Insert(Edge.Key, LooseKeys, Length(LooseKeys));
  SetLength(FSizes, Length(Names));
  Sized := TSizedPatterns.Create(Pattern, Names);
  try
    for Index := 0 to High(Names) do
    begin
      FSizes[Index].Size := Names[Index];
      FSizes[Index].Colour := SizeColour(Index, Length(Names));
      FSizes[Index].Shown := Names[Index] = Pattern.Measurements.SizeName;
      if FSizes[Index].Shown then
        Continue;
      if not Assigned(Sized[Index].Pattern) then
      begin
        AddProblem('', Format(rsAllSizesSizeFails, [Names[Index], Sized[Index].Problem]));
        Continue;
      end;
      AddPieces(Pattern, Sized[Index], FSizes[Index].Lines);
      AddLooseEdges(Sized[Index], LooseKeys, FSizes[Index].Lines);
    end;
  finally
    FreeAndNil(Sized);
  end;
end;

procedure TAllSizes.AddLine(var Lines: TSizeLineArray; const Key: string; Closed: boolean; const Points: TVec2Array; const Offset: TVec2);
var
  Line: TSizeLine;
  Index: integer;
begin
  if Length(Points) = 0 then
    Exit;
  Line := Default(TSizeLine);
  Line.Key := Key;
  Line.Closed := Closed;
  SetLength(Line.Points, Length(Points));
  for Index := 0 to High(Points) do
  begin
    Line.Points[Index] := Points[Index] + Offset;
    if not FHasBounds then
    begin
      FBounds.MinX := Line.Points[Index].X;
      FBounds.MaxX := FBounds.MinX;
      FBounds.MinY := Line.Points[Index].Y;
      FBounds.MaxY := FBounds.MinY;
      FHasBounds := True;
    end;
    FBounds.MinX := Min(FBounds.MinX, Line.Points[Index].X);
    FBounds.MaxX := Max(FBounds.MaxX, Line.Points[Index].X);
    FBounds.MinY := Min(FBounds.MinY, Line.Points[Index].Y);
    FBounds.MaxY := Max(FBounds.MaxY, Line.Points[Index].Y);
  end;
  Insert(Line, Lines, Length(Lines));
end;

procedure TAllSizes.AddProblem(const Key, Text: string);
var
  Problem: TPatternProblem;
begin
  Problem.Key := Key;
  Problem.Text := Text;
  Insert(Problem, FProblems, Length(FProblems));
end;

// A piece that fails at the size shown has nothing to line up with, so its
// other sizes stay as drafted
procedure TAllSizes.AddPieces(Main: TPattern; Sized: TSizedPattern; var Lines: TSizeLineArray);
var
  MainPiece, Piece: TPieceObject;
  Offset: TVec2;
begin
  for MainPiece in Main.PieceList do
  begin
    Piece := TPieceObject(Sized.Pattern.FindNode(MainPiece.Key));
    if Piece.State <> esValid then
    begin
      AddProblem(Piece.Key, Format(rsAllSizesPieceFails, [Piece.DisplayName, Sized.Size, FailureText(Piece)]));
      Continue;
    end;
    if AlignSizedPiece(Main, Sized.Pattern, Piece.Key, Offset) = saFoldTurned then
      AddProblem(Piece.Key, Format(rsAllSizesPieceFoldTurned, [Piece.DisplayName, Sized.Size, Main.Measurements.SizeName]));
    AddLine(Lines, Piece.Key, True, Piece.Outline, Offset);
    AddLine(Lines, Piece.Key, True, Piece.CutLine, Offset);
  end;
end;

procedure TAllSizes.AddLooseEdges(Sized: TSizedPattern; const Keys: TStringArray; var Lines: TSizeLineArray);
var
  Key: string;
  Edge: TEdgeObject;
begin
  for Key in Keys do
  begin
    Edge := TEdgeObject(Sized.Pattern.FindNode(Key));
    if Edge.State = esValid then
      AddLine(Lines, Key, False, EdgePolyline(Edge, OUTLINE_TOLERANCE), Vec2(0, 0));
  end;
end;

procedure TAllSizes.IncludeIn(var Bounds: TRect2);
begin
  if not FHasBounds then
    Exit;
  Bounds.MinX := Min(Bounds.MinX, FBounds.MinX);
  Bounds.MaxX := Max(Bounds.MaxX, FBounds.MaxX);
  Bounds.MinY := Min(Bounds.MinY, FBounds.MinY);
  Bounds.MaxY := Max(Bounds.MaxY, FBounds.MaxY);
end;

end.
