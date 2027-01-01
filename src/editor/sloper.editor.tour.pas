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

// Runs a guided tour: which step it is at, whether the user has done what the
// step asks, and Show me. What a step expects is never written twice: the
// runner keeps two hidden reference patterns, made by the tour's own calls up
// to the step and through it, and compares the user's objects with them by
// name. The calls are made by a TTourCaller the API layer gives, so this unit
// needs no API. Both editors use it. No LCL dependency.
unit Sloper.Editor.Tour;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Classes, Types, fpjson, Sloper.Core.Geometry, Sloper.Core.Tour, Sloper.Core.Pattern, Sloper.Editor.Snap,
  Sloper.Document.PatternDocument;

const
  // How far a tour's click snaps, in mm, whatever the zoom: the same for the
  // reference, the desktop and the web
  TOUR_SNAP_RADIUS = 1;

type
  // Makes one of a tour's calls on a document, refusing methods a tour may
  // not call. False, with the reason, when it is refused or fails
  TTourCaller = class
  public
    function Call(Document: TPatternDocument; const Method: string; Params: TJSONObject;
      out ErrorMessage: string): boolean; virtual; abstract;
  end;

  // What the window shows, which the runner cannot see for itself
  TTourUIState = record
    // The canvas tool, as CANVAS_TOOL_NAMES names it
    Tool: string;
    // The side panel's tab shown
    Tab: string;
    // The selected objects' keys
    Selection: TStringArray;
    // The role chosen in the Draw as box, as EDGE_ROLE_NAMES names it; '' for outline
    DrawAs: string;
  end;

  // Does a tour's items on one document, keeping what the window would: its
  // state, and where the Line or Curve tool's last edge ended
  TTourActor = class
  public
    UI: TTourUIState;
    HasStart: boolean;
    Start: TSnap;
    StartAt: TVec2;
    // The curve a Shift+click carries on
    Curve: string;
    // As Escape or another tool does: the next click starts afresh
    procedure StopTool;
  end;

  TTourStatus = (
    tsWaiting,   // not done yet; for a step with no wait, until Next
    tsDone,      // done: the step can go on
    tsDiffers);  // what the step makes is there but not as the tour makes it

  TTourCheck = record
    Status: TTourStatus;
    // For tsDiffers, what differs, such as "B's base should be A, not C"
    Message: string;
  end;

  TTourRunner = class
  private
    FTour: TTour;
    FCaller: TTourCaller;
    FStepIndex: integer;
    // The tour's own pattern before the step and after it, each with its actor
    FBefore, FAfter: TPatternDocument;
    FBeforeActor, FAfterActor: TTourActor;
    // The actor for the user's pattern: the window as Show me and Replay leave it
    FActor: TTourActor;
    function NewReference: TPatternDocument;
    function StartPattern(Document: TPatternDocument; out ErrorMessage: string): boolean;
    function RunStep(Document: TPatternDocument; Actor: TTourActor; Index: integer; out ErrorMessage: string): boolean;
    function DoItem(Document: TPatternDocument; Actor: TTourActor; const Action: TTourAction; out ErrorMessage: string): boolean;
    function DoSet(Document: TPatternDocument; Actor: TTourActor; const Action: TTourAction; out ErrorMessage: string): boolean;
    function ReplayWith(Document: TPatternDocument; Actor: TTourActor; Index: integer; out ErrorMessage: string): boolean;
    function CheckObjects(Pattern: TPattern; const Wait: TTourWait; out Check: TTourCheck): boolean;
    function CheckVariables(Pattern: TPattern; const Wait: TTourWait; out Check: TTourCheck): boolean;
    function CheckMaterials(Pattern: TPattern; const Wait: TTourWait; out Check: TTourCheck): boolean;
    function GetStep: TTourStep;
    function GetReference: TPattern;
  public
    // Owns neither the tour nor the caller
    constructor Create(ATour: TTour; ACaller: TTourCaller);
    destructor Destroy; override;
    // Goes to step Index, making the references again. False, with the reason,
    // when a call of the tour's own fails, which a test of every tour prevents
    function GoToStep(Index: integer; out ErrorMessage: string): boolean;
    // The next step, carrying the references on rather than making them again
    function Next(out ErrorMessage: string): boolean;
    function IsLastStep: boolean;
    // Whether the user has done what the step asks
    function Check(Document: TPatternDocument; const UI: TTourUIState): TTourCheck;
    // Whether the user's pattern has what the step needs: every object,
    // variable and material the tour has made before it, of the same kind
    function MatchesBefore(Document: TPatternDocument; out ErrorMessage: string): boolean;
    // Show me, all at once: the step's items on the user's pattern, starting
    // from the window as UI says it is
    function ShowMe(Document: TPatternDocument; const UI: TTourUIState; out ErrorMessage: string): boolean;
    // Show me, item by item, for a window that shows each one: BeginShowMe,
    // then for each of the step's items its place, if any, then DoAction.
    // The window then follows ShownUI
    procedure BeginShowMe(const UI: TTourUIState);
    function ActionPlace(Document: TPatternDocument; Index: integer; out At: TVec2): boolean;
    function DoAction(Document: TPatternDocument; Index: integer; out ErrorMessage: string): boolean;
    // Ends Show me's items: the Line or Curve tool stops
    procedure EndShowMe;
    // The items of every step before Index, on a new pattern in Document, for
    // Back and Start from step; ShownUI is the window as they leave it
    function Replay(Document: TPatternDocument; Index: integer; out ErrorMessage: string): boolean;
    // The window as the last Show me or Replay left it
    function ShownUI: TTourUIState;
    property Tour: TTour read FTour;
    property StepIndex: integer read FStepIndex;
    property Step: TTourStep read GetStep;
    // The tour's own pattern after the step
    property Reference: TPattern read GetReference;
  end;

  // The side of the bubble that faces what it points at
  TTourBubbleSide = (tbsLeft, tbsRight, tbsTop, tbsBottom);

const
  // The gap between a tour's bubble and what it points at, and between the
  // bubble and the window's edge, in pixels at 96 dpi
  TOUR_BUBBLE_GAP = 14;
  TOUR_BUBBLE_MARGIN = 8;

  // The side panel's tabs a tour may name, as both editors name them
  TOUR_TAB_NAMES: array[0..7] of string = ('properties', 'objects', 'garment', 'variables', 'measurements', 'materials',
    'features', 'problems');

// Whether every tool, tab and command the tour names is one the editors have.
// Quick, as it plays nothing: for listing the tours
function CheckTourControls(ATour: TTour; out ErrorMessage: string): boolean;

// CheckTourControls, and whether every object, variable and material a step
// waits for is made by the tour's own calls by then. It plays the whole tour,
// which takes seconds on the web: for starting one. Rows of the Properties tab
// depend on the object, so the front end checks them when it shows the step
function CheckTourNames(ATour: TTour; Caller: TTourCaller; out ErrorMessage: string): boolean;

