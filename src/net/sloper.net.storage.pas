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

// The files a host keeps for the user, over its storage API: a folder's list,
// reading a file and saving one. The API is in documents/design/web-version.md
// (A storage server, and The storage API with a key). It keeps nothing on the
// computer and runs on the thread that calls it. What the host answers is
// untrusted: a name or path that breaks the API's rules is never passed on,
// and a file is read only up to its format's size limit. No LCL dependency.
unit Sloper.Net.Storage;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Net.Host;

type
  TStorageFile = record
    Name: string;
    // From the top of the user's storage, with /
    Path: string;
    // Opaque; it changes with every write
    Version: string;
  end;

  TStorageListing = record
    Folders: TStringArray;
    Files: array of TStorageFile;
  end;

  TStorageSave = record
    // The version written
    Version: string;
    // The file was no longer there, and the host put it back
    Restored: boolean;
    // Not told whether it was saved, as the answer was lost: before saving
    // again, read the file and compare its text
    Unsure: boolean;
  end;

  // One request at a time; Abort may come from another thread
  TStorageClient = class(THostClient)
  private
    FHost: THostInfo;
    FKey: string;
    function BadAnswer(const Url: string; out ErrorMessage: string): THostAnswer;
    function PutRefusal(Status: integer; const Url, Path, Text: string; out ErrorMessage: string): THostAnswer;
  public
    // AHost as Find gave it, and the user's key for it
    constructor Create(const AHost: THostInfo; const AKey: string);
    // What is in Folder, '' being the top
    function List(const Folder: string; out Listing: TStorageListing; out ErrorMessage: string): THostAnswer;
    // The newest version of a pattern, measurement file, layout or drape
    function Get(const Path: string; out Text, Version, ErrorMessage: string): THostAnswer;
    // Saves Text, based on BaseVersion of the file, or '' for a new file
    function Put(const Path, Text, BaseVersion: string; out Saved: TStorageSave; out ErrorMessage: string): THostAnswer;
    // Changed only between requests
    property Host: THostInfo read FHost write FHost;
    property Key: string write FKey;
  end;

// Whether Path can name a file or folder in cloud storage: no part of it
// empty, . or .., and no \, : or control character, so it never leads out of
// the folder it is put in
function IsStoragePath(const Path: string): boolean;
// The most bytes a file of this name can have, and what messages call its
// kind; False when it is not one the desktop apps open
function StorageFileLimit(const Name: string; out MaxBytes: integer; out KindName: string): boolean;

resourcestring
  rsStorageBadPath = '%s is not a path in cloud storage';
  rsStorageWrongKind = '%s is not a file the desktop apps open';
  rsStorageMissing = '%s is not in %s';
  rsStorageChanged = '%s was changed in %s meanwhile';
  rsStorageFolderGone = '%s and its folder are no longer in %s';
  rsStorageExists = '%s is in %s already';

implementation

uses
  Sloper.Core.HostText, fpjson, Sloper.Core.JSON, Sloper.Core.FileLimits, Sloper.Core.Version, Sloper.Core.DrapeFile;

type
  TStorageKind = record
    Extension: string;
    MaxBytes: integer;
  end;

const
  // As Sloper.Core.FileInfo gives them, whose table is built when first asked
  // for, which is not safe on a thread
  STORAGE_KINDS: array[0..3] of TStorageKind = (
    (Extension: PATTERN_FILE_EXT; MaxBytes: PATTERN_MAX_BYTES),
    (Extension: MEASUREMENT_FILE_EXT; MaxBytes: MEASUREMENTS_MAX_BYTES),
    (Extension: '.slayout'; MaxBytes: LAYOUT_MAX_BYTES),
    (Extension: DRAPE_EXTENSION; MaxBytes: DRAPE_MAX_BYTES));
  JSON_TYPE = 'application/json';
  // A list of some thousands of files, in bytes
  LISTING_LIMIT = 4 * 1024 * 1024;
  // A file's text within JSON is longer: a quote or line end takes two
  // bytes, and an accented letter written \u00e9 takes three for each of its own
  ESCAPED_GROWTH = 3;
  // The rest of the answer with a file's text, in bytes
  ANSWER_ROOM = 64 * 1024;
  EXISTS_ERROR = 'exists';
  HTTP_OK = 200;
  HTTP_NOT_FOUND = 404;
  HTTP_CONFLICT = 409;
  HTTP_SERVER_ERROR = 500;

function IsStoragePath(const Path: string): boolean;
var
  Letter: char;
  Part: string;
