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

// What a host that offers Claude answers, apart from Claude's own stream: a
// refusal, and the state of the user's use. The spec is in
// documents/design/claude-through-a-host.md. The host's own message is shown
// as plain text, else the app's. No LCL dependency and no networking.
unit Sloper.Assistant.HostAnswers;

{$mode ObjFPC}{$H+}

interface

type
  // How a question ended
  TAssistantOutcome = (
    // None has been asked, or it has not ended
    aoNone, aoAnswered, aoFailed, aoStopped,
    // Cut off at a limit, so it can be carried on
    aoLimit,
    // The conversation has outgrown what can be sent
    aoTooLong,
    // Through a host only, from here on
    aoSignedOut,
    // The host does not offer this user Claude
    aoNotOffered,
    // The user's share is used
    aoUsedUp,
    // Not for now; not tried again by itself
    aoUnavailable);

  THostRefusal = record
    Outcome: TAssistantOutcome;
    // The request may be sent again after a wait
    TryAgain: boolean;
    Message: string;
    // When the user's share starts again, in UTC
    HasResets: boolean;
    Resets: TDateTime;
  end;

  TAssistantUse = record
    Available: boolean;
    // The share left, from 0 to 1, when there is a limit
    HasLeft: boolean;
    Left: double;
    HasResets: boolean;
    Resets: TDateTime;
    // Why it is not available
    Outcome: TAssistantOutcome;
    Message: string;
  end;

// Text is the answer's; RetryAfter its header in seconds, or 0
function ReadHostRefusal(Status: integer; const Text: string; RetryAfter: integer): THostRefusal;
// The answer to a request for the state of use; False when it breaks the spec
function ReadAssistantUse(const Text: string; out Use: TAssistantUse): boolean;

// The same, for an answer of any status: a refusal, or one that breaks the
// spec, is a use that is not available, with why
function ReadUseAnswer(Status: integer; const Text: string): TAssistantUse;

const
  // A longer Retry-After is not waited for, in seconds
  LONGEST_RETRY_AFTER = 60;

resourcestring
  rsAssistantHostSignedOut = 'You are signed out of the host. Sign in again to go on.';
  rsAssistantHostNotOffered = 'The host does not offer you Claude.';
  rsAssistantHostUsedUp = 'Your share of Claude is used up.';
  rsAssistantHostUnavailable = 'The host cannot offer Claude for now.';
  rsAssistantHostRefused = 'The host refused the request (HTTP status %d).';

implementation

uses
  SysUtils, DateUtils, Math, fpjson, Sloper.Core.HostText, Sloper.Core.JSON;

type
  TRefusalCode = record
    Code: string;
    Outcome: TAssistantOutcome;
    TryAgain: boolean;
  end;

const
  HTTP_OK_LOW = 200;
  HTTP_OK_HIGH = 299;
  HTTP_UNAUTHORIZED = 401;
  HTTP_NOT_FOUND = 404;
  HTTP_TOO_LARGE = 413;
  HTTP_TOO_MANY = 429;
  HTTP_SERVER_ERROR = 500;
  REFUSAL_CODES: array[0..7] of TRefusalCode = (
    (Code: 'signed_out'; Outcome: aoSignedOut; TryAgain: False),
    (Code: 'not_offered'; Outcome: aoNotOffered; TryAgain: False),
    (Code: 'used_up'; Outcome: aoUsedUp; TryAgain: False),
    (Code: 'too_many'; Outcome: aoFailed; TryAgain: True),
    (Code: 'busy'; Outcome: aoFailed; TryAgain: True),
    (Code: 'unavailable'; Outcome: aoUnavailable; TryAgain: False),
    (Code: 'too_large'; Outcome: aoTooLong; TryAgain: False),
    (Code: 'invalid'; Outcome: aoFailed; TryAgain: False));

function FindCode(const Code: string; out Found: TRefusalCode): boolean;
var
  Candidate: TRefusalCode;
begin
  Found := Default(TRefusalCode);
  for Candidate in REFUSAL_CODES do
    if Candidate.Code = Code then
    begin
      Found := Candidate;
      Exit(True);
    end;
  Result := False;
end;

