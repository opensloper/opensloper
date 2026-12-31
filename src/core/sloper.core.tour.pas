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

// Tour files (.tour.json): a guided tour of the Design app, as data. Each step
// says something, points at a named tool, tab, field or object, waits for the
// user to do something, and lists the API calls Show me makes. Loading checks
// the file's shape only; the names of tools, tabs and rows are checked by the
// tour runner, and the methods by the API's allowlist. Described in the design
// under Tours. No LCL dependency.
unit Sloper.Core.Tour;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpjson, Sloper.Core.Units;

const
  TOUR_FORMAT = 'tour';
  TOUR_VERSION = 1;
  TOUR_EXTENSION = '.tour.json';

  // Limits on what a tour file may hold, so a file made to cannot make the
  // app slow or its bubble unreadable
  TOUR_MAX_STEPS = 500;
  TOUR_MAX_CALLS = 200;
  // The furthest a place may be from the point it is given from, in the
  // pattern's unit
  TOUR_MAX_OFFSET = 10000;
  TOUR_MAX_NAMES = 200;
  TOUR_MAX_TEXT = 2000;
  TOUR_MAX_LINE = 200;
  // A step's other guide pages, and their labels' length
  TOUR_MAX_MORE = 3;
  TOUR_MAX_LABEL = 60;
  // The room round what a step's picture frames, in CSS pixels
  TOUR_PICTURE_MARGIN = 120;
  TOUR_MAX_MARGIN = 400;

  // Show me's speed, in per cent, kept in the settings: the default is the
  // pace Show me always had; the Tour panel moves it in steps
  TOUR_SPEED_MIN = 0;
  TOUR_SPEED_MAX = 100;
  TOUR_SPEED_DEFAULT = 50;
  TOUR_SPEED_STEP = 10;

type
  // What a bubble points at
  TTourTargetKind = (ttNone, ttTool, ttCommand, ttTab, ttProperty, ttDrawAs, ttObject);

  TTourTarget = record
    Kind: TTourTargetKind;
    // The tool, command, tab, row or object; empty for ttNone and ttDrawAs
    Name: string;
  end;

  // What ends a step
  TTourWaitKind = (twNext, twTool, twTab, twSelect, twObjects, twVariables, twMaterials);
  // How objects are compared with the reference: all also compares formulas
  TTourMatch = (tmAll, tmKind);

  TTourWait = record
    Kind: TTourWaitKind;
    // The tool or tab, for twTool and twTab
    Name: string;
    // The objects, variables or materials, for the others but twNext
    Names: TStringArray;
    Match: TTourMatch;
  end;

  // What one item of a step's do does: an Automation API call, or what the
  // user would do in the window
  TTourActionKind = (
    taCall,      // an API call: Method and Params
    taChoose,    // chooses the canvas tool Name
    taOpen,      // shows the side panel's tab Name
    taSelect,    // selects Names, and no others
    taClick,     // clicks at Place with the chosen tool, Shift held when Shift
    taDrag,      // drags the point Name with the chosen tool and drops it at Place
    taCommand,   // runs the selection command Name
    taSet,       // types Value into the row Name of the one selected object
    taDrawAs);   // chooses the role Name in the Draw as box

  // Where a click or a drop goes, from the names of the pattern
  TTourPlaceKind = (
    tpOn,      // on the point Name
    tpFrom,    // DX across and DY down from the point Name, in the pattern's unit
    tpAlong,   // on the edge Name, At of the way along from its start
    tpAt);     // at DX across and DY down in the pattern, in its unit: open space

  TTourPlace = record
    Kind: TTourPlaceKind;
    Name: string;
    DX, DY, At: double;
  end;

  TTourAction = record
    Kind: TTourActionKind;
    Method: string;
    // Owned by the tour; nil for a call with no parameters
    Params: TJSONObject;
    // The tool, tab, command, role or dragged point named; a click's base,
    // the point a Point tool click is measured from, '' for the nearest
    Name: string;
    Names: TStringArray;
    Place: TTourPlace;
    Shift: boolean;
    Value: string;
  end;
  TTourActionArray = array of TTourAction;

  // Another page of the user guide a step offers, as design/shaping.md at
  // its heading rounded-corners
  TTourLink = record
    Page: string;
    // A heading's anchor on the page, or '' for its top
    Anchor: string;
    Caption: string;
  end;
  TTourLinkArray = array of TTourLink;

  // When a step's picture is taken: as the step begins, with the bubble, or
  // after Show me, without it
  TTourPictureWhen = (pwStart, pwDone);

  // A picture of the web app at a step, for its tutorial page, made by
  // opensloper-make.sh docs --pictures. The apps ignore it
  TTourPicture = record
    // The file under docs/tutorials/images/, as tote-body.png; '' for none
    Image: string;
    // What it frames: the canvas, else Target, else the step's point
    Canvas: boolean;
    Target: TTourTarget;
    When: TTourPictureWhen;
    // Room round what is framed, in CSS pixels
    Margin: integer;
  end;

  TTourStep = record
    Id: string;
    Say: string;
    // The anchor of the tutorial page's heading the step sits under, as
    // 2-the-body; empty before the page's first section
    Section: string;
    Point: TTourTarget;
    Wait: TTourWait;
    Actions: TTourActionArray;
    More: TTourLinkArray;
    Picture: TTourPicture;
  end;
  TTourStepArray = array of TTourStep;

  TTour = class
  private
    procedure FreeParams;
  public
    Title: string;
    Description: string;
    Units: TMeasureUnit;
    // The tutorial page it follows, under docs/, as tutorials/tote-bag.md
    Tutorial: string;
    // The pattern the tour starts from, as a pattern file's text with no
    // identity or measurement file; '' for a new, empty one
    PatternText: string;
    // The measurement set the new pattern starts with, as a measurement
    // file's text, and the file name the pattern records for it, as
    // skirt.slm; both '' for none
    MeasurementFile, MeasurementText: string;
    Steps: TTourStepArray;
    destructor Destroy; override;
    procedure Clear;
    function LoadFromText(const Text: string; out ErrorMessage: string): boolean;
    function LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
    function SaveToText: string;
    // The step with this ID, or -1
    function IndexOfStep(const Id: string): integer;
  end;

