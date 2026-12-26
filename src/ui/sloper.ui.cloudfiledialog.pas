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

// Choosing a second file for a document kept in cloud storage (issue #521), as
// a measurement file or a pattern to add: the Files tab's list, with a way to
// this computer's files. The window lists for it, as for the tab.
unit Sloper.UI.CloudFileDialog;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, Forms, Sloper.UI.CloudBrowser;

const
  // The user chose to look on this computer instead
  mrOnComputer = 101;

type
  // mrOk once a file was chosen
  TCloudFileDialog = class(TForm)
  private
    FBrowser: TCloudBrowser;
    FPath: string;
    procedure FileChosen(Sender: TObject; const APath: string);
    procedure DialogShown(Sender: TObject);
  public
    constructor CreateFor(AOwner: TComponent; const ATitle: string);
    // Lists the files of the kind Extension in the folder StartPath is in, once
    // the dialog is shown. The browser's OnList is set before.
    procedure Start(const Address, Extension, StartPath: string);
    property Browser: TCloudBrowser read FBrowser;
    // The file chosen, in the cloud
    property Path: string read FPath;
  end;

resourcestring
  rsCloudOnThisComputer = 'On this computer...';

implementation

uses
  StdCtrls, Sloper.Editor.Captions, Sloper.UI.Spacing;

const
  DIALOG_WIDTH96 = 580;
  DIALOG_HEIGHT96 = 440;

constructor TCloudFileDialog.CreateFor(AOwner: TComponent; const ATitle: string);
var
  Buttons: TButtonRow;

  function AddButton(const ACaption: string; Answer: TModalResult): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Buttons;
    Result.AutoSize := True;
    Result.Caption := ACaption;
    Result.ModalResult := Answer;
  end;

begin
  inherited CreateNew(AOwner);
  Caption := ATitle;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poOwnerFormCenter;
  Width := Scale96ToFont(DIALOG_WIDTH96);
  Height := Scale96ToFont(DIALOG_HEIGHT96);
  Constraints.MinWidth := Width;
  Constraints.MinHeight := Height;
  SpaceChildren(Self);
  Buttons := TButtonRow.Create(Self);
  Buttons.Parent := Self;
  Buttons.Align := alBottom;
  FBrowser := TCloudBrowser.Create(Self);
  FBrowser.Parent := Self;
  FBrowser.Align := alClient;
  FBrowser.OnOpen := @FileChosen;
  FBrowser.ChooseOnly(Buttons);
  AddButton(rsCloudOnThisComputer, mrOnComputer);
  AddButton(rsCloudCancel, mrCancel).Cancel := True;
  OnShow := @DialogShown;
end;

procedure TCloudFileDialog.Start(const Address, Extension, StartPath: string);
begin
  FBrowser.SetHost(Address, Extension);
  FBrowser.ShowFile(StartPath, '', False);
end;

procedure TCloudFileDialog.DialogShown(Sender: TObject);
begin
  FBrowser.SetShown(True);
end;

procedure TCloudFileDialog.FileChosen(Sender: TObject; const APath: string);
begin
  FPath := APath;
  ModalResult := mrOk;
end;

end.
