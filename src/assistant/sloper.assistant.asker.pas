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

// Asks Claude and waits: drives a conversation's steps through a transport,
// on the calling thread, which in the window is a worker. No LCL dependency.
unit Sloper.Assistant.Asker;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.API.Methods, Sloper.Assistant.Conversation, Sloper.Assistant.Http;

type
  TAssistantAsker = class(TAssistantConversation)
  private
    FTransport: TAssistantTransport;
    FCancelled: boolean;
    // Sends the request and gives the answer to the conversation
    procedure Send;
    procedure Wait(Milliseconds: integer);
    // The steps, until the question has ended
    function Drive(out Reason: string): boolean;
  public
    // Takes over Transport; the tools and instructions are the design app's
    constructor Create(ATransport: TAssistantTransport);
    // For another app: its own methods as tools and its own instructions
    constructor CreateFor(ATransport: TAssistantTransport; const AMethods: TApiMethodArray; const ASystem: string);
    destructor Destroy; override;
    // Sends the user's message and runs Claude's tool calls until it answers;
    // False with the reason when it stopped short
    function Ask(const UserText: string; out Reason: string): boolean;
    // Carries on a question cut off at a limit, as Ask does a new one
    function AskOn(out Reason: string): boolean;
    // From any thread: the request in progress stops at the next event
    procedure Cancel;
  end;

implementation

const
  HTTP_OK = 200;
  WAIT_STEP_MS = 100;

type
  // Ends a request whose answer cannot be read
  EBadAnswer = class(Exception);

  // A stream the transport writes the answer into: each piece goes to the
  // conversation, unless the user has stopped it, which raises EAbort
  TAnswerSink = class(TStream)
  private
    FAsker: TAssistantAsker;
  public
    constructor Create(AAsker: TAssistantAsker);
    function Write(const Buffer; Count: longint): longint; override;
    function Read(var Buffer; Count: longint): longint; override;
    function Seek(const Offset: int64; Origin: TSeekOrigin): int64; override;
  end;

constructor TAnswerSink.Create(AAsker: TAssistantAsker);
begin
  inherited Create;
  FAsker := AAsker;
end;

function TAnswerSink.Write(const Buffer; Count: longint): longint;
var
  Piece: rawbytestring;
begin
  if FAsker.FCancelled then
    raise EAbort.Create('');
  Piece := '';
  if Count > 0 then
  begin
    SetLength(Piece, Count);
    Move(Buffer, Piece[1], Count);
  end;
  FAsker.Receive(Piece);
  if FAsker.BadAnswer then
    raise EBadAnswer.Create('');
  Result := Count;
end;

function TAnswerSink.Read(var Buffer; Count: longint): longint;
begin
  Result := 0;
end;

function TAnswerSink.Seek(const Offset: int64; Origin: TSeekOrigin): int64;
begin
  Result := 0;
end;

constructor TAssistantAsker.Create(ATransport: TAssistantTransport);
begin
  inherited Create;
  FTransport := ATransport;
end;

constructor TAssistantAsker.CreateFor(ATransport: TAssistantTransport; const AMethods: TApiMethodArray; const ASystem: string);
begin
  inherited CreateFor(AMethods, ASystem);
  FTransport := ATransport;
end;

destructor TAssistantAsker.Destroy;
begin
  FreeAndNil(FTransport);
  inherited Destroy;
end;

procedure TAssistantAsker.Cancel;
begin
  FCancelled := True;
  // A request waiting on the server ends now, not when data next comes
  FTransport.Abort;
end;

procedure TAssistantAsker.Wait(Milliseconds: integer);
var
  Waited: integer;
begin
  Waited := 0;
  while (Waited < Milliseconds) and not FCancelled do
  begin
    Sleep(WAIT_STEP_MS);
    Inc(Waited, WAIT_STEP_MS);
  end;
end;

procedure TAssistantAsker.Send;
var
  Sink: TAnswerSink;
  Status, RetryAfter: integer;
  ErrorText: string;
begin
  Sink := TAnswerSink.Create(Self);
  try
    try
      Status := FTransport.Post(Request, Sink, ErrorText, RetryAfter);
    except
      on EAbort do
      begin
        Stop;
        Exit;
      end;
      // The conversation knows what was wrong with it
      on EBadAnswer do
      begin
        EndAnswer(HTTP_OK, '', 0);
        Exit;
      end;
      on Failure: Exception do
      begin
        // Stop shuts the connection down, which fails the request
        if FCancelled then
          Stop
        else
          ConnectionLost(Failure.Message);
        Exit;
      end;
    end;
  finally
    FreeAndNil(Sink);
  end;
  EndAnswer(Status, ErrorText, RetryAfter);
end;

function TAssistantAsker.Ask(const UserText: string; out Reason: string): boolean;
begin
  FCancelled := False;
  Start(UserText);
  Result := Drive(Reason);
end;

function TAssistantAsker.AskOn(out Reason: string): boolean;
begin
  FCancelled := False;
  CarryOn;
  Result := Drive(Reason);
end;

function TAssistantAsker.Drive(out Reason: string): boolean;
begin
  while Step <> asFinished do
  begin
    if Step = asWait then
      Wait(WaitMs);
    if FCancelled then
      Stop
    else if Step = asTool then
      RunTool
    else
      Send;
  end;
  Reason := Problem;
  Result := Answered;
end;

end.
