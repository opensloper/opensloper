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

// Main application window: the canvas, menus and status bar around one
// pattern document.
unit Sloper.Design.MainForm;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Forms, Controls, Menus, Dialogs, ComCtrls, ExtCtrls, StdCtrls, LCLType, ActnList, Sloper.Core.Geometry, Sloper.Core.Draft,
  Sloper.Core.Piece,
  Sloper.Core.Settings, Sloper.Document.PatternDocument, Sloper.UI.Canvas, Sloper.UI.CanvasTools, Sloper.Editor.Tools, Sloper.Editor.PropertyText,
  Sloper.Editor.PieceView,
  Sloper.UI.Properties, Sloper.Editor.SuggestionGrade,
  Sloper.UI.ListPanel, Sloper.UI.ObjectsPanel, Sloper.UI.VariablesPanel,
  Sloper.UI.MeasurementsPanel, Sloper.UI.SuggestSeams, Sloper.UI.ConvertUnits, Sloper.UI.RecentMenu, Sloper.UI.SavePrompt, Sloper.UI.Ruler,
  Sloper.UI.MaterialPanel, Sloper.UI.FeaturesPanel, Sloper.UI.MaterialDialog, Sloper.UI.RolesPanel, Sloper.Core.IconSet,
  Sloper.UI.Commands, Sloper.Core.Shortcuts, Sloper.UI.Preferences,
  Sloper.Core.Transform, Sloper.Core.Fragment, Sloper.UI.SideTabs, Sloper.UI.ExamplesPanel, Sloper.UI.CloudBrowser,
  Sloper.Editor.Examples, Sloper.UI.Automation, Sloper.UI.AssistantPanel,
  Sloper.UI.GarmentPanel, Sloper.UI.ProblemsPanel, Sloper.Core.Garment, Sloper.API.AppLink, fpjson, Sloper.Core.Pattern,
  Sloper.Editor.SelectionEdits, Sloper.Editor.ContextMenu, Sloper.Core.Tour, Sloper.Editor.Tour, Sloper.UI.TourAnchors, Sloper.UI.TourPanel,
  Sloper.UI.PatternPainter, Sloper.UI.PatternCloud, Sloper.UI.DocumentCloud, Sloper.UI.EarlierVersions, Sloper.UI.CloudTab,
  Sloper.Core.Backups, Sloper.UI.WindowWork;

type

  { TMainForm }

  TMainForm = class(TForm)
    MainMenu: TMainMenu;
    MenuFile: TMenuItem;
    MenuFileNew: TMenuItem;
    MenuFileOpen: TMenuItem;
    MenuFileSave: TMenuItem;
    MenuFileSaveAs: TMenuItem;
    MenuFileSep1: TMenuItem;
    MenuFileMeasurements: TMenuItem;
    MenuFilePublish: TMenuItem;
    MenuFileExportDraft: TMenuItem;
    MenuFileSep2: TMenuItem;
    MenuFileQuit: TMenuItem;
    MenuEdit: TMenuItem;
    MenuEditUndo: TMenuItem;
    MenuEditRedo: TMenuItem;
    MenuEditSep1: TMenuItem;
    MenuEditDelete: TMenuItem;
    MenuView: TMenuItem;
    MenuViewZoomIn: TMenuItem;
    MenuViewZoomOut: TMenuItem;
    MenuViewFit: TMenuItem;
    MenuViewTrueSize: TMenuItem;
    MenuHelp: TMenuItem;
    MenuHelpAbout: TMenuItem;
    StatusBar: TStatusBar;
    OpenDialog: TOpenDialog;
    SaveDialog: TSaveDialog;
    MeasurementsDialog: TOpenDialog;
    procedure FormCloseQuery(Sender: TObject; var CanClose: boolean);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure MenuFileNewClick(Sender: TObject);
    procedure MenuFileOpenClick(Sender: TObject);
    procedure MenuFileSaveClick(Sender: TObject);
    procedure MenuFileSaveAsClick(Sender: TObject);
    procedure MenuFileMeasurementsClick(Sender: TObject);
    procedure MenuFilePublishClick(Sender: TObject);
    procedure MenuFileDrapeClick(Sender: TObject);
    procedure MenuFileExportDraftClick(Sender: TObject);
    procedure ImportPatternClick(Sender: TObject);
    procedure ImportVariablesClick(Sender: TObject);
    procedure ImportStampClick(Sender: TObject);
    procedure MenuFileQuitClick(Sender: TObject);
    procedure MenuEditUndoClick(Sender: TObject);
    procedure MenuEditRedoClick(Sender: TObject);
    procedure MenuEditDeleteClick(Sender: TObject);
    procedure MenuViewZoomInClick(Sender: TObject);
    procedure MenuViewZoomOutClick(Sender: TObject);
    procedure MenuViewFitClick(Sender: TObject);
    procedure MenuViewTrueSizeClick(Sender: TObject);
    procedure MenuHelpAboutClick(Sender: TObject);
    procedure MenuHelpUserGuideClick(Sender: TObject);
    procedure SystemOpenFiles(Sender: TObject; const FileNames: array of string);
    procedure StartApp(const ProgramFile, Missing, Failed: string; const Args: array of string);
  private
    FDocument: TPatternDocument;
    // An assistant (an MCP client such as Claude Code) working on the pattern
    // through opensloper-cli serve --connect
    FAutomation: TAutomation;
    // Claude in the side panel, with the user's own API key
    FAssistant: TAssistantPanel;
    FAutomationAction, FDisconnectAssistantAction: TAction;
    FSettings: TAppSettings;
    // The clipboard format of copied objects, registered on first use
    FFragmentFormat: TClipboardFormat;
    // Shared with the other apps, and changed through Edit → Preferences
    FPreferences: TPreferences;
    // Listening for the other apps, which say when they change the
    // preferences; nil when it could not start
    FAppLink: TAppLink;
    FRecent: TRecentMenu;
    // The actions, their icons and the command bar along the top
    FCommands: TCommandSet;
    // The drafting tools down the left
    FToolBar: TToolBar;
    FUndoAction, FRedoAction, FPieceFillsAction, FProblemsAction, FDependentsAction, FAllSizesAction, FSideAction, FRulersAction, FAnnotationsAction: TAction;
    FHidePieceAction, FShowPiecesAction, FIsolateAction, FBringToFrontAction, FSendToBackAction: TAction;
    // Enabled only while there is something for them to work on
    FSaveAction, FSaveAsAction, FExportDraftAction, FPublishAction, FDrapeAction, FFitAction: TAction;
    FDeleteAction, FLockAction, FUnlockAction: TAction;
    FCutAction, FCopyAction, FPasteAction: TAction;
    // The Tools menu's commands, for the canvas's right-click menu
    FSelectionActions: array[TSelectionCommand] of TAction;
    FConversionActions: array[TPointConversion] of TAction;
    FTransformActions: array[TTransformKind] of TAction;
    FContextMenu: TPopupMenu;
    FRulerTop: TPanel;
    FRulerCorner: TRulerCorner;
    FHorzRuler, FVertRuler: TCanvasRuler;
    FToolActions: array[TCanvasTool] of TAction;
    FLabelActions: array[TLabelMode] of TAction;
    FFitMapActions: array[TFitMapKind] of TAction;
    // The files the fit map was read from, with their ages, to read it again
    // when one changes
    FFitMapStamp: string;
    // The files the map was last read from, with the drape's other patterns
    // and the body's measurements, as PatternFitMap gives them
    FFitMapFiles: array of string;
    FRoleActions: array[TEdgeRole] of TAction;
    FRoleBox: TComboBox;
    FSidePanel: TSideTabs;
    FCloudFiles: TCloudBrowser;
    FExamples: TExamplesPanel;
    // The pattern's opening and saving in cloud storage, and its part of the
    // Cloud tab
    FCloud: TPatternCloud;
    FCloudTab: TCloudTab;
    FVersions: TEarlierVersions;
    FSideSplitter: TSplitter;
    FCanvasPanel: TPanel;
    FMaterials: TMaterialsPanel;
    FFeatures: TFeaturesPanel;
    FRoles: TRolesPanel;
    FCanvasHorzBar, FCanvasVertBar: TScrollBar;
    FObjects: TObjectsPanel;
    FGarment: TGarmentPanel;
    FVariables: TVariablesPanel;
    FMeasurements: TMeasurementsPanel;
    FProblemsList: TProblemsPanel;
    FNewSetDialog: TSaveDialog;
    FMeasurementWatch: TTimer;
    FWork: TWindowWork;
    FOpenSetAction: TAction;
    // The Materials dialog's list width, kept in the settings
    FMaterialSplit: integer;
    FCanvas: TPatternCanvas;
    FProperties: TPropertiesPanel;
    FShown: boolean;
    // A guided tour: its bubble over the window, and what it points at
    FTourAnchors: TTourAnchors;
    FTour: TTourPanel;
    FSuggestSeamsAction, FConvertUnitsAction: TAction;
    procedure CreateTour;
    procedure ToursClick(Sender: TObject);
    procedure TourHintStart(Sender: TObject);
    function TourUI: TTourUIState;
    procedure TourFollow(const UI: TTourUIState);
    procedure TourSave(Sender: TObject);
    procedure TourUndo(Sender: TObject);
    procedure TourStarted(Sender: TObject);
    procedure SideTabChange(Sender: TObject);
    procedure OpenExampleChosen(Sender: TObject; const Example: TExample);
    procedure CanvasAreaResize(Sender: TObject);
    procedure LoadSettings;
    procedure CreateCloud;
    procedure ShowCloudFile;
    procedure ShowHost;
    // Tells the Cloud and Claude tabs whether they are open
    procedure ShowCloudTab;
    procedure SetUpAssistant(OnCloud: boolean);
    procedure AssistantThroughChanged(Sender: TObject);
    procedure OpenCloudTab;
    function AskCloud(Question: TCloudQuestion; const FileName: string): boolean;
    procedure CloudOpening;
    procedure CloudOpened;
    function CloudReady(Waiting: boolean): boolean;
    procedure CloudSay(const Said: string);
    procedure CloudAccount;
    function SaveHere(const FileName: string): boolean;
    function PatternFolder: string;
    procedure SaveSettings;
    procedure ApplyPreferences;
    procedure EditPreferencesOn(Tab: TPreferencesTab);
    procedure PreferencesApplied(const Preferences: TPreferences);
    procedure PreferencesClick(Sender: TObject);
    function Connect: boolean;
    procedure AssistantSettingsClick(Sender: TObject);
    function AppLinkMessage(const Method: string; Params: TJSONObject): boolean;
    procedure StartAppLink(Data: PtrInt);
    procedure EditCutClick(Sender: TObject);
    procedure EditCopyClick(Sender: TObject);
    procedure PutOnClipboard(const Copied: TFragmentCopy);
    procedure EditPasteClick(Sender: TObject);
    function FragmentFormat: TClipboardFormat;
    function AddEditItem(AAction: TAction): TMenuItem;
    procedure SetLabelMode(Mode: TLabelMode);
    procedure CreateToolBars;
    procedure ToolBarResize(Sender: TObject);
    procedure CreateCommands;
    procedure CreateViewCommands;
    procedure LabelModeClick(Sender: TObject);
    procedure FitMapClick(Sender: TObject);
    function FitMapStamp: string;
    // Reads the fit map of the saved pattern again, while one is shown
    procedure ReadFitMap;
    procedure DrawRoleClick(Sender: TObject);
    procedure DrawRoleBoxChange(Sender: TObject);
    procedure SetDrawRole(Role: TEdgeRole);
    procedure CreateDrawRoleBox;
    procedure PieceFillsClick(Sender: TObject);
    procedure ProblemsClick(Sender: TObject);
    procedure PropertiesNotePreview(Sender: TObject; const NoteKey, Typed: string);
    procedure DependentsClick(Sender: TObject);
    procedure AllSizesClick(Sender: TObject);
    procedure CanvasAllSizesChange(Sender: TObject);
    procedure AnnotationsClick(Sender: TObject);
    procedure PieceViewClick(Sender: TObject);
    procedure CanvasNoteAdded(Sender: TObject);
    procedure CreateSidePanel;
    procedure SetSideShown(Shown: boolean);
    procedure SideCollapsedChange(Sender: TObject);
    procedure SideItemClick(Sender: TObject);
    procedure ListPanelMessage(Sender: TObject; const AText: string);
    procedure PropertiesSuggestChange(Sender: TObject);
    procedure PropertiesSuggestPreview(Sender: TObject; Shown: boolean; const GhostAt: TVec2; const Sizes: TGradeGhostArray);
    procedure PropertiesSuggestLabels(Sender: TObject);
    procedure GarmentHoverPiece(Sender: TObject; const PieceKey: string);
    procedure GarmentSelectPiece(Sender: TObject; const PieceKey: string);
    procedure ProblemSelect(Sender: TObject; const Key: string);
    procedure ProblemHover(Sender: TObject; const Key: string);
    procedure ProblemZoom(Sender: TObject; const Key: string);
    procedure ShowProblemsSection;
    procedure ObjectsSelect(Sender: TObject);
    procedure ObjectsZoom(Sender: TObject);
    procedure ObjectsDelete(Sender: TObject);
    procedure MeasurementsNewSet(Sender: TObject);
    procedure MeasurementsNewSetClick(Sender: TObject);
    procedure MaterialsEditClick(Sender: TObject);
    procedure MeasurementsEditSet(Sender: TObject);
    procedure MeasurementWatchTick(Sender: TObject);
    procedure CreateToolCommands;
    procedure CreateAssistanceCommands;
    procedure ToolClick(Sender: TObject);
    procedure SplitClick(Sender: TObject);
    procedure MergeClick(Sender: TObject);
    procedure RepeatClick(Sender: TObject);
    procedure BreakClick(Sender: TObject);
    procedure TransformClick(Sender: TObject);
    procedure GoToSourceClick(Sender: TObject);
    procedure EditLockClick(Sender: TObject);
    procedure SelectNextClick(Sender: TObject);
    procedure SelectPreviousClick(Sender: TObject);
    procedure StepSelection(Backwards: boolean);
    procedure EditUnlockClick(Sender: TObject);
    procedure ArcClick(Sender: TObject);
    procedure OffsetClick(Sender: TObject);
    procedure OffsetPieceClick(Sender: TObject);
    procedure RoundCornerClick(Sender: TObject);
    procedure ConvertClick(Sender: TObject);
    procedure InsertNodeClick(Sender: TObject);
    procedure RemoveNodeClick(Sender: TObject);
    procedure CornerNodeClick(Sender: TObject);
    procedure SmoothNodeClick(Sender: TObject);
    procedure ReplaceOutlineClick(Sender: TObject);
    procedure ConvertPointClick(Sender: TObject);
    procedure MarkingClick(Sender: TObject);
    procedure RemoveMarkingClick(Sender: TObject);
    procedure SuggestSeamsClick(Sender: TObject);
    procedure ConvertUnitsClick(Sender: TObject);
    procedure CanvasToolChange(Sender: TObject);
    procedure CanvasSelectionChange(Sender: TObject);
    procedure CanvasContextMenu(Sender: TObject; const Here: TStringArray; const ClickedKey: string; const ScreenAt: TPoint);
    function ContextAction(const Item: TContextItem): TAction;
    procedure ContextPickClick(Sender: TObject);
    procedure DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
    procedure CanvasCursorMove(Sender: TObject; const ModelPos: TVec2);
    procedure CanvasMessage(Sender: TObject; const AText: string);
    procedure StatusBarResize(Sender: TObject);
    procedure StatusBarMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure AutomationClick(Sender: TObject);
    procedure DisconnectAssistantClick(Sender: TObject);
    procedure AskClaudeClick(Sender: TObject);
    // Ask Claude and the Claude tab follow whether an API key is set
    procedure AutomationChanged(Sender: TObject);
    procedure StartAutomation;
    // For ui_state: the file, the selection, the label mode and the view
    function UIStateJSON: TJSONObject;
    function DisplayName: string;
    // True when there are no unsaved changes, or the user saved or discarded them
    function ConfirmDiscard: boolean;
    procedure TellRenamed;
    procedure OpenFile(const FileName: string);
    procedure CreateRulers;
    procedure SetRulersShown(Shown: boolean);
    procedure RulersClick(Sender: TObject);
    procedure CanvasViewChange(Sender: TObject);
    procedure CanvasCursorLeave(Sender: TObject);
    procedure RecentOpen(Sender: TObject; const FileName: string);
    function Save: boolean;
    function SaveAs: boolean;
    procedure UpdateTitle;
    procedure UpdateMenus;
    procedure UpdateStatus;
  end;

var
  MainForm: TMainForm;

implementation

uses
  Sloper.Editor.Captions, Math, process, Graphics, Clipbrd, Sloper.UI.Icons, Sloper.Editor.ObjectList, Sloper.Core.JSON, Sloper.Output.DraftSVG,
  Sloper.Core.Stamp, Sloper.Core.SvgImport,
  Sloper.Core.Seam, Sloper.Core.SeamSuggest, Sloper.Core.Version, Sloper.UI.About, Sloper.UI.Help,
  Sloper.Core.AppPaths, Sloper.Core.Measurements, Sloper.Core.Units, Sloper.Core.UnitConvert,
  Sloper.Core.Names, Sloper.Core.PatternCheck, Sloper.Core.RecentFiles, Sloper.Output.Layout, Sloper.Core.DrapeFile, Sloper.Core.Evaluator, Sloper.Core.Variables,
  Sloper.API.Server, Sloper.API.Endpoint, Sloper.Core.VariableImport, Sloper.Editor.PanelEdits, Sloper.UI.ToursDialog, Sloper.Editor.TransformPlace,
  Sloper.Editor.AllSizes, Sloper.Editor.ToolEdits, Sloper.Editor.UnitChoice, Sloper.Core.DrapeFit, Sloper.Output.DrapeExport, Sloper.Net.Host,
  Sloper.Net.CloudFiles, Sloper.UI.CloudPrompts, Sloper.Core.FileLimits, Sloper.Core.SeamlyPattern, Sloper.Editor.SeamlyImport, Sloper.UI.ReportWindow;

