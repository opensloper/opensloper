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

// Tour files: what loads, what is refused and why, and the API methods a
// tour's Show me may call
unit Sloper.Tests.Tour;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase;

type
  TTestTour = class(TOSTestCase)
  published
    procedure TestLoadsSteps;
    procedure TestPictures;
    procedure TestRefusedFiles;
    procedure TestTooManySteps;
    procedure TestTutorialPaths;
    procedure TestStartPattern;
    procedure TestMeasurements;
    procedure TestGuidePages;
    procedure TestStepLines;
    procedure TestProgress;
    procedure TestFailedLoadKeepsNothing;
    procedure TestAllowedMethodsOnlyEdit;
  end;

implementation

uses
  SysUtils, fpjson, Sloper.Core.Tour, Sloper.Core.Units, Sloper.API.Methods;

const
  HEAD = '{"format": "tour", "version": 1, "units": "cm", "title": "Tote", ';
  ONE_STEP = '"steps": [{"id": "a", "say": "Hello"}]}';

// A tour of one step with Members inside it, after its id and say
function StepWith(const Members: string): string;
begin
  Result := HEAD + '"steps": [{"id": "a", "say": "Hello", ' + Members + '}]}';
end;

procedure TTestTour.TestLoadsSteps;
var
  Tour: TTour;
  Err: string;
