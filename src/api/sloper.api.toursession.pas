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

// The editor methods of a guided tour, editor_tour_: the tours' titles, a
// tour started on the editor's document, its step and whether it is done, Next,
// going to a step and Show me. The tour comes as text, as the web app bundles
// it; a tour is data, and its calls are kept to the methods TourAllowed marks.
// Not MCP tools. No LCL dependency.
unit Sloper.API.TourSession;

{$mode ObjFPC}{$H+}

interface

uses
  fpjson, Sloper.API.Methods, Sloper.Document.PatternDocument, Sloper.Core.Tour, Sloper.Editor.Tour, Sloper.API.TourCaller;

const
  TOUR_METHOD_PREFIX = 'editor_tour_';

type
  TTourSession = class
  private
    FDocument: TPatternDocument;
    FCaller: TApiTourCaller;
    FTour: TTour;
    FRunner: TTourRunner;
    // Between editor_tour_actions and Show me's last item, or until the
    // step changes
    FShowing: boolean;
    procedure Stop;
    procedure EndShowMe;
    procedure RequireTour;
    procedure RequireNoChange;
    function StepParam(Params: TJSONObject): integer;
    procedure GoToStep(Index: integer);
    function StateToJSON(Params: TJSONObject): TJSONObject;
    function DoList(Params: TJSONObject): TJSONData;
    function DoStart(Params: TJSONObject): TJSONData;
    function DoNext(Params: TJSONObject): TJSONData;
    function DoGoTo(Params: TJSONObject): TJSONData;
    function DoActions(Params: TJSONObject): TJSONData;
    function DoAct(Params: TJSONObject): TJSONData;
    function DoSteps: TJSONData;
  public
    constructor Create(ADocument: TPatternDocument);
    destructor Destroy; override;
    // The answer to an editor_tour_ method; EApiError when it is refused
    function Handle(const Method: string; Params: TJSONObject): TJSONData;
  end;

// The editor_tour_ methods, added to the editor's table
procedure AddTourMethods(var Methods: TApiMethodArray);

resourcestring
  rsTourList = 'The tours given as text, for the list of tours: each one''s title, description, unit, tutorial page, ' +
    'steps and how far the user went, or why it cannot be offered';
  rsTourListReturns = '`tours`, in the order given: `title`, `description`, `units`, `tutorial`, `steps` (the number), ' +
    '`stepList` (each step''s `id` and `line`, the first line of its say), `progress` (Not started, At step n of m or ' +
    'Finished, as shown) and `continue` (the id of the step Continue goes to, or null); or `error`';
  rsTourListTexts = 'The tour files'' text';
  rsTourListProgress = 'How far the user went in each tour, in the same order; null or left out for none';
  rsTourListStep = 'The id of the step reached';
  rsTourListFinished = 'Whether the user ever reached the last step';
  rsTourStart = 'Starts a tour, as File > New does: an empty pattern in the tour''s unit, with no file, and the tour''s ' +
    'calls before the step made on it. Ask to save first';
  rsTourStartText = 'The tour file''s text';
  rsTourStep = 'The step, by its id; the first when left out';
  rsTourStateReturns = 'The step: `index` from 0, `count`, `id`, `say`, `point` and `wait` as the tour file has them ' +
    '(null when none), `place` {x, y} in mm, the middle of the object `point` names (null when it names none drawn), ' +
    '`showMe` when it has calls, `last`, and `status` (waiting, done or differs) with `message` saying ' +
    'what differs. Also the tour''s `title` and `tutorial`, the step''s links `readMore` and `more`, and `picture`: null, ' +
    'or the picture of the step to make for its tutorial page, with `image`, `canvas` when it frames the canvas, else ' +
    '`of`, the target it frames (the step''s point unless it names one) and its `place`, `when` (start or done) and `margin`';
  rsTourState = 'The step and whether the user has done it, from what the window shows';
  rsTourTool = 'The canvas tool chosen';
  rsTourTab = 'The side panel''s tab shown';
  rsTourSelection = 'The selected objects';
  rsTourNext = 'Goes on to the next step, once this one is done or has no wait';
  rsTourGoTo = 'Goes to a step, making the pattern again as the tour leaves it before the step: a new pattern and the ' +
    'tour''s calls. For Back and Start from step; ask first when the user has changed the pattern';
  rsTourGoToStep = 'The step, by its id';
  rsTourActions = 'Show me, item by item: the step''s items, as the tour file has them, starting from the window as given. ' +
    'Refused, saying why, when the pattern lacks what the step needs; editor_tour_goto to the same step puts it right';
  rsTourActionsReturns = '`actions`, each as the tour file writes it: an Automation API call (method and params) or what the ' +
    'user would do (choose, open, select, click, drag, command, set or drawAs)';
  rsTourAct = 'Does one of the step''s items, after editor_tour_actions, as the user would or through the API; each change ' +
    'is one undo step labelled Tour. With look, only says where a click or drop goes, to show it first';
  rsTourActIndex = 'The item, from 0';
  rsTourActLook = 'Only say where it goes; do nothing';
  rsTourActReturns = '`place`, x and y in mm for a click or drop, else null; unless look, `ui`, the window as the item leaves ' +
    'it: `tool`, `tab`, `selection` and `drawAs`, for the window to follow';
  rsTourDrawAs = 'The role chosen in the Draw as box';
  rsTourSteps = 'The tour''s steps in order, for Back, Start over and Start from step';
  rsTourStepsReturns = '`steps`, each with its `id`, `say` and `line`, the first line of `say`';
  rsTourEnd = 'Ends the tour; the pattern stays as it is';
  rsTourEndReturns = '`ended`, true';
  rsTourNotRunning = 'No tour is running';
  rsTourNotDone = 'This step is not done yet';
  rsTourLastStep = 'This is the tour''s last step';
  rsTourNoSuchStep = 'The tour has no step "%s"';
  rsTourBusy = 'Finish what you are doing first';
  rsTourNotShowing = 'Show me has not begun: ask for the step''s items first';