const
  // The tabs' keys in the side panel, and in the settings
  PROPERTIES_SECTION = 'properties';
  CLAUDE_SECTION = 'claude';
  PROBLEMS_SECTION = 'problems';
  MARKING_ICONS: array[TMarkingKind] of TAppIcon = (aiHole, aiPlacement, aiStitchHoles);
  MARKING_COMMANDS: array[TMarkingKind] of TSelectionCommand = (scMarkHole, scAttachMarking, scStitchHoles);
  TRANSFORM_ICONS: array[TTransformKind] of TAppIcon = (aiRotate, aiMirror, aiMove);
  CURSOR_DECIMALS: array[TMeasureUnit] of integer = (1, 2, 3);

  {$R *.lfm}

const
  PANEL_CURSOR = 0;
  PANEL_PROBLEMS = 1;
  PANEL_MEASUREMENTS = 2;
  PANEL_AUTOMATION = 3;
  // Starts with Claude allowed to connect
  AUTOMATION_SWITCH = '--automation';
  AUTOMATION_PANEL_PADDING96 = 16;
  PANEL_MESSAGE = 4;
  PROBLEMS_PANEL_WIDTH96 = 150;
  MEASUREMENT_WATCH_MILLISECONDS = 1000;

resourcestring
  rsMenuFile = '&File';
  rsMenuFileNew = '&New';
  rsMenuFileOpen = '&Open...';
  rsMenuFileSave = '&Save';
  rsMenuFileSaveAs = 'Save &As...';
  rsMenuFileMeasurements = '&Measurements';
  rsMenuMeasurementsNew = '&New Set...';
  rsMenuMeasurementsOpen = '&Open Set...';
  rsMenuMeasurementsEdit = '&Edit in Measurements App...';
  rsMenuFilePublish = '&Publish...';
  rsMenuFileDrape = '&Drape...';
  rsMenuFileExportDraft = 'E&xport Draft SVG...';
  rsMenuFileImportPattern = 'Import S&eamly2D Pattern...';
  rsImportPatternTitle = 'Import a Seamly2D Pattern';
  rsImportPatternFilter = 'Seamly2D and Valentina patterns (*.sm2d;*.val)|*.sm2d;*.SM2D;*.val;*.VAL|All files|*';
  rsImportPatternAskSet = 'The pattern uses the measurement file %s, which is not beside it. Choose the file now?';
  rsImportPatternSetTitle = 'Measurements for the Pattern';
  rsImportPatternSetFilter = 'Measurement files (*.smis;*.smms;*.vit;*.vst;*.slm)|*.smis;*.smms;*.vit;*.vst;*.slm';
  rsImportPatternDone = 'Imported %s';
  rsMenuFileImportVariables = '&Import Variables...';
  rsImportVariablesTitle = 'Import Variables';
  rsMenuFileImportStamp = 'Import SVG &Stamp...';
  rsImportStampTitle = 'Import SVG Stamp';
  rsImportStampFilter = 'SVG drawings (*.svg)|*.svg;*.SVG|All files|*';
  rsImportStampDone = 'Added the stamp %s';
  rsImportStampWarnings = 'The stamp was added, drawn differently from the file:';
  rsExportDraftFilter = 'SVG (*.svg)|*.svg';
  rsExportDraftUnnamed = 'draft';
  rsExportDraftDone = 'Wrote %s';
  rsExportDraftFailed = 'Could not write %s: %s';
  rsPublishSaveFirst = 'The publish app reads the saved file. Save your changes first?';
  rsPublishMissing = 'The publish app (opensloper-publish) was not found beside this program.';
  rsMeasurementsAppMissing = 'The measurements app (opensloper-measurements) was not found beside this program.';
  rsMeasurementsAppFailed = 'The measurements app could not be started: %s';
  rsMeasurementsReloaded = '%s changed, so it was read again';
  rsPublishFailed = 'The publish app could not be started: %s';
  rsDrapeSaveFirst = 'The drape app reads the saved file. Save your changes first?';
  rsDrapeMissing = 'The drape app (opensloper-drape) was not found beside this program.';
  rsDrapeFailed = 'The drape app could not be started: %s';
  rsMenuFileQuit = '&Quit';
  rsMenuEdit = '&Edit';
  rsMenuEditUndo = '&Undo';
  rsMenuEditUndoWhat = '&Undo %s';
  rsMenuEditRedo = '&Redo';
  rsMenuEditRedoWhat = '&Redo %s';
  rsMenuEditCut = 'Cu&t';
  rsMenuEditCopy = '&Copy';
  rsMenuEditPaste = '&Paste';
  rsMenuEditDelete = '&Delete';
  rsMenuEditLock = '&Lock';
  rsMenuEditSelectNext = 'Select Ne&xt';
  rsMenuEditSelectPrevious = 'Select Pre&vious';
  rsMenuEditUnlock = 'U&nlock';
  rsMenuEditPreferences = 'Pre&ferences...';
  rsMenuEditMaterials = '&Materials...';
  rsMenuView = '&View';
  rsMenuViewZoomIn = 'Zoom &In';
  rsMenuViewZoomOut = 'Zoom &Out';
  rsMenuViewFit = '&Fit Pattern';
  rsMenuViewTrueSize = '&True Size';
  rsTabMaterials = 'Materials';
  rsTabFeatures = 'Features';
  rsTabClaude = 'Claude';
  rsTabProblems = 'Problems';
  rsTabProblemsCount = 'Problems (%d)';
  rsTabLines = 'Lines';
  rsMenuViewSidePanel = '&Side Panel';
  rsMenuViewRulers = '&Rulers';
  rsTabProperties = 'Properties';
  rsTabObjects = 'Objects';
  rsTabGarment = 'Garment';
  rsTabVariables = 'Variables';
  rsTabMeasurements = 'Measurements';
  rsMenuViewLabels = '&Labels';
  rsMenuViewPieceFills = 'Piece &Fills';
  rsMenuViewProblems = 'Probl&ems';
  rsMenuViewDependents = '&Dependents';
  rsMenuViewAllSizes = 'All Si&zes';
  rsMenuViewAnnotations = '&Annotations';
  rsMenuViewHidePiece = '&Hide Piece';
  rsMenuViewShowPieces = 'Show All &Pieces';
  rsMenuViewIsolate = '&Isolate Piece';
  rsMenuViewBringToFront = 'Bring to &Front';
  rsMenuViewSendToBack = 'Send to &Back';
  rsMenuViewFitMap = 'Fit &Map';
  rsFitMapOff = '&Off';
  rsFitMapStretch = '&Stretch';
  rsFitMapEase = '&Ease';
  rsFitMapNotSaved = 'Save the pattern, make its drape with File -> Drape... and drape it in Blender to see its fit map';
  rsFitMapRead = 'Fit map of %s at frame %d in Blender: %s';
  rsFitMapNone = 'Fit map: %s places none of this pattern''s pieces';
  rsFitMapNoBody = 'Fit map: %s has no body, so there is no ease';
  rsPieceHiddenStatus = '%s; 1 piece hidden';
  rsPiecesHiddenStatus = '%s; %d pieces hidden';
  rsPieceIsolatedStatus = '%s; %s isolated';
  rsLabelsContextual = '&Contextual';
  rsLabelsAll = '&All (hold N)';
  rsLabelsNone = '&None';
  rsMenuTools = '&Tools';
  // The Assistance menu's own items, for any MCP client through
  // opensloper-cli serve --connect
  rsMenuAssistanceAllow = '&Allow Assistants to Connect';
  rsMenuAssistanceDisconnect = '&Disconnect Assistant';
  rsAssistantListening = 'An assistant can connect';
  rsAssistantConnected = 'Assistant connected · click to disconnect';
  rsAssistantCannotStart = 'Assistants cannot connect: %s';

  rsMenuToolsSplit = 'Sp&lit Edge';
  rsMenuToolsArc = 'A&rc';
  rsMenuToolsEdge = '&Edge';
  rsMenuToolsOffset = 'O&ffset';
  rsMenuToolsPoints = '&Points';
  rsMenuToolsMarkings = '&Markings';
  rsMenuToolsTransform = '&Transform';
  rsMenuOffsetLeft = 'Edge &Left';
  rsMenuOffsetRight = 'Edge &Right';
  rsMenuOffsetInside = '&Inside Piece';
  rsMenuOffsetOutside = '&Outside Piece';
  rsMenuToolsOffsetLeft = 'O&ffset Edge Left';
  rsMenuToolsOffsetRight = 'Offset Edge Ri&ght';
  rsMenuToolsOffsetInside = 'Offset Inside Piece';
  rsMenuToolsOffsetOutside = 'Offset Outside Piece';
  rsMenuToolsRoundCorner = 'Ro&und Corner';
  rsMenuToolsToLine = 'Change to Li&ne';
  rsMenuToolsToCurve = 'Change to Curv&e';
  rsMenuToolsInsertNode = '&Insert Node';
  rsMenuToolsRemoveNode = '&Remove Node';
  rsMenuToolsCornerNode = '&Corner Node';
  rsMenuToolsSmoothNode = 'S&mooth Node';
  rsMenuToolsReplaceInOutline = 'Re&place in Outline';
  rsMenuToolsReplaceOtherWay = 'Replace Other &Way Round';
  rsMenuToolsMerge = 'Merge &Points';
  rsMenuToolsBreak = '&Break Point';
  rsMenuToolsChangeTo = '&Change To';
  rsMenuPointFree = '&Free Point';
  rsMenuPointOffset = '&Offset Point';
  rsMenuPointAlongEdge = 'Point &Along Edge';
  rsMenuPointBetween = 'Point &Between Points';
  rsMenuPointIntersect = '&Intersection of Edges';
  rsMenuPointCircleEdge = '&Circle and Edge';
  rsMenuPointCircleCircle = 'Circle and Ci&rcle';
  rsMenuPointProject = 'Point &Projected onto Edge';
  rsMenuToolsRepeat = '&Repeat Points';
  rsMenuToolsHole = 'Mark &Hole';
  rsMenuToolsAttachLine = 'Attach Marking to &Piece';
  rsMenuToolsDrawAs = 'Draw &As';
  rsMenuToolsStitch = 'Mark &Stitch Holes';
  rsMenuToolsRemoveMarking = '&Remove Marking';
  rsMenuToolsRotate = '&Rotate Copy...';
  rsMenuToolsMirror = 'M&irror Copy...';
  rsMenuToolsMove = 'Mo&ve Copy...';
  rsMenuToolsGoToSource = '&Go to Source';
  rsMenuToolsSuggest = 'Suggest &Seams...';
  rsMenuToolsConvertUnits = 'Convert Pattern &Units...';
  rsHintKey = '%s (%s)';
  rsMenuHelp = '&Help';
  rsMenuHelpAbout = '&About OpenSloper';
  rsTitle = '%s%s - %s';
  rsPatternFilter = 'OpenSloper patterns (*.sloper)|*.sloper|All files|%s';
  rsMeasurementFilter = 'Measurement sets (*.slm)|*.slm|All files|%s';
  rsOpenFailed = 'Could not open %s:'#10'%s';
  rsSaveFailed = 'Could not save %s:'#10'%s';
  rsMeasurementsFailed = 'Could not use %s:'#10'%s';
  rsMeasurementsMissing = 'The pattern opened, but its measurements could not be loaded:'#10'%s';
  rsCursorAt = 'x %s   y %s %s';
  rsNoProblems = 'No problems';
  rsProblems = 'Problems: %d';
  rsRolesHidden = '%s; %d kinds of line hidden';
  rsRoleHidden = '%s; 1 kind of line hidden';
  rsNoMeasurements = 'No measurement set';
  rsCloudSetMissing = 'The pattern''s measurement file %s is not in its folder in cloud storage. ' +
    'Choose it with File > Measurements... and save.';
  rsCloudOpenThere = 'That is a copy of a file in cloud storage. Open it from the Cloud tab.';

  { TMainForm }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  MenuFile.Caption := rsMenuFile;
  MenuEdit.Caption := rsMenuEdit;
  MenuView.Caption := rsMenuView;
  MenuHelp.Caption := rsMenuHelp;

  OpenDialog.Filter := Format(rsPatternFilter, [AllFilesMask]);
  SaveDialog.Filter := OpenDialog.Filter;
  SaveDialog.DefaultExt := 'sloper';
  MeasurementsDialog.Filter := Format(rsMeasurementFilter, [AllFilesMask]);
  OpenDialog.InitialDir := TAppPaths.DefaultDocumentsDir;
  SaveDialog.InitialDir := OpenDialog.InitialDir;
  MeasurementsDialog.InitialDir := OpenDialog.InitialDir;

  FDocument := TPatternDocument.Create;
  FAutomation := TAutomation.Create(FDocument, @UIStateJSON);
  CreateToolBars;
  CreateCommands;
  FRecent := TRecentMenu.Create(Self, MenuFile, MenuFileOpen, rlPatterns, @RecentOpen);
  CreateSidePanel;
  CreateCloud;
  CreateViewCommands;
  CreateToolCommands;
  CreateAssistanceCommands;
  CreateDrawRoleBox;
  LoadSettings;
  FCanvasPanel := TPanel.Create(Self);
  FCanvasPanel.Parent := Self;
  FCanvasPanel.Align := alClient;
  FCanvasPanel.BevelOuter := bvNone;
  FCanvasHorzBar := TScrollBar.Create(Self);
  FCanvasHorzBar.Parent := FCanvasPanel;
  FCanvasHorzBar.Align := alBottom;
  FCanvasVertBar := TScrollBar.Create(Self);
  FCanvasVertBar.Parent := FCanvasPanel;
  FCanvasVertBar.Align := alRight;
  CreateRulers;
  FCanvas := TPatternCanvas.Create(Self);
  FCanvas.Parent := FCanvasPanel;
  FCanvas.Align := alClient;
  FCanvas.HorzBar := FCanvasHorzBar;
  FCanvas.VertBar := FCanvasVertBar;
  FCanvas.Document := FDocument;
  FCanvas.OnCursorMove := @CanvasCursorMove;
  FCanvas.OnCursorLeave := @CanvasCursorLeave;
  FCanvas.OnViewChange := @CanvasViewChange;
  FCanvas.OnMessage := @CanvasMessage;
  FCanvas.OnToolChange := @CanvasToolChange;
  FCanvas.OnSelectionChange := @CanvasSelectionChange;
  FCanvas.OnContextMenu := @CanvasContextMenu;
  FCanvas.OnNoteAdded := @CanvasNoteAdded;
  FCanvas.OnNoteEdit := @CanvasNoteAdded;
  FCanvas.OnAllSizesChange := @CanvasAllSizesChange;
  FProperties.OnNotePreview := @PropertiesNotePreview;
  SetLabelMode(FSettings.LabelMode);
  SetDrawRole(erOutline);
  FPieceFillsAction.Checked := FSettings.ShowPieceFills;
  FCanvas.ShowPieceFills := FSettings.ShowPieceFills;
  FProblemsAction.Checked := FSettings.ShowProblems;
  FCanvas.ShowProblems := FSettings.ShowProblems;
  FDependentsAction.Checked := FSettings.ShowDependents;
  FCanvas.ShowDependents := FSettings.ShowDependents;
  FAllSizesAction.Checked := FSettings.ShowAllSizes;
  FCanvas.ShowAllSizes := FSettings.ShowAllSizes;
  SetSideShown(FSettings.ShowSidePanel);
  SetRulersShown(FSettings.ShowRulers);
  FDocument.NewPattern(FPreferences.MeasureUnit);
  ApplyPreferences;
  CanvasToolChange(nil);
  ShowHost;
  FWork := TWindowWork.Create(Self, baDesign, FCloud, FCloudTab);
  FDocument.AddListener(@DocumentChanged);
  StatusBar.OnResize := @StatusBarResize;
  StatusBar.OnMouseUp := @StatusBarMouseUp;
  FAutomation.OnChange := @AutomationChanged;
  AutomationChanged(nil);
  UpdateTitle;
  UpdateMenus;
  UpdateStatus;
  Application.AddOnDropFilesHandler(@SystemOpenFiles);
  CreateTour;
  // Without it, preferences changed in another app show only after a restart
  Application.QueueAsyncCall(@StartAppLink, 0);
end;

// Once the message loop runs and the window is up, so that the listener's
// thread does not start while Qt is still setting the window up
procedure TMainForm.StartAppLink(Data: PtrInt);
var
  Reason: string;
begin
  FAppLink := TAppLink.Start(DESIGN_KIND, @AppLinkMessage, True, Reason);
end;

// Settings only arrange the window, so a problem with the file isn't worth
// stopping the user for: the defaults stand and the file is rewritten on exit
procedure TMainForm.LoadSettings;
var
  Err: string;
