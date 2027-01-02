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

// The Properties panel's edits as the editor makes them: each changes the
// pattern as one undo step, changes nothing when the value is already so, and
// is refused with a reason for an object of the wrong kind, a choice out of
// range or a row the object does not have.
unit Sloper.Tests.PropertyRows;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, StrUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Evaluator, Sloper.Core.Geometry, Sloper.Core.Draft,
  Sloper.Core.Pattern, Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.Note, Sloper.Core.Materials,
  Sloper.Document.PatternDocument, Sloper.Editor.PropertyRows;

type
  TTestPropertyRows = class(TOSTestCase)
  private
    FDocument: TPatternDocument;
    // A 200 mm square named Front with a dart in its top edge, closed by the
    // seam Dart; a repeat of points between RepeatStart and RepeatEnd; a free
    // note
    FPieceKey, FSeamKey, FRepeatKey, FNoteKey, FPointKey: string;
    function Node(const Key: string): TEvalNode;
    function Piece: TPieceObject;
    function Note: TNoteObject;
    // Commits the row, which must be refused for Expected
    procedure AssertRefused(const Expected: string; const Key, RowId: string; Value: integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestGone;
    procedure TestWrongKindRefused;
    procedure TestUnknownRows;
    procedure TestRowsShown;
    procedure TestRepeatEnds;
    procedure TestFlipSeam;
    procedure TestDartCap;
    procedure TestEdgeEnds;
    procedure TestGrainline;
    procedure TestAlignPoint;
    procedure TestPointsOfARepeat;
    procedure TestMaterialAndFill;
    procedure TestNoteLook;
    procedure TestUnchangedMakesNoStep;
  end;

implementation

procedure TTestPropertyRows.SetUp;
var
  Pattern: TPattern;
  Xs, Ys: array of double;
  Keys: array of string;
  Path: TPiecePath;
  Index: integer;
  Front: TPieceObject;
  Side: TSeamSide;
  Other: TSeamSide;
  Seam: TSeamObject;
  Repeated: TRepeatObject;
  Added: TNoteObject;
begin
  FDocument := TPatternDocument.Create;
  Pattern := FDocument.Pattern;
  FDocument.BeginChange('Build');
  Xs := [0, 90, 100, 110, 200, 200, 0];
  Ys := [0, 0, 60, 0, 0, 200, 200];
  Keys := nil;
  SetLength(Keys, Length(Xs));
  for Index := 0 to High(Xs) do
    Keys[Index] := Pattern.AddFreePoint('', FloatToStr(Xs[Index]), FloatToStr(Ys[Index])).Key;
  Path := nil;
  SetLength(Path, Length(Keys));
  for Index := 0 to High(Keys) do
    Path[Index].EdgeKey := Pattern.AddLine(Keys[Index], Keys[(Index + 1) mod Length(Keys)], erOutline).Key;
  Pattern.Evaluate;
  Front := Pattern.AddPiece('Front', Path, '10');
  AssertNotNull(Pattern.LastError, Front);
  FPieceKey := Front.Key;
  Pattern.Evaluate;
  // The legs run from (90, 0) to the apex and from the apex to (110, 0)
  Side := nil;
  SetLength(Side, 1);
  Side[0].PieceKey := FPieceKey;
  Side[0].EdgeKey := Path[1].EdgeKey;
  Other := nil;
  SetLength(Other, 1);
  Other[0].PieceKey := FPieceKey;
  Other[0].EdgeKey := Path[2].EdgeKey;
  Seam := Pattern.AddSeam('Dart', Side, Other);
  AssertNotNull('seam: ' + Pattern.LastError, Seam);
  FSeamKey := Seam.Key;
  FPointKey := Pattern.AddFreePoint('RepeatStart', '300', '0').Key;
  Repeated := Pattern.AddRepeatBetween('', FPointKey, Pattern.AddFreePoint('RepeatEnd', '400', '0').Key, '3', True);
  AssertNotNull('repeat: ' + Pattern.LastError, Repeated);
  FRepeatKey := Repeated.Key;
  Added := Pattern.AddNote('', 'Hello', naFree, '', '', '0', '300');
  AssertNotNull('note: ' + Pattern.LastError, Added);
  FNoteKey := Added.Key;
  Pattern.AddMaterial('Lining', '#AA3333');
  FDocument.Commit(True);
  AssertEquals('built', '', Pattern.LastError);
end;

procedure TTestPropertyRows.TearDown;
begin
  FreeAndNil(FDocument);
end;

function TTestPropertyRows.Node(const Key: string): TEvalNode;
begin
  Result := FDocument.Pattern.FindNode(Key);
  AssertNotNull(Key, Result);
end;

function TTestPropertyRows.Piece: TPieceObject;
begin
  Result := Node(FPieceKey) as TPieceObject;
end;

function TTestPropertyRows.Note: TNoteObject;
begin
  Result := Node(FNoteKey) as TNoteObject;
end;

procedure TTestPropertyRows.AssertRefused(const Expected: string; const Key, RowId: string; Value: integer);
var
  Reason: string;
begin
  AssertFalse(RowId, CommitPropertyRow(FDocument, Node(Key), RowId, Value, Reason));
  AssertEquals(RowId, Expected, Reason);
end;

procedure TTestPropertyRows.TestGone;
var
  Reason: string;
begin
  AssertFalse(CommitPropertyRow(FDocument, nil, PROPERTY_ROW_LOCKED, 1, Reason));
  AssertEquals(rsPropGone, Reason);
  AssertFalse(CommitPropertyNumber(FDocument, nil, PROPERTY_ROW_CUT, 2, Reason));
  AssertEquals(rsPropGone, Reason);
  AssertFalse(CommitPropertyText(FDocument, nil, PROPERTY_ROW_NOTE_TEXT, 'x', Reason));
  AssertEquals(rsPropGone, Reason);
  AssertFalse(CommitGrainPoints(FDocument, nil, 0, 1, Reason));
  AssertEquals(rsPropGone, Reason);
end;

// Each step, given a point, says the point has no such property
procedure TTestPropertyRows.TestWrongKindRefused;
var
  Point: TEvalNode;
  Reason: string;

  procedure Refused(const What: string; Done: boolean);
  begin
    AssertFalse(What, Done);
    AssertEquals(What, rsPropNoSuchRow, Reason);
  end;

begin
  Point := Node(FPointKey);
  Refused('ends', SetRepeatEndsStep(FDocument, Point, False, Reason));
  Refused('flip', FlipSeamStep(FDocument, Point, Reason));
  Refused('cut', SetCutStep(FDocument, Point, 2, False, Reason));
  Refused('fold', SetFoldStep(FDocument, Point, '', Reason));
  Refused('dart cap', SetDartCapStep(FDocument, Point, Default(TPieceDart), dpFirst, Reason));
  Refused('own allowance', SetOwnAllowanceStep(FDocument, Point, 0, True, Reason));
  Refused('allowance end', SetAllowanceEndStep(FDocument, Point, 0, aeMirror, Reason));
  Refused('grain', SetGrainStep(FDocument, Point, gkAngle, '', '', Reason));
  Refused('material', SetPieceMaterialStep(FDocument, Point, 0, Reason));
  Refused('fill', SetPieceFillStep(FDocument, Point, '', pfHatch, Reason));
  Refused('note text', SetNoteTextStep(FDocument, Point, 'x', Reason));
  Refused('note size', SetNoteSizeStep(FDocument, Point, 5, Reason, ''));
  Refused('stamp scale', SetStampScaleStep(FDocument, Point, 2, Reason, ''));
  Refused('note print', SetNotePrintStep(FDocument, Point, False, Reason));
  Refused('note look', SetNoteLookStep(FDocument, Point, nlArrow, taLeft, False, False, False, Reason));
  Refused('note font', SetNoteFontStep(FDocument, Point, 'Serif', Reason));
  Refused('free note', MakeNoteFreeStep(FDocument, Point, Reason));
  Refused('offset base', SetOffsetBaseStep(FDocument, Point, 0, Reason));
  Refused('edge end', SetEdgeEndStep(FDocument, Point, True, 0, Reason));
  Refused('role', SetEdgeRoleStep(FDocument, Point, erOutline, Reason));
  Refused('corner', SetCornerStep(FDocument, Point, 1, True, Reason));
  Refused('type', ConvertEdgeStep(FDocument, Point, 0, Reason));
  AssertEquals('nothing changed', 'Build', FDocument.UndoDescription);
end;

procedure TTestPropertyRows.TestUnknownRows;
var
  Reason: string;
begin
  AssertRefused(rsPropNoSuchRow, FPointKey, 'nonsense', 0);
  AssertRefused(rsPropNoSuchRow, FPieceKey, 'nonsense', 0);
  AssertRefused(rsPropNoSuchRow, FNoteKey, 'nonsense', 0);
  AssertFalse(CommitPropertyNumber(FDocument, Node(FPointKey), PROPERTY_ROW_CUT, 2, Reason));
  AssertEquals('a cut is a piece''s', rsPropNoSuchRow, Reason);
  AssertFalse(CommitPropertyText(FDocument, Node(FPointKey), PROPERTY_ROW_FILL_COLOR, '#FF0000', Reason));
  AssertEquals('a fill is a piece''s', rsPropNoSuchRow, Reason);
  AssertFalse(CommitPropertyText(FDocument, Node(FNoteKey), 'nonsense', 'x', Reason));
  AssertEquals(rsPropNoSuchRow, Reason);
end;

procedure TTestPropertyRows.TestRowsShown;

  function Ids(const Key: string): string;
  var
    Row: TPropertyRow;
  begin
    Result := ' ';
    for Row in PropertyRows(FDocument.Pattern, Node(Key)) do
      Result := Result + Row.Id + ' ';
  end;

begin
  AssertTrue('the repeat''s ends', Pos(' ' + PROPERTY_ROW_ENDS + ' ', Ids(FRepeatKey)) > 0);
  AssertTrue('the seam flips', Pos(' ' + PROPERTY_ROW_FLIP + ' ', Ids(FSeamKey)) > 0);
  AssertTrue('the dart''s cap', Pos(' ' + PROPERTY_ROW_DART + '0 ', Ids(FPieceKey)) > 0);
  AssertEquals('no edge ends until one is mirrored', 0, Pos(' ' + PROPERTY_ROW_EDGE_ENDS, Ids(FPieceKey)));
end;

procedure TTestPropertyRows.TestRepeatEnds;
var
  Reason: string;
begin
  AssertTrue('ends included', TRepeatObject(Node(FRepeatKey)).IncludeEnds);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Node(FRepeatKey), PROPERTY_ROW_ENDS, 1, Reason));
  AssertFalse('left out', TRepeatObject(Node(FRepeatKey)).IncludeEnds);
  AssertRefused(rsPropNoChoice, FRepeatKey, PROPERTY_ROW_ENDS, Length(RepeatEndsChoices));
  AssertRefused(rsPropNoSuchRow, FPointKey, PROPERTY_ROW_ENDS, 0);
  AssertTrue(FDocument.Undo);
  AssertTrue('undone', TRepeatObject(Node(FRepeatKey)).IncludeEnds);