implementation

uses
  SysUtils, Sloper.Core.Units, Sloper.Core.Geometry, Sloper.Core.JSON, Sloper.Core.PatternCheck, Sloper.API.Server,
  Sloper.API.Rpc;

const
  STATUS_NAMES: array[TTourStatus] of string = ('waiting', 'done', 'differs');

procedure AddTourMethods(var Methods: TApiMethodArray);

  procedure AddUIParams;
  begin
    AddApiParam(Methods, 'tool', apText, False, rsTourTool);
    AddApiParam(Methods, 'tab', apText, False, rsTourTab);
    AddApiParam(Methods, 'selection', apReferences, False, rsTourSelection);
    AddApiParam(Methods, 'drawAs', apText, False, rsTourDrawAs);
  end;

begin
  AddApiMethod(Methods, 'editor_tour_list', rsTourList, rsTourListReturns, True);
  AddApiParam(Methods, 'texts', apTexts, True, rsTourListTexts);
  AddApiParam(Methods, 'progress', apList, False, rsTourListProgress);
  AddApiParam(Methods, 'progress[].step', apText, False, rsTourListStep);
  AddApiParam(Methods, 'progress[].finished', apFlag, False, rsTourListFinished);
  AddApiMethod(Methods, 'editor_tour_start', rsTourStart, rsTourStateReturns);
  AddApiParam(Methods, 'text', apText, True, rsTourStartText);
  AddApiParam(Methods, 'step', apText, False, rsTourStep);
  AddUIParams;
  AddApiMethod(Methods, 'editor_tour_state', rsTourState, rsTourStateReturns, True);
  AddUIParams;
  AddApiMethod(Methods, 'editor_tour_next', rsTourNext, rsTourStateReturns);
  AddUIParams;
  AddApiMethod(Methods, 'editor_tour_goto', rsTourGoTo, rsTourStateReturns);
  AddApiParam(Methods, 'step', apText, True, rsTourGoToStep);
  AddUIParams;
  AddApiMethod(Methods, 'editor_tour_actions', rsTourActions, rsTourActionsReturns);
  AddUIParams;
  AddApiMethod(Methods, 'editor_tour_act', rsTourAct, rsTourActReturns);
  AddApiParam(Methods, 'index', apWhole, True, rsTourActIndex);
  AddApiParam(Methods, 'look', apFlag, False, rsTourActLook);
  AddApiMethod(Methods, 'editor_tour_steps', rsTourSteps, rsTourStepsReturns, True);
  AddApiMethod(Methods, 'editor_tour_end', rsTourEnd, rsTourEndReturns);
end;

// A step's point or wait, null for none
function OrNull(Data: TJSONObject): TJSONData;
begin
  if Assigned(Data) then
    Result := Data
  else
    Result := TJSONNull.Create;
end;

{ TTourSession }