begin
  Tour := TTour.Create;
  try
    AssertTrue(Err, Tour.LoadFromText(HEAD + '"tutorial": "tutorials/tote-bag.md", "steps": [' +
      '{"id": "tool", "say": "Choose the Line tool.\n\nThen click.", "section": "2-the-body", "point": {"tool": "line"}, "wait": {"tool": "line"}},' +
      '{"id": "a", "say": "Click for A.", "point": {"drawAs": true}, "wait": {"objects": ["A", "B"], "match": "kind"},' +
      ' "do": [{"method": "add_point", "params": {"type": "freePoint", "x": "0", "y": "0"}}, {"method": "add_edge"}],' +
      ' "more": [{"page": "design/shaping.md#rounded-corners", "label": "Rounded corners"}, {"page": "design/index.md", "label": "The window"}]},' +
      '{"id": "next", "say": "Done."}]}', Err));
    AssertEquals('Tote', Tour.Title);
    AssertTrue(Tour.Units = muCentimetre);
    AssertEquals('tutorials/tote-bag.md', Tour.Tutorial);
    AssertEquals(3, Length(Tour.Steps));
    AssertEquals('Choose the Line tool.'#10#10'Then click.', Tour.Steps[0].Say);
    AssertEquals('2-the-body', Tour.Steps[0].Section);
    AssertEquals('none given', '', Tour.Steps[1].Section);
    AssertEquals(2, Length(Tour.Steps[1].More));
    AssertEquals('design/shaping.md', Tour.Steps[1].More[0].Page);
    AssertEquals('rounded-corners', Tour.Steps[1].More[0].Anchor);
    AssertEquals('Rounded corners', Tour.Steps[1].More[0].Caption);
    AssertEquals('design/index.md', Tour.Steps[1].More[1].Page);
    AssertEquals('', Tour.Steps[1].More[1].Anchor);
    AssertEquals(0, Length(Tour.Steps[0].More));
    AssertTrue(Tour.Steps[0].Point.Kind = ttTool);
    AssertEquals('line', Tour.Steps[0].Point.Name);
    AssertTrue(Tour.Steps[0].Wait.Kind = twTool);
    AssertTrue(Tour.Steps[1].Point.Kind = ttDrawAs);
    AssertTrue(Tour.Steps[1].Wait.Kind = twObjects);
    AssertTrue(Tour.Steps[1].Wait.Match = tmKind);
    AssertEquals(2, Length(Tour.Steps[1].Wait.Names));
    AssertEquals('B', Tour.Steps[1].Wait.Names[1]);
    AssertEquals(2, Length(Tour.Steps[1].Actions));
    AssertEquals('add_point', Tour.Steps[1].Actions[0].Method);
    AssertEquals('freePoint', Tour.Steps[1].Actions[0].Params.Strings['type']);
    AssertNull(Tour.Steps[1].Actions[1].Params);
    AssertTrue(Tour.Steps[2].Point.Kind = ttNone);
    AssertTrue(Tour.Steps[2].Wait.Kind = twNext);
    AssertEquals(2, Tour.IndexOfStep('next'));
    AssertEquals(-1, Tour.IndexOfStep('nothing'));
  finally
    FreeAndNil(Tour);
  end;
end;

procedure TTestTour.TestPictures;
var
  Tour, Again: TTour;
  Err: string;
begin
  Tour := TTour.Create;
  Again := TTour.Create;
  try
    AssertTrue(Err, Tour.LoadFromText(HEAD + '"steps": [' +
      '{"id": "tool", "say": "Line", "point": {"tool": "line"}, "picture": {"image": "tote-line.png"}},' +
      '{"id": "tab", "say": "Tab", "picture": {"image": "tote-tab.png", "of": {"tab": "variables"}, "when": "done", "margin": 0}},' +
      '{"id": "all", "say": "All", "picture": {"image": "tote-all.png", "of": {"canvas": true}, "margin": 400}},' +
      '{"id": "none", "say": "None"}]}', Err));
    // The defaults: the step's point, as it begins, with the usual margin
    AssertEquals('tote-line.png', Tour.Steps[0].Picture.Image);
    AssertFalse(Tour.Steps[0].Picture.Canvas);
    AssertTrue(Tour.Steps[0].Picture.Target.Kind = ttNone);
    AssertTrue(Tour.Steps[0].Picture.When = pwStart);
    AssertEquals(TOUR_PICTURE_MARGIN, Tour.Steps[0].Picture.Margin);
    AssertTrue(Tour.Steps[1].Picture.Target.Kind = ttTab);
    AssertEquals('variables', Tour.Steps[1].Picture.Target.Name);
    AssertTrue(Tour.Steps[1].Picture.When = pwDone);
    AssertEquals(0, Tour.Steps[1].Picture.Margin);
    AssertTrue(Tour.Steps[2].Picture.Canvas);
    AssertEquals(400, Tour.Steps[2].Picture.Margin);
    AssertEquals('', Tour.Steps[3].Picture.Image);
    // Written back as read, with only what is not the default
    AssertTrue(Err, Again.LoadFromText(Tour.SaveToText, Err));
    AssertEquals(Tour.SaveToText, Again.SaveToText);
    AssertTrue('only the image when the rest is the default', Pos('"picture": {' + #10 + '        "image": "tote-line.png"' +
      #10 + '      }', Tour.SaveToText) > 0);
    // One file a picture
    AssertFalse('a repeated picture', Tour.LoadFromText(HEAD + '"steps": [' +
      '{"id": "a", "say": "A", "picture": {"image": "same.png", "of": {"canvas": true}}},' +
      '{"id": "b", "say": "B", "picture": {"image": "Same.png", "of": {"canvas": true}}}]}', Err));
    AssertTrue(Err, Pos('earlier step', Err) > 0);
  finally
    FreeAndNil(Again);
    FreeAndNil(Tour);
  end;
end;

procedure TTestTour.TestRefusedFiles;
const
  // Each is refused with the words given in its message
  CASES: array[0..64, 0..1] of string = (
    ('{"format": "pattern", "version": 1, "units": "cm", "title": "T", ' + ONE_STEP, 'not a tour'),
    ('{"format": "tour", "version": 2, "units": "cm", "title": "T", ' + ONE_STEP, 'version 2'),
    ('{"format": "tour", "version": 0, "units": "cm", "title": "T", ' + ONE_STEP, 'not a tour'),
    (HEAD + '"script": "x", ' + ONE_STEP, 'unknown member "script"'),
    ('{"format": "tour", "version": 1, "units": "ft", "title": "T", ' + ONE_STEP, '"units"'),
    ('{"format": "tour", "version": 1, "units": "CM", "title": "T", ' + ONE_STEP, '"units"'),
    ('{"format": "tour", "version": 1, "units": "cm", "title": "", ' + ONE_STEP, '"title"'),
    ('{"format": "tour", "version": 1, "units": "cm", "title": "A\u0007", ' + ONE_STEP, '"title"'),
    (HEAD + '"tutorial": "../secret.md", ' + ONE_STEP, '"tutorial"'),
    (HEAD + '"tutorial": "https://example.com/x.md", ' + ONE_STEP, '"tutorial"'),
    (HEAD + '"steps": []}', 'no steps'),
    (HEAD + '"steps": [{"id": "a", "say": ""}]}', '"say"'),
    (HEAD + '"steps": [{"id": "a", "say": "Tab\there"}]}', '"say"'),
    (HEAD + '"steps": [{"id": "a b", "say": "Hello"}]}', '"id"'),
    (HEAD + '"steps": [{"id": "a", "say": "One"}, {"id": "a", "say": "Two"}]}', 'same id'),
    (HEAD + '"steps": [{"id": "a", "say": "Hello", "run": "x"}]}', 'unknown member "run"'),
    (HEAD + '"steps": [{"id": "a", "say": "Hello", "section": "2. The body"}]}', '"section"'),
    (HEAD + '"steps": [{"id": "a", "say": "Hello", "section": 2}]}', '"section"'),
    ('', 'exactly one'),
    ('"point": {"tool": "line", "tab": "variables"}', 'exactly one'),
    ('"point": {"window": "main"}', '"point"'),
    ('"point": {"drawAs": false}', '"point"'),
    ('"point": {"object": "1A"}', '"point"'),
    ('"wait": {"tool": "line", "tab": "variables"}', 'exactly one'),
    ('"wait": {"tool": "line", "match": "kind"}', '"wait"'),
    ('"wait": {"objects": []}', '"wait"'),
    ('"wait": {"objects": ["A"], "match": "most"}', '"wait"'),
    ('"do": [{"method": "add_point", "params": [1]}]', 'action 1'),
    ('"do": [{"method": "Add Point"}]', 'action 1'),
    ('"do": [{"method": "add_point", "shell": "rm"}]', 'action 1'),
    ('"do": [{"choose": "line", "open": "variables"}]', 'action 1'),
    ('"do": [{"key": "ctrl+s"}]', 'action 1'),
    ('"do": [{"click": {"on": "A", "dx": 1}}]', 'action 1'),
    ('"do": [{"click": {"from": "A", "dx": 1e6, "dy": 0}}]', 'action 1'),
    ('"do": [{"click": {"along": "Top", "at": 1.5}}]', 'action 1'),
    ('"do": [{"click": {"x": 1}}]', 'action 1'),
    ('"do": [{"set": "length"}]', 'action 1'),
    ('"do": [{"drag": "R"}]', 'action 1'),
    ('"do": [{"click": {"x": 0, "y": 0}, "base": "1A"}]', 'action 1'),
    ('"do": [{"drag": "R", "to": {"on": "A"}, "base": "A"}]', 'action 1'),
    ('"do": [{"select": ["1A"]}]', 'action 1'),
    ('"more": []', '"more"'),
    ('"more": [{"page": "a.md", "label": "A"}, {"page": "b.md", "label": "B"}, {"page": "c.md", "label": "C"}, ' +
    '{"page": "d.md", "label": "D"}]', '"more"'),
    ('"more": [{"page": "https://example.com/a.md", "label": "A"}]', '"more"'),
    ('"more": [{"page": "../a.md", "label": "A"}]', '"more"'),
    ('"more": [{"page": "a.md#b c", "label": "A"}]', '"more"'),
    ('"more": [{"page": "a.md#", "label": "A"}]', '"more"'),
    ('"more": [{"page": "a.md"}]', '"more"'),
    ('"more": [{"page": "a.md", "label": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"}]', '"more"'),
    ('"more": [{"page": "a.md", "label": "A", "url": "https://example.com"}]', '"more"'),
    ('"picture": {"image": "a.png"}', 'frames nothing'),
    ('"picture": "a.png"', '"picture"'),
    ('"picture": {"of": {"canvas": true}}', '"picture"'),
    ('"picture": {"image": "a.jpg", "of": {"canvas": true}}', '"picture"'),
    ('"picture": {"image": "../a.png", "of": {"canvas": true}}', '"picture"'),
    ('"picture": {"image": "images/a.png", "of": {"canvas": true}}', '"picture"'),
    ('"picture": {"image": "a_b.png", "of": {"canvas": true}}', '"picture"'),
    ('"picture": {"image": ".png", "of": {"canvas": true}}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"canvas": false}}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"window": "main"}}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"canvas": true}, "when": "end"}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"canvas": true}, "margin": 401}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"canvas": true}, "margin": -1}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"canvas": true}, "margin": 2.5}', '"picture"'),
    ('"picture": {"image": "a.png", "of": {"canvas": true}, "crop": [0, 0]}', '"picture"'));
var
  Tour: TTour;
  Err, Text: string;
  Index: integer;
begin
  Tour := TTour.Create;
  try
    for Index := Low(CASES) to High(CASES) do
    begin
      Text := CASES[Index, 0];
      if Text = '' then
        Text := StepWith('"point": {}')
      else if not Text.StartsWith('{') then
        Text := StepWith(Text);
      AssertFalse(Text, Tour.LoadFromText(Text, Err));
      AssertTrue(Text + ': ' + Err, Pos(CASES[Index, 1], Err) > 0);
    end;
  finally
    FreeAndNil(Tour);
  end;
end;

procedure TTestTour.TestTooManySteps;
var
  Tour: TTour;
  Err, Steps: string;
  Index: integer;
begin
  Steps := '';
  for Index := 0 to TOUR_MAX_STEPS do
  begin
    if Steps <> '' then
      Steps := Steps + ', ';
    Steps := Steps + Format('{"id": "s%d", "say": "Hello"}', [Index]);
  end;
  Tour := TTour.Create;
  try
    AssertFalse(Tour.LoadFromText(HEAD + '"steps": [' + Steps + ']}', Err));
    AssertTrue(Err, Pos(IntToStr(TOUR_MAX_STEPS), Err) > 0);
  finally
    FreeAndNil(Tour);
  end;
end;

// The pattern a tour starts from, kept as a pattern file's text without what
// each start gives itself
procedure TTestTour.TestStartPattern;
const
  PATTERN_START = '{"format": "pattern", "version": 1, "units": ';
  PATTERN_REST = ', "measurementFile": "bodice.slm", "identity": "a9d27dd4-466a-4988-a917-5754d4ea4b19", "nextId": 2, ' +
    '"variables": [{"id": 1, "name": "width", "formula": "40"}]}';
  // Not in the tour's unit, and not patterns
  REFUSED: array[0..2] of string = (PATTERN_START + '"mm"' + PATTERN_REST, '{"format": "measurements"}', '"bodice-block.sloper"');
var
  Tour, Again: TTour;
  Err: string;
  Other: string;
begin
  Tour := TTour.Create;
  Again := TTour.Create;
  try
    AssertTrue(Err, Tour.LoadFromText(HEAD + '"pattern": ' + PATTERN_START + '"cm"' + PATTERN_REST + ', ' + ONE_STEP, Err));
    AssertTrue('the pattern', Pos('"width"', Tour.PatternText) > 0);
    AssertFalse('no identity', Pos('identity', Tour.PatternText) > 0);
    AssertFalse('no measurement file', Pos('bodice.slm', Tour.PatternText) > 0);
    AssertTrue(Err, Again.LoadFromText(Tour.SaveToText, Err));
    AssertEquals('written back as read', Tour.SaveToText, Again.SaveToText);
    AssertEquals(Tour.PatternText, Again.PatternText);
    AssertTrue(Err, Tour.LoadFromText(HEAD + ONE_STEP, Err));
    AssertEquals('none', '', Tour.PatternText);
    for Other in REFUSED do
    begin
      AssertFalse(Other, Tour.LoadFromText(HEAD + '"pattern": ' + Other + ', ' + ONE_STEP, Err));
      AssertEquals(Format(rsTourBadMember, ['pattern']), Err);
      AssertEquals('nothing kept', '', Tour.PatternText);
    end;
  finally
    FreeAndNil(Again);
    FreeAndNil(Tour);
  end;
end;

// The set a tour's pattern starts with, kept as a measurement file's text
procedure TTestTour.TestMeasurements;
const
  SET_TEXT = '{"format": "measurements", "version": 1, "units": "mm", "measurements": [{"key": "waist", "value": 660}]}';
var
  Tour, Again: TTour;
  Err: string;
begin
  Tour := TTour.Create;
  Again := TTour.Create;
  try
    AssertTrue(Err, Tour.LoadFromText(HEAD + '"measurements": {"file": "skirt.slm", "set": ' + SET_TEXT + '}, ' + ONE_STEP, Err));
    AssertEquals('skirt.slm', Tour.MeasurementFile);
    AssertTrue('the set', Pos('"waist"', Tour.MeasurementText) > 0);
    AssertTrue(Err, Again.LoadFromText(Tour.SaveToText, Err));
    AssertEquals('written back as read', Tour.SaveToText, Again.SaveToText);
    AssertEquals(Tour.MeasurementText, Again.MeasurementText);
    AssertTrue(Err, Tour.LoadFromText(HEAD + ONE_STEP, Err));
    AssertEquals('none', '', Tour.MeasurementText);
    AssertFalse('none written', Pos('measurements', Tour.SaveToText) > 0);
    // The file is a bare name, and the set must load
    AssertFalse('a folder', Tour.LoadFromText(HEAD + '"measurements": {"file": "../skirt.slm", "set": ' + SET_TEXT + '}, ' +
      ONE_STEP, Err));
    AssertEquals(Format(rsTourBadMember, ['measurements']), Err);
    AssertFalse('not .slm', Tour.LoadFromText(HEAD + '"measurements": {"file": "skirt.txt", "set": ' + SET_TEXT + '}, ' +
      ONE_STEP, Err));
    AssertFalse('no set', Tour.LoadFromText(HEAD + '"measurements": {"file": "skirt.slm"}, ' + ONE_STEP, Err));
    AssertFalse('a set that does not load', Tour.LoadFromText(HEAD + '"measurements": {"file": "skirt.slm", "set": ' +
      '{"format": "pattern"}}, ' + ONE_STEP, Err));
    AssertFalse('an unknown member', Tour.LoadFromText(HEAD + '"measurements": {"file": "skirt.slm", "path": "/x", "set": ' +
      SET_TEXT + '}, ' + ONE_STEP, Err));
    AssertFalse('nothing kept', Tour.MeasurementFile <> '');
    AssertTrue(IsTourMeasurementFileName('bodice-2.slm'));
    AssertFalse(IsTourMeasurementFileName('.slm'));
    AssertFalse(IsTourMeasurementFileName('a/b.slm'));
  finally
    FreeAndNil(Again);
    FreeAndNil(Tour);
  end;
end;

procedure TTestTour.TestTutorialPaths;
begin
  AssertTrue(IsTourTutorialPath('tutorials/tote-bag.md'));
  AssertTrue(IsTourTutorialPath('index.md'));
  AssertFalse(IsTourTutorialPath('tutorials/tote-bag.html'));
  AssertFalse(IsTourTutorialPath('/tutorials/tote-bag.md'));
  AssertFalse(IsTourTutorialPath('tutorials//tote-bag.md'));
  AssertFalse(IsTourTutorialPath('tutorials/../x.md'));
  AssertFalse(IsTourTutorialPath('tutorials\x.md'));
  AssertFalse(IsTourTutorialPath('http://x.md'));
  AssertFalse(IsTourTutorialPath('.md'));
end;

// As web/src/ui/tourBubble.ts's guidePage, as the site builds its pages
procedure TTestTour.TestStepLines;
var
  Long: string;
begin
  AssertEquals('First line', TourStepLine('  First line'#10'Second'));
  Long := StringOfChar('a', 70) + ' bbbbbbbbbbbbbbb';
  AssertEquals('cut at the space before the limit', StringOfChar('a', 70) + '…', TourStepLine(Long));
  // No space: cut at a character's start, never inside its bytes
  Long := StringOfChar('a', TOUR_STEP_LINE_MAX - 1) + 'é' + 'zz';
  AssertEquals(StringOfChar('a', TOUR_STEP_LINE_MAX - 1) + '…', TourStepLine(Long));
end;

procedure TTestTour.TestProgress;
var
  List: TTourProgressArray;
begin
  List := nil;
  AssertEquals(-1, FindTourProgress(List, 'tote-bag'));
  SetTourProgress(List, 'tote-bag', 'variables', False);
  SetTourProgress(List, 'card-wallet', 'end', True);
  SetTourProgress(List, 'card-wallet', 'outline', False);
  AssertEquals(2, Length(List));
  AssertEquals('variables', List[FindTourProgress(List, 'tote-bag')].Step);
  AssertEquals('outline', List[1].Step);
  AssertTrue('finished stays', List[1].Finished);
  AssertFalse(List[0].Finished);
end;

procedure TTestTour.TestGuidePages;
begin
  AssertEquals('tutorials/tote-bag/', TourGuidePage('tutorials/tote-bag.md'));
  AssertEquals('tutorials/', TourGuidePage('tutorials/index.md'));
  AssertEquals('', TourGuidePage('index.md'));
  AssertEquals('design/shaping/#rounded-corners', TourGuideLink('design/shaping.md', 'rounded-corners'));
  AssertEquals('at its top', 'design/shaping/', TourGuideLink('design/shaping.md', ''));
  AssertEquals('#what-next', TourGuideLink('index.md', 'what-next'));
end;

// A file refused after steps with calls were read leaves an empty tour, with
// the calls' parameters freed (heaptrc reports any left)
procedure TTestTour.TestFailedLoadKeepsNothing;
var
  Tour: TTour;
  Err: string;
begin
  Tour := TTour.Create;
  try
    AssertFalse(Tour.LoadFromText(HEAD + '"steps": [{"id": "a", "say": "One", "do": [{"method": "add_point", "params": {"x": "1"}}]},' +
      ' {"id": "b", "say": "Two", "do": [{"method": "add_point", "params": {"x": "1"}}, {"method": "add_edge", "params": 3}]}]}', Err));
    AssertEquals(0, Length(Tour.Steps));
    AssertEquals('', Tour.Title);
  finally
    FreeAndNil(Tour);
  end;
end;

// Show me may only edit the pattern: no file is read or written, nothing is
// only read, and undo and redo are the user's
procedure TTestTour.TestAllowedMethodsOnlyEdit;
const
  NEVER: array[0..9] of string = ('open', 'import_pattern', 'save', 'export', 'use_measurements', 'set_measurement', 'import_variables', 'undo',
    'redo', 'render');
var
  Method: TApiMethod;
  Param: TApiParam;
  Name: string;
  Allowed: integer;
begin
  Allowed := 0;
  for Method in ApiMethods do
  begin
    if not Method.TourAllowed then
      Continue;
    Inc(Allowed);
    AssertFalse(Method.Name + ' only reads', Method.ReadOnly);
    for Name in NEVER do
      AssertFalse(Method.Name + ' is never allowed', Method.Name = Name);
    for Param in Method.Params do
      AssertFalse(Method.Name + ' takes a file: ' + Param.Name, (Param.Name = 'path') or (Param.Name = 'file') or
        Param.Name.EndsWith('Path') or Param.Name.EndsWith('File'));
  end;
  AssertTrue('the drafting methods are allowed', Allowed > 40);
  AssertTrue(FindApiMethod('add_point', Method) and Method.TourAllowed);
  AssertTrue(FindApiMethod('open', Method) and not Method.TourAllowed);
end;

initialization
  RegisterTest(TTestTour);
end.
