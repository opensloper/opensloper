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

// Moving a selection as one shape: what moves, what follows, what refuses,
// and the rounding
unit Sloper.Tests.SelectionDrag;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Drag,
  Sloper.Core.Note, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Units, Sloper.Editor.SelectionDrag;

type
  TTestSelectionDrag = class(TPatternTestCase)
  private
    FDrag: TSelectionDrag;
    FReason: string;
    // Free points A (0, 0), B (100, 0) and C (100, 100), and the line AB
    FA, FB, FC, FAB: string;
    function StartDrag(const Selection: array of string; const PressKey: string; KeepFormulas: boolean = False): boolean;
    // Moves and works the pattern out, as each step of a drag
    procedure MoveTo(DX, DY: double);
    procedure AssertAnchorAt(const Msg, Key: string; X, Y: double);
    procedure AssertFormula(const Key, FieldName, Text: string);
    procedure AssertRefused(const Selection: array of string; const Reason: string; KeepFormulas: boolean = False);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestWhatDragsSelection;
    procedure TestStartChangesNothing;
    procedure TestMovesPointsTogether;
    procedure TestKeepsShapeOffStep;
    procedure TestInchesLandOnStep;
    procedure TestSuffixKept;
    procedure TestLineMovesItsEnds;
    procedure TestSelectedEndMovesOnce;
    procedure TestCurvePathMovesItsNodes;
    procedure TestCircleMovesItsCentre;
    procedure TestSplitPartMovesWholeEdge;
    procedure TestOffsetPointFollows;
    procedure TestFollowsThroughUnselected;
    procedure TestOffsetFromUnselectedMoves;
    procedure TestPolarMoves;
    procedure TestFormulaReadingCoordinateFollows;
    procedure TestCrossingLeftToFollow;
    procedure TestOnlyPlacedRefused;
    procedure TestOffsetEdgeRefused;
    procedure TestLockedRefused;
    procedure TestLockedEdgeRefused;
    procedure TestLockedFollowerAllowed;
    procedure TestFormulaRefused;
    procedure TestFormulaFollowerAllowed;
    procedure TestKeepFormulas;
    procedure TestOneAxis;
    procedure TestAxesBlockedByTwoPointsRefused;
    procedure TestAlongEdgeFollowsOrSlides;
    procedure TestNoteMovesOrFollows;
    procedure TestSinglePointAsOnItsOwn;
    procedure TestBackAgain;
  end;

implementation

procedure TTestSelectionDrag.SetUp;
begin
  inherited SetUp;
  FA := FPattern.AddFreePoint('A', '0', '0').Key;
  FB := FPattern.AddFreePoint('B', '100', '0').Key;
  FC := FPattern.AddFreePoint('C', '100', '100').Key;
  FAB := FPattern.AddLine(FA, FB, erOutline).Key;
  FPattern.Evaluate;
end;

procedure TTestSelectionDrag.TearDown;
begin
  inherited TearDown;
  FreeAndNil(FDrag);
end;

function TTestSelectionDrag.StartDrag(const Selection: array of string; const PressKey: string; KeepFormulas: boolean): boolean;
var
  Keys: TStringArray;
  Key: string;
begin
  Keys := nil;
  for Key in Selection do
    Insert(Key, Keys, Length(Keys));
  FPattern.Evaluate;
  FreeAndNil(FDrag);
  FDrag := TSelectionDrag.Create(FPattern);
  Result := FDrag.Start(Keys, PressKey, KeepFormulas, FReason);
end;

procedure TTestSelectionDrag.MoveTo(DX, DY: double);
begin
  AssertTrue('moves, else ' + FReason, FDrag.MoveTo(Vec2(DX, DY), FReason));
  FPattern.Evaluate;
end;

procedure TTestSelectionDrag.AssertAnchorAt(const Msg, Key: string; X, Y: double);
var
  At: TVec2;
begin
  DragAnchor(FPattern.FindNode(Key), At);
  AssertNear(Msg + ' across', X, At.X);
  AssertNear(Msg + ' down', Y, At.Y);
end;

procedure TTestSelectionDrag.AssertFormula(const Key, FieldName, Text: string);
begin
  AssertEquals(FieldName, Text, FPattern.FormulaText(FPattern.FindNode(Key), FieldName));
end;

procedure TTestSelectionDrag.AssertRefused(const Selection: array of string; const Reason: string; KeepFormulas: boolean);
var
  Before: string;
begin
  Before := SavePatternToText(FPattern, False);
  AssertFalse('refused', StartDrag(Selection, Selection[0], KeepFormulas));
  AssertEquals(Reason, FReason);
  AssertEquals('nothing changed', Before, SavePatternToText(FPattern, False));
end;

