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

// Deleting objects that others use. PlanDelete works out, changing nothing,
// what else goes and what is kept when they are deleted with all that reads
// them, or with their users detached; ApplyDelete carries a plan out. A kept
// user stays where it is. No LCL dependency.
unit Sloper.Core.DeleteInUse;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Pattern;

type
  // What to do with an object's users: refuse to delete it, delete them too,
  // or detach them
  TInUseChoice = (iuRefuse, iuDelete, iuDetach);

  TDeletePlan = record
    // Whether anything outside the selection is deleted or changed, or stops
    // it; a piece that only loses a marking does not count
    InUse: boolean;
    // All that is deleted, the selection's first
    Doomed: TStringArray;
    // Deleted besides the selection, without a selected transform's copies
    AlsoDeleted: TStringArray;
    // Kept, but changed to stop reading what is deleted
    Detached: TStringArray;
    // Why it cannot be done, or ''
    Refusal: string;
  end;

const
  // As the Automation API names them
  IN_USE_CHOICE_NAMES: array[TInUseChoice] of string = ('refuse', 'delete', 'detach');

  // Keys are objects and variables; a repeat's first point stands for the repeat.
  // Choice is not iuRefuse. The pattern is evaluated.

  // Deleting takes everything that reads what is deleted, at any depth, but
  // keeps a note, and a piece whose outline loses no edge.

  // Detaching makes an offset point an offset from the first base left, across
  // and down, and any other point a free point; a formula takes the current
  // value of what it read; a note goes free; a piece loses the markings,
  // notches, grainline and align point that read it; a curve path loses an inner node. What
  // cannot do without it (a line with
  // no end, a part with no source) goes too. Refused for a piece's outline, a
  // seam's piece, and a user that has no place or value to keep.

// Both are refused for a locked user.
function PlanDelete(Pattern: TPattern; const Keys: array of string; Choice: TInUseChoice): TDeletePlan;
// Nothing but the plan's evaluation comes between. False with the reason in
// the pattern's LastError, when the change is to be cancelled.
function ApplyDelete(Pattern: TPattern; const Plan: TDeletePlan): boolean;

resourcestring
  rsDeleteOutline = '%0:s''s outline uses %1:s. Delete All removes %0:s too, but keeps its other lines.';
  rsDeleteSeam = '%0:s uses %1:s. Delete All removes %0:s too.';
  rsDeleteNoPlace = '%s has no place to keep';
  rsDeleteNoValue = '%s reads %s, which has no value to keep';
  rsDeleteUserLocked = '%s uses %s and is locked';

implementation

uses
  StrUtils, Generics.Collections, Sloper.Core.CurveNodes, Sloper.Core.Draft, Sloper.Core.EvalTypes, Sloper.Core.Evaluator, Sloper.Core.Formula,
  Sloper.Core.Geometry, Sloper.Core.Note, Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.Transform,
  Sloper.Core.Units, Sloper.Core.Variables;

const
  // Decimals of a formula's value or a point's place, in the pattern's unit,
  // so nothing kept moves visibly
  VALUE_DECIMALS = 6;
  PLACE_DECIMALS = 4;
  OFFSET_FIELDS: array[0..1] of string = ('dx', 'dy');
  FREE_FIELDS: array[0..1] of string = ('x', 'y');

type
  TKeySet = specialize TDictionary<string, boolean>;

  TPlanner = class
  private
    FPattern: TPattern;
    FChoice: TInUseChoice;
    FNodes: TEvalNodeArray;
    FReads: array of TStringArray;
    FDoomed: TKeySet;
    FPlan: TDeletePlan;
    procedure Doom(Node: TEvalNode);
    procedure Refuse(const Msg: string);
    function Target(const Key: string): TEvalNode;
    function ReadDoomed(Index: integer): string;
    procedure Decide(Node: TEvalNode; const Read: string);
    function CanLoseNodes(Path: TCurvePathObject): boolean;
    function DecideStays(Node: TEvalNode; const Read: string; out Reason: string): boolean;
  public
    constructor Create(APattern: TPattern; AChoice: TInUseChoice);
    destructor Destroy; override;
    function Make(const Keys: array of string): TDeletePlan;
  end;

  // A point made an offset from Base, or free when that is ''
  TPointChange = record
    Key, Base: string;
    Texts: array[0..1] of string;
  end;

  TFieldChange = record
    Key, Field, Text: string;
  end;

  TApplier = class
  private
    FPattern: TPattern;
    FDoomed: TKeySet;
    FPoints: array of TPointChange;
    FFields: array of TFieldChange;
    procedure ReadDetached(Node: TEvalNode);
    function PointChange(Point: TPointObject): TPointChange;
    function HasValues(Node: TEvalNode; const FieldName: string): boolean;
    function DetachedText(Node: TEvalNode; const FieldName: string): string;
    procedure DetachPiece(Piece: TPieceObject);
    function Detach(const Keys: TStringArray): boolean;
    function DeleteAll(const Keys: TStringArray): boolean;
  public
    constructor Create(APattern: TPattern; const Doomed: TStringArray);
    destructor Destroy; override;
    function Run(const Plan: TDeletePlan): boolean;
  end;

