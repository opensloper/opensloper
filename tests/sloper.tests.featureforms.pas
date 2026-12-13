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

// The Features tab's forms and Apply (Sloper.Editor.FeatureForms), called
// directly on a square piece: what each form asks for as the selection
// changes, and Apply adding each feature as one undo step.
unit Sloper.Tests.FeatureForms;

{$mode ObjFPC}{$H+}

interface

uses
  fpcunit, testregistry, Sloper.Tests.TestCase, Sloper.Document.PatternDocument, Sloper.Editor.FeatureForms;

type
  TTestFeatureForms = class(TOSTestCase)
  private
    FDocument: TPatternDocument;
    // The square's corners, clockwise from the top left, and its edges: Top
    // from A to B, Right, Bottom and Left
    FA, FB, FC, FD, FTop, FRight, FBottom, FLeft: string;
    function Selection(const Keys: array of string): TFeatureSelection;
    function Form(Kind: TFeatureKind; const Keys: array of string; const Values: TFeatureValues): TFeatureForm;
    function FieldOf(const AForm: TFeatureForm; const Id: string): TFeatureField;
    // Applies the feature with its starting values, as the tab does, and
    // checks that it is one undo step that Undo takes away whole
    procedure AssertApplies(Kind: TFeatureKind; const Keys: array of string; const Done, UndoName: string;
      const Values: TFeatureValues = nil);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestKindsByName;
    // One edge and one point at most, or only edges
    procedure TestSelectionOf;
    procedure TestDartForm;
    procedure TestDartToAPoint;
    procedure TestFacingMaterialFollowsInterfacing;
    procedure TestButtonsForm;
    procedure TestApplyZip;
    procedure TestApplyDart;
    procedure TestApplyFacing;
    procedure TestApplyButtons;
    procedure TestApplyNeedsASelection;
    procedure TestApplyWaitsForAnOpenChange;
  end;

implementation

uses
  SysUtils, Sloper.Core.Geometry, Sloper.Core.Draft, Sloper.Core.Pattern, Sloper.Core.Piece, Sloper.Core.PieceDetect;

const
  SIDE = '300';

procedure TTestFeatureForms.SetUp;
var
  Pattern: TPattern;
  Path: TPiecePath;
  Reason: string;
begin
  FDocument := TPatternDocument.Create;
  Pattern := FDocument.Pattern;
  FA := Pattern.AddFreePoint('A', '0', '0').Key;
  FB := Pattern.AddFreePoint('B', SIDE, '0').Key;
  FC := Pattern.AddFreePoint('C', SIDE, SIDE).Key;
  FD := Pattern.AddFreePoint('D', '0', SIDE).Key;
  FTop := Pattern.AddLine(FA, FB, erOutline).Key;
  FRight := Pattern.AddLine(FB, FC, erOutline).Key;
  FBottom := Pattern.AddLine(FC, FD, erOutline).Key;
  FLeft := Pattern.AddLine(FD, FA, erOutline).Key;
  Pattern.Evaluate;
  AssertTrue(Reason, DetectPiecePath(Pattern, Vec2(150, 150), Path, Reason));
  AssertNotNull(Pattern.LastError, Pattern.AddPiece('Square', Path, '10'));
  Pattern.Evaluate;
end;

procedure TTestFeatureForms.TearDown;
begin
  FreeAndNil(FDocument);
end;

function TTestFeatureForms.Selection(const Keys: array of string): TFeatureSelection;
begin
  Result := FeatureSelectionOf(FDocument.Pattern, Keys);
end;

function TTestFeatureForms.Form(Kind: TFeatureKind; const Keys: array of string; const Values: TFeatureValues): TFeatureForm;
begin
  Result := FeatureForm(FDocument.Pattern, Kind, Selection(Keys), Values);
end;

function TTestFeatureForms.FieldOf(const AForm: TFeatureForm; const Id: string): TFeatureField;
var
  Field: TFeatureField;
begin
  for Field in AForm.Fields do
    if Field.Id = Id then
      Exit(Field);
  Fail('No field ' + Id);
  Result := Default(TFeatureField);
end;

procedure TTestFeatureForms.AssertApplies(Kind: TFeatureKind; const Keys: array of string; const Done, UndoName: string;
  const Values: TFeatureValues);
var
  Message: string;
  Before: integer;