constructor TTourSession.Create(ADocument: TPatternDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FCaller := TApiTourCaller.Create;
end;

destructor TTourSession.Destroy;
begin
  Stop;
  FreeAndNil(FCaller);
  inherited Destroy;
end;

procedure TTourSession.Stop;
begin
  FShowing := False;
  FreeAndNil(FRunner);
  FreeAndNil(FTour);
end;

// Show me ends: its Line or Curve tool stops
procedure TTourSession.EndShowMe;
begin
  if FShowing and Assigned(FRunner) then
    FRunner.EndShowMe;
  FShowing := False;
end;

procedure TTourSession.RequireTour;
begin
  if not Assigned(FRunner) then
    raise EApiError.Create(RPC_REFUSED, rsTourNotRunning);
end;

procedure TTourSession.RequireNoChange;
begin
  if FDocument.ChangeOpen then
    raise EApiError.Create(RPC_REFUSED, rsTourBusy);
end;

function TTourSession.StepParam(Params: TJSONObject): integer;
var
  Id: string;
begin
  Id := OptionalString(Params, 'step');
  if Id = '' then
    Exit(0);
  Result := FTour.IndexOfStep(Id);
  if Result < 0 then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsTourNoSuchStep, [Id]), 'step');
end;

// The pattern and the runner at step Index. A tour whose own calls fail is
// ended, as the runner is then at no step
procedure TTourSession.GoToStep(Index: integer);
var
  Err: string;
begin
  RequireNoChange;
  EndShowMe;
  if not FRunner.Replay(FDocument, Index, Err) or not FRunner.GoToStep(Index, Err) then
  begin
    Stop;
    raise EApiError.Create(RPC_REFUSED, Err);
  end;
end;

function UIParam(Params: TJSONObject): TTourUIState;
var
  List: TJSONData;
  Index: integer;
begin
  Result := Default(TTourUIState);
  Result.Tool := OptionalString(Params, 'tool');
  Result.Tab := OptionalString(Params, 'tab');
  Result.DrawAs := OptionalString(Params, 'drawAs');
  List := Params.Find('selection');
  if not Assigned(List) or (List.JSONType = jtNull) then
    Exit;
  if List.JSONType <> jtArray then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['selection']), 'selection');
  for Index := 0 to List.Count - 1 do
    if List.Items[Index].JSONType in [jtString, jtNumber] then
      Insert(List.Items[Index].AsString, Result.Selection, Length(Result.Selection));
end;

function TTourSession.StateToJSON(Params: TJSONObject): TJSONObject;
var
  Step: TTourStep;
  Check: TTourCheck;
  Place: TVec2;
  PlaceData: TJSONData;
  More: TJSONArray;
  Link: TTourLink;
  Framed: TTourTarget;
  Picture: TJSONObject;
begin
  Step := FRunner.Step;
  Check := FRunner.Check(FDocument, UIParam(Params));
  Result := TJSONObject.Create(['title', FTour.Title, 'tutorial', FTour.Tutorial, 'index', FRunner.StepIndex, 'count',
    Length(FTour.Steps), 'id', Step.Id, 'say', Step.Say, 'point', OrNull(TourTargetToJSON(Step.Point)), 'wait', OrNull(TourWaitToJSON(Step.Wait)),
    'showMe', Length(Step.Actions) > 0, 'last', FRunner.IsLastStep, 'status', STATUS_NAMES[Check.Status], 'message',
    Check.Message]);
  if TourTargetPlace(FDocument.Pattern, Step.Point, Place) then
    PlaceData := TJSONObject.Create(['x', ReportFloat(Place.X), 'y', ReportFloat(Place.Y)])
  else
    PlaceData := TJSONNull.Create;
  Result.Add('place', PlaceData);
  // Links under the guide's address, made here from checked paths, so a
  // front end never takes one from the file: the tutorial at the step's
  // section, and the step's other pages
  if FTour.Tutorial <> '' then
    Result.Add('readMore', TourGuideLink(FTour.Tutorial, Step.Section))
  else
    Result.Add('readMore', '');
  More := TJSONArray.Create;
  Result.Add('more', More);
  for Link in Step.More do
    More.Add(TJSONObject.Create(['label', Link.Caption, 'link', TourGuideLink(Link.Page, Link.Anchor)]));
  // The picture of the step, for the script that makes it; the apps ignore it
  if Step.Picture.Image = '' then
  begin
    Result.Add('picture', TJSONNull.Create);
    Exit;
  end;
  Framed := Default(TTourTarget);
  if not Step.Picture.Canvas then
    if Step.Picture.Target.Kind <> ttNone then
      Framed := Step.Picture.Target
    else
      Framed := Step.Point;
  Picture := TJSONObject.Create(['image', Step.Picture.Image, 'canvas', Step.Picture.Canvas, 'of',
    OrNull(TourTargetToJSON(Framed)), 'when', TOUR_PICTURE_WHEN_NAMES[Step.Picture.When], 'margin', Step.Picture.Margin]);
  if TourTargetPlace(FDocument.Pattern, Framed, Place) then
    Picture.Add('place', TJSONObject.Create(['x', ReportFloat(Place.X), 'y', ReportFloat(Place.Y)]))
  else
    Picture.Add('place', TJSONNull.Create);
  Result.Add('picture', Picture);
