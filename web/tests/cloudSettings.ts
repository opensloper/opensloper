// The user's settings from the host (issue #485), against the stand-in
// server (fakeCloud.ts): with `settings` in storage.json, a signed-in user's
// unit, grid step and role colour show in Design and the unit in
// Measurements, and Publish reads them for its calibration. Without it, or
// signed out, refused, malformed, too long, never answered or endless, the
// defaults, with no error, so a stalled host never keeps an app from opening. The Drape
// viewer never asks, and no app sends settings back.
import assert from 'node:assert/strict';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import {
  launchBrowser,
  openExample,
  serveApp,
  TIMEOUT_MS,
  waitForData,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const RED = '#ff0000';
const USER_SETTINGS = JSON.stringify({
  measureUnit: 'in',
  roleStyles: { construction: { color: RED, width: 3 } },
});
// The user's settings with more after them than the app reads
const TOO_LONG = JSON.stringify({ measureUnit: 'in', notes: 'x'.repeat(300 * 1024) });
// A grid step far wider than the default, in the default unit
const WIDE_GRID = JSON.stringify({ gridSteps: { mm: 50 } });
// The canvas's paper, as PAPER in patternPainter.ts
const PAPER = [252, 251, 248];
const EXAMPLE = 'bodice-block/bodice-buttons.sloper';
// Dark pixels that show the example is drawn
const MIN_DRAWN = 1000;

const cloud = new FakeCloud();
const design = await serveApp({ handle: cloud.handle });
const measurements = await serveApp({ root: 'out/measurements', handle: cloud.handle });
const drape = await serveApp({ root: 'out/drape', handle: cloud.handle });
const publish = await serveApp({ root: 'out/publish', handle: cloud.handle });
const browser = await launchBrowser();
const watched: string[][] = [];

async function visit(port: number): Promise<Page> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  await page.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(page, 'ready', 'true');
  return page;
}

// The canvas's pixels that are pure red, and those off the paper: on an
// empty canvas, the grid's lines
async function canvasPixels(page: Page): Promise<{ red: number; marked: number }> {
  return page.$eval(
    '#canvas',
    (canvas, paper) => {
      if (!(canvas instanceof HTMLCanvasElement)) {
        return { red: 0, marked: 0 };
      }
      const context = canvas.getContext('2d');
      if (context === null) {
        return { red: 0, marked: 0 };
      }
      const all = context.getImageData(0, 0, canvas.width, canvas.height).data;
      let red = 0;
      for (let index = 0; index < all.length; index += 4) {
        if (all[index] === 255 && all[index + 1] === 0 && all[index + 2] === 0) {
          red += 1;
        }
      }
      let marked = 0;
      for (let index = 0; index < all.length; index += 4) {
        if (all[index] !== paper[0] || all[index + 1] !== paper[1] || all[index + 2] !== paper[2]) {
          marked += 1;
        }
      }
      return { red, marked };
    },
    PAPER,
  );
}

// Two frames, so the canvas has drawn what changed
async function nextFrames(page: Page): Promise<void> {
  await page.evaluate(
    async () =>
      new Promise<void>((resolve) => {
        requestAnimationFrame(() => {
          requestAnimationFrame(() => {
            resolve();
          });
        });
      }),
  );
}

// Waits for the pattern's ink: pixels far darker than the paper and grid
async function waitForDrawn(page: Page): Promise<void> {
  await page.waitForFunction(
    (least: number) => {
      const canvas = document.querySelector('#canvas');
      if (!(canvas instanceof HTMLCanvasElement)) {
        return false;
      }
      const data = canvas.getContext('2d')?.getImageData(0, 0, canvas.width, canvas.height).data ?? [];
      let dark = 0;
      for (let index = 0; index < data.length; index += 4) {
        if ((data[index] ?? 255) + (data[index + 1] ?? 255) + (data[index + 2] ?? 255) < 450) {
          dark += 1;
        }
      }
      return dark > least;
    },
    { timeout: TIMEOUT_MS },
    MIN_DRAWN,
  );
}

async function rulerUnit(page: Page): Promise<string> {
  return page.$eval('.ruler-corner', (corner) => corner.textContent);
}

