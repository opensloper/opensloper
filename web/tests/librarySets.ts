// A pattern's measurement file in cloud storage, on a storage server a host offers (issue
// #456), against the stand-in server (fakeLibrary.ts), in the design app.
// Saving an example there offers to save its measurement file too, so it
// opens again with its measurements; saving again does not ask; Save as to
// another folder records the set where it is; a path that leads out of the
// library puts the set beside the pattern; a set the user leaves out is not
// asked about again, and opening the pattern then offers to find it, on this
// computer or in cloud storage; a different file already there is left alone;
// and a server in trouble is not taken for a file missing.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeLibrary } from './fakeLibrary.ts';
import {
  launchBrowser,
  openInDialog,
  pressWithMod,
  queuePicks,
  serveApp,
  standInPickers,
  TIMEOUT_MS,
  waitFor,
  waitForData,
  waitForDialog,
  waitForStatus,
  watchProblems,
  writeOpfs,
} from './browser.ts';

const EXAMPLES = '../docs/examples';
const ASK = 'The pattern needs its measurement file bodice.slm, which is not in cloud storage. Save it there too?';

const library = new FakeLibrary();
const bodice = await readFile(join(EXAMPLES, 'bodice-block/bodice.slm'), 'utf8');
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
const design = await serveApp({ handle: library.handle });
const address = `http://127.0.0.1:${String(design.port)}/`;
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

// What the pattern in cloud storage records as its measurement file
function recorded(path: string): unknown {
  const data: unknown = JSON.parse(library.read(path) ?? '{}');
  return typeof data === 'object' && data !== null ? Reflect.get(data, 'measurementFile') : undefined;
}

// A page of its own, its confirms answered as given and kept to look over
async function start(accept = true): Promise<{ page: Page; asked: string[] }> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  await page.evaluateOnNewDocument(standInPickers);
  const asked: string[] = [];
  page.on('dialog', (dialog) => {
    asked.push(dialog.message());
    void (accept ? dialog.accept() : dialog.dismiss());
  });
  await page.goto(address);
  await waitForData(page, 'ready', 'true');
  return { page, asked };
}

async function openExample(page: Page, path: string, set: string): Promise<void> {
  await page.select('#examples', path);
  await waitForStatus(page, `Measurements from ${set}`);
}

