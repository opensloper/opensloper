// The host's pages for the user's files (issue #466), against the stand-in
// server (fakeLibrary.ts): with `manage` in storage.json, the cloud storage
// dialog's Manage files… opens them at the folder shown, and coming back to
// the tab lists the folder again; each app's Manage file… opens them at the
// file open from cloud storage, and is not there for another file. Without
// `manage`, or with one on another origin, neither is shown.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeLibrary } from './fakeLibrary.ts';
import {
  launchBrowser,
  openInDialog,
  pressWithMod,
  serveApp,
  TIMEOUT_MS,
  waitForData,
  waitForDialog,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const EXAMPLES = '../docs/examples';
const MANAGE = '/files/';
const MANAGE_FILE = '#toolbar button[title^="Open this file\'s page in cloud storage"]';

const library = new FakeLibrary();
library.write(
  'mine/circle-skirt.sloper',
  (await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8')).replace(
    '"../measurements/size-table.slm"',
    '"size-table.slm"',
  ),
);
library.write('mine/size-table.slm', await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8'));
library.write('mine/skirt.slayout', await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8'));
const design = await serveApp({ handle: library.handle });
const publish = await serveApp({ root: 'out/publish', handle: library.handle });
const measurements = await serveApp({ root: 'out/measurements', handle: library.handle });
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

// A page whose new tabs are noted rather than opened, as the stand-in has no pages of its own
async function visit(port: number, open = ''): Promise<Page> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  await page.evaluateOnNewDocument(() => {
    const tabs: string[] = [];
    Reflect.set(window, 'openedTabs', tabs);
    window.open = (url?: string | URL): null => {
      tabs.push(String(url));
      return null;
    };
  });
  const query = open === '' ? '' : `?open=${encodeURIComponent(open)}`;
  await page.goto(`http://127.0.0.1:${String(port)}/${query}`);
  await waitForData(page, 'ready', 'true');
  return page;
}

// The tabs the page opened, as paths with their queries
async function opened(page: Page): Promise<string[]> {
  const tabs = await page.evaluate((): unknown => Reflect.get(window, 'openedTabs'));
  return (Array.isArray(tabs) ? tabs : []).map((tab) => {
    const url = new URL(String(tab));
    return `${url.pathname}${url.search}`;
  });
}

async function shown(page: Page, selector: string): Promise<boolean> {
  return page.$eval(selector, (element) => element instanceof HTMLElement && element.offsetParent !== null);
}

async function checkWithout(manage: string | undefined): Promise<void> {
  library.manage = manage;
  const without = await visit(design.port, 'mine/circle-skirt.sloper');
  await waitForStatus(without, 'Measurements from size-table.slm');
  assert.equal(await shown(without, MANAGE_FILE), false, `no Manage file… with ${String(manage)}`);
  await pressWithMod(without, 'o');
  await waitForDialog(without);
  assert.equal(await shown(without, '.library-manage'), false, `no Manage files… with ${String(manage)}`);
  await without.close();
}

try {
  library.manage = MANAGE;

  // The dialog's Manage files… opens the host's pages at the folder shown
  const page = await visit(design.port);
  assert.equal(await shown(page, MANAGE_FILE), false, 'no file open yet');
  await pressWithMod(page, 'o');
  await waitForDialog(page);
  await page.waitForSelector('.library-list li[data-folder="mine"]', { timeout: TIMEOUT_MS });
  await page.click('.library-manage');
  await page.click('.library-list li[data-folder="mine"]');
  await page.waitForSelector('.library-list li[data-path="mine/circle-skirt.sloper"]', { timeout: TIMEOUT_MS });
  await page.click('.library-manage');
  assert.deepEqual(await opened(page), ['/files/?path=', '/files/?path=mine'], 'at the folder shown');

  // Back in the tab, the folder is listed again
  library.write('mine/new.sloper', library.read('mine/circle-skirt.sloper') ?? '');
  await page.evaluate(() => {
    document.dispatchEvent(new Event('visibilitychange'));
  });
  await page.waitForSelector('.library-list li[data-path="mine/new.sloper"]', { timeout: TIMEOUT_MS });

  // Design's Manage file… opens them at the pattern open
  await openInDialog(page, [], 'mine/circle-skirt.sloper');
  await waitForStatus(page, 'Measurements from size-table.slm');
  assert.equal(await shown(page, MANAGE_FILE), true, 'shown for a file in cloud storage');
  await page.click(MANAGE_FILE);
  assert.equal((await opened(page)).at(-1), '/files/?path=mine%2Fcircle-skirt.sloper', 'at the pattern');
  // Not for an example, which is in no storage
  await page.select('#examples', 'bodice-block/bodice-buttons.sloper');
  await waitForStatus(page, 'Measurements from bodice.slm');
  assert.equal(await shown(page, MANAGE_FILE), false, 'not for an example');
  await page.close();

  // Publish and Measurements, at the file open
  const layoutPage = await visit(publish.port, 'mine/skirt.slayout');
  await layoutPage.waitForFunction(() => document.title.startsWith('circle-skirt — '), { timeout: TIMEOUT_MS });
  await layoutPage.click(MANAGE_FILE);
  assert.deepEqual(await opened(layoutPage), ['/files/?path=mine%2Fskirt.slayout'], 'at the layout');
  await layoutPage.close();
  const setPage = await visit(measurements.port, 'mine/size-table.slm');
  await waitForStatus(setPage, 'Opened size-table.slm');
  await setPage.click(MANAGE_FILE);
  assert.deepEqual(await opened(setPage), ['/files/?path=mine%2Fsize-table.slm'], 'at the set');
  await setPage.close();

  // Without manage, or with one on another origin, neither is shown
  await checkWithout(undefined);
  await checkWithout('https://example.com/files/');

  // Files looked for that are not there (404) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of 404/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Library manage: Manage files… opened the host pages at the folder shown, and the folder was listed again on ' +
      'coming back; Manage file… opened them at the pattern, layout and set open, and not for an example; neither ' +
      'was shown without manage or with one on another origin.',
  );
} finally {
  await browser.close();
  design.close();
  publish.close();
  measurements.close();
}
