// The web Measurements app, as Sloper.Measurements.MainForm: starts the engine
// and opens a measurement set or size table. Its table is edited in the grid,
// with Add, Delete, Up and Down over it, then the size buttons, which act on
// the size whose column the chosen cell is in, and Undo and Redo on the
// toolbar; each change is one undo step. Name and Notes are above the
// table, each committed when Enter is pressed or the field is left, Show in
// chooses the unit of its values, and the status bar has a message. Beside
// the table are side tabs. In Body, the figure shows where the set's measurements are taken,
// and Add From the Catalogue lists the measurements the set lacks, with the
// details of the one chosen or of the table's row. Check Against Pattern
// lists, under the table, what a pattern needs that the set cannot give it.
// The Files tab has the user guide's examples and, where the host offers it,
// cloud storage; the toolbar's Open and Save are this computer's. Import… reads
// a Seamly2D or Valentina file as a new set, and Export… downloads the set
// as one.
// On a narrow screen, as a phone's, the toolbar's buttons show only their
// icons, and the side panel starts hidden; the button at the end of the bar
// over the table shows it under the table, and one at its foot hides it
// again (issue #385).
// Nothing leaves the machine: the files are read in the browser and given to
// the engine as text.
import {
  MeasurementDocument,
  type ImportReport,
  type MissingMeasurement,
  type SeamlyKind,
} from '../document/measurementDocument.ts';
import { MEASURE_UNITS, type MeasureUnit } from '../editor/rulerTicks.ts';
import { Engine, EngineError } from '../engine/engine.ts';
import { recordsField, stringField } from '../engine/replies.ts';
import { Autosave, type Work, type WorkFiles } from '../ui/autosave.ts';
import { baseName, downloadText } from '../ui/download.ts';
import { fetchExampleFile } from '../ui/examples.ts';
import { MEASUREMENTS_EXTENSION } from '../ui/fileAccess.ts';
import type { CloudChoice } from '../ui/cloudBrowser.ts';
import { FilesPanel } from '../ui/filesPanel.ts';
import { showSaveFailedDialog } from '../ui/saveFailedDialog.ts';
import { SideTabs } from '../ui/sideTabs.ts';
import {
  createStorage,
  isCloudFile,
  savedText,
  saveFailed,
  type CloudFile,
  type Storage,
  type StoredFile,
  type WriteDone,
  type WriteFailure,
} from '../ui/storage.ts';
import { loadPreferences } from '../ui/userSettings.ts';
import { keepOffline } from '../ui/offline.ts';
import { matchesShortcut, parseShortcut, shortcutText } from '../ui/shortcuts.ts';
import { helpBox, parseAbout } from '../ui/help.ts';
import { limitBox, readTextLimits } from '../ui/limits.ts';
import { loadStrings, STRINGS } from '../ui/strings.ts';
import { BodyFigure } from './bodyFigure.ts';
import { CatalogueBrowser } from './catalogueBrowser.ts';
import { MEASUREMENT_EXAMPLES } from './examples.ts';
import { MeasurementGrid } from './measurementGrid.ts';
import { PatternCheck } from './patternCheck.ts';
import { ExportDialog, ReportDialog } from './seamlyDialogs.ts';
import { announceSaved, receiveHandedFiles } from '../ui/appHandoff.ts';
import { pathFromAddress, readAddressed } from '../ui/openFromAddress.ts';

const PATTERN_EXTENSION = '.sloper';
// The Seamly2D and Valentina files Import reads, as the desktop's filter
const SEAMLY_EXTENSIONS = new Set(['.smis', '.smms', '.vit', '.vst']);
const WORK_SET = 'set';
const WORK_DISK_TEXT = 'disk';

function element<T extends HTMLElement>(id: string, type: new () => T): T {
  const found = document.getElementById(id);
  if (!(found instanceof type)) {
    throw new Error(`the page has no #${id}`);
  }
  return found;
}

const toolbar = element('toolbar', HTMLElement);
const message = element('message', HTMLElement);
const openInput = element('open-input', HTMLInputElement);
const importInput = element('import-input', HTMLInputElement);
const patternInput = element('pattern-input', HTMLInputElement);
const left = element('left', HTMLElement);
const nameBox = element('set-name', HTMLInputElement);
const notesBox = element('set-notes', HTMLInputElement);
const showIn = element('show-in', HTMLSelectElement);
const table = element('table', HTMLElement);
const empty = element('empty', HTMLElement);
const tableButtons = element('table-buttons', HTMLElement);
const sideElement = element('side', HTMLElement);
const mainArea = element('main', HTMLElement);
const tableBar = element('table-bar', HTMLElement);
// As the design and publish pages, where the side panel starts folded
const NARROW_SCREEN = '(max-width: 640px)';

function showMessage(text: string): void {
  message.textContent = text;
}

// A message with buttons after it, as the design page's
function showActions(text: string, actions: [caption: string, action: () => void][]): void {
  message.replaceChildren(text);
  for (const [caption, action] of actions) {
    message.append(' ', plainButton(caption, caption, action));
  }
}

// A save not done: in the status bar, with buttons that help, where it stays,
// and in a dialog over it, as the status bar alone is easy to miss
function showNotSaved(text: string, actions: [caption: string, action: () => void][] = []): void {
  showActions(text, actions);
  showSaveFailedDialog(text, actions);
}

function showFailure(error: unknown): void {
  showMessage(STRINGS.failed(error instanceof Error ? error.message : String(error)));
  console.error(error);
}

function plainButton(caption: string, hint: string, action: () => void): HTMLButtonElement {
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = caption;
  button.title = hint;
  button.addEventListener('click', action);
  return button;
}

