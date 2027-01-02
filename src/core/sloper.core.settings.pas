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

// The app's own settings, kept in settings.json in the config folder: things
// that belong to the user rather than to a pattern, such as panel layout, and
// the preferences the three apps share (units, grid, printer calibration).
// A missing file is a first run, so the defaults stand. No LCL dependency.
unit Sloper.Core.Settings;

{$mode ObjFPC}{$H+}

interface

uses
  Sloper.Core.Measurements, Sloper.Core.Units, Sloper.Core.MachineProfiles, Sloper.Core.OutputProfiles, Sloper.Core.Draft,
  Sloper.Core.Tour;

type
  // Which labels the canvas shows: those that help the current step, all, or none
  TLabelMode = (lmContextual, lmAll, lmNone);

const
  LABEL_MODE_NAMES: array[TLabelMode] of string = ('contextual', 'all', 'none');

type

  // Factors scaling everything printed at true size, across and down the
  // page, for a printer that is consistently a little off
  TCalibration = record
    X, Y: double;
  end;

  // A saved set of roles to hide in the drafting app, such as "Seams only"
  TRolePreset = record
    Name: string;
    Hidden: TEdgeRoles;
  end;

  TRolePresetArray = array of TRolePreset;

  // In each unit's own numbers, so 0.125 in stays an eighth of an inch
  TGridSteps = array[TMeasureUnit] of double;

  TRoleDashStyle = (rdsDefault, rdsSolid, rdsDash, rdsDot, rdsDashDot);

  TRoleDisplayStyle = record
    Color: string;
    Dash: TRoleDashStyle;
    Width: double;
  end;

  // Screen overrides. An empty colour and zero width keep the role's defaults.
  TRoleDisplayStyles = array[TEdgeRole] of TRoleDisplayStyle;

  // What the Claude tabs go through: the user's own Anthropic key, or the
  // host they are signed in to. Unset until the user chooses.
  TAssistantThrough = (atUnset, atKey, atHost);

  // What the user sets in Preferences
  TPreferences = record
    // For new patterns and the measurements app. The drafting app's rulers,
    // grid and status bar count in the pattern's own unit
    MeasureUnit: TMeasureUnit;
    // The drafting canvas grid's spacing for each unit, used in a pattern of that unit
    GridSteps: TGridSteps;
    RoleStyles: TRoleDisplayStyles;
    Calibration: TCalibration;
    // How the Garment tab lights its pieces (see Garment view in the design):
    // whether they are shaded, where the light comes from (degrees, 135 is
    // upper left) and how strongly, 0 to 1
    GarmentShading: boolean;
    GarmentLightAngle: double;
    GarmentShadeStrength: double;
    // Whether Claude, in the window or connected to it, may read and change
    // the measurement values (see Privacy in the design)
    AssistantMeasurements: boolean;
    AssistantThrough: TAssistantThrough;
    // The drape app's Blender: its program, '' to find it; the mesh spacing
    // (mm) and the frames it simulates
    BlenderProgram: string;
    DrapeSpacing: double;
    DrapeFrames: integer;
    // The host whose cloud storage the apps sign in to; '' for none
    HostAddress: string;
    // Whether the desktop apps' side panels have these tabs. Signing in to a
    // host shows the Cloud tab, and Preferences keeps it shown until signed out.
    ShowCloudTab, ShowExamplesTab: boolean;
    // Whether the desktop apps keep backups, where ('' for the standard
    // folder), and how many earlier versions of each file
    Backups: boolean;
    BackupFolder: string;
    BackupVersions: integer;
  end;

const
  DASH_STYLE_NAMES: array[TRoleDashStyle] of string = ('default', 'solid', 'dash', 'dot', 'dashDot');
  ASSISTANT_THROUGH_NAMES: array[TAssistantThrough] of string = ('', 'key', 'host');
  // The host filled in for a new user. None until a host offers the desktop
  // apps cloud storage, or Sign in… would lead nowhere (issue #520)
  DEFAULT_HOST_ADDRESS = '';
  DEFAULT_BACKUP_VERSIONS = 5;
  MAX_BACKUP_VERSIONS = 10;
  DEFAULT_NAME_COLUMN_SHARE = 0.45;
  DEFAULT_LABEL_MODE = lmContextual;
  DEFAULT_GRID_STEPS: TGridSteps = (5, 0.5, 0.125);
  // The largest grid spacing, in mm, so a mistyped one can't hide the grid
  MAX_GRID_STEP = 1000;
  // The smallest in each unit, as Preferences offers them, so the grid never
  // has more lines than it can draw
  MIN_GRID_STEPS: TGridSteps = (0.1, 0.01, 0.0001);
  // The thinnest line a role can be set to, in pixels, so its dashes stay
  // drawable; 0 keeps the role's own
  MIN_ROLE_WIDTH = 0.1;
  MAX_ROLE_WIDTH = 8;
  // Calibration factors further off than this are typing mistakes
  MIN_CALIBRATION = 0.5;
  MAX_CALIBRATION = 2;
  DEFAULT_GARMENT_LIGHT_ANGLE = 135;
  DEFAULT_GARMENT_SHADE_STRENGTH = 0.5;
  // The sides of the PDF's test square: 4 in on Letter, 10 cm elsewhere
  METRIC_TEST_SQUARE_SIDE = 100;
  INCH_TEST_SQUARE_SIDE = 101.6;
  // The drape export's mesh spacing in mm, and the frames Blender simulates
  DEFAULT_DRAPE_SPACING = 10;
  MIN_DRAPE_SPACING = 2;
  MAX_DRAPE_SPACING = 100;
  DEFAULT_DRAPE_FRAMES = 120;
  MIN_DRAPE_FRAMES = 1;
  MAX_DRAPE_FRAMES = 10000;
  // The frames the seams are sewn in before gravity comes on: fewer when the
  // drape starts from the last result, as its seams are sewn already
  DEFAULT_SEWING_FRAMES = 40;
  RESTART_SEWING_FRAMES = 10;
  MIN_SEWING_FRAMES = 0;
  // Sewing frames to suit how the drape starts: RESTART_SEWING_FRAMES when it
  // starts from the last result, else DEFAULT_SEWING_FRAMES
  AUTO_SEWING_FRAMES = -1;

