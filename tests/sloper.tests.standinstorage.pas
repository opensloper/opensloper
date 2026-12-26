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

// A host's storage API, standing in for a real one in the tests of cloud
// files: a TStandInHost that also lists, reads and saves files kept in memory,
// with the refusals documents/design/web-version.md gives. The test changes
// the files between requests, as the host's own pages or another computer would.
unit Sloper.Tests.StandInStorage;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Tests.StandInHost;

type
  TStandInStorage = class(TStandInHost)
  private
    // By path, each with its text; the version is the object's number
    FPaths, FTexts, FVersions, FGoneFolders: TStringList;
    FNextVersion: integer;
    FForcedStatus: integer;
    FForcedAnswer: string;
    FFull: boolean;
    function ListAnswer(const Folder: string; out Status: integer): string;
    function ReadAnswer(const Path: string; out Status: integer): string;
    function SaveAnswer(const Body: string; out Status: integer): string;
  protected
    function StorageAnswer(const Method, Request, Headers, Body: string; out Status: integer): string; override;
  public
    constructor Create;
    destructor Destroy; override;
    // The new version, as when saved from elsewhere
    function Write(const Path, Text: string): string;
    procedure Remove(const Path: string);
    // The folder, with the files in it
    procedure RemoveFolder(const Folder: string);
    // '' when there is no such file
    function TextOf(const Path: string): string;
    // Every file's path
    function FileNames: TStringArray;
    // How often a file was written, by the test or a request
    property WriteCount: integer read FNextVersion;
    // Refuses to save, for want of room, but answers the rest
    property Full: boolean read FFull write FFull;
    // Answers every storage request with this from now on; 0 for its own again
    procedure Force(Status: integer; const Answer: string);
  end;

implementation

uses
  fpjson, Sloper.Core.JSON;

function FolderOf(const Path: string): string;
begin
  Result := Copy(Path, 1, LastDelimiter('/', Path) - 1);
end;

function ErrorText(const Code, Message: string; const More: string = ''): string;
begin
  Result := Format('{"error": "%s", "message": "%s"%s}', [Code, Message, More]);
end;

// Before the host's own, which starts answering
constructor TStandInStorage.Create;
begin
  FPaths := TStringList.Create;
  FTexts := TStringList.Create;
  FVersions := TStringList.Create;
  FGoneFolders := TStringList.Create;
  FPaths.CaseSensitive := True;
  FGoneFolders.CaseSensitive := True;
  inherited Create;
end;

// After the host's own, which waits for its thread
destructor TStandInStorage.Destroy;
begin
  inherited Destroy;
  FreeAndNil(FGoneFolders);
  FreeAndNil(FVersions);
  FreeAndNil(FTexts);
  FreeAndNil(FPaths);
end;

function TStandInStorage.Write(const Path, Text: string): string;
var
  Index, GoneAt: integer;
begin
  Inc(FNextVersion);
  // With characters an address and JSON must escape
  Result := Format('v%d+"&', [FNextVersion]);
  Index := FPaths.IndexOf(Path);
  if Index < 0 then
  begin
    Index := FPaths.Add(Path);
    FTexts.Add('');
    FVersions.Add('');
  end;
  FTexts[Index] := Text;
  FVersions[Index] := Result;
  GoneAt := FGoneFolders.IndexOf(FolderOf(Path));
  if GoneAt >= 0 then
    FGoneFolders.Delete(GoneAt);
end;

procedure TStandInStorage.Remove(const Path: string);
var
  Index: integer;
begin
  Index := FPaths.IndexOf(Path);
  FPaths.Delete(Index);
  FTexts.Delete(Index);
  FVersions.Delete(Index);
end;

procedure TStandInStorage.RemoveFolder(const Folder: string);
var
  Index: integer;
begin
  for Index := FPaths.Count - 1 downto 0 do
    if FolderOf(FPaths[Index]) = Folder then
      Remove(FPaths[Index]);
  FGoneFolders.Add(Folder);
end;

function TStandInStorage.TextOf(const Path: string): string;
var
  Index: integer;
begin
  Index := FPaths.IndexOf(Path);
  if Index < 0 then
    Result := ''
  else
    Result := FTexts[Index];
end;

function TStandInStorage.FileNames: TStringArray;
begin
  Result := FPaths.ToStringArray;
end;

procedure TStandInStorage.Force(Status: integer; const Answer: string);
begin
  FForcedStatus := Status;
  FForcedAnswer := Answer;
end;

function TStandInStorage.ListAnswer(const Folder: string; out Status: integer): string;
var
  Answer, Listed: TJSONObject;
  Folders, Files: TJSONArray;
  Names: TStringList;
  Path, Prefix, Rest: string;
  Index: integer;
