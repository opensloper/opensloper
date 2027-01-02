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

// The file format table holds to the code: a file with every member, read and
// written again, writes only listed members and every one of them, and each
// example on the File formats page is a file as the program writes it.
unit Sloper.Tests.FileInfo;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase;

type
  TTestFileInfo = class(TOSTestCase)
  published
    procedure TestEverySavedMemberListed;
    procedure TestEveryListedMemberWritten;
    procedure TestExamplesReadBack;
    procedure TestLayoutMatchesItsUnit;
    procedure TestSchemasForEveryFormat;
    procedure TestLimitedFormats;
    procedure TestEveryMemberHasItsLimit;
    procedure TestSchemasGiveTheLimits;
  end;

implementation

uses
  SysUtils, Classes, fpjson, Sloper.Core.JSON, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Measurements,
  Sloper.Core.OperationInfo, Sloper.Core.FileInfo, Sloper.Output.Layout, Sloper.Core.DrapeFile, Sloper.Docs.Schema,
  Sloper.Output.DrapeExport, Sloper.Core.Mesher, Sloper.Core.Materials, Sloper.Core.Tour,
  Sloper.Core.FileLimits, Sloper.Core.DrapeFit, Sloper.Core.BodyForm, Sloper.Core.FitView;

const
  // Every member outside the objects, with values that make the writer write it
  FULL_PATTERN =
    '{"format": "pattern", "version": 1, "units": "cm", "notes": "Notes", "measurementFile": "bill.slm",' +
    ' "identity": "3021d120-7482-45c9-8c9a-1b9c1b60be87", "nextId": 16,' +
    ' "variables": [{"id": 1, "name": "ease", "formula": "2", "description": "Ease"}],' +
    ' "objects": [{"id": 2, "type": "freePoint", "name": "A", "x": "0", "y": "0"},' +
    ' {"id": 10, "type": "freePoint", "name": "B", "x": "10", "y": "0"}, {"id": 11, "type": "freePoint", "name": "C", "x": "0", "y": "10"},' +
    ' {"id": 12, "type": "line", "start": 2, "end": 10, "role": "outline"}, {"id": 13, "type": "line", "start": 10, "end": 11, "role": "outline"},' +
    ' {"id": 14, "type": "line", "start": 11, "end": 2, "role": "outline"},' +
    ' {"id": 15, "type": "piece", "name": "P", "path": [{"edge": 12, "reversed": false}, {"edge": 13, "reversed": false},' +
    ' {"edge": 14, "reversed": false}], "allowance": "1", "grainline": {"angle": "90"}, "cut": {"count": 1, "mirrored": false}}],' +
    ' "materials": [{"id": 3, "name": "Main", "color": "#5B8DB8", "fill": "hatch", "allowance": 1.5, "width": 1400, "length": 900, "allowTurns": true, "fabric": "denim"}],'
    +
    ' "view": {"zoom": 1.5, "centre": [120, -200], "hiddenRoles": ["construction"], "hideAnnotations": true,' +
    ' "hiddenPieces": [15], "isolate": 15, "pieceOrder": [15]}}';
  FULL_MEASUREMENTS =
    '{"format": "measurements", "version": 1, "units": "mm", "name": "Bill", "notes": "Notes",' +
    ' "measurements": [{"key": "waist", "value": 820, "description": "Waist"}]}';
  FULL_SIZE_TABLE =
    '{"format": "measurements", "version": 1, "units": "mm", "name": "Sizes", "notes": "", "sizes": ["36", "38"],' +
    ' "measurements": [{"key": "waist", "values": [700, null], "description": "Waist"}]}';
  FULL_LAYOUT =
    '{"format": "layout", "version": 1, "units": "mm", "name": "Skirt", "nextId": 2,' +
    ' "sources": [{"id": 1, "pattern": "skirt.sloper", "measurementFile": "sizes.slm", "size": "38", "sizes": ["36", "38"]}],' +
    ' "output": {"kind": "material", "rollWidth": 900, "paper": "Mine", "paperWidth": 200, "paperHeight": 300,' +
    ' "margin": 5, "overlap": 8, "marks": "halfCircle", "fill": "tint", "nestSeamLines": true, "profile": "Laser", "outputProfile": "Leather",' +
    ' "materialWidth": 600, "materialLength": 400, "allowTurns": true, "material": "Main", "excludedPages": ["A1"]},' +
    ' "placements": [{"source": 1, "piece": 42, "copy": 2, "x": 20, "y": 30, "rotation": 90, "flipped": true}],' +
    ' "sheetNotes": [{"text": "Cut 2", "x": 10, "y": 10, "size": 14, "align": "centre", "box": true, "font": "DejaVu Sans",' +
    ' "bold": true, "italic": true}],' +
    ' "titleBlock": {"corner": "topRight", "fields": ["pattern.name", "date"], "everyPage": true}}';

  FULL_DRAPE =
    '{"format": "drape", "version": 1, "units": "mm", "name": "Dress", "nextId": 2,' +
    ' "sources": [{"id": 1, "pattern": "dress.sloper", "measurementFile": "sizes.slm", "size": "38"}],' +
    ' "body": {"kind": "measurements", "measurementFile": "me.slm", "size": "40", "arms": false}, "gap": 15, "layerGap": 8,' +
    ' "placements": [{"source": 1, "piece": 42, "copy": 2, "position": [10, -170, 900], "rotation": [0, 90, 0],' +
    ' "attached": [7], "frozen": true, "strengthen": 2.5}, {"source": 1, "piece": 43, "copy": 1, "zone": "arm_left_back", "level": "#elbow - 20",' +
    ' "around": 10, "clearance": 12, "spin": 45, "wrap": false, "layer": 1}]}';

  // Every member of a tour, with a step for each kind of point and wait
  FULL_TOUR =
    '{"format": "tour", "version": 1, "units": "cm", "title": "Tote", "description": "A bag", "tutorial": "tutorials/tote-bag.md",' +
    ' "pattern": {"format": "pattern", "version": 1, "units": "cm", "nextId": 1},' +
    ' "measurements": {"file": "tote.slm", "set": {"format": "measurements", "version": 1, "units": "mm",' +
    ' "measurements": [{"key": "waist", "value": 660}]}},' +
    ' "steps": [{"id": "a", "say": "Tool", "section": "2-the-body", "point": {"tool": "line"}, "wait": {"tool": "line"},' +
    ' "more": [{"page": "design/shaping.md#rounded-corners", "label": "Rounded corners"}],' +
    ' "picture": {"image": "a.png", "of": {"tool": "line"}, "when": "done", "margin": 0}},' +
    ' {"id": "b", "say": "Command", "point": {"command": "roundCorner"}, "wait": {"tab": "variables"},' +
    ' "picture": {"image": "b.png", "of": {"command": "roundCorner"}}},' +
    ' {"id": "c", "say": "Tab", "point": {"tab": "variables"}, "wait": {"select": ["A"]},' +
    ' "picture": {"image": "c.png", "of": {"tab": "variables"}}},' +
    ' {"id": "d", "say": "Row", "point": {"property": "length"}, "wait": {"objects": ["A"], "match": "kind"},' +
    ' "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}, {"choose": "line"},' +
    ' {"open": "variables"}, {"select": ["A"]}, {"click": {"on": "A"}}, {"click": {"from": "A", "dx": 40, "dy": -2.5}, "shift": true}, {"click": {"x": 0, "y": 5}, "base": "A"},'
    +
    ' {"click": {"along": "Top", "at": 0.5}}, {"drag": "B", "to": {"on": "A"}}, {"drag": "C", "to": {"from": "A", "dx": 1, "dy": 2}},' +
    ' {"drag": "D", "to": {"along": "Top", "at": 0.25}}, {"click": {"x": 0, "y": 12.5}}, {"drag": "E", "to": {"x": 1, "y": 2}}, {"command": "roundCorner"}, {"set": "length", "value": "#width"},'
    +
    ' {"drawAs": "placement"}]},' +
    ' {"id": "e", "say": "Draw as", "point": {"drawAs": true}, "wait": {"variables": ["width"]},' +
    ' "picture": {"image": "e.png", "of": {"drawAs": true}}},' +
    ' {"id": "f", "say": "Object", "point": {"object": "A"}, "wait": {"materials": ["Lining"]},' +
    ' "picture": {"image": "f.png", "of": {"object": "A"}}},' +
    ' {"id": "g", "say": "Row", "picture": {"image": "g.png", "of": {"property": "length"}}},' +
    ' {"id": "h", "say": "Canvas", "picture": {"image": "h.png", "of": {"canvas": true}}}]}';

