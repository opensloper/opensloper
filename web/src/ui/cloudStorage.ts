// Cloud storage on a storage server the host offers, as the storage the apps
// open and save through (storage.ts). The host turns it on with storage.json
// beside the app's page, which names the storage API's address on the same
// origin, so the site's own sign-in and cookies serve it and the page's
// connect-src 'self' allows it. The API is in documents/design/web-version.md
// (A storage server). Files on the user's machine stay a click away, in the
// cloud storage dialog, through the machine's own storage. The apps name no
// particular service.
import { baseName } from './download.ts';
import { LAYOUT_EXTENSION, MEASUREMENTS_EXTENSION, PATTERN_EXTENSION, relativePath, walkPath } from './fileAccess.ts';
import { pathFor, type CloudChoice, type CloudHost } from './cloudBrowser.ts';
import { CloudDialog } from './cloudDialog.ts';
import {
  isCloudFile,
  type ComputerStorage,
  type CopiesResult,
  type FileAt,
  type FileKind,
  type Found,
  type CloudFile,
  type Storage,
  type StoredFile,
  type WriteResult,
} from './storage.ts';
import { STRINGS } from './strings.ts';

const CONFIG_FILE = 'storage.json';
// How long the app waits for it as it opens before starting without cloud storage
const CONFIG_TIMEOUT_MS = 5000;
const EXTENSIONS: Record<FileKind, string> = {
  pattern: PATTERN_EXTENSION,
  measurements: MEASUREMENTS_EXTENSION,
  layout: LAYOUT_EXTENSION,
};

// A path from the top of a disk, as a pattern records its measurement file
// before it has a file of its own, or one Windows wrote: it names nothing in cloud storage
const DISK_PATH = /^\/|[\\:]/u;

// A request the server refused, with its status
class RequestError extends Error {
  readonly status: number;

  constructor(status: number) {
    super(String(status));
    this.status = status;
  }
}

export interface CloudConfig {
  // The storage API's address, ending in /
  api: URL;
  // What the apps call cloud storage
  name: string;
  // The page that signs the user in
  signIn: URL;
  // The host's page for the user's files, when it has one
  manage: URL | undefined;
  // Where the host gives the user's settings, when it keeps them (userSettings.ts)
  settings: URL | undefined;
  // The assistant API's address, ending in /, when the host has one
  // (documents/design/claude-through-a-host.md)
  assistant: URL | undefined;
}

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function text(value: unknown): string | undefined {
  return typeof value === 'string' ? value : undefined;
}

// An address on the page's own origin, or undefined
function sameOrigin(address: unknown): URL | undefined {
  if (typeof address !== 'string' || address === '') {
    return undefined;
  }
  try {
    const url = new URL(address, window.location.href);
    return url.origin === window.location.origin ? url : undefined;
  } catch {
    return undefined;
  }
}

