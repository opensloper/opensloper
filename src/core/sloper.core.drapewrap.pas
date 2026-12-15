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
  Sloper.Core.Geometry3, Sloper.Core.BodyForm;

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

// The wrap round the ring at Point, its ring grown out by Clearance, the
// piece turned by Spin degrees in its own plane as FacingPlacement turns it
function ZoneWrap(const Point: TZonePoint; Clearance, Spin: double): TZoneWrap;
// Where a point of the flat piece goes, given in its frame (Frame.X across,
// Frame.Z up, the zone point at the origin; Frame.Y is not used)
function WrapPoint(const Wrap: TZoneWrap; const Frame: TVec3): TVec3;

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
  Low, High, Middle: integer;
begin
  Low := 0;
  High := WRAP_RING_SAMPLES;
  while High - Low > 1 do
  begin
    Middle := (Low + High) div 2;
    if Wrap.Lengths[Middle] <= Along then
      Low := Middle
    else
      High := Middle;
  end;
  Index := Low;
  Share := (Along - Wrap.Lengths[Low]) / Max(Wrap.Lengths[Low + 1] - Wrap.Lengths[Low], 1e-12);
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

end.
