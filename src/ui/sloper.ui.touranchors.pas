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

// What a guided tour points at on the desktop (issue #292): the widget for a
// tool, command, tab, Properties row or the Draw as box, or the place of an
// object on the canvas, with the way to it in words, such as "The Line tool
// (L)" or "Tools → Edge → Round Corner". The main form names its actions
// here; the rest is found from the widgets themselves. A target that is not
// shown is pointed at by what opens it: a row by the Properties tab.
unit Sloper.UI.TourAnchors;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, ActnList, Menus, StdCtrls, Sloper.Core.Geometry, Sloper.Core.Tour,
  Sloper.Document.PatternDocument, Sloper.UI.SideTabs, Sloper.UI.Properties, Sloper.UI.Canvas;

type
  TTourAnchor = record
    // The widget pointed at; nil for none
    Control: TControl;
    // An object's place on the canvas, in mm, when HasPlace
    HasPlace: boolean;
    Place: TVec2;
    // The way to it, for a tool or command; '' for none
    Way: string;
  end;

  TTourAnchors = class
  private
    FTools, FCommands: TStringList;
    FMenu: TMainMenu;
    FSideTabs: TSideTabs;
    FProperties: TPropertiesPanel;
    FRoleBox: TComboBox;
    FCanvas: TPatternCanvas;
    FDocument: TPatternDocument;
    function ToolAction(const Name: string): TAction;
    function CommandAction(const Name: string): TAction;
    function ToolAnchor(const Name: string): TTourAnchor;
    function CommandAnchor(const Name: string): TTourAnchor;
    function RowControl(const Id: string): TControl;
    function TabControl(const Name: string): TControl;
    function MenuPath(AAction: TAction): string;
    function ButtonOf(AAction: TAction): TControl;
  public
    constructor Create(AMenu: TMainMenu; ASideTabs: TSideTabs; AProperties: TPropertiesPanel; ARoleBox: TComboBox;
      ACanvas: TPatternCanvas; ADocument: TPatternDocument);
    destructor Destroy; override;
    // The canvas tool's action, by its name in CANVAS_TOOL_NAMES
    procedure AddTool(const Name: string; AAction: TAction);
    // A command's action, by its name as tours give it
    procedure AddCommand(const Name: string; AAction: TAction);
    // What a step's point names, as shown now
    function Target(const Point: TTourTarget): TTourAnchor;
    // The widget a Show me item uses, lit up while it is done; nil for none
    function ItemControl(const Action: TTourAction): TControl;
  end;

// Whether Control is on the screen: it and every parent visible, and with a size
function IsShownControl(Control: TControl): boolean;

implementation

uses
  LCLProc, Sloper.Core.Pattern, Sloper.Core.Draft, Sloper.Core.Shortcuts, Sloper.Editor.Tools,
  Sloper.Editor.Scene, Sloper.Editor.Captions, Sloper.UI.Commands, ComCtrls;

function IsShownControl(Control: TControl): boolean;
begin
  Result := Assigned(Control) and Control.IsVisible and (Control.Width > 0) and (Control.Height > 0);
end;

constructor TTourAnchors.Create(AMenu: TMainMenu; ASideTabs: TSideTabs; AProperties: TPropertiesPanel;
  ARoleBox: TComboBox; ACanvas: TPatternCanvas; ADocument: TPatternDocument);
begin
  inherited Create;
  FTools := TStringList.Create;
  FCommands := TStringList.Create;
  FMenu := AMenu;
  FSideTabs := ASideTabs;
  FProperties := AProperties;
  FRoleBox := ARoleBox;
  FCanvas := ACanvas;
  FDocument := ADocument;
end;

destructor TTourAnchors.Destroy;
begin
  FreeAndNil(FTools);
  FreeAndNil(FCommands);
  inherited Destroy;
end;

procedure TTourAnchors.AddTool(const Name: string; AAction: TAction);
begin
  FTools.AddObject(Name, AAction);
end;

procedure TTourAnchors.AddCommand(const Name: string; AAction: TAction);
begin
  FCommands.AddObject(Name, AAction);
end;

function TTourAnchors.ToolAction(const Name: string): TAction;
var
  Index: integer;
begin
  Index := FTools.IndexOf(Name);
  if Index < 0 then
    Exit(nil);
  Result := TAction(FTools.Objects[Index]);
end;

function TTourAnchors.CommandAction(const Name: string): TAction;
var
  Index: integer;
begin
  Index := FCommands.IndexOf(Name);
  if Index < 0 then
    Exit(nil);
  Result := TAction(FCommands.Objects[Index]);
end;

