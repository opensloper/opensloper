// A guided tour on the web (issue #292), as Sloper.UI.TourBubble on the
// desktop: the bubble that says what to do and points at the tool, tab or
// row to use, its buttons, and the chip it folds into when paused. The
// engine runs the tour (editor_tour_*); this shows it, tells the engine what
// the window shows on every change, and shows Show me item by item, moving a
// pointer to each place before the engine does the item. Text is set with
// textContent only: a tour's text is never HTML.
import type { PatternDocument } from '../document/patternDocument.ts';
import { EngineError } from '../engine/engine.ts';
import { booleanField, isRecord, numberField, stringField, type JsonRecord } from '../engine/replies.ts';
import { LatestOnly } from './latestOnly.ts';
import { STRINGS } from './strings.ts';
import { closeTourHint, parseStepLines, saveTourProgress, showStepChooser, type TourStepLine } from './toursDialog.ts';

// A tutorial's page under the guide's address, from its path under docs/
// (tutorials/tote-bag.md), as the site builds its pages: a folder each
export function guidePage(path: string): string {
  const page = path.replace(/\.md$/, '');
  if (page === 'index') {
    return '';
  }
  return `${page.replace(/\/index$/, '')}/`;
}

// What the window shows, which the engine cannot see
export interface TourUI {
  tool: string;
  tab: string;
  selection: readonly string[];
  // The role in the Draw as box, as the engine names roles
  drawAs: string;
}

// The step, as every editor_tour_ method but list and end answers
export interface TourStep {
  title: string;
  tutorial: string;
  index: number;
  count: number;
  id: string;
  say: string;
  point: JsonRecord | undefined;
  showMe: boolean;
  last: boolean;
  status: 'waiting' | 'done' | 'differs';
  message: string;
  // A step with no wait goes on with Next alone
  waits: boolean;
}

export function parseTourStep(answer: JsonRecord): TourStep {
  const point = answer.point;
  const status = stringField(answer, 'status');
  return {
    title: stringField(answer, 'title') ?? '',
    tutorial: stringField(answer, 'tutorial') ?? '',
    index: numberField(answer, 'index') ?? 0,
    count: numberField(answer, 'count') ?? 0,
    id: stringField(answer, 'id') ?? '',
    say: stringField(answer, 'say') ?? '',
    point: isRecord(point) ? point : undefined,
    showMe: booleanField(answer, 'showMe') ?? false,
    last: booleanField(answer, 'last') ?? false,
    status: status === 'done' || status === 'differs' ? status : 'waiting',
    message: stringField(answer, 'message') ?? '',
    waits: isRecord(answer.wait),
  };
}

// The window after a Show me item, as editor_tour_act gives it
export function parseTourUI(answer: unknown): TourUI | undefined {
  if (!isRecord(answer)) {
    return undefined;
  }
  const selection = Array.isArray(answer.selection) ? answer.selection : [];
  return {
    tool: stringField(answer, 'tool') ?? '',
    tab: stringField(answer, 'tab') ?? '',
    selection: selection.map(String),
    drawAs: stringField(answer, 'drawAs') ?? '',
  };
}

// What a bubble points at: a widget, a place on the screen, or nothing (the
// canvas's corner), with the way to it in words for a tool or command
export interface TourTarget {
  element?: HTMLElement | undefined;
  at?: { x: number; y: number } | undefined;
  way: string;
}

// What the tour asks of the app's window
export interface TourWindow {
  ui(): TourUI;
  // Follows the window state Show me leaves
  follow(ui: TourUI): void;
  // What a step's point names, as shown now
  target(point: JsonRecord): TourTarget;
  // Brings what the point names into view, once as its step begins
  reveal(point: JsonRecord): void;
  // The widget a Show me item uses, lit up while it is done
  itemTarget(item: JsonRecord): HTMLElement | undefined;
  // A place in the pattern, in mm, on the screen, brought into view first
  placeOnScreen(model: { x: number; y: number }): { x: number; y: number } | undefined;
  // The canvas's box on the screen, for a bubble that points at nothing and the chip
  canvasBox(): DOMRect;
  tutorialAddress(path: string): string;
  undo(): Promise<void>;
  save(): void;
  message(text: string): void;
  failed(error: unknown): void;
}

