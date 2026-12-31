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

// What Claude goes through, as a Claude tab and Preferences show it: the
// user's own Anthropic key or the host they are signed in to. From the user's
// choice and what is known of the two, it works out what can be used, what to
// say when the chosen one cannot, and what to offer then. Nothing here changes
// the choice, as the two are paid for differently. No LCL dependency and no
// networking.
unit Sloper.Assistant.Choice;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Settings, Sloper.Assistant.HostAccess;

type
  // What is known
  TAssistantWays = record
    // The user's, or what the conversation under way goes through
    Choice: TAssistantThrough;
    // The user has a key of their own
    HasKey: boolean;
    // The host's address in the settings, '' for none
    Address: string;
    // Found holds an answer; False until the first one about this address
    Looked: boolean;
    Found: THostAssistant;
  end;

  TAssistantView = record
    // What a question goes through; atKey or atHost
    Through: TAssistantThrough;
    // The one chosen can be used, and so can the other
    Usable, OtherUsable: boolean;
    // A question can be asked now
    CanAsk: boolean;
    // It can be typed, if not asked yet
    CanType: boolean;
    // The host has not answered yet, so there is nothing to say
    Waiting: boolean;
    // Both are offered in a list; otherwise the one chosen is named
    ShowsList: boolean;
    // The share left, or why nothing can be asked; '' for nothing to say
    State: string;
    // What the user can do about it
    CanRetry, CanSignIn, CanSetKey: boolean;
  end;

function ViewAssistant(const Ways: TAssistantWays): TAssistantView;
// The host for the user: what it calls itself, else its address
function AssistantHostName(const Ways: TAssistantWays): string;
function ThroughCaption(Through: TAssistantThrough; const Ways: TAssistantWays): string;
// Who the questions go to, for the text that says what is sent
function AssistantRecipient(Through: TAssistantThrough; const Ways: TAssistantWays): string;
// How to set Claude up, when neither can be used
function AssistantSetUpText(const Ways: TAssistantWays): string;
// What each one that cannot be used needs, a line each, for Preferences
function AssistantNeeds(const Ways: TAssistantWays): string;
// What is known after the host was asked again: without an answer, what it
// last said, but that nothing can be asked now
function LatestAnswer(const Last, Found: THostAssistant): THostAssistant;

resourcestring
  rsThroughKey = 'My Anthropic API key';
  rsThroughHost = 'The host';
  rsThroughUses = 'Claude uses';
  rsThroughUsesOnly = 'Claude uses: %s';
  rsThroughAsking = 'Asking %s about Claude...';
  rsThroughLeft = '%d%% of your share of Claude is left.';
  rsThroughResets = 'It starts again %s.';
  rsThroughNoKey = 'There is no Anthropic API key.';
  rsThroughChooseKey = 'You can choose your own API key instead.';
  rsThroughSetKey = 'You can use an Anthropic API key of your own instead, set in Edit → Preferences → General → AI Assistants.';
  rsThroughChooseHost = 'You can choose %s instead.';
  rsThroughAnthropic = 'Anthropic';
  rsThroughHostRecipient = '%s, and from there to Anthropic';
  rsThroughSetUpKey = 'Claude needs your Anthropic API key. Set it in Edit → Preferences → General → AI Assistants.';
  rsThroughSetUpBoth = 'Claude needs your Anthropic API key, set in Edit → Preferences → General → AI Assistants. Or sign in to %s, which offers Claude.';
  rsThroughNeedsKey = 'To use your own key, type it in the box above.';
  rsThroughNeedsHost = 'To use a host that offers Claude, sign in to it under Cloud Storage.';

implementation

uses
  SysUtils, DateUtils, Math, Sloper.Net.Host, Sloper.Assistant.HostAnswers;

// The date and time as the user's system writes them
function LocalTimeText(Moment: TDateTime): string;
begin
  Result := FormatDateTime('ddddd t', UniversalTimeToLocal(Moment));
end;

function Sentences(const First, Second: string): string;
begin
  Result := Trim(First + ' ' + Second);
end;

function HostHasAssistant(const Ways: TAssistantWays): boolean;
begin
  Result := Ways.Looked and (Ways.Found.State in [hsSignedOut, hsSignedIn]);
end;

function HostUsable(const Ways: TAssistantWays): boolean;
begin
  Result := Ways.Looked and (Ways.Found.State = hsSignedIn);
end;

function UseText(const Use: TAssistantUse): string;
begin
  Result := Use.Message;
  // Rounded down, so none left is never shown as some
  if Use.Available and Use.HasLeft then
    Result := Format(rsThroughLeft, [Floor(Use.Left * 100)]);
  if (Result <> '') and Use.HasResets then
    Result := Sentences(Result, Format(rsThroughResets, [LocalTimeText(Use.Resets)]));