// Save as, under the name, from the dialog's folder
async function saveAs(page: Page, name: string): Promise<void> {
  await pressWithMod(page, 's', true);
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

// Save, waited for by its message, which the save before gave too
async function saveAgain(page: Page, name: string): Promise<void> {
  await page.$eval('#status', (element) => {
    element.textContent = '';
  });
  await pressWithMod(page, 's');
  await waitForStatus(page, `Saved ${name}`);
}

async function openFromLibrary(page: Page, folders: string[], path: string): Promise<void> {
  await pressWithMod(page, 'o');
  await waitForDialog(page);
  await openInDialog(page, folders, path);
}

try {
  // An example goes to cloud storage with its measurement file, and opens with it
  const first = await start();
  await openExample(first.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  await saveAs(first.page, 'mine/shirt');
  await waitForStatus(first.page, 'Saved shirt.sloper');
  assert.deepEqual(first.asked, [ASK], 'asked once');
  assert.equal(library.read('mine/bodice.slm'), bodice, 'the set beside the pattern');
  await saveAgain(first.page, 'shirt.sloper');
  assert.equal(library.versions('mine/bodice.slm'), 1, 'the set written once');

  // Save as to another folder names the set where it is
  await saveAs(first.page, 'copies/copy');
  await waitForStatus(first.page, 'Saved copy.sloper');
  assert.equal(recorded('mine/copies/copy.sloper'), '../bodice.slm', 'the set recorded where it is');
  assert.equal(library.read('mine/copies/bodice.slm'), undefined, 'and not copied');
  assert.equal(first.asked.length, 1, 'nothing more asked');
  await first.page.close();

  const again = await start();
  await openFromLibrary(again.page, ['mine', 'mine/copies'], 'mine/copies/copy.sloper');
  await waitForStatus(again.page, 'Measurements from bodice.slm');

  await again.page.close();

  // A path that leads out of cloud storage: the set goes beside the pattern
  const top = await start();
  await openExample(top.page, 'circle-skirt/circle-skirt.sloper', 'size-table.slm');
  await saveAs(top.page, 'top');
  await waitForStatus(top.page, 'Saved top.sloper');
  assert.equal(recorded('top.sloper'), 'size-table.slm', 'recorded beside it');
  assert.equal(library.read('size-table.slm'), sizes, 'and put there');
  await waitForData(top.page, 'modified', 'false');
  await top.page.close();

  // Left out, it is not asked about again, and opening the pattern offers to find it
  const without = await start(false);
  await openExample(without.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  await saveAs(without.page, 'bare/shirt');
  await waitForStatus(without.page, 'Saved shirt.sloper');
  await saveAgain(without.page, 'shirt.sloper');
  assert.deepEqual(without.asked, [ASK], 'asked once');
  assert.equal(library.versions('bare/shirt.sloper'), 2, 'saved twice');
  assert.equal(library.read('bare/bodice.slm'), undefined, 'the set left out');
  await without.page.close();

  const find = await start();
  const missing = 'The pattern uses the measurement file bodice.slm, which is not in cloud storage';
  await openFromLibrary(find.page, ['bare'], 'bare/shirt.sloper');
  await waitForStatus(find.page, missing);
  // Cancelled, it is still offered
  await find.page.click('#status button');
  await waitForDialog(find.page);
  await find.page.click('.library-cancel');
  await waitForStatus(find.page, missing);
  // One on this computer is saved beside the pattern
  await writeOpfs(find.page, 'mine/bodice.slm', bodice);
  await queuePicks(find.page, 'mine/bodice.slm');
  await find.page.click('#status button');
  await waitForDialog(find.page);
  await find.page.click('.library-local');
  await waitForStatus(find.page, 'Measurements from bodice.slm');
  await waitFor(() => library.read('bare/bodice.slm') !== undefined, 'the set saved beside the pattern');
  await find.page.close();
  assert.deepEqual(find.asked, [ASK], 'offered to save it');
  assert.equal(library.read('bare/bodice.slm'), bodice, 'and did');

  // One elsewhere in cloud storage is used where it is
  library.write('other/shirt.sloper', library.read('bare/shirt.sloper') ?? '');
  const elsewhere = await start();
  await openFromLibrary(elsewhere.page, ['other'], 'other/shirt.sloper');
  await waitForStatus(elsewhere.page, missing);
  await elsewhere.page.click('#status button');
  await waitForDialog(elsewhere.page);
  await elsewhere.page.waitForSelector('.library-up:not([disabled])', { timeout: TIMEOUT_MS });
  await elsewhere.page.click('.library-up');
  await openInDialog(elsewhere.page, ['mine'], 'mine/bodice.slm');
  await waitForStatus(elsewhere.page, 'Measurements from bodice.slm');
  await pressWithMod(elsewhere.page, 's');
  await waitForStatus(elsewhere.page, 'Saved shirt.sloper');
  assert.equal(recorded('other/shirt.sloper'), '../mine/bodice.slm', 'recorded where it is');
  assert.deepEqual(elsewhere.asked, [], 'nothing to save');
  await elsewhere.page.close();

  // A different file already there is left alone
  library.write('taken/bodice.slm', sizes);
  const taken = await start();
  await openExample(taken.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  await saveAs(taken.page, 'taken/shirt');
  await waitForStatus(taken.page, 'Saved shirt.sloper. Cloud storage already has a different bodice.slm');
  assert.equal(library.versions('taken/bodice.slm'), 1, 'not written over');
  assert.deepEqual(taken.asked, [], 'nothing asked');
  await taken.page.close();

  // A server in trouble is said, not taken for a file missing
  library.broken.add('mine/bodice.slm');
  const broken = await start();
  await openFromLibrary(broken.page, ['mine'], 'mine/shirt.sloper');
  await waitForStatus(broken.page, 'bodice.slm was not read: cloud storage cannot be reached');
  library.broken.clear();
  await broken.page.click('#status button');
  await waitForStatus(broken.page, 'Measurements from bodice.slm');
  await broken.page.close();

  // A set looked for that is not there (404) and the server in trouble (500) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of (404|500)/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Library sets: saved an example with its measurement file and opened it with it; recorded the set where it was ' +
      'after Save as; put a set whose path left cloud storage beside the pattern; asked once when it was left out; ' +
      'found it on this computer and in cloud storage; left a different file alone; said the server was in trouble.',
  );
} finally {
  await browser.close();
  design.close();
}
