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

// The web Design app's conversation with Claude, as the editor_assistant_
// methods. The page sends each request to the host, gives the answer back as
// it comes and draws the pictures; the conversation, the tools and the rules
// for both stay here. Not MCP tools. No LCL dependency and no networking.

// Each answers with where the conversation is: `step`, and with it
//   send: `request`, the body to post
//   wait: `waitMs`; then the same body is posted again
//   tool: `tool`, the name of the one editor_assistant_tool runs next
//   picture: `svg`, to draw `width` by `height` pixels as a PNG
//   finished: `outcome`, `message`, and `resets`, when the user's share
//     starts again, if the host says
// and `note`, something to show the user, when there is one.

//   start     `question`, and `measurements`, whether Claude may read them
//   continue  `measurements`; carries on after the outcome limit
//   receive   `text`, a piece of the answer; answers with the `text` to show
//   end       `status`, and for a refusal `text` and `retryAfter`, in seconds
//   lost      `reason`; no answer, or the connection was lost
//   tool      `ui`, the window as ui_state gives it: `file`, `selection` (IDs),
//             `labels` and `view`
//   picture   `png` as base64, or `error`, why it could not be drawn
//   stop, clear (New Conversation)
//   use       `status` and `text`, the host's answer about the user's use;
//             answers with `available`, `left`, `resets`, `outcome` and `message`
unit Sloper.Assistant.Session;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpjson, Sloper.Document.PatternDocument, Sloper.API.Server, Sloper.API.Methods, Sloper.Assistant.Conversation;

const
  ASSISTANT_METHOD_PREFIX = 'editor_assistant_';

type
  TAssistantSession = class
  private
    FDocument: TPatternDocument;
    FApi: TApiServer;
    FMethods: TApiMethodArray;
    FConversation: TAssistantConversation;
    // The document's Generation the conversation began on
    FGeneration: integer;
    // The window, as the call under way gave it; not owned
    FWindow: TJSONObject;
    // The page is drawing a picture for the tool
    FPicturing: boolean;
    FText, FNote: string;
    procedure Shown(const Text: string);
    procedure Noted(const Text: string);
    function WindowState: TJSONObject;
    function Offered(const ToolName: string): boolean;
    procedure DropConversation;
    // Ends a conversation that another pattern or a change of the
    // measurements choice has made out of date
    procedure DropOutdated(SharesMeasurements: boolean);
    procedure RequireConversation;
    function State: TJSONObject;
    // Claude asked for a PNG, which the engine cannot draw: the page does
    function AskForPicture(Input: TJSONObject): TJSONObject;
    function DoStart(Params: TJSONObject): TJSONData;
    function DoContinue(Params: TJSONObject): TJSONData;
    function DoReceive(Params: TJSONObject): TJSONData;
    function DoEnd(Params: TJSONObject): TJSONData;
    function DoTool(Params: TJSONObject): TJSONData;
    function DoPicture(Params: TJSONObject): TJSONData;
    function DoUse(Params: TJSONObject): TJSONData;
  public
    constructor Create(ADocument: TPatternDocument);
    destructor Destroy; override;
    // The answer to an editor_assistant_ method; EApiError when it is refused
    function Handle(const Method: string; Params: TJSONObject): TJSONData;
  end;

// The API's methods Claude is offered in the web app: none that opens or
// writes files, or changes the measurements
function WebAssistantMethods: TApiMethodArray;

resourcestring
  rsAssistantWeb = 'The user works in the web app, in their browser. You cannot save or export the pattern, or change a ' +
    'measurement: say which measurement to change and to what, and the user does it in the Measurements tab.';
  rsAssistantNotAsked = 'Nothing has been asked yet';
  rsAssistantNoMethod = 'Unknown method: %s';
  rsAssistantNoPicture = 'No picture was asked for';
  rsAssistantNotOffered = 'There is no tool named %s here';
  rsAssistantPictureWidth = 'The width must be from %d to %d pixels';
  rsAssistantPictureEmpty = 'The area to draw has no width or no height';

implementation

uses
  Classes, StrUtils, DateUtils, Math, Sloper.Core.JSON, Sloper.Core.Units, Sloper.Core.Evaluator, Sloper.API.Rpc,
  Sloper.Assistant.HostAnswers;

