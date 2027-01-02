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

// What the exports draw of a nest: each size's lines, its name and the key.
unit Sloper.Tests.NestExports;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Core.Geometry, Sloper.Output.Layout, Sloper.Output.NestStyle, Sloper.Tests.TestCase, Sloper.Tests.LayoutNests;

type
  TTestNestExports = class(TLayoutNestTestCase)
  private
    procedure DraftOnFold;
    // The T-shirt at these sizes
    procedure LayOutTShirt(const Main: string; const Sizes: array of string);
    // The PDF's key as a box in mm from the top left of its page, which is
    // PageHeight long
    function PrintedKey(PageHeight: double): TRect2;
    // The title block's box on the cover
    function CoverTitle: TRect2;
  published
    procedure TestEachSizeHasItsDashes;
    procedure TestSizeListText;
    procedure TestSizeFieldListsSizes;
    procedure TestKeyListsSizesInUse;
    procedure TestTwoPatternsShareTheKey;
    procedure TestLongKeyFitsTheCover;
    procedure TestKeyClearOfTitleOnCover;
    procedure TestKeyOnNarrowRoll;
    procedure TestHeaderHoldsTallTitle;
    procedure TestNamesAlongEachSize;
    procedure TestNamesReadableOnFlippedPiece;
    procedure TestFoldEdgeDrawnOnce;
    procedure TestMarksOfEachSizeAsAlone;
    procedure TestSeamLinesWhenAsked;
    procedure TestPDFLayerForEachSize;
    procedure TestPDFOfOneSizeHasNoLayers;
    procedure TestTiledPDFHasLayers;
    procedure TestSVGGroupForEachSize;
    procedure TestSVGKeyBelowThePieces;
    procedure TestDXFBlockForEachSize;
    procedure TestDXFTextKeepsToItsLine;
    procedure TestManySizesInGoodTime;
    procedure TestMachineDXFRefused;
  end;

implementation

uses
  Classes, Math, DOM, XMLRead, Sloper.Core.AppPaths, Sloper.Core.FileLimits, Sloper.Core.JSON, Sloper.Core.PatternSources,
  Sloper.Core.Settings, Sloper.Core.SizeStyles,
  Sloper.Core.TextFields, Sloper.Output.LayoutDXF, Sloper.Output.LayoutExport, Sloper.Output.LayoutPDF, Sloper.Output.LayoutSVG,
  Sloper.Output.Tiling, Sloper.Output.TitleBlock;

const
  POINTS_PER_MM = 72 / 25.4;
  // "Size S" as the PDF writes a layer's name, in UTF-16
  LAYER_NAME_S = '<FEFF00530069007A006500200053>';

function CountOf(const Part, Text: string): integer;
begin
  Result := Length(Text.Split([Part])) - 1;
end;

// The left end and top of the points
function Corner(const Points: TVec2Array): TVec2;
var
  Point: TVec2;
begin
  Result := Points[0];
  for Point in Points do
    Result := Vec2(Min(Result.X, Point.X), Min(Result.Y, Point.Y));
end;