const
  TOUR_TARGET_NAMES: array[TTourTargetKind] of string = ('', 'tool', 'command', 'tab', 'property', 'drawAs', 'object');
  TOUR_WAIT_NAMES: array[TTourWaitKind] of string = ('', 'tool', 'tab', 'select', 'objects', 'variables', 'materials');
  TOUR_MATCH_NAMES: array[TTourMatch] of string = ('all', 'kind');
  // The member that says what an action is; a call has method instead
  TOUR_ACTION_NAMES: array[TTourActionKind] of string = ('method', 'choose', 'open', 'select', 'click', 'drag', 'command',
    'set', 'drawAs');
  TOUR_PLACE_NAMES: array[TTourPlaceKind] of string = ('on', 'from', 'along', 'x');
  TOUR_PICTURE_WHEN_NAMES: array[TTourPictureWhen] of string = ('start', 'done');

// An action and a place as the file writes them
function TourActionToJSON(const Action: TTourAction): TJSONObject;
function TourPlaceToJSON(const Place: TTourPlace): TJSONObject;
// A step's point and wait as the file writes them; nil for none
function TourTargetToJSON(const Target: TTourTarget): TJSONObject;
function TourWaitToJSON(const Wait: TTourWait): TJSONObject;
// A step's picture as the file writes it, with only what is not the default
function TourPictureToJSON(const Picture: TTourPicture): TJSONObject;
// Whether Name can be a picture's file: letters, digits and -, then .png
function IsTourImageName(const Name: string): boolean;
// Whether Name can be the file name a tour's measurement set is recorded
// as: letters, digits, - and _, then .slm, with no folder
function IsTourMeasurementFileName(const Name: string): boolean;

// Whether Path is a page of the user guide a tour may link to: relative,
// with / between folders, letters, digits, - and _ only, ending in .md
function IsTourTutorialPath(const Path: string): boolean;
// A tutorial's page under the guide's address, from its path under docs/
// (tutorials/tote-bag.md), as the site builds its pages, a folder each:
// tutorials/tote-bag/. '' for the guide's own index
function TourGuidePage(const Path: string): string;
// A page of the guide at a heading, under the guide's address: its
// TourGuidePage, then # and the anchor when there is one
function TourGuideLink(const Path, Anchor: string): string;
// Whether Anchor can name a heading: letters, digits, - and _
function IsTourAnchor(const Anchor: string): boolean;

// The first line of a step's say, cut at a space to TOUR_STEP_LINE_MAX
// bytes with … when longer, for a list of the steps
function TourStepLine(const Say: string): string;

type
  // How far the user went in a bundled tour, kept between runs: the id of
  // the step reached, and whether the user ever reached the last step
  TTourProgress = record
    Name, Step: string;
    Finished: boolean;
  end;
  TTourProgressArray = array of TTourProgress;

// The progress kept for the tour named, by index; -1 for none
function FindTourProgress(const List: TTourProgressArray; const Name: string): integer;
// Notes that the tour named is at Step; Finished, once True, stays True
procedure SetTourProgress(var List: TTourProgressArray; const Name, Step: string; Finished: boolean);

const
  TOUR_STEP_LINE_MAX = 80;
  // The bundled tours, by file name without TOUR_FILE_SUFFIX, in the order
  // the Tours dialog offers them; web/src/ui/toursDialog.ts lists the same
  BUNDLED_TOURS: array[0..5] of string = ('tote-bag', 'card-wallet', 'skirt-block', 'bodice-block', 'bodice-sleeve',
    'trouser-block');
  TOUR_FILE_SUFFIX = '.tour.json';

resourcestring
  rsTourWrongFormat = 'This is not a tour file';
  rsTourNewer = 'This tour is version %d; this version of OpenSloper reads tours up to version %d';
  rsTourUnknownMember = 'The tour has an unknown member "%s"';
  rsTourBadMember = 'The tour''s "%s" is not valid';
  rsTourNoSteps = 'The tour has no steps';
  rsTourTooMany = 'The tour has more than %d %s';
  rsTourStepUnknownMember = 'Step %d has an unknown member "%s"';
  rsTourStepBad = 'Step %d''s "%s" is not valid';
  rsTourStepRepeatedId = 'Step %d has the same id as an earlier step: "%s"';
  rsTourStepRepeatedImage = 'Step %d''s picture is an earlier step''s too: "%s"';
  rsTourStepPictureFrames = 'Step %d''s picture frames nothing: give it "of", or the step a "point"';
  rsTourStepOneTarget = 'Step %d''s "%s" must have exactly one member';
  rsTourStepCall = 'Step %d''s action %d is not valid';
  rsTourStepsWord = 'steps';
  rsTourCallsWord = 'actions in a step';
  rsTourNamesWord = 'names in a wait';

implementation

uses
  Sloper.Core.JSON, Sloper.Core.Names, Sloper.Core.Measurements, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Version;

const
  TOUR_MEMBERS: array[0..8] of string = ('format', 'version', 'units', 'title', 'description', 'tutorial', 'pattern', 'measurements',
    'steps');
  MEASUREMENTS_MEMBERS: array[0..1] of string = ('file', 'set');
  STEP_MEMBERS: array[0..7] of string = ('id', 'say', 'section', 'point', 'wait', 'do', 'more', 'picture');
  PICTURE_MEMBERS: array[0..3] of string = ('image', 'of', 'when', 'margin');
  // The member of a picture's of that frames the canvas
  PICTURE_CANVAS = 'canvas';
  LINK_MEMBERS: array[0..1] of string = ('page', 'label');
  // The members each kind of action has, its own name first
  ACTION_MEMBERS: array[TTourActionKind] of string = ('method params', 'choose', 'open', 'select', 'click shift base', 'drag to',
    'command', 'set value', 'drawAs');
  PLACE_MEMBERS: array[TTourPlaceKind] of string = ('on', 'from dx dy', 'along at', 'x y');