const
  WEB_LEFT_OUT: array[0..4] of string = ('open', 'save', 'export', 'use_measurements', 'set_measurement');
  HOST_APP_DESIGN = 'design';
  STEP_NAMES: array[TAssistantStep] of string = ('send', 'wait', 'tool', 'finished');
  STEP_PICTURE = 'picture';
  OUTCOME_NAMES: array[TAssistantOutcome] of string = ('none', 'answered', 'failed', 'stopped', 'limit', 'tooLong', 'signedOut',
    'notOffered', 'usedUp', 'unavailable');
  RENDER_TOOL = 'render';
  PICTURE_FORMAT = 'png';
  PICTURE_WIDTH = 1600;
  PICTURE_MIN_WIDTH = 16;
  VIEW_BOX = 'viewBox="';
  // Longer than any box is written
  VIEW_BOX_LENGTH = 200;
  HTTP_OK_LOW = 200;
  HTTP_OK_HIGH = 299;

function WebAssistantMethods: TApiMethodArray;
var
  Method, Kept: TApiMethod;
  Param: TApiParam;
begin
  Result := nil;
  for Method in ApiMethods do
  begin
    if AnsiMatchStr(Method.Name, WEB_LEFT_OUT) then
      Continue;
    Kept := Method;
    // The engine has no files, so a pattern to import from comes as text
    if Method.Name = 'import_variables' then
    begin
      Kept.Params := nil;
      for Param in Method.Params do
        if Param.Name <> 'path' then
          Insert(Param, Kept.Params, Length(Kept.Params));
    end;
    Insert(Kept, Result, Length(Result));
  end;
end;

constructor TAssistantSession.Create(ADocument: TPatternDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FMethods := WebAssistantMethods;
end;

destructor TAssistantSession.Destroy;
begin
  DropConversation;
  inherited Destroy;
end;

procedure TAssistantSession.Shown(const Text: string);
begin
  FText := FText + Text;
end;

procedure TAssistantSession.Noted(const Text: string);
begin
  FNote := Text;
end;

function TAssistantSession.WindowState: TJSONObject;
var
  Selection: TJSONArray;
  Key: string;
  Node: TEvalNode;
  Item: TJSONEnum;
begin
  if not Assigned(FWindow) then
    raise EApiError.Create(RPC_REFUSED, Format(rsApiMissingParam, ['ui']));
  Selection := TJSONArray.Create;
  if FWindow.Find('selection') is TJSONArray then
    for Item in FWindow.Arrays['selection'] do
    begin
      Key := '';
      if Item.Value.JSONType in [jtNumber, jtString] then
        Key := Item.Value.AsString;
      Node := FDocument.Pattern.FindNode(Key);
      if Assigned(Node) then
        Selection.Add(NodeReference(Node));
    end;
  Result := TJSONObject.Create(['file', FWindow.Get('file', ''), 'modified', FDocument.Modified, 'units',
    MEASURE_UNIT_NAMES[FDocument.Pattern.Units], 'selection', Selection, 'labels', FWindow.Get('labels', '')]);
  if FWindow.Find('view') is TJSONObject then
    Result.Add('view', FWindow.Objects['view'].Clone);
end;

function TAssistantSession.Offered(const ToolName: string): boolean;
var
  Method: TApiMethod;
begin
  for Method in FMethods do
    if Method.Name = ToolName then
      Exit(True);
  Result := False;
end;

procedure TAssistantSession.DropConversation;
begin
  FPicturing := False;
  FreeAndNil(FConversation);
  FreeAndNil(FApi);
end;

procedure TAssistantSession.DropOutdated(SharesMeasurements: boolean);
begin
  if not Assigned(FConversation) then
    Exit;
  if FGeneration <> FDocument.Generation then
    FNote := rsAssistantNewForPattern
  else if FConversation.SharesMeasurements <> SharesMeasurements then
    FNote := rsAssistantNewForMeasurements
  else
    Exit;
  DropConversation;
end;

procedure TAssistantSession.RequireConversation;
begin
  if not Assigned(FConversation) then
    raise EApiError.Create(RPC_REFUSED, rsAssistantNotAsked);
end;

function TAssistantSession.State: TJSONObject;
var
  Outcome: TAssistantOutcome;
begin
  if not Assigned(FConversation) then
    Result := TJSONObject.Create(['step', STEP_NAMES[asFinished], 'outcome', OUTCOME_NAMES[aoNone], 'message', ''])
  else
  begin
    Result := TJSONObject.Create(['step', STEP_NAMES[FConversation.Step]]);
    case FConversation.Step of
      asSend: Result.Add('request', FConversation.Request);
      asWait: Result.Add('waitMs', FConversation.WaitMs);
      asTool: Result.Add('tool', FConversation.ToolName);
      asFinished:
      begin
        Outcome := FConversation.Outcome;
        Result.Add('outcome', OUTCOME_NAMES[Outcome]);
        Result.Add('message', FConversation.Problem);
        if FConversation.HasResets then
          Result.Add('resets', DateToISO8601(FConversation.Resets, True));
      end;
    end;
  end;
  if FNote <> '' then
    Result.Add('note', FNote);
end;

function TAssistantSession.DoStart(Params: TJSONObject): TJSONData;
var
  Question: string;
  SharesMeasurements: boolean;
begin
  Question := RequireString(Params, 'question');
  SharesMeasurements := BooleanParam(Params, 'measurements');
  DropOutdated(SharesMeasurements);
  if not Assigned(FConversation) then
  begin
    FApi := TApiServer.CreateFor(FDocument);
    FApi.ChangePrefix := rsClaudeChange;
    FApi.OpensFiles := False;
    FApi.WithholdsFiles := True;
    FApi.SharesMeasurements := SharesMeasurements;
    FApi.OnWindowState := @WindowState;
    FConversation := TAssistantConversation.CreateFor(FMethods, AssistantSystemPrompt + LineEnding + LineEnding + rsAssistantWeb);
    FConversation.HostApp := HOST_APP_DESIGN;
    FConversation.SharesMeasurements := SharesMeasurements;
    FConversation.OnText := @Shown;
    FConversation.OnNote := @Noted;
    FGeneration := FDocument.Generation;
  end;
  FConversation.Start(Question);
  Result := State;
end;

// Out of date, there is nothing left to carry on, and the note says why
function TAssistantSession.DoContinue(Params: TJSONObject): TJSONData;
begin
  RequireConversation;
  DropOutdated(BooleanParam(Params, 'measurements'));
  if Assigned(FConversation) then
    FConversation.CarryOn;
  Result := State;
end;

function TAssistantSession.DoReceive(Params: TJSONObject): TJSONData;
begin
  FConversation.Receive(RequireString(Params, 'text'));
  Result := TJSONObject.Create(['text', FText]);
end;

function TAssistantSession.DoEnd(Params: TJSONObject): TJSONData;
var
  Status, RetryAfter: integer;
begin
  if not GetJSONInteger(Params, 'status', Status) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['status']));
  if not GetJSONInteger(Params, 'retryAfter', RetryAfter) then
    RetryAfter := 0;
  FConversation.EndAnswer(Status, OptionalString(Params, 'text'), RetryAfter);
  Result := State;
