// The web Publish app, as Sloper.Publish.MainForm: starts the engine and opens
// a layout with its patterns and measurement files, or patterns to start a
// layout, as the desktop's Open does. The preview shows its pages and pieces;
// the toolbar saves, undoes, prints (the PDF in the browser's viewer) and
// exports, each file a download; Machine DXF stays a desktop export. The side
// panel has the Pieces tab, which turns, flips and unplaces the selected
// piece, places and packs, and holds the tray, and the Problems tab at its
// foot. The title names the layout, and the status bar has a message and the
// count of problems, which opens the Problems tab. Files are opened and saved
// through the storage (storage.ts) and given to the engine as text.
import { LayoutDocument } from '../document/layoutDocument.ts';
import { Autosave, type Work } from '../ui/autosave.ts';
import { LAYOUT_EXTENSION, MEASUREMENTS_EXTENSION, PATTERN_EXTENSION } from '../ui/fileAccess.ts';
import {
  createStorage,
  saveFailed,
  type Storage,
  type StoredFile,
  type WriteFailure,
  writeFailed,
} from '../ui/storage.ts';
import { loadPreferences } from '../ui/userSettings.ts';
import { keepOffline } from '../ui/offline.ts';
import type { Vec2 } from '../editor/view.ts';
import { Engine } from '../engine/engine.ts';
import { booleanField, numberField, recordsField, stringField, stringsField } from '../engine/replies.ts';
import { baseName, downloadBlob, downloadText, splitExtension } from '../ui/download.ts';
import { fetchExampleFile } from '../ui/examples.ts';
import { PreviewCanvas } from '../ui/previewCanvas.ts';
import { ProblemsPanel } from '../ui/problemsPanel.ts';
import { SideTabs } from '../ui/sideTabs.ts';
import { matchesShortcut, parseShortcut, shortcutText } from '../ui/shortcuts.ts';
import { helpBox, parseAbout } from '../ui/help.ts';
import { readTextLimits } from '../ui/limits.ts';
import { loadStrings, STRINGS } from '../ui/strings.ts';
import { PUBLISH_EXAMPLES } from './examples.ts';
import { InfoTab } from './infoTab.ts';
import { MaterialsTab } from './materialsTab.ts';
import { NotesTab } from './notesTab.ts';
import { OutputTab } from './outputTab.ts';
import { PatternsTab } from './patternsTab.ts';
import { PrintDialog } from './printDialog.ts';
import { PiecesTab } from './piecesTab.ts';
import { receiveHandedFiles } from '../ui/appHandoff.ts';
import { pathFromAddress, readAddressed } from '../ui/openFromAddress.ts';

// The desktop's icons for the toolbar's commands and the side panel's tabs
// (APP_ICON_NAMES)
const ICONS = {
  open: 'folder-open',
  save: 'device-floppy',
  saveAs: 'file-pencil',
  // Web only: the file's page in cloud storage
  manage: 'cloud-cog',
  undo: 'arrow-back-up',
  redo: 'arrow-forward-up',
  zoomIn: 'zoom-in',
  zoomOut: 'zoom-out',
  fit: 'zoom-scan',
  zoomArea: 'zoom-in-area',
  print: 'printer',
  exportPdf: 'file-type-pdf',
  exportSvg: 'file-type-svg',
  exportDxf: 'file-vector',
  patternsTab: 'files',
  piecesTab: 'puzzle',
  materialsTab: 'texture',
  infoTab: 'id-badge',
  notesTab: 'notes',
  outputTab: 'printer',
  problemsTab: 'alert-triangle',
} as const;

// The names of the texts kept as work in progress: the layout's, and each
// file its sources were given, by its path
const WORK_LAYOUT = 'layout';
const WORK_FILE = 'file:';
// And of the files it came from
const WORK_LAYOUT_HANDLE = 'layout';
const WORK_SOURCES_HANDLE = 'sources';

function isSet(path: string): boolean {
  return path.toLowerCase().endsWith(MEASUREMENTS_EXTENSION);
}

// Name, or else the next free name of its stem, as size-table2.slm
function freeName(name: string, taken: ReadonlySet<string>): string {
  if (!taken.has(name)) {
    return name;
  }
  const [stem, extension] = splitExtension(name);
  let number = 2;
  while (taken.has(`${stem}${String(number)}${extension}`)) {
    number++;
  }
  return `${stem}${String(number)}${extension}`;
}

// A file the layout's sources read, recorded at another path
interface Move {
  from: string;
  to: string;
}

// What keeping a layout's files with it did: whether the layout may be
// saved, whether the user declined to copy its files, what to say, if
// anything, and the files recorded at other paths, put back when the layout
// is not saved after all
interface SourcesKept {
  ok: boolean;
  declined?: boolean;
  note: string;
  moves: Move[];
}

// The Problems tab's keys, as the desktop's: what a problem names
const PLACEMENT_KEY = 'placement:';
const NOTE_KEY = 'note:';

// The layout's exports, as the engine names them, with their files' types
const EXPORTS = [
  { format: 'pdf', extension: '.pdf', type: 'application/pdf' },
  { format: 'svg', extension: '.svg', type: 'image/svg+xml' },
  { format: 'dxf', extension: '.dxf', type: 'application/dxf' },
] as const;

// The toolbar's buttons that keys work, by the engine's names for the
// commands (publish_tables); the keys click the button, so they do nothing
// while it is disabled.
const KEY_BUTTONS: [command: string, button: string][] = [
  ['open', 'open'],
  ['save', 'save'],
  ['saveAs', 'saveAs'],
  ['print', 'print'],
  ['exportPDF', 'exportPdf'],
  ['undo', 'undo'],
  ['redo', 'redo'],
  ['zoomIn', 'zoomIn'],
  ['zoomOut', 'zoomOut'],
  ['fit', 'fit'],
  ['toolZoom', 'zoomArea'],
];
// Commands left to a field being typed in, which has its own
const FIELD_COMMANDS = new Set(['undo', 'redo', 'toolZoom']);

