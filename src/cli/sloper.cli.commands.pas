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

// The commands of opensloper-cli, run on arguments given as a list and
// writing to the text files given, so tests can run them without the
// program. serve keeps to standard input and output, and --help prints to
// standard output (ConsoleTools). Exit codes are as for the program.
unit Sloper.CLI.Commands;

{$mode ObjFPC}{$H+}

interface

// Runs one command line, Args without the program's name; returns the exit code
function RunCli(const Args: array of string; var AOut, AErr: Text): integer;

const
  DRAFT_FORMAT_SVG = 'svg';
  DRAFT_FORMAT_PNG = 'png';

resourcestring
  rsUnknownTopic = 'There is no documentation topic "%s"; use one of: %s';
  rsUpToUnknown = 'There is no object named "%s" in the pattern';
  rsUpToRefused = 'Could not leave out %s: %s';
  rsPacked = 'Packed %d copies in %s';
  rsPackedPages = 'Packed %d copies on %d pages in %s';
  rsPackLeftOut = 'Warning: %d pieces did not fit on the sheet, so they were set below it';
  rsMeasurementsUsage = 'Use: measurements list FILE, measurements set FILE KEY VALUE or measurements missing FILE PATTERN';
  rsMeasurementBadNumber = 'The value must be a number of millimetres, such as 820 or 41.5';
  rsMeasurementAdded = '@%s added at %s mm in %s';
  rsMeasurementChanged = '@%s %s -> %s mm in %s';
  rsMeasurementFilled = '@%s set to %s mm in %s';
  rsImportOverItself = 'The new pattern cannot take the place of %s: give another file with --output';
  rsImportExists = '%s is there already. To replace it, name it with --output';
  rsImportSetExists = 'The measurements are those of %s, which was there already';
  rsImportSetUnread = 'Warning: the pattern''s measurement file was not used. %s: %s';
  rsImportNoSet = 'Without its measurements: give them with -m, so that the drawing can be checked';
  rsNothingMissing = '%s has everything %s needs';
  rsMissingCount = '%s lacks %d of what %s needs:';
  rsMissingKey = '  @%s is not in the file';
  rsMissingSizes = '  @%s has no value for size %s';
  rsNeedPattern = 'The %s command needs a pattern file.';
  rsNeedFile = 'The %s command needs a file.';
  rsLoadFailed = '%s: %s';
  rsFileNotFound = 'File not found: %s';
  rsCheckWith = '%s with %s';
  rsCheckNoSet = '%s with no measurement set';
  rsCheckClean = '%s: no problems (%d objects)';
  rsCheckProblems = '%s: problems found: %d';
  rsCheckBlocked = 'Blocked by these problems: %d more';
  rsValidateValid = '%s: valid';
  rsValidateInvalid = '%s: not valid: %s';
  rsDrapeNeedsDrape = 'The drape command needs a drape file (%s). Make one with opensloper-drape.';
  rsDrapeSpacing = 'The spacing must be a number of millimetres from %s to %s, such as 10';
  rsDrapeFrames = 'The frames must be a whole number from %d to %d, such as 120';
  rsDrapeHowToRun = 'To drape it, run: blender --background --python "%s"';
  rsDrapeFitSpacing = 'With --fit or --fit-view and no --run, the spacing is the last export''s: leave out --spacing';
  rsDrapeFitJSONRun = '--json goes with --fit only without --run, as Blender''s progress is printed too';
  rsDrapeSewingFrames = 'The sewing frames must be a whole number from %d to %d, such as 40';
  rsDrapeFitFromResult = 'With --fit or --fit-view and no --run, nothing is exported: leave out --from-result and --sewing-frames';
  rsDrapeWithoutBody = '--without-body goes with --fit-view';
  rsDrapeRestarted = 'Each piece starts where the last drape left it';
  rsDrapeNoBlender = 'Blender was not found. Install Blender %s, or give its program with --blender';
  rsDrapeBlenderFailed = 'Blender stopped with code %d:';
  rsDrapeRunning = 'Running %s';
  rsExportNeedsLayout = 'The export command needs a layout file (%s). Make one with the layout command.';
  rsWroteFile = 'Wrote %s';
  rsDraftFormat = 'export-draft writes svg or png, not "%s"';
  rsDraftWidth = 'The width must be a whole number of pixels, such as 1600';
  rsWarning = 'Warning: %s';
  // Material, size, what is needed, pieces
  rsMaterialsEntry = '%s%s: %s (%d pieces)';
  rsMaterialsNone = 'No pieces';
  rsSizesNeedTable = '%s has no size table to take sizes from';
  rsConnectionUsing = 'Using %s';
  rsConnectionTrustFile = 'Trusting the certificates in %s';
  rsConnectionTrustSystem = 'Trusting the system''s certificates';
  rsConnectionAnswered = 'Connected to %s: its certificate is trusted, and it answered with HTTP %d';
  rsConnectionFailed = 'Could not connect to %s: %s';

implementation

uses
  SysUtils, StrUtils, fpjson, ConsoleTools, Sloper.CLI.Arguments, Sloper.Docs.Reference, Sloper.Docs.Tours, Sloper.Core.Version, Sloper.Core.JSON,
  Sloper.Core.Measurements, Sloper.Core.Units, Sloper.Core.Evaluator, Sloper.Core.Draft, Sloper.Core.Pattern, Sloper.Core.PatternFile, Sloper.Core.Transform,
  Sloper.Core.Names, Sloper.Core.PatternCheck, Sloper.Core.Settings, Sloper.Output.DraftSVG, Sloper.Output.DraftPNG,
  Sloper.Output.Layout, Sloper.Core.PatternSources,
  Sloper.Output.LayoutExport, Sloper.Output.Packing, Sloper.Core.Mesher, Sloper.Core.DrapeFile, Sloper.Output.DrapeExport,
  Sloper.Output.BlenderRun, Sloper.Core.AppPaths,
  Sloper.Output.MaterialNeeded, Sloper.API.MCP, Sloper.API.Connection,
  Sloper.Assistant.Http, Sloper.Net.Https, Sloper.Core.FitView, Sloper.API.Validate, Sloper.Core.Catalogue,
  Sloper.Core.SeamlyFormat, Sloper.Core.SeamlyPattern, Sloper.Core.FileLimits;

var
  // Where the command being run writes, set by RunCli
  CliOut, CliErr: ^Text;

// False, with a message, when FileName does not exist; the load messages
// would otherwise name it several times
function CheckFileExists(const FileName: string): boolean;
begin
  Result := FileExists(FileName);
  if not Result then
    WriteLn(CliErr^, Format(rsFileNotFound, [FileName]));
end;

// Reads the measurement file given, or else the one the pattern names, into
// Measurements for the pattern. With neither, MeasurementPath is ''.
function UseMeasurements(Pattern: TPattern; Measurements: TMeasurementSet; const PatternFile, MeasurementOption, SizeOption: string;
  out MeasurementPath: string): boolean;
