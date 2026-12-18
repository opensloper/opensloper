// The library dialog: Open and Save for a library on a storage server
// (libraryStorage.ts). It shows who is signed in, or how to sign in, and the
// folders and files of a folder, with Up, so the user opens a file or names
// one to save. "On this computer…" turns to the user's machine instead.
import type { LibraryClient, Listing } from './libraryStorage.ts';
import { STRINGS } from './strings.ts';

// A file chosen: its path and the version it is at, or null for a new one
export interface LibraryChoice {
  path: string;
  version: string | null;
}

// The user's machine chosen instead, or undefined when the dialog is cancelled
export type DialogResult = LibraryChoice | 'local' | undefined;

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

export class LibraryDialog {
  private readonly client: LibraryClient;
  private readonly libraryName: string;
  private readonly signInAddress: URL;
  private readonly dialog: HTMLDialogElement;
  private readonly title: HTMLElement;
  private readonly who: HTMLElement;
  private readonly signInLink: HTMLAnchorElement;
  private readonly retryButton: HTMLButtonElement;
  private readonly upButton: HTMLButtonElement;
  private readonly here: HTMLElement;
  private readonly list: HTMLUListElement;
  private readonly nameRow: HTMLElement;
  private readonly nameBox: HTMLInputElement;
  private readonly notes: HTMLElement;
  private readonly confirmButton: HTMLButtonElement;
  private mode: 'open' | 'save' = 'open';
  private extensions: string[] = [];
  private folder = '';
  private listing: Listing | undefined;
  private selected: LibraryChoice | undefined;
  private finish: ((result: DialogResult) => void) | undefined;

