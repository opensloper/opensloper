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

// A layout as one true-scale SVG, in millimetres from its top left, with each
// piece copy where it was placed: for plotters, laser cutters and Inkscape.
// Paper things (pages, marks, calibration, title block, sheet notes) stay out.
unit Sloper.Output.LayoutSVG;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Output.Layout;

// The SVG, whatever problems the layout has; callers check first
function LayoutToSVG(Layout: TLayout): string;

implementation

uses
  SysUtils, Math, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.MachineProfiles, Sloper.Core.TextFields, Sloper.Core.Note,
  Sloper.Core.Stamp, Sloper.Core.SizeStyles, Sloper.Output.DraftSVG, Sloper.Output.NestStyle;

const
  // Around the pieces, so that a line on the edge is drawn whole
  SHEET_MARGIN = 5;
  // Between the pieces and the key of a nest
  KEY_GAP = 10;
  LABEL_SIZE = 4;
  CUT_WIDTH = 0.35;
  SEAM_WIDTH = 0.18;
  MARK_WIDTH = 0.25;
  SEAM_DASH = 2;
  INK_COLOR = '#000000';

function PointText(const Point: TVec2): string;
begin
  Result := SVGNumber(Point.X) + ' ' + SVGNumber(Point.Y);
end;

function ClosedPath(const Points: TVec2Array): string;
var
  Index: integer;
begin
  Result := '';
  for Index := 0 to High(Points) do
    if Index = 0 then
      Result := 'M ' + PointText(Points[Index])
    else
      Result := Result + ' L ' + PointText(Points[Index]);
  Result := Result + ' Z';
end;

function StrokesPath(const Strokes: TLine2Array): string;
var
  Stroke: TLine2;
begin
  Result := '';
  for Stroke in Strokes do
    Result := Result + 'M ' + PointText(Stroke.P1) + ' L ' + PointText(Stroke.P2) + ' ';
  Result := Trim(Result);
end;

function OpenPath(const Points: TVec2Array): string;
var
  Index: integer;
begin
  Result := '';
  for Index := 0 to High(Points) do
    if Index = 0 then
      Result := 'M ' + PointText(Points[Index])
    else
      Result := Result + ' L ' + PointText(Points[Index]);
end;

function DashText(const Dashes: array of double): string;
var
  Length: double;
begin
  Result := '';
  for Length in Dashes do
    if Length > 0 then
      Result := Result + ' ' + SVGNumber(Length);
  if Result <> '' then
    Result := Format(' stroke-dasharray="%s"', [Trim(Result)]);
end;

function DashArray(Role: TEdgeRole): string;
begin
  Result := DashText(ROLE_DASHES[Role]);
end;

// One group per role, as the roles print differently
function LinesGroup(const Shape: TPlacedPiece): string;
var
  Line: TPlacedLine;
  Width: double;
begin
  Result := '';
  for Line in Shape.Lines do
  begin
    Width := MARK_WIDTH;
    if Line.Role = erCut then
      Width := CUT_WIDTH;
    // An output profile's own look, or the built-in one
    if Line.Style.Custom then
      Result := Result + Format('<g class="line-%s"><path d="%s" stroke="%s" stroke-width="%s"%s/></g>',
        [ROLE_CLASS_NAMES[Line.Role], OpenPath(Line.Points), LowerCase(Line.Style.Color), SVGNumber(Line.Style.Width),
        DashText(Line.Style.Dashes)]) + #10
    else
      Result := Result + Format('<g class="line-%s"><path d="%s" stroke-width="%s"%s/></g>',
        [ROLE_CLASS_NAMES[Line.Role], OpenPath(Line.Points), SVGNumber(Width), DashArray(Line.Role)]) + #10;
  end;
end;

// The pattern's notes printed with the piece: a callout's leader, a white box
// when it has one, and a text element per line or a stamp's drawing
function NotesGroup(const Shape: TPlacedPiece; const Values: TFieldValues): string;
var
  Note: TSheetNote;
  Lines: TStringArray;
  Index: integer;
  Frame: TRect2;
  Start: TVec2;
