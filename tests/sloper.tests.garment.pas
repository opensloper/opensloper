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

// The Garment view: closing darts, opening folds, placing pieces, shading,
// rebuilding only what changed, and the SVG and PNG drawings.
unit Sloper.Tests.Garment;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Math, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Pattern,
  Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.Warp, Sloper.Core.Garment, Sloper.Core.Materials, Sloper.Output.GarmentSVG, Sloper.Output.GarmentPNG,
  BGRABitmap, BGRABitmapTypes;

type
  TTestWarp = class(TOSTestCase)
  published
    procedure TestLegsMeetOnBisector;
    procedure TestUnequalLegsMeetHalfway;
    procedure TestOppositeSideStays;
    procedure TestOpeningMustBeOutside;
    procedure TestTwoDartsBothClose;
  end;

  TTestGarment = class(TOSTestCase)
  private
    FPattern: TPattern;
    function Pt(X, Y: double): string;
    // A closed outline through the points, as a piece
    function Shape(const AName: string; const Xs, Ys: array of double): TPieceObject;
    function Side(Piece: TPieceObject; const EdgeKey: string): TSeamSide;
    // A 200 mm square with a dart in its top edge: legs from (90, 0) and
    // (110, 0) to the apex at (100, 60), and the dart seam
    function DartedSquare(out Seam: TSeamObject): TPieceObject;
    function FindPiece(const Scene: TGarmentScene; const AName: string): TGarmentPiece;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPlainPieceKeepsItsPlace;
    procedure TestDartCloses;
    procedure TestDartKeepsFarSideInPlace;
    procedure TestWideDartLeftOpen;
    procedure TestFoldOpens;
    procedure TestPleatLinesDrawn;
    procedure TestGrainlineStandsUpright;
    procedure TestSeamEdgesAreSewn;
    procedure TestFailingPieceNoted;
    procedure TestRebuildsOnlyChangedPieces;
    procedure TestMaterialFilter;
    procedure TestStackingOrder;
    procedure TestLongNarrowShadedAcross;
    procedure TestShadeBrightestNearMiddle;
    procedure TestShadeOff;
    procedure TestSpan;
    procedure TestEdgeFacing;
    procedure TestPieceAt;
    procedure TestSVG;
  end;

  // The SVG and PNG drawings of scenes made by hand, so each thing drawn is
  // where the test puts it
  TTestGarmentDrawing = class(TOSTestCase)
  private
    // A Width by Height rectangle from (0, 0), piece "p1" named Front: its
    // edges e0 top, e1 right, e2 bottom and e3 left, none sewn, unfilled
    function Rectangle(Width, Height: double): TGarmentPiece;
    function SceneOf(const Piece: TGarmentPiece): TGarmentScene;
    // The scene drawn at 2 pixels a millimetre, (0, 0) at pixel (40, 40), on
    // Fill; Background is what the drawing is told is behind it
    function Draw(const Scene: TGarmentScene; const Light: TGarmentLight; const Marks: TGarmentMarks; Fill,
      Background: TBGRAPixel): TBGRABitmap;
    function Svg(const Piece: TGarmentPiece; const Light: TGarmentLight): string;
  published
    procedure TestSVGEmpty;
    procedure TestSVGShadedAcrossColumns;
    procedure TestSVGHatched;
    procedure TestSVGSeamGlow;
    procedure TestSVGMarkersAndFolds;
    procedure TestPNGWidthLimits;
    procedure TestPNGSize;
    procedure TestPNGShadedAcrossRows;
    procedure TestPNGShadedAcrossColumns;
    procedure TestPNGHatched;
    procedure TestPNGSeamGlow;
    procedure TestPNGDarkerShadowOnDark;
    procedure TestPNGMarks;
    procedure TestPNGMarkersAndFolds;
  end;

implementation

{ TTestWarp }

procedure TTestWarp.TestLegsMeetOnBisector;
var
  Dart: TDartClosing;
  Warp: TPieceWarp;
  Square: TVec2Array;
begin
  Square := [Vec2(0, 0), Vec2(90, 0), Vec2(100, 60), Vec2(110, 0), Vec2(200, 0), Vec2(200, 200), Vec2(0, 200)];
  AssertTrue(MakeDartClosing(Vec2(100, 60), Vec2(90, 0), Vec2(110, 0), Square, Dart));
  AssertNear('opening', 2 * RadToDeg(ArcTan(double(10) / 60)), Dart.Opening, 1e-9);
  AssertNear('points up', 90, Dart.Bisector, 1e-9);
  Warp := TPieceWarp.Create;
  try
    Warp.AddDart(Dart);
    AssertPointsNear('legs meet', Warp.Close(Vec2(90, 0)), Warp.Close(Vec2(110, 0)), 1e-6);
    AssertPointsNear('on the bisector', ClosedDartEnd(Dart), Warp.Close(Vec2(90, 0)), 1e-6);
    AssertPointsNear('apex stays', Vec2(100, 60), Warp.Close(Vec2(100, 60)));
  finally
    FreeAndNil(Warp);
  end;
end;

procedure TTestWarp.TestUnequalLegsMeetHalfway;
var
  Dart: TDartClosing;
  Warp: TPieceWarp;
  Shape: TVec2Array;
begin
  Shape := [Vec2(0, 0), Vec2(90, 0), Vec2(100, 60), Vec2(110, -20), Vec2(200, -20), Vec2(200, 200), Vec2(0, 200)];
  AssertTrue(MakeDartClosing(Vec2(100, 60), Vec2(90, 0), Vec2(110, -20), Shape, Dart));
  Warp := TPieceWarp.Create;
  try
    Warp.AddDart(Dart);
    AssertPointsNear('legs meet', Warp.Close(Vec2(90, 0)), Warp.Close(Vec2(110, -20)), 1e-6);
    AssertNear('halfway', (Distance(Vec2(100, 60), Vec2(90, 0)) + Distance(Vec2(100, 60), Vec2(110, -20))) / 2,
      Distance(Vec2(100, 60), Warp.Close(Vec2(90, 0))), 1e-6);
  finally
    FreeAndNil(Warp);
  end;
