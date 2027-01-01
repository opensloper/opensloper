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

// The open pattern: the model, its measurement set and file, undo and redo,
// and change notifications. Every user change goes through a change:

//   Document.BeginChange(rsAddPoint);
//   Document.Commit(Assigned(Document.Pattern.AddFreePoint('', X, Y)));

// A change records the pattern's saved text before and after, so undo and
// redo restore exactly the earlier definitions. Undo, redo and cancel load
// that text again, which replaces the pattern's objects with new ones (the
// IDs stay the same): hold objects by ID, not by reference, across changes.
// No LCL dependency.
unit Sloper.Document.PatternDocument;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Generics.Collections, Sloper.Core.Measurements, Sloper.Core.Pattern, Sloper.Core.Units, Sloper.Core.UserFiles;

type
  EDocumentError = class(Exception);

  TPatternDocument = class;

  // dcPattern: definitions or results changed. dcObjectsReplaced: the
  // pattern's objects are new instances (undo, redo, cancel, load).
  // dcMeasurements: another measurement set. dcHistory: what can be undone
  // or redone. dcFile: file name or modified flag. dcView: view state, such as
  // the zoom, outside undo.
  TDocumentChange = (dcPattern, dcObjectsReplaced, dcMeasurements, dcHistory, dcFile, dcView);
  TDocumentChanges = set of TDocumentChange;
  TDocumentListener = procedure(Document: TPatternDocument; Changes: TDocumentChanges) of object;
  TDocumentClock = function: TDateTime of object;
  // False leaves the file to the document. True with an ErrorMessage when the
  // edits could not be made; SetText is the file's new contents.
  TWriteMeasurementsEvent = function(const FileName, Size: string; const Edits: TMeasurementEditArray;
    out Changes: TMeasurementChangeArray; out SetText, ErrorMessage: string): boolean of object;

  TCommand = class
  private
    FDescription: string;
  public
    constructor Create(const ADescription: string);
    // Does the change again (redo)
    procedure Execute; virtual; abstract;
    procedure Undo; virtual; abstract;
    // Shown as "Undo <Description>"
    property Description: string read FDescription;
  end;

  // A change to the pattern's definitions, kept as its saved text before and after
  TPatternChange = class(TCommand)
  private
    FDocument: TPatternDocument;
    FBefore, FAfter: string;
    FMergeKey: string;
    FTime: TDateTime;
  public
    constructor Create(ADocument: TPatternDocument; const ADescription, ABefore, AAfter, AMergeKey: string;
      ATime: TDateTime);
    procedure Execute; override;
    procedure Undo; override;
  end;

  TCommandList = specialize TObjectList<TCommand>;

  // A locked object's definition when a change began
  TLockedDefinition = record
    Key: string;
    // As shown, for naming it after it is gone
    Name: string;
    Text: string;
  end;

  TPatternDocument = class
  private
    FPattern: TPattern;
    FMeasurements: TMeasurementSet;
    FMeasurementPath: string;
    FMeasurementError: string;
    // The set's file as it was read, and its text seen changing since
    FMeasurementText, FPendingMeasurementText: string;
    FMeasurementsChanged: boolean;
    // The set, or the pattern, came as text rather than from a file, so the
    // measurement path is only the pattern's reference and no file is read
    // or written for it
    FMeasurementsInMemory: boolean;
    FFileName: string;
    FFileText: string;
    FReplacesOther: boolean;
    FUndo, FRedo: TCommandList;
    FSavedCount: integer;
    FOnWriteMeasurements: TWriteMeasurementsEvent;
    FChangeOpen: boolean;
    FChangeDescription: string;
    FChangePrefix: string;
    FChangeBefore: string;
    FCheckLocks: boolean;
    FLockedBefore: array of TLockedDefinition;
    FChangeRefused: boolean;
    FGeneration: integer;
    FListeners: array of TDocumentListener;
    FClock: TDocumentClock;
    FUndoLimit: integer;
    FMergeSeconds: double;
    function GetModified: boolean;
    function GetMeasurementScale: double;
    function GetCanUndo: boolean;
    function GetCanRedo: boolean;
    function GetUndoDescription: string;
    function GetRedoDescription: string;
    function CurrentTime: TDateTime;
    procedure Notify(Changes: TDocumentChanges);
    procedure ClearHistory;
    procedure ClearRedo;
    procedure TrimUndo;
    procedure RequireNoChange;
    function MeasurementFileFor(const PatternFileName: string): string;
    function MeasurementPathOf(const Reference: string): string;
    // Before a first save: a set in memory under a bare file name is put
    // beside the pattern, as SaveToFile says. False when it cannot be written
    function PlaceMeasurementsBeside(const PatternFileName: string; out ErrorMessage: string): boolean;
    // Where that is, or '' when the set has a place already
    function PlaceBeside(const PatternFileName: string): string;
    procedure ApplySnapshot(const Text: string);
    // Text is the file as ASet was read from it, so a write since is still
    // seen; InMemory when it came as text, not read from APath
    procedure SetMeasurementSet(ASet: TMeasurementSet; const APath, AText: string; InMemory: boolean = False);
    // Makes ASet current, read from SetText, as UseMeasurements does
    procedure ReplaceMeasurements(ASet: TMeasurementSet; const APath, SetText: string; InMemory: boolean);
    // Opens Text as the pattern of FullName. ASetText is its set when that is
    // no file, else ''. Unsaved for work a backup kept.
    function LoadAt(const FullName, Text, ASetText: string; Unsaved: boolean; out ErrorMessage: string): boolean;
    procedure RecordLocked;
    function ChangedLocked: string;
  public
    constructor Create;
    destructor Destroy; override;

    // An empty pattern in AUnits, with no history and no file name. The
    // measurement set is kept.
    procedure NewPattern(AUnits: TMeasureUnit = muMillimetre);
    // On failure the open pattern is unchanged. The pattern's measurement
    // file is loaded too; if that fails the pattern still opens, without a
    // measurement set, and MeasurementError says why.
    function LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
    // Writes the pattern. A set held in memory under a bare file name, as a
    // tour's, goes beside the pattern on its first save: the file there is
    // used if there is one, as opening the pattern would, or the set is
    // written there. Either way the set is a file's from then on. Ask about
    // OtherSetBeside first, as the one there may have other values.
    function SaveToFile(const FileName: string; out ErrorMessage: string): boolean;
    // The file SaveToFile would use in place of a set held in memory, when it
    // holds another set; '' when there is none
    function OtherSetBeside(const PatternFileName: string): string;
    // The set's file under another name: Named with the first number that is
    // free, or whose file holds this set already
    function OwnSetName(const Named: string): string;
    // Whether the file holds the set as it is here, however it is laid out
    function HoldsSet(const SetFile: string): boolean;
    // A pattern file's contents, for the web, where files are not opened by
    // path: the pattern opens with no file name and no measurement set, its
    // MeasurementPath being the reference it stores, relative to its folder,
    // for whoever supplies the files to give with UseMeasurementsText. On
    // failure the open pattern is unchanged.
    function LoadFromText(const Text: string; out ErrorMessage: string): boolean;
    // The pattern file's contents, now counted as saved
    function SaveToText: string;
    // The same contents without counting them saved, as the web editor keeps
    // work in progress in the browser
    function SnapshotText: string;
    // Counts the current contents as saved once the caller has written them
    procedure MarkSaved;
    // The pattern file's contents with its set recorded as Reference, for a
    // file elsewhere; nothing is changed
    function TextWithMeasurements(const Reference: string): string;
    // Text, which the caller took from the pattern before, has been written
    // to FileName, now the pattern's file. ASetFile is the set's file from
    // now on, holding the set as it is here; '' keeps the one it has. Changes
    // made since Text was taken are left as not saved.
    procedure SavedAs(const AFileName, ASetFile, Text: string);
    // Counts the pattern as not saved, as after work in progress is restored
    procedure MarkUnsaved;
    // Work that was not saved, as a backup kept it: opens Text as the pattern
    // of FileName, which is not read and may be gone, or as one never saved
    // for ''. SetText is its measurement set when that was held only in
    // memory, and '' when it is a file. The pattern counts as not saved from
    // the first notification on. On failure the open pattern is unchanged.
    function OpenUnsaved(const FileName, Text, SetText: string; out ErrorMessage: string): boolean;
    // Makes the set in FileName current, or none for ''. Not an undo step,
    // but the pattern records it, so the document becomes modified. On
    // failure the current set is kept.
    function UseMeasurements(const FileName: string; out ErrorMessage: string): boolean;
    // As UseMeasurements, for another file of the set in use: the size stays
    function ReplaceMeasurementsFile(const FileName: string; out ErrorMessage: string): boolean;
    // The same with the set's file given as Text. Reference is where the
    // pattern records it, relative to the pattern's folder with "/"; '' keeps
    // the one it has. Nothing is read or written for it: ChangeMeasurements
    // changes MeasurementText, for whoever supplied it to save.
    function UseMeasurementsText(const Text, Reference: string; out ErrorMessage: string): boolean;
    // Records the set given as text at another place, as Reference above, once
    // whoever supplied it has put its file there; the size in use and any edits
    // waiting stay. A set the pattern names but was not given is recorded at
    // the new place too, as when the pattern is saved where it must name it
    // anew. False with no such set.
    function MoveMeasurementsText(const Reference: string): boolean;
    // A small edit to the current measurement file: it is re-read, this key
    // changed or added, and written, then the set is loaded again and the
    // pattern re-evaluated. A set given as text is changed in
    // MeasurementText instead. Not an undo step and does not modify the
    // pattern, since the set is not part of it. On failure nothing changes.
    // For an assistant, which sets one value after another.
    function ChangeMeasurement(const Key: string; Value: double; const Description: string;
      out Change: TMeasurementChange; out ErrorMessage: string): boolean;
    // Several such edits, with one write of the file; on failure none is made.
    // The Measurements tab's Save, unless Kind says otherwise.
    function ChangeMeasurements(const Edits: TMeasurementEditArray; out Changes: TMeasurementChangeArray;
      out ErrorMessage: string; Kind: TUserWrite = uwSave): boolean;
    // Whether the measurement file now differs from the set as it was read
    function MeasurementFileChanged: boolean;
    // Uses this size of a size table and re-evaluates; False when it is not in
    // the set. Not an undo step, and not saved: a set starts on its first size.
    function SelectMeasurementSize(const Size: string): boolean;
    // Multiplies every measurement the pattern reads by Factor, to try it a
    // size up or down, and re-evaluates. Not an undo step, not a modification
    // and not saved; New and Open go back to 1. False for a Factor not above 0.
    function SetMeasurementScale(Factor: double): boolean;
    // Call regularly: reads the set again and re-evaluates once a change made
    // elsewhere has stopped changing, keeping the size. True when it did.
    function CheckMeasurementFile: boolean;

    // A change: BeginChange, any number of edits to Pattern (with LiveUpdate
    // to show them, e.g. while dragging), then EndChange to record them as
    // one undo step, or CancelChange to put the pattern back. Changes do not
    // nest; beginning one while another is open raises EDocumentError.
    // An object locked when the change begins must come out of it as it
    // was, apart from being unlocked; CheckLocks False lets a change to the
    // whole pattern, such as converting its unit, rewrite locked objects too.
    procedure BeginChange(const Description: string; CheckLocks: boolean = True);
    // Records the change. One that changed a locked object is undone
    // instead, with Pattern.LastError naming the object and ChangeRefused
    // set. A change with the same non-empty MergeKey as the
    // last step, within MergeSeconds, joins that step (arrow-key nudges,
    // spin box steps); if they cancel out, the step goes. False when nothing
    // changed.
    function EndChange(const MergeKey: string = ''): boolean;
    procedure CancelChange;
    // Gives the open change another description, for a change begun before
    // its caller knew what it would be
    procedure RenameChange(const Description: string);
    // EndChange when Success, else CancelChange; for wrapping one edit:
    // Commit(Pattern.Rename(...))
    function Commit(Success: boolean; const MergeKey: string = ''): boolean;
    // Re-evaluates and notifies, without recording anything
    procedure LiveUpdate;
    // View state changed: part of no undo step and not a modification
    procedure ViewChanged;

    // False while a change is open or there is nothing to undo or redo
    function Undo: boolean;
    function Redo: boolean;

    procedure AddListener(Listener: TDocumentListener);
    procedure RemoveListener(Listener: TDocumentListener);

    property Pattern: TPattern read FPattern;
    // Put before every change's description while set, as "Tour: " while a
    // tour's Show me does what the user would
    property ChangePrefix: string read FChangePrefix write FChangePrefix;
    // nil when there is none
    property Measurements: TMeasurementSet read FMeasurements;
    // Full path of the measurement file; kept when loading it failed. For a
    // pattern from LoadFromText, the reference it stores.
    property MeasurementPath: string read FMeasurementPath;
    // The set, or the pattern, came as text, so no file is read or written for it
    property MeasurementsInMemory: boolean read FMeasurementsInMemory;
    // The measurement file's contents as last read, or as changed in memory
    property MeasurementText: string read FMeasurementText;
    // Why the pattern's measurement file could not be loaded, or ''
    property MeasurementError: string read FMeasurementError;
    property MeasurementScale: double read GetMeasurementScale;
    // Full path, or '' for a pattern not saved yet
    property FileName: string read FFileName;
    // The file's contents as this document last read or wrote them; '' for a
    // pattern not saved yet, or opened by OpenUnsaved and not saved since
    property FileText: string read FFileText;
    // Set by whoever opened work not saved, when its file has other contents
    // than it was based on, so a save there is to be asked about first. Goes
    // with the next save, New or Open.
    property ReplacesOther: boolean read FReplacesOther write FReplacesOther;
    property Modified: boolean read GetModified;
    // Writes edits to the measurement file in place of the document, for one
    // that is more than a file here
    property OnWriteMeasurements: TWriteMeasurementsEvent read FOnWriteMeasurements write FOnWriteMeasurements;
    property ChangeOpen: boolean read FChangeOpen;
    // Counts the patterns the document has held: New and Open add one, so a
    // client that learned IDs and names can tell they belong to another
    property Generation: integer read FGeneration;
    // The last change ended was undone because it changed a locked object
    property ChangeRefused: boolean read FChangeRefused;
    property CanUndo: boolean read GetCanUndo;
    property CanRedo: boolean read GetCanRedo;
    property UndoDescription: string read GetUndoDescription;
    property RedoDescription: string read GetRedoDescription;
    // Oldest steps are dropped beyond this many
    property UndoLimit: integer read FUndoLimit write FUndoLimit;
    property MergeSeconds: double read FMergeSeconds write FMergeSeconds;
    // For tests; nil means Now
    property Clock: TDocumentClock read FClock write FClock;
  end;