// The gap between a bubble and what it points at, and the arrow's size, in px
const GAP_PX = 14;
const MARGIN_PX = 8;
// How long Show me's pointer takes to move, and rests before the item is done
const POINTER_MOVE_MS = 450;
const POINTER_REST_MS = 250;

function make<K extends keyof HTMLElementTagNameMap>(tag: K, className = ''): HTMLElementTagNameMap[K] {
  const made = document.createElement(tag);
  made.className = className;
  return made;
}

function button(caption: string, hint: string, action: () => void): HTMLButtonElement {
  const made = make('button');
  made.type = 'button';
  made.textContent = caption;
  made.title = hint;
  made.addEventListener('click', action);
  return made;
}

async function wait(ms: number): Promise<void> {
  await new Promise((resolve) => setTimeout(resolve, ms));
}

// Whether Element is shown: in the page, not inside anything hidden, and with a size
export function isShown(element: HTMLElement | null | undefined): element is HTMLElement {
  if (element === null || element === undefined || !element.isConnected || element.closest('[hidden]') !== null) {
    return false;
  }
  const box = element.getBoundingClientRect();
  return box.width > 0 && box.height > 0;
}

// Where the bubble goes beside Target, Size being its own: to the right,
// else left, below or above, kept on the screen. Side is the bubble's side
// that faces the target, for the arrow.
export function placeBubble(
  target: { left: number; top: number; right: number; bottom: number },
  size: { width: number; height: number },
  screen: { width: number; height: number },
): { left: number; top: number; side: 'left' | 'right' | 'top' | 'bottom' } {
  const clampX = (x: number): number => Math.max(MARGIN_PX, Math.min(x, screen.width - size.width - MARGIN_PX));
  const clampY = (y: number): number => Math.max(MARGIN_PX, Math.min(y, screen.height - size.height - MARGIN_PX));
  const middleY = (target.top + target.bottom) / 2;
  const middleX = (target.left + target.right) / 2;
  if (target.right + GAP_PX + size.width + MARGIN_PX <= screen.width) {
    return { left: clampX(target.right + GAP_PX), top: clampY(middleY - size.height / 2), side: 'left' };
  }
  if (target.left - GAP_PX - size.width >= MARGIN_PX) {
    return { left: clampX(target.left - GAP_PX - size.width), top: clampY(middleY - size.height / 2), side: 'right' };
  }
  if (target.bottom + GAP_PX + size.height + MARGIN_PX <= screen.height) {
    return { left: clampX(middleX - size.width / 2), top: target.bottom + GAP_PX, side: 'top' };
  }
  return { left: clampX(middleX - size.width / 2), top: clampY(target.top - GAP_PX - size.height), side: 'bottom' };
}

// The tour as it runs: the engine's tour, the bubble and the chip
export class TourController {
  private readonly document: PatternDocument;
  private readonly window: TourWindow;
  private readonly bubble: HTMLElement;
  private readonly heading: HTMLElement;
  private readonly text: HTMLElement;
  private readonly way: HTMLElement;
  private readonly status: HTMLElement;
  private readonly statusButtons: HTMLElement;
  private readonly arrow: HTMLElement;
  private readonly backButton: HTMLButtonElement;
  private readonly moreBox: HTMLSelectElement;
  private readonly showMeButton: HTMLButtonElement;
  private readonly nextButton: HTMLButtonElement;
  private readonly chip: HTMLButtonElement;
  private readonly chipText: HTMLElement;
  private readonly pointer: HTMLElement;
  // The first-use hint on the canvas, offering the first tour
  private readonly hint: HTMLElement;
  private readonly hintStart: HTMLButtonElement;
  private readonly checks: LatestOnly<number>;
  private step: TourStep | undefined;
  // The bundled tour's name, for its progress; '' keeps none
  private tourName = '';
  private paused = false;
  // Why the last button's action was refused, shown until the step changes
  private refusal = '';
  // Show me, or a step being changed: the buttons wait
  private busy = false;
  // Changes to the pattern, and how many there were when the step began, so
  // going back asks first only when the user has changed something since
  private changes = 0;
  private changesAtStep = 0;
  private lit: HTMLElement | undefined;
  // Ends with the tour: what keeps the bubble beside what it points at
  private readonly reposition = (): void => {
    this.place();
  };