function iconButton(icon: string, caption: string, hint: string, action: () => void): HTMLButtonElement {
  const button = document.createElement('button');
  button.type = 'button';
  button.title = hint;
  const image = document.createElement('img');
  image.src = `icons/${icon}.svg`;
  image.alt = '';
  const label = document.createElement('span');
  label.textContent = caption;
  button.append(image, label);
  // Its name while a narrow screen hides the caption
  button.setAttribute('aria-label', caption);
  button.addEventListener('click', action);
  return button;
}

// Presses a toolbar button, which does nothing while it is disabled
function pressing(button: HTMLButtonElement): () => void {
  return () => {
    button.click();
  };
}

class MeasurementsApp {
  private readonly document: MeasurementDocument;
  private readonly files: Storage | undefined;
  private readonly autosave: Autosave;
  private setFile: StoredFile | undefined;
  private readonly side: SideTabs;
  private readonly filesPanel: FilesPanel;
  // The Files tab the app opened with gives way to Body once a set opens
  private filesTabWaits = true;

  private get fileHandle(): StoredFile | undefined {
    return this.setFile;
  }

  private set fileHandle(handle: StoredFile | undefined) {
    this.setFile = handle;
    this.showFile();
  }

  // The set's file when its home is in cloud storage. One the work in
  // progress kept is none while the host has no cloud storage to give, as
  // offline: it is then saved to this computer.
  private get cloudHome(): CloudFile | undefined {
    return this.files?.cloud !== undefined && isCloudFile(this.setFile) ? this.setFile : undefined;
  }

  private diskText: string | undefined;
  // The link the design app handed the open set over with, passed back when
  // it is saved so the design app takes it again; '' for a set opened here
  private link = '';
  private fileBusy = false;
  private workKept = false;
  private readonly grid: MeasurementGrid;
  private readonly catalogue: CatalogueBrowser;
  private readonly figure: BodyFigure;
  private readonly patternCheck: PatternCheck;
  private readonly checkButton: HTMLButtonElement;
  private readonly stopCheckButton: HTMLButtonElement;
  // The entry the catalogue shows, and the table's row under the pointer,
  // which the figure highlights over it, as on the desktop
  private shownKey = '';
  private gridHover = '';
  private readonly undoButton: HTMLButtonElement;
  private readonly redoButton: HTMLButtonElement;
  private readonly saveButton: HTMLButtonElement;
  private readonly saveAsButton: HTMLButtonElement;
  private readonly importButton: HTMLButtonElement;
  private readonly exportButton: HTMLButtonElement;
  private readonly exportDialog = new ExportDialog(showFailure);
  private readonly reportDialog = new ReportDialog();
  private readonly addButton: HTMLButtonElement;
  private readonly deleteButton: HTMLButtonElement;
  private readonly upButton: HTMLButtonElement;
  private readonly downButton: HTMLButtonElement;
  private readonly sizeButtons: HTMLElement;
  // The set whose name and notes the fields show
  private shownGeneration = -1;
  private shownName = '';
  private shownNotes = '';
  private readonly addSizeButton: HTMLButtonElement;
  private readonly renameSizeButton: HTMLButtonElement;
  private readonly deleteSizeButton: HTMLButtonElement;
  private readonly sizeLeftButton: HTMLButtonElement;
  private readonly sizeRightButton: HTMLButtonElement;