type
  TAppSettings = class
  public
    Preferences: TPreferences;
    // The part of the properties panel's row width given to field names, above 0 and below 1
    NameColumnShare: double;
    LabelMode: TLabelMode;
    ShowSidePanel: boolean;
    // The tab open in the design app's side panel, the publish app, the drape
    // app and the measurements app, by key; '' for the first. The apps leave a key they do not know.
    SideTab: string;
    PublishTab: string;
    DrapeTab: string;
    MeasurementsTab: string;
    // Rulers along the top and left of the drafting canvas
    ShowRulers: boolean;
    // Whether the drafting canvas fills pieces with their material
    ShowPieceFills: boolean;
    // The design canvas marks the objects with problems
    ShowProblems: boolean;
    // Dependency arrows also go to what reads an object
    ShowDependents: boolean;
    // The design canvas draws the pattern at every size of its size table
    ShowAllSizes: boolean;
    // The width of the Materials dialog's list, at 96 pixels per inch; 0 for the default
    MaterialDialogSplit: integer;
    // Besides the built-in Standard
    MachineProfiles: TMachineProfileArray;
    // Besides the built-in ones
    OutputProfiles: TOutputProfileArray;
    RolePresets: TRolePresetArray;
    // How far the user went in each bundled tour
    TourProgress: TTourProgressArray;
    // The user closed the canvas's hint offering the first tour
    TourHintClosed: boolean;
    // Show me's speed in per cent, TOUR_SPEED_DEFAULT unless the user moved it
    TourSpeed: integer;
    constructor Create;
    // Whether the Design app offers the first tour on an empty canvas: until
    // the hint is closed or any tour started
    function TourHintWanted: boolean;
    procedure Reset;
    function SaveToText: string;
    // On failure the defaults stand and ErrorMessage says why
    function LoadFromText(const Text: string; out ErrorMessage: string): boolean;
    function SaveToFile(const FileName: string; out ErrorMessage: string): boolean;
    function LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
  end;

function DefaultPreferences: TPreferences;
// The preferences a JSON object's text holds, with the settings file's names,
// checked as the file is: an unknown key is left, and a value out of range or
// text that is not an object keeps the default. For the web apps, whose host
// keeps the user's settings
function PreferencesFromText(const Text: string): TPreferences;
function RoleDisplayColor(Role: TEdgeRole; const Style: TRoleDisplayStyle): string;
function RoleDisplayWidth(Role: TEdgeRole; const Style: TRoleDisplayStyle): double;
function NoCalibration: TCalibration;
function CalibrationIsUsable(const Calibration: TCalibration): boolean;
function GridStepIsUsable(Step: double; AUnit: TMeasureUnit): boolean;
// The factor that makes a test square print at Expected, given that with
// Current it printed at Measured; the square is drawn with the factor, so the
// correction builds on it
function CorrectedCalibration(Current, Expected, Measured: double): double;

// The profiles saved for this user, for the programs that export; none when
// the settings cannot be read, and a layout naming one then says it is missing
function UserMachineProfiles: TMachineProfileArray;
// The same for output profiles
function UserOutputProfiles: TOutputProfileArray;
// Replace the profiles while keeping other settings in the same file.
function SaveProfilesToFile(const FileName: string; const Machines: TMachineProfileArray;
  const Outputs: TOutputProfileArray; out ErrorMessage: string): boolean;
