// The web Drape viewer (issue #451): shows a drape's result and its fit maps
// from a fit view file (NAME.fitview.json), which the drape app exports, with
// no editing. A file is opened with Open… or dropped on the page; the engine
// checks it with validate, as opensloper-cli validate does, and the page then
// reads it itself (fitView.ts). The pieces list at the side gives each
// copy's colour and its summary, as the drape app's Fit tab does; clicking
// one highlights it. The 3D view (drapeView.ts) draws the copies and the body,
// coloured by stretch, by ease or by material, with a legend. The chosen
// piece's flat map, its mesh as drafted, shows under the list (flatMap.ts).
// The Files tab opens the user guide's fit view and, where the host offers
// cloud storage (storage.json), those kept there, as ?open=PATH does (issues
// #467 and #504). Open… is this computer: the browser's file chooser, as the
// viewer only reads. Once loaded, it works offline, as the other web apps do.
// Nothing leaves the machine: the file is read in the browser.
import { Engine } from '../engine/engine.ts';
import { stringsField } from '../engine/replies.ts';
import { baseName } from '../ui/download.ts';
import { fetchExampleFile } from '../ui/examples.ts';
import { helpBox, parseAbout } from '../ui/help.ts';
import type { CloudChoice } from '../ui/cloudBrowser.ts';
import { FIT_VIEW_EXTENSION } from '../ui/fileAccess.ts';
import { FilesPanel } from '../ui/filesPanel.ts';
import { SideTabs } from '../ui/sideTabs.ts';
import { keepOffline } from '../ui/offline.ts';
import { pathFromAddress, readAddressed } from '../ui/openFromAddress.ts';
import { createStorage, isCloudFile, type Storage, type StoredFile } from '../ui/storage.ts';
import { loadStrings, STRINGS } from '../ui/strings.ts';
import { DRAPE_VIEWS, type DrapeView, ZOOM_STEP } from '../editor/drapeCamera.ts';
import {
  EASE_LEGEND_MIDDLE,
  STRETCH_LEGEND_MIDDLE,
  easeLegendColour,
  stretchLegendColour,
  type FitColour,
} from '../editor/fitColours.ts';
import { DrapeView3D } from './drapeView.ts';
import { DRAPE_EXAMPLES } from './examples.ts';
import { FlatMapView } from './flatMap.ts';
import { buildFitScene, COLOUR_BYTES, type ColourBy, fitSceneColours, type FitScene, hasEase } from './fitScene.ts';
import { type FitView, parseFitView } from './fitView.ts';

const FIT_VIEW_FORMAT = 'fit-view';
// The most a fit view may be, as FIT_VIEW_MAX_BYTES in Sloper.Core.FitView;
// the engine refuses a larger one too, but the page would read it first
const FIT_VIEW_MAX_MB = 256;
const BYTES_PER_MB = 1024 * 1024;
// A fit view is JSON; its name normally ends .fitview.json
const JSON_EXTENSION = '.json';
// Colours along a legend's bar
const LEGEND_STOPS = 12;
const PERCENT = 100;
const BYTE = 255;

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
const empty = element('empty', HTMLElement);
const sideElement = element('side', HTMLElement);
const piecesTab = element('pieces-tab', HTMLElement);
const pieces = element('pieces', HTMLUListElement);
const canvas = element('canvas', HTMLCanvasElement);
const flat = element('flat', HTMLElement);
const flatTitle = element('flat-title', HTMLElement);
const flatCanvas = element('flat-canvas', HTMLCanvasElement);
const legend = element('legend', HTMLElement);
const legendTitle = element('legend-title', HTMLElement);
const legendBar = element('legend-bar', HTMLElement);
const legendLabels = element('legend-labels', HTMLElement);

function showMessage(text: string): void {
  message.textContent = text;
}

// A message with buttons after it, as the other apps' status bars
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
  // Its name while a narrow screen hides the caption
  button.setAttribute('aria-label', caption);
  button.addEventListener('click', action);
  return button;
}

