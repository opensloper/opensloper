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

// A layout as a tiled PDF: a cover page with the test square, the page map
// and a print-at-full-size reminder, then one page per tile that has any of a
// piece on it. Pieces cut on a fold print as the half drawn, with the fold's
// bracket, as on a paper pattern.
unit Sloper.Output.LayoutPDF;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.TextFields, Sloper.Output.Layout;

// The PDF as bytes, whatever problems the layout has; callers check first
function LayoutToPDF(Layout: TLayout): rawbytestring;
// The size of the one sheet of large-format or projector output, for the
// page from TLayout.Pages
function OneSheetWidth(Layout: TLayout; const PageWidth: double): double;
function LargeSheetLength(Layout: TLayout; const PageHeight: double): double;
// Refuses, listing the blocking problems in ErrorMessage, or writes the file
function ExportLayoutPDF(Layout: TLayout; const FileName: string; out ErrorMessage: string): boolean;

resourcestring
  rsPDFPrintFullSize = 'Print at 100% / actual size. Do not "fit to page".';
  rsPDFCheckSquare = 'This square must measure %s. If it does not, set the printer calibration in Preferences.';
  rsPDFPages = '%d pages to print, %d blank, %d left out';
  rsPDFProjectorFit = 'Set the projector so that this square measures %s on the material.';
  rsPDFProjectorZoom = 'Show at 100%, then adjust the projector, not the viewer.';
  // The test square's side, put into rsPDFCheckSquare and rsPDFProjectorFit
  rsPDFSquareInches = '4 in';
  rsPDFSquareCentimetres = '10 cm';

implementation

uses
  SysUtils, Math, Classes, Sloper.Core.Geometry, Sloper.Core.Materials, Sloper.Core.Settings, Sloper.Core.Draft, Sloper.Core.Note, Sloper.Core.Stamp,
  Sloper.Core.SizeStyles, Sloper.Output.PDFWriter, Sloper.Output.Tiling, Sloper.Output.TitleBlock, Sloper.Output.NestStyle;

const
  TEST_SQUARE_SIDE = METRIC_TEST_SQUARE_SIDE;
  LETTER_TEST_SQUARE_SIDE = INCH_TEST_SQUARE_SIDE;
  MAP_CELL = 12;
  // Below the test square, in mm
  MAP_TOP = 15;
  CAPTION_SIZE = 9;
  PIECE_LABEL_SIZE = 11;
  TITLE_SIZE = 16;
  BODY_SIZE = 10;
  CUT_LINE_WIDTH = 0.35;
  SEAM_LINE_WIDTH = 0.18;
  MARK_LINE_WIDTH = 0.25;
  SEAM_DASH = 2;
  OVERLAP_DASH = 1.5;
  DIAMOND_SIZE = 3;
  // Light enough that lines and text stay clear on it
  HATCH_SPACING = 6;
  HATCH_GRAY = 0.6;
  HALF_CIRCLE_STEPS = 16;
  PROJECTOR_CUT_WIDTH = 1.5;
  PROJECTOR_SEAM_WIDTH = 0.7;
  PROJECTOR_MARK_WIDTH = 1;
  PROJECTOR_LABEL_SIZE = 28;
  // Room for the header, when there is little or nothing below it
  MIN_PROJECTOR_WIDTH = 130;