var
  Err: string;
begin
  Result := False;
  MeasurementPath := MeasurementOption;
  if MeasurementPath = '' then
    MeasurementPath := MeasurementFilePath(Pattern, PatternFile);
  if MeasurementPath = '' then
    Exit(True);
  if not CheckFileExists(MeasurementPath) then
    Exit;
  if not Measurements.LoadFromFile(MeasurementPath, Err) then
  begin
    WriteLn(CliErr^, Format(rsLoadFailed, [MeasurementPath, Err]));
    Exit;
  end;
  if (SizeOption <> '') and not Measurements.SelectSize(SizeOption) then
  begin
    WriteLn(CliErr^, Format(rsMeasurementUnknownSize, [SizeOption]));
    Exit;
  end;
  Pattern.Measurements := Measurements;
  Result := True;
end;

// Loads and evaluates the pattern, then prints its problems, or its report
// as JSON. Returns the exit code.
function RunCheck(const PatternFile, MeasurementOption, SizeOption: string; AsJSON: boolean): integer;
var
  Pattern: TPattern;
  Measurements: TMeasurementSet;
  MeasurementPath, Err, Title, Problem: string;
  Problems: TStringArray;
  BlockedCount: integer;
  Report: TJSONObject;
begin
  Measurements := nil;
  Pattern := nil;
  try
    Measurements := TMeasurementSet.Create;
    Pattern := TPattern.Create;
    if not CheckFileExists(PatternFile) then
      Exit(EXIT_FAILURE);
    if not LoadPatternFromFile(Pattern, PatternFile, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [PatternFile, Err]));
      Exit(EXIT_FAILURE);
    end;
    if not UseMeasurements(Pattern, Measurements, PatternFile, MeasurementOption, SizeOption, MeasurementPath) then
      Exit(EXIT_FAILURE);
    if MeasurementPath <> '' then
    begin
      Title := Format(rsCheckWith, [ExtractFileName(PatternFile), ExtractFileName(MeasurementPath)]);
    end
    else
      Title := Format(rsCheckNoSet, [ExtractFileName(PatternFile)]);

    Pattern.Evaluate;
    Problems := PatternProblems(Pattern, BlockedCount);
    if not AsJSON and (Length(Pattern.Renamed) > 0) then
      WriteLn(CliOut^, RenamedMessage(Pattern.Renamed));
    if AsJSON then
    begin
      Report := PatternReport(Pattern, ExtractFileName(PatternFile), ExtractFileName(MeasurementPath));
      try
        Write(CliOut^, JSONToText(Report));
      finally
        FreeAndNil(Report);
      end;
    end
    else if Length(Problems) = 0 then
      WriteLn(CliOut^, Format(rsCheckClean, [Title, Pattern.ObjectCount]))
    else
    begin
      WriteLn(CliOut^, Format(rsCheckProblems, [Title, Length(Problems)]));
      for Problem in Problems do
        WriteLn(CliOut^, '  ', Problem);
      if BlockedCount > 0 then
        WriteLn(CliOut^, '  ', Format(rsCheckBlocked, [BlockedCount]));
    end;
    if (Length(Problems) > 0) or (BlockedCount > 0) then
      Result := EXIT_PROBLEMS
    else
      Result := 0;
  finally
    // The pattern reads the measurement set, so it goes first
    FreeAndNil(Pattern);
    FreeAndNil(Measurements);
  end;
end;

// Checks one file on its own, with no other file and no evaluation. Returns
// the exit code: a file that is not valid has problems.
function RunValidate(const FileName: string; AsJSON: boolean): integer;
var
  Text, FormatName, Err: string;
  Valid: boolean;
  Report: TJSONObject;
begin
  if not CheckFileExists(FileName) then
    Exit(EXIT_FAILURE);
  if not ReadTextFile(FileName, Text, Err) then
  begin
    WriteLn(CliErr^, Format(rsLoadFailed, [FileName, Err]));
    Exit(EXIT_FAILURE);
  end;
  Valid := FileFormatOf(FileName, Text, FormatName, Err) and ValidText(FormatName, Text, Err);
  if AsJSON then
  begin
    Report := TJSONObject.Create(['valid', Valid]);
    try
      if not Valid then
        Report.Add('problems', TJSONArray.Create([Err]));
      Write(CliOut^, JSONToText(Report));
    finally
      FreeAndNil(Report);
    end;
  end
  else if Valid then
    WriteLn(CliOut^, Format(rsValidateValid, [ExtractFileName(FileName)]))
  else
    WriteLn(CliOut^, Format(rsValidateInvalid, [ExtractFileName(FileName), Err]));
  if Valid then
    Result := 0
  else
    Result := EXIT_PROBLEMS;
end;

// Starts a layout beside the pattern, with every piece placed in rows
// The drafting canvas as SVG
// Deletes every object after the one named, newest first, so the pattern is
// as it was when that object was added: a file lists objects after what they use.
// A transform's copies are made with it, so they go or stay with it.
function KeepUpTo(Pattern: TPattern; const ObjectName: string): boolean;
var
  Target: TEvalNode;
  Last: TEvalNode;
  Index: integer;
  Listed: boolean;
  TransformKey: string;
begin
  // A repeat's points are made when it is evaluated, and stand for the repeat
  Pattern.Evaluate;
  Target := Pattern.FindObject(ObjectName);
  if Target is TRepeatPoint then
    Target := TRepeatPoint(Target).Source;
  Listed := False;
  for Index := 0 to Pattern.ObjectCount - 1 do
    Listed := Listed or (Pattern.Objects[Index] = Target);
  if not Listed then
  begin
    WriteLn(CliErr^, Format(rsUpToUnknown, [ObjectName]));
    Exit(False);
  end;
  while Pattern.Objects[Pattern.ObjectCount - 1] <> Target do
  begin
    Last := Pattern.Objects[Pattern.ObjectCount - 1];
    TransformKey := CopyTransformKey(Last);
    if TransformKey <> '' then
    begin
      // Up to the transform or one of its copies keeps them all
      if (TransformKey = Target.Key) or (TransformKey = CopyTransformKey(Target)) then
        Break;
      // Leaving the transform out takes its copies with it
      Last := Pattern.FindNode(TransformKey);
    end;
    if not Pattern.Delete(Last) then
    begin
      WriteLn(CliErr^, Format(rsUpToRefused, [Last.DisplayName, Pattern.LastError]));
      Exit(False);
    end;
  end;
  Result := True;
end;

function RunExportDraft(const PatternFile, MeasurementOption, SizeOption, OutputOption, UpTo, FormatOption, WidthOption: string;
  WithLabels: boolean): integer;
