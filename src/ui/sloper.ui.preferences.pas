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

// The Preferences dialog, the same in every app: a tree on the left and the
// page chosen in it on the right. General holds the unit, and under it
// are the AI assistants, which every app's Claude tab uses, the sign-in to a
// cloud storage host and backups. Design has the grid, line styles and garment view,
// Publish the printer calibration and Drape Blender and draping. What it
// saves goes straight to settings.json, read again first so the other apps'
// settings stay. Apply saves without closing, and OK saves and closes;
// Cancel drops only what changed since the last Apply. Signing in and out
// happen at once, for every app.
unit Sloper.UI.Preferences;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, Sloper.Core.Settings;

type
  // An app's pages, or the page for AI assistants under General
  TPreferencesTab = (ptGeneral, ptAssistants, ptDesign, ptPublish, ptDrape);
  // Takes up preferences just saved, in the app that opened the dialog, and
  // tells the other apps
  TPreferencesApplied = procedure(const Preferences: TPreferences) of object;

// Opens on FirstTab's first page. Apply and OK save the preferences and pass
// them to Applied. A file that cannot be written is reported, and the dialog
// stays open.
procedure EditPreferences(AOwner: TComponent; FirstTab: TPreferencesTab; Applied: TPreferencesApplied);
// The same, opened on the page for the host of cloud storage: whether the user
// is signed in there when it closes
function EditCloudPreferences(AOwner: TComponent; Applied: TPreferencesApplied): boolean;
// Asks for the code the host's page shows, as TAskCodeEvent says
function AskSignInCode(const Problem: string; out Code: string): boolean;
// Another app saved the preferences, or signed in or out: a dialog open in
// this one shows the sign-in as it now is
procedure PreferencesSavedElsewhere;

resourcestring
  rsPreferencesTitle = 'Preferences';
  rsPreferencesApply = '&Apply';
  rsPreferencesGeneral = 'General';
  rsPreferencesDesign = 'Design';
  rsPreferencesPublish = 'Publish';
  rsPreferencesUnitGroup = 'Units';
  rsPreferencesUnit = 'Unit';
  rsPreferencesUnitMillimetre = 'Millimetres (mm)';
  rsPreferencesUnitCentimetre = 'Centimetres (cm)';
  rsPreferencesUnitInch = 'Inches (in)';
  rsPreferencesUnitNote = 'New patterns start in this unit, and the measurements app shows its values in it. Patterns you already have keep their own.';
  rsPreferencesGrid = 'Grid Spacing';
  rsPreferencesGridNote = 'Each unit keeps its own spacing. Zoomed out too far to see the lines, the grid spaces them further apart, always on multiples of this spacing.';
  rsPreferencesRoleStyles = 'Line Styles';
  rsPreferencesRole = 'Role';
  rsPreferencesRoleColor = 'Colour';
  rsPreferencesRoleDash = 'Line pattern';
  rsPreferencesRoleWidth = 'Width (px)';
  rsPreferencesRoleDefault = 'Default';
  rsPreferencesRoleSolid = 'Solid';
  rsPreferencesRoleDashed = 'Dashed';
  rsPreferencesRoleDotted = 'Dotted';
  rsPreferencesRoleDashDot = 'Dash-dot';
  rsPreferencesRoleReset = 'Reset this role';
  rsPreferencesRoleNote = 'These styles apply to the Design canvas. A width of 0 uses the default.';
  rsPreferencesCalibrationX = 'Calibration across';
  rsPreferencesCalibrationY = 'Calibration down';
  rsPreferencesCalibration = 'Printer Calibration';
  rsPreferencesCalibrationNote = 'Everything printed at true size is scaled by these factors, for a printer that is consistently a little off.';
  rsPreferencesTestPrint = 'Work Out From a Test Print';
  rsPreferencesTestPrintNote = 'Print a layout with the factors above, measure the test square on its first page, and type what you measured.';
  rsPreferencesTestSquare = 'Test square';
  rsPreferencesSquareMetric = '10 cm (A4, A3 and others)';
  rsPreferencesSquareInch = '4 in (Letter)';
  rsPreferencesMeasuredX = 'Measured across (%s)';
  rsPreferencesMeasuredY = 'Measured down (%s)';
  rsPreferencesWorkOut = 'Work Out Factors';
  rsPreferencesGarment = 'Garment View';
  rsPreferencesGarmentShade = 'Shade pieces as if round a body';
  rsPreferencesGarmentLight = 'Light from (degrees)';
  rsPreferencesGarmentStrength = 'Shading strength (%)';
  rsPreferencesGarmentNote = 'How the Garment tab lights the pieces. 0° is from the right and 90° from above, so 135° is the upper left.';
  rsPreferencesDrape = 'Drape';
  rsPreferencesBlender = 'Blender';
  rsPreferencesBlenderProgram = 'Program';
  rsPreferencesBlenderBrowse = 'Choose...';
  rsPreferencesBlenderNote = 'Leave it empty to use Blender on the path, or where its installer puts it. Draping is ' +
    'written for Blender %s; download it from blender.org.';
  rsPreferencesBlenderFound = 'Blender to run: %s';
  rsPreferencesBlenderMissing = 'Blender was not found.';
  rsPreferencesDraping = 'Draping';
  rsPreferencesDrapeSpacing = 'Mesh spacing (mm)';
  rsPreferencesDrapeFrames = 'Frames to simulate';
  rsPreferencesDrapingNote = 'Pieces are meshed with points about this far apart. Closer points follow curves better ' +
    'but simulate more slowly; 20 mm is quick for a first look. The seams are sewn in the first 40 frames, then the ' +
    'garment settles.';
  rsPreferencesNotSaved = 'The preferences could not be saved: %s';
  rsPreferencesClaude = 'AI Assistants';
  rsPreferencesClaudeKey = 'Anthropic API key';
  rsPreferencesClaudeNote = 'Every app''s Claude tab goes through what is chosen here. Your questions and what you have open ' +
    'are sent: a pattern''s names, formulas and drawings, or a layout''s or a drape''s pieces and images. With your own key ' +
    'they go to Anthropic, billed to the key''s account. Through a host they go to the host, and from there to Anthropic, on ' +
    'the share it gives you. Folders and the measurement file''s name are never sent. The key is kept in a file only you ' +
    'can read, and never goes to a host.';
  rsPreferencesClaudeMeasurements = 'Let AI assistants read the measurements';
  rsPreferencesClaudeMeasurementsNote = 'Off, the design app''s Claude tab and any AI assistant connected to its window can neither ' +
    'read nor change the measurement values. The pattern''s points and lengths are still sent, and they are worked out ' +
    'from the measurements.';
  rsPreferencesClaudeFromEnvironment = 'Using the key in ANTHROPIC_API_KEY.';
  rsPreferencesKeyNotSaved = 'The API key could not be saved: %s';
  rsPreferencesCloud = 'Cloud Storage';
  rsPreferencesCloudHost = 'Host';
  rsPreferencesCloudSignIn = 'Sign in...';
  rsPreferencesCloudSignOut = 'Sign out';
  rsPreferencesCloudStop = 'Stop';
  rsPreferencesCloudUseCode = 'Use a code...';
  rsPreferencesCloudUseCodeHint = 'When the browser cannot come back to the app, the site shows a code to type here';
  rsPreferencesCloudCodeTitle = 'Sign In With a Code';
  rsPreferencesCloudCode = 'Allow it in your browser, then type the code the page shows:';
  rsPreferencesCloudChecking = 'Checking who is signed in...';
  rsPreferencesCloudWaiting = 'Waiting for you to allow it in your browser...';
  rsPreferencesCloudSigningOut = 'Signing out...';
  rsPreferencesCloudNote = 'A site that keeps your files for you, such as example.com. You sign in on its own page in your ' +
    'browser, once for all the apps, and it is told this computer''s name. Your files there are in each app''s Cloud tab.';
  rsPreferencesSidePanel = 'Side Panel';
  rsPreferencesCloudTab = 'Show the Cloud tab';
  rsPreferencesExamplesTab = 'Show the Examples tab';
  rsPreferencesSidePanelNote = 'In every desktop app. The Cloud tab stays while you are signed in to a host, or have a file from its cloud storage open.';
  rsPreferencesBackup = 'Backup';
  rsPreferencesBackups = 'Back up open files automatically';
  rsPreferencesBackupVersions = 'Versions to keep';
  rsPreferencesBackupFolder = 'Folder';
  rsPreferencesBackupChoose = 'Choose...';
  rsPreferencesBackupStandard = 'Use the standard folder';
  rsPreferencesBackupNote = 'When you save over a file, the version it replaces is kept in this folder, up to the number of ' +
    'versions for each file. Each is an ordinary file: to use one, copy it beside the original and open it there.';
  rsPreferencesBackupUnsaved = 'Work you have not saved is backed up every 5 minutes while there are changes, ' +
    'and offered at the next start if the app or the computer stops.';
  rsPreferencesBackupPrivate = 'Backups can hold body measurements, so choose a folder others cannot see. ' +
    'In another folder, the apps keep to one of their own, opensloper-backups.';
  rsPreferencesBackupRefused = 'Backups cannot be kept in "%s": %s';
  rsPreferencesBackupNotMoved = 'New backups go to the folder you chose, but not all the earlier ones were moved there. %s';

