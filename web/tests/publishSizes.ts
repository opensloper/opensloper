// Drives a nest in the built Publish app in headless Chromium: opens the
// example layout of the T-shirt in every size, then lays the
// T-shirt out at sizes of its size table with Sizes…, and checks that the
// preview draws them in their colours, that the size then chooses the main
// one, that Materials has a row for each, that Output shows their seam lines,
// that the PDF names them, and that one size, a cancel and Undo do what they
// should. SCREENSHOT, a file name without .png, keeps a picture.
import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import {
  launchBrowser,
  openExample,
  serveApp,
  waitForData,
  waitForNoProblems,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const PATTERN = '../docs/examples/t-shirt/t-shirt.sloper';
const SIZE_TABLE = '../docs/examples/measurements/size-table.slm';
// The first and last size's colours, as SizeColour in Sloper.Core.SizeStyles
const FIRST_SIZE = [120, 60, 170];
const LAST_SIZE = [205, 110, 0];
// Near enough, as lines are smoothed
const COLOUR_TOLERANCE = 30;
// Pixels in a size's colour when its lines show
const MIN_LINE_PIXELS = 100;
const DOWNLOAD_TRIES = 100;
const DOWNLOAD_PAUSE_MS = 50;

async function pixelsOf(page: Page, colour: number[]): Promise<number> {
  return page.$eval(
    '#preview',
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
  for (let attempt = 0; attempt < DOWNLOAD_TRIES; attempt += 1) {
    // oxlint-disable-next-line no-await-in-loop
    const count = await pixelsOf(page, colour);
    if (shown ? count >= MIN_LINE_PIXELS : count === 0) {
      return;
    }
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => {
      setTimeout(resolve, DOWNLOAD_PAUSE_MS);
    });
  }
  throw new Error(`lines in ${colour.join(', ')} ${shown ? 'not drawn' : 'still drawn'}`);
}

async function openTab(page: Page, key: string): Promise<void> {
  if ((await page.$(`.${key}:not([hidden])`)) === null || (await page.$('.side-page[hidden]')) !== null) {
    await page.click(`.side-column button[data-tab="${key}"]`);
  }
  await page.waitForSelector(`.${key}`, { visible: true });
}

async function clickCaption(page: Page, within: string, caption: string): Promise<void> {
  await page.waitForFunction(
    (selector, text) => {
      const button = [...document.querySelectorAll(`${selector} button`)].find((each) => each.textContent === text);
      if (button instanceof HTMLButtonElement && !button.disabled) {
        button.click();
        return true;
      }
      return false;
    },
    {},
    within,
    caption,
  );
}

async function openSizes(page: Page): Promise<void> {
  await clickCaption(page, '.patterns', 'Sizes…');
  await page.waitForSelector('dialog.sizes-dialog[open]');
}

async function ticks(page: Page): Promise<string[]> {
  return page.$$eval('.sizes-list input:checked', (boxes) =>
    boxes.map((box) => (box instanceof HTMLInputElement ? box.value : '')),
  );
}

async function closeSizes(page: Page, caption: string): Promise<void> {
  await clickCaption(page, '.sizes-dialog', caption);
  await page.waitForFunction(() => document.querySelector('.sizes-dialog') === null);
}

async function waitForCaption(page: Page, caption: string): Promise<void> {
  await page.waitForFunction((text) => document.querySelector('.patterns-list li')?.textContent === text, {}, caption);
}

async function mainSizes(page: Page): Promise<string[]> {
  return page.$$eval('.patterns select[name="size"] option', (options) => options.map((each) => each.textContent));
}

async function download(path: string): Promise<Buffer> {
  for (let attempt = 0; attempt < DOWNLOAD_TRIES; attempt += 1) {
    // oxlint-disable-next-line no-await-in-loop
    const bytes = await readFile(path).catch(() => undefined);
    if (bytes !== undefined && bytes.length > 0) {
      return bytes;
    }
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => {
      setTimeout(resolve, DOWNLOAD_PAUSE_MS);
    });
  }
  throw new Error(`${path} was not downloaded`);
}

