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

// What the Claude tabs and Preferences show of the choice between the user's
// own key and the host (Sloper.Assistant.Choice)
unit Sloper.Tests.AssistantChoice;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Core.Settings, Sloper.Assistant.HostAccess, Sloper.Assistant.HostAnswers,
  Sloper.Assistant.Choice, Sloper.Tests.TestCase;

type
  TTestAssistantChoice = class(TOSTestCase)
  private
    // A host at an address, not asked yet, and no key
    FWays: TAssistantWays;
    FView: TAssistantView;
    procedure HostIs(State: THostAssistantState; const Message: string);
    procedure SignedIn;
    procedure Refused(Outcome: TAssistantOutcome; const Message: string);
    procedure View(Choice: TAssistantThrough; HasKey: boolean);
    procedure CheckGoes(const Msg: string; Through: TAssistantThrough; CanAsk, ShowsList: boolean);
    procedure CheckOffers(const Msg: string; CanRetry, CanSignIn, CanSetKey: boolean);
    procedure CheckSays(const Msg, Part: string);
  protected
    procedure SetUp; override;
  published
    procedure TestKeyAlone;
    procedure TestHostAlone;
    procedure TestBothAreListed;
    procedure TestNeither;
    procedure TestNeitherWithAHostToSignInTo;
    procedure TestChosenHostSignedOut;
    procedure TestChosenHostHasNoAssistant;
    procedure TestChosenHostGone;
    procedure TestChosenKeyMissing;
    procedure TestUsedUp;
    procedure TestNotOffered;
    procedure TestUnavailable;
    procedure TestNotReached;
    procedure TestWaitingForTheHost;
    procedure TestKeyDoesNotWait;
    procedure TestShareLeft;
    procedure TestNames;
    procedure TestRecipients;
    procedure TestNeeds;
    procedure TestLastAnswerKept;
    procedure TestLastAnswerOfAnotherHostDropped;
  end;

implementation

uses
  testregistry;

const
  HOST_NAME = 'Stand-in Files';
  HOST_ORIGIN = 'https://files.example.com';
  HOST_SHORT = 'files.example.com';
  OUT_OF_REACH = 'No answer.';

procedure TTestAssistantChoice.SetUp;
begin
  inherited SetUp;
  FWays := Default(TAssistantWays);
  FWays.Address := HOST_SHORT;
end;

procedure TTestAssistantChoice.HostIs(State: THostAssistantState; const Message: string);
begin
  FWays.Looked := True;
  FWays.Found := Default(THostAssistant);
  FWays.Found.State := State;
  FWays.Found.Name := HOST_NAME;
  FWays.Found.Origin := HOST_ORIGIN;
  FWays.Found.Message := Message;
end;

procedure TTestAssistantChoice.SignedIn;
begin
  HostIs(hsSignedIn, '');
  FWays.Found.HasUse := True;
  FWays.Found.Use.Available := True;
end;

procedure TTestAssistantChoice.Refused(Outcome: TAssistantOutcome; const Message: string);
begin
  SignedIn;
  FWays.Found.Use.Available := False;
  FWays.Found.Use.Outcome := Outcome;
  FWays.Found.Use.Message := Message;
end;

procedure TTestAssistantChoice.View(Choice: TAssistantThrough; HasKey: boolean);
begin
  FWays.Choice := Choice;
  FWays.HasKey := HasKey;
  FView := ViewAssistant(FWays);
end;

procedure TTestAssistantChoice.CheckGoes(const Msg: string; Through: TAssistantThrough; CanAsk, ShowsList: boolean);
begin
  AssertEquals(Msg + ': through', Ord(Through), Ord(FView.Through));
  AssertEquals(Msg + ': can ask', CanAsk, FView.CanAsk);
  AssertEquals(Msg + ': list', ShowsList, FView.ShowsList);
end;

procedure TTestAssistantChoice.CheckOffers(const Msg: string; CanRetry, CanSignIn, CanSetKey: boolean);
begin
  AssertEquals(Msg + ': try again', CanRetry, FView.CanRetry);
  AssertEquals(Msg + ': sign in', CanSignIn, FView.CanSignIn);
  AssertEquals(Msg + ': set a key', CanSetKey, FView.CanSetKey);
end;

procedure TTestAssistantChoice.CheckSays(const Msg, Part: string);
begin
  AssertTrue(Msg + ': ' + FView.State, Pos(Part, FView.State) > 0);
end;

