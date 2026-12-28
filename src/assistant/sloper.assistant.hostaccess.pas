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

// The assistant of the host the user is signed in to, as a desktop app finds
// it: whether the host has one, whether the user can ask now, and the key to
// ask with. What a host offers can change, so the apps look again when the
// Claude tab or Preferences opens. Looking may wait for the network or the
// system's key store, so an app does it as a THostAssistantTask, on a thread
// of its own. No LCL dependency.
unit Sloper.Assistant.HostAccess;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Core.Settings, Sloper.Net.Host, Sloper.Assistant.HostAnswers;

type
  THostAssistantState = (
    // No host is set, or it has no assistant
    hsNone,
    // It has one, and the user has to sign in to use it
    hsSignedOut,
    // It has one, and the user is signed in; Use says whether they can ask
    hsSignedIn,
    // The host gave no answer, so whether it has one is not known
    hsNotReached);

  THostAssistant = record
    State: THostAssistantState;
    // What the host calls itself, once it has answered
    Name: string;
    // The host, as HostOrigin gives it; '' for none
    Origin: string;
    // For THostTransport, with hsSignedIn only. Never shown.
    Url, Key: string;
    // Why it cannot be used, for the user; never holds a key
    Message: string;
    // With hsSignedIn, when asked for
    HasUse: boolean;
    Use: TAssistantUse;
  end;

  THostAssistantDone = procedure(const Found: THostAssistant) of object;

  // Looks for the assistant of the host at Address and frees itself; OnDone
  // comes on the main thread
  THostAssistantTask = class(TThread)
  private
    FAddress: string;
    FWithUse: boolean;
    FClient: THostClient;
    FFound: THostAssistant;
    FOnDone: THostAssistantDone;
    procedure CallDone;
  protected
    procedure Execute; override;
  public
    constructor Create(const Address: string; WithUse: boolean; AOnDone: THostAssistantDone);
    destructor Destroy; override;
    // On the main thread, before OnDone: ends it soon, without OnDone. The
    // task may not be used after this or after OnDone.
    procedure Forget;
  end;

// The assistant of the host at Address, as the user typed it. WithUse also
// asks for the state of the user's use, which only the Claude tab needs. A
// key the host no longer takes is removed, as the other apps' checks do.
function FindHostAssistant(Client: THostClient; const Address: string; WithUse: boolean): THostAssistant;
// What the Claude tab goes through: the user's choice when there is one,
// whether or not it can be used now, as the two are paid for differently;
// without one, the user's own key, else the host when it has an assistant
function AssistantThroughNow(Choice: TAssistantThrough; HasKey, HostHasAssistant: boolean): TAssistantThrough;

resourcestring
  rsHostAssistantNoHost = 'You are not signed in to a host.';
  rsHostAssistantNone = '%s does not offer Claude.';
  rsHostAssistantSignIn = 'Sign in to %s to use its Claude.';

implementation

uses
  Sloper.Net.Account, Sloper.Net.KeyStore;

function FindHostAssistant(Client: THostClient; const Address: string; WithUse: boolean): THostAssistant;
var
  Info: THostInfo;
  Err, Text: string;
  Status: integer;
begin
  Result := Default(THostAssistant);
  if not HostOrigin(Address, Result.Origin, Err) then
  begin
    Result.Message := rsHostAssistantNoHost;
    Exit;
  end;
  case Client.Find(Result.Origin, Info, Err) of
    haDone: ;
    haRefused:
    begin
      Result.Message := Err;
      Exit;
    end;
    else
    begin
      Result.State := hsNotReached;
      Result.Message := Err;
      Exit;
    end;
  end;
  Result.Name := Info.StorageName;
  if Info.AssistantUrl = '' then
  begin
    Result.Message := Format(rsHostAssistantNone, [Result.Name]);
    Exit;
  end;
  Result.State := hsSignedOut;
  if not ReadHostKey(Result.Origin, Result.Key, Err) then
  begin
    Result.Message := Err;
    Exit;
  end;
  Result.Message := Format(rsHostAssistantSignIn, [Result.Name]);
  if Result.Key = '' then
    Exit;
  Result.State := hsSignedIn;
  Result.Url := Info.AssistantUrl;
  Result.Message := '';
  if not WithUse then
    Exit;
  Result.HasUse := True;
  if Client.AssistantUse(Info, Result.Key, Status, Text, Err) <> haDone then
  begin
    Result.Use.Outcome := aoUnavailable;
    Result.Use.Message := Err;
  end
  else
    Result.Use := ReadUseAnswer(Status, Text);
  Result.Message := Result.Use.Message;
  if Result.Use.Outcome = aoSignedOut then
  begin
    DropRefusedKey(Result.Origin, Result.Key);
    Result.State := hsSignedOut;
    Result.Url := '';
    Result.Key := '';
  end;
end;

function AssistantThroughNow(Choice: TAssistantThrough; HasKey, HostHasAssistant: boolean): TAssistantThrough;
begin
  Result := Choice;
  if Result <> atUnset then
    Exit;
  if HostHasAssistant and not HasKey then
    Result := atHost
  else
    Result := atKey;
end;

constructor THostAssistantTask.Create(const Address: string; WithUse: boolean; AOnDone: THostAssistantDone);
begin
  FAddress := Address;
  FWithUse := WithUse;
  FOnDone := AOnDone;
  FClient := THostClient.Create;
  FreeOnTerminate := True;
  inherited Create(False);
end;

destructor THostAssistantTask.Destroy;
begin
  FreeAndNil(FClient);
  inherited Destroy;
end;

procedure THostAssistantTask.Execute;
begin
  try
    FFound := FindHostAssistant(FClient, FAddress, FWithUse);
  except
    on Failure: Exception do
    begin
      FFound := Default(THostAssistant);
      FFound.State := hsNotReached;
      FFound.Message := Failure.Message;
    end;
  end;
  Synchronize(@CallDone);
end;

procedure THostAssistantTask.CallDone;
begin
  if Assigned(FOnDone) then
    FOnDone(FFound);
end;

procedure THostAssistantTask.Forget;
begin
  FOnDone := nil;
  FClient.Abort;
end;

end.