end;

procedure TTestPropertyRows.TestFlipSeam;
var
  Reason: string;
  Reversed: boolean;
begin
  Reversed := TSeamObject(Node(FSeamKey)).Reversed;
  AssertTrue(Reason, CommitPropertyRow(FDocument, Node(FSeamKey), PROPERTY_ROW_FLIP, 0, Reason));
  AssertTrue('flipped', TSeamObject(Node(FSeamKey)).Reversed <> Reversed);
  AssertEquals(rsPropFlipSeam, FDocument.UndoDescription);
  AssertTrue(FDocument.Undo);
  AssertTrue('undone', TSeamObject(Node(FSeamKey)).Reversed = Reversed);
end;

procedure TTestPropertyRows.TestDartCap;
var
  Darts: TDartRowArray;
  Reason: string;
begin
  Darts := PieceDarts(FDocument.Pattern, Piece);
  AssertEquals('the dart seam', 1, Length(Darts));
  AssertEquals('named by its seam', 'Dart', Darts[0].Caption);
  AssertEquals('no cap, and towards each leg', 3, Length(DartCapChoices(FDocument.Pattern, Darts[0].Legs)));
  AssertEquals(Ord(dpNone), Ord(DartPress(Piece, Darts[0].Legs)));
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_DART + '0', Ord(dpFirst), Reason));
  AssertEquals('capped', Ord(dpFirst), Ord(DartPress(Piece, Darts[0].Legs)));
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_DART + '0', Ord(dpSecond), Reason));
  AssertEquals('the other way', Ord(dpSecond), Ord(DartPress(Piece, Darts[0].Legs)));
  AssertRefused(rsPropNoDart, FPieceKey, PROPERTY_ROW_DART + '5', 0);
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_DART + '0', Ord(High(TDartPress)) + 1);
  AssertTrue(FDocument.Undo);
  AssertTrue(FDocument.Undo);
  AssertEquals('undone', Ord(dpNone), Ord(DartPress(Piece, Darts[0].Legs)));
