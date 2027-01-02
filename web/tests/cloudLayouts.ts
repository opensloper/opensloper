// The publish app's Files tab beside the toolbar (issue #504), against the
// stand-in server (fakeCloud.ts), as cloudFiles.ts does for the design app.
// The app starts with the tab open, which gives way to Patterns. A layout from
// the cloud saves there with Ctrl+S; the toolbar's Save puts it on this
// computer, and offers copies of its pattern and measurement file, which go
// beside it: not in a folder that does not hold it, and over different files
// only when the user agrees. Opened again from this computer, it finds them.
// A layout started for a pattern in the cloud is saved beside the pattern
// with Ctrl+S; the toolbar's Save records the files by their names, as copies
// beside it have them. Without File System Access all are downloaded.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import {
  clickReplaced,
  failNextWrite,
  launchBrowser,
  nameInFilesTab,
  openInFilesTab,
  pressWithMod,
  queuePicks,
  readOpfs,
  serveApp,
  standInPickers,
  status,
  tabShown,
  TIMEOUT_MS,
  waitFor,
  waitForData,
  waitForNoProblems,
  waitForStatus,
  watchProblems,
  writeOpfs,
} from './browser.ts';

const EXAMPLES = '../docs/examples';
const LAYOUT = 'mine/skirt.slayout';
const SAVE = '#toolbar button[title^="Save the layout on this computer"]';
const TITLE = 'circle-skirt — OpenSloper Publish';
const CLOUD_TITLE = 'circle-skirt (Test Cloud) — OpenSloper Publish';
const LEFT = 'Still in Test Cloud: size-table.slm, circle-skirt.sloper';

const cloud = new FakeCloud();
const pattern = await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8');
const beside = pattern.replace('"../measurements/size-table.slm"', '"size-table.slm"');
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
cloud.write(LAYOUT, await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8'));
cloud.write('mine/circle-skirt.sloper', beside);
cloud.write('mine/size-table.slm', sizes);
// A pattern whose measurement file is in another folder, as one put there by the host's pages may be
cloud.write('patterns/circle-skirt.sloper', pattern);
cloud.write('measurements/size-table.slm', sizes);
const publish = await serveApp({ root: 'out/publish', handle: cloud.handle });
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

async function visit(prepare: () => void, answers: boolean[] = []): Promise<{ page: Page; asked: string[] }> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  const asked: string[] = [];
  page.on('dialog', (dialog) => {
    asked.push(dialog.message());
    void ((answers.shift() ?? true) ? dialog.accept() : dialog.dismiss());
  });
  await page.evaluateOnNewDocument(prepare);
  await page.goto(`http://127.0.0.1:${String(publish.port)}/`);
  await waitForData(page, 'ready', 'true');
  return { page, asked };
}

async function waitForTitle(page: Page, title: string): Promise<void> {
  await page
    .waitForFunction((text) => document.title === text, { timeout: TIMEOUT_MS }, title)
    .catch(async () => {
      assert.equal(await page.title(), title);
    });
}

// A change to the layout: its paper
async function changePaper(page: Page, paper: string): Promise<void> {
  await page.evaluate(() => {
    const tab = document.querySelector('.side-column [data-tab="output"]');
    if (tab instanceof HTMLElement && tab.getAttribute('aria-selected') !== 'true') {
      tab.click();
    }
  });
  await page.waitForSelector(`.output select[name="paper"] option[value="${paper}"]`, { timeout: TIMEOUT_MS });
  await page.select('.output select[name="paper"]', paper);
  await page.waitForFunction(() => document.title.startsWith('•'), { timeout: TIMEOUT_MS });
}

async function saveTitle(page: Page): Promise<string> {
  return page.$eval(SAVE, (button) => (button instanceof HTMLElement ? button.title : ''));
}

