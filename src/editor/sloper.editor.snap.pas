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

// Snapping turns where the user clicks into the operation recorded for a
// new point: an existing point is reused, a crossing of two edges becomes an
// intersect point, a place on an edge a point along it, a spot level with or
// square to a point an offset from it, and anything else a free point.
// Kept free of the LCL so it can be unit-tested.
unit Sloper.Editor.Snap;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Pattern, Sloper.Core.Note;

type
  // snHorizontal and snVertical: level with or square to a point; snOffset:
  // across and down from a line's start (LineEndSnap)
  TSnapKind = (snFree, snPoint, snCrossing, snEdge, snHorizontal, snVertical, snOffset);

  TSnap = record
    Kind: TSnapKind;
    // Where the point goes, in mm
    Position: TVec2;
    // snPoint: the point; snHorizontal, snVertical: the point it lines up
    // with, '' for a line's start not made yet; snOffset: the start it is
    // offset from, '' while that is not made
    PointKey: string;
    // snEdge: the edge; snCrossing: the two edges, in pattern order
    EdgeKey, OtherEdgeKey: string;
    // snCrossing: the crossing's number along EdgeKey, from 1
    Pick: integer;
    // snEdge: measured from the edge's end rather than its start
    FromEnd: boolean;
    // snEdge: distance along the edge; snHorizontal, snVertical: from the point
    Distance: double;
    // snHorizontal, snVertical: direction from the point, 0, 90, 180 or 270
    Angle: double;
    // snOffset, and snHorizontal or snVertical with no PointKey: where the
    // start is, in mm
    Base: TVec2;
  end;

  TSnapArray = array of TSnap;
  TSnapRingAngles = array of double;

const
  // The most points the snap ring offers at once (SnapChoices)
  SNAP_CHOICES_MAX = 8;
  // How long the button is held still on a spot before the snap ring opens
  SNAP_RING_HOLD_MS = 400;
  // The ring's radius, from its centre to its handles' centres, in screen pixels
  SNAP_RING_RADIUS = 56;
  // Degrees between handles on the same side: SNAP_CHOICES_MAX fit round
  SNAP_RING_SPACING = 45;

// The snap for a click at At, looking Radius mm around it. AnchorKey, when
// given, is the point a line starts from: lining up with it comes first.
function FindSnap(Pattern: TPattern; const At: TVec2; Radius: double; const AnchorKey: string = ''): TSnap;
// The snaps the Point tool could make at At, for the snap ring, nearest
// first, at most SNAP_CHOICES_MAX. Placing (no DragKey): the points the spot
// lines up with, level or square, when no point, crossing or edge is there;
// the first is FindSnap's. Dropping the dragged point DragKey: the points on
// the spot, within Radius; with none there and no edge, the points it lines
// up with. A drop leaves out the dragged point and the points that read it.
function SnapChoices(Pattern: TPattern; const At: TVec2; Radius: double; const DragKey: string = ''): TSnapArray;
// Where a drop of the dragged point DragKey at At snaps: the first of its
// SnapChoices, else FindSnap's, open space where that only lines up with a
// point SnapChoices leaves out
function FindDropSnap(Pattern: TPattern; const At: TVec2; Radius: double; const DragKey: string): TSnap;
// The snaps a Line or Curve's second click at At could make, Start being
// its first, for the snap ring, nearest first, at most SNAP_CHOICES_MAX: the
// points the spot lines up with, as SnapChoices gives them, with the start
// first when it lines up with it, also while it is not a point yet (its
// PointKey is then ''). The first is FindLineEndSnap's.
function LineEndChoices(Pattern: TPattern; const At: TVec2; Radius: double; const Start: TSnap): TSnapArray;
// The choice placed from the point BaseKey; False when none is
function ChosenSnap(const Choices: TSnapArray; const BaseKey: string; out Snap: TSnap): boolean;
// Where each choice's handle sits on the snap ring, in degrees clockwise
// from straight up, as seen on screen: on the side its point is on, so a
// point above has its handle at the top. Handles on the same side sit side by
// side round it, SNAP_RING_SPACING apart. Choices with no side, points on
// the spot itself, are spread evenly round the ring.
function SnapRingAngles(const Choices: TSnapArray): TSnapRingAngles;
// Where the handle at Angle sits, from the ring's centre, in screen pixels
function SnapRingHandle(Angle: double): TVec2;
// The handle the pointer is on, Offset pixels from the ring's centre, or -1:
// the one nearest in angle, within SNAP_RING_SPACING, from half the radius
// out to half as far again, so it is easy to hit
function SnapRingHandleAt(const Angles: TSnapRingAngles; const Offset: TVec2): integer;
// True when a pointer Offset pixels from the ring's centre has left it, which
// closes it during a drag: more than twice its radius away
function SnapRingLeft(const Offset: TVec2): boolean;
// Where a Line or Curve's second click at At snaps, Start being its first:
// lining up with the start comes first, also while the start is not a point
// yet, so a line begun in open space can end level with its start. Then
// LineEndSnap.
function FindLineEndSnap(Pattern: TPattern; const At: TVec2; Radius: double; const Start: TSnap): TSnap;
// Where a line's or curve's end snaps, Start being where it starts: open
// space becomes an offset across and down from Start, so an outline drawn
// with the tool hangs together, each point from the one before. Other snaps
// are kept.
function LineEndSnap(const Snap, Start: TSnap): TSnap;
// What a click would make, in words
function SnapDescription(Pattern: TPattern; const Snap: TSnap): string;
// Adds the point the snap describes, with an automatic name, and returns its
// key; for snPoint returns the existing point. snOffset needs its PointKey. '' when refused, with the
// reason in Pattern.LastError.
function PointFromSnap(Pattern: TPattern; const Snap: TSnap): string;
// The existing objects the snap works from, whose labels help while drawing
function SnapObjectKeys(const Snap: TSnap): TStringArray;
// A circle around the snapped centre, through Rim, its radius rounded to
// 0.1 mm; the centre point is made if needed. nil when refused, with the
// reason in Pattern.LastError.
function CircleFromSnap(Pattern: TPattern; const Centre: TSnap; const Rim: TVec2; Role: TEdgeRole): TCircleObject;
// A rectangle from the snapped corner to Opposite, its width and height
// rounded to 0.1 mm and either way from the corner; the corner point is made
// if needed. False when refused, with the reason in Pattern.LastError.
function RectangleFromSnap(Pattern: TPattern; const Corner: TSnap; const Opposite: TVec2; Role: TEdgeRole;
  out Edges: TRectangleEdges): boolean;