type
  TLayoutPrinter = class
  private
    FLayout: TLayout;
    FWriter: TPDFWriter;
    FShapes: TPlacedPieceArray;
    // The sizes of the layout's nests, and for each shape its sizes' names
    FKey: TStringArray;
    FNames: array of TSizeNameArray;
    FPages: TTilePageArray;
    FRowCount, FColumnCount: integer;
    // Where the top left of the page's area lands on the paper
    FOrigin: TVec2;
    FCutWidth, FSeamWidth, FMarkWidth, FLabelSize, FNameSize: double;
    // Pages in the file, and the page being drawn, for {page} and {pages}
    FPageCount, FPageNumber: integer;
    function PagePoint(const Page: TTilePage; const Point: TVec2): TVec2;
    function PagePoints(const Page: TTilePage; const Points: TVec2Array): TVec2Array;
    procedure DrawCover;
    procedure DrawMap(Top: double);
    function DrawCheckBlock(Left, Top: double): double;
    procedure DrawOneSheet;
    procedure DrawTile(const Page: TTilePage);
    procedure DrawFill(const Page: TTilePage; const Shape: TPlacedPiece);
    // The ink: black, or white on a projector's black sheet
    procedure SetInk;
    procedure SetSizeInk(Place: integer);
    procedure DrawKey(Left, Top: double);
    procedure DrawPolyline(const Page: TTilePage; const Points: TVec2Array; Closed: boolean);
    procedure DrawMarkStrokes(const Page: TTilePage; const Strokes: TLine2Array);
    procedure DrawNestSize(const Page: TTilePage; const Sized: TPlacedSize);
    procedure DrawNest(const Page: TTilePage; Index: integer);
    procedure DrawOneSize(const Page: TTilePage; const Shape: TPlacedPiece);
    procedure DrawShape(const Page: TTilePage; Index: integer);
    procedure DrawDiamond(const Page: TTilePage; const Centre: TVec2);
    procedure DrawHalfCircle(const Page: TTilePage; const Centre: TVec2; Inward: double);
    procedure DrawMark(const Page: TTilePage; const Centre: TVec2; Inward: double);
    function PageValues: TFieldValues;
    procedure DrawTitle(Left, Top: double; Boxed: boolean);
    procedure DrawTitleInCorner(PageWidth, PageHeight, Inset: double);
    procedure DrawStamp(const Page: TTilePage; const Note: TSheetNote; Ink: double);
    procedure DrawNotes(const Page: TTilePage);
    procedure DrawMarks(const Page: TTilePage);
  public
    constructor Create(ALayout: TLayout; AWriter: TPDFWriter);
    procedure Print;
  end;

constructor TLayoutPrinter.Create(ALayout: TLayout; AWriter: TPDFWriter);
begin
  FLayout := ALayout;
  FWriter := AWriter;
end;

// Layout space to the page. Calibration corrects a printer that is
// consistently a little off, so it scales everything drawn at true size.
function TLayoutPrinter.PagePoint(const Page: TTilePage; const Point: TVec2): TVec2;
begin
  Result.X := FOrigin.X + (Point.X - Page.Area.MinX) * FLayout.Calibration.X;
  Result.Y := FOrigin.Y + (Point.Y - Page.Area.MinY) * FLayout.Calibration.Y;
end;

function TLayoutPrinter.PagePoints(const Page: TTilePage; const Points: TVec2Array): TVec2Array;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Points));
  for Index := 0 to High(Points) do
    Result[Index] := PagePoint(Page, Points[Index]);
end;

procedure TLayoutPrinter.DrawMap(Top: double);
var
  Index: integer;
  Cell: TRect2;
begin
  for Index := 0 to High(FPages) do
  begin
    Cell.MinX := COVER_MARGIN + FPages[Index].Column * MAP_CELL;
    Cell.MinY := Top + FPages[Index].Row * MAP_CELL;
    Cell.MaxX := Cell.MinX + MAP_CELL;
    Cell.MaxY := Cell.MinY + MAP_CELL;
    FWriter.Rectangle(Cell);
    if not FPages[Index].Blank then
      FWriter.Text(Cell.MinX + 2, Cell.MinY + 7, CAPTION_SIZE, FPages[Index].Caption);
    if FPages[Index].Excluded then
      FWriter.Line(Vec2(Cell.MinX, Cell.MinY), Vec2(Cell.MaxX, Cell.MaxY));
  end;
end;

// The title, the reminder and the test square, from (Left, Top). Returns
// where the block ends.
function TLayoutPrinter.DrawCheckBlock(Left, Top: double): double;
var
  Side: double;
  Square: TRect2;
  Width: string;
begin
  FWriter.Text(Left, Top + 6, TITLE_SIZE, FLayout.Name);
  if FLayout.Output.Kind = okProjector then
    FWriter.Text(Left, Top + 15, BODY_SIZE, rsPDFProjectorZoom)
  else
    FWriter.Text(Left, Top + 15, BODY_SIZE, rsPDFPrintFullSize);
  if FLayout.Output.Paper = 'Letter' then
  begin
    Side := LETTER_TEST_SQUARE_SIDE;
    Width := rsPDFSquareInches;
  end
  else
  begin
    Side := TEST_SQUARE_SIDE;
    Width := rsPDFSquareCentimetres;
  end;
  if FLayout.Output.Kind = okProjector then
    FWriter.Text(Left, Top + 22, BODY_SIZE, Format(rsPDFProjectorFit, [Width]))
  else
    FWriter.Text(Left, Top + 22, BODY_SIZE, Format(rsPDFCheckSquare, [Width]));
  Square.MinX := Left;
  Square.MinY := Top + CHECK_SQUARE_TOP;
  Square.MaxX := Square.MinX + Side * FLayout.Calibration.X;
  Square.MaxY := Square.MinY + Side * FLayout.Calibration.Y;
  FWriter.Rectangle(Square);
  Result := Square.MaxY;
