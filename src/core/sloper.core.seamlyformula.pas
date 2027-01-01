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

// One formula of a Seamly2D or Valentina pattern as one of ours. It is read as
// their parser reads it and written again, never copied: sin(30) is valid in
// both, in radians there and in degrees here. No LCL dependency.
unit Sloper.Core.SeamlyFormula;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.FileLimits;

const
  // Of one of theirs, in bytes. Names in other alphabets take more there than
  // in ours, so it may be longer than ours can be.
  SEAMLY_FORMULA_MAX_LENGTH = 2 * FORMULA_MAX_LENGTH;

type
  // What their formulas read from a curve, an arc or an elliptical arc
  TSeamlyCurveValue = (scLength, scAngle1, scAngle2, scHandle1, scHandle2, scRadius, scRadius1, scRadius2);

  // What the names in a pattern's formulas stand for, as our formulas write
  // them, by name or by ID. Each is False for a name the pattern does not have.
  // Names are as in the file, where a and A are different.
  TSeamlyFormulaNames = class
  public
    // A measurement; one the user made has its @
    function MeasurementText(const Name: string; out Text: string): boolean; virtual; abstract;
    // An increment, without its #
    function VariableText(const Name: string; out Text: string): boolean; virtual; abstract;
    function PointText(const Name: string; out Text: string): boolean; virtual; abstract;
    // Name is the curve's own, such as Spl_A_B. Segment is the part of a curve
    // path read, from 1, or 0 for the whole. Text may be a formula, in brackets
    // when it is more than one value.
    function CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean; virtual; abstract;
  end;

// CurrentLength is what that name stands for here, the distance between the
// line's two points, or '' where there is no such line. False with what is wrong
// when Text cannot be read, or reads something the pattern does not have. The
// angles in Formula are in degrees, as all of ours are.
function TranslateSeamlyFormula(const Text: string; Names: TSeamlyFormulaNames; const CurrentLength: string;
  out Formula, ErrorMessage: string): boolean;

resourcestring
  rsSeamlyFormulaTooLong = 'The formula is too long: the most is %d characters';
  rsSeamlyFormulaCurrentLength = 'CurrentLength has no line to measure here';

implementation

uses
  SysUtils, Math, Sloper.Core.Formula;

