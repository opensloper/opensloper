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

// Printing from the publish app: reading lpstat, the media and the lp
// command line, and the gate that refuses a layout Export PDF would refuse.
// Nothing here sends a job to a printer: stand-ins for lpstat and lp, shell
// scripts, show how their answers are read.
unit Sloper.Tests.Printing;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Output.Layout;

type
  TTestPrinting = class(TOSTestCase)
  private
    FFolder: string;
    // A shell script in FFolder that runs Body, ready to run
    function FakeTool(const AName, Body: string): string;
    // The circle skirt example's layout, tiled on A4
    function ExampleLayout: TLayout;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPrinterList;
    procedure TestPrinterListEmpty;
    procedure TestDefaultPrinter;
    procedure TestNoDefaultPrinter;
    procedure TestNamedMedia;
    procedure TestCustomMedia;
    procedure TestTiledCustomPaperMedia;
    procedure TestArgumentsTurnScalingOff;
    procedure TestArgumentsDefaultPrinter;
    procedure TestArgumentsCoverOnly;
    procedure TestArgumentsTilesOnly;
    procedure TestOneSheetIsOnePage;
    procedure TestRefusedLayoutDoesNotPrint;
    procedure TestTiledPageCount;
    procedure TestOneSheetMedia;
    procedure TestListPrintersFromLpstat;
    procedure TestNoLpstatListsNone;
    procedure TestFailingLpstatListsNone;
    procedure TestMissingLpstatListsNone;
    procedure TestPrintSendsThePDF;
    procedure TestPrintRefusedByLp;
    procedure TestPrintFailsWithoutReply;
    procedure TestNoPrintService;
  end;

implementation

uses
  {$IFDEF UNIX}
  BaseUnix,
  {$ENDIF}
  Classes, SysUtils, Sloper.Core.JSON, Sloper.Output.Printing;

const
  ARGUMENTS_FILE = 'arguments.txt';

function Joined(const Parts: TStringArray): string;
begin
  Result := string.Join(' ', Parts);
end;

function Request(const Printer: string; Copies: integer; Pages: TPrintPages): TPrintRequest;
begin
  Result := Default(TPrintRequest);
  Result.Printer := Printer;
  Result.Copies := Copies;
  Result.Pages := Pages;
end;

procedure TTestPrinting.SetUp;
begin
  FFolder := IncludeTrailingPathDelimiter(GetTempDir) + 'sloper-printing-' + IntToStr(Random(MaxInt));
  ForceDirectories(FFolder);
end;

procedure TTestPrinting.TearDown;
var
  Found: TSearchRec;
begin
  if FindFirst(ConcatPaths([FFolder, '*']), faAnyFile, Found) = 0 then
  begin
    repeat
      if (Found.Name <> '.') and (Found.Name <> '..') then
        DeleteFile(ConcatPaths([FFolder, Found.Name]));
    until FindNext(Found) <> 0;
    FindClose(Found);
  end;
  RemoveDir(FFolder);
end;

function TTestPrinting.FakeTool(const AName, Body: string): string;
var
  Err: string;
