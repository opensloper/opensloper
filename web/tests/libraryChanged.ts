// A file in cloud storage changed or gone on the host's pages while an app
// has it open (issue #466), against the stand-in server (fakeLibrary.ts).
// Saving a file deleted or moved there says it is no longer there and offers
// Save as, which keeps the work; saving one changed there offers to open that
// version, asking before the changes here are dropped, or Save as. In
// Design, Publish and Measurements.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeLibrary } from './fakeLibrary.ts';
import {
  launchBrowser,
  pressWithMod,
  serveApp,
  TIMEOUT_MS,
  waitForData,
  waitForDialog,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const EXAMPLES = '../docs/examples';
const GONE = 'was not saved: it is no longer in cloud storage';
const CHANGED = 'was not saved: it was changed in cloud storage since it was opened';

const library = new FakeLibrary();
const skirt = (await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8')).replace(
  '"../measurements/size-table.slm"',
  '"size-table.slm"',
);
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
library.write('mine/size-table.slm', sizes);
library.write('mine/gone.sloper', skirt);
library.write('mine/changed.sloper', skirt);
library.write('mine/circle-skirt.sloper', skirt);
library.write('mine/skirt.slayout', await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8'));
library.write('mine/set.slm', sizes);
const design = await serveApp({ handle: library.handle });
const publish = await serveApp({ root: 'out/publish', handle: library.handle });
const measurements = await serveApp({ root: 'out/measurements', handle: library.handle });
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

// A page open at the file, its confirms accepted and kept to look over
async function visit(port: number, path: string): Promise<{ page: Page; asked: string[] }> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  const asked: string[] = [];
  page.on('dialog', (dialog) => {
    asked.push(dialog.message());
    void dialog.accept();
  });
  await page.goto(`http://127.0.0.1:${String(port)}/?open=${encodeURIComponent(path)}`);
  await waitForData(page, 'ready', 'true');
  return { page, asked };
}

// Points go along the canvas's bottom edge, each well clear of the last
let pointsAdded = 0;

// A change to the pattern: a point near a corner, clear of the draft
async function addPoint(page: Page): Promise<void> {
  const canvas = await page.$('#canvas');
  const box = await canvas?.boundingBox();
  assert.ok(box !== null && box !== undefined, 'the canvas has a place');
  const [x, y] = [box.x + box.width - 30 - 40 * pointsAdded, box.y + box.height - 30];
  pointsAdded += 1;
  await page.keyboard.press('p');
  await page.mouse.move(x, y);
  await page.mouse.click(x, y);
  await waitForData(page, 'modified', 'true');
}

// Clicks the status bar's button with this caption
async function statusButton(page: Page, caption: string): Promise<void> {
  const clicked = await page.$$eval(
    '#status button',
    (buttons, text) => {
      const button = buttons.find((each) => each.textContent === text);
      button?.click();
      return button !== undefined;
    },
    caption,
  );
  assert.ok(clicked, `the status bar offers ${caption}`);
}

// Save as, under the name, in the dialog's folder
async function saveAsNamed(page: Page, name: string): Promise<void> {
  await waitForDialog(page);
  await page.waitForSelector('#library-name:not([disabled])', { timeout: TIMEOUT_MS });
  await page.$eval(
    '#library-name',
    (box, value) => {
      if (box instanceof HTMLInputElement) {
        box.value = value;
      }
    },
    name,
  );
  await page.keyboard.press('Enter');
}

try {
  // Design: deleted there, Save as keeps the work
  const deleted = await visit(design.port, 'mine/gone.sloper');
  await waitForStatus(deleted.page, 'Measurements from size-table.slm');
  await addPoint(deleted.page);
  library.remove('mine/gone.sloper');
  await pressWithMod(deleted.page, 's');
  await waitForStatus(deleted.page, `gone.sloper ${GONE}`);
  await statusButton(deleted.page, 'Save as…');
  await saveAsNamed(deleted.page, 'kept');
  await waitForStatus(deleted.page, 'Saved kept.sloper');
  const kept = library.read('mine/kept.sloper');
  assert.ok(kept !== undefined && kept !== skirt, 'the work kept');

  // Moved there: the same
  library.move('mine/kept.sloper', 'other/kept.sloper');
  await addPoint(deleted.page);
  await pressWithMod(deleted.page, 's');
  await waitForStatus(deleted.page, `kept.sloper ${GONE}`);
  assert.deepEqual(deleted.asked, [], 'nothing asked');
  await deleted.page.close();

  // Changed there: Open that version asks before the changes here are dropped
  const changed = await visit(design.port, 'mine/changed.sloper');
  await waitForStatus(changed.page, 'Measurements from size-table.slm');
  await addPoint(changed.page);
  library.write('mine/changed.sloper', `${skirt}\n`);
  await pressWithMod(changed.page, 's');
  await waitForStatus(changed.page, `changed.sloper ${CHANGED}`);
  await statusButton(changed.page, 'Open that version');
  await waitForData(changed.page, 'modified', 'false');
  assert.deepEqual(changed.asked, ['The pattern has changes not saved. Drop them?'], 'asked first');
  // Saved from that version, it is saved over it
  await addPoint(changed.page);
  await pressWithMod(changed.page, 's');
  await waitForStatus(changed.page, 'Saved changed.sloper');
  assert.equal(library.versions('mine/changed.sloper'), 3, 'saved over the version there');
  await changed.page.close();

  // Publish: a layout changed there
  const layout = await visit(publish.port, 'mine/skirt.slayout');
  await layout.page.waitForFunction(() => document.title.startsWith('circle-skirt — '), { timeout: TIMEOUT_MS });
  await layout.page.click('.side-column button[data-tab="output"]');
  await layout.page.waitForSelector('.output select[name="paper"] option[value="A3"]', { timeout: TIMEOUT_MS });
  await layout.page.select('.output select[name="paper"]', 'A3');
  await layout.page.waitForFunction(() => document.title.startsWith('•'), { timeout: TIMEOUT_MS });
  library.write('mine/skirt.slayout', `${library.read('mine/skirt.slayout') ?? ''}\n`);
  await pressWithMod(layout.page, 's');
  await waitForStatus(layout.page, `skirt.slayout ${CHANGED}`);
  await statusButton(layout.page, 'Open that version');
  await layout.page.waitForFunction(() => !document.title.startsWith('•'), { timeout: TIMEOUT_MS });
  assert.deepEqual(layout.asked, ['The layout has changes not saved. Drop them?'], 'asked first');
  await layout.page.close();

  // Measurements: a set deleted there, Save as keeps the work
  const set = await visit(measurements.port, 'mine/set.slm');
  await waitForStatus(set.page, 'Opened set.slm');
  await set.page.click('#set-name', { count: 3 });
  await set.page.keyboard.type('Anna');
  await set.page.keyboard.press('Enter');
  await waitForData(set.page, 'undo', 'Change name');
  library.remove('mine/set.slm');
  await pressWithMod(set.page, 's');
  await waitForStatus(set.page, `set.slm ${GONE}`);
  await statusButton(set.page, 'Save as…');
  await saveAsNamed(set.page, 'anna');
  await waitForStatus(set.page, 'Saved anna.slm');
  assert.ok(library.read('mine/anna.slm')?.includes('Anna') === true, 'the work kept');
  await set.page.close();

  // A file saved that is not there (409) and names looked up (404) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of (404|409)/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Library changed: said a file deleted or moved in cloud storage was no longer there and kept the work with ' +
      'Save as; opened the version changed there after asking, then saved over it; in Design, Publish and ' +
      'Measurements.',
  );
} finally {
  await browser.close();
  design.close();
  publish.close();
  measurements.close();
}