begin
  Result := '';
  for Note in Shape.Notes do
  begin
    Frame := NoteFrameBounds(Note, Values);
    if (Note.Leader <> nlNone) and LeaderStart(Frame, Note.Tip, Start) then
    begin
      Result := Result + Format('<path d="%s" fill="none" stroke="%s" stroke-width="%s"/>',
        [StrokesPath(LeaderStrokes(Start, Note.Tip, Note.Leader)), INK_COLOR, SVGNumber(MARK_WIDTH)]);
      if Note.Leader = nlDot then
        Result := Result + Format('<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="none"/>',
          [SVGNumber(Note.Tip.X), SVGNumber(Note.Tip.Y), SVGNumber(LEADER_DOT_RADIUS), INK_COLOR]);
    end;
    if Note.Boxed then
      Result := Result + Format('<rect x="%s" y="%s" width="%s" height="%s" fill="#ffffff" stroke="none"/>',
        [SVGNumber(Frame.MinX), SVGNumber(Frame.MinY), SVGNumber(Frame.MaxX - Frame.MinX), SVGNumber(Frame.MaxY - Frame.MinY)]);
    if HasDrawing(Note.Drawing) then
    begin
      Result := Result + StampElements(Note.Drawing, Vec2(Note.X, Note.Y), Note.Scale, 'class="stamp"');
      Continue;
    end;
    Lines := TextLines(ExpandFields(Note.Text, Values));
    for Index := 0 to High(Lines) do
      Result := Result + Format('<text x="%s" y="%s" %s font-size="%s" fill="%s" stroke="none">%s</text>',
        [SVGNumber(NoteLineLeft(Note, Values, Lines[Index])), SVGNumber(Note.Y + (Index + 1) * LineHeight(Note.Size)),
        NoteFontAttributes(Note.Style), SVGNumber(Note.Size * POINTS_TO_MM), INK_COLOR, EscapeXML(Lines[Index])]);
  end;
  if Result <> '' then
    Result := '<g class="notes">' + Result + '</g>' + #10;
end;

// A nest's lines at each size, in a group of its own with the size's name,
// then what belongs to none. A marking line keeps its role's colour and width.
function NestGroups(const Shape: TPlacedPiece; const Key: TStringArray; SeamLines: boolean): string;
var
  Names: TSizeNameArray;
  Name: TSizeName;
  Sized: TPlacedSize;
  Line: TPlacedLine;
  Run: TVec2Array;
  Index, Place: integer;
  Colour, Dashes, Path, LineColour: string;
  Width: double;
begin
  Result := '';
  Names := SizeNames(Shape, SIZE_NAME_TEXT_SIZE);
  for Index := 0 to High(Shape.Sizes) do
  begin
    Sized := Shape.Sizes[Index];
    Place := KeyPlace(Key, Sized.Size);
    Colour := LowerCase(SizeColourText(SizeColour(Place, Length(Key))));
    Dashes := DashText(SizeDashes(Place));
    Result := Result + Format('<g class="size" data-size="%s" stroke="%s">', [EscapeXML(Sized.Size), Colour]) + #10;
    for Line in Sized.Lines do
    begin
      LineColour := INK_COLOR;
      Width := MARK_WIDTH;
      if Line.Style.Custom then
      begin
        LineColour := LowerCase(Line.Style.Color);
        Width := Line.Style.Width;
      end
      else if Line.Role = erCut then
        Width := CUT_WIDTH;
      Result := Result + Format('<g class="line-%s"><path d="%s" stroke="%s" stroke-width="%s"%s/></g>',
        [ROLE_CLASS_NAMES[Line.Role], OpenPath(Line.Points), LineColour, SVGNumber(Width), Dashes]) + #10;
    end;
    Path := '';
    if Length(Sized.CutRuns) = 0 then
      Path := ClosedPath(Sized.CutLine);
    for Run in Sized.CutRuns do
      Path := Trim(Path + ' ' + OpenPath(Run));
    Result := Result + Format('<g class="cut"><path d="%s" stroke-width="%s"%s/></g>', [Path, SVGNumber(CUT_WIDTH), Dashes]) + #10;
    if SeamLines and (Length(Sized.SeamLine) > 0) then
      Result := Result + Format('<g class="seam"><path d="%s" stroke-width="%s"%s/></g>',
        [ClosedPath(Sized.SeamLine), SVGNumber(SEAM_WIDTH), Dashes]) + #10;
    if Length(Sized.Marks) > 0 then
      Result := Result + Format('<g class="marks"><path d="%s" stroke-width="%s"/></g>', [StrokesPath(Sized.Marks), SVGNumber(MARK_WIDTH)]) + #10;
    for Name in Names do
      if Name.Size = Index then
        Result := Result + Format('<text x="%s" y="%s" transform="rotate(%s %s %s)" font-family="sans-serif" font-size="%s" fill="%s" stroke="none">%s</text>',
          [SVGNumber(Name.At.X), SVGNumber(Name.At.Y), SVGNumber(-Name.Angle), SVGNumber(Name.At.X), SVGNumber(Name.At.Y),
          SVGNumber(SIZE_NAME_TEXT_SIZE * POINTS_TO_MM), Colour, EscapeXML(Sized.Size)]) + #10;
    Result := Result + '</g>' + #10;
  end;
  if Length(Shape.FoldEdge) > 0 then
    Result := Result + Format('<g class="fold-edge"><path d="%s" stroke-width="%s"/></g>', [OpenPath(Shape.FoldEdge), SVGNumber(CUT_WIDTH)]) + #10;
  if Length(Shape.CommonMarks) > 0 then
    Result := Result + Format('<g class="marks"><path d="%s" stroke-width="%s"/></g>', [StrokesPath(Shape.CommonMarks), SVGNumber(MARK_WIDTH)]) + #10;
