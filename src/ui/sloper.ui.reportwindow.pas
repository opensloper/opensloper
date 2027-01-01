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

// The window an import or an export ends with: what changed on the way, so
// nothing is altered silently.
unit Sloper.UI.ReportWindow;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Classes;

// Shows the lines until the user closes the window
procedure ShowReport(AOwner: TComponent; const ATitle: string; const Lines: TStringArray);

implementation

uses
  Forms, Controls, StdCtrls, ExtCtrls, Sloper.Editor.Captions, Sloper.UI.Spacing;

const
  REPORT_WIDTH96 = 640;
  REPORT_HEIGHT96 = 480;

procedure ShowReport(AOwner: TComponent; const ATitle: string; const Lines: TStringArray);
var
  Window: TForm;
  Body: TMemo;
  Buttons: TPanel;
  Button: TButton;
begin
  Window := TForm.CreateNew(AOwner);
  try
    Window.Caption := ATitle;
    Window.Width := Window.Scale96ToFont(REPORT_WIDTH96);
    Window.Height := Window.Scale96ToFont(REPORT_HEIGHT96);
    Window.Position := poOwnerFormCenter;
    SpaceChildren(Window);
    // Close on the right, as a dialog's OK
    Buttons := TPanel.Create(Window);
    Buttons.Parent := Window;
    Buttons.Align := alBottom;
    Buttons.AutoSize := True;
    Buttons.BevelOuter := bvNone;
    Button := TButton.Create(Window);
    Button.Parent := Buttons;
    Button.Align := alRight;
    Button.AutoSize := True;
    Button.Constraints.MinWidth := CommonButtonWidth;
    Button.Caption := rsClose;
    Button.ModalResult := mrClose;
    Button.Cancel := True;
    Body := TMemo.Create(Window);
    Body.Parent := Window;
    Body.Align := alClient;
    Body.ReadOnly := True;
    Body.ScrollBars := ssAutoBoth;
    Body.Lines.AddStrings(Lines);
    Window.ShowModal;
  finally
    FreeAndNil(Window);
  end;
end;

end.