// Takes out a preset by name, ignoring case, and adds this one
procedure PutRolePreset(var Presets: TRolePresetArray; const Preset: TRolePreset);
procedure RemoveRolePreset(var Presets: TRolePresetArray; const AName: string);
// This user's printer calibration, for the programs that print; none when the
// settings cannot be read
function UserCalibration: TCalibration;
// This user's preferences; the defaults when the settings cannot be read
function UserPreferences: TPreferences;
// Reads the settings file again, gives it these preferences and writes it
// back, so what other apps running alongside have saved stays. Fails without
// writing when the file cannot be read, rather than lose what is in it.
function SaveUserPreferences(const Preferences: TPreferences; out ErrorMessage: string): boolean;
function SavePreferencesToFile(const FileName: string; const Preferences: TPreferences; out ErrorMessage: string): boolean;
// The same for signing in, which keeps the host's address at once and shows
// the Cloud tab again
function SaveUserSignedInHost(const Address: string; out ErrorMessage: string): boolean;
function SaveSignedInHostToFile(const FileName, Address: string; out ErrorMessage: string): boolean;
// The same for what the Claude tabs go through
function SaveUserAssistantThrough(Through: TAssistantThrough; out ErrorMessage: string): boolean;
function SaveAssistantThroughToFile(const FileName: string; Through: TAssistantThrough; out ErrorMessage: string): boolean;
// The same for role presets
function SaveUserRolePresets(const Presets: TRolePresetArray; out ErrorMessage: string): boolean;
function SaveRolePresetsToFile(const FileName: string; const Presets: TRolePresetArray; out ErrorMessage: string): boolean;
// The same for the publish app's open tab, the only setting it writes
function SaveUserPublishTab(const Key: string; out ErrorMessage: string): boolean;
function SavePublishTabToFile(const FileName, Key: string; out ErrorMessage: string): boolean;
// The publish app's open tab when it was last closed; '' when unknown
function UserPublishTab: string;
// The drape app's, as the publish app's
function SaveUserDrapeTab(const Key: string; out ErrorMessage: string): boolean;
function UserDrapeTab: string;
// The measurements app's, as the publish app's
function SaveUserMeasurementsTab(const Key: string; out ErrorMessage: string): boolean;
function SaveMeasurementsTabToFile(const FileName, Key: string; out ErrorMessage: string): boolean;
function UserMeasurementsTab: string;
// The progress kept for the bundled tours; none when the settings cannot be read
function UserTourProgress: TTourProgressArray;
// Notes that the tour named is at Step, as SetTourProgress, keeping the
// other settings, as SaveUserPreferences
function SaveUserTourProgress(const Name, Step: string; Finished: boolean; out ErrorMessage: string): boolean;
function SaveTourProgressToFile(const FileName, Name, Step: string; Finished: boolean;
  out ErrorMessage: string): boolean;
// Whether the Design app offers the first tour, as TAppSettings.TourHintWanted;
// not when the settings cannot be read
function UserTourHintWanted: boolean;
// Notes that the user closed the hint, keeping the other settings
function SaveUserTourHintClosed(out ErrorMessage: string): boolean;
function SaveTourHintClosedToFile(const FileName: string; out ErrorMessage: string): boolean;
// Show me's speed kept, as TAppSettings.TourSpeed; the default when the
// settings cannot be read
function UserTourSpeed: integer;
// Notes Show me's speed, keeping the other settings
function SaveUserTourSpeed(Speed: integer; out ErrorMessage: string): boolean;
function SaveTourSpeedToFile(const FileName: string; Speed: integer; out ErrorMessage: string): boolean;

resourcestring
  rsSettingsWrongFormat = 'This is not an OpenSloper settings file';
  rsSettingsNewerVersion = 'This file was made by a newer version of OpenSloper (file version %d)';

implementation

uses
  SysUtils, Math, fpjson, Sloper.Core.JSON, Sloper.Core.AppPaths, Sloper.Core.Geometry;

const
  SETTINGS_FORMAT = 'opensloper-settings';
  SETTINGS_VERSION = 1;

function DefaultPreferences: TPreferences;
begin
  Result.MeasureUnit := muMillimetre;
  Result.GridSteps := DEFAULT_GRID_STEPS;
  Result.RoleStyles := Default(TRoleDisplayStyles);
  Result.Calibration := NoCalibration;
  Result.GarmentShading := True;
  Result.GarmentLightAngle := DEFAULT_GARMENT_LIGHT_ANGLE;
  Result.GarmentShadeStrength := DEFAULT_GARMENT_SHADE_STRENGTH;
  Result.AssistantMeasurements := True;
  Result.AssistantThrough := atUnset;
  Result.BlenderProgram := '';
  Result.DrapeSpacing := DEFAULT_DRAPE_SPACING;
  Result.DrapeFrames := DEFAULT_DRAPE_FRAMES;
  Result.HostAddress := DEFAULT_HOST_ADDRESS;
  Result.ShowCloudTab := True;
  Result.ShowExamplesTab := True;
  Result.Backups := True;
  Result.BackupFolder := '';
  Result.BackupVersions := DEFAULT_BACKUP_VERSIONS;
end;

function RoleDisplayColor(Role: TEdgeRole; const Style: TRoleDisplayStyle): string;
begin
  if Style.Color <> '' then
    Exit(Style.Color);
  case Role of
    erConstruction: Result := '#808691';
    erOutline: Result := '#222428';
    else
      Result := ROLE_COLORS[Role];
  end;
end;