end;

procedure TTestPropertyRows.TestEdgeEnds;
var
  Reason: string;
  Row: TPropertyRow;
  Shown: boolean;
begin
  // Choosing the prompt does nothing
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_MIRROR_ENDS, 0, Reason));
  AssertEquals('Build', FDocument.UndoDescription);
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_MIRROR_ENDS, Length(Piece.Path) + 1);
  // The first edge with plain ends, the first choice after the prompt
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_MIRROR_ENDS, 1, Reason));
  AssertEquals('mirrored', Ord(aeMirror), Ord(Piece.Path[0].AllowanceEnd));
  Shown := False;
  for Row in PropertyRows(FDocument.Pattern, Piece) do
    Shown := Shown or (Row.Id = PROPERTY_ROW_EDGE_ENDS + '0');
  AssertTrue('its own row', Shown);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_EDGE_ENDS + '0', Ord(aePlain), Reason));
  AssertEquals('plain again', Ord(aePlain), Ord(Piece.Path[0].AllowanceEnd));
  AssertRefused(rsPropNoEdge, FPieceKey, PROPERTY_ROW_EDGE_ENDS + '99', Ord(aeMirror));
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_EDGE_ENDS + '0', Ord(High(TAllowanceEnd)) + 1);
  AssertTrue(FDocument.Undo);
  AssertEquals('undone', Ord(aeMirror), Ord(Piece.Path[0].AllowanceEnd));
