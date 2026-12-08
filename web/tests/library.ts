// The apps with a library on a storage server the host offers (issue #331),
// against a stand-in server (fakeLibrary.ts) that serves storage.json beside
// each app. In the design app: Open asks to sign in, then opens a pattern
// from the library and finds its measurement file beside it; Save writes a
// new version; a change made elsewhere is not overwritten; Save as names a
// new file and replaces one the user agrees to; the Measurements tab saves
// the set to the library and says when it changed elsewhere; a save while
// signed out says so; On this computer… opens a file on the machine; work in
// progress comes back with its library file. In Publish, a layout opens with
// the pattern and set it names found in the library, and in Measurements a
// set opens and saves. Where the browser has no File System Access, On this
// computer… uploads.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeLibrary } from './fakeLibrary.ts';
import {
  launchBrowser,
  pressWithMod,
  queuePicks,
  serveApp,
  standInPickers,
  TIMEOUT_MS,
  waitForData,
  waitForStatus,
  watchProblems,
  writeOpfs,
} from './browser.ts';

const PATTERNS = '../tests/patterns';
const EXAMPLES = '../docs/examples';
const PATTERN = 'skirt/skirt-pieces.sloper';
const SET = 'skirt/skirt-small.slm';
// How long a page is given to offer work left over that it should not, in ms
const IDLE_MS = 1000;

async function clickToolbar(page: Page, hint: string): Promise<void> {
  await page.click(`#toolbar button[title^="${hint}"]`);
}

// Points go along the canvas's top, each well clear of the last, so none snaps to another
let pointsAdded = 0;

async function addPoint(page: Page): Promise<void> {
  const canvas = await page.$('#canvas');
  const box = await canvas?.boundingBox();
  assert.ok(box !== null && box !== undefined, 'the canvas has a place');
  await page.keyboard.press('p');
  const x = box.x + 30 + 40 * (pointsAdded % 12);
  const y = box.y + 30 + 40 * Math.floor(pointsAdded / 12);
  pointsAdded += 1;
  await page.mouse.move(x, y);
  await page.mouse.click(x, y);
  await waitForData(page, 'modified', 'true');
}

async function waitForDialog(page: Page): Promise<void> {
  await page.waitForSelector('.library-dialog[open]', { timeout: TIMEOUT_MS });
}

// Opens a file in the dialog by the folders to it, then its path
async function openInDialog(page: Page, folders: string[], path: string): Promise<void> {
  for (const folder of folders) {
    // oxlint-disable-next-line no-await-in-loop
    await page.waitForSelector(`.library-list li[data-folder="${folder}"]`, { timeout: TIMEOUT_MS });
    // oxlint-disable-next-line no-await-in-loop
    await page.click(`.library-list li[data-folder="${folder}"]`);
  }
  const item = `.library-list li[data-path="${path}"]`;
  await page.waitForSelector(item, { timeout: TIMEOUT_MS });
  await page.click(item, { count: 2 });
}

