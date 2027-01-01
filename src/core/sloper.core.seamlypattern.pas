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

// Opens a Seamly2D or Valentina pattern (.sm2d, .val) as one of ours that still
// follows the measurements. Each of their tools becomes operations we have, in
// the order they were drawn. What cannot be carried over is left out, with what
// is built on it, and the report says so. The plan, with the tools each step
// brings, is documents/design/seamly-import.md. No LCL dependency.
unit Sloper.Core.SeamlyPattern;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Catalogue, Sloper.Core.Pattern;

type
  TSeamlyPatternReport = record
    // Names that had to change, as "A' -> A_"
    Renamed: TStringArray;
    // What was left out, each with why
    LeftOut: TStringArray;
    // What the user should check
    Notes: TStringArray;
    // Objects in error once worked out, looked for only when no measurement is
    // missing, as then nearly all are
    Problems: TStringArray;
    // Keys the pattern reads that its measurements do not have
    Missing: TStringArray;
    // The measurement file as the pattern names it, or ''
    MeasurementFile: string;
  end;

// Replaces the pattern's contents with those of a file's Text. With
// Pattern.Measurements set, crossings are chosen as Seamly2D chooses them at
// those values. The pattern's own measurement file is left for the caller to
// name. On failure the pattern is left empty and ErrorMessage says why.
function ImportSeamlyPattern(const Text: string; Catalogue: TCatalogue; Pattern: TPattern; out Report: TSeamlyPatternReport;
  out ErrorMessage: string): boolean;
// The name alone of a file theirs names, which may have either system's separators
function FileNameIn(const Path: string): string;
// The measurement file an imported pattern names when it is beside the pattern,
// or ''. Only its name is used: a pattern from someone else never makes the
// import read a file elsewhere.
function MeasurementsBesidePattern(const PatternFile, MeasurementFile: string): string;

resourcestring
  // The report's headings
  rsImportRenamed = 'Names changed: %d';
  rsImportLeftOut = 'Left out: %d';
  rsImportNotes = 'To check: %d';
  rsImportProblems = 'In error: %d';
  rsImportMissing = 'Measurements missing: %d';
  rsSeamlyNotPattern = 'This is not a Seamly2D or Valentina pattern file';
  rsSeamlyValentina = 'This pattern is from Valentina, in format version %s. Only versions up to %s can be read, as Valentina''s format differs from Seamly2D''s since';
  rsSeamlyPatternNewer = 'The file''s format, version %s, is newer than this program knows; check the drawing';
  rsSeamlyPatternNotes = 'The notes';
  rsSeamlyLeftOut = '%s: %s';
  rsSeamlyNoTool = 'the tool %s cannot be imported';
  rsSeamlyBuiltOn = 'it is built on %s, which was left out';
  rsSeamlyNoObject = 'it is built on object %s, which was not imported';
  rsSeamlyBadFormula = 'its formula "%s" cannot be read: %s';
  rsSeamlySamePoint = 'it needs a line, but both its ends are %s';
  rsSeamlyVariable = 'the variable #%s';
  rsSeamlyBlockName = '%s in %s';
  rsSeamlyFirstCrossing = '%s: a circle can cross a line twice. Which crossing Seamly2D takes could not be worked out, so the first was taken';
  rsSeamlyNearestCrossing = '%s: the line can cross %s more than once. Which crossing Seamly2D takes could not be worked out, so the nearest was taken';
  rsSeamlyStraightCorner = '%s: it halves a corner that is a straight line, so Seamly2D may have it on the other side';
  rsSeamlyUnsureCut = '%s: whether its length is past an end of %s could not be worked out. Seamly2D keeps it 1 mm inside';
  rsSeamlyCutAtEnd = '%s: its length is past an end of %s, so it is kept 1 mm inside, as Seamly2D does';
  rsSeamlySeveralCrossings = '%s: the two lines can cross more than once. Which crossing Seamly2D takes could not be worked out, so the first was taken';
  rsSeamlyEllipseStart = '%s: it starts in the direction %s from its centre here, and may start a little away from there in Seamly2D';
  rsSeamlyNoCentre = 'the centre of %s could not be found';
  rsSeamlyFullCircle = '%s: a full circle starts at 0 degrees here, and at %s in Seamly2D; check what is cut from it';
  rsSeamlyNoMiddle = 'it turns about the middle of what it moves, which cannot be imported';
  rsSeamlyShoulder = '%s: Seamly2D puts it on %s, as its circle does not reach the line past there';
  rsSeamlyTableValue = '@%s may be the size table''s own %s, which our tables do not have. Add a measurement with that name';
  rsSeamlyOneKey = '%s has the same key here as %s, so it is @%s; check that the measurements are not the other way round';
  rsSeamlyUnited = 'it was made by uniting two pieces, so its outline is not in the drawing';
  rsSeamlyPieceTooLong = 'its outline has more than %d parts';
  rsSeamlyUnsureOutline = '%s: where its edges meet could not be worked out, as the pattern lacks measurements or has errors; check its outline';
  rsSeamlyBuiltInAllowance = '%s: its outline already includes the seam allowance, so it has none here';
  rsSeamlyAllowanceOf = 'the seam allowance of %s';
  // Piece, edge, and the widths at the edge's start and end
  rsSeamlyTwoWidths = '%s: the seam allowance along %s goes from %s to %s in Seamly2D; here it is the first all along';
  rsSeamlyCustomAllowance = 'its seam allowance follows a path of its own, which cannot be imported';
  rsSeamlyOnFold = '%s is cut on a fold; choose its fold edge';
  rsSeamlyMoreMaterials = '%s is cut from more than one material in Seamly2D; here it is cut from %s';
  rsSeamlyPathOnOutline = '%s is also part of a piece''s outline, so it cannot be a marking line';
  rsSeamlyNoName = 'it has no name';
  rsSeamlyMoreLines = 'and %d more';
  rsSeamlyPatternFull = 'The file has more than a pattern can hold, so the rest was left out';

implementation

uses
  Classes, Math, Generics.Collections, DOM, Sloper.Core.SeamlyXML, Sloper.Core.SeamlyFormat, Sloper.Core.SeamlyFormula,
  Sloper.Core.SeamlyNames, Sloper.Core.Formula, Sloper.Core.Measurements, Sloper.Core.Units, Sloper.Core.Geometry, Sloper.Core.EvalTypes,
  Sloper.Core.Evaluator, Sloper.Core.Draft, Sloper.Core.Transform, Sloper.Core.Piece, Sloper.Core.Materials,
  Sloper.Core.PatternCheck, Sloper.Core.JSON, Sloper.Core.Names, Sloper.Core.FileLimits;

const
  OLDEST_VERSION = '0.2.0';
  NEWEST_VERSION = '0.7.7';
  // The last version the two programs share
  NEWEST_VALENTINA = '0.6.0';
  VALENTINA_NAME = 'Valentina';
  VARIABLE_MARK = '#';
  FALLBACK_POINT = 'P';
  FALLBACK_VARIABLE = 'v';
  CURRENT_LENGTH = 'CurrentLength';
  LINE_LENGTH_PREFIX = 'Line_';
  NO_LINE = 'none';
  // A size table's own values, which formulas read as if they were measurements
  TABLE_VALUES: array[0..1] of string = ('height', 'size');
  FALLBACK_CURVE = 'Curve';
  // How their formulas name a curve: with the names of its end points, or for
  // an arc that of its centre and its ID
  CURVE_PREFIX = 'Spl_';
  PATH_PREFIX = 'SplPath_';
  ARC_PREFIX = 'Arc_';
  ELLIPSE_PREFIX = 'ElArc_';
  SEGMENT_NAME = '_Seg_';
  // The handles of a quarter circle, as a share of the straight line between
  // its ends, which their simple curves multiply
  QUARTER_HANDLE = 0.390524291751;
  // The same for a quarter of a circle or an ellipse, as a share of its radius
  QUARTER_SHARE = '0.552284749831';
  QUARTER_TURN = 90;
  // How many curves an arc of an ellipse has when its turn is not in quarters
  ELLIPSE_PARTS = 4;
  // A point only there to give a direction is this far away
  HELPER_LENGTH = '10mm';
  HELPER_PREFIX = 'Help';
  SECOND_CHOICE = '2';
  TRUE_DARTS = 'trueDarts';
  PATH_BY_POINTS = 'cubicBezierPath';
  ANGLE_DECIMALS = 6;
  FACTOR_DECIMALS = 9;
  // Angles are written with a few decimals, so two this close (in degrees) are one
  SAME_ANGLE = 0.01;
  // They keep a cut this far (in mm) from the ends of a curve
  CUT_MARGIN = 1;
  FULL_TURN = 360;
  // A straight line's turn may come out a little over 180, and is still that way
  JUST_PAST_STRAIGHT = '180.000001';
  BACKWARD = 'backward';
  UPRIGHT_AXIS = '1';
  // Objects one tool may add, with the parts of curves its formulas read
  TOOL_MAX_OBJECTS = 500;
  // Objects one node of a piece may add: two parts, a point and a line
  NODE_MAX_OBJECTS = 4;
  // As many as a layout can place
  MAX_PIECES = PLACEMENTS_MAX_ITEMS;
  // Each crossing chosen works the whole pattern out, so there is a limit
  // that no real pattern reaches
  MAX_CHOSEN_CROSSINGS = 200;
  REPORT_MAX_LINES = 1000;
  // Of a name of theirs that others are made from, such as a copy's: it is
  // repeated for each, and can grow with each. No real one is near it.
  THEIR_NAME_MAX_LENGTH = 4 * NAME_MAX_LENGTH;
  // A point this close to the end of a line (in mm) is on it
  ON_LINE_TOLERANCE = 0.001;
  FALLBACK_PIECE = 'Piece';
  FALLBACK_MATERIAL = 'Material';
  // Their numbers for what a piece is cut from; any other is the user's own.
  // Not translated, as a name has to keep to the name rules.
  MATERIAL_NAMES: array[0..3] of string = ('Fabric', 'Lining', 'Interfacing', 'Interlining');
  ON_FOLD = '1';
  POINT_NODE = 'NodePoint';
  // The piece's own width, in the formulas of a node's
  PIECE_ALLOWANCE_NAME = 'currentSeamAllowance';

type
  // One of their objects: Key is ours, or '' when it was left out
  TPlacedObject = record
    Key, Name, SeamlyName: string;
    // For a curve: the start of its name, and their names for its end points
    Prefix, FirstName, LastName: string;
    // The path or arc itself, or the one it is a copy of, for what formulas
    // read that only that has; '' for a part
    Source: string;
    Moved: boolean;
    // The formulas of a curve's handles, which have no property of their own, or
    // of an arc's two angles from its centre, where ours has the way it runs
    Handles: array[0..1] of string;
    // The two radii of an arc of an ellipse, as formulas
    Radii: array[0..1] of string;
    // Part 1 or 2 of an edge cut at a point. It is made when something first
    // uses it, as most are never seen; until then Key is ''.
    CutEdge, CutPoint: string;
    Part: integer;
  end;

  TPlacedMap = specialize TDictionary<string, TPlacedObject>;
  TTextMap = specialize TDictionary<string, string>;
  TElementNames = specialize TDictionary<TDOMElement, string>;
  TElementMap = specialize TDictionary<string, TDOMElement>;

  // The line a crossing is on. Reversed when ours runs from their second point
  // to their first
  TCrossedLine = record
    Key: string;
    Reversed: boolean;
  end;

  TShoulder = record
    Key, FirstKey, SecondKey: string;
  end;

  // A point or an edge on the way round a piece
  TPieceNode = record
    Item: TPlacedObject;
    IsEdge, Reversed, Notch: boolean;
    // Their formulas for a point's own seam allowance widths, on the side
    // before it and the side after; '' where the piece's is used
    Before, After: string;
  end;
  TPieceNodeArray = array of TPieceNode;

  // Nodes as a run of edges, each with their widths at its start and its end
  TNodeRun = record
    Path: TPiecePath;
    Starts, Ends: TStringArray;
  end;

  TInnerPath = record
    Name: string;
    Path: TPiecePath;
    Role: TEdgeRole;
  end;

  // A piece to make, once every edge that any piece needs is drawn
  TPiecePlan = record
    Element: TDOMElement;
    Name: string;
    Nodes: TPieceNodeArray;
    Run: TNodeRun;
    Inner: array of TInnerPath;
    Piece: TPieceObject;
    Ready: boolean;
  end;

  { TSeamlyPatternReader }

  TSeamlyPatternReader = class(TSeamlyFormulaNames)
  private
    FCatalogue: TCatalogue;
    FPattern: TPattern;
    // Not counting what is over REPORT_MAX_LINES, which More counts
    FRenamed, FLeftOut, FNotes: TStringList;
    FMoreRenamed, FMoreLeftOut, FMoreNotes: integer;
    // By their ID, and by their name: the last one drawn, as theirs does
    FObjects, FPoints: TPlacedMap;
    // By their name, without the mark: our name, or '' when it was left out
    FVariables: TTextMap;
    // By their name: our key; and by our key: their name
    FKeys, FKeyNames: TTextMap;
    // By a key in lower case: the last number it was given, as every lower one is taken
    FKeyNumbers: specialize TDictionary<string, integer>;
    // By the keys of both ends, the lower first
    FLines: TPlacedMap;
    // By the name formulas read them with
    FCurves: TPlacedMap;
    // Our key for a part of a cut, by the edge, the point and the part's number;
    // for a point at the end of an arc, by the arc and the end; and for
    // a curve along one segment of a path, by the path and the segment's
    FParts, FSegments: TTextMap;
    FNames: TElementNames;
    // By their ID: the names of the two points of true darts, which one element has
    FDartNames: TTextMap;
    // Every name their points have here, in lower case
    FPointNames: TTextMap;
    FHelperCount: integer;
    FShoulders: array of TShoulder;
    // What the formula being read needs and was left out
    FMissing: string;
    FChosen: integer;
    // The copies pieces are made from, by their ID
    FModeling: TElementMap;
    FPlans: array of TPiecePlan;
    // Nodes read so far, over all the pieces, and how often the pattern was
    // worked out for a part of a curve
    FNodeCount, FPartCount: integer;
    // Where the edges of the piece being made meet is a guess
    FUnsure: boolean;
    procedure Report(Lines: TStringList; var More: integer; const Line: string);
    procedure LeaveOut(const What, Reason: string);
    procedure LeaveOutObject(Element: TDOMElement; const Reason: string);
    function CurveLeftOut(Element: TDOMElement): TPlacedObject;
    function TranslatedText(Element: TDOMElement; const Text, CurrentLength, What: string; out Formula: string): boolean;
    function Translated(Element: TDOMElement; const Attribute, CurrentLength, What: string; out Formula: string): boolean;
    procedure ReadVariables(Root: TDOMNode);
    procedure NameVariables(Items: TFPList);
    procedure NamePoints(Root: TDOMNode);
    procedure ReadBlock(Calculation: TDOMNode);
    procedure ReadObject(Element: TDOMElement);
    procedure ReadPoint(Element: TDOMElement);
    procedure ReadLine(Element: TDOMElement);
    function LabelOf(Element: TDOMElement): string;
    function Placed(Element: TDOMElement; const Attribute: string; out Item: TPlacedObject): boolean;
    function PlacedById(Element: TDOMElement; const Id: string; out Item: TPlacedObject): boolean;
    function Made(var Item: TPlacedObject): boolean;
    function PlacedPair(Element: TDOMElement; const FirstAttribute, SecondAttribute: string; out First, Second: TPlacedObject): boolean;
    function LineBetween(Element: TDOMElement; const First, Second: TPlacedObject; out Line: TCrossedLine): boolean;
    function AddDrawnLine(const First, Second: TPlacedObject): string;
    procedure DrawLine(Element: TDOMElement; const From, Till: TPlacedObject);
    function PointName(Element: TDOMElement): string;
    function HelperName: string;
    procedure FreeTheName(const Name: string; ForObject: TDraftObject);
    function CurveName(const Prefix, Rest: string): string;
    function SegmentText(const Item: TPlacedObject; Segment: integer; Value: TSeamlyCurveValue): string;
    function Finish(Element: TDOMElement; Point: TPointObject): TPlacedObject;
    function LineShare(const Text: string; const First, Second: TPlacedObject; out Share: string): boolean;
    procedure ReadSingle(Element: TDOMElement);
    procedure ReadEndLine(Element: TDOMElement);
    procedure ReadAlongLine(Element: TDOMElement);
    procedure ReadNormal(Element: TDOMElement);
    procedure ReadBisector(Element: TDOMElement);
    procedure ReadCorner(Element: TDOMElement);
    procedure ReadLineCrossing(Element: TDOMElement);
    procedure ReadFoot(Element: TDOMElement; AtAngle: boolean);
    procedure ReadContact(Element: TDOMElement);
    procedure ReadShoulder(Element: TDOMElement);
    procedure ReadCircles(Element: TDOMElement);
    function FinishAs(const Id, SeamlyName: string; Point: TPointObject): TPlacedObject;
    function KnownNow(Point: TPointObject; const Unsure: string): boolean;
    function ArcCentre(const Arc: TPlacedObject): string;
    function PlacedCentre(Element: TDOMElement; const Arc: TPlacedObject; out Centre: TPlacedObject): boolean;
    function PositionOf(const Key: string): TVec2;
    procedure ReadTriangle(Element: TDOMElement);
    procedure ReadTrueDarts(Element: TDOMElement);
    procedure ReadCircleTangent(Element: TDOMElement);
    procedure ReadArcTangent(Element: TDOMElement);
    procedure ReadArcCrossing(Element: TDOMElement);
    procedure ReadCurvesCrossing(Element: TDOMElement);
    procedure ReadEllipse(Element: TDOMElement);
    procedure FinishCurve(Element: TDOMElement; Edge: TEdgeObject; var Item: TPlacedObject);
    procedure ReadCurve(Element: TDOMElement);
    procedure ReadCurveByPoints(Element: TDOMElement);
    procedure ReadCurvePath(Element: TDOMElement);
    procedure ReadCurvePathByPoints(Element: TDOMElement);
    procedure ReadArc(Element: TDOMElement; ByLength: boolean);
    procedure ReadCut(Element: TDOMElement);
    procedure ReadCurveCrossing(Element: TDOMElement);
    procedure RememberParts(Element: TDOMElement; const Curve, Point: TPlacedObject);
    procedure KeepInside(Point: TAlongEdgePoint; const Curve: TPlacedObject; const LengthText: string);
    function CrossAhead(Element: TDOMElement; Point: TProjectPoint; const Base, Curve: TPlacedObject; const AngleText: string): TPointObject;
    procedure ReadOperation(Element: TDOMElement);
    function OperationSpec(Element: TDOMElement; const Kind: string; out Spec: TTransformSpec): boolean;
    procedure RememberCopy(Element: TDOMElement; const Source: TPlacedObject; const CopyKey, Suffix: string);
    procedure LeaveOutCopy(Element: TDOMElement; const SeamlyName: string);
    function ContactPick(Contact: TCircleEdgePoint; const Centre, First: TPlacedObject; const Line: TCrossedLine): integer;
    procedure CheckShoulders;
    procedure ReadModeling(Group: TDOMNode);
    procedure PlanPieces(Group: TDOMNode);
    procedure ReadPieces;
    function PieceNodes(Parent: TDOMElement; const What: string; out Nodes: TPieceNodeArray): boolean;
    function ModelObject(const ModelId: string; out Item: TPlacedObject; out Reason: string): boolean;
    function NodeKey(const Node: TPieceNode; AtEnd: boolean): string;
    function NodePosition(const Node: TPieceNode; AtEnd: boolean; out Position: TVec2): boolean;
    function PointAt(const Node: TPieceNode; AtEnd: boolean): string;
    function Joined(const First, Second: TPieceNode): boolean;
    function Trimmed(var Edge: TPieceNode; const Other: TPieceNode; AtEnd: boolean): boolean;
    function RunOf(var Nodes: TPieceNodeArray; Closed: boolean; out Run: TNodeRun): boolean;
    procedure PlanInnerPaths(var Plan: TPiecePlan);
    procedure MakePiece(var Plan: TPiecePlan);
    procedure SetWidths(const Plan: TPiecePlan; const WholeWidth: string);
    procedure SetGrain(const Plan: TPiecePlan);
    procedure SetCutting(const Plan: TPiecePlan);
    procedure AddInnerPaths(const Plan: TPiecePlan);
    function MaterialNamed(const Name: string): TPatternMaterial;
    function Lines(Source: TStringList; More: integer): TStringArray;
  public
    constructor Create(ACatalogue: TCatalogue; APattern: TPattern);
    destructor Destroy; override;
    function MeasurementText(const Name: string; out Text: string): boolean; override;
    function VariableText(const Name: string; out Text: string): boolean; override;
    function PointText(const Name: string; out Text: string): boolean; override;
    function CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean; override;
    function Read(Document: TXMLDocument; out AReport: TSeamlyPatternReport; out ErrorMessage: string): boolean;
  end;

