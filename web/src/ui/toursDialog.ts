// Help > Tours… on the web (issue #292), as Sloper.UI.ToursDialog on the
// desktop: the bundled tours, each with its title, description, number of
// steps and how far the user went, and Start, Continue and Start from
// step…. The tours are the files in data/tours, which the build copies into
// the app's tours folder; the engine reads and checks them
// (editor_tour_list), so a tour that fails is not offered. The step reached
// in each is kept in the browser's storage. Also the list of a tour's steps
// that Start from step… shows, here and in the bubble.
import type { PatternDocument } from '../document/patternDocument.ts';
import { booleanField, isRecord, numberField, stringField } from '../engine/replies.ts';
import { STRINGS } from './strings.ts';

// The bundled tours, by file name without .tour.json, in the order offered
export const BUNDLED_TOURS: readonly string[] = ['tote-bag', 'card-wallet'];

// Where the progress is kept, as {name: {step, finished}}
const PROGRESS_KEY = 'opensloper-tour-progress';
// Set once the user closes the canvas's hint offering the first tour
const HINT_CLOSED_KEY = 'opensloper-tour-hint-closed';
// The address's parameter naming a tour to open the Tours dialog at
const TOUR_PARAM = 'tour';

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

function readProgress(): Record<string, KeptProgress> {
  const kept: Record<string, KeptProgress> = {};
  try {
    const parsed: unknown = JSON.parse(window.localStorage.getItem(PROGRESS_KEY) ?? '{}');
    if (isRecord(parsed)) {
      for (const [name, value] of Object.entries(parsed)) {
        const step = isRecord(value) ? stringField(value, 'step') : undefined;
        if (isRecord(value) && step !== undefined && step !== '') {
          kept[name] = { step, finished: booleanField(value, 'finished') ?? false };
        }
      }
    }
  } catch {
    // Storage closed to the page, or not ours: no progress
  }
  return kept;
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

// The Tours dialog; Start, Continue or a step from Start from step… closes
// it and gives the tour chosen and the step to begin at (the first when
// undefined). The tour named by shown, if any, is marked and its Start focused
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
  const about = make('p');
  about.textContent = STRINGS.toursAbout;
  const list = make('ul');
  list.className = 'tours-list';
  const begin = (tour: TourEntry, step: string | undefined): void => {
    dialog.close();
    start(tour, step);
  };
  for (const tour of tours) {
    const item = make('li');
    item.dataset.tour = tour.name;
    const text = make('div');
    const name = make('strong');
    name.textContent = tour.title;
    const description = make('p');
    description.textContent = tour.description;
    const steps = make('span');
    steps.className = 'tours-steps';
    steps.textContent = `${STRINGS.toursSteps(tour.steps)} · ${tour.progress}`;
    text.append(name, description, steps);
    const buttons = make('div');
    buttons.className = 'tours-start';
    buttons.append(
      makeButton(STRINGS.tourStart, '', () => {
        begin(tour, undefined);
      }),
    );
    const continueStep = tour.continueStep;
    if (continueStep !== undefined) {
      const continueButton = makeButton(STRINGS.tourContinue, STRINGS.tourContinueHint, () => {
        begin(tour, continueStep);
      });
      continueButton.dataset.action = 'continue';
      buttons.append(continueButton);
    }
    const fromButton = makeButton(STRINGS.tourStartFrom, STRINGS.tourStartFromHint, () => {
      const current = tour.stepList.findIndex((step) => step.id === continueStep);
      showStepChooser(tour.stepList, Math.max(current, 0), (step) => {
        begin(tour, step);
      });
    });
    fromButton.dataset.action = 'startFrom';
    buttons.append(fromButton);
    item.append(text, buttons);
    list.append(item);
  }
  if (tours.length === 0) {
    const none = make('li');
    none.textContent = STRINGS.toursNone;
    list.append(none);
  }
  const buttons = make('div');
  buttons.className = 'tours-buttons';
  buttons.append(
    makeButton(STRINGS.tourClose, '', () => {
      dialog.close();
    }),
  );
  dialog.append(title, about, list, buttons);
  dialog.addEventListener('close', () => {
    dialog.remove();
  });
  window.document.body.append(dialog);
  dialog.showModal();
  const marked = shown === undefined ? null : list.querySelector(`li[data-tour="${shown}"]`);
  marked?.classList.add('chosen');
  (marked ?? list).querySelector('button')?.focus();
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
