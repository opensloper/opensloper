// Drives All Sizes in the built design app in headless Chromium: opens the
// T-shirt with its size table, turns the button on, and checks that the other
// sizes are drawn, go when it is turned off, follow another size and an edit,
// and that a piece that fails at another size is listed and selected from the
// Problems tab. SCREENSHOT, a file name without .png, keeps a picture.
import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { isRecord, numbersField, recordsField } from '../src/engine/replies.ts';
import {
  bodyData,
  launchBrowser,
  openExample,
  serveApp,
  TIMEOUT_MS,
  waitForData,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const TOGGLE = '#toolbar button[aria-pressed][title^="Draw the pattern at every size"]';
// The last size's colour, as SizeColour in Sloper.Editor.AllSizes, and the
// first's, which shows once another size is chosen
const LAST_SIZE = [205, 110, 0];
const FIRST_SIZE = [120, 60, 170];
// Near enough, as lines are smoothed
const COLOUR_TOLERANCE = 30;
// Pixels in a size's colour when its lines show: the key alone has fewer
const MIN_LINE_PIXELS = 200;
// Size 14's place in the table
const SIZE_14 = 3;
// Longer than the canvas waits after a change before it asks again
const PAUSE_MS = 400;
const SIZE_TABLE = '../docs/examples/measurements/size-table.slm';

async function pixelsOf(page: Page, colour: number[]): Promise<number> {
  return page.$eval(
    '#canvas',
    (canvas, wanted, tolerance) => {
      const context = canvas instanceof HTMLCanvasElement ? canvas.getContext('2d') : null;
      if (context === null) {
        return 0;
      }
      const { data } = context.getImageData(0, 0, context.canvas.width, context.canvas.height);
      let count = 0;
      for (let index = 0; index < data.length; index += 4) {
        if ([0, 1, 2].every((channel) => Math.abs((data[index + channel] ?? 0) - (wanted[channel] ?? 0)) < tolerance)) {
          count++;
        }
      }
      return count;
    },
    colour,
    COLOUR_TOLERANCE,
  );
}

// Waits until the size's lines show, or are gone
async function waitForLines(page: Page, colour: number[], shown: boolean): Promise<void> {
  const until = Date.now() + TIMEOUT_MS;
  let count = -1;
  while (Date.now() < until) {
    // oxlint-disable-next-line no-await-in-loop
    count = await pixelsOf(page, colour);
    if (shown ? count > MIN_LINE_PIXELS : count === 0) {
      return;
    }
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  assert.fail(`lines ${shown ? 'missing' : 'still there'}: ${String(count)} pixels of ${String(colour)}`);
}

// How often the page has asked the engine for every size
async function askedFor(page: Page): Promise<number> {
  return Number(await bodyData(page, 'allSizesCalls'));
}

async function waitForAsked(page: Page, times: number): Promise<void> {
  await waitForData(page, 'allSizesCalls', String(times));
}

async function keepPicture(page: Page, name: string): Promise<void> {
  if ((process.env.SCREENSHOT ?? '') !== '') {
    await page.screenshot({ path: `${process.env.SCREENSHOT ?? ''}-${name}.png` });
  }
}

const { port, close } = await serveApp();
const browser = await launchBrowser();
const folder = await mkdtemp(join(tmpdir(), 'opensloper-'));
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  const problems = watchProblems(page);
  await page.evaluateOnNewDocument(() => {
    const original: unknown = Reflect.get(Worker.prototype, 'postMessage');
    if (typeof original !== 'function') {
      return;
    }
    Object.defineProperty(Worker.prototype, 'postMessage', {
      value: function (this: Worker, ...args: unknown[]): unknown {
        if (JSON.stringify(args[0]).includes('editor_all_sizes')) {
          document.body.dataset.allSizesCalls = String(Number(document.body.dataset.allSizesCalls ?? '0') + 1);
        }
        return Reflect.apply(original, this, args);
      },
    });
  });
  await page.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(page, 'ready', 'true');
  assert.ok(await page.$eval(TOGGLE, (button) => button.matches(':disabled')), 'nothing to show without a size table');

  await openExample(page, 't-shirt/t-shirt.sloper');
  await page.waitForSelector(`${TOGGLE}:enabled`, { timeout: TIMEOUT_MS });
  assert.equal(await pixelsOf(page, LAST_SIZE), 0, 'off at first');
  const began = Date.now();
  await page.click(TOGGLE);
  await waitForLines(page, LAST_SIZE, true);
  const took = Date.now() - began;
  assert.equal(await page.$eval(TOGGLE, (button) => button.getAttribute('aria-pressed')), 'true', 'stays pressed');
  await keepPicture(page, 'on');

  // Another size: the first is now one of the others
  await page.click('.side-column [data-tab="measurements"]');
  await page.waitForSelector('#measurement-size option[value="12"]', { timeout: TIMEOUT_MS });
  await page.select('#measurement-size', '12');
  await waitForLines(page, FIRST_SIZE, true);

  // An edit brings them again once; a drag only after it is let go
  const canvas = await (await page.$('#canvas'))?.boundingBox();
  assert.ok(canvas !== null && canvas !== undefined, 'the canvas');
  const spot = { x: canvas.x + 60, y: canvas.y + canvas.height - 60 };
  await new Promise((resolve) => setTimeout(resolve, PAUSE_MS));
  const asked = await askedFor(page);
  await page.click('#tools button[title^="Point ("]');
  await page.mouse.move(spot.x, spot.y);
  await new Promise((resolve) => setTimeout(resolve, 100));
  await page.mouse.click(spot.x, spot.y);
  await waitForData(page, 'undo', 'Add point');
  await waitForAsked(page, asked + 1);
  await page.click('#tools button[title^="Select ("]');
  await page.mouse.move(spot.x, spot.y);
  await page.mouse.down();
  await page.mouse.move(spot.x + 30, spot.y - 20, { steps: 5 });
  await new Promise((resolve) => setTimeout(resolve, PAUSE_MS));
  await page.mouse.move(spot.x + 40, spot.y - 30, { steps: 5 });
  await new Promise((resolve) => setTimeout(resolve, PAUSE_MS));
  assert.equal(await askedFor(page), asked + 1, 'not during the drag');
  await page.mouse.up();
  await waitForData(page, 'undo', 'Move point');
  await waitForAsked(page, asked + 2);

  // A size without a value the sleeve needs: listed, and chosen from there
  const table: unknown = JSON.parse(await readFile(SIZE_TABLE, 'utf8'));
  assert.ok(isRecord(table), 'the size table');
  for (const measurement of recordsField(table, 'measurements')) {
    if (measurement.key === 'upper_arm_circumference') {
      const values = numbersField(measurement, 'values') ?? [];
      measurement.values = values.map((value, index) => (index === SIZE_14 ? null : value));
    }
  }
  const broken = join(folder, 'broken.slm');
  await writeFile(broken, JSON.stringify(table));
  const input = await page.$('input#measurements-input');
  assert.ok(input !== null, 'the measurements input');
  await input.uploadFile(broken);
  await waitForStatus(page, 'Measurements from broken.slm');
  await page.click('.side-column [data-tab="problems"]');
  const failing = 'Sleeve at size 14: @upper_arm_circumference has no value for size 14';
  await page.waitForFunction(
    (text) => [...document.querySelectorAll('.problems-list li')].some((row) => row.textContent === text),
    { timeout: TIMEOUT_MS },
    failing,
  );
  await page.click('.problems-list li');
  await page.waitForFunction(() => (document.body.dataset.selection ?? '') !== '', { timeout: TIMEOUT_MS });
  await keepPicture(page, 'problem');

  // Turned off, its problems go too
  await page.click(TOGGLE);
  await waitForLines(page, LAST_SIZE, false);
  assert.equal(await page.$('.problems-list li'), null, 'no problems of other sizes while they are off');
  assert.equal(await bodyData(page, 'undo'), 'Move point', 'no undo step');

  assert.deepEqual(problems, [], 'no errors on the page');
  process.stdout.write(
    `All Sizes: drew the T-shirt's other sizes ${String(took)} ms after the click, followed another size, an edit and a drag, ` +
      `listed the sleeve that fails at one and selected it, and went when turned off\n`,
  );
} finally {
  await browser.close();
  close();
  await rm(folder, { recursive: true, force: true });
}