// Where the Text tool hangs a note clicked at Click: the snapped point, or
// the place on the snapped edge (a crossing goes on its first edge); otherwise
// the piece Click is inside, or nothing. The offset is from there to Click.
procedure NoteAnchorFromSnap(Pattern: TPattern; const Snap: TSnap; const Click: TVec2; out Anchor: TNoteAnchor; out AnchorKey: string;
  out Ratio: double);
// A note with AText hung as NoteAnchorFromSnap says, its offset to the click
// rounded to 0.1 mm. nil when refused, with the reason in Pattern.LastError.
function NoteFromSnap(Pattern: TPattern; const Snap: TSnap; const Click: TVec2; const AText: string): TNoteObject;
// What a click of the Text tool would hang the note from, in words
function NoteSnapDescription(Pattern: TPattern; const Snap: TSnap; const Click: TVec2): string;
// What the Callout tool's first click would point at, in words
function CalloutSnapDescription(Pattern: TPattern; const Snap: TSnap; const Click: TVec2): string;
// A callout pointing where the tip snapped (clicked at TipClick), with its
// text's top left at BoxAt. nil when refused, as when the tip is on nothing,
// with the reason in Pattern.LastError.
function CalloutFromSnap(Pattern: TPattern; const Tip: TSnap; const TipClick, BoxAt: TVec2; const AText: string;
  Leader: TNoteLeader): TNoteObject;
// Hangs the note from where Tip snapped, keeping its text in place, as when a
// callout's tip is dropped there. False when refused, with the reason in
// Pattern.LastError.
function ReanchorFromSnap(Pattern: TPattern; Note: TNoteObject; const Tip: TSnap; const TipClick: TVec2): boolean;

resourcestring
  rsSnapNotePoint = 'New note on point %s';
  rsSnapNoteEdge = 'New note on %s';
  rsSnapNotePiece = 'New note on piece %s';
  rsSnapNoteFree = 'New note at %s, %s';
  rsSnapCalloutPoint = 'Callout to point %s';
  rsSnapCalloutEdge = 'Callout to %s';
  rsSnapCalloutPiece = 'Callout to piece %s';
  rsSnapTooSmall = 'Too small: move further from the first click';
  rsSnapFree = 'New point at %s, %s';
  rsSnapPoint = 'Point %s';
  rsSnapCrossing = 'New point where %s crosses %s';
  rsSnapEdge = 'New point on %s, %s from %s';
  rsSnapRight = 'New point %s right of %s';
  rsSnapLeft = 'New point %s left of %s';
  rsSnapUp = 'New point %s above %s';
  rsSnapDown = 'New point %s below %s';
  rsSnapOffset = 'New point %s across and %s down from %s';
  rsSnapOffsetStart = 'New point %s across and %s down from the start';
  // A level snap's point when it is the line's own start, not made yet
  rsSnapTheStart = 'the start';

implementation

uses
  Math, Sloper.Core.Evaluator, Sloper.Core.EvalTypes, Sloper.Core.Drag, Sloper.Core.Piece, Sloper.Core.Units, Sloper.Editor.Scene;

