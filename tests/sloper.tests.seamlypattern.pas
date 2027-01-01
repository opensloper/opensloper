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

// Reading a Seamly2D pattern: its formulas and its names as ours.
unit Sloper.Tests.SeamlyPattern;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.SeamlyFormula, Sloper.Core.SeamlyNames,
  Sloper.Core.SeamlyPattern, Sloper.Core.Catalogue, Sloper.Core.Measurements, Sloper.Core.SeamlyFormat, Sloper.Core.Piece;

type
  // Points A, a and A_1, the increments ease and size, the curve Spl_A_a and
  // the curve path SplPath_A_A_1
  TStandInNames = class(TSeamlyFormulaNames)
  public
    function MeasurementText(const Name: string; out Text: string): boolean; override;
    function VariableText(const Name: string; out Text: string): boolean; override;
    function PointText(const Name: string; out Text: string): boolean; override;
    function CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean; override;
  end;

  TTestSeamlyFormula = class(TOSTestCase)
  private
    FNames: TStandInNames;
    // Theirs is written as Ours
    procedure Check(const Theirs, Ours: string);
    // Theirs, as we write it, has this value
    procedure CheckValue(const Theirs: string; Expected: double);
    procedure CheckRefused(const Theirs, Reason: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestNumbers;
    procedure TestOperators;
    procedure TestBracketsWhereNeeded;
    procedure TestConditions;
    procedure TestChainedComparison;
    procedure TestRadians;
    procedure TestDegrees;
    procedure TestRadiansInsideOthers;
    procedure TestSameFunctions;
    procedure TestAnyNumberOfValues;
    procedure TestWrittenOut;
    procedure TestWrittenOutOfSums;
    procedure TestConstants;
    procedure TestMeasurementsAndVariables;
    procedure TestLines;
    procedure TestCurves;
    procedure TestCurveSegments;
    procedure TestCurrentLength;
    procedure TestUnknownNames;
    procedure TestNamesTellCase;
    procedure TestRefused;
    // Never so deep that the stack overflows, or so long that memory runs out
    procedure TestHostile;
  end;

  TTestSeamlyNames = class(TOSTestCase)
  private
    procedure CheckNames(const Names, Expected: array of string);
  published
    procedure TestLatinLettersStay;
    procedure TestAccents;
    procedure TestOtherAlphabets;
    procedure TestOtherCharacters;
    procedure TestNoMatch;
    procedure TestNamesThatFitStay;
    procedure TestLetterCase;
    procedure TestSameNameTwice;
    procedure TestFitWinsOverEarlier;
    procedure TestReservedNames;
    procedure TestLongNames;
    procedure TestFallback;
    procedure TestManyOfOneName;
  end;

  // Each small pattern has points at coordinates worked out from what the tool
  // is defined to do
  TTestSeamlyPattern = class(TPatternTestCase)
  private
    FCatalogue: TCatalogue;
    FSet: TMeasurementSet;
    FReport: TSeamlyPatternReport;
    FMeasured: TImportReport;
    // A pattern file in mm with one block, Front, drawn by Calculation
    function FileOf(const Calculation: string; const AVersion: string = '0.7.4'; const AUnit: string = 'mm';
      const Increments: string = ''; const MeasurementFile: string = ''): string;
    // A tool's element. Numbered gives each its ID, from 1, as they are drawn
    function Tool(const Kind, Name, Attributes: string): string;
    function single(const Name: string; X, Y: integer): string;
    // The hump from the point with ID 1 to the one with ID 2, 100 mm to its
    // right. It is as high at its middle, 50 mm along, as three quarters of 40.
    function Hump: string;
    function Curve(const Kind, Attributes: string; const Inside: string = ''): string;
    // An operation on the objects with the IDs of Sources; the copies have IDs from 101
    function Operation(const Kind, Attributes: string; const Sources: array of integer): string;
    function EdgeLength(const Name: string): double;
    function Numbered(const Text: string): string;
    procedure Import(const Text: string);
    procedure ImportCalculation(const Calculation: string);
    procedure CheckRefused(const Text, Reason: string);
    procedure CheckLines(const What: string; const Expected: array of string; const Actual: TStringArray);
    procedure CheckPoint(const Name: string; X, Y: double);
    function LineCount: integer;
    // A at 10, 20 and an arc on it of an ellipse 80 mm by 40, with the ID 20
    function Ellipse(const Angles: string): string;
    // That it starts and ends in these directions, and is on the ellipse between
    procedure CheckEllipse(AStart, AEnd: double; Rotation: double);
    // Corners of a square 100 mm wide, with the IDs 1 to 4, and their nodes
    function Square: string;
    function Corners: string;
    // A node for the object with this ID. Like any, it names the object's copy
    // in the modeling group.
    function Node(Id: integer; const Attributes: string = ''; const Kind: string = 'NodePoint'): string;
    // The piece Front, with a width of 10 mm
    function Piece(const Nodes: string; const Attributes: string = ''; const Inside: string = ''): string;
    // Paths are more of the modeling group
    procedure ImportPieces(const Calculation, Pieces: string; const Paths: string = '');
    function PieceNamed(const Name: string): TPieceObject;
    // The names of a piece's edges in order, with ~ after one run backwards
    function OutlineText(APiece: TPieceObject): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSinglePoints;
    procedure TestUnits;
    procedure TestEndLine;
    procedure TestAlongLine;
    procedure TestAlongLineShares;
    procedure TestNormal;
    procedure TestBisector;
    procedure TestBisectorOfAStraightLine;
    procedure TestIntersectXY;
    procedure TestLineIntersect;
    procedure TestLineIntersectAxis;
    procedure TestHeight;
    procedure TestPointOfContact;
    procedure TestPointOfContactHalfway;
    procedure TestShoulder;
    procedure TestShoulderNotReached;
    procedure TestCircles;
    procedure TestCurves;
    procedure TestCurveByPoints;
    // The parts of a cut are made when something reads them
    procedure TestCutParts;
    procedure TestCutFromTheEnd;
    procedure TestCutPastTheEnd;
    procedure TestCurvePaths;
    procedure TestCurvePathByPoints;
    procedure TestCurvePathEndsWithoutHandle;
    procedure TestCurvePathTurnsConditions;
    procedure TestCurvePathSegments;
    procedure TestCurveValues;
    // Always anticlockwise, whichever angle is the greater
    procedure TestArcs;
    procedure TestArcByLength;
    procedure TestArcEndAngles;
    procedure TestFullCircle;
    // Ahead first, though the crossing behind is nearer
    procedure TestCurveCrossing;
    procedure TestRotation;
    procedure TestMove;
    procedure TestMirror;
    procedure TestCopiedCurves;
    procedure TestCopyNames;
    procedure TestCopiesLeftOut;
    procedure TestManyCopies;
    procedure TestCurveNameGivesWay;
    // One line between two points, however many tools need it
    procedure TestLines;
    procedure TestLineNameGivesWay;
    procedure TestVariables;
    procedure TestMeasurements;
    // In any alphabet, a name comes to the same key in both imports
    procedure TestMeasurementsInOtherAlphabets;
    procedure TestMeasurementsWithOneKey;
    procedure TestMeasurementsWithNoLetters;
    procedure TestMissingMeasurements;
    procedure TestTableHeight;
    procedure TestCrossingWithoutMeasurements;
    procedure TestLeftOutWithWhatIsBuiltOnIt;
    procedure TestBadFormula;
    procedure TestRepeatedNames;
    procedure TestLeftOutNameIsNotAnEarlierOne;
    procedure TestLeftOutCurveIsNotAnEarlierOne;
    procedure TestLeftOutPartIsNotAnEarlierOne;
    procedure TestSamePointTwice;
    procedure TestProblems;
    procedure TestTriangle;
    procedure TestTrueDarts;
    procedure TestTangents;
    procedure TestArcCrossings;
    procedure TestCurvesCrossing;
    procedure TestCrossingsWithoutMeasurements;
    procedure TestCurveCrossingWithoutMeasurements;
    procedure TestCutWithoutMeasurements;
    procedure TestEllipse;
    procedure TestEllipseParts;
    procedure TestEllipseInPiece;
    procedure TestNotes;
    procedure TestPiece;
    procedure TestPieceAllowanceOff;
    procedure TestPieceEdgeWidths;
    procedure TestPieceBadWidth;
    procedure TestPieceCurves;
    procedure TestPieceTrimsCurve;
    procedure TestPieceArc;
    procedure TestPieceExcludedAndRepeatedNodes;
    procedure TestPieceLeftOut;
    procedure TestTooManyPiecesAndNodes;
    procedure TestTooManyVariables;
    procedure TestPieceNames;
    procedure TestPieceNotches;
    procedure TestPieceGrainline;
    procedure TestPieceInternalPaths;
    procedure TestPieceCut;
    procedure TestPieceWithoutMeasurements;
    procedure TestSavesAndLoads;
    procedure TestRefusedFiles;
    procedure TestValentina;
    procedure TestHostileFiles;
    procedure TestManyMeasurements;
    procedure TestLongNames;
    // Its levels cannot be counted, so it is refused before it is read
    procedure TestOnlyUTF8;
  end;

implementation

uses
  Math, StrUtils, Sloper.Core.Geometry, Sloper.Core.EvalTypes, Sloper.Core.Pattern, Sloper.Core.FileLimits, Sloper.Core.Formula,
  Sloper.Core.Names, Sloper.Core.AppPaths, Sloper.Core.Draft, Sloper.Core.Units,
  Sloper.Core.PatternFile, Sloper.Core.SeamlyXML, Sloper.Tests.Formula;

const
  VALUE_NAMES: array[TSeamlyCurveValue] of string = ('length', 'angle1', 'angle2', 'length1', 'length2', 'radius', 'radius1',
    'radius2');

  { TStandInNames }

function TStandInNames.MeasurementText(const Name: string; out Text: string): boolean;
begin
  Text := '';
  case Name of
    'waist_circ': Text := '@waist_circumference';
    '@талия': Text := '@taliya';
  end;
  Result := Text <> '';
end;

function TStandInNames.VariableText(const Name: string; out Text: string): boolean;
begin
  Text := '#' + Name;
  Result := (Name = 'ease') or (Name = 'size');
end;

function TStandInNames.PointText(const Name: string; out Text: string): boolean;
begin
  Text := '';
  case Name of
    'A': Text := 'A';
    'a': Text := 'a2';
    'A_1': Text := 'A_1';
    'Ш': Text := 'Sh';
  end;
  Result := Text <> '';
end;

function TStandInNames.CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean;
begin
  Result := (Name = 'Spl_A_a') or (Name = 'SplPath_A_A_1') or (Name = 'Arc_A') or (Name = 'ElArc_A_2');
  Text := Name + '.' + VALUE_NAMES[Value];
  if Segment > 0 then
    Text := Name + '.part' + IntToStr(Segment) + VALUE_NAMES[Value];
end;

{ TTestSeamlyFormula }

procedure TTestSeamlyFormula.SetUp;
begin
  FNames := TStandInNames.Create;
end;

procedure TTestSeamlyFormula.TearDown;
begin
  FreeAndNil(FNames);
end;

procedure TTestSeamlyFormula.Check(const Theirs, Ours: string);
var
  Written, Reason: string;
  Done: boolean;
begin
  Done := TranslateSeamlyFormula(Theirs, FNames, 'distance(A, a2)', Written, Reason);
  AssertTrue(Theirs + ': ' + Reason, Done);
  AssertEquals(Theirs, Ours, Written);
end;

procedure TTestSeamlyFormula.CheckValue(const Theirs: string; Expected: double);
var
  Written, Reason: string;
  Ours: TFormula;
  Context: TTestContext;
  Value: double;
begin
  AssertTrue(Theirs, TranslateSeamlyFormula(Theirs, FNames, '', Written, Reason));
  Context := nil;
  Ours := TFormula.Create;
  try
    Context := TTestContext.Create;
    AssertTrue(Written + ': ' + Ours.ErrorMessage, Ours.ParseStored(Written));
    AssertTrue(Written + ' has a value', Ours.Evaluate(Context, Value));
    AssertNear(Theirs + ' as ' + Written, Expected, Value);
  finally
    FreeAndNil(Context);
    FreeAndNil(Ours);
  end;
end;

procedure TTestSeamlyFormula.CheckRefused(const Theirs, Reason: string);
var
  Written, Given: string;
begin
  AssertFalse(Theirs + ' is refused', TranslateSeamlyFormula(Theirs, FNames, '', Written, Given));
  AssertEquals(Theirs, Reason, Given);
  AssertEquals('nothing written', '', Written);
end;

procedure TTestSeamlyFormula.TestNumbers;
begin
  Check('12', '12');
  Check(' 0.5 ', '0.5');
  Check('.5', '0.5');
  Check('5.', '5');
  Check('1e3', '1e3');
  Check('1.5E-2', '1.5e-2');
end;

procedure TTestSeamlyFormula.TestOperators;
begin
  Check('1+2*3-4/5', '1 + 2 * 3 - 4 / 5');
  Check('-2^2', '-2^2');
  CheckValue('-2^2', -4);
  // From the right
  CheckValue('2^3^2', 512);
  CheckValue('2^-1', 0.5);
  CheckValue('8/4/2', 1);
  CheckValue('10-4-3', 3);
  CheckValue('5--2', 7);
  Check('2*-3', '2 * -3');
end;

// Theirs stay, and ours are added only round what we have rewritten
procedure TTestSeamlyFormula.TestBracketsWhereNeeded;
begin
  Check('((1+2))*3', '((1 + 2)) * 3');
  Check('2/degTorad(3)', '2 / (3 * PI / 180)');
  CheckValue('2/degTorad(90)', 4 / Pi);
  CheckValue('radTodeg(2)^2', Sqr(360 / Pi));
  CheckValue('-tanh(1)', -Tanh(1));
end;

procedure TTestSeamlyFormula.TestConditions;
begin
  Check('waist_circ>100?3:2', '@waist_circumference > 100 ? 3 : 2');
  Check('1<2&&3>=3||4!=5?1:0', '1 < 2 && 3 >= 3 || 4 != 5 ? 1 : 0');
  Check('#ease==-1 ? 1 : #ease<=0 ? 2 : 3', '#ease == -1 ? 1 : #ease <= 0 ? 2 : 3');
  CheckValue('(1>2?3:4)*2', 8);
end;

// Theirs compares the answer, 1 or 0, with the next value
procedure TTestSeamlyFormula.TestChainedComparison;
begin
  Check('5<2<3', '(5 < 2) < 3');
  CheckValue('5<2<3', 1);
end;

procedure TTestSeamlyFormula.TestRadians;
begin
  Check('sin(#ease)', 'sin(#ease * 180 / PI)');
  Check('cos(1+2)', 'cos((1 + 2) * 180 / PI)');
  Check('atan(0.5)', 'atan(0.5) * PI / 180');
  CheckValue('sin(30)', Sin(30));
  CheckValue('cos(1+2)', Cos(3));
  CheckValue('tan(-1)', Tan(-1));
  CheckValue('asin(0.5)', ArcSin(0.5));
  CheckValue('acos(0.5)', ArcCos(0.5));
  CheckValue('atan2(-1;-2)', ArcTan2(-1, -2));
  // A sample's way to degrees
  CheckValue('180/3.14*atan(0.5/2)', 180 / 3.14 * ArcTan(0.25));
end;

procedure TTestSeamlyFormula.TestDegrees;
begin
  Check('sinD(30)', 'sin(30)');
  CheckValue('sinD(30)+cosD(60)+tanD(45)', 2);
  CheckValue('asinD(1)+acosD(0)+atanD(1)', 225);
end;

procedure TTestSeamlyFormula.TestRadiansInsideOthers;
begin
  CheckValue('sin(atan(0.75))', 0.6);
  CheckValue('1/atan(1)', 4 / Pi);
  CheckValue('atan(1)^2', Sqr(Pi / 4));
end;

procedure TTestSeamlyFormula.TestSameFunctions;
begin
  Check('sqrt(2)', 'sqrt(2)');
  Check('sign( -3 )', 'sign(-3)');
  CheckValue('abs(-3)', 3);
  CheckValue('exp(2)', Exp(2));
  CheckValue('ln(5)', Ln(5));
  CheckValue('log10(1000)', 3);
  CheckValue('log(100)', 2);
  CheckValue('rint(2.5)', 3);
  CheckValue('rint(-2.4)', -2);
end;

procedure TTestSeamlyFormula.TestAnyNumberOfValues;
begin
  Check('max(0;min(3;#ease))', 'max(0, min(3, #ease))');
  CheckValue('sum(1;2;3)', 6);
  CheckValue('avg(1;2;6)', 3);
  // Ours takes two at least
  Check('max(#ease+1)*2', '(#ease + 1) * 2');
end;

procedure TTestSeamlyFormula.TestWrittenOut;
begin
  CheckValue('fmod(7;3)', 1);
  CheckValue('fmod(-7;3)', -1);
  CheckValue('fmod(7;-3)', 1);
  CheckValue('log2(8)', 3);
  CheckValue('sinh(1.5)', Sinh(1.5));
  CheckValue('cosh(1.5)', Cosh(1.5));
  CheckValue('tanh(1.5)', Tanh(1.5));
  CheckValue('asinh(1.5)', ArcSinh(1.5));
  CheckValue('acosh(1.5)', ArcCosh(1.5));
  CheckValue('atanh(0.5)', ArcTanh(0.5));
  CheckValue('degTorad(180)', Pi);
  CheckValue('radTodeg(1)', 180 / Pi);
end;

procedure TTestSeamlyFormula.TestWrittenOutOfSums;
begin
  CheckValue('sinh(1-2)', Sinh(-1));
  CheckValue('cosh(1-2)', Cosh(-1));
  CheckValue('tanh(1-2)', Tanh(-1));
  CheckValue('asinh(1-2)', ArcSinh(-1));
  CheckValue('acosh(1+2)', ArcCosh(3));
  CheckValue('atanh(0.5-0.75)', ArcTanh(-0.25));
  CheckValue('degTorad(90+90)', Pi);
end;

procedure TTestSeamlyFormula.TestConstants;
begin
  Check('2*_pi', '2 * PI');
  CheckValue('_e', Exp(1));
end;

procedure TTestSeamlyFormula.TestMeasurementsAndVariables;
begin
  Check('waist_circ/4+#ease', '@waist_circumference / 4 + #ease');
  Check('@талия', '@taliya');
  // As older files have it
  Check('size/2', '#size / 2');
end;

procedure TTestSeamlyFormula.TestLines;
begin
  Check('Line_A_a/2', 'distance(A, a2) / 2');
  Check('AngleLine_a_A+90', 'direction(a2, A) + 90');
  Check('Line_A_A_1', 'distance(A, A_1)');
  Check('Line_A_1_A', 'distance(A_1, A)');
  Check('Line_Ш_A', 'distance(Sh, A)');
end;

procedure TTestSeamlyFormula.TestCurves;
begin
  Check('Spl_A_a', 'Spl_A_a.length');
  Check('Angle1Spl_A_a', 'Spl_A_a.angle1');
  Check('Angle2SplPath_A_A_1', 'SplPath_A_A_1.angle2');
  Check('C1LengthSpl_A_a+C2LengthSpl_A_a', 'Spl_A_a.length1 + Spl_A_a.length2');
  Check('RadiusArc_A', 'Arc_A.radius');
  Check('Radius2ElArc_A_2', 'ElArc_A_2.radius2');
end;

procedure TTestSeamlyFormula.TestCurveSegments;
begin
  Check('SplPath_A_A_1_Seg_4', 'SplPath_A_A_1.part4length');
  Check('Angle2SplPath_A_A_1_Seg_1', 'SplPath_A_A_1.part1angle2');
  CheckRefused('SplPath_A_A_1_Seg_0', Format(rsFormulaUnknownName, ['SplPath_A_A_1_Seg_0']));
end;

procedure TTestSeamlyFormula.TestCurrentLength;
begin
  Check('CurrentLength/2', 'distance(A, a2) / 2');
  CheckRefused('CurrentLength/2', rsSeamlyFormulaCurrentLength);
end;

procedure TTestSeamlyFormula.TestUnknownNames;
begin
  CheckRefused('hip_circ', Format(rsFormulaUnknownName, ['hip_circ']));
  CheckRefused('#gap', Format(rsFormulaUnknownName, ['#gap']));
  CheckRefused('Line_A_B', Format(rsFormulaUnknownName, ['Line_A_B']));
  CheckRefused('Line_', Format(rsFormulaUnknownName, ['Line_']));
  CheckRefused('Spl_A_B', Format(rsFormulaUnknownName, ['Spl_A_B']));
  CheckRefused('foo(1)', Format(rsFormulaUnknownName, ['foo']));
end;

procedure TTestSeamlyFormula.TestNamesTellCase;
begin
  CheckRefused('Waist_circ', Format(rsFormulaUnknownName, ['Waist_circ']));
  CheckRefused('SIN(1)', Format(rsFormulaUnknownName, ['SIN']));
end;

procedure TTestSeamlyFormula.TestRefused;
begin
  CheckRefused('', rsFormulaEmpty);
  CheckRefused('   ', rsFormulaEmpty);
  CheckRefused('1+', rsFormulaEndsTooSoon);
  CheckRefused('(1+2', rsFormulaExpectedClose);
  CheckRefused('1)', Format(rsFormulaUnexpected, [')']));
  CheckRefused('1?2', rsFormulaExpectedColon);
  CheckRefused('sinD(1;2)', Format(rsFormulaArgCount, ['sinD', 1]));
  CheckRefused('max()', Format(rsFormulaUnexpected, [')']));
  // A test file of theirs has this one
  CheckRefused('cos=270', Format(rsFormulaUnknownName, ['cos']));
  CheckRefused('1,5', Format(rsFormulaUnexpected, [',']));
  CheckRefused('.', Format(rsFormulaUnexpected, ['.']));
  // A number with a unit in ours, and nothing in theirs
  CheckRefused('2mm', Format(rsFormulaUnexpected, ['mm']));
end;

procedure TTestSeamlyFormula.TestHostile;
var
  Doubling: string;
  Index: integer;
begin
  CheckRefused(StringOfChar('(', 1000), Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
  CheckRefused(StringOfChar('-', 1000) + '1', Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
  CheckRefused(StringOfChar('9', FORMULA_MAX_LENGTH + 1), Format(rsSeamlyFormulaTooLong, [FORMULA_MAX_LENGTH]));
  // However short what it comes to would be
  CheckRefused('Line_' + StringOfChar('_', 100000), Format(rsSeamlyFormulaTooLong, [SEAMLY_FORMULA_MAX_LENGTH]));
  Doubling := '1';
  for Index := 1 to 60 do
    Doubling := 'sinh(' + Doubling + ')';
  CheckRefused(Doubling, Format(rsSeamlyFormulaTooLong, [FORMULA_MAX_LENGTH]));
end;

{ TTestSeamlyNames }

procedure TTestSeamlyNames.CheckNames(const Names, Expected: array of string);
var
  Given, Ours: TStringArray;
  Index: integer;
begin
  Given := nil;
  SetLength(Given, Length(Names));
  for Index := 0 to High(Names) do
    Given[Index] := Names[Index];
  Ours := ImportedNames(Given, 'P');
  AssertEquals('one each', Length(Expected), Length(Ours));
  for Index := 0 to High(Ours) do
    AssertEquals(Names[Index], Expected[Index], Ours[Index]);
end;

procedure TTestSeamlyNames.TestLatinLettersStay;
begin
  AssertEquals('A1', LatinName('A1'));
  AssertEquals('Spl_A_B', LatinName('Spl_A_B'));
end;

procedure TTestSeamlyNames.TestAccents;
begin
  AssertEquals('Vyotaro', LatinName('Vyötärö'));
  AssertEquals('Ostrosc', LatinName('Ostrość'));
  AssertEquals('Vong_co', LatinName('Vòng_cổ'));
  AssertEquals('strasse', LatinName('straße'));
  // The accent a character of its own
  AssertEquals('a', LatinName('a' + #$CC#$88));
end;

procedure TTestSeamlyNames.TestOtherAlphabets;
begin
  AssertEquals('Sh', LatinName('Ш'));
  AssertEquals('taliya', LatinName('талия'));
  AssertEquals('A2', LatinName('А2'));
  AssertEquals('Yizhak', LatinName('Їжак'));
  AssertEquals('mesi', LatinName('μέση'));
end;

procedure TTestSeamlyNames.TestOtherCharacters;
begin
  AssertEquals('A_', LatinName('A'''));
  AssertEquals('my_point', LatinName('my point'));
  AssertEquals('_2a', LatinName('2a'));
end;

procedure TTestSeamlyNames.TestNoMatch;
begin
  AssertEquals('', LatinName('腰'));
  AssertEquals('digits alone', '', LatinName('腰2'));
  AssertEquals('the letter with a match', 'A', LatinName('A腰'));
  AssertEquals('', LatinName(''));
  AssertEquals('past the first plane', '', LatinName(#$F0#$9F#$98#$80));
end;

procedure TTestSeamlyNames.TestNamesThatFitStay;
begin
  CheckNames(['A', 'A1', 'Spl_A_A1'], ['A', 'A1', 'Spl_A_A1']);
end;

procedure TTestSeamlyNames.TestLetterCase;
begin
  CheckNames(['A', 'a', 'A1', 'a1'], ['A', 'a2', 'A1', 'a3']);
end;

procedure TTestSeamlyNames.TestSameNameTwice;
begin
  CheckNames(['A', 'B', 'A', 'A'], ['A', 'B', 'A2', 'A3']);
end;

// Changing one name never changes another that could have stayed
procedure TTestSeamlyNames.TestFitWinsOverEarlier;
begin
  CheckNames(['А', 'A', 'A2'], ['A3', 'A', 'A2']);
end;

procedure TTestSeamlyNames.TestReservedNames;
begin
  CheckNames(['PI', 'sin', 'Round'], ['PI2', 'sin2', 'Round2']);
end;

procedure TTestSeamlyNames.TestLongNames;
var
  Long: string;
begin
  Long := StringOfChar('n', NAME_MAX_LENGTH);
  CheckNames([Long + 'a', Long + 'b'], [Long, StringOfChar('n', NAME_MAX_LENGTH - 1) + '2']);
end;

procedure TTestSeamlyNames.TestFallback;
begin
  CheckNames(['腰', 'P', '袖', ''], ['P2', 'P', 'P3', 'P4']);
end;

// As many as a pattern may hold, without looking for each number from 2
procedure TTestSeamlyNames.TestManyOfOneName;
var
  Names: TStringArray;
  Index: integer;
begin
  Names := nil;
  SetLength(Names, OBJECTS_MAX_ITEMS);
  for Index := 0 to High(Names) do
    Names[Index] := 'Ш';
  Names := ImportedNames(Names, 'P');
  AssertEquals('Sh', Names[0]);
  AssertEquals(NumberedName('Sh', OBJECTS_MAX_ITEMS), Names[High(Names)]);
end;

{ TTestSeamlyPattern }

const
  ID_MARK = 'id="?"';

procedure TTestSeamlyPattern.SetUp;
var
  Err: string;
begin
  inherited SetUp;
  FCatalogue := TCatalogue.Create;
  AssertTrue(FCatalogue.LoadFromFile(TAppPaths.CatalogueFile, Err));
  FSet := TMeasurementSet.Create;
end;

procedure TTestSeamlyPattern.TearDown;
begin
  // The pattern reads the set, so it goes first
  inherited TearDown;
  FreeAndNil(FSet);
  FreeAndNil(FCatalogue);
end;

function TTestSeamlyPattern.FileOf(const Calculation, AVersion, AUnit, Increments, MeasurementFile: string): string;
begin
  Result := Format('<?xml version="1.0" encoding="UTF-8"?><pattern><!--Pattern created with Seamly2D.--><version>%s</version>' +
    '<unit>%s</unit><description/><notes/><measurements>%s</measurements><increments>%s</increments>' +
    '<draftBlock name="Front"><calculation>%s</calculation><modeling/><pieces/></draftBlock></pattern>',
    [AVersion, AUnit, MeasurementFile, Increments, Calculation]);
end;

function TTestSeamlyPattern.Tool(const Kind, Name, Attributes: string): string;
begin
  Result := Format('<point ' + ID_MARK + ' type="%s" name="%s" mx="0.1" my="0.2" %s/>', [Kind, Name, Attributes]);
end;

function TTestSeamlyPattern.Numbered(const Text: string): string;
var
  Parts: TStringArray;
  Index: integer;
begin
  Parts := Text.Split([ID_MARK]);
  Result := '';
  for Index := 0 to High(Parts) do
  begin
    if Index > 0 then
      Result := Result + Format('id="%d"', [Index]);
    Result := Result + Parts[Index];
  end;
end;

function TTestSeamlyPattern.single(const Name: string; X, Y: integer): string;
begin
  Result := Tool('single', Name, Format('x="%d" y="%d"', [X, Y]));
end;

function TTestSeamlyPattern.Curve(const Kind, Attributes, Inside: string): string;
begin
  Result := Format('<spline ' + ID_MARK + ' type="%s" color="black" %s>%s</spline>', [Kind, Attributes, Inside]);
end;

function TTestSeamlyPattern.Hump: string;
begin
  Result := single('A', 0, 0) + single('B', 100, 0) + Curve('simpleInteractive',
    'point1="1" point4="2" angle1="90" length1="40" angle2="90" length2="40"');
end;

function TTestSeamlyPattern.Operation(const Kind, Attributes: string; const Sources: array of integer): string;
var
  From, Copied: string;
  Index: integer;
begin
  From := '';
  Copied := '';
  for Index := 0 to High(Sources) do
  begin
    From := From + Format('<item idObject="%d"/>', [Sources[Index]]);
    Copied := Copied + Format('<item idObject="%d" mx="0" my="0"/>', [101 + Index]);
  end;
  Result := Format('<operation ' + ID_MARK + ' type="%s" %s><source>%s</source><destination>%s</destination></operation>',
    [Kind, Attributes, From, Copied]);
end;

function TTestSeamlyPattern.EdgeLength(const Name: string): double;
begin
  AssertTrue(Name + ' is an edge', FPattern.FindObject(Name) is TEdgeObject);
  Result := TEdgeObject(FPattern.FindObject(Name)).Length;
end;

procedure TTestSeamlyPattern.Import(const Text: string);
var
  Err: string;
begin
  if not ImportSeamlyPattern(Numbered(Text), FCatalogue, FPattern, FReport, Err) then
    Fail(Err);
end;

procedure TTestSeamlyPattern.ImportCalculation(const Calculation: string);
begin
  Import(FileOf(Calculation));
  CheckLines('left out', [], FReport.LeftOut);
  CheckLines('problems', [], FReport.Problems);
end;

procedure TTestSeamlyPattern.CheckRefused(const Text, Reason: string);
var
  Err: string;
begin
  Check(FPattern.AddFreePoint('Before', '0', '0'));
  AssertFalse(ImportSeamlyPattern(Numbered(Text), FCatalogue, FPattern, FReport, Err));
  AssertTrue(Err, Pos(Reason, Err) > 0);
  AssertEquals('objects', 0, FPattern.ObjectCount);
end;

procedure TTestSeamlyPattern.CheckLines(const What: string; const Expected: array of string; const Actual: TStringArray);
var
  Wanted: TStringArray;
  Index: integer;
begin
  Wanted := nil;
  SetLength(Wanted, Length(Expected));
  for Index := 0 to High(Expected) do
    Wanted[Index] := Expected[Index];
  AssertEquals(What, string.Join(LineEnding, Wanted), string.Join(LineEnding, Actual));
end;

procedure TTestSeamlyPattern.CheckPoint(const Name: string; X, Y: double);
begin
  AssertTrue(Name + ' is a point', FPattern.FindObject(Name) is TPointObject);
  AssertAt(Name, TPointObject(FPattern.FindObject(Name)), X, Y);
end;

function TTestSeamlyPattern.LineCount: integer;
var
  Index: integer;
begin
  Result := 0;
  for Index := 0 to FPattern.ObjectCount - 1 do
    if FPattern.Objects[Index] is TLineObject then
      Inc(Result);
end;

procedure TTestSeamlyPattern.TestSinglePoints;
begin
  ImportCalculation(Tool('single', 'A', 'x="0.79375" y="-1.05833"') + Tool('sing le', 'B', 'x="5" y="6"'));
  CheckPoint('A', 0.79375, -1.05833);
  CheckPoint('B', 5, 6);
  AssertEquals('mm', Ord(muMillimetre), Ord(FPattern.Units));
end;

procedure TTestSeamlyPattern.TestUnits;
begin
  Import(FileOf(single('A', 10, 20), '0.7.4', 'cm'));
  CheckPoint('A', 100, 200);
  Import(FileOf(single('A', 10, 20), '0.7.4', 'inch'));
  CheckPoint('A', 254, 508);
  CheckRefused(FileOf('', '0.7.4', 'px'), Format(rsSeamlyBadUnit, ['px']));
end;

procedure TTestSeamlyPattern.TestEndLine;
begin
  ImportCalculation(single('A', 0, 0) + Tool('endLine', 'B', 'basePoint="1" length="50" angle="90" lineType="solidLine"') +
    Tool('endLine', 'C', 'basePoint="2" length="Line_A_B / 2" angle="AngleLine_A_B - 90" lineType="none"'));
  CheckPoint('B', 0, -50);
  CheckPoint('C', 25, -50);
  AssertEquals('only the line that is drawn', 1, LineCount);
end;

// Past either end of the line too
procedure TTestSeamlyPattern.TestAlongLine;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) +
    Tool('alongLine', 'C', 'firstPoint="1" secondPoint="2" length="CurrentLength + 10" typeLine="none"') +
    Tool('alongLine', 'D', 'firstPoint="2" secondPoint="1" length="30" typeLine="hair"') +
    Tool('alongLine', 'E', 'firstPoint="1" secondPoint="2" length="-5" typeLine="none"') +
    Tool('alongLine', 'F', 'firstPoint="1" secondPoint="2" length="CurrentLength * 2" typeLine="none"'));
  CheckPoint('C', 110, 0);
  CheckPoint('D', 70, 0);
  CheckPoint('E', -5, 0);
  CheckPoint('F', 200, 0);
  AssertEquals('B to D', 1, LineCount);
end;

// A share of the line stays one when its ends move, even onto each other
procedure TTestSeamlyPattern.TestAlongLineShares;
const
  SHARES: array[0..9] of string = ('CurrentLength / 2', 'CurrentLength*0.25', '0.25 * CurrentLength', 'Line_A_B / 4', 'Line_B_A * 1',
    'CurrentLength', 'CurrentLength / 2.', 'CurrentLength * 0.', '0.5*(CurrentLength)', 'CurrentLength / 2 + 1');
  PLACES: array[0..9] of double = (50, 25, 25, 25, 100, 100, 50, 0, 50, 51);
var
  Drawing: string;
  Index: integer;
begin
  Drawing := single('A', 0, 0) + single('B', 100, 0);
  for Index := 0 to High(SHARES) do
    Drawing := Drawing + Tool('alongLine', 'C' + IntToStr(Index), Format('firstPoint="1" secondPoint="2" length="%s" lineType="none"', [SHARES[Index]]));
  ImportCalculation(Drawing);
  for Index := 0 to High(SHARES) do
  begin
    CheckPoint('C' + IntToStr(Index), PLACES[Index], 0);
    AssertEquals(SHARES[Index], Index < 8, FPattern.FindObject('C' + IntToStr(Index)) is TBetweenPoint);
  end;
end;

procedure TTestSeamlyPattern.TestNormal;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) +
    Tool('normal', 'C', 'firstPoint="1" secondPoint="2" length="30" angle="0" lineType="none"') +
    Tool('normal', 'D', 'firstPoint="1" secondPoint="2" length="30" angle="90" lineType="none"') +
    Tool('normal', 'E', 'firstPoint="1" secondPoint="2" length="30" angle="-90" lineType="solidLine"') +
    Tool('normal', 'F', 'firstPoint="1" secondPoint="2" length="30" angle="2 &gt; 1 ? 10 : 20" lineType="none"'));
  CheckPoint('F', -5.209445, -29.544233);
  CheckPoint('C', 0, -30);
  CheckPoint('D', -30, 0);
  CheckPoint('E', 30, 0);
  AssertEquals(1, LineCount);
end;

procedure TTestSeamlyPattern.TestBisector;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 0, -100) +
    Tool('bisector', 'D', 'firstPoint="2" secondPoint="1" thirdPoint="3" length="10" lineType="none"') +
    Tool('bisector', 'E', 'firstPoint="3" secondPoint="1" thirdPoint="2" length="10" lineType="none"'));
  CheckPoint('D', 7.07107, -7.07107);
  CheckPoint('E', 7.07107, -7.07107);
end;

// A quarter turn on from the first point. Nothing says which side it is really
// on, so it is listed.
procedure TTestSeamlyPattern.TestBisectorOfAStraightLine;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 30, 10) + single('C', -30, -10) +
    Tool('bisector', 'D', 'firstPoint="2" secondPoint="1" thirdPoint="3" length="10" lineType="none"') +
    Tool('bisector', 'E', 'firstPoint="3" secondPoint="1" thirdPoint="2" length="10" lineType="none"'));
  CheckPoint('D', 3.162278, -9.486833);
  CheckPoint('E', -3.162278, 9.486833);
  CheckLines('notes', [Format(rsSeamlyStraightCorner, ['D']), Format(rsSeamlyStraightCorner, ['E'])], FReport.Notes);
  // It still halves the corner once there is one
  AssertTrue(FPattern.SetFormula(FPattern.FindObject('C'), 'x', '-10'));
  AssertTrue(FPattern.SetFormula(FPattern.FindObject('C'), 'y', '-30'));
  FPattern.Evaluate;
  CheckPoint('D', 7.071068, -7.071068);
