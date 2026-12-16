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

// Curving a flat piece round the body, for a placement in a zone with wrap
// (issue #202). The zone's ring, grown out by the clearance, is measured
// along its length, and each point of the piece goes as far round it as it
// is across the piece from the zone point, at its own height up the part: a
// bend round a cylinder, so lengths along and across the piece stay the same.
// Past half the ring, centred on the zone point, the piece goes on flat along
// the ring's tangent, so a wide piece does not overlap itself. Described in
// the design under Arrangement zones. No LCL dependency.
unit Sloper.Core.DrapeWrap;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.BodyForm;

const
  // Points round the grown ring that it is measured by
  WRAP_RING_SAMPLES = 2048;

type
  // A zone point's ring grown out by a clearance, measured from the zone
  // point anticlockwise seen from above
  TZoneWrap = record
    Point: TZonePoint;
    Spin: double;
    // The ring's parameter, and the point there in the ring's plane (across,
    // depth), at each sample from the zone point round to it again
    Turns: array of double;
    Points: array of TVec3;
    // How far round the grown ring each sample is
    Lengths: array of double;
    Perimeter: double;
  end;

  // The part of a flat piece between two lines across its wrap, for drawing
  // it curved: its points in the piece's frame (X across, Y up the part), and
  // for each edge, from a point to the next, whether it is the piece's own
  // edge rather than one of the lines it was cut along
  TWrapBand = record
    Points: TVec2Array;
    Outline: array of boolean;
  end;

  TWrapBandArray = array of TWrapBand;

// The wrap round the ring at Point, its ring grown out by Clearance, the
// piece turned by Spin degrees in its own plane as FacingPlacement turns it
function ZoneWrap(const Point: TZonePoint; Clearance, Spin: double): TZoneWrap;
// Where a point of the flat piece goes, given in its frame (Frame.X across,
// Frame.Z up, the zone point at the origin; Frame.Y is not used)
function WrapPoint(const Wrap: TZoneWrap; const Frame: TVec3): TVec3;
// How far round the body, in degrees from the wrap's zone point and
// anticlockwise seen from above, the grown ring is Along mm from it the same
// way (negative the other way), in (-180, 180]
function WrapAround(const Wrap: TZoneWrap; Along: double): double;
// The flat piece Polygon, in its frame (X across, Y up the part), cut into
// bands Width across the wrap after Spin, so each band is close to flat
// once wrapped
function WrapBands(const Polygon: TVec2Array; Spin, Width: double): TWrapBandArray;

implementation

uses
  Math;

// A point of the ellipse grown out by Clearance at parameter Turn, in the
// ring's plane: the ellipse's point pushed out along its normal
function GrownPoint(HalfAcross, HalfDepth, Clearance, Turn: double): TVec3;
var
  Normal: TVec3;
begin
  Normal := Vec3(HalfDepth * Cos(Turn), HalfAcross * Sin(Turn), 0).Normalized;
  Result := Vec3(HalfAcross * Cos(Turn), HalfDepth * Sin(Turn), 0) + Normal * Clearance;
end;

function ZoneWrap(const Point: TZonePoint; Clearance, Spin: double): TZoneWrap;
var
  Start, Turn: double;
  Index: integer;
  Angle: double;
begin
  Result := Default(TZoneWrap);
  Result.Point := Point;
  Result.Spin := Spin;
  Angle := DegToRad(Point.Angle);
  // The parameter whose point lies on the ray at the zone point's angle
  Start := ArcTan2(Sin(Angle) / Point.Ring.HalfDepth, Cos(Angle) / Point.Ring.HalfAcross);
  SetLength(Result.Turns, WRAP_RING_SAMPLES + 1);
  SetLength(Result.Points, WRAP_RING_SAMPLES + 1);
  SetLength(Result.Lengths, WRAP_RING_SAMPLES + 1);
  for Index := 0 to WRAP_RING_SAMPLES do
  begin
    Turn := Start + 2 * Pi * Index / WRAP_RING_SAMPLES;
    Result.Turns[Index] := Turn;
    Result.Points[Index] := GrownPoint(Point.Ring.HalfAcross, Point.Ring.HalfDepth, Clearance, Turn);
    if Index > 0 then
      Result.Lengths[Index] := Result.Lengths[Index - 1] + Distance3(Result.Points[Index - 1], Result.Points[Index]);
  end;
  Result.Perimeter := Result.Lengths[WRAP_RING_SAMPLES];