const
  NEARER_WINS = 1e-6;

// A length as the formula will have it, in the pattern unit
function LengthText(Pattern: TPattern; Millimetres: double): string;
begin
  Result := RoundLengthFormulaText(Millimetres, Pattern.Units);
end;

// The same, with the unit's name, for the status bar
function ShownLength(Pattern: TPattern; Millimetres: double): string;
begin
  Result := LengthText(Pattern, Millimetres) + ' ' + MEASURE_UNIT_NAMES[Pattern.Units];
end;

type
  TEdgeObjectArray = array of TEdgeObject;

// The edge a split part was cut from, followed back to the original
function RootEdge(Edge: TEdgeObject; Pattern: TPattern): TEdgeObject;
var
  Node: TEvalNode;
begin
  Result := Edge;
  while Result is TSplitPart do
  begin
    Node := Pattern.FindNode(TSplitPart(Result).Source);
    if not (Node is TEdgeObject) then
      Break;
    Result := TEdgeObject(Node);
  end;
end;

// Valid, computed, and neither hidden nor dimmed by an isolated piece
function IsUsable(Pattern: TPattern; DraftObject: TDraftObject): boolean;
begin
  Result := (DraftObject.State = esValid) and DraftObject.HasResult and Pattern.IsActive(DraftObject);
end;

// Valid edges within Radius of At, in pattern order
function NearbyEdges(Pattern: TPattern; const At: TVec2; Radius: double): TEdgeObjectArray;
var
  Index: integer;
  DraftObject: TDraftObject;
  Position, Offset: double;
begin
  Result := nil;
  for Index := 0 to Pattern.ObjectCount - 1 do
  begin
    DraftObject := Pattern.Objects[Index];
    if not (DraftObject is TEdgeObject) or not IsUsable(Pattern, DraftObject) then
      Continue;
    TEdgeObject(DraftObject).Locate(At, Position, Offset);
    if Offset <= Radius then
      Insert(TEdgeObject(DraftObject), Result, Length(Result));
  end;
end;

function FindCrossing(Pattern: TPattern; const Edges: TEdgeObjectArray; const At: TVec2; Radius: double;
  var Snap: TSnap): boolean;
var
  First, Second, Index: integer;
  Crossings: TEdgeCrossingArray;
  Best, Gap: double;
begin
  Result := False;
  Best := Radius;
  for First := 0 to High(Edges) - 1 do
    for Second := First + 1 to High(Edges) do
    begin
      // A split part lies on the edge it came from: they touch everywhere
      if RootEdge(Edges[First], Pattern) = RootEdge(Edges[Second], Pattern) then
        Continue;
      Crossings := CrossEdges(Edges[First], False, Edges[Second], False);
      for Index := 0 to High(Crossings) do
      begin
        Gap := Distance(Crossings[Index].Point, At);
        if Gap <= Best then
        begin
          Best := Gap;
          Snap.Kind := snCrossing;
          Snap.Position := Crossings[Index].Point;
          Snap.EdgeKey := Edges[First].Key;
          Snap.OtherEdgeKey := Edges[Second].Key;
          Snap.Pick := Index + 1;
          Result := True;
        end;
      end;
    end;
end;

procedure SnapToEdge(const Edges: TEdgeObjectArray; const At: TVec2; var Snap: TSnap);
var
  Edge, Best: TEdgeObject;
  Position, Offset, BestOffset, BestPosition: double;
  OnEdge, BestPoint: TVec2;
begin
  Best := nil;
  BestOffset := MaxDouble;
  BestPosition := 0;
  BestPoint := At;
  // Edges equally near, as a construction line and an outline part drawn
  // over it: the one that is not construction wins
  for Edge in Edges do
  begin
    OnEdge := Edge.Locate(At, Position, Offset);
    if (Offset < BestOffset - NEARER_WINS) or ((Offset <= BestOffset + NEARER_WINS) and (Best.Role = erConstruction) and
      (Edge.Role <> erConstruction)) then
    begin
      Best := Edge;
      BestOffset := Offset;
      BestPosition := Position;
      BestPoint := OnEdge;
    end;
  end;
  Snap.Kind := snEdge;
  Snap.Position := BestPoint;
  Snap.EdgeKey := Best.Key;
  // Measured from the nearer end, so the number stays small and meaningful
  Snap.FromEnd := BestPosition > Best.Length / 2;
  if Snap.FromEnd then
    Snap.Distance := Best.Length - BestPosition
  else
    Snap.Distance := BestPosition;
end;

// Level with Base (horizontal) or square to it (vertical), when within
// Radius. The closest line-up wins; between equals, the nearer point. Key is
// the point at Base, or '' for a line's start not made yet.
function LineUpAt(const Base: TVec2; const Key: string; const At: TVec2; Radius: double; var Snap: TSnap;
  var BestGap: double): boolean;
