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

// The drape app's core: 3D geometry, a piece's frame and anchor, placements,
// mirrored copies and the camera.
unit Sloper.Tests.Drape;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Draft,
  Sloper.Core.Pattern, Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.PatternSources, Sloper.Core.DrapePlacement,
  Sloper.Core.DrapeFile, Sloper.Core.Measurements,
  Sloper.Core.BodyForm, Sloper.Core.DrapeScene, Sloper.Document.DrapeDocument, Sloper.Core.Mesher, Sloper.Core.DrapeWrap;

type
  TTestGeometry3 = class(TOSTestCase)
  private
    procedure AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double = DEFAULT_TOLERANCE);
  published
    procedure TestTurnsFollowBlender;
    procedure TestEulerOrderIsXYZ;
    procedure TestEulerRoundTrip;
    procedure TestEulerGimbalLock;
    procedure TestTurnAboutAxis;
  end;

  TTestDrapePlacement = class(TPatternTestCase)
  private
    procedure AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double = DEFAULT_TOLERANCE);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAnchorIsGrainlineMiddle;
    procedure TestAnchorWithoutGrainline;
    procedure TestUprightPieceFacesViewer;
    procedure TestTurnedPiece;
    procedure TestNormal;
    procedure TestMirroredCopyIsMirrorImage;
    procedure TestFoldOpensOut;
    procedure TestMeshPieceOnFold;
    procedure TestFrontCamera;
    procedure TestSideAndTopCameras;
    procedure TestDragFollowsScreen;
    procedure TestPerspectiveShrinksFarPoints;
    procedure TestAlignedPlacementBesideItsPartner;
    procedure TestTurnedPlacementKeepsAnchor;
    procedure TestRoundBodyKeepsFacingOut;
    procedure TestSnappedAngle;
    procedure TestFacingPlacement;
  end;

  TTestBodyForm = class(TOSTestCase)
  private
    function SampleSet: TMeasurementSet;
  published
    procedure TestDefaultFormIsWhole;
    procedure TestTakesMeasurements;
    procedure TestRingsMatchCircumferences;
    procedure TestRingsGoUp;
    procedure TestMeshIsClosedAndFacesOut;
    procedure TestFigureStandsFacingForwards;
    procedure TestHeadIsPlain;
    procedure TestSizeOfATable;
    procedure TestBackLengthPlacesTheWaist;
    procedure TestFigureWithoutArms;
  end;

  // The named zones a placement can go in (issue #202)
  TTestBodyZones = class(TOSTestCase)
  private
    procedure AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double = FINE_TOLERANCE);
  published
    procedure TestZoneNames;
    procedure TestNamedLevels;
    procedure TestTorsoZones;
    procedure TestArmZones;
    procedure TestLegZones;
    procedure TestAroundTurnsAnticlockwise;
    procedure TestClearancePushesOut;
    procedure TestLevelKeptInSpan;
    procedure TestZonesLieOnTheBody;
  end;

  // Curving a piece round a zone's ring (issue #202)
  TTestDrapeWrap = class(TOSTestCase)
  private
    procedure AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double = FINE_TOLERANCE);
    function WaistWrap(Clearance, Spin: double): TZoneWrap;
  published
    procedure TestZonePointStays;
    procedure TestLengthsKept;
    procedure TestHeightUpThePart;
    procedure TestFlatPastHalf;
    procedure TestSpin;
    procedure TestRoundAnArm;
    // A piece drawn wrapped is cut into bands across the wrap: together they
    // cover it once, and only its own edges are drawn, even one that lies
    // on a cut
    procedure TestBandsCoverThePiece;
    procedure TestBandsAfterSpin;
  end;

  // A front and a back joined by a side seam, in a drape file
  TTestDrapeFile = class(TPatternTestCase)
  private
    FDrape: TDrape;
    FSource: TPatternSource;
    FFront, FBack: TPieceObject;
    FSideSeam: TSeamObject;
    function Side(Piece: TPieceObject; const EdgeKey: string): TSeamSide;
    function FrontCopy: TDrapePieceCopy;
    function BackCopy(Copy: integer = 1): TDrapePieceCopy;
    // The extent of a placed copy's outline
    procedure PlacedExtent(const Copy: TDrapePieceCopy; out Low, High: TVec3);
    procedure AssertVecNear3(const Msg: string; const Expected, Actual: TVec3);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSaveAndLoad;
    procedure TestRefusesBadFiles;
    procedure TestUnplacedAndPlace;
    procedure TestRemoveSourceDropsPlacements;
    procedure TestAlignToSeamFlat;
    procedure TestAlignToSeamFolded;
    procedure TestGuessPlacesEverything;
    procedure TestGuessMirrorsPair;
    procedure TestProblems;
    procedure TestZonePlacement;
    procedure TestZoneSaveAndLoad;
    procedure TestZoneFollowsTheGap;
    procedure TestLayerAddsToTheClearance;
    procedure TestLayerSaveAndLoad;
    procedure TestFrozenSaveAndLoad;
    procedure TestStrengthenSaveAndLoad;
    procedure TestZoneProblems;
    procedure TestRefusesBadZones;
    procedure TestPlaceLeavesTheZone;
    // A wrapped copy's outline is curved round the body as the export puts
    // it, and the view draws it in bands, each facing out
    procedure TestWrappedOutline;
    // A piece given a zone in the drape app starts at the zone's named level
    // nearest it, and one moved to another zone keeps what still works there
    procedure TestNearestZoneLevel;
    procedure TestZonePlacementFor;
    procedure TestSceneWrappedInBands;
    procedure TestGuessUsesTheBody;
    procedure TestMissingBodyFile;
    procedure TestSceneBackToFront;
    procedure TestScenePicksPieces;
    procedure TestSceneWrongSide;
    procedure TestAlignableSeams;
    procedure TestSeamLinks;
    procedure TestSceneWithoutBody;
    procedure TestAttachEdges;
    procedure TestAttachedEdgeGone;
  end;

  TTestDrapeDocument = class(TOSTestCase)
  private
    FFolder: string;
    FChanges, FRefusals: integer;
    procedure Change(Sender: TObject);
    procedure Refused(Sender: TObject);
    // The skirt block example pattern, copied into FFolder; its path
    function CopiedPattern: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestUndoAndRedo;
    procedure TestCancelRestores;
    procedure TestSkirtFrontDrawnOverForm;
    // The guess hangs the skirt block from the waist: its front on the
    // centre front, its backs a pair either side of the centre back
    procedure TestGuessHangsSkirtFromWaist;
    // The guess puts the bodice block from the shoulders to the waist, the
    // front, its neckline deeper, in front, though the back is larger
    procedure TestGuessPutsBodiceAboveWaist;
    // A circle skirt hangs as a cone, not round a ring, so the guess leaves
    // it flat
    procedure TestGuessLeavesCircleSkirtFlat;
    // A change over the file's limits is taken back, and said why
    procedure TestChangeOverALimitRefused;
    procedure TestNewEmptyStartsClean;
    procedure TestSaveAndOpen;
    // Saved in another folder, it still finds its pattern and its body's
    // measurements, and so do its earlier steps
    procedure TestSaveInAnotherFolder;
    procedure TestOpenFailureSaysWhy;
    // A changed pattern is read again once it reads the same twice running
    procedure TestWatchWaitsForAStableFile;
    procedure TestChangesAndRefusalsAreTold;
  end;

implementation

uses
  Classes, Math, FileUtil, Sloper.Core.FileLimits, Sloper.Core.JSON, Sloper.Core.Formula;

function PolylineLength3(const Points: TVec3Array): double;
var
  Index: integer;
begin
  Result := 0;
  for Index := 0 to High(Points) do
    Result := Result + Distance3(Points[Index], Points[(Index + 1) mod Length(Points)]);
end;

const
  // Arbitrary turns that test every axis
  SAMPLE_TURNS: array[0..4, 0..2] of double = ((0, 0, 0), (30, 0, 0), (10, 20, 30), (-75, 40, 160), (170, -60, -100));

  { TTestGeometry3 }

procedure TTestGeometry3.AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double);
begin
  if not PointsNear3(Expected, Actual, Tolerance) then
    Fail(Format('%s: expected (%.4f, %.4f, %.4f) but was (%.4f, %.4f, %.4f)', [Msg, Expected.X, Expected.Y, Expected.Z, Actual.X,
      Actual.Y, Actual.Z]));
end;

procedure TTestGeometry3.TestTurnsFollowBlender;
begin
  // Anticlockwise looking down each axis: right-handed
  AssertVecNear('Z turns X to Y', Vec3(0, 1, 0), Mat3TurnZ(90).Apply(Vec3(1, 0, 0)));
  AssertVecNear('X turns Y to Z', Vec3(0, 0, 1), Mat3TurnX(90).Apply(Vec3(0, 1, 0)));
  AssertVecNear('Y turns Z to X', Vec3(1, 0, 0), Mat3TurnY(90).Apply(Vec3(0, 0, 1)));
end;

procedure TTestGeometry3.TestEulerOrderIsXYZ;
var
  Turned: TVec3;
begin
  // X first: Y goes to Z, then Z about Y goes to X, then Z leaves X alone
  Turned := EulerToMat3(Vec3(90, 90, 0)).Apply(Vec3(0, 1, 0));
  AssertVecNear('X then Y', Vec3(1, 0, 0), Turned);
  Turned := EulerToMat3(Vec3(90, 0, 90)).Apply(Vec3(0, 1, 0));
  AssertVecNear('X then Z', Vec3(0, 0, 1), Turned);
  Turned := EulerToMat3(Vec3(0, 90, 90)).Apply(Vec3(0, 0, 1));
  AssertVecNear('Y then Z', Vec3(0, 1, 0), Turned);
end;

procedure TTestGeometry3.TestEulerRoundTrip;
var
  Index, Row, Col: integer;
  Angles, Back: TVec3;
  Original, Again: TMat3;
begin
  for Index := 0 to High(SAMPLE_TURNS) do
  begin
    Angles := Vec3(SAMPLE_TURNS[Index, 0], SAMPLE_TURNS[Index, 1], SAMPLE_TURNS[Index, 2]);
    Original := EulerToMat3(Angles);
    Back := Mat3ToEuler(Original);
    Again := EulerToMat3(Back);
    for Row := 0 to 2 do
      for Col := 0 to 2 do
        AssertNear(Format('turn %d at %d,%d', [Index, Row, Col]), Original.M[Row, Col], Again.M[Row, Col], EXACT_TOLERANCE);
    if Abs(Angles.Y) < 90 then
      AssertVecNear(Format('angles %d', [Index]), Angles, Back, FINE_TOLERANCE);
  end;
end;

procedure TTestGeometry3.TestEulerGimbalLock;
var
  Original, Again: TMat3;
  Row, Col: integer;
begin
  Original := EulerToMat3(Vec3(25, 90, 40));
  Again := EulerToMat3(Mat3ToEuler(Original));
  for Row := 0 to 2 do
    for Col := 0 to 2 do
      AssertNear(Format('at %d,%d', [Row, Col]), Original.M[Row, Col], Again.M[Row, Col], EXACT_TOLERANCE);
end;

procedure TTestGeometry3.TestTurnAboutAxis;
var
  Index: integer;
  Turn, Expected: TMat3;
  Row, Col: integer;
begin
  for Index := -2 to 2 do
  begin
    Turn := Mat3TurnAbout(Vec3(0, 0, 5), Index * 40);
    Expected := Mat3TurnZ(Index * 40);
    for Row := 0 to 2 do
      for Col := 0 to 2 do
        AssertNear('about Z', Expected.M[Row, Col], Turn.M[Row, Col], 1e-12);
  end;
  AssertVecNear('about the diagonal, a third turn', Vec3(0, 1, 0), Mat3TurnAbout(Vec3(1, 1, 1), 120).Apply(Vec3(1, 0, 0)), EXACT_TOLERANCE);
  AssertVecNear('no axis', Vec3(1, 2, 3), Mat3TurnAbout(Vec3(0, 0, 0), 30).Apply(Vec3(1, 2, 3)));
end;

{ TTestDrapePlacement }

procedure TTestDrapePlacement.TestTurnedPlacementKeepsAnchor;
var
  Placement, Turned: TDrapePlacement;
begin
  Placement := UprightPlacement(Vec3(100, -200, 900));
  Turned := TurnedPlacement(Placement, Vec3(0, 0, 1), 90);
  AssertVecNear('anchor stays', Placement.Position, Turned.Position);
  AssertVecNear('faces the body''s left', Vec3(1, 0, 0), PlacedNormal(Turned), EXACT_TOLERANCE);
  // Turning about the view's right tips it back
  Turned := TurnedPlacement(Placement, Vec3(1, 0, 0), 30);
  AssertNear('tipped', 30, Turned.Rotation.X, EXACT_TOLERANCE);
end;

procedure TTestDrapePlacement.TestRoundBodyKeepsFacingOut;
var
  Placement, Moved: TDrapePlacement;
begin
  Placement := UprightPlacement(Vec3(0, -200, 900));
  Moved := RoundBodyPlacement(Placement, 90);
  AssertVecNear('to the body''s left', Vec3(200, 0, 900), Moved.Position, EXACT_TOLERANCE);
  AssertVecNear('facing out', Vec3(1, 0, 0), PlacedNormal(Moved), EXACT_TOLERANCE);
  Moved := RoundBodyPlacement(Placement, 180);
  AssertVecNear('behind', Vec3(0, 200, 900), Moved.Position, EXACT_TOLERANCE);
  AssertVecNear('facing the back', Vec3(0, 1, 0), PlacedNormal(Moved), EXACT_TOLERANCE);
end;

// Issue #202: a piece placed facing a direction, its top up, turned in its
// own plane
procedure TTestDrapePlacement.TestFacingPlacement;
var
  Placement: TDrapePlacement;
  Turn: TMat3;