end;

procedure TLayoutPrinter.DrawCover;
var
  Bottom: double;
  Printed, Blank, Excluded: integer;
  Page: TTilePage;
  Map: TRect2;
  KeySpot: TVec2;
  Counts: string;
begin
  FWriter.BeginPage(FLayout.Output.Tiles.PaperWidth, FLayout.Output.Tiles.PaperHeight);
  FWriter.SetLineWidth(MARK_LINE_WIDTH);
  Bottom := DrawCheckBlock(COVER_MARGIN, COVER_MARGIN);
  // The map, with the line that counts the pages
  Map.MinX := COVER_MARGIN;
  Map.MinY := Bottom + 5;
  Map.MaxX := COVER_MARGIN + FColumnCount * MAP_CELL;
  Map.MaxY := Bottom + MAP_TOP + FRowCount * MAP_CELL;
  Printed := 0;
  Blank := 0;
  Excluded := 0;
  for Page in FPages do
    if Page.Blank then
      Inc(Blank)
    else if Page.Excluded then
      Inc(Excluded)
    else
      Inc(Printed);
  Counts := Format(rsPDFPages, [Printed, Blank, Excluded]);
  Map.MaxX := Max(Map.MaxX, COVER_MARGIN + TextWidth(Counts, BODY_SIZE));
  KeySpot := CoverKeySpot(FLayout, FKey, Bottom, Map);
  DrawKey(KeySpot.X, KeySpot.Y);
  FWriter.Text(COVER_MARGIN, Bottom + 10, BODY_SIZE, Counts);
  DrawMap(Bottom + MAP_TOP);
  DrawTitleInCorner(FLayout.Output.Tiles.PaperWidth, FLayout.Output.Tiles.PaperHeight, COVER_MARGIN);
end;

// One sheet: the check block across the top, then the layout, as long as it
// needs to be. For a projector it is light on dark, and the lines are thick
// enough to see on material.
procedure TLayoutPrinter.DrawOneSheet;
var
  Margin, Bottom, SheetWidth, SheetLength: double;
  Page: TTilePage;
  Printable, Whole: TRect2;
  Index: integer;
  KeySpot: TVec2;
begin
  Margin := FLayout.Output.Tiles.Margin;
  Page := FPages[0];
  Bottom := Margin + SheetHeaderHeight(FLayout);
  SheetWidth := OneSheetWidth(FLayout, Page.Area.MaxX - Page.Area.MinX);
  SheetLength := LargeSheetLength(FLayout, Page.Area.MaxY - Page.Area.MinY);
  FWriter.BeginPage(SheetWidth, SheetLength);
  if FLayout.Output.Kind = okProjector then
  begin
    Whole := Default(TRect2);
    Whole.MaxX := SheetWidth;
    Whole.MaxY := SheetLength;
    FWriter.SetGray(0);
    FWriter.FillRectangle(Whole);
    FWriter.SetGray(1);
  end;
  FWriter.SetLineWidth(FMarkWidth);
  DrawCheckBlock(Margin, Margin);
  // Beside the test square, clear of the pieces
  DrawTitle(Margin + LETTER_TEST_SQUARE_SIDE * FLayout.Calibration.X + TITLE_GAP, Margin + CHECK_SQUARE_TOP, False);
  KeySpot := SheetKeySpot(FLayout);
  DrawKey(KeySpot.X, KeySpot.Y);
  FOrigin := Vec2(Margin, Bottom);
  Printable.MinX := Margin;
  Printable.MinY := Bottom;
  Printable.MaxX := SheetWidth - Margin;
  Printable.MaxY := SheetLength - Margin;
  FWriter.PushClip(Printable);
  for Index := 0 to High(FShapes) do
    DrawShape(Page, Index);
  DrawNotes(Page);
  FWriter.PopClip;
end;

function TLayoutPrinter.PageValues: TFieldValues;
begin
  Result := FLayout.FieldValues(IntToStr(FPageNumber), IntToStr(FPageCount));
end;

// Boxed clears what is under it, for a corner of a tile
procedure TLayoutPrinter.DrawTitle(Left, Top: double; Boxed: boolean);
var
  Lines: TStringArray;
  BoxWidth, BoxHeight, Baseline: double;
  Index: integer;
  Box: TRect2;
