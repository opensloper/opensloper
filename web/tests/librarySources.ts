// A layout's patterns and measurement files in cloud storage, on a storage
// server a host offers (issues #456 and #464), against the stand-in server
// (fakeLibrary.ts), which refuses a pattern or layout that names a file
// outside its folder, in the publish app. Saving an example there offers to
// save copies of its pattern and measurement file beside it, the pattern
// naming the set there, so it opens again with them; saving again does not
// ask; Save as into another folder takes them along; declined, nothing is
// saved, and each save asks again; opening the layout then offers to find
// them, on this computer or in cloud storage, and copies them beside the
// layout; a different file of that name is used, or the file saved under the
// next free name; a layout with two patterns whose sets share a name keeps
// them apart; and a server in trouble is not taken for a file missing.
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
const ASK =
  'In cloud storage the layout needs size-table.slm, circle-skirt.sloper in its own folder. Save copies there?';
// Once the set is there
const ASK_PATTERN = 'In cloud storage the layout needs circle-skirt.sloper in its own folder. Save copies there?';
const ASK_SET = 'In cloud storage the layout needs size-table.slm in its own folder. Save copies there?';
const USE_OTHER = "The layout's folder already has a different circle-skirt.sloper. Use that one for the layout?";
const SAVE_AS = "Save the layout's circle-skirt.sloper beside it as circle-skirt2.sloper instead?";
const NOT_SAVED =
  "skirt.slayout was not saved: in cloud storage a layout's patterns and measurement files must be in its folder";
const MISSING = 'The layout needs circle-skirt.sloper, which cloud storage does not have';

const library = new FakeLibrary();
const pattern = await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8');
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
const layout = await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8');
// The pattern as a copy beside its set names it, and one a little different
const besideSet = pattern.replace('"../measurements/size-table.slm"', '"size-table.slm"');
const different = `${besideSet}\n`;
const publish = await serveApp({ root: 'out/publish', handle: library.handle });
const address = `http://127.0.0.1:${String(publish.port)}/`;
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

// A field of a file in cloud storage, by its names in turn, with a number for a list's item
function field(path: string, ...names: (string | number)[]): unknown {
  let value: unknown = JSON.parse(library.read(path) ?? '{}');
  for (const name of names) {
    value = typeof value === 'object' && value !== null ? Reflect.get(value, name) : undefined;
  }
  return value;
}