// The app's words for an outcome, '' for one that has none of its own
function OwnMessage(Outcome: TAssistantOutcome): string;
begin
  case Outcome of
    aoSignedOut: Result := rsAssistantHostSignedOut;
    aoNotOffered: Result := rsAssistantHostNotOffered;
    aoUsedUp: Result := rsAssistantHostUsedUp;
    aoUnavailable: Result := rsAssistantHostUnavailable;
    else
      Result := '';
  end;
end;

procedure ReadResets(Answer: TJSONObject; out HasResets: boolean; out Resets: TDateTime);
var
  Text: string;
begin
  Resets := 0;
  HasResets := GetJSONString(Answer, 'resets', Text) and TryISO8601ToDate(Text, Resets, True);
end;

function ReadHostRefusal(Status: integer; const Text: string; RetryAfter: integer): THostRefusal;
var
  Answer: TJSONObject;
  Code, Err: string;
  Found: TRefusalCode;
begin
  Result := Default(THostRefusal);
  Code := '';
  if ParseJSONObject(Text, Answer, Err) then
  try
    GetJSONString(Answer, 'error', Code);
    if GetJSONString(Answer, 'message', Result.Message) then
      Result.Message := HostText(Result.Message);
    ReadResets(Answer, Result.HasResets, Result.Resets);
  finally
    FreeAndNil(Answer);
  end;
  // The host has no assistant there any more, whatever answered
  if Status = HTTP_NOT_FOUND then
    Result.Outcome := aoNotOffered
  else if FindCode(Code, Found) then
  begin
    Result.Outcome := Found.Outcome;
    Result.TryAgain := Found.TryAgain;
  end
  else
    case Status of
      HTTP_UNAUTHORIZED: Result.Outcome := aoSignedOut;
      HTTP_TOO_LARGE: Result.Outcome := aoTooLong;
      else
      begin
        Result.Outcome := aoFailed;
        Result.TryAgain := (Status = HTTP_TOO_MANY) or (Status >= HTTP_SERVER_ERROR);
      end;
    end;
  if RetryAfter > LONGEST_RETRY_AFTER then
    Result.TryAgain := False;
  if Result.Message = '' then
    Result.Message := OwnMessage(Result.Outcome);
  if Result.Message = '' then
    Result.Message := Format(rsAssistantHostRefused, [Status]);
end;

function ReadAssistantUse(const Text: string; out Use: TAssistantUse): boolean;
var
  Answer: TJSONObject;
  Code, Err: string;
  Found: TRefusalCode;
begin
  Use := Default(TAssistantUse);
  if not ParseJSONObject(Text, Answer, Err) then
    Exit(False);
  try
    Result := GetJSONBoolean(Answer, 'available', Use.Available);
    if not Result then
      Exit;
    Use.HasLeft := GetJSONNumber(Answer, 'left', Use.Left);
    Use.Left := EnsureRange(Use.Left, 0, 1);
    ReadResets(Answer, Use.HasResets, Use.Resets);
    if Use.Available then
      Exit;
    if GetJSONString(Answer, 'error', Code) and FindCode(Code, Found) and (OwnMessage(Found.Outcome) <> '') then
      Use.Outcome := Found.Outcome
    else
      Use.Outcome := aoUnavailable;
    if GetJSONString(Answer, 'message', Use.Message) then
      Use.Message := HostText(Use.Message);
    if Use.Message = '' then
      Use.Message := OwnMessage(Use.Outcome);
  finally
    FreeAndNil(Answer);
  end;
end;

function ReadUseAnswer(Status: integer; const Text: string): TAssistantUse;
var
  Refusal: THostRefusal;
begin
  if InRange(Status, HTTP_OK_LOW, HTTP_OK_HIGH) then
  begin
    if not ReadAssistantUse(Text, Result) then
    begin
      Result.Outcome := aoUnavailable;
      Result.Message := rsAssistantHostUnavailable;
    end;
    Exit;
  end;
  Refusal := ReadHostRefusal(Status, Text, 0);
  Result := Default(TAssistantUse);
  Result.Outcome := Refusal.Outcome;
  // Nothing else the host can say is about this user or for good
  if not (Result.Outcome in [aoSignedOut, aoNotOffered, aoUsedUp]) then
    Result.Outcome := aoUnavailable;
  Result.Message := Refusal.Message;
  Result.HasResets := Refusal.HasResets;
  Result.Resets := Refusal.Resets;
end;

end.
