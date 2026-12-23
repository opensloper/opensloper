// Files on the user's machine through the browser's File System Access API,
// where the browser has it (Chromium-based ones): a pattern or layout opened
// from a file saves back to it, and the files it names are found beside it from a
// folder the user grants once, which the browser keeps (IndexedDB holds the
// folder's handle, never the files). Elsewhere the app falls back to
// uploading and downloading. Nothing leaves the machine. It is the storage
// the apps use where the browser has the API (storage.ts).
import { allRecords, FOLDERS_STORE, putRecord } from './browserStore.ts';
import type { CopiesResult, FileAt, FileKind, Found, Storage, StoredFile, WriteResult } from './storage.ts';
import { STRINGS } from './strings.ts';

// The pickers and permissions, which the DOM library does not declare yet
interface PickerType {
  description: string;
  accept: Record<string, string[]>;
}

interface PickerOptions {
  id?: string;
  startIn?: FileSystemHandle;
  types?: PickerType[];
}

interface FilePickers {
  showOpenFilePicker(options: PickerOptions & { multiple?: boolean }): Promise<FileSystemFileHandle[]>;
  showSaveFilePicker(options: PickerOptions & { suggestedName?: string }): Promise<FileSystemFileHandle>;
  showDirectoryPicker(options: PickerOptions & { mode?: 'read' | 'readwrite' }): Promise<FileSystemDirectoryHandle>;
}

type AccessMode = 'read' | 'readwrite';

interface PermissionMethods {
  queryPermission?(descriptor: { mode: AccessMode }): Promise<PermissionState>;
  requestPermission?(descriptor: { mode: AccessMode }): Promise<PermissionState>;
}

export const PATTERN_EXTENSION = '.sloper';
export const MEASUREMENTS_EXTENSION = '.slm';
export const LAYOUT_EXTENSION = '.slayout';
// A fit view's extension has two parts, so a name is matched on its end, not split at its last dot
export const FIT_VIEW_EXTENSION = '.fitview.json';
const PATTERN_TYPE = (): PickerType => ({
  description: STRINGS.patternFiles,
  accept: { 'application/json': [PATTERN_EXTENSION] },
});
const MEASUREMENTS_TYPE = (): PickerType => ({
  description: STRINGS.measurementFiles,
  accept: { 'application/json': [MEASUREMENTS_EXTENSION] },
});
const LAYOUT_TYPE = (): PickerType => ({
  description: STRINGS.layoutFileType,
  accept: { 'application/json': [LAYOUT_EXTENSION] },
});
// Any JSON, as the viewer's own file input takes, since a fit view renamed is still one
const FIT_VIEW_TYPE = (): PickerType => ({
  description: STRINGS.drapeViewFileType,
  accept: { 'application/json': ['.json'] },
});
// The pickers remember the folder last used under these
const PATTERNS_ID = 'patterns';
const MEASUREMENTS_ID = 'measurements';
const FIT_VIEWS_ID = 'fit-views';

function isFilePickers(value: object): value is FilePickers {
  return ['showOpenFilePicker', 'showSaveFilePicker', 'showDirectoryPicker'].every(
    (name) => typeof Reflect.get(value, name) === 'function',
  );
}

function pickers(): FilePickers | undefined {
  return isFilePickers(window) ? window : undefined;
}

// The file as a handle on the machine, or undefined for one in another storage
function handleOf(file: StoredFile | undefined): FileSystemFileHandle | undefined {
  return file instanceof FileSystemFileHandle ? file : undefined;
}

// Where a picker starts: beside the file, when it is on the machine
function startAt(file: StoredFile | undefined): { startIn?: FileSystemHandle } {
  const handle = handleOf(file);
  return handle === undefined ? {} : { startIn: handle };
}

// A file only another storage holds, given to this one
function notHere(): Error {
  return new Error('Not a file on this computer');
}

// True where files can be opened and saved in place
export function hasFileAccess(): boolean {
  return pickers() !== undefined;
}

// A picker the user closed is no error
function cancelled(error: unknown): boolean {
  return error instanceof DOMException && error.name === 'AbortError';
}

async function permission(handle: FileSystemHandle, mode: AccessMode, ask: boolean): Promise<boolean> {
  const methods = handle as FileSystemHandle & PermissionMethods;
  if (methods.queryPermission === undefined) {
    return true;
  }
  if ((await methods.queryPermission({ mode })) === 'granted') {
    return true;
  }
  if (!ask || methods.requestPermission === undefined) {
    return false;
  }
  try {
    return (await methods.requestPermission({ mode })) === 'granted';
  } catch {
    // Asking needs a click the user has just made
    return false;
  }
}