// The Blender scene of the bodice block example, placed by guesses, an edge
// attached, a piece wrapped and its material denim, with every member the
// export writes
function FullBlenderScene: string;
var
  Drape: TDrape;
begin
  Drape := TDrape.Create;
  try
    Drape.FileName := ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples', 'bodice-block',
      'bodice.sdrape']);
    Drape.Name := 'Bodice';
    Drape.AddSource('bodice-block.sloper', '', '');
    Drape.LoadSources;
    Drape.GuessPlacements;
    Drape.SetAttached(0, Drape.AttachableEdges(Drape.Items[0].Piece)[0], True);
    Drape.Items[0].Frozen := True;
    Drape.Items[0].Strengthen := 2;
    // Wrapped round the body
    Drape.PlaceInZone(Drape.Items[1].Piece, ZonePlacementAt(bzTorsoBack, '#waist'));
    Drape.Sources[0].Pattern.SetMaterialFabric(Drape.Sources[0].Pattern.Materials[0], fbDenim);
    Result := DrapeSceneText(Drape, BuildDrapeExport(Drape), 'bodice.pieces.obj', 'bodice.body.obj', DEFAULT_MESH_SPACING);
  finally
    FreeAndNil(Drape);
  end;
end;

// The file as the program writes it after reading Text. A Blender scene is
// never read, and a drape result never written, so they are only laid out
// again as the program lays out JSON, a result once it has been read.
function ReadBack(const FormatName, Text: string): string;
var
  Pattern: TPattern;
  MeasurementSet: TMeasurementSet;
  Layout: TLayout;
  Drape: TDrape;
  Tour: TTour;
  Err: string;
  Root: TJSONObject;
  Draped: TDrapeResult;
  View: TFitView;