begin
  Before := FDocument.Pattern.ObjectCount;
  AssertTrue(Message, ApplyFeature(FDocument, Kind, Selection(Keys), FeatureStartingValues(FDocument.Pattern, Kind, Values),
    Message));
  AssertEquals('says so', Done, Message);
  AssertTrue('objects added', FDocument.Pattern.ObjectCount > Before);
  AssertEquals('one step', UndoName, FDocument.UndoDescription);
  FDocument.Undo;
  AssertEquals('taken off whole', Before, FDocument.Pattern.ObjectCount);
end;

procedure TTestFeatureForms.TestKindsByName;
var
  Kind, Found: TFeatureKind;
begin
  for Kind in TFeatureKind do
  begin
    AssertTrue(FEATURE_NAMES[Kind], FeatureKindOf(FEATURE_NAMES[Kind], Found));
    AssertTrue('the same', Kind = Found);
    AssertTrue('a caption', FeatureCaption(Kind) <> '');
  end;
  AssertFalse('no such feature', FeatureKindOf('pocket', Found));
end;

procedure TTestFeatureForms.TestSelectionOf;
var
  Selected: TFeatureSelection;
begin
  Selected := Selection([FTop]);
  AssertEquals('the edge', FTop, Selected.EdgeKey);
  AssertEquals('as the only edge', 1, Length(Selected.EdgeKeys));
  Selected := Selection([FTop, FC]);
  AssertEquals('an edge', FTop, Selected.EdgeKey);
  AssertEquals('and a point', FC, Selected.PointKey);
  AssertEquals('not only edges', 0, Length(Selected.EdgeKeys));
  Selected := Selection([FTop, FBottom]);
  AssertEquals('not one edge', '', Selected.EdgeKey);
  AssertEquals('but edges', 2, Length(Selected.EdgeKeys));
  Selected := Selection([FA, FC]);
  AssertEquals('two points are neither', '', Selected.PointKey);
  AssertEquals('no edges', 0, Length(Selected.EdgeKeys));
end;

procedure TTestFeatureForms.TestDartForm;
var
  Dart: TFeatureForm;
begin
  Dart := Form(fkDart, [], nil);
  AssertFalse('nothing to go into', Dart.CanApply);
  AssertEquals('what to select', rsFeaturesDartChoose, Dart.Header);
  AssertFalse('no ends', FieldOf(Dart, FEATURE_FIELD_FROM).Enabled);
  Dart := Form(fkDart, [FTop], nil);
  AssertTrue('an edge', Dart.CanApply);
  AssertEquals('into it', Format(rsFeaturesDartIn, ['Line_A_B']), Dart.Header);
  AssertEquals('from either end', 2, Length(FieldOf(Dart, FEATURE_FIELD_FROM).Choices));
  AssertTrue('a depth', FieldOf(Dart, FEATURE_FIELD_DEPTH).Enabled);
end;

// The point selected with the edge is the dart's apex, so it has no depth
procedure TTestFeatureForms.TestDartToAPoint;
var
  Dart: TFeatureForm;
  Field: TFeatureField;
begin
  Dart := Form(fkDart, [FTop, FC], nil);
  AssertTrue(Dart.CanApply);
  Field := FieldOf(Dart, FEATURE_FIELD_DEPTH);
  AssertEquals(Format(rsFeaturesDartToPoint, ['C']), Field.Caption);
  AssertFalse('no depth to type', Field.Enabled);
end;

procedure TTestFeatureForms.TestFacingMaterialFollowsInterfacing;
var
  Facing: TFeatureForm;
  Values: TFeatureValues;
begin
  Values := FeatureStartingValues(FDocument.Pattern, fkFacing, nil);
  Facing := Form(fkFacing, [], Values);
  AssertFalse('nothing to face', Facing.CanApply);
  AssertEquals(rsFeaturesFacingChoose, Facing.Header);
  AssertFalse('no interfacing to start with', FieldOf(Facing, FEATURE_FIELD_MATERIAL).Enabled);
  SetFeatureValue(Values, FEATURE_FIELD_INTERFACING, FEATURE_CHECKED);
  Facing := Form(fkFacing, [FTop, FRight], Values);
  AssertEquals('both edges', Format(rsFeaturesAlong, ['Line_A_B, Line_B_C']), Facing.Header);
  AssertTrue('its material', FieldOf(Facing, FEATURE_FIELD_MATERIAL).Enabled);
  AssertEquals('the pattern''s materials', FDocument.Pattern.MaterialCount,
    Length(FieldOf(Facing, FEATURE_FIELD_MATERIAL).Choices));