function IsElement(Node: TDOMNode; const Names: array of string): boolean;
var
  Name: string;
begin
  if Node is TDOMElement then
    for Name in Names do
      if Node.NodeName = unicodestring(Name) then
        Exit(True);
  Result := False;
end;

// Node, or the first element after it; nil when there is none
function NextElement(Node: TDOMNode): TDOMNode;
begin
  Result := Node;
  while Assigned(Result) and not (Result is TDOMElement) do
    Result := Result.NextSibling;
end;

// A number with no sign, as our formulas write one
function IsPlainNumber(const Text: string; out Value: double): boolean;
begin
  Value := 0;
  Result := (Text <> '') and (Text[1] in ['0'..'9']) and TextToFiniteFloat(Text, Value);
end;

// Whether their formulas name curves of this kind by the centre and the ID
function CentreNamed(const Prefix: string): boolean;
begin
  Result := (Prefix = ARC_PREFIX) or (Prefix = ELLIPSE_PREFIX);
end;

// Text as one value in a longer formula
function InBrackets(const Text: string): string;
var
  Letter: char;
begin
  Result := Text;
  for Letter in Text do
    if not (Letter in ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '#', '@']) then
      Exit('(' + Text + ')');
end;

function AngleNumber(Value: double): string;
begin
  Result := FixedNumberText(Value, ANGLE_DECIMALS);
end;

// The opposite direction to an angle's formula
function TurnedBack(const AngleText: string): string;
var
  Angle: double;
begin
  if TextToFiniteFloat(AngleText, Angle) then
    Result := AngleNumber(NormalizeAngle(Angle + 180))
  // Unless it ends only one of a condition's choices
  else if AngleText.EndsWith(' + 180') and (FormulaTerm(AngleText) = AngleText) then
    Result := Copy(AngleText, 1, Length(AngleText) - Length(' + 180'))
  else
    Result := InBrackets(AngleText) + ' + 180';
end;

// Whether two formulas are one direction, as far as can be seen
function SameDirection(const TextA, TextB: string): boolean;
var
  AngleA, AngleB, Apart: double;
begin
  if not TextToFiniteFloat(TextA, AngleA) or not TextToFiniteFloat(TextB, AngleB) then
    Exit(TextA = TextB);
  Apart := NormalizeAngle(AngleA - AngleB);
  Result := (Apart < SAME_ANGLE) or (Apart > FULL_TURN - SAME_ANGLE);
end;

function NumberOf(Element: TDOMElement; const Attribute: string; Default: double): double;
begin
  if not TextToFiniteFloat(AttributeOf(Element, Attribute), Result) then
    Result := Default;
end;

// A handle of their simple curves, whose length is a share of the distance
// between the curve's ends
function HandleShare(const First, Last: TPlacedObject; Factor: double): string;
begin
  Result := Format('distance(%s, %s) * %s', [First.Name, Last.Name, FixedNumberText(Factor * QUARTER_HANDLE, FACTOR_DECIMALS)]);
end;

// A handle that ends at a point, which may be the point it starts from
procedure HandleTo(const From, Till: TPlacedObject; out LengthText, AngleText: string);
begin
  LengthText := '0';
  AngleText := '0';
  if From.Key = Till.Key then
    Exit;
  LengthText := Format('distance(%s, %s)', [From.Name, Till.Name]);
  AngleText := Format('direction(%s, %s)', [From.Name, Till.Name]);
end;

// A curve's place in the report's and formulas' names, between two points
function CurveBetween(const Prefix: string; const First, Last: TPlacedObject): TPlacedObject;
begin
  Result := Default(TPlacedObject);
  Result.Prefix := Prefix;
  Result.FirstName := First.SeamlyName;
  Result.LastName := Last.SeamlyName;
end;

// A name of theirs made from others, no longer than one may be
function TheirName(const Name: string): string;
begin
  Result := ShortenedText(Name, THEIR_NAME_MAX_LENGTH);
end;

// The name formulas read Curve with, which Element draws
function CurveNameOf(Element: TDOMElement; const Curve: TPlacedObject): string;
var
  Duplicate: string;
begin
  Result := Curve.Prefix + Curve.FirstName + '_';
  if CentreNamed(Curve.Prefix) then
    Result := Result + AttributeOf(Element, 'id')
  else
    Result := Result + Curve.LastName;
  Duplicate := AttributeOf(Element, 'duplicate');
  if (Duplicate <> '') and (Duplicate <> '0') then
    Result := Result + '_' + Duplicate;
  Result := TheirName(Result);
end;

// Whether a spline of this kind has any number of points
function IsPathKind(const Kind: string): boolean;
begin
  Result := (Kind = 'path') or (Kind = 'pathInteractive') or (Kind = PATH_BY_POINTS);
end;

// The attribute that names the curve a point of this kind cuts in two; '' for
// a kind that cuts none
function CutAttribute(const Kind: string): string;
begin
  case Kind of
    'cutSpline': Result := 'spline';
    'cutSplinePath': Result := 'splinePath';
    'cutArc': Result := 'arc';
    'curveIntersectAxis': Result := 'curve';
    else
      Result := '';
  end;
end;

{ TSeamlyPatternReader }

constructor TSeamlyPatternReader.Create(ACatalogue: TCatalogue; APattern: TPattern);
begin
  inherited Create;
  FCatalogue := ACatalogue;
  FPattern := APattern;
  FRenamed := TStringList.Create;
  FLeftOut := TStringList.Create;
  FNotes := TStringList.Create;
  FObjects := TPlacedMap.Create;
  FPoints := TPlacedMap.Create;
  FVariables := TTextMap.Create;
  FKeys := TTextMap.Create;
  FKeyNames := TTextMap.Create;
  FKeyNumbers := specialize TDictionary<string, integer>.Create;
  FLines := TPlacedMap.Create;
  FCurves := TPlacedMap.Create;
  FParts := TTextMap.Create;
  FSegments := TTextMap.Create;
  FNames := TElementNames.Create;
  FDartNames := TTextMap.Create;
  FPointNames := TTextMap.Create;
  FModeling := TElementMap.Create;
end;

destructor TSeamlyPatternReader.Destroy;
begin
  FreeAndNil(FModeling);
  FreeAndNil(FPointNames);
  FreeAndNil(FDartNames);
  FreeAndNil(FNames);
  FreeAndNil(FSegments);
  FreeAndNil(FParts);
  FreeAndNil(FCurves);
  FreeAndNil(FLines);
  FreeAndNil(FKeyNumbers);
  FreeAndNil(FKeyNames);
  FreeAndNil(FKeys);
  FreeAndNil(FVariables);
  FreeAndNil(FPoints);
  FreeAndNil(FObjects);
  FreeAndNil(FNotes);
  FreeAndNil(FLeftOut);
  FreeAndNil(FRenamed);
  inherited Destroy;
end;

procedure TSeamlyPatternReader.Report(Lines: TStringList; var More: integer; const Line: string);
begin
  if Lines.Count < REPORT_MAX_LINES then
    Lines.Add(Line)
  else
    Inc(More);
end;

function TSeamlyPatternReader.Lines(Source: TStringList; More: integer): TStringArray;
begin
  Result := Source.ToStringArray;
  if More > 0 then
    Insert(Format(rsSeamlyMoreLines, [More]), Result, Length(Result));
end;

procedure TSeamlyPatternReader.LeaveOut(const What, Reason: string);
begin
  Report(FLeftOut, FMoreLeftOut, Format(rsSeamlyLeftOut, [What, Reason]));
end;

// Leaves the object out and remembers that, so what is built on it is too, and
// a formula never reads an earlier point or curve of the same name in its place
procedure TSeamlyPatternReader.LeaveOutObject(Element: TDOMElement; const Reason: string);
var
  Item, Curve: TPlacedObject;
  Name: string;
begin
  Item := CurveLeftOut(Element);
  if Item.SeamlyName <> '' then
    FCurves.AddOrSetValue(Item.SeamlyName, Item)
  else
    Item.SeamlyName := LabelOf(Element);
  FObjects.AddOrSetValue(AttributeOf(Element, 'id'), Item);
  Name := AttributeOf(Element, 'name');
  if (Name <> '') and IsElement(Element, ['point']) then
  begin
    FPoints.AddOrSetValue(Name, Item);
    if FObjects.TryGetValue(AttributeOf(Element, CutAttribute(AttributeOf(Element, 'type'))), Curve) then
      RememberParts(Element, Curve, Item);
  end;
  LeaveOut(Item.SeamlyName, Reason);
end;

// What a curve that is not made would be called, with SeamlyName the name
// formulas read it with; '' for what is no curve, or has no known ends
function TSeamlyPatternReader.CurveLeftOut(Element: TDOMElement): TPlacedObject;
var
  First, Last: TPlacedObject;
  Kind: string;
  Points: TStringArray;
  Child: TDOMNode;
begin
  Result := Default(TPlacedObject);
  Kind := AttributeOf(Element, 'type');
  Points := nil;
  if IsElement(Element, ['arc', 'elArc']) then
    Points := [AttributeOf(Element, 'center'), AttributeOf(Element, 'center')]
  else if not IsElement(Element, ['spline']) then
    Exit
  else if IsPathKind(Kind) then
  begin
    Child := NextElement(Element.FirstChild);
    while Assigned(Child) do
    begin
      if IsElement(Child, ['pathPoint']) then
        Insert(AttributeOf(TDOMElement(Child), 'pSpline'), Points, Length(Points));
      Child := NextElement(Child.NextSibling);
    end;
    // Points after the last whole curve are not used
    if (Kind = PATH_BY_POINTS) and (Length(Points) > 0) then
      SetLength(Points, (Length(Points) - 1) div 3 * 3 + 1);
  end
  else
    Points := [AttributeOf(Element, 'point1'), AttributeOf(Element, 'point4')];
  if (Length(Points) = 0) or not FObjects.TryGetValue(Points[0], First) or not FObjects.TryGetValue(Points[High(Points)], Last) then
    Exit;
  if IsElement(Element, ['arc']) then
    Result := CurveBetween(ARC_PREFIX, First, Last)
  else if IsElement(Element, ['elArc']) then
    Result := CurveBetween(ELLIPSE_PREFIX, First, Last)
  else if IsPathKind(Kind) then
    Result := CurveBetween(PATH_PREFIX, First, Last)
  else
    Result := CurveBetween(CURVE_PREFIX, First, Last);
  Result.SeamlyName := CurveNameOf(Element, Result);
end;

// Their name for it, or its kind and ID when it has none
function TSeamlyPatternReader.LabelOf(Element: TDOMElement): string;
begin
  Result := ShortenedText(AttributeOf(Element, 'name'), NAME_MAX_LENGTH);
  // True darts have two
  if (Result = '') and (AttributeOf(Element, 'name1') <> '') then
    Result := ShortenedText(AttributeOf(Element, 'name1'), NAME_MAX_LENGTH) + ', ' + ShortenedText(AttributeOf(Element, 'name2'), NAME_MAX_LENGTH);
  if Result = '' then
    Result := ShortenedText(string(UTF8Encode(Element.NodeName)) + ' ' + AttributeOf(Element, 'id'), NAME_MAX_LENGTH);
end;

function TSeamlyPatternReader.MeasurementText(const Name: string; out Text: string): boolean;
var
  Entry: TCatalogueEntry;
  Wanted, Key, Other: string;
  Number: integer;
begin
  Result := True;
  if not FKeys.TryGetValue(Name, Key) then
  begin
    if not SeamlyMeasurementKey(Name, FCatalogue, Entry, Wanted) then
      Exit(False);
    // Older files write a variable without its mark
    if not Assigned(Entry) and FVariables.ContainsKey(Name) then
      Exit(False);
    // As many as a measurement file can hold
    if FKeys.Count = MEASUREMENTS_MAX_ITEMS then
    begin
      FMissing := ShortenedText(Name, NAME_MAX_LENGTH);
      Exit(False);
    end;
    // Two of theirs may come to one key, as when only their accents differ.
    // The measurement file numbers them too, but in its own order.
    Key := Wanted;
    if not FKeyNumbers.TryGetValue(LowerCase(Wanted), Number) then
      Number := 1;
    if Number > 1 then
      Key := NumberedName(Wanted, Number);
    while FKeyNames.TryGetValue(LowerCase(Key), Other) do
    begin
      Inc(Number);
      Key := NumberedName(Wanted, Number);
    end;
    FKeyNumbers.AddOrSetValue(LowerCase(Wanted), Number);
    if Number > 1 then
      Report(FNotes, FMoreNotes, Format(rsSeamlyOneKey, [Name, FKeyNames[LowerCase(Wanted)], Key]));
    FKeys.Add(Name, Key);
    FKeyNames.Add(LowerCase(Key), Name);
    if (Key <> Name) and (SEAMLY_CUSTOM_MARK + Key <> Name) then
      Report(FRenamed, FMoreRenamed, Name + ' -> ' + SEAMLY_CUSTOM_MARK + Key);
  end;
  Text := SEAMLY_CUSTOM_MARK + Key;
end;

function TSeamlyPatternReader.VariableText(const Name: string; out Text: string): boolean;
var
  Ours: string;
begin
  Text := '';
  if not FVariables.TryGetValue(Name, Ours) then
    Exit(False);
  Result := Ours <> '';
  if Result then
    Text := VARIABLE_MARK + Ours
  else
    FMissing := Format(rsSeamlyVariable, [Name]);
end;

function TSeamlyPatternReader.PointText(const Name: string; out Text: string): boolean;
var
  Item: TPlacedObject;
begin
  Text := '';
  if not FPoints.TryGetValue(Name, Item) then
    Exit(False);
  Result := Item.Key <> '';
  if Result then
    Text := Item.Name
  else
    FMissing := Item.SeamlyName;
end;

// A name that is not ours to give is False with FMissing set. A curve that is
// here but does not have the value is False without, so the formula cannot be read.
function TSeamlyPatternReader.CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean;
var
  Item: TPlacedObject;
  Ours: string;
  Shape: TEvalNode;
begin
  Text := '';
  FMissing := Name;
  if not FCurves.TryGetValue(Name, Item) or not Made(Item) then
    Exit(False);
  FMissing := '';
  Ours := FPattern.FindNode(Item.Key).DisplayName;
  Shape := FPattern.FindNode(Item.Source);
  if Segment > 0 then
    Text := SegmentText(Item, Segment, Value)
  else
    case Value of
      scLength: Text := Ours + '.length';
      scAngle1, scAngle2:
        if not CentreNamed(Item.Prefix) then
          Text := Ours + '.angle' + IntToStr(Ord(Value) - Ord(scAngle1) + 1)
        else if not Item.Moved and (Item.Handles[0] <> '') then
          Text := InBrackets(Item.Handles[Ord(Value) - Ord(scAngle1)]);
      scHandle1, scHandle2:
        if Shape is TCurvePathObject then
        begin
          if Value = scHandle1 then
            Text := Shape.DisplayName + '.node1.lengthOut'
          else
            Text := Format('%s.node%d.lengthIn', [Shape.DisplayName, Length(TCurvePathObject(Shape).NodeKeys)]);
        end
        else if (Item.Prefix <> ARC_PREFIX) and (Item.Handles[Ord(Value) - Ord(scHandle1)] <> '') then
          Text := InBrackets(Item.Handles[Ord(Value) - Ord(scHandle1)]);
      scRadius1, scRadius2: Text := Item.Radii[Ord(Value) - Ord(scRadius1)];
      scRadius:
        if Shape is TRoundEdge then
          Text := Shape.DisplayName + '.radius';
    end;
  Result := Text <> '';
end;

// Ours has only the whole length of a path, so a curve is drawn along the
// segment, with the path's own handles, and read instead
function TSeamlyPatternReader.SegmentText(const Item: TPlacedObject; Segment: integer; Value: TSeamlyCurveValue): string;
var
  Path: TCurvePathObject;
  Edge: TCurveObject;
  Place, Key, Ours, First, Last: string;
