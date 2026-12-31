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

// The Claude section of the side panel: the user asks in their own words and
// Claude works on what the window has open, with that app's tools: in the
// design app the Automation API's methods on the pattern, in the publish and
// drape apps their own (see Sloper.UI.AssistantHosts). A host says which. The
// conversation runs on a thread of its own, so the window stays usable; each
// tool call comes back to the main thread and is one undo step labelled
// "Claude: ...", as in live editing. Questions go through the user's own
// Anthropic key or the host they are signed in to, as chosen in the list above
// the question; Sloper.Assistant.Choice says what can be used and what to say.
unit Sloper.UI.AssistantPanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Controls, ExtCtrls, StdCtrls, Menus, fpjson, Sloper.Core.Settings, Sloper.Document.PatternDocument,
  Sloper.API.Server, Sloper.API.Methods, Sloper.Assistant.HostAnswers, Sloper.Assistant.HostAccess, Sloper.Assistant.Choice,
  Sloper.Assistant.Conversation, Sloper.Assistant.Asker, Sloper.Assistant.Http, Sloper.UI.Commands, Sloper.UI.Spacing;

type
  TAssistantPanel = class;

  // What the Claude tab works on in one app: its tools, what Claude is told,
  // and what the tab says before the first question. The panel owns it.
  TAssistantHost = class
  public
    // The app's name, as a cloud storage host's assistant is told it
    function App: string; virtual; abstract;
    // Something is open to work on
    function Ready: boolean; virtual; abstract;
    // Changes when the window opens another file, whose IDs and indexes are
    // not the ones Claude learned
    function Generation: integer; virtual; abstract;
    function Methods: TApiMethodArray; virtual; abstract;
    function SystemPrompt: string; virtual; abstract;
    // The opening text, and what goes to Recipient
    function Welcome(SharesMeasurements: boolean; const Recipient: string): string; virtual; abstract;
    // A new conversation starts on the file as it is now
    procedure Restart; virtual;
    // On the main thread. Raises EApiError when refused; the reply is the caller's.
    function CallTool(const ToolName: string; Input: TJSONObject; SharesMeasurements: boolean): TJSONData; virtual; abstract;
  end;

  // The design app's: the Automation API on the open pattern
  TPatternAssistantHost = class(TAssistantHost)
  private
    FDocument: TPatternDocument;
    FApi: TApiServer;
    FWindowState: TApiWindowState;
    function ConfirmWrite(const Path: string): boolean;
    function ConfirmRead(const Path: string): boolean;
  public
    constructor Create(ADocument: TPatternDocument);
    destructor Destroy; override;
    function App: string; override;
    function Ready: boolean; override;
    function Generation: integer; override;
    function Methods: TApiMethodArray; override;
    function SystemPrompt: string; override;
    function Welcome(SharesMeasurements: boolean; const Recipient: string): string; override;
    procedure Restart; override;
    function CallTool(const ToolName: string; Input: TJSONObject; SharesMeasurements: boolean): TJSONData; override;
    property WindowState: TApiWindowState read FWindowState write FWindowState;
  end;

  // Runs one question, or carries on the last for ''; its events come back to the panel on the main thread
  TAssistantWorker = class(TThread)
  private
    FPanel: TAssistantPanel;
    FConversation: TAssistantAsker;
    FQuestion, FProblem, FText: string;
    FAnswered: boolean;
    FLock: TRTLCriticalSection;
    FToolName: string;
    FToolInput: TJSONObject;
    FToolOutput: TJSONArray;
    FToolError: boolean;
    procedure Text(const AText: string);
    procedure Note(const AText: string);
    function Tool(const ToolName: string; Input: TJSONObject; out IsError: boolean): TJSONArray;
    procedure FlushText;
    procedure CallTool;
    procedure Finished;
  protected
    procedure Execute; override;
  public
    constructor Create(APanel: TAssistantPanel; AConversation: TAssistantAsker; const AQuestion: string);
    destructor Destroy; override;
  end;

  // Opens Preferences on the API key, or on signing in to a host
  TAssistantSetUp = procedure(OnCloud: boolean) of object;

  TAssistantPanel = class(TPanel)
  private
    FDocument: TPatternDocument;
    FHost: TAssistantHost;
    FConversation: TAssistantAsker;
    // The conversation's, which owns it; given the key at each question
    FTransport: TStreamedTransport;
    // The host's assistant the conversation goes to, '' with the user's own key
    FConversationUrl: string;
    FWorker: TAssistantWorker;
    // The worker answered and is ending; freed before the next question
    FWorkerDone: boolean;
    // The host's Generation the conversation began on; New or Open in the
    // window ends the conversation, whose IDs belong to that file
    FGeneration: integer;
    FTranscript, FInput: TMemo;
    FSendButton, FStopButton, FContinueButton, FNewButton: TButton;
    FButtons: TButtonRow;
    // Above the question: what Claude uses, and the share left or what is wrong
    FThroughPanel: TPanel;
    FThroughLabel, FStateLabel: TLabel;
    FThroughBox: TComboBox;
    FStateButtons: TButtonRow;
    FRetryButton, FSignInButton, FSetUpButton: TButton;
    FWindowState: TApiWindowState;
    // What is known of the key and the host, and what that comes to
    FWays: TAssistantWays;
    FView: TAssistantView;
    // As stored in the settings
    FStored: TAssistantThrough;
    // What the conversation on screen goes through, which a change in another
    // window leaves alone; atUnset with nothing asked
    FHeld: TAssistantThrough;
    FShown: boolean;
    // Asking the host; nil for not. It frees itself.
    FLooking: THostAssistantTask;
    FOnSetUp: TAssistantSetUp;
    FOnThroughChanged: TNotifyEvent;
    // The transcript is still the opening text, with nothing asked
    FFresh: boolean;
    FSharesMeasurements: boolean;
    procedure SetSharesMeasurements(Value: boolean);
    procedure ShowOpening;
    procedure SetDocument(Value: TPatternDocument);
    procedure SetHost(Value: TAssistantHost);
    procedure SetWindowState(Value: TApiWindowState);
    function HostReady: boolean;
    // Asks the host whether Claude can be used there, on a thread
    procedure Look;
    procedure Looked(const Found: THostAssistant);
    // Works out what can be used now, and shows it
    procedure ShowThrough;
    function NeitherUsable: boolean;
    procedure ShowEnd(Data: PtrInt);
    procedure StackThrough;
    procedure ThroughChange(Sender: TObject);
    procedure RetryClick(Sender: TObject);
    procedure SignInClick(Sender: TObject);
    procedure SetUpClick(Sender: TObject);
    // The host refused the question, or its use has changed
    procedure HostAsked;
    procedure StartConversation(const Key: string);
    // The key to ask with; '' with the reason shown when there is none
    function KeyToAsk: string;
    // Ends a conversation that another file or a change of the measurements
    // choice has made out of date, saying so
    procedure DropOutdated;
    // The last question was cut off at a limit
    function CanContinue: boolean;
    procedure RunQuestion(const Question, Key: string);
    procedure SendClick(Sender: TObject);
    procedure ContinueClick(Sender: TObject);
    procedure StopClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure InputKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure Append(const AText: string);
    procedure StopWorker;
    procedure UpdateButtons;
    function Running: boolean;
    procedure Build;
  protected
    procedure SetParent(NewParent: TWinControl); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // On the main thread: runs a tool for Claude on the document
    function RunTool(const ToolName: string; Input: TJSONObject; out IsError: boolean): TJSONArray;
    procedure ShowText(const AText: string);
    procedure ShowNote(const AText: string);
    procedure QuestionDone(Answered: boolean; const Problem: string);
    // Reads the key, the host and the choice between them again, after
    // Preferences; when neither can be used, the panel says how to set one up
    procedure KeyChanged;
    // The tab is opened or closed; the host is asked only while it is open
    procedure SetShown(Value: boolean);
    // Puts the cursor in the question, when one can be asked
    procedure FocusQuestion;
    // The user wants to set up a key or sign in to a host
    property OnSetUp: TAssistantSetUp read FOnSetUp write FOnSetUp;
    // The user chose what Claude uses, and it is stored, for the other apps
    property OnThroughChanged: TNotifyEvent read FOnThroughChanged write FOnThroughChanged;
    // The design app's: works on the pattern; nil stops any conversation in progress
    property Document: TPatternDocument read FDocument write SetDocument;
    // Another app's: what the tab works on, which the panel takes over; nil
    // stops any conversation in progress
    property Host: TAssistantHost read FHost write SetHost;
    // Answers ui_state, in the design app
    property WindowState: TApiWindowState read FWindowState write SetWindowState;
    // Whether Claude may read and change the measurement values, from the
    // preferences; True unless set. Takes effect at the next question.
    property SharesMeasurements: boolean read FSharesMeasurements write SetSharesMeasurements;
  end;