// Whether keys go to what has the focus: a field, a list or a choice
function typingIn(target: EventTarget | null): boolean {
  return (
    target instanceof HTMLInputElement ||
    target instanceof HTMLTextAreaElement ||
    target instanceof HTMLSelectElement ||
    (target instanceof HTMLElement && target.isContentEditable)
  );
}

function element<T extends HTMLElement>(id: string, type: new () => T): T {
  const found = document.getElementById(id);
  if (!(found instanceof type)) {
    throw new Error(`the page has no #${id}`);
  }
  return found;
}

const toolbar = element('toolbar', HTMLElement);
const message = element('message', HTMLElement);
const problemCount = element('problem-count', HTMLElement);
const openInput = element('open-input', HTMLInputElement);
const previewElement = element('preview', HTMLCanvasElement);
const sideElement = element('side', HTMLElement);

function showMessage(text: string): void {
  message.textContent = text;
}

// A message with buttons after it, as the design page's
function showActions(text: string, actions: [caption: string, action: () => void][]): void {
  message.replaceChildren(text);
  for (const [caption, action] of actions) {
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = caption;
    button.addEventListener('click', action);
    message.append(' ', button);
  }
}

function showFailure(error: unknown): void {
  showMessage(STRINGS.failed(error instanceof Error ? error.message : String(error)));
  console.error(error);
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
  button.addEventListener('click', action);
  return button;
}

function hasExtension(file: File, extension: string): boolean {
  return file.name.toLowerCase().endsWith(extension);
}

function divider(): HTMLElement {
  const line = document.createElement('span');
  line.className = 'divider';
  return line;
}

function bytesOf(base64: string): Uint8Array<ArrayBuffer> {
  return Uint8Array.from(atob(base64), (character) => character.charCodeAt(0));
}

class PublishApp {
  private readonly document: LayoutDocument;
  private readonly preview: PreviewCanvas;
  private readonly side: SideTabs;
  private readonly patterns: PatternsTab;
  private readonly pieces: PiecesTab;
  private readonly materials: MaterialsTab;
  private readonly info: InfoTab;
  private readonly notes: NotesTab;
  private readonly output: OutputTab;
  private readonly printDialog: PrintDialog;
  private readonly problems: ProblemsPanel;
  private readonly buttons = new Map<string, HTMLButtonElement>();

  // Each command's keys, as Mod+Z, from the engine's tables
  private readonly shortcuts: ReadonlyMap<string, string>;
  // Where the browser lets files be opened and saved in place
  private readonly files: Storage | undefined;
  // The layout's file, once opened from one or saved to one; Save writes it
  private layoutFile: StoredFile | undefined;
  // The Manage file… button, there only with cloud storage
  private manageButton: HTMLButtonElement | undefined;

  private get layoutHandle(): StoredFile | undefined {
    return this.layoutFile;
  }

  // The Manage file… button shows for a file in cloud storage when the host has pages for it
  private set layoutHandle(handle: StoredFile | undefined) {
    this.layoutFile = handle;
    if (this.manageButton !== undefined) {
      this.manageButton.hidden = this.files?.manageAddress(handle) === undefined;
    }
  }

  private makeManageButton(): HTMLButtonElement {
    this.manageButton = this.button('manage', STRINGS.manageFile, STRINGS.manageFileHint, () => {
      this.manageFile();
    });
    this.manageButton.hidden = true;
    return this.manageButton;
  }

  // Opens the file's page in cloud storage in a new tab
  private manageFile(): void {
    const page = this.files?.manageAddress(this.layoutHandle);
    if (page !== undefined) {
      window.open(page, '_blank', 'noopener');
    }
  }
  // The file the paths the layout's sources record start from: the layout's,
  // or the pattern a new layout was started for
  private sourcesHandle: StoredFile | undefined;
  private saving = false;
  private readonly autosave: Autosave;
  // A layout started for a pattern whose files were not all chosen: once
  // they are found, it is started again with them, so every piece is placed
  private started: { pattern: string; files: Map<string, string> } | undefined;

