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
// What the tests of work that is not saved share: a window's document with its
// keeper, connected as TWindowWork does it, that can crash and start again. A
// crash is a window let go of without the user having closed it.
unit Sloper.Tests.UnsavedWork;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, Sloper.Core.Backups, Sloper.Core.Settings, Sloper.UI.DocumentCloud, Sloper.UI.WorkKeeper, Sloper.Tests.DocumentCloud;

type
  TUnsavedWorkTestCase = class(TDocumentCloudTestCase)
  private
    // The descendant's
    FWindowCloud: TDocumentCloud;
    function Moment: QWord;
    function OpenWork(const Work: TUnsavedWork; out ErrorMessage: string): boolean;
    procedure Say(const Text: string);
  protected
    FKeeper: TWorkKeeper;
    FMoment: QWord;
    FSaid: string;
    FRefuseWork: boolean;
    function App: TBackupApp; virtual; abstract;
    // Makes the document and its cloud, which tell DocumentChanged
    function CreateDocument: TDocumentCloud; virtual; abstract;
    procedure FreeDocument; virtual; abstract;
    procedure DocumentChanged(Sender: TObject);
    procedure SetUp; override;
    procedure TearDown; override;
    procedure StartWindow;
    procedure EndWindow;
    // The window goes, and another starts
    procedure Crash;
    procedure PassTime;
    function PathOf(const Name: string): string;
    procedure WriteHere(const Name, Text: string);
    // What a crash left, which must be Count
    function Offered(const Msg: string; Count: integer): TFoundWorkArray;
    // The note on the one offered
    function OfferedNote: string;
    // The one work kept, though its window is open
    function KeptText: string;
    procedure OpenOffered;
  end;

var
  // What the user has chosen, as the keeper reads it with a plain function
  Chosen: TPreferences;

implementation

uses
  Sloper.Core.JSON;

function ReadChosen: TPreferences;
begin
  Result := Chosen;
end;

procedure TUnsavedWorkTestCase.SetUp;
begin
  inherited SetUp;
  UseBackupFolders(PathOf('standard'), PathOf('locks'));
  Chosen := DefaultPreferences;
  FMoment := 1000;
  FSaid := '';
  FRefuseWork := False;
  StartWindow;
end;

procedure TUnsavedWorkTestCase.TearDown;
begin
  EndWindow;
  UseBackupFolders('', '');
  Chosen := Default(TPreferences);
  inherited TearDown;
end;

procedure TUnsavedWorkTestCase.StartWindow;
begin
  FWindowCloud := CreateDocument;
  Connect(FWindowCloud);
  FKeeper := TWorkKeeper.Create(App, @ReadChosen);
  FKeeper.Clock := @Moment;
  FKeeper.OnUnsaved := @FWindowCloud.Modified;
  FKeeper.OnGeneration := @FWindowCloud.Generation;
  FKeeper.OnGetWork := @FWindowCloud.GetWork;
  FKeeper.OnOpenWork := @OpenWork;
  FKeeper.OnSay := @Say;
  FWindowCloud.OnKeepWork := @FKeeper.KeepNow;
end;

procedure TUnsavedWorkTestCase.EndWindow;
begin
  if Assigned(FWindowCloud) then
    FWindowCloud.OnKeepWork := nil;
  FreeAndNil(FKeeper);
  FreeAndNil(FWindowCloud);
  FreeDocument;
end;

procedure TUnsavedWorkTestCase.Crash;
begin
  EndWindow;
  StartWindow;
end;

procedure TUnsavedWorkTestCase.DocumentChanged(Sender: TObject);
begin
  if Assigned(FKeeper) then
    FKeeper.DocumentChanged;
end;

function TUnsavedWorkTestCase.Moment: QWord;
begin
  Result := FMoment;
end;

function TUnsavedWorkTestCase.OpenWork(const Work: TUnsavedWork; out ErrorMessage: string): boolean;
begin
  if FRefuseWork then
  begin
    ErrorMessage := 'Refused';
    Exit(False);
  end;
  Result := FWindowCloud.OpenWork(Work, ErrorMessage);
end;

procedure TUnsavedWorkTestCase.Say(const Text: string);
begin
  FSaid := FSaid + Text;
end;

procedure TUnsavedWorkTestCase.PassTime;
begin
  Inc(FMoment, KEEP_INTERVAL_MS);
  FKeeper.Tick;
end;

function TUnsavedWorkTestCase.PathOf(const Name: string): string;
begin
  Result := ConcatPaths([FFolder, Name]);
end;

procedure TUnsavedWorkTestCase.WriteHere(const Name, Text: string);
begin
  AssertTrue(FMessage, WriteTextFileAtomic(PathOf(Name), Text, FMessage));
end;

function TUnsavedWorkTestCase.Offered(const Msg: string; Count: integer): TFoundWorkArray;
begin
  Result := FindUnsavedWork(App, Chosen.BackupFolder);
  AssertEquals(Msg, Count, Length(Result));
end;

function TUnsavedWorkTestCase.OfferedNote: string;
begin
  Result := FoundWorkNote(Offered('Offered', 1)[0]);
end;

function TUnsavedWorkTestCase.KeptText: string;
var
  Found: TSearchRec;
  Folder: string;
begin
  Result := '';
  Folder := ConcatPaths([BackupFolderIn(Chosen.BackupFolder), 'unsaved']);
  if FindFirst(ConcatPaths([Folder, '*.json']), faAnyFile, Found) = 0 then
  begin
    AssertTrue(FMessage, ReadTextFile(ConcatPaths([Folder, Found.Name]), Result, FMessage));
    AssertTrue('Only one', FindNext(Found) <> 0);
  end;
  FindClose(Found);
end;

procedure TUnsavedWorkTestCase.OpenOffered;
begin
  AssertTrue(FMessage, FKeeper.Open(Offered('Offered', 1)[0], FMessage));
  AssertTrue('Not saved', FWindowCloud.Modified);
  AssertTrue('Kept until it is saved', KeptText <> '');
end;

end.
