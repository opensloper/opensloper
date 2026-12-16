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


// The fit view file: written and read back, and refused when it is not one
unit Sloper.Tests.FitView;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Geometry, Sloper.Core.Geometry3, Sloper.Core.Mesher,
  Sloper.Core.BodyForm, Sloper.Core.FitView;

type
  TTestFitView = class(TOSTestCase)
  private
    function SquareView(WithBody: boolean): TFitView;
    procedure AssertRefused(const Msg, Text, Expected: string);
  published
    procedure TestReadsBackWhatItWrites;
    procedure TestWithoutBodyOrEase;
    procedure TestRefusesWhatIsNotOne;
  end;

implementation

uses
  Sloper.Core.FileLimits;

const
  // mm: coordinates are written to a hundredth
  WRITTEN_TOLERANCE = 0.005;

// A square of two triangles, draped a little, and a one-triangle body
function TTestFitView.SquareView(WithBody: boolean): TFitView;
var
  Copy: TFitViewCopy;
begin
  Result := Default(TFitView);
  Result.Name := 'Square "test"';
  Result.Frame := 120;
  Copy := Default(TFitViewCopy);
  Copy.Name := 'square Front 1';
  Copy.Color := '#5B8DB8';
  Copy.Summary := ['Stretch: 2.0% over 95% of it', 'Ease: 3.0 mm at least'];
  Copy.Mesh.Points := [Vec2(0, 0), Vec2(100, 0), Vec2(100, 100), Vec2(0, 100)];
  SetLength(Copy.Mesh.Triangles, 2);
  Copy.Mesh.Triangles[0].First := 0;
  Copy.Mesh.Triangles[0].Second := 1;
  Copy.Mesh.Triangles[0].Third := 2;
  Copy.Mesh.Triangles[1].First := 0;
  Copy.Mesh.Triangles[1].Second := 2;
  Copy.Mesh.Triangles[1].Third := 3;
  Copy.Vertices := [Vec3(0, -50, 1000), Vec3(101.234, -50, 1000), Vec3(101.234, -48.5, 900), Vec3(0, -48.5, 900)];
  Copy.Largest := [1.0123, 1.02];
  Copy.Smallest := [0.99, 1];
  Copy.Ease := [12.5, 11.25, -0.5, 3];
  Result.Copies := [Copy];
  Result.HasBody := WithBody;
  if WithBody then
  begin
    Result.Body.Vertices := [Vec3(0, 0, 0), Vec3(100, 0, 0), Vec3(0, 0, 1000)];
    SetLength(Result.Body.Triangles, 1);
    Result.Body.Triangles[0].First := 0;
    Result.Body.Triangles[0].Second := 1;
    Result.Body.Triangles[0].Third := 2;
  end;
end;

procedure TTestFitView.AssertRefused(const Msg, Text, Expected: string);
var
  View: TFitView;
  Err: string;
begin
  AssertFalse(Msg, ReadFitView(Text, View, Err));
  AssertEquals(Msg, Expected, Err);
  AssertEquals(Msg + ': nothing kept', 0, Length(View.Copies));
end;

procedure TTestFitView.TestReadsBackWhatItWrites;
var
  Written, Read: TFitView;
  Err, Text: string;
  Index: integer;
begin
  Written := SquareView(True);
  Text := FitViewToText(Written);
  AssertTrue(Err, ReadFitView(Text, Read, Err));
  AssertEquals('name', Written.Name, Read.Name);
  AssertEquals('frame', 120, Read.Frame);
  AssertEquals('copies', 1, Length(Read.Copies));
  AssertEquals('copy name', 'square Front 1', Read.Copies[0].Name);
  AssertEquals('colour', '#5B8DB8', Read.Copies[0].Color);
  AssertEquals('summary', 2, Length(Read.Copies[0].Summary));
  AssertEquals('summary line', 'Ease: 3.0 mm at least', Read.Copies[0].Summary[1]);
  AssertEquals('vertices', 4, Length(Read.Copies[0].Vertices));
  for Index := 0 to 3 do
  begin
    AssertNear('x', Written.Copies[0].Vertices[Index].X, Read.Copies[0].Vertices[Index].X, WRITTEN_TOLERANCE);
    AssertNear('z', Written.Copies[0].Vertices[Index].Z, Read.Copies[0].Vertices[Index].Z, WRITTEN_TOLERANCE);
    AssertPointsNear('flat', Written.Copies[0].Mesh.Points[Index], Read.Copies[0].Mesh.Points[Index], WRITTEN_TOLERANCE);
    AssertNear('ease', Written.Copies[0].Ease[Index], Read.Copies[0].Ease[Index], WRITTEN_TOLERANCE);
  end;
  AssertEquals('triangles', 2, Length(Read.Copies[0].Mesh.Triangles));
  AssertEquals('a corner', 3, Read.Copies[0].Mesh.Triangles[1].Third);
  AssertNear('largest', 1.0123, Read.Copies[0].Largest[0], EXACT_TOLERANCE);
  AssertNear('smallest', 0.99, Read.Copies[0].Smallest[0], EXACT_TOLERANCE);
  AssertTrue('a body', Read.HasBody);
  AssertEquals('body vertices', 3, Length(Read.Body.Vertices));
  AssertEquals('body triangle', 2, Read.Body.Triangles[0].Third);
  // Written again, it is the same text
  AssertEquals('stable', Text, FitViewToText(Read));
