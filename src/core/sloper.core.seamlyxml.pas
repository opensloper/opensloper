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

// Reading the XML that Seamly2D and Valentina write, for the measurement and
// the pattern import. The files come from anyone, so a document type is refused
// and so is nesting deeper than any real file has. No LCL dependency.
unit Sloper.Core.SeamlyXML;

{$mode ObjFPC}{$H+}

interface

uses
  DOM;

// The file's elements, which the caller frees; False with ErrorMessage when
// Text is not XML we read
function ReadSeamlyXML(const Text: string; out Document: TXMLDocument; out ErrorMessage: string): boolean;
// The text of Parent's child TagName, or '' when it has none
function ChildText(Parent: TDOMNode; const TagName: string): string;
function ChildAttribute(Parent: TDOMNode; const TagName, Attribute: string): string;
function AttributeOf(Element: TDOMElement; const Attribute: string): string;
// Compares dotted versions part by part: below, at or above 0
function CompareVersions(const First, Second: string): integer;

resourcestring
  rsSeamlyBadFile = 'The file could not be read: %s';
  rsSeamlyTooDeep = 'its elements are more than %d deep';
  rsSeamlyNotUTF8 = 'its text is not in UTF-8';

implementation

uses
  SysUtils, Classes, Math, XMLRead, Sloper.Core.XMLCheck;

const
  // A piece's node, the deepest there is, is 6 deep
  MAX_ELEMENT_DEPTH = 100;

function ReadSeamlyXML(const Text: string; out Document: TXMLDocument; out ErrorMessage: string): boolean;
var
  Parser: TDOMParser;
  Source: TXMLInputSource;
  Stream: TStringStream;
begin
  Document := nil;
  ErrorMessage := '';
  case CheckXMLText(Text, MAX_ELEMENT_DEPTH) of
    xfNotUTF8: ErrorMessage := Format(rsSeamlyBadFile, [rsSeamlyNotUTF8]);
    xfTooDeep: ErrorMessage := Format(rsSeamlyBadFile, [Format(rsSeamlyTooDeep, [MAX_ELEMENT_DEPTH])]);
    xfNone: ;
  end;
  if ErrorMessage <> '' then
    Exit(False);
  Parser := nil;
  Source := nil;
  Stream := TStringStream.Create(Text);
  try
    try
      Parser := TDOMParser.Create;
      // Seamly2D and Valentina write no document type. Refusing one keeps
      // external entities (other files read in) and entity expansion out.
      Parser.Options.DisallowDoctype := True;
      Source := TXMLInputSource.Create(Stream);
      Parser.Parse(Source, Document);
    except
      // Anything odd in the file is only a file that cannot be read
      on Failure: Exception do
      begin
        ErrorMessage := Format(rsSeamlyBadFile, [Failure.Message]);
        FreeAndNil(Document);
      end;
    end;
  finally
    FreeAndNil(Source);
    FreeAndNil(Parser);
    FreeAndNil(Stream);
  end;
  Result := Assigned(Document);
end;

function ChildText(Parent: TDOMNode; const TagName: string): string;
var
  Child: TDOMNode;
begin
  Result := '';
  Child := Parent.FindNode(unicodestring(TagName));
  if Assigned(Child) then
    Result := UTF8Encode(Child.TextContent);
end;

function ChildAttribute(Parent: TDOMNode; const TagName, Attribute: string): string;
var
  Child: TDOMNode;
begin
  Result := '';
  Child := Parent.FindNode(unicodestring(TagName));
  if Child is TDOMElement then
    Result := UTF8Encode(TDOMElement(Child).GetAttribute(unicodestring(Attribute)));
end;

function AttributeOf(Element: TDOMElement; const Attribute: string): string;
begin
  Result := UTF8Encode(Element.GetAttribute(unicodestring(Attribute)));
end;

function CompareVersions(const First, Second: string): integer;
var
  FirstParts, SecondParts: TStringArray;
  Index, Count: integer;
begin
  FirstParts := First.Split('.');
  SecondParts := Second.Split('.');
  Count := Max(Length(FirstParts), Length(SecondParts));
  Result := 0;
  for Index := 0 to Count - 1 do
  begin
    if Index >= Length(FirstParts) then
      Exit(-1);
    if Index >= Length(SecondParts) then
      Exit(1);
    Result := CompareValue(StrToIntDef(FirstParts[Index], 0), StrToIntDef(SecondParts[Index], 0));
    if Result <> 0 then
      Exit;
  end;
end;

end.
