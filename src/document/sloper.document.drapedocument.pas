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

// The drape file being edited in the drape app, with undo. As the publish
// app's layout document, a change records the file's text before it and undo
// loads it back, so the sources are read again and items are held by index
// only between changes. No LCL dependency.
unit Sloper.Document.DrapeDocument;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Core.TextHistory, Sloper.Core.DrapeFile, Sloper.Core.PatternSources;

type
  TDrapeDocument = class
  private
    FDrape: TDrape;
    FHistory: TTextHistory;
    FSavedText: string;
    FFileText: string;
    FReplacesOther: boolean;
    FChangeOpen: boolean;
    FGeneration: integer;
    FBefore, FDescription: string;
    // The files' stamps last time CheckSources saw them differ
    FPendingStamps: string;
    // The move MovedText is to make
    FMoveTo: string;
    FMoveFrom, FMoveFiles: TStringArray;
    FOnChange: TNotifyEvent;
    FLastRefusal: string;
    FOnRefused: TNotifyEvent;
    function GetModified: boolean;
    function GetCanUndo: boolean;
    function GetCanRedo: boolean;
    function GetUndoDescription: string;
    procedure Restore(const Text: string);
    procedure Changed;
    function MovedText(const Text: string): string;
    // Puts Text, as of FileName, in the document, with its sources from disk.
    // On failure the open one is unchanged. Changed is not called.
    function LoadAt(const FileName, Text: string; out ErrorMessage: string): boolean;
  public
    constructor Create;
    destructor Destroy; override;
    // Replaces the file with one for this pattern, every piece placed by a guess
    procedure NewForPattern(const PatternFile: string);
    // An empty file, with no name, as the app starts
    procedure NewEmpty;
    function Open(const FileName: string; out ErrorMessage: string): boolean;
    // Work that was not saved, as a backup kept it: opens Text as the drape of
    // FileName, which is not read, or as one with no file for ''. It counts as
    // not saved from the first notification on. On failure the open drape is
    // unchanged.
    function OpenUnsaved(const FileName, Text: string; AReplacesOther: boolean; out ErrorMessage: string): boolean;
    // In another folder, the paths its files are recorded by lead from there
    function Save(const FileName: string; out ErrorMessage: string): boolean;
    // The text to save it as in FileName, where each of FromFiles, which it
    // uses, is the one of ToFiles at the same index. The drape stays as it is.
    function TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string;
    // It was saved as Text, from TextFor with the same files. A change made
    // since is not saved yet.
    procedure SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray);
    // Reads the pattern files and the body's measurements again; not an undo step
    procedure Reload;
    // Call regularly: reads the sources again once a saved file has stopped
    // changing, and returns the names of the patterns read, '' when none
    function CheckSources: string;
    procedure ForgetRefusal;
    procedure BeginChange(const Description: string);
    // A step that matches the last one's non-empty key, within a second, joins it
    // False when nothing changed, or when the change is refused and taken
    // back because the file would be over a limit (LastRefusal says why)
    function EndChange(const MergeKey: string = ''): boolean;
    procedure CancelChange;
    // Redraws without recording anything, during a drag
    procedure LiveUpdate;
    procedure Undo;
    procedure Redo;
    property Drape: TDrape read FDrape;
    property Modified: boolean read GetModified;
    property CanUndo: boolean read GetCanUndo;
    property CanRedo: boolean read GetCanRedo;
    property UndoDescription: string read GetUndoDescription;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    // Why the last change was refused, '' when it was not; an API call clears
    // it with ForgetRefusal first, to tell whether its own change was
    property LastRefusal: string read FLastRefusal;
    // A change refused, for the window to show LastRefusal
    property OnRefused: TNotifyEvent read FOnRefused write FOnRefused;
    // A change is open, as during a drag
    property ChangeOpen: boolean read FChangeOpen;
    // The file's contents as this document last read or wrote them; '' for a
    // drape not saved yet, or opened by OpenUnsaved and not saved since
    property FileText: string read FFileText;
    // As OpenUnsaved was told, until the next save, New or Open: the file has
    // other contents than the work was based on, so ask before a save there
    property ReplacesOther: boolean read FReplacesOther;
    // Counts the files it has held: New and Open add one, so what an
    // assistant learned about the one before is known to be stale
    property Generation: integer read FGeneration;
  end;

