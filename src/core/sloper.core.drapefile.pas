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

// Drape files (.sdrape): the patterns the drape app places on a body, the body,
// and where each copy of each piece is placed in 3D. Information flows one
// way, measurements to patterns to this file; nothing is written back to a
// pattern. A placement names its piece by source and piece ID, so it survives
// edits. Described in the design document under "Drape app and Blender
// export". No LCL dependency.
unit Sloper.Core.DrapeFile;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Pattern, Sloper.Core.Piece, Sloper.Core.Seam, Sloper.Core.PatternSources,
  Sloper.Core.DrapePlacement, Sloper.Core.FileVersions, Sloper.Core.Measurements, Sloper.Core.BodyForm, Sloper.Core.DrapeWrap;

const
  DRAPE_FORMAT = 'drape';
  DRAPE_VERSION = 1;
  DRAPE_EXTENSION = '.sdrape';
  // How far (mm) pieces are placed off the body and apart across a seam
  DEFAULT_DRAPE_GAP = 20;
  // How far (mm) each layer out from the body adds to a zone's clearance, so
  // a jacket starts outside its shirt
  DEFAULT_LAYER_GAP = 5;
  // The outermost layer a copy can be on
  DRAPE_MAX_LAYER = 20;
  // A copy's stiffness factor, for interfacing or a stiff collar: as its
  // fabric at first, at most this many times stiffer
  DEFAULT_STRENGTHEN = 1;
  DRAPE_MAX_STRENGTHEN = 10;
  // The scene file the drape is exported to for Blender
  // (Sloper.Output.DrapeExport), with its meshes beside it: written, never read
  BLENDER_FORMAT = 'blender';
  BLENDER_VERSION = 1;
  BLENDER_EXTENSION = '.blender.json';
  BLENDER_PIECES_EXTENSION = '.pieces.obj';
  BLENDER_BODY_EXTENSION = '.body.obj';
  BLENDER_SCRIPT_EXTENSION = '.blender.py';
  // What the script writes beside the scene once it has run, with --result:
  // each object's vertices at the last frame
  BLENDER_RESULT_FORMAT = 'blender-result';
  BLENDER_RESULT_VERSION = 1;
  BLENDER_RESULT_EXTENSION = '.result.json';

type
  // bkMeasurements builds a generic body from a measurement set; bkNone has no
  // body, for accessories
  TDrapeBodyKind = (bkMeasurements, bkNone);

  // The body's measurement set and size; an empty MeasurementFile is the first
  // source's, with its size unless Size is given
  TDrapeBody = record
    Kind: TDrapeBodyKind;
    MeasurementFile, Size: string;
    // The figure is built without its arms, so a full skirt does not catch on
    // them
    NoArms: boolean;
  end;

  TDrapePieceCopy = record
    SourceId, Copy: integer;
    PieceKey: string;
  end;

  TDrapePieceCopyArray = array of TDrapePieceCopy;

  // A placement in one of the body's zones (issue #202), instead of a free
  // position. The item's Placement is worked out from it again whenever the
  // body or the gap changes (RefreshZones).
  TDrapeZonePlacement = record
    Zone: TBodyZone;
    // A formula in mm: the zone's named levels are its variables (#waist),
    // the body's measurements its measurements (@height_waist). A torso level
    // is a height, an arm's or a leg's a distance down it.
    Level: string;
    // Round the body from the zone's centre, anticlockwise seen from above,
    // and the piece's turn in its own plane, in degrees
    Around, Spin: double;
    // How far out from the body; the drape's gap when HasClearance is False
    Clearance: double;
    HasClearance: boolean;
    // The piece is curved round the body, not placed flat
    Wrap: boolean;
  end;

  TDrapeItem = record
    Piece: TDrapePieceCopy;
    // Where the piece is: its free placement, or the one its zone gives
    Placement: TDrapePlacement;
    // Keys of the piece's edges held to the body in the simulation (a waist,
    // a strap's end), or held where they are placed when there is no body
    Attached: TStringArray;
    InZone: boolean;
    Zone: TDrapeZonePlacement;
    // 0 innermost. In a zone, each layer puts the piece the drape's layer
    // gap further out; a free placement is where it is put.
    Layer: integer;
    // The copy keeps its starting shape in the simulation: pinned in its
    // pattern's cloth, or, when every copy of its pattern is frozen, a
    // collision object with no cloth
    Frozen: boolean;
    // Its fabric's stretch, shear and bending stiffness are multiplied by
    // this, from 1 to DRAPE_MAX_STRENGTHEN
    Strengthen: double;
  end;

  TDrapeItemArray = array of TDrapeItem;
  TVec3Polylines = array of TVec3Array;

  // A line between the two sides of a seam, at its start, middle or end, as
  // the view draws them so a piece far from its partner stands out
  TDrapeSeamLink = record
    Seam: TSeamObject;
    // The item on side A
    Item: integer;
    From, Onto: TVec3;
  end;

  TDrapeSeamLinkArray = array of TDrapeSeamLink;
  TSeamObjectArray = array of TSeamObject;

  // A problem with the file, and the index of the item it is about or -1
  TDrapeProblem = record
    Text: string;
    Item: integer;
  end;

  TDrapeProblemArray = array of TDrapeProblem;

  TDrape = class
  private
    FSources: TPatternSources;
    // The body's own measurement set, when it names one, and why it could not
    // be read
    FBodySet: TMeasurementSet;
    FBodyError: string;
    function GetSources: TPatternSourceList;
    procedure SetUnnamedFolder(const AValue: string);
    // Where guesses go: the height of the first piece's middle, and how far in
    // front of the centre line the body reaches
    procedure GuessFrame(out Height, Depth: double);
    function GuessFirstPieces: integer;
    // Which way the strip piece Index faces: 1 the front, -1 the back, as
    // the strip turns a piece over to lie beside its partner
    function StripFacing(Index: integer): double;
    // The zone, around and spin, but not the level, that the strip piece
    // Index would have round the body, and its zone origin's height. A piece
    // the strip turned over is turned right side out about its zone origin
    // by half a turn about the vertical or the horizontal, whichever keeps
    // its own up pointing up. False for a piece facing neither front nor
    // back.
    function StripSlot(Index: integer; out Zone: TDrapeZonePlacement; out Height: double): boolean;
    procedure WrapStrip(const Copies: TDrapePieceCopyArray);
    function GuessAlongSeams: integer;
    function GuessMirroredCopies: integer;
    function GuessRest: integer;
    // A placed copy of the other side of Seam from Copy, preferring one on the
    // same side of the body (left with left), as a seam joins them
    function FindPartner(const Copy: TDrapePieceCopy; Seam: TSeamObject; out OnSideB: boolean; out PartnerIndex: integer): boolean;
    // The longest seam joining Copy to a placed copy that it can be aligned to
    function LongestPlacedSeam(const Copy: TDrapePieceCopy; out Seam: TSeamObject; out Length: double): boolean;
    // The body's measurement set and the index of its size there (-1 for the
    // set's own), or nil when there is none to read
    function BodySet(out SizeIndex: integer): TMeasurementSet;
    // Reads the body's own measurement set, when it names one
    procedure ReadBodySet;
    // The zone point of an item in a zone on this body: halfway along the
    // zone when its level fails
    function ItemZonePoint(Index: integer; const Measures: TBodyMeasures): TZonePoint;
  public
    Name: string;
    // Where the file is saved; relative paths start from its folder
    FileName: string;
    Body: TDrapeBody;
    Gap: double;
    // Added to a zone's clearance for each layer of a copy out from the body
    LayerGap: double;
    Items: TDrapeItemArray;
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    function AddSource(const APatternFile, AMeasurementFile, ASize: string): TPatternSource;
    // Takes away the source and its placements
    procedure RemoveSource(Source: TPatternSource);
    function FindSource(Id: integer): TPatternSource;
    function StoredPath(const Path: string): string;
    // Where the body's own measurement set is; '' when it has none
    function BodySetPath: string;
    // The files it reads, each once, the body's set last
    function UsedSourcePaths: TStringArray;
    // As TPatternSources.MoveOwner, from FileName, for the body's set too
    procedure MoveTo(const ToName: string; const FromFiles, ToFiles: array of string);
    // Reads the sources' files again, and the body's measurement set
    procedure LoadSources;
    // Reads the body's measurement set again, as after the body changes, and
    // works out the zone placements on it
    procedure LoadBody;
    // The body's measurements: its own set, else the first source's, at the
    // body's size, else the source's. False when there is no body; the default
    // form when no set can be read.
    function BodyMeasures(out Measures: TBodyMeasures): boolean;
    // The body as it is drawn and exported, with its arms unless Body.NoArms.
    // False when there is no body.
    function BodyMesh(out Mesh: TBodyMesh): boolean;
    function SaveToText: string;
    function LoadFromText(const Text: string; out ErrorMessage: string): boolean;
    function SaveToFile(const AFileName: string; out ErrorMessage: string): boolean;
    function LoadFromFile(const AFileName: string; out ErrorMessage: string): boolean;
    // The piece of a copy, when its source is loaded and has it
    function FindPiece(const Copy: TDrapePieceCopy; out Piece: TPieceObject): boolean;
    // The index of the copy's item, or -1 when it is unplaced
    function IndexOf(const Copy: TDrapePieceCopy): integer;
    // Places the copy, or moves it when it is placed, freely: out of any zone
    procedure Place(const Copy: TDrapePieceCopy; const Placement: TDrapePlacement);
    // Places the copy, or moves it when it is placed, in a zone of the body
    procedure PlaceInZone(const Copy: TDrapePieceCopy; const Zone: TDrapeZonePlacement);
    // Works out every zone placement again from the body and the gap
    procedure RefreshZones;
    // The zone's named level ('#waist') nearest the item's anchor as placed,
    // along the zone's way up
    function NearestZoneLevel(Item: integer; Zone: TBodyZone): string;
    // What the item takes when put in Zone: its own zone settings when it
    // is in one and its level works in Zone, else ZonePlacementAt's with the
    // nearest named level
    function ZonePlacementFor(Item: integer; Zone: TBodyZone): TDrapeZonePlacement;
    // For an item in a zone with wrap: how it is curved round the body, and
    // the drafted point that goes on the zone point (PieceZoneOrigin). False
    // for any other item.
    function ItemWrap(Index: integer; out Wrap: TZoneWrap; out Origin: TVec2): boolean;
    // The item's drafted points where the view and the export put them:
    // curved round the body when it is wrapped, else by its placement
    function ItemPoints(Index: integer; const Points: TVec2Array): TVec3Array;
    // The zone placement's clearance: its own, else the gap
    function ZoneClearance(const Zone: TDrapeZonePlacement): double;
    // How far out from the body an item in a zone is placed: its zone's
    // clearance and its layer's share of the layer gap
    function ItemClearance(Index: integer): double;
    // The zone placement's level in mm, as its formula gives it on this body.
    // False with the reason when the formula fails.
    function ZoneLevel(const Zone: TDrapeZonePlacement; out Level: double; out ErrorMessage: string): boolean;
    procedure Unplace(const Copy: TDrapePieceCopy);
    // The edges of the copy's piece that can be attached: its outline's, the
    // fold left out
    function AttachableEdges(const Copy: TDrapePieceCopy): TStringArray;
    // The edge's name as the drafting app shows it, else its key
    function EdgeName(const Copy: TDrapePieceCopy; const EdgeKey: string): string;
    function IsAttached(Item: integer; const EdgeKey: string): boolean;
    // The item's attached edges as placed, each a line of points; on a fold,
    // the mirrored half's too
    function AttachedLines(Item: integer): TVec3Polylines;
    // Attaches the item's edge, or lets it go
    procedure SetAttached(Item: integer; const EdgeKey: string; Attach: boolean);
    // Every copy of every working piece of the loaded sources with no item
    function Unplaced: TDrapePieceCopyArray;
    // The copy's points placed on the body: its seam line, opened out on a
    // fold. False when the piece cannot be found or is not placed.
    function PlacedOutline(const Copy: TDrapePieceCopy; out Points: TVec3Array): boolean;
    // Places Copy so its side of Seam lies along the other side's placed
    // copy, Gap apart; Folded turns it over about the seam. False when the
    // copy is not in the seam or no copy of the other side is placed.
    function AlignToSeam(const Copy: TDrapePieceCopy; Seam: TSeamObject; Folded: boolean; out Placement: TDrapePlacement): boolean;
    // The seams, darts left out, that join Copy to a placed copy
    function AlignableSeams(const Copy: TDrapePieceCopy): TSeamObjectArray;
    // Three lines (start, middle, end) for each seam between placed copies
    function SeamLinks: TDrapeSeamLinkArray;
    // Places every unplaced copy that can be, as a first guess: the largest
    // piece of each source in front of the body, pieces sewn to a placed one
    // along their seam, the other of a mirrored pair as its mirror image, and
    // the rest in a row beside the body. Returns how many were placed.
    function GuessPlacements: integer;
    function Problems: TDrapeProblemArray;
    property Sources: TPatternSourceList read GetSources;
    // As TPatternSources.UnnamedFolder and its ShownPath
    property UnnamedFolder: string write SetUnnamedFolder;
    function ShownPath(const Path: string): string;
  end;

