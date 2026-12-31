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

// Opens a Seamly2D or Valentina pattern (.sm2d, .val) as one of ours that still
// follows the measurements. Each of their tools becomes operations we have, in
// the order they were drawn. What cannot be carried over is left out, with what
// is built on it, and the report says so. The plan, with the tools each step
// brings, is documents/design/seamly-import.md. No LCL dependency.
unit Sloper.Core.SeamlyPattern;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Catalogue, Sloper.Core.Pattern;

type
  TSeamlyPatternReport = record
    // Names that had to change, as "A' -> A_"
    Renamed: TStringArray;
    // What was left out, each with why
    LeftOut: TStringArray;
    // What the user should check
    Notes: TStringArray;
    // Objects in error once worked out, looked for only when no measurement is
    // missing, as then nearly all are
    Problems: TStringArray;
    // Keys the pattern reads that its measurements do not have
    Missing: TStringArray;
    // The measurement file as the pattern names it, or ''
    MeasurementFile: string;
  end;

// Replaces the pattern's contents with those of a file's Text. With
// Pattern.Measurements set, crossings are chosen as Seamly2D chooses them at
// those values. The pattern's own measurement file is left for the caller to
// name. On failure the pattern is left empty and ErrorMessage says why.
function ImportSeamlyPattern(const Text: string; Catalogue: TCatalogue; Pattern: TPattern; out Report: TSeamlyPatternReport;
  out ErrorMessage: string): boolean;
// The measurement file an imported pattern names when it is beside the pattern,
// or ''. Only its name is used: a pattern from someone else never makes the
// import read a file elsewhere.
function MeasurementsBesidePattern(const PatternFile, MeasurementFile: string): string;

resourcestring
  rsSeamlyNotPattern = 'This is not a Seamly2D or Valentina pattern file';
  rsSeamlyValentina = 'This pattern is from Valentina, in format version %s. Only versions up to %s can be read, as Valentina''s format differs from Seamly2D''s since';
  rsSeamlyPatternNewer = 'The file''s format, version %s, is newer than this program knows; check the drawing';
  rsSeamlyPatternNotes = 'The notes';
  rsSeamlyLeftOut = '%s: %s';
  rsSeamlyNoTool = 'the tool %s cannot be imported yet';
  rsSeamlyBuiltOn = 'it is built on %s, which was left out';
  rsSeamlyNoObject = 'it is built on object %s, which was not imported';
  rsSeamlyBadFormula = 'its formula "%s" cannot be read: %s';
  rsSeamlySamePoint = 'it needs a line, but both its ends are %s';
  rsSeamlyVariable = 'the variable #%s';
  rsSeamlyBlockName = '%s in %s';
  rsSeamlyFirstCrossing = '%s: a circle can cross a line twice. Which crossing Seamly2D takes could not be worked out, so the first was taken';
  rsSeamlyShoulder = '%s: Seamly2D puts it on %s, as its circle does not reach the line past there';
  rsSeamlyTableValue = '@%s may be the size table''s own %s, which our tables do not have. Add a measurement with that name';
  rsSeamlyOneKey = '%s has the same key here as %s, so it is @%s; check that the measurements are not the other way round';
  rsSeamlyPieces = 'Pieces left out, as they cannot be imported yet: %d';
  rsSeamlyNoName = 'it has no name';
  rsSeamlyMoreLines = 'and %d more';
  rsSeamlyPatternFull = 'The file has more than a pattern can hold, so the rest was left out';

implementation

uses
  Classes, Generics.Collections, DOM, Sloper.Core.SeamlyXML, Sloper.Core.SeamlyFormat, Sloper.Core.SeamlyFormula,
  Sloper.Core.SeamlyNames, Sloper.Core.Measurements, Sloper.Core.Units, Sloper.Core.Geometry, Sloper.Core.EvalTypes, Sloper.Core.Draft,
  Sloper.Core.PatternCheck, Sloper.Core.JSON, Sloper.Core.Names, Sloper.Core.FileLimits;

const
  OLDEST_VERSION = '0.2.0';
  NEWEST_VERSION = '0.7.7';
  // The last version the two programs share
  NEWEST_VALENTINA = '0.6.0';
  VALENTINA_NAME = 'Valentina';
  VARIABLE_MARK = '#';
  FALLBACK_POINT = 'P';
  FALLBACK_VARIABLE = 'v';
  CURRENT_LENGTH = 'CurrentLength';
  LINE_LENGTH_PREFIX = 'Line_';
  NO_LINE = 'none';
  // A size table's own values, which formulas read as if they were measurements
  TABLE_VALUES: array[0..1] of string = ('height', 'size');
  // Each crossing chosen works the whole pattern out, so there is a limit
  // that no real pattern reaches
  MAX_CHOSEN_CROSSINGS = 200;
  REPORT_MAX_LINES = 1000;
  // A point this close to the end of a line (in mm) is on it
  ON_LINE_TOLERANCE = 0.001;