var
  DX, DY: double;
begin
  Result := False;
  DX := At.X - Base.X;
  DY := At.Y - Base.Y;
  if (Abs(DY) <= Radius) and (Abs(DY) + Abs(DX) * NEARER_WINS < BestGap) and (Abs(DX) > Radius) then
  begin
    BestGap := Abs(DY) + Abs(DX) * NEARER_WINS;
    Snap.Kind := snHorizontal;
    Snap.Position := Vec2(At.X, Base.Y);
    Snap.PointKey := Key;
    Snap.Base := Base;
    Snap.Distance := Abs(DX);
    if DX >= 0 then
      Snap.Angle := 0
    else
      Snap.Angle := 180;
    Result := True;
  end;
  if (Abs(DX) <= Radius) and (Abs(DX) + Abs(DY) * NEARER_WINS < BestGap) and (Abs(DY) > Radius) then
  begin
    BestGap := Abs(DX) + Abs(DY) * NEARER_WINS;
    Snap.Kind := snVertical;
    Snap.Position := Vec2(Base.X, At.Y);
    Snap.PointKey := Key;
    Snap.Base := Base;
    Snap.Distance := Abs(DY);
    // y down: a smaller y is higher up, at 90 degrees
    if DY <= 0 then
      Snap.Angle := 90
    else
      Snap.Angle := 270;
    Result := True;
  end;
end;

function LineUp(Base: TPointObject; const At: TVec2; Radius: double; var Snap: TSnap; var BestGap: double): boolean;
begin
  Result := LineUpAt(Base.Position, Base.Key, At, Radius, Snap, BestGap);
end;

function FindSnap(Pattern: TPattern; const At: TVec2; Radius: double; const AnchorKey: string): TSnap;
var
  Point: TPointObject;
  Edges: TEdgeObjectArray;
  Index: integer;
  DraftObject: TDraftObject;
  Anchor: TEvalNode;
  BestGap: double;
begin
  Result := Default(TSnap);
  Result.Kind := snFree;
  Result.Position := At;

  Point := PointAt(Pattern, At, Radius);
  if Assigned(Point) then
  begin
    Result.Kind := snPoint;
    Result.Position := Point.Position;
    Result.PointKey := Point.Key;
    Exit;
  end;

  Edges := NearbyEdges(Pattern, At, Radius);
  if FindCrossing(Pattern, Edges, At, Radius, Result) then
    Exit;
  if Length(Edges) > 0 then
  begin
    SnapToEdge(Edges, At, Result);
    Exit;
  end;

  BestGap := MaxDouble;
  Anchor := Pattern.FindNode(AnchorKey);
  if (Anchor is TPointObject) and IsUsable(Pattern, TPointObject(Anchor)) and LineUp(TPointObject(Anchor), At, Radius, Result, BestGap) then
    Exit;
  for Index := 0 to Pattern.ObjectCount - 1 do
  begin
    DraftObject := Pattern.Objects[Index];
    if (DraftObject is TPointObject) and IsUsable(Pattern, DraftObject) then
      LineUp(TPointObject(DraftObject), At, Radius, Result, BestGap);
  end;
end;

function SnapChoices(Pattern: TPattern; const At: TVec2; Radius: double; const DragKey: string): TSnapArray;
var
  Gaps: array of double;
  Dragged: TEvalNode;
  Point: TPointObject;
  DraftObject: TDraftObject;
  Lined: TSnap;
  Gap: double;
  Index: integer;

  function LeftOut(Node: TEvalNode): boolean;
  begin
    Result := Assigned(Dragged) and ((Node = Dragged) or Pattern.Reaches(Node, Dragged));
  end;

  // In order of Gap; among equals before the others when First, else after
  procedure Add(const Snap: TSnap; AGap: double; First: boolean);
  var
    Place: integer;
  begin
    Place := Length(Result);
    while (Place > 0) and ((AGap < Gaps[Place - 1]) or (First and (AGap <= Gaps[Place - 1]))) do
      Dec(Place);
    Insert(Snap, Result, Place);
    Insert(AGap, Gaps, Place);
  end;

