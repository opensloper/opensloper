// A file in cloud storage changed or gone on the host's pages while an app
// has it open (issue #466), against the stand-in server (fakeCloud.ts).
// Saving a file deleted or renamed there puts it back under its old name and
// says so (issue #501); one whose folder is gone too is refused, with Save
// as, which keeps the work; saving one changed there offers to open that
// version, asking before the changes here are dropped, or Save as. A dialog
// says so, and the status bar after it (issue #502), as they do a write the
// server refuses or does not answer. In Design, Publish and Measurements.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import {
  answerSaveFailed,
  launchBrowser,
  nameInFilesTab,
  pressWithMod,
  saveAsInFilesTab,
  serveApp,
  status,
  TIMEOUT_MS,
  waitForData,
  waitForSaveFailed,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const EXAMPLES = '../docs/examples';
const GONE = 'was not saved: its folder is no longer in cloud storage';
const PUT_BACK = 'It had been moved, renamed or deleted in cloud storage, so it was put back';
const UNREACHABLE = 'was not saved: cloud storage cannot be reached';
const CHANGED = 'was not saved: it was changed in cloud storage since it was opened';

const cloud = new FakeCloud();
const skirt = (await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8')).replace(
  '"../measurements/size-table.slm"',
  '"size-table.slm"',
);
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
cloud.write('mine/size-table.slm', sizes);
cloud.write('mine/gone.sloper', skirt);
cloud.write('mine/changed.sloper', skirt);
cloud.write('mine/circle-skirt.sloper', skirt);
cloud.write('mine/skirt.slayout', await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8'));
cloud.write('lost/size-table.slm', sizes);
cloud.write('lost/skirt.sloper', skirt);
cloud.write('sets/set.slm', sizes);
for (const name of ['size-table.slm', 'circle-skirt.sloper', 'skirt.slayout']) {
  cloud.write(`away/${name}`, cloud.read(`mine/${name}`) ?? '');
}
const design = await serveApp({ handle: cloud.handle });
const publish = await serveApp({ root: 'out/publish', handle: cloud.handle });
const measurements = await serveApp({ root: 'out/measurements', handle: cloud.handle });
const browser = await launchBrowser();
const GONE_BUTTONS = ['Save as…', 'Cancel'];
const CHANGED_BUTTONS = ['Open that version', 'Save as…', 'Cancel'];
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

// Names the set, a change to it
async function nameSet(page: Page, name: string): Promise<void> {
  await page.click('#set-name', { count: 3 });
  await page.keyboard.type(name);
  await page.keyboard.press('Enter');
  await waitForData(page, 'undo', 'Change name');
}

// Publish open at the layout, with a change to it
async function visitLayout(path: string): Promise<{ page: Page; asked: string[] }> {
  const { page, asked } = await visit(publish.port, path);
  await page.waitForFunction(() => document.title.startsWith('circle-skirt (Test Cloud) — '), { timeout: TIMEOUT_MS });
  await page.click('.side-column button[data-tab="output"]');
  await page.waitForSelector('.output select[name="paper"] option[value="A3"]', { timeout: TIMEOUT_MS });
  await page.select('.output select[name="paper"]', 'A3');
  await page.waitForFunction(() => document.title.startsWith('•'), { timeout: TIMEOUT_MS });
  return { page, asked };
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

try {
  // Design: deleted there, Save puts it back
  const deleted = await visit(design.port, 'mine/gone.sloper');
  await waitForStatus(deleted.page, 'Measurements from size-table.slm');
  await addPoint(deleted.page);
  cloud.remove('mine/gone.sloper');
  await pressWithMod(deleted.page, 's');
  await waitForStatus(deleted.page, `Saved gone.sloper. ${PUT_BACK}`);
  await waitForData(deleted.page, 'modified', 'false');
  const back = cloud.read('mine/gone.sloper');
  assert.ok(back !== undefined && back !== skirt, 'the work put back');

  // Renamed there: put back under its old name, the renamed one left as it was
  cloud.move('mine/gone.sloper', 'mine/renamed.sloper');
  await addPoint(deleted.page);
  await pressWithMod(deleted.page, 's');
  await waitForStatus(deleted.page, `Saved gone.sloper. ${PUT_BACK}`);
  const again = cloud.read('mine/gone.sloper');
  assert.ok(again !== undefined && again !== back, 'the later work put back');
  assert.equal(cloud.read('mine/renamed.sloper'), back, 'the renamed file is unchanged');

  // Saved again, it is a save as any other
  await addPoint(deleted.page);
  await pressWithMod(deleted.page, 's');
  await waitForData(deleted.page, 'modified', 'false');
  assert.equal(await status(deleted.page), 'Saved gone.sloper');

  // Deleted and made again there: another version, so not saved over
  cloud.remove('mine/gone.sloper');
  cloud.write('mine/gone.sloper', skirt);
  await addPoint(deleted.page);
  await pressWithMod(deleted.page, 's');
  await waitForStatus(deleted.page, `gone.sloper ${CHANGED}`);
  assert.equal(cloud.read('mine/gone.sloper'), skirt, 'the one made there is kept');
  // Escape closes the dialog and keeps the work, and the status bar's buttons
  await waitForSaveFailed(deleted.page, `gone.sloper ${CHANGED}`, CHANGED_BUTTONS, 'Save as…');
  await deleted.page.keyboard.press('Escape');
  await deleted.page.waitForFunction(() => document.querySelector('.save-failed-dialog') === null, {
    timeout: TIMEOUT_MS,
  });
  assert.ok((await status(deleted.page)).startsWith(`gone.sloper ${CHANGED}`), 'still said');
  await waitForData(deleted.page, 'modified', 'true');

  // The server's own reason, and a server that does not answer, with nothing to do but OK
  cloud.refused.set('mine/gone.sloper', 'Your plan is full.');
  await pressWithMod(deleted.page, 's');
  await waitForSaveFailed(deleted.page, 'Your plan is full.', ['OK'], 'OK');
  // The save key does nothing under the dialog
  await pressWithMod(deleted.page, 's');
  await waitForSaveFailed(deleted.page, 'Your plan is full.', ['OK'], 'OK');
  await answerSaveFailed(deleted.page, 'OK');
  cloud.refused.clear();
  cloud.writesAnswered = false;
  await pressWithMod(deleted.page, 's');
  await waitForSaveFailed(deleted.page, `gone.sloper ${UNREACHABLE}`, ['OK'], 'OK');
  await answerSaveFailed(deleted.page, 'OK');
  cloud.writesAnswered = true;
  await waitForData(deleted.page, 'modified', 'true');
  assert.deepEqual(deleted.asked, [], 'nothing asked');
  // Taken from there, so no work is left over for the next page
  await pressWithMod(deleted.page, 's');
  await waitForSaveFailed(deleted.page, `gone.sloper ${CHANGED}`, CHANGED_BUTTONS, 'Save as…');
  await answerSaveFailed(deleted.page, 'Open that version');
  await waitForData(deleted.page, 'modified', 'false');
  await deleted.page.close();

  // Its folder deleted there: refused, and Save as keeps the work
  const lost = await visit(design.port, 'lost/skirt.sloper');
  await waitForStatus(lost.page, 'Measurements from size-table.slm');
  await addPoint(lost.page);
  cloud.removeFolder('lost');
  await pressWithMod(lost.page, 's');
  await waitForStatus(lost.page, `skirt.sloper ${GONE}`);
  assert.equal(cloud.read('lost/skirt.sloper'), undefined, 'not put back');
  // Cancelled, the status bar's button still does it
  await waitForSaveFailed(lost.page, `skirt.sloper ${GONE}`, GONE_BUTTONS, 'Save as…');
  await answerSaveFailed(lost.page, 'Cancel');
  await waitForData(lost.page, 'modified', 'true');
  await statusButton(lost.page, 'Save as…');
  // The Files tab shows the top, as the folder is gone
  await nameInFilesTab(lost.page, 'kept');
  await waitForStatus(lost.page, 'Saved kept.sloper');
  const kept = cloud.read('kept.sloper');
  assert.ok(kept !== undefined && kept !== skirt, 'the work kept');

  // Its measurement file refused beside it: said in the dialog, and the pattern not written
  cloud.refused.set('copies/size-table.slm', 'Your plan is full.');
  await saveAsInFilesTab(lost.page, 'copies/skirt');
  await waitForSaveFailed(lost.page, 'Your plan is full.', ['OK'], 'OK');
  await answerSaveFailed(lost.page, 'OK');
  cloud.refused.clear();
  assert.equal(cloud.read('copies/skirt.sloper'), undefined, 'the pattern not written');
  await lost.page.close();

  // Changed there: Open that version asks before the changes here are dropped
  const changed = await visit(design.port, 'mine/changed.sloper');
  await waitForStatus(changed.page, 'Measurements from size-table.slm');
  await addPoint(changed.page);
  cloud.write('mine/changed.sloper', `${skirt}\n`);
  await pressWithMod(changed.page, 's');
  await waitForStatus(changed.page, `changed.sloper ${CHANGED}`);
  await waitForSaveFailed(changed.page, `changed.sloper ${CHANGED}`, CHANGED_BUTTONS, 'Save as…');
  await answerSaveFailed(changed.page, 'Open that version');
  await waitForData(changed.page, 'modified', 'false');
  assert.deepEqual(changed.asked, ['The pattern has changes not saved. Drop them?'], 'asked first');
  // Saved from that version, it is saved over it
  await addPoint(changed.page);
  await pressWithMod(changed.page, 's');
  await waitForStatus(changed.page, 'Saved changed.sloper');
  assert.equal(cloud.versions('mine/changed.sloper'), 3, 'saved over the version there');
  await changed.page.close();

  // Publish: a layout changed there
  const layout = await visitLayout('mine/skirt.slayout');
  cloud.write('mine/skirt.slayout', `${cloud.read('mine/skirt.slayout') ?? ''}\n`);
  await pressWithMod(layout.page, 's');
  await waitForStatus(layout.page, `skirt.slayout ${CHANGED}`);
  await waitForSaveFailed(layout.page, `skirt.slayout ${CHANGED}`, CHANGED_BUTTONS, 'Save as…');
  await answerSaveFailed(layout.page, 'Open that version');
  await layout.page.waitForFunction(() => !document.title.startsWith('•'), { timeout: TIMEOUT_MS });
  assert.deepEqual(layout.asked, ['The layout has changes not saved. Drop them?'], 'asked first');
  await layout.page.close();

  // Publish: a layout deleted there is put back
  const layoutGone = await visitLayout('mine/skirt.slayout');
  cloud.remove('mine/skirt.slayout');
  await pressWithMod(layoutGone.page, 's');
  await waitForStatus(layoutGone.page, `Saved skirt.slayout. ${PUT_BACK}`);
  assert.ok(cloud.read('mine/skirt.slayout')?.includes('A3') === true, 'the layout put back');
  await layoutGone.page.close();

  // Its folder deleted there: copies of its patterns and sets are offered
  // first, and agreed to, they make the folder again, so the layout is saved
  const away = await visitLayout('away/skirt.slayout');
  cloud.removeFolder('away');
  await pressWithMod(away.page, 's');
  await waitForStatus(away.page, `Saved skirt.slayout. ${PUT_BACK}`);
  assert.equal(away.asked.length, 1, 'asked to save copies');
  assert.ok(cloud.read('away/skirt.slayout')?.includes('A3') === true, 'the layout put back');
  assert.ok(cloud.read('away/circle-skirt.sloper') !== undefined, 'with its pattern');
  await away.page.close();

  // Measurements: a set deleted there is put back
  const set = await visit(measurements.port, 'sets/set.slm');
  await waitForStatus(set.page, 'Opened set.slm');
  await nameSet(set.page, 'Anna');
  cloud.remove('sets/set.slm');
  await pressWithMod(set.page, 's');
  await waitForStatus(set.page, `Saved set.slm. ${PUT_BACK}`);
  assert.ok(cloud.read('sets/set.slm')?.includes('Anna') === true, 'the set put back');

  // Its folder deleted there: refused, and Save as keeps the work
  await nameSet(set.page, 'Beth');
  cloud.removeFolder('sets');
  await pressWithMod(set.page, 's');
  await waitForStatus(set.page, `set.slm ${GONE}`);
  await waitForSaveFailed(set.page, `set.slm ${GONE}`, GONE_BUTTONS, 'Save as…');
  await answerSaveFailed(set.page, 'Save as…');
  await nameInFilesTab(set.page, 'beth');
  await waitForStatus(set.page, 'Saved beth.slm');
  assert.ok(cloud.read('beth.slm')?.includes('Beth') === true, 'the work kept');

  // Changed there: Open that version drops the changes here once agreed
  await nameSet(set.page, 'Cara');
  cloud.write('beth.slm', sizes);
  await pressWithMod(set.page, 's');
  await waitForSaveFailed(set.page, `beth.slm ${CHANGED}`, CHANGED_BUTTONS, 'Save as…');
  await answerSaveFailed(set.page, 'Open that version');
  await waitForStatus(set.page, 'Opened beth.slm');
  assert.equal(set.asked.length, 1, 'asked first');
  await set.page.close();

  // A file saved that is not there (409), names and folders looked up (404), a
  // write refused (403) and one dropped are answers the test asks for
  assert.deepEqual(
    watched
      .flat()
      .filter(
        (problem) =>
          !/the server responded with a status of (403|404|409)|ERR_EMPTY_RESPONSE|Failed to fetch/u.test(problem),
      ),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Cloud changed: put back a file deleted or renamed in cloud storage, and kept the work with Save as when ' +
      'its folder was gone; opened the version changed there after asking, then saved over it; in Design, Publish and ' +
      'Measurements.',
  );
} finally {
  await browser.close();
  design.close();
  publish.close();
  measurements.close();
}