begin
  FSettings := TAppSettings.Create;
  FSettings.LoadFromFile(TAppPaths.SettingsFile, Err);
  FProperties.NameShare := FSettings.NameColumnShare;
  FMaterialSplit := FSettings.MaterialDialogSplit;
  FPreferences := FSettings.Preferences;
  FRoles.SetPresets(FSettings.RolePresets);
  StartSideTabs(FSidePanel, FCloudFiles, FExamples, FSettings.SideTab, PROPERTIES_SECTION);
end;

// Read again first, so that what the other apps saved in the same file while
// this one was open stays: only this window's own arrangement is written
procedure TMainForm.SaveSettings;
var
  Err: string;
begin
  FSettings.LoadFromFile(TAppPaths.SettingsFile, Err);
  FSettings.NameColumnShare := FProperties.NameShare;
  FSettings.LabelMode := FCanvas.LabelMode;
  FSettings.ShowPieceFills := FCanvas.ShowPieceFills;
  FSettings.ShowProblems := FCanvas.ShowProblems;
  FSettings.ShowDependents := FCanvas.ShowDependents;
  FSettings.ShowAllSizes := FCanvas.ShowAllSizes;
  FSettings.ShowSidePanel := FSidePanel.Visible;
  FSettings.SideTab := FSidePanel.KeptKey;
  FSettings.ShowRulers := FRulersAction.Checked;
  FSettings.MaterialDialogSplit := FMaterialSplit;
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  FSettings.SaveToFile(TAppPaths.SettingsFile, Err);
end;

// Rulers, grid and cursor position are in the pattern's unit, with the grid
// spacing the preferences give that unit
procedure TMainForm.ApplyPreferences;
var
  AUnit: TMeasureUnit;
begin
  AUnit := FDocument.Pattern.Units;
  FHorzRuler.MeasureUnit := AUnit;
  FVertRuler.MeasureUnit := AUnit;
  FRulerCorner.MeasureUnit := AUnit;
  FCanvas.SetGrid(FPreferences.GridSteps[AUnit], AUnit);
  FCanvas.SetRoleStyles(FPreferences.RoleStyles);
  FRoles.SetStyles(FPreferences.RoleStyles);
  FGarment.Light := GarmentLightOf(FPreferences);
  FAssistant.SharesMeasurements := FPreferences.AssistantMeasurements;
  FAutomation.SharesMeasurements := FPreferences.AssistantMeasurements;
end;

procedure TMainForm.EditPreferencesOn(Tab: TPreferencesTab);
begin
  EditPreferences(Self, Tab, @PreferencesApplied);
  FCloudTab.PreferencesClosed;
end;

procedure TMainForm.PreferencesApplied(const Preferences: TPreferences);
begin
  FPreferences := Preferences;
  ApplyPreferences;
  ShowHost;
  FWork.PreferencesChanged;
  // The key is saved with them
  FAssistant.KeyChanged;
  TellApps(APP_LINK_PREFERENCES, FAppLink);
end;

function TMainForm.Connect: boolean;
begin
  Result := EditCloudPreferences(Self, @PreferencesApplied);
  FCloudTab.PreferencesClosed;
end;

procedure TMainForm.PreferencesClick(Sender: TObject);
begin
  EditPreferencesOn(ptDesign);
end;

// What Claude uses, the key and the measurements are in Preferences
procedure TMainForm.AssistantSettingsClick(Sender: TObject);
begin
  EditPreferencesOn(ptAssistants);
end;

// Another app saved the preferences
function TMainForm.AppLinkMessage(const Method: string; Params: TJSONObject): boolean;
begin
  Result := Method = APP_LINK_PREFERENCES;
  if not Result then
    Exit;
  FPreferences := UserPreferences;
  ApplyPreferences;
  ShowHost;
  FWork.PreferencesChanged;
  PreferencesSavedElsewhere;
  // Another design window may have saved the key with them
  FAssistant.KeyChanged;
end;

procedure TMainForm.SetLabelMode(Mode: TLabelMode);
begin
  FCanvas.LabelMode := Mode;
  FLabelActions[Mode].Checked := True;
end;

// One section open at a time, each under its own header
procedure TMainForm.CreateSidePanel;

  function AddSection(const AKey, ACaption: string; Icon: TAppIcon; Panel: TWinControl; AtFoot: boolean = False): TWinControl;
  begin
    Panel.Parent := FSidePanel.AddSection(AKey, ACaption, Icon, AtFoot);
    Panel.Align := alClient;
    Result := Panel;
  end;

  function AddList(const AKey, ACaption: string; Icon: TAppIcon; Panel: TListPanel): TListPanel;
  begin
    AddSection(AKey, ACaption, Icon, Panel);
    Panel.Document := FDocument;
    Panel.OnMessage := @ListPanelMessage;
    Result := Panel;
  end;

begin
  FSidePanel := TSideTabs.Create(Self);
  FSidePanel.Parent := Self;
  FSidePanel.Align := alRight;
  FSidePanel.Width := Scale96ToForm(490);
  FCloudFiles := TCloudBrowser(AddSection(CLOUD_SECTION, rsIconTabCloud, aiCloudTab, TCloudBrowser.Create(Self)));
  FExamples := TExamplesPanel(AddSection(EXAMPLES_SECTION, rsIconTabExamples, aiExamplesTab, TExamplesPanel.Create(Self)));
  FExamples.SetExamples(PatternExamples, rsExamplesHint);
  FExamples.OnOpenExample := @OpenExampleChosen;
  FProperties := TPropertiesPanel(AddSection(PROPERTIES_SECTION, rsTabProperties, aiPropertiesTab, TPropertiesPanel.Create(Self)));
  FProperties.Document := FDocument;
  FProperties.OnMessage := @ListPanelMessage;
  FProperties.OnSuggestChange := @PropertiesSuggestChange;
  FProperties.OnSuggestPreview := @PropertiesSuggestPreview;
  FProperties.OnSuggestLabels := @PropertiesSuggestLabels;
  FObjects := TObjectsPanel(AddList('objects', rsTabObjects, aiObjectsTab, TObjectsPanel.Create(Self)));
  FObjects.OnSelect := @ObjectsSelect;
  FObjects.OnZoom := @ObjectsZoom;
  FObjects.OnDelete := @ObjectsDelete;
  FGarment := TGarmentPanel(AddSection('garment', rsTabGarment, aiGarmentTab, TGarmentPanel.Create(Self)));
  FGarment.Document := FDocument;
  FGarment.OnMessage := @ListPanelMessage;
  FGarment.OnHoverPiece := @GarmentHoverPiece;
  FGarment.OnSelectPiece := @GarmentSelectPiece;
  FVariables := TVariablesPanel(AddList('variables', rsTabVariables, aiVariablesTab, TVariablesPanel.Create(Self)));
  FVariables.OnImport := @ImportVariablesClick;
  FMeasurements := TMeasurementsPanel(AddList('measurements', rsTabMeasurements, aiMeasurements, TMeasurementsPanel.Create(Self)));
  FMeasurements.OnNewSet := @MeasurementsNewSet;
  FMeasurementWatch := TTimer.Create(Self);
  FMeasurementWatch.Interval := MEASUREMENT_WATCH_MILLISECONDS;
  FMeasurementWatch.OnTimer := @MeasurementWatchTick;
  FRoles := TRolesPanel(AddSection('lines', rsTabLines, aiLinesTab, TRolesPanel.Create(Self)));
  FRoles.Document := FDocument;
  FRoles.OnMessage := @ListPanelMessage;
  FMaterials := TMaterialsPanel(AddSection('materials', rsTabMaterials, aiMaterialsTab, TMaterialsPanel.Create(Self)));
  FMaterials.Document := FDocument;
  FMaterials.OnMessage := @ListPanelMessage;
  FMaterials.OnEdit := @MaterialsEditClick;
  FFeatures := TFeaturesPanel(AddSection('features', rsTabFeatures, aiFeaturesTab, TFeaturesPanel.Create(Self)));
  FFeatures.Document := FDocument;
  FFeatures.OnMessage := @ListPanelMessage;
  FAssistant := TAssistantPanel(AddSection(CLAUDE_SECTION, rsTabClaude, aiClaudeTab, TAssistantPanel.Create(Self)));
  FAssistant.Document := FDocument;
  FAssistant.WindowState := @UIStateJSON;
  FAssistant.OnSetUp := @SetUpAssistant;
  FAssistant.OnThroughChanged := @AssistantThroughChanged;
  // At the foot of the column, as in every app
  FProblemsList := TProblemsPanel(AddSection(PROBLEMS_SECTION, rsTabProblems, aiProblems, TProblemsPanel.Create(Self), True));
  FProblemsList.OnSelect := @ProblemSelect;
  FProblemsList.OnHover := @ProblemHover;
  FProblemsList.OnZoom := @ProblemZoom;
  FSideSplitter := TSplitter.Create(Self);
  FSideSplitter.Parent := Self;
  FSideSplitter.Align := alRight;
  FSideSplitter.Left := FSidePanel.Left - FSideSplitter.Width;
  FSidePanel.OnCollapsedChange := @SideCollapsedChange;
end;

procedure TMainForm.SetSideShown(Shown: boolean);
begin
  FSidePanel.Visible := Shown;
  // Both dock on the right, so the splitter goes just before the panel, between
  // it and the canvas, or it docks on the far side of it
  FSideSplitter.Left := FSidePanel.Left - FSideSplitter.Width;
  FSideSplitter.Visible := Shown and not FSidePanel.Collapsed;
  FSideAction.Checked := Shown;
  if Assigned(FCloudTab) then
    ShowCloudTab;
end;

// Folded down to its icons, the panel cannot be dragged wider
procedure TMainForm.SideCollapsedChange(Sender: TObject);
begin
  SetSideShown(FSidePanel.Visible);
end;

procedure TMainForm.SideItemClick(Sender: TObject);
begin
  SetSideShown(not FSidePanel.Visible);
end;

// A piece pointed at in the Garment tab shows on the canvas
procedure TMainForm.GarmentHoverPiece(Sender: TObject; const PieceKey: string);
begin
  FCanvas.OutsideHoverKey := PieceKey;
end;

procedure TMainForm.GarmentSelectPiece(Sender: TObject; const PieceKey: string);
begin
  FCanvas.SelectObjects([PieceKey]);
end;

// A problem with a measurement or variable is shown in its tab, and one with
// an object on the canvas, the Problems tab staying open
procedure TMainForm.ProblemSelect(Sender: TObject; const Key: string);
var
  Node: TEvalNode;
begin
  Node := FDocument.Pattern.FindNode(Key);
  if Node is TMeasurementNode then
  begin
    FSidePanel.ActiveContent := FMeasurements.Parent;
    FMeasurements.ChooseKeys([Copy(Key, 2, Length(Key) - 1)]);
  end
  else if Node is TVariable then
  begin
    FSidePanel.ActiveContent := FVariables.Parent;
    FVariables.ChooseKeys([Key]);
  end
  else if Assigned(Node) then
  begin
    FCanvas.SelectObjects([Key]);
    FCanvas.RevealSelection;
  end;
end;

procedure TMainForm.ProblemHover(Sender: TObject; const Key: string);
begin
  FCanvas.OutsideHoverKey := Key;
end;

procedure TMainForm.ProblemZoom(Sender: TObject; const Key: string);
begin
  if FDocument.Pattern.FindNode(Key) is TDraftObject then
    FCanvas.ZoomToSelection;
end;

// The side panel open at its Problems tab
procedure TMainForm.ShowProblemsSection;
begin
  if not FSidePanel.Visible then
    SetSideShown(True);
  FSidePanel.ActiveKey := PROBLEMS_SECTION;
end;

procedure TMainForm.ListPanelMessage(Sender: TObject; const AText: string);
begin
  StatusBar.Panels[PANEL_MESSAGE].Text := AText;
end;

// While a field's formula suggestions are open, dragging its point changes only that field
procedure TMainForm.PropertiesSuggestChange(Sender: TObject);
begin
  FCanvas.SetFieldLock(FProperties.SuggestKey, FProperties.SuggestField);
end;

procedure TMainForm.PropertiesSuggestPreview(Sender: TObject; Shown: boolean; const GhostAt: TVec2; const Sizes: TGradeGhostArray);
begin
  if Shown then
    FCanvas.ShowGhost(GhostAt, Sizes)
  else
    FCanvas.HideGhost;
end;

procedure TMainForm.PropertiesSuggestLabels(Sender: TObject);
begin
  FCanvas.SetExtraLabelKeys(FProperties.SuggestLabelKeys);
end;

procedure TMainForm.ObjectsSelect(Sender: TObject);
begin
  FCanvas.SelectObjects(FObjects.Selection);
  FCanvas.RevealSelection;
end;

procedure TMainForm.ObjectsZoom(Sender: TObject);
begin
  FCanvas.ZoomToSelection;
end;

procedure TMainForm.ObjectsDelete(Sender: TObject);
begin
  FCanvas.DeleteSelection;
end;

procedure TMainForm.MeasurementsEditSet(Sender: TObject);
var
  Args: array of string;
begin
  Args := [];
  // An example's or a tour's set is a file only once the pattern is saved
  if FDocument.MeasurementsInMemory and Assigned(FDocument.Measurements) and not Save then
    Exit;
  if FDocument.MeasurementPath <> '' then
    Args := [FDocument.MeasurementPath];
  // So it can list what this pattern needs; it reads the saved file
  if FDocument.FileName <> '' then
    Args := Concat(Args, [FDocument.FileName]);
  StartApp(TAppPaths.MeasurementsProgram, rsMeasurementsAppMissing, rsMeasurementsAppFailed, Args);
end;

// Another of the apps, given its file; Missing and Failed say what went wrong
procedure TMainForm.StartApp(const ProgramFile, Missing, Failed: string; const Args: array of string);
var
  Process: TProcess;
  Arg: string;
begin
  if ProgramFile = '' then
  begin
    MessageDlg(Missing, mtError, [mbOK], 0);
    Exit;
  end;
  Process := TProcess.Create(nil);
  try
    Process.Executable := ProgramFile;
    for Arg in Args do
      Process.Parameters.Add(Arg);
    try
      Process.Execute;
    except
      on Failure: EProcess do
        MessageDlg(Format(Failed, [Failure.Message]), mtError, [mbOK], 0);
    end;
  finally
    FreeAndNil(Process);
  end;
end;

// Files opened from the desktop while the app runs: on macOS the app bundle
// is the design app, so measurement files, layouts and drape files go to
// their own apps
procedure TMainForm.SystemOpenFiles(Sender: TObject; const FileNames: array of string);
var
  FileName, Extension: string;
begin
  for FileName in FileNames do
  begin
    Extension := LowerCase(ExtractFileExt(FileName));
    if Extension = MEASUREMENT_FILE_EXT then
      StartApp(TAppPaths.MeasurementsProgram, rsMeasurementsAppMissing, rsMeasurementsAppFailed, [FileName])
    else if Extension = LAYOUT_EXTENSION then
      StartApp(TAppPaths.PublishProgram, rsPublishMissing, rsPublishFailed, [FileName])
    else if Extension = DRAPE_EXTENSION then
      StartApp(TAppPaths.DrapeProgram, rsDrapeMissing, rsDrapeFailed, [FileName])
    else if ConfirmDiscard then
      OpenFile(FileName);
  end;
end;

// Unsaved edits in the Measurements tab are settled before the file they are
// for is read again
procedure TMainForm.MeasurementWatchTick(Sender: TObject);
begin
  if FMeasurements.HasPending and FDocument.MeasurementFileChanged then
  begin
    FMeasurementWatch.Enabled := False;
    try
      FMeasurements.ConfirmPending(False);
    finally
      FMeasurementWatch.Enabled := True;
    end;
  end;
  if FDocument.CheckMeasurementFile then
    StatusBar.Panels[PANEL_MESSAGE].Text := Format(rsMeasurementsReloaded, [ExtractFileName(FDocument.MeasurementPath)]);
  if (FCanvas.FitMapKind <> fmOff) and (FitMapStamp <> FFitMapStamp) then
    ReadFitMap;
end;

procedure TMainForm.MeasurementsNewSet(Sender: TObject);
var
  Err: string;
begin
  if not Assigned(FNewSetDialog) then
  begin
    FNewSetDialog := TSaveDialog.Create(Self);
    FNewSetDialog.Filter := MeasurementsDialog.Filter;
    FNewSetDialog.DefaultExt := 'slm';
    FNewSetDialog.InitialDir := MeasurementsDialog.InitialDir;
    FNewSetDialog.Options := FNewSetDialog.Options + [ofOverwritePrompt];
  end;
  if not FNewSetDialog.Execute then
    Exit;
  if not CreateMeasurementFile(FNewSetDialog.FileName, Err) or not FDocument.UseMeasurements(FNewSetDialog.FileName, Err) then
    MessageDlg(Format(rsMeasurementsFailed, [FNewSetDialog.FileName, Err]), mtError, [mbOK], 0);
end;

// Commands along the top, drafting tools down the left. Without the icon
// folder the buttons show their captions instead.
procedure TMainForm.CreateToolBars;
begin
  FCommands := TCommandSet.Create(Self, MainMenu);
  FToolBar := FCommands.AddBar(alLeft);
  // Sized by hand, so a short window wraps the tools into another column
  FToolBar.AutoSize := False;
  FToolBar.Width := FToolBar.ButtonWidth + Scale96ToForm(6);
  FToolBar.OnResize := @ToolBarResize;