begin
  Result := '';
  if not (FPattern.FindNode(Item.Source) is TCurvePathObject) then
    Exit;
  Path := TCurvePathObject(FPattern.FindNode(Item.Source));
  // A copy's lengths are the same, and its angles are not
  if (Segment > High(Path.NodeKeys)) or (Item.Moved and (Value in [scAngle1, scAngle2])) then
    Exit;
  Ours := Path.DisplayName;
  First := Format('%s.node%d', [Ours, Segment]);
  Last := Format('%s.node%d', [Ours, Segment + 1]);
  case Value of
    scHandle1: Exit(First + '.lengthOut');
    scHandle2: Exit(Last + '.lengthIn');
    scLength, scAngle1, scAngle2: ;
    else
      Exit;
  end;
  Place := Path.Key + ' ' + IntToStr(Segment);
  if not FSegments.TryGetValue(Place, Key) then
  begin
    // An inner node may be a corner, with an angle of its own on the way in
    if Segment < High(Path.NodeKeys) then
      Ours := Last + '.angleIn'
    else
      Ours := Last + '.angle';
    Edge := FPattern.AddCurve(Path.NodeKeys[Segment - 1], Path.NodeKeys[Segment], First + '.angle', First + '.lengthOut', Ours + ' + 180',
      Last + '.lengthIn', erConstruction, CurveName(Path.DisplayName + SEGMENT_NAME, IntToStr(Segment)));
    if not Assigned(Edge) then
      Exit;
    Key := Edge.Key;
    FSegments.Add(Place, Key);
  end;
  Ours := FPattern.FindNode(Key).DisplayName;
  case Value of
    scAngle1: Result := Ours + '.angle1';
    scAngle2: Result := Ours + '.angle2';
    else
      Result := Ours + '.length';
  end;
end;

// The formula in one of the object's attributes as ours; when it cannot be
// read, False with the reason in the report, naming the object as What
function TSeamlyPatternReader.Translated(Element: TDOMElement; const Attribute, CurrentLength, What: string; out Formula: string): boolean;
begin
  Result := TranslatedText(Element, AttributeOf(Element, Attribute), CurrentLength, What, Formula);
end;

function TSeamlyPatternReader.TranslatedText(Element: TDOMElement; const Text, CurrentLength, What: string; out Formula: string): boolean;
var
  Reason: string;
begin
  FMissing := '';
  Result := TranslateSeamlyFormula(Text, Self, CurrentLength, Formula, Reason);
  if Result then
    Exit;
  if FMissing <> '' then
    Reason := Format(rsSeamlyBuiltOn, [FMissing])
  else
    Reason := Format(rsSeamlyBadFormula, [ShortenedText(Text, SHORT_TEXT_MAX_LENGTH), Reason]);
  if What <> '' then
    LeaveOut(What, Reason)
  else
    LeaveOutObject(Element, Reason);
end;

// Gives each variable our name for it, before any formula is read
procedure TSeamlyPatternReader.NameVariables(Items: TFPList);
var
  Theirs, Ours: TStringArray;
  Index: integer;
begin
  Theirs := nil;
  SetLength(Theirs, Items.Count);
  for Index := 0 to Items.Count - 1 do
  begin
    Theirs[Index] := AttributeOf(TDOMElement(Items[Index]), 'name');
    if Theirs[Index].StartsWith(VARIABLE_MARK) then
      Delete(Theirs[Index], 1, Length(VARIABLE_MARK));
  end;
  Ours := ImportedNames(Theirs, FALLBACK_VARIABLE);
  for Index := 0 to Items.Count - 1 do
  begin
    FNames.AddOrSetValue(TDOMElement(Items[Index]), Ours[Index]);
    if Ours[Index] <> Theirs[Index] then
      Report(FRenamed, FMoreRenamed, VARIABLE_MARK + Theirs[Index] + ' -> ' + VARIABLE_MARK + Ours[Index]);
  end;
end;

procedure TSeamlyPatternReader.ReadVariables(Root: TDOMNode);
var
  Items: TFPList;
  Group, Item: TDOMNode;
  Element: TDOMElement;
  Name, Formula, What, Description: string;
  Index: integer;
begin
  Items := TFPList.Create;
  try
    Group := Root.FirstChild;
    while Assigned(Group) do
    begin
      if IsElement(Group, ['increments', 'variables']) then
      begin
        Item := Group.FirstChild;
        while Assigned(Item) do
        begin
          if IsElement(Item, ['increment', 'variable']) then
            Items.Add(Item);
          Item := Item.NextSibling;
        end;
      end;
      Group := Group.NextSibling;
    end;
    if Items.Count > VARIABLES_MAX_ITEMS then
    begin
      Items.Count := VARIABLES_MAX_ITEMS;
      Report(FLeftOut, FMoreLeftOut, rsSeamlyPatternFull);
    end;
    NameVariables(Items);
    for Index := 0 to Items.Count - 1 do
    begin
      Element := TDOMElement(Items[Index]);
      Name := AttributeOf(Element, 'name');
      if Name.StartsWith(VARIABLE_MARK) then
        Delete(Name, 1, Length(VARIABLE_MARK));
      What := VARIABLE_MARK + ShortenedText(Name, NAME_MAX_LENGTH);
      FVariables.AddOrSetValue(Name, '');
      if not Translated(Element, 'formula', '', What, Formula) then
        Continue;
      Description := AttributeOf(Element, 'description');
      if CharacterCount(Description) > DESCRIPTION_MAX_LENGTH then
      begin
        Description := ShortenedText(Description, DESCRIPTION_MAX_LENGTH);
        Report(FNotes, FMoreNotes, Format(rsSeamlyShortened, [Format(rsSeamlyDescriptionOf, [What]), DESCRIPTION_MAX_LENGTH]));
      end;
      if Assigned(FPattern.AddVariable(FNames[Element], Formula, Description)) then
        FVariables.AddOrSetValue(Name, FNames[Element])
      else
        LeaveOut(What, FPattern.LastError);
    end;
  finally
    FreeAndNil(Items);
  end;
end;

// Gives every point of every block our name for it, those of tools that are
// left out too, so a point's name never depends on them
procedure TSeamlyPatternReader.NamePoints(Root: TDOMNode);
var
  Items, Ids, Blocks: TStringList;
  Block, Group, Item: TDOMNode;
  Ours: TStringArray;
  Shown, BlockName: string;
  Index: integer;
  // Every point's name by its ID
  Theirs: TTextMap;

  procedure AddName(const Name, Id: string; Element: TDOMElement);
  begin
    Items.AddObject(TheirName(Name), Element);
    Ids.Add(Id);
    Blocks.Add(BlockName);
    Theirs.AddOrSetValue(Id, TheirName(Name));
  end;

  // An operation names a copy as its source, with the operation's suffix
  procedure AddCopies(Operation: TDOMElement);
  var
    Source, Copied: TDOMNode;
    Name, Suffix: string;
  begin
    if not Assigned(Operation.FindNode('source')) or not Assigned(Operation.FindNode('destination')) then
      Exit;
    Suffix := TheirName(AttributeOf(Operation, 'suffix'));
    Source := NextElement(Operation.FindNode('source').FirstChild);
    Copied := NextElement(Operation.FindNode('destination').FirstChild);
    while Assigned(Source) and Assigned(Copied) do
    begin
      if Theirs.TryGetValue(AttributeOf(TDOMElement(Source), 'idObject'), Name) then
        AddName(Name + Suffix, AttributeOf(TDOMElement(Copied), 'idObject'), TDOMElement(Copied));
      Source := NextElement(Source.NextSibling);
      Copied := NextElement(Copied.NextSibling);
    end;
  end;

begin
  Items := TStringList.Create;
  Ids := TStringList.Create;
  Blocks := TStringList.Create;
  Theirs := TTextMap.Create;
  try
    Block := Root.FirstChild;
    while Assigned(Block) do
    begin
      if IsElement(Block, ['draw', 'draftBlock']) then
      begin
        BlockName := ShortenedText(AttributeOf(TDOMElement(Block), 'name'), NAME_MAX_LENGTH);
        Group := Block.FindNode('calculation');
        Item := nil;
        if Assigned(Group) then
          Item := Group.FirstChild;
        while Assigned(Item) do
        begin
          if IsElement(Item, ['point']) and (AttributeOf(TDOMElement(Item), 'type') = TRUE_DARTS) then
          begin
            AddName(AttributeOf(TDOMElement(Item), 'name1'), AttributeOf(TDOMElement(Item), 'point1'), nil);
            AddName(AttributeOf(TDOMElement(Item), 'name2'), AttributeOf(TDOMElement(Item), 'point2'), nil);
          end
          else if IsElement(Item, ['point']) and (AttributeOf(TDOMElement(Item), 'name') <> '') then
            AddName(AttributeOf(TDOMElement(Item), 'name'), AttributeOf(TDOMElement(Item), 'id'), TDOMElement(Item))
          else if IsElement(Item, ['operation']) then
            AddCopies(TDOMElement(Item));
          Item := Item.NextSibling;
        end;
      end;
      Block := Block.NextSibling;
    end;
    Ours := ImportedNames(Items.ToStringArray, FALLBACK_POINT);
    for Index := 0 to Items.Count - 1 do
    begin
      FPointNames.AddOrSetValue(LowerCase(Ours[Index]), '');
      if Assigned(Items.Objects[Index]) then
        FNames.AddOrSetValue(TDOMElement(Items.Objects[Index]), Ours[Index])
      else
        FDartNames.AddOrSetValue(Ids[Index], Ours[Index]);
      if Ours[Index] = Items[Index] then
        Continue;
      Shown := ShortenedText(Items[Index], NAME_MAX_LENGTH);
      if Blocks[Index] <> '' then
        Shown := Format(rsSeamlyBlockName, [Shown, Blocks[Index]]);
      Report(FRenamed, FMoreRenamed, Shown + ' -> ' + Ours[Index]);
    end;
  finally
    FreeAndNil(Theirs);
    FreeAndNil(Blocks);
    FreeAndNil(Ids);
    FreeAndNil(Items);
  end;
end;

// The object an attribute names by its ID; when it was left out, or is not in
// the file, False with Element left out too
function TSeamlyPatternReader.Placed(Element: TDOMElement; const Attribute: string; out Item: TPlacedObject): boolean;
begin
  Result := PlacedById(Element, AttributeOf(Element, Attribute), Item);
end;

function TSeamlyPatternReader.PlacedById(Element: TDOMElement; const Id: string; out Item: TPlacedObject): boolean;
begin
  Result := FObjects.TryGetValue(Id, Item);
  if not Result then
    LeaveOutObject(Element, Format(rsSeamlyNoObject, [ShortenedText(Id, NAME_MAX_LENGTH)]))
  else if not Made(Item) then
  begin
    LeaveOutObject(Element, Format(rsSeamlyBuiltOn, [Item.SeamlyName]));
    Result := False;
  end;
end;

// Whether Item is in the pattern. A part of a cut curve is split off now if
// nothing has used it before.
function TSeamlyPatternReader.Made(var Item: TPlacedObject): boolean;
var
  First, Second: TSplitPart;
  Part: TSplitPart;
  Cut: string;
begin
  Cut := Item.CutEdge + ' ' + Item.CutPoint + ' ';
  if (Item.Key = '') and (Item.CutEdge <> '') and not FParts.TryGetValue(Cut + IntToStr(Item.Part), Item.Key) and
    FPattern.SplitEdge(Item.CutEdge, Item.CutPoint, First, Second) then
  begin
    for Part in [First, Second] do
    begin
      FPattern.Rename(Part, CurveName(Item.Prefix, FPattern.FindNode(Part.StartKey).DisplayName + '_' +
        FPattern.FindNode(Part.EndKey).DisplayName));
      FParts.Add(Cut + IntToStr(Part.Part), Part.Key);
    end;
    Item.Key := FParts[Cut + IntToStr(Item.Part)];
  end;
  Result := Item.Key <> '';
end;

function TSeamlyPatternReader.PlacedPair(Element: TDOMElement; const FirstAttribute, SecondAttribute: string;
  out First, Second: TPlacedObject): boolean;
begin
  Second := Default(TPlacedObject);
  Result := Placed(Element, FirstAttribute, First) and Placed(Element, SecondAttribute, Second);
end;

// The line drawn between two points, whichever way it runs, added when there
// is none; '' when it cannot be
function TSeamlyPatternReader.AddDrawnLine(const First, Second: TPlacedObject): string;
var
  Line: TLineObject;
  Ends: string;
  Drawn: TPlacedObject;
begin
  if CompareStr(First.Key, Second.Key) < 0 then
    Ends := First.Key + ' ' + Second.Key
  else
    Ends := Second.Key + ' ' + First.Key;
  if FLines.TryGetValue(Ends, Drawn) then
    Exit(Drawn.Key);
  Result := '';
  Line := FPattern.AddLine(First.Key, Second.Key);
  if not Assigned(Line) then
    Exit;
  Drawn := Default(TPlacedObject);
  Drawn.Key := Line.Key;
  FLines.Add(Ends, Drawn);
  Result := Line.Key;
end;

// Seamly2D crosses lines through pairs of points, and we cross edges, so there
// has to be a line between them
function TSeamlyPatternReader.LineBetween(Element: TDOMElement; const First, Second: TPlacedObject; out Line: TCrossedLine): boolean;
begin
  Line := Default(TCrossedLine);
  Result := False;
  if First.Key = Second.Key then
  begin
    LeaveOutObject(Element, Format(rsSeamlySamePoint, [First.SeamlyName]));
    Exit;
  end;
  Line.Key := AddDrawnLine(First, Second);
  Result := Line.Key <> '';
  if Result then
    Line.Reversed := TLineObject(FPattern.FindNode(Line.Key)).StartKey <> First.Key
  else
    LeaveOutObject(Element, FPattern.LastError);
end;

// The line some of their tools draw to the point they place
procedure TSeamlyPatternReader.DrawLine(Element: TDOMElement; const From, Till: TPlacedObject);
var
  Style: string;
begin
  // Its name before version 0.6.1, and since
  Style := AttributeOf(Element, 'typeLine');
  if Style = '' then
    Style := AttributeOf(Element, 'lineType');
  if (Style <> '') and (Style <> NO_LINE) and (Till.Key <> '') then
    AddDrawnLine(From, Till);
end;

// An object made on the way, such as a line, may have a name one of theirs is
// to have, as Line_A_B. It then gives it up.
procedure TSeamlyPatternReader.FreeTheName(const Name: string; ForObject: TDraftObject);
var
  Holder: TDraftObject;
begin
  Holder := FPattern.FindObject(Name);
  if Assigned(Holder) and (Holder <> ForObject) then
    FPattern.Rename(Holder, FPattern.FreeObjectName(Name));
end;

// Our name for the point
function TSeamlyPatternReader.PointName(Element: TDOMElement): string;
begin
  Result := FNames[Element];
  FreeTheName(Result, nil);
end;

// A name for a point of our own that no point of theirs is to have, so that
// what is written with it stays right
function TSeamlyPatternReader.HelperName: string;
begin
  repeat
    Inc(FHelperCount);
    Result := HELPER_PREFIX + IntToStr(FHelperCount);
  until not FPointNames.ContainsKey(LowerCase(Result)) and not Assigned(FPattern.FindObject(Result));
end;

// Our name for a curve, the next free one like theirs
function TSeamlyPatternReader.CurveName(const Prefix, Rest: string): string;
begin
  Result := FPattern.FreeObjectName(ImportedNames(TStringArray.Create(Prefix + Rest), FALLBACK_CURVE)[0]);
end;

// Remembers the point made for Element, or leaves it out when there is none
function TSeamlyPatternReader.Finish(Element: TDOMElement; Point: TPointObject): TPlacedObject;
begin
  if Assigned(Point) then
    Exit(FinishAs(AttributeOf(Element, 'id'), AttributeOf(Element, 'name'), Point));
  Result := Default(TPlacedObject);
  LeaveOutObject(Element, FPattern.LastError);
end;

// Remembers a point by their ID and name for it
function TSeamlyPatternReader.FinishAs(const Id, SeamlyName: string; Point: TPointObject): TPlacedObject;
begin
  Result := Default(TPlacedObject);
  Result.Key := Point.Key;
  Result.Name := Point.Name;
  Result.SeamlyName := ShortenedText(SeamlyName, NAME_MAX_LENGTH);
  FObjects.AddOrSetValue(Id, Result);
  FPoints.AddOrSetValue(SeamlyName, Result);
end;

procedure TSeamlyPatternReader.ReadSingle(Element: TDOMElement);
var
  XText, YText: string;
begin
  if Translated(Element, 'x', '', '', XText) and Translated(Element, 'y', '', '', YText) then
    Finish(Element, FPattern.AddFreePoint(PointName(Element), XText, YText));
end;

procedure TSeamlyPatternReader.ReadEndLine(Element: TDOMElement);
var
  Base: TPlacedObject;
  LengthText, AngleText: string;
begin
  if Placed(Element, 'basePoint', Base) and Translated(Element, 'length', '', '', LengthText) and
    Translated(Element, 'angle', '', '', AngleText) then
    DrawLine(Element, Base, Finish(Element, FPattern.AddOffsetPoint(PointName(Element), Base.Key, omPolar, LengthText, AngleText)));
end;

// A number of theirs that may end with its point, which ours may not
function WithoutLastPoint(const Number: string): string;
begin
  Result := Number;
  if Result.EndsWith('.') then
    SetLength(Result, Length(Result) - 1);
end;

// Whether Text, a formula of theirs, is only a share of the line from First to
// Second, such as CurrentLength / 2 or 0.25 * Line_A_B; Share is then ours,
// from 0 to 1
function TSeamlyPatternReader.LineShare(const Text: string; const First, Second: TPlacedObject; out Share: string): boolean;
var
  Rest, Name: string;
  Value: double;
  Position: integer;
  Divided: boolean;
