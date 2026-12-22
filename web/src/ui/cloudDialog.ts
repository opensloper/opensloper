// The cloud storage dialog: a file to open from cloud storage on a storage
// server (cloudStorage.ts), or where to save one, chosen in its folders
// (cloudBrowser.ts). "On this computer…" turns to the user's machine instead.
import { CloudBrowser, makeButton, type CloudChoice, type CloudHost } from './cloudBrowser.ts';
import { STRINGS } from './strings.ts';

// The user's machine chosen instead, or undefined when the dialog is cancelled
export type DialogResult = CloudChoice | 'local' | undefined;

export class CloudDialog {
  private readonly cloudName: string;
  private readonly browser: CloudBrowser;
  private readonly dialog: HTMLDialogElement;
  private readonly title: HTMLElement;
  private readonly nameRow: HTMLElement;
  private readonly nameBox: HTMLInputElement;
  private readonly confirmButton: HTMLButtonElement;
  private mode: 'open' | 'save' = 'open';
  private finish: ((result: DialogResult) => void) | undefined;

  constructor(host: CloudHost) {
    this.cloudName = host.name;
    const make = document.createElement.bind(document);
    this.dialog = make('dialog');
    this.dialog.className = 'cloud-dialog';
    this.title = make('h2');
    this.nameRow = make('label');
    this.nameRow.className = 'cloud-name';
    this.nameBox = make('input');
    this.nameBox.id = 'cloud-name';
    this.nameBox.type = 'text';
    const notes = make('p');
    notes.className = 'cloud-notes';
    this.confirmButton = makeButton('', 'cloud-confirm default', () => {
      this.browser.run(this.confirm());
    });
    this.browser = new CloudBrowser(host, notes, {
      selected: (choice) => {
        if (this.mode === 'save') {
          this.nameBox.value = choice.path.split('/').at(-1) ?? '';
        }
      },
      confirmed: () => {
        this.browser.run(this.confirm());
      },
      signedIn: (signedIn) => {
        this.setSignedIn(signedIn);
      },
    });
    this.nameBox.addEventListener('keydown', (event) => {
      if (event.key === 'Enter') {
        event.preventDefault();
        this.browser.run(this.confirm());
      }
    });
    this.nameRow.append(STRINGS.cloudName, this.nameBox);
    const local = makeButton(STRINGS.cloudThisComputer, 'cloud-local', () => {
      this.end('local');
    });
    local.title = STRINGS.cloudThisComputerHint;
    const cancel = makeButton(STRINGS.cloudCancel, 'cloud-cancel', () => {
      this.end(undefined);
    });
    const buttons = make('div');
    buttons.className = 'cloud-buttons';
    const spacer = make('span');
    spacer.className = 'cloud-spacer';
    buttons.append(local, this.browser.manageButton, spacer, cancel, this.confirmButton);
    this.dialog.append(
      this.title,
      this.browser.who,
      this.browser.place,
      this.browser.list,
      this.nameRow,
      notes,
      buttons,
    );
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
        this.browser.run(this.browser.refresh());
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
    this.browser.extensions = extensions;
    this.browser.folder = folder;
    this.title.textContent =
      mode === 'open' ? STRINGS.cloudOpenTitle(this.cloudName) : STRINGS.cloudSaveTitle(this.cloudName);
    this.confirmButton.textContent = mode === 'open' ? STRINGS.cloudOpen : STRINGS.cloudSave;
    this.nameRow.hidden = mode === 'open';
    this.nameBox.value = name;
    const result = new Promise<DialogResult>((resolve) => {
      this.finish = resolve;
    });
    this.dialog.showModal();
    this.browser.clear();
    this.browser.run(this.browser.refresh());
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

  private setSignedIn(signedIn: boolean): void {
    this.nameBox.disabled = !signedIn;
    this.confirmButton.disabled = !signedIn;
    if (signedIn && this.mode === 'save') {
      this.nameBox.focus();
      this.nameBox.select();
    }
  }

  private async confirm(): Promise<void> {
    const choice = this.mode === 'open' ? this.browser.selected : await this.browser.whereToSave(this.nameBox.value);
    if (choice !== undefined) {
      this.end(choice);
    }
  }
}