end;

// The sample before Along, 0 <= Along <= Perimeter, and the share of the way
// to the next
procedure FindAlong(const Wrap: TZoneWrap; Along: double; out Index: integer; out Share: double);
var
  Lower, Upper, Middle: integer;
begin
  Lower := 0;
  Upper := WRAP_RING_SAMPLES;
  while Upper - Lower > 1 do
  begin
    Middle := (Lower + Upper) div 2;
    if Wrap.Lengths[Middle] <= Along then
      Lower := Middle
    else
      Upper := Middle;
  end;
  Index := Lower;
  Share := (Along - Wrap.Lengths[Lower]) / Max(Wrap.Lengths[Lower + 1] - Wrap.Lengths[Lower], 1e-12);
end;

// The point Along round the grown ring, and the unit tangent there the way
// it grows, in the ring's plane
procedure RingAt(const Wrap: TZoneWrap; Along: double; out Point, Tangent: TVec3);
var
  Index: integer;
  Share, Turn: double;
begin
  Along := EnsureRange(Along, 0, Wrap.Perimeter);
  FindAlong(Wrap, Along, Index, Share);
  Point := Wrap.Points[Index] + (Wrap.Points[Index + 1] - Wrap.Points[Index]) * Share;
  Turn := Wrap.Turns[Index] + (Wrap.Turns[Index + 1] - Wrap.Turns[Index]) * Share;
  // The grown ring runs the same way as the ellipse
  Tangent := Vec3(-Wrap.Point.Ring.HalfAcross * Sin(Turn), Wrap.Point.Ring.HalfDepth * Cos(Turn), 0).Normalized;
end;

function WrapPoint(const Wrap: TZoneWrap; const Frame: TVec3): TVec3;
var
  Turn, Across, Up, Half, Beyond: double;
  Local, Tangent: TVec3;
begin
  // Turned in the piece's plane, anticlockwise seen from its right side
  Turn := DegToRad(Wrap.Spin);
  Across := Frame.X * Cos(Turn) - Frame.Z * Sin(Turn);
  Up := Frame.X * Sin(Turn) + Frame.Z * Cos(Turn);
  Half := Wrap.Perimeter / 4;
  Beyond := Max(Abs(Across) - Half, 0);
  if Across >= 0 then
  begin
    RingAt(Wrap, Min(Across, Half), Local, Tangent);
    Local := Local + Tangent * Beyond;
  end
  else
  begin
    RingAt(Wrap, Wrap.Perimeter - Min(-Across, Half), Local, Tangent);
    Local := Local - Tangent * Beyond;
  end;
  Result := Wrap.Point.Ring.Centre + Wrap.Point.Ring.AcrossWay * Local.X + Wrap.Point.Ring.DepthWay * Local.Y + Wrap.Point.Up * Up;
end;

function WrapAround(const Wrap: TZoneWrap; Along: double): double;
var
  Index: integer;
  Share, Turn: double;
begin
  Along := Along - Floor(Along / Wrap.Perimeter) * Wrap.Perimeter;
  FindAlong(Wrap, Along, Index, Share);
  Turn := Wrap.Turns[Index] + (Wrap.Turns[Index + 1] - Wrap.Turns[Index]) * Share;
  // The ray through the body's ring there, as the zone point's angle is,
  // from AcrossWay towards DepthWay
  Result := RadToDeg(ArcTan2(Wrap.Point.Ring.HalfDepth * Sin(Turn), Wrap.Point.Ring.HalfAcross * Cos(Turn))) - Wrap.Point.Angle;
  Result := Result - 360 * Ceil((Result - 180) / 360);
end;

type
  // A point of a band, and the line it was made on: -1 for the piece's own
  // point, 0 for the band's low line, 1 for its high line
  TBandPoint = record
    Point: TVec2;
    Made: integer;
  end;

  TBandPointArray = array of TBandPoint;