begin
  Result := nil;
  Gaps := nil;
  Dragged := nil;
  if DragKey <> '' then
    Dragged := Pattern.FindNode(DragKey);
  if Assigned(PointAt(Pattern, At, Radius)) then
  begin
    // Only a drop chooses among the points on the spot; a click selects one.
    // As PointAt, the last of equals wins, so it comes first
    if Assigned(Dragged) then
      for Point in Pattern.AllPoints do
      begin
        Gap := Distance(Point.Position, At);
        if (Gap > Radius) or not Point.HasResult or not Pattern.IsActive(Point) or LeftOut(Point) then
          Continue;
        Lined := Default(TSnap);
        Lined.Kind := snPoint;
        Lined.Position := Point.Position;
        Lined.PointKey := Point.Key;
        Add(Lined, Gap, True);
      end;
  end
  else if Length(NearbyEdges(Pattern, At, Radius)) = 0 then
    // As FindSnap, the first of equals wins
    for Index := 0 to Pattern.ObjectCount - 1 do
    begin
      DraftObject := Pattern.Objects[Index];
      if not (DraftObject is TPointObject) or not IsUsable(Pattern, DraftObject) or LeftOut(DraftObject) then
        Continue;
      Lined := Default(TSnap);
      Lined.Position := At;
      Gap := MaxDouble;
      if LineUp(TPointObject(DraftObject), At, Radius, Lined, Gap) then
        Add(Lined, Gap, False);
    end;
  if Length(Result) > SNAP_CHOICES_MAX then
    SetLength(Result, SNAP_CHOICES_MAX);
end;

function FindDropSnap(Pattern: TPattern; const At: TVec2; Radius: double; const DragKey: string): TSnap;
var
  Choices: TSnapArray;
begin
  Choices := SnapChoices(Pattern, At, Radius, DragKey);
  if Length(Choices) > 0 then
    Exit(Choices[0]);
  Result := FindSnap(Pattern, At, Radius);
  if Result.Kind in [snHorizontal, snVertical] then
  begin
    Result := Default(TSnap);
    Result.Kind := snFree;
    Result.Position := At;
  end;
end;

function LineEndChoices(Pattern: TPattern; const At: TVec2; Radius: double; const Start: TSnap): TSnapArray;
var
  Lined, Choice: TSnap;
  Anchor: TEvalNode;
  StartKey: string;
  Gap: double;
  StartLinesUp: boolean;
begin
  Result := nil;
  // A point, a crossing or an edge wins outright, as in FindSnap
  if Assigned(PointAt(Pattern, At, Radius)) or (Length(NearbyEdges(Pattern, At, Radius)) > 0) then
    Exit;
  Lined := Default(TSnap);
  Lined.Position := At;
  Gap := MaxDouble;
  StartKey := '';
  // As FindLineEndSnap: a start that is a point lines up only when usable
  if Start.Kind = snPoint then
  begin
    StartKey := Start.PointKey;
    Anchor := Pattern.FindNode(StartKey);
    StartLinesUp := (Anchor is TPointObject) and IsUsable(Pattern, TPointObject(Anchor)) and
      LineUp(TPointObject(Anchor), At, Radius, Lined, Gap);
  end
  else
    StartLinesUp := LineUpAt(Start.Position, '', At, Radius, Lined, Gap);
  if StartLinesUp then
    Insert(Lined, Result, 0);
  for Choice in SnapChoices(Pattern, At, Radius) do
    if (Length(Result) < SNAP_CHOICES_MAX) and ((StartKey = '') or (Choice.PointKey <> StartKey)) then
      Insert(Choice, Result, Length(Result));
end;

function ChosenSnap(const Choices: TSnapArray; const BaseKey: string; out Snap: TSnap): boolean;
var
  Choice: TSnap;
begin
  Snap := Default(TSnap);
  for Choice in Choices do
    if Choice.PointKey = BaseKey then
    begin
      Snap := Choice;
      Exit(True);
    end;
  Result := False;
end;

// Degrees clockwise from straight up, as seen on screen with y down
function ClockAngle(const Offset: TVec2): double;
begin
  Result := RadToDeg(ArcTan2(Offset.X, -Offset.Y));
  if Result < 0 then
    Result := Result + 360;
end;

// Between two clock angles, the shorter way round
function AngleApart(First, Second: double): double;
begin
  Result := Abs(First - Second);
  if Result > 180 then
    Result := 360 - Result;
end;

function SnapRingAngles(const Choices: TSnapArray): TSnapRingAngles;
const
  SLOTS = 360 div SNAP_RING_SPACING;
var
  Taken: array[0..SLOTS - 1] of boolean;
  Side: TVec2;
  Index, Slot, Best, Wanted: integer;
  Sided: boolean;
begin
  Result := nil;
  SetLength(Result, Length(Choices));
  Sided := False;
  for Index := 0 to High(Choices) do
    if Choices[Index].Kind in [snHorizontal, snVertical] then
      Sided := True;
  if not Sided then
  begin
    for Index := 0 to High(Choices) do
      Result[Index] := 360 * Index / Length(Choices);
    Exit;
  end;
  // Nearest first, each to the free slot nearest its side; between two as
  // near, the clockwise one
  FillChar(Taken, SizeOf(Taken), 0);
  for Index := 0 to Min(High(Choices), SLOTS - 1) do
  begin
    Wanted := 0;
    if Choices[Index].Kind in [snHorizontal, snVertical] then
    begin
      Side := Choices[Index].Base - Choices[Index].Position;
      Wanted := Round(ClockAngle(Side) / SNAP_RING_SPACING) mod SLOTS;
    end;
    Best := -1;
    for Slot := 0 to SLOTS - 1 do
      if not Taken[(Wanted + Slot) mod SLOTS] then
      begin
        Best := (Wanted + Slot) mod SLOTS;
        Break;
      end
      else if not Taken[(Wanted - Slot + SLOTS) mod SLOTS] then
      begin
        Best := (Wanted - Slot + SLOTS) mod SLOTS;
        Break;
      end;
    Taken[Best] := True;
    Result[Index] := Best * SNAP_RING_SPACING;
  end;