const
  // distance ( A , B )
  POINT_CALL_TOKENS = 6;

// The value a formula reads, in the pattern's unit
function ReferenceValue(Pattern: TPattern; const Ref: TFormulaReference; out Value: double): boolean;
var
  Node: TEvalNode;
begin
  Value := 0;
  Node := Pattern.FindNode(ReferenceKey(Ref));
  if not Assigned(Node) or (Node.State <> esValid) then
    Exit(False);
  if Node is TVariable then
    Value := TVariable(Node).Value
  else if (Node is TDraftObject) and TDraftObject(Node).HasProperty(Ref.Prop) then
  begin
    Value := TDraftObject(Node).PropertyValue(Ref.Prop);
    if IsLengthProperty(Ref.Prop) then
      Value := Value / MILLIMETRES_PER_UNIT[Pattern.Units];
  end
  else
    Exit(False);
  Result := True;
end;

// What distance(A, B) or direction(A, B), the shape's node Index, gives now
function PointCallValue(Pattern: TPattern; Formula: TFormula; const Shape: TFormulaShape; Index: integer; out Value: double): boolean;
var
  Names: array[0..1] of string;
  Side: integer;
  Node: TEvalNode;
begin
  Value := 0;
  for Side := 0 to 1 do
  begin
    Node := Pattern.FindNode(Formula.References[Shape[Shape[Index].Children[Side]].Reference].Id);
    if not (Node is TPointObject) or (Node.State <> esValid) then
      Exit(False);
    Names[Side] := TPointObject(Node).Name;
  end;
  Result := Pattern.EvaluateText(Format('%s(%s, %s)', [Shape[Index].FunctionName, Names[0], Names[1]]), Value);
end;

function IsPointCall(const Item: TFormulaShapeNode): boolean;
begin
  Result := (Item.Kind = fsFunction) and IsPointFunction(Item.FunctionName);
end;

// A doomed point the shape's node Index is given; '' for none
function DoomedArgument(Doomed: TKeySet; Formula: TFormula; const Shape: TFormulaShape; Index: integer): string;
var
  Child: integer;
begin
  for Child in Shape[Index].Children do
  begin
    Result := Formula.References[Shape[Child].Reference].Id;
    if Doomed.ContainsKey(Result) then
      Exit;
  end;
  Result := '';
end;

// The first thing the formula reads that is doomed and has no value to leave
// in its place; '' when there is none
function DoomedWithoutValue(Pattern: TPattern; Doomed: TKeySet; Formula: TFormula): string;
var
  Ref: TFormulaReference;
  Shape: TFormulaShape;
  Index: integer;
  Value: double;
  HasPoints: boolean;
begin
  HasPoints := False;
  for Ref in Formula.References do
    if Ref.Kind = rkPoint then
      HasPoints := True
    else if Doomed.ContainsKey(ReferenceKey(Ref)) and not ReferenceValue(Pattern, Ref, Value) then
      Exit(ReferenceKey(Ref));
  Result := '';
  if not HasPoints then
    Exit;
  Shape := Formula.Shape;
  for Index := 0 to High(Shape) do
    if IsPointCall(Shape[Index]) then
    begin
      Result := DoomedArgument(Doomed, Formula, Shape, Index);
      if (Result <> '') and not PointCallValue(Pattern, Formula, Shape, Index, Value) then
        Exit;
    end;
  Result := '';
end;