resourcestring
  rsDocumentChangeOpen = 'A change is already open';
  rsDocumentNoChange = 'No change is open';
  rsDocumentBadSnapshot = 'Could not restore the pattern: %s';
  rsDocumentNoMeasurements = 'There is no measurement file';

implementation

uses
  Sloper.Core.JSON, Sloper.Core.PatternFile, Sloper.Core.Draft, Sloper.Core.Evaluator, Sloper.Core.FileCheck,
  Sloper.Core.PatternSources;

const
  DEFAULT_UNDO_LIMIT = 500;
  // Changes with the same merge key this close together become one step
  DEFAULT_MERGE_SECONDS = 1.0;

  { TCommand }

constructor TCommand.Create(const ADescription: string);
begin
  FDescription := ADescription;
end;

{ TPatternChange }

constructor TPatternChange.Create(ADocument: TPatternDocument; const ADescription, ABefore, AAfter, AMergeKey: string;
  ATime: TDateTime);
begin
  inherited Create(ADescription);
  FDocument := ADocument;
  FBefore := ABefore;
  FAfter := AAfter;
  FMergeKey := AMergeKey;
  FTime := ATime;
end;

procedure TPatternChange.Execute;
begin
  FDocument.ApplySnapshot(FAfter);
end;

procedure TPatternChange.Undo;
begin
  FDocument.ApplySnapshot(FBefore);
