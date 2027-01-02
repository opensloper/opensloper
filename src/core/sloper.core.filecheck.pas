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

// Checks a parsed file against the limits its member tables give
// (Sloper.Core.FileInfo, Sloper.Core.OperationInfo), so the loaders refuse
// what the reference pages and schemas say is not valid, from the one
// source. Members the tables do not list are left to the loader. See Data
// standards in the design. No LCL dependency.
unit Sloper.Core.FileCheck;

{$mode ObjFPC}{$H+}

interface

uses
  fpjson;

// True when every text and list in Root, a file of the format named, is
// within its limit; else Message names the first that is not. A format
// without limits passes
function CheckFileLimits(Root: TJSONObject; const FormatName: string; out Message: string): boolean;
// CheckFileLimits on a file's text, with its size, as the loader would check
// it; for a document, before it keeps a change. A format without limits passes
function CheckFileTextLimits(const Text, FormatName: string; out Message: string): boolean;

resourcestring
  rsFileCheckMember = 'The member %s';
  rsFileCheckObjectMember = 'Object %d''s %s';
  rsFileCheckNestSizes = 'The layout prints its patterns at %d sizes in all, and can have at most %d';

implementation

uses
  SysUtils, Sloper.Core.JSON, Sloper.Core.OperationInfo, Sloper.Core.FileInfo, Sloper.Core.FileLimits;

const
  OBJECT_ID_MEMBER = 'id';
  OBJECT_TYPE_MEMBER = 'type';

type
  // Walks one file, keeping the object being checked for the messages
  TLimitWalker = class
  private
    FObjectId: integer;
    FMessage: string;
    function What(const Path: string): string;
    function CheckText(Data: TJSONData; const Member: TOperationMember; const Path: string): boolean;
    function CheckList(Data: TJSONData; const Members: TOperationMemberArray; const Member: TOperationMember;
      const Path: string): boolean;
    function CheckPatternObject(Data: TJSONData; const Path: string): boolean;
  public
    function CheckObject(Obj: TJSONObject; const Members: TOperationMemberArray; const Prefix, Path: string): boolean;
    property Message: string read FMessage;
  end;

// Path joined to a member's name, with a list's items numbered from 1
function JoinPath(const Path, Name: string): string;
begin
  if Path = '' then
    Result := Name
  else
    Result := Path + '.' + Name;
end;

function ItemPath(const Path: string; Index: integer): string;
begin
  Result := Format('%s[%d]', [Path, Index + 1]);
end;

function TLimitWalker.What(const Path: string): string;
begin
  if FObjectId > 0 then
    Result := Format(rsFileCheckObjectMember, [FObjectId, Path])
  else
    Result := Format(rsFileCheckMember, [Path]);
end;

function TLimitWalker.CheckText(Data: TJSONData; const Member: TOperationMember; const Path: string): boolean;
begin
  Result := (Member.MaxLength <= 0) or (Data.JSONType <> jtString) or CheckTextLength(Data.AsString, Member.MaxLength,
    What(Path), FMessage);
end;

function TLimitWalker.CheckList(Data: TJSONData; const Members: TOperationMemberArray; const Member: TOperationMember;
  const Path: string): boolean;
var
  Index: integer;
  Item: TJSONData;
begin
  if Data.JSONType <> jtArray then
    Exit(True);
  if (Member.MaxItems > 0) and not CheckListLength(Data.Count, Member.MaxItems, What(Path), FMessage) then
    Exit(False);
  for Index := 0 to Data.Count - 1 do
  begin
    Item := Data.Items[Index];
    if Member.Kind = mkPatternObject then
      Result := CheckPatternObject(Item, ItemPath(Path, Index))
    else if Member.Kind = mkList then
      Result := (Item.JSONType <> jtObject) or CheckObject(TJSONObject(Item), Members, Member.Name + '[].',
        ItemPath(Path, Index))
    else
      Result := CheckText(Item, Member, ItemPath(Path, Index));
    if not Result then
      Exit(False);
  end;
  Result := True;
end;

// An object of a pattern takes the members of its type; one of an unknown
// type is left to the loader
function TLimitWalker.CheckPatternObject(Data: TJSONData; const Path: string): boolean;
var
  Obj: TJSONObject;
  Info: TOperationInfo;
  TypeData, IdData: TJSONData;
  Outer: integer;