begin
  Placement := FacingPlacement(Vec3(1, 2, 3), Vec3(0, -1, 0), Vec3(0, 0, 1), 0);
  AssertVecNear('facing the front is unturned', Vec3(0, 0, 0), Placement.Rotation, FINE_TOLERANCE);
  AssertVecNear('at the position', Vec3(1, 2, 3), Placement.Position, EXACT_TOLERANCE);
  Placement := FacingPlacement(Vec3(0, 0, 0), Vec3(1, 0, 0), Vec3(0, 0, 1), 0);
  AssertVecNear('facing the body''s left', Vec3(1, 0, 0), PlacedNormal(Placement), FINE_TOLERANCE);
  AssertVecNear('top up', Vec3(0, 0, 1), PlacementMatrix(Placement).Apply(Vec3(0, 0, 1)), FINE_TOLERANCE);
  // Seen from the front, a quarter turn anticlockwise takes its right (+X) up
  Turn := PlacementMatrix(FacingPlacement(Vec3(0, 0, 0), Vec3(0, -1, 0), Vec3(0, 0, 1), 90));
  AssertVecNear('spun', Vec3(0, 0, 1), Turn.Apply(Vec3(1, 0, 0)), FINE_TOLERANCE);
  AssertVecNear('still facing the front', Vec3(0, -1, 0), Turn.Apply(Vec3(0, -1, 0)), FINE_TOLERANCE);
  // Up an arm that leans out: the top follows it
  Placement := FacingPlacement(Vec3(0, 0, 0), Vec3(0, -1, 0), ArmDirection(1) * -1, 0);
  AssertVecNear('top up the arm', ArmDirection(1) * -1, PlacementMatrix(Placement).Apply(Vec3(0, 0, 1)), FINE_TOLERANCE);
end;

procedure TTestDrapePlacement.TestSnappedAngle;
begin
  AssertNear('down', 30, SnappedAngle(37, 15));
  AssertNear('up', 45, SnappedAngle(38, 15));
  AssertNear('negative', -15, SnappedAngle(-16, 15));
  AssertNear('no step', 37, SnappedAngle(37, 0));
end;

procedure TTestDrapePlacement.SetUp;
begin
  inherited SetUp;
end;

procedure TTestDrapePlacement.TearDown;
begin
  inherited TearDown;
end;

procedure TTestDrapePlacement.AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double);
begin
  if not PointsNear3(Expected, Actual, Tolerance) then
    Fail(Format('%s: expected (%.4f, %.4f, %.4f) but was (%.4f, %.4f, %.4f)', [Msg, Expected.X, Expected.Y, Expected.Z, Actual.X,
      Actual.Y, Actual.Z]));
end;

procedure TTestDrapePlacement.TestAnchorIsGrainlineMiddle;
var
  Piece: TPieceObject;
begin
  // The default grainline runs up through the middle of the extent
  Piece := AddShape('Front', [0, 100, 100, 0], [0, 0, 300, 300]);
  AssertPointsNear('anchor', Piece.Grainline.PointAt(0.5), PieceAnchor(Piece));
  AssertNear('anchor x', 50, PieceAnchor(Piece).X, FINE_TOLERANCE);
end;

procedure TTestDrapePlacement.TestAnchorWithoutGrainline;
var
  Piece: TPieceObject;
begin
  Piece := AddShape('Front', [0, 120, 120, 0], [10, 10, 50, 90]);
  Piece.SetGrainKind(gkNone);
  FPattern.Evaluate;
  AssertPointsNear('extent middle', Vec2(60, 50), PieceAnchor(Piece));
end;

procedure TTestDrapePlacement.TestUprightPieceFacesViewer;
var
  Placement: TDrapePlacement;
  Anchor: TVec2;
begin
  Anchor := Vec2(50, 100);
  Placement := UprightPlacement(Vec3(0, -200, 1200));
  AssertVecNear('anchor', Vec3(0, -200, 1200), PlacePoint(Anchor, Anchor, False, Placement));
  // Right on the canvas is X; down on the canvas is down
  AssertVecNear('right and down', Vec3(10, -200, 1180), PlacePoint(Vec2(60, 120), Anchor, False, Placement));
  AssertVecNear('mirrored', Vec3(-10, -200, 1180), PlacePoint(Vec2(60, 120), Anchor, True, Placement));
end;

procedure TTestDrapePlacement.TestTurnedPiece;
var
  Placement: TDrapePlacement;
  Points: TVec3Array;
begin
  // A quarter turn about Z puts the piece on the body's left, facing out
  Placement.Position := Vec3(200, 0, 1000);
  Placement.Rotation := Vec3(0, 0, 90);
  Points := PlacePoints([Vec2(0, 0), Vec2(10, 0), Vec2(0, 10)], Vec2(0, 0), False, Placement);
  AssertVecNear('anchor', Vec3(200, 0, 1000), Points[0]);
  AssertVecNear('across goes back', Vec3(200, 10, 1000), Points[1]);
  AssertVecNear('down stays down', Vec3(200, 0, 990), Points[2]);
  AssertVecNear('faces out', Vec3(1, 0, 0), PlacedNormal(Placement));
end;

procedure TTestDrapePlacement.TestNormal;
var
  Placement: TDrapePlacement;
begin
  Placement := UprightPlacement(Vec3(0, 0, 0));
  AssertVecNear('front faces viewer', Vec3(0, -1, 0), PlacedNormal(Placement));
  Placement.Rotation := Vec3(0, 0, 180);
  AssertVecNear('back faces away', Vec3(0, 1, 0), PlacedNormal(Placement));
end;

procedure TTestDrapePlacement.TestMirroredCopyIsMirrorImage;
var
  Placement, Other: TDrapePlacement;
  Index: integer;
  Anchor, Point: TVec2;
  Original, Copied: TVec3;
begin
  Anchor := Vec2(40, 60);
  Point := Vec2(95, -30);
  for Index := 0 to High(SAMPLE_TURNS) do
  begin
    Placement.Position := Vec3(120, -80, 900);
    Placement.Rotation := Vec3(SAMPLE_TURNS[Index, 0], SAMPLE_TURNS[Index, 1], SAMPLE_TURNS[Index, 2]);
    Other := MirroredPlacement(Placement);
    Original := PlacePoint(Point, Anchor, False, Placement);
    Copied := PlacePoint(Point, Anchor, True, Other);
    AssertVecNear(Format('turn %d', [Index]), Vec3(-Original.X, Original.Y, Original.Z), Copied, FINE_TOLERANCE);
  end;
end;

procedure TTestDrapePlacement.TestFoldOpensOut;
var
  Piece: TPieceObject;
  Whole: TVec2Array;
  Point: TVec2;
begin
  Piece := AddShape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Piece, EdgeBetween(Piece, Vec2(0, 0), Vec2(0, 200))));
  FPattern.Evaluate;
  Whole := PlacedSeamLine(Piece);
  AssertEquals('points', 6, Length(Whole));
  AssertNear('area doubles', 2 * Abs(SignedArea(Piece.Outline)), Abs(SignedArea(Whole)), FINE_TOLERANCE);
  for Point in Whole do
    AssertTrue('within the opened extent', (Point.X >= -100 - 1e-6) and (Point.X <= 100 + 1e-6));
  // Not on a fold: the seam line as it is
  FPattern.SetFoldEdge(Piece, '');
  FPattern.Evaluate;
  AssertEquals('unfolded', Length(Piece.Outline), Length(PlacedSeamLine(Piece)));
end;

procedure TTestDrapePlacement.TestMeshPieceOnFold;
var
  Piece: TPieceObject;
  Mesh: TFlatMesh;
begin
  Piece := AddShape('Front', [0, 100, 100, 0], [0, 0, 200, 200]);
  AssertNear('flat', Abs(SignedArea(Piece.Outline)), MeshArea(MeshPiece(Piece)), FINE_TOLERANCE);
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(Piece, EdgeBetween(Piece, Vec2(0, 0), Vec2(0, 200))));
  FPattern.Evaluate;
  Mesh := MeshPiece(Piece);
  AssertNear('opened out', 2 * Abs(SignedArea(Piece.Outline)), MeshArea(Mesh), FINE_TOLERANCE);
  AssertTrue('inner points', Length(Mesh.Points) > Mesh.BoundaryCount);
end;

procedure TTestDrapePlacement.TestFrontCamera;
var
  Camera: TDrapeCamera;
  Screen: TVec2;
  Depth, Nearer: double;
begin
  Camera := DefaultDrapeCamera;
  Camera.Target := Vec3(0, 0, 1000);
  Camera.Scale := 2;
  AssertTrue('visible', Camera.Project(Vec3(10, 0, 1020), Screen, Depth));
  AssertPointsNear('left of the body is right on screen, up is up', Vec2(20, -40), Screen);
  Camera.Project(Vec3(0, -100, 1000), Screen, Nearer);
  AssertTrue('front is nearer', Nearer < Depth);
end;

procedure TTestDrapePlacement.TestSideAndTopCameras;
var
  Camera: TDrapeCamera;
  Screen: TVec2;
  Depth: double;
begin
  Camera := DefaultDrapeCamera;
  Camera.Target := Vec3(0, 0, 0);
  Camera.Scale := 1;
  // From the body's left side its front is on the left of the screen
  Camera := CameraForView(Camera, tvLeft);
  Camera.Project(Vec3(0, -50, 0), Screen, Depth);
  AssertPointsNear('left view', Vec2(-50, 0), Screen);
  Camera := CameraForView(Camera, tvBack);
  Camera.Project(Vec3(30, 0, 0), Screen, Depth);
  AssertPointsNear('back view', Vec2(-30, 0), Screen);
  // From above the front is at the bottom of the screen
  Camera := CameraForView(Camera, tvTop);
  Camera.Project(Vec3(0, -50, 0), Screen, Depth);
  AssertPointsNear('top view', Vec2(0, 50), Screen);
  Camera.Project(Vec3(0, 0, 100), Screen, Depth);
  AssertTrue('top is nearest from above', Depth < 0);
end;

procedure TTestDrapePlacement.TestDragFollowsScreen;
var
  Camera: TDrapeCamera;
  Moved: TVec3;
  Screen, Before: TVec2;
  Depth: double;
begin
  Camera := DefaultDrapeCamera;
  Camera := CameraForView(Camera, tvThreeQuarter);
  Camera.Project(Vec3(40, -30, 900), Before, Depth);
  Moved := Vec3(40, -30, 900) + Camera.ScreenToWorld(Vec2(25, -12));
  Camera.Project(Moved, Screen, Depth);
  AssertPointsNear('follows the pointer', Before + Vec2(25, -12), Screen, FINE_TOLERANCE);
end;

procedure TTestDrapePlacement.TestPerspectiveShrinksFarPoints;
var
  Camera: TDrapeCamera;
  Near, Far: TVec2;
  Depth: double;
begin
  Camera := DefaultDrapeCamera;
  Camera.Perspective := True;
  Camera.Project(Camera.Target + Vec3(100, -200, 0), Near, Depth);
  Camera.Project(Camera.Target + Vec3(100, 200, 0), Far, Depth);
  AssertTrue('far is smaller', Abs(Far.X) < Abs(Near.X));
  AssertFalse('behind the camera', Camera.Project(Camera.Target - Camera.Forward * (Camera.Distance + 1), Near, Depth));
end;

procedure TTestDrapePlacement.TestAlignedPlacementBesideItsPartner;
var
  Partner, Placement: TDrapePlacement;
  Anchor: TVec2;
begin
  // A 100 mm square upright at the origin; its right edge, top to bottom
  Anchor := Vec2(50, 50);
  Partner := UprightPlacement(Vec3(0, 0, 0));
  // Another square's left edge, top to bottom, goes beside it, 20 mm across
  Placement := AlignedPlacement(PlacePoint(Vec2(100, 0), Anchor, False, Partner), PlacePoint(Vec2(100, 100), Anchor, False, Partner),
    Vec3(0, 0, 0), PlacedNormal(Partner), Vec2(0, 0), Vec2(0, 100), Anchor, Anchor, False, 20, False);
  AssertVecNear('beside', Vec3(120, 0, 0), Placement.Position, FINE_TOLERANCE);
  AssertVecNear('not turned', Vec3(0, 0, 0), Placement.Rotation, FINE_TOLERANCE);
  // Folded over, it lies on its partner, facing the other way, 20 mm off it
  Placement := AlignedPlacement(PlacePoint(Vec2(100, 0), Anchor, False, Partner), PlacePoint(Vec2(100, 100), Anchor, False, Partner),
    Vec3(0, 0, 0), PlacedNormal(Partner), Vec2(0, 0), Vec2(0, 100), Anchor, Anchor, False, 20, True);
  AssertVecNear('over it', Vec3(0, 20, 0), Placement.Position, FINE_TOLERANCE);
  AssertVecNear('faces back', Vec3(0, 1, 0), PlacedNormal(Placement), FINE_TOLERANCE);
end;

{ TTestBodyForm }

function TTestBodyForm.SampleSet: TMeasurementSet;
begin
  Result := TMeasurementSet.Create;
  Result.Add('height', 1700);
  Result.Add('bust_circumference', 920);
  Result.Add('waist_circumference', 740);
  Result.Add('hip_circumference', 1000);
  Result.Add('height_waist', 1060);
  Result.Add('neck_circumference', 370);
end;

// A set with the back length but no heights, as a bodice block's often has,
// puts the waist that far below the neck
procedure TTestBodyForm.TestBackLengthPlacesTheWaist;
var
  BodySet: TMeasurementSet;
  Measures: TBodyMeasures;
begin
  BodySet := TMeasurementSet.Create;
  try
    BodySet.Add('height', 1700);
    BodySet.Add('neck_back_to_waist', 410);
    Measures := BodyMeasuresFrom(BodySet);
    AssertNear('the neck by its share', 1700 * 0.845, Measures.NeckHeight);
    AssertNear('the waist below it', 1700 * 0.845 - 410, Measures.WaistHeight);
    BodySet.Add('height_back_neck', 1450);
    AssertNear('below the measured neck', 1040, BodyMeasuresFrom(BodySet).WaistHeight);
    BodySet.Add('height_waist', 1060);
    Measures := BodyMeasuresFrom(BodySet);
    AssertNear('both measured: the waist as measured', 1060, Measures.WaistHeight);
    AssertNear('and the neck', 1450, Measures.NeckHeight);
  finally
    FreeAndNil(BodySet);
  end;
  BodySet := SampleSet;
  try
    BodySet.Add('neck_back_to_waist', 420);
    AssertNear('the neck above the measured waist', 1480, BodyMeasuresFrom(BodySet).NeckHeight);
  finally
    FreeAndNil(BodySet);
  end;
end;

procedure TTestBodyForm.TestDefaultFormIsWhole;
var
  Measures: TBodyMeasures;
begin
  Measures := DefaultBodyMeasures;
  AssertTrue('height', Measures.Height > 0);
  AssertTrue('all estimated', Length(Measures.Estimated) > 10);
  AssertTrue('waist below bust', Measures.WaistHeight < Measures.BustHeight);
  AssertTrue('mesh', Length(BuildBodyForm(Measures).Triangles) > 0);