function RoleDisplayWidth(Role: TEdgeRole; const Style: TRoleDisplayStyle): double;
begin
  if Style.Width > 0 then
    Exit(Style.Width);
  case Role of
    erConstruction: Result := 1;
    erOutline: Result := 2;
    else
      Result := 1.5;
  end;
end;

function NoCalibration: TCalibration;
begin
  Result.X := 1;
  Result.Y := 1;
end;

function CalibrationIsUsable(const Calibration: TCalibration): boolean;
begin
  Result := (Calibration.X >= MIN_CALIBRATION) and (Calibration.X <= MAX_CALIBRATION) and (Calibration.Y >= MIN_CALIBRATION) and
    (Calibration.Y <= MAX_CALIBRATION);
end;

function GridStepIsUsable(Step: double; AUnit: TMeasureUnit): boolean;
begin
  Result := (Step >= MIN_GRID_STEPS[AUnit]) and (Step * MILLIMETRES_PER_UNIT[AUnit] <= MAX_GRID_STEP);
end;

function CorrectedCalibration(Current, Expected, Measured: double): double;
begin
  if (Measured <= 0) or (Expected <= 0) then
    Exit(Current);
  Result := Current * Expected / Measured;
end;

constructor TAppSettings.Create;
begin
  inherited Create;
  Reset;
end;

procedure TAppSettings.Reset;
begin
  NameColumnShare := DEFAULT_NAME_COLUMN_SHARE;
  LabelMode := DEFAULT_LABEL_MODE;
  ShowSidePanel := True;
  SideTab := '';
  PublishTab := '';
  DrapeTab := '';
  MeasurementsTab := '';
  ShowRulers := True;
  ShowPieceFills := True;
  ShowProblems := True;
  ShowDependents := False;
  ShowAllSizes := False;
  MaterialDialogSplit := 0;
  Preferences := DefaultPreferences;
  MachineProfiles := nil;
  OutputProfiles := nil;
  RolePresets := nil;
  TourProgress := nil;
  TourHintClosed := False;
  TourSpeed := TOUR_SPEED_DEFAULT;
end;

function TAppSettings.TourHintWanted: boolean;
begin
  Result := not TourHintClosed and (Length(TourProgress) = 0);
end;

function TourProgressToJSON(const List: TTourProgressArray): TJSONArray;
var
  Progress: TTourProgress;
begin
  Result := TJSONArray.Create;
  for Progress in List do
    Result.Add(TJSONObject.Create(['name', Progress.Name, 'step', Progress.Step, 'finished', Progress.Finished]));
end;

// An entry with no name or step is skipped
function TourProgressFromJSON(Data: TJSONData): TTourProgressArray;
var
  Index: integer;
  Obj: TJSONObject;
  Name, Step: string;
  Finished: boolean;
begin
  Result := nil;
  if not Assigned(Data) or (Data.JSONType <> jtArray) then
    Exit;
  for Index := 0 to Data.Count - 1 do
  begin
    if Data.Items[Index].JSONType <> jtObject then
      Continue;
    Obj := TJSONObject(Data.Items[Index]);
    if not GetJSONString(Obj, 'name', Name) or (Name = '') or not GetJSONString(Obj, 'step', Step) or (Step = '') then
      Continue;
    if not GetJSONBoolean(Obj, 'finished', Finished) then
      Finished := False;
    SetTourProgress(Result, Name, Step, Finished);
  end;
end;

function RolePresetsToJSON(const Presets: TRolePresetArray): TJSONArray;
var
  Preset: TRolePreset;
  Item: TJSONObject;
  Hidden: TJSONArray;
  RoleName: string;
begin
  Result := TJSONArray.Create;
  try
    for Preset in Presets do
    begin
      Item := TJSONObject.Create;
      Result.Add(Item);
      Item.Add('name', Preset.Name);
      Hidden := TJSONArray.Create;
      Item.Add('hidden', Hidden);
      for RoleName in RolesToNames(Preset.Hidden) do
        Hidden.Add(RoleName);
    end;
  except
    FreeAndNil(Result);
    raise;
  end;
end;

// A preset with no name is skipped, and unknown roles and Outline are passed over
function RolePresetsFromJSON(Data: TJSONData): TRolePresetArray;
var
  Index, Item: integer;
  Obj: TJSONObject;
  Preset: TRolePreset;
  Hidden: TJSONData;
  Roles: TEdgeRoles;
begin
  Result := nil;
  if not Assigned(Data) or (Data.JSONType <> jtArray) then
    Exit;
  for Index := 0 to Data.Count - 1 do
  begin
    if Data.Items[Index].JSONType <> jtObject then
      Continue;
    Obj := TJSONObject(Data.Items[Index]);
    Preset := Default(TRolePreset);
    if not GetJSONString(Obj, 'name', Preset.Name) or (Trim(Preset.Name) = '') then
      Continue;
    Hidden := Obj.Find('hidden');
    if Assigned(Hidden) and (Hidden.JSONType = jtArray) then
      for Item := 0 to Hidden.Count - 1 do
        if (Hidden.Items[Item].JSONType = jtString) and NamesToRoles([Hidden.Items[Item].AsString], Roles) then
          Preset.Hidden := Preset.Hidden + Roles * HIDEABLE_ROLES;
    Insert(Preset, Result, Length(Result));
  end;