end;

procedure TTestSeamlyPattern.TestIntersectXY;
begin
  ImportCalculation(single('A', 10, 0) + single('B', 50, 80) + Tool('pointOfIntersection', 'C', 'firstPoint="1" secondPoint="2"') +
    Tool('intersectXY', 'D', 'firstPoint="2" secondPoint="1" lineType="dashLine"'));
  CheckPoint('C', 10, 80);
  CheckPoint('D', 50, 0);
  AssertEquals('both of the second one''s', 2, LineCount);
end;

// Where the lines cross when they are made longer, too
procedure TTestSeamlyPattern.TestLineIntersect;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 30, 10) + single('D', 30, 20) +
    Tool('lineIntersect', 'E', 'p1Line1="1" p2Line1="2" p1Line2="3" p2Line2="4"'));
  CheckPoint('E', 30, 0);
  AssertEquals('the two it crosses', 2, LineCount);
end;

procedure TTestSeamlyPattern.TestLineIntersectAxis;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 50, -50) +
    Tool('lineIntersectAxis', 'D', 'basePoint="3" angle="-60" p1Line="1" p2Line="2" typeLine="none"') +
    Tool('lineIntersectAxis', 'E', 'basePoint="3" angle="45" p1Line="1" p2Line="2" typeLine="none"'));
  CheckPoint('D', 78.86751, 0);
  // Behind it, as theirs goes both ways
  CheckPoint('E', 0, 0);
