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

// The layout being edited in the publish app, with undo. A change records the
// layout's saved text before it, as TPatternDocument does, and undo loads it
// back, so the sources are read again and placements are held by index only
// between changes.
unit Sloper.Output.LayoutDocument;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Core.TextHistory, Sloper.Output.Layout, Sloper.Core.PatternSources;

type
  // What a layout's output takes from its material
  TMaterialValue = (mvWidth, mvLength, mvAllowTurns);
  TMaterialValues = set of TMaterialValue;

  TLayoutDocument = class
  private
    FLayout: TLayout;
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
    function ApplyOutput(const Output: TLayoutOutput; Given: TMaterialValues; const Description, MergeKey: string;
      out Reason: string): boolean;
  public
    constructor Create;
    destructor Destroy; override;
    // Replaces the layout with one for this pattern, every piece placed. The
    // pattern is read from SourceFiles when it has been given
    procedure NewForPattern(const PatternFile: string);
    // Opens a layout file from disk, and its sources from disk too
    function Open(const FileName: string; out ErrorMessage: string): boolean;
    // Work that was not saved, as a backup kept it: opens Text as the layout of
    // FileName, which is not read, or as one with no file for ''. It counts as
    // not saved from the first notification on. On failure the open layout is
    // unchanged.
    function OpenUnsaved(const FileName, Text: string; AReplacesOther: boolean; out ErrorMessage: string): boolean;
    // Opens a layout from its file's text, with no file name, reading its
    // sources from SourceFiles, as the browser does. A source whose file is
    // missing gets a problem naming it (MissingFile); once SourceFiles has
    // it, Reload reads it.
    function OpenText(const Text: string; out ErrorMessage: string): boolean;
    // In another folder, the paths its sources are recorded by lead from there
    function Save(const FileName: string; out ErrorMessage: string): boolean;
    // The layout's text for FileName, with each of FromFiles its sources read
    // recorded as the one of ToFiles at the same index. The layout is not
    // changed, so a save that fails leaves nothing to put back.
    function TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string;
    // That text was written there: the layout is that file from now on, its
    // earlier steps too, and reads those files. Not an undo step. Changes
    // made since the text was taken leave it modified.
    procedure SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray);
    // The layout's text, as Save writes it, counted as saved: the browser
    // downloads it, so no file is written here
    function SaveText: string;
    // Counts Text as the layout saved, once the browser has written it; a
    // change made meanwhile leaves the layout modified
    procedure MarkSaved(const Text: string);
    // Counts the layout as not saved, as work in progress opened again is;
    // not an undo step
    procedure MarkUnsaved;
    // Reads the pattern files again; not an undo step
    procedure Reload;
    // Records files given at other paths, as TPatternSources.MoveFiles, and
    // reads the sources again. Not an undo step: the layout is not changed,
    // only where it finds its files.
    procedure MoveSourceFiles(const FromPaths, ToPaths: array of string);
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
    // The edits the publish window and the web page both make to one placed
    // piece, by its placement index, each one undo step
    procedure TurnPiece(Index: integer);
    procedure FlipPiece(Index: integer);
    // Back to the tray
    procedure UnplacePiece(Index: integer);
    // Places one copy from the tray in the rows below the others; False, and
    // nothing changed, when its piece cannot be placed
    function PlaceCopy(const Item: TUnplacedCopy): boolean;
    // The Output tab's settings, one undo step, which changes within a
    // second of each other join, as a run of spin clicks. Pages left out are
    // forgotten once the page grid moves, and a new material or kind takes
    // its material's size. False with the reason, nothing changed, when the
    // paper or sheet leaves nothing to print on.
    function ChangeOutput(const Output: TLayoutOutput; out Reason: string): boolean;
    // The same as an undo step of its own with this description. The Given
    // values stay as they are in Output, whatever size its material has.
    function ChangeOutputStep(const Output: TLayoutOutput; Given: TMaterialValues; const Description: string;
      out Reason: string): boolean;
    // Leaves the page with this caption out of the print, or puts it back
    procedure TogglePage(const Caption: string);
    // The Patterns tab's edits, each one undo step. Paths are as the layout
    // stores them (TLayout.StoredPath). AddPattern returns how many copies
    // it put in the tray.
    function AddPattern(const Path: string): integer;
    procedure RemovePattern(Source: TPatternSource);
    // The measurement file to use, '' for the one the pattern names; the
    // size goes back to the file's first, and a nest to one size, as sizes
    // belong to their file
    procedure SetMeasurements(Source: TPatternSource; const MeasurementFile: string);
    // The size to draw at; a nest's main size, which joins it when it is not
    // one of its sizes
    procedure SetSize(Source: TPatternSource; const Size: string);
    // As TPatternSource.ChooseSizes: a nest of two sizes or more, else one size
    procedure SetSizes(Source: TPatternSource; const Sizes: array of string);
    // The Notes tab's edits, each one undo step. A new note goes at the left,
    // below the pieces; its index.
    function AddNote: integer;
    // Changes within a second to the same note join one step, as typing
    procedure ChangeNote(Index: integer; const Note: TSheetNote);
    procedure DeleteNote(Index: integer);
    // The Info tab's information block, one undo step
    procedure ChangeTitle(const Title: TTitleBlock);
    // The files' contents sources are read from, from now on, in place of
    // disk; undo and Reload read them again
    function SourceFiles: TSourceFiles;
    property Layout: TLayout read FLayout;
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
    // layout not saved yet, or opened by OpenUnsaved and not saved since
    property FileText: string read FFileText;
    // As OpenUnsaved was told, until the next save, New or Open: the file has
    // other contents than the work was based on, so ask before a save there
    property ReplacesOther: boolean read FReplacesOther;
    // Counts the files it has held: New and Open add one, so what an
    // assistant learned about the one before is known to be stale
    property Generation: integer read FGeneration;
  end;