type
  // One of their objects: Key is ours, or '' when it was left out
  TPlacedObject = record
    Key, Name, SeamlyName: string;
  end;

  TPlacedMap = specialize TDictionary<string, TPlacedObject>;
  TTextMap = specialize TDictionary<string, string>;
  TElementNames = specialize TDictionary<TDOMElement, string>;

  // The line a crossing is on. Reversed when ours runs from their second point
  // to their first
  TCrossedLine = record
    Key: string;
    Reversed: boolean;
  end;

  TShoulder = record
    Key, FirstKey, SecondKey: string;
  end;

  { TSeamlyPatternReader }

  TSeamlyPatternReader = class(TSeamlyFormulaNames)
  private
    FCatalogue: TCatalogue;
    FPattern: TPattern;
    // Not counting what is over REPORT_MAX_LINES, which More counts
    FRenamed, FLeftOut, FNotes: TStringList;
    FMoreRenamed, FMoreLeftOut, FMoreNotes: integer;
    // By their ID, and by their name: the last one drawn, as theirs does
    FObjects, FPoints: TPlacedMap;
    // By their name, without the mark: our name, or '' when it was left out
    FVariables: TTextMap;
    // By their name: our key; and by our key: their name
    FKeys, FKeyNames: TTextMap;
    // By the keys of both ends, the lower first
    FLines: TPlacedMap;
    FNames: TElementNames;
    FShoulders: array of TShoulder;
    // What the formula being read needs and was left out
    FMissing: string;
    FChosen: integer;
    procedure Report(Lines: TStringList; var More: integer; const Line: string);
    procedure LeaveOut(const What, Reason: string);
    procedure LeaveOutObject(Element: TDOMElement; const Reason: string);
    function Translated(Element: TDOMElement; const Attribute, CurrentLength, What: string; out Formula: string): boolean;
    procedure ReadVariables(Root: TDOMNode);
    procedure NameVariables(Items: TFPList);
    procedure NamePoints(Root: TDOMNode);
    procedure ReadBlock(Calculation: TDOMNode);
    procedure ReadObject(Element: TDOMElement);
    procedure ReadPoint(Element: TDOMElement);
    procedure ReadLine(Element: TDOMElement);
    function LabelOf(Element: TDOMElement): string;
    function Placed(Element: TDOMElement; const Attribute: string; out Item: TPlacedObject): boolean;
    function PlacedPair(Element: TDOMElement; const FirstAttribute, SecondAttribute: string; out First, Second: TPlacedObject): boolean;
    function LineBetween(Element: TDOMElement; const First, Second: TPlacedObject; out Line: TCrossedLine): boolean;
    function AddDrawnLine(const First, Second: TPlacedObject): string;
    procedure DrawLine(Element: TDOMElement; const From, Till: TPlacedObject);
    function PointName(Element: TDOMElement): string;
    function Finish(Element: TDOMElement; Point: TPointObject): TPlacedObject;
    function LineShare(const Text: string; const First, Second: TPlacedObject; out Share: string): boolean;
    procedure ReadSingle(Element: TDOMElement);
    procedure ReadEndLine(Element: TDOMElement);
    procedure ReadAlongLine(Element: TDOMElement);
    procedure ReadNormal(Element: TDOMElement);
    procedure ReadBisector(Element: TDOMElement);
    procedure ReadCorner(Element: TDOMElement);
    procedure ReadLineCrossing(Element: TDOMElement);
    procedure ReadFoot(Element: TDOMElement; AtAngle: boolean);
    procedure ReadContact(Element: TDOMElement);
    procedure ReadShoulder(Element: TDOMElement);
    procedure ReadCircles(Element: TDOMElement);
    function ContactPick(Contact: TCircleEdgePoint; const Centre, First: TPlacedObject; const Line: TCrossedLine): integer;
    procedure CheckShoulders;
    function Lines(Source: TStringList; More: integer): TStringArray;
  public
    constructor Create(ACatalogue: TCatalogue; APattern: TPattern);
    destructor Destroy; override;
    function MeasurementText(const Name: string; out Text: string): boolean; override;
    function VariableText(const Name: string; out Text: string): boolean; override;
    function PointText(const Name: string; out Text: string): boolean; override;
    function CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean; override;
    function Read(Document: TXMLDocument; out AReport: TSeamlyPatternReport; out ErrorMessage: string): boolean;
  end;

function IsElement(Node: TDOMNode; const Names: array of string): boolean;
var
  Name: string;
begin
  if Node is TDOMElement then
    for Name in Names do
      if Node.NodeName = unicodestring(Name) then
        Exit(True);
  Result := False;
end;

// A number with no sign, as our formulas write one
function IsPlainNumber(const Text: string; out Value: double): boolean;
begin
  Value := 0;
  Result := (Text <> '') and (Text[1] in ['0'..'9']) and TextToFiniteFloat(Text, Value);
end;

{ TSeamlyPatternReader }

constructor TSeamlyPatternReader.Create(ACatalogue: TCatalogue; APattern: TPattern);
begin
  inherited Create;
  FCatalogue := ACatalogue;
  FPattern := APattern;
  FRenamed := TStringList.Create;
  FLeftOut := TStringList.Create;
  FNotes := TStringList.Create;
  FObjects := TPlacedMap.Create;
  FPoints := TPlacedMap.Create;
  FVariables := TTextMap.Create;
  FKeys := TTextMap.Create;
  FKeyNames := TTextMap.Create;
  FLines := TPlacedMap.Create;
  FNames := TElementNames.Create;
end;

destructor TSeamlyPatternReader.Destroy;
begin
  FreeAndNil(FNames);
  FreeAndNil(FLines);
  FreeAndNil(FKeyNames);
  FreeAndNil(FKeys);
  FreeAndNil(FVariables);
  FreeAndNil(FPoints);
  FreeAndNil(FObjects);
  FreeAndNil(FNotes);
  FreeAndNil(FLeftOut);
  FreeAndNil(FRenamed);
  inherited Destroy;
end;

procedure TSeamlyPatternReader.Report(Lines: TStringList; var More: integer; const Line: string);
begin
  if Lines.Count < REPORT_MAX_LINES then
    Lines.Add(Line)
  else
    Inc(More);
end;

function TSeamlyPatternReader.Lines(Source: TStringList; More: integer): TStringArray;
begin
  Result := Source.ToStringArray;
  if More > 0 then
    Insert(Format(rsSeamlyMoreLines, [More]), Result, Length(Result));
end;

procedure TSeamlyPatternReader.LeaveOut(const What, Reason: string);
begin
  Report(FLeftOut, FMoreLeftOut, Format(rsSeamlyLeftOut, [What, Reason]));
end;

