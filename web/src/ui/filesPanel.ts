// The Files tab, first in an app's side panel (issue #504,
// documents/design/web-version.md, The Files tab): the app's files in cloud
// storage, where the host offers it, with their own Open, Save, Save as… and
// Manage file…, over the user guide's examples. The toolbar's Open and Save
// are this computer's. It knows no document: the app says which file is
// open, and does what its buttons ask.
import { CloudBrowser, makeButton, managePage, type CloudChoice, type CloudHost } from './cloudBrowser.ts';
import type { SideTabContent } from './sideTabs.ts';
import { isCloudFile, type CloudFile, type StoredFile } from './storage.ts';
import { STRINGS } from './strings.ts';

export interface FilesPanelOptions {
  // The host's cloud storage, when it offers one
  cloud: CloudHost | undefined;
  // The kinds of file the app opens, the one it saves first
  extensions: string[];
  // The examples, by their place under examples/, and what to call each
  examples: readonly (readonly [path: string, caption: string])[];
  examplesHint: string;
}

export interface FilesPanelEvents {
  // Open a file in cloud storage
  open(choice: CloudChoice): void;
  example(path: string): void;
  // Undefined for an app that only reads: then there is no Save, Save as… or Manage file…
  saving: FilesPanelSaving | undefined;
}

export interface FilesPanelSaving {
  // Save the file open to where it is in cloud storage
  save(): void;
  // Save the file open to another place in cloud storage
  saveAs(choice: CloudChoice): void;
}

function folderOf(path: string): string {
  return path.split('/').slice(0, -1).join('/');
}

export class FilesPanel implements SideTabContent {
  readonly element: HTMLElement;
  private readonly cloud: CloudPart | undefined;

  constructor(options: FilesPanelOptions, events: FilesPanelEvents) {
    this.element = document.createElement('div');
    this.element.className = 'files-panel';
    if (options.cloud !== undefined) {
      this.cloud = new CloudPart(options.cloud, options.extensions, events);
      this.element.append(this.cloud.element);
    }
    this.element.append(examplesPart(options, events));
  }

  // From here on the tab asks the storage server, when it shows
  start(): void {
    this.cloud?.start();
  }

  setShown(shown: boolean): void {
    this.cloud?.setShown(shown);
  }

  // The file open, the name to suggest for it ('' while nothing is open to
  // save), and whether it has changes not saved
  showFile(file: StoredFile | undefined, name: string, modified: boolean): void {
    this.cloud?.showFile(isCloudFile(file) ? file : undefined, name, modified);
  }

  // The folder listed again, as after a save
  refresh(): void {
    this.cloud?.refresh();
  }

  // The folder of a file there, as of the pattern a new layout is for, which is saved beside it
  showFolderOf(file: CloudFile): void {
    this.cloud?.showFolder(folderOf(file.path));
  }

  // Asks for a name to save under, in the folder shown
  askName(): void {
    this.cloud?.askName();
  }
}

function heading(caption: string): HTMLElement {
  const title = document.createElement('h3');
  title.textContent = caption;
  return title;
}

// The examples, a button each, so the keys reach them
function examplesPart(options: FilesPanelOptions, events: FilesPanelEvents): HTMLElement {
  const part = document.createElement('section');
  part.className = 'files-examples';
  const title = heading(STRINGS.filesExamples);
  title.title = options.examplesHint;
  const list = document.createElement('ul');
  for (const [path, caption] of options.examples) {
    const button = makeButton(caption, 'files-example', () => {
      events.example(path);
    });
    button.dataset.example = path;
    const item = document.createElement('li');
    item.append(button);
    list.append(item);
  }
  part.append(title, list);
  return part;
}

// The part over the examples: the file open there, its buttons, and the folder
class CloudPart {
  readonly element: HTMLElement;
  private readonly host: CloudHost;
  private readonly events: FilesPanelEvents;
  private readonly browser: CloudBrowser;
  private readonly openNow: HTMLElement;
  private readonly saveButton: HTMLButtonElement;
  private readonly saveAsButton: HTMLButtonElement;
  private readonly manageFileButton: HTMLButtonElement;
  private readonly openButton: HTMLButtonElement;
  private readonly nameRow: HTMLElement;
  private readonly nameBox: HTMLInputElement;
  private readonly nameButton: HTMLButtonElement;
  private file: CloudFile | undefined;
  // The open file's name, suggested for saving it here
  private name = '';
  // The name row is shown, to save under a name
  private naming = false;
  private signedIn = false;
  private started = false;
  private shown = false;
  // The name row was asked for before the user was known to be signed in
  private focusName = false;