begin
  Share := '';
  Result := False;
  Rest := StringReplace(Text, ' ', '', [rfReplaceAll]);
  for Name in TStringArray.Create(CURRENT_LENGTH, LINE_LENGTH_PREFIX + First.SeamlyName + '_' + Second.SeamlyName,
      LINE_LENGTH_PREFIX + Second.SeamlyName + '_' + First.SeamlyName) do
  begin
    if Rest = Name then
      Rest := '1'
    else if Rest.StartsWith(Name + '*') or Rest.StartsWith(Name + '/') then
    begin
      Position := Length(Name) + 1;
      Divided := Rest[Position] = '/';
      Rest := Copy(Rest, Position + 1, MaxInt);
      if not IsPlainNumber(Rest, Value) then
        Exit;
      if Divided then
      begin
        if Value < 1 then
          Exit;
        Share := '1 / ' + WithoutLastPoint(Rest);
        Exit(True);
      end;
    end
    else if Rest.EndsWith('*' + Name) then
      Rest := Copy(Rest, 1, Length(Rest) - Length(Name) - 1)
    else
      Continue;
    Result := IsPlainNumber(Rest, Value) and (Value >= 0) and (Value <= 1);
    if Result then
      Share := WithoutLastPoint(Rest);
    Exit;
  end;
end;

procedure TSeamlyPatternReader.ReadAlongLine(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  Share, LengthText: string;
  Point: TPointObject;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) then
    Exit;
  if LineShare(AttributeOf(Element, 'length'), First, Second, Share) then
    Point := FPattern.AddBetweenPoint(PointName(Element), First.Key, Second.Key, amRatio, Share)
  else
  begin
    if not Translated(Element, 'length', Format('distance(%s, %s)', [First.Name, Second.Name]), '', LengthText) then
      Exit;
    Point := FPattern.AddOffsetPoint(PointName(Element), First.Key, omPolar, LengthText, Format('direction(%s, %s)', [First.Name, Second.Name]));
  end;
  DrawLine(Element, First, Finish(Element, Point));
end;

procedure TSeamlyPatternReader.ReadNormal(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  LengthText, AngleText, Turned: string;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) or not Translated(Element, 'length', '', '', LengthText) then
    Exit;
  Turned := Format('direction(%s, %s) + 90', [First.Name, Second.Name]);
  if AttributeOf(Element, 'angle') <> '' then
  begin
    if not Translated(Element, 'angle', '', '', AngleText) then
      Exit;
    AngleText := FormulaTerm(AngleText);
    if AngleText.StartsWith('-') then
      AngleText := '(' + AngleText + ')';
    if AngleText <> '0' then
      Turned := Turned + ' + ' + AngleText;
  end;
  DrawLine(Element, First, Finish(Element, FPattern.AddOffsetPoint(PointName(Element), First.Key, omPolar, LengthText, Turned)));
end;

procedure TSeamlyPatternReader.ReadBisector(Element: TDOMElement);
var
  First, Corner, Third: TPlacedObject;
  LengthText, Halfway, Forward, Turned: string;
  Point: TOffsetPoint;
  Turn: double;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Corner) or not Placed(Element, 'thirdPoint', Third) or not
    Translated(Element, 'length', '', '', LengthText) then
    Exit;
  Forward := Format('direction(%s, %s)', [Corner.Name, First.Name]);
  Turned := Format('direction(%s, %s)', [Corner.Name, Third.Name]);
  Halfway := Format('bisect(%s, %s)', [Forward, Turned]);
  Point := FPattern.AddOffsetPoint(PointName(Element), Corner.Key, omPolar, LengthText, Halfway);
  if Assigned(Point) and (FChosen < MAX_CHOSEN_CROSSINGS) then
  begin
    Inc(FChosen);
    FPattern.Evaluate;
    // A straight line has no direction halfway: theirs then goes half the turn
    // on from the first. Written out, it is the same for any corner.
    Turned := Turned + ' - ' + Forward;
    if (Point.State = esError) and FPattern.EvaluateText(Turned, Turn) and not FPattern.EvaluateText(Halfway, Turn) and
      FPattern.SetFormula(Point, 'angle', Format('%s + (%s - mod(%1:s - (%s), 360)) / 2', [Forward, JUST_PAST_STRAIGHT, Turned])) then
      Report(FNotes, FMoreNotes, Format(rsSeamlyStraightCorner, [Point.Name]));
  end;
  DrawLine(Element, Corner, Finish(Element, Point));
end;

// Level with one point and square to the other
procedure TSeamlyPatternReader.ReadCorner(Element: TDOMElement);
var
  First, Second, Point: TPlacedObject;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) then
    Exit;
  Point := Finish(Element, FPattern.AddFreePoint(PointName(Element), First.Name + '.x', Second.Name + '.y'));
  DrawLine(Element, First, Point);
  DrawLine(Element, Second, Point);
end;

procedure TSeamlyPatternReader.ReadLineCrossing(Element: TDOMElement);
var
  First, Second, Third, Fourth: TPlacedObject;
  LineA, LineB: TCrossedLine;
begin
  if PlacedPair(Element, 'p1Line1', 'p2Line1', First, Second) and PlacedPair(Element, 'p1Line2', 'p2Line2', Third, Fourth) and
    LineBetween(Element, First, Second, LineA) and LineBetween(Element, Third, Fourth, LineB) then
    Finish(Element, FPattern.AddIntersectPoint(PointName(Element), LineA.Key, LineB.Key, True, True, 1));
end;

procedure TSeamlyPatternReader.ReadFoot(Element: TDOMElement; AtAngle: boolean);
var
  Base, First, Second: TPlacedObject;
  Line: TCrossedLine;
  AngleText: string;
  Direction: TProjectDirection;
begin
  AngleText := '';
  Direction := pdPerpendicular;
  if not Placed(Element, 'basePoint', Base) or not PlacedPair(Element, 'p1Line', 'p2Line', First, Second) then
    Exit;
  if AtAngle then
  begin
    Direction := pdAngle;
    if not Translated(Element, 'angle', '', '', AngleText) then
      Exit;
  end;
  if LineBetween(Element, First, Second, Line) then
    DrawLine(Element, Base, Finish(Element, FPattern.AddProjectPoint(PointName(Element), Base.Key, Line.Key, Direction, AngleText, True)));
end;

// Which crossing Seamly2D takes, worked out at the values now: the one between
// the line's points when only one is, and otherwise the nearer to the first
function TSeamlyPatternReader.ContactPick(Contact: TCircleEdgePoint; const Centre, First: TPlacedObject; const Line: TCrossedLine): integer;
var
  Edge: TLineObject;
  Crossings: TEdgeCrossingArray;
  CentrePosition, FirstPosition: TVec2;
  Further: integer;

  function OnLine(const Crossing: TEdgeCrossing): boolean;
  begin
    Result := (Crossing.Position >= -ON_LINE_TOLERANCE) and (Crossing.Position <= Edge.Length + ON_LINE_TOLERANCE);
  end;

begin
  Result := 1;
  if FChosen < MAX_CHOSEN_CROSSINGS then
  begin
    Inc(FChosen);
    FPattern.Evaluate;
  end;
  if Contact.State <> esValid then
  begin
    // A circle that misses the line is a problem to list, not a choice
    if Contact.State <> esInvalid then
      Report(FNotes, FMoreNotes, Format(rsSeamlyFirstCrossing, [Contact.Name]));
    Exit;
  end;
  Edge := TLineObject(FPattern.FindNode(Line.Key));
  CentrePosition := TPointObject(FPattern.FindNode(Centre.Key)).Position;
  FirstPosition := TPointObject(FPattern.FindNode(First.Key)).Position;
  Crossings := CrossCircleEdge(CentrePosition, Distance(CentrePosition, Contact.Position), Edge, True);
  if Length(Crossings) < 2 then
    Exit;
  // Along the line from the first point to the second, whichever way ours runs
  Further := 1;
  if Line.Reversed then
    Further := 0;
  if OnLine(Crossings[0]) <> OnLine(Crossings[1]) then
    Result := Ord(OnLine(Crossings[1])) + 1
  // As near as the other counts as nearer
  else if Distance(FirstPosition, Crossings[Further].Point) <= Distance(FirstPosition, Crossings[1 - Further].Point) + ON_LINE_TOLERANCE then
    Result := Further + 1
  else
    Result := 2 - Further;
end;

procedure TSeamlyPatternReader.ReadContact(Element: TDOMElement);
var
  Centre, First, Second: TPlacedObject;
  Line: TCrossedLine;
  RadiusText: string;
  Contact: TCircleEdgePoint;
  Pick: integer;
begin
  if not Placed(Element, 'center', Centre) or not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) or not
    Translated(Element, 'radius', '', '', RadiusText) or not LineBetween(Element, First, Second, Line) then
    Exit;
  Contact := FPattern.AddCircleEdgePoint(PointName(Element), Centre.Key, RadiusText, Line.Key, True, 1);
  if Assigned(Contact) then
  begin
    Pick := ContactPick(Contact, Centre, First, Line);
    // Nothing is built on it yet, so it can be made again
    if (Pick <> 1) and FPattern.Delete(Contact) then
      Contact := FPattern.AddCircleEdgePoint(PointName(Element), Centre.Key, RadiusText, Line.Key, True, Pick);
  end;
  Finish(Element, Contact);
end;

// Theirs is the crossing past the line's second point, so it is always the one
// further along the line
procedure TSeamlyPatternReader.ReadShoulder(Element: TDOMElement);
var
  Centre, First, Second, Point: TPlacedObject;
  Line: TCrossedLine;
  LengthText: string;
  Pick: integer;
begin
  if not Placed(Element, 'pShoulder', Centre) or not PlacedPair(Element, 'p1Line', 'p2Line', First, Second) or not
    Translated(Element, 'length', '', '', LengthText) or not LineBetween(Element, First, Second, Line) then
    Exit;
  Pick := 2;
  if Line.Reversed then
    Pick := 1;
  Point := Finish(Element, FPattern.AddCircleEdgePoint(PointName(Element), Centre.Key, LengthText, Line.Key, True, Pick));
  if Point.Key = '' then
    Exit;
  SetLength(FShoulders, Length(FShoulders) + 1);
  FShoulders[High(FShoulders)].Key := Point.Key;
  FShoulders[High(FShoulders)].FirstKey := First.Key;
  FShoulders[High(FShoulders)].SecondKey := Second.Key;
  DrawLine(Element, Centre, Point);
end;