// The parts of a path recorded with /, from a folder: undefined when it leaves the top
export function walkPath(from: string[], path: string): string[] | undefined {
  const parts = [...from];
  for (const part of path.split('/')) {
    if (part === '..') {
      if (parts.length === 0) {
        return undefined;
      }
      parts.pop();
    } else if (part !== '' && part !== '.') {
      parts.push(part);
    }
  }
  return parts;
}

// The path from one file to another, as a pattern records its measurement file
export function relativePath(fromFile: readonly string[], toFile: readonly string[]): string {
  const fromFolder = fromFile.slice(0, -1);
  let shared = 0;
  while (shared < fromFolder.length && shared < toFile.length - 1 && fromFolder[shared] === toFile[shared]) {
    shared++;
  }
  return [...fromFolder.slice(shared).map(() => '..'), ...toFile.slice(shared)].join('/');
}

async function fileAt(folder: FileSystemDirectoryHandle, parts: string[]): Promise<FileSystemFileHandle | undefined> {
  const name = parts.at(-1);
  if (name === undefined) {
    return undefined;
  }
  try {
    let at = folder;
    for (const part of parts.slice(0, -1)) {
      // One folder after another, as the path goes
      // oxlint-disable-next-line no-await-in-loop
      at = await at.getDirectoryHandle(part);
    }
    return await at.getFileHandle(name);
  } catch {
    return undefined;
  }
}

async function storedFolders(): Promise<FileSystemDirectoryHandle[]> {
  return (await allRecords(FOLDERS_STORE)).filter((item) => item instanceof FileSystemDirectoryHandle);
}

export class FileAccess implements Storage {
  private readonly pickers: FilePickers;
  // Kept here too, should the browser's storage be closed to the page
  private folders: FileSystemDirectoryHandle[] = [];
  private loaded = false;

  private constructor(filePickers: FilePickers) {
    this.pickers = filePickers;
  }

  // Undefined where the browser has no File System Access
  static create(): FileAccess | undefined {
    const found = pickers();
    return found === undefined ? undefined : new FileAccess(found);
  }

  get computer(): Storage {
    return this;
  }

  readonly cloud = undefined;

  cloudFile(): undefined {
    return undefined;
  }

  nameOf(file: StoredFile): string {
    return 'name' in file ? file.name : '';
  }

  async read(file: StoredFile): Promise<File> {
    const handle = handleOf(file);
    if (handle === undefined) {
      throw notHere();
    }
    return handle.getFile();
  }

  async same(a: StoredFile, b: StoredFile): Promise<boolean> {
    const first = handleOf(a);
    const second = handleOf(b);
    return first !== undefined && second !== undefined && first.isSameEntry(second);
  }

  // A pattern, with its measurement file if the user picks that too; empty when cancelled
  async openPattern(startIn: StoredFile | undefined): Promise<FileSystemFileHandle[]> {
    try {
      return await this.pickers.showOpenFilePicker({
        id: PATTERNS_ID,
        multiple: true,
        types: [PATTERN_TYPE(), MEASUREMENTS_TYPE()],
        ...startAt(startIn),
      });
    } catch (error: unknown) {
      if (cancelled(error)) {
        return [];
      }
      throw error;
    }
  }

  // A layout with its patterns and measurement files, or patterns to start
  // one, as the Publish app's Open takes them; empty when cancelled
  async openLayout(startIn: StoredFile | undefined): Promise<FileSystemFileHandle[]> {
    return this.openMany([LAYOUT_TYPE(), PATTERN_TYPE(), MEASUREMENTS_TYPE()], startIn);
  }

  // Patterns, or measurement files, to add to a layout; empty when cancelled
  async openSources(
    kind: 'pattern' | 'measurements',
    startIn: StoredFile | undefined,
  ): Promise<FileSystemFileHandle[]> {
    return kind === 'pattern'
      ? this.openMany([PATTERN_TYPE(), MEASUREMENTS_TYPE()], startIn)
      : this.openMany([MEASUREMENTS_TYPE()], startIn);
  }

  private async openMany(types: PickerType[], startIn: StoredFile | undefined): Promise<FileSystemFileHandle[]> {
    try {
      return await this.pickers.showOpenFilePicker({
        id: PATTERNS_ID,
        multiple: true,
        types,
        ...startAt(startIn),
      });
    } catch (error: unknown) {
      if (cancelled(error)) {
        return [];
      }
      throw error;
    }
  }