// The items every app with a Claude tab starts its Assistance menu with, with
// no icons: OnAsk opens the tab, OnSettings Preferences on the assistants' page
procedure AddAssistantItems(Commands: TCommandSet; Menu: TMenuItem; OnAsk, OnSettings: TNotifyEvent);

resourcestring
  rsMenuAssistance = '&Assistance';
  rsMenuAssistanceAskClaude = 'Ask &Claude';
  rsMenuAssistanceSettings = 'Assistant &Settings...';
  rsAssistantPrivacyShared = 'What goes to %s: your questions, the pattern''s names, formulas, values and drawings, ' +
    'and the measurement values, which Claude can also change. Folders and the measurement file''s name are never sent. ' +
    'To keep the measurement values back, turn off "Let AI assistants read the measurements" in Edit → Preferences → General → AI Assistants.';
  rsAssistantPrivacyWithheld = 'What goes to %s: your questions and the pattern''s names, formulas, values and ' +
    'drawings. The measurement values are kept back, as set in Edit → Preferences, but the pattern''s sizes are worked ' +
    'out from them. Folders and the measurement file''s name are never sent.';
  rsAssistantTryAgain = 'Try again';
  rsAssistantSignIn = 'Sign in...';
  rsAssistantSetUp = 'Preferences...';
  rsAssistantThroughTitle = 'What Claude Uses';
  rsAssistantThroughAsk = 'Changing what Claude uses starts a new conversation. Start one now? The changes made so far stay.';
  rsAssistantThroughNotSaved = 'The choice could not be saved: %s';
  rsAssistantNewForHost = '(The host has changed, so this is a new conversation.)';
  // Who asks to write a file
  rsAssistantWho = 'Claude';
  rsAssistantNoPattern = 'Nothing is open';

