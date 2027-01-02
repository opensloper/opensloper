// The web design app, as Sloper.Design.MainForm: starts the engine, builds
// the toolbar and the tools from the engine's tables, opens and saves files
// as text through the storage (storage.ts), and passes keys to the canvas.
// Where there is a storage, as File System Access on the user's machine, a
// pattern saves back to the file it came from and its measurement file is
// found beside it; elsewhere files are uploaded and downloaded.
import { PatternDocument } from '../document/patternDocument.ts';
import { Engine, EngineError } from '../engine/engine.ts';
import {
  booleanField,
  idsField,
  numberField,
  recordsField,
  stringField,
  stringsField,
  type JsonRecord,
} from '../engine/replies.ts';
import { parseTables, type Tables, type Scene } from '../editor/scene.ts';
import { GO_TO_SOURCE, LABEL_MODES, PatternCanvas, SELECT_TOOL, ZOOM_TOOL, type LabelMode } from '../ui/canvas.ts';
import { showContextMenu, type ContextItem } from '../ui/contextMenu.ts';
import type { ListPanelEvents } from '../ui/listPanel.ts';
import { baseName, downloadText, splitExtension } from '../ui/download.ts';
import { pathFromAddress, readAddressed } from '../ui/openFromAddress.ts';
import { Autosave, type Work } from '../ui/autosave.ts';
import { keepOffline } from '../ui/offline.ts';
import { AssistantPanel } from '../ui/assistantPanel.ts';
import { FeaturesPanel } from '../ui/featuresPanel.ts';
import { GarmentPanel } from '../ui/garmentPanel.ts';
import { LatestOnly } from '../ui/latestOnly.ts';
import { ProblemsPanel } from '../ui/problemsPanel.ts';
import { MaterialsDialog } from '../ui/materialDialog.ts';
import { PrintDialog } from '../ui/printDialog.ts';
import { MaterialsPanel } from '../ui/materialPanel.ts';
import { MEASUREMENTS_EXTENSION, PATTERN_EXTENSION } from '../ui/fileAccess.ts';
import type { CloudChoice } from '../ui/cloudBrowser.ts';
import { FilesPanel } from '../ui/filesPanel.ts';
import { showSaveFailedDialog } from '../ui/saveFailedDialog.ts';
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
  writeFailed,
} from '../ui/storage.ts';
import { loadPreferences } from '../ui/userSettings.ts';
import { DEFAULT_PREFERENCES, type Preferences } from '../editor/preferences.ts';
import { fetchExampleFile } from '../ui/examples.ts';
import { MeasurementsPanel } from '../ui/measurementsPanel.ts';
import { ObjectsPanel } from '../ui/objectsPanel.ts';
import { PropertiesPanel } from '../ui/properties.ts';
import { chooseNewUnit } from '../ui/newPatternDialog.ts';
import { listenForSaved, newLink, openAppWith, type HandedFile, type SavedSet } from '../ui/appHandoff.ts';
import { CanvasRulers } from '../ui/ruler.ts';
import { matchesShortcut, parseShortcut, shortcutText } from '../ui/shortcuts.ts';
import { SideTabs } from '../ui/sideTabs.ts';
import { helpBox, parseAbout, type AboutInfo } from '../ui/help.ts';
import { readTextLimits } from '../ui/limits.ts';
import { loadStrings, STRINGS } from '../ui/strings.ts';
import { VariablesPanel } from '../ui/variablesPanel.ts';
import { isShown, TourController, type TourTarget, type TourUI, type TourWindow } from '../ui/tourPanel.ts';
import {
  BUNDLED_TOURS,
  loadTours,
  showToursDialog,
  tourFromAddress,
  tourHintWanted,
  type TourEntry,
} from '../ui/toursDialog.ts';

// What keeping a pattern's measurement set with it did: whether the pattern
// may be saved, whether the user declined to copy the set, and what to say,
// if anything. The file and path the set had are put back when the pattern is
// not saved after all.
interface SetKept {
  ok: boolean;
  declined?: boolean;
  note: string;
  before?: { handle: StoredFile | undefined; path: string };
}

// The names of the texts and files kept as work in progress
const WORK_PATTERN = 'pattern';
const WORK_MEASUREMENTS = 'measurements';

// The desktop's icons for the toolbar's commands (APP_ICON_NAMES)
const ICONS = {
  open: 'folder-open',
  publish: 'printer',
  save: 'device-floppy',
  saveAs: 'file-pencil',
  exportDraft: 'file-type-svg',
  importStamp: 'file-import',
  print: 'printer',
  undo: 'arrow-back-up',
  redo: 'arrow-forward-up',
  delete: 'trash',
  cut: 'cut',
  copy: 'copy',
  paste: 'clipboard',
  zoomIn: 'zoom-in',
  zoomOut: 'zoom-out',
  fit: 'zoom-scan',
  trueSize: 'zoom-reset',
  rulers: 'ruler-2',
  dependents: 'sitemap',
  allSizes: 'layers-intersect',
  pieceFills: 'bucket',
  annotations: 'notes',
  selectNext: 'arrow-narrow-right',
  selectPrevious: 'arrow-narrow-left',
  // The side panel's tabs
  filesTab: 'folders',
  propertiesTab: 'adjustments-horizontal',
  objectsTab: 'list-tree',
  variablesTab: 'variable',
  measurementsTab: 'ruler-measure',
  featuresTab: 'components',
  claudeTab: 'sparkles',
  materialsTab: 'texture',
  garmentTab: 'shirt',
  problemsTab: 'alert-triangle',
} as const;

const DEFAULT_FILE_NAME = 'pattern.sloper';
// The Tools box's value for Rotate, Mirror or Move Copy, before its name
const TRANSFORM_PREFIX = 'transform:';
// The Suggest Seams button's command, in a group of its own
const SUGGEST_SEAMS = 'suggestSeams';
// The Tools box's item for Convert Pattern Units, which needs no selection
const CONVERT_UNITS = 'convertUnits';

// The Tools box's commands on the selection are disabled while nothing is
// selected; the box stays usable for Convert Pattern Units
function showToolsBox(box: HTMLSelectElement, hasSelection: boolean): void {
  for (const option of box.options) {
    if (option.value !== '' && option.value !== CONVERT_UNITS) {
      option.disabled = !hasSelection;
    }
  }
}

// What a problem is about: an object on the canvas (or a seam) or a variable
// by ID, a measurement by key, or nothing
type ProblemSubject =
  { kind: 'object' | 'variable'; id: string } | { kind: 'measurement'; key: string } | { kind: 'none' };

const NO_SUBJECT: ProblemSubject = { kind: 'none' };
// The tools that draw edges, in the role the Draw as box gives
const EDGE_TOOLS: ReadonlySet<string> = new Set(['line', 'curve', 'circle', 'rectangle']);

// The height of a tool's button and the gap between them, as the page's style has them
const TOOL_ROW_PX = 30;
const TOOL_GAP_PX = 3;

// The tools list down the left takes as many rows as its height holds, and
// goes on in another column; a grid's auto-fill would not, its width being
// worked out before its height
function fitToolRows(list: HTMLElement): void {
  const fit = (): void => {
    const style = getComputedStyle(list);
    const height = list.clientHeight - Number.parseFloat(style.paddingTop) - Number.parseFloat(style.paddingBottom);
    const rows = Math.max(1, Math.floor((height + TOOL_GAP_PX) / (TOOL_ROW_PX + TOOL_GAP_PX)));
    list.style.setProperty('--tool-rows', String(rows));
  };
  new ResizeObserver(fit).observe(list);
  fit();
}

// A box over the Properties tab's rows, laid out as a row: its caption on
// the left and the box on the right, as the desktop's choice rows
function propertyBoxRow(caption: string, hint: string, box: HTMLSelectElement): HTMLElement {
  const row = document.createElement('div');
  row.className = 'property-box-row';
  const label = document.createElement('label');
  label.className = 'property-caption';
  label.textContent = caption;
  label.title = hint;
  label.htmlFor = box.id;
  const value = document.createElement('div');
  value.className = 'property-value';
  value.append(box);
  row.append(label, value);
  return row;
}

function parseSubject(problem: JsonRecord): ProblemSubject {
  const kind = stringField(problem, 'kind');
  const id = numberField(problem, 'id');
  if ((kind === 'object' || kind === 'variable') && id !== undefined) {
    return { kind, id: String(id) };
  }
  const key = stringField(problem, 'key');
  if (kind === 'measurement' && key !== undefined) {
    return { kind, key };
  }
  return NO_SUBJECT;
}

function element<T extends HTMLElement>(id: string, type: new () => T): T {
  const found = document.getElementById(id);
  if (!(found instanceof type)) {
    throw new Error(`the page has no #${id}`);
  }
  return found;
}

const status = element('status', HTMLElement);
const toolbar = element('toolbar', HTMLElement);
const toolsBar = element('tools', HTMLElement);
const openInput = element('open-input', HTMLInputElement);
const measurementsInput = element('measurements-input', HTMLInputElement);
const importInput = element('import-input', HTMLInputElement);
const stampInput = element('stamp-input', HTMLInputElement);

// As MAX_SVG_BYTES in the Pascal importer. Check before reading the file.
const MAX_SVG_BYTES = 8 * 1024 * 1024;

function showMessage(text: string): void {
  status.textContent = text;
}