procedure TSeamlyPatternReader.ReadCircles(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  RadiusA, RadiusB: string;
  Pick: integer;
begin
  if not PlacedPair(Element, 'c1Center', 'c2Center', First, Second) or not Translated(Element, 'c1Radius', '', '', RadiusA) or
    not Translated(Element, 'c2Radius', '', '', RadiusB) then
    Exit;
  // Their first crossing is to the right going from one centre to the other, and our first to the left
  Pick := 2;
  if AttributeOf(Element, 'crossPoint') = '2' then
    Pick := 1;
  Finish(Element, FPattern.AddCircleCirclePoint(PointName(Element), First.Key, RadiusA, Second.Key, RadiusB, Pick));
end;

procedure TSeamlyPatternReader.ReadLine(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  Line: TCrossedLine;
begin
  if PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) then
    LineBetween(Element, First, Second, Line);
end;

// Remembers the curve made for Element, by its ID and by the name formulas read
// it with, or leaves it out when there is none
procedure TSeamlyPatternReader.FinishCurve(Element: TDOMElement; Edge: TEdgeObject; var Item: TPlacedObject);
begin
  if not Assigned(Edge) then
  begin
    LeaveOutObject(Element, FPattern.LastError);
    Exit;
  end;
  Item.Key := Edge.Key;
  Item.Source := Edge.Key;
  Item.SeamlyName := CurveNameOf(Element, Item);
  FObjects.AddOrSetValue(AttributeOf(Element, 'id'), Item);
  FCurves.AddOrSetValue(Item.SeamlyName, Item);
end;

procedure TSeamlyPatternReader.ReadCurve(Element: TDOMElement);
var
  First, Last, Item: TPlacedObject;
  AngleA, AngleB: string;
  Curvature: double;
begin
  if not PlacedPair(Element, 'point1', 'point4', First, Last) or not Translated(Element, 'angle1', '', '', AngleA) or not
    Translated(Element, 'angle2', '', '', AngleB) then
    Exit;
  Item := CurveBetween(CURVE_PREFIX, First, Last);
  if AttributeOf(Element, 'type') = 'simple' then
  begin
    Curvature := NumberOf(Element, 'kCurve', 1);
    Item.Handles[0] := HandleShare(First, Last, Curvature * NumberOf(Element, 'kAsm1', 1));
    Item.Handles[1] := HandleShare(First, Last, Curvature * NumberOf(Element, 'kAsm2', 1));
  end
  else if not Translated(Element, 'length1', '', '', Item.Handles[0]) or not Translated(Element, 'length2', '', '', Item.Handles[1]) then
    Exit;
  FinishCurve(Element, FPattern.AddCurve(First.Key, Last.Key, AngleA, Item.Handles[0], AngleB, Item.Handles[1], erConstruction,
    CurveName(CURVE_PREFIX, First.Name + '_' + Last.Name)), Item);
end;

// A cubic curve given by its four points
procedure TSeamlyPatternReader.ReadCurveByPoints(Element: TDOMElement);
var
  First, Second, Third, Last, Item: TPlacedObject;
  AngleA, AngleB: string;
begin
  if not PlacedPair(Element, 'point1', 'point2', First, Second) or not PlacedPair(Element, 'point3', 'point4', Third, Last) then
    Exit;
  Item := CurveBetween(CURVE_PREFIX, First, Last);
  HandleTo(First, Second, Item.Handles[0], AngleA);
  HandleTo(Last, Third, Item.Handles[1], AngleB);
  FinishCurve(Element, FPattern.AddCurve(First.Key, Last.Key, AngleA, Item.Handles[0], AngleB, Item.Handles[1], erConstruction,
    CurveName(CURVE_PREFIX, First.Name + '_' + Last.Name)), Item);
end;

// Their angles are those of the handles, the first back towards the node
// before; ours are the way the curve runs. A node is a corner when its two
// handles are not in line.
procedure TSeamlyPatternReader.ReadCurvePath(Element: TDOMElement);
var
  Child: TDOMNode;
  Node: TDOMElement;
  Nodes: array of TPlacedObject;
  Keys, Angles, AnglesIn, LengthsIn, LengthsOut: TStringArray;
  Item: TPlacedObject;
  // Of the handle after the last node read
  FactorOut: double;
  Curvature: double;
  Count, Index: integer;
begin
  Nodes := nil;
  FactorOut := 1;
  Keys := nil;
  Angles := nil;
  AnglesIn := nil;
  LengthsIn := nil;
  LengthsOut := nil;
  Curvature := NumberOf(Element, 'kCurve', 1);
  Child := NextElement(Element.FirstChild);
  while Assigned(Child) do
  begin
    Node := TDOMElement(Child);
    Child := NextElement(Child.NextSibling);
    if not IsElement(Node, ['pathPoint']) then
      Continue;
    Count := Length(Nodes) + 1;
    Index := Count - 1;
    SetLength(Nodes, Count);
    SetLength(Keys, Count);
    SetLength(Angles, Count);
    SetLength(AnglesIn, Count);
    SetLength(LengthsIn, Count);
    SetLength(LengthsOut, Count);
    if not PlacedById(Element, AttributeOf(Node, 'pSpline'), Nodes[Index]) then
      Exit;
    Keys[Index] := Nodes[Index].Key;
    if AttributeOf(Element, 'type') = 'path' then
    begin
      if not TranslatedText(Element, AttributeOf(Node, 'angle'), '', '', Angles[Index]) then
        Exit;
      AnglesIn[Index] := Angles[Index];
      if Index > 0 then
      begin
        LengthsIn[Index] := HandleShare(Nodes[Index - 1], Nodes[Index], Curvature * NumberOf(Node, 'kAsm1', 1));
        LengthsOut[Index - 1] := HandleShare(Nodes[Index - 1], Nodes[Index], FactorOut);
      end;
      FactorOut := Curvature * NumberOf(Node, 'kAsm2', 1);
    end
    else
    begin
      if not TranslatedText(Element, AttributeOf(Node, 'angle1'), '', '', AnglesIn[Index]) or not
        TranslatedText(Element, AttributeOf(Node, 'angle2'), '', '', Angles[Index]) or not
        TranslatedText(Element, AttributeOf(Node, 'length1'), '', '', LengthsIn[Index]) or not
        TranslatedText(Element, AttributeOf(Node, 'length2'), '', '', LengthsOut[Index]) then
        Exit;
      AnglesIn[Index] := TurnedBack(AnglesIn[Index]);
    end;
  end;
  if Length(Nodes) > 0 then
  begin
    // The last node has no way out
    Angles[High(Angles)] := AnglesIn[High(Angles)];
    for Index := 0 to High(Angles) do
      if SameDirection(Angles[Index], AnglesIn[Index]) then
        AnglesIn[Index] := '';
    Item := CurveBetween(PATH_PREFIX, Nodes[0], Nodes[High(Nodes)]);
    FinishCurve(Element, FPattern.AddCurvePath(Keys, Angles, AnglesIn, LengthsIn, LengthsOut, erConstruction,
      CurveName(PATH_PREFIX, Nodes[0].Name + '_' + Nodes[High(Nodes)].Name)), Item);
  end
  else
  begin
    // Refused, with the reason to report
    Item := Default(TPlacedObject);
    FinishCurve(Element, FPattern.AddCurvePath([], [], [], []), Item);
  end;
end;

// Every third point is a node, with the end of a handle either side of it. They
// keep a node smooth, turning the handle after it in line with the one before.
procedure TSeamlyPatternReader.ReadCurvePathByPoints(Element: TDOMElement);
var
  Child: TDOMNode;
  Points: array of TPlacedObject;
  Keys, Angles, LengthsIn, LengthsOut: TStringArray;
  Item: TPlacedObject;
  Last, Index, Place: integer;
  Unused: string;
begin
  Points := nil;
  Child := NextElement(Element.FirstChild);
  while Assigned(Child) do
  begin
    if IsElement(Child, ['pathPoint']) then
    begin
      SetLength(Points, Length(Points) + 1);
      if not PlacedById(Element, AttributeOf(TDOMElement(Child), 'pSpline'), Points[High(Points)]) then
        Exit;
    end;
    Child := NextElement(Child.NextSibling);
  end;
  // Points after the last whole curve are not used
  Last := (Length(Points) - 1) div 3;
  Keys := nil;
  Angles := nil;
  LengthsIn := nil;
  LengthsOut := nil;
  SetLength(Keys, Last + 1);
  SetLength(Angles, Last + 1);
  SetLength(LengthsIn, Last + 1);
  SetLength(LengthsOut, Last + 1);
  if Length(Points) > 0 then
    for Index := 0 to Last do
    begin
      Place := Index * 3;
      Keys[Index] := Points[Place].Key;
      if Index < Last then
        HandleTo(Points[Place], Points[Place + 1], LengthsOut[Index], Angles[Index])
      else
        // Read only when it has no handle either
        Angles[Index] := '0';
      if Index = 0 then
        Continue;
      HandleTo(Points[Place], Points[Place - 1], LengthsIn[Index], Unused);
      // With no handle before it, the one after gives the direction
      if LengthsIn[Index] <> '0' then
        HandleTo(Points[Place - 1], Points[Place], Unused, Angles[Index]);
    end;
  Item := Default(TPlacedObject);
  if Last > 0 then
  begin
    Item := CurveBetween(PATH_PREFIX, Points[0], Points[Last * 3]);
    FinishCurve(Element, FPattern.AddCurvePath(Keys, Angles, LengthsIn, LengthsOut, erConstruction,
      CurveName(PATH_PREFIX, Points[0].Name + '_' + Points[Last * 3].Name)), Item);
  end
  else
    FinishCurve(Element, FPattern.AddCurvePath([], [], [], []), Item);
end;

// Theirs runs anticlockwise from its first angle to its second, whichever is
// the greater. Ours does when the second is.
procedure TSeamlyPatternReader.ReadArc(Element: TDOMElement; ByLength: boolean);
var
  Centre, Item: TPlacedObject;
  RadiusText, StartText, EndText, Name: string;
  // As their formulas read it, without what makes ours run anticlockwise
  TheirEnd: string;
  StartAngle, EndAngle, Sweep: double;
begin
  if not Placed(Element, 'center', Centre) or not Translated(Element, 'radius', '', '', RadiusText) or not
    Translated(Element, 'angle1', '', '', StartText) then
    Exit;
  Item := CurveBetween(ARC_PREFIX, Centre, Centre);
  Name := CurveName(ARC_PREFIX, Centre.Name + '_' + AttributeOf(Element, 'id'));
  if ByLength then
  begin
    if not Translated(Element, 'length', '', '', EndText) then
      Exit;
    EndText := Format('%s + %s / %s * 180 / PI', [InBrackets(StartText), InBrackets(EndText), InBrackets(RadiusText)]);
    TheirEnd := Format('mod(%s, 360)', [EndText]);
  end
  else
  begin
    if not Translated(Element, 'angle2', '', '', EndText) then
      Exit;
    TheirEnd := EndText;
    if TextToFiniteFloat(StartText, StartAngle) and TextToFiniteFloat(EndText, EndAngle) then
    begin
      Sweep := NormalizeAngle(EndAngle - StartAngle);
      if SameDirection(StartText, EndText) then
      begin
        Item.Handles[0] := StartText;
        Item.Handles[1] := TheirEnd;
        FinishCurve(Element, FPattern.AddCircle(Centre.Key, RadiusText, erConstruction, Name), Item);
        if (Item.Key <> '') and not SameDirection(StartText, '0') then
          Report(FNotes, FMoreNotes, Format(rsSeamlyFullCircle, [Name, StartText]));
        Exit;
      end;
      EndText := AngleNumber(StartAngle + Sweep);
    end
    else if StartText = '0' then
      EndText := Format('mod(%s, 360)', [EndText])
    else
      EndText := Format('%s + mod(%s - %0:s, 360)', [InBrackets(StartText), InBrackets(EndText)]);
  end;
  Item.Handles[0] := StartText;
  Item.Handles[1] := TheirEnd;
  FinishCurve(Element, FPattern.AddArc(Centre.Key, RadiusText, StartText, EndText, erConstruction, Name), Item);
end;

// The two parts of a curve cut at a point have the IDs after the point's.
// Formulas read them by the names of their ends, as any curve. When the point
// was left out, so are they.
procedure TSeamlyPatternReader.RememberParts(Element: TDOMElement; const Curve, Point: TPlacedObject);
var
  Item: TPlacedObject;
  Id: int64;
  Part: integer;
begin
  if (Curve.Prefix = '') or not TryStrToInt64(AttributeOf(Element, 'id'), Id) or (Id < 0) or (Id > MaxInt) then
    Exit;
  for Part := 1 to 2 do
  begin
    Item := Default(TPlacedObject);
    Item.Prefix := Curve.Prefix;
    if Point.Key <> '' then
    begin
      Item.CutEdge := Curve.Key;
      Item.CutPoint := Point.Key;
    end;
    Item.Part := Part;
    Item.FirstName := Curve.FirstName;
    Item.LastName := Curve.LastName;
    if CentreNamed(Curve.Prefix) then
      Item.SeamlyName := Curve.Prefix + Curve.FirstName + '_' + IntToStr(Id + Part)
    else
    begin
      if Part = 1 then
        Item.LastName := Point.SeamlyName
      else
        Item.FirstName := Point.SeamlyName;
      Item.SeamlyName := TheirName(Item.Prefix + Item.FirstName + '_' + Item.LastName);
    end;
    Item.Radii := Curve.Radii;
    // The radius of an arc's part is the arc's
    if FPattern.FindNode(Curve.Source) is TRoundEdge then
      Item.Source := Curve.Source;
    if not FObjects.ContainsKey(IntToStr(Id + Part)) then
      FObjects.Add(IntToStr(Id + Part), Item);
    FCurves.AddOrSetValue(Item.SeamlyName, Item);
  end;
end;

// They move a cut that is past an end of the curve to 1 mm inside it, so there
// are always two parts. Its formula does the same when it needs to at the
// values now; otherwise it stays as it was written.
procedure TSeamlyPatternReader.KeepInside(Point: TAlongEdgePoint; const Curve: TPlacedObject; const LengthText: string);
var
  Edge: TEdgeObject;
  Ours, Text: string;
  Value, Margin: double;
begin
  Edge := TEdgeObject(FPattern.FindNode(Curve.Key));
  // One past the end may be invalid until this keeps it inside
  if not KnownNow(Point, Format(rsSeamlyUnsureCut, [Point.Name, Edge.DisplayName])) and (Point.State <> esInvalid) then
    Exit;
  if (Edge.State <> esValid) or not FPattern.EvaluateText(LengthText, Value) then
    Exit;
  Margin := CUT_MARGIN - ON_LINE_TOLERANCE;
  Value := Value * MILLIMETRES_PER_UNIT[FPattern.Units];
  if (Value >= Margin) and (Value <= Edge.Length - Margin) then
    Exit;
  Ours := Edge.DisplayName;
  Text := LengthText;
  // On an arc, a length below nothing is from its other end
  if (Curve.Prefix = ARC_PREFIX) and (Value < 0) then
    Text := Format('%s.length + %s', [Ours, InBrackets(LengthText)]);
  if FPattern.SetFormula(Point, 'value', Format('min(max(%s, 1mm), %s.length - 1mm)', [Text, Ours])) and
    ((Curve.Prefix <> ARC_PREFIX) or (Value >= 0) or (Value < Margin - Edge.Length)) then
    Report(FNotes, FMoreNotes, Format(rsSeamlyCutAtEnd, [Point.Name, Ours]));
end;

procedure TSeamlyPatternReader.ReadCut(Element: TDOMElement);
var
  Curve, Placing: TPlacedObject;
  LengthText: string;
  Point: TAlongEdgePoint;
begin
  if not Placed(Element, CutAttribute(AttributeOf(Element, 'type')), Curve) or not Translated(Element, 'length', '', '', LengthText) then
    Exit;
  Point := FPattern.AddAlongEdgePoint(PointName(Element), Curve.Key, AttributeOf(Element, 'direction') = BACKWARD, amLength, LengthText);
  if Assigned(Point) then
    KeepInside(Point, Curve, LengthText);
  Placing := Finish(Element, Point);
  if Placing.Key <> '' then
    RememberParts(Element, Curve, Placing);
end;

// They look ahead along the angle first, and behind only when nothing is there.
// Ours takes the nearest either way. Where that is another crossing, the point
// is made again where a line crosses the curve, whose crossings can be chosen.
function TSeamlyPatternReader.CrossAhead(Element: TDOMElement; Point: TProjectPoint; const Base, Curve: TPlacedObject;
  const AngleText: string): TPointObject;
var
  From: TVec2;
  Along: TEdgePieceArray;
  Crossings: TEdgeCrossingArray;
  Angle: double;
  Index: integer;
  Helper: TOffsetPoint;
  Line: TLineObject;
begin
  Result := Point;
  if not KnownNow(Point, Format(rsSeamlyNearestCrossing, [Point.Name, FPattern.FindNode(Curve.Key).DisplayName])) or not
    FPattern.EvaluateText(AngleText, Angle) then
    Exit;
  From := TPointObject(FPattern.FindNode(Base.Key)).Position;
  Along := nil;
  SetLength(Along, 1);
  Along[0] := LinePiece(Line2(From, PolarPoint(From, 1, Angle)), NegInfinity, Infinity, 0, 1);
  Crossings := CrossPieces(Along, TEdgeObject(FPattern.FindNode(Curve.Key)).Pieces(False));
  for Index := 0 to High(Crossings) do
  begin
    if Crossings[Index].Position < -ON_LINE_TOLERANCE then
      Continue;
    if PointsNear(Crossings[Index].Point, Point.Position) or not FPattern.Delete(Point) then
      Exit;
    Result := nil;
    Helper := FPattern.AddOffsetPoint(HelperName, Base.Key, omPolar, HELPER_LENGTH, AngleText);
    if not Assigned(Helper) then
      Exit;
    Line := FPattern.AddLine(Base.Key, Helper.Key);
    if Assigned(Line) then
      Result := FPattern.AddIntersectPoint(PointName(Element), Line.Key, Curve.Key, True, False, Index + 1);
    Exit;
  end;
end;

procedure TSeamlyPatternReader.ReadCurveCrossing(Element: TDOMElement);
var
  Base, Curve, Placing: TPlacedObject;
  AngleText: string;
  Point: TProjectPoint;
  Crossing: TPointObject;
begin
  if not PlacedPair(Element, 'basePoint', 'curve', Base, Curve) or not Translated(Element, 'angle', '', '', AngleText) then
    Exit;
  Point := FPattern.AddProjectPoint(PointName(Element), Base.Key, Curve.Key, pdAngle, AngleText, False);
  Crossing := Point;
  if Assigned(Point) then
    Crossing := CrossAhead(Element, Point, Base, Curve, AngleText);
  Placing := Finish(Element, Crossing);
  DrawLine(Element, Base, Placing);
  if Placing.Key <> '' then
    RememberParts(Element, Curve, Placing);
end;

// What an operation does, without what it does it to
function TSeamlyPatternReader.OperationSpec(Element: TDOMElement; const Kind: string; out Spec: TTransformSpec): boolean;
var
  First, Second: TPlacedObject;
  Turn: double;
begin
  Spec := Default(TTransformSpec);
  Spec.Suffix := ShortenedText(LatinName(AttributeOf(Element, 'suffix')), SUFFIX_MAX_LENGTH);
  Result := False;
  case Kind of
    'rotation':
    begin
      Spec.Kind := tkRotate;
      if not Placed(Element, 'center', First) or not Translated(Element, 'angle', '', '', Spec.Angle) then
        Exit;
      Spec.Pivot := First.Key;
    end;
    'moving':
    begin
      Spec.Kind := tkMove;
      Spec.Polar := True;
      if not Translated(Element, 'length', '', '', Spec.Length) or not Translated(Element, 'angle', '', '', Spec.Angle) then
        Exit;
      if AttributeOf(Element, 'rotationAngle') <> '' then
      begin
        if not Translated(Element, 'rotationAngle', '', '', Spec.Rotate) then
          Exit;
        if TextToFiniteFloat(Spec.Rotate, Turn) and (Turn = 0) then
          Spec.Rotate := ''
        else if AttributeOf(Element, 'center') = '0' then
        begin
          LeaveOutObject(Element, rsSeamlyNoMiddle);
          Exit;
        end
        else if not Placed(Element, 'center', First) then
          Exit
        else
          // Theirs turns about the point once moved. Ours turns first and then
          // moves, which comes to the same.
          Spec.Pivot := First.Key;
      end;
    end;
    'flippingByLine':
    begin
      Spec.Kind := tkMirror;
      if not PlacedPair(Element, 'p1Line', 'p2Line', First, Second) then
        Exit;
      Spec.AxisA := First.Key;
      Spec.AxisB := Second.Key;
    end;
    else
    begin
      Spec.Kind := tkMirror;
      if not Placed(Element, 'center', First) then
        Exit;
      Spec.AxisA := First.Key;
      Spec.Angle := '0';
      if AttributeOf(Element, 'axisType') = UPRIGHT_AXIS then
        Spec.Angle := '90';
    end;
  end;
  Result := True;
end;

procedure TSeamlyPatternReader.LeaveOutCopy(Element: TDOMElement; const SeamlyName: string);
var
  Item: TPlacedObject;
begin
  Item := Default(TPlacedObject);
  Item.SeamlyName := TheirName(SeamlyName);
  FObjects.AddOrSetValue(AttributeOf(Element, 'idObject'), Item);
  if FNames.ContainsKey(Element) then
    FPoints.AddOrSetValue(Item.SeamlyName, Item)
  else
    FCurves.AddOrSetValue(Item.SeamlyName, Item);
end;

procedure TSeamlyPatternReader.RememberCopy(Element: TDOMElement; const Source: TPlacedObject; const CopyKey, Suffix: string);
var
  Item: TPlacedObject;
  Node: TDraftObject;
  Name: string;
begin
  Item := Source;
  Item.Key := CopyKey;
  Item.SeamlyName := TheirName(Source.SeamlyName + Suffix);
  Item.Moved := True;
  Item.CutEdge := '';
  Item.CutPoint := '';
  Node := TDraftObject(FPattern.FindNode(CopyKey));
  if (Node is TPointObject) and FNames.TryGetValue(Element, Name) and (Node.Name <> Name) then
  begin
    FreeTheName(Name, Node);
    FPattern.Rename(Node, Name);
  end;
  Item.Name := Node.Name;
  FObjects.AddOrSetValue(AttributeOf(Element, 'idObject'), Item);
  if Node is TPointObject then
    FPoints.AddOrSetValue(Item.SeamlyName, Item)
  else
    FCurves.AddOrSetValue(Item.SeamlyName, Item);
end;

// Rotates, moves or mirrors. What of it was left out has no copy, and the rest
// is copied. Ours copies at most so many at once, so a long list is several.
procedure TSeamlyPatternReader.ReadOperation(Element: TDOMElement);
var
  Spec: TTransformSpec;
  Items: array of TPlacedObject;
  Copies: array of TDOMElement;
  Source, Copied: TDOMNode;
  Item: TPlacedObject;
  Suffix: string;
  First, Next: integer;
  Batch: TStringList;
  Ready: boolean;

// Adds what Index copies to the batch, a curve with its end points, as a
// transform copies them too. False when they do not fit.
  function TakeIn(Index: integer): boolean;
  var
    Node: TEvalNode;
    Added: integer;
  begin
    Added := Batch.Add(Items[Index].Key);
    Node := FPattern.FindNode(Items[Index].Key);
    if Node is TEdgeObject then
    begin
      Batch.Add(TEdgeObject(Node).StartKey);
      Added := Batch.Add(TEdgeObject(Node).EndKey);
    end;
    Result := (Added >= 0) and (Batch.Count <= SOURCES_MAX_ITEMS);
  end;

  procedure CopyBatch;
  var
    Transform: TTransformObject;
    Node: TDraftObject;
    Keys: TTextMap;
    Index: integer;
  begin
    Spec.Sources := nil;
    SetLength(Spec.Sources, Next - First);
    for Index := First to Next - 1 do
      Spec.Sources[Index - First] := Items[Index].Key;
    Transform := FPattern.AddTransform(Spec);
    Keys := TTextMap.Create;
    try
      if Assigned(Transform) then
        for Node in FPattern.CopiesOf(Transform) do
          if Node is TPointCopy then
            Keys.AddOrSetValue(TPointCopy(Node).Source, Node.Key)
          else if Node is TEdgeCopy then
            Keys.AddOrSetValue(TEdgeCopy(Node).Source, Node.Key)
          else
      else
        LeaveOut(LabelOf(Element), FPattern.LastError);
      for Index := First to Next - 1 do
        if Keys.ContainsKey(Items[Index].Key) then
          RememberCopy(Copies[Index], Items[Index], Keys[Items[Index].Key], Suffix)
        else
          LeaveOutCopy(Copies[Index], Items[Index].SeamlyName + Suffix);
    finally
      FreeAndNil(Keys);
    end;
  end;

begin
  Items := nil;
  Copies := nil;
  Suffix := TheirName(AttributeOf(Element, 'suffix'));
  Ready := OperationSpec(Element, AttributeOf(Element, 'type'), Spec);
  Source := nil;
  Copied := nil;
  if Assigned(Element.FindNode('source')) and Assigned(Element.FindNode('destination')) then
  begin
    Source := NextElement(Element.FindNode('source').FirstChild);
    Copied := NextElement(Element.FindNode('destination').FirstChild);
  end;
  while Assigned(Source) and Assigned(Copied) do
  begin
    Item := Default(TPlacedObject);
    if FObjects.TryGetValue(AttributeOf(TDOMElement(Source), 'idObject'), Item) and Ready and Made(Item) then
    begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := Item;
      SetLength(Copies, Length(Copies) + 1);
      Copies[High(Copies)] := TDOMElement(Copied);
    end
    else
    begin
      if Item.SeamlyName = '' then
        Item.SeamlyName := ShortenedText(AttributeOf(TDOMElement(Source), 'idObject'), NAME_MAX_LENGTH);
      LeaveOutCopy(TDOMElement(Copied), Item.SeamlyName + Suffix);
      // When nothing is copied, one line says why
      if Ready then
        LeaveOut(Item.SeamlyName + Suffix, Format(rsSeamlyBuiltOn, [Item.SeamlyName]));
    end;
    Source := NextElement(Source.NextSibling);
    Copied := NextElement(Copied.NextSibling);
  end;
  Batch := TStringList.Create;
  try
    Batch.Sorted := True;
    Batch.Duplicates := dupIgnore;
    First := 0;
    while First < Length(Items) do
    begin
      if FPattern.ObjectCount > OBJECTS_MAX_ITEMS - TOOL_MAX_OBJECTS then
      begin
        LeaveOut(LabelOf(Element), rsSeamlyPatternFull);
        Exit;
      end;
      Batch.Clear;
      Next := First;
      while (Next < Length(Items)) and TakeIn(Next) do
        Inc(Next);
      CopyBatch;
      First := Next;
    end;
  finally
    FreeAndNil(Batch);
  end;
end;

// Whether Point, just made, can be worked out at the values now, so the crossing
// it takes can be chosen. Otherwise Unsure is listed, as it may be the wrong one.
function TSeamlyPatternReader.KnownNow(Point: TPointObject; const Unsure: string): boolean;
begin
  if FChosen < MAX_CHOSEN_CROSSINGS then
  begin
    Inc(FChosen);
    FPattern.Evaluate;
  end;
  Result := Point.State = esValid;
  // Two that do not meet are a problem to list, not a choice
  if not Result and (Point.State <> esInvalid) then
    Report(FNotes, FMoreNotes, Unsure);
end;

function TSeamlyPatternReader.PositionOf(const Key: string): TVec2;
begin
  Result := TPointObject(FPattern.FindNode(Key)).Position;
end;

// The point at the centre of an arc, a part of one or a copy; '' when it cannot
// be told
function TSeamlyPatternReader.ArcCentre(const Arc: TPlacedObject): string;
var
  Node: TEvalNode;
begin
  Node := FPattern.FindNode(Arc.Key);
  while Node is TSplitPart do
    Node := FPattern.FindNode(TSplitPart(Node).Source);
  // A copy of a part has the cut at one of its ends
  if (Node is TEdgeCopy) and not (FPattern.FindNode(TEdgeCopy(Node).Source) is TRoundEdge) then
    Exit('');
  if (Arc.Prefix <> ARC_PREFIX) or not (Node is TEdgeObject) then
    Exit('');
  Result := TEdgeObject(Node).StartKey;
end;

function TSeamlyPatternReader.PlacedCentre(Element: TDOMElement; const Arc: TPlacedObject; out Centre: TPlacedObject): boolean;
begin
  Centre := Default(TPlacedObject);
  Centre.Key := ArcCentre(Arc);
  Result := Centre.Key <> '';
  if Result then
    Centre.Name := FPattern.FindNode(Centre.Key).DisplayName
  else
    LeaveOutObject(Element, Format(rsSeamlyNoCentre, [Arc.SeamlyName]));
end;

// Of several crossings, from 1, the one to the right going from From to Till,
// or to the left
function SidePick(const Crossings: TEdgeCrossingArray; const From, Till: TVec2; OnRight: boolean): integer;
var
  Index: integer;
begin
  Result := 1;
  if Length(Crossings) > 1 then
    for Index := 0 to High(Crossings) do
      // Y is down, so what turns clockwise is positive
      if (Cross(Till - From, Crossings[Index].Point - From) > 0) = OnRight then
        Exit(Index + 1);
end;

// The highest crossing or the lowest; of two as high, the one further left or right
function HeightPick(const Crossings: TEdgeCrossingArray; Lowest, Rightmost: boolean): integer;
var
  Index: integer;
  Apart: TVec2;
  Better: boolean;
begin
  Result := 1;
  for Index := 1 to High(Crossings) do
  begin
    Apart := Crossings[Index].Point - Crossings[Result - 1].Point;
    if Abs(Apart.Y) > ON_LINE_TOLERANCE then
      Better := (Apart.Y > 0) = Lowest
    else
      Better := (Apart.X > 0) = Rightmost;
    if Better then
      Result := Index + 1;
  end;
end;

// The corner of a right angle over the line between two points, on an axis. It is
// where the circle on that line crosses the axis, ahead along it.
procedure TSeamlyPatternReader.ReadTriangle(Element: TDOMElement);
var
  AxisFirst, AxisSecond, First, Second: TPlacedObject;
  Line: TCrossedLine;
  Middle: TPointObject;
  Pick: integer;
begin
  if not PlacedPair(Element, 'axisP1', 'axisP2', AxisFirst, AxisSecond) or not
    PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) or not LineBetween(Element, AxisFirst, AxisSecond, Line) then
    Exit;
  Pick := 2;
  if Line.Reversed then
    Pick := 1;
  Middle := FPattern.AddBetweenPoint(HelperName, First.Key, Second.Key, amRatio, '0.5');
  if Assigned(Middle) then
    Finish(Element, FPattern.AddCircleEdgePoint(PointName(Element), Middle.Key, Format('distance(%s, %s) / 2', [First.Name, Second.Name]),
      Line.Key, True, Pick))
  else
    LeaveOutObject(Element, FPattern.LastError);