resourcestring
  rsLayoutTurnPiece = 'Turn piece';
  rsLayoutFlipPiece = 'Flip piece';
  rsLayoutUnplacePiece = 'Unplace piece';
  rsLayoutPlaceOne = 'Place piece';
  rsLayoutChangePaper = 'Change paper';
  rsLayoutAddPattern = 'Add pattern';
  rsLayoutAddNote = 'Add note';
  rsLayoutChangeTitleBlock = 'Change title block';
  rsLayoutNewNote = 'New note';
  rsLayoutChangeNote = 'Change note';
  rsLayoutDeleteNote = 'Delete note';
  rsLayoutRemovePattern = 'Remove pattern';
  rsLayoutChangeMeasurements = 'Change measurements';
  rsLayoutChangeSize = 'Change size';
  rsLayoutChangeSizes = 'Change sizes';
  rsLayoutTogglePage = 'Leave page out';
  rsLayoutCannotPlace = 'This piece has a problem in the pattern, so it cannot be placed yet';

implementation

uses
  Math, Sloper.Core.JSON, Sloper.Core.UserFiles, Sloper.Output.Tiling, Sloper.Core.FileCheck;

const
  // A new note's text size, in points, and its gap below the pieces, in mm
  NEW_NOTE_SIZE = 12;
  NEW_NOTE_GAP = 10;

constructor TLayoutDocument.Create;
begin
  FLayout := TLayout.Create;
  FHistory := TTextHistory.Create;
  FSavedText := FLayout.SaveToText;
end;

destructor TLayoutDocument.Destroy;
begin
  FreeAndNil(FHistory);
  FreeAndNil(FLayout);
  inherited Destroy;
end;

procedure TLayoutDocument.Changed;
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

function TLayoutDocument.SourceFiles: TSourceFiles;
begin
  Result := FLayout.UseSourceFiles;
end;

procedure TLayoutDocument.NewForPattern(const PatternFile: string);
begin
  Inc(FGeneration);
  FLayout.Clear;
  FLayout.FileName := ChangeFileExt(PatternFile, LAYOUT_EXTENSION);
  FLayout.Name := ChangeFileExt(ExtractFileName(PatternFile), '');
  FLayout.AddSource(ExtractFileName(PatternFile), '', '');
  FLayout.LoadSources;
  FLayout.PlaceNewPieces;
  FLayout.UseDefaultTitle;
  FHistory.Clear;
  FFileText := '';
  FReplacesOther := False;
  // Not saved yet, so closing it asks
  FSavedText := '';
  Changed;
end;