end;

function SnapRingHandle(Angle: double): TVec2;
begin
  Result := Vec2(SNAP_RING_RADIUS * Sin(DegToRad(Angle)), -SNAP_RING_RADIUS * Cos(DegToRad(Angle)));
end;

function SnapRingHandleAt(const Angles: TSnapRingAngles; const Offset: TVec2): integer;
var
  Reach, Pointing, Apart, BestApart: double;
  Index: integer;
begin
  Result := -1;
  Reach := Offset.Length;
  if (Reach < SNAP_RING_RADIUS / 2) or (Reach > SNAP_RING_RADIUS * 3 / 2) then
    Exit;
  Pointing := ClockAngle(Offset);
  // Within the spacing; between two as near, the first
  BestApart := SNAP_RING_SPACING + 1e-9;
  for Index := 0 to High(Angles) do
  begin
    Apart := AngleApart(Pointing, Angles[Index]);
    if Apart < BestApart then
    begin
      Result := Index;
      BestApart := Apart;
    end;
  end;
end;

function SnapRingLeft(const Offset: TVec2): boolean;
begin
  Result := Offset.Length > 2 * SNAP_RING_RADIUS;
end;

function FindLineEndSnap(Pattern: TPattern; const At: TVec2; Radius: double; const Start: TSnap): TSnap;
var
  Lined: TSnap;
  BestGap: double;
begin
  if Start.Kind = snPoint then
    Result := FindSnap(Pattern, At, Radius, Start.PointKey)
  else
  begin
    Result := FindSnap(Pattern, At, Radius);
    // As an anchor's line-up comes before other points' in FindSnap
    Lined := Result;
    BestGap := MaxDouble;
    if (Result.Kind in [snFree, snHorizontal, snVertical]) and LineUpAt(Start.Position, '', At, Radius, Lined, BestGap) then
      Result := Lined;
  end;
  Result := LineEndSnap(Result, Start);
end;

function LineEndSnap(const Snap, Start: TSnap): TSnap;
begin
  Result := Snap;
  if Snap.Kind <> snFree then
    Exit;
  Result.Kind := snOffset;
  Result.Base := Start.Position;
  Result.PointKey := '';
  if Start.Kind = snPoint then
    Result.PointKey := Start.PointKey;
end;

function NameOf(Pattern: TPattern; const Key: string): string;
var
  Node: TEvalNode;
begin
  Node := Pattern.FindNode(Key);
  if not Assigned(Node) then
    Result := Key
  else
    Result := Node.DisplayName;
end;

// The point a level snap lines up with, or the line's start
function LinedUpName(Pattern: TPattern; const Snap: TSnap): string;
begin
  if Snap.PointKey = '' then
    Result := rsSnapTheStart
  else
    Result := NameOf(Pattern, Snap.PointKey);
end;

function SnapDescription(Pattern: TPattern; const Snap: TSnap): string;
var
  Edge: TEdgeObject;
  EndName: string;
begin
  case Snap.Kind of
    snPoint:
      Result := Format(rsSnapPoint, [NameOf(Pattern, Snap.PointKey)]);
    snCrossing:
      Result := Format(rsSnapCrossing, [NameOf(Pattern, Snap.EdgeKey), NameOf(Pattern, Snap.OtherEdgeKey)]);
    snEdge:
    begin
      Edge := TEdgeObject(Pattern.FindNode(Snap.EdgeKey));
      if Snap.FromEnd then
        EndName := NameOf(Pattern, Edge.EndKey)
      else
        EndName := NameOf(Pattern, Edge.StartKey);
      Result := Format(rsSnapEdge, [Edge.DisplayName, ShownLength(Pattern, Snap.Distance), EndName]);
    end;
    snHorizontal:
      if Snap.Angle = 0 then
        Result := Format(rsSnapRight, [ShownLength(Pattern, Snap.Distance), LinedUpName(Pattern, Snap)])
      else
        Result := Format(rsSnapLeft, [ShownLength(Pattern, Snap.Distance), LinedUpName(Pattern, Snap)]);
    snVertical:
      if Snap.Angle = 90 then
        Result := Format(rsSnapUp, [ShownLength(Pattern, Snap.Distance), LinedUpName(Pattern, Snap)])
      else
        Result := Format(rsSnapDown, [ShownLength(Pattern, Snap.Distance), LinedUpName(Pattern, Snap)]);
    snOffset:
      if Snap.PointKey = '' then
        Result := Format(rsSnapOffsetStart, [LengthText(Pattern, Snap.Position.X - Snap.Base.X),
          LengthText(Pattern, Snap.Position.Y - Snap.Base.Y)])
      else
        Result := Format(rsSnapOffset, [LengthText(Pattern, Snap.Position.X - Snap.Base.X),
          LengthText(Pattern, Snap.Position.Y - Snap.Base.Y), NameOf(Pattern, Snap.PointKey)]);
    else
      Result := Format(rsSnapFree, [LengthText(Pattern, Snap.Position.X), LengthText(Pattern, Snap.Position.Y)]);
  end;