function IsMember(const Name: string; const Members: array of string): boolean;
var
  Candidate: string;
begin
  for Candidate in Members do
    if Candidate = Name then
      Exit(True);
  Result := False;
end;

// Plain text of at most MaxLength characters, with no control characters
// but line ends
function IsPlainText(const Text: string; MaxLength: integer; Lines: boolean): boolean;
var
  Character: char;
begin
  if (Text = '') or (Length(UTF8Decode(Text)) > MaxLength) then
    Exit(False);
  for Character in Text do
    if (Character < ' ') and not (Lines and (Character = #10)) then
      Exit(False);
  Result := True;
end;

function TourStepLine(const Say: string): string;
var
  Cut: integer;
begin
  Result := Say;
  Cut := Pos(#10, Result);
  if Cut > 0 then
    Result := Copy(Result, 1, Cut - 1);
  Result := Trim(Result);
  if Length(Result) <= TOUR_STEP_LINE_MAX then
    Exit;
  // A space is one byte, so cutting before it never splits a character
  Cut := TOUR_STEP_LINE_MAX;
  while (Cut > 0) and (Result[Cut] <> ' ') do
    Dec(Cut);
  if Cut = 0 then
  begin
    // No space: back off to the start of a character
    Cut := TOUR_STEP_LINE_MAX;
    while (Cut > 1) and (Ord(Result[Cut + 1]) and $C0 = $80) do
      Dec(Cut);
    Result := Copy(Result, 1, Cut);
  end
  else
    Result := TrimRight(Copy(Result, 1, Cut - 1));
  Result := Result + '…';
end;

function FindTourProgress(const List: TTourProgressArray; const Name: string): integer;
begin
  for Result := 0 to High(List) do
    if List[Result].Name = Name then
      Exit;
  Result := -1;
end;

procedure SetTourProgress(var List: TTourProgressArray; const Name, Step: string; Finished: boolean);
var
  Index: integer;
begin
  Index := FindTourProgress(List, Name);
  if Index < 0 then
  begin
    Index := Length(List);
    SetLength(List, Index + 1);
    List[Index].Name := Name;
    List[Index].Finished := False;
  end;
  List[Index].Step := Step;
  List[Index].Finished := List[Index].Finished or Finished;
end;

function TourGuidePage(const Path: string): string;
const
  INDEX_PAGE = 'index';
begin
  Result := Path;
  if Result.EndsWith('.md') then
    SetLength(Result, Length(Result) - Length('.md'));
  if Result = INDEX_PAGE then
    Exit('');
  if Result.EndsWith('/' + INDEX_PAGE) then
    SetLength(Result, Length(Result) - Length(INDEX_PAGE) - 1);
  Result := Result + '/';
end;

function TourGuideLink(const Path, Anchor: string): string;
begin
  Result := TourGuidePage(Path);
  if Anchor <> '' then
    Result := Result + '#' + Anchor;
end;

function IsTourTutorialPath(const Path: string): boolean;
var
  Part: string;
  Character: char;
begin
  if (Length(Path) > TOUR_MAX_LINE) or not Path.EndsWith('.md') then
    Exit(False);
  for Part in Copy(Path, 1, Length(Path) - 3).Split(['/']) do
  begin
    if Part = '' then
      Exit(False);
    for Character in Part do
      if not (Character in ['a'..'z', 'A'..'Z', '0'..'9', '-', '_']) then
        Exit(False);
  end;
  Result := True;
end;

// A step's id: letters, digits, - and _
function IsStepId(const Id: string): boolean;
var
  Character: char;
begin
  if (Id = '') or (Length(Id) > TOUR_MAX_LINE) then
    Exit(False);
  for Character in Id do
    if not (Character in ['a'..'z', 'A'..'Z', '0'..'9', '-', '_']) then
      Exit(False);
  Result := True;
end;

function IsTourAnchor(const Anchor: string): boolean;
begin
  Result := IsStepId(Anchor);
end;

function IsTourImageName(const Name: string): boolean;
const
  EXTENSION = '.png';
begin
  Result := Name.EndsWith(EXTENSION) and (Length(Name) > Length(EXTENSION)) and
    IsStepId(Copy(Name, 1, Length(Name) - Length(EXTENSION))) and (Pos('_', Name) = 0);
end;

function IsTourMeasurementFileName(const Name: string): boolean;
begin
  Result := Name.EndsWith(MEASUREMENT_FILE_EXT) and (Length(Name) > Length(MEASUREMENT_FILE_EXT)) and
    IsStepId(Copy(Name, 1, Length(Name) - Length(MEASUREMENT_FILE_EXT)));
end;

// A Properties row's id: step ids joined by '.', as a field's name is
// (grainline.angle)
function IsRowId(const Id: string): boolean;
var
  Part: string;
begin
  if (Id = '') or (Length(Id) > TOUR_MAX_LINE) then
    Exit(False);
  for Part in Id.Split(['.']) do
    if not IsStepId(Part) then
      Exit(False);
  Result := True;
end;

// An API method's name: lower case letters and _
function IsMethodName(const Name: string): boolean;
var
  Character: char;
begin
  if (Name = '') or (Length(Name) > TOUR_MAX_LINE) then
    Exit(False);
  for Character in Name do
    if not (Character in ['a'..'z', '_']) then
      Exit(False);
  Result := True;
end;

destructor TTour.Destroy;
begin
  FreeParams;
  inherited Destroy;
end;

procedure TTour.FreeParams;
var
  Step, Call: integer;
begin
  for Step := 0 to High(Steps) do
    for Call := 0 to High(Steps[Step].Actions) do
      FreeAndNil(Steps[Step].Actions[Call].Params);
end;

procedure TTour.Clear;
begin
  FreeParams;
  Title := '';
  Description := '';
  Units := muMillimetre;
  Tutorial := '';
  PatternText := '';
  MeasurementFile := '';
  MeasurementText := '';
  Steps := nil;
end;

function TTour.IndexOfStep(const Id: string): integer;
begin
  for Result := 0 to High(Steps) do
    if Steps[Result].Id = Id then
      Exit;
  Result := -1;
end;

function TTour.LoadFromText(const Text: string; out ErrorMessage: string): boolean;
var
  Root: TJSONObject;
  Data: TJSONData;
  TextValue: string;
  Version, Index: integer;
  Step: TTourStep;

  function Fail(const Msg: string): boolean;
  begin
    ErrorMessage := Msg;
    Step.Actions := nil;
    Clear;
    Result := False;
  end;

  // The tour's own text member, if any; False when it is there but not text
  function ReadText(const Name: string; MaxLength: integer; out Value: string): boolean;
  begin
    Value := '';
    if not Assigned(Root.Find(Name)) then
      Exit(True);
    Result := GetJSONString(Root, Name, Value) and IsPlainText(Value, MaxLength, False);
  end;

  // A list of names; Names are object or variable names unless AnyText
  function ReadNames(Data: TJSONData; AnyText: boolean; out Names: TStringArray; out Error: string): boolean;
  var
    Item: integer;
    Name: string;
  begin
    Names := nil;
    Error := '';
    if (Data.JSONType <> jtArray) or (Data.Count = 0) then
      Exit(False);
    if Data.Count > TOUR_MAX_NAMES then
    begin
      Error := Format(rsTourTooMany, [TOUR_MAX_NAMES, rsTourNamesWord]);
      Exit(False);
    end;
    for Item := 0 to Data.Count - 1 do
    begin
      if Data.Items[Item].JSONType <> jtString then
        Exit(False);
      Name := Data.Items[Item].AsString;
      if AnyText then
      begin
        if not IsPlainText(Name, TOUR_MAX_LINE, False) then
          Exit(False);
      end
      else if not IsValidName(Name) then
        Exit(False);
      Insert(Name, Names, Length(Names));
    end;
    Result := True;
  end;

  // A step's point: one member naming the target
  function ReadPoint(Number: integer; Data: TJSONData; out Target: TTourTarget; const Member: string = 'point'): boolean;
  var
    Kind: TTourTargetKind;
    Value: TJSONData;
  begin
    Target := Default(TTourTarget);
    if (Data.JSONType <> jtObject) or (Data.Count <> 1) then
      Exit(Fail(Format(rsTourStepOneTarget, [Number, Member])));
    for Kind := Succ(ttNone) to High(TTourTargetKind) do
      if TJSONObject(Data).Names[0] = TOUR_TARGET_NAMES[Kind] then
      begin
        Value := Data.Items[0];
        Target.Kind := Kind;
        if Kind = ttDrawAs then
        begin
          if (Value.JSONType <> jtBoolean) or not Value.AsBoolean then
            Exit(Fail(Format(rsTourStepBad, [Number, Member])));
          Exit(True);
        end;
        if Value.JSONType <> jtString then
          Exit(Fail(Format(rsTourStepBad, [Number, Member])));
        Target.Name := Value.AsString;
        if (Kind = ttObject) and not IsValidName(Target.Name) then
          Exit(Fail(Format(rsTourStepBad, [Number, Member])));
        if ((Kind = ttProperty) and not IsRowId(Target.Name)) or ((Kind <> ttObject) and (Kind <> ttProperty) and not
          IsStepId(Target.Name)) then
          Exit(Fail(Format(rsTourStepBad, [Number, Member])));
        Exit(True);
      end;
    Result := Fail(Format(rsTourStepBad, [Number, Member]));
  end;

  // A step's wait: one member saying what ends it, and match with a list
  function ReadWait(Number: integer; Data: TJSONData; out Wait: TTourWait): boolean;
  var
    Obj: TJSONObject;
    Kind: TTourWaitKind;
    Match: TTourMatch;
    Name, MatchName, Error: string;
    Member: integer;
    Found: boolean;
  begin
    Wait := Default(TTourWait);
    if Data.JSONType <> jtObject then
      Exit(Fail(Format(rsTourStepBad, [Number, 'wait'])));
    Obj := TJSONObject(Data);
    Found := False;
    for Member := 0 to Obj.Count - 1 do
    begin
      Name := Obj.Names[Member];
      if Name = 'match' then
        Continue;
      if Found then
        Exit(Fail(Format(rsTourStepOneTarget, [Number, 'wait'])));
      for Kind := Succ(twNext) to High(TTourWaitKind) do
        if Name = TOUR_WAIT_NAMES[Kind] then
        begin
          Wait.Kind := Kind;
          Found := True;
        end;
      if not Found then
        Exit(Fail(Format(rsTourStepBad, [Number, 'wait'])));
      if Wait.Kind in [twTool, twTab] then
      begin
        if not GetJSONString(Obj, Name, Wait.Name) or not IsStepId(Wait.Name) then
          Exit(Fail(Format(rsTourStepBad, [Number, 'wait'])));
      end
      else if not ReadNames(Obj.Items[Member], Wait.Kind = twMaterials, Wait.Names, Error) then
      begin
        if Error <> '' then
          Exit(Fail(Error));
        Exit(Fail(Format(rsTourStepBad, [Number, 'wait'])));
      end;
    end;
    if not Found then
      Exit(Fail(Format(rsTourStepOneTarget, [Number, 'wait'])));
    if Assigned(Obj.Find('match')) then
    begin
      // Only what is compared with the reference has a match
      if not (Wait.Kind in [twObjects, twVariables, twMaterials]) or not GetJSONString(Obj, 'match', MatchName) then
        Exit(Fail(Format(rsTourStepBad, [Number, 'wait'])));
      Found := False;
      for Match := Low(TTourMatch) to High(TTourMatch) do
        if MatchName = TOUR_MATCH_NAMES[Match] then
        begin
          Wait.Match := Match;
          Found := True;
        end;
      if not Found then
        Exit(Fail(Format(rsTourStepBad, [Number, 'wait'])));
    end;
    Result := True;
  end;

  // A place: one of its kinds' members, and theirs only
  function ReadPlace(Data: TJSONData; out Place: TTourPlace): boolean;
  var
    Obj: TJSONObject;
    Kind: TTourPlaceKind;
    Members: TStringArray;
    Member: integer;
  begin
    Place := Default(TTourPlace);
    if Data.JSONType <> jtObject then
      Exit(False);
    Obj := TJSONObject(Data);
    for Kind := Low(TTourPlaceKind) to High(TTourPlaceKind) do
      if Assigned(Obj.Find(TOUR_PLACE_NAMES[Kind])) then
      begin
        Members := PLACE_MEMBERS[Kind].Split([' ']);
        for Member := 0 to Obj.Count - 1 do
          if not IsMember(Obj.Names[Member], Members) then
            Exit(False);
        Place.Kind := Kind;
        if Kind = tpAt then
          Exit(GetJSONNumber(Obj, 'x', Place.DX) and GetJSONNumber(Obj, 'y', Place.DY) and (Abs(Place.DX) <= TOUR_MAX_OFFSET) and
            (Abs(Place.DY) <= TOUR_MAX_OFFSET));
        if not GetJSONString(Obj, TOUR_PLACE_NAMES[Kind], Place.Name) or not IsValidName(Place.Name) then
          Exit(False);
        case Kind of
          tpOn, tpAt: ;
          tpFrom:
            Exit(GetJSONNumber(Obj, 'dx', Place.DX) and GetJSONNumber(Obj, 'dy', Place.DY) and
              (Abs(Place.DX) <= TOUR_MAX_OFFSET) and (Abs(Place.DY) <= TOUR_MAX_OFFSET));
          tpAlong:
            Exit(GetJSONNumber(Obj, 'at', Place.At) and (Place.At >= 0) and (Place.At <= 1));
        end;
        Exit(True);
      end;
    Result := False;
  end;

  // An action: the members of one kind of action, and theirs only
  function ReadAction(Obj: TJSONObject; out Action: TTourAction): boolean;
  var
    Kind: TTourActionKind;
    Members, Names: TStringArray;
    Member: integer;
    Data: TJSONData;
    Error: string;
  begin
    Action := Default(TTourAction);
    for Kind := Low(TTourActionKind) to High(TTourActionKind) do
      if Assigned(Obj.Find(TOUR_ACTION_NAMES[Kind])) then
      begin
        Members := ACTION_MEMBERS[Kind].Split([' ']);
        for Member := 0 to Obj.Count - 1 do
          if not IsMember(Obj.Names[Member], Members) then
            Exit(False);
        Action.Kind := Kind;
        Data := Obj.Find(TOUR_ACTION_NAMES[Kind]);
        case Kind of
          taCall:
          begin
            if not GetJSONString(Obj, 'method', Action.Method) or not IsMethodName(Action.Method) then
              Exit(False);
            Data := Obj.Find('params');
            if Assigned(Data) then
            begin
              if Data.JSONType <> jtObject then
                Exit(False);
              Action.Params := TJSONObject(Data.Clone);
            end;
          end;
          taChoose, taOpen, taCommand, taDrawAs:
            if not GetJSONString(Obj, TOUR_ACTION_NAMES[Kind], Action.Name) or not IsStepId(Action.Name) then
              Exit(False);
          taSelect:
          begin
            // An empty list selects nothing
            if (Data.JSONType = jtArray) and (Data.Count = 0) then
              Exit(True);
            if not ReadNames(Data, False, Names, Error) then
              Exit(False);
            Action.Names := Names;
          end;
          taClick:
          begin
            if not ReadPlace(Data, Action.Place) then
              Exit(False);
            if Assigned(Obj.Find('shift')) and not GetJSONBoolean(Obj, 'shift', Action.Shift) then
              Exit(False);
            if Assigned(Obj.Find('base')) and (not GetJSONString(Obj, 'base', Action.Name) or not IsValidName(Action.Name)) then
              Exit(False);
          end;
          taDrag:
            if not GetJSONString(Obj, 'drag', Action.Name) or not IsValidName(Action.Name) or not Assigned(Obj.Find('to')) or
              not ReadPlace(Obj.Find('to'), Action.Place) then
              Exit(False);
          taSet:
            if not GetJSONString(Obj, 'set', Action.Name) or not IsRowId(Action.Name) or not GetJSONString(Obj, 'value',
              Action.Value) or (Length(UTF8Decode(Action.Value)) > TOUR_MAX_TEXT) or ((Action.Value <> '') and not
              IsPlainText(Action.Value, TOUR_MAX_TEXT, True)) then
              Exit(False);
        end;
        Exit(True);
      end;
    Result := False;
  end;

  function ReadActions(Number: integer; Data: TJSONData; out Actions: TTourActionArray): boolean;
  var
    Item: integer;
    Action: TTourAction;
  begin
    Actions := nil;
    if (Data.JSONType <> jtArray) or (Data.Count = 0) then
      Exit(Fail(Format(rsTourStepBad, [Number, 'do'])));
    if Data.Count > TOUR_MAX_CALLS then
      Exit(Fail(Format(rsTourTooMany, [TOUR_MAX_CALLS, rsTourCallsWord])));
    for Item := 0 to Data.Count - 1 do
    begin
      Action := Default(TTourAction);
      if (Data.Items[Item].JSONType <> jtObject) or not ReadAction(TJSONObject(Data.Items[Item]), Action) then
      begin
        FreeAndNil(Action.Params);
        Exit(Fail(Format(rsTourStepCall, [Number, Item + 1])));
      end;
      Insert(Action, Actions, Length(Actions));
    end;
    Result := True;
  end;

  // A step's other guide pages: each a page under docs/, with an anchor
  // after # if it likes, and a label
  function ReadMore(Number: integer; Data: TJSONData; out More: TTourLinkArray): boolean;
  var
    Item, Member: integer;
    Link: TJSONObject;
    Page: string;
    Found: TTourLink;
  begin
    More := nil;
    Result := False;
    if (Data.JSONType <> jtArray) or (Data.Count = 0) or (Data.Count > TOUR_MAX_MORE) then
      Exit(Fail(Format(rsTourStepBad, [Number, 'more'])));
    for Item := 0 to Data.Count - 1 do
    begin
      if Data.Items[Item].JSONType <> jtObject then
        Exit(Fail(Format(rsTourStepBad, [Number, 'more'])));
      Link := TJSONObject(Data.Items[Item]);
      for Member := 0 to Link.Count - 1 do
        if not IsMember(Link.Names[Member], LINK_MEMBERS) then
          Exit(Fail(Format(rsTourStepBad, [Number, 'more'])));
      Found := Default(TTourLink);
      if not GetJSONString(Link, 'page', Page) or not GetJSONString(Link, 'label', Found.Caption) or not
        IsPlainText(Found.Caption, TOUR_MAX_LABEL, False) then
        Exit(Fail(Format(rsTourStepBad, [Number, 'more'])));
      Found.Page := Page;
      if Pos('#', Page) > 0 then
      begin
        Found.Page := Copy(Page, 1, Pos('#', Page) - 1);
        Found.Anchor := Copy(Page, Pos('#', Page) + 1, MaxInt);
        if not IsTourAnchor(Found.Anchor) then
          Exit(Fail(Format(rsTourStepBad, [Number, 'more'])));
      end;
      if not IsTourTutorialPath(Found.Page) then
        Exit(Fail(Format(rsTourStepBad, [Number, 'more'])));
      Insert(Found, More, Length(More));
    end;
    Result := True;
  end;

  // A step's picture: its file, what it frames, when and with what margin
  function ReadPicture(Number: integer; Data: TJSONData; out Picture: TTourPicture): boolean;
  var
    Member, Earlier: integer;
    Obj: TJSONObject;
    Item: TJSONData;
    Found: boolean;
    Kind: TTourPictureWhen;
  begin
    Picture := Default(TTourPicture);
    Picture.Margin := TOUR_PICTURE_MARGIN;
    if Data.JSONType <> jtObject then
      Exit(Fail(Format(rsTourStepBad, [Number, 'picture'])));
    Obj := TJSONObject(Data);
    for Member := 0 to Obj.Count - 1 do
      if not IsMember(Obj.Names[Member], PICTURE_MEMBERS) then
        Exit(Fail(Format(rsTourStepBad, [Number, 'picture'])));
    if not GetJSONString(Obj, 'image', Picture.Image) or not IsTourImageName(Picture.Image) then
      Exit(Fail(Format(rsTourStepBad, [Number, 'picture'])));
    for Earlier := 0 to High(Steps) do
      if SameText(Steps[Earlier].Picture.Image, Picture.Image) then
        Exit(Fail(Format(rsTourStepRepeatedImage, [Number, Picture.Image])));
    Item := Obj.Find('of');
    if Assigned(Item) and (Item.JSONType = jtObject) and (Item.Count = 1) and (TJSONObject(Item).Names[0] = PICTURE_CANVAS) then
    begin
      if (Item.Items[0].JSONType <> jtBoolean) or not Item.Items[0].AsBoolean then
        Exit(Fail(Format(rsTourStepBad, [Number, 'picture'])));
      Picture.Canvas := True;
    end
    else if Assigned(Item) and not ReadPoint(Number, Item, Picture.Target, 'picture') then
      Exit(False);
    if not Picture.Canvas and (Picture.Target.Kind = ttNone) and (Step.Point.Kind = ttNone) then
      Exit(Fail(Format(rsTourStepPictureFrames, [Number])));
    Item := Obj.Find('when');
    if Assigned(Item) then
    begin
      Found := False;
      if Item.JSONType = jtString then
        for Kind := Low(TTourPictureWhen) to High(TTourPictureWhen) do
          if Item.AsString = TOUR_PICTURE_WHEN_NAMES[Kind] then
          begin
            Picture.When := Kind;
            Found := True;
          end;
      if not Found then
        Exit(Fail(Format(rsTourStepBad, [Number, 'picture'])));
    end;
    Item := Obj.Find('margin');
    if Assigned(Item) then
    begin
      if (Item.JSONType <> jtNumber) or (TJSONNumber(Item).NumberType <> ntInteger) or (Item.AsInteger < 0) or
        (Item.AsInteger > TOUR_MAX_MARGIN) then
        Exit(Fail(Format(rsTourStepBad, [Number, 'picture'])));
      Picture.Margin := Item.AsInteger;
    end;
    Result := True;
  end;

  // Reads step Number (from 1) into Step, whose calls the tour then owns
  function ReadStep(Number: integer; Data: TJSONData): boolean;
  var
    Obj: TJSONObject;
    Member: integer;
    Item: TJSONData;
    Actions: TTourActionArray;
  begin
    Step := Default(TTourStep);
    if Data.JSONType <> jtObject then
      Exit(Fail(Format(rsTourStepBad, [Number, 'steps'])));
    Obj := TJSONObject(Data);
    for Member := 0 to Obj.Count - 1 do
      if not IsMember(Obj.Names[Member], STEP_MEMBERS) then
        Exit(Fail(Format(rsTourStepUnknownMember, [Number, Obj.Names[Member]])));
    if not GetJSONString(Obj, 'id', Step.Id) or not IsStepId(Step.Id) then
      Exit(Fail(Format(rsTourStepBad, [Number, 'id'])));
    if IndexOfStep(Step.Id) >= 0 then
      Exit(Fail(Format(rsTourStepRepeatedId, [Number, Step.Id])));
    if not GetJSONString(Obj, 'say', Step.Say) or not IsPlainText(Step.Say, TOUR_MAX_TEXT, True) then
      Exit(Fail(Format(rsTourStepBad, [Number, 'say'])));
    if Assigned(Obj.Find('section')) and (not GetJSONString(Obj, 'section', Step.Section) or not IsStepId(Step.Section)) then
      Exit(Fail(Format(rsTourStepBad, [Number, 'section'])));
    Item := Obj.Find('point');
    if Assigned(Item) and not ReadPoint(Number, Item, Step.Point) then
      Exit(False);
    Item := Obj.Find('wait');
    if Assigned(Item) and not ReadWait(Number, Item, Step.Wait) then
      Exit(False);
    Item := Obj.Find('more');
    if Assigned(Item) and not ReadMore(Number, Item, Step.More) then
      Exit(False);
    // After the point, which the picture frames when it names nothing itself
    Item := Obj.Find('picture');
    if Assigned(Item) and not ReadPicture(Number, Item, Step.Picture) then
      Exit(False);
    Item := Obj.Find('do');
    if Assigned(Item) then
    begin
      // The step is not in Steps yet, so its calls are freed here on failure
      if not ReadActions(Number, Item, Actions) then
      begin
        for Member := 0 to High(Actions) do
          FreeAndNil(Actions[Member].Params);
        Exit(False);
      end;
      Step.Actions := Actions;
    end;
    Insert(Step, Steps, Length(Steps));
    Result := True;
  end;

  // The pattern the tour starts from, which loads as a pattern file does and
  // is kept as that file's text. It is in the tour's unit. Its identity goes,
  // as each start makes a pattern of its own, and so does its measurement
  // file, as the tour gives the set
  function ReadPattern(Item: TJSONData): boolean;
  var
    Pattern: TPattern;
    Err: string;
  begin
    if Item.JSONType <> jtObject then
      Exit(False);
    Pattern := TPattern.Create;
    try
      Result := LoadPatternFromText(Pattern, JSONToText(TJSONObject(Item)), Err) and (Pattern.Units = Units);
      if not Result then
        Exit;
      Pattern.Identity := '';
      Pattern.MeasurementFile := '';
      PatternText := SavePatternToText(Pattern);
    finally
      FreeAndNil(Pattern);
    end;
  end;

  // The set the new pattern starts with: its file name, and the set, which
  // loads as a measurement file does and is kept as that file's text
  function ReadMeasurements(Item: TJSONData): boolean;
  var
    SetData: TJSONData;
    MeasurementSet: TMeasurementSet;
    Member: integer;
    Err: string;
  begin
    Result := False;
    if Item.JSONType <> jtObject then
      Exit;
    for Member := 0 to Item.Count - 1 do
      if not IsMember(TJSONObject(Item).Names[Member], MEASUREMENTS_MEMBERS) then
        Exit;
    if not GetJSONString(TJSONObject(Item), 'file', MeasurementFile) or not IsTourMeasurementFileName(MeasurementFile) then
      Exit;
    SetData := TJSONObject(Item).Find('set');
    if not Assigned(SetData) or (SetData.JSONType <> jtObject) then
      Exit;
    MeasurementSet := TMeasurementSet.Create;
    try
      if not MeasurementSet.LoadFromText(JSONToText(TJSONObject(SetData)), Err) then
        Exit;
      MeasurementText := MeasurementSet.SaveToText;
    finally
      FreeAndNil(MeasurementSet);
    end;
    Result := True;
  end;

begin
  Clear;
  ErrorMessage := '';
  Step := Default(TTourStep);
  if not ParseJSONObject(Text, Root, ErrorMessage) then
    Exit(False);
  try
    if not GetJSONString(Root, 'format', TextValue) or (TextValue <> TOUR_FORMAT) or not GetJSONInteger(Root, 'version', Version) or
      (Version < 1) then
      Exit(Fail(rsTourWrongFormat));
    if Version > TOUR_VERSION then
      Exit(Fail(Format(rsTourNewer, [Version, TOUR_VERSION])));
    for Index := 0 to Root.Count - 1 do
      if not IsMember(Root.Names[Index], TOUR_MEMBERS) then
        Exit(Fail(Format(rsTourUnknownMember, [Root.Names[Index]])));
    if not GetJSONString(Root, 'units', TextValue) or not MeasureUnitFromName(TextValue, Units) or
      (TextValue <> MEASURE_UNIT_NAMES[Units]) then
      Exit(Fail(Format(rsTourBadMember, ['units'])));
    if not GetJSONString(Root, 'title', Title) or not IsPlainText(Title, TOUR_MAX_LINE, False) then
      Exit(Fail(Format(rsTourBadMember, ['title'])));
    if not ReadText('description', TOUR_MAX_TEXT, Description) then
      Exit(Fail(Format(rsTourBadMember, ['description'])));
    if Assigned(Root.Find('tutorial')) and (not GetJSONString(Root, 'tutorial', Tutorial) or not IsTourTutorialPath(Tutorial)) then
      Exit(Fail(Format(rsTourBadMember, ['tutorial'])));
    Data := Root.Find('pattern');
    if Assigned(Data) and not ReadPattern(Data) then
      Exit(Fail(Format(rsTourBadMember, ['pattern'])));
    Data := Root.Find('measurements');
    if Assigned(Data) and not ReadMeasurements(Data) then
      Exit(Fail(Format(rsTourBadMember, ['measurements'])));
    Data := Root.Find('steps');
    if not Assigned(Data) or (Data.JSONType <> jtArray) then
      Exit(Fail(Format(rsTourBadMember, ['steps'])));
    if Data.Count = 0 then
      Exit(Fail(rsTourNoSteps));
    if Data.Count > TOUR_MAX_STEPS then
      Exit(Fail(Format(rsTourTooMany, [TOUR_MAX_STEPS, rsTourStepsWord])));
    for Index := 0 to Data.Count - 1 do
      if not ReadStep(Index + 1, Data.Items[Index]) then
        Exit(False);
    Result := True;
  finally
    FreeAndNil(Root);
  end;
end;

function TTour.LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Clear;
  Result := ReadTextFile(FileName, Text, ErrorMessage) and LoadFromText(Text, ErrorMessage);
end;

function TourPictureToJSON(const Picture: TTourPicture): TJSONObject;
begin
  Result := TJSONObject.Create(['image', Picture.Image]);
  if Picture.Canvas then
    Result.Add('of', TJSONObject.Create([PICTURE_CANVAS, True]))
  else if Picture.Target.Kind <> ttNone then
    Result.Add('of', TourTargetToJSON(Picture.Target));
  if Picture.When <> pwStart then
    Result.Add('when', TOUR_PICTURE_WHEN_NAMES[Picture.When]);
  if Picture.Margin <> TOUR_PICTURE_MARGIN then
    Result.Add('margin', Picture.Margin);
end;

function TourTargetToJSON(const Target: TTourTarget): TJSONObject;
begin
  case Target.Kind of
    ttNone: Result := nil;
    ttDrawAs: Result := TJSONObject.Create([TOUR_TARGET_NAMES[ttDrawAs], True]);
    else
      Result := TJSONObject.Create([TOUR_TARGET_NAMES[Target.Kind], Target.Name]);
  end;
end;

function TourWaitToJSON(const Wait: TTourWait): TJSONObject;
var
  NameList: TJSONArray;
  Name: string;
begin
  case Wait.Kind of
    twNext: Result := nil;
    twTool, twTab: Result := TJSONObject.Create([TOUR_WAIT_NAMES[Wait.Kind], Wait.Name]);
    else
    begin
      NameList := TJSONArray.Create;
      for Name in Wait.Names do
        NameList.Add(Name);
      Result := TJSONObject.Create([TOUR_WAIT_NAMES[Wait.Kind], NameList]);
      if Wait.Match <> tmAll then
        Result.Add('match', TOUR_MATCH_NAMES[Wait.Match]);
    end;
  end;
end;

function TourPlaceToJSON(const Place: TTourPlace): TJSONObject;
begin
  if Place.Kind = tpAt then
    Exit(TJSONObject.Create(['x', JSONFloat(Place.DX), 'y', JSONFloat(Place.DY)]));
  Result := TJSONObject.Create([TOUR_PLACE_NAMES[Place.Kind], Place.Name]);
  case Place.Kind of
    tpOn, tpAt: ;
    tpFrom:
    begin
      Result.Add('dx', JSONFloat(Place.DX));
      Result.Add('dy', JSONFloat(Place.DY));
    end;
    tpAlong: Result.Add('at', JSONFloat(Place.At));
  end;
end;

function TourActionToJSON(const Action: TTourAction): TJSONObject;
var
  Names: TJSONArray;
  Name: string;
begin
  case Action.Kind of
    taCall:
    begin
      Result := TJSONObject.Create(['method', Action.Method]);
      if Assigned(Action.Params) then
        Result.Add('params', Action.Params.Clone);
    end;
    taChoose, taOpen, taCommand, taDrawAs: Result := TJSONObject.Create([TOUR_ACTION_NAMES[Action.Kind], Action.Name]);
    taSelect:
    begin
      Names := TJSONArray.Create;
      for Name in Action.Names do
        Names.Add(Name);
      Result := TJSONObject.Create(['select', Names]);
    end;
    taClick:
    begin
      Result := TJSONObject.Create(['click', TourPlaceToJSON(Action.Place)]);
      if Action.Shift then
        Result.Add('shift', True);
      if Action.Name <> '' then
        Result.Add('base', Action.Name);
    end;
    taDrag: Result := TJSONObject.Create(['drag', Action.Name, 'to', TourPlaceToJSON(Action.Place)]);
    taSet: Result := TJSONObject.Create(['set', Action.Name, 'value', Action.Value]);
  end;
end;

function TTour.SaveToText: string;
var
  Root, StepObj: TJSONObject;
  StepList, CallList, LinkList: TJSONArray;
  PatternObj, SetObj: TJSONObject;
  Step: TTourStep;
  Action: TTourAction;
  Link: TTourLink;
  Err: string;
begin
  Root := TJSONObject.Create;
  try
    Root.Add('format', TOUR_FORMAT);
    Root.Add('version', TOUR_VERSION);
    Root.Add('title', Title);
    if Description <> '' then
      Root.Add('description', Description);
    Root.Add('units', MEASURE_UNIT_NAMES[Units]);
    if Tutorial <> '' then
      Root.Add('tutorial', Tutorial);
    if (PatternText <> '') and ParseJSONObject(PatternText, PatternObj, Err) then
      Root.Add('pattern', PatternObj);
    if (MeasurementText <> '') and ParseJSONObject(MeasurementText, SetObj, Err) then
      Root.Add('measurements', TJSONObject.Create(['file', MeasurementFile, 'set', SetObj]));
    StepList := TJSONArray.Create;
    Root.Add('steps', StepList);
    for Step in Steps do
    begin
      StepObj := TJSONObject.Create(['id', Step.Id, 'say', Step.Say]);
      StepList.Add(StepObj);
      if Step.Section <> '' then
        StepObj.Add('section', Step.Section);
      if Step.Point.Kind <> ttNone then
        StepObj.Add('point', TourTargetToJSON(Step.Point));
      if Step.Wait.Kind <> twNext then
        StepObj.Add('wait', TourWaitToJSON(Step.Wait));
      if Length(Step.Actions) > 0 then
      begin
        CallList := TJSONArray.Create;
        StepObj.Add('do', CallList);
        for Action in Step.Actions do
          CallList.Add(TourActionToJSON(Action));
      end;
      if Length(Step.More) > 0 then
      begin
        LinkList := TJSONArray.Create;
        StepObj.Add('more', LinkList);
        for Link in Step.More do
          if Link.Anchor = '' then
            LinkList.Add(TJSONObject.Create(['page', Link.Page, 'label', Link.Caption]))
          else
            LinkList.Add(TJSONObject.Create(['page', Link.Page + '#' + Link.Anchor, 'label', Link.Caption]));
      end;
      if Step.Picture.Image <> '' then
        StepObj.Add('picture', TourPictureToJSON(Step.Picture));
    end;
    Result := JSONToText(Root);
  finally
    FreeAndNil(Root);
  end;
end;

end.