var
  Pattern: TPattern;
  Measurements: TMeasurementSet;
  Options: TDraftSVGOptions;
  MeasurementPath, Target, Err, Problem, DraftFormat: string;
  Content: rawbytestring;
  BlockedCount, Width: integer;
begin
  Measurements := nil;
  Pattern := nil;
  // The format given, else the output file's extension, else svg
  DraftFormat := LowerCase(FormatOption);
  if (DraftFormat = '') and (OutputOption <> '') then
    DraftFormat := LowerCase(Copy(ExtractFileExt(OutputOption), 2, MaxInt));
  if (DraftFormat <> DRAFT_FORMAT_PNG) then
  begin
    if (FormatOption <> '') and (DraftFormat <> DRAFT_FORMAT_SVG) then
    begin
      WriteLn(CliErr^, Format(rsDraftFormat, [FormatOption]));
      Exit(EXIT_FAILURE);
    end;
    DraftFormat := DRAFT_FORMAT_SVG;
  end;
  Width := PNG_DEFAULT_WIDTH;
  if (WidthOption <> '') and not TryStrToInt(WidthOption, Width) then
  begin
    WriteLn(CliErr^, rsDraftWidth);
    Exit(EXIT_FAILURE);
  end;
  try
    Measurements := TMeasurementSet.Create;
    Pattern := TPattern.Create;
    if not CheckFileExists(PatternFile) then
      Exit(EXIT_FAILURE);
    if not LoadPatternFromFile(Pattern, PatternFile, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [PatternFile, Err]));
      Exit(EXIT_FAILURE);
    end;
    if not UseMeasurements(Pattern, Measurements, PatternFile, MeasurementOption, SizeOption, MeasurementPath) then
      Exit(EXIT_FAILURE);
    if (UpTo <> '') and not KeepUpTo(Pattern, UpTo) then
      Exit(EXIT_FAILURE);
    Pattern.Evaluate;
    Options := DefaultDraftSVGOptions;
    Options.Labels := WithLabels;
    Options.PatternFileName := PatternFile;
    Target := OutputOption;
    if Target = '' then
      // ExtractFilePath keeps its separator, and is empty for a file in this folder
      Target := ChangeFileExt(PatternFile, '.' + DraftFormat);
    if DraftFormat = DRAFT_FORMAT_SVG then
      Content := DraftToSVG(Pattern, Options)
    else if not DraftToPNG(Pattern, Options, Width, Content, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_FAILURE);
    end;
    if not WriteTextFile(Target, Content, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_FAILURE);
    end;
    WriteLn(CliOut^, Format(rsWroteFile, [Target]));
    for Problem in PatternProblems(Pattern, BlockedCount) do
      WriteLn(CliErr^, Format(rsWarning, [Problem]));
    Result := 0;
  finally
    // The pattern reads the measurement set, so it goes first
    FreeAndNil(Pattern);
    FreeAndNil(Measurements);
  end;
end;

const
  // --sizes for every size of the table
  ALL_SIZES = 'all';

// Lays the source out at the sizes of --sizes, and says why it cannot
function ChooseNest(Layout: TLayout; Source: TPatternSource; const SizesOption: string): boolean;
var
  Table, Names, Chosen: TStringArray;
  Name: string;
  Index: integer;
begin
  Table := nil;
  if Assigned(Source.Measurements) then
    for Index := 0 to Source.Measurements.SizeCount - 1 do
      Insert(Source.Measurements.Sizes[Index], Table, Length(Table));
  if Length(Table) = 0 then
  begin
    WriteLn(CliErr^, Format(rsSizesNeedTable, [Source.PatternFile]));
    Exit(False);
  end;
  Names := Table;
  if not SameText(SizesOption, ALL_SIZES) then
    Names := SizesOption.Split([',']);
  for Index := 0 to High(Names) do
  begin
    Names[Index] := Trim(Names[Index]);
    if IndexText(Names[Index], Table) < 0 then
    begin
      WriteLn(CliErr^, Format(rsMeasurementUnknownSize, [Names[Index]]));
      Exit(False);
    end;
  end;
  Chosen := nil;
  for Name in Table do
    if IndexText(Name, Names) >= 0 then
      Insert(Name, Chosen, Length(Chosen));
  if (Source.Size <> '') and (IndexText(Source.Size, Chosen) < 0) then
  begin
    WriteLn(CliErr^, Format(rsPatternSourcesMainSize, [Source.Size, string.Join(', ', Chosen)]));
    Exit(False);
  end;
  if Length(Chosen) > 1 then
    Source.Sizes := Chosen
  else
    Source.Size := Chosen[0];
  Layout.LoadSources;
  Result := True;
end;

function RunLayout(const PatternFile, MeasurementOption, SizeOption, SizesOption, OutputOption: string): integer;
var
  Layout: TLayout;
  Source: TPatternSource;
  Target, Err, Measurements: string;
  Problem: TLayoutProblem;
begin
  // A layout of a file that is not there would load nothing
  if not CheckFileExists(PatternFile) or ((MeasurementOption <> '') and not CheckFileExists(MeasurementOption)) then
    Exit(EXIT_FAILURE);
  Target := OutputOption;
  if Target = '' then
    Target := ChangeFileExt(PatternFile, LAYOUT_EXTENSION);
  Layout := TLayout.Create;
  try
    Layout.FileName := Target;
    Layout.Name := ChangeFileExt(ExtractFileName(PatternFile), '');
    // Both typed relative to here, and stored relative to the layout
    Measurements := MeasurementOption;
    if Measurements <> '' then
      Measurements := Layout.StoredPath(Measurements);
    Source := Layout.AddSource(Layout.StoredPath(PatternFile), Measurements, SizeOption);
    Layout.LoadSources;
    if (SizesOption <> '') and not ChooseNest(Layout, Source, SizesOption) then
      Exit(EXIT_FAILURE);
    Layout.PlaceNewPieces;
    Layout.UseDefaultTitle;
    if not Layout.SaveToFile(Target, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_FAILURE);
    end;
    WriteLn(CliOut^, Format(rsWroteFile, [Target]));
    for Problem in Layout.Problems do
      WriteLn(CliErr^, Format(rsWarning, [Problem.Text]));
    Result := 0;
  finally
    FreeAndNil(Layout);
  end;
end;

// Lines under a title that says how many; nothing when there are none
procedure PrintLines(const Title: string; const Lines: TStringArray);
var
  Line: string;
begin
  if Length(Lines) = 0 then
    Exit;
  WriteLn(CliOut^, Format(Title, [Length(Lines)]));
  for Line in Lines do
    WriteLn(CliOut^, '  ', Line);
end;

// Reads the measurement file for an imported pattern into Measurements. One
// of Seamly2D's is saved as ours beside the new pattern, unless there is one
// there already, which is then used. SetPath is the file of ours.
function ImportMeasurements(const FileName, SizeOption, Target: string; Catalogue: TCatalogue; Measurements: TMeasurementSet;
  out SetPath, ErrorMessage: string): boolean;
