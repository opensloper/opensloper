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

// Formulas: parsing, references, evaluation and name/ID conversion.

// Users type names (Line_A_B.length + #ease_waist + @waist / 4). Parse
// resolves them and keeps the stored ID form ({12}.length + {3} + @waist / 4),
// which survives renames. DisplayText turns IDs back into current names.
// Measurements are referred to by their stable key in both forms.

// Syntax: numbers, optionally with a unit (400mm, 1.5cm, 2in), + - * / ^ (right-associative, binds tighter than unary
// minus), brackets, comparisons (< > <= >= == !=), && and ||, conditions
// (a > b ? x : y), the constant PI, and the functions of FUNCTION_NAMES. A comparison gives 1 when it holds and 0 when not, and
// anything but 0 counts as true. Angles are in degrees. Failures are reported through
// ErrorMessage and ErrorPos, never as exceptions. No LCL dependency.
unit Sloper.Core.Formula;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.FormulaLexer;

type
  // rkPoint: a point given to distance or direction, which has no property
  TReferenceKind = (rkMeasurement, rkVariable, rkObject, rkPoint);

  // Something a formula reads. Id is the measurement key, variable ID or
  // object ID; Prop is the object property, as CanonicalProperty gives it.
  TFormulaReference = record
    Kind: TReferenceKind;
    Id: string;
    Prop: string;
  end;

  TFormulaReferenceArray = array of TFormulaReference;

  // A parsed formula's tree, flattened for analysis outside this unit (the
  // roles of numbers when a pattern changes unit). Node 0 is the root.
  // fsCondition's children are the condition, the value when it holds and
  // the value when it does not
  TFormulaShapeKind = (fsNumber, fsConstant, fsReference, fsNegate, fsAdd, fsSubtract, fsMultiply, fsDivide, fsPower, fsLess, fsGreater,
    fsLessEqual, fsGreaterEqual, fsEqual, fsNotEqual, fsAnd, fsOr, fsCondition, fsFunction);

  TFormulaShapeNode = record
    Kind: TFormulaShapeKind;
    // fsNumber: the value as written, its suffix and its token
    Value: double;
    Suffix: TNumberSuffix;
    Token: integer;
    // fsReference: index into References
    Reference: integer;
    // fsFunction: its name, in lower case
    FunctionName: string;
    // Operands or arguments, as indexes into the shape
    Children: array of integer;
  end;

  TFormulaShape = array of TFormulaShapeNode;

  // A function formulas can call, for the reference documentation
  TFormulaFunctionInfo = record
    Name: string;
    // MaxArgs is -1 when there is no limit
    MinArgs, MaxArgs: integer;
    // As written in a call, such as "dy, dx"; "..." when there may be more
    Arguments: string;
    Description: string;
  end;
  TFormulaFunctionInfoArray = array of TFormulaFunctionInfo;

// Every function, in the order they are listed
function FormulaFunctions: TFormulaFunctionInfoArray;
// Whether the function takes points, written by name alone, and not values
function IsPointFunction(const Name: string): boolean;
// Text, in either form, as a term another formula can add to: in brackets
// when it is a condition or compares, which bind looser than + and -
function FormulaTerm(const Text: string): string;

type

  // Maps names to IDs and back, for the pattern being edited
  TNameResolver = class
  public
    function ResolveMeasurement(const Name: string; out Key: string): boolean; virtual; abstract;
    function ResolveVariable(const Name: string; out Id: string): boolean; virtual; abstract;
    function ResolveObject(const Name: string; out Id: string): boolean; virtual; abstract;
    // Prop is valid for the object; CanonicalProp is its stored spelling
    function ResolveProperty(const ObjectId, Prop: string; out CanonicalProp: string): boolean; virtual; abstract;
    function VariableName(const Id: string; out Name: string): boolean; virtual; abstract;
    function ObjectName(const Id: string; out Name: string): boolean; virtual; abstract;
  end;

  // Supplies values when a formula is evaluated
  TFormulaContext = class
  public
    function MeasurementValue(const Key: string; out Value: double): boolean; virtual; abstract;
    // Why MeasurementValue failed, when there is more to say than a missing key
    function MeasurementProblem(const Key: string): string; virtual;
    function VariableValue(const Id: string; out Value: double): boolean; virtual; abstract;
    function PropertyValue(const ObjectId, Prop: string; out Value: double): boolean; virtual; abstract;
    // Millimetres in one unit of the pattern: formulas are worked out in the
    // pattern's unit, so a number written with a unit is divided by this
    function LengthScale: double; virtual;
  end;

  TFormulaNode = class;

const
  // Brackets, signs, functions and chained operators a formula may nest, so a
  // formula from a shared file cannot overflow the stack when parsed, evaluated
  // or freed
  MAX_FORMULA_DEPTH = 256;
  // Two values this close compare as equal, in the pattern's unit, degrees or
  // a ratio: lengths worked out in different ways differ in their last digits
  COMPARE_TOLERANCE = 1e-6;

type
  TFormula = class
  private
    FStoredText: string;
    FTokens: TFormulaTokenArray;   // positions refer to FStoredText
    FTokenRefs: array of integer;  // reference index per token, or -1
    FReferences: TFormulaReferenceArray;
    FRoot: TFormulaNode;
    FValid: boolean;
    FErrorMessage: string;
    FErrorPos: integer;
    FErrorToken: integer;
    procedure Clear;
    function DoParse(const Text: string; Form: TFormulaTextForm; Resolver: TNameResolver): boolean;
    function BuildDisplay(Resolver: TNameResolver; out TokenPos: TFormulaTokenArray): string;
    procedure SetError(const Msg: string; Pos, Token: integer);
  public
    destructor Destroy; override;
    // Parses what the user typed. On failure the formula is invalid, keeps
    // Text as typed and sets ErrorMessage and ErrorPos (in Text).
    function Parse(const Text: string; Resolver: TNameResolver): boolean;
    // Parses the stored ID form, as read from a file
    function ParseStored(const Text: string): boolean;
    function Evaluate(Context: TFormulaContext; out Value: double): boolean;
    function DisplayText(Resolver: TNameResolver): string;
    // ErrorPos converted to a position in DisplayText
    function DisplayErrorPos(Resolver: TNameResolver): integer;
    // A plain number, optionally negative: can be changed by dragging
    function IsLiteral: boolean;
    // The unit a literal's number is written in; nsNone for a plain number
    // or anything that is not a literal
    function LiteralSuffix: TNumberSuffix;
    // The parsed tree; empty when the formula is not valid
    function Shape: TFormulaShape;
    // A token's place in StoredText, and in DisplayText
    function StoredTokenSpan(Token: integer; out Pos, Len: integer): boolean;
    function DisplayTokenSpan(Resolver: TNameResolver; Token: integer; out Pos, Len: integer): boolean;
    property StoredText: string read FStoredText;
    property References: TFormulaReferenceArray read FReferences;
    property Valid: boolean read FValid;
    property ErrorMessage: string read FErrorMessage;
    // 1-based position of the problem, or 0 when it concerns the whole formula
    property ErrorPos: integer read FErrorPos;
  end;

  TFormulaNode = class
  public
    Token: integer;  // token index, for error positions
    Depth: integer;  // levels of nodes below this one; 0 for a number or reference
    function Eval(Formula: TFormula; Context: TFormulaContext): double; virtual; abstract;
    // Whether it holds, as a condition: its value is not 0
    function Holds(Formula: TFormula; Context: TFormulaContext): boolean;
  end;