type
  // A bundled tour's progress as the Tours dialog shows it
  TTourProgressView = record
    // Not started, At step n of m, or Finished
    Text: string;
    // The step Continue goes to, by index; -1 when there is none to offer
    ContinueAt: integer;
  end;

// How far the user went in ATour, from the progress kept (Name '' for none).
// Continue is offered from the second step to the one before the last; a
// step the tour no longer has counts as not started
function TourProgressView(ATour: TTour; const Progress: TTourProgress): TTourProgressView;

// Where a tour's bubble of size Size goes beside Target, in a window of size
// Window: to the right, else left, below or above, kept in the window; Side
// is its side that faces the target. Beside a target it stays level with
// it, even over the Tour panel, whose Hide marker button moves it out of the
// way. Gap and Margin in pixels, as TOUR_BUBBLE_GAP and TOUR_BUBBLE_MARGIN
// scaled. As web/src/editor/tour.ts's placeBubble
function PlaceTourBubble(const Target: TRect; const Size, Window: TSize; Gap, Margin: integer;
  out Side: TTourBubbleSide): TPoint;
// How long Show me takes for what lasts BaseMs at the default speed, at
// Speed per cent: four times as long at the slowest, a quarter at the
// fastest, so each step either way scales it alike. Speed outside the range
// is taken as its nearest end. As web/src/editor/tour.ts's tourDelay
function TourSpeedDelay(BaseMs, Speed: integer): integer;
// The middle of the object a step's point names, in mm, where the bubble
// points; False for any other point, or an object not there or not drawn.
// The desktop's anchors and the engine's step (for the web) both use it
function TourTargetPlace(Pattern: TPattern; const Target: TTourTarget; out Place: TVec2): boolean;
// Where a place is, in mm, from the pattern's names; False, saying why, when
// what it names is not there
function TourPlaceAt(Pattern: TPattern; const Place: TTourPlace; out At: TVec2; out ErrorMessage: string): boolean;
// Every way Actual differs from Expected, as a tour's check would say it:
// objects, variables and materials by name, with all their members. None
// when they match. For the test that a tour gives its tutorial's pattern
function PatternDifferences(Expected, Actual: TPattern): TStringArray;

resourcestring
  rsTourChangePrefix = 'Tour: ';
  rsTourNoPoint = 'There is no point %s';
  rsTourNoEdge = 'There is no edge %s';
  rsTourNoObject = 'There is no %s to select';
  rsTourNotClickTool = 'The %s tool does not click';
  rsTourDragTool = 'Only the Point tool drags a point to place it';
  rsTourBaseTool = 'Only the Point tool''s click names the point it is measured from';
  rsTourNoBase = 'There is no point %s to measure from';
  rsTourClickNothing = 'The click made nothing';
  rsTourOneSelected = 'Typing into a row needs one object selected';
  rsTourNoRow = '%s has no row %s that can be typed into';
  rsTourNoChoice = '%s is not one of the row''s choices';
  rsTourNotANumber = '%s is not a number';
  rsTourNoCommand = 'There is no command %s';
  // A variable's formula, in rsTourDiffMember
  rsTourFormula = 'formula';
  rsTourUnknownRole = 'Step "%s" names a role there is not: %s';
  rsTourCallFailed = 'Step "%s" could not be done: %s';
  rsTourNoStep = 'The tour has no step %d';
  rsTourDiffType = '%s should be: %s (it is: %s)';
  rsTourDiffMember = '%s''s %s should be %s, not %s';
  // An offset point's base: P should be measured from O, not E
  rsTourDiffBase = '%s should be measured from %s, not %s';
  rsTourNothing = 'nothing';
  rsTourNotThere = '%s is missing';
  rsTourNotExpected = '%s should not be there';
  rsTourMissing = '%s is not in the pattern: start from this step again, or undo what changed it';
  rsTourDiffersBefore = '%s is not as the tour left it: start from this step again';
  rsTourUnknownTool = 'Step "%s" names a tool there is not: %s';
  rsTourUnknownTab = 'Step "%s" names a tab there is not: %s';
  rsTourUnknownCommand = 'Step "%s" names a command there is not: %s';
  rsTourNotMade = 'Step "%s" waits for %s, which the tour''s calls do not make';
  rsTourWaitsForNext = 'Step "%s" has no wait but changes the pattern, so Next would skip it';

implementation

uses
  Math, Sloper.Core.Units, Sloper.Core.JSON, Sloper.Core.Names, Sloper.Core.Evaluator, Sloper.Core.Draft,
  Sloper.Core.Variables, Sloper.Core.Materials, Sloper.Core.PatternFile, Sloper.Core.OperationInfo, Sloper.Editor.Tools,
  Sloper.Core.Transform, Sloper.Editor.SelectionEdits, Sloper.Editor.TransformPlace, Sloper.Editor.PieceView,
  Sloper.Editor.ToolEdits, Sloper.Editor.PropertyRows, Sloper.Editor.Captions, Sloper.Editor.Scene;

const
  // The commands besides the selection's, transforms and piece views
  OTHER_COMMANDS: array[0..2] of string = ('suggestSeams', 'convertUnits', 'newPattern');

type
  // A member of an object, as a line of text with IDs as names
  TShapeLine = record
    // As the file names the member, with places in lists: path[2].edge
    Path: string;
    // Without places, to show and to look up: path[].edge
    Member: string;
    Value: string;
    // Compared also when the step matches only the kind
    Structural: boolean;
  end;
  TShapeLines = array of TShapeLine;

function InNames(const Name: string; const Names: array of string): boolean;
var
  Candidate: string;
begin
  for Candidate in Names do
    if Candidate = Name then
      Exit(True);
  Result := False;
end;

// The name of the object, variable or material with this key, or the key
function KeyName(Pattern: TPattern; const Key: string): string;
var
  Node: TEvalNode;
  Material: TPatternMaterial;
begin
  Node := Pattern.FindNode(Key);
  if Assigned(Node) then
    Exit(Node.DisplayName);
  Material := Pattern.FindMaterial(Key);
  if Assigned(Material) then
    Exit(Material.Name);
  Result := Key;
end;

// A formula in the ID form, written with names and without spaces, a plain
// number written as the file writes numbers, so 8.0 and 8 are the same
function FormulaShape(Pattern: TPattern; const Stored: string): string;
var
  Index, Close: integer;
  Number: double;
