// Help > Tours… on the web (issue #292), as Sloper.UI.ToursDialog on the
// desktop: the bundled tours listed by title, the one chosen described
// beside the list (description, number of steps and how far the user went),
// and Start, Continue and Start from step… for it. The tours are the files in data/tours, which the build copies into
// the app's tours folder; the engine reads them and checks the controls they
// name (editor_tour_list), so a tour that fails that is not offered. It plays
// a tour through to check its steps only when it is started. The step reached
// in each is kept in the browser's storage. Also the list of a tour's steps
// that Start from step… shows, here and in the Tour panel.
import type { PatternDocument } from '../document/patternDocument.ts';
import { booleanField, isRecord, numberField, stringField } from '../engine/replies.ts';
import { STRINGS } from './strings.ts';
import { TOUR_SPEED_DEFAULT, TOUR_SPEED_MAX, TOUR_SPEED_MIN, TOUR_SPEED_STEP } from '../editor/tour.ts';

// The bundled tours, by file name without .tour.json, in the order offered
export const BUNDLED_TOURS: readonly string[] = [
  'tote-bag',
  'card-wallet',
  'skirt-block',
  'bodice-block',
  'bodice-sleeve',
  'trouser-block',
];

// Where the progress is kept, as {name: {step, finished}}
const PROGRESS_KEY = 'opensloper-tour-progress';
// Set once the user closes the canvas's hint offering the first tour
const HINT_CLOSED_KEY = 'opensloper-tour-hint-closed';
// Show me's speed in per cent, kept once the user moves it
const SPEED_KEY = 'opensloper-tour-speed';

// The address's parameter naming a tour to open the Tours dialog at
const TOUR_PARAM = 'tour';
// The fewest rows the Tours dialog's list shows
const TOURS_LIST_ROWS = 6;

// A step as Start from step… lists it: its id and the first line of its say
export interface TourStepLine {
  id: string;
  line: string;
}

export interface TourEntry {
  name: string;
  title: string;
  description: string;
  steps: number;
  text: string;
  stepList: TourStepLine[];
  // Not started, At step n of m or Finished, as the engine words it
  progress: string;
  // The step Continue goes to, if any
  continueStep: string | undefined;
}

interface KeptProgress {
  step: string;
  finished: boolean;
}

// The progress kept, from the storage's text: the bundled tours' only, so
// nothing else the storage holds, such as __proto__, becomes a member
export function progressFromText(text: string | null): Record<string, KeptProgress> {
  const kept: Record<string, KeptProgress> = {};
  let parsed: unknown;
  try {
    parsed = JSON.parse(text ?? '{}');
  } catch {
    return kept;
  }
  if (!isRecord(parsed)) {
    return kept;
  }
  for (const name of BUNDLED_TOURS) {
    const value = Object.hasOwn(parsed, name) ? parsed[name] : undefined;
    const step = isRecord(value) ? stringField(value, 'step') : undefined;
    if (isRecord(value) && step !== undefined && step !== '') {
      kept[name] = { step, finished: booleanField(value, 'finished') ?? false };
    }
  }
  return kept;
}

function readProgress(): Record<string, KeptProgress> {
  try {
    return progressFromText(window.localStorage.getItem(PROGRESS_KEY));
  } catch {
    // Storage closed to the page: no progress
    return {};
  }
}

// Notes that the tour named is at the step; finished, once true, stays true
export function saveTourProgress(name: string, step: string, finished: boolean): void {
  const kept = readProgress();
  kept[name] = { step, finished: finished || (kept[name]?.finished ?? false) };
  try {
    window.localStorage.setItem(PROGRESS_KEY, JSON.stringify(kept));
  } catch {
    // Storage full or closed to the page: only Continue is lost
  }
}

// Whether the canvas offers the first tour: until the hint is closed or any tour started
export function tourHintWanted(): boolean {
  try {
    if (window.localStorage.getItem(HINT_CLOSED_KEY) !== null) {
      return false;
    }
  } catch {
    // Storage closed to the page: offered each time
  }
  return Object.keys(readProgress()).length === 0;
}

// A speed in its range, snapped to its steps; the default for anything not a number
export function tourSpeedOf(value: unknown): number {
  const speed = typeof value === 'number' ? value : Number.parseFloat(String(value));
  if (!Number.isFinite(speed)) {
    return TOUR_SPEED_DEFAULT;
  }
  const snapped = Math.round(speed / TOUR_SPEED_STEP) * TOUR_SPEED_STEP;
  return Math.max(TOUR_SPEED_MIN, Math.min(snapped, TOUR_SPEED_MAX));
}