begin
  if not TitleBlockSize(FLayout, PageValues, BoxWidth, BoxHeight) then
    Exit;
  Lines := FLayout.TitleLines(PageValues);
  Box.MinX := Left;
  Box.MinY := Top;
  Box.MaxX := Left + BoxWidth;
  Box.MaxY := Top + BoxHeight;
  if Boxed then
  begin
    FWriter.SetGray(1);
    FWriter.FillRectangle(Box);
    FWriter.SetGray(0);
  end;
  FWriter.SetDash(0);
  FWriter.SetLineWidth(MARK_LINE_WIDTH);
  FWriter.Rectangle(Box);
  Baseline := Top + TITLE_PADDING;
  for Index := 0 to High(Lines) do
  begin
    Baseline := Baseline + LineHeight(TITLE_TEXT_SIZE);
    FWriter.Text(Left + TITLE_PADDING, Baseline, TITLE_TEXT_SIZE, Lines[Index]);
  end;
end;

procedure TLayoutPrinter.DrawTitleInCorner(PageWidth, PageHeight, Inset: double);
var
  BoxWidth, BoxHeight: double;
  Spot: TVec2;
begin
  if not TitleBlockSize(FLayout, PageValues, BoxWidth, BoxHeight) then
    Exit;
  Spot := TitleCornerSpot(FLayout.Title.Corner, PageWidth, PageHeight, Inset, BoxWidth, BoxHeight);
  DrawTitle(Spot.X, Spot.Y, True);
end;

// A white box goes under the text in the paper's colour, which on a
// projector is black; a callout's leader is drawn as the marks are
// In its own colours; on a projector, whose output is dark, all in the ink
procedure TLayoutPrinter.DrawStamp(const Page: TTilePage; const Note: TSheetNote; Ink: double);
var
  Path: TStampPath;
  Contour: TStampContour;
  Segment: TStampSegment;
  Red, Green, Blue: double;
  Projected: boolean;

  function Placed(const Point: TVec2): TVec2;
  begin
    Result := PagePoint(Page, Vec2(Note.X, Note.Y) + Point * Note.Scale);
  end;

begin
  Projected := FLayout.Output.Kind = okProjector;
  FWriter.SaveState;
  for Path in Note.Drawing.Paths do
  begin
    for Contour in Path.Contours do
    begin
      FWriter.MoveTo(Placed(Contour.Start));
      for Segment in Contour.Segments do
        if Segment.Curve then
          FWriter.CurveTo(Placed(Segment.Control1), Placed(Segment.Control2), Placed(Segment.Finish))
        else
          FWriter.LineTo(Placed(Segment.Finish));
      if Contour.Closed then
        FWriter.ClosePath;
    end;
    if Path.Fill <> STAMP_NO_COLOUR then
      if Projected then
        FWriter.SetFillColor(Ink, Ink, Ink)
      else
      begin
        StampColourParts(Path.Fill, Red, Green, Blue);
        FWriter.SetFillColor(Red, Green, Blue);
      end;
    if Path.Stroke <> STAMP_NO_COLOUR then
    begin
      if Projected then
        FWriter.SetStrokeColor(Ink, Ink, Ink)
      else
      begin
        StampColourParts(Path.Stroke, Red, Green, Blue);
        FWriter.SetStrokeColor(Red, Green, Blue);
      end;
      // Calibration stretches the stroke as it does the shape
      FWriter.SetLineWidth(Path.StrokeWidth * Note.Scale * Sqrt(Abs(FLayout.Calibration.X * FLayout.Calibration.Y)));
    end;
    FWriter.PaintPath(Path.Fill <> STAMP_NO_COLOUR, Path.Stroke <> STAMP_NO_COLOUR, Path.EvenOdd);
  end;
  FWriter.RestoreState;
end;

procedure TLayoutPrinter.DrawNotes(const Page: TTilePage);
var
  Note: TSheetNote;
  Spot, Start: TVec2;
  Lines: TStringArray;
  Index: integer;
  Spread, Frame, Area: TRect2;
  Stroke: TLine2;
  Ink: double;