// A message with buttons that do something about it, as finding a file
function showActions(text: string, actions: [caption: string, action: () => void][]): void {
  status.replaceChildren(text);
  for (const [caption, action] of actions) {
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = caption;
    button.addEventListener('click', action);
    status.append(' ', button);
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

function iconButton(icon: string, caption: string, hint: string, action: () => void): HTMLButtonElement {
  const button = document.createElement('button');
  button.type = 'button';
  button.title = hint;
  button.ariaLabel = caption;
  const image = document.createElement('img');
  image.src = `icons/${icon}.svg`;
  image.alt = '';
  const label = document.createElement('span');
  label.textContent = caption;
  button.append(image, label);
  button.addEventListener('click', action);
  return button;
}

function showPressed(button: HTMLButtonElement, pressed: boolean): void {
  button.setAttribute('aria-pressed', String(pressed));
  button.classList.toggle('chosen', pressed);
}

// A button that stays pressed, as a ticked item of the desktop's View menu
function toggleButton(
  icon: string,
  caption: string,
  hint: string,
  pressed: boolean,
  action: (show: boolean) => void,
): HTMLButtonElement {
  const button = iconButton(icon, caption, hint, () => {
    const show = button.getAttribute('aria-pressed') !== 'true';
    showPressed(button, show);
    action(show);
  });
  showPressed(button, pressed);
  return button;
}

// A field or box that takes keys and the clipboard for itself
function isTextField(target: EventTarget | null): boolean {
  return (
    target instanceof HTMLInputElement ||
    target instanceof HTMLSelectElement ||
    target instanceof HTMLTextAreaElement ||
    (target instanceof HTMLElement && target.isContentEditable)
  );
}

// How far the arrow keys move the selection, in mm, as NUDGE_STEP and
// NUDGE_STEP_LARGE in Sloper.UI.Canvas
const NUDGE_STEP = 1;
const NUDGE_STEP_LARGE = 10;

// The arrow key's move (mm, y down), or undefined for other keys
function nudgeOf(event: KeyboardEvent): { x: number; y: number } | undefined {
  if (event.ctrlKey || event.metaKey || event.altKey) {
    return undefined;
  }
  const step = event.shiftKey ? NUDGE_STEP_LARGE : NUDGE_STEP;
  switch (event.key) {
    case 'ArrowLeft':
      return { x: -step, y: 0 };
    case 'ArrowRight':
      return { x: step, y: 0 };
    case 'ArrowUp':
      return { x: 0, y: -step };
    case 'ArrowDown':
      return { x: 0, y: step };
    default:
      return undefined;
  }
}

// A row of the Properties tab, by its id, or the tab's button while the row is not shown
function propertyRow(id: string): HTMLElement | undefined {
  const value = document.querySelector<HTMLElement>(`.property-value[data-row="${CSS.escape(id)}"]`);
  return isShown(value) ? value : tabButton('properties');
}

// A side tab's button, by its key
function tabButton(key: string): HTMLElement | undefined {
  return document.querySelector<HTMLElement>(`#side [data-tab="${CSS.escape(key)}"]`) ?? undefined;
}

class DesignApp {
  private readonly document: PatternDocument;
  private readonly tables: Tables;
  private readonly canvas: PatternCanvas;
  private readonly rulers: CanvasRulers;
  private readonly rulersButton: HTMLButtonElement;
  private readonly objects: ObjectsPanel;
  private readonly variables: VariablesPanel;
  private readonly side: SideTabs;
  private readonly properties: PropertiesPanel;
  private readonly features: FeaturesPanel;
  private readonly materials: MaterialsPanel;
  private readonly garment: GarmentPanel;
  private readonly problems: ProblemsPanel;
  // The Problems tab's subjects by the keys it was given
  private problemSubjects = new Map<string, ProblemSubject>();
  private readonly problemLoads: LatestOnly<number>;
  // The pattern's own problems, and the pieces that fail at another size
  private patternProblems: readonly JsonRecord[] = [];
  private sizeProblems: readonly JsonRecord[] = [];
  private readonly materialsDialog: MaterialsDialog;
  private readonly printDialog: PrintDialog;
  private readonly measurements: MeasurementsPanel;
  private readonly toolButtons = new Map<string, HTMLButtonElement>();
  private readonly undoButton: HTMLButtonElement;
  private readonly deleteButton: HTMLButtonElement;
  // Cut, Copy and Delete, which need a selection
  private readonly selectionButtons: HTMLButtonElement[];
  private readonly toolsSelect: HTMLSelectElement;
  // The boxes over the Properties tab's rows, each shown while it applies
  private readonly piecesSelect: HTMLSelectElement;
  private readonly roleRow: HTMLElement;
  private readonly piecesRow: HTMLElement;
  private readonly pointTypeRow: HTMLElement;
  // What they follow: the selection, the scene last shown and the tool chosen
  private selected: readonly string[] = [];
  private shownScene: Scene | undefined;
  private tool = SELECT_TOOL;
  // The fragment last copied, and whether the browser let it onto the
  // clipboard; when it did not, Paste takes it from here
  private copied = '';
  private copiedToClipboard = false;
  private readonly redoButton: HTMLButtonElement;
  // The measurement file the open pattern names, while it has none
  private wantedMeasurements = '';
  // Files in place, where the browser can; the pattern's file and its set's when opened so
  private readonly files: Storage | undefined;
  private patternHandle: StoredFile | undefined;
  // The Files tab: cloud storage, where the host offers it, and the examples
  private readonly filesPanel: FilesPanel;
  // The Files tab opened with the app, not by the user: it gives way to
  // Properties once there is something to work on
  private filesTabWaits = true;
  private readonly saveButton: HTMLButtonElement;
  // Not there where files are only downloaded
  private readonly saveAsButton: HTMLButtonElement | undefined;
  private measurementsFile: StoredFile | undefined;

  private get measurementsHandle(): StoredFile | undefined {
    return this.measurementsFile;
  }

  // The Measurements tab's Save says when the set is in cloud storage
  private set measurementsHandle(handle: StoredFile | undefined) {
    this.measurementsFile = handle;
    this.measurements.saveHint = isCloudFile(handle)
      ? STRINGS.measurementsSaveCloudHint(handle.name, this.files?.cloud?.name ?? '')
      : STRINGS.measurementsSaveHint;
  }

  // The link the set was last handed to the Measurements app with, so its
  // save is taken again here even without file handles
  private editLink = '';
  private saving = false;
  // Unsaved work kept in the browser, and offered back once the tab that left it has closed
  private readonly autosave: Autosave;
  private readonly about: AboutInfo;
  // The guided tour running, if any
  private readonly tour: TourController;
  // The user's, from the host, when it keeps them (userSettings.ts)
  private readonly preferences: Preferences | undefined;

  constructor(
    engine: Engine,
    tables: Tables,
    about: AboutInfo,
    storage: Storage | undefined,
    preferences: Preferences | undefined,
  ) {
    this.files = storage;
    this.preferences = preferences;
    this.document = new PatternDocument(engine);
    this.tables = tables;
    this.about = about;
    const rulers = new CanvasRulers(element('canvas-host', HTMLElement));
    this.rulers = rulers;
    // As the Delete key; there is nothing to delete until something is selected
    const deleteButton = iconButton(ICONS.delete, STRINGS.delete, STRINGS.deleteHint, () => {
      this.run(this.canvas.deleteSelection());
    });
    this.deleteButton = deleteButton;
    const shortcutOf = (command: string): string => shortcutText(tables.shortcuts.get(command) ?? '');
    const selectionButtons = [
      iconButton(ICONS.cut, STRINGS.cut, STRINGS.cutHint(shortcutOf('cut')), () => {
        this.run(this.copy(true));
      }),
      iconButton(ICONS.copy, STRINGS.copy, STRINGS.copyHint(shortcutOf('copy')), () => {
        this.run(this.copy(false));
      }),
      deleteButton,
    ];
    for (const button of selectionButtons) {
      button.disabled = true;
    }
    this.selectionButtons = selectionButtons;
    this.pointTypeRow = propertyBoxRow(STRINGS.changeTo, STRINGS.changePointHint, this.pointTypeBox());
    const toolsSelect = this.toolsBox();
    this.toolsSelect = toolsSelect;
    this.piecesSelect = this.piecesBox();
    this.piecesRow = propertyBoxRow(STRINGS.pieceView, STRINGS.piecesBoxHint, this.piecesSelect);
    const canvasElement = element('canvas', HTMLCanvasElement);
    // As View → Annotations, which the pattern keeps
    const annotations = toggleButton(ICONS.annotations, STRINGS.annotations, STRINGS.annotationsHint, true, (show) => {
      this.run(this.canvas.setAnnotations(show));
    });
    // As View → All Sizes, for the session; only with a size table, as the scene says
    const allSizes = toggleButton(ICONS.allSizes, STRINGS.allSizes, STRINGS.allSizesHint, false, (show) => {
      this.canvas.setAllSizes(show);
    });
    allSizes.disabled = true;
    this.canvas = new PatternCanvas(canvasElement, this.document, tables, preferences ?? DEFAULT_PREFERENCES, {
      message: showMessage,
      selectionChanged: (ids) => {
        document.body.dataset.selection = ids.join(' ');
        for (const button of selectionButtons) {
          button.disabled = ids.length === 0;
        }
        showToolsBox(toolsSelect, ids.length > 0);
        this.selected = [...ids];
        if (ids.length > 0) {
          this.leaveFilesTab();
        }
        this.showBoxes();
        this.tourChanged();
        this.objects.showSelection(ids);
        this.properties.showSelection(ids);
        this.features.showSelection(ids);
        this.garment.showSelection(ids);
      },
      viewShown: (scene) => {
        showPressed(annotations, scene.annotations);
        allSizes.disabled = !scene.otherSizes;
        this.shownScene = scene;
        this.showPieceView(scene);
        this.showBoxes();
      },
      sizeProblems: (problems) => {
        this.sizeProblems = problems;
        this.listProblems();
      },
      failed: showFailure,
      painted: (view, unit) => {
        rulers.showView(view, unit);
        this.garment.showCanvasView(view, canvasElement.clientWidth, canvasElement.clientHeight);
        this.tour?.viewChanged();
      },
      pointerAt: (model) => {
        rulers.showPointer(model);
      },
      canPaste: () => this.copied !== '',
      contextMenu: (menu, clientX, clientY) => {
        showContextMenu(menu, clientX, clientY, {
          run: (item) => {
            this.runContextItem(item);
          },
          pick: (id) => {
            this.canvas.select([id]);
          },
        });
      },
    });
    this.objects = new ObjectsPanel(this.document, {
      ...this.listEvents(),
      select: (keys) => {
        this.canvas.select([...keys]);
        this.run(this.canvas.revealSelection());
      },
      zoom: () => {
        this.run(this.canvas.zoomToSelection());
      },
      delete: () => {
        this.run(this.canvas.deleteSelection());
      },
    });
    this.properties = new PropertiesPanel(this.document, {
      message: showMessage,
      failed: showFailure,
      suggestChanged: (id, field) => {
        this.canvas.setFieldLock(id, field);
      },
      suggestPreview: (preview) => {
        this.canvas.showSuggestPreview(preview);
      },
      suggestObjects: (ids) => {
        this.canvas.showSuggestionObjects(ids);
      },
      noteText: (id, text) => {
        this.canvas.showNoteText(id, text);
      },
    });
    const side = new SideTabs(element('side', HTMLElement), window.matchMedia('(max-width: 640px)').matches);
    this.side = side;
    this.variables = new VariablesPanel(this.document, {
      ...this.listEvents(),
      import: () => {
        this.importVariables();
      },
    });
    this.roleRow = propertyBoxRow(STRINGS.drawAs, STRINGS.drawRoleHint, this.roleBox());
    this.properties.boxes.append(this.roleRow, this.piecesRow, this.pointTypeRow);
    this.showBoxes();
    this.filesPanel = new FilesPanel(
      {
        cloud: storage?.cloud,
        extensions: [PATTERN_EXTENSION],
        examples: STRINGS.exampleCaptions.map(([path = '', caption = '']) => [path, caption]),
        examplesHint: STRINGS.examplesHint,
      },
      {
        open: (choice) => {
          this.run(this.openChosen(choice));
        },
        saving: {
          save: () => {
            this.saveHome(false);
          },
          saveAs: (choice) => {
            this.runSave(this.saveTo(async (files) => Promise.resolve(files.cloudFile(choice))));
          },
        },
        example: (path) => {
          if (this.mayDropChanges()) {
            this.run(this.openExample(path));
          }
        },
      },
    );
    // First, so an app started with nothing to open shows the examples
    side.addSection('files', STRINGS.tabFiles, ICONS.filesTab, this.filesPanel);
    side.addSection('properties', STRINGS.tabProperties, ICONS.propertiesTab, this.properties);
    side.addSection('objects', STRINGS.tabObjects, ICONS.objectsTab, this.objects);
    this.garment = new GarmentPanel(this.document, {
      hoverPiece: (id) => {
        this.canvas.showOutsideHover(id);
      },
      selectPiece: (id) => {
        this.canvas.select([id]);
      },
      message: showMessage,
      failed: showFailure,
    });
    side.addSection('garment', STRINGS.tabGarment, ICONS.garmentTab, this.garment);
    side.addSection('variables', STRINGS.tabVariables, ICONS.variablesTab, this.variables);
    this.measurements = new MeasurementsPanel(this.document, this.listEvents());
    this.measurements.patternFileName = () => this.document.fileName;
    if (this.files !== undefined) {
      const files = this.files;
      // The file it is written to, chosen before the edits are made
      let target: StoredFile | undefined;
      this.measurements.saver = {
        prepare: async (path, isNew) => {
          target = await this.measurementsTarget(files, path);
          if (target === undefined || !(await files.mayWrite(target))) {
            return undefined;
          }
          // A new set is recorded where it was put, when the pattern's folder is known
          const recorded =
            isNew && this.patternHandle !== undefined ? await files.pathBetween(this.patternHandle, target) : undefined;
          return recorded ?? (isNew ? files.nameOf(target) : path);
        },
        write: async (_path, text) => {
          if (target === undefined) {
            return false;
          }
          const result = await files.write(target, text);
          if (!result.written) {
            showMessage(writeFailed(result, files.nameOf(target)));
            return false;
          }
          // The tab then says what was saved
          this.measurementsHandle = result.file;
          return true;
        },
      };
    }
    side.addSection('measurements', STRINGS.tabMeasurements, ICONS.measurementsTab, this.measurements);
    this.printDialog = new PrintDialog(this.document, {
      fileName: () => this.document.fileName || DEFAULT_FILE_NAME,
      message: showMessage,
      failed: showFailure,
    });
    this.materialsDialog = new MaterialsDialog(this.document, {
      failed: showFailure,
      historyKey: (event) => (this.matches(event, 'undo') ? 'undo' : this.matches(event, 'redo') ? 'redo' : undefined),
    });
    this.materials = new MaterialsPanel(this.document, {
      edit: (index) => {
        this.materialsDialog.open(index);
      },
      failed: showFailure,
    });
    side.addSection('materials', STRINGS.tabMaterials, ICONS.materialsTab, this.materials);
    this.features = new FeaturesPanel(this.document, { message: showMessage, failed: showFailure });
    side.addSection('features', STRINGS.tabFeatures, ICONS.featuresTab, this.features);
    const cloud = storage?.cloud;
    if (cloud?.assistant !== undefined) {
      const assistant = new AssistantPanel(
        {
          methods: 'editor_assistant_',
          document: this.document,
          welcome: STRINGS.claudeWelcome,
          privacy: (host, measurements) =>
            measurements ? STRINGS.claudePrivacyShared(host) : STRINGS.claudePrivacyWithheld(host),
          measurements: (preferences ?? DEFAULT_PREFERENCES).assistantMeasurements,
          ui: () => ({
            file: this.document.fileName,
            selection: this.selected,
            labels: this.canvas.labels,
            view: this.canvas.region,
          }),
          busy: () => this.canvas.busy,
        },
        cloud,
        cloud.assistant,
      );
      side.addSection('claude', STRINGS.tabClaude, ICONS.claudeTab, assistant);
    }
    this.problems = new ProblemsPanel({
      choose: (key) => {
        this.showProblem(this.problemSubject(key));
      },
      hover: (key) => {
        const subject = this.problemSubject(key);
        this.canvas.showOutsideHover(subject.kind === 'object' ? subject.id : '');
      },
      zoom: (key) => {
        if (this.problemSubject(key).kind === 'object') {
          this.run(this.canvas.zoomToSelection());
        }
      },
    });
    // Filled on every change, hidden or not, as its count shows on the icon
    this.problemLoads = new LatestOnly(async () => this.loadProblems(), showFailure);
    this.document.addListener((_document, changes) => {
      if (changes.has('pattern') || changes.has('objectsReplaced') || changes.has('measurements')) {
        this.problemLoads.push(0);
      }
    });
    this.problemLoads.push(0);
    // At the foot of the column, as in every app
    side.addSection('problems', STRINGS.tabProblems, ICONS.problemsTab, this.problems, true);
    this.undoButton = iconButton(ICONS.undo, STRINGS.undo, STRINGS.undo, () => {
      this.run(this.document.undo());
    });
    this.redoButton = iconButton(ICONS.redo, STRINGS.redo, STRINGS.redo, () => {
      this.run(this.document.redo());
    });
    // Their hints name the keys while those save to this computer (updateState)
    this.saveButton = iconButton(ICONS.save, STRINGS.save, '', () => {
      this.saveToComputer(false);
    });
    // A download asks where to put it anyway
    this.saveAsButton =
      this.files === undefined
        ? undefined
        : iconButton(ICONS.saveAs, STRINGS.saveAs, '', () => {
            this.saveToComputer(true);
          });
    this.rulersButton = iconButton(ICONS.rulers, STRINGS.rulers, STRINGS.rulersHint(shortcutOf('rulers')), () => {
      this.toggleRulers();
    });
    this.rulersButton.classList.add('chosen');
    // As the desktop's View → Dependents, with its icon
    const dependents = toggleButton(ICONS.dependents, STRINGS.dependents, STRINGS.dependentsHint, false, (show) => {
      this.canvas.setDependents(show);
    });
    // As View → Piece Fills and Problems, on until hidden, for the session
    const pieceFills = toggleButton(ICONS.pieceFills, STRINGS.pieceFills, STRINGS.pieceFillsHint, true, (show) => {
      this.canvas.pieceFills = show;
    });
    const problemHalos = toggleButton(
      ICONS.problemsTab,
      STRINGS.problemHalos,
      STRINGS.problemHalosHint,
      true,
      (show) => {
        this.canvas.problemHalos = show;
      },
    );
    const selectPrevious = iconButton(
      ICONS.selectPrevious,
      STRINGS.selectPrevious,
      STRINGS.selectPreviousHint(shortcutOf('selectPrevious')),
      () => {
        this.run(this.stepSelection(true));
      },
    );
    const selectNext = iconButton(
      ICONS.selectNext,
      STRINGS.selectNext,
      STRINGS.selectNextHint(shortcutOf('selectNext')),
      () => {
        this.run(this.stepSelection(false));
      },
    );
    // The field being typed in keeps the cursor, for the next object's
    for (const button of [selectPrevious, selectNext]) {
      button.addEventListener('mousedown', (event) => {
        event.preventDefault();
      });
    }
    const zoomIn = iconButton(
      ICONS.zoomIn,
      STRINGS.zoomIn,
      STRINGS.withShortcut(STRINGS.zoomInHint, shortcutOf('zoomIn')),
      () => {
        this.canvas.zoomIn();
      },
    );
    const zoomOut = iconButton(
      ICONS.zoomOut,
      STRINGS.zoomOut,
      STRINGS.withShortcut(STRINGS.zoomOutHint, shortcutOf('zoomOut')),
      () => {
        this.canvas.zoomOut();
      },
    );
    const trueSize = iconButton(
      ICONS.trueSize,
      STRINGS.trueSize,
      STRINGS.withShortcut(STRINGS.trueSizeHint, shortcutOf('trueSize')),
      () => {
        this.canvas.zoomTrueSize();
      },
    );
    const paste = iconButton(ICONS.paste, STRINGS.paste, STRINGS.pasteHint(shortcutOf('paste')), () => {
      this.run(this.pasteFromButton());
    });
    const fit = iconButton(ICONS.fit, STRINGS.fit, STRINGS.fitHint, () => {
      this.canvas.fitAll();
    });
    // These show only their icons, to keep the toolbar to two rows
    for (const button of [
      this.undoButton,
      this.redoButton,
      ...selectionButtons,
      paste,
      fit,
      zoomIn,
      zoomOut,
      trueSize,
      this.rulersButton,
      dependents,
      allSizes,
      pieceFills,
      annotations,
      problemHalos,
      selectPrevious,
      selectNext,
    ]) {
      button.classList.add('icon-only');
    }
    toolbar.append(
      this.newPatternButton(),
      iconButton(
        ICONS.open,
        STRINGS.open,
        STRINGS.withShortcut(this.files === undefined ? STRINGS.openHint : STRINGS.openFileHint, shortcutOf('open')),
        () => {
          this.open();
        },
      ),
      this.measurementsBox(),
      this.saveButton,
      ...(this.saveAsButton === undefined ? [] : [this.saveAsButton]),
      this.undoButton,
      this.redoButton,
      ...this.selectionButtons.slice(0, 2),
      paste,
      this.deleteButton,
      iconButton(ICONS.importStamp, STRINGS.importStamp, STRINGS.importStamp, () => {
        stampInput.click();
      }),
      iconButton(ICONS.exportDraft, STRINGS.exportDraft, STRINGS.exportDraftHint, () => {
        this.run(this.exportDraft());
      }),
      iconButton(ICONS.print, STRINGS.print, STRINGS.printHint, () => {
        this.printDialog.open();
      }),
      iconButton(ICONS.publish, STRINGS.publish, STRINGS.publishHint, () => {
        this.publish();
      }),
      zoomIn,
      zoomOut,
      fit,
      trueSize,
      this.rulersButton,
      dependents,
      allSizes,
      pieceFills,
      annotations,
      problemHalos,
      selectPrevious,
      selectNext,
      this.labelBox(),
      this.toolsSelect,
    );
    // The tools, then the commands, in one list down the left that goes on in
    // a second column when the window is too short for it
    for (const tool of tables.tools.filter((each) => this.canvas.hasTool(each.name))) {
      const button = iconButton(
        tool.icon,
        tool.caption,
        tool.keys === '' ? tool.caption : STRINGS.withShortcut(tool.caption, shortcutText(tool.keys)),
        () => {
          this.useTool(tool.name);
        },
      );
      button.dataset.tool = tool.name;
      this.toolButtons.set(tool.name, button);
      toolsBar.append(button);
    }
    toolsBar.append(...this.commandButtons(selectionButtons));
    fitToolRows(toolsBar);
    openInput.addEventListener('change', () => {
      this.run(this.openFiles([...(openInput.files ?? [])].map((file) => ({ file, handle: undefined }))));
      openInput.value = '';
    });
    importInput.addEventListener('change', () => {
      const file = importInput.files?.[0];
      if (file !== undefined) {
        this.run(this.importVariablesFrom(file));
      }
      importInput.value = '';
    });
    stampInput.addEventListener('change', () => {
      const file = stampInput.files?.[0];
      if (file !== undefined) {
        this.run(this.importStamp(file));
      }
      stampInput.value = '';
    });
    measurementsInput.addEventListener('change', () => {
      const file = measurementsInput.files?.[0];
      if (file !== undefined) {
        this.measurementsHandle = undefined;
        this.run(this.useMeasurements(file));
      }
      measurementsInput.value = '';
    });
    document.addEventListener('keydown', (event) => {
      this.keyDown(event);
    });
    // The paste key gives the clipboard's text without asking; in a field it pastes text
    document.addEventListener('paste', (event) => {
      if (document.querySelector('dialog[open]') !== null || isTextField(event.target)) {
        return;
      }
      event.preventDefault();
      this.run(this.paste(event.clipboardData?.getData('text/plain')));
    });
    // Every label shows while the show-labels key is held
    document.addEventListener('keyup', (event) => {
      if (this.isShowLabelsKey(event)) {
        this.canvas.holdLabels(false);
      }
    });
    window.addEventListener('blur', () => {
      this.canvas.holdLabels(false);
    });
    this.document.addListener(() => {
      this.updateState();
    });
    this.autosave = new Autosave(
      'design',
      this.document,
      async () => {
        // The pattern file's text, and its measurement set's when it was given as text
        const snapshot = await this.document.read('editor_snapshot');
        const texts = new Map([[WORK_PATTERN, stringField(snapshot, 'text') ?? '']]);
        const measurementsText = stringField(snapshot, 'measurementsText');
        if (measurementsText !== undefined) {
          texts.set(WORK_MEASUREMENTS, measurementsText);
        }
        return texts;
      },
      () => ({
        fileName: this.document.fileName,
        handles: { [WORK_PATTERN]: this.patternHandle, [WORK_MEASUREMENTS]: this.measurementsHandle },
      }),
      (kept) => {
        // For the tests
        document.body.dataset.workKept = String(kept);
      },
    );
    listenForSaved((saved) => {
      this.run(this.takeSavedSet(saved));
    });
    this.tour = new TourController(
      this.document,
      this.tourWindow(),
      element('canvas-host', HTMLElement),
      element('canvas-area', HTMLElement),
    );
    side.opened = () => {
      this.filesTabWaits = false;
      this.tourChanged();
    };
    this.useTool(SELECT_TOOL);
    this.updateState();
  }

  async start(): Promise<void> {
    // The empty pattern is in the user's unit, as the desktop's first is
    const unit = this.preferences?.measureUnit ?? 'mm';
    if (unit !== 'mm') {
      await this.document.call('editor_new', { units: unit });
    }
    await this.document.refresh();
    this.updateState();
    this.autosave.start();
    // Offline use is a convenience: the app runs without it
    keepOffline(toolbar, async () => this.autosave.flush(), showFailure).catch((error: unknown) => {
      console.warn('not kept for offline use', error);
    });
    const path = pathFromAddress();
    if (path !== undefined) {
      this.leaveFilesTab();
    }
    this.filesPanel.start();
    await (path === undefined ? this.offerLeftOver() : this.openAddressed(path));
  }

  // The Files tab the app opened with gives way to Properties; one the user
  // opened stays, and a folded panel stays folded
  private leaveFilesTab(): void {
    if (this.filesTabWaits) {
      this.filesTabWaits = false;
      this.side.turnTo('properties');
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
      showActions(got.problem, got.action === undefined ? [] : [got.action]);
      return;
    }
    if (!got.file.name.toLowerCase().endsWith(PATTERN_EXTENSION)) {
      showMessage(STRINGS.notAPattern(got.file.name));
      return;
    }
    await this.openFiles([got]);
    await this.offerLeftOver();
  }

  // The newest work a closed tab left, to open again or drop; then the next
  private async offerLeftOver(): Promise<void> {
    const [work] = await this.autosave.leftOver();
    if (work === undefined) {
      return;
    }
    this.leaveFilesTab();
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

  // Opens the work as it was, still to be saved, with the files it came from
  private async openWork(work: Work): Promise<void> {
    if (!this.mayDropChanges()) {
      return;
    }
    const texts = await this.autosave.texts(work);
    await this.openPattern(new File([texts.get(WORK_PATTERN) ?? ''], work.fileName), work.handles[WORK_PATTERN]);
    const measurementsText = texts.get(WORK_MEASUREMENTS);
    if (measurementsText !== undefined) {
      // The pattern keeps the file it records
      await this.document.call('use_measurements', { text: measurementsText });
      this.wantedMeasurements = '';
      this.measurementsHandle = work.handles[WORK_MEASUREMENTS];
    }
    this.document.fileName = work.fileName;
    await this.document.call('editor_mark_unsaved');
    await this.autosave.discard(work);
    showMessage(STRINGS.workOpened(work.fileName === '' ? STRINGS.untitled : work.fileName));
  }

  // Opening something else drops unsaved changes, kept only for this tab, so the user is asked first
  private mayDropChanges(): boolean {
    return (!this.document.state.modified || window.confirm(STRINGS.discardChanges)) && this.mayDropMeasurementEdits();
  }

  // Edit > Copy or Cut: the fragment goes on the clipboard as text, so
  // another tab or the desktop app can paste it, and is kept here too
  private async copy(cut: boolean): Promise<void> {
    const text = await this.canvas.copySelection(cut);
    if (text === '') {
      return;
    }
    this.copied = text;
    this.copiedToClipboard = false;
    try {
      await navigator.clipboard.writeText(text);
      this.copiedToClipboard = true;
    } catch {
      // Refused, as without a click or a secure page: Paste takes it from here
    }
  }

  // The clipboard's text, unless the last copy never reached it
  private async paste(clipboardText: string | undefined): Promise<void> {
    const text =
      clipboardText !== undefined && clipboardText !== '' && (this.copiedToClipboard || this.copied === '')
        ? clipboardText
        : this.copied;
    if (text === '') {
      showMessage(STRINGS.nothingToPaste);
      return;
    }
    await this.canvas.paste(text);
  }

  // The Paste button has no paste event, so reads the clipboard itself, which the browser may refuse
  private async pasteFromButton(): Promise<void> {
    let text: string | undefined;
    try {
      text = await navigator.clipboard.readText();
    } catch {
      text = undefined;
    }
    await this.paste(text);
  }

  // An entry of the canvas's right-click menu, as the same command on the toolbar or a box
  private runContextItem(item: ContextItem): void {
    switch (item.action) {
      case 'selectionCommand':
        this.run(this.canvas.selectionCommand(item.name));
        break;
      case 'changePoint':
        this.run(this.canvas.convertPoint(item.name));
        break;
      case 'transform':
        this.useTool(SELECT_TOOL);
        this.canvas.startTransform(item.name);
        break;
      case 'pieceView':
        this.run(this.canvas.pieceView(item.name));
        break;
      case 'cut':
      case 'copy':
        this.run(this.copy(item.action === 'cut'));
        break;
      case 'paste':
        this.run(this.pasteFromButton());
        break;
      case 'delete':
        this.run(this.canvas.deleteSelection());
        break;
    }
  }

  // A save, one that goes wrong said as any not done
  private runSave(pending: Promise<void>): void {
    pending.catch((error: unknown) => {
      const known = error instanceof EngineError;
      if (!known) {
        console.error(error);
      }
      showNotSaved(known ? error.message : STRINGS.failed(error instanceof Error ? error.message : String(error)));
    });
  }

  private run(pending: Promise<void>): void {
    pending.catch((error: unknown) => {
      if (error instanceof EngineError) {
        showMessage(error.message);
      } else {
        showFailure(error);
      }
    });
  }

  // File > New, in the unit asked for: at first the user's when the host
  // gives it, else the open pattern's. The file, measurement file and folder
  // of the pattern open are forgotten
  private async newPattern(): Promise<void> {
    if (!this.mayDropChanges()) {
      return;
    }
    const units = await chooseNewUnit(
      this.tables.newPattern,
      this.preferences?.measureUnit ?? this.shownScene?.unit ?? 'mm',
    );
    if (units === undefined) {
      return;
    }
    await this.tour.end();
    this.leaveFilesTab();
    await this.document.call('editor_new', { units });
    this.editLink = '';
    this.patternHandle = undefined;
    this.measurementsHandle = undefined;
    this.wantedMeasurements = '';
    this.document.fileName = '';
    this.updateState();
    showMessage(STRINGS.newPatternMade(units));
  }

  // File > Publish…: the Publish app in a new tab, given the pattern as it
  // stands, unsaved edits and all, and its measurement file, with the files
  // they came from, so it starts a layout for them
  private publish(): void {
    const opened = openAppWith(new URL('../publish/', window.location.href), async () => {
      const snapshot = await this.document.read('editor_snapshot');
      const files: HandedFile[] = [
        {
          name: this.document.fileName === '' ? DEFAULT_FILE_NAME : this.document.fileName,
          text: stringField(snapshot, 'text') ?? '',
          handle: this.patternHandle,
        },
      ];
      const measurementsText = stringField(snapshot, 'measurementsText');
      const measurementsFile = stringField(snapshot, 'measurementsFile') ?? '';
      if (measurementsText !== undefined && measurementsFile !== '') {
        // Found by the name the pattern records
        files.push({ name: baseName(measurementsFile), text: measurementsText, handle: this.measurementsHandle });
      }
      return files;
    });
    if (!opened) {
      showMessage(STRINGS.tabBlocked);
    }
  }

  // File > Measurements, as a box that goes back to its caption once one is chosen
  private measurementsBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'measurements-box';
    box.title = STRINGS.measurementsBoxHint;
    box.add(new Option(STRINGS.measurements, '', true, true));
    const items: [string, string, string][] = [
      ['open', STRINGS.openSet, STRINGS.measurementsHint],
      ['new', STRINGS.newSet, STRINGS.newSetHint],
      ['edit', STRINGS.editSet, STRINGS.editSetHint],
    ];
    for (const [value, caption, hint] of items) {
      const option = new Option(caption, value);
      option.title = hint;
      box.add(option);
    }
    box.addEventListener('change', () => {
      const chosen = box.value;
      box.value = '';
      if (chosen === 'open') {
        this.openMeasurements();
      } else if (chosen === 'new') {
        this.run(this.newSet());
      } else if (chosen === 'edit') {
        this.editSet();
      }
    });
    return box;
  }

  // File > Measurements > New Set, as the desktop's: an empty set the pattern
  // uses at once, filled in the Measurements tab. With File System Access it
  // is written where the user chooses, else kept here until the tab saves it.
  private async newSet(): Promise<void> {
    if (!this.mayDropMeasurementEdits()) {
      return;
    }
    const pattern = this.document.fileName;
    const name = `${pattern === '' ? STRINGS.measurementsNewFile : pattern.replace(/\.[^.]*$/, '')}${MEASUREMENTS_EXTENSION}`;
    const text = stringField(await this.document.read('editor_measurements_empty'), 'text') ?? '';
    const files = this.files;
    if (files === undefined) {
      await this.useMeasurements(new File([text], name));
    } else {
      const handle = await files.chooseSave(name, 'measurements', this.patternHandle ?? this.measurementsHandle);
      if (handle === undefined) {
        return;
      }
      const result = await files.write(handle, text);
      if (!result.written) {
        showMessage(writeFailed(result, files.nameOf(handle)));
        return;
      }
      await this.useMeasurementsFile(files, result.file);
    }
    this.side.open('measurements');
  }

  // File > Measurements > Edit in Measurements App: the set and the pattern
  // handed to the Measurements app in a new tab, which checks the one
  // against the other; when it saves the set, it is taken again here
  private editSet(): void {
    if (this.measurements.hasPending) {
      showMessage(STRINGS.saveSetEditsFirst);
      return;
    }
    const link = newLink();
    const opened = openAppWith(
      new URL('../measurements/', window.location.href),
      async () => {
        const snapshot = await this.document.read('editor_snapshot');
        const setText = stringField(snapshot, 'measurementsText');
        const setFile = stringField(snapshot, 'measurementsFile') ?? '';
        if (setText === undefined || setFile === '') {
          return [];
        }
        this.editLink = link;
        return [
          { name: baseName(setFile), text: setText, handle: this.measurementsHandle },
          {
            name: this.document.fileName === '' ? DEFAULT_FILE_NAME : this.document.fileName,
            text: stringField(snapshot, 'text') ?? '',
            handle: this.patternHandle,
          },
        ];
      },
      link,
    );
    if (!opened) {
      showMessage(STRINGS.tabBlocked);
    }
  }

  // A set another tab saved is taken again when it is this pattern's: the
  // same file, or, without file handles, the one handed over to be edited
  private async takeSavedSet(saved: SavedSet): Promise<void> {
    const same =
      this.files !== undefined && saved.handle !== undefined && this.measurementsHandle !== undefined
        ? await this.files.same(saved.handle, this.measurementsHandle)
        : saved.link !== '' && saved.link === this.editLink;
    if (!same) {
      return;
    }
    if (this.measurements.hasPending && !window.confirm(STRINGS.setSavedElsewhere(saved.name))) {
      return;
    }
    // The pattern keeps the file it records
    await this.document.call('use_measurements', { text: saved.text });
    this.measurementsHandle ??= saved.handle;
    showMessage(STRINGS.setReloaded(saved.name));
  }

  // The Files tab's Open: a pattern in cloud storage
  private async openChosen(choice: CloudChoice): Promise<void> {
    const files = this.files;
    if (files === undefined || !this.mayDropChanges()) {
      return;
    }
    const handle = await files.latest(choice);
    if (handle !== undefined) {
      await this.openFiles([{ file: await files.read(handle), handle }]);
    }
  }

  // The toolbar's Open and Ctrl+O: a pattern on this computer
  private open(): void {
    if (!this.mayDropChanges()) {
      return;
    }
    const files = this.files;
    if (files === undefined) {
      openInput.click();
      return;
    }
    this.run(
      files.computer
        .openPattern(this.patternHandle)
        .then(async (handles) =>
          this.openFiles(
            await Promise.all(handles.map(async (handle) => ({ file: await files.read(handle), handle }))),
          ),
        ),
    );
  }

  // The Variables tab's Import…: another pattern's variables, from a file the user chooses
  private importVariables(): void {
    const files = this.files;
    if (files === undefined) {
      importInput.click();
      return;
    }
    this.run(
      files.openOtherPattern(this.patternHandle).then(async (handle) => {
        if (handle !== undefined) {
          await this.importVariablesFrom(await files.read(handle));
        }
        return undefined;
      }),
    );
  }

  // As the desktop, the new variables are chosen in the tab, and a variable
  // kept or nothing imported is said in a dialog as well as the status bar
  private async importVariablesFrom(file: File): Promise<void> {
    const answer = await this.document.call('editor_variable_import', { text: await file.text(), fileName: file.name });
    const message = stringField(answer, 'message') ?? '';
    showMessage(message);
    const added = idsField(answer, 'added');
    if (added.length > 0) {
      this.side.open('variables');
      this.variables.showSelection(added);
    }
    if (booleanField(answer, 'done') !== true || booleanField(answer, 'warning') === true) {
      window.alert(message);
    }
  }

  private async importStamp(file: File): Promise<void> {
    if (file.size > MAX_SVG_BYTES) {
      showMessage(STRINGS.stampTooLarge(MAX_SVG_BYTES / (1024 * 1024)));
      return;
    }
    const generation = this.document.state.generation;
    const svg = await file.text();
    if (this.document.state.generation !== generation) {
      return;
    }
    const answer = await this.canvas.importStamp(svg, file.name);
    if (answer === undefined || booleanField(answer, 'done') !== true) {
      return;
    }
    showMessage(STRINGS.stampAdded(file.name));
    const warnings = stringsField(answer, 'warnings') ?? [];
    if (warnings.length > 0) {
      window.alert(STRINGS.stampWarnings(warnings));
    }
  }

  private openMeasurements(): void {
    if (!this.mayDropMeasurementEdits()) {
      return;
    }
    const files = this.files;
    if (files === undefined) {
      measurementsInput.click();
      return;
    }
    this.run(
      files.openMeasurements(this.patternHandle ?? this.measurementsHandle).then(async (handle) => {
        if (handle !== undefined) {
          await this.useMeasurementsFile(files, handle);
        }
        return undefined;
      }),
    );
  }

  // Recorded by its path from the pattern when a granted folder holds both, else by its name
  private async useMeasurementsFile(files: Storage, handle: StoredFile): Promise<void> {
    const path = this.patternHandle === undefined ? undefined : await files.pathBetween(this.patternHandle, handle);
    await this.useMeasurements(await files.read(handle), path);
    this.measurementsHandle = handle;
    if (this.patternHandle !== undefined) {
      const kept = await this.keepSetWith(files, this.patternHandle);
      if (kept.declined === true) {
        showMessage(STRINGS.cloudSetNotBeside(files.nameOf(handle)));
      } else if (kept.note !== '') {
        showMessage(kept.note);
      }
    }
  }

  // Where the storage finds the set by the path the pattern records, as
  // cloud storage does, it must be a file of the pattern's folder, named
  // plainly (issue #464). One there already, as the file in use or of the same
  // text, is used; another is copied there if the user agrees, before the
  // pattern is written. When the folder has a different file of that name, the
  // user chooses that one or a copy under the next free name. Declined, the
  // pattern is not saved there. A set the pattern names but has not got is
  // named plainly, to be put beside it later.
  private async keepSetWith(files: Storage, pattern: StoredFile): Promise<SetKept> {
    const nothing: SetKept = { ok: true, note: '' };
    const generation = this.document.state.generation;
    const snapshot = await this.document.read('editor_snapshot');
    const text = stringField(snapshot, 'measurementsText') ?? '';
    const recorded = stringField(snapshot, 'measurementsFile') ?? '';
    const name = recorded.split(/[\\/]/u).at(-1) ?? '';
    const place = name === '' ? undefined : files.placeFor(pattern, name);
    if (place === undefined) {
      return nothing;
    }
    const before = { handle: this.measurementsHandle, path: recorded };
    const use = async (handle: StoredFile | undefined, path: string): Promise<SetKept> => {
      if (this.document.state.generation === generation) {
        this.measurementsHandle = handle;
        await this.recordSetAt(path, recorded);
      }
      return { ok: true, note: '', before };
    };
    if (text === '') {
      return use(undefined, name);
    }
    if (before.handle !== undefined && (await files.same(before.handle, place))) {
      return use(before.handle, name);
    }
    const notSaved: SetKept = { ok: false, declined: true, note: STRINGS.cloudSetNotSaved(files.nameOf(pattern)) };
    let copy = name;
    let found = await files.findBeside(pattern, copy, false);
    if (found.problem !== undefined) {
      return { ok: false, note: found.problem };
    }
    if (found.file !== undefined) {
      const there = await files.read(found.file);
      if ((await there.text()) === text) {
        return use(found.file, name);
      }
      if (
        this.document.state.generation === generation &&
        window.confirm(STRINGS.cloudUseOtherSet(name)) &&
        this.mayDropMeasurementEdits()
      ) {
        await this.useMeasurements(new File([await there.text()], name), name);
        this.measurementsHandle = found.file;
        return { ok: true, note: '' };
      }
      // The next free name, unless one of them already holds the set
      const [stem, extension] = splitExtension(name);
      for (let number = 2; found.file !== undefined; number++) {
        copy = `${stem}${String(number)}${extension}`;
        // One after another: each name is looked for until one is free
        // oxlint-disable-next-line no-await-in-loop
        found = await files.findBeside(pattern, copy, false);
        if (found.problem !== undefined) {
          return { ok: false, note: found.problem };
        }
        // oxlint-disable-next-line no-await-in-loop
        if (found.file !== undefined && (await (await files.read(found.file)).text()) === text) {
          return use(found.file, copy);
        }
      }
      if (this.document.state.generation !== generation || !window.confirm(STRINGS.cloudSaveSetAs(copy))) {
        return notSaved;
      }
    } else if (this.document.state.generation !== generation || !window.confirm(STRINGS.cloudSaveSet(name))) {
      return notSaved;
    }
    const target = files.placeFor(pattern, copy) ?? place;
    const result = await files.write(target, text);
    return result.written ? use(result.file, copy) : { ok: false, note: writeFailed(result, copy) };
  }

  private async recordSetAt(path: string, recorded: string): Promise<void> {
    if (path !== recorded) {
      await this.document.call('editor_measurements_move', { file: path });
    }
  }

  // The set's file to write: the one it came from, else the one the pattern
  // names in a granted folder, else one the user chooses
  private async measurementsTarget(files: Storage, path: string): Promise<StoredFile | undefined> {
    if (this.measurementsHandle !== undefined) {
      return this.measurementsHandle;
    }
    if (this.patternHandle !== undefined) {
      const found = await files.findBeside(this.patternHandle, path, true);
      if (found.file !== undefined) {
        return found.file;
      }
    }
    return files.chooseSave(baseName(path), 'measurements', this.patternHandle);
  }

  // Looks in the granted folders, asking leave to read them, then has the
  // user choose the folder that holds the pattern and its measurements, or,
  // where no folder is granted, as in cloud storage, the measurement file itself
  private async findMeasurements(): Promise<void> {
    const files = this.files;
    const pattern = this.patternHandle;
    const wanted = this.wantedMeasurements;
    if (files === undefined || pattern === undefined || wanted === '') {
      return;
    }
    let found = await files.findBeside(pattern, wanted, true);
    if (found.problem !== undefined) {
      this.offerFind(wanted, found.problem);
      return;
    }
    if (found.file === undefined && files.placeFor(pattern, wanted) !== undefined) {
      const chosen = await files.openMeasurements(pattern);
      if (this.patternHandle !== pattern) {
        return;
      }
      if (chosen === undefined) {
        this.offerFind(wanted);
      } else {
        await this.useMeasurementsFile(files, chosen);
      }
      return;
    }
    if (found.file === undefined && !found.needsLeave) {
      if (!(await files.grantFolder(pattern))) {
        this.offerFind(wanted);
        return;
      }
      found = await files.findBeside(pattern, wanted, false);
    }
    if (found.file === undefined) {
      showMessage(STRINGS.needsMeasurements(wanted));
    } else if (this.patternHandle === pattern) {
      await this.useMeasurementsFile(files, found.file);
    }
  }

  // Problem is why the storage could not look, when it could not
  private offerFind(wanted: string, problem?: string): void {
    const byPath = this.patternHandle !== undefined && this.files?.placeFor(this.patternHandle, wanted) !== undefined;
    showActions(problem ?? (byPath ? STRINGS.cloudFindSet(baseName(wanted)) : STRINGS.findMeasurements(wanted)), [
      [
        problem === undefined ? STRINGS.findMeasurementsButton : STRINGS.cloudTryAgain,
        () => {
          this.run(this.findMeasurements());
        },
      ],
    ]);
  }

  // Another pattern or set drops the measurement edits not saved, so the user is asked first
  private mayDropMeasurementEdits(): boolean {
    return !this.measurements.hasPending || window.confirm(STRINGS.discardMeasurementEdits);
  }

  // The pattern's problems in full (editor_problems), each keyed by what it is about
  private async loadProblems(): Promise<void> {
    const generation = this.document.state.generation;
    const answer = await this.document.read('editor_problems');
    if (generation !== this.document.state.generation) return;
    this.patternProblems = recordsField(answer, 'problems');
    this.canvas.showProblems(
      this.patternProblems.flatMap((problem) => {
        const subject = parseSubject(problem);
        return subject.kind === 'object' ? [subject.id] : [];
      }),
    );
    this.listProblems();
  }

  // The pattern's problems, then those of its other sizes while All Sizes is
  // on. Only the first are marked on the canvas, as on the desktop.
  private listProblems(): void {
    this.problemSubjects = new Map();
    const listed = [...this.patternProblems, ...this.sizeProblems].map((problem) => {
      const subject = parseSubject(problem);
      const key = subject.kind === 'none' ? '' : JSON.stringify(subject);
      this.problemSubjects.set(key, subject);
      return { key, text: stringField(problem, 'text') ?? '', blocking: false };
    });
    this.problems.setProblems(listed);
    this.side.setCount('problems', listed.length);
    this.side.setCaption(
      'problems',
      listed.length === 0 ? STRINGS.tabProblems : STRINGS.tabProblemsCount(listed.length),
    );
  }

  private problemSubject(key: string): ProblemSubject {
    return this.problemSubjects.get(key) ?? NO_SUBJECT;
  }

  // What a list tells the app; its rows' choices stay in the list unless a tab says otherwise
  // A problem with a measurement or variable is shown in its tab, and one with
  // an object on the canvas, the Problems tab staying open
  private showProblem(subject: ProblemSubject): void {
    switch (subject.kind) {
      case 'measurement':
        this.side.open('measurements');
        this.measurements.chooseKeys([subject.key]);
        break;
      case 'variable':
        this.side.open('variables');
        this.variables.chooseKeys([subject.id]);
        break;
      case 'object':
        this.canvas.select([subject.id]);
        this.run(this.canvas.revealSelection());
        break;
      case 'none':
        break;
    }
  }

  private listEvents(): ListPanelEvents {
    return {
      select: () => undefined,
      zoom: () => undefined,
      message: showMessage,
      failed: showFailure,
    };
  }

  // The example and the measurement file it names, from beside it on the site
  private async openExample(path: string): Promise<void> {
    const address = new URL(`examples/${path}`, window.location.href);
    const pattern = await fetchExampleFile(address);
    if (pattern === undefined) {
      showMessage(STRINGS.exampleMissing(baseName(path)));
      return;
    }
    await this.openPattern(pattern, undefined);
    if (this.wantedMeasurements === '') {
      return;
    }
    const measurements = await fetchExampleFile(new URL(this.wantedMeasurements, address));
    if (measurements === undefined) {
      showMessage(STRINGS.needsMeasurements(this.wantedMeasurements));
    } else {
      await this.useMeasurements(measurements);
    }
  }

  // The role new edges get, as the desktop's role box
  private roleBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'role';
    for (const role of this.tables.roles.values()) {
      box.add(new Option(role.caption, role.name, false, role.name === this.canvas.drawRole));
    }
    box.addEventListener('change', () => {
      this.canvas.drawRole = box.value;
      this.tourChanged();
    });
    return box;
  }

  // Each box over the Properties tab's rows shows while it applies: the role
  // while a tool draws edges, Pieces… while a piece is selected or one is out
  // of sight, and Change point to… while a point is selected
  private showBoxes(): void {
    const scene = this.shownScene;
    const selected = new Set(this.selected);
    const hasPiece = scene?.pieces.some((piece) => selected.has(piece.id)) ?? false;
    const hasPoint = scene?.points.some((point) => selected.has(point.id)) ?? false;
    const outOfSight = scene !== undefined && (scene.hiddenPieces > 0 || scene.isolated !== '');
    this.roleRow.hidden = !EDGE_TOOLS.has(this.tool);
    this.piecesRow.hidden = !hasPiece && !outOfSight;
    this.pointTypeRow.hidden = !hasPoint;
    this.properties.boxes.hidden = [this.roleRow, this.piecesRow, this.pointTypeRow].every(
      (row) => row.hidden === true,
    );
  }

  // Tools > Points > Change To on the desktop, as a box that goes back to
  // its caption once a type is chosen
  private pointTypeBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'point-type';
    box.title = STRINGS.changePointHint;
    box.add(new Option(STRINGS.changePointTo, '', true, true));
    for (const type of this.tables.pointTypes) {
      const option = new Option(type.caption, type.name);
      option.title = type.hint;
      box.add(option);
    }
    box.addEventListener('change', () => {
      const type = box.value;
      box.value = '';
      if (type !== '') {
        this.run(this.canvas.convertPoint(type));
      }
    });
    return box;
  }

  // The commands of the desktop's Tools > Edge, Offset and Points, as a box
  // that goes back to its caption once one is chosen
  private toolsBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'selection-command';
    box.title = STRINGS.toolsBoxHint;
    box.add(new Option(STRINGS.toolsBox, '', true, true));
    const groups = new Map<string, HTMLOptGroupElement>();
    for (const command of this.tables.selectionCommands) {
      const option = new Option(command.caption, command.name);
      option.title = command.hint;
      if (command.group === '') {
        box.add(option);
        continue;
      }
      let group = groups.get(command.group);
      if (group === undefined) {
        group = document.createElement('optgroup');
        group.label = command.group;
        groups.set(command.group, group);
        box.append(group);
      }
      group.append(option);
    }
    // Rotate, Mirror and Move Copy head Go to Source's group, as the desktop's
    // Tools > Transform; they are placed on the canvas
    const goToSource = this.tables.selectionCommands.find((command) => command.name === GO_TO_SOURCE);
    const transformGroup = goToSource === undefined ? undefined : groups.get(goToSource.group);
    const before = transformGroup?.firstChild ?? null;
    for (const transform of this.tables.transforms) {
      const option = new Option(transform.caption, TRANSFORM_PREFIX + transform.name);
      option.title = transform.hint;
      if (transformGroup === undefined) {
        box.add(option);
      } else {
        transformGroup.insertBefore(option, before);
      }
    }
    // Last, as on the desktop's Tools menu: it acts on the whole pattern
    const convert = new Option(this.tables.convertUnits.caption, CONVERT_UNITS);
    convert.title = this.tables.convertUnits.hint;
    box.add(convert);
    showToolsBox(box, false);
    box.addEventListener('change', () => {
      const command = box.value;
      box.value = '';
      if (command === CONVERT_UNITS) {
        this.run(this.canvas.convertUnits());
      } else if (command.startsWith(TRANSFORM_PREFIX)) {
        // Placed over the select tool, which it goes back to, as on the desktop
        this.useTool(SELECT_TOOL);
        this.canvas.startTransform(command.slice(TRANSFORM_PREFIX.length));
      } else if (command !== '') {
        this.run(this.canvas.selectionCommand(command));
      }
    });
    return box;
  }

  // The Tools commands the desktop has as buttons beside its tools, grouped as
  // its Tools menu, with Rotate, Mirror and Move Copy last; each group's first
  // is marked, for the line that parts it from the tools or the group before.
  // Those that act on the selection join Buttons, which nothing selected
  // disables; Suggest Seams, last, does not.
  private commandButtons(buttons: HTMLButtonElement[]): HTMLButtonElement[] {
    const made: HTMLButtonElement[] = [];
    let group: string | undefined;
    const add = (
      name: string,
      caption: string,
      hint: string,
      icon: string,
      inGroup: string,
      action: () => void,
      needsSelection = true,
    ): void => {
      const button = iconButton(icon, caption, `${caption}: ${hint}`, action);
      button.classList.toggle('group-start', inGroup !== group);
      group = inGroup;
      button.dataset.command = name;
      if (needsSelection) {
        button.disabled = true;
        buttons.push(button);
      }
      made.push(button);
    };
    for (const command of this.tables.selectionCommands.filter((each) => each.button)) {
      add(command.name, command.caption, command.hint, command.icon, command.group, () => {
        this.run(this.canvas.selectionCommand(command.name));
      });
    }
    for (const transform of this.tables.transforms) {
      add(
        TRANSFORM_PREFIX + transform.name,
        transform.caption,
        transform.hint,
        transform.icon,
        TRANSFORM_PREFIX,
        () => {
          this.useTool(SELECT_TOOL);
          this.canvas.startTransform(transform.name);
        },
      );
    }
    // Last, as on the desktop: it looks at the whole pattern, not the selection
    const suggest = this.tables.suggestSeams;
    add(
      SUGGEST_SEAMS,
      suggest.caption,
      suggest.hint,
      suggest.icon,
      SUGGEST_SEAMS,
      () => {
        this.run(this.canvas.suggestSeams());
      },
      false,
    );
    return made;
  }

  // The View menu's commands for overlapping pieces, as a box that goes back
  // to its caption once one is chosen
  private piecesBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'piece-view';
    box.title = STRINGS.piecesBoxHint;
    box.add(new Option(STRINGS.piecesBox, '', true, true));
    for (const command of this.tables.pieceViews) {
      const option = new Option(command.caption, command.name);
      option.title = command.hint;
      box.add(option);
    }
    box.addEventListener('change', () => {
      const command = box.value;
      box.value = '';
      if (command !== '') {
        this.run(this.canvas.pieceView(command));
      }
    });
    return box;
  }

  // The box is marked while pieces are out of sight, its hint saying which
  private showPieceView(scene: Scene): void {
    const isolated = scene.pieces.find((piece) => piece.id === scene.isolated);
    const notes = [
      ...(scene.hiddenPieces > 0 ? [STRINGS.piecesBoxHidden(scene.hiddenPieces)] : []),
      ...(isolated === undefined ? [] : [STRINGS.piecesBoxIsolated(isolated.name)]),
    ];
    this.piecesSelect.classList.toggle('chosen', notes.length > 0);
    this.piecesSelect.title = [STRINGS.piecesBoxHint, ...notes].join('; ');
  }

  // Which objects are labelled, as the desktop's Labels menu
  private labelBox(): HTMLSelectElement {
    const box = document.createElement('select');
    box.id = 'labels';
    box.title = STRINGS.labelsHint;
    const captions: Record<LabelMode, string> = {
      contextual: STRINGS.labelsContextual,
      all: STRINGS.labelsAll(shortcutText(this.tables.shortcuts.get('showLabels') ?? '')),
      none: STRINGS.labelsNone,
    };
    for (const mode of LABEL_MODES) {
      box.add(new Option(captions[mode], mode, false, mode === this.canvas.labels));
    }
    box.addEventListener('change', () => {
      this.canvas.labels = LABEL_MODES.find((mode) => mode === box.value) ?? 'contextual';
    });
    return box;
  }

  // File > New, marked for a tour's point
  private newPatternButton(): HTMLButtonElement {
    const button = iconButton(
      this.tables.newPattern.icon,
      this.tables.newPattern.caption,
      this.tables.newPattern.hint,
      () => {
        this.run(this.newPattern());
      },
    );
    button.dataset.command = 'newPattern';
    return button;
  }

  // Help > Tours…: the bundled tours; starting one is like File > New. The
  // tour named, as the address names one, is marked
  showTours(shown?: string): void {
    this.run(this.chooseTour(shown));
  }

  // At start-up: the Tours dialog at the tour the address names, else the
  // canvas's hint offering the first tour, until it is closed or a tour started
  offerTours(): void {
    const named = tourFromAddress();
    if (named !== undefined) {
      this.leaveFilesTab();
      this.showTours(named);
    } else if (tourHintWanted()) {
      this.tour.showFirstHint(() => {
        this.run(this.startNamedTour(BUNDLED_TOURS[0] ?? ''));
      });
    }
  }

  private async startNamedTour(name: string): Promise<void> {
    const tours = await loadTours(this.document, window.location.href);
    const tour = tours.find((each) => each.name === name);
    if (tour !== undefined) {
      await this.startTour(tour, undefined);
    }
  }

  private async chooseTour(shown: string | undefined): Promise<void> {
    const tours = await loadTours(this.document, window.location.href);
    showToursDialog(
      tours,
      (tour, step) => {
        this.run(this.startTour(tour, step));
      },
      shown,
    );
  }

  private async startTour(tour: TourEntry, step: string | undefined): Promise<void> {
    if (!this.mayDropChanges()) {
      return;
    }
    this.leaveFilesTab();
    await this.tour.start(tour.text, tour.name, step);
    this.editLink = '';
    this.patternHandle = undefined;
    this.measurementsHandle = undefined;
    this.wantedMeasurements = '';
    this.document.fileName = '';
    this.updateState();
    showMessage('');
  }

  private tourChanged(): void {
    // Undefined while the constructor makes the panels that call this
    this.tour?.windowChanged();
  }

  // What the tour asks of the window: what it shows, following Show me, and
  // where the widgets a step points at are
  private tourWindow(): TourWindow {
    const roleBox = (): HTMLElement | undefined => {
      const box = document.getElementById('role') ?? undefined;
      if (isShown(box)) {
        return box;
      }
      return this.side.openTab === 'properties' ? this.toolButtons.get('line') : tabButton('properties');
    };
    const command = (name: string): TourTarget => {
      const button = document.querySelector<HTMLElement>(
        `[data-command="${CSS.escape(name)}"], [data-command="${CSS.escape(TRANSFORM_PREFIX + name)}"]`,
      );
      const caption =
        [...this.tables.selectionCommands, ...this.tables.transforms, ...this.tables.pieceViews].find(
          (each) => each.name === name,
        )?.caption ??
        new Map([
          ['suggestSeams', this.tables.suggestSeams],
          ['convertUnits', this.tables.convertUnits],
          ['newPattern', this.tables.newPattern],
        ]).get(name)?.caption ??
        name;
      if (isShown(button)) {
        return { element: button, way: STRINGS.tourWayCommand(caption) };
      }
      if (this.tables.pieceViews.some((each) => each.name === name)) {
        return { element: this.piecesSelect, way: STRINGS.tourWayMenu(STRINGS.piecesBox, caption) };
      }
      return { element: this.toolsSelect, way: STRINGS.tourWayMenu(STRINGS.toolsBox, caption) };
    };
    const tool = (name: string): TourTarget => {
      const found = this.tables.tools.find((each) => each.name === name);
      return {
        element: this.toolButtons.get(name),
        way: found === undefined ? '' : STRINGS.tourWayTool(found.caption, shortcutText(found.keys)),
      };
    };
    return {
      ui: (): TourUI => ({
        tool: this.tool,
        tab: this.side.openTab,
        selection: this.selected,
        drawAs: this.canvas.drawRole,
      }),
      follow: (ui) => {
        if (ui.tool !== '' && ui.tool !== this.tool) {
          this.useTool(ui.tool);
        }
        if (ui.tab !== '') {
          this.side.open(ui.tab);
        }
        this.canvas.select([...ui.selection]);
        const role = ui.drawAs === '' ? 'outline' : ui.drawAs;
        this.canvas.drawRole = role;
        const box = document.getElementById('role');
        if (box instanceof HTMLSelectElement) {
          box.value = role;
        }
      },
      target: (point, place) => {
        const name = stringField(point, 'tool');
        if (name !== undefined) {
          return tool(name);
        }
        const tab = stringField(point, 'tab');
        if (tab !== undefined) {
          return { element: tabButton(tab), way: '' };
        }
        const commandName = stringField(point, 'command');
        if (commandName !== undefined) {
          return command(commandName);
        }
        const property = stringField(point, 'property');
        if (property !== undefined) {
          return { element: propertyRow(property), way: '' };
        }
        if (point.drawAs !== undefined) {
          return { element: roleBox(), way: '' };
        }
        // An object, at its middle as the engine gives it, as on the desktop
        return { at: place === undefined ? undefined : this.canvas.clientAt(place), way: '' };
      },
      itemTarget: (item) => {
        const chosen = stringField(item, 'choose');
        if (chosen !== undefined) {
          return this.toolButtons.get(chosen);
        }
        const opened = stringField(item, 'open');
        if (opened !== undefined) {
          return tabButton(opened);
        }
        const commandName = stringField(item, 'command');
        if (commandName !== undefined) {
          return command(commandName).element;
        }
        const set = stringField(item, 'set');
        if (set !== undefined) {
          return propertyRow(set);
        }
        return item.drawAs === undefined ? undefined : roleBox();
      },
      reveal: (place) => {
        this.run(this.canvas.showDrawing(place));
      },
      placeOnScreen: (model) => {
        this.canvas.revealPlace(model);
        return this.canvas.clientAt(model);
      },
      drawing: () => this.canvas.drawingBox(),
      guideAddress: (link) => new URL(link, this.about.guide).href,
      undo: async () => this.document.undo(),
      save: () => {
        this.saveHome(false);
      },
      message: showMessage,
      failed: showFailure,
    };
  }

  private useTool(name: string): void {
    this.canvas.setTool(name);
    this.tool = name;
    if (name !== SELECT_TOOL && name !== ZOOM_TOOL) {
      this.leaveFilesTab();
    }
    this.showBoxes();
    this.tourChanged();
    element('canvas', HTMLCanvasElement).classList.toggle('zoom-area', name === ZOOM_TOOL);
    for (const [toolName, button] of this.toolButtons) {
      button.classList.toggle('chosen', toolName === name);
    }
  }

  private updateState(): void {
    const state = this.document.state;
    this.undoButton.disabled = !state.canUndo;
    this.undoButton.title = state.canUndo ? STRINGS.undoStep(state.undo) : STRINGS.undo;
    this.redoButton.disabled = !state.canRedo;
    this.redoButton.title = state.canRedo ? STRINGS.redoStep(state.redo) : STRINGS.redo;
    const name = this.document.fileName === '' ? STRINGS.untitled : this.document.fileName;
    // A file in cloud storage says so, as Ctrl+S then saves it there
    const inCloud = this.cloudHome !== undefined;
    const shown = inCloud ? STRINGS.fileInCloud(name, this.files?.cloud?.name ?? '') : name;
    document.title = `${state.modified ? `${STRINGS.modifiedMark} ` : ''}${shown} — ${STRINGS.appName}`;
    const hint = (text: string, command: string): string =>
      inCloud ? text : STRINGS.withShortcut(text, shortcutText(this.tables.shortcuts.get(command) ?? ''));
    this.saveButton.title = hint(this.files === undefined ? STRINGS.saveHint : STRINGS.saveToFileHint, 'save');
    if (this.saveAsButton !== undefined) {
      this.saveAsButton.title = hint(STRINGS.saveAsHint, 'saveAs');
    }
    this.filesPanel.showFile(this.cloudHome, name, state.modified);
    // For the tests, which drive the page as a user would
    document.body.dataset.undo = state.undo;
    document.body.dataset.modified = String(state.modified);
  }

  // A pattern file, and its measurement file when it is among those chosen
  // or, with File System Access, in a granted folder that holds the pattern
  private async openFiles(chosen: { file: File; handle: StoredFile | undefined }[]): Promise<void> {
    const pattern = chosen.find((each) => each.file.name.toLowerCase().endsWith(PATTERN_EXTENSION));
    if (pattern === undefined) {
      if (chosen[0] !== undefined) {
        showMessage(STRINGS.notAPattern(chosen[0].file.name));
      }
      return;
    }
    await this.openPattern(pattern.file, pattern.handle);
    const wanted = this.wantedMeasurements;
    if (wanted === '') {
      return;
    }
    const measurements = chosen.find((each) => each.file.name === baseName(wanted));
    if (measurements !== undefined) {
      await this.useMeasurements(measurements.file);
      this.measurementsHandle = measurements.handle;
      return;
    }
    if (this.files === undefined || pattern.handle === undefined) {
      showMessage(STRINGS.needsMeasurements(wanted));
      return;
    }
    // Reading a folder the browser has not let the page read since it was
    // granted needs a click on the button offered
    const found = await this.files.findBeside(pattern.handle, wanted, false);
    if (found.file === undefined) {
      this.offerFind(wanted, found.problem);
    } else {
      await this.useMeasurementsFile(this.files, found.file);
    }
  }

  // Opens the pattern, noting the measurement file it names, and the file it
  // came from when the browser gives it
  private async openPattern(pattern: File, handle: StoredFile | undefined): Promise<void> {
    await this.tour.end();
    this.leaveFilesTab();
    const answer = await this.document.call('open', { text: await pattern.text() });
    this.editLink = '';
    this.patternHandle = handle;
    this.measurementsHandle = undefined;
    this.document.fileName = pattern.name;
    this.updateState();
    showMessage(STRINGS.opened(pattern.name, numberField(answer, 'objects') ?? 0));
    this.wantedMeasurements = stringField(answer, 'measurementsFile') ?? '';
    // Names that functions in formulas have taken since the file was saved
    const renamed = stringField(answer, 'message') ?? '';
    if (renamed !== '') {
      window.alert(renamed);
    }
  }

  // The pattern keeps the file it names when this is it; another is recorded
  // by its path from the pattern when that is known, else beside the pattern
  private async useMeasurements(file: File, path?: string): Promise<void> {
    const params: { text: string; file?: string } = { text: await file.text() };
    if (path !== undefined && path !== this.wantedMeasurements) {
      params.file = path;
    } else if (path === undefined && baseName(this.wantedMeasurements) !== file.name) {
      params.file = file.name;
    }
    await this.document.call('use_measurements', params);
    this.wantedMeasurements = '';
    this.editLink = '';
    showMessage(STRINGS.measurementsUsed(file.name));
  }

  // The draft as the canvas shows it, labels and all, as Export Draft SVG
  private async exportDraft(): Promise<void> {
    const name = `${(this.document.fileName || DEFAULT_FILE_NAME).replace(/\.[^.]*$/, '')}.svg`;
    const answer = await this.document.read('editor_export_draft', {
      labels: [...this.canvas.shownLabels],
      noFills: !this.canvas.pieceFills,
      fileName: this.document.fileName,
    });
    downloadText(name, stringField(answer, 'text') ?? '', 'image/svg+xml');
    showMessage(STRINGS.exportedDraft(name));
  }

  // The pattern's file when its home is in cloud storage. One the work in
  // progress kept is none while the host has no cloud storage to give, as
  // offline: it is then saved to this computer.
  private get cloudHome(): CloudFile | undefined {
    return this.files?.cloud !== undefined && isCloudFile(this.patternHandle) ? this.patternHandle : undefined;
  }

  // Ctrl+S and Ctrl+Shift+S: the pattern to its home, the place it was opened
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

  // The toolbar's Save and Save as, always to this computer: to the
  // pattern's file when it is here, else to one the user chooses. Without
  // File System Access it is downloaded, and the browser asks where or puts
  // it in Downloads.
  private saveToComputer(saveAs: boolean): void {
    const name = this.document.fileName === '' ? DEFAULT_FILE_NAME : this.document.fileName;
    if (this.files === undefined) {
      this.run(
        this.document.call('save', { text: true }).then((answer) => {
          downloadText(name, stringField(answer, 'text') ?? '');
          return undefined;
        }),
      );
      return;
    }
    const home = saveAs || isCloudFile(this.patternHandle) ? undefined : this.patternHandle;
    this.runSave(
      this.saveTo(
        async ({ computer }) =>
          home ?? computer.chooseSave(name, 'pattern', this.patternHandle ?? this.measurementsHandle),
      ),
    );
  }

  // Writes the pattern to the file chosen, which becomes its home
  private async saveTo(choose: (files: Storage) => Promise<StoredFile | undefined>): Promise<void> {
    const files = this.files;
    if (files === undefined || this.saving) {
      return;
    }
    this.saving = true;
    const generation = this.document.state.generation;
    const home = this.patternHandle;
    try {
      const handle = await choose(files);
      if (handle === undefined || this.document.state.generation !== generation) {
        return;
      }
      // Leave to write is asked while the click still counts, before the engine is
      if (handle === home && !(await files.mayWrite(handle))) {
        showNotSaved(STRINGS.writeRefused(files.nameOf(handle)));
        return;
      }
      // The set first, so a pattern is not left without it when it cannot be saved
      const kept = await this.keepSetWith(files, handle);
      if (!kept.ok) {
        // One the user stopped, or whose file is no longer the one open, needs no dialog
        if (kept.declined === true || kept.note === '') {
          showMessage(kept.note);
        } else {
          showNotSaved(kept.note);
        }
        return;
      }
      const snapshot = await this.document.read('editor_snapshot');
      const text = stringField(snapshot, 'text');
      const revision = numberField(snapshot, 'revision');
      if (text === undefined || revision === undefined) {
        throw new Error('Missing pattern snapshot');
      }
      if (numberField(snapshot, 'generation') !== generation) {
        return;
      }
      const result = await files.write(handle, text);
      if (!result.written) {
        if (kept.before !== undefined && this.document.state.generation === generation) {
          this.measurementsHandle = kept.before.handle;
          await this.recordSetAt(kept.before.path, stringField(snapshot, 'measurementsFile') ?? '');
        }
        this.showSaveFailed(files, result, files.nameOf(handle));
        return;
      }
      await this.document.call('editor_save_complete', { revision });
      if (this.document.state.generation === generation) {
        this.patternHandle = result.file;
        this.document.fileName = files.nameOf(result.file);
        this.updateState();
        if (this.document.state.modified) {
          void this.autosave.flush();
        }
        this.filesPanel.refresh();
        this.showSaved(files, home, result, kept.note);
      }
    } finally {
      this.saving = false;
    }
  }

  // What a save did: where the pattern now saves to, when that is the other
  // place, and its measurement file when that stayed behind in cloud storage,
  // with a button to copy it, at every save until it is: any message after it
  // takes the button away
  private showSaved(files: Storage, before: StoredFile | undefined, result: WriteDone, note: string): void {
    const home = result.file;
    const name = files.nameOf(home);
    const keys = shortcutText(this.tables.shortcuts.get('save') ?? '');
    const cloudName = files.cloud?.name;
    let saved = savedText(result, name);
    if (cloudName !== undefined && before !== undefined && isCloudFile(before) !== isCloudFile(home)) {
      saved = isCloudFile(home) ? STRINGS.savedInCloud(name, cloudName, keys) : STRINGS.savedOnComputer(name, keys);
    }
    const text = note === '' ? saved : `${saved}. ${note}`;
    const set = this.measurementsHandle;
    if (cloudName === undefined || isCloudFile(home) || !isCloudFile(set)) {
      showMessage(text);
      return;
    }
    this.offerSetCopy(`${text}. ${STRINGS.cloudSetLeft(set.name, cloudName)}`, files, home, set);
  }

  private offerSetCopy(text: string, files: Storage, pattern: StoredFile, set: CloudFile): void {
    showActions(text, [
      [
        STRINGS.saveSetCopy,
        () => {
          this.run(
            this.copySetToComputer(files, pattern, set).catch((error: unknown) => {
              showFailure(error);
              if (this.patternHandle === pattern && this.measurementsHandle === set) {
                this.offerSetCopy(status.textContent, files, pattern, set);
              }
            }),
          );
        },
      ],
    ]);
  }

  // The pattern's measurement file copied from cloud storage to this
  // computer, where the user chooses, starting beside the pattern, which uses
  // the copy from then on
  private async copySetToComputer(files: Storage, pattern: StoredFile, set: CloudFile): Promise<void> {
    const generation = this.document.state.generation;
    const isCurrent = (): boolean =>
      this.document.state.generation === generation &&
      this.measurementsHandle === set &&
      this.patternHandle === pattern;
    const target = await files.computer.chooseSave(set.name, 'measurements', pattern);
    if (target === undefined || !isCurrent()) {
      return;
    }
    const snapshot = await this.document.read('editor_snapshot');
    const result = await files.write(target, stringField(snapshot, 'measurementsText') ?? '');
    if (!isCurrent()) {
      return;
    }
    if (!result.written) {
      this.offerSetCopy(writeFailed(result, files.nameOf(target)), files, pattern, set);
      return;
    }
    const recorded = stringField(snapshot, 'measurementsFile') ?? '';
    await this.recordSetAt((await files.pathBetween(pattern, result.file)) ?? files.nameOf(result.file), recorded);
    this.measurementsHandle = result.file;
    this.updateState();
    showMessage(STRINGS.saved(files.nameOf(result.file)));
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

  // The pattern as it now is in the storage; the changes here are dropped only when the user agrees
  private async openCurrent(files: Storage, current: StoredFile): Promise<void> {
    if (this.mayDropChanges()) {
      await this.openFiles([{ file: await files.read(current), handle: current }]);
    }
  }

  // Open, Save, Save as and Measurements work from anywhere, a field being
  // typed in committing first as it loses the focus
  private fileKeyDown(event: KeyboardEvent): boolean {
    const command = ['open', 'save', 'saveAs', 'openMeasurements'].find((name) => {
      const shortcut = parseShortcut(this.tables.shortcuts.get(name) ?? '');
      return shortcut !== undefined && matchesShortcut(event, shortcut);
    });
    if (command === undefined) {
      return false;
    }
    if (document.activeElement instanceof HTMLElement) {
      document.activeElement.blur();
    }
    switch (command) {
      case 'open':
        this.open();
        break;
      case 'openMeasurements':
        this.openMeasurements();
        break;
      default:
        this.saveHome(command === 'saveAs');
    }
    return true;
  }

  // Edit > Select Next and Previous: the field being typed in commits first,
  // and a refusal keeps the object; the cursor goes to the same field of the next
  private async stepSelection(backwards: boolean): Promise<void> {
    const row = await this.properties.commitFocused();
    if (row === undefined || !(await this.canvas.stepSelection(this.objects.listing, backwards))) {
      return;
    }
    if (!this.side.isFolded) {
      this.side.open('properties');
    }
    if (row !== '') {
      await this.properties.focusRow(row);
    }
  }

  // Shows or hides the rulers, as the desktop's View > Rulers; the button is chosen while they show
  private toggleRulers(): void {
    this.rulers.shown = !this.rulers.shown;
    this.rulersButton.classList.toggle('chosen', this.rulers.shown);
  }

  private isShowLabelsKey(event: KeyboardEvent): boolean {
    const shortcut = parseShortcut(this.tables.shortcuts.get('showLabels') ?? '');
    return shortcut !== undefined && matchesShortcut(event, shortcut);
  }

  // Whether the key press is the command's shortcut, as the engine's tables give it
  private matches(event: KeyboardEvent, command: string): boolean {
    const shortcut = parseShortcut(this.tables.shortcuts.get(command) ?? '');
    return shortcut !== undefined && matchesShortcut(event, shortcut);
  }

  private keyDown(event: KeyboardEvent): void {
    // A modal dialog takes the keys it wants itself, and the window none
    if (document.querySelector('dialog[open]') !== null) {
      return;
    }
    if (this.fileKeyDown(event)) {
      event.preventDefault();
      return;
    }
    const step = ['selectNext', 'selectPrevious'].find((name) => this.matches(event, name));
    const inProperties = event.target instanceof Node && this.properties.element.contains(event.target);
    // A browser tab keeps Ctrl+Tab for itself; an installed app's window may pass it on
    if (step !== undefined && (inProperties || !isTextField(event.target))) {
      this.run(this.stepSelection(step === 'selectPrevious'));
      event.preventDefault();
      return;
    }
    if (isTextField(event.target)) {
      return;
    }
    const matches = (command: string): boolean => this.matches(event, command);
    // The side panel's tabs and lists keep the arrows for themselves
    const inSide = event.target instanceof Node && this.side.element.contains(event.target);
    const nudge = inSide ? undefined : nudgeOf(event);
    let handled = true;
    if (this.canvas.toolKeyDown(event)) {
      // The tool took it, as Tab and Enter for the Seam tool
    } else if (this.isShowLabelsKey(event)) {
      this.canvas.holdLabels(true);
    } else if (event.key === 'Escape') {
      this.canvas.cancel();
    } else if (
      (event.key === 'Delete' || event.key === 'Backspace') &&
      !event.shiftKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      !event.altKey
    ) {
      // Plain only: Shift+Delete is Cut on the desktop
      this.run(this.canvas.deleteSelection());
    } else if (nudge !== undefined) {
      this.run(this.canvas.nudge(nudge.x, nudge.y));
    } else if (matches('undo')) {
      this.run(this.document.undo());
    } else if (matches('redo')) {
      this.run(this.document.redo());
    } else if (matches('fit')) {
      this.canvas.fitAll();
    } else if (matches('zoomIn')) {
      this.canvas.zoomIn();
    } else if (matches('zoomOut')) {
      this.canvas.zoomOut();
    } else if (matches('trueSize')) {
      this.canvas.zoomTrueSize();
    } else if (matches('copy') || matches('cut')) {
      this.run(this.copy(matches('cut')));
    } else if (matches('rulers')) {
      this.toggleRulers();
    } else {
      const tool = this.tables.tools.find((each) => {
        const shortcut = parseShortcut(each.keys);
        return this.canvas.hasTool(each.name) && shortcut !== undefined && matchesShortcut(event, shortcut);
      });
      if (tool === undefined) {
        handled = false;
      } else {
        this.useTool(tool.name);
      }
    }
    if (handled) {
      event.preventDefault();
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
  const about = parseAbout(await engine.call('editor_about'));
  const tables = await engine.call('editor_tables');
  readTextLimits(tables);
  const preferences = await loadPreferences(engine);
  const app = new DesignApp(engine, parseTables(tables), about, await createStorage(), preferences);
  await app.start();
  toolbar.append(
    helpBox(
      about,
      {
        title: STRINGS.appName,
        summary: STRINGS.designSummary,
        logo: 'opensloper-design.svg',
        section: 'design/',
      },
      [
        {
          caption: STRINGS.tours,
          hint: STRINGS.toursHint,
          action: () => {
            app.showTours();
          },
        },
      ],
    ),
  );
  app.offerTours();
  document.body.dataset.ready = 'true';
}

main().catch(showFailure);
