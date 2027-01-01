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

// A look at XML from anyone before it is parsed. No LCL dependency.
unit Sloper.Core.XMLCheck;

{$mode ObjFPC}{$H+}

interface

type
  TXMLFault = (xfNone, xfNotUTF8, xfTooDeep);

// Why Text is not safe to parse, or xfNone
function CheckXMLText(const Text: string; MaxDepth: integer): TXMLFault;

implementation

uses
  Math, StrUtils;

const
  COMMENT_START = '<!--';
  COMMENT_END = '-->';
  CDATA_START = '<![CDATA[';
  CDATA_END = ']]>';
  INSTRUCTION_START = '<?';
  INSTRUCTION_END = '?>';
  END_TAG = '</';

function StartsAt(const Text, Part: string; Position: integer): boolean;
begin
  Result := (Position + Length(Part) - 1 <= Length(Text)) and (CompareByte(Text[Position], Part[1], Length(Part)) = 0);
end;

// Freeing a document goes one call deeper for each level of its elements, so
// nesting without end would run out of stack. This reads no more of the text
// than where its tags begin and end.
function NestingWithin(const Text: string; MaxDepth: integer): boolean;
var
  Position, Finish, Depth: integer;
  Quote: char;

// Past the next Part after Opening, which is at Position, or past the text when
// there is none. The two share no character: <!--> only begins a comment.
  procedure SkipPast(const Opening, Part: string);
  begin
    Finish := PosEx(Part, Text, Position + Length(Opening));
    if Finish = 0 then
      Position := Length(Text) + 1
    else
      Position := Finish + Length(Part);
  end;

begin
  Depth := 0;
  Position := 1;
  while True do
  begin
    Position := PosEx('<', Text, Position);
    if Position = 0 then
      Exit(True);
    if StartsAt(Text, COMMENT_START, Position) then
      SkipPast(COMMENT_START, COMMENT_END)
    else if StartsAt(Text, CDATA_START, Position) then
      SkipPast(CDATA_START, CDATA_END)
    else if StartsAt(Text, INSTRUCTION_START, Position) then
      SkipPast(INSTRUCTION_START, INSTRUCTION_END)
    else if StartsAt(Text, END_TAG, Position) then
    begin
      // One that closes nothing makes no room for more
      Depth := Max(0, Depth - 1);
      SkipPast(END_TAG, '>');
    end
    else
    begin
      Quote := #0;
      while Position <= Length(Text) do
      begin
        if Quote <> #0 then
        begin
          if Text[Position] = Quote then
            Quote := #0;
        end
        else if Text[Position] in ['"', ''''] then
          Quote := Text[Position]
        else if Text[Position] = '>' then
          Break;
        Inc(Position);
      end;
      if (Position > Length(Text)) or (Text[Position - 1] <> '/') then
        Inc(Depth);
      if Depth > MaxDepth then
        Exit(False);
    end;
  end;
end;

function CheckXMLText(const Text: string; MaxDepth: integer): TXMLFault;
begin
  // The parser would follow UTF-16, whose tags NestingWithin does not see. No
  // text in UTF-8 has a zero byte, and every tag in UTF-16 does.
  if Pos(#0, Text) > 0 then
    Exit(xfNotUTF8);
  Result := xfNone;
  if not NestingWithin(Text, MaxDepth) then
    Result := xfTooDeep;
end;

end.
