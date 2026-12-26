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

// Files only the user may read, for keys and for copies of files that hold
// personal data: writing one, the folders they are in, and deleting a folder
// of them. No link is followed. On Windows the user's own folders are private
// already. No LCL dependency.
unit Sloper.Net.PrivateFiles;

{$mode ObjFPC}{$H+}

interface

// Through a new file and a rename, so it is never half written; the new file
// is the user's only from the start
function WritePrivateFile(const Path, Text: string; out ErrorMessage: string): boolean;
// Makes Folder, whose parent is there, or makes one that is there private.
// False when something else has its name, a link too.
function MakePrivateFolder(const Folder: string; out ErrorMessage: string): boolean;
// Whether both name one file or folder that is there, however they are written
function IsSameFile(const First, Second: string): boolean;
// Deletes Folder with all in it; a link, Folder too, but not what it leads to.
// What cannot be deleted stays.
procedure DeleteTree(const Folder: string);

resourcestring
  rsPrivateFolder = 'The folder "%s" could not be made: %s';
  rsPrivateNotFolder = 'something else has its name';

implementation

uses
  SysUtils, {$IFDEF UNIX} BaseUnix, {$ENDIF} Sloper.Core.JSON;

const
  {$IFDEF UNIX}
  NEW_FILE_SUFFIX = '.new';
  PRIVATE_FILE_MODE = &600;
  PRIVATE_FOLDER_MODE = &700;
  {$ELSE}
  // Not in SysUtils without a warning: a link or a junction
  REPARSE_POINT = $400;
  {$ENDIF}

{$IFDEF UNIX}
// All of Text, as one write may take only part of it
function WriteWhole(Handle: cint; const Text: string): boolean;
var
  Done: SizeInt;
  Count: TSSize;
begin
  Done := 0;
  while Done < Length(Text) do
  begin
    Count := fpWrite(Handle, Text[Done + 1], Length(Text) - Done);
    if Count > 0 then
      Inc(Done, Count)
    else if (Count = 0) or (fpGetErrno <> ESysEINTR) then
      Exit(False);
  end;
  Result := True;
end;
{$ENDIF}

function WritePrivateFile(const Path, Text: string; out ErrorMessage: string): boolean;
{$IFDEF UNIX}
var
  NewPath: string;
  Handle: cint;
  Written: boolean;
begin
  ErrorMessage := '';
  NewPath := Path + NEW_FILE_SUFFIX;
  // Left by a program that ended half way
  DeleteFile(NewPath);
  Handle := fpOpen(NewPath, O_WRONLY or O_CREAT or O_EXCL, PRIVATE_FILE_MODE);
  Result := Handle >= 0;
  if Result then
  begin
    Written := WriteWhole(Handle, Text);
    Result := (fpClose(Handle) = 0) and Written and (fpRename(NewPath, Path) = 0);
  end;
  if not Result then
  begin
    ErrorMessage := Format(rsFileWrite, [Path, SysErrorMessage(fpGetErrno)]);
    DeleteFile(NewPath);
  end;
end;
  {$ELSE}
begin
  Result := WriteTextFileAtomic(Path, Text, ErrorMessage);
end;
{$ENDIF}

function MakePrivateFolder(const Folder: string; out ErrorMessage: string): boolean;
{$IFDEF UNIX}
var
  Info: stat;
begin
  ErrorMessage := '';
  if fpMkdir(Folder, PRIVATE_FOLDER_MODE) = 0 then
    Exit(True);
  Result := False;
  if fpGetErrno <> ESysEEXIST then
    ErrorMessage := Format(rsPrivateFolder, [Folder, SysErrorMessage(fpGetErrno)])
  else if (fpLStat(Folder, Info) <> 0) or not fpS_ISDIR(Info.st_mode) then
    ErrorMessage := Format(rsPrivateFolder, [Folder, rsPrivateNotFolder])
  else if fpChmod(Folder, PRIVATE_FOLDER_MODE) <> 0 then
    ErrorMessage := Format(rsPrivateFolder, [Folder, SysErrorMessage(fpGetErrno)])
  else
    Result := True;
end;
  {$ELSE}
var
  Attributes: longint;
begin
  ErrorMessage := '';
  if CreateDir(Folder) then
    Exit(True);
  Attributes := FileGetAttr(Folder);
  Result := (Attributes <> -1) and (Attributes and faDirectory <> 0) and (Attributes and REPARSE_POINT = 0);
  if not Result then
    ErrorMessage := Format(rsPrivateFolder, [Folder, rsPrivateNotFolder]);
end;
{$ENDIF}

function IsSameFile(const First, Second: string): boolean;
{$IFDEF UNIX}
var
  FirstInfo, SecondInfo: stat;
begin
  Result := (fpStat(First, FirstInfo) = 0) and (fpStat(Second, SecondInfo) = 0) and
    (FirstInfo.st_dev = SecondInfo.st_dev) and (FirstInfo.st_ino = SecondInfo.st_ino);
end;
  {$ELSE}
begin
  Result := (FileGetAttr(First) <> -1) and UnicodeSameText(UTF8Decode(ExpandFileName(First)), UTF8Decode(ExpandFileName(Second)));
end;
{$ENDIF}

// A link, or on Windows a junction, whatever it leads to
function IsLink(const Path: string): boolean;
{$IFDEF UNIX}
var
  Info: stat;
begin
  Result := (fpLStat(Path, Info) = 0) and fpS_ISLNK(Info.st_mode);
end;
  {$ELSE}
var
  Attributes: longint;
begin
  Attributes := FileGetAttr(Path);
  Result := (Attributes <> -1) and (Attributes and REPARSE_POINT <> 0);
end;
{$ENDIF}

procedure DeleteTree(const Folder: string);
var
  Found: TSearchRec;
  Path: string;
begin
  if IsLink(Folder) then
  begin
    {$IFDEF UNIX}
    DeleteFile(Folder);
    {$ELSE}
    RemoveDir(Folder);
    {$ENDIF}
    Exit;
  end;
  if FindFirst(ConcatPaths([Folder, AllFilesMask]), faAnyFile {$IFDEF UNIX} or faSymLink {$ENDIF}, Found) = 0 then
  try
    repeat
      if (Found.Name = '.') or (Found.Name = '..') then
        Continue;
      Path := ConcatPaths([Folder, Found.Name]);
      {$IFDEF UNIX}
      if (Found.Attr and faDirectory <> 0) and (Found.Attr and faSymLink = 0) then
        DeleteTree(Path)
      else
        DeleteFile(Path);
      {$ELSE}
      if Found.Attr and faDirectory = 0 then
        DeleteFile(Path)
      else
        DeleteTree(Path);
      {$ENDIF}
    until FindNext(Found) <> 0;
  finally
    FindClose(Found);
  end;
  RemoveDir(Folder);
end;

end.
