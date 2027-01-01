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

// The desktop apps' sign-in to a host, which they share through the key kept
// on the computer: who is signed in, signing in and signing out. Each may
// wait for the network, the user's browser or the system's key store, so an
// app runs them as a TAccountTask, on a thread of its own. No LCL dependency.
unit Sloper.Net.Account;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Net.Host, Sloper.Net.SignIn;

type
  TAccountStatus = record
    // A key for the host is kept on this computer
    SignedIn: boolean;
    // For the user: who is signed in, or why not. Never holds a key.
    Text: string;
  end;

  TAccountAction = (acCheck, acSignIn, acSignOut);

  TAccountDone = procedure(Action: TAccountAction; const Status: TAccountStatus) of object;

  // Runs one action for the host at Address and frees itself. The events come
  // on the main thread.
  TAccountTask = class(TThread)
  private
    FAction: TAccountAction;
    FAddress: string;
    FClient: THostClient;
    FSignIn: TSignIn;
    FStatus: TAccountStatus;
    FOnDone: TAccountDone;
    FOnOpenBrowser: TOpenBrowserEvent;
    FOnAskCode: TAskCodeEvent;
    FUrl, FProblem, FCode: string;
    FOpened, FCodeGiven, FForgotten: boolean;
    function OpenBrowser(const Url: string): boolean;
    procedure CallOpenBrowser;
    function AskCode(const Problem: string; out Code: string): boolean;
    procedure CallAskCode;
    procedure CallDone;
  protected
    procedure Execute; override;
  public
    // OnOpenBrowser and OnAskCode are needed only for acSignIn
    constructor Create(AAction: TAccountAction; const Address: string; AOnDone: TAccountDone;
      AOnOpenBrowser: TOpenBrowserEvent = nil; AOnAskCode: TAskCodeEvent = nil);
    destructor Destroy; override;
    // On the main thread, before OnDone: ends the action soon, without OnDone
    // when Forget. The task may not be used after OnDone or after Forget.
    procedure Cancel;
    procedure Forget;
    // On the main thread, from OnOpenBrowser on: whether the host can show a
    // code to type, and asking for one instead of waiting for the browser
    function CanTypeCode: boolean;
    procedure UseTypedCode;
  end;

// Who is signed in to the host at Address. A key the host no longer takes is
// removed, so it shows as signed out.
function CheckAccount(Client: THostClient; const Address: string): TAccountStatus;
// Signs in and keeps the key. One that cannot be kept is revoked again.
function SignInAccount(SignIn: TSignIn; Client: THostClient; const Address: string): TAccountStatus;
// Revokes the key on the host and removes it from this computer. Offline it
// is still removed, and so is one that cannot be read; Text then says that the
// host was not told.
function SignOutAccount(Client: THostClient; const Address: string): TAccountStatus;
// Removes Key, which the host at Origin no longer takes, from this computer,
// unless another app has signed in anew meanwhile
procedure DropRefusedKey(const Origin, Key: string);

resourcestring
  rsAccountSignedOut = 'Not signed in.';
  rsAccountSignedIn = 'Signed in to %s as %s.';
  rsAccountNotChecked = 'Signed in, but this could not be checked. %s';
  rsAccountNoStorage = '%s. Your sign-in stays on this computer until you sign out.';
  rsAccountRefused = 'Signed out: the host no longer accepts this computer''s sign-in.';
  rsAccountHostNotTold = 'Signed out on this computer, but the host was not told. Remove this computer on the host''s own pages too. %s';

implementation

uses
  Sloper.Net.KeyStore;

function NewStatus(SignedIn: boolean; const Text: string): TAccountStatus;
begin
  Result.SignedIn := SignedIn;
  Result.Text := Text;
end;

// The host's answer about a key as a status; the key itself stays
function StatusOf(Client: THostClient; const Info: THostInfo; const Key: string; out Answer: THostAnswer): TAccountStatus;
var
  User, Err: string;
begin
  Answer := Client.Session(Info, Key, User, Err);
  case Answer of
    haDone: Result := NewStatus(True, Format(rsAccountSignedIn, [Info.StorageName, User]));
    haSignedOut: Result := NewStatus(False, rsAccountRefused);
    // The host's own message, as it is
    haNotOffered: Result := NewStatus(True, Err);
    else
      Result := NewStatus(True, Trim(Format(rsAccountNotChecked, [Err])));
  end;
end;

procedure DropRefusedKey(const Origin, Key: string);
var
  Newest, Err: string;
begin
  if ReadHostKey(Origin, Newest, Err) and (Newest = Key) then
    DeleteHostKey(Origin, Err);
end;

function CheckAccount(Client: THostClient; const Address: string): TAccountStatus;
var
  Info: THostInfo;
  Origin, Key, Err: string;
  Answer: THostAnswer;
begin
  if not HostOrigin(Address, Origin, Err) then
    Exit(NewStatus(False, rsAccountSignedOut));
  if not ReadHostKey(Origin, Key, Err) then
    Exit(NewStatus(False, Err));
  if Key = '' then
    Exit(NewStatus(False, rsAccountSignedOut));
  Answer := Client.Find(Origin, Info, Err);
  // It answered, so its own part is known
  if Answer = haRefused then
    Exit(NewStatus(True, Format(rsAccountNoStorage, [Err])));
  if Answer <> haDone then
    Exit(NewStatus(True, Trim(Format(rsAccountNotChecked, [Err]))));
  Result := StatusOf(Client, Info, Key, Answer);
  if Answer = haSignedOut then
    DropRefusedKey(Origin, Key);