// Show me's speed kept in the browser's storage, else the default
export function readTourSpeed(): number {
  try {
    const kept = window.localStorage.getItem(SPEED_KEY);
    return kept === null ? TOUR_SPEED_DEFAULT : tourSpeedOf(kept);
  } catch {
    // Storage closed to the page: the default
    return TOUR_SPEED_DEFAULT;
  }
}

export function saveTourSpeed(speed: number): void {
  try {
    window.localStorage.setItem(SPEED_KEY, String(tourSpeedOf(speed)));
  } catch {
    // Storage full or closed to the page: the speed is not kept
  }
}

export function closeTourHint(): void {
  try {
    window.localStorage.setItem(HINT_CLOSED_KEY, '1');
  } catch {
    // Storage closed to the page: offered again next time
  }
}

// The bundled tour the address names (/design/?tour=tote-bag), if any; the
// address loses the parameter, so reloading does not open the dialog again.
// Any name but a bundled tour's is ignored
export function tourFromAddress(): string | undefined {
  const address = new URL(window.location.href);
  const name = address.searchParams.get(TOUR_PARAM);
  if (name === null) {
    return undefined;
  }
  address.searchParams.delete(TOUR_PARAM);
  window.history.replaceState(window.history.state, '', address);
  return BUNDLED_TOURS.includes(name) ? name : undefined;
}

export function parseStepLines(list: unknown): TourStepLine[] {
  const steps = Array.isArray(list) ? list : [];
  return steps.map((step) => ({
    id: isRecord(step) ? (stringField(step, 'id') ?? '') : '',
    line: isRecord(step) ? (stringField(step, 'line') ?? '') : '',
  }));
}

// The bundled tours the engine can run, read from beside the app, with the
// progress kept for each
export async function loadTours(document: PatternDocument, base: string): Promise<TourEntry[]> {
  const texts = await Promise.all(
    BUNDLED_TOURS.map(async (name) => {
      try {
        const response = await fetch(new URL(`tours/${name}.tour.json`, base));
        return response.ok ? await response.text() : '';
      } catch {
        return '';
      }
    }),
  );
  const kept = readProgress();
  const progress = BUNDLED_TOURS.map((name) => kept[name] ?? null);
  const answer = await document.read('editor_tour_list', { texts, progress });
  const listed = Array.isArray(answer.tours) ? answer.tours : [];
  const entries: TourEntry[] = [];
  for (const [index, tour] of listed.entries()) {
    const name = BUNDLED_TOURS[index];
    const text = texts[index];
    if (!isRecord(tour) || name === undefined || text === undefined || stringField(tour, 'error') !== undefined) {
      continue;
    }
    entries.push({
      name,
      title: stringField(tour, 'title') ?? name,
      description: stringField(tour, 'description') ?? '',
      steps: numberField(tour, 'steps') ?? 0,
      text,
      stepList: parseStepLines(tour.stepList),
      progress: stringField(tour, 'progress') ?? '',
      continueStep: stringField(tour, 'continue'),
    });
  }
  return entries;
}

function makeButton(caption: string, hint: string, click: () => void): HTMLButtonElement {
  const control = window.document.createElement('button');
  control.type = 'button';
  control.textContent = caption;
  if (hint !== '') {
    control.title = hint;
  }
  control.addEventListener('click', click);
  return control;
}

