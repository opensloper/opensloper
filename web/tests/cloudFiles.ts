// The design app's Files tab beside the toolbar (issue #504), against the
// stand-in server (fakeCloud.ts): the toolbar is this computer and the tab
// cloud storage, whatever file is open. A pattern from the cloud saves there
// with Ctrl+S; the toolbar's Save asks where on this computer, which is then
// where Ctrl+S saves, with the cloud's file left alone and a copy of the
// measurement file offered; and the tab's Save takes it back the same way.
// The copy is offered again after one that failed and at each save until it is
// made. Save as… can be cancelled, and is when another file opens; a file is
// opened as it now is, though listed before it changed. A new pattern is saved to this computer, and
// without File System Access the toolbar's Save downloads.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import {
  failNextWrite,
  launchBrowser,
  nameInFilesTab,
  openExample,
  openInFilesTab,
  pressWithMod,
  queuePicks,
  readOpfs,
  serveApp,
  showFilesTab,
  standInPickers,
  TIMEOUT_MS,
  waitForData,
  waitForStatus,
  watchProblems,
  writeOpfs,
} from './browser.ts';

const EXAMPLES = '../docs/examples';
const PATTERN = 'mine/skirt.sloper';
const SAVE = '#toolbar button[title^="Save the pattern on this computer"]';

const cloud = new FakeCloud();
const skirt = (await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8')).replace(
  '"../measurements/size-table.slm"',
  '"size-table.slm"',
);
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
cloud.write(PATTERN, skirt);
cloud.write('mine/size-table.slm', sizes);
const design = await serveApp({ handle: cloud.handle });
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

async function visit(prepare: () => void): Promise<Page> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  await page.evaluateOnNewDocument(prepare);
  await page.goto(`http://127.0.0.1:${String(design.port)}/`);
  await waitForData(page, 'ready', 'true');
  return page;
}

// Points go along the canvas's bottom edge, each well clear of the last
let pointsAdded = 0;

async function addPoint(page: Page): Promise<void> {
  const box = await (await page.$('#canvas'))?.boundingBox();
  assert.ok(box !== null && box !== undefined, 'the canvas has a place');
  const [x, y] = [box.x + box.width - 30 - 40 * pointsAdded, box.y + box.height - 30];
  pointsAdded += 1;
  await page.keyboard.press('p');
  await page.mouse.move(x, y);
  await page.mouse.click(x, y);
  await waitForData(page, 'modified', 'true');
}

async function saveTitle(page: Page): Promise<string> {
  return page.$eval(SAVE, (button) => (button instanceof HTMLElement ? button.title : ''));
}

async function openNow(page: Page): Promise<string> {
  return page.$eval('.files-open-now', (line) => line.textContent);
}

