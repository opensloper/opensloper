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

// Writing the user's own documents: a pattern, a measurement file, a layout or
// a drape. The desktop apps set a handler that keeps the version about to be
// replaced; opensloper-cli and the web engine set none. Exports do not come
// through here. No LCL dependency.
unit Sloper.Core.UserFiles;

{$mode ObjFPC}{$H+}

interface

type
  TUserWrite = (
    // The user, or an assistant, saved the document
    uwSave,
    // An assistant set one measurement, which may be one of many in a row
    uwEdit);

  // Called before NewText replaces what FileName holds. It cannot stop the save.
  TBeforeUserWrite = procedure(const FileName, NewText: string; Kind: TUserWrite) of object;

// As WriteTextFileAtomic, after the handler
function WriteUserFile(const FileName, Text: string; out ErrorMessage: string; Kind: TUserWrite = uwSave): boolean;
// One for the program; nil for none
procedure SetBeforeUserWrite(Handler: TBeforeUserWrite);

implementation

uses
  Sloper.Core.JSON;

var
  BeforeUserWrite: TBeforeUserWrite;

procedure SetBeforeUserWrite(Handler: TBeforeUserWrite);
begin
  BeforeUserWrite := Handler;
end;

function WriteUserFile(const FileName, Text: string; out ErrorMessage: string; Kind: TUserWrite): boolean;
begin
  if Assigned(BeforeUserWrite) then
    BeforeUserWrite(FileName, Text, Kind);
  Result := WriteTextFileAtomic(FileName, Text, ErrorMessage);
end;

end.
