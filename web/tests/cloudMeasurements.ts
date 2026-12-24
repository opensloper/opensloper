// The measurements app's Files tab beside the toolbar (issue #504), against
// the stand-in server (fakeCloud.ts), as cloudFiles.ts does for the design
// app. A set from the cloud saves there with Ctrl+S, its title and the
// buttons' hints saying so; the toolbar's Save puts it on this computer,
// which is then its home; Save as in the tab puts it back in the cloud, and
// Ctrl+Shift+S asks for a name there. A change made there meanwhile is not
// overwritten. An example goes to this computer.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import {
  assertStartsWithExamples,
  answerSaveFailed,
  launchBrowser,
  nameInFilesTab,
  openExample,
  openInFilesTab,
  pressWithMod,
  queuePicks,
  readOpfs,
  saveAsInFilesTab,
  serveApp,
  standInPickers,
  tabShown,
  waitForData,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const SET = 'mine/set.slm';
const SAVE = '#toolbar button[title^="Save the measurement set"]';

const cloud = new FakeCloud();
cloud.write(SET, await readFile('../docs/examples/skirt-block/skirt.slm', 'utf8'));
const app = await serveApp({ root: 'out/measurements', handle: cloud.handle });
const browser = await launchBrowser();

// A change to the set: its name
async function rename(page: Page, name: string): Promise<void> {
  await page.click('#set-name', { count: 3 });
  await page.keyboard.type(name);
  await page.keyboard.press('Enter');
  await page.waitForFunction(() => document.title.startsWith('•'));
}

async function saveTitle(page: Page): Promise<string> {
  return page.$eval(SAVE, (button) => (button instanceof HTMLElement ? button.title : ''));
}

try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  const problems = watchProblems(page);
  page.on('dialog', (dialog) => {
    void dialog.accept();
  });
  await page.evaluateOnNewDocument(standInPickers);
  await page.goto(`http://127.0.0.1:${String(app.port)}/`);
  await waitForData(page, 'ready', 'true');
  await assertStartsWithExamples(page);
  for (const button of ['.files-save', '.files-save-as']) {
    // oxlint-disable-next-line no-await-in-loop
    assert.ok(await page.$eval(button, (each) => each.matches(':disabled')), `${button} with nothing to save`);
  }

  // From the cloud: its home is there, and Ctrl+S saves there
  await openInFilesTab(page, ['mine'], SET);
  await waitForStatus(page, 'Opened set.slm');
  assert.equal(await page.title(), 'set.slm (Test Cloud) — OpenSloper Measurements', 'the title says where');
  assert.equal(await tabShown(page), 'body', 'the Files tab gives way to Body');
  assert.doesNotMatch(await saveTitle(page), /\)$/u, 'Ctrl+S is not the toolbar’s Save');
  await rename(page, 'Anna');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved set.slm');
  assert.equal(cloud.versions(SET), 2, 'saved to the cloud');
  assert.match(cloud.read(SET) ?? '', /"Anna"/u);

  // The toolbar's Save asks where on this computer, which is then its home
  await rename(page, 'Beth');
  await queuePicks(page, 'sets/here.slm');
  await page.evaluate(async () => {
    await (await navigator.storage.getDirectory()).getDirectoryHandle('sets', { create: true });
  });
  await page.click(SAVE);
  await waitForStatus(page, 'Saved here.slm on this computer, where');
  assert.match(await readOpfs(page, 'sets/here.slm'), /"Beth"/u);
  assert.equal(cloud.versions(SET), 2, 'the cloud’s file left alone');
  assert.equal(await page.title(), 'here.slm — OpenSloper Measurements');
  assert.match(await saveTitle(page), /\(.*S\)$/u, 'Ctrl+S is the toolbar’s Save again');
  await rename(page, 'Cara');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved here.slm');
  await page.waitForFunction(() => !document.title.startsWith('•'));
  assert.match(await readOpfs(page, 'sets/here.slm'), /"Cara"/u, 'saved here again, with no question');

  // Save as in the tab puts it back in the cloud, in the folder shown
  await saveAsInFilesTab(page, 'back');
  await waitForStatus(page, 'Saved back.slm in Test Cloud, where');
  assert.match(cloud.read('mine/back.slm') ?? '', /"Cara"/u);
  assert.equal(await page.title(), 'back.slm (Test Cloud) — OpenSloper Measurements');
  await page.waitForSelector('.files-panel .cloud-list li[data-path="mine/back.slm"]');

  // Ctrl+Shift+S asks for a name there
  await page.click('.side-column [data-tab="body"]');
  await page.keyboard.down('Shift');
  await pressWithMod(page, 'S');
  await page.keyboard.up('Shift');
  await nameInFilesTab(page, 'again');
  await waitForStatus(page, 'Saved again.slm');
  assert.equal(cloud.versions('mine/again.slm'), 1);

  // Changed there meanwhile, it is not overwritten
  const elsewhere = `${cloud.read('mine/again.slm') ?? ''}\n`;
  cloud.write('mine/again.slm', elsewhere);
  await rename(page, 'Dora');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'again.slm was not saved: it was changed in cloud storage');
  assert.equal(cloud.read('mine/again.slm'), elsewhere, 'the change there kept');
  await answerSaveFailed(page, 'Cancel');

  // An example has no home, so Ctrl+S saves it to this computer
  await openExample(page, 'measurements/person.slm');
  await waitForStatus(page, 'Opened person.slm');
  const writes = cloud.requests.filter((request) => request.startsWith('PUT')).length;
  await queuePicks(page, 'sets/person.slm');
  await pressWithMod(page, 's');
  await waitForStatus(page, 'Saved person.slm');
  assert.match(await readOpfs(page, 'sets/person.slm'), /"Sam"/u);
  assert.equal(cloud.requests.filter((request) => request.startsWith('PUT')).length, writes, 'not to the cloud');

  if ((process.env.SCREENSHOT ?? '') !== '') {
    await openInFilesTab(page, ['mine'], SET);
    await waitForStatus(page, 'Opened set.slm');
    await page.screenshot({ path: `${process.env.SCREENSHOT ?? ''}.png` });
  }
  // A new file's name looked up (404) and a change made elsewhere (409) are answers the test asks for
  assert.deepEqual(
    problems.filter((problem) => !/the server responded with a status of (404|409)/u.test(problem)),
    [],
  );
  console.log(
    'Cloud measurements: Ctrl+S saved a set where it came from; the toolbar saved it to this computer and the Files ' +
      'tab back to the cloud; a change made there was kept; an example went to this computer.',
  );
} finally {
  await browser.close();
  app.close();
}