try {
  const page = await visit(standInPickers);
  assert.ok(await page.$eval('.files-panel', (panel) => panel.checkVisibility()), 'the Files tab at the start');
  assert.equal(await openNow(page), 'No file from Test Cloud is open');
  assert.match(await saveTitle(page), /\(.*S\)$/u, 'Ctrl+S saves a new pattern to this computer');

  // From the cloud: its home is there, and Ctrl+S saves there
  await openInFilesTab(page, ['mine'], PATTERN);
  await waitForStatus(page, 'Measurements from size-table.slm');
  assert.equal(await page.title(), 'skirt.sloper (Test Cloud) — OpenSloper', 'the title says where');
  assert.equal(await openNow(page), `Open now: ${PATTERN}`);
  assert.doesNotMatch(await saveTitle(page), /\)$/u, 'Ctrl+S is not the toolbar’s Save now');
  await addPoint(page);
  assert.equal(await openNow(page), `Open now: ${PATTERN} •`, 'with changes');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved skirt.sloper');
  assert.equal(cloud.versions(PATTERN), 2, 'saved to the cloud');

  // The toolbar's Save asks where on this computer, and never asks the server
  await addPoint(page);
  const asked = cloud.requests.length;
  await writeOpfs(page, 'mine/skirt.sloper', '');
  await writeOpfs(page, 'mine/size-table.slm', '');
  await queuePicks(page, 'mine/skirt.sloper');
  await page.click(SAVE);
  await waitForStatus(page, 'Saved skirt.sloper on this computer, where');
  const status = await page.$eval('#status', (line) => line.textContent);
  assert.ok(status.includes('Its measurement file size-table.slm is still in Test Cloud'), status);
  assert.equal(cloud.versions(PATTERN), 2, 'the cloud’s file left alone');
  assert.ok(
    cloud.requests.slice(asked).every((request) => !/^(?:PUT|GET file\?)/u.test(request)),
    'nothing read from or written to the cloud',
  );
  assert.equal(await page.title(), 'skirt.sloper — OpenSloper', 'its home is this computer');
  assert.match(await saveTitle(page), /\(.*S\)$/u, 'Ctrl+S is the toolbar’s Save again');

  // A copy that fails is offered again, and so is one not made by the next save
  await failNextWrite(page);
  await queuePicks(page, 'mine/size-table.slm');
  await page.click('#status button');
  await waitForStatus(page, 'Something went wrong: the disk is full');
  assert.ok(await page.$('#status button'), 'offered again after a failure');
  await addPoint(page);
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved skirt.sloper. Its measurement file size-table.slm is still in Test Cloud');

  // A copy of the measurement file goes beside it
  await queuePicks(page, 'mine/size-table.slm');
  await page.click('#status button');
  await waitForStatus(page, 'Saved size-table.slm');
  assert.equal(await readOpfs(page, 'mine/size-table.slm'), sizes, 'the set copied');
  await waitForData(page, 'modified', 'false');

  // Ctrl+S now saves here
  await addPoint(page);
  const before = await readOpfs(page, 'mine/skirt.sloper');
  await pressWithMod(page, 's');
  await waitForData(page, 'modified', 'false');
  assert.notEqual(await readOpfs(page, 'mine/skirt.sloper'), before, 'saved to this computer');
  assert.equal(cloud.versions(PATTERN), 2, 'and not to the cloud');

  // The tab's Save asks where there; cancelled, nothing is saved
  await showFilesTab(page);
  await page.waitForSelector('.files-save:not([disabled])', { timeout: TIMEOUT_MS });
  await page.click('.files-save');
  await page.waitForSelector('#files-name', { visible: true, timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');
  assert.equal(await page.$eval('#files-name', (box) => box.checkVisibility()), false, 'cancelled');
  await page.click('.files-save');
  await nameInFilesTab(page, 'back');
  await waitForStatus(page, 'Saved back.sloper in Test Cloud, where');
  assert.equal(cloud.versions('mine/back.sloper'), 1, 'saved to the cloud, in the folder shown');
  assert.equal(await page.title(), 'back.sloper (Test Cloud) — OpenSloper', 'its home is there again');
  await page.waitForSelector('.files-panel .cloud-list li[data-path="mine/back.sloper"]', { timeout: TIMEOUT_MS });

  // Saved again from the tab, then opened from its list, it is the version saved last
  await addPoint(page);
  await page.click('.files-save');
  await waitForData(page, 'modified', 'false');
  assert.equal(cloud.versions('mine/back.sloper'), 2, 'the tab’s Save');

  // Another file opened ends Save as…, which had the last one's name
  await page.click('.files-save-as');
  await page.waitForSelector('#files-name', { visible: true, timeout: TIMEOUT_MS });
  await openExample(page, 'tote-bag/tote-bag.sloper');
  await page.waitForFunction(() => document.title.startsWith('tote-bag.sloper'), { timeout: TIMEOUT_MS });
  assert.equal(await page.$eval('#files-name', (box) => box.checkVisibility()), false, 'no name left to save under');

  // Changed there since the folder was listed, a file opens as it now is, and so can be saved
  await showFilesTab(page);
  const listed = '.files-panel .cloud-list li[data-path="mine/back.sloper"]';
  await page.waitForSelector(listed, { visible: true, timeout: TIMEOUT_MS });
  cloud.write('mine/back.sloper', cloud.read('mine/back.sloper') ?? '');
  await page.click(listed);
  await page.click('.files-open');
  await page.waitForFunction(() => document.title.startsWith('back.sloper'), { timeout: TIMEOUT_MS });
  await waitForStatus(page, 'Measurements from size-table.slm');
  await addPoint(page);
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved back.sloper');
  assert.equal(cloud.versions('mine/back.sloper'), 4, 'saved over the version opened');
  await page.close();

  // Without File System Access, the toolbar's Save downloads, with no dialog
  const plain = await visit(() => {
    for (const name of ['showOpenFilePicker', 'showSaveFilePicker', 'showDirectoryPicker']) {
      Object.defineProperty(window, name, { value: undefined });
    }
    // A download is made from an object URL
    const original = URL.createObjectURL.bind(URL);
    URL.createObjectURL = (source): string => {
      document.body.dataset.downloaded = 'true';
      return original(source);
    };
  });
  await openExample(plain, 'circle-skirt/circle-skirt.sloper');
  await waitForStatus(plain, 'Measurements from size-table.slm');
  await plain.click(SAVE);
  await waitForData(plain, 'downloaded', 'true');
  await waitForStatus(plain, 'Saved circle-skirt.sloper');
  await plain.close();

  // Names looked up that are not there (404) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of 404|the disk is full/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Cloud files: Ctrl+S saved a cloud pattern there; the toolbar saved it to this computer, left the cloud’s file ' +
      'alone, moved Ctrl+S here and copied the measurement file; the Files tab’s Save asked for a name, was ' +
      'cancelled, then took it back; the latest version opened; downloaded without File System Access.',
  );
} finally {
  await browser.close();
  design.close();
}
