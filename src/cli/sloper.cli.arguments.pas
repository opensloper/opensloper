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

// opensloper-cli's commands, options and arguments, as tables. The parser is
// built from them, and so is the command-line reference page, so the two
// cannot drift apart. ConsoleTools cannot list what it was given, hence the
// tables. No LCL dependency.
unit Sloper.CLI.Arguments;

{$mode ObjFPC}{$H+}

interface

uses
  ConsoleTools;

const
  EXIT_SUCCESS = 0;
  EXIT_PROBLEMS = 1;
  EXIT_FAILURE = 2;

type
  TCliCommand = record
    Name: string;
    // How it is called, as typed: words in capitals are filled in
    Usage: string;
    Description: string;
  end;

  TCliOption = record
    Name, Short, Long: string;
    // The value it takes, as shown in help; '' for a switch
    Parameter: string;
    Description: string;
  end;

  TCliArgument = record
    Name, Description: string;
  end;

resourcestring
  rsCliDescription = 'Export and check OpenSloper patterns.';
  rsOptHelp = 'Show this help';
  rsOptVersion = 'Show the version';
  rsOptMeasurements = 'Measurement file (.slm); default: the one the pattern names. import: also a Seamly2D one (.smis, .smms, .vit, .vst)';
  rsOptSizes = 'layout: the sizes to lay out over each other as one nest, such as 8,10,12, or all; --size then chooses the main ' +
    'size, whose grainline and labels print, default the middle one';
  rsOptSize = 'check, layout, import: the size to use from a size table, default the first; measurements: the size to list or set';
  rsOptDescription = 'measurements set: the description; default: keep the one it has';
  rsOptJSON = 'check: print every computed value as JSON; materials: print the estimate, in mm; measurements list: print the file; ' +
    'validate: print whether the file is valid, and its problems; drape --fit: print the fit, stretch in percent and ease in mm';
  rsOptOutput = 'layout, export, export-draft, import, doc: the file to write; drape: the scene file, with the meshes written beside it';
  rsOptSpacing = 'drape: how far apart the mesh''s points are, in mm; default: 10';
  rsOptLabels = 'export-draft: name the points and pieces';
  rsOptUpTo = 'export-draft: draw only this object and those before it, as the pattern was when it was added';
  rsOptFormat = 'export: pdf, svg, dxf or machine-dxf; default: the extension of --output, or pdf. export-draft: svg or png; ' +
    'default: the extension of --output, or svg';
  rsOptConnect = 'serve: work on the pattern open in the design window, which must allow assistants to connect ' +
    '(Assistance menu, or --automation)';
  rsOptWidth = 'export-draft: the width of a png in pixels, from 16 to 4096; default: 1600';
  rsOptProfile = 'export: a machine profile from the settings, in place of the layout''s';
  rsOptUrl = 'check-connection: the API to reach; default: ANTHROPIC_BASE_URL, or https://api.anthropic.com';
  rsOptCaFile = 'check-connection: trust the certificates in this PEM file, in place of those OpenSloper uses';
  rsArgCommand = 'Command to run';
  rsArgPattern = 'Pattern file (.sloper), Seamly2D pattern to import, layout file (.slayout) to export or estimate, drape file (.sdrape) to export, for ' +
    'measurements: list, set or missing, or for doc: the topic';
  rsArgFile = 'measurements: the measurement file (.slm)';
  rsArgKey = 'measurements set: the key; measurements missing: the pattern file';
  rsArgValue = 'measurements set: the value in mm';
  rsCmdCheck = 'Evaluate a pattern and report problems';
  rsCmdValidate = 'Check that one pattern, measurement, layout, drape or fit view file is well formed and within the file ' +
    'format''s limits, as the apps load it. Reads no other file and does not evaluate the draft';
  rsCmdExport = 'Export a layout file as PDF, SVG or DXF';
  rsCmdExportDraft = 'Export a pattern''s draft as SVG or a PNG image, as the drafting window shows it';
  rsCmdLayout = 'Start a layout file for a pattern, with every piece placed';
  rsCmdImport = 'Make a pattern from a Seamly2D pattern (.sm2d, or .val), and say what could not be carried over. Its ' +
    'measurement file is imported too when it is beside the pattern or given with -m, and saved beside the new pattern';
  rsCmdMeasurements = 'List a measurement file, set a value, or see what a pattern needs that it lacks';
  rsCmdDrape = 'Export a drape file for Blender''s cloth simulation: the pieces'' and the body''s meshes as OBJ, a scene file ' +
    'with the placements and the vertices each seam sews, and the script that drapes them; with --run, run Blender on it';
  rsOptRun = 'drape: run Blender on the files written, which saves the draped result as NAME.blend';
  rsOptBlender = 'drape: the Blender program to run; default: blender on the path, or where its installer puts it';
  rsOptFrames = 'drape: how many frames Blender simulates; default: 120';
  rsOptFromResult = 'drape: start each piece where the last drape left it, from the result Blender wrote, so a small ' +
    'change drapes again from there; when it cannot, says why and starts from the placements';
  rsOptSewingFrames = 'drape: the frames the seams are sewn in before gravity comes on; default: 10 when it starts from the last result, else 40';
  rsOptFit = 'drape: print how the drape fits, from the result Blender wrote: for each piece, its stretch over 95% of it and ' +
    'at most, and its least ease, each with the seam or edge it is near. Alone, it reads the last export''s result ' +
    'without exporting again; with --run, it prints once Blender has finished';
  rsOptFitView = 'drape: write the fit view to FILE, for the web drape viewer: the draped pieces, their stretch and ease, ' +
    'and the body, with no pattern. As --fit, alone it reads the last export''s result; with --run, it writes once Blender ' +
    'has finished';
  rsOptWithoutBody = 'drape: leave the body out of the fit view, as a body made from a client''s measurements is personal';
  rsCmdPack = 'Pack a layout''s pieces and rewrite the layout file';
  rsCmdMaterials = 'Estimate how much of each material a layout''s patterns, or one pattern, need to cut';
  rsCmdServe = 'Answer JSON-RPC 2.0 on stdin and stdout, one message per line, as the Automation API and as an MCP server';
  rsCmdCheckConnection = 'See whether the Claude assistant can reach the API: that OpenSSL loads, the server''s ' +
    'certificate is trusted and it answers. No API key is sent.';
  rsCmdDoc = 'Write a page of the reference documentation as Markdown, or a file format''s JSON Schema; with no ' +
    'topic, list the topics. A tutorial page (docs/tutorials/NAME.md) as the topic writes the tour it holds, ' +
    'for data/tours/NAME.tour.json';
  rsExitSuccess = 'Success';
  rsExitProblems = 'check: the pattern has problems; validate: the file is not valid';
  rsExitFailure = 'A usage error, a file that could not be read or written, check-connection: no answer, or drape --run: ' +
    'Blender could not be found or did not finish';