end;

function TAssistantSession.AskForPicture(Input: TJSONObject): TJSONObject;
var
  Width, Height: integer;
  Params: TJSONObject;
  Output: TJSONData;
  Svg: string;
  Box: TStringArray;
  BoxWidth, BoxHeight: double;
  Formats: TFormatSettings;
begin
  Formats := DefaultFormatSettings;
  Formats.DecimalSeparator := '.';
  Width := PICTURE_WIDTH;
  if Assigned(Input.Find('width')) and (not GetJSONInteger(Input, 'width', Width) or not InRange(Width, PICTURE_MIN_WIDTH,
    ASSISTANT_MAX_PICTURE)) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsAssistantPictureWidth, [PICTURE_MIN_WIDTH, ASSISTANT_MAX_PICTURE]));
  Output := nil;
  Params := TJSONObject(Input.Clone);
  try
    Params.Strings['format'] := 'svg';
    if Assigned(Params.Find('width')) then
      Params.Delete('width');
    Output := FApi.CallMethod(RENDER_TOOL, Params);
    Svg := TJSONObject(Output).Get('svg', '');
  finally
    FreeAndNil(Output);
    FreeAndNil(Params);
  end;
  // Its shape, from the viewBox: x, y, width and height
  Box := Copy(Svg, Pos(VIEW_BOX, Svg) + Length(VIEW_BOX), VIEW_BOX_LENGTH).Split(['"'])[0].Split([' ']);
  if (Length(Box) <> 4) or not TryStrToFloat(Box[2], BoxWidth, Formats) or not TryStrToFloat(Box[3], BoxHeight, Formats) or
    (BoxWidth <= 0) or (BoxHeight <= 0) then
    raise EApiError.Create(RPC_REFUSED, rsAssistantPictureEmpty);
  // Refused here rather than drawn first
  Height := Max(1, Round(Min(Width * BoxHeight / BoxWidth, MaxInt)));
  if Height > ASSISTANT_MAX_PICTURE then
    raise EApiError.Create(RPC_REFUSED, Format(rsAssistantPictureTooLarge, [Width, Height, ASSISTANT_MAX_PICTURE]));
  FPicturing := True;
  Result := TJSONObject.Create(['step', STEP_PICTURE, 'svg', Svg, 'width', Width, 'height', Height]);
end;

function TAssistantSession.DoTool(Params: TJSONObject): TJSONData;
var
  Use, Input: TJSONObject;
  Output: TJSONData;
  ToolName: string;
