// Makes the pictures the bundled tours name, for their tutorial pages (issue
// #337): drives the built design app (out/design) in headless Chromium
// through each tour, in one window size, with Show me at full speed, and at
// each step with a picture saves the part of the window the Tour panel
// frames, as docs/tutorials/images/IMAGE, with the panel itself hidden. The tours are served from
// data/tours, so they are the ones just written from their pages.
// opensloper-make.sh docs --pictures runs it; CHROMIUM overrides the
// browser path. Run from web/.
import { readdirSync, readFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { launchBrowser, serveApp, TIMEOUT_MS, waitForData, watchProblems } from '../tests/browser.ts';

const TOURS = join('..', 'data', 'tours');
const IMAGES = join('..', 'docs', 'tutorials', 'images');
const TOUR_EXTENSION = '.tour.json';
// The window the pictures are taken in, in CSS pixels
const WIDTH = 1280;
const HEIGHT = 800;
// Show me's speed, as the Tour panel keeps it: the fastest
const SPEED_KEY = 'opensloper-tour-speed';
const FULL_SPEED = '100';
// A picture's file name, as the tour file allows it: never a path
const IMAGE_NAME = /^[A-Za-z0-9-]+\.png$/u;
// How long a picture's frame must stay the same before it is taken: the
// canvas moves to show the drawing as a step begins
const STILL_MS = 600;

const NEXT = '.tour-buttons button.default';
const SHOW_ME = '.tour-buttons button:nth-last-child(2)';

interface Picture {
  image: string;
  when: string;
}

interface Frame {
  image: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

// Each step's picture, by step, from the tour file; undefined for none
function picturesOf(name: string): (Picture | undefined)[] {
  const tour: unknown = JSON.parse(readFileSync(join(TOURS, name + TOUR_EXTENSION), 'utf8'));
  const steps: unknown[] =
    typeof tour === 'object' && tour !== null && 'steps' in tour && Array.isArray(tour.steps) ? tour.steps : [];
  return steps.map((step) => {
    if (typeof step !== 'object' || step === null || !('picture' in step)) {
      return undefined;
    }
    const picture = step.picture;
    if (typeof picture !== 'object' || picture === null || !('image' in picture)) {
      return undefined;
    }
    const image = String(picture.image);
    if (!IMAGE_NAME.test(image)) {
      throw new Error(`${name}: not a picture's name: ${image}`);
    }
    const when = 'when' in picture && picture.when === 'done' ? 'done' : 'start';
    return { image, when };
  });
}

async function canClick(page: Page, selector: string): Promise<boolean> {
  return page.$eval(
    selector,
    (control) => control instanceof HTMLButtonElement && !control.disabled && control.hidden === false,
  );
}

async function waitForButton(page: Page, selector: string): Promise<void> {
  await page.waitForFunction(
    (wanted: string) => {
      const control = document.querySelector(wanted);
      return control instanceof HTMLButtonElement && !control.disabled && control.hidden === false;
    },
    { timeout: TIMEOUT_MS },
    selector,
  );
}

function parseFrame(text: string): Frame {
  const frame: unknown = JSON.parse(text);
  if (typeof frame !== 'object' || frame === null) {
    throw new Error(`not a frame: ${text}`);
  }
  const value = (key: string): number => {
    const found: unknown = Reflect.get(frame, key);
    if (typeof found !== 'number') {
      throw new TypeError(`not a frame: ${text}`);
    }
    return found;
  };
  return {
    image: String(Reflect.get(frame, 'image')),
    x: value('x'),
    y: value('y'),
    width: value('width'),
    height: value('height'),
  };
}

// The frame the Tour panel gives for the picture, once it has stayed the
// same for STILL_MS
async function stillFrame(page: Page, image: string): Promise<Frame> {
  let last = '';
  for (;;) {
    // oxlint-disable-next-line no-await-in-loop
    await page.waitForFunction(
      (wanted: string) => {
        const text = document.body.dataset.tourPicture;
        if (text === undefined) {
          return false;
        }
        const frame: unknown = JSON.parse(text);
        return typeof frame === 'object' && frame !== null && 'image' in frame && frame.image === wanted;
      },
      { timeout: TIMEOUT_MS },
      image,
    );
    // oxlint-disable-next-line no-await-in-loop
    const shown = await page.$eval('body', (body) => body.dataset.tourPicture ?? '');
    if (shown === last) {
      return parseFrame(shown);
    }
    last = shown;
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, STILL_MS));
  }
}

// The Tour panel hidden, or shown again: a picture shows the app with only
// the bubble. The window is told it changed, so the bubble and the frame follow
async function hidePanel(page: Page, hidden: boolean): Promise<void> {
  await page.evaluate((hide: boolean) => {
    const id = 'picture-hides-panel';
    if (hide) {
      const style = document.createElement('style');
      style.id = id;
      style.textContent = '.tour-panel { display: none !important; }';
      document.head.append(style);
    } else {
      document.getElementById(id)?.remove();
    }
    window.dispatchEvent(new Event('resize'));
  }, hidden);
}

