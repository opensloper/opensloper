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

// How a nest's sizes are told apart on paper: each size's place in the key,
// its name along its cutting line, and the key itself.
unit Sloper.Output.NestStyle;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.SizeStyles, Sloper.Output.Layout;

const
  // In points: names along the lines, larger to read from a projector, and
  // those in the key
  SIZE_NAME_TEXT_SIZE = 6;
  PROJECTOR_SIZE_NAME_TEXT_SIZE = 16;
  KEY_TEXT_SIZE = 9;

type
  // A size's name on its cutting line. At is where its baseline starts, and
  // it runs at Angle, which never turns it upside down.
  TSizeName = record
    At: TVec2;
    Angle: double;
    // The index in TPlacedPiece.Sizes
    Size: integer;
  end;

  TSizeNameArray = array of TSizeName;

  // A size in the key: its line from Sample.P1, and its name's baseline
  TKeyEntry = record
    Sample: TLine2;
    NameAt: TVec2;
  end;

  TKeyEntryArray = array of TKeyEntry;

// The sizes of every nest in the layout, in the order of their table. Sizes of
// a second table that the first does not have follow.
function NestKey(Layout: TLayout): TStringArray;
// A size's place in the key, which gives its colour and dashes
function KeyPlace(const Key: TStringArray; const Size: string): integer;
// Where each size's name goes along its cutting line: outside it, several
// times round, clear of the other sizes' lines and names where there is room.
// TextSize is in points.
function SizeNames(const Shape: TPlacedPiece; TextSize: double): TSizeNameArray;
// The key's rows below its heading, from its top left at (0, 0), in as many
// columns as it takes, with its width and height
function KeyEntries(const Key: TStringArray; out Width, Height: double): TKeyEntryArray;
// Where the key's left edge goes on the cover, or above one sheet: beside the
// test square, and there beside the title block too
function KeyLeft(Layout: TLayout): double;
// The room above one sheet, for the test square, the title block and the key
function SheetHeaderHeight(Layout: TLayout): double;
// The key's top left above one sheet: beside the title block, or on a row of
// its own below it where the sheet is too narrow
function SheetKeySpot(Layout: TLayout): TVec2;
// The key's top left on the cover of tiled output, clear of the title block.
// SquareFoot is the foot of the test square, and Map is the map of the pages.
function CoverKeySpot(Layout: TLayout; const Key: TStringArray; SquareFoot: double; const Map: TRect2): TVec2;

resourcestring
  rsKeyHeading = 'Sizes';
  rsKeySize = 'Size %s';

implementation

uses
  Math, StrUtils, Sloper.Core.Numeric, Sloper.Core.PatternSources, Sloper.Core.TextFields, Sloper.Core.Settings, Sloper.Output.PieceOutline,
  Sloper.Output.TitleBlock;

const
  // A capital's height, as a share of the text's size
  CAP_HEIGHT = 0.72;
  // Between the line and its name, and between a name and anything else, in mm
  NAME_GAP = 0.6;
  NAME_CLEARANCE = 0.3;
  // About how far apart a size's names are, in mm, and how many at most
  NAME_SPACING = 300;
  MIN_NAMES = 2;
  MAX_NAMES = 8;
  // How far along the line the next place to try is, in mm
  NAME_STEP = 6;
  // Cells each way in the grid that finds the lines near a place
  GRID_CELLS = 32;
  // So rounding cannot leave a line out of a cell it only just touches, in mm
  GRID_SLACK = 1E-6;
  // A line whose ends are this much nearer than it is long turns a corner
  STRAIGHT_SHARE = 0.97;
  // The key, in mm. Its rows draw closer before a second column is needed,
  // which a cover of A4 has no room for.
  KEY_MAX_HEIGHT = 100;
  KEY_ROW_HEIGHT = 5;
  KEY_MIN_ROW_HEIGHT = 3.3;
  KEY_SAMPLE_LENGTH = 25;
  KEY_SAMPLE_GAP = 2;
  KEY_COLUMN_GAP = 6;
  // Between the key and what is round it on the cover
  KEY_CLEARANCE = 4;
  // How far down its row a name's baseline is
  KEY_BASELINE = 0.7;