  // Another pattern, to import its variables; undefined when cancelled
  async openOtherPattern(startIn: StoredFile | undefined): Promise<FileSystemFileHandle | undefined> {
    try {
      const [handle] = await this.pickers.showOpenFilePicker({
        id: PATTERNS_ID,
        types: [PATTERN_TYPE()],
        ...startAt(startIn),
      });
      return handle;
    } catch (error: unknown) {
      if (cancelled(error)) {
        return undefined;
      }
      throw error;
    }
  }

  // A measurement file, starting beside the pattern
  async openMeasurements(startIn: StoredFile | undefined): Promise<FileSystemFileHandle | undefined> {
    try {
      const [handle] = await this.pickers.showOpenFilePicker({
        id: MEASUREMENTS_ID,
        types: [MEASUREMENTS_TYPE()],
        ...startAt(startIn),
      });
      return handle;
    } catch (error: unknown) {
      if (cancelled(error)) {
        return undefined;
      }
      throw error;
    }
  }

  // A fit view; undefined when cancelled
  async openFitView(startIn: StoredFile | undefined): Promise<FileSystemFileHandle | undefined> {
    try {
      const [handle] = await this.pickers.showOpenFilePicker({
        id: FIT_VIEWS_ID,
        types: [FIT_VIEW_TYPE()],
        ...startAt(startIn),
      });
      return handle;
    } catch (error: unknown) {
      if (cancelled(error)) {
        return undefined;
      }
      throw error;
    }
  }

  // Where to save a new file; undefined when cancelled
  async chooseSave(
    suggestedName: string,
    kind: FileKind,
    startIn: StoredFile | undefined,
  ): Promise<FileSystemFileHandle | undefined> {
    const types = { pattern: PATTERN_TYPE(), measurements: MEASUREMENTS_TYPE(), layout: LAYOUT_TYPE() };
    try {
      return await this.pickers.showSaveFilePicker({
        id: kind === 'measurements' ? MEASUREMENTS_ID : PATTERNS_ID,
        suggestedName,
        types: [types[kind]],
        ...startAt(startIn),
      });
    } catch (error: unknown) {
      if (cancelled(error)) {
        return undefined;
      }
      throw error;
    }
  }

  // Asks for a folder that holds the pattern and its measurements, which is
  // remembered; false when cancelled
  async grantFolder(startIn: StoredFile | undefined): Promise<boolean> {
    let folder: FileSystemDirectoryHandle;
    try {
      folder = await this.pickers.showDirectoryPicker({
        id: PATTERNS_ID,
        mode: 'readwrite',
        ...startAt(startIn),
      });
    } catch (error: unknown) {
      if (cancelled(error)) {
        return false;
      }
      throw error;
    }
    await this.loadFolders();
    if (!(await this.isKnown(folder))) {
      this.folders.push(folder);
      try {
        await putRecord(FOLDERS_STORE, folder);
      } catch {
        // Kept for this visit only
      }
    }
    return true;
  }

  // Only cloud storage has the host's pages
  manageAddress(): undefined {
    return undefined;
  }

  // Only cloud storage holds files by path
  async fileAt(): Promise<FileAt> {
    return Promise.resolve({ problem: 'none' });
  }

  // The file a pattern records, by its path from the pattern, in a granted
  // folder that holds the pattern. Ask lets it ask for leave to read a
  // folder, which needs a click the user has just made.
  async findBeside(from: StoredFile, path: string, ask: boolean): Promise<Found> {
    const pattern = handleOf(from);
    if (pattern === undefined) {
      return { file: undefined, needsLeave: false };
    }
    await this.loadFolders();
    let needsLeave = false;
    for (const folder of this.folders) {
      // One folder after another: each may ask the user
      // oxlint-disable-next-line no-await-in-loop
      const place = await this.placeIn(folder, pattern);
      if (place === undefined) {
        continue;
      }
      // oxlint-disable-next-line no-await-in-loop
      if (!(await permission(folder, 'readwrite', ask))) {
        needsLeave = true;
        continue;
      }
      const parts = walkPath(place.slice(0, -1), path);
      // oxlint-disable-next-line no-await-in-loop
      const file = parts === undefined ? undefined : await fileAt(folder, parts);
      if (file !== undefined) {
        return { file, needsLeave: false };
      }
    }
    return { file: undefined, needsLeave };
  }

  // The user chooses where files go on the machine
  placeFor(): undefined {
    return undefined;
  }

