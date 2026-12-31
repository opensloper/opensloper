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

// The generated reference pages: committed copies that still match the
// program, and the command-line table the parser is built from.
unit Sloper.Tests.Docs;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase;

type
  TTestDocs = class(TOSTestCase)
  published
    procedure TestCommittedPagesAreCurrent;
    procedure TestUnknownTopic;
    procedure TestPagesHaveDescriptions;
    procedure TestEveryFunctionListed;
    procedure TestParserHasEveryOption;
    procedure TestEveryCommandListed;
    procedure TestPythonClientHasEveryMethod;
    procedure TestPythonClientCreatesPatternFiles;
    procedure TestDocTextLinks;
    procedure TestExamplePatternsHaveNoProblems;
    procedure TestExampleDrapesSewEverySeam;
    procedure TestTutorialImagesDrawWhatExists;
    procedure TestCommittedToursAreCurrent;
    procedure TestHeadingAnchors;
    procedure TestTourPageSections;
    procedure TestTourPageRefusals;
    procedure TestTourPageMeasurements;
    procedure TestTourPagePattern;
    procedure TestTourLinksExist;
    procedure TestTourPicturesExist;
  end;

implementation

uses
  SysUtils, Classes, StrUtils, ConsoleTools, Sloper.Core.JSON, Sloper.Core.Formula, Sloper.Core.Measurements, Sloper.Core.Pattern,
  Sloper.Core.PatternFile, Sloper.Core.PatternCheck, Sloper.CLI.Arguments, Sloper.Docs.Reference,
  Sloper.API.Methods, Sloper.Docs.Python, Sloper.Core.Units, Sloper.Core.DrapeFile, Sloper.Core.DrapeMesh, Sloper.Core.Piece,
  Sloper.Core.Tour, Sloper.Editor.Tour, Sloper.Docs.Tours;

function DocsFolder: string;
begin
  Result := ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs']);
end;

function ReferenceFolder: string;
begin
  Result := ConcatPaths([DocsFolder, 'reference']);
end;

// Loads an example pattern with the measurement file it names, if any, and evaluates it
procedure LoadExample(const FileName: string; Pattern: TPattern; Measurements: TMeasurementSet);
var
  Err: string;
begin
  if not LoadPatternFromFile(Pattern, FileName, Err) then
    raise EAssertionFailedError.Create(FileName + ': ' + Err);
  if Pattern.MeasurementFile <> '' then
  begin
    if not Measurements.LoadFromFile(MeasurementFilePath(Pattern, FileName), Err) then
      raise EAssertionFailedError.Create(FileName + ': ' + Err);
    Pattern.Measurements := Measurements;
  end;
  Pattern.Evaluate;
end;

// Run ./opensloper-make.sh docs after ./opensloper-make.sh build to write them again
procedure TTestDocs.TestCommittedPagesAreCurrent;
var
  Topic, Expected, Committed, Err: string;
begin
  for Topic in DOC_TOPICS do
  begin
    AssertTrue(Topic, ReferencePage(Topic, Expected));
    AssertTrue(Err, ReadTextFile(ConcatPaths([ReferenceFolder, StringReplace(DocTopicPath(Topic), '/', PathDelim, [rfReplaceAll])]),
      Committed, Err));
    AssertEquals('docs/reference/' + DocTopicPath(Topic) + ' is out of date: run ./opensloper-make.sh build then ./opensloper-make.sh docs', Expected,
      Committed);
  end;
end;

procedure TTestDocs.TestUnknownTopic;
var
  Markdown: string;
begin
  AssertFalse(ReferencePage('nothing', Markdown));
  AssertEquals('', Markdown);
end;

// Every generated page opens with front matter giving its search description
procedure TTestDocs.TestPagesHaveDescriptions;
var
  Topic, Markdown: string;
