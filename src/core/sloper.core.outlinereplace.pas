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

// Putting redrawn edges in a piece's outline, in place of the edges between
// the same two corners. The piece keeps its settings and seams. TPattern's
// ReplaceInOutline calls this. No LCL dependency.
unit Sloper.Core.OutlineReplace;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Pattern, Sloper.Core.Piece;

// The edges, in any order, have to join end to end between two corners of the
// outline. Of the two ways round the outline between those, the shorter is
// replaced, or with OtherWay the longer. The old edges stay in the
// pattern, as construction lines unless another piece uses them.
// False with the reason in the pattern's LastError, and nothing changed.
function ReplaceInOutline(Pattern: TPattern; Piece: TPieceObject; const EdgeIds: array of string; OtherWay: boolean;
  out Made: TOutlineReplaced): boolean;

resourcestring
  rsReplaceNoEdges = 'Choose the new edges to put in the outline';
  rsReplaceEdgeProblem = '%s has a problem to put right first: %s';
  rsReplaceNotJoined = 'The new edges have to join end to end, in one line';
  rsReplaceClosed = 'The new edges start and end at the same place; they have to run between two corners of the outline';
  rsReplaceOffCorner = '%s does not end at a corner of %s''s outline. Split the outline there first';
  rsReplaceFold = '%s is the fold of %s, so only one straight edge can take its place';
  rsReplacePartOfSeam = 'The seam %s sews only part of the outline to be replaced. Replace that part on its own, or delete the seam first';
  rsReplaceNotchDropped = 'Notch %d is not on the new outline, so it was taken off';
  rsReplaceStitchDropped = 'The stitch holes along %s were taken off';
  rsReplaceCapDropped = 'The cap of the dart between %s and %s was taken off';

implementation

uses
  SysUtils, Sloper.Core.EvalTypes, Sloper.Core.Evaluator, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Numeric, Sloper.Core.Seam;

type
  // Edges that join end to end, and where they start and end
  TEdgeChain = record
    Run: TPiecePath;
    StartPos, EndPos: TVec2;
  end;

  // A notch along an edge: its edge and position in the new outline, or no
  // edge when it falls off it
  TNotchMove = record
    Index: integer;
    EdgeKey, Position: string;
  end;

  TNotchMoves = array of TNotchMove;

  // What goes where: Count edges of the path from First become the run
  TReplacePlan = record
    First, Count: integer;
    OldRun, NewRun: TPiecePath;
    OldKeys, NewKeys: TStringArray;
    Notches: TNotchMoves;
  end;

function EdgeOf(Pattern: TPattern; const Key: string): TEdgeObject;
begin
  Result := Pattern.FindNode(Key) as TEdgeObject;
end;

// Where an edge of a path starts, the way the path runs, or where it ends
function PathEnd(Pattern: TPattern; const Entry: TPieceEdge; AtStart: boolean): TVec2;
var
  Edge: TEdgeObject;
begin
  Edge := EdgeOf(Pattern, Entry.EdgeKey);
  if AtStart <> Entry.Reversed then
    Result := Edge.PointAtLength(0)
  else
    Result := Edge.PointAtLength(Edge.Length);
end;

function ReversedRun(const Run: TPiecePath): TPiecePath;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Run));
  for Index := 0 to High(Run) do
  begin
    Result[Index] := Run[High(Run) - Index];
    Result[Index].Reversed := not Result[Index].Reversed;
  end;
end;

function KeysOf(const Run: TPiecePath): TStringArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Run));
  for Index := 0 to High(Run) do
    Result[Index] := Run[Index].EdgeKey;
end;

function HasKey(const Keys: TStringArray; const Key: string): boolean;
var
  Each: string;
begin
  Result := False;
  for Each in Keys do
    if Each = Key then
      Exit(True);
end;

function RunLength(Pattern: TPattern; const Run: TPiecePath): double;
var
  Entry: TPieceEdge;
begin
  Result := 0;
  for Entry in Run do
    Result := Result + EdgeOf(Pattern, Entry.EdgeKey).Length;
end;