// The pattern a layout in cloud storage records for its first source
function recordedPattern(path: string): unknown {
  return field(path, 'sources', 0, 'pattern');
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

// The requests that wrote a file
function writes(): number {
  return library.requests.filter((request) => request.startsWith('PUT')).length;
}

async function openExample(page: Page): Promise<void> {
  await page.select('#examples', 'circle-skirt/circle-skirt.slayout');
  await waitForStatus(page, 'Opened circle-skirt.slayout');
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

// Save, waited for by the new version of the layout at the path and its message
async function saveAgain(page: Page, path: string): Promise<void> {
  const before = library.versions(path);
  await pressWithMod(page, 's');
  await waitFor(() => library.versions(path) > before, `${path} saved again`);
  // The save is done, and the next command not ignored, once nothing more is asked
  await page.waitForNetworkIdle({ idleTime: 500, timeout: TIMEOUT_MS });
  await waitForStatus(page, 'Saved ');
}

async function openFromLibrary(page: Page, folders: string[], path: string): Promise<void> {
  await pressWithMod(page, 'o');
  await waitForDialog(page);
  await openInDialog(page, folders, path);
}

// A layout open, with every file it needs
async function waitForAll(page: Page): Promise<void> {
  await page.waitForFunction(
    () =>
      document.title.includes(' — ') && !(document.querySelector('#status')?.textContent ?? 'needs').includes('needs'),
    { timeout: TIMEOUT_MS },
  );
}

try {
  // An example goes to cloud storage with copies of its pattern and set, and opens with them
  const first = await start();
  await openExample(first.page);
  await saveAs(first.page, 'mine/skirt');
  await waitForStatus(first.page, 'Saved skirt.slayout');
  assert.deepEqual(first.asked, [ASK], 'asked once');
  assert.equal(library.read('mine/size-table.slm'), sizes, 'the set beside the layout');
  assert.equal(field('mine/circle-skirt.sloper', 'measurementFile'), 'size-table.slm', 'the pattern names it there');
  assert.equal(recordedPattern('mine/skirt.slayout'), 'circle-skirt.sloper', 'the layout names the pattern plainly');
  await saveAgain(first.page, 'mine/skirt.slayout');
  assert.equal(library.versions('mine/circle-skirt.sloper'), 1, 'the pattern written once');
  assert.equal(first.asked.length, 1, 'not asked again');

  // Save as into another folder takes them along
  await saveAs(first.page, 'copies/copy');
  await waitForStatus(first.page, 'Saved copy.slayout');
  assert.deepEqual(first.asked, [ASK, ASK], 'asked for the new folder');
  assert.equal(recordedPattern('mine/copies/copy.slayout'), 'circle-skirt.sloper', 'named plainly');
  assert.equal(library.read('mine/copies/size-table.slm'), sizes, 'the set copied');
  assert.equal(field('mine/copies/circle-skirt.sloper', 'measurementFile'), 'size-table.slm', 'and the pattern');
  await first.page.close();

  const again = await start();
  await openFromLibrary(again.page, ['mine', 'mine/copies'], 'mine/copies/copy.slayout');
  await waitForAll(again.page);
  await again.page.close();

  // Declined, nothing is saved, and each save asks again
  const declined = await start([false, false]);
  await openExample(declined.page);
  const writesBefore = writes();
  await saveAs(declined.page, 'bare/skirt');
  await waitForStatus(declined.page, NOT_SAVED);
  await declined.page.$eval('#message', (element) => {
    element.textContent = '';
  });
  // The dialog starts in the folder last used
  await saveAs(declined.page, 'skirt');
  await waitForStatus(declined.page, NOT_SAVED);
  assert.deepEqual(declined.asked, [ASK, ASK], 'asked each time');
  assert.equal(writes(), writesBefore, 'nothing written');
  await declined.page.close();

  // A layout there without its pattern offers to find it, and copies it beside the layout
  library.write('bare/skirt.slayout', layout);
  library.write('bare/size-table.slm', sizes);
  const find = await start();
  await openFromLibrary(find.page, ['bare'], 'bare/skirt.slayout');
  await waitForStatus(find.page, MISSING);
  // Cancelled, it is still offered
  await find.page.click('#status button');
  await waitForDialog(find.page);
  await find.page.click('.library-cancel');
  await waitForStatus(find.page, MISSING);
  // One on this computer
  await writeOpfs(find.page, 'mine/circle-skirt.sloper', pattern);
  await queuePicks(find.page, 'mine/circle-skirt.sloper');
  await find.page.click('#status button');
  await waitForDialog(find.page);
  await find.page.click('.library-local');
  await waitFor(() => library.read('bare/circle-skirt.sloper') !== undefined, 'the pattern saved beside the layout');
  await waitForAll(find.page);
  await find.page.close();
  assert.deepEqual(find.asked, [ASK_PATTERN], 'offered to save it');
  assert.equal(library.read('bare/circle-skirt.sloper'), besideSet, 'naming its set beside it');

  // One in another folder of cloud storage
  library.write('other/skirt.slayout', layout);
  library.write('other/size-table.slm', sizes);
  const elsewhere = await start();
  await openFromLibrary(elsewhere.page, ['other'], 'other/skirt.slayout');
  await waitForStatus(elsewhere.page, MISSING);
  await elsewhere.page.click('#status button');
  await waitForDialog(elsewhere.page);
  await elsewhere.page.waitForSelector('.library-up:not([disabled])', { timeout: TIMEOUT_MS });
  await elsewhere.page.click('.library-up');
  await openInDialog(elsewhere.page, ['mine'], 'mine/circle-skirt.sloper');
  await waitForAll(elsewhere.page);
  await waitFor(() => library.read('other/circle-skirt.sloper') !== undefined, 'the pattern copied beside the layout');
  await pressWithMod(elsewhere.page, 's');
  await waitForStatus(elsewhere.page, 'Saved skirt.slayout');
  assert.equal(recordedPattern('other/skirt.slayout'), 'circle-skirt.sloper', 'named plainly');
  assert.deepEqual(elsewhere.asked, [ASK_PATTERN], 'offered once');
  await elsewhere.page.close();

  // A different file of that name: the one there is used
  library.write('taken/circle-skirt.sloper', different);
  const useThere = await start();
  await openExample(useThere.page);
  await saveAs(useThere.page, 'taken/skirt');
  await waitForStatus(useThere.page, 'Saved skirt.slayout');
  assert.deepEqual(useThere.asked, [USE_OTHER, ASK_SET], 'asked which, then for the set');
  assert.equal(library.versions('taken/circle-skirt.sloper'), 1, 'not written over');
  assert.equal(recordedPattern('taken/skirt.slayout'), 'circle-skirt.sloper', 'the one there named');
  await useThere.page.close();

  // Or the file is saved under the next free name
  library.write('named/circle-skirt.sloper', different);
  const another = await start([false]);
  await openExample(another.page);
  await saveAs(another.page, 'named/skirt');
  await waitForStatus(another.page, 'Saved skirt.slayout');
  assert.deepEqual(
    another.asked,
    [
      USE_OTHER,
      SAVE_AS,
      'In cloud storage the layout needs size-table.slm, circle-skirt2.sloper in its own folder. Save copies there?',
    ],
    'asked which, then the name, then for both',
  );
  assert.equal(library.versions('named/circle-skirt.sloper'), 1, 'not written over');
  assert.equal(library.read('named/circle-skirt2.sloper'), besideSet, 'saved under the next name');
  assert.equal(recordedPattern('named/skirt.slayout'), 'circle-skirt2.sloper', 'and named so');
  await another.page.close();

  // Two patterns from two folders, whose sets share a name, are kept apart
  const bodice = await readFile(join(EXAMPLES, 'bodice-block/bodice-buttons.sloper'), 'utf8');
  library.write('a/circle-skirt.sloper', pattern);
  library.write('measurements/size-table.slm', sizes);
  library.write('b/bodice.sloper', bodice.replace('"bodice.slm"', '"size-table.slm"'));
  library.write('b/size-table.slm', await readFile(join(EXAMPLES, 'bodice-block/bodice.slm'), 'utf8'));
  library.write(
    'pair/pair.slayout',
    layout
      .replace('"nextId": 2', '"nextId": 3')
      .replace(
        '"pattern": "circle-skirt.sloper"',
        '"pattern": "../a/circle-skirt.sloper"\n    },\n    {\n      "id": 2,\n      "pattern": "../b/bodice.sloper"',
      ),
  );
  const pair = await start();
  await openFromLibrary(pair.page, ['pair'], 'pair/pair.slayout');
  await waitForAll(pair.page);
  await saveAs(pair.page, 'both/pair');
  await waitForStatus(pair.page, 'Saved pair.slayout');
  assert.deepEqual(
    pair.asked,
    [
      'In cloud storage the layout needs size-table.slm, size-table2.slm, circle-skirt.sloper, bodice.sloper in its ' +
        'own folder. Save copies there?',
    ],
    'asked once for all four',
  );
  assert.deepEqual(
    [
      field('pair/both/pair.slayout', 'sources', 0, 'pattern'),
      field('pair/both/pair.slayout', 'sources', 1, 'pattern'),
    ],
    ['circle-skirt.sloper', 'bodice.sloper'],
    'the layout names both plainly',
  );
  assert.equal(field('pair/both/circle-skirt.sloper', 'measurementFile'), 'size-table.slm', 'the skirt its set');
  assert.equal(field('pair/both/bodice.sloper', 'measurementFile'), 'size-table2.slm', 'the bodice its own');
  assert.equal(library.read('pair/both/size-table.slm'), sizes, 'the skirt set');
  assert.equal(library.read('pair/both/size-table2.slm'), library.read('b/size-table.slm'), 'and the bodice set');
  await pair.page.close();
  const pairAgain = await start();
  await openFromLibrary(pairAgain.page, ['pair', 'pair/both'], 'pair/both/pair.slayout');
  await waitForAll(pairAgain.page);
  await pairAgain.page.close();

  // A server in trouble is said, not taken for a file missing
  library.broken.add('mine/circle-skirt.sloper');
  const broken = await start();
  await openFromLibrary(broken.page, ['mine'], 'mine/skirt.slayout');
  await waitForStatus(broken.page, 'circle-skirt.sloper was not read: cloud storage cannot be reached');
  library.broken.clear();
  await broken.page.click('#status button');
  await waitForAll(broken.page);
  await broken.page.close();

  // Files looked for that are not there (404) and the server in trouble (500) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of (404|500)/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Library sources: saved an example layout with copies of its pattern and set and opened it with them; took ' +
      'them along with Save as; saved nothing when declined; found them on this computer and in cloud storage and ' +
      'copied them beside the layout; used a different file there or saved under the next free name; kept two ' +
      'sets of one name apart; said the server was in trouble.',
  );
} finally {
  await browser.close();
  publish.close();
}
