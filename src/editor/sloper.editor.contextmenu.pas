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

// The canvas's right-click menu (issue #283): the commands that fit what is
// selected, the objects under the pointer to pick one, and those connected to
// the one clicked. Kept free of the LCL, so the desktop and web editors show
// the same menu; each draws it and runs the commands as its menus do.
unit Sloper.Editor.ContextMenu;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Pattern, Sloper.Core.Transform, Sloper.Editor.SelectionEdits, Sloper.Editor.PieceView;

type
  TContextAction = (caSelectionCommand, caChangePoint, caTransform, caPieceView, caCut, caCopy, caPaste, caDelete);

  // In menu order; a divider goes between two groups
  TContextGroup = (cgTools, cgEdge, cgOffset, cgPoints, cgMarkings, cgTransform, cgPieces, cgLock, cgEdit);

  TContextItem = record
    Action: TContextAction;
    Group: TContextGroup;
    // Which one, for the action that has it
    Command: TSelectionCommand;
    Conversion: TPointConversion;
    Transform: TTransformKind;
    PieceView: TPieceViewCommand;
  end;

  TContextItemArray = array of TContextItem;

  TContextMenu = record
    // What the commands act on: the canvas selects it before showing the menu
    Selection: TStringArray;
    // The commands that fit Selection, in menu order. The point conversions
    // go in a submenu of their own (rsContextChangeTo).
    Items: TContextItemArray;
    // Everything under the pointer, to pick one (rsContextSelectHere)
    Here: TStringArray;
    // What the object clicked reads and what reads it, in pattern order (rsContextConnected)
    Connected: TStringArray;
  end;

// The object a right-click is on, of Here as ObjectsAt gives it: a selected
// point, edge or note there, so the whole selection stays, otherwise what a
// plain click there selects; '' for nothing there. A selected piece counts
// only where a click would pick it, as it lies under all its points and edges.
function ContextClickedKey(Pattern: TPattern; const Here, Selection: TStringArray): string;
// What a right-click acts on: the selection when ClickedKey is in it or is
// empty (a right-click on nothing), otherwise the object clicked alone
function ContextSelection(const Selection: TStringArray; const ClickedKey: string): TStringArray;
// The menu for a right-click on ClickedKey ('' for nothing) with Here under
// the pointer. CanPaste: the clipboard holds points or edges, offered on a
// right-click on nothing. Pattern must be evaluated.
function BuildContextMenu(Pattern: TPattern; const Selection, Here: TStringArray; const ClickedKey: string;
  CanPaste: boolean): TContextMenu;
// The points, edges, pieces and other objects on the canvas that Key reads or
// that read it, in pattern order
function ConnectedKeys(Pattern: TPattern; const Key: string): TStringArray;
// "Split Edge", "Rotate Copy", "Hide Piece", "Cut"
function ContextItemCaption(const Item: TContextItem): string;
// An object in Select Here or Connected: "Line_A_B (Line)"
function ContextPickCaption(Pattern: TPattern; const Key: string): string;

const
  // As the API names them
  CONTEXT_ACTION_NAMES: array[TContextAction] of string = ('selectionCommand', 'changePoint', 'transform', 'pieceView',
    'cut', 'copy', 'paste', 'delete');
  CONTEXT_GROUP_NAMES: array[TContextGroup] of string = ('tools', 'edge', 'offset', 'points', 'markings', 'transform',
    'pieces', 'lock', 'edit');

resourcestring
  rsContextSelectHere = 'Select Here';
  rsContextConnected = 'Connected';
  rsContextChangeTo = 'Change Point To';
  rsContextCopy = 'Copy';
  // An object's name and kind
  rsContextPickItem = '%s (%s)';

implementation

uses
  StrUtils, Sloper.Core.Evaluator, Sloper.Core.Draft, Sloper.Core.Fragment, Sloper.Editor.Scene, Sloper.Editor.ObjectList, Sloper.Core.Piece;

function ContextClickedKey(Pattern: TPattern; const Here, Selection: TStringArray): string;
var
  Key, Message: string;
begin
  for Key in Here do
    if (IndexStr(Key, Selection) >= 0) and not (Pattern.FindNode(Key) is TPieceObject) then
      Exit(Key);
  Result := ClickedKey(Pattern, Here, Selection, ckFirst, Message);
end;

function ContextSelection(const Selection: TStringArray; const ClickedKey: string): TStringArray;
begin
  if (ClickedKey = '') or (IndexStr(ClickedKey, Selection) >= 0) then
    Result := Copy(Selection)
  else
    Result := [ClickedKey];
end;

function CommandGroup(Command: TSelectionCommand): TContextGroup;
begin
  case Command of
    scArc: Result := cgTools;
    scSplitEdge..scReplaceOtherWay: Result := cgEdge;
    scOffsetLeft..scOffsetOutside: Result := cgOffset;
    scMergePoints..scRepeat: Result := cgPoints;
    scMarkHole..scRemoveMarking: Result := cgMarkings;
    scGoToSource: Result := cgTransform;
    else
      Result := cgLock;
  end;
end;

// Transforms copy points and edges only
function TransformFits(Pattern: TPattern; const Selection: TStringArray): boolean;
var
  Key: string;
  Node: TEvalNode;
begin
  Result := Length(Selection) > 0;
  for Key in Selection do
  begin
    Node := Pattern.FindNode(Key);
    if not (Node is TPointObject) and not (Node is TEdgeObject) then
      Exit(False);
  end;
