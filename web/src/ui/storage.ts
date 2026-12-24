// Where the web apps open and save files: the storage interface the apps
// call for Open, Save, Save as and finding the files a pattern or layout
// names, so they need not know where files are kept (issue #331,
// documents/design/web-version.md):
// - the user's machine, through File System Access (FileAccess in
//   fileAccess.ts), where the browser has it;
// - cloud storage on a storage server the host offers with storage.json beside
//   the app (CloudStorage in cloudStorage.ts), with the user's machine
//   still a click away; where the browser has no File System Access, that is
//   uploading and downloading (BrowserFiles in browserFiles.ts);
// - neither: no storage, and the apps upload and download files themselves.
import type { CloudChoice, CloudHost } from './cloudBrowser.ts';
import { BrowserFiles } from './browserFiles.ts';
import { FileAccess } from './fileAccess.ts';
import { CloudStorage, readCloudConfig } from './cloudStorage.ts';
import { STRINGS } from './strings.ts';

// A file in cloud storage: its path from the top of cloud storage, with /, its name,
// and the version it was read or written at (null for one not yet written)
export interface CloudFile {
  storage: 'cloud';
  path: string;
  name: string;
  version: string | null;
}

// A file uploaded, or to be downloaded, where the browser has no File System
// Access: its name, and its contents once there are some
export interface BrowserFile {
  storage: 'browser';
  name: string;
  file: File | undefined;
}

// A file a storage holds, as the apps keep it to save to again. It is cloned
// into IndexedDB with the work in progress and handed between the apps'
// tabs, so it must survive structured cloning. The apps never look inside:
// they ask the storage for its name and contents.
export type StoredFile = FileSystemFileHandle | CloudFile | BrowserFile;

export function isCloudFile(file: StoredFile | undefined): file is CloudFile {
  return file !== undefined && 'storage' in file && file.storage === 'cloud';
}

export function isBrowserFile(file: StoredFile | undefined): file is BrowserFile {
  return file !== undefined && 'storage' in file && file.storage === 'browser';
}

export type FileKind = 'pattern' | 'measurements' | 'layout';

// What a write did: written gives the file as it now is, to save to next
// time, with putBack when it was no longer there, as when it was moved,
// renamed or deleted on the host's pages, and was made again; refused, the
// storage did not take it, with the reason it gave where there is one;
// changed, the file has changed since it was opened, so writing would lose
// that change, with the file as it now is where the storage knows it
// (current); gone, neither the file nor its folder is there any more
export type WriteResult =
  | { written: true; file: StoredFile; putBack?: boolean }
  | { written: false; reason: 'refused' | 'changed' | 'gone'; message?: string; current?: StoredFile };

export type WriteDone = Extract<WriteResult, { written: true }>;

export type WriteFailure = Extract<WriteResult, { written: false }>;

// What a search for a file a pattern or layout names found: the file, or
// whether a place that may hold it needs the user's leave to be read, which
// asking again, while a click counts, can give
export interface Found {
  file: StoredFile | undefined;
  needsLeave: boolean;
  // Why the storage could not look, in words, as when signed out; the file may be there
  problem?: string;
}

// The file at a path in cloud storage, as a link to it names it, or why it
// was not got: no cloud storage on this host, no such file, signed out (with
// the host's sign-in page), or the server not reached
export type FileAt =
  { file: StoredFile } | { problem: 'none' | 'missing' | 'unreachable' } | { problem: 'signedOut'; signIn: URL };

// What writing copies beside a file did: done, or not at all, as the user
// closed the picker, chose a folder that does not hold the file
// (elsewhere), or would not have the files there replaced (kept)
export type CopiesResult = 'done' | 'cancelled' | 'elsewhere' | 'kept';

export interface Storage {
  // The storage for this computer alone, which the toolbar's Open and Save
  // use: itself, or the one cloud storage has beside it
  readonly computer: ComputerStorage;
  // Cloud storage as the host offers it, for the Files tab
  readonly cloud: CloudHost | undefined;
  // The file in cloud storage the user chose to save to there
  cloudFile(choice: CloudChoice): StoredFile | undefined;
  // The file in cloud storage the user chose to open there, at the version it
  // is now at, which may be later than when its folder was listed
  latest(choice: CloudChoice): Promise<StoredFile | undefined>;
  // The file's name, with its extension, as the title and messages show it
  nameOf(file: StoredFile): string;
  // The file's contents, named
  read(file: StoredFile): Promise<File>;
  // Whether two are the same file
  same(a: StoredFile, b: StoredFile): Promise<boolean>;