  constructor(host: CloudHost, extensions: string[], events: FilesPanelEvents) {
    this.host = host;
    this.events = events;
    const make = document.createElement.bind(document);
    this.element = make('section');
    this.element.className = 'files-cloud';
    const notes = make('p');
    notes.className = 'cloud-notes';
    this.saveButton = makeButton(STRINGS.cloudSave, 'files-save', () => {
      if (this.file === undefined) {
        this.askName();
      } else {
        events.saving?.save();
      }
    });
    this.saveButton.title = STRINGS.filesSaveHint(host.name);
    this.saveAsButton = makeButton(STRINGS.saveAs, 'files-save-as', () => {
      this.askName();
    });
    this.saveAsButton.title = STRINGS.filesSaveAsHint(host.name);
    this.manageFileButton = makeButton(STRINGS.manageFile, 'files-manage-file', () => {
      if (host.manage !== undefined && this.file !== undefined) {
        window.open(managePage(host.manage, this.file.path), '_blank', 'noopener');
      }
    });
    this.manageFileButton.title = STRINGS.manageFileHint;
    this.openButton = makeButton(STRINGS.cloudOpen, 'files-open', () => {
      this.open();
    });
    this.nameRow = make('div');
    this.nameRow.className = 'files-name';
    this.nameRow.hidden = true;
    const label = make('label');
    this.nameBox = make('input');
    this.nameBox.id = 'files-name';
    this.nameBox.type = 'text';
    label.append(STRINGS.cloudName, this.nameBox);
    this.nameButton = makeButton(STRINGS.cloudSave, 'files-name-save default', () => {
      this.saveUnderName();
    });
    this.nameRow.append(
      label,
      makeButton(STRINGS.cloudCancel, 'files-name-cancel', () => {
        this.endName();
      }),
      this.nameButton,
    );
    this.nameBox.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' || event.key === 'Escape') {
        event.preventDefault();
        event.stopPropagation();
        if (event.key === 'Enter') {
          this.saveUnderName();
        } else {
          this.endName();
          this.saveAsButton.focus();
        }
      }
    });
    this.browser = new CloudBrowser(host, notes, {
      selected: (choice) => {
        if (this.naming) {
          this.nameBox.value = choice.path.split('/').at(-1) ?? '';
        }
        this.showButtons();
      },
      confirmed: () => {
        if (this.naming) {
          this.saveUnderName();
        } else {
          this.open();
        }
      },
      signedIn: (signedIn) => {
        this.signedIn = signedIn;
        this.showButtons();
        if (signedIn && this.focusName) {
          this.focusNameBox();
        }
      },
    });
    this.browser.extensions = extensions;
    this.openNow = make('p');
    this.openNow.className = 'files-open-now';
    const fileButtons = make('div');
    fileButtons.className = 'files-buttons';
    fileButtons.append(this.saveButton, this.saveAsButton, this.manageFileButton);
    fileButtons.hidden = events.saving === undefined;
    const folderButtons = make('div');
    folderButtons.className = 'files-buttons';
    folderButtons.append(this.openButton, this.browser.manageButton);
    this.element.append(
      heading(host.name),
      this.browser.who,
      this.openNow,
      fileButtons,
      this.browser.place,
      this.browser.list,
      this.nameRow,
      notes,
      folderButtons,
    );
    this.browser.clear();
    this.showFile(undefined, '', false);
    // Back from the host's pages, or from signing in, the folder is listed again
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible') {
        this.refresh();
      }
    });
  }

  start(): void {
    this.started = true;
    this.refresh();
  }

  setShown(shown: boolean): void {
    const appeared = shown && !this.shown;
    this.shown = shown;
    if (appeared) {
      this.refresh();
    }
  }

  // Nothing is asked for while the tab is hidden: it lists when it shows
  refresh(): void {
    if (this.started && this.shown) {
      this.browser.run(this.browser.refresh());
    }
  }

  showFile(file: CloudFile | undefined, name: string, modified: boolean): void {
    const moved = file !== undefined && file.path !== this.file?.path;
    // Save as… was asked of the file shown before, whose name the box still has
    if (this.naming && (file?.path !== this.file?.path || name !== this.name)) {
      this.endName();
    }
    this.file = file;
    this.name = name;
    this.openNow.textContent =
      file === undefined
        ? STRINGS.filesNoneOpen(this.host.name)
        : `${STRINGS.filesOpenNow(file.path)}${modified ? ` ${STRINGS.modifiedMark}` : ''}`;
    // The folder of a file newly opened or saved
    if (moved) {
      this.showFolder(folderOf(file.path));
    }
    this.showButtons();
  }

  showFolder(folder: string): void {
    if (this.browser.folder !== folder) {
      this.browser.folder = folder;
      this.refresh();
    }
  }

  askName(): void {
    this.naming = true;
    this.nameBox.value = this.name;
    this.showButtons();
    this.focusName = true;
    if (this.signedIn) {
      this.focusNameBox();
    }
  }

  private focusNameBox(): void {
    this.focusName = false;
    this.nameBox.focus();
    this.nameBox.select();
  }

  private endName(): void {
    this.naming = false;
    this.focusName = false;
    this.browser.setNotes('');
    this.showButtons();
  }

  private saveUnderName(): void {
    if (!this.signedIn) {
      return;
    }
    this.browser.run(
      this.browser.whereToSave(this.nameBox.value).then((choice) => {
        if (choice !== undefined) {
          this.endName();
          this.events.saving?.saveAs(choice);
        }
        return undefined;
      }),
    );
  }

  private open(): void {
    if (this.browser.selected !== undefined) {
      this.events.open(this.browser.selected);
    }
  }

  private showButtons(): void {
    this.nameRow.hidden = !this.naming;
    // A file from there can be saved while signed out, for the answer that says so
    this.saveButton.disabled = this.naming || this.name === '' || (!this.signedIn && this.file === undefined);
    this.saveAsButton.disabled = this.naming || this.name === '' || !this.signedIn;
    this.manageFileButton.hidden = this.host.manage === undefined || this.file === undefined;
    this.nameBox.disabled = !this.signedIn;
    this.nameButton.disabled = !this.signedIn;
    this.openButton.hidden = !this.signedIn || this.naming;
    this.openButton.disabled = this.browser.selected === undefined;
  }
}