begin
  Ink := 0;
  if FLayout.Output.Kind = okProjector then
    Ink := 1;
  for Note in PrintedNotes(FLayout, FShapes) do
  begin
    Frame := NoteFrameBounds(Note, PageValues);
    Spread := NoteSpread(Note, PageValues);
    if (Spread.MaxX < Page.Area.MinX) or (Spread.MinX > Page.Area.MaxX) or (Spread.MaxY < Page.Area.MinY) or (Spread.MinY > Page.Area.MaxY) then
      Continue;
    FWriter.SetGray(Ink);
    if (Note.Leader <> nlNone) and LeaderStart(Frame, Note.Tip, Start) then
    begin
      FWriter.SetLineWidth(FMarkWidth);
      for Stroke in LeaderStrokes(Start, Note.Tip, Note.Leader) do
        FWriter.Line(PagePoint(Page, Stroke.P1), PagePoint(Page, Stroke.P2));
      if Note.Leader = nlDot then
        FWriter.FillPolygon(PagePoints(Page, LeaderDot(Note.Tip)));
    end;
    if Note.Boxed then
    begin
      Spot := PagePoint(Page, Vec2(Frame.MinX, Frame.MinY));
      Area.MinX := Spot.X;
      Area.MinY := Spot.Y;
      Spot := PagePoint(Page, Vec2(Frame.MaxX, Frame.MaxY));
      Area.MaxX := Spot.X;
      Area.MaxY := Spot.Y;
      FWriter.SetGray(1 - Ink);
      FWriter.FillRectangle(Area);
      FWriter.SetGray(Ink);
    end;
    if HasDrawing(Note.Drawing) then
    begin
      DrawStamp(Page, Note, Ink);
      Continue;
    end;
    Lines := TextLines(ExpandFields(Note.Text, PageValues));
    for Index := 0 to High(Lines) do
    begin
      Spot := PagePoint(Page, Vec2(NoteLineLeft(Note, PageValues, Lines[Index]), Note.Y + (Index + 1) * LineHeight(Note.Size)));
      FWriter.Text(Spot.X, Spot.Y, Note.Size, Lines[Index], Note.Style);
    end;
  end;
end;

// Under the lines. A piece with no material stays unfilled, and on a projector
// nothing is filled, as its output is dark.
procedure TLayoutPrinter.DrawFill(const Page: TTilePage; const Shape: TPlacedPiece);
var
  Tint: TMaterialColor;
  Stroke: TLine2;
begin
  if (FLayout.Output.Kind = okProjector) or not Shape.Look.Filled then
    Exit;
  case FLayout.Output.Fill of
    lfTint:
    begin
      Tint := MaterialTint(Shape.Look.Color);
      FWriter.SetColor(Tint.Red / 255, Tint.Green / 255, Tint.Blue / 255);
      FWriter.FillPolygon(PagePoints(Page, Shape.Outline));
      FWriter.SetGray(0);
    end;
    lfHatch:
    begin
      FWriter.SetDash(0);
      FWriter.SetLineWidth(FMarkWidth);
      FWriter.SetGray(HATCH_GRAY);
      for Stroke in HatchLines(Shape.Outline, HATCH_SPACING, Shape.Look.HatchAngle) do
        FWriter.Line(PagePoint(Page, Stroke.P1), PagePoint(Page, Stroke.P2));
      FWriter.SetGray(0);
    end;
  end;
end;

// One of the red, green and blue parts of #rrggbb, from 0 to 1
function HexPart(const Color: string; Part: integer): double;
begin
  Result := StrToIntDef('$' + Copy(Color, 2 + 2 * Part, 2), 0) / 255;
end;

procedure TLayoutPrinter.SetInk;
begin
  if FLayout.Output.Kind = okProjector then
    FWriter.SetGray(1)
  else
    FWriter.SetGray(0);
end;

procedure TLayoutPrinter.SetSizeInk(Place: integer);
var
  Colour: TSizeColour;
begin
  Colour := SizeColour(Place, Length(FKey));
  if FLayout.Output.Kind = okProjector then
    Colour := LightSizeColour(Colour);
  FWriter.SetColor(Colour.Red / High(byte), Colour.Green / High(byte), Colour.Blue / High(byte));
end;

// Each size's line and name under a heading; nothing without a nest
procedure TLayoutPrinter.DrawKey(Left, Top: double);
var
  Entries: TKeyEntryArray;
  Width, Height: double;
  Corner: TVec2;
  Index: integer;
begin
  Entries := KeyEntries(FKey, Width, Height);
  if Length(Entries) = 0 then
    Exit;
  Corner := Vec2(Left, Top);
  FWriter.Text(Left, Top + LineHeight(KEY_TEXT_SIZE) / 2, KEY_TEXT_SIZE, rsKeyHeading);
  FWriter.SetLineWidth(FCutWidth);
  for Index := 0 to High(Entries) do
  begin
    SetSizeInk(Index);
    FWriter.SetDashPattern(SizeDashes(Index));
    FWriter.Line(Corner + Entries[Index].Sample.P1, Corner + Entries[Index].Sample.P2);
    SetInk;
    FWriter.Text(Left + Entries[Index].NameAt.X, Top + Entries[Index].NameAt.Y, KEY_TEXT_SIZE, FKey[Index]);
  end;
  FWriter.SetDash(0);
  FWriter.SetLineWidth(FMarkWidth);
