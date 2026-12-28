// A stand-in for a storage server, for the browser tests: the storage API of
// documents/design/web-version.md (A storage server) over files kept in
// memory, with storage.json beside the app. It is just enough to drive the
// apps' cloud storage (src/ui/cloudStorage.ts) through every answer the API
// gives, with the rule that a pattern or layout names only files in its own
// folder; a host's real server is not part of this repository.
import type { IncomingMessage, ServerResponse } from 'node:http';

const API = '/api/storage/';
// Where the host gives the user's settings, when storage.json names it
export const SETTINGS = '/api/settings/';
const SIGN_IN = '/sign-in/';
const CSRF_TOKEN = 'test-csrf-token';

interface Version {
  version: string;
  text: string;
}

export class FakeCloud {
  signedIn = true;
  // The host's page for the user's files, which storage.json names when given
  manage: string | undefined;
  // The user's settings as the host gives them, by SETTINGS when storage.json
  // names it: the text and the status, 401 when signed out
  settings: string | undefined;
  settingsStatus = 200;
  // The assistant API's address, which storage.json names when given (fakeAssistant.ts)
  assistant: string | undefined;
  // Whether storage.json is answered, or held open as by a stalled host
  configAnswered = true;
  // How the settings are answered: at once, never, or as an endless stream
  settingsAnswer: 'once' | 'never' | 'endless' = 'once';
  // The paths whose reads fail, as when the server is in trouble
  readonly broken = new Set<string>();
  // The paths whose writes the server refuses, with its message, as when a plan is full
  readonly refused = new Map<string, string>();
  // Whether a write is answered, or its connection dropped, as by a server gone
  writesAnswered = true;
  // Every request, as METHOD path?query, for the tests to look over
  readonly requests: string[] = [];
  private readonly files = new Map<string, Version[]>();
  // The folders deleted: one a file was only moved or deleted from is still there
  private readonly goneFolders = new Set<string>();
  private next = 1;

  // Puts a file in cloud storage as another client would, as a new version
  write(path: string, text: string): string {
    const version = `v${String(this.next++)}`;
    this.files.set(path, [...(this.files.get(path) ?? []), { version, text }]);
    this.goneFolders.delete(folderOf(path));
    return version;
  }

  // Deletes the file, as the host's pages would
  remove(path: string): void {
    this.files.delete(path);
  }

  // Deletes the folder and the files in it, as the host's pages would
  removeFolder(folder: string): void {
    for (const path of this.files.keys()) {
      if (folderOf(path) === folder) {
        this.files.delete(path);
      }
    }
    this.goneFolders.add(folder);
  }

  // Moves the file and its versions, as the host's pages would
  move(from: string, to: string): void {
    const versions = this.files.get(from);
    if (versions !== undefined) {
      this.files.set(to, versions);
      this.files.delete(from);
    }
  }

  read(path: string): string | undefined {
    return this.files.get(path)?.at(-1)?.text;
  }

  versions(path: string): number {
    return this.files.get(path)?.length ?? 0;
  }

  // For serveApp: storage.json and the API; false for anything else
  readonly handle = (request: IncomingMessage, response: ServerResponse): boolean => {
    const url = new URL(request.url ?? '/', 'http://x');
    if (url.pathname.endsWith('/storage.json')) {
      if (!this.configAnswered) {
        // Held open until the page gives up on it
        response.writeHead(200, { 'Content-Type': 'application/json' });
        return true;
      }
      send(response, 200, {
        api: API,
        name: 'Test Cloud',
        signIn: SIGN_IN,
        ...(this.manage === undefined ? {} : { manage: this.manage }),
        ...(this.settings === undefined ? {} : { settings: SETTINGS }),
        ...(this.assistant === undefined ? {} : { assistant: this.assistant }),
      });
      return true;
    }
    if (url.pathname === SETTINGS) {
      this.requests.push(`${request.method ?? ''} settings`);
      if (this.settingsAnswer === 'never') {
        // Held open until the page gives up on it
        response.writeHead(200, { 'Content-Type': 'application/json' });
        return true;
      }
      if (this.settingsAnswer === 'endless') {
        response.writeHead(200, { 'Content-Type': 'application/json' });
        const chunk = ' '.repeat(64 * 1024);
        const more = (): void => {
          if (!response.destroyed && response.write(chunk)) {
            setImmediate(more);
          }
        };
        response.on('drain', more);
        more();
        return true;
      }
      const status = this.signedIn ? this.settingsStatus : 401;
      response.writeHead(status, { 'Content-Type': 'application/json' });
      response.end(status === 200 ? (this.settings ?? '') : JSON.stringify({ error: 'refused', message: 'Refused' }));
      return true;
    }
    if (!url.pathname.startsWith(API)) {
      return false;
    }
    this.requests.push(`${request.method ?? ''} ${url.pathname.slice(API.length)}${url.search}`);
    let body = '';
    request.on('data', (chunk: Buffer) => {
      body += chunk.toString();
    });
    request.on('end', () => {
      if (request.method === 'PUT' && !this.writesAnswered) {
        request.socket.destroy();
        return;
      }
      this.answer(request.method ?? 'GET', url, request.headers['x-csrftoken'], body, response);
    });
    return true;
  };