// A number as a formula, without an exponent
function NumberText(Value: double; Decimals: integer): string;
var
  Formats: TFormatSettings;
begin
  Formats := DefaultFormatSettings;
  Formats.DecimalSeparator := '.';
  Result := FormatFloat('0.' + StringOfChar('#', Decimals), Value, Formats);
  if Result = '-0' then
    Result := '0';
end;

function ReadsAsInput(Node: TEvalNode; Doomed: TKeySet): boolean;
var
  Key: string;
begin
  for Key in Node.InputKeys do
    if Doomed.ContainsKey(Key) then
      Exit(True);
  Result := False;
end;

{ TPlanner }

constructor TPlanner.Create(APattern: TPattern; AChoice: TInUseChoice);
var
  Index: integer;
begin
  inherited Create;
  FPattern := APattern;
  FChoice := AChoice;
  FPlan := Default(TDeletePlan);
  FDoomed := TKeySet.Create;
  FNodes := APattern.AllNodes;
  SetLength(FReads, Length(FNodes));
  for Index := 0 to High(FNodes) do
    FReads[Index] := FNodes[Index].DependencyKeys;
end;

destructor TPlanner.Destroy;
begin
  FreeAndNil(FDoomed);
  inherited Destroy;
end;

procedure TPlanner.Refuse(const Msg: string);
begin
  if FPlan.Refusal = '' then
    FPlan.Refusal := Msg;
end;

// A transform goes with its copies, and a repeat with its points
procedure TPlanner.Doom(Node: TEvalNode);
var
  Copied: TDraftObject;
  Item: TRepeatPoint;
begin
  if FDoomed.ContainsKey(Node.Key) then
    Exit;
  if CopyTransformKey(Node) <> '' then
  begin
    Doom(FPattern.FindNode(CopyTransformKey(Node)));
    if FDoomed.ContainsKey(Node.Key) then
      Exit;
  end;
  if FPattern.IsLocked(Node) then
    Refuse(Format(rsPatternLocked, [Node.DisplayName]));
  FDoomed.Add(Node.Key, True);
  Insert(Node.Key, FPlan.Doomed, Length(FPlan.Doomed));
  if Node is TTransformObject then
    for Copied in FPattern.CopiesOf(TTransformObject(Node)) do
      Doom(Copied);
  if Node is TRepeatObject then
    for Item in TRepeatObject(Node).UsedItems do
      FDoomed.AddOrSetValue(Item.Key, True);
end;

// What deleting Key deletes, or nil with the refusal set
function TPlanner.Target(const Key: string): TEvalNode;
begin
  Result := FPattern.FindNode(Key);
  if not ((Result is TVariable) or (Result is TDraftObject)) then
  begin
    Refuse(Format(rsPatternCannotDelete, [Key]));
    Exit(nil);
  end;
  if not (Result is TRepeatPoint) then
    Exit;
  if TRepeatPoint(Result).Index <> 1 then
  begin
    Refuse(Format(rsPatternRepeatItem, [Result.DisplayName]));
    Exit(nil);
  end;
  Result := TRepeatPoint(Result).Source;
end;

// The first doomed key the node reads, or ''
function TPlanner.ReadDoomed(Index: integer): string;
var
  Key: string;
begin
  for Key in FReads[Index] do
    if FDoomed.ContainsKey(Key) then
      Exit(Key);
  Result := '';
end;

// The path's nodes that go, each once
function DoomedNodes(Path: TCurvePathObject; Doomed: TKeySet): TStringArray;
var
  Key: string;
begin
  Result := nil;
  for Key in Path.NodeKeys do
    if Doomed.ContainsKey(Key) and (IndexStr(Key, Result) < 0) then
      Insert(Key, Result, Length(Result));
end;

// A path with only inner nodes gone runs on without them
function TPlanner.CanLoseNodes(Path: TCurvePathObject): boolean;
begin
  Result := not FDoomed.ContainsKey(Path.StartKey) and not FDoomed.ContainsKey(Path.EndKey) and
    (RemoveNodesRefusal(FPattern, Path, DoomedNodes(Path, FDoomed)) = '');
end;

// Whether the node can be kept without what it reads; Reason is why not when
// detaching is refused, '' when the node simply goes too
function TPlanner.DecideStays(Node: TEvalNode; const Read: string; out Reason: string): boolean;
var
  FieldIndex: integer;
  Missing: string;
  Entry: TPieceEdge;
  Replaced: boolean;
