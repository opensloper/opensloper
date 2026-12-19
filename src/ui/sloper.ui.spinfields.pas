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

// Turning a number field (a spin edit) on and off. With the Qt widgetsets a
// field turned off and on again can keep the grey text of a field turned off
// (issue #439): the LCL writes the grey into the spin box's own palette when
// it is turned off and puts the text colour back when it is turned on, but
// the line edit inside it can be left holding the grey. Turning it on here
// clears the line edit's palette, so it takes the spin box's again.
unit Sloper.UI.SpinFields;

{$mode ObjFPC}{$H+}

interface

uses
  Spin;

// Turns the field on or off, with the text colour of a field turned on
procedure SetSpinEnabled(Edit: TCustomFloatSpinEdit; AEnabled: boolean);

implementation

{$IF DEFINED(LCLQt5) or DEFINED(LCLQt6)}
uses
  {$IFDEF LCLQt5}qt5,{$ENDIF}
  {$IFDEF LCLQt6}qt6,{$ENDIF}
  qtwidgets;

procedure FollowSpinPalette(Edit: TCustomFloatSpinEdit);
var
  Line: QLineEditH;
  Empty: QPaletteH;
begin
  if not Edit.HandleAllocated then
    Exit;
  Line := TQtAbstractSpinBox(Edit.Handle).LineEdit;
  if not Assigned(Line) then
    Exit;
  // A palette with no colour of its own: the line edit takes its parent's
  Empty := QPalette_Create();
  try
    QWidget_setPalette(QWidgetH(Line), Empty);
  finally
    QPalette_Destroy(Empty);
  end;
end;
{$ELSE}

procedure FollowSpinPalette(Edit: TCustomFloatSpinEdit);
begin
end;
{$ENDIF}

procedure SetSpinEnabled(Edit: TCustomFloatSpinEdit; AEnabled: boolean);
begin
  Edit.Enabled := AEnabled;
  if AEnabled then
    FollowSpinPalette(Edit);
end;

end.