  private answer(method: string, url: URL, token: unknown, body: string, response: ServerResponse): void {
    const endpoint = url.pathname.slice(API.length);
    if (!this.signedIn) {
      send(response, 401, { error: 'signed-out', message: 'Not signed in' });
      return;
    }
    if (method !== 'GET' && token !== CSRF_TOKEN) {
      send(response, 403, { error: 'csrf', message: 'No CSRF token' });
      return;
    }
    const path = url.searchParams.get('path') ?? '';
    if (method === 'GET' && endpoint === 'session') {
      send(response, 200, { user: 'tester@example.com', csrfToken: CSRF_TOKEN });
    } else if (method === 'GET' && endpoint === 'files') {
      const folder = url.searchParams.get('folder') ?? '';
      if (this.goneFolders.has(folder)) {
        send(response, 404, { error: 'not-found', message: `No ${folder}` });
      } else {
        send(response, 200, this.list(folder));
      }
    } else if (method === 'GET' && endpoint === 'file') {
      if (this.broken.has(path)) {
        send(response, 500, { error: 'broken', message: 'In trouble' });
        return;
      }
      const wanted = url.searchParams.get('version');
      const versions = this.files.get(path) ?? [];
      const found = wanted === null ? versions.at(-1) : versions.find((each) => each.version === wanted);
      if (found === undefined) {
        send(response, 404, { error: 'not-found', message: `No ${path}` });
      } else {
        send(response, 200, { path, version: found.version, modified: '2026-12-08T00:00:00Z', text: found.text });
      }
    } else if (method === 'PUT' && endpoint === 'file') {
      const put = putBody(body);
      if (put === undefined) {
        send(response, 400, { error: 'bad-request', message: 'No path, text and baseVersion' });
      } else {
        this.put(put, response);
      }
    } else {
      send(response, 404, { error: 'no-such-request', message: `${method} ${endpoint}` });
    }
  }

  private put(body: { path: string; text: string; baseVersion: string | null }, response: ServerResponse): void {
    const refusal = this.refused.get(body.path);
    if (refusal !== undefined) {
      send(response, 403, { error: 'quota', message: refusal });
      return;
    }
    const latest = this.files.get(body.path)?.at(-1);
    if (body.baseVersion === null && latest !== undefined) {
      send(response, 409, { error: 'exists', message: `${body.path} exists`, current: { version: latest.version } });
      return;
    }
    // Gone, the file is put back while its folder is there
    const restored = body.baseVersion !== null && latest === undefined && !this.goneFolders.has(folderOf(body.path));
    if (body.baseVersion !== null && !restored && latest?.version !== body.baseVersion) {
      send(response, 409, {
        error: 'changed',
        message: 'Changed',
        current: latest === undefined ? null : { version: latest.version },
      });
      return;
    }
    let data: unknown;
    try {
      data = JSON.parse(body.text);
    } catch {
      send(response, 422, { error: 'invalid', message: 'Not an OpenSloper file', problems: [] });
      return;
    }
    const outside = referencesOutside(body.path, data);
    if (outside !== undefined) {
      send(response, 422, { error: 'invalid', message: `${outside} is not in the same folder`, problems: [] });
      return;
    }
    const version = this.write(body.path, body.text);
    send(response, 200, {
      path: body.path,
      version,
      modified: '2026-12-08T00:00:00Z',
      ...(restored ? { restored } : {}),
    });
  }

  private list(folder: string): { folders: string[]; files: { name: string; path: string; version: string }[] } {
    const prefix = folder === '' ? '' : `${folder}/`;
    const folders = new Set<string>();
    const files: { name: string; path: string; version: string }[] = [];
    for (const [path, versions] of this.files) {
      if (!path.startsWith(prefix)) {
        continue;
      }
      const [first, ...rest] = path.slice(prefix.length).split('/');
      if (rest.length > 0) {
        folders.add(first ?? '');
      } else {
        files.push({ name: first ?? '', path, version: versions.at(-1)?.version ?? '' });
      }
    }
    files.sort((a, b) => a.name.localeCompare(b.name));
    // oxlint-disable-next-line unicorn/no-array-sort
    return { folders: [...folders].sort(), files };
  }
}

function folderOf(path: string): string {
  return path.split('/').slice(0, -1).join('/');
}

// The first file a pattern or layout names outside its own folder, by a
// path with a folder in it or from the top of a disk, as a storage server may
// refuse (documents/design/web-version.md, A storage server); undefined when
// there is none
function referencesOutside(path: string, data: unknown): string | undefined {
  if (typeof data !== 'object' || data === null) {
    return undefined;
  }
  const names: unknown[] = [];
  if (path.endsWith('.sloper')) {
    names.push(Reflect.get(data, 'measurementFile'));
  } else if (path.endsWith('.slayout')) {
    const sources: unknown = Reflect.get(data, 'sources');
    for (const source of Array.isArray(sources) ? sources : []) {
      if (typeof source === 'object' && source !== null) {
        names.push(Reflect.get(source, 'pattern'), Reflect.get(source, 'measurementFile'));
      }
    }
  }
  return names.find((name): name is string => typeof name === 'string' && /[/\\:]/u.test(name));
}

function putBody(body: string): { path: string; text: string; baseVersion: string | null } | undefined {
  let data: unknown;
  try {
    data = JSON.parse(body);
  } catch {
    return undefined;
  }
  if (typeof data !== 'object' || data === null) {
    return undefined;
  }
  const path: unknown = Reflect.get(data, 'path');
  const text: unknown = Reflect.get(data, 'text');
  const baseVersion: unknown = Reflect.get(data, 'baseVersion');
  if (
    typeof path !== 'string' ||
    typeof text !== 'string' ||
    (baseVersion !== null && typeof baseVersion !== 'string')
  ) {
    return undefined;
  }
  return { path, text, baseVersion };
}

function send(response: ServerResponse, status: number, data: unknown): void {
  response.writeHead(status, { 'Content-Type': 'application/json' });
  response.end(JSON.stringify(data));
}