implementation

uses
  SysUtils, Math, LCLIntf, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, Spin, ButtonPanel, Buttons, Dialogs, Sloper.Core.Measurements,
  Sloper.Core.Units, Sloper.Core.Draft, Sloper.Editor.PropertyText, Sloper.UI.Spacing, Sloper.UI.MaterialGrid,
  Sloper.Assistant.Key, Sloper.Assistant.HostAccess, Sloper.Assistant.Choice, Sloper.Core.Backups, Sloper.Net.Account,
  Sloper.UI.EarlierVersions, Sloper.Output.BlenderRun, Types;

const
  // The page's width; the tree's is added
  DIALOG_WIDTH = 560;
  DIALOG_HEIGHT = 700;
  // Room in the tree beside the longest caption, for its frame and margins
  TREE_MARGIN = 24;
  // Room left round the dialog for its title bar and frame
  FRAME_MARGIN = 48;
  CALIBRATION_DECIMALS = 4;
  MEASURED_DECIMALS: array[TMeasureUnit] of integer = (1, 2, 3);
  GRID_DECIMALS: array[TMeasureUnit] of integer = (1, 2, 4);
  GRID_INCREMENTS: array[TMeasureUnit] of double = (1, 0.1, 0.0625);
  CALIBRATION_INCREMENT = 0.001;
  DRAPE_SPACING_DECIMALS = 1;
  DRAPE_SPACING_INCREMENT = 1;
  DRAPE_FRAMES_INCREMENT = 10;
  // The lines kept for who is signed in, so the page does not move as it changes
  ACCOUNT_LINES = 3;
  // The same for what each way to Claude needs
  NEEDS_LINES = 2;
  UNIT_CAPTIONS: array[TMeasureUnit] of string = (rsPreferencesUnitMillimetre, rsPreferencesUnitCentimetre, rsPreferencesUnitInch);
  DASH_CAPTIONS: array[TRoleDashStyle] of string = (rsPreferencesRoleDefault, rsPreferencesRoleSolid, rsPreferencesRoleDashed,
    rsPreferencesRoleDotted, rsPreferencesRoleDashDot);

type
  // Holds the controls while the dialog is open
  TPreferencesDialog = class(TForm)
  private
    FTree: TTreeView;
    FPageArea: TPanel;
    // The item in the tree each one opens on
    FTabNodes: array[TPreferencesTab] of TTreeNode;
    FUnitBox, FSquareBox: TComboBox;
    FGridEdits: array[TMeasureUnit] of TFloatSpinEdit;
    FRoleBox, FRoleDashBox: TComboBox;
    FRoleColorButton: TButton;
    FRoleWidthEdit: TFloatSpinEdit;
    FRole: TEdgeRole;
    FRoleStyles: TRoleDisplayStyles;
    FCalibrationXEdit, FCalibrationYEdit, FMeasuredXEdit, FMeasuredYEdit: TFloatSpinEdit;
    FShadeBox: TCheckBox;
    FShareMeasurementsBox: TCheckBox;
    FLightEdit, FStrengthEdit: TFloatSpinEdit;
    FMeasuredXLabel, FMeasuredYLabel: TLabel;
    FKeyEdit, FBlenderEdit: TEdit;
    FBlenderFound: TLabel;
    FHostEdit: TEdit;
    FBackupsBox: TCheckBox;
    FVersionsEdit: TFloatSpinEdit;
    // Shows FBackupFolder, or the standard folder for ''
    FBackupFolderEdit: TEdit;
    FBackupStandardButton: TButton;
    FBackupFolder: string;
    // As last read or saved
    FBackupFolderSaved: string;
    FCloudPage, FBackupPage: TTreeNode;
    FAccountButton, FCodeButton: TButton;
    FAccountLabel: TLabel;
    FCloudTabBox, FExamplesTabBox: TCheckBox;
    // The address in the settings file, as last read or saved
    FHostShown: string;
    FSignedIn: boolean;
    // What is running, nil for nothing; it frees itself
    FAccountTask: TAccountTask;
    FThroughBox: TComboBox;
    FNeedsLabel: TLabel;
    // The choice made, atUnset for none, and as last read or saved
    FAssistantThrough, FThroughSaved: TAssistantThrough;
    // What is known of the key and the host's assistant
    FWays: TAssistantWays;
    // Asking the host; nil for not. It frees itself.
    FLooking: THostAssistantTask;
    FAccountAction: TAccountAction;
    // The sign-in under way asks for a code
    FCodeAsked: boolean;
    FSpacingEdit, FFramesEdit: TFloatSpinEdit;
    FKeyShown: string;
    FApplied: TPreferencesApplied;
    // The unit the measured sizes are typed in, which follows the Units box
    FMeasuredUnit: TMeasureUnit;
    // Each page, and the caption and control rows, which the dialog is sized
    // to show in full
    FHosts: array of TScrollBox;
    FRowPanels: array of TPanel;
    function AddApp(Tab: TPreferencesTab; const ACaption: string): TTreeNode;
    function AddPage(Node: TTreeNode): TScrollBox;
    function AddChildPage(AppNode: TTreeNode; const ACaption: string): TScrollBox;
    function PageOf(Node: TTreeNode): TScrollBox;
    procedure ShowPage(Host: TScrollBox);
    procedure TreeSelectionChanged(Sender: TObject);
    function TreeWidth: integer;
    function AddGroup(Host: TScrollBox; const ACaption: string): TGroupBox;
    function AddRows(Host: TWinControl): TPanel;
    function AddNote(Host: TWinControl; const AText: string): TLabel;
    function AddRow(Rows: TPanel; const ACaption: string; Control: TControl): TLabel;
    function NewSpin(MinValue, MaxValue, Increment: double; Decimals: integer): TFloatSpinEdit;
    procedure BuildGeneralPage;
    procedure BuildDesignPages;
    procedure BuildRoleStylesGroup(Host: TScrollBox);
    procedure ShowRoleStyle;
    procedure StoreRoleStyle;
    procedure RoleChange(Sender: TObject);
    procedure RoleColorClick(Sender: TObject);
    procedure RoleResetClick(Sender: TObject);
    procedure BuildGarmentGroup(Host: TScrollBox);
    procedure BuildClaudeGroup(Host: TScrollBox);
    // Asks the host whether it offers Claude, on a thread
    procedure LookForAssistant;
    procedure AssistantFound(const Found: THostAssistant);
    procedure ShowThrough;
    procedure ThroughChange(Sender: TObject);
    procedure KeyEditChange(Sender: TObject);
    procedure ReadThroughAgain;
    procedure BuildCloudGroup(Host: TScrollBox);
    procedure BuildBackupGroup(AppNode: TTreeNode);
    procedure ShowBackupFolder(const Folder: string);
    procedure BackupChooseClick(Sender: TObject);
    procedure BackupStandardClick(Sender: TObject);
    procedure ReadBackupFolderAgain;
    // False, said and with its page shown, when backups cannot be kept in a folder newly chosen
    function BackupFolderUsable: boolean;
    procedure MoveToBackupFolder(const Folder: string);
    procedure StartAccount(Task: TAccountAction);
    procedure AccountDone(Task: TAccountAction; const Status: TAccountStatus);
    procedure AccountClick(Sender: TObject);
    procedure HostChange(Sender: TObject);
    procedure ShowAccount;
    function OpenBrowser(const Url: string): boolean;
    procedure CodeClick(Sender: TObject);
    function AskCode(const Problem: string; out Code: string): boolean;
    procedure BuildPublishPage;
    procedure BuildDrapePages;
    procedure BlenderChange(Sender: TObject);
    procedure BlenderBrowseClick(Sender: TObject);
    function ExpectedSide: double;
    procedure ShowMeasuredUnit;
    procedure UnitChange(Sender: TObject);
    procedure SquareChange(Sender: TObject);
    procedure WorkOutClick(Sender: TObject);
    procedure ApplyClick(Sender: TObject);
    function WorkArea: TRect;
    // Sizes the dialog to its contents, within the screen
    procedure FitContents;
  protected
    procedure DoShow; override;
  public
    // OK applies before the dialog closes, and keeps it open when that fails
    function CloseQuery: boolean; override;
    constructor CreateDialog(AOwner: TComponent);
    destructor Destroy; override;
    // Shows the sign-in as the settings file and the key store now have it
    procedure ReadAccountAgain;
    procedure ShowPreferences(const Preferences: TPreferences);
    procedure SelectTab(Tab: TPreferencesTab);
    procedure SelectPage(Node: TTreeNode);
    function ReadPreferences: TPreferences;
    // Writes the key file when the key was changed; False with a message
    function SaveKey(out ErrorMessage: string): boolean;
    // Saves the preferences and passes them to the app; False when the
    // settings file could not be written, which is reported
    function Apply: boolean;
  end;