begin
  FPicturing := False;
  // A call still pending when the user opened another pattern would act on it
  // with what Claude learned from the one before; the question stops
  if FGeneration <> FDocument.Generation then
  begin
    FConversation.Stop;
    FNote := rsAssistantAnotherPattern;
    Exit(State);
  end;
  Use := FConversation.Tool;
  // Its input is no good, or no tool is due
  if not Assigned(Use) then
  begin
    FConversation.RunTool;
    Exit(State);
  end;
  ToolName := Use.Get('name', '');
  Input := Use.Objects['input'];
  if Params.Find('ui') is TJSONObject then
    FWindow := Params.Objects['ui'];
  try
    try
      if not Offered(ToolName) then
        raise EApiError.Create(RPC_METHOD_NOT_FOUND, Format(rsAssistantNotOffered, [ToolName]));
      if (ToolName = RENDER_TOOL) and (OptionalString(Input, 'format') = PICTURE_FORMAT) then
        Exit(AskForPicture(Input));
      Output := FApi.CallMethod(ToolName, Input);
      try
        FConversation.AnswerTool(ToolContent(Output), False);
      finally
        FreeAndNil(Output);
      end;
    except
      on Failure: Exception do
        FConversation.AnswerTool(ToolFailureContent(Failure), True);
    end;
  finally
    FWindow := nil;
  end;
  Result := State;
end;

function TAssistantSession.DoPicture(Params: TJSONObject): TJSONData;
var
  Output: TJSONObject;
begin
  if not FPicturing then
    raise EApiError.Create(RPC_REFUSED, rsAssistantNoPicture);
  FPicturing := False;
  Output := TJSONObject.Create(['format', PICTURE_FORMAT, 'png', OptionalString(Params, 'png')]);
  try
    try
      if OptionalString(Params, 'png') = '' then
        raise EApiError.Create(RPC_REFUSED, OptionalString(Params, 'error'));
      FConversation.AnswerTool(ToolContent(Output), False);
    except
      on Failure: Exception do
        FConversation.AnswerTool(ToolFailureContent(Failure), True);
    end;
  finally
    FreeAndNil(Output);
  end;
  Result := State;
end;

function TAssistantSession.DoUse(Params: TJSONObject): TJSONData;
var
  Status: integer;
  Text: string;
  Use: TAssistantUse;
  Refusal: THostRefusal;
begin
  if not GetJSONInteger(Params, 'status', Status) then
    raise EApiError.Create(RPC_INVALID_PARAMS, Format(rsApiMissingParam, ['status']));
  Text := OptionalString(Params, 'text');
  if not InRange(Status, HTTP_OK_LOW, HTTP_OK_HIGH) then
  begin
    Refusal := ReadHostRefusal(Status, Text, 0);
    Use := Default(TAssistantUse);
    Use.Outcome := Refusal.Outcome;
    // Nothing else the host can say is about this user or for good
    if not (Use.Outcome in [aoSignedOut, aoNotOffered, aoUsedUp]) then
      Use.Outcome := aoUnavailable;
    Use.Message := Refusal.Message;
    Use.HasResets := Refusal.HasResets;
    Use.Resets := Refusal.Resets;
  end
  else if not ReadAssistantUse(Text, Use) then
  begin
    Use.Outcome := aoUnavailable;
    Use.Message := rsAssistantHostUnavailable;
  end;
  Result := TJSONObject.Create(['available', Use.Available, 'outcome', OUTCOME_NAMES[Use.Outcome], 'message', Use.Message]);
  if Use.HasLeft then
    TJSONObject(Result).Add('left', Use.Left);
  if Use.HasResets then
    TJSONObject(Result).Add('resets', DateToISO8601(Use.Resets, True));
end;

function TAssistantSession.Handle(const Method: string; Params: TJSONObject): TJSONData;
var
  Step: string;
begin
  FText := '';
  FNote := '';
  Step := Copy(Method, Length(ASSISTANT_METHOD_PREFIX) + 1, MaxInt);
  case Step of
    'start': Exit(DoStart(Params));
    'continue': Exit(DoContinue(Params));
    'use': Exit(DoUse(Params));
    'clear':
    begin
      DropConversation;
      Exit(State);
    end;
    'receive', 'end', 'lost', 'tool', 'picture', 'stop': RequireConversation;
    else
      raise EApiError.Create(RPC_METHOD_NOT_FOUND, Format(rsAssistantNoMethod, [Method]));
  end;
  case Step of
    'receive': Result := DoReceive(Params);
    'end': Result := DoEnd(Params);
    'tool': Result := DoTool(Params);
    'picture': Result := DoPicture(Params);
    'lost':
    begin
      FConversation.ConnectionLost(OptionalString(Params, 'reason'));
      Result := State;
    end;
    else
    begin
      FPicturing := False;
      FConversation.Stop;
      Result := State;
    end;
  end;
end;

end.