end;

// Moves a dart's two ends so that the line across it is straight when the dart
// is closed: the line's far end is turned about the tip as the dart closes, the
// line to it crosses the first leg, and that crossing is turned back.
procedure TSeamlyPatternReader.ReadTrueDarts(Element: TDOMElement);
var
  BaseFirst, BaseSecond, First, Tip, Third, Turned, Placing: TPlacedObject;
  Leg, Across: TCrossedLine;
  Helper, Crossing, Back: TPointObject;
  Ids, Theirs: array[1..2] of string;
  Ours, Opening: string;
  Index: integer;
begin
  for Index := 1 to 2 do
  begin
    Ids[Index] := AttributeOf(Element, 'point' + IntToStr(Index));
    Theirs[Index] := AttributeOf(Element, 'name' + IntToStr(Index));
    // Left out, until they are made
    Placing := Default(TPlacedObject);
    Placing.SeamlyName := ShortenedText(Theirs[Index], NAME_MAX_LENGTH);
    FObjects.AddOrSetValue(Ids[Index], Placing);
    FPoints.AddOrSetValue(Theirs[Index], Placing);
  end;
  if not PlacedPair(Element, 'baseLineP1', 'baseLineP2', BaseFirst, BaseSecond) or not PlacedPair(Element, 'dartP1', 'dartP2', First, Tip) or
    not Placed(Element, 'dartP3', Third) or not LineBetween(Element, Tip, First, Leg) then
    Exit;
  Opening := Format('direction(%s, %s) - direction(%0:s, %2:s)', [Tip.Name, First.Name, Third.Name]);
  Helper := FPattern.AddOffsetPoint(HelperName, Tip.Key, omPolar, Format('distance(%s, %s)', [Tip.Name, BaseSecond.Name]),
    Format('direction(%s, %s) + %s', [Tip.Name, BaseSecond.Name, Opening]));
  if not Assigned(Helper) then
  begin
    LeaveOutObject(Element, FPattern.LastError);
    Exit;
  end;
  Turned := Default(TPlacedObject);
  Turned.Key := Helper.Key;
  if not LineBetween(Element, BaseFirst, Turned, Across) then
    Exit;
  Ours := FDartNames[Ids[1]];
  FreeTheName(Ours, nil);
  Crossing := FPattern.AddIntersectPoint(Ours, Across.Key, Leg.Key, True, True, 1);
  if not Assigned(Crossing) then
  begin
    LeaveOutObject(Element, FPattern.LastError);
    Exit;
  end;
  Placing := FinishAs(Ids[1], Theirs[1], Crossing);
  Ours := FDartNames[Ids[2]];
  FreeTheName(Ours, nil);
  Back := FPattern.AddOffsetPoint(Ours, Tip.Key, omPolar, Format('distance(%s, %s)', [Tip.Name, Placing.Name]),
    Format('direction(%s, %s) - (%s)', [Tip.Name, Placing.Name, Opening]));
  if Assigned(Back) then
    FinishAs(Ids[2], Theirs[2], Back)
  else
    LeaveOutObject(Element, FPattern.LastError);
end;

// A line from a point touches a circle where the circle crosses another, the one
// on the line from the point to the centre
procedure TSeamlyPatternReader.ReadCircleTangent(Element: TDOMElement);
var
  Centre, From: TPlacedObject;
  RadiusText: string;
  Middle: TPointObject;
  Pick: integer;
begin
  if not Placed(Element, 'cCenter', Centre) or not Placed(Element, 'tangent', From) or not Translated(Element, 'cRadius', '', '', RadiusText) then
    Exit;
  // The sides are as in ReadCircles
  Pick := 2;
  if AttributeOf(Element, 'crossPoint') = SECOND_CHOICE then
    Pick := 1;
  Middle := FPattern.AddBetweenPoint(HelperName, From.Key, Centre.Key, amRatio, '0.5');
  if Assigned(Middle) then
    Finish(Element, FPattern.AddCircleCirclePoint(PointName(Element), Middle.Key, Format('distance(%s, %s) / 2', [From.Name, Centre.Name]),
      Centre.Key, RadiusText, Pick))
  else
    LeaveOutObject(Element, FPattern.LastError);
end;

// As ReadCircleTangent, but only where the arc is. The side is chosen when it
// touches twice.
procedure TSeamlyPatternReader.ReadArcTangent(Element: TDOMElement);
var
  Arc, Centre, From: TPlacedObject;
  RadiusText: string;
  Middle: TPointObject;
  Point: TCircleEdgePoint;
  Crossings: TEdgeCrossingArray;
  Pick: integer;
begin
  if not PlacedPair(Element, 'arc', 'tangent', Arc, From) or not PlacedCentre(Element, Arc, Centre) then
    Exit;
  Middle := FPattern.AddBetweenPoint(HelperName, From.Key, Centre.Key, amRatio, '0.5');
  if not Assigned(Middle) then
  begin
    LeaveOutObject(Element, FPattern.LastError);
    Exit;
  end;
  RadiusText := Format('distance(%s, %s) / 2', [From.Name, Centre.Name]);
  Point := FPattern.AddCircleEdgePoint(PointName(Element), Middle.Key, RadiusText, Arc.Key, False, 1);
  if Assigned(Point) and KnownNow(Point, Format(rsSeamlySeveralCrossings, [Point.Name])) then
  begin
    Crossings := CrossCircleEdge(Middle.Position, Distance(Middle.Position, PositionOf(From.Key)), TEdgeObject(FPattern.FindNode(Arc.Key)), False);
    Pick := SidePick(Crossings, PositionOf(From.Key), PositionOf(Centre.Key), AttributeOf(Element, 'crossPoint') <> SECOND_CHOICE);
    if (Pick <> 1) and FPattern.Delete(Point) then
      Point := FPattern.AddCircleEdgePoint(PointName(Element), Middle.Key, RadiusText, Arc.Key, False, Pick);
  end;
  Finish(Element, Point);
end;

procedure TSeamlyPatternReader.ReadArcCrossing(Element: TDOMElement);
var
  First, Second, FirstCentre, SecondCentre: TPlacedObject;
  Point: TIntersectPoint;
  Crossings: TEdgeCrossingArray;
  Pick: integer;
begin
  if not PlacedPair(Element, 'firstArc', 'secondArc', First, Second) or not PlacedCentre(Element, First, FirstCentre) or not
    PlacedCentre(Element, Second, SecondCentre) then
    Exit;
  Point := FPattern.AddIntersectPoint(PointName(Element), First.Key, Second.Key, False, False, 1);
  if Assigned(Point) and KnownNow(Point, Format(rsSeamlySeveralCrossings, [Point.Name])) then
  begin
    Crossings := CrossEdges(TEdgeObject(FPattern.FindNode(First.Key)), False, TEdgeObject(FPattern.FindNode(Second.Key)), False);
    Pick := SidePick(Crossings, PositionOf(FirstCentre.Key), PositionOf(SecondCentre.Key), AttributeOf(Element, 'crossPoint') <> SECOND_CHOICE);
    if (Pick <> 1) and FPattern.Delete(Point) then
      Point := FPattern.AddIntersectPoint(PointName(Element), First.Key, Second.Key, False, False, Pick);
  end;
  Finish(Element, Point);
end;