end;

{ TPatternDocument }

constructor TPatternDocument.Create;
begin
  FPattern := TPattern.Create;
  FPattern.Identity := NewPatternIdentity;
  FUndo := TCommandList.Create;
  FRedo := TCommandList.Create;
  FUndoLimit := DEFAULT_UNDO_LIMIT;
  FMergeSeconds := DEFAULT_MERGE_SECONDS;
end;

destructor TPatternDocument.Destroy;
begin
  ClearHistory;
  FreeAndNil(FUndo);
  FreeAndNil(FRedo);
  // The pattern reads the measurement set, so it goes first
  FreeAndNil(FPattern);
  FreeAndNil(FMeasurements);
  inherited Destroy;
end;

function TPatternDocument.CurrentTime: TDateTime;
begin
  if Assigned(FClock) then
    Result := FClock()
  else
    Result := Now;
end;

procedure TPatternDocument.Notify(Changes: TDocumentChanges);
var
  Listeners: array of TDocumentListener;
  Listener: TDocumentListener;
begin
  // A copy, so a listener can remove itself
  Listeners := Copy(FListeners, 0, Length(FListeners));
  for Listener in Listeners do
    Listener(Self, Changes);
end;

procedure TPatternDocument.AddListener(Listener: TDocumentListener);
begin
  SetLength(FListeners, Length(FListeners) + 1);
  FListeners[High(FListeners)] := Listener;