end;

procedure TTestBodyForm.TestTakesMeasurements;
var
  BodySet: TMeasurementSet;
  Measures: TBodyMeasures;
  Key: string;
begin
  BodySet := SampleSet;
  try
    Measures := BodyMeasuresFrom(BodySet);
  finally
    FreeAndNil(BodySet);
  end;
  AssertNear('bust', 920, Measures.BustCircumference);
  AssertNear('waist height', 1060, Measures.WaistHeight);
  // Missing ones are shares of the given height
  AssertNear('hip height', 1700 * 0.52, Measures.HipHeight);
  for Key in Measures.Estimated do
    AssertTrue('not estimated: ' + Key, (Key <> 'height') and (Key <> 'bust_circumference'));
  AssertTrue('hip height estimated', Pos('height_hip', string.Join(',', Measures.Estimated)) > 0);
end;

procedure TTestBodyForm.TestRingsMatchCircumferences;
var
  BodySet: TMeasurementSet;
  Measures: TBodyMeasures;
  Ring: TBodyRing;
  Found: integer;
begin
  BodySet := SampleSet;
  try
    Measures := BodyMeasuresFrom(BodySet);
  finally
    FreeAndNil(BodySet);
  end;
  Found := 0;
  for Ring in TorsoRings(Measures) do
  begin
    if SameValue(Ring.Height, Measures.WaistHeight) then
    begin
      AssertNear('waist', 740, PolylineLength3(RingPoints(Ring)), FINE_TOLERANCE);
      Inc(Found);
    end;
    if SameValue(Ring.Height, Measures.BustHeight) then
    begin
      AssertNear('bust', 920, PolylineLength3(RingPoints(Ring)), FINE_TOLERANCE);
      Inc(Found);
    end;
    if SameValue(Ring.Height, Measures.HipHeight) then
    begin
      AssertNear('hip', 1000, PolylineLength3(RingPoints(Ring)), FINE_TOLERANCE);
      Inc(Found);
    end;
  end;
  AssertEquals('rings found', 3, Found);
end;

procedure TTestBodyForm.TestRingsGoUp;
var
  Measures: TBodyMeasures;
  Rings: TBodyRingArray;
  Index: integer;
begin
  Measures := DefaultBodyMeasures;
  // Heights out of order cannot fold the torso
  Measures.WaistHeight := Measures.BustHeight + 50;
  Rings := TorsoRings(Measures);
  for Index := 1 to High(Rings) do
    AssertTrue(Format('ring %d above the one below', [Index]), Rings[Index].Height > Rings[Index - 1].Height);
end;

procedure TTestBodyForm.TestMeshIsClosedAndFacesOut;
var
  Mesh: TBodyMesh;
  Edges: TStringList;
  Triangle: TBodyTriangle;

  procedure AddEdge(From, Onto: integer);
  begin
    // Each edge is used once each way in a closed, consistently turned mesh
    AssertTrue(Format('edge %d-%d used once', [From, Onto]), Edges.IndexOf(Format('%d-%d', [From, Onto])) < 0);
    Edges.Add(Format('%d-%d', [From, Onto]));
  end;

var
  Edge: string;
  Ends: TStringArray;
begin
  Mesh := BuildBodyForm(DefaultBodyMeasures);
  Edges := TStringList.Create;
  try
    Edges.Sorted := True;
    for Triangle in Mesh.Triangles do
    begin
      AddEdge(Triangle.First, Triangle.Second);
      AddEdge(Triangle.Second, Triangle.Third);
      AddEdge(Triangle.Third, Triangle.First);
    end;
    for Edge in Edges do
    begin
      Ends := Edge.Split(['-']);
      AssertTrue('edge ' + Edge + ' has its twin', Edges.IndexOf(Ends[1] + '-' + Ends[0]) >= 0);
    end;
  finally
    FreeAndNil(Edges);
  end;
  AssertTrue('faces out', MeshVolume(Mesh) > 0);
end;

procedure TTestBodyForm.TestFigureStandsFacingForwards;
const
  // The crown is the top of an ellipsoid drawn with rings, a little under it
  CROWN_TOLERANCE = 10;
var
  Measures: TBodyMeasures;
  Mesh: TBodyMesh;
  Point, Low, High: TVec3;
begin
  Measures := DefaultBodyMeasures;
  Mesh := BuildBodyForm(Measures);
  Low := Mesh.Vertices[0];
  High := Low;
  for Point in Mesh.Vertices do
  begin
    Low := Vec3(Min(Low.X, Point.X), Min(Low.Y, Point.Y), Min(Low.Z, Point.Z));
    High := Vec3(Max(High.X, Point.X), Max(High.Y, Point.Y), Max(High.Z, Point.Z));
  end;
  AssertNear('on the floor', 0, Low.Z, FINE_TOLERANCE);
  AssertNear('as tall as the height', Measures.Height, High.Z, CROWN_TOLERANCE);
  AssertTrue('no higher', High.Z <= Measures.Height + 1e-6);
  AssertTrue('feet point forwards, past the torso', Low.Y < -BodyFrontDepth(Measures) - Measures.FootLength / 4);
  AssertTrue('arms out past the shoulders', High.X > Measures.ShoulderWidth / 2 + Measures.ArmLength * Sin(DegToRad(ARM_ANGLE)) / 2);
  AssertNear('left and right alike', -Low.X, High.X, FINE_TOLERANCE);
  AssertTrue('arms hang out and down', (ArmDirection(1).X > 0) and (ArmDirection(1).Z < 0) and (ArmDirection(-1).X < 0));
end;

// A full skirt does not catch on the arms: without them the figure is no wider
// than its shoulders, bust or hips
procedure TTestBodyForm.TestFigureWithoutArms;
var
  Measures: TBodyMeasures;
  Whole, Bare: TBodyMesh;
  Point: TVec3;
  Widest: double;
begin
  Measures := DefaultBodyMeasures;
  Whole := BuildBodyForm(Measures);
  Bare := BuildBodyForm(Measures, False);
  AssertTrue('fewer points', Length(Bare.Vertices) < Length(Whole.Vertices));
  Widest := 0;
  for Point in Bare.Vertices do
    Widest := Max(Widest, Abs(Point.X));
  AssertTrue('no wider than the shoulders, bust or hips', Widest <= Max(Measures.ShoulderWidth / 2,
    Max(Measures.BustCircumference, Measures.HipCircumference) / 4) + 1e-6);
  AssertTrue('still closed', MeshVolume(Bare) > 0);
  AssertTrue('smaller', MeshVolume(Bare) < MeshVolume(Whole));
end;

// Issue #70: no nose, as the feet show which way the figure faces; the head
// reaches as far forwards as backwards
procedure TTestBodyForm.TestHeadIsPlain;
var
  Measures: TBodyMeasures;
  Point: TVec3;
  Front, Back: double;
begin
  Measures := DefaultBodyMeasures;
  Front := 0;
  Back := 0;
  for Point in BuildBodyForm(Measures).Vertices do
    if Point.Z > Measures.Height - Measures.HeadLength * 0.75 then
    begin
      Front := Min(Front, Point.Y);
      Back := Max(Back, Point.Y);
    end;
  AssertNear('as deep in front as behind', Back, -Front, FINE_TOLERANCE);
end;

procedure TTestBodyForm.TestSizeOfATable;
var
  Table: TMeasurementSet;
  Measures: TBodyMeasures;
  Err: string;
begin
  Table := TMeasurementSet.Create;
  try
    AssertTrue(Err, Table.LoadFromText('{"format": "measurements", "version": 1, "units": "mm", "name": "Sizes", "notes": "",' +
      ' "sizes": ["36", "38"], "measurements": [{"key": "waist_circumference", "values": [700, 740]}]}', Err));
    Measures := BodyMeasuresFrom(Table, 1);
    AssertNear('second size', 740, Measures.WaistCircumference);
    Measures := BodyMeasuresFrom(Table, 0);
    AssertNear('first size', 700, Measures.WaistCircumference);
  finally
    FreeAndNil(Table);
  end;
end;

{ TTestBodyZones }

procedure TTestBodyZones.AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double);
begin
  if not PointsNear3(Expected, Actual, Tolerance) then
    Fail(Format('%s: expected (%.4f, %.4f, %.4f) but was (%.4f, %.4f, %.4f)', [Msg, Expected.X, Expected.Y, Expected.Z, Actual.X,
      Actual.Y, Actual.Z]));
end;

procedure TTestBodyZones.TestZoneNames;
var
  Zone, Found: TBodyZone;
begin
  for Zone in TBodyZone do
  begin
    AssertTrue(BODY_ZONE_NAMES[Zone], BodyZoneOf(UpperCase(BODY_ZONE_NAMES[Zone]), Found));
    AssertTrue(BODY_ZONE_NAMES[Zone] + ' found', Zone = Found);
  end;
  AssertFalse('not a zone', BodyZoneOf('torso', Found));
  AssertTrue('arm', ZoneOnArm(bzArmRightBack));
  AssertFalse('leg', ZoneOnArm(bzLegRightBack));
end;

// Every name a zone offers gives a level; the torso's are heights, a limb's
// distances down it
procedure TTestBodyZones.TestNamedLevels;
var
  Measures: TBodyMeasures;
  Zone: TBodyZone;
  Name: string;
  Level: double;
begin
  Measures := DefaultBodyMeasures;
  for Zone in TBodyZone do
    for Name in ZoneLevelNames(Zone) do
      AssertTrue(BODY_ZONE_NAMES[Zone] + ' ' + Name, ZoneNamedLevel(Measures, Zone, Name, Level));
  AssertEquals('torso names', 8, Length(ZoneLevelNames(bzTorsoBack)));
  AssertTrue('waist', ZoneNamedLevel(Measures, bzTorsoFront, 'Waist', Level));
  AssertNear('waist height', Measures.WaistHeight, Level, EXACT_TOLERANCE);
  AssertTrue('bust', ZoneNamedLevel(Measures, bzTorsoLeft, 'bust', Level));
  AssertNear('bust height', Measures.BustHeight, Level, EXACT_TOLERANCE);
  AssertTrue('knee', ZoneNamedLevel(Measures, bzLegLeftFront, 'knee', Level));
  AssertNear('knee below the crotch', Measures.CrotchHeight - Measures.KneeHeight, Level, EXACT_TOLERANCE);
  AssertTrue('wrist', ZoneNamedLevel(Measures, bzArmRightFront, 'wrist', Level));
  AssertNear('the arm''s length', Measures.ArmLength, Level, EXACT_TOLERANCE);
  AssertTrue('elbow', ZoneNamedLevel(Measures, bzArmLeftBack, 'elbow', Level));
  AssertNear('shoulder to elbow', Measures.ShoulderToElbow, Level, EXACT_TOLERANCE);
  AssertFalse('no waist on a leg', ZoneNamedLevel(Measures, bzLegLeftFront, 'waist', Level));
  AssertFalse('no knee on the torso', ZoneNamedLevel(Measures, bzTorsoFront, 'knee', Level));
end;

procedure TTestBodyZones.TestTorsoZones;
var
  Measures: TBodyMeasures;
  Waist: double;
  Front, Back, Left, Right: TZonePoint;
begin
  Measures := DefaultBodyMeasures;
  Waist := Measures.WaistHeight;
  Front := ZonePoint(Measures, bzTorsoFront, Waist, 0, 0);
  Back := ZonePoint(Measures, bzTorsoBack, Waist, 0, 0);
  Left := ZonePoint(Measures, bzTorsoLeft, Waist, 0, 0);
  Right := ZonePoint(Measures, bzTorsoRight, Waist, 0, 0);
  AssertVecNear('centre', Vec3(0, 0, Waist), Front.Ring.Centre);
  AssertNear('waist ring', Measures.WaistCircumference, RingPerimeter(Front.Ring.HalfAcross, Front.Ring.HalfDepth), FINE_TOLERANCE);
  AssertVecNear('front faces -Y', Vec3(0, -Front.Ring.HalfDepth, Waist), Front.Surface);
  AssertVecNear('back', Vec3(0, Front.Ring.HalfDepth, Waist), Back.Surface);
  AssertVecNear('the body''s left is +X', Vec3(Front.Ring.HalfAcross, 0, Waist), Left.Surface);
  AssertVecNear('right', Vec3(-Front.Ring.HalfAcross, 0, Waist), Right.Surface);
  AssertVecNear('front normal', Vec3(0, -1, 0), Front.Normal, EXACT_TOLERANCE);
  AssertVecNear('left normal', Vec3(1, 0, 0), Left.Normal, EXACT_TOLERANCE);
  AssertVecNear('up', Vec3(0, 0, 1), Back.Up, EXACT_TOLERANCE);
end;

procedure TTestBodyZones.TestArmZones;
var
  Measures: TBodyMeasures;
  Elbow: double;
  Side: integer;
  Front, Back: TZonePoint;
const
  FRONTS: array[-1..1] of TBodyZone = (bzArmRightFront, bzTorsoFront, bzArmLeftFront);
  BACKS: array[-1..1] of TBodyZone = (bzArmRightBack, bzTorsoBack, bzArmLeftBack);
  SIDES: array[0..1] of integer = (-1, 1);
begin
  Measures := DefaultBodyMeasures;
  Elbow := Measures.ShoulderToElbow;
  for Side in SIDES do
  begin
    Front := ZonePoint(Measures, FRONTS[Side], Elbow, 0, 0);
    Back := ZonePoint(Measures, BACKS[Side], Elbow, 0, 0);
    AssertTrue('on its side', Side * Front.Ring.Centre.X > Measures.ShoulderWidth / 4);
    AssertNear('elbow ring', Measures.ElbowCircumference, RingPerimeter(Front.Ring.HalfAcross, Front.Ring.HalfDepth), FINE_TOLERANCE);
    AssertVecNear('up the arm', ArmDirection(Side) * -1, Front.Up, EXACT_TOLERANCE);
    AssertVecNear('front faces -Y', Vec3(0, -1, 0), Front.Normal, EXACT_TOLERANCE);
    AssertVecNear('back faces +Y', Vec3(0, 1, 0), Back.Normal, EXACT_TOLERANCE);
    AssertNear('square to the arm', 0, Dot3(Front.Ring.AcrossWay, ArmDirection(Side)), EXACT_TOLERANCE);
    AssertTrue('across towards the body''s left, as the torso''s', Front.Ring.AcrossWay.X > 0);
    AssertNear('elbow along the arm', Elbow, Distance3(ZonePoint(Measures, FRONTS[Side], 0, 0, 0).Ring.Centre, Front.Ring.Centre),
      FINE_TOLERANCE);
  end;