end;

procedure TTestWarp.TestOppositeSideStays;
var
  Dart: TDartClosing;
  Warp: TPieceWarp;
  Square: TVec2Array;
  Opposite, Beside: TVec2;
begin
  Square := [Vec2(0, 0), Vec2(90, 0), Vec2(100, 60), Vec2(110, 0), Vec2(200, 0), Vec2(200, 200), Vec2(0, 200)];
  AssertTrue(MakeDartClosing(Vec2(100, 60), Vec2(90, 0), Vec2(110, 0), Square, Dart));
  Warp := TPieceWarp.Create;
  try
    Warp.AddDart(Dart);
    Opposite := Vec2(100, 200);
    AssertPointsNear('opposite', Opposite, Warp.Close(Opposite), 1e-9);
    // Beside the dart moves most
    Beside := Vec2(80, 0);
    AssertTrue('beside moves', Distance(Beside, Warp.Close(Beside)) > Distance(Vec2(0, 200), Warp.Close(Vec2(0, 200))));
  finally
    FreeAndNil(Warp);
  end;
end;

procedure TTestWarp.TestOpeningMustBeOutside;
var
  Dart: TDartClosing;
  Square: TVec2Array;
begin
  // A plain convex corner: between its edges is the piece
  Square := [Vec2(0, 0), Vec2(100, 0), Vec2(100, 100), Vec2(0, 100)];
  AssertFalse(MakeDartClosing(Vec2(0, 0), Vec2(100, 0), Vec2(0, 100), Square, Dart));
end;

procedure TTestWarp.TestTwoDartsBothClose;
var
  First, Second: TDartClosing;
  Warp: TPieceWarp;
  Shape: TVec2Array;
begin
  Shape := [Vec2(0, 0), Vec2(40, 0), Vec2(50, 50), Vec2(60, 0), Vec2(140, 0), Vec2(150, 50), Vec2(160, 0), Vec2(200, 0),
    Vec2(200, 200), Vec2(0, 200)];
  AssertTrue(MakeDartClosing(Vec2(50, 50), Vec2(40, 0), Vec2(60, 0), Shape, First));
  AssertTrue(MakeDartClosing(Vec2(150, 50), Vec2(140, 0), Vec2(160, 0), Shape, Second));
  Warp := TPieceWarp.Create;
  try
    Warp.AddDart(First);
    Warp.AddDart(Second);
    AssertPointsNear('first', Warp.Close(Vec2(40, 0)), Warp.Close(Vec2(60, 0)), 1e-6);
    AssertPointsNear('second', Warp.Close(Vec2(140, 0)), Warp.Close(Vec2(160, 0)), 1e-6);
  finally
    FreeAndNil(Warp);
  end;
end;

{ TTestGarment }

procedure TTestGarment.SetUp;
begin
  FPattern := TPattern.Create;
end;

procedure TTestGarment.TearDown;
begin
  FreeAndNil(FPattern);
end;

function TTestGarment.Pt(X, Y: double): string;
begin
  Result := FPattern.AddFreePoint('', FloatToStr(X), FloatToStr(Y)).Key;
end;

function TTestGarment.Shape(const AName: string; const Xs, Ys: array of double): TPieceObject;
var
  Keys: array of string;
  Index: integer;
  Path: TPiecePath;
begin
  Keys := nil;
  SetLength(Keys, Length(Xs));
  for Index := 0 to High(Xs) do
    Keys[Index] := Pt(Xs[Index], Ys[Index]);
  Path := nil;
  SetLength(Path, Length(Keys));
  for Index := 0 to High(Keys) do
  begin
    Path[Index].EdgeKey := FPattern.AddLine(Keys[Index], Keys[(Index + 1) mod Length(Keys)], erOutline).Key;
    Path[Index].Reversed := False;
  end;
  FPattern.Evaluate;
  Result := FPattern.AddPiece(AName, Path, '10');
  AssertNotNull(FPattern.LastError, Result);
  FPattern.Evaluate;
end;

function TTestGarment.Side(Piece: TPieceObject; const EdgeKey: string): TSeamSide;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].PieceKey := Piece.Key;
  Result[0].EdgeKey := EdgeKey;
end;

function TTestGarment.DartedSquare(out Seam: TSeamObject): TPieceObject;
var
  LegA, LegB: string;
  Index: integer;
  Edge: TEdgeObject;
begin
  Result := Shape('Front', [0, 90, 100, 110, 200, 200, 0], [0, 0, 60, 0, 0, 200, 200]);
  LegA := '';
  LegB := '';
  for Index := 0 to High(Result.Path) do
  begin
    Edge := TEdgeObject(FPattern.FindNode(Result.Path[Index].EdgeKey));
    if PointsNear(Edge.PointAtLength(0), Vec2(90, 0)) or PointsNear(Edge.PointAtLength(Edge.Length), Vec2(90, 0)) then
      if PointsNear(Edge.PointAtLength(0), Vec2(100, 60)) or PointsNear(Edge.PointAtLength(Edge.Length), Vec2(100, 60)) then
        LegA := Edge.Key;
    if PointsNear(Edge.PointAtLength(0), Vec2(110, 0)) or PointsNear(Edge.PointAtLength(Edge.Length), Vec2(110, 0)) then
      if PointsNear(Edge.PointAtLength(0), Vec2(100, 60)) or PointsNear(Edge.PointAtLength(Edge.Length), Vec2(100, 60)) then
        LegB := Edge.Key;
  end;
  AssertTrue('legs', (LegA <> '') and (LegB <> ''));
  Seam := FPattern.AddSeam('Dart', Side(Result, LegA), Side(Result, LegB));
  AssertNotNull(FPattern.LastError, Seam);
  FPattern.Evaluate;