  // Manage is the host's page for the user's files, when it has one
  constructor(client: LibraryClient, libraryName: string, signIn: URL, manage: URL | undefined) {
    this.client = client;
    this.libraryName = libraryName;
    this.signInAddress = signIn;
    const make = document.createElement.bind(document);
    this.dialog = make('dialog');
    this.dialog.className = 'library-dialog';
    this.title = make('h2');
    const whoRow = make('div');
    whoRow.className = 'library-who';
    this.who = make('span');
    this.who.className = 'library-status';
    this.signInLink = make('a');
    this.signInLink.className = 'library-sign-in';
    this.signInLink.textContent = STRINGS.librarySignIn;
    this.signInLink.target = '_blank';
    this.signInLink.rel = 'noopener';
    this.retryButton = this.button(STRINGS.libraryTryAgain, 'library-retry', () => {
      this.run(this.refresh());
    });
    whoRow.append(this.who, this.signInLink, this.retryButton);
    const pathRow = make('div');
    pathRow.className = 'library-path';
    this.upButton = this.button(STRINGS.libraryUp, 'library-up', () => {
      this.run(this.show(this.folder.split('/').slice(0, -1).join('/')));
    });
    this.upButton.title = STRINGS.libraryUpHint;
    this.here = make('span');
    pathRow.append(this.upButton, this.here);
    this.list = make('ul');
    this.list.className = 'library-list';
    this.list.setAttribute('role', 'listbox');
    this.nameRow = make('label');
    this.nameRow.className = 'library-name';
    this.nameBox = make('input');
    this.nameBox.id = 'library-name';
    this.nameBox.type = 'text';
    this.nameBox.addEventListener('keydown', (event) => {
      if (event.key === 'Enter') {
        event.preventDefault();
        this.run(this.confirm());
      }
    });
    this.nameRow.append(STRINGS.libraryName, this.nameBox);
    this.notes = make('p');
    this.notes.className = 'library-notes';
    const local = this.button(STRINGS.libraryThisComputer, 'library-local', () => {
      this.end('local');
    });
    local.title = STRINGS.libraryThisComputerHint;
    // Folders, moving, deleting and earlier versions are the host's pages' job
    const manageButton = this.button(STRINGS.libraryManage, 'library-manage', () => {
      if (manage !== undefined) {
        window.open(managePage(manage, this.folder), '_blank', 'noopener');
      }
    });
    manageButton.title = STRINGS.libraryManageHint;
    manageButton.hidden = manage === undefined;
    const cancel = this.button(STRINGS.libraryCancel, 'library-cancel', () => {
      this.end(undefined);
    });
    this.confirmButton = this.button('', 'library-confirm default', () => {
      this.run(this.confirm());
    });
    const buttons = make('div');
    buttons.className = 'library-buttons';
    const spacer = make('span');
    spacer.className = 'library-spacer';
    buttons.append(local, manageButton, spacer, cancel, this.confirmButton);
    this.dialog.append(this.title, whoRow, pathRow, this.list, this.nameRow, this.notes, buttons);
    // Escape, or closed by the browser; a close of our own may arrive after
    // the dialog has opened again, which it leaves alone
    this.dialog.addEventListener('close', () => {
      if (!this.dialog.open) {
        this.end(undefined);
      }
    });
    // Back from the host's pages, or from signing in, the folder is listed again
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible' && this.dialog.open) {
        this.run(this.refresh());
      }
    });
    document.body.append(this.dialog);
  }

  // A file to open, of one of the extensions, starting in the folder
  async open(extensions: string[], folder: string): Promise<DialogResult> {
    return this.begin('open', extensions, folder, '');
  }

  // Where to save a file of the extension, suggesting the name
  async save(suggestedName: string, extension: string, folder: string): Promise<DialogResult> {
    return this.begin('save', [extension], folder, suggestedName);
  }

  private async begin(
    mode: 'open' | 'save',
    extensions: string[],
    folder: string,
    name: string,
  ): Promise<DialogResult> {
    this.end(undefined);
    this.mode = mode;
    this.extensions = extensions;
    this.folder = folder;
    this.title.textContent =
      mode === 'open' ? STRINGS.libraryOpenTitle(this.libraryName) : STRINGS.librarySaveTitle(this.libraryName);
    this.confirmButton.textContent = mode === 'open' ? STRINGS.libraryOpen : STRINGS.librarySave;
    this.nameRow.hidden = mode === 'open';
    this.nameBox.value = name;
    const next = new URL(this.signInAddress);
    next.searchParams.set('next', window.location.pathname);
    this.signInLink.href = next.href;
    const result = new Promise<DialogResult>((resolve) => {
      this.finish = resolve;
    });
    this.dialog.showModal();
    this.run(this.refresh());
    return result;
  }

  private end(result: DialogResult): void {
    const finish = this.finish;
    if (finish === undefined) {
      return;
    }
    this.finish = undefined;
    if (this.dialog.open) {
      this.dialog.close();
    }
    finish(result);
  }

  // Who is signed in, then the folder
  private async refresh(): Promise<void> {
    this.setNotes('');
    this.who.textContent = '';
    this.signInLink.hidden = true;
    this.retryButton.hidden = true;
    this.setSignedIn(false);
    const session = await this.client.session();
    if (session.state === 'out') {
      this.who.textContent = STRINGS.librarySignInAbout(this.libraryName);
      this.signInLink.hidden = false;
      this.retryButton.hidden = false;
      return;
    }
    if (session.state === 'unreachable') {
      this.who.textContent = STRINGS.libraryUnreachable(this.libraryName);
      this.retryButton.hidden = false;
      return;
    }
    this.who.textContent = STRINGS.librarySignedInAs(session.user);
    this.setSignedIn(true);
    await this.show(this.folder);
  }

  private setSignedIn(signedIn: boolean): void {
    this.list.hidden = !signedIn;
    this.upButton.parentElement?.toggleAttribute('hidden', !signedIn);
    this.nameBox.disabled = !signedIn;
    this.confirmButton.disabled = !signedIn;
    if (signedIn && this.mode === 'save') {
      this.nameBox.focus();
      this.nameBox.select();
    }
  }

  private async show(folder: string): Promise<void> {
    let listing: Listing;
    try {
      listing = await this.client.list(folder);
    } catch {
      if (folder !== '') {
        // A folder gone since: the top instead
        await this.show('');
        return;
      }
      this.setNotes(STRINGS.libraryUnreachable(this.libraryName));
      return;
    }
    this.folder = folder;
    this.listing = listing;
    this.selected = undefined;
    this.here.textContent = folder === '' ? this.libraryName : `${this.libraryName} / ${folder.split('/').join(' / ')}`;
    this.upButton.disabled = folder === '';
    const items: HTMLLIElement[] = [];
    for (const name of listing.folders) {
      const item = this.item(`${name}/`, 'library-folder');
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
      const item = this.item(file.name, 'library-file');
      item.dataset.path = file.path;
      item.addEventListener('click', () => {
        this.select(item, { path: file.path, version: file.version });
        if (this.mode === 'save') {
          this.nameBox.value = file.name;
        }
      });
      item.addEventListener('dblclick', () => {
        this.select(item, { path: file.path, version: file.version });
        this.run(this.confirm());
      });
      items.push(item);
    }
    if (items.length === 0) {
      items.push(this.item(STRINGS.libraryEmpty, 'library-empty'));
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

  private select(item: HTMLLIElement, choice: LibraryChoice): void {
    for (const each of this.list.querySelectorAll('[aria-selected="true"]')) {
      each.setAttribute('aria-selected', 'false');
    }
    item.setAttribute('aria-selected', 'true');
    this.selected = choice;
  }

  private async confirm(): Promise<void> {
    if (this.mode === 'open') {
      if (this.selected !== undefined) {
        this.end(this.selected);
      }
      return;
    }
    const path = pathFor(this.folder, this.nameBox.value, this.extensions[0] ?? '');
    if (path === undefined) {
      this.setNotes(STRINGS.libraryBadName);
      return;
    }
    // A file already there is replaced only when the user agrees, from the version it is at
    const existing = await this.client.get(path);
    if (existing !== undefined && !window.confirm(STRINGS.libraryReplace(path.split('/').at(-1) ?? path))) {
      return;
    }
    this.end({ path, version: existing?.version ?? null });
  }

  private setNotes(message: string): void {
    this.notes.textContent = message;
  }

  private button(caption: string, className: string, action: () => void): HTMLButtonElement {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = className;
    button.textContent = caption;
    button.addEventListener('click', action);
    return button;
  }

  // A request that fails is said in the dialog, which stays open
  private run(pending: Promise<void>): void {
    pending.catch((error: unknown) => {
      this.setNotes(error instanceof Error ? error.message : String(error));
    });
  }
}