end;

// How many selected objects can be copied, and whether all can
function CopyableCount(Pattern: TPattern; const Selection: TStringArray; out All: boolean): integer;
var
  Key: string;
begin
  Result := 0;
  All := True;
  for Key in Selection do
    if CanCopy(Pattern.FindNode(Key)) then
      Inc(Result)
    else
      All := False;
end;

function BuildContextMenu(Pattern: TPattern; const Selection, Here: TStringArray; const ClickedKey: string;
  CanPaste: boolean): TContextMenu;
var
  Pieces, Copyable: integer;
  AllCopyable: boolean;

  function NewItem(Action: TContextAction; Group: TContextGroup): TContextItem;
  begin
    Result := Default(TContextItem);
    Result.Action := Action;
    Result.Group := Group;
  end;

  procedure AddItem(const Item: TContextItem);
  begin
    Insert(Item, Result.Items, Length(Result.Items));
  end;

  procedure AddCommands(First, Last: TSelectionCommand);
  var
    Command: TSelectionCommand;
    Item: TContextItem;
  begin
    for Command := First to Last do
      if SelectionCommandFits(Pattern, Result.Selection, Command) then
      begin
        Item := NewItem(caSelectionCommand, CommandGroup(Command));
        Item.Command := Command;
        AddItem(Item);
      end;
  end;

  procedure AddConversions;
  var
    Conversion: TPointConversion;
    Item: TContextItem;
  begin
    for Conversion := Low(TPointConversion) to High(TPointConversion) do
      if PointConversionFits(Pattern, Result.Selection, Conversion) then
      begin
        Item := NewItem(caChangePoint, cgPoints);
        Item.Conversion := Conversion;
        AddItem(Item);
      end;
  end;

  procedure AddTransforms;
  var
    Kind: TTransformKind;
    Item: TContextItem;
  begin
    if not TransformFits(Pattern, Result.Selection) then
      Exit;
    for Kind := Low(TTransformKind) to High(TTransformKind) do
    begin
      Item := NewItem(caTransform, cgTransform);
      Item.Transform := Kind;
      AddItem(Item);
    end;
  end;

  procedure AddPieceView(Command: TPieceViewCommand);
  var
    Item: TContextItem;
  begin
    Item := NewItem(caPieceView, cgPieces);
    Item.PieceView := Command;
    AddItem(Item);
  end;

  procedure AddEdit(Action: TContextAction);
  begin
    AddItem(NewItem(Action, cgEdit));
  end;

begin
  Result := Default(TContextMenu);
  Result.Selection := ContextSelection(Selection, ClickedKey);
  Result.Here := Copy(Here);
  if ClickedKey <> '' then
    Result.Connected := ConnectedKeys(Pattern, ClickedKey);
  AddCommands(scArc, scRepeat);
  AddConversions;
  AddCommands(scMarkHole, scRemoveMarking);
  AddTransforms;
  AddCommands(scGoToSource, scGoToSource);
  Pieces := Length(SelectedPieces(Pattern, Result.Selection));
  if Pieces > 0 then
  begin
    AddPieceView(pvHide);
    // Isolate shows one piece alone; with a piece isolated it is the View menu's way back
    if (Pieces = 1) and not Assigned(Pattern.IsolatedPiece) then
      AddPieceView(pvIsolate);
    AddPieceView(pvBringToFront);
    AddPieceView(pvSendToBack);
  end;
  AddCommands(scLock, scUnlock);
  Copyable := CopyableCount(Pattern, Result.Selection, AllCopyable);
  if (Copyable > 0) and AllCopyable then
    AddEdit(caCut);
  if Copyable > 0 then
    AddEdit(caCopy);
  if CanPaste and (ClickedKey = '') then
    AddEdit(caPaste);
  if Length(Result.Selection) > 0 then
    AddEdit(caDelete);
end;

function ConnectedKeys(Pattern: TPattern; const Key: string): TStringArray;
var
  Node, Other: TEvalNode;
  Inputs: TStringArray;
  Index: integer;
begin
  Result := nil;
  Node := Pattern.FindNode(Key);
  if not Assigned(Node) then
    Exit;
  Inputs := Node.InputKeys;
  // In pattern order, so the list reads as the object list does
  for Index := 0 to Pattern.ObjectCount - 1 do
  begin
    Other := Pattern.Objects[Index];
    if Other = Node then
      Continue;
    if (IndexStr(Other.Key, Inputs) >= 0) or (IndexStr(Node.Key, Other.InputKeys) >= 0) then
      Insert(Other.Key, Result, Length(Result));
  end;
end;

function ContextItemCaption(const Item: TContextItem): string;
begin
  case Item.Action of
    caSelectionCommand: Result := SelectionCommandCaption(Item.Command);
    caChangePoint: Result := PointConversionCaption(Item.Conversion);
    caTransform: Result := TransformCommandName(Item.Transform);
    caPieceView: Result := PieceViewCaption(Item.PieceView);
    caCut: Result := rsSelectionCut;
    caCopy: Result := rsContextCopy;
    caPaste: Result := rsSelectionPaste;
    else
      Result := rsSelectionDelete;
  end;
end;

function ContextPickCaption(Pattern: TPattern; const Key: string): string;
var
  Node: TEvalNode;
begin
  Node := Pattern.FindNode(Key);
  if Assigned(Node) then
    Result := Format(rsContextPickItem, [Node.DisplayName, TypeCaption(Node)])
  else
    Result := '';
end;

end.