begin
  Reason := '';
  Replaced := False;
  if Node is TPieceObject then
  begin
    for Entry in TPieceObject(Node).Path do
      if FDoomed.ContainsKey(Entry.EdgeKey) then
      begin
        Reason := Format(rsDeleteOutline, [Node.DisplayName, FPattern.FindNode(Entry.EdgeKey).DisplayName]);
        Exit(False);
      end;
  end
  else if ReadsAsInput(Node, FDoomed) then
  begin
    if CopyTransformKey(Node) <> '' then
      Exit(False);
    if (Node is TCurvePathObject) and not CanLoseNodes(TCurvePathObject(Node)) then
      Exit(False);
    if Node is TSeamObject then
      Reason := Format(rsDeleteSeam, [Node.DisplayName, FPattern.FindNode(Read).DisplayName])
    else if ((Node is TPointObject) and (Node.State <> esValid)) or ((Node is TNoteObject) and not Node.HasResult) then
      Reason := Format(rsDeleteNoPlace, [Node.DisplayName]);
    if (Reason <> '') or not ((Node is TPointObject) or (Node is TNoteObject) or (Node is TCurvePathObject)) then
      Exit(False);
    Replaced := Node is TPointObject;
  end;
  for FieldIndex := 0 to Node.FieldCount - 1 do
  begin
    // A replaced point's place stands in for the formulas it had
    if Replaced and (IndexStr(Node.Fields[FieldIndex].Name, MARKER_FIELDS) < 0) then
      Continue;
    Missing := DoomedWithoutValue(FPattern, FDoomed, Node.Fields[FieldIndex].Formula);
    if Missing <> '' then
    begin
      Reason := Format(rsDeleteNoValue, [Node.DisplayName, FPattern.FindNode(Missing).DisplayName]);
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure TPlanner.Decide(Node: TEvalNode; const Read: string);
var
  Stays: boolean;
  Reason: string;
begin
  if FPattern.IsLocked(Node) then
    Refuse(Format(rsDeleteUserLocked, [Node.DisplayName, FPattern.FindNode(Read).DisplayName]));
  Stays := DecideStays(Node, Read, Reason);
  if FChoice = iuDelete then
    Stays := Stays and ((Node is TNoteObject) or (Node is TPieceObject))
  else if Reason <> '' then
  begin
    Refuse(Reason);
    Exit;
  end;
  if not Stays then
    Doom(Node);
end;

function TPlanner.Make(const Keys: array of string): TDeletePlan;
var
  Wanted: TEvalNodeArray;
  Node: TEvalNode;
  Key, Read: string;
  Index, Selected, Count: integer;

  function OnlyMarks(Piece: TEvalNode; const Reads: TStringArray): boolean;
  var
    ReadKey: string;
  begin
    for ReadKey in Reads do
      if FDoomed.ContainsKey(ReadKey) and not TPieceObject(Piece).UsesOnlyAsMarking(ReadKey) then
        Exit(False);
    Result := True;
  end;

begin
  Wanted := nil;
  for Key in Keys do
  begin
    Node := Target(Key);
    if not Assigned(Node) then
      Exit(FPlan);
    Insert(Node, Wanted, Length(Wanted));
  end;
  // A copy goes only with its transform, which the user is to choose
  for Node in Wanted do
    if CopyTransformKey(Node) = '' then
      Doom(Node);
  for Node in Wanted do
    if not FDoomed.ContainsKey(Node.Key) then
      Refuse(Format(rsPatternCopyOfTransform, [Node.DisplayName, FPattern.FindNode(CopyTransformKey(Node)).DisplayName]));
  if FPlan.Refusal <> '' then
    Exit(FPlan);
  Selected := Length(FPlan.Doomed);
  // Each thing that goes may be read by others, so until nothing more goes
  repeat
    Count := Length(FPlan.Doomed);
    for Index := 0 to High(FNodes) do
    begin
      Read := ReadDoomed(Index);
      if (Read <> '') and not FDoomed.ContainsKey(FNodes[Index].Key) then
        Decide(FNodes[Index], Read);
    end;
  until Length(FPlan.Doomed) = Count;
  FPlan.AlsoDeleted := Copy(FPlan.Doomed, Selected);
  FPlan.InUse := (Length(FPlan.AlsoDeleted) > 0) or (FPlan.Refusal <> '');
  for Index := 0 to High(FNodes) do
    if not FDoomed.ContainsKey(FNodes[Index].Key) and (ReadDoomed(Index) <> '') and not ((FNodes[Index] is TPieceObject) and
      OnlyMarks(FNodes[Index], FReads[Index])) then
      Insert(FNodes[Index].Key, FPlan.Detached, Length(FPlan.Detached));
  FPlan.InUse := FPlan.InUse or (Length(FPlan.Detached) > 0);
  Result := FPlan;