  constructor(engine: Engine, shortcuts: ReadonlyMap<string, string>, storage: Storage | undefined) {
    this.files = storage;
    this.shortcuts = shortcuts;
    this.document = new LayoutDocument(engine);
    this.autosave = new Autosave(
      'publish',
      this.document,
      async () => this.snapshot(),
      () => ({
        fileName: this.document.fileName,
        handles: { [WORK_LAYOUT_HANDLE]: this.layoutHandle, [WORK_SOURCES_HANDLE]: this.sourcesHandle },
      }),
      (kept) => {
        // For the tests
        document.body.dataset.workKept = String(kept);
      },
    );
    this.preview = new PreviewCanvas(previewElement, this.document, {
      selectionChanged: (placement) => {
        document.body.dataset.selected = String(placement);
        this.showPieces();
      },
      // A note picked on the pages opens its details, as on the desktop
      zoomAreaChanged: (on) => {
        const button = this.buttons.get('zoomArea');
        button?.classList.toggle('chosen', on);
        button?.setAttribute('aria-pressed', String(on));
        showMessage(on ? STRINGS.zoomAreaStatus : this.document.state.summary);
      },
      noteChanged: (note) => {
        document.body.dataset.note = String(note);
        this.notes.choose(note);
        if (note >= 0) {
          this.side.open('notes');
        }
      },
      dropCopy: (index, at) => {
        this.run(this.placeCopy(index, at));
      },
      failed: showFailure,
    });
    this.side = new SideTabs(sideElement, window.matchMedia('(max-width: 640px)').matches);
    // In the desktop's order: patterns in, pieces placed, then output
    this.patterns = new PatternsTab(this.document, { message: showMessage, failed: showFailure });
    this.side.addSection('patterns', STRINGS.tabPatterns, ICONS.patternsTab, this.patterns);
    this.pieces = new PiecesTab({
      turn: () => {
        this.run(this.editSelected('publish_turn'));
      },
      flip: () => {
        this.run(this.editSelected('publish_flip'));
      },
      unplace: () => {
        this.run(this.unplace());
      },
      placeNew: () => {
        this.run(this.placeNew());
      },
      pack: () => {
        this.run(this.pack());
      },
      placeCopy: (index) => {
        this.run(this.placeCopy(index));
      },
    });
    this.side.addSection('pieces', STRINGS.tabPieces, ICONS.piecesTab, this.pieces);
    this.materials = new MaterialsTab(this.document, { failed: showFailure });
    this.side.addSection('materials', STRINGS.tabMaterials, ICONS.materialsTab, this.materials);
    this.info = new InfoTab(this.document, { failed: showFailure });
    this.side.addSection('info', STRINGS.tabInfo, ICONS.infoTab, this.info);
    this.notes = new NotesTab(this.document, {
      added: (note) => {
        this.preview.selectedNote = note;
        this.notes.focusText();
      },
      deleted: () => {
        this.preview.selectedNote = -1;
      },
      message: showMessage,
      failed: showFailure,
    });
    this.side.addSection('notes', STRINGS.tabNotes, ICONS.notesTab, this.notes);
    this.output = new OutputTab(this.document, {
      changed: () => {
        this.preview.zoomToFit();
      },
      message: showMessage,
      export: (format) => {
        this.run(this.export(format));
      },
      print: () => {
        this.printDialog.open();
      },
      failed: showFailure,
    });
    this.printDialog = new PrintDialog(this.document, {
      baseName: () => this.baseName(),
      message: showMessage,
      failed: showFailure,
    });
    // Last of the tabs, as on the desktop, where it sits just above Problems
    this.side.addSection('output', STRINGS.tabOutput, ICONS.outputTab, this.output);
    this.problems = new ProblemsPanel({
      choose: (key) => {
        if (key.startsWith(PLACEMENT_KEY)) {
          this.preview.selected = Number(key.slice(PLACEMENT_KEY.length));
        } else if (key.startsWith(NOTE_KEY)) {
          this.preview.selectedNote = Number(key.slice(NOTE_KEY.length));
        }
      },
      hover: () => undefined,
      zoom: () => undefined,
    });
    // At the foot of the column, as in every app
    this.side.addSection('problems', STRINGS.tabProblems, ICONS.problemsTab, this.problems, true);
  }

  // A command's hint with its keys, when it has some
  private hint(text: string, command: string): string {
    const keys = this.shortcuts.get(command) ?? '';
    return keys === '' ? text : STRINGS.withShortcut(text, shortcutText(keys));
  }

  // A toolbar button, kept by name to enable and disable; its hint names the
  // keys of the command it is for
  private button(name: keyof typeof ICONS, caption: string, hint: string, action: () => void): HTMLButtonElement {
    const command = KEY_BUTTONS.find(([, button]) => button === name)?.[0] ?? '';
    const made = iconButton(ICONS[name], caption, this.hint(hint, command), action);
    this.buttons.set(name, made);
    return made;
  }

  // The layout's text and every file its sources were given, as work in progress
  private async snapshot(): Promise<Map<string, string>> {
    const answer = await this.document.read('publish_snapshot');
    const texts = new Map([[WORK_LAYOUT, stringField(answer, 'layout') ?? '']]);
    for (const file of recordsField(answer, 'files')) {
      texts.set(`${WORK_FILE}${stringField(file, 'path') ?? ''}`, stringField(file, 'text') ?? '');
    }
    return texts;
  }

  // The newest work a closed tab left, to open again or drop; then the next
  private async offerLeftOver(): Promise<void> {
    const [work] = await this.autosave.leftOver();
    if (work === undefined) {
      return;
    }
    const name = work.fileName === '' ? STRINGS.untitled : work.fileName;
    showActions(STRINGS.workLeftOver(name, new Date(work.time).toLocaleString()), [
      [
        STRINGS.workOpen,
        () => {
          this.run(this.openWork(work));
        },
      ],
      [
        STRINGS.workDiscard,
        () => {
          // Cleared once it is gone, then the next is offered
          this.run(
            this.autosave.discard(work).then(async () => {
              showMessage('');
              return this.offerLeftOver();
            }),
          );
        },
      ],
    ]);
  }

  // The layout as it was, with the files its sources read, counted not saved;
  // it still saves to the file it came from
  private async openWork(work: Work): Promise<void> {
    if (this.document.state.modified && !window.confirm(STRINGS.layoutDiscardChanges)) {
      return;
    }
    const texts = await this.autosave.texts(work);
    const files = new Map<string, string>();
    for (const [name, text] of texts) {
      if (name.startsWith(WORK_FILE)) {
        files.set(name.slice(WORK_FILE.length), text);
      }
    }
    await this.document.open(files, { layout: texts.get(WORK_LAYOUT) ?? '' });
    this.layoutHandle = work.handles[WORK_LAYOUT_HANDLE];
    this.sourcesHandle = work.handles[WORK_SOURCES_HANDLE];
    this.started = undefined;
    this.document.fileName = work.fileName;
    await this.document.call('publish_mark_unsaved');
    await this.autosave.discard(work);
    showMessage(STRINGS.workOpened(work.fileName === '' ? STRINGS.untitled : work.fileName));
  }

