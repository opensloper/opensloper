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

// Seams: edges that are sewn together, and whether their lengths agree. A seam
// is made by the user; see Seams in the design document. No LCL dependency.
unit Sloper.Core.Seam;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.EvalTypes, Sloper.Core.Evaluator, Sloper.Core.Draft, Sloper.Core.Piece;

const
  SEAM_EASE_FIELD = 'ease';
  SEAM_TOLERANCE_FIELD = 'tolerance';
  DEFAULT_SEAM_EASE = '0';
  // Asks AddSeam for the pattern unit's starting tolerance (StartingLengths)
  DEFAULT_SEAM_TOLERANCE = '';

type
  TSeamEntry = record
    PieceKey, EdgeKey: string;
  end;

  // The pieces in order along the seam. A piece's edges next to each other in
  // the list may be in any order, as Walk puts them right.
  TSeamSide = array of TSeamEntry;

  // As TPattern.FindNode
  TFindNodeEvent = function(const Key: string): TEvalNode of object;

  // Ease is the length side B should have over side A. Side A runs the way
  // its pieces' paths run. Sewn edges normally run in opposite directions
  // around clockwise paths, so side B runs against its paths unless Reversed.
  TSeamObject = class(TDraftObject)
  private
    FSideA, FSideB: TSeamSide;
    FReversed: boolean;
    FLengthA, FLengthB, FEase, FTolerance: double;
    function SideLength(Context: TEvalContext; const Side: TSeamSide; out Total: double): TEvalState;
  public
    constructor Create(const AKey: string; const ASideA, ASideB: TSeamSide);
    function InputKeys: TStringArray; override;
    function TypeName: string; override;
    function HasProperty(const Prop: string): boolean; override;
    function PropertyValue(const Prop: string): double; override;
    function Compute(Context: TEvalContext): TEvalState; override;
    function FieldUnitKind(const AName: string): TFieldUnitKind; override;
    function UsesPiece(const PieceKey: string): boolean;
    function UsesEdge(const PieceKey, EdgeKey: string): boolean;
    // The piece's edge, split, becomes its parts, given in the order the
    // piece's path runs; each side takes them in its own direction
    procedure SplitEntry(const PieceKey, EdgeKey: string; const PathOrder: array of string);
    // How many of the piece's edges each side has
    procedure CountEntries(const PieceKey: string; const EdgeKeys: array of string; out OnSideA, OnSideB: integer);
    // The piece's edges OldKeys, all on one side, become the edges NewKeys,
    // given in the order the piece's path runs
    procedure ReplaceEntries(const PieceKey: string; const OldKeys, NewKeys: array of string);
    // The piece's edge leaves the seam, on whichever side it is
    procedure RemoveEntry(const PieceKey, EdgeKey: string);
    // The piece's two edges become one edge, where the first of them was
    procedure JoinEntries(const PieceKey, KeyA, KeyB, NewKey: string);
    // Length of side B over side A, from the last good evaluation
    function Difference: double;
    // How far Difference is from the ease; positive when side B is too long
    function Mismatch: double;
    // Whether the lengths are further apart than the tolerance allows
    function OutOfTolerance: boolean;
    // A side's edges in the order the seam runs along them: on each piece,
    // round its outline from where they leave the smallest gaps, so the seam
    // skips a dart but never jumps from one end of the side to the other. As
    // listed while a piece has no result.
    function Walk(FindNode: TFindNodeEvent; OnSideB: boolean): TSeamSide;
    // Turns side B round: its pieces in the other order, and Reversed
    procedure Flip;
    // Whether both sides are the same edges of pieces cut as mirrored pairs or
    // on a fold. The same ends then meet, so the seam has to be Reversed.
    function SewsMirrorImage(FindNode: TFindNodeEvent): boolean;
    // Whether the seam runs along this entry's edge from its start to its end
    function RunsForward(Piece: TPieceObject; const Entry: TSeamEntry; OnSideB: boolean): boolean;
    property SideA: TSeamSide read FSideA;
    property SideB: TSeamSide read FSideB;
    property Reversed: boolean read FReversed write FReversed;
    // From the last good evaluation
    property LengthA: double read FLengthA;
    property LengthB: double read FLengthB;
    property Ease: double read FEase;
    property Tolerance: double read FTolerance;
  end;

resourcestring
  rsSeamNotAPiece = '%s is not a piece';
  rsSeamNotInPiece = '%s is not part of %s';
  rsSeamOnFold = '%s is the fold of %s, so it cannot be in a seam';
  rsSeamNegativeTolerance = 'A seam''s tolerance cannot be negative';

