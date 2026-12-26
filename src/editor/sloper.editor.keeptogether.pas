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

// Which files go with a layout or a drape saved in another place, and under
// what names (issue #521): the patterns its sources read, and their
// measurement files, each beside it and named plainly. It is told what is
// there and asks the user through an event, so it needs neither the network
// nor a window. The same rules are the web's keepSourcesWith.
unit Sloper.Editor.KeepTogether;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.PatternSources;

type
  // What the place saved to has under a name
  TKeepState = (ksFree, ksSameText, ksOtherText);

  TKeepQuestion = (
    // The folder has a different one of that name: use that one
    kqUseOther,
    // If not, save it, the first name, as the second
    kqSaveAs,
    // Save copies of these
    kqSaveCopies
    );

  TKeepAskEvent = function(Question: TKeepQuestion; const Names: TStringArray): boolean of object;
  // Whether a file, by its path here, is one to keep with it
  TKeepFilter = function(const Path: string): boolean;

  TKeptFile = record
    // Where it is on this computer
    Path: string;
    // In the folder saved to
    Name: string;
    Text: string;
    // Already in the folder saved to, or not to be read here, so only recorded
    Settled: boolean;
    // It was there from the start, as it is to be
    Stays: boolean;
    // To be written, else the one there is used
    Write: boolean;
    // A pattern's own set, which its text names, as an index; -1 for none
    OwnSet: integer;
    // The user was asked about this name
    Agreed: boolean;
  end;

  // In turn: NextLook and Found until there is nothing more to look at, then
  // AskToSave, then what Files says is written or used
  TKeepTogether = class
  private
    FFiles: array of TKeptFile;
    FCurrent, FNumber: integer;
    // The user would not use the one there, so another name is looked for
    FRenaming: boolean;
    FTried: string;
    FDeclined: boolean;
    FOnAsk: TKeepAskEvent;
    function GetCount: integer;
    function GetFile(Index: integer): TKeptFile;
    function IndexOf(const Path: string): integer;
    function Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
    function NameTaken(const FileName: string): boolean;
    procedure NextName;
    procedure ReadText(Index: integer);
    procedure Settle(const FileName: string; Write: boolean);
  public
    // Owner is the file listing the sources, and Folder where it is saved to.
    // OwnersSet is the measurement file it names itself, by its path here, or ''.
    // A nil Filter keeps them all with it.
    constructor Create(Sources: TPatternSourceList; const OwnersSet, Owner, Folder: string; Filter: TKeepFilter = nil);
    // The next name to look for in the folder, and the text that is to be
    // there. False once there is none, or the user declined.
    function NextLook(out FileName, Text: string): boolean;
    procedure Found(State: TKeepState);
    // Asks about the files to write that were not asked about. False when
    // the user does not want them there, so it cannot be saved.
    function AskToSave: boolean;
    // Whether every file is in its place already, so nothing is asked
    function Settled: boolean;
    // For the document's TextFor: the files that move or change, and where each is in Folder
    procedure GetMoves(const Folder: string; out FromFiles, ToFiles: TStringArray);
    // Measurement files first
    property Count: integer read GetCount;
    property Files[Index: integer]: TKeptFile read GetFile;
    property OnAsk: TKeepAskEvent read FOnAsk write FOnAsk;
  end;

implementation

uses
  Sloper.Core.JSON;