end;

procedure TTestSeamlyPattern.TestHeight;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 40, -30) + single('D', 130, -30) +
    Tool('height', 'E', 'basePoint="3" p1Line="1" p2Line="2" typeLine="hair"') +
    Tool('height', 'F', 'basePoint="4" p1Line="1" p2Line="2" typeLine="none"'));
  CheckPoint('E', 40, 0);
  CheckPoint('F', 130, 0);
  AssertEquals('A to B and C to E', 2, LineCount);
end;

// The circle crosses at 10 and 90, then at -40 and 40
procedure TTestSeamlyPattern.TestPointOfContact;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 50, -30) + single('D', 0, -30) + single('E', 100, -30) +
    Tool('pointOfContact', 'F', 'center="3" radius="50" firstPoint="1" secondPoint="2"') +
    Tool('pointOfContact', 'G', 'center="3" radius="50" firstPoint="2" secondPoint="1"') +
    Tool('pointOfContact', 'H', 'center="4" radius="50" firstPoint="1" secondPoint="2"') +
    Tool('pointOfContact', 'I', 'center="5" radius="50" firstPoint="1" secondPoint="2"'));
  CheckPoint('F', 10, 0);
  CheckPoint('G', 90, 0);
  CheckPoint('H', 40, 0);
  CheckPoint('I', 60, 0);
  AssertEquals(1, LineCount);
  CheckLines('notes', [], FReport.Notes);
end;

// Both as far from the first point: theirs is then the one towards the second
procedure TTestSeamlyPattern.TestPointOfContactHalfway;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) +
    Tool('pointOfContact', 'C', 'center="1" radius="150" firstPoint="1" secondPoint="2"') +
    Tool('pointOfContact', 'D', 'center="2" radius="150" firstPoint="2" secondPoint="1"'));
  CheckPoint('C', 150, 0);
  CheckPoint('D', -50, 0);
end;

// Always past the line's second point, whichever way the line was drawn
procedure TTestSeamlyPattern.TestShoulder;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 90, -30) + single('D', 10, -30) +
    Tool('shoulder', 'E', 'pShoulder="3" length="50" p1Line="1" p2Line="2" typeLine="none"') +
    Tool('shoulder', 'F', 'pShoulder="4" length="50" p1Line="2" p2Line="1" typeLine="hair"'));
  CheckPoint('E', 130, 0);
  CheckPoint('F', -30, 0);
  AssertEquals('A to B and D to F', 2, LineCount);
  CheckLines('notes', [], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestShoulderNotReached;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 50, -30) +
    Tool('shoulder', 'D', 'pShoulder="3" length="50" p1Line="1" p2Line="2" typeLine="none"'));
  CheckPoint('D', 90, 0);
  CheckLines('notes', [Format(rsSeamlyShoulder, ['D', 'B'])], FReport.Notes);
end;

