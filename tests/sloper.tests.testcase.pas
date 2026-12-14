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

// Base test cases: tolerance helpers, and a pattern to build in with its
// helpers. Never compare floats exactly.
unit Sloper.Tests.TestCase;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Piece, Sloper.Core.Pattern;

const
  // The same sum worked out another way
  EXACT_TOLERANCE = 1e-9;
  FINE_TOLERANCE = 1e-6;
  // A curve approximated, or a value rounded as it is shown; DEFAULT_TOLERANCE,
  // 0.001 mm, is between
  LOOSE_TOLERANCE = 0.01;

type
  TOSTestCase = class(TTestCase)
  protected
    procedure AssertNear(const Msg: string; Expected, Actual: double;
      Tolerance: double = DEFAULT_TOLERANCE);
    procedure AssertPointsNear(const Msg: string; const Expected, Actual: TVec2;
      Tolerance: double = DEFAULT_TOLERANCE);
  end;

  // A test with a pattern of its own, FPattern, made empty for each test
  TPatternTestCase = class(TOSTestCase)
  protected
    FPattern: TPattern;
    procedure SetUp; override;
    procedure TearDown; override;
    // Obj, or the test fails with the pattern's reason for refusing it
    function Check(Obj: TObject): TObject;
    // A free point at X, Y, or at the formulas XText, YText, named AName or,
    // without one, the next free name
    function AddPoint(const AName: string; X, Y: double): TFreePoint; overload;
    function AddPoint(X, Y: double): TFreePoint; overload;
    function AddPoint(const AName, XText, YText: string): TFreePoint; overload;
    // The point is valid and at X, Y
    procedure AssertAt(const Msg: string; Point: TPointObject; X, Y: double); overload;
    procedure AssertAt(const Msg, Key: string; X, Y: double); overload;
    // A piece with a 10 mm allowance, its outline lines through points at
    // Xs, Ys, closed back to the first
    function AddShape(const AName: string; const Xs, Ys: array of double): TPieceObject;
    // The key of the piece's edge from A to B, either way round
    function EdgeBetween(Piece: TPieceObject; const A, B: TVec2): string;
  end;

implementation

uses
  SysUtils, Sloper.Core.EvalTypes;

function NumberText(Value: double): string;
var
  Fixed: TFormatSettings;
begin
  Fixed := DefaultFormatSettings;
  Fixed.DecimalSeparator := '.';
  Result := FloatToStr(Value, Fixed);
end;

procedure TOSTestCase.AssertNear(const Msg: string; Expected, Actual: double;
  Tolerance: double);
begin
  AssertEquals(Msg, Expected, Actual, Tolerance);
end;

procedure TOSTestCase.AssertPointsNear(const Msg: string; const Expected,
  Actual: TVec2; Tolerance: double);
begin
  if not PointsNear(Expected, Actual, Tolerance) then
    Fail(Format('%s: expected (%.4f, %.4f) but was (%.4f, %.4f)',
      [Msg, Expected.X, Expected.Y, Actual.X, Actual.Y]));
end;

{ TPatternTestCase }

procedure TPatternTestCase.SetUp;
begin
  FPattern := TPattern.Create;
end;

procedure TPatternTestCase.TearDown;
begin
  FreeAndNil(FPattern);
end;

function TPatternTestCase.Check(Obj: TObject): TObject;
begin
  if not Assigned(Obj) then
    Fail('Refused: ' + FPattern.LastError);
  Result := Obj;
end;

function TPatternTestCase.AddPoint(const AName: string; X, Y: double): TFreePoint;
begin
  Result := AddPoint(AName, NumberText(X), NumberText(Y));
end;

function TPatternTestCase.AddPoint(X, Y: double): TFreePoint;
begin
  Result := AddPoint('', X, Y);
end;

function TPatternTestCase.AddPoint(const AName, XText, YText: string): TFreePoint;
begin
  Result := TFreePoint(Check(FPattern.AddFreePoint(AName, XText, YText)));
end;

procedure TPatternTestCase.AssertAt(const Msg: string; Point: TPointObject; X, Y: double);
begin
  AssertNotNull(Msg + ': no point', Point);
  AssertTrue(Msg + ' state: ' + Point.Message, Point.State = esValid);
  AssertPointsNear(Msg, Vec2(X, Y), Point.Position);
end;

procedure TPatternTestCase.AssertAt(const Msg, Key: string; X, Y: double);
begin
  AssertAt(Msg, FPattern.FindNode(Key) as TPointObject, X, Y);
end;

function TPatternTestCase.AddShape(const AName: string; const Xs, Ys: array of double): TPieceObject;
var
  Keys: array of string;
  Index: integer;
  Path: TPiecePath;
begin
  Keys := nil;
  SetLength(Keys, Length(Xs));
  for Index := 0 to High(Xs) do
    Keys[Index] := AddPoint(Xs[Index], Ys[Index]).Key;
  Path := nil;
  SetLength(Path, Length(Keys));
  for Index := 0 to High(Keys) do
  begin
    Path[Index].EdgeKey := FPattern.AddLine(Keys[Index], Keys[(Index + 1) mod Length(Keys)], erOutline).Key;
    Path[Index].Reversed := False;
  end;
  FPattern.Evaluate;
  Result := TPieceObject(Check(FPattern.AddPiece(AName, Path, '10')));
  FPattern.Evaluate;
end;

function TPatternTestCase.EdgeBetween(Piece: TPieceObject; const A, B: TVec2): string;
var
  Index: integer;
  Edge: TEdgeObject;
  Start, Finish: TVec2;
begin
  for Index := 0 to High(Piece.Path) do
  begin
    Edge := TEdgeObject(FPattern.FindNode(Piece.Path[Index].EdgeKey));
    Start := Edge.PointAtLength(0);
    Finish := Edge.PointAtLength(Edge.Length);
    if (PointsNear(Start, A) and PointsNear(Finish, B)) or (PointsNear(Start, B) and PointsNear(Finish, A)) then
      Exit(Edge.Key);
  end;
  Fail('No edge');
  Result := '';
end;

end.