begin
  for Topic in DOC_TOPICS do
    if DocTopicPath(Topic).EndsWith('.md') then
    begin
      AssertTrue(Topic, ReferencePage(Topic, Markdown));
      AssertTrue(Topic + ' starts with a description', Markdown.StartsWith('---'#10'description: "'));
      AssertTrue(Topic + ' closes its front matter before the title', Pos('"'#10'---'#10#10'# ', Markdown) > 0);
    end;
end;

procedure TTestDocs.TestEveryFunctionListed;
var
  Markdown: string;
  Info: TFormulaFunctionInfo;
begin
  AssertTrue(ReferencePage('functions', Markdown));
  for Info in FormulaFunctions do
    AssertTrue(Info.Name, Pos('`' + Info.Name + '(', Markdown) > 0);
end;

procedure TTestDocs.TestParserHasEveryOption;
var
  Parser: TArgumentParser;
  Option: TCliOption;
begin
  Parser := BuildCliParser;
  try
    for Option in CLI_OPTIONS do
      AssertNotNull(Option.Name, Parser.Options[Option.Name]);
  finally
    FreeAndNil(Parser);
  end;
end;

procedure TTestDocs.TestEveryCommandListed;
var
  Markdown: string;
  Command: TCliCommand;
begin
  AssertTrue(ReferencePage('cli', Markdown));
  for Command in CLI_COMMANDS do
    AssertTrue(Command.Name, Pos('### ' + Command.Name + #10, Markdown) > 0);
end;

procedure TTestDocs.TestDocTextLinks;
const
  URL = 'https://docs.opensloper.com/reference/';
begin
  AssertEquals('See formulas (' + URL + 'formulas/).', DocText('See [formulas](formulas.md).'));
  AssertEquals('A list[str], see formulas (' + URL + 'formulas/).',
    DocText('A list[str], see [formulas](formulas.md).'));
  AssertEquals('[x, y] or [a](b) then units (' + URL + 'units/)', DocText('[x, y] or [a](b) then [units](units.md)'));
  AssertEquals('Plain [text] only', DocText('Plain [text] only'));
end;

procedure TTestDocs.TestPythonClientHasEveryMethod;
var
  Python, Reserved: string;
  Method: TApiMethod;
begin
  AssertTrue(ReferencePage(PYTHON_CLIENT_TOPIC, Python));
  AssertEquals('opensloper.py', DocTopicPath(PYTHON_CLIENT_TOPIC));
  for Method in ApiMethods do
  begin
    AssertTrue(Method.Name, Pos('    def ' + Method.Name + '(', Python) > 0);
    AssertTrue(Method.Name, Pos('self._send("' + Method.Name + '"', Python) > 0);
    // The client's own methods keep their names
    for Reserved in PYTHON_CLIENT_RESERVED do
      AssertFalse(Method.Name + ' is a name the Python client uses', SameText(Method.Name, Reserved));
  end;
  // A target is sent as id or name, and members as given
  AssertTrue(Pos('return self._send("set_formula", _target(target), {', Python) > 0);
  AssertTrue(Pos('return self._send("add_point", members, {', Python) > 0);
  AssertTrue(Pos(#13, Python) = 0);
end;

// OpenSloper.create_pattern_file writes the version and offers the units the
// program has (issue #44)
procedure TTestDocs.TestPythonClientCreatesPatternFiles;
var
  Python, Units: string;
  AUnit: TMeasureUnit;
begin
  AssertTrue(ReferencePage(PYTHON_CLIENT_TOPIC, Python));
  Units := '';
  for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
  begin
    if Units <> '' then
      Units := Units + ', ';
    Units := Units + '"' + MEASURE_UNIT_NAMES[AUnit] + '"';
  end;
  // ReferencePage gives the page with LF line ends
  AssertTrue('a static method', Pos('    @staticmethod' + #10 + '    def create_pattern_file(', Python) > 0);
  AssertTrue('the current version', Pos(#10 + 'PATTERN_VERSION = ' + IntToStr(PATTERN_VERSION) + #10, Python) > 0);
  AssertTrue('the units', Pos(#10 + 'PATTERN_UNITS = (' + Units + ')' + #10, Python) > 0);
  AssertTrue('the units it takes', Pos('units: Literal[' + Units + '] = "mm",', Python) > 0);
  AssertTrue('the format', Pos('{"format": "' + PATTERN_FORMAT + '", "version": version, "units": units}', Python) > 0);
end;

// Every file under Folder, in its subfolders too, with this extension
procedure FindFiles(const Folder, Extension: string; Found: TStrings);
var
  Search: TSearchRec;
begin
  if FindFirst(ConcatPaths([Folder, AllFilesMask]), faAnyFile, Search) = 0 then
  try
    repeat
      if (Search.Name = '.') or (Search.Name = '..') then
        Continue;
      if (Search.Attr and faDirectory) <> 0 then
        FindFiles(ConcatPaths([Folder, Search.Name]), Extension, Found)
      else if SameText(ExtractFileExt(Search.Name), Extension) then
        Found.Add(ConcatPaths([Folder, Search.Name]));
    until FindNext(Search) <> 0;
  finally
    FindClose(Search);
  end;
end;

// Every tutorial and example pattern in docs/examples opens with its measurements, if it has any, and
// works out cleanly
procedure TTestDocs.TestExamplePatternsHaveNoProblems;
var
  Files: TStringList;
  FileName, Problem: string;
  Pattern: TPattern;
  Measurements: TMeasurementSet;
  Blocked: integer;
begin
  Files := TStringList.Create;
  try
    FindFiles(ConcatPaths([DocsFolder, 'examples']), '.sloper', Files);
    AssertTrue('there are examples', Files.Count > 0);
    for FileName in Files do
    begin
      Measurements := TMeasurementSet.Create;
      Pattern := TPattern.Create;
      try
        LoadExample(FileName, Pattern, Measurements);
        for Problem in PatternProblems(Pattern, Blocked) do
          Fail(ExtractFileName(FileName) + ': ' + Problem);
      finally
        FreeAndNil(Pattern);
        FreeAndNil(Measurements);
      end;
    end;
  finally
    FreeAndNil(Files);
  end;
end;

// Every example drape in docs/examples opens, places what it means to (the
// rest only waits), and leaves no seam open
procedure TTestDocs.TestExampleDrapesSewEverySeam;
var
  Files: TStringList;
  FileName, Err: string;
  Drape: TDrape;
  Problem: TDrapeProblem;
  Waiting: TStringList;
  Copy: TDrapePieceCopy;
  Piece: TPieceObject;
begin
  Files := TStringList.Create;
  Waiting := TStringList.Create;
  try
    FindFiles(ConcatPaths([DocsFolder, 'examples']), DRAPE_EXTENSION, Files);
    AssertTrue('there are drapes', Files.Count > 0);
    for FileName in Files do
    begin
      Drape := TDrape.Create;
      try
        AssertTrue(ExtractFileName(FileName) + ': ' + Err, Drape.LoadFromFile(FileName, Err));
        Drape.LoadSources;
        AssertTrue(ExtractFileName(FileName) + ': placed', Length(Drape.Items) > 0);
        Waiting.Clear;
        for Copy in Drape.Unplaced do
          if Drape.FindPiece(Copy, Piece) then
            Waiting.Add(Format(rsDrapeUnplaced, [ExtractFileName(Drape.FindSource(Copy.SourceId).PatternFile), Piece.DisplayName,
              Copy.Copy, Piece.CutCount]));
        for Problem in Drape.Problems do
          AssertTrue(ExtractFileName(FileName) + ': ' + Problem.Text, Waiting.IndexOf(Problem.Text) >= 0);
        for Problem in DrapeSeamProblems(Drape) do
          Fail(ExtractFileName(FileName) + ': ' + Problem.Text);
      finally
        FreeAndNil(Drape);
      end;
    end;
  finally
    FreeAndNil(Waiting);
    FreeAndNil(Files);
  end;
end;

// docs/tutorials/images.list names objects to draw up to; each must still exist
procedure TTestDocs.TestTutorialImagesDrawWhatExists;
var
  Lines: TStringList;
  Line, Err, Text: string;
  Parts: TStringArray;
  Pattern: TPattern;
  Measurements: TMeasurementSet;
begin
  AssertTrue(Err, ReadTextFile(ConcatPaths([DocsFolder, 'tutorials', 'images.list']), Text, Err));
  Lines := TStringList.Create;
  try
    Lines.Text := Text;
    for Line in Lines do
    begin
      if (Trim(Line) = '') or Line.StartsWith('#') then
        Continue;
      Parts := Line.Split([' '], TStringSplitOptions.ExcludeEmpty);
      AssertEquals(Line, 3, Length(Parts));
      AssertTrue(Parts[0] + ' is drawn', FileExists(ConcatPaths([DocsFolder, 'tutorials', 'images', Parts[0]])));
      if Parts[2] = '-' then
        Continue;
      Measurements := TMeasurementSet.Create;
      Pattern := TPattern.Create;
      try
        LoadExample(ConcatPaths([DocsFolder, Parts[1]]), Pattern, Measurements);
        AssertNotNull(Parts[0] + ': ' + Parts[2] + ' is not in ' + Parts[1], Pattern.FindObject(Parts[2]));
      finally
        FreeAndNil(Pattern);
        FreeAndNil(Measurements);
      end;
    end;
  finally
    FreeAndNil(Lines);
  end;
end;

// Run ./opensloper-make.sh docs after ./opensloper-make.sh build to write them again
procedure TTestDocs.TestCommittedToursAreCurrent;
var
  Name, Page, Expected, Committed, Err: string;
begin
  for Name in BUNDLED_TOURS do
  begin
    AssertTrue(Err, ReadTextFile(ConcatPaths([DocsFolder, TOUR_PAGE_FOLDER, Name + '.md']), Page, Err));
    AssertTrue(Name + '.md: ' + Err, TourFromPage(Page, TOUR_PAGE_FOLDER + '/' + Name + '.md', DocsFolder, Expected, Err));
    AssertTrue(Err, ReadTextFile(ConcatPaths([ExtractFileDir(DocsFolder), 'data', 'tours', Name + TOUR_EXTENSION]), Committed, Err));
    AssertEquals('data/tours/' + Name + TOUR_EXTENSION + ' is out of date with its tutorial page: run ./opensloper-make.sh build ' +
      'then ./opensloper-make.sh docs', Expected, Committed);
  end;
end;

// As the site makes them, with Python-Markdown's toc
procedure TTestDocs.TestHeadingAnchors;
begin
  AssertEquals('2-the-body', HeadingAnchor('2. The body'));
  AssertEquals('5-leather-with-no-allowance', HeadingAnchor('5. Leather, with no allowance'));
  AssertEquals('what-next', HeadingAnchor('  What next  '));
  AssertEquals('the-line_tool', HeadingAnchor('The `Line_tool`'));
  AssertEquals('a-b', HeadingAnchor('A - B'));
  AssertEquals('cut-on-fold', HeadingAnchor('Cut → on fold'));
end;

const
  TOUR_LINE = '<!-- tour {"title": "Mini", "units": "mm"} -->';

// The tour of a page made of Lines
function PageTour(const Lines: array of string; out Tour: TTour; out Err: string): boolean;
var
  Text: string;
begin
  Tour := TTour.Create;
  Result := TourFromPage(string.Join(LineEnding, Lines), 'tutorials/mini.md', DocsFolder, Text, Err) and Tour.LoadFromText(Text, Err);
end;

// Each step gets the anchor of the heading it sits under, as the site makes
// it; headings and comments in front matter and code blocks are not the page's
procedure TTestDocs.TestTourPageSections;
var
  Tour: TTour;
  Err: string;
begin
  AssertTrue(Err, PageTour(['---', 'title: "## Not a heading"', '---', '', TOUR_LINE, '', '# Mini', '',
    '<!-- tour-step {"id": "welcome", "say": "Hello"} -->', '', '## 1. First', '', '```', '## Not one either',
    '<!-- tour-step {"id": "hidden", "say": "No"} -->', '```', '', '<!-- tour-step {', '  "id": "first",',
    '  "say": "Over\nlines"', '} -->', '', '### A detail', '', '<!-- tour-step {"id": "detail", "say": "Deeper"} -->', '',
    '## 1. First', '', '<!-- tour-step {"id": "again", "say": "Twice"} -->'], Tour, Err));
  try
    AssertEquals(4, Length(Tour.Steps));
    AssertEquals('Mini', Tour.Title);
    AssertEquals('tutorials/mini.md', Tour.Tutorial);
    AssertEquals('under the title, none', '', Tour.Steps[0].Section);
    AssertEquals('first', Tour.Steps[1].Id);
    AssertEquals('1-first', Tour.Steps[1].Section);
    AssertEquals('Over' + #10 + 'lines', Tour.Steps[1].Say);
    AssertEquals('a-detail', Tour.Steps[2].Section);
    AssertEquals('a heading repeated', '1-first_1', Tour.Steps[3].Section);
    AssertEquals('mini 1-first a-detail 1-first_1', string.Join(' ', PageAnchors('---' + LineEnding + 'title: x' + LineEnding +
      '---' + LineEnding + '# Mini' + LineEnding + '## 1. First' + LineEnding + '```' + LineEnding + '## Code' + LineEnding + '```' +
      LineEnding + '### A detail' + LineEnding + '## 1. First')));
  finally
    FreeAndNil(Tour);
  end;
end;

procedure TTestDocs.TestTourPageRefusals;

  procedure Refused(const Why: string; const Lines: array of string; const Message: string);
  var
    Tour: TTour;
    Err: string;
  begin
    try
      AssertFalse(Why, PageTour(Lines, Tour, Err));
      AssertEquals(Why, Message, Err);
    finally
      FreeAndNil(Tour);
    end;
  end;

const
  STEP = '<!-- tour-step {"id": "a", "say": "Hello"} -->';
begin
  Refused('no tour', ['## Heading', '', 'Text'], rsTourPageNoTour);
  Refused('a step first', [STEP, TOUR_LINE], Format(rsTourPageLine, [1, rsTourPageStepFirst]));
  Refused('two tours', [TOUR_LINE, STEP, TOUR_LINE], Format(rsTourPageLine, [3, rsTourPageSecondTour]));
  Refused('--', [TOUR_LINE, '<!-- tour-step {"id": "a", "say": "a -- b"} -->'], Format(rsTourPageLine, [2, rsTourPageDashes]));
  Refused('not closed', [TOUR_LINE, '<!-- tour-step {"id": "a",', '"say": "Hello"}'], Format(rsTourPageLine, [2, rsTourPageUnclosed]));
  Refused('text after it', [TOUR_LINE, '<!-- tour-step {"id": "a",', '"say": "Hello"} --> more'],
    Format(rsTourPageLine, [3, rsTourPageAfterClose]));
  Refused('a section by hand', [TOUR_LINE, '<!-- tour-step {"id": "a", "say": "Hello", "section": "x"} -->'],
    Format(rsTourPageLine, [2, rsTourPageSection]));
  Refused('the page gives the tutorial', ['<!-- tour {"title": "Mini", "units": "mm", "tutorial": "x.md"} -->', STEP],
    Format(rsTourPageLine, [1, Format(rsTourPageMember, ['tutorial'])]));
  Refused('a step that does not load', [TOUR_LINE, '<!-- tour-step {"id": "a"} -->'], Format(rsTourStepBad, [1, 'say']));
  Refused('a tool that does not exist', [TOUR_LINE, '<!-- tour-step {"id": "a", "say": "Hi", "point": {"tool": "nothing"}} -->'],
    Format(rsTourUnknownTool, ['a', 'nothing']));
  // A comment the generator would not read is refused, not dropped
  Refused('an indented step', [TOUR_LINE, '1. Click', '   ' + STEP], Format(rsTourPageLine, [3, rsTourPageNotAtStart]));
  Refused('no space after <!--', [TOUR_LINE, '<!--tour-step {"id": "a", "say": "Hello"} -->'],
    Format(rsTourPageLine, [2, rsTourPageNotAtStart]));
  Refused('after text', [TOUR_LINE, 'Text ' + STEP], Format(rsTourPageLine, [2, rsTourPageNotAtStart]));
  Refused('an indented tour', ['  ' + TOUR_LINE, STEP], Format(rsTourPageLine, [1, rsTourPageNotAtStart]));
end;

// The tour comment names a measurement file under docs/, which the tour
// carries, so the apps read no file for it
procedure TTestDocs.TestTourPageMeasurements;
var
  Tour: TTour;
  Err, Path: string;
begin
  AssertTrue(Err, PageTour(['<!-- tour {"title": "Mini", "units": "mm", "measurements": "examples/skirt-block/skirt.slm"} -->',
    '<!-- tour-step {"id": "a", "say": "Hello"} -->'], Tour, Err));
  try
    AssertEquals('skirt.slm', Tour.MeasurementFile);
    AssertTrue('the file''s set', Pos('"skirt_length"', Tour.MeasurementText) > 0);
  finally
    FreeAndNil(Tour);
  end;
  for Path in TStringArray.Create('../examples/skirt-block/skirt.slm', 'examples/skirt-block/skirt.md', '/etc/x.slm') do
  begin
    AssertFalse(Path, PageTour(['<!-- tour {"title": "Mini", "units": "mm", "measurements": "' + Path + '"} -->',
      '<!-- tour-step {"id": "a", "say": "Hello"} -->'], Tour, Err));
    FreeAndNil(Tour);
  end;
end;

// The tour comment names a pattern file under docs/ in the same way
procedure TTestDocs.TestTourPagePattern;
var
  Tour: TTour;
  Err, Path: string;
begin
  AssertTrue(Err, PageTour(['<!-- tour {"title": "Mini", "units": "cm", "pattern": "examples/bodice-block/bodice-block.sloper"} -->',
    '<!-- tour-step {"id": "a", "say": "Hello"} -->'], Tour, Err));
  try
    AssertTrue('the file''s pattern', Pos('"scye_depth"', Tour.PatternText) > 0);
  finally
    FreeAndNil(Tour);
  end;
  for Path in TStringArray.Create('../examples/bodice-block/bodice-block.sloper', 'examples/bodice-block/bodice.slm', '/etc/x.sloper') do
  begin
    AssertFalse(Path, PageTour(['<!-- tour {"title": "Mini", "units": "cm", "pattern": "' + Path + '"} -->',
      '<!-- tour-step {"id": "a", "say": "Hello"} -->'], Tour, Err));
    AssertTrue(Err, Pos(rsTourPagePattern, Err) > 0);
    FreeAndNil(Tour);
  end;
end;

// Every picture a bundled tour names is made: opensloper-make.sh docs
// --pictures makes them. A stale one cannot be told
procedure TTestDocs.TestTourPicturesExist;
var
  Name, Text, Err: string;
  Tour: TTour;
  Step: TTourStep;
begin
  for Name in BUNDLED_TOURS do
  begin
    AssertTrue(Err, ReadTextFile(ConcatPaths([ExtractFileDir(DocsFolder), 'data', 'tours', Name + TOUR_EXTENSION]), Text, Err));
    Tour := TTour.Create;
    try
      AssertTrue(Err, Tour.LoadFromText(Text, Err));
      for Step in Tour.Steps do
        if Step.Picture.Image <> '' then
          AssertTrue(Name + ', ' + Step.Id + ': ' + Step.Picture.Image + ' is not made: run ./opensloper-make.sh docs --pictures',
            FileExists(ConcatPaths([DocsFolder, TOUR_PAGE_FOLDER, 'images', Step.Picture.Image])));
    finally
      FreeAndNil(Tour);
    end;
  end;
end;

// Each step's section is a heading of its tutorial page, and each other page
// it offers is in the guide, with the heading named, so a renamed heading
// fails here rather than leave a link that goes to the page's top
procedure TTestDocs.TestTourLinksExist;
var
  Name, Text, Err: string;
  Tour: TTour;
  Step: TTourStep;
  Link: TTourLink;

  function Anchors(const Path: string): TStringArray;
  var
    Page: string;
  begin
    AssertTrue(Name + ', ' + Step.Id + ': ' + Path + ' is in the guide',
      ReadTextFile(ConcatPaths([DocsFolder, StringReplace(Path, '/', PathDelim, [rfReplaceAll])]), Page, Err));
    Result := PageAnchors(Page);
  end;

begin
  for Name in BUNDLED_TOURS do
  begin
    AssertTrue(Err, ReadTextFile(ConcatPaths([ExtractFileDir(DocsFolder), 'data', 'tours', Name + TOUR_EXTENSION]), Text, Err));
    Tour := TTour.Create;
    try
      AssertTrue(Err, Tour.LoadFromText(Text, Err));
      for Step in Tour.Steps do
      begin
        if Step.Section <> '' then
          AssertTrue(Name + ', ' + Step.Id + ': #' + Step.Section, AnsiMatchStr(Step.Section, Anchors(Tour.Tutorial)));
        for Link in Step.More do
          if Link.Anchor = '' then
            Anchors(Link.Page)
          else
            AssertTrue(Name + ', ' + Step.Id + ': ' + Link.Page + ' has a heading #' + Link.Anchor,
              AnsiMatchStr(Link.Anchor, Anchors(Link.Page)));
      end;
    finally
      FreeAndNil(Tour);
    end;
  end;
end;

initialization
  RegisterTest(TTestDocs);

end.