end;

procedure RemoveRolePreset(var Presets: TRolePresetArray; const AName: string);
var
  Index: integer;
begin
  for Index := High(Presets) downto 0 do
    if SameText(Presets[Index].Name, AName) then
      Delete(Presets, Index, 1);
end;

procedure PutRolePreset(var Presets: TRolePresetArray; const Preset: TRolePreset);
begin
  RemoveRolePreset(Presets, Preset.Name);
  Insert(Preset, Presets, Length(Presets));
end;

function GridStepsToJSON(const Steps: TGridSteps): TJSONObject;
var
  AUnit: TMeasureUnit;
begin
  Result := TJSONObject.Create;
  for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
    Result.Add(MEASURE_UNIT_NAMES[AUnit], JSONFloat(Steps[AUnit]));
end;

// A missing or unusable step keeps its default
procedure ReadGridSteps(Obj: TJSONObject; var Steps: TGridSteps);
var
  Item: TJSONData;
  AUnit: TMeasureUnit;
  Step: double;
begin
  Item := Obj.Find('gridSteps');
  if not Assigned(Item) or (Item.JSONType <> jtObject) then
    Exit;
  for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
    if GetJSONNumber(TJSONObject(Item), MEASURE_UNIT_NAMES[AUnit], Step) and GridStepIsUsable(Step, AUnit) then
      Steps[AUnit] := Step;
end;

// Both factors or neither, so a half-read pair can't skew one direction
procedure ReadCalibration(Obj: TJSONObject; var Calibration: TCalibration);
var
  Loaded: TCalibration;
begin
  if GetJSONNumber(Obj, 'calibrationX', Loaded.X) and GetJSONNumber(Obj, 'calibrationY', Loaded.Y) and CalibrationIsUsable(Loaded) then
    Calibration := Loaded;
end;

function RoleStylesToJSON(const Styles: TRoleDisplayStyles): TJSONObject;
var
  Role: TEdgeRole;
  Style: TRoleDisplayStyle;
  Item: TJSONObject;
begin
  Result := TJSONObject.Create;
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
  begin
    Style := Styles[Role];
    if (Style.Color = '') and (Style.Dash = rdsDefault) and (Style.Width = 0) then
      Continue;
    Item := TJSONObject.Create;
    Result.Add(EDGE_ROLE_NAMES[Role], Item);
    if Style.Color <> '' then
      Item.Add('color', Style.Color);
    if Style.Dash <> rdsDefault then
      Item.Add('dash', DASH_STYLE_NAMES[Style.Dash]);
    if Style.Width > 0 then
      Item.Add('width', JSONFloat(Style.Width));
  end;
end;

function RoleStylesFromJSON(Data: TJSONData): TRoleDisplayStyles;
var
  Role: TEdgeRole;
  Dash: TRoleDashStyle;
  Item: TJSONData;
  Value: string;
  Width: double;
begin
  Result := Default(TRoleDisplayStyles);
  if not (Data is TJSONObject) then
    Exit;
  for Role := Low(TEdgeRole) to High(TEdgeRole) do
  begin
    Item := TJSONObject(Data).Find(EDGE_ROLE_NAMES[Role]);
    if not (Item is TJSONObject) then
      Continue;
    if GetJSONString(TJSONObject(Item), 'color', Value) and IsHexColor(Value) then
      Result[Role].Color := Value;
    if GetJSONString(TJSONObject(Item), 'dash', Value) then
      for Dash := Low(TRoleDashStyle) to High(TRoleDashStyle) do
        if Value = DASH_STYLE_NAMES[Dash] then
          Result[Role].Dash := Dash;
    if GetJSONNumber(TJSONObject(Item), 'width', Width) and (Width >= MIN_ROLE_WIDTH) and (Width <= MAX_ROLE_WIDTH) then
      Result[Role].Width := Width;
  end;
end;

// The preferences Obj holds over those given: an unknown key is left, and a
// value out of range keeps what was given
procedure ReadPreferences(Obj: TJSONObject; var Preferences: TPreferences);
var
  TextValue: string;
  Number: double;
  Whole: integer;
  Through: TAssistantThrough;
  AUnit: TMeasureUnit;
  Flag: boolean;