begin
  if FGoneFolders.IndexOf(Folder) >= 0 then
  begin
    Status := 404;
    Exit(ErrorText('not-found', 'No such folder'));
  end;
  Status := 200;
  Prefix := Folder;
  if Prefix <> '' then
    Prefix := Prefix + '/';
  Answer := TJSONObject.Create;
  Names := TStringList.Create;
  try
    Folders := TJSONArray.Create;
    Answer.Add('folders', Folders);
    Files := TJSONArray.Create;
    Answer.Add('files', Files);
    for Index := 0 to FPaths.Count - 1 do
    begin
      Path := FPaths[Index];
      if not Path.StartsWith(Prefix) then
        Continue;
      Rest := Copy(Path, Length(Prefix) + 1, Length(Path));
      if Pos('/', Rest) > 0 then
      begin
        Rest := Copy(Rest, 1, Pos('/', Rest) - 1);
        if Names.IndexOf(Rest) < 0 then
        begin
          Names.Add(Rest);
          Folders.Add(Rest);
        end;
        Continue;
      end;
      Listed := TJSONObject.Create;
      Files.Add(Listed);
      Listed.Add('name', Rest);
      Listed.Add('path', Path);
      Listed.Add('version', FVersions[Index]);
      Listed.Add('modified', '2026-12-26T00:00:00Z');
      Listed.Add('size', Length(FTexts[Index]));
    end;
    Result := Answer.AsJSON;
  finally
    FreeAndNil(Names);
    FreeAndNil(Answer);
  end;
end;

function TStandInStorage.ReadAnswer(const Path: string; out Status: integer): string;
var
  Answer: TJSONObject;
  Index: integer;
begin
  Index := FPaths.IndexOf(Path);
  if Index < 0 then
  begin
    Status := 404;
    Exit(ErrorText('not-found', 'No such file'));
  end;
  Status := 200;
  Answer := TJSONObject.Create;
  try
    Answer.Add('path', Path);
    Answer.Add('version', FVersions[Index]);
    Answer.Add('modified', '2026-12-26T00:00:00Z');
    Answer.Add('text', FTexts[Index]);
    Result := Answer.AsJSON;
  finally
    FreeAndNil(Answer);
  end;
end;

function TStandInStorage.SaveAnswer(const Body: string; out Status: integer): string;
var
  Sent, Checked: TJSONObject;
  Path, Text, Base, Err, More: string;
  Index: integer;
  IsNew, Restored: boolean;
begin
  Status := 400;
  Result := ErrorText('bad-request', 'No path, text and baseVersion');
  if not ParseJSONObject(Body, Sent, Err) then
    Exit;
  try
    IsNew := Assigned(Sent.Find('baseVersion')) and Sent.Nulls['baseVersion'];
    Base := '';
    if not GetJSONString(Sent, 'path', Path) or not GetJSONString(Sent, 'text', Text) or not
      (IsNew or GetJSONString(Sent, 'baseVersion', Base)) then
      Exit;
  finally
    FreeAndNil(Sent);
  end;
  Index := FPaths.IndexOf(Path);
  Status := 409;
  if IsNew and (Index >= 0) then
    Exit(ErrorText('exists', 'Taken'));
  Restored := not IsNew and (Index < 0) and (FGoneFolders.IndexOf(FolderOf(Path)) < 0);
  if not IsNew and not Restored and (Index < 0) then
    Exit(ErrorText('changed', 'Gone', ', "current": null'));
  if not IsNew and not Restored and (FVersions[Index] <> Base) then
    Exit(ErrorText('changed', 'Changed', ', "current": {"version": "other", "modified": "2026-12-26T00:00:00Z"}'));
  if not ParseJSONObject(Text, Checked, Err) then
  begin
    Status := 422;
    Exit(ErrorText('invalid', 'Not an OpenSloper file', ', "problems": []'));
  end;
  FreeAndNil(Checked);
  Status := 200;
  More := '';
  if Restored then
    More := ', "restored": true';
  Result := Format('{"path": "%s", "version": "%s", "modified": "2026-12-26T00:00:00Z"%s}',
    [StringToJSONString(Path), StringToJSONString(Write(Path, Text)), More]);
end;

function TStandInStorage.StorageAnswer(const Method, Request, Headers, Body: string; out Status: integer): string;
begin
  if not Allowed(Headers, Status, Result) then
    Exit;
  if FForcedStatus <> 0 then
  begin
    Status := FForcedStatus;
    Exit(FForcedAnswer);
  end;
  if (Method = 'GET') and Request.StartsWith('files?') then
    Result := ListAnswer(FormValue(Request, 'folder'), Status)
  else if (Method = 'GET') and Request.StartsWith('file?') then
    Result := ReadAnswer(FormValue(Request, 'path'), Status)
  else if FFull and (Method = 'PUT') then
  begin
    Status := 507;
    Result := ErrorText('quota', 'No room left');
  end
  else if (Method = 'PUT') and (Request = 'file') then
    Result := SaveAnswer(Body, Status)
  else
    Result := inherited StorageAnswer(Method, Request, Headers, Body, Status);
end;

end.
