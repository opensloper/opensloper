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


// The pattern's outlines at every size, and the pieces that fail at another
unit Sloper.Tests.AllSizes;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.SizedPatterns, Sloper.Core.Geometry, Sloper.Core.Measurements, Sloper.Core.Pattern,
  Sloper.Core.SizeStyles, Sloper.Editor.AllSizes;

type
  // On the piece of TSizedPatternTestCase
  TTestAllSizes = class(TSizedPatternTestCase)
  private
    FAllSizes: TAllSizes;
    // FAllSizes, as the pattern is now
    procedure MakeAllSizes;
    procedure DraftFront;
    // The extent of a line, across
    procedure AssertAcross(const Msg: string; const Line: TSizeLine; FromX, ToX: double);
  protected
    procedure TearDown; override;
  published
    procedure TestPieceLines;
    procedure TestShownSizeHasNoLines;
    procedure TestLinesAligned;
    procedure TestLooseOutlineEdge;
    procedure TestLooseEdgeWithoutPieces;
    procedure TestPieceFails;
    procedure TestBlockedPieceNamesCause;
    procedure TestPieceFailsAtShownSize;
    procedure TestFoldTurned;
    procedure TestBounds;
    procedure TestOneSize;
    procedure TestNoMeasurements;
    procedure TestColours;
    procedure TestSettingsKeepToggle;
  end;

implementation

uses
  Math, Sloper.Core.Draft, Sloper.Core.EvalTypes, Sloper.Core.Settings;

const
  SMALL = 0;
  MEDIUM = 1;
  LARGE = 2;
  // The seam line, then the cutting line
  LINES_PER_PIECE = 2;
  ALLOWANCE = 10;

procedure TTestAllSizes.TearDown;
begin
  FreeAndNil(FAllSizes);
  inherited TearDown;
end;

procedure TTestAllSizes.MakeAllSizes;
begin
  FreeAndNil(FAllSizes);
  FPattern.Evaluate;
  FAllSizes := TAllSizes.Create(FPattern);
end;

procedure TTestAllSizes.DraftFront;
begin
  DraftPiece(['@left', '@left + @wide', '@left + @wide', '@left'], ['0', '0', '200', '200']);
end;

procedure TTestAllSizes.AssertAcross(const Msg: string; const Line: TSizeLine; FromX, ToX: double);
var
  Point: TVec2;
  Least, Most: double;
begin
  Least := Infinity;
  Most := -Infinity;
  for Point in Line.Points do
  begin
    Least := Min(Least, Point.X);
    Most := Max(Most, Point.X);
  end;
  AssertPointsNear(Msg, Vec2(FromX, ToX), Vec2(Least, Most));
end;

procedure TTestAllSizes.TestPieceLines;
begin
  DraftFront;
  MakeAllSizes;
  AssertEquals('sizes', 3, Length(FAllSizes.Sizes));
  AssertEquals('S', FAllSizes.Sizes[SMALL].Size);
  AssertEquals('L', FAllSizes.Sizes[LARGE].Size);
  AssertEquals('seam and cutting line', LINES_PER_PIECE, Length(FAllSizes.Sizes[LARGE].Lines));
  AssertEquals('of the piece', FPiece.Key, FAllSizes.Sizes[LARGE].Lines[0].Key);
  AssertTrue('closed', FAllSizes.Sizes[LARGE].Lines[0].Closed);
  AssertAcross('small seam line', FAllSizes.Sizes[SMALL].Lines[0], 0, 80);
  AssertAcross('small cutting line', FAllSizes.Sizes[SMALL].Lines[1], -ALLOWANCE, 80 + ALLOWANCE);
  AssertAcross('large seam line', FAllSizes.Sizes[LARGE].Lines[0], 20, 140);
  AssertEquals('no problems', 0, Length(FAllSizes.Problems));
end;