function IsRooted(const Path: string): boolean;
begin
  Result := (Path <> '') and ((Path[1] in ['/', '\']) or (ExtractFileDrive(Path) <> ''));
end;

constructor TKeepTogether.Create(Sources: TPatternSourceList; const OwnersSet, Owner, Folder: string; Filter: TKeepFilter);

  function InPlace(const Path: string): boolean;
  begin
    Result := SameFileName(ExtractFileDir(Path), ExcludeTrailingPathDelimiter(ExpandFileName(Folder)));
  end;

  // Its index, or -1 for one that is not to be kept with it
  function AddFile(const APath: string): integer;
  var
    Added: TKeptFile;
  begin
    if APath = '' then
      Exit(-1);
    Added := Default(TKeptFile);
    Added.Path := ExpandFileName(APath);
    Result := IndexOf(Added.Path);
    if (Result >= 0) or (Assigned(Filter) and not Filter(Added.Path)) then
      Exit;
    Added.OwnSet := -1;
    // One that is missing is named plainly too, to be put beside it later
    Added.Settled := InPlace(Added.Path) or not FileExists(Added.Path);
    Result := Length(FFiles);
    Insert(Added, FFiles, Result);
  end;

  // Those in the folder keep their names
  procedure NameFiles;
  var
    Index: integer;
  begin
    for Index := 0 to High(FFiles) do
      if InPlace(FFiles[Index].Path) then
      begin
        FFiles[Index].Name := ExtractFileName(FFiles[Index].Path);
        FFiles[Index].Stays := FFiles[Index].Settled;
      end;
    for Index := 0 to High(FFiles) do
      if FFiles[Index].Name = '' then
      begin
        FCurrent := Index;
        FTried := ExtractFileName(FFiles[Index].Path);
        FNumber := 1;
        if NameTaken(FTried) then
          NextName;
        FFiles[Index].Name := FTried;
      end;
    FCurrent := 0;
  end;

var
  Source: TPatternSource;
  Index, SetIndex: integer;
begin
  inherited Create;
  for Source in Sources do
    if Source.MeasurementFile <> '' then
      AddFile(ResolveSourcePath(Owner, Source.MeasurementFile))
    // One in place finds its set by the path it names already
    else if Assigned(Source.Pattern) and (IsRooted(Source.Pattern.MeasurementFile) or not InPlace(ExpandFileName(Source.PatternPath))) then
      AddFile(Source.MeasurementPath);
  AddFile(OwnersSet);
  for Source in Sources do
  begin
    Index := AddFile(ResolveSourcePath(Owner, Source.PatternFile));
    if (Index < 0) or (Source.MeasurementFile <> '') or (Source.MeasurementPath = '') then
      Continue;
    SetIndex := IndexOf(ExpandFileName(Source.MeasurementPath));
    FFiles[Index].OwnSet := SetIndex;
    // Its text has to change
    if (SetIndex >= 0) and FileExists(FFiles[Index].Path) and IsRooted(Source.Pattern.MeasurementFile) then
      FFiles[Index].Settled := False;
  end;
  NameFiles;
end;

function TKeepTogether.GetCount: integer;
begin
  Result := Length(FFiles);
end;

function TKeepTogether.GetFile(Index: integer): TKeptFile;
begin
  Result := FFiles[Index];
end;

function TKeepTogether.IndexOf(const Path: string): integer;
begin
  Result := High(FFiles);
  while (Result >= 0) and not SameFileName(FFiles[Result].Path, Path) do
    Dec(Result);
end;

function TKeepTogether.Ask(Question: TKeepQuestion; const Names: TStringArray): boolean;
begin
  Result := Assigned(FOnAsk) and FOnAsk(Question, Names);
end;

// By another file than the current one. A host or a disk may not tell case apart.
function TKeepTogether.NameTaken(const FileName: string): boolean;
var
  Index: integer;
begin
  for Index := 0 to High(FFiles) do
    if (Index <> FCurrent) and SameText(FFiles[Index].Name, FileName) then
      Exit(True);
  Result := False;
end;

procedure TKeepTogether.NextName;
begin
  repeat
    Inc(FNumber);
    FTried := NumberedFileName(ExtractFileName(FFiles[FCurrent].Path), FNumber);
  until not NameTaken(FTried);
end;

// The sets have their names by now, which a pattern's text has to use
procedure TKeepTogether.ReadText(Index: integer);
var
  Reason: string;
begin
  // Gone since: recorded, as one missing from the start
  if not ReadTextFile(FFiles[Index].Path, FFiles[Index].Text, Reason) then
  begin
    FFiles[Index].Settled := True;
    Exit;
  end;
  if FFiles[Index].OwnSet >= 0 then
    NameSetInPattern(FFiles[Index].Text, FFiles[FFiles[Index].OwnSet].Name);
end;

function TKeepTogether.NextLook(out FileName, Text: string): boolean;
begin
  FileName := '';
  Text := '';
  while not FDeclined and (FCurrent <= High(FFiles)) do
  begin
    if not FFiles[FCurrent].Settled and not FRenaming then
    begin
      ReadText(FCurrent);
      FTried := FFiles[FCurrent].Name;
      FNumber := 1;
    end;
    if not FFiles[FCurrent].Settled then
    begin
      FileName := FTried;
      Text := FFiles[FCurrent].Text;
      Exit(True);
    end;
    Inc(FCurrent);
  end;
  Result := False;
end;

procedure TKeepTogether.Settle(const FileName: string; Write: boolean);
begin
  FFiles[FCurrent].Name := FileName;
  FFiles[FCurrent].Write := Write;
  FFiles[FCurrent].Agreed := FRenaming;
  FFiles[FCurrent].Settled := True;
  FRenaming := False;
end;

procedure TKeepTogether.Found(State: TKeepState);
begin
  case State of
    ksSameText: Settle(FTried, False);
    ksFree:
      if not FRenaming or Ask(kqSaveAs, [FFiles[FCurrent].Name, FTried]) then
        Settle(FTried, True)
      else
        FDeclined := True;
    ksOtherText:
      if not FRenaming and Ask(kqUseOther, [FTried]) then
        Settle(FTried, False)
      else
      begin
        FRenaming := True;
        NextName;
      end;
  end;
end;

function TKeepTogether.AskToSave: boolean;
var
  Kept: TKeptFile;
  Names: TStringArray;
begin
  Names := nil;
  for Kept in FFiles do
    if Kept.Write and not Kept.Agreed then
      Insert(Kept.Name, Names, Length(Names));
  if not FDeclined and (Length(Names) > 0) then
    FDeclined := not Ask(kqSaveCopies, Names);
  Result := not FDeclined;
end;

function TKeepTogether.Settled: boolean;
var
  Kept: TKeptFile;
begin
  for Kept in FFiles do
    if not Kept.Settled then
      Exit(False);
  Result := True;
end;

procedure TKeepTogether.GetMoves(const Folder: string; out FromFiles, ToFiles: TStringArray);
var
  Kept: TKeptFile;
begin
  FromFiles := nil;
  ToFiles := nil;
  for Kept in FFiles do
    if not Kept.Stays then
    begin
      Insert(Kept.Path, FromFiles, Length(FromFiles));
      Insert(ConcatPaths([Folder, Kept.Name]), ToFiles, Length(ToFiles));
    end;
end;

end.