end;

function TTestGarment.FindPiece(const Scene: TGarmentScene; const AName: string): TGarmentPiece;
var
  Piece: TGarmentPiece;
begin
  for Piece in Scene.Pieces do
    if Piece.Name = AName then
      Exit(Piece);
  Fail('No piece ' + AName);
  Result := Default(TGarmentPiece);
end;

procedure TTestGarment.TestPlainPieceKeepsItsPlace;
var
  Scene: TGarmentScene;
  Piece: TGarmentPiece;
begin
  Shape('Back', [10, 110, 110, 10], [20, 20, 220, 220]);
  Scene := BuildGarment(FPattern);
  AssertEquals(1, Length(Scene.Pieces));
  Piece := Scene.Pieces[0];
  AssertEquals(4, Length(Piece.Outline));
  AssertEquals('edges', 4, Length(Piece.Edges));
  AssertNear('left', 10, Piece.Bounds.MinX);
  AssertNear('top', 20, Piece.Bounds.MinY);
  AssertNear('right', 110, Piece.Bounds.MaxX);
  AssertNear('bottom', 220, Piece.Bounds.MaxY);
  AssertEquals('no notes', 0, Length(Scene.Notes));
end;

procedure TTestGarment.TestDartCloses;
var
  Seam: TSeamObject;
  Scene: TGarmentScene;
  Piece: TGarmentPiece;
  Stitch: TGarmentLine;
  Point: TVec2;
begin
  DartedSquare(Seam);
  Scene := BuildGarment(FPattern);
  Piece := Scene.Pieces[0];
  // The legs are gone from the outline, and the dart is one stitch line
  AssertEquals('edges', 5, Length(Piece.Edges));
  AssertEquals('stitches', 1, Length(Piece.Stitches));
  Stitch := Piece.Stitches[0];
  AssertEquals('seam', Seam.Key, Stitch.SeamKey);
  AssertEquals(2, Length(Stitch.Points));
  AssertNear('stitch is the leg length', Distance(Vec2(100, 60), Vec2(90, 0)), Distance(Stitch.Points[0], Stitch.Points[1]), 1e-6);
  // The outline reaches the end of the closed dart
  for Point in Piece.Outline do
    AssertTrue('no apex in the outline', Distance(Point, Stitch.Points[0]) > 1);
  AssertEquals('no notes', 0, Length(Scene.Notes));
end;

// A pleat is a fold line inside the piece: drawn as a line, apart from the
// stitching
procedure TTestGarment.TestPleatLinesDrawn;
var
  Scene: TGarmentScene;
  Piece: TGarmentPiece;
begin
  Shape('Skirt', [10, 110, 110, 10], [20, 20, 220, 220]);
  FPattern.AddLine(FPattern.AddFreePoint('P', '60', '40').Key, FPattern.AddFreePoint('Q', '60', '200').Key, erFold);
  FPattern.AddLine(FPattern.AddFreePoint('S', '30', '40').Key, FPattern.AddFreePoint('T', '30', '200').Key, erStitch);
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  Piece := Scene.Pieces[0];
  AssertEquals('the pleat', 1, Length(Piece.Folds));
  AssertEquals('the stitch line stays a stitch', 1, Length(Piece.Stitches));
  AssertEquals(2, Length(Piece.Folds[0].Points));
  AssertPointsNear('where it was drawn', Vec2(60, 40), Piece.Folds[0].Points[0]);
  AssertPointsNear('to its other end', Vec2(60, 200), Piece.Folds[0].Points[1]);
end;

procedure TTestGarment.TestDartKeepsFarSideInPlace;
var
  Seam: TSeamObject;
  Scene: TGarmentScene;
  Piece: TGarmentPiece;
  Point: TVec2;
  Kept: boolean;
begin
  DartedSquare(Seam);
  Scene := BuildGarment(FPattern);
  Piece := Scene.Pieces[0];
  // One of the bottom corners, furthest from the apex, stays exactly
  Kept := False;
  for Point in Piece.Outline do
    Kept := Kept or PointsNear(Point, Vec2(0, 200), 1e-6) or PointsNear(Point, Vec2(200, 200), 1e-6);
  AssertTrue('a far corner stays', Kept);
  // And the piece does not drift far
  AssertTrue('stays near', Abs(Piece.Bounds.MinX) < 20);
end;

procedure TTestGarment.TestWideDartLeftOpen;
var
  LegA, LegB: string;
  Piece: TPieceObject;
  Scene: TGarmentScene;
  Index: integer;
  Edge: TEdgeObject;
begin
  // Legs from (20, 0) and (180, 0) down to (100, 40): over 90° open
  Piece := Shape('Wide', [0, 20, 100, 180, 200, 200, 0], [0, 0, 40, 0, 0, 200, 200]);
  LegA := '';
  LegB := '';
  for Index := 0 to High(Piece.Path) do
  begin
    Edge := TEdgeObject(FPattern.FindNode(Piece.Path[Index].EdgeKey));
    if PointsNear(Edge.PointAtLength(Edge.Length), Vec2(100, 40)) or PointsNear(Edge.PointAtLength(0), Vec2(100, 40)) then
      if LegA = '' then
        LegA := Edge.Key
      else
        LegB := Edge.Key;
  end;
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Dart', Side(Piece, LegA), Side(Piece, LegB)));
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  AssertEquals('note', 1, Length(Scene.Notes));
  AssertTrue(Scene.Notes[0], Pos('wider', Scene.Notes[0]) > 0);
  AssertEquals('legs stay', 7, Length(Scene.Pieces[0].Edges));
  AssertEquals('no stitch', 0, Length(Scene.Pieces[0].Stitches));
end;