// Leaves the object out and remembers that, so what is built on it is too, and
// a formula never reads an earlier point of the same name in its place
procedure TSeamlyPatternReader.LeaveOutObject(Element: TDOMElement; const Reason: string);
var
  Item: TPlacedObject;
  Name: string;
begin
  Item := Default(TPlacedObject);
  Item.SeamlyName := LabelOf(Element);
  FObjects.AddOrSetValue(AttributeOf(Element, 'id'), Item);
  Name := AttributeOf(Element, 'name');
  if (Name <> '') and IsElement(Element, ['point']) then
    FPoints.AddOrSetValue(Name, Item);
  LeaveOut(Item.SeamlyName, Reason);
end;

// Their name for it, or its kind and ID when it has none
function TSeamlyPatternReader.LabelOf(Element: TDOMElement): string;
begin
  Result := ShortenedText(AttributeOf(Element, 'name'), NAME_MAX_LENGTH);
  if Result = '' then
    Result := ShortenedText(string(UTF8Encode(Element.NodeName)) + ' ' + AttributeOf(Element, 'id'), NAME_MAX_LENGTH);
end;

function TSeamlyPatternReader.MeasurementText(const Name: string; out Text: string): boolean;
var
  Entry: TCatalogueEntry;
  Wanted, Key, Other: string;
  Number: integer;
begin
  Result := True;
  if not FKeys.TryGetValue(Name, Key) then
  begin
    if not SeamlyMeasurementKey(Name, FCatalogue, Entry, Wanted) then
      Exit(False);
    // Older files write a variable without its mark
    if not Assigned(Entry) and FVariables.ContainsKey(Name) then
      Exit(False);
    // Two of theirs may come to one key, as when only their accents differ.
    // The measurement file numbers them too, but in its own order.
    Key := Wanted;
    Number := 1;
    while FKeyNames.TryGetValue(LowerCase(Key), Other) do
    begin
      Inc(Number);
      Key := NumberedName(Wanted, Number);
    end;
    if Number > 1 then
      Report(FNotes, FMoreNotes, Format(rsSeamlyOneKey, [Name, FKeyNames[LowerCase(Wanted)], Key]));
    FKeys.Add(Name, Key);
    FKeyNames.Add(LowerCase(Key), Name);
    if (Key <> Name) and (SEAMLY_CUSTOM_MARK + Key <> Name) then
      Report(FRenamed, FMoreRenamed, Name + ' -> ' + SEAMLY_CUSTOM_MARK + Key);
  end;
  Text := SEAMLY_CUSTOM_MARK + Key;
end;

function TSeamlyPatternReader.VariableText(const Name: string; out Text: string): boolean;
var
  Ours: string;
begin
  Text := '';
  if not FVariables.TryGetValue(Name, Ours) then
    Exit(False);
  Result := Ours <> '';
  if Result then
    Text := VARIABLE_MARK + Ours
  else
    FMissing := Format(rsSeamlyVariable, [Name]);
end;

function TSeamlyPatternReader.PointText(const Name: string; out Text: string): boolean;
var
  Item: TPlacedObject;
begin
  Text := '';
  if not FPoints.TryGetValue(Name, Item) then
    Exit(False);
  Result := Item.Key <> '';
  if Result then
    Text := Item.Name
  else
    FMissing := Item.SeamlyName;
end;

function TSeamlyPatternReader.CurveText(const Name: string; Segment: integer; Value: TSeamlyCurveValue; out Text: string): boolean;
begin
  Text := '';
  FMissing := Name;
  Result := False;
end;

// The formula in one of the object's attributes as ours; when it cannot be
// read, False with the reason in the report, naming the object as What
function TSeamlyPatternReader.Translated(Element: TDOMElement; const Attribute, CurrentLength, What: string; out Formula: string): boolean;
var
  Text, Reason: string;
begin
  FMissing := '';
  Text := AttributeOf(Element, Attribute);
  Result := TranslateSeamlyFormula(Text, Self, CurrentLength, Formula, Reason);
  if Result then
    Exit;
  if FMissing <> '' then
    Reason := Format(rsSeamlyBuiltOn, [FMissing])
  else
    Reason := Format(rsSeamlyBadFormula, [ShortenedText(Text, SHORT_TEXT_MAX_LENGTH), Reason]);
  if What <> '' then
    LeaveOut(What, Reason)
  else
    LeaveOutObject(Element, Reason);
end;

// Gives each variable our name for it, before any formula is read
procedure TSeamlyPatternReader.NameVariables(Items: TFPList);
var
  Theirs, Ours: TStringArray;
  Index: integer;
begin
  Theirs := nil;
  SetLength(Theirs, Items.Count);
  for Index := 0 to Items.Count - 1 do
  begin
    Theirs[Index] := AttributeOf(TDOMElement(Items[Index]), 'name');
    if Theirs[Index].StartsWith(VARIABLE_MARK) then
      Delete(Theirs[Index], 1, Length(VARIABLE_MARK));
  end;
  Ours := ImportedNames(Theirs, FALLBACK_VARIABLE);
  for Index := 0 to Items.Count - 1 do
  begin
    FNames.AddOrSetValue(TDOMElement(Items[Index]), Ours[Index]);
    if Ours[Index] <> Theirs[Index] then
      Report(FRenamed, FMoreRenamed, VARIABLE_MARK + Theirs[Index] + ' -> ' + VARIABLE_MARK + Ours[Index]);
  end;
end;

procedure TSeamlyPatternReader.ReadVariables(Root: TDOMNode);
var
  Items: TFPList;
  Group, Item: TDOMNode;
  Element: TDOMElement;
  Name, Formula, What, Description: string;
  Index: integer;
