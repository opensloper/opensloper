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

// Nests: a layout's pieces at several sizes over each other, placed as one.
unit Sloper.Tests.LayoutNests;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.SizedPatterns, Sloper.Core.Geometry, Sloper.Core.PatternSources, Sloper.Output.Layout;

type
  // A layout of the piece of TSizedPatternTestCase, 10 mm allowance all round:
  // as drafted, its cutting line is from -10 to 90 at S, 0 to 120 at M and 10
  // to 150 at L
  TLayoutNestTestCase = class(TSizedPatternTestCase)
  protected
    FLayout: TLayout;
    FSource: TPatternSource;
    procedure DraftFront;
    // A layout of the pattern at these sizes, read as the browser reads it
    procedure LayOut(const Main: string; const Sizes: array of string);
    procedure LoadAgain;
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TTestLayoutNests = class(TLayoutNestTestCase)
  private
    // The problems' texts that block an export
    function BlockingText: string;
    // Each size's line in Nest's piece is the line of a layout at that size
    // alone, moved
    procedure AssertSizesAsAlone(const PatternText, SetText: string; Rotation: integer; Flipped: boolean);
  published
    procedure TestSizesInTableOrder;
    procedure TestOneSizeIsNoNest;
    procedure TestMiddleSizeIsMain;
    procedure TestMainSizeMustBeListed;
    procedure TestBoxRoundEverySize;
    procedure TestOutlineRoundEverySize;
    procedure TestOutlineOfSizesApart;
    procedure TestEachSizeAsAlone;
    procedure TestEachSizeOfTShirtAsAlone;
    procedure TestLinedUpAtPoint;
    procedure TestLinedUpOnFold;
    procedure TestNewPiecesKeepClear;
    procedure TestOverlapWithAnySize;
    procedure TestPackedAsOne;
    procedure TestPickedAtAnySize;
    procedure TestPageOfAnySizePrints;
    procedure TestUnknownSizeBlocks;
    procedure TestFailingSizeBlocks;
    procedure TestFoldTurnedBlocks;
    procedure TestCuttingNeedsOneSize;
    procedure TestFileRoundTrip;
    procedure TestBadListRefused;
    procedure TestDrapeHasOneSize;
    procedure TestChooseSizes;
    procedure TestChooseSizesOfBrokenNest;
    procedure TestSameSizesAreNoChange;
    procedure TestSizesOfWholeLayoutLimited;
    procedure TestMainSizeJoinsNest;
    procedure TestOtherMeasurementsEndNest;
    procedure TestMaterialForEachSize;
    procedure TestMaterialOfNestWithoutTheSize;
    procedure TestMaterialFieldHasALineForEachSize;
    procedure TestSourceCaption;
  end;

implementation

uses
  Math, StrUtils, Sloper.Core.AppPaths, Sloper.Core.DrapeFile, Sloper.Core.FileCheck, Sloper.Core.FileLimits, Sloper.Core.JSON,
  Sloper.Core.Measurements, Sloper.Core.Pattern, Sloper.Core.PatternFile,
  Sloper.Core.SizedPatterns, Sloper.Output.LayoutDocument, Sloper.Core.TextFields, Sloper.Output.MaterialNeeded, Sloper.Output.Packing,
  Sloper.Output.PieceOutline, Sloper.Output.Preview,
  Sloper.Output.Tiling;

const
  SIZES: array[0..2] of string = ('S', 'M', 'L');
  PATTERN_NAME = 'front.sloper';
  SET_NAME = 'sizes.slm';
  LAYOUT_TEXT = '{"format": "layout", "version": 1, "nextId": 2, "sources": [{"id": 1, "pattern": "front.sloper", %s}]}';

// The top left of the points' box
function PointsMin(const Points: TVec2Array): TVec2;
var
  Point: TVec2;
begin
  Result := Points[0];
  for Point in Points do
  begin
    Result.X := Min(Result.X, Point.X);
    Result.Y := Min(Result.Y, Point.Y);
  end;
end;

procedure TLayoutNestTestCase.SetUp;
begin
  inherited SetUp;
  FLayout := TLayout.Create;
end;

procedure TLayoutNestTestCase.TearDown;
begin
  FreeAndNil(FLayout);
  inherited TearDown;
end;

procedure TLayoutNestTestCase.DraftFront;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
end;