procedure TTestGarment.TestFoldOpens;
var
  Piece: TPieceObject;
  Scene: TGarmentScene;
  Index: integer;
  Edge: TEdgeObject;
  Finished: TGarmentPiece;
begin
  Piece := Shape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  for Index := 0 to High(Piece.Path) do
  begin
    Edge := TEdgeObject(FPattern.FindNode(Piece.Path[Index].EdgeKey));
    if PointsNear(Edge.PointAtLength(0), Vec2(0, 200)) or PointsNear(Edge.PointAtLength(Edge.Length), Vec2(0, 200)) then
      if PointsNear(Edge.PointAtLength(0), Vec2(0, 0)) or PointsNear(Edge.PointAtLength(Edge.Length), Vec2(0, 0)) then
        AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Piece, Edge.Key));
  end;
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  Finished := Scene.Pieces[0];
  AssertNear('opened left', -100, Finished.Bounds.MinX, 1e-6);
  AssertNear('right stays', 100, Finished.Bounds.MaxX, 1e-6);
  AssertNear('area doubles', 2 * Piece.Area, Abs(SignedArea(Finished.Outline)), 1e-6);
  // Three edges on each half; the fold has none
  AssertEquals('edges', 6, Length(Finished.Edges));
end;

procedure TTestGarment.TestGrainlineStandsUpright;
var
  Piece: TPieceObject;
  Scene: TGarmentScene;
begin
  Piece := Shape('Band', [0, 200, 200, 0], [0, 0, 50, 50]);
  AssertTrue(FPattern.LastError, FPattern.SetGrainAngle(Piece, '0'));
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  AssertNear('now tall', 200, Scene.Pieces[0].Bounds.MaxY - Scene.Pieces[0].Bounds.MinY, 1e-6);
  AssertNear('and narrow', 50, Scene.Pieces[0].Bounds.MaxX - Scene.Pieces[0].Bounds.MinX, 1e-6);
  // About its middle
  AssertNear('centre', 100, (Scene.Pieces[0].Bounds.MaxX + Scene.Pieces[0].Bounds.MinX) / 2, 1e-6);
end;

procedure TTestGarment.TestSeamEdgesAreSewn;
var
  Front, Back: TPieceObject;
  Scene: TGarmentScene;
  Line: TGarmentLine;
  Sewn: integer;
begin
  Front := Shape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  Back := Shape('Back', [300, 400, 400, 300], [0, 0, 200, 200]);
  AssertNotNull(FPattern.LastError, FPattern.AddSeam('Side', Side(Front, Front.Path[1].EdgeKey), Side(Back, Back.Path[3].EdgeKey)));
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  Sewn := 0;
  for Line in FindPiece(Scene, 'Front').Edges do
    if Line.Sewn then
    begin
      Inc(Sewn);
      AssertEquals(Front.Path[1].EdgeKey, Line.EdgeKey);
    end;
  AssertEquals('one sewn edge', 1, Sewn);
end;

procedure TTestGarment.TestFailingPieceNoted;
var
  Piece: TPieceObject;
  Scene: TGarmentScene;
begin
  Piece := Shape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  AssertTrue(FPattern.SetFormula(Piece, PIECE_ALLOWANCE_FIELD, '-1'));
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  AssertEquals('left out', 0, Length(Scene.Pieces));
  AssertEquals('noted', 1, Length(Scene.Notes));
end;

procedure TTestGarment.TestRebuildsOnlyChangedPieces;
var
  Builder: TGarmentBuilder;
  Scene: TGarmentScene;
  Corner: TDraftObject;
begin
  Shape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  Shape('Back', [300, 400, 400, 300], [0, 0, 200, 200]);
  Builder := TGarmentBuilder.Create;
  try
    Scene := Builder.Build(FPattern);
    AssertEquals('first build', 2, Builder.Rebuilt);
    Scene := Builder.Build(FPattern);
    AssertEquals('nothing changed', 0, Builder.Rebuilt);
    // Move one corner of the back
    Corner := FPattern.Objects[FPattern.ObjectCount - 1];
    Corner := TDraftObject(FPattern.FindNode(TEdgeObject(FPattern.FindNode(TPieceObject(Corner).Path[0].EdgeKey)).StartKey));
    AssertTrue(FPattern.LastError, FPattern.SetFormula(Corner, 'x', '310'));
    FPattern.Evaluate;
    Scene := Builder.Build(FPattern);
    AssertEquals('one changed', 1, Builder.Rebuilt);
    AssertEquals(2, Length(Scene.Pieces));
  finally
    FreeAndNil(Builder);
  end;
end;

procedure TTestGarment.TestMaterialFilter;
var
  Back: TPieceObject;
  Scene, Shown: TGarmentScene;
begin
  Shape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  Back := Shape('Lining', [300, 400, 400, 300], [0, 0, 200, 200]);
  FPattern.SetPieceMaterial(Back, FPattern.AddMaterial('Lining', '#AA3333'));
  FPattern.Evaluate;
  Scene := BuildGarment(FPattern);
  AssertEquals('all', 2, Length(GarmentOfMaterial(Scene, -1).Pieces));
  Shown := GarmentOfMaterial(Scene, 0);
  AssertEquals('main', 1, Length(Shown.Pieces));
  AssertEquals('Front', Shown.Pieces[0].Name);
  AssertNear('bounds follow', 100, Shown.Bounds.MaxX);
  Shown := GarmentOfMaterial(Scene, 1);
  AssertEquals('lining', 1, Length(Shown.Pieces));
  AssertEquals('Lining', Shown.Pieces[0].Name);
end;

procedure TTestGarment.TestStackingOrder;
var
  Scene: TGarmentScene;