end;

// Each size's line and name under a heading, from Top down; '' without a nest
function KeyGroup(const Key: TStringArray; Top: double): string;
var
  Entries: TKeyEntryArray;
  Width, Height: double;
  Index: integer;
begin
  Entries := KeyEntries(Key, Width, Height);
  if Length(Entries) = 0 then
    Exit('');
  Result := Format('<g id="key" transform="translate(0 %s)" font-family="sans-serif" font-size="%s" fill="%s">',
    [SVGNumber(Top), SVGNumber(KEY_TEXT_SIZE * POINTS_TO_MM), INK_COLOR]) + #10 +
    Format('<text x="0" y="%s">%s</text>', [SVGNumber(LineHeight(KEY_TEXT_SIZE) / 2), EscapeXML(rsKeyHeading)]) + #10;
  for Index := 0 to High(Entries) do
    Result := Result + Format('<path d="%s" fill="none" stroke="%s" stroke-width="%s"%s/>',
      [OpenPath([Entries[Index].Sample.P1, Entries[Index].Sample.P2]), LowerCase(SizeColourText(SizeColour(Index, Length(Key)))),
      SVGNumber(CUT_WIDTH), DashText(SizeDashes(Index))]) + #10 +
      Format('<text x="%s" y="%s">%s</text>', [SVGNumber(Entries[Index].NameAt.X), SVGNumber(Entries[Index].NameAt.Y), EscapeXML(Key[Index])]) + #10;
  Result := Result + '</g>' + #10;
end;

// A piece's lines at its one size
function OneSizeGroups(const Shape: TPlacedPiece): string;
var
  Marks: string;
begin
  Marks := StrokesPath(Shape.Marks);
  Result := Format('<g class="cut"><path d="%s" stroke-width="%s"/></g>', [ClosedPath(Shape.CutLine), SVGNumber(CUT_WIDTH)]) + #10;
  if Length(Shape.SeamLine) > 0 then
    Result := Result + Format('<g class="seam"><path d="%s" stroke-width="%s" stroke-dasharray="%s %s"/></g>',
      [ClosedPath(Shape.SeamLine), SVGNumber(SEAM_WIDTH), SVGNumber(SEAM_DASH), SVGNumber(SEAM_DASH)]) + #10;
  if Marks <> '' then
    Result := Result + Format('<g class="marks"><path d="%s" stroke-width="%s"/></g>', [Marks, SVGNumber(MARK_WIDTH)]) + #10;
  Result := Result + LinesGroup(Shape);
end;

function PieceGroup(const Shape: TPlacedPiece; Number: integer; const Values: TFieldValues; const Key: TStringArray; NestSeamLines: boolean): string;
begin
  Result := Format('<g id="piece%d" data-name="%s" fill="none" stroke="%s">', [Number, EscapeXML(Shape.Caption), INK_COLOR]) + #10;
  if Length(Shape.Sizes) > 0 then
    Result := Result + NestGroups(Shape, Key, NestSeamLines)
  else
    Result := Result + OneSizeGroups(Shape);
  if Shape.ShowLabel then
    Result := Result + Format('<g class="label"><text x="%s" y="%s" font-family="sans-serif" font-size="%s" fill="%s" stroke="none">%s</text></g>',
      [SVGNumber(Shape.LabelAt.X), SVGNumber(Shape.LabelAt.Y), SVGNumber(LABEL_SIZE), INK_COLOR, EscapeXML(Shape.Caption)]) + #10;
  Result := Result + NotesGroup(Shape, Values);
  Result := Result + '</g>' + #10;
end;

// What one line type draws of a piece, without its style
function LineBody(const Shape: TPlacedPiece; Kind: TLineType; const Style: TLineStyle): string;
var
  Hole: TPlacedHole;