  constructor(
    engine: Engine,
    private readonly shortcuts: ReadonlyMap<string, string>,
    storage: Storage | undefined,
    unit: MeasureUnit,
  ) {
    this.files = storage;
    this.document = new MeasurementDocument(engine, unit);
    // The file name, handle and on-disk baseline travel with the same snapshot.
    let snapshotFiles: WorkFiles = { fileName: '', handles: {} };
    this.autosave = new Autosave(
      'measurements',
      this.document,
      async () => {
        const generation = this.document.generation;
        const fileName = this.document.fileName;
        const handle = this.fileHandle;
        const diskText = this.diskText;
        const text = await this.document.text();
        if (generation !== this.document.generation || handle !== this.fileHandle || diskText !== this.diskText) {
          return undefined;
        }
        snapshotFiles = { fileName, handles: { [WORK_SET]: handle } };
        const texts = new Map([[WORK_SET, text]]);
        if (diskText !== undefined) {
          texts.set(WORK_DISK_TEXT, diskText);
        }
        return texts;
      },
      () => snapshotFiles,
      (kept) => {
        this.workKept = kept;
        document.body.dataset.workKept = String(kept);
      },
    );
    this.grid = new MeasurementGrid(this.document, {
      select: () => {
        this.refreshButtons();
        this.catalogue.showTableKey(this.grid.chosenKey);
      },
      zoom: () => undefined,
      delete: () => {
        this.run(this.deleteChosen());
      },
      column: () => {
        this.refreshButtons();
      },
      message: showMessage,
      failed: showFailure,
    });
    this.catalogue = new CatalogueBrowser(this.document, {
      added: (key) => {
        this.run(this.grid.chooseValue(key));
      },
      shown: (key) => {
        this.shownKey = key;
        this.showHighlight();
      },
      message: showMessage,
      failed: showFailure,
    });
    this.figure = new BodyFigure(this.document, {
      hover: (key) => {
        this.catalogue.showHover(key === '' ? undefined : key);
      },
      pick: (key) => {
        this.run(this.grid.chooseValue(key));
      },
      failed: showFailure,
    });
    this.patternCheck = new PatternCheck(this.document, {
      chosen: (key) => {
        this.catalogue.showTableKey(key);
      },
      fix: (item) => {
        this.run(this.fixMissing(item));
      },
    });
    this.side = new SideTabs(sideElement, window.matchMedia(NARROW_SCREEN).matches);
    this.filesPanel = new FilesPanel(
      {
        cloud: storage?.cloud,
        extensions: [MEASUREMENTS_EXTENSION],
        examples: MEASUREMENT_EXAMPLES().map(({ path, caption }) => [path, caption]),
        examplesHint: STRINGS.measureExamplesHint,
      },
      {
        open: (choice) => {
          this.run(this.openChosen(choice));
        },
        example: (path) => {
          this.run(this.openExample(path));
        },
        saving: {
          save: () => {
            this.saveHome(false);
          },
          saveAs: (choice) => {
            this.runSave(this.saveTo(async (files) => Promise.resolve(files.cloudFile(choice))));
          },
        },
      },
    );
    // First, so an app started with nothing to open shows the examples
    this.side.addSection('files', STRINGS.tabFiles, 'folders', this.filesPanel);
    const body = document.createElement('div');
    body.className = 'body-tab';
    body.append(this.figure.element, this.catalogue.element);
    // The figure draws itself again when it gets its size back
    this.side.addSection('body', STRINGS.tabBody, 'man', { element: body, setShown: () => undefined });
    this.side.opened = () => {
      this.filesTabWaits = false;
    };
    this.checkButton = iconButton('file-search', STRINGS.checkPattern, STRINGS.checkPatternHint, () => {
      patternInput.click();
    });
    this.stopCheckButton = iconButton('player-stop', STRINGS.stopCheck, STRINGS.stopCheckHint, () => {
      this.run(this.document.stopCheck());
    });
    this.undoButton = iconButton('arrow-back-up', STRINGS.undo, STRINGS.undoHint, () => {
      this.run(this.document.undo());
    });
    this.redoButton = iconButton('arrow-forward-up', STRINGS.redo, STRINGS.redoHint, () => {
      this.run(this.document.redo());
    });
    // Their hints name the keys while those save to this computer (showFile)
    this.saveButton = iconButton('device-floppy', STRINGS.save, '', () => {
      this.saveToComputer(false);
    });
    this.saveAsButton = iconButton('file-pencil', STRINGS.saveAs, '', () => {
      this.saveToComputer(true);
    });
    this.importButton = iconButton(
      'file-import',
      STRINGS.seamlyImport,
      this.shortcutHint('import', STRINGS.seamlyImportHint),
      () => {
        if (!this.fileBusy) {
          importInput.click();
        }
      },
    );
    this.exportButton = iconButton(
      'file-export',
      STRINGS.seamlyExportMenu,
      this.shortcutHint('exportMeasurements', STRINGS.seamlyExportHint),
      () => {
        this.run(this.chooseExport());
      },
    );
    this.addButton = plainButton(STRINGS.measureAdd, STRINGS.measureAddHint, () => {
      this.run(this.addMeasurement());
    });
    this.deleteButton = plainButton(STRINGS.measureDelete, STRINGS.measureDeleteHint, () => {
      this.run(this.deleteChosen());
    });
    this.upButton = plainButton(STRINGS.measureUp, STRINGS.measureUpHint, () => {
      this.run(this.moveChosen(-1));
    });
    this.downButton = plainButton(STRINGS.measureDown, STRINGS.measureDownHint, () => {
      this.run(this.moveChosen(1));
    });
    this.renameSizeButton = plainButton(STRINGS.measureRenameSize, STRINGS.measureRenameSizeHint, () => {
      this.run(this.renameSize());
    });
    this.deleteSizeButton = plainButton(STRINGS.measureDeleteSize, STRINGS.measureDeleteSizeHint, () => {
      this.run(this.deleteSize());
    });
    this.sizeLeftButton = plainButton(STRINGS.measureSizeLeft, STRINGS.measureSizeLeftHint, () => {
      this.run(this.moveSize(-1));
    });
    this.sizeRightButton = plainButton(STRINGS.measureSizeRight, STRINGS.measureSizeRightHint, () => {
      this.run(this.moveSize(1));
    });
    // Apart from the measurement buttons, as the desktop's three gaps
    this.sizeButtons = document.createElement('div');
    this.sizeButtons.className = 'size-buttons';
    this.addSizeButton = plainButton(STRINGS.measureAddSize, STRINGS.measureAddSizeHint, () => {
      this.run(this.addSize());
    });
    this.sizeButtons.append(
      this.addSizeButton,
      this.renameSizeButton,
      this.deleteSizeButton,
      this.sizeLeftButton,
      this.sizeRightButton,
    );
  }

