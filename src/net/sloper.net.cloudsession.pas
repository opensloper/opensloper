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

// Cloud files as an app opens and saves them: listing a folder, opening a file
// with the files it names, and saving one, each with its working copy
// (Sloper.Net.CloudFiles). The design is in documents/design/web-version.md
// (Cloud files in the desktop apps). It waits for the network, so an app runs
// it through a TCloudWorker (Sloper.Net.CloudTask). No LCL dependency.
unit Sloper.Net.CloudSession;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Sloper.Core.Measurements, Sloper.Net.Host, Sloper.Net.Storage, Sloper.Net.CloudFiles;

type
  TCloudAccount = record
    Origin: string;
    // Who is signed in; '' until the host has said
    User: string;
    StorageName: string;
    // The host's page for the user's files, or ''
    ManageUrl: string;
  end;

  // A file an app has open whose home is the cloud. The app keeps it with the
  // document and gives it back to save.
  TCloudDocument = record
    Home: TCloudHome;
    // The version the document is based on; '' for a file not saved there yet
    Version: string;
    // The working copy's path, once there is one
    LocalFile: string;
    // The hash of each text sent with no answer, so perhaps saved, with a
    // space between; '' for none
    UnsureHash: string;
  end;

  TCloudOpened = record
    Document: TCloudDocument;
    Text: string;
    // The files it names, and those that they name, that the cloud does not
    // have or this computer cannot hold, as cloud paths or as written
    Missing: TStringArray;
  end;

  // What is at the place a file is to be copied to
  TCloudPlaceState = (cpFree, cpSameText, cpOtherText);

  TCloudPlace = record
    Path: string;
    State: TCloudPlaceState;
    // Beside another file, the next name that is free or has the text
    CopyPath: string;
    CopyIsThere: boolean;
  end;

  // Edits to a measurement file, and what they did
  TCloudSetChange = record
    Home: TCloudHome;
    Edits: TMeasurementEditArray;
    // The size edited, in a file with sizes
    Size: string;
    Changes: TMeasurementChangeArray;
    // The file's new contents
    Text: string;
  end;

  // One request at a time; Abort may come from another thread
  TCloudSession = class
  private
    FAddress: string;
    FFiles: TCloudFiles;
    FClient: TStorageClient;
    FAccount: TCloudAccount;
    FKey: string;
    function Checked(Answer: THostAnswer): THostAnswer;
    function OtherUser(const Home: TCloudHome; out ErrorMessage: string): boolean;
    function SettleUnsure(var Document: TCloudDocument; const Hash: string; out Saved: boolean; out ErrorMessage: string): THostAnswer;
  public
    // AFiles is the window's hold on the working copies, and stays the caller's
    constructor Create(AFiles: TCloudFiles);
    destructor Destroy; override;
    // Reads the key and asks the host who it is, unless both are known from
    // before. Each of those below does this first.
    function Connect(out ErrorMessage: string): THostAnswer;
    function List(const Folder: string; out Listing: TStorageListing; out ErrorMessage: string): THostAnswer;
    // The newest version of the file and of all it names. Nothing here is
    // changed unless every one is read or known to be missing.
    function Open(const Path: string; out Opened: TCloudOpened; out ErrorMessage: string): THostAnswer;
    // Saves Text to the document's home, never over a version it is not based
    // on. Document is brought up to date either way, and is to be kept: a
    // save with no answer is settled by the next. Done with an ErrorMessage
    // when the cloud has it but the working copy could not be written. One the
    // apps never read, as a fit view, has no working copy.
    function Save(var Document: TCloudDocument; const Text: string; out Restored: boolean; out ErrorMessage: string): THostAnswer;
    // Whether Text can go to Path, as a pattern's measurement file beside it
    function LookAt(const Path, Text: string; out Place: TCloudPlace; out ErrorMessage: string): THostAnswer;
    // Makes the edits to the file's newest version and saves it, again when
    // it is changed elsewhere in between
    function ChangeSet(var Change: TCloudSetChange; out ErrorMessage: string): THostAnswer;
    procedure Abort;
    procedure Reset;
    // The host's, as in the settings; '' for none. Not changed during a request.
    property Address: string read FAddress write FAddress;
    property Account: TCloudAccount read FAccount;
  end;

