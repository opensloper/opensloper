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
  Classes, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.SeamlyFormula, Sloper.Core.SeamlyNames;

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

implementation

uses
  SysUtils, Math, Sloper.Core.FileLimits, Sloper.Core.Formula, Sloper.Core.Names, Sloper.Tests.Formula;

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

initialization
  RegisterTest(TTestSeamlyFormula);
  RegisterTest(TTestSeamlyNames);

end.