  start(): void {
    element('set-name-label', HTMLElement).textContent = STRINGS.measureSetName;
    element('set-notes-label', HTMLElement).textContent = STRINGS.measureNotes;
    element('show-in-label', HTMLElement).textContent = STRINGS.measureShowIn;
    empty.textContent = STRINGS.measureEmpty;
    const divider = document.createElement('span');
    divider.className = 'divider';
    const openButton = iconButton(
      'folder-open',
      STRINGS.open,
      this.shortcutHint('open', STRINGS.measureOpenHint),
      () => {
        this.run(this.chooseOpen());
      },
    );
    toolbar.append(openButton, this.saveButton);
    // A download asks where to put it anyway
    if (this.files !== undefined) {
      toolbar.append(this.saveAsButton);
    }
    const secondDivider = document.createElement('span');
    secondDivider.className = 'divider';
    const thirdDivider = document.createElement('span');
    thirdDivider.className = 'divider';
    // In the desktop's order
    toolbar.append(
      divider,
      this.undoButton,
      this.redoButton,
      secondDivider,
      this.importButton,
      this.exportButton,
      thirdDivider,
      this.checkButton,
      this.stopCheckButton,
    );
    // Capture file shortcuts before the editable grid handles its own keys.
    const commands = {
      open: pressing(openButton),
      save: (): void => {
        this.saveHome(false);
      },
      saveAs: (): void => {
        this.saveHome(true);
      },
      import: pressing(this.importButton),
      exportMeasurements: pressing(this.exportButton),
      undo: pressing(this.undoButton),
      redo: pressing(this.redoButton),
    };
    window.addEventListener('keydown', (event) => this.keyDown(event, commands), true);
    left.append(this.patternCheck.element);
    patternInput.addEventListener('change', () => {
      const file = patternInput.files?.[0];
      patternInput.value = '';
      if (file !== undefined) {
        this.run(this.checkPattern(file));
      }
    });
    for (const box of [nameBox, notesBox]) {
      // Enter, or leaving the field, commits it, as the desktop's EditingDone
      box.addEventListener('change', () => {
        this.run(this.commitHeader());
      });
      box.addEventListener('keydown', (event) => {
        if (event.key === 'Escape') {
          box.value = box === nameBox ? this.document.state.name : this.document.state.notes;
        }
      });
    }
    tableButtons.append(this.addButton, this.deleteButton, this.upButton, this.downButton, this.sizeButtons);
    openInput.addEventListener('change', () => {
      const file = openInput.files?.[0];
      openInput.value = '';
      if (file !== undefined) {
        this.run(this.openFile(file));
      }
    });
    importInput.addEventListener('change', () => {
      const file = importInput.files?.[0];
      importInput.value = '';
      if (file !== undefined) {
        this.run(this.importFile(file));
      }
    });
    for (const unit of MEASURE_UNITS) {
      showIn.add(new Option(unit, unit, unit === this.document.unit, unit === this.document.unit));
    }
    showIn.addEventListener('change', () => {
      const unit = MEASURE_UNITS.find((each) => each === showIn.value);
      if (unit !== undefined) {
        this.run(this.showIn(unit));
      }
    });
    tableBar.append(this.sidePanelToggle());
    this.grid.element.addEventListener('mouseover', (event) => {
      const row = event.target instanceof Element ? event.target.closest('tr') : null;
      this.gridHover = row?.dataset.key ?? '';
      this.showHighlight();
    });
    this.grid.element.addEventListener('mouseleave', () => {
      this.gridHover = '';
      this.showHighlight();
    });
    this.document.addListener(() => {
      this.showState();
    });
    this.showState();
    this.autosave.start();
    window.addEventListener('beforeunload', (event) => {
      if (this.document.state.modified) {
        event.preventDefault();
      }
    });
    keepOffline(
      toolbar,
      async () => {
        if (!(await this.grid.finishCell())) {
          throw new Error(STRINGS.measureSaveRefused);
        }
        await this.commitHeader();
        await this.autosave.flush();
      },
      showFailure,
    ).catch((error: unknown) => {
      console.warn('not kept for offline use', error);
    });
    this.run(this.loadCatalogue());
    this.run(this.openHanded());
  }

  // The set and pattern the design app handed over with Edit in Measurements
  // App: the set opened and the pattern checked against it; else the file
  // the address names; else the work a closed tab left is offered
  private async openHanded(): Promise<void> {
    const handoff = await receiveHandedFiles();
    const set = handoff?.files.find((each) => each.name.toLowerCase().endsWith(MEASUREMENTS_EXTENSION));
    const path = handoff === undefined || set === undefined ? pathFromAddress() : undefined;
    if (set !== undefined || path !== undefined) {
      this.leaveFilesTab();
    }
    this.filesPanel.start();
    if (handoff === undefined || set === undefined) {
      await (path === undefined ? this.offerLeftOver() : this.openAddressed(path));
      return;
    }
    await this.openFile(new File([set.text], set.name), set.handle);
    this.link = handoff.link;
    const pattern = handoff.files.find((each) => each.name.toLowerCase().endsWith(PATTERN_EXTENSION));
    if (pattern !== undefined) {
      await this.checkPattern(new File([pattern.text], pattern.name));
    }
  }

  // The cloud storage file the address names, then the work a closed tab
  // left. When the file is not opened, its message stays, and the work waits
  // for the next start.
  private async openAddressed(path: string): Promise<void> {
    const got = await readAddressed(this.files, path, () => {
      this.run(this.openAddressed(path));
    });
    if (!('file' in got)) {
      message.replaceChildren(got.problem);
      if (got.action !== undefined) {
        const [caption, action] = got.action;
        message.append(' ', plainButton(caption, caption, action));
      }
      return;
    }
    if (!got.file.name.toLowerCase().endsWith(MEASUREMENTS_EXTENSION)) {
      showMessage(STRINGS.measureNotASet(got.file.name));
      return;
    }
    await this.openFile(got.file, got.handle);
    await this.offerLeftOver();
  }

  // Nothing depends on the catalogue, so without it the table still works
  private async loadCatalogue(): Promise<void> {
    const response = await fetch(new URL('./measurement-catalogue.json', import.meta.url));
    if (!response.ok) {
      showMessage(STRINGS.catalogueFailed(`${String(response.status)} ${response.statusText}`));
      return;
    }
    try {
      await this.document.loadCatalogue(await response.text());
    } catch (error: unknown) {
      if (error instanceof EngineError) {
        showMessage(STRINGS.catalogueFailed(error.message));
        return;
      }
      throw error;
    }
  }

  private showHighlight(): void {
    this.figure.highlight = this.gridHover === '' ? this.shownKey : this.gridHover;
  }

  private async showIn(unit: MeasureUnit): Promise<void> {
    await this.document.showIn(unit);
    this.catalogue.showUnit();
  }

  // A save, one that goes wrong said as any not done
  private runSave(pending: Promise<void>): void {
    pending.catch((error: unknown) => {
      console.error(error);
      showNotSaved(STRINGS.failed(error instanceof Error ? error.message : String(error)));
    });
  }

  private run(pending: Promise<void>): void {
    pending.catch(showFailure);
  }

  private shortcutHint(command: string, hint: string): string {
    const keys = this.shortcuts.get(command) ?? '';
    return keys === '' ? hint : `${hint} (${shortcutText(keys)})`;
  }