end;

// The progress given for the tour at Index; none when left out or not an object
function ProgressParam(Params: TJSONObject; Index: integer): TTourProgress;
var
  List, Item: TJSONData;
begin
  Result := Default(TTourProgress);
  List := Params.Find('progress');
  if not Assigned(List) or (List.JSONType <> jtArray) or (Index >= List.Count) then
    Exit;
  Item := List.Items[Index];
  if Item.JSONType <> jtObject then
    Exit;
  if not GetJSONString(TJSONObject(Item), 'step', Result.Step) then
    Result.Step := '';
  if not GetJSONBoolean(TJSONObject(Item), 'finished', Result.Finished) then
    Result.Finished := False;
end;

function TourListEntry(Tour: TTour; const Progress: TTourProgress): TJSONObject;
var
  Steps: TJSONArray;
  Step: TTourStep;
  View: TTourProgressView;
  Continues: TJSONData;
begin
  Steps := TJSONArray.Create;
  for Step in Tour.Steps do
    Steps.Add(TJSONObject.Create(['id', Step.Id, 'line', TourStepLine(Step.Say)]));
  View := TourProgressView(Tour, Progress);
  if View.ContinueAt < 0 then
    Continues := TJSONNull.Create
  else
    Continues := TJSONString.Create(Tour.Steps[View.ContinueAt].Id);
  Result := TJSONObject.Create(['title', Tour.Title, 'description', Tour.Description, 'units',
    MEASURE_UNIT_NAMES[Tour.Units], 'tutorial', Tour.Tutorial, 'steps', Length(Tour.Steps), 'stepList', Steps,
    'progress', View.Text, 'continue', Continues]);
end;

function TTourSession.DoList(Params: TJSONObject): TJSONData;
var
  List: TJSONData;
  Tours: TJSONArray;
  Tour: TTour;
  Index: integer;
  Err: string;
begin
  List := Params.Find('texts');
  if not Assigned(List) or (List.JSONType <> jtArray) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['texts']), 'texts');
  Tours := TJSONArray.Create;
  Result := TJSONObject.Create(['tours', Tours]);
  for Index := 0 to List.Count - 1 do
  begin
    Tour := TTour.Create;
    try
      if (List.Items[Index].JSONType = jtString) and Tour.LoadFromText(List.Items[Index].AsString, Err) and
        CheckTourNames(Tour, FCaller, Err) then
        Tours.Add(TourListEntry(Tour, ProgressParam(Params, Index)))
      else
      begin
        if List.Items[Index].JSONType <> jtString then
          Err := Format(rsApiMissingParam, ['texts']);
        Tours.Add(TJSONObject.Create(['error', Err]));
      end;
    finally
      FreeAndNil(Tour);
    end;
  end;
end;

function TTourSession.DoStart(Params: TJSONObject): TJSONData;
var
  Err: string;
begin
  RequireNoChange;
  Stop;
  FTour := TTour.Create;
  if not FTour.LoadFromText(RequireString(Params, 'text'), Err) or not CheckTourNames(FTour, FCaller, Err) then
  begin
    Stop;
    raise EApiError.Create(RPC_INVALID_PARAMS, Err, 'text');
  end;
  FRunner := TTourRunner.Create(FTour, FCaller);
  try
    GoToStep(StepParam(Params));
  except
    Stop;
    raise;
  end;
  Result := StateToJSON(Params);
end;

function TTourSession.DoNext(Params: TJSONObject): TJSONData;
var
  Err: string;
begin
  RequireTour;
  if FRunner.IsLastStep then
    raise EApiError.Create(RPC_REFUSED, rsTourLastStep);
  if (FRunner.Step.Wait.Kind <> twNext) and (FRunner.Check(FDocument, UIParam(Params)).Status <> tsDone) then
    raise EApiError.Create(RPC_REFUSED, rsTourNotDone);
  EndShowMe;
  if not FRunner.Next(Err) then
  begin
    Stop;
    raise EApiError.Create(RPC_REFUSED, Err);
  end;
  Result := StateToJSON(Params);
end;