begin
  Result := '';
  Err := '';
  if FormatName = FIT_VIEW_FORMAT then
  begin
    if ReadFitView(Text, View, Err) then
      Result := FitViewToText(View);
  end
  else if (FormatName = BLENDER_FORMAT) or (FormatName = BLENDER_RESULT_FORMAT) then
  begin
    if ((FormatName = BLENDER_FORMAT) or ReadDrapeResult(Text, Draped, Err)) and ParseJSONObject(Text, Root, Err) then
    try
      Result := JSONToText(Root);
    finally
      FreeAndNil(Root);
    end;
  end
  else if FormatName = PATTERN_FORMAT then
  begin
    Pattern := TPattern.Create;
    try
      if LoadPatternFromText(Pattern, Text, Err) then
        Result := SavePatternToText(Pattern);
    finally
      FreeAndNil(Pattern);
    end;
  end
  else if FormatName = MEASUREMENT_FORMAT then
  begin
    MeasurementSet := TMeasurementSet.Create;
    try
      if MeasurementSet.LoadFromText(Text, Err) then
        Result := MeasurementSet.SaveToText;
    finally
      FreeAndNil(MeasurementSet);
    end;
  end
  else if FormatName = TOUR_FORMAT then
  begin
    Tour := TTour.Create;
    try
      if Tour.LoadFromText(Text, Err) then
        Result := Tour.SaveToText;
    finally
      FreeAndNil(Tour);
    end;
  end
  else if FormatName = DRAPE_FORMAT then
  begin
    Drape := TDrape.Create;
    try
      if Drape.LoadFromText(Text, Err) then
        Result := Drape.SaveToText;
    finally
      FreeAndNil(Drape);
    end;
  end
  else
  begin
    Layout := TLayout.Create;
    try
      if Layout.LoadFromText(Text, Err) then
        Result := Layout.SaveToText;
    finally
      FreeAndNil(Layout);
    end;
  end;
  if Result = '' then
    raise EAssertionFailedError.CreateFmt('%s does not load: %s', [FormatName, Err]);
end;

// The names of every member Item has, nested ones as list[].member and
// group.member; a pattern's objects are left to the operations table's test,
// and a tour call's params, which take any members, and a tour's measurement
// set, which the measurement file's table lists, are not looked into
procedure CollectMembers(Item: TJSONObject; const Prefix: string; Names: TStrings; InPattern: boolean);
var
  Index, Element: integer;
  FullName: string;
  Value: TJSONData;