begin
  if GetJSONString(Obj, 'measureUnit', TextValue) then
    for AUnit := Low(TMeasureUnit) to High(TMeasureUnit) do
      if TextValue = MEASURE_UNIT_NAMES[AUnit] then
        Preferences.MeasureUnit := AUnit;
  ReadGridSteps(Obj, Preferences.GridSteps);
  Preferences.RoleStyles := RoleStylesFromJSON(Obj.Find('roleStyles'));
  ReadCalibration(Obj, Preferences.Calibration);
  if GetJSONBoolean(Obj, 'garmentShading', Flag) then
    Preferences.GarmentShading := Flag;
  if GetJSONNumber(Obj, 'garmentLightAngle', Number) then
    Preferences.GarmentLightAngle := NormalizeAngle(Number);
  if GetJSONNumber(Obj, 'garmentShadeStrength', Number) and (Number >= 0) and (Number <= 1) then
    Preferences.GarmentShadeStrength := Number;
  if GetJSONBoolean(Obj, 'assistantMeasurements', Flag) then
    Preferences.AssistantMeasurements := Flag;
  if GetJSONString(Obj, 'assistantThrough', TextValue) then
    for Through := atKey to atHost do
      if TextValue = ASSISTANT_THROUGH_NAMES[Through] then
        Preferences.AssistantThrough := Through;
  if GetJSONString(Obj, 'blenderProgram', TextValue) then
    Preferences.BlenderProgram := TextValue;
  if GetJSONNumber(Obj, 'drapeSpacing', Number) and (Number >= MIN_DRAPE_SPACING) and (Number <= MAX_DRAPE_SPACING) then
    Preferences.DrapeSpacing := Number;
  if GetJSONInteger(Obj, 'drapeFrames', Whole) and (Whole >= MIN_DRAPE_FRAMES) and (Whole <= MAX_DRAPE_FRAMES) then
    Preferences.DrapeFrames := Whole;
  if GetJSONString(Obj, 'hostAddress', TextValue) then
    Preferences.HostAddress := Trim(TextValue);
  if GetJSONBoolean(Obj, 'showCloudTab', Flag) then
    Preferences.ShowCloudTab := Flag;
  if GetJSONBoolean(Obj, 'showExamplesTab', Flag) then
    Preferences.ShowExamplesTab := Flag;
  if GetJSONBoolean(Obj, 'backups', Flag) then
    Preferences.Backups := Flag;
  if GetJSONString(Obj, 'backupFolder', TextValue) then
    Preferences.BackupFolder := TextValue;
  if GetJSONInteger(Obj, 'backupVersions', Whole) and (Whole >= 0) and (Whole <= MAX_BACKUP_VERSIONS) then
    Preferences.BackupVersions := Whole;
end;

function PreferencesFromText(const Text: string): TPreferences;
var
  Obj: TJSONObject;
  Reason: string;
begin
  Result := DefaultPreferences;
  if not ParseJSONObject(Text, Obj, Reason) then
    Exit;
  try
    ReadPreferences(Obj, Result);
  finally
    FreeAndNil(Obj);
  end;
end;

function TAppSettings.SaveToText: string;
var
  Obj, Styles: TJSONObject;
begin
  Obj := TJSONObject.Create;
  try
    Obj.Add('format', SETTINGS_FORMAT);
    Obj.Add('version', SETTINGS_VERSION);
    Obj.Add('nameColumnShare', JSONFloat(NameColumnShare));
    Obj.Add('labelMode', LABEL_MODE_NAMES[LabelMode]);
    Obj.Add('showSidePanel', ShowSidePanel);
    if SideTab <> '' then
      Obj.Add('sideTab', SideTab);
    if PublishTab <> '' then
      Obj.Add('publishTab', PublishTab);
    if DrapeTab <> '' then
      Obj.Add('drapeTab', DrapeTab);
    if MeasurementsTab <> '' then
      Obj.Add('measurementsTab', MeasurementsTab);
    Obj.Add('showRulers', ShowRulers);
    Obj.Add('showPieceFills', ShowPieceFills);
    Obj.Add('showProblems', ShowProblems);
    Obj.Add('showDependents', ShowDependents);
    Obj.Add('showAllSizes', ShowAllSizes);
    if TourHintClosed then
      Obj.Add('tourHintClosed', True);
    if TourSpeed <> TOUR_SPEED_DEFAULT then
      Obj.Add('tourSpeed', TourSpeed);
    if MaterialDialogSplit > 0 then
      Obj.Add('materialDialogSplit', MaterialDialogSplit);
    Obj.Add('measureUnit', MEASURE_UNIT_NAMES[Preferences.MeasureUnit]);
    Obj.Add('gridSteps', GridStepsToJSON(Preferences.GridSteps));
    Styles := RoleStylesToJSON(Preferences.RoleStyles);
    if Styles.Count > 0 then
      Obj.Add('roleStyles', Styles)
    else
      FreeAndNil(Styles);
    Obj.Add('calibrationX', JSONFloat(Preferences.Calibration.X));
    Obj.Add('calibrationY', JSONFloat(Preferences.Calibration.Y));
    Obj.Add('garmentShading', Preferences.GarmentShading);
    Obj.Add('garmentLightAngle', JSONFloat(Preferences.GarmentLightAngle));
    Obj.Add('garmentShadeStrength', JSONFloat(Preferences.GarmentShadeStrength));
    Obj.Add('assistantMeasurements', Preferences.AssistantMeasurements);
    if Preferences.AssistantThrough <> atUnset then
      Obj.Add('assistantThrough', ASSISTANT_THROUGH_NAMES[Preferences.AssistantThrough]);
    if Preferences.BlenderProgram <> '' then
      Obj.Add('blenderProgram', Preferences.BlenderProgram);
    Obj.Add('drapeSpacing', JSONFloat(Preferences.DrapeSpacing));
    Obj.Add('drapeFrames', Preferences.DrapeFrames);
    // Also when emptied, once there is a default to empty
    if Preferences.HostAddress <> DEFAULT_HOST_ADDRESS then
      Obj.Add('hostAddress', Preferences.HostAddress);
    Obj.Add('showCloudTab', Preferences.ShowCloudTab);
    Obj.Add('showExamplesTab', Preferences.ShowExamplesTab);
    Obj.Add('backups', Preferences.Backups);
    if Preferences.BackupFolder <> '' then
      Obj.Add('backupFolder', Preferences.BackupFolder);
    Obj.Add('backupVersions', Preferences.BackupVersions);
    if Length(MachineProfiles) > 0 then
      Obj.Add('machineProfiles', MachineProfilesToJSON(MachineProfiles));
    if Length(OutputProfiles) > 0 then
      Obj.Add('outputProfiles', OutputProfilesToJSON(OutputProfiles));
    if Length(RolePresets) > 0 then
      Obj.Add('rolePresets', RolePresetsToJSON(RolePresets));
    if Length(TourProgress) > 0 then
      Obj.Add('tours', TourProgressToJSON(TourProgress));
    Result := JSONToText(Obj);
  finally
    FreeAndNil(Obj);
  end;