type
  TSizedSegment = record
    Line: TLine2;
    // The index of its size
    Size: integer;
  end;

  TSegmentList = array of integer;

  // The segments of every size's cutting line by where they are: each cell of
  // a grid over them all lists those that run through it
  TSegmentGrid = record
    Segments: array of TSizedSegment;
    Bounds: TRect2;
    Cells: array[0..GRID_CELLS - 1, 0..GRID_CELLS - 1] of TSegmentList;
  end;

function NestKey(Layout: TLayout): TStringArray;
var
  Source: TPatternSource;
  Size: string;
begin
  Result := nil;
  for Source in Layout.Sources do
    for Size in Source.NestSizes do
      if IndexText(Size, Result) < 0 then
        Insert(Size, Result, Length(Result));
end;

function KeyPlace(const Key: TStringArray; const Size: string): integer;
begin
  Result := Max(0, IndexText(Size, Key));
end;

// The lines drawn for a size: closed, unless its fold edge is left out
function CutLines(const Sized: TPlacedSize): TPolylineArray;
begin
  if Length(Sized.CutRuns) > 0 then
    Exit(Sized.CutRuns);
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Concat(Sized.CutLine, [Sized.CutLine[0]]);
end;

procedure AddSegments(var Grid: TSegmentGrid; const Lines: TPolylineArray; Size: integer);
var
  Line: TVec2Array;
  Count, Index: integer;
begin
  for Line in Lines do
  begin
    Count := Length(Grid.Segments);
    SetLength(Grid.Segments, Count + Max(0, High(Line)));
    for Index := 1 to High(Line) do
    begin
      Grid.Segments[Count + Index - 1].Line := Line2(Line[Index - 1], Line[Index]);
      Grid.Segments[Count + Index - 1].Size := Size;
    end;
  end;
end;

// The cell a place is in, the nearest one when it is outside them all
function CellAt(Value, First, Last: double): integer;
begin
  Result := 0;
  if Last > First then
    Result := Trunc(EnsureRange((Value - First) / (Last - First), 0, 1) * (GRID_CELLS - 1));
end;

procedure FillGrid(var Grid: TSegmentGrid);
var
  Each, Across, Down, FirstAcross, LastAcross: integer;
  Start, Finish: TVec2;
  CellWidth, StartY, FinishY: double;

// How far down the segment is at X, which may be past an end
  function DownAt(X: double): double;
  begin
    if Finish.X = Start.X then
      Exit(Start.Y);
    Result := Start.Y + (Finish.Y - Start.Y) * EnsureRange((X - Start.X) / (Finish.X - Start.X), 0, 1);
  end;

begin
  if Length(Grid.Segments) = 0 then
    Exit;
  Start := Grid.Segments[0].Line.P1;
  Grid.Bounds.MinX := Start.X;
  Grid.Bounds.MaxX := Start.X;
  Grid.Bounds.MinY := Start.Y;
  Grid.Bounds.MaxY := Start.Y;
  for Each := 0 to High(Grid.Segments) do
    for Start in [Grid.Segments[Each].Line.P1, Grid.Segments[Each].Line.P2] do
    begin
      Grid.Bounds.MinX := Min(Grid.Bounds.MinX, Start.X);
      Grid.Bounds.MaxX := Max(Grid.Bounds.MaxX, Start.X);
      Grid.Bounds.MinY := Min(Grid.Bounds.MinY, Start.Y);
      Grid.Bounds.MaxY := Max(Grid.Bounds.MaxY, Start.Y);
    end;
  CellWidth := (Grid.Bounds.MaxX - Grid.Bounds.MinX) / (GRID_CELLS - 1);
  for Each := 0 to High(Grid.Segments) do
  begin
    Start := Grid.Segments[Each].Line.P1;
    Finish := Grid.Segments[Each].Line.P2;
    if Start.X > Finish.X then
    begin
      Start := Finish;
      Finish := Grid.Segments[Each].Line.P1;
    end;
    FirstAcross := CellAt(Start.X - GRID_SLACK, Grid.Bounds.MinX, Grid.Bounds.MaxX);
    LastAcross := CellAt(Finish.X + GRID_SLACK, Grid.Bounds.MinX, Grid.Bounds.MaxX);
    for Across := FirstAcross to LastAcross do
    begin
      // Only as much of it as is in this column
      StartY := DownAt(Grid.Bounds.MinX + Across * CellWidth - GRID_SLACK);
      FinishY := DownAt(Grid.Bounds.MinX + (Across + 1) * CellWidth + GRID_SLACK);
      if Finish.X = Start.X then
        FinishY := Finish.Y;
      for Down := CellAt(Min(StartY, FinishY) - GRID_SLACK, Grid.Bounds.MinY, Grid.Bounds.MaxY) to CellAt(Max(StartY, FinishY) +
          GRID_SLACK, Grid.Bounds.MinY, Grid.Bounds.MaxY) do
        Insert(Each, Grid.Cells[Across, Down], Length(Grid.Cells[Across, Down]));
    end;
  end;