// Whether the piece can take each edge, on its own
function CheckNewEdges(Pattern: TPattern; Piece: TPieceObject; const EdgeIds: array of string): boolean;
var
  Index, Other: integer;
  Edge: TEdgeObject;
begin
  if Length(EdgeIds) = 0 then
    Exit(Pattern.SetError(rsReplaceNoEdges));
  for Index := 0 to High(EdgeIds) do
  begin
    if not Pattern.CheckEdgeTarget(EdgeIds[Index]) then
      Exit(False);
    Edge := EdgeOf(Pattern, EdgeIds[Index]);
    if Edge.State <> esValid then
      Exit(Pattern.SetError(Format(rsReplaceEdgeProblem, [Edge.DisplayName, Edge.Message])));
    if Piece.PathIndexOf(Edge.Key) >= 0 then
      Exit(Pattern.SetError(Format(rsPatternPieceRepeats, [Edge.DisplayName])));
    for Other := 0 to Index - 1 do
      if EdgeIds[Other] = EdgeIds[Index] then
        Exit(Pattern.SetError(Format(rsPatternPieceRepeats, [Edge.DisplayName])));
    if Pattern.Reaches(Edge, Piece) then
      Exit(Pattern.SetError(Format(rsPatternCycle, [Piece.DisplayName, Edge.DisplayName, Edge.DisplayName, Piece.DisplayName])));
  end;
  Result := True;
end;

// Puts the edges in order, each turned the way the chain runs
function BuildChain(Pattern: TPattern; const EdgeIds: array of string; out Chain: TEdgeChain): boolean;
var
  Entries: TPiecePath;
  Used: array of boolean;
  Index, Step, Found: integer;

// How many ends of the other edges are at this end of the edge
  function Meeting(EdgeIndex: integer; AtStart: boolean): integer;
  var
    Other: integer;
    Place: TVec2;
  begin
    Result := 0;
    Place := PathEnd(Pattern, Entries[EdgeIndex], AtStart);
    for Other := 0 to High(Entries) do
      if Other <> EdgeIndex then
      begin
        if PointsNear(Place, PathEnd(Pattern, Entries[Other], True), PIECE_JOIN_TOLERANCE) then
          Inc(Result);
        if PointsNear(Place, PathEnd(Pattern, Entries[Other], False), PIECE_JOIN_TOLERANCE) then
          Inc(Result);
      end;
  end;

  procedure Take(EdgeIndex: integer; Turned: boolean);
  begin
    Entries[EdgeIndex].Reversed := Turned;
    Used[EdgeIndex] := True;
    Insert(Entries[EdgeIndex], Chain.Run, Length(Chain.Run));
    Chain.EndPos := PathEnd(Pattern, Entries[EdgeIndex], False);
  end;

begin
  Chain := Default(TEdgeChain);
  Entries := nil;
  SetLength(Entries, Length(EdgeIds));
  Used := nil;
  SetLength(Used, Length(EdgeIds));
  for Index := 0 to High(EdgeIds) do
    Entries[Index].EdgeKey := EdgeIds[Index];
  Found := -1;
  for Index := High(Entries) downto 0 do
  begin
    if (Meeting(Index, True) > 1) or (Meeting(Index, False) > 1) then
      Exit(Pattern.SetError(rsReplaceNotJoined));
    if (Meeting(Index, True) = 0) or (Meeting(Index, False) = 0) then
      Found := Index;
  end;
  // Every end meets another: a loop
  if Found < 0 then
    Exit(Pattern.SetError(rsReplaceClosed));
  Take(Found, Meeting(Found, True) <> 0);
  Chain.StartPos := PathEnd(Pattern, Chain.Run[0], True);
  for Step := 1 to High(Entries) do
  begin
    Found := -1;
    for Index := 0 to High(Entries) do
      if not Used[Index] and (PointsNear(Chain.EndPos, PathEnd(Pattern, Entries[Index], True), PIECE_JOIN_TOLERANCE) or
        PointsNear(Chain.EndPos, PathEnd(Pattern, Entries[Index], False), PIECE_JOIN_TOLERANCE)) then
        Found := Index;
    if Found < 0 then
      Exit(Pattern.SetError(rsReplaceNotJoined));
    Take(Found, not PointsNear(Chain.EndPos, PathEnd(Pattern, Entries[Found], True), PIECE_JOIN_TOLERANCE));
  end;
  if PointsNear(Chain.StartPos, Chain.EndPos, PIECE_JOIN_TOLERANCE) then
    Exit(Pattern.SetError(rsReplaceClosed));
  Result := True;