// Their first crossing is to the right, going from the first centre to the second
procedure TTestSeamlyPattern.TestCircles;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 80, 0) +
    Tool('pointOfIntersectionCircles', 'C', 'c1Center="1" c1Radius="50" c2Center="2" c2Radius="50" crossPoint="1"') +
    Tool('pointOfIntersectionCircles', 'D', 'c1Center="1" c1Radius="50" c2Center="2" c2Radius="50" crossPoint="2"'));
  CheckPoint('C', 40, 30);
  CheckPoint('D', 40, -30);
end;

procedure TTestSeamlyPattern.TestCurves;
begin
  ImportCalculation(Hump + Tool('cutSpline', 'C', 'spline="3" length="Spl_A_B / 2"'));
  CheckPoint('C', 50, -30);
  AssertTrue(FPattern.FindObject('Spl_A_B') is TCurveObject);
  // Handles of a quarter circle: 100 / sqrt(2) * 4 / 3 * tan(22.5)
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) +
    Curve('simple', 'point1="1" point4="2" angle1="90" angle2="90" kAsm1="1" kAsm2="1" kCurve="1"') +
    Tool('cutSpline', 'C', 'spline="3" length="Spl_A_B / 2"') +
    Curve('simple', 'point1="1" point4="2" angle1="90" angle2="90" kAsm1="2" kAsm2="2" kCurve="0.5" duplicate="1"') +
    Tool('cutSpline', 'D', 'spline="5" length="Spl_A_B_1 / 2"'));
  CheckPoint('C', 50, -29.289322);
  CheckPoint('D', 50, -29.289322);
end;

procedure TTestSeamlyPattern.TestCurveByPoints;
begin
  ImportCalculation(single('A', 0, 0) + single('P', 0, -40) + single('Q', 100, -40) + single('B', 100, 0) +
    Curve('cubicBezier', 'point1="1" point2="2" point3="3" point4="4"') + Tool('cutSpline', 'C', 'spline="5" length="Spl_A_B / 2"') +
    Curve('cubicBezier', 'point1="1" point2="1" point3="4" point4="4" duplicate="2"') +
    Tool('cutSpline', 'D', 'spline="7" length="Spl_A_B_2 / 4"'));
  CheckPoint('C', 50, -30);
  // With no handles it is straight
  CheckPoint('D', 25, 0);
end;

procedure TTestSeamlyPattern.TestCutParts;
begin
  ImportCalculation(Hump + Tool('cutSpline', 'C', 'spline="3" length="Spl_A_B / 2"'));
  AssertEquals('no parts yet', 4, FPattern.ObjectCount);
  // The parts have the IDs after the point's, 5 and 6
  ImportCalculation(Hump + Tool('cutSpline', 'C', 'spline="3" length="Spl_A_B / 2"') +
    '<point id="7" type="cutSpline" name="D" spline="6" length="Spl_C_B / 2"/>' +
    '<point id="10" type="endLine" name="E" basePoint="1" length="Spl_A_C" angle="0"/>' +
    '<point id="11" type="endLine" name="F" basePoint="1" length="Spl_C_D + Spl_D_B" angle="0"/>');
  CheckPoint('E', EdgeLength('Spl_A_B') / 2, 0);
  CheckPoint('F', EdgeLength('Spl_A_B') / 2, 0);
  AssertNear('a quarter', EdgeLength('Spl_A_B') / 4, EdgeLength('Spl_C_D'), LOOSE_TOLERANCE);
end;

procedure TTestSeamlyPattern.TestCutFromTheEnd;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + Curve('simpleInteractive',
    'point1="1" point4="2" angle1="0" length1="30" angle2="180" length2="30"') +
    Tool('cutSpline', 'C', 'spline="3" length="20" direction="backward"') + Tool('cutSpline', 'D', 'spline="3" length="20" direction="forward"'));
  CheckPoint('C', 80, 0);
  CheckPoint('D', 20, 0);
end;

procedure TTestSeamlyPattern.TestCutPastTheEnd;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + Curve('simpleInteractive',
    'point1="1" point4="2" angle1="0" length1="30" angle2="180" length2="30"') +
    Tool('cutSpline', 'C', 'spline="3" length="0"') + Tool('cutSpline', 'D', 'spline="3" length="150"'));
  CheckPoint('C', 1, 0);
  CheckPoint('D', 99, 0);
  CheckLines('notes', [Format(rsSeamlyCutAtEnd, ['C', 'Spl_A_B']), Format(rsSeamlyCutAtEnd, ['D', 'Spl_A_B'])], FReport.Notes);
  // On an arc, a length below nothing is from its other end
  ImportCalculation(single('A', 0, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="100" angle1="0" angle2="180"/>' +
    Tool('cutArc', 'C', 'arc="2" length="0 - Arc_A_2 / 2"'));
  CheckPoint('C', 0, -100);
  CheckLines('notes', [], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestCurvePaths;
var
  Path: TCurvePathObject;
begin
  // Two humps, the second a mirror image below: smooth where they meet
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 200, 0) + Curve('pathInteractive', '',
    '<pathPoint pSpline="1" angle1="270" length1="0" angle2="90" length2="40"/>' +
    '<pathPoint pSpline="2" angle1="90.004" length1="40" angle2="270" length2="40"/>' +
    '<pathPoint pSpline="3" angle1="270" length1="40" angle2="90" length2="0"/>') +
    Tool('cutSplinePath', 'D', 'splinePath="4" length="SplPath_A_C / 4"') + Tool('cutSplinePath', 'E', 'splinePath="4" length="SplPath_A_C * 3 / 4"'));
  CheckPoint('D', 50, -30);
  CheckPoint('E', 150, 30);
  Path := TCurvePathObject(FPattern.FindObject('SplPath_A_C'));
  AssertFalse('smooth', Path.IsCorner(1));
  // The same, both above the line, so with a corner
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 200, 0) + Curve('pathInteractive', '',
    '<pathPoint pSpline="1" angle1="270" length1="0" angle2="90" length2="40"/>' +
    '<pathPoint pSpline="2" angle1="90" length1="40" angle2="45 + 45" length2="40"/>' +
    '<pathPoint pSpline="3" angle1="90" length1="40" angle2="90" length2="0"/>') +
    Tool('cutSplinePath', 'D', 'splinePath="4" length="SplPath_A_C / 4"') + Tool('cutSplinePath', 'E', 'splinePath="4" length="SplPath_A_C * 3 / 4"'));
  CheckPoint('D', 50, -30);
  CheckPoint('E', 150, -30);
  Path := TCurvePathObject(FPattern.FindObject('SplPath_A_C'));
  AssertTrue('a corner', Path.IsCorner(1));
  // The older tool has one angle a node, and factors either side of it
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 200, 0) + Curve('path', 'kCurve="2"',
    '<pathPoint pSpline="1" angle="90" kAsm1="9" kAsm2="0.5"/><pathPoint pSpline="2" angle="270" kAsm1="0.5" kAsm2="1"/>' +
    '<pathPoint pSpline="3" angle="90" kAsm1="1" kAsm2="9"/>') + Tool('cutSplinePath', 'D', 'splinePath="4" length="SplPath_A_C_Seg_1 / 2"') +
    Tool('cutSplinePath', 'E', 'splinePath="4" length="SplPath_A_C_Seg_1 + SplPath_A_C_Seg_2 / 2"'));
  CheckPoint('D', 50, -29.289322);
  CheckPoint('E', 150, 58.578644);
end;

procedure TTestSeamlyPattern.TestCurvePathByPoints;
begin
  // The handle after B is 40 long and turned to be in line with the one before
  ImportCalculation(single('A', 0, 0) + single('P', 0, -40) + single('Q', 100, -40) + single('B', 100, 0) + single('R', 140, 0) +
    single('S', 200, 40) + single('C', 200, 0) + Curve('cubicBezierPath', '', '<pathPoint pSpline="1"/><pathPoint pSpline="2"/>' +
    '<pathPoint pSpline="3"/><pathPoint pSpline="4"/><pathPoint pSpline="5"/><pathPoint pSpline="6"/><pathPoint pSpline="7"/>') +
    Tool('cutSplinePath', 'D', 'splinePath="8" length="SplPath_A_C / 4"') + Tool('cutSplinePath', 'E', 'splinePath="8" length="SplPath_A_C * 3 / 4"'));
  CheckPoint('D', 50, -30);
  CheckPoint('E', 150, 30);
  Import(FileOf(single('A', 0, 0) + Curve('cubicBezierPath', '', '<pathPoint pSpline="1"/>') + Curve('path', '', '')));
  AssertEquals('too short', 2, Length(FReport.LeftOut));
  AssertEquals(1, FPattern.ObjectCount);
end;

procedure TTestSeamlyPattern.TestCurvePathEndsWithoutHandle;
begin
  ImportCalculation(single('A', 0, 0) + single('P', 30, 0) + single('B', 100, 0) + Curve('cubicBezierPath', '',
    '<pathPoint pSpline="1"/><pathPoint pSpline="2"/><pathPoint pSpline="3"/><pathPoint pSpline="3"/>') +
    Tool('cutSplinePath', 'C', 'splinePath="4" length="SplPath_A_B / 4"'));
  CheckPoint('C', 25, 0);
end;

// The half turn in only one of the choices is not the one that turns it back
procedure TTestSeamlyPattern.TestCurvePathTurnsConditions;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + Curve('pathInteractive', '',
    '<pathPoint pSpline="1" angle1="180" length1="0" angle2="0" length2="20"/>' +
    '<pathPoint pSpline="2" angle1="2 &gt; 1 ? 180 : 20 + 180" length1="30" angle2="0" length2="0"/>'));
  AssertNear('straight', 100, EdgeLength('SplPath_A_B'));
end;

// Straight paths, whose lengths are plain
procedure TTestSeamlyPattern.TestCurvePathSegments;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 100, 50) + Curve('pathInteractive', '',
    '<pathPoint pSpline="1" angle1="180" length1="0" angle2="0" length2="20"/>' +
    '<pathPoint pSpline="2" angle1="180" length1="30" angle2="270" length2="10"/>' +
    '<pathPoint pSpline="3" angle1="90" length1="5" angle2="270" length2="0"/>') +
    Tool('endLine', 'D', 'basePoint="1" length="SplPath_A_C_Seg_1" angle="0"') +
    Tool('endLine', 'E', 'basePoint="1" length="SplPath_A_C_Seg_2" angle="Angle2SplPath_A_C_Seg_2"') +
    Tool('endLine', 'F', 'basePoint="1" length="C1LengthSplPath_A_C_Seg_2 + C2LengthSplPath_A_C_Seg_1" angle="0"') +
    Tool('endLine', 'G', 'basePoint="1" length="SplPath_A_C_Seg_1 / 2" angle="0"'));
  CheckPoint('D', 100, 0);
  CheckPoint('E', 0, -50);
  CheckPoint('F', 40, 0);
  CheckPoint('G', 50, 0);
  AssertEquals('one curve a segment read', 10, FPattern.ObjectCount);
  Import(FileOf(single('A', 0, 0) + single('B', 100, 0) + Curve('pathInteractive', '',
    '<pathPoint pSpline="1" angle1="180" length1="0" angle2="0" length2="20"/><pathPoint pSpline="2" angle1="180" length1="30" angle2="0" length2="0"/>') +
    Tool('endLine', 'D', 'basePoint="1" length="SplPath_A_B_Seg_2" angle="0"')));
  AssertEquals('no second segment', 1, Length(FReport.LeftOut));
end;

procedure TTestSeamlyPattern.TestCurveValues;
begin
  ImportCalculation(Hump + '<arc ' + ID_MARK + ' type="simple" center="1" radius="60" angle1="30" angle2="90"/>' +
    Tool('endLine', 'C', 'basePoint="1" length="C1LengthSpl_A_B * 2" angle="Angle1Spl_A_B"') +
    Tool('endLine', 'D', 'basePoint="1" length="RadiusArc_A_4" angle="Angle1Arc_A_4 + 60"') +
    Curve('simple', 'point1="1" point4="2" angle1="90" angle2="90" kAsm1="1" kAsm2="2" kCurve="1" duplicate="1"') +
    Tool('endLine', 'E', 'basePoint="1" length="C2LengthSpl_A_B_1 / 2" angle="0"'));
  CheckPoint('C', 0, -80);
  CheckPoint('D', 0, -60);
  CheckPoint('E', 39.052429, 0);
end;