var
  // The dialog while it is open
  OpenDialog: TPreferencesDialog;

constructor TPreferencesDialog.CreateDialog(AOwner: TComponent);
var
  Buttons: TButtonPanel;
begin
  inherited CreateNew(AOwner);
  Caption := rsPreferencesTitle;
  Position := poOwnerFormCenter;
  BorderStyle := bsDialog;
  Height := Scale96ToForm(DIALOG_HEIGHT);
  Buttons := TButtonPanel.Create(Self);
  Buttons.Parent := Self;
  // The Close button is Apply, between Cancel and OK on Linux and after them
  // on Windows
  Buttons.ShowButtons := [pbOK, pbCancel, pbClose];
  Buttons.ShowGlyphs := [pbOK, pbCancel];
  // A close button would close the dialog
  Buttons.CloseButton.Kind := bkCustom;
  Buttons.CloseButton.DefaultCaption := False;
  Buttons.CloseButton.Caption := rsPreferencesApply;
  Buttons.CloseButton.ModalResult := mrNone;
  Buttons.CloseButton.OnClick := @ApplyClick;
  SpaceButtons(Buttons);
  FTree := TTreeView.Create(Self);
  FTree.Align := alLeft;
  FTree.BorderSpacing.Around := ControlGap;
  FTree.ReadOnly := True;
  FTree.ShowRoot := False;
  FTree.ShowButtons := False;
  FTree.RowSelect := True;
  FTree.HideSelection := False;
  FTree.ScrollBars := ssAutoBoth;
  FTree.Parent := Self;
  FPageArea := TPanel.Create(Self);
  FPageArea.BevelOuter := bvNone;
  FPageArea.Align := alClient;
  FPageArea.BorderSpacing.Around := ControlGap;
  FPageArea.Parent := Self;
  BuildGeneralPage;
  BuildDesignPages;
  BuildPublishPage;
  BuildDrapePages;
  FTree.FullExpand;
  FTree.Width := TreeWidth;
  Width := Scale96ToForm(DIALOG_WIDTH) + FTree.Width + 3 * ControlGap;
  FTree.OnSelectionChanged := @TreeSelectionChanged;
  ActiveControl := FTree;
end;

function TPreferencesDialog.AddApp(Tab: TPreferencesTab; const ACaption: string): TTreeNode;
begin
  Result := FTree.Items.Add(nil, ACaption);
  FTabNodes[Tab] := Result;
end;

// A page scrolls only when the screen is too small for the whole dialog. It
// is hidden until its item in the tree is chosen.
function TPreferencesDialog.AddPage(Node: TTreeNode): TScrollBox;
begin
  Result := TScrollBox.Create(Self);
  Result.BorderStyle := bsNone;
  Result.Align := alClient;
  Result.HorzScrollBar.Visible := False;
  Result.Visible := False;
  Result.Parent := FPageArea;
  Node.Data := Result;
  Insert(Result, FHosts, Length(FHosts));
end;

function TPreferencesDialog.AddChildPage(AppNode: TTreeNode; const ACaption: string): TScrollBox;
begin
  Result := AddPage(FTree.Items.AddChild(AppNode, ACaption));
end;

// An app's item without a page of its own shows its first group's
function TPreferencesDialog.PageOf(Node: TTreeNode): TScrollBox;
begin
  while not Assigned(Node.Data) and Node.HasChildren do
    Node := Node.GetFirstChild;
  Result := TScrollBox(Node.Data);
end;

// The new page is shown before the old is hidden, so the area never empties
procedure TPreferencesDialog.ShowPage(Host: TScrollBox);
var
  Other: TScrollBox;
begin
  Host.Visible := True;
  for Other in FHosts do
    if Other <> Host then
      Other.Visible := False;
end;

procedure TPreferencesDialog.TreeSelectionChanged(Sender: TObject);
begin
  if Assigned(FTree.Selected) then
    ShowPage(PageOf(FTree.Selected));
end;

procedure TPreferencesDialog.SelectTab(Tab: TPreferencesTab);
begin
  SelectPage(FTabNodes[Tab]);
end;

procedure TPreferencesDialog.SelectPage(Node: TTreeNode);
begin
  FTree.Selected := Node;
  ShowPage(PageOf(Node));
end;

// Wide enough for the longest caption at its indent
function TPreferencesDialog.TreeWidth: integer;
var
  Node: TTreeNode;
begin
  Result := 0;
  for Node in FTree.Items do
    Result := Max(Result, Node.Level * FTree.Indent + FTree.Canvas.TextWidth(Node.Text));
  Result := Result + FTree.Indent + Scale96ToForm(TREE_MARGIN);
end;

// Below everything already in Host, since top-aligned controls are stacked
// in the order of their tops
procedure StackIn(Host: TWinControl; Control: TControl);
var
  Index, Bottom: integer;
begin
  Bottom := 0;
  for Index := 0 to Host.ControlCount - 1 do
    if Host.Controls[Index] <> Control then
      Bottom := Max(Bottom, Host.Controls[Index].Top + Host.Controls[Index].Height);
  Control.Top := Bottom + 1;
  Control.Align := alTop;
  Control.BorderSpacing.Around := ControlGap;
  Control.Parent := Host;
end;

// A captioned box around one section of a sheet
function TPreferencesDialog.AddGroup(Host: TScrollBox; const ACaption: string): TGroupBox;
begin
  Result := TGroupBox.Create(Self);
  Result.Caption := ACaption;
  Result.AutoSize := True;
  StackIn(Host, Result);
end;

// Controls in two columns, captions on the left
function TPreferencesDialog.AddRows(Host: TWinControl): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.AutoSize := True;
  Result.BevelOuter := bvNone;
  Result.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  Result.ChildSizing.ControlsPerLine := 2;
  Result.ChildSizing.HorizontalSpacing := ControlGap;
  Result.ChildSizing.VerticalSpacing := ControlGap;
  Result.ChildSizing.EnlargeHorizontal := crsHomogenousChildResize;
  StackIn(Host, Result);
  Insert(Result, FRowPanels, Length(FRowPanels));