end;

procedure TTestBodyZones.TestLegZones;
var
  Measures: TBodyMeasures;
  Knee: double;
  Left, Right: TZonePoint;
begin
  Measures := DefaultBodyMeasures;
  AssertTrue('knee', ZoneNamedLevel(Measures, bzLegLeftFront, 'knee', Knee));
  Left := ZonePoint(Measures, bzLegLeftFront, Knee, 0, 0);
  Right := ZonePoint(Measures, bzLegRightBack, Knee, 0, 0);
  AssertNear('at the knee', Measures.KneeHeight, Left.Ring.Centre.Z, FINE_TOLERANCE);
  AssertNear('knee ring', Measures.KneeCircumference, RingPerimeter(Left.Ring.HalfAcross, Left.Ring.HalfDepth), FINE_TOLERANCE);
  AssertTrue('left leg on +X', Left.Ring.Centre.X > 0);
  AssertNear('legs mirrored', -Left.Ring.Centre.X, Right.Ring.Centre.X, EXACT_TOLERANCE);
  AssertVecNear('front', Left.Ring.Centre + Vec3(0, -Left.Ring.HalfDepth, 0), Left.Surface);
  AssertVecNear('back', Right.Ring.Centre + Vec3(0, Right.Ring.HalfDepth, 0), Right.Surface);
  AssertVecNear('up', Vec3(0, 0, 1), Left.Up, EXACT_TOLERANCE);
end;

// Seen from above, from the front a quarter turn anticlockwise reaches the
// body's left side, and back the other way its right
procedure TTestBodyZones.TestAroundTurnsAnticlockwise;
var
  Measures: TBodyMeasures;
  Level: double;
begin
  Measures := DefaultBodyMeasures;
  Level := Measures.HipHeight;
  AssertVecNear('to the left', ZonePoint(Measures, bzTorsoLeft, Level, 0, 0).Surface,
    ZonePoint(Measures, bzTorsoFront, Level, 90, 0).Surface);
  AssertVecNear('to the right', ZonePoint(Measures, bzTorsoRight, Level, 0, 0).Surface,
    ZonePoint(Measures, bzTorsoFront, Level, -90, 0).Surface);
  AssertVecNear('round to the back', ZonePoint(Measures, bzTorsoBack, Level, 0, 0).Surface,
    ZonePoint(Measures, bzTorsoFront, Level, 180, 0).Surface);
  AssertNear('angle', -45, ZonePoint(Measures, bzTorsoFront, Level, 45, 0).Angle, EXACT_TOLERANCE);
end;

// The clearance goes out square to the ring, even between its axes
procedure TTestBodyZones.TestClearancePushesOut;
var
  Measures: TBodyMeasures;
  Point: TZonePoint;
  Local: TVec3;
begin
  Measures := DefaultBodyMeasures;
  Point := ZonePoint(Measures, bzTorsoFront, Measures.BustHeight, 30, 20);
  AssertNear('20 mm out', 20, Distance3(Point.Surface, Point.Position), FINE_TOLERANCE);
  AssertNear('unit normal', 1, Point.Normal.Length, EXACT_TOLERANCE);
  AssertNear('level', 0, Point.Normal.Z, EXACT_TOLERANCE);
  // Square to the ellipse: along the gradient of (x/a)^2 + (y/b)^2
  Local := Point.Surface - Point.Ring.Centre;
  AssertNear('square to the ring', 0, Cross3(Point.Normal, Vec3(Local.X / Sqr(Point.Ring.HalfAcross), Local.Y / Sqr(Point.Ring.HalfDepth), 0)).Length,
    FINE_TOLERANCE);
  AssertNear('on the ellipse', 1, Sqr(Local.X / Point.Ring.HalfAcross) + Sqr(Local.Y / Point.Ring.HalfDepth), FINE_TOLERANCE);
end;

procedure TTestBodyZones.TestLevelKeptInSpan;
var
  Measures: TBodyMeasures;
  First, Last: double;
begin
  Measures := DefaultBodyMeasures;
  ZoneSpan(Measures, bzLegRightFront, First, Last);
  AssertNear('a leg starts at the crotch', 0, First, EXACT_TOLERANCE);
  AssertNear('and ends at the ankle', Measures.CrotchHeight - Measures.AnkleHeight, Last, FINE_TOLERANCE);
  AssertVecNear('below the ankle', ZonePoint(Measures, bzLegRightFront, Last, 0, 0).Surface,
    ZonePoint(Measures, bzLegRightFront, Last + 500, 0, 0).Surface);
  ZoneSpan(Measures, bzArmLeftFront, First, Last);
  AssertNear('an arm ends at the wrist', Measures.ArmLength, Last, FINE_TOLERANCE);
  ZoneSpan(Measures, bzTorsoFront, First, Last);
  AssertVecNear('above the neck', ZonePoint(Measures, bzTorsoFront, Last, 0, 0).Surface,
    ZonePoint(Measures, bzTorsoFront, Last + 500, 0, 0).Surface);
end;

// Each zone's centre at each of its named levels is a point of the body's
// mesh, so zones match the body that is drawn and draped on
procedure TTestBodyZones.TestZonesLieOnTheBody;
var
  Measures: TBodyMeasures;
  Mesh: TBodyMesh;
  Zone: TBodyZone;
  Name: string;
  Level, Nearest: double;
  Point: TZonePoint;
  Vertex: TVec3;
begin
  Measures := DefaultBodyMeasures;
  Mesh := BuildBodyForm(Measures);
  for Zone in TBodyZone do
    for Name in ZoneLevelNames(Zone) do
    begin
      AssertTrue(Name, ZoneNamedLevel(Measures, Zone, Name, Level));
      Point := ZonePoint(Measures, Zone, Level, 0, 0);
      Nearest := MaxDouble;
      for Vertex in Mesh.Vertices do
        Nearest := Min(Nearest, Distance3(Vertex, Point.Surface));
      AssertNear(BODY_ZONE_NAMES[Zone] + ' at ' + Name, 0, Nearest, FINE_TOLERANCE);
    end;
end;

{ TTestDrapeWrap }

procedure TTestDrapeWrap.AssertVecNear(const Msg: string; const Expected, Actual: TVec3; Tolerance: double);
begin
  if not PointsNear3(Expected, Actual, Tolerance) then
    Fail(Format('%s: expected (%.4f, %.4f, %.4f) but was (%.4f, %.4f, %.4f)', [Msg, Expected.X, Expected.Y, Expected.Z, Actual.X,
      Actual.Y, Actual.Z]));
end;

function TTestDrapeWrap.WaistWrap(Clearance, Spin: double): TZoneWrap;
var
  Measures: TBodyMeasures;
begin
  Measures := DefaultBodyMeasures;
  Result := ZoneWrap(ZonePoint(Measures, bzTorsoFront, Measures.WaistHeight, 0, Clearance), Clearance, Spin);
end;

procedure TTestDrapeWrap.TestZonePointStays;
var
  Wrap: TZoneWrap;
begin
  Wrap := WaistWrap(20, 0);
  AssertVecNear('the zone point', Wrap.Point.Position, WrapPoint(Wrap, Vec3(0, 0, 0)));
  AssertVecNear('turned or not', Wrap.Point.Position, WrapPoint(WaistWrap(20, 30), Vec3(0, 0, 0)));
end;

// Points a step apart across the piece stay a step apart round the ring,
// and as far round it in all as across the piece
procedure TTestDrapeWrap.TestLengthsKept;
const
  STEP = 2;
var
  Wrap: TZoneWrap;
  Across: integer;
  Total: double;
begin
  Wrap := WaistWrap(20, 0);
  Total := 0;
  for Across := -150 to 149 do
    Total := Total + Distance3(WrapPoint(Wrap, Vec3(Across * STEP, 0, 0)), WrapPoint(Wrap, Vec3((Across + 1) * STEP, 0, 0)));
  AssertNear('600 mm round', 600, Total, 0.01);
  AssertTrue('round the body: the ends come back', WrapPoint(Wrap, Vec3(300, 0, 0)).Y > Wrap.Point.Position.Y + 50);
  AssertTrue('to the body''s left', WrapPoint(Wrap, Vec3(100, 0, 0)).X > 0);
end;

procedure TTestDrapeWrap.TestHeightUpThePart;
var
  Wrap: TZoneWrap;
begin
  Wrap := WaistWrap(20, 0);
  AssertVecNear('straight up', WrapPoint(Wrap, Vec3(80, 0, 0)) + Vec3(0, 0, 120), WrapPoint(Wrap, Vec3(80, 0, 120)));
end;

// Past a quarter of the ring either way the piece goes on flat, along the
// tangent
procedure TTestDrapeWrap.TestFlatPastHalf;
var
  Wrap: TZoneWrap;
  Quarter: double;
  Side: integer;
  Edge, Further, Furthest: TVec3;
const
  SIDES: array[0..1] of integer = (-1, 1);
begin
  Wrap := WaistWrap(20, 0);
  Quarter := Wrap.Perimeter / 4;
  for Side in SIDES do
  begin
    Edge := WrapPoint(Wrap, Vec3(Side * Quarter, 0, 0));
    Further := WrapPoint(Wrap, Vec3(Side * (Quarter + 50), 0, 0));
    Furthest := WrapPoint(Wrap, Vec3(Side * (Quarter + 100), 0, 0));
    AssertNear('50 on', 50, Distance3(Edge, Further), FINE_TOLERANCE);
    AssertVecNear('in a straight line', Further - Edge, Furthest - Further, 1e-6);
    AssertTrue('going backwards, not round', Further.Y > Edge.Y);
  end;
end;

procedure TTestDrapeWrap.TestSpin;
begin
  // A quarter turn anticlockwise takes the piece's right up
  AssertVecNear('right goes up', WrapPoint(WaistWrap(20, 0), Vec3(0, 0, 40)), WrapPoint(WaistWrap(20, 90), Vec3(40, 0, 0)));
end;

procedure TTestDrapeWrap.TestRoundAnArm;
var
  Measures: TBodyMeasures;
  Point: TZonePoint;
  Wrap: TZoneWrap;
begin
  Measures := DefaultBodyMeasures;
  Point := ZonePoint(Measures, bzArmRightFront, Measures.ShoulderToElbow, 0, 10);
  Wrap := ZoneWrap(Point, 10, 0);
  AssertVecNear('up the arm', WrapPoint(Wrap, Vec3(0, 0, 0)) + ArmDirection(-1) * -50, WrapPoint(Wrap, Vec3(0, 0, 50)));
  AssertNear('round the arm, square to it', 0, Dot3(WrapPoint(Wrap, Vec3(30, 0, 0)) - Point.Ring.Centre, ArmDirection(-1)), 1e-6);
end;

procedure TTestDrapeWrap.TestBandsCoverThePiece;
const
  // A U, 60 wide and 50 high, its sides on the cuts every 20 across
  SHAPE: array[0..7] of array[0..1] of double = ((0, 0), (60, 0), (60, 50), (40, 50), (40, 20), (20, 20), (20, 50), (0, 50));
  Width = 20;
var
  Polygon: TVec2Array;
  Band: TWrapBand;
  Bands: TWrapBandArray;
  Index: integer;
  Area, Drawn, Perimeter: double;
  Point: TVec2;
begin
  Polygon := nil;
  for Index := 0 to High(SHAPE) do
    Insert(Vec2(SHAPE[Index][0], SHAPE[Index][1]), Polygon, Length(Polygon));
  Perimeter := 0;
  for Index := 0 to High(Polygon) do
    Perimeter := Perimeter + Distance(Polygon[Index], Polygon[(Index + 1) mod Length(Polygon)]);
  Bands := WrapBands(Polygon, 0, Width);
  AssertEquals('three bands', 3, Length(Bands));
  Area := 0;
  Drawn := 0;
  for Band in Bands do
  begin
    AssertEquals('an edge each', Length(Band.Points), Length(Band.Outline));
    Area := Area + Abs(SignedArea(Band.Points));
    for Point in Band.Points do
      AssertTrue('within its band', (Point.X >= Floor(Band.Points[0].X / Width) * Width - FINE_TOLERANCE) and
        (Point.X <= Band.Points[0].X + Width + FINE_TOLERANCE));
    for Index := 0 to High(Band.Points) do
      if Band.Outline[Index] then
        Drawn := Drawn + Distance(Band.Points[Index], Band.Points[(Index + 1) mod Length(Band.Points)]);
  end;
  AssertNear('covered once', Abs(SignedArea(Polygon)), Area, FINE_TOLERANCE);
  AssertNear('the outline drawn, and no cut', Perimeter, Drawn, FINE_TOLERANCE);
end;

procedure TTestDrapeWrap.TestBandsAfterSpin;
var
  Band: TWrapBand;
  Bands: TWrapBandArray;
begin
  // Turned a quarter, the piece's height goes round the body
  Bands := WrapBands([Vec2(-10, 0), Vec2(10, 0), Vec2(10, 100), Vec2(-10, 100)], 90, 20);
  AssertEquals('across its height', 5, Length(Bands));
  for Band in Bands do
    AssertNear('a band 20 high', 20 * 20, Abs(SignedArea(Band.Points)), FINE_TOLERANCE);
end;

{ TTestDrapeFile }

procedure TTestDrapeFile.SetUp;
begin
  FDrape := TDrape.Create;
  FSource := FDrape.AddSource('dress.sloper', '', '');
  inherited SetUp;
  FSource.Pattern := FPattern;
  // Clockwise, as drafted: the side seam runs down both edges
  FFront := AddShape('Front', [0, 120, 120, 0], [0, 0, 200, 200]);
  FBack := AddShape('Back', [200, 300, 300, 200], [0, 0, 200, 200]);
  FSideSeam := FPattern.AddSeam('Side', Side(FFront, EdgeBetween(FFront, Vec2(120, 0), Vec2(120, 200))),
    Side(FBack, EdgeBetween(FBack, Vec2(200, 0), Vec2(200, 200))));
  AssertNotNull(FPattern.LastError, FSideSeam);
  FPattern.Evaluate;
end;

procedure TTestDrapeFile.TearDown;
begin
  // The source owns the pattern
  FPattern := nil;
  inherited TearDown;
  FreeAndNil(FDrape);
end;