procedure TLayoutNestTestCase.LoadAgain;
begin
  FLayout.LoadSourceText(FSource, SavePatternToText(FPattern), FSet.SaveToText);
end;

procedure TLayoutNestTestCase.LayOut(const Main: string; const Sizes: array of string);
var
  Size: string;
begin
  FLayout.Clear;
  FSource := FLayout.AddSource(PATTERN_NAME, '', Main);
  for Size in Sizes do
    Insert(Size, FSource.Sizes, Length(FSource.Sizes));
  LoadAgain;
  FLayout.PlaceNewPieces;
end;

function TTestLayoutNests.BlockingText: string;
var
  Problem: TLayoutProblem;
begin
  Result := '';
  for Problem in FLayout.Problems do
    if Problem.Blocking then
      Result := Result + Problem.Text + '|';
end;

procedure TTestLayoutNests.TestSizesInTableOrder;
begin
  DraftFront;
  LayOut('M', ['l', 'S', 'M', 'S']);
  AssertEquals(FSource.LoadError, '', FSource.LoadError);
  AssertEquals('S, M, L', string.Join(', ', FSource.NestSizes));
  AssertEquals('the pattern is at the main size', 'M', FSource.Measurements.SizeName);
  AssertEquals(3, Length(FLayout.PlacedPieces[0].Sizes));
  AssertEquals('L', FLayout.PlacedPieces[0].Sizes[2].Size);
end;

procedure TTestLayoutNests.TestOneSizeIsNoNest;
begin
  DraftFront;
  LayOut('M', ['M']);
  AssertEquals(0, Length(FSource.NestSizes));
  AssertNull(FSource.OtherSizes);
  AssertEquals(0, Length(FLayout.PlacedPieces[0].Sizes));
  AssertEquals('its cutting line alone', Length(FLayout.PlacedPieces[0].CutLine), Length(FLayout.PlacedPieces[0].Outline));
  AssertEquals('', FLayout.Refusal);
  AssertEquals('not written', 0, Pos('"sizes"', FLayout.SaveToText));
end;

procedure TTestLayoutNests.TestMiddleSizeIsMain;
begin
  DraftFront;
  LayOut('', ['S', 'M', 'L']);
  AssertEquals('M', FSource.Measurements.SizeName);
  LayOut('', ['M', 'L']);
  AssertEquals('the lower of two', 'M', FSource.Measurements.SizeName);
  LayOut('', []);
  AssertEquals('a single size is the first', 'S', FSource.Measurements.SizeName);
end;

procedure TTestLayoutNests.TestMainSizeMustBeListed;
begin
  DraftFront;
  LayOut('S', ['M', 'L']);
  AssertEquals(Format(rsPatternSourcesMainSize, ['S', 'M, L']), FSource.LoadError);
  AssertTrue(BlockingText <> '');
end;

procedure TTestLayoutNests.TestBoxRoundEverySize;
var
  Shape: TPlacedPiece;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  AssertNear('left', 0, Shape.Bounds.MinX);
  AssertNear('top', 0, Shape.Bounds.MinY);
  AssertNear('from S to L', 160, Shape.Bounds.MaxX);
  AssertNear('height', 220, Shape.Bounds.MaxY);
  // M starts 10 mm in from S
  AssertNear('the main size keeps its place among them', 10, PointsMin(Shape.CutLine).X);
  FLayout.Placements[0].Flipped := True;
  Shape := FLayout.PlacedPieces[0];
  AssertNear('flipped, still from its corner', 0, Shape.Bounds.MinX);
  AssertNear('and as wide', 160, Shape.Bounds.MaxX);
  AssertNear('L reaches 30 past M on the other side', 30, PointsMin(Shape.CutLine).X);
end;

procedure TTestLayoutNests.TestOutlineRoundEverySize;
var
  Shape: TPlacedPiece;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  AssertNear('their union', 160 * 220, Abs(SignedArea(Shape.Outline)), 1);
end;

// Two sizes drafted clear of each other count as one shape between them too
procedure TTestLayoutNests.TestOutlineOfSizesApart;
var
  Shape: TPlacedPiece;