end;

// Wrapped text across the host
function TPreferencesDialog.AddNote(Host: TWinControl; const AText: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.WordWrap := True;
  Result.AutoSize := True;
  Result.Caption := AText;
  StackIn(Host, Result);
end;

function TPreferencesDialog.AddRow(Rows: TPanel; const ACaption: string; Control: TControl): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Caption := ACaption;
  Result.Layout := tlCenter;
  Result.Parent := Rows;
  Control.Parent := Rows;
end;

function TPreferencesDialog.NewSpin(MinValue, MaxValue, Increment: double; Decimals: integer): TFloatSpinEdit;
begin
  Result := TFloatSpinEdit.Create(Self);
  Result.DecimalPlaces := Decimals;
  Result.MinValue := MinValue;
  Result.MaxValue := MaxValue;
  Result.Increment := Increment;
end;

// The page of its own holds only the units. The rest are pages under it, so
// each is found in the tree and the dialog fits a small laptop's screen.
procedure TPreferencesDialog.BuildGeneralPage;
var
  Group: TGroupBox;
  Host: TScrollBox;
  AppNode: TTreeNode;
begin
  AppNode := AddApp(ptGeneral, rsPreferencesGeneral);
  Host := AddPage(AppNode);
  Group := AddGroup(Host, rsPreferencesUnitGroup);
  FUnitBox := TComboBox.Create(Self);
  FUnitBox.Style := csDropDownList;
  // In the order of TMeasureUnit
  FUnitBox.Items.Add(rsPreferencesUnitMillimetre);
  FUnitBox.Items.Add(rsPreferencesUnitCentimetre);
  FUnitBox.Items.Add(rsPreferencesUnitInch);
  FUnitBox.OnChange := @UnitChange;
  AddRow(AddRows(Group), rsPreferencesUnit, FUnitBox);
  AddNote(Group, rsPreferencesUnitNote);
  Group := AddGroup(Host, rsPreferencesSidePanel);
  FCloudTabBox := TCheckBox.Create(Self);
  FCloudTabBox.Caption := rsPreferencesCloudTab;
  StackIn(Group, FCloudTabBox);
  FExamplesTabBox := TCheckBox.Create(Self);
  FExamplesTabBox.Caption := rsPreferencesExamplesTab;
  StackIn(Group, FExamplesTabBox);
  AddNote(Group, rsPreferencesSidePanelNote);
  BuildClaudeGroup(AddChildPage(AppNode, rsPreferencesClaude));
  FTabNodes[ptAssistants] := AppNode.GetLastChild;
  BuildCloudGroup(AddChildPage(AppNode, rsPreferencesCloud));
  FCloudPage := AppNode.GetLastChild;
  BuildBackupGroup(AppNode);
end;

procedure TPreferencesDialog.BuildDesignPages;
var
  Group: TGroupBox;
  Rows: TPanel;
  AUnit: TMeasureUnit;
  AppNode: TTreeNode;
begin
  AppNode := AddApp(ptDesign, rsPreferencesDesign);
  Group := AddGroup(AddChildPage(AppNode, rsPreferencesGrid), rsPreferencesGrid);
  Rows := AddRows(Group);
  for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
  begin
    FGridEdits[AUnit] := NewSpin(MIN_GRID_STEPS[AUnit], MAX_GRID_STEP / MILLIMETRES_PER_UNIT[AUnit], GRID_INCREMENTS[AUnit],
      GRID_DECIMALS[AUnit]);
    AddRow(Rows, UNIT_CAPTIONS[AUnit], FGridEdits[AUnit]);
  end;
  AddNote(Group, rsPreferencesGridNote);
  BuildRoleStylesGroup(AddChildPage(AppNode, rsPreferencesRoleStyles));
  BuildGarmentGroup(AddChildPage(AppNode, rsPreferencesGarment));
end;

procedure TPreferencesDialog.BuildRoleStylesGroup(Host: TScrollBox);
var
  Group: TGroupBox;
  Rows: TPanel;
  Role: TEdgeRole;
  Dash: TRoleDashStyle;
  ResetButton: TButton;
begin
  Group := AddGroup(Host, rsPreferencesRoleStyles);
  Rows := AddRows(Group);
  FRoleBox := TComboBox.Create(Self);
  FRoleBox.Style := csDropDownList;
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
    FRoleBox.Items.Add(RoleCaption(Role));
  FRoleBox.OnChange := @RoleChange;
  AddRow(Rows, rsPreferencesRole, FRoleBox);
  FRoleColorButton := TButton.Create(Self);
  FRoleColorButton.OnClick := @RoleColorClick;
  AddRow(Rows, rsPreferencesRoleColor, FRoleColorButton);
  FRoleDashBox := TComboBox.Create(Self);
  FRoleDashBox.Style := csDropDownList;
  for Dash := Low(TRoleDashStyle) to High(TRoleDashStyle) do
    FRoleDashBox.Items.Add(DASH_CAPTIONS[Dash]);
  AddRow(Rows, rsPreferencesRoleDash, FRoleDashBox);
  FRoleWidthEdit := NewSpin(0, MAX_ROLE_WIDTH, 0.5, 1);
  AddRow(Rows, rsPreferencesRoleWidth, FRoleWidthEdit);
  ResetButton := TButton.Create(Self);
  ResetButton.Caption := rsPreferencesRoleReset;
  ResetButton.OnClick := @RoleResetClick;
  AddRow(Rows, '', ResetButton);
  AddNote(Group, rsPreferencesRoleNote);
end;

procedure TPreferencesDialog.ShowRoleStyle;
begin
  if FRoleStyles[FRole].Color = '' then
    FRoleColorButton.Caption := rsPreferencesRoleDefault
  else
    FRoleColorButton.Caption := FRoleStyles[FRole].Color;
  FRoleDashBox.ItemIndex := Ord(FRoleStyles[FRole].Dash);
  FRoleWidthEdit.Value := FRoleStyles[FRole].Width;
end;

procedure TPreferencesDialog.StoreRoleStyle;
begin
  if FRoleDashBox.ItemIndex >= 0 then
    FRoleStyles[FRole].Dash := TRoleDashStyle(FRoleDashBox.ItemIndex);
  FRoleStyles[FRole].Width := FRoleWidthEdit.Value;
end;

procedure TPreferencesDialog.RoleChange(Sender: TObject);
begin
  if FRoleBox.ItemIndex < 0 then
    Exit;
  StoreRoleStyle;
  FRole := TEdgeRole(FRoleBox.ItemIndex);
  ShowRoleStyle;
end;

procedure TPreferencesDialog.RoleColorClick(Sender: TObject);
var
  ChosenColor: string;
begin
  ChosenColor := RoleDisplayColor(FRole, FRoleStyles[FRole]);
  if ChooseMaterialColor(Self, ChosenColor) then
  begin
    FRoleStyles[FRole].Color := ChosenColor;
    FRoleColorButton.Caption := ChosenColor;
  end;
end;

procedure TPreferencesDialog.RoleResetClick(Sender: TObject);
begin
  FRoleStyles[FRole] := Default(TRoleDisplayStyle);
  ShowRoleStyle;
end;

procedure TPreferencesDialog.BuildGarmentGroup(Host: TScrollBox);
var
  Group: TGroupBox;
  Rows: TPanel;
begin
  Group := AddGroup(Host, rsPreferencesGarment);
  FShadeBox := TCheckBox.Create(Self);
  FShadeBox.Caption := rsPreferencesGarmentShade;
  StackIn(Group, FShadeBox);
  Rows := AddRows(Group);
  FLightEdit := NewSpin(0, 359, 15, 0);
  AddRow(Rows, rsPreferencesGarmentLight, FLightEdit);
  FStrengthEdit := NewSpin(0, 100, 10, 0);
  AddRow(Rows, rsPreferencesGarmentStrength, FStrengthEdit);
  AddNote(Group, rsPreferencesGarmentNote);
end;

// The key is shown masked; from the environment it cannot be changed here
procedure TPreferencesDialog.BuildClaudeGroup(Host: TScrollBox);
var
  Group: TGroupBox;
  Rows: TPanel;
  Source: TKeySource;
begin
  Group := AddGroup(Host, rsPreferencesClaude);
  Rows := AddRows(Group);
  FThroughBox := TComboBox.Create(Self);
  FThroughBox.Style := csDropDownList;
  FThroughBox.OnChange := @ThroughChange;
  AddRow(Rows, rsThroughUses, FThroughBox);
  FKeyEdit := TEdit.Create(Self);
  FKeyEdit.PasswordChar := '*';
  FKeyShown := AssistantKey(Source);
  FKeyEdit.Text := FKeyShown;
  FKeyEdit.Enabled := Source <> ksEnvironment;
  FKeyEdit.OnChange := @KeyEditChange;
  AddRow(Rows, rsPreferencesClaudeKey, FKeyEdit);
  FNeedsLabel := AddNote(Group, '');
  // It holds the host's own text
  FNeedsLabel.ShowAccelChar := False;
  if Source = ksEnvironment then
    AddNote(Group, rsPreferencesClaudeFromEnvironment);
  AddNote(Group, rsPreferencesClaudeNote);
  FShareMeasurementsBox := TCheckBox.Create(Self);
  FShareMeasurementsBox.Caption := rsPreferencesClaudeMeasurements;
  StackIn(Group, FShareMeasurementsBox);
  AddNote(Group, rsPreferencesClaudeMeasurementsNote);
end;

procedure TPreferencesDialog.LookForAssistant;
begin
  if Assigned(FLooking) then
    FLooking.Forget;
  FLooking := nil;
  if FWays.Address <> Trim(FHostEdit.Text) then
  begin
    FWays.Address := Trim(FHostEdit.Text);
    FWays.Found := Default(THostAssistant);
    FWays.Looked := False;
  end;
  if FWays.Address <> '' then
    FLooking := THostAssistantTask.Create(FWays.Address, False, @AssistantFound);
  ShowThrough;
end;

procedure TPreferencesDialog.AssistantFound(const Found: THostAssistant);
begin
  FLooking := nil;
  FWays.Found := LatestAnswer(FWays.Found, Found);
  FWays.Looked := True;
  ShowThrough;
end;

// Both are always listed, with what one that cannot be used needs below.
// Without a choice made, the list shows what is used now and none is stored.
procedure TPreferencesDialog.ShowThrough;
var
  Through: TAssistantThrough;
begin
  FWays.HasKey := Trim(FKeyEdit.Text) <> '';
  FWays.Choice := FAssistantThrough;
  FThroughBox.Items.BeginUpdate;
  try
    FThroughBox.Items.Clear;
    for Through in [atKey, atHost] do
      FThroughBox.Items.Add(ThroughCaption(Through, FWays));
  finally
    FThroughBox.Items.EndUpdate;
  end;
  FThroughBox.ItemIndex := Ord(ViewAssistant(FWays).Through) - Ord(atKey);
  FNeedsLabel.Caption := AssistantNeeds(FWays);
end;

procedure TPreferencesDialog.ThroughChange(Sender: TObject);
begin
  if FThroughBox.ItemIndex >= 0 then
    FAssistantThrough := TAssistantThrough(FThroughBox.ItemIndex + Ord(atKey));
end;

procedure TPreferencesDialog.KeyEditChange(Sender: TObject);
begin
  ShowThrough;
end;

// As the backup folder's: a Claude tab in another window stores its choice at once
procedure TPreferencesDialog.ReadThroughAgain;
var
  Current: TAssistantThrough;
begin
  Current := UserPreferences.AssistantThrough;
  if Current = FThroughSaved then
    Exit;
  if FAssistantThrough = FThroughSaved then
    FAssistantThrough := Current;
  FThroughSaved := Current;
  ShowThrough;
end;

procedure TPreferencesDialog.BuildCloudGroup(Host: TScrollBox);
var
  Group: TGroupBox;
  Rows: TPanel;
begin
  Group := AddGroup(Host, rsPreferencesCloud);
  Rows := AddRows(Group);
  FHostEdit := TEdit.Create(Self);
  FHostEdit.OnChange := @HostChange;
  AddRow(Rows, rsPreferencesCloudHost, FHostEdit);
  // Not sized to its caption, which changes
  FAccountButton := TButton.Create(Self);
  FAccountButton.OnClick := @AccountClick;
  AddRow(Rows, '', FAccountButton);
  FCodeButton := TButton.Create(Self);
  FCodeButton.Caption := rsPreferencesCloudUseCode;
  FCodeButton.Hint := rsPreferencesCloudUseCodeHint;
  FCodeButton.ShowHint := True;
  FCodeButton.OnClick := @CodeClick;
  AddRow(Rows, '', FCodeButton);
  FAccountLabel := AddNote(Group, '');
  // It holds the host's own text
  FAccountLabel.ShowAccelChar := False;
  AddNote(Group, rsPreferencesCloudNote);
end;

procedure TPreferencesDialog.BuildBackupGroup(AppNode: TTreeNode);
var
  Host: TScrollBox;
  Group: TGroupBox;
  Rows: TPanel;
  Choose: TButton;
begin
  Host := AddChildPage(AppNode, rsPreferencesBackup);
  FBackupPage := AppNode.GetLastChild;
  Group := AddGroup(Host, rsPreferencesBackup);
  FBackupsBox := TCheckBox.Create(Self);
  FBackupsBox.Caption := rsPreferencesBackups;
  StackIn(Group, FBackupsBox);
  Rows := AddRows(Group);
  FVersionsEdit := NewSpin(0, MAX_BACKUP_VERSIONS, 1, 0);
  AddRow(Rows, rsPreferencesBackupVersions, FVersionsEdit);
  FBackupFolderEdit := TEdit.Create(Self);
  FBackupFolderEdit.ReadOnly := True;
  FBackupFolderEdit.ShowHint := True;
  AddRow(Rows, rsPreferencesBackupFolder, FBackupFolderEdit);
  Choose := TButton.Create(Self);
  Choose.Caption := rsPreferencesBackupChoose;
  Choose.AutoSize := True;
  Choose.OnClick := @BackupChooseClick;
  AddRow(Rows, '', Choose);
  FBackupStandardButton := TButton.Create(Self);
  FBackupStandardButton.Caption := rsPreferencesBackupStandard;
  FBackupStandardButton.AutoSize := True;
  FBackupStandardButton.OnClick := @BackupStandardClick;
  AddRow(Rows, '', FBackupStandardButton);
  AddNote(Group, rsPreferencesBackupUnsaved);
  AddNote(Group, rsPreferencesBackupNote);
  AddNote(Group, rsPreferencesBackupPrivate);
end;

procedure TPreferencesDialog.ShowBackupFolder(const Folder: string);
begin
  FBackupFolder := Folder;
  if Folder = '' then
    FBackupFolderEdit.Text := StandardBackupFolder
  else
    FBackupFolderEdit.Text := Folder;
  // The whole path, which may be longer than the box
  FBackupFolderEdit.Hint := FBackupFolderEdit.Text;
  FBackupStandardButton.Enabled := Folder <> '';
end;

procedure TPreferencesDialog.BackupChooseClick(Sender: TObject);
var
  Dialog: TSelectDirectoryDialog;
begin
  Dialog := TSelectDirectoryDialog.Create(Self);
  try
    Dialog.InitialDir := FBackupFolder;
    if Dialog.Execute then
      ShowBackupFolder(Dialog.FileName);
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure TPreferencesDialog.BackupStandardClick(Sender: TObject);
begin
  ShowBackupFolder('');
end;

// Another app may have saved one since: OK here must not put the old one back.
// One chosen here and not applied yet stays.
procedure TPreferencesDialog.ReadBackupFolderAgain;
var
  Current: string;
begin
  Current := UserPreferences.BackupFolder;
  if Current = FBackupFolderSaved then
    Exit;
  if FBackupFolder = FBackupFolderSaved then
    ShowBackupFolder(Current);
  FBackupFolderSaved := Current;
end;

// One set before is not refused, or no other preference could be changed
// while its disk is out
function TPreferencesDialog.BackupFolderUsable: boolean;
var
  Reason: string;
begin
  Result := (FBackupFolder = FBackupFolderSaved) or CheckChosenBackupFolder(FBackupFolder, Reason);
  if Result then
    Exit;
  FTree.Selected := FBackupPage;
  MessageDlg(Format(rsPreferencesBackupRefused, [FBackupFolderEdit.Text, Reason]), mtError, [mbOK], 0);
end;

procedure TPreferencesDialog.MoveToBackupFolder(const Folder: string);
var
  OldFolder, Reason: string;
begin
  OldFolder := FBackupFolderSaved;
  FBackupFolderSaved := Folder;
  if (Folder <> OldFolder) and not MoveBackups(OldFolder, Folder, Reason) then
    MessageDlg(Format(rsPreferencesBackupNotMoved, [Reason]), mtWarning, [mbOK], 0);
end;

destructor TPreferencesDialog.Destroy;
begin
  if OpenDialog = Self then
    OpenDialog := nil;
  // It may still wait for the network, so it is left to end by itself
  if Assigned(FAccountTask) then
    FAccountTask.Forget;
  if Assigned(FLooking) then
    FLooking.Forget;
  inherited Destroy;
end;

procedure TPreferencesDialog.StartAccount(Task: TAccountAction);
begin
  FAccountAction := Task;
  FCodeAsked := False;
  case Task of
    acCheck: FAccountLabel.Caption := rsPreferencesCloudChecking;
    acSignIn: FAccountLabel.Caption := rsPreferencesCloudWaiting;
    acSignOut: FAccountLabel.Caption := rsPreferencesCloudSigningOut;
  end;
  FAccountTask := TAccountTask.Create(Task, Trim(FHostEdit.Text), @AccountDone, @OpenBrowser, @AskCode);
  ShowAccount;
end;

// The button does what can be done now. The host cannot be changed while
// signed in, or its key would be left behind there, nor while an answer about
// it is on its way.
procedure TPreferencesDialog.ShowAccount;
begin
  // Until the browser is opened, whether the host can show a code is not known
  FCodeButton.Enabled := False;
  FHostEdit.Enabled := not FSignedIn and not Assigned(FAccountTask);
  // Signed in, the Cloud tab stays, so it can be hidden only once known to be signed out
  FCloudTabBox.Enabled := FHostEdit.Enabled;
  if FSignedIn then
    FCloudTabBox.Checked := True;
  if Assigned(FAccountTask) and (FAccountAction = acSignIn) then
    FAccountButton.Caption := rsPreferencesCloudStop
  else if FSignedIn then
    FAccountButton.Caption := rsPreferencesCloudSignOut
  else
    FAccountButton.Caption := rsPreferencesCloudSignIn;
  if Assigned(FAccountTask) then
    FAccountButton.Enabled := FAccountAction = acSignIn
  else
    FAccountButton.Enabled := FSignedIn or (Trim(FHostEdit.Text) <> '');
end;

procedure TPreferencesDialog.HostChange(Sender: TObject);
begin
  ShowAccount;
end;

procedure TPreferencesDialog.AccountClick(Sender: TObject);
begin
  if Assigned(FAccountTask) then
    FAccountTask.Cancel
  else if FSignedIn then
    StartAccount(acSignOut)
  else
    StartAccount(acSignIn);
end;

function TPreferencesDialog.OpenBrowser(const Url: string): boolean;
begin
  Result := OpenURL(Url);
  FCodeButton.Enabled := Result and not FCodeAsked and FAccountTask.CanTypeCode;
end;

procedure TPreferencesDialog.CodeClick(Sender: TObject);
begin
  FCodeAsked := True;
  FCodeButton.Enabled := False;
  FAccountTask.UseTypedCode;
end;

function AskSignInCode(const Problem: string; out Code: string): boolean;
var
  Prompt: string;
begin
  Prompt := rsPreferencesCloudCode;
  if Problem <> '' then
    Prompt := Problem + LineEnding + Prompt;
  Code := '';
  Result := InputQuery(rsPreferencesCloudCodeTitle, Prompt, Code);
end;

function TPreferencesDialog.AskCode(const Problem: string; out Code: string): boolean;
begin
  // Also when the app could not listen, and the button was never used
  FCodeAsked := True;
  FCodeButton.Enabled := False;
  Result := AskSignInCode(Problem, Code);
end;

// Signing in keeps the host's address at once, as Cancel would otherwise
// leave the user signed in to a host the settings do not have
procedure TPreferencesDialog.AccountDone(Task: TAccountAction; const Status: TAccountStatus);
var
  Reason: string;
begin
  FAccountTask := nil;
  FSignedIn := Status.SignedIn;
  FAccountLabel.Caption := Status.Text;
  ShowAccount;
  LookForAssistant;
  if (Task = acSignIn) and Status.SignedIn then
    if SaveUserSignedInHost(Trim(FHostEdit.Text), Reason) then
      FHostShown := Trim(FHostEdit.Text)
    else
      MessageDlg(Format(rsPreferencesNotSaved, [Reason]), mtError, [mbOK], 0);
  // The app tells the others
  if (Task = acSignOut) or (Task = acSignIn) and Status.SignedIn then
    FApplied(UserPreferences);
end;

// An address being typed here stays, unless another was saved
procedure TPreferencesDialog.ReadAccountAgain;
var
  Address: string;
begin
  if Assigned(FAccountTask) then
    Exit;
  Address := UserPreferences.HostAddress;
  if Address <> FHostShown then
  begin
    FHostShown := Address;
    FHostEdit.Text := Address;
  end;
  StartAccount(acCheck);
end;

procedure PreferencesSavedElsewhere;
begin
  if not Assigned(OpenDialog) then
    Exit;
  OpenDialog.ReadBackupFolderAgain;
  OpenDialog.ReadThroughAgain;
  OpenDialog.ReadAccountAgain;
end;

// A key saved is not written again at the next Apply
function TPreferencesDialog.SaveKey(out ErrorMessage: string): boolean;
begin
  ErrorMessage := '';
  Result := not FKeyEdit.Enabled or (FKeyEdit.Text = FKeyShown) or SaveAssistantKey(FKeyEdit.Text, ErrorMessage);
  if Result then
    FKeyShown := FKeyEdit.Text;
end;

// A key that cannot be saved is reported, but the other preferences still are
function TPreferencesDialog.Apply: boolean;
var
  Preferences: TPreferences;
  Reason: string;
begin
  ReadBackupFolderAgain;
  ReadThroughAgain;
  if not BackupFolderUsable then
    Exit(False);
  Preferences := ReadPreferences;
  if not SaveKey(Reason) then
    MessageDlg(Format(rsPreferencesKeyNotSaved, [Reason]), mtError, [mbOK], 0);
  Result := SaveUserPreferences(Preferences, Reason);
  if Result then
  begin
    FHostShown := Preferences.HostAddress;
    FThroughSaved := Preferences.AssistantThrough;
    FApplied(Preferences);
    MoveToBackupFolder(Preferences.BackupFolder);
  end
  else
    MessageDlg(Format(rsPreferencesNotSaved, [Reason]), mtError, [mbOK], 0);
end;

procedure TPreferencesDialog.ApplyClick(Sender: TObject);
begin
  Apply;
end;

function TPreferencesDialog.CloseQuery: boolean;
begin
  Result := inherited CloseQuery;
  if Result and (ModalResult = mrOk) then
    Result := Apply;
end;

// The test print shares the calibration's page, since it fills in the factors
procedure TPreferencesDialog.BuildPublishPage;
var
  Host: TScrollBox;
  Group: TGroupBox;
  Rows: TPanel;
  WorkOut: TButton;
begin
  Host := AddPage(AddApp(ptPublish, rsPreferencesPublish));
  Group := AddGroup(Host, rsPreferencesCalibration);
  Rows := AddRows(Group);
  FCalibrationXEdit := NewSpin(MIN_CALIBRATION, MAX_CALIBRATION, CALIBRATION_INCREMENT, CALIBRATION_DECIMALS);
  AddRow(Rows, rsPreferencesCalibrationX, FCalibrationXEdit);
  FCalibrationYEdit := NewSpin(MIN_CALIBRATION, MAX_CALIBRATION, CALIBRATION_INCREMENT, CALIBRATION_DECIMALS);
  AddRow(Rows, rsPreferencesCalibrationY, FCalibrationYEdit);
  AddNote(Group, rsPreferencesCalibrationNote);
  Group := AddGroup(Host, rsPreferencesTestPrint);
  AddNote(Group, rsPreferencesTestPrintNote);
  Rows := AddRows(Group);
  FSquareBox := TComboBox.Create(Self);
  FSquareBox.Style := csDropDownList;
  FSquareBox.Items.Add(rsPreferencesSquareMetric);
  FSquareBox.Items.Add(rsPreferencesSquareInch);
  FSquareBox.ItemIndex := 0;
  FSquareBox.OnChange := @SquareChange;
  AddRow(Rows, rsPreferencesTestSquare, FSquareBox);
  FMeasuredXEdit := NewSpin(0, 1000, 0.1, 1);
  FMeasuredXLabel := AddRow(Rows, '', FMeasuredXEdit);
  FMeasuredYEdit := NewSpin(0, 1000, 0.1, 1);
  FMeasuredYLabel := AddRow(Rows, '', FMeasuredYEdit);
  WorkOut := TButton.Create(Self);
  WorkOut.Caption := rsPreferencesWorkOut;
  WorkOut.AutoSize := True;
  WorkOut.OnClick := @WorkOutClick;
  AddRow(Rows, '', WorkOut);
end;

procedure TPreferencesDialog.BuildDrapePages;
var
  AppNode: TTreeNode;
  Group: TGroupBox;
  Rows: TPanel;
  Browse: TButton;
begin
  AppNode := AddApp(ptDrape, rsPreferencesDrape);
  Group := AddGroup(AddChildPage(AppNode, rsPreferencesBlender), rsPreferencesBlender);
  Rows := AddRows(Group);
  FBlenderEdit := TEdit.Create(Self);
  FBlenderEdit.OnChange := @BlenderChange;
  AddRow(Rows, rsPreferencesBlenderProgram, FBlenderEdit);
  Browse := TButton.Create(Self);
  Browse.Caption := rsPreferencesBlenderBrowse;
  Browse.AutoSize := True;
  Browse.OnClick := @BlenderBrowseClick;
  AddRow(Rows, '', Browse);
  FBlenderFound := AddNote(Group, '');
  AddNote(Group, Format(rsPreferencesBlenderNote, [BLENDER_SCRIPT_VERSION]));
  Group := AddGroup(AddChildPage(AppNode, rsPreferencesDraping), rsPreferencesDraping);
  Rows := AddRows(Group);
  FSpacingEdit := NewSpin(MIN_DRAPE_SPACING, MAX_DRAPE_SPACING, DRAPE_SPACING_INCREMENT, DRAPE_SPACING_DECIMALS);
  AddRow(Rows, rsPreferencesDrapeSpacing, FSpacingEdit);
  FFramesEdit := NewSpin(MIN_DRAPE_FRAMES, MAX_DRAPE_FRAMES, DRAPE_FRAMES_INCREMENT, 0);
  AddRow(Rows, rsPreferencesDrapeFrames, FFramesEdit);
  AddNote(Group, rsPreferencesDrapingNote);
end;

// Says which Blender will run, as the program is typed
procedure TPreferencesDialog.BlenderChange(Sender: TObject);
var
  Found: string;
begin
  Found := FindBlender(Trim(FBlenderEdit.Text));
  if Found = '' then
    FBlenderFound.Caption := rsPreferencesBlenderMissing
  else
    FBlenderFound.Caption := Format(rsPreferencesBlenderFound, [Found]);
end;

procedure TPreferencesDialog.BlenderBrowseClick(Sender: TObject);
var
  Dialog: TOpenDialog;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.FileName := FBlenderEdit.Text;
    if Dialog.Execute then
      FBlenderEdit.Text := Dialog.FileName;
  finally
    FreeAndNil(Dialog);
  end;
end;

// The screen the dialog opens on, less the panels and a margin for the
// window frame, which the form's size leaves out
function TPreferencesDialog.WorkArea: TRect;
var
  Frame: integer;
begin
  if Owner is TCustomForm then
    Result := TCustomForm(Owner).Monitor.WorkareaRect
  else
    Result := Screen.WorkAreaRect;
  Frame := Scale96ToForm(FRAME_MARGIN);
  Result.Right := Result.Right - Frame;
  Result.Bottom := Result.Bottom - Frame;
end;

// The sizes are only known once the controls are laid out with the real font,
// which can be larger than the screen resolution alone gives. Only the page
// shown is laid out, so each is shown in turn to be measured, and the one
// chosen is shown again at the end. The width comes first, since wrapped
// notes are taller in a narrower dialog.
procedure TPreferencesDialog.FitContents;
var
  Index, Content, Extra, PreferredWidth, PreferredHeight: integer;
  Limit: TRect;
  Control: TControl;
  Host, Chosen: TScrollBox;
begin
  Limit := WorkArea;
  Chosen := PageOf(FTree.Selected);
  Extra := TreeWidth - FTree.Width;
  FTree.Width := FTree.Width + Extra;
  Width := Width + Extra;
  Extra := 0;
  for Host in FHosts do
  begin
    ShowPage(Host);
    DisableAutoSizing;
    EnableAutoSizing;
    for Index := 0 to High(FRowPanels) do
      if FRowPanels[Index].IsVisible then
      begin
        PreferredWidth := 0;
        PreferredHeight := 0;
        FRowPanels[Index].GetPreferredSize(PreferredWidth, PreferredHeight, True);
        Extra := Max(Extra, PreferredWidth - FRowPanels[Index].Width);
      end;
  end;
  Width := Min(Width + Extra, Limit.Width);
  Extra := Low(integer);
  for Host in FHosts do
  begin
    // Laid out again at the new width before the notes are measured
    ShowPage(Host);
    DisableAutoSizing;
    EnableAutoSizing;
    Content := 0;
    for Control in Host.GetEnumeratorControls do
      Content := Max(Content, Control.Top + Control.Height + Control.BorderSpacing.Around + Control.BorderSpacing.Bottom);
    Extra := Max(Extra, Content - Host.ClientHeight);
  end;
  Height := Min(Height + Extra, Limit.Height);
  ShowPage(Chosen);
end;

// Only a shown dialog is laid out, so it is fitted here and centred again
procedure TPreferencesDialog.DoShow;
begin
  inherited DoShow;
  FAccountLabel.Constraints.MinHeight := ACCOUNT_LINES * Canvas.TextHeight(rsPreferencesCloud);
  FNeedsLabel.Constraints.MinHeight := NEEDS_LINES * Canvas.TextHeight(rsPreferencesCloud);
  FitContents;
  MoveToDefaultPosition;
end;

procedure TPreferencesDialog.ShowPreferences(const Preferences: TPreferences);
var
  AUnit: TMeasureUnit;
begin
  FUnitBox.ItemIndex := Ord(Preferences.MeasureUnit);
  for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
    FGridEdits[AUnit].Value := Preferences.GridSteps[AUnit];
  FRole := Low(TEdgeRole);
  FRoleBox.ItemIndex := Ord(FRole);
  FRoleStyles := Preferences.RoleStyles;
  ShowRoleStyle;
  FCalibrationXEdit.Value := Preferences.Calibration.X;
  FCalibrationYEdit.Value := Preferences.Calibration.Y;
  FShadeBox.Checked := Preferences.GarmentShading;
  FShareMeasurementsBox.Checked := Preferences.AssistantMeasurements;
  FAssistantThrough := Preferences.AssistantThrough;
  FThroughSaved := FAssistantThrough;
  FLightEdit.Value := Preferences.GarmentLightAngle;
  FStrengthEdit.Value := Preferences.GarmentShadeStrength * 100;
  FBlenderEdit.Text := Preferences.BlenderProgram;
  BlenderChange(nil);
  FSpacingEdit.Value := Preferences.DrapeSpacing;
  FFramesEdit.Value := Preferences.DrapeFrames;
  FHostShown := Preferences.HostAddress;
  FHostEdit.Text := FHostShown;
  FWays.Address := FHostShown;
  ShowThrough;
  FCloudTabBox.Checked := Preferences.ShowCloudTab;
  FExamplesTabBox.Checked := Preferences.ShowExamplesTab;
  FBackupsBox.Checked := Preferences.Backups;
  FVersionsEdit.Value := Preferences.BackupVersions;
  FBackupFolderSaved := Preferences.BackupFolder;
  ShowBackupFolder(FBackupFolderSaved);
  StartAccount(acCheck);
  FSquareBox.ItemIndex := 0;
  FMeasuredUnit := Preferences.MeasureUnit;
  ShowMeasuredUnit;
  FMeasuredXEdit.Value := ExpectedSide / MILLIMETRES_PER_UNIT[FMeasuredUnit];
  FMeasuredYEdit.Value := FMeasuredXEdit.Value;
end;

function TPreferencesDialog.ReadPreferences: TPreferences;
var
  AUnit: TMeasureUnit;
begin
  Result := DefaultPreferences;
  StoreRoleStyle;
  Result.RoleStyles := FRoleStyles;
  if FUnitBox.ItemIndex >= 0 then
    Result.MeasureUnit := TMeasureUnit(FUnitBox.ItemIndex);
  for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
    if GridStepIsUsable(FGridEdits[AUnit].Value, AUnit) then
      Result.GridSteps[AUnit] := FGridEdits[AUnit].Value;
  Result.Calibration.X := FCalibrationXEdit.Value;
  Result.Calibration.Y := FCalibrationYEdit.Value;
  if not CalibrationIsUsable(Result.Calibration) then
    Result.Calibration := NoCalibration;
  Result.GarmentShading := FShadeBox.Checked;
  Result.AssistantMeasurements := FShareMeasurementsBox.Checked;
  Result.AssistantThrough := FAssistantThrough;
  Result.GarmentLightAngle := FLightEdit.Value;
  Result.GarmentShadeStrength := EnsureRange(FStrengthEdit.Value / 100, 0, 1);
  Result.BlenderProgram := Trim(FBlenderEdit.Text);
  Result.DrapeSpacing := EnsureRange(FSpacingEdit.Value, MIN_DRAPE_SPACING, MAX_DRAPE_SPACING);
  Result.HostAddress := Trim(FHostEdit.Text);
  Result.ShowCloudTab := FCloudTabBox.Checked;
  Result.ShowExamplesTab := FExamplesTabBox.Checked;
  Result.Backups := FBackupsBox.Checked;
  Result.BackupFolder := FBackupFolder;
  Result.BackupVersions := EnsureRange(Round(FVersionsEdit.Value), 0, MAX_BACKUP_VERSIONS);
  Result.DrapeFrames := EnsureRange(Round(FFramesEdit.Value), MIN_DRAPE_FRAMES, MAX_DRAPE_FRAMES);
end;

// The side of the test square chosen, in mm
function TPreferencesDialog.ExpectedSide: double;
begin
  if FSquareBox.ItemIndex = 1 then
    Result := INCH_TEST_SQUARE_SIDE
  else
    Result := METRIC_TEST_SQUARE_SIDE;
end;

procedure TPreferencesDialog.ShowMeasuredUnit;
begin
  FMeasuredXLabel.Caption := Format(rsPreferencesMeasuredX, [MEASURE_UNIT_NAMES[FMeasuredUnit]]);
  FMeasuredYLabel.Caption := Format(rsPreferencesMeasuredY, [MEASURE_UNIT_NAMES[FMeasuredUnit]]);
  FMeasuredXEdit.DecimalPlaces := MEASURED_DECIMALS[FMeasuredUnit];
  FMeasuredYEdit.DecimalPlaces := MEASURED_DECIMALS[FMeasuredUnit];
  FMeasuredXEdit.Increment := IntPower(10, -MEASURED_DECIMALS[FMeasuredUnit]);
  FMeasuredYEdit.Increment := FMeasuredXEdit.Increment;
  FMeasuredXEdit.MaxValue := 2 * INCH_TEST_SQUARE_SIDE / MILLIMETRES_PER_UNIT[FMeasuredUnit];
  FMeasuredYEdit.MaxValue := FMeasuredXEdit.MaxValue;
end;

// The measured sizes keep their length in the new unit
procedure TPreferencesDialog.UnitChange(Sender: TObject);
var
  Across, Down: double;
begin
  if FUnitBox.ItemIndex < 0 then
    Exit;
  Across := FMeasuredXEdit.Value * MILLIMETRES_PER_UNIT[FMeasuredUnit];
  Down := FMeasuredYEdit.Value * MILLIMETRES_PER_UNIT[FMeasuredUnit];
  FMeasuredUnit := TMeasureUnit(FUnitBox.ItemIndex);
  ShowMeasuredUnit;
  FMeasuredXEdit.Value := Across / MILLIMETRES_PER_UNIT[FMeasuredUnit];
  FMeasuredYEdit.Value := Down / MILLIMETRES_PER_UNIT[FMeasuredUnit];
end;

// Starts the measured sizes at the square's own, so only what differs is typed
procedure TPreferencesDialog.SquareChange(Sender: TObject);
begin
  FMeasuredXEdit.Value := ExpectedSide / MILLIMETRES_PER_UNIT[FMeasuredUnit];
  FMeasuredYEdit.Value := FMeasuredXEdit.Value;
end;

procedure TPreferencesDialog.WorkOutClick(Sender: TObject);
var
  Scale: double;
begin
  Scale := MILLIMETRES_PER_UNIT[FMeasuredUnit];
  FCalibrationXEdit.Value := CorrectedCalibration(FCalibrationXEdit.Value, ExpectedSide, FMeasuredXEdit.Value * Scale);
  FCalibrationYEdit.Value := CorrectedCalibration(FCalibrationYEdit.Value, ExpectedSide, FMeasuredYEdit.Value * Scale);
  // The new factors would print the square true, so the next print starts afresh
  SquareChange(nil);
end;

// Whether the user is signed in to the host when it closes
function RunPreferences(AOwner: TComponent; FirstTab: TPreferencesTab; OnCloud: boolean; Applied: TPreferencesApplied): boolean;
var
  Dialog: TPreferencesDialog;
begin
  Dialog := TPreferencesDialog.CreateDialog(AOwner);
  try
    Dialog.FApplied := Applied;
    OpenDialog := Dialog;
    Dialog.ShowPreferences(UserPreferences);
    if OnCloud then
      Dialog.SelectPage(Dialog.FCloudPage)
    else
      Dialog.SelectTab(FirstTab);
    Dialog.ShowModal;
    Result := Dialog.FSignedIn;
  finally
    FreeAndNil(Dialog);
  end;
end;

procedure EditPreferences(AOwner: TComponent; FirstTab: TPreferencesTab; Applied: TPreferencesApplied);
begin
  RunPreferences(AOwner, FirstTab, False, Applied);
end;

function EditCloudPreferences(AOwner: TComponent; Applied: TPreferencesApplied): boolean;
begin
  Result := RunPreferences(AOwner, ptGeneral, True, Applied);
end;

end.