// The toolbar button on the screen that shows an action, searched for in
// the window the main menu belongs to
function TTourAnchors.ButtonOf(AAction: TAction): TControl;

  function Find(Parent: TWinControl): TControl;
  var
    Index: integer;
  begin
    Result := nil;
    for Index := 0 to Parent.ControlCount - 1 do
    begin
      if (Parent.Controls[Index] is TToolButton) and (TToolButton(Parent.Controls[Index]).Action = AAction) and
        IsShownControl(Parent.Controls[Index]) then
        Exit(Parent.Controls[Index]);
      if Parent.Controls[Index] is TWinControl then
      begin
        Result := Find(TWinControl(Parent.Controls[Index]));
        if Assigned(Result) then
          Exit;
      end;
    end;
  end;

begin
  Result := nil;
  if Assigned(AAction) and Assigned(FMenu) and (FMenu.Owner is TWinControl) then
    Result := Find(TWinControl(FMenu.Owner));
end;

// The menus down to the item that shows the action, such as Tools → Edge →
// Round Corner; '' when no menu item shows it
function TTourAnchors.MenuPath(AAction: TAction): string;

  function Find(Item: TMenuItem; const Above: string): string;
  var
    Index: integer;
    Path: string;
  begin
    Result := '';
    for Index := 0 to Item.Count - 1 do
    begin
      if Above = '' then
        Path := StripHotkey(Item.Items[Index].Caption)
      else
        Path := Format(rsTourWayMenu, [Above, StripHotkey(Item.Items[Index].Caption)]);
      if Item.Items[Index].Action = AAction then
        Exit(Path);
      Result := Find(Item.Items[Index], Path);
      if Result <> '' then
        Exit;
    end;
  end;

begin
  Result := '';
  if Assigned(AAction) and Assigned(FMenu) then
    Result := Find(FMenu.Items, '');
end;

function TTourAnchors.ToolAnchor(const Name: string): TTourAnchor;
var
  Tool: TCanvasTool;
  Info: TCanvasToolInfo;
  Keys: string;
begin
  Result := Default(TTourAnchor);
  Result.Control := ButtonOf(ToolAction(Name));
  for Tool := Low(TCanvasTool) to High(TCanvasTool) do
    if CANVAS_TOOL_NAMES[Tool] = Name then
    begin
      Info := CanvasToolInfo(Tool);
      Keys := ShortCutToText(KeysToShortCut(ShortcutInfo(Info.Command).Keys));
      if Keys = '' then
        Result.Way := Format(rsTourWayToolNoKey, [Info.Caption])
      else
        Result.Way := Format(rsTourWayTool, [Info.Caption, Keys]);
    end;
end;

function TTourAnchors.CommandAnchor(const Name: string): TTourAnchor;
var
  Command: TAction;
begin
  Result := Default(TTourAnchor);
  Command := CommandAction(Name);
  Result.Control := ButtonOf(Command);
  Result.Way := MenuPath(Command);
end;

function TTourAnchors.TabControl(const Name: string): TControl;
begin
  Result := nil;
  if IsShownControl(FSideTabs) then
    Result := FSideTabs.ButtonOf(Name);
end;

// A row shown in the Properties tab, else the tab that shows it
function TTourAnchors.RowControl(const Id: string): TControl;
begin
  Result := nil;
  if FSideTabs.ActiveKey = 'properties' then
    Result := FProperties.RowControl(Id);
  if not IsShownControl(Result) then
    Result := TabControl('properties');
end;

function TTourAnchors.Target(const Point: TTourTarget): TTourAnchor;
var
  Found: TDraftObject;
  Bounds: TRect2;
begin
  Result := Default(TTourAnchor);
  case Point.Kind of
    ttTool: Result := ToolAnchor(Point.Name);
    ttCommand: Result := CommandAnchor(Point.Name);
    ttTab: Result.Control := TabControl(Point.Name);
    ttProperty: Result.Control := RowControl(Point.Name);
    ttDrawAs: Result.Control := FRoleBox;
    ttObject:
    begin
      Found := FDocument.Pattern.FindObject(Point.Name);
      if Assigned(Found) and ObjectsBounds(FDocument.Pattern, [Found.Key], Bounds) then
      begin
        Result.HasPlace := True;
        Result.Place := Vec2((Bounds.MinX + Bounds.MaxX) / 2, (Bounds.MinY + Bounds.MaxY) / 2);
      end;
    end;
  end;
  if not IsShownControl(Result.Control) then
    Result.Control := nil;
end;

function TTourAnchors.ItemControl(const Action: TTourAction): TControl;
begin
  case Action.Kind of
    taChoose: Result := ButtonOf(ToolAction(Action.Name));
    taOpen: Result := TabControl(Action.Name);
    taCommand: Result := ButtonOf(CommandAction(Action.Name));
    taSet: Result := RowControl(Action.Name);
    taDrawAs: Result := FRoleBox;
    else
      Result := nil;
  end;
  if not IsShownControl(Result) then
    Result := nil;
end;

end.