// The Tours dialog: the tours' titles in a list at the left, the one chosen
// described at the right, and Start, Continue, Start from step… and Close in
// one row. Start, Continue or a step from Start from step… closes it and
// gives the tour chosen and the step to begin at (the first when undefined).
// The tour named by shown, if any, is chosen when it opens. Every
// description is laid out in one cell, the others hidden, so the dialog
// keeps its size whichever tour is chosen
export function showToursDialog(
  tours: readonly TourEntry[],
  start: (tour: TourEntry, step: string | undefined) => void,
  shown?: string,
): void {
  const make = window.document.createElement.bind(window.document);
  const dialog = make('dialog');
  dialog.className = 'tours-dialog';
  dialog.ariaLabel = STRINGS.toursTitle;
  const title = make('h2');
  title.textContent = STRINGS.toursTitle;
  const list = make('select');
  list.className = 'tours-list';
  list.size = Math.max(tours.length, TOURS_LIST_ROWS);
  list.ariaLabel = STRINGS.toursTitle;
  const info = make('div');
  info.className = 'tours-info';
  const about = make('p');
  about.textContent = tours.length === 0 ? STRINGS.toursNone : STRINGS.toursAbout;
  info.append(about);
  const described: HTMLElement[] = [];
  for (const tour of tours) {
    const option = new Option(tour.title, tour.name);
    option.dataset.tour = tour.name;
    list.add(option);
    const text = make('div');
    text.dataset.tour = tour.name;
    const name = make('strong');
    name.textContent = tour.title;
    const description = make('p');
    description.textContent = tour.description;
    const steps = make('p');
    steps.className = 'tours-steps';
    steps.textContent = `${STRINGS.toursSteps(tour.steps)} · ${tour.progress}`;
    text.append(name, description, steps);
    described.push(text);
    info.append(text);
  }
  const body = make('div');
  body.className = 'tours-body';
  body.append(list, info);
  const chosen = (): TourEntry | undefined => tours.find((tour) => tour.name === list.value);
  const begin = (step: string | undefined): void => {
    const tour = chosen();
    if (tour !== undefined) {
      dialog.close();
      start(tour, step);
    }
  };
  const startButton = makeButton(STRINGS.tourStart, '', () => {
    begin(undefined);
  });
  startButton.classList.add('default');
  startButton.dataset.action = 'start';
  const continueButton = makeButton(STRINGS.tourContinue, STRINGS.tourContinueHint, () => {
    begin(chosen()?.continueStep);
  });
  continueButton.dataset.action = 'continue';
  const fromButton = makeButton(STRINGS.tourStartFrom, STRINGS.tourStartFromHint, () => {
    const tour = chosen();
    if (tour === undefined) {
      return;
    }
    const current = tour.stepList.findIndex((step) => step.id === tour.continueStep);
    showStepChooser(tour.stepList, Math.max(current, 0), (step) => {
      begin(step);
    });
  });
  fromButton.dataset.action = 'startFrom';
  const closeButton = makeButton(STRINGS.tourClose, '', () => {
    dialog.close();
  });
  const spacer = make('span');
  spacer.className = 'tours-spacer';
  const buttons = make('div');
  buttons.className = 'tours-buttons';
  buttons.append(startButton, continueButton, fromButton, spacer, closeButton);
  // The tour chosen described, and its buttons enabled; with none, what the tours are
  const showChosen = (): void => {
    const tour = chosen();
    about.classList.toggle('chosen', tour === undefined);
    for (const text of described) {
      text.classList.toggle('chosen', text.dataset.tour === tour?.name);
    }
    startButton.disabled = tour === undefined;
    continueButton.disabled = tour?.continueStep === undefined;
    fromButton.disabled = tour === undefined;
  };
  list.addEventListener('change', showChosen);
  list.value = shown !== undefined && tours.some((tour) => tour.name === shown) ? shown : '';
  showChosen();
  dialog.append(title, body, buttons);
  dialog.addEventListener('close', () => {
    dialog.remove();
  });
  window.document.body.append(dialog);
  dialog.showModal();
  (shown === undefined ? list : startButton).focus();
}

// Start from step…: the steps by number and first line, with current
// chosen; Start, or a double click, gives the step's id
export function showStepChooser(steps: readonly TourStepLine[], current: number, choose: (step: string) => void): void {
  const make = window.document.createElement.bind(window.document);
  const dialog = make('dialog');
  dialog.className = 'tour-steps-dialog';
  dialog.ariaLabel = STRINGS.tourChooseStep;
  const title = make('h2');
  title.textContent = STRINGS.tourChooseStep;
  const box = make('select');
  box.size = Math.min(steps.length, 14);
  for (const [index, step] of steps.entries()) {
    box.add(new Option(STRINGS.tourStepChoice(index + 1, step.line), step.id, false, index === current));
  }
  const chosen = (): void => {
    const step = box.value;
    dialog.close();
    if (step !== '') {
      choose(step);
    }
  };
  box.addEventListener('dblclick', chosen);
  const buttons = make('div');
  buttons.className = 'tours-buttons';
  const startButton = makeButton(STRINGS.tourStart, '', chosen);
  startButton.classList.add('default');
  buttons.append(
    makeButton(STRINGS.tourCancel, '', () => {
      dialog.close();
    }),
    startButton,
  );
  dialog.append(title, box, buttons);
  dialog.addEventListener('close', () => {
    dialog.remove();
  });
  window.document.body.append(dialog);
  dialog.showModal();
  box.focus();
}