function textButton(caption: string, hint: string, action: () => void): HTMLButtonElement {
  const button = document.createElement('button');
  button.type = 'button';
  button.title = hint;
  button.textContent = caption;
  button.addEventListener('click', action);
  return button;
}

function group(...items: HTMLElement[]): HTMLElement {
  const result = document.createElement('div');
  result.className = 'group';
  result.append(...items);
  return result;
}

function cssColour(colour: FitColour): string {
  return `rgb(${colour.map((part) => String(Math.round(part * BYTE))).join(' ')})`;
}

function legendLabel(text: string): HTMLSpanElement {
  const label = document.createElement('span');
  label.textContent = text;
  return label;
}

// The legend's bar from Colour along it, and its labels at each end and at
// Middle of the way along
function showLegend(
  title: string,
  colour: (share: number) => FitColour,
  middle: number,
  labels: [string, string, string],
): void {
  legendTitle.textContent = title;
  const stops = Array.from({ length: LEGEND_STOPS }, (_, index) => {
    const share = index / (LEGEND_STOPS - 1);
    return `${cssColour(colour(share))} ${String(share * PERCENT)}%`;
  });
  legendBar.style.background = `linear-gradient(to right, ${stops.join(', ')})`;
  const [low, centre, high] = [legendLabel(labels[0]), legendLabel(labels[1]), legendLabel(labels[2])];
  low.style.left = '0';
  centre.style.left = `${String(middle * PERCENT)}%`;
  centre.style.transform = 'translateX(-50%)';
  high.style.right = '0';
  legendLabels.replaceChildren(low, centre, high);
}

// What the pieces' colours may show, in the Colour by box
const COLOUR_CHOICES: [ColourBy, () => string][] = [
  ['stretch', () => STRINGS.drapeViewStretch],
  ['ease', () => STRINGS.drapeViewEase],
  ['plain', () => STRINGS.drapeViewMaterial],
];

const VIEW_CAPTIONS: Record<DrapeView, () => string> = {
  front: () => STRINGS.drapeViewFront,
  back: () => STRINGS.drapeViewBack,
  left: () => STRINGS.drapeViewLeft,
  right: () => STRINGS.drapeViewRight,
  top: () => STRINGS.drapeViewTop,
  threeQuarter: () => STRINGS.drapeViewThreeQuarter,
};

class DrapeViewer {
  private readonly engine: Engine;
  private readonly files: Storage | undefined;
  private readonly side: SideTabs;
  private readonly filesPanel: FilesPanel;
  // The Files tab the viewer opened with gives way to Pieces once a fit view opens
  private filesTabWaits = true;
  private view: FitView | undefined;
  private scene: FitScene | undefined;
  // Undefined when the browser cannot draw in WebGL
  private view3D: DrapeView3D | undefined;
  private flatMap: FlatMapView | undefined;
  private colourBy: ColourBy = 'stretch';
  private bodyShown = true;
  private readonly controls: (HTMLButtonElement | HTMLSelectElement)[] = [];
  private readonly colourSelect = document.createElement('select');
  private readonly easeOption = document.createElement('option');
  private bodyButton: HTMLButtonElement | undefined;
  // The copy highlighted, by its place in the list; -1 for none
  private chosen = -1;
  // A file is being read and checked
  private busy = false;

  constructor(engine: Engine, files: Storage | undefined) {
    this.engine = engine;
    this.files = files;
    this.side = new SideTabs(sideElement, false);
    this.filesPanel = new FilesPanel(
      {
        cloud: files?.cloud,
        extensions: [FIT_VIEW_EXTENSION],
        examples: DRAPE_EXAMPLES().map(({ path, caption }) => [path, caption]),
        examplesHint: STRINGS.drapeViewExamplesHint,
      },
      {
        open: (choice) => {
          this.openChosen(choice).catch(showFailure);
        },
        example: (path) => {
          this.openExample(path).catch(showFailure);
        },
        saving: undefined,
      },
    );
    // First, so a viewer started with nothing to open shows the example
    this.side.addSection('files', STRINGS.tabFiles, 'folders', this.filesPanel);
    this.side.addSection('pieces', STRINGS.tabPieces, 'puzzle', { element: piecesTab, setShown: () => undefined });
    this.side.opened = () => {
      this.filesTabWaits = false;
    };
  }