  private keyDown(event: KeyboardEvent, commands: Record<string, () => void>): void {
    // A modal dialog takes the keys it wants itself, and the window none
    if (document.querySelector('dialog[open]') !== null) {
      return;
    }
    const target = event.target;
    const editing =
      target instanceof HTMLInputElement ||
      target instanceof HTMLTextAreaElement ||
      target instanceof HTMLSelectElement ||
      (target instanceof HTMLElement && target.isContentEditable);
    for (const [command, action] of Object.entries(commands)) {
      if (editing && (command === 'undo' || command === 'redo')) {
        continue;
      }
      const shortcut = parseShortcut(this.shortcuts.get(command) ?? '');
      if (shortcut !== undefined && matchesShortcut(event, shortcut)) {
        event.preventDefault();
        event.stopPropagation();
        action();
        return;
      }
    }
  }

  // The toolbar's Open and Ctrl+O: a file on this computer
  private async chooseOpen(): Promise<void> {
    if (this.fileBusy) {
      return;
    }
    if (this.files === undefined) {
      openInput.click();
      return;
    }
    const handle = await this.files.computer.openMeasurements(this.fileHandle);
    if (handle !== undefined) {
      await this.openFile(await this.files.read(handle), handle);
    }
  }

  // The Files tab's Open: a set in cloud storage
  private async openChosen(choice: CloudChoice): Promise<void> {
    const files = this.files;
    const handle = await files?.latest(choice);
    if (files !== undefined && handle !== undefined) {
      await this.openFile(await files.read(handle), handle);
    }
  }

  // The Files tab the app opened with gives way to Body; one the user opened
  // stays, and a folded panel stays folded
  private leaveFilesTab(): void {
    if (this.filesTabWaits) {
      this.filesTabWaits = false;
      this.side.turnTo('body');
    }
  }

  // On a narrow screen the side panel is under the table, and folds away
  // whole: a button over the table shows and hides it, and one at its foot
  // hides it too, and brings the table back into view. Beside the table it
  // folds down to its icons, as in the other apps.
  private sidePanelToggle(): HTMLButtonElement {
    const button = document.createElement('button');
    button.type = 'button';
    button.id = 'side-toggle';
    button.setAttribute('aria-controls', sideElement.id);
    const image = document.createElement('img');
    image.src = 'icons/layout-sidebar-right.svg';
    image.alt = '';
    button.append(image);
    const show = (folded: boolean): void => {
      mainArea.classList.toggle('side-hidden', folded);
      button.title = folded ? STRINGS.showSidePanel : STRINGS.hideSidePanel;
      button.setAttribute('aria-label', button.title);
      button.setAttribute('aria-expanded', String(!folded));
    };
    this.side.foldChanged = show;
    button.addEventListener('click', () => {
      this.side.setFolded(!this.side.isFolded);
      if (!this.side.isFolded) {
        // Under the table, so brought into view
        sideElement.scrollIntoView({ block: 'start' });
      }
    });
    const footButton = iconButton('layout-sidebar-right', STRINGS.hideSidePanel, STRINGS.hideSidePanel, () => {
      this.side.setFolded(true);
      mainArea.scrollTop = 0;
      button.focus();
    });
    footButton.id = 'side-hide';
    footButton.setAttribute('aria-controls', sideElement.id);
    sideElement.append(footButton);
    show(this.side.isFolded);
    return button;
  }

  // Opened as any file without a handle, so Save asks where to put it
  private async openExample(path: string): Promise<void> {
    const file = await fetchExampleFile(new URL(`examples/${path}`, window.location.href));
    if (file === undefined) {
      showMessage(STRINGS.exampleMissing(baseName(path)));
      return;
    }
    await this.openFile(file);
  }

  private async mayReplace(): Promise<boolean> {
    const committed = await this.grid.finishCell();
    await this.commitHeader();
    return (committed && !this.document.state.modified) || window.confirm(STRINGS.measureDiscardChanges);
  }

  // A file that cannot be read keeps the set open, and says why. Changes not
  // saved are dropped only when the user agrees.
  private async openFile(file: File, handle?: StoredFile): Promise<void> {
    if (this.fileBusy) {
      return;
    }
    if (!file.name.toLowerCase().endsWith(MEASUREMENTS_EXTENSION)) {
      showMessage(STRINGS.measureNotASet(file.name));
      return;
    }
    this.fileBusy = true;
    try {
      if (!(await this.mayReplace())) {
        return;
      }
      const text = await file.text();
      await this.document.open(text, file.name);
      this.leaveFilesTab();
      this.link = '';
      this.fileHandle = handle;
      this.diskText = handle === undefined ? undefined : text;
      showMessage(STRINGS.measureOpened(file.name));
    } catch (error: unknown) {
      if (error instanceof EngineError) {
        showMessage(STRINGS.measureOpenFailed(file.name, error.message));
        return;
      }
      throw error;
    } finally {
      this.fileBusy = false;
    }
  }