// Whether Hashes, as in UnsureHash, has Hash, and Hashes with it
function HasHash(const Hashes, Hash: string): boolean;
function AddHash(const Hashes, Hash: string): string;
// A document to save for the first time: at Path, over Version of the file
// there when the user agreed to replace it
function NewCloudDocument(const Account: TCloudAccount; const Path: string; const Version: string = ''): TCloudDocument;
// The files Text, the file at Path, names as it is written: a pattern's
// measurement file, or a layout's or a drape's sources and measurement files
function NamedFiles(const Path, Text: string): TStringArray;
// The folder of a cloud path, '' being the top; and a file's path in one
function CloudFolderOf(const Path: string): string;
function CloudPathIn(const Folder, FileName: string): string;
// The cloud path of a file named in the one at Path. False for one that
// leads out of the storage, or a path on a disk.
function ResolveNamedFile(const Path, FileName: string; out Resolved: string): boolean;

resourcestring
  rsCloudOtherUser = '%s belongs to %s on %s, who is not signed in';
  rsCloudTooManyFiles = '%s was not opened: it uses more than %d files, which no OpenSloper file needs';
  rsCloudNoFreeName = 'No free name beside %s was found in %s';
  rsCloudCopyNotKept = 'Saved in %s, but the copy on this computer could not be written: %s';

implementation

uses
  Math, fpjson, Sloper.Core.JSON, Sloper.Core.FileLimits, Sloper.Core.DrapeFile, Sloper.Core.PatternSources, Sloper.Core.Version,
  Sloper.Net.Account, Sloper.Net.KeyStore;

const
  LAYOUT_FILE_EXT = '.slayout';
  MEASUREMENT_FILE_MEMBER = 'measurementFile';
  // How often edits are tried on a file that keeps changing
  CHANGE_TRIES = 3;
  // How many names are tried for a copy: each is a request
  NAME_TRIES = 100;
  // A layout or a drape, with for each source a pattern, its set and one of
  // the source's own, and the body's set
  OPENED_MAX_FILES = 3 * SOURCES_MAX_ITEMS + 2;
  // In place of a path outside the storage that ends in no name
  NO_FILE_NAME = 'missing';

type
  TFetchedFile = record
    Path, Text, Version: string;
  end;

  TFetchedFiles = array of TFetchedFile;

procedure AddText(var List: TStringArray; const Text: string);
var
  Known: string;
begin
  for Known in List do
    if Known = Text then
      Exit;
  Insert(Text, List, Length(List));
end;

function NewCloudDocument(const Account: TCloudAccount; const Path: string; const Version: string): TCloudDocument;
begin
  Result := Default(TCloudDocument);
  Result.Home := CloudHome(Account.Origin, Account.User, Path);
  Result.Version := Version;
end;

function NamedFiles(const Path, Text: string): TStringArray;
var
  Root: TJSONObject;
  Named: TStringArray;
  Err: string;

  procedure AddMember(Data: TJSONData; const Member: string);
  var
    Value: string;
  begin
    if (Data is TJSONObject) and GetJSONString(TJSONObject(Data), Member, Value) and (Value <> '') then
      AddText(Named, Value);
  end;

var
  Sources: TJSONData;
  Index: integer;
  Extension: string;
begin
  Named := nil;
  Extension := LowerCase(ExtractFileExt(Path));
  // One that cannot be read names nothing: opening it says why
  if (Extension <> MEASUREMENT_FILE_EXT) and ParseJSONObject(Text, Root, Err) then
  try
    if Extension = PATTERN_FILE_EXT then
      AddMember(Root, MEASUREMENT_FILE_MEMBER)
    else if (Extension = LAYOUT_FILE_EXT) or (Extension = DRAPE_EXTENSION) then
    begin
      Sources := Root.Find('sources');
      if Sources is TJSONArray then
        // One with more is not opened
        for Index := 0 to Min(Sources.Count, SOURCES_MAX_ITEMS) - 1 do
        begin
          AddMember(Sources.Items[Index], 'pattern');
          AddMember(Sources.Items[Index], MEASUREMENT_FILE_MEMBER);
        end;
      AddMember(Root.Find('body'), MEASUREMENT_FILE_MEMBER);
    end;
  finally
    FreeAndNil(Root);
  end;
  Result := Named;
end;

function CloudFolderOf(const Path: string): string;
begin
  Result := Copy(Path, 1, Path.LastIndexOf('/'));
end;

function CloudPathIn(const Folder, FileName: string): string;
begin
  Result := FileName;
  if Folder <> '' then
    Result := Folder + '/' + FileName;
end;

function ResolveNamedFile(const Path, FileName: string; out Resolved: string): boolean;
var
  Parts: TStringArray;
  Part: string;