resourcestring
  rsFormulaEmpty = 'The formula is empty';
  rsFormulaTooDeep = 'The formula is nested too deeply (more than %d levels)';
  rsFormulaUnknownName = 'Unknown name "%s"';
  rsFormulaUnknownMeasurement = 'Unknown measurement "@%s"';
  rsFormulaUnknownVariable = 'Unknown variable "#%s"';
  rsFormulaMissingHash = 'Unknown name "%s"; for the variable write "#%s"';
  rsFormulaNeedsProperty = '"%s" needs a property, such as "%s.x" or "%s.length"';
  rsFormulaUnknownProperty = '"%s" has no property "%s"';
  rsFormulaNamesNotIds = 'Expected an ID such as {12}, not a name';
  rsFormulaExpectedBracket = 'Expected "(" after %s';
  rsFormulaExpectedValue = 'Expected a number, a name or "("';
  rsFormulaExpectedClose = 'Expected ")"';
  rsFormulaExpectedColon = 'Expected ":" and the value to use when the condition does not hold';
  rsFormulaChained = 'Compare two values at a time, and join comparisons with "&&"';
  rsFormulaUnexpected = 'Unexpected "%s"';
  rsFormulaEndsTooSoon = 'The formula ends too soon';
  rsFormulaArgCount = '%s() takes %d value(s)';
  rsFormulaArgCountRange = '%s() takes %d or %d values';
  rsFormulaArgCountAtLeast = '%s() takes at least %d values';
  rsFormulaNoValue = 'No value for %s';
  rsFormulaDivideByZero = 'Division by zero';
  rsFormulaSqrtNegative = 'Square root of a negative number';
  rsFormulaNeedsPoints = '%0:s() takes two points by name, such as %0:s(A, B)';
  rsFormulaNotAPoint = '"%s" is not a point';
  rsFormulaSamePlace = 'direction() needs two points in different places';
  rsFormulaBisectOpposite = 'bisect() has no direction halfway between opposite angles';
  rsFormulaOutOfDomain = '%s() needs a value from -1 to 1';
  rsFormulaNeedsPositive = '%s() needs a value above 0';
  rsFormulaStepPositive = '%s() needs a step above 0';
  rsFormulaNotANumber = 'The result is not a valid number';
  rsFunctionSin = 'Sine of an angle in degrees';
  rsFunctionCos = 'Cosine of an angle in degrees';
  rsFunctionTan = 'Tangent of an angle in degrees';
  rsFunctionAsin = 'The angle, in degrees, whose sine is the value (-1 to 1)';
  rsFunctionAcos = 'The angle, in degrees, whose cosine is the value (-1 to 1)';
  rsFunctionAtan = 'The angle, in degrees from -90 to 90, whose tangent is the value';
  rsFunctionAtan2 = 'The angle, in degrees, of the direction given by dy and dx, all the way round; dx may be 0';
  rsFunctionSqrt = 'Square root; the value cannot be negative';
  rsFunctionAbs = 'The value without its sign';
  rsFunctionMin = 'The smallest of two or more values';
  rsFunctionMax = 'The largest of two or more values';
  rsFunctionSign = '1 for a value above 0, -1 for one below 0, and 0 for 0';
  rsFunctionSum = 'Two or more values added together';
  rsFunctionAvg = 'The average of two or more values';
  rsFunctionRound = 'Rounded to the nearest whole number, or to the nearest multiple of the step when one is given: ' +
    'round(@waist / 4, 0.5) is to the nearest half';
  rsFunctionFloor = 'Rounded down to a whole number';
  rsFunctionCeil = 'Rounded up to a whole number';
  rsFunctionMod = 'What is left over when the value is divided by the divisor; it has the divisor''s sign, so mod(-30, 360) is 330';
  rsFunctionExp = 'e, about 2.718, to the power of the value';
  rsFunctionLn = 'Natural logarithm; the value must be above 0';
  rsFunctionLog10 = 'Logarithm to base 10; the value must be above 0';
  rsFunctionBisect = 'The direction, in degrees, halfway between two directions, the shorter way round';
  rsFunctionDistance = 'How far it is from point A to point B, with no edge needed between them';
  rsFunctionDirection = 'Which way point B is from point A, in degrees from 0 to 360, with 90 up; the points must be in different places';

implementation

uses
  SysUtils, Math, Generics.Collections, Sloper.Core.Geometry, Sloper.Core.Names;

type
  TFormulaFunction = (ffSin, ffCos, ffTan, ffAsin, ffAcos, ffAtan, ffAtan2, ffSqrt, ffAbs, ffSign, ffMin, ffMax, ffSum, ffAvg,
    ffRound, ffFloor, ffCeil, ffMod, ffExp, ffLn, ffLog10, ffBisect, ffDistance, ffDirection);

const
  // Their arguments are points, written by name alone
  POINT_FUNCTIONS = [ffDistance, ffDirection];
  FUNCTION_NAMES: array[TFormulaFunction] of string = ('sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'atan2', 'sqrt', 'abs',
    'sign', 'min', 'max', 'sum', 'avg', 'round', 'floor', 'ceil', 'mod', 'exp', 'ln', 'log10', 'bisect',
    'distance', 'direction');
  // Minimum and maximum number of arguments; -1 means no maximum
  FUNCTION_MIN_ARGS: array[TFormulaFunction] of integer = (1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 2, 2, 2, 1, 1, 1, 2, 1, 1, 1, 2, 2, 2);
  FUNCTION_MAX_ARGS: array[TFormulaFunction] of integer = (1, 1, 1, 1, 1, 1, 2, 1, 1, 1, -1, -1, -1, -1, 2, 1, 1, 2, 1, 1, 1, 2, 2, 2);
  FUNCTION_DESCRIPTIONS: array[TFormulaFunction] of string = (rsFunctionSin, rsFunctionCos, rsFunctionTan, rsFunctionAsin,
    rsFunctionAcos, rsFunctionAtan, rsFunctionAtan2, rsFunctionSqrt, rsFunctionAbs, rsFunctionSign, rsFunctionMin, rsFunctionMax,
    rsFunctionSum, rsFunctionAvg, rsFunctionRound, rsFunctionFloor, rsFunctionCeil, rsFunctionMod, rsFunctionExp, rsFunctionLn,
    rsFunctionLog10, rsFunctionBisect, rsFunctionDistance, rsFunctionDirection);
  // Not translated: they read as part of a formula
  FUNCTION_ARGUMENT_NAMES: array[TFormulaFunction] of string = ('angle', 'angle', 'angle', 'value', 'value', 'value', 'dy, dx',
    'value', 'value', 'value', 'a, b, ...', 'a, b, ...', 'a, b, ...', 'a, b, ...', 'value, step', 'value', 'value', 'value, divisor',
    'value', 'value', 'value', 'angle, angle', 'A, B', 'A, B');
  // Below this length, the two directions added together are taken as
  // opposite, with no direction halfway between them
  BISECT_TOLERANCE = 1e-9;
  BINARY_OPERATORS: array[fsAdd..fsOr] of TFormulaOperator = ('+', '-', '*', '/', '^', '<', '>', '<=', '>=', '==', '!=', '&&', '||');
  COMPARISONS = [fsLess..fsNotEqual];
  // From the loosest; ^ binds tighter than a sign, so ParsePower reads it
  BINARY_LEVELS: array[0..4] of set of TFormulaShapeKind = ([fsOr], [fsAnd], COMPARISONS, [fsAdd, fsSubtract], [fsMultiply, fsDivide]);

