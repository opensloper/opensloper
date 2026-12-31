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
  Sloper.Core.SeamlyPattern, Sloper.Core.Catalogue, Sloper.Core.Measurements, Sloper.Core.SeamlyFormat;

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
    function Numbered(const Text: string): string;
    procedure Import(const Text: string);
    procedure ImportCalculation(const Calculation: string);
    procedure CheckRefused(const Text, Reason: string);
    procedure CheckLines(const What: string; const Expected: array of string; const Actual: TStringArray);
    procedure CheckPoint(const Name: string; X, Y: double);
    function LineCount: integer;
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
    procedure TestIntersectXY;
    procedure TestLineIntersect;
    procedure TestLineIntersectAxis;
    procedure TestHeight;
    procedure TestPointOfContact;
    procedure TestPointOfContactHalfway;
    procedure TestShoulder;
    procedure TestShoulderNotReached;
    procedure TestCircles;
    // One line between two points, however many tools need it
    procedure TestLines;
    procedure TestLineNameGivesWay;
    procedure TestVariables;
    procedure TestMeasurements;
    // In any alphabet, a name comes to the same key in both imports
    procedure TestMeasurementsInOtherAlphabets;
    procedure TestMeasurementsWithOneKey;
    procedure TestMissingMeasurements;
    procedure TestTableHeight;
    procedure TestCrossingWithoutMeasurements;
    procedure TestLeftOutWithWhatIsBuiltOnIt;
    procedure TestBadFormula;
    procedure TestRepeatedNames;
    procedure TestLeftOutNameIsNotAnEarlierOne;
    procedure TestSamePointTwice;
    procedure TestProblems;
    procedure TestNotesAndPieces;
    procedure TestSavesAndLoads;
    procedure TestRefusedFiles;
    procedure TestValentina;
    procedure TestHostileFiles;
  end;

implementation

uses
  Math, Sloper.Core.FileLimits, Sloper.Core.Formula, Sloper.Core.Names, Sloper.Core.AppPaths, Sloper.Core.Draft, Sloper.Core.Units,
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
  CheckRefused(StringOfChar('(', 100000), Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
  CheckRefused(StringOfChar('-', 100000) + '1', Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
  CheckRefused(StringOfChar('9', FORMULA_MAX_LENGTH + 1), Format(rsSeamlyFormulaTooLong, [FORMULA_MAX_LENGTH]));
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
  SHARES: array[0..7] of string = ('CurrentLength / 2', 'CurrentLength*0.25', '0.25 * CurrentLength', 'Line_A_B / 4', 'Line_B_A * 1',
    'CurrentLength', '0.5*(CurrentLength)', 'CurrentLength / 2 + 1');
  PLACES: array[0..7] of double = (50, 25, 25, 25, 100, 100, 50, 51);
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
    AssertEquals(SHARES[Index], Index < 6, FPattern.FindObject('C' + IntToStr(Index)) is TBetweenPoint);
  end;
end;

procedure TTestSeamlyPattern.TestNormal;
begin
  ImportCalculation(single('A', 0, 0) + single('B', 100, 0) +
    Tool('normal', 'C', 'firstPoint="1" secondPoint="2" length="30" angle="0" lineType="none"') +
    Tool('normal', 'D', 'firstPoint="1" secondPoint="2" length="30" angle="90" lineType="none"') +
    Tool('normal', 'E', 'firstPoint="1" secondPoint="2" length="30" angle="-90" lineType="solidLine"'));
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
  Import(FileOf(single('A', 0, 0) + '<spline id="7" type="simple" point1="1" point4="1"/>' + Tool('cutSpline', 'B', 'spline="7" length="1"') +
    Tool('endLine', 'C', 'basePoint="2" length="5" angle="0"') + Tool('endLine', 'D', 'basePoint="1" length="Line_A_C" angle="0"') +
    Tool('endLine', 'E', 'basePoint="1" length="5" angle="0"') + Tool('endLine', 'F', 'basePoint="77" length="5" angle="0"')));
  CheckLines('left out', [Format(rsSeamlyLeftOut, ['spline 7', Format(rsSeamlyNoTool, ['simple'])]),
    Format(rsSeamlyLeftOut, ['B', Format(rsSeamlyNoTool, ['cutSpline'])]), Format(rsSeamlyLeftOut, ['C', Format(rsSeamlyBuiltOn, ['B'])]),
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

procedure TTestSeamlyPattern.TestNotesAndPieces;
var
  Text: string;
begin
  Text := FileOf(single('A', 0, 0));
  Text := StringReplace(Text, '<description/><notes/>', '<description>A skirt</description><notes>' + StringOfChar('n', NOTES_MAX_LENGTH) + '</notes>', []);
  Text := StringReplace(Text, '<pieces/>', '<pieces><piece id="5"/><piece id="6"/></pieces>', []);
  Import(Text);
  AssertTrue(FPattern.Notes.StartsWith('A skirt' + LineEnding + LineEnding + 'nnn'));
  AssertEquals(NOTES_MAX_LENGTH, Length(FPattern.Notes));
  CheckLines('notes', [Format(rsSeamlyShortened, [rsSeamlyPatternNotes, NOTES_MAX_LENGTH]), Format(rsSeamlyPieces, [2])], FReport.Notes);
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
  // Marks in comments and values open nothing
  Import(StringReplace(FileOf(single('A', 1, 2)), '<notes/>', '<notes a="&lt;>"/><!--' + StringReplace(StringOfChar('*', 500),
    '*', '<a>', [rfReplaceAll]) + '-->', []));
  CheckPoint('A', 1, 2);
end;

initialization
  RegisterTest(TTestSeamlyFormula);
  RegisterTest(TTestSeamlyNames);
  RegisterTest(TTestSeamlyPattern);

end.