end;

function PointFromSnap(Pattern: TPattern; const Snap: TSnap): string;
var
  Added: TPointObject;
begin
  case Snap.Kind of
    snPoint:
      Exit(Pattern.UsePoint(Snap.PointKey));
    snCrossing:
      Added := Pattern.AddIntersectPoint('', Snap.EdgeKey, Snap.OtherEdgeKey, False, False, Snap.Pick);
    snEdge:
      Added := Pattern.AddAlongEdgePoint('', Snap.EdgeKey, Snap.FromEnd, amLength, LengthText(Pattern, Snap.Distance));
    snHorizontal, snVertical:
      Added := Pattern.AddOffsetPoint('', Pattern.UsePoint(Snap.PointKey), omPolar, LengthText(Pattern, Snap.Distance),
        RoundedText(Snap.Angle, 0));
    snOffset:
      Added := Pattern.AddOffsetPoint('', Pattern.UsePoint(Snap.PointKey), omCartesian,
        LengthText(Pattern, Snap.Position.X - Snap.Base.X), LengthText(Pattern, Snap.Position.Y - Snap.Base.Y));
    else
      Added := Pattern.AddFreePoint('', LengthText(Pattern, Snap.Position.X), LengthText(Pattern, Snap.Position.Y));
  end;
  if not Assigned(Added) then
    Result := ''
  else
    Result := Added.Key;
end;

procedure NoteAnchorFromSnap(Pattern: TPattern; const Snap: TSnap; const Click: TVec2; out Anchor: TNoteAnchor; out AnchorKey: string;
  out Ratio: double);
var
  Edge: TEdgeObject;
  Piece: TPieceObject;
  Along, Offset: double;
begin
  Anchor := naFree;
  AnchorKey := '';
  Ratio := 0;
  case Snap.Kind of
    snPoint:
    begin
      Anchor := naPoint;
      AnchorKey := Snap.PointKey;
      Exit;
    end;
    snEdge, snCrossing:
    begin
      Edge := TEdgeObject(Pattern.FindNode(Snap.EdgeKey));
      if Assigned(Edge) and (Edge.Length > 0) then
      begin
        Edge.Locate(Snap.Position, Along, Offset);
        Anchor := naEdge;
        AnchorKey := Edge.Key;
        Ratio := EnsureRange(Along / Edge.Length, 0, 1);
        Exit;
      end;
    end;
  end;
  Piece := PieceAt(Pattern, Click);
  if Assigned(Piece) then
  begin
    Anchor := naPiece;
    AnchorKey := Piece.Key;
  end;
end;

// A note hung where the snap says, its text's top left at BoxAt
function NoteHungFrom(Pattern: TPattern; const Snap: TSnap; const Click, BoxAt: TVec2; const AText: string; Leader: TNoteLeader): TNoteObject;
var
  Anchor: TNoteAnchor;
  AnchorKey, RatioText: string;
  Ratio: double;
  Base: TVec2;
  Node: TEvalNode;
begin
  NoteAnchorFromSnap(Pattern, Snap, Click, Anchor, AnchorKey, Ratio);
  RatioText := RoundedText(Ratio, DRAG_RATIO_DECIMALS);
  if Anchor = naFree then
    Exit(Pattern.AddNote('', AText, naFree, '', '', LengthText(Pattern, BoxAt.X), LengthText(Pattern, BoxAt.Y), DEFAULT_NOTE_SIZE,
      True, Leader));
  Node := Pattern.FindNode(AnchorKey);
  case Anchor of
    naPoint: Base := TPointObject(Node).Position;
    naEdge: Base := TEdgeObject(Node).PointAtLength(RoundTo(Ratio, -DRAG_RATIO_DECIMALS) * TEdgeObject(Node).Length);
    else
      Base := TPieceObject(Node).Middle;
  end;
  Result := Pattern.AddNote('', AText, Anchor, AnchorKey, RatioText, LengthText(Pattern, BoxAt.X - Base.X),
    LengthText(Pattern, BoxAt.Y - Base.Y), DEFAULT_NOTE_SIZE, True, Leader);
