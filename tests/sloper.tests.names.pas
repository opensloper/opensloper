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

unit Sloper.Tests.Names;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Core.Names, Sloper.Core.NameIndex;

type
  TTestNames = class(TOSTestCase)
  private
    FTaken: TStringList;
    function Taken(const Name: string): boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestValidNames;
    procedure TestInvalidNames;
    procedure TestFunctionNamesAreReserved;
    procedure TestKeyNames;
    procedure TestFreeNameSkipsFunctions;
    procedure TestSameNameIgnoresCase;
    procedure TestNextFreeNameKeepsFreeName;
    procedure TestNextFreeNameAppendsNumber;
    procedure TestNextFreeNameStripsNumber;
    procedure TestNextFreeNameIgnoresCase;
    procedure TestNextAutoName;
    procedure TestNextAutoNamePastTwoLetters;
    procedure TestNextAutoNameSkipsReserved;
  end;

  // The names of a pattern's objects, by who holds them
  TTestNameIndex = class(TOSTestCase)
  private
    FNames: TNameIndex;
    // Who holds each name, for NextFreeName to go through
    FHeld: TStringList;
    FOwn: TObject;
    function TakenByAnother(const Name: string): boolean;
    procedure CheckNextFree(const Name: string; Own: integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestFindIgnoresCase;
    procedure TestNoNameIsNotKept;
    procedure TestSharedName;
    procedure TestOwnNameIsFree;
    procedure TestFreedNumberIsUsedAgain;
    procedure TestSameAsNextFreeName;
    procedure TestManyOfOneName;
    procedure TestSkipsFunctionNames;
  end;

implementation

uses
  SysUtils, Sloper.Core.FileLimits;

procedure TTestNames.SetUp;
begin
  FTaken := TStringList.Create;
  FTaken.CaseSensitive := False;
end;

procedure TTestNames.TearDown;
begin
  FreeAndNil(FTaken);
end;

function TTestNames.Taken(const Name: string): boolean;
begin
  Result := FTaken.IndexOf(Name) >= 0;
end;

procedure TTestNames.TestValidNames;
begin
  AssertTrue('letter', IsValidName('A'));
  AssertTrue('line name', IsValidName('Line_A_B'));
  AssertTrue('digits after', IsValidName('A12'));
  AssertTrue('leading underscore', IsValidName('_tmp'));
end;

procedure TTestNames.TestInvalidNames;
begin
  AssertFalse('empty', IsValidName(''));
  AssertFalse('leading digit', IsValidName('1A'));
  AssertFalse('dash', IsValidName('A-2'));
  AssertFalse('dot', IsValidName('A.x'));
  AssertFalse('space', IsValidName('A B'));
  AssertFalse('non-ASCII', IsValidName('Ärmel'));
end;

// A key is always written after @, so it may be a function's name
procedure TTestNames.TestKeyNames;
var
  Err: string;
begin
  AssertTrue(CheckKeyName('round', Err));
  AssertFalse(CheckName('round', Err));
  AssertEquals(Format(rsNameReserved, ['round']), Err);
  AssertFalse(CheckKeyName('a b', Err));
  AssertEquals(Format(rsNameInvalid, ['a b']), Err);
  AssertFalse(CheckKeyName('', Err));
end;

procedure TTestNames.TestFreeNameSkipsFunctions;
begin
  FTaken.Clear;
  AssertEquals('round2', NextFreeName('round', @Taken));
  FTaken.Add('atan');
  AssertEquals('atan2 is a function', 'atan3', NextFreeName('atan', @Taken));
end;

procedure TTestNames.TestFunctionNamesAreReserved;
begin
  AssertFalse('sin', IsValidName('sin'));
  AssertFalse('any case', IsValidName('MAX'));
  AssertTrue('reserved', IsReservedName('atan2'));
  AssertTrue('reserved', IsReservedName('bisect'));
  AssertTrue('longer name is fine', IsValidName('sine'));
  AssertFalse('the constant, in any case', IsValidName('Pi'));
  AssertTrue('its copy', IsValidName('PI2'));
end;

procedure TTestNames.TestSameNameIgnoresCase;
begin
  AssertTrue(SameName('Line_A_B', 'line_a_b'));
  AssertFalse(SameName('A', 'A2'));
end;

procedure TTestNames.TestNextFreeNameKeepsFreeName;
begin
  AssertEquals('A', NextFreeName('A', @Taken));
end;

procedure TTestNames.TestNextFreeNameAppendsNumber;
begin
  FTaken.Add('A');
  AssertEquals('A2', NextFreeName('A', @Taken));
  FTaken.Add('A2');
  AssertEquals('A3', NextFreeName('A', @Taken));
end;

procedure TTestNames.TestNextFreeNameStripsNumber;
begin
  FTaken.Add('A');
  FTaken.Add('A2');
  AssertEquals('copy of A2', 'A3', NextFreeName('A2', @Taken));
  FTaken.Add('Hip2');
  AssertEquals('copy of Hip2', 'Hip3', NextFreeName('Hip2', @Taken));
  FTaken.Add('B1');
  AssertEquals('copy of auto-named B1', 'B2', NextFreeName('B1', @Taken));
end;

procedure TTestNames.TestNextFreeNameIgnoresCase;
begin
  FTaken.Add('a');
  AssertEquals('A2', NextFreeName('A', @Taken));
end;

procedure TTestNames.TestNextAutoName;
var
  C: char;
begin
  AssertEquals('first', 'A', NextAutoName(@Taken));
  FTaken.Add('A');
  FTaken.Add('B');
  AssertEquals('next', 'C', NextAutoName(@Taken));
  for C := 'C' to 'Z' do
    FTaken.Add(C);
  AssertEquals('after Z', 'AA', NextAutoName(@Taken));
  FTaken.Add('AA');
  AssertEquals('then', 'AB', NextAutoName(@Taken));
  FTaken.Delete(FTaken.IndexOf('M'));
  AssertEquals('gap is reused', 'M', NextAutoName(@Taken));
end;

// Counts like spreadsheet columns: AZ, BA … ZZ, AAA
procedure TTestNames.TestNextAutoNamePastTwoLetters;
var
  First, Second: char;
begin
  for First := 'A' to 'Z' do
    FTaken.Add(First);
  for Second := 'A' to 'Z' do
    FTaken.Add('A' + Second);
  AssertEquals('after AZ', 'BA', NextAutoName(@Taken));
  for First := 'B' to 'Z' do
    for Second := 'A' to 'Z' do
      FTaken.Add(First + Second);
  AssertEquals('after ZZ', 'AAA', NextAutoName(@Taken));
end;

// Function names such as ABS are reserved, so they are skipped
procedure TTestNames.TestNextAutoNameSkipsReserved;
var
  First, Second, Third: char;
begin
  for First := 'A' to 'Z' do
  begin
    FTaken.Add(First);
    for Second := 'A' to 'Z' do
      FTaken.Add(First + Second);
  end;
  for Second := 'A' to 'B' do
    for Third := 'A' to 'Z' do
      if 'A' + Second + Third < 'ABS' then
        FTaken.Add('A' + Second + Third);
  AssertEquals('ABT', NextAutoName(@Taken));
end;

procedure TTestNameIndex.SetUp;
var
  Index: integer;
begin
  FNames := TNameIndex.Create;
  FHeld := TStringList.Create;
  FHeld.OwnsObjects := True;
  for Index := 1 to 60 do
    FHeld.AddObject('', TObject.Create);
end;

procedure TTestNameIndex.TearDown;
begin
  FreeAndNil(FNames);
  FreeAndNil(FHeld);
end;

function TTestNameIndex.TakenByAnother(const Name: string): boolean;
var
  Index: integer;
begin
  for Index := 0 to FHeld.Count - 1 do
    if SameName(FHeld[Index], Name) and (FHeld.Objects[Index] <> FOwn) then
      Exit(True);
  Result := False;
end;

// The same name as going through every holder gives; Own is a holder, -1 for none
procedure TTestNameIndex.CheckNextFree(const Name: string; Own: integer);
var
  OwnName: string;
begin
  FOwn := nil;
  OwnName := '';
  if Own >= 0 then
  begin
    FOwn := FHeld.Objects[Own];
    OwnName := FHeld[Own];
  end;
  AssertEquals(Format('%s for "%s"', [Name, OwnName]), NextFreeName(Name, @TakenByAnother), FNames.NextFree(Name, FOwn, OwnName));
end;

procedure TTestNameIndex.TestFindIgnoresCase;
begin
  FNames.Add('Hip', Self);
  AssertEquals('held', 1, Length(FNames.Find('hIP')));
  AssertSame('by', Self, FNames.Find('HIP')[0]);
  FNames.Remove('hip', Self);
  AssertEquals('let go', 0, Length(FNames.Find('Hip')));
end;

procedure TTestNameIndex.TestNoNameIsNotKept;
begin
  FNames.Add('', Self);
  AssertEquals(0, Length(FNames.Find('')));
  FNames.Remove('', Self);
end;

// As while an object is replaced by another of its name
procedure TTestNameIndex.TestSharedName;
begin
  FNames.Add('A', FHeld.Objects[0]);
  FNames.Add('a', FHeld.Objects[1]);
  AssertEquals('both', 2, Length(FNames.Find('A')));
  FNames.Remove('A', FHeld.Objects[0]);
  AssertEquals('one left', 1, Length(FNames.Find('A')));
  AssertSame('the second', FHeld.Objects[1], FNames.Find('A')[0]);
  AssertEquals('its own', 'A', FNames.NextFree('A', FHeld.Objects[1], 'a'));
end;

procedure TTestNameIndex.TestOwnNameIsFree;
begin
  FNames.Add('A', FHeld.Objects[0]);
  FNames.Add('A2', FHeld.Objects[1]);
  FNames.Add('A3', FHeld.Objects[2]);
  AssertEquals('another', 'A4', FNames.NextFree('A', nil, ''));
  AssertEquals('keeps A2', 'A2', FNames.NextFree('A', FHeld.Objects[1], 'A2'));
  AssertEquals('keeps A3', 'A3', FNames.NextFree('A', FHeld.Objects[2], 'A3'));
end;

procedure TTestNameIndex.TestFreedNumberIsUsedAgain;
var
  Index: integer;
begin
  FNames.Add('A', Self);
  for Index := 2 to 9 do
    FNames.Add('A' + IntToStr(Index), FHeld.Objects[Index]);
  AssertEquals('A10', FNames.NextFree('A', nil, ''));
  FNames.Remove('A4', FHeld.Objects[4]);
  AssertEquals('A4', FNames.NextFree('A', nil, ''));
end;

// Names taken, changed and let go in no order, some of the greatest length,
// where a number shortens the name
procedure TTestNameIndex.TestSameAsNextFreeName;
var
  Bases: array of string;
  Step, Place: integer;
  Name: string;
begin
  Bases := ['A', 'a2', 'A7', 'Line_A1_A2', 'Line_A1_A', StringOfChar('N', NAME_MAX_LENGTH), StringOfChar('N', NAME_MAX_LENGTH - 1),
    StringOfChar('n', NAME_MAX_LENGTH - 2) + '1x', StringOfChar('N', NAME_MAX_LENGTH - 1) + '2'];
  RandSeed := 476;
  for Step := 1 to 4000 do
  begin
    Place := Random(FHeld.Count);
    Name := Bases[Random(Length(Bases))];
    CheckNextFree(Name, -1);
    CheckNextFree(Name, Place);
    Name := FNames.NextFree(Name, FHeld.Objects[Place], FHeld[Place]);
    if Random(4) = 0 then
      Name := '';
    FNames.Remove(FHeld[Place], FHeld.Objects[Place]);
    FNames.Add(Name, FHeld.Objects[Place]);
    FHeld[Place] := Name;
  end;
end;

// A number is not looked for from 2 each time (issue #476)
procedure TTestNameIndex.TestSkipsFunctionNames;
begin
  FNames.Add('atan', Self);
  AssertEquals('atan2 is a function', 'atan3', FNames.NextFree('atan', nil, ''));
  AssertEquals('and so is round', 'round2', FNames.NextFree('round', nil, ''));
end;

procedure TTestNameIndex.TestManyOfOneName;
const
  MANY = 5000;
var
  Index: integer;
begin
  for Index := 1 to MANY do
    FNames.Add(FNames.NextFree('Line_A_B', nil, ''), Self);
  AssertEquals('the last', 'Line_A_B5001', FNames.NextFree('Line_A_B', nil, ''));
  AssertTrue(Format('%d lookups', [FNames.Lookups]), FNames.Lookups < 4 * MANY);
end;

initialization
  RegisterTest(TTestNames);
  RegisterTest(TTestNameIndex);

end.
