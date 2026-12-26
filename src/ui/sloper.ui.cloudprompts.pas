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

// What the apps ask and say about cloud storage (issue #521): waiting for it,
// a save that was not done, and a pattern's measurement file.
unit Sloper.UI.CloudPrompts;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Sloper.Editor.KeepTogether, Sloper.Net.Host, Sloper.UI.DocumentCloud;

type
  // What to do after a save that was not done
  TSaveFailedChoice = (fcNothing, fcOpenThere, fcMerge, fcSignIn, fcTryAgain, fcSaveAsCloud, fcSaveAsHere);

// Waits until Cloud has nothing more to do than list, with a Stop button.
// Text says what it is doing.
procedure WaitForCloud(AOwner: TComponent; Cloud: TDocumentCloud; const Text: string);
// Why FileName was not saved, and what the user will do about it. CanMerge: a
// change made elsewhere can be taken in, so that is offered.
function AskSaveFailed(const FileName, Reason: string; Answer: THostAnswer; CanMerge: boolean): TSaveFailedChoice;
// The same for a drape's fit view: to try again or sign in, to save it on this
// computer, or nothing
function AskFitViewFailed(const FileName, Reason: string; Answer: THostAnswer): TSaveFailedChoice;
function AskReplaceFile(const FileName: string): boolean;
function AskCloudQuestion(Question: TCloudQuestion; const FileName: string): boolean;
// About the files a layout or a drape uses. Here: it is saved on this computer.
function AskLayoutQuestion(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;
function AskDrapeQuestion(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;

resourcestring
  rsCloudStop = 'Stop';
  rsCloudFailedSignIn = 'Sign in...';
  rsCloudFailedSaveCloud = 'Save as in the cloud...';
  rsCloudFailedSaveHere = 'Save on this computer...';
  rsCloudFailedClose = 'Close';
  rsCloudMerge = 'Merge';
  rsCloudMergeOffer = '%s was not saved: it was changed in cloud storage since it was opened. Merge that change with yours ' +
    'and save, or save yours as another file.';
  rsCloudCopySetHere = 'The pattern''s measurement file %s is in cloud storage. Save a copy beside the pattern on this computer?' +
    ' Without it the pattern is not saved here.';
  rsCloudCopySourcesHere = 'The layout uses %s from cloud storage. Save copies beside the layout on this computer? Without ' +
    'them the layout is not saved here.';
  rsCloudSaveDrapeSources = 'In cloud storage the drape needs %s in its own folder. Save copies there?';
  rsCloudUseOtherDrapeSource = 'The drape''s folder already has a different %s. Use that one for the drape?';
  rsCloudSaveDrapeSourceAs = 'Save the drape''s %s beside it as %s instead?';
  rsCloudCopyDrapeSourcesHere = 'The drape uses %s from cloud storage. Save copies beside the drape on this computer? Without ' +
    'them the drape is not saved here.';
  rsCloudFailedReason = '%s was not saved: %s';

implementation

uses
  Controls, StdCtrls, ExtCtrls, Forms, Dialogs, Sloper.Editor.Captions, Sloper.UI.CloudBrowser, Sloper.UI.Spacing;

const
  // Not shown for what is done sooner, so a dialog does not flash up; ms
  WAIT_QUIETLY_MS = 400;
  WAIT_CHECK_MS = 50;
  WAIT_WIDTH96 = 360;
  mrOpenThere = 101;
  mrSignIn = 102;
  mrSaveCloud = 103;
  mrSaveHere = 104;
  mrMerge = 105;

type
  TWaitDialog = class(TForm)
  private
    FCloud: TDocumentCloud;
    procedure Check(Sender: TObject);
    procedure StopClick(Sender: TObject);
    procedure MayClose(Sender: TObject; var CanClose: boolean);
  public
    constructor CreateFor(AOwner: TComponent; ACloud: TDocumentCloud; const What: string);
  end;

constructor TWaitDialog.CreateFor(AOwner: TComponent; ACloud: TDocumentCloud; const What: string);
var
  Message: TLabel;
  Buttons: TButtonRow;
  StopButton: TButton;
  Timer: TTimer;
begin
  inherited CreateNew(AOwner);
  FCloud := ACloud;
  Caption := rsCloudStorage;
  BorderStyle := bsDialog;
  Position := poOwnerFormCenter;
  Width := Scale96ToFont(WAIT_WIDTH96);
  AutoSize := True;
  Constraints.MinWidth := Width;
  SpaceChildren(Self);
  Message := TLabel.Create(Self);
  Message.Parent := Self;
  Message.Align := alTop;
  Message.WordWrap := True;
  Message.ShowAccelChar := False;
  Message.Caption := What;
  Buttons := TButtonRow.Create(Self);
  Buttons.Parent := Self;
  Buttons.Align := alBottom;
  StopButton := TButton.Create(Self);
  StopButton.Parent := Buttons;
  StopButton.AutoSize := True;
  StopButton.Caption := rsCloudStop;
  StopButton.Cancel := True;
  StopButton.OnClick := @StopClick;
  OnCloseQuery := @MayClose;
  Timer := TTimer.Create(Self);
  Timer.Interval := WAIT_CHECK_MS;
  Timer.OnTimer := @Check;
end;

procedure TWaitDialog.Check(Sender: TObject);
begin
  if FCloud.Work = cwNone then
    ModalResult := mrOk;
end;

procedure TWaitDialog.StopClick(Sender: TObject);
begin
  FCloud.Stop;
end;

procedure TWaitDialog.MayClose(Sender: TObject; var CanClose: boolean);
begin
  CanClose := FCloud.Work = cwNone;
  if not CanClose then
    FCloud.Stop;
end;

procedure WaitForCloud(AOwner: TComponent; Cloud: TDocumentCloud; const Text: string);
var
  Dialog: TWaitDialog;
  Started: QWord;
begin
  // Without the window's own messages, so nothing changes meanwhile
  Started := GetTickCount64;
  while (Cloud.Work <> cwNone) and (GetTickCount64 - Started < WAIT_QUIETLY_MS) do
    CheckSynchronize(WAIT_CHECK_MS);
  if Cloud.Work = cwNone then
    Exit;
  Dialog := TWaitDialog.CreateFor(AOwner, Cloud, Text);
  try
    Dialog.ShowModal;
  finally
    FreeAndNil(Dialog);
  end;
end;

function AskSaveFailed(const FileName, Reason: string; Answer: THostAnswer; CanMerge: boolean): TSaveFailedChoice;
var
  Text: string;
  First: integer;
  FirstCaption: string;
begin
  case Answer of
    haChanged:
      if CanMerge then
        Text := Format(rsCloudMergeOffer, [FileName])
      else
        Text := Format(rsFileChangedThere, [FileName]);
    haFolderGone: Text := Format(rsFileGone, [FileName]);
    else
      Text := Format(rsCloudFailedReason, [FileName, Reason]);
  end;
  First := mrSaveCloud;
  FirstCaption := rsCloudFailedSaveCloud;
  case Answer of
    haChanged:
      if CanMerge then
      begin
        First := mrMerge;
        FirstCaption := rsCloudMerge;
      end
      else
      begin
        First := mrOpenThere;
        FirstCaption := rsOpenThatVersion;
      end;
    haSignedOut:
    begin
      First := mrSignIn;
      FirstCaption := rsCloudFailedSignIn;
    end;
    haNotReached, haRefused:
    begin
      First := mrRetry;
      FirstCaption := rsCloudTryAgain;
    end;
  end;
  // Another name in the cloud may do when the host was reached
  if Answer in [haChanged, haRefused] then
    First := QuestionDlg(rsSaveFailedTitle, Text, mtWarning, [First, FirstCaption, mrSaveCloud, rsCloudFailedSaveCloud,
      mrSaveHere, rsCloudFailedSaveHere, mrCancel, rsCloudFailedClose, 'IsCancel'], 0)
  else
    First := QuestionDlg(rsSaveFailedTitle, Text, mtWarning, [First, FirstCaption, mrSaveHere, rsCloudFailedSaveHere,
      mrCancel, rsCloudFailedClose, 'IsCancel'], 0);
  case First of
    mrOpenThere: Result := fcOpenThere;
    mrMerge: Result := fcMerge;
    mrSignIn: Result := fcSignIn;
    mrRetry: Result := fcTryAgain;
    mrSaveCloud: Result := fcSaveAsCloud;
    mrSaveHere: Result := fcSaveAsHere;
    else
      Result := fcNothing;
  end;
end;

function AskFitViewFailed(const FileName, Reason: string; Answer: THostAnswer): TSaveFailedChoice;
var
  First: integer;
  FirstCaption: string;
begin
  First := mrRetry;
  FirstCaption := rsCloudTryAgain;
  if Answer = haSignedOut then
  begin
    First := mrSignIn;
    FirstCaption := rsCloudFailedSignIn;
  end;
  case QuestionDlg(rsSaveFailedTitle, Format(rsCloudFailedReason, [FileName, Reason]), mtWarning, [First, FirstCaption,
      mrSaveHere, rsCloudFailedSaveHere, mrCancel, rsCloudFailedClose, 'IsCancel'], 0) of
    mrRetry: Result := fcTryAgain;
    mrSignIn: Result := fcSignIn;
    mrSaveHere: Result := fcSaveAsHere;
    else
      Result := fcNothing;
  end;
end;

function AskReplaceFile(const FileName: string): boolean;
begin
  Result := MessageDlg(Format(rsCloudReplace, [FileName]), mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

function AskCloudQuestion(Question: TCloudQuestion; const FileName: string): boolean;
var
  Text: string;
begin
  case Question of
    cqSaveSet: Text := rsCloudSaveSet;
    cqUseOtherSet: Text := rsCloudUseOtherSet;
    cqSaveSetAs: Text := rsCloudSaveSetAs;
    cqCopySetHere: Text := rsCloudCopySetHere;
  end;
  Result := MessageDlg(Format(Text, [FileName]), mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

type
  TKeepTexts = record
    UseOther, SaveAs, Save, CopyHere: string;
  end;

function AskAboutFiles(Question: TKeepQuestion; const Names: TStringArray; Here: boolean; const Texts: TKeepTexts): boolean;
var
  Text: string;
begin
  case Question of
    kqUseOther: Text := Format(Texts.UseOther, [Names[0]]);
    kqSaveAs: Text := Format(Texts.SaveAs, [Names[0], Names[1]]);
    kqSaveCopies:
      if Here then
        Text := Format(Texts.CopyHere, [string.Join(', ', Names)])
      else
        Text := Format(Texts.Save, [string.Join(', ', Names)]);
  end;
  Result := MessageDlg(Text, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

function AskLayoutQuestion(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;
var
  Texts: TKeepTexts;
begin
  Texts.UseOther := rsCloudUseOtherSource;
  Texts.SaveAs := rsCloudSaveSourceAs;
  Texts.Save := rsCloudSaveSources;
  Texts.CopyHere := rsCloudCopySourcesHere;
  Result := AskAboutFiles(Question, Names, Here, Texts);
end;

function AskDrapeQuestion(Question: TKeepQuestion; const Names: TStringArray; Here: boolean): boolean;
var
  Texts: TKeepTexts;
begin
  Texts.UseOther := rsCloudUseOtherDrapeSource;
  Texts.SaveAs := rsCloudSaveDrapeSourceAs;
  Texts.Save := rsCloudSaveDrapeSources;
  Texts.CopyHere := rsCloudCopyDrapeSourcesHere;
  Result := AskAboutFiles(Question, Names, Here, Texts);
end;

end.