end;

procedure TPatternDocument.RemoveListener(Listener: TDocumentListener);
var
  Index: integer;
begin
  for Index := 0 to High(FListeners) do
    if (TMethod(FListeners[Index]).Code = TMethod(Listener).Code) and
      (TMethod(FListeners[Index]).Data = TMethod(Listener).Data) then
    begin
      Delete(FListeners, Index, 1);
      Exit;
    end;
end;

function TPatternDocument.GetModified: boolean;
begin
  Result := (FUndo.Count <> FSavedCount) or FMeasurementsChanged;
end;

function TPatternDocument.GetCanUndo: boolean;
begin
  Result := not FChangeOpen and (FUndo.Count > 0);
end;

function TPatternDocument.GetCanRedo: boolean;
begin
  Result := not FChangeOpen and (FRedo.Count > 0);
end;

function TPatternDocument.GetUndoDescription: string;
begin
  if FUndo.Count = 0 then
    Result := ''
  else
    Result := FUndo.Last.Description;
end;

function TPatternDocument.GetRedoDescription: string;
begin
  if FRedo.Count = 0 then
    Result := ''
  else
    Result := FRedo.Last.Description;
end;

procedure TPatternDocument.ClearHistory;
begin
  FUndo.Clear;
  FRedo.Clear;
  FSavedCount := 0;
end;

procedure TPatternDocument.ClearRedo;
begin
  FRedo.Clear;
  // The saved state was on the discarded redo branch
  if FSavedCount > FUndo.Count then
    FSavedCount := -1;
end;

procedure TPatternDocument.TrimUndo;
begin
  while (FUndoLimit > 0) and (FUndo.Count > FUndoLimit) do
  begin
    FUndo.Delete(0);
    // FSavedCount counts steps; a save before the dropped step can no longer be reached
    if FSavedCount > 0 then
      Dec(FSavedCount)
    else
      FSavedCount := -1;
  end;
end;

procedure TPatternDocument.RequireNoChange;
begin
  if FChangeOpen then
    raise EDocumentError.Create(rsDocumentChangeOpen);
end;

// The measurement path as the pattern stores it: relative to the pattern's
// folder with "/" separators, or absolute, as this system writes it, while
// the pattern has no file
function TPatternDocument.MeasurementFileFor(const PatternFileName: string): string;
begin
  if (FMeasurementPath = '') or (PatternFileName = '') then
    Exit(FMeasurementPath);
  Result := ExtractRelativePath(IncludeTrailingPathDelimiter(ExtractFileDir(PatternFileName)), FMeasurementPath);
  if PathDelim <> '/' then
    Result := StringReplace(Result, PathDelim, '/', [rfReplaceAll]);
end;

// Loads a recorded state. The measurement set is the document's choice, not
// part of the history, so the restored pattern keeps the current one. The ID
// counter stays where it is, so an undone object's ID is never handed out again.
procedure TPatternDocument.ApplySnapshot(const Text: string);
var
  Err, ViewText: string;
  NextId: integer;
begin
  NextId := FPattern.NextId;
  ViewText := PatternViewToText(FPattern);
  if not LoadPatternFromText(FPattern, Text, Err) then
    raise EDocumentError.CreateFmt(rsDocumentBadSnapshot, [Err]);
  if NextId > FPattern.NextId then
    FPattern.NextId := NextId;
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  // The view is not part of the history, so it stays as it was
  RestorePatternView(FPattern, ViewText);
  FPattern.Evaluate;
end;

procedure TPatternDocument.SetMeasurementSet(ASet: TMeasurementSet; const APath, AText: string; InMemory: boolean);
begin
  FMeasurementsInMemory := InMemory;
  FPattern.Measurements := ASet;
  FreeAndNil(FMeasurements);
  FMeasurements := ASet;
  FMeasurementPath := APath;
  FPendingMeasurementText := '';
  FMeasurementText := AText;
end;

procedure TPatternDocument.NewPattern(AUnits: TMeasureUnit);
begin
  RequireNoChange;
  FPattern.Clear;
  FPattern.Identity := NewPatternIdentity;
  FPattern.Units := AUnits;
  FPattern.MeasurementScale := 1;
  ClearHistory;
  FFileName := '';
  FFileText := '';
  FReplacesOther := False;
  FMeasurementsChanged := False;
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  FPattern.Evaluate;
  Inc(FGeneration);
  Notify([dcPattern, dcObjectsReplaced, dcMeasurements, dcHistory, dcFile]);
end;

function TPatternDocument.LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  RequireNoChange;
  Result := ReadTextFile(FileName, Text, ErrorMessage) and LoadAt(ExpandFileName(FileName), Text, '', False, ErrorMessage);
end;

function TPatternDocument.LoadAt(const FullName, Text, ASetText: string; Unsaved: boolean; out ErrorMessage: string): boolean;
var
  Loaded: TPattern;
  SetPath, SetError, SetText: string;
  NewSet: TMeasurementSet;
  InMemory: boolean;
