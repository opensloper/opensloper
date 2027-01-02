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


// A pattern at every size, and how its pieces line up over each other
unit Sloper.Tests.SizedPatterns;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Measurements, Sloper.Core.Pattern,
  Sloper.Core.Piece, Sloper.Core.SizedPatterns;

type
  // A piece as wide as @wide and 200 high, its left edge at @left, drafted at
  // sizes S, M and L: 80, 100 and 120 wide, from 0, 10 and 20. M is shown.
  TSizedPatternTestCase = class(TPatternTestCase)
  protected
    FSet: TMeasurementSet;
    FPiece: TPieceObject;
    procedure AddMeasurement(const Key: string; const Values: array of double);
    // The piece with corners at these formulas, clockwise from the top left
    procedure DraftPiece(const Xs, Ys: array of string);
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TTestSizedPatterns = class(TSizedPatternTestCase)
  private
    FSized: TSizedPatterns;
    // FSized, made of every size as the pattern is now
    procedure MakeSized;
    procedure AssertOffset(const Msg: string; Index: integer; X, Y: double);
  protected
    procedure TearDown; override;
  published
    procedure TestPatternSizes;
    procedure TestEachSize;
    procedure TestPatternUnchanged;
    procedure TestTestSizeKept;
    procedure TestUnknownSize;
    procedure TestNoMeasurements;
    procedure TestAlignAsDrafted;
    procedure TestAlignAtPoint;
    procedure TestAlignOnFold;
    procedure TestAlignOnFoldAtPoint;
    procedure TestAlignSlantedFold;
    procedure TestFoldTurned;
    procedure TestAlignFailedPiece;
    procedure TestAlignPointSavedBeforePiece;
    procedure TestAlignPointRefused;
    procedure TestAlignPointFollowsMerge;
  end;

implementation

uses
  Sloper.Core.Draft, Sloper.Core.EvalTypes, Sloper.Core.PatternFile;

const
  SMALL = 0;
  MEDIUM = 1;
  LARGE = 2;
  SCALE = 1.1;

procedure TSizedPatternTestCase.SetUp;
begin
  inherited SetUp;
  FSet := TMeasurementSet.Create;
  FSet.AddSize('S');
  FSet.AddSize('M');
  FSet.AddSize('L');
  AddMeasurement('wide', [80, 100, 120]);
  AddMeasurement('left', [0, 10, 20]);
  FSet.SelectSize('M');
  FPattern.Measurements := FSet;
end;

procedure TSizedPatternTestCase.TearDown;
begin
  inherited TearDown;
  FreeAndNil(FSet);
end;

procedure TSizedPatternTestCase.AddMeasurement(const Key: string; const Values: array of double);
var
  Added: TMeasurement;
  Index: integer;
begin
  Added := FSet.Add(Key, 0);
  for Index := 0 to High(Values) do
    Added.SetValueFor(Index, Values[Index]);
end;

procedure TSizedPatternTestCase.DraftPiece(const Xs, Ys: array of string);
var
  Path: TPiecePath;
  Corners: array of string;
  Index: integer;
begin
  Path := nil;
  Corners := nil;
  SetLength(Path, Length(Xs));
  SetLength(Corners, Length(Xs));
  for Index := 0 to High(Xs) do
    Corners[Index] := AddPoint('P' + IntToStr(Index), Xs[Index], Ys[Index]).Key;
  for Index := 0 to High(Xs) do
    Path[Index].EdgeKey := FPattern.AddLine(Corners[Index], Corners[(Index + 1) mod Length(Xs)], erOutline).Key;
  FPiece := TPieceObject(Check(FPattern.AddPiece('Front', Path, '10')));
  FPattern.Evaluate;
  AssertTrue(FPiece.Message, FPiece.State = esValid);
end;

procedure TTestSizedPatterns.TearDown;
begin
  FreeAndNil(FSized);
  inherited TearDown;
end;

procedure TTestSizedPatterns.MakeSized;
begin
  FreeAndNil(FSized);
  FSized := TSizedPatterns.Create(FPattern, PatternSizes(FPattern));
end;

procedure TTestSizedPatterns.AssertOffset(const Msg: string; Index: integer; X, Y: double);
var
  Offset: TVec2;
begin
  AssertEquals(Msg, Ord(saAligned), Ord(AlignSizedPiece(FPattern, FSized[Index].Pattern, FPiece.Key, Offset)));
  AssertPointsNear(Msg, Vec2(X, Y), Offset);