procedure TTestAllSizes.TestShownSizeHasNoLines;
begin
  DraftFront;
  MakeAllSizes;
  AssertTrue('medium is shown', FAllSizes.Sizes[MEDIUM].Shown);
  AssertEquals(0, Length(FAllSizes.Sizes[MEDIUM].Lines));
  AssertFalse('small is not', FAllSizes.Sizes[SMALL].Shown);
end;

procedure TTestAllSizes.TestLinesAligned;
begin
  DraftFront;
  AssertTrue(FPattern.SetAlignPoint(FPiece, FPattern.FindObject('P0').Key));
  MakeAllSizes;
  AssertAcross('small, moved 10 right', FAllSizes.Sizes[SMALL].Lines[0], 10, 90);
  AssertAcross('large, moved 10 left', FAllSizes.Sizes[LARGE].Lines[0], 10, 130);
end;

procedure TTestAllSizes.TestLooseOutlineEdge;
var
  Loose: TEdgeObject;
  Line: TSizeLine;
begin
  DraftFront;
  Loose := FPattern.AddLine(AddPoint('A', '300', '0').Key, AddPoint('B', '300 + @wide', '0').Key, erOutline);
  FPattern.AddLine(AddPoint('C', '300', '50').Key, AddPoint('D', '300 + @wide', '50').Key, erConstruction);
  MakeAllSizes;
  AssertEquals('the piece and the loose outline edge only', LINES_PER_PIECE + 1, Length(FAllSizes.Sizes[LARGE].Lines));
  Line := FAllSizes.Sizes[LARGE].Lines[LINES_PER_PIECE];
  AssertEquals(Loose.Key, Line.Key);
  AssertFalse('open', Line.Closed);
  AssertAcross('at its size', Line, 300, 420);
end;

procedure TTestAllSizes.TestLooseEdgeWithoutPieces;
begin
  FPattern.AddLine(AddPoint('A', '0', '0').Key, AddPoint('B', '@wide', '0').Key, erOutline);
  MakeAllSizes;
  AssertEquals(1, Length(FAllSizes.Sizes[SMALL].Lines));
  AssertAcross('small', FAllSizes.Sizes[SMALL].Lines[0], 0, 80);
end;

// No room for the seam allowance to be worked out: the piece has no width
procedure TTestAllSizes.TestPieceFails;
begin
  DraftPiece(['0', '@wide - 80', '@wide - 80', '0'], ['0', '0', '200', '200']);
  MakeAllSizes;
  AssertEquals('small fails', 1, Length(FAllSizes.Problems));
  AssertEquals(FPiece.Key, FAllSizes.Problems[0].Key);
  AssertTrue(FAllSizes.Problems[0].Text, Pos('Front at size S: ', FAllSizes.Problems[0].Text) = 1);
  AssertEquals('no lines', 0, Length(FAllSizes.Sizes[SMALL].Lines));
  AssertEquals('large is drawn', LINES_PER_PIECE, Length(FAllSizes.Sizes[LARGE].Lines));
end;

// The piece waits for its edges, and they for a point; the point says why
procedure TTestAllSizes.TestBlockedPieceNamesCause;
begin
  DraftPiece(['0', 'sqrt(@wide - 90) * 20', 'sqrt(@wide - 90) * 20', '0'], ['0', '0', '200', '200']);
  MakeAllSizes;
  AssertEquals(1, Length(FAllSizes.Problems));
  AssertTrue(FAllSizes.Problems[0].Text, Pos('Front at size S: ', FAllSizes.Problems[0].Text) = 1);
  AssertEquals('not what it waits for: ' + FAllSizes.Problems[0].Text, 0, Pos('Blocked', FAllSizes.Problems[0].Text));
end;