begin
  for Index := 0 to Item.Count - 1 do
  begin
    FullName := Prefix + Item.Names[Index];
    Value := Item.Items[Index];
    if InPattern and (FullName = 'objects') and (Prefix = '') then
    begin
      Names.Add('objects');
      Continue;
    end;
    Names.Add(FullName);
    if FullName.EndsWith('[].params') or (FullName = 'measurements.set') or (FullName = 'pattern') then
      Continue;
    if Value.JSONType = jtObject then
      CollectMembers(TJSONObject(Value), FullName + '.', Names, InPattern)
    else if Value.JSONType = jtArray then
      for Element := 0 to Value.Count - 1 do
        if Value.Items[Element].JSONType = jtObject then
          CollectMembers(TJSONObject(Value.Items[Element]), FullName + '[].', Names, InPattern);
  end;
end;

// A drape result is written by the drape script, so its example stands for it
function ExampleOf(const FormatName: string): string;
var
  Info: TFileFormatInfo;
begin
  if not FindFileFormatInfo(FormatName, Info) then
    raise EAssertionFailedError.CreateFmt('no format %s', [FormatName]);
  Result := Info.Example;
end;

// Every member written when the files with every member are read back
function WrittenMembers(const FormatName: string): TStringList;
var
  Texts: array of string;
  Text, Err: string;
  Root: TJSONObject;
begin
  if FormatName = PATTERN_FORMAT then
    Texts := [FULL_PATTERN]
  else if FormatName = MEASUREMENT_FORMAT then
    Texts := [FULL_MEASUREMENTS, FULL_SIZE_TABLE]
  else if FormatName = DRAPE_FORMAT then
    Texts := [FULL_DRAPE]
  else if FormatName = TOUR_FORMAT then
    Texts := [FULL_TOUR]
  else if FormatName = BLENDER_FORMAT then
    Texts := [FullBlenderScene]
  else if FormatName = BLENDER_RESULT_FORMAT then
    Texts := [ExampleOf(BLENDER_RESULT_FORMAT)]
  else if FormatName = FIT_VIEW_FORMAT then
    Texts := [ExampleOf(FIT_VIEW_FORMAT)]
  else
    Texts := [FULL_LAYOUT];
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  for Text in Texts do
  begin
    if not ParseJSONObject(ReadBack(FormatName, Text), Root, Err) then
      raise EAssertionFailedError.Create(Err);
    try
      CollectMembers(Root, '', Result, FormatName = PATTERN_FORMAT);
    finally
      FreeAndNil(Root);
    end;
  end;
end;

procedure TTestFileInfo.TestEverySavedMemberListed;
var
  Info: TFileFormatInfo;
  Written: TStringList;
  Name: string;
  Member: TOperationMember;
begin
  for Info in FileFormatInfos do
  begin
    Written := WrittenMembers(Info.FormatName);
    try
      for Name in Written do
        AssertTrue(Format('%s: "%s" is written but not in the file table', [Info.FormatName, Name]),
          FindFileMember(Info, Name, Member));
    finally
      FreeAndNil(Written);
    end;
  end;
end;

procedure TTestFileInfo.TestEveryListedMemberWritten;
var
  Info: TFileFormatInfo;
  Written: TStringList;
  Member: TOperationMember;
  Name: string;
begin
  for Info in FileFormatInfos do
  begin
    Written := WrittenMembers(Info.FormatName);
    try
      for Member in Info.Members do
      begin
        Name := Member.Name;
        if Name.EndsWith('[]') then
          SetLength(Name, Length(Name) - 2);
        AssertTrue(Format('%s: "%s" is listed but never written', [Info.FormatName, Member.Name]), Written.IndexOf(Name) >= 0);
      end;
    finally
      FreeAndNil(Written);
    end;
  end;
end;

// The examples have this system's line ends, as the reference page around
// them; files are written with LF
procedure TTestFileInfo.TestExamplesReadBack;
var
  Info: TFileFormatInfo;
begin
  for Info in FileFormatInfos do
    AssertEquals(Info.FormatName + ' example', AdjustLineBreaks(Info.Example, tlbsLF) + #10,
      ReadBack(Info.FormatName, Info.Example));
end;

procedure TTestFileInfo.TestLayoutMatchesItsUnit;
var
  Info: TFileFormatInfo;