begin
  Resolved := '';
  if FileName.StartsWith('/') then
    Exit(False);
  Parts := Path.Split(['/']);
  SetLength(Parts, Length(Parts) - 1);
  for Part in FileName.Split(['/']) do
    if Part = '..' then
    begin
      if Length(Parts) = 0 then
        Exit(False);
      SetLength(Parts, Length(Parts) - 1);
    end
    else if Part <> '.' then
      Insert(Part, Parts, Length(Parts));
  Resolved := string.Join('/', Parts);
  // Refuses the rest, as C:\sets\a.slm
  Result := IsStoragePath(Resolved);
end;

// Text, the file at Path, with each file it names outside the user's storage
// named plainly, so it is looked for beside it. The apps read the working copy
// by the paths in it, so those could otherwise lead to any file on this
// computer, which a save would offer to send. Whatever kind Path says it is,
// as another file may name it as a pattern.
function KeepNamesInside(const Path, Text: string): string;
var
  Root: TJSONObject;
  Changed: boolean;
  Err: string;

  procedure CheckMember(Data: TJSONData; const Member: string);
  var
    Value, Resolved: string;
  begin
    if not (Data is TJSONObject) or not GetJSONString(TJSONObject(Data), Member, Value) or (Value = '') or
      ResolveNamedFile(Path, Value, Resolved) then
      Exit;
    Value := Copy(Value, LastDelimiter('/\:', Value) + 1, Length(Value));
    if not IsStoragePath(Value) then
      Value := NO_FILE_NAME;
    TJSONObject(Data).Strings[Member] := Value;
    Changed := True;
  end;

var
  Sources: TJSONData;
  Index: integer;
begin
  Result := Text;
  // One that cannot be read here cannot be opened either
  if not ParseJSONObject(Text, Root, Err) then
    Exit;
  try
    Changed := False;
    CheckMember(Root, MEASUREMENT_FILE_MEMBER);
    CheckMember(Root.Find('body'), MEASUREMENT_FILE_MEMBER);
    Sources := Root.Find('sources');
    if Sources is TJSONArray then
      for Index := 0 to Sources.Count - 1 do
      begin
        CheckMember(Sources.Items[Index], 'pattern');
        CheckMember(Sources.Items[Index], MEASUREMENT_FILE_MEMBER);
      end;
    if Changed then
      Result := JSONToText(Root);
  finally
    FreeAndNil(Root);
  end;
end;