end;

procedure TLayoutPrinter.DrawPolyline(const Page: TTilePage; const Points: TVec2Array; Closed: boolean);
begin
  FWriter.Polyline(PagePoints(Page, Points), Closed);
end;

procedure TLayoutPrinter.DrawMarkStrokes(const Page: TTilePage; const Strokes: TLine2Array);
var
  Stroke: TLine2;
begin
  FWriter.SetDash(0);
  FWriter.SetLineWidth(FMarkWidth);
  for Stroke in Strokes do
    FWriter.Line(PagePoint(Page, Stroke.P1), PagePoint(Page, Stroke.P2));
end;

// A nest's lines at one size: its colour, and its dashes but for what is too
// short for them. A marking line keeps its role's colour and width.
procedure TLayoutPrinter.DrawNestSize(const Page: TTilePage; const Sized: TPlacedSize);
var
  Place: integer;
  Run: TVec2Array;
  Line: TPlacedLine;
begin
  Place := KeyPlace(FKey, Sized.Size);
  for Line in Sized.Lines do
  begin
    SetInk;
    FWriter.SetLineWidth(FMarkWidth);
    if Line.Style.Custom then
    begin
      FWriter.SetLineWidth(Line.Style.Width);
      FWriter.SetColor(HexPart(Line.Style.Color, 0), HexPart(Line.Style.Color, 1), HexPart(Line.Style.Color, 2));
    end
    else if Line.Role = erCut then
      FWriter.SetLineWidth(FCutWidth);
    FWriter.SetDashPattern(SizeDashes(Place));
    DrawPolyline(Page, Line.Points, False);
  end;
  SetSizeInk(Place);
  FWriter.SetDashPattern(SizeDashes(Place));
  FWriter.SetLineWidth(FCutWidth);
  if Length(Sized.CutRuns) = 0 then
    DrawPolyline(Page, Sized.CutLine, True);
  for Run in Sized.CutRuns do
    DrawPolyline(Page, Run, False);
  if FLayout.Output.NestSeamLines and (Length(Sized.SeamLine) > 0) then
  begin
    FWriter.SetLineWidth(FSeamWidth);
    DrawPolyline(Page, Sized.SeamLine, True);
  end;
  DrawMarkStrokes(Page, Sized.Marks);
end;

// Each size in its own layer, then what belongs to none
procedure TLayoutPrinter.DrawNest(const Page: TTilePage; Index: integer);
var
  Shape: TPlacedPiece;
  Size: integer;
  Name: TSizeName;
  Spot: TVec2;
begin
  Shape := FShapes[Index];
  for Size := 0 to High(Shape.Sizes) do
  begin
    FWriter.BeginLayer(Format(rsKeySize, [Shape.Sizes[Size].Size]));
    DrawNestSize(Page, Shape.Sizes[Size]);
    for Name in FNames[Index] do
      if Name.Size = Size then
      begin
        Spot := PagePoint(Page, Name.At);
        FWriter.TurnedText(Spot.X, Spot.Y, FNameSize, Name.Angle, Shape.Sizes[Size].Size);
      end;
    FWriter.EndLayer;
  end;
  SetInk;
  FWriter.SetDash(0);
  FWriter.SetLineWidth(FCutWidth);
  DrawPolyline(Page, Shape.FoldEdge, False);
  DrawMarkStrokes(Page, Shape.CommonMarks);
end;

procedure TLayoutPrinter.DrawShape(const Page: TTilePage; Index: integer);
var
  Shape: TPlacedPiece;
  Spot: TVec2;
begin
  Shape := FShapes[Index];
  DrawFill(Page, Shape);
  if Length(Shape.Sizes) > 0 then
    DrawNest(Page, Index)
  else
    DrawOneSize(Page, Shape);
  if Shape.ShowLabel then
  begin
    Spot := PagePoint(Page, Shape.LabelAt);
    FWriter.Text(Spot.X, Spot.Y, FLabelSize, Shape.Caption);
  end;
end;

procedure TLayoutPrinter.DrawOneSize(const Page: TTilePage; const Shape: TPlacedPiece);
var
  Line: TPlacedLine;
