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

// Which object holds each name, without regard to case, so that a name is
// found without going through every object; and which numbers of a name are
// used, so that the next free one is not looked for from 2 each time.
// Objects keep themselves in it (TDraftObject.NameIndex).
// No LCL dependency.
unit Sloper.Core.NameIndex;

{$mode ObjFPC}{$H+}

interface

uses
  Generics.Collections;

type
  // Those with one name: more than one only for a moment, as while an object
  // is replaced by another of its name
  THolderArray = array of TObject;
  TNameHolderMap = specialize TDictionary<string, THolderArray>;
  TNameNumberMap = specialize TDictionary<string, integer>;

  TNameIndex = class
  private
    FHolders: TNameHolderMap;
    // By a name without its number: every number from 2 up to this one, itself
    // left out, is taken. A name let go forgets it.
    FNextNumbers: TNameNumberMap;
    FLookups: int64;
    function TakenByOther(const Name: string; Own: TObject): boolean;
    // The number below Limit that Own's name OwnName already gives Stem; 0 for none
    function OwnNumber(const Stem, OwnName: string; Limit: integer): integer;
  public
    constructor Create;
    destructor Destroy; override;
    // '' is no name, and is not kept
    procedure Add(const Name: string; Holder: TObject);
    procedure Remove(const Name: string; Holder: TObject);
    // Those with the name, in the order they took it; nil for none
    function Find(const Name: string): THolderArray;
    // As NextFreeName, a name of Own's (nil for none) counting as free.
    // OwnName is the name Own has now.
    function NextFree(const Name: string; Own: TObject; const OwnName: string): string;
    // How many names have been looked up, for the tests
    property Lookups: int64 read FLookups;
  end;

implementation

uses
  SysUtils, Sloper.Core.FileLimits, Sloper.Core.Names;

constructor TNameIndex.Create;
begin
  inherited Create;
  FHolders := TNameHolderMap.Create;
  FNextNumbers := TNameNumberMap.Create;
end;

destructor TNameIndex.Destroy;
begin
  FreeAndNil(FHolders);
  FreeAndNil(FNextNumbers);
  inherited Destroy;
end;

procedure TNameIndex.Add(const Name: string; Holder: TObject);
var
  Holders: THolderArray;
begin
  if Name = '' then
    Exit;
  if not FHolders.TryGetValue(UpperCase(Name), Holders) then
    Holders := nil;
  // A new array, as the map's own is shared until then
  Holders := Concat(Holders, [Holder]);
  FHolders.AddOrSetValue(UpperCase(Name), Holders);
end;

procedure TNameIndex.Remove(const Name: string; Holder: TObject);
var
  Holders, Left: THolderArray;
  Each: TObject;
begin
  if (Name = '') or not FHolders.TryGetValue(UpperCase(Name), Holders) then
    Exit;
  Left := nil;
  for Each in Holders do
    if Each <> Holder then
      Insert(Each, Left, Length(Left));
  if Assigned(Left) then
  begin
    FHolders.AddOrSetValue(UpperCase(Name), Left);
    Exit;
  end;
  FHolders.Remove(UpperCase(Name));
  // Its number is free again. A name of the greatest length may be a longer
  // one shortened, so whose number it was cannot be told.
  if Length(Name) >= NAME_MAX_LENGTH then
    FNextNumbers.Clear
  else
    FNextNumbers.Remove(UpperCase(NameStem(Name)));
end;

function TNameIndex.Find(const Name: string): THolderArray;
begin
  Inc(FLookups);
  if not FHolders.TryGetValue(UpperCase(Name), Result) then
    Result := nil;
end;

function TNameIndex.TakenByOther(const Name: string; Own: TObject): boolean;
var
  Holder: TObject;
begin
  // A function's name is no one's: the copy of atan is atan3, as atan2 is one
  if IsReservedName(Name) then
    Exit(True);
  for Holder in Find(Name) do
    if Holder <> Own then
      Exit(True);
  Result := False;
end;

function TNameIndex.OwnNumber(const Stem, OwnName: string; Limit: integer): integer;
var
  Start: integer;
begin
  // A shortened name may end in digits of its own, so each ending is tried,
  // the lowest number first
  Start := Length(OwnName);
  while (Start > 1) and (OwnName[Start] in ['0'..'9']) and (Length(OwnName) - Start < 9) do
  begin
    Result := StrToInt(Copy(OwnName, Start, MaxInt));
    if (Result >= 2) and (Result < Limit) and SameName(NumberedName(Stem, Result), OwnName) then
      Exit;
    Dec(Start);
  end;
  Result := 0;
end;

function TNameIndex.NextFree(const Name: string; Own: TObject; const OwnName: string): string;
var
  Stem: string;
  Number, Kept: integer;
begin
  Result := ShortenedName(Name, NAME_MAX_LENGTH);
  if not TakenByOther(Result, Own) then
    Exit;
  Stem := NameStem(Result);
  if not FNextNumbers.TryGetValue(UpperCase(Stem), Number) then
    Number := 2;
  // Every number below is taken, but one of them may be Own's
  if Assigned(Own) and (Number > 2) then
  begin
    Kept := OwnNumber(Stem, OwnName, Number);
    if (Kept > 0) and not TakenByOther(NumberedName(Stem, Kept), Own) then
      Exit(NumberedName(Stem, Kept));
  end;
  while TakenByOther(NumberedName(Stem, Number), Own) do
    Inc(Number);
  FNextNumbers.AddOrSetValue(UpperCase(Stem), Number);
  Result := NumberedName(Stem, Number);
end;

end.