const
  SPACES = [' ', #9, #10, #13];
  DIGITS = ['0'..'9'];
  // Names may have letters of any alphabet, so a name is whatever is none of these
  NAME_ENDS = SPACES + ['+', '-', '*', '/', '^', '(', ')', ';', ',', '?', ':', '<', '>', '=', '!', '&', '|'];
  LINE_PREFIX = 'Line_';
  LINE_ANGLE_PREFIX = 'AngleLine_';
  SEGMENT_MARK = '_Seg_';
  CURRENT_LENGTH_NAME = 'CurrentLength';
  CURVE_PREFIXES: array[0..3] of string = ('Spl_', 'SplPath_', 'Arc_', 'ElArc_');
  CURVE_VALUE_PREFIXES: array[TSeamlyCurveValue] of string = ('', 'Angle1', 'Angle2', 'C1Length', 'C2Length', 'Radius',
    'Radius1', 'Radius2');
  // For a function that takes any number of values
  ANY_NUMBER = -1;

type
  ESeamlyFormulaError = class(Exception);

  // How tightly a piece of formula holds together, from the loosest
  TLevel = (lvCondition, lvOr, lvAnd, lvCompare, lvSum, lvProduct, lvSign, lvPower, lvValue);

  // A piece of one of our formulas
  TTerm = record
    Text: string;
    Level: TLevel;
  end;
  TTermArray = array of TTerm;

  TFunctionStyle = (
    fsSame,         // the same function
    fsFromRadians,  // takes an angle, theirs in radians
    fsToRadians,    // gives an angle, theirs in radians
    fsJoin,         // takes any number of values, where ours needs two
    fsWritten       // written out, as we have no such function
    );

  TSeamlyFunction = record
    Name: string;
    Style: TFunctionStyle;
    // Ours, for all but fsWritten
    OurName: string;
    // ANY_NUMBER for fsJoin
    ArgCount: integer;
  end;

  // From the loosest, all grouping from the left
  TBinaryOperator = record
    Sign: string[2];
    Level: TLevel;
  end;

  TSeamlyParser = class
  private
    FText: string;
    FPos: integer;
    FNesting: integer;
    FNames: TSeamlyFormulaNames;
    FCurrentLength: string;
    procedure SkipSpaces;
    function Next: char;
    function Accept(const Sign: string): boolean;
    function AcceptOperator(Level: TLevel; out Sign: string): boolean;
    procedure Unexpected;
    procedure Enter;
    function Term(const Text: string; Level: TLevel): TTerm;
    function ParseExpression: TTerm;
    function ParseBinary(Level: TLevel): TTerm;
    function ParseSign: TTerm;
    function ParsePower: TTerm;
    function ParseValue: TTerm;
    function ParseNumber: TTerm;
    function ParseCall(const Name: string): TTerm;
    function WrittenOut(const Name: string; const Args: TTermArray): TTerm;
    function TwoPoints(const Joined, FunctionName: string; out Text: string): boolean;
    function CurveValue(const Name: string; out IsCurve: boolean; out Text: string): boolean;
    function NameTerm(const Name: string): TTerm;
  public
    constructor Create(const Text: string; Names: TSeamlyFormulaNames; const CurrentLength: string);
    function Translate: string;
  end;

const
  // The longer of two that start alike comes first
  BINARY_OPERATORS: array[0..11] of TBinaryOperator = ((Sign: '||'; Level: lvOr), (Sign: '&&'; Level: lvAnd),
    (Sign: '<='; Level: lvCompare), (Sign: '>='; Level: lvCompare), (Sign: '=='; Level: lvCompare), (Sign: '!='; Level: lvCompare),
    (Sign: '<'; Level: lvCompare), (Sign: '>'; Level: lvCompare), (Sign: '+'; Level: lvSum), (Sign: '-'; Level: lvSum),
    (Sign: '*'; Level: lvProduct), (Sign: '/'; Level: lvProduct));

  FUNCTIONS: array[0..34] of TSeamlyFunction = (
    (Name: 'sinD'; Style: fsSame; OurName: 'sin'; ArgCount: 1),
    (Name: 'cosD'; Style: fsSame; OurName: 'cos'; ArgCount: 1),
    (Name: 'tanD'; Style: fsSame; OurName: 'tan'; ArgCount: 1),
    (Name: 'asinD'; Style: fsSame; OurName: 'asin'; ArgCount: 1),
    (Name: 'acosD'; Style: fsSame; OurName: 'acos'; ArgCount: 1),
    (Name: 'atanD'; Style: fsSame; OurName: 'atan'; ArgCount: 1),
    (Name: 'sin'; Style: fsFromRadians; OurName: 'sin'; ArgCount: 1),
    (Name: 'cos'; Style: fsFromRadians; OurName: 'cos'; ArgCount: 1),
    (Name: 'tan'; Style: fsFromRadians; OurName: 'tan'; ArgCount: 1),
    (Name: 'asin'; Style: fsToRadians; OurName: 'asin'; ArgCount: 1),
    (Name: 'acos'; Style: fsToRadians; OurName: 'acos'; ArgCount: 1),
    (Name: 'atan'; Style: fsToRadians; OurName: 'atan'; ArgCount: 1),
    (Name: 'atan2'; Style: fsToRadians; OurName: 'atan2'; ArgCount: 2),
    (Name: 'log10'; Style: fsSame; OurName: 'log10'; ArgCount: 1),
    (Name: 'log'; Style: fsSame; OurName: 'log10'; ArgCount: 1),
    (Name: 'ln'; Style: fsSame; OurName: 'ln'; ArgCount: 1),
    (Name: 'exp'; Style: fsSame; OurName: 'exp'; ArgCount: 1),
    (Name: 'sqrt'; Style: fsSame; OurName: 'sqrt'; ArgCount: 1),
    (Name: 'sign'; Style: fsSame; OurName: 'sign'; ArgCount: 1),
    (Name: 'abs'; Style: fsSame; OurName: 'abs'; ArgCount: 1),
    // Different only for a negative half: rint(-2.5) is -2, and round(-2.5) -3
    (Name: 'rint'; Style: fsSame; OurName: 'round'; ArgCount: 1),
    (Name: 'sum'; Style: fsJoin; OurName: 'sum'; ArgCount: ANY_NUMBER),
    (Name: 'avg'; Style: fsJoin; OurName: 'avg'; ArgCount: ANY_NUMBER),
    (Name: 'min'; Style: fsJoin; OurName: 'min'; ArgCount: ANY_NUMBER),
    (Name: 'max'; Style: fsJoin; OurName: 'max'; ArgCount: ANY_NUMBER),
    (Name: 'fmod'; Style: fsWritten; OurName: ''; ArgCount: 2),
    (Name: 'log2'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'sinh'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'cosh'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'tanh'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'asinh'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'acosh'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'atanh'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'degTorad'; Style: fsWritten; OurName: ''; ArgCount: 1),
    (Name: 'radTodeg'; Style: fsWritten; OurName: ''; ArgCount: 1));

// The term's text, in brackets when it is looser than Level
function Bound(const ATerm: TTerm; Level: TLevel): string;
begin
  Result := ATerm.Text;
  if ATerm.Level < Level then
    Result := '(' + Result + ')';
end;

{ TSeamlyParser }

constructor TSeamlyParser.Create(const Text: string; Names: TSeamlyFormulaNames; const CurrentLength: string);
begin
  inherited Create;
  FText := Text;
  FPos := 1;
  FNames := Names;
  FCurrentLength := CurrentLength;
end;

procedure TSeamlyParser.SkipSpaces;
begin
  while (FPos <= Length(FText)) and (FText[FPos] in SPACES) do
    Inc(FPos);
end;

// The next character, #0 at the end
function TSeamlyParser.Next: char;
begin
  SkipSpaces;
  Result := #0;
  if FPos <= Length(FText) then
    Result := FText[FPos];
end;

function TSeamlyParser.Accept(const Sign: string): boolean;
begin
  SkipSpaces;
  Result := Copy(FText, FPos, Length(Sign)) = Sign;
  if Result then
    Inc(FPos, Length(Sign));
end;

function TSeamlyParser.AcceptOperator(Level: TLevel; out Sign: string): boolean;
var
  Candidate: TBinaryOperator;
begin
  for Candidate in BINARY_OPERATORS do
    if (Candidate.Level = Level) and Accept(Candidate.Sign) then
    begin
      Sign := Candidate.Sign;
      Exit(True);
    end;
  Sign := '';
  Result := False;
end;

procedure TSeamlyParser.Unexpected;
var
  Finish: integer;
begin
  if Next = #0 then
    raise ESeamlyFormulaError.Create(rsFormulaEndsTooSoon);
  // A whole name, or one sign
  Finish := FPos;
  while (Finish <= Length(FText)) and not (FText[Finish] in NAME_ENDS) do
    Inc(Finish);
  raise ESeamlyFormulaError.Create(Format(rsFormulaUnexpected, [ShortenedText(Copy(FText, FPos, Max(1, Finish - FPos)),
    NAME_MAX_LENGTH)]));
end;

// Every bracket, sign, power, call and condition is at least a level, so that a formula
// from a shared file cannot overflow the stack
procedure TSeamlyParser.Enter;
begin
  Inc(FNesting);
  if FNesting > MAX_FORMULA_DEPTH then
    raise ESeamlyFormulaError.Create(Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
end;

// Some functions write a value twice, so the length is checked at each step:
// it could double with each level
function TSeamlyParser.Term(const Text: string; Level: TLevel): TTerm;
begin
  if Length(Text) > FORMULA_MAX_LENGTH then
    raise ESeamlyFormulaError.Create(Format(rsSeamlyFormulaTooLong, [FORMULA_MAX_LENGTH]));
  Result.Text := Text;
  Result.Level := Level;
end;

function TSeamlyParser.ParseExpression: TTerm;
var
  WhenTrue, WhenFalse: TTerm;
begin
  Enter;
  Result := ParseBinary(lvOr);
  if Accept('?') then
  begin
    WhenTrue := ParseExpression();
    if not Accept(':') then
      raise ESeamlyFormulaError.Create(rsFormulaExpectedColon);
    WhenFalse := ParseExpression();
    Result := Term(Bound(Result, lvOr) + ' ? ' + WhenTrue.Text + ' : ' + WhenFalse.Text, lvCondition);
  end;
  Dec(FNesting);
end;

function TSeamlyParser.ParseBinary(Level: TLevel): TTerm;
var
  Sign: string;
  Right: TTerm;
  LeftLevel: TLevel;
begin
  if Level > lvProduct then
    Exit(ParseSign);
  Result := ParseBinary(Succ(Level));
  // Theirs compares the answer of 1 < x with 3 in 1 < x < 3, which ours only
  // does in brackets
  LeftLevel := Level;
  if Level = lvCompare then
    LeftLevel := lvSum;
  while AcceptOperator(Level, Sign) do
  begin
    Right := ParseBinary(Succ(Level));
    Result := Term(Bound(Result, LeftLevel) + ' ' + Sign + ' ' + Bound(Right, Succ(Level)), Level);
  end;
end;

function TSeamlyParser.ParseSign: TTerm;
begin
  Enter;
  if Accept('-') then
  begin
    Result := ParseSign();
    Result := Term('-' + Bound(Result, lvSign), lvSign);
  end
  else if Accept('+') then
    Result := ParseSign()
  else
    Result := ParsePower;
  Dec(FNesting);
end;

// Grouped from the right, and tighter than a sign, as ours
function TSeamlyParser.ParsePower: TTerm;
var
  Exponent: TTerm;
begin
  Result := ParseValue;
  if Accept('^') then
  begin
    Exponent := ParseSign;
    Result := Term(Bound(Result, lvValue) + '^' + Bound(Exponent, lvSign), lvPower);
  end;
end;

function TSeamlyParser.ParseValue: TTerm;
var
  Start: integer;
  Name: string;
begin
  if Accept('(') then
  begin
    Result := ParseExpression;
    if not Accept(')') then
      raise ESeamlyFormulaError.Create(rsFormulaExpectedClose);
    Exit(Term('(' + Result.Text + ')', lvValue));
  end;
  if Next in DIGITS + ['.'] then
    Exit(ParseNumber);
  if Next in NAME_ENDS + [#0] then
    Unexpected;
  Start := FPos;
  while (FPos <= Length(FText)) and not (FText[FPos] in NAME_ENDS) do
    Inc(FPos);
  Name := Copy(FText, Start, FPos - Start);
  if Next = '(' then
    Result := ParseCall(Name)
  else
    Result := NameTerm(Name);
end;

// 5. and .5 are numbers in theirs; ours needs a digit after the point
function TSeamlyParser.ParseNumber: TTerm;
var
  Whole, Decimals, Exponent: string;

  function TakeDigits: string;
  begin
    Result := '';
    while (FPos <= Length(FText)) and (FText[FPos] in DIGITS) do
    begin
      Result := Result + FText[FPos];
      Inc(FPos);
    end;
  end;

begin
  Whole := TakeDigits;
  Decimals := '';
  if Copy(FText, FPos, 1) = '.' then
  begin
    Inc(FPos);
    Decimals := TakeDigits;
  end;
  if Whole + Decimals = '' then
  begin
    Dec(FPos);
    Unexpected;
  end;
  Exponent := '';
  if (Copy(FText, FPos, 1) = 'e') or (Copy(FText, FPos, 1) = 'E') then
  begin
    Exponent := 'e';
    Inc(FPos);
    if (Copy(FText, FPos, 1) = '-') or (Copy(FText, FPos, 1) = '+') then
    begin
      Exponent := Exponent + FText[FPos];
      Inc(FPos);
    end;
    if not (Next in DIGITS) then
      Unexpected;
    Exponent := Exponent + TakeDigits;
  end;
  // 2mm would be a number with a unit in ours, and is nothing in theirs
  if (FPos <= Length(FText)) and not (FText[FPos] in NAME_ENDS) then
    Unexpected;
  if Whole = '' then
    Whole := '0';
  if Decimals <> '' then
    Decimals := '.' + Decimals;
  Result := Term(Whole + Decimals + Exponent, lvValue);
end;

function TSeamlyParser.ParseCall(const Name: string): TTerm;
var
  Found: TSeamlyFunction;
  Args: TTermArray;
  Joined: string;
  Arg: TTerm;
  Index: integer;
begin
  Index := High(FUNCTIONS);
  while (Index >= 0) and (FUNCTIONS[Index].Name <> Name) do
    Dec(Index);
  if Index < 0 then
    raise ESeamlyFormulaError.Create(Format(rsFormulaUnknownName, [ShortenedText(Name, NAME_MAX_LENGTH)]));
  Found := FUNCTIONS[Index];
  Accept('(');
  Args := nil;
  Joined := '';
  repeat
    Arg := ParseExpression;
    Insert(Arg, Args, Length(Args));
    if Length(Args) > 1 then
      Joined := Joined + ', ';
    // Checked as it grows
    Joined := Term(Joined + Arg.Text, lvCondition).Text;
  until not Accept(';');
  if not Accept(')') then
    raise ESeamlyFormulaError.Create(rsFormulaExpectedClose);
  if (Found.ArgCount <> ANY_NUMBER) and (Length(Args) <> Found.ArgCount) then
    raise ESeamlyFormulaError.Create(Format(rsFormulaArgCount, [Name, Found.ArgCount]));
  case Found.Style of
    fsFromRadians: Result := Term(Found.OurName + '(' + Bound(Args[0], lvProduct) + ' * 180 / PI)', lvValue);
    fsToRadians: Result := Term(Found.OurName + '(' + Joined + ') * PI / 180', lvProduct);
    fsWritten: Result := WrittenOut(Name, Args);
    else
      if (Found.Style = fsJoin) and (Length(Args) = 1) then
        Result := Args[0]
      else
        Result := Term(Found.OurName + '(' + Joined + ')', lvValue);
  end;
end;

// The functions of theirs we have no match for, with ours
function TSeamlyParser.WrittenOut(const Name: string; const Args: TTermArray): TTerm;
var
  Plain, Tight: string;
begin
  // As it stands, and as a part of something
  Plain := Args[0].Text;
  Tight := Bound(Args[0], lvValue);
  case Name of
    // Theirs has the sign of the value, and our mod that of the divisor
    'fmod': Result := Term(Format('sign(%0:s) * mod(abs(%0:s), abs(%1:s))', [Plain, Args[1].Text]), lvProduct);
    'log2': Result := Term(Format('ln(%s) / ln(2)', [Plain]), lvProduct);
    'sinh': Result := Term(Format('(exp(%s) - exp(-%s)) / 2', [Plain, Tight]), lvProduct);
    'cosh': Result := Term(Format('(exp(%s) + exp(-%s)) / 2', [Plain, Tight]), lvProduct);
    'tanh': Result := Term(Format('1 - 2 / (exp(2 * %s) + 1)', [Tight]), lvSum);
    'asinh': Result := Term(Format('ln(%0:s + sqrt(%0:s^2 + 1))', [Tight]), lvValue);
    'acosh': Result := Term(Format('ln(%0:s + sqrt(%0:s^2 - 1))', [Tight]), lvValue);
    'atanh': Result := Term(Format('ln((1 + %0:s) / (1 - %0:s)) / 2', [Tight]), lvProduct);
    'degTorad': Result := Term(Bound(Args[0], lvProduct) + ' * PI / 180', lvProduct);
    else // radTodeg
      Result := Term(Bound(Args[0], lvProduct) + ' * 180 / PI', lvProduct);
  end;
end;

// Joined is two points' names with an underscore between, and a name may have
// underscores of its own, so each is tried
function TSeamlyParser.TwoPoints(const Joined, FunctionName: string; out Text: string): boolean;
var
  Index: integer;
  First, Second: string;
begin
  Text := '';
  for Index := 2 to Length(Joined) - 1 do
    if (Joined[Index] = '_') and FNames.PointText(Copy(Joined, 1, Index - 1), First) and
      FNames.PointText(Copy(Joined, Index + 1, Length(Joined)), Second) then
    begin
      Text := FunctionName + '(' + First + ', ' + Second + ')';
      Exit(True);
    end;
  Result := False;
end;

// IsCurve is whether the name is of the form theirs have for a curve's value,
// even for a curve the pattern does not have
function TSeamlyParser.CurveValue(const Name: string; out IsCurve: boolean; out Text: string): boolean;
var
  Value: TSeamlyCurveValue;
  Prefix, CurveName: string;
  Mark, Segment: integer;
begin
  Text := '';
  IsCurve := False;
  for Value := Low(TSeamlyCurveValue) to High(TSeamlyCurveValue) do
  begin
    if not Name.StartsWith(CURVE_VALUE_PREFIXES[Value]) then
      Continue;
    CurveName := Copy(Name, Length(CURVE_VALUE_PREFIXES[Value]) + 1, Length(Name));
    for Prefix in CURVE_PREFIXES do
      if CurveName.StartsWith(Prefix) then
      begin
        IsCurve := True;
        if FNames.CurveText(CurveName, 0, Value, Text) then
          Exit(True);
        Mark := CurveName.LastIndexOf(SEGMENT_MARK) + 1;
        Exit((Mark > 0) and TryStrToInt(Copy(CurveName, Mark + Length(SEGMENT_MARK), Length(CurveName)), Segment) and
          (Segment > 0) and FNames.CurveText(Copy(CurveName, 1, Mark - 1), Segment, Value, Text));
      end;
  end;
  Result := False;
end;

function TSeamlyParser.NameTerm(const Name: string): TTerm;
var
  Text: string;
  // Of the program's own making, so never a measurement
  IsMade, Found: boolean;
begin
  Text := '';
  IsMade := True;
  if Name = '_pi' then
    Exit(Term('PI', lvValue));
  if Name = '_e' then
    Exit(Term('exp(1)', lvValue));
  if Name = CURRENT_LENGTH_NAME then
  begin
    if FCurrentLength = '' then
      raise ESeamlyFormulaError.Create(rsSeamlyFormulaCurrentLength);
    Exit(Term(FCurrentLength, lvValue));
  end;
  if Name[1] = '#' then
    Found := FNames.VariableText(Copy(Name, 2, Length(Name)), Text)
  else if Name.StartsWith(LINE_PREFIX) then
    Found := TwoPoints(Copy(Name, Length(LINE_PREFIX) + 1, Length(Name)), 'distance', Text)
  else if Name.StartsWith(LINE_ANGLE_PREFIX) then
    Found := TwoPoints(Copy(Name, Length(LINE_ANGLE_PREFIX) + 1, Length(Name)), 'direction', Text)
  else
    Found := CurveValue(Name, IsMade, Text);
  // Older files write an increment without its #
  if not Found and not IsMade then
    Found := FNames.MeasurementText(Name, Text) or FNames.VariableText(Name, Text);
  if not Found then
    raise ESeamlyFormulaError.Create(Format(rsFormulaUnknownName, [ShortenedText(Name, NAME_MAX_LENGTH)]));
  Result := Term(Text, lvValue);
end;

function TSeamlyParser.Translate: string;
begin
  if Next = #0 then
    raise ESeamlyFormulaError.Create(rsFormulaEmpty);
  Result := ParseExpression.Text;
  if Next <> #0 then
    Unexpected;
end;

function TranslateSeamlyFormula(const Text: string; Names: TSeamlyFormulaNames; const CurrentLength: string;
  out Formula, ErrorMessage: string): boolean;
var
  Parser: TSeamlyParser;
begin
  Formula := '';
  ErrorMessage := '';
  // Before it is read, as a name's underscores are each tried
  if Length(Text) > SEAMLY_FORMULA_MAX_LENGTH then
  begin
    ErrorMessage := Format(rsSeamlyFormulaTooLong, [SEAMLY_FORMULA_MAX_LENGTH]);
    Exit(False);
  end;
  Parser := TSeamlyParser.Create(Text, Names, CurrentLength);
  try
    try
      Formula := Parser.Translate;
    except
      on Failure: ESeamlyFormulaError do
        ErrorMessage := Failure.Message;
    end;
  finally
    FreeAndNil(Parser);
  end;
  Result := ErrorMessage = '';
end;

end.
