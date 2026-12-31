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

// What a web app's conversation with Claude works on: the pattern open in the
// Design app, or the layout open in the Publish app, with the tools for it and
// what Claude is told. The conversation itself is Sloper.Assistant.Session's.
// As the hosts of Sloper.UI.AssistantHosts, on the desktop. No LCL dependency.
unit Sloper.Assistant.Work;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, fpjson, Sloper.Document.PatternDocument, Sloper.API.Server, Sloper.API.Methods, Sloper.API.LayoutServer,
  Sloper.Output.LayoutDocument;

type
  TAssistantWork = class
  public
    // The app's name, as a host is told it
    function App: string; virtual; abstract;
    function Methods: TApiMethodArray; virtual; abstract;
    function SystemPrompt: string; virtual; abstract;
    // Grows when another file is opened
    function Generation: integer; virtual; abstract;
    // A conversation starts, on the work as it is now
    procedure Restart(SharesMeasurements: boolean); virtual;
    // Runs a tool; EApiError when it is refused. Window is the window's state
    // as the page gave it, or nil. The reply is the caller's.
    function CallTool(const ToolName: string; Input, Window: TJSONObject): TJSONData; virtual; abstract;
    // The tool's picture as SVG, when Input asks for one as a PNG, which the
    // engine cannot draw
    function Picture(const ToolName: string; Input: TJSONObject; out Svg: string): boolean; virtual; abstract;
  end;

  // The pattern open in the Design app
  TPatternWork = class(TAssistantWork)
  private
    FDocument: TPatternDocument;
    FApi: TApiServer;
    // The window, as the call under way gave it; not owned
    FWindow: TJSONObject;
    function WindowState: TJSONObject;
  public
    constructor Create(ADocument: TPatternDocument);
    destructor Destroy; override;
    function App: string; override;
    function Methods: TApiMethodArray; override;
    function SystemPrompt: string; override;
    function Generation: integer; override;
    procedure Restart(SharesMeasurements: boolean); override;
    function CallTool(const ToolName: string; Input, Window: TJSONObject): TJSONData; override;
    function Picture(const ToolName: string; Input: TJSONObject; out Svg: string): boolean; override;
  end;

  // The layout open in the Publish app, whose tools read no measurements
  TLayoutWork = class(TAssistantWork)
  private
    FDocument: TLayoutDocument;
    FServer: TLayoutApiServer;
  public
    constructor Create(ADocument: TLayoutDocument);
    destructor Destroy; override;
    function App: string; override;
    function Methods: TApiMethodArray; override;
    function SystemPrompt: string; override;
    function Generation: integer; override;
    function CallTool(const ToolName: string; Input, Window: TJSONObject): TJSONData; override;
    function Picture(const ToolName: string; Input: TJSONObject; out Svg: string): boolean; override;
  end;

// The API's methods Claude is offered in the web Design app: none that opens
// or writes files, or changes the measurements
function WebAssistantMethods: TApiMethodArray;

resourcestring
  rsAssistantWeb = 'The user works in the web app, in their browser. You cannot save or export the pattern, or change a ' +
    'measurement: say which measurement to change and to what, and the user does it in the Measurements tab.';

implementation

uses
  StrUtils, Sloper.Core.Units, Sloper.Core.Evaluator, Sloper.API.Rpc, Sloper.Assistant.Conversation;

const
  WEB_LEFT_OUT: array[0..5] of string = ('open', 'import_pattern', 'save', 'export', 'use_measurements', 'set_measurement');
  APP_DESIGN = 'design';
  APP_PUBLISH = 'publish';
  RENDER_TOOL = 'render';
  PICTURE_FORMAT = 'png';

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

procedure TAssistantWork.Restart(SharesMeasurements: boolean);
begin
end;

constructor TPatternWork.Create(ADocument: TPatternDocument);
begin
  inherited Create;
  FDocument := ADocument;
end;

destructor TPatternWork.Destroy;
begin
  FreeAndNil(FApi);
  inherited Destroy;
end;

function TPatternWork.App: string;
begin
  Result := APP_DESIGN;
end;

function TPatternWork.Methods: TApiMethodArray;
begin
  Result := WebAssistantMethods;
end;

function TPatternWork.SystemPrompt: string;
begin
  Result := AssistantSystemPrompt + LineEnding + LineEnding + rsAssistantWeb;
end;

function TPatternWork.Generation: integer;
begin
  Result := FDocument.Generation;
end;

procedure TPatternWork.Restart(SharesMeasurements: boolean);
begin
  FreeAndNil(FApi);
  FApi := TApiServer.CreateFor(FDocument);
  FApi.ChangePrefix := rsClaudeChange;
  FApi.OpensFiles := False;
  FApi.WithholdsFiles := True;
  FApi.SharesMeasurements := SharesMeasurements;
  FApi.OnWindowState := @WindowState;
end;

function TPatternWork.WindowState: TJSONObject;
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

function TPatternWork.CallTool(const ToolName: string; Input, Window: TJSONObject): TJSONData;
begin
  FWindow := Window;
  try
    Result := FApi.CallMethod(ToolName, Input);
  finally
    FWindow := nil;
  end;
end;

function TPatternWork.Picture(const ToolName: string; Input: TJSONObject; out Svg: string): boolean;
var
  Params: TJSONObject;
  Output: TJSONData;
begin
  Svg := '';
  Result := (ToolName = RENDER_TOOL) and (OptionalString(Input, 'format') = PICTURE_FORMAT);
  if not Result then
    Exit;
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
end;

constructor TLayoutWork.Create(ADocument: TLayoutDocument);
begin
  inherited Create;
  FDocument := ADocument;
  FServer := TLayoutApiServer.Create(ADocument);
  FServer.ChangePrefix := rsClaudeChange;
end;

destructor TLayoutWork.Destroy;
begin
  FreeAndNil(FServer);
  inherited Destroy;
end;

function TLayoutWork.App: string;
begin
  Result := APP_PUBLISH;
end;

function TLayoutWork.Methods: TApiMethodArray;
begin
  Result := LayoutMethods;
end;

function TLayoutWork.SystemPrompt: string;
begin
  Result := LayoutSystemPrompt;
end;

function TLayoutWork.Generation: integer;
begin
  Result := FDocument.Generation;
end;

function TLayoutWork.CallTool(const ToolName: string; Input, Window: TJSONObject): TJSONData;
begin
  Result := FServer.CallMethod(ToolName, Input);
end;

function TLayoutWork.Picture(const ToolName: string; Input: TJSONObject; out Svg: string): boolean;
begin
  Svg := '';
  Result := ToolName = RENDER_TOOL;
  if Result then
    Svg := FServer.SheetSVG;
end;

end.