procedure TTestSeamlyPattern.TestArcs;
begin
  ImportCalculation(single('A', 0, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="350" angle2="10"/>' +
    Tool('cutArc', 'B', 'arc="2" length="Arc_A_2 / 2"') + '<arc id="20" type="simple" center="1" radius="50" angle1="100 + 80" angle2="30 + 60"/>' +
    '<point id="21" type="cutArc" name="C" arc="20" length="Arc_A_20 / 2"/>' +
    '<point id="24" type="endLine" name="D" basePoint="1" length="Arc_A_22 / 3.14159265359" angle="0"/>');
  CheckPoint('B', 50, 0);
  // From the left round by the bottom to the top, 270 degrees
  CheckPoint('C', 35.355339, 35.355339);
  CheckPoint('D', 37.5, 0);
end;

procedure TTestSeamlyPattern.TestArcByLength;
begin
  ImportCalculation(single('A', 0, 0) + '<arc ' + ID_MARK + ' type="arcWithLength" center="1" radius="40 + 10" angle1="90" length="78.5398163397"/>' +
    Tool('cutArc', 'B', 'arc="2" length="Arc_A_2 / 2"'));
  CheckPoint('B', -35.355339, -35.355339);
end;

// As Seamly2D gives them: by length, from 0 to 360, and otherwise as written
procedure TTestSeamlyPattern.TestArcEndAngles;
begin
  ImportCalculation(single('A', 0, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="270" angle2="90"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="200 + 70" angle2="45 + 45"/>' +
    '<arc ' + ID_MARK + ' type="arcWithLength" center="1" radius="50" angle1="270" length="157.0796326795"/>' +
    Tool('endLine', 'B', 'basePoint="1" length="50" angle="Angle2Arc_A_2 / 2"') +
    Tool('endLine', 'C', 'basePoint="1" length="50" angle="Angle2Arc_A_3 / 2"') +
    Tool('endLine', 'D', 'basePoint="1" length="50" angle="Angle2Arc_A_4 / 2"'));
  CheckPoint('B', 35.355339, -35.355339);
  CheckPoint('C', 35.355339, -35.355339);
  CheckPoint('D', 35.355339, -35.355339);
end;

procedure TTestSeamlyPattern.TestFullCircle;
begin
  ImportCalculation(single('A', 0, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="0" angle2="360"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="1" radius="60" angle1="90" angle2="90"/>');
  AssertTrue(FPattern.FindObject('Arc_A_2') is TCircleObject);
  AssertTrue(FPattern.FindObject('Arc_A_3') is TCircleObject);
  CheckLines('notes', [Format(rsSeamlyFullCircle, ['Arc_A_3', '90'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestCurveCrossing;
begin
  ImportCalculation(Hump + single('C', 50, -100) + Tool('curveIntersectAxis', 'D', 'basePoint="4" curve="3" angle="270" typeLine="hair"') +
    Tool('curveIntersectAxis', 'E', 'basePoint="4" curve="3" angle="90" typeLine="none"') +
    '<point id="20" type="endLine" name="F" basePoint="1" length="Spl_A_D" angle="0"/>');
  CheckPoint('D', 50, -30);
  // Nothing is ahead, so it looks behind
  CheckPoint('E', 50, -30);
  CheckPoint('F', EdgeLength('Spl_A_B') / 2, 0);
  AssertEquals('C to D', 1, LineCount);
  ImportCalculation(single('A', 0, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="0" angle2="360"/>' +
    single('B', 30, 0) + Tool('curveIntersectAxis', 'C', 'basePoint="3" curve="2" angle="180" typeLine="none"') +
    Tool('curveIntersectAxis', 'D', 'basePoint="3" curve="2" angle="0" typeLine="none"'));
  CheckPoint('C', -50, 0);
  CheckPoint('D', 50, 0);
end;

procedure TTestSeamlyPattern.TestRotation;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 10, 0) + single('C', 20, 0) +
    Operation('rotation', 'center="1" angle="45 * 2" suffix="a1"', [2, 3]) +
    '<point id="20" type="endLine" name="D" basePoint="101" length="Line_A_Ca1" angle="0"/>');
  CheckPoint('Ba1', 0, -10);
  CheckPoint('Ca1', 0, -20);
  CheckPoint('D', 20, -10);
end;

procedure TTestSeamlyPattern.TestMove;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 10, 0) + Operation('moving', 'angle="90" length="50" suffix="a1"', [1, 2]));
  CheckPoint('Aa1', 0, -50);
  CheckPoint('Ba1', 10, -50);
  // It turns about A once that has moved
  ImportCalculation(single('A', 0, 0) + single('B', 10, 0) +
    Operation('moving', 'angle="0" length="100" rotationAngle="90" center="1" suffix="a1"', [1, 2]));
  CheckPoint('Aa1', 100, 0);
  CheckPoint('Ba1', 100, -10);
  ImportCalculation(single('A', 5, 0) + Operation('moving', 'angle="0" length="100" rotationAngle="0" center="0" suffix="a1"', [1]));
  CheckPoint('Aa1', 105, 0);
  Import(FileOf(single('A', 5, 0) + Operation('moving', 'angle="0" length="100" rotationAngle="9" center="0" suffix="a1"', [1])));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['operation 2', rsSeamlyNoMiddle])], FReport.LeftOut);
end;

procedure TTestSeamlyPattern.TestMirror;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 10, 10) + single('C', 30, 5) +
    Operation('flippingByLine', 'p1Line="1" p2Line="2" suffix="m"', [3]));
  CheckPoint('Cm', 5, 30);
  ImportCalculation(single('A', 10, 10) + single('C', 30, 5) + Operation('flippingByAxis', 'center="1" axisType="1" suffix="m"', [2]));
  CheckPoint('Cm', -10, 5);
  ImportCalculation(single('A', 10, 10) + single('C', 30, 5) + Operation('flippingByAxis', 'center="1" axisType="2" suffix="m"', [2]));
  CheckPoint('Cm', 30, 15);
end;

// A copied curve is cut, read and copied again as any other
procedure TTestSeamlyPattern.TestCopiedCurves;
begin
  ImportCalculation(Hump + Operation('rotation', 'center="1" angle="180" suffix="r"', [3]) +
    '<point id="20" type="cutSpline" name="C" spline="101" length="Spl_A_Br / 2"/>' +
    '<point id="23" type="endLine" name="D" basePoint="1" length="C1LengthSpl_A_Br" angle="0"/>' +
    '<point id="24" type="endLine" name="E" basePoint="1" length="Spl_A_C" angle="0"/>');
  CheckPoint('C', -50, 30);
  CheckPoint('D', 40, 0);
  CheckPoint('E', EdgeLength('Spl_A_B') / 2, 0);
  // A part of a cut can be copied
  ImportCalculation(Hump + Tool('cutSpline', 'C', 'spline="3" length="Spl_A_B / 2"') +
    '<point id="30" type="single" name="O" x="0" y="0"/>' + Operation('rotation', 'center="30" angle="180" suffix="r"', [5, 4]) +
    '<point id="40" type="endLine" name="D" basePoint="1" length="Spl_A_Cr" angle="0"/>');
  CheckPoint('Cr', -50, 30);
  CheckPoint('D', EdgeLength('Spl_A_B') / 2, 0);
end;

procedure TTestSeamlyPattern.TestCopyNames;
begin
  // Ba1 is drawn before the copy, so the copy takes the next free number
  Import(FileOf(single('A', 0, 0) + single('B', 10, 0) + single('Ba1', 1, 1) + single('Ш', 20, 0) +
    Operation('rotation', 'center="1" angle="90" suffix="a1"', [2, 4]) + '<point id="20" type="endLine" name="D" basePoint="1" length="Line_A_Шa1" angle="0"/>'));
  CheckPoint('Ba1', 1, 1);
  CheckPoint('Ba2', 0, -10);
  CheckPoint('Sha1', 0, -20);
  CheckPoint('D', 20, 0);
  AssertEquals('renamed', 3, Length(FReport.Renamed));
end;

procedure TTestSeamlyPattern.TestCopiesLeftOut;
begin
  Import(FileOf(single('A', 0, 0) + single('B', 10, 0) + '<elArc id="50" type="other" center="1"/>' +
    Operation('rotation', 'center="1" angle="90" suffix="a"', [2, 50]) + '<point id="60" type="cutArc" name="C" arc="102" length="5"/>'));
  CheckPoint('Ba', 0, -10);
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['ElArc_A_50', Format(rsSeamlyNoTool, ['other'])]),
    Format(rsSeamlyLeftOut, ['ElArc_A_50a', Format(rsSeamlyBuiltOn, ['ElArc_A_50'])]), Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, ['ElArc_A_50a'])])],
    FReport.LeftOut);
  // Without its centre nothing is copied, which is said once
  Import(FileOf(single('A', 0, 0) + single('B', 10, 0) + Operation('rotation', 'center="77" angle="90" suffix="a"', [1, 2]) +
    '<point id="60" type="endLine" name="C" basePoint="102" length="5" angle="0"/>'));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['operation 3', Format(rsSeamlyNoObject, ['77'])]),
    Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, ['Ba'])])], FReport.LeftOut);
end;

// More than one of our transforms can copy
procedure TTestSeamlyPattern.TestManyCopies;
const
  COPIED_COUNT = SOURCES_MAX_ITEMS + 20;
var
  Drawing, Saved, Err: string;
  Sources: array of integer;
  Index: integer;
begin
  Drawing := '';
  Sources := nil;
  SetLength(Sources, COPIED_COUNT);
  for Index := 0 to High(Sources) do
  begin
    Drawing := Drawing + Format('<point id="%d" type="single" name="P%d" x="%d" y="0"/>', [1000 + Index, Index, Index]);
    Sources[Index] := 1000 + Index;
  end;
  ImportCalculation(Drawing + Operation('rotation', 'center="1000" angle="90" suffix="a"', Sources));
  for Index := 0 to High(Sources) do
    CheckPoint(Format('P%da', [Index]), 0, -Index);
  Saved := SavePatternToText(FPattern);
  AssertTrue(LoadPatternFromText(FPattern, Saved, Err));
end;

procedure TTestSeamlyPattern.TestCurveNameGivesWay;
begin
  ImportCalculation(Hump + single('Spl_A_B', 5, 5) + Tool('endLine', 'C', 'basePoint="1" length="Spl_A_B" angle="0"'));
  CheckPoint('Spl_A_B', 5, 5);
  AssertTrue(FPattern.FindObject('Spl_A_B2') is TCurveObject);
  CheckPoint('C', EdgeLength('Spl_A_B2'), 0);
end;

procedure TTestSeamlyPattern.TestLines;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 40, -30) +
    Tool('height', 'D', 'basePoint="3" p1Line="1" p2Line="2" typeLine="none"') +
    '<line id="9" firstPoint="2" secondPoint="1" typeLine="hair"/><line id="10" firstPoint="1" secondPoint="3" lineType="solidLine"/>');
  AssertEquals(2, LineCount);
end;

procedure TTestSeamlyPattern.TestLineNameGivesWay;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + '<line id="9" firstPoint="1" secondPoint="2"/>' + single('Line_A_B', 5, 5));
  CheckPoint('Line_A_B', 5, 5);
  AssertEquals(1, LineCount);
end;

procedure TTestSeamlyPattern.TestVariables;
begin
  FPattern.Measurements := FSet;
  FSet.Add('waist_circumference', 800, '');
  Import(FileOf(Tool('single', 'A', 'x="#ease" y="#Прибавка"'), '0.7.4', 'cm',
    '<increment name="#ease" formula="waist_circ / 4" description="Room to move"/><increment name="#Прибавка" formula="#ease + 1"/>' +
    '<increment name="#bad" formula="Spl_A_B"/><increment name="#worse" formula="#bad * 2"/>'));
  CheckPoint('A', 200, 210);
  AssertEquals('Room to move', FPattern.FindVariable('ease').Description);
  CheckLines('renamed', ['#Прибавка -> #Pribavka', 'waist_circ -> @waist_circumference'], FReport.Renamed);
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['#bad', Format(rsSeamlyBuiltOn, ['Spl_A_B'])]),
    Format(rsSeamlyLeftOut, ['#worse', Format(rsSeamlyBuiltOn, [Format(rsSeamlyVariable, ['bad'])])])], FReport.LeftOut);
end;

// The keys are those the same names come to in a measurement file
procedure TTestSeamlyPattern.TestMeasurements;
begin
  FPattern.Measurements := FSet;
  FSet.Add('hip_circumference', 1000, '');
  FSet.Add('mine', 20, '');
  ImportCalculation(Tool('single', 'A', 'x="hip_circ" y="@mine"'));
  CheckPoint('A', 1000, 20);
  CheckLines('missing', [], FReport.Missing);
end;

procedure TTestSeamlyPattern.TestMeasurementsInOtherAlphabets;
var
  Err: string;
begin
  if not ImportSeamly('<smis><version>0.3.4</version><unit>mm</unit><body-measurements><m name="@Сб" value="10"/><m name="@Ст" value="20"/>' +
    '<m name="@腰" value="30"/></body-measurements></smis>', FCatalogue, FSet, FMeasured, Err) then
    Fail(Err);
  FPattern.Measurements := FSet;
  ImportCalculation(Tool('single', 'A', 'x="@Ст" y="@Сб"') + Tool('single', 'B', 'x="@腰" y="0"'));
  CheckPoint('A', 20, 10);
  CheckPoint('B', 30, 0);
  CheckLines('renamed', ['@Ст -> @St', '@Сб -> @Sb', '@腰 -> @m'], FReport.Renamed);
  CheckLines('notes', [], FReport.Notes);
end;

// Which of them a measurement file numbers depends on its order, so it is said
procedure TTestSeamlyPattern.TestMeasurementsWithOneKey;
begin
  Import(FileOf(Tool('single', 'A', 'x="@reach" y="@réach"')));
  CheckLines('missing', ['reach', 'reach2'], FReport.Missing);
  CheckLines('notes', [Format(rsSeamlyOneKey, ['@réach', '@reach', 'reach2'])], FReport.Notes);
end;

// They are names here already, so they stay, as in the patterns that use them
procedure TTestSeamlyPattern.TestMeasurementsWithNoLetters;
var
  Err: string;
begin
  if not ImportSeamly('<smis><version>0.3.4</version><unit>mm</unit><body-measurements><m name="@_1" value="10"/><m name="@_2" value="20"/>' +
    '</body-measurements></smis>', FCatalogue, FSet, FMeasured, Err) then
    Fail(Err);
  AssertTrue(Assigned(FSet.Find('_1')));
  AssertTrue(Assigned(FSet.Find('_2')));
  FPattern.Measurements := FSet;
  ImportCalculation(Tool('single', 'A', 'x="@_1" y="@_2"'));
  CheckPoint('A', 10, 20);
  CheckLines('renamed', [], FReport.Renamed);
end;

procedure TTestSeamlyPattern.TestMissingMeasurements;
begin
  Import(FileOf(Tool('single', 'A', 'x="hip_circ" y="@mine"'), '0.7.4', 'cm', '', 'people/sam.smis'));
  CheckLines('missing', ['hip_circumference', 'mine'], FReport.Missing);
  CheckLines('problems', [], FReport.Problems);
  AssertEquals('people/sam.smis', FReport.MeasurementFile);
  AssertEquals('left for the caller to name', '', FPattern.MeasurementFile);
end;