end;

function TAppSettings.LoadFromText(const Text: string; out ErrorMessage: string): boolean;
var
  Obj: TJSONObject;
  TextValue: string;
  Version: integer;
  Share: double;
  Split: integer;
  Mode: TLabelMode;
  Shown: boolean;
begin
  Reset;
  if not ParseJSONObject(Text, Obj, ErrorMessage) then
    Exit(False);
  try
    if not GetJSONString(Obj, 'format', TextValue) or (TextValue <> SETTINGS_FORMAT) or not GetJSONInteger(Obj, 'version', Version) then
    begin
      ErrorMessage := rsSettingsWrongFormat;
      Exit(False);
    end;
    if Version > SETTINGS_VERSION then
    begin
      ErrorMessage := Format(rsSettingsNewerVersion, [Version]);
      Exit(False);
    end;
    if GetJSONNumber(Obj, 'nameColumnShare', Share) and (Share > 0) and (Share < 1) then
      NameColumnShare := Share;
    if GetJSONString(Obj, 'labelMode', TextValue) then
      for Mode := Low(TLabelMode) to High(TLabelMode) do
        if TextValue = LABEL_MODE_NAMES[Mode] then
          LabelMode := Mode;
    if GetJSONBoolean(Obj, 'showSidePanel', Shown) then
      ShowSidePanel := Shown;
    if GetJSONString(Obj, 'sideTab', TextValue) then
      SideTab := TextValue;
    if GetJSONString(Obj, 'publishTab', TextValue) then
      PublishTab := TextValue;
    if GetJSONString(Obj, 'drapeTab', TextValue) then
      DrapeTab := TextValue;
    if GetJSONString(Obj, 'measurementsTab', TextValue) then
      MeasurementsTab := TextValue;
    if GetJSONBoolean(Obj, 'showRulers', Shown) then
      ShowRulers := Shown;
    if GetJSONBoolean(Obj, 'showPieceFills', Shown) then
      ShowPieceFills := Shown;
    if GetJSONBoolean(Obj, 'showProblems', Shown) then
      ShowProblems := Shown;
    if GetJSONBoolean(Obj, 'tourHintClosed', Shown) then
      TourHintClosed := Shown;
    if GetJSONInteger(Obj, 'tourSpeed', Split) then
      TourSpeed := Max(TOUR_SPEED_MIN, Min(Split, TOUR_SPEED_MAX));
    if GetJSONBoolean(Obj, 'showDependents', Shown) then
      ShowDependents := Shown;
    if GetJSONBoolean(Obj, 'showAllSizes', Shown) then
      ShowAllSizes := Shown;
    if GetJSONInteger(Obj, 'materialDialogSplit', Split) and (Split > 0) then
      MaterialDialogSplit := Split;
    ReadPreferences(Obj, Preferences);
    MachineProfiles := MachineProfilesFromJSON(Obj.Find('machineProfiles'));
    OutputProfiles := OutputProfilesFromJSON(Obj.Find('outputProfiles'));
    RolePresets := RolePresetsFromJSON(Obj.Find('rolePresets'));
    TourProgress := TourProgressFromJSON(Obj.Find('tours'));
    Result := True;
  finally
    FreeAndNil(Obj);
  end;
end;

function TAppSettings.SaveToFile(const FileName: string; out ErrorMessage: string): boolean;
begin
  Result := WriteTextFileAtomic(FileName, SaveToText, ErrorMessage);
end;