type
  // Raised inside evaluation and parsing only; TFormula turns it into an error state
  EFormulaError = class(Exception)
  public
    Token: integer;
    constructor Create(const Msg: string; AToken: integer);
  end;

  TNumberNode = class(TFormulaNode)
  public
    // As written; a suffix converts it to the pattern unit when evaluated
    Value: double;
    Suffix: TNumberSuffix;
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  // PI, the only one of FORMULA_CONSTANT_NAMES
  TConstantNode = class(TFormulaNode)
  public
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  TReferenceNode = class(TFormulaNode)
  public
    Index: integer;
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  TNegateNode = class(TFormulaNode)
  public
    Operand: TFormulaNode;
    destructor Destroy; override;
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  TBinaryNode = class(TFormulaNode)
  public
    // fsAdd to fsOr
    Kind: TFormulaShapeKind;
    Left, Right: TFormulaNode;
    destructor Destroy; override;
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  TConditionNode = class(TFormulaNode)
  public
    Condition, WhenTrue, WhenFalse: TFormulaNode;
    destructor Destroy; override;
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  TFunctionNode = class(TFormulaNode)
  private
    function EvalPoints(Formula: TFormula; Context: TFormulaContext): double;
  public
    Func: TFormulaFunction;
    Args: array of TFormulaNode;
    destructor Destroy; override;
    function Eval(Formula: TFormula; Context: TFormulaContext): double; override;
  end;

  // Recursive descent over the token list:
  //   expr    := or ('?' expr ':' expr)?
  //   or      := and ('||' and)*
  //   and     := compare ('&&' compare)*
  //   compare := sum (('<' | '>' | '<=' | '>=' | '==' | '!=') sum)?
  //   sum     := term (('+' | '-') term)*
  //   term    := unary (('*' | '/') unary)*
  //   unary   := ('-' | '+') unary | power
  //   power   := primary ('^' unary)?
  //   primary := number | constant | reference | function '(' expr (',' expr)* ')' | '(' expr ')'
  TFormulaParser = class
  private
    FText: string;
    FTokens: TFormulaTokenArray;
    FTokenRefs: array of integer;
    FPos: integer;
    FNesting: integer;
    function AtOp(const AOp: TFormulaOperator): boolean;
    function AtBinary(out Kind: TFormulaShapeKind): boolean;
    procedure CheckNesting;
    procedure SetDepth(Node: TFormulaNode; ChildDepth: integer);
    function ParseExpr: TFormulaNode;
    function ParseBinary(Level: integer): TFormulaNode;
    function ParseUnary: TFormulaNode;
    function ParsePower: TFormulaNode;
    function ParsePrimary: TFormulaNode;
    function ParsePoint(Func: TFormulaFunction): TFormulaNode;
    function ParseFunction: TFormulaNode;
    procedure Error(const Msg: string);
  public
    function Parse(const Text: string; const Tokens: TFormulaTokenArray; const TokenRefs: array of integer): TFormulaNode;
  end;

function FindFunction(const Name: string; out Func: TFormulaFunction): boolean;
var
  Candidate: TFormulaFunction;
begin
  for Candidate := Low(Candidate) to High(Candidate) do
    if SameText(FUNCTION_NAMES[Candidate], Name) then
    begin
      Func := Candidate;
      Exit(True);
    end;
  Result := False;
end;

function FormulaTerm(const Text: string): string;
var
  Character: char;
  Open: integer;
begin
  Open := 0;
  for Character in Text do
    case Character of
      '(': Inc(Open);
      ')': Dec(Open);
      '?', '<', '>', '=', '&', '|':
        if Open = 0 then
          Exit('(' + Text + ')');
    end;
  Result := Text;
end;

function ReferenceStoredText(const Ref: TFormulaReference): string;
begin
  case Ref.Kind of
    rkMeasurement: Result := '@' + Ref.Id;
    rkVariable, rkPoint: Result := '{' + Ref.Id + '}';
    rkObject: Result := '{' + Ref.Id + '}.' + Ref.Prop;
  end;
end;

{ EFormulaError }

function TFormulaContext.MeasurementProblem(const Key: string): string;
begin
  Result := '';
end;

function TFormulaContext.LengthScale: double;
begin
  Result := 1;
end;

constructor EFormulaError.Create(const Msg: string; AToken: integer);
begin
  inherited Create(Msg);
  Token := AToken;
end;

{ Nodes }

function TFormulaNode.Holds(Formula: TFormula; Context: TFormulaContext): boolean;
var
  Value: double;
begin
  Value := Eval(Formula, Context);
  // Neither true nor false; it would pass for one of them unnoticed
  if IsNan(Value) or IsInfinite(Value) then
    raise EFormulaError.Create(rsFormulaNotANumber, Token);
  Result := Abs(Value) > COMPARE_TOLERANCE;
end;

function TNumberNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
begin
  Result := Value;
  if Suffix = nsNone then
    Exit;
  Result := Value * NUMBER_SUFFIX_MILLIMETRES[Suffix];
  if Assigned(Context) then
    Result := Result / Context.LengthScale;
end;

function TConstantNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
begin
  Result := Pi;
end;

function TReferenceNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
var
  Ref: TFormulaReference;
  Ok: boolean;
begin
  Ok := False;
  Ref := Formula.FReferences[Index];
  case Ref.Kind of
    rkMeasurement: Ok := Context.MeasurementValue(Ref.Id, Result);
    rkVariable: Ok := Context.VariableValue(Ref.Id, Result);
    rkObject: Ok := Context.PropertyValue(Ref.Id, Ref.Prop, Result);
  end;
  if not Ok then
    raise EFormulaError.Create(Format(rsFormulaNoValue, [ReferenceStoredText(Ref)]), Token);
end;

destructor TNegateNode.Destroy;
begin
  FreeAndNil(Operand);
  inherited Destroy;
end;

function TNegateNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
begin
  Result := -Operand.Eval(Formula, Context);
end;

destructor TBinaryNode.Destroy;
begin
  FreeAndNil(Left);
  FreeAndNil(Right);
  inherited Destroy;
end;

// Values within COMPARE_TOLERANCE are equal, so exactly one of <, == and > holds
function Compared(Kind: TFormulaShapeKind; Difference: double): boolean;
begin
  if Abs(Difference) <= COMPARE_TOLERANCE then
    Result := Kind in [fsLessEqual, fsGreaterEqual, fsEqual]
  else if Difference < 0 then
    Result := Kind in [fsLess, fsLessEqual, fsNotEqual]
  else
    Result := Kind in [fsGreater, fsGreaterEqual, fsNotEqual];
end;

function TBinaryNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
var
  LeftValue, RightValue: double;
begin
  // The right side is worked out only when the left does not settle it
  if Kind = fsAnd then
    Exit(Ord(Left.Holds(Formula, Context) and Right.Holds(Formula, Context)));
  if Kind = fsOr then
    Exit(Ord(Left.Holds(Formula, Context) or Right.Holds(Formula, Context)));
  LeftValue := Left.Eval(Formula, Context);
  RightValue := Right.Eval(Formula, Context);
  case Kind of
    fsAdd: Result := LeftValue + RightValue;
    fsSubtract: Result := LeftValue - RightValue;
    fsMultiply: Result := LeftValue * RightValue;
    fsDivide:
    begin
      if RightValue = 0 then
        raise EFormulaError.Create(rsFormulaDivideByZero, Token);
      Result := LeftValue / RightValue;
    end;
    fsPower: Result := Power(LeftValue, RightValue);
    else
    begin
      if IsNan(LeftValue) or IsInfinite(LeftValue) or IsNan(RightValue) or IsInfinite(RightValue) then
        raise EFormulaError.Create(rsFormulaNotANumber, Token);
      Result := Ord(Compared(Kind, LeftValue - RightValue));
    end;
  end;
end;

destructor TConditionNode.Destroy;
begin
  FreeAndNil(Condition);
  FreeAndNil(WhenTrue);
  FreeAndNil(WhenFalse);
  inherited Destroy;
end;

// Only the value chosen is worked out, so x == 0 ? 0 : 1 / x never divides by 0
function TConditionNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
begin
  if Condition.Holds(Formula, Context) then
    Result := WhenTrue.Eval(Formula, Context)
  else
    Result := WhenFalse.Eval(Formula, Context);
end;

destructor TFunctionNode.Destroy;
var
  Index: integer;
begin
  for Index := 0 to High(Args) do
    FreeAndNil(Args[Index]);
  inherited Destroy;
end;

// The whole number at or below Value. One COMPARE_TOLERANCE above counts as
// reached: a length of 80 worked out as 79.9999999999 still holds ten eights.
function WholeBelow(Value: double): double;
begin
  Value := Value + COMPARE_TOLERANCE;
  Result := Int(Value);
  if Result > Value then
    Result := Result - 1;
end;

// Half away from zero, as people expect; Pascal's Round rounds half to even
function RoundedToStep(Value, Step: double): double;
begin
  Result := Sign(Value) * WholeBelow(Abs(Value) / Step + 0.5) * Step;
end;

function Modulo(Value, Divisor: double): double;
var
  Times, Whole: double;
begin
  Times := Value / Divisor;
  Whole := WholeBelow(Times);
  if Abs(Times - Whole) <= COMPARE_TOLERANCE then
    Result := 0
  else
    Result := Value - Whole * Divisor;
end;

// distance and direction: Args are the two points
function TFunctionNode.EvalPoints(Formula: TFormula; Context: TFormulaContext): double;
var
  Index: integer;
  Ref: TFormulaReference;
  X, Y: array[0..1] of double;
begin
  for Index := 0 to 1 do
  begin
    Ref := Formula.FReferences[TReferenceNode(Args[Index]).Index];
    if not Context.PropertyValue(Ref.Id, 'x', X[Index]) or not Context.PropertyValue(Ref.Id, 'y', Y[Index]) then
      raise EFormulaError.Create(Format(rsFormulaNoValue, [ReferenceStoredText(Ref)]), Args[Index].Token);
  end;
  Result := Hypot(X[1] - X[0], Y[1] - Y[0]);
  if Func = ffDistance then
    Exit;
  if Result <= COMPARE_TOLERANCE then
    raise EFormulaError.Create(rsFormulaSamePlace, Token);
  // y is down, and 90 degrees points up
  Result := NormalizeAngle(RadToDeg(ArcTan2(Y[0] - Y[1], X[1] - X[0])));
end;

function TFunctionNode.Eval(Formula: TFormula; Context: TFormulaContext): double;
var
  Values: array of double;
  Index: integer;
  SumX, SumY: double;
begin
  if Func in POINT_FUNCTIONS then
    Exit(EvalPoints(Formula, Context));
  Values := nil;
  SetLength(Values, Length(Args));
  for Index := 0 to High(Args) do
    Values[Index] := Args[Index].Eval(Formula, Context);
  case Func of
    ffSin: Result := Sin(DegToRad(Values[0]));
    ffCos: Result := Cos(DegToRad(Values[0]));
    ffTan: Result := Tan(DegToRad(Values[0]));
    ffAsin, ffAcos:
    begin
      if (Values[0] < -1) or (Values[0] > 1) then
        raise EFormulaError.Create(Format(rsFormulaOutOfDomain, [FUNCTION_NAMES[Func]]), Token);
      if Func = ffAsin then
        Result := RadToDeg(ArcSin(Values[0]))
      else
        Result := RadToDeg(ArcCos(Values[0]));
    end;
    ffAtan: Result := RadToDeg(ArcTan(Values[0]));
    ffAtan2: Result := RadToDeg(ArcTan2(Values[0], Values[1]));
    ffSqrt:
    begin
      if Values[0] < 0 then
        raise EFormulaError.Create(rsFormulaSqrtNegative, Token);
      Result := Sqrt(Values[0]);
    end;
    ffAbs: Result := Abs(Values[0]);
    ffSign:
      if Abs(Values[0]) <= COMPARE_TOLERANCE then
        Result := 0
      else
        Result := Sign(Values[0]);
    ffMin:
    begin
      Result := Values[0];
      for Index := 1 to High(Values) do
        Result := Min(Result, Values[Index]);
    end;
    ffMax:
    begin
      Result := Values[0];
      for Index := 1 to High(Values) do
        Result := Max(Result, Values[Index]);
    end;
    ffSum, ffAvg:
    begin
      Result := Sum(Values);
      if Func = ffAvg then
        Result := Result / Length(Values);
    end;
    ffRound:
      if Length(Values) = 1 then
        Result := RoundedToStep(Values[0], 1)
      else if Values[1] > 0 then
        Result := RoundedToStep(Values[0], Values[1])
      else
        raise EFormulaError.Create(Format(rsFormulaStepPositive, [FUNCTION_NAMES[Func]]), Token);
    ffFloor: Result := WholeBelow(Values[0]);
    // 0 less it, as minus 0 would show its sign
    ffCeil: Result := 0 - WholeBelow(-Values[0]);
    ffMod:
    begin
      if Values[1] = 0 then
        raise EFormulaError.Create(rsFormulaDivideByZero, Token);
      Result := Modulo(Values[0], Values[1]);
    end;
    ffExp: Result := Exp(Values[0]);
    ffLn, ffLog10:
    begin
      if Values[0] <= 0 then
        raise EFormulaError.Create(Format(rsFormulaNeedsPositive, [FUNCTION_NAMES[Func]]), Token);
      if Func = ffLn then
        Result := Ln(Values[0])
      else
        Result := Log10(Values[0]);
    end;
    // The two directions added together, from 0 to 360 as a line's angle is
    ffBisect:
    begin
      SumX := Cos(DegToRad(Values[0])) + Cos(DegToRad(Values[1]));
      SumY := Sin(DegToRad(Values[0])) + Sin(DegToRad(Values[1]));
      if Hypot(SumX, SumY) < BISECT_TOLERANCE then
        raise EFormulaError.Create(rsFormulaBisectOpposite, Token);
      Result := NormalizeAngle(RadToDeg(ArcTan2(SumY, SumX)));
    end;
  end;