end;

procedure TTestFeatureForms.TestButtonsForm;
var
  Buttons: TFeatureForm;
  Values: TFeatureValues;
begin
  Buttons := Form(fkButtons, [], nil);
  AssertFalse(Buttons.CanApply);
  AssertEquals(rsFeaturesButtonsChoose, Buttons.Header);
  AssertEquals('ends not named yet', Format(rsFeaturesButtonFirst, [rsFeaturesButtonStart, 'mm']),
    FieldOf(Buttons, FEATURE_FIELD_FIRST).Caption);
  Buttons := Form(fkButtons, [FLeft], nil);
  AssertEquals('holes only', Format(rsFeaturesButtonsHoles, ['Line_D_A']), Buttons.Header);
  AssertEquals('from its start', Format(rsFeaturesButtonFirst, ['D', 'mm']), FieldOf(Buttons, FEATURE_FIELD_FIRST).Caption);
  AssertEquals('to its end', Format(rsFeaturesButtonLast, ['A', 'mm']), FieldOf(Buttons, FEATURE_FIELD_LAST).Caption);
  Buttons := Form(fkButtons, [FLeft, FRight], nil);
  AssertEquals('holes and buttons', Format(rsFeaturesButtonsBoth, ['Line_D_A', 'Line_B_C']), Buttons.Header);
  AssertFalse('three edges are too many', Form(fkButtons, [FLeft, FRight, FTop], nil).CanApply);
  AssertFalse('no extension to start with', FieldOf(Buttons, FEATURE_FIELD_EXTENSION_WIDTH).Enabled);
  SetFeatureValue(Values, FEATURE_FIELD_EXTENSION, FEATURE_CHECKED);
  AssertTrue('its width', FieldOf(Form(fkButtons, [FLeft], Values), FEATURE_FIELD_EXTENSION_WIDTH).Enabled);
end;

procedure TTestFeatureForms.TestApplyZip;
begin
  AssertApplies(fkZip, [FLeft], Format(rsFeaturesZipDone, ['Line_D_A']), rsFeaturesUndoZip);
end;

procedure TTestFeatureForms.TestApplyDart;
begin
  AssertApplies(fkDart, [FTop], Format(rsFeaturesDartDone, ['Square']), rsFeaturesUndoDart);
end;

procedure TTestFeatureForms.TestApplyFacing;
var
  Values: TFeatureValues;
  Count: integer;
  Message: string;
begin
  AssertApplies(fkFacing, [FTop], Format(rsFeaturesFacingDone, ['Line_A_B']), rsFeaturesUndoFacing);
  // With an interfacing of a material the pattern does not have yet
  Count := FDocument.Pattern.MaterialCount;
  Values := FeatureStartingValues(FDocument.Pattern, fkFacing, nil);
  SetFeatureValue(Values, FEATURE_FIELD_INTERFACING, FEATURE_CHECKED);
  SetFeatureValue(Values, FEATURE_FIELD_MATERIAL, 'Fusible');
  AssertTrue(Message, ApplyFeature(FDocument, fkFacing, Selection([FTop]), Values, Message));
  AssertEquals('its material added', Count + 1, FDocument.Pattern.MaterialCount);
end;

procedure TTestFeatureForms.TestApplyButtons;
begin
  AssertApplies(fkButtons, [FLeft], Format(rsFeaturesButtonsDone, ['Line_D_A']), rsFeaturesUndoButtons);
end;

procedure TTestFeatureForms.TestApplyNeedsASelection;
var
  Message: string;
begin
  AssertFalse(ApplyFeature(FDocument, fkButtons, Selection([]), nil, Message));
  AssertEquals('says what to select', rsFeaturesButtonsChoose, Message);
  AssertFalse('no step', FDocument.CanUndo);
end;

procedure TTestFeatureForms.TestApplyWaitsForAnOpenChange;
var
  Message: string;
begin
  FDocument.BeginChange('Drag');
  try
    AssertFalse(ApplyFeature(FDocument, fkHem, Selection([FBottom]), FeatureStartingValues(FDocument.Pattern, fkHem, nil),
      Message));
    AssertEquals(rsFeaturesBusy, Message);
  finally
    FDocument.CancelChange;
  end;
  AssertFalse('no step', FDocument.CanUndo);
end;

initialization
  RegisterTest(TTestFeatureForms);
end.