var
  Report: TImportReport;
  MultiSize: boolean;
begin
  SetPath := FileName;
  if SeamlyFileKind(FileName, MultiSize) then
  begin
    SetPath := ConcatPaths([ExtractFileDir(ExpandFileName(Target)), ChangeFileExt(ExtractFileName(FileName), MEASUREMENT_FILE_EXT)]);
    if FileExists(SetPath) then
      WriteLn(CliOut^, Format(rsImportSetExists, [SetPath]))
    else
    begin
      if not ImportSeamlyFile(FileName, Catalogue, Measurements, Report, ErrorMessage) or not Measurements.SaveToFile(SetPath, ErrorMessage) then
        Exit(False);
      WriteLn(CliOut^, Format(rsWroteFile, [SetPath]));
      for ErrorMessage in Report.Corrected do
        WriteLn(CliOut^, '  ', ErrorMessage);
      for ErrorMessage in Report.Notes do
        WriteLn(CliOut^, '  ', ErrorMessage);
    end;
  end;
  Result := Measurements.LoadFromFile(SetPath, ErrorMessage);
  if Result and (SizeOption <> '') and not Measurements.SelectSize(SizeOption) then
  begin
    ErrorMessage := Format(rsMeasurementUnknownSize, [SizeOption]);
    Result := False;
  end;
end;

// Makes a pattern of ours from one of Seamly2D's, and prints what changed on
// the way. Returns the exit code.
function RunImport(const PatternFile, MeasurementOption, SizeOption, OutputOption: string): integer;
var
  Pattern: TPattern;
  Measurements: TMeasurementSet;
  Catalogue: TCatalogue;
  Report: TSeamlyPatternReport;
  Text, Target, SetFile, SetPath, Err: string;
begin
  if not CheckFileExists(PatternFile) or ((MeasurementOption <> '') and not CheckFileExists(MeasurementOption)) then
    Exit(EXIT_FAILURE);
  Result := EXIT_FAILURE;
  Target := OutputOption;
  if Target = '' then
    Target := ChangeFileExt(PatternFile, PATTERN_FILE_EXT);
  if SameFileName(ExpandFileName(Target), ExpandFileName(PatternFile)) then
  begin
    WriteLn(CliErr^, Format(rsImportOverItself, [PatternFile]));
    Exit;
  end;
  if (OutputOption = '') and FileExists(Target) then
  begin
    WriteLn(CliErr^, Format(rsImportExists, [Target]));
    Exit;
  end;
  if not ReadTextFileWithin(PatternFile, PATTERN_MAX_BYTES, rsLimitPattern, Text, Err) then
  begin
    WriteLn(CliErr^, Err);
    Exit;
  end;
  Pattern := nil;
  Measurements := nil;
  Catalogue := TCatalogue.Create;
  try
    Measurements := TMeasurementSet.Create;
    Pattern := TPattern.Create;
    if not Catalogue.LoadFromFile(TAppPaths.CatalogueFile, Err) or not ImportSeamlyPattern(Text, Catalogue, Pattern, Report, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [PatternFile, Err]));
      Exit;
    end;
    SetFile := MeasurementOption;
    if SetFile = '' then
      SetFile := MeasurementsBesidePattern(PatternFile, Report.MeasurementFile);
    if SetFile <> '' then
      if ImportMeasurements(SetFile, SizeOption, Target, Catalogue, Measurements, SetPath, Err) then
      begin
        // Again, as which crossing Seamly2D takes depends on the measurements
        Pattern.Measurements := Measurements;
        if not ImportSeamlyPattern(Text, Catalogue, Pattern, Report, Err) then
        begin
          WriteLn(CliErr^, Format(rsLoadFailed, [PatternFile, Err]));
          Exit;
        end;
        Pattern.MeasurementFile := StoredSourcePath(Target, SetPath);
      end
      else if MeasurementOption <> '' then
      begin
        WriteLn(CliErr^, Format(rsLoadFailed, [SetFile, Err]));
        Exit;
      end
      else
        WriteLn(CliErr^, Format(rsImportSetUnread, [SetFile, Err]));
    if not SavePatternToFile(Pattern, Target, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit;
    end;
    WriteLn(CliOut^, Format(rsWroteFile, [Target]));
    PrintLines(rsImportRenamed, Report.Renamed);
    PrintLines(rsImportLeftOut, Report.LeftOut);
    PrintLines(rsImportNotes, Report.Notes);
    PrintLines(rsImportProblems, Report.Problems);
    if Assigned(Pattern.Measurements) then
      PrintLines(rsImportMissing, Report.Missing)
    else if Length(Report.Missing) > 0 then
      WriteLn(CliOut^, rsImportNoSet);
    Result := EXIT_SUCCESS;
  finally
    // The pattern reads the measurement set, so it goes first
    FreeAndNil(Pattern);
    FreeAndNil(Measurements);
    FreeAndNil(Catalogue);
  end;
end;

function RunPack(const LayoutFile: string): integer;
var
  Layout: TLayout;
  Outcome: TPackResult;
  Err: string;
begin
  if not SameText(ExtractFileExt(LayoutFile), LAYOUT_EXTENSION) then
  begin
    WriteLn(CliErr^, Format(rsExportNeedsLayout, [LAYOUT_EXTENSION]));
    Exit(EXIT_FAILURE);
  end;
  if not CheckFileExists(LayoutFile) then
    Exit(EXIT_FAILURE);
  Layout := TLayout.Create;
  try
    if not Layout.LoadFromFile(LayoutFile, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [LayoutFile, Err]));
      Exit(EXIT_FAILURE);
    end;
    Layout.LoadSources;
    Outcome := PackLayout(Layout);
    if not Outcome.Done then
    begin
      WriteLn(CliErr^, Outcome.Reason);
      Exit(EXIT_PROBLEMS);
    end;
    if not Layout.SaveToFile(LayoutFile, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_FAILURE);
    end;
    if Layout.Output.Kind = okTiled then
      WriteLn(CliOut^, Format(rsPackedPages, [Outcome.Count, Outcome.Pages, LayoutFile]))
    else
      WriteLn(CliOut^, Format(rsPacked, [Outcome.Count, LayoutFile]));
    if Outcome.LeftOut > 0 then
      WriteLn(CliErr^, Format(rsPackLeftOut, [Outcome.LeftOut]));
    Result := 0;
  finally
    FreeAndNil(Layout);
  end;
end;

// A pattern is estimated alone, as a layout of it would be
function RunMaterials(const FileName: string; AsJSON: boolean): integer;
const
  KIND_NAMES: array[TMaterialNeedKind] of string = ('none', 'roll', 'sheet');
var
  Layout: TLayout;
  Needs: TMaterialNeedArray;
  Need: TMaterialNeed;
  Note, Size, Err: string;
  Report, Item: TJSONObject;
  List, Notes: TJSONArray;
  Source: TPatternSource;
  Failed: boolean;
