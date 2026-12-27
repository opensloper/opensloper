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

// A group of controls in a frame under a title, as TGroupBox. The theme draws
// a group box's line, and a dark one may draw it too dark to see. This one's is
// between the theme's text and background, so it shows on either.
unit Sloper.UI.TitledFrame;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, Controls, Types, ExtCtrls;

type
  TTitledFrame = class(TCustomPanel)
  private
    function TitleHeight: integer;
  protected
    procedure AdjustClientRect(var ARect: TRect); override;
    procedure Paint; override;
    procedure TextChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

implementation

uses
  Graphics, Sloper.UI.Colours, Sloper.UI.Spacing;

const
  // How far the line is from the background towards the text
  LINE_TINT = 0.45;

constructor TTitledFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  SpaceChildren(Self);
end;

function TTitledFrame.TitleHeight: integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextHeight('Tg') + ControlGap div 2;
end;

procedure TTitledFrame.AdjustClientRect(var ARect: TRect);
begin
  inherited AdjustClientRect(ARect);
  if HandleAllocated then
    Inc(ARect.Top, TitleHeight);
end;

procedure TTitledFrame.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TTitledFrame.Paint;
var
  Style: TTextStyle;
begin
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  Style := Canvas.TextStyle;
  Style.EndEllipsis := True;
  Style.SingleLine := True;
  // A path may have & in it
  Style.ShowPrefix := False;
  Canvas.TextRect(Rect(0, 0, ClientWidth, TitleHeight), 0, 0, Caption, Style);
  Canvas.Pen.Color := Blend(clBtnFace, clBtnText, LINE_TINT);
  Canvas.Rectangle(0, TitleHeight, ClientWidth, ClientHeight);
end;

end.
