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

// How sizes are told apart where several are drawn over each other, on the
// canvas and on paper: a colour and a dash pattern each.
unit Sloper.Core.SizeStyles;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

type
  // The red, green and blue a size is drawn in
  TSizeColour = record
    Red, Green, Blue: byte;
  end;

  // Dash and gap lengths in mm, as on paper; all 0 for a solid line
  TSizeDashes = array[0..5] of double;

// The colour of size Index of Count: from purple for the first, through
// green, to orange for the last
function SizeColour(Index, Count: integer): TSizeColour;
// The same halfway to white, for lines on a dark sheet
function LightSizeColour(const Colour: TSizeColour): TSizeColour;
// As #RRGGBB
function SizeColourText(const Colour: TSizeColour): string;
// How size Index is dashed on paper: the first solid, then seven patterns,
// then over again
function SizeDashes(Index: integer): TSizeDashes;
// Sizes in Table's order as text: "8, 10", and three or more that follow each
// other in the table as "8–16"
function SizeListText(const Sizes, Table: TStringArray): string;

resourcestring
  rsSizeRange = '%s–%s';

implementation

uses
  Math, StrUtils;

const
  // Dark enough to read as thin lines on the canvas's paper, and away from
  // the blue of what is selected and the red of what fails
  RAMP_COLOURS: array[0..2] of TSizeColour = ((Red: 120; Green: 60; Blue: 170), (Red: 0; Green: 140; Blue: 110), (Red: 205; Green: 110; Blue: 0));
  // Neighbours in the list look least alike: long against short, plain
  // against dotted
  SIZE_DASHES: array[0..7] of TSizeDashes = ((0, 0, 0, 0, 0, 0), (8, 2, 0, 0, 0, 0), (2, 1.5, 0, 0, 0, 0), (8, 1.5, 1, 1.5, 0, 0),
    (0.8, 1.2, 0, 0, 0, 0), (12, 1.5, 3, 1.5, 0, 0), (4, 1.5, 0, 0, 0, 0), (8, 1.5, 1, 1.5, 1, 1.5));
  // Fewer that follow each other are written out
  MIN_RANGE = 3;

function SizeColour(Index, Count: integer): TSizeColour;
var
  Place, Share: double;
  First: integer;

  function Mixed(FromValue, ToValue: byte): byte;
  begin
    Result := Round(FromValue + Share * (ToValue - FromValue));
  end;

begin
  if Count < 2 then
    Exit(RAMP_COLOURS[0]);
  Place := Index / (Count - 1) * High(RAMP_COLOURS);
  First := Min(Trunc(Place), High(RAMP_COLOURS) - 1);
  Share := Place - First;
  Result.Red := Mixed(RAMP_COLOURS[First].Red, RAMP_COLOURS[First + 1].Red);
  Result.Green := Mixed(RAMP_COLOURS[First].Green, RAMP_COLOURS[First + 1].Green);
  Result.Blue := Mixed(RAMP_COLOURS[First].Blue, RAMP_COLOURS[First + 1].Blue);
end;

function SizeColourText(const Colour: TSizeColour): string;
begin
  Result := '#' + IntToHex(Colour.Red, 2) + IntToHex(Colour.Green, 2) + IntToHex(Colour.Blue, 2);
end;

function LightSizeColour(const Colour: TSizeColour): TSizeColour;

  function Lighter(Value: byte): byte;
  begin
    Result := (Value + High(byte)) div 2;
  end;

begin
  Result.Red := Lighter(Colour.Red);
  Result.Green := Lighter(Colour.Green);
  Result.Blue := Lighter(Colour.Blue);
end;

function SizeDashes(Index: integer): TSizeDashes;
begin
  Result := SIZE_DASHES[Index mod Length(SIZE_DASHES)];
end;

function SizeListText(const Sizes, Table: TStringArray): string;
var
  First, Last, Place, Index: integer;

  procedure Add(const Text: string);
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Text;
  end;

begin
  Result := '';
  First := 0;
  while First <= High(Sizes) do
  begin
    Place := IndexText(Sizes[First], Table);
    Last := First;
    while (Place >= 0) and (Last < High(Sizes)) and (IndexText(Sizes[Last + 1], Table) = Place + Last + 1 - First) do
      Inc(Last);
    if Last - First + 1 >= MIN_RANGE then
      Add(Format(rsSizeRange, [Sizes[First], Sizes[Last]]))
    else
      for Index := First to Last do
        Add(Sizes[Index]);
    First := Last + 1;
  end;
end;

end.