begin
  // Drawn over each other, in pattern order
  Shape('Back', [0, 100, 100, 0], [0, 0, 200, 200]);
  Shape('Front', [20, 120, 120, 20], [0, 0, 200, 200]);
  Scene := BuildGarment(FPattern);
  AssertEquals('Back', Scene.Pieces[0].Name);
  AssertEquals('Front', Scene.Pieces[1].Name);
  AssertEquals('top piece', 1, GarmentPieceAt(Scene, Vec2(50, 100)));
  AssertEquals('under', 0, GarmentPieceAt(Scene, Vec2(10, 100)));
end;

procedure TTestGarment.TestLongNarrowShadedAcross;
var
  Scene: TGarmentScene;
begin
  Shape('Waistband', [0, 300, 300, 0], [0, 0, 40, 40]);
  Shape('Front', [0, 100, 100, 0], [100, 100, 300, 300]);
  Scene := BuildGarment(FPattern);
  AssertTrue('band', FindPiece(Scene, 'Waistband').ShadeColumns);
  AssertFalse('front', FindPiece(Scene, 'Front').ShadeColumns);
end;

procedure TTestGarment.TestShadeBrightestNearMiddle;
var
  Light: TGarmentLight;
begin
  Light := DefaultGarmentLight;
  AssertTrue('middle over left side', GarmentShade(0.45, False, Light) > GarmentShade(0.02, False, Light));
  AssertTrue('middle over right side', GarmentShade(0.45, False, Light) > GarmentShade(0.98, False, Light));
  // Lit from the upper left
  AssertTrue('left over right', GarmentShade(0.25, False, Light) > GarmentShade(0.75, False, Light));
  AssertTrue('top over bottom', GarmentShade(0.25, True, Light) > GarmentShade(0.75, True, Light));
  // Stronger means more contrast
  Light.Strength := 1;
  AssertTrue('stronger', GarmentShade(0.98, False, Light) < GarmentShade(0.98, False, DefaultGarmentLight));
  Light.Strength := 0;
  AssertNear('flat', 1, GarmentShade(0.98, False, Light), 1e-12);
end;

procedure TTestGarment.TestShadeOff;
var
  Light: TGarmentLight;
begin
  Light := DefaultGarmentLight;
  Light.Enabled := False;
  AssertNear('off', 1, GarmentShade(0.1, False, Light), 1e-12);
end;

procedure TTestGarment.TestSpan;
var
  Low, High: double;
  Triangle: TVec2Array;
begin
  Triangle := [Vec2(0, 0), Vec2(100, 100), Vec2(0, 100)];
  AssertTrue(GarmentSpan(Triangle, False, 50, Low, High));
  AssertNear('row left', 0, Low);
  AssertNear('row right', 50, High);
  AssertTrue(GarmentSpan(Triangle, True, 20, Low, High));
  AssertNear('column top', 20, Low);
  AssertNear('column bottom', 100, High);
  AssertFalse('miss', GarmentSpan(Triangle, False, 150, Low, High));
end;

procedure TTestGarment.TestEdgeFacing;
var
  Square: TVec2Array;
  Light: TGarmentLight;
begin
  Square := [Vec2(0, 0), Vec2(100, 0), Vec2(100, 100), Vec2(0, 100)];
  Light := DefaultGarmentLight;
  // The top edge faces up, towards a light from the upper left; the bottom away
  AssertTrue('top', GarmentEdgeFacing(Square, Vec2(0, 0), Vec2(100, 0), Light) > 0);
  AssertTrue('bottom', GarmentEdgeFacing(Square, Vec2(100, 100), Vec2(0, 100), Light) < 0);
  AssertPointsNear('inward of top', Vec2(0, 1), GarmentInward(Square, Vec2(0, 0), Vec2(100, 0)));
end;

procedure TTestGarment.TestPieceAt;
var
  Scene: TGarmentScene;
begin
  Shape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  Scene := BuildGarment(FPattern);
  AssertEquals(0, GarmentPieceAt(Scene, Vec2(50, 50)));
  AssertEquals(-1, GarmentPieceAt(Scene, Vec2(150, 50)));
end;

procedure TTestGarment.TestSVG;
var
  Seam: TSeamObject;
  Text: string;
begin
  DartedSquare(Seam);
  Text := GarmentToSVG(BuildGarment(FPattern), DefaultGarmentLight);
  AssertTrue('svg', Pos('<svg', Text) = 1);
  AssertTrue('piece', Pos('data-piece="Front"', Text) > 0);
  AssertTrue('gradient', Pos('<linearGradient', Text) > 0);
  AssertTrue('clipped', Pos('clip-path=', Text) > 0);
  AssertTrue('stitch', Pos('stroke-dasharray', Text) > 0);
  AssertTrue('closed', Pos('</svg>', Text) > 0);
  Text := GarmentToSVG(BuildGarment(FPattern), Default(TGarmentLight));
  AssertTrue('no shading when off', Pos('<linearGradient', Text) = 0);
end;

{ TTestGarmentDrawing }

const
  // Draw's scale and where it puts (0, 0)
  DRAW_SCALE = 2;
  DRAW_MARGIN = 20;
  // Bytes 17 to 24 of a PNG file: the width and height, big-endian
  PNG_WIDTH_OFFSET = 17;
  PNG_HEIGHT_OFFSET = 21;

function PngSize(const Png: rawbytestring; Offset: integer): longword;
begin
  Result := BEtoN(PLongWord(@Png[Offset])^);
end;

function Occurrences(const Part, Text: string): integer;
var
  At: integer;
begin
  Result := 0;
  At := Pos(Part, Text);
  while At > 0 do
  begin
    Inc(Result);
    At := Pos(Part, Text, At + Length(Part));
  end;
end;

// The pixel at a point given in millimetres, as Draw places it
function PixelAt(Bitmap: TBGRABitmap; X, Y: double): TBGRAPixel;
begin
  Result := Bitmap.GetPixel(Round((X + DRAW_MARGIN) * DRAW_SCALE), Round((Y + DRAW_MARGIN) * DRAW_SCALE));
