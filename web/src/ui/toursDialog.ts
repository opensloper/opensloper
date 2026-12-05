// Help > Tours… on the web (issue #292), as Sloper.UI.ToursDialog on the
// desktop: the bundled tours, each with its title, description and number
// of steps, and Start. The tours are the files in data/tours, which the
// build copies into the app's tours folder; the engine reads and checks
// them (editor_tour_list), so a tour that fails is not offered.
import type { PatternDocument } from '../document/patternDocument.ts';
import { isRecord, numberField, stringField } from '../engine/replies.ts';
import { STRINGS } from './strings.ts';

// The bundled tours, by file name without .tour.json, in the order offered
export const BUNDLED_TOURS: readonly string[] = ['tote-bag', 'card-wallet'];

export interface TourEntry {
  name: string;
  title: string;
  description: string;
  steps: number;
  text: string;
}

// The bundled tours the engine can run, read from beside the app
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
  const answer = await document.read('editor_tour_list', { texts });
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
    });
  }
  return entries;
}

// The Tours dialog; Start closes it and gives the tour chosen
export function showToursDialog(tours: readonly TourEntry[], start: (tour: TourEntry) => void): void {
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
    steps.textContent = STRINGS.toursSteps(tour.steps);
    text.append(name, description, steps);
    const startButton = make('button');
    startButton.type = 'button';
    startButton.textContent = STRINGS.tourStart;
    startButton.addEventListener('click', () => {
      dialog.close();
      start(tour);
    });
    item.append(text, startButton);
    list.append(item);
  }
  if (tours.length === 0) {
    const none = make('li');
    none.textContent = STRINGS.toursNone;
    list.append(none);
  }
  const buttons = make('div');
  buttons.className = 'tours-buttons';
  const close = make('button');
  close.type = 'button';
  close.textContent = STRINGS.tourClose;
  close.addEventListener('click', () => {
    dialog.close();
  });
  buttons.append(close);
  dialog.append(title, about, list, buttons);
  dialog.addEventListener('close', () => {
    dialog.remove();
  });
  window.document.body.append(dialog);
  dialog.showModal();
  list.querySelector('button')?.focus();
}