begin
  AssertTrue(FindFileFormatInfo(LAYOUT_FORMAT, Info));
  AssertEquals(LAYOUT_VERSION, Info.Version);
  AssertEquals(LAYOUT_EXTENSION, Info.Extension);
end;

procedure TTestFileInfo.TestSchemasForEveryFormat;
var
  Info: TFileFormatInfo;
  Text: string;
begin
  for Info in FileFormatInfos do
  begin
    AssertTrue(Info.FormatName, FileSchema(Info.FormatName, Text));
    AssertTrue(Info.FormatName, Pos('"const": "' + Info.FormatName + '"', Text) > 0);
  end;
  AssertFalse(FileSchema('nothing', Text));
end;

procedure TTestFileInfo.TestLimitedFormats;
var
  Info: TFileFormatInfo;
begin
  for Info in FileFormatInfos do
    AssertEquals(Info.FormatName, (Info.FormatName = PATTERN_FORMAT) or (Info.FormatName = MEASUREMENT_FORMAT) or
      (Info.FormatName = LAYOUT_FORMAT) or (Info.FormatName = DRAPE_FORMAT) or (Info.FormatName = BLENDER_RESULT_FORMAT) or
      (Info.FormatName = FIT_VIEW_FORMAT),
      Info.Limited);
end;

// Text gives its own limit, a formula the formulas' and a list any list's
// unless it has its own, so a member added without one fails here
procedure CheckMemberLimits(const Where: string; const Members: TOperationMemberArray);
var
  Member: TOperationMember;
  Name: string;
begin
  for Member in Members do
  begin
    Name := Where + ': ' + Member.Name;
    case Member.Kind of
      mkText:
        TAssert.AssertTrue(Name + ' has no length limit', Member.MaxLength > 0);
      mkLength, mkAngle, mkNumber, mkLengthOrRatio, mkFormula:
        TAssert.AssertEquals(Name, FORMULA_MAX_LENGTH, Member.MaxLength);
      else
        TAssert.AssertEquals(Name + ' has a length limit', 0, Member.MaxLength);
    end;
    TAssert.AssertEquals(Name + ': a limit on items only for a list', (Member.Kind = mkList) or Member.Name.EndsWith('[]'),
      Member.MaxItems > 0);
  end;
end;

procedure TTestFileInfo.TestEveryMemberHasItsLimit;
var
  Info: TFileFormatInfo;
  Operation: TOperationInfo;
  Group: TOperationGroup;
begin
  for Info in FileFormatInfos do
    if Info.Limited then
      CheckMemberLimits(Info.FormatName, Info.Members);
  for Operation in OperationInfos do
    CheckMemberLimits(Operation.TypeName, Operation.Members);
  for Group := Low(TOperationGroup) to High(TOperationGroup) do
    CheckMemberLimits('every object', CommonMembers(Group));
end;

procedure TTestFileInfo.TestSchemasGiveTheLimits;
var
  Text: string;
  Schema: TJSONObject;
  Properties: TJSONObject;
begin
  AssertTrue(FileSchema(PATTERN_FORMAT, Text));
  Schema := TJSONObject(GetJSON(Text));
  try
    Properties := Schema.Objects['properties'];
    AssertEquals(NOTES_MAX_LENGTH, Properties.Objects['notes'].Integers['maxLength']);
    AssertEquals(OBJECTS_MAX_ITEMS, Properties.Objects['objects'].Integers['maxItems']);
    AssertEquals(NAME_MAX_LENGTH, Properties.Objects['variables'].Objects['items'].Objects['properties'].Objects['name']
      .Integers['maxLength']);
    AssertEquals(SUFFIX_MAX_LENGTH, Schema.Objects['$defs'].Objects['mirror'].Objects['properties'].Objects['suffix']
      .Integers['maxLength']);
  finally
    FreeAndNil(Schema);
  end;
  AssertTrue(FileSchema(MEASUREMENT_FORMAT, Text));
  Schema := TJSONObject(GetJSON(Text));
  try
    Properties := Schema.Objects['properties'];
    AssertEquals(SIZES_MAX_ITEMS, Properties.Objects['sizes'].Integers['maxItems']);
    AssertEquals(SIZE_NAME_MAX_LENGTH, Properties.Objects['sizes'].Objects['items'].Integers['maxLength']);
  finally
    FreeAndNil(Schema);
  end;
end;

initialization
  RegisterTest(TTestFileInfo);
end.