end;

// How far the point is from the nearest line of a size other than Size, no
// more than Enough
function Clearance(const Point: TVec2; const Grid: TSegmentGrid; Size: integer; Enough: double): double;
var
  Across, Down, Each: integer;

  procedure Measure(const Segment: TSizedSegment);
  begin
    // Most are not near enough
    if (Segment.Size = Size) or (Min(Segment.Line.P1.X, Segment.Line.P2.X) > Point.X + Result) or
      (Max(Segment.Line.P1.X, Segment.Line.P2.X) < Point.X - Result) or (Min(Segment.Line.P1.Y, Segment.Line.P2.Y) > Point.Y + Result) or
      (Max(Segment.Line.P1.Y, Segment.Line.P2.Y) < Point.Y - Result) then
      Exit;
    Result := Min(Result, Distance(Point, Segment.Line.ClosestPoint(Point, False)));
  end;

begin
  Result := Enough;
  for Across := CellAt(Point.X - Enough, Grid.Bounds.MinX, Grid.Bounds.MaxX) to CellAt(Point.X + Enough, Grid.Bounds.MinX, Grid.Bounds.MaxX) do
    for Down := CellAt(Point.Y - Enough, Grid.Bounds.MinY, Grid.Bounds.MaxY) to CellAt(Point.Y + Enough, Grid.Bounds.MinY, Grid.Bounds.MaxY) do
      for Each in Grid.Cells[Across, Down] do
        Measure(Grid.Segments[Each]);
end;

// How far along the line each of its points is
function Distances(const Line: TVec2Array): TDoubleArray;
var
  Index: integer;
begin
  Result := nil;
  SetLength(Result, Length(Line));
  for Index := 1 to High(Line) do
    Result[Index] := Result[Index - 1] + Distance(Line[Index - 1], Line[Index]);
end;

// The point this far along the line, whose Distances are At
function PointAlong(const Line: TVec2Array; const At: TDoubleArray; Along: double): TVec2;
var
  First, Last, Middle: integer;
begin
  if Along >= At[High(At)] then
    Exit(Line[High(Line)]);
  // The first point as far along or further ends the segment it is on
  First := 1;
  Last := High(At);
  while First < Last do
  begin
    Middle := (First + Last) div 2;
    if At[Middle] >= Along then
      Last := Middle
    else
      First := Middle + 1;
  end;
  if At[First] <= At[First - 1] then
    Exit(Line[First]);
  Result := Lerp(Line[First - 1], Line[First], (Along - At[First - 1]) / (At[First] - At[First - 1]));
end;

function SizeNames(const Shape: TPlacedPiece; TextSize: double): TSizeNameArray;
var
  // The middles of the names placed, and how long each is
  Middles: TVec2Array;
  Lengths: TDoubleArray;
  // The lines of every size
  Grid: TSegmentGrid;
  CapHeight, Needed: double;

