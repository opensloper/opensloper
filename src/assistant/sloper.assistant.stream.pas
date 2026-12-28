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

// A streamed Messages API response, read as it arrives: server-sent events
// split into event and data, and the assistant message rebuilt from them
// block by block, exactly as the API sent it, since thinking blocks must go
// back unchanged on the next request. No LCL dependency.
unit Sloper.Assistant.Stream;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpjson;

type
  TAssistantTextEvent = procedure(const Text: string) of object;

  // Builds the assistant message from the stream's events
  TMessageAssembler = class
  private
    FContent: TJSONArray;
    // Each tool_use block's input, as the deltas give it
    FPartialInputs: TStringList;
    FStopReason, FModel, FErrorText: string;
    FFinished: boolean;
    // For each block, whether its end came
    FEnded: array of boolean;
    FHostEnded, FBroken: boolean;
    FHostMessage: string;
    FInvalidInputs: TStringList;
    FOnText: TAssistantTextEvent;
    procedure StartBlock(Event: TJSONObject);
    procedure Delta(Event: TJSONObject);
    procedure StopBlock(Event: TJSONObject);
    function Block(Index: integer): TJSONObject;
  public
    constructor Create;
    destructor Destroy; override;
    // Ends the answer as one that cannot be read: ErrorText says so, and
    // whatever else comes is left out
    procedure Refuse;
    // One event's data; unknown events are ignored
    procedure Event(const EventName, Data: string);
    // The content, which the caller takes over
    function TakeContent: TJSONArray;
    // The same for an answer cut off at a limit, with only what can be sent
    // back: finished blocks, and text as far as it came. No unfinished tool
    // call or reasoning, and no reasoning at the end with nothing after it.
    function TakeCutContent: TJSONArray;
    // The raw input of a tool_use whose input was not valid JSON, or ''
    function InvalidInput(const ToolUseId: string): string;
    property StopReason: string read FStopReason;
    // message_stop came: the message is whole. A stream that ends without it
    // was cut off, and its blocks may be part-written
    property Finished: boolean read FFinished;
    // Refuse was called, so no more of it is wanted
    property Broken: boolean read FBroken;
    // The host ended the answer at a limit of its own, before it was whole
    property HostEnded: boolean read FHostEnded;
    // The host's words for it, or ''
    property HostMessage: string read FHostMessage;
    property Model: string read FModel;
    // An error event's message on one line, or ''
    property ErrorText: string read FErrorText;
    // Text as it streams, for showing
    property OnText: TAssistantTextEvent read FOnText write FOnText;
  end;

  // Splits the response into its events, however it is cut into pieces, and
  // gives each complete one to the assembler
  TEventReader = class
  private
    FAssembler: TMessageAssembler;
    FBuffer: rawbytestring;
    FTaken: int64;
    FEventName, FData: string;
    procedure Line(const Text: string);
  public
    constructor Create(AAssembler: TMessageAssembler);
    procedure Add(const Piece: rawbytestring);
  end;

const
  // The longest answer taken, in bytes as streamed: far over what a model writes
  ANSWER_LIMIT = 32 * 1024 * 1024;

resourcestring
  rsAssistantBadAnswer = 'The answer could not be read, so it was stopped.';

// After a refusal part-way through, the API rules for sending it back: before
// the last fallback block, thinking, tool_use and unpaired server tool blocks
// are left out. Content without a fallback block is unchanged.
procedure DropBeforeFallback(Content: TJSONArray);

implementation

uses
  StrUtils, Sloper.Core.HostText, Sloper.Core.JSON;

const
  LINE_END = #10;
  FALLBACK_TYPE = 'fallback';

constructor TMessageAssembler.Create;
begin
  inherited Create;
  FContent := TJSONArray.Create;
  FPartialInputs := TStringList.Create;
  FInvalidInputs := TStringList.Create;
end;

destructor TMessageAssembler.Destroy;
begin
  FreeAndNil(FContent);
  FreeAndNil(FPartialInputs);
  FreeAndNil(FInvalidInputs);
  inherited Destroy;
end;

function TMessageAssembler.TakeContent: TJSONArray;
begin
  Result := FContent;
  FContent := TJSONArray.Create;
end;