  // The pickers, each starting beside startIn where it can. Each gives what
  // the user chose, empty or undefined when cancelled.
  // Patterns, or measurement files, to add to a layout
  openSources(kind: 'pattern' | 'measurements', startIn: StoredFile | undefined): Promise<StoredFile[]>;
  // Another pattern, to import its variables
  openOtherPattern(startIn: StoredFile | undefined): Promise<StoredFile | undefined>;
  // A measurement file
  openMeasurements(startIn: StoredFile | undefined): Promise<StoredFile | undefined>;
  // Where to save a new file
  chooseSave(suggestedName: string, kind: FileKind, startIn: StoredFile | undefined): Promise<StoredFile | undefined>;

  // Asks for leave to write the file, while the user's click counts; false when refused
  mayWrite(file: StoredFile): Promise<boolean>;
  // Writes the file. Call it while the user's click counts, as it may ask for leave.
  write(file: StoredFile, text: string): Promise<WriteResult>;

  // The file a pattern or layout records, by its path from that file (with
  // /). Ask lets it ask for leave to read, which needs a click the user has
  // just made.
  findBeside(from: StoredFile, path: string, ask: boolean): Promise<Found>;
  // Where a file a pattern records at the path goes, when it is not there:
  // at the path, or beside the pattern when the path leads out of the
  // storage. Undefined where only the user can say, as on the machine.
  placeFor(from: StoredFile, path: string): StoredFile | undefined;
  // The path from one file to another, as a pattern records its measurement
  // file, when the storage knows where both are
  pathBetween(from: StoredFile, to: StoredFile): Promise<string | undefined>;
  // Asks the user for a place that holds the file and those it names, so
  // findBeside can look there; false when cancelled
  grantFolder(startIn: StoredFile | undefined): Promise<boolean>;
  // Writes copies of files, by their names, in the folder of a file on this
  // computer, which the user may be asked for, so call it while a click
  // counts. The texts are asked for once there is a folder. Replace is asked,
  // with their names, when other files of those names are there. Without File
  // System Access they are downloaded.
  writeBeside(
    file: StoredFile,
    texts: () => Promise<ReadonlyMap<string, string>>,
    replace: (names: string[]) => boolean,
  ): Promise<CopiesResult>;
  // The file at the path in cloud storage, at its latest version, as a link
  // to the app names it (?open=)
  fileAt(path: string): Promise<FileAt>;
}

// This computer's files, where the toolbar's Open chooses what the app
// opens; in cloud storage the Files tab does
export interface ComputerStorage extends Storage {
  // A pattern, with its measurement file if the user picks that too
  openPattern(startIn: StoredFile | undefined): Promise<StoredFile[]>;
  // A layout with its patterns and measurement files, or patterns to start one
  openLayout(startIn: StoredFile | undefined): Promise<StoredFile[]>;
}

// The storage for this page: the host's cloud storage when it offers one, with the
// machine beside it, else the machine where the browser has File System
// Access, else undefined, when files are uploaded and downloaded
export async function createStorage(): Promise<Storage | undefined> {
  const local = FileAccess.create();
  const config = await readCloudConfig();
  if (config === undefined) {
    return local;
  }
  return new CloudStorage(config, local ?? new BrowserFiles());
}

// What the status bar says when the file open was saved where it was
export function savedText(result: { putBack?: boolean }, name: string): string {
  return result.putBack === true ? STRINGS.savedPutBack(name) : STRINGS.saved(name);
}

// What the status bar says when a write was not done
export function writeFailed(
  result: { reason: 'refused' | 'changed' | 'gone'; message?: string },
  name: string,
): string {
  if (result.reason === 'changed') {
    return STRINGS.fileChanged(name);
  }
  if (result.reason === 'gone') {
    return STRINGS.fileGone(name);
  }
  return result.message ?? STRINGS.writeRefused(name);
}

// What a save of the file open says when it was not done, with the buttons
// that help: Save as for a file changed on the host's pages or gone with its
// folder, and Open that version for one changed there, as it now is
export function saveFailed(
  result: WriteFailure,
  name: string,
  saveAs: () => void,
  openCurrent: (file: StoredFile) => void,
): { text: string; actions: [caption: string, action: () => void][] } {
  const current = result.current;
  if (result.reason === 'gone') {
    return { text: STRINGS.fileGone(name), actions: [[STRINGS.saveAs, saveAs]] };
  }
  if (result.reason === 'changed' && current !== undefined) {
    return {
      text: STRINGS.fileChangedThere(name),
      actions: [
        [
          STRINGS.openThatVersion,
          () => {
            openCurrent(current);
          },
        ],
        [STRINGS.saveAs, saveAs],
      ],
    };
  }
  return { text: writeFailed(result, name), actions: [] };
}