// The points of Polygon on the side of the line Across = Limit that Keep
// says (1 above it, -1 below), cutting each edge that crosses it, as
// Sutherland and Hodgman clip
function ClipBand(const Polygon: TBandPointArray; const Way: TVec2; Limit: double; Keep, Line: integer): TBandPointArray;
var
  Index: integer;
  Here, Next: TBandPoint;
  HereSide, NextSide: double;
  Cut: TBandPoint;
begin
  Result := nil;
  for Index := 0 to High(Polygon) do
  begin
    Here := Polygon[Index];
    Next := Polygon[(Index + 1) mod Length(Polygon)];
    HereSide := Keep * (Dot(Here.Point, Way) - Limit);
    NextSide := Keep * (Dot(Next.Point, Way) - Limit);
    if HereSide >= 0 then
      Insert(Here, Result, Length(Result));
    if (HereSide >= 0) <> (NextSide >= 0) then
    begin
      Cut.Point := Here.Point + (Next.Point - Here.Point) * (HereSide / (HereSide - NextSide));
      Cut.Made := Line;
      Insert(Cut, Result, Length(Result));
    end;
  end;
end;

function WrapBands(const Polygon: TVec2Array; Spin, Width: double): TWrapBandArray;
const
  // Within this (mm) of a band's line, a point is on it; a band with less
  // area (mm²) is a sliver left by the cut
  ON_LINE = 1e-9;
  NO_AREA = 1e-9;
var
  Way, Inward: TVec2;
  Turn, Least, Most, Across, Turning, Lower, Upper: double;
  First, Last, Band, Index: integer;
  Given, Clipped: TBandPointArray;
  Here, Next: TBandPoint;
  Each: TWrapBand;

  function OnLine(const From, Onto: TVec2; Limit: double): boolean;
  begin
    Result := (Abs(Dot(From, Way) - Limit) < ON_LINE) and (Abs(Dot(Onto, Way) - Limit) < ON_LINE);
  end;

begin
  Result := nil;
  if (Length(Polygon) < 3) or (Width <= 0) then
    Exit;
  // Across the wrap after the spin, as WrapPoint measures it
  Turn := DegToRad(Spin);
  Way := Vec2(Cos(Turn), -Sin(Turn));
  Given := nil;
  SetLength(Given, Length(Polygon));
  Least := MaxDouble;
  Most := -MaxDouble;
  for Index := 0 to High(Polygon) do
  begin
    Given[Index].Point := Polygon[Index];
    Given[Index].Made := -1;
    Across := Dot(Polygon[Index], Way);
    Least := Min(Least, Across);
    Most := Max(Most, Across);
  end;
  // SignedArea is positive anticlockwise with y down; the frame's y is up,
  // so then the piece's inside is on the right of its edges
  Turning := SignedArea(Polygon);
  First := Floor(Least / Width);
  Last := Max(Ceil(Most / Width) - 1, First);
  for Band := First to Last do
  begin
    Lower := Band * Width;
    Upper := Lower + Width;
    Clipped := ClipBand(ClipBand(Given, Way, Lower, 1, 0), Way, Upper, -1, 1);
    if Length(Clipped) < 3 then
      Continue;
    Each := Default(TWrapBand);
    SetLength(Each.Points, Length(Clipped));
    SetLength(Each.Outline, Length(Clipped));
    for Index := 0 to High(Clipped) do
    begin
      Here := Clipped[Index];
      Next := Clipped[(Index + 1) mod Length(Clipped)];
      Each.Points[Index] := Here.Point;
      // Between two points made on the same line runs that line
      Each.Outline[Index] := (Here.Made < 0) or (Here.Made <> Next.Made);
      // The piece's own edge along a line between bands is drawn once, in
      // the band its inside is in
      Inward := Vec2(Next.Point.Y - Here.Point.Y, -(Next.Point.X - Here.Point.X)) * Sign(Turning);
      if Each.Outline[Index] and OnLine(Here.Point, Next.Point, Lower) then
        Each.Outline[Index] := Dot(Inward, Way) > 0
      else if Each.Outline[Index] and OnLine(Here.Point, Next.Point, Upper) then
        Each.Outline[Index] := Dot(Inward, Way) < 0;
    end;
    if Abs(SignedArea(Each.Points)) > NO_AREA then
      Insert(Each, Result, Length(Result));
  end;
end;

end.