implementation

uses
  Sloper.Core.FileCheck, Sloper.Core.JSON, Sloper.Core.UserFiles;

constructor TDrapeDocument.Create;
begin
  FDrape := TDrape.Create;
  FHistory := TTextHistory.Create;
  FSavedText := FDrape.SaveToText;
end;

destructor TDrapeDocument.Destroy;
begin
  FreeAndNil(FHistory);
  FreeAndNil(FDrape);
  inherited Destroy;
end;

// Every change ends here, so zone placements follow the body and the gap
procedure TDrapeDocument.Changed;
begin
  FDrape.RefreshZones;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TDrapeDocument.NewForPattern(const PatternFile: string);
begin
  Inc(FGeneration);
  FDrape.Clear;
  FDrape.FileName := ChangeFileExt(PatternFile, DRAPE_EXTENSION);
  FDrape.Name := ChangeFileExt(ExtractFileName(PatternFile), '');
  FDrape.AddSource(ExtractFileName(PatternFile), '', '');
  FDrape.LoadSources;
  FDrape.GuessPlacements;
  FHistory.Clear;
  FFileText := '';
  FReplacesOther := False;
  // Not saved yet, so closing it asks
  FSavedText := '';
  Changed;
end;

procedure TDrapeDocument.NewEmpty;
begin
  Inc(FGeneration);
  FDrape.Clear;
  FDrape.FileName := '';
  FHistory.Clear;
  FFileText := '';
  FReplacesOther := False;
  FSavedText := FDrape.SaveToText;
  Changed;
end;