begin
  RequireNoChange;
  NewSet := nil;
  SetText := ASetText;
  InMemory := ASetText <> '';
  Loaded := TPattern.Create;
  try
    if not LoadPatternFromText(Loaded, Text, ErrorMessage) then
      Exit(False);
    // Files from before identities get one, saved with the next save
    if Loaded.Identity = '' then
      Loaded.Identity := NewPatternIdentity;
    SetPath := MeasurementFilePath(Loaded, FullName);
    SetError := '';
    // Beside a pattern that has no folder is nowhere, and not the program's own
    if (FullName = '') and (SetPath <> ExpandFileName(SetPath)) then
      InMemory := True
    else if SetPath <> '' then
      SetPath := ExpandFileName(SetPath);
    if (SetPath <> '') and (not InMemory or (SetText <> '')) then
    begin
      NewSet := TMeasurementSet.Create;
      if not (InMemory or ReadTextFile(SetPath, SetText, SetError)) or not NewSet.LoadFromText(SetText, SetError) then
        FreeAndNil(NewSet);
    end;

    FreeAndNil(FPattern);
    FPattern := Loaded;
    Loaded := nil;
    SetMeasurementSet(NewSet, SetPath, SetText, InMemory);
    NewSet := nil;
  finally
    FreeAndNil(NewSet);
    FreeAndNil(Loaded);
  end;
  FMeasurementError := SetError;
  ClearHistory;
  FFileName := FullName;
  FFileText := Text;
  FReplacesOther := False;
  FMeasurementsChanged := False;
  if Unsaved then
  begin
    FFileText := '';
    FSavedCount := -1;
  end;
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  FPattern.Evaluate;
  Inc(FGeneration);
  Notify([dcPattern, dcObjectsReplaced, dcMeasurements, dcHistory, dcFile]);
  Result := True;
end;

function TPatternDocument.OpenUnsaved(const FileName, Text, SetText: string; out ErrorMessage: string): boolean;
var
  FullName: string;
begin
  FullName := '';
  if FileName <> '' then
    FullName := ExpandFileName(FileName);
  Result := LoadAt(FullName, Text, SetText, True, ErrorMessage);
end;

function TPatternDocument.PlaceBeside(const PatternFileName: string): string;
begin
  Result := '';
  if FMeasurementsInMemory and (FFileName = '') and (FMeasurementPath <> '') and (ExtractFileName(FMeasurementPath) = FMeasurementPath) then
    Result := ConcatPaths([ExtractFileDir(ExpandFileName(PatternFileName)), FMeasurementPath]);
end;

function TPatternDocument.HoldsSet(const SetFile: string): boolean;
var
  Text, Reason: string;

// The same for two files that differ only in how they are laid out
  function Plain(const SetText: string): string;
  var
    Loaded: TMeasurementSet;
  begin
    Loaded := TMeasurementSet.Create;
    try
      Result := '';
      if Loaded.LoadFromText(SetText, Reason) then
        Result := Loaded.SaveToText;
    finally
      FreeAndNil(Loaded);
    end;
  end;

begin
  Result := FileExists(SetFile) and ReadTextFile(SetFile, Text, Reason) and ((Text = FMeasurementText) or
    ((Plain(Text) <> '') and (Plain(Text) = Plain(FMeasurementText))));
end;

function TPatternDocument.OtherSetBeside(const PatternFileName: string): string;
var
  Other: TMeasurementSet;
  Reason: string;
begin
  Result := PlaceBeside(PatternFileName);
  if (Result = '') or not FileExists(Result) or HoldsSet(Result) then
    Exit('');
  // One that does not load is never used
  Other := TMeasurementSet.Create;
  try
    if not Other.LoadFromFile(Result, Reason) then
      Result := '';
  finally
    FreeAndNil(Other);
  end;
end;

function TPatternDocument.OwnSetName(const Named: string): string;
var
  Number: integer;
begin
  Number := 1;
  repeat
    Inc(Number);
    Result := NumberedFileName(Named, Number);
  until HoldsSet(Result) or not FileExists(Result);
end;

function TPatternDocument.PlaceMeasurementsBeside(const PatternFileName: string; out ErrorMessage: string): boolean;
var
  SetPath, SetText: string;
  NewSet: TMeasurementSet;
begin
  ErrorMessage := '';
  SetPath := PlaceBeside(PatternFileName);
  if SetPath = '' then
    Exit(True);
  if FileExists(SetPath) then
  begin
    NewSet := TMeasurementSet.Create;
    try
      // A file there that does not load is left alone, and the set stays in memory
      if not ReadTextFile(SetPath, SetText, ErrorMessage) or not NewSet.LoadFromText(SetText, ErrorMessage) then
      begin
        ErrorMessage := '';
        Exit(True);
      end;
      ReplaceMeasurements(NewSet, SetPath, SetText, False);
      NewSet := nil;
    finally
      FreeAndNil(NewSet);
    end;
    Exit(True);
  end;
  if not WriteTextFileAtomic(SetPath, FMeasurementText, ErrorMessage) then
    Exit(False);
  FMeasurementsInMemory := False;
  FMeasurementPath := SetPath;
  Result := True;
end;

function TPatternDocument.SaveToFile(const FileName: string; out ErrorMessage: string): boolean;
var
  FullName, Text: string;
begin
  RequireNoChange;
  FullName := ExpandFileName(FileName);
  if not PlaceMeasurementsBeside(FullName, ErrorMessage) then
    Exit(False);
  // The measurement file is stored relative to where the pattern now goes
  FPattern.MeasurementFile := MeasurementFileFor(FullName);
  Text := SavePatternToText(FPattern);
  if not WriteUserFile(FullName, Text, ErrorMessage) then
  begin
    FPattern.MeasurementFile := MeasurementFileFor(FFileName);
    Exit(False);
  end;
  FFileName := FullName;
  FFileText := Text;
  FReplacesOther := False;
  FSavedCount := FUndo.Count;
  FMeasurementsChanged := False;
  Notify([dcFile]);
  Result := True;
