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

// The patterns a file reads, each with a measurement set and size: the
// sources of a layout (.slayout) and of a drape file. Each source has an ID
// from the file's own never-reused counter, and is evaluated from the saved
// files, which a checksum tells when they change. Paths are stored relative to
// the file that lists them. The files can be given as text instead, as in the
// browser, which has no disk to read. No LCL dependency.
unit Sloper.Core.PatternSources;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Generics.Collections, fpjson, Sloper.Core.Pattern, Sloper.Core.Measurements, Sloper.Core.SizedPatterns;

type
  // A pattern file with its measurement set. The stored paths are as written
  // in the owning file; empty MeasurementFile means the one the pattern names.
  TPatternSource = class
  public
    Id: integer;
    PatternFile, MeasurementFile, Size: string;
    // The sizes drawn over each other, as written in the file; fewer than two
    // are a single size, Size
    Sizes: TStringArray;
    // Once read: those sizes in the table's order and as it writes them, with
    // any it does not have last; none for a single size. Pattern is at the
    // main size, which is one of them, and the others are in OtherSizes.
    NestSizes: TStringArray;
    OtherSizes: TSizedPatterns;
    Pattern: TPattern;
    Measurements: TMeasurementSet;
    // Why the source could not be read; empty when it is ready
    LoadError: string;
    // The path of a file the source needs and nobody has, as LoadError names it
    MissingFile: string;
    // The files read, and their stamps when they were
    PatternPath, MeasurementPath, LoadedStamp: string;
    // Read from text, not disk, so no file is watched
    InMemory: boolean;
    // The files' stamps now; differs from LoadedStamp once either is saved
    function CurrentStamp: string;
    // Draws the pattern at these sizes, or at one. The main size is kept when
    // it is one of them, else the middle one becomes it. Load it afterwards.
    procedure ChooseSizes(const Chosen: array of string);
    // The sizes it is drawn at: those of its nest, or the one it is at. Empty
    // with no measurements.
    function SizesInUse: TStringArray;
    // Choosing these sizes would change nothing: they are those in use, or
    // none and it has no nest
    function DrawnAt(const Chosen: array of string): boolean;
    // The pattern at one of NestSizes; nil when that size could not be read
    function PatternAt(const ASize: string): TPattern;
    // The size it is drawn at, or a nest's sizes, as text; '' without any
    function SizeText: string;
    destructor Destroy; override;
    procedure Unload;
  end;

  TPatternSourceList = specialize TObjectList<TPatternSource>;

  // The contents of the files sources read, by path, when there is no disk to
  // read them from. A path is relative to the file listing the sources, as
  // NormalSourcePath gives it; whoever supplies a file finds it by that path.
  TSourceFiles = class
  private
    FTexts: specialize TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    // Adds the file, or replaces it
    procedure Add(const Path, Text: string);
    function Find(const Path: string; out Text: string): boolean;
    // Every file given, by its path, sorted, as work in progress keeps them
    function Paths: TStringArray;
    procedure Clear;
  end;

  TPatternSources = class
  private
    FItems: TPatternSourceList;
    FNextId: integer;
    FFiles: TSourceFiles;
    FUnnamedFolder: string;
    FNests: boolean;
    // The lowest ID no source has, once the counter is past JSON_MAX_ID
    function LowestFreeId: integer;
    procedure LoadFromFiles(Source: TPatternSource);
    // Reads the source's size, or its sizes, and works the pattern out
    procedure EvaluateSizes(Source: TPatternSource);
    procedure FinishInMemory(Source: TPatternSource; const MeasurementText: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    function Add(const APatternFile, AMeasurementFile, ASize: string): TPatternSource;
    // The owner takes away what refers to the source first
    procedure Remove(Source: TPatternSource);
    function FindById(Id: integer): TPatternSource;
    // Reads the source's files again; OwnerFile is the file listing it, which
    // relative paths start from
    procedure Load(Source: TPatternSource; const OwnerFile: string);
    procedure LoadAll(const OwnerFile: string);
    // Records files given at other paths, once whoever supplied them has put
    // them there: each of FromPaths, from the owning file, becomes the one
    // of ToPaths at the same index. A pattern whose measurement file moves
    // where its reference no longer leads names the new path in the text
    // given for it; where no path from the pattern is known, the source
    // names the set itself. The texts stay under the old paths as well, for
    // an undo that brings those back. Load the sources again afterwards.
    procedure MoveFiles(const FromPaths, ToPaths: array of string);
    // The file listing them, FromOwner, is saved as ToOwner, and each of
    // FromFiles, which are on disk, is now the one of ToFiles at the same
    // index. The stored paths then lead from ToOwner. Load them again afterwards.
    procedure MoveOwner(const FromOwner, ToOwner: string; const FromFiles, ToFiles: array of string);
    // The paths the sources read, each once, as LoadFromFiles found them
    function UsedPaths: TStringArray;
    // Reads the source from the files' contents, as the web editor holds
    // them, rather than from disk; an empty MeasurementText is no set
    procedure LoadText(Source: TPatternSource; const PatternText, MeasurementText: string);
    // From now on Load reads the files given here, not disk, so undo and
    // reloading find them again. Clear keeps them.
    function UseFiles: TSourceFiles;
    // Load reads the disk again, and the files given are dropped
    procedure UseDisk;
    // Adds "nextId" and "sources" to a file's root
    procedure SaveTo(Root: TJSONObject);
    // Reads "sources" and "nextId"; on failure the sources are cleared
    function LoadFrom(Root: TJSONObject; out ErrorMessage: string): boolean;
    property Items: TPatternSourceList read FItems;
    // Whether the owning file may list several sizes for a source. They are
    // neither read nor written otherwise.
    property Nests: boolean read FNests write FNests;
    // A folder that means nothing to the user: a problem with a file in it
    // gives the file's name alone. '' for none.
    property UnnamedFolder: string read FUnnamedFolder write FUnnamedFolder;
    // A path as a problem gives it
    function ShownPath(const Path: string): string;
  end;

// A path as stored in OwnerFile: relative to its folder with "/" once it has
// one, else as given
function StoredSourcePath(const OwnerFile, Path: string): string;
function ResolveSourcePath(const OwnerFile, Stored: string): string;
// A path stored in FromOwner as ToOwner, the same file saved there, is to
// store it, as TPatternSources.MoveOwner
function MovedSourcePath(const Stored, FromOwner, ToOwner: string; const FromFiles, ToFiles: array of string): string;
// A stored path with '/' between its parts, '.' left out and each '..' taking
// away the part before it, where there is one: the key of a TSourceFiles
function NormalSourcePath(const Path: string): string;
// The path from the folder of FromFile to ToPath, both paths from the same
// folder, with '/'; empty where none is known, as when FromFile's folder is
// above that one or either is rooted
function RelativeSourcePath(const FromFile, ToPath: string): string;
// The name of a file's copy: ada.slm, 2 gives ada2.slm. FileName may have folders.
function NumberedFileName(const FileName: string; Number: integer): string;
// Has a pattern's text name its measurement file as Reference. False, with
// Text as it was, when it cannot be read; one naming it already stays as it is.
function NameSetInPattern(var Text: string; const Reference: string): boolean;
// A checksum of the contents: file times only go to the second, and these
// files are small enough to read each time. '-' when the file cannot be read.
function FileStamp(const Path: string): string;

resourcestring
  rsPatternSourcesList = 'The file has no valid "sources" list';
  rsPatternSourcesBad = 'Source %d has a missing, invalid or repeated ID, or no pattern';
  rsPatternSourcesSizes = 'Source %d has no valid "sizes" list';
  rsPatternSourcesNextId = '"nextId" must be a whole number above every source ID';
  rsPatternSourcesNoFile = 'File not found: %s';
  rsPatternSourcesMainSize = 'Size %s is not one of the sizes it is laid out at: %s';

implementation

uses
  Math, StrUtils, crc, Sloper.Core.JSON, Sloper.Core.PatternFile, Sloper.Core.SizeStyles;

function FileStamp(const Path: string): string;
var
  Text, Reason: string;
begin
  Result := '-';
  if (Path <> '') and FileExists(Path) and ReadTextFile(Path, Text, Reason) then
    Result := IntToStr(crc32(crc32(0, nil, 0), pbyte(PChar(Text)), Length(Text)));
end;

function StoredSourcePath(const OwnerFile, Path: string): string;
begin
  if OwnerFile = '' then
    Exit(Path);
  Result := ExtractRelativePath(ExtractFilePath(ExpandFileName(OwnerFile)), ExpandFileName(Path));
  if PathDelim <> '/' then
    Result := StringReplace(Result, PathDelim, '/', [rfReplaceAll]);
end;

function ResolveSourcePath(const OwnerFile, Stored: string): string;
var
  Folder: string;
begin
  Result := SetDirSeparators(Stored);
  Folder := ExtractFileDir(OwnerFile);
  if (Result <> '') and (Result[1] <> PathDelim) and (ExtractFileDrive(Result) = '') and (Folder <> '') then
    Result := ConcatPaths([Folder, Result]);
end;

function MovedSourcePath(const Stored, FromOwner, ToOwner: string; const FromFiles, ToFiles: array of string): string;
var
  Path: string;
  Index: integer;
begin
  Result := Stored;
  if Stored = '' then
    Exit;
  Path := ExpandFileName(ResolveSourcePath(FromOwner, Stored));
  for Index := 0 to High(FromFiles) do
    if SameFileName(ExpandFileName(FromFiles[Index]), Path) then
      Exit(StoredSourcePath(ToOwner, ToFiles[Index]));
  if (FromOwner = '') or not SameFileName(ExtractFileDir(ExpandFileName(FromOwner)), ExtractFileDir(ExpandFileName(ToOwner))) then
    Result := StoredSourcePath(ToOwner, Path);
end;

function NormalSourcePath(const Path: string): string;
var
  Part: string;
  Parts: TStringArray;
  Count: integer;
  Rooted: boolean;
begin
  Rooted := (Path <> '') and (Path[1] in ['/', '\']);
  Parts := nil;
  Count := 0;
  for Part in StringReplace(Path, '\', '/', [rfReplaceAll]).Split('/') do
    if (Part = '') or (Part = '.') then
      Continue
    else if (Part = '..') and (Count > 0) and (Parts[Count - 1] <> '..') then
      Dec(Count)
    else if (Part = '..') and Rooted then
      Continue
    else
    begin
      if Count = Length(Parts) then
        SetLength(Parts, Count + 4);
      Parts[Count] := Part;
      Inc(Count);
    end;
  Result := string.Join('/', Parts, 0, Count);
  if Rooted then
    Result := '/' + Result;
end;

function RelativeSourcePath(const FromFile, ToPath: string): string;
var
  FromParts, ToParts: TStringArray;
  Common, Index: integer;
begin
  FromParts := NormalSourcePath(FromFile).Split('/');
  ToParts := NormalSourcePath(ToPath).Split('/');
  if (Length(FromParts) = 0) or (Length(ToParts) = 0) or (FromParts[0] = '') or (ToParts[0] = '') then
    Exit('');
  // The folders both lie in, the file names left out
  Common := 0;
  while (Common < High(FromParts)) and (Common < High(ToParts)) and (FromParts[Common] = ToParts[Common]) do
    Inc(Common);
  Result := '';
  for Index := Common to High(FromParts) - 1 do
  begin
    if FromParts[Index] = '..' then
      Exit('');
    Result := Result + '../';
  end;
  Result := Result + string.Join('/', ToParts, Common, Length(ToParts) - Common);
end;

function NumberedFileName(const FileName: string; Number: integer): string;
var
  Extension: string;
begin
  Extension := ExtractFileExt(FileName);
  Result := Copy(FileName, 1, Length(FileName) - Length(Extension)) + IntToStr(Number) + Extension;
end;

function NameSetInPattern(var Text: string; const Reference: string): boolean;
var
  Pattern: TPattern;
  Reason: string;
begin
  Pattern := TPattern.Create;
  try
    Result := LoadPatternFromText(Pattern, Text, Reason);
    if not Result or (NormalSourcePath(Pattern.MeasurementFile) = Reference) then
      Exit;
    Pattern.MeasurementFile := Reference;
    Text := SavePatternToText(Pattern);
  finally
    FreeAndNil(Pattern);
  end;
end;

// The measurement file a pattern at PatternPath, a normal path, names as Reference
function NormalSiblingPath(const PatternPath, Reference: string): string;
var
  Folder: string;
begin
  Folder := ExtractFileDir(PatternPath);
  if (Reference[1] in ['/', '\']) or (Folder = '') then
    Result := NormalSourcePath(Reference)
  else
    Result := NormalSourcePath(Folder + '/' + Reference);
end;

{ TSourceFiles }

constructor TSourceFiles.Create;
begin
  FTexts := specialize TDictionary<string, string>.Create;
end;

destructor TSourceFiles.Destroy;
begin
  FreeAndNil(FTexts);
  inherited Destroy;
end;

procedure TSourceFiles.Add(const Path, Text: string);
begin
  FTexts.AddOrSetValue(NormalSourcePath(Path), Text);
end;

function TSourceFiles.Find(const Path: string; out Text: string): boolean;
begin
  Result := FTexts.TryGetValue(NormalSourcePath(Path), Text);
end;

function TSourceFiles.Paths: TStringArray;
var
  Path: string;
begin
  Result := nil;
  for Path in FTexts.Keys do
    Insert(Path, Result, Length(Result));
  specialize TArrayHelper<string>.Sort(Result);
end;

procedure TSourceFiles.Clear;
begin
  FTexts.Clear;
end;

{ TPatternSource }

function TPatternSource.CurrentStamp: string;
begin
  if InMemory then
    Result := LoadedStamp
  else
    Result := FileStamp(PatternPath) + ' ' + FileStamp(MeasurementPath);
end;

// The sizes without repeats, in the table's order and as it writes them; those
// it does not have come last, as they were
function TableOrder(Table: TMeasurementSet; const Sizes: array of string): TStringArray;
var
  Index: integer;
  Size: string;
begin
  Result := nil;
  if Assigned(Table) then
    for Index := 0 to Table.SizeCount - 1 do
      if IndexText(Table.Sizes[Index], Sizes) >= 0 then
        Insert(Table.Sizes[Index], Result, Length(Result));
  for Size in Sizes do
    if IndexText(Size, Result) < 0 then
      Insert(Size, Result, Length(Result));
end;

// The lower of the two in the middle when they are even in number
function MiddleSize(const Ordered: TStringArray): string;
begin
  Result := Ordered[High(Ordered) div 2];
end;

procedure TPatternSource.ChooseSizes(const Chosen: array of string);
var
  Ordered: TStringArray;
  Main: string;
begin
  Ordered := TableOrder(Measurements, Chosen);
  Main := Size;
  if (Main = '') and Assigned(Measurements) then
    Main := Measurements.SizeName;
  if (Length(Ordered) > 0) and (IndexText(Main, Ordered) < 0) then
    Main := MiddleSize(Ordered);
  Size := Main;
  Sizes := nil;
  if Length(Ordered) > 1 then
    Sizes := Ordered;
end;

function TPatternSource.SizesInUse: TStringArray;
begin
  Result := Copy(NestSizes);
  if (Length(Result) = 0) and Assigned(Measurements) then
    Result := [Measurements.SizeName];
end;

function TPatternSource.DrawnAt(const Chosen: array of string): boolean;
begin
  if Length(Chosen) = 0 then
    Exit(Length(NestSizes) = 0);
  Result := string.Join(#10, TableOrder(Measurements, Chosen)) = string.Join(#10, SizesInUse);
end;

function TPatternSource.PatternAt(const ASize: string): TPattern;
var
  Index: integer;
begin
  for Index := 0 to OtherSizes.Count - 1 do
    if OtherSizes[Index].Size = ASize then
      Exit(OtherSizes[Index].Pattern);
  Result := Pattern;
end;

function TPatternSource.SizeText: string;
begin
  Result := '';
  if Length(NestSizes) > 0 then
    Result := SizeListText(NestSizes, PatternSizes(Pattern))
  else if Assigned(Measurements) then
    Result := Measurements.SizeName;
end;

destructor TPatternSource.Destroy;
begin
  Unload;
  inherited Destroy;
end;

// The pattern reads the measurement set, so it goes first
procedure TPatternSource.Unload;
begin
  NestSizes := nil;
  FreeAndNil(OtherSizes);
  FreeAndNil(Pattern);
  FreeAndNil(Measurements);
end;

{ TPatternSources }

constructor TPatternSources.Create;
begin
  FItems := TPatternSourceList.Create;
  FNextId := 1;
end;

destructor TPatternSources.Destroy;
begin
  FreeAndNil(FItems);
  FreeAndNil(FFiles);
  inherited Destroy;
end;

function TPatternSources.UseFiles: TSourceFiles;
begin
  if not Assigned(FFiles) then
    FFiles := TSourceFiles.Create;
  Result := FFiles;
end;

procedure TPatternSources.UseDisk;
begin
  FreeAndNil(FFiles);
end;

procedure TPatternSources.Clear;
begin
  FItems.Clear;
  FNextId := 1;
end;

function TPatternSources.LowestFreeId: integer;
begin
  Result := 1;
  while Assigned(FindById(Result)) do
    Inc(Result);
end;

function TPatternSources.Add(const APatternFile, AMeasurementFile, ASize: string): TPatternSource;
begin
  Result := TPatternSource.Create;
  FItems.Add(Result);
  // Past the highest ID a file may hold, as for pattern IDs: the lowest free
  if FNextId > JSON_MAX_ID then
    Result.Id := LowestFreeId
  else
  begin
    Result.Id := FNextId;
    Inc(FNextId);
  end;
  Result.PatternFile := APatternFile;
  Result.MeasurementFile := AMeasurementFile;
  Result.Size := ASize;
end;

procedure TPatternSources.Remove(Source: TPatternSource);
begin
  FItems.Remove(Source);
end;

function TPatternSources.FindById(Id: integer): TPatternSource;
var
  Source: TPatternSource;
begin
  for Source in FItems do
    if Source.Id = Id then
      Exit(Source);
  Result := nil;
end;

function TPatternSources.ShownPath(const Path: string): string;
begin
  Result := Path;
  if (FUnnamedFolder <> '') and StartsText(IncludeTrailingPathDelimiter(FUnnamedFolder), ExpandFileName(Path)) then
    Result := ExtractFileName(Path);
end;

procedure TPatternSources.EvaluateSizes(Source: TPatternSource);
var
  Ordered, Others: TStringArray;
  Main, Size: string;
begin
  Ordered := nil;
  if FNests then
    Ordered := TableOrder(Source.Measurements, Source.Sizes);
  Main := Source.Size;
  if (Main = '') and (Length(Ordered) > 1) then
    Main := MiddleSize(Ordered);
  if (Main <> '') and not Source.Measurements.SelectSize(Main) then
  begin
    Source.LoadError := Format(rsMeasurementUnknownSize, [Main]);
    Exit;
  end;
  if (Length(Ordered) > 1) and (IndexText(Main, Ordered) < 0) then
  begin
    Source.LoadError := Format(rsPatternSourcesMainSize, [Main, string.Join(', ', Ordered)]);
    Exit;
  end;
  Source.Pattern.Evaluate;
  if Length(Ordered) < 2 then
    Exit;
  Others := nil;
  for Size in Ordered do
    if not SameText(Size, Main) then
      Insert(Size, Others, Length(Others));
  Source.NestSizes := Ordered;
  Source.OtherSizes := TSizedPatterns.Create(Source.Pattern, Others);
end;

procedure TPatternSources.Load(Source: TPatternSource; const OwnerFile: string);
var
  Err: string;
begin
  if Assigned(FFiles) then
  begin
    LoadFromFiles(Source);
    Exit;
  end;
  Source.Unload;
  Source.LoadError := '';
  Source.MissingFile := '';
  Source.InMemory := False;
  Source.PatternPath := ResolveSourcePath(OwnerFile, Source.PatternFile);
  Source.MeasurementPath := '';
  // Taken before reading, so a save during the read is not missed
  Source.LoadedStamp := Source.CurrentStamp;
  if not FileExists(Source.PatternPath) then
  begin
    Source.MissingFile := Source.PatternPath;
    Source.LoadError := Format(rsPatternSourcesNoFile, [ShownPath(Source.PatternPath)]);
    Exit;
  end;
  Source.Pattern := TPattern.Create;
  Source.Measurements := TMeasurementSet.Create;
  if not LoadPatternFromFile(Source.Pattern, Source.PatternPath, Err) then
  begin
    Source.LoadError := Err;
    Exit;
  end;
  Source.MeasurementPath := ResolveSourcePath(OwnerFile, Source.MeasurementFile);
  if Source.MeasurementPath = '' then
    Source.MeasurementPath := MeasurementFilePath(Source.Pattern, Source.PatternPath);
  Source.LoadedStamp := Source.CurrentStamp;
  if Source.MeasurementPath <> '' then
  begin
    if not FileExists(Source.MeasurementPath) then
    begin
      Source.MissingFile := Source.MeasurementPath;
      Source.LoadError := Format(rsPatternSourcesNoFile, [ShownPath(Source.MeasurementPath)]);
      Exit;
    end;
    if not Source.Measurements.LoadFromFile(Source.MeasurementPath, Err) then
    begin
      Source.LoadError := Err;
      Exit;
    end;
    Source.Pattern.Measurements := Source.Measurements;
  end;
  EvaluateSizes(Source);
end;

// Unloads the source, to be read from text
procedure StartInMemory(Source: TPatternSource);
begin
  Source.Unload;
  Source.LoadError := '';
  Source.MissingFile := '';
  Source.PatternPath := '';
  Source.MeasurementPath := '';
  Source.LoadedStamp := '';
  Source.InMemory := True;
end;

function ReadPatternText(Source: TPatternSource; const Text: string): boolean;
begin
  Source.Pattern := TPattern.Create;
  Source.Measurements := TMeasurementSet.Create;
  Result := LoadPatternFromText(Source.Pattern, Text, Source.LoadError);
end;

// The set, its size, and the pattern evaluated with them
procedure TPatternSources.FinishInMemory(Source: TPatternSource; const MeasurementText: string);
begin
  if MeasurementText <> '' then
  begin
    if not Source.Measurements.LoadFromText(MeasurementText, Source.LoadError) then
      Exit;
    Source.Pattern.Measurements := Source.Measurements;
  end;
  EvaluateSizes(Source);
end;

procedure TPatternSources.LoadText(Source: TPatternSource; const PatternText, MeasurementText: string);
begin
  StartInMemory(Source);
  if ReadPatternText(Source, PatternText) then
    FinishInMemory(Source, MeasurementText);
end;

procedure TPatternSources.LoadFromFiles(Source: TPatternSource);

  procedure Missing(const Path: string);
  begin
    Source.MissingFile := Path;
    Source.LoadError := Format(rsPatternSourcesNoFile, [Path]);
  end;

var
  PatternText, MeasurementText: string;
begin
  StartInMemory(Source);
  Source.PatternPath := NormalSourcePath(Source.PatternFile);
  if not FFiles.Find(Source.PatternPath, PatternText) then
  begin
    Missing(Source.PatternPath);
    Exit;
  end;
  if not ReadPatternText(Source, PatternText) then
    Exit;
  // As on disk: the layout's own set, else the one the pattern names beside it
  if Source.MeasurementFile <> '' then
    Source.MeasurementPath := NormalSourcePath(Source.MeasurementFile)
  else if Source.Pattern.MeasurementFile <> '' then
    Source.MeasurementPath := NormalSiblingPath(Source.PatternPath, Source.Pattern.MeasurementFile);
  MeasurementText := '';
  if (Source.MeasurementPath <> '') and not FFiles.Find(Source.MeasurementPath, MeasurementText) then
  begin
    Missing(Source.MeasurementPath);
    Exit;
  end;
  FinishInMemory(Source, MeasurementText);
end;

// The text given for the pattern at PatternPath, naming the set at SetPath;
// false where no path from the pattern to the set is known
function NameSetIn(Files: TSourceFiles; const PatternPath, SetPath: string): boolean;
var
  Reference, Text: string;
begin
  Reference := RelativeSourcePath(PatternPath, SetPath);
  if (Reference = '') or not Files.Find(PatternPath, Text) then
    Exit(False);
  Result := NameSetInPattern(Text, Reference);
  if Result then
    Files.Add(PatternPath, Text);
end;

procedure TPatternSources.MoveFiles(const FromPaths, ToPaths: array of string);

  function Moved(const Path: string): string;
  var
    Index: integer;
  begin
    for Index := 0 to High(FromPaths) do
      if NormalSourcePath(FromPaths[Index]) = Path then
        Exit(NormalSourcePath(ToPaths[Index]));
    Result := Path;
  end;

var
  Source: TPatternSource;
  Index: integer;
  Text, OldPattern, NewPattern, OldSet, NewSet: string;
begin
  if not Assigned(FFiles) then
    Exit;
  for Index := 0 to Min(High(FromPaths), High(ToPaths)) do
    if FFiles.Find(FromPaths[Index], Text) then
      FFiles.Add(ToPaths[Index], Text);
  for Source in FItems do
  begin
    OldPattern := NormalSourcePath(Source.PatternFile);
    NewPattern := Moved(OldPattern);
    if NewPattern <> OldPattern then
      Source.PatternFile := NewPattern;
    OldSet := Source.MeasurementPath;
    if OldSet = '' then
      Continue;
    NewSet := Moved(OldSet);
    if Source.MeasurementFile <> '' then
    begin
      if NewSet <> OldSet then
        Source.MeasurementFile := NewSet;
    end
    else if Assigned(Source.Pattern) and (NormalSiblingPath(NewPattern, Source.Pattern.MeasurementFile) <> NewSet) and not
      NameSetIn(FFiles, NewPattern, NewSet) then
      Source.MeasurementFile := NewSet;
  end;
end;

procedure TPatternSources.MoveOwner(const FromOwner, ToOwner: string; const FromFiles, ToFiles: array of string);
var
  Source: TPatternSource;
begin
  for Source in FItems do
  begin
    Source.PatternFile := MovedSourcePath(Source.PatternFile, FromOwner, ToOwner, FromFiles, ToFiles);
    Source.MeasurementFile := MovedSourcePath(Source.MeasurementFile, FromOwner, ToOwner, FromFiles, ToFiles);
  end;
end;

function TPatternSources.UsedPaths: TStringArray;

  procedure AddOnce(const Path: string);
  begin
    if (Path <> '') and (IndexStr(Path, Result) < 0) then
      Insert(Path, Result, Length(Result));
  end;

var
  Source: TPatternSource;
begin
  Result := nil;
  for Source in FItems do
  begin
    AddOnce(Source.PatternPath);
    AddOnce(Source.MeasurementPath);
  end;
end;

procedure TPatternSources.LoadAll(const OwnerFile: string);
var
  Source: TPatternSource;
begin
  for Source in FItems do
    Load(Source, OwnerFile);
end;

procedure TPatternSources.SaveTo(Root: TJSONObject);
var
  List, SizeList: TJSONArray;
  Item: TJSONObject;
  Source: TPatternSource;
  Size: string;
begin
  Root.Add('nextId', FNextId);
  List := TJSONArray.Create;
  Root.Add('sources', List);
  for Source in FItems do
  begin
    Item := TJSONObject.Create;
    List.Add(Item);
    Item.Add('id', Source.Id);
    Item.Add('pattern', Source.PatternFile);
    if Source.MeasurementFile <> '' then
      Item.Add('measurementFile', Source.MeasurementFile);
    if Source.Size <> '' then
      Item.Add('size', Source.Size);
    if FNests and (Length(Source.Sizes) > 1) then
    begin
      SizeList := TJSONArray.Create;
      Item.Add('sizes', SizeList);
      for Size in Source.Sizes do
        SizeList.Add(Size);
    end;
  end;
end;

// False when the member is there but is no list of text
function ReadSizes(Item: TJSONObject; out Sizes: TStringArray): boolean;
var
  List: TJSONData;
  Index: integer;
begin
  Sizes := nil;
  List := Item.Find('sizes');
  if not Assigned(List) then
    Exit(True);
  if List.JSONType <> jtArray then
    Exit(False);
  for Index := 0 to List.Count - 1 do
  begin
    if List.Items[Index].JSONType <> jtString then
      Exit(False);
    Insert(List.Items[Index].AsString, Sizes, Length(Sizes));
  end;
  Result := True;
end;

function TPatternSources.LoadFrom(Root: TJSONObject; out ErrorMessage: string): boolean;
var
  Data: TJSONData;
  Item: TJSONObject;
  Source: TPatternSource;
  Index, Id, Top, Saved: integer;
  PatternText: string;

  function Fail(const Msg: string): boolean;
  begin
    ErrorMessage := Msg;
    Clear;
    Result := False;
  end;

begin
  Clear;
  ErrorMessage := '';
  Data := Root.Find('sources');
  if not Assigned(Data) or (Data.JSONType <> jtArray) then
    Exit(Fail(rsPatternSourcesList));
  Top := 0;
  for Index := 0 to Data.Count - 1 do
  begin
    if Data.Items[Index].JSONType <> jtObject then
      Exit(Fail(rsPatternSourcesList));
    Item := TJSONObject(Data.Items[Index]);
    if not GetJSONId(Item, 'id', Id) or Assigned(FindById(Id)) or not GetJSONString(Item, 'pattern', PatternText) then
      Exit(Fail(Format(rsPatternSourcesBad, [Index + 1])));
    Source := TPatternSource.Create;
    FItems.Add(Source);
    Source.Id := Id;
    Source.PatternFile := PatternText;
    GetJSONString(Item, 'measurementFile', Source.MeasurementFile);
    GetJSONString(Item, 'size', Source.Size);
    if FNests and not ReadSizes(Item, Source.Sizes) then
      Exit(Fail(Format(rsPatternSourcesSizes, [Id])));
    Top := Max(Top, Id);
  end;
  FNextId := Top + 1;
  if Assigned(Root.Find('nextId')) then
  begin
    if not GetJSONInteger(Root, 'nextId', Saved) or (Saved < FNextId) then
      Exit(Fail(rsPatternSourcesNextId));
    FNextId := Saved;
  end;
  Result := True;
end;

end.