function TAppSettings.LoadFromFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Text: string;
begin
  Reset;
  ErrorMessage := '';
  if not FileExists(FileName) then
    Exit(True);
  if not ReadTextFile(FileName, Text, ErrorMessage) then
    Exit(False);
  Result := LoadFromText(Text, ErrorMessage);
end;

function UserMachineProfiles: TMachineProfileArray;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.MachineProfiles;
  finally
    FreeAndNil(Settings);
  end;
end;

function UserOutputProfiles: TOutputProfileArray;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.OutputProfiles;
  finally
    FreeAndNil(Settings);
  end;
end;

function UserPreferences: TPreferences;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.Preferences;
  finally
    FreeAndNil(Settings);
  end;
end;

function UserCalibration: TCalibration;
begin
  Result := UserPreferences.Calibration;
end;

function SaveUserPreferences(const Preferences: TPreferences; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SavePreferencesToFile(TAppPaths.SettingsFile, Preferences, ErrorMessage);
end;

function SaveUserSignedInHost(const Address: string; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveSignedInHostToFile(TAppPaths.SettingsFile, Address, ErrorMessage);
end;

function SaveSignedInHostToFile(const FileName, Address: string; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.Preferences.HostAddress := Address;
    Settings.Preferences.ShowCloudTab := True;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserAssistantThrough(Through: TAssistantThrough; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveAssistantThroughToFile(TAppPaths.SettingsFile, Through, ErrorMessage);
end;

function SaveAssistantThroughToFile(const FileName: string; Through: TAssistantThrough; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.Preferences.AssistantThrough := Through;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function SavePreferencesToFile(const FileName: string; const Preferences: TPreferences; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.Preferences := Preferences;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveProfilesToFile(const FileName: string; const Machines: TMachineProfileArray;
  const Outputs: TOutputProfileArray; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.MachineProfiles := Machines;
    Settings.OutputProfiles := Outputs;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserPublishTab(const Key: string; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SavePublishTabToFile(TAppPaths.SettingsFile, Key, ErrorMessage);
end;

function SavePublishTabToFile(const FileName, Key: string; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.PublishTab := Key;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function UserPublishTab: string;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.PublishTab;
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserDrapeTab(const Key: string; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(TAppPaths.SettingsFile, ErrorMessage) then
      Exit(False);
    Settings.DrapeTab := Key;
    Result := Settings.SaveToFile(TAppPaths.SettingsFile, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function UserDrapeTab: string;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.DrapeTab;
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserMeasurementsTab(const Key: string; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveMeasurementsTabToFile(TAppPaths.SettingsFile, Key, ErrorMessage);
end;

function SaveMeasurementsTabToFile(const FileName, Key: string; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.MeasurementsTab := Key;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function UserMeasurementsTab: string;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.MeasurementsTab;
  finally
    FreeAndNil(Settings);
  end;
end;

function UserTourProgress: TTourProgressArray;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    Settings.LoadFromFile(TAppPaths.SettingsFile, Reason);
    Result := Settings.TourProgress;
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserTourProgress(const Name, Step: string; Finished: boolean; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveTourProgressToFile(TAppPaths.SettingsFile, Name, Step, Finished, ErrorMessage);
end;

function SaveTourProgressToFile(const FileName, Name, Step: string; Finished: boolean;
  out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    SetTourProgress(Settings.TourProgress, Name, Step, Finished);
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function UserTourHintWanted: boolean;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    // A missing file is a first run, which LoadFromFile counts as read
    Result := Settings.LoadFromFile(TAppPaths.SettingsFile, Reason) and Settings.TourHintWanted;
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserTourHintClosed(out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveTourHintClosedToFile(TAppPaths.SettingsFile, ErrorMessage);
end;

function SaveTourHintClosedToFile(const FileName: string; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.TourHintClosed := True;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function UserTourSpeed: integer;
var
  Settings: TAppSettings;
  Reason: string;
begin
  Settings := TAppSettings.Create;
  try
    if Settings.LoadFromFile(TAppPaths.SettingsFile, Reason) then
      Result := Settings.TourSpeed
    else
      Result := TOUR_SPEED_DEFAULT;
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserTourSpeed(Speed: integer; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveTourSpeedToFile(TAppPaths.SettingsFile, Speed, ErrorMessage);
end;

function SaveTourSpeedToFile(const FileName: string; Speed: integer; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.TourSpeed := Max(TOUR_SPEED_MIN, Min(Speed, TOUR_SPEED_MAX));
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

function SaveUserRolePresets(const Presets: TRolePresetArray; out ErrorMessage: string): boolean;
begin
  TAppPaths.ForceDir(TAppPaths.ConfigDir);
  Result := SaveRolePresetsToFile(TAppPaths.SettingsFile, Presets, ErrorMessage);
end;

function SaveRolePresetsToFile(const FileName: string; const Presets: TRolePresetArray; out ErrorMessage: string): boolean;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    if not Settings.LoadFromFile(FileName, ErrorMessage) then
      Exit(False);
    Settings.RolePresets := Presets;
    Result := Settings.SaveToFile(FileName, ErrorMessage);
  finally
    FreeAndNil(Settings);
  end;
end;

end.