constructor TCloudSession.Create(AFiles: TCloudFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FClient := TStorageClient.Create(Default(THostInfo), '');
end;

destructor TCloudSession.Destroy;
begin
  FreeAndNil(FClient);
  inherited Destroy;
end;

procedure TCloudSession.Abort;
begin
  FClient.Abort;
end;

procedure TCloudSession.Reset;
begin
  FClient.Reset;
end;

// Answer, with a key the host no longer takes removed and the account forgotten
function TCloudSession.Checked(Answer: THostAnswer): THostAnswer;
begin
  Result := Answer;
  if Answer <> haSignedOut then
    Exit;
  if FKey <> '' then
    DropRefusedKey(FAccount.Origin, FKey);
  FKey := '';
  FAccount.User := '';
end;

function TCloudSession.Connect(out ErrorMessage: string): THostAnswer;
var
  Origin, Key: string;
  Info: THostInfo;
begin
  if not HostOrigin(FAddress, Origin, ErrorMessage) then
  begin
    FAccount := Default(TCloudAccount);
    FKey := '';
    Exit(haRefused);
  end;
  // Each time, as another app may have signed in or out
  if not ReadHostKey(Origin, Key, ErrorMessage) then
    Exit(haRefused);
  if (Key <> '') and (Key = FKey) and (Origin = FAccount.Origin) and (FAccount.User <> '') then
    Exit(haDone);
  FAccount := Default(TCloudAccount);
  FAccount.Origin := Origin;
  FKey := Key;
  if Key = '' then
  begin
    ErrorMessage := rsAccountSignedOut;
    Exit(haSignedOut);
  end;
  Result := FClient.Find(Origin, Info, ErrorMessage);
  if Result <> haDone then
    Exit;
  FAccount.StorageName := Info.StorageName;
  FAccount.ManageUrl := Info.ManageUrl;
  FClient.Host := Info;
  FClient.Key := Key;
  Result := Checked(FClient.Session(Info, Key, FAccount.User, ErrorMessage));
end;

function TCloudSession.List(const Folder: string; out Listing: TStorageListing; out ErrorMessage: string): THostAnswer;
begin
  Listing := Default(TStorageListing);
  Result := Connect(ErrorMessage);
  if Result = haDone then
    Result := Checked(FClient.List(Folder, Listing, ErrorMessage));
end;

function TCloudSession.Open(const Path: string; out Opened: TCloudOpened; out ErrorMessage: string): THostAnswer;
var
  Fetched: TFetchedFiles;
  Next: TFetchedFile;
  Wanted, Gone: TStringArray;
  Index: integer;
  LocalFile, KindName, Unused: string;
  MaxBytes: integer;

// The files the one just read names, to read in turn
  procedure AddNamed(const Reader: TFetchedFile);
  var
    FileName, Resolved: string;
  begin
    for FileName in NamedFiles(Reader.Path, Reader.Text) do
      if not ResolveNamedFile(Reader.Path, FileName, Resolved) then
        AddText(Opened.Missing, FileName)
      else if not StorageFileLimit(Resolved, MaxBytes, KindName) or not CanKeepHere(Resolved, Unused) then
        AddText(Opened.Missing, Resolved)
      else
        AddText(Wanted, Resolved);
  end;

begin
  Opened := Default(TCloudOpened);
  Fetched := nil;
  Gone := nil;
  Result := Connect(ErrorMessage);
  if Result <> haDone then
    Exit;
  if not CanKeepHere(Path, ErrorMessage) then
    Exit(haRefused);
  Wanted := [Path];
  // Grows as each names others
  Index := 0;
  while Index < Length(Wanted) do
  begin
    Next.Path := Wanted[Index];
    Result := Checked(FClient.Get(Next.Path, Next.Text, Next.Version, ErrorMessage));
    if (Result = haMissing) and (Index > 0) then
    begin
      AddText(Opened.Missing, Next.Path);
      AddText(Gone, Next.Path);
    end
    else if Result <> haDone then
    begin
      Opened := Default(TCloudOpened);
      Exit;
    end
    else
    begin
      Next.Text := KeepNamesInside(Next.Path, Next.Text);
      Insert(Next, Fetched, Length(Fetched));
      AddNamed(Next);
      if Length(Wanted) > OPENED_MAX_FILES then
      begin
        Opened := Default(TCloudOpened);
        ErrorMessage := Format(rsCloudTooManyFiles, [Path, OPENED_MAX_FILES]);
        Exit(haRefused);
      end;
    end;
    Inc(Index);
  end;
  Result := haDone;
  // One an earlier opening left would be taken for the file
  for Next.Path in Gone do
    FFiles.Remove(CloudHome(FAccount.Origin, FAccount.User, Next.Path));
  // The file itself last, once those it names are there
  for Index := High(Fetched) downto 0 do
    if not FFiles.Write(CloudHome(FAccount.Origin, FAccount.User, Fetched[Index].Path), Fetched[Index].Text,
      Fetched[Index].Version, LocalFile, ErrorMessage) then
    begin
      Opened := Default(TCloudOpened);
      Exit(haRefused);
    end;
  ErrorMessage := '';
  Opened.Document := NewCloudDocument(FAccount, Path, Fetched[0].Version);
  Opened.Document.LocalFile := LocalFile;
  Opened.Text := Fetched[0].Text;
end;

// Never to another person's storage by itself
function TCloudSession.OtherUser(const Home: TCloudHome; out ErrorMessage: string): boolean;
begin
  Result := (Home.Origin <> FAccount.Origin) or (Home.User <> FAccount.User);
  if Result then
    ErrorMessage := Format(rsCloudOtherUser, [Home.Path, Home.User, Home.Origin]);
end;

function HasHash(const Hashes, Hash: string): boolean;
begin
  Result := (Hash <> '') and (Pos(' ' + Hash + ' ', ' ' + Hashes + ' ') > 0);
end;

function AddHash(const Hashes, Hash: string): string;
begin
  if HasHash(Hashes, Hash) then
    Result := Hashes
  else
    Result := Trim(Hashes + ' ' + Hash);
end;

// After a save with no answer: whether the cloud took it. haDone when that is
// known; Saved when it has the very text Hash is of, to be saved now.
function TCloudSession.SettleUnsure(var Document: TCloudDocument; const Hash: string; out Saved: boolean;
  out ErrorMessage: string): THostAnswer;
var
  Text, Version, Found, KindName: string;
  MaxBytes: integer;
begin
  Saved := False;
  ErrorMessage := '';
  // One the apps never read, as a fit view: the version alone protects it
  if (Document.UnsureHash = '') or not StorageFileLimit(Document.Home.Path, MaxBytes, KindName) then
  begin
    Document.UnsureHash := '';
    Exit(haDone);
  end;
  Result := Checked(FClient.Get(Document.Home.Path, Text, Version, ErrorMessage));
  if Result = haMissing then
    Result := haDone
  else if Result = haDone then
  begin
    if not TextHash(Text, Found, ErrorMessage) then
      Exit(haRefused);
    if HasHash(Document.UnsureHash, Found) then
    begin
      Document.Version := Version;
      Saved := Found = Hash;
    end;
  end;
  if Result = haDone then
  begin
    Document.UnsureHash := '';
    ErrorMessage := '';
  end;
end;

function TCloudSession.Save(var Document: TCloudDocument; const Text: string; out Restored: boolean;
  out ErrorMessage: string): THostAnswer;
var
  Hash, Err, KindName: string;
  Saved: TStorageSave;
  Already: boolean;
  MaxBytes: integer;
begin
  Restored := False;
  Result := Connect(ErrorMessage);
  if Result <> haDone then
    Exit;
  Result := haRefused;
  if OtherUser(Document.Home, ErrorMessage) or not CanKeepHere(Document.Home.Path, ErrorMessage) or not TextHash(Text, Hash, ErrorMessage) then
    Exit;
  Result := SettleUnsure(Document, Hash, Already, ErrorMessage);
  if Result <> haDone then
    Exit;
  if not Already then
  begin
    Result := Checked(FClient.Put(Document.Home.Path, Text, Document.Version, Saved, ErrorMessage));
    if Saved.Unsure then
      Document.UnsureHash := Hash;
    if Result <> haDone then
      Exit;
    Document.Version := Saved.Version;
    Restored := Saved.Restored;
  end;
  if StorageFileLimit(Document.Home.Path, MaxBytes, KindName) and not FFiles.Write(Document.Home, Text, Document.Version,
    Document.LocalFile, Err) then
  begin
    // Rather than one with the text from before
    FFiles.Remove(Document.Home);
    ErrorMessage := Format(rsCloudCopyNotKept, [FAccount.StorageName, Err]);
  end;
end;

function TCloudSession.LookAt(const Path, Text: string; out Place: TCloudPlace; out ErrorMessage: string): THostAnswer;

  function StateOf(const APath: string; out State: TCloudPlaceState): THostAnswer;
  var
    There, Version: string;
  begin
    State := cpFree;
    Result := Checked(FClient.Get(APath, There, Version, ErrorMessage));
    if Result = haMissing then
      Result := haDone
    else if Result = haDone then
      if There = Text then
        State := cpSameText
      else
        State := cpOtherText;
  end;

var
  CopyState: TCloudPlaceState;
  Number: integer;
begin
  Place := Default(TCloudPlace);
  Place.Path := Path;
  Result := Connect(ErrorMessage);
  if Result <> haDone then
    Exit;
  if not CanKeepHere(Path, ErrorMessage) then
    Exit(haRefused);
  Result := StateOf(Path, Place.State);
  if (Result = haDone) and (Place.State = cpOtherText) then
  begin
    Number := 1;
    repeat
      Inc(Number);
      Place.CopyPath := NumberedFileName(Path, Number);
      Result := StateOf(Place.CopyPath, CopyState);
    until (Result <> haDone) or (CopyState <> cpOtherText) or (Number > NAME_TRIES);
    if (Result = haDone) and (CopyState = cpOtherText) then
    begin
      ErrorMessage := Format(rsCloudNoFreeName, [Path, FAccount.StorageName]);
      Exit(haRefused);
    end;
    Place.CopyIsThere := CopyState = cpSameText;
  end;
  if Result = haDone then
    ErrorMessage := '';
end;

function TCloudSession.ChangeSet(var Change: TCloudSetChange; out ErrorMessage: string): THostAnswer;
var
  Document: TCloudDocument;
  Before: string;
  Restored: boolean;
  Tries: integer;
begin
  Result := Connect(ErrorMessage);
  if Result <> haDone then
    Exit;
  if OtherUser(Change.Home, ErrorMessage) then
    Exit(haRefused);
  Document := NewCloudDocument(FAccount, Change.Home.Path);
  Tries := 0;
  repeat
    Inc(Tries);
    Result := Checked(FClient.Get(Change.Home.Path, Before, Document.Version, ErrorMessage));
    if Result <> haDone then
      Exit;
    if not ChangeMeasurementsInText(Before, Change.Edits, Change.Changes, Change.Text, ErrorMessage, Change.Size) then
      Exit(haRefused);
    Result := Save(Document, Change.Text, Restored, ErrorMessage);
  until (Result <> haChanged) or (Tries = CHANGE_TRIES);
end;

end.