implementation

uses
  Sloper.Core.Geometry;

constructor TSeamObject.Create(const AKey: string; const ASideA, ASideB: TSeamSide);
begin
  inherited Create(AKey);
  FSideA := Copy(ASideA);
  FSideB := Copy(ASideB);
  AddField(SEAM_EASE_FIELD);
  AddField(SEAM_TOLERANCE_FIELD);
end;

function TSeamObject.InputKeys: TStringArray;

  procedure AddSide(const Side: TSeamSide);
  var
    Entry: TSeamEntry;
    InputKey: string;
    Known: boolean;
  begin
    for Entry in Side do
    begin
      Known := False;
      for InputKey in Result do
        Known := Known or (InputKey = Entry.PieceKey);
      if not Known then
        System.Insert(Entry.PieceKey, Result, Length(Result));
    end;
  end;

begin
  Result := nil;
  AddSide(FSideA);
  AddSide(FSideB);
end;

function TSeamObject.TypeName: string;
begin
  Result := 'seam';
end;

function TSeamObject.HasProperty(const Prop: string): boolean;
begin
  Result := False;
end;

function TSeamObject.PropertyValue(const Prop: string): double;
begin
  Result := 0;
end;

function TSeamObject.SideLength(Context: TEvalContext; const Side: TSeamSide; out Total: double): TEvalState;
var
  Entry: TSeamEntry;
  Node: TEvalNode;
  Piece: TPieceObject;
begin
  Total := 0;
  for Entry in Side do
  begin
    Node := Context.FindNode(Entry.PieceKey);
    if not (Node is TPieceObject) then
      Exit(Fail(esError, Format(rsSeamNotAPiece, [Entry.PieceKey])));
    Piece := TPieceObject(Node);
    Node := Context.FindNode(Entry.EdgeKey);
    if not (Node is TEdgeObject) then
      Exit(Fail(esError, Format(rsDraftNotAnEdge, [Entry.EdgeKey])));
    if Piece.PathIndexOf(Entry.EdgeKey) < 0 then
      Exit(Fail(esInvalid, Format(rsSeamNotInPiece, [Node.DisplayName, Piece.DisplayName])));
    if Piece.FoldEdgeKey = Entry.EdgeKey then
      Exit(Fail(esInvalid, Format(rsSeamOnFold, [Node.DisplayName, Piece.DisplayName])));
    Total := Total + TEdgeObject(Node).Length;
  end;
  Result := esValid;
end;

function TSeamObject.Compute(Context: TEvalContext): TEvalState;
var
  FirstLength, SecondLength, EaseValue, ToleranceValue: double;
begin
  Result := SideLength(Context, FSideA, FirstLength);
  if Result <> esValid then
    Exit;
  Result := SideLength(Context, FSideB, SecondLength);
  if Result <> esValid then
    Exit;
  if not EvalLength(Context, SEAM_EASE_FIELD, EaseValue) or not EvalLength(Context, SEAM_TOLERANCE_FIELD, ToleranceValue) then
    Exit(esError);
  if ToleranceValue < 0 then
    Exit(Fail(esInvalid, rsSeamNegativeTolerance));
  FLengthA := FirstLength;
  FLengthB := SecondLength;
  FEase := EaseValue;
  FTolerance := ToleranceValue;
end;

function TSeamObject.UsesEdge(const PieceKey, EdgeKey: string): boolean;

  function InSide(const Side: TSeamSide): boolean;
  var
    Entry: TSeamEntry;
  begin
    Result := False;
    for Entry in Side do
      if (Entry.PieceKey = PieceKey) and (Entry.EdgeKey = EdgeKey) then
        Exit(True);
  end;

begin
  Result := InSide(FSideA) or InSide(FSideB);
end;

function TSeamObject.UsesPiece(const PieceKey: string): boolean;
var
  InputKey: string;
begin
  Result := False;
  for InputKey in InputKeys do
    if InputKey = PieceKey then
      Exit(True);
end;

function TSeamObject.Difference: double;
begin
  Result := FLengthB - FLengthA;
end;

function TSeamObject.Mismatch: double;
begin
  Result := Difference - FEase;
end;

function TSeamObject.OutOfTolerance: boolean;
begin
  Result := Abs(Mismatch) > FTolerance + DEFAULT_TOLERANCE;
end;

function TSeamObject.RunsForward(Piece: TPieceObject; const Entry: TSeamEntry; OnSideB: boolean): boolean;
var
  AlongPath: boolean;
begin
  AlongPath := not Piece.Path[Piece.PathIndexOf(Entry.EdgeKey)].Reversed;
  if OnSideB and not FReversed then
    Result := not AlongPath
  else
    Result := AlongPath;
