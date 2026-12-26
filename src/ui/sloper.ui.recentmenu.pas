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

// File → Open Recent, shared by the four apps: fills a submenu from one of
// the lists in Sloper.Core.RecentFiles and hands a chosen file to the app, or
// one in cloud storage to its TCloudTab.
unit Sloper.UI.RecentMenu;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Menus, Sloper.Core.RecentFiles;

type
  TRecentOpenEvent = procedure(Sender: TObject; const FileName: string) of object;

  TRecentCloudEvent = procedure(const Recent: TRecentFile) of object;

  TRecentMenu = class(TComponent)
  private
    FItem: TMenuItem;
    FList: TRecentList;
    FOnOpen: TRecentOpenEvent;
    FFiles: TRecentFileArray;
    FHost: string;
    FChosen: TRecentFile;
    FOnOpenCloud: TRecentCloudEvent;
    procedure SetHost(const AValue: string);
    procedure QueuedOpenCloud(Data: PtrInt);
    procedure FileClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    function CaptionFor(Index: integer): string;
    // The clicked item may be the one Refresh would free, so wait until its click is over
    procedure QueueRefresh;
    procedure QueuedRefresh(Data: PtrInt);
  public
    // Adds Open Recent to Parent just after After (at the end when nil)
    constructor Create(AOwner: TComponent; Parent, After: TMenuItem; AList: TRecentList; AOnOpen: TRecentOpenEvent); reintroduce;
    destructor Destroy; override;
    // Re-reads the list, which another window of the same app may have changed
    procedure Refresh;
    // After a file is opened or saved
    procedure Remember(const FileName: string);
    procedure RememberCloud(const Recent: TRecentFile);
    // One that is gone, which the user is told
    procedure Forget(const Recent: TRecentFile);
    // The origin of the host in the settings: files on another are not shown
    property Host: string read FHost write SetHost;
    property OnOpenCloud: TRecentCloudEvent read FOnOpenCloud write FOnOpenCloud;
    property Item: TMenuItem read FItem;
  end;

resourcestring
  rsRecentMenu = 'Open &Recent';
  rsRecentClear = '&Clear Recent';
  rsRecentMissing = '%s'#10'can no longer be found, so it has been taken off the list.';
  rsRecentEntry = '&%d  %s';
  rsRecentEntryTenth = '1&0  %s';
  rsRecentEntryLater = '%d  %s';

implementation

uses
  Dialogs, Forms, Sloper.Core.AppPaths, Sloper.Editor.Captions;

constructor TRecentMenu.Create(AOwner: TComponent; Parent, After: TMenuItem; AList: TRecentList; AOnOpen: TRecentOpenEvent);
var
  Position: integer;
begin
  inherited Create(AOwner);
  FList := AList;
  FOnOpen := AOnOpen;
  FItem := TMenuItem.Create(Parent);
  FItem.Caption := rsRecentMenu;
  if Assigned(After) then
    Position := Parent.IndexOf(After) + 1
  else
    Position := Parent.Count;
  Parent.Insert(Position, FItem);
  Refresh;
end;

destructor TRecentMenu.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  inherited Destroy;
end;

procedure TRecentMenu.QueueRefresh;
begin
  Application.RemoveAsyncCalls(Self);
  Application.QueueAsyncCall(@QueuedRefresh, 0);
end;

procedure TRecentMenu.QueuedRefresh(Data: PtrInt);
begin
  Refresh;
end;

function TRecentMenu.CaptionFor(Index: integer): string;
var
  ShownName: string;
begin
  // Ampersands in a name would otherwise become accelerators
  ShownName := StringReplace(RecentCaption(FFiles, Index), '&', '&&', [rfReplaceAll]);
  if Index < 9 then
    Result := Format(rsRecentEntry, [Index + 1, ShownName])
  else if Index = 9 then
    Result := Format(rsRecentEntryTenth, [ShownName])
  else
    Result := Format(rsRecentEntryLater, [Index + 1, ShownName]);
end;

procedure TRecentMenu.Refresh;
var
  Index: integer;
  Entry: TMenuItem;
begin
  FItem.Clear;
  FFiles := ReadRecentFiles(TAppPaths.RecentFilesFile, FList, TAppPaths.PortableRoot);
  for Index := High(FFiles) downto 0 do
    if (FFiles[Index].Host <> '') and (FFiles[Index].Host <> FHost) then
      Delete(FFiles, Index, 1);
  for Index := 0 to High(FFiles) do
  begin
    Entry := TMenuItem.Create(FItem);
    Entry.Caption := CaptionFor(Index);
    Entry.Hint := FFiles[Index].Path;
    if FFiles[Index].Host <> '' then
      Entry.Hint := Format(rsFileInCloud, [FFiles[Index].Path, FFiles[Index].Storage]);
    Entry.Tag := Index;
    Entry.OnClick := @FileClick;
    FItem.Add(Entry);
  end;
  if Length(FFiles) > 0 then
  begin
    FItem.AddSeparator;
    Entry := TMenuItem.Create(FItem);
    Entry.Caption := rsRecentClear;
    Entry.OnClick := @ClearClick;
    FItem.Add(Entry);
  end;
  FItem.Enabled := Length(FFiles) > 0;
end;

procedure TRecentMenu.Remember(const FileName: string);
begin
  RememberCloud(RecentFileHere(FileName));
end;

procedure TRecentMenu.RememberCloud(const Recent: TRecentFile);
begin
  RememberRecentFile(TAppPaths.RecentFilesFile, FList, Recent, TAppPaths.PortableRoot);
  QueueRefresh;
end;

procedure TRecentMenu.Forget(const Recent: TRecentFile);
var
  Shown: string;
begin
  Shown := Recent.Path;
  if Recent.Host <> '' then
    Shown := Format(rsFileInCloud, [Recent.Path, Recent.Storage]);
  MessageDlg(Format(rsRecentMissing, [Shown]), mtWarning, [mbOK], 0);
  ForgetRecentFile(TAppPaths.RecentFilesFile, FList, Recent, TAppPaths.PortableRoot);
  QueueRefresh;
end;

procedure TRecentMenu.SetHost(const AValue: string);
begin
  if AValue = FHost then
    Exit;
  FHost := AValue;
  QueueRefresh;
end;

procedure TRecentMenu.QueuedOpenCloud(Data: PtrInt);
begin
  if Assigned(FOnOpenCloud) then
    FOnOpenCloud(FChosen);
end;

procedure TRecentMenu.FileClick(Sender: TObject);
var
  Recent: TRecentFile;
begin
  Recent := FFiles[TMenuItem(Sender).Tag];
  if Recent.Host <> '' then
  begin
    // The wait for it handles messages, and a refresh among them would free
    // the item whose click this is
    FChosen := Recent;
    Application.QueueAsyncCall(@QueuedOpenCloud, 0);
  end
  else if not FileExists(Recent.Path) then
    Forget(Recent)
  else if Assigned(FOnOpen) then
    FOnOpen(Self, Recent.Path);
end;

procedure TRecentMenu.ClearClick(Sender: TObject);
begin
  ClearRecentFiles(TAppPaths.RecentFilesFile, FList, TAppPaths.PortableRoot);
  QueueRefresh;
end;

end.