async function take(page: Page, image: string): Promise<void> {
  await page.evaluate(async () => document.fonts.ready);
  await hidePanel(page, true);
  try {
    await shoot(page, image);
  } finally {
    await hidePanel(page, false);
  }
}

async function shoot(page: Page, image: string): Promise<void> {
  const frame = await stillFrame(page, image);
  const path = join(IMAGES, image);
  await page.screenshot({
    path,
    clip: { x: frame.x, y: frame.y, width: frame.width, height: frame.height },
  });
  console.log(`${path}: ${String(frame.width)} × ${String(frame.height)}`);
}

// Clicks Show me when the step has one not done yet, and waits for Next or the end
async function showMe(page: Page, last: boolean): Promise<void> {
  if (await canClick(page, SHOW_ME)) {
    await page.click(SHOW_ME);
  }
  if (!last) {
    await waitForButton(page, NEXT);
  }
  // Show me's pointer gone
  await page.waitForFunction(() => document.querySelector('.tour-pointer')?.hasAttribute('hidden') === true, {
    timeout: TIMEOUT_MS,
  });
}

// Runs the tour from its first step to its last, taking its pictures
async function runTour(page: Page, name: string): Promise<void> {
  const pictures = picturesOf(name);
  const item = await page.$eval('#help-box', (box) =>
    box instanceof HTMLSelectElement ? ([...box.options].find((option) => option.text === 'Tours…')?.value ?? '') : '',
  );
  await page.select('#help-box', item);
  await page.waitForSelector(`dialog.tours-dialog[open] option[data-tour="${name}"]`, { timeout: TIMEOUT_MS });
  await page.select('dialog.tours-dialog .tours-list', name);
  await page.click('dialog.tours-dialog button[data-action="start"]');
  for (const [index, picture] of pictures.entries()) {
    const last = index === pictures.length - 1;
    // oxlint-disable-next-line no-await-in-loop
    await page.waitForFunction(
      (step: string) => document.querySelector('.tour-heading')?.textContent.includes(step) === true,
      { timeout: TIMEOUT_MS },
      `Step ${String(index + 1)} of ${String(pictures.length)}`,
    );
    if (picture?.when === 'start') {
      // oxlint-disable-next-line no-await-in-loop
      await take(page, picture.image);
    }
    if (last && picture?.when !== 'done') {
      break;
    }
    // The buttons wait while the step changes
    // oxlint-disable-next-line no-await-in-loop
    await page.waitForFunction(
      (selectors: string[]) =>
        selectors.some((selector) => {
          const control = document.querySelector(selector);
          return control instanceof HTMLButtonElement && !control.disabled && control.hidden === false;
        }),
      { timeout: TIMEOUT_MS },
      [NEXT, SHOW_ME],
    );
    // oxlint-disable-next-line no-await-in-loop
    await showMe(page, last);
    if (picture?.when === 'done') {
      // oxlint-disable-next-line no-await-in-loop
      await take(page, picture.image);
    }
    if (!last) {
      // oxlint-disable-next-line no-await-in-loop
      await page.click(NEXT);
    }
  }
}

const tours = readdirSync(TOURS)
  .filter((file) => file.endsWith(TOUR_EXTENSION))
  .map((file) => basename(file, TOUR_EXTENSION));
const { port, close } = await serveApp({
  // The tours as just written, not as the last web build copied them
  alter: (file, data) => (file.startsWith('tours/') ? readFileSync(join(TOURS, basename(file))) : data),
});
const browser = await launchBrowser();
let failed = false;
try {
  for (const name of tours.filter((tour) => picturesOf(tour).some((picture) => picture !== undefined))) {
    // A page each, so no tour asks to drop the last one's pattern
    // oxlint-disable-next-line no-await-in-loop
    const page = await browser.newPage();
    const problems = watchProblems(page);
    // oxlint-disable-next-line no-await-in-loop
    await page.setViewport({ width: WIDTH, height: HEIGHT });
    // oxlint-disable-next-line no-await-in-loop
    await page.evaluateOnNewDocument(
      (key: string, speed: string) => {
        window.localStorage.setItem(key, speed);
      },
      SPEED_KEY,
      FULL_SPEED,
    );
    // oxlint-disable-next-line no-await-in-loop
    await page.goto(`http://127.0.0.1:${String(port)}/`);
    // oxlint-disable-next-line no-await-in-loop
    await waitForData(page, 'ready', 'true');
    // oxlint-disable-next-line no-await-in-loop
    await runTour(page, name);
    if (problems.length > 0) {
      console.error(`${name}:\n${problems.join('\n')}`);
      failed = true;
    }
    // oxlint-disable-next-line no-await-in-loop
    await page.close();
  }
} finally {
  await browser.close();
  close();
}
if (failed) {
  process.exit(1);
}