end;

{ TApplier }

constructor TApplier.Create(APattern: TPattern; const Doomed: TStringArray);
var
  Key: string;
  Node: TEvalNode;
  Item: TRepeatPoint;
begin
  inherited Create;
  FPattern := APattern;
  FDoomed := TKeySet.Create;
  for Key in Doomed do
  begin
    FDoomed.AddOrSetValue(Key, True);
    Node := FPattern.FindNode(Key);
    if Node is TRepeatObject then
      for Item in TRepeatObject(Node).UsedItems do
        FDoomed.AddOrSetValue(Item.Key, True);
  end;
end;

destructor TApplier.Destroy;
begin
  FreeAndNil(FDoomed);
  inherited Destroy;
end;

// Whether all the field's formula reads that is deleted has a value
function TApplier.HasValues(Node: TEvalNode; const FieldName: string): boolean;
begin
  Result := DoomedWithoutValue(FPattern, FDoomed, Node.Field(FieldName)) = '';
end;

// The field's formula in stored form, with values for what is deleted
function TApplier.DetachedText(Node: TEvalNode; const FieldName: string): string;
var
  Formula: TFormula;
  Shape: TFormulaShape;
  Index, Last, StartPos, Len, CallEnd, CallLen: integer;
  Value: double;
  ValueText: string;

// A point is read by the call it is given to
  function IsRead(const Item: TFormulaShapeNode): boolean;
  begin
    if Item.Kind = fsReference then
      Result := Formula.References[Item.Reference].Kind <> rkPoint
    else
      Result := IsPointCall(Item);
  end;

  // Whether what the node reads goes, with its value now
  function Goes(Item: integer; out Now: double): boolean;
  var
    Ref: TFormulaReference;
  begin
    if IsPointCall(Shape[Item]) then
      Exit((DoomedArgument(FDoomed, Formula, Shape, Item) <> '') and PointCallValue(FPattern, Formula, Shape, Item, Now));
    Ref := Formula.References[Shape[Item].Reference];
    Result := FDoomed.ContainsKey(ReferenceKey(Ref)) and ReferenceValue(FPattern, Ref, Now);
  end;

  // The reference, or call on points, whose token is the last before Limit
  function LastReference(Limit: integer): integer;
  var
    Candidate, Best, CandidatePos, CandidateLen: integer;
  begin
    Result := -1;
    Best := 0;
    for Candidate := 0 to High(Shape) do
      if IsRead(Shape[Candidate]) and Formula.StoredTokenSpan(Shape[Candidate].Token, CandidatePos, CandidateLen) and
        (CandidatePos < Limit) and (CandidatePos > Best) then
      begin
        Best := CandidatePos;
        Result := Candidate;
      end;
  end;

begin
  Formula := Node.Field(FieldName);
  Result := Formula.StoredText;
  Shape := Formula.Shape;
  // From the end, so the positions before it stay right
  Last := MaxInt;
  Index := LastReference(Last);
  while Index >= 0 do
  begin
    Formula.StoredTokenSpan(Shape[Index].Token, StartPos, Len);
    if Goes(Index, Value) then
    begin
      if IsPointCall(Shape[Index]) and Formula.StoredTokenSpan(Shape[Index].Token + POINT_CALL_TOKENS - 1, CallEnd, CallLen) then
        Len := CallEnd + CallLen - StartPos;
      ValueText := NumberText(Value, VALUE_DECIMALS);
      // A minus among other terms, or under a power
      if StartsStr('-', ValueText) and (Length(Shape) > 1) then
        ValueText := '(' + ValueText + ')';
      System.Delete(Result, StartPos, Len);
      System.Insert(ValueText, Result, StartPos);
    end;
    Last := StartPos;
    Index := LastReference(Last);
  end;