begin
  FWriter.SetDash(0);
  FWriter.SetLineWidth(FCutWidth);
  FWriter.Polyline(PagePoints(Page, Shape.CutLine), True);
  if Length(Shape.SeamLine) > 0 then
  begin
    FWriter.SetDash(SEAM_DASH);
    FWriter.SetLineWidth(FSeamWidth);
    FWriter.Polyline(PagePoints(Page, Shape.SeamLine), True);
  end;
  DrawMarkStrokes(Page, Shape.Marks);
  for Line in Shape.Lines do
  begin
    // An output profile's own look, or the built-in one
    if Line.Style.Custom then
    begin
      FWriter.SetDashPattern(Line.Style.Dashes);
      FWriter.SetLineWidth(Line.Style.Width);
      FWriter.SetColor(HexPart(Line.Style.Color, 0), HexPart(Line.Style.Color, 1), HexPart(Line.Style.Color, 2));
    end
    else
    begin
      FWriter.SetDashPattern(ROLE_DASHES[Line.Role]);
      if Line.Role = erCut then
        FWriter.SetLineWidth(FCutWidth)
      else
        FWriter.SetLineWidth(FMarkWidth);
    end;
    FWriter.Polyline(PagePoints(Page, Line.Points), False);
    if Line.Style.Custom then
      SetInk;
  end;
  FWriter.SetDash(0);
end;

procedure TLayoutPrinter.DrawDiamond(const Page: TTilePage; const Centre: TVec2);
var
  Spot: TVec2;
  Points: TVec2Array;
begin
  Spot := PagePoint(Page, Centre);
  Points := nil;
  SetLength(Points, 4);
  Points[0] := Spot + Vec2(0, -DIAMOND_SIZE);
  Points[1] := Spot + Vec2(DIAMOND_SIZE, 0);
  Points[2] := Spot + Vec2(0, DIAMOND_SIZE);
  Points[3] := Spot + Vec2(-DIAMOND_SIZE, 0);
  FWriter.Polyline(Points, True);
end;

// Each page prints the half on its own side of the overlap's middle, so that
// with one sheet over the other the two halves make a circle
procedure TLayoutPrinter.DrawHalfCircle(const Page: TTilePage; const Centre: TVec2; Inward: double);
var
  Spot: TVec2;
  Points: TVec2Array;
  Index: integer;
begin
  Spot := PagePoint(Page, Centre);
  Points := nil;
  SetLength(Points, HALF_CIRCLE_STEPS + 1);
  for Index := 0 to HALF_CIRCLE_STEPS do
    Points[Index] := PolarPoint(Spot, DIAMOND_SIZE, Inward - 90 + 180 * Index / HALF_CIRCLE_STEPS);
  FWriter.Polyline(Points, True);
end;

procedure TLayoutPrinter.DrawMark(const Page: TTilePage; const Centre: TVec2; Inward: double);
begin
  if FLayout.Output.Marks = lkHalfCircle then
    DrawHalfCircle(Page, Centre, Inward)
  else
    DrawDiamond(Page, Centre);
end;

// In the middle of each overlap, so neighbouring pages print the same marks
// and line up on them. Inward is the way into the page, as an angle seen on
// the page: 270 points down from the top edge.
procedure TLayoutPrinter.DrawMarks(const Page: TTilePage);
var
  Overlap, MiddleX, MiddleY: double;
begin
  if FLayout.Output.Marks = lkNone then
    Exit;
  Overlap := FLayout.Output.Tiles.Overlap;
  MiddleX := (Page.Area.MinX + Page.Area.MaxX) / 2;
  MiddleY := (Page.Area.MinY + Page.Area.MaxY) / 2;
  FWriter.SetDash(0);
  FWriter.SetLineWidth(MARK_LINE_WIDTH);
  if Page.Column > 0 then
    DrawMark(Page, Vec2(Page.Area.MinX + Overlap / 2, MiddleY), 0);
  if Page.Column < FColumnCount - 1 then
    DrawMark(Page, Vec2(Page.Area.MaxX - Overlap / 2, MiddleY), 180);
  if Page.Row > 0 then
    DrawMark(Page, Vec2(MiddleX, Page.Area.MinY + Overlap / 2), 270);
  if Page.Row < FRowCount - 1 then
    DrawMark(Page, Vec2(MiddleX, Page.Area.MaxY - Overlap / 2), 90);
end;

procedure TLayoutPrinter.DrawTile(const Page: TTilePage);
var
  Tiles: TTileSettings;
  Printable: TRect2;
  Index: integer;
