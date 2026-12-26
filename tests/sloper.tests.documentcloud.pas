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

// What the tests of a window's document in cloud storage share: a stand-in
// storage server, and waiting for the work to end.
unit Sloper.Tests.DocumentCloud;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Net.Host, Sloper.Net.CloudTask, Sloper.UI.DocumentCloud, Sloper.Tests.CloudFiles, Sloper.Tests.StandInStorage;

const
  SOON_MS = 5000;
  IDLE_MS = 10;

type
  TDocumentCloudTestCase = class(TCloudTestCase)
  private
    // The test's own, which frees it
    FAnyCloud: TDocumentCloud;
    procedure Ended(const AEnded: TCloudEnd);
    procedure Listed(const Outcome: TCloudResult);
  protected
    FServer: TStandInStorage;
    FEnded: TCloudEnd;
    FEndCount, FListCount: integer;
    FListed: TCloudResult;
    procedure SetUp; override;
    procedure TearDown; override;
    procedure Connect(Cloud: TDocumentCloud);
    procedure Wait;
    procedure CheckEnd(const Msg: string; Expected: THostAnswer);
    procedure Open(const Path: string);
    procedure SaveAs(const Msg, Path: string; Expected: THostAnswer = haDone);
    // Who is signed in, which saving needs to know
    procedure SignIn;
    // A measurement file with waist alone
    function SetText(Waist: integer): string;
  end;

implementation

uses
  Classes, Sloper.Core.Measurements, Sloper.Net.KeyStore, Sloper.Tests.StandInHost;

procedure TDocumentCloudTestCase.SetUp;
begin
  inherited SetUp;
  FServer := TStandInStorage.Create;
  FServer.Key := STAND_IN_KEY;
  AssertTrue(SaveHostKey(FServer.Address, STAND_IN_KEY, FMessage));
  FEndCount := 0;
  FListCount := 0;
end;

procedure TDocumentCloudTestCase.TearDown;
begin
  FreeAndNil(FServer);
  FEnded := Default(TCloudEnd);
  FListed := Default(TCloudResult);
  inherited TearDown;
end;

procedure TDocumentCloudTestCase.Connect(Cloud: TDocumentCloud);
begin
  FAnyCloud := Cloud;
  Cloud.Address := FServer.Address;
  Cloud.OnEnded := @Ended;
  Cloud.OnListed := @Listed;
end;

procedure TDocumentCloudTestCase.Ended(const AEnded: TCloudEnd);
begin
  FEnded := AEnded;
  Inc(FEndCount);
end;

procedure TDocumentCloudTestCase.Listed(const Outcome: TCloudResult);
begin
  FListed := Outcome;
  Inc(FListCount);
end;

procedure TDocumentCloudTestCase.Wait;
var
  Started: QWord;
begin
  Started := GetTickCount64;
  while (FAnyCloud.Work <> cwNone) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(IDLE_MS);
  AssertTrue('Ended in time', FAnyCloud.Work = cwNone);
end;

procedure TDocumentCloudTestCase.CheckEnd(const Msg: string; Expected: THostAnswer);
var
  ExpectedName, ActualName: string;
begin
  Wait;
  WriteStr(ExpectedName, Expected);
  WriteStr(ActualName, FEnded.Answer);
  AssertEquals(Msg + ': ' + FEnded.Message, ExpectedName, ActualName);
end;

procedure TDocumentCloudTestCase.Open(const Path: string);
begin
  AssertTrue('Opening', FAnyCloud.Open(Path));
  CheckEnd('Opened', haDone);
end;

procedure TDocumentCloudTestCase.SaveAs(const Msg, Path: string; Expected: THostAnswer);
begin
  AssertTrue(Msg, FAnyCloud.SaveAs(Path, ''));
  CheckEnd(Msg, Expected);
end;

procedure TDocumentCloudTestCase.SignIn;
var
  Started: QWord;
begin
  FAnyCloud.List('');
  Started := GetTickCount64;
  while (FListCount = 0) and (GetTickCount64 - Started < SOON_MS) do
    CheckSynchronize(IDLE_MS);
  AssertEquals('Signed in', 'ada', FAnyCloud.Account.User);
end;

function TDocumentCloudTestCase.SetText(Waist: integer): string;
var
  Measurements: TMeasurementSet;
begin
  Measurements := TMeasurementSet.Create;
  try
    Measurements.Add('waist', Waist, '');
    Result := Measurements.SaveToText;
  finally
    FreeAndNil(Measurements);
  end;
end;

end.