end;

// Two formulas added; a negative number is taken away instead
function Sum(const First, Second: string): string;
var
  Added: string;
begin
  Added := FormulaTerm(Second);
  if Second = '0' then
    Result := First
  else if First = '0' then
    Result := Second
  else if not StartsStr('-', Added) then
    Result := FormulaTerm(First) + ' + ' + Added
  else if Added.IndexOfAny([' ', '+', '*', '/', '^']) < 0 then
    Result := FormulaTerm(First) + ' - ' + System.Copy(Added, 2, Length(Added))
  else
    Result := FormulaTerm(First) + ' + (' + Added + ')';
end;

// An offset from the first base that stays, across and down: its formulas and
// its old bases' added up, or numbers when any of them is not across and down
// or all are numbers; a free point when a base that goes is no offset
function TApplier.PointChange(Point: TPointObject): TPointChange;
var
  Hop: TEvalNode;
  Place: TVec2;
  Plain, AllNumbers: boolean;
  Axis: integer;
  Scale: double;
begin
  Result := Default(TPointChange);
  Result.Key := Point.Key;
  Result.Texts[0] := '0';
  Result.Texts[1] := '0';
  Plain := False;
  AllNumbers := True;
  Hop := Point;
  repeat
    if not (Hop is TOffsetPoint) then
      Break;
    if TOffsetPoint(Hop).Mode <> omCartesian then
      Plain := True
    else
      for Axis := 0 to High(OFFSET_FIELDS) do
      begin
        AllNumbers := AllNumbers and Hop.Field(OFFSET_FIELDS[Axis]).IsLiteral;
        Plain := Plain or not HasValues(Hop, OFFSET_FIELDS[Axis]);
        Result.Texts[Axis] := Sum(DetachedText(Hop, OFFSET_FIELDS[Axis]), Result.Texts[Axis]);
      end;
    Result.Base := TOffsetPoint(Hop).Base;
    Hop := FPattern.FindNode(Result.Base);
  until not FDoomed.ContainsKey(Result.Base);
  if FDoomed.ContainsKey(Result.Base) or not (Hop is TPointObject) or (Hop.State <> esValid) then
    Result.Base := '';
  if (Result.Base <> '') and not Plain and not AllNumbers then
    Exit;
  Place := Point.Position;
  if Result.Base <> '' then
    Place := Place - TPointObject(Hop).Position;
  Scale := MILLIMETRES_PER_UNIT[FPattern.Units];
  Result.Texts[0] := NumberText(Place.X / Scale, PLACE_DECIMALS);
  Result.Texts[1] := NumberText(Place.Y / Scale, PLACE_DECIMALS);
end;

// What a kept node changes to, read before anything is changed
procedure TApplier.ReadDetached(Node: TEvalNode);
var
  Index: integer;
  Change: TFieldChange;
begin
  for Index := 0 to Node.FieldCount - 1 do
  begin
    Change.Key := Node.Key;
    Change.Field := Node.Fields[Index].Name;
    Change.Text := DetachedText(Node, Change.Field);
    if Change.Text <> Node.Fields[Index].Formula.StoredText then
      Insert(Change, FFields, Length(FFields));
  end;
  if (Node is TPointObject) and ReadsAsInput(Node, FDoomed) then
    Insert(PointChange(TPointObject(Node)), FPoints, Length(FPoints));
end;

procedure TApplier.DetachPiece(Piece: TPieceObject);
var
  Index: integer;
begin
  if (Piece.GrainKind = gkPoints) and (FDoomed.ContainsKey(Piece.GrainStartKey) or FDoomed.ContainsKey(Piece.GrainEndKey)) then
    FPattern.ClearGrain(Piece);
  if FDoomed.ContainsKey(Piece.AlignPointKey) then
    Piece.AlignPointKey := '';
  for Index := High(Piece.Notches) downto 0 do
    if FDoomed.ContainsKey(Piece.Notches[Index].PointKey) then
      Piece.RemoveNotch(Index);
  for Index := High(Piece.Markings) downto 0 do
    if FDoomed.ContainsKey(Piece.Markings[Index].PointKey) or FDoomed.ContainsKey(Piece.Markings[Index].EdgeKey) then
      Piece.RemoveMarking(Index);