  // The path from the pattern to a file, when a granted folder holds both
  async pathBetween(from: StoredFile, to: StoredFile): Promise<string | undefined> {
    const pattern = handleOf(from);
    const file = handleOf(to);
    if (pattern === undefined || file === undefined) {
      return undefined;
    }
    await this.loadFolders();
    for (const folder of this.folders) {
      // oxlint-disable-next-line no-await-in-loop
      const [fromPlace, toPlace] = await Promise.all([this.placeIn(folder, pattern), this.placeIn(folder, file)]);
      if (fromPlace !== undefined && toPlace !== undefined) {
        return relativePath(fromPlace, toPlace);
      }
    }
    return undefined;
  }

  // Writes the file, asking for leave first: call it while the user's click
  // counts. A file on the machine is written as it is; what changed on disk
  // since it was opened is for the app to check, as the desktop's file
  // watching does.
  async write(file: StoredFile, text: string): Promise<WriteResult> {
    const handle = handleOf(file);
    if (handle === undefined) {
      throw notHere();
    }
    if (!(await permission(handle, 'readwrite', true))) {
      return { written: false, reason: 'refused' };
    }
    const stream = await handle.createWritable();
    await stream.write(text);
    await stream.close();
    return { written: true, file: handle };
  }

  // The folder is one granted before that holds the file, else one the user
  // chooses, which may be a folder over it. Nothing is written until every
  // name has been looked at.
  async writeBeside(
    file: StoredFile,
    texts: () => Promise<ReadonlyMap<string, string>>,
    replace: (names: string[]) => boolean,
  ): Promise<CopiesResult> {
    const handle = handleOf(file);
    if (handle === undefined) {
      throw notHere();
    }
    let folder = await this.folderOf(handle);
    if (folder === undefined) {
      if (!(await this.grantFolder(handle))) {
        return 'cancelled';
      }
      folder = await this.folderOf(handle);
      if (folder === undefined) {
        return 'elsewhere';
      }
    }
    const toWrite: [name: string, text: string][] = [];
    const others: string[] = [];
    for (const [name, text] of await texts()) {
      // oxlint-disable-next-line no-await-in-loop
      const there = await fileAt(folder, [name]);
      // oxlint-disable-next-line no-await-in-loop
      const textThere = there === undefined ? undefined : await (await there.getFile()).text();
      if (textThere !== text) {
        toWrite.push([name, text]);
        if (textThere !== undefined) {
          others.push(name);
        }
      }
    }
    if (others.length > 0 && !replace(others)) {
      return 'kept';
    }
    for (const [name, text] of toWrite) {
      // One after another, so a failure stops the rest
      // oxlint-disable-next-line no-await-in-loop
      const stream = await (await folder.getFileHandle(name, { create: true })).createWritable();
      // oxlint-disable-next-line no-await-in-loop
      await stream.write(text);
      // oxlint-disable-next-line no-await-in-loop
      await stream.close();
    }
    return 'done';
  }

  // The folder the file is in, when a granted folder holds it and may be
  // written, asking for leave
  private async folderOf(file: FileSystemFileHandle): Promise<FileSystemDirectoryHandle | undefined> {
    await this.loadFolders();
    for (const granted of this.folders) {
      // One folder after another: each may ask the user
      // oxlint-disable-next-line no-await-in-loop
      const place = await this.placeIn(granted, file);
      // oxlint-disable-next-line no-await-in-loop
      if (place !== undefined && (await permission(granted, 'readwrite', true))) {
        let folder = granted;
        for (const part of place.slice(0, -1)) {
          // oxlint-disable-next-line no-await-in-loop
          folder = await folder.getDirectoryHandle(part);
        }
        return folder;
      }
    }
    return undefined;
  }

  // Asks for leave to write the file while the user's click counts; false when refused
  async mayWrite(file: StoredFile): Promise<boolean> {
    const handle = handleOf(file);
    return handle !== undefined && permission(handle, 'readwrite', true);
  }

  private async placeIn(folder: FileSystemDirectoryHandle, handle: FileSystemHandle): Promise<string[] | undefined> {
    try {
      return (await folder.resolve(handle)) ?? undefined;
    } catch {
      return undefined;
    }
  }

  private async isKnown(folder: FileSystemDirectoryHandle): Promise<boolean> {
    for (const known of this.folders) {
      // oxlint-disable-next-line no-await-in-loop
      if (await known.isSameEntry(folder)) {
        return true;
      }
    }
    return false;
  }

  private async loadFolders(): Promise<void> {
    if (this.loaded) {
      return;
    }
    this.loaded = true;
    try {
      this.folders = [...(await storedFolders()), ...this.folders];
    } catch {
      // Browser storage closed to the page: folders last for this visit
    }
  }
}