end;

procedure TTestPropertyRows.TestGrainline;
var
  Keys: TStringArray;
  Reason: string;
begin
  // The prompt, then the points
  Keys := GrainPointKeys(FDocument.Pattern);
  AssertTrue('points to choose', Length(Keys) >= 4);
  AssertEquals('the prompt', '', Keys[0]);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_GRAIN, Ord(gkAngle), Reason));
  AssertEquals('an angle', Ord(gkAngle), Ord(Piece.GrainKind));
  AssertFalse('needs both points', SetGrainStep(FDocument, Piece, gkPoints, Keys[1], '', Reason));
  AssertEquals(rsPropGrainBothPoints, Reason);
  AssertFalse('the prompt is no point', CommitGrainPoints(FDocument, Piece, 0, 1, Reason));
  AssertEquals(rsPropGrainBothPoints, Reason);
  AssertTrue(Reason, CommitGrainPoints(FDocument, Piece, 1, 2, Reason));
  AssertEquals('between points', Ord(gkPoints), Ord(Piece.GrainKind));
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_GRAIN_TO, 4, Reason));
  AssertEquals('to another', Keys[4], Piece.GrainEndKey);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_GRAIN_FROM, 3, Reason));
  AssertEquals('from another', Keys[3], Piece.GrainStartKey);
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_GRAIN_FROM, Length(Keys));
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_GRAIN, Ord(High(TGrainKind)) + 1);
  AssertFalse(CommitGrainPoints(FDocument, Piece, 0, Length(Keys), Reason));
  AssertEquals(rsPropNoChoice, Reason);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_GRAIN, Ord(gkNone), Reason));
  AssertEquals('none', Ord(gkNone), Ord(Piece.GrainKind));
end;

procedure TTestPropertyRows.TestAlignPoint;
var
  Keys: TStringArray;
  Reason: string;