  // As the desktop's Import: the file becomes a new set, named after it, not
  // saved and with nothing to undo, and the report says what changed. One
  // that cannot be read keeps the set open, and says why.
  private async importFile(file: File): Promise<void> {
    if (this.fileBusy) {
      return;
    }
    const dot = file.name.lastIndexOf('.');
    const extension = dot < 0 ? '' : file.name.slice(dot).toLowerCase();
    if (!SEAMLY_EXTENSIONS.has(extension)) {
      showMessage(STRINGS.seamlyNotAFile(file.name));
      return;
    }
    this.fileBusy = true;
    let report: ImportReport;
    try {
      if (!(await this.mayReplace())) {
        return;
      }
      report = await this.document.importSeamly(
        await file.text(),
        file.name,
        `${file.name.slice(0, dot)}${MEASUREMENTS_EXTENSION}`,
      );
      this.leaveFilesTab();
      this.fileHandle = undefined;
      this.diskText = undefined;
    } catch (error: unknown) {
      if (error instanceof EngineError) {
        showMessage(error.message);
        return;
      }
      throw error;
    } finally {
      this.fileBusy = false;
    }
    showMessage(STRINGS.seamlyImported(file.name));
    const lines = [
      STRINGS.seamlyImportCounts(report.count, report.translated.length, report.kept.length, report.corrected.length),
    ];
    for (const [heading, section] of [
      [STRINGS.seamlyImportNotes, report.notes],
      [STRINGS.seamlyImportCorrected, report.corrected],
      [STRINGS.seamlyImportKept, report.kept],
      [STRINGS.seamlyImportTranslated, report.translated],
    ] as const) {
      if (section.length > 0) {
        lines.push('', heading, ...section.map((line) => `  ${line}`));
      }
    }
    this.reportDialog.open(STRINGS.seamlyImported(file.name), lines);
  }

  // As the desktop's Export: the cell being edited is committed first, and an
  // individual file from a size table holds the size whose column the chosen
  // cell is in. The file is downloaded, and what could not be carried over
  // exactly is reported.
  private async chooseExport(): Promise<void> {
    if (this.document.state.rows.length === 0 || !(await this.grid.finishCell())) {
      return;
    }
    await this.commitHeader();
    const sizes = this.document.state.sizes;
    const size = sizes.length === 0 ? undefined : Math.max(0, this.grid.chosenSize);
    const base = this.document.fileName.replace(/\.slm$/iu, '');
    this.exportDialog.open(size === undefined ? undefined : sizes[size], async (kind: SeamlyKind) => {
      const name = `${base}.${kind}`;
      let notes: string[];
      try {
        const exported = await this.document.exportSeamly(kind, size);
        downloadText(name, exported.text, 'application/xml');
        notes = exported.notes;
      } catch (error: unknown) {
        if (error instanceof EngineError) {
          return STRINGS.seamlyExportFailed(name, error.message);
        }
        throw error;
      }
      showMessage(STRINGS.downloaded(name));
      if (notes.length > 0) {
        this.reportDialog.open(STRINGS.seamlyExported(name), notes);
      }
      return undefined;
    });
  }

  // Ctrl+S and Ctrl+Shift+S: the set to its home, the place it was opened
  // from or last saved to; one with none yet is saved to this computer
  private saveHome(saveAs: boolean): void {
    const home = this.cloudHome;
    if (home === undefined) {
      this.saveToComputer(saveAs);
    } else if (saveAs) {
      this.side.open('files');
      this.filesPanel.askName();
    } else {
      this.runSave(this.saveTo(async () => Promise.resolve(home)));
    }
  }

  // The toolbar's Save and Save as, always to this computer: to the set's
  // file when it is here, else to one the user chooses. Without File System
  // Access it is downloaded, and the browser asks where or puts it in
  // Downloads.
  private saveToComputer(saveAs: boolean): void {
    if (this.files === undefined) {
      this.run(this.download());
      return;
    }
    const home = saveAs || isCloudFile(this.fileHandle) ? undefined : this.fileHandle;
    this.runSave(
      this.saveTo(
        async ({ computer }) => home ?? computer.chooseSave(this.document.fileName, 'measurements', this.fileHandle),
      ),
    );
  }

  private async download(): Promise<void> {
    const name = this.document.fileName;
    if (name === '' || this.fileBusy) {
      return;
    }
    this.fileBusy = true;
    try {
      const text = await this.textToSave();
      if (text !== undefined) {
        downloadText(name, text);
        await this.document.saved(text, name);
        announceSaved({ name, text, handle: undefined, link: this.link });
        showMessage(STRINGS.downloaded(name));
      }
    } finally {
      this.fileBusy = false;
    }
  }

  // The set's text, with what is being typed; undefined when that is refused
  private async textToSave(): Promise<string | undefined> {
    if (!(await this.grid.finishCell())) {
      showMessage(STRINGS.measureSaveRefused);
      return undefined;
    }
    await this.commitHeader();
    return this.document.text();
  }

  // Writes the set to the file chosen, which becomes its home
  private async saveTo(choose: (files: Storage) => Promise<StoredFile | undefined>): Promise<void> {
    const files = this.files;
    if (files === undefined || this.document.fileName === '' || this.fileBusy) {
      return;
    }
    this.fileBusy = true;
    const home = this.fileHandle;
    try {
      // The picker or permission request needs the button's user activation
      const handle = await choose(files);
      if (handle === undefined) {
        return;
      }
      if (handle === home && !(await files.mayWrite(handle))) {
        showNotSaved(STRINGS.writeRefused(files.nameOf(handle)));
        return;
      }
      const text = await this.textToSave();
      if (text === undefined) {
        return;
      }
      // Changed by another program; cloud storage checks the version itself
      if (
        home !== undefined &&
        !isCloudFile(handle) &&
        (await files.same(handle, home)) &&
        (await (await files.read(handle)).text()) !== this.diskText
      ) {
        showNotSaved(STRINGS.measureFileChanged(files.nameOf(handle)));
        return;
      }
      const result = await files.write(handle, text);
      if (!result.written) {
        this.showSaveFailed(files, result, files.nameOf(handle));
        return;
      }
      const name = files.nameOf(result.file);
      this.fileHandle = result.file;
      this.diskText = text;
      await this.document.saved(text, name);
      announceSaved({ name, text, handle: result.file, link: this.link });
      this.filesPanel.refresh();
      this.showSaved(files, home, result);
    } finally {
      this.fileBusy = false;
    }
  }