procedure TTestAssistantChoice.TestKeyAlone;
begin
  FWays.Address := '';
  View(atUnset, True);
  CheckGoes('no host', atKey, True, False);
  CheckOffers('no host', False, False, False);
  AssertEquals('nothing to say', '', FView.State);
  HostIs(hsSignedOut, 'Sign in.');
  View(atUnset, True);
  CheckGoes('signed out', atKey, True, False);
  CheckOffers('signed out', False, False, False);
end;

procedure TTestAssistantChoice.TestHostAlone;
begin
  SignedIn;
  View(atUnset, False);
  CheckGoes('host', atHost, True, False);
  CheckOffers('host', False, False, False);
end;

procedure TTestAssistantChoice.TestBothAreListed;
begin
  SignedIn;
  View(atUnset, True);
  CheckGoes('no choice', atKey, True, True);
  View(atHost, True);
  CheckGoes('host chosen', atHost, True, True);
  View(atKey, True);
  CheckGoes('key chosen', atKey, True, True);
end;

procedure TTestAssistantChoice.TestNeither;
begin
  FWays.Address := '';
  View(atUnset, False);
  CheckGoes('neither', atKey, False, False);
  AssertFalse('nothing to type', FView.CanType);
  CheckOffers('neither', False, False, True);
  AssertEquals('says the key', rsThroughSetUpKey, AssistantSetUpText(FWays));
end;

procedure TTestAssistantChoice.TestNeitherWithAHostToSignInTo;
begin
  HostIs(hsSignedOut, 'Sign in.');
  View(atUnset, False);
  CheckGoes('signed out', atHost, False, False);
  CheckOffers('signed out', False, True, True);
  AssertTrue('names the host', Pos(HOST_NAME, AssistantSetUpText(FWays)) > 0);
end;

// The choice is the user's, so a key there is offered and never used by itself
procedure TTestAssistantChoice.TestChosenHostSignedOut;
begin
  HostIs(hsSignedOut, 'Sign in to it.');
  View(atHost, True);
  CheckGoes('signed out', atHost, False, True);
  CheckOffers('signed out', False, True, False);
  CheckSays('why', 'Sign in to it.');
  CheckSays('the key', rsThroughChooseKey);
end;

procedure TTestAssistantChoice.TestChosenHostHasNoAssistant;
begin
  HostIs(hsNone, 'It does not offer Claude.');
  View(atHost, True);
  CheckGoes('none', atHost, False, True);
  CheckOffers('none', False, False, False);
  CheckSays('why', 'It does not offer Claude.');
end;

procedure TTestAssistantChoice.TestChosenHostGone;
begin
  FWays.Address := '';
  View(atHost, False);
  CheckGoes('no host', atHost, False, False);
  AssertFalse('not waiting', FView.Waiting);
  CheckOffers('no host', False, False, True);
  CheckSays('why', rsHostAssistantNoHost);
end;

procedure TTestAssistantChoice.TestChosenKeyMissing;
begin
  SignedIn;
  View(atKey, False);
  CheckGoes('no key', atKey, False, True);
  CheckOffers('no key', False, False, True);
  CheckSays('the host', HOST_NAME);
end;

procedure TTestAssistantChoice.TestUsedUp;
begin
  Refused(aoUsedUp, 'All used.');
  FWays.Found.Use.HasResets := True;
  FWays.Found.Use.Resets := EncodeDate(2027, 1, 1);
  View(atHost, True);
  CheckGoes('used up', atHost, False, True);
  CheckOffers('used up', True, False, False);
  AssertTrue('a question can be typed', FView.CanType);
  CheckSays('why', 'All used. ' + Copy(rsThroughResets, 1, Pos('%', rsThroughResets) - 1));
  CheckSays('the key', rsThroughChooseKey);
  View(atHost, False);
  CheckOffers('used up, no key', True, False, True);
  CheckSays('how to set a key', rsThroughSetKey);
end;

procedure TTestAssistantChoice.TestNotOffered;
begin
  Refused(aoNotOffered, 'Not for you.');
  View(atHost, False);
  CheckGoes('not offered', atHost, False, False);
  CheckOffers('not offered', False, False, True);
  AssertFalse('nothing to type', FView.CanType);
end;

procedure TTestAssistantChoice.TestUnavailable;
begin
  Refused(aoUnavailable, 'Not now.');
  View(atHost, True);
  CheckGoes('unavailable', atHost, False, True);
  CheckOffers('unavailable', True, False, False);
  View(atKey, True);
  CheckGoes('the key goes on', atKey, True, True);
  AssertEquals('nothing to say', '', FView.State);