procedure TTestSeamlyPattern.TestTableHeight;
begin
  Import(FileOf(Tool('single', 'A', 'x="height" y="0"'), '0.7.4', 'mm', '', 'sizes.smms'));
  CheckLines('notes', [Format(rsSeamlyTableValue, ['height', 'height'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestCrossingWithoutMeasurements;
begin
  Import(FileOf(single('A', 0, 0) + single('B', 100, 0) + single('C', 0, -30) +
    Tool('pointOfContact', 'D', 'center="3" radius="@reach" firstPoint="1" secondPoint="2"')));
  CheckLines('notes', [Format(rsSeamlyFirstCrossing, ['D'])], FReport.Notes);
  FPattern.Measurements := FSet;
  FSet.Add('reach', 50, '');
  Import(FileOf(single('A', 0, 0) + single('B', 100, 0) + single('C', 0, -30) +
    Tool('pointOfContact', 'D', 'center="3" radius="@reach" firstPoint="1" secondPoint="2"')));
  CheckLines('notes', [], FReport.Notes);
  CheckPoint('D', 40, 0);
end;

procedure TTestSeamlyPattern.TestLeftOutWithWhatIsBuiltOnIt;
begin
  Import(FileOf(single('A', 0, 0) + '<elArc id="7" type="other" center="1"/>' + Tool('cutSpline', 'B', 'spline="7" length="1"') +
    Tool('endLine', 'C', 'basePoint="2" length="5" angle="0"') + Tool('endLine', 'D', 'basePoint="1" length="Line_A_C" angle="0"') +
    Tool('endLine', 'E', 'basePoint="1" length="5" angle="0"') + Tool('endLine', 'F', 'basePoint="77" length="5" angle="0"')));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['ElArc_A_7', Format(rsSeamlyNoTool, ['other'])]),
    Format(rsSeamlyLeftOut, ['B', Format(rsSeamlyBuiltOn, ['ElArc_A_7'])]), Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, ['B'])]),
    Format(rsSeamlyLeftOut, ['D', Format(rsSeamlyBuiltOn, ['C'])]), Format(rsSeamlyLeftOut, ['F', Format(rsSeamlyNoObject, ['77'])])], FReport.LeftOut);
  AssertEquals('A and E', 2, FPattern.ObjectCount);
  CheckPoint('E', 5, 0);
end;

procedure TTestSeamlyPattern.TestBadFormula;
begin
  Import(FileOf(single('A', 0, 0) + Tool('endLine', 'B', 'basePoint="1" length="Line_A_Z" angle="0"') + Tool('endLine', 'C', 'basePoint="1" angle="0"')));
  AssertEquals(2, Length(FReport.LeftOut));
  AssertTrue(FReport.LeftOut[0], FReport.LeftOut[0].StartsWith('B: its formula "Line_A_Z" cannot be read'));
  AssertTrue(FReport.LeftOut[1], FReport.LeftOut[1].StartsWith('C: its formula "" cannot be read'));
end;

// Two blocks may each have an A, and what is built on them says which by ID
procedure TTestSeamlyPattern.TestRepeatedNames;
var
  Text: string;
begin
  Text := FileOf(single('A', 0, 0));
  Text := StringReplace(Text, '</pattern>', '<draw name="Back"><calculation>' + single('A', 300, 0) + single('a', 340, 0) +
    Tool('endLine', 'B', 'basePoint="1" length="5" angle="0"') + Tool('endLine', 'C', 'basePoint="2" length="Line_A_a" angle="0"') +
    '</calculation></draw></pattern>', []);
  Import(Text);
  CheckLines('left out', [], FReport.LeftOut);
  CheckLines('renamed', ['A in Back -> A2', 'a in Back -> a3'], FReport.Renamed);
  CheckPoint('A2', 300, 0);
  CheckPoint('B', 5, 0);
  CheckPoint('C', 340, 0);
end;

procedure TTestSeamlyPattern.TestLeftOutNameIsNotAnEarlierOne;
begin
  Import(FileOf(single('A', 0, 0) + single('B', 10, 0) + Tool('triangle', 'B', '') + Tool('endLine', 'C', 'basePoint="1" length="Line_A_B" angle="0"')));
  AssertEquals(2, Length(FReport.LeftOut));
  AssertEquals(Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, ['B'])]), FReport.LeftOut[1]);
end;

// As when two draft blocks each have a curve from A to B
procedure TTestSeamlyPattern.TestLeftOutCurveIsNotAnEarlierOne;
const
  LATER: array[0..3] of string = (
    '<spline id="50" type="simple" point1="1" point4="2" angle1="?" angle2="90"/>',
    '<spline id="50" type="cubicBezier" point1="1" point2="1" point3="77" point4="2"/>',
    '<spline id="50" type="pathInteractive"><pathPoint pSpline="1" angle1="?"/><pathPoint pSpline="2"/></spline>',
    '<spline id="50" type="cubicBezierPath"><pathPoint pSpline="1"/><pathPoint pSpline="77"/><pathPoint pSpline="1"/><pathPoint pSpline="2"/></spline>');
  NAMES: array[0..3] of string = ('Spl_A_B', 'Spl_A_B', 'SplPath_A_B', 'SplPath_A_B');
var
  Index: integer;
begin
  for Index := 0 to High(LATER) do
  begin
    Import(FileOf(Hump + Curve('pathInteractive', '', '<pathPoint pSpline="1" angle1="180" length1="0" angle2="0" length2="20"/>' +
      '<pathPoint pSpline="2" angle1="180" length1="30" angle2="0" length2="0"/>') + LATER[Index] +
      Format('<point id="60" type="endLine" name="C" basePoint="1" length="%s" angle="0"/>', [NAMES[Index]])));
    AssertEquals(LATER[Index], 2, Length(FReport.LeftOut));
    AssertEquals(Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, [NAMES[Index]])]), FReport.LeftOut[1]);
  end;
end;

procedure TTestSeamlyPattern.TestLeftOutPartIsNotAnEarlierOne;
begin
  // A copy of a curve that was left out, after a copy of the same name
  Import(FileOf(Hump + Operation('moving', 'length="10" angle="0" suffix="_m"', [3]) +
    '<spline id="50" type="simple" point1="1" point4="2" angle1="?" angle2="90"/>' +
    '<operation id="51" type="moving" length="10" angle="0" suffix="_m"><source><item idObject="50"/></source>' +
    '<destination><item idObject="201"/></destination></operation>' +
    '<point id="60" type="endLine" name="C" basePoint="1" length="Spl_A_B_m" angle="0"/>'));
  AssertEquals(3, Length(FReport.LeftOut));
  AssertEquals(Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, ['Spl_A_B_m'])]), FReport.LeftOut[2]);
  Import(FileOf(Hump + Tool('cutSpline', 'C', 'spline="3" length="Spl_A_B / 2"') +
    '<point id="20" type="cutSpline" name="C" spline="3" length="?"/>' +
    '<point id="30" type="endLine" name="D" basePoint="1" length="Spl_A_C" angle="0"/>' +
    '<point id="31" type="cutSpline" name="E" spline="22" length="1"/>'));
  AssertEquals(3, Length(FReport.LeftOut));
  AssertEquals(Format(rsSeamlyLeftOut, ['D', Format(rsSeamlyBuiltOn, ['Spl_A_C'])]), FReport.LeftOut[1]);
  AssertEquals(Format(rsSeamlyLeftOut, ['E', Format(rsSeamlyBuiltOn, ['Spl_C_B'])]), FReport.LeftOut[2]);
end;

procedure TTestSeamlyPattern.TestSamePointTwice;
begin
  Import(FileOf(single('A', 0, 0) + Tool('height', 'B', 'basePoint="1" p1Line="1" p2Line="1"')));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['B', Format(rsSeamlySamePoint, ['A'])])], FReport.LeftOut);
end;

// Kept, so the user can put it right, and listed
procedure TTestSeamlyPattern.TestProblems;
begin
  Import(FileOf(single('A', 0, 0) + single('B', 100, 0) + single('C', 50, -30) +
    Tool('pointOfContact', 'D', 'center="3" radius="10" firstPoint="1" secondPoint="2"')));
  AssertTrue(FPattern.FindObject('D') is TCircleEdgePoint);
  AssertEquals(1, Length(FReport.Problems));
  AssertTrue(FReport.Problems[0], FReport.Problems[0].StartsWith('D '));
  CheckLines('notes', [], FReport.Notes);
end;

// The right angle is ahead along the axis, whichever way a line on it was drawn
procedure TTestSeamlyPattern.TestTriangle;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + single('C', 50, -10) + single('D', 50, 10) +
    Tool('triangle', 'E', 'axisP1="3" axisP2="4" firstPoint="1" secondPoint="2"') +
    Tool('triangle', 'F', 'axisP1="4" axisP2="3" firstPoint="1" secondPoint="2"'));
  CheckPoint('E', 50, 50);
  CheckPoint('F', 50, -50);
end;

// A dart with legs 20 mm apart each side of 100, 0, and its tip 50 mm down. Once
// its first point is on the crossing, the second is as far from the tip.
procedure TTestSeamlyPattern.TestTrueDarts;
const
  ENDS = ' dartP1="3" dartP2="4" dartP3="5" point1="20" point2="21" name1="%s" name2="G" />';
  BASE = '<point id="19" type="trueDarts" baseLineP1="1" baseLineP2="2"';
var
  Points: string;
  Tip, First, Second: TVec2;
begin
  Points := single('A', 0, 0) + single('B', 200, 0) + single('C', 90, 0) + single('D', 100, 50) + single('E', 110, 0);
  ImportCalculation(Points + Format(BASE + ENDS, ['F']) + Tool('endLine', 'H', 'basePoint="20" length="Line_F_G" angle="0"'));
  Tip := TPointObject(FPattern.FindObject('D')).Position;
  First := TPointObject(FPattern.FindObject('F')).Position;
  Second := TPointObject(FPattern.FindObject('G')).Position;
  AssertEquals('as far from the tip', Distance(Tip, First), Distance(Tip, Second), LOOSE_TOLERANCE);
  AssertEquals('a mirror image', 200, First.X + Second.X, LOOSE_TOLERANCE);
  AssertEquals('on the leg', 0, Cross(First - Tip, Vec2(90, 0) - Tip), LOOSE_TOLERANCE);
  // B turned as the dart closes, 22.62 degrees about D, is in line with A and F
  AssertEquals('in line once closed', 0, Cross(First, Tip + Vec2(100 * 12 / 13 - 50 * 5 / 13, -50 * 12 / 13 - 100 * 5 / 13)), LOOSE_TOLERANCE);
  // Our names, and a dart left out with what is built on it
  Import(FileOf(Points + Format(BASE + ENDS, ['А''']) + Tool('endLine', 'H', 'basePoint="20" length="1" angle="0"')));
  AssertTrue(FPattern.FindObject('A_') is TPointObject);
  Import(FileOf(Points + Format(StringReplace(BASE, 'baseLineP1="1"', 'baseLineP1="77"', []) + ENDS, ['F']) +
    Tool('endLine', 'H', 'basePoint="21" length="1" angle="0"')));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['F, G', Format(rsSeamlyNoObject, ['77'])]),
    Format(rsSeamlyLeftOut, ['H', Format(rsSeamlyBuiltOn, ['G'])])], FReport.LeftOut);
end;

// From 50 mm away to a circle of 30 mm: 40 mm, and 32 of them along the line
procedure TTestSeamlyPattern.TestTangents;
const
  ON_CIRCLE = 'cCenter="1" cRadius="Line_A_B * 0.6" tangent="2" crossPoint="%d"';
  ON_ARC = 'arc="%d" tangent="2" crossPoint="%d"';
begin
  ImportCalculation(single('A', 0, 0) + single('B', 50, 0) + Tool('pointFromCircleAndTangent', 'C', Format(ON_CIRCLE, [1])) +
    Tool('pointFromCircleAndTangent', 'D', Format(ON_CIRCLE, [2])) + '<arc id="20" type="simple" center="1" radius="30" angle1="0" angle2="360"/>' +
    '<arc id="21" type="simple" center="1" radius="30" angle1="180" angle2="0"/>' + Tool('pointFromArcAndTangent', 'E', Format(ON_ARC, [20, 1])) +
    Tool('pointFromArcAndTangent', 'F', Format(ON_ARC, [20, 2])) + Tool('pointFromArcAndTangent', 'G', Format(ON_ARC, [21, 1])) +
    Tool('pointFromArcAndTangent', 'H', Format(ON_ARC, [21, 2])));
  // Going from B to A, the right is up
  CheckPoint('C', 18, -24);
  CheckPoint('D', 18, 24);
  CheckPoint('E', 18, -24);
  CheckPoint('F', 18, 24);
  CheckPoint('G', 18, 24);
  CheckPoint('H', 18, 24);
end;

procedure TTestSeamlyPattern.TestArcCrossings;
const
  TWO_ARCS = 'firstArc="3" secondArc="%d" crossPoint="%d"';