function TTestDrapeFile.Side(Piece: TPieceObject; const EdgeKey: string): TSeamSide;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].PieceKey := Piece.Key;
  Result[0].EdgeKey := EdgeKey;
end;

function TTestDrapeFile.FrontCopy: TDrapePieceCopy;
begin
  Result := DrapePieceCopy(FSource.Id, FFront.Key, 1);
end;

function TTestDrapeFile.BackCopy(Copy: integer): TDrapePieceCopy;
begin
  Result := DrapePieceCopy(FSource.Id, FBack.Key, Copy);
end;

procedure TTestDrapeFile.PlacedExtent(const Copy: TDrapePieceCopy; out Low, High: TVec3);
var
  Points: TVec3Array;
  Point: TVec3;
begin
  AssertTrue('placed', FDrape.PlacedOutline(Copy, Points));
  Low := Points[0];
  High := Points[0];
  for Point in Points do
  begin
    Low := Vec3(Min(Low.X, Point.X), Min(Low.Y, Point.Y), Min(Low.Z, Point.Z));
    High := Vec3(Max(High.X, Point.X), Max(High.Y, Point.Y), Max(High.Z, Point.Z));
  end;
end;

procedure TTestDrapeFile.AssertVecNear3(const Msg: string; const Expected, Actual: TVec3);
begin
  if not PointsNear3(Expected, Actual, FINE_TOLERANCE) then
    Fail(Format('%s: expected (%.4f, %.4f, %.4f) but was (%.4f, %.4f, %.4f)', [Msg, Expected.X, Expected.Y, Expected.Z, Actual.X,
      Actual.Y, Actual.Z]));
end;

// An edge is attached to the body by its key, the fold left out, and let go
procedure TTestDrapeFile.TestAttachEdges;
var
  Top, Fold: string;
begin
  Top := EdgeBetween(FFront, Vec2(0, 0), Vec2(120, 0));
  Fold := EdgeBetween(FFront, Vec2(0, 0), Vec2(0, 200));
  AssertEquals('every edge', 4, Length(FDrape.AttachableEdges(FrontCopy)));
  AssertTrue(FPattern.LastError, FPattern.SetFoldEdge(FFront, Fold));
  FPattern.Evaluate;
  AssertEquals('not the fold', 3, Length(FDrape.AttachableEdges(FrontCopy)));
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, 0, 0)));
  FDrape.SetAttached(0, Top, True);
  FDrape.SetAttached(0, Top, True);
  AssertEquals('once', 1, Length(FDrape.Items[0].Attached));
  AssertTrue('attached', FDrape.IsAttached(0, Top));
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(100, 0, 0)));
  AssertTrue('kept as it moves', FDrape.IsAttached(0, Top));
  FDrape.SetAttached(0, Top, False);
  AssertFalse('let go', FDrape.IsAttached(0, Top));
  AssertFalse('no such item', FDrape.IsAttached(5, Top));
end;

procedure TTestDrapeFile.TestAttachedEdgeGone;
var
  Problem: TDrapeProblem;
  Found: integer;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, 0, 0)));
  FDrape.Place(BackCopy, UprightPlacement(Vec3(300, 0, 0)));
  FDrape.SetAttached(0, '9999', True);
  Found := 0;
  for Problem in FDrape.Problems do
    if Problem.Text = Format(rsDrapeAttachedGone, ['dress.sloper', 'Front', '9999']) then
    begin
      Inc(Found);
      AssertEquals('on the front', 0, Problem.Item);
    end;
  AssertEquals('listed', 1, Found);
end;

procedure TTestDrapeFile.TestSaveAndLoad;
var
  Loaded: TDrape;
  Placement: TDrapePlacement;
  Text, Err: string;
begin
  FDrape.Name := 'Dress';
  FDrape.Body.Size := '38';
  FDrape.Gap := 15;
  Placement.Position := Vec3(10.5, -170, 1100);
  Placement.Rotation := Vec3(5, -10, 90);
  FDrape.Place(BackCopy, Placement);
  FDrape.Body.NoArms := True;
  FDrape.SetAttached(0, EdgeBetween(FBack, Vec2(200, 0), Vec2(300, 0)), True);
  Text := FDrape.SaveToText;
  Loaded := TDrape.Create;
  try
    AssertTrue(Err, Loaded.LoadFromText(Text, Err));
    AssertTrue('without arms', Loaded.Body.NoArms);
    AssertEquals('attached', 1, Length(Loaded.Items[0].Attached));
    AssertTrue('the top', Loaded.IsAttached(0, EdgeBetween(FBack, Vec2(200, 0), Vec2(300, 0))));
    AssertEquals('name', 'Dress', Loaded.Name);
    AssertEquals('sources', 1, Loaded.Sources.Count);
    AssertEquals('pattern', 'dress.sloper', Loaded.Sources[0].PatternFile);
    AssertEquals('size', '38', Loaded.Body.Size);
    AssertTrue('body', Loaded.Body.Kind = bkMeasurements);
    AssertNear('gap', 15, Loaded.Gap);
    AssertEquals('placements', 1, Length(Loaded.Items));
    AssertEquals('piece', FBack.Key, Loaded.Items[0].Piece.PieceKey);
    AssertEquals('copy', 1, Loaded.Items[0].Piece.Copy);
    AssertNear('position', 10.5, Loaded.Items[0].Placement.Position.X);
    AssertNear('rotation', 90, Loaded.Items[0].Placement.Rotation.Z);
    AssertEquals('the same again', Text, Loaded.SaveToText);
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestDrapeFile.TestRefusesBadFiles;

  procedure Refused(const Msg, Text, Expected: string);
  var
    Loaded: TDrape;
    Err: string;
  begin
    Loaded := TDrape.Create;
    try
      AssertFalse(Msg, Loaded.LoadFromText(Text, Err));
      AssertEquals(Msg, Expected, Err);
      AssertEquals(Msg + ' cleared', 0, Loaded.Sources.Count);
    finally
      FreeAndNil(Loaded);
    end;
  end;

const
  HEAD = '{"format": "drape", "version": 1, "sources": [{"id": 1, "pattern": "a"}], ';
begin
  Refused('format', '{"format": "layout", "version": 1, "sources": []}', rsDrapeWrongFormat);
  Refused('sources', '{"format": "drape", "version": 1}', rsPatternSourcesList);
  Refused('body', HEAD + '"body": {"kind": "statue"}}', rsDrapeBadBody);
  Refused('gap', HEAD + '"gap": -1}', Format(rsDrapeBadGap, [DRAPE_MAX_NUMBER]));
  Refused('frozen', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], "rotation": [0, 0, 0], ' +
    '"frozen": 1}]}', Format(rsDrapeBadFrozen, [1]));
  Refused('strengthen below 1', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], ' +
    '"rotation": [0, 0, 0], "strengthen": 0.5}]}', Format(rsDrapeBadStrengthen, [1, DRAPE_MAX_STRENGTHEN]));
  Refused('strengthen too much', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], ' +
    '"rotation": [0, 0, 0], "strengthen": 11}]}', Format(rsDrapeBadStrengthen, [1, DRAPE_MAX_STRENGTHEN]));
  Refused('strengthen a word', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], ' +
    '"rotation": [0, 0, 0], "strengthen": "stiff"}]}', Format(rsDrapeBadStrengthen, [1, DRAPE_MAX_STRENGTHEN]));
  Refused('layer gap', HEAD + '"layerGap": -1}', Format(rsDrapeBadLayerGap, [DRAPE_MAX_NUMBER]));
  Refused('negative layer', HEAD + '"placements": [{"source": 1, "piece": 3, "zone": "torso_front", "level": "#waist", ' +
    '"layer": -1}]}', Format(rsDrapeBadLayer, [1, DRAPE_MAX_LAYER]));
  Refused('layer too far out', HEAD + '"placements": [{"source": 1, "piece": 3, "zone": "torso_front", "level": "#waist", ' +
    '"layer": 21}]}', Format(rsDrapeBadLayer, [1, DRAPE_MAX_LAYER]));
  Refused('layer a fraction', HEAD + '"placements": [{"source": 1, "piece": 3, "zone": "torso_front", "level": "#waist", ' +
    '"layer": 1.5}]}', Format(rsDrapeBadLayer, [1, DRAPE_MAX_LAYER]));
  Refused('position', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0], "rotation": [0, 0, 0]}]}',
    Format(rsDrapeBadPlacement, [1]));
  Refused('source', HEAD + '"placements": [{"source": 2, "piece": 3, "position": [0, 0, 0], "rotation": [0, 0, 0]}]}',
    Format(rsDrapeUnknownSource, [1, 2]));
  Refused('repeated', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], "rotation": [0, 0, 0]}, ' +
    '{"source": 1, "piece": 3, "copy": 1, "position": [1, 0, 0], "rotation": [0, 0, 0]}]}', Format(rsDrapeRepeatedPlacement, [2]));
  Refused('attached', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], "rotation": [0, 0, 0], ' +
    '"attached": ["waist"]}]}', Format(rsDrapeBadAttached, [1]));
  Refused('arms', HEAD + '"body": {"kind": "measurements", "arms": "no"}}', rsDrapeBadBody);
  // Numbers so large the placement maths would overflow
  Refused('huge gap', HEAD + '"gap": 1e300}', Format(rsDrapeBadGap, [DRAPE_MAX_NUMBER]));
  Refused('huge layer gap', HEAD + '"layerGap": 1e300}', Format(rsDrapeBadLayerGap, [DRAPE_MAX_NUMBER]));
  Refused('huge position', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [1e300, 0, 0], ' +
    '"rotation": [0, 0, 0]}]}', Format(rsDrapeBadPlacement, [1]));
  Refused('huge rotation', HEAD + '"placements": [{"source": 1, "piece": 3, "position": [0, 0, 0], ' +
    '"rotation": [0, 1e300, 0]}]}', Format(rsDrapeBadPlacement, [1]));
  Refused('huge around', HEAD + '"placements": [{"source": 1, "piece": 3, "zone": "torso_front", "level": "#waist", ' +
    '"around": 1e300}]}', Format(rsDrapeBadZone, [1]));
  Refused('huge spin', HEAD + '"placements": [{"source": 1, "piece": 3, "zone": "torso_front", "level": "#waist", ' +
    '"spin": -1e300}]}', Format(rsDrapeBadZone, [1]));
  Refused('huge clearance', HEAD + '"placements": [{"source": 1, "piece": 3, "zone": "torso_front", "level": "#waist", ' +
    '"clearance": 1e300}]}', Format(rsDrapeBadZone, [1]));
end;

procedure TTestDrapeFile.TestUnplacedAndPlace;
begin
  AssertEquals('all unplaced', 2, Length(FDrape.Unplaced));
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, 0, 0)));
  AssertEquals('one left', 1, Length(FDrape.Unplaced));
  AssertEquals('index', 0, FDrape.IndexOf(FrontCopy));
  // Placing again moves it
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(5, 0, 0)));
  AssertEquals('still one item', 1, Length(FDrape.Items));
  AssertNear('moved', 5, FDrape.Items[0].Placement.Position.X);
  FDrape.Unplace(FrontCopy);
  AssertEquals('unplaced again', 2, Length(FDrape.Unplaced));
end;

procedure TTestDrapeFile.TestRemoveSourceDropsPlacements;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, 0, 0)));
  FDrape.RemoveSource(FSource);
  FSource := nil;
  AssertEquals('placements gone', 0, Length(FDrape.Items));
  AssertEquals('source gone', 0, FDrape.Sources.Count);
end;

procedure TTestDrapeFile.TestAlignToSeamFlat;
var
  Placement: TDrapePlacement;
  FrontLow, FrontHigh, BackLow, BackHigh: TVec3;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -170, 1100)));
  AssertTrue('aligned', FDrape.AlignToSeam(BackCopy, FSideSeam, False, Placement));
  FDrape.Place(BackCopy, Placement);
  PlacedExtent(FrontCopy, FrontLow, FrontHigh);
  PlacedExtent(BackCopy, BackLow, BackHigh);
  AssertNear('beside, the gap across', FrontHigh.X + FDrape.Gap, BackLow.X, FINE_TOLERANCE);
  AssertNear('same plane', FrontLow.Y, BackLow.Y, FINE_TOLERANCE);
  AssertNear('flat', BackLow.Y, BackHigh.Y, FINE_TOLERANCE);
  AssertNear('tops level', FrontHigh.Z, BackHigh.Z, FINE_TOLERANCE);
  AssertVecNear3('same facing', Vec3(0, -1, 0), PlacedNormal(Placement));
end;

procedure TTestDrapeFile.TestAlignToSeamFolded;
var
  Placement: TDrapePlacement;
  FrontLow, FrontHigh, BackLow, BackHigh: TVec3;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -170, 1100)));
  AssertTrue('aligned', FDrape.AlignToSeam(BackCopy, FSideSeam, True, Placement));
  FDrape.Place(BackCopy, Placement);
  PlacedExtent(FrontCopy, FrontLow, FrontHigh);
  PlacedExtent(BackCopy, BackLow, BackHigh);
  AssertNear('folded back over', FrontHigh.X, BackHigh.X, FINE_TOLERANCE);
  AssertNear('behind, the gap away', FrontLow.Y + FDrape.Gap, BackLow.Y, FINE_TOLERANCE);
  AssertVecNear3('faces back', Vec3(0, 1, 0), PlacedNormal(Placement));
end;

procedure TTestDrapeFile.TestGuessPlacesEverything;
var
  FrontLow, FrontHigh, BackLow, BackHigh: TVec3;
begin
  // With no body the pieces stay in the strip, flat
  FDrape.Body.Kind := bkNone;
  AssertEquals('placed', 2, FDrape.GuessPlacements);
  AssertFalse('flat', FDrape.Items[0].InZone);
  AssertEquals('none left', 0, Length(FDrape.Unplaced));
  // The front is the larger piece, so it goes first, in front of the body
  PlacedExtent(FrontCopy, FrontLow, FrontHigh);
  PlacedExtent(BackCopy, BackLow, BackHigh);
  AssertNear('front centred', 0, (FrontLow.X + FrontHigh.X) / 2, FINE_TOLERANCE);
  AssertTrue('in front of the body', FrontLow.Y < 0);
  AssertNear('back sewn beside it', FrontHigh.X + FDrape.Gap, BackLow.X, FINE_TOLERANCE);
  AssertEquals('nothing more to guess', 0, FDrape.GuessPlacements);
end;

procedure TTestDrapeFile.TestGuessMirrorsPair;
var
  Low, High, OtherLow, OtherHigh: TVec3;