begin
  Tiles := FLayout.Output.Tiles;
  FWriter.BeginPage(Tiles.PaperWidth, Tiles.PaperHeight);
  Printable.MinX := Tiles.Margin;
  Printable.MinY := Tiles.Margin;
  Printable.MaxX := Tiles.PaperWidth - Tiles.Margin;
  Printable.MaxY := Tiles.PaperHeight - Tiles.Margin;
  FWriter.SetDash(OVERLAP_DASH);
  FWriter.SetLineWidth(SEAM_LINE_WIDTH);
  FWriter.Rectangle(Printable);
  FWriter.SetDash(0);
  FWriter.Text(Tiles.Margin + 1, Tiles.Margin + 4, CAPTION_SIZE, Page.Caption);
  FWriter.PushClip(Printable);
  for Index := 0 to High(FShapes) do
    if ShapeTouches(FShapes[Index], Page.Area) then
      DrawShape(Page, Index);
  DrawMarks(Page);
  DrawNotes(Page);
  FWriter.PopClip;
  if FLayout.Title.EveryPage then
    DrawTitleInCorner(Tiles.PaperWidth, Tiles.PaperHeight, Tiles.Margin + TITLE_PADDING);
end;

procedure TLayoutPrinter.Print;
var
  Index: integer;
begin
  FShapes := FLayout.PlacedPieces;
  FPages := FLayout.Pages(FShapes, FRowCount, FColumnCount);
  FKey := NestKey(FLayout);
  FPageCount := 1;
  FPageNumber := 1;
  FCutWidth := CUT_LINE_WIDTH;
  FSeamWidth := SEAM_LINE_WIDTH;
  FMarkWidth := MARK_LINE_WIDTH;
  FLabelSize := PIECE_LABEL_SIZE;
  FNameSize := SIZE_NAME_TEXT_SIZE;
  if FLayout.Output.Kind = okProjector then
  begin
    FCutWidth := PROJECTOR_CUT_WIDTH;
    FSeamWidth := PROJECTOR_SEAM_WIDTH;
    FMarkWidth := PROJECTOR_MARK_WIDTH;
    FLabelSize := PROJECTOR_LABEL_SIZE;
    FNameSize := PROJECTOR_SIZE_NAME_TEXT_SIZE;
  end;
  SetLength(FNames, Length(FShapes));
  for Index := 0 to High(FShapes) do
    FNames[Index] := SizeNames(FShapes[Index], FNameSize);
  if FLayout.Output.Kind <> okTiled then
  begin
    DrawOneSheet;
    Exit;
  end;
  FOrigin := Vec2(FLayout.Output.Tiles.Margin, FLayout.Output.Tiles.Margin);
  for Index := 0 to High(FPages) do
    if not FPages[Index].Blank and not FPages[Index].Excluded then
      Inc(FPageCount);
  DrawCover;
  for Index := 0 to High(FPages) do
    if not FPages[Index].Blank and not FPages[Index].Excluded then
    begin
      Inc(FPageNumber);
      DrawTile(FPages[Index]);
    end;
end;

function OneSheetWidth(Layout: TLayout; const PageWidth: double): double;
var
  KeyWidth, KeyHeight: double;
begin
  if Layout.Output.Kind = okLarge then
    Result := Layout.Output.RollWidth
  else if Layout.Output.Kind = okMaterial then
    Result := Layout.Output.MaterialWidth + 2 * Layout.Output.Tiles.Margin
  else
  begin
    Result := Max(MIN_PROJECTOR_WIDTH, 2 * Layout.Output.Tiles.Margin + PageWidth * Layout.Calibration.X);
    // Room for the key in the header
    KeyEntries(NestKey(Layout), KeyWidth, KeyHeight);
    if KeyWidth > 0 then
      Result := Max(Result, KeyLeft(Layout) + KeyWidth + Layout.Output.Tiles.Margin);
  end;
end;

function LargeSheetLength(Layout: TLayout; const PageHeight: double): double;
begin
  Result := 2 * Layout.Output.Tiles.Margin + SheetHeaderHeight(Layout) + PageHeight * Layout.Calibration.Y;
end;

function LayoutToPDF(Layout: TLayout): rawbytestring;
var
  Writer: TPDFWriter;
  Printer: TLayoutPrinter;
begin
  Writer := nil;
  Printer := nil;
  try
    Writer := TPDFWriter.Create;
    Printer := TLayoutPrinter.Create(Layout, Writer);
    Printer.Print;
    Result := Writer.Finish;
  finally
    FreeAndNil(Printer);
    FreeAndNil(Writer);
  end;
end;

function ExportLayoutPDF(Layout: TLayout; const FileName: string; out ErrorMessage: string): boolean;
begin
  ErrorMessage := Layout.Refusal;
  Result := (ErrorMessage = '') and WriteBytesToFile(FileName, LayoutToPDF(Layout), ErrorMessage);
end;

end.