function TDrapeDocument.Open(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Result := ReadTextFile(FileName, Text, ErrorMessage) and LoadAt(FileName, Text, ErrorMessage);
  if not Result then
    Exit;
  FFileText := Text;
  FSavedText := FDrape.SaveToText;
  Changed;
end;

function TDrapeDocument.OpenUnsaved(const FileName, Text: string; AReplacesOther: boolean; out ErrorMessage: string): boolean;
begin
  Result := LoadAt(FileName, Text, ErrorMessage);
  if not Result then
    Exit;
  FReplacesOther := AReplacesOther;
  FSavedText := '';
  Changed;
end;

function TDrapeDocument.LoadAt(const FileName, Text: string; out ErrorMessage: string): boolean;
var
  Checked: TDrape;
begin
  // One that cannot be read would leave nothing of the open one
  Checked := TDrape.Create;
  try
    Result := Checked.LoadFromText(Text, ErrorMessage);
  finally
    FreeAndNil(Checked);
  end;
  if not Result then
    Exit;
  Inc(FGeneration);
  Result := FDrape.LoadFromText(Text, ErrorMessage);
  FDrape.FileName := FileName;
  FDrape.LoadSources;
  FHistory.Clear;
  FFileText := '';
  FReplacesOther := False;
end;

function TDrapeDocument.Save(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Text := TextFor(FileName, nil, nil);
  Result := WriteUserFile(FileName, Text, ErrorMessage);
  if Result then
    SavedAs(FileName, Text, nil, nil);
end;

// Text, one of the drape or of a step before it, as saved where FMoveTo says
function TDrapeDocument.MovedText(const Text: string): string;
var
  Moved: TDrape;
  Reason: string;
begin
  Result := Text;
  Moved := TDrape.Create;
  try
    if not Moved.LoadFromText(Text, Reason) then
      Exit;
    Moved.FileName := FDrape.FileName;
    Moved.MoveTo(FMoveTo, FMoveFrom, FMoveFiles);
    Result := Moved.SaveToText;
  finally
    FreeAndNil(Moved);
  end;
end;

function TDrapeDocument.TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string;
begin
  FMoveTo := FileName;
  FMoveFrom := FromFiles;
  FMoveFiles := ToFiles;
  Result := MovedText(FDrape.SaveToText);
end;

procedure TDrapeDocument.SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray);
var
  Moves: boolean;
begin
  Moves := (Length(FromFiles) > 0) or (FDrape.FileName = '') or not
    SameFileName(ExtractFileDir(ExpandFileName(FDrape.FileName)), ExtractFileDir(ExpandFileName(FileName)));
  if Moves then
  begin
    FMoveTo := FileName;
    FMoveFrom := FromFiles;
    FMoveFiles := ToFiles;
    FHistory.ChangeAll(@MovedText);
    if FChangeOpen then
      FBefore := MovedText(FBefore);
    FDrape.MoveTo(FileName, FromFiles, ToFiles);
    FDrape.LoadSources;
  end
  else
    FDrape.FileName := FileName;
  FFileText := Text;
  FReplacesOther := False;
  FSavedText := Text;
  FHistory.EndMerging;
  Changed;
end;

procedure TDrapeDocument.Reload;
begin
  FDrape.LoadSources;
  Changed;
end;

// A file seen changing may still be being written, so it has to read the same
// on two checks running before it is loaded
function TDrapeDocument.CheckSources: string;
var
  Source: TPatternSource;
  Stamps: string;
begin
  Result := '';
  Stamps := '';
  for Source in FDrape.Sources do
  begin
    Stamps := Stamps + Source.CurrentStamp + ';';
    if Source.CurrentStamp <> Source.LoadedStamp then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + ExtractFileName(Source.PatternPath);
    end;
  end;
  if Result = '' then
  begin
    FPendingStamps := '';
    Exit;
  end;
  if Stamps <> FPendingStamps then
  begin
    FPendingStamps := Stamps;
    Exit('');
  end;
  FPendingStamps := '';
  Reload;
end;

function TDrapeDocument.GetModified: boolean;
begin
  Result := FDrape.SaveToText <> FSavedText;
end;

function TDrapeDocument.GetCanUndo: boolean;
begin
  Result := FHistory.CanUndo;
end;

function TDrapeDocument.GetCanRedo: boolean;
begin
  Result := FHistory.CanRedo;
end;

function TDrapeDocument.GetUndoDescription: string;
begin
  Result := FHistory.UndoDescription;
end;

procedure TDrapeDocument.ForgetRefusal;
begin
  FLastRefusal := '';
end;

procedure TDrapeDocument.BeginChange(const Description: string);
begin
  FLastRefusal := '';
  FBefore := FDrape.SaveToText;
  FDescription := Description;
  FChangeOpen := True;
end;

function TDrapeDocument.EndChange(const MergeKey: string): boolean;
var
  After: string;
begin
  Result := False;
  if not FChangeOpen then
    Exit;
  FChangeOpen := False;
  After := FDrape.SaveToText;
  if After = FBefore then
    Exit;
  // A file the loader would refuse is never kept, so undo, redo and saving
  // always give one that opens
  if not CheckFileTextLimits(After, DRAPE_FORMAT, FLastRefusal) then
  begin
    Restore(FBefore);
    if Assigned(FOnRefused) then
      FOnRefused(Self);
    Exit;
  end;
  FHistory.Add(FBefore, FDescription, MergeKey);
  Changed;
  Result := True;
end;

procedure TDrapeDocument.CancelChange;
begin
  if not FChangeOpen then
    Exit;
  FChangeOpen := False;
  Restore(FBefore);
end;

procedure TDrapeDocument.LiveUpdate;
begin
  Changed;
end;

// Keeps the file name, which the text does not hold
procedure TDrapeDocument.Restore(const Text: string);
var
  Reason: string;
begin
  if FDrape.LoadFromText(Text, Reason) then
    FDrape.LoadSources;
  Changed;
end;

procedure TDrapeDocument.Undo;
begin
  if CanUndo then
    Restore(FHistory.Undo(FDrape.SaveToText));
end;

procedure TDrapeDocument.Redo;
begin
  if CanRedo then
    Restore(FHistory.Redo(FDrape.SaveToText));
end;

end.