// How clear the name is with its middle this far along Line, 0 when it
// cannot go there; no more than Needed
  function Room(const Line: TVec2Array; const At: TDoubleArray; Along, NameLength: double; Size, Side: integer; out Name: TSizeName; out Middle: TVec2): double;
  var
    First, Last, Direction, Outward: TVec2;
    Each: integer;
  begin
    Name := Default(TSizeName);
    First := PointAlong(Line, At, Along - NameLength / 2);
    Last := PointAlong(Line, At, Along + NameLength / 2);
    Middle := Lerp(First, Last, 0.5);
    if Distance(First, Last) < STRAIGHT_SHARE * NameLength then
      Exit(0);
    Direction := (Last - First).Normalized;
    Outward := LeftOf(Direction) * Side * (NAME_GAP + CapHeight / 2);
    // A line others share is no place to say whose it is
    Result := Clearance(Middle, Grid, Size, Needed);
    Middle := Middle + Outward;
    First := First + Outward;
    Last := Last + Outward;
    // Off the sheet's top or left it would be cut off
    if Min(Min(First.X, Last.X), Min(First.Y, Last.Y)) < CapHeight then
      Exit(0);
    for Each := 0 to High(Middles) do
      if Distance(Middle, Middles[Each]) < (NameLength + Lengths[Each]) / 2 + NAME_CLEARANCE then
        Exit(0);
    Result := Min(Result, Clearance(First, Grid, Size, Needed));
    Result := Min(Result, Clearance(Middle, Grid, Size, Needed));
    Result := Min(Result, Clearance(Last, Grid, Size, Needed));
    // Read from the left, or going up
    if (Direction.X < -DEFAULT_TOLERANCE) or ((Abs(Direction.X) <= DEFAULT_TOLERANCE) and (Direction.Y > 0)) then
      Direction := Direction * -1;
    Name.At := Middle - Direction * (NameLength / 2) - LeftOf(Direction) * (CapHeight / 2);
    Name.Angle := AngleBetween(Vec2(0, 0), Direction);
  end;

  // One name near Target along Line, in the roomiest place within Reach
  procedure AddName(const Line: TVec2Array; const At: TDoubleArray; Target, Reach, LineLength, NameLength: double; Size, Side: integer);
  var
    Name, Best: TSizeName;
    Middle, BestMiddle: TVec2;
    Step, Clear, BestClear, Along: double;
  begin
    BestClear := 0;
    Best := Default(TSizeName);
    BestMiddle := Vec2(0, 0);
    Step := 0;
    while (Abs(Step) <= Reach) and (BestClear < Needed) do
    begin
      Along := Target + Step;
      if (Along >= NameLength / 2) and (Along <= LineLength - NameLength / 2) then
      begin
        Clear := Room(Line, At, Along, NameLength, Size, Side, Name, Middle);
        if Clear > BestClear then
        begin
          BestClear := Clear;
          Best := Name;
          BestMiddle := Middle;
        end;
      end;
      // On one side, then as far on the other
      if Step > 0 then
        Step := -Step
      else
        Step := NAME_STEP - Step;
    end;
    if BestClear <= 0 then
      Exit;
    Best.Size := Size;
    Insert(Best, Result, Length(Result));
    Insert(BestMiddle, Middles, Length(Middles));
    Insert(NameLength, Lengths, Length(Lengths));
  end;

var
  Lines: array of TPolylineArray;
  Line: TVec2Array;
  At: TDoubleArray;
  Size, Slot, Slots, Side: integer;
  LineLength, NameLength, Reach: double;
