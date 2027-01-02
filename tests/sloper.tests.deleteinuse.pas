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

// Deleting what others use: with its users, or with them detached.
unit Sloper.Tests.DeleteInUse;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.DeleteInUse, Sloper.Core.Draft, Sloper.Core.Geometry, Sloper.Core.Pattern,
  Sloper.Core.Piece;

type
  TTestDeleteInUse = class(TPatternTestCase)
  private
    FEdges: array[0..3] of string;
    function Off(const AName, Base, DX, DY: string): string;
    function Square: TPieceObject;
    function Plan(const Keys: array of string; Choice: TInUseChoice): TDeletePlan;
    function Apply(const Keys: array of string; Choice: TInUseChoice): TDeletePlan;
    procedure AssertGone(const Keys: array of string);
    procedure AssertRefusedPlan(const Keys: array of string; Choice: TInUseChoice; const Message: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNotInUse;
    procedure TestMarkingOnlyIsNotInUse;
    procedure TestDeleteTakesChain;
    procedure TestDeleteTakesVariableUsers;
    procedure TestDeleteKeepsNote;
    procedure TestDeleteKeepsPieceWithoutNotch;
    procedure TestDeleteTakesPieceAndSeam;
    procedure TestDeleteCircle;
    procedure TestDeletePlanChangesNothing;
    procedure TestDetachChain;
    procedure TestDetachChainKeepsFormulas;
    procedure TestDetachChainKeepsConditions;
    procedure TestDetachDistance;
    procedure TestDetachDirectionless;
    procedure TestDeleteTakesDistanceUsers;
    procedure TestDetachChainThroughTwo;
    procedure TestDetachPolarBase;
    procedure TestDetachToFree;
    procedure TestDetachInches;
    procedure TestDetachFormula;
    procedure TestDetachNegativeValue;
    procedure TestDetachVariable;
    procedure TestDetachNote;
    procedure TestDetachNoteValue;
    procedure TestDetachNotchMarkingGrain;
    procedure TestDetachTakesWhatNeedsIt;
    procedure TestDetachAlongEdge;
    procedure TestDetachTakesTransform;
    procedure TestDetachOutlineRefused;
    procedure TestDetachPieceOfSeamRefused;
    procedure TestDetachNoPlaceRefused;
    procedure TestDetachNoValueRefused;
    procedure TestLockedUserRefused;
    procedure TestLockedSelectionRefused;
    procedure TestCopyRefused;
    procedure TestRepeat;
    procedure TestConvertKeepsButtonhole;
    procedure TestSavesAndLoads;
  end;

implementation

uses
  SysUtils, StrUtils, Sloper.Core.EvalTypes, Sloper.Core.Note, Sloper.Core.PatternFile, Sloper.Core.PieceDetect, Sloper.Core.Seam, Sloper.Core.Transform,
  Sloper.Core.Units;

procedure TTestDeleteInUse.SetUp;
begin
  inherited SetUp;
end;

procedure TTestDeleteInUse.TearDown;
begin
  inherited TearDown;
end;

function TTestDeleteInUse.Off(const AName, Base, DX, DY: string): string;
var
  Point: TOffsetPoint;
begin
  Point := FPattern.AddOffsetPoint(AName, Base, omCartesian, DX, DY);
  AssertNotNull(FPattern.LastError, Point);
  Result := Point.Key;
end;

// A piece 100 mm square from 0, 0, its corners A to D
function TTestDeleteInUse.Square: TPieceObject;
var
  Corners: array[0..3] of string;
  Path: TPiecePath;
  Err: string;
  Index: integer;
begin
  Corners[0] := AddPoint('A', 0, 0).Key;
  Corners[1] := AddPoint('B', 100, 0).Key;
  Corners[2] := AddPoint('C', 100, 100).Key;
  Corners[3] := AddPoint('D', 0, 100).Key;
  for Index := 0 to 3 do
    FEdges[Index] := FPattern.AddLine(Corners[Index], Corners[(Index + 1) mod 4], erOutline).Key;
  FPattern.Evaluate;
  AssertTrue(Err, DetectPiecePath(FPattern, Vec2(50, 50), Path, Err));
  Result := FPattern.AddPiece('Front', Path, '10');
  AssertNotNull(FPattern.LastError, Result);
end;

function TTestDeleteInUse.Plan(const Keys: array of string; Choice: TInUseChoice): TDeletePlan;
begin
  FPattern.Evaluate;
  Result := PlanDelete(FPattern, Keys, Choice);
end;

function TTestDeleteInUse.Apply(const Keys: array of string; Choice: TInUseChoice): TDeletePlan;
var
  Key: string;
begin
  Result := Plan(Keys, Choice);
  AssertEquals('', Result.Refusal);
  AssertTrue(FPattern.LastError, ApplyDelete(FPattern, Result));
  FPattern.Evaluate;
  AssertGone(Keys);
  for Key in Result.Detached do
    AssertNotNull('kept', FPattern.FindNode(Key));
end;

procedure TTestDeleteInUse.AssertGone(const Keys: array of string);
var
  Key: string;
begin
  for Key in Keys do
    AssertNull(Key + ' is gone', FPattern.FindNode(Key));
end;

procedure TTestDeleteInUse.AssertRefusedPlan(const Keys: array of string; Choice: TInUseChoice; const Message: string);
var
  Refused: TDeletePlan;
begin
  Refused := Plan(Keys, Choice);
  AssertEquals(Message, Refused.Refusal);
  AssertFalse('not applied', ApplyDelete(FPattern, Refused));
  AssertEquals(Message, FPattern.LastError);
  AssertNotNull(FPattern.FindNode(Keys[0]));
end;

procedure TTestDeleteInUse.TestNotInUse;
var
  A: string;
begin
  A := AddPoint('A', 0, 0).Key;
  AssertFalse('alone', Plan([A], iuDelete).InUse);
  AssertFalse('all its users selected', Plan([A, Off('B', A, '5', '0')], iuDetach).InUse);
  AssertTrue('used', Plan([A], iuDelete).InUse);
end;

procedure TTestDeleteInUse.TestMarkingOnlyIsNotInUse;
var
  Piece: TPieceObject;
  Spot: string;
begin
  Piece := Square;
  Spot := AddPoint('Spot', 50, 50).Key;
  AssertTrue(FPattern.LastError, FPattern.SetMarker(Spot, pmHole, '4'));
  AssertTrue(FPattern.LastError, FPattern.AddPointMarking(Piece, Spot) or (Piece.PointMarkingOf(Spot) >= 0));
  AssertFalse(Plan([Spot], iuDetach).InUse);
end;

procedure TTestDeleteInUse.TestDeleteTakesChain;
var
  A, B, C, LineAB, LineBC: string;
  Done: TDeletePlan;
begin
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '10', '0');
  C := Off('C', B, '0', '10');
  LineAB := FPattern.AddLine(A, B).Key;
  LineBC := FPattern.AddLine(B, C).Key;
  Done := Apply([B], iuDelete);
  AssertGone([C, LineAB, LineBC]);
  AssertEquals(3, Length(Done.AlsoDeleted));
  AssertEquals(0, Length(Done.Detached));
  AssertAt('A', A, 0, 0);
