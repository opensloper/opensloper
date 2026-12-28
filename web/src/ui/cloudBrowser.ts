// The folders and files of cloud storage on a storage server
// (cloudStorage.ts), as the cloud storage dialog and the Files tab show
// them: who is signed in, or how to sign in, then a folder's folders and its
// files of the kinds asked for, with Up. It lists; what a file chosen is for
// is its owner's.
import type { CloudClient, Listing } from './cloudStorage.ts';
import { STRINGS } from './strings.ts';

// A file chosen: its path and the version it is at, or null for a new one
export interface CloudChoice {
  path: string;
  version: string | null;
}

// Cloud storage as the host offers it: its storage API, its name, and the
// host's pages that sign the user in and, when it has them, manage the files
export interface CloudHost {
  client: CloudClient;
  name: string;
  signIn: URL;
  manage: URL | undefined;
  // The host's assistant API, when it has one
  assistant: URL | undefined;
}

export interface CloudBrowserEvents {
  // A file clicked
  selected(choice: CloudChoice): void;
  // A file double-clicked
  confirmed(): void;
  // Whether the user turned out to be signed in, and its folder can be listed
  signedIn(signedIn: boolean): void;
}

// Characters a name may not hold, as no file system on the desktop takes them
// oxlint-disable-next-line no-control-regex
const BAD_CHARACTERS = /[\\:*?"<>|\u0000-\u001f]/u;

// The path of a name typed in a folder, which may itself hold folders; undefined when it cannot be one
export function pathFor(folder: string, name: string, extension: string): string | undefined {
  const typed = name.trim();
  const withExtension = typed.toLowerCase().endsWith(extension) ? typed : `${typed}${extension}`;
  const parts = [...(folder === '' ? [] : folder.split('/')), ...withExtension.split('/')];
  const bad = parts.some((part) => part === '' || part === '.' || part === '..' || BAD_CHARACTERS.test(part));
  return typed === '' || bad ? undefined : parts.join('/');
}

// The host's page for the user's files, at the path of a folder or file
export function managePage(manage: URL, path: string): URL {
  const page = new URL(manage);
  page.searchParams.set('path', path);
  return page;
}

export function makeButton(caption: string, className: string, action: () => void): HTMLButtonElement {
  const button = document.createElement('button');
  button.type = 'button';
  button.className = className;
  button.textContent = caption;
  button.addEventListener('click', action);
  return button;
}

// To the host's sign-in page in a new tab, which comes back to the app; hidden until it is wanted
export function signInLink(host: CloudHost): HTMLAnchorElement {
  const link = document.createElement('a');
  link.className = 'cloud-sign-in';
  link.textContent = STRINGS.cloudSignIn;
  link.target = '_blank';
  link.rel = 'noopener';
  link.hidden = true;
  const next = new URL(host.signIn);
  next.searchParams.set('next', window.location.pathname);
  link.href = next.href;
  return link;
}

export class CloudBrowser {
  // Who is signed in, the folder shown and its list, for the owner to place
  readonly who: HTMLElement;
  readonly place: HTMLElement;
  readonly list: HTMLUListElement;
  // Manage files…, at the folder shown; hidden when the host has no pages for it
  readonly manageButton: HTMLButtonElement;
  // The kinds of file listed
  extensions: string[] = [];
  private readonly host: CloudHost;
  private readonly events: CloudBrowserEvents;
  private readonly status: HTMLElement;
  private readonly signInLink: HTMLAnchorElement;
  private readonly retryButton: HTMLButtonElement;
  private readonly upButton: HTMLButtonElement;
  private readonly here: HTMLElement;
  private readonly notes: HTMLElement;
  private shownFolder = '';
  private choice: CloudChoice | undefined;
  // What the list was made from, so the same listing again leaves it be
  private listed = '';
  // Counts the listings asked for, so a slow one never shows over a later one
  private asked = 0;

  // Notes is where the owner shows what went wrong
  constructor(host: CloudHost, notes: HTMLElement, events: CloudBrowserEvents) {
    this.host = host;
    this.notes = notes;
    this.events = events;
    const make = document.createElement.bind(document);
    this.who = make('div');
    this.who.className = 'cloud-who';
    this.status = make('span');
    this.status.className = 'cloud-status';
    this.signInLink = signInLink(host);
    this.retryButton = makeButton(STRINGS.cloudTryAgain, 'cloud-retry', () => {
      this.run(this.refresh());
    });
    this.retryButton.hidden = true;
    this.who.append(this.status, this.signInLink, this.retryButton);
    this.place = make('div');
    this.place.className = 'cloud-path';
    this.upButton = makeButton(STRINGS.cloudUp, 'cloud-up', () => {
      this.run(this.show(this.shownFolder.split('/').slice(0, -1).join('/')));
    });
    this.upButton.title = STRINGS.cloudUpHint;
    this.here = make('span');
    this.place.append(this.upButton, this.here);
    this.list = make('ul');
    this.list.className = 'cloud-list';
    this.list.setAttribute('role', 'listbox');
    // Folders, moving, deleting and earlier versions are the host's pages' job
    this.manageButton = makeButton(STRINGS.cloudManage, 'cloud-manage', () => {
      if (host.manage !== undefined) {
        window.open(managePage(host.manage, this.shownFolder), '_blank', 'noopener');
      }
    });
    this.manageButton.title = STRINGS.cloudManageHint;
    this.manageButton.hidden = host.manage === undefined;
  }

  // The folder shown, or to show at the next refresh
  get folder(): string {
    return this.shownFolder;
  }

  set folder(folder: string) {
    this.shownFolder = folder;
  }

  get selected(): CloudChoice | undefined {
    return this.choice;
  }

  setNotes(message: string): void {
    this.notes.textContent = message;
  }

  // A request that fails is said in the notes
  run(pending: Promise<void>): void {
    pending.catch((error: unknown) => {
      this.setNotes(error instanceof Error ? error.message : String(error));
    });
  }

  // Who is signed in, then the folder
  async refresh(): Promise<void> {
    const turn = ++this.asked;
    this.setNotes('');
    const session = await this.host.client.session();
    if (turn !== this.asked) {
      return;
    }
    this.signInLink.hidden = session.state !== 'out';
    this.retryButton.hidden = session.state === 'in';
    if (session.state === 'in') {
      this.status.textContent = STRINGS.cloudSignedInAs(session.user);
      this.showSignedIn(true);
      await this.show(this.shownFolder);
      return;
    }
    this.status.textContent =
      session.state === 'out' ? STRINGS.cloudSignInAbout(this.host.name) : STRINGS.cloudUnreachable(this.host.name);
    this.showSignedIn(false);
  }

  // As before the first answer: nothing listed, and nobody known to be signed in
  clear(): void {
    this.listed = '';
    this.choice = undefined;
    this.setNotes('');
    this.status.textContent = '';
    this.signInLink.hidden = true;
    this.retryButton.hidden = true;
    this.showSignedIn(false);
  }

  // Where to save under the name typed, in the folder shown: undefined for a
  // name that cannot be one, or when the user keeps the file already there.
  // One is replaced only when the user agrees, from the version it is at.
  async whereToSave(name: string): Promise<CloudChoice | undefined> {
    const path = pathFor(this.shownFolder, name, this.extensions[0] ?? '');
    if (path === undefined) {
      this.setNotes(STRINGS.cloudBadName);
      return undefined;
    }
    const existing = await this.host.client.get(path);
    if (existing !== undefined && !window.confirm(STRINGS.cloudReplace(path.split('/').at(-1) ?? path))) {
      return undefined;
    }
    return { path, version: existing?.version ?? null };
  }

  private showSignedIn(signedIn: boolean): void {
    this.list.hidden = !signedIn;
    this.place.hidden = !signedIn;
    this.events.signedIn(signedIn);
  }

  private async show(folder: string): Promise<void> {
    const turn = ++this.asked;
    let listing: Listing;
    try {
      listing = await this.host.client.list(folder);
    } catch {
      if (turn !== this.asked) {
        return;
      }
      if (folder !== '') {
        // A folder gone since: the top instead
        await this.show('');
        return;
      }
      this.setNotes(STRINGS.cloudUnreachable(this.host.name));
      return;
    }
    if (turn !== this.asked) {
      return;
    }
    this.shownFolder = folder;
    // Made again only when it differs, so a click or the place scrolled to is not lost
    const listed = JSON.stringify([folder, this.extensions, listing]);
    if (listed === this.listed) {
      return;
    }
    this.listed = listed;
    const before = this.choice?.path;
    this.choice = undefined;
    this.here.textContent = folder === '' ? this.host.name : `${this.host.name} / ${folder.split('/').join(' / ')}`;
    this.upButton.disabled = folder === '';
    const items: HTMLLIElement[] = [];
    for (const name of listing.folders) {
      const item = this.item(`${name}/`, 'cloud-folder');
      item.dataset.folder = folder === '' ? name : `${folder}/${name}`;
      item.addEventListener('click', () => {
        this.run(this.show(item.dataset.folder ?? ''));
      });
      items.push(item);
    }
    for (const file of listing.files) {
      if (!this.extensions.some((extension) => file.name.toLowerCase().endsWith(extension))) {
        continue;
      }
      const item = this.item(file.name, 'cloud-file');
      item.dataset.path = file.path;
      const choice = { path: file.path, version: file.version };
      item.addEventListener('click', () => {
        this.select(item, choice);
        this.events.selected(choice);
      });
      item.addEventListener('dblclick', () => {
        this.select(item, choice);
        this.events.confirmed();
      });
      // Listed again, the file chosen stays chosen, at the version it now has
      if (file.path === before) {
        this.select(item, choice);
      }
      items.push(item);
    }
    if (items.length === 0) {
      items.push(this.item(STRINGS.cloudEmpty, 'cloud-empty'));
    }
    this.list.replaceChildren(...items);
  }

  private item(caption: string, className: string): HTMLLIElement {
    const item = document.createElement('li');
    item.className = className;
    item.textContent = caption;
    item.setAttribute('role', 'option');
    return item;
  }

  private select(item: HTMLLIElement, choice: CloudChoice): void {
    for (const each of this.list.querySelectorAll('[aria-selected="true"]')) {
      each.setAttribute('aria-selected', 'false');
    }
    item.setAttribute('aria-selected', 'true');
    this.choice = choice;
  }
}
