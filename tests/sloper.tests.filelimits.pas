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

// Tests of the file formats' limits: counting characters and the checks'
// messages.
unit Sloper.Tests.FileLimits;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase;

type
  TTestFileLimits = class(TOSTestCase)
  published
    procedure TestCharacterCount;
    procedure TestTextAtTheLimit;
    procedure TestTextOverTheLimit;
    procedure TestTextCountsCharactersNotBytes;
    procedure TestListLength;
  end;

implementation

uses
  SysUtils, Sloper.Core.FileLimits;

const
  // Two bytes in UTF-8
  E_ACUTE = #$C3#$A9;
  // Four bytes in UTF-8
  THREAD_EMOJI = #$F0#$9F#$A7#$B5;

procedure TTestFileLimits.TestCharacterCount;
begin
  AssertEquals(0, CharacterCount(''));
  AssertEquals(5, CharacterCount('waist'));
  AssertEquals(4, CharacterCount('caf' + E_ACUTE));
  AssertEquals(2, CharacterCount(THREAD_EMOJI + 'a'));
end;

procedure TTestFileLimits.TestTextAtTheLimit;
var
  Message: string;
begin
  AssertTrue(CheckTextLength(StringOfChar('a', NAME_MAX_LENGTH), NAME_MAX_LENGTH, 'Object 6''s name', Message));
  AssertEquals('', Message);
  AssertTrue(CheckTextLength('', NAME_MAX_LENGTH, 'Object 6''s name', Message));
end;

procedure TTestFileLimits.TestTextOverTheLimit;
var
  Message: string;
begin
  AssertFalse(CheckTextLength(StringOfChar('a', 80), NAME_MAX_LENGTH, 'Object 6''s name', Message));
  AssertEquals('Object 6''s name has 80 characters; the most is 64', Message);
end;

procedure TTestFileLimits.TestTextCountsCharactersNotBytes;
var
  Message: string;
  Text: string;
begin
  // 64 characters in 256 bytes
  Text := '';
  while CharacterCount(Text) < NAME_MAX_LENGTH do
    Text := Text + THREAD_EMOJI;
  AssertTrue(CheckTextLength(Text, NAME_MAX_LENGTH, 'The name', Message));
  AssertFalse(CheckTextLength(Text + E_ACUTE, NAME_MAX_LENGTH, 'The name', Message));
  AssertEquals('The name has 65 characters; the most is 64', Message);
end;

procedure TTestFileLimits.TestListLength;
var
  Message: string;
begin
  AssertTrue(CheckListLength(OBJECTS_MAX_ITEMS, OBJECTS_MAX_ITEMS, 'The list of objects', Message));
  AssertEquals('', Message);
  AssertFalse(CheckListLength(OBJECTS_MAX_ITEMS + 1, OBJECTS_MAX_ITEMS, 'The list of objects', Message));
  AssertEquals('The list of objects has 20001 items; the most is 20000', Message);
end;

initialization
  RegisterTest(TTestFileLimits);
end.
