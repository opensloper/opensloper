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

// The drape app's one window: the 3D view of the body and the placed pieces,
// with the patterns, the pieces, the selected piece's placement and the
// problems in tabs beside it. Every edit goes through TDrapeDocument. Built
// in code, so it has no form file.
unit Sloper.Drape.MainForm;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Menus, Spin, Dialogs, ActnList, CheckLst, fpjson, Sloper.API.AppLink,
  Sloper.Core.PatternSources, Sloper.Core.DrapeFile, Sloper.Core.DrapePlacement, Sloper.Core.Seam, Sloper.Document.DrapeDocument, Sloper.Drape.View,
  Sloper.UI.Commands, Sloper.Core.Shortcuts, Sloper.UI.RecentMenu, Sloper.UI.SideTabs, Sloper.UI.ExamplesPanel, Sloper.UI.CloudBrowser, Sloper.UI.DrapeCloud,
  Sloper.UI.EarlierVersions, Sloper.UI.CloudTab, Sloper.Core.Backups, Sloper.UI.WindowWork,
  Sloper.Editor.Examples,
  Sloper.UI.SavePrompt, Sloper.UI.ProblemsPanel,
  Sloper.UI.AssistantPanel, Sloper.UI.Spacing, Sloper.Core.Settings;

type
  TDrapeForm = class(TForm)
  private
    FDocument: TDrapeDocument;
    FView: TDrapeCanvas;
    FTabs: TSideTabs;
    FCloudFiles: TCloudBrowser;
    FExamples: TExamplesPanel;
    FCloud: TDrapeCloud;
    FCloudTab: TCloudTab;
    FVersions: TEarlierVersions;
    FWork: TWindowWork;
    // The working copy given on the command line, until the window is up
    FFirstCopy: string;
    // Where on this computer a file was last saved, for one from the cloud
    FLastFolder: string;
    FColumnSplitter: TSplitter;
    FPatternsSide, FPiecesSide, FPropertiesSide, FFitSide, FProblemsSide, FRowParent, FGroupOuter: TWinControl;
    FNextRowTop: integer;
    FStatus: TStatusBar;
    FProblemsList: TProblemsPanel;
    FAssistant: TAssistantPanel;
    FSourceBox, FPieceBox: TListBox;
    FRemoveSourceButton, FBodySetButton, FBodyPatternSetButton: TButton;
    FBodyKindBox, FBodySizeBox: TComboBox;
    FBodySetLabel, FSelectionLabel: TLabel;
    FGapEdit, FLayerGapEdit: TFloatSpinEdit;
    // The selected piece's layer: only in a zone does it move the piece
    FLayerEdit: TSpinEdit;
    // Whether the selected piece keeps its starting shape in Blender
    FFrozenBox: TCheckBox;
    // How many times stiffer than its fabric the selected piece is
    FStrengthenEdit: TFloatSpinEdit;
    FPositionEdits, FRotationEdits: array[0..2] of TFloatSpinEdit;
    // The selected piece's zone, None first, and its settings there
    FZoneBox: TComboBox;
    FLevelEdit: TEdit;
    FLevelValue: TLabel;
    FAroundEdit, FSpinEdit, FClearanceEdit: TFloatSpinEdit;
    FGapBox, FWrapBox: TCheckBox;
    // The seams the selected piece can be aligned along, as listed
    FSeamBox: TListBox;
    FSeams: TSeamObjectArray;
    FAlignButton, FFoldButton: TButton;
    FArmsBox: TCheckBox;
    // The selected piece's edges, ticked when attached to the body
    FAttachBox: TCheckListBox;
    FAttachEdges: TStringArray;
    // What each line of the Pieces tab stands for
    FPieceCopies: TDrapePieceCopyArray;
    FCommands: TCommandSet;
    FSaveAction, FSaveAsAction, FUndoAction, FRedoAction, FReloadAction, FGuessAction, FFlipAction, FUnplaceAction,
    FPerspectiveAction, FBlenderAction, FAgainAction, FFitViewAction: TAction;
    FRecent: TRecentMenu;
    FWatch: TTimer;
    FAppLink: TAppLink;
    FRefreshing: boolean;
    // The Fit tab: a line on what it shows, a note when the drape has changed
    // since, and a group for each copy
    FFitHeader, FFitChanged: TLabel;
    FFitRows: TScrollBox;
    // The copy each Fit row is about, by its Tag: the drape's items move when
    // one is unplaced, so a row keeps its copy rather than its item
    FFitCopies: TDrapePieceCopyArray;
    // The result it was read from (none for a drape not saved) and its age,
    // and the drape's text then; a pattern reloaded since makes it out of date
    FFitFile: string;
    FFitAge: int64;
    FFitDrapeText: string;
    FFitReloaded, FFitShown: boolean;
    // The last result a fit view was saved of, and its age
    FKeptFitFile: string;
    FKeptFitAge: int64;
    FSaveFitButton: TButton;
    procedure BuildMenu;
    procedure BuildPatternsTab;
    procedure BuildPiecesTab;
    procedure BuildPropertiesTab;
    procedure BuildFitTab;
    // Reads the result of the drape's last export into the Fit tab
    procedure ReadFit;
    // The same when there is another since
    procedure ReadNewFit;
    procedure RefreshFitChanged;
    procedure RefreshFitView;
    function FitResultFile: string;
    procedure FitCopyClick(Sender: TObject);
    procedure PlaceRow(Row: TControl);
    procedure BeginGroup(const ACaption: string);
    procedure EndGroup;
    function AddLabel(const ACaption: string): TLabel;
    function AddButtonRow: TButtonRow;
    function AddButton(Row: TButtonRow; const ACaption: string; AHandler: TNotifyEvent): TButton;
    function AddSpin(const ACaption: string; AMin, AMax, AIncrement: double): TFloatSpinEdit;
    function ScrollingRows(Side: TWinControl): TScrollBox;
    procedure DocumentChanged(Sender: TObject);
    // A change over a file's limits, which the document has taken back
    procedure DocumentRefused(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
    procedure RefreshControls;
    procedure RefreshPatternsTab;
    procedure RefreshPiecesTab;
    procedure RefreshPropertiesTab;
    procedure RefreshProblems;
    procedure RefreshCommands;
    procedure ShowStatus(const AText: string);
    function SelectedCopy(out Copy: TDrapePieceCopy): boolean;
    function CopyCaption(const Copy: TDrapePieceCopy): string;
    procedure NewClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure SaveAsClick(Sender: TObject);
    procedure QuitClick(Sender: TObject);
    procedure UndoClick(Sender: TObject);
    procedure RedoClick(Sender: TObject);
    procedure PreferencesClick(Sender: TObject);
    function Connect: boolean;
    procedure PreferencesApplied(const Preferences: TPreferences);
    procedure BlenderClick(Sender: TObject);
    procedure AgainClick(Sender: TObject);
    procedure FitViewClick(Sender: TObject);
    procedure SaveFitViewClick(Sender: TObject);
    function MakeFitView(const Title: string; out ViewText: string): boolean;
    function WriteFitView(const ViewText: string): boolean;
    procedure FitViewKept(const Said: string);
    function SaveFitView: boolean;
    function ConfirmFitKept: boolean;
    procedure DrapeInBlenderFrom(FromResult: boolean);
    function CanDrapeAgain: boolean;
    procedure ZoomInClick(Sender: TObject);
    procedure ZoomOutClick(Sender: TObject);
    procedure FitClick(Sender: TObject);
    procedure ViewClick(Sender: TObject);
    procedure PerspectiveClick(Sender: TObject);
    procedure ReloadClick(Sender: TObject);
    procedure GuessClick(Sender: TObject);
    procedure FlipClick(Sender: TObject);
    procedure UnplaceClick(Sender: TObject);
    procedure AboutClick(Sender: TObject);
    procedure UserGuideClick(Sender: TObject);
    procedure AddSourceClick(Sender: TObject);
    procedure RemoveSourceClick(Sender: TObject);
    procedure BodyKindChange(Sender: TObject);
    procedure BodySetClick(Sender: TObject);
    procedure BodyPatternSetClick(Sender: TObject);
    procedure BodySizeChange(Sender: TObject);
    procedure ArmsChange(Sender: TObject);
    procedure AttachClickCheck(Sender: TObject);
    procedure GapChange(Sender: TObject);
    procedure LayerGapChange(Sender: TObject);
    procedure LayerChange(Sender: TObject);
    procedure FrozenChange(Sender: TObject);
    procedure StrengthenChange(Sender: TObject);
    procedure PieceBoxClick(Sender: TObject);
    procedure PieceBoxDoubleClick(Sender: TObject);
    procedure PlacementEditChange(Sender: TObject);
    procedure ZoneBoxChange(Sender: TObject);
    // Around, spin, clearance, the gap's tick, wrap, and the level once
    // its editing is done: the zone placed again with them
    procedure ZoneEditChange(Sender: TObject);
    procedure RefreshZoneGroup(Has: boolean);
    procedure AlignClick(Sender: TObject);
    procedure SeamBoxClick(Sender: TObject);
    procedure ProblemSelect(Sender: TObject; const Key: string);
    procedure ViewKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure TabsCollapsedChange(Sender: TObject);
    procedure WatchTick(Sender: TObject);
    function AppLinkMessage(const Method: string; Params: TJSONObject): boolean;
    procedure StartAppLink(Data: PtrInt);
    procedure CloseAsked(Sender: TObject; var CanClose: boolean);
    function ConfirmDiscard: boolean;
    procedure OpenPath(const Path: string);
    procedure OpenExampleChosen(Sender: TObject; const Example: TExample);
    procedure RecentOpen(Sender: TObject; const FileName: string);
    function SaveTo(const FileName: string): boolean;
    function Save: boolean;
    function SaveAs: boolean;
    procedure CreateCloud;
    procedure ShowHost;
    // Tells the Cloud and Claude tabs whether they are open
    procedure ShowCloudTab;
    procedure SetUpAssistant(OnCloud: boolean);
    procedure AskClaudeClick(Sender: TObject);
    procedure AssistantSettingsClick(Sender: TObject);
    procedure AssistantThroughChanged(Sender: TObject);
    procedure SideTabChange(Sender: TObject);
    function CloudReady(Waiting: boolean): boolean;
    procedure CloudOpening;
    procedure ShowOpened;
    procedure OpenCloudTab;
    procedure CloudAccount;
    procedure OpenFirstCopy(Data: PtrInt);
    function DisplayName: string;
    procedure SuggestFile(Dialog: TSaveDialog; const Suggested: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

resourcestring
  rsDrapeTitle = 'OpenSloper Drape';
  rsDrapeTitleFile = '%s%s - OpenSloper Drape';
  rsAboutSummary = 'Placing pattern pieces on a body, for draping in Blender.';
  rsMenuFile = '&File';
  rsMenuNew = '&New from Pattern...';
  rsMenuOpen = '&Open...';
  rsMenuSave = '&Save';
  rsMenuSaveAs = 'Save &As...';
  rsMenuQuit = '&Quit';
  rsMenuBlender = '&Drape in Blender...';
  rsMenuAgain = 'Drape A&gain from Result';
  rsMenuFitView = 'Export &Fit View...';
  rsFilterFitView = 'Fit views (*.fitview.json)|*.fitview.json';
  rsFitViewTitle = 'Export Fit View';
  rsFitViewBody = 'Include the body in the fit view?' + LineEnding + LineEnding +
    'The body is made from the drape''s measurements. Leave it out when they are a client''s and the view is to be ' +
    'shared.';
  rsFitViewInclude = 'Include';
  rsFitViewLeaveOut = 'Leave Out';
  rsFitViewCancel = 'Cancel';
  rsFitViewWritten = 'Wrote %s, to open in the web drape viewer';
  rsFitViewFailed = 'The fit view could not be written: %s';
  rsSaveFitView = 'Save fit view…';
  rsSaveFitViewHint = 'Saves what the Fit tab shows beside the drape in cloud storage, for the web drape viewer';
  rsSaveFitViewTitle = 'Save Fit View';
  rsFitNotKept = 'The fit of %s has not been saved. What Blender made is not kept in cloud storage and goes when the drape ' +
    'is closed. Save its fit view, to look at in the web drape viewer?';
  rsFitNotKeptSave = 'Save fit view';
  rsFitNotKeptClose = 'Close';
  rsAgainTitle = 'Drape Again from Result';
  rsAgainCannot = '%s.' + LineEnding + LineEnding + 'Drape it in Blender from the placements?';
  rsAgainDrape = 'Drape';
  rsAgainCancel = 'Cancel';
  rsAgainStarted = 'Each piece starts where the last drape left it';
  rsBlenderNotFound = 'Blender was not found, so the files for it were written but not draped: %s. Install Blender %s, ' +
    'or choose its program in Edit -> Preferences -> Drape.';
  // The drape is in cloud storage, and its files here do not last
  rsBlenderNotFoundCloud = 'Blender was not found, so the drape was not made. Install Blender %s, or choose its program in ' +
    'Edit -> Preferences -> Drape.';
  rsBlenderExportFailed = 'The files for Blender could not be written: %s';
  rsBlenderNoScript = 'The Blender script is missing from the program''s data folder; reinstall OpenSloper.';
  rsMenuEdit = '&Edit';
  rsMenuUndo = '&Undo';
  rsMenuUndoNamed = '&Undo %s';
  rsMenuRedo = '&Redo';
  rsMenuPreferences = 'Pre&ferences...';
  rsMenuView = '&View';
  rsMenuZoomIn = 'Zoom &In';
  rsMenuZoomOut = 'Zoom &Out';
  rsMenuFit = '&Fit Body';
  rsMenuFront = 'F&ront';
  rsMenuBack = '&Back';
  rsMenuLeft = '&Left Side';
  rsMenuRight = 'Ri&ght Side';
  rsMenuTop = '&Top';
  rsMenuThreeQuarter = 'Three-&Quarter';
  rsMenuPerspective = '&Perspective';
  rsMenuReload = 'Re&load Patterns';
  rsMenuPieces = '&Pieces';
  rsMenuGuess = '&Guess Placements';
  rsMenuFlip = '&Flip';
  rsMenuUnplace = '&Unplace';
  rsMenuHelp = '&Help';
  rsMenuUserGuide = '&User Guide';
  rsMenuAbout = '&About %s';
  rsTabPatterns = 'Patterns';
  rsTabPieces = 'Pieces';
  rsTabProperties = 'Properties';
  rsTabFit = 'Fit';
  rsFitHint = 'Stretch is in percent beyond the drafted size. Ease is how far the cloth is from the body, below 0 inside ' +
    'it. Click a piece to select it.';
  rsFitNotSaved = 'Save the drape and drape it in Blender to see how it fits.';
  rsFitChanged = 'The drape or its patterns have changed since. Drape it in Blender again to see how it fits now.';
  rsTabClaude = 'Claude';
  rsTabProblems = 'Problems';
  rsTabProblemsCount = 'Problems (%d)';
  rsPatternsLabel = 'Patterns';
  rsAddPattern = 'Add Pattern...';
  rsRemovePattern = 'Remove Pattern';
  rsBodyGroup = 'Body';
  rsBodyFigure = 'Figure';
  rsBodyNone = 'No body';
  rsBodySet = 'Measurements:';
  rsBodySetOfPattern = 'The first pattern''s';
  rsBodyChooseSet = 'Choose Measurements...';
  rsBodyPatternSet = 'Use the First Pattern''s';
  rsBodySize = 'Size:';
  rsBodySizeOfPattern = '(the pattern''s)';
  rsGap = 'Gap (mm):';
  rsLayerGap = 'Layer gap (mm):';
  rsArms = 'Arms';
  rsArmsChange = 'Change Arms';
  rsAttachGroup = 'Attached to the body';
  rsAttachHint = 'Ticked edges are held to the body in Blender, as a waist, or where they are placed when there is no body';
  rsAttachNone = 'Select a placed piece to attach its edges';
  rsAttachChange = 'Attach Edge';
  rsDetachChange = 'Let Go of Edge';
  rsPiecesHint = 'Double-click a piece that is not placed to place it by a guess';
  rsPlaced = '%s';
  rsNotPlaced = '%s - not placed';
  rsNothingSelected = 'Select a piece in the view or on the Pieces tab';
  rsZoneGroup = 'Zone of the body';
  rsZoneNone = 'None: placed freely';
  rsZoneTorsoFront = 'Torso front';
  rsZoneTorsoBack = 'Torso back';
  rsZoneTorsoLeft = 'Torso left';
  rsZoneTorsoRight = 'Torso right';
  rsZoneArmLeftFront = 'Left arm front';
  rsZoneArmLeftBack = 'Left arm back';
  rsZoneArmRightFront = 'Right arm front';
  rsZoneArmRightBack = 'Right arm back';
  rsZoneLegLeftFront = 'Left leg front';
  rsZoneLegLeftBack = 'Left leg back';
  rsZoneLegRightFront = 'Right leg front';
  rsZoneLegRightBack = 'Right leg back';
  rsZoneLevel = 'Level (mm), a formula such as #waist - 50:';
  rsZoneLevelValue = '%s mm';
  rsZoneAround = 'Round the body (degrees):';
  rsZoneSpin = 'Spin in its own plane (degrees):';
  rsZoneClearance = 'Clearance (mm):';
  rsZoneUseGap = 'The drape''s gap';
  rsZoneWrap = 'Wrap round the body';
  rsZoneChange = 'Change Zone';
  rsClothGroup = 'Cloth';
  rsLayer = 'Layer, 0 next to the body (in a zone only):';
  rsLayerChange = 'Change Layer';
  rsFrozen = 'Frozen: keeps its shape';
  rsFrozenChange = 'Freeze Piece';
  rsThawChange = 'Unfreeze Piece';
  rsStrengthen = 'Strengthen, times the fabric''s stiffness:';
  rsStrengthenChange = 'Strengthen Piece';
  rsPosition = 'Position (mm)';
  rsRotation = 'Turn (degrees)';
  rsAxisX = 'X, to the body''s left:';
  rsAxisY = 'Y, towards the back:';
  rsAxisZ = 'Z, up:';
  rsTurnX = 'About X, first:';
  rsTurnY = 'About Y:';
  rsTurnZ = 'About Z, last:';
  rsSeamsGroup = 'Seams to placed pieces';
  rsSeamsNone = 'No seam joins this piece to a placed one';
  rsAlignToSeam = 'Align to Seam';
  rsFoldOverSeam = 'Fold Over Seam';
  rsAlignChange = 'Align to Seam';
  rsCopyCaption = '%s, %s (copy %d of %d)';
  rsCopyCaptionOne = '%s, %s';
  rsNoProblems = 'No problems';
  rsProblemCount = 'Problems: %d';
  rsProblemsHint = 'Click to list the problems';
  rsReloaded = '%s changed on disk, so it was read again';
  rsGuessed = 'Placed %d pieces';
  rsNothingToGuess = 'Every piece is placed';
  rsFilterDrape = 'Drape files (*.sdrape)|*.sdrape';
  rsFilterOpen = 'Drape files and patterns (*.sdrape;*.sloper)|*.sdrape;*.sloper';
  rsFilterPattern = 'Patterns (*.sloper)|*.sloper';
  rsFilterMeasurements = 'Measurements (*.slm)|*.slm';
  rsAddPatternChange = 'Add Pattern';
  rsRemovePatternChange = 'Remove Pattern';
  rsBodyChange = 'Change Body';
  rsGapChange = 'Change Gap';
  rsLayerGapChange = 'Change Layer Gap';
  rsPlaceChange = 'Place Piece';
  rsGuessChange = 'Guess Placements';
  rsFlipChange = 'Flip Piece';
  rsUnplaceChange = 'Unplace Piece';

implementation

uses
  Sloper.Editor.Captions, LCLType, Graphics, Math, StrUtils, Sloper.Core.Version, Sloper.Core.Geometry3, Sloper.Core.Piece, Sloper.Core.RecentFiles,
  Sloper.Core.IconSet, Sloper.Core.JSON, Sloper.UI.About, Sloper.UI.Help, Sloper.UI.Preferences,
  Sloper.API.Endpoint, Sloper.Core.DrapeMesh, Sloper.Core.AppPaths, Sloper.Output.DrapeExport, Sloper.Output.BlenderRun,
  Sloper.Drape.BlenderDialog, Sloper.UI.AssistantHosts, Sloper.Core.BodyForm, Sloper.Core.FileLimits, Sloper.Core.FitView,
  Sloper.UI.SpinFields, Sloper.Net.Host, Sloper.Net.CloudFiles, Sloper.UI.CloudPrompts, Sloper.UI.DocumentCloud;

const
  SIDE_WIDTH96 = 490;
  SIDE_ROW_STEP = 100;
  LIST_HEIGHT = 110;
  PANEL_PROBLEMS = 0;
  PANEL_MESSAGE = 1;
  PROBLEMS_PANEL_WIDTH96 = 150;
  PANEL_PADDING96 = 16;
  MIN_MESSAGE_WIDTH = 50;
  WATCH_MILLISECONDS = 1000;
  PATTERN_EXTENSION = '.sloper';
  MODIFIED_MARK: array[boolean] of string = ('', '*');
  PROBLEMS_SECTION = 'problems';
  PATTERNS_SECTION = 'patterns';
  PROPERTIES_SECTION = 'properties';
  CLAUDE_SECTION = 'claude';
  FIT_SECTION = 'fit';
  // A problem's key in the Problems tab: the item it is about, by index
  ITEM_KEY = 'item:';
  // Fields: how far a position may go (mm), and the decimals shown
  MAX_POSITION = 5000;
  POSITION_STEP = 5;
  TURN_STEP = 5;
  FIELD_DECIMALS = 1;
  MAX_GAP = 500;
  // A step in a field joins the last one with the same key
  PLACEMENT_MERGE_KEY = 'placement';
  ZONE_MERGE_KEY = 'zone';
  ZONE_CAPTIONS: array[TBodyZone] of string = (rsZoneTorsoFront, rsZoneTorsoBack, rsZoneTorsoLeft, rsZoneTorsoRight, rsZoneArmLeftFront,
    rsZoneArmLeftBack, rsZoneArmRightFront, rsZoneArmRightBack, rsZoneLegLeftFront, rsZoneLegLeftBack, rsZoneLegRightFront,
    rsZoneLegRightBack);
  // How far out from the body a zone's own clearance may be (mm)
  MAX_CLEARANCE = 500;
  GAP_MERGE_KEY = 'gap';
  LAYER_GAP_MERGE_KEY = 'layerGap';
  LAYER_MERGE_KEY = 'layer';
  STRENGTHEN_MERGE_KEY = 'strengthen';
  STRENGTHEN_STEP = 0.5;
  HALF_TURN = 180;
  WHEEL_ZOOM_STEP = 1.25;
  BODY_KIND_ITEMS: array[TDrapeBodyKind] of string = (rsBodyFigure, rsBodyNone);
  VIEW_CAPTIONS: array[TDrapeView] of string = (rsMenuFront, rsMenuBack, rsMenuLeft, rsMenuRight, rsMenuTop, rsMenuThreeQuarter);

constructor TDrapeForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  Caption := rsDrapeTitle;
  Width := 1100;
  Height := 750;
  Position := poScreenCenter;
  OnCloseQuery := @CloseAsked;
  FDocument := TDrapeDocument.Create;
  FDocument.OnChange := @DocumentChanged;
  FDocument.OnRefused := @DocumentRefused;
  BuildMenu;
  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.SimplePanel := False;
  FStatus.Panels.Add;
  FStatus.Panels.Add;
  FStatus.Panels[PANEL_MESSAGE].Width := MIN_MESSAGE_WIDTH;
  FTabs := TSideTabs.Create(Self);
  FTabs.Parent := Self;
  FTabs.Align := alRight;
  FTabs.Width := Scale96ToForm(SIDE_WIDTH96);
  FColumnSplitter := TSplitter.Create(Self);
  FColumnSplitter.Parent := Self;
  FColumnSplitter.Align := alRight;
  FColumnSplitter.Left := FTabs.Left - FColumnSplitter.Width;
  FTabs.OnCollapsedChange := @TabsCollapsedChange;
  FCloudFiles := TCloudBrowser.Create(Self);
  FCloudFiles.Parent := FTabs.AddSection(CLOUD_SECTION, rsIconTabCloud, aiCloudTab);
  FCloudFiles.Align := alClient;
  FExamples := TExamplesPanel.Create(Self);
  FExamples.Parent := FTabs.AddSection(EXAMPLES_SECTION, rsIconTabExamples, aiExamplesTab);
  FExamples.Align := alClient;
  FExamples.SetExamples(DrapeExamples, rsDrapeExamplesHint);
  FExamples.OnOpenExample := @OpenExampleChosen;
  CreateCloud;
  FPatternsSide := FTabs.AddSection(PATTERNS_SECTION, rsTabPatterns, aiPatternsTab);
  FPiecesSide := FTabs.AddSection('pieces', rsTabPieces, aiPiecesTab);
  FPropertiesSide := FTabs.AddSection(PROPERTIES_SECTION, rsTabProperties, aiPropertiesTab);
  FFitSide := FTabs.AddSection(FIT_SECTION, rsTabFit, aiFitMap);
  FAssistant := TAssistantPanel.Create(Self);
  FAssistant.Parent := FTabs.AddSection(CLAUDE_SECTION, rsTabClaude, aiClaudeTab);
  FAssistant.Align := alClient;
  FAssistant.Host := TDrapeAssistantHost.Create(FDocument);
  FAssistant.OnSetUp := @SetUpAssistant;
  FAssistant.OnThroughChanged := @AssistantThroughChanged;
  FProblemsSide := FTabs.AddSection(PROBLEMS_SECTION, rsTabProblems, aiProblems, True);
  FProblemsList := TProblemsPanel.Create(Self);
  FProblemsList.Parent := FProblemsSide;
  FProblemsList.Align := alClient;
  FProblemsList.OnSelect := @ProblemSelect;
  FView := TDrapeCanvas.Create(Self);
  FView.Parent := Self;
  FView.Align := alClient;
  FView.Document := FDocument;
  FView.OnSelectionChange := @SelectionChanged;
  FView.OnKeyDown := @ViewKeyDown;
  FRowParent := ScrollingRows(FPatternsSide);
  BuildPatternsTab;
  FRowParent := FPiecesSide;
  BuildPiecesTab;
  FRowParent := ScrollingRows(FPropertiesSide);
  BuildPropertiesTab;
  BuildFitTab;
  StartSideTabs(FTabs, FCloudFiles, FExamples, UserDrapeTab, PATTERNS_SECTION);
  ShowHost;
  FDocument.NewEmpty;
  ReadFit;
  FWatch := TTimer.Create(Self);
  FWatch.Interval := WATCH_MILLISECONDS;
  FWatch.OnTimer := @WatchTick;
  if (ParamCount >= 1) and InCloudFolder(ParamStr(1)) then
  begin
    FFirstCopy := ParamStr(1);
    Application.QueueAsyncCall(@OpenFirstCopy, 0);
  end
  else if (ParamCount >= 1) and FileExists(ParamStr(1)) then
    OpenPath(ParamStr(1));
  Application.QueueAsyncCall(@StartAppLink, 0);
  FWork.Offer;
end;

// Once the message loop runs and the window is up, so that the listener's
// thread does not start while Qt is still setting the window up
procedure TDrapeForm.StartAppLink(Data: PtrInt);
var
  Reason: string;
begin
  FAppLink := TAppLink.Start(DRAPE_KIND, @AppLinkMessage, True, Reason);
end;

destructor TDrapeForm.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  FreeAndNil(FAppLink);
  // Stops a question in progress, which works on the document
  FAssistant.Host := nil;
  // The view reads the document while it goes
  FView.Document := nil;
  FreeAndNil(FWork);
  FreeAndNil(FVersions);
  FreeAndNil(FCloudTab);
  FreeAndNil(FCloud);
  FreeAndNil(FDocument);
  inherited Destroy;
end;

procedure TDrapeForm.BuildMenu;
var
  Bar: TMainMenu;

  function AddMenu(const ACaption: string): TMenuItem;
  begin
    Result := TMenuItem.Create(Bar);
    Result.Caption := ACaption;
    Bar.Items.Add(Result);
  end;

  // A menu command with no icon
  function Plain(AAction: TAction): TAction;
  begin
    AAction.ImageIndex := -1;
    Result := AAction;
  end;

var
  Group, OpenItem: TMenuItem;
  NewAction, OpenAction, ZoomInAction, ZoomOutAction, FitAction: TAction;
  View: TDrapeView;
begin
  Bar := TMainMenu.Create(Self);
  Menu := Bar;
  FCommands := TCommandSet.Create(Self, Bar);
  NewAction := FCommands.NewAction(rsMenuNew, aiNew, @NewClick, CommandShortCut(kcNew));
  OpenAction := FCommands.NewAction(rsMenuOpen, aiOpen, @OpenClick, CommandShortCut(kcOpen));
  FSaveAction := FCommands.NewAction(rsMenuSave, aiSave, @SaveClick, CommandShortCut(kcSave));
  FSaveAsAction := FCommands.NewAction(rsMenuSaveAs, aiSaveAs, @SaveAsClick, CommandShortCut(kcSaveAs));
  FUndoAction := FCommands.NewAction(rsMenuUndo, aiUndo, @UndoClick, CommandShortCut(kcUndo));
  FRedoAction := FCommands.NewAction(rsMenuRedo, aiRedo, @RedoClick, CommandShortCut(kcRedo));
  ZoomInAction := FCommands.NewAction(rsMenuZoomIn, aiZoomIn, @ZoomInClick, CommandShortCut(kcZoomIn));
  ZoomOutAction := FCommands.NewAction(rsMenuZoomOut, aiZoomOut, @ZoomOutClick, CommandShortCut(kcZoomOut));
  FitAction := FCommands.NewAction(rsMenuFit, aiFit, @FitClick, CommandShortCut(kcFit));
  FReloadAction := FCommands.NewAction(rsMenuReload, aiReload, @ReloadClick, CommandShortCut(kcReload));
  FGuessAction := FCommands.NewAction(rsMenuGuess, aiWand, @GuessClick, CommandShortCut(kcGuessPlacements));
  FFlipAction := FCommands.NewAction(rsMenuFlip, aiMirror, @FlipClick);
  FUnplaceAction := FCommands.NewAction(rsMenuUnplace, aiDelete, @UnplaceClick);
  FBlenderAction := FCommands.NewAction(rsMenuBlender, aiDrape, @BlenderClick);
  FAgainAction := FCommands.NewAction(rsMenuAgain, Low(TAppIcon), @AgainClick);
  FFitViewAction := FCommands.NewAction(rsMenuFitView, Low(TAppIcon), @FitViewClick);

  Group := AddMenu(rsMenuFile);
  FCommands.AddMenuItem(Group, NewAction);
  OpenItem := FCommands.AddMenuItem(Group, OpenAction);
  FRecent := TRecentMenu.Create(Self, Group, OpenItem, rlDrapes, @RecentOpen);
  FCommands.AddMenuItem(Group, FSaveAction);
  FCommands.AddMenuItem(Group, FSaveAsAction);
  Group.AddSeparator;
  FCommands.AddMenuItem(Group, FBlenderAction);
  FCommands.AddMenuItem(Group, Plain(FAgainAction));
  FCommands.AddMenuItem(Group, Plain(FFitViewAction));
  Group.AddSeparator;
  FCommands.AddMenuItem(Group, FCommands.NewAction(rsMenuQuit, aiQuit, @QuitClick, CommandShortCut(kcQuit)));
  Group := AddMenu(rsMenuEdit);
  FCommands.AddMenuItem(Group, FUndoAction);
  FCommands.AddMenuItem(Group, FRedoAction);
  Group.AddSeparator;
  FCommands.AddMenuItem(Group, FCommands.NewAction(rsMenuPreferences, aiPreferences, @PreferencesClick, CommandShortCut(kcPreferences)));
  Group := AddMenu(rsMenuView);
  FCommands.AddMenuItem(Group, ZoomInAction);
  FCommands.AddMenuItem(Group, ZoomOutAction);
  FCommands.AddMenuItem(Group, FitAction);
  Group.AddSeparator;
  for View := Low(TDrapeView) to High(TDrapeView) do
    FCommands.AddMenuItem(Group, Plain(FCommands.NewAction(VIEW_CAPTIONS[View], Low(TAppIcon), @ViewClick, 0, Ord(View))));
  FPerspectiveAction := Plain(FCommands.NewAction(rsMenuPerspective, Low(TAppIcon), @PerspectiveClick));
  FPerspectiveAction.AutoCheck := True;
  FCommands.AddMenuItem(Group, FPerspectiveAction);
  Group.AddSeparator;
  FCommands.AddMenuItem(Group, FReloadAction);
  Group := AddMenu(rsMenuPieces);
  FCommands.AddMenuItem(Group, FGuessAction);
  FCommands.AddMenuItem(Group, FFlipAction);
  FCommands.AddMenuItem(Group, FUnplaceAction);
  AddAssistantItems(FCommands, AddMenu(rsMenuAssistance), @AskClaudeClick, @AssistantSettingsClick);
  Group := AddMenu(rsMenuHelp);
  FCommands.AddMenuItem(Group, FCommands.NewAction(rsMenuUserGuide, aiUserGuide, @UserGuideClick));
  FCommands.AddMenuItem(Group, FCommands.NewAction(Format(rsMenuAbout, [rsDrapeTitle]), aiAbout, @AboutClick));

  FCommands.AddButton(NewAction);
  FCommands.AddButton(OpenAction);
  FCommands.AddButton(FSaveAction);
  FCommands.AddDivider;
  FCommands.AddButton(FUndoAction);
  FCommands.AddButton(FRedoAction);
  FCommands.AddDivider;
  FCommands.AddButton(ZoomInAction);
  FCommands.AddButton(ZoomOutAction);
  FCommands.AddButton(FitAction);
  FCommands.AddButton(FReloadAction);
  FCommands.AddDivider;
  FCommands.AddButton(FGuessAction);
  FCommands.AddButton(FFlipAction);
  FCommands.AddButton(FUnplaceAction);
  FCommands.AddDivider;
  FCommands.AddButton(FBlenderAction);
end;

function TDrapeForm.ScrollingRows(Side: TWinControl): TScrollBox;
begin
  Result := TScrollBox.Create(Self);
  Result.Parent := Side;
  Result.Align := alClient;
  Result.BorderStyle := bsNone;
  Result.HorzScrollBar.Visible := False;
end;

procedure TDrapeForm.PlaceRow(Row: TControl);
begin
  Inc(FNextRowTop, SIDE_ROW_STEP);
  Row.Top := FNextRowTop;
  Row.Align := alTop;
  Row.BorderSpacing.Left := ControlGap;
  Row.BorderSpacing.Right := ControlGap;
  Row.BorderSpacing.Top := ControlGap;
  Row.Parent := FRowParent;
end;

procedure TDrapeForm.BeginGroup(const ACaption: string);
var
  Group: TGroupBox;
begin
  EndGroup;
  Group := TGroupBox.Create(Self);
  Group.Caption := ACaption;
  Group.AutoSize := True;
  PlaceRow(Group);
  SpaceChildren(Group);
  FGroupOuter := FRowParent;
  FRowParent := Group;
end;

procedure TDrapeForm.EndGroup;
begin
  if Assigned(FGroupOuter) then
    FRowParent := FGroupOuter;
  FGroupOuter := nil;
end;

function TDrapeForm.AddLabel(const ACaption: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Caption := ACaption;
  Result.WordWrap := True;
  Result.BorderSpacing.Top := ControlGap;
  PlaceRow(Result);
end;

// A group of buttons from the left, the next row of the tab
function TDrapeForm.AddButtonRow: TButtonRow;
begin
  Result := TButtonRow.Create(Self);
  PlaceRow(Result);
end;

function TDrapeForm.AddButton(Row: TButtonRow; const ACaption: string; AHandler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Caption := ACaption;
  Result.AutoSize := True;
  Result.OnClick := AHandler;
  Result.Parent := Row;
end;

function TDrapeForm.AddSpin(const ACaption: string; AMin, AMax, AIncrement: double): TFloatSpinEdit;
begin
  AddLabel(ACaption);
  Result := TFloatSpinEdit.Create(Self);
  PlaceRow(Result);
  Result.DecimalPlaces := FIELD_DECIMALS;
  Result.MinValue := AMin;
  Result.MaxValue := AMax;
  Result.Increment := AIncrement;
end;

procedure TDrapeForm.BuildPatternsTab;
var
  Kind: TDrapeBodyKind;
  Row: TButtonRow;
begin
  BeginGroup(rsPatternsLabel);
  FSourceBox := TListBox.Create(Self);
  PlaceRow(FSourceBox);
  FSourceBox.Height := LIST_HEIGHT;
  Row := AddButtonRow;
  AddButton(Row, rsAddPattern, @AddSourceClick);
  FRemoveSourceButton := AddButton(Row, rsRemovePattern, @RemoveSourceClick);
  BeginGroup(rsBodyGroup);
  FBodyKindBox := TComboBox.Create(Self);
  PlaceRow(FBodyKindBox);
  FBodyKindBox.Style := csDropDownList;
  for Kind := Low(TDrapeBodyKind) to High(TDrapeBodyKind) do
    FBodyKindBox.Items.Add(BODY_KIND_ITEMS[Kind]);
  FBodyKindBox.OnChange := @BodyKindChange;
  AddLabel(rsBodySet);
  FBodySetLabel := AddLabel('');
  Row := AddButtonRow;
  FBodySetButton := AddButton(Row, rsBodyChooseSet, @BodySetClick);
  FBodyPatternSetButton := AddButton(Row, rsBodyPatternSet, @BodyPatternSetClick);
  AddLabel(rsBodySize);
  FBodySizeBox := TComboBox.Create(Self);
  PlaceRow(FBodySizeBox);
  FBodySizeBox.Style := csDropDownList;
  FBodySizeBox.OnChange := @BodySizeChange;
  FArmsBox := TCheckBox.Create(Self);
  FArmsBox.Caption := rsArms;
  FArmsBox.BorderSpacing.Top := ControlGap;
  PlaceRow(FArmsBox);
  FArmsBox.OnChange := @ArmsChange;
  FGapEdit := AddSpin(rsGap, 0, MAX_GAP, 1);
  FGapEdit.OnChange := @GapChange;
  FLayerGapEdit := AddSpin(rsLayerGap, 0, MAX_GAP, 1);
  FLayerGapEdit.OnChange := @LayerGapChange;
  EndGroup;
end;

procedure TDrapeForm.BuildPiecesTab;
var
  Advice: TLabel;
begin
  Advice := TLabel.Create(Self);
  Advice.Parent := FPiecesSide;
  Advice.Align := alTop;
  Advice.WordWrap := True;
  Advice.Caption := rsPiecesHint;
  Advice.BorderSpacing.Around := ControlGap;
  FPieceBox := TListBox.Create(Self);
  FPieceBox.Parent := FPiecesSide;
  FPieceBox.Align := alClient;
  FPieceBox.BorderSpacing.Around := ControlGap;
  FPieceBox.OnClick := @PieceBoxClick;
  FPieceBox.OnDblClick := @PieceBoxDoubleClick;
end;

procedure TDrapeForm.BuildPropertiesTab;
const
  AXIS_CAPTIONS: array[0..2] of string = (rsAxisX, rsAxisY, rsAxisZ);
  TURN_CAPTIONS: array[0..2] of string = (rsTurnX, rsTurnY, rsTurnZ);
var
  Axis: integer;
  Row: TButtonRow;
  Zone: TBodyZone;
begin
  FSelectionLabel := AddLabel(rsNothingSelected);
  BeginGroup(rsZoneGroup);
  FZoneBox := TComboBox.Create(Self);
  PlaceRow(FZoneBox);
  FZoneBox.Style := csDropDownList;
  FZoneBox.Items.Add(rsZoneNone);
  for Zone in TBodyZone do
    FZoneBox.Items.Add(ZONE_CAPTIONS[Zone]);
  FZoneBox.OnChange := @ZoneBoxChange;
  FLevelEdit := TEdit.Create(Self);
  AddLabel(rsZoneLevel);
  PlaceRow(FLevelEdit);
  // As long as a drape file may hold
  FLevelEdit.MaxLength := FORMULA_MAX_LENGTH;
  FLevelEdit.OnEditingDone := @ZoneEditChange;
  FLevelValue := AddLabel('');
  FAroundEdit := AddSpin(rsZoneAround, -HALF_TURN, HALF_TURN, TURN_STEP);
  FAroundEdit.OnChange := @ZoneEditChange;
  FSpinEdit := AddSpin(rsZoneSpin, -HALF_TURN, HALF_TURN, TURN_STEP);
  FSpinEdit.OnChange := @ZoneEditChange;
  FClearanceEdit := AddSpin(rsZoneClearance, 0, MAX_CLEARANCE, 1);
  FClearanceEdit.OnChange := @ZoneEditChange;
  FGapBox := TCheckBox.Create(Self);
  FGapBox.Caption := rsZoneUseGap;
  PlaceRow(FGapBox);
  FGapBox.OnChange := @ZoneEditChange;
  FWrapBox := TCheckBox.Create(Self);
  FWrapBox.Caption := rsZoneWrap;
  FWrapBox.BorderSpacing.Top := ControlGap;
  PlaceRow(FWrapBox);
  FWrapBox.OnChange := @ZoneEditChange;
  BeginGroup(rsClothGroup);
  AddLabel(rsLayer);
  FLayerEdit := TSpinEdit.Create(Self);
  PlaceRow(FLayerEdit);
  FLayerEdit.MinValue := 0;
  FLayerEdit.MaxValue := DRAPE_MAX_LAYER;
  FLayerEdit.OnChange := @LayerChange;
  FFrozenBox := TCheckBox.Create(Self);
  FFrozenBox.Caption := rsFrozen;
  FFrozenBox.BorderSpacing.Top := ControlGap;
  PlaceRow(FFrozenBox);
  FFrozenBox.OnChange := @FrozenChange;
  FStrengthenEdit := AddSpin(rsStrengthen, DEFAULT_STRENGTHEN, DRAPE_MAX_STRENGTHEN, STRENGTHEN_STEP);
  FStrengthenEdit.OnChange := @StrengthenChange;
  BeginGroup(rsPosition);
  for Axis := 0 to 2 do
  begin
    FPositionEdits[Axis] := AddSpin(AXIS_CAPTIONS[Axis], -MAX_POSITION, MAX_POSITION, POSITION_STEP);
    FPositionEdits[Axis].OnChange := @PlacementEditChange;
  end;
  BeginGroup(rsRotation);
  for Axis := 0 to 2 do
  begin
    FRotationEdits[Axis] := AddSpin(TURN_CAPTIONS[Axis], -HALF_TURN, HALF_TURN, TURN_STEP);
    FRotationEdits[Axis].OnChange := @PlacementEditChange;
  end;
  BeginGroup(rsSeamsGroup);
  FSeamBox := TListBox.Create(Self);
  PlaceRow(FSeamBox);
  FSeamBox.Height := LIST_HEIGHT;
  FSeamBox.OnClick := @SeamBoxClick;
  FSeamBox.OnDblClick := @AlignClick;
  Row := AddButtonRow;
  FAlignButton := AddButton(Row, rsAlignToSeam, @AlignClick);
  FFoldButton := AddButton(Row, rsFoldOverSeam, @AlignClick);
  FFoldButton.Tag := 1;
  BeginGroup(rsAttachGroup);
  AddLabel(rsAttachHint);
  FAttachBox := TCheckListBox.Create(Self);
  PlaceRow(FAttachBox);
  FAttachBox.Height := LIST_HEIGHT;
  FAttachBox.OnClickCheck := @AttachClickCheck;
  EndGroup;
end;

procedure TDrapeForm.BuildFitTab;
var
  Advice: TLabel;
begin
  Advice := TLabel.Create(Self);
  Advice.Parent := FFitSide;
  Advice.Align := alTop;
  Advice.WordWrap := True;
  Advice.Caption := rsFitHint;
  Advice.BorderSpacing.Around := ControlGap;
  FFitHeader := TLabel.Create(Self);
  FFitHeader.Top := Advice.Top + Advice.Height;
  FFitHeader.Parent := FFitSide;
  FFitHeader.Align := alTop;
  FFitHeader.WordWrap := True;
  FFitHeader.BorderSpacing.Around := ControlGap;
  FFitChanged := TLabel.Create(Self);
  FFitChanged.Top := FFitHeader.Top + FFitHeader.Height;
  FFitChanged.Parent := FFitSide;
  FFitChanged.Align := alTop;
  FFitChanged.WordWrap := True;
  FFitChanged.Caption := rsFitChanged;
  FFitChanged.Font.Style := [fsBold];
  FFitChanged.BorderSpacing.Around := ControlGap;
  FFitChanged.Visible := False;
  FFitRows := ScrollingRows(FFitSide);
end;

function TDrapeForm.FitResultFile: string;
begin
  Result := '';
  if FDocument.Drape.FileName <> '' then
    Result := DrapeExportFiles(DrapeExportTarget(FDocument.Drape.FileName)).Draped;
end;

procedure TDrapeForm.ReadFit;
var
  Report: TDrapeFitReport;
  Copy: TDrapeFitCopy;
  Err: string;
  Read: boolean;
  Outer: TWinControl;
  Row, Child: TControl;
  Lines: TLabel;
begin
  // The form owns the rows, so each is freed here, a group's label first
  while FFitRows.ControlCount > 0 do
  begin
    Row := FFitRows.Controls[FFitRows.ControlCount - 1];
    if Row is TWinControl then
      while TWinControl(Row).ControlCount > 0 do
      begin
        Child := TWinControl(Row).Controls[0];
        FreeAndNil(Child);
      end;
    FreeAndNil(Row);
  end;
  FFitCopies := nil;
  FFitFile := FitResultFile;
  FFitAge := FileAge(FFitFile);
  FFitDrapeText := FDocument.Drape.SaveToText;
  FFitReloaded := False;
  FFitShown := False;
  if FFitFile = '' then
    FFitHeader.Caption := rsFitNotSaved
  else
  begin
    Screen.BeginWaitCursor;
    try
      Read := DrapeFitReport(FDocument.Drape, DrapeExportTarget(FDocument.Drape.FileName), Report, Err);
    finally
      Screen.EndWaitCursor;
    end;
    if not Read then
      FFitHeader.Caption := Err
    else
    begin
      FFitHeader.Caption := DrapeFitFrameText(Report);
      FFitShown := True;
      Outer := FRowParent;
      FRowParent := FFitRows;
      try
        for Copy in Report.Copies do
        begin
          BeginGroup(Copy.Name);
          Insert(FDocument.Drape.Items[Copy.Item].Piece, FFitCopies, Length(FFitCopies));
          FRowParent.Tag := High(FFitCopies);
          TGroupBox(FRowParent).OnClick := @FitCopyClick;
          TGroupBox(FRowParent).Cursor := crHandPoint;
          Lines := AddLabel(string.Join(LineEnding, DrapeFitCopyLines(Copy)));
          Lines.Tag := High(FFitCopies);
          Lines.OnClick := @FitCopyClick;
          Lines.Cursor := crHandPoint;
          EndGroup;
        end;
      finally
        FRowParent := Outer;
      end;
    end;
  end;
  RefreshFitChanged;
  // The result read is the one a drape again starts from
  if Assigned(FAgainAction) then
    FAgainAction.Enabled := CanDrapeAgain;
end;

// Shown while the drape is not as it was when its fit was read
procedure TDrapeForm.RefreshFitChanged;
var
  OutOfDate: boolean;
begin
  OutOfDate := FFitShown and (FFitReloaded or (FDocument.Drape.SaveToText <> FFitDrapeText));
  // Above what it is about
  if OutOfDate and not FFitChanged.Visible then
    FFitChanged.Top := FFitHeader.Top - 1;
  if OutOfDate <> FFitChanged.Visible then
  begin
    FFitChanged.Visible := OutOfDate;
    // Qt leaves what was drawn where the note was before it was aligned
    FFitSide.Invalidate;
  end;
  RefreshFitView;
end;

// A fit view is of the drape as its result was draped
procedure TDrapeForm.RefreshFitView;
begin
  FFitViewAction.Enabled := FFitShown and not FFitChanged.Visible;
  FSaveFitButton.Enabled := FFitViewAction.Enabled and FCloud.IsOpen;
end;

procedure TDrapeForm.FitCopyClick(Sender: TObject);
var
  Row, Item: integer;
begin
  Row := TComponent(Sender).Tag;
  if (Row < 0) or (Row > High(FFitCopies)) then
    Exit;
  // Unplaced since, it has nothing to select
  Item := FDocument.Drape.IndexOf(FFitCopies[Row]);
  if Item >= 0 then
    FView.Selected := Item;
end;

procedure TDrapeForm.DocumentRefused(Sender: TObject);
begin
  ShowStatus(FDocument.LastRefusal);
end;

procedure TDrapeForm.DocumentChanged(Sender: TObject);
begin
  FWork.DocumentChanged;
  FView.Invalidate;
  RefreshControls;
  RefreshFitChanged;
end;

procedure TDrapeForm.SelectionChanged(Sender: TObject);
begin
  RefreshPiecesTab;
  RefreshPropertiesTab;
  RefreshCommands;
end;

procedure TDrapeForm.RefreshControls;
var
  FileTitle, Suggested: string;
begin
  // The view keeps an index, which a change may have taken away
  FView.Selected := FView.Selected;
  FileTitle := ExtractFileName(FDocument.Drape.FileName);
  if FileTitle = '' then
    Caption := rsDrapeTitle
  else
    Caption := Format(rsDrapeTitleFile, [MODIFIED_MARK[FDocument.Modified], DisplayName]);
  Suggested := FileTitle;
  if FDocument.Modified and (Suggested = '') then
    Suggested := rsUntitled + DRAPE_EXTENSION;
  FCloudTab.ShowDocument(Suggested, FDocument.Modified);
  FRefreshing := True;
  try
    RefreshPatternsTab;
    RefreshPiecesTab;
    RefreshPropertiesTab;
  finally
    FRefreshing := False;
  end;
  RefreshProblems;
  RefreshCommands;
end;

procedure TDrapeForm.RefreshPatternsTab;
var
  Keep, Index: integer;
  Source: TPatternSource;
  Drape: TDrape;
  SizeSet: boolean;
begin
  Drape := FDocument.Drape;
  Keep := Max(FSourceBox.ItemIndex, 0);
  FSourceBox.Items.BeginUpdate;
  try
    FSourceBox.Items.Clear;
    for Source in Drape.Sources do
      FSourceBox.Items.Add(ExtractFileName(Source.PatternFile));
  finally
    FSourceBox.Items.EndUpdate;
  end;
  FSourceBox.ItemIndex := Min(Keep, FSourceBox.Items.Count - 1);
  FRemoveSourceButton.Enabled := FSourceBox.ItemIndex >= 0;
  FBodyKindBox.ItemIndex := Ord(Drape.Body.Kind);
  if Drape.Body.MeasurementFile = '' then
    FBodySetLabel.Caption := rsBodySetOfPattern
  else
    FBodySetLabel.Caption := ExtractFileName(Drape.Body.MeasurementFile);
  FBodySetButton.Enabled := Drape.Body.Kind <> bkNone;
  FBodyPatternSetButton.Enabled := (Drape.Body.Kind <> bkNone) and (Drape.Body.MeasurementFile <> '');
  // The sizes of the set the body reads, with the pattern's own first
  FBodySizeBox.Items.Clear;
  FBodySizeBox.Items.Add(rsBodySizeOfPattern);
  if (Drape.Body.MeasurementFile = '') and (Drape.Sources.Count > 0) and Assigned(Drape.Sources[0].Measurements) then
    for Index := 0 to Drape.Sources[0].Measurements.SizeCount - 1 do
      FBodySizeBox.Items.Add(Drape.Sources[0].Measurements.Sizes[Index]);
  SizeSet := (Drape.Body.Size <> '') and (FBodySizeBox.Items.IndexOf(Drape.Body.Size) > 0);
  if Drape.Body.Size = '' then
    FBodySizeBox.ItemIndex := 0
  else if SizeSet then
    FBodySizeBox.ItemIndex := FBodySizeBox.Items.IndexOf(Drape.Body.Size)
  else
    FBodySizeBox.ItemIndex := FBodySizeBox.Items.Add(Drape.Body.Size);
  FBodySizeBox.Enabled := (Drape.Body.Kind <> bkNone) and (FBodySizeBox.Items.Count > 1);
  FArmsBox.Checked := not Drape.Body.NoArms;
  FArmsBox.Enabled := Drape.Body.Kind <> bkNone;
  FGapEdit.Value := Drape.Gap;
  FLayerGapEdit.Value := Drape.LayerGap;
end;

function TDrapeForm.CopyCaption(const Copy: TDrapePieceCopy): string;
var
  Piece: TPieceObject;
  Source: TPatternSource;
begin
  Result := Copy.PieceKey;
  Source := FDocument.Drape.FindSource(Copy.SourceId);
  if not Assigned(Source) or not FDocument.Drape.FindPiece(Copy, Piece) then
    Exit;
  if Piece.CutCount > 1 then
    Result := Format(rsCopyCaption, [ChangeFileExt(ExtractFileName(Source.PatternFile), ''), Piece.DisplayName, Copy.Copy, Piece.CutCount])
  else
    Result := Format(rsCopyCaptionOne, [ChangeFileExt(ExtractFileName(Source.PatternFile), ''), Piece.DisplayName]);
end;

procedure TDrapeForm.RefreshPiecesTab;
var
  Item: TDrapeItem;
  Copy: TDrapePieceCopy;
  Selected: integer;
begin
  FPieceCopies := nil;
  Selected := -1;
  FPieceBox.Items.BeginUpdate;
  try
    FPieceBox.Items.Clear;
    for Item in FDocument.Drape.Items do
    begin
      if FDocument.Drape.IndexOf(Item.Piece) = FView.Selected then
        Selected := FPieceBox.Items.Count;
      FPieceBox.Items.Add(Format(rsPlaced, [CopyCaption(Item.Piece)]));
      Insert(Item.Piece, FPieceCopies, Length(FPieceCopies));
    end;
    for Copy in FDocument.Drape.Unplaced do
    begin
      FPieceBox.Items.Add(Format(rsNotPlaced, [CopyCaption(Copy)]));
      Insert(Copy, FPieceCopies, Length(FPieceCopies));
    end;
  finally
    FPieceBox.Items.EndUpdate;
  end;
  FPieceBox.ItemIndex := Selected;
end;

procedure TDrapeForm.RefreshPropertiesTab;
var
  Axis, Keep, Index: integer;
  Seam: TSeamObject;
  Placement: TDrapePlacement;
  Copy: TDrapePieceCopy;
  Has: boolean;
  Values: array[0..2] of double;
begin
  Has := SelectedCopy(Copy);
  FRefreshing := True;
  try
    if Has then
    begin
      FSelectionLabel.Caption := CopyCaption(Copy);
      Placement := FDocument.Drape.Items[FView.Selected].Placement;
    end
    else
    begin
      FSelectionLabel.Caption := rsNothingSelected;
      Placement := Default(TDrapePlacement);
    end;
    Values[0] := Placement.Position.X;
    Values[1] := Placement.Position.Y;
    Values[2] := Placement.Position.Z;
    for Axis := 0 to 2 do
    begin
      FPositionEdits[Axis].Value := Values[Axis];
      SetSpinEnabled(FPositionEdits[Axis], Has);
    end;
    Values[0] := Placement.Rotation.X;
    Values[1] := Placement.Rotation.Y;
    Values[2] := Placement.Rotation.Z;
    for Axis := 0 to 2 do
    begin
      FRotationEdits[Axis].Value := Values[Axis];
      SetSpinEnabled(FRotationEdits[Axis], Has);
    end;
    FSeams := nil;
    if Has then
      FSeams := FDocument.Drape.AlignableSeams(Copy);
    Keep := FSeamBox.ItemIndex;
    FSeamBox.Items.BeginUpdate;
    try
      FSeamBox.Items.Clear;
      for Seam in FSeams do
        FSeamBox.Items.Add(Seam.DisplayName);
      if Has and (Length(FSeams) = 0) then
        FSeamBox.Items.Add(rsSeamsNone);
    finally
      FSeamBox.Items.EndUpdate;
    end;
    if Length(FSeams) > 0 then
      FSeamBox.ItemIndex := EnsureRange(Keep, 0, High(FSeams));
    FSeamBox.Enabled := Length(FSeams) > 0;
    FAlignButton.Enabled := Length(FSeams) > 0;
    FFoldButton.Enabled := Length(FSeams) > 0;
    FAttachEdges := nil;
    if Has then
      FAttachEdges := FDocument.Drape.AttachableEdges(Copy);
    FAttachBox.Items.BeginUpdate;
    try
      FAttachBox.Items.Clear;
      for Index := 0 to High(FAttachEdges) do
      begin
        FAttachBox.Items.Add(FDocument.Drape.EdgeName(Copy, FAttachEdges[Index]));
        FAttachBox.Checked[Index] := FDocument.Drape.IsAttached(FView.Selected, FAttachEdges[Index]);
      end;
      if not Has then
        FAttachBox.Items.Add(rsAttachNone);
    finally
      FAttachBox.Items.EndUpdate;
    end;
    FAttachBox.Enabled := Length(FAttachEdges) > 0;
    RefreshZoneGroup(Has);
  finally
    FRefreshing := False;
  end;
end;

// Called while refreshing, so setting the fields changes nothing
procedure TDrapeForm.RefreshZoneGroup(Has: boolean);
var
  Item: TDrapeItem;
  InZone: boolean;
  Level: double;
  Err: string;
begin
  Item := Default(TDrapeItem);
  if Has then
    Item := FDocument.Drape.Items[FView.Selected];
  InZone := Has and Item.InZone;
  FZoneBox.Enabled := Has;
  if InZone then
    FZoneBox.ItemIndex := Ord(Item.Zone.Zone) + 1
  else
    FZoneBox.ItemIndex := 0;
  // Not while it is being typed in
  if not FLevelEdit.Focused or not InZone then
    FLevelEdit.Text := Item.Zone.Level;
  if not InZone then
    FLevelValue.Caption := ''
  else if FDocument.Drape.ZoneLevel(Item.Zone, Level, Err) then
    FLevelValue.Caption := Format(rsZoneLevelValue, [FormatFloat('0.#', Level)])
  else
    FLevelValue.Caption := Err;
  FAroundEdit.Value := Item.Zone.Around;
  FSpinEdit.Value := Item.Zone.Spin;
  if InZone then
    FClearanceEdit.Value := FDocument.Drape.ZoneClearance(Item.Zone)
  else
    FClearanceEdit.Value := 0;
  FGapBox.Checked := InZone and not Item.Zone.HasClearance;
  FWrapBox.Checked := InZone and Item.Zone.Wrap;
  FLevelEdit.Enabled := InZone;
  SetSpinEnabled(FAroundEdit, InZone);
  SetSpinEnabled(FSpinEdit, InZone);
  FGapBox.Enabled := InZone;
  SetSpinEnabled(FClearanceEdit, InZone and Item.Zone.HasClearance);
  FWrapBox.Enabled := InZone;
  FLayerEdit.Value := Item.Layer;
  SetSpinEnabled(FLayerEdit, InZone);
  FFrozenBox.Checked := Has and Item.Frozen;
  FFrozenBox.Enabled := Has;
  if Has then
    FStrengthenEdit.Value := Item.Strengthen
  else
    FStrengthenEdit.Value := DEFAULT_STRENGTHEN;
  SetSpinEnabled(FStrengthenEdit, Has);
end;

procedure TDrapeForm.RefreshProblems;
var
  Problem: TDrapeProblem;
  Listed: TListedProblemArray;
  Index: integer;
  Shown: string;
begin
  Listed := nil;
  for Problem in Concat(FDocument.Drape.Problems, DrapeSeamProblems(FDocument.Drape)) do
  begin
    Index := Length(Listed);
    SetLength(Listed, Index + 1);
    Listed[Index].Text := Problem.Text;
    Listed[Index].Blocking := False;
    if Problem.Item >= 0 then
      Listed[Index].Key := ITEM_KEY + IntToStr(Problem.Item);
  end;
  FProblemsList.SetProblems(Listed);
  FTabs.SetSectionCount(FProblemsSide, Length(Listed));
  if Length(Listed) = 0 then
  begin
    Shown := rsNoProblems;
    FTabs.SetSectionCaption(FProblemsSide, rsTabProblems);
  end
  else
  begin
    Shown := Format(rsProblemCount, [Length(Listed)]);
    FTabs.SetSectionCaption(FProblemsSide, Format(rsTabProblemsCount, [Length(Listed)]));
  end;
  FStatus.Panels[PANEL_PROBLEMS].Text := Shown;
  FStatus.Panels[PANEL_PROBLEMS].Width := Max(Scale96ToForm(PROBLEMS_PANEL_WIDTH96), FStatus.Canvas.TextWidth(Shown) +
    Scale96ToForm(PANEL_PADDING96));
end;

procedure TDrapeForm.RefreshCommands;
var
  Copy: TDrapePieceCopy;
  HasSelection: boolean;
begin
  HasSelection := SelectedCopy(Copy);
  // Save on this computer, while the drape is kept in the cloud, saves it here
  FSaveAction.Enabled := FDocument.Modified or FCloud.IsOpen;
  FSaveAsAction.Enabled := FDocument.Modified or (FDocument.Drape.FileName <> '');
  FUndoAction.Enabled := FDocument.CanUndo;
  FRedoAction.Enabled := FDocument.CanRedo;
  if FDocument.CanUndo then
    FUndoAction.Caption := Format(rsMenuUndoNamed, [FDocument.UndoDescription])
  else
    FUndoAction.Caption := rsMenuUndo;
  FReloadAction.Enabled := FDocument.Drape.Sources.Count > 0;
  FGuessAction.Enabled := Length(FDocument.Drape.Unplaced) > 0;
  FFlipAction.Enabled := HasSelection;
  FUnplaceAction.Enabled := HasSelection;
  FBlenderAction.Enabled := Length(FDocument.Drape.Items) > 0;
  FAgainAction.Enabled := CanDrapeAgain;
  RefreshFitView;
end;

// A saved drape with pieces placed and a result of its last drape
function TDrapeForm.CanDrapeAgain: boolean;
begin
  Result := (Length(FDocument.Drape.Items) > 0) and (FFitFile <> '') and (FFitAge >= 0);
end;

procedure TDrapeForm.ShowStatus(const AText: string);
begin
  FStatus.Panels[PANEL_MESSAGE].Text := AText;
  FStatus.Panels[PANEL_MESSAGE].Width := Max(MIN_MESSAGE_WIDTH, FStatus.ClientWidth - FStatus.Panels[PANEL_PROBLEMS].Width);
end;

function TDrapeForm.SelectedCopy(out Copy: TDrapePieceCopy): boolean;
begin
  Copy := Default(TDrapePieceCopy);
  Result := (FView.Selected >= 0) and (FView.Selected <= High(FDocument.Drape.Items));
  if Result then
    Copy := FDocument.Drape.Items[FView.Selected].Piece;
end;

procedure TDrapeForm.NewClick(Sender: TObject);
var
  Dialog: TOpenDialog;
begin
  if not ConfirmDiscard then
    Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := rsFilterPattern;
    Dialog.Options := Dialog.Options + [ofFileMustExist];
    if Dialog.Execute then
      OpenPath(Dialog.FileName);
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure TDrapeForm.OpenClick(Sender: TObject);
var
  Dialog: TOpenDialog;
begin
  if not ConfirmDiscard then
    Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := rsFilterOpen;
    if Dialog.Execute then
      OpenPath(Dialog.FileName);
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure TDrapeForm.OpenPath(const Path: string);
var
  Reason: string;
begin
  // The cloud has the newest, and is where it is saved
  if InCloudFolder(Path) then
  begin
    FCloudTab.OpenCopy(Path);
    Exit;
  end;
  FView.Selected := -1;
  // A pattern starts a new drape file, which is remembered once it is saved
  if SameText(ExtractFileExt(Path), PATTERN_EXTENSION) then
    FDocument.NewForPattern(Path)
  else if FDocument.Open(Path, Reason) then
    FRecent.Remember(Path)
  else
  begin
    ShowStatus(Reason);
    Exit;
  end;
  ShowOpened;
end;

procedure TDrapeForm.ShowOpened;
begin
  FView.Selected := -1;
  FView.FitAll;
  ReadFit;
  FTabs.GiveWay;
end;

procedure TDrapeForm.CreateCloud;
begin
  FLastFolder := TAppPaths.DefaultDocumentsDir;
  FVersions := TEarlierVersions.Create(@ShowStatus, @UserPreferences);
  FCloud := TDrapeCloud.Create(FDocument);
  FCloud.OnAsk := @AskDrapeQuestion;
  FCloud.OnReplace := @AskReplaceFile;
  FCloudTab := TCloudTab.Create(Self, FCloud, FCloudFiles, FSaveAction, FSaveAsAction);
  FCloudTab.RecentFiles := FRecent;
  FCloudTab.SideTabs := FTabs;
  FCloudTab.OnConnect := @Connect;
  FCloudTab.OnDiscard := @ConfirmDiscard;
  FCloudTab.OnReady := @CloudReady;
  FCloudTab.OnSaveHere := @SaveAs;
  FCloudTab.OnOpening := @CloudOpening;
  FCloudTab.OnOpened := @ShowOpened;
  FCloudTab.OnShowTab := @OpenCloudTab;
  FCloudTab.OnAccount := @CloudAccount;
  FCloudTab.OnSay := @ShowStatus;
  FCloudTab.OnName := @DisplayName;
  FWork := TWindowWork.Create(Self, baDrape, FCloud, FCloudTab);
  FSaveFitButton := FCloudTab.AddFileButton(rsSaveFitView, rsSaveFitViewHint, @SaveFitViewClick);
  FTabs.OnActiveChange := @SideTabChange;
end;

procedure TDrapeForm.ShowHost;
var
  Preferences: TPreferences;
begin
  Preferences := UserPreferences;
  FCloudTab.SetHost(Preferences.HostAddress, DRAPE_EXTENSION, PATTERN_EXTENSION);
  FCloudTab.Wanted := Preferences.ShowCloudTab;
  FTabs.SetSectionShown(FExamples.Parent, Preferences.ShowExamplesTab);
  ShowCloudTab;
end;

procedure TDrapeForm.ShowCloudTab;
begin
  FCloudTab.SetShown(not FTabs.Collapsed and (FTabs.ActiveKey = CLOUD_SECTION));
  FAssistant.SetShown(not FTabs.Collapsed and (FTabs.ActiveKey = CLAUDE_SECTION));
end;

procedure TDrapeForm.SetUpAssistant(OnCloud: boolean);
begin
  if OnCloud then
    Connect
  else
  begin
    EditPreferences(Self, ptAssistants, @PreferencesApplied);
    FCloudTab.PreferencesClosed;
  end;
end;

// Opens the Claude tab with the cursor in the question. When there is none to
// ask, the tab says how to set Claude up.
procedure TDrapeForm.AskClaudeClick(Sender: TObject);
begin
  FTabs.ActiveKey := CLAUDE_SECTION;
  FAssistant.FocusQuestion;
end;

procedure TDrapeForm.AssistantSettingsClick(Sender: TObject);
begin
  SetUpAssistant(False);
end;

// The other windows read it from the settings
procedure TDrapeForm.AssistantThroughChanged(Sender: TObject);
begin
  TellApps(APP_LINK_PREFERENCES, FAppLink);
end;

procedure TDrapeForm.SideTabChange(Sender: TObject);
begin
  ShowCloudTab;
end;

// A zone's level is typed first and placed after; a drag is let go
function TDrapeForm.CloudReady(Waiting: boolean): boolean;
begin
  if FLevelEdit.Focused then
    ZoneEditChange(FLevelEdit);
  FView.CancelDrag;
  Result := True;
end;

procedure TDrapeForm.CloudOpening;
begin
  // What it said was about the drape open before
  ShowStatus('');
end;

procedure TDrapeForm.OpenCloudTab;
begin
  FTabs.ActiveKey := CLOUD_SECTION;
end;

procedure TDrapeForm.CloudAccount;
begin
  TellApps(APP_LINK_PREFERENCES, FAppLink);
end;

procedure TDrapeForm.OpenFirstCopy(Data: PtrInt);
begin
  OpenPath(FFirstCopy);
end;

function TDrapeForm.DisplayName: string;
begin
  Result := ExtractFileName(FDocument.Drape.FileName);
  if FCloud.IsOpen then
    Result := Format(rsFileInCloud, [Result, FCloud.StorageName]);
end;

// Suggested is beside the drape, but never in the folder of the copies of
// cloud files
procedure TDrapeForm.SuggestFile(Dialog: TSaveDialog; const Suggested: string);
begin
  if (Suggested = '') or InCloudFolder(Suggested) then
  begin
    Dialog.InitialDir := FLastFolder;
    Dialog.FileName := ExtractFileName(Suggested);
  end
  else
  begin
    Dialog.InitialDir := ExtractFileDir(Suggested);
    Dialog.FileName := Suggested;
  end;
end;

// A copy opens, as the example names its files by path and the bundled ones
// are never written to
procedure TDrapeForm.OpenExampleChosen(Sender: TObject; const Example: TExample);
var
  Path: string;
begin
  if ConfirmDiscard and AskExampleCopy(Self, Example, Path) then
    OpenPath(Path);
end;

procedure TDrapeForm.RecentOpen(Sender: TObject; const FileName: string);
begin
  if ConfirmDiscard then
    OpenPath(FileName);
end;

function TDrapeForm.SaveTo(const FileName: string): boolean;
var
  Reason: string;
  Declined: boolean;
begin
  Result := FCloud.SaveHere(FileName, Reason, Declined);
  if Result then
  begin
    FRecent.Remember(FileName);
    FLastFolder := ExtractFileDir(FileName);
  end
  else if not Declined then
    MessageDlg(Format(rsCloudFailedReason, [ExtractFileName(FileName), Reason]), mtError, [mbOK], 0);
end;

function TDrapeForm.Save: boolean;
begin
  if FCloud.IsOpen then
    Exit(FCloudTab.Save);
  if FCloud.NewPath <> '' then
    Exit(FCloudTab.SaveNew);
  if FDocument.Drape.FileName = '' then
    Result := SaveAs
  else
    Result := (not FDocument.ReplacesOther or AskReplaceChanged(DisplayName)) and SaveTo(FDocument.Drape.FileName);
end;

function TDrapeForm.SaveAs: boolean;
var
  Dialog: TSaveDialog;
begin
  if FCloud.Work <> cwNone then
    FCloudTab.Wait;
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := rsFilterDrape;
    Dialog.DefaultExt := DRAPE_EXTENSION;
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    SuggestFile(Dialog, FDocument.Drape.FileName);
    Result := Dialog.Execute and SaveTo(Dialog.FileName);
  finally
    FreeAndNil(Dialog);
  end;
end;

// This computer's, wherever the drape is kept
procedure TDrapeForm.SaveClick(Sender: TObject);
begin
  if FCloud.IsOpen or (FCloud.NewPath <> '') then
    SaveAs
  else
    Save;
end;

procedure TDrapeForm.SaveAsClick(Sender: TObject);
begin
  SaveAs;
end;

procedure TDrapeForm.QuitClick(Sender: TObject);
begin
  Close;
end;

procedure TDrapeForm.UndoClick(Sender: TObject);
begin
  FView.CancelDrag;
  FDocument.Undo;
end;

procedure TDrapeForm.RedoClick(Sender: TObject);
begin
  FView.CancelDrag;
  FDocument.Redo;
end;

function TDrapeForm.Connect: boolean;
begin
  Result := EditCloudPreferences(Self, @PreferencesApplied);
  FCloudTab.PreferencesClosed;
end;

procedure TDrapeForm.PreferencesClick(Sender: TObject);
begin
  EditPreferences(Self, ptDrape, @PreferencesApplied);
  FCloudTab.PreferencesClosed;
end;

procedure TDrapeForm.PreferencesApplied(const Preferences: TPreferences);
begin
  FAssistant.KeyChanged;
  ShowHost;
  FWork.PreferencesChanged;
  TellApps(APP_LINK_PREFERENCES, FAppLink);
end;

procedure TDrapeForm.BlenderClick(Sender: TObject);
begin
  DrapeInBlenderFrom(False);
end;

procedure TDrapeForm.AgainClick(Sender: TObject);
begin
  DrapeInBlenderFrom(True);
end;

// What the Fit tab shows as a fit view, for the web drape viewer. The body
// goes in only when the user says so, as a body made from a client's
// measurements is personal. False when the user cancelled or it failed, which
// was said.
function TDrapeForm.MakeFitView(const Title: string; out ViewText: string): boolean;
var
  Err: string;
  WithBody: boolean;
begin
  ViewText := '';
  FView.CancelDrag;
  WithBody := False;
  if FDocument.Drape.Body.Kind <> bkNone then
    case QuestionDlg(Title, rsFitViewBody, mtConfirmation, [mrYes, rsFitViewInclude, mrNo, rsFitViewLeaveOut, mrCancel,
        rsFitViewCancel, 'IsCancel'], 0) of
      mrYes: WithBody := True;
      mrNo: WithBody := False;
      else
        Exit(False);
    end;
  Screen.BeginWaitCursor;
  try
    Result := DrapeFitViewText(FDocument.Drape, DrapeExportTarget(FDocument.Drape.FileName), WithBody, ViewText, Err);
  finally
    Screen.EndWaitCursor;
  end;
  if not Result then
    MessageDlg(Format(rsFitViewFailed, [Err]), mtError, [mbOK], 0);
end;

// Writes a fit view on this computer, beside the drape by default
function TDrapeForm.WriteFitView(const ViewText: string): boolean;
var
  Dialog: TSaveDialog;
  FileName, Err: string;
begin
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := rsFitViewTitle;
    Dialog.Filter := rsFilterFitView;
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    SuggestFile(Dialog, DrapeFitViewFile(FDocument.Drape.FileName));
    if not Dialog.Execute then
      Exit(False);
    FileName := Dialog.FileName;
    FLastFolder := ExtractFileDir(FileName);
  finally
    FreeAndNil(Dialog);
  end;
  // A name typed without the double extension gets it
  if not LowerCase(FileName).EndsWith(FIT_VIEW_EXTENSION) then
    FileName := ChangeFileExt(FileName, '') + FIT_VIEW_EXTENSION;
  Result := WriteTextFileAtomic(FileName, ViewText, Err);
  if Result then
    FitViewKept(Format(rsFitViewWritten, [ExtractFileName(FileName)]))
  else
    MessageDlg(Format(rsFitViewFailed, [Err]), mtError, [mbOK], 0);
end;

procedure TDrapeForm.FitViewClick(Sender: TObject);
var
  ViewText: string;
begin
  if MakeFitView(rsFitViewTitle, ViewText) then
    WriteFitView(ViewText);
end;

// The result the Fit tab shows need not be asked about any more
procedure TDrapeForm.FitViewKept(const Said: string);
begin
  FKeptFitFile := FFitFile;
  FKeptFitAge := FFitAge;
  ShowStatus(Said);
end;

procedure TDrapeForm.SaveFitViewClick(Sender: TObject);
begin
  SaveFitView;
end;

// To the drape's folder in the cloud, or elsewhere when that fails and the
// user chooses so. True once it is saved.
function TDrapeForm.SaveFitView: boolean;
var
  ViewText, FileName: string;
  Choice: TSaveFailedChoice;
begin
  Result := False;
  if FCloud.Work <> cwNone then
    FCloudTab.Wait;
  // What the last save said is not about this one
  ShowStatus('');
  if not MakeFitView(rsSaveFitViewTitle, ViewText) then
    Exit;
  repeat
    if not FCloud.SaveFitView(ViewText) then
      Exit;
    FCloudTab.Wait;
    FileName := ExtractFileName(FCloudTab.Ended.Path);
    if FCloudTab.Ended.Answer = haDone then
    begin
      FitViewKept(Format(rsCloudSaved, [FileName, FCloud.Account.StorageName]));
      Exit(True);
    end;
    // Stopped, or the one there is not to be replaced
    if FCloudTab.Ended.Answer = haAborted then
      Exit;
    Choice := AskFitViewFailed(FileName, FCloudTab.Ended.Message, FCloudTab.Ended.Answer);
  until Choice <> fcTryAgain;
  if Choice = fcSaveAsHere then
    Result := WriteFitView(ViewText)
  else if Choice = fcSignIn then
    FCloudTab.SignIn;
end;

// What Blender made for a drape in the cloud goes with the working copy, so
// a fit view not saved yet is offered first. False to keep the drape open.
function TDrapeForm.ConfirmFitKept: boolean;
begin
  if not FCloud.IsOpen then
    Exit(True);
  // Blender may have ended since the last look
  ReadNewFit;
  if not FFitShown or FFitChanged.Visible or ((FFitFile = FKeptFitFile) and (FFitAge = FKeptFitAge)) then
    Exit(True);
  case QuestionDlg(rsSaveFitViewTitle, Format(rsFitNotKept, [DisplayName]), mtConfirmation, [mrYes, rsFitNotKeptSave, mrNo,
      rsFitNotKeptClose, mrCancel, rsFitViewCancel, 'IsCancel'], 0) of
    mrYes: Result := SaveFitView;
    mrNo: Result := True;
    else
      Result := False;
  end;
end;

// Writes the files Blender needs beside the drape file, then runs Blender on
// them while a window shows how far it is. From the last result, each piece
// starts where that drape left it; when it cannot, the user chooses whether
// to drape from the placements, before anything is written.
procedure TDrapeForm.DrapeInBlenderFrom(FromResult: boolean);
var
  Preferences: TPreferences;
  Files: TDrapeExportFiles;
  Problems: TDrapeProblemArray;
  Blender, Reason, Script: string;
  Written, Restarted, Possible: boolean;
begin
  FView.CancelDrag;
  // What the last drape said is about that drape
  ShowStatus('');
  if FCloud.Work <> cwNone then
    FCloudTab.Wait;
  // One started for a pattern of the cloud goes there before its files are made
  if ((FDocument.Drape.FileName = '') or (FCloud.NewPath <> '')) and not Save then
    Exit;
  Script := TAppPaths.BlenderScriptFile;
  if Script = '' then
  begin
    MessageDlg(rsBlenderNoScript, mtError, [mbOK], 0);
    Exit;
  end;
  Preferences := UserPreferences;
  Files := DrapeExportFiles(DrapeExportTarget(FDocument.Drape.FileName));
  if FromResult then
  begin
    Screen.BeginWaitCursor;
    try
      Possible := CanStartFromLastResult(FDocument.Drape, Files.Scene, Preferences.DrapeSpacing, Reason);
    finally
      Screen.EndWaitCursor;
    end;
    if not Possible then
    begin
      if QuestionDlg(rsAgainTitle, Format(rsAgainCannot, [Reason]), mtConfirmation, [mrOk, rsAgainDrape, mrCancel, rsAgainCancel,
        'IsCancel'], 0) <> mrOk then
        Exit;
      FromResult := False;
    end;
  end;
  Screen.BeginWaitCursor;
  try
    Written := ExportDrapeFrom(FDocument.Drape, Files.Scene, Preferences.DrapeSpacing, Script, FromResult, AUTO_SEWING_FRAMES,
      Restarted, Problems, Reason);
  finally
    Screen.EndWaitCursor;
  end;
  if not Written then
  begin
    MessageDlg(Format(rsBlenderExportFailed, [Reason]), mtError, [mbOK], 0);
    Exit;
  end;
  Blender := FindBlender(Preferences.BlenderProgram);
  if Blender = '' then
  begin
    if FCloud.IsOpen then
      Reason := Format(rsBlenderNotFoundCloud, [BLENDER_SCRIPT_VERSION])
    else
      Reason := Format(rsBlenderNotFound, [Files.Script, BLENDER_SCRIPT_VERSION]);
    MessageDlg(Reason, mtInformation, [mbOK], 0);
    Exit;
  end;
  if DrapeInBlender(Self, Blender, Script, Files, Preferences.DrapeFrames) then
    FTabs.ActiveKey := FIT_SECTION;
  ReadFit;
  if Restarted then
    ShowStatus(rsAgainStarted);
end;

procedure TDrapeForm.ZoomInClick(Sender: TObject);
begin
  FView.ZoomBy(WHEEL_ZOOM_STEP);
end;

procedure TDrapeForm.ZoomOutClick(Sender: TObject);
begin
  FView.ZoomBy(1 / WHEEL_ZOOM_STEP);
end;

procedure TDrapeForm.FitClick(Sender: TObject);
begin
  FView.FitAll;
end;

procedure TDrapeForm.ViewClick(Sender: TObject);
begin
  FView.ShowView(TDrapeView(TComponent(Sender).Tag));
end;

procedure TDrapeForm.PerspectiveClick(Sender: TObject);
var
  Camera: TDrapeCamera;
begin
  Camera := FView.Camera;
  Camera.Perspective := FPerspectiveAction.Checked;
  FView.Camera := Camera;
end;

procedure TDrapeForm.ReloadClick(Sender: TObject);
begin
  FDocument.Reload;
  ReadFit;
end;

procedure TDrapeForm.GuessClick(Sender: TObject);
var
  Placed: integer;
begin
  FDocument.BeginChange(rsGuessChange);
  Placed := FDocument.Drape.GuessPlacements;
  FDocument.EndChange;
  if Placed = 0 then
    ShowStatus(rsNothingToGuess)
  else
    ShowStatus(Format(rsGuessed, [Placed]));
end;

// Half a turn about the piece's own up, so it faces the other way in place
procedure TDrapeForm.FlipClick(Sender: TObject);
var
  Copy: TDrapePieceCopy;
  Placement: TDrapePlacement;
begin
  if not SelectedCopy(Copy) then
    Exit;
  Placement := FDocument.Drape.Items[FView.Selected].Placement;
  Placement.Rotation := Mat3ToEuler(Mat3Then(PlacementMatrix(Placement), Mat3TurnZ(HALF_TURN)));
  FDocument.BeginChange(rsFlipChange);
  FDocument.Drape.Place(Copy, Placement);
  FDocument.EndChange;
end;

procedure TDrapeForm.UnplaceClick(Sender: TObject);
var
  Copy: TDrapePieceCopy;
begin
  if not SelectedCopy(Copy) then
    Exit;
  FView.Selected := -1;
  FDocument.BeginChange(rsUnplaceChange);
  FDocument.Drape.Unplace(Copy);
  FDocument.EndChange;
end;

procedure TDrapeForm.AboutClick(Sender: TObject);
begin
  ShowAboutDialog(Self, rsDrapeTitle, rsAboutSummary);
end;

procedure TDrapeForm.UserGuideClick(Sender: TObject);
begin
  ShowUserGuide;
end;

procedure TDrapeForm.AddSourceClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  FileName: string;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := rsFilterPattern;
    Dialog.Options := Dialog.Options + [ofFileMustExist];
    if not FCloudTab.ChooseFile(Dialog, PATTERN_EXTENSION, FileName) then
      Exit;
    FDocument.BeginChange(rsAddPatternChange);
    FDocument.Drape.AddSource(FDocument.Drape.StoredPath(FileName), '', '');
    FDocument.Drape.LoadSources;
    FDocument.Drape.GuessPlacements;
    FDocument.EndChange;
    FView.FitAll;
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure TDrapeForm.RemoveSourceClick(Sender: TObject);
var
  Index: integer;
begin
  Index := FSourceBox.ItemIndex;
  if (Index < 0) or (Index >= FDocument.Drape.Sources.Count) then
    Exit;
  FView.Selected := -1;
  FDocument.BeginChange(rsRemovePatternChange);
  FDocument.Drape.RemoveSource(FDocument.Drape.Sources[Index]);
  FDocument.EndChange;
end;

procedure TDrapeForm.BodyKindChange(Sender: TObject);
begin
  if FRefreshing or (FBodyKindBox.ItemIndex < 0) then
    Exit;
  FDocument.BeginChange(rsBodyChange);
  FDocument.Drape.Body.Kind := TDrapeBodyKind(FBodyKindBox.ItemIndex);
  FDocument.Drape.LoadBody;
  FDocument.EndChange;
end;

procedure TDrapeForm.BodySetClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  FileName: string;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := rsFilterMeasurements;
    Dialog.Options := Dialog.Options + [ofFileMustExist];
    if not FCloudTab.ChooseFile(Dialog, MEASUREMENT_FILE_EXT, FileName) then
      Exit;
    FDocument.BeginChange(rsBodyChange);
    FDocument.Drape.Body.MeasurementFile := FDocument.Drape.StoredPath(FileName);
    FDocument.Drape.Body.Size := '';
    FDocument.Drape.LoadBody;
    FDocument.EndChange;
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure TDrapeForm.BodyPatternSetClick(Sender: TObject);
begin
  FDocument.BeginChange(rsBodyChange);
  FDocument.Drape.Body.MeasurementFile := '';
  FDocument.Drape.Body.Size := '';
  FDocument.Drape.LoadBody;
  FDocument.EndChange;
end;

procedure TDrapeForm.BodySizeChange(Sender: TObject);
begin
  if FRefreshing or (FBodySizeBox.ItemIndex < 0) then
    Exit;
  FDocument.BeginChange(rsBodyChange);
  if FBodySizeBox.ItemIndex = 0 then
    FDocument.Drape.Body.Size := ''
  else
    FDocument.Drape.Body.Size := FBodySizeBox.Text;
  FDocument.EndChange;
end;

procedure TDrapeForm.ArmsChange(Sender: TObject);
begin
  if FRefreshing or (FDocument.Drape.Body.NoArms = not FArmsBox.Checked) then
    Exit;
  FDocument.BeginChange(rsArmsChange);
  FDocument.Drape.Body.NoArms := not FArmsBox.Checked;
  FDocument.EndChange;
end;

procedure TDrapeForm.AttachClickCheck(Sender: TObject);
var
  Index: integer;
  Attach: boolean;
begin
  Index := FAttachBox.ItemIndex;
  if FRefreshing or (Index < 0) or (Index > High(FAttachEdges)) or (FView.Selected < 0) then
    Exit;
  Attach := FAttachBox.Checked[Index];
  if FDocument.Drape.IsAttached(FView.Selected, FAttachEdges[Index]) = Attach then
    Exit;
  if Attach then
    FDocument.BeginChange(rsAttachChange)
  else
    FDocument.BeginChange(rsDetachChange);
  FDocument.Drape.SetAttached(FView.Selected, FAttachEdges[Index], Attach);
  FDocument.EndChange;
end;

procedure TDrapeForm.GapChange(Sender: TObject);
begin
  if FRefreshing then
    Exit;
  FDocument.BeginChange(rsGapChange);
  FDocument.Drape.Gap := FGapEdit.Value;
  FDocument.EndChange(GAP_MERGE_KEY);
end;

procedure TDrapeForm.LayerGapChange(Sender: TObject);
begin
  if FRefreshing then
    Exit;
  FDocument.BeginChange(rsLayerGapChange);
  FDocument.Drape.LayerGap := FLayerGapEdit.Value;
  FDocument.EndChange(LAYER_GAP_MERGE_KEY);
end;

procedure TDrapeForm.LayerChange(Sender: TObject);
var
  Copy: TDrapePieceCopy;
begin
  if FRefreshing or not SelectedCopy(Copy) or not FDocument.Drape.Items[FView.Selected].InZone then
    Exit;
  FDocument.BeginChange(rsLayerChange);
  FDocument.Drape.Items[FView.Selected].Layer := FLayerEdit.Value;
  FDocument.EndChange(LAYER_MERGE_KEY);
end;

procedure TDrapeForm.FrozenChange(Sender: TObject);
var
  Copy: TDrapePieceCopy;
begin
  if FRefreshing or not SelectedCopy(Copy) then
    Exit;
  if FFrozenBox.Checked then
    FDocument.BeginChange(rsFrozenChange)
  else
    FDocument.BeginChange(rsThawChange);
  FDocument.Drape.Items[FView.Selected].Frozen := FFrozenBox.Checked;
  FDocument.EndChange;
end;

procedure TDrapeForm.StrengthenChange(Sender: TObject);
var
  Copy: TDrapePieceCopy;
begin
  if FRefreshing or not SelectedCopy(Copy) then
    Exit;
  FDocument.BeginChange(rsStrengthenChange);
  FDocument.Drape.Items[FView.Selected].Strengthen := FStrengthenEdit.Value;
  FDocument.EndChange(STRENGTHEN_MERGE_KEY);
end;

procedure TDrapeForm.PieceBoxClick(Sender: TObject);
var
  Index: integer;
begin
  Index := FPieceBox.ItemIndex;
  if (Index < 0) or (Index > High(FPieceCopies)) then
    Exit;
  FView.Selected := FDocument.Drape.IndexOf(FPieceCopies[Index]);
end;

// Places an unplaced piece by a guess, as Guess Placements would, but only it
procedure TDrapeForm.PieceBoxDoubleClick(Sender: TObject);
var
  Index: integer;
  Copy: TDrapePieceCopy;
  Others: TDrapePieceCopyArray;
  Other: TDrapePieceCopy;
begin
  Index := FPieceBox.ItemIndex;
  if (Index < 0) or (Index > High(FPieceCopies)) or (FDocument.Drape.IndexOf(FPieceCopies[Index]) >= 0) then
    Exit;
  Copy := FPieceCopies[Index];
  Others := FDocument.Drape.Unplaced;
  FDocument.BeginChange(rsPlaceChange);
  FDocument.Drape.GuessPlacements;
  // Only the one asked for stays placed
  for Other in Others do
    if (Other.SourceId <> Copy.SourceId) or (Other.PieceKey <> Copy.PieceKey) or (Other.Copy <> Copy.Copy) then
      FDocument.Drape.Unplace(Other);
  FDocument.EndChange;
  FView.Selected := FDocument.Drape.IndexOf(Copy);
end;

procedure TDrapeForm.PlacementEditChange(Sender: TObject);
var
  Copy: TDrapePieceCopy;
  Placement: TDrapePlacement;
begin
  if FRefreshing or not SelectedCopy(Copy) then
    Exit;
  Placement.Position := Vec3(FPositionEdits[0].Value, FPositionEdits[1].Value, FPositionEdits[2].Value);
  Placement.Rotation := Vec3(FRotationEdits[0].Value, FRotationEdits[1].Value, FRotationEdits[2].Value);
  FDocument.BeginChange(rsPlaceChange);
  FDocument.Drape.Place(Copy, Placement);
  FDocument.EndChange(PLACEMENT_MERGE_KEY);
end;

// None places the piece freely where its zone put it; a zone takes what
// ZonePlacementFor gives, starting at the named level nearest the piece
procedure TDrapeForm.ZoneBoxChange(Sender: TObject);
var
  Copy: TDrapePieceCopy;
  Item: integer;
  InZone: boolean;
  Zone: TBodyZone;
begin
  if FRefreshing or not SelectedCopy(Copy) then
    Exit;
  Item := FView.Selected;
  InZone := FDocument.Drape.Items[Item].InZone;
  FDocument.BeginChange(rsZoneChange);
  if FZoneBox.ItemIndex <= 0 then
  begin
    if InZone then
      FDocument.Drape.Place(Copy, FDocument.Drape.Items[Item].Placement);
  end
  else
  begin
    Zone := TBodyZone(FZoneBox.ItemIndex - 1);
    if not InZone or (FDocument.Drape.Items[Item].Zone.Zone <> Zone) then
      FDocument.Drape.PlaceInZone(Copy, FDocument.Drape.ZonePlacementFor(Item, Zone));
  end;
  // Nothing changed, no step
  FDocument.EndChange;
end;

procedure TDrapeForm.ZoneEditChange(Sender: TObject);
var
  Copy: TDrapePieceCopy;
  Zone: TDrapeZonePlacement;
begin
  if FRefreshing or not SelectedCopy(Copy) or not FDocument.Drape.Items[FView.Selected].InZone then
    Exit;
  Zone := FDocument.Drape.Items[FView.Selected].Zone;
  // A level is needed: an empty one is put back
  if Trim(FLevelEdit.Text) <> '' then
    Zone.Level := Trim(FLevelEdit.Text);
  Zone.Around := FAroundEdit.Value;
  Zone.Spin := FSpinEdit.Value;
  Zone.HasClearance := not FGapBox.Checked;
  if Zone.HasClearance then
    Zone.Clearance := FClearanceEdit.Value;
  Zone.Wrap := FWrapBox.Checked;
  FDocument.BeginChange(rsZoneChange);
  FDocument.Drape.PlaceInZone(Copy, Zone);
  // A number's steps merge, as its arrows give many; a tick or a level is
  // a step of its own
  if Sender is TFloatSpinEdit then
    FDocument.EndChange(ZONE_MERGE_KEY)
  else
    FDocument.EndChange;
end;

// Align (Tag 0) lays the piece beside its partner across the seam; Fold Over
// (Tag 1) turns it over about the seam onto the partner
procedure TDrapeForm.AlignClick(Sender: TObject);
var
  Copy: TDrapePieceCopy;
  Placement: TDrapePlacement;
  Index: integer;
begin
  Index := FSeamBox.ItemIndex;
  if not SelectedCopy(Copy) or (Index < 0) or (Index > High(FSeams)) then
    Exit;
  if not FDocument.Drape.AlignToSeam(Copy, FSeams[Index], TComponent(Sender).Tag = 1, Placement) then
    Exit;
  FDocument.BeginChange(rsAlignChange);
  FDocument.Drape.Place(Copy, Placement);
  FDocument.EndChange;
end;

procedure TDrapeForm.SeamBoxClick(Sender: TObject);
begin
  RefreshCommands;
end;

procedure TDrapeForm.ProblemSelect(Sender: TObject; const Key: string);
begin
  if StartsStr(ITEM_KEY, Key) then
    FView.Selected := StrToIntDef(Copy(Key, Length(ITEM_KEY) + 1, Length(Key)), -1);
end;

procedure TDrapeForm.ViewKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
  if (Key in [VK_DELETE, VK_BACK]) and (Shift = []) then
  begin
    UnplaceClick(Self);
    Key := 0;
  end;
end;

procedure TDrapeForm.TabsCollapsedChange(Sender: TObject);
begin
  FColumnSplitter.Visible := not FTabs.Collapsed;
  FColumnSplitter.Left := FTabs.Left - FColumnSplitter.Width;
  ShowCloudTab;
end;

procedure TDrapeForm.WatchTick(Sender: TObject);
var
  Names: string;
begin
  Names := FDocument.CheckSources;
  if Names <> '' then
  begin
    ShowStatus(Format(rsReloaded, [Names]));
    FFitReloaded := True;
    RefreshFitChanged;
  end;
  ReadNewFit;
end;

// A drape in Blender from here or from the command line, or the drape saved
// under another name
procedure TDrapeForm.ReadNewFit;
begin
  if (FitResultFile <> FFitFile) or ((FFitFile <> '') and (FileAge(FFitFile) <> FFitAge)) then
    ReadFit;
end;

// Comes to the front when asked to show the drape file open here
function TDrapeForm.AppLinkMessage(const Method: string; Params: TJSONObject): boolean;
var
  DrapeFile: string;
begin
  if Method = APP_LINK_PREFERENCES then
  begin
    FAssistant.KeyChanged;
    PreferencesSavedElsewhere;
    FWork.PreferencesChanged;
    ShowHost;
    Exit(True);
  end;
  Result := (Method = APP_LINK_SHOW) and GetJSONString(Params, APP_LINK_DRAPE_PARAM, DrapeFile) and
    (FDocument.Drape.FileName <> '') and SameFileName(ExpandFileName(FDocument.Drape.FileName), ExpandFileName(DrapeFile));
  if not Result then
    Exit;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  Application.Restore;
  ShowOnTop;
  Application.BringToFront;
end;

procedure TDrapeForm.CloseAsked(Sender: TObject; var CanClose: boolean);
var
  Err: string;
begin
  CanClose := ConfirmDiscard;
  if not CanClose then
    Exit;
  FWork.Closing;
  SaveUserDrapeTab(FTabs.KeptKey, Err);
end;

function TDrapeForm.ConfirmDiscard: boolean;
begin
  // A save under way is let finish
  if FCloud.Work <> cwNone then
    FCloudTab.Wait;
  Result := True;
  if FDocument.Modified then
    case AskSaveChanges(DisplayName) of
      mrYes: Result := Save;
      mrNo: Result := True;
      else
        Result := False;
    end;
  Result := Result and ConfirmFitKept;
end;

end.