begin
  if Data.JSONType <> jtObject then
    Exit(True);
  Obj := TJSONObject(Data);
  TypeData := Obj.Find(OBJECT_TYPE_MEMBER);
  if not Assigned(TypeData) or (TypeData.JSONType <> jtString) or not FindOperationInfo(TypeData.AsString, Info) then
    Exit(True);
  Outer := FObjectId;
  IdData := Obj.Find(OBJECT_ID_MEMBER);
  FObjectId := 0;
  if Assigned(IdData) and (IdData.JSONType = jtNumber) and (IdData.AsFloat >= 1) and (IdData.AsFloat <= High(integer)) then
    FObjectId := Trunc(IdData.AsFloat);
  // Within an object, its members are named from the object
  if FObjectId > 0 then
    Result := CheckObject(Obj, Concat(CommonMembers(Info.Group), Info.Members), '', '')
  else
    Result := CheckObject(Obj, Concat(CommonMembers(Info.Group), Info.Members), '', Path);
  FObjectId := Outer;
end;

function TLimitWalker.CheckObject(Obj: TJSONObject; const Members: TOperationMemberArray; const Prefix, Path: string): boolean;
var
  Member: TOperationMember;
  Data: TJSONData;
  Name: string;
begin
  for Member in Members do
    if IsMemberChildOf(Member, Prefix) then
    begin
      Name := MemberLocalName(Member, Prefix);
      Data := Obj.Find(Name);
      if not Assigned(Data) then
        Continue;
      if IsListMember(Member) then
        Result := CheckList(Data, Members, Member, JoinPath(Path, Name))
      else if Member.Kind = mkGroup then
        Result := (Data.JSONType <> jtObject) or CheckObject(TJSONObject(Data), Members, Member.Name + '.', JoinPath(Path, Name))
      else
        Result := CheckText(Data, Member, JoinPath(Path, Name));
      if not Result then
        Exit(False);
    end;
  Result := True;
end;

// A layout's sizes, of every source together: each is a pattern to work out,
// which the limits on the two lists do not hold down enough
function CheckNestSizes(Root: TJSONObject; out Message: string): boolean;
var
  Sources, Sizes: TJSONData;
  Index, Count: integer;
begin
  Message := '';
  Count := 0;
  Sources := Root.Find('sources', jtArray);
  if Assigned(Sources) then
    for Index := 0 to Sources.Count - 1 do
      if Sources.Items[Index] is TJSONObject then
      begin
        Sizes := TJSONObject(Sources.Items[Index]).Find('sizes', jtArray);
        if Assigned(Sizes) then
          Inc(Count, Sizes.Count);
      end;
  Result := Count <= NEST_SIZES_MAX_ITEMS;
  if not Result then
    Message := Format(rsFileCheckNestSizes, [Count, NEST_SIZES_MAX_ITEMS]);
end;

function CheckFileLimits(Root: TJSONObject; const FormatName: string; out Message: string): boolean;
var
  Info: TFileFormatInfo;
  Walker: TLimitWalker;
begin
  Message := '';
  if not FindFileFormatInfo(FormatName, Info) or not Info.Limited then
    Exit(True);
  Walker := TLimitWalker.Create;
  try
    Result := Walker.CheckObject(Root, Info.Members, '', '');
    Message := Walker.Message;
  finally
    FreeAndNil(Walker);
  end;
  if Result and (FormatName = LAYOUT_FORMAT_NAME) then
    Result := CheckNestSizes(Root, Message);
end;


function CheckFileTextLimits(const Text, FormatName: string; out Message: string): boolean;
var
  Info: TFileFormatInfo;
  Root: TJSONObject;
begin
  Message := '';
  if not FindFileFormatInfo(FormatName, Info) or not Info.Limited then
    Exit(True);
  if not CheckFileSize(Text, Info.MaxBytes, Info.KindName, Message) or not ParseJSONObject(Text, Root, Message) then
    Exit(False);
  try
    Result := CheckFileLimits(Root, FormatName, Message);
  finally
    FreeAndNil(Root);
  end;
end;

end.