procedure TTestSelectionDrag.TestWhatDragsSelection;
begin
  AssertFalse('nothing selected', DragsSelection(FPattern, nil, FA));
  AssertFalse('not selected', DragsSelection(FPattern, [FA, FB], FC));
  AssertFalse('one point is dragged as ever', DragsSelection(FPattern, [FA], FA));
  AssertTrue('one of several', DragsSelection(FPattern, [FA, FB], FA));
  AssertTrue('an edge', DragsSelection(FPattern, [FAB], FAB));
  AssertFalse('an edge not selected', DragsSelection(FPattern, [FA, FB], FAB));
end;

procedure TTestSelectionDrag.TestStartChangesNothing;
var
  Before, Path: string;
begin
  Path := FPattern.AddOffsetPoint('P', FC, omPolar, '2in', '30').Key;
  FPattern.AddFreePoint('Q', 'C.x + 10', '3.14159');
  FPattern.Evaluate;
  Before := SavePatternToText(FPattern, False);
  AssertTrue(StartDrag([FA, FB, FC, Path], FA));
  AssertEquals('as it was', Before, SavePatternToText(FPattern, False));
  AssertAnchorAt('and worked out', FC, 100, 100);
end;

procedure TTestSelectionDrag.TestMovesPointsTogether;
begin
  AssertTrue(StartDrag([FA, FC], FA));
  MoveTo(10.04, -5.02);
  AssertAnchorAt('A, on the step', FA, 10, -5);
  AssertAnchorAt('C with it', FC, 110, 95);
  AssertAnchorAt('B stays', FB, 100, 0);
end;

procedure TTestSelectionDrag.TestKeepsShapeOffStep;
var
  Odd: string;
begin
  Odd := FPattern.AddFreePoint('P', '3.14159', '2.71828').Key;
  AssertTrue(StartDrag([FA, Odd], FA));
  MoveTo(10.04, 0);
  AssertFormula(FA, 'x', '10');
  AssertFormula(Odd, 'x', '13.14159');
  AssertFormula(Odd, 'y', '2.71828');
end;

procedure TTestSelectionDrag.TestInchesLandOnStep;
begin
  FPattern.Units := muInch;
  AssertTrue(StartDrag([FA, FB], FA));
  MoveTo(25.5, 0);
  AssertFormula(FA, 'x', '1');
  AssertFormula(FB, 'x', '101');
end;

procedure TTestSelectionDrag.TestSuffixKept;
var
  Metric: string;
begin
  Metric := FPattern.AddFreePoint('P', '2cm', '0').Key;
  AssertTrue(StartDrag([FA, Metric], FA));
  MoveTo(5, 0);
  AssertFormula(Metric, 'x', '2.5cm');
end;

procedure TTestSelectionDrag.TestLineMovesItsEnds;
begin
  AssertTrue(StartDrag([FAB], FAB));
  MoveTo(5, 7);
  AssertAnchorAt('A', FA, 5, 7);
  AssertAnchorAt('B', FB, 105, 7);
  AssertAnchorAt('C stays', FC, 100, 100);
end;

procedure TTestSelectionDrag.TestSelectedEndMovesOnce;
begin
  AssertTrue(StartDrag([FAB, FA, FB], FAB));
  MoveTo(5, 7);
  AssertAnchorAt('A', FA, 5, 7);
  AssertAnchorAt('B', FB, 105, 7);
end;

procedure TTestSelectionDrag.TestCurvePathMovesItsNodes;
var
  Path: string;
begin
  Path := FPattern.AddCurvePath([FA, FB, FC], ['0', '0', '0'], ['10', '10', '10'], ['10', '10', '10']).Key;
  AssertTrue(StartDrag([Path], Path));
  MoveTo(5, 7);
  AssertAnchorAt('A', FA, 5, 7);
  AssertAnchorAt('B', FB, 105, 7);
  AssertAnchorAt('C', FC, 105, 107);
end;

procedure TTestSelectionDrag.TestCircleMovesItsCentre;
var
  Circle: string;
begin
  Circle := FPattern.AddCircle(FC, '20').Key;
  AssertTrue(StartDrag([Circle], Circle));
  MoveTo(5, 7);
  AssertAnchorAt('its centre', FC, 105, 107);
end;

procedure TTestSelectionDrag.TestSplitPartMovesWholeEdge;
var
  Middle: string;
  First, Second: TSplitPart;
begin
  Middle := FPattern.AddAlongEdgePoint('M', FAB, False, amRatio, '0.5').Key;
  FPattern.Evaluate;
  AssertTrue(FPattern.SplitEdge(FAB, Middle, First, Second));
  AssertTrue(StartDrag([First.Key], First.Key));
  MoveTo(5, 7);
  AssertAnchorAt('A', FA, 5, 7);
  AssertAnchorAt('B', FB, 105, 7);
  AssertAnchorAt('M follows', Middle, 55, 7);
  AssertFormula(Middle, 'value', '0.5');
