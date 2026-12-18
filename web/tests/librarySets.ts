// A pattern's measurement file in cloud storage, on a storage server a host
// offers (issues #456 and #464), against the stand-in server
// (fakeLibrary.ts), which refuses a pattern that names a file outside its
// folder, in the design app. Saving an example there offers to save a copy
// of its measurement file beside it, so it opens again with its
// measurements; saving again does not ask; Save as into another folder takes
// the set along; a path that leads out of the folder is named plainly;
// declined, nothing is saved, and each save asks again; opening the pattern
// then offers to find it, on this computer or in cloud storage, and copies
// it beside the pattern; a different file of that name is used, or the set
// saved under the next free name; a pattern whose set is missing names it
// plainly; and a server in trouble is not taken for a file missing.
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
const ASK = 'In cloud storage the pattern needs its measurement file bodice.slm in its own folder. Save a copy there?';
const USE_OTHER = "The pattern's folder already has a different bodice.slm. Use that one for the pattern?";
const SAVE_AS = "Save the pattern's measurement file beside it as bodice2.slm instead?";
const NOT_SAVED = "shirt.sloper was not saved: in cloud storage a pattern's measurement file must be in its folder";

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

// A page of its own, its confirms answered in turn as given, then accepted,
// and kept to look over
async function start(answers: boolean[] = []): Promise<{ page: Page; asked: string[] }> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  await page.evaluateOnNewDocument(standInPickers);
  const asked: string[] = [];
  page.on('dialog', (dialog) => {
    asked.push(dialog.message());
    void ((answers.shift() ?? true) ? dialog.accept() : dialog.dismiss());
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
  // An example goes to cloud storage with a copy of its measurement file, and opens with it
  const first = await start();
  await openExample(first.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  await saveAs(first.page, 'mine/shirt');
  await waitForStatus(first.page, 'Saved shirt.sloper');
  assert.deepEqual(first.asked, [ASK], 'asked once');
  assert.equal(library.read('mine/bodice.slm'), bodice, 'the set beside the pattern');
  assert.equal(recorded('mine/shirt.sloper'), 'bodice.slm', 'named plainly');
  await saveAgain(first.page, 'shirt.sloper');
  assert.equal(library.versions('mine/bodice.slm'), 1, 'the set written once');

  // Save as into another folder takes the set along
  await saveAs(first.page, 'copies/copy');
  await waitForStatus(first.page, 'Saved copy.sloper');
  assert.deepEqual(first.asked, [ASK, ASK], 'asked for the new folder');
  assert.equal(recorded('mine/copies/copy.sloper'), 'bodice.slm', 'the copy named plainly');
  assert.equal(library.read('mine/copies/bodice.slm'), bodice, 'and put beside it');
  await first.page.close();

  const again = await start();
  await openFromLibrary(again.page, ['mine', 'mine/copies'], 'mine/copies/copy.sloper');
  await waitForStatus(again.page, 'Measurements from bodice.slm');
  await again.page.close();

  // A path that leads out of the folder: the set goes beside the pattern
  const top = await start();
  await openExample(top.page, 'circle-skirt/circle-skirt.sloper', 'size-table.slm');
  await saveAs(top.page, 'top');
  await waitForStatus(top.page, 'Saved top.sloper');
  assert.equal(recorded('top.sloper'), 'size-table.slm', 'recorded beside it');
  assert.equal(library.read('size-table.slm'), sizes, 'and put there');
  await waitForData(top.page, 'modified', 'false');
  await top.page.close();

  // Declined, nothing is saved, and each save asks again
  const declined = await start([false, false]);
  await openExample(declined.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  const putsBefore = library.requests.filter((request) => request.startsWith('PUT')).length;
  await saveAs(declined.page, 'bare/shirt');
  await waitForStatus(declined.page, NOT_SAVED);
  await declined.page.$eval('#status', (element) => {
    element.textContent = '';
  });
  // The dialog starts in the folder last used
  await saveAs(declined.page, 'shirt');
  await waitForStatus(declined.page, NOT_SAVED);
  assert.deepEqual(declined.asked, [ASK, ASK], 'asked each time');
  assert.equal(library.requests.filter((request) => request.startsWith('PUT')).length, putsBefore, 'nothing written');
  assert.equal(library.read('bare/shirt.sloper'), undefined, 'the pattern not saved');
  assert.equal(library.read('bare/bodice.slm'), undefined, 'nor the set');
  await declined.page.close();

  // A pattern there without its set offers to find it, and copies it beside the pattern
  library.write('bare/shirt.sloper', library.read('mine/shirt.sloper') ?? '');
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

  // One in another folder of cloud storage is copied beside the pattern too
  library.write('other/shirt.sloper', library.read('mine/shirt.sloper') ?? '');
  const elsewhere = await start();
  await openFromLibrary(elsewhere.page, ['other'], 'other/shirt.sloper');
  await waitForStatus(elsewhere.page, missing);
  await elsewhere.page.click('#status button');
  await waitForDialog(elsewhere.page);
  await elsewhere.page.waitForSelector('.library-up:not([disabled])', { timeout: TIMEOUT_MS });
  await elsewhere.page.click('.library-up');
  await openInDialog(elsewhere.page, ['mine'], 'mine/bodice.slm');
  await waitFor(() => library.read('other/bodice.slm') !== undefined, 'the set copied beside the pattern');
  await pressWithMod(elsewhere.page, 's');
  await waitForStatus(elsewhere.page, 'Saved shirt.sloper');
  assert.equal(recorded('other/shirt.sloper'), 'bodice.slm', 'named plainly');
  assert.deepEqual(elsewhere.asked, [ASK], 'offered once');
  await elsewhere.page.close();

  // A different file of that name: the one there is used
  library.write('taken/bodice.slm', sizes);
  const useThere = await start();
  await openExample(useThere.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  await saveAs(useThere.page, 'taken/shirt');
  await waitForStatus(useThere.page, 'Saved shirt.sloper');
  assert.deepEqual(useThere.asked, [USE_OTHER], 'asked which');
  assert.equal(library.versions('taken/bodice.slm'), 1, 'not written over');
  assert.equal(recorded('taken/shirt.sloper'), 'bodice.slm', 'the one there named');
  await useThere.page.close();

  // Or the set is saved under the next free name
  library.write('named/bodice.slm', sizes);
  const another = await start([false]);
  await openExample(another.page, 'bodice-block/bodice-buttons.sloper', 'bodice.slm');
  await saveAs(another.page, 'named/shirt');
  await waitForStatus(another.page, 'Saved shirt.sloper');
  assert.deepEqual(another.asked, [USE_OTHER, SAVE_AS], 'asked which, then the name');
  assert.equal(library.versions('named/bodice.slm'), 1, 'not written over');
  assert.equal(library.read('named/bodice2.slm'), bodice, 'saved under the next name');
  assert.equal(recorded('named/shirt.sloper'), 'bodice2.slm', 'and named so');
  await another.page.close();

  // A pattern whose set is missing names it plainly
  library.write(
    'lost/shirt.sloper',
    (library.read('mine/shirt.sloper') ?? '').replace('"bodice.slm"', '"../gone/bodice.slm"'),
  );
  const plain = await start();
  await openFromLibrary(plain.page, ['lost'], 'lost/shirt.sloper');
  await waitForStatus(plain.page, missing);
  await pressWithMod(plain.page, 's');
  await waitForStatus(plain.page, 'Saved shirt.sloper');
  assert.equal(recorded('lost/shirt.sloper'), 'bodice.slm', 'named plainly');
  assert.deepEqual(plain.asked, [], 'nothing asked');
  await plain.page.close();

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
    'Library sets: saved an example with a copy of its measurement file and opened it with it; took the set along ' +
      'with Save as; put a set whose path left the folder beside the pattern; saved nothing when declined; found it ' +
      'on this computer and in cloud storage and copied it beside the pattern; used a different file there or saved ' +
      'under the next free name; named a missing set plainly; said the server was in trouble.',
  );
} finally {
  await browser.close();
  design.close();
}