end;

function NoteFromSnap(Pattern: TPattern; const Snap: TSnap; const Click: TVec2; const AText: string): TNoteObject;
begin
  Result := NoteHungFrom(Pattern, Snap, Click, Click, AText, nlNone);
end;

function CalloutFromSnap(Pattern: TPattern; const Tip: TSnap; const TipClick, BoxAt: TVec2; const AText: string;
  Leader: TNoteLeader): TNoteObject;
begin
  Result := NoteHungFrom(Pattern, Tip, TipClick, BoxAt, AText, Leader);
end;

function ReanchorFromSnap(Pattern: TPattern; Note: TNoteObject; const Tip: TSnap; const TipClick: TVec2): boolean;
var
  Anchor: TNoteAnchor;
  AnchorKey: string;
  Ratio: double;
begin
  NoteAnchorFromSnap(Pattern, Tip, TipClick, Anchor, AnchorKey, Ratio);
  Result := Pattern.SetNoteAnchor(Note, Anchor, AnchorKey, Ratio);
end;

// What the Callout tool's first click would point at, in words
function CalloutSnapDescription(Pattern: TPattern; const Snap: TSnap; const Click: TVec2): string;
var
  Anchor: TNoteAnchor;
  AnchorKey: string;
  Ratio: double;
begin
  NoteAnchorFromSnap(Pattern, Snap, Click, Anchor, AnchorKey, Ratio);
  case Anchor of
    naPoint: Result := Format(rsSnapCalloutPoint, [Pattern.FindNode(AnchorKey).DisplayName]);
    naEdge: Result := Format(rsSnapCalloutEdge, [Pattern.FindNode(AnchorKey).DisplayName]);
    naPiece: Result := Format(rsSnapCalloutPiece, [Pattern.FindNode(AnchorKey).DisplayName]);
    else
      Result := rsPatternCalloutFree;
  end;
end;

function NoteSnapDescription(Pattern: TPattern; const Snap: TSnap; const Click: TVec2): string;
var
  Anchor: TNoteAnchor;
  AnchorKey: string;
  Ratio: double;
begin
  NoteAnchorFromSnap(Pattern, Snap, Click, Anchor, AnchorKey, Ratio);
  case Anchor of
    naPoint: Result := Format(rsSnapNotePoint, [Pattern.FindNode(AnchorKey).DisplayName]);
    naEdge: Result := Format(rsSnapNoteEdge, [Pattern.FindNode(AnchorKey).DisplayName]);
    naPiece: Result := Format(rsSnapNotePiece, [Pattern.FindNode(AnchorKey).DisplayName]);
    else
      Result := Format(rsSnapNoteFree, [LengthText(Pattern, Click.X), LengthText(Pattern, Click.Y)]);
  end;
end;

function SnapObjectKeys(const Snap: TSnap): TStringArray;
var
  Key: string;
begin
  Result := nil;
  for Key in [Snap.PointKey, Snap.EdgeKey, Snap.OtherEdgeKey] do
    if Key <> '' then
      Insert(Key, Result, Length(Result));
end;

// True when the length would be written as 0
function RoundsToNothing(Pattern: TPattern; Millimetres: double): boolean;
begin
  Result := LengthText(Pattern, Millimetres) = '0';
end;

function CircleFromSnap(Pattern: TPattern; const Centre: TSnap; const Rim: TVec2; Role: TEdgeRole): TCircleObject;
var
  CentreKey: string;
begin
  Result := nil;
  if RoundsToNothing(Pattern, Distance(Centre.Position, Rim)) then
  begin
    Pattern.Refuse(rsSnapTooSmall);
    Exit;
  end;
  CentreKey := PointFromSnap(Pattern, Centre);
  if CentreKey <> '' then
    Result := Pattern.AddCircle(CentreKey, LengthText(Pattern, Distance(Centre.Position, Rim)), Role);
end;

function RectangleFromSnap(Pattern: TPattern; const Corner: TSnap; const Opposite: TVec2; Role: TEdgeRole;
  out Edges: TRectangleEdges): boolean;
var
  CornerKey: string;
begin
  Edges := Default(TRectangleEdges);
  if RoundsToNothing(Pattern, Opposite.X - Corner.Position.X) or RoundsToNothing(Pattern, Opposite.Y - Corner.Position.Y) then
    Exit(Pattern.Refuse(rsSnapTooSmall));
  CornerKey := PointFromSnap(Pattern, Corner);
  Result := (CornerKey <> '') and Pattern.AddRectangle(CornerKey, LengthText(Pattern, Opposite.X - Corner.Position.X),
    LengthText(Pattern, Opposite.Y - Corner.Position.Y), Role, Edges);
end;

end.