begin
  if not CheckFileExists(FileName) then
    Exit(EXIT_FAILURE);
  Layout := TLayout.Create;
  try
    if SameText(ExtractFileExt(FileName), LAYOUT_EXTENSION) then
    begin
      if not Layout.LoadFromFile(FileName, Err) then
      begin
        WriteLn(CliErr^, Format(rsLoadFailed, [FileName, Err]));
        Exit(EXIT_FAILURE);
      end;
    end
    else
    begin
      Layout.FileName := ChangeFileExt(ExpandFileName(FileName), LAYOUT_EXTENSION);
      Layout.AddSource(ExtractFileName(FileName), '', '');
    end;
    Layout.LoadSources;
    // The estimate leaves out a pattern it cannot read, so it says which
    Failed := False;
    for Source in Layout.Sources do
      if Source.LoadError <> '' then
      begin
        WriteLn(CliErr^, Format(rsWarning, [Format(rsLayoutSourceProblem, [ExtractFileName(Source.PatternFile), Source.LoadError])]));
        Failed := True;
      end;
    Needs := LayoutMaterialNeeds(Layout);
    if AsJSON then
    begin
      Report := TJSONObject.Create;
      try
        List := TJSONArray.Create;
        Report.Add('materials', List);
        for Need in Needs do
        begin
          Item := TJSONObject.Create;
          List.Add(Item);
          Item.Add('name', Need.Name);
          Item.Add('size', Need.PatternSize);
          Item.Add('kind', KIND_NAMES[Need.Kind]);
          Item.Add('width', JSONFloat(Need.Width));
          Item.Add('length', JSONFloat(Need.Length));
          Item.Add('allowTurns', Need.AllowTurns);
          Item.Add('pieces', Need.Copies);
          Item.Add('area', JSONFloat(Need.Area));
          Item.Add('needed', JSONFloat(Need.Needed));
          Item.Add('unfolded', JSONFloat(Need.Unfolded));
          Item.Add('sheets', Need.Sheets);
          Item.Add('narrowestRoll', JSONFloat(Need.NarrowestRoll));
          Notes := TJSONArray.Create;
          Item.Add('notes', Notes);
          for Note in Need.Notes do
            Notes.Add(Note);
        end;
        Write(CliOut^, JSONToText(Report));
      finally
        FreeAndNil(Report);
      end;
      if Failed then
        Exit(EXIT_FAILURE);
      Exit(0);
    end;
    if Length(Needs) = 0 then
      WriteLn(CliOut^, rsMaterialsNone);
    for Need in Needs do
    begin
      Size := MaterialNeedSize(Need);
      if Size <> '' then
        Size := ', ' + Size;
      WriteLn(CliOut^, Format(rsMaterialsEntry, [MaterialNeedName(Need), Size, MaterialNeedText(Need), Need.Copies]));
      for Note in Need.Notes do
        WriteLn(CliOut^, '  ', Note);
    end;
    Result := 0;
    if Failed then
      Result := EXIT_FAILURE;
  finally
    FreeAndNil(Layout);
  end;
end;

function RunExport(const LayoutFile, OutputOption, FormatOption, ProfileOption: string): integer;
var
  Layout: TLayout;
  Target, Err: string;
  Problem: TLayoutProblem;
  Chosen: TExportFormat;
begin
  if not SameText(ExtractFileExt(LayoutFile), LAYOUT_EXTENSION) then
  begin
    WriteLn(CliErr^, Format(rsExportNeedsLayout, [LAYOUT_EXTENSION]));
    Exit(EXIT_FAILURE);
  end;
  if not CheckFileExists(LayoutFile) then
    Exit(EXIT_FAILURE);
  if not ExportFormatFor(FormatOption, OutputOption, Chosen) then
  begin
    WriteLn(CliErr^, rsExportBadFormat);
    Exit(EXIT_FAILURE);
  end;
  Target := OutputOption;
  if Target = '' then
    Target := ChangeFileExt(LayoutFile, EXPORT_EXTENSIONS[Chosen]);
  Layout := TLayout.Create;
  try
    if not Layout.LoadFromFile(LayoutFile, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [LayoutFile, Err]));
      Exit(EXIT_FAILURE);
    end;
    Layout.LoadSources;
    Layout.MachineProfiles := UserMachineProfiles;
    Layout.OutputProfiles := UserOutputProfiles;
    Layout.Calibration := UserCalibration;
    if ProfileOption <> '' then
      Layout.Output.Profile := ProfileOption;
    if not ExportLayout(Layout, Chosen, Target, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_PROBLEMS);
    end;
    for Problem in Layout.Problems do
      WriteLn(CliErr^, Format(rsWarning, [Problem.Text]));
    WriteLn(CliOut^, Format(rsWroteFile, [Target]));
    if Layout.MaterialUse <> '' then
      WriteLn(CliOut^, Layout.MaterialUse);
    Result := 0;
  finally
    FreeAndNil(Layout);
  end;
end;

type
  // Shows Blender's progress as it runs
  TBlenderReporter = class
  public
    procedure Line(const Text: string);
  end;

procedure TBlenderReporter.Line(const Text: string);
var
  Progress: string;
begin
  if BlenderProgress(Text, Progress) then
  begin
    WriteLn(CliOut^, Progress);
    Flush(CliOut^);
  end;
end;

// Runs Blender with the program's own script on the scene written; the
// result is the exit code
function RunDrapeInBlender(const Files: TDrapeExportFiles; const BlenderOption: string; Frames: integer): integer;
var
  Blender, Err, Line: string;
  Reporter: TBlenderReporter;
  Outcome: TBlenderRun;
begin
  // As the drape app does, the program set in Preferences unless given
  if BlenderOption <> '' then
    Blender := FindBlender(BlenderOption)
  else
    Blender := FindBlender(UserPreferences.BlenderProgram);
  if Blender = '' then
  begin
    WriteLn(CliErr^, Format(rsDrapeNoBlender, [BLENDER_SCRIPT_VERSION]));
    Exit(EXIT_FAILURE);
  end;
  WriteLn(CliOut^, Format(rsDrapeRunning, [Blender]));
  Reporter := TBlenderReporter.Create;
  try
    if not RunBlender(Blender, TAppPaths.BlenderScriptFile, Files.Scene, Frames, @Reporter.Line, nil, Outcome, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_FAILURE);
    end;
  finally
    FreeAndNil(Reporter);
  end;
  if Outcome.ExitCode <> 0 then
  begin
    WriteLn(CliErr^, Format(rsDrapeBlenderFailed, [Outcome.ExitCode]));
    for Line in Outcome.Tail do
      WriteLn(CliErr^, Line);
    Exit(EXIT_FAILURE);
  end;
  Result := EXIT_SUCCESS;
end;

