// A layout's patterns and measurement files in cloud storage, on a storage
// server a host offers (issue #456), against the stand-in server
// (fakeLibrary.ts), in the publish app. Saving an example there offers to
// save its pattern and measurement file too, so it opens again with them;
// saving again does not ask; Save as to another folder records the files
// where they are; a path that leads out of cloud storage puts the file
// beside the layout, and the pattern names its measurement file there; files
// the user leaves out are not asked about again, and opening the layout then
// offers to find them, on this computer or in cloud storage; a different
// file already there is left alone; and a server in trouble is not taken for
// a file missing.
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
  'The layout needs circle-skirt.sloper, size-table.slm, which cloud storage does not have. Save them there too?';
// Once the set is there
const ASK_PATTERN = 'The layout needs circle-skirt.sloper, which cloud storage does not have. Save them there too?';
const MISSING = 'The layout needs circle-skirt.sloper, which cloud storage does not have';

const library = new FakeLibrary();
// Until Publish keeps a layout's files in its folder (issue #464)
library.sameFolder = false;
const pattern = await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8');
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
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
  // An example goes to cloud storage with its pattern and set, and opens with them
  const first = await start();
  await openExample(first.page);
  await saveAs(first.page, 'mine/skirt');
  await waitForStatus(first.page, 'Saved skirt.slayout');
  assert.deepEqual(first.asked, [ASK], 'asked once');
  assert.equal(library.read('mine/circle-skirt.sloper'), pattern, 'the pattern beside the layout');
  assert.equal(library.read('measurements/size-table.slm'), sizes, 'the set where the pattern names it');
  await saveAgain(first.page, 'mine/skirt.slayout');
  assert.equal(library.versions('mine/circle-skirt.sloper'), 1, 'the pattern written once');
  assert.equal(first.asked.length, 1, 'not asked again');

  // Save as to another folder names the files where they are
  await saveAs(first.page, 'copies/copy');
  await waitForStatus(first.page, 'Saved copy.slayout');
  assert.equal(
    recordedPattern('mine/copies/copy.slayout'),
    '../circle-skirt.sloper',
    'the pattern recorded where it is',
  );
  assert.equal(library.read('mine/copies/circle-skirt.sloper'), undefined, 'and not copied');
  assert.equal(first.asked.length, 1, 'nothing more asked');
  await first.page.close();

  const again = await start();
  await openFromLibrary(again.page, ['mine', 'mine/copies'], 'mine/copies/copy.slayout');
  await waitForAll(again.page);
  await again.page.close();

  // A path that leads out of cloud storage: the set goes beside the layout, and the pattern names it there
  const top = await start();
  await openExample(top.page);
  await saveAs(top.page, 'top');
  await waitForStatus(top.page, 'Saved top.slayout');
  assert.equal(library.read('size-table.slm'), sizes, 'the set beside the layout');
  assert.equal(field('circle-skirt.sloper', 'measurementFile'), 'size-table.slm', 'the pattern names it there');
  assert.ok(!(await top.page.title()).startsWith('•'), 'saved');
  await top.page.close();
  const topAgain = await start();
  await openFromLibrary(topAgain.page, [], 'top.slayout');
  await waitForAll(topAgain.page);
  await topAgain.page.close();

  // Left out, they are not asked about again, and opening the layout offers to find them
  const without = await start(false);
  await openExample(without.page);
  await saveAs(without.page, 'bare/skirt');
  await waitForStatus(without.page, 'Saved skirt.slayout');
  await saveAgain(without.page, 'bare/skirt.slayout');
  assert.deepEqual(without.asked, [ASK_PATTERN], 'asked once, the set already there');
  assert.equal(library.versions('bare/skirt.slayout'), 2, 'saved twice');
  assert.equal(library.read('bare/circle-skirt.sloper'), undefined, 'the pattern left out');
  await without.page.close();
  library.write('other/skirt.slayout', library.read('bare/skirt.slayout') ?? '');

  // One on this computer is saved beside the layout
  const find = await start();
  await openFromLibrary(find.page, ['bare'], 'bare/skirt.slayout');
  await waitForStatus(find.page, MISSING);
  // Cancelled, it is still offered
  await find.page.click('#status button');
  await waitForDialog(find.page);
  await find.page.click('.library-cancel');
  await waitForStatus(find.page, MISSING);
  await writeOpfs(find.page, 'mine/circle-skirt.sloper', pattern);
  await queuePicks(find.page, 'mine/circle-skirt.sloper');
  await find.page.click('#status button');
  await waitForDialog(find.page);
  await find.page.click('.library-local');
  await waitFor(() => library.read('bare/circle-skirt.sloper') !== undefined, 'the pattern saved beside the layout');
  await find.page.close();
  assert.deepEqual(find.asked, [ASK_PATTERN], 'offered to save it');
  assert.equal(library.read('bare/circle-skirt.sloper'), pattern, 'and did');

  // One elsewhere in cloud storage is used where it is
  const elsewhere = await start();
  await openFromLibrary(elsewhere.page, ['other'], 'other/skirt.slayout');
  await waitForStatus(elsewhere.page, MISSING);
  await elsewhere.page.click('#status button');
  await waitForDialog(elsewhere.page);
  await elsewhere.page.waitForSelector('.library-up:not([disabled])', { timeout: TIMEOUT_MS });
  await elsewhere.page.click('.library-up');
  await openInDialog(elsewhere.page, ['mine'], 'mine/circle-skirt.sloper');
  await waitForAll(elsewhere.page);
  await pressWithMod(elsewhere.page, 's');
  await waitForStatus(elsewhere.page, 'Saved skirt.slayout');
  assert.equal(recordedPattern('other/skirt.slayout'), '../mine/circle-skirt.sloper', 'recorded where it is');
  assert.deepEqual(elsewhere.asked, [], 'nothing to save');
  await elsewhere.page.close();

  // A different file already there is left alone
  library.write('taken/circle-skirt.sloper', sizes);
  const taken = await start();
  await openExample(taken.page);
  await saveAs(taken.page, 'taken/skirt');
  await waitForStatus(
    taken.page,
    'Saved skirt.slayout. Cloud storage already has a different circle-skirt.sloper where the layout looks for it',
  );
  assert.equal(library.versions('taken/circle-skirt.sloper'), 1, 'not written over');
  assert.deepEqual(taken.asked, [], 'nothing asked');
  await taken.page.close();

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
    'Library sources: saved an example layout with its pattern and set and opened it with them; recorded them ' +
      'where they were after Save as; put a set whose path left cloud storage beside the layout; asked once when ' +
      'they were left out; found them on this computer and in cloud storage; left a different file alone; said ' +
      'the server was in trouble.',
  );
} finally {
  await browser.close();
  publish.close();
}