end;

procedure TTestSelectionDrag.TestOffsetPointFollows;
var
  Offset: string;
begin
  Offset := FPattern.AddOffsetPoint('P', FA, omCartesian, '20', '30').Key;
  // Selected before what it follows
  AssertTrue(StartDrag([Offset, FA], Offset));
  MoveTo(10, 10);
  AssertAnchorAt('P once', Offset, 30, 40);
  AssertFormula(Offset, 'dx', '20');
  AssertAnchorAt('A', FA, 10, 10);
end;

procedure TTestSelectionDrag.TestFollowsThroughUnselected;
var
  Middle, Last: string;
begin
  Middle := FPattern.AddOffsetPoint('P', FA, omCartesian, '20', '30').Key;
  Last := FPattern.AddOffsetPoint('Q', Middle, omPolar, '10', '45').Key;
  AssertTrue(StartDrag([FA, Last], FA));
  MoveTo(10, 10);
  AssertAnchorAt('P, unselected, follows', Middle, 30, 40);
  AssertFormula(Last, 'length', '10');
  AssertFormula(Last, 'angle', '45');
end;

procedure TTestSelectionDrag.TestOffsetFromUnselectedMoves;
var
  First, Second: string;
begin
  First := FPattern.AddOffsetPoint('P', FA, omCartesian, '20', '30').Key;
  Second := FPattern.AddOffsetPoint('Q', First, omCartesian, '5', '5').Key;
  AssertTrue(StartDrag([First, Second], First));
  MoveTo(1, 2);
  AssertFormula(First, 'dx', '21');
  AssertFormula(First, 'dy', '32');
  AssertFormula(Second, 'dx', '5');
end;

procedure TTestSelectionDrag.TestPolarMoves;
var
  Polar: string;
begin
  Polar := FPattern.AddOffsetPoint('P', FC, omPolar, '30', '0').Key;
  AssertTrue(StartDrag([FA, Polar], FA));
  MoveTo(10, -30);
  AssertAnchorAt('P', Polar, 140, 70);
  AssertFormula(Polar, 'length', '50');
  AssertFormula(Polar, 'angle', '36.8699');
end;

procedure TTestSelectionDrag.TestFormulaReadingCoordinateFollows;
var
  Level: string;
begin
  Level := FPattern.AddFreePoint('P', 'A.x + 10', '50').Key;
  AssertTrue(StartDrag([FA, Level], FA));
  MoveTo(5, 7);
  AssertAnchorAt('both ways', Level, 15, 57);
  AssertFormula(Level, 'x', 'A.x + 10');
end;

procedure TTestSelectionDrag.TestCrossingLeftToFollow;
var
  Upright, Crossing: string;
begin
  Upright := FPattern.AddFreePoint('P', '50', '-50').Key;
  Crossing := FPattern.AddLine(Upright, FPattern.AddFreePoint('Q', '50', '50').Key).Key;
  Crossing := FPattern.AddIntersectPoint('X', FAB, Crossing, False, False, 1).Key;
  AssertTrue(StartDrag([FA, FB, Crossing], FA));
  MoveTo(10, 5);
  AssertAnchorAt('on the moved line', Crossing, 50, 5);
end;

procedure TTestSelectionDrag.TestOnlyPlacedRefused;
var
  Middle, Middle2: string;
begin
  Middle := FPattern.AddBetweenPoint('M', FA, FB, amRatio, '0.5').Key;
  Middle2 := FPattern.AddBetweenPoint('N', FB, FC, amRatio, '0.5').Key;
  AssertRefused([Middle, Middle2], Format(rsDragPlaced, ['M']));
end;

procedure TTestSelectionDrag.TestOffsetEdgeRefused;
var
  Edge: TOffsetEdge;
begin
  Edge := FPattern.AddOffsetEdge(FAB, '10', osLeft);
  AssertRefused([Edge.Key], Format(rsDragPlaced, [Edge.DisplayName]));
end;

procedure TTestSelectionDrag.TestLockedRefused;
begin
  FPattern.SetLocked(FPattern.FindNode(FC), True);
  AssertRefused([FA, FC], Format(rsDragLocked, ['C']));
end;

procedure TTestSelectionDrag.TestLockedEdgeRefused;
begin
  FPattern.SetLocked(FPattern.FindNode(FAB), True);
  AssertRefused([FAB], Format(rsDragLocked, ['Line_A_B']));
end;

procedure TTestSelectionDrag.TestLockedFollowerAllowed;
var
  Offset: TOffsetPoint;
begin
  Offset := FPattern.AddOffsetPoint('P', FA, omCartesian, '20', '30');
  FPattern.SetLocked(Offset, True);
  AssertTrue(StartDrag([FA, Offset.Key], FA));
  MoveTo(10, 10);
  AssertAnchorAt('P', Offset.Key, 30, 40);