// The drape's fit from the result of its export to SceneFile, as text or JSON
function PrintDrapeFit(Drape: TDrape; const SceneFile: string; AsJSON: boolean): integer;
const
  // Each copy's lines, under its name
  CLI_FIT_INDENT = '  ';
var
  Report: TDrapeFitReport;
  Copy: TDrapeFitCopy;
  Line, Err: string;
  Root: TJSONObject;
begin
  if not DrapeFitReport(Drape, SceneFile, Report, Err) then
  begin
    WriteLn(CliErr^, Err);
    Exit(EXIT_FAILURE);
  end;
  if AsJSON then
  begin
    Root := DrapeFitJSON(Report);
    try
      Write(CliOut^, JSONToText(Root));
    finally
      FreeAndNil(Root);
    end;
    Exit(EXIT_SUCCESS);
  end;
  WriteLn(CliOut^, DrapeFitFrameText(Report));
  for Copy in Report.Copies do
  begin
    WriteLn(CliOut^, Copy.Name);
    for Line in DrapeFitCopyLines(Copy) do
      WriteLn(CliOut^, CLI_FIT_INDENT + Line);
  end;
  Result := EXIT_SUCCESS;
end;

// Writes the fit view of the drape's last result to FitViewFile
function WriteDrapeFitView(Drape: TDrape; const SceneFile, FitViewFile: string; WithBody: boolean): integer;
var
  Err: string;
begin
  if not ExportDrapeFitView(Drape, SceneFile, FitViewFile, WithBody, Err) then
  begin
    WriteLn(CliErr^, Err);
    Exit(EXIT_FAILURE);
  end;
  WriteLn(CliOut^, Format(rsWroteFile, [FitViewFile]));
  Result := EXIT_SUCCESS;
end;

function RunDrape(const DrapeFile, OutputOption, SpacingOption, FramesOption, SewingOption, BlenderOption, FitViewFile: string;
  RunIt, FitIt, AsJSON, FromResult, WithoutBody: boolean): integer;
var
  Drape: TDrape;
  Target, Err: string;
  Spacing: double;
  Frames, Sewing: integer;
  Restarted, ReadsResult: boolean;
  Problems: TDrapeProblemArray;
  Problem: TDrapeProblem;
  Settings: TFormatSettings;
  Files: TDrapeExportFiles;
begin
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  if not SameText(ExtractFileExt(DrapeFile), DRAPE_EXTENSION) then
  begin
    WriteLn(CliErr^, Format(rsDrapeNeedsDrape, [DRAPE_EXTENSION]));
    Exit(EXIT_FAILURE);
  end;
  Spacing := DEFAULT_MESH_SPACING;
  if (SpacingOption <> '') and (not TryStrToFloat(SpacingOption, Spacing, Settings) or (Spacing < MIN_DRAPE_SPACING) or
    (Spacing > MAX_DRAPE_SPACING)) then
  begin
    WriteLn(CliErr^, Format(rsDrapeSpacing, [FloatToStr(MIN_DRAPE_SPACING, Settings), FloatToStr(MAX_DRAPE_SPACING,
      Settings)]));
    Exit(EXIT_FAILURE);
  end;
  Frames := DEFAULT_DRAPE_FRAMES;
  if (FramesOption <> '') and (not TryStrToInt(FramesOption, Frames) or (Frames < MIN_DRAPE_FRAMES) or (Frames > MAX_DRAPE_FRAMES)) then
  begin
    WriteLn(CliErr^, Format(rsDrapeFrames, [MIN_DRAPE_FRAMES, MAX_DRAPE_FRAMES]));
    Exit(EXIT_FAILURE);
  end;
  Sewing := AUTO_SEWING_FRAMES;
  if (SewingOption <> '') and (not TryStrToInt(SewingOption, Sewing) or (Sewing < MIN_SEWING_FRAMES) or (Sewing > MAX_DRAPE_FRAMES)) then
  begin
    WriteLn(CliErr^, Format(rsDrapeSewingFrames, [MIN_SEWING_FRAMES, MAX_DRAPE_FRAMES]));
    Exit(EXIT_FAILURE);
  end;
  if WithoutBody and (FitViewFile = '') then
  begin
    WriteLn(CliErr^, rsDrapeWithoutBody);
    Exit(EXIT_FAILURE);
  end;
  // A fit view reads the result as --fit does
  ReadsResult := FitIt or (FitViewFile <> '');
  if ReadsResult and not RunIt and (FromResult or (SewingOption <> '')) then
  begin
    WriteLn(CliErr^, rsDrapeFitFromResult);
    Exit(EXIT_FAILURE);
  end;
  if ReadsResult and not RunIt and (SpacingOption <> '') then
  begin
    WriteLn(CliErr^, rsDrapeFitSpacing);
    Exit(EXIT_FAILURE);
  end;
  if FitIt and RunIt and AsJSON then
  begin
    WriteLn(CliErr^, rsDrapeFitJSONRun);
    Exit(EXIT_FAILURE);
  end;
  if not CheckFileExists(DrapeFile) then
    Exit(EXIT_FAILURE);
  Target := OutputOption;
  if Target = '' then
    Target := DrapeExportTarget(DrapeFile);
  Drape := TDrape.Create;
  try
    if not Drape.LoadFromFile(DrapeFile, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [DrapeFile, Err]));
      Exit(EXIT_FAILURE);
    end;
    Drape.LoadSources;
    // The last export's result, without exporting again
    if ReadsResult and not RunIt then
    begin
      Result := EXIT_SUCCESS;
      if FitIt then
        Result := PrintDrapeFit(Drape, Target, AsJSON);
      if (Result = EXIT_SUCCESS) and (FitViewFile <> '') then
        Result := WriteDrapeFitView(Drape, Target, FitViewFile, not WithoutBody);
      Exit;
    end;
    if not ExportDrapeFrom(Drape, Target, Spacing, TAppPaths.BlenderScriptFile, FromResult, Sewing, Restarted, Problems, Err) then
    begin
      WriteLn(CliErr^, Err);
      Exit(EXIT_FAILURE);
    end;
    for Problem in Problems do
      WriteLn(CliErr^, Format(rsWarning, [Problem.Text]));
    if Restarted then
      WriteLn(CliOut^, rsDrapeRestarted);
    Files := DrapeExportFiles(Target);
    WriteLn(CliOut^, Format(rsWroteFile, [Files.Pieces]));
    if Drape.Body.Kind <> bkNone then
      WriteLn(CliOut^, Format(rsWroteFile, [Files.Body]));
    WriteLn(CliOut^, Format(rsWroteFile, [Files.Scene]));
    // Without the script, its warning is already written
    if TAppPaths.BlenderScriptFile = '' then
      if RunIt then
        Exit(EXIT_FAILURE)
      else
        Exit(EXIT_SUCCESS);
    WriteLn(CliOut^, Format(rsWroteFile, [Files.Script]));
    if not RunIt then
    begin
      WriteLn(CliOut^, Format(rsDrapeHowToRun, [Files.Script]));
      Exit(EXIT_SUCCESS);
    end;
    // The script says where it saved
    Result := RunDrapeInBlender(Files, BlenderOption, Frames);
    if (Result = EXIT_SUCCESS) and FitIt then
      Result := PrintDrapeFit(Drape, Target, False);
    if (Result = EXIT_SUCCESS) and (FitViewFile <> '') then
      Result := WriteDrapeFitView(Drape, Target, FitViewFile, not WithoutBody);
  finally
    FreeAndNil(Drape);
  end;