end;

procedure TTestDeleteInUse.TestDeleteTakesVariableUsers;
var
  Ease, Other, A, B: string;
begin
  Ease := FPattern.AddVariable('ease', '5').Key;
  Other := FPattern.AddVariable('other', '#ease * 2').Key;
  A := FPattern.AddFreePoint('A', '#other', '0').Key;
  B := AddPoint('B', 1, 1).Key;
  Apply([Ease], iuDelete);
  AssertGone([Other, A]);
  AssertAt('B', B, 1, 1);
end;

procedure TTestDeleteInUse.TestDeleteKeepsNote;
var
  A: string;
  Note: TNoteObject;
begin
  A := AddPoint('A', 10, 20).Key;
  Note := FPattern.AddNote('', 'Mind this', naPoint, A, '', '5', '5');
  AssertNotNull(FPattern.LastError, Note);
  AssertEquals(1, Length(Apply([A], iuDelete).Detached));
  Note := TNoteObject(FPattern.FindNode(Note.Key));
  AssertTrue('free', Note.Anchor = naFree);
  AssertPointsNear('where it was', Vec2(15, 25), Note.Position);
end;

procedure TTestDeleteInUse.TestDeleteKeepsPieceWithoutNotch;
var
  Piece: TPieceObject;
  N: string;