end;

procedure TTestSelectionDrag.TestFormulaRefused;
var
  Placed: string;
begin
  Placed := FPattern.AddFreePoint('P', '50 * 2', '50 / 2').Key;
  AssertRefused([FA, Placed], Format(rsDragFormula, ['P']));
  Placed := FPattern.AddOffsetPoint('Q', FC, omPolar, '50 / 2', '0').Key;
  AssertRefused([FA, Placed], Format(rsDragFormula, ['Q']));
end;

procedure TTestSelectionDrag.TestFormulaFollowerAllowed;
var
  Offset: string;
begin
  Offset := FPattern.AddOffsetPoint('P', FA, omPolar, '50 / 2', '0').Key;
  AssertTrue(StartDrag([FA, Offset], FA));
  MoveTo(10, 10);
  AssertAnchorAt('P', Offset, 35, 10);
  AssertFormula(Offset, 'length', '50 / 2');
end;

procedure TTestSelectionDrag.TestKeepFormulas;
var
  Placed: string;
begin
  Placed := FPattern.AddFreePoint('P', '50 * 2', '20').Key;
  AssertTrue(StartDrag([FA, Placed], FA, True));
  MoveTo(3, 4);
  MoveTo(12, 5);
  AssertFormula(Placed, 'x', '50 * 2 + 12');
  AssertFormula(Placed, 'y', '25');
  AssertAnchorAt('A', FA, 12, 5);
end;

procedure TTestSelectionDrag.TestOneAxis;
var
  Placed: string;
begin
  Placed := FPattern.AddFreePoint('P', '50 * 2', '20').Key;
  AssertTrue(StartDrag([FA, Placed], FA));
  AssertTrue('an upright guide', FDrag.Guide.Kind = fgLine);
  AssertNear('upright', FDrag.Guide.Start.X, FDrag.Guide.Finish.X);
  MoveTo(12, 5);
  AssertAnchorAt('A only down', FA, 0, 5);
  AssertAnchorAt('P only down', Placed, 100, 25);
end;

procedure TTestSelectionDrag.TestAxesBlockedByTwoPointsRefused;
var
  Upright, Level: string;
begin
  Upright := FPattern.AddFreePoint('P', '50 * 2', '20').Key;
  Level := FPattern.AddFreePoint('Q', '20', '50 * 2').Key;
  AssertRefused([Upright, Level], Format(rsDragFormula, ['Q']));
end;

procedure TTestSelectionDrag.TestAlongEdgeFollowsOrSlides;
var
  Along: string;
begin
  Along := FPattern.AddAlongEdgePoint('P', FAB, False, amLength, '30').Key;
  AssertTrue(StartDrag([FAB, Along], FAB));
  MoveTo(5, 7);
  AssertAnchorAt('follows its line', Along, 35, 7);
  AssertFormula(Along, 'value', '30');
  MoveTo(0, 0);
  AssertTrue(StartDrag([FC, Along], FC));
  MoveTo(5, 7);
  AssertAnchorAt('slides along it', Along, 35, 0);
end;

procedure TTestSelectionDrag.TestNoteMovesOrFollows;
var
  FreeNote, Anchored: string;
begin
  FreeNote := FPattern.AddNote('', 'Cut 2', naFree, '', '', '10', '20').Key;
  Anchored := FPattern.AddNote('', 'Hem', naPoint, FA, '', '3', '4').Key;
  AssertTrue(StartDrag([FA, FreeNote, Anchored], FA));
  MoveTo(10, 10);
  AssertAnchorAt('free', FreeNote, 20, 30);
  AssertAnchorAt('follows A', Anchored, 13, 14);
  AssertFormula(Anchored, 'dx', '3');
end;

procedure TTestSelectionDrag.TestSinglePointAsOnItsOwn;
var
  Circle, Placed: string;
begin
  Placed := FPattern.AddFreePoint('P', '50 * 2', '3.14159').Key;
  Circle := FPattern.AddCircle(Placed, '20').Key;
  AssertTrue(StartDrag([Circle], Circle));
  MoveTo(5, 1);
  AssertFormula(Placed, 'x', '50 * 2');
  AssertFormula(Placed, 'y', '4.1');
end;

procedure TTestSelectionDrag.TestBackAgain;
var
  Before, Polar: string;
begin
  Polar := FPattern.AddOffsetPoint('P', FC, omCartesian, '1.23', '4.56').Key;
  FPattern.Evaluate;
  Before := SavePatternToText(FPattern, False);
  AssertTrue(StartDrag([FA, FAB, Polar], FA));
  MoveTo(33.3, 12.7);
  MoveTo(0, 0);
  AssertEquals(Before, SavePatternToText(FPattern, False));
end;

initialization
  RegisterTest(TTestSelectionDrag);
end.