  constructor(document: PatternDocument, window: TourWindow, host: HTMLElement) {
    this.document = document;
    this.window = window;
    this.checks = new LatestOnly(
      async () => this.check(),
      (error) => {
        window.failed(error);
      },
    );
    this.bubble = make('div', 'tour-bubble');
    this.bubble.setAttribute('role', 'dialog');
    this.bubble.hidden = true;
    this.arrow = make('div', 'tour-arrow');
    const top = make('div', 'tour-top');
    this.heading = make('span', 'tour-heading');
    const close = button('×', STRINGS.tourLeaveHint, () => {
      this.leave();
    });
    close.className = 'tour-close';
    close.ariaLabel = STRINGS.tourLeave;
    top.append(this.heading, close);
    this.text = make('div', 'tour-text');
    this.text.setAttribute('aria-live', 'polite');
    this.way = make('p', 'tour-way');
    this.status = make('p', 'tour-status');
    this.statusButtons = make('span', 'tour-status-buttons');
    const buttons = make('div', 'tour-buttons');
    this.backButton = button(STRINGS.tourBack, STRINGS.tourBackHint, () => {
      this.run(this.goBack());
    });
    this.moreBox = this.makeMoreBox();
    const pause = button(STRINGS.tourPause, STRINGS.tourPauseHint, () => {
      this.setPaused(true);
    });
    this.showMeButton = button(STRINGS.tourShowMe, STRINGS.tourShowMeHint, () => {
      this.run(this.showMe());
    });
    this.nextButton = button(STRINGS.tourNext, STRINGS.tourNextHint, () => {
      this.run(this.next());
    });
    this.nextButton.classList.add('default');
    const spacer = make('span', 'tour-spacer');
    buttons.append(this.backButton, this.moreBox, pause, spacer, this.showMeButton, this.nextButton);
    this.bubble.append(this.arrow, top, this.text, this.way, this.status, buttons);
    this.chip = make('button', 'tour-chip');
    this.chip.type = 'button';
    this.chip.title = STRINGS.tourChipHint;
    this.chip.hidden = true;
    this.chipText = make('span');
    const chipClose = make('span', 'tour-chip-close');
    chipClose.textContent = '×';
    chipClose.title = STRINGS.tourLeaveHint;
    chipClose.setAttribute('role', 'button');
    chipClose.ariaLabel = STRINGS.tourLeave;
    chipClose.addEventListener('click', (event) => {
      event.stopPropagation();
      this.leave();
    });
    this.chip.append(this.chipText, chipClose);
    this.chip.addEventListener('click', () => {
      this.setPaused(false);
    });
    this.pointer = make('div', 'tour-pointer');
    this.pointer.hidden = true;
    this.hint = make('div', 'tour-hint');
    this.hint.hidden = true;
    const hintText = make('span');
    hintText.textContent = STRINGS.tourHint;
    this.hintStart = button(STRINGS.tourStart, STRINGS.tourHintStartHint, () => {
      this.hint.hidden = true;
    });
    this.hintStart.classList.add('default');
    const hintClose = button('×', STRINGS.tourHintClose, () => {
      this.hint.hidden = true;
      closeTourHint();
    });
    hintClose.className = 'tour-close';
    hintClose.ariaLabel = STRINGS.tourHintClose;
    this.hint.append(hintText, this.hintStart, hintClose);
    host.append(this.chip, this.hint);
    document.addListener((_document, changed) => {
      if (changed.has('pattern') || changed.has('objectsReplaced')) {
        this.changes += 1;
        // The user is drafting, or opened a pattern: the hint is in the way
        this.hint.hidden = true;
      }
      this.windowChanged();
    });
    globalThis.document.body.append(this.bubble, this.pointer);
  }