begin
  Piece := Square;
  N := AddPoint('N', 50, 0).Key;
  AssertTrue(FPattern.LastError, FPattern.AddPointNotch(Piece, N));
  AssertTrue(Plan([N], iuDelete).InUse);
  Apply([N], iuDelete);
  AssertEquals(0, Length(Piece.Notches));
end;

procedure TTestDeleteInUse.TestDeleteTakesPieceAndSeam;
var
  Piece: TPieceObject;
  Seam: TSeamObject;
  SideA, SideB: TSeamSide;
  PieceKey, SeamKey: string;
begin
  Piece := Square;
  SideA := [Default(TSeamEntry)];
  SideA[0].PieceKey := Piece.Key;
  SideA[0].EdgeKey := FEdges[0];
  SideB := Copy(SideA);
  SideB[0].EdgeKey := FEdges[2];
  Seam := FPattern.AddSeam('', SideA, SideB);
  AssertNotNull(FPattern.LastError, Seam);
  PieceKey := Piece.Key;
  SeamKey := Seam.Key;
  AssertRefusedPlan([FEdges[0]], iuDetach, Format(rsDeleteOutline, ['Front', FPattern.FindNode(FEdges[0]).DisplayName]));
  Apply([FEdges[0]], iuDelete);
  AssertGone([PieceKey, SeamKey]);
  AssertNotNull('its other lines stay', FPattern.FindNode(FEdges[1]));
end;

// Two variables reading each other, as a file made by hand can have
procedure TTestDeleteInUse.TestDeleteCircle;
var
  First, Second: string;
begin
  First := FPattern.AddVariable('first', '1').Key;
  Second := FPattern.AddVariable('second', '#first').Key;
  AssertTrue(FPattern.FindNode(First).Field(FPattern.FindNode(First).Fields[0].Name).ParseStored('{' + Second + '}'));
  Apply([First], iuDelete);
  AssertGone([Second]);
end;

procedure TTestDeleteInUse.TestDeletePlanChangesNothing;
var
  A, Before: string;
begin
  A := AddPoint('A', 0, 0).Key;
  Off('B', A, 'A.x + 5', '0');
  FPattern.Evaluate;
  Before := SavePatternToText(FPattern, False);
  Plan([A], iuDelete);
  Plan([A], iuDetach);
  AssertEquals(Before, SavePatternToText(FPattern, False));
end;

procedure TTestDeleteInUse.TestDetachChain;
var
  A, B, C, D, LineAB, LineBC, LineCD: string;
  Point: TOffsetPoint;
  Done: TDeletePlan;
begin
  A := AddPoint('A', 10, 10).Key;
  B := Off('B', A, '30', '5');
  C := Off('C', B, '0', '-20');
  D := Off('D', C, '7', '0');
  LineAB := FPattern.AddLine(A, B).Key;
  LineBC := FPattern.AddLine(B, C).Key;
  LineCD := FPattern.AddLine(C, D).Key;
  Done := Apply([B], iuDetach);
  AssertGone([LineAB, LineBC]);
  AssertNotNull(FPattern.FindNode(LineCD));
  AssertEquals('only C changed', 1, Length(Done.Detached));
  Point := TOffsetPoint(FPattern.FindNode(C));
  AssertEquals(A, Point.Base);
  AssertEquals('30', FPattern.FormulaText(Point, 'dx'));
  AssertEquals('-15', FPattern.FormulaText(Point, 'dy'));
  AssertAt('C', C, 40, -5);
  AssertAt('D', D, 47, -5);
end;

procedure TTestDeleteInUse.TestDetachChainKeepsFormulas;
var
  A, B, C: string;
begin
  FPattern.AddVariable('w', '40');
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '#w / 4', '3');
  C := Off('C', B, '-5', '#w - 1');
  Apply([B], iuDetach);
  AssertEquals('#w / 4 - 5', FPattern.FormulaText(FPattern.FindNode(C), 'dx'));
  AssertEquals('3 + #w - 1', FPattern.FormulaText(FPattern.FindNode(C), 'dy'));
  AssertAt('C', C, 5, 42);
end;

// Added up as whole values, not to one choice of a condition
procedure TTestDeleteInUse.TestDetachChainKeepsConditions;
var
  A, B, C: string;