end;

type
  // One edge of a side as its piece's path runs
  TWalkStep = record
    Entry: TSeamEntry;
    PathIndex: integer;
    First, Last: TVec2;
  end;

  TWalkStepArray = array of TWalkStep;

const
  // The order listed stands unless another leaves gaps this much smaller
  BETTER_WALK_SHARE = 0.5;

// The piece's steps in path order, so that the walk along the path starts, or
// the walk against it ends, at the first listed: False without a result
function PathSteps(FindNode: TFindNodeEvent; const Run: TSeamSide; Against: boolean; out Steps: TWalkStepArray): boolean;
var
  Node: TEvalNode;
  Piece: TPieceObject;
  Edge: TEdgeObject;
  Entry: TSeamEntry;
  Step: TWalkStep;
  Place, FirstPlace: integer;
begin
  Steps := nil;
  Node := FindNode(Run[0].PieceKey);
  if not (Node is TPieceObject) or not Node.HasResult then
    Exit(False);
  Piece := TPieceObject(Node);
  for Entry in Run do
  begin
    Node := FindNode(Entry.EdgeKey);
    Step.Entry := Entry;
    Step.PathIndex := Piece.PathIndexOf(Entry.EdgeKey);
    if (Step.PathIndex < 0) or not (Node is TEdgeObject) or not Node.HasResult then
      Exit(False);
    Edge := TEdgeObject(Node);
    if Piece.Path[Step.PathIndex].Reversed then
    begin
      Step.First := Edge.PointAtLength(Edge.Length);
      Step.Last := Edge.PointAtLength(0);
    end
    else
    begin
      Step.First := Edge.PointAtLength(0);
      Step.Last := Edge.PointAtLength(Edge.Length);
    end;
    Place := Length(Steps);
    while (Place > 0) and (Steps[Place - 1].PathIndex > Step.PathIndex) do
      Dec(Place);
    Insert(Step, Steps, Place);
  end;
  FirstPlace := 0;
  while Steps[FirstPlace].Entry.EdgeKey <> Run[0].EdgeKey do
    Inc(FirstPlace);
  if Against then
    FirstPlace := (FirstPlace + 1) mod Length(Steps);
  Steps := Concat(Copy(Steps, FirstPlace, Length(Steps)), Copy(Steps, 0, FirstPlace));
  Result := True;
end;

// One piece's edges, next to each other in a side, as the seam runs
function WalkRun(FindNode: TFindNodeEvent; const Run: TSeamSide; Against: boolean): TSeamSide;
var
  Steps: TWalkStepArray;
  Index, Start: integer;
  Gap, Largest, Total, LastGap: double;
begin
  if (Length(Run) < 2) or not PathSteps(FindNode, Run, Against, Steps) then
    Exit(Copy(Run));
  // The walk leaves out one gap between its edges, best the largest
  Start := 0;
  Total := 0;
  Largest := 0;
  LastGap := 0;
  for Index := 0 to High(Steps) do
  begin
    Gap := Distance(Steps[Index].Last, Steps[(Index + 1) mod Length(Steps)].First);
    Total := Total + Gap;
    if Gap > Largest then
    begin
      Largest := Gap;
      Start := (Index + 1) mod Length(Steps);
    end;
    LastGap := Gap;
  end;
  if Total - Largest > BETTER_WALK_SHARE * (Total - LastGap) - DEFAULT_TOLERANCE then
    Start := 0;
  Result := nil;
  SetLength(Result, Length(Steps));
  for Index := 0 to High(Steps) do
    if Against then
      Result[High(Result) - Index] := Steps[(Start + Index) mod Length(Steps)].Entry
    else
      Result[Index] := Steps[(Start + Index) mod Length(Steps)].Entry;
end;

function TSeamObject.Walk(FindNode: TFindNodeEvent; OnSideB: boolean): TSeamSide;
var
  Side: TSeamSide;
  Index, Next: integer;
begin
  if OnSideB then
    Side := FSideB
  else
    Side := FSideA;
  Result := nil;
  Index := 0;
  while Index <= High(Side) do
  begin
    Next := Index + 1;
    while (Next <= High(Side)) and (Side[Next].PieceKey = Side[Index].PieceKey) do
      Inc(Next);
    Result := Concat(Result, WalkRun(FindNode, Copy(Side, Index, Next - Index), OnSideB and not FReversed));
    Index := Next;
  end;
end;

procedure TSeamObject.Flip;
var
  Turned: TSeamSide;
  Index: integer;