end;

// As wide as the columns the buttons wrapped into
procedure TMainForm.ToolBarResize(Sender: TObject);
var
  Index, Right: integer;
begin
  Right := 0;
  for Index := 0 to FToolBar.ButtonCount - 1 do
    Right := Max(Right, FToolBar.Buttons[Index].Left + FToolBar.Buttons[Index].Width);
  Right := Right + FToolBar.Width - FToolBar.ClientWidth + Scale96ToForm(2);
  if (Right > Scale96ToForm(8)) and (Right <> FToolBar.Width) then
    FToolBar.Width := Right;
end;

// The File, Edit and View commands from the form, and the top toolbar
procedure TMainForm.CreateCommands;
var
  DrapeItem, ImportItem, StampItem, SeamlyItem: TMenuItem;
begin
  MenuFileNew.Action := FCommands.NewAction(rsMenuFileNew, aiNew, @MenuFileNewClick, CommandShortCut(kcNew));
  MenuFileOpen.Action := FCommands.NewAction(rsMenuFileOpen, aiOpen, @MenuFileOpenClick, CommandShortCut(kcOpen));
  // As Open does, it puts another pattern in the place of this one
  SeamlyItem := TMenuItem.Create(MenuFile);
  SeamlyItem.Action := FCommands.NewAction(rsMenuFileImportPattern, aiImport, @ImportPatternClick);
  MenuFile.Insert(MenuFile.IndexOf(MenuFileSave), SeamlyItem);
  FSaveAction := FCommands.NewAction(rsMenuFileSave, aiSave, @MenuFileSaveClick, CommandShortCut(kcSave));
  MenuFileSave.Action := FSaveAction;
  FSaveAsAction := FCommands.NewAction(rsMenuFileSaveAs, aiSaveAs, @MenuFileSaveAsClick, CommandShortCut(kcSaveAs));
  MenuFileSaveAs.Action := FSaveAsAction;
  // Open Set is also the toolbar's measurements button
  MenuFileMeasurements.Caption := rsMenuFileMeasurements;
  MenuFileMeasurements.ImageIndex := Ord(aiMeasurements);
  FCommands.AddMenuItem(MenuFileMeasurements, FCommands.NewAction(rsMenuMeasurementsNew, aiNew, @MeasurementsNewSetClick));
  FOpenSetAction := FCommands.NewAction(rsMenuMeasurementsOpen, aiMeasurements, @MenuFileMeasurementsClick, CommandShortCut(kcOpenMeasurements));
  FCommands.AddMenuItem(MenuFileMeasurements, FOpenSetAction);
  FCommands.AddMenuItem(MenuFileMeasurements, FCommands.NewAction(rsMenuMeasurementsEdit, aiOpen, @MeasurementsEditSet));
  FPublishAction := FCommands.NewAction(rsMenuFilePublish, aiPublish, @MenuFilePublishClick, CommandShortCut(kcPublish));
  MenuFilePublish.Action := FPublishAction;
  // Built here, beside Publish..., as the form file does not have it
  FDrapeAction := FCommands.NewAction(rsMenuFileDrape, aiDrape, @MenuFileDrapeClick, CommandShortCut(kcDrape));
  DrapeItem := TMenuItem.Create(MenuFile);
  DrapeItem.Action := FDrapeAction;
  MenuFile.Insert(MenuFile.IndexOf(MenuFilePublish) + 1, DrapeItem);
  FExportDraftAction := FCommands.NewAction(rsMenuFileExportDraft, aiExportDraft, @MenuFileExportDraftClick);
  MenuFileExportDraft.Action := FExportDraftAction;
  // Beside the measurements, the other values a pattern reads
  ImportItem := TMenuItem.Create(MenuFile);
  ImportItem.Action := FCommands.NewAction(rsMenuFileImportVariables, aiOpen, @ImportVariablesClick);
  MenuFile.Insert(MenuFile.IndexOf(MenuFileMeasurements) + 1, ImportItem);
  // A drawing from another app, placed as a note is
  StampItem := TMenuItem.Create(MenuFile);
  StampItem.Action := FCommands.NewAction(rsMenuFileImportStamp, aiOpen, @ImportStampClick);
  MenuFile.Insert(MenuFile.IndexOf(ImportItem) + 1, StampItem);
  MenuFileQuit.Action := FCommands.NewAction(rsMenuFileQuit, aiQuit, @MenuFileQuitClick, CommandShortCut(kcQuit));
  FUndoAction := FCommands.NewAction(rsMenuEditUndo, aiUndo, @MenuEditUndoClick, CommandShortCut(kcUndo));
  MenuEditUndo.Action := FUndoAction;
  FRedoAction := FCommands.NewAction(rsMenuEditRedo, aiRedo, @MenuEditRedoClick, CommandShortCut(kcRedo));
  MenuEditRedo.Action := FRedoAction;
  // In a text field Cut, Copy and Paste work on its text
  FCutAction := FCommands.NewAction(rsMenuEditCut, aiCut, @EditCutClick, CommandShortCut(kcCut));
  AddEditItem(FCutAction);
  FCopyAction := FCommands.NewAction(rsMenuEditCopy, aiCopy, @EditCopyClick, CommandShortCut(kcCopy));
  AddEditItem(FCopyAction);
  FPasteAction := FCommands.NewAction(rsMenuEditPaste, aiPaste, @EditPasteClick, CommandShortCut(kcPaste));
  AddEditItem(FPasteAction);
  // The canvas handles the Delete key, so typing in a field can still delete text
  FDeleteAction := FCommands.NewAction(rsMenuEditDelete, aiDelete, @MenuEditDeleteClick);
  MenuEditDelete.Action := FDeleteAction;
  MenuEdit.AddSeparator;
  FCommands.AddMenuItem(MenuEdit, FCommands.NewAction(rsMenuEditSelectNext, aiSelectNext, @SelectNextClick, CommandShortCut(kcSelectNext)));
  FCommands.AddMenuItem(MenuEdit, FCommands.NewAction(rsMenuEditSelectPrevious, aiSelectPrevious, @SelectPreviousClick,
    CommandShortCut(kcSelectPrevious)));
  MenuEdit.AddSeparator;
  FLockAction := FCommands.NewAction(rsMenuEditLock, aiLock, @EditLockClick);
  FCommands.AddMenuItem(MenuEdit, FLockAction);
  FUnlockAction := FCommands.NewAction(rsMenuEditUnlock, aiUnlock, @EditUnlockClick);
  FSelectionActions[scLock] := FLockAction;
  FSelectionActions[scUnlock] := FUnlockAction;
  FCommands.AddMenuItem(MenuEdit, FUnlockAction);
  MenuEdit.AddSeparator;
  FCommands.AddMenuItem(MenuEdit, FCommands.NewAction(rsMenuEditMaterials, aiPieceFills, @MaterialsEditClick));
  FCommands.AddMenuItem(MenuEdit, FCommands.NewAction(rsMenuEditPreferences, aiPreferences, @PreferencesClick, CommandShortCut(kcPreferences)));
  MenuViewZoomIn.Action := FCommands.NewAction(rsMenuViewZoomIn, aiZoomIn, @MenuViewZoomInClick, CommandShortCut(kcZoomIn));
  MenuViewZoomOut.Action := FCommands.NewAction(rsMenuViewZoomOut, aiZoomOut, @MenuViewZoomOutClick, CommandShortCut(kcZoomOut));
  FFitAction := FCommands.NewAction(rsMenuViewFit, aiFit, @MenuViewFitClick, CommandShortCut(kcFit));
  MenuViewFit.Action := FFitAction;
  MenuViewTrueSize.Action := FCommands.NewAction(rsMenuViewTrueSize, aiTrueSize, @MenuViewTrueSizeClick, CommandShortCut(kcTrueSize));
  MenuHelpAbout.Action := FCommands.NewAction(rsMenuHelpAbout, aiAbout, @MenuHelpAboutClick);
  FCommands.AddMenuItem(MenuHelp, FCommands.NewAction(rsMenuUserGuide, aiUserGuide, @MenuHelpUserGuideClick));
  FCommands.AddMenuItem(MenuHelp, FCommands.NewAction(rsTours, aiUserGuide, @ToursClick)).Hint := rsToursHint;
  // The guide first, as on every platform's Help menu
  MenuHelp.Remove(MenuHelpAbout);
  MenuHelp.Add(MenuHelpAbout);
  FCommands.AddButton(MenuFileNew.Action);
  FCommands.AddButton(MenuFileOpen.Action);
  FCommands.AddButton(MenuFileSave.Action);
  FCommands.AddDivider;
  FCommands.AddButton(FUndoAction);
  FCommands.AddButton(FRedoAction);
  FCommands.AddButton(MenuEditDelete.Action);
  FCommands.AddDivider;
  FCommands.AddButton(MenuViewZoomIn.Action);
  FCommands.AddButton(MenuViewZoomOut.Action);
  FCommands.AddButton(MenuViewFit.Action);
  FCommands.AddButton(MenuViewTrueSize.Action);
  FCommands.AddDivider;
  FCommands.AddButton(FOpenSetAction);
  FCommands.AddButton(MenuFilePublish.Action);
  FCommands.AddButton(FDrapeAction);
  FCommands.AddButton(MenuFileExportDraft.Action);
end;

// The side panel, label and fill toggles and the fit map at the end of the
// View menu; each label action's Tag is its TLabelMode, each fit map's its
// TFitMapKind
procedure TMainForm.CreateViewCommands;
const
  FIT_MAP_CAPTIONS: array[TFitMapKind] of string = (rsFitMapOff, rsFitMapStretch, rsFitMapEase);
var
  MenuLabels, MenuFitMap, Item: TMenuItem;
  Mode: TLabelMode;
  FitKind: TFitMapKind;
  Captions: array[TLabelMode] of string;
begin
  Captions[lmContextual] := rsLabelsContextual;
  Captions[lmAll] := rsLabelsAll;
  Captions[lmNone] := rsLabelsNone;
  FSideAction := FCommands.NewAction(rsMenuViewSidePanel, aiSidePanel, @SideItemClick);
  MenuView.Add(NewLine);
  FCommands.AddMenuItem(MenuView, FSideAction);
  FRulersAction := FCommands.NewAction(rsMenuViewRulers, aiRulers, @RulersClick, CommandShortCut(kcRulers));
  FCommands.AddMenuItem(MenuView, FRulersAction);
  MenuLabels := TMenuItem.Create(MainMenu);
  MenuLabels.Caption := rsMenuViewLabels;
  MenuLabels.ImageIndex := Ord(aiLabels);
  MenuView.Add(NewLine);
  MenuView.Add(MenuLabels);
  for Mode := Low(TLabelMode) to High(TLabelMode) do
  begin
    FLabelActions[Mode] := FCommands.NewAction(Captions[Mode], aiLabels, @LabelModeClick, 0, Ord(Mode));
    FLabelActions[Mode].ImageIndex := -1;
    FLabelActions[Mode].GroupIndex := 2;
    Item := FCommands.AddMenuItem(MenuLabels, FLabelActions[Mode]);
    Item.RadioItem := True;
  end;
  FPieceFillsAction := FCommands.NewAction(rsMenuViewPieceFills, aiPieceFills, @PieceFillsClick);
  FCommands.AddMenuItem(MenuView, FPieceFillsAction);
  FAnnotationsAction := FCommands.NewAction(rsMenuViewAnnotations, aiAnnotations, @AnnotationsClick);
  FCommands.AddMenuItem(MenuView, FAnnotationsAction);
  FProblemsAction := FCommands.NewAction(rsMenuViewProblems, aiProblems, @ProblemsClick);
  FCommands.AddMenuItem(MenuView, FProblemsAction);
  FDependentsAction := FCommands.NewAction(rsMenuViewDependents, aiDependents, @DependentsClick);
  FCommands.AddMenuItem(MenuView, FDependentsAction);
  FAllSizesAction := FCommands.NewAction(rsMenuViewAllSizes, aiAllSizes, @AllSizesClick);
  FCommands.AddMenuItem(MenuView, FAllSizesAction);
  MenuFitMap := TMenuItem.Create(MainMenu);
  MenuFitMap.Caption := rsMenuViewFitMap;
  MenuFitMap.ImageIndex := Ord(aiFitMap);
  MenuView.Add(MenuFitMap);
  for FitKind := Low(TFitMapKind) to High(TFitMapKind) do
  begin
    FFitMapActions[FitKind] := FCommands.NewAction(FIT_MAP_CAPTIONS[FitKind], aiFitMap, @FitMapClick, 0, Ord(FitKind));
    FFitMapActions[FitKind].ImageIndex := -1;
    FFitMapActions[FitKind].GroupIndex := 4;
    FCommands.AddMenuItem(MenuFitMap, FFitMapActions[FitKind]).RadioItem := True;
  end;
  FFitMapActions[fmOff].Checked := True;
  // For overlapping pieces: view state, outside undo
  MenuView.Add(NewLine);
  FHidePieceAction := FCommands.NewAction(rsMenuViewHidePiece, aiHidePiece, @PieceViewClick, 0, Ord(pvHide));
  FCommands.AddMenuItem(MenuView, FHidePieceAction);
  FShowPiecesAction := FCommands.NewAction(rsMenuViewShowPieces, aiShowPieces, @PieceViewClick, 0, Ord(pvShowAll));
  FCommands.AddMenuItem(MenuView, FShowPiecesAction);
  FIsolateAction := FCommands.NewAction(rsMenuViewIsolate, aiIsolate, @PieceViewClick, 0, Ord(pvIsolate));
  FCommands.AddMenuItem(MenuView, FIsolateAction);
  FBringToFrontAction := FCommands.NewAction(rsMenuViewBringToFront, aiBringToFront, @PieceViewClick, 0, Ord(pvBringToFront));
  FCommands.AddMenuItem(MenuView, FBringToFrontAction);
  FSendToBackAction := FCommands.NewAction(rsMenuViewSendToBack, aiSendToBack, @PieceViewClick, 0, Ord(pvSendToBack));
  FCommands.AddMenuItem(MenuView, FSendToBackAction);
end;

// Each action's Tag is its TPieceViewCommand
procedure TMainForm.PieceViewClick(Sender: TObject);
begin
  FCanvas.RunPieceView(TPieceViewCommand(TComponent(Sender).Tag));
end;

// Kept in the pattern's view, outside undo, like the hidden roles
procedure TMainForm.AnnotationsClick(Sender: TObject);
begin
  FDocument.Pattern.View.HideAnnotations := not FDocument.Pattern.View.HideAnnotations;
  FDocument.ViewChanged;
  FCanvas.Invalidate;
end;

// A note placed or double-clicked: its text is typed in the properties, which
// share the side panel with the lists, so the panel is shown if it was hidden
procedure TMainForm.CanvasNoteAdded(Sender: TObject);
begin
  if not FSidePanel.Visible then
    SetSideShown(True);
  FSidePanel.ActiveContent := FProperties.Parent;
  FProperties.FocusNoteText;
end;

procedure TMainForm.PropertiesNotePreview(Sender: TObject; const NoteKey, Typed: string);
begin
  FCanvas.PreviewNoteText(NoteKey, Typed);
end;

procedure TMainForm.PieceFillsClick(Sender: TObject);
begin
  FPieceFillsAction.Checked := not FPieceFillsAction.Checked;
  FCanvas.ShowPieceFills := FPieceFillsAction.Checked;
end;

procedure TMainForm.ProblemsClick(Sender: TObject);
begin
  FProblemsAction.Checked := not FProblemsAction.Checked;
  FCanvas.ShowProblems := FProblemsAction.Checked;
end;

procedure TMainForm.DependentsClick(Sender: TObject);
begin
  FDependentsAction.Checked := not FDependentsAction.Checked;
  FCanvas.ShowDependents := FDependentsAction.Checked;
end;

// The Problems tab lists the pieces that fail at the other sizes too
procedure TMainForm.AllSizesClick(Sender: TObject);
begin
  FAllSizesAction.Checked := not FAllSizesAction.Checked;
  FCanvas.ShowAllSizes := FAllSizesAction.Checked;
  UpdateStatus;
end;

procedure TMainForm.CanvasAllSizesChange(Sender: TObject);
begin
  UpdateStatus;
end;

procedure TMainForm.LabelModeClick(Sender: TObject);
begin
  SetLabelMode(TLabelMode(TComponent(Sender).Tag));
end;

procedure TMainForm.FitMapClick(Sender: TObject);
var
  Kind: TFitMapKind;
begin
  Kind := TFitMapKind(TComponent(Sender).Tag);
  FFitMapActions[Kind].Checked := True;
  FCanvas.FitMapKind := Kind;
  ReadFitMap;
end;

// The pattern's own drape, its result, the pattern and its measurements as
// saved, and every file the map was read from: a change to any can change
// the map
function TMainForm.FitMapStamp: string;
var
  DrapeFile, Each: string;
begin
  if FDocument.FileName = '' then
    Exit('');
  DrapeFile := PatternDrapeFile(FDocument.FileName);
  Result := string.Join('|', [FDocument.FileName, IntToStr(FileAge(FDocument.FileName)), IntToStr(FileAge(DrapeFile)),
    IntToStr(FileAge(DrapeExportFiles(DrapeExportTarget(DrapeFile)).Draped)), IntToStr(FileAge(FDocument.MeasurementPath))]);
  for Each in FFitMapFiles do
    Result := Result + '|' + IntToStr(FileAge(Each));
