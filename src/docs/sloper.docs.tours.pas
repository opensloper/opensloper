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

// A bundled tour from its tutorial page, which holds it in HTML comments:
// <!-- tour {...} --> once, with the tour's title, description and units,
// then <!-- tour-step {...} --> where each step's prose begins. The tour file
// data/tours/NAME.tour.json is written from the page by opensloper-cli doc,
// and each step gets the anchor of the heading it sits under (Tours in the
// design).
unit Sloper.Docs.Tours;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

const
  // Where a page that holds a tour is, under docs/
  TOUR_PAGE_FOLDER = 'tutorials';

// The tour file's text from the tutorial page's text. Tutorial is the page's
// path under docs/, as tutorials/tote-bag.md, and DocsDir the docs folder,
// from which the tour comment's pattern and measurement files are read.
// False, with the reason and the page's line, when the comments are not a tour that loads
// and checks
function TourFromPage(const Page, Tutorial, DocsDir: string; out TourText, ErrorMessage: string): boolean;
// The anchor the site gives a heading's text: Python-Markdown's toc slug, in
// lower case, with punctuation dropped and spaces made -. Letters beyond
// ASCII are dropped, where the site keeps an accented letter's base letter
function HeadingAnchor(const Heading: string): string;
// The anchors of a page's headings, as the site gives them
function PageAnchors(const Page: string): TStringArray;

resourcestring
  rsTourPageLine = 'Line %d: %s';
  rsTourPageNoTour = 'The page has no <!-- tour {...} --> comment';
  rsTourPageSecondTour = 'The page has a second tour comment';
  rsTourPageStepFirst = 'A step comes before the tour comment';
  rsTourPageUnclosed = 'The comment is not closed with -->';
  rsTourPageDashes = 'A tour comment cannot hold --';
  rsTourPageAfterClose = 'Nothing may follow --> on its line';
  rsTourPageMember = 'The tour comment cannot hold "%s": it gives only title, description, units, pattern and measurements';
  rsTourPageMeasurements = 'The tour comment''s measurements is a measurement file under docs/, as ' +
    'examples/skirt-block/skirt.slm';
  rsTourPagePattern = 'The tour comment''s pattern is a pattern file under docs/, as ' +
    'examples/bodice-block/bodice-block.sloper';
  rsTourPageSection = 'A step''s section is written from the page''s headings, never by hand';
  rsTourPageNotAtStart = 'A tour comment starts its line, as <!-- tour-step {: indented or after text, it would not be read';

implementation

uses
  StrUtils, fpjson, Sloper.Core.JSON, Sloper.Core.Version, Sloper.Core.Tour, Sloper.Editor.Tour, Sloper.API.TourCaller;

const
  COMMENT_OPEN = '<!--';
  COMMENT_CLOSE = '-->';
  TOUR_KEYWORD = 'tour';
  STEP_KEYWORD = 'tour-step';
  // The members the tour comment gives; the rest are the page's
  TOUR_COMMENT_MEMBERS: array[0..4] of string = ('title', 'description', 'units', 'pattern', 'measurements');
  PATTERN_MEMBER = 'pattern';
  MEASUREMENTS_MEMBER = 'measurements';

function HeadingAnchor(const Heading: string): string;
var
  Kept: string;
  Character: char;
  Separating: boolean;