begin
  Keys := AlignPointKeys(FDocument.Pattern);
  AssertEquals('as drafted first', '', Keys[0]);
  AssertEquals('a name for each', Length(Keys), Length(AlignPointChoices(FDocument.Pattern)));
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_ALIGN, 2, Reason));
  AssertEquals('at the point', Keys[2], Piece.AlignPointKey);
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_ALIGN, Length(Keys));
  AssertTrue(FDocument.Undo);
  AssertEquals('undone', '', Piece.AlignPointKey);
  AssertTrue(FDocument.Redo);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_ALIGN, 0, Reason));
  AssertEquals('as drafted again', '', Piece.AlignPointKey);
end;

// A point of a repeat that nothing uses yet is made when it is chosen
procedure TTestPropertyRows.TestPointsOfARepeat;
var
  Keys: TStringArray;
  Reason, FirstKey, Made: string;
  Index: integer;
begin
  Keys := AlignPointKeys(FDocument.Pattern);
  Index := IndexStr(TRepeatObject(Node(FRepeatKey)).Item(2).Key, Keys);
  AssertTrue('offered', Index > 0);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_ALIGN, Index, Reason));
  Made := Piece.AlignPointKey;
  AssertTrue('a point of the repeat', Node(Made) is TRepeatPoint);
  AssertFalse('made', TRepeatPoint(Node(Made)).IsVirtual);
  AssertTrue(FDocument.Undo);
  AssertEquals('undone', '', Piece.AlignPointKey);
  FirstKey := TRepeatObject(Node(FRepeatKey)).Item(1).Key;
  AssertTrue(Reason, SetGrainStep(FDocument, Piece, gkPoints, FirstKey, TRepeatObject(Node(FRepeatKey)).Item(3).Key, Reason));
  AssertTrue('the grainline''s start', Node(Piece.GrainStartKey) is TRepeatPoint);
  AssertTrue('and its end', Node(Piece.GrainEndKey) is TRepeatPoint);
end;

procedure TTestPropertyRows.TestMaterialAndFill;
var
  Reason: string;
begin
  // After the pattern's own Main
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_MATERIAL, FDocument.Pattern.MaterialCount - 1, Reason));
  AssertEquals('Lining', FDocument.Pattern.MaterialOf(Piece).Name);
  // After the materials, none
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_MATERIAL, FDocument.Pattern.MaterialCount, Reason));
  AssertNull('none', FDocument.Pattern.MaterialOf(Piece));
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_MATERIAL, FDocument.Pattern.MaterialCount + 1);
  AssertFalse(SetPieceMaterialStep(FDocument, Piece, FDocument.Pattern.MaterialCount, Reason));
  AssertEquals(rsPropNoChoice, Reason);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_FILL, Ord(pfHatch), Reason));
  AssertEquals('hatched', Ord(pfHatch), Ord(Piece.FillStyle));
  AssertRefused(rsPropNoChoice, FPieceKey, PROPERTY_ROW_FILL, Ord(High(TPieceFillStyle)) + 1);
  AssertTrue(Reason, CommitPropertyText(FDocument, Piece, PROPERTY_ROW_FILL_COLOR, ' #00AA00 ', Reason));
  AssertTrue('its own colour', SameText('#00AA00', Piece.FillColor));
  AssertEquals('drawn in it', '#00AA00', UpperCase(PieceDrawnColor(FDocument.Pattern, Piece)));
end;

procedure TTestPropertyRows.TestNoteLook;
var
  Reason: string;