  start(): void {
    // In the desktop's order
    toolbar.append(
      this.button('open', STRINGS.open, STRINGS.publishOpenHint, () => {
        if (this.mayOpen()) {
          this.open();
        }
      }),
      this.exampleBox(),
      this.button(
        'save',
        STRINGS.save,
        this.files === undefined ? STRINGS.layoutSaveHint : STRINGS.layoutSaveToFileHint,
        () => {
          this.run(this.save(false));
        },
      ),
      // A download asks where to put it anyway
      ...(this.files === undefined
        ? []
        : [
            this.button('saveAs', STRINGS.saveAs, STRINGS.layoutSaveAsHint, () => {
              this.run(this.save(true));
            }),
            this.makeManageButton(),
          ]),
      divider(),
      this.button('undo', STRINGS.undo, STRINGS.undoHint, () => {
        this.run(this.document.undo());
      }),
      this.button('redo', STRINGS.redo, STRINGS.redoHint, () => {
        this.run(this.document.redo());
      }),
      divider(),
      this.button('zoomIn', STRINGS.zoomIn, STRINGS.zoomInHint, () => {
        this.preview.zoomIn();
      }),
      this.button('zoomOut', STRINGS.zoomOut, STRINGS.zoomOutHint, () => {
        this.preview.zoomOut();
      }),
      this.button('fit', STRINGS.fitPages, STRINGS.fitPagesHint, () => {
        this.preview.zoomToFit();
      }),
      this.button('zoomArea', STRINGS.zoomArea, STRINGS.zoomAreaHint, () => {
        this.preview.zoomArea = !this.preview.zoomArea;
      }),
      divider(),
      this.button('print', STRINGS.print, STRINGS.layoutPrintHint, () => {
        this.printDialog.open();
      }),
      this.button('exportPdf', STRINGS.exportPdf, STRINGS.exportPdfHint, () => {
        this.run(this.export(0));
      }),
      this.button('exportSvg', STRINGS.exportSvg, STRINGS.exportSvgHint, () => {
        this.run(this.export(1));
      }),
      this.button('exportDxf', STRINGS.exportDxf, STRINGS.exportDxfHint, () => {
        this.run(this.export(2));
      }),
    );
    openInput.addEventListener('change', () => {
      this.run(this.openFiles([...(openInput.files ?? [])].map((file) => ({ file, handle: undefined }))));
      openInput.value = '';
    });
    window.addEventListener('keydown', (event) => {
      this.keyDown(event);
    });
    window.addEventListener('keyup', (event) => {
      if (event.key === ' ') {
        this.preview.panKeyDown = false;
      }
    });
    window.addEventListener('blur', () => {
      this.preview.panKeyDown = false;
    });
    problemCount.addEventListener('click', () => {
      if (this.problems.count > 0) {
        this.side.open('problems');
      }
    });
    this.document.addListener(() => {
      this.showState();
    });
    window.addEventListener('beforeunload', (event) => {
      if (this.document.state.modified) {
        event.preventDefault();
      }
    });
    this.showState();
    this.autosave.start();
    // Offline use is a convenience: the app runs without it
    keepOffline(toolbar, async () => this.autosave.flush(), showFailure).catch((error: unknown) => {
      console.warn('not kept for offline use', error);
    });
    this.run(this.openHanded());
  }

  // The pattern the design app handed over with Publish…, a layout started
  // for it; else the file the address names; else the work a closed tab
  // left is offered
  private async openHanded(): Promise<void> {
    const handed = (await receiveHandedFiles())?.files ?? [];
    if (handed.length === 0) {
      const path = pathFromAddress();
      await (path === undefined ? this.offerLeftOver() : this.openAddressed(path));
      return;
    }
    await this.openFiles(handed.map((each) => ({ file: new File([each.text], each.name), handle: each.handle })));
  }

  // The cloud storage file the address names, a layout or a pattern to
  // start one for, then the work a closed tab left. When the file is not
  // opened, its message stays, and the work waits for the next start.
  private async openAddressed(path: string): Promise<void> {
    const got = await readAddressed(this.files, path, () => {
      this.run(this.openAddressed(path));
    });
    if (!('file' in got)) {
      showActions(got.problem, got.action === undefined ? [] : [got.action]);
      return;
    }
    const name = got.file.name.toLowerCase();
    if (!name.endsWith(LAYOUT_EXTENSION) && !name.endsWith(PATTERN_EXTENSION)) {
      showMessage(STRINGS.notALayout(got.file.name));
      return;
    }
    await this.openFiles([got]);
    await this.offerLeftOver();
  }

  // The layout's base name, for the files it is saved and exported as
  private baseName(): string {
    return this.document.fileName.replace(/\.[^.]*$/, '');
  }

  private mayOpen(): boolean {
    return !this.document.state.modified || window.confirm(STRINGS.layoutDiscardChanges);
  }