begin
  Result := '';
  Index := 1;
  while Index <= Length(Stored) do
  begin
    if Stored[Index] = '{' then
    begin
      Close := Pos('}', Stored, Index);
      if Close > Index then
      begin
        Result := Result + KeyName(Pattern, Copy(Stored, Index + 1, Close - Index - 1));
        Index := Close + 1;
        Continue;
      end;
    end;
    if not (Stored[Index] in [' ', #9, #10, #13]) then
      Result := Result + Stored[Index];
    Inc(Index);
  end;
  if TextToFiniteFloat(Result, Number) then
    Result := FormatJSONFloat(Number);
end;

function MemberWithoutPlaces(const Path: string): string;
var
  Index: integer;
  InPlace: boolean;
begin
  Result := '';
  InPlace := False;
  for Index := 1 to Length(Path) do
    if Path[Index] = '[' then
    begin
      InPlace := True;
      Result := Result + '[';
    end
    else if Path[Index] = ']' then
    begin
      InPlace := False;
      Result := Result + ']';
    end
    else if not InPlace then
      Result := Result + Path[Index];
end;

// Every value in Data, as lines, with the kinds the table gives its members
procedure AddShapeLines(Pattern: TPattern; const Info: TOperationInfo; Data: TJSONData; const Path: string;
  var Lines: TShapeLines);
var
  Index: integer;
  Line: TShapeLine;
  Member: TOperationMember;
  Known: boolean;
begin
  case Data.JSONType of
    jtObject:
      for Index := 0 to Data.Count - 1 do
      begin
        if Path = '' then
          AddShapeLines(Pattern, Info, Data.Items[Index], TJSONObject(Data).Names[Index], Lines)
        else
          AddShapeLines(Pattern, Info, Data.Items[Index], Path + '.' + TJSONObject(Data).Names[Index], Lines);
      end;
    jtArray:
      for Index := 0 to Data.Count - 1 do
        AddShapeLines(Pattern, Info, Data.Items[Index], Path + '[' + IntToStr(Index + 1) + ']', Lines);
    else
    begin
      Line := Default(TShapeLine);
      Line.Path := Path;
      Line.Member := MemberWithoutPlaces(Path);
      Known := FindMember(Info, Line.Member, Member);
      if not Known and Line.Member.EndsWith('[]') then
        Known := FindMember(Info, Copy(Line.Member, 1, Length(Line.Member) - 2), Member);
      Line.Value := Data.AsString;
      Line.Structural := True;
      if Known then
        case Member.Kind of
          mkPoint, mkEdge, mkPiece, mkObject, mkMaterial:
            Line.Value := KeyName(Pattern, Data.AsString);
          mkLength, mkAngle, mkNumber, mkLengthOrRatio, mkFormula:
          begin
            Line.Value := FormulaShape(Pattern, Data.AsString);
            Line.Structural := False;
          end;
          mkSize, mkSizeOrNull, mkVector, mkWhole, mkText:
            Line.Structural := False;
          // Choices and flags say how the object is made, so are compared as they are
          mkChoice, mkFlag, mkPatternObject, mkList, mkGroup, mkAnyObject: ;
        end;
      Insert(Line, Lines, Length(Lines));
    end;
  end;
end;

// The object's members as lines, its own ID, name and lock left out
function ObjectShape(Pattern: TPattern; DraftObject: TDraftObject; out TypeName: string): TShapeLines;
var
  Data: TJSONObject;
  Info: TOperationInfo;
begin
  Result := nil;
  Data := PatternObjectToJSON(DraftObject);
  try
    TypeName := Data.Get('type', '');
    FindOperationInfo(TypeName, Info);
    Data.Delete('id');
    Data.Delete('type');
    if Assigned(Data.Find('name')) then
      Data.Delete('name');
    if Assigned(Data.Find('locked')) then
      Data.Delete('locked');
    AddShapeLines(Pattern, Info, Data, '', Result);
  finally
    FreeAndNil(Data);
  end;
end;

function TypeTitle(const TypeName: string): string;
var
  Info: TOperationInfo;
begin
  if FindOperationInfo(TypeName, Info) then
    Result := Info.Title
  else
    Result := TypeName;
end;

function FindLine(const Lines: TShapeLines; const Path: string; out Line: TShapeLine): boolean;
var
  Candidate: TShapeLine;
begin
  for Candidate in Lines do
    if Candidate.Path = Path then
    begin
      Line := Candidate;
      Exit(True);
    end;
  Line := Default(TShapeLine);
  Result := False;
end;

// How one member differs: an offset point's base in words of its own
function MemberDifference(const Name, Path, Member, Want, Have: string): string;
begin
  if (Path = 'base') and (Want <> rsTourNothing) and (Have <> rsTourNothing) then
    Result := Format(rsTourDiffBase, [Name, Want, Have])
  else
    Result := Format(rsTourDiffMember, [Name, Member, Want, Have]);
end;

// The first way Lines differ from Expected, as a message; '' when they match
function ShapeDifference(const Name: string; const Expected, Lines: TShapeLines; Match: TTourMatch): string;
var
  Want, Have: TShapeLine;
  Value: string;
begin
  for Want in Expected do
  begin
    if (Match = tmKind) and not Want.Structural then
      Continue;
    if FindLine(Lines, Want.Path, Have) then
      Value := Have.Value
    else
      Value := rsTourNothing;
    if not SameText(Value, Want.Value) then
      Exit(MemberDifference(Name, Want.Path, Want.Member, Want.Value, Value));
  end;
  for Have in Lines do
    if ((Match = tmAll) or Have.Structural) and not FindLine(Expected, Have.Path, Want) then
      Exit(Format(rsTourDiffMember, [Name, Have.Member, rsTourNothing, Have.Value]));
  Result := '';
end;

// How the user's object differs from the reference's; '' when it matches
function ObjectDifference(Reference, Pattern: TPattern; Expected, Actual: TDraftObject; Match: TTourMatch): string;
var
  ExpectedType, ActualType: string;
  ExpectedLines, ActualLines: TShapeLines;
begin
  ExpectedLines := ObjectShape(Reference, Expected, ExpectedType);
  ActualLines := ObjectShape(Pattern, Actual, ActualType);
  if ExpectedType <> ActualType then
    Exit(Format(rsTourDiffType, [Expected.DisplayName, TypeTitle(ExpectedType), TypeTitle(ActualType)]));
  Result := ShapeDifference(Expected.DisplayName, ExpectedLines, ActualLines, Match);
end;

function MaterialShape(Material: TPatternMaterial): TShapeLines;
var
  Data: TJSONObject;
  Index: integer;
  Line: TShapeLine;
begin
  Result := nil;
  Data := PatternMaterialToJSON(Material);
  try
    for Index := 0 to Data.Count - 1 do
      if (Data.Names[Index] <> 'id') and (Data.Names[Index] <> 'name') then
      begin
        Line.Path := Data.Names[Index];
        Line.Member := Line.Path;
        Line.Value := Data.Items[Index].AsString;
        Line.Structural := False;
        Insert(Line, Result, Length(Result));
      end;
  finally
    FreeAndNil(Data);
  end;
end;

function PatternDifferences(Expected, Actual: TPattern): TStringArray;
var
  Index: integer;
  Name, Message: string;
  Found: TDraftObject;
  Variable: TVariable;
  Material: TPatternMaterial;

  procedure Add(const Text: string);
  begin
    if Text <> '' then
      Insert(Text, Result, Length(Result));
  end;

begin
  Result := nil;
  for Index := 0 to Expected.ObjectCount - 1 do
  begin
    Name := Expected.Objects[Index].DisplayName;
    Found := Actual.FindObject(Name);
    if Assigned(Found) then
      Add(ObjectDifference(Expected, Actual, Expected.Objects[Index], Found, tmAll))
    else
      Add(Format(rsTourNotThere, [Name]));
  end;
  for Index := 0 to Actual.ObjectCount - 1 do
    if not Assigned(Expected.FindObject(Actual.Objects[Index].DisplayName)) then
      Add(Format(rsTourNotExpected, [Actual.Objects[Index].DisplayName]));
  for Index := 0 to Expected.VariableCount - 1 do
  begin
    Name := Expected.Variables[Index].Name;
    Variable := Actual.FindVariable(Name);
    if not Assigned(Variable) then
      Add(Format(rsTourNotThere, [Name]))
    else if not SameText(FormulaShape(Expected, Expected.Variables[Index].Formula.StoredText),
      FormulaShape(Actual, Variable.Formula.StoredText)) then
      Add(Format(rsTourDiffMember, [Name, rsTourFormula, FormulaShape(Expected, Expected.Variables[Index].Formula.StoredText),
        FormulaShape(Actual, Variable.Formula.StoredText)]));
  end;
  for Index := 0 to Actual.VariableCount - 1 do
    if not Assigned(Expected.FindVariable(Actual.Variables[Index].Name)) then
      Add(Format(rsTourNotExpected, [Actual.Variables[Index].Name]));
  for Index := 0 to Expected.MaterialCount - 1 do
  begin
    Name := Expected.Materials[Index].Name;
    Material := Actual.FindMaterialNamed(Name);
    if Assigned(Material) then
    begin
      Message := ShapeDifference(Name, MaterialShape(Expected.Materials[Index]), MaterialShape(Material), tmAll);
      Add(Message);
    end
    else
      Add(Format(rsTourNotThere, [Name]));
  end;
  for Index := 0 to Actual.MaterialCount - 1 do
    if not Assigned(Expected.FindMaterialNamed(Actual.Materials[Index].Name)) then
      Add(Format(rsTourNotExpected, [Actual.Materials[Index].Name]));
end;

{ TTourRunner }

procedure TTourActor.StopTool;
begin
  HasStart := False;
  Start := Default(TSnap);
  Curve := '';
end;

constructor TTourRunner.Create(ATour: TTour; ACaller: TTourCaller);
begin
  inherited Create;
  FTour := ATour;
  FCaller := ACaller;
  FStepIndex := -1;
  FActor := TTourActor.Create;
end;

destructor TTourRunner.Destroy;
begin
  FreeAndNil(FBefore);
  FreeAndNil(FAfter);
  FreeAndNil(FBeforeActor);
  FreeAndNil(FAfterActor);
  FreeAndNil(FActor);
  inherited Destroy;
end;

// A new pattern in the tour's unit, or a copy of the pattern the tour starts
// from, with its measurement set, if it has one, held in memory under the
// file name the tour gives
function TTourRunner.StartPattern(Document: TPatternDocument; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  if FTour.PatternText = '' then
    Document.NewPattern(FTour.Units)
  else if not Document.LoadFromText(FTour.PatternText, ErrorMessage) then
    Exit(False);
  Result := (FTour.MeasurementText = '') or Document.UseMeasurementsText(FTour.MeasurementText, FTour.MeasurementFile,
    ErrorMessage);
end;

function TTourRunner.NewReference: TPatternDocument;
var
  Err: string;
begin
  Result := TPatternDocument.Create;
  // The tour's pattern and set loaded when the tour did, so they load again
  // here; were they to fail, the steps that use them fail with their own message
  StartPattern(Result, Err);
end;

function TourTargetPlace(Pattern: TPattern; const Target: TTourTarget; out Place: TVec2): boolean;
var
  Found: TDraftObject;
  Bounds: TRect2;
begin
  Place := Vec2(0, 0);
  if Target.Kind <> ttObject then
    Exit(False);
  Found := Pattern.FindObject(Target.Name);
  Result := Assigned(Found) and ObjectsBounds(Pattern, [Found.Key], Bounds);
  if Result then
    Place := Vec2((Bounds.MinX + Bounds.MaxX) / 2, (Bounds.MinY + Bounds.MaxY) / 2);
end;

function TourPlaceAt(Pattern: TPattern; const Place: TTourPlace; out At: TVec2; out ErrorMessage: string): boolean;
var
  Found: TDraftObject;
  Edge: TEdgeObject;
  Scale: double;
begin
  At := Vec2(0, 0);
  ErrorMessage := '';
  Scale := MILLIMETRES_PER_UNIT[Pattern.Units];
  if Place.Kind = tpAt then
  begin
    At := Vec2(Place.DX * Scale, Place.DY * Scale);
    Exit(True);
  end;
  Found := Pattern.FindObject(Place.Name);
  if Place.Kind = tpAlong then
  begin
    if not (Found is TEdgeObject) then
    begin
      ErrorMessage := Format(rsTourNoEdge, [Place.Name]);
      Exit(False);
    end;
    Edge := TEdgeObject(Found);
    At := Edge.PointAtLength(Place.At * Edge.Length);
    Exit(True);
  end;
  if not (Found is TPointObject) then
  begin
    ErrorMessage := Format(rsTourNoPoint, [Place.Name]);
    Exit(False);
  end;
  At := TPointObject(Found).Position;
  if Place.Kind = tpFrom then
    At := Vec2(At.X + Place.DX * Scale, At.Y + Place.DY * Scale);
  Result := True;
end;

function RoleNamed(const Name: string): TEdgeRole;
var
  Role: TEdgeRole;
begin
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
    if EDGE_ROLE_NAMES[Role] = Name then
      Exit(Role);
  Result := erOutline;
end;

function CommandNamed(const Name: string; out Command: TSelectionCommand): boolean;
var
  Candidate: TSelectionCommand;
begin
  for Candidate := Low(TSelectionCommand) to High(TSelectionCommand) do
    if SELECTION_COMMAND_NAMES[Candidate] = Name then
    begin
      Command := Candidate;
      Exit(True);
    end;
  Command := Low(TSelectionCommand);
  Result := False;
end;

// The window follows an edit: what it selects is selected
procedure FollowEdit(Actor: TTourActor; const Edit: TSelectionEdit);
begin
  if Edit.Done and Edit.Reselect then
    Actor.UI.Selection := Copy(Edit.Selection);
end;

function TTourRunner.DoSet(Document: TPatternDocument; Actor: TTourActor; const Action: TTourAction;
  out ErrorMessage: string): boolean;
var
  Node: TEvalNode;
  Row: TPropertyRow;
  Found: boolean;
  Index, ErrorPos: integer;
  Number: double;
begin
  ErrorMessage := '';
  if Length(Actor.UI.Selection) <> 1 then
  begin
    ErrorMessage := rsTourOneSelected;
    Exit(False);
  end;
  Node := Document.Pattern.FindNode(Actor.UI.Selection[0]);
  if not Assigned(Node) then
  begin
    ErrorMessage := rsTourOneSelected;
    Exit(False);
  end;
  Found := False;
  Row := Default(TPropertyRow);
  for Row in PropertyRows(Document.Pattern, Node) do
    if (Row.Id = Action.Name) and Row.Enabled then
    begin
      Found := True;
      Break;
    end;
  // Only rows the user types into or chooses from: never a button, text to
  // read or a problem
  if not Found or not (Row.Kind in [prkName, prkFormula, prkChoice, prkCheck, prkNumber, prkLongText, prkFont, prkColor]) then
  begin
    ErrorMessage := Format(rsTourNoRow, [Node.DisplayName, Action.Name]);
    Exit(False);
  end;
  case Row.Kind of
    prkName: Result := CommitPropertyField(Document, Node, '', Action.Value, ErrorMessage, ErrorPos);
    prkFormula: Result := CommitPropertyField(Document, Node, Row.Field, Action.Value, ErrorMessage, ErrorPos);
    prkChoice:
    begin
      Index := High(Row.Choices);
      while (Index >= 0) and not SameText(Row.Choices[Index], Action.Value) do
        Dec(Index);
      if Index < 0 then
      begin
        ErrorMessage := Format(rsTourNoChoice, [Action.Value]);
        Exit(False);
      end;
      Result := CommitPropertyRow(Document, Node, Row.Id, Index, ErrorMessage);
    end;
    prkCheck: Result := CommitPropertyRow(Document, Node, Row.Id, Ord(SameText(Action.Value, 'true')), ErrorMessage);
    prkNumber:
    begin
      if not TextToFiniteFloat(Action.Value, Number) then
      begin
        ErrorMessage := Format(rsTourNotANumber, [Action.Value]);
        Exit(False);
      end;
      Result := CommitPropertyNumber(Document, Node, Row.Id, Number, ErrorMessage);
    end;
    else
      Result := CommitPropertyText(Document, Node, Row.Id, Action.Value, ErrorMessage);
  end;
end;

function TTourRunner.DoItem(Document: TPatternDocument; Actor: TTourActor; const Action: TTourAction;
  out ErrorMessage: string): boolean;
var
  Params: TJSONObject;
  At: TVec2;
  Click: TToolClick;
  Edit: TSelectionEdit;
  EndKey, Name: string;
  Found: TDraftObject;
  Command: TSelectionCommand;
begin
  ErrorMessage := '';
  Result := True;
  case Action.Kind of
    taCall:
    begin
      if Assigned(Action.Params) then
        Params := Action.Params
      else
        Params := TJSONObject.Create;
      try
        Result := FCaller.Call(Document, Action.Method, Params, ErrorMessage);
      finally
        if Params <> Action.Params then
          FreeAndNil(Params);
      end;
      Exit;
    end;
    taChoose:
    begin
      Actor.UI.Tool := Action.Name;
      Actor.StopTool;
      Exit;
    end;
    taOpen:
    begin
      Actor.UI.Tab := Action.Name;
      Exit;
    end;
    taDrawAs:
    begin
      Actor.UI.DrawAs := Action.Name;
      Exit;
    end;
    taSelect:
    begin
      Actor.UI.Selection := nil;
      for Name in Action.Names do
      begin
        Found := Document.Pattern.FindObject(Name);
        if not Assigned(Found) then
        begin
          ErrorMessage := Format(rsTourNoObject, [Name]);
          Exit(False);
        end;
        Insert(Found.Key, Actor.UI.Selection, Length(Actor.UI.Selection));
      end;
      Exit;
    end;
    // Below, changing the pattern. A row is typed into on the Properties
    // tab, so the window follows to it, as the user would have it open
    taSet: Actor.UI.Tab := TOUR_TAB_NAMES[0];
    taClick, taDrag, taCommand: ;
  end;
  // What follows changes the pattern, labelled as the tour's
  Document.ChangePrefix := rsTourChangePrefix;
  try
    case Action.Kind of
      taClick:
      begin
        if not TourPlaceAt(Document.Pattern, Action.Place, At, ErrorMessage) then
          Exit(False);
        if not InNames(Actor.UI.Tool, CLICK_TOOL_NAMES) then
        begin
          ErrorMessage := Format(rsTourNotClickTool, [Actor.UI.Tool]);
          Exit(False);
        end;
        if (Action.Name <> '') and (Actor.UI.Tool <> 'point') then
        begin
          ErrorMessage := rsTourBaseTool;
          Exit(False);
        end;
        Click := Default(TToolClick);
        Click.Tool := Actor.UI.Tool;
        Click.Role := RoleNamed(Actor.UI.DrawAs);
        Click.At := At;
        Click.Radius := TOUR_SNAP_RADIUS;
        // A two-click tool's first click only starts it
        if IsTwoClickTool(Click.Tool) and not Actor.HasStart then
        begin
          Actor.HasStart := True;
          Actor.Start := FindSnap(Document.Pattern, At, TOUR_SNAP_RADIUS);
          Actor.StartAt := At;
          Exit;
        end;
        Click.HasStart := Actor.HasStart;
        Click.Start := Actor.Start;
        Click.StartAt := Actor.StartAt;
        if Action.Shift and (Click.Tool = 'curve') then
          Click.ExtendCurve := Actor.Curve;
        // The point chosen in the snap ring; refused where it is not one
        if Action.Name <> '' then
        begin
          Found := Document.Pattern.FindObject(Action.Name);
          if not (Found is TPointObject) then
          begin
            ErrorMessage := Format(rsTourNoBase, [Action.Name]);
            Exit(False);
          end;
          Click.Base := Found.Key;
        end;
        Edit := ToolClickStep(Document, Click, EndKey);
        if not Edit.Done then
        begin
          ErrorMessage := Edit.Message;
          if ErrorMessage = '' then
            ErrorMessage := rsTourClickNothing;
          Exit(False);
        end;
        FollowEdit(Actor, Edit);
        // The Line and Curve tools carry on from where the edge ended
        if (EndKey <> '') and Assigned(Document.Pattern.FindNode(EndKey)) then
        begin
          Actor.StartAt := TPointObject(Document.Pattern.FindNode(EndKey)).Position;
          Actor.Start := FindSnap(Document.Pattern, Actor.StartAt, TOUR_SNAP_RADIUS);
          if Click.Tool = 'curve' then
            Actor.Curve := Edit.Selection[0];
        end
        else
          Actor.StopTool;
      end;
      taDrag:
      begin
        if Actor.UI.Tool <> 'point' then
        begin
          ErrorMessage := rsTourDragTool;
          Exit(False);
        end;
        Found := Document.Pattern.FindObject(Action.Name);
        if not (Found is TPointObject) then
        begin
          ErrorMessage := Format(rsTourNoPoint, [Action.Name]);
          Exit(False);
        end;
        if not TourPlaceAt(Document.Pattern, Action.Place, At, ErrorMessage) then
          Exit(False);
        Edit := RebasePointStep(Document, Found.Key, FindDropSnap(Document.Pattern, At, TOUR_SNAP_RADIUS, Found.Key));
        if not Edit.Done then
        begin
          ErrorMessage := Edit.Message;
          Exit(False);
        end;
        FollowEdit(Actor, Edit);
      end;
      taCommand:
      begin
        if not CommandNamed(Action.Name, Command) then
        begin
          ErrorMessage := Format(rsTourNoCommand, [Action.Name]);
          Exit(False);
        end;
        Edit := RunSelectionCommand(Document, Actor.UI.Selection, Command, RoleNamed(Actor.UI.DrawAs));
        if not Edit.Done then
        begin
          ErrorMessage := Edit.Message;
          Exit(False);
        end;
        FollowEdit(Actor, Edit);
      end;
      taSet: Result := DoSet(Document, Actor, Action, ErrorMessage);
      // Done above, changing only the window
      taCall, taChoose, taOpen, taSelect, taDrawAs: ;
    end;
  finally
    Document.ChangePrefix := '';
  end;
end;

function TTourRunner.RunStep(Document: TPatternDocument; Actor: TTourActor; Index: integer; out ErrorMessage: string): boolean;
var
  Action: TTourAction;
  Reason: string;
begin
  ErrorMessage := '';
  for Action in FTour.Steps[Index].Actions do
    if not DoItem(Document, Actor, Action, Reason) then
    begin
      ErrorMessage := Format(rsTourCallFailed, [FTour.Steps[Index].Id, Reason]);
      Actor.StopTool;
      Exit(False);
    end;
  // The step's end stops the Line or Curve tool
  Actor.StopTool;
  Result := True;
end;

function TTourRunner.ReplayWith(Document: TPatternDocument; Actor: TTourActor; Index: integer; out ErrorMessage: string): boolean;
var
  Earlier: integer;
begin
  if not StartPattern(Document, ErrorMessage) then
    Exit(False);
  Actor.UI := Default(TTourUIState);
  Actor.StopTool;
  for Earlier := 0 to Index - 1 do
    if not RunStep(Document, Actor, Earlier, ErrorMessage) then
      Exit(False);
  Result := True;
end;

function TTourRunner.Replay(Document: TPatternDocument; Index: integer; out ErrorMessage: string): boolean;
begin
  Result := ReplayWith(Document, FActor, Index, ErrorMessage);
end;

function TTourRunner.ShownUI: TTourUIState;
begin
  Result := FActor.UI;
end;

function TTourRunner.GoToStep(Index: integer; out ErrorMessage: string): boolean;
begin
  if (Index < 0) or (Index > High(FTour.Steps)) then
  begin
    ErrorMessage := Format(rsTourNoStep, [Index + 1]);
    Exit(False);
  end;
  FreeAndNil(FBefore);
  FreeAndNil(FAfter);
  FreeAndNil(FBeforeActor);
  FreeAndNil(FAfterActor);
  FStepIndex := -1;
  FBefore := NewReference;
  FAfter := NewReference;
  FBeforeActor := TTourActor.Create;
  FAfterActor := TTourActor.Create;
  Result := ReplayWith(FBefore, FBeforeActor, Index, ErrorMessage) and ReplayWith(FAfter, FAfterActor, Index, ErrorMessage) and
    RunStep(FAfter, FAfterActor, Index, ErrorMessage);
  if Result then
    FStepIndex := Index;
end;

function TTourRunner.Next(out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  if (FStepIndex < 0) or IsLastStep then
    Exit(GoToStep(FStepIndex + 1, ErrorMessage));
  // Each reference takes one step more
  Result := RunStep(FBefore, FBeforeActor, FStepIndex, ErrorMessage) and RunStep(FAfter, FAfterActor, FStepIndex + 1, ErrorMessage);
  if Result then
    Inc(FStepIndex)
  else
    FStepIndex := -1;
end;

function TTourRunner.IsLastStep: boolean;
begin
  Result := FStepIndex = High(FTour.Steps);
end;

function TTourRunner.GetStep: TTourStep;
begin
  Result := FTour.Steps[FStepIndex];
end;

function TTourRunner.GetReference: TPattern;
begin
  Result := FAfter.Pattern;
end;

function TTourRunner.CheckObjects(Pattern: TPattern; const Wait: TTourWait; out Check: TTourCheck): boolean;
var
  Name: string;
  Expected, Actual: TDraftObject;
begin
  Check := Default(TTourCheck);
  Result := True;
  for Name in Wait.Names do
  begin
    Expected := Reference.FindObject(Name);
    Actual := Pattern.FindObject(Name);
    if not Assigned(Expected) or not Assigned(Actual) then
      Exit(False);
    Check.Message := ObjectDifference(Reference, Pattern, Expected, Actual, Wait.Match);
    if Check.Message <> '' then
    begin
      Check.Status := tsDiffers;
      Exit(False);
    end;
  end;
end;

function TTourRunner.CheckVariables(Pattern: TPattern; const Wait: TTourWait; out Check: TTourCheck): boolean;
var
  Name, Want, Have: string;
  Expected, Actual: TVariable;
begin
  Check := Default(TTourCheck);
  Result := True;
  for Name in Wait.Names do
  begin
    Expected := Reference.FindVariable(Name);
    Actual := Pattern.FindVariable(Name);
    if not Assigned(Expected) or not Assigned(Actual) then
      Exit(False);
    if Wait.Match = tmKind then
      Continue;
    Want := FormulaShape(Reference, Expected.Formula.StoredText);
    Have := FormulaShape(Pattern, Actual.Formula.StoredText);
    if not SameText(Want, Have) then
    begin
      Check.Status := tsDiffers;
      Check.Message := Format(rsTourDiffMember, [Expected.DisplayName, rsTourFormula, Want, Have]);
      Exit(False);
    end;
  end;
end;

function TTourRunner.CheckMaterials(Pattern: TPattern; const Wait: TTourWait; out Check: TTourCheck): boolean;
var
  Name: string;
  Expected, Actual: TPatternMaterial;
begin
  Check := Default(TTourCheck);
  Result := True;
  for Name in Wait.Names do
  begin
    Expected := Reference.FindMaterialNamed(Name);
    Actual := Pattern.FindMaterialNamed(Name);
    if not Assigned(Expected) or not Assigned(Actual) then
      Exit(False);
    if Wait.Match = tmKind then
      Continue;
    Check.Message := ShapeDifference(Expected.Name, MaterialShape(Expected), MaterialShape(Actual), tmAll);
    if Check.Message <> '' then
    begin
      Check.Status := tsDiffers;
      Exit(False);
    end;
  end;
end;

function TTourRunner.Check(Document: TPatternDocument; const UI: TTourUIState): TTourCheck;
var
  Wait: TTourWait;
  Name, Key: string;
  Selected: TStringList;
  Done: boolean;
begin
  Result := Default(TTourCheck);
  if FStepIndex < 0 then
    Exit;
  Wait := Step.Wait;
  Done := False;
  case Wait.Kind of
    twNext: ;
    twTool: Done := UI.Tool = Wait.Name;
    twTab: Done := UI.Tab = Wait.Name;
    twSelect:
    begin
      Selected := TStringList.Create;
      try
        Selected.CaseSensitive := False;
        for Key in UI.Selection do
          Selected.Add(KeyName(Document.Pattern, Key));
        Done := Selected.Count = Length(Wait.Names);
        for Name in Wait.Names do
          Done := Done and (Selected.IndexOf(Name) >= 0);
      finally
        FreeAndNil(Selected);
      end;
    end;
    twObjects: Done := CheckObjects(Document.Pattern, Wait, Result);
    twVariables: Done := CheckVariables(Document.Pattern, Wait, Result);
    twMaterials: Done := CheckMaterials(Document.Pattern, Wait, Result);
  end;
  if Done then
    Result.Status := tsDone;
end;

function TTourRunner.MatchesBefore(Document: TPatternDocument; out ErrorMessage: string): boolean;
var
  Index: integer;
  Expected: TDraftObject;
  Actual: TDraftObject;
  Pattern: TPattern;
begin
  ErrorMessage := '';
  Pattern := Document.Pattern;
  for Index := 0 to FBefore.Pattern.VariableCount - 1 do
    if not Assigned(Pattern.FindVariable(FBefore.Pattern.Variables[Index].Name)) then
    begin
      ErrorMessage := Format(rsTourMissing, [FBefore.Pattern.Variables[Index].DisplayName]);
      Exit(False);
    end;
  for Index := 0 to FBefore.Pattern.MaterialCount - 1 do
    if not Assigned(Pattern.FindMaterialNamed(FBefore.Pattern.Materials[Index].Name)) then
    begin
      ErrorMessage := Format(rsTourMissing, [FBefore.Pattern.Materials[Index].Name]);
      Exit(False);
    end;
  for Index := 0 to FBefore.Pattern.ObjectCount - 1 do
  begin
    Expected := FBefore.Pattern.Objects[Index];
    Actual := Pattern.FindObject(Expected.DisplayName);
    if not Assigned(Actual) then
    begin
      ErrorMessage := Format(rsTourMissing, [Expected.DisplayName]);
      Exit(False);
    end;
    if ObjectDifference(FBefore.Pattern, Pattern, Expected, Actual, tmKind) <> '' then
    begin
      ErrorMessage := Format(rsTourDiffersBefore, [Expected.DisplayName]);
      Exit(False);
    end;
  end;
  Result := True;
end;

function TTourRunner.ShowMe(Document: TPatternDocument; const UI: TTourUIState; out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  if FStepIndex < 0 then
    Exit(False);
  BeginShowMe(UI);
  Result := RunStep(Document, FActor, FStepIndex, ErrorMessage);
end;

// The tool and Draw as are the tour's, as the reference has them, so Show me
// makes what the step checks for; the tab and selection are the window's,
// the selection's keys being the user's pattern's
procedure TTourRunner.BeginShowMe(const UI: TTourUIState);
begin
  if Assigned(FBeforeActor) then
    FActor.UI := FBeforeActor.UI
  else
    FActor.UI := UI;
  FActor.UI.Tab := UI.Tab;
  FActor.UI.Selection := UI.Selection;
  FActor.StopTool;
end;

function TTourRunner.ActionPlace(Document: TPatternDocument; Index: integer; out At: TVec2): boolean;
var
  Action: TTourAction;
  Err: string;
begin
  At := Vec2(0, 0);
  if (FStepIndex < 0) or (Index < 0) or (Index > High(Step.Actions)) then
    Exit(False);
  Action := Step.Actions[Index];
  Result := (Action.Kind in [taClick, taDrag]) and TourPlaceAt(Document.Pattern, Action.Place, At, Err);
end;

function TTourRunner.DoAction(Document: TPatternDocument; Index: integer; out ErrorMessage: string): boolean;
var
  Reason: string;
begin
  ErrorMessage := '';
  if (FStepIndex < 0) or (Index < 0) or (Index > High(Step.Actions)) then
  begin
    ErrorMessage := Format(rsTourNoStep, [Index + 1]);
    Exit(False);
  end;
  Result := DoItem(Document, FActor, Step.Actions[Index], Reason);
  if not Result then
  begin
    ErrorMessage := Format(rsTourCallFailed, [Step.Id, Reason]);
    FActor.StopTool;
  end;
end;

procedure TTourRunner.EndShowMe;
begin
  FActor.StopTool;
end;

function IsCommandName(const Name: string): boolean;
var
  Command: TSelectionCommand;
  Kind: TTransformKind;
  View: TPieceViewCommand;
begin
  for Command := Low(TSelectionCommand) to High(TSelectionCommand) do
    if SELECTION_COMMAND_NAMES[Command] = Name then
      Exit(True);
  for Kind := Low(TTransformKind) to High(TTransformKind) do
    if TRANSFORM_KIND_NAMES[Kind] = Name then
      Exit(True);
  for View := Low(TPieceViewCommand) to High(TPieceViewCommand) do
    if PIECE_VIEW_NAMES[View] = Name then
      Exit(True);
  Result := InNames(Name, OTHER_COMMANDS);
end;

// Whether any of the step's items changes the pattern
function ChangesPattern(const Step: TTourStep): boolean;
var
  Action: TTourAction;
begin
  for Action in Step.Actions do
    if Action.Kind in [taCall, taClick, taDrag, taCommand, taSet] then
      Exit(True);
  Result := False;
end;

function TourProgressView(ATour: TTour; const Progress: TTourProgress): TTourProgressView;
var
  Index: integer;
begin
  Result.ContinueAt := -1;
  Index := -1;
  if Progress.Step <> '' then
    Index := ATour.IndexOfStep(Progress.Step);
  if (Index > 0) and (Index < High(ATour.Steps)) then
  begin
    Result.Text := Format(rsTourAtStep, [Index + 1, Length(ATour.Steps)]);
    Result.ContinueAt := Index;
  end
  else if Progress.Finished or ((Index >= 0) and (Index = High(ATour.Steps))) then
    Result.Text := rsTourFinishedState
  else
    Result.Text := rsTourNotStarted;
end;

function TourSpeedDelay(BaseMs, Speed: integer): integer;
begin
  Speed := EnsureRange(Speed, TOUR_SPEED_MIN, TOUR_SPEED_MAX);
  Result := Round(BaseMs * Power(4, (TOUR_SPEED_DEFAULT - Speed) / (TOUR_SPEED_MAX - TOUR_SPEED_DEFAULT)));
end;

function PlaceTourBubble(const Target: TRect; const Size, Window: TSize; Gap, Margin: integer;
  out Side: TTourBubbleSide): TPoint;

  function ClampX(X: integer): integer;
  begin
    Result := Max(Margin, Min(X, Window.cx - Size.cx - Margin));
  end;

  function ClampY(Y: integer): integer;
  begin
    Result := Max(Margin, Min(Y, Window.cy - Size.cy - Margin));
  end;

var
  MiddleX, MiddleY: integer;
begin
  MiddleX := (Target.Left + Target.Right) div 2;
  MiddleY := (Target.Top + Target.Bottom) div 2;
  if Target.Right + Gap + Size.cx + Margin <= Window.cx then
  begin
    Side := tbsLeft;
    Result := Point(ClampX(Target.Right + Gap), ClampY(MiddleY - Size.cy div 2));
  end
  else if Target.Left - Gap - Size.cx >= Margin then
  begin
    Side := tbsRight;
    Result := Point(ClampX(Target.Left - Gap - Size.cx), ClampY(MiddleY - Size.cy div 2));
  end
  else if Target.Bottom + Gap + Size.cy + Margin <= Window.cy then
  begin
    Side := tbsTop;
    Result := Point(ClampX(MiddleX - Size.cx div 2), Target.Bottom + Gap);
  end
  else
  begin
    Side := tbsBottom;
    Result := Point(ClampX(MiddleX - Size.cx div 2), ClampY(Target.Top - Gap - Size.cy));
  end;
end;

function CheckTourControls(ATour: TTour; out ErrorMessage: string): boolean;
var
  Step: TTourStep;
  Action: TTourAction;
  Command: TSelectionCommand;

// A step's point, or what its picture frames
  procedure CheckTarget(const Id: string; const Target: TTourTarget);
  begin
    case Target.Kind of
      ttTool:
        if not InNames(Target.Name, CANVAS_TOOL_NAMES) then
          ErrorMessage := Format(rsTourUnknownTool, [Id, Target.Name]);
      ttTab:
        if not InNames(Target.Name, TOUR_TAB_NAMES) then
          ErrorMessage := Format(rsTourUnknownTab, [Id, Target.Name]);
      ttCommand:
        if not IsCommandName(Target.Name) then
          ErrorMessage := Format(rsTourUnknownCommand, [Id, Target.Name]);
      // A row depends on the object, and an object on the pattern
      ttNone, ttDrawAs, ttProperty, ttObject: ;
    end;
  end;

begin
  ErrorMessage := '';
  for Step in ATour.Steps do
  begin
    CheckTarget(Step.Id, Step.Point);
    CheckTarget(Step.Id, Step.Picture.Target);
    case Step.Wait.Kind of
      twTool:
        if not InNames(Step.Wait.Name, CANVAS_TOOL_NAMES) then
          ErrorMessage := Format(rsTourUnknownTool, [Step.Id, Step.Wait.Name]);
      twTab:
        if not InNames(Step.Wait.Name, TOUR_TAB_NAMES) then
          ErrorMessage := Format(rsTourUnknownTab, [Step.Id, Step.Wait.Name]);
      twNext:
        if ChangesPattern(Step) then
          ErrorMessage := Format(rsTourWaitsForNext, [Step.Id]);
      // Checked by CheckTourNames, against what the tour's calls make
      twSelect, twObjects, twVariables, twMaterials: ;
    end;
    for Action in Step.Actions do
      case Action.Kind of
        taChoose:
          if not InNames(Action.Name, CANVAS_TOOL_NAMES) then
            ErrorMessage := Format(rsTourUnknownTool, [Step.Id, Action.Name]);
        taOpen:
          if not InNames(Action.Name, TOUR_TAB_NAMES) then
            ErrorMessage := Format(rsTourUnknownTab, [Step.Id, Action.Name]);
        // Only the selection's commands: never File, Edit or View
        taCommand:
          if not CommandNamed(Action.Name, Command) then
            ErrorMessage := Format(rsTourUnknownCommand, [Step.Id, Action.Name]);
        taDrawAs:
          if not InNames(Action.Name, EDGE_ROLE_NAMES) then
            ErrorMessage := Format(rsTourUnknownRole, [Step.Id, Action.Name]);
        // Done on the reference by CheckTourNames, which checks their names
        taCall, taSelect, taClick, taDrag, taSet: ;
      end;
    if ErrorMessage <> '' then
      Exit(False);
  end;
  Result := True;
end;

function CheckTourNames(ATour: TTour; Caller: TTourCaller; out ErrorMessage: string): boolean;
var
  Runner: TTourRunner;
  Index: integer;
  Step: TTourStep;
  Name: string;
  Made: boolean;
begin
  if not CheckTourControls(ATour, ErrorMessage) then
    Exit(False);
  // What each step waits for is made by then
  Runner := TTourRunner.Create(ATour, Caller);
  try
    for Index := 0 to High(ATour.Steps) do
    begin
      if Index = 0 then
        Result := Runner.GoToStep(0, ErrorMessage)
      else
        Result := Runner.Next(ErrorMessage);
      if not Result then
        Exit;
      Step := ATour.Steps[Index];
      for Name in Step.Wait.Names do
      begin
        case Step.Wait.Kind of
          twVariables: Made := Assigned(Runner.Reference.FindVariable(Name));
          twMaterials: Made := Assigned(Runner.Reference.FindMaterialNamed(Name));
          else
            Made := Assigned(Runner.Reference.FindObject(Name));
        end;
        if not Made then
        begin
          ErrorMessage := Format(rsTourNotMade, [Step.Id, Name]);
          Exit(False);
        end;
      end;
    end;
  finally
    FreeAndNil(Runner);
  end;
  Result := True;
end;

end.