begin
  AssertTrue(FPattern.LastError, FPattern.SetCut(FBack, 2, True));
  FPattern.Evaluate;
  AssertEquals('placed', 3, FDrape.GuessPlacements);
  PlacedExtent(BackCopy(1), Low, High);
  PlacedExtent(BackCopy(2), OtherLow, OtherHigh);
  AssertNear('mirror image', -High.X, OtherLow.X, FINE_TOLERANCE);
  AssertNear('mirror image far side', -Low.X, OtherHigh.X, FINE_TOLERANCE);
end;

// Issue #202: a piece in a zone goes on the body there, facing out, and
// follows the level's formula
procedure TTestDrapeFile.TestZonePlacement;
var
  Measures: TBodyMeasures;
  Expected: TZonePoint;
  Zone: TDrapeZonePlacement;
  Level: double;
  Err: string;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#Waist'));
  AssertTrue('in the zone', FDrape.Items[0].InZone);
  FDrape.BodyMeasures(Measures);
  Expected := ZonePoint(Measures, bzTorsoFront, Measures.WaistHeight, 0, DEFAULT_DRAPE_GAP);
  AssertVecNear3('at the waist, the gap out', Expected.Position, FDrape.Items[0].Placement.Position);
  AssertVecNear3('facing out', Vec3(0, -1, 0), PlacedNormal(FDrape.Items[0].Placement));
  Zone := ZonePlacementAt(bzTorsoLeft, '#waist - 100');
  Zone.Clearance := 35;
  Zone.HasClearance := True;
  Zone.Wrap := False;
  FDrape.PlaceInZone(FrontCopy, Zone);
  AssertEquals('moved, not added', 1, Length(FDrape.Items));
  AssertTrue('level', FDrape.ZoneLevel(FDrape.Items[0].Zone, Level, Err));
  AssertNear('100 below the waist', Measures.WaistHeight - 100, Level, FINE_TOLERANCE);
  Expected := ZonePoint(Measures, bzTorsoLeft, Measures.WaistHeight - 100, 0, 35);
  AssertVecNear3('on the left side', Expected.Position, FDrape.Items[0].Placement.Position);
  AssertVecNear3('facing the left', Vec3(1, 0, 0), PlacedNormal(FDrape.Items[0].Placement));
  AssertNear('35 out', 35, Distance3(Expected.Surface, FDrape.Items[0].Placement.Position), FINE_TOLERANCE);
  Zone := ZonePlacementAt(bzLegRightBack, '#knee');
  Zone.Spin := 45;
  FDrape.PlaceInZone(BackCopy, Zone);
  AssertTrue('a leg''s level', FDrape.ZoneLevel(Zone, Level, Err));
  AssertNear('down the leg', Measures.KneeHeight, FDrape.Items[1].Placement.Position.Z, FINE_TOLERANCE);
  AssertVecNear3('facing the back', Vec3(0, 1, 0), PlacedNormal(FDrape.Items[1].Placement));
  AssertFalse('no knee on the torso', FDrape.ZoneLevel(ZonePlacementAt(bzTorsoFront, '#knee'), Level, Err));
  AssertEquals(Format(rsFormulaUnknownVariable, ['knee']), Err);
end;

procedure TTestDrapeFile.TestZoneSaveAndLoad;
var
  Loaded: TDrape;
  Zone: TDrapeZonePlacement;
  Text, Err: string;
begin
  Zone := ZonePlacementAt(bzArmLeftFront, '#elbow + 20');
  Zone.Around := 15;
  Zone.Spin := -30;
  Zone.Clearance := 12;
  Zone.HasClearance := True;
  Zone.Wrap := False;
  FDrape.PlaceInZone(FrontCopy, Zone);
  FDrape.PlaceInZone(BackCopy, ZonePlacementAt(bzTorsoBack, '#bust'));
  Text := FDrape.SaveToText;
  AssertTrue('no position for a zone', Pos('"position"', Text) = 0);
  AssertEquals('defaults left out', 2, Length(Text.Split(['"around"'])));
  AssertEquals('wrap left out', 2, Length(Text.Split(['"wrap"'])));
  Loaded := TDrape.Create;
  try
    AssertTrue(Err, Loaded.LoadFromText(Text, Err));
    AssertTrue('in a zone', Loaded.Items[0].InZone);
    AssertTrue('the arm', Loaded.Items[0].Zone.Zone = bzArmLeftFront);
    AssertEquals('#elbow + 20', Loaded.Items[0].Zone.Level);
    AssertNear('around', 15, Loaded.Items[0].Zone.Around, EXACT_TOLERANCE);
    AssertNear('spin', -30, Loaded.Items[0].Zone.Spin, EXACT_TOLERANCE);
    AssertTrue('clearance', Loaded.Items[0].Zone.HasClearance);
    AssertNear('clearance', 12, Loaded.Items[0].Zone.Clearance, EXACT_TOLERANCE);
    AssertFalse('flat', Loaded.Items[0].Zone.Wrap);
    AssertFalse('the gap', Loaded.Items[1].Zone.HasClearance);
    AssertTrue('wrapped', Loaded.Items[1].Zone.Wrap);
    AssertVecNear3('placed as it was', FDrape.Items[0].Placement.Position, Loaded.Items[0].Placement.Position);
    AssertVecNear3('turned as it was', FDrape.Items[0].Placement.Rotation, Loaded.Items[0].Placement.Rotation);
    AssertEquals('the same text', Text, Loaded.SaveToText);
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestDrapeFile.TestZoneFollowsTheGap;
var
  Before: TVec3;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#hip'));
  Before := FDrape.Items[0].Placement.Position;
  FDrape.Gap := DEFAULT_DRAPE_GAP + 10;
  FDrape.RefreshZones;
  AssertNear('10 further out', -10, FDrape.Items[0].Placement.Position.Y - Before.Y, FINE_TOLERANCE);
end;

// Issue #202: each layer out puts a piece in a zone the layer gap further
// from the body, wrapped round a ring grown as far; a free piece stays put
procedure TTestDrapeFile.TestLayerAddsToTheClearance;
var
  Before, Freed: TVec3;
  Measures: TBodyMeasures;
  Wrap: TZoneWrap;
  Origin: TVec2;
  Clearance: double;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#hip'));
  Before := FDrape.Items[0].Placement.Position;
  FDrape.Items[0].Layer := 2;
  FDrape.RefreshZones;
  Clearance := DEFAULT_DRAPE_GAP + 2 * DEFAULT_LAYER_GAP;
  AssertNear('clearance', Clearance, FDrape.ItemClearance(0), EXACT_TOLERANCE);
  AssertNear('two layers out', -2 * DEFAULT_LAYER_GAP, FDrape.Items[0].Placement.Position.Y - Before.Y, FINE_TOLERANCE);
  FDrape.BodyMeasures(Measures);
  AssertTrue('wrapped', FDrape.ItemWrap(0, Wrap, Origin));
  AssertNear('round a ring grown as far',
    ZoneWrap(ZonePoint(Measures, bzTorsoFront, Measures.HipHeight, 0, Clearance), Clearance, 0).Perimeter, Wrap.Perimeter,
    FINE_TOLERANCE);
  FDrape.LayerGap := 8;
  FDrape.RefreshZones;
  AssertNear('the layer gap', -16, FDrape.Items[0].Placement.Position.Y - Before.Y, FINE_TOLERANCE);
  FDrape.Place(FrontCopy, FDrape.Items[0].Placement);
  Freed := FDrape.Items[0].Placement.Position;
  AssertEquals('kept when freed', 2, FDrape.Items[0].Layer);
  FDrape.LayerGap := 20;
  FDrape.RefreshZones;
  AssertVecNear3('a free piece stays put', Freed, FDrape.Items[0].Placement.Position);
end;

procedure TTestDrapeFile.TestLayerSaveAndLoad;
var
  Loaded: TDrape;
  Text, Err: string;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#waist'));
  FDrape.PlaceInZone(BackCopy, ZonePlacementAt(bzTorsoBack, '#waist'));
  Text := FDrape.SaveToText;
  AssertTrue('layer 0 left out', Pos('"layer"', Text) = 0);
  AssertTrue('the first layer gap left out', Pos('"layerGap"', Text) = 0);
  FDrape.Items[1].Layer := 3;
  FDrape.LayerGap := 7.5;
  Text := FDrape.SaveToText;
  Loaded := TDrape.Create;
  try
    AssertTrue(Err, Loaded.LoadFromText(Text, Err));
    AssertEquals('innermost', 0, Loaded.Items[0].Layer);
    AssertEquals('layer', 3, Loaded.Items[1].Layer);
    AssertNear('layer gap', 7.5, Loaded.LayerGap, EXACT_TOLERANCE);
    AssertEquals('the same text', Text, Loaded.SaveToText);
    Loaded.Clear;
    AssertNear('cleared', DEFAULT_LAYER_GAP, Loaded.LayerGap, EXACT_TOLERANCE);
  finally
    FreeAndNil(Loaded);
  end;
end;

// Issue #202: frozen is kept for a free piece and a piece in a zone, and
// through moving it
procedure TTestDrapeFile.TestFrozenSaveAndLoad;
var
  Loaded: TDrape;
  Text, Err: string;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -200, 1000)));
  FDrape.PlaceInZone(BackCopy, ZonePlacementAt(bzTorsoBack, '#waist'));
  AssertTrue('left out when not frozen', Pos('"frozen"', FDrape.SaveToText) = 0);
  FDrape.Items[0].Frozen := True;
  FDrape.Items[1].Frozen := True;
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -250, 1000)));
  FDrape.PlaceInZone(BackCopy, ZonePlacementAt(bzTorsoBack, '#hip'));
  AssertTrue('kept when moved', FDrape.Items[0].Frozen and FDrape.Items[1].Frozen);
  FDrape.Items[1].Frozen := False;
  Text := FDrape.SaveToText;
  Loaded := TDrape.Create;
  try
    AssertTrue(Err, Loaded.LoadFromText(Text, Err));
    AssertTrue('frozen', Loaded.Items[0].Frozen);
    AssertFalse('not frozen', Loaded.Items[1].Frozen);
    AssertEquals('the same text', Text, Loaded.SaveToText);
  finally
    FreeAndNil(Loaded);
  end;
end;

// Issue #202: a copy is as its fabric at first, and keeps its strengthening
// through moving it
procedure TTestDrapeFile.TestStrengthenSaveAndLoad;
var
  Loaded: TDrape;
  Text, Err: string;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -200, 1000)));
  FDrape.PlaceInZone(BackCopy, ZonePlacementAt(bzTorsoBack, '#waist'));
  AssertNear('as its fabric', DEFAULT_STRENGTHEN, FDrape.Items[0].Strengthen, EXACT_TOLERANCE);
  AssertNear('in a zone too', DEFAULT_STRENGTHEN, FDrape.Items[1].Strengthen, EXACT_TOLERANCE);
  AssertTrue('left out at 1', Pos('"strengthen"', FDrape.SaveToText) = 0);
  FDrape.Items[0].Strengthen := 2.5;
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -250, 1000)));
  AssertNear('kept when moved', 2.5, FDrape.Items[0].Strengthen, EXACT_TOLERANCE);
  Text := FDrape.SaveToText;
  Loaded := TDrape.Create;
  try
    AssertTrue(Err, Loaded.LoadFromText(Text, Err));
    AssertNear('strengthened', 2.5, Loaded.Items[0].Strengthen, EXACT_TOLERANCE);
    AssertNear('as its fabric when left out', DEFAULT_STRENGTHEN, Loaded.Items[1].Strengthen, EXACT_TOLERANCE);
    AssertEquals('the same text', Text, Loaded.SaveToText);
  finally
    FreeAndNil(Loaded);
  end;
end;

procedure TTestDrapeFile.TestZoneProblems;
var
  Problem: TDrapeProblem;
  Texts: string;
  Measures: TBodyMeasures;
  First, Last: double;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#knee'));
  FDrape.PlaceInZone(BackCopy, ZonePlacementAt(bzArmRightBack, '5000'));
  FDrape.Body.NoArms := True;
  Texts := '';
  for Problem in FDrape.Problems do
    Texts := Texts + Problem.Text + LineEnding;
  AssertTrue(Texts, Pos(Format(rsDrapeZoneLevel, ['dress.sloper', 'Front', '#knee', Format(rsFormulaUnknownVariable, ['knee'])]),
    Texts) > 0);
  AssertTrue(Texts, Pos(Format(rsDrapeZoneNoArms, ['dress.sloper', 'Back', 'arm_right_back']), Texts) > 0);
  FDrape.BodyMeasures(Measures);
  ZoneSpan(Measures, bzArmRightBack, First, Last);
  AssertTrue(Texts, Pos(Format(rsDrapeZoneOutside, ['dress.sloper', 'Back', '5000', 'arm_right_back', '0',
    FormatFloat('0', Last)]), Texts) > 0);
  // A level that fails puts the piece halfway along the zone
  ZoneSpan(Measures, bzTorsoFront, First, Last);
  AssertNear('halfway', (First + Last) / 2, FDrape.Items[0].Placement.Position.Z, FINE_TOLERANCE);
  FDrape.Body.Kind := bkNone;
  Texts := '';
  for Problem in FDrape.Problems do
    Texts := Texts + Problem.Text + LineEnding;
  AssertTrue(Texts, Pos(Format(rsDrapeZoneNoBody, ['dress.sloper', 'Front', 'torso_front']), Texts) > 0);
end;

procedure TTestDrapeFile.TestRefusesBadZones;

  procedure Refused(const Msg, Placement: string);
  var
    Loaded: TDrape;
    Err: string;
  begin
    Loaded := TDrape.Create;
    try
      AssertFalse(Msg, Loaded.LoadFromText('{"format": "drape", "version": 1, "sources": [{"id": 1, "pattern": "a"}], ' +
        '"placements": [{"source": 1, "piece": 3, ' + Placement + '}]}', Err));
      AssertEquals(Msg, Format(rsDrapeBadZone, [1]), Err);
    finally
      FreeAndNil(Loaded);
    end;
  end;

begin
  Refused('unknown zone', '"zone": "torso", "level": "#waist"');
  Refused('no level', '"zone": "torso_front"');
  Refused('empty level', '"zone": "torso_front", "level": " "');
  Refused('clearance', '"zone": "torso_front", "level": "#waist", "clearance": -1');
  Refused('around', '"zone": "torso_front", "level": "#waist", "around": "left"');
  Refused('wrap', '"zone": "torso_front", "level": "#waist", "wrap": 1');