end;

procedure TTestSizedPatterns.TestPatternSizes;
begin
  AssertEquals('three', 3, Length(PatternSizes(FPattern)));
  AssertEquals('in order', 'L', PatternSizes(FPattern)[LARGE]);
  FPattern.Measurements := nil;
  AssertEquals('none without a set', 0, Length(PatternSizes(FPattern)));
end;

procedure TTestSizedPatterns.TestEachSize;
var
  Index: integer;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
  MakeSized;
  AssertTrue('complete', FSized.Complete);
  AssertEquals('every size', 3, FSized.Count);
  for Index := SMALL to LARGE do
  begin
    AssertEquals('name', FSet.Sizes[Index], FSized[Index].Size);
    AssertNear('area at ' + FSized[Index].Size, (80 + 20 * Index) * 200,
      TPieceObject(FSized[Index].Pattern.FindNode(FPiece.Key)).Area);
  end;
end;

procedure TTestSizedPatterns.TestPatternUnchanged;
var
  Before: string;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
  Before := SavePatternToText(FPattern);
  MakeSized;
  AssertEquals('same pattern', Before, SavePatternToText(FPattern));
  AssertEquals('same size', 'M', FSet.SizeName);
  AssertNear('same area', 100 * 200, FPiece.Area);
end;

procedure TTestSizedPatterns.TestTestSizeKept;
begin
  DraftPiece(['0', '@wide', '@wide', '0'], ['0', '0', '200', '200']);
  FPattern.MeasurementScale := SCALE;
  MakeSized;
  AssertNear('scaled', 120 * SCALE * 200, TPieceObject(FSized[LARGE].Pattern.FindNode(FPiece.Key)).Area);
end;

procedure TTestSizedPatterns.TestUnknownSize;
begin
  DraftPiece(['0', '@wide', '@wide', '0'], ['0', '0', '200', '200']);
  FSized := TSizedPatterns.Create(FPattern, ['S', 'XXL']);
  AssertFalse('not all', FSized.Complete);
  AssertTrue('the others work', Assigned(FSized[0].Pattern));
  AssertEquals('', FSized[0].Problem);
  AssertFalse('no pattern', Assigned(FSized[1].Pattern));
  AssertEquals(Format(rsSizedNoSize, ['XXL']), FSized[1].Problem);
end;

procedure TTestSizedPatterns.TestNoMeasurements;
begin
  FPattern.Measurements := nil;
  FSized := TSizedPatterns.Create(FPattern, ['S']);
  AssertFalse(FSized.Complete);
  AssertEquals(Format(rsSizedNoSize, ['S']), FSized[0].Problem);
end;

procedure TTestSizedPatterns.TestAlignAsDrafted;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
  MakeSized;
  AssertOffset('small', SMALL, 0, 0);
  AssertOffset('large', LARGE, 0, 0);
end;

procedure TTestSizedPatterns.TestAlignAtPoint;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
  // At its right edge's top: 80, 110 and 140
  AssertTrue(FPattern.LastError, FPattern.SetAlignPoint(FPiece, FPattern.FindObject('P1').Key));
  FPattern.Evaluate;
  MakeSized;
  AssertOffset('small', SMALL, 30, 0);
  AssertOffset('the size shown', MEDIUM, 0, 0);
  AssertOffset('large', LARGE, -30, 0);
end;

procedure TTestSizedPatterns.TestAlignOnFold;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  FPattern.Evaluate;
  MakeSized;
  AssertOffset('small', SMALL, 10, 0);
  AssertOffset('large', LARGE, -10, 0);
end;

procedure TTestSizedPatterns.TestAlignOnFoldAtPoint;
begin
  // The top goes up and the right edge out with the size
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['-@left', '-@left', '200', '200']);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  AssertTrue(FPattern.LastError, FPattern.SetAlignPoint(FPiece, FPattern.FindObject('P1').Key));
  FPattern.Evaluate;
  MakeSized;
  // Across by the fold, not the point; along it by the point
  AssertOffset('small', SMALL, 10, -10);
  AssertOffset('large', LARGE, -10, 10);
end;

procedure TTestSizedPatterns.TestAlignSlantedFold;
var
  Offset: TVec2;
  Main, Sized: TLine2;