function TLayoutDocument.Open(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Result := ReadTextFile(FileName, Text, ErrorMessage) and LoadAt(FileName, Text, ErrorMessage);
  if not Result then
    Exit;
  FFileText := Text;
  FSavedText := FLayout.SaveToText;
  Changed;
end;

function TLayoutDocument.OpenUnsaved(const FileName, Text: string; AReplacesOther: boolean; out ErrorMessage: string): boolean;
begin
  Result := LoadAt(FileName, Text, ErrorMessage);
  if not Result then
    Exit;
  FReplacesOther := AReplacesOther;
  FSavedText := '';
  Changed;
end;

function TLayoutDocument.LoadAt(const FileName, Text: string; out ErrorMessage: string): boolean;
var
  Checked: TLayout;
begin
  // One that cannot be read would leave nothing of the open one
  Checked := TLayout.Create;
  try
    Result := Checked.LoadFromText(Text, ErrorMessage);
  finally
    FreeAndNil(Checked);
  end;
  if not Result then
    Exit;
  Inc(FGeneration);
  FLayout.ReadSourcesFromDisk;
  Result := FLayout.LoadFromText(Text, ErrorMessage);
  FLayout.FileName := FileName;
  FLayout.LoadSources;
  FHistory.Clear;
  FFileText := '';
  FReplacesOther := False;
end;

function TLayoutDocument.OpenText(const Text: string; out ErrorMessage: string): boolean;
begin
  Inc(FGeneration);
  FLayout.UseSourceFiles;
  FLayout.FileName := '';
  Result := FLayout.LoadFromText(Text, ErrorMessage);
  if not Result then
    Exit;
  FLayout.LoadSources;
  FHistory.Clear;
  FFileText := '';
  FReplacesOther := False;
  FSavedText := FLayout.SaveToText;
  Changed;
end;

function TLayoutDocument.Save(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Text := TextFor(FileName, nil, nil);
  Result := WriteUserFile(FileName, Text, ErrorMessage);
  if Result then
    SavedAs(FileName, Text, nil, nil);
end;

// Text, a layout beside FLayout.FileName, with the move made
function TLayoutDocument.MovedText(const Text: string): string;
var
  Moved: TLayout;
  Reason: string;
begin
  Result := Text;
  Moved := TLayout.Create;
  try
    if not Moved.LoadFromText(Text, Reason) then
      Exit;
    Moved.FileName := FLayout.FileName;
    Moved.MoveTo(FMoveTo, FMoveFrom, FMoveFiles);
    Result := Moved.SaveToText;
  finally
    FreeAndNil(Moved);
  end;
end;

function TLayoutDocument.TextFor(const FileName: string; const FromFiles, ToFiles: TStringArray): string;
begin
  FMoveTo := FileName;
  FMoveFrom := FromFiles;
  FMoveFiles := ToFiles;
  Result := MovedText(FLayout.SaveToText);
end;

procedure TLayoutDocument.SavedAs(const FileName, Text: string; const FromFiles, ToFiles: TStringArray);
var
  Moves: boolean;
begin
  Moves := (Length(FromFiles) > 0) or (FLayout.FileName = '') or not
    SameFileName(ExtractFileDir(ExpandFileName(FLayout.FileName)), ExtractFileDir(ExpandFileName(FileName)));
  if Moves then
  begin
    FMoveTo := FileName;
    FMoveFrom := FromFiles;
    FMoveFiles := ToFiles;
    FHistory.ChangeAll(@MovedText);
    if FChangeOpen then
      FBefore := MovedText(FBefore);
    FLayout.MoveTo(FileName, FromFiles, ToFiles);
    FLayout.LoadSources;
  end
  else
    FLayout.FileName := FileName;
  FFileText := Text;
  FReplacesOther := False;
  MarkSaved(Text);
end;

function TLayoutDocument.SaveText: string;
begin
  Result := FLayout.SaveToText;
  MarkSaved(Result);
end;

procedure TLayoutDocument.MarkUnsaved;
begin
  FSavedText := '';
  Changed;
end;

procedure TLayoutDocument.MarkSaved(const Text: string);
begin
  FSavedText := Text;
  FHistory.EndMerging;
  Changed;
end;

procedure TLayoutDocument.Reload;
begin
  FLayout.LoadSources;
  Changed;
end;

procedure TLayoutDocument.MoveSourceFiles(const FromPaths, ToPaths: array of string);
begin
  FLayout.MoveSourceFiles(FromPaths, ToPaths);
  FLayout.LoadSources;
  Changed;
end;

// A file seen changing may still be being written, so it has to read the same
// on two checks running before it is loaded
function TLayoutDocument.CheckSources: string;
var
  Source: TPatternSource;
  Stamps: string;
begin
  Result := '';
  Stamps := '';
  for Source in FLayout.Sources do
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

function TLayoutDocument.GetModified: boolean;
begin
  Result := FLayout.SaveToText <> FSavedText;
end;

function TLayoutDocument.GetCanUndo: boolean;
begin
  Result := FHistory.CanUndo;
end;

function TLayoutDocument.GetCanRedo: boolean;
begin
  Result := FHistory.CanRedo;
end;

function TLayoutDocument.GetUndoDescription: string;
begin
  Result := FHistory.UndoDescription;
end;

procedure TLayoutDocument.ForgetRefusal;
begin
  FLastRefusal := '';
end;

procedure TLayoutDocument.BeginChange(const Description: string);
begin
  FLastRefusal := '';
  FBefore := FLayout.SaveToText;
  FDescription := Description;
  FChangeOpen := True;
end;

function TLayoutDocument.EndChange(const MergeKey: string): boolean;
var
  After: string;
begin
  Result := False;
  if not FChangeOpen then
    Exit;
  FChangeOpen := False;
  After := FLayout.SaveToText;
  if After = FBefore then
    Exit;
  // A file the loader would refuse is never kept, so undo, redo and saving
  // always give one that opens
  if not CheckFileTextLimits(After, LAYOUT_FORMAT, FLastRefusal) then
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

procedure TLayoutDocument.CancelChange;
begin
  if not FChangeOpen then
    Exit;
  FChangeOpen := False;
  Restore(FBefore);
end;

procedure TLayoutDocument.LiveUpdate;
begin
  Changed;
end;

// Keeps the file name, which the text does not hold
procedure TLayoutDocument.Restore(const Text: string);
var
  Reason: string;
begin
  if FLayout.LoadFromText(Text, Reason) then
    FLayout.LoadSources;
  Changed;
end;

procedure TLayoutDocument.Undo;
begin
  if CanUndo then
    Restore(FHistory.Undo(FLayout.SaveToText));
end;

procedure TLayoutDocument.Redo;
begin
  if CanRedo then
    Restore(FHistory.Redo(FLayout.SaveToText));
end;

procedure TLayoutDocument.TurnPiece(Index: integer);
begin
  if (Index < 0) or (Index > High(FLayout.Placements)) then
    Exit;
  BeginChange(rsLayoutTurnPiece);
  FLayout.Placements[Index].Rotation := (FLayout.Placements[Index].Rotation + 90) mod 360;
  EndChange;
end;

procedure TLayoutDocument.FlipPiece(Index: integer);
begin
  if (Index < 0) or (Index > High(FLayout.Placements)) then
    Exit;
  BeginChange(rsLayoutFlipPiece);
  FLayout.Placements[Index].Flipped := not FLayout.Placements[Index].Flipped;
  EndChange;
end;

procedure TLayoutDocument.UnplacePiece(Index: integer);
begin
  if (Index < 0) or (Index > High(FLayout.Placements)) then
    Exit;
  BeginChange(rsLayoutUnplacePiece);
  FLayout.RemovePlacement(Index);
  EndChange;
end;

function TLayoutDocument.ChangeOutput(const Output: TLayoutOutput; out Reason: string): boolean;
begin
  Result := ApplyOutput(Output, [], rsLayoutChangePaper, 'paper', Reason);
end;

function TLayoutDocument.ChangeOutputStep(const Output: TLayoutOutput; Given: TMaterialValues; const Description: string;
  out Reason: string): boolean;
begin
  Result := ApplyOutput(Output, Given, Description, '', Reason);
end;

function TLayoutDocument.ApplyOutput(const Output: TLayoutOutput; Given: TMaterialValues; const Description, MergeKey: string;
  out Reason: string): boolean;
var
  Wanted, Before: TLayoutOutput;
begin
  Reason := '';
  Wanted := Output;
  Before := FLayout.Output;
  // Page names mean other sheets once the grid moves
  if (Wanted.Paper <> Before.Paper) or (Wanted.Tiles.PaperWidth <> Before.Tiles.PaperWidth) or
    (Wanted.Tiles.PaperHeight <> Before.Tiles.PaperHeight) or (Wanted.Tiles.Margin <> Before.Tiles.Margin) or
    (Wanted.Tiles.Overlap <> Before.Tiles.Overlap) or (Wanted.Kind <> Before.Kind) then
    Wanted.ExcludedPages := nil;
  if not TilesAreUsable(Wanted.Tiles) or (Wanted.RollWidth <= 2 * Wanted.Tiles.Margin) or (Wanted.MaterialWidth <= 0) then
  begin
    Reason := rsLayoutNoPrintArea;
    Exit(False);
  end;
  BeginChange(Description);
  FLayout.Output := Wanted;
  // Choosing a material, or a material sheet, starts from that material's size
  if (Wanted.Material <> Before.Material) or (Wanted.Kind <> Before.Kind) then
    FLayout.TakeMaterialSize;
  if mvWidth in Given then
    FLayout.Output.MaterialWidth := Wanted.MaterialWidth;
  if mvLength in Given then
    FLayout.Output.MaterialLength := Wanted.MaterialLength;
  if mvAllowTurns in Given then
    FLayout.Output.AllowTurns := Wanted.AllowTurns;
  EndChange(MergeKey);
  Result := True;
end;

procedure TLayoutDocument.TogglePage(const Caption: string);
begin
  if Caption = '' then
    Exit;
  BeginChange(rsLayoutTogglePage);
  FLayout.TogglePage(Caption);
  EndChange;
end;

function TLayoutDocument.AddPattern(const Path: string): integer;
var
  Before: integer;
begin
  Before := Length(FLayout.Unplaced);
  BeginChange(rsLayoutAddPattern);
  FLayout.AddSource(Path, '', '');
  FLayout.LoadSources;
  EndChange;
  Result := Length(FLayout.Unplaced) - Before;
end;

procedure TLayoutDocument.RemovePattern(Source: TPatternSource);
begin
  BeginChange(rsLayoutRemovePattern);
  FLayout.RemoveSource(Source);
  EndChange;
end;

procedure TLayoutDocument.SetMeasurements(Source: TPatternSource; const MeasurementFile: string);
begin
  BeginChange(rsLayoutChangeMeasurements);
  Source.MeasurementFile := MeasurementFile;
  Source.Size := '';
  Source.Sizes := nil;
  FLayout.LoadSources;
  EndChange;
end;

procedure TLayoutDocument.SetSize(Source: TPatternSource; const Size: string);
begin
  BeginChange(rsLayoutChangeSize);
  Source.Size := Size;
  if (Size <> '') and (Length(Source.Sizes) > 1) then
    Source.ChooseSizes(Concat(Source.Sizes, [Size]));
  FLayout.LoadSources;
  EndChange;
end;

procedure TLayoutDocument.SetSizes(Source: TPatternSource; const Sizes: array of string);
begin
  // A source that failed to load shows other sizes than it has, so choosing
  // those mends it
  if (Source.LoadError = '') and Source.DrawnAt(Sizes) then
    Exit;
  BeginChange(rsLayoutChangeSizes);
  Source.ChooseSizes(Sizes);
  FLayout.LoadSources;
  EndChange;
end;

function TLayoutDocument.AddNote: integer;
var
  Lowest: double;
  Shape: TPlacedPiece;
begin
  Lowest := 0;
  for Shape in FLayout.PlacedPieces do
    Lowest := Max(Lowest, Shape.Bounds.MaxY + NEW_NOTE_GAP);
  BeginChange(rsLayoutAddNote);
  Result := FLayout.AddNote(rsLayoutNewNote, 0, Lowest, NEW_NOTE_SIZE);
  EndChange;
end;

procedure TLayoutDocument.ChangeNote(Index: integer; const Note: TSheetNote);
begin
  if (Index < 0) or (Index > High(FLayout.Notes)) then
    Exit;
  BeginChange(rsLayoutChangeNote);
  FLayout.Notes[Index] := Note;
  EndChange('note:' + IntToStr(Index));
end;

procedure TLayoutDocument.DeleteNote(Index: integer);
begin
  if (Index < 0) or (Index > High(FLayout.Notes)) then
    Exit;
  BeginChange(rsLayoutDeleteNote);
  FLayout.RemoveNote(Index);
  EndChange;
end;

procedure TLayoutDocument.ChangeTitle(const Title: TTitleBlock);
begin
  BeginChange(rsLayoutChangeTitleBlock);
  FLayout.Title := Title;
  EndChange;
end;

function TLayoutDocument.PlaceCopy(const Item: TUnplacedCopy): boolean;
begin
  Result := Item.CanPlace;
  if not Result then
    Exit;
  BeginChange(rsLayoutPlaceOne);
  FLayout.PlaceCopies([Item]);
  EndChange;
end;

end.