const folder = await mkdtemp(join(tmpdir(), 'opensloper-publish-sizes-'));
const app = await serveApp({ root: 'out/publish' });
const browser = await launchBrowser();
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1400, height: 900 });
  await page.evaluateOnNewDocument(() => {
    for (const name of ['showOpenFilePicker', 'showSaveFilePicker', 'showDirectoryPicker']) {
      Object.defineProperty(window, name, { value: undefined });
    }
  });
  const problems = watchProblems(page);
  const session = await page.createCDPSession();
  await session.send('Browser.setDownloadBehavior', { behavior: 'allow', downloadPath: folder });
  await page.goto(`http://127.0.0.1:${String(app.port)}/`);
  await waitForData(page, 'ready', 'true');
  // The example layout is a nest of every size, and nothing overlaps
  await openExample(page, 't-shirt/t-shirt.slayout');
  await waitForLines(page, LAST_SIZE, true);
  await waitForNoProblems(page);
  await openTab(page, 'patterns');
  await waitForCaption(page, 't-shirt.sloper, sizes 8–16');
  const input = await page.$('input#open-input');
  assert.ok(input);
  await input.uploadFile(PATTERN, SIZE_TABLE);
  await waitForStatus(page, 'Started a layout for t-shirt.sloper');

  // One size: nothing to show seam lines of, and no size's colour
  await openTab(page, 'output');
  await page.waitForSelector('.output input[name="nestSeamLines"]:disabled');
  await openTab(page, 'patterns');
  await page.waitForSelector('.patterns select[name="size"]:enabled option[value="16"]');
  const oneSize = await page.$eval('.patterns-list li', (item) => item.textContent);
  assert.equal(await pixelsOf(page, LAST_SIZE), 0);

  // Cancel changes nothing
  await openSizes(page);
  assert.equal((await ticks(page)).length, 1, 'the one size ticked');
  await clickCaption(page, '.sizes-dialog', 'All');
  assert.deepEqual(await ticks(page), ['8', '10', '12', '14', '16']);
  await closeSizes(page, 'Cancel');
  await waitForCaption(page, oneSize);

  // Three sizes, each in its colour
  await openSizes(page);
  await clickCaption(page, '.sizes-dialog', 'None');
  for (const size of ['8', '12', '16']) {
    // oxlint-disable-next-line no-await-in-loop
    await page.click(`.sizes-list input[value="${size}"]`);
  }
  await closeSizes(page, 'OK');
  await page.waitForFunction(() => document.querySelector('.patterns-list li')?.textContent?.includes(', sizes '));
  await waitForLines(page, FIRST_SIZE, true);
  await waitForLines(page, LAST_SIZE, true);
  assert.deepEqual(await mainSizes(page), ['8', '12', '16'], 'the main size is one of them');
  await page.select('.patterns select[name="size"]', '16');
  await page.waitForFunction(() => {
    const box = document.querySelector('.patterns select[name="size"]');
    return box instanceof HTMLSelectElement && box.value === '16';
  });

  // The amount for each size
  await openTab(page, 'materials');
  await page.waitForFunction(() => document.querySelectorAll('.needs-table tbody tr').length === 3);
  assert.deepEqual(
    await page.$$eval('.needs-table tbody tr td:first-child', (cells) => cells.map((cell) => cell.textContent)),
    ['Jersey, size 8', 'Jersey, size 12', 'Jersey, size 16'],
  );

  // More is drawn with their seam lines
  const before = await pixelsOf(page, LAST_SIZE);
  await openTab(page, 'output');
  await page.waitForSelector('.output input[name="nestSeamLines"]:enabled');
  await page.click('.output input[name="nestSeamLines"]');
  let after = before;
  for (let attempt = 0; attempt < DOWNLOAD_TRIES && after <= before; attempt += 1) {
    // oxlint-disable-next-line no-await-in-loop
    after = await pixelsOf(page, LAST_SIZE);
  }
  assert.ok(after > before, 'seam lines drawn');
  const picture = process.env.SCREENSHOT;
  if (picture !== undefined) {
    await page.screenshot({ path: `${picture}.png` });
  }

  await clickCaption(page, '.output', 'Export PDF');
  const pdf = (await download(join(folder, 't-shirt.pdf'))).toString('latin1');
  assert.ok(pdf.startsWith('%PDF'));
  assert.equal(pdf.split('/Type /OCG').length - 1, 3, 'a layer for each size');

  // One size is a single size again, and Undo brings the nest back
  await openTab(page, 'patterns');
  await openSizes(page);
  assert.deepEqual(await ticks(page), ['8', '12', '16']);
  await clickCaption(page, '.sizes-dialog', 'None');
  await page.click('.sizes-list input[value="12"]');
  await closeSizes(page, 'OK');
  await waitForCaption(page, 't-shirt.sloper, size 12');
  await waitForLines(page, LAST_SIZE, false);
  assert.deepEqual(await mainSizes(page), ['8', '10', '12', '14', '16'], 'every size again');
  await page.click('#toolbar button[title^="Undo "]:enabled');
  await page.waitForFunction(() => document.querySelector('.patterns-list li')?.textContent?.includes(', sizes '));
  await waitForLines(page, LAST_SIZE, true);

  assert.deepEqual(problems, [], 'no errors in the page');
  process.stdout.write('A nest in the Publish app: sizes, preview, materials, seam lines, PDF and undo work\n');
} finally {
  await browser.close();
  app.close();
  await rm(folder, { recursive: true, force: true });
}