end;

{ TFormulaParser }

procedure TFormulaParser.Error(const Msg: string);
begin
  raise EFormulaError.Create(Msg, FPos);
end;

// Every chained operator, sign and function adds a level, so evaluating and
// freeing the tree recurse no deeper than MAX_FORMULA_DEPTH
procedure TFormulaParser.SetDepth(Node: TFormulaNode; ChildDepth: integer);
begin
  Node.Depth := ChildDepth + 1;
  if Node.Depth > MAX_FORMULA_DEPTH then
    Error(Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
end;

procedure TFormulaParser.CheckNesting;
begin
  // The formula itself is the first level, so MAX_FORMULA_DEPTH brackets fit
  if FNesting > MAX_FORMULA_DEPTH + 1 then
    Error(Format(rsFormulaTooDeep, [MAX_FORMULA_DEPTH]));
end;

function TFormulaParser.AtOp(const AOp: TFormulaOperator): boolean;
begin
  Result := (FPos <= High(FTokens)) and (FTokens[FPos].Kind = ftOperator) and (FTokens[FPos].Op = AOp);
end;

function TFormulaParser.AtBinary(out Kind: TFormulaShapeKind): boolean;
var
  Candidate: TFormulaShapeKind;
begin
  Kind := fsNumber;
  for Candidate := Low(BINARY_OPERATORS) to High(BINARY_OPERATORS) do
    if AtOp(BINARY_OPERATORS[Candidate]) then
    begin
      Kind := Candidate;
      Exit(True);
    end;
  Result := False;
end;

function TFormulaParser.Parse(const Text: string; const Tokens: TFormulaTokenArray; const TokenRefs: array of integer): TFormulaNode;
var
  Index: integer;
begin
  FText := Text;
  FTokens := Tokens;
  FTokenRefs := nil;
  SetLength(FTokenRefs, Length(TokenRefs));
  for Index := 0 to High(TokenRefs) do
    FTokenRefs[Index] := TokenRefs[Index];
  FPos := 0;
  FNesting := 0;
  Result := ParseExpr;
  if FPos <= High(FTokens) then
  begin
    FreeAndNil(Result);
    Error(Format(rsFormulaUnexpected, [Copy(FText, FTokens[FPos].Pos, FTokens[FPos].Len)]));
  end;
end;

function TFormulaParser.ParseExpr: TFormulaNode;
var
  Node: TConditionNode;
begin
  Result := ParseBinary(0);
  if not AtOp('?') then
    Exit;
  Node := TConditionNode.Create;
  Node.Token := FPos;
  Node.Condition := Result;
  Result := Node;
  // Counted here, as the values recurse after ParseUnary has returned
  Inc(FNesting);
  try
    try
      CheckNesting;
      Inc(FPos);
      Node.WhenTrue := ParseExpr();
      if not AtOp(':') then
        Error(rsFormulaExpectedColon);
      Inc(FPos);
      Node.WhenFalse := ParseExpr();
      SetDepth(Node, Max(Node.Condition.Depth, Max(Node.WhenTrue.Depth, Node.WhenFalse.Depth)));
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    Dec(FNesting);
  end;
end;

// The operators of BINARY_LEVELS[Level], grouping from the left
function TFormulaParser.ParseBinary(Level: integer): TFormulaNode;
var
  Node: TBinaryNode;
  Kind, Next: TFormulaShapeKind;
begin
  if Level > High(BINARY_LEVELS) then
    Exit(ParseUnary);
  Result := ParseBinary(Level + 1);
  while AtBinary(Kind) and (Kind in BINARY_LEVELS[Level]) do
  begin
    Node := TBinaryNode.Create;
    Node.Token := FPos;
    Node.Kind := Kind;
    Node.Left := Result;
    Result := Node;
    Inc(FPos);
    try
      Node.Right := ParseBinary(Level + 1);
      SetDepth(Node, Max(Node.Left.Depth, Node.Right.Depth));
      // 1 < x < 3 would compare 3 with the answer to 1 < x
      if (Kind in COMPARISONS) and AtBinary(Next) and (Next in COMPARISONS) then
        Error(rsFormulaChained);
    except
      FreeAndNil(Result);
      raise;
    end;
  end;
end;

// Every recursion of the parser but a condition's passes through here, so
// counting here bounds the stack for brackets and signs that add no node
function TFormulaParser.ParseUnary: TFormulaNode;
var
  Node: TNegateNode;
begin
  Inc(FNesting);
  try
    CheckNesting;
    // In ObjFPC mode a bare ParseUnary here is the result variable; the
    // brackets make it a recursive call
    if AtOp('+') then
    begin
      Inc(FPos);
      Exit(ParseUnary());
    end;
    if AtOp('-') then
    begin
      Node := TNegateNode.Create;
      Node.Token := FPos;
      Inc(FPos);
      try
        Node.Operand := ParseUnary();
        SetDepth(Node, Node.Operand.Depth);
      except
        FreeAndNil(Node);
        raise;
      end;
      Exit(Node);
    end;
    Result := ParsePower;
  finally
    Dec(FNesting);
  end;
end;

function TFormulaParser.ParsePower: TFormulaNode;
var
  Node: TBinaryNode;
begin
  Result := ParsePrimary;
  if AtOp('^') then
  begin
    Node := TBinaryNode.Create;
    Node.Token := FPos;
    Node.Kind := fsPower;
    Node.Left := Result;
    Result := Node;
    Inc(FPos);
    // The exponent may carry its own sign: 2^-1
    try
      Node.Right := ParseUnary;
      SetDepth(Node, Max(Node.Left.Depth, Node.Right.Depth));
    except
      FreeAndNil(Result);
      raise;
    end;
  end;
end;

function TFormulaParser.ParsePrimary: TFormulaNode;
var
  Tok: TFormulaToken;
begin
  if FPos > High(FTokens) then
    Error(rsFormulaEndsTooSoon);
  Tok := FTokens[FPos];
  case Tok.Kind of
    ftNumber:
    begin
      Result := TNumberNode.Create;
      Result.Token := FPos;
      TNumberNode(Result).Value := Tok.Value;
      TNumberNode(Result).Suffix := Tok.Suffix;
      Inc(FPos);
    end;
    ftMeasurement, ftVariable, ftObjectRef, ftIdRef:
    begin
      Result := TReferenceNode.Create;
      Result.Token := FPos;
      TReferenceNode(Result).Index := FTokenRefs[FPos];
      Inc(FPos);
    end;
    ftName:
      if IsConstantName(Tok.Name) then
      begin
        Result := TConstantNode.Create;
        Result.Token := FPos;
        Inc(FPos);
      end
      else
        Result := ParseFunction;
    ftOperator:
      if Tok.Op = '(' then
      begin
        Inc(FPos);
        Result := ParseExpr;
        if not AtOp(')') then
        begin
          FreeAndNil(Result);
          Error(rsFormulaExpectedClose);
        end;
        Inc(FPos);
      end
      else
        Error(rsFormulaExpectedValue);
    else
      Error(rsFormulaExpectedValue);
  end;
end;

// A point named alone, as an argument of distance or direction
function TFormulaParser.ParsePoint(Func: TFormulaFunction): TFormulaNode;
begin
  if (FPos > High(FTokens)) or not (FTokens[FPos].Kind in [ftName, ftIdRef]) or (FTokens[FPos].Prop <> '') or (FTokenRefs[FPos] < 0) then
    Error(Format(rsFormulaNeedsPoints, [FUNCTION_NAMES[Func]]));
  Result := TReferenceNode.Create;
  Result.Token := FPos;
  TReferenceNode(Result).Index := FTokenRefs[FPos];
  Inc(FPos);
  // Anything after it but the next point, as in distance(A + 1, B)
  if (FPos <= High(FTokens)) and not AtOp(',') and not AtOp(')') then
  begin
    FreeAndNil(Result);
    Error(Format(rsFormulaNeedsPoints, [FUNCTION_NAMES[Func]]));
  end;
end;

function TFormulaParser.ParseFunction: TFormulaNode;
var
  Node: TFunctionNode;
  Func: TFormulaFunction;
  NameToken, ArgCount: integer;
begin
  // Names were checked by TFormula, so any but a constant is a known function
  FindFunction(FTokens[FPos].Name, Func);
  NameToken := FPos;
  Node := TFunctionNode.Create;
  Node.Token := NameToken;
  Node.Func := Func;
  try
    Inc(FPos);
    if not AtOp('(') then
      Error(Format(rsFormulaExpectedBracket, [FUNCTION_NAMES[Func]]));
    Inc(FPos);
    repeat
      ArgCount := Length(Node.Args);
      SetLength(Node.Args, ArgCount + 1);
      Node.Args[ArgCount] := nil;
      if Func in POINT_FUNCTIONS then
        Node.Args[ArgCount] := ParsePoint(Func)
      else
        Node.Args[ArgCount] := ParseExpr;
      Node.Depth := Max(Node.Depth, Node.Args[ArgCount].Depth);
      if not AtOp(',') then
        Break;
      Inc(FPos);
    until False;
    if not AtOp(')') then
      Error(rsFormulaExpectedClose);
    Inc(FPos);
    SetDepth(Node, Node.Depth);
    ArgCount := Length(Node.Args);
    if (ArgCount < FUNCTION_MIN_ARGS[Func]) or ((FUNCTION_MAX_ARGS[Func] >= 0) and (ArgCount > FUNCTION_MAX_ARGS[Func])) then
    begin
      FPos := NameToken;
      if FUNCTION_MAX_ARGS[Func] < 0 then
        Error(Format(rsFormulaArgCountAtLeast, [FUNCTION_NAMES[Func], FUNCTION_MIN_ARGS[Func]]))
      else if FUNCTION_MAX_ARGS[Func] > FUNCTION_MIN_ARGS[Func] then
        Error(Format(rsFormulaArgCountRange, [FUNCTION_NAMES[Func], FUNCTION_MIN_ARGS[Func], FUNCTION_MAX_ARGS[Func]]))
      else
        Error(Format(rsFormulaArgCount, [FUNCTION_NAMES[Func], FUNCTION_MIN_ARGS[Func]]));
    end;
  except
    FreeAndNil(Node);
    raise;
  end;
  Result := Node;
end;

{ TFormula }

destructor TFormula.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TFormula.Clear;
begin
  FreeAndNil(FRoot);
  FTokens := nil;
  FTokenRefs := nil;
  FReferences := nil;
  FValid := False;
  FErrorMessage := '';
  FErrorPos := 0;
  FErrorToken := -1;
end;

procedure TFormula.SetError(const Msg: string; Pos, Token: integer);
begin
  FErrorMessage := Msg;
  FErrorPos := Pos;
  FErrorToken := Token;
end;

function TFormula.Parse(const Text: string; Resolver: TNameResolver): boolean;
begin
  Result := DoParse(Text, ffDisplay, Resolver);
end;

function TFormula.ParseStored(const Text: string): boolean;
begin
  Result := DoParse(Text, ffStored, nil);
end;

function TFormula.DoParse(const Text: string; Form: TFormulaTextForm; Resolver: TNameResolver): boolean;
var
  Tokens: TFormulaTokenArray;
  Msg, Key, Id, Prop, Name, Stored: string;
  ErrPos, TokenIndex, StoredPos, Last, ReferenceCount: integer;
  Ref: TFormulaReference;
  Func: TFormulaFunction;
  Parser: TFormulaParser;
  // InPointPlace for each token read so far
  PointPlaces: array of boolean;
  // Each reference's index, by its kind, ID and property, ignoring case
  Seen: specialize TDictionary<string, integer>;

  function Fail(const AMsg: string; APos: integer): boolean;
  begin
    SetError(AMsg, APos, -1);
    FStoredText := Text;
    Result := False;
  end;

  // Looked up, as a formula may have thousands; FReferences grows by doubling
  // and is cut to ReferenceCount once all are read
  function AddReference(const NewRef: TFormulaReference): integer;
  var
    SeenKey: string;
  begin
    SeenKey := IntToStr(Ord(NewRef.Kind)) + #0 + LowerCase(NewRef.Id) + #0 + LowerCase(NewRef.Prop);
    if Seen.TryGetValue(SeenKey, Result) then
      Exit;
    Result := ReferenceCount;
    if Result = Length(FReferences) then
      SetLength(FReferences, Max(8, 2 * Result));
    FReferences[Result] := NewRef;
    Inc(ReferenceCount);
    Seen.Add(SeenKey, Result);
  end;

  // Whether the token is where distance and direction have a point: after the
  // function's bracket, or after a point there and a comma. Known already for
  // the tokens before it.
  function InPointPlace(TokenIndex: integer): boolean;
  begin
    if (TokenIndex < 2) or (Tokens[TokenIndex - 1].Kind <> ftOperator) then
      Exit(False);
    if Tokens[TokenIndex - 1].Op = ',' then
      Exit(PointPlaces[TokenIndex - 2]);
    Result := (Tokens[TokenIndex - 1].Op = '(') and (Tokens[TokenIndex - 2].Kind = ftName) and
      IsPointFunction(Tokens[TokenIndex - 2].Name);
  end;

  // Resolves names; False with the error set when one is unknown
  function CollectReferences: boolean;
  var
    TokenIndex: integer;
  begin
    for TokenIndex := 0 to High(Tokens) do
    begin
      FTokenRefs[TokenIndex] := -1;
      PointPlaces[TokenIndex] := InPointPlace(TokenIndex);
      Ref := Default(TFormulaReference);
      case Tokens[TokenIndex].Kind of
        ftMeasurement:
        begin
          Ref.Kind := rkMeasurement;
          if Form = ffStored then
            Ref.Id := Tokens[TokenIndex].Name
          else if Resolver.ResolveMeasurement(Tokens[TokenIndex].Name, Key) then
            Ref.Id := Key
          else
            Exit(Fail(Format(rsFormulaUnknownMeasurement, [Tokens[TokenIndex].Name]), Tokens[TokenIndex].Pos));
          FTokenRefs[TokenIndex] := AddReference(Ref);
        end;
        ftVariable:
        begin
          if not Resolver.ResolveVariable(Tokens[TokenIndex].Name, Id) then
            Exit(Fail(Format(rsFormulaUnknownVariable, [Tokens[TokenIndex].Name]), Tokens[TokenIndex].Pos));
          Ref.Kind := rkVariable;
          Ref.Id := Id;
          FTokenRefs[TokenIndex] := AddReference(Ref);
        end;
        ftObjectRef:
        begin
          if Form = ffStored then
            Exit(Fail(rsFormulaNamesNotIds, Tokens[TokenIndex].Pos));
          if not Resolver.ResolveObject(Tokens[TokenIndex].Name, Id) then
            Exit(Fail(Format(rsFormulaUnknownName, [Tokens[TokenIndex].Name]), Tokens[TokenIndex].Pos));
          if not Resolver.ResolveProperty(Id, Tokens[TokenIndex].Prop, Prop) then
            Exit(Fail(Format(rsFormulaUnknownProperty, [Tokens[TokenIndex].Name, Tokens[TokenIndex].Prop]), Tokens[TokenIndex].Pos +
              Length(Tokens[TokenIndex].Name) + 1));
          Ref.Kind := rkObject;
          Ref.Id := Id;
          Ref.Prop := Prop;
          FTokenRefs[TokenIndex] := AddReference(Ref);
        end;
        ftIdRef:
        begin
          if (Tokens[TokenIndex].Prop = '') and PointPlaces[TokenIndex] then
            Ref.Kind := rkPoint
          else if Tokens[TokenIndex].Prop = '' then
            Ref.Kind := rkVariable
          else
            Ref.Kind := rkObject;
          Ref.Id := Tokens[TokenIndex].Name;
          Ref.Prop := CanonicalProperty(Tokens[TokenIndex].Prop);
          FTokenRefs[TokenIndex] := AddReference(Ref);
        end;
        ftName:
          if not FindFunction(Tokens[TokenIndex].Name, Func) and not IsConstantName(Tokens[TokenIndex].Name) then
          begin
            Name := Tokens[TokenIndex].Name;
            if Form = ffStored then
              Exit(Fail(rsFormulaNamesNotIds, Tokens[TokenIndex].Pos));
            if PointPlaces[TokenIndex] and Resolver.ResolveObject(Name, Id) then
            begin
              // Only points have a place across
              if not Resolver.ResolveProperty(Id, 'x', Prop) then
                Exit(Fail(Format(rsFormulaNotAPoint, [Name]), Tokens[TokenIndex].Pos));
              Ref.Kind := rkPoint;
              Ref.Id := Id;
              FTokenRefs[TokenIndex] := AddReference(Ref);
              Continue;
            end;
            if Resolver.ResolveObject(Name, Id) then
              Exit(Fail(Format(rsFormulaNeedsProperty, [Name, Name, Name]), Tokens[TokenIndex].Pos));
            if Resolver.ResolveVariable(Name, Id) then
              Exit(Fail(Format(rsFormulaMissingHash, [Name, Name]), Tokens[TokenIndex].Pos));
            Exit(Fail(Format(rsFormulaUnknownName, [Name]), Tokens[TokenIndex].Pos));
          end;
      end;
    end;
    Result := True;
  end;

begin
  Clear;
  if Trim(Text) = '' then
    Exit(Fail(rsFormulaEmpty, 1));
  if not TokenizeFormula(Text, Form, Tokens, Msg, ErrPos) then
    Exit(Fail(Msg, ErrPos));

  // Resolve names and collect references
  SetLength(FTokenRefs, Length(Tokens));
  PointPlaces := nil;
  SetLength(PointPlaces, Length(Tokens));
  ReferenceCount := 0;
  Seen := specialize TDictionary<string, integer>.Create;
  try
    if not CollectReferences then
      Exit(False);
  finally
    FreeAndNil(Seen);
    SetLength(FReferences, ReferenceCount);
  end;

  // Parse into an expression tree
  Parser := TFormulaParser.Create;
  try
    try
      FRoot := Parser.Parse(Text, Tokens, FTokenRefs);
    except
      on ParseError: EFormulaError do
      begin
        if ParseError.Token <= High(Tokens) then
          ErrPos := Tokens[ParseError.Token].Pos
        else
          ErrPos := Length(TrimRight(Text)) + 1; // ran out of tokens
        Msg := ParseError.Message;
        FReferences := nil;
        FTokenRefs := nil;
        Exit(Fail(Msg, ErrPos));
      end;
    end;
  finally
    FreeAndNil(Parser);
  end;

  // Build the stored form, keeping the user's spacing and number spelling
  Stored := '';
  Last := 1;
  for TokenIndex := 0 to High(Tokens) do
  begin
    Stored := Stored + Copy(Text, Last, Tokens[TokenIndex].Pos - Last);
    StoredPos := Length(Stored) + 1;
    if FTokenRefs[TokenIndex] >= 0 then
      Stored := Stored + ReferenceStoredText(FReferences[FTokenRefs[TokenIndex]])
    else
      Stored := Stored + Copy(Text, Tokens[TokenIndex].Pos, Tokens[TokenIndex].Len);
    Last := Tokens[TokenIndex].Pos + Tokens[TokenIndex].Len;
    Tokens[TokenIndex].Len := Length(Stored) + 1 - StoredPos;
    Tokens[TokenIndex].Pos := StoredPos;
  end;
  Stored := Stored + Copy(Text, Last, MaxInt);

  FStoredText := Stored;
  FTokens := Tokens;
  FValid := True;
  Result := True;
end;

function TFormula.Evaluate(Context: TFormulaContext; out Value: double): boolean;
var
  SavedMask: TFPUExceptionMask;
begin
  Value := 0;
  if not FValid then
  begin
    if FErrorMessage = '' then
      SetError(rsFormulaEmpty, 1, -1);
    Exit(False);
  end;
  FErrorMessage := '';
  FErrorPos := 0;
  FErrorToken := -1;
  // With FPU exceptions masked, overflow and invalid operations give
  // infinity or NaN, caught below. Unmasked, x87 exceptions (used by Power)
  // can be raised later, outside this method.
  SavedMask := GetExceptionMask;
  SetExceptionMask(SavedMask + [exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);
  try
    try
      Value := FRoot.Eval(Self, Context);
      if IsNan(Value) or IsInfinite(Value) then
      begin
        Value := 0;
        SetError(rsFormulaNotANumber, 0, -1);
        Exit(False);
      end;
      Result := True;
    except
      on Failure: EFormulaError do
      begin
        Value := 0;
        SetError(Failure.Message, FTokens[Failure.Token].Pos, Failure.Token);
        Result := False;
      end;
      on Failure: EMathError do
      begin
        Value := 0;
        SetError(rsFormulaNotANumber, 0, -1);
        Result := False;
      end;
    end;
  finally
    ClearExceptions(False);
    SetExceptionMask(SavedMask);
  end;
end;

function TFormula.BuildDisplay(Resolver: TNameResolver; out TokenPos: TFormulaTokenArray): string;
var
  TokenIndex, Last: integer;
  Ref: TFormulaReference;
  Name, Piece: string;
begin
  TokenPos := Copy(FTokens);
  if not FValid then
    Exit(FStoredText);
  Result := '';
  Last := 1;
  for TokenIndex := 0 to High(FTokens) do
  begin
    Result := Result + Copy(FStoredText, Last, FTokens[TokenIndex].Pos - Last);
    TokenPos[TokenIndex].Pos := Length(Result) + 1;
    if FTokenRefs[TokenIndex] >= 0 then
    begin
      Ref := FReferences[FTokenRefs[TokenIndex]];
      case Ref.Kind of
        rkMeasurement: Piece := '@' + Ref.Id;
        // An ID with no current name (deleted object) stays in ID form
        rkVariable:
          if Resolver.VariableName(Ref.Id, Name) then
            Piece := '#' + Name
          else
            Piece := ReferenceStoredText(Ref);
        rkObject:
          if Resolver.ObjectName(Ref.Id, Name) then
            Piece := Name + '.' + Ref.Prop
          else
            Piece := ReferenceStoredText(Ref);
        rkPoint:
          if Resolver.ObjectName(Ref.Id, Name) then
            Piece := Name
          else
            Piece := ReferenceStoredText(Ref);
      end;
    end
    else
      Piece := Copy(FStoredText, FTokens[TokenIndex].Pos, FTokens[TokenIndex].Len);
    Result := Result + Piece;
    TokenPos[TokenIndex].Len := Length(Piece);
    Last := FTokens[TokenIndex].Pos + FTokens[TokenIndex].Len;
  end;
  Result := Result + Copy(FStoredText, Last, MaxInt);
end;

function TFormula.DisplayText(Resolver: TNameResolver): string;
var
  TokenPos: TFormulaTokenArray;
begin
  Result := BuildDisplay(Resolver, TokenPos);
end;

function TFormula.DisplayErrorPos(Resolver: TNameResolver): integer;
var
  TokenPos: TFormulaTokenArray;
begin
  if not FValid or (FErrorToken < 0) then
    Exit(FErrorPos);
  BuildDisplay(Resolver, TokenPos);
  Result := TokenPos[FErrorToken].Pos;
end;

function TFormula.IsLiteral: boolean;
begin
  Result := FValid and ((FRoot is TNumberNode) or ((FRoot is TNegateNode) and (TNegateNode(FRoot).Operand is TNumberNode)));
end;

function TFormula.LiteralSuffix: TNumberSuffix;
var
  Node: TFormulaNode;
begin
  Result := nsNone;
  if not IsLiteral then
    Exit;
  Node := FRoot;
  if Node is TNegateNode then
    Node := TNegateNode(Node).Operand;
  Result := FTokens[Node.Token].Suffix;
end;

function IsPointFunction(const Name: string): boolean;
var
  Func: TFormulaFunction;
begin
  Result := FindFunction(Name, Func) and (Func in POINT_FUNCTIONS);
end;

function FormulaFunctions: TFormulaFunctionInfoArray;
var
  Func: TFormulaFunction;
begin
  Result := nil;
  SetLength(Result, Ord(High(TFormulaFunction)) + 1);
  for Func := Low(TFormulaFunction) to High(TFormulaFunction) do
  begin
    Result[Ord(Func)].Name := FUNCTION_NAMES[Func];
    Result[Ord(Func)].MinArgs := FUNCTION_MIN_ARGS[Func];
    Result[Ord(Func)].MaxArgs := FUNCTION_MAX_ARGS[Func];
    Result[Ord(Func)].Arguments := FUNCTION_ARGUMENT_NAMES[Func];
    Result[Ord(Func)].Description := FUNCTION_DESCRIPTIONS[Func];
  end;
end;

function TFormula.Shape: TFormulaShape;
var
  Nodes: TFormulaShape;
  Count: integer;

  function Add(Node: TFormulaNode): integer;
  var
    Index, Child: integer;
  begin
    Result := Count;
    Inc(Count);
    if Count > Length(Nodes) then
      SetLength(Nodes, Count * 2);
    Nodes[Result] := Default(TFormulaShapeNode);
    Nodes[Result].Token := Node.Token;
    Nodes[Result].Reference := -1;
    if Node is TNumberNode then
    begin
      Nodes[Result].Kind := fsNumber;
      Nodes[Result].Value := TNumberNode(Node).Value;
      Nodes[Result].Suffix := TNumberNode(Node).Suffix;
    end
    else if Node is TConstantNode then
      Nodes[Result].Kind := fsConstant
    else if Node is TReferenceNode then
    begin
      Nodes[Result].Kind := fsReference;
      Nodes[Result].Reference := TReferenceNode(Node).Index;
    end
    else if Node is TNegateNode then
    begin
      Nodes[Result].Kind := fsNegate;
      Child := Add(TNegateNode(Node).Operand);
      Nodes[Result].Children := [Child];
    end
    else if Node is TBinaryNode then
    begin
      Nodes[Result].Kind := TBinaryNode(Node).Kind;
      Child := Add(TBinaryNode(Node).Left);
      Nodes[Result].Children := [Child];
      Child := Add(TBinaryNode(Node).Right);
      Insert(Child, Nodes[Result].Children, 1);
    end
    else if Node is TConditionNode then
    begin
      Nodes[Result].Kind := fsCondition;
      Child := Add(TConditionNode(Node).Condition);
      Nodes[Result].Children := [Child];
      Child := Add(TConditionNode(Node).WhenTrue);
      Insert(Child, Nodes[Result].Children, 1);
      Child := Add(TConditionNode(Node).WhenFalse);
      Insert(Child, Nodes[Result].Children, 2);
    end
    else if Node is TFunctionNode then
    begin
      Nodes[Result].Kind := fsFunction;
      Nodes[Result].FunctionName := FUNCTION_NAMES[TFunctionNode(Node).Func];
      for Index := 0 to High(TFunctionNode(Node).Args) do
      begin
        Child := Add(TFunctionNode(Node).Args[Index]);
        Insert(Child, Nodes[Result].Children, Length(Nodes[Result].Children));
      end;
    end;
  end;

begin
  Result := nil;
  if not FValid or not Assigned(FRoot) then
    Exit;
  Nodes := nil;
  Count := 0;
  Add(FRoot);
  SetLength(Nodes, Count);
  Result := Nodes;
end;

function TFormula.StoredTokenSpan(Token: integer; out Pos, Len: integer): boolean;
begin
  Pos := 0;
  Len := 0;
  Result := FValid and (Token >= 0) and (Token <= High(FTokens));
  if not Result then
    Exit;
  Pos := FTokens[Token].Pos;
  Len := FTokens[Token].Len;
end;

function TFormula.DisplayTokenSpan(Resolver: TNameResolver; Token: integer; out Pos, Len: integer): boolean;
var
  TokenPos: TFormulaTokenArray;
begin
  Pos := 0;
  Len := 0;
  Result := FValid and (Token >= 0) and (Token <= High(FTokens));
  if not Result then
    Exit;
  BuildDisplay(Resolver, TokenPos);
  Pos := TokenPos[Token].Pos;
  Len := TokenPos[Token].Len;
end;

end.