// Whether a copy is cut mirrored: the even copies of a mirrored piece not on a
// fold, as the publish app flips them
function CopyIsMirrored(Piece: TPieceObject; Copy: integer): boolean;
function DrapePieceCopy(SourceId: integer; const PieceKey: string; Copy: integer): TDrapePieceCopy;
// Whether a drape may hold Value, mm or degrees: from -DRAPE_MAX_NUMBER to
// DRAPE_MAX_NUMBER, so its placement maths cannot overflow
function ValidDrapeNumber(Value: double): boolean;
function ValidDrapeVector(const Value: TVec3): boolean;
// Whether a copy can be strengthened by Factor: from 1 to DRAPE_MAX_STRENGTHEN
function ValidStrengthen(Factor: double): boolean;
// A zone placement at Level, wrapped, with the drape's gap and no turns
function ZonePlacementAt(Zone: TBodyZone; const Level: string): TDrapeZonePlacement;
function DrapeFileVersions: TFormatVersions;
// What the drape app opens for a pattern: the drape file named after it when
// there is one, else the pattern, which starts a new one
function DrapeTargetFor(const PatternFile: string): string;

resourcestring
  rsDrapeWrongFormat = 'This is not a drape file';
  rsDrapeUnits = 'Units "%s" are not supported; use mm';
  rsDrapeList = 'The file has no valid "%s" list';
  rsDrapeBadPlacement = 'Placement %d is not valid';
  rsDrapeUnknownSource = 'Placement %d uses source %d, which is not in the file';
  rsDrapeRepeatedPlacement = 'Placement %d places a copy already placed';
  rsDrapeBadBody = 'The body is not valid';
  rsDrapeBadGap = 'The gap must be a number from 0 to %d mm';
  rsDrapeBadLayerGap = 'The layer gap must be a number from 0 to %d mm';
  rsDrapeBadLayer = 'Placement %d has a layer that is not a whole number from 0 to %d';
  rsDrapeBadFrozen = 'Placement %d has "frozen" that is not true or false';
  rsDrapeBadStrengthen = 'Placement %d has "strengthen" that is not a number from 1 to %d';
  rsDrapeSourceProblem = '%s: %s';
  rsDrapePieceGone = '%s: piece %s no longer exists';
  rsDrapeExtraCopy = '%s: %s is cut %d times now, but copy %d is still placed';
  rsDrapePieceFailing = '%s: %s cannot be placed: %s';
  rsDrapeUnplaced = '%s: %s (copy %d of %d) is not placed, so it is left out';
  rsDrapeBodyProblem = 'The body: %s';
  rsDrapeBodySize = 'Size "%s" is not in the body''s measurement set';
  rsDrapeNoPieces = '%s has no pieces. Make them in the drafting app and save the pattern';
  rsDrapeAttachedGone = '%s: %s is attached by edge %s, which is no longer on its outline';
  rsDrapeBadAttached = 'Placement %d has an attached edge that is not valid';
  rsDrapeBadZone = 'Placement %d has a zone that is not valid';
  rsDrapeZoneLevel = '%s: %s: its level "%s" cannot be worked out: %s';
  rsDrapeZoneNoBody = '%s: %s is placed in zone %s, but there is no body';
  rsDrapeZoneNoArms = '%s: %s is placed on an arm (%s), but the body has no arms';
  rsDrapeZoneOutside = '%s: %s: level %s mm is outside zone %s, which runs from %s to %s mm, so it is kept at the end';

implementation

uses
  Math, StrUtils, fpjson, Sloper.Core.JSON, Sloper.Core.Draft, Sloper.Core.EvalTypes, Sloper.Core.Evaluator, Sloper.Core.FileLimits, Sloper.Core.FileCheck,
  Sloper.Core.Formula;

const
  // How far (mm) past a zone's end a level may be before it is reported, so
  // a level written to the nearest mm at an end is not
  ZONE_SPAN_SLACK = 1;
  BODY_KIND_NAMES: array[TDrapeBodyKind] of string = ('measurements', 'none');
  // Where guesses go with no body: the height (mm) of the middle of the first
  // piece, and how far in front of the centre line it goes, less the gap
  GUESS_HEIGHT = 1000;
  GUESS_BODY_DEPTH = 150;
  // Pieces with no seams wait in a row this far (mm) to the body's right,
  // this far apart
  GUESS_ROW_SIDE = 600;
  GUESS_ROW_STEP = 50;

function CopyIsMirrored(Piece: TPieceObject; Copy: integer): boolean;
begin
  Result := Piece.Mirrored and not Piece.OnFold and not Odd(Copy);
end;

function DrapePieceCopy(SourceId: integer; const PieceKey: string; Copy: integer): TDrapePieceCopy;
begin
  Result.SourceId := SourceId;
  Result.PieceKey := PieceKey;
  Result.Copy := Copy;
end;

function SameCopy(const First, Second: TDrapePieceCopy): boolean;
begin
  Result := (First.SourceId = Second.SourceId) and (First.PieceKey = Second.PieceKey) and (First.Copy = Second.Copy);
end;

function DrapeTargetFor(const PatternFile: string): string;
begin
  Result := ChangeFileExt(PatternFile, DRAPE_EXTENSION);
  if not FileExists(Result) then
    Result := PatternFile;
end;

function DrapeFileVersions: TFormatVersions;
begin
  Result.Current := DRAPE_VERSION;
  Result.Steps := [];
end;

{ TDrape }

constructor TDrape.Create;
begin
  FSources := TPatternSources.Create;
  Clear;
end;

destructor TDrape.Destroy;
begin
  FreeAndNil(FBodySet);
  FreeAndNil(FSources);
  inherited Destroy;
end;

procedure TDrape.Clear;
begin
  FSources.Clear;
  FreeAndNil(FBodySet);
  FBodyError := '';
  Name := '';
  Body := Default(TDrapeBody);
  Gap := DEFAULT_DRAPE_GAP;
  LayerGap := DEFAULT_LAYER_GAP;
  Items := nil;
end;

function TDrape.GetSources: TPatternSourceList;
begin
  Result := FSources.Items;
end;

function TDrape.AddSource(const APatternFile, AMeasurementFile, ASize: string): TPatternSource;
begin
  Result := FSources.Add(APatternFile, AMeasurementFile, ASize);
end;

procedure TDrape.RemoveSource(Source: TPatternSource);
var
  Index: integer;
begin
  for Index := High(Items) downto 0 do
    if Items[Index].Piece.SourceId = Source.Id then
      System.Delete(Items, Index, 1);
  FSources.Remove(Source);
end;

function TDrape.FindSource(Id: integer): TPatternSource;
begin
  Result := FSources.FindById(Id);
end;

function TDrape.StoredPath(const Path: string): string;
begin
  Result := StoredSourcePath(FileName, Path);
end;

function TDrape.BodySetPath: string;
begin
  Result := ResolveSourcePath(FileName, Body.MeasurementFile);
end;

function TDrape.UsedSourcePaths: TStringArray;
begin
  Result := FSources.UsedPaths;
  if (Body.MeasurementFile <> '') and (IndexStr(BodySetPath, Result) < 0) then
    Insert(BodySetPath, Result, Length(Result));
end;

procedure TDrape.MoveTo(const ToName: string; const FromFiles, ToFiles: array of string);
begin
  FSources.MoveOwner(FileName, ToName, FromFiles, ToFiles);
  Body.MeasurementFile := MovedSourcePath(Body.MeasurementFile, FileName, ToName, FromFiles, ToFiles);
  FileName := ToName;
end;

function TDrape.ShownPath(const Path: string): string;
begin
  Result := FSources.ShownPath(Path);
end;

procedure TDrape.SetUnnamedFolder(const AValue: string);
begin
  FSources.UnnamedFolder := AValue;
end;

procedure TDrape.LoadSources;
begin
  FSources.LoadAll(FileName);
  LoadBody;
end;

procedure TDrape.LoadBody;
begin
  ReadBodySet;
  RefreshZones;
end;

procedure TDrape.ReadBodySet;
var
  Path, Err: string;
begin
  FreeAndNil(FBodySet);
  FBodyError := '';
  if (Body.Kind = bkNone) or (Body.MeasurementFile = '') then
    Exit;
  Path := BodySetPath;
  if not FileExists(Path) then
  begin
    FBodyError := Format(rsPatternSourcesNoFile, [FSources.ShownPath(Path)]);
    Exit;
  end;
  FBodySet := TMeasurementSet.Create;
  if not FBodySet.LoadFromFile(Path, Err) then
  begin
    FBodyError := Err;
    FreeAndNil(FBodySet);
  end;