end;

function TApplier.Detach(const Keys: TStringArray): boolean;
var
  Key: string;
  Node: TEvalNode;
  Field: TFieldChange;
  Change: TPointChange;
  NewPoint: TPointObject;
begin
  for Key in Keys do
    ReadDetached(FPattern.FindNode(Key));
  for Field in FFields do
    if not FPattern.FindNode(Field.Key).Field(Field.Field).ParseStored(Field.Text) then
      Exit(FPattern.SetError(FPattern.FindNode(Field.Key).Field(Field.Field).ErrorMessage));
  for Change in FPoints do
  begin
    if Change.Base = '' then
    begin
      NewPoint := TFreePoint.Create(Change.Key);
      if not FPattern.ReplacePoint(TPointObject(FPattern.FindNode(Change.Key)), NewPoint, FREE_FIELDS, Change.Texts) then
        Exit(False);
    end
    else
    begin
      NewPoint := TOffsetPoint.Create(Change.Key, Change.Base, omCartesian);
      if not FPattern.ReplacePoint(TPointObject(FPattern.FindNode(Change.Key)), NewPoint, OFFSET_FIELDS, Change.Texts) then
        Exit(False);
    end;
  end;
  for Key in Keys do
  begin
    Node := FPattern.FindNode(Key);
    if Node is TPieceObject then
      DetachPiece(TPieceObject(Node))
    else if (Node is TCurvePathObject) and ReadsAsInput(Node, FDoomed) then
    begin
      if not Assigned(FPattern.RemoveNodes(TCurvePathObject(Node), DoomedNodes(TCurvePathObject(Node), FDoomed))) then
        Exit(False);
    end
    else if (Node is TNoteObject) and FDoomed.ContainsKey(TNoteObject(Node).AnchorKey) and not FPattern.MakeNoteFree(TNoteObject(Node)) then
      Exit(False);
  end;
  FPattern.ForgetGraph;
  Result := True;
end;

// Users first. What reads itself through formulas has no first, so the
// formulas of all that goes are emptied of what they read.
function TApplier.DeleteAll(const Keys: TStringArray): boolean;
var
  Left: TStringArray;
  Key: string;
  Node: TEvalNode;
  Index, Before: integer;
begin
  for Key in Keys do
  begin
    Node := FPattern.FindNode(Key);
    for Index := 0 to Node.FieldCount - 1 do
      if Length(Node.Fields[Index].Formula.References) > 0 then
        Node.Fields[Index].Formula.ParseStored('0');
  end;
  // Copies go with their transform
  Left := nil;
  for Index := 0 to FPattern.ObjectCount - 1 do
    if FDoomed.ContainsKey(FPattern.Objects[Index].Key) and (CopyTransformKey(FPattern.Objects[Index]) = '') then
      Insert(FPattern.Objects[Index].Key, Left, Length(Left));
  for Key in Keys do
    if FPattern.FindNode(Key) is TVariable then
      Insert(Key, Left, 0);
  Result := True;
  while Length(Left) > 0 do
  begin
    Before := Length(Left);
    for Index := High(Left) downto 0 do
      if FPattern.Delete(FPattern.FindNode(Left[Index])) then
        System.Delete(Left, Index, 1);
    if Length(Left) = Before then
      Exit(False);
  end;
end;

function TApplier.Run(const Plan: TDeletePlan): boolean;
begin
  Result := Detach(Plan.Detached) and DeleteAll(Plan.Doomed);
end;

function PlanDelete(Pattern: TPattern; const Keys: array of string; Choice: TInUseChoice): TDeletePlan;
var
  Planner: TPlanner;
begin
  Planner := TPlanner.Create(Pattern, Choice);
  try
    Result := Planner.Make(Keys);
  finally
    FreeAndNil(Planner);
  end;
end;

function ApplyDelete(Pattern: TPattern; const Plan: TDeletePlan): boolean;
var
  Applier: TApplier;
begin
  if Plan.Refusal <> '' then
    Exit(Pattern.SetError(Plan.Refusal));
  Applier := TApplier.Create(Pattern, Plan.Doomed);
  try
    Result := Applier.Run(Plan);
  finally
    FreeAndNil(Applier);
  end;
end;

end.