function TTourSession.DoGoTo(Params: TJSONObject): TJSONData;
begin
  RequireTour;
  if RequireString(Params, 'step') = '' then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['step']), 'step');
  GoToStep(StepParam(Params));
  Result := StateToJSON(Params);
end;

// An object's ID as the API gives it: a number, or the key of a repeat's
// point that has no ID yet
function KeyToJSON(const Key: string): TJSONData;
var
  Id: integer;
begin
  if TryStrToInt(Key, Id) then
    Result := TJSONIntegerNumber.Create(Id)
  else
    Result := TJSONString.Create(Key);
end;

function IndexParam(Params: TJSONObject): integer;
var
  Data: TJSONData;
  Value: double;
begin
  Data := Params.Find('index');
  if not Assigned(Data) or (Data.JSONType <> jtNumber) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['index']), 'index');
  Value := Data.AsFloat;
  if (Frac(Value) <> 0) or (Value < 0) or (Value > MaxInt) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['index']), 'index');
  Result := Trunc(Value);
end;

function UIToJSON(const UI: TTourUIState): TJSONObject;
var
  Keys: TJSONArray;
  Key: string;
begin
  Keys := TJSONArray.Create;
  for Key in UI.Selection do
    Keys.Add(KeyToJSON(Key));
  Result := TJSONObject.Create(['tool', UI.Tool, 'tab', UI.Tab, 'selection', Keys, 'drawAs', UI.DrawAs]);
end;

function TTourSession.DoActions(Params: TJSONObject): TJSONData;
var
  Err: string;
  Items: TJSONArray;
  Action: TTourAction;
begin
  RequireTour;
  RequireNoChange;
  if not FRunner.MatchesBefore(FDocument, Err) then
    raise EApiError.Create(RPC_REFUSED, Err);
  FRunner.BeginShowMe(UIParam(Params));
  FShowing := True;
  Items := TJSONArray.Create;
  for Action in FRunner.Step.Actions do
    Items.Add(TourActionToJSON(Action));
  Result := TJSONObject.Create(['actions', Items]);
end;

function TTourSession.DoAct(Params: TJSONObject): TJSONData;
var
  Index: integer;
  At: TVec2;
  Place: TJSONData;
  Err: string;
begin
  RequireTour;
  if not FShowing then
    raise EApiError.Create(RPC_REFUSED, rsTourNotShowing);
  Index := IndexParam(Params);
  if (Index > High(FRunner.Step.Actions)) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['index']), 'index');
  if FRunner.ActionPlace(FDocument, Index, At) then
    Place := TJSONObject.Create(['x', ReportFloat(At.X), 'y', ReportFloat(At.Y)])
  else
    Place := TJSONNull.Create;
  if BooleanParam(Params, 'look') then
    Exit(TJSONObject.Create(['place', Place]));
  try
    RequireNoChange;
    if not FRunner.DoAction(FDocument, Index, Err) then
    begin
      EndShowMe;
      raise EApiError.Create(RPC_REFUSED, Err);
    end;
    if Index = High(FRunner.Step.Actions) then
      EndShowMe;
  except
    FreeAndNil(Place);
    raise;
  end;
  Result := TJSONObject.Create(['place', Place, 'ui', UIToJSON(FRunner.ShownUI)]);
end;

function TTourSession.DoSteps: TJSONData;
var
  Steps: TJSONArray;
  Step: TTourStep;
begin
  RequireTour;
  Steps := TJSONArray.Create;
  for Step in FTour.Steps do
    Steps.Add(TJSONObject.Create(['id', Step.Id, 'say', Step.Say, 'line', TourStepLine(Step.Say)]));
  Result := TJSONObject.Create(['steps', Steps]);
end;

function TTourSession.Handle(const Method: string; Params: TJSONObject): TJSONData;
begin
  case Method of
    'editor_tour_list': Result := DoList(Params);
    'editor_tour_start': Result := DoStart(Params);
    'editor_tour_state':
    begin
      RequireTour;
      Result := StateToJSON(Params);
    end;
    'editor_tour_next': Result := DoNext(Params);
    'editor_tour_goto': Result := DoGoTo(Params);
    'editor_tour_actions': Result := DoActions(Params);
    'editor_tour_act': Result := DoAct(Params);
    'editor_tour_steps': Result := DoSteps;
    'editor_tour_end':
    begin
      Stop;
      Result := TJSONObject.Create(['ended', True]);
    end;
    else
      raise EApiError.Create(RPC_METHOD_NOT_FOUND, Format(rsApiNoMethod, [Method]));
  end;
end;

end.