end;

function TDrape.BodySet(out SizeIndex: integer): TMeasurementSet;
begin
  SizeIndex := -1;
  if Body.Kind = bkNone then
    Exit(nil);
  if Body.MeasurementFile <> '' then
    Result := FBodySet
  else if (Sources.Count > 0) and (Sources[0].LoadError = '') then
    Result := Sources[0].Measurements
  else
    Result := nil;
  if not Assigned(Result) or (Body.Size = '') then
    Exit;
  SizeIndex := Result.IndexOfSize(Body.Size);
  if SizeIndex < 0 then
    Result := nil;
end;

function TDrape.BodyMeasures(out Measures: TBodyMeasures): boolean;
var
  Measurements: TMeasurementSet;
  SizeIndex: integer;
begin
  Measures := DefaultBodyMeasures;
  if Body.Kind = bkNone then
    Exit(False);
  Result := True;
  Measurements := BodySet(SizeIndex);
  if Assigned(Measurements) then
    Measures := BodyMeasuresFrom(Measurements, SizeIndex);
end;

function TDrape.BodyMesh(out Mesh: TBodyMesh): boolean;
var
  Measures: TBodyMeasures;
begin
  Mesh := Default(TBodyMesh);
  Result := BodyMeasures(Measures);
  if Result then
    Mesh := BuildBodyForm(Measures, not Body.NoArms);
end;

procedure TDrape.GuessFrame(out Height, Depth: double);
var
  Measures: TBodyMeasures;
begin
  Height := GUESS_HEIGHT;
  Depth := GUESS_BODY_DEPTH;
  if BodyMeasures(Measures) then
  begin
    Height := Measures.WaistHeight;
    Depth := BodyFrontDepth(Measures);
  end;
end;

function Vec3ToJSON(const Value: TVec3): TJSONArray;
begin
  Result := TJSONArray.Create;
  Result.Add(JSONFloat(Value.X));
  Result.Add(JSONFloat(Value.Y));
  Result.Add(JSONFloat(Value.Z));
end;

function JSONToVec3(Data: TJSONData; out Value: TVec3): boolean;
var
  Index: integer;
  Parts: array[0..2] of double;
begin
  Value := Vec3(0, 0, 0);
  if not Assigned(Data) or (Data.JSONType <> jtArray) or (Data.Count <> 3) then
    Exit(False);
  for Index := 0 to 2 do
  begin
    if Data.Items[Index].JSONType <> jtNumber then
      Exit(False);
    Parts[Index] := Data.Items[Index].AsFloat;
    if IsNan(Parts[Index]) or IsInfinite(Parts[Index]) then
      Exit(False);
  end;
  Value := Vec3(Parts[0], Parts[1], Parts[2]);
  Result := True;
end;

function HasKey(const Keys: TStringArray; const Key: string): boolean;
var
  Known: string;
begin
  for Known in Keys do
    if Known = Key then
      Exit(True);
  Result := False;
end;

function ValidDrapeNumber(Value: double): boolean;
begin
  Result := not IsNan(Value) and (Abs(Value) <= DRAPE_MAX_NUMBER);
end;

function ValidDrapeVector(const Value: TVec3): boolean;
begin
  Result := ValidDrapeNumber(Value.X) and ValidDrapeNumber(Value.Y) and ValidDrapeNumber(Value.Z);
end;

function ValidStrengthen(Factor: double): boolean;
begin
  Result := not IsNan(Factor) and (Factor >= DEFAULT_STRENGTHEN) and (Factor <= DRAPE_MAX_STRENGTHEN);
end;

function ZonePlacementAt(Zone: TBodyZone; const Level: string): TDrapeZonePlacement;
begin
  Result := Default(TDrapeZonePlacement);
  Result.Zone := Zone;
  Result.Level := Level;
  Result.Wrap := True;
end;

// Only what differs from ZonePlacementAt's defaults, past the zone and level
procedure SaveZone(Item: TJSONObject; const Zone: TDrapeZonePlacement);
begin
  Item.Add('zone', BODY_ZONE_NAMES[Zone.Zone]);
  Item.Add('level', Zone.Level);
  if Zone.Around <> 0 then
    Item.Add('around', JSONFloat(Zone.Around));
  if Zone.HasClearance then
    Item.Add('clearance', JSONFloat(Zone.Clearance));
  if Zone.Spin <> 0 then
    Item.Add('spin', JSONFloat(Zone.Spin));
  if not Zone.Wrap then
    Item.Add('wrap', False);
end;

function ReadZone(Item: TJSONObject; out Zone: TDrapeZonePlacement): boolean;
var
  Name: string;
  Found: TBodyZone;
begin
  Zone := ZonePlacementAt(bzTorsoFront, '');
  if not GetJSONString(Item, 'zone', Name) or not BodyZoneOf(Name, Found) or not GetJSONString(Item, 'level', Zone.Level) or
    (Trim(Zone.Level) = '') then
    Exit(False);
  Zone.Zone := Found;
  if Assigned(Item.Find('around')) and (not GetJSONNumber(Item, 'around', Zone.Around) or not ValidDrapeNumber(Zone.Around)) then
    Exit(False);
  if Assigned(Item.Find('spin')) and (not GetJSONNumber(Item, 'spin', Zone.Spin) or not ValidDrapeNumber(Zone.Spin)) then
    Exit(False);
  Zone.HasClearance := Assigned(Item.Find('clearance'));
  if Zone.HasClearance and (not GetJSONNumber(Item, 'clearance', Zone.Clearance) or (Zone.Clearance < 0) or not ValidDrapeNumber(Zone.Clearance)) then
    Exit(False);
  if Assigned(Item.Find('wrap')) then
  begin
    if Item.Find('wrap').JSONType <> jtBoolean then
      Exit(False);
    Zone.Wrap := Item.Booleans['wrap'];
  end;
  Result := True;
end;

function TDrape.SaveToText: string;
var
  Root, Item: TJSONObject;
  List, Edges: TJSONArray;
  Entry: TDrapeItem;
  EdgeKey: string;
begin
  Root := TJSONObject.Create;
  try
    Root.Add('format', DRAPE_FORMAT);
    Root.Add('version', DRAPE_VERSION);
    Root.Add('units', 'mm');
    Root.Add('name', Name);
    FSources.SaveTo(Root);
    Item := TJSONObject.Create;
    Root.Add('body', Item);
    Item.Add('kind', BODY_KIND_NAMES[Body.Kind]);
    if Body.MeasurementFile <> '' then
      Item.Add('measurementFile', Body.MeasurementFile);
    if Body.Size <> '' then
      Item.Add('size', Body.Size);
    if Body.NoArms then
      Item.Add('arms', False);
    Root.Add('gap', JSONFloat(Gap));
    if LayerGap <> DEFAULT_LAYER_GAP then
      Root.Add('layerGap', JSONFloat(LayerGap));
    List := TJSONArray.Create;
    Root.Add('placements', List);
    for Entry in Items do
    begin
      Item := TJSONObject.Create;
      List.Add(Item);
      Item.Add('source', Entry.Piece.SourceId);
      Item.Add('piece', StrToInt(Entry.Piece.PieceKey));
      Item.Add('copy', Entry.Piece.Copy);
      if Entry.InZone then
        SaveZone(Item, Entry.Zone)
      else
      begin
        Item.Add('position', Vec3ToJSON(Entry.Placement.Position));
        Item.Add('rotation', Vec3ToJSON(Entry.Placement.Rotation));
      end;
      if Entry.Layer > 0 then
        Item.Add('layer', Entry.Layer);
      if Entry.Frozen then
        Item.Add('frozen', True);
      if Entry.Strengthen <> DEFAULT_STRENGTHEN then
        Item.Add('strengthen', JSONFloat(Entry.Strengthen));
      if Length(Entry.Attached) > 0 then
      begin
        Edges := TJSONArray.Create;
        Item.Add('attached', Edges);
        for EdgeKey in Entry.Attached do
          Edges.Add(StrToInt(EdgeKey));
      end;
    end;
    Result := JSONToText(Root);
  finally
    FreeAndNil(Root);
  end;
end;

function ReadBody(Data: TJSONData; out Body: TDrapeBody): boolean;
var
  Item: TJSONObject;
  KindText: string;
  Kind: TDrapeBodyKind;
begin
  Body := Default(TDrapeBody);
  if not Assigned(Data) then
    Exit(True);
  if Data.JSONType <> jtObject then
    Exit(False);
  Item := TJSONObject(Data);
  if not GetJSONString(Item, 'kind', KindText) then
    Exit(False);
  Result := False;
  for Kind := Low(TDrapeBodyKind) to High(TDrapeBodyKind) do
    if KindText = BODY_KIND_NAMES[Kind] then
    begin
      Body.Kind := Kind;
      Result := True;
    end;
  GetJSONString(Item, 'measurementFile', Body.MeasurementFile);
  GetJSONString(Item, 'size', Body.Size);
  if Assigned(Item.Find('arms')) then
  begin
    if Item.Find('arms').JSONType <> jtBoolean then
      Exit(False);
    Body.NoArms := not Item.Booleans['arms'];
  end;
end;

function TDrape.LoadFromText(const Text: string; out ErrorMessage: string): boolean;
var
  Root, Item: TJSONObject;
  Data, EdgeList: TJSONData;
  TextValue, EdgeKey: string;
  Version, Index, PieceId, Edge: integer;
  Entry: TDrapeItem;

  function Fail(const Msg: string): boolean;
  begin
    ErrorMessage := Msg;
    Clear;
    Result := False;
  end;