begin
  Items := TFPList.Create;
  try
    Group := Root.FirstChild;
    while Assigned(Group) do
    begin
      if IsElement(Group, ['increments', 'variables']) then
      begin
        Item := Group.FirstChild;
        while Assigned(Item) do
        begin
          if IsElement(Item, ['increment', 'variable']) then
            Items.Add(Item);
          Item := Item.NextSibling;
        end;
      end;
      Group := Group.NextSibling;
    end;
    if Items.Count > VARIABLES_MAX_ITEMS then
    begin
      Items.Count := VARIABLES_MAX_ITEMS;
      Report(FNotes, FMoreNotes, rsSeamlyPatternFull);
    end;
    NameVariables(Items);
    for Index := 0 to Items.Count - 1 do
    begin
      Element := TDOMElement(Items[Index]);
      Name := AttributeOf(Element, 'name');
      if Name.StartsWith(VARIABLE_MARK) then
        Delete(Name, 1, Length(VARIABLE_MARK));
      What := VARIABLE_MARK + ShortenedText(Name, NAME_MAX_LENGTH);
      FVariables.AddOrSetValue(Name, '');
      if not Translated(Element, 'formula', '', What, Formula) then
        Continue;
      Description := AttributeOf(Element, 'description');
      if CharacterCount(Description) > DESCRIPTION_MAX_LENGTH then
      begin
        Description := ShortenedText(Description, DESCRIPTION_MAX_LENGTH);
        Report(FNotes, FMoreNotes, Format(rsSeamlyShortened, [Format(rsSeamlyDescriptionOf, [What]), DESCRIPTION_MAX_LENGTH]));
      end;
      if Assigned(FPattern.AddVariable(FNames[Element], Formula, Description)) then
        FVariables.AddOrSetValue(Name, FNames[Element])
      else
        LeaveOut(What, FPattern.LastError);
    end;
  finally
    FreeAndNil(Items);
  end;
end;

// Gives every point of every block our name for it, those of tools that are
// left out too, so a point's name never depends on them
procedure TSeamlyPatternReader.NamePoints(Root: TDOMNode);
var
  Items, Blocks: TStringList;
  Block, Group, Item: TDOMNode;
  Ours: TStringArray;
  Shown: string;
  Index: integer;
begin
  Items := TStringList.Create;
  Blocks := TStringList.Create;
  try
    Block := Root.FirstChild;
    while Assigned(Block) do
    begin
      if IsElement(Block, ['draw', 'draftBlock']) then
      begin
        Group := Block.FindNode('calculation');
        Item := nil;
        if Assigned(Group) then
          Item := Group.FirstChild;
        while Assigned(Item) do
        begin
          if IsElement(Item, ['point']) and (AttributeOf(TDOMElement(Item), 'name') <> '') then
          begin
            Items.AddObject(AttributeOf(TDOMElement(Item), 'name'), Item);
            Blocks.Add(ShortenedText(AttributeOf(TDOMElement(Block), 'name'), NAME_MAX_LENGTH));
          end;
          Item := Item.NextSibling;
        end;
      end;
      Block := Block.NextSibling;
    end;
    Ours := ImportedNames(Items.ToStringArray, FALLBACK_POINT);
    for Index := 0 to Items.Count - 1 do
    begin
      FNames.AddOrSetValue(TDOMElement(Items.Objects[Index]), Ours[Index]);
      if Ours[Index] = Items[Index] then
        Continue;
      Shown := ShortenedText(Items[Index], NAME_MAX_LENGTH);
      if Blocks[Index] <> '' then
        Shown := Format(rsSeamlyBlockName, [Shown, Blocks[Index]]);
      Report(FRenamed, FMoreRenamed, Shown + ' -> ' + Ours[Index]);
    end;
  finally
    FreeAndNil(Blocks);
    FreeAndNil(Items);
  end;
end;

// The object an attribute names by its ID; when it was left out, or is not in
// the file, False with Element left out too
function TSeamlyPatternReader.Placed(Element: TDOMElement; const Attribute: string; out Item: TPlacedObject): boolean;
var
  Id: string;
begin
  Id := AttributeOf(Element, Attribute);
  Result := FObjects.TryGetValue(Id, Item);
  if not Result then
    LeaveOutObject(Element, Format(rsSeamlyNoObject, [ShortenedText(Id, NAME_MAX_LENGTH)]))
  else if Item.Key = '' then
  begin
    LeaveOutObject(Element, Format(rsSeamlyBuiltOn, [Item.SeamlyName]));
    Result := False;
  end;
end;

function TSeamlyPatternReader.PlacedPair(Element: TDOMElement; const FirstAttribute, SecondAttribute: string;
  out First, Second: TPlacedObject): boolean;
begin
  Second := Default(TPlacedObject);
  Result := Placed(Element, FirstAttribute, First) and Placed(Element, SecondAttribute, Second);
end;

// The line drawn between two points, whichever way it runs, added when there
// is none; '' when it cannot be
function TSeamlyPatternReader.AddDrawnLine(const First, Second: TPlacedObject): string;
var
  Line: TLineObject;
  Ends: string;
  Drawn: TPlacedObject;
begin
  if CompareStr(First.Key, Second.Key) < 0 then
    Ends := First.Key + ' ' + Second.Key
  else
    Ends := Second.Key + ' ' + First.Key;
  if FLines.TryGetValue(Ends, Drawn) then
    Exit(Drawn.Key);
  Result := '';
  Line := FPattern.AddLine(First.Key, Second.Key);
  if not Assigned(Line) then
    Exit;
  Drawn := Default(TPlacedObject);
  Drawn.Key := Line.Key;
  FLines.Add(Ends, Drawn);
  Result := Line.Key;
end;

