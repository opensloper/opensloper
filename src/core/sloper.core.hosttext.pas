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

// Text from a host or a request, made fit to show. No LCL dependency.
unit Sloper.Core.HostText;

{$mode ObjFPC}{$H+}

interface

// On one line: no control characters, and not over-long
function HostText(const Text: string): string;

implementation

uses
  SysUtils;

const
  // Bytes shown before the text is cut
  TEXT_LIMIT = 500;

function HostText(const Text: string): string;
var
  Index, Last: integer;
begin
  Result := Text;
  for Index := 1 to Length(Result) do
    if Result[Index] in [#0..#31, #127] then
      Result[Index] := ' ';
  Result := Trim(Result);
  if Length(Result) <= TEXT_LIMIT then
    Exit;
  // Not inside a UTF-8 character: the first byte left out must start one
  Last := TEXT_LIMIT;
  while (Last > 0) and (Ord(Result[Last + 1]) and $C0 = $80) do
    Dec(Last);
  Result := Copy(Result, 1, Last) + '…';
end;

end.