procedure TTestAllSizes.TestPieceFailsAtShownSize;
begin
  DraftPiece(['0', '@wide - 80', '@wide - 80', '0'], ['0', '0', '200', '200']);
  AssertTrue(FSet.SelectSize('S'));
  MakeAllSizes;
  AssertEquals('its problem is the pattern''s own', 0, Length(FAllSizes.Problems));
  AssertEquals('the others are still drawn', LINES_PER_PIECE, Length(FAllSizes.Sizes[LARGE].Lines));
  AssertAcross('as drafted', FAllSizes.Sizes[LARGE].Lines[0], 0, 40);
end;

procedure TTestAllSizes.TestFoldTurned;
begin
  // The left edge leans further as the size grows
  DraftPiece(['@left', '200', '200', '0'], ['0', '0', '200', '200']);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(FPiece, FPiece.Path[3].EdgeKey));
  MakeAllSizes;
  AssertEquals('small and large', 2, Length(FAllSizes.Problems));
  AssertEquals(FPiece.Key, FAllSizes.Problems[0].Key);
  AssertEquals(Format(rsAllSizesPieceFoldTurned, ['Front', 'S', 'M']), FAllSizes.Problems[0].Text);
  AssertEquals('drawn all the same', LINES_PER_PIECE, Length(FAllSizes.Sizes[SMALL].Lines));
end;

procedure TTestAllSizes.TestBounds;
var
  Bounds: TRect2;
begin
  DraftFront;
  MakeAllSizes;
  Bounds.MinX := 50;
  Bounds.MaxX := 60;
  Bounds.MinY := 50;
  Bounds.MaxY := 500;
  FAllSizes.IncludeIn(Bounds);
  AssertPointsNear('across', Vec2(-ALLOWANCE, 140 + ALLOWANCE), Vec2(Bounds.MinX, Bounds.MaxX));
  AssertPointsNear('down', Vec2(-ALLOWANCE, 500), Vec2(Bounds.MinY, Bounds.MaxY));
end;

procedure TTestAllSizes.TestOneSize;
var
  OneSize: TMeasurementSet;
begin
  OneSize := TMeasurementSet.Create;
  try
    OneSize.AddSize('M');
    FPattern.Measurements := OneSize;
    AssertFalse(HasOtherSizes(FPattern));
    MakeAllSizes;
    AssertEquals(0, Length(FAllSizes.Sizes));
  finally
    FPattern.Measurements := FSet;
    FreeAndNil(OneSize);
  end;
  AssertTrue('three sizes', HasOtherSizes(FPattern));
end;

procedure TTestAllSizes.TestNoMeasurements;
var
  Bounds: TRect2;
begin
  FPattern.Measurements := nil;
  AssertFalse(HasOtherSizes(FPattern));
  MakeAllSizes;
  AssertEquals(0, Length(FAllSizes.Sizes));
  Bounds := Default(TRect2);
  FAllSizes.IncludeIn(Bounds);
  AssertPointsNear('bounds left alone', Vec2(0, 0), Vec2(Bounds.MaxX, Bounds.MaxY));
end;

procedure TTestAllSizes.TestColours;
var
  First, Middle, Last: TSizeColour;
begin
  First := SizeColour(0, 3);
  Middle := SizeColour(1, 3);
  Last := SizeColour(2, 3);
  AssertTrue('purple first', (First.Blue > First.Red) and (First.Red > First.Green));
  AssertTrue('green between', (Middle.Green > Middle.Blue) and (Middle.Green > Middle.Red));
  AssertTrue('orange last', (Last.Red > Last.Green) and (Last.Green > Last.Blue));
  AssertEquals('one size has the first colour', First.Blue, SizeColour(0, 1).Blue);
end;

procedure TTestAllSizes.TestSettingsKeepToggle;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    AssertFalse('off by default', Settings.ShowAllSizes);
    Settings.ShowAllSizes := True;
    AssertTrue(Reason, Settings.LoadFromText(Settings.SaveToText, Reason));
    AssertTrue(Settings.ShowAllSizes);
  finally
    FreeAndNil(Settings);
  end;
end;

initialization
  RegisterTest(TTestAllSizes);

end.
