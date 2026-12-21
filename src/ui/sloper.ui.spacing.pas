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

// The one spacing the three apps lay controls out with: 8 pixels at 96 per
// inch between neighbouring controls and between a control and the edge of
// its panel or dialog (see Spacing in the design). The rows of the Lines
// tab's list stay tighter.
unit Sloper.UI.Spacing;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, LMessages, Controls, ExtCtrls, ButtonPanel;

type
  // A group of buttons in a row from the left, the gap between them. Each is
  // as wide as the widest and at least as wide as a dialog's OK and Cancel,
  // so a group reads as one. Their widths are only known once they have
  // widgets, so they are matched when the row is shown; call MatchWidths
  // again after a caption changes or a hidden button is shown. Buttons go in the order they are added;
  // one given an Align of its own, such as alRight, is outside the group.
  // A row as wide as its panel (aligned alTop, alBottom or alClient) puts
  // as many on a line as fit and goes on below, as a grid.
  TButtonRow = class(TPanel)
  private
    FButtonWidth: integer;
    procedure FitLines;
  protected
    procedure CMShowingChanged(var Message: TLMessage); message CM_SHOWINGCHANGED;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure MatchWidths;
  end;

// The gap at the screen's resolution
function ControlGap: integer;
// The width of a dialog's OK and Cancel, the least a button with a short
// caption is given, so buttons on their own match those in a group
function CommonButtonWidth: integer;
// Puts the gap between a container's children and round its edges. The
// parent's spacing is the least a child gets, so a child's own BorderSpacing
// can only add to it, and two neighbours do not add up to twice the gap.
procedure SpaceChildren(Container: TWinControl);
// Only between the children, for a container already inside the gap of the
// one around it
procedure SpaceBetween(Container: TWinControl);
// A dialog's row of OK and Cancel, which keeps its own spacing otherwise
procedure SpaceButtons(Buttons: TButtonPanel);

implementation

uses
  Math, Forms, StdCtrls, Themes;

const
  CONTROL_GAP96 = 8;

function ControlGap: integer;
begin
  Result := Round(CONTROL_GAP96 * Screen.PixelsPerInch / 96);
end;

function CommonButtonWidth: integer;
begin
  Result := ThemeServices.GetDetailSizeForPPI(ThemeServices.GetElementDetails(tbPushButtonNormal), Screen.PixelsPerInch).cx;
end;

procedure SpaceChildren(Container: TWinControl);
begin
  SpaceBetween(Container);
  Container.ChildSizing.LeftRightSpacing := ControlGap;
  Container.ChildSizing.TopBottomSpacing := ControlGap;
end;

procedure SpaceBetween(Container: TWinControl);
begin
  Container.ChildSizing.HorizontalSpacing := ControlGap;
  Container.ChildSizing.VerticalSpacing := ControlGap;
end;

procedure SpaceButtons(Buttons: TButtonPanel);
begin
  Buttons.Spacing := ControlGap;
  Buttons.BorderSpacing.Around := ControlGap;
end;

constructor TButtonRow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  AutoSize := True;
  SpaceBetween(Self);
  ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  // All in one line, however many
  ChildSizing.ControlsPerLine := High(integer);
end;

procedure TButtonRow.CMShowingChanged(var Message: TLMessage);
begin
  inherited;
  if Showing then
    MatchWidths;
end;

procedure TButtonRow.MatchWidths;
var
  Index, Widest, PreferredWidth, PreferredHeight: integer;
  Button: TControl;
begin
  Widest := CommonButtonWidth;
  for Index := 0 to ControlCount - 1 do
  begin
    Button := Controls[Index];
    if not (Button is TCustomButton) or (Button.Align <> alNone) then
      Continue;
    Button.Constraints.MinWidth := 0;
    Button.InvalidatePreferredSize;
    PreferredWidth := 0;
    PreferredHeight := 0;
    Button.GetPreferredSize(PreferredWidth, PreferredHeight, True);
    Widest := Max(Widest, PreferredWidth);
  end;
  for Index := 0 to ControlCount - 1 do
    if (Controls[Index] is TCustomButton) and (Controls[Index].Align = alNone) then
      Controls[Index].Constraints.MinWidth := Widest;
  FButtonWidth := Widest;
  FitLines;
end;

procedure TButtonRow.Resize;
begin
  inherited Resize;
  FitLines;
end;

// A row of its own width keeps to it; one as wide as its panel wraps, in
// the room a button aligned beside the group leaves
procedure TButtonRow.FitLines;
var
  Index, Room, PerLine: integer;
begin
  if (FButtonWidth > 0) and (Align in [alTop, alBottom, alClient]) then
  begin
    Room := ClientWidth;
    for Index := 0 to ControlCount - 1 do
      if Controls[Index].Visible and (Controls[Index].Align in [alLeft, alRight]) then
        Dec(Room, Controls[Index].Width + ControlGap);
    PerLine := Max(1, (Room + ControlGap) div (FButtonWidth + ControlGap));
  end
  else
    PerLine := High(integer);
  if ChildSizing.ControlsPerLine <> PerLine then
    ChildSizing.ControlsPerLine := PerLine;
end;

end.