begin
  ImportCalculation(single('A', 0, 0) + single('B', 80, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="0" angle2="360"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="2" radius="50" angle1="0" angle2="360"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="2" radius="50" angle1="90" angle2="180"/>' +
    Tool('pointOfIntersectionArcs', 'C', Format(TWO_ARCS, [4, 1])) + Tool('pointOfIntersectionArcs', 'D', Format(TWO_ARCS, [4, 2])) +
    Tool('pointOfIntersectionArcs', 'E', Format(TWO_ARCS, [5, 1])));
  CheckPoint('C', 40, 30);
  CheckPoint('D', 40, -30);
  CheckPoint('E', 40, -30);
end;

procedure TTestSeamlyPattern.TestCurvesCrossing;
const
  CURVES = 'curve1="4" curve2="3" vCrossPoint="%d" hCrossPoint="%d"';
begin
  // One above the other, and then side by side
  ImportCalculation(single('O', 0, 0) + single('P', 30, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="0" angle2="360"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="2" radius="50" angle1="0" angle2="360"/>' +
    Tool('pointOfIntersectionCurves', 'C', Format(CURVES, [1, 1])) + Tool('pointOfIntersectionCurves', 'D', Format(CURVES, [2, 1])));
  CheckPoint('C', 15, -47.696960);
  CheckPoint('D', 15, 47.696960);
  ImportCalculation(single('O', 0, 0) + single('P', 0, 30) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="50" angle1="0" angle2="360"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="2" radius="50" angle1="0" angle2="360"/>' +
    Tool('pointOfIntersectionCurves', 'C', Format(CURVES, [1, 1])) + Tool('pointOfIntersectionCurves', 'D', Format(CURVES, [1, 2])));
  CheckPoint('C', -47.696960, 15);
  CheckPoint('D', 47.696960, 15);
end;

procedure TTestSeamlyPattern.TestCrossingsWithoutMeasurements;
begin
  Import(FileOf(single('A', 0, 0) + single('B', 80, 0) + '<arc ' + ID_MARK + ' type="simple" center="1" radius="waist_circ" angle1="0" angle2="360"/>' +
    '<arc ' + ID_MARK + ' type="simple" center="2" radius="50" angle1="0" angle2="360"/>' +
    Tool('pointOfIntersectionArcs', 'C', 'firstArc="3" secondArc="4" crossPoint="2"')));
  CheckLines('notes', [Format(rsSeamlySeveralCrossings, ['C'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestCurveCrossingWithoutMeasurements;
begin
  Import(FileOf(Hump + single('C', 50, -100) + Tool('curveIntersectAxis', 'D', 'basePoint="4" curve="3" angle="@turn" typeLine="none"')));
  CheckLines('notes', [Format(rsSeamlyNearestCrossing, ['D', 'Spl_A_B'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestCutWithoutMeasurements;
begin
  Import(FileOf(Hump + Tool('cutSpline', 'C', 'spline="3" length="@reach"') + Tool('cutSpline', 'D', 'spline="3" length="20"')));
  CheckLines('notes', [Format(rsSeamlyUnsureCut, ['C', 'Spl_A_B'])], FReport.Notes);
end;

function TTestSeamlyPattern.Ellipse(const Angles: string): string;
begin
  Result := single('A', 10, 20) + '<elArc id="20" type="simple" center="1" radius1="40" radius2="20" ' + Angles + '/>';
end;

procedure TTestSeamlyPattern.CheckEllipse(AStart, AEnd: double; Rotation: double);
const
  SAMPLES = 50;
var
  Edge: TEdgeObject;
  Index: integer;
  Away: TVec2;
  Along, Across: double;

  function DirectionOf(const Place: TVec2): double;
  begin
    Result := NormalizeAngle(AngleBetween(Vec2(10, 20), Place) - Rotation);
  end;

begin
  Edge := TEdgeObject(FPattern.FindObject('ElArc_A_20'));
  AssertEquals(Edge.Message, Ord(esValid), Ord(Edge.State));
  AssertEquals('start', AStart, DirectionOf(Edge.PointAtLength(0)), LOOSE_TOLERANCE);
  AssertEquals('end', AEnd, DirectionOf(Edge.PointAtLength(Edge.Length)), LOOSE_TOLERANCE);
  for Index := 0 to SAMPLES do
  begin
    Away := RotatePoint(Edge.PointAtLength(Edge.Length * Index / SAMPLES), Vec2(10, 20), -Rotation) - Vec2(10, 20);
    Along := Away.X / 40;
    Across := Away.Y / 20;
    // Within 0.03% of the ellipse
    AssertEquals('on the ellipse', 1, Sqrt(Along * Along + Across * Across), 0.0003);
  end;
end;

procedure TTestSeamlyPattern.TestEllipse;
var
  Arc: TEdgeObject;
begin
  ImportCalculation(Ellipse('angle1="0" angle2="360" rotationAngle="0"') +
    '<point id="30" type="endLine" name="B" basePoint="1" length="ElArc_A_20" angle="Radius1ElArc_A_20 + Radius2ElArc_A_20"/>');
  CheckEllipse(0, 0, 0);
  Arc := TEdgeObject(FPattern.FindObject('ElArc_A_20'));
  AssertTrue('closed', Arc.IsClosed);
  // The ellipse's own, from its series
  AssertEquals(193.7690, Arc.Length, 0.05);
  CheckPoint('B', 10 + Arc.Length / 2, 20 - Arc.Length * Sqrt(3) / 2);
  AssertEquals('A, B and the four points of the axes, and the curve', 7, FPattern.ObjectCount);
  CheckLines('notes', [], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestEllipseParts;
begin
  ImportCalculation(Ellipse('angle1="270" angle2="90" rotationAngle="30"'));
  CheckEllipse(270, 90, 30);
  // No rotation in some files, and angles that are not on the axes
  ImportCalculation(Ellipse('angle1="30" angle2="200"'));
  CheckEllipse(30, 200, 0);
  CheckLines('notes', [Format(rsSeamlyEllipseStart, ['ElArc_A_20', '30'])], FReport.Notes);
  ImportCalculation(single('Z', 0, 0).Replace(ID_MARK, 'id="40"') + single('Y', 10, 0).Replace(ID_MARK, 'id="41"') +
    Ellipse('angle1="0" angle2="120 + AngleLine_Z_Y" rotationAngle="AngleLine_Z_Y - 15"').Replace(ID_MARK, 'id="1"'));
  CheckEllipse(0, 120, -15);
  ImportCalculation(Ellipse('angle1="45" angle2="45"'));
  CheckEllipse(45, 45, 0);
end;

// It is one edge, so a piece and a cut use it as any curve
procedure TTestSeamlyPattern.TestEllipseInPiece;
begin
  ImportPieces(Ellipse('angle1="0" angle2="360"').Replace('id="20"', 'id="2"'), Piece(Node(2, '', 'NodeElArc')));
  AssertEquals(PI * 40 * 20, PieceNamed('Front').Area, 3);
end;

procedure TTestSeamlyPattern.TestNotes;
begin
  Import(StringReplace(FileOf(single('A', 0, 0)), '<description/><notes/>', '<description>A skirt</description><notes>' +
    StringOfChar('n', NOTES_MAX_LENGTH) + '</notes>', []));
  AssertTrue(FPattern.Notes.StartsWith('A skirt' + LineEnding + LineEnding + 'nnn'));
  AssertEquals(NOTES_MAX_LENGTH, Length(FPattern.Notes));
  CheckLines('notes', [Format(rsSeamlyShortened, [rsSeamlyPatternNotes, NOTES_MAX_LENGTH])], FReport.Notes);
end;

// Each object has its modeling copy, whose ID is 200 more
function TTestSeamlyPattern.Square: string;
begin
  Result := single('A', 0, 0) + single('B', 100, 0) + single('C', 100, 100) + single('D', 0, 100);
end;

function TTestSeamlyPattern.Node(Id: integer; const Attributes, Kind: string): string;
begin
  Result := Format('<node type="%s" idObject="%d" %s/>', [Kind, 200 + Id, Attributes]);
end;

function TTestSeamlyPattern.Corners: string;
begin
  Result := Node(1) + Node(2) + Node(3) + Node(4);
end;

function TTestSeamlyPattern.Piece(const Nodes, Attributes, Inside: string): string;
begin
  Result := Format('<piece id="900" name="Front" version="2" width="10" %s>%s<nodes>%s</nodes></piece>', [Attributes, Inside, Nodes]);
end;

procedure TTestSeamlyPattern.ImportPieces(const Calculation, Pieces, Paths: string);
var
  Text, Modeling: string;
  Index: integer;
begin
  Modeling := '';
  for Index := 1 to 20 do
    Modeling := Modeling + Format('<point id="%d" idObject="%d" type="modeling"/>', [200 + Index, Index]);
  Text := StringReplace(FileOf(Calculation), '<modeling/>', '<modeling>' + Modeling + Paths + '</modeling>', []);
  Import(StringReplace(Text, '<pieces/>', '<pieces>' + Pieces + '</pieces>', []));
  CheckLines('problems', [], FReport.Problems);
end;

function TTestSeamlyPattern.PieceNamed(const Name: string): TPieceObject;
begin
  AssertTrue(Name + ' is a piece', FPattern.FindObject(Name) is TPieceObject);
  Result := TPieceObject(FPattern.FindObject(Name));
  AssertEquals(Result.Message, Ord(esValid), Ord(Result.State));
end;

function TTestSeamlyPattern.OutlineText(APiece: TPieceObject): string;
var
  Entry: TPieceEdge;
begin
  Result := '';
  for Entry in APiece.Path do
    Result := Result + ' ' + FPattern.FindNode(Entry.EdgeKey).DisplayName + Copy('~', 1, Ord(Entry.Reversed));
  Result := Trim(Result);
end;

procedure TTestSeamlyPattern.TestPiece;
var
  Front: TPieceObject;
begin
  ImportPieces(Square + '<line id="9" firstPoint="2" secondPoint="1"/>', Piece(Corners, 'seamAllowance="1"'));
  CheckLines('left out', [], FReport.LeftOut);
  CheckLines('notes', [], FReport.Notes);
  Front := PieceNamed('Front');
  AssertEquals('the drawn line, and three added', 'Line_B_A~ Line_B_C Line_C_D Line_D_A', OutlineText(Front));
  AssertEquals(10000, Front.Area, 0.01);
  AssertEquals('allowance', 120 * 120, Abs(SignedArea(Front.CutLine)), 0.01);
  AssertEquals('outline', Ord(erOutline), Ord(TEdgeObject(FPattern.FindObject('Line_B_A')).Role));
  AssertEquals('upright, as any new piece', Ord(gkAngle), Ord(Front.GrainKind));
end;

// Off, and off by being left out; and in a file before 0.4.0, where the nodes
// are the piece's own children
procedure TTestSeamlyPattern.TestPieceAllowanceOff;
begin
  ImportPieces(Square, Piece(Corners, 'seamAllowance="0"'));
  AssertEquals(10000, Abs(SignedArea(PieceNamed('Front').CutLine)), 0.01);
  ImportPieces(Square, Piece(Corners));
  AssertEquals(10000, Abs(SignedArea(PieceNamed('Front').CutLine)), 0.01);
  ImportPieces(Square, Piece(Corners, 'seamAllowance="1" seamAllowanceBuiltIn="1"'));
  AssertEquals(10000, Abs(SignedArea(PieceNamed('Front').CutLine)), 0.01);
  CheckLines('notes', [Format(rsSeamlyBuiltInAllowance, ['Front'])], FReport.Notes);
  ImportPieces(Square, '<detail id="900" name="Front" supplement="1" closed="1" width="10">' + Corners + '</detail>');
  AssertEquals(14400, Abs(SignedArea(PieceNamed('Front').CutLine)), 0.01);
end;

// The side after a node with a width of its own, and the one before it
procedure TTestSeamlyPattern.TestPieceEdgeWidths;
var
  Front: TPieceObject;
begin
  ImportPieces(Square, Piece(Node(1, 'before="0" after="20"') + Node(2, 'before="20" after="currentSeamAllowance * 3"') +
    Node(3, 'after="-1" before="5"') + Node(4, 'before="currentSeamAllowance"'), 'seamAllowance="true"'));
  Front := PieceNamed('Front');
  AssertEquals('20', FPattern.FormulaText(Front, Front.OverrideField(0)));
  AssertEquals('(10) * 3', FPattern.FormulaText(Front, Front.OverrideField(1)));
  AssertFalse('the piece''s own', Front.HasOverride(2));
  AssertFalse('the first of two', Front.HasOverride(3));
  CheckLines('notes', [Format(rsSeamlyTwoWidths, ['Front', 'Line_B_C', 'currentSeamAllowance * 3', '5']),
    Format(rsSeamlyTwoWidths, ['Front', 'Line_D_A', '10', '0'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestPieceBadWidth;
begin
  ImportPieces(Square, Piece(Node(1, 'after="Line_A_Z"') + Node(2) + Node(3) + Node(4), 'seamAllowance="1"'));
  AssertEquals(14400, Abs(SignedArea(PieceNamed('Front').CutLine)), 0.01);
  AssertEquals(1, Length(FReport.LeftOut));
  AssertTrue(FReport.LeftOut[0], FReport.LeftOut[0].StartsWith(Format(rsSeamlyAllowanceOf, ['Front'])));
end;

procedure TTestSeamlyPattern.TestPieceCurves;
begin
  // The curve from A to B, run backwards
  ImportPieces(Hump + single('C', 100, 100) + single('D', 0, 100), Piece(Node(2) + Node(3, 'reverse="1"', 'NodeSpline') + Node(1) + Node(5) + Node(4)));
  AssertEquals('Spl_A_B~ Line_A_D Line_D_C Line_C_B', OutlineText(PieceNamed('Front')));
  // One of the two parts of a cut curve, which have the IDs after the cut's
  ImportPieces(Hump + Tool('cutSpline', 'P', 'spline="3" length="50"') + StringReplace(single('D', 0, 100), ID_MARK, 'id="9"', []),
    Piece(Node(1) + Node(5, '', 'NodeSpline') + Node(4) + Node(9)));
  AssertEquals('Spl_A_P Line_P_D Line_D_A', OutlineText(PieceNamed('Front')));
end;

// Where a node lies on the curve next to it, theirs uses the curve only from there
procedure TTestSeamlyPattern.TestPieceTrimsCurve;
const
  PARTS = 'Line_A_P Spl_P_Q Line_Q_A';
var
  Cuts: string;
begin
  Cuts := Hump + Tool('cutSpline', 'P', 'spline="3" length="20"') + Tool('cutSpline', 'Q', 'spline="3" length="100"');
  ImportPieces(Cuts, Piece(Node(1) + Node(4) + Node(3, '', 'NodeSpline') + Node(5)));
  AssertEquals(PARTS, OutlineText(PieceNamed('Front')));
  ImportPieces(Cuts, Piece(Node(1) + Node(5) + Node(3, 'reverse="1"', 'NodeSpline') + Node(4)));
  AssertEquals('Line_Q_A~ Spl_P_Q~ Line_A_P~', StringReplace(StringReplace(OutlineText(PieceNamed('Front')), 'Line_A_Q', 'Line_Q_A~', []),
    'Line_P_A', 'Line_A_P~', []));
end;

// An arc has no points at its ends, so one is made where a side starts there
procedure TTestSeamlyPattern.TestPieceArc;
var
  Front: TPieceObject;
begin
  ImportPieces(single('O', 0, 0) + '<arc id="2" type="simple" center="1" radius="100" angle1="0" angle2="90"/>',
    Piece(Node(1) + Node(2, '', 'NodeArc')));
  Front := PieceNamed('Front');
  AssertEquals(3, Length(Front.Path));
  AssertEquals(PI * 100 * 100 / 4, Front.Area, 5);
end;

procedure TTestSeamlyPattern.TestPieceExcludedAndRepeatedNodes;
begin
  ImportPieces(Square + single('E', 50, 50), Piece(Node(1) + Node(1) + Node(2) + Node(5, 'excluded="1"') + Node(3) + Node(4)));
  AssertEquals('Line_A_B Line_B_C Line_C_D Line_D_A', OutlineText(PieceNamed('Front')));
end;

procedure TTestSeamlyPattern.TestPieceLeftOut;
begin
  ImportPieces(Square + Tool('unheardOf', 'E', ''), Piece(Corners + Node(5)) + Piece(Corners + Node(19)) + Piece(Node(1) + Node(2)) +
    Piece(Corners + Node(50)) + Piece(Corners + Node(51)), '<point id="251" idObject="777" type="modeling" idTool="3"/>');
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['E', Format(rsSeamlyNoTool, ['unheardOf'])]),
    Format(rsSeamlyLeftOut, ['Front', Format(rsSeamlyBuiltOn, ['E'])]),
    Format(rsSeamlyLeftOut, ['Front', Format(rsSeamlyNoObject, ['19'])]),
    Format(rsSeamlyLeftOut, ['Front', Format(rsSeamlyNoObject, ['250'])]),
    Format(rsSeamlyLeftOut, ['Front', rsSeamlyUnited]),
    Format(rsSeamlyLeftOut, ['Front', Format(rsPatternPieceRepeats, ['Line_A_B'])])], FReport.LeftOut);
end;

procedure TTestSeamlyPattern.TestTooManyPiecesAndNodes;
const
  MANY = 200000;
var
  Long: string;
begin
  Long := StringReplace(StringOfChar('*', PATH_MAX_ITEMS + 1), '*', Node(1), [rfReplaceAll]);
  ImportPieces(Square, Piece(Long) + Piece(Corners));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['Front', Format(rsSeamlyPieceTooLong, [PATH_MAX_ITEMS])])], FReport.LeftOut);
  PieceNamed('Front');
  ImportPieces(Square, StringReplace(StringOfChar('*', MANY), '*', '<piece/>', [rfReplaceAll]));
  AssertTrue('the report is kept short', Length(FReport.LeftOut) < MANY);
end;

// What was cut short was left out, so the report never says all of it is here
procedure TTestSeamlyPattern.TestTooManyVariables;
var
  Increments: string;
  Index: integer;
begin
  Increments := '';
  for Index := 1 to VARIABLES_MAX_ITEMS + 1 do
    Increments := Increments + Format('<increment name="#v%d" formula="1"/>', [Index]);
  Import(FileOf('', '0.7.4', 'mm', Increments));
  CheckLines('left out', [rsSeamlyPatternFull], FReport.LeftOut);
  CheckLines('notes', [], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestPieceNames;
begin
  ImportPieces(Square, Piece(Corners) + Piece(Corners) + Piece(Corners).Replace('"Front"', '"Спинка 1"') + Piece(Corners).Replace('"Front"', '""') +
    Piece(Corners).Replace('"Front"', '"A"'));
  PieceNamed('Front');
  PieceNamed('Front2');
  PieceNamed('Spinka_1');
  PieceNamed('Piece');
  PieceNamed('A2');
  CheckLines('renamed', ['Front -> Front2', 'Спинка 1 -> Spinka_1', 'piece 900 -> Piece', 'A -> A2'], FReport.Renamed);
end;

procedure TTestSeamlyPattern.TestPieceNotches;
var
  Front: TPieceObject;
begin
  ImportPieces(Square, Piece(Node(1, 'notch="true"') + Node(2, 'notch="false"') + Node(3, 'passmark="1"') + Node(4, 'notch="1" showNotch="false"')));
  Front := PieceNamed('Front');
  AssertEquals(2, Length(Front.Notches));
  AssertEquals('A', FPattern.FindNode(Front.Notches[0].PointKey).DisplayName);
  AssertEquals('C', FPattern.FindNode(Front.Notches[1].PointKey).DisplayName);
end;

procedure TTestSeamlyPattern.TestPieceGrainline;
var
  Front: TPieceObject;
begin
  ImportPieces(Square, Piece(Corners, '', '<grainline visible="true" rotation="AngleLine_A_C" length="5"/>'));
  Front := PieceNamed('Front');
  AssertEquals('direction(A, C)', FPattern.FormulaText(Front, GRAIN_ANGLE_FIELD));
  ImportPieces(Square, Piece(Corners, '', '<grainline visible="true" rotation="90" topAnchor="201" bottomAnchor="203"/>'));
  Front := PieceNamed('Front');
  AssertEquals(Ord(gkPoints), Ord(Front.GrainKind));
  AssertEquals('C', FPattern.FindNode(Front.GrainStartKey).DisplayName);
  AssertEquals('A', FPattern.FindNode(Front.GrainEndKey).DisplayName);
  ImportPieces(Square, Piece(Corners, '', '<grainline visible="false" rotation="45"/>'));
  AssertEquals('90', FPattern.FormulaText(PieceNamed('Front'), GRAIN_ANGLE_FIELD));
end;

procedure TTestSeamlyPattern.TestPieceInternalPaths;
var
  Front: TPieceObject;
  Paths: string;
begin
  Paths := '<path id="301" type="2" name="Pocket"><nodes>' + Node(5) + Node(6) + Node(7) + '</nodes></path>' +
    '<path id="302" type="2" name="Slit" cut="1"><nodes>' + Node(5) + Node(7) + '</nodes></path>' +
    '<path id="303" type="2" name="Side"><nodes>' + Node(1) + Node(2) + '</nodes></path>';
  ImportPieces(Square + single('E', 20, 20) + single('F', 40, 20) + single('G', 40, 40), Piece(Corners, '',
    '<iPaths><record path="301"/><record path="302"/><record path="303"/></iPaths><csa><record path="301"/></csa>'), Paths);
  Front := PieceNamed('Front');
  AssertEquals('not closed', 3, Length(Front.Markings));
  AssertEquals(Ord(erPlacement), Ord(TEdgeObject(FPattern.FindObject('Line_E_F')).Role));
  AssertEquals(Ord(erCut), Ord(TEdgeObject(FPattern.FindObject('Line_E_G')).Role));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['Front', rsSeamlyCustomAllowance]),
    Format(rsSeamlyLeftOut, ['Side', Format(rsSeamlyPathOnOutline, ['Line_A_B'])])], FReport.LeftOut);
end;

procedure TTestSeamlyPattern.TestPieceCut;
var
  Front: TPieceObject;

  procedure Check(const Data, Material: string; Count: integer; const Notes: array of string);
  begin
    ImportPieces(Square, Piece(Corners, '', Data));
    Front := PieceNamed('Front');
    AssertEquals(Data, Material, FPattern.MaterialOf(Front).Name);
    AssertEquals(Data, Count, Front.CutCount);
    CheckLines('notes', Notes, FReport.Notes);
  end;

begin
  Check('<data quantity="4" onFold="true"/>', 'Main', 4, [Format(rsSeamlyOnFold, ['Front'])]);
  Check('<data quantity="0"/>', 'Main', 1, []);
  Check('<data><mcp cutNumber="2" material="0" placement="0"/></data>', 'Fabric', 2, []);
  AssertEquals('the first is renamed', 1, FPattern.MaterialCount);
  Check('<data><mcp cutNumber="1" material="1" placement="1"/></data>', 'Lining', 1, [Format(rsSeamlyOnFold, ['Front'])]);
  Check('<data><mcp cutNumber="1" material="4" userDef="Felt 2"/><mcp cutNumber="1" material="3"/></data>', 'Felt_2', 1,
    [Format(rsSeamlyMoreMaterials, ['Front', 'Felt_2'])]);
end;

// Nothing says where an arc ends until the pattern has its measurements
procedure TTestSeamlyPattern.TestPieceWithoutMeasurements;
begin
  ImportPieces(single('A', 0, 0) + Tool('endLine', 'B', 'basePoint="1" length="waist_circ" angle="0"') +
    Tool('endLine', 'C', 'basePoint="1" length="waist_circ" angle="90"') +
    Curve('simpleInteractive', 'point1="2" point4="3" angle1="90" length1="40" angle2="0" length2="40"'),
    Piece(Node(1) + Node(2) + Node(4, '', 'NodeSpline') + Node(3)));
  AssertTrue(FPattern.FindObject('Front') is TPieceObject);
  AssertEquals('Line_A_B Spl_B_C Line_C_A', OutlineText(TPieceObject(FPattern.FindObject('Front'))));
  CheckLines('notes', [], FReport.Notes);
  ImportPieces(single('O', 0, 0) + single('P', 50, 0) + '<arc id="3" type="simple" center="1" radius="waist_circ" angle1="0" angle2="90"/>',
    Piece(Node(1) + Node(2) + Node(3, '', 'NodeArc')));
  CheckLines('notes', [Format(rsSeamlyUnsureOutline, ['Front'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestSavesAndLoads;
var
  Err: string;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) + Tool('normal', 'C', 'firstPoint="1" secondPoint="2" length="Line_A_B / 2" angle="0"'));
  if not LoadPatternFromText(FPattern, SavePatternToText(FPattern), Err) then
    Fail(Err);
  FPattern.Evaluate;
  CheckPoint('C', 0, -50);
end;

procedure TTestSeamlyPattern.TestRefusedFiles;
begin
  CheckRefused('', 'could not be read');
  CheckRefused('<pattern><version>0.7.4</version>', 'could not be read');
  CheckRefused('<smis><version>0.3.4</version></smis>', rsSeamlyNotPattern);
  CheckRefused('<pattern/>', rsSeamlyNotPattern);
  CheckRefused(FileOf('', '0.1.4'), Format(rsSeamlyTooOld, ['0.1.4', '0.2.0']));
  Import(FileOf('', '0.9.0'));
  CheckLines('notes', [Format(rsSeamlyPatternNewer, ['0.9.0'])], FReport.Notes);
end;

procedure TTestSeamlyPattern.TestValentina;
begin
  Import(StringReplace(FileOf(single('A', 1, 2), '0.6.0'), 'Seamly2D', 'Valentina', []));
  CheckPoint('A', 1, 2);
  CheckRefused(StringReplace(FileOf('', '0.8.8'), 'Seamly2D', 'Valentina', []), Format(rsSeamlyValentina, ['0.8.8', '0.6.0']));
end;

// Neither other files nor memory or stack without end
procedure TTestSeamlyPattern.TestHostileFiles;
const
  LEVELS = 1000000;
var
  Deep, Err: string;
begin
  CheckRefused('<!DOCTYPE pattern [<!ENTITY a SYSTEM "file:///etc/hostname">]><pattern><version>&a;</version></pattern>', 'could not be read');
  Deep := '<pattern>' + StringReplace(StringOfChar('*', LEVELS), '*', '<a>', [rfReplaceAll]);
  CheckRefused(Deep, 'deep');
  AssertFalse(ImportSeamly(Deep, FCatalogue, FSet, FMeasured, Err));
  AssertTrue(Err, Pos('deep', Err) > 0);
  // <!--> begins a comment and does not end it
  Deep := '<pattern><!-->' + DupeString('</a>', LEVELS) + '-->' + DupeString('<a>', LEVELS);
  CheckRefused(Deep, 'deep');
  // Marks in comments and values open nothing
  Import(StringReplace(FileOf(single('A', 1, 2)), '<notes/>', '<notes a="&lt;>"/><!--' + StringReplace(StringOfChar('*', 500),
    '*', '<a>', [rfReplaceAll]) + '-->', []));
  CheckPoint('A', 1, 2);
end;

// More than a measurement file can hold, and all of them m in our letters
procedure TTestSeamlyPattern.TestManyMeasurements;
const
  FIRST_LETTER = $4E00;
var
  Tools, Line: string;
  Index: integer;
  Found: boolean;
begin
  Tools := single('A', 0, 0);
  for Index := 0 to MEASUREMENTS_MAX_ITEMS do
    Tools := Tools + Tool('endLine', 'B' + IntToStr(Index), 'basePoint="1" angle="0" length="@' +
      UTF8Encode(unicodestring(widechar(FIRST_LETTER + Index))) + '"');
  Import(Numbered(FileOf(Tools)));
  AssertEquals('measurements', MEASUREMENTS_MAX_ITEMS, Length(FReport.Missing));
  Found := False;
  for Line in FReport.LeftOut do
    Found := Found or (Pos('B' + IntToStr(MEASUREMENTS_MAX_ITEMS), Line) = 1);
  AssertTrue('the last is left out', Found);
end;

// A name is repeated for all that is built on it, so a long one is cut short
procedure TTestSeamlyPattern.TestLongNames;
const
  LONG = 100000;
  LINE_MAX = 2000;

  procedure CheckShort(const Lines: TStringArray);
  var
    Line: string;
  begin
    AssertTrue('something is said', Length(Lines) > 0);
    for Line in Lines do
      AssertTrue(Copy(Line, 1, 40), Length(Line) < LINE_MAX);
  end;

begin
  // Copies that cannot be made, then ones that can
  Import(Numbered(FileOf(single('A', 0, 0) + single('B', 9, 9) + Operation('rotation', 'center="1" angle="?" suffix="' +
    StringOfChar('x', LONG) + '"', [1, 2]))));
  CheckShort(FReport.LeftOut);
  Import(Numbered(FileOf(single('A', 0, 0) + single('B', 9, 9) + Operation('rotation', 'center="1" angle="5" suffix="' +
    StringOfChar('x', LONG) + '"', [1, 2]))));
  CheckShort(FReport.Renamed);
  Import(Numbered(FileOf(single('A', 0, 0) + '<arc id="5" type="simple" center="1" radius="?" angle1="0" angle2="90" duplicate="' +
    StringOfChar('x', LONG) + '"/><point id="6" name="C" type="cutArc" arc="5" length="1"/>')));
  CheckShort(FReport.LeftOut);
end;

procedure TTestSeamlyPattern.TestOnlyUTF8;
var
  Wide, Err: string;
  Letter: char;
begin
  Wide := #$FF#$FE;
  for Letter in FileOf(single('A', 1, 2)) do
    Wide := Wide + Letter + #0;
  CheckRefused(Wide, rsSeamlyNotUTF8);
  AssertFalse(ImportSeamly(Wide, FCatalogue, FSet, FMeasured, Err));
  AssertTrue(Err, Pos(rsSeamlyNotUTF8, Err) > 0);
end;

initialization
  RegisterTest(TTestSeamlyFormula);
  RegisterTest(TTestSeamlyNames);
  RegisterTest(TTestSeamlyPattern);

end.
