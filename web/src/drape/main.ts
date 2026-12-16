// The web Drape viewer (issue #451): shows a drape's result and its fit maps
// from a fit view file (NAME.fitview.json), which the drape app exports, with
// no editing. A file is opened with Open… or dropped on the page; the engine
// checks it with validate, as opensloper-cli validate does, and the page then
// reads it itself (fitView.ts). The pieces list at the side gives each
// copy's colour and its summary, as the drape app's Fit tab does; clicking
// one highlights it.
// Nothing leaves the machine: the file is read in the browser.
import { Engine } from '../engine/engine.ts';
import { stringsField } from '../engine/replies.ts';
import { helpBox, parseAbout } from '../ui/help.ts';
import { loadStrings, STRINGS } from '../ui/strings.ts';
import { type FitView, parseFitView } from './fitView.ts';

const FIT_VIEW_FORMAT = 'fit-view';
// The most a fit view may be, as FIT_VIEW_MAX_BYTES in Sloper.Core.FitView;
// the engine refuses a larger one too, but the page would read it first
const FIT_VIEW_MAX_MB = 256;
const BYTES_PER_MB = 1024 * 1024;
// A fit view is JSON; its name normally ends .fitview.json
const JSON_EXTENSION = '.json';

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
const piecesTitle = element('pieces-title', HTMLElement);
const pieces = element('pieces', HTMLUListElement);

function showMessage(text: string): void {
  message.textContent = text;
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

class DrapeViewer {
  private readonly engine: Engine;
  private view: FitView | undefined;
  // The copy highlighted, by its place in the list; -1 for none
  private chosen = -1;
  // A file is being read and checked
  private busy = false;

  constructor(engine: Engine) {
    this.engine = engine;
  }

  start(): void {
    toolbar.append(
      iconButton('folder-open', STRINGS.open, STRINGS.drapeViewOpenHint, () => {
        openInput.click();
      }),
    );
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
    piecesTitle.textContent = STRINGS.drapeViewPieces;
    this.showView();
  }

  // Reads File, has the engine check it, and shows it; a file that is not a
  // fit view leaves the one open as it was
  async open(file: File): Promise<void> {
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
      this.showView();
      document.title = `${file.name} — ${STRINGS.drapeViewApp}`;
      showMessage(STRINGS.drapeViewOpened(file.name, this.view.copies.length, this.view.frame));
    } catch (error: unknown) {
      showMessage(STRINGS.drapeViewOpenFailed(file.name, error instanceof Error ? error.message : String(error)));
      console.error(error);
    } finally {
      this.busy = false;
      delete document.body.dataset.opening;
    }
  }

  // The pieces list, and the line saying what to open until a fit view is
  private showView(): void {
    const view = this.view;
    empty.hidden = view !== undefined;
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
  new DrapeViewer(engine).start();
  toolbar.append(
    helpBox(parseAbout(await engine.call('editor_about')), {
      title: STRINGS.drapeViewApp,
      summary: STRINGS.drapeViewSummary,
      logo: 'opensloper-drape.svg',
      section: 'drape/',
    }),
  );
  showMessage('');
  document.body.dataset.ready = 'true';
}

main().catch(showFailure);