try {
  const { page, asked } = await visit(standInPickers, [true, false, true]);
  assert.equal(await tabShown(page), 'files', 'the Files tab at the start');
  await page.waitForSelector('.files-panel .cloud-list li', { timeout: TIMEOUT_MS });
  for (const button of ['.files-save', '.files-save-as']) {
    // oxlint-disable-next-line no-await-in-loop
    assert.ok(await page.$eval(button, (each) => each.matches(':disabled')), `${button} with nothing to save`);
  }

  // From the cloud: its home is there, and Ctrl+S saves there
  await openInFilesTab(page, ['mine'], LAYOUT);
  await waitForTitle(page, CLOUD_TITLE);
  await waitForNoProblems(page);
  assert.equal(await tabShown(page), 'patterns', 'it gives way once a layout is open');
  assert.doesNotMatch(await saveTitle(page), /\)$/u, 'Ctrl+S is not the toolbar’s Save');
  await changePaper(page, 'A3');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved skirt.slayout');
  assert.equal(cloud.versions(LAYOUT), 2, 'saved to the cloud');

  // The toolbar's Save asks where on this computer, and says what stayed behind
  await changePaper(page, 'Letter');
  await writeOpfs(page, 'home/cut/skirt.slayout', '');
  await writeOpfs(page, 'away/other.txt', '');
  await queuePicks(page, 'home/cut/skirt.slayout');
  await page.click(SAVE);
  await waitForStatus(page, 'Saved skirt.slayout on this computer, where');
  assert.ok((await status(page)).includes(LEFT), await status(page));
  assert.equal(cloud.versions(LAYOUT), 2, 'the cloud’s file left alone');
  assert.equal(await page.title(), TITLE, 'its home is this computer');
  assert.match(await saveTitle(page), /\(.*S\)$/u, 'Ctrl+S is the toolbar’s Save again');
  if (process.env.SCREENSHOT !== undefined) {
    await page.screenshot({ path: `${process.env.SCREENSHOT}.png` });
  }
  const button = await (await page.$('#message button'))?.boundingBox();
  const bar = await (await page.$('#message'))?.boundingBox();
  assert.ok(button && bar && button.x + button.width <= bar.x + bar.width, 'Save copies… is in sight');

  // A change takes the offer's place, and the next save makes it again
  await changePaper(page, 'A3');
  await page.waitForFunction(() => document.querySelector('#message button') === null, { timeout: TIMEOUT_MS });
  await pressWithMod(page, 's');
  await waitForStatus(page, `Saved skirt.slayout. ${LEFT}`);

  // Closing the picker leaves the offer; a folder that does not hold the layout is refused
  await clickReplaced(page, '#message button');
  assert.ok((await status(page)).includes(LEFT), 'still offered');
  await queuePicks(page, 'away');
  await clickReplaced(page, '#message button');
  await waitForStatus(page, 'No copies were saved: the folder chosen does not hold skirt.slayout');

  // A folder over it will do; a copy that fails is offered again
  await failNextWrite(page);
  await queuePicks(page, 'home');
  await clickReplaced(page, '#message button');
  await waitForStatus(page, 'Something went wrong: the disk is full');
  assert.ok(await page.$('#message button'), 'offered again after a failure');

  // The folder is not asked for again; a different file there is kept until the user agrees
  await writeOpfs(page, 'home/cut/circle-skirt.sloper', 'another');
  const before = asked.length;
  await clickReplaced(page, '#message button');
  await waitFor(() => asked.length > before, 'the question');
  // The first answer is yes, and the copies go there
  await waitForStatus(page, 'Saved copies of size-table.slm, circle-skirt.sloper');
  assert.deepEqual(
    asked.slice(before),
    ["The layout's folder already has a different circle-skirt.sloper. Replace with the copies from Test Cloud?"],
    'asked once, for the one that differs',
  );
  assert.equal(await readOpfs(page, 'home/cut/size-table.slm'), sizes, 'the set copied');
  assert.equal(await readOpfs(page, 'home/cut/circle-skirt.sloper'), beside, 'the pattern copied');
  assert.equal(await page.title(), TITLE, 'the layout needs no change');

  // Ctrl+S now saves here, and offers nothing more
  await changePaper(page, 'A4');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved skirt.slayout');
  assert.ok(!(await status(page)).includes('Still in'), 'offered once');
  assert.equal(cloud.versions(LAYOUT), 2, 'and not to the cloud');

  // Opened from this computer, it finds the copies, never asking the cloud
  const requests = cloud.requests.length;
  await queuePicks(page, 'home/cut/skirt.slayout');
  await pressWithMod(page, 'o');
  // Once they are found, the pages' summary takes the place of what the save said
  await page.waitForFunction(() => /^\d+ pages/u.test(document.querySelector('#message')?.textContent ?? ''), {
    timeout: TIMEOUT_MS,
  });
  await waitForNoProblems(page);
  assert.ok(
    cloud.requests.slice(requests).every((request) => !request.startsWith('GET file?')),
    'found on this computer',
  );

  // A layout started for a cloud pattern: Ctrl+S asks for a name beside the pattern
  await openInFilesTab(page, ['patterns'], 'patterns/circle-skirt.sloper');
  await waitForStatus(page, 'Started a layout for circle-skirt.sloper');
  // Its set found, in the other folder
  await page.waitForFunction(
    () => document.querySelector('.patterns-list li')?.textContent === 'circle-skirt.sloper, size 8',
    { timeout: TIMEOUT_MS },
  );
  // Read in time for every piece to be placed (issue #508)
  await waitForNoProblems(page);
  assert.doesNotMatch(await saveTitle(page), /\)$/u, 'Ctrl+S goes to the cloud');
  await changePaper(page, 'A3');
  await pressWithMod(page, 's');
  await page.waitForSelector('#files-name', { visible: true, timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');

  // To this computer instead: the pattern's set, in another folder there, is recorded by its name
  await writeOpfs(page, 'new/circle-skirt.slayout', '');
  await queuePicks(page, 'new/circle-skirt.slayout');
  await page.click(SAVE);
  await waitForStatus(page, 'Saved circle-skirt.slayout on this computer');
  assert.ok((await status(page)).includes(LEFT), await status(page));
  // Declined, a different file there is left, and the copies offered again
  await writeOpfs(page, 'new/size-table.slm', 'another');
  await queuePicks(page, 'new');
  await clickReplaced(page, '#message button');
  await waitForStatus(page, "No copies were saved, as the layout's folder has a different size-table.slm");
  assert.equal(await readOpfs(page, 'new/size-table.slm'), 'another', 'left alone');
  await clickReplaced(page, '#message button');
  await waitForStatus(page, 'Saved copies of');
  assert.equal(await readOpfs(page, 'new/circle-skirt.sloper'), beside, 'the pattern names its set beside it');
  await page.close();

  // Started again, Ctrl+S saves it to the cloud beside the pattern
  const started = await visit(standInPickers);
  await openInFilesTab(started.page, ['mine'], 'mine/circle-skirt.sloper');
  await waitForStatus(started.page, 'Started a layout for circle-skirt.sloper');
  await waitForNoProblems(started.page);
  await pressWithMod(started.page, 's');
  await nameInFilesTab(started.page, 'new');
  await waitForStatus(started.page, 'Saved new.slayout');
  assert.equal(cloud.versions('mine/new.slayout'), 1, 'beside the pattern');
  assert.deepEqual(started.asked, [], 'its files are there already');
  await waitForTitle(started.page, CLOUD_TITLE);
  await started.page.close();

  // Without File System Access, the layout and the copies are downloaded
  const plain = await visit(() => {
    for (const name of ['showOpenFilePicker', 'showSaveFilePicker', 'showDirectoryPicker']) {
      Object.defineProperty(window, name, { value: undefined });
    }
    // Called with the original link below
    // oxlint-disable-next-line typescript/unbound-method
    const click = HTMLAnchorElement.prototype.click;
    HTMLAnchorElement.prototype.click = function (): void {
      if (this.download === '') {
        click.call(this);
        return;
      }
      document.body.dataset.downloads = `${document.body.dataset.downloads ?? ''}${this.download} `;
    };
  });
  await openInFilesTab(plain.page, ['mine'], LAYOUT);
  await waitForNoProblems(plain.page);
  await plain.page.click(SAVE);
  await waitForStatus(plain.page, 'Saved skirt.slayout on this computer');
  await plain.page.click('#message button');
  await waitForStatus(plain.page, 'Saved copies of');
  await waitForData(plain.page, 'downloads', 'skirt.slayout size-table.slm circle-skirt.sloper ');
  await plain.page.close();

  // Names looked up that are not there (404) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of 404|the disk is full/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Cloud layouts: Ctrl+S saved a cloud layout there; the toolbar saved it to this computer and copied its pattern ' +
      'and set beside it, not in another folder, and over a different file only when agreed; it opened from here ' +
      'with them; a layout for a cloud pattern was saved beside it; downloaded without File System Access.',
  );
} finally {
  await browser.close();
  publish.close();
}
