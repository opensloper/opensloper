// Hands files from one web app to another opened for them, as the desktop's
// apps pass their files when one starts another (Publish…, Edit in
// Measurements App). The app giving them opens the other's page in a new tab
// while the click counts, with HANDOFF_PARAM in its address; that page says
// it is ready, and is sent the files: each one's name, its text, and, where
// there is a storage (storage.ts), the file it holds, so the app opened saves
// to the same files. Both pages share the site, so nothing leaves the browser.
// An app that saves a measurement set says so to the others (announceSaved),
// so the design app takes the set again, as the desktop's watches its file.
import type { StoredFile } from './storage.ts';

// The address's parameter that says files are on their way
const HANDOFF_PARAM = 'handoff';
const READY = 'opensloper-handoff-ready';
const FILES = 'opensloper-handoff-files';
// How long each side waits for the other: a page's first load can be slow
const SEND_WAIT_MS = 120_000;
const RECEIVE_WAIT_MS = 30_000;

export interface HandedFile {
  name: string;
  text: string;
  handle: StoredFile | undefined;
}

// The files handed over, and the link the giving app knows them by, which
// the app opened passes back when it saves them
export interface Handoff {
  files: HandedFile[];
  link: string;
}

interface FilesMessage extends Handoff {
  type: typeof FILES;
}

// A measurement set saved: its name, text, and handle where there is one,
// with the link it was handed over with, or ''
export interface SavedSet {
  name: string;
  text: string;
  handle: StoredFile | undefined;
  link: string;
}

const SAVED_CHANNEL = 'opensloper-saved-sets';

function isSavedSet(data: unknown): data is SavedSet {
  return typeof data === 'object' && data !== null && 'name' in data && 'text' in data && 'link' in data;
}

// Tells the site's other pages that a set was saved
export function announceSaved(saved: SavedSet): void {
  const channel = new BroadcastChannel(SAVED_CHANNEL);
  channel.postMessage(saved);
  channel.close();
}

// Calls Saved for each set another page saves
export function listenForSaved(saved: (set: SavedSet) => void): void {
  const channel = new BroadcastChannel(SAVED_CHANNEL);
  channel.addEventListener('message', (event: MessageEvent) => {
    const data: unknown = event.data;
    if (isSavedSet(data)) {
      saved(data);
    }
  });
}

// A link for files handed over, unlikely to repeat
export function newLink(): string {
  return crypto.randomUUID();
}

function isFilesMessage(data: unknown): data is FilesMessage {
  return (
    typeof data === 'object' &&
    data !== null &&
    'type' in data &&
    data.type === FILES &&
    'files' in data &&
    'link' in data
  );
}

// The window that opened this one, which instanceof cannot tell, as it
// belongs to another page
function isWindow(value: unknown): value is Window {
  return (
    typeof value === 'object' && value !== null && 'postMessage' in value && typeof value.postMessage === 'function'
  );
}

// Opens the app at Address in a new tab and sends it Files once it is ready,
// known by Link; false when the browser blocked the tab. Call it while a click counts.
export function openAppWith(address: URL, files: () => Promise<HandedFile[]>, link = ''): boolean {
  const target = new URL(address);
  target.searchParams.set(HANDOFF_PARAM, '1');
  const tab = window.open(target, '_blank');
  if (tab === null) {
    return false;
  }
  // Gathered while the page loads
  const gathered = files();
  const listener = (event: MessageEvent): void => {
    if (event.source !== tab || event.origin !== window.location.origin || event.data !== READY) {
      return;
    }
    stop();
    gathered
      .then((handed) => {
        const message: FilesMessage = { type: FILES, files: handed, link };
        tab.postMessage(message, window.location.origin);
        return undefined;
      })
      .catch((error: unknown) => {
        console.warn('files not handed over', error);
      });
  };
  const timer = window.setTimeout(() => {
    stop();
  }, SEND_WAIT_MS);
  const stop = (): void => {
    window.clearTimeout(timer);
    window.removeEventListener('message', listener);
  };
  window.addEventListener('message', listener);
  return true;
}

// The files the app that opened this page hands it, or undefined when it was
// not opened for them or they did not come; the address loses the parameter,
// so reloading the page does not wait again
export async function receiveHandedFiles(): Promise<Handoff | undefined> {
  const address = new URL(window.location.href);
  if (!address.searchParams.has(HANDOFF_PARAM)) {
    return undefined;
  }
  address.searchParams.delete(HANDOFF_PARAM);
  window.history.replaceState(window.history.state, '', address);
  const openerWindow: unknown = window.opener;
  if (!isWindow(openerWindow)) {
    return undefined;
  }
  return new Promise((resolve) => {
    const listener = (event: MessageEvent): void => {
      if (event.source !== openerWindow || event.origin !== window.location.origin || !isFilesMessage(event.data)) {
        return;
      }
      stop();
      resolve({ files: event.data.files, link: event.data.link });
    };
    const timer = window.setTimeout(() => {
      stop();
      resolve(undefined);
    }, RECEIVE_WAIT_MS);
    const stop = (): void => {
      window.clearTimeout(timer);
      window.removeEventListener('message', listener);
    };
    window.addEventListener('message', listener);
    openerWindow.postMessage(READY, window.location.origin);
  });
}