implementation

uses
  LCLType, Forms, Dialogs, ActnList, Sloper.Core.IconSet, Sloper.Editor.Captions, Sloper.Assistant.Key, Sloper.UI.Automation;

const
  INPUT_HEIGHT96 = 64;
  APP_DESIGN = 'design';

constructor TAssistantWorker.Create(APanel: TAssistantPanel; AConversation: TAssistantAsker; const AQuestion: string);
begin
  FPanel := APanel;
  FConversation := AConversation;
  FQuestion := AQuestion;
  InitCriticalSection(FLock);
  FConversation.OnText := @Text;
  FConversation.OnNote := @Note;
  FConversation.OnTool := @Tool;
  inherited Create(False);
end;

destructor TAssistantWorker.Destroy;
begin
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TAssistantWorker.Execute;
begin
  try
    if FQuestion = '' then
      FAnswered := FConversation.AskOn(FProblem)
    else
      FAnswered := FConversation.Ask(FQuestion, FProblem);
  except
    on Failure: Exception do
    begin
      FAnswered := False;
      FProblem := Failure.Message;
    end;
  end;
  Synchronize(@FlushText);
  Synchronize(@Finished);
end;

// Text piles up here and the main thread takes it, so a fast stream does
// not queue a call per word
procedure TAssistantWorker.Text(const AText: string);
var
  First: boolean;
begin
  EnterCriticalSection(FLock);
  try
    First := FText = '';
    FText := FText + AText;
  finally
    LeaveCriticalSection(FLock);
  end;
  if First then
    Queue(@FlushText);
end;

procedure TAssistantWorker.FlushText;
var
  Taken: string;
begin
  EnterCriticalSection(FLock);
  try
    Taken := FText;
    FText := '';
  finally
    LeaveCriticalSection(FLock);
  end;
  if Taken <> '' then
    FPanel.ShowText(Taken);
end;

procedure TAssistantWorker.Note(const AText: string);
begin
  FToolName := AText;
  Synchronize(@CallTool);
end;

function TAssistantWorker.Tool(const ToolName: string; Input: TJSONObject; out IsError: boolean): TJSONArray;
begin
  Synchronize(@FlushText);
  FToolName := ToolName;
  FToolInput := Input;
  FToolOutput := nil;
  Synchronize(@CallTool);
  IsError := FToolError;
  Result := FToolOutput;
end;

procedure TAssistantWorker.CallTool;
begin
  if Assigned(FToolInput) then
    FToolOutput := FPanel.RunTool(FToolName, FToolInput, FToolError)
  else
    FPanel.ShowNote(FToolName);
  FToolInput := nil;
end;

procedure TAssistantWorker.Finished;
begin
  FPanel.QuestionDone(FAnswered, FProblem);
end;

procedure TAssistantHost.Restart;
begin
end;

constructor TPatternAssistantHost.Create(ADocument: TPatternDocument);
begin
  inherited Create;
  FDocument := ADocument;
  Restart;
end;