async function showIn(page: Page): Promise<string> {
  return page.$eval('#show-in', (box) => (box instanceof HTMLSelectElement ? box.value : ''));
}

// Design and Measurements as they start, and the example drawn
async function look(): Promise<{ unit: string; showIn: string; red: number; grid: number }> {
  const page = await visit(design.port);
  await nextFrames(page);
  const unit = await rulerUnit(page);
  const grid = (await canvasPixels(page)).marked;
  await openExample(page, EXAMPLE);
  await waitForStatus(page, 'Measurements from bodice.slm');
  await waitForDrawn(page);
  const { red } = await canvasPixels(page);
  await page.close();
  const sets = await visit(measurements.port);
  const shown = await showIn(sets);
  await sets.close();
  return { unit, showIn: shown, red, grid };
}

try {
  // No settings in storage.json: the defaults, and nothing asked
  const plain = await look();
  assert.deepEqual({ unit: plain.unit, showIn: plain.showIn, red: plain.red }, { unit: 'mm', showIn: 'mm', red: 0 });
  assert.equal(cloud.requests.filter((request) => request.endsWith(' settings')).length, 0, 'not asked');

  // The user's settings
  cloud.settings = USER_SETTINGS;
  const mine = await look();
  assert.equal(mine.unit, 'in', 'the empty pattern in the unit chosen');
  assert.equal(mine.showIn, 'in', 'Show in at the unit chosen');
  assert.ok(mine.red > 0, 'construction lines in the colour chosen');

  // Publish asks too, as it prints with the calibration (the engine's tests
  // check the print)
  const before = cloud.requests.length;
  const layouts = await visit(publish.port);
  await layouts.close();
  assert.deepEqual(
    cloud.requests.slice(before).filter((request) => request.endsWith(' settings')),
    ['GET settings'],
    'Publish',
  );

  // The user's grid step
  cloud.settings = WIDE_GRID;
  const wide = await look();
  assert.ok(wide.grid < plain.grid, `a wider grid: ${String(wide.grid)} against ${String(plain.grid)}`);

  // Signed out, refused or malformed: the defaults
  for (const [what, change] of [
    ['signed out', (): void => void (cloud.signedIn = false)],
    ['refused', (): void => void (cloud.settingsStatus = 500)],
    ['malformed', (): void => void (cloud.settings = '{"measureUnit": "in", ')],
    ['out of range', (): void => void (cloud.settings = '{"measureUnit": "furlong", "gridSteps": {"mm": -5}}')],
    ['too long', (): void => void (cloud.settings = TOO_LONG)],
    ['never answered', (): void => void (cloud.settingsAnswer = 'never')],
    ['endless', (): void => void (cloud.settingsAnswer = 'endless')],
  ] as const) {
    cloud.signedIn = true;
    cloud.settingsStatus = 200;
    cloud.settingsAnswer = 'once';
    cloud.settings = USER_SETTINGS;
    change();
    // Each in turn, as they share the stand-in
    // oxlint-disable-next-line no-await-in-loop
    const got = await look();
    assert.deepEqual(
      { unit: got.unit, showIn: got.showIn, red: got.red, grid: got.grid },
      { unit: 'mm', showIn: 'mm', red: 0, grid: plain.grid },
      what,
    );
  }
  cloud.signedIn = true;
  cloud.settingsStatus = 200;
  cloud.settingsAnswer = 'once';
  cloud.settings = USER_SETTINGS;

  // The Drape viewer never asks
  const asked = cloud.requests.length;
  const viewer = await visit(drape.port);
  await viewer.close();
  assert.equal(
    cloud.requests.slice(asked).filter((request) => request.endsWith(' settings')).length,
    0,
    'the Drape viewer',
  );

  // Settings are only read
  const sent = cloud.requests.filter((request) => request.endsWith(' settings') && !request.startsWith('GET '));
  assert.deepEqual(sent, [], 'nothing sent back');

  // The browser notes the refused answers itself; nothing else went wrong
  const problems = watched.flat().filter((problem) => !problem.includes('Failed to load resource'));
  assert.deepEqual(problems, []);
  console.log('cloud settings: ok');
} finally {
  await browser.close();
  design.close();
  measurements.close();
  drape.close();
  publish.close();
}