end;

function TTestGarmentDrawing.Rectangle(Width, Height: double): TGarmentPiece;
var
  Index: integer;
begin
  Result := Default(TGarmentPiece);
  Result.PieceKey := 'p1';
  Result.Name := 'Front';
  Result.MaterialIndex := -1;
  Result.Outline := [Vec2(0, 0), Vec2(Width, 0), Vec2(Width, Height), Vec2(0, Height)];
  SetLength(Result.Edges, 4);
  for Index := 0 to 3 do
  begin
    Result.Edges[Index].Points := [Result.Outline[Index], Result.Outline[(Index + 1) mod 4]];
    Result.Edges[Index].EdgeKey := 'e' + IntToStr(Index);
  end;
  Result.Bounds.MaxX := Width;
  Result.Bounds.MaxY := Height;
end;

function TTestGarmentDrawing.SceneOf(const Piece: TGarmentPiece): TGarmentScene;
begin
  Result := Default(TGarmentScene);
  Result.Pieces := [Piece];
  Result.Bounds := Piece.Bounds;
end;

function TTestGarmentDrawing.Draw(const Scene: TGarmentScene; const Light: TGarmentLight; const Marks: TGarmentMarks; Fill,
  Background: TBGRAPixel): TBGRABitmap;
var
  Frame: TGarmentFrame;
begin
  Frame.Scale := DRAW_SCALE;
  Frame.Left := -DRAW_MARGIN;
  Frame.Top := -DRAW_MARGIN;
  Result := TBGRABitmap.Create(Round((Scene.Bounds.MaxX + 2 * DRAW_MARGIN) * DRAW_SCALE),
    Round((Scene.Bounds.MaxY + 2 * DRAW_MARGIN) * DRAW_SCALE), Fill);
  DrawGarment(Result, Scene, Frame, Light, Marks, Background);
end;

function TTestGarmentDrawing.Svg(const Piece: TGarmentPiece; const Light: TGarmentLight): string;
begin
  Result := GarmentToSVG(SceneOf(Piece), Light);
end;

procedure TTestGarmentDrawing.TestSVGEmpty;
var
  Text: string;
begin
  Text := GarmentToSVG(Default(TGarmentScene), DefaultGarmentLight);
  AssertTrue(Text, Pos('viewBox="0 0 100 100"', Text) > 0);
  AssertEquals('no pieces', 0, Pos('data-piece=', Text));
end;

procedure TTestGarmentDrawing.TestSVGShadedAcrossColumns;
var
  Piece: TGarmentPiece;
  Text: string;
begin
  Piece := Rectangle(200, 40);
  Text := Svg(Piece, DefaultGarmentLight);
  // A row's gradient runs along x, a column's along y
  AssertTrue('rows run across', Pos('y2="0"', Text) > 0);
  AssertEquals('rows', 0, Pos('x2="0"', Text));
  Piece.ShadeColumns := True;
  Text := Svg(Piece, DefaultGarmentLight);
  AssertTrue('columns run down', Pos('x2="0"', Text) > 0);
  AssertEquals('columns', 0, Pos('y2="0"', Text));
end;

procedure TTestGarmentDrawing.TestSVGHatched;
var
  Piece: TGarmentPiece;
  Text: string;
begin
  Piece := Rectangle(100, 100);
  Piece.Look.Filled := True;
  Piece.Look.Color.Red := 200;
  Piece.Look.Fill := ffHatch;
  Piece.Look.HatchAngle := 45;
  Text := Svg(Piece, DefaultGarmentLight);
  AssertTrue('hatching in the colour', Pos('stroke="#c80000"', Text) > 0);
  AssertTrue('on the tint', Pos('fill="' + LowerCase(MaterialColorText(MaterialTint(Piece.Look.Color))) + '"', Text) > 0);
  Piece.Look.Fill := ffTint;
  Text := Svg(Piece, DefaultGarmentLight);
  AssertEquals('no hatching', 0, Pos('stroke="#c80000"', Text));
end;

procedure TTestGarmentDrawing.TestSVGSeamGlow;
var
  Piece: TGarmentPiece;
  Text: string;
begin
  Piece := Rectangle(100, 100);
  // The top faces the light from the upper left; the bottom faces away
  Piece.Edges[0].Sewn := True;
  Piece.Edges[2].Sewn := True;
  Text := Svg(Piece, DefaultGarmentLight);
  AssertEquals('two glows', 2, Occurrences('filter="url(#glow)"', Text));
  AssertTrue('highlight', Pos('stroke="#ffffff" stroke-opacity', Text) > 0);
  AssertTrue('shadow', Pos('stroke="#000000" stroke-opacity', Text) > 0);
  AssertTrue('stitched top', Pos('data-edge="e0"', Text) > 0);
  AssertTrue('stitched bottom', Pos('data-edge="e2"', Text) > 0);
  AssertEquals('only the sewn', 0, Pos('data-edge="e1"', Text));
  Text := Svg(Piece, Default(TGarmentLight));
  AssertEquals('no glow when off', 0, Pos('filter="url(#glow)"', Text));
  AssertTrue('still stitched', Pos('data-edge="e0"', Text) > 0);
end;

procedure TTestGarmentDrawing.TestSVGMarkersAndFolds;
var
  Piece: TGarmentPiece;
  Text: string;