destructor TPatternAssistantHost.Destroy;
begin
  FreeAndNil(FApi);
  inherited Destroy;
end;

function TPatternAssistantHost.App: string;
begin
  Result := APP_DESIGN;
end;

function TPatternAssistantHost.Ready: boolean;
begin
  Result := Assigned(FDocument);
end;

function TPatternAssistantHost.Generation: integer;
begin
  Result := FDocument.Generation;
end;

function TPatternAssistantHost.Methods: TApiMethodArray;
begin
  Result := ApiMethods;
end;

function TPatternAssistantHost.SystemPrompt: string;
begin
  Result := AssistantSystemPrompt;
end;

function TPatternAssistantHost.Welcome(SharesMeasurements: boolean; const Recipient: string): string;
begin
  if SharesMeasurements then
    Result := rsAssistantPrivacyShared
  else
    Result := rsAssistantPrivacyWithheld;
  Result := rsAssistantWelcome + LineEnding + LineEnding + Format(Result, [Recipient]);
end;

// The API server for the document, starting from its pattern as it is now
procedure TPatternAssistantHost.Restart;
begin
  FreeAndNil(FApi);
  FApi := TApiServer.CreateFor(FDocument);
  FApi.ChangePrefix := rsClaudeChange;
  FApi.OpensFiles := False;
  FApi.WithholdsFiles := True;
  FApi.OnConfirmWrite := @ConfirmWrite;
  FApi.OnConfirmRead := @ConfirmRead;
end;

function TPatternAssistantHost.ConfirmWrite(const Path: string): boolean;
begin
  Result := ConfirmAssistantWrite(FDocument, rsAssistantWho, Path);
end;

function TPatternAssistantHost.ConfirmRead(const Path: string): boolean;
begin
  Result := ConfirmAssistantRead(FDocument, rsAssistantWho, Path);
end;

function TPatternAssistantHost.CallTool(const ToolName: string; Input: TJSONObject; SharesMeasurements: boolean): TJSONData;
begin
  FApi.SharesMeasurements := SharesMeasurements;
  FApi.OnWindowState := FWindowState;
  Result := FApi.CallMethod(ToolName, Input);
end;

constructor TAssistantPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  FSharesMeasurements := True;
end;

// Once on a form, as sizes scale with the screen
procedure TAssistantPanel.SetParent(NewParent: TWinControl);
begin
  inherited SetParent(NewParent);
  if Assigned(NewParent) and not Assigned(FTranscript) then
    Build;
end;