end;

// The other way, once the host cannot be used
function KeyInstead(const Ways: TAssistantWays): string;
begin
  if Ways.HasKey then
    Result := rsThroughChooseKey
  else
    Result := rsThroughSetKey;
end;

function ViewAssistant(const Ways: TAssistantWays): TAssistantView;
var
  Refused: boolean;
begin
  Result := Default(TAssistantView);
  Result.Through := AssistantThroughNow(Ways.Choice, Ways.HasKey, HostHasAssistant(Ways));
  if Result.Through = atKey then
  begin
    Result.Usable := Ways.HasKey;
    Result.OtherUsable := HostUsable(Ways);
  end
  else
  begin
    Result.Usable := HostUsable(Ways);
    Result.OtherUsable := Ways.HasKey;
  end;
  Refused := (Result.Through = atHost) and Result.Usable and Ways.Found.HasUse and not Ways.Found.Use.Available;
  Result.CanAsk := Result.Usable and not Refused;
  Result.CanType := Result.CanAsk or Refused and (Ways.Found.Use.Outcome <> aoNotOffered);
  Result.ShowsList := Result.OtherUsable;
  Result.Waiting := not Ways.Looked and (Ways.Address <> '') and not Result.CanAsk;
  if Result.Waiting then
  begin
    Result.State := Format(rsThroughAsking, [AssistantHostName(Ways)]);
    Exit;
  end;
  Result.CanSetKey := not Ways.HasKey and not Result.CanAsk;
  Result.CanSignIn := not Result.CanAsk and Ways.Looked and (Ways.Found.State = hsSignedOut);
  Result.CanRetry := not Result.CanAsk and (Refused and (Ways.Found.Use.Outcome <> aoNotOffered) or Ways.Looked and
    (Ways.Found.State = hsNotReached));
  if Result.Through = atHost then
  begin
    if Result.Usable and Ways.Found.HasUse then
      Result.State := UseText(Ways.Found.Use)
    else if not Result.Usable then
    begin
      Result.State := Ways.Found.Message;
      if Result.State = '' then
        Result.State := rsHostAssistantNoHost;
    end;
    if not Result.CanAsk then
      Result.State := Sentences(Result.State, KeyInstead(Ways));
  end
  else if not Result.Usable then
    if Result.OtherUsable then
      Result.State := Sentences(rsThroughNoKey, Format(rsThroughChooseHost, [AssistantHostName(Ways)]))
    else if Ways.Looked and (Ways.Found.State = hsNotReached) then
      Result.State := Ways.Found.Message;
end;

function AssistantHostName(const Ways: TAssistantWays): string;
var
  Origin, Err: string;
begin
  Result := Ways.Found.Name;
  if Result <> '' then
    Exit;
  if not HostOrigin(Ways.Address, Origin, Err) then
    Exit(rsThroughHost);
  Result := Copy(Origin, Pos('://', Origin) + Length('://'), Length(Origin));
end;

function ThroughCaption(Through: TAssistantThrough; const Ways: TAssistantWays): string;
begin
  if Through = atHost then
    Result := AssistantHostName(Ways)
  else
    Result := rsThroughKey;
end;

function AssistantRecipient(Through: TAssistantThrough; const Ways: TAssistantWays): string;
begin
  if Through = atHost then
    Result := Format(rsThroughHostRecipient, [AssistantHostName(Ways)])
  else
    Result := rsThroughAnthropic;
end;

function AssistantSetUpText(const Ways: TAssistantWays): string;
begin
  if HostHasAssistant(Ways) then
    Result := Format(rsThroughSetUpBoth, [AssistantHostName(Ways)])
  else
    Result := rsThroughSetUpKey;
end;

function AssistantNeeds(const Ways: TAssistantWays): string;
var
  Host: string;
begin
  Result := '';
  if not Ways.HasKey then
    Result := rsThroughNeedsKey;
  if HostUsable(Ways) then
    Exit;
  if Trim(Ways.Address) = '' then
    Host := rsThroughNeedsHost
  else if not Ways.Looked then
    Host := Format(rsThroughAsking, [AssistantHostName(Ways)])
  else
    Host := Ways.Found.Message;
  if Result <> '' then
    Result := Result + LineEnding;
  Result := Result + Host;
end;

function LatestAnswer(const Last, Found: THostAssistant): THostAssistant;
begin
  if (Found.State <> hsNotReached) or (Last.Name = '') or (Last.Origin <> Found.Origin) then
    Exit(Found);
  Result := Last;
  Result.Message := Found.Message;
  if Last.State <> hsSignedIn then
    Exit;
  Result.HasUse := True;
  Result.Use := Default(TAssistantUse);
  Result.Use.Outcome := aoUnavailable;
  Result.Use.Message := Found.Message;
end;

end.