begin
  Kept := '';
  for Character in Heading do
    if Character in ['a'..'z', 'A'..'Z', '0'..'9', '_', '-', ' ', #9] then
      Kept := Kept + LowerCase(Character);
  Result := '';
  Separating := False;
  for Character in Trim(Kept) do
    if Character in ['-', ' ', #9] then
      Separating := True
    else
    begin
      if Separating then
        Result := Result + '-';
      Separating := False;
      Result := Result + Character;
    end;
  if Separating then
    Result := Result + '-';
end;

// Python-Markdown's unique ids: a second heading with the same anchor gets _1,
// a third _2
function UniqueAnchor(const Anchor: string; const Used: TStringArray): string;
var
  Count: integer;

  function IsUsed(const Candidate: string): boolean;
  var
    Name: string;
  begin
    for Name in Used do
      if Name = Candidate then
        Exit(True);
    Result := False;
  end;

begin
  Result := Anchor;
  Count := 0;
  while (Result = '') or IsUsed(Result) do
  begin
    Inc(Count);
    Result := Anchor + '_' + IntToStr(Count);
  end;
end;

// The text of an ATX heading line (## 2. The body), with its level; False for
// any other line
function ReadHeading(const Line: string; out Level: integer; out Text: string): boolean;
begin
  Level := 0;
  while (Level < Length(Line)) and (Line[Level + 1] = '#') do
    Inc(Level);
  if (Level = 0) or (Level > 6) or ((Length(Line) > Level) and not (Line[Level + 1] in [' ', #9])) then
    Exit(False);
  Text := Trim(Copy(Line, Level + 1, MaxInt));
  // A closing run of # goes, as the site drops it
  while Text.EndsWith('#') do
    SetLength(Text, Length(Text) - 1);
  Text := Trim(Text);
  Result := True;
end;

// The page's lines, with those of its front matter and fenced code blocks
// made empty, as they hold neither headings nor tour comments
function PageLines(const Page: string): TStringArray;
var
  Index: integer;
  Fence: string;
begin
  Result := StringReplace(Page, #13, '', [rfReplaceAll]).Split([#10]);
  Index := 0;
  // The front matter, between lines of ---
  if (Length(Result) > 0) and (Result[0] = '---') then
  begin
    Result[0] := '';
    Index := 1;
    while (Index < Length(Result)) and (Result[Index] <> '---') do
    begin
      Result[Index] := '';
      Inc(Index);
    end;
    if Index < Length(Result) then
      Result[Index] := '';
    Inc(Index);
  end;
  Fence := '';
  while Index < Length(Result) do
  begin
    if Fence <> '' then
    begin
      if TrimLeft(Result[Index]).StartsWith(Fence) then
        Fence := '';
      Result[Index] := '';
    end
    else if TrimLeft(Result[Index]).StartsWith('```') or TrimLeft(Result[Index]).StartsWith('~~~') then
    begin
      Fence := Copy(TrimLeft(Result[Index]), 1, 3);
      Result[Index] := '';
    end;
    Inc(Index);
  end;
end;

function PageAnchors(const Page: string): TStringArray;
var
  Line, Text: string;
  Level: integer;
begin
  Result := nil;
  for Line in PageLines(Page) do
    if ReadHeading(Line, Level, Text) then
      Insert(UniqueAnchor(HeadingAnchor(Text), Result), Result, Length(Result));
end;

// Whether Line opens a comment with the keyword, as <!-- tour-step {
function OpensComment(const Line, Keyword: string; out Rest: string): boolean;
var
  Start: string;
begin
  Start := COMMENT_OPEN + ' ' + Keyword;
  Result := Line.StartsWith(Start) and ((Length(Line) = Length(Start)) or (Line[Length(Start) + 1] in [' ', #9]));
  if Result then
    Rest := Copy(Line, Length(Start) + 1, MaxInt)
  else
    Rest := '';
end;

// Whether Line holds a tour comment that OpensComment does not read: one
// indented, after text, or with no space after <!--. Refused, so a step is
// never dropped without a word
function IsMisplacedComment(const Line: string): boolean;
var
  Start: integer;
  Rest: string;
begin
  Start := Pos(COMMENT_OPEN, Line);
  while Start > 0 do
  begin
    Rest := TrimLeft(Copy(Line, Start + Length(COMMENT_OPEN), MaxInt));
    if Rest.StartsWith(TOUR_KEYWORD) and ((Length(Rest) = Length(TOUR_KEYWORD)) or
      (Rest[Length(TOUR_KEYWORD) + 1] in [' ', #9, '{', '-'])) then
      Exit(True);
    Start := PosEx(COMMENT_OPEN, Line, Start + 1);
  end;
  Result := False;
end;

// Whether Path is a file under docs/ of the type Extension: relative, with /
// between folders, letters, digits, - and _ only
function IsDocsFilePath(const Path, Extension: string): boolean;
begin
  Result := Path.EndsWith(Extension) and IsTourTutorialPath(Copy(Path, 1, Length(Path) - Length(Extension)) + '.md');
end;

// The object in the file under DocsDir that Item names. BadPath is the
// message when it does not name a file of the type Extension
function ReadDocsFile(Item: TJSONData; const DocsDir, Extension, BadPath: string; out Contents: TJSONObject;
  out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Contents := nil;
  ErrorMessage := BadPath;
  Result := (Item.JSONType = jtString) and IsDocsFilePath(Item.AsString, Extension) and
    ReadTextFile(ConcatPaths([DocsDir, StringReplace(Item.AsString, '/', PathDelim, [rfReplaceAll])]), Text, ErrorMessage) and
    ParseJSONObject(Text, Contents, ErrorMessage);
  if Result then
    ErrorMessage := '';
end;

// The tour file's measurements from the comment's: the file's name and its
// set, read from under DocsDir. The tour's loader checks the set
function ReadMeasurements(Item: TJSONData; const DocsDir: string; out Measurements: TJSONObject;
  out ErrorMessage: string): boolean;
var
  Path: string;
  SetObj: TJSONObject;
begin
  Measurements := nil;
  if not ReadDocsFile(Item, DocsDir, MEASUREMENT_FILE_EXT, rsTourPageMeasurements, SetObj, ErrorMessage) then
    Exit(False);
  Path := Item.AsString;
  Measurements := TJSONObject.Create(['file', Copy(Path, RPos('/', Path) + 1, MaxInt), 'set', SetObj]);
  Result := True;
end;

function TourFromPage(const Page, Tutorial, DocsDir: string; out TourText, ErrorMessage: string): boolean;
var
  Lines, Anchors: TStringArray;
  Root, Comment, Pattern, Measurements: TJSONObject;
  Steps: TJSONArray;
  Tour: TTour;
  Caller: TApiTourCaller;
  LineIndex, StartLine, Level, Member, Ending: integer;
  Line, Rest, Body, HeadingText, Section, Err: string;
  IsStep: boolean;

  function Fail(Number: integer; const Message: string): boolean;
  begin
    ErrorMessage := Format(rsTourPageLine, [Number, Message]);
    Result := False;
  end;

begin
  TourText := '';
  ErrorMessage := '';
  Lines := PageLines(Page);
  Anchors := nil;
  Section := '';
  Root := nil;
  Steps := TJSONArray.Create;
  try
    LineIndex := 0;
    while LineIndex < Length(Lines) do
    begin
      Line := Lines[LineIndex];
      Inc(LineIndex);
      if ReadHeading(Line, Level, HeadingText) then
      begin
        HeadingText := UniqueAnchor(HeadingAnchor(HeadingText), Anchors);
        Insert(HeadingText, Anchors, Length(Anchors));
        // The page's title is its top: a step under it has no section
        if Level > 1 then
          Section := HeadingText;
        Continue;
      end;
      IsStep := OpensComment(Line, STEP_KEYWORD, Rest);
      if not IsStep and not OpensComment(Line, TOUR_KEYWORD, Rest) then
      begin
        if IsMisplacedComment(Line) then
          Exit(Fail(LineIndex, rsTourPageNotAtStart));
        Continue;
      end;
      // The comment's text, to its -->, which ends a line
      StartLine := LineIndex;
      Body := Rest;
      while (Pos(COMMENT_CLOSE, Body) = 0) and (LineIndex < Length(Lines)) do
      begin
        Body := Body + #10 + Lines[LineIndex];
        Inc(LineIndex);
      end;
      Ending := Pos(COMMENT_CLOSE, Body);
      if Ending = 0 then
        Exit(Fail(StartLine, rsTourPageUnclosed));
      if Trim(Copy(Body, Ending + Length(COMMENT_CLOSE), MaxInt)) <> '' then
        Exit(Fail(LineIndex, rsTourPageAfterClose));
      Body := Copy(Body, 1, Ending - 1);
      if Pos('--', Body) > 0 then
        Exit(Fail(StartLine, rsTourPageDashes));
      if not ParseJSONObject(Body, Comment, Err) then
        Exit(Fail(StartLine, Err));
      if IsStep then
      begin
        if not Assigned(Root) then
        begin
          FreeAndNil(Comment);
          Exit(Fail(StartLine, rsTourPageStepFirst));
        end;
        if Assigned(Comment.Find('section')) then
        begin
          FreeAndNil(Comment);
          Exit(Fail(StartLine, rsTourPageSection));
        end;
        if Section <> '' then
          Comment.Add('section', Section);
        Steps.Add(Comment);
        Continue;
      end;
      if Assigned(Root) then
      begin
        FreeAndNil(Comment);
        Exit(Fail(StartLine, rsTourPageSecondTour));
      end;
      Root := TJSONObject.Create(['format', TOUR_FORMAT, 'version', TOUR_VERSION]);
      try
        for Member := 0 to Comment.Count - 1 do
        begin
          if not AnsiMatchStr(Comment.Names[Member], TOUR_COMMENT_MEMBERS) then
            Exit(Fail(StartLine, Format(rsTourPageMember, [Comment.Names[Member]])));
          if Comment.Names[Member] = PATTERN_MEMBER then
          begin
            if not ReadDocsFile(Comment.Items[Member], DocsDir, PATTERN_FILE_EXT, rsTourPagePattern, Pattern, Err) then
              Exit(Fail(StartLine, Err));
            Root.Add(PATTERN_MEMBER, Pattern);
          end
          else if Comment.Names[Member] = MEASUREMENTS_MEMBER then
          begin
            if not ReadMeasurements(Comment.Items[Member], DocsDir, Measurements, Err) then
              Exit(Fail(StartLine, Err));
            Root.Add(MEASUREMENTS_MEMBER, Measurements);
          end
          else
            Root.Add(Comment.Names[Member], Comment.Items[Member].Clone);
        end;
      finally
        FreeAndNil(Comment);
      end;
    end;
    if not Assigned(Root) then
    begin
      ErrorMessage := rsTourPageNoTour;
      Exit(False);
    end;
    Root.Add('tutorial', Tutorial);
    Root.Add('steps', Steps);
    Steps := nil;
    // Checked as a bundled tour is when the apps offer it
    Tour := TTour.Create;
    Caller := TApiTourCaller.Create;
    try
      Result := Tour.LoadFromText(JSONToText(Root), ErrorMessage) and CheckTourNames(Tour, Caller, ErrorMessage);
      if Result then
        TourText := StringReplace(Tour.SaveToText, LineEnding, #10, [rfReplaceAll]);
    finally
      FreeAndNil(Caller);
      FreeAndNil(Tour);
    end;
  finally
    FreeAndNil(Steps);
    FreeAndNil(Root);
  end;
end;

end.