end;

procedure TTestAssistantChoice.TestNotReached;
begin
  HostIs(hsNotReached, OUT_OF_REACH);
  View(atHost, True);
  CheckGoes('chosen', atHost, False, True);
  CheckOffers('chosen', True, False, False);
  CheckSays('why', OUT_OF_REACH);
  View(atUnset, False);
  CheckOffers('no choice', True, False, True);
  CheckSays('no choice', OUT_OF_REACH);
end;

procedure TTestAssistantChoice.TestWaitingForTheHost;
begin
  View(atUnset, False);
  AssertTrue('no choice', FView.Waiting);
  CheckOffers('no choice', False, False, False);
  CheckSays('no choice', HOST_SHORT);
  View(atHost, True);
  AssertTrue('host chosen', FView.Waiting);
end;

procedure TTestAssistantChoice.TestKeyDoesNotWait;
begin
  View(atUnset, True);
  AssertFalse('not waiting', FView.Waiting);
  CheckGoes('key', atKey, True, False);
end;

procedure TTestAssistantChoice.TestShareLeft;
begin
  SignedIn;
  View(atHost, False);
  AssertEquals('no limit', '', FView.State);
  FWays.Found.Use.HasLeft := True;
  // Never shown as more than is left
  FWays.Found.Use.Left := 0.809;
  View(atHost, False);
  AssertEquals(Format(rsThroughLeft, [80]), FView.State);
  View(atKey, True);
  AssertEquals('not with the key', '', FView.State);
end;

procedure TTestAssistantChoice.TestNames;
begin
  AssertEquals('address', HOST_SHORT, AssistantHostName(FWays));
  FWays.Address := '';
  AssertEquals('none', rsThroughHost, AssistantHostName(FWays));
  SignedIn;
  AssertEquals('its own', HOST_NAME, ThroughCaption(atHost, FWays));
  AssertEquals('key', rsThroughKey, ThroughCaption(atKey, FWays));
end;

procedure TTestAssistantChoice.TestRecipients;
begin
  SignedIn;
  AssertEquals('key', rsThroughAnthropic, AssistantRecipient(atKey, FWays));
  AssertEquals('host', Format(rsThroughHostRecipient, [HOST_NAME]), AssistantRecipient(atHost, FWays));
end;

procedure TTestAssistantChoice.TestNeeds;
begin
  SignedIn;
  FWays.HasKey := True;
  AssertEquals('both ready', '', AssistantNeeds(FWays));
  FWays.HasKey := False;
  AssertEquals('key', rsThroughNeedsKey, AssistantNeeds(FWays));
  HostIs(hsNone, 'No Claude.');
  AssertEquals('both', rsThroughNeedsKey + LineEnding + 'No Claude.', AssistantNeeds(FWays));
  FWays := Default(TAssistantWays);
  FWays.HasKey := True;
  AssertEquals('no host', rsThroughNeedsHost, AssistantNeeds(FWays));
end;

procedure TTestAssistantChoice.TestLastAnswerKept;
var
  Lost: THostAssistant;
begin
  Lost := Default(THostAssistant);
  Lost.State := hsNotReached;
  Lost.Origin := HOST_ORIGIN;
  Lost.Message := OUT_OF_REACH;
  SignedIn;
  FWays.Found := LatestAnswer(FWays.Found, Lost);
  View(atHost, True);
  CheckGoes('signed in', atHost, False, True);
  CheckOffers('signed in', True, False, False);
  CheckSays('why', OUT_OF_REACH);
  HostIs(hsSignedOut, '');
  AssertEquals('signed out', Ord(hsSignedOut), Ord(LatestAnswer(FWays.Found, Lost).State));
  AssertEquals('nothing known', Ord(hsNotReached), Ord(LatestAnswer(Default(THostAssistant), Lost).State));
end;

procedure TTestAssistantChoice.TestLastAnswerOfAnotherHostDropped;
var
  Lost: THostAssistant;
begin
  Lost := Default(THostAssistant);
  Lost.State := hsNotReached;
  Lost.Origin := 'https://other.example.com';
  SignedIn;
  AssertEquals(Ord(hsNotReached), Ord(LatestAnswer(FWays.Found, Lost).State));
end;

initialization
  RegisterTest(TTestAssistantChoice);

end.