end;

procedure TTestFitView.TestWithoutBodyOrEase;
var
  View, Read: TFitView;
  Text, Err: string;
begin
  View := SquareView(False);
  View.Copies[0].Ease := nil;
  Text := FitViewToText(View);
  AssertEquals('no body', 0, Pos('"body"', Text));
  AssertEquals('no ease', 0, Pos('"ease"', Text));
  AssertTrue(Err, ReadFitView(Text, Read, Err));
  AssertFalse('no body', Read.HasBody);
  AssertEquals('no ease', 0, Length(Read.Copies[0].Ease));
  // A drape with no copies placed
  View.Copies := nil;
  AssertTrue(Err, ReadFitView(FitViewToText(View), Read, Err));
  AssertEquals('none', 0, Length(Read.Copies));
end;

procedure TTestFitView.TestRefusesWhatIsNotOne;
var
  Good: string;

  function Changed(const Old, New: string): string;
  begin
    AssertTrue('in the text: ' + Old, Pos(Old, Good) > 0);
    Result := StringReplace(Good, Old, New, []);
  end;

var
  View: TFitView;
  Err: string;
begin
  Good := FitViewToText(SquareView(True));
  AssertFalse('not JSON', ReadFitView('{', View, Err));
  AssertRefused('a result', Changed('"fit-view"', '"blender-result"'), rsFitViewWrongFormat);
  AssertFalse('newer', ReadFitView(Changed('"version": 1', '"version": 2'), View, Err));
  AssertTrue(Err, Pos('newer', Err) > 0);
  AssertRefused('cm', Changed('"units": "mm"', '"units": "cm"'), Format(rsFitViewUnits, ['cm']));
  AssertRefused('no copies', Changed('"copies"', '"pieces"'), rsFitViewWrongFormat);
  AssertRefused('a colour', Changed('"#5B8DB8"', '"blue"'), Format(rsFitViewBadCopy, [1]));
  AssertRefused('a corner beyond', Changed('"triangles": [0, 1, 2, 0, 2, 3]', '"triangles": [0, 1, 2, 0, 2, 4]'),
    Format(rsFitViewBadCopy, [1]));
  AssertRefused('a corner a fraction', Changed('"triangles": [0, 1, 2, 0, 2, 3]', '"triangles": [0, 1, 2, 0, 2, 2.5]'),
    Format(rsFitViewBadCopy, [1]));
  AssertRefused('a triangle short', Changed('"triangles": [0, 1, 2, 0, 2, 3]', '"triangles": [0, 1, 2, 0, 2]'),
    Format(rsFitViewBadCopy, [1]));
  AssertRefused('a point short', Changed('"points": [0, 0, ', '"points": [0, '), Format(rsFitViewBadCopy, [1]));
  AssertRefused('a stretch short', Changed('"stretch": [1.0123, ', '"stretch": ['), Format(rsFitViewBadCopy, [1]));
  AssertRefused('an ease short', Changed('"ease": [12.5, ', '"ease": ['), Format(rsFitViewBadCopy, [1]));
  // So large the drawing's maths would overflow
  AssertRefused('huge', Changed('"vertices": [0, -50, 1000', '"vertices": [1e300, -50, 1000'), Format(rsFitViewBadCopy, [1]));
  AssertRefused('a body corner beyond', Changed('"triangles": [0, 1, 2]', '"triangles": [0, 1, 5]'), rsFitViewBadBody);
end;

initialization
  RegisterTest(TTestFitView);

end.