begin
  Result := '';
  case Kind of
    ltCut:
    begin
      Result := Format('<path d="%s"/>', [ClosedPath(Shape.CutLine)]);
      if Length(Shape.SlitLines) > 0 then
        Result := Result + Format('<path d="%s"/>', [StrokesPath(Shape.SlitLines)]);
    end;
    ltScore:
      if Length(Shape.ScoreLines) > 0 then
        Result := Format('<path d="%s"/>', [StrokesPath(Shape.ScoreLines)]);
    ltMark:
    begin
      if Length(Shape.SeamLine) > 0 then
        Result := Format('<path d="%s"/>', [ClosedPath(Shape.SeamLine)]);
      if Length(Shape.MarkLines) > 0 then
        Result := Result + Format('<path d="%s"/>', [StrokesPath(Shape.MarkLines)]);
    end;
    ltEngrave:
      if Shape.ShowLabel then
        Result := Format('<text x="%s" y="%s" font-family="sans-serif" font-size="%s" fill="%s" stroke="none">%s</text>',
          [SVGNumber(Shape.LabelAt.X), SVGNumber(Shape.LabelAt.Y), SVGNumber(LABEL_SIZE), Style.Color, EscapeXML(Shape.Caption)]);
    ltHole:
      for Hole in Shape.Holes do
        Result := Result + Format('<circle cx="%s" cy="%s" r="%s"/>', [SVGNumber(Hole.Centre.X), SVGNumber(Hole.Centre.Y), SVGNumber(Hole.Diameter / 2)]);
  end;
end;

function MachinePieceGroup(const Shape: TPlacedPiece; Number: integer; const Profile: TMachineProfile): string;
var
  Kind: TLineType;
  Style: TLineStyle;
  Body: string;
begin
  Result := Format('<g id="piece%d" data-name="%s" fill="none">', [Number, EscapeXML(Shape.Caption)]) + #10;
  for Kind in MACHINE_ORDER do
  begin
    Style := Profile.Lines[Kind];
    Body := LineBody(Shape, Kind, Style);
    if Style.Enabled and (Body <> '') then
      Result := Result + Format('<g class="%s" data-layer="%s" stroke="%s" stroke-width="%s">%s</g>',
        [LINE_TYPE_NAMES[Kind], EscapeXML(Style.Layer), Style.Color, SVGNumber(Style.Width), Body]) + #10;
  end;
  Result := Result + '</g>' + #10;
end;

function LayoutToSVG(Layout: TLayout): string;
var
  Shapes: TPlacedPieceArray;
  Profile: TMachineProfile;
  ForMachine: boolean;
  Index: integer;
  Width, Height, KeyTop, KeyWidth, KeyHeight: double;
  Values: TFieldValues;
  Note: TSheetNote;
  Spread: TRect2;
  Key: TStringArray;
begin
  Shapes := Layout.PlacedPieces;
  ForMachine := (Layout.Output.Profile <> '') and Layout.ChosenProfile(Profile);
  Width := 0;
  Height := 0;
  Values := Layout.FieldValues('', '');
  for Index := 0 to High(Shapes) do
  begin
    Width := Max(Width, Shapes[Index].Bounds.MaxX);
    Height := Max(Height, Shapes[Index].Bounds.MaxY);
    // A piece's notes print with it, wherever they reach
    for Note in Shapes[Index].Notes do
    begin
      Spread := NoteSpread(Note, Values);
      Width := Max(Width, Spread.MaxX);
      Height := Max(Height, Spread.MaxY);
    end;
  end;
  // The key goes below the pieces, so that it moves none of them
  Key := NestKey(Layout);
  KeyEntries(Key, KeyWidth, KeyHeight);
  KeyTop := Height + KEY_GAP;
  if Length(Key) > 0 then
  begin
    Width := Max(Width, KeyWidth);
    Height := KeyTop + KeyHeight;
  end;
  Width := Width + 2 * SHEET_MARGIN;
  Height := Height + 2 * SHEET_MARGIN;
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + #10 +
    Format('<svg xmlns="http://www.w3.org/2000/svg" width="%smm" height="%smm" viewBox="%s %s %s %s">',
    [SVGNumber(Width), SVGNumber(Height), SVGNumber(-SHEET_MARGIN), SVGNumber(-SHEET_MARGIN), SVGNumber(Width), SVGNumber(Height)]) + #10;
  for Index := 0 to High(Shapes) do
    if ForMachine then
      Result := Result + MachinePieceGroup(Shapes[Index], Index + 1, Profile)
    else
      Result := Result + PieceGroup(Shapes[Index], Index + 1, Values, Key, Layout.Output.NestSeamLines);
  Result := Result + KeyGroup(Key, KeyTop) + '</svg>' + #10;
end;

end.