begin
  // The fold runs down and right at 45 degrees from (@left, 0)
  DraftPiece(['@left', '@left + @wide', '@left + 200'], ['0', '0', '200']);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(FPiece, FPiece.Path[2].EdgeKey));
  FPattern.Evaluate;
  MakeSized;
  // 10 right of where it was, square to the fold: 5 left and 5 down
  AssertOffset('large', LARGE, -5, 5);
  AlignSizedPiece(FPattern, FSized[LARGE].Pattern, FPiece.Key, Offset);
  Main := FPiece.FoldLine;
  Sized := TPieceObject(FSized[LARGE].Pattern.FindNode(FPiece.Key)).FoldLine;
  AssertNear('on the fold line', 0, Cross(Main.P2 - Main.P1, Sized.P1 + Offset - Main.P1));
end;

procedure TTestSizedPatterns.TestFoldTurned;
var
  Offset: TVec2;
begin
  // The fold's foot stays while its top moves
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '0'], ['0', '0', '200', '200']);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  FPattern.Evaluate;
  MakeSized;
  AssertOffset('the size shown', MEDIUM, 0, 0);
  AssertEquals(Ord(saFoldTurned), Ord(AlignSizedPiece(FPattern, FSized[LARGE].Pattern, FPiece.Key, Offset)));
  AssertPointsNear('not moved', Vec2(0, 0), Offset);
end;

procedure TTestSizedPatterns.TestAlignFailedPiece;
var
  Offset: TVec2;
begin
  // No width at L
  DraftPiece(['@left', '@left + 120 - @wide', '@left + 120 - @wide', '@left'], ['0', '0', '200', '200']);
  MakeSized;
  AssertOffset('small', SMALL, 0, 0);
  AssertEquals(Ord(saNoPiece), Ord(AlignSizedPiece(FPattern, FSized[LARGE].Pattern, FPiece.Key, Offset)));
  AssertEquals('no such piece', Ord(saNoPiece), Ord(AlignSizedPiece(FPattern, FSized[SMALL].Pattern, '999', Offset)));
end;

procedure TTestSizedPatterns.TestAlignPointSavedBeforePiece;
var
  Text, Reason: string;
  Loaded: TPattern;
begin
  DraftPiece(['0', '@wide', '@wide', '0'], ['0', '0', '200', '200']);
  AssertEquals('left out as drafted', 0, Pos('alignPoint', SavePatternToText(FPattern)));
  // Newer than the piece, and a file lists inputs first
  AssertTrue(FPattern.LastError, FPattern.SetAlignPoint(FPiece, AddPoint('Later', 50, 50).Key));
  Text := SavePatternToText(FPattern);
  Loaded := TPattern.Create;
  try
    AssertTrue(Reason, LoadPatternFromText(Loaded, Text, Reason));
    AssertEquals('same text', Text, SavePatternToText(Loaded));
    AssertEquals('kept', FPiece.AlignPointKey, TPieceObject(Loaded.FindObject('Front')).AlignPointKey);
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestSizedPatterns.TestAlignPointRefused;
begin
  DraftPiece(['0', '@wide', '@wide', '0'], ['0', '0', '200', '200']);
  AssertFalse('an edge', FPattern.SetAlignPoint(FPiece, FPiece.Path[0].EdgeKey));
  AssertEquals('as it was', '', FPiece.AlignPointKey);
  AssertTrue(FPattern.LastError, FPattern.SetAlignPoint(FPiece, AddPoint('Spot', 50, 50).Key));
  AssertFalse('a point in use', FPattern.Delete(FPattern.FindObject('Spot')));
  AssertTrue(FPattern.SetAlignPoint(FPiece, ''));
  AssertTrue(FPattern.LastError, FPattern.Delete(FPattern.FindObject('Spot')));
end;

procedure TTestSizedPatterns.TestAlignPointFollowsMerge;
var
  Kept: TPointObject;
  Gone: string;
begin
  DraftPiece(['0', '@wide', '@wide', '0'], ['0', '0', '200', '200']);
  Gone := AddPoint('Gone', 50, 50).Key;
  AssertTrue(FPattern.LastError, FPattern.SetAlignPoint(FPiece, Gone));
  FPattern.Evaluate;
  Kept := TPointObject(Check(FPattern.MergePoints([AddPoint('Kept', 50, 50).Key, Gone])));
  AssertTrue('the other point', Kept.Key <> Gone);
  AssertEquals('the point kept', Kept.Key, FPiece.AlignPointKey);
end;

initialization
  RegisterTest(TTestSizedPatterns);

end.