function TMessageAssembler.TakeCutContent: TJSONArray;

  function Whole(Index: integer): boolean;
  var
    Item: TJSONObject;
  begin
    Item := Block(Index);
    if not Assigned(Item) then
      Exit(False);
    case Item.Get('type', '') of
      '': Result := False;
      // The API takes no empty text
      'text': Result := Trim(Item.Get('text', '')) <> '';
      'thinking': Result := FEnded[Index] and (Item.Get('signature', '') <> '');
      'tool_use': Result := FEnded[Index] and (InvalidInput(Item.Get('id', '')) = '');
      else
        Result := FEnded[Index];
    end;
  end;

var
  Index: integer;
begin
  SetLength(FEnded, FContent.Count);
  for Index := FContent.Count - 1 downto 0 do
    if not Whole(Index) then
      FContent.Delete(Index);
  DropBeforeFallback(FContent);
  while (FContent.Count > 0) and AnsiMatchStr(FContent.Objects[FContent.Count - 1].Get('type', ''),
      ['thinking', 'redacted_thinking', FALLBACK_TYPE]) do
    FContent.Delete(FContent.Count - 1);
  Result := TakeContent;
end;

function TMessageAssembler.InvalidInput(const ToolUseId: string): string;
begin
  Result := FInvalidInputs.Values[ToolUseId];
end;

function TMessageAssembler.Block(Index: integer): TJSONObject;
begin
  if (Index < 0) or (Index >= FContent.Count) or (FContent.Items[Index].JSONType <> jtObject) then
    Exit(nil);
  Result := FContent.Objects[Index];
end;

procedure TMessageAssembler.Refuse;
begin
  FBroken := True;
  FErrorText := rsAssistantBadAnswer;
end;

procedure TMessageAssembler.Event(const EventName, Data: string);
var
  Item: TJSONObject;
  Err, EventType: string;
  Part: TJSONData;
begin
  if FBroken or not ParseJSONObject(Data, Item, Err) then
    Exit;
  try
    EventType := Item.Get('type', EventName);
    case EventType of
      'message_start':
      begin
        Part := Item.Find('message');
        if Assigned(Part) and (Part.JSONType = jtObject) then
          FModel := TJSONObject(Part).Get('model', '');
      end;
      'content_block_start': StartBlock(Item);
      'content_block_delta': Delta(Item);
      'content_block_stop': StopBlock(Item);
      'message_stop': FFinished := True;
      'host_end':
      begin
        FHostEnded := True;
        FHostMessage := HostText(Item.Get('message', ''));
      end;
      'message_delta':
      begin
        Part := Item.Find('delta');
        if Assigned(Part) and (Part.JSONType = jtObject) then
          FStopReason := TJSONObject(Part).Get('stop_reason', FStopReason);
      end;
      'error':
      begin
        Part := Item.Find('error');
        if Assigned(Part) and (Part.JSONType = jtObject) then
          FErrorText := TJSONObject(Part).Get('message', Data)
        else
          FErrorText := Data;
        FErrorText := HostText(FErrorText);
      end;
    end;
  finally
    FreeAndNil(Item);
  end;
end;

procedure TMessageAssembler.StartBlock(Event: TJSONObject);
var
  Index: integer;
  Started: TJSONData;
begin
  Index := Event.Get('index', FContent.Count);
  Started := Event.Find('content_block');
  if not Assigned(Started) or (Started.JSONType <> jtObject) then
    Exit;
  // Blocks come in order, so a gap would only be filled up for nothing
  if (Index < 0) or (Index > FContent.Count) then
  begin
    Refuse;
    Exit;
  end;
  if Index < FContent.Count then
    FContent.Delete(Index);
  FContent.Insert(Index, Started.Clone);
  if TJSONObject(Started).Get('type', '') = 'text' then
    if Assigned(FOnText) and (TJSONObject(Started).Get('text', '') <> '') then
      FOnText(TJSONObject(Started).Get('text', ''));
end;

procedure TMessageAssembler.Delta(Event: TJSONObject);
var
  Target, Changed: TJSONObject;
  Change: TJSONData;
  Index: integer;

  procedure Append(const FieldName, Text: string);
  begin
    Target.Strings[FieldName] := Target.Get(FieldName, '') + Text;
  end;