procedure TAssistantPanel.Build;

  function NewButton(Row: TButtonRow; const ACaption: string; AHandler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Row;
    Result.Caption := ACaption;
    Result.AutoSize := True;
    Result.OnClick := AHandler;
  end;

  // The names of hosts are their own text, so an & is one
  function NewText: TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := FThroughPanel;
    Result.Align := alTop;
    Result.WordWrap := True;
    Result.ShowAccelChar := False;
  end;

begin
  SpaceChildren(Self);
  FInput := TMemo.Create(Self);
  FInput.Parent := Self;
  FInput.Align := alBottom;
  FInput.Height := Scale96ToForm(INPUT_HEIGHT96);
  FInput.WordWrap := True;
  FInput.ScrollBars := ssAutoVertical;
  FInput.OnKeyDown := @InputKeyDown;
  FButtons := TButtonRow.Create(Self);
  FButtons.Parent := Self;
  FButtons.Align := alBottom;
  FSendButton := NewButton(FButtons, rsAssistantSend, @SendClick);
  FStopButton := NewButton(FButtons, rsAssistantStop, @StopClick);
  // In Stop's place, once an answer was cut off at a limit
  FContinueButton := NewButton(FButtons, rsAssistantContinue, @ContinueClick);
  FContinueButton.Visible := False;
  // A fresh start is apart from the conversation's own buttons
  FNewButton := NewButton(FButtons, rsAssistantNew, @NewClick);
  FNewButton.Align := alRight;
  FNewButton.Constraints.MinWidth := CommonButtonWidth;
  // The buttons below the input: bottom-aligned controls stack by their Top
  FButtons.Top := FInput.Top + FInput.Height + 1;
  FThroughPanel := TPanel.Create(Self);
  FThroughPanel.BevelOuter := bvNone;
  FThroughPanel.AutoSize := True;
  FThroughPanel.Parent := Self;
  FThroughPanel.Align := alBottom;
  FThroughPanel.Top := -1;
  SpaceBetween(FThroughPanel);
  FThroughLabel := NewText;
  FThroughBox := TComboBox.Create(Self);
  FThroughBox.Parent := FThroughPanel;
  FThroughBox.Align := alTop;
  FThroughBox.Style := csDropDownList;
  FThroughBox.OnChange := @ThroughChange;
  FStateLabel := NewText;
  FStateButtons := TButtonRow.Create(Self);
  FStateButtons.Parent := FThroughPanel;
  FStateButtons.Align := alTop;
  FRetryButton := NewButton(FStateButtons, rsAssistantTryAgain, @RetryClick);
  FSignInButton := NewButton(FStateButtons, rsAssistantSignIn, @SignInClick);
  FSetUpButton := NewButton(FStateButtons, rsAssistantSetUp, @SetUpClick);
  FTranscript := TMemo.Create(Self);
  FTranscript.Parent := Self;
  FTranscript.Align := alClient;
  FTranscript.ReadOnly := True;
  FTranscript.WordWrap := True;
  FTranscript.ScrollBars := ssAutoVertical;
  KeyChanged;
end;

function TAssistantPanel.NeitherUsable: boolean;
begin
  Result := not FView.Usable and not FView.OtherUsable and not FView.Waiting;
end;

// What to ask and what is sent, or how to set Claude up first. Set only when
// it changes, so it does not flicker or lose a selection.
procedure TAssistantPanel.ShowOpening;
var
  Opening: string;
begin
  if NeitherUsable then
    Opening := AssistantSetUpText(FWays)
  else if Assigned(FHost) then
    Opening := FHost.Welcome(FSharesMeasurements, AssistantRecipient(FView.Through, FWays))
  else
    Opening := rsAssistantWelcome;
  if not FFresh or (FTranscript.Text <> Opening) then
    FTranscript.Text := Opening;
  FFresh := True;
end;

procedure TAssistantPanel.SetSharesMeasurements(Value: boolean);
begin
  if Value = FSharesMeasurements then
    Exit;
  FSharesMeasurements := Value;
  if Assigned(FTranscript) and FFresh then
    ShowOpening;
end;

procedure TAssistantPanel.KeyChanged;
var
  Source: TKeySource;
  Preferences: TPreferences;
begin
  Preferences := UserPreferences;
  FStored := Preferences.AssistantThrough;
  FWays.HasKey := AssistantKey(Source) <> '';
  if Preferences.HostAddress <> FWays.Address then
  begin
    FWays.Address := Preferences.HostAddress;
    FWays.Found := Default(THostAssistant);
    FWays.Looked := False;
  end;
  if not Assigned(FTranscript) then
    Exit;
  ShowThrough;
  if FShown then
    Look;
end;

procedure TAssistantPanel.SetShown(Value: boolean);
begin
  if Value = FShown then
    Exit;
  FShown := Value;
  if FShown then
    Look;
end;

// What is on screen stays until the answer comes
procedure TAssistantPanel.Look;
begin
  if Assigned(FLooking) then
    FLooking.Forget;
  FLooking := nil;
  if FWays.Address = '' then
    Exit;
  FLooking := THostAssistantTask.Create(FWays.Address, True, @Looked);
end;

procedure TAssistantPanel.Looked(const Found: THostAssistant);
begin
  FLooking := nil;
  FWays.Found := LatestAnswer(FWays.Found, Found);
  FWays.Looked := True;
  ShowThrough;
end;

procedure TAssistantPanel.ShowThrough;
var
  Captions: array[atKey..atHost] of string;
  Through: TAssistantThrough;
  Before: integer;
begin
  FWays.Choice := FHeld;
  if FHeld = atUnset then
    FWays.Choice := FStored;
  FView := ViewAssistant(FWays);
  for Through in [atKey, atHost] do
    Captions[Through] := ThroughCaption(Through, FWays);
  if (FThroughBox.Items.Count = 0) or (FThroughBox.Items[1] <> Captions[atHost]) then
  begin
    FThroughBox.Items.Clear;
    for Through in [atKey, atHost] do
      FThroughBox.Items.Add(Captions[Through]);
  end;
  FThroughBox.ItemIndex := Ord(FView.Through) - Ord(atKey);
  FThroughBox.Visible := FView.ShowsList;
  if FView.ShowsList then
    FThroughLabel.Caption := rsThroughUses
  else
    FThroughLabel.Caption := Format(rsThroughUsesOnly, [Captions[FView.Through]]);
  FThroughLabel.Visible := FView.Usable or FView.OtherUsable;
  FStateLabel.Caption := FView.State;
  // The opening text says already to sign in
  FStateLabel.Visible := (FView.State <> '') and not (FFresh and NeitherUsable and FView.CanSignIn);
  FRetryButton.Visible := FView.CanRetry;
  FSignInButton.Visible := FView.CanSignIn;
  FSetUpButton.Visible := FView.CanSetKey;
  FStateButtons.Visible := FView.CanRetry or FView.CanSignIn or FView.CanSetKey;
  if FStateButtons.Visible then
    FStateButtons.MatchWidths;
  Before := FThroughPanel.Height;
  StackThrough;
  // More to say here leaves the conversation less room, and its end stays in view
  if not FFresh and (FThroughPanel.Height <> Before) then
    Application.QueueAsyncCall(@ShowEnd, 0);
  // A conversation stays on screen; only the opening text changes
  if FFresh or (FTranscript.Text = '') then
    ShowOpening;
  UpdateButtons;
end;

// Once the transcript has its new size
procedure TAssistantPanel.ShowEnd(Data: PtrInt);
begin
  // It scrolls only when the cursor moves, and it is at the end already
  FTranscript.SelStart := 0;
  FTranscript.SelStart := Length(FTranscript.Text);
end;

// Top-aligned controls stack by their tops, which one that was hidden has lost
procedure TAssistantPanel.StackThrough;
var
  Index, Below: integer;
begin
  FThroughPanel.DisableAlign;
  try
    Below := 0;
    for Index := 0 to FThroughPanel.ControlCount - 1 do
    begin
      FThroughPanel.Controls[Index].Top := Below;
      Inc(Below, FThroughPanel.Controls[Index].Height + 1);
    end;
  finally
    FThroughPanel.EnableAlign;
  end;
  FThroughPanel.Visible := FThroughLabel.Visible or FStateLabel.Visible or FStateButtons.Visible;
  // Above the question, once shown again
  if FThroughPanel.Top > FInput.Top then
    FThroughPanel.Top := FInput.Top - 1;
end;

// Claude's reasoning cannot go from one to the other, nor what one was sent,
// so a change starts a new conversation
procedure TAssistantPanel.ThroughChange(Sender: TObject);
var
  Chosen: TAssistantThrough;
  Reason: string;
begin
  if FThroughBox.ItemIndex < 0 then
    Exit;
  Chosen := TAssistantThrough(FThroughBox.ItemIndex + Ord(atKey));
  if (Chosen = FView.Through) or Running then
    Exit;
  if not FFresh and (MessageDlg(rsAssistantThroughTitle, rsAssistantThroughAsk, mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes) then
  begin
    ShowThrough;
    Exit;
  end;
  if not SaveUserAssistantThrough(Chosen, Reason) then
  begin
    MessageDlg(Format(rsAssistantThroughNotSaved, [Reason]), mtError, [mbOK], 0);
    ShowThrough;
    Exit;
  end;
  FStored := Chosen;
  NewClick(nil);
  if Assigned(FOnThroughChanged) then
    FOnThroughChanged(Self);
end;

procedure TAssistantPanel.RetryClick(Sender: TObject);
begin
  Look;
end;

procedure TAssistantPanel.SignInClick(Sender: TObject);
begin
  if Assigned(FOnSetUp) then
    FOnSetUp(True);
end;

procedure TAssistantPanel.SetUpClick(Sender: TObject);
begin
  if Assigned(FOnSetUp) then
    FOnSetUp(False);
end;

procedure AddAssistantItems(Commands: TCommandSet; Menu: TMenuItem; OnAsk, OnSettings: TNotifyEvent);

  procedure AddItem(const ACaption: string; AHandler: TNotifyEvent);
  var
    Action: TAction;
  begin
    Action := Commands.NewAction(ACaption, aiClaudeTab, AHandler);
    Action.ImageIndex := -1;
    Commands.AddMenuItem(Menu, Action);
  end;

begin
  AddItem(rsMenuAssistanceAskClaude, OnAsk);
  AddItem(rsMenuAssistanceSettings, OnSettings);
end;

procedure TAssistantPanel.FocusQuestion;
begin
  if Assigned(FInput) and FInput.Enabled and FInput.CanFocus then
    FInput.SetFocus;
end;

destructor TAssistantPanel.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  // Ends a question, which asks the host once more
  Host := nil;
  // It may still wait for the network, so it is left to end by itself
  if Assigned(FLooking) then
    FLooking.Forget;
  FreeAndNil(FConversation);
  inherited Destroy;
end;

procedure TAssistantPanel.SetDocument(Value: TPatternDocument);
var
  PatternHost: TPatternAssistantHost;
begin
  if Value = FDocument then
    Exit;
  FDocument := Value;
  if not Assigned(Value) then
  begin
    Host := nil;
    Exit;
  end;
  PatternHost := TPatternAssistantHost.Create(Value);
  PatternHost.WindowState := FWindowState;
  Host := PatternHost;
end;

procedure TAssistantPanel.SetHost(Value: TAssistantHost);
begin
  if Value = FHost then
    Exit;
  StopWorker;
  FreeAndNil(FConversation);
  FreeAndNil(FHost);
  FHost := Value;
  if Assigned(FTranscript) and FFresh then
    ShowOpening;
  UpdateButtons;
end;

procedure TAssistantPanel.SetWindowState(Value: TApiWindowState);
begin
  FWindowState := Value;
  if FHost is TPatternAssistantHost then
    TPatternAssistantHost(FHost).WindowState := Value;
end;

function TAssistantPanel.HostReady: boolean;
begin
  Result := Assigned(FHost) and FHost.Ready;
end;

function TAssistantPanel.Running: boolean;
begin
  Result := Assigned(FWorker) and not FWorkerDone;
end;

procedure TAssistantPanel.UpdateButtons;
begin
  if not Assigned(FSendButton) then
    Exit;
  FSendButton.Enabled := FView.CanAsk and not Running and HostReady;
  FStopButton.Enabled := Running;
  if FContinueButton.Visible <> CanContinue then
  begin
    FStopButton.Visible := not CanContinue;
    FContinueButton.Visible := CanContinue;
    FButtons.MatchWidths;
  end;
  FNewButton.Enabled := not Running and (FView.Usable or not FFresh);
  // A question in progress keeps going if the key is removed meanwhile
  FInput.Enabled := FView.CanType or Running;
  FThroughBox.Enabled := not Running;
  FInput.ReadOnly := Running;
end;

procedure TAssistantPanel.Append(const AText: string);
begin
  FTranscript.SelStart := Length(FTranscript.Text);
  FTranscript.SelText := AText;
  FTranscript.SelStart := Length(FTranscript.Text);
end;

procedure TAssistantPanel.ShowText(const AText: string);
begin
  Append(AText);
end;

procedure TAssistantPanel.ShowNote(const AText: string);
begin
  Append(LineEnding + Format(rsAssistantTool, [AText]) + LineEnding);
end;

function TAssistantPanel.KeyToAsk: string;
var
  Source: TKeySource;
begin
  if FView.Through = atHost then
    Exit(FWays.Found.Key);
  Result := AssistantKey(Source);
  if Result <> '' then
    Exit;
  // Removed since the panel last looked; the opening text says so already
  KeyChanged;
  if not FFresh then
    Append(LineEnding + LineEnding + AssistantSetUpText(FWays));
end;

procedure TAssistantPanel.DropOutdated;
begin
  if Assigned(FConversation) and (FGeneration <> FHost.Generation) then
  begin
    FreeAndNil(FConversation);
    Append(LineEnding + LineEnding + rsAssistantNewForPattern);
  end;
  // The tools are other ones now, and values already read are not sent again
  if Assigned(FConversation) and (FConversation.SharesMeasurements <> FSharesMeasurements) then
  begin
    FreeAndNil(FConversation);
    Append(LineEnding + LineEnding + rsAssistantNewForMeasurements);
  end;
  // What was said to one host is not sent to another
  if Assigned(FConversation) and (FView.Through = atHost) and (FConversationUrl <> FWays.Found.Url) then
  begin
    FreeAndNil(FConversation);
    Append(LineEnding + LineEnding + rsAssistantNewForHost);
  end;
end;

function TAssistantPanel.CanContinue: boolean;
begin
  Result := FView.CanAsk and HostReady and not Running and Assigned(FConversation) and (FConversation.Outcome = aoLimit);
end;

// Question '' carries on the last one
procedure TAssistantPanel.RunQuestion(const Question, Key: string);
begin
  // The key as Preferences has it now, so a change works at once; no request
  // is running between questions
  FTransport.Key := Key;
  Append(LineEnding + LineEnding + rsAssistantClaude);
  FWorkerDone := False;
  FWorker := TAssistantWorker.Create(Self, FConversation, Question);
  UpdateButtons;
end;

// Each way has a transport of its own, so neither key can go to the other
procedure TAssistantPanel.StartConversation(const Key: string);
begin
  FHeld := FView.Through;
  FConversationUrl := '';
  if FHeld = atHost then
  begin
    FConversationUrl := FWays.Found.Url;
    FTransport := THostTransport.Create(Key, FConversationUrl);
  end
  else
    FTransport := THttpsTransport.Create(Key);
  FConversation := TAssistantAsker.CreateFor(FTransport, FHost.Methods, FHost.SystemPrompt);
  if FHeld = atHost then
    FConversation.HostApp := FHost.App;
  FConversation.SharesMeasurements := FSharesMeasurements;
  FGeneration := FHost.Generation;
  FHost.Restart;
end;

procedure TAssistantPanel.SendClick(Sender: TObject);
var
  Question, Key: string;
begin
  Question := Trim(FInput.Text);
  if (Question = '') or Running or not HostReady or not FView.CanAsk then
    Exit;
  Key := KeyToAsk;
  if Key = '' then
    Exit;
  FFresh := False;
  StopWorker;
  DropOutdated;
  if not Assigned(FConversation) then
    StartConversation(Key);
  FInput.Clear;
  Append(LineEnding + LineEnding + Format(rsAssistantYou, [Question]));
  RunQuestion(Question, Key);
end;

procedure TAssistantPanel.ContinueClick(Sender: TObject);
var
  Key: string;
begin
  if not CanContinue then
    Exit;
  Key := KeyToAsk;
  if Key = '' then
    Exit;
  StopWorker;
  DropOutdated;
  // Out of date, there is nothing left to carry on
  if Assigned(FConversation) then
    RunQuestion('', Key)
  else
    UpdateButtons;
end;

procedure TAssistantPanel.StopClick(Sender: TObject);
begin
  if Assigned(FConversation) then
    FConversation.Cancel;
end;

procedure TAssistantPanel.NewClick(Sender: TObject);
begin
  if Running then
    Exit;
  StopWorker;
  FreeAndNil(FConversation);
  // The choice as stored now, which another window may have changed
  FHeld := atUnset;
  FFresh := True;
  ShowThrough;
end;

// Enter asks; Shift+Enter starts a new line
procedure TAssistantPanel.InputKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    SendClick(nil);
  end;
end;

// Cancels a question in progress and frees the worker once it has ended
procedure TAssistantPanel.StopWorker;
begin
  if not Assigned(FWorker) then
    Exit;
  FConversation.Cancel;
  // WaitFor keeps answering the worker's Synchronize calls meanwhile
  FWorker.WaitFor;
  TThread.RemoveQueuedEvents(FWorker);
  FreeAndNil(FWorker);
  FWorkerDone := False;
end;

procedure TAssistantPanel.QuestionDone(Answered: boolean; const Problem: string);
begin
  if not Answered and (Problem <> '') then
    Append(LineEnding + Format(rsAssistantProblem, [Problem]));
  // The worker is still inside this call, so it is freed later, by StopWorker
  FWorkerDone := True;
  UpdateButtons;
  if FHeld = atHost then
    HostAsked;
end;

// A refusal says why nothing more can be asked; otherwise the share left is
// asked for, which also finds out that the host has signed the user out
procedure TAssistantPanel.HostAsked;
begin
  if not (FConversation.Outcome in [aoNotOffered, aoUsedUp, aoUnavailable]) then
  begin
    Look;
    Exit;
  end;
  FWays.Found.HasUse := True;
  FWays.Found.Use := Default(TAssistantUse);
  FWays.Found.Use.Outcome := FConversation.Outcome;
  FWays.Found.Use.Message := FConversation.Problem;
  FWays.Found.Use.HasResets := FConversation.HasResets;
  FWays.Found.Use.Resets := FConversation.Resets;
  ShowThrough;
end;

// The reply as tool_result content: a PNG as an image, so Claude sees the
// draft; the SVG as it is; anything else as JSON. A refusal is the API's error.
function TAssistantPanel.RunTool(const ToolName: string; Input: TJSONObject; out IsError: boolean): TJSONArray;
var
  Output: TJSONData;
begin
  ShowNote(ToolName);
  IsError := True;
  if not HostReady then
    Exit(TJSONArray.Create([TJSONObject.Create(['type', 'text', 'text', rsAssistantNoPattern])]));
  // A call still pending when the user opened another file would act on it
  // with what Claude learned from the one before; the question stops
  if FHost.Generation <> FGeneration then
  begin
    FConversation.Cancel;
    Append(LineEnding + rsAssistantAnotherPattern + LineEnding);
    Exit(TJSONArray.Create([TJSONObject.Create(['type', 'text', 'text', rsAssistantAnotherPattern])]));
  end;
  try
    Output := FHost.CallTool(ToolName, Input, FSharesMeasurements);
    try
      Result := ToolContent(Output);
      IsError := False;
    finally
      FreeAndNil(Output);
    end;
  except
    on Failure: Exception do
      Result := ToolFailureContent(Failure);
  end;
end;

end.