end;

function LoadMeasurements(const FileName: string; Measurements: TMeasurementSet): boolean;
var
  Err: string;
begin
  Result := CheckFileExists(FileName) and Measurements.LoadFromFile(FileName, Err);
  if not Result and FileExists(FileName) then
    WriteLn(CliErr^, Format(rsLoadFailed, [FileName, Err]));
end;

function RunMeasurementList(const FileName, SizeOption: string; AsJSON: boolean): integer;
var
  Measurements: TMeasurementSet;
begin
  Measurements := TMeasurementSet.Create;
  try
    if not LoadMeasurements(FileName, Measurements) then
      Exit(EXIT_FAILURE);
    if (SizeOption <> '') and not Measurements.SelectSize(SizeOption) then
    begin
      WriteLn(CliErr^, Format(rsMeasurementUnknownSize, [SizeOption]));
      Exit(EXIT_FAILURE);
    end;
    if AsJSON then
      Write(CliOut^, Measurements.SaveToText)
    else
      Write(CliOut^, MeasurementListText(Measurements, SizeOption));
    Result := 0;
  finally
    FreeAndNil(Measurements);
  end;
end;

function RunMeasurementSet(const FileName, Key, ValueText, SizeOption, Description: string; KeepDescription: boolean): integer;
var
  Value: double;
  Err: string;
  Change: TMeasurementChange;
begin
  if not ParseMeasure(ValueText, muMillimetre, Value) then
  begin
    WriteLn(CliErr^, rsMeasurementBadNumber);
    Exit(EXIT_FAILURE);
  end;
  if not CheckFileExists(FileName) then
    Exit(EXIT_FAILURE);
  if not ChangeMeasurementInFile(FileName, Key, Value, Description, Change, Err, SizeOption, KeepDescription) then
  begin
    WriteLn(CliErr^, Err);
    Exit(EXIT_FAILURE);
  end;
  if Change.Added then
    WriteLn(CliOut^, Format(rsMeasurementAdded, [Change.Key, FormatJSONFloat(Change.Value), ExtractFileName(FileName)]))
  else if not Change.HadValue then
    WriteLn(CliOut^, Format(rsMeasurementFilled, [Change.Key, FormatJSONFloat(Change.Value), ExtractFileName(FileName)]))
  else
    WriteLn(CliOut^, Format(rsMeasurementChanged, [Change.Key, FormatJSONFloat(Change.OldValue), FormatJSONFloat(Change.Value), ExtractFileName(FileName)]));
  Result := 0;
end;

function RunMeasurementMissing(const FileName, PatternFile: string): integer;
var
  Measurements: TMeasurementSet;
  Keys: TStringArray;
  Err: string;
  Lacking: TMissingMeasurementArray;
  Item: TMissingMeasurement;
begin
  Measurements := TMeasurementSet.Create;
  try
    if not LoadMeasurements(FileName, Measurements) or not CheckFileExists(PatternFile) then
      Exit(EXIT_FAILURE);
    if not ReadPatternMeasurementKeys(PatternFile, Keys, Err) then
    begin
      WriteLn(CliErr^, Format(rsLoadFailed, [PatternFile, Err]));
      Exit(EXIT_FAILURE);
    end;
    Lacking := MissingMeasurements(Keys, Measurements);
    if Length(Lacking) = 0 then
    begin
      WriteLn(CliOut^, Format(rsNothingMissing, [ExtractFileName(FileName), ExtractFileName(PatternFile)]));
      Exit(0);
    end;
    WriteLn(CliOut^, Format(rsMissingCount, [ExtractFileName(FileName), Length(Lacking), ExtractFileName(PatternFile)]));
    for Item in Lacking do
      if Length(Item.Sizes) = 0 then
        WriteLn(CliOut^, Format(rsMissingKey, [Item.Key]))
      else
        WriteLn(CliOut^, Format(rsMissingSizes, [Item.Key, string.Join(', ', Item.Sizes)]));
    Result := EXIT_PROBLEMS;
  finally
    FreeAndNil(Measurements);
  end;
end;

// The Automation API, also as an MCP server: one request a line, until stdin
// closes. With Connect, on the pattern open in the design window.
procedure RunServe(Connect: boolean);
var
  Server: TMcpServer;
  Line, Reply: string;