  // The hint offering the first tour, until the user starts it, closes it
  // for good or changes the pattern; its Start calls start
  showFirstHint(start: () => void): void {
    if (this.step !== undefined) {
      return;
    }
    this.hintStart.addEventListener('click', start, { once: true });
    this.hint.hidden = false;
  }

  get running(): boolean {
    return this.step !== undefined;
  }

  // Loads the tour from its file's text and shows the step given, or the
  // first, making the pattern as at it; name is the bundled tour's, whose
  // step reached is kept
  async start(text: string, name: string, step?: string): Promise<void> {
    this.hint.hidden = true;
    await this.end();
    this.busy = true;
    this.tourName = name;
    try {
      const params = step === undefined ? { text } : { text, step };
      this.show(parseTourStep(await this.document.call('editor_tour_start', { ...params, ...this.window.ui() })));
    } finally {
      this.busy = false;
    }
    window.addEventListener('resize', this.reposition);
    this.setPaused(false);
    this.markStep();
    this.render();
  }

  // Leaves the tour, keeping the pattern, as File > New and Open do
  async end(): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    this.step = undefined;
    this.checks.clear();
    this.bubble.hidden = true;
    this.chip.hidden = true;
    this.pointer.hidden = true;
    this.light(undefined);
    window.removeEventListener('resize', this.reposition);
    await this.document.read('editor_tour_end');
  }

  // The tool, tab, selection or pattern changed: the step is checked again
  windowChanged(): void {
    if (this.step !== undefined && !this.busy) {
      this.checks.push(0);
    }
  }

  private leave(): void {
    this.run(this.end());
  }

  private run(pending: Promise<void>): void {
    pending.catch((error: unknown) => {
      if (error instanceof EngineError) {
        this.showRefusal(error.message);
      } else {
        this.window.failed(error);
      }
    });
  }

  private async check(): Promise<void> {
    if (this.step === undefined || this.busy) {
      return;
    }
    const answer = await this.document.read('editor_tour_state', this.window.ui());
    if (this.step !== undefined) {
      this.show(parseTourStep(answer));
    }
  }

  private show(step: TourStep): void {
    const changed = step.index !== this.step?.index;
    if (changed) {
      this.refusal = '';
    }
    this.step = step;
    if (changed && step.point !== undefined) {
      this.window.reveal(step.point);
    }
    this.render();
  }

  // A step began: changes are counted from here, and it is kept for Continue
  private markStep(): void {
    this.changesAtStep = this.changes;
    if (this.step !== undefined && this.tourName !== '') {
      saveTourProgress(this.tourName, this.step.id, this.step.last);
    }
  }

  // The bubble's buttons from the More box: Start over and the tutorial page
  private makeMoreBox(): HTMLSelectElement {
    const box = make('select');
    box.title = STRINGS.tourMore;
    box.add(new Option(STRINGS.tourMore, '', true, true));
    box.add(new Option(STRINGS.tourStartOver, 'startOver'));
    box.add(new Option(STRINGS.tourStartFrom, 'startFrom'));
    box.add(new Option(STRINGS.tourTutorial, 'tutorial'));
    box.addEventListener('change', () => {
      const chosen = box.value;
      box.value = '';
      if (chosen === 'startOver') {
        this.run(this.goTo(0));
      } else if (chosen === 'startFrom') {
        this.run(this.startFrom());
      } else if (chosen === 'tutorial') {
        this.openTutorial();
      }
    });
    return box;
  }

  private openTutorial(): void {
    if (this.step !== undefined) {
      window.open(this.window.tutorialAddress(this.step.tutorial), '_blank', 'noopener');
    }
  }

  private async next(): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    await this.changeStep(async () => this.document.read('editor_tour_next', this.window.ui()));
  }

  private async goBack(): Promise<void> {
    if (this.step !== undefined && this.step.index > 0) {
      await this.goTo(this.step.index - 1);
    }
  }

  // Back and Start over make the pattern again, so they ask first when the
  // user has changed it since the step began
  private async goTo(index: number): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    if (this.changes !== this.changesAtStep && !window.confirm(STRINGS.tourRebuild(index + 1))) {
      return;
    }
    const steps = await this.stepIds();
    const id = steps[index];
    if (id === undefined) {
      return;
    }
    await this.changeStep(async () => this.document.call('editor_tour_goto', { step: id, ...this.window.ui() }));
  }

  // The steps' ids in order
  private async stepIds(): Promise<string[]> {
    return (await this.stepLines()).map((step) => step.id);
  }

  private async stepLines(): Promise<TourStepLine[]> {
    return parseStepLines((await this.document.read('editor_tour_steps')).steps);
  }

  // Start from step…: the step chosen, made again as Back does
  private async startFrom(): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    const steps = await this.stepLines();
    showStepChooser(steps, this.step.index, (id) => {
      const index = steps.findIndex((step) => step.id === id);
      if (index >= 0) {
        this.run(this.goTo(index));
      }
    });
  }

  private async changeStep(change: () => Promise<JsonRecord>): Promise<void> {
    this.busy = true;
    this.render();
    try {
      this.show(parseTourStep(await change()));
    } finally {
      this.busy = false;
    }
    this.markStep();
    this.render();
  }

  // Show me: each item in turn, the pointer moved to its place or the widget
  // it uses lit up first, then done by the engine, the window following
  private async showMe(): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    this.busy = true;
    this.refusal = '';
    this.render();
    try {
      const answer = await this.document.read('editor_tour_actions', this.window.ui());
      const items = Array.isArray(answer.actions) ? answer.actions : [];
      this.pointer.hidden = false;
      this.movePointer(this.showMeButton.getBoundingClientRect());
      for (const [index, item] of items.entries()) {
        // oxlint-disable-next-line no-await-in-loop
        await this.showItem(index, isRecord(item) ? item : {});
      }
    } finally {
      this.pointer.hidden = true;
      this.busy = false;
      this.light(undefined);
    }
    this.markStep();
    await this.check();
  }

  private async showItem(index: number, item: JsonRecord): Promise<void> {
    const look = await this.document.read('editor_tour_act', { index, look: true });
    const place = look.place;
    const at = isRecord(place)
      ? this.window.placeOnScreen({ x: numberField(place, 'x') ?? 0, y: numberField(place, 'y') ?? 0 })
      : undefined;
    const widget = this.window.itemTarget(item);
    if (at !== undefined) {
      this.light(undefined);
      this.movePointer({ left: at.x, top: at.y, width: 0, height: 0 });
    } else if (widget !== undefined) {
      this.light(widget);
      this.movePointer(widget.getBoundingClientRect());
    }
    await wait(at === undefined && widget === undefined ? 0 : POINTER_MOVE_MS + POINTER_REST_MS);
    const done = await this.document.call('editor_tour_act', { index });
    const ui = parseTourUI(done.ui);
    if (ui !== undefined) {
      this.window.follow(ui);
    }
  }

  private movePointer(box: { left: number; top: number; width: number; height: number }): void {
    this.pointer.style.left = `${String(box.left + box.width / 2)}px`;
    this.pointer.style.top = `${String(box.top + box.height / 2)}px`;
  }

  // A refusal, as Show me's when the pattern lacks what the step needs, with
  // the way to make the pattern again from this step
  private showRefusal(text: string): void {
    this.busy = false;
    this.refusal = text;
    this.render();
  }

  private setPaused(paused: boolean): void {
    this.paused = paused;
    this.render();
    if (!paused) {
      this.windowChanged();
    }
  }

  private light(element: HTMLElement | undefined): void {
    this.lit?.classList.remove('tour-target');
    this.lit = element;
    element?.classList.add('tour-target');
  }

  private render(): void {
    const step = this.step;
    if (step === undefined) {
      return;
    }
    this.chip.hidden = !this.paused;
    this.bubble.hidden = this.paused;
    this.chipText.textContent = STRINGS.tourChip(step.index + 1, step.count);
    this.heading.textContent = `${step.title} · ${STRINGS.tourStepOf(step.index + 1, step.count)}`;
    this.bubble.ariaLabel = step.title;
    this.text.replaceChildren(
      ...step.say.split(/\n\s*\n/).map((paragraph) => {
        const shown = make('p');
        shown.textContent = paragraph;
        return shown;
      }),
    );
    const target = step.point === undefined ? undefined : this.window.target(step.point);
    this.way.textContent = target?.way ?? '';
    this.way.hidden = this.way.textContent === '';
    const done = step.status === 'done' || !step.waits;
    this.status.className = `tour-status ${step.status}`;
    this.statusButtons.replaceChildren();
    if (this.refusal !== '') {
      this.status.textContent = this.refusal;
      this.status.className = 'tour-status differs';
      this.statusButtons.append(
        button(STRINGS.tourStepAgain, STRINGS.tourStepAgainHint, () => {
          this.run(this.goTo(step.index));
        }),
      );
      this.status.append(this.statusButtons);
    } else if (step.last && done) {
      this.status.textContent = STRINGS.tourFinished;
      this.statusButtons.append(
        button(STRINGS.tourTutorial, STRINGS.tourTutorial, () => {
          this.openTutorial();
        }),
        button(STRINGS.save, STRINGS.save, () => {
          this.window.save();
        }),
      );
      this.status.append(this.statusButtons);
    } else if (step.status === 'differs') {
      this.status.textContent = step.message;
      this.statusButtons.append(
        button(STRINGS.tourUndo, STRINGS.tourUndo, () => {
          this.run(this.window.undo());
        }),
      );
      this.status.append(this.statusButtons);
    } else {
      this.status.textContent = step.status === 'done' ? STRINGS.tourDone : '';
    }
    this.status.hidden = this.status.textContent === '';
    this.backButton.disabled = this.busy || step.index === 0;
    this.moreBox.disabled = this.busy;
    this.showMeButton.hidden = !step.showMe;
    this.showMeButton.disabled = this.busy || step.status === 'done';
    this.nextButton.hidden = step.last;
    this.nextButton.disabled = this.busy || !done;
    this.light(this.busy || this.paused ? this.lit : target?.element);
    this.place();
  }

  // Beside what the step points at, or in the canvas's top left corner
  private place(): void {
    const step = this.step;
    if (step === undefined || this.paused) {
      return;
    }
    const canvas = this.window.canvasBox();
    const target = step.point === undefined ? undefined : this.window.target(step.point);
    const size = { width: this.bubble.offsetWidth, height: this.bubble.offsetHeight };
    let box: { left: number; top: number; right: number; bottom: number } | undefined;
    if (target?.element !== undefined) {
      box = target.element.getBoundingClientRect();
    } else if (target?.at !== undefined) {
      box = { left: target.at.x, top: target.at.y, right: target.at.x, bottom: target.at.y };
    }
    if (box === undefined) {
      this.bubble.style.left = `${String(canvas.left + GAP_PX)}px`;
      this.bubble.style.top = `${String(canvas.top + GAP_PX)}px`;
      this.arrow.hidden = true;
      return;
    }
    // Off the screen, as an object scrolled away: the canvas's corner, with no arrow
    if (box.right < 0 || box.bottom < 0 || box.left > window.innerWidth || box.top > window.innerHeight) {
      this.bubble.style.left = `${String(canvas.left + GAP_PX)}px`;
      this.bubble.style.top = `${String(canvas.top + GAP_PX)}px`;
      this.arrow.hidden = true;
      return;
    }
    const placed = placeBubble(box, size, { width: window.innerWidth, height: window.innerHeight });
    this.bubble.style.left = `${String(placed.left)}px`;
    this.bubble.style.top = `${String(placed.top)}px`;
    this.arrow.hidden = false;
    this.arrow.dataset.side = placed.side;
    if (placed.side === 'left' || placed.side === 'right') {
      const middle = (box.top + box.bottom) / 2 - placed.top;
      this.arrow.style.top = `${String(Math.max(12, Math.min(middle, size.height - 12)))}px`;
      this.arrow.style.left = '';
    } else {
      const middle = (box.left + box.right) / 2 - placed.left;
      this.arrow.style.left = `${String(Math.max(12, Math.min(middle, size.width - 12)))}px`;
      this.arrow.style.top = '';
    }
  }
}
