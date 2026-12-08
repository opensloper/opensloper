// Where the web apps open and save files: the storage interface the apps
// call for Open, Save, Save as and finding the files a pattern or layout
// names, so they need not know where files are kept. The user's machine,
// through File System Access (FileAccess in fileAccess.ts), is the one
// storage for now; a storage server a host offers is to follow (issue #331,
// documents/design/web-version.md). Without a storage the apps upload and
// download files instead.
import { FileAccess } from './fileAccess.ts';
import { STRINGS } from './strings.ts';

// A file a storage holds, as the apps keep it to save to again. It is cloned
// into IndexedDB with the work in progress and handed between the apps'
// tabs, so it must survive structured cloning. The apps never look inside:
// they ask the storage for its name and contents.
export type StoredFile = FileSystemFileHandle;

export type FileKind = 'pattern' | 'measurements' | 'layout';

// What a write did: written gives the file as it now is, to save to next
// time; refused, the storage did not let the page write it; changed, the
// file has changed since it was opened, so writing would lose that change
export type WriteResult = { written: true; file: StoredFile } | { written: false; reason: 'refused' | 'changed' };

// What a search for a file a pattern or layout names found: the file, or
// whether a place that may hold it needs the user's leave to be read, which
// asking again, while a click counts, can give
export interface Found {
  file: StoredFile | undefined;
  needsLeave: boolean;
}

export interface Storage {
  // The file's name, with its extension, as the title and messages show it
  nameOf(file: StoredFile): string;
  // The file's contents, named
  read(file: StoredFile): Promise<File>;
  // Whether two are the same file
  same(a: StoredFile, b: StoredFile): Promise<boolean>;

  // The pickers, each starting beside startIn where it can. Each gives what
  // the user chose, empty or undefined when cancelled.
  // A pattern, with its measurement file if the user picks that too
  openPattern(startIn: StoredFile | undefined): Promise<StoredFile[]>;
  // A layout with its patterns and measurement files, or patterns to start one
  openLayout(startIn: StoredFile | undefined): Promise<StoredFile[]>;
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
  // The path from one file to another, as a pattern records its measurement
  // file, when the storage knows where both are
  pathBetween(from: StoredFile, to: StoredFile): Promise<string | undefined>;
  // Asks the user for a place that holds the file and those it names, so
  // findBeside can look there; false when cancelled
  grantFolder(startIn: StoredFile | undefined): Promise<boolean>;
}

// The storage the browser offers, or undefined, when files are uploaded and downloaded
export function createStorage(): Storage | undefined {
  return FileAccess.create();
}

// What the status bar says when a write was not done
export function writeFailed(reason: 'refused' | 'changed', name: string): string {
  return reason === 'refused' ? STRINGS.writeRefused(name) : STRINGS.fileChanged(name);
}