async function waitFor(check: () => boolean, what: string): Promise<void> {
  for (let tries = 0; tries < 100; tries++) {
    if (check()) {
      return;
    }
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  assert.fail(`waiting for ${what}`);
}

const library = new FakeLibrary();
const pattern = await readFile(join(PATTERNS, 'skirt-pieces.sloper'), 'utf8');
library.write(PATTERN, pattern);
library.write(SET, await readFile(join(PATTERNS, 'skirt-small.slm'), 'utf8'));
library.write(
  'examples/circle-skirt/circle-skirt.slayout',
  await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8'),
);
library.write(
  'examples/circle-skirt/circle-skirt.sloper',
  await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8'),
);
library.write(
  'examples/measurements/size-table.slm',
  await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8'),
);
library.signedIn = false;

const design = await serveApp({ handle: library.handle });
const publish = await serveApp({ root: 'out/publish', handle: library.handle });
const measurements = await serveApp({ root: 'out/measurements', handle: library.handle });
const browser = await launchBrowser();
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  const problems = watchProblems(page);
  await page.evaluateOnNewDocument(standInPickers);
  const address = `http://127.0.0.1:${String(design.port)}/`;
  await page.goto(address);
  await waitForData(page, 'ready', 'true');

  // Signed out, Open says how to sign in; signed in, it lists the library
  await clickToolbar(page, 'Open a pattern, with its measurement file if you have it');
  await waitForDialog(page);
  await page.waitForFunction(
    () =>
      document
        .querySelector('.library-status')
        ?.textContent.startsWith('Sign in to open and save files in Test Library'),
    { timeout: TIMEOUT_MS },
  );
  assert.equal(
    await page.$eval('.library-sign-in', (link) => link.getAttribute('href')),
    `http://127.0.0.1:${String(design.port)}/sign-in/?next=%2F`,
    'sign in comes back to the app',
  );
  library.signedIn = true;
  await page.click('.library-retry');
  await page.waitForFunction(
    () => document.querySelector('.library-status')?.textContent === 'Signed in as tester@example.com',
    { timeout: TIMEOUT_MS },
  );
  // Only patterns are offered, in their folders
  await openInDialog(page, ['skirt'], PATTERN);
  await waitForStatus(page, 'Measurements from skirt-small.slm');
  assert.equal(await page.title(), 'skirt-pieces.sloper — OpenSloper', 'the title');

  // Save writes a new version from the one opened
  await addPoint(page);
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved skirt-pieces.sloper');
  assert.equal(library.versions(PATTERN), 2, 'a new version');
  assert.notEqual(library.read(PATTERN), pattern, 'with the change');

  // A change made elsewhere is not overwritten
  const elsewhere = library.read(PATTERN) ?? '';
  library.write(PATTERN, elsewhere);
  await addPoint(page);
  await pressWithMod(page, 's');
  await waitForStatus(page, 'skirt-pieces.sloper has changed since it was opened');
  assert.equal(library.versions(PATTERN), 3, 'nothing written over it');

  // Save as names a new file, in a new folder, and saves to it after
  await clickToolbar(page, 'Save the pattern to another file');
  await waitForDialog(page);
  await page.waitForSelector('#library-name:not([disabled])', { timeout: TIMEOUT_MS });
  await page.$eval('#library-name', (box) => {
    if (box instanceof HTMLInputElement) {
      box.value = '';
    }
  });
  await page.type('#library-name', 'copies/copy');
  await page.keyboard.press('Enter');
  await waitForStatus(page, 'Saved copy.sloper');
  assert.equal(await page.title(), 'copy.sloper — OpenSloper', 'the new name');
  assert.equal(library.versions('skirt/copies/copy.sloper'), 1, 'beside the pattern it came from');
  await addPoint(page);
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved copy.sloper');
  assert.equal(library.versions('skirt/copies/copy.sloper'), 2, 'saved to the new file');

  // Save as onto a file there replaces it once the user agrees, from its latest version
  await clickToolbar(page, 'Save the pattern to another file');
  await waitForDialog(page);
  await page.waitForSelector('.library-up:not([disabled])', { timeout: TIMEOUT_MS });
  await page.click('.library-up');
  await page.waitForSelector(`.library-list li[data-path="${PATTERN}"]`, { timeout: TIMEOUT_MS });
  await page.click(`.library-list li[data-path="${PATTERN}"]`);
  page.once('dialog', (dialog) => {
    assert.equal(dialog.message(), 'skirt-pieces.sloper is already there. Replace it?');
    void dialog.accept();
  });
  await page.click('.library-confirm');
  await waitForStatus(page, 'Saved skirt-pieces.sloper');
  assert.equal(library.versions(PATTERN), 4, 'replaced');

  // The Measurements tab saves the set to the library, and says when it changed elsewhere
  await page.click('.side-column [data-tab="measurements"]');
  await page.waitForFunction(() => document.querySelectorAll('.list-panel:not([hidden]) tbody tr').length > 0);
  const editMeasurement = async (value: string): Promise<void> => {
    await page.click('.list-panel:not([hidden]) tbody tr:first-child td:nth-child(2)');
    await page.keyboard.type(value);
    await page.keyboard.press('Enter');
    await page.waitForSelector('.list-panel:not([hidden]) tr.marked', { timeout: TIMEOUT_MS });
    await page.click('.list-panel:not([hidden]) .list-buttons button:nth-child(2)');
  };
  await editMeasurement('777.5');
  await waitFor(() => library.read(SET)?.includes('777.5') === true, 'the set saved to the library');
  library.write(SET, library.read(SET) ?? '');
  await editMeasurement('778.5');
  await waitForStatus(page, 'skirt-small.slm has changed since it was opened');
  assert.ok(library.read(SET)?.includes('778.5') !== true, 'the change elsewhere kept');

  // Signed out meanwhile, a save says so
  library.signedIn = false;
  await addPoint(page);
  await pressWithMod(page, 's');
  await waitForStatus(page, 'skirt-pieces.sloper was not saved: you are no longer signed in');
  library.signedIn = true;

  // Work in progress comes back with its library file, and saves to it
  await waitForData(page, 'workKept', 'true');
  const other = await browser.newPage();
  await other.setViewport({ width: 1200, height: 800 });
  const otherProblems = watchProblems(other);
  await other.evaluateOnNewDocument(standInPickers);
  await page.close();
  await other.goto(address);
  await waitForData(other, 'ready', 'true');
  await waitForStatus(other, 'Unsaved work on skirt-pieces.sloper');
  await other.click('#status button:first-of-type');
  await waitForStatus(other, 'Opened the unsaved work on skirt-pieces.sloper');
  await pressWithMod(other, 's');
  await waitForStatus(other, 'Saved skirt-pieces.sloper');
  assert.equal(library.versions(PATTERN), 5, 'saved to the library');
  await waitForData(other, 'workKept', 'false');

  // On this computer… opens a file on the machine instead
  await writeOpfs(other, 'mine/skirt-block.sloper', await readFile(join(PATTERNS, 'skirt-block.sloper'), 'utf8'));
  await queuePicks(other, 'mine/skirt-block.sloper');
  await clickToolbar(other, 'Open a pattern, with its measurement file if you have it');
  await waitForDialog(other);
  await other.click('.library-local');
  await other.waitForFunction(() => document.title === 'skirt-block.sloper — OpenSloper', { timeout: TIMEOUT_MS });
  await new Promise((resolve) => setTimeout(resolve, IDLE_MS));
  await other.close();

  // Publish: a layout opens with the pattern and set it names, found in the library
  const layoutPage = await browser.newPage();
  await layoutPage.setViewport({ width: 1200, height: 800 });
  const layoutProblems = watchProblems(layoutPage);
  await layoutPage.goto(`http://127.0.0.1:${String(publish.port)}/`);
  await waitForData(layoutPage, 'ready', 'true');
  await clickToolbar(
    layoutPage,
    'Open a layout with its patterns and measurement files, or patterns to start a layout',
  );
  await waitForDialog(layoutPage);
  await openInDialog(layoutPage, ['examples', 'examples/circle-skirt'], 'examples/circle-skirt/circle-skirt.slayout');
  await waitFor(
    () => library.requests.includes('GET file?path=examples%2Fmeasurements%2Fsize-table.slm'),
    'the set the pattern names looked for',
  );
  await layoutPage.waitForFunction(() => document.title.startsWith('circle-skirt — '), { timeout: TIMEOUT_MS });
  await new Promise((resolve) => setTimeout(resolve, IDLE_MS));
  const layoutStatus = await layoutPage.$eval('#status', (element) => element.textContent);
  assert.ok(!layoutStatus.startsWith('The layout needs'), `nothing missing: ${layoutStatus}`);
  await layoutPage.close();

  // Measurements: a set opens from the library and saves to it
  const setPage = await browser.newPage();
  await setPage.setViewport({ width: 1200, height: 800 });
  const setProblems = watchProblems(setPage);
  await setPage.goto(`http://127.0.0.1:${String(measurements.port)}/`);
  await waitForData(setPage, 'ready', 'true');
  await clickToolbar(setPage, 'Open a measurement set or size table (.slm)');
  await waitForDialog(setPage);
  await openInDialog(setPage, ['examples', 'examples/measurements'], 'examples/measurements/size-table.slm');
  await waitForStatus(setPage, 'Opened size-table.slm');
  const before = library.versions('examples/measurements/size-table.slm');
  await clickToolbar(setPage, 'Save the measurement set to another file');
  await waitForDialog(setPage);
  await setPage.waitForSelector('#library-name:not([disabled])', { timeout: TIMEOUT_MS });
  await setPage.$eval('#library-name', (box) => {
    if (box instanceof HTMLInputElement) {
      box.value = 'mine';
    }
  });
  await setPage.keyboard.press('Enter');
  await waitForStatus(setPage, 'Saved mine.slm');
  assert.equal(library.versions('examples/measurements/mine.slm'), 1, 'saved beside the set');
  assert.equal(library.versions('examples/measurements/size-table.slm'), before, 'the set opened left alone');

  // Without File System Access, On this computer… uploads
  await setPage.evaluateOnNewDocument(() => {
    for (const name of ['showOpenFilePicker', 'showSaveFilePicker', 'showDirectoryPicker']) {
      Object.defineProperty(window, name, { value: undefined });
    }
  });
  await setPage.reload();
  await waitForData(setPage, 'ready', 'true');
  await clickToolbar(setPage, 'Open a measurement set or size table (.slm)');
  await waitForDialog(setPage);
  const [chooser] = await Promise.all([
    setPage.waitForFileChooser({ timeout: TIMEOUT_MS }),
    setPage.click('.library-local'),
  ]);
  await chooser.accept([join(PATTERNS, 'skirt-large.slm')]);
  await waitForStatus(setPage, 'Opened skirt-large.slm');

  problems.push(...otherProblems, ...layoutProblems, ...setProblems);
  // Signed out (401), a new file's name looked up (404) and changes made elsewhere (409) are answers the test asks for
  assert.deepEqual(
    problems.filter((problem) => !/the server responded with a status of (401|404|409)/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Library: signed in from Open; opened a pattern with its set found beside it; saved new versions; kept a change ' +
      'made elsewhere; saved as and replaced; saved the set from the Measurements tab and kept its change made ' +
      'elsewhere; said a save was refused when signed out; opened work in progress that saved to its library file; ' +
      'opened a file on this computer; opened a layout with its sources in Publish; opened and saved a set in ' +
      'Measurements; uploaded without File System Access.',
  );
} finally {
  await browser.close();
  design.close();
  publish.close();
  measurements.close();
}