begin
  Piece := Rectangle(100, 100);
  SetLength(Piece.Folds, 1);
  Piece.Folds[0].Points := [Vec2(50, 10), Vec2(50, 90)];
  SetLength(Piece.Stitches, 1);
  Piece.Stitches[0].Points := [Vec2(20, 10), Vec2(20, 90)];
  SetLength(Piece.Markers, 2);
  Piece.Markers[0].Centre := Vec2(30, 50);
  Piece.Markers[0].Size := 20;
  Piece.Markers[0].Marker := pmButton;
  Piece.Markers[1].Centre := Vec2(70, 50);
  Piece.Markers[1].Size := 4;
  Piece.Markers[1].Marker := pmMatch;
  Text := Svg(Piece, Default(TGarmentLight));
  AssertTrue('fold, solid', Pos('<path d="M 50 10 L 50 90" fill="none" stroke="#202020" stroke-width="0.4"/>', Text) > 0);
  AssertTrue('stitch, dashed', Pos('<path d="M 20 10 L 20 90" fill="none" stroke="#202020" stroke-width="0.4" stroke-dasharray', Text) > 0);
  AssertEquals('a button and its two holes, and a dot', 4, Occurrences('<circle', Text));
  AssertTrue('the button', Pos('<circle cx="30" cy="50" r="10" fill="#f4f4f0"', Text) > 0);
  AssertTrue('the dot', Pos('<circle cx="70" cy="50" r="2" fill="#202020"', Text) > 0);
end;

procedure TTestGarmentDrawing.TestPNGWidthLimits;
var
  Png: rawbytestring;
  Err: string;
begin
  AssertFalse(GarmentToPNG(SceneOf(Rectangle(100, 100)), DefaultGarmentLight, GARMENT_PNG_MIN_WIDTH - 1, Png, Err));
  AssertEquals(Format(rsGarmentPngWidth, [GARMENT_PNG_MIN_WIDTH, GARMENT_PNG_MAX_WIDTH]), Err);
  AssertEquals('nothing drawn', '', Png);
  AssertFalse(GarmentToPNG(SceneOf(Rectangle(100, 100)), DefaultGarmentLight, GARMENT_PNG_MAX_WIDTH + 1, Png, Err));
  AssertEquals(Format(rsGarmentPngWidth, [GARMENT_PNG_MIN_WIDTH, GARMENT_PNG_MAX_WIDTH]), Err);
  AssertTrue(Err, GarmentToPNG(SceneOf(Rectangle(100, 100)), DefaultGarmentLight, GARMENT_PNG_MIN_WIDTH, Png, Err));
  AssertEquals('', Err);
end;

procedure TTestGarmentDrawing.TestPNGSize;
var
  Png: rawbytestring;
  Err: string;