begin
  AssertTrue(Reason, CommitPropertyRow(FDocument, Note, PROPERTY_ROW_NOTE_ITALIC, 1, Reason));
  AssertTrue('italic', Note.Style.Italic);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Note, PROPERTY_ROW_NOTE_BOLD, 1, Reason));
  AssertTrue('bold', Note.Style.Bold);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Note, PROPERTY_ROW_NOTE_BOX, 1, Reason));
  AssertTrue('boxed', Note.Boxed);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Note, PROPERTY_ROW_NOTE_ALIGN, Ord(taRight), Reason));
  AssertEquals('right', Ord(taRight), Ord(Note.Align));
  AssertRefused(rsPropNoChoice, FNoteKey, PROPERTY_ROW_NOTE_ALIGN, Ord(High(TTextAlign)) + 1);
  AssertRefused(rsPropNoChoice, FNoteKey, PROPERTY_ROW_NOTE_LEADER, Ord(High(TNoteLeader)) + 1);
  AssertTrue(Reason, CommitPropertyRow(FDocument, Note, PROPERTY_ROW_NOTE_PRINT, 0, Reason));
  AssertFalse('not printed', Note.Print);
  AssertTrue(Reason, CommitPropertyText(FDocument, Note, PROPERTY_ROW_NOTE_FONT, 'DejaVu Sans', Reason));
  AssertEquals('DejaVu Sans', Note.Style.Font);
  AssertTrue(Reason, CommitPropertyText(FDocument, Note, PROPERTY_ROW_NOTE_FONT, rsPropFontDefault, Reason));
  AssertEquals('the default', '', Note.Style.Font);
  AssertTrue(Reason, CommitPropertyNumber(FDocument, Note, PROPERTY_ROW_NOTE_SIZE, 8, Reason));
  AssertNear('size', 8, Note.Size);
  // Already free
  AssertTrue(Reason, CommitPropertyRow(FDocument, Note, PROPERTY_ROW_NOTE_FREE, 0, Reason));
  AssertTrue(FDocument.Undo);
  AssertTrue(FDocument.Undo);
  AssertEquals('DejaVu Sans', Note.Style.Font);
end;

// Each edit to the value already set says it is done and makes no undo step
procedure TTestPropertyRows.TestUnchangedMakesNoStep;
var
  Reason: string;

  procedure Kept(const What: string; Done: boolean);
  begin
    AssertTrue(What + ': ' + Reason, Done);
    AssertEquals(What, 'Build', FDocument.UndoDescription);
  end;

begin
  Kept('ends', CommitPropertyRow(FDocument, Node(FRepeatKey), PROPERTY_ROW_ENDS, 0, Reason));
  Kept('dart cap', CommitPropertyRow(FDocument, Piece, PROPERTY_ROW_DART + '0', Ord(dpNone), Reason));
  Kept('edge end', SetAllowanceEndStep(FDocument, Piece, 0, aePlain, Reason));
  Kept('cut', SetCutStep(FDocument, Piece, Piece.CutCount, Piece.Mirrored, Reason));
  Kept('fold', SetFoldStep(FDocument, Piece, Piece.FoldEdgeKey, Reason));
  Kept('own allowance', SetOwnAllowanceStep(FDocument, Piece, 0, False, Reason));
  Kept('grain', SetGrainStep(FDocument, Piece, Piece.GrainKind, Piece.GrainStartKey, Piece.GrainEndKey, Reason));
  Kept('align point', SetAlignPointStep(FDocument, Piece, Piece.AlignPointKey, Reason));
  Kept('material', SetPieceMaterialStep(FDocument, Piece, 0, Reason));
  Kept('fill', SetPieceFillStep(FDocument, Piece, Piece.FillColor, Piece.FillStyle, Reason));
  Kept('note text', SetNoteTextStep(FDocument, Note, 'Hello', Reason));
  Kept('note size', SetNoteSizeStep(FDocument, Note, Note.Size, Reason, ''));
  Kept('stamp scale', SetStampScaleStep(FDocument, Note, Note.Scale, Reason, ''));
  Kept('note print', SetNotePrintStep(FDocument, Note, Note.Print, Reason));
  Kept('note look', SetNoteLookStep(FDocument, Note, Note.Leader, Note.Align, Note.Boxed, Note.Style.Bold, Note.Style.Italic,
    Reason));
  Kept('note font', SetNoteFontStep(FDocument, Note, Note.Style.Font, Reason));
  Kept('free note', MakeNoteFreeStep(FDocument, Note, Reason));
  Kept('locked', SetLockedStep(FDocument, Piece, False, Reason));
  AssertFalse(SetAllowanceEndStep(FDocument, Piece, 99, aeMirror, Reason));
  AssertEquals(rsPropNoEdge, Reason);
  AssertFalse(SetOwnAllowanceStep(FDocument, Piece, -1, True, Reason));
  AssertEquals(rsPropNoEdge, Reason);
end;

initialization
  RegisterTest(TTestPropertyRows);
end.