begin
  Result := nil;
  Middles := nil;
  Lengths := nil;
  Grid := Default(TSegmentGrid);
  CapHeight := TextSize * POINTS_TO_MM * CAP_HEIGHT;
  Needed := CapHeight / 2 + NAME_CLEARANCE;
  Lines := nil;
  SetLength(Lines, Length(Shape.Sizes));
  for Size := 0 to High(Lines) do
  begin
    Lines[Size] := CutLines(Shape.Sizes[Size]);
    AddSegments(Grid, Lines[Size], Size);
  end;
  FillGrid(Grid);
  for Size := 0 to High(Lines) do
  begin
    // The inside is on the left of a line that runs anticlockwise
    Side := -1;
    if IsClockwise(Shape.Sizes[Size].CutLine) then
      Side := 1;
    NameLength := TextWidth(Shape.Sizes[Size].Size, TextSize);
    for Line in Lines[Size] do
    begin
      if Length(Line) < 2 then
        Continue;
      At := Distances(Line);
      LineLength := At[High(At)];
      Slots := EnsureRange(Round(LineLength / NAME_SPACING), MIN_NAMES, MAX_NAMES);
      Reach := LineLength / Slots / 2;
      // Each size starts a little further on, so the names are in steps
      for Slot := 0 to Slots - 1 do
        AddName(Line, At, LineLength * (Slot + (Size + 0.5) / Length(Lines)) / Slots, Reach, LineLength, NameLength, Size, Side);
    end;
  end;
end;

function KeyEntries(const Key: TStringArray; out Width, Height: double): TKeyEntryArray;
var
  Rows, Index: integer;
  ColumnWidth, RowHeight, Left, Top: double;
  Size: string;
begin
  Result := nil;
  Width := 0;
  Height := 0;
  if Length(Key) = 0 then
    Exit;
  // The heading has the first row
  RowHeight := EnsureRange(KEY_MAX_HEIGHT / (Length(Key) + 1), KEY_MIN_ROW_HEIGHT, KEY_ROW_HEIGHT);
  Rows := Min(Length(Key), Floor(KEY_MAX_HEIGHT / KEY_MIN_ROW_HEIGHT) - 1);
  ColumnWidth := 0;
  for Size in Key do
    ColumnWidth := Max(ColumnWidth, TextWidth(Size, KEY_TEXT_SIZE));
  ColumnWidth := ColumnWidth + KEY_SAMPLE_LENGTH + KEY_SAMPLE_GAP;
  SetLength(Result, Length(Key));
  for Index := 0 to High(Key) do
  begin
    Left := (Index div Rows) * (ColumnWidth + KEY_COLUMN_GAP);
    Top := (Index mod Rows + 1) * RowHeight;
    Result[Index].Sample := Line2(Vec2(Left, Top + RowHeight / 2), Vec2(Left + KEY_SAMPLE_LENGTH, Top + RowHeight / 2));
    Result[Index].NameAt := Vec2(Left + KEY_SAMPLE_LENGTH + KEY_SAMPLE_GAP, Top + KEY_BASELINE * RowHeight);
    Width := Left + ColumnWidth;
  end;
  Height := (Rows + 1) * RowHeight;
end;

function KeyLeft(Layout: TLayout): double;
var
  TitleWidth, TitleHeight: double;
begin
  if Layout.Output.Kind = okTiled then
    Exit(COVER_MARGIN + INCH_TEST_SQUARE_SIDE * Layout.Calibration.X + TITLE_GAP);
  Result := Layout.Output.Tiles.Margin + INCH_TEST_SQUARE_SIDE * Layout.Calibration.X + TITLE_GAP;
  if TitleBlockSize(Layout, Layout.FieldValues('1', '1'), TitleWidth, TitleHeight) then
    Result := Result + TitleWidth + TITLE_GAP;
end;

// Beside the title block, the key would reach past a roll's margin. A
// projector's sheet is made wide enough instead.
function KeyHasOwnRow(Layout: TLayout; out KeyHeight: double): boolean;
var
  KeyWidth, Room: double;
begin
  KeyEntries(NestKey(Layout), KeyWidth, KeyHeight);
  case Layout.Output.Kind of
    okLarge: Room := Layout.Output.RollWidth - Layout.Output.Tiles.Margin;
    okMaterial: Room := Layout.Output.MaterialWidth + Layout.Output.Tiles.Margin;
    else
      Exit(False);
  end;
  Result := (KeyWidth > 0) and (KeyLeft(Layout) + KeyWidth > Room);