  start(): void {
    toolbar.append(
      iconButton('folder-open', STRINGS.open, STRINGS.drapeViewOpenHint, () => {
        openInput.click();
      }),
    );
    try {
      this.view3D = DrapeView3D.create(canvas);
      this.flatMap = FlatMapView.create(flatCanvas);
    } catch (error: unknown) {
      console.error(error);
    }
    canvas.title = STRINGS.drapeViewGestures;
    this.addViewControls();
    openInput.addEventListener('change', () => {
      const file = openInput.files?.[0];
      // The same file again is a change too
      openInput.value = '';
      if (file !== undefined) {
        void this.open(file);
      }
    });
    // A file dropped anywhere on the page opens, as Open… does
    let depth = 0;
    document.addEventListener('dragenter', (event) => {
      if (event.dataTransfer?.types.includes('Files') === true) {
        depth += 1;
        document.body.classList.add('dropping');
      }
    });
    document.addEventListener('dragleave', () => {
      depth = Math.max(0, depth - 1);
      if (depth === 0) {
        document.body.classList.remove('dropping');
      }
    });
    document.addEventListener('dragover', (event) => {
      event.preventDefault();
    });
    document.addEventListener('drop', (event) => {
      event.preventDefault();
      depth = 0;
      document.body.classList.remove('dropping');
      const file = event.dataTransfer?.files[0];
      if (file !== undefined) {
        void this.open(file);
      }
    });
    empty.textContent = STRINGS.drapeViewEmpty;
    this.showView();
  }

  // From here on the Files tab asks the storage server, when it shows
  startFiles(addressed: boolean): void {
    if (addressed) {
      this.leaveFilesTab();
    }
    this.filesPanel.start();
  }

  // The Files tab the viewer opened with gives way to Pieces; one the user
  // opened stays, and a folded panel stays folded
  private leaveFilesTab(): void {
    if (this.filesTabWaits) {
      this.filesTabWaits = false;
      this.side.turnTo('pieces');
    }
  }

  // The Files tab's Open: a fit view in cloud storage
  private async openChosen(choice: CloudChoice): Promise<void> {
    const handle = await this.files?.latest(choice);
    if (this.files !== undefined && handle !== undefined) {
      await this.open(await this.files.read(handle), handle);
    }
  }

  // The fit view in cloud storage that the address names (?open=PATH)
  async openAddressed(path: string): Promise<void> {
    const got = await readAddressed(this.files, path, () => {
      this.openAddressed(path).catch(showFailure);
    });
    if ('file' in got) {
      await this.open(got.file, got.handle);
    } else {
      showActions(got.problem, got.action === undefined ? [] : [got.action]);
    }
  }

  // Reads File, from Handle where a storage gave it, has the engine check it,
  // and shows it; a file that is not a fit view leaves the one open as it was
  async open(file: File, handle?: StoredFile): Promise<void> {
    if (this.busy) {
      return;
    }
    if (!file.name.toLowerCase().endsWith(JSON_EXTENSION)) {
      showMessage(STRINGS.drapeViewNotAView(file.name));
      return;
    }
    if (file.size > FIT_VIEW_MAX_MB * BYTES_PER_MB) {
      showMessage(STRINGS.drapeViewTooLarge(file.name, FIT_VIEW_MAX_MB));
      return;
    }
    this.busy = true;
    document.body.dataset.opening = 'true';
    try {
      const text = await file.text();
      const answer = await this.engine.call('validate', { text, format: FIT_VIEW_FORMAT });
      if (answer.valid !== true) {
        const problems = stringsField(answer, 'problems') ?? [];
        showMessage(STRINGS.drapeViewOpenFailed(file.name, problems.join('; ')));
        return;
      }
      this.view = parseFitView(text);
      this.chosen = -1;
      this.scene = buildFitScene(this.view);
      if (!hasEase(this.view) && this.colourBy === 'ease') {
        this.colourBy = 'stretch';
      }
      this.showView();
      this.view3D?.show(this.scene, fitSceneColours(this.view, this.scene, this.colourBy, this.chosen));
      this.leaveFilesTab();
      const home = isCloudFile(handle) ? handle : undefined;
      const cloudName = this.files?.cloud?.name ?? '';
      const name = home === undefined ? file.name : STRINGS.fileInCloud(file.name, cloudName);
      document.title = `${name} — ${STRINGS.drapeViewApp}`;
      this.filesPanel.showFile(home, file.name, false);
      showMessage(STRINGS.drapeViewOpened(file.name, this.view.copies.length, this.view.frame));
    } catch (error: unknown) {
      showMessage(STRINGS.drapeViewOpenFailed(file.name, error instanceof Error ? error.message : String(error)));
      console.error(error);
    } finally {
      this.busy = false;
      delete document.body.dataset.opening;
    }
  }