// Seamly2D crosses lines through pairs of points, and we cross edges, so there
// has to be a line between them
function TSeamlyPatternReader.LineBetween(Element: TDOMElement; const First, Second: TPlacedObject; out Line: TCrossedLine): boolean;
begin
  Line := Default(TCrossedLine);
  Result := False;
  if First.Key = Second.Key then
  begin
    LeaveOutObject(Element, Format(rsSeamlySamePoint, [First.SeamlyName]));
    Exit;
  end;
  Line.Key := AddDrawnLine(First, Second);
  Result := Line.Key <> '';
  if Result then
    Line.Reversed := TLineObject(FPattern.FindNode(Line.Key)).StartKey <> First.Key
  else
    LeaveOutObject(Element, FPattern.LastError);
end;

// The line some of their tools draw to the point they place
procedure TSeamlyPatternReader.DrawLine(Element: TDOMElement; const From, Till: TPlacedObject);
var
  Style: string;
begin
  // Its name before version 0.6.1, and since
  Style := AttributeOf(Element, 'typeLine');
  if Style = '' then
    Style := AttributeOf(Element, 'lineType');
  if (Style <> '') and (Style <> NO_LINE) and (Till.Key <> '') then
    AddDrawnLine(From, Till);
end;

// Our name for the point. A line made on the way may have taken it for its own,
// as Line_A_B, and then gives it up.
function TSeamlyPatternReader.PointName(Element: TDOMElement): string;
var
  Holder: TDraftObject;
begin
  Result := FNames[Element];
  Holder := FPattern.FindObject(Result);
  if Holder is TLineObject then
    FPattern.Rename(Holder, FPattern.FreeObjectName(Result));
end;

// Remembers the point made for Element, or leaves it out when there is none
function TSeamlyPatternReader.Finish(Element: TDOMElement; Point: TPointObject): TPlacedObject;
begin
  Result := Default(TPlacedObject);
  if not Assigned(Point) then
  begin
    LeaveOutObject(Element, FPattern.LastError);
    Exit;
  end;
  Result.Key := Point.Key;
  Result.Name := Point.Name;
  Result.SeamlyName := LabelOf(Element);
  FObjects.AddOrSetValue(AttributeOf(Element, 'id'), Result);
  FPoints.AddOrSetValue(AttributeOf(Element, 'name'), Result);
end;

procedure TSeamlyPatternReader.ReadSingle(Element: TDOMElement);
var
  XText, YText: string;
begin
  if Translated(Element, 'x', '', '', XText) and Translated(Element, 'y', '', '', YText) then
    Finish(Element, FPattern.AddFreePoint(PointName(Element), XText, YText));
end;

procedure TSeamlyPatternReader.ReadEndLine(Element: TDOMElement);
var
  Base: TPlacedObject;
  LengthText, AngleText: string;
begin
  if Placed(Element, 'basePoint', Base) and Translated(Element, 'length', '', '', LengthText) and
    Translated(Element, 'angle', '', '', AngleText) then
    DrawLine(Element, Base, Finish(Element, FPattern.AddOffsetPoint(PointName(Element), Base.Key, omPolar, LengthText, AngleText)));
end;

// Whether Text, a formula of theirs, is only a share of the line from First to
// Second, such as CurrentLength / 2 or 0.25 * Line_A_B; Share is then ours,
// from 0 to 1
function TSeamlyPatternReader.LineShare(const Text: string; const First, Second: TPlacedObject; out Share: string): boolean;
var
  Rest, Name: string;
  Value: double;
  Position: integer;
  Divided: boolean;
begin
  Share := '';
  Result := False;
  Rest := StringReplace(Text, ' ', '', [rfReplaceAll]);
  for Name in TStringArray.Create(CURRENT_LENGTH, LINE_LENGTH_PREFIX + First.SeamlyName + '_' + Second.SeamlyName,
      LINE_LENGTH_PREFIX + Second.SeamlyName + '_' + First.SeamlyName) do
  begin
    if Rest = Name then
      Rest := '1'
    else if Rest.StartsWith(Name + '*') or Rest.StartsWith(Name + '/') then
    begin
      Position := Length(Name) + 1;
      Divided := Rest[Position] = '/';
      Rest := Copy(Rest, Position + 1, MaxInt);
      if not IsPlainNumber(Rest, Value) then
        Exit;
      if Divided then
      begin
        if Value < 1 then
          Exit;
        Share := '1 / ' + Rest;
        Exit(True);
      end;
    end
    else if Rest.EndsWith('*' + Name) then
      Rest := Copy(Rest, 1, Length(Rest) - Length(Name) - 1)
    else
      Continue;
    Result := IsPlainNumber(Rest, Value) and (Value >= 0) and (Value <= 1);
    if Result then
      Share := Rest;
    Exit;
  end;
end;

procedure TSeamlyPatternReader.ReadAlongLine(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  Share, LengthText: string;
  Point: TPointObject;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) then
    Exit;
  if LineShare(AttributeOf(Element, 'length'), First, Second, Share) then
    Point := FPattern.AddBetweenPoint(PointName(Element), First.Key, Second.Key, amRatio, Share)
  else
  begin
    if not Translated(Element, 'length', Format('distance(%s, %s)', [First.Name, Second.Name]), '', LengthText) then
      Exit;
    Point := FPattern.AddOffsetPoint(PointName(Element), First.Key, omPolar, LengthText, Format('direction(%s, %s)', [First.Name, Second.Name]));
  end;
  DrawLine(Element, First, Finish(Element, Point));
end;

procedure TSeamlyPatternReader.ReadNormal(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  LengthText, AngleText, Turned: string;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) or not Translated(Element, 'length', '', '', LengthText) then
    Exit;
  Turned := Format('direction(%s, %s) + 90', [First.Name, Second.Name]);
  if AttributeOf(Element, 'angle') <> '' then
  begin
    if not Translated(Element, 'angle', '', '', AngleText) then
      Exit;
    if AngleText.StartsWith('-') then
      AngleText := '(' + AngleText + ')';
    if AngleText <> '0' then
      Turned := Turned + ' + ' + AngleText;
  end;
  DrawLine(Element, First, Finish(Element, FPattern.AddOffsetPoint(PointName(Element), First.Key, omPolar, LengthText, Turned)));