begin
  FPattern.AddVariable('w', '40');
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '#w > 1 ? 10 : 20', '3');
  C := Off('C', B, '5', '-#w<1?1:2');
  Apply([B], iuDetach);
  AssertEquals('(#w > 1 ? 10 : 20) + 5', FPattern.FormulaText(FPattern.FindNode(C), 'dx'));
  AssertEquals('3 + (-#w<1?1:2)', FPattern.FormulaText(FPattern.FindNode(C), 'dy'));
  AssertAt('C', C, 15, 4);
end;

// The whole call becomes its value; a call on points that stay is kept
procedure TTestDeleteInUse.TestDetachDistance;
var
  A, B, C, D: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := AddPoint('B', 30, 40).Key;
  C := AddPoint('C', 0, -60).Key;
  D := Off('D', A, '1 + distance( A , B ) * 2', 'direction(A, C) + distance(A, C) + B.x');
  Apply([B], iuDetach);
  AssertEquals('1 + 50 * 2', FPattern.FormulaText(FPattern.FindNode(D), 'dx'));
  AssertEquals('direction(A, C) + distance(A, C) + 30', FPattern.FormulaText(FPattern.FindNode(D), 'dy'));
  AssertAt('D', D, 101, 180);
  AssertNotNull(FPattern.FindNode(C));
end;

// With both in one place there is no value to leave
procedure TTestDeleteInUse.TestDetachDirectionless;
var
  B: string;
  Point: TFreePoint;
begin
  AddPoint('A', 0, 0);
  B := AddPoint('B', 0, 0).Key;
  Point := AddPoint('C', 'direction(A, B)', '0');
  FPattern.Evaluate;
  AssertTrue('an error, not a crash', Point.State = esError);
  AssertRefusedPlan([B], iuDetach, Format(rsDeleteNoValue, ['C', 'B']));
end;

procedure TTestDeleteInUse.TestDeleteTakesDistanceUsers;
var
  B, C: string;
begin
  AddPoint('A', 0, 0);
  B := AddPoint('B', 30, 40).Key;
  C := AddPoint('C', 'distance(A, B)', '0').Key;
  Apply([B], iuDelete);
  AssertGone([B, C]);
end;

procedure TTestDeleteInUse.TestDetachChainThroughTwo;
var
  A, B, C, D: string;
begin
  FPattern.AddVariable('w', '40');
  A := AddPoint('A', 1, 2).Key;
  B := Off('B', A, '#w', '0');
  C := Off('C', B, '-#w / 4 + 2', '10');
  D := Off('D', C, '1', '1');
  Apply([B, C], iuDetach);
  AssertEquals(A, TOffsetPoint(FPattern.FindNode(D)).Base);
  AssertAt('D', D, 34, 13);
end;

procedure TTestDeleteInUse.TestDetachPolarBase;
var
  A, B, C: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := FPattern.AddOffsetPoint('B', A, omPolar, '10', '90').Key;
  C := Off('C', B, '4', '0');
  Apply([B], iuDetach);
  AssertEquals(A, TOffsetPoint(FPattern.FindNode(C)).Base);
  AssertAt('C', C, 4, -10);
end;

procedure TTestDeleteInUse.TestDetachToFree;
var
  A, B, C: string;
begin
  A := AddPoint('A', 3, 4).Key;
  B := Off('B', A, '5', '6');
  C := FPattern.AddBetweenPoint('C', A, B, amRatio, '0.5').Key;
  Apply([A], iuDetach);
  AssertTrue(FPattern.FindNode(B) is TFreePoint);
  AssertTrue(FPattern.FindNode(C) is TFreePoint);
  AssertEquals('keeps its name', 'B', FPattern.FindNode(B).DisplayName);
  AssertAt('B', B, 8, 10);
  AssertAt('C', C, 5.5, 7);
end;

procedure TTestDeleteInUse.TestDetachInches;
var
  A, B, C: string;
begin
  FPattern.Units := muInch;
  A := AddPoint('A', 1, 1).Key;
  B := Off('B', A, '1', '0');
  C := FPattern.AddFreePoint('C', 'A.x + 0.5', '0').Key;
  Apply([A], iuDetach);
  AssertAt('B', B, 50.8, 25.4);
  AssertEquals('1 + 0.5', FPattern.FormulaText(FPattern.FindNode(C), 'x'));
  AssertAt('C', C, 38.1, 0);
