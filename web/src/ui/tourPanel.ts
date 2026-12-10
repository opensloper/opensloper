// A guided tour on the web (issue #292), as Sloper.UI.TourPanel on the
// desktop: the Tour panel above the canvas, with the step's text, its status
// and the buttons, and the small bubble beside the tool, tab, row or object
// to use. The engine runs the tour (editor_tour_*); this shows it, tells the
// engine what the window shows on every change, and shows Show me item by
// item, moving a pointer to each place before the engine does the item. Text
// is set with textContent only: a tour's text is never HTML.
import type { PatternDocument } from '../document/patternDocument.ts';
import {
  guidePage,
  placeBubble,
  tourDelay,
  TOUR_SPEED_MAX,
  TOUR_SPEED_MIN,
  TOUR_SPEED_STEP,
  type Box,
} from '../editor/tour.ts';
import { EngineError } from '../engine/engine.ts';
import { booleanField, isRecord, numberField, stringField, type JsonRecord } from '../engine/replies.ts';
import { LatestOnly } from './latestOnly.ts';
import { STRINGS } from './strings.ts';
import {
  closeTourHint,
  parseStepLines,
  readTourSpeed,
  saveTourProgress,
  saveTourSpeed,
  showStepChooser,
  tourSpeedOf,
  type TourStepLine,
} from './toursDialog.ts';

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
  // The middle of the object point names, in mm, when it names one drawn
  place: { x: number; y: number } | undefined;
  showMe: boolean;
  last: boolean;
  status: 'waiting' | 'done' | 'differs';
  message: string;
  // A step with no wait goes on with Next alone
  waits: boolean;
  // The tutorial at the step's section, under the guide's address; '' when
  // the tour follows no tutorial
  readMore: string;
  // The step's other pages of the guide, each under the guide's address
  more: TourLink[];
  // The picture of the step for its tutorial page, which the script that
  // makes the pictures takes (opensloper-make.sh docs --pictures)
  picture: TourPicture | undefined;
}

export interface TourPicture {
  image: string;
  // Frames the drawing; else of, the target, at place for an object
  canvas: boolean;
  of: JsonRecord | undefined;
  place: { x: number; y: number } | undefined;
  // As the step begins, with the bubble, or once done, without it
  when: 'start' | 'done';
  // Room round what is framed, in CSS pixels
  margin: number;
}