end;

procedure TSeamlyPatternReader.ReadBisector(Element: TDOMElement);
var
  First, Corner, Third: TPlacedObject;
  LengthText, Halfway: string;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Corner) or not Placed(Element, 'thirdPoint', Third) or not
    Translated(Element, 'length', '', '', LengthText) then
    Exit;
  Halfway := Format('bisect(direction(%s, %s), direction(%s, %s))', [Corner.Name, First.Name, Corner.Name, Third.Name]);
  DrawLine(Element, Corner, Finish(Element, FPattern.AddOffsetPoint(PointName(Element), Corner.Key, omPolar, LengthText, Halfway)));
end;

// Level with one point and square to the other
procedure TSeamlyPatternReader.ReadCorner(Element: TDOMElement);
var
  First, Second, Point: TPlacedObject;
begin
  if not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) then
    Exit;
  Point := Finish(Element, FPattern.AddFreePoint(PointName(Element), First.Name + '.x', Second.Name + '.y'));
  DrawLine(Element, First, Point);
  DrawLine(Element, Second, Point);
end;

procedure TSeamlyPatternReader.ReadLineCrossing(Element: TDOMElement);
var
  First, Second, Third, Fourth: TPlacedObject;
  LineA, LineB: TCrossedLine;
begin
  if PlacedPair(Element, 'p1Line1', 'p2Line1', First, Second) and PlacedPair(Element, 'p1Line2', 'p2Line2', Third, Fourth) and
    LineBetween(Element, First, Second, LineA) and LineBetween(Element, Third, Fourth, LineB) then
    Finish(Element, FPattern.AddIntersectPoint(PointName(Element), LineA.Key, LineB.Key, True, True, 1));
end;

procedure TSeamlyPatternReader.ReadFoot(Element: TDOMElement; AtAngle: boolean);
var
  Base, First, Second: TPlacedObject;
  Line: TCrossedLine;
  AngleText: string;
  Direction: TProjectDirection;
begin
  AngleText := '';
  Direction := pdPerpendicular;
  if not Placed(Element, 'basePoint', Base) or not PlacedPair(Element, 'p1Line', 'p2Line', First, Second) then
    Exit;
  if AtAngle then
  begin
    Direction := pdAngle;
    if not Translated(Element, 'angle', '', '', AngleText) then
      Exit;
  end;
  if LineBetween(Element, First, Second, Line) then
    DrawLine(Element, Base, Finish(Element, FPattern.AddProjectPoint(PointName(Element), Base.Key, Line.Key, Direction, AngleText, True)));
end;

// Which crossing Seamly2D takes, worked out at the values now: the one between
// the line's points when only one is, and otherwise the nearer to the first
function TSeamlyPatternReader.ContactPick(Contact: TCircleEdgePoint; const Centre, First: TPlacedObject; const Line: TCrossedLine): integer;
var
  Edge: TLineObject;
  Crossings: TEdgeCrossingArray;
  CentrePosition, FirstPosition: TVec2;
  Further: integer;

  function OnLine(const Crossing: TEdgeCrossing): boolean;
  begin
    Result := (Crossing.Position >= -ON_LINE_TOLERANCE) and (Crossing.Position <= Edge.Length + ON_LINE_TOLERANCE);
  end;

begin
  Result := 1;
  if FChosen < MAX_CHOSEN_CROSSINGS then
  begin
    Inc(FChosen);
    FPattern.Evaluate;
  end;
  if Contact.State <> esValid then
  begin
    // A circle that misses the line is a problem to list, not a choice
    if Contact.State <> esInvalid then
      Report(FNotes, FMoreNotes, Format(rsSeamlyFirstCrossing, [Contact.Name]));
    Exit;
  end;
  Edge := TLineObject(FPattern.FindNode(Line.Key));
  CentrePosition := TPointObject(FPattern.FindNode(Centre.Key)).Position;
  FirstPosition := TPointObject(FPattern.FindNode(First.Key)).Position;
  Crossings := CrossCircleEdge(CentrePosition, Distance(CentrePosition, Contact.Position), Edge, True);
  if Length(Crossings) < 2 then
    Exit;
  // Along the line from the first point to the second, whichever way ours runs
  Further := 1;
  if Line.Reversed then
    Further := 0;
  if OnLine(Crossings[0]) <> OnLine(Crossings[1]) then
    Result := Ord(OnLine(Crossings[1])) + 1
  // As near as the other counts as nearer
  else if Distance(FirstPosition, Crossings[Further].Point) <= Distance(FirstPosition, Crossings[1 - Further].Point) + ON_LINE_TOLERANCE then
    Result := Further + 1
  else
    Result := 2 - Further;
end;

procedure TSeamlyPatternReader.ReadContact(Element: TDOMElement);
var
  Centre, First, Second: TPlacedObject;
  Line: TCrossedLine;
  RadiusText: string;
  Contact: TCircleEdgePoint;
  Pick: integer;
begin
  if not Placed(Element, 'center', Centre) or not PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) or not
    Translated(Element, 'radius', '', '', RadiusText) or not LineBetween(Element, First, Second, Line) then
    Exit;
  Contact := FPattern.AddCircleEdgePoint(PointName(Element), Centre.Key, RadiusText, Line.Key, True, 1);
  if Assigned(Contact) then
  begin
    Pick := ContactPick(Contact, Centre, First, Line);
    // Nothing is built on it yet, so it can be made again
    if (Pick <> 1) and FPattern.Delete(Contact) then
      Contact := FPattern.AddCircleEdgePoint(PointName(Element), Centre.Key, RadiusText, Line.Key, True, Pick);
  end;
  Finish(Element, Contact);