// The assistant API's address, with nothing after the / its requests are added to
function assistantAddress(value: unknown): URL | undefined {
  const url = sameOrigin(value);
  return url !== undefined && url.pathname.endsWith('/') && !/[?#]/u.test(url.href) ? url : undefined;
}

// The host's storage.json, read once for the page
let cloudConfig: Promise<CloudConfig | undefined> | undefined;

// The host's storage.json, or undefined when it offers no cloud storage: the
// build's own, {}, or none, or one that cannot be read (as offline) or names
// another origin, or one not all there within CONFIG_TIMEOUT_MS, so a stalled
// host never keeps the app from opening. Read once, as the storage and the
// settings both need it.
export async function readCloudConfig(): Promise<CloudConfig | undefined> {
  cloudConfig ??= fetchCloudConfig();
  return cloudConfig;
}

async function fetchCloudConfig(): Promise<CloudConfig | undefined> {
  let data: unknown;
  try {
    const response = await fetch(CONFIG_FILE, {
      cache: 'no-store',
      credentials: 'same-origin',
      // Covers reading the body too
      signal: AbortSignal.timeout(CONFIG_TIMEOUT_MS),
    });
    if (!response.ok) {
      return undefined;
    }
    data = await response.json();
  } catch {
    return undefined;
  }
  if (!isObject(data)) {
    return undefined;
  }
  const api = sameOrigin(data.api);
  const signIn = sameOrigin(data.signIn);
  const name = text(data.name);
  if (api === undefined || signIn === undefined || name === undefined || !api.pathname.endsWith('/')) {
    return undefined;
  }
  // Optional, and left out when they name another origin
  const manage = sameOrigin(data.manage);
  const settings = sameOrigin(data.settings);
  return { api, name, signIn, manage, settings, assistant: assistantAddress(data.assistant) };
}

export type Session = { state: 'in'; user: string } | { state: 'out' } | { state: 'unreachable' };

export interface ListedFile {
  name: string;
  path: string;
  version: string;
}

export interface Listing {
  folders: string[];
  files: ListedFile[];
}

// A file as the API gives it
export interface FileText {
  path: string;
  version: string;
  text: string;
}

// A write done says whether it put back a file no longer there (moved,
// renamed or deleted). One refused gives, with a 409, the file's current
// version, or null when its folder is gone too.
type PutAnswer =
  | { ok: true; version: string; restored: boolean }
  | {
      ok: false;
      status: number;
      error: string | undefined;
      message: string | undefined;
      current: string | null | undefined;
    };

// The version a 409's current gives, null for none, undefined when it says nothing
function currentVersion(data: unknown): string | null | undefined {
  if (!isObject(data) || !('current' in data)) {
    return undefined;
  }
  return isObject(data.current) ? (text(data.current.version) ?? null) : null;
}

// The storage API's requests (documents/design/web-version.md)
export class CloudClient {
  private readonly api: URL;
  private csrfToken: string | undefined;

  constructor(api: URL) {
    this.api = api;
  }

  // What a request that changes something sends, once session has given it
  get token(): string | undefined {
    return this.csrfToken;
  }

  async session(): Promise<Session> {
    let response: Response;
    try {
      response = await this.request('GET', 'session');
    } catch {
      return { state: 'unreachable' };
    }
    if (response.status === 401) {
      this.csrfToken = undefined;
      return { state: 'out' };
    }
    const data: unknown = response.ok ? await response.json().catch(() => undefined) : undefined;
    const user = isObject(data) ? text(data.user) : undefined;
    const token = isObject(data) ? text(data.csrfToken) : undefined;
    if (user === undefined || token === undefined) {
      return { state: 'unreachable' };
    }
    this.csrfToken = token;
    return { state: 'in', user };
  }

  // The folder's folders and files; throws when it cannot be listed
  async list(folder: string): Promise<Listing> {
    const response = await this.request('GET', 'files', { folder });
    if (!response.ok) {
      throw new Error(`${response.status}`);
    }
    const data: unknown = await response.json();
    const folders =
      isObject(data) && Array.isArray(data.folders) ? data.folders.filter((each) => typeof each === 'string') : [];
    const files: ListedFile[] = [];
    if (isObject(data) && Array.isArray(data.files)) {
      for (const each of data.files) {
        if (isObject(each)) {
          const name = text(each.name);
          const path = text(each.path);
          const version = text(each.version);
          if (name !== undefined && path !== undefined && version !== undefined) {
            files.push({ name, path, version });
          }
        }
      }
    }
    return { folders, files };
  }

  // The file, at the version given or the latest; undefined when there is none
  async get(path: string, version?: string): Promise<FileText | undefined> {
    const response = await this.request('GET', 'file', version === undefined ? { path } : { path, version });
    if (response.status === 404) {
      return undefined;
    }
    if (!response.ok) {
      throw new RequestError(response.status);
    }
    const data: unknown = await response.json();
    const gotVersion = isObject(data) ? text(data.version) : undefined;
    const gotText = isObject(data) ? text(data.text) : undefined;
    if (gotVersion === undefined || gotText === undefined) {
      throw new Error('a file with no version or text');
    }
    return { path, version: gotVersion, text: gotText };
  }

  async put(path: string, body: string, baseVersion: string | null): Promise<PutAnswer> {
    if (this.csrfToken === undefined) {
      await this.session();
    }
    const response = await this.request('PUT', 'file', undefined, { path, text: body, baseVersion });
    const data: unknown = await response.json().catch(() => undefined);
    if (response.ok) {
      const version = isObject(data) ? text(data.version) : undefined;
      if (version !== undefined) {
        return { ok: true, version, restored: isObject(data) && data.restored === true };
      }
    }
    return {
      ok: false,
      status: response.status,
      error: isObject(data) ? text(data.error) : undefined,
      message: isObject(data) ? text(data.message) : undefined,
      current: currentVersion(data),
    };
  }

  private async request(
    method: string,
    endpoint: string,
    query?: Record<string, string>,
    body?: unknown,
  ): Promise<Response> {
    const url = new URL(endpoint, this.api);
    for (const [key, value] of Object.entries(query ?? {})) {
      url.searchParams.set(key, value);
    }
    const headers: Record<string, string> = { Accept: 'application/json' };
    if (body !== undefined) {
      headers['Content-Type'] = 'application/json';
    }
    if (method !== 'GET' && this.csrfToken !== undefined) {
      headers['X-CSRFToken'] = this.csrfToken;
    }
    return fetch(url, {
      method,
      headers,
      credentials: 'same-origin',
      cache: 'no-store',
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
    });
  }
}

function folderOf(path: string): string {
  return path.split('/').slice(0, -1).join('/');
}

function cloudFile(path: string, version: string | null): CloudFile {
  return { storage: 'cloud', path, name: baseName(path), version };
}

export class CloudStorage implements Storage {
  private readonly client: CloudClient;
  readonly cloud: CloudHost;
  private readonly local: ComputerStorage;
  private readonly dialog: CloudDialog;
  // The folder last opened from or saved to, where the dialog starts next
  private folder = '';
  // Texts read or written, by path and version, so a file just picked is not fetched twice
  private readonly texts = new Map<string, string>();
  // The host's page that signs the user in
  private readonly signIn: URL;

  constructor(config: CloudConfig, local: ComputerStorage) {
    this.signIn = config.signIn;
    this.client = new CloudClient(config.api);
    this.local = local;
    this.cloud = {
      client: this.client,
      name: config.name,
      signIn: config.signIn,
      manage: config.manage,
      assistant: config.assistant,
    };
    this.dialog = new CloudDialog(this.cloud);
  }

  get computer(): ComputerStorage {
    return this.local;
  }

  cloudFile(choice: CloudChoice): StoredFile {
    this.folder = folderOf(choice.path);
    return cloudFile(choice.path, choice.version);
  }

  async latest(choice: CloudChoice): Promise<StoredFile> {
    const got = await this.client.get(choice.path);
    if (got === undefined) {
      throw new Error(STRINGS.cloudMissing(baseName(choice.path)));
    }
    this.folder = folderOf(got.path);
    this.texts.set(`${got.path}\n${got.version}`, got.text);
    return cloudFile(got.path, got.version);
  }

  nameOf(file: StoredFile): string {
    return isCloudFile(file) ? file.name : this.local.nameOf(file);
  }

  async read(file: StoredFile): Promise<File> {
    if (!isCloudFile(file)) {
      return this.local.read(file);
    }
    const key = `${file.path}\n${file.version ?? ''}`;
    let body = this.texts.get(key);
    if (body === undefined) {
      const got = await this.client.get(file.path, file.version ?? undefined);
      if (got === undefined) {
        throw new Error(STRINGS.cloudMissing(file.name));
      }
      body = got.text;
    }
    return new File([body], file.name);
  }

  async same(a: StoredFile, b: StoredFile): Promise<boolean> {
    if (isCloudFile(a) || isCloudFile(b)) {
      return isCloudFile(a) && isCloudFile(b) && a.path === b.path;
    }
    return this.local.same(a, b);
  }

  async openSources(kind: 'pattern' | 'measurements', startIn: StoredFile | undefined): Promise<StoredFile[]> {
    return this.openOne([EXTENSIONS[kind]], startIn, async (local) => this.local.openSources(kind, local));
  }

  async openOtherPattern(startIn: StoredFile | undefined): Promise<StoredFile | undefined> {
    const [file] = await this.openOne([PATTERN_EXTENSION], startIn, async (local) => {
      const chosen = await this.local.openOtherPattern(local);
      return chosen === undefined ? [] : [chosen];
    });
    return file;
  }

  async openMeasurements(startIn: StoredFile | undefined): Promise<StoredFile | undefined> {
    const [file] = await this.openOne([MEASUREMENTS_EXTENSION], startIn, async (local) => {
      const chosen = await this.local.openMeasurements(local);
      return chosen === undefined ? [] : [chosen];
    });
    return file;
  }

  async chooseSave(
    suggestedName: string,
    kind: FileKind,
    startIn: StoredFile | undefined,
  ): Promise<StoredFile | undefined> {
    const choice = await this.dialog.save(suggestedName, EXTENSIONS[kind], this.startFolder(startIn));
    if (choice === 'local') {
      return this.local.chooseSave(suggestedName, kind, isCloudFile(startIn) ? undefined : startIn);
    }
    if (choice === undefined) {
      return undefined;
    }
    this.folder = folderOf(choice.path);
    return cloudFile(choice.path, choice.version);
  }

  // The server says whether it takes the file when it is written
  async mayWrite(file: StoredFile): Promise<boolean> {
    return isCloudFile(file) ? true : this.local.mayWrite(file);
  }

  async write(file: StoredFile, body: string): Promise<WriteResult> {
    if (!isCloudFile(file)) {
      return this.local.write(file, body);
    }
    let answer: PutAnswer;
    try {
      answer = await this.client.put(file.path, body, file.version);
    } catch (error: unknown) {
      console.error(error);
      return { written: false, reason: 'refused', message: STRINGS.cloudNotReached(file.name) };
    }
    if (answer.ok) {
      this.texts.set(`${file.path}\n${answer.version}`, body);
      return { written: true, file: cloudFile(file.path, answer.version), putBack: answer.restored };
    }
    // Changed or restored on the host's pages, or gone with its folder
    if (answer.status === 409) {
      if (answer.current === null) {
        return { written: false, reason: 'gone' };
      }
      return answer.current === undefined
        ? { written: false, reason: 'changed' }
        : { written: false, reason: 'changed', current: cloudFile(file.path, answer.current) };
    }
    if (answer.status === 401) {
      return { written: false, reason: 'refused', message: STRINGS.cloudSignedOut(file.name) };
    }
    // In trouble with nothing to say of it, as a proxy whose server is down
    if (answer.status >= 500 && answer.message === undefined) {
      return { written: false, reason: 'refused', message: STRINGS.cloudNotReached(file.name) };
    }
    return { written: false, reason: 'refused', ...(answer.message === undefined ? {} : { message: answer.message }) };
  }

  // In cloud storage the file is at its path from the one that names it, as on disk
  async findBeside(from: StoredFile, path: string, ask: boolean): Promise<Found> {
    if (!isCloudFile(from)) {
      return this.local.findBeside(from, path, ask);
    }
    const parts = walkPath(from.path.split('/').slice(0, -1), path);
    if (parts === undefined) {
      return { file: undefined, needsLeave: false };
    }
    try {
      const got = await this.client.get(parts.join('/'));
      if (got === undefined) {
        return { file: undefined, needsLeave: false };
      }
      this.texts.set(`${got.path}\n${got.version}`, got.text);
      return { file: cloudFile(got.path, got.version), needsLeave: false };
    } catch (error: unknown) {
      const name = baseName(path);
      const signedOut = error instanceof RequestError && error.status === 401;
      return {
        file: undefined,
        needsLeave: false,
        problem: signedOut ? STRINGS.cloudSetSignedOut(name) : STRINGS.cloudSetUnreachable(name),
      };
    }
  }

  placeFor(from: StoredFile, path: string): StoredFile | undefined {
    if (!isCloudFile(from)) {
      return undefined;
    }
    const folder = from.path.split('/').slice(0, -1);
    const parts = DISK_PATH.test(path) ? undefined : walkPath(folder, path);
    return cloudFile((parts ?? [...folder, path.split(/[\\/]/u).at(-1) ?? path]).join('/'), null);
  }

  async pathBetween(from: StoredFile, to: StoredFile): Promise<string | undefined> {
    if (isCloudFile(from) || isCloudFile(to)) {
      return isCloudFile(from) && isCloudFile(to) ? relativePath(from.path.split('/'), to.path.split('/')) : undefined;
    }
    return this.local.pathBetween(from, to);
  }

  // The path comes from a link, so one that breaks the rules of paths is
  // taken as missing, never asked for
  async fileAt(path: string): Promise<FileAt> {
    if (pathFor('', path, '') !== path) {
      return { problem: 'missing' };
    }
    try {
      const got = await this.client.get(path);
      if (got === undefined) {
        return { problem: 'missing' };
      }
      this.texts.set(`${got.path}\n${got.version}`, got.text);
      return { file: cloudFile(got.path, got.version) };
    } catch (error: unknown) {
      return error instanceof RequestError && error.status === 401
        ? { problem: 'signedOut', signIn: this.signIn }
        : { problem: 'unreachable' };
    }
  }

  // Cloud storage needs no folder granted: what a file names is found by its path
  async grantFolder(startIn: StoredFile | undefined): Promise<boolean> {
    return isCloudFile(startIn) ? true : this.local.grantFolder(startIn);
  }

  // Only for a file on this computer: in cloud storage each copy is written where placeFor says
  async writeBeside(
    file: StoredFile,
    texts: () => Promise<ReadonlyMap<string, string>>,
    replace: (names: string[]) => boolean,
  ): Promise<CopiesResult> {
    return this.local.writeBeside(file, texts, replace);
  }

  private startFolder(startIn: StoredFile | undefined): string {
    return isCloudFile(startIn) ? folderOf(startIn.path) : this.folder;
  }

  // The dialog, for one file in cloud storage or files on this computer
  private async openOne(
    extensions: string[],
    startIn: StoredFile | undefined,
    local: (startIn: StoredFile | undefined) => Promise<StoredFile[]>,
  ): Promise<StoredFile[]> {
    const choice = await this.dialog.open(extensions, this.startFolder(startIn));
    if (choice === 'local') {
      return local(isCloudFile(startIn) ? undefined : startIn);
    }
    if (choice === undefined) {
      return [];
    }
    this.folder = folderOf(choice.path);
    return [cloudFile(choice.path, choice.version)];
  }
}