end;

procedure TTestDeleteInUse.TestDetachFormula;
var
  A, B, Line, C: string;
begin
  FPattern.AddVariable('w', '40');
  A := AddPoint('A', 0, 0).Key;
  B := AddPoint('B', 30, 40).Key;
  Line := FPattern.AddLine(A, B, erConstruction, 'L').Key;
  C := FPattern.AddFreePoint('C', 'L.length / 2 + #w', 'L.length + L.length').Key;
  Apply([Line], iuDetach);
  AssertEquals('50 / 2 + #w', FPattern.FormulaText(FPattern.FindNode(C), 'x'));
  AssertEquals('50 + 50', FPattern.FormulaText(FPattern.FindNode(C), 'y'));
  AssertAt('C', C, 65, 100);
end;

procedure TTestDeleteInUse.TestDetachNegativeValue;
var
  A, C: string;
begin
  A := AddPoint('A', -3, 0).Key;
  C := FPattern.AddFreePoint('C', 'A.x ^ 2', 'A.x').Key;
  Apply([A], iuDetach);
  AssertEquals('(-3) ^ 2', FPattern.FormulaText(FPattern.FindNode(C), 'x'));
  AssertEquals('-3', FPattern.FormulaText(FPattern.FindNode(C), 'y'));
  AssertAt('C', C, 9, -3);
end;

procedure TTestDeleteInUse.TestDetachVariable;
var
  Ease, Wide, A: string;
begin
  Ease := FPattern.AddVariable('ease', '5').Key;
  Wide := FPattern.AddVariable('wide', '#ease * 2').Key;
  A := FPattern.AddFreePoint('A', '#wide + #ease', '0').Key;
  Apply([Ease], iuDetach);
  AssertEquals('5 * 2', FPattern.FormulaText(FPattern.FindNode(Wide), FPattern.FindNode(Wide).Fields[0].Name));
  AssertEquals('#wide + 5', FPattern.FormulaText(FPattern.FindNode(A), 'x'));
  AssertAt('A', A, 15, 0);
end;

procedure TTestDeleteInUse.TestDetachNote;
var
  A, B, Line: string;
  Note: TNoteObject;
begin
  A := AddPoint('A', 0, 0).Key;
  B := AddPoint('B', 100, 0).Key;
  Line := FPattern.AddLine(A, B).Key;
  Note := FPattern.AddNote('', 'Hem', naEdge, Line, '0.5', '0', '8');
  AssertNotNull(FPattern.LastError, Note);
  Apply([A], iuDetach);
  AssertGone([Line]);
  AssertTrue('free', Note.Anchor = naFree);
  AssertPointsNear('where it was', Vec2(50, 8), Note.Position);
end;

procedure TTestDeleteInUse.TestDetachNoteValue;
var
  Ease: string;
  Note: TNoteObject;
begin
  Ease := FPattern.AddVariable('ease', '5').Key;
  Note := FPattern.AddNote('', 'Ease {=#ease}', naFree, '', '', '0', '0');
  AssertNotNull(FPattern.LastError, Note);
  Apply([Ease], iuDetach);
  AssertEquals('Ease {=5}', Note.StoredText);
end;

procedure TTestDeleteInUse.TestDetachNotchMarkingGrain;
var
  Piece: TPieceObject;
  N, G, Ease: string;
  Done: TDeletePlan;
begin
  Piece := Square;
  N := AddPoint('N', 50, 0).Key;
  G := AddPoint('G', 50, 20).Key;
  Ease := FPattern.AddVariable('sa', '12').Key;
  AssertTrue(FPattern.SetFormula(Piece, 'allowance', '#sa'));
  AssertTrue(FPattern.LastError, FPattern.AddPointNotch(Piece, N));
  AssertTrue(FPattern.LastError, FPattern.SetMarker(G, pmHole, '4'));
  AssertTrue(FPattern.LastError, FPattern.AddPointMarking(Piece, G) or (Piece.PointMarkingOf(G) >= 0));
  AssertTrue(FPattern.LastError, FPattern.SetGrainPoints(Piece, G, N));
  AssertTrue(FPattern.LastError, FPattern.SetAlignPoint(Piece, G));
  Done := Apply([N, G, Ease], iuDetach);
  AssertEquals(1, Length(Done.Detached));
  AssertEquals('notches', 0, Length(Piece.Notches));
  AssertEquals('markings', 0, Length(Piece.Markings));
  AssertTrue('no grainline', Piece.GrainKind = gkNone);
  AssertEquals('no align point', '', Piece.AlignPointKey);
  AssertEquals('12', FPattern.FormulaText(Piece, 'allowance'));