  // What a save did: where Ctrl+S now saves the set, when that is the other place
  private showSaved(files: Storage, before: StoredFile | undefined, result: WriteDone): void {
    const home = result.file;
    const name = files.nameOf(home);
    const cloudName = files.cloud?.name;
    if (cloudName === undefined || before === undefined || isCloudFile(before) === isCloudFile(home)) {
      showMessage(savedText(result, name));
      return;
    }
    const keys = shortcutText(this.shortcuts.get('save') ?? '');
    showMessage(isCloudFile(home) ? STRINGS.savedInCloud(name, cloudName, keys) : STRINGS.savedOnComputer(name, keys));
  }

  // A save of the file open not done, with Save as, and Open that version
  // for a file changed in the storage since it was opened
  private showSaveFailed(files: Storage, result: WriteFailure, name: string): void {
    const failed = saveFailed(
      result,
      name,
      () => {
        this.saveHome(true);
      },
      (current) => {
        this.run(this.openCurrent(files, current));
      },
    );
    showNotSaved(failed.text, failed.actions);
  }

  // The set as it now is in the storage; openFile drops the changes here only when the user agrees
  private async openCurrent(files: Storage, current: StoredFile): Promise<void> {
    await this.openFile(await files.read(current), current);
  }

  private async offerLeftOver(): Promise<void> {
    const [work] = await this.autosave.leftOver();
    if (work === undefined) {
      return;
    }
    const text = STRINGS.workLeftOver(work.fileName, new Date(work.time).toLocaleString());
    const open = plainButton(STRINGS.workOpen, STRINGS.workOpen, () => {
      this.run(this.openWork(work));
    });
    const discard = plainButton(STRINGS.workDiscard, STRINGS.workDiscard, () => {
      this.run(this.discardWork(work));
    });
    message.replaceChildren(text, ' ', open, ' ', discard);
  }

  private async discardWork(work: Work): Promise<void> {
    await this.autosave.discard(work);
    showMessage('');
    await this.offerLeftOver();
  }

  private async openWork(work: Work): Promise<void> {
    if (this.fileBusy) {
      return;
    }
    this.fileBusy = true;
    try {
      if (!(await this.mayReplace())) {
        return;
      }
      const texts = await this.autosave.texts(work);
      await this.document.open(texts.get(WORK_SET) ?? '', work.fileName);
      this.leaveFilesTab();
      this.fileHandle = work.handles[WORK_SET];
      this.diskText = texts.get(WORK_DISK_TEXT);
      this.workKept = false;
      await this.document.markUnsaved();
      await this.autosave.flush();
      if (this.workKept) {
        await this.autosave.discard(work);
      }
      showMessage(STRINGS.workOpened(work.fileName));
    } finally {
      this.fileBusy = false;
    }
  }

  // A file that is not a pattern, or does not read as one, says why, and
  // the check before stays
  private async checkPattern(file: File): Promise<void> {
    if (!file.name.toLowerCase().endsWith(PATTERN_EXTENSION)) {
      showMessage(STRINGS.notAPattern(file.name));
      return;
    }
    try {
      await this.document.checkPattern(file.name, await file.text());
    } catch (error: unknown) {
      if (error instanceof EngineError) {
        showMessage(error.message);
        return;
      }
      throw error;
    }
    showMessage(STRINGS.checkingPattern(file.name));
  }

  // As the desktop's Add or go to it: a key the set lacks is added, and a
  // value it is short of is gone to, at that size
  private async fixMissing(item: MissingMeasurement): Promise<void> {
    const [size] = item.sizes;
    if (size !== undefined) {
      await this.grid.chooseValue(item.key, Math.max(0, this.document.state.sizes.indexOf(size)));
      return;
    }
    try {
      await this.document.addMissing(item.key);
    } catch (error: unknown) {
      if (error instanceof EngineError) {
        showMessage(error.message);
        return;
      }
      throw error;
    }
    await this.grid.chooseValue(item.key);
  }

  // The fields' text, where it differs from the set's, as the desktop's
  // HeaderDone; each change one undo step
  private async commitHeader(): Promise<void> {
    if (this.document.fileName === '') {
      return;
    }
    if (nameBox.value !== this.document.state.name) {
      await this.document.setName(nameBox.value);
    }
    if (notesBox.value !== this.document.state.notes) {
      await this.document.setNotes(notesBox.value);
    }
  }

  // A new measurement at the end, its key open to type, as on the desktop
  private async addMeasurement(): Promise<void> {
    await this.grid.editKey(await this.document.add());
  }

  // Asked first, as on the desktop, since patterns name it by its key
  private async deleteChosen(): Promise<void> {
    const key = this.grid.chosenKey;
    if (key === undefined || !window.confirm(STRINGS.measureDeleteQuestion(key))) {
      return;
    }
    await this.document.delete(key);
    this.grid.showSelection([]);
    this.refreshButtons();
  }

  // One place up (-1) or down (1); it stays chosen
  private async moveChosen(step: number): Promise<void> {
    const key = this.grid.chosenKey;
    const index = this.chosenIndex();
    if (key !== undefined && index >= 0) {
      await this.document.move(key, index + step);
    }
  }

  // A name refused, or the last size, says why in the status bar, as the
  // desktop's message does
  private async sizeEdit(edit: Promise<void>): Promise<void> {
    try {
      await edit;
    } catch (error: unknown) {
      if (error instanceof EngineError) {
        showMessage(error.message);
        return;
      }
      throw error;
    }
  }

  private async addSize(): Promise<void> {
    const name = window.prompt(STRINGS.measureSizePrompt, '');
    if (name !== null) {
      await this.sizeEdit(this.document.addSize(name));
    }
  }

  private async renameSize(): Promise<void> {
    const size = this.grid.chosenSize;
    const old = this.document.state.sizes[size];
    if (old === undefined) {
      return;
    }
    const name = window.prompt(`${STRINGS.measureRenameSizePrompt(old)}\n${STRINGS.measureSizePrompt}`, old);
    if (name !== null && name !== old) {
      await this.sizeEdit(this.document.renameSize(size, name));
    }
  }