procedure TTestNestExports.DraftOnFold;
begin
  DraftFront;
  AssertTrue(FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  FPattern.Evaluate;
end;

procedure TTestNestExports.LayOutTShirt(const Main: string; const Sizes: array of string);
var
  PatternText, SetText, Reason, Size: string;
begin
  AssertTrue(Reason, ReadTextFile(ConcatPaths([TAppPaths.ExampleDir, 't-shirt', 't-shirt.sloper']), PatternText, Reason));
  AssertTrue(Reason, ReadTextFile(ConcatPaths([TAppPaths.ExampleDir, 'measurements', 'size-table.slm']), SetText, Reason));
  FLayout.Clear;
  FSource := FLayout.AddSource('t-shirt.sloper', '', Main);
  for Size in Sizes do
    Insert(Size, FSource.Sizes, Length(FSource.Sizes));
  FLayout.LoadSourceText(FSource, PatternText, SetText);
  AssertEquals('', FSource.LoadError);
  FLayout.PlaceNewPieces;
end;

procedure TTestNestExports.TestEachSizeHasItsDashes;

  function DashesText(Index: integer): string;
  var
    Part: double;
  begin
    Result := '';
    for Part in SizeDashes(Index) do
      Result := Result + FloatToStr(Part) + ' ';
  end;

var
  First, Second: integer;
begin
  AssertEquals('the first is solid', 0.0, SizeDashes(0)[0]);
  for First := 0 to 7 do
    for Second := First + 1 to 7 do
      AssertTrue(Format('%d and %d', [First, Second]), DashesText(First) <> DashesText(Second));
  AssertEquals('the ninth starts again', 0.0, SizeDashes(8)[0]);
end;

procedure TTestNestExports.TestSizeListText;
var
  Table: TStringArray;
begin
  Table := ['8', '10', '12', '14', '16', '18'];
  AssertEquals('', SizeListText([], Table));
  AssertEquals('8', SizeListText(['8'], Table));
  AssertEquals('two are written out', '8, 10', SizeListText(['8', '10'], Table));
  AssertEquals('8–12', SizeListText(['8', '10', '12'], Table));
  AssertEquals('8, 12–16', SizeListText(['8', '12', '14', '16'], Table));
  AssertEquals('8–12, 16, 18', SizeListText(['8', '10', '12', '16', '18'], Table));
  AssertEquals('apart in the table', '8, 12, 16', SizeListText(['8', '12', '16'], Table));
end;

procedure TTestNestExports.TestSizeFieldListsSizes;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  AssertEquals('S–L', FLayout.FieldValues('', '').Size);
  LayOut('S', ['S', 'L']);
  AssertEquals('S, L', FLayout.FieldValues('', '').Size);
  LayOut('M', []);
  AssertEquals('M', FLayout.FieldValues('', '').Size);
end;

procedure TTestNestExports.TestKeyListsSizesInUse;
var
  Key: TStringArray;
begin
  DraftFront;
  LayOut('M', []);
  AssertEquals('none for one size', 0, Length(NestKey(FLayout)));
  AssertFalse(FLayout.HasNest);
  LayOut('L', ['L', 'S']);
  Key := NestKey(FLayout);
  AssertEquals('S, L', string.Join(', ', Key));
  AssertEquals(1, KeyPlace(Key, 'L'));
  AssertTrue(FLayout.HasNest);
end;

procedure TTestNestExports.TestTwoPatternsShareTheKey;
begin
  DraftFront;
  LayOut('M', ['M', 'L']);
  FSource := FLayout.AddSource('back.sloper', '', 'S');
  FSource.Sizes := ['S', 'M'];
  LoadAgain;
  AssertEquals('M once, and S after the first pattern''s', 'M, L, S', string.Join(', ', NestKey(FLayout)));
end;

procedure TTestNestExports.TestLongKeyFitsTheCover;
var
  Key: TStringArray;
  Entries: TKeyEntryArray;
  Width, Height: double;
  Index: integer;
begin
  Key := nil;
  for Index := 1 to 25 do
    Insert(IntToStr(Index), Key, Length(Key));
  Entries := KeyEntries(Key, Width, Height);
  AssertEquals(25, Length(Entries));
  AssertTrue('beside the test square', Height <= 100 + FINE_TOLERANCE);
  AssertTrue('on A4', KeyLeft(FLayout) + Width < 210);
  for Index := 1 to High(Entries) do
    AssertTrue('each below the last', Entries[Index].NameAt.Y - Entries[Index - 1].NameAt.Y > 3);
  KeyEntries(nil, Width, Height);
  AssertNear('none has no size', 0, Width + Height);
end;

function TTestNestExports.PrintedKey(PageHeight: double): TRect2;
var
  Text: string;
  Parts: TStringArray;
  Width, Height: double;
  At: integer;
begin
  Text := LayoutToPDF(FLayout);
  At := Pos('(' + rsKeyHeading + ') Tj', Text);
  AssertTrue('a key', At > 0);
  // Its place is the two numbers before the operator
  Parts := Trim(Copy(Text, At - 60, 60)).Split([' ', #10]);
  KeyEntries(NestKey(FLayout), Width, Height);
  Result.MinX := StrToFloat(Parts[High(Parts) - 2], DefaultFormatSettings) / POINTS_PER_MM;
  Result.MinY := PageHeight - StrToFloat(Parts[High(Parts) - 1], DefaultFormatSettings) / POINTS_PER_MM - LineHeight(KEY_TEXT_SIZE) / 2;
  Result.MaxX := Result.MinX + Width;
  Result.MaxY := Result.MinY + Height;
end;

function TTestNestExports.CoverTitle: TRect2;
var
  Spot: TVec2;
  Width, Height: double;
begin
  AssertTrue('a title', TitleBlockSize(FLayout, FLayout.FieldValues('1', '1'), Width, Height));
  Spot := TitleCornerSpot(FLayout.Title.Corner, FLayout.Output.Tiles.PaperWidth, FLayout.Output.Tiles.PaperHeight, COVER_MARGIN, Width, Height);
  Result.MinX := Spot.X;
  Result.MinY := Spot.Y;
  Result.MaxX := Spot.X + Width;
  Result.MaxY := Spot.Y + Height;
end;

procedure TTestNestExports.TestKeyClearOfTitleOnCover;
const
  // Short of the key, just into it in a corner above, and well into it
  LINE_COUNTS: array[0..2] of integer = (3, 24, 30);
var
  Corner: TTitleCorner;
  Key, Title: TRect2;
  Landscape: boolean;
  Lines: integer;
  Where: string;
begin
  LayOutTShirt('12', ['8', '10', '12', '14', '16']);
  FLayout.UseDefaultTitle;
  for Landscape in boolean do
  begin
    FLayout.Output.Tiles.PaperWidth := IfThen(Landscape, 297, 210);
    FLayout.Output.Tiles.PaperHeight := IfThen(Landscape, 210, 297);
    for Lines in LINE_COUNTS do
    begin
      FLayout.Title.Fields := nil;
      while Length(FLayout.Title.Fields) < Lines do
        Insert(FIELD_MEASUREMENTS_NAME, FLayout.Title.Fields, 0);
      for Corner in TTitleCorner do
      begin
        FLayout.Title.Corner := Corner;
        Key := PrintedKey(FLayout.Output.Tiles.PaperHeight);
        Title := CoverTitle;
        Where := Format('landscape %s, %d lines, corner %d', [BoolToStr(Landscape, True), Lines, Ord(Corner)]);
        AssertTrue(Where, (Key.MaxX <= Title.MinX) or (Key.MinX >= Title.MaxX) or (Key.MaxY <= Title.MinY) or (Key.MinY >= Title.MaxY));
        AssertTrue('on the paper, ' + Where, (Key.MaxX <= FLayout.Output.Tiles.PaperWidth) and (Key.MaxY <= FLayout.Output.Tiles.PaperHeight));
      end;
    end;
  end;
end;

procedure TTestNestExports.TestKeyOnNarrowRoll;

// The pieces' length down the roll
  function SheetHeight: double;
  var
    Pages: TTilePageArray;
    Rows, Columns: integer;
  begin
    Pages := FLayout.Pages(FLayout.PlacedPieces, Rows, Columns);
    Result := Pages[0].Area.MaxY - Pages[0].Area.MinY;
  end;

var
  Key: TRect2;
  PageLength: double;
begin
  LayOutTShirt('12', ['8', '10', '12', '14', '16']);
  FLayout.UseDefaultTitle;
  FLayout.Output.Kind := okLarge;
  FLayout.Output.RollWidth := 2000;
  Key := PrintedKey(LargeSheetLength(FLayout, SheetHeight));
  AssertNear('beside the title when it fits', FLayout.Output.Tiles.Margin + CHECK_SQUARE_TOP, Key.MinY);
  // Too narrow for the key beside the title
  FLayout.Output.RollWidth := Key.MaxX;
  PageLength := LargeSheetLength(FLayout, SheetHeight);
  Key := PrintedKey(PageLength);
  AssertTrue('on the roll', Key.MaxX <= FLayout.Output.RollWidth - FLayout.Output.Tiles.Margin + FINE_TOLERANCE);
  AssertTrue('below the test square', Key.MinY > FLayout.Output.Tiles.Margin + CHECK_SQUARE_TOP + INCH_TEST_SQUARE_SIDE);
  AssertTrue('above the pieces', Key.MaxY <= PageLength - FLayout.Output.Tiles.Margin - SheetHeight);
end;

// A line for each size can make the block longer than the test square
procedure TTestNestExports.TestHeaderHoldsTallTitle;
var
  Width, Height: double;
  Index, Rows, Columns: integer;
  Pages: TTilePageArray;
  Boxes: TRect2Array;
begin
  LayOutTShirt('12', ['8', '10', '12']);
  FLayout.Output.Kind := okLarge;
  FLayout.Title.Enabled := True;
  for Index := 1 to 35 do
    Insert(FIELD_DATE, FLayout.Title.Fields, 0);
  AssertTrue(TitleBlockSize(FLayout, FLayout.FieldValues('1', '1'), Width, Height));
  AssertTrue('the sheet is longer by it', LargeSheetLength(FLayout, 0) > Height + CHECK_SQUARE_TOP);
  Pages := FLayout.Pages(FLayout.PlacedPieces, Rows, Columns);
  Boxes := PreviewTitleBoxes(FLayout, Pages, FLayout.FieldValues('1', '1'));
  AssertTrue('above the pieces in the preview', Boxes[0].MaxY < Pages[0].Area.MinY);
end;

procedure TTestNestExports.TestNamesAlongEachSize;
var
  Shape: TPlacedPiece;
  Names: TSizeNameArray;
  Counts: array[0..2] of integer = (0, 0, 0);
  First, Second: integer;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  Names := SizeNames(Shape, SIZE_NAME_TEXT_SIZE);
  for First := 0 to High(Names) do
  begin
    Inc(Counts[Names[First].Size]);
    AssertFalse('outside its own line', PointInPolygon(Names[First].At, Shape.Sizes[Names[First].Size].CutLine));
    for Second := First + 1 to High(Names) do
      AssertTrue('clear of each other', Distance(Names[First].At, Names[Second].At) > 1);
  end;
  for First := 0 to High(Counts) do
    AssertTrue('several of each', Counts[First] >= 2);
  AssertEquals('none for one size', 0, Length(SizeNames(Default(TPlacedPiece), SIZE_NAME_TEXT_SIZE)));
end;

procedure TTestNestExports.TestNamesReadableOnFlippedPiece;
var
  Shape: TPlacedPiece;
  Name: TSizeName;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  FLayout.Placements[0].Flipped := True;
  FLayout.Placements[0].Rotation := 180;
  Shape := FLayout.PlacedPieces[0];
  for Name in SizeNames(Shape, SIZE_NAME_TEXT_SIZE) do
  begin
    AssertTrue('never upside down', (Name.Angle < 90 + FINE_TOLERANCE) or (Name.Angle > 270 + FINE_TOLERANCE));
    AssertFalse('still outside', PointInPolygon(Name.At, Shape.Sizes[Name.Size].CutLine));
  end;
end;

procedure TTestNestExports.TestFoldEdgeDrawnOnce;
var
  Shape: TPlacedPiece;
  Sized: TPlacedSize;
  CutRun: TVec2Array;
  Index: integer;
  Fold: TLine2;
begin
  DraftOnFold;
  LayOut('M', ['S', 'M', 'L']);
  Shape := FLayout.PlacedPieces[0];
  AssertEquals(2, Length(Shape.FoldEdge));
  AssertNear('as long as the cutting line', 220, Distance(Shape.FoldEdge[0], Shape.FoldEdge[1]));
  Fold := Line2(Shape.FoldEdge[0], Shape.FoldEdge[1]);
  for Sized in Shape.Sizes do
  begin
    AssertEquals('one line from fold to fold', 1, Length(Sized.CutRuns));
    CutRun := Sized.CutRuns[0];
    for Index := 1 to High(CutRun) do
      AssertTrue('never along the fold', (Distance(CutRun[Index - 1], Fold.ClosestPoint(CutRun[Index - 1], True)) > LOOSE_TOLERANCE) or
        (Distance(CutRun[Index], Fold.ClosestPoint(CutRun[Index], True)) > LOOSE_TOLERANCE));
    AssertNear('all but the fold edge', PolylineLength(Concat(Sized.CutLine, [Sized.CutLine[0]])) - 220, PolylineLength(CutRun));
  end;
  // Without a fold the lines are closed
  AssertTrue(FPattern.SetFoldEdge(FPiece, ''));
  FPattern.Evaluate;
  LayOut('M', ['S', 'M', 'L']);
  AssertEquals(0, Length(FLayout.PlacedPieces[0].FoldEdge));
  AssertEquals(0, Length(FLayout.PlacedPieces[0].Sizes[0].CutRuns));
end;

// Notches and marking lines at each size are those of a layout at that size
// alone, moved as its cutting line is
procedure TTestNestExports.TestMarksOfEachSizeAsAlone;
var
  Nests, Alone: TPlacedPieceArray;
  Each, Place, Index, Common: integer;
  Moved: TVec2;
  Sized: TPlacedSize;
  Found: TLine2;
begin
  LayOutTShirt('12', ['8', '12', '16']);
  Nests := FLayout.PlacedPieces;
  for Each := 0 to 2 do
  begin
    LayOutTShirt(TStringArray.Create('8', '12', '16')[Each], []);
    Alone := FLayout.PlacedPieces;
    AssertEquals(Length(Alone), Length(Nests));
    for Place := 0 to High(Alone) do
    begin
      Sized := Nests[Place].Sizes[Each];
      Moved := Corner(Sized.CutLine) - Corner(Alone[Place].CutLine);
      Common := Length(Nests[Place].CommonMarks);
      AssertEquals('as many marks', Length(Alone[Place].Marks), Common + Length(Sized.Marks));
      for Index := 0 to High(Sized.Marks) do
      begin
        Found := Alone[Place].Marks[Common + Index];
        AssertNear('mark', 0, Distance(Sized.Marks[Index].P1, Found.P1 + Moved));
        AssertNear('mark end', 0, Distance(Sized.Marks[Index].P2, Found.P2 + Moved));
      end;
      AssertEquals('as many lines', Length(Alone[Place].Lines), Length(Sized.Lines));
      for Index := 0 to High(Sized.Lines) do
        AssertNear('line', 0, Distance(Sized.Lines[Index].Points[0], Alone[Place].Lines[Index].Points[0] + Moved));
      AssertNear('seam line', 0, Distance(Sized.SeamLine[0], Alone[Place].SeamLine[0] + Moved));
    end;
  end;
end;

procedure TTestNestExports.TestSeamLinesWhenAsked;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  AssertEquals(0, CountOf('class="seam"', LayoutToSVG(FLayout)));
  AssertEquals('not written', 0, Pos('nestSeamLines', FLayout.SaveToText));
  FLayout.Output.NestSeamLines := True;
  AssertEquals('each size', 3, CountOf('class="seam"', LayoutToSVG(FLayout)));
  AssertTrue('written', Pos('"nestSeamLines": true', FLayout.SaveToText) > 0);
end;

procedure TTestNestExports.TestPDFLayerForEachSize;
var
  Text: string;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  FLayout.Output.Kind := okLarge;
  AssertEquals('', FLayout.Refusal);
  Text := LayoutToPDF(FLayout);
  AssertEquals('layers need 1.5', 1, Pos('%PDF-1.5', Text));
  AssertEquals('a layer a size', 3, CountOf('/Type /OCG', Text));
  AssertEquals('by its name', 1, CountOf(LAYER_NAME_S, Text));
  AssertEquals('each opened', 3, CountOf(' BDC', Text));
  AssertEquals('and closed', 3, CountOf('EMC', Text));
  AssertTrue('the key', Pos('(' + rsKeyHeading + ')', Text) > 0);
  AssertTrue('names run up the sides', Pos(' Tm (S)', Text) > 0);
  FLayout.Output.Kind := okProjector;
  AssertTrue('on a projector too', Pos(' Tm (S)', LayoutToPDF(FLayout)) > 0);
end;

procedure TTestNestExports.TestPDFOfOneSizeHasNoLayers;
var
  Text: string;
begin
  DraftFront;
  LayOut('M', []);
  Text := LayoutToPDF(FLayout);
  AssertEquals(1, Pos('%PDF-1.4', Text));
  AssertEquals(0, CountOf('/OC', Text));
  AssertEquals('no key', 0, Pos('(' + rsKeyHeading + ')', Text));
end;

procedure TTestNestExports.TestTiledPDFHasLayers;
var
  Text: string;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  FLayout.Title.Enabled := True;
  FLayout.Title.Fields := ['size'];
  Text := LayoutToPDF(FLayout);
  AssertEquals('the same three on every page', 3, CountOf('/Type /OCG', Text));
  AssertEquals(CountOf(' BDC', Text), CountOf('EMC', Text));
  AssertEquals('a range needs no font of its own', 0, CountOf('/FontFile', Text));
  AssertEquals('the key on the cover only', 1, CountOf('(' + rsKeyHeading + ')', Text));
end;

procedure TTestNestExports.TestSVGGroupForEachSize;
var
  Text: string;
  Stream: TStringStream;
  Document: TXMLDocument;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Text := LayoutToSVG(FLayout);
  AssertEquals(3, CountOf('class="size"', Text));
  AssertEquals(1, CountOf('data-size="S"', Text));
  AssertEquals('one cutting line each', 3, CountOf('class="cut"', Text));
  Document := nil;
  Stream := TStringStream.Create(Text);
  try
    ReadXMLFile(Document, Stream);
    AssertEquals('svg', string(Document.DocumentElement.TagName));
  finally
    FreeAndNil(Document);
    FreeAndNil(Stream);
  end;
  LayOut('M', []);
  Text := LayoutToSVG(FLayout);
  AssertEquals(0, CountOf('class="size"', Text));
  AssertEquals(0, CountOf('id="key"', Text));
end;

procedure TTestNestExports.TestSVGKeyBelowThePieces;
var
  Text: string;
  Width, Height: double;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Text := LayoutToSVG(FLayout);
  KeyEntries(NestKey(FLayout), Width, Height);
  // The nest is 220 high, and the sheet has 5 mm round it
  AssertTrue('below', Pos('<g id="key" transform="translate(0 230)"', Text) > 0);
  AssertTrue('the sheet reaches round it', Pos(Format('height="%gmm"', [230 + Height + 10]), Text) > 0);
end;

procedure TTestNestExports.TestDXFBlockForEachSize;
var
  Text: string;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  Text := LayoutToDXF(FLayout);
  AssertEquals('each size a block', 3, CountOf('ENDBLK', Text));
  AssertTrue('named with its size', (Pos('_S', Text) > 0) and (Pos('_M', Text) > 0) and (Pos('_L', Text) > 0));
  LayOut('M', []);
  AssertEquals(1, CountOf('ENDBLK', LayoutToDXF(FLayout)));
end;

// A line break in a name cannot add lines to the file
procedure TTestNestExports.TestDXFTextKeepsToItsLine;
const
  LINE_NAME = 'S' + #13#10 + '  0' + #10 + 'FORGED' + #13 + '  1';
var
  Lines: TStringArray;
  Line: string;
begin
  DraftFront;
  FSet.RenameSize(0, LINE_NAME);
  LayOut('M', [LINE_NAME, 'M', 'L']);
  AssertEquals(FSource.LoadError, '', FSource.LoadError);
  Lines := LayoutToDXF(FLayout).Split([#13#10, #10, #13]);
  for Line in Lines do
    AssertFalse('on a line of its own', Trim(Line) = 'FORGED');
  AssertTrue('kept in the text', Pos('FORGED', string.Join(#10, Lines)) > 0);
  // Codes and values in turn, and the end of the last line
  AssertEquals('in pairs', 1, Length(Lines) mod 2);
end;

// Every name is weighed against every other size's lines, which must not take
// minutes at the most sizes a table can have
procedure TTestNestExports.TestManySizesInGoodTime;
const
  MAX_MILLISECONDS = 8000;
var
  Shape: TPlacedPiece;
  Index, Corner: integer;
  Angle, Radius: double;
  Started: QWord;
  Names: TSizeNameArray;
begin
  Shape := Default(TPlacedPiece);
  SetLength(Shape.Sizes, SIZES_MAX_ITEMS);
  for Index := 0 to High(Shape.Sizes) do
  begin
    Shape.Sizes[Index].Size := IntToStr(Index);
    SetLength(Shape.Sizes[Index].CutLine, 400);
    Radius := 300 + 2 * Index;
    for Corner := 0 to High(Shape.Sizes[Index].CutLine) do
    begin
      Angle := 2 * Pi * Corner / Length(Shape.Sizes[Index].CutLine);
      Shape.Sizes[Index].CutLine[Corner] := Vec2(600 + Radius * Cos(Angle), 600 + Radius * Sin(Angle));
    end;
  end;
  Started := GetTickCount64;
  Names := SizeNames(Shape, SIZE_NAME_TEXT_SIZE);
  AssertTrue('each size named', Length(Names) >= 2 * SIZES_MAX_ITEMS);
  AssertTrue('in good time', GetTickCount64 - Started < MAX_MILLISECONDS);
end;

// Refused before a machine profile is chosen too
procedure TTestNestExports.TestMachineDXFRefused;
var
  Bytes: rawbytestring;
  Reason: string;
begin
  DraftFront;
  LayOut('M', ['S', 'M', 'L']);
  AssertFalse(LayoutBytes(FLayout, efMachineDXF, Bytes, Reason));
  AssertEquals(rsExportNestCut, Reason);
end;

initialization
  RegisterTest(TTestNestExports);
end.