end;

// The edge of the path that starts at the place, or -1
function CornerAt(Pattern: TPattern; Piece: TPieceObject; const Place: TVec2): integer;
var
  Index: integer;
begin
  for Index := 0 to High(Piece.Path) do
    if PointsNear(Place, PathEnd(Pattern, Piece.Path[Index], True), PIECE_JOIN_TOLERANCE) then
      Exit(Index);
  Result := -1;
end;

function PathPart(Piece: TPieceObject; First, Last: integer): TPiecePath;
var
  Index: integer;
begin
  Result := nil;
  Index := First;
  while Index <> Last do
  begin
    Insert(Piece.Path[Index], Result, Length(Result));
    Index := (Index + 1) mod Length(Piece.Path);
  end;
end;

// Which way round the outline is replaced, and the new edges turned to run
// with the path
function ChooseRun(Pattern: TPattern; Piece: TPieceObject; const Chain: TEdgeChain; OtherWay: boolean; out Plan: TReplacePlan): boolean;
var
  StartCorner, EndCorner, FirstCorner, SecondCorner: integer;
  Between, Around: TPiecePath;
begin
  Plan := Default(TReplacePlan);
  StartCorner := CornerAt(Pattern, Piece, Chain.StartPos);
  if StartCorner < 0 then
    Exit(Pattern.SetError(Format(rsReplaceOffCorner, [Pattern.FindNode(Chain.Run[0].EdgeKey).DisplayName, Piece.DisplayName])));
  EndCorner := CornerAt(Pattern, Piece, Chain.EndPos);
  if EndCorner < 0 then
    Exit(Pattern.SetError(Format(rsReplaceOffCorner, [Pattern.FindNode(Chain.Run[High(Chain.Run)].EdgeKey).DisplayName, Piece.DisplayName])));
  // In path order, so two ways of one length are told apart by the piece
  // and not by the order the new edges were given in
  if StartCorner < EndCorner then
  begin
    FirstCorner := StartCorner;
    SecondCorner := EndCorner;
  end
  else
  begin
    FirstCorner := EndCorner;
    SecondCorner := StartCorner;
  end;
  Between := PathPart(Piece, FirstCorner, SecondCorner);
  Around := PathPart(Piece, SecondCorner, FirstCorner);
  if (RunLength(Pattern, Between) <= RunLength(Pattern, Around) + DEFAULT_TOLERANCE) <> OtherWay then
  begin
    Plan.First := FirstCorner;
    Plan.OldRun := Between;
  end
  else
  begin
    Plan.First := SecondCorner;
    Plan.OldRun := Around;
  end;
  Plan.Count := Length(Plan.OldRun);
  if Plan.First = StartCorner then
    Plan.NewRun := Copy(Chain.Run)
  else
    Plan.NewRun := ReversedRun(Chain.Run);
  Plan.OldKeys := KeysOf(Plan.OldRun);
  Plan.NewKeys := KeysOf(Plan.NewRun);
  Result := True;
end;

function CheckFold(Pattern: TPattern; Piece: TPieceObject; const Plan: TReplacePlan): boolean;
begin
  if not HasKey(Plan.OldKeys, Piece.FoldEdgeKey) then
    Exit(True);
  Result := (Plan.Count = 1) and (Length(Plan.NewRun) = 1) and IsStraightEdge(EdgeOf(Pattern, Plan.NewKeys[0]));
  if not Result then
    Pattern.SetError(Format(rsReplaceFold, [Pattern.FindNode(Piece.FoldEdgeKey).DisplayName, Piece.DisplayName]));
end;

// A seam has to have all of the old edges on one side, or none: with some,
// there is no telling which of the new edges it sews
function CheckSeams(Pattern: TPattern; Piece: TPieceObject; const Plan: TReplacePlan): boolean;
var
  Index, OnSideA, OnSideB: integer;