end;

procedure TMainForm.ReadFitMap;
var
  Map: TFitMap;
  Err, Title, DrapeName: string;
  Names: TStringArray;
  Piece: TFitMapPiece;
begin
  Map := Default(TFitMap);
  FFitMapFiles := nil;
  if FCanvas.FitMapKind = fmOff then
  begin
    FFitMapStamp := FitMapStamp;
    FCanvas.SetFitMap(Map, '');
    Exit;
  end;
  if FDocument.FileName = '' then
    Err := rsFitMapNotSaved
  else if PatternFitMap(FDocument.FileName, Map, Err, CloudFolder) then
  begin
    DrapeName := ExtractFileName(PatternDrapeFile(FDocument.FileName));
    Names := nil;
    for Piece in Map.Pieces do
      Insert(Piece.Name, Names, Length(Names));
    if Length(Map.Pieces) = 0 then
      Err := Format(rsFitMapNone, [DrapeName])
    else if (FCanvas.FitMapKind = fmEase) and not Map.HasBody then
      Err := Format(rsFitMapNoBody, [DrapeName])
    else
      Err := Format(rsFitMapRead, [DrapeName, Map.Frame, string.Join(', ', Names)]);
  end;
  if FCanvas.FitMapKind = fmStretch then
    Title := rsFitMapStretchTitle
  else
    Title := rsFitMapEaseTitle;
  FCanvas.SetFitMap(Map, Title);
  // Read or not, a change to any of its files may change what it says
  FFitMapFiles := Map.Files;
  FFitMapStamp := FitMapStamp;
  // The files are beside the pattern, so their folder goes without saying
  if FDocument.FileName <> '' then
    Err := StringReplace(Err, ExtractFilePath(ExpandFileName(FDocument.FileName)), '', [rfReplaceAll]);
  StatusBar.Panels[PANEL_MESSAGE].Text := Err;
end;

// Each role action's Tag is its TEdgeRole
procedure TMainForm.DrawRoleClick(Sender: TObject);
begin
  SetDrawRole(TEdgeRole(TComponent(Sender).Tag));
end;

procedure TMainForm.DrawRoleBoxChange(Sender: TObject);
begin
  if FRoleBox.ItemIndex >= 0 then
    SetDrawRole(TEdgeRole(FRoleBox.ItemIndex));
  FCanvas.SetFocus;
end;

procedure TMainForm.SetDrawRole(Role: TEdgeRole);
begin
  FCanvas.DrawRole := Role;
  FRoleActions[Role].Checked := True;
  FRoleBox.ItemIndex := Ord(Role);
  if Assigned(FTour) then
    FTour.WindowChanged;
end;

// On the command bar, so the role new lines take is always in sight
procedure TMainForm.CreateDrawRoleBox;
var
  Role: TEdgeRole;
begin
  FCommands.AddDivider;
  FRoleBox := TComboBox.Create(Self);
  FRoleBox.Style := csDropDownList;
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
    FRoleBox.Items.Add(StripHotkey(FRoleActions[Role].Caption));
  FRoleBox.Width := Scale96ToForm(120);
  FRoleBox.Hint := rsDrawRoleHint;
  FRoleBox.ShowHint := True;
  FRoleBox.OnChange := @DrawRoleBoxChange;
  FRoleBox.Parent := FCommands.Bar;
end;

// The Tools menu and the toolbar down the left, in the same order. Each
// action's Tag is its TCanvasTool, TMarkingKind, TTransformKind or
// TOffsetSide, or Ord(True) for inside a piece.
procedure TMainForm.CreateToolCommands;
var
  MenuTools, Item: TMenuItem;
  Tool: TCanvasTool;
  Info: TCanvasToolInfo;
  TransformCaptions: array[TTransformKind] of string;
  MarkingCaptions: array[TMarkingKind] of string;
  Marking: TMarkingKind;
  Kind: TTransformKind;
  SubMenu: TMenuItem;
  OffsetAction, ConvertAction, SourceAction: TAction;
  Role: TEdgeRole;
  Conversion: TPointConversion;
  PointCaptions: array[TPointConversion] of string;

  procedure AddCommand(AParent: TMenuItem; AAction: TAction);
  begin
    FCommands.AddMenuItem(AParent, AAction);
    FCommands.AddButton(AAction, False, FToolBar);
  end;

  procedure AddBreak;
  begin
    MenuTools.Add(NewLine);
    FCommands.AddDivider(FToolBar);
  end;

  // For the right-click menu, which shows the same action
  function Keep(Command: TSelectionCommand; AAction: TAction): TAction;
  begin
    FSelectionActions[Command] := AAction;
    Result := AAction;
  end;

  function AddSubmenu(const ACaption: string): TMenuItem;
  begin
    Result := TMenuItem.Create(MenuTools);
    Result.Caption := ACaption;
    MenuTools.Add(Result);
  end;

  // A shorter caption in its submenu; the action keeps the full one for its
  // toolbar hint. LCL leaves a caption alone once it differs from the action's.
  procedure AddShortItem(AParent: TMenuItem; AAction: TAction; const ACaption: string);
  begin
    FCommands.AddMenuItem(AParent, AAction).Caption := ACaption;
  end;

begin
  PointCaptions[pcFree] := rsMenuPointFree;
  PointCaptions[pcOffset] := rsMenuPointOffset;
  PointCaptions[pcAlongEdge] := rsMenuPointAlongEdge;
  PointCaptions[pcBetween] := rsMenuPointBetween;
  PointCaptions[pcIntersect] := rsMenuPointIntersect;
  PointCaptions[pcCircleEdge] := rsMenuPointCircleEdge;
  PointCaptions[pcCircleCircle] := rsMenuPointCircleCircle;
  PointCaptions[pcProject] := rsMenuPointProject;
  MarkingCaptions[mkPoint] := rsMenuToolsHole;
  MarkingCaptions[mkLine] := rsMenuToolsAttachLine;
  MarkingCaptions[mkStitchHoles] := rsMenuToolsStitch;
  TransformCaptions[tkRotate] := rsMenuToolsRotate;
  TransformCaptions[tkMirror] := rsMenuToolsMirror;
  TransformCaptions[tkMove] := rsMenuToolsMove;
  MenuTools := TMenuItem.Create(MainMenu);
  MenuTools.Caption := rsMenuTools;
  MainMenu.Items.Insert(MainMenu.Items.IndexOf(MenuHelp), MenuTools);
  // The canvas reads the tool keys itself, so they are in the caption only
  for Tool := Low(TCanvasTool) to High(TCanvasTool) do
  begin
    Info := CanvasToolInfo(Tool);
    FToolActions[Tool] := FCommands.NewAction(Format(rsHintKey, [Info.Caption, ShortcutInfo(Info.Command).Keys]), Info.Icon, @ToolClick, 0, Ord(Tool));
    FToolActions[Tool].GroupIndex := 1;
    Item := FCommands.AddMenuItem(MenuTools, FToolActions[Tool]);
    Item.RadioItem := True;
    FCommands.AddButton(FToolActions[Tool], True, FToolBar);
  end;
  AddCommand(MenuTools, Keep(scArc, FCommands.NewAction(rsMenuToolsArc, aiArc, @ArcClick)));
  AddBreak;
  SubMenu := AddSubmenu(rsMenuToolsEdge);
  AddCommand(SubMenu, Keep(scSplitEdge, FCommands.NewAction(rsMenuToolsSplit, aiSplit, @SplitClick)));
  AddCommand(SubMenu, Keep(scRoundCorner, FCommands.NewAction(rsMenuToolsRoundCorner, aiRoundCorner, @RoundCornerClick)));
  // Menu only: on the toolbar they would look like the Line and Curve tools
  SubMenu.Add(NewLine);
  FCommands.AddMenuItem(SubMenu, Keep(scToLine, FCommands.NewAction(rsMenuToolsToLine, aiToLine, @ConvertClick, 0, Ord(False))));
  FCommands.AddMenuItem(SubMenu, Keep(scToCurve, FCommands.NewAction(rsMenuToolsToCurve, aiToCurve, @ConvertClick, 0, Ord(True))));
  FCommands.AddMenuItem(SubMenu, Keep(scInsertNode, FCommands.NewAction(rsMenuToolsInsertNode, aiInsertNode, @InsertNodeClick)));
  FCommands.AddMenuItem(SubMenu, Keep(scRemoveNode, FCommands.NewAction(rsMenuToolsRemoveNode, aiRemoveNode, @RemoveNodeClick)));
  FCommands.AddMenuItem(SubMenu, Keep(scCornerNode, FCommands.NewAction(rsMenuToolsCornerNode, aiCornerNode, @CornerNodeClick)));
  FCommands.AddMenuItem(SubMenu, Keep(scSmoothNode, FCommands.NewAction(rsMenuToolsSmoothNode, aiSmoothNode, @SmoothNodeClick)));
  SubMenu.Add(NewLine);
  FCommands.AddMenuItem(SubMenu, Keep(scReplaceInOutline, FCommands.NewAction(rsMenuToolsReplaceInOutline, aiReplaceInOutline,
    @ReplaceOutlineClick, 0, Ord(False))));
  FCommands.AddMenuItem(SubMenu, Keep(scReplaceOtherWay, FCommands.NewAction(rsMenuToolsReplaceOtherWay, aiReplaceInOutline,
    @ReplaceOutlineClick, 0, Ord(True))));
  SubMenu := AddSubmenu(rsMenuToolsOffset);
  OffsetAction := Keep(scOffsetLeft, FCommands.NewAction(rsMenuToolsOffsetLeft, aiOffsetLeft, @OffsetClick, 0, Ord(osLeft)));
  AddShortItem(SubMenu, OffsetAction, rsMenuOffsetLeft);
  FCommands.AddButton(OffsetAction, False, FToolBar);
  OffsetAction := Keep(scOffsetRight, FCommands.NewAction(rsMenuToolsOffsetRight, aiOffsetRight, @OffsetClick, 0, Ord(osRight)));
  AddShortItem(SubMenu, OffsetAction, rsMenuOffsetRight);
  FCommands.AddButton(OffsetAction, False, FToolBar);
  // Menu only, as their icons would look like the two above
  AddShortItem(SubMenu, Keep(scOffsetInside, FCommands.NewAction(rsMenuToolsOffsetInside, aiOffsetRight, @OffsetPieceClick, 0, Ord(True))),
    rsMenuOffsetInside);
  AddShortItem(SubMenu, Keep(scOffsetOutside, FCommands.NewAction(rsMenuToolsOffsetOutside, aiOffsetLeft, @OffsetPieceClick, 0, Ord(False))),
    rsMenuOffsetOutside);
  FCommands.AddDivider(FToolBar);
  SubMenu := AddSubmenu(rsMenuToolsPoints);
  AddCommand(SubMenu, Keep(scMergePoints, FCommands.NewAction(rsMenuToolsMerge, aiMergePoints, @MergeClick)));
  AddCommand(SubMenu, Keep(scBreakPoint, FCommands.NewAction(rsMenuToolsBreak, aiBreakPoint, @BreakClick)));
  AddCommand(SubMenu, Keep(scRepeat, FCommands.NewAction(rsMenuToolsRepeat, aiRepeat, @RepeatClick)));
  // Menu only: the point is the first selected, the rest what it is placed from
  Item := TMenuItem.Create(SubMenu);
  Item.Caption := rsMenuToolsChangeTo;
  SubMenu.Add(NewLine);
  SubMenu.Add(Item);
  for Conversion := Low(TPointConversion) to High(TPointConversion) do
  begin
    ConvertAction := FCommands.NewAction(PointCaptions[Conversion], aiLine, @ConvertPointClick, 0, Ord(Conversion));
    ConvertAction.ImageIndex := -1;
    ConvertAction.Hint := PointConversionHint(Conversion);
    FConversionActions[Conversion] := ConvertAction;
    FCommands.AddMenuItem(Item, ConvertAction);
  end;
  AddBreak;
  SubMenu := AddSubmenu(rsMenuToolsMarkings);
  for Marking := Low(TMarkingKind) to High(TMarkingKind) do
    AddCommand(SubMenu, Keep(MARKING_COMMANDS[Marking], FCommands.NewAction(MarkingCaptions[Marking], MARKING_ICONS[Marking], @MarkingClick, 0,
      Ord(Marking))));
  SubMenu.Add(NewLine);
  AddCommand(SubMenu, Keep(scRemoveMarking, FCommands.NewAction(rsMenuToolsRemoveMarking, aiRemoveMarking, @RemoveMarkingClick)));
  SubMenu := AddSubmenu(rsMenuToolsDrawAs);
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
  begin
    FRoleActions[Role] := FCommands.NewAction(RoleCaption(Role), aiLine, @DrawRoleClick, 0, Ord(Role));
    FRoleActions[Role].ImageIndex := -1;
    FRoleActions[Role].GroupIndex := 3;
    Item := FCommands.AddMenuItem(SubMenu, FRoleActions[Role]);
    Item.RadioItem := True;
  end;
  AddBreak;
  SubMenu := AddSubmenu(rsMenuToolsTransform);
  for Kind := Low(TTransformKind) to High(TTransformKind) do
  begin
    FTransformActions[Kind] := FCommands.NewAction(TransformCaptions[Kind], TRANSFORM_ICONS[Kind], @TransformClick, 0, Ord(Kind));
    AddCommand(SubMenu, FTransformActions[Kind]);
  end;
  // Menu only: it finds rather than makes, and double-clicking a copy does it too
  SubMenu.Add(NewLine);
  SourceAction := Keep(scGoToSource, FCommands.NewAction(rsMenuToolsGoToSource, aiMove, @GoToSourceClick));
  SourceAction.ImageIndex := -1;
  FCommands.AddMenuItem(SubMenu, SourceAction);
  FSuggestSeamsAction := FCommands.NewAction(rsMenuToolsSuggest, aiSuggestSeams, @SuggestSeamsClick);
  AddCommand(MenuTools, FSuggestSeamsAction);
  // Menu only: a rare command, with no icon of its own
  MenuTools.Add(NewLine);
  ConvertAction := FCommands.NewAction(rsMenuToolsConvertUnits, aiSuggestSeams, @ConvertUnitsClick);
  ConvertAction.ImageIndex := -1;
  FCommands.AddMenuItem(MenuTools, ConvertAction);
  FConvertUnitsAction := ConvertAction;
end;

// Between Tools and Help. Menu only, with no icons: none of them draws.
procedure TMainForm.CreateAssistanceCommands;
var
  MenuAssistance: TMenuItem;

  function MenuAction(const ACaption: string; AHandler: TNotifyEvent): TAction;
  begin
    Result := FCommands.NewAction(ACaption, aiSuggestSeams, AHandler);
    Result.ImageIndex := -1;
    FCommands.AddMenuItem(MenuAssistance, Result);
  end;

begin
  MenuAssistance := TMenuItem.Create(MainMenu);
  MenuAssistance.Caption := rsMenuAssistance;
  MainMenu.Items.Insert(MainMenu.Items.IndexOf(MenuHelp), MenuAssistance);
  AddAssistantItems(FCommands, MenuAssistance, @AskClaudeClick, @AssistantSettingsClick);
  MenuAssistance.Add(NewLine);
  FAutomationAction := MenuAction(rsMenuAssistanceAllow, @AutomationClick);
  FAutomationAction.AutoCheck := False;
  FDisconnectAssistantAction := MenuAction(rsMenuAssistanceDisconnect, @DisconnectAssistantClick);
  FDisconnectAssistantAction.Enabled := False;
end;

// Opens the Claude tab with the cursor in the question. When there is none to
// ask, the tab says how to set Claude up.
procedure TMainForm.AskClaudeClick(Sender: TObject);
begin
  SetSideShown(True);
  FSidePanel.ActiveKey := CLAUDE_SECTION;
  FAssistant.FocusQuestion;
end;

procedure TMainForm.MarkingClick(Sender: TObject);
begin
  FCanvas.MarkSelection(TMarkingKind(TComponent(Sender).Tag));
  FCanvas.SetFocus;
end;

procedure TMainForm.RemoveMarkingClick(Sender: TObject);
begin
  FCanvas.UnmarkSelection;
  FCanvas.SetFocus;
end;


procedure TMainForm.OffsetClick(Sender: TObject);
begin
  FCanvas.OffsetSelection(TOffsetSide(TComponent(Sender).Tag));
  FCanvas.SetFocus;
end;

procedure TMainForm.OffsetPieceClick(Sender: TObject);
begin
  FCanvas.OffsetSelectionInPiece(TComponent(Sender).Tag = Ord(True));
  FCanvas.SetFocus;
end;

procedure TMainForm.ConvertClick(Sender: TObject);
begin
  FCanvas.ConvertSelection(TComponent(Sender).Tag = Ord(True));
  FCanvas.SetFocus;
end;

procedure TMainForm.InsertNodeClick(Sender: TObject);
begin
  FCanvas.InsertNodeSelection;
  FCanvas.SetFocus;
end;

procedure TMainForm.CornerNodeClick(Sender: TObject);
begin
  FCanvas.CornerNodeSelection(True);
end;

procedure TMainForm.SmoothNodeClick(Sender: TObject);
begin
  FCanvas.CornerNodeSelection(False);
end;

procedure TMainForm.ReplaceOutlineClick(Sender: TObject);
begin
  FCanvas.ReplaceOutlineSelection(TComponent(Sender).Tag = Ord(True));
  FCanvas.SetFocus;