procedure TSeamlyPatternReader.ReadCurvesCrossing(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  Point: TIntersectPoint;
  Crossings: TEdgeCrossingArray;
  Pick: integer;
begin
  if not PlacedPair(Element, 'curve1', 'curve2', First, Second) then
    Exit;
  Point := FPattern.AddIntersectPoint(PointName(Element), First.Key, Second.Key, False, False, 1);
  if Assigned(Point) and KnownNow(Point, Format(rsSeamlySeveralCrossings, [Point.Name])) then
  begin
    Crossings := CrossEdges(TEdgeObject(FPattern.FindNode(First.Key)), False, TEdgeObject(FPattern.FindNode(Second.Key)), False);
    Pick := HeightPick(Crossings, AttributeOf(Element, 'vCrossPoint') = SECOND_CHOICE, AttributeOf(Element, 'hCrossPoint') = SECOND_CHOICE);
    if (Pick <> 1) and FPattern.Delete(Point) then
      Point := FPattern.AddIntersectPoint(PointName(Element), First.Key, Second.Key, False, False, Pick);
  end;
  Finish(Element, Point);
end;

// An angle's formula turned by so many degrees
function TurnedBy(const AngleText: string; Degrees: double): string;
var
  Angle: double;
begin
  if TextToFiniteFloat(AngleText, Angle) then
    Result := AngleNumber(NormalizeAngle(Angle + Degrees))
  else
    Result := InBrackets(AngleText) + ' + ' + AngleNumber(Degrees);
end;

// Whether an angle is fixed and a whole number of quarter turns, which Quarter then is
function IsQuarter(const AngleText: string; out Quarter: string): boolean;
var
  Angle: double;
begin
  Quarter := '';
  Result := TextToFiniteFloat(AngleText, Angle) and (Abs(Angle) <= MaxInt) and (Abs(Angle - Round(Angle / QUARTER_TURN) * QUARTER_TURN) < SAME_ANGLE);
  if Result then
    Quarter := AngleNumber(NormalizeAngle(Round(Angle / QUARTER_TURN) * QUARTER_TURN));
end;

// An arc of an ellipse is a curve path through points on it. A point is given by
// its turn: that of the point on a circle which, stretched, is the ellipse. The
// curve there runs the way of the point a quarter turn on, seen from the centre.
// Their angles are directions from the centre, before the whole is rotated.
procedure TSeamlyPatternReader.ReadEllipse(Element: TDOMElement);
var
  Centre, Item: TPlacedObject;
  RadiusTexts, AngleTexts, Turns: array[0..1] of string;
  AxisNames: array[0..1] of string;
  RotationText, SweepText, HandleText, Turn, Forward, Name: string;
  InQuarters, Closed: boolean;
  Points: TTextMap;
  Keys, Angles, Lengths: TStringArray;
  First, Last: double;
  Parts, Index: integer;

// The point at a turn round the ellipse; '' when it cannot be made
  function PointAtTurn(const ATurn: string): string;
  var
    Point: TPointObject;
  begin
    if Points.TryGetValue(ATurn, Result) then
      Exit;
    Result := '';
    Point := FPattern.AddFreePoint(HelperName, Format('%s.x + (%s.x - %0:s.x) * cos(%3:s) + (%2:s.x - %0:s.x) * sin(%3:s)',
      [Centre.Name, AxisNames[0], AxisNames[1], ATurn]), Format('%s.y + (%s.y - %0:s.y) * cos(%3:s) + (%2:s.y - %0:s.y) * sin(%3:s)',
      [Centre.Name, AxisNames[0], AxisNames[1], ATurn]));
    if not Assigned(Point) then
      Exit;
    Result := Point.Key;
    Points.Add(ATurn, Result);
  end;

  // The turn of the point in a direction from the centre, as a formula; '' when
  // it cannot be made. Only on the axes are the two the same.
  function TurnOf(const AngleText: string): string;
  var
    Helper: TPointObject;
  begin
    if IsQuarter(AngleText, Result) then
      Exit;
    Helper := FPattern.AddOffsetPoint(HelperName, Centre.Key, omPolar, HELPER_LENGTH,
      Format('%s + atan((%s - %s) * sin(%0:s) * cos(%0:s) / (%2:s * cos(%0:s) ^ 2 + %1:s * sin(%0:s) ^ 2))',
      [InBrackets(AngleText), Item.Radii[0], Item.Radii[1]]));
    if Assigned(Helper) then
      Result := Format('direction(%s, %s)', [Centre.Name, Helper.Name]);
  end;

  // The axes, the turns of the two ends and the nodes. False when one cannot be made.
  function MakePoints: boolean;
  var
    Axis: TPointObject;
    Place: integer;
    Unused: string;
  begin
    Result := False;
    for Place := 0 to 1 do
    begin
      Axis := FPattern.AddOffsetPoint(HelperName, Centre.Key, omPolar, RadiusTexts[Place], TurnedBy(RotationText, Place * QUARTER_TURN));
      if not Assigned(Axis) then
        Exit;
      AxisNames[Place] := Axis.Name;
      Item.Radii[Place] := Format('distance(%s, %s)', [Centre.Name, Axis.Name]);
      Points.Add(AngleNumber(Place * QUARTER_TURN), Axis.Key);
    end;
    for Place := 0 to 1 do
    begin
      Turns[Place] := TurnOf(AngleTexts[Place]);
      if Turns[Place] = '' then
        Exit;
    end;
    InQuarters := IsQuarter(Turns[0], Unused) and IsQuarter(Turns[1], Unused);
    Parts := ELLIPSE_PARTS;
    HandleText := QUARTER_SHARE;
    SweepText := IntToStr(FULL_TURN);
    if InQuarters and not Closed and TextToFiniteFloat(Turns[0], First) and TextToFiniteFloat(Turns[1], Last) then
      Parts := Round(NormalizeAngle(Last - First) / QUARTER_TURN)
    else if not Closed then
    begin
      SweepText := Format('mod(%s - %s, 360)', [Turns[1], Turns[0]]);
      HandleText := Format('4 / 3 * tan(%s / %d)', [SweepText, 4 * ELLIPSE_PARTS]);
    end;
    SetLength(Keys, Parts + 1);
    SetLength(Angles, Parts + 1);
    SetLength(Lengths, Parts + 1);
    for Place := 0 to Parts do
    begin
      if InQuarters then
        Turn := TurnedBy(Turns[0], Place * QUARTER_TURN)
      else if (Place = 0) or (Closed and (Place = Parts)) then
        Turn := Turns[0]
      else
        Turn := Format('%s + %s * %d / %d', [Turns[0], SweepText, Place, Parts]);
      Keys[Place] := PointAtTurn(Turn);
      Forward := PointAtTurn(TurnedBy(Turn, QUARTER_TURN));
      if (Keys[Place] = '') or (Forward = '') then
        Exit;
      Forward := FPattern.FindNode(Forward).DisplayName;
      Angles[Place] := Format('direction(%s, %s)', [Centre.Name, Forward]);
      Lengths[Place] := Format('distance(%s, %s) * %s', [Centre.Name, Forward, HandleText]);
    end;
    Result := True;
  end;

begin
  RotationText := '0';
  if not Placed(Element, 'center', Centre) then
    Exit;
  for Index := 0 to 1 do
    if not Translated(Element, 'radius' + IntToStr(Index + 1), '', '', RadiusTexts[Index]) or not
      Translated(Element, 'angle' + IntToStr(Index + 1), '', '', AngleTexts[Index]) then
      Exit;
  if (AttributeOf(Element, 'rotationAngle') <> '') and not Translated(Element, 'rotationAngle', '', '', RotationText) then
    Exit;
  Item := CurveBetween(ELLIPSE_PREFIX, Centre, Centre);
  Item.Handles[0] := AngleTexts[0];
  Item.Handles[1] := AngleTexts[1];
  Closed := SameDirection(AngleTexts[0], AngleTexts[1]);
  Name := CurveName(ELLIPSE_PREFIX, Centre.Name + '_' + AttributeOf(Element, 'id'));
  Keys := nil;
  Angles := nil;
  Lengths := nil;
  Points := TTextMap.Create;
  try
    if not MakePoints then
    begin
      LeaveOutObject(Element, FPattern.LastError);
      Exit;
    end;
  finally
    FreeAndNil(Points);
  end;
  FinishCurve(Element, FPattern.AddCurvePath(Keys, Angles, Lengths, Lengths, erConstruction, Name), Item);
  if (Item.Key <> '') and not IsQuarter(AngleTexts[0], Turn) then
    Report(FNotes, FMoreNotes, Format(rsSeamlyEllipseStart, [Name, ShortenedText(AngleTexts[0], SHORT_TEXT_MAX_LENGTH)]));
end;

procedure TSeamlyPatternReader.ReadPoint(Element: TDOMElement);
var
  Kind: string;
begin
  Kind := AttributeOf(Element, 'type');
  // It has the names of two points
  if Kind = TRUE_DARTS then
  begin
    ReadTrueDarts(Element);
    Exit;
  end;
  if not FNames.ContainsKey(Element) then
  begin
    LeaveOutObject(Element, rsSeamlyNoName);
    Exit;
  end;
  case Kind of
    // One file has it with a space
    'single', 'sing le': ReadSingle(Element);
    'endLine': ReadEndLine(Element);
    'alongLine': ReadAlongLine(Element);
    'normal': ReadNormal(Element);
    'bisector': ReadBisector(Element);
    'pointOfIntersection', 'intersectXY': ReadCorner(Element);
    'lineIntersect': ReadLineCrossing(Element);
    'lineIntersectAxis': ReadFoot(Element, True);
    'height': ReadFoot(Element, False);
    'pointOfContact': ReadContact(Element);
    'shoulder': ReadShoulder(Element);
    'pointOfIntersectionCircles': ReadCircles(Element);
    'cutSpline', 'cutSplinePath', 'cutArc': ReadCut(Element);
    'curveIntersectAxis': ReadCurveCrossing(Element);
    'triangle': ReadTriangle(Element);
    'pointFromCircleAndTangent': ReadCircleTangent(Element);
    'pointFromArcAndTangent': ReadArcTangent(Element);
    'pointOfIntersectionArcs': ReadArcCrossing(Element);
    'pointOfIntersectionCurves': ReadCurvesCrossing(Element);
    else
      LeaveOutObject(Element, Format(rsSeamlyNoTool, [ShortenedText(Kind, NAME_MAX_LENGTH)]));
  end;
end;

procedure TSeamlyPatternReader.ReadObject(Element: TDOMElement);
var
  Kind: string;
begin
  if IsElement(Element, ['point']) then
    ReadPoint(Element)
  else if IsElement(Element, ['line']) then
    ReadLine(Element)
  else
  begin
    Kind := AttributeOf(Element, 'type');
    // Two tools of different elements are both called simple
    case string(UTF8Encode(Element.NodeName)) + ' ' + Kind of
      'spline simple', 'spline simpleInteractive': ReadCurve(Element);
      'spline cubicBezier': ReadCurveByPoints(Element);
      'spline path', 'spline pathInteractive': ReadCurvePath(Element);
      'spline cubicBezierPath': ReadCurvePathByPoints(Element);
      'arc simple': ReadArc(Element, False);
      'arc arcWithLength': ReadArc(Element, True);
      'elArc simple': ReadEllipse(Element);
      'operation rotation', 'operation moving', 'operation flippingByLine', 'operation flippingByAxis': ReadOperation(Element);
      else
        if Kind = '' then
          Kind := string(UTF8Encode(Element.NodeName));
        LeaveOutObject(Element, Format(rsSeamlyNoTool, [ShortenedText(Kind, NAME_MAX_LENGTH)]));
    end;
  end;
end;

procedure TSeamlyPatternReader.ReadBlock(Calculation: TDOMNode);
var
  Item: TDOMNode;
begin
  Item := Calculation.FirstChild;
  while Assigned(Item) do
  begin
    if FPattern.ObjectCount > OBJECTS_MAX_ITEMS - TOOL_MAX_OBJECTS then
    begin
      Report(FLeftOut, FMoreLeftOut, rsSeamlyPatternFull);
      Exit;
    end;
    if Item is TDOMElement then
      ReadObject(TDOMElement(Item));
    Item := Item.NextSibling;
  end;
end;

// Where the circle does not reach past the line's second point, Seamly2D puts
// a shoulder point on that point. Ours is where the circle crosses.
procedure TSeamlyPatternReader.CheckShoulders;
var
  Shoulder: TShoulder;
  Point, First, Second: TPointObject;
begin
  for Shoulder in FShoulders do
  begin
    Point := TPointObject(FPattern.FindNode(Shoulder.Key));
    First := TPointObject(FPattern.FindNode(Shoulder.FirstKey));
    Second := TPointObject(FPattern.FindNode(Shoulder.SecondKey));
    if (Point.State = esValid) and (Dot(Point.Position - Second.Position, Second.Position - First.Position) < 0) then
      Report(FNotes, FMoreNotes, Format(rsSeamlyShoulder, [Point.Name, Second.Name]));
  end;
end;

// Whether an attribute is on, as their older and newer versions write it
function IsOn(Element: TDOMElement; const Attribute: string): boolean;
begin
  Result := (AttributeOf(Element, Attribute) = '1') or (AttributeOf(Element, Attribute) = 'true');
end;

// A node's own width as their formula, or '' when it is the piece's
function OwnWidth(Node: TDOMElement; const Attribute: string): string;
begin
  Result := Trim(AttributeOf(Node, Attribute));
  if (Result = PIECE_ALLOWANCE_NAME) or (NumberOf(Node, Attribute, 0) < 0) then
    Result := '';
end;

procedure AddToRun(var Run: TNodeRun; const Key: string; Reversed: boolean; const StartWidth, EndWidth: string);
var
  Index: integer;
begin
  Index := Length(Run.Path);
  SetLength(Run.Path, Index + 1);
  Run.Path[Index] := Default(TPieceEdge);
  Run.Path[Index].EdgeKey := Key;
  Run.Path[Index].Reversed := Reversed;
  Insert(StartWidth, Run.Starts, Index);
  Insert(EndWidth, Run.Ends, Index);
end;

procedure TSeamlyPatternReader.ReadModeling(Group: TDOMNode);
var
  Item: TDOMNode;
begin
  Item := NextElement(Group.FirstChild);
  while Assigned(Item) do
  begin
    FModeling.AddOrSetValue(AttributeOf(TDOMElement(Item), 'id'), TDOMElement(Item));
    Item := NextElement(Item.NextSibling);
  end;
end;

// The drawn object that one in the modeling group is a copy of
function TSeamlyPatternReader.ModelObject(const ModelId: string; out Item: TPlacedObject; out Reason: string): boolean;
var
  Model: TDOMElement;
  Id: string;
begin
  Item := Default(TPlacedObject);
  Id := ModelId;
  Reason := '';
  if FModeling.TryGetValue(ModelId, Model) then
  begin
    Id := AttributeOf(Model, 'idObject');
    if not FObjects.TryGetValue(Id, Item) and (NumberOf(Model, 'idTool', 0) > 0) then
      Reason := rsSeamlyUnited;
  end;
  if (Reason = '') and not FObjects.ContainsKey(Id) then
    Reason := Format(rsSeamlyNoObject, [ShortenedText(Id, NAME_MAX_LENGTH)]);
  if (Reason = '') and not Made(Item) then
    Reason := Format(rsSeamlyBuiltOn, [Item.SeamlyName]);
  Result := Reason = '';
end;

// The nodes of a piece or a path, without those it skips. False when one is
// not in the pattern, with What left out.
function TSeamlyPatternReader.PieceNodes(Parent: TDOMElement; const What: string; out Nodes: TPieceNodeArray): boolean;
var
  Child: TDOMNode;
  Element: TDOMElement;
  Node: TPieceNode;
  Reason: string;
begin
  Nodes := nil;
  Result := False;
  // Before version 0.4.0 a piece has its nodes as its own children
  Child := Parent.FindNode('nodes');
  if not Assigned(Child) then
    Child := Parent;
  Child := NextElement(Child.FirstChild);
  while Assigned(Child) do
  begin
    Element := TDOMElement(Child);
    Child := NextElement(Child.NextSibling);
    if not IsElement(Element, ['node']) or IsOn(Element, 'excluded') then
      Continue;
    Inc(FNodeCount);
    if (Length(Nodes) = PATH_MAX_ITEMS) or (FNodeCount > OBJECTS_MAX_ITEMS) then
    begin
      LeaveOut(What, Format(rsSeamlyPieceTooLong, [PATH_MAX_ITEMS]));
      Exit;
    end;
    Node := Default(TPieceNode);
    if not ModelObject(AttributeOf(Element, 'idObject'), Node.Item, Reason) then
    begin
      LeaveOut(What, Reason);
      Exit;
    end;
    Node.IsEdge := FPattern.FindNode(Node.Item.Key) is TEdgeObject;
    if Node.IsEdge then
      Node.Reversed := IsOn(Element, 'reverse')
    else
    begin
      Node.Before := OwnWidth(Element, 'before');
      Node.After := OwnWidth(Element, 'after');
      // A passmark before version 0.6.1. Theirs can be there and not shown.
      Node.Notch := (IsOn(Element, 'notch') or IsOn(Element, 'passmark')) and
        ((AttributeOf(Element, 'showNotch') = '') or IsOn(Element, 'showNotch'));
    end;
    Insert(Node, Nodes, Length(Nodes));
  end;
  Result := True;
end;

// The point a node starts or ends at, the way the piece runs; '' for an arc,
// which has none
function TSeamlyPatternReader.NodeKey(const Node: TPieceNode; AtEnd: boolean): string;
var
  Edge: TEdgeObject;
begin
  if not Node.IsEdge then
    Exit(Node.Item.Key);
  Edge := TEdgeObject(FPattern.FindNode(Node.Item.Key));
  if AtEnd <> Node.Reversed then
    Result := Edge.EndKey
  else
    Result := Edge.StartKey;
  // A part of an arc ends at its cut, or has the arc's centre there
  if (Node.Item.Prefix = ARC_PREFIX) and not ((Edge is TSplitPart) and (Result = TSplitPart(Edge).Point)) then
    Result := '';
end;

// Where that is at the values now; False when it cannot be worked out
function TSeamlyPatternReader.NodePosition(const Node: TPieceNode; AtEnd: boolean; out Position: TVec2): boolean;
var
  Found: TEvalNode;
begin
  Position := Vec2(0, 0);
  Found := FPattern.FindNode(Node.Item.Key);
  // A part of a curve made since the pattern was last worked out
  if (Found.State = esDirty) and (FPartCount < MAX_CHOSEN_CROSSINGS) then
  begin
    Inc(FPartCount);
    FPattern.Evaluate;
  end;
  Result := Found.State = esValid;
  if not Result then
    Exit;
  if Found is TPointObject then
    Position := TPointObject(Found).Position
  else if AtEnd <> Node.Reversed then
    Position := TEdgeObject(Found).PointAtLength(TEdgeObject(Found).Length)
  else
    Position := TEdgeObject(Found).PointAtLength(0);
end;

// NodeKey, with a point made at the end of an arc. '' when it cannot be.
function TSeamlyPatternReader.PointAt(const Node: TPieceNode; AtEnd: boolean): string;
var
  Share: string;
  Point: TAlongEdgePoint;
begin
  Result := NodeKey(Node, AtEnd);
  Share := IntToStr(Ord(AtEnd <> Node.Reversed));
  if (Result <> '') or FParts.TryGetValue(Node.Item.Key + ' ' + Share, Result) then
    Exit;
  Point := FPattern.AddAlongEdgePoint('', Node.Item.Key, False, amRatio, Share);
  if not Assigned(Point) then
    Exit;
  Result := Point.Key;
  FParts.Add(Node.Item.Key + ' ' + Share, Result);
end;

// Whether the piece goes from First to Second without a line between them
function TSeamlyPatternReader.Joined(const First, Second: TPieceNode): boolean;
var
  FirstKey, SecondKey: string;
  FirstPosition, SecondPosition: TVec2;

// Whether one is an arc and the other its centre
  function AtCentre(const Arc, Other: TPieceNode): boolean;
  begin
    Result := Arc.IsEdge and not Other.IsEdge and (TEdgeObject(FPattern.FindNode(Arc.Item.Key)).StartKey = Other.Item.Key);
  end;

begin
  FirstKey := NodeKey(First, True);
  SecondKey := NodeKey(Second, False);
  if (FirstKey <> '') and (FirstKey = SecondKey) then
    Exit(True);
  if NodePosition(First, True, FirstPosition) and NodePosition(Second, False, SecondPosition) then
    Exit(PointsNear(FirstPosition, SecondPosition, PIECE_JOIN_TOLERANCE));
  // With nothing to measure, two points have a line between them, and an arc
  // most likely starts and ends at its neighbours
  FUnsure := FUnsure or First.IsEdge or Second.IsEdge;
  Result := ((FirstKey = '') or (SecondKey = '')) and not AtCentre(First, Second) and not AtCentre(Second, First);
end;

// Seamly2D uses a curve only from or to where the node next to it lies on it.
// Cuts Edge there, at its end or its start, and keeps the part.
function TSeamlyPatternReader.Trimmed(var Edge: TPieceNode; const Other: TPieceNode; AtEnd: boolean): boolean;
var
  Whole: TEdgeObject;
  Place: TVec2;
  Position, Offset: double;
  Part: TPlacedObject;
begin
  Result := False;
  if not Edge.IsEdge or not NodePosition(Other, not AtEnd, Place) then
    Exit;
  Whole := TEdgeObject(FPattern.FindNode(Edge.Item.Key));
  if Whole.State <> esValid then
    Exit;
  Whole.Locate(Place, Position, Offset);
  if (Offset > DEFAULT_TOLERANCE) or (Position <= PIECE_JOIN_TOLERANCE) or (Position >= Whole.Length - PIECE_JOIN_TOLERANCE) then
    Exit;
  Part := Edge.Item;
  Part.Key := '';
  Part.CutEdge := Edge.Item.Key;
  Part.CutPoint := PointAt(Other, not AtEnd);
  Part.Part := 2 - Ord(AtEnd <> Edge.Reversed);
  if (Part.CutPoint = '') or not Made(Part) then
    Exit;
  Edge.Item := Part;
  Result := True;
end;

// The edges along the nodes, with lines where two do not meet; closed, back to
// the first. False when a line cannot be added.
function TSeamlyPatternReader.RunOf(var Nodes: TPieceNodeArray; Closed: boolean; out Run: TNodeRun): boolean;
var
  // Whether each node joins the one after it
  Joins: array of boolean;
  Index, Next, Previous, Last: integer;
  From, Till: TPlacedObject;
  Line, StartWidth, EndWidth: string;
begin
  Run := Default(TNodeRun);
  Joins := nil;
  SetLength(Joins, Length(Nodes));
  // An open run has nothing after its last node
  Last := High(Nodes) - Ord(not Closed);
  for Index := 0 to Last do
  begin
    Next := (Index + 1) mod Length(Nodes);
    Joins[Index] := Joined(Nodes[Index], Nodes[Next]);
    if not Joins[Index] and (Trimmed(Nodes[Next], Nodes[Index], False) or Trimmed(Nodes[Index], Nodes[Next], True)) then
      Joins[Index] := Joined(Nodes[Index], Nodes[Next]);
  end;
  for Index := 0 to High(Nodes) do
  begin
    Next := (Index + 1) mod Length(Nodes);
    Previous := (Index + High(Nodes)) mod Length(Nodes);
    if Nodes[Index].IsEdge then
    begin
      StartWidth := '';
      EndWidth := '';
      if Joins[Previous] then
        StartWidth := Nodes[Previous].After;
      if Joins[Index] then
        EndWidth := Nodes[Next].Before;
      AddToRun(Run, Nodes[Index].Item.Key, Nodes[Index].Reversed, StartWidth, EndWidth);
    end;
    if Joins[Index] or (Index > Last) then
      Continue;
    From := Default(TPlacedObject);
    Till := Default(TPlacedObject);
    From.Key := PointAt(Nodes[Index], True);
    Till.Key := PointAt(Nodes[Next], False);
    if (From.Key = '') or (Till.Key = '') then
      Exit(False);
    Line := AddDrawnLine(From, Till);
    if Line = '' then
      Exit(False);
    AddToRun(Run, Line, TEdgeObject(FPattern.FindNode(Line)).StartKey <> From.Key, Nodes[Index].After, Nodes[Next].Before);
  end;
  Result := True;
end;

// Reads the nodes of a block's pieces, which makes every part of a cut curve
// they use
procedure TSeamlyPatternReader.PlanPieces(Group: TDOMNode);
var
  Child: TDOMNode;
  Plan: TPiecePlan;
begin
  Child := NextElement(Group.FirstChild);
  while Assigned(Child) do
  begin
    if IsElement(Child, ['detail', 'piece']) then
    begin
      Plan := Default(TPiecePlan);
      Plan.Element := TDOMElement(Child);
      if (FPattern.ObjectCount > OBJECTS_MAX_ITEMS - TOOL_MAX_OBJECTS) or (Length(FPlans) = MAX_PIECES) then
      begin
        LeaveOut(LabelOf(Plan.Element), rsSeamlyPatternFull);
        Exit;
      end;
      if PieceNodes(Plan.Element, LabelOf(Plan.Element), Plan.Nodes) then
        Insert(Plan, FPlans, Length(FPlans));
    end;
    Child := NextElement(Child.NextSibling);
  end;
end;

procedure TSeamlyPatternReader.PlanInnerPaths(var Plan: TPiecePlan);
var
  Child: TDOMNode;
  Element: TDOMElement;
  Nodes: TPieceNodeArray;
  Inner: TInnerPath;
  Run: TNodeRun;
begin
  Child := Plan.Element.FindNode('iPaths');
  if Assigned(Child) then
    Child := NextElement(Child.FirstChild);
  while Assigned(Child) do
  begin
    Inner := Default(TInnerPath);
    if FModeling.TryGetValue(AttributeOf(TDOMElement(Child), 'path'), Element) and IsElement(Element, ['path']) then
    begin
      Inner.Name := LabelOf(Element);
      Inner.Role := erPlacement;
      if IsOn(Element, 'cut') then
        Inner.Role := erCut;
      if PieceNodes(Element, Inner.Name, Nodes) then
      begin
        if RunOf(Nodes, False, Run) then
        begin
          Inner.Path := Run.Path;
          Insert(Inner, Plan.Inner, Length(Plan.Inner));
        end
        else
          LeaveOut(Inner.Name, FPattern.LastError);
      end;
    end;
    Child := NextElement(Child.NextSibling);
  end;
end;

// Makes the pieces. Every edge they need comes first, as cutting one that a
// piece already has would change that piece.
procedure TSeamlyPatternReader.ReadPieces;
var
  Theirs, Ours: TStringArray;
  Index: integer;
  Entry: TPieceEdge;
begin
  if Length(FPlans) = 0 then
    Exit;
  FPattern.Evaluate;
  Theirs := nil;
  SetLength(Theirs, Length(FPlans));
  for Index := 0 to High(FPlans) do
  begin
    Theirs[Index] := AttributeOf(FPlans[Index].Element, 'name');
    FUnsure := False;
    if FPattern.ObjectCount > OBJECTS_MAX_ITEMS - NODE_MAX_OBJECTS * Length(FPlans[Index].Nodes) - Length(FPlans) then
    begin
      LeaveOut(LabelOf(FPlans[Index].Element), rsSeamlyPatternFull);
      Continue;
    end;
    FPlans[Index].Ready := RunOf(FPlans[Index].Nodes, True, FPlans[Index].Run);
    if not FPlans[Index].Ready then
      LeaveOut(LabelOf(FPlans[Index].Element), FPattern.LastError)
    else
    begin
      if FUnsure then
        Report(FNotes, FMoreNotes, Format(rsSeamlyUnsureOutline, [LabelOf(FPlans[Index].Element)]));
      PlanInnerPaths(FPlans[Index]);
    end;
  end;
  Ours := ImportedNames(Theirs, FALLBACK_PIECE);
  for Index := 0 to High(FPlans) do
    if FPlans[Index].Ready then
    begin
      FPlans[Index].Name := FPattern.FreeObjectName(Ours[Index]);
      MakePiece(FPlans[Index]);
    end;
  for Index := 0 to High(FPlans) do
    if Assigned(FPlans[Index].Piece) then
      for Entry in FPlans[Index].Piece.Path do
        TEdgeObject(FPattern.FindNode(Entry.EdgeKey)).Role := erOutline;
  for Index := 0 to High(FPlans) do
    if Assigned(FPlans[Index].Piece) then
      AddInnerPaths(FPlans[Index]);
end;

procedure TSeamlyPatternReader.MakePiece(var Plan: TPiecePlan);
var
  Node: TPieceNode;
  What, WholeWidth, Allowance: string;
  HasAllowance: boolean;
begin
  What := LabelOf(Plan.Element);
  // Named so before version 0.4.0, and since
  HasAllowance := IsOn(Plan.Element, 'supplement') or IsOn(Plan.Element, 'seamAllowance');
  if HasAllowance and IsOn(Plan.Element, 'seamAllowanceBuiltIn') then
  begin
    HasAllowance := False;
    Report(FNotes, FMoreNotes, Format(rsSeamlyBuiltInAllowance, [What]));
  end;
  Allowance := '0';
  WholeWidth := AttributeOf(Plan.Element, 'width');
  if HasAllowance and not Translated(Plan.Element, 'width', '', Format(rsSeamlyAllowanceOf, [What]), Allowance) then
  begin
    HasAllowance := False;
    Allowance := '0';
  end;
  Plan.Piece := FPattern.AddPiece(Plan.Name, Plan.Run.Path, Allowance);
  if not Assigned(Plan.Piece) then
  begin
    LeaveOut(What, FPattern.LastError);
    Exit;
  end;
  if Plan.Name <> AttributeOf(Plan.Element, 'name') then
    Report(FRenamed, FMoreRenamed, What + ' -> ' + Plan.Name);
  if HasAllowance then
    SetWidths(Plan, WholeWidth);
  for Node in Plan.Nodes do
    if Node.Notch and (Length(Plan.Piece.Notches) < MARKS_MAX_ITEMS) then
      // The point is before the piece already, so nothing has to be put in order
      Plan.Piece.AddNotch(Node.Item.Key, '');
  SetGrain(Plan);
  SetCutting(Plan);
  if Assigned(Plan.Element.FindNode('csa')) and Assigned(NextElement(Plan.Element.FindNode('csa').FirstChild)) then
    LeaveOut(What, rsSeamlyCustomAllowance);
end;

// Edges with a width of their own. Theirs can change along an edge, and ours cannot.
procedure TSeamlyPatternReader.SetWidths(const Plan: TPiecePlan; const WholeWidth: string);
var
  Index: integer;
  What, Width, Formula: string;

  function Shown(const Text: string): string;
  begin
    Result := ShortenedText(Text, SHORT_TEXT_MAX_LENGTH);
    if Text = '' then
      Result := ShortenedText(WholeWidth, SHORT_TEXT_MAX_LENGTH);
  end;

begin
  What := LabelOf(Plan.Element);
  for Index := 0 to High(Plan.Run.Path) do
  begin
    Width := Plan.Run.Starts[Index];
    if Shown(Width) <> Shown(Plan.Run.Ends[Index]) then
      Report(FNotes, FMoreNotes, Format(rsSeamlyTwoWidths, [What, FPattern.FindNode(Plan.Run.Path[Index].EdgeKey).DisplayName,
        Shown(Width), Shown(Plan.Run.Ends[Index])]));
    if Width = '' then
      Continue;
    // One too long is refused as it is, as each replacement could be as long as the other
    if Length(Width) <= SEAMLY_FORMULA_MAX_LENGTH then
      Width := StringReplace(Width, PIECE_ALLOWANCE_NAME, '(' + WholeWidth + ')', [rfReplaceAll]);
    if TranslatedText(Plan.Element, Width, '', Format(rsSeamlyAllowanceOf, [What]), Formula) and not
      FPattern.SetEdgeAllowance(Plan.Piece, Index, Formula) then
      LeaveOut(Format(rsSeamlyAllowanceOf, [What]), FPattern.LastError);
  end;
end;

// Most of theirs have none shown, and keep the upright one a new piece has
procedure TSeamlyPatternReader.SetGrain(const Plan: TPiecePlan);
var
  Grain: TDOMElement;
  Top, Bottom: TPlacedObject;
  AngleText, Reason: string;
begin
  if not (Plan.Element.FindNode('grainline') is TDOMElement) then
    Exit;
  Grain := TDOMElement(Plan.Element.FindNode('grainline'));
  if not IsOn(Grain, 'visible') then
    Exit;
  if ModelObject(AttributeOf(Grain, 'topAnchor'), Top, Reason) and ModelObject(AttributeOf(Grain, 'bottomAnchor'), Bottom, Reason) and
    FPattern.SetGrainPoints(Plan.Piece, Bottom.Key, Top.Key) then
    Exit;
  if Translated(Grain, 'rotation', '', LabelOf(Plan.Element), AngleText) and not FPattern.SetGrainAngle(Plan.Piece, AngleText) then
    LeaveOut(LabelOf(Plan.Element), FPattern.LastError);
end;

// The pattern's material of this name. The one it starts with becomes their
// fabric, as it is what pieces are cut from when nothing says.
function TSeamlyPatternReader.MaterialNamed(const Name: string): TPatternMaterial;
begin
  Result := FPattern.FindMaterialNamed(Name);
  if Assigned(Result) then
    Exit;
  if (Name = MATERIAL_NAMES[0]) and (FPattern.Materials[0].Name = DEFAULT_MATERIAL_NAME) and
    FPattern.RenameMaterial(FPattern.Materials[0], Name) then
    Exit(FPattern.Materials[0]);
  if FPattern.MaterialCount < MATERIALS_MAX_ITEMS then
    Result := FPattern.AddMaterial(Name);
end;

// How many, from what, and whether on a fold
procedure TSeamlyPatternReader.SetCutting(const Plan: TPiecePlan);
var
  Data: TDOMElement;
  Cut, Child: TDOMNode;
  Material: TPatternMaterial;
  Number: integer;
  Count: double;
  OnFold: boolean;
  Name: string;
begin
  Cut := nil;
  OnFold := False;
  Count := 1;
  if Plan.Element.FindNode('data') is TDOMElement then
  begin
    Data := TDOMElement(Plan.Element.FindNode('data'));
    OnFold := IsOn(Data, 'onFold');
    Count := NumberOf(Data, 'quantity', 1);
    Cut := Data.FindNode('mcp');
  end;
  if Cut is TDOMElement then
  begin
    Count := NumberOf(TDOMElement(Cut), 'cutNumber', 1);
    OnFold := OnFold or (AttributeOf(TDOMElement(Cut), 'placement') = ON_FOLD);
    Number := StrToIntDef(AttributeOf(TDOMElement(Cut), 'material'), 0);
    if (Number >= 0) and (Number <= High(MATERIAL_NAMES)) then
      Name := MATERIAL_NAMES[Number]
    else
      Name := ImportedNames(TStringArray.Create(AttributeOf(TDOMElement(Cut), 'userDef')), FALLBACK_MATERIAL)[0];
    Material := MaterialNamed(Name);
    if Assigned(Material) then
      FPattern.SetPieceMaterial(Plan.Piece, Material);
    if IsElement(NextElement(Cut.NextSibling), ['mcp']) then
      Report(FNotes, FMoreNotes, Format(rsSeamlyMoreMaterials, [LabelOf(Plan.Element), FPattern.MaterialOf(Plan.Piece).Name]));
  end;
  FPattern.SetCut(Plan.Piece, Round(EnsureRange(Count, 1, PLACEMENTS_MAX_ITEMS)), False);
  // Since version 0.7.7 two nodes mark the fold's ends
  Child := Plan.Element.FindNode('nodes');
  if Assigned(Child) then
    Child := NextElement(Child.FirstChild);
  while Assigned(Child) and not OnFold do
  begin
    OnFold := AttributeOf(TDOMElement(Child), 'foldLine') <> '';
    Child := NextElement(Child.NextSibling);
  end;
  if OnFold then
    Report(FNotes, FMoreNotes, Format(rsSeamlyOnFold, [LabelOf(Plan.Element)]));
end;

// Once every outline is known, as a line on one cannot be a marking line. An
// edge in two paths keeps the role it had first.
procedure TSeamlyPatternReader.AddInnerPaths(const Plan: TPiecePlan);
var
  Inner: TInnerPath;
  Entry: TPieceEdge;
  Edge: TEdgeObject;
begin
  for Inner in Plan.Inner do
    for Entry in Inner.Path do
    begin
      Edge := TEdgeObject(FPattern.FindNode(Entry.EdgeKey));
      if Edge.Role = erOutline then
      begin
        LeaveOut(Inner.Name, Format(rsSeamlyPathOnOutline, [Edge.DisplayName]));
        Continue;
      end;
      // Set as it is, since SetEdgeRole would mark it on every piece it lies in
      if not (Edge.Role in MARKING_ROLES) then
        Edge.Role := Inner.Role;
      if (Plan.Piece.LineMarkingOf(Edge.Key) < 0) and (Length(Plan.Piece.Markings) < MARKS_MAX_ITEMS) then
        Plan.Piece.AddMarking(mkLine, '', Edge.Key);
    end;
end;

function TSeamlyPatternReader.Read(Document: TXMLDocument; out AReport: TSeamlyPatternReport; out ErrorMessage: string): boolean;
var
  Root, Node: TDOMNode;
  Version, AUnit, Notes, Key: string;
  BlockedCount: integer;
  FromValentina, MultiSize: boolean;
  Lacking: TMissingMeasurement;
begin
  AReport := Default(TSeamlyPatternReport);
  ErrorMessage := '';
  Result := False;
  Root := Document.DocumentElement;
  if not IsElement(Root, ['pattern']) or not Assigned(Root.FindNode('version')) then
  begin
    ErrorMessage := rsSeamlyNotPattern;
    Exit;
  end;
  Version := ShortenedText(ChildText(Root, 'version'), NAME_MAX_LENGTH);
  if CompareVersions(Version, OLDEST_VERSION) < 0 then
  begin
    ErrorMessage := Format(rsSeamlyTooOld, [Version, OLDEST_VERSION]);
    Exit;
  end;
  FromValentina := False;
  Node := Root.FirstChild;
  while Assigned(Node) do
  begin
    // Each program signs its files with a comment
    if (Node is TDOMComment) and string(UTF8Encode(Node.NodeValue)).Contains(VALENTINA_NAME) then
      FromValentina := True;
    Node := Node.NextSibling;
  end;
  if FromValentina and (CompareVersions(Version, NEWEST_VALENTINA) > 0) then
  begin
    ErrorMessage := Format(rsSeamlyValentina, [Version, NEWEST_VALENTINA]);
    Exit;
  end;
  if CompareVersions(Version, NEWEST_VERSION) > 0 then
    Report(FNotes, FMoreNotes, Format(rsSeamlyPatternNewer, [Version]));
  AUnit := ChildText(Root, 'unit');
  case AUnit of
    'mm': FPattern.Units := muMillimetre;
    'cm': FPattern.Units := muCentimetre;
    'inch': FPattern.Units := muInch;
    else
      ErrorMessage := Format(rsSeamlyBadUnit, [ShortenedText(AUnit, NAME_MAX_LENGTH)]);
      Exit;
  end;
  Notes := Trim(Trim(ChildText(Root, 'description')) + LineEnding + LineEnding + Trim(ChildText(Root, 'notes')));
  if CharacterCount(Notes) > NOTES_MAX_LENGTH then
  begin
    Notes := ShortenedText(Notes, NOTES_MAX_LENGTH);
    Report(FNotes, FMoreNotes, Format(rsSeamlyShortened, [rsSeamlyPatternNotes, NOTES_MAX_LENGTH]));
  end;
  FPattern.Notes := Notes;
  AReport.MeasurementFile := ShortenedText(Trim(ChildText(Root, 'measurements')), FILE_PATH_MAX_LENGTH);
  MultiSize := SeamlyFileKind(AReport.MeasurementFile, MultiSize) and MultiSize;

  ReadVariables(Root);
  NamePoints(Root);
  Node := Root.FirstChild;
  while Assigned(Node) do
  begin
    if IsElement(Node, ['draw', 'draftBlock']) then
    begin
      if Assigned(Node.FindNode('calculation')) then
        ReadBlock(Node.FindNode('calculation'));
      if Assigned(Node.FindNode('modeling')) then
        ReadModeling(Node.FindNode('modeling'));
    end;
    Node := Node.NextSibling;
  end;
  // A piece can have objects of every block
  Node := Root.FirstChild;
  while Assigned(Node) do
  begin
    if IsElement(Node, ['draw', 'draftBlock']) then
    begin
      // Named so before version 0.6.0, and since
      if Assigned(Node.FindNode('details')) then
        PlanPieces(Node.FindNode('details'));
      if Assigned(Node.FindNode('pieces')) then
        PlanPieces(Node.FindNode('pieces'));
    end;
    Node := Node.NextSibling;
  end;
  ReadPieces;

  FPattern.Evaluate;
  if Assigned(FPattern.Measurements) then
    for Lacking in MissingMeasurements(PatternMeasurementKeys(FPattern), FPattern.Measurements) do
      Insert(Lacking.Key, AReport.Missing, Length(AReport.Missing))
  else
    AReport.Missing := PatternMeasurementKeys(FPattern);
  if MultiSize then
    for Key in AReport.Missing do
      if (Key = TABLE_VALUES[0]) or (Key = TABLE_VALUES[1]) then
        Report(FNotes, FMoreNotes, Format(rsSeamlyTableValue, [Key, Key]));
  if Length(AReport.Missing) = 0 then
  begin
    CheckShoulders;
    AReport.Problems := PatternProblems(FPattern, BlockedCount);
  end;
  AReport.Renamed := Lines(FRenamed, FMoreRenamed);
  AReport.LeftOut := Lines(FLeftOut, FMoreLeftOut);
  AReport.Notes := Lines(FNotes, FMoreNotes);
  Result := True;
end;

function FileNameIn(const Path: string): string;
begin
  Result := ExtractFileName(SetDirSeparators(StringReplace(Path, '\', '/', [rfReplaceAll])));
end;

function MeasurementsBesidePattern(const PatternFile, MeasurementFile: string): string;
var
  Name: string;
begin
  Name := FileNameIn(MeasurementFile);
  if Name = '' then
    Exit('');
  Result := ConcatPaths([ExtractFileDir(ExpandFileName(PatternFile)), Name]);
  if not FileExists(Result) then
    Result := '';
end;

function ImportSeamlyPattern(const Text: string; Catalogue: TCatalogue; Pattern: TPattern; out Report: TSeamlyPatternReport;
  out ErrorMessage: string): boolean;
var
  Document: TXMLDocument;
  Reader: TSeamlyPatternReader;
begin
  Report := Default(TSeamlyPatternReport);
  Pattern.Clear;
  if not ReadSeamlyXML(Text, Document, ErrorMessage) then
    Exit(False);
  Result := False;
  Reader := TSeamlyPatternReader.Create(Catalogue, Pattern);
  // The pattern opens without its measurements, or with some of them
  Pattern.TakesAnyMeasurement := True;
  try
    try
      Result := Reader.Read(Document, Report, ErrorMessage);
    except
      // Anything else odd in the file is still only a file that cannot be read
      on Failure: Exception do
        ErrorMessage := Format(rsSeamlyBadFile, [Failure.Message]);
    end;
    if not Result then
      Pattern.Clear;
  finally
    Pattern.TakesAnyMeasurement := False;
    FreeAndNil(Reader);
    FreeAndNil(Document);
  end;
end;

end.