// Where a step's picture is cut from the window, in CSS pixels, kept in the
// body's data as tourPicture while the step is as the picture wants it
export interface TourPictureFrame {
  image: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

function parsePlace(place: unknown): { x: number; y: number } | undefined {
  return isRecord(place) ? { x: numberField(place, 'x') ?? 0, y: numberField(place, 'y') ?? 0 } : undefined;
}

function parseTourPicture(picture: unknown): TourPicture | undefined {
  if (!isRecord(picture)) {
    return undefined;
  }
  const of = picture.of;
  return {
    image: stringField(picture, 'image') ?? '',
    canvas: booleanField(picture, 'canvas') ?? false,
    of: isRecord(of) ? of : undefined,
    place: parsePlace(picture.place),
    when: stringField(picture, 'when') === 'done' ? 'done' : 'start',
    margin: numberField(picture, 'margin') ?? 0,
  };
}

export interface TourLink {
  label: string;
  link: string;
}

function parseTourLinks(list: unknown): TourLink[] {
  if (!Array.isArray(list)) {
    return [];
  }
  return list.filter(isRecord).map((item) => ({
    label: stringField(item, 'label') ?? '',
    link: stringField(item, 'link') ?? '',
  }));
}

export function parseTourStep(answer: JsonRecord): TourStep {
  const point = answer.point;
  const place = answer.place;
  const status = stringField(answer, 'status');
  return {
    title: stringField(answer, 'title') ?? '',
    tutorial: stringField(answer, 'tutorial') ?? '',
    index: numberField(answer, 'index') ?? 0,
    count: numberField(answer, 'count') ?? 0,
    id: stringField(answer, 'id') ?? '',
    say: stringField(answer, 'say') ?? '',
    point: isRecord(point) ? point : undefined,
    place: parsePlace(place),
    showMe: booleanField(answer, 'showMe') ?? false,
    last: booleanField(answer, 'last') ?? false,
    status: status === 'done' || status === 'differs' ? status : 'waiting',
    message: stringField(answer, 'message') ?? '',
    waits: isRecord(answer.wait),
    readMore: stringField(answer, 'readMore') ?? '',
    more: parseTourLinks(answer.more),
    picture: parseTourPicture(answer.picture),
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

// What the bubble points at: a widget, a place on the screen, or nothing,
// with the way to it in words for a tool or command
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
  // What a step's point names, as shown now; place is where the object it
  // names is, in mm, as the engine gives it
  target(point: JsonRecord, place: { x: number; y: number } | undefined): TourTarget;
  // As a step begins: the whole drawing and the object the step points at,
  // if any, in view, zooming out if they do not fit
  reveal(place: { x: number; y: number } | undefined): void;
  // The widget a Show me item uses, lit up while it is done
  itemTarget(item: JsonRecord): HTMLElement | undefined;
  // A place in the pattern, in mm, on the screen, brought into view first
  placeOnScreen(model: { x: number; y: number }): { x: number; y: number } | undefined;
  // The drawing on the screen, which a picture can frame, cut to the canvas,
  // and the canvas's box; undefined when nothing is drawn
  drawing(): { drawn: Box; canvas: Box } | undefined;
  // A page of the guide, as the engine links it (tutorials/tote-bag/#1-variables),
  // as a whole address
  guideAddress(link: string): string;
  undo(): Promise<void>;
  save(): void;
  message(text: string): void;
  failed(error: unknown): void;
}

// Half the bubble's arrow's width, in px
const ARROW_PX = 6;
// How long Show me's pointer takes to move, and rests before the item is
// done, at the default speed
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

// A link to the guide in the status line, there on every step
function guideButton(caption: string, hint: string, action: () => void): HTMLButtonElement {
  const made = button(caption, hint, action);
  made.classList.add('tour-guide-link');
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

// The tour as it runs: the engine's tour, the panel and the bubble
export class TourController {
  private readonly document: PatternDocument;
  private readonly window: TourWindow;
  private readonly panel: HTMLElement;
  private readonly heading: HTMLElement;
  private readonly text: HTMLElement;
  private readonly status: HTMLElement;
  private readonly statusButtons: HTMLElement;
  private readonly bubble: HTMLElement;
  private readonly bubbleText: HTMLElement;
  private readonly arrow: HTMLElement;
  private readonly backButton: HTMLButtonElement;
  private readonly moreBox: HTMLSelectElement;
  private readonly markerButton: HTMLButtonElement;
  private readonly speedValue: HTMLOutputElement;
  // Show me's speed in per cent, kept in the browser's storage
  private speed = readTourSpeed();
  // The user hid the bubble, until the step changes
  private markerHidden = false;
  private readonly showMeButton: HTMLButtonElement;
  private readonly nextButton: HTMLButtonElement;
  private readonly pointer: HTMLElement;
  // The first-use hint on the canvas, offering the first tour
  private readonly hint: HTMLElement;
  private readonly hintStart: HTMLButtonElement;
  private readonly checks: LatestOnly<number>;
  private step: TourStep | undefined;
  // The bundled tour's name, for its progress; '' keeps none
  private tourName = '';
  // Why the last button's action was refused, shown until the step changes
  private refusal = '';
  // Show me, or a step being changed: the buttons wait
  private busy = false;
  // Changes to the pattern, and how many there were when the step began, so
  // going back asks first only when the user has changed something since
  private changes = 0;
  private changesAtStep = 0;
  private lit: HTMLElement | undefined;
  // Counts the tours started and ended, so a Show me left running stops
  // once its tour is over
  private generation = 0;
  // Ends with the tour: what keeps the bubble beside what it points at
  private readonly reposition = (): void => {
    this.place();
  };

  // The panel goes first in panelHost, above the rulers; the hint in canvasArea
  constructor(document: PatternDocument, window: TourWindow, panelHost: HTMLElement, canvasArea: HTMLElement) {
    this.document = document;
    this.window = window;
    this.checks = new LatestOnly(
      async () => this.check(),
      (error) => {
        window.failed(error);
      },
    );
    this.panel = make('section', 'tour-panel');
    this.panel.hidden = true;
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
    // Show me's speed: its name, the slider, then its value
    const speedLine = make('label', 'tour-speed-line');
    const speedName = make('span');
    speedName.textContent = STRINGS.tourSpeed;
    const speedBar = make('input');
    speedBar.type = 'range';
    speedBar.min = String(TOUR_SPEED_MIN);
    speedBar.max = String(TOUR_SPEED_MAX);
    speedBar.step = String(TOUR_SPEED_STEP);
    speedBar.value = String(this.speed);
    speedBar.title = STRINGS.tourSpeedHint;
    this.speedValue = make('output');
    this.speedValue.textContent = STRINGS.tourSpeedValue(this.speed);
    speedBar.addEventListener('input', () => {
      this.speed = tourSpeedOf(speedBar.value);
      this.speedValue.textContent = STRINGS.tourSpeedValue(this.speed);
      saveTourSpeed(this.speed);
    });
    speedLine.append(speedName, speedBar, this.speedValue);
    const statusLine = make('div', 'tour-status-line');
    const statusName = make('span', 'tour-status-name');
    statusName.textContent = STRINGS.tourStatus;
    this.status = make('span', 'tour-status');
    this.statusButtons = make('span', 'tour-status-buttons');
    statusLine.append(statusName, this.status, this.statusButtons);
    const buttons = make('div', 'tour-buttons');
    this.backButton = button(STRINGS.tourBack, STRINGS.tourBackHint, () => {
      this.run(this.goBack());
    });
    this.moreBox = this.makeMoreBox();
    this.markerButton = button(STRINGS.tourHideMarker, STRINGS.tourMarkerHint, () => {
      this.markerHidden = !this.markerHidden;
      this.place();
    });
    this.markerButton.disabled = true;
    this.markerButton.classList.add('tour-marker');
    this.showMeButton = button(STRINGS.tourShowMe, STRINGS.tourShowMeHint, () => {
      this.run(this.showMe());
    });
    this.nextButton = button(STRINGS.tourNext, STRINGS.tourNextHint, () => {
      this.run(this.next());
    });
    this.nextButton.classList.add('default');
    const spacer = make('span', 'tour-spacer');
    buttons.append(this.backButton, this.moreBox, this.markerButton, spacer, this.showMeButton, this.nextButton);
    this.panel.append(top, this.text, speedLine, statusLine, buttons);
    this.bubble = make('div', 'tour-bubble');
    this.bubble.hidden = true;
    this.arrow = make('div', 'tour-arrow');
    this.bubbleText = make('span');
    this.bubble.append(this.arrow, this.bubbleText);
    this.bubble.title = STRINGS.tourMarkerHint;
    this.bubble.addEventListener('click', () => {
      this.markerHidden = true;
      this.place();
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
    canvasArea.append(this.hint);
    panelHost.prepend(this.panel);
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
      this.show(parseTourStep(await this.document.call('editor_tour_start', { ...params, ...this.window.ui() })), true);
    } finally {
      this.busy = false;
    }
    window.addEventListener('resize', this.reposition);
    this.markStep();
    this.render();
    this.windowChanged();
  }

  // Leaves the tour, keeping the pattern, as File > New and Open do
  async end(): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    this.step = undefined;
    this.generation += 1;
    this.busy = false;
    this.checks.clear();
    this.panel.hidden = true;
    this.bubble.hidden = true;
    this.pointer.hidden = true;
    this.light(undefined);
    delete document.body.dataset.tourPicture;
    window.removeEventListener('resize', this.reposition);
    await this.document.read('editor_tour_end');
  }

  // The canvas was panned or zoomed: the bubble follows what it points at
  viewChanged(): void {
    this.place();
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

  // Began is set when the step begins, or begins again with the pattern
  // made again, as Start this step again and Start over on the first step
  // do, though its index stays the same
  private show(step: TourStep, began = false): void {
    const changed = began || step.index !== this.step?.index;
    if (changed) {
      this.refusal = '';
      // A new step's bubble points somewhere new, so it is shown again
      this.markerHidden = false;
    }
    this.step = step;
    if (changed) {
      this.text.scrollTop = 0;
      this.window.reveal(step.place);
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

  // The panel's More box: Start over, Start from step… and the tutorial page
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
      this.openGuide(guidePage(this.step.tutorial));
    }
  }

  private openGuide(link: string): void {
    window.open(this.window.guideAddress(link), '_blank', 'noopener');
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
      this.show(parseTourStep(await change()), true);
    } finally {
      this.busy = false;
    }
    this.markStep();
    this.render();
  }

  // Show me: each item in turn, the pointer moved to its place or the widget
  // it uses lit up first, then done by the engine, the window following.
  // Stops, quietly, once its tour ends or another starts, so it never acts
  // on another tour
  private async showMe(): Promise<void> {
    if (this.step === undefined) {
      return;
    }
    const generation = this.generation;
    const current = (): boolean => this.generation === generation;
    this.busy = true;
    this.refusal = '';
    this.render();
    try {
      const answer = await this.document.read('editor_tour_actions', this.window.ui());
      const items = Array.isArray(answer.actions) ? answer.actions : [];
      this.pointer.hidden = false;
      this.movePointer(this.showMeButton.getBoundingClientRect());
      for (const [index, item] of items.entries()) {
        if (!current()) {
          return;
        }
        // oxlint-disable-next-line no-await-in-loop
        await this.showItem(index, isRecord(item) ? item : {}, current);
      }
    } catch (error) {
      if (current()) {
        throw error;
      }
      return;
    } finally {
      if (current()) {
        this.pointer.hidden = true;
        this.busy = false;
        this.light(undefined);
      }
    }
    if (!current()) {
      return;
    }
    this.markStep();
    await this.check();
  }

  // Current says whether Show me's tour still runs, checked again after the
  // pointer's pause, before the item is done
  private async showItem(index: number, item: JsonRecord, current: () => boolean): Promise<void> {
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
    await wait(at === undefined && widget === undefined ? 0 : tourDelay(POINTER_MOVE_MS + POINTER_REST_MS, this.speed));
    if (!current()) {
      return;
    }
    const done = await this.document.call('editor_tour_act', { index });
    const ui = parseTourUI(done.ui);
    if (ui !== undefined && current()) {
      this.window.follow(ui);
    }
  }

  private movePointer(box: { left: number; top: number; width: number; height: number }): void {
    // The move takes its share of the item's time at the speed chosen
    this.pointer.style.transitionDuration = `${String(tourDelay(POINTER_MOVE_MS, this.speed))}ms`;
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
    this.panel.hidden = false;
    this.heading.textContent = `${step.title} · ${STRINGS.tourStepOf(step.index + 1, step.count)}`;
    this.panel.ariaLabel = step.title;
    this.text.replaceChildren(
      ...step.say.split(/\n\s*\n/).map((paragraph) => {
        const shown = make('p');
        shown.textContent = paragraph;
        return shown;
      }),
    );
    const target = step.point === undefined ? undefined : this.window.target(step.point, step.place);
    const done = step.status === 'done' || !step.waits;
    this.statusButtons.replaceChildren();
    // On every step: the tutorial at its section, and its other pages
    if (step.readMore !== '') {
      this.statusButtons.append(
        guideButton(STRINGS.tourReadMore, STRINGS.tourReadMoreHint, () => {
          this.openGuide(step.readMore);
        }),
      );
    }
    for (const link of step.more) {
      this.statusButtons.append(
        guideButton(link.label, STRINGS.tourGuideLinkHint(link.label), () => {
          this.openGuide(link.link);
        }),
      );
    }
    if (this.refusal !== '') {
      this.status.textContent = this.refusal;
      this.statusButtons.append(
        button(STRINGS.tourStepAgain, STRINGS.tourStepAgainHint, () => {
          // The pattern lacks what the step needs, so it is made again
          // without asking, as on the desktop
          this.changesAtStep = this.changes;
          this.run(this.goTo(step.index));
        }),
      );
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
    } else if (step.status === 'differs') {
      this.status.textContent = step.message;
      this.statusButtons.append(
        button(STRINGS.tourUndo, STRINGS.tourUndo, () => {
          this.run(this.window.undo());
        }),
      );
    } else if (step.status === 'done' && step.waits) {
      this.status.textContent = STRINGS.tourDone;
    } else {
      this.status.textContent = step.waits ? STRINGS.tourWaiting : STRINGS.tourReadOn;
    }
    // The whole message, should it not fit its line
    this.status.title = this.status.textContent;
    this.backButton.disabled = this.busy || step.index === 0;
    this.moreBox.disabled = this.busy;
    this.showMeButton.hidden = !step.showMe;
    this.showMeButton.disabled = this.busy || step.status === 'done';
    this.nextButton.hidden = step.last;
    this.nextButton.disabled = this.busy || !done;
    this.light(this.busy ? this.lit : target?.element);
    this.bubbleText.textContent =
      target === undefined || target.way === ''
        ? STRINGS.tourMarker(step.index + 1)
        : `${STRINGS.tourMarker(step.index + 1)}: ${target.way}`;
    this.place();
  }

  // Beside what the step points at, level with it even over the panel. None
  // while Show me runs, once the step is done, when it points at nothing or
  // at a place off the screen, or when the user hid it; Hide marker is
  // offered only when there is one to hide or show
  private place(): void {
    this.placeBubble();
    this.framePicture();
  }

  private placeBubble(): void {
    const step = this.step;
    if (step === undefined) {
      return;
    }
    const target = step.point === undefined ? undefined : this.window.target(step.point, step.place);
    let box: Box | undefined;
    if (this.busy || step.status === 'done') {
      box = undefined;
    } else if (target?.element !== undefined && isShown(target.element)) {
      box = target.element.getBoundingClientRect();
    } else if (target?.at !== undefined) {
      box = { left: target.at.x, top: target.at.y, right: target.at.x, bottom: target.at.y };
    }
    const found =
      box !== undefined &&
      box.right >= 0 &&
      box.bottom >= 0 &&
      box.left <= window.innerWidth &&
      box.top <= window.innerHeight;
    this.markerButton.disabled = !found;
    this.markerButton.textContent = this.markerHidden ? STRINGS.tourShowMarker : STRINGS.tourHideMarker;
    if (box === undefined || !found || this.markerHidden) {
      this.bubble.hidden = true;
      return;
    }
    this.bubble.hidden = false;
    const size = { width: this.bubble.offsetWidth, height: this.bubble.offsetHeight };
    const placed = placeBubble(box, size, { width: window.innerWidth, height: window.innerHeight });
    this.bubble.style.left = `${String(placed.left)}px`;
    this.bubble.style.top = `${String(placed.top)}px`;
    this.arrow.dataset.side = placed.side;
    // The arrow level with the target, or as near as the bubble's edge allows
    if (placed.side === 'left' || placed.side === 'right') {
      const middle = (box.top + box.bottom) / 2 - placed.top;
      this.arrow.style.top = `${String(Math.max(ARROW_PX, Math.min(middle, size.height - ARROW_PX)) - ARROW_PX)}px`;
      this.arrow.style.left = '';
    } else {
      const middle = (box.left + box.right) / 2 - placed.left;
      this.arrow.style.left = `${String(Math.max(ARROW_PX, Math.min(middle, size.width - ARROW_PX)) - ARROW_PX)}px`;
      this.arrow.style.top = '';
    }
  }

  // Where the step's picture is cut from: what it frames and the bubble,
  // with the margin, inside the window; the drawing without the bubble stays
  // inside the canvas. Kept in the body's data only while the step is as
  // the picture wants it: begun, or done once Show me is over
  private framePicture(): void {
    const step = this.step;
    const picture = step?.picture;
    const ready =
      step !== undefined &&
      picture !== undefined &&
      !this.busy &&
      (picture.when === 'done' ? step.status === 'done' : step.status !== 'done');
    if (!ready) {
      delete document.body.dataset.tourPicture;
      return;
    }
    const boxes: Box[] = [];
    let limit: Box = { left: 0, top: 0, right: window.innerWidth, bottom: window.innerHeight };
    if (picture.canvas) {
      const drawing = this.window.drawing();
      if (drawing !== undefined) {
        boxes.push(drawing.drawn);
        if (this.bubble.hidden !== false) {
          limit = drawing.canvas;
        }
      }
    } else if (picture.of !== undefined) {
      const target = this.window.target(picture.of, picture.place);
      if (target.element !== undefined && isShown(target.element)) {
        boxes.push(target.element.getBoundingClientRect());
      } else if (target.at !== undefined) {
        boxes.push({ left: target.at.x, top: target.at.y, right: target.at.x, bottom: target.at.y });
      }
    }
    if (this.bubble.hidden === false) {
      boxes.push(this.bubble.getBoundingClientRect());
    }
    if (boxes.length === 0) {
      delete document.body.dataset.tourPicture;
      return;
    }
    const left = Math.max(limit.left, Math.min(...boxes.map((box) => box.left)) - picture.margin);
    const top = Math.max(limit.top, Math.min(...boxes.map((box) => box.top)) - picture.margin);
    const right = Math.min(limit.right, Math.max(...boxes.map((box) => box.right)) + picture.margin);
    const bottom = Math.min(limit.bottom, Math.max(...boxes.map((box) => box.bottom)) + picture.margin);
    const frame: TourPictureFrame = {
      image: picture.image,
      x: Math.round(left),
      y: Math.round(top),
      width: Math.round(right - left),
      height: Math.round(bottom - top),
    };
    document.body.dataset.tourPicture = JSON.stringify(frame);
  }
}