end;

procedure TMainForm.RemoveNodeClick(Sender: TObject);
begin
  FCanvas.RemoveNodeSelection;
  FCanvas.SetFocus;
end;

procedure TMainForm.ConvertPointClick(Sender: TObject);
begin
  FCanvas.ConvertPointSelection(TPointConversion(TComponent(Sender).Tag));
  FCanvas.SetFocus;
end;

procedure TMainForm.MergeClick(Sender: TObject);
begin
  FCanvas.MergeSelection;
  FCanvas.SetFocus;
end;

procedure TMainForm.RepeatClick(Sender: TObject);
begin
  FCanvas.AddRepeatAtSelection;
  FCanvas.SetFocus;
end;

procedure TMainForm.BreakClick(Sender: TObject);
begin
  FCanvas.BreakSelection;
  FCanvas.SetFocus;
end;

procedure TMainForm.RoundCornerClick(Sender: TObject);
begin
  FCanvas.RoundSelectedCorner;
  FCanvas.SetFocus;
end;

procedure TMainForm.ArcClick(Sender: TObject);
begin
  FCanvas.AddArcHere;
  FCanvas.SetFocus;
end;

procedure TMainForm.TransformClick(Sender: TObject);
begin
  FCanvas.StartTransform(TTransformKind(TComponent(Sender).Tag));
  FCanvas.SetFocus;
end;

procedure TMainForm.GoToSourceClick(Sender: TObject);
begin
  FCanvas.GoToSource;
  FCanvas.SetFocus;
end;

procedure TMainForm.SplitClick(Sender: TObject);
begin
  FCanvas.SplitSelection;
end;

// All the seams ticked are one undo step (AddSuggestedSeams), as in the web app
procedure TMainForm.SuggestSeamsClick(Sender: TObject);
var
  Suggestions, Chosen: TSeamSuggestionArray;
begin
  Suggestions := SuggestSeams(FDocument.Pattern);
  if Length(Suggestions) = 0 then
  begin
    CanvasMessage(Self, rsToolNoSuggestions);
    Exit;
  end;
  Chosen := ChooseSeams(Self, FDocument.Pattern, Suggestions);
  if Length(Chosen) = 0 then
    Exit;
  FCanvas.ApplyEdit(AddSuggestedSeams(FDocument, Chosen));
end;

procedure TMainForm.ConvertUnitsClick(Sender: TObject);
var
  ToUnits: TMeasureUnit;
  Marks: TUnitMarkArray;
begin
  if ChooseUnitConversion(Self, FDocument.Pattern, ToUnits, Marks) then
    FCanvas.ApplyEdit(ConvertUnitsStep(FDocument, ToUnits, Marks));
end;

procedure TMainForm.ToolClick(Sender: TObject);
begin
  FCanvas.Tool := TCanvasTool(TComponent(Sender).Tag);
  FCanvas.SetFocus;
end;

procedure TMainForm.CanvasToolChange(Sender: TObject);
var
  Tool: TCanvasTool;
begin
  for Tool := Low(TCanvasTool) to High(TCanvasTool) do
    FToolActions[Tool].Checked := Tool = FCanvas.Tool;
  if FCanvas.Tool <> ctSelect then
    FSidePanel.GiveWay;
  if Assigned(FTour) then
    FTour.WindowChanged;
end;

procedure TMainForm.CanvasSelectionChange(Sender: TObject);
begin
  FObjects.ShowSelection(FCanvas.Selection);
  FProperties.ShowSelection(FCanvas.Selection);
  FGarment.ShowSelection(FCanvas.Selection);
  FFeatures.ShowSelection(FCanvas.Selection);
  if Length(FCanvas.Selection) > 0 then
    FSidePanel.GiveWay;
  UpdateMenus;
  if Assigned(FTour) then
    FTour.WindowChanged;
end;

// The commands that fit the selection, through the same actions as the menus,
// then what lies under the pointer and what the object clicked connects to
procedure TMainForm.CanvasContextMenu(Sender: TObject; const Here: TStringArray; const ClickedKey: string; const ScreenAt: TPoint);
var
  Model: TContextMenu;
  Item: TContextItem;
  Group: TContextGroup;
  ChangeTo: TMenuItem;

  procedure AddAction(AParent: TMenuItem; AAction: TAction);
  var
    MenuItem: TMenuItem;
  begin
    MenuItem := TMenuItem.Create(FContextMenu);
    MenuItem.Action := AAction;
    AParent.Add(MenuItem);
  end;

  function AddSubmenu(const ACaption: string): TMenuItem;
  begin
    Result := TMenuItem.Create(FContextMenu);
    Result.Caption := ACaption;
    FContextMenu.Items.Add(Result);
  end;

  procedure AddPicks(const ACaption: string; const Keys: TStringArray);
  var
    Key: string;
    Submenu, MenuItem: TMenuItem;
  begin
    if Length(Keys) = 0 then
      Exit;
    Submenu := AddSubmenu(ACaption);
    for Key in Keys do
    begin
      if not Assigned(FDocument.Pattern.FindNode(Key)) then
        Continue;
      MenuItem := TMenuItem.Create(FContextMenu);
      MenuItem.Caption := ContextPickCaption(FDocument.Pattern, Key);
      MenuItem.Hint := Key;
      MenuItem.Checked := IndexStr(Key, FCanvas.Selection) >= 0;
      MenuItem.OnClick := @ContextPickClick;
      Submenu.Add(MenuItem);
    end;
  end;

begin
  // Cut, Copy and Paste act on a text field that has the focus
  if FCanvas.CanSetFocus then
    FCanvas.SetFocus;
  Model := BuildContextMenu(FDocument.Pattern, FCanvas.Selection, Here, ClickedKey, Clipboard.HasFormat(FragmentFormat));
  if not Assigned(FContextMenu) then
  begin
    FContextMenu := TPopupMenu.Create(Self);
    FContextMenu.Images := FCommands.MenuIcons;
  end;
  FContextMenu.Items.Clear;
  ChangeTo := nil;
  Group := cgTools;
  for Item in Model.Items do
  begin
    if (FContextMenu.Items.Count > 0) and (Item.Group <> Group) then
      FContextMenu.Items.AddSeparator;
    Group := Item.Group;
    if Item.Action = caChangePoint then
    begin
      if not Assigned(ChangeTo) then
        ChangeTo := AddSubmenu(rsContextChangeTo);
      AddAction(ChangeTo, FConversionActions[Item.Conversion]);
    end
    else
      AddAction(FContextMenu.Items, ContextAction(Item));
  end;
  // Picking one helps only where several lie together
  if (FContextMenu.Items.Count > 0) and ((Length(Model.Here) > 1) or (Length(Model.Connected) > 0)) then
    FContextMenu.Items.AddSeparator;
  if Length(Model.Here) > 1 then
    AddPicks(rsContextSelectHere, Model.Here);
  AddPicks(rsContextConnected, Model.Connected);
  if FContextMenu.Items.Count > 0 then
    FContextMenu.PopUp(ScreenAt.X, ScreenAt.Y);
end;

function TMainForm.ContextAction(const Item: TContextItem): TAction;
begin
  case Item.Action of
    caSelectionCommand: Result := FSelectionActions[Item.Command];
    caChangePoint: Result := FConversionActions[Item.Conversion];
    caTransform: Result := FTransformActions[Item.Transform];
    caPieceView:
      case Item.PieceView of
        pvHide: Result := FHidePieceAction;
        pvIsolate: Result := FIsolateAction;
        pvBringToFront: Result := FBringToFrontAction;
        pvSendToBack: Result := FSendToBackAction;
        else
          Result := FShowPiecesAction;
      end;
    caCut: Result := FCutAction;
    caCopy: Result := FCopyAction;
    caPaste: Result := FPasteAction;
    else
      Result := FDeleteAction;
  end;
end;

procedure TMainForm.ContextPickClick(Sender: TObject);
begin
  FCanvas.SelectObjects([TMenuItem(Sender).Hint]);
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  Application.RemoveOnDropFilesHandler(@SystemOpenFiles);
  Application.RemoveAsyncCalls(Self);
  FreeAndNil(FAppLink);
  // Stops answering Claude before anything it would touch goes
  FreeAndNil(FAutomation);
  FreeAndNil(FWork);
  FreeAndNil(FVersions);
  FreeAndNil(FCloudTab);
  FreeAndNil(FCloud);
  SaveSettings;
  FreeAndNil(FSettings);
  // The tour, canvas and panels listen to the document, so they let go first
  FreeAndNil(FTour);
  FreeAndNil(FTourAnchors);
  FAssistant.Document := nil;
  FCanvas.Document := nil;
  FMaterials.Document := nil;
  FFeatures.Document := nil;
  FGarment.Document := nil;
  FProperties.Document := nil;
  FObjects.Document := nil;
  FVariables.Document := nil;
  FMeasurements.Document := nil;
  FRoles.Document := nil;
  FDocument.RemoveListener(@DocumentChanged);
  FreeAndNil(FDocument);
end;

procedure TMainForm.FormShow(Sender: TObject);
var
  Index: integer;
  Automate: boolean;
  PatternFile: string;
begin
  Automate := False;
  PatternFile := '';
  if FShown then
    Exit;
  FShown := True;
  for Index := 1 to ParamCount do
    if ParamStr(Index) = AUTOMATION_SWITCH then
      Automate := True
    else if (PatternFile = '') and FileExists(ParamStr(Index)) then
      PatternFile := ParamStr(Index);
  if PatternFile <> '' then
    OpenFile(PatternFile)
  else if UserTourHintWanted then
    FTour.ShowFirstHint;
  FWork.Offer;
  if Automate then
    StartAutomation;
  FCanvas.SetFocus;
end;

procedure TMainForm.StartAutomation;
var
  Err: string;
begin
  if not FAutomation.Start(Err) then
    MessageDlg(Format(rsAssistantCannotStart, [Err]), mtError, [mbOK], 0);
end;

procedure TMainForm.AutomationClick(Sender: TObject);
begin
  if FAutomation.State = asOff then
    StartAutomation
  else
    FAutomation.Stop;
end;

procedure TMainForm.DisconnectAssistantClick(Sender: TObject);
begin
  FAutomation.Disconnect;
end;

procedure TMainForm.StatusBarMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if Button <> mbLeft then
    Exit;
  if (StatusBar.GetPanelIndexAt(X, Y) = PANEL_AUTOMATION) and (FAutomation.State = asConnected) then
    FAutomation.Disconnect
  else if StatusBar.GetPanelIndexAt(X, Y) = PANEL_PROBLEMS then
    ShowProblemsSection;
end;

procedure TMainForm.AutomationChanged(Sender: TObject);
var
  Shown: string;
begin
  if not Assigned(FAutomationAction) then
    Exit;
  FAutomationAction.Checked := FAutomation.State <> asOff;
  FDisconnectAssistantAction.Enabled := FAutomation.State = asConnected;
  case FAutomation.State of
    asListening: Shown := rsAssistantListening;
    asConnected: Shown := rsAssistantConnected;
    else
      Shown := '';
  end;
  StatusBar.Panels[PANEL_AUTOMATION].Text := Shown;
  if Shown = '' then
    StatusBar.Panels[PANEL_AUTOMATION].Width := 0
  else
    StatusBar.Panels[PANEL_AUTOMATION].Width := StatusBar.Canvas.TextWidth(Shown) + Scale96ToForm(AUTOMATION_PANEL_PADDING96);
  StatusBarResize(StatusBar);
end;

function TMainForm.UIStateJSON: TJSONObject;
var
  Selection: TJSONArray;
  Key: string;
  Node: TEvalNode;
  TopLeft, BottomRight: TVec2;
begin
  Selection := TJSONArray.Create;
  for Key in FCanvas.Selection do
  begin
    Node := FDocument.Pattern.FindNode(Key);
    if Assigned(Node) then
      Selection.Add(NodeReference(Node));
  end;
  TopLeft := FCanvas.View.ToModel(Vec2(0, 0));
  BottomRight := FCanvas.View.ToModel(Vec2(FCanvas.ClientWidth, FCanvas.ClientHeight));
  Result := TJSONObject.Create(['file', FDocument.FileName, 'modified', FDocument.Modified, 'units',
    MEASURE_UNIT_NAMES[FDocument.Pattern.Units], 'selection', Selection, 'labels', LABEL_MODE_NAMES[FCanvas.LabelMode], 'view',
    TJSONObject.Create(['minX', TopLeft.X, 'minY', TopLeft.Y, 'maxX', BottomRight.X, 'maxY', BottomRight.Y])]);
end;

procedure TMainForm.FormCloseQuery(Sender: TObject; var CanClose: boolean);
begin
  CanClose := ConfirmDiscard;
  if CanClose then
    FWork.Closing;
end;

procedure TMainForm.DocumentChanged(Document: TPatternDocument; Changes: TDocumentChanges);
begin
  // A new or opened pattern, a conversion, or undoing one, may change the unit
  if FDocument.Pattern.Units <> FHorzRuler.MeasureUnit then
    ApplyPreferences;
  // Another pattern, or one drawn on: there is something to work on now
  if dcObjectsReplaced in Changes then
    FSidePanel.GiveWay;
  if [dcFile, dcObjectsReplaced] <= Changes then
    FVersions.DocumentOpened;
  FWork.DocumentChanged;
  if dcFile in Changes then
    UpdateTitle;
  UpdateMenus;
  UpdateStatus;
end;

// To a tenth of a millimetre, or as near as the unit shows it
function CursorNumber(Millimetres: double; AUnit: TMeasureUnit): string;
begin
  Result := FloatToStrF(Millimetres / MILLIMETRES_PER_UNIT[AUnit], ffFixed, 15, CURSOR_DECIMALS[AUnit]);
end;

procedure TMainForm.CanvasCursorMove(Sender: TObject; const ModelPos: TVec2);
begin
  StatusBar.Panels[PANEL_CURSOR].Text := Format(rsCursorAt, [CursorNumber(ModelPos.X, FDocument.Pattern.Units),
    CursorNumber(ModelPos.Y, FDocument.Pattern.Units), MEASURE_UNIT_NAMES[FDocument.Pattern.Units]]);
  FHorzRuler.ShowCursor(ModelPos);
  FVertRuler.ShowCursor(ModelPos);
end;

procedure TMainForm.CanvasCursorLeave(Sender: TObject);
begin
  FHorzRuler.HideCursor;
  FVertRuler.HideCursor;
end;

procedure TMainForm.CanvasViewChange(Sender: TObject);
begin
  FHorzRuler.SetView(FCanvas.View);
  FVertRuler.SetView(FCanvas.View);
  FGarment.ShowCanvasView(FCanvas.View, FCanvas.ClientWidth, FCanvas.ClientHeight);
  // The bubble follows what it points at
  if Assigned(FTour) then
    FTour.Reposition;
end;

// Along the top and left of the canvas, which they must line up with: the
// top strip spans the panel, so the corner is exactly as wide as the left
// ruler and the top ruler starts where the canvas does. They count in the
// pattern's unit (see ApplyPreferences).
procedure TMainForm.CreateRulers;
begin
  FRulerTop := TPanel.Create(Self);
  FRulerTop.Parent := FCanvasPanel;
  FRulerTop.Align := alTop;
  FRulerTop.BevelOuter := bvNone;
  FRulerTop.Height := RulerThickness(Self);
  FRulerCorner := TRulerCorner.Create(Self);
  FRulerCorner.Parent := FRulerTop;
  FRulerCorner.Align := alLeft;
  FRulerCorner.Width := RulerThickness(Self);
  FHorzRuler := TCanvasRuler.Create(Self, False);
  FHorzRuler.Parent := FRulerTop;
  FHorzRuler.Align := alClient;
  FVertRuler := TCanvasRuler.Create(Self, True);
  FVertRuler.Parent := FCanvasPanel;
  FVertRuler.Align := alLeft;
  FVertRuler.Width := RulerThickness(Self);
end;

procedure TMainForm.SetRulersShown(Shown: boolean);
begin
  FRulerTop.Visible := Shown;
  FVertRuler.Visible := Shown;
  FRulersAction.Checked := Shown;
end;

procedure TMainForm.RulersClick(Sender: TObject);
begin
  SetRulersShown(not FRulersAction.Checked);
end;

procedure TMainForm.CanvasMessage(Sender: TObject; const AText: string);
begin
  StatusBar.Panels[PANEL_MESSAGE].Text := AText;
end;

// The message panel takes the room the others leave
procedure TMainForm.StatusBarResize(Sender: TObject);
var
  Index, Used: integer;
begin
  Used := 0;
  for Index := 0 to PANEL_MESSAGE - 1 do
    Inc(Used, StatusBar.Panels[Index].Width);
  StatusBar.Panels[PANEL_MESSAGE].Width := Max(50, StatusBar.ClientWidth - Used);
end;

function TMainForm.DisplayName: string;
begin
  if FDocument.FileName = '' then
    Result := rsUntitled
  else if FCloud.IsOpen then
    Result := Format(rsFileInCloud, [ExtractFileName(FDocument.FileName), FCloud.StorageName])
  else
    Result := ExtractFileName(FDocument.FileName);
end;

procedure TMainForm.UpdateTitle;
var
  Mark: string;
begin
  if FDocument.Modified then
    Mark := '*'
  else
    Mark := '';
  Caption := Format(rsTitle, [DisplayName, Mark, APP_NAME]);
  ShowCloudFile;