end;

// Theirs is the crossing past the line's second point, so it is always the one
// further along the line
procedure TSeamlyPatternReader.ReadShoulder(Element: TDOMElement);
var
  Centre, First, Second, Point: TPlacedObject;
  Line: TCrossedLine;
  LengthText: string;
  Pick: integer;
begin
  if not Placed(Element, 'pShoulder', Centre) or not PlacedPair(Element, 'p1Line', 'p2Line', First, Second) or not
    Translated(Element, 'length', '', '', LengthText) or not LineBetween(Element, First, Second, Line) then
    Exit;
  Pick := 2;
  if Line.Reversed then
    Pick := 1;
  Point := Finish(Element, FPattern.AddCircleEdgePoint(PointName(Element), Centre.Key, LengthText, Line.Key, True, Pick));
  if Point.Key = '' then
    Exit;
  SetLength(FShoulders, Length(FShoulders) + 1);
  FShoulders[High(FShoulders)].Key := Point.Key;
  FShoulders[High(FShoulders)].FirstKey := First.Key;
  FShoulders[High(FShoulders)].SecondKey := Second.Key;
  DrawLine(Element, Centre, Point);
end;

procedure TSeamlyPatternReader.ReadCircles(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  RadiusA, RadiusB: string;
  Pick: integer;
begin
  if not PlacedPair(Element, 'c1Center', 'c2Center', First, Second) or not Translated(Element, 'c1Radius', '', '', RadiusA) or
    not Translated(Element, 'c2Radius', '', '', RadiusB) then
    Exit;
  // Their first crossing is to the right going from one centre to the other, and our first to the left
  Pick := 2;
  if AttributeOf(Element, 'crossPoint') = '2' then
    Pick := 1;
  Finish(Element, FPattern.AddCircleCirclePoint(PointName(Element), First.Key, RadiusA, Second.Key, RadiusB, Pick));
end;

procedure TSeamlyPatternReader.ReadLine(Element: TDOMElement);
var
  First, Second: TPlacedObject;
  Line: TCrossedLine;
begin
  if PlacedPair(Element, 'firstPoint', 'secondPoint', First, Second) then
    LineBetween(Element, First, Second, Line);
end;

procedure TSeamlyPatternReader.ReadPoint(Element: TDOMElement);
var
  Kind: string;
begin
  if not FNames.ContainsKey(Element) then
  begin
    LeaveOutObject(Element, rsSeamlyNoName);
    Exit;
  end;
  Kind := AttributeOf(Element, 'type');
  case Kind of
    // One file has it with a space
    'single', 'sing le': ReadSingle(Element);
    'endLine': ReadEndLine(Element);
    'alongLine': ReadAlongLine(Element);
    'normal': ReadNormal(Element);
    'bisector': ReadBisector(Element);
    'pointOfIntersection', 'intersectXY': ReadCorner(Element);
    'lineIntersect': ReadLineCrossing(Element);
    'lineIntersectAxis': ReadFoot(Element, True);
    'height': ReadFoot(Element, False);
    'pointOfContact': ReadContact(Element);
    'shoulder': ReadShoulder(Element);
    'pointOfIntersectionCircles': ReadCircles(Element);
    else
      LeaveOutObject(Element, Format(rsSeamlyNoTool, [ShortenedText(Kind, NAME_MAX_LENGTH)]));
  end;
end;

procedure TSeamlyPatternReader.ReadObject(Element: TDOMElement);
var
  Kind: string;
begin
  if IsElement(Element, ['point']) then
    ReadPoint(Element)
  else if IsElement(Element, ['line']) then
    ReadLine(Element)
  else
  begin
    Kind := AttributeOf(Element, 'type');
    if Kind = '' then
      Kind := string(UTF8Encode(Element.NodeName));
    LeaveOutObject(Element, Format(rsSeamlyNoTool, [ShortenedText(Kind, NAME_MAX_LENGTH)]));
  end;
end;

procedure TSeamlyPatternReader.ReadBlock(Calculation: TDOMNode);
var
  Item: TDOMNode;
begin
  Item := Calculation.FirstChild;
  while Assigned(Item) do
  begin
    // A tool makes at most a point and two lines
    if FPattern.ObjectCount > OBJECTS_MAX_ITEMS - 3 then
    begin
      Report(FNotes, FMoreNotes, rsSeamlyPatternFull);
      Exit;
    end;
    if Item is TDOMElement then
      ReadObject(TDOMElement(Item));
    Item := Item.NextSibling;
  end;
end;

// Where the circle does not reach past the line's second point, Seamly2D puts
// a shoulder point on that point. Ours is where the circle crosses.
procedure TSeamlyPatternReader.CheckShoulders;
var
  Shoulder: TShoulder;
  Point, First, Second: TPointObject;
begin
  for Shoulder in FShoulders do
  begin
    Point := TPointObject(FPattern.FindNode(Shoulder.Key));
    First := TPointObject(FPattern.FindNode(Shoulder.FirstKey));
    Second := TPointObject(FPattern.FindNode(Shoulder.SecondKey));
    if (Point.State = esValid) and (Dot(Point.Position - Second.Position, Second.Position - First.Position) < 0) then
      Report(FNotes, FMoreNotes, Format(rsSeamlyShoulder, [Point.Name, Second.Name]));
  end;
end;

function TSeamlyPatternReader.Read(Document: TXMLDocument; out AReport: TSeamlyPatternReport; out ErrorMessage: string): boolean;
var
  Root, Node: TDOMNode;
  Version, AUnit, Notes, Key: string;
  PieceCount, BlockedCount: integer;
  FromValentina, MultiSize: boolean;
  Lacking: TMissingMeasurement;
begin
  AReport := Default(TSeamlyPatternReport);
  ErrorMessage := '';
  Result := False;
  Root := Document.DocumentElement;
  if not IsElement(Root, ['pattern']) or not Assigned(Root.FindNode('version')) then
  begin
    ErrorMessage := rsSeamlyNotPattern;
    Exit;
  end;
  Version := ShortenedText(ChildText(Root, 'version'), NAME_MAX_LENGTH);
  if CompareVersions(Version, OLDEST_VERSION) < 0 then
  begin
    ErrorMessage := Format(rsSeamlyTooOld, [Version, OLDEST_VERSION]);
    Exit;
  end;
  FromValentina := False;
  Node := Root.FirstChild;
  while Assigned(Node) do
  begin
    // Each program signs its files with a comment
    if (Node is TDOMComment) and string(UTF8Encode(Node.NodeValue)).Contains(VALENTINA_NAME) then
      FromValentina := True;
    Node := Node.NextSibling;
  end;
  if FromValentina and (CompareVersions(Version, NEWEST_VALENTINA) > 0) then
  begin
    ErrorMessage := Format(rsSeamlyValentina, [Version, NEWEST_VALENTINA]);
    Exit;
  end;
  if CompareVersions(Version, NEWEST_VERSION) > 0 then
    Report(FNotes, FMoreNotes, Format(rsSeamlyPatternNewer, [Version]));
  AUnit := ChildText(Root, 'unit');
  case AUnit of
    'mm': FPattern.Units := muMillimetre;
    'cm': FPattern.Units := muCentimetre;
    'inch': FPattern.Units := muInch;
    else
      ErrorMessage := Format(rsSeamlyBadUnit, [ShortenedText(AUnit, NAME_MAX_LENGTH)]);
      Exit;
  end;
  Notes := Trim(Trim(ChildText(Root, 'description')) + LineEnding + LineEnding + Trim(ChildText(Root, 'notes')));
  if CharacterCount(Notes) > NOTES_MAX_LENGTH then
  begin
    Notes := ShortenedText(Notes, NOTES_MAX_LENGTH);
    Report(FNotes, FMoreNotes, Format(rsSeamlyShortened, [rsSeamlyPatternNotes, NOTES_MAX_LENGTH]));
  end;
  FPattern.Notes := Notes;
  AReport.MeasurementFile := ShortenedText(Trim(ChildText(Root, 'measurements')), FILE_PATH_MAX_LENGTH);
  MultiSize := SeamlyFileKind(AReport.MeasurementFile, MultiSize) and MultiSize;

  ReadVariables(Root);
  NamePoints(Root);
  PieceCount := 0;
  Node := Root.FirstChild;
  while Assigned(Node) do
  begin
    if IsElement(Node, ['draw', 'draftBlock']) then
    begin
      if Assigned(Node.FindNode('calculation')) then
        ReadBlock(Node.FindNode('calculation'));
      if Assigned(Node.FindNode('details')) then
        Inc(PieceCount, Node.FindNode('details').ChildNodes.Count);
      if Assigned(Node.FindNode('pieces')) then
        Inc(PieceCount, Node.FindNode('pieces').ChildNodes.Count);
    end;
    Node := Node.NextSibling;
  end;
  if PieceCount > 0 then
    Report(FNotes, FMoreNotes, Format(rsSeamlyPieces, [PieceCount]));

  FPattern.Evaluate;
  if Assigned(FPattern.Measurements) then
    for Lacking in MissingMeasurements(PatternMeasurementKeys(FPattern), FPattern.Measurements) do
      Insert(Lacking.Key, AReport.Missing, Length(AReport.Missing))
  else
    AReport.Missing := PatternMeasurementKeys(FPattern);
  if MultiSize then
    for Key in AReport.Missing do
      if (Key = TABLE_VALUES[0]) or (Key = TABLE_VALUES[1]) then
        Report(FNotes, FMoreNotes, Format(rsSeamlyTableValue, [Key, Key]));
  if Length(AReport.Missing) = 0 then
  begin
    CheckShoulders;
    AReport.Problems := PatternProblems(FPattern, BlockedCount);
  end;
  AReport.Renamed := Lines(FRenamed, FMoreRenamed);
  AReport.LeftOut := Lines(FLeftOut, FMoreLeftOut);
  AReport.Notes := Lines(FNotes, FMoreNotes);
  Result := True;
end;

function MeasurementsBesidePattern(const PatternFile, MeasurementFile: string): string;
var
  Name: string;
begin
  // Theirs may be written with either system's separators
  Name := ExtractFileName(SetDirSeparators(StringReplace(MeasurementFile, '\', '/', [rfReplaceAll])));
  if Name = '' then
    Exit('');
  Result := ConcatPaths([ExtractFileDir(ExpandFileName(PatternFile)), Name]);
  if not FileExists(Result) then
    Result := '';
end;

function ImportSeamlyPattern(const Text: string; Catalogue: TCatalogue; Pattern: TPattern; out Report: TSeamlyPatternReport;
  out ErrorMessage: string): boolean;
var
  Document: TXMLDocument;
  Reader: TSeamlyPatternReader;
begin
  Report := Default(TSeamlyPatternReport);
  Pattern.Clear;
  if not ReadSeamlyXML(Text, Document, ErrorMessage) then
    Exit(False);
  Result := False;
  Reader := TSeamlyPatternReader.Create(Catalogue, Pattern);
  // The pattern opens without its measurements, or with some of them
  Pattern.TakesAnyMeasurement := True;
  try
    try
      Result := Reader.Read(Document, Report, ErrorMessage);
    except
      // Anything else odd in the file is still only a file that cannot be read
      on Failure: Exception do
        ErrorMessage := Format(rsSeamlyBadFile, [Failure.Message]);
    end;
    if not Result then
      Pattern.Clear;
  finally
    Pattern.TakesAnyMeasurement := False;
    FreeAndNil(Reader);
    FreeAndNil(Document);
  end;
end;

end.