begin
  if (Path = '') or (CharacterCount(Path) > FILE_PATH_MAX_LENGTH) then
    Exit(False);
  for Letter in Path do
    if Letter in [#0..#31, #127, '\', ':'] then
      Exit(False);
  // Split gives no part for a / at the end
  if Path.EndsWith('/') then
    Exit(False);
  for Part in Path.Split(['/']) do
    if (Part = '') or (Part = '.') or (Part = '..') then
      Exit(False);
  Result := True;
end;

function StorageFileLimit(const Name: string; out MaxBytes: integer; out KindName: string): boolean;
var
  Index: integer;
begin
  MaxBytes := 0;
  KindName := '';
  for Index := Low(STORAGE_KINDS) to High(STORAGE_KINDS) do
    if LowerCase(Name).EndsWith(STORAGE_KINDS[Index].Extension) then
    begin
      MaxBytes := STORAGE_KINDS[Index].MaxBytes;
      case Index of
        0: KindName := rsLimitPattern;
        1: KindName := rsLimitMeasurements;
        2: KindName := rsLimitLayout;
        else
          KindName := rsLimitDrape;
      end;
      Exit(True);
    end;
  Result := False;
end;

constructor TStorageClient.Create(const AHost: THostInfo; const AKey: string);
begin
  inherited Create;
  FHost := AHost;
  FKey := AKey;
end;

// A request done, but not answered as the API says
function TStorageClient.BadAnswer(const Url: string; out ErrorMessage: string): THostAnswer;
begin
  Result := Refusal(HTTP_OK, Url, '', ErrorMessage);
end;

// The folder's own files alone, each with a path that leads to it. Any other
// is left out, as is a name no path can have.
function ReadListedFile(Data: TJSONData; const Prefix: string; out Listed: TStorageFile): boolean;
begin
  Listed := Default(TStorageFile);
  Result := (Data is TJSONObject) and GetJSONString(TJSONObject(Data), 'name', Listed.Name) and
    GetJSONString(TJSONObject(Data), 'path', Listed.Path) and GetJSONString(TJSONObject(Data), 'version', Listed.Version) and
    (Listed.Version <> '') and (Pos('/', Listed.Name) = 0) and (Listed.Path = Prefix + Listed.Name) and IsStoragePath(Listed.Path);
end;

// Prefix is the folder's path with its /, or ''
function ReadListing(Answer: TJSONObject; const Prefix: string; out Listing: TStorageListing): boolean;
var
  Folders, Files, Item: TJSONData;
  Listed: TStorageFile;
  Index, Count: integer;
  Name: string;
begin
  Listing := Default(TStorageListing);
  Folders := Answer.Find('folders');
  Files := Answer.Find('files');
  if not (Folders is TJSONArray) or not (Files is TJSONArray) then
    Exit(False);
  SetLength(Listing.Folders, Folders.Count);
  Count := 0;
  for Index := 0 to Folders.Count - 1 do
  begin
    Item := Folders.Items[Index];
    if Item.JSONType <> jtString then
      Continue;
    Name := Item.AsString;
    if (Pos('/', Name) = 0) and IsStoragePath(Prefix + Name) then
    begin
      Listing.Folders[Count] := Name;
      Inc(Count);
    end;
  end;
  SetLength(Listing.Folders, Count);
  SetLength(Listing.Files, Files.Count);
  Count := 0;
  for Index := 0 to Files.Count - 1 do
    if ReadListedFile(Files.Items[Index], Prefix, Listed) then
    begin
      Listing.Files[Count] := Listed;
      Inc(Count);
    end;
  SetLength(Listing.Files, Count);
  Result := True;
end;

function TStorageClient.List(const Folder: string; out Listing: TStorageListing; out ErrorMessage: string): THostAnswer;
var
  Request: THostRequest;
  Text, Err, Prefix: string;
  Status: integer;
  Answer: TJSONObject;
begin
  Listing := Default(TStorageListing);
  if (Folder <> '') and not IsStoragePath(Folder) then
  begin
    ErrorMessage := Format(rsStorageBadPath, [HostText(Folder)]);
    Exit(haRefused);
  end;
  Request := HostRequest('GET', FHost.ApiUrl + 'files?folder=' + EncodeParameter(Folder), FKey);
  Request.AnswerLimit := LISTING_LIMIT;
  Result := Send(Request, Status, Text, ErrorMessage);
  if Result <> haDone then
    Exit;
  if Status = HTTP_NOT_FOUND then
  begin
    ErrorMessage := Format(rsStorageMissing, [HostText(Folder), FHost.StorageName]);
    Exit(haMissing);
  end;
  if not IsSuccess(Status) then
    Exit(Refusal(Status, Request.Url, Text, ErrorMessage));
  Prefix := Folder;
  if Prefix <> '' then
    Prefix := Prefix + '/';
  Result := haRefused;
  if ParseJSONObject(Text, Answer, Err) then
  try
    if ReadListing(Answer, Prefix, Listing) then
      Result := haDone;
  finally
    FreeAndNil(Answer);
  end;
  if Result <> haDone then
    Result := BadAnswer(Request.Url, ErrorMessage);
end;

function TStorageClient.Get(const Path: string; out Text, Version, ErrorMessage: string): THostAnswer;
var
  Request: THostRequest;
  Reply, Err, KindName: string;
  Status, MaxBytes: integer;
  Answer: TJSONObject;
  Read: boolean;
begin
  Text := '';
  Version := '';
  ErrorMessage := '';
  if not IsStoragePath(Path) then
    ErrorMessage := Format(rsStorageBadPath, [HostText(Path)])
  else if not StorageFileLimit(Path, MaxBytes, KindName) then
    ErrorMessage := Format(rsStorageWrongKind, [HostText(Path)]);
  if ErrorMessage <> '' then
    Exit(haRefused);
  Request := HostRequest('GET', FHost.ApiUrl + 'file?path=' + EncodeParameter(Path), FKey);
  Request.AnswerLimit := int64(MaxBytes) * ESCAPED_GROWTH + ANSWER_ROOM;
  Result := Send(Request, Status, Reply, ErrorMessage);
  if Result <> haDone then
    Exit;
  if Status = HTTP_NOT_FOUND then
  begin
    ErrorMessage := Format(rsStorageMissing, [HostText(Path), FHost.StorageName]);
    Exit(haMissing);
  end;
  if not IsSuccess(Status) then
    Exit(Refusal(Status, Request.Url, Reply, ErrorMessage));
  Read := False;
  if ParseJSONObject(Reply, Answer, Err) then
  try
    Read := GetJSONString(Answer, 'text', Text) and GetJSONString(Answer, 'version', Version) and (Version <> '');
  finally
    FreeAndNil(Answer);
  end;
  if not Read then
    Result := BadAnswer(Request.Url, ErrorMessage)
  else if not CheckFileSize(Text, MaxBytes, KindName, ErrorMessage) then
    Result := haRefused;
  if Result <> haDone then
  begin
    Text := '';
    Version := '';
  end;
end;

// A save the host did not do. A 409 says why in error, and in current, which
// is null when the file's folder is gone too.
function TStorageClient.PutRefusal(Status: integer; const Url, Path, Text: string; out ErrorMessage: string): THostAnswer;
var
  Answer: TJSONObject;
  Current: TJSONData;
  Code, Err: string;
begin
  if (Status <> HTTP_CONFLICT) or not ParseJSONObject(Text, Answer, Err) then
    Exit(Refusal(Status, Url, Text, ErrorMessage));
  try
    Current := Answer.Find('current');
    if GetJSONString(Answer, 'error', Code) and (Code = EXISTS_ERROR) then
    begin
      ErrorMessage := rsStorageExists;
      Result := haExists;
    end
    else if Assigned(Current) and (Current.JSONType = jtNull) then
    begin
      ErrorMessage := rsStorageFolderGone;
      Result := haFolderGone;
    end
    else
    begin
      ErrorMessage := rsStorageChanged;
      Result := haChanged;
    end;
    ErrorMessage := Format(ErrorMessage, [HostText(Path), FHost.StorageName]);
  finally
    FreeAndNil(Answer);
  end;
end;

function SaveBody(const Path, Text, BaseVersion: string): string;
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.Add('path', Path);
    Body.Add('text', Text);
    if BaseVersion = '' then
      Body.Add('baseVersion', TJSONNull.Create)
    else
      Body.Add('baseVersion', BaseVersion);
    Result := Body.AsJSON;
  finally
    FreeAndNil(Body);
  end;
end;

function TStorageClient.Put(const Path, Text, BaseVersion: string; out Saved: TStorageSave; out ErrorMessage: string): THostAnswer;
var
  Request: THostRequest;
  Reply, Err: string;
  Status: integer;
  Answer: TJSONObject;
begin
  Saved := Default(TStorageSave);
  if not IsStoragePath(Path) then
  begin
    ErrorMessage := Format(rsStorageBadPath, [HostText(Path)]);
    Exit(haRefused);
  end;
  Request := HostRequest('PUT', FHost.ApiUrl + 'file', FKey);
  Request.ContentType := JSON_TYPE;
  Request.Body := SaveBody(Path, Text, BaseVersion);
  Result := Send(Request, Status, Reply, ErrorMessage);
  if Result <> haDone then
  begin
    Saved.Unsure := True;
    Exit;
  end;
  if not IsSuccess(Status) then
  begin
    // As from a proxy that gave up waiting for the host
    Saved.Unsure := Status >= HTTP_SERVER_ERROR;
    Exit(PutRefusal(Status, Request.Url, Path, Reply, ErrorMessage));
  end;
  if ParseJSONObject(Reply, Answer, Err) then
  try
    if GetJSONString(Answer, 'version', Saved.Version) and (Saved.Version <> '') then
    begin
      // Optional, and so False unless it is true
      if not GetJSONBoolean(Answer, 'restored', Saved.Restored) then
        Saved.Restored := False;
      Exit;
    end;
  finally
    FreeAndNil(Answer);
  end;
  Saved.Version := '';
  Saved.Unsure := True;
  Result := BadAnswer(Request.Url, ErrorMessage);
end;

end.