begin
  Turned := nil;
  SetLength(Turned, Length(FSideB));
  for Index := 0 to High(FSideB) do
    Turned[Index] := FSideB[High(FSideB) - Index];
  FSideB := Turned;
  FReversed := not FReversed;
end;

function TSeamObject.SewsMirrorImage(FindNode: TFindNodeEvent): boolean;
var
  Entry, Other: TSeamEntry;
  Node: TEvalNode;
  Piece: TPieceObject;
  Shared: boolean;
begin
  if Length(FSideA) <> Length(FSideB) then
    Exit(False);
  for Entry in FSideA do
  begin
    Shared := False;
    for Other in FSideB do
      Shared := Shared or (Other.PieceKey = Entry.PieceKey) and (Other.EdgeKey = Entry.EdgeKey);
    Node := FindNode(Entry.PieceKey);
    if not Shared or not (Node is TPieceObject) then
      Exit(False);
    Piece := TPieceObject(Node);
    if not Piece.OnFold and not (Piece.Mirrored and (Piece.CutCount > 1)) then
      Exit(False);
  end;
  Result := True;
end;

function TSeamObject.FieldUnitKind(const AName: string): TFieldUnitKind;
begin
  if (AName = SEAM_EASE_FIELD) or (AName = SEAM_TOLERANCE_FIELD) then
    Result := fkLength
  else
    Result := inherited FieldUnitKind(AName);
end;

procedure TSeamObject.SplitEntry(const PieceKey, EdgeKey: string; const PathOrder: array of string);

  procedure SplitIn(var Side: TSeamSide; WithPath: boolean);
  var
    Index, Part: integer;
    Entry: TSeamEntry;
  begin
    for Index := High(Side) downto 0 do
      if (Side[Index].PieceKey = PieceKey) and (Side[Index].EdgeKey = EdgeKey) then
      begin
        Delete(Side, Index, 1);
        Entry.PieceKey := PieceKey;
        for Part := 0 to High(PathOrder) do
        begin
          if WithPath then
            Entry.EdgeKey := PathOrder[Part]
          else
            Entry.EdgeKey := PathOrder[High(PathOrder) - Part];
          Insert(Entry, Side, Index + Part);
        end;
      end;
  end;

begin
  SplitIn(FSideA, True);
  SplitIn(FSideB, FReversed);
end;

procedure TSeamObject.CountEntries(const PieceKey: string; const EdgeKeys: array of string; out OnSideA, OnSideB: integer);

  function CountIn(const Side: TSeamSide): integer;
  var
    Entry: TSeamEntry;
    EdgeKey: string;
  begin
    Result := 0;
    for Entry in Side do
      for EdgeKey in EdgeKeys do
        if (Entry.PieceKey = PieceKey) and (Entry.EdgeKey = EdgeKey) then
          Inc(Result);
  end;

begin
  OnSideA := CountIn(FSideA);
  OnSideB := CountIn(FSideB);
end;

procedure TSeamObject.ReplaceEntries(const PieceKey: string; const OldKeys, NewKeys: array of string);
var
  Index: integer;
begin
  // The first of them holds the place for the new edges
  for Index := 1 to High(OldKeys) do
    JoinEntries(PieceKey, OldKeys[0], OldKeys[Index], OldKeys[0]);
  SplitEntry(PieceKey, OldKeys[0], NewKeys);
end;

procedure TSeamObject.RemoveEntry(const PieceKey, EdgeKey: string);

  procedure RemoveIn(var Side: TSeamSide);
  var
    Index: integer;
  begin
    for Index := High(Side) downto 0 do
      if (Side[Index].PieceKey = PieceKey) and (Side[Index].EdgeKey = EdgeKey) then
        Delete(Side, Index, 1);
  end;

begin
  RemoveIn(FSideA);
  RemoveIn(FSideB);
end;

procedure TSeamObject.JoinEntries(const PieceKey, KeyA, KeyB, NewKey: string);

  procedure JoinIn(var Side: TSeamSide);
  var
    Index: integer;
    Found: boolean;
  begin
    Found := False;
    Index := 0;
    while Index <= High(Side) do
      if (Side[Index].PieceKey = PieceKey) and ((Side[Index].EdgeKey = KeyA) or (Side[Index].EdgeKey = KeyB)) then
      begin
        if Found then
          Delete(Side, Index, 1)
        else
        begin
          Side[Index].EdgeKey := NewKey;
          Found := True;
          Inc(Index);
        end;
      end
      else
        Inc(Index);
  end;

begin
  JoinIn(FSideA);
  JoinIn(FSideB);
end;

end.