end;

procedure TTestDrapeFile.TestPlaceLeavesTheZone;
var
  Placement: TDrapePlacement;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#waist'));
  Placement := FDrape.Items[0].Placement;
  Placement.Position.X := Placement.Position.X + 50;
  FDrape.Place(FrontCopy, Placement);
  AssertFalse('free again', FDrape.Items[0].InZone);
  FDrape.RefreshZones;
  AssertVecNear3('stays where it was put', Placement.Position, FDrape.Items[0].Placement.Position);
end;

procedure TTestDrapeFile.TestProblems;
var
  Problems: TDrapeProblemArray;
begin
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, 0, 0)));
  FDrape.Place(DrapePieceCopy(FSource.Id, '9999', 1), UprightPlacement(Vec3(0, 0, 0)));
  Problems := FDrape.Problems;
  AssertEquals('gone and unplaced', 2, Length(Problems));
  AssertEquals('gone', Format(rsDrapePieceGone, ['dress.sloper', '9999']), Problems[0].Text);
  AssertEquals('gone item', 1, Problems[0].Item);
  AssertEquals('unplaced', Format(rsDrapeUnplaced, ['dress.sloper', 'Back', 1, 1]), Problems[1].Text);
end;

procedure TTestDrapeFile.TestGuessUsesTheBody;
var
  Measures: TBodyMeasures;
  Front, Back: TDrapeItem;
begin
  FSource.Measurements := TMeasurementSet.Create;
  FSource.Measurements.Add('height_waist', 1040);
  AssertEquals('placed', 2, FDrape.GuessPlacements);
  AssertTrue('a body', FDrape.BodyMeasures(Measures));
  // The strip is wrapped round the body: the front centred on its front,
  // the back sewn on round the side
  Front := FDrape.Items[FDrape.IndexOf(FrontCopy)];
  Back := FDrape.Items[FDrape.IndexOf(BackCopy)];
  AssertTrue('front in a zone', Front.InZone);
  AssertTrue('front wrapped', Front.Zone.Wrap);
  AssertTrue('torso front', Front.Zone.Zone = bzTorsoFront);
  AssertNear('front centred', 0, Front.Zone.Around, FINE_TOLERANCE);
  AssertNear('hung straight', 0, Front.Zone.Spin, FINE_TOLERANCE);
  AssertEquals('at a named level', '#', Copy(Front.Zone.Level, 1, 1));
  AssertTrue('back in a zone', Back.InZone);
  AssertTrue('round from the front', Back.Zone.Zone <> bzTorsoFront);
  AssertEquals('one level for both', Front.Zone.Level, Back.Zone.Level);
  FDrape.Body.Kind := bkNone;
  AssertFalse('no body', FDrape.BodyMeasures(Measures));
end;

procedure TTestDrapeFile.TestMissingBodyFile;
var
  Problem: TDrapeProblem;
  Found: boolean;
  Measures: TBodyMeasures;
begin
  FDrape.FileName := ConcatPaths([GetTempDir, 'drape-test.sdrape']);
  FDrape.Body.MeasurementFile := 'no-such-file.slm';
  FDrape.LoadBody;
  Found := False;
  for Problem in FDrape.Problems do
    Found := Found or (Pos('no-such-file.slm', Problem.Text) > 0);
  AssertTrue('said', Found);
  // Still a whole form to place pieces on
  AssertTrue('a body', FDrape.BodyMeasures(Measures));
  AssertTrue('the default form', Measures.Height > 0);
end;

procedure TTestDrapeFile.TestSceneBackToFront;
var
  Faces: TDrapeFaceArray;
  Index, Last: integer;
  Camera: TDrapeCamera;
  Screen: TVec2;
  Depth: double;
begin
  // The flat strip, in front of the form
  FDrape.Body.Kind := bkNone;
  FDrape.GuessPlacements;
  FDrape.Body.Kind := bkMeasurements;
  Faces := BuildDrapeScene(FDrape, DefaultDrapeCamera);
  AssertTrue('body and pieces', Length(Faces) > 2);
  for Index := 1 to High(Faces) do
    AssertTrue('back to front', Faces[Index].Depth <= Faces[Index - 1].Depth);
  // The front hangs in front of the form, so it is drawn over it
  Camera := DefaultDrapeCamera;
  Camera.Project(FDrape.Items[FDrape.IndexOf(FrontCopy)].Placement.Position, Screen, Depth);
  Last := -1;
  for Index := 0 to High(Faces) do
    if PointInPolygon(Screen, Faces[Index].Points) then
      Last := Index;
  AssertTrue('covers something', Last >= 0);
  AssertEquals('the front on top', FDrape.IndexOf(FrontCopy), Faces[Last].Item);
end;

procedure TTestDrapeFile.TestScenePicksPieces;
var
  Camera: TDrapeCamera;
  Screen: TVec2;
  Depth: double;
  Faces: TDrapeFaceArray;
begin
  FDrape.GuessPlacements;
  Camera := DefaultDrapeCamera;
  Faces := BuildDrapeScene(FDrape, Camera);
  Camera.Project(FDrape.Items[FDrape.IndexOf(FrontCopy)].Placement.Position, Screen, Depth);
  AssertEquals('the front', FDrape.IndexOf(FrontCopy), DrapePieceAt(Faces, Screen));
  // Above the pieces there is only the form, which is not picked
  Camera.Project(Vec3(0, 0, DefaultBodyMeasures.ShoulderHeight), Screen, Depth);
  AssertEquals('nothing', -1, DrapePieceAt(Faces, Screen));
end;

procedure TTestDrapeFile.TestAlignableSeams;
begin
  AssertEquals('nothing placed', 0, Length(FDrape.AlignableSeams(BackCopy)));
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -170, 1000)));
  AssertEquals('the side seam', 1, Length(FDrape.AlignableSeams(BackCopy)));
  AssertSame('it', FSideSeam, FDrape.AlignableSeams(BackCopy)[0]);
end;

procedure TTestDrapeFile.TestSeamLinks;
var
  Links: TDrapeSeamLinkArray;
  Link: TDrapeSeamLink;
begin
  AssertEquals('none before placing', 0, Length(FDrape.SeamLinks));
  FDrape.Body.Kind := bkNone;
  FDrape.GuessPlacements;
  Links := FDrape.SeamLinks;
  AssertEquals('start, middle and end', 3, Length(Links));
  // Laid flat beside each other, each side's point is the gap from the other's
  for Link in Links do
    AssertNear('the gap', FDrape.Gap, Distance3(Link.From, Link.Onto), FINE_TOLERANCE);
  AssertNear('middle halfway down', (Links[0].From.Z + Links[2].From.Z) / 2, Links[1].From.Z, FINE_TOLERANCE);
  AssertEquals('on screen', 3, Length(DrapeSceneLines(FDrape, DefaultDrapeCamera)));
end;

procedure TTestDrapeFile.TestSceneWrongSide;
var
  Face: TDrapeFace;
  Faces: TDrapeFaceArray;
begin
  FDrape.Body.Kind := bkNone;
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -200, 1000)));
  for Face in BuildDrapeScene(FDrape, DefaultDrapeCamera) do
    AssertFalse('right side from the front', Face.WrongSide);
  Faces := BuildDrapeScene(FDrape, CameraForView(DefaultDrapeCamera, tvBack));
  AssertEquals('one piece', 1, Length(Faces));
  AssertTrue('wrong side from the back', Faces[0].WrongSide);
end;

procedure TTestDrapeFile.TestWrappedOutline;
var
  Wrapped, Flat: TVec3Array;
  Drafted: TVec2Array;
  Wrap: TZoneWrap;
  Origin: TVec2;
  Index: integer;
  Off: double;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#waist'));
  AssertTrue('wrapped', FDrape.ItemWrap(0, Wrap, Origin));
  AssertTrue(FDrape.PlacedOutline(FrontCopy, Wrapped));
  Drafted := PlacedSeamLine(FFront);
  AssertEquals('every point', Length(Drafted), Length(Wrapped));
  for Index := 0 to High(Drafted) do
    AssertVecNear3('as the export wraps it', WrapPoint(Wrap, PieceFramePoint(Drafted[Index], Origin, False)), Wrapped[Index]);
  // Flat, every point lies in the piece's plane; wrapped, its sides come
  // round the body
  Flat := PlacePoints(Drafted, PieceAnchor(FFront), False, FDrape.Items[0].Placement);
  Off := 0;
  for Index := 0 to High(Wrapped) do
    Off := Max(Off, Abs(Dot3(Wrapped[Index] - Flat[0], PlacedNormal(FDrape.Items[0].Placement))));
  AssertTrue(Format('curved: %.1f mm', [Off]), Off > 5);
end;

procedure TTestDrapeFile.TestNearestZoneLevel;
var
  Measures: TBodyMeasures;
  Level: double;
begin
  FDrape.BodyMeasures(Measures);
  AssertTrue(ZoneNamedLevel(Measures, bzTorsoFront, 'bust', Level));
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -200, Level + 10)));
  AssertEquals('a little above the bust', '#bust', FDrape.NearestZoneLevel(0, bzTorsoFront));
  AssertEquals('the same height at the back', '#bust', FDrape.NearestZoneLevel(0, bzTorsoBack));
  AssertTrue(ZoneNamedLevel(Measures, bzLegLeftFront, 'knee', Level));
  FDrape.Place(FrontCopy, UprightPlacement(ZonePoint(Measures, bzLegLeftFront, Level, 0, 20).Position));
  AssertEquals('by the knee', '#knee', FDrape.NearestZoneLevel(0, bzLegLeftFront));
end;

procedure TTestDrapeFile.TestZonePlacementFor;
var
  Measures: TBodyMeasures;
  Level: double;
  Zone, Moved: TDrapeZonePlacement;
begin
  FDrape.BodyMeasures(Measures);
  AssertTrue(ZoneNamedLevel(Measures, bzTorsoFront, 'waist', Level));
  FDrape.Place(FrontCopy, UprightPlacement(Vec3(0, -200, Level)));
  Zone := FDrape.ZonePlacementFor(0, bzTorsoFront);
  AssertTrue('the zone', Zone.Zone = bzTorsoFront);
  AssertEquals('the nearest level', '#waist', Zone.Level);
  AssertTrue('wrapped', Zone.Wrap);
  AssertFalse('the gap', Zone.HasClearance);
  Zone.Level := '#waist - 50';
  Zone.Around := 30;
  Zone.Spin := 10;
  Zone.Wrap := False;
  FDrape.PlaceInZone(FrontCopy, Zone);
  Moved := FDrape.ZonePlacementFor(0, bzTorsoBack);
  AssertTrue('the back', Moved.Zone = bzTorsoBack);
  AssertEquals('the level works there', '#waist - 50', Moved.Level);
  AssertEquals('round', 30, Moved.Around);
  AssertEquals('spun', 10, Moved.Spin);
  AssertFalse('flat', Moved.Wrap);
  Moved := FDrape.ZonePlacementFor(0, bzArmLeftFront);
  AssertEquals('no waist on an arm', '#', Copy(Moved.Level, 1, 1));
  AssertFalse('nor its formula', Pos('waist', Moved.Level) > 0);
  AssertEquals('the rest kept', 30, Moved.Around);
end;

procedure TTestDrapeFile.TestSceneWrappedInBands;
var
  Face: TDrapeFace;
  Bands, FacingUs: integer;
begin
  FDrape.PlaceInZone(FrontCopy, ZonePlacementAt(bzTorsoFront, '#waist'));
  Bands := 0;
  FacingUs := 0;
  for Face in BuildDrapeScene(FDrape, DefaultDrapeCamera) do
    if Face.Item = 0 then
    begin
      Inc(Bands);
      AssertEquals('which edges are drawn', Length(Face.Points), Length(Face.Edges));
      if not Face.WrongSide then
        Inc(FacingUs);
    end;
  // 120 wide in bands of 20 across, its middle at the zone point
  AssertTrue(Format('in bands: %d', [Bands]), Bands >= 6);
  AssertEquals('the right side out, towards the front', Bands, FacingUs);
  for Face in BuildDrapeScene(FDrape, CameraForView(DefaultDrapeCamera, tvBack)) do
    if Face.Item = 0 then
      AssertTrue('the wrong side from the back', Face.WrongSide);
end;

procedure TTestDrapeFile.TestSceneWithoutBody;
begin
  FDrape.Body.Kind := bkNone;
  AssertEquals('nothing placed, nothing drawn', 0, Length(BuildDrapeScene(FDrape, DefaultDrapeCamera)));
end;

{ TTestDrapeDocument }

procedure TTestDrapeDocument.SetUp;
begin
  FFolder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-drapedoc-' + IntToStr(Random(MaxInt));
  ForceDirectories(FFolder);
  FChanges := 0;
  FRefusals := 0;
end;

procedure TTestDrapeDocument.TearDown;
begin
  DeleteDirectory(FFolder, False);
end;