begin
  Index := Event.Get('index', -1);
  Target := Block(Index);
  Change := Event.Find('delta');
  if not Assigned(Target) or not Assigned(Change) or (Change.JSONType <> jtObject) then
    Exit;
  Changed := TJSONObject(Change);
  case Changed.Get('type', '') of
    'text_delta':
    begin
      Append('text', Changed.Get('text', ''));
      if Assigned(FOnText) then
        FOnText(Changed.Get('text', ''));
    end;
    'thinking_delta': Append('thinking', Changed.Get('thinking', ''));
    'signature_delta': Append('signature', Changed.Get('signature', ''));
    'input_json_delta':
      FPartialInputs.Values[IntToStr(Index)] := FPartialInputs.Values[IntToStr(Index)] + Changed.Get('partial_json', '');
  end;
end;

// A tool's input is parsed strictly once it is whole; input that does not
// parse is kept, so the tool is not run and Claude is told
procedure TMessageAssembler.StopBlock(Event: TJSONObject);
var
  Target, Input: TJSONObject;
  Index: integer;
  Raw, Err: string;
begin
  Index := Event.Get('index', -1);
  Target := Block(Index);
  if not Assigned(Target) then
    Exit;
  if Length(FEnded) < FContent.Count then
    SetLength(FEnded, FContent.Count);
  FEnded[Index] := True;
  if Target.Get('type', '') <> 'tool_use' then
    Exit;
  Raw := FPartialInputs.Values[IntToStr(Index)];
  if Trim(Raw) = '' then
    Exit;
  if ParseJSONObject(Raw, Input, Err) then
  begin
    if Target.IndexOfName('input') >= 0 then
      Target.Delete('input');
    Target.Add('input', Input);
  end
  else
    FInvalidInputs.Values[Target.Get('id', '')] := Raw;
end;

procedure DropBeforeFallback(Content: TJSONArray);
var
  Index, Boundary: integer;
  BlockType: string;
  Paired: TStringList;
begin
  Boundary := -1;
  for Index := 0 to Content.Count - 1 do
    if (Content.Items[Index].JSONType = jtObject) and (Content.Objects[Index].Get('type', '') = FALLBACK_TYPE) then
      Boundary := Index;
  if Boundary < 0 then
    Exit;
  // Server tool uses answered before the boundary stay
  Paired := TStringList.Create;
  try
    for Index := 0 to Boundary - 1 do
      if (Content.Items[Index].JSONType = jtObject) and AnsiEndsStr('_tool_result', Content.Objects[Index].Get('type', '')) then
        Paired.Add(Content.Objects[Index].Get('tool_use_id', ''));
    for Index := Boundary - 1 downto 0 do
    begin
      if Content.Items[Index].JSONType <> jtObject then
        Continue;
      BlockType := Content.Objects[Index].Get('type', '');
      if (BlockType = 'thinking') or (BlockType = 'redacted_thinking') or (BlockType = 'tool_use') or
        ((BlockType = 'server_tool_use') and (Paired.IndexOf(Content.Objects[Index].Get('id', '')) < 0)) then
        Content.Delete(Index);
    end;
  finally
    FreeAndNil(Paired);
  end;
end;

constructor TEventReader.Create(AAssembler: TMessageAssembler);
begin
  inherited Create;
  FAssembler := AAssembler;
end;

procedure TEventReader.Line(const Text: string);
begin
  if Text = '' then
  begin
    // A blank line ends the event
    if FData <> '' then
      FAssembler.Event(FEventName, FData);
    FEventName := '';
    FData := '';
  end
  else if Text.StartsWith('event:') then
    FEventName := Trim(Copy(Text, Length('event:') + 1, MaxInt))
  else if Text.StartsWith('data:') then
  begin
    if FData <> '' then
      FData := FData + LINE_END;
    FData := FData + TrimLeft(Copy(Text, Length('data:') + 1, MaxInt));
  end;
end;

procedure TEventReader.Add(const Piece: rawbytestring);
var
  EndAt: integer;
  Text: string;
begin
  Inc(FTaken, Length(Piece));
  if FTaken > ANSWER_LIMIT then
  begin
    FBuffer := '';
    if not FAssembler.Broken then
      FAssembler.Refuse;
    Exit;
  end;
  FBuffer := FBuffer + Piece;
  EndAt := Pos(LINE_END, FBuffer);
  while EndAt > 0 do
  begin
    Text := Copy(FBuffer, 1, EndAt - 1);
    Delete(FBuffer, 1, EndAt);
    if (Text <> '') and (Text[Length(Text)] = #13) then
      SetLength(Text, Length(Text) - 1);
    Line(Text);
    EndAt := Pos(LINE_END, FBuffer);
  end;
end;

end.