end;

function TPatternDocument.LoadFromText(const Text: string; out ErrorMessage: string): boolean;
var
  Loaded: TPattern;
begin
  RequireNoChange;
  Loaded := TPattern.Create;
  try
    if not LoadPatternFromText(Loaded, Text, ErrorMessage) then
      Exit(False);
    if Loaded.Identity = '' then
      Loaded.Identity := NewPatternIdentity;
    FreeAndNil(FPattern);
    FPattern := Loaded;
    Loaded := nil;
  finally
    FreeAndNil(Loaded);
  end;
  SetMeasurementSet(nil, FPattern.MeasurementFile, '', True);
  FMeasurementError := '';
  ClearHistory;
  FFileName := '';
  FFileText := '';
  FReplacesOther := False;
  FMeasurementsChanged := False;
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  FPattern.Evaluate;
  Inc(FGeneration);
  Notify([dcPattern, dcObjectsReplaced, dcMeasurements, dcHistory, dcFile]);
  Result := True;
end;

function TPatternDocument.SaveToText: string;
begin
  Result := SnapshotText;
  MarkSaved;
end;

procedure TPatternDocument.MarkSaved;
begin
  RequireNoChange;
  FSavedCount := FUndo.Count;
  FMeasurementsChanged := False;
  Notify([dcFile]);
end;

function TPatternDocument.SnapshotText: string;
begin
  RequireNoChange;
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  Result := SavePatternToText(FPattern);
end;

function TPatternDocument.TextWithMeasurements(const Reference: string): string;
var
  Before: string;
begin
  RequireNoChange;
  Before := FPattern.MeasurementFile;
  FPattern.MeasurementFile := Reference;
  try
    Result := SavePatternToText(FPattern);
  finally
    FPattern.MeasurementFile := Before;
  end;
end;

procedure TPatternDocument.SavedAs(const AFileName, ASetFile, Text: string);
var
  Changes: TDocumentChanges;
begin
  Changes := [dcFile];
  FFileName := ExpandFileName(AFileName);
  FFileText := Text;
  FReplacesOther := False;
  if ASetFile <> '' then
  begin
    FMeasurementPath := ASetFile;
    FMeasurementsInMemory := False;
    Include(Changes, dcMeasurements);
  end;
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  // The save may end in the middle of a drag
  if FChangeOpen or (SavePatternToText(FPattern) <> Text) then
    FSavedCount := -1
  else
  begin
    FSavedCount := FUndo.Count;
    FMeasurementsChanged := False;
  end;
  Notify(Changes);
end;

procedure TPatternDocument.MarkUnsaved;
begin
  // As after undoing past the last save: no state of the history is the saved one
  FSavedCount := -1;
  Notify([dcFile]);
end;

function TPatternDocument.ChangeMeasurement(const Key: string; Value: double; const Description: string;
  out Change: TMeasurementChange; out ErrorMessage: string): boolean;
var
  Edits: TMeasurementEditArray;
  Changes: TMeasurementChangeArray;
begin
  Change := Default(TMeasurementChange);
  Edits := nil;
  SetLength(Edits, 1);
  Edits[0].Key := Key;
  Edits[0].Value := Value;
  Edits[0].Description := Description;
  Result := ChangeMeasurements(Edits, Changes, ErrorMessage, uwEdit);
  if Result then
    Change := Changes[0];
end;

function TPatternDocument.ChangeMeasurements(const Edits: TMeasurementEditArray; out Changes: TMeasurementChangeArray;
  out ErrorMessage: string; Kind: TUserWrite): boolean;
var
  NewSet: TMeasurementSet;
  Size, SetText: string;
begin
  RequireNoChange;
  Changes := nil;
  ErrorMessage := '';
  if FMeasurementPath = '' then
  begin
    ErrorMessage := rsDocumentNoMeasurements;
    Exit(False);
  end;
  Size := '';
  if Assigned(FMeasurements) then
    Size := FMeasurements.SizeName;
  if FMeasurementsInMemory then
  begin
    if not ChangeMeasurementsInText(FMeasurementText, Edits, Changes, SetText, ErrorMessage, Size) then
      Exit(False);
  end
  else if Assigned(FOnWriteMeasurements) and FOnWriteMeasurements(FMeasurementPath, Size, Edits, Changes, SetText, ErrorMessage) then
  begin
    if ErrorMessage <> '' then
      Exit(False);
  end
  else if not ChangeMeasurementsInFile(FMeasurementPath, Edits, Changes, ErrorMessage, Size, Kind) or not
    ReadTextFile(FMeasurementPath, SetText, ErrorMessage) then
    Exit(False);
  NewSet := TMeasurementSet.Create;
  try
    if not NewSet.LoadFromText(SetText, ErrorMessage) then
      Exit(False);
    NewSet.SelectSize(Size);
    SetMeasurementSet(NewSet, FMeasurementPath, SetText, FMeasurementsInMemory);
    NewSet := nil;
  finally
    FreeAndNil(NewSet);
  end;
  FMeasurementError := '';
  FPattern.Evaluate;
  Notify([dcPattern, dcMeasurements]);
  Result := True;
end;

function TPatternDocument.MeasurementFileChanged: boolean;
var
  Text, Reason: string;
begin
  Result := (FMeasurementPath <> '') and not FMeasurementsInMemory and ReadTextFile(FMeasurementPath, Text, Reason) and (Text <> FMeasurementText);
end;

function TPatternDocument.GetMeasurementScale: double;
begin
  Result := FPattern.MeasurementScale;
end;