  // Asked first, as on the desktop
  private async deleteSize(): Promise<void> {
    const size = this.grid.chosenSize;
    const name = this.document.state.sizes[size];
    if (name !== undefined && window.confirm(STRINGS.measureDeleteSizeQuestion(name))) {
      await this.sizeEdit(this.document.deleteSize(size));
      this.refreshButtons();
    }
  }

  // One column left (-1) or right (1); the chosen cell goes with it
  private async moveSize(step: number): Promise<void> {
    const size = this.grid.chosenSize;
    const index = size + step;
    if (size >= 0 && index >= 0 && index < this.document.state.sizes.length) {
      await this.document.moveSize(size, index);
      this.grid.chooseSize(index);
    }
  }

  // The chosen measurement's row, or -1
  private chosenIndex(): number {
    return this.document.state.rows.findIndex((row) => row.key === this.grid.chosenKey);
  }

  private refreshButtons(): void {
    const state = this.document.state;
    const index = this.chosenIndex();
    this.undoButton.disabled = !state.canUndo;
    this.undoButton.title = this.shortcutHint('undo', state.canUndo ? STRINGS.undoStep(state.undo) : STRINGS.undoHint);
    this.redoButton.disabled = !state.canRedo;
    this.redoButton.title = this.shortcutHint('redo', STRINGS.redoHint);
    this.saveButton.disabled = this.document.fileName === '';
    this.saveAsButton.disabled = this.saveButton.disabled;
    this.addButton.disabled = this.document.fileName === '';
    this.exportButton.disabled = state.rows.length === 0;
    this.checkButton.disabled = this.document.fileName === '';
    this.stopCheckButton.disabled = state.pattern === '';
    this.deleteButton.disabled = index < 0;
    this.upButton.disabled = index <= 0;
    this.downButton.disabled = index < 0 || index >= state.rows.length - 1;
    const size = this.grid.chosenSize;
    this.addSizeButton.disabled = this.document.fileName === '';
    this.renameSizeButton.disabled = size < 0;
    this.deleteSizeButton.disabled = size < 0;
    this.sizeLeftButton.disabled = size <= 0;
    this.sizeRightButton.disabled = size < 0 || size >= state.sizes.length - 1;
    document.body.dataset.undo = state.canUndo ? state.undo : '';
  }

  // The title, the Files tab and the Save buttons' hints: the file open, and where its home is
  private showFile(): void {
    const modified = this.document.state.modified;
    const fileName = this.document.fileName;
    const home = this.cloudHome;
    const name = home === undefined ? fileName : STRINGS.fileInCloud(fileName, this.files?.cloud?.name ?? '');
    const shown = modified ? `${STRINGS.modifiedMark} ${name}` : name;
    document.title = fileName === '' ? STRINGS.measureApp : `${shown} — ${STRINGS.measureApp}`;
    this.filesPanel.showFile(home, fileName, modified);
    const saveHint = this.files === undefined ? STRINGS.measureSaveHint : STRINGS.measureSaveToFileHint;
    // The keys save to the set's home, so the buttons name them only when that is here
    this.saveButton.title = home === undefined ? this.shortcutHint('save', saveHint) : saveHint;
    this.saveAsButton.title =
      home === undefined ? this.shortcutHint('saveAs', STRINGS.measureSaveAsHint) : STRINGS.measureSaveAsHint;
  }

  private showState(): void {
    const state = this.document.state;
    const fileName = this.document.fileName;
    this.showFile();
    // A field with text not yet committed keeps it, as the desktop's field
    // being typed in, unless another set was opened
    const opened = this.document.generation !== this.shownGeneration;
    this.shownGeneration = this.document.generation;
    for (const [box, text, before] of [
      [nameBox, state.name, this.shownName],
      [notesBox, state.notes, this.shownNotes],
    ] as const) {
      if (opened || box.value === before) {
        box.value = text;
      }
      box.disabled = fileName === '';
    }
    this.shownName = state.name;
    this.shownNotes = state.notes;
    // The table once a set is open, else a line saying to open one
    if (fileName === '') {
      table.replaceChildren(empty);
    } else if (!table.contains(this.grid.element)) {
      table.replaceChildren(this.grid.element);
    }
    this.grid.showSet(opened);
    this.catalogue.refresh();
    this.figure.refresh();
    this.patternCheck.refresh();
    this.refreshButtons();
  }
}

async function main(): Promise<void> {
  showMessage(STRINGS.loading);
  const { engine } = await Engine.start(
    new URL('./worker.js', import.meta.url),
    new URL('./engine_lib.wasm', import.meta.url),
  );
  // Before anything shows its text
  await loadStrings(engine);
  const tables = await engine.call('measurements_tables');
  readTextLimits(tables);
  limitBox(nameBox, 'title');
  limitBox(notesBox, 'notes');
  const shortcuts = new Map(
    recordsField(tables, 'shortcuts').map((row): [string, string] => [
      stringField(row, 'command') ?? '',
      stringField(row, 'keys') ?? '',
    ]),
  );
  // Show in starts at the user's unit; a change there lasts for the session
  const preferences = await loadPreferences(engine);
  new MeasurementsApp(engine, shortcuts, await createStorage(), preferences?.measureUnit ?? 'mm').start();
  toolbar.append(
    helpBox(parseAbout(await engine.call('editor_about')), {
      title: STRINGS.measureApp,
      summary: STRINGS.measurementsSummary,
      logo: 'opensloper-measure.svg',
      section: 'measure/',
    }),
  );
  showMessage('');
  document.body.dataset.ready = 'true';
}

main().catch(showFailure);