begin
  for Index := 0 to Pattern.ObjectCount - 1 do
    if Pattern.Objects[Index] is TSeamObject then
    begin
      TSeamObject(Pattern.Objects[Index]).CountEntries(Piece.Key, Plan.OldKeys, OnSideA, OnSideB);
      if (OnSideA + OnSideB > 0) and ((OnSideA + OnSideB <> Plan.Count) or ((OnSideA > 0) and (OnSideB > 0))) then
        Exit(Pattern.SetError(Format(rsReplacePartOfSeam, [Pattern.Objects[Index].DisplayName])));
    end;
  Result := True;
end;

function LengthTerm(const Key: string): string;
begin
  Result := '{' + Key + '}.length';
end;

// A notch keeps its distance from the end of the old edges that its position
// is measured from, along the new ones. Its formula is kept, with the lengths
// of any edges between put in, so it still follows the measurements.
function MoveNotch(Pattern: TPattern; Piece: TPieceObject; Index: integer; const Plan: TReplacePlan): TNotchMove;
var
  OldRun, NewRun: TPiecePath;
  Step: integer;
  Edge: TEdgeObject;
  Along, Gap, Before: double;
begin
  Result := Default(TNotchMove);
  Result.Index := Index;
  OldRun := Plan.OldRun;
  NewRun := Plan.NewRun;
  for Step := 0 to High(OldRun) do
    if (OldRun[Step].EdgeKey = Piece.Notches[Index].EdgeKey) and OldRun[Step].Reversed then
    begin
      OldRun := ReversedRun(Plan.OldRun);
      NewRun := ReversedRun(Plan.NewRun);
      Break;
    end;
  // The notch as last worked out, as the piece is valid
  EdgeOf(Pattern, Piece.Notches[Index].EdgeKey).Locate(Piece.NotchMarks[Index].Seam, Along, Gap);
  Result.Position := Piece.Field(Piece.NotchField(Index)).StoredText;
  Step := 0;
  while OldRun[Step].EdgeKey <> Piece.Notches[Index].EdgeKey do
  begin
    Along := Along + EdgeOf(Pattern, OldRun[Step].EdgeKey).Length;
    if Step = 0 then
      Result.Position := '(' + Result.Position + ')';
    Result.Position := Result.Position + ' + ' + LengthTerm(OldRun[Step].EdgeKey);
    Inc(Step);
  end;
  Before := 0;
  for Step := 0 to High(NewRun) do
  begin
    Edge := EdgeOf(Pattern, NewRun[Step].EdgeKey);
    if Along <= Before + Edge.Length + DEFAULT_TOLERANCE then
    begin
      Result.EdgeKey := Edge.Key;
      if NewRun[Step].Reversed then
        Result.Position := LengthTerm(Edge.Key) + ' - (' + Result.Position + ')';
      Exit;
    end;
    Before := Before + Edge.Length;
    if Step = 0 then
      Result.Position := '(' + Result.Position + ')';
    Result.Position := Result.Position + ' - ' + LengthTerm(Edge.Key);
  end;
end;

// Whether the point is still on the outline: on a new edge, or on one that stays
function PointStaysOn(Pattern: TPattern; Piece: TPieceObject; const PointKey: string; const Plan: TReplacePlan): boolean;
var
  Spot: TVec2;
  Key: string;
  Along, Gap: double;
begin
  Spot := (Pattern.FindNode(PointKey) as TPointObject).Position;
  Result := False;
  for Key in Concat(Plan.NewKeys, KeysOf(Piece.Path)) do
  begin
    if HasKey(Plan.OldKeys, Key) then
      Continue;
    EdgeOf(Pattern, Key).Locate(Spot, Along, Gap);
    if Gap <= NOTCH_POINT_TOLERANCE then
      Exit(True);
  end;
end;

procedure PlanNotches(Pattern: TPattern; Piece: TPieceObject; var Plan: TReplacePlan);
var
  Index: integer;
  Move: TNotchMove;