begin
  Result := ConcatPaths([FFolder, AName]);
  AssertTrue(Err, WriteTextFile(Result, '#!/bin/sh' + #10 + Body + #10, Err));
  {$IFDEF UNIX}
  AssertEquals(0, FpChmod(Result, &755));
  {$ENDIF}
end;

function TTestPrinting.ExampleLayout: TLayout;
var
  Err: string;
begin
  Result := TLayout.Create;
  if not Result.LoadFromFile(ConcatPaths([ExtractFileDir(ExtractFileDir(ExpandFileName(ParamStr(0)))), 'docs', 'examples',
    'circle-skirt', 'circle-skirt.slayout']), Err) then
  begin
    FreeAndNil(Result);
    Fail(Err);
  end;
  Result.LoadSources;
end;

procedure TTestPrinting.TestPrinterList;
var
  Printers: TStringArray;
begin
  Printers := ParsePrinterList('HP_LaserJet accepting requests since Thu 12 Nov 2026 10:00:00 AM' + LineEnding +
    '  extra detail' + LineEnding + LineEnding + 'Plotter accepting requests since Fri 13 Nov 2026 09:00:00 AM' + LineEnding);
  AssertEquals(2, Length(Printers));
  AssertEquals('HP_LaserJet', Printers[0]);
  AssertEquals('Plotter', Printers[1]);
end;

procedure TTestPrinting.TestPrinterListEmpty;
begin
  AssertEquals(0, Length(ParsePrinterList('')));
end;

procedure TTestPrinting.TestDefaultPrinter;
begin
  AssertEquals('Plotter', ParseDefaultPrinter('system default destination: plotter', ['HP_LaserJet', 'Plotter']));
end;

procedure TTestPrinting.TestNoDefaultPrinter;
begin
  AssertEquals('', ParseDefaultPrinter('no system default destination', ['HP_LaserJet']));
  // A name not in the list is not offered
  AssertEquals('', ParseDefaultPrinter('system default destination: Gone', ['HP_LaserJet']));
end;

procedure TTestPrinting.TestNamedMedia;
begin
  AssertEquals('A4', MediaName('A4', 210, 297));
  AssertEquals('Letter', MediaName('Letter', 215.9, 279.4));
end;

procedure TTestPrinting.TestCustomMedia;
begin
  AssertEquals('Custom.914x1234.5mm', MediaName('', 914, 1234.5));
  AssertEquals('Custom.300x400mm', MediaName(CUSTOM_PAPER, 300, 400));
end;

procedure TTestPrinting.TestTiledCustomPaperMedia;
var
  Layout: TLayout;
begin
  Layout := TLayout.Create;
  try
    Layout.Output.Kind := okTiled;
    Layout.Output.Paper := CUSTOM_PAPER;
    Layout.Output.Tiles.PaperWidth := 250;
    Layout.Output.Tiles.PaperHeight := 350;
    AssertEquals('Custom.250x350mm', PrintMedia(Layout));
  finally
    FreeAndNil(Layout);
  end;
end;

procedure TTestPrinting.TestArgumentsTurnScalingOff;
var
  Job: TPrintRequest;
begin
  Job := Request('HP', 2, ppAll);
  Job.Title := 'Skirt';
  AssertEquals('-d HP -n 2 -t Skirt -o print-scaling=none -o fit-to-page=false -o media=A4 file.pdf',
    Joined(PrintArguments(Job, 'A4', 'file.pdf', 5)));
end;

procedure TTestPrinting.TestArgumentsDefaultPrinter;
var
  Arguments: string;
begin
  Arguments := Joined(PrintArguments(Request('', 0, ppAll), 'A4', 'file.pdf', 5));
  AssertEquals('-n 1 -o print-scaling=none -o fit-to-page=false -o media=A4 file.pdf', Arguments);
end;

procedure TTestPrinting.TestArgumentsCoverOnly;
begin
  AssertTrue(Joined(PrintArguments(Request('HP', 1, ppCover), 'A4', 'file.pdf', 5)).EndsWith('-o page-ranges=1 file.pdf'));
end;

procedure TTestPrinting.TestArgumentsTilesOnly;
begin
  AssertTrue(Joined(PrintArguments(Request('HP', 1, ppTiles), 'A4', 'file.pdf', 5)).EndsWith('-o page-ranges=2-5 file.pdf'));
end;

procedure TTestPrinting.TestOneSheetIsOnePage;
var
  Layout: TLayout;
begin
  Layout := TLayout.Create;
  try
    Layout.Output.Kind := okLarge;
    AssertEquals(1, PrintedPageCount(Layout));
  finally
    FreeAndNil(Layout);
  end;
end;

procedure TTestPrinting.TestRefusedLayoutDoesNotPrint;
var
  Layout: TLayout;
  Reply: string;
begin
  Layout := TLayout.Create;
  try
    AssertFalse(PrintLayout(Layout, Request('', 1, ppAll), Reply));
    AssertEquals(Layout.Refusal, Reply);
    AssertTrue(Reply <> '');
  finally
    FreeAndNil(Layout);
  end;
end;

// The cover and each tile with something on it
procedure TTestPrinting.TestTiledPageCount;
var
  Layout: TLayout;
begin
  Layout := ExampleLayout;
  try
    AssertEquals('', Layout.Refusal);
    AssertTrue('a cover and tiles', PrintedPageCount(Layout) > 2);
  finally
    FreeAndNil(Layout);
  end;
end;

// One sheet is printed on media of its own size
procedure TTestPrinting.TestOneSheetMedia;
var
  Layout: TLayout;
begin
  Layout := ExampleLayout;
  try
    Layout.Output.Kind := okLarge;
    AssertEquals(1, PrintedPageCount(Layout));
    AssertTrue(PrintMedia(Layout), PrintMedia(Layout).StartsWith('Custom.914x'));
  finally
    FreeAndNil(Layout);
  end;
end;

procedure TTestPrinting.TestListPrintersFromLpstat;
{$IFDEF UNIX}
var
  Printers: TStringArray;
  Default: string;
begin
  ListPrintersFrom(FakeTool('lpstat', 'case "$1" in' + #10 +
    '  -a) echo "HP accepting requests since Thu"; echo "Plotter accepting requests since Fri" ;;' + #10 +
    '  -d) echo "system default destination: Plotter" ;;' + #10 + 'esac'), Printers, Default);
  AssertEquals(2, Length(Printers));
  AssertEquals('HP', Printers[0]);
  AssertEquals('Plotter', Default);
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTestPrinting.TestNoLpstatListsNone;
var
  Printers: TStringArray;
  Default: string;
begin
  ListPrintersFrom('', Printers, Default);
  AssertEquals(0, Length(Printers));
  AssertEquals('', Default);
end;

// lpstat answers but fails, as with no CUPS server running
procedure TTestPrinting.TestFailingLpstatListsNone;
{$IFDEF UNIX}
var
  Printers: TStringArray;
  Default: string;
begin
  ListPrintersFrom(FakeTool('lpstat', 'echo "lpstat: No destinations added."' + #10 + 'exit 1'), Printers, Default);
  AssertEquals(0, Length(Printers));
  AssertEquals('', Default);
end;
{$ELSE}
begin
end;
{$ENDIF}

// A program that cannot be started lists none, and raises nothing
procedure TTestPrinting.TestMissingLpstatListsNone;
var
  Printers: TStringArray;
  Default: string;
begin
  ListPrintersFrom(ConcatPaths([FFolder, 'no-such-lpstat']), Printers, Default);
  AssertEquals(0, Length(Printers));
  AssertEquals('', Default);
end;

// lp gets the layout's PDF and its options, and what it says is the reply;
// the PDF is taken away after
procedure TTestPrinting.TestPrintSendsThePDF;
{$IFDEF UNIX}
var
  Layout: TLayout;
  Job: TPrintRequest;
  Reply: string;
  Sent: TStringList;
begin
  Layout := ExampleLayout;
  Sent := TStringList.Create;
  try
    Job := Request('HP', 2, ppTiles);
    Job.Title := 'Skirt';
    AssertTrue(Reply, PrintLayoutThrough(FakeTool('lp', 'printf "%s\\n" "$@" > ' +
      ConcatPaths([FFolder, ARGUMENTS_FILE]) + #10 + 'echo "request id is HP-7 (1 file(s))"'), Layout, Job, Reply));
    AssertEquals('request id is HP-7 (1 file(s))', Reply);
    Sent.LoadFromFile(ConcatPaths([FFolder, ARGUMENTS_FILE]));
    AssertTrue(Sent.Text, Sent.IndexOf('media=A4') >= 0);
    AssertTrue(Sent.Text, Sent.IndexOf('page-ranges=2-' + IntToStr(PrintedPageCount(Layout))) >= 0);
    AssertTrue(Sent.Text, Sent[Sent.Count - 1].EndsWith('circle-skirt-print.pdf'));
    AssertFalse('the PDF is taken away', FileExists(Sent[Sent.Count - 1]));
  finally
    FreeAndNil(Sent);
    FreeAndNil(Layout);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTestPrinting.TestPrintRefusedByLp;
{$IFDEF UNIX}
var
  Layout: TLayout;
  Reply: string;
begin
  Layout := ExampleLayout;
  try
    AssertFalse(PrintLayoutThrough(FakeTool('lp', 'echo "lp: The printer or class does not exist."' + #10 + 'exit 1'), Layout,
      Request('Gone', 1, ppAll), Reply));
    AssertEquals(Format(rsPrintFailed, ['lp: The printer or class does not exist.']), Reply);
  finally
    FreeAndNil(Layout);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTestPrinting.TestPrintFailsWithoutReply;
{$IFDEF UNIX}
var
  Layout: TLayout;
  Reply: string;
begin
  Layout := ExampleLayout;
  try
    AssertFalse(PrintLayoutThrough(FakeTool('lp', 'exit 2'), Layout, Request('', 1, ppAll), Reply));
    AssertEquals(Format(rsPrintFailed, [rsPrintNoReply]), Reply);
  finally
    FreeAndNil(Layout);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TTestPrinting.TestNoPrintService;
{$IFDEF UNIX}
var
  Layout: TLayout;
  Reply: string;
begin
  Layout := ExampleLayout;
  try
    AssertFalse(PrintLayoutThrough('', Layout, Request('', 1, ppAll), Reply));
    AssertEquals(rsPrintNoSystem, Reply);
  finally
    FreeAndNil(Layout);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

initialization
  RegisterTest(TTestPrinting);
end.