  private exampleBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'examples';
    box.title = STRINGS.publishExamplesHint;
    box.setAttribute('aria-label', STRINGS.publishExamplesHint);
    box.add(new Option(STRINGS.examples, '', true, true));
    for (const example of PUBLISH_EXAMPLES()) {
      box.add(new Option(example.caption, example.layout));
    }
    box.addEventListener('change', () => {
      const example = PUBLISH_EXAMPLES().find((entry) => entry.layout === box.value);
      box.value = '';
      if (example !== undefined) {
        this.run(this.openExample(example));
      }
    });
    return box;
  }

  private async openExample(example: ReturnType<typeof PUBLISH_EXAMPLES>[number]): Promise<void> {
    const generation = this.document.generation;
    const files = await Promise.all(
      [example.layout, ...example.sources].map(async (path) => {
        const file = await fetchExampleFile(new URL(`examples/${path}`, window.location.href));
        if (file === undefined) {
          throw new Error(STRINGS.exampleMissing(baseName(path)));
        }
        return { file, handle: undefined };
      }),
    );
    if (this.document.generation === generation && this.mayOpen()) {
      await this.openFiles(files);
    }
  }

  // With File System Access, the files are chosen in the browser's picker,
  // starting where the layout is, so they can be saved back to
  private open(): void {
    const files = this.files;
    if (files === undefined) {
      openInput.click();
      return;
    }
    this.run(
      files
        .openLayout(this.sourcesHandle)
        .then(async (handles) =>
          this.openFiles(
            await Promise.all(handles.map(async (handle) => ({ file: await files.read(handle), handle }))),
          ),
        ),
    );
  }

  // Writes the layout to its file, or one the user chooses for a new one or
  // with Save As; without File System Access it is downloaded, and the
  // browser asks where or puts it in Downloads. Only the text written counts
  // as saved, so a change made meanwhile keeps the layout modified.
  private async save(saveAs: boolean): Promise<void> {
    const name = `${this.baseName()}${LAYOUT_EXTENSION}`;
    const files = this.files;
    if (files === undefined) {
      downloadText(name, await this.document.save());
      showMessage(STRINGS.downloaded(name));
      return;
    }
    if (this.saving) {
      return;
    }
    this.saving = true;
    const generation = this.document.generation;
    try {
      // Leave to write is asked while the click still counts
      let handle = saveAs ? undefined : this.layoutHandle;
      if (handle !== undefined && !(await files.mayWrite(handle))) {
        showMessage(STRINGS.writeRefused(files.nameOf(handle)));
        return;
      }
      handle ??= await files.chooseSave(name, 'layout', this.sourcesHandle);
      if (handle === undefined || this.document.generation !== generation) {
        return;
      }
      // Its files first, so a layout is not left without them when they cannot be saved
      const kept = await this.keepSourcesWith(files, handle);
      if (!kept.ok) {
        await this.putBack(kept.moves, generation);
        showMessage(kept.note);
        return;
      }
      const text = await this.document.text();
      const result = await files.write(handle, text);
      if (!result.written) {
        await this.putBack(kept.moves, generation);
        this.showSaveFailed(files, result, files.nameOf(handle));
        return;
      }
      await this.document.saved(text);
      this.layoutHandle = result.file;
      this.sourcesHandle = result.file;
      this.document.fileName = files.nameOf(result.file);
      this.showState();
      const saved = STRINGS.saved(files.nameOf(result.file));
      showMessage(kept.note === '' ? saved : `${saved}. ${kept.note}`);
    } finally {
      this.saving = false;
    }
  }

  // A save of the file open not done, with Save as, and Open that version
  // for a file changed in the storage since it was opened
  private showSaveFailed(files: Storage, result: WriteFailure, name: string): void {
    const failed = saveFailed(
      result,
      name,
      () => {
        this.run(this.save(true));
      },
      (current) => {
        this.run(this.openCurrent(files, current));
      },
    );
    showActions(failed.text, failed.actions);
  }

  // The layout as it now is in the storage; the changes here are dropped only when the user agrees
  private async openCurrent(files: Storage, current: StoredFile): Promise<void> {
    if (this.mayOpen()) {
      await this.openFiles([{ file: await files.read(current), handle: current }]);
    }
  }

  // Where the storage finds the files the layout's sources read by their
  // paths from it, as cloud storage does, each must be a file of the
  // layout's folder, named plainly (issue #464), as the design page keeps a
  // pattern's measurement file. Each is recorded by its file name, two of the
  // same name kept apart by the next free name. One there already of the
  // same text is used; the rest are copied there after one question, before
  // the layout is written. When the folder has a different file of that
  // name, the user chooses that one or a copy under the next free name.
  // Declined, the layout is not saved there. Measurement files come first, as
  // a pattern names its set and is compared once the set has its name.
  private async keepSourcesWith(files: Storage, layout: StoredFile): Promise<SourcesKept> {
    const generation = this.document.generation;
    const moves: Move[] = [];
    if (files.placeFor(layout, LAYOUT_EXTENSION) === undefined) {
      return { ok: true, note: '', moves };
    }
    const used = stringsField(await this.document.read('publish_snapshot'), 'used') ?? [];
    // The name each file is recorded by now, by its first path, and the names taken
    const names = new Map<string, string>();
    const taken = new Set<string>();
    const toWrite: string[] = [];
    // A file recorded at another path, kept as one move from its first path
    const move = async (from: string, to: string): Promise<void> => {
      const now = names.get(from) ?? from;
      names.set(from, to);
      taken.add(to);
      if (now === to) {
        return;
      }
      await this.document.moveFiles([{ from: now, to }]);
      const earlier = moves.find((each) => each.from === from);
      if (earlier === undefined) {
        moves.push({ from, to });
      } else {
        earlier.to = to;
      }
    };
    const groups = [used.filter(isSet), used.filter((path) => !isSet(path))];
    // All at once, so a pattern and its set move together and the pattern names it anew
    for (const path of groups.flat()) {
      const name = freeName(baseName(path.replaceAll('\\', '/')), taken);
      names.set(path, name);
      taken.add(name);
      if (name !== path) {
        moves.push({ from: path, to: name });
      }
    }
    await this.document.moveFiles(moves);
    for (const group of groups) {
      // oxlint-disable-next-line no-await-in-loop
      const texts = await this.sourceTexts();
      for (const path of group) {
        const name = names.get(path) ?? path;
        const text = texts.get(name);
        if (text === undefined) {
          // Missing: named plainly, to be put beside the layout later
          continue;
        }
        // Each may ask the user
        // oxlint-disable-next-line no-await-in-loop
        const placed = await this.placeSource(files, layout, name, text, taken, generation);
        if (placed.problem !== undefined) {
          return { ok: false, note: placed.problem, moves };
        }
        if (placed.name === undefined) {
          return { ok: false, declined: true, note: STRINGS.cloudSourcesNotSaved(files.nameOf(layout)), moves };
        }
        if (placed.there !== undefined) {
          // oxlint-disable-next-line no-await-in-loop
          await this.document.giveFiles(new Map([[name, placed.there]]));
        }
        // oxlint-disable-next-line no-await-in-loop
        await move(path, placed.name);
        if (placed.write === true) {
          toWrite.push(placed.name);
        }
      }
    }
    if (this.document.generation !== generation) {
      return { ok: false, note: '', moves };
    }
    if (toWrite.length > 0 && !window.confirm(STRINGS.cloudSaveSources(toWrite))) {
      return { ok: false, declined: true, note: STRINGS.cloudSourcesNotSaved(files.nameOf(layout)), moves };
    }
    // Read again, as a pattern whose measurement file moved names it anew
    const texts = await this.sourceTexts();
    for (const name of toWrite) {
      const place = files.placeFor(layout, name);
      if (place !== undefined) {
        // One after another, the sets first, so a refusal stops the rest
        // oxlint-disable-next-line no-await-in-loop
        const result = await files.write(place, texts.get(name) ?? '');
        if (!result.written) {
          return { ok: false, note: writeFailed(result, name), moves };
        }
      }
    }
    return { ok: true, note: '', moves };
  }

  // Every file the sources were given, by its path from the layout
  private async sourceTexts(): Promise<Map<string, string>> {
    const snapshot = await this.document.read('publish_snapshot');
    return new Map(
      recordsField(snapshot, 'files').map((file): [string, string] => [
        stringField(file, 'path') ?? '',
        stringField(file, 'text') ?? '',
      ]),
    );
  }

  // Where one file the layout's sources read, named plainly, goes beside the
  // layout: under its name where the folder has none or one of its text, else
  // the file there (there, its text) if the user takes it, else a copy under
  // the next free name. No name when the user declines.
  private async placeSource(
    files: Storage,
    layout: StoredFile,
    name: string,
    text: string,
    taken: ReadonlySet<string>,
    generation: number,
  ): Promise<{ name?: string; write?: boolean; there?: string; problem?: string }> {
    let found = await files.findBeside(layout, name, false);
    if (found.problem !== undefined) {
      return { problem: found.problem };
    }
    if (found.file === undefined) {
      return { name, write: true };
    }
    const there = await (await files.read(found.file)).text();
    if (there === text) {
      return { name };
    }
    if (this.document.generation !== generation) {
      return {};
    }
    if (window.confirm(STRINGS.cloudUseOtherSource(name))) {
      return { name, there };
    }
    const tried = new Set([...taken, name]);
    let copy = name;
    while (found.file !== undefined) {
      copy = freeName(name, tried);
      tried.add(copy);
      // One after another: each name is looked for until one is free
      // oxlint-disable-next-line no-await-in-loop
      found = await files.findBeside(layout, copy, false);
      if (found.problem !== undefined) {
        return { problem: found.problem };
      }
      // oxlint-disable-next-line no-await-in-loop
      if (found.file !== undefined && (await (await files.read(found.file)).text()) === text) {
        return { name: copy };
      }
    }
    if (this.document.generation !== generation || !window.confirm(STRINGS.cloudSaveSourceAs(name, copy))) {
      return {};
    }
    return { name: copy, write: true };
  }

  // The files back at the paths they had, when the layout was not saved
  private async putBack(moves: readonly Move[], generation: number): Promise<void> {
    if (this.document.generation === generation) {
      await this.document.moveFiles(moves.map((move) => ({ from: move.to, to: move.from })));
    }
  }

  // Where the storage finds files by their paths, as cloud storage does, the
  // first file missing, chosen there or on this computer. A layout in the
  // storage offers to copy it beside it (keepSourcesWith); a new layout uses
  // it where it is. False when cancelled.
  private async chooseMissing(files: Storage, from: StoredFile, found: Map<string, string>): Promise<boolean> {
    const [path] = this.document.state.missing;
    if (path === undefined) {
      return false;
    }
    const kind = path.toLowerCase().endsWith(MEASUREMENTS_EXTENSION) ? 'measurements' : 'pattern';
    const generation = this.document.generation;
    const [chosen] = await files.openSources(kind, from);
    if (chosen === undefined || this.sourcesHandle !== from) {
      return false;
    }
    const text = await (await files.read(chosen)).text();
    found.set(baseName(path), text);
    await this.document.giveFiles(new Map([[path, text]]));
    if (this.layoutHandle !== undefined && (await files.same(this.layoutHandle, from))) {
      // A layout in the storage takes it beside it
      const kept = await this.keepSourcesWith(files, this.layoutHandle);
      if (!kept.ok) {
        await this.putBack(kept.moves, generation);
      }
      if (kept.declined === true) {
        showMessage(STRINGS.cloudSourceNotBeside(files.nameOf(chosen)));
      } else if (kept.note !== '') {
        showMessage(kept.note);
      }
      return true;
    }
    const to = await files.pathBetween(from, chosen);
    if (to !== undefined && to !== path) {
      await this.document.moveFiles([{ from: path, to }]);
    }
    return true;
  }

  // The files the sources still need, found by their paths from the layout
  // in a folder the user has granted, as the design page finds a pattern's
  // measurement file. Ask lets it ask for leave, or for the folder, which
  // needs a click the user has just made.
  private async findSources(ask: boolean): Promise<void> {
    const files = this.files;
    const from = this.sourcesHandle;
    if (files === undefined || from === undefined) {
      return;
    }
    // Every file found, by name, for a layout started again
    const allFound = new Map<string, string>();
    const search = async (
      askNow: boolean,
    ): Promise<{ found: Map<string, string>; needsLeave: boolean; problem?: string }> => {
      const found = new Map<string, string>();
      let needsLeave = false;
      for (const path of this.document.state.missing) {
        // One after another: each may ask the user
        // oxlint-disable-next-line no-await-in-loop
        const result = await files.findBeside(from, path, askNow);
        if (result.problem !== undefined) {
          return { found, needsLeave, problem: result.problem };
        }
        if (result.file !== undefined) {
          // oxlint-disable-next-line no-await-in-loop
          found.set(path, await (await files.read(result.file)).text());
        } else if (result.needsLeave) {
          needsLeave = true;
        }
      }
      return { found, needsLeave };
    };
    // A pattern found may name a measurement file, looked for in the next round
    let askNow = ask;
    while (this.document.state.missing.length > 0 && this.sourcesHandle === from) {
      // Each round needs the files the one before found
      // oxlint-disable-next-line no-await-in-loop
      let result = await search(askNow);
      if (result.problem !== undefined) {
        if (this.sourcesHandle === from) {
          this.offerFind(result.problem);
        }
        return;
      }
      const [first] = this.document.state.missing;
      if (
        askNow &&
        result.found.size === 0 &&
        !result.needsLeave &&
        first !== undefined &&
        files.placeFor(from, first) !== undefined
      ) {
        // No folder to grant: the file itself is chosen
        // oxlint-disable-next-line no-await-in-loop
        if (!(await this.chooseMissing(files, from, allFound))) {
          break;
        }
        askNow = false;
        continue;
      }
      if (askNow && result.found.size === 0 && !result.needsLeave) {
        // oxlint-disable-next-line no-await-in-loop
        if (!(await files.grantFolder(from))) {
          break;
        }
        // oxlint-disable-next-line no-await-in-loop
        result = await search(false);
      }
      if (result.found.size === 0 || this.sourcesHandle !== from) {
        break;
      }
      for (const [path, text] of result.found) {
        allFound.set(baseName(path), text);
      }
      // oxlint-disable-next-line no-await-in-loop
      await this.document.giveFiles(result.found);
      // Leave was given in this round, or the folder granted
      askNow = false;
    }
    await this.startAgain(allFound);
    if (this.document.state.missing.length > 0 && this.sourcesHandle === from) {
      this.offerFind();
    }
  }

  // A new layout untouched since it was started is started again with the
  // files found, as the desktop's would have read them all at once
  private async startAgain(found: ReadonlyMap<string, string>): Promise<void> {
    const started = this.started;
    const state = this.document.state;
    if (started === undefined || found.size === 0 || state.missing.length > 0 || state.canUndo) {
      return;
    }
    const files = new Map([...started.files, ...found]);
    this.started = { pattern: started.pattern, files };
    const generation = this.document.generation;
    await this.document.open(files, { pattern: started.pattern });
    if (this.document.generation === generation + 1) {
      this.document.fileName = started.pattern.replace(/\.[^.]*$/, LAYOUT_EXTENSION);
      this.showState(STRINGS.layoutStarted(started.pattern));
    }
  }

  // Problem is why the storage could not look, when it could not
  private offerFind(problem?: string): void {
    const missing = this.document.state.missing;
    const from = this.sourcesHandle;
    const byPath =
      from !== undefined && missing[0] !== undefined && this.files?.placeFor(from, missing[0]) !== undefined;
    const names = missing.map((path) => baseName(path));
    showActions(problem ?? (byPath ? STRINGS.cloudFindSources(names) : STRINGS.layoutFindFiles(missing)), [
      [
        problem === undefined ? STRINGS.layoutFindFilesButton : STRINGS.cloudTryAgain,
        () => {
          this.run(this.findSources(true));
        },
      ],
    ]);
  }

  // Turn or Flip, for the piece selected on the pages
  private async editSelected(method: string): Promise<void> {
    const placement = this.preview.selected;
    if (placement >= 0) {
      await this.document.call(method, { placement });
    }
  }

  // Back to the tray, so nothing stays selected, as on the desktop
  private async unplace(): Promise<void> {
    const placement = this.preview.selected;
    if (placement >= 0) {
      this.preview.selected = -1;
      await this.document.call('publish_unplace', { placement });
    }
  }

  // One copy from the tray, selected once placed: dropped at a point of the
  // pages, or else in the rows below the others
  private async placeCopy(index: number, at?: Vec2): Promise<void> {
    if (this.document.state.tray[index]?.canPlace !== true) {
      showMessage(STRINGS.cannotPlace);
      return;
    }
    const answer =
      at === undefined
        ? await this.document.call('publish_place_copy', { index })
        : await this.document.call('publish_drop_copy', { index, x: at.x, y: at.y });
    this.preview.selected = numberField(answer, 'placed') ?? -1;
  }

  private async placeNew(): Promise<void> {
    const answer = await this.document.call('publish_place_pieces');
    showMessage(STRINGS.placedNew(numberField(answer, 'placed') ?? 0));
  }

  // As the desktop's Pack: fitted afterwards, with what it did in the status bar
  private async pack(): Promise<void> {
    const answer = await this.document.call('publish_pack');
    if (booleanField(answer, 'done') !== true) {
      showMessage(stringField(answer, 'reason') ?? '');
      return;
    }
    this.preview.zoomToFit();
    const count = numberField(answer, 'count') ?? 0;
    const pages = numberField(answer, 'pages') ?? 0;
    const leftOut = numberField(answer, 'leftOut') ?? 0;
    const summary = pages > 1 ? STRINGS.packedPages(count, pages) : STRINGS.packed(count);
    showMessage(leftOut > 0 ? STRINGS.packLeftOut(summary, leftOut) : summary);
  }

  private async export(which: number): Promise<void> {
    const kind = EXPORTS[which];
    if (kind === undefined) {
      return;
    }
    const answer = await this.document.read('publish_export', { format: kind.format });
    const name = `${this.baseName()}${kind.extension}`;
    downloadBlob(name, new Blob([bytesOf(stringField(answer, 'base64') ?? '')], { type: kind.type }));
    showMessage(STRINGS.downloaded(name));
  }

  private run(pending: Promise<void>): void {
    pending.catch(showFailure);
  }

  // A layout among the files is opened with the rest as its sources' files;
  // otherwise the first pattern starts a layout, as on the desktop. The file
  // it came from, when the browser gives it, is where Save writes, and where
  // the files the sources still need are looked for.
  private async openFiles(chosen: { file: File; handle: StoredFile | undefined }[]): Promise<void> {
    const layout = chosen.find((each) => hasExtension(each.file, LAYOUT_EXTENSION));
    const pattern = chosen.find((each) => hasExtension(each.file, PATTERN_EXTENSION));
    if (layout === undefined && pattern === undefined) {
      if (chosen[0] !== undefined) {
        showMessage(STRINGS.notALayout(chosen[0].file.name));
      }
      return;
    }
    const files = new Map<string, string>();
    for (const each of chosen) {
      if (each !== layout) {
        // oxlint-disable-next-line no-await-in-loop
        files.set(each.file.name, await each.file.text());
      }
    }
    if (layout === undefined) {
      // Only a pattern was chosen, so there is one; the new layout has no file yet
      const name = pattern?.file.name ?? '';
      await this.document.open(files, { pattern: name });
      this.layoutHandle = undefined;
      this.sourcesHandle = pattern?.handle;
      this.started = { pattern: name, files };
      this.document.fileName = name.replace(/\.[^.]*$/, LAYOUT_EXTENSION);
      this.showState(STRINGS.layoutStarted(name));
    } else {
      await this.document.open(files, { layout: await layout.file.text() });
      this.layoutHandle = layout.handle;
      this.sourcesHandle = layout.handle;
      this.started = undefined;
      this.document.fileName = layout.file.name;
      this.showState(STRINGS.layoutOpened(layout.file.name));
    }
    // Reading a folder the browser has not let the page read since it was
    // granted needs a click on the button offered
    if (this.document.state.missing.length > 0 && this.sourcesHandle !== undefined) {
      await this.findSources(false);
    }
  }

  private showState(opened?: string): void {
    const state = this.document.state;
    const name = state.name || this.document.fileName;
    const mark = state.modified ? `${STRINGS.modifiedMark} ` : '';
    document.title = name === '' ? STRINGS.publishName : `${mark}${name} — ${STRINGS.publishName}`;
    this.enableCommands();
    if (state.missing.length > 0) {
      showMessage(STRINGS.layoutNeedsFiles(state.missing));
    } else if (opened !== undefined) {
      showMessage(opened);
    } else if (this.document.fileName !== '') {
      // As the desktop's, after every change; a command's own message follows
      showMessage(state.summary);
    }
    const blocking = state.problems.filter((problem) => problem.blocking).length;
    if (this.document.fileName === '') {
      problemCount.textContent = '';
    } else if (state.problems.length === 0) {
      problemCount.textContent = STRINGS.noProblems;
    } else if (blocking === 0) {
      problemCount.textContent = STRINGS.problemCount(state.problems.length);
    } else {
      problemCount.textContent = STRINGS.problemCountBlocking(state.problems.length, blocking);
    }
    problemCount.title = state.problems.length > 0 ? STRINGS.problemsHint : '';
    this.showPieces();
    this.showProblems();
  }

  private showPieces(): void {
    this.pieces.show(this.document.state, this.preview.selected, this.document.fileName !== '');
  }

  // The Problems tab, each keyed by the placement or note it names
  private showProblems(): void {
    const problems = this.document.state.problems;
    this.problems.setProblems(
      problems.map((problem) => ({
        key:
          problem.placement >= 0
            ? `${PLACEMENT_KEY}${String(problem.placement)}`
            : problem.note >= 0
              ? `${NOTE_KEY}${String(problem.note)}`
              : '',
        text: problem.text,
        blocking: problem.blocking,
      })),
    );
    this.side.setCount('problems', problems.length);
    this.side.setCaption(
      'problems',
      problems.length === 0 ? STRINGS.tabProblems : STRINGS.tabProblemsCount(problems.length),
    );
  }

  private enableCommands(): void {
    const state = this.document.state;
    const open = this.document.fileName !== '';
    const blocked = state.problems.some((problem) => problem.blocking);
    const enabled: Record<string, boolean> = {
      save: open,
      saveAs: open,
      undo: state.canUndo,
      redo: state.canRedo,
      zoomArea: open,
      print: open && !blocked,
      exportPdf: open && !blocked,
      exportSvg: open && !blocked,
      exportDxf: open && !blocked,
    };
    for (const [name, on] of Object.entries(enabled)) {
      const button = this.buttons.get(name);
      if (button !== undefined) {
        button.disabled = !on;
      }
    }
    this.output.setExportsEnabled(open && !blocked);
    const undo = this.buttons.get('undo');
    if (undo !== undefined) {
      undo.title = this.hint(state.canUndo ? STRINGS.undoStep(state.undo) : STRINGS.undoHint, 'undo');
    }
  }

  // Whether the key press is the command's, as the engine's tables give it
  private matches(event: KeyboardEvent, command: string): boolean {
    const shortcut = parseShortcut(this.shortcuts.get(command) ?? '');
    return shortcut !== undefined && matchesShortcut(event, shortcut);
  }

  // The toolbar's keys work from anywhere but a field's own; the preview's
  // keys (Delete, Escape, Space) only away from fields, as the desktop's
  // work while the preview has the focus
  private keyDown(event: KeyboardEvent): void {
    // A modal dialog takes the keys it wants itself, and the window none
    if (document.querySelector('dialog[open]') !== null) {
      return;
    }
    const typing = typingIn(event.target);
    const found = KEY_BUTTONS.find(
      ([command]) => this.matches(event, command) && !(typing && FIELD_COMMANDS.has(command)),
    );
    if (found !== undefined) {
      event.preventDefault();
      const button = this.buttons.get(found[1]);
      if (button !== undefined && !button.disabled) {
        button.click();
      }
      return;
    }
    if (typing) {
      return;
    }
    if (this.matches(event, 'removePiece') || event.key === 'Backspace') {
      event.preventDefault();
      this.preview.removeSelected();
    } else if (this.matches(event, 'clearSelection')) {
      this.preview.escape();
    } else if (event.key === ' ') {
      // Space with a drag pans, so it does not scroll the page
      event.preventDefault();
      this.preview.panKeyDown = true;
    }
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
  const tables = await engine.call('publish_tables');
  readTextLimits(tables);
  const shortcuts = new Map(
    recordsField(tables, 'shortcuts').map((record): [string, string] => [
      stringField(record, 'command') ?? '',
      stringField(record, 'keys') ?? '',
    ]),
  );
  // The engine prints with the user's calibration; the app needs nothing else of them
  await loadPreferences(engine);
  new PublishApp(engine, shortcuts, await createStorage()).start();
  toolbar.append(
    helpBox(parseAbout(await engine.call('editor_about')), {
      title: STRINGS.publishName,
      summary: STRINGS.publishSummary,
      logo: 'opensloper-publish.svg',
      section: 'publish/',
    }),
  );
  showMessage('');
  document.body.dataset.ready = 'true';
}

main().catch(showFailure);