begin
  for Index := 0 to High(Piece.Notches) do
  begin
    Move := Default(TNotchMove);
    Move.Index := Index;
    if Piece.Notches[Index].EdgeKey <> '' then
    begin
      if not HasKey(Plan.OldKeys, Piece.Notches[Index].EdgeKey) then
        Continue;
      Move := MoveNotch(Pattern, Piece, Index, Plan);
    end
    else if PointStaysOn(Pattern, Piece, Piece.Notches[Index].PointKey, Plan) then
      Continue;
    Insert(Move, Plan.Notches, Length(Plan.Notches));
  end;
end;

procedure AddDropped(var Made: TOutlineReplaced; const Text: string);
begin
  Insert(Text, Made.Dropped, Length(Made.Dropped));
end;

function MoveNotches(Pattern: TPattern; Piece: TPieceObject; const Plan: TReplacePlan; var Made: TOutlineReplaced): boolean;
var
  Move: TNotchMove;
  Index: integer;
begin
  for Move in Plan.Notches do
    if Move.EdgeKey <> '' then
    begin
      Piece.SetNotchEdge(Move.Index, Move.EdgeKey);
      if not Pattern.SetStoredFormula(Piece, Piece.NotchField(Move.Index), Move.Position) then
        Exit(False);
    end
    else
      AddDropped(Made, Format(rsReplaceNotchDropped, [Move.Index + 1]));
  // From the last, as those after one taken off move down
  for Index := High(Plan.Notches) downto 0 do
    if Plan.Notches[Index].EdgeKey = '' then
      Piece.RemoveNotch(Plan.Notches[Index].Index);
  Result := True;
end;

// Stitch holes and dart caps are on one edge each, so they move only when one
// edge takes the place of one
procedure MoveEdgeSettings(Pattern: TPattern; Piece: TPieceObject; const Plan: TReplacePlan; var Made: TOutlineReplaced);
var
  Index: integer;
  OneForOne: boolean;
  Key: string;
  Dart: TPieceDart;
begin
  OneForOne := (Plan.Count = 1) and (Length(Plan.NewRun) = 1);
  if OneForOne and (Piece.FoldEdgeKey = Plan.OldKeys[0]) then
    Piece.FoldEdgeKey := Plan.NewKeys[0];
  for Index := High(Piece.Markings) downto 0 do
  begin
    Key := Piece.Markings[Index].EdgeKey;
    if (Piece.Markings[Index].Kind = mkLine) and HasKey(Plan.NewKeys, Key) then
      // Part of the outline now, not a line drawn on the piece
      Piece.RemoveMarking(Index)
    else if (Piece.Markings[Index].Kind = mkStitchHoles) and HasKey(Plan.OldKeys, Key) then
      if OneForOne then
        Piece.SetMarkingEdge(Index, Plan.NewKeys[0])
      else
      begin
        AddDropped(Made, Format(rsReplaceStitchDropped, [Pattern.FindNode(Key).DisplayName]));
        Piece.RemoveMarking(Index);
      end;
  end;
  for Index := High(Piece.Darts) downto 0 do
  begin
    Dart := Piece.Darts[Index];
    if not HasKey(Plan.OldKeys, Dart.FirstKey) and not HasKey(Plan.OldKeys, Dart.SecondKey) then
      Continue;
    if OneForOne then
      Piece.SetDartLeg(Index, Plan.OldKeys[0], Plan.NewKeys[0])
    else
    begin
      AddDropped(Made, Format(rsReplaceCapDropped, [Pattern.FindNode(Dart.FirstKey).DisplayName,
        Pattern.FindNode(Dart.SecondKey).DisplayName]));
      Piece.RemoveDart(Index);
    end;
  end;
end;

// The new edges take the old ones' role, allowance and allowance ends, each
// where all of the old edges have the same
procedure ReplacePath(Pattern: TPattern; Piece: TPieceObject; const Plan: TReplacePlan);
var
  Index, PathIndex: integer;
  Run: TPiecePath;
  Allowance: string;
  AllowanceEnd: TAllowanceEnd;
  Role: TEdgeRole;
  SameAllowance, SameEnd, SameRole: boolean;
  Edge: TEdgeObject;

  function AllowanceText(OldIndex: integer): string;
  var
    At: integer;
  begin
    At := (Plan.First + OldIndex) mod Length(Piece.Path);
    Result := '';
    if Piece.HasOverride(At) then
      Result := Piece.Field(Piece.OverrideField(At)).StoredText;
  end;