begin
  // JSON-RPC uses UTF-8 even if the console or redirected pipes use another code page.
  SetTextCodePage(Input, CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  if Connect then
    Server := TMcpServer.CreateFor(TApiConnection.Create)
  else
    Server := TMcpServer.Create;
  try
    while not EOF(Input) do
    begin
      ReadLn(Input, Line);
      if Trim(Line) = '' then
        Continue;
      Reply := Server.HandleLine(Line);
      if Reply <> '' then
      begin
        WriteLn(Output, Reply);
        Flush(Output);
      end;
    end;
  finally
    FreeAndNil(Server);
  end;
end;

// What the assistant needs to reach the API, step by step, so a failure says
// which step. Any answer counts, as no key is sent: the API's own says so.
function RunCheckConnection(const UrlOption, CaFile: string): integer;
var
  Url, Trusted, Err: string;
  Status: integer;
begin
  if UrlOption <> '' then
    Url := MessagesUrlAt(UrlOption)
  else
    Url := MessagesUrl;
  if (CaFile <> '') and not CheckFileExists(CaFile) then
    Exit(EXIT_FAILURE);
  if not LoadOpenSSL(Err) then
  begin
    WriteLn(CliErr^, Err);
    Exit(EXIT_FAILURE);
  end;
  WriteLn(CliOut^, Format(rsConnectionUsing, [OpenSSLVersionText]));
  Trusted := CaFile;
  if Trusted = '' then
    Trusted := DefaultTrustedFile;
  if Trusted <> '' then
    WriteLn(CliOut^, Format(rsConnectionTrustFile, [Trusted]))
  else
    WriteLn(CliOut^, rsConnectionTrustSystem);
  if not CheckConnection(Url, Trusted, Status, Err) then
  begin
    WriteLn(CliErr^, Format(rsConnectionFailed, [Url, Err]));
    Exit(EXIT_FAILURE);
  end;
  WriteLn(CliOut^, Format(rsConnectionAnswered, [Url, Status]));
  Result := EXIT_SUCCESS;
end;

// A reference page, to the file given or to standard output
// With no topic, lists the topics, one a line, for opensloper-make.sh docs
function RunDoc(const Topic, OutputFile: string): integer;
var
  Markdown, Page, Err, Name: string;
begin
  if Topic = '' then
  begin
    for Name in DOC_TOPICS do
      WriteLn(CliOut^, Name);
    Exit(EXIT_SUCCESS);
  end;
  // A tutorial page gives the tour it holds
  if Topic.EndsWith('.md') then
  begin
    if not ReadTextFile(Topic, Page, Err) or not TourFromPage(Page, TOUR_PAGE_FOLDER + '/' + ExtractFileName(Topic),
      ExtractFileDir(ExtractFileDir(ExpandFileName(Topic))), Markdown, Err) then
    begin
      WriteLn(CliErr^, ExtractFileName(Topic) + ': ' + Err);
      Exit(EXIT_FAILURE);
    end;
  end
  else if not ReferencePage(Topic, Markdown) then
  begin
    WriteLn(CliErr^, Format(rsUnknownTopic, [Topic, string.Join(', ', DOC_TOPICS)]));
    Exit(EXIT_FAILURE);
  end;
  if OutputFile = '' then
  begin
    Write(CliOut^, Markdown);
    Exit(EXIT_SUCCESS);
  end;
  if not WriteTextFile(OutputFile, Markdown, Err) then
  begin
    WriteLn(CliErr^, Err);
    Exit(EXIT_FAILURE);
  end;
  Result := EXIT_SUCCESS;
end;

function RunCli(const Args: array of string; var AOut, AErr: Text): integer;
var
  Parser: TArgumentParser;
  CommandName, PatternFile, FileArgument, KeyArgument, ValueArgument: string;
begin
  CliOut := @AOut;
  CliErr := @AErr;
  Result := EXIT_SUCCESS;
  Parser := BuildCliParser;
  try
    try
      Parser.Parse(Args);
      if Parser.IsOption('help') then
      begin
        Parser.ShowHelp;
        Exit;
      end;
      if Parser.IsOption('version') then
      begin
        WriteLn(CliOut^, APP_NAME, ' ', APP_VERSION);
        Exit;
      end;
      Parser.Validate;
    except
      on Failure: EArgumentParserException do
      begin
        WriteLn(CliErr^, Failure.Message);
        Result := EXIT_FAILURE;
        Exit;
      end;
    end;

    CommandName := Parser.GetArgumentValueAsString('command');
    PatternFile := Parser.GetArgumentValueAsString('pattern');
    if CommandName = 'serve' then
    begin
      RunServe(Parser.IsOption('connect'));
      Exit;
    end;
    if CommandName = 'measurements' then
    begin
      // The word after "measurements" says which, so it comes in as the pattern
      FileArgument := Parser.GetArgumentValueAsString('file');
      KeyArgument := Parser.GetArgumentValueAsString('key');
      ValueArgument := Parser.GetArgumentValueAsString('value');
      if (PatternFile = 'list') and (FileArgument <> '') then
        Result := RunMeasurementList(FileArgument, Parser.GetOptionValueAsString('size'), Parser.IsOption('json'))
      else if (PatternFile = 'set') and (FileArgument <> '') and (KeyArgument <> '') and (ValueArgument <> '') then
        Result := RunMeasurementSet(FileArgument, KeyArgument, ValueArgument, Parser.GetOptionValueAsString('size'),
          Parser.GetOptionValueAsString('description'), not Parser.IsOption('description'))
      else if (PatternFile = 'missing') and (FileArgument <> '') and (KeyArgument <> '') then
        Result := RunMeasurementMissing(FileArgument, KeyArgument)
      else
      begin
        WriteLn(CliErr^, rsMeasurementsUsage);
        Result := EXIT_FAILURE;
      end;
      Exit;
    end;
    if CommandName = 'check-connection' then
    begin
      Result := RunCheckConnection(Parser.GetOptionValueAsString('url'), Parser.GetOptionValueAsString('ca-file'));
      Exit;
    end;
    if CommandName = 'doc' then
    begin
      Result := RunDoc(PatternFile, Parser.GetOptionValueAsString('output'));
      Exit;
    end;
    if (PatternFile = '') and (CommandName = 'validate') then
    begin
      WriteLn(CliErr^, Format(rsNeedFile, [CommandName]));
      Result := EXIT_FAILURE;
      Exit;
    end;
    if PatternFile = '' then
    begin
      WriteLn(CliErr^, Format(rsNeedPattern, [CommandName]));
      Result := EXIT_FAILURE;
      Exit;
    end;
    if CommandName = 'validate' then
      Result := RunValidate(PatternFile, Parser.IsOption('json'))
    else if CommandName = 'check' then
      Result := RunCheck(PatternFile, Parser.GetOptionValueAsString('measurements'), Parser.GetOptionValueAsString('size'),
        Parser.IsOption('json'))
    else if CommandName = 'layout' then
      Result := RunLayout(PatternFile, Parser.GetOptionValueAsString('measurements'), Parser.GetOptionValueAsString('size'),
        Parser.GetOptionValueAsString('sizes'), Parser.GetOptionValueAsString('output'))
    else if CommandName = 'import' then
      Result := RunImport(PatternFile, Parser.GetOptionValueAsString('measurements'), Parser.GetOptionValueAsString('size'),
        Parser.GetOptionValueAsString('output'))
    else if CommandName = 'pack' then
      Result := RunPack(PatternFile)
    else if CommandName = 'drape' then
      Result := RunDrape(PatternFile, Parser.GetOptionValueAsString('output'), Parser.GetOptionValueAsString('spacing'),
        Parser.GetOptionValueAsString('frames'), Parser.GetOptionValueAsString('sewing-frames'), Parser.GetOptionValueAsString('blender'),
        Parser.GetOptionValueAsString('fit-view'), Parser.IsOption('run'), Parser.IsOption('fit'), Parser.IsOption('json'),
        Parser.IsOption('from-result'), Parser.IsOption('without-body'))
    else if CommandName = 'materials' then
      Result := RunMaterials(PatternFile, Parser.IsOption('json'))
    else if CommandName = 'export-draft' then
      Result := RunExportDraft(PatternFile, Parser.GetOptionValueAsString('measurements'), Parser.GetOptionValueAsString('size'),
        Parser.GetOptionValueAsString('output'), Parser.GetOptionValueAsString('upto'), Parser.GetOptionValueAsString('format'),
        Parser.GetOptionValueAsString('width'), Parser.IsOption('labels'))
    else
      Result := RunExport(PatternFile, Parser.GetOptionValueAsString('output'), Parser.GetOptionValueAsString('format'),
        Parser.GetOptionValueAsString('profile'));
  finally
    FreeAndNil(Parser);
  end;
end;

end.