end;

// Undo and Redo name the step, in the menu and the tooltip. A new pattern has
// nothing to save, show or send out, and the selection commands need a
// selection. Cut, Copy and Paste also work in text fields, so they stay on.
procedure TMainForm.UpdateMenus;
var
  HasObjects, HasSelection, Unsaved: boolean;
  PieceCount: integer;
begin
  HasObjects := FDocument.Pattern.ObjectCount > 0;
  HasSelection := Length(FCanvas.Selection) > 0;
  PieceCount := Length(SelectedPieces(FDocument.Pattern, FCanvas.Selection));
  // An example just opened has no changes, but no file of the user's either
  Unsaved := FDocument.Modified or (HasObjects and (FDocument.FileName = ''));
  // Save on this computer, while the pattern is kept in the cloud, saves it here
  FSaveAction.Enabled := Unsaved or FCloud.IsOpen;
  FSaveAsAction.Enabled := Unsaved or (FDocument.FileName <> '');
  FExportDraftAction.Enabled := HasObjects;
  FPublishAction.Enabled := Length(FDocument.Pattern.PieceList) > 0;
  FDrapeAction.Enabled := FPublishAction.Enabled;
  FFitAction.Enabled := HasObjects;
  FAllSizesAction.Enabled := HasOtherSizes(FDocument.Pattern);
  FDeleteAction.Enabled := HasSelection;
  FLockAction.Enabled := HasSelection;
  FUnlockAction.Enabled := HasSelection;
  FHidePieceAction.Enabled := PieceCount > 0;
  FBringToFrontAction.Enabled := PieceCount > 0;
  FSendToBackAction.Enabled := PieceCount > 0;
  FIsolateAction.Enabled := Assigned(FDocument.Pattern.IsolatedPiece) or (PieceCount = 1);
  FUndoAction.Enabled := FDocument.CanUndo;
  if FDocument.CanUndo then
    FUndoAction.Caption := Format(rsMenuEditUndoWhat, [FDocument.UndoDescription])
  else
    FUndoAction.Caption := rsMenuEditUndo;
  SetActionHint(FUndoAction);
  FRedoAction.Enabled := FDocument.CanRedo;
  if FDocument.CanRedo then
    FRedoAction.Caption := Format(rsMenuEditRedoWhat, [FDocument.RedoDescription])
  else
    FRedoAction.Caption := rsMenuEditRedo;
  SetActionHint(FRedoAction);
  FAnnotationsAction.Checked := not FDocument.Pattern.View.HideAnnotations;
  FIsolateAction.Checked := Assigned(FDocument.Pattern.IsolatedPiece);
  FShowPiecesAction.Enabled := FDocument.Pattern.HiddenPieceCount > 0;
end;

procedure TMainForm.UpdateStatus;
var
  Problems: TPatternProblemArray;
  BlockedCount, Hidden: integer;
  ProblemText: string;
  Role: TEdgeRole;

// In full in the Problems tab, with their count on its header
  procedure ListProblems;
  var
    Listed: TListedProblemArray;
    Index: integer;
  begin
    Listed := nil;
    SetLength(Listed, Length(Problems));
    for Index := 0 to High(Problems) do
    begin
      Listed[Index].Key := Problems[Index].Key;
      Listed[Index].Text := Problems[Index].Text;
      Listed[Index].Blocking := False;
    end;
    FProblemsList.SetProblems(Listed);
    FSidePanel.SetSectionCount(FProblemsList.Parent, Length(Problems));
    if Length(Problems) = 0 then
      FSidePanel.SetSectionCaption(FProblemsList.Parent, rsTabProblems)
    else
      FSidePanel.SetSectionCaption(FProblemsList.Parent, Format(rsTabProblemsCount, [Length(Problems)]));
  end;

begin
  Problems := Concat(PatternProblemList(FDocument.Pattern, BlockedCount), FCanvas.OtherSizeProblems);
  ListProblems;
  if Length(Problems) = 0 then
    ProblemText := rsNoProblems
  else
    ProblemText := Format(rsProblems, [Length(Problems)]);
  // So that nothing seems to vanish without a reason
  Hidden := 0;
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
    if Role in FDocument.Pattern.View.HiddenRoles then
      Inc(Hidden);
  if Hidden = 1 then
    ProblemText := Format(rsRoleHidden, [ProblemText])
  else if Hidden > 1 then
    ProblemText := Format(rsRolesHidden, [ProblemText, Hidden]);
  Hidden := FDocument.Pattern.HiddenPieceCount;
  if Hidden = 1 then
    ProblemText := Format(rsPieceHiddenStatus, [ProblemText])
  else if Hidden > 1 then
    ProblemText := Format(rsPiecesHiddenStatus, [ProblemText, Hidden]);
  if Assigned(FDocument.Pattern.IsolatedPiece) then
    ProblemText := Format(rsPieceIsolatedStatus, [ProblemText, FDocument.Pattern.IsolatedPiece.DisplayName]);
  StatusBar.Panels[PANEL_PROBLEMS].Text := ProblemText;
  StatusBar.Panels[PANEL_PROBLEMS].Width := Max(Scale96ToForm(PROBLEMS_PANEL_WIDTH96), StatusBar.Canvas.TextWidth(ProblemText) + Scale96ToForm(16));
  StatusBarResize(StatusBar);
  if not Assigned(FDocument.Measurements) then
    StatusBar.Panels[PANEL_MEASUREMENTS].Text := rsNoMeasurements
  else if FDocument.Measurements.Name <> '' then
    StatusBar.Panels[PANEL_MEASUREMENTS].Text := FDocument.Measurements.Name
  else
    StatusBar.Panels[PANEL_MEASUREMENTS].Text := ExtractFileName(FDocument.MeasurementPath);
end;

function TMainForm.ConfirmDiscard: boolean;
begin
  // A save under way is let finish
  if FCloud.Work = cwSave then
    FCloudTab.Wait;
  if not FMeasurements.ConfirmPending then
    Exit(False);
  if not FDocument.Modified then
    Exit(True);
  case AskSaveChanges(DisplayName) of
    mrYes: Result := Save;
    mrNo: Result := True;
    else
      Result := False;
  end;
end;

// Names the file opened had that functions have now
procedure TMainForm.TellRenamed;
begin
  if Length(FDocument.Pattern.Renamed) > 0 then
    MessageDlg(RenamedMessage(FDocument.Pattern.Renamed), mtInformation, [mbOK], 0);
end;

procedure TMainForm.OpenFile(const FileName: string);
var
  Err: string;
begin
  if Assigned(FTour) then
    FTour.Finish;
  // Copies of cloud files are opened from the cloud, which has the newest
  if InCloudFolder(FileName) then
  begin
    MessageDlg(rsCloudOpenThere, mtInformation, [mbOK], 0);
    Exit;
  end;
  if not FDocument.LoadFromFile(FileName, Err) then
  begin
    MessageDlg(Format(rsOpenFailed, [FileName, Err]), mtError, [mbOK], 0);
    Exit;
  end;
  FRecent.Remember(FileName);
  FCanvas.SelectNone;
  FCanvas.RestoreView;
  TellRenamed;
  if FDocument.MeasurementError <> '' then
    MessageDlg(Format(rsMeasurementsMissing, [FDocument.MeasurementError]), mtWarning, [mbOK], 0);
end;

function TMainForm.Save: boolean;
var
  Err: string;
begin
  if FCloud.IsOpen then
    Exit(FCloudTab.Save);
  if (FDocument.FileName = '') or FCloud.SetInCloud then
    Exit(SaveAs);
  if FDocument.ReplacesOther and not AskReplaceChanged(DisplayName) then
    Exit(False);
  Result := FDocument.SaveToFile(FDocument.FileName, Err);
  if Result then
    FRecent.Remember(FDocument.FileName)
  else
    MessageDlg(Format(rsSaveFailed, [FDocument.FileName, Err]), mtError, [mbOK], 0);
end;

function TMainForm.SaveAs: boolean;
begin
  // Beside the pattern when it has a file; a new one starts in the Documents folder
  if FCloud.Work <> cwNone then
    FCloudTab.Wait;
  SaveDialog.FileName := ExtractFileName(FDocument.FileName);
  if PatternFolder <> '' then
    SaveDialog.InitialDir := PatternFolder;
  if not SaveDialog.Execute then
    Exit(False);
  Result := SaveHere(SaveDialog.FileName);
end;

function TMainForm.SaveHere(const FileName: string): boolean;
var
  Err: string;
  Declined: boolean;
begin
  // Edits to the set are the cloud's until it is copied here
  if FCloud.SetInCloud and not FMeasurements.ConfirmPending then
    Exit(False);
  Result := FCloud.SaveHere(FileName, Err, Declined);
  if Result then
    FRecent.Remember(FileName)
  else if not Declined then
    MessageDlg(Format(rsSaveFailed, [FileName, Err]), mtError, [mbOK], 0);
end;

// The pattern's own folder, or '' while it has none on this computer
function TMainForm.PatternFolder: string;
begin
  Result := '';
  if (FDocument.FileName <> '') and not InCloudFolder(FDocument.FileName) then
    Result := ExtractFileDir(FDocument.FileName);
end;

procedure TMainForm.CreateCloud;
begin
  FVersions := TEarlierVersions.Create(@CloudSay, @UserPreferences);
  FCloud := TPatternCloud.Create(FDocument);
  FCloudTab := TCloudTab.Create(Self, FCloud, FCloudFiles, FSaveAction, FSaveAsAction);
  FCloudTab.RecentFiles := FRecent;
  FCloudTab.SideTabs := FSidePanel;
  FCloudTab.OnConnect := @Connect;
  FCloud.OnAsk := @AskCloud;
  FCloud.OnWait := @FCloudTab.Wait;
  FCloudTab.OnDiscard := @ConfirmDiscard;
  FCloudTab.OnReady := @CloudReady;
  FCloudTab.OnSaveHere := @SaveAs;
  FCloudTab.OnOpening := @CloudOpening;
  FCloudTab.OnOpened := @CloudOpened;
  FCloudTab.OnShowTab := @OpenCloudTab;
  FCloudTab.OnAccount := @CloudAccount;
  FCloudTab.OnSay := @CloudSay;
  FCloudTab.OnName := @DisplayName;
end;

function TMainForm.AskCloud(Question: TCloudQuestion; const FileName: string): boolean;
begin
  Result := AskCloudQuestion(Question, FileName);
end;

procedure TMainForm.ShowHost;
begin
  FCloudTab.SetHost(FPreferences.HostAddress, PATTERN_FILE_EXT);
  FCloudTab.Wanted := FPreferences.ShowCloudTab;
  FSidePanel.SetSectionShown(FExamples.Parent, FPreferences.ShowExamplesTab);
  ShowCloudTab;
end;

procedure TMainForm.ShowCloudTab;
begin
  FCloudTab.SetShown(FSidePanel.Visible and not FSidePanel.Collapsed and (FSidePanel.ActiveKey = CLOUD_SECTION));
  FAssistant.SetShown(FSidePanel.Visible and not FSidePanel.Collapsed and (FSidePanel.ActiveKey = CLAUDE_SECTION));
end;

procedure TMainForm.SetUpAssistant(OnCloud: boolean);
begin
  if OnCloud then
    Connect
  else
    EditPreferencesOn(ptAssistants);
end;

// The other windows read it from the settings
procedure TMainForm.AssistantThroughChanged(Sender: TObject);
begin
  TellApps(APP_LINK_PREFERENCES, FAppLink);
end;

procedure TMainForm.ShowCloudFile;
var
  Suggested: string;
begin
  Suggested := '';
  if FDocument.FileName <> '' then
    Suggested := ExtractFileName(FDocument.FileName)
  else if FDocument.Pattern.ObjectCount > 0 then
    Suggested := rsUntitled;
  FCloudTab.ShowDocument(Suggested, FDocument.Modified);
end;

procedure TMainForm.CloudOpening;
begin
  FTour.Finish;
end;

procedure TMainForm.CloudOpened;
begin
  FCanvas.SelectNone;
  FCanvas.RestoreView;
  TellRenamed;
  if FDocument.MeasurementError = '' then
    Exit;
  if FCloud.IsOpen then
    MessageDlg(Format(rsCloudSetMissing, [ExtractFileName(FDocument.MeasurementPath)]), mtWarning, [mbOK], 0)
  else
    MessageDlg(Format(rsMeasurementsMissing, [FDocument.MeasurementError]), mtWarning, [mbOK], 0);
end;

// Edits to the set stay in its tab during a plain save, as on this computer
function TMainForm.CloudReady(Waiting: boolean): boolean;
begin
  Result := not Waiting or FMeasurements.ConfirmPending;
end;

procedure TMainForm.CloudSay(const Said: string);
begin
  StatusBar.Panels[PANEL_MESSAGE].Text := Said;
end;

procedure TMainForm.OpenCloudTab;
begin
  SetSideShown(True);
  FSidePanel.ActiveKey := CLOUD_SECTION;
end;

procedure TMainForm.CloudAccount;
begin
  TellApps(APP_LINK_PREFERENCES, FAppLink);
end;

procedure TMainForm.MenuFileNewClick(Sender: TObject);
begin
  if not ConfirmDiscard then
    Exit;
  FTour.Finish;
  FDocument.NewPattern(FPreferences.MeasureUnit);
  FCanvas.SelectNone;
  FCanvas.RestoreView;
end;

procedure TMainForm.MenuFileOpenClick(Sender: TObject);
begin
  if ConfirmDiscard and OpenDialog.Execute then
    OpenFile(OpenDialog.FileName);
end;

// An example opens as a new file with no name, so Save asks where. It is not a
// recent file: the bundled one is never written to.
procedure TMainForm.OpenExampleChosen(Sender: TObject; const Example: TExample);
var
  Err: string;
begin
  if not ConfirmDiscard then
    Exit;
  FTour.Finish;
  if not OpenPatternExample(FDocument, Example, Err) then
  begin
    MessageDlg(Format(rsOpenFailed, [Example.Caption, Err]), mtError, [mbOK], 0);
    Exit;
  end;
  FCanvas.SelectNone;
  FCanvas.RestoreView;
end;

procedure TMainForm.RecentOpen(Sender: TObject; const FileName: string);
begin
  if ConfirmDiscard then
    OpenFile(FileName);
end;

procedure TMainForm.MenuFileSaveClick(Sender: TObject);
begin
  if FCloud.IsOpen then
    SaveAs
  else
    Save;
end;

procedure TMainForm.MenuFileSaveAsClick(Sender: TObject);
begin
  SaveAs;
end;

procedure TMainForm.MaterialsEditClick(Sender: TObject);
var
  Dialog: TMaterialsDialog;
begin
  Dialog := TMaterialsDialog.CreateFor(Self, FDocument, FMaterials.MaterialIndex);
  try
    Dialog.Split := FMaterialSplit;
    Dialog.ShowModal;
    FMaterialSplit := Dialog.Split;
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure TMainForm.MeasurementsNewSetClick(Sender: TObject);
begin
  if FMeasurements.ConfirmPending then
    MeasurementsNewSet(Sender);
end;

procedure TMainForm.MenuFileMeasurementsClick(Sender: TObject);
var
  FileName, Err: string;
begin
  if not FMeasurements.ConfirmPending or not FCloudTab.ChooseFile(MeasurementsDialog, MEASUREMENT_FILE_EXT, FileName) then
    Exit;
  if not FDocument.UseMeasurements(FileName, Err) then
  begin
    // The folder of the cloud's copies is not named
    if InCloudFolder(FileName) then
      FileName := ExtractFileName(FileName);
    MessageDlg(Format(rsMeasurementsFailed, [FileName, Err]), mtError, [mbOK], 0);
  end;
end;

// The publish app reads saved files, so an unsaved pattern has to be saved,
// and a modified one is offered the choice
// The pattern as it stands on screen, saved or not, with its fills and labels
procedure TMainForm.MenuFileExportDraftClick(Sender: TObject);
var
  Dialog: TSaveDialog;
  Options: TDraftSVGOptions;
  PatternName, Reason: string;
begin
  PatternName := rsExportDraftUnnamed;
  if FDocument.FileName <> '' then
    PatternName := ChangeFileExt(ExtractFileName(FDocument.FileName), '');
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := rsExportDraftFilter;
    Dialog.DefaultExt := 'svg';
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    Dialog.FileName := PatternName + '.svg';
    if PatternFolder <> '' then
      Dialog.InitialDir := PatternFolder;
    if not Dialog.Execute then
      Exit;
    Options := DefaultDraftSVGOptions;
    Options.NoFills := not FCanvas.ShowPieceFills;
    Options.HiddenRoles := FDocument.Pattern.View.HiddenRoles;
    Options.HideAnnotations := FDocument.Pattern.View.HideAnnotations;
    Options.FollowPieceView := True;
    Options.PatternFileName := FDocument.FileName;
    // The names the canvas is showing: all, none, or for Contextual the
    // selection and what it uses and is used by
    Options.LabelChosen := True;
    Options.LabelKeys := FCanvas.ShownLabelKeys;
    if WriteTextFile(Dialog.FileName, DraftToSVG(FDocument.Pattern, Options), Reason) then
      StatusBar.Panels[PANEL_MESSAGE].Text := Format(rsExportDraftDone, [ExtractFileName(Dialog.FileName)])
    else
      MessageDlg(Format(rsExportDraftFailed, [Dialog.FileName, Reason]), mtError, [mbOK], 0);
  finally
    FreeAndNil(Dialog);
  end;