begin
  Allowance := AllowanceText(0);
  AllowanceEnd := Plan.OldRun[0].AllowanceEnd;
  Role := EdgeOf(Pattern, Plan.OldKeys[0]).Role;
  SameAllowance := True;
  SameEnd := True;
  SameRole := True;
  for Index := 1 to High(Plan.OldRun) do
  begin
    SameAllowance := SameAllowance and (AllowanceText(Index) = Allowance);
    SameEnd := SameEnd and (Plan.OldRun[Index].AllowanceEnd = AllowanceEnd);
    SameRole := SameRole and (EdgeOf(Pattern, Plan.OldKeys[Index]).Role = Role);
  end;
  Run := Copy(Plan.NewRun);
  if SameEnd then
    for Index := 0 to High(Run) do
      Run[Index].AllowanceEnd := AllowanceEnd;
  Piece.ReplacePathRun(Plan.First, Plan.Count, Run);
  for Index := 0 to High(Run) do
  begin
    PathIndex := Piece.PathIndexOf(Run[Index].EdgeKey);
    if SameAllowance and (Allowance <> '') then
    begin
      Piece.AddOverride(PathIndex);
      Piece.Field(Piece.OverrideField(PathIndex)).ParseStored(Allowance);
    end;
    Edge := EdgeOf(Pattern, Run[Index].EdgeKey);
    // A locked edge stays as it is
    if SameRole and (Edge.Role <> Role) and not Pattern.IsLocked(Edge) then
      Pattern.SetEdgeRole(Edge, Role);
  end;
end;

// The old edges are only guides now, unless a piece still reads them; a
// locked one stays as it is
procedure RetireOldEdges(Pattern: TPattern; const Plan: TReplacePlan);
var
  Key: string;
  Each: TPieceObject;
  Edge: TEdgeObject;
  InUse: boolean;
begin
  for Key in Plan.OldKeys do
  begin
    Edge := EdgeOf(Pattern, Key);
    InUse := False;
    for Each in Pattern.PieceList do
      InUse := InUse or HasKey(Each.InputKeys, Key);
    if not InUse and not Pattern.IsLocked(Edge) then
      Pattern.SetEdgeRole(Edge, erConstruction);
  end;
end;

function ReplaceInOutline(Pattern: TPattern; Piece: TPieceObject; const EdgeIds: array of string; OtherWay: boolean;
  out Made: TOutlineReplaced): boolean;
var
  Chain: TEdgeChain;
  Plan: TReplacePlan;
  Index: integer;
begin
  Made := Default(TOutlineReplaced);
  if not Pattern.CheckUnlocked(Piece) then
    Exit(False);
  Pattern.Evaluate;
  if not CheckNewEdges(Pattern, Piece, EdgeIds) then
    Exit(False);
  // The corners, lengths and notches are read from the last evaluation
  if Piece.State <> esValid then
    Exit(Pattern.SetError(Format(rsReplaceEdgeProblem, [Piece.DisplayName, Piece.Message])));
  if not BuildChain(Pattern, EdgeIds, Chain) or not ChooseRun(Pattern, Piece, Chain, OtherWay, Plan) or not
    CheckFold(Pattern, Piece, Plan) or not CheckSeams(Pattern, Piece, Plan) then
    Exit(False);
  PlanNotches(Pattern, Piece, Plan);
  Pattern.ForgetGraph;
  Made.OldKeys := Plan.OldKeys;
  ReplacePath(Pattern, Piece, Plan);
  if not MoveNotches(Pattern, Piece, Plan, Made) then
    Exit(False);
  MoveEdgeSettings(Pattern, Piece, Plan, Made);
  RetireOldEdges(Pattern, Plan);
  for Index := 0 to Pattern.ObjectCount - 1 do
    if Pattern.Objects[Index] is TSeamObject then
      TSeamObject(Pattern.Objects[Index]).ReplaceEntries(Piece.Key, Plan.OldKeys, Plan.NewKeys);
  // The piece may now read edges further down the file
  Pattern.OrderObjectsByInputs;
  Result := True;
end;

end.