begin
  FSet.Find('left').SetValueFor(2, 400);
  DraftFront;
  LayOut('M', ['M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  // M from 0 to 120, L from 390 to 530
  AssertNear('the band round both', 530 * 220, Abs(SignedArea(Shape.Outline)), 1);
  AssertEquals(4, Length(Shape.Outline));
end;

procedure TTestLayoutNests.AssertSizesAsAlone(const PatternText, SetText: string; Rotation: integer; Flipped: boolean);
var
  Nest, Alone: TLayout;
  Source: TPatternSource;
  Shape, single: TPlacedPiece;
  Place, SizePlace, Index: integer;
  Shift: TVec2;
  Where: string;
begin
  Nest := TLayout.Create;
  Alone := nil;
  try
    Source := Nest.AddSource(PATTERN_NAME, '', '');
    Nest.LoadSourceText(Source, PatternText, SetText);
    Source.ChooseSizes(PatternSizes(Source.Pattern));
    Nest.LoadSourceText(Source, PatternText, SetText);
    AssertTrue('pieces', Nest.PlaceNewPieces > 0);
    for Place := 0 to High(Nest.Placements) do
    begin
      Nest.Placements[Place].Rotation := Rotation;
      Nest.Placements[Place].Flipped := Flipped;
    end;
    for SizePlace := 0 to High(Source.NestSizes) do
    begin
      FreeAndNil(Alone);
      Alone := TLayout.Create;
      Alone.LoadSourceText(Alone.AddSource(PATTERN_NAME, '', Source.NestSizes[SizePlace]), PatternText, SetText);
      Alone.Placements := Copy(Nest.Placements);
      for Place := 0 to High(Nest.Placements) do
      begin
        Shape := Nest.PlacedPieces[Place];
        single := Alone.PlacedPieces[Place];
        Where := Shape.Caption + ' at size ' + Source.NestSizes[SizePlace];
        AssertEquals(Where, Source.NestSizes[SizePlace], Shape.Sizes[SizePlace].Size);
        AssertEquals(Where, Length(single.CutLine), Length(Shape.Sizes[SizePlace].CutLine));
        Shift := single.CutLine[0] - Shape.Sizes[SizePlace].CutLine[0];
        for Index := 0 to High(single.CutLine) do
          AssertNear(Where, 0, Distance(single.CutLine[Index], Shape.Sizes[SizePlace].CutLine[Index] + Shift));
      end;
    end;
  finally
    FreeAndNil(Alone);
    FreeAndNil(Nest);
  end;
end;

procedure TTestLayoutNests.TestEachSizeAsAlone;
var
  Turns: integer;
begin
  DraftFront;
  for Turns := 0 to 3 do
  begin
    AssertSizesAsAlone(SavePatternToText(FPattern), FSet.SaveToText, 90 * Turns, False);
    AssertSizesAsAlone(SavePatternToText(FPattern), FSet.SaveToText, 90 * Turns, True);
  end;
end;

procedure TTestLayoutNests.TestEachSizeOfTShirtAsAlone;
var
  PatternText, SetText, Reason: string;
begin
  AssertTrue(Reason, ReadTextFile(ConcatPaths([TAppPaths.ExampleDir, 't-shirt', 't-shirt.sloper']), PatternText, Reason));
  AssertTrue(Reason, ReadTextFile(ConcatPaths([TAppPaths.ExampleDir, 'measurements', 'size-table.slm']), SetText, Reason));
  AssertSizesAsAlone(PatternText, SetText, 0, False);
  AssertSizesAsAlone(PatternText, SetText, 90, True);
end;

procedure TTestLayoutNests.TestLinedUpAtPoint;
var
  Shape: TPlacedPiece;
begin
  DraftFront;
  // The top left corner, so every size starts at one left edge
  AssertTrue(FPattern.SetAlignPoint(FPiece, FPattern.FindObject('P0').Key));
  FPattern.Evaluate;
  LayOut('M', ['S', 'M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  AssertNear('as wide as L', 140, Shape.Bounds.MaxX);
  AssertNear('S', 0, PointsMin(Shape.Sizes[0].CutLine).X);
  AssertNear('M', 0, PointsMin(Shape.Sizes[1].CutLine).X);
  AssertNear('L', 0, PointsMin(Shape.Sizes[2].CutLine).X);
end;

// The left edge is the fold, and has no allowance
procedure TTestLayoutNests.TestLinedUpOnFold;
var
  Shape: TPlacedPiece;
  Place: integer;
begin
  DraftFront;
  AssertTrue(FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  LayOut('M', ['S', 'M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  AssertEquals(BlockingText, '', BlockingText);
  for Place := 0 to High(Shape.Sizes) do
    AssertNear('fold of ' + Shape.Sizes[Place].Size, 0, PointsMin(Shape.Sizes[Place].CutLine).X);
  AssertNear('L from the fold', 130, Shape.Bounds.MaxX);
end;

procedure TTestLayoutNests.TestNewPiecesKeepClear;
var
  Shapes: TPlacedPieceArray;
begin
  DraftFront;
  FPattern.SetCut(FPiece, 2, True);
  LayOut('M', ['S', 'M', 'L']);
  Shapes := FLayout.PlacedPieces;
  AssertEquals('one nest for each copy', 2, Length(Shapes));
  AssertTrue('the second of a pair is mirrored', FLayout.Placements[1].Flipped);
  AssertTrue('clear of every size', Shapes[1].Bounds.MinX > Shapes[0].Bounds.MaxX);
  AssertEquals('', BlockingText);
end;

procedure TTestLayoutNests.TestOverlapWithAnySize;

  function Overlaps: boolean;
  var
    Problem: TLayoutProblem;
  begin
    Result := False;
    for Problem in FLayout.Problems do
      Result := Result or (Problem.Placement = 1);
  end;

begin
  DraftFront;
  FPattern.SetCut(FPiece, 2, False);
  LayOut('M', ['S', 'M', 'L']);
  FLayout.Placements[1].Y := 0;
  // The first's M ends at 130 and its L at 160; the second's S starts at X
  FLayout.Placements[1].X := 145;
  AssertTrue('over the largest size alone', Overlaps);
  FLayout.Placements[1].X := 161;
  AssertFalse('clear of it', Overlaps);
end;

procedure TTestLayoutNests.TestPackedAsOne;
var
  Shapes: TPlacedPieceArray;
  Outcome: TPackResult;
begin
  DraftFront;
  FPattern.SetCut(FPiece, 4, True);
  LayOut('M', ['S', 'M', 'L']);
  FLayout.Output.Kind := okLarge;
  Outcome := PackLayout(FLayout);
  AssertTrue(Outcome.Reason, Outcome.Done or (Outcome.Reason = rsPackNoBetter));
  Shapes := FLayout.PlacedPieces;
  AssertEquals('every copy', 4, Length(Shapes));
  AssertEquals('none over another, at any size', 0, Length(FLayout.Problems));
end;

procedure TTestLayoutNests.TestPickedAtAnySize;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  AssertEquals('where only L reaches', 0, ShapeAt(FLayout.PlacedPieces, Vec2(155, 100)));
  AssertEquals('past it', -1, ShapeAt(FLayout.PlacedPieces, Vec2(165, 100)));
end;

procedure TTestLayoutNests.TestPageOfAnySizePrints;
var
  Pages: TTilePageArray;
  Rows, Columns: integer;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  // The page is 198 mm wide inside its margins: M ends before it, L after
  FLayout.Placements[0].X := 60;
  Pages := FLayout.Pages(FLayout.PlacedPieces, Rows, Columns);
  AssertEquals('L needs a second page', 2, Columns);
  AssertFalse('which is not blank', Pages[1].Blank);
end;

procedure TTestLayoutNests.TestUnknownSizeBlocks;
begin
  DraftFront;
  LayOut('M', ['S', 'XXL', 'M']);
  AssertEquals(Format(rsLayoutSourceProblem, [PATTERN_NAME, Format(rsSizedNoSize, ['XXL'])]) + '|', BlockingText);
  AssertEquals('the others still show', 2, Length(FLayout.PlacedPieces[0].Sizes));
end;

// A size with no value for a measurement gives that as the reason
procedure TTestLayoutNests.TestFailingSizeBlocks;
var
  Text: string;
begin
  DraftFront;
  Text := StringReplace(FSet.SaveToText, '120', 'null', []);
  LayOut('M', ['S', 'M', 'L']);
  FLayout.LoadSourceText(FSource, SavePatternToText(FPattern), Text);
  AssertEquals(Format(rsLayoutSourceProblem, [PATTERN_NAME, Format(rsNestPieceFails, ['Front', 'L',
    Format(rsMeasurementNoSizeValue, ['wide', 'L'])])]) + '|', BlockingText);
  AssertEquals('about the piece', 0, FLayout.Problems[0].Placement);
  AssertEquals(2, Length(FLayout.PlacedPieces[0].Sizes));
end;

procedure TTestLayoutNests.TestFoldTurnedBlocks;
begin
  // The left edge leans by @left from one end to the other
  DraftPiece(['0', '@wide', '@wide', '@left'], ['0', '0', '200', '200']);
  AssertTrue(FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  LayOut('M', ['M', 'L']);
  AssertEquals(Format(rsLayoutSourceProblem, [PATTERN_NAME, Format(rsNestFoldTurned, ['Front', 'L', 'M'])]) + '|', BlockingText);
end;

procedure TTestLayoutNests.TestCuttingNeedsOneSize;
begin
  DraftFront;
  LayOut('M', ['S', 'M']);
  AssertEquals('', BlockingText);
  FLayout.Output.Kind := okMaterial;
  AssertEquals(Format(rsLayoutNestCut, [PATTERN_NAME]) + '|', BlockingText);
end;

procedure TTestLayoutNests.TestFileRoundTrip;
var
  Text, Reason: string;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Text := FLayout.SaveToText;
  AssertTrue(Reason, FLayout.LoadFromText(Text, Reason));
  AssertEquals('S, M, L', string.Join(', ', FLayout.Sources[0].Sizes));
  AssertEquals('M', FLayout.Sources[0].Size);
  AssertEquals(Text, FLayout.SaveToText);
end;

procedure TTestLayoutNests.TestBadListRefused;
var
  Reason: string;
begin
  AssertFalse(FLayout.LoadFromText(Format(LAYOUT_TEXT, ['"sizes": "S"']), Reason));
  AssertTrue(Reason, Reason <> '');
  AssertFalse(FLayout.LoadFromText(Format(LAYOUT_TEXT, ['"sizes": [8, 10]']), Reason));
  AssertTrue(Reason, Reason <> '');
end;

procedure TTestLayoutNests.TestDrapeHasOneSize;
var
  Drape: TDrape;
begin
  Drape := TDrape.Create;
  try
    Drape.AddSource(PATTERN_NAME, '', 'M').Sizes := TStringArray.Create('S', 'M');
    AssertEquals('not written', 0, Pos('"sizes"', Drape.SaveToText));
  finally
    FreeAndNil(Drape);
  end;
end;

procedure TTestLayoutNests.TestChooseSizes;
var
  Document: TLayoutDocument;

  function Source: TPatternSource;
  begin
    Result := Document.Layout.Sources[0];
  end;

begin
  DraftFront;
  Document := TLayoutDocument.Create;
  try
    FPattern.MeasurementFile := SET_NAME;
    Document.SourceFiles.Add(PATTERN_NAME, SavePatternToText(FPattern));
    Document.SourceFiles.Add(SET_NAME, FSet.SaveToText);
    Document.NewForPattern(PATTERN_NAME);
    AssertEquals(Source.LoadError, '', Source.LoadError);
    Document.SetSizes(Source, ['L', 'S', 'M']);
    AssertEquals('S, M, L', string.Join(', ', Source.Sizes));
    AssertEquals('the size it was at stays the main one', 'S', Source.Size);
    AssertEquals('read at once', 3, Length(Document.Layout.PlacedPieces[0].Sizes));
    Document.SetSizes(Source, ['M', 'L']);
    AssertEquals('taken out, the middle one is', 'M', Source.Size);
    Document.SetSizes(Source, ['L']);
    AssertEquals('one size is no nest', 0, Length(Source.Sizes));
    AssertEquals('L', Source.Size);
    Document.Undo;
    AssertEquals('one step back', 'M, L', string.Join(', ', Source.Sizes));
    AssertEquals(rsLayoutChangeSizes, Document.UndoDescription);
    Document.SetSizes(Source, []);
    AssertEquals('none is the main size alone', 'M', Source.Size);
    AssertEquals(0, Length(Source.Sizes));
  finally
    FreeAndNil(Document);
  end;
end;

// The main size went from the table, which then shows its first: choosing that
// one mends the layout
procedure TTestLayoutNests.TestChooseSizesOfBrokenNest;
var
  Document: TLayoutDocument;
  Source: TPatternSource;
begin
  DraftFront;
  Document := TLayoutDocument.Create;
  try
    FPattern.MeasurementFile := SET_NAME;
    Document.SourceFiles.Add(PATTERN_NAME, SavePatternToText(FPattern));
    Document.SourceFiles.Add(SET_NAME, FSet.SaveToText);
    Document.NewForPattern(PATTERN_NAME);
    Source := Document.Layout.Sources[0];
    Document.SetSizes(Source, SIZES);
    Document.SetSize(Source, 'L');
    FSet.DeleteSize(FSet.IndexOfSize('L'));
    Document.SourceFiles.Add(SET_NAME, FSet.SaveToText);
    Document.Layout.LoadSources;
    AssertTrue('broken', Source.LoadError <> '');
    AssertEquals('ticked in the dialog', 'S', string.Join(', ', Source.SizesInUse));
    Document.SetSizes(Source, ['S']);
    AssertEquals('mended', '', Source.LoadError);
    AssertEquals('S', Source.Size);
    AssertEquals(0, Length(Source.Sizes));
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestLayoutNests.TestSameSizesAreNoChange;
var
  Document: TLayoutDocument;
  Source: TPatternSource;
begin
  DraftFront;
  Document := TLayoutDocument.Create;
  try
    FPattern.MeasurementFile := SET_NAME;
    Document.SourceFiles.Add(PATTERN_NAME, SavePatternToText(FPattern));
    Document.SourceFiles.Add(SET_NAME, FSet.SaveToText);
    Document.NewForPattern(PATTERN_NAME);
    Source := Document.Layout.Sources[0];
    Document.SetSizes(Source, ['S']);
    AssertFalse('the size it is at', Document.CanUndo);
    Document.SetSizes(Source, []);
    AssertFalse('none', Document.CanUndo);
    Document.SetSizes(Source, ['S', 'L']);
    AssertTrue('a nest', Document.CanUndo);
    Document.Undo;
    Document.SetSizes(Source, ['S']);
    AssertFalse('back to one', Document.CanUndo);
  finally
    FreeAndNil(Document);
  end;
end;

// Each size of each source is a pattern to work out, so a small file could
// ask for thousands
procedure TTestLayoutNests.TestSizesOfWholeLayoutLimited;

// Two sources at the most sizes, and a third at Extra
  function LayoutText(Extra: integer): string;
  var
    Source, Index, Count: integer;
    List: string;
  begin
    Result := '';
    for Source := 1 to 3 do
    begin
      Count := (NEST_SIZES_MAX_ITEMS - 2) div 2;
      if Source = 3 then
        Count := Extra;
      List := '';
      for Index := 1 to Count do
        List := List + IfThen(List <> '', ', ') + '"' + IntToStr(Index) + '"';
      Result := Result + IfThen(Result <> '', ', ') + Format('{"id": %d, "pattern": "front.sloper", "sizes": [%s]}', [Source, List]);
    end;
    Result := '{"format": "layout", "version": 1, "nextId": 4, "sources": [' + Result + ']}';
  end;

var
  Reason: string;
begin
  AssertTrue(Reason, FLayout.LoadFromText(LayoutText(2), Reason));
  AssertEquals(3, FLayout.Sources.Count);
  AssertFalse('one too many', FLayout.LoadFromText(LayoutText(3), Reason));
  AssertEquals(Format(rsFileCheckNestSizes, [NEST_SIZES_MAX_ITEMS + 1, NEST_SIZES_MAX_ITEMS]), Reason);
end;

procedure TTestLayoutNests.TestMainSizeJoinsNest;
var
  Document: TLayoutDocument;
  Source: TPatternSource;
begin
  DraftFront;
  Document := TLayoutDocument.Create;
  try
    FPattern.MeasurementFile := SET_NAME;
    Document.SourceFiles.Add(PATTERN_NAME, SavePatternToText(FPattern));
    Document.SourceFiles.Add(SET_NAME, FSet.SaveToText);
    Document.NewForPattern(PATTERN_NAME);
    Source := Document.Layout.Sources[0];
    Document.SetSizes(Source, ['S', 'L']);
    Document.SetSize(Source, 'M');
    AssertEquals('S, M, L', string.Join(', ', Source.Sizes));
    AssertEquals('M', Source.Measurements.SizeName);
    Document.SetSize(Source, 'L');
    AssertEquals('one of them already', 'S, M, L', string.Join(', ', Source.Sizes));
    AssertEquals('L', Source.Size);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestLayoutNests.TestOtherMeasurementsEndNest;
var
  Document: TLayoutDocument;
  Source: TPatternSource;
begin
  DraftFront;
  Document := TLayoutDocument.Create;
  try
    Document.SourceFiles.Add(PATTERN_NAME, SavePatternToText(FPattern));
    Document.SourceFiles.Add(SET_NAME, FSet.SaveToText);
    Document.SourceFiles.Add('other.slm', FSet.SaveToText);
    Document.NewForPattern(PATTERN_NAME);
    Source := Document.Layout.Sources[0];
    Document.SetMeasurements(Source, SET_NAME);
    Document.SetSizes(Source, ['S', 'L']);
    Document.SetMeasurements(Source, 'other.slm');
    AssertEquals(0, Length(Source.Sizes));
    AssertEquals('', Source.Size);
  finally
    FreeAndNil(Document);
  end;
end;

// The piece at each size is 220 down the roll, whose half it fits, and as wide
// as the size: each amount is that of a layout at the size alone
procedure TTestLayoutNests.TestMaterialForEachSize;
var
  Needs, Alone: TMaterialNeedArray;
  Index: integer;
begin
  DraftFront;
  AssertTrue(FPattern.LastError, FPattern.SetMaterialSize(FPattern.Materials[0], 270, 0));
  LayOut('M', ['S', 'M', 'L']);
  Needs := LayoutMaterialNeeds(FLayout);
  AssertEquals('a size each', 3, Length(Needs));
  AssertEquals(FPattern.Materials[0].Name + ', size L', MaterialNeedName(Needs[2]));
  for Index := 0 to High(Needs) do
  begin
    AssertEquals(SIZES[Index], Needs[Index].PatternSize);
    AssertEquals('pieces of one size', 1, Needs[Index].Copies);
    LayOut(SIZES[Index], []);
    Alone := LayoutMaterialNeeds(FLayout);
    AssertEquals(1, Length(Alone));
    AssertEquals('no size on a single one', '', Alone[0].PatternSize);
    AssertNear('area', Alone[0].Area, Needs[Index].Area);
    AssertNear('length', Alone[0].Needed, Needs[Index].Needed);
    AssertEquals('notes', Length(Alone[0].Notes), Length(Needs[Index].Notes));
  end;
  AssertTrue('L is too wide for half the roll', Needs[2].Unfolded > 0);
  AssertNear('S is not', 0, Needs[0].Unfolded);
end;

// A pattern at one size counts for every size; a nest only for its own
procedure TTestLayoutNests.TestMaterialOfNestWithoutTheSize;
var
  Needs: TMaterialNeedArray;
begin
  DraftFront;
  LayOut('M', ['S', 'M']);
  FSource := FLayout.AddSource('back.sloper', '', 'L');
  LoadAgain;
  Needs := LayoutMaterialNeeds(FLayout);
  AssertEquals('S and M', 2, Length(Needs));
  AssertEquals('with the one at L', 2, Needs[0].Copies);
  AssertEquals(0, Length(Needs[0].Notes));
  FSource.Sizes := ['M', 'L'];
  LoadAgain;
  Needs := LayoutMaterialNeeds(FLayout);
  AssertEquals(3, Length(Needs));
  AssertEquals('S of the first alone', 1, Needs[0].Copies);
  AssertEquals(Format(rsNeedSizeMissing, ['S', 'back.sloper', 'S']), Needs[0].Notes[0]);
  AssertEquals('M of both', 2, Needs[1].Copies);
end;

procedure TTestLayoutNests.TestMaterialFieldHasALineForEachSize;
var
  Lines: TStringArray;
begin
  DraftFront;
  LayOut('S', ['S', 'L']);
  AssertEquals(2, Length(TextLines(FLayout.FieldValues('', '').MaterialNeeded)));
  FLayout.Title.Fields := [FIELD_MATERIAL_NEEDED];
  Lines := FLayout.TitleLines(FLayout.FieldValues('', ''));
  AssertEquals('a heading, then the sizes', 3, Length(Lines));
  AssertTrue(Lines[1], Lines[1].StartsWith('Size S: '));
  AssertTrue(Lines[2], Lines[2].StartsWith('Size L: '));
  LayOut('M', []);
  FLayout.Title.Fields := [FIELD_MATERIAL_NEEDED];
  AssertEquals('one line for one size', 1, Length(FLayout.TitleLines(FLayout.FieldValues('', ''))));
end;

procedure TTestLayoutNests.TestSourceCaption;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  AssertEquals('front.sloper, sizes S–L', SourceCaption(FSource));
  LayOut('M', []);
  AssertEquals('front.sloper, size M', SourceCaption(FSource));
end;

initialization
  RegisterTest(TTestLayoutNests);
end.