end;

// The header without a row for the key
function HeaderAboveKey(Layout: TLayout): double;
var
  TitleWidth, TitleHeight: double;
begin
  Result := LARGE_HEADER_HEIGHT;
  if TitleBlockSize(Layout, Layout.FieldValues('1', '1'), TitleWidth, TitleHeight) then
    Result := Max(Result, CHECK_SQUARE_TOP + TitleHeight + TITLE_GAP);
end;

function SheetHeaderHeight(Layout: TLayout): double;
var
  KeyHeight: double;
begin
  Result := HeaderAboveKey(Layout);
  if KeyHasOwnRow(Layout, KeyHeight) then
    Result := Result + KeyHeight + TITLE_GAP;
end;

function SheetKeySpot(Layout: TLayout): TVec2;
var
  KeyHeight, Margin: double;
begin
  Margin := Layout.Output.Tiles.Margin;
  if KeyHasOwnRow(Layout, KeyHeight) then
    Result := Vec2(Margin, Margin + HeaderAboveKey(Layout))
  else
    Result := Vec2(KeyLeft(Layout), Margin + CHECK_SQUARE_TOP);
end;

function CoverKeySpot(Layout: TLayout; const Key: TStringArray; SquareFoot: double; const Map: TRect2): TVec2;
var
  KeyWidth, KeyHeight, PageWidth, PageHeight: double;
  Title: TRect2;
  HasTitle: boolean;

  function Overlaps(const At: TVec2; const Box: TRect2): boolean;
  begin
    Result := (At.X < Box.MaxX) and (At.X + KeyWidth > Box.MinX) and (At.Y < Box.MaxY) and (At.Y + KeyHeight > Box.MinY);
  end;

  // On the paper, below the reminder across its top, and over nothing else
  function Clear(const At: TVec2): boolean;
  begin
    Result := (At.X + KeyWidth <= PageWidth - COVER_MARGIN) and (At.Y + KeyHeight <= PageHeight - COVER_MARGIN) and
      (At.Y >= COVER_MARGIN + COVER_REMINDER_HEIGHT) and not Overlaps(At, Map) and not (HasTitle and Overlaps(At, Title));
  end;

var
  Spots: array[0..5] of TVec2;
  Spot: TVec2;
  TitleWidth, TitleHeight, Left: double;
begin
  KeyEntries(Key, KeyWidth, KeyHeight);
  PageWidth := Layout.Output.Tiles.PaperWidth;
  PageHeight := Layout.Output.Tiles.PaperHeight;
  Title := Default(TRect2);
  HasTitle := TitleBlockSize(Layout, Layout.FieldValues('1', '1'), TitleWidth, TitleHeight);
  if HasTitle then
  begin
    Spot := TitleCornerSpot(Layout.Title.Corner, PageWidth, PageHeight, COVER_MARGIN, TitleWidth, TitleHeight);
    Title.MinX := Spot.X;
    Title.MinY := Spot.Y;
    Title.MaxX := Spot.X + TitleWidth;
    Title.MaxY := Spot.Y + TitleHeight;
  end;
  Left := KeyLeft(Layout);
  // Down to the test square's foot, level with its top, below the title
  // block, beside the map, below the map, and in the corner opposite
  Spots[0] := Vec2(Left, SquareFoot - KeyHeight);
  Spots[1] := Vec2(Left, COVER_MARGIN + CHECK_SQUARE_TOP);
  Spots[2] := Vec2(Left, Title.MaxY + KEY_CLEARANCE);
  Spots[3] := Vec2(Map.MaxX + KEY_CLEARANCE, Map.MinY);
  Spots[4] := Vec2(COVER_MARGIN, Map.MaxY + KEY_CLEARANCE);
  Spots[5] := Vec2(PageWidth - COVER_MARGIN - KeyWidth, PageHeight - COVER_MARGIN - KeyHeight);
  for Spot in Spots do
    if Clear(Spot) then
      Exit(Spot);
  Result := Spots[0];
end;

end.