end;

procedure TTestDeleteInUse.TestDetachTakesWhatNeedsIt;
var
  A, B, Line, Curve, Circle, Offset, RepeatKey: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := AddPoint('B', 100, 0).Key;
  Line := FPattern.AddLine(A, B).Key;
  Curve := FPattern.AddCurve(A, B, '10', '20', '170', '20').Key;
  Circle := FPattern.AddCircle(A, '10').Key;
  Offset := FPattern.AddOffsetEdge(Line, '5', osLeft).Key;
  RepeatKey := FPattern.AddRepeatBetween('', A, B, '3', False).Key;
  Apply([A], iuDetach);
  AssertGone([Line, Curve, Circle, Offset, RepeatKey]);
  AssertAt('B', B, 100, 0);
end;

procedure TTestDeleteInUse.TestDetachAlongEdge;
var
  Line, On, A: string;
  First, Second: TSplitPart;
begin
  A := AddPoint('A', 0, 0).Key;
  Line := FPattern.AddLine(A, AddPoint('B', 100, 0).Key).Key;
  On := FPattern.AddAlongEdgePoint('P', Line, False, amLength, '30').Key;
  FPattern.Evaluate;
  AssertTrue(FPattern.LastError, FPattern.SplitEdge(Line, On, First, Second));
  Apply([Line], iuDetach);
  AssertTrue('free', FPattern.FindNode(On) is TFreePoint);
  AssertAt('On', On, 30, 0);
  AssertEquals('the parts went', 3, FPattern.ObjectCount);
end;

procedure TTestDeleteInUse.TestDetachTakesTransform;
var
  Spec: TTransformSpec;
  A, B, CopyKey, User: string;
  Transform: TTransformObject;
  Done: TDeletePlan;
begin
  A := AddPoint('A', 0, 0).Key;
  B := AddPoint('B', 10, 0).Key;
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Sources := [A, B];
  Spec.DX := '0';
  Spec.DY := '50';
  Transform := FPattern.AddTransform(Spec);
  AssertNotNull(FPattern.LastError, Transform);
  CopyKey := FPattern.CopiesOf(Transform)[1].Key;
  User := Off('U', CopyKey, '1', '1');
  Done := Apply([A], iuDetach);
  AssertEquals('the transform and its copies', 3, Length(Done.AlsoDeleted));
  AssertGone([CopyKey]);
  AssertAt('User', User, 11, 51);
  AssertAt('B', B, 10, 0);
end;

procedure TTestDeleteInUse.TestDetachOutlineRefused;
var
  A: string;
begin
  Square;
  A := FPattern.FindObject('A').Key;
  // The edge that would go with the point is the piece's
  AssertTrue(StartsStr('Front''s outline uses ', Plan([A], iuDetach).Refusal));
  AssertTrue('in use', Plan([A], iuDetach).InUse);
  Apply([A], iuDelete);
  AssertNull(FPattern.FindObject('Front'));
end;

procedure TTestDeleteInUse.TestDetachPieceOfSeamRefused;
var
  Piece: TPieceObject;
  Side, Other: TSeamSide;
  Seam: TSeamObject;
begin
  Piece := Square;
  Side := [Default(TSeamEntry)];
  Side[0].PieceKey := Piece.Key;
  Side[0].EdgeKey := FEdges[0];
  Other := Copy(Side);
  Other[0].EdgeKey := FEdges[2];
  Seam := FPattern.AddSeam('Side', Side, Other);
  AssertNotNull(FPattern.LastError, Seam);
  AssertRefusedPlan([Piece.Key], iuDetach, Format(rsDeleteSeam, ['Side', 'Front']));
end;