begin
  Clear;
  ErrorMessage := '';
  if not CheckFileSize(Text, DRAPE_MAX_BYTES, rsLimitDrape, ErrorMessage) or not ParseJSONObject(Text, Root, ErrorMessage) then
    Exit(False);
  try
    if not GetJSONString(Root, 'format', TextValue) or (TextValue <> DRAPE_FORMAT) or not GetJSONInteger(Root, 'version', Version) then
      Exit(Fail(rsDrapeWrongFormat));
    if not (UpgradeFile(Root, Version, DrapeFileVersions, TextValue) in [vcCurrent, vcUpgraded]) then
      Exit(Fail(TextValue));
    if not CheckFileLimits(Root, DRAPE_FORMAT, TextValue) then
      Exit(Fail(TextValue));
    if GetJSONString(Root, 'units', TextValue) and (TextValue <> 'mm') then
      Exit(Fail(Format(rsDrapeUnits, [TextValue])));
    GetJSONString(Root, 'name', Name);
    if not FSources.LoadFrom(Root, TextValue) then
      Exit(Fail(TextValue));
    if not ReadBody(Root.Find('body'), Body) then
      Exit(Fail(rsDrapeBadBody));
    if Assigned(Root.Find('gap')) and (not GetJSONNumber(Root, 'gap', Gap) or (Gap < 0) or not ValidDrapeNumber(Gap)) then
      Exit(Fail(Format(rsDrapeBadGap, [DRAPE_MAX_NUMBER])));
    if Assigned(Root.Find('layerGap')) and (not GetJSONNumber(Root, 'layerGap', LayerGap) or (LayerGap < 0) or not ValidDrapeNumber(LayerGap)) then
      Exit(Fail(Format(rsDrapeBadLayerGap, [DRAPE_MAX_NUMBER])));

    Data := Root.Find('placements');
    if Assigned(Data) then
    begin
      if Data.JSONType <> jtArray then
        Exit(Fail(Format(rsDrapeList, ['placements'])));
      for Index := 0 to Data.Count - 1 do
      begin
        if Data.Items[Index].JSONType <> jtObject then
          Exit(Fail(Format(rsDrapeList, ['placements'])));
        Item := TJSONObject(Data.Items[Index]);
        Entry := Default(TDrapeItem);
        if not GetJSONInteger(Item, 'source', Entry.Piece.SourceId) or not GetJSONId(Item, 'piece', PieceId) then
          Exit(Fail(Format(rsDrapeBadPlacement, [Index + 1])));
        Entry.InZone := Assigned(Item.Find('zone'));
        if Entry.InZone then
        begin
          if not ReadZone(Item, Entry.Zone) then
            Exit(Fail(Format(rsDrapeBadZone, [Index + 1])));
        end
        else if not JSONToVec3(Item.Find('position'), Entry.Placement.Position) or not
          JSONToVec3(Item.Find('rotation'), Entry.Placement.Rotation) or not ValidDrapeVector(Entry.Placement.Position) or
          not ValidDrapeVector(Entry.Placement.Rotation) then
          Exit(Fail(Format(rsDrapeBadPlacement, [Index + 1])));
        if not Assigned(FindSource(Entry.Piece.SourceId)) then
          Exit(Fail(Format(rsDrapeUnknownSource, [Index + 1, Entry.Piece.SourceId])));
        Entry.Piece.PieceKey := IntToStr(PieceId);
        if not GetJSONInteger(Item, 'copy', Entry.Piece.Copy) then
          Entry.Piece.Copy := 1;
        if (Entry.Piece.Copy < 1) then
          Exit(Fail(Format(rsDrapeBadPlacement, [Index + 1])));
        if Assigned(Item.Find('layer')) and (not GetJSONInteger(Item, 'layer', Entry.Layer) or (Entry.Layer < 0) or
          (Entry.Layer > DRAPE_MAX_LAYER)) then
          Exit(Fail(Format(rsDrapeBadLayer, [Index + 1, DRAPE_MAX_LAYER])));
        if Assigned(Item.Find('frozen')) then
        begin
          if Item.Find('frozen').JSONType <> jtBoolean then
            Exit(Fail(Format(rsDrapeBadFrozen, [Index + 1])));
          Entry.Frozen := Item.Booleans['frozen'];
        end;
        Entry.Strengthen := DEFAULT_STRENGTHEN;
        if Assigned(Item.Find('strengthen')) and (not GetJSONNumber(Item, 'strengthen', Entry.Strengthen) or not ValidStrengthen(Entry.Strengthen)) then
          Exit(Fail(Format(rsDrapeBadStrengthen, [Index + 1, DRAPE_MAX_STRENGTHEN])));
        if IndexOf(Entry.Piece) >= 0 then
          Exit(Fail(Format(rsDrapeRepeatedPlacement, [Index + 1])));
        EdgeList := Item.Find('attached');
        if Assigned(EdgeList) then
        begin
          if EdgeList.JSONType <> jtArray then
            Exit(Fail(Format(rsDrapeBadAttached, [Index + 1])));
          for Edge := 0 to EdgeList.Count - 1 do
          begin
            if (EdgeList.Items[Edge].JSONType <> jtNumber) or (TJSONNumber(EdgeList.Items[Edge]).NumberType <> ntInteger) or
              (EdgeList.Items[Edge].AsInteger < 1) then
              Exit(Fail(Format(rsDrapeBadAttached, [Index + 1])));
            EdgeKey := IntToStr(EdgeList.Items[Edge].AsInteger);
            if not HasKey(Entry.Attached, EdgeKey) then
              Insert(EdgeKey, Entry.Attached, Length(Entry.Attached));
          end;
        end;
        SetLength(Items, Length(Items) + 1);
        Items[High(Items)] := Entry;
      end;
    end;
    RefreshZones;
    Result := True;
  finally
    FreeAndNil(Root);
  end;
end;

function TDrape.SaveToFile(const AFileName: string; out ErrorMessage: string): boolean;
var
  OldName: string;
begin
  // Paths are stored relative to where the file goes
  OldName := FileName;
  FileName := AFileName;
  Result := WriteTextFileAtomic(AFileName, SaveToText, ErrorMessage);
  if not Result then
    FileName := OldName;
end;