  // The user guide's fit view, fetched from the site as the other apps' examples
  private async openExample(path: string): Promise<void> {
    const file = await fetchExampleFile(new URL(`examples/${path}`, window.location.href));
    if (file === undefined) {
      showMessage(STRINGS.exampleMissing(baseName(path)));
      return;
    }
    await this.open(file);
  }

  // The toolbar's camera, colour and body controls, off until a view opens
  private addViewControls(): void {
    const camera = group(
      iconButton('zoom-scan', STRINGS.fitBody, STRINGS.fitBodyHint, () => {
        this.view3D?.fitAll();
      }),
      iconButton('zoom-in', STRINGS.zoomIn, STRINGS.zoomInHint, () => {
        this.view3D?.zoomBy(ZOOM_STEP);
      }),
      iconButton('zoom-out', STRINGS.zoomOut, STRINGS.zoomOutHint, () => {
        this.view3D?.zoomBy(1 / ZOOM_STEP);
      }),
    );
    const turns = group(
      ...DRAPE_VIEWS.map((view) => {
        const button = textButton(VIEW_CAPTIONS[view](), STRINGS.drapeViewTurnHint, () => {
          this.view3D?.showView(view);
          document.body.dataset.view = view;
        });
        button.dataset.view = view;
        return button;
      }),
    );
    for (const [value, caption] of COLOUR_CHOICES) {
      const option = value === 'ease' ? this.easeOption : document.createElement('option');
      option.value = value;
      option.textContent = caption();
      this.colourSelect.append(option);
    }
    this.colourSelect.id = 'colour-by';
    this.colourSelect.title = STRINGS.drapeViewColourByHint;
    this.colourSelect.addEventListener('change', () => {
      this.colourBy = COLOUR_CHOICES.find(([value]) => value === this.colourSelect.value)?.[0] ?? 'stretch';
      this.showColours();
    });
    const label = document.createElement('label');
    label.append(STRINGS.drapeViewColourBy, this.colourSelect);
    this.bodyButton = iconButton('eye', STRINGS.drapeViewBody, STRINGS.drapeViewBodyHint, () => {
      this.bodyShown = !this.bodyShown;
      this.view3D?.showBody(this.bodyShown);
      this.showBodyButton();
    });
    this.bodyButton.id = 'body';
    toolbar.append(camera, turns, group(label, this.bodyButton));
    this.controls.push(
      ...camera.querySelectorAll('button'),
      ...turns.querySelectorAll('button'),
      this.colourSelect,
      this.bodyButton,
    );
  }

  private showBodyButton(): void {
    if (this.bodyButton === undefined) {
      return;
    }
    this.bodyButton.setAttribute('aria-pressed', String(this.bodyShown));
    this.bodyButton.hidden = this.view?.body === undefined;
    document.body.dataset.body = String(this.bodyShown && this.view?.body !== undefined);
  }