end;

function SignInAccount(SignIn: TSignIn; Client: THostClient; const Address: string): TAccountStatus;
var
  Key, Err, RevokeErr: string;
  Answer: THostAnswer;
begin
  case SignIn.Run(Address, ThisComputerName, Key) of
    srSignedIn: ;
    srCancelled: Exit(NewStatus(False, rsAccountSignedOut));
    else
      Exit(NewStatus(False, SignIn.Message));
  end;
  if not SaveHostKey(SignIn.Host.Origin, Key, Err) then
  begin
    Client.Revoke(SignIn.Host, Key, RevokeErr);
    Exit(NewStatus(False, Err));
  end;
  Result := StatusOf(Client, SignIn.Host, Key, Answer);
  if Answer = haSignedOut then
    DeleteHostKey(SignIn.Host.Origin, Err);
end;

function SignOutAccount(Client: THostClient; const Address: string): TAccountStatus;
var
  Info: THostInfo;
  Origin, Key, Err, HostErr: string;
  Told: boolean;
begin
  if not HostOrigin(Address, Origin, Err) then
    Exit(NewStatus(False, rsAccountSignedOut));
  Told := True;
  HostErr := '';
  // The host still takes a key that cannot be read here
  if not ReadHostKey(Origin, Key, HostErr) then
    Told := False
  else if Key <> '' then
    Told := (Client.Find(Origin, Info, HostErr) = haDone) and (Client.Revoke(Info, Key, HostErr) = haDone);
  if not DeleteHostKey(Origin, Err) then
    Exit(NewStatus(not Told, Err));
  if Told then
    Result := NewStatus(False, rsAccountSignedOut)
  else
    Result := NewStatus(False, Trim(Format(rsAccountHostNotTold, [HostErr])));
end;

constructor TAccountTask.Create(AAction: TAccountAction; const Address: string; AOnDone: TAccountDone;
  AOnOpenBrowser: TOpenBrowserEvent; AOnAskCode: TAskCodeEvent);
begin
  FAction := AAction;
  FAddress := Address;
  FOnDone := AOnDone;
  FOnOpenBrowser := AOnOpenBrowser;
  FClient := THostClient.Create;
  FSignIn := TSignIn.Create;
  FSignIn.OnOpenBrowser := @OpenBrowser;
  FOnAskCode := AOnAskCode;
  if Assigned(AOnAskCode) then
    FSignIn.OnAskCode := @AskCode;
  FreeOnTerminate := True;
  inherited Create(False);
end;

destructor TAccountTask.Destroy;
begin
  FreeAndNil(FSignIn);
  FreeAndNil(FClient);
  inherited Destroy;
end;

procedure TAccountTask.Execute;
begin
  try
    case FAction of
      acCheck: FStatus := CheckAccount(FClient, FAddress);
      acSignIn: FStatus := SignInAccount(FSignIn, FClient, FAddress);
      acSignOut: FStatus := SignOutAccount(FClient, FAddress);
    end;
  except
    on Failure: Exception do
      FStatus := NewStatus(False, Failure.Message);
  end;
  Synchronize(@CallDone);
  // Forgotten just as it was done, which cancels it like any other sign-in
  if FForgotten and (FAction = acSignIn) and FStatus.SignedIn then
    SignOutAccount(FClient, FAddress);
end;

procedure TAccountTask.CallDone;
begin
  if Assigned(FOnDone) then
    FOnDone(FAction, FStatus);
end;

procedure TAccountTask.CallOpenBrowser;
begin
  FOpened := Assigned(FOnOpenBrowser) and FOnOpenBrowser(FUrl);
end;

function TAccountTask.OpenBrowser(const Url: string): boolean;
begin
  FUrl := Url;
  FOpened := False;
  Synchronize(@CallOpenBrowser);
  Result := FOpened;
end;

procedure TAccountTask.CallAskCode;
begin
  FCodeGiven := Assigned(FOnAskCode) and FOnAskCode(FProblem, FCode);
end;

function TAccountTask.AskCode(const Problem: string; out Code: string): boolean;
begin
  FProblem := Problem;
  FCode := '';
  FCodeGiven := False;
  Synchronize(@CallAskCode);
  Code := FCode;
  Result := FCodeGiven;
end;

function TAccountTask.CanTypeCode: boolean;
begin
  Result := FSignIn.Host.TypedCode;
end;

procedure TAccountTask.UseTypedCode;
begin
  FSignIn.UseTypedCode;
end;

procedure TAccountTask.Cancel;
begin
  FSignIn.Cancel;
  // Signing out goes on, so the host is still told
  if FAction = acCheck then
    FClient.Abort;
end;

procedure TAccountTask.Forget;
begin
  FForgotten := True;
  FOnDone := nil;
  FOnOpenBrowser := nil;
  FOnAskCode := nil;
  Cancel;
end;

end.