function TPatternDocument.SetMeasurementScale(Factor: double): boolean;
begin
  RequireNoChange;
  if Factor <= 0 then
    Exit(False);
  Result := True;
  // Only an actual change re-evaluates, so this is not a tolerance compare
  if Factor = FPattern.MeasurementScale then
    Exit;
  FPattern.MeasurementScale := Factor;
  FPattern.Evaluate;
  Notify([dcPattern, dcMeasurements]);
end;

function TPatternDocument.SelectMeasurementSize(const Size: string): boolean;
begin
  RequireNoChange;
  Result := Assigned(FMeasurements) and FMeasurements.SelectSize(Size);
  if not Result then
    Exit;
  FPattern.Evaluate;
  Notify([dcPattern, dcMeasurements]);
end;

function TPatternDocument.CheckMeasurementFile: boolean;
var
  Text, Reason, Size: string;
  NewSet: TMeasurementSet;
begin
  Result := False;
  if FChangeOpen or (FMeasurementPath = '') or FMeasurementsInMemory or not ReadTextFile(FMeasurementPath, Text, Reason) or (Text = FMeasurementText) then
  begin
    FPendingMeasurementText := '';
    Exit;
  end;
  if Text <> FPendingMeasurementText then
  begin
    FPendingMeasurementText := Text;
    Exit;
  end;
  FPendingMeasurementText := '';
  NewSet := TMeasurementSet.Create;
  try
    // A broken file is left for whoever is writing it to put right
    if not NewSet.LoadFromText(Text, Reason) then
      Exit;
    Size := '';
    if Assigned(FMeasurements) then
      Size := FMeasurements.SizeName;
    NewSet.SelectSize(Size);
    SetMeasurementSet(NewSet, FMeasurementPath, Text);
    NewSet := nil;
  finally
    FreeAndNil(NewSet);
  end;
  FMeasurementError := '';
  FPattern.Evaluate;
  Notify([dcPattern, dcMeasurements]);
  Result := True;
end;

function TPatternDocument.UseMeasurements(const FileName: string; out ErrorMessage: string): boolean;
var
  NewSet: TMeasurementSet;
  NewPath, SetText: string;
begin
  RequireNoChange;
  ErrorMessage := '';
  SetText := '';
  NewSet := nil;
  NewPath := '';
  try
    if FileName <> '' then
    begin
      NewPath := ExpandFileName(FileName);
      NewSet := TMeasurementSet.Create;
      if not ReadTextFile(NewPath, SetText, ErrorMessage) or not NewSet.LoadFromText(SetText, ErrorMessage) then
        Exit(False);
    end;
    ReplaceMeasurements(NewSet, NewPath, SetText, False);
    NewSet := nil;
  finally
    FreeAndNil(NewSet);
  end;
  Result := True;
end;

function TPatternDocument.ReplaceMeasurementsFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Size: string;
begin
  Size := '';
  if Assigned(FMeasurements) then
    Size := FMeasurements.SizeName;
  Result := UseMeasurements(FileName, ErrorMessage);
  if Result and (Size <> '') then
    SelectMeasurementSize(Size);
end;

// The path the set is kept under, from where the pattern records it: a pattern
// with a file keeps a full path, which MeasurementFileFor makes relative
// again; one without keeps the reference as it is
function TPatternDocument.MeasurementPathOf(const Reference: string): string;
begin
  if (FFileName = '') or (Reference = '') then
    Exit(Reference);
  Result := ExpandFileName(ConcatPaths([ExtractFileDir(FFileName), StringReplace(Reference, '/', PathDelim, [rfReplaceAll])]));
end;

function TPatternDocument.MoveMeasurementsText(const Reference: string): boolean;
var
  OldStored: string;
begin
  RequireNoChange;
  if not FMeasurementsInMemory or (Reference = '') or (not Assigned(FMeasurements) and (FMeasurementPath = '')) then
    Exit(False);
  OldStored := FPattern.MeasurementFile;
  FMeasurementPath := MeasurementPathOf(Reference);
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  if FPattern.MeasurementFile <> OldStored then
  begin
    FMeasurementsChanged := True;
    Notify([dcFile]);
  end;
  Result := True;
end;

function TPatternDocument.UseMeasurementsText(const Text, Reference: string; out ErrorMessage: string): boolean;
var
  NewSet: TMeasurementSet;
  NewPath: string;
begin
  RequireNoChange;
  ErrorMessage := '';
  NewPath := Reference;
  if NewPath = '' then
    NewPath := FPattern.MeasurementFile;
  NewPath := MeasurementPathOf(NewPath);
  NewSet := TMeasurementSet.Create;
  try
    if not NewSet.LoadFromText(Text, ErrorMessage) then
      Exit(False);
    ReplaceMeasurements(NewSet, NewPath, Text, True);
    NewSet := nil;
  finally
    FreeAndNil(NewSet);
  end;
  Result := True;
end;

procedure TPatternDocument.ReplaceMeasurements(ASet: TMeasurementSet; const APath, SetText: string; InMemory: boolean);
var
  OldStored: string;
  WasModified: boolean;
  Changes: TDocumentChanges;
begin
  WasModified := Modified;
  OldStored := FPattern.MeasurementFile;
  SetMeasurementSet(ASet, APath, SetText, InMemory);
  FMeasurementError := '';
  FPattern.MeasurementFile := MeasurementFileFor(FFileName);
  if FPattern.MeasurementFile <> OldStored then
    FMeasurementsChanged := True;
  FPattern.Evaluate;
  Changes := [dcPattern, dcMeasurements];
  if Modified <> WasModified then
    Include(Changes, dcFile);
  Notify(Changes);
end;

procedure TPatternDocument.BeginChange(const Description: string; CheckLocks: boolean);
begin
  RequireNoChange;
  FChangeBefore := SavePatternToText(FPattern, False);
  FChangeDescription := FChangePrefix + Description;
  FCheckLocks := CheckLocks;
  FChangeRefused := False;
  RecordLocked;
  FChangeOpen := True;