const
  CLI_TITLE = 'opensloper-cli';
  CLI_COMMANDS: array[0..12] of TCliCommand = (
    (Name: 'check'; Usage: 'check PATTERN [-m FILE] [-s SIZE] [--json]'; Description: rsCmdCheck),
    (Name: 'validate'; Usage: 'validate FILE [--json]'; Description: rsCmdValidate),
    (Name: 'export'; Usage: 'export LAYOUT [-o FILE] [--format=FORMAT] [--profile=NAME]'; Description: rsCmdExport),
    (Name: 'export-draft'; Usage: 'export-draft PATTERN [-o FILE] [-m FILE] [-s SIZE] [--format=FORMAT] [--width=PIXELS] [--labels] [--upto=NAME]';
    Description: rsCmdExportDraft),
    (Name: 'layout'; Usage: 'layout PATTERN [-o FILE] [-m FILE] [-s SIZE] [--sizes=LIST]'; Description: rsCmdLayout),
    (Name: 'import'; Usage: 'import PATTERN [-o FILE] [-m FILE] [-s SIZE]'; Description: rsCmdImport),
    (Name: 'measurements'; Usage: 'measurements list FILE [-s SIZE] [--json]' + LineEnding +
    'measurements set FILE KEY VALUE [-s SIZE] [-d TEXT]' + LineEnding + 'measurements missing FILE PATTERN'; Description: rsCmdMeasurements),
    (Name: 'pack'; Usage: 'pack LAYOUT'; Description: rsCmdPack),
    (Name: 'drape'; Usage: 'drape DRAPE [-o FILE] [--spacing=MM] [--from-result] [--sewing-frames=N] [--run] [--blender=PROGRAM] ' +
    '[--frames=N] [--fit] [--fit-view=FILE [--without-body]]' + LineEnding +
    'drape DRAPE --fit [-o FILE] [--json]' + LineEnding + 'drape DRAPE --fit-view=FILE [--without-body] [-o FILE]'; Description: rsCmdDrape),
    (Name: 'materials'; Usage: 'materials LAYOUT|PATTERN [--json]'; Description: rsCmdMaterials),
    (Name: 'serve'; Usage: 'serve [--connect]'; Description: rsCmdServe),
    (Name: 'check-connection'; Usage: 'check-connection [--url=URL] [--ca-file=FILE]'; Description: rsCmdCheckConnection),
    (Name: 'doc'; Usage: 'doc TOPIC [-o FILE]' + LineEnding + 'doc'; Description: rsCmdDoc));
  CLI_OPTIONS: array[0..24] of TCliOption = (
    (Name: 'help'; Short: '-h'; Long: '--help'; Parameter: ''; Description: rsOptHelp),
    (Name: 'version'; Short: '-V'; Long: '--version'; Parameter: ''; Description: rsOptVersion),
    (Name: 'measurements'; Short: '-m'; Long: '--measurements'; Parameter: 'file'; Description: rsOptMeasurements),
    (Name: 'size'; Short: '-s'; Long: '--size'; Parameter: 'size'; Description: rsOptSize),
    (Name: 'sizes'; Short: ''; Long: '--sizes'; Parameter: 'list'; Description: rsOptSizes),
    (Name: 'description'; Short: '-d'; Long: '--description'; Parameter: 'text'; Description: rsOptDescription),
    (Name: 'json'; Short: ''; Long: '--json'; Parameter: ''; Description: rsOptJSON),
    (Name: 'output'; Short: '-o'; Long: '--output'; Parameter: 'file'; Description: rsOptOutput),
    (Name: 'format'; Short: ''; Long: '--format'; Parameter: 'format'; Description: rsOptFormat),
    (Name: 'profile'; Short: ''; Long: '--profile'; Parameter: 'name'; Description: rsOptProfile),
    (Name: 'labels'; Short: ''; Long: '--labels'; Parameter: ''; Description: rsOptLabels),
    (Name: 'upto'; Short: ''; Long: '--upto'; Parameter: 'name'; Description: rsOptUpTo),
    (Name: 'width'; Short: ''; Long: '--width'; Parameter: 'pixels'; Description: rsOptWidth),
    (Name: 'spacing'; Short: ''; Long: '--spacing'; Parameter: 'mm'; Description: rsOptSpacing),
    (Name: 'run'; Short: ''; Long: '--run'; Parameter: ''; Description: rsOptRun),
    (Name: 'blender'; Short: ''; Long: '--blender'; Parameter: 'program'; Description: rsOptBlender),
    (Name: 'frames'; Short: ''; Long: '--frames'; Parameter: 'n'; Description: rsOptFrames),
    (Name: 'from-result'; Short: ''; Long: '--from-result'; Parameter: ''; Description: rsOptFromResult),
    (Name: 'sewing-frames'; Short: ''; Long: '--sewing-frames'; Parameter: 'n'; Description: rsOptSewingFrames),
    (Name: 'fit'; Short: ''; Long: '--fit'; Parameter: ''; Description: rsOptFit),
    (Name: 'fit-view'; Short: ''; Long: '--fit-view'; Parameter: 'file'; Description: rsOptFitView),
    (Name: 'without-body'; Short: ''; Long: '--without-body'; Parameter: ''; Description: rsOptWithoutBody),
    (Name: 'connect'; Short: ''; Long: '--connect'; Parameter: ''; Description: rsOptConnect),
    (Name: 'url'; Short: ''; Long: '--url'; Parameter: 'url'; Description: rsOptUrl),
    (Name: 'ca-file'; Short: ''; Long: '--ca-file'; Parameter: 'file'; Description: rsOptCaFile));
  // After the command, in order; all optional, as each command takes its own
  CLI_ARGUMENTS: array[0..3] of TCliArgument = (
    (Name: 'pattern'; Description: rsArgPattern),
    (Name: 'file'; Description: rsArgFile),
    (Name: 'key'; Description: rsArgKey),
    (Name: 'value'; Description: rsArgValue));
  CLI_EXIT_CODES: array[EXIT_SUCCESS..EXIT_FAILURE] of string = (rsExitSuccess, rsExitProblems, rsExitFailure);

// A parser for the tables above; the caller frees it
function BuildCliParser: TArgumentParser;

implementation

function BuildCliParser: TArgumentParser;
var
  Option: TCliOption;
  Command: TCliCommand;
  CommandArgument: TArgument;
  Argument: TCliArgument;
begin
  Result := TArgumentParser.Create;
  Result.Title := CLI_TITLE;
  Result.Description := rsCliDescription;
  for Option in CLI_OPTIONS do
    if Option.Parameter = '' then
      Result.AddOption(Option.Name, Option.Short, Option.Long, Option.Description, '', avSwitch)
    else
      Result.AddOption(Option.Name, Option.Short, Option.Long, Option.Description, Option.Parameter);
  CommandArgument := Result.AddArgument('command', rsArgCommand, 'command', asRequired, avChoice);
  for Command in CLI_COMMANDS do
    CommandArgument.AddChoice(Command.Name, Command.Description);
  for Argument in CLI_ARGUMENTS do
    Result.AddArgument(Argument.Name, Argument.Description, Argument.Name, asOptional);
end;

end.