begin
  AssertTrue(Err, GarmentToPNG(SceneOf(Rectangle(100, 200)), DefaultGarmentLight, 300, Png, Err));
  AssertEquals('a PNG file', #137'PNG', Copy(Png, 1, 4));
  AssertEquals('width', 300, PngSize(Png, PNG_WIDTH_OFFSET));
  // Twice as high as wide, inside a 24 pixel margin
  AssertEquals('height', 2 * (300 - 48) + 48, PngSize(Png, PNG_HEIGHT_OFFSET));
  AssertTrue(Err, GarmentToPNG(Default(TGarmentScene), DefaultGarmentLight, 100, Png, Err));
  AssertEquals('empty is square', 100, PngSize(Png, PNG_HEIGHT_OFFSET));
end;

procedure TTestGarmentDrawing.TestPNGShadedAcrossRows;
var
  Bitmap: TBGRABitmap;
begin
  Bitmap := Draw(SceneOf(Rectangle(100, 100)), DefaultGarmentLight, Default(TGarmentMarks), BGRAWhite, BGRAWhite);
  try
    // Lit from the upper left: lighter left of the middle than right
    AssertTrue('across a row', PixelAt(Bitmap, 25, 50).red > PixelAt(Bitmap, 75, 50).red + 10);
    AssertTrue('the same down a column', Abs(PixelAt(Bitmap, 50, 30).red - PixelAt(Bitmap, 50, 70).red) <= 1);
  finally
    FreeAndNil(Bitmap);
  end;
end;

procedure TTestGarmentDrawing.TestPNGShadedAcrossColumns;
var
  Piece: TGarmentPiece;
  Bitmap: TBGRABitmap;
begin
  Piece := Rectangle(100, 100);
  Piece.ShadeColumns := True;
  Bitmap := Draw(SceneOf(Piece), DefaultGarmentLight, Default(TGarmentMarks), BGRAWhite, BGRAWhite);
  try
    AssertTrue('down a column', PixelAt(Bitmap, 50, 25).red > PixelAt(Bitmap, 50, 75).red + 10);
    AssertTrue('the same along a row', Abs(PixelAt(Bitmap, 30, 50).red - PixelAt(Bitmap, 70, 50).red) <= 1);
  finally
    FreeAndNil(Bitmap);
  end;
end;

procedure TTestGarmentDrawing.TestPNGHatched;
var
  Piece: TGarmentPiece;
  Bitmap: TBGRABitmap;
  X, Darkest, Lightest: integer;
begin
  Piece := Rectangle(100, 100);
  Piece.Look.Filled := True;
  Piece.Look.Color.Red := 200;
  Piece.Look.Fill := ffHatch;
  Piece.Look.HatchAngle := 45;
  Bitmap := Draw(SceneOf(Piece), Default(TGarmentLight), Default(TGarmentMarks), BGRAWhite, BGRAWhite);
  try
    Darkest := 255;
    Lightest := 0;
    for X := 10 to 90 do
    begin
      Darkest := Min(Darkest, PixelAt(Bitmap, X, 50).green);
      Lightest := Max(Lightest, PixelAt(Bitmap, X, 50).green);
    end;
    AssertEquals('the tint between', MaterialTint(Piece.Look.Color).Green, Lightest);
    AssertTrue('the lines across', Darkest < Lightest - 50);
  finally
    FreeAndNil(Bitmap);
  end;
end;

procedure TTestGarmentDrawing.TestPNGSeamGlow;
var
  Piece: TGarmentPiece;
  Plain, Sewn: TBGRABitmap;
  Middle, Top, Bottom: integer;
begin
  Piece := Rectangle(100, 100);
  Plain := nil;
  Sewn := nil;
  try
    Plain := Draw(SceneOf(Piece), DefaultGarmentLight, Default(TGarmentMarks), BGRAWhite, BGRAWhite);
    Piece.Edges[0].Sewn := True;
    Piece.Edges[2].Sewn := True;
    Sewn := Draw(SceneOf(Piece), DefaultGarmentLight, Default(TGarmentMarks), BGRAWhite, BGRAWhite);
    // Five pixels in from the top and bottom edges, clear of the stitching
    Middle := (50 + DRAW_MARGIN) * DRAW_SCALE;
    Top := DRAW_MARGIN * DRAW_SCALE + 5;
    Bottom := (100 + DRAW_MARGIN) * DRAW_SCALE - 5;
    AssertTrue('highlight towards the light', Sewn.GetPixel(Middle, Top).red > Plain.GetPixel(Middle, Top).red);
    AssertTrue('shadow away from it', Sewn.GetPixel(Middle, Bottom).red < Plain.GetPixel(Middle, Bottom).red);
  finally
    FreeAndNil(Sewn);
    FreeAndNil(Plain);
  end;
end;

procedure TTestGarmentDrawing.TestPNGDarkerShadowOnDark;
var
  Grey: TBGRAPixel;
  Light, Dark: TBGRABitmap;
  Middle, Below: integer;
begin
  Grey := BGRA(60, 60, 60);
  Light := nil;
  Dark := nil;
  try
    Light := Draw(SceneOf(Rectangle(100, 100)), DefaultGarmentLight, Default(TGarmentMarks), Grey, BGRAWhite);
    Dark := Draw(SceneOf(Rectangle(100, 100)), DefaultGarmentLight, Default(TGarmentMarks), Grey, Grey);
    // Just below the piece, where its shadow falls
    Middle := (50 + DRAW_MARGIN) * DRAW_SCALE;
    Below := (100 + DRAW_MARGIN) * DRAW_SCALE + 4;
    AssertTrue('a shadow', Light.GetPixel(Middle, Below).red < Grey.red);
    AssertTrue('darker on dark', Dark.GetPixel(Middle, Below).red < Light.GetPixel(Middle, Below).red);
  finally
    FreeAndNil(Dark);
    FreeAndNil(Light);
  end;
end;

procedure TTestGarmentDrawing.TestPNGMarks;
var
  Scene: TGarmentScene;
  Marks: TGarmentMarks;
  Plain, Marked, Selected: TBGRABitmap;
  Pixel: TBGRAPixel;
begin
  Scene := SceneOf(Rectangle(100, 100));
  Plain := nil;
  Marked := nil;
  Selected := nil;
  try
    Plain := Draw(Scene, Default(TGarmentLight), Default(TGarmentMarks), BGRAWhite, BGRAWhite);
    Marks := Default(TGarmentMarks);
    Marks.SeamEdges := ['p1:e0'];
    Marks.HoverPiece := 'p1';
    Marked := Draw(Scene, Default(TGarmentLight), Marks, BGRAWhite, BGRAWhite);
    Marks := Default(TGarmentMarks);
    Marks.SelectedPieces := ['p1'];
    Selected := Draw(Scene, Default(TGarmentLight), Marks, BGRAWhite, BGRAWhite);
    AssertTrue('ink when not marked', PixelAt(Plain, 50, 0).red < 100);
    Pixel := PixelAt(Marked, 50, 0);
    AssertTrue('the seam marked', (Pixel.red > 200) and (Pixel.blue < 100));
    AssertTrue('only its edge', PixelAt(Marked, 0, 50).red < 100);
    AssertTrue('lighter under the pointer', PixelAt(Marked, 50, 50).red > PixelAt(Plain, 50, 50).red);
    Pixel := PixelAt(Selected, 0, 50);
    AssertTrue('the piece selected', (Pixel.blue > 180) and (Pixel.red < 100));
  finally
    FreeAndNil(Selected);
    FreeAndNil(Marked);
    FreeAndNil(Plain);
  end;
end;

procedure TTestGarmentDrawing.TestPNGMarkersAndFolds;
var
  Piece: TGarmentPiece;
  Bitmap: TBGRABitmap;
  Unfilled: byte;
begin
  Piece := Rectangle(100, 100);
  SetLength(Piece.Folds, 1);
  Piece.Folds[0].Points := [Vec2(50, 10), Vec2(50, 90)];
  SetLength(Piece.Markers, 2);
  Piece.Markers[0].Centre := Vec2(25, 50);
  Piece.Markers[0].Size := 20;
  Piece.Markers[0].Marker := pmButton;
  Piece.Markers[1].Centre := Vec2(75, 50);
  Piece.Markers[1].Size := 4;
  Piece.Markers[1].Marker := pmMatch;
  Bitmap := Draw(SceneOf(Piece), Default(TGarmentLight), Default(TGarmentMarks), BGRAWhite, BGRAWhite);
  try
    Unfilled := GarmentBaseColor(Piece.Look).Red;
    AssertEquals('the cloth', Unfilled, PixelAt(Bitmap, 60, 30).red);
    AssertTrue('the fold', PixelAt(Bitmap, 50, 30).red < Unfilled - 40);
    AssertTrue('the button', PixelAt(Bitmap, 25, 50).red > Unfilled + 20);
    // Its holes a third of its radius either side of the middle
    AssertTrue('a hole', PixelAt(Bitmap, 25 - 10 / 3, 50).red < 100);
    AssertTrue('the dot', PixelAt(Bitmap, 75, 50).red < 100);
  finally
    FreeAndNil(Bitmap);
  end;
end;

initialization
  RegisterTest(TTestWarp);
  RegisterTest(TTestGarment);
  RegisterTest(TTestGarmentDrawing);
end.