  // The copies' colours in the view, with the legend for them
  private showColours(): void {
    const view = this.view;
    const scene = this.scene;
    const copy = view?.copies[this.chosen];
    if (view !== undefined && scene !== undefined) {
      const colours = fitSceneColours(view, scene, this.colourBy, this.chosen);
      this.view3D?.colour(colours);
      // The chosen copy's corners, which are not dimmed
      const start = scene.copyStarts[this.chosen];
      if (copy !== undefined && start !== undefined) {
        this.flatMap?.show(
          copy,
          colours.subarray(start * COLOUR_BYTES, (start + copy.triangles.length) * COLOUR_BYTES),
        );
      }
    }
    flat.hidden = copy === undefined || this.flatMap === undefined;
    flatTitle.textContent = copy === undefined ? '' : STRINGS.drapeViewFlatMap(copy.name);
    legend.hidden = view === undefined || this.view3D === undefined || this.colourBy === 'plain';
    if (this.colourBy === 'stretch') {
      showLegend(STRINGS.fitStretchTitle, stretchLegendColour, STRETCH_LEGEND_MIDDLE, [
        STRINGS.fitStretchLow,
        STRINGS.fitStretchMiddle,
        STRINGS.fitStretchHigh,
      ]);
    } else if (this.colourBy === 'ease') {
      showLegend(STRINGS.fitEaseTitle, easeLegendColour, EASE_LEGEND_MIDDLE, [
        STRINGS.fitEaseLow,
        STRINGS.fitEaseMiddle,
        STRINGS.fitEaseHigh,
      ]);
    }
    this.colourSelect.value = this.colourBy;
    document.body.dataset.colourBy = this.colourBy;
  }

  // The pieces list, the view and its controls, and the line saying what to
  // open until a fit view is
  private showView(): void {
    const view = this.view;
    empty.hidden = view !== undefined && this.view3D !== undefined;
    if (view !== undefined && this.view3D === undefined) {
      empty.textContent = STRINGS.drapeViewNoWebGL;
    }
    canvas.hidden = view === undefined || this.view3D === undefined;
    for (const control of this.controls) {
      control.disabled = view === undefined || this.view3D === undefined;
    }
    this.easeOption.disabled = view === undefined || !hasEase(view);
    this.showBodyButton();
    pieces.replaceChildren(
      ...(view?.copies ?? []).map((copy, index) => {
        const button = document.createElement('button');
        button.type = 'button';
        button.title = STRINGS.drapeViewPieceHint;
        const swatch = document.createElement('span');
        swatch.className = 'swatch';
        swatch.style.background = copy.color;
        const name = document.createElement('span');
        name.className = 'piece-name';
        name.textContent = copy.name;
        button.append(swatch, name);
        for (const line of copy.summary) {
          const summary = document.createElement('span');
          summary.className = 'piece-summary';
          summary.textContent = line;
          button.append(summary);
        }
        button.addEventListener('click', () => {
          this.choose(index);
        });
        const item = document.createElement('li');
        item.append(button);
        return item;
      }),
    );
    this.showChosen();
    document.body.dataset.pieces = String(view?.copies.length ?? 0);
  }

  // Highlights the copy at Index, or none when it is already
  private choose(index: number): void {
    this.chosen = this.chosen === index ? -1 : index;
    this.showChosen();
  }

  private showChosen(): void {
    [...pieces.querySelectorAll('button')].forEach((button, index) => {
      button.setAttribute('aria-pressed', String(index === this.chosen));
    });
    document.body.dataset.chosen = String(this.chosen);
    this.showColours();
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
  document.title = STRINGS.drapeViewApp;
  const viewer = new DrapeViewer(engine, await createStorage());
  viewer.start();
  toolbar.append(
    helpBox(parseAbout(await engine.call('editor_about')), {
      title: STRINGS.drapeViewApp,
      summary: STRINGS.drapeViewSummary,
      logo: 'opensloper-drape.svg',
      section: 'drape/viewer/',
    }),
  );
  // Offline use is a convenience: the viewer runs without it. It keeps no
  // work, so there is nothing to save before an update.
  keepOffline(toolbar, async () => undefined, showFailure).catch((error: unknown) => {
    console.warn('not kept for offline use', error);
  });
  showMessage('');
  document.body.dataset.ready = 'true';
  const path = pathFromAddress();
  viewer.startFiles(path !== undefined);
  if (path !== undefined) {
    // Undefined without cloud storage, which readAddressed says
    await viewer.openAddressed(path);
  }
}

main().catch(showFailure);