end;

// A Seamly2D pattern as a new one with no file, so Save asks where. Its
// measurement file is asked for when it is not beside the pattern, as the
// drawing needs it. Ends with what was changed or left out.
procedure TMainForm.ImportPatternClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Source: TSeamlyPatternFile;
  Import, WithSet: TSeamlyImport;
  Err, SetFileName: string;
begin
  if not ConfirmDiscard then
    Exit;
  Source := Default(TSeamlyPatternFile);
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := rsImportPatternTitle;
    Dialog.Filter := rsImportPatternFilter;
    Dialog.Options := Dialog.Options + [ofFileMustExist];
    if PatternFolder <> '' then
      Dialog.InitialDir := PatternFolder;
    if not Dialog.Execute then
      Exit;
    Source.Path := Dialog.FileName;
    FTour.Finish;
    if not OpenSeamlyPattern(FDocument, Source, Import, Err) then
    begin
      MessageDlg(Format(rsOpenFailed, [Source.Path, Err]), mtError, [mbOK], 0);
      Exit;
    end;
    FCanvas.SelectNone;
    SetFileName := ShortenedText(FileNameIn(Import.Report.MeasurementFile), NAME_MAX_LENGTH);
    if NeedsMeasurementFile(Import) and (MessageDlg(Format(rsImportPatternAskSet, [SetFileName]), mtConfirmation, [mbYes, mbNo], 0) = mrYes) then
    begin
      Dialog.Title := rsImportPatternSetTitle;
      Dialog.Filter := rsImportPatternSetFilter;
      Dialog.InitialDir := ExtractFileDir(Source.Path);
      Dialog.FileName := '';
      if Dialog.Execute then
      begin
        Source.Measurements := Dialog.FileName;
        // When it cannot be used, the pattern stays as imported without it
        if OpenSeamlyPattern(FDocument, Source, WithSet, Err) then
          Import := WithSet
        else
          MessageDlg(Format(rsOpenFailed, [Source.Measurements, Err]), mtError, [mbOK], 0);
      end;
    end;
  finally
    FreeAndNil(Dialog);
  end;
  FCanvas.SelectNone;
  FCanvas.RestoreView;
  StatusBar.Panels[PANEL_MESSAGE].Text := Format(rsImportPatternDone, [ExtractFileName(Source.Path)]);
  ShowReport(Self, Format(rsImportPatternDone, [ExtractFileName(Source.Path)]), SeamlyImportLines(Import));
end;

// The variables of another pattern file; those this pattern has are kept, with
// a warning when the file's formula differs. The imported ones are shown in
// the Variables tab.
procedure TMainForm.ImportVariablesClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Imported: TVariableImport;
  FileName, Message: string;
  Warning: boolean;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := rsImportVariablesTitle;
    Dialog.Filter := OpenDialog.Filter;
    Dialog.InitialDir := OpenDialog.InitialDir;
    if PatternFolder <> '' then
      Dialog.InitialDir := PatternFolder;
    if not FCloudTab.ChooseFile(Dialog, PATTERN_FILE_EXT, FileName) then
      Exit;
    if not ImportVariablesStep(FDocument, FileName, Imported, Message, Warning) then
    begin
      MessageDlg(Message, mtError, [mbOK], 0);
      Exit;
    end;
  finally
    FreeAndNil(Dialog);
  end;
  if Length(Imported.Added) > 0 then
  begin
    FSidePanel.ActiveContent := FVariables.Parent;
    FVariables.ChooseKeys(Imported.Added);
  end;
  StatusBar.Panels[PANEL_MESSAGE].Text := Message;
  if Warning then
    MessageDlg(Message, mtWarning, [mbOK], 0);
end;

// An SVG drawing as a stamp, named after its file, on what is selected or in
// the middle of the view; what it was drawn without is shown after
procedure TMainForm.ImportStampClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Drawing: TStampDrawing;
  Warnings: TStringArray;
  Message, FileName: string;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := rsImportStampTitle;
    Dialog.Filter := rsImportStampFilter;
    if PatternFolder <> '' then
      Dialog.InitialDir := PatternFolder;
    if not Dialog.Execute then
      Exit;
    FileName := Dialog.FileName;
  finally
    FreeAndNil(Dialog);
  end;
  if not ImportSvgStampFile(FileName, Drawing, Warnings, Message) then
  begin
    MessageDlg(Message, mtError, [mbOK], 0);
    Exit;
  end;
  FCanvas.AddStamp(Drawing, ChangeFileExt(ExtractFileName(FileName), ''));
  StatusBar.Panels[PANEL_MESSAGE].Text := Format(rsImportStampDone, [ExtractFileName(FileName)]);
  if Length(Warnings) > 0 then
    MessageDlg(rsImportStampWarnings + LineEnding + LineEnding + string.Join(LineEnding, Warnings), mtWarning, [mbOK], 0);
end;

// A publish window already showing the pattern's layout comes to the front;
// only when none does is another started
procedure TMainForm.MenuFilePublishClick(Sender: TObject);
var
  Params: TJSONObject;
  Shown: boolean;
begin
  if TAppPaths.PublishProgram = '' then
  begin
    MessageDlg(rsPublishMissing, mtError, [mbOK], 0);
    Exit;
  end;
  if FDocument.FileName = '' then
  begin
    if not Save then
      Exit;
  end
  else if FDocument.Modified then
    case MessageDlg(rsPublishSaveFirst, mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
      mrYes:
        if not Save then
          Exit;
      mrCancel:
        Exit;
    end;
  // A new layout is named after its pattern before it is saved
  Params := TJSONObject.Create([APP_LINK_LAYOUT_PARAM, ExpandFileName(ChangeFileExt(FDocument.FileName, LAYOUT_EXTENSION))]);
  try
    Shown := SendToApp(PUBLISH_KIND, APP_LINK_SHOW, Params);
  finally
    FreeAndNil(Params);
  end;
  if not Shown then
    StartApp(TAppPaths.PublishProgram, rsPublishMissing, rsPublishFailed, [PublishTargetFor(FDocument.FileName)]);
end;

// As Publish...: a drape window already showing the pattern's drape file comes
// to the front; only when none does is another started
procedure TMainForm.MenuFileDrapeClick(Sender: TObject);
var
  Params: TJSONObject;
  Shown: boolean;
begin
  if TAppPaths.DrapeProgram = '' then
  begin
    MessageDlg(rsDrapeMissing, mtError, [mbOK], 0);
    Exit;
  end;
  if FDocument.FileName = '' then
  begin
    if not Save then
      Exit;
  end
  else if FDocument.Modified then
    case MessageDlg(rsDrapeSaveFirst, mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
      mrYes:
        if not Save then
          Exit;
      mrCancel:
        Exit;
    end;
  Params := TJSONObject.Create([APP_LINK_DRAPE_PARAM, ExpandFileName(ChangeFileExt(FDocument.FileName, DRAPE_EXTENSION))]);
  try
    Shown := SendToApp(DRAPE_KIND, APP_LINK_SHOW, Params);
  finally
    FreeAndNil(Params);
  end;
  if not Shown then
    StartApp(TAppPaths.DrapeProgram, rsDrapeMissing, rsDrapeFailed, [DrapeTargetFor(FDocument.FileName)]);
end;

procedure TMainForm.MenuFileQuitClick(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.MenuEditUndoClick(Sender: TObject);
begin
  FDocument.Undo;
end;

procedure TMainForm.MenuEditRedoClick(Sender: TObject);
begin
  FDocument.Redo;
end;

procedure TMainForm.MenuEditDeleteClick(Sender: TObject);
begin
  FCanvas.DeleteSelection;
end;

procedure TMainForm.SelectNextClick(Sender: TObject);
begin
  StepSelection(False);
end;

procedure TMainForm.SelectPreviousClick(Sender: TObject);
begin
  StepSelection(True);
end;

// Ctrl+Tab and Ctrl+Shift+Tab (issue #39): the next or previous object the
// Objects tab lists, in its properties, so formulas can be looked through
// without leaving the field being edited. That field is committed first, as
// leaving it would be, and a refusal keeps the object.
procedure TMainForm.StepSelection(Backwards: boolean);
var
  Key, FieldName: string;
begin
  if not FProperties.CommitFocused(FieldName) then
    Exit;
  Key := StepKey(FObjects.VisibleKeys, FCanvas.Selection, Backwards);
  if Key = '' then
  begin
    StatusBar.Panels[PANEL_MESSAGE].Text := rsStepNothingListed;
    Exit;
  end;
  FCanvas.SelectObjects([Key]);
  FCanvas.RevealSelection;
  if FSidePanel.Visible then
    FSidePanel.ActiveContent := FProperties.Parent;
  if FieldName <> '' then
    FProperties.FocusField(FieldName);
end;

procedure TMainForm.EditLockClick(Sender: TObject);
begin
  FCanvas.LockSelection(True);
end;

procedure TMainForm.EditUnlockClick(Sender: TObject);
begin
  FCanvas.LockSelection(False);
end;

// Before Delete
function TMainForm.AddEditItem(AAction: TAction): TMenuItem;
begin
  Result := TMenuItem.Create(MenuEdit);
  Result.Action := AAction;
  MenuEdit.Insert(MenuEditDelete.MenuIndex, Result);
end;

function TMainForm.FragmentFormat: TClipboardFormat;
begin
  if FFragmentFormat = 0 then
    FFragmentFormat := RegisterClipboardFormat(FRAGMENT_MIME_TYPE);
  Result := FFragmentFormat;
end;

// The objects go on the clipboard twice: as a fragment, and as their names
// for a formula field or another app
procedure TMainForm.EditCopyClick(Sender: TObject);
begin
  if ActiveControl is TCustomEdit then
    TCustomEdit(ActiveControl).CopyToClipboard
  else
    PutOnClipboard(FCanvas.CopySelection);
end;

procedure TMainForm.EditCutClick(Sender: TObject);
begin
  if ActiveControl is TCustomEdit then
    TCustomEdit(ActiveControl).CutToClipboard
  else
    PutOnClipboard(FCanvas.CutSelection);
end;

procedure TMainForm.PutOnClipboard(const Copied: TFragmentCopy);
var
  Stream: TStringStream;
begin
  if Copied.Text = '' then
    Exit;
  Stream := TStringStream.Create(Copied.Text);
  try
    Clipboard.Open;
    try
      Clipboard.AsText := Copied.Names;
      Clipboard.AddFormat(FragmentFormat, Stream);
    finally
      Clipboard.Close;
    end;
  finally
    FreeAndNil(Stream);
  end;
end;

procedure TMainForm.EditPasteClick(Sender: TObject);
var
  Stream: TStringStream;
  Pasted: string;
begin
  if ActiveControl is TCustomEdit then
  begin
    TCustomEdit(ActiveControl).PasteFromClipboard;
    Exit;
  end;
  Pasted := '';
  if Clipboard.HasFormat(FragmentFormat) then
  begin
    Stream := TStringStream.Create('');
    try
      if Clipboard.GetFormat(FragmentFormat, Stream) then
        Pasted := TrimRight(Stream.DataString);
    finally
      FreeAndNil(Stream);
    end;
  end;
  // A fragment copied as plain text, such as one from the Automation API
  if Pasted = '' then
    Pasted := Clipboard.AsText;
  FCanvas.PasteFragmentText(Pasted);
end;

procedure TMainForm.MenuViewZoomInClick(Sender: TObject);
begin
  FCanvas.ZoomIn;
end;

procedure TMainForm.MenuViewZoomOutClick(Sender: TObject);
begin
  FCanvas.ZoomOut;
end;

procedure TMainForm.MenuViewFitClick(Sender: TObject);
begin
  FCanvas.ZoomToFit;
end;

procedure TMainForm.MenuViewTrueSizeClick(Sender: TObject);
begin
  FCanvas.ZoomTrueSize;
end;

procedure TMainForm.MenuHelpAboutClick(Sender: TObject);
begin
  ShowAboutDialog(Self, APP_NAME, rsDesignSummary);
end;

procedure TMainForm.MenuHelpUserGuideClick(Sender: TObject);
begin
  ShowUserGuide;
end;

// The bubble and what it points at: every tool, command and tab by the name
// tours give it
procedure TMainForm.CreateTour;
var
  Tool: TCanvasTool;
  Command: TSelectionCommand;
  Kind: TTransformKind;
begin
  FTourAnchors := TTourAnchors.Create(MainMenu, FSidePanel, FProperties, FRoleBox, FCanvas, FDocument);
  for Tool := Low(TCanvasTool) to High(TCanvasTool) do
    FTourAnchors.AddTool(CANVAS_TOOL_NAMES[Tool], FToolActions[Tool]);
  for Command := Low(TSelectionCommand) to High(TSelectionCommand) do
    if Assigned(FSelectionActions[Command]) then
      FTourAnchors.AddCommand(SELECTION_COMMAND_NAMES[Command], FSelectionActions[Command]);
  for Kind := Low(TTransformKind) to High(TTransformKind) do
    FTourAnchors.AddCommand(TRANSFORM_KIND_NAMES[Kind], FTransformActions[Kind]);
  FTourAnchors.AddCommand(PIECE_VIEW_NAMES[pvHide], FHidePieceAction);
  FTourAnchors.AddCommand(PIECE_VIEW_NAMES[pvShowAll], FShowPiecesAction);
  FTourAnchors.AddCommand(PIECE_VIEW_NAMES[pvIsolate], FIsolateAction);
  FTourAnchors.AddCommand(PIECE_VIEW_NAMES[pvBringToFront], FBringToFrontAction);
  FTourAnchors.AddCommand(PIECE_VIEW_NAMES[pvSendToBack], FSendToBackAction);
  FTourAnchors.AddCommand('suggestSeams', FSuggestSeamsAction);
  FTourAnchors.AddCommand('convertUnits', FConvertUnitsAction);
  FTourAnchors.AddCommand('newPattern', TAction(MenuFileNew.Action));
  FTour := TTourPanel.Create(Self, FCanvasPanel, FDocument, FTourAnchors, FCanvas);
  FTour.OnGetUI := @TourUI;
  FTour.OnFollow := @TourFollow;
  FTour.OnSave := @TourSave;
  FTour.OnUndo := @TourUndo;
  FTour.OnStarted := @TourStarted;
  FTour.OnHintStart := @TourHintStart;
  FSidePanel.OnActiveChange := @SideTabChange;
  FCanvasPanel.OnResize := @CanvasAreaResize;
end;

// Help → Tours…: the tour chosen starts as File → New does, asking to save first
procedure TMainForm.ToursClick(Sender: TObject);
var
  Choice: TTourChoice;
  Err: string;
begin
  if not ChooseTour(Self, Choice) or not ConfirmDiscard then
    Exit;
  if not FTour.Start(Choice.Name, Choice.Text, Choice.Step, Err) then
    MessageDlg(Err, mtError, [mbOK], 0);
end;

// The canvas's hint: the first bundled tour, on the empty pattern it was offered on
procedure TMainForm.TourHintStart(Sender: TObject);
var
  TourText, Err: string;
begin
  if not ConfirmDiscard then
    Exit;
  if not ReadTextFile(ConcatPaths([TAppPaths.TourDir, BUNDLED_TOURS[0] + TOUR_FILE_SUFFIX]), TourText, Err) or not
    FTour.Start(BUNDLED_TOURS[0], TourText, 0, Err) then
    MessageDlg(Err, mtError, [mbOK], 0);
end;

function TMainForm.TourUI: TTourUIState;
begin
  Result := Default(TTourUIState);
  Result.Tool := CANVAS_TOOL_NAMES[FCanvas.Tool];
  Result.Tab := FSidePanel.ActiveKey;
  Result.Selection := Copy(FCanvas.Selection);
  if FCanvas.DrawRole <> erOutline then
    Result.DrawAs := EDGE_ROLE_NAMES[FCanvas.DrawRole];
end;

// The window as Show me or going to a step leaves it
procedure TMainForm.TourFollow(const UI: TTourUIState);
var
  Tool: TCanvasTool;
  Role: TEdgeRole;
begin
  for Tool := Low(TCanvasTool) to High(TCanvasTool) do
    if (CANVAS_TOOL_NAMES[Tool] = UI.Tool) and (Tool <> FCanvas.Tool) then
      FCanvas.Tool := Tool;
  if UI.Tab <> '' then
    FSidePanel.ActiveKey := UI.Tab;
  FCanvas.SelectObjects(UI.Selection);
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
    if (EDGE_ROLE_NAMES[Role] = UI.DrawAs) or ((UI.DrawAs = '') and (Role = erOutline)) then
      SetDrawRole(Role);
end;

procedure TMainForm.TourSave(Sender: TObject);
begin
  Save;
end;

procedure TMainForm.TourUndo(Sender: TObject);
begin
  FUndoAction.Execute;
end;

// A new pattern, as File → New gives
procedure TMainForm.TourStarted(Sender: TObject);
begin
  FCanvas.SelectNone;
  FCanvas.RestoreView;
end;

procedure TMainForm.SideTabChange(Sender: TObject);
begin
  ShowCloudTab;
  if Assigned(FTour) then
    FTour.WindowChanged;
end;

procedure TMainForm.CanvasAreaResize(Sender: TObject);
begin
  if Assigned(FTour) then
    FTour.Reposition;
end;

end.