function TDrape.LoadFromFile(const AFileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Clear;
  if not ReadTextFile(AFileName, Text, ErrorMessage) then
    Exit(False);
  Result := LoadFromText(Text, ErrorMessage);
  if Result then
    FileName := AFileName;
end;

function TDrape.FindPiece(const Copy: TDrapePieceCopy; out Piece: TPieceObject): boolean;
var
  Source: TPatternSource;
  Node: TObject;
begin
  Piece := nil;
  Source := FindSource(Copy.SourceId);
  if not Assigned(Source) or not Assigned(Source.Pattern) then
    Exit(False);
  Node := Source.Pattern.FindNode(Copy.PieceKey);
  Result := Node is TPieceObject;
  if Result then
    Piece := TPieceObject(Node);
end;

function TDrape.IndexOf(const Copy: TDrapePieceCopy): integer;
begin
  for Result := 0 to High(Items) do
    if SameCopy(Items[Result].Piece, Copy) then
      Exit;
  Result := -1;
end;

procedure TDrape.Place(const Copy: TDrapePieceCopy; const Placement: TDrapePlacement);
var
  Index: integer;
begin
  Index := IndexOf(Copy);
  if Index < 0 then
  begin
    SetLength(Items, Length(Items) + 1);
    Index := High(Items);
    Items[Index].Piece := Copy;
    Items[Index].Strengthen := DEFAULT_STRENGTHEN;
  end;
  Items[Index].Placement := Placement;
  Items[Index].InZone := False;
end;

procedure TDrape.PlaceInZone(const Copy: TDrapePieceCopy; const Zone: TDrapeZonePlacement);
var
  Index: integer;
begin
  Place(Copy, Default(TDrapePlacement));
  Index := IndexOf(Copy);
  Items[Index].InZone := True;
  Items[Index].Zone := Zone;
  RefreshZones;
end;

function TDrape.NearestZoneLevel(Item: integer; Zone: TBodyZone): string;
var
  Measures: TBodyMeasures;
  Named: string;
  Level, Off, Least: double;
  Point: TZonePoint;
begin
  Result := '';
  BodyMeasures(Measures);
  Least := MaxDouble;
  for Named in ZoneLevelNames(Zone) do
    if ZoneNamedLevel(Measures, Zone, Named, Level) then
    begin
      Point := ZonePoint(Measures, Zone, Level, 0, 0);
      Off := Abs(Dot3(Items[Item].Placement.Position - Point.Ring.Centre, Point.Up));
      if Off < Least then
      begin
        Least := Off;
        Result := '#' + Named;
      end;
    end;
end;

function TDrape.ZonePlacementFor(Item: integer; Zone: TBodyZone): TDrapeZonePlacement;
var
  Level: double;
  Err: string;
begin
  if Items[Item].InZone then
  begin
    Result := Items[Item].Zone;
    Result.Zone := Zone;
    if ZoneLevel(Result, Level, Err) then
      Exit;
  end
  else
    Result := ZonePlacementAt(Zone, '');
  Result.Level := NearestZoneLevel(Item, Zone);
end;

type
  // A level formula's names: the zone's named levels are its variables, and
  // any measurement key is taken, to be looked up when it is worked out
  TLevelNames = class(TNameResolver)
  public
    Zone: TBodyZone;
    function ResolveMeasurement(const Name: string; out Key: string): boolean; override;
    function ResolveVariable(const Name: string; out Id: string): boolean; override;
    function ResolveObject(const Name: string; out Id: string): boolean; override;
    function ResolveProperty(const ObjectId, Prop: string; out CanonicalProp: string): boolean; override;
    function VariableName(const Id: string; out Name: string): boolean; override;
    function ObjectName(const Id: string; out Name: string): boolean; override;
  end;

  // A level formula's values: the body's measurements in mm, and the zone's
  // levels on this body
  TLevelValues = class(TFormulaContext)
  public
    Zone: TBodyZone;
    Measures: TBodyMeasures;
    Measurements: TMeasurementSet;
    SizeIndex: integer;
    function MeasurementValue(const Key: string; out Value: double): boolean; override;
    function VariableValue(const Id: string; out Value: double): boolean; override;
    function PropertyValue(const ObjectId, Prop: string; out Value: double): boolean; override;
  end;

function TLevelNames.ResolveMeasurement(const Name: string; out Key: string): boolean;
begin
  Key := Name;
  Result := True;
end;

function TLevelNames.ResolveVariable(const Name: string; out Id: string): boolean;
var
  Level: string;
begin
  Id := '';
  for Level in ZoneLevelNames(Zone) do
    if SameText(Name, Level) then
    begin
      Id := Level;
      Exit(True);
    end;
  Result := False;
end;

function TLevelNames.ResolveObject(const Name: string; out Id: string): boolean;
begin
  Id := '';
  Result := False;
end;

function TLevelNames.ResolveProperty(const ObjectId, Prop: string; out CanonicalProp: string): boolean;
begin
  CanonicalProp := '';
  Result := False;
end;

function TLevelNames.VariableName(const Id: string; out Name: string): boolean;
begin
  Name := Id;
  Result := True;
end;

function TLevelNames.ObjectName(const Id: string; out Name: string): boolean;
begin
  Name := '';
  Result := False;
end;

function TLevelValues.MeasurementValue(const Key: string; out Value: double): boolean;
var
  Measurement: TMeasurement;
  Index: integer;
begin
  Value := 0;
  Measurement := nil;
  if Assigned(Measurements) then
    Measurement := Measurements.Find(Key);
  if not Assigned(Measurement) then
    Exit(False);
  Index := SizeIndex;
  if Index < 0 then
    Index := Measurements.SizeIndex;
  Result := Measurement.HasValueFor(Index);
  if Result then
    Value := Measurement.ValueFor(Index);
end;

function TLevelValues.VariableValue(const Id: string; out Value: double): boolean;
begin
  Result := ZoneNamedLevel(Measures, Zone, Id, Value);
end;

function TLevelValues.PropertyValue(const ObjectId, Prop: string; out Value: double): boolean;
begin
  Value := 0;
  Result := False;
end;

function TDrape.ZoneLevel(const Zone: TDrapeZonePlacement; out Level: double; out ErrorMessage: string): boolean;
var
  Names: TLevelNames;
  Values: TLevelValues;
  Formula: TFormula;
begin
  Level := 0;
  ErrorMessage := '';
  Names := TLevelNames.Create;
  Values := TLevelValues.Create;
  Formula := TFormula.Create;
  try
    Names.Zone := Zone.Zone;
    Values.Zone := Zone.Zone;
    BodyMeasures(Values.Measures);
    Values.Measurements := BodySet(Values.SizeIndex);
    Result := Formula.Parse(Zone.Level, Names) and Formula.Evaluate(Values, Level);
    if not Result then
      ErrorMessage := Formula.ErrorMessage;
  finally
    FreeAndNil(Formula);
    FreeAndNil(Values);
    FreeAndNil(Names);
  end;
end;

function TDrape.ZoneClearance(const Zone: TDrapeZonePlacement): double;
begin
  if Zone.HasClearance then
    Result := Zone.Clearance
  else
    Result := Gap;
end;

function TDrape.ItemClearance(Index: integer): double;
begin
  Result := ZoneClearance(Items[Index].Zone) + Items[Index].Layer * LayerGap;
end;

// A level that cannot be worked out puts the piece halfway along its zone,
// where it is easy to see, and the problems list says why
function TDrape.ItemZonePoint(Index: integer; const Measures: TBodyMeasures): TZonePoint;
var
  Zone: TDrapeZonePlacement;
  Level, First, Last: double;
  Err: string;
begin
  Zone := Items[Index].Zone;
  if not ZoneLevel(Zone, Level, Err) then
  begin
    ZoneSpan(Measures, Zone.Zone, First, Last);
    Level := (First + Last) / 2;
  end;
  Result := ZonePoint(Measures, Zone.Zone, Level, Zone.Around, ItemClearance(Index));
end;

// The zone point takes the piece's zone origin, so the anchor goes where the
// placement turns it from there
procedure TDrape.RefreshZones;
var
  Measures: TBodyMeasures;
  Index: integer;
  Point: TZonePoint;
  Placement: TDrapePlacement;
  Piece: TPieceObject;
begin
  BodyMeasures(Measures);
  for Index := 0 to High(Items) do
  begin
    if not Items[Index].InZone then
      Continue;
    Point := ItemZonePoint(Index, Measures);
    Placement := FacingPlacement(Point.Position, Point.Normal, Point.Up, Items[Index].Zone.Spin);
    if FindPiece(Items[Index].Piece, Piece) then
      Placement.Position := Placement.Position + PlacementMatrix(Placement).Apply(PieceFramePoint(PieceAnchor(Piece),
        PieceZoneOrigin(Piece), CopyIsMirrored(Piece, Items[Index].Piece.Copy)));
    Items[Index].Placement := Placement;
  end;
end;

function TDrape.ItemWrap(Index: integer; out Wrap: TZoneWrap; out Origin: TVec2): boolean;
var
  Measures: TBodyMeasures;
  Piece: TPieceObject;
begin
  Wrap := Default(TZoneWrap);
  Origin := Vec2(0, 0);
  Result := Items[Index].InZone and Items[Index].Zone.Wrap and FindPiece(Items[Index].Piece, Piece);
  if not Result then
    Exit;
  BodyMeasures(Measures);
  Wrap := ZoneWrap(ItemZonePoint(Index, Measures), ItemClearance(Index), Items[Index].Zone.Spin);
  Origin := PieceZoneOrigin(Piece);
end;

function TDrape.ItemPoints(Index: integer; const Points: TVec2Array): TVec3Array;
var
  Piece: TPieceObject;
  Wrap: TZoneWrap;
  Origin: TVec2;
  Mirrored: boolean;
  Each: integer;
begin
  Result := nil;
  if not FindPiece(Items[Index].Piece, Piece) then
    Exit;
  Mirrored := CopyIsMirrored(Piece, Items[Index].Piece.Copy);
  if not ItemWrap(Index, Wrap, Origin) then
    Exit(PlacePoints(Points, PieceAnchor(Piece), Mirrored, Items[Index].Placement));
  SetLength(Result, Length(Points));
  for Each := 0 to High(Points) do
    Result[Each] := WrapPoint(Wrap, PieceFramePoint(Points[Each], Origin, Mirrored));
end;

procedure TDrape.Unplace(const Copy: TDrapePieceCopy);
var
  Index: integer;
begin
  Index := IndexOf(Copy);
  if Index >= 0 then
    System.Delete(Items, Index, 1);
end;

function TDrape.AttachableEdges(const Copy: TDrapePieceCopy): TStringArray;
var
  Piece: TPieceObject;
  Index: integer;
begin
  Result := nil;
  if not FindPiece(Copy, Piece) then
    Exit;
  for Index := 0 to High(Piece.Path) do
    if Piece.Path[Index].EdgeKey <> Piece.FoldEdgeKey then
      Insert(Piece.Path[Index].EdgeKey, Result, Length(Result));
end;

function TDrape.EdgeName(const Copy: TDrapePieceCopy; const EdgeKey: string): string;
var
  Source: TPatternSource;
  Node: TObject;
begin
  Result := EdgeKey;
  Source := FindSource(Copy.SourceId);
  if not Assigned(Source) or not Assigned(Source.Pattern) then
    Exit;
  Node := Source.Pattern.FindNode(EdgeKey);
  if Node is TEvalNode then
    Result := TEvalNode(Node).DisplayName;
end;

function TDrape.IsAttached(Item: integer; const EdgeKey: string): boolean;
begin
  Result := (Item >= 0) and (Item <= High(Items)) and HasKey(Items[Item].Attached, EdgeKey);
end;

function TDrape.AttachedLines(Item: integer): TVec3Polylines;
var
  Piece: TPieceObject;
  Outline, Points, Mirrored: TVec2Array;
  EdgeKey: string;
  PathIndex, First, Last, Count, Index: integer;
  Fold: TLine2;
begin
  Result := nil;
  if (Item < 0) or (Item > High(Items)) or not FindPiece(Items[Item].Piece, Piece) or (Piece.State <> esValid) then
    Exit;
  Outline := Piece.Outline;
  Count := Length(Outline);
  if (Count < 3) or (Length(Piece.EdgeStarts) <> Length(Piece.Path)) then
    Exit;
  for EdgeKey in Items[Item].Attached do
  begin
    PathIndex := Piece.PathIndexOf(EdgeKey);
    if (PathIndex < 0) or (EdgeKey = Piece.FoldEdgeKey) then
      Continue;
    First := Piece.EdgeStarts[PathIndex];
    if PathIndex < High(Piece.Path) then
      Last := Piece.EdgeStarts[PathIndex + 1]
    else
      Last := Count;
    Points := nil;
    for Index := First to Last do
      Insert(Outline[Index mod Count], Points, Length(Points));
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := ItemPoints(Item, Points);
    if PlacedFoldStart(Piece) >= 0 then
    begin
      Fold := Piece.FoldLine;
      Mirrored := nil;
      for Index := 0 to High(Points) do
        Insert(MirrorPoint(Points[Index], Fold.P1, Fold.P2), Mirrored, Length(Mirrored));
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := ItemPoints(Item, Mirrored);
    end;
  end;
end;

procedure TDrape.SetAttached(Item: integer; const EdgeKey: string; Attach: boolean);
var
  Index: integer;
begin
  if (Item < 0) or (Item > High(Items)) or (IsAttached(Item, EdgeKey) = Attach) then
    Exit;
  if Attach then
    Insert(EdgeKey, Items[Item].Attached, Length(Items[Item].Attached))
  else
    for Index := High(Items[Item].Attached) downto 0 do
      if Items[Item].Attached[Index] = EdgeKey then
        System.Delete(Items[Item].Attached, Index, 1);
end;

function CanPlace(Piece: TPieceObject): boolean;
begin
  Result := (Piece.State = esValid) and (Length(Piece.Outline) > 0);
end;

function TDrape.Unplaced: TDrapePieceCopyArray;
var
  Source: TPatternSource;
  Index, Copy: integer;
  Piece: TPieceObject;
begin
  Result := nil;
  for Source in FSources.Items do
    if Assigned(Source.Pattern) then
      for Index := 0 to Source.Pattern.ObjectCount - 1 do
        if Source.Pattern.Objects[Index] is TPieceObject then
        begin
          Piece := TPieceObject(Source.Pattern.Objects[Index]);
          if CanPlace(Piece) then
            for Copy := 1 to Piece.CutCount do
              if IndexOf(DrapePieceCopy(Source.Id, Piece.Key, Copy)) < 0 then
                Insert(DrapePieceCopy(Source.Id, Piece.Key, Copy), Result, Length(Result));
        end;
end;

function TDrape.PlacedOutline(const Copy: TDrapePieceCopy; out Points: TVec3Array): boolean;
var
  Piece: TPieceObject;
  Index: integer;
begin
  Points := nil;
  Index := IndexOf(Copy);
  Result := (Index >= 0) and FindPiece(Copy, Piece) and CanPlace(Piece);
  if Result then
    Points := ItemPoints(Index, PlacedSeamLine(Piece));
end;

// The run of a seam side on one piece, in the seam's direction, as drafted:
// from the start of its first entry on the piece, through the point halfway
// along it, to the end of its last. False when the side has no entry on the
// piece.
function SideRun(Pattern: TPattern; Seam: TSeamObject; Piece: TPieceObject; OnSideB: boolean; out First, Middle, Last: TVec2): boolean;
var
  Side: TSeamSide;
  Entry: TSeamEntry;
  Edges: array of TEdgeObject;
  Forward: array of boolean;
  Node: TObject;
  Index: integer;
  Total, Along: double;

  function PointOn(EdgeIndex: integer; Distance: double): TVec2;
  begin
    if Forward[EdgeIndex] then
      Result := Edges[EdgeIndex].PointAtLength(Distance)
    else
      Result := Edges[EdgeIndex].PointAtLength(Edges[EdgeIndex].Length - Distance);
  end;

begin
  First := Vec2(0, 0);
  Middle := First;
  Last := First;
  if OnSideB then
    Side := Seam.SideB
  else
    Side := Seam.SideA;
  Edges := nil;
  Forward := nil;
  Total := 0;
  for Entry in Side do
    if Entry.PieceKey = Piece.Key then
    begin
      Node := Pattern.FindNode(Entry.EdgeKey);
      if not (Node is TEdgeObject) then
        Continue;
      Insert(TEdgeObject(Node), Edges, Length(Edges));
      Insert(Seam.RunsForward(Piece, Entry, OnSideB), Forward, Length(Forward));
      Total := Total + TEdgeObject(Node).Length;
    end;
  if Length(Edges) = 0 then
    Exit(False);
  First := PointOn(0, 0);
  Last := PointOn(High(Edges), Edges[High(Edges)].Length);
  Along := Total / 2;
  for Index := 0 to High(Edges) do
  begin
    if (Along <= Edges[Index].Length) or (Index = High(Edges)) then
    begin
      Middle := PointOn(Index, Min(Along, Edges[Index].Length));
      Break;
    end;
    Along := Along - Edges[Index].Length;
  end;
  Result := True;
end;

function SideHasPiece(const Side: TSeamSide; const PieceKey: string): boolean;
var
  Entry: TSeamEntry;
begin
  for Entry in Side do
    if Entry.PieceKey = PieceKey then
      Exit(True);
  Result := False;
end;

function TDrape.FindPartner(const Copy: TDrapePieceCopy; Seam: TSeamObject; out OnSideB: boolean; out PartnerIndex: integer): boolean;
var
  Piece, Partner: TPieceObject;
  Other: TSeamSide;
  Entry: TSeamEntry;
  Candidate: TDrapePieceCopy;
  Index: integer;
  Mirrored: boolean;
begin
  PartnerIndex := -1;
  OnSideB := False;
  if not FindPiece(Copy, Piece) or not CanPlace(Piece) then
    Exit(False);
  OnSideB := SideHasPiece(Seam.SideB, Piece.Key) and not SideHasPiece(Seam.SideA, Piece.Key);
  if not SideHasPiece(Seam.SideA, Piece.Key) and not OnSideB then
    Exit(False);
  if OnSideB then
    Other := Seam.SideA
  else
    Other := Seam.SideB;
  Mirrored := CopyIsMirrored(Piece, Copy.Copy);
  // A placed copy of the other side, preferring one on the same side of the
  // body (left with left) as a seam joins
  for Entry in Other do
    for Index := 0 to High(Items) do
    begin
      Candidate := Items[Index].Piece;
      if (Candidate.SourceId <> Copy.SourceId) or (Candidate.PieceKey <> Entry.PieceKey) or SameCopy(Candidate, Copy) then
        Continue;
      if not FindPiece(Candidate, Partner) or not CanPlace(Partner) then
        Continue;
      if (PartnerIndex < 0) or ((CopyIsMirrored(Partner, Candidate.Copy) = Mirrored) and
        (CopyIsMirrored(Partner, Items[PartnerIndex].Piece.Copy) <> Mirrored)) then
        PartnerIndex := Index;
    end;
  Result := PartnerIndex >= 0;
end;

function TDrape.AlignToSeam(const Copy: TDrapePieceCopy; Seam: TSeamObject; Folded: boolean; out Placement: TDrapePlacement): boolean;
var
  Piece, Partner: TPieceObject;
  OnSideB, Mirrored, PartnerMirrored: boolean;
  PartnerIndex: integer;
  EdgeStart, EdgeMiddle, EdgeEnd, PartnerStart, PartnerMiddle, PartnerEnd, PartnerAnchor: TVec2;
  Partnered: TDrapePlacement;
  Pattern: TPattern;
begin
  Placement := Default(TDrapePlacement);
  if not FindPartner(Copy, Seam, OnSideB, PartnerIndex) or not FindPiece(Copy, Piece) or not FindPiece(Items[PartnerIndex].Piece, Partner) then
    Exit(False);
  Pattern := FindSource(Copy.SourceId).Pattern;
  if not SideRun(Pattern, Seam, Piece, OnSideB, EdgeStart, EdgeMiddle, EdgeEnd) or not SideRun(Pattern, Seam, Partner, not
    OnSideB, PartnerStart, PartnerMiddle, PartnerEnd) then
    Exit(False);
  Mirrored := CopyIsMirrored(Piece, Copy.Copy);
  Partnered := Items[PartnerIndex].Placement;
  PartnerMirrored := CopyIsMirrored(Partner, Items[PartnerIndex].Piece.Copy);
  PartnerAnchor := PieceAnchor(Partner);
  Placement := AlignedPlacement(PlacePoint(PartnerStart, PartnerAnchor, PartnerMirrored, Partnered),
    PlacePoint(PartnerEnd, PartnerAnchor, PartnerMirrored, Partnered),
    PlacePoint(PolygonMiddle(PlacedSeamLine(Partner)), PartnerAnchor, PartnerMirrored, Partnered), PlacedNormal(Partnered),
    EdgeStart, EdgeEnd, PolygonMiddle(PlacedSeamLine(Piece)), PieceAnchor(Piece), Mirrored, Gap, Folded);
  Result := True;
end;

function IsDart(Seam: TSeamObject; const PieceKey: string): boolean;
begin
  Result := SideHasPiece(Seam.SideA, PieceKey) and SideHasPiece(Seam.SideB, PieceKey);
end;

function TDrape.AlignableSeams(const Copy: TDrapePieceCopy): TSeamObjectArray;
var
  Source: TPatternSource;
  Index, PartnerIndex: integer;
  Seam: TSeamObject;
  OnSideB: boolean;
begin
  Result := nil;
  Source := FindSource(Copy.SourceId);
  if not Assigned(Source) or not Assigned(Source.Pattern) then
    Exit;
  for Index := 0 to Source.Pattern.ObjectCount - 1 do
    if Source.Pattern.Objects[Index] is TSeamObject then
    begin
      Seam := TSeamObject(Source.Pattern.Objects[Index]);
      if (Seam.State = esValid) and Seam.UsesPiece(Copy.PieceKey) and not IsDart(Seam, Copy.PieceKey) and
        FindPartner(Copy, Seam, OnSideB, PartnerIndex) then
        Insert(Seam, Result, Length(Result));
    end;
end;

function TDrape.SeamLinks: TDrapeSeamLinkArray;
var
  ItemIndex, PartnerIndex, Index: integer;
  Copy: TDrapePieceCopy;
  Seam: TSeamObject;
  Piece, Partner: TPieceObject;
  OnSideB: boolean;
  Pattern: TPattern;
  Own, Theirs: TVec2Array;
  From, Onto: TVec3Array;
  Link: TDrapeSeamLink;
begin
  Result := nil;
  for ItemIndex := 0 to High(Items) do
  begin
    Copy := Items[ItemIndex].Piece;
    if not FindPiece(Copy, Piece) then
      Continue;
    Pattern := FindSource(Copy.SourceId).Pattern;
    for Seam in AlignableSeams(Copy) do
    begin
      // Once per seam and pair: from the copy on side A
      if not FindPartner(Copy, Seam, OnSideB, PartnerIndex) or OnSideB or not FindPiece(Items[PartnerIndex].Piece, Partner) then
        Continue;
      SetLength(Own, 3);
      SetLength(Theirs, 3);
      if not SideRun(Pattern, Seam, Piece, False, Own[0], Own[1], Own[2]) or not SideRun(Pattern, Seam, Partner, True, Theirs[0], Theirs[1], Theirs[2]) then
        Continue;
      From := ItemPoints(ItemIndex, Own);
      Onto := ItemPoints(PartnerIndex, Theirs);
      for Index := 0 to 2 do
      begin
        Link.Seam := Seam;
        Link.Item := ItemIndex;
        Link.From := From[Index];
        Link.Onto := Onto[Index];
        Insert(Link, Result, Length(Result));
      end;
    end;
  end;
end;

function TDrape.LongestPlacedSeam(const Copy: TDrapePieceCopy; out Seam: TSeamObject; out Length: double): boolean;
var
  Source: TPatternSource;
  Index: integer;
  Candidate: TSeamObject;
  Placement: TDrapePlacement;
begin
  Seam := nil;
  Length := 0;
  Source := FindSource(Copy.SourceId);
  if not Assigned(Source) or not Assigned(Source.Pattern) then
    Exit(False);
  for Index := 0 to Source.Pattern.ObjectCount - 1 do
    if Source.Pattern.Objects[Index] is TSeamObject then
    begin
      Candidate := TSeamObject(Source.Pattern.Objects[Index]);
      // A dart joins a piece to itself, which places nothing
      if not Candidate.UsesPiece(Copy.PieceKey) or (Candidate.State <> esValid) then
        Continue;
      if IsDart(Candidate, Copy.PieceKey) then
        Continue;
      if (Candidate.LengthA > Length) and AlignToSeam(Copy, Candidate, False, Placement) then
      begin
        Seam := Candidate;
        Length := Candidate.LengthA;
      end;
    end;
  Result := Assigned(Seam);
end;

// How far below a fold piece's highest point its fold starts, as drafted: a
// front's neckline dips more than a back's. 0 for a piece not on a fold.
function NecklineDip(Piece: TPieceObject): double;
var
  Point: TVec2;
  Highest: double;
begin
  Result := 0;
  if PlacedFoldStart(Piece) < 0 then
    Exit;
  Highest := Infinity;
  for Point in Piece.Outline do
    Highest := Min(Highest, Point.Y);
  Result := Min(Piece.FoldLine.P1.Y, Piece.FoldLine.P2.Y) - Highest;
end;

function TDrape.GuessFirstPieces: integer;
const
  // mm a neckline dips by, at least, to tell a front from a back
  FRONT_DIP = 20;
var
  Source: TPatternSource;
  Copy, Largest: TDrapePieceCopy;
  Item: TDrapeItem;
  Piece: TPieceObject;
  LargestArea, Deepest: double;
  Placed: boolean;
  Turn, Height, Depth: double;
  Placement: TDrapePlacement;
begin
  Result := 0;
  GuessFrame(Height, Depth);
  for Source in FSources.Items do
  begin
    Placed := False;
    for Item in Items do
      Placed := Placed or (Item.Piece.SourceId = Source.Id);
    if Placed then
      Continue;
    // The front goes first: the piece whose neckline dips most, else the
    // largest
    LargestArea := 0;
    Deepest := FRONT_DIP;
    Largest := Default(TDrapePieceCopy);
    for Copy in Unplaced do
      if (Copy.SourceId = Source.Id) and (Copy.Copy = 1) and FindPiece(Copy, Piece) and (Abs(Piece.Area) > 0) and
        ((NecklineDip(Piece) > Deepest) or ((Deepest = FRONT_DIP) and (Abs(Piece.Area) > LargestArea))) then
      begin
        LargestArea := Abs(Piece.Area);
        Deepest := Max(Deepest, NecklineDip(Piece));
        Largest := Copy;
      end;
    if (LargestArea <= 0) or not FindPiece(Largest, Piece) then
      Continue;
    // Turned about Y so the grainline points up
    Turn := 0;
    if (Piece.GrainKind <> gkNone) and (Piece.Grainline.Length > EPSILON) then
      Turn := Piece.Grainline.Angle - 90;
    Placement := UprightPlacement(Vec3(0, -(Depth + Gap), Height));
    Placement.Rotation := Vec3(0, Turn, 0);
    // Its zone origin, the fold on a fold, on the body's centre line, so the
    // strip's mirrored pairs lie either side of the body alike
    Placement.Position.X := -PlacePoint(PieceZoneOrigin(Piece), PieceAnchor(Piece), False, Placement).X;
    Place(Largest, Placement);
    Inc(Result);
  end;
end;

function TDrape.GuessAlongSeams: integer;
var
  Copy, Best: TDrapePieceCopy;
  Seam, BestSeam: TSeamObject;
  SeamLength, BestLength: double;
  Placement: TDrapePlacement;
  Piece: TPieceObject;
begin
  Result := 0;
  repeat
    BestLength := 0;
    BestSeam := nil;
    Best := Default(TDrapePieceCopy);
    // The other of a mirrored pair follows its partner (GuessMirroredCopies)
    for Copy in Unplaced do
      if FindPiece(Copy, Piece) and not CopyIsMirrored(Piece, Copy.Copy) and LongestPlacedSeam(Copy, Seam, SeamLength) and
        (SeamLength > BestLength) then
      begin
        BestLength := SeamLength;
        BestSeam := Seam;
        Best := Copy;
      end;
    if not Assigned(BestSeam) or not AlignToSeam(Best, BestSeam, False, Placement) then
      Break;
    Place(Best, Placement);
    Inc(Result);
  until False;
end;

function TDrape.GuessMirroredCopies: integer;
var
  Copy: TDrapePieceCopy;
  Piece: TPieceObject;
  Partner: integer;
begin
  Result := 0;
  for Copy in Unplaced do
    if FindPiece(Copy, Piece) and CopyIsMirrored(Piece, Copy.Copy) then
    begin
      Partner := IndexOf(DrapePieceCopy(Copy.SourceId, Copy.PieceKey, Copy.Copy - 1));
      if Partner >= 0 then
      begin
        Place(Copy, MirroredPlacement(Items[Partner].Placement));
        Inc(Result);
      end;
    end;
end;

function TDrape.GuessRest: integer;
var
  Copy: TDrapePieceCopy;
  Piece: TPieceObject;
  Across, Height, Depth: double;
  Extent: TVec2;
begin
  Result := 0;
  GuessFrame(Height, Depth);
  Across := GUESS_ROW_SIDE;
  for Copy in Unplaced do
    if FindPiece(Copy, Piece) then
    begin
      Extent := PointsExtent(PlacedSeamLine(Piece));
      Place(Copy, UprightPlacement(Vec3(-(Across + Extent.X / 2), -(Depth + Gap), Height)));
      Across := Across + Extent.X + GUESS_ROW_STEP;
      Inc(Result);
    end;
end;

function TDrape.StripFacing(Index: integer): double;
begin
  Result := Dot3(PlacedNormal(Items[Index].Placement), Vec3(0, -1, 0));
end;

function TDrape.StripSlot(Index: integer; out Zone: TDrapeZonePlacement; out Height: double): boolean;
const
  // Degrees either side of a zone's centre that are its
  ZONE_HALF = 45;
  QUARTER = 90;
  HALF = 180;
var
  Piece: TPieceObject;
  Placement: TDrapePlacement;
  Origin, Across, Up: TVec3;
  Measures: TBodyMeasures;
  Angle, Facing, Rounded: double;
begin
  Zone := Default(TDrapeZonePlacement);
  Height := 0;
  Placement := Items[Index].Placement;
  Facing := StripFacing(Index);
  Result := FindPiece(Items[Index].Piece, Piece) and (Abs(Facing) > 1 - EPSILON);
  if not Result then
    Exit;
  Origin := PlacePoint(PieceZoneOrigin(Piece), PieceAnchor(Piece), CopyIsMirrored(Piece, Items[Index].Piece.Copy), Placement);
  Height := Origin.Z;
  BodyMeasures(Measures);
  // As far round the body from the front's centre as across the strip
  Angle := WrapAround(ZoneWrap(ZonePoint(Measures, bzTorsoFront, Height, 0, Gap), Gap, 0), Origin.X);
  Rounded := Angle;
  if Abs(Angle) <= ZONE_HALF then
    Zone.Zone := bzTorsoFront
  else if (Angle > ZONE_HALF) and (Angle <= HALF - ZONE_HALF) then
  begin
    Zone.Zone := bzTorsoLeft;
    Angle := Angle - QUARTER;
  end
  else if (Angle < -ZONE_HALF) and (Angle >= ZONE_HALF - HALF) then
  begin
    Zone.Zone := bzTorsoRight;
    Angle := Angle + QUARTER;
  end
  else
  begin
    Zone.Zone := bzTorsoBack;
    Angle := Angle - HALF * Sign(Angle);
  end;
  Zone.Around := Round(Angle * 10) / 10;
  // A fold is the centre front or the centre back
  if PlacedFoldStart(Piece) >= 0 then
  begin
    Zone.Around := 0;
    if Abs(Rounded) <= QUARTER then
      Zone.Zone := bzTorsoFront
    else
      Zone.Zone := bzTorsoBack;
  end;
  Across := PlacementMatrix(Placement).Apply(Vec3(1, 0, 0));
  Up := PlacementMatrix(Placement).Apply(Vec3(0, 0, 1));
  // About the horizontal, each point stays as far across the strip, so a
  // seam stays beside its partner
  if (Facing < 0) and (Up.Z >= 0) then
    Across := Vec3(-Across.X, -Across.Y, Across.Z)
  else if Facing < 0 then
    Across := Vec3(Across.X, -Across.Y, -Across.Z);
  // The turn in the strip's plane, seen from the front, as WrapPoint takes
  // its spin
  Zone.Spin := Round(RadToDeg(ArcTan2(Across.Z, Across.X)) * 10) / 10;
  Zone.Wrap := True;
end;

// The spin that hangs a piece's grainline straight down the body, as a piece
// hangs in a garment; none for a piece without one
function GrainSpin(Piece: TPieceObject; Mirrored: boolean): double;
const
  HALF = 180;
var
  Grain: TVec3;
begin
  Result := 0;
  if (Piece.GrainKind = gkNone) or (Piece.Grainline.Length <= EPSILON) then
    Exit;
  Grain := PieceFramePoint(Piece.Grainline.P2, Piece.Grainline.P1, Mirrored);
  Result := RadToDeg(ArcTan2(Grain.X, Grain.Z));
  // Either end of the grainline may point up
  if Result > HALF / 2 then
    Result := Result - HALF
  else if Result <= -HALF / 2 then
    Result := Result + HALF;
  Result := Round(Result * 10) / 10;
end;

// A piece's seam line as wrapped, unrolled flat: across the body as X and
// height as Z, its zone origin at Height and turned by Spin
function SpunOutline(Piece: TPieceObject; Mirrored: boolean; Spin, Height: double): TVec3Array;
var
  Seam: TVec2Array;
  Frame: TVec3;
  Each: integer;
  Turn: double;
begin
  Turn := DegToRad(Spin);
  Seam := PlacedSeamLine(Piece);
  Result := nil;
  SetLength(Result, Length(Seam));
  for Each := 0 to High(Seam) do
  begin
    Frame := PieceFramePoint(Seam[Each], PieceZoneOrigin(Piece), Mirrored);
    Result[Each] := Vec3(Frame.X * Cos(Turn) - Frame.Z * Sin(Turn), 0, Height + Frame.X * Sin(Turn) + Frame.Z * Cos(Turn));
  end;
end;

// How long a level line at height Z is inside the polygons, in the XZ plane:
// the fabric along it, without darts or the gaps between pieces
function InsideAcross(const Polygons: array of TVec3Array; Z: double): double;
var
  Polygon: TVec3Array;
  Crossings: array of double;
  Each, Next, Swap: integer;
  Share, Hold: double;
begin
  Result := 0;
  for Polygon in Polygons do
  begin
    Crossings := nil;
    for Each := 0 to High(Polygon) do
    begin
      Next := (Each + 1) mod Length(Polygon);
      if (Polygon[Each].Z > Z) <> (Polygon[Next].Z > Z) then
      begin
        Share := (Z - Polygon[Each].Z) / (Polygon[Next].Z - Polygon[Each].Z);
        Insert(Polygon[Each].X + (Polygon[Next].X - Polygon[Each].X) * Share, Crossings, Length(Crossings));
      end;
    end;
    for Each := 1 to High(Crossings) do
      for Swap := Each downto 1 do
        if Crossings[Swap] < Crossings[Swap - 1] then
        begin
          Hold := Crossings[Swap];
          Crossings[Swap] := Crossings[Swap - 1];
          Crossings[Swap - 1] := Hold;
        end;
    Each := 0;
    while Each < High(Crossings) do
    begin
      Result := Result + Crossings[Each + 1] - Crossings[Each];
      Inc(Each, 2);
    end;
  end;
end;

// The zone's named level nearest Height, and how far from it: '#bust - 12'
function NearestLevelText(const Measures: TBodyMeasures; Zone: TBodyZone; Height: double): string;
var
  Named, Best: string;
  Level, Nearest, Off: double;
begin
  Best := '';
  Nearest := 0;
  for Named in ZoneLevelNames(Zone) do
    if ZoneNamedLevel(Measures, Zone, Named, Level) and ((Best = '') or (Abs(Height - Level) < Abs(Height - Nearest))) then
    begin
      Best := Named;
      Nearest := Level;
    end;
  Off := Round(Height - Nearest);
  if Off > 0 then
    Result := Format('#%s + %s', [Best, FormatFloat('0', Off)])
  else if Off < 0 then
    Result := Format('#%s - %s', [Best, FormatFloat('0', -Off)])
  else
    Result := '#' + Best;
end;

procedure TDrape.WrapStrip(const Copies: TDrapePieceCopyArray);
const
  // mm between the level lines across the strip, which is also the step the
  // strip is moved up or down by
  ROW_STEP = 10;
  ARMPIT_LEVEL = 'armpit';
  // The most the share of the girth may vary by (its variance) along a
  // source's pieces for them to be wrapped: more is a flared piece, such as
  // a circle skirt, that hangs as a cone rather than round a ring
  MOST_SPREAD = 0.05;
var
  Each, Index, Row, Rows, Steps, Step, OnBody, Best, Armpit: integer;
  Copy: TDrapePieceCopy;
  Piece: TPieceObject;
  Zones: array of TDrapeZonePlacement;
  Heights, Girths, Fabric: array of double;
  Slotted: array of boolean;
  Polygons: array of TVec3Array;
  Measures: TBodyMeasures;
  Source: TPatternSource;
  First, Last, Bottom, Top, Move, Share, Cost, BestCost, Off, Level, Waist, Depth, Natural: double;
  LowestOrigin, HighestOrigin: double;
  Wraps: boolean;
  Point: TVec3;
begin
  Zones := nil;
  Heights := nil;
  Slotted := nil;
  SetLength(Zones, Length(Copies));
  SetLength(Heights, Length(Copies));
  SetLength(Slotted, Length(Copies));
  // Every slot is read from the strip before any piece leaves it
  for Each := 0 to High(Copies) do
  begin
    Index := IndexOf(Copies[Each]);
    Slotted[Each] := (Index >= 0) and StripSlot(Index, Zones[Each], Heights[Each]) and FindPiece(Copies[Each], Piece);
    if not Slotted[Each] then
      Continue;
    // Its grain hanging straight, and its top at 0: a source's pieces hang
    // from one line, as a skirt's from the waist
    Zones[Each].Spin := GrainSpin(Piece, CopyIsMirrored(Piece, Copies[Each].Copy));
    Heights[Each] := 0;
    for Point in SpunOutline(Piece, CopyIsMirrored(Piece, Copies[Each].Copy), Zones[Each].Spin, 0) do
      Heights[Each] := Min(Heights[Each], -Point.Z);
  end;
  // The body's girth at each step up the torso
  BodyMeasures(Measures);
  ZoneSpan(Measures, bzTorsoFront, First, Last);
  GuessFrame(Waist, Depth);
  Steps := Floor((Last - First) / ROW_STEP) + 1;
  Girths := nil;
  SetLength(Girths, Steps);
  Armpit := Steps;
  if ZoneNamedLevel(Measures, bzTorsoFront, ARMPIT_LEVEL, Level) then
    Armpit := Ceil((Level - First) / ROW_STEP);
  for Step := 0 to Steps - 1 do
    Girths[Step] := ZoneWrap(ZonePoint(Measures, bzTorsoFront, First + Step * ROW_STEP, 0, 0), 0, 0).Perimeter;
  // Each source's strip runs from the centre front to the centre back. A
  // line round the body through its pieces, level once each is wrapped,
  // holds fabric in step with the body's girth at its height: the share of
  // the girth the pieces cover, and some ease. The pieces move up or down
  // together to where that share is most even with every zone origin on the
  // torso, the nearest the waist first. Below
  // the torso a piece hangs round the legs together, about as wide as the
  // torso's foot; above it, round the neck. Above the armpits only too much
  // fabric counts: there the arms fill a bodice's armholes.
  for Source in FSources.Items do
  begin
    Polygons := nil;
    Bottom := MaxDouble;
    Top := -MaxDouble;
    LowestOrigin := MaxDouble;
    HighestOrigin := -MaxDouble;
    for Each := 0 to High(Copies) do
    begin
      Copy := Copies[Each];
      if not Slotted[Each] or (Copy.SourceId <> Source.Id) or not FindPiece(Copy, Piece) then
        Continue;
      LowestOrigin := Min(LowestOrigin, Heights[Each]);
      HighestOrigin := Max(HighestOrigin, Heights[Each]);
      Insert(SpunOutline(Piece, CopyIsMirrored(Piece, Copy.Copy), Zones[Each].Spin, Heights[Each]), Polygons,
        Length(Polygons));
      for Point in Polygons[High(Polygons)] do
      begin
        Bottom := Min(Bottom, Point.Z);
        Top := Max(Top, Point.Z);
      end;
    end;
    if Length(Polygons) = 0 then
      Continue;
    Rows := Floor((Top - Bottom) / ROW_STEP);
    Fabric := nil;
    SetLength(Fabric, Rows);
    for Row := 0 to Rows - 1 do
      Fabric[Row] := InsideAcross(Polygons, Bottom + (Row + 0.5) * ROW_STEP);
    Best := 0;
    Off := 0;
    // The move that puts the pieces' middle at the waist
    Natural := Waist - (Bottom + Top) / 2;
    BestCost := MaxDouble;
    // Some of the pieces stay on the torso
    for Step := 1 - Rows to Steps - 1 do
    begin
      // The pieces' row Row is at girth step Row + Step
      Share := 0;
      OnBody := 0;
      for Row := 0 to Rows - 1 do
        if Fabric[Row] > 0 then
        begin
          Share := Share + Fabric[Row] / Girths[EnsureRange(Row + Step, 0, Steps - 1)];
          Inc(OnBody);
        end;
      Move := First + Step * ROW_STEP - (Bottom + 0.5 * ROW_STEP);
      if (OnBody = 0) or (LowestOrigin + Move < First) or (HighestOrigin + Move > Last) then
        Continue;
      Share := Share / OnBody;
      Cost := 0;
      for Row := 0 to Rows - 1 do
        if Fabric[Row] > 0 then
        begin
          Level := Fabric[Row] / Girths[EnsureRange(Row + Step, 0, Steps - 1)] - Share;
          if (Row + Step < Armpit) or (Level > 0) then
            Cost := Cost + Sqr(Level);
        end;
      Cost := Cost / OnBody;
      if (Cost < BestCost - EPSILON) or ((Abs(Cost - BestCost) <= EPSILON) and (Abs(Move - Natural) < Abs(Off - Natural))) then
      begin
        BestCost := Cost;
        Best := Step;
        Off := Move;
      end;
    end;
    // A source that does not fit round the torso stays a flat strip, for
    // the user to place
    Wraps := BestCost <= MOST_SPREAD;
    Move := First + Best * ROW_STEP - (Bottom + 0.5 * ROW_STEP);
    for Each := 0 to High(Copies) do
      if Slotted[Each] and (Copies[Each].SourceId = Source.Id) then
      begin
        Heights[Each] := Heights[Each] + Move;
        Slotted[Each] := Wraps;
      end;
  end;
  for Each := 0 to High(Copies) do
    if Slotted[Each] then
    begin
      Zones[Each].Level := NearestLevelText(Measures, Zones[Each].Zone, Heights[Each]);
      PlaceInZone(Copies[Each], Zones[Each]);
    end;
end;

function TDrape.GuessPlacements: integer;
var
  Step: integer;
  Before, Strip: TDrapePieceCopyArray;
  Copy: TDrapePieceCopy;
begin
  Before := Unplaced;
  Result := GuessFirstPieces;
  repeat
    Step := GuessAlongSeams + GuessMirroredCopies;
    Inc(Result, Step);
  until Step = 0;
  // On a body the strip goes round it; the pieces sewn to none stay in
  // their row beside it
  Strip := nil;
  for Copy in Before do
    if IndexOf(Copy) >= 0 then
      Insert(Copy, Strip, Length(Strip));
  Inc(Result, GuessRest);
  if Body.Kind <> bkNone then
    WrapStrip(Strip);
end;

function TDrape.Problems: TDrapeProblemArray;

  procedure Add(const AText: string; Item: integer);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Text := AText;
    Result[High(Result)].Item := Item;
  end;

  procedure ZoneProblems(Item: integer; const FileText, PieceText: string);
  var
    Zone: TDrapeZonePlacement;
    Measures: TBodyMeasures;
    Level, First, Last: double;
    Err, ZoneName: string;
  begin
    Zone := Items[Item].Zone;
    ZoneName := BODY_ZONE_NAMES[Zone.Zone];
    if Body.Kind = bkNone then
      Add(Format(rsDrapeZoneNoBody, [FileText, PieceText, ZoneName]), Item)
    else if Body.NoArms and ZoneOnArm(Zone.Zone) then
      Add(Format(rsDrapeZoneNoArms, [FileText, PieceText, ZoneName]), Item);
    if not ZoneLevel(Zone, Level, Err) then
    begin
      Add(Format(rsDrapeZoneLevel, [FileText, PieceText, Zone.Level, Err]), Item);
      Exit;
    end;
    BodyMeasures(Measures);
    ZoneSpan(Measures, Zone.Zone, First, Last);
    if (Level < First - ZONE_SPAN_SLACK) or (Level > Last + ZONE_SPAN_SLACK) then
      Add(Format(rsDrapeZoneOutside, [FileText, PieceText, FormatFloat('0', Level), ZoneName, FormatFloat('0', First),
        FormatFloat('0', Last)]), Item);
  end;

var
  Source: TPatternSource;
  Index, PieceCount: integer;
  Piece: TPieceObject;
  Copy: TDrapePieceCopy;
  SizeSet: TMeasurementSet;
  Edges: TStringArray;
  EdgeKey: string;
begin
  Result := nil;
  if FBodyError <> '' then
    Add(Format(rsDrapeBodyProblem, [FBodyError]), -1);
  if (Body.Kind <> bkNone) and (Body.Size <> '') then
  begin
    if Body.MeasurementFile <> '' then
      SizeSet := FBodySet
    else if Sources.Count > 0 then
      SizeSet := Sources[0].Measurements
    else
      SizeSet := nil;
    if Assigned(SizeSet) and (SizeSet.IndexOfSize(Body.Size) < 0) then
      Add(Format(rsDrapeBodySize, [Body.Size]), -1);
  end;
  for Source in FSources.Items do
    if Source.LoadError <> '' then
      Add(Format(rsDrapeSourceProblem, [ExtractFileName(Source.PatternFile), Source.LoadError]), -1)
    else if Assigned(Source.Pattern) then
    begin
      PieceCount := 0;
      for Index := 0 to Source.Pattern.ObjectCount - 1 do
        if Source.Pattern.Objects[Index] is TPieceObject then
        begin
          Inc(PieceCount);
          Piece := TPieceObject(Source.Pattern.Objects[Index]);
          if not CanPlace(Piece) then
            Add(Format(rsDrapePieceFailing, [ExtractFileName(Source.PatternFile), Piece.DisplayName, Piece.Message]), -1);
        end;
      if PieceCount = 0 then
        Add(Format(rsDrapeNoPieces, [ExtractFileName(Source.PatternFile)]), -1);
    end;
  for Index := 0 to High(Items) do
  begin
    Source := FindSource(Items[Index].Piece.SourceId);
    if not Assigned(Source) or not Assigned(Source.Pattern) then
      Continue;
    if not FindPiece(Items[Index].Piece, Piece) then
      Add(Format(rsDrapePieceGone, [ExtractFileName(Source.PatternFile), Items[Index].Piece.PieceKey]), Index)
    else
    begin
      if Items[Index].Piece.Copy > Piece.CutCount then
        Add(Format(rsDrapeExtraCopy, [ExtractFileName(Source.PatternFile), Piece.DisplayName, Piece.CutCount, Items[Index].Piece.Copy]), Index);
      Edges := AttachableEdges(Items[Index].Piece);
      for EdgeKey in Items[Index].Attached do
        if not HasKey(Edges, EdgeKey) then
          Add(Format(rsDrapeAttachedGone, [ExtractFileName(Source.PatternFile), Piece.DisplayName, EdgeKey]), Index);
      if Items[Index].InZone then
        ZoneProblems(Index, ExtractFileName(Source.PatternFile), Piece.DisplayName);
    end;
  end;
  for Copy in Unplaced do
    if FindPiece(Copy, Piece) then
      Add(Format(rsDrapeUnplaced, [ExtractFileName(FindSource(Copy.SourceId).PatternFile), Piece.DisplayName, Copy.Copy, Piece.CutCount]), -1);
end;

end.