end;

procedure TPatternDocument.RecordLocked;
var
  Index, Count: integer;
begin
  FLockedBefore := nil;
  if not FCheckLocks then
    Exit;
  Count := 0;
  for Index := 0 to FPattern.ObjectCount - 1 do
    if FPattern.Objects[Index].Locked then
    begin
      SetLength(FLockedBefore, Count + 1);
      FLockedBefore[Count].Key := FPattern.Objects[Index].Key;
      FLockedBefore[Count].Name := FPattern.Objects[Index].DisplayName;
      FLockedBefore[Count].Text := LockedObjectText(FPattern.Objects[Index]);
      Inc(Count);
    end;
end;

// The name of an object locked when the change began that is now changed or
// gone, or '' when there is none
function TPatternDocument.ChangedLocked: string;
var
  Before: TLockedDefinition;
  Node: TEvalNode;
begin
  for Before in FLockedBefore do
  begin
    Node := FPattern.FindNode(Before.Key);
    if not (Node is TDraftObject) or (LockedObjectText(TDraftObject(Node)) <> Before.Text) then
      Exit(Before.Name);
  end;
  Result := '';
end;

function TPatternDocument.EndChange(const MergeKey: string): boolean;
var
  After, LockedName, OverLimit: string;
  Last: TPatternChange;
  Time: TDateTime;
  WasModified: boolean;
  Changes: TDocumentChanges;
begin
  if not FChangeOpen then
    raise EDocumentError.Create(rsDocumentNoChange);
  FChangeOpen := False;
  FChangeRefused := False;
  FPattern.Evaluate;
  LockedName := ChangedLocked;
  FLockedBefore := nil;
  if LockedName <> '' then
  begin
    ApplySnapshot(FChangeBefore);
    FChangeRefused := True;
    FPattern.Refuse(Format(rsPatternLocked, [LockedName]));
    Notify([dcPattern, dcObjectsReplaced]);
    Exit(False);
  end;
  After := SavePatternToText(FPattern, False);
  if After = FChangeBefore then
  begin
    Notify([dcPattern]);
    Exit(False);
  end;
  // A file the loader would refuse is never kept, so undo, redo and saving
  // always give one that opens
  if not CheckFileTextLimits(After, PATTERN_FORMAT, OverLimit) then
  begin
    ApplySnapshot(FChangeBefore);
    FChangeRefused := True;
    FPattern.Refuse(OverLimit);
    Notify([dcPattern, dcObjectsReplaced]);
    Exit(False);
  end;

  WasModified := Modified;
  ClearRedo;
  Time := CurrentTime;
  Last := nil;
  if FUndo.Count > 0 then
    Last := TPatternChange(FUndo.Last);
  // Never merge into the step the file was saved after: that state must stay reachable
  if (MergeKey <> '') and Assigned(Last) and (Last.FMergeKey = MergeKey) and (FSavedCount <> FUndo.Count) and
    ((Time - Last.FTime) * SecsPerDay <= FMergeSeconds) then
  begin
    Last.FAfter := After;
    Last.FTime := Time;
    if Last.FAfter = Last.FBefore then
      FUndo.Delete(FUndo.Count - 1);
  end
  else
  begin
    FUndo.Add(TPatternChange.Create(Self, FChangeDescription, FChangeBefore, After, MergeKey, Time));
    TrimUndo;
  end;

  Changes := [dcPattern, dcHistory];
  if Modified <> WasModified then
    Include(Changes, dcFile);
  Notify(Changes);
  Result := True;
end;

procedure TPatternDocument.CancelChange;
begin
  if not FChangeOpen then
    raise EDocumentError.Create(rsDocumentNoChange);
  FChangeOpen := False;
  FLockedBefore := nil;
  if SavePatternToText(FPattern, False) <> FChangeBefore then
  begin
    ApplySnapshot(FChangeBefore);
    Notify([dcPattern, dcObjectsReplaced]);
  end;
end;

procedure TPatternDocument.RenameChange(const Description: string);
begin
  if not FChangeOpen then
    raise EDocumentError.Create(rsDocumentNoChange);
  FChangeDescription := FChangePrefix + Description;
end;

function TPatternDocument.Commit(Success: boolean; const MergeKey: string): boolean;
begin
  if Success then
    Result := EndChange(MergeKey)
  else
  begin
    CancelChange;
    Result := False;
  end;
end;

procedure TPatternDocument.ViewChanged;
begin
  Notify([dcView]);
end;

procedure TPatternDocument.LiveUpdate;
begin
  FPattern.Evaluate;
  Notify([dcPattern]);
end;

function TPatternDocument.Undo: boolean;
var
  Command: TCommand;
  WasModified: boolean;
  Changes: TDocumentChanges;
begin
  if not CanUndo then
    Exit(False);
  WasModified := Modified;
  Command := FUndo.ExtractIndex(FUndo.Count - 1);
  Command.Undo;
  FRedo.Add(Command);
  Changes := [dcPattern, dcObjectsReplaced, dcHistory];
  if Modified <> WasModified then
    Include(Changes, dcFile);
  Notify(Changes);
  Result := True;
end;

function TPatternDocument.Redo: boolean;
var
  Command: TCommand;
  WasModified: boolean;
  Changes: TDocumentChanges;
begin
  if not CanRedo then
    Exit(False);
  WasModified := Modified;
  Command := FRedo.ExtractIndex(FRedo.Count - 1);
  Command.Execute;
  FUndo.Add(Command);
  Changes := [dcPattern, dcObjectsReplaced, dcHistory];
  if Modified <> WasModified then
    Include(Changes, dcFile);
  Notify(Changes);
  Result := True;
end;

end.