procedure TTestDrapeDocument.Change(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TTestDrapeDocument.Refused(Sender: TObject);
begin
  Inc(FRefusals);
end;

function TTestDrapeDocument.CopiedPattern: string;
const
  // The pattern and the measurements it reads
  FILES: array[0..1] of string = ('skirt.slm', 'skirt-block.sloper');
var
  Example, Text, Reason, FileName: string;
begin
  Example := ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', 'skirt-block']);
  for FileName in FILES do
  begin
    AssertTrue(Reason, ReadTextFile(ConcatPaths([Example, FileName]), Text, Reason));
    AssertTrue(Reason, WriteTextFile(ConcatPaths([FFolder, FileName]), Text, Reason));
  end;
  Result := ConcatPaths([FFolder, 'skirt-block.sloper']);
end;

procedure TTestDrapeDocument.TestNewEmptyStartsClean;
var
  Document: TDrapeDocument;
  Generation: integer;
begin
  Document := TDrapeDocument.Create;
  try
    Document.NewForPattern(CopiedPattern);
    Generation := Document.Generation;
    AssertTrue('a new drape is unsaved', Document.Modified);
    Document.OnChange := @Change;
    Document.NewEmpty;
    AssertEquals('told', 1, FChanges);
    AssertEquals('a new document', Generation + 1, Document.Generation);
    AssertEquals('no sources', 0, Document.Drape.Sources.Count);
    AssertEquals('no file', '', Document.Drape.FileName);
    AssertFalse('empty is as saved', Document.Modified);
    AssertFalse('no undo', Document.CanUndo);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestSaveAndOpen;
var
  Document: TDrapeDocument;
  FileName, Reason: string;
  Placed: integer;
begin
  Document := TDrapeDocument.Create;
  try
    Document.NewForPattern(CopiedPattern);
    Placed := Length(Document.Drape.Items);
    AssertTrue('placed', Placed > 0);
    FileName := Document.Drape.FileName;
    AssertEquals('beside the pattern', ConcatPaths([FFolder, 'skirt-block.sdrape']), FileName);
    Document.OnChange := @Change;
    AssertTrue(Reason, Document.Save(FileName, Reason));
    AssertEquals('told', 1, FChanges);
    AssertFalse('saved', Document.Modified);
    Document.NewEmpty;
    AssertTrue(Reason, Document.Open(FileName, Reason));
    AssertEquals('as saved', Placed, Length(Document.Drape.Items));
    AssertEquals('sources read', '', Document.Drape.Sources[0].LoadError);
    AssertFalse('not modified', Document.Modified);
    AssertFalse('no undo', Document.CanUndo);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestSaveInAnotherFolder;
var
  Document: TDrapeDocument;
  FileName, Reason: string;

  procedure CheckFound(const Msg: string);
  var
    Problem: TDrapeProblem;
  begin
    AssertEquals(Msg + ': pattern', '', Document.Drape.Sources[0].LoadError);
    for Problem in Document.Drape.Problems do
      AssertEquals(Msg + ': ' + Problem.Text, 0, Pos('skirt.slm', Problem.Text));
  end;

begin
  ForceDirectories(ConcatPaths([FFolder, 'there']));
  FileName := ConcatPaths([FFolder, 'there', 'mine.sdrape']);
  Document := TDrapeDocument.Create;
  try
    Document.NewForPattern(CopiedPattern);
    Document.BeginChange('Body');
    Document.Drape.Body.MeasurementFile := 'skirt.slm';
    Document.Drape.LoadBody;
    AssertTrue('a step', Document.EndChange);
    Document.BeginChange('Gap');
    Document.Drape.Gap := 12;
    AssertTrue('another', Document.EndChange);
    AssertTrue(Reason, Document.Save(FileName, Reason));
    AssertEquals('../skirt-block.sloper', Document.Drape.Sources[0].PatternFile);
    AssertEquals('../skirt.slm', Document.Drape.Body.MeasurementFile);
    AssertFalse('saved', Document.Modified);
    CheckFound('saved');
    Document.Undo;
    AssertTrue('not as saved', Document.Modified);
    CheckFound('undone');
    Document.Redo;
    AssertFalse('as saved', Document.Modified);
    AssertTrue(Reason, Document.Open(FileName, Reason));
    CheckFound('opened');
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestOpenFailureSaysWhy;
var
  Document: TDrapeDocument;
  Reason: string;
begin
  Document := TDrapeDocument.Create;
  try
    Document.OnChange := @Change;
    AssertFalse(Document.Open(ConcatPaths([FFolder, 'missing.sdrape']), Reason));
    AssertTrue('said why', Reason <> '');
    AssertEquals('nothing told', 0, FChanges);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestWatchWaitsForAStableFile;
var
  Document: TDrapeDocument;
  Pattern, Text, Reason: string;
begin
  Document := TDrapeDocument.Create;
  try
    Pattern := CopiedPattern;
    Document.NewForPattern(Pattern);
    AssertEquals('unchanged', '', Document.CheckSources);
    AssertTrue(Reason, ReadTextFile(Pattern, Text, Reason));
    AssertTrue(Reason, WriteTextFile(Pattern, Text + LineEnding, Reason));
    Document.OnChange := @Change;
    AssertEquals('first sight waits', '', Document.CheckSources);
    AssertEquals('not read yet', 0, FChanges);
    AssertEquals('settled, so read', 'skirt-block.sloper', Document.CheckSources);
    AssertEquals('read again', 1, FChanges);
    AssertEquals('quiet again', '', Document.CheckSources);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestChangesAndRefusalsAreTold;
var
  Document: TDrapeDocument;
begin
  Document := TDrapeDocument.Create;
  try
    Document.OnChange := @Change;
    Document.OnRefused := @Refused;
    Document.LiveUpdate;
    AssertEquals('a live update', 1, FChanges);
    Document.BeginChange('Name');
    Document.Drape.Name := StringOfChar('d', TITLE_MAX_LENGTH + 1);
    AssertFalse('refused', Document.EndChange);
    AssertEquals('told of the refusal', 1, FRefusals);
    Document.ForgetRefusal;
    AssertEquals('forgotten', '', Document.LastRefusal);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestUndoAndRedo;
var
  Document: TDrapeDocument;
  Source: TPatternSource;
begin
  Document := TDrapeDocument.Create;
  try
    AssertFalse('new', Document.Modified);
    Document.BeginChange('Add');
    Source := Document.Drape.AddSource('a.sloper', '', '');
    Document.Drape.Place(DrapePieceCopy(Source.Id, '3', 1), UprightPlacement(Vec3(1, 2, 3)));
    Document.EndChange;
    AssertTrue('modified', Document.Modified);
    AssertEquals('undo named', 'Add', Document.UndoDescription);
    Document.BeginChange('Move');
    Document.Drape.Place(DrapePieceCopy(Source.Id, '3', 1), UprightPlacement(Vec3(5, 2, 3)));
    Document.EndChange;
    Document.Undo;
    AssertNear('moved back', 1, Document.Drape.Items[0].Placement.Position.X);
    Document.Redo;
    AssertNear('moved again', 5, Document.Drape.Items[0].Placement.Position.X);
    Document.Undo;
    Document.Undo;
    AssertEquals('nothing', 0, Length(Document.Drape.Items));
    AssertFalse('as saved', Document.Modified);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestChangeOverALimitRefused;
var
  Document: TDrapeDocument;
begin
  Document := TDrapeDocument.Create;
  try
    Document.BeginChange('Name');
    Document.Drape.Name := StringOfChar('d', TITLE_MAX_LENGTH + 1);
    AssertFalse('refused', Document.EndChange);
    AssertEquals('The member name has 101 characters; the most is 100', Document.LastRefusal);
    AssertEquals('taken back', '', Document.Drape.Name);
    AssertFalse('not an undo step', Document.CanUndo);
  finally
    FreeAndNil(Document);
  end;
end;

// The skirt block example, guessed and seen from low down to the form's right,
// as it first showed wrongly: the front lies wholly in front of the form, so
// it is on top all over
// How high an item's outline reaches, down and up, as placed
procedure ItemHeights(Drape: TDrape; const Copy: TDrapePieceCopy; out Bottom, Top: double);
var
  Points: TVec3Array;
  Point: TVec3;
begin
  Bottom := MaxDouble;
  Top := -MaxDouble;
  if not Drape.PlacedOutline(Copy, Points) then
    Exit;
  for Point in Points do
  begin
    Bottom := Min(Bottom, Point.Z);
    Top := Max(Top, Point.Z);
  end;
end;

// The drape guessed for an example pattern, docs/examples/Folder/Name
function GuessedExample(const Folder, Name: string): TDrapeDocument;
begin
  Result := TDrapeDocument.Create;
  Result.NewForPattern(ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', Folder, Name]));
end;

// The item of a drape whose piece is named Name, copy Copy; False when
// there is none
function NamedItem(Drape: TDrape; const Name: string; Copy: integer; out Found: TDrapeItem): boolean;
var
  Item: TDrapeItem;
  Piece: TPieceObject;
begin
  Found := Default(TDrapeItem);
  for Item in Drape.Items do
    if (Item.Piece.Copy = Copy) and Drape.FindPiece(Item.Piece, Piece) and SameText(Piece.Name, Name) then
    begin
      Found := Item;
      Exit(True);
    end;
  Result := False;
end;

procedure TTestDrapeDocument.TestGuessHangsSkirtFromWaist;
const
  // mm the waistband may sit from the waist
  WAIST_SLACK = 50;
var
  Document: TDrapeDocument;
  Measures: TBodyMeasures;
  Front, Back, Other: TDrapeItem;
  Waist, Bottom, Top: double;
begin
  Document := GuessedExample('skirt-block', 'skirt-block.sloper');
  try
    AssertTrue('a body', Document.Drape.BodyMeasures(Measures));
    AssertTrue(ZoneNamedLevel(Measures, bzTorsoFront, 'waist', Waist));
    AssertTrue('front', NamedItem(Document.Drape, 'Front', 1, Front));
    AssertTrue('back', NamedItem(Document.Drape, 'Back', 1, Back));
    AssertTrue('other back', NamedItem(Document.Drape, 'Back', 2, Other));
    AssertTrue('front in front', Front.InZone and (Front.Zone.Zone = bzTorsoFront));
    AssertNear('its fold on the centre front', 0, Front.Zone.Around, FINE_TOLERANCE);
    AssertTrue('backs behind', (Back.Zone.Zone = bzTorsoBack) and (Other.Zone.Zone = bzTorsoBack));
    AssertNear('a pair', -Back.Zone.Around, Other.Zone.Around, FINE_TOLERANCE);
    AssertNear('spun alike', -Back.Zone.Spin, Other.Zone.Spin, FINE_TOLERANCE);
    AssertEquals('hung together', Front.Zone.Level, Back.Zone.Level);
    ItemHeights(Document.Drape, Front.Piece, Bottom, Top);
    AssertNear('the top at the waist', Waist, Top, WAIST_SLACK);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestGuessPutsBodiceAboveWaist;
const
  WAIST_SLACK = 50;
var
  Document: TDrapeDocument;
  Measures: TBodyMeasures;
  Front, Back: TDrapeItem;
  Waist, Bottom, Top, Larger: double;
  Piece: TPieceObject;
begin
  Document := GuessedExample('bodice-block', 'bodice-block.sloper');
  try
    AssertTrue('a body', Document.Drape.BodyMeasures(Measures));
    AssertTrue(ZoneNamedLevel(Measures, bzTorsoFront, 'waist', Waist));
    AssertTrue('front', NamedItem(Document.Drape, 'Front', 1, Front));
    AssertTrue('back', NamedItem(Document.Drape, 'Back', 1, Back));
    AssertTrue(Document.Drape.FindPiece(Back.Piece, Piece));
    Larger := Abs(Piece.Area);
    AssertTrue(Document.Drape.FindPiece(Front.Piece, Piece));
    AssertTrue('the back the larger', Larger > Abs(Piece.Area));
    AssertTrue('front in front', Front.InZone and (Front.Zone.Zone = bzTorsoFront));
    AssertTrue('back behind', Back.InZone and (Back.Zone.Zone = bzTorsoBack));
    AssertNear('the back fold on the centre back', 0, Back.Zone.Around, FINE_TOLERANCE);
    ItemHeights(Document.Drape, Front.Piece, Bottom, Top);
    AssertNear('the foot at the waist', Waist, Bottom, WAIST_SLACK);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestGuessLeavesCircleSkirtFlat;
var
  Document: TDrapeDocument;
  Item: TDrapeItem;
begin
  Document := GuessedExample('circle-skirt', 'circle-skirt.sloper');
  try
    AssertTrue('placed', Length(Document.Drape.Items) > 0);
    for Item in Document.Drape.Items do
      AssertFalse('flat', Item.InZone);
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestSkirtFrontDrawnOverForm;
var
  Document: TDrapeDocument;
  Camera: TDrapeCamera;
  Faces: TDrapeFaceArray;
  Points: TVec3Array;
  Seam, Drafted: TVec2Array;
  Middle, Screen: TVec2;
  Depth: double;
  Item, Index, Last, Corner, Step: integer;
  Front: TDrapePieceCopy;
  Piece: TPieceObject;
begin
  Document := TDrapeDocument.Create;
  try
    Document.NewForPattern(ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', 'skirt-block',
      'skirt-block.sloper']));
    AssertTrue('placed', Length(Document.Drape.Items) > 0);
    // The first guess is the front, laid flat in front of the form where the
    // guess wrapped it
    Front := Document.Drape.Items[0].Piece;
    Item := Document.Drape.IndexOf(Front);
    Document.Drape.Place(Front, Document.Drape.Items[Item].Placement);
    Camera := DefaultDrapeCamera;
    Camera.Target := Vec3(-400, 0, 750);
    Camera.Yaw := -44;
    Camera.Pitch := -16;
    Faces := BuildDrapeScene(Document.Drape, Camera);
    AssertTrue(Document.Drape.FindPiece(Front, Piece));
    // Points on the piece as placed, wrapped or flat: from its middle part
    // of the way to each corner, as drafted, but for those in a dart
    Seam := PlacedSeamLine(Piece);
    Middle := PolygonMiddle(Seam);
    Drafted := nil;
    for Corner := 0 to High(Seam) do
      for Step := 1 to 9 do
        Insert(Middle + (Seam[Corner] - Middle) * (Step / 10), Drafted, Length(Drafted));
    Points := Document.Drape.ItemPoints(Item, Drafted);
    AssertEquals('every point placed', Length(Drafted), Length(Points));
    for Corner := 0 to High(Seam) do
      for Step := 1 to 9 do
      begin
        if not PointInPolygon(Drafted[Corner * 9 + Step - 1], Seam) then
          Continue;
        Camera.Project(Points[Corner * 9 + Step - 1], Screen, Depth);
        Last := -1;
        for Index := 0 to High(Faces) do
          if PointInPolygon(Screen, Faces[Index].Points) then
            Last := Index;
        AssertTrue('covers something', Last >= 0);
        AssertEquals(Format('the front on top towards corner %d at %d tenths', [Corner, Step]), Item, Faces[Last].Item);
      end;
  finally
    FreeAndNil(Document);
  end;
end;

procedure TTestDrapeDocument.TestCancelRestores;
var
  Document: TDrapeDocument;
begin
  Document := TDrapeDocument.Create;
  try
    Document.BeginChange('Gap');
    Document.Drape.Gap := 50;
    Document.CancelChange;
    AssertNear('gap back', DEFAULT_DRAPE_GAP, Document.Drape.Gap);
    AssertFalse('no step', Document.CanUndo);
  finally
    FreeAndNil(Document);
  end;
end;

initialization
  RegisterTest(TTestDrapeDocument);
  RegisterTest(TTestGeometry3);
  RegisterTest(TTestDrapePlacement);
  RegisterTest(TTestBodyForm);
  RegisterTest(TTestBodyZones);
  RegisterTest(TTestDrapeWrap);
  RegisterTest(TTestDrapeFile);
end.