procedure TTestDeleteInUse.TestDetachNoPlaceRefused;
var
  A, B: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '1 / 0', '0');
  AssertRefusedPlan([A], iuDetach, Format(rsDeleteNoPlace, ['B']));
  Apply([A], iuDelete);
  AssertGone([B]);
end;

procedure TTestDeleteInUse.TestDetachNoValueRefused;
var
  Ease: string;
begin
  Ease := FPattern.AddVariable('ease', '1 / 0').Key;
  FPattern.AddFreePoint('A', '#ease', '0');
  AssertRefusedPlan([Ease], iuDetach, Format(rsDeleteNoValue, ['A', FPattern.FindNode(Ease).DisplayName]));
end;

procedure TTestDeleteInUse.TestLockedUserRefused;
var
  A, B: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '1', '0');
  AssertTrue(FPattern.SetLocked(FPattern.FindNode(B), True));
  AssertRefusedPlan([A], iuDetach, Format(rsDeleteUserLocked, ['B', 'A']));
  AssertRefusedPlan([A], iuDelete, Format(rsDeleteUserLocked, ['B', 'A']));
end;

procedure TTestDeleteInUse.TestLockedSelectionRefused;
var
  A: string;
begin
  A := AddPoint('A', 0, 0).Key;
  AssertTrue(FPattern.SetLocked(FPattern.FindNode(A), True));
  AssertRefusedPlan([A], iuDelete, Format(rsPatternLocked, ['A']));
end;

procedure TTestDeleteInUse.TestCopyRefused;
var
  Spec: TTransformSpec;
  Transform: TTransformObject;
begin
  Spec := Default(TTransformSpec);
  Spec.Kind := tkMove;
  Spec.Sources := [AddPoint('A', 0, 0).Key];
  Spec.DX := '10';
  Spec.DY := '0';
  Transform := FPattern.AddTransform(Spec);
  AssertRefusedPlan([FPattern.CopiesOf(Transform)[0].Key], iuDelete,
    Format(rsPatternCopyOfTransform, [FPattern.CopiesOf(Transform)[0].DisplayName, Transform.DisplayName]));
  AssertFalse('a transform goes with its copies', Plan([Transform.Key], iuDelete).InUse);
end;

procedure TTestDeleteInUse.TestRepeat;
var
  Made: TRepeatObject;
  Item, User, MadeKey: string;
begin
  Made := FPattern.AddRepeatBetween('R', AddPoint('A', 0, 0).Key, AddPoint('B', 40, 0).Key, '3', False);
  MadeKey := Made.Key;
  FPattern.Evaluate;
  Item := FPattern.UsePoint(Made.Item(2).Key);
  User := Off('U', Item, '0', '5');
  Apply([MadeKey], iuDetach);
  AssertGone([Item]);
  AssertAt('User', User, 20, 5);
end;

// The marker went with the point, but not a buttonhole's angle and offset
procedure TTestDeleteInUse.TestConvertKeepsButtonhole;
var
  A, B: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '5', '0');
  AssertTrue(FPattern.LastError, FPattern.SetMarker(B, pmButtonhole, '20'));
  AssertTrue(FPattern.LastError, FPattern.SetFormula(FPattern.FindNode(B), MARKER_ANGLE_FIELD, '30'));
  Apply([A], iuDetach);
  AssertEquals('30', FPattern.FormulaText(FPattern.FindNode(B), MARKER_ANGLE_FIELD));
  AssertNear('angle', 30, TPointObject(FPattern.FindNode(B)).MarkerAngle);
end;

procedure TTestDeleteInUse.TestSavesAndLoads;
var
  A, B, Text: string;
  Loaded: TPattern;
  Err: string;
begin
  A := AddPoint('A', 0, 0).Key;
  B := Off('B', A, '5', '0');
  FPattern.AddLine(B, Off('C', B, 'A.x + 1', '7'));
  Apply([A], iuDetach);
  Text := SavePatternToText(FPattern, False);
  Loaded := TPattern.Create;
  try
    AssertTrue(Err, LoadPatternFromText(Loaded, Text, Err));
    AssertEquals(Text, SavePatternToText(Loaded, False));
  finally
    FreeAndNil(Loaded);
  end;
end;

initialization
  RegisterTest(TTestDeleteInUse);

end.
