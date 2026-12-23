// Drives the built Drape viewer in headless Chromium (issue #451): the page
// asks for a fit view until one is open; one opens with Open…, listing its
// pieces with their colours and summaries, and a click highlights a piece,
// a second click clearing it. The 3D view draws the copies and the body; the
// toolbar turns it, colours it by stretch, ease or material with a legend,
// and hides the body, and a fit view with neither body nor ease offers
// neither. A piece chosen shows its flat map, its mesh as drafted. The
// guide's example opens from the Files tab, and the viewer works offline. A file the engine finds is not a valid fit
// view, or whose name is not JSON, is refused with the open one kept, and
// a file dropped on the page opens as Open… does. SCREENSHOT, as in
// design.ts, keeps the page at the end.
// With cloud storage, on the stand-in server (fakeCloud.ts, issue #467),
// the Files tab lists its fit views only and opens one, with nothing to save
// it with, and Open… is still the machine's; ?open=PATH opens one kept there, says a file
// of another kind, and signed out, Sign in comes back with the path. With
// none, ?open= says the site has no cloud storage.
import assert from 'node:assert/strict';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { Browser, Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import {
  assertUpdateHidden,
  assertStartsWithExamples,
  checkHelp,
  launchBrowser,
  openExample,
  openInFilesTab,
  serveApp,
  showFilesTab,
  status,
  tabShown,
  waitForData,
  waitForStatus,
  watchProblems,
} from './browser.ts';

// A copy of the format's example (Sloper.Core.FileInfo)
function copy(copyName: string, color: string, summary: string[], withEase = true): object {
  const result = {
    name: copyName,
    color,
    summary,
    vertices: [-152.4, -118.07, 982.5, -141.9, -121.33, 981.76, -147, -119.5, 960.2],
    points: [0, 0, 10, 0, 5, 20],
    triangles: [0, 1, 2],
    stretch: [1.021, 0.987],
    ease: [12.5, 11.8, 14],
  };
  if (!withEase) {
    return { ...result, ease: undefined };
  }
  return result;
}

// As the format's example, with a second copy
function fitView(name: string, units = 'mm'): string {
  return JSON.stringify({
    format: 'fit-view',
    version: 1,
    units,
    name,
    frame: 120,
    copies: [
      copy('skirt Front 1', '#4f7fb0', ['Stretch: 2.1% over 95% of it, 4.8% at most', 'Ease: 12 mm']),
      copy('skirt Back 1', '#b04f4f', ['Stretch: 1.0% over 95% of it, 2.0% at most']),
    ],
    body: { vertices: [0, 0, 0, 100, 0, 0, 0, 100, 0], triangles: [0, 1, 2] },
  });
}

// A drape with no body: no body and no ease
function bareFitView(): string {
  return JSON.stringify({
    format: 'fit-view',
    version: 1,
    units: 'mm',
    name: 'Bare',
    frame: 80,
    copies: [copy('skirt Front 1', '#4f7fb0', ['Stretch: 2.1% over 95% of it, 4.8% at most'], false)],
  });
}

// What the legend says: its title and its three labels; empty when hidden
async function legendText(page: Page): Promise<string[]> {
  return page.$eval('#legend', (legend) =>
    legend.hasAttribute('hidden')
      ? []
      : [
          legend.querySelector('#legend-title')?.textContent ?? '',
          ...[...legend.querySelectorAll('#legend-labels span')].map((label) => label.textContent),
        ],
  );
}

async function flatShown(page: Page): Promise<boolean> {
  return page.$eval('#flat', (section) => !section.hasAttribute('hidden'));
}

async function setColourBy(page: Page, value: string): Promise<void> {
  await page.select('#colour-by', value);
  await waitForData(page, 'colourBy', value);
}

// The pieces list: each piece's name, swatch colour and summary lines
async function pieceList(page: Page): Promise<{ name: string; color: string; summary: string[] }[]> {
  return page.$$eval('#pieces button', (buttons) =>
    buttons.map((button) => ({
      name: button.querySelector('.piece-name')?.textContent ?? '',
      color: button.querySelector<HTMLElement>('.swatch')?.style.background ?? '',
      summary: [...button.querySelectorAll('.piece-summary')].map((line) => line.textContent),
    })),
  );
}

async function pressed(page: Page): Promise<string[]> {
  return page.$$eval('#pieces button', (buttons) => buttons.map((button) => button.getAttribute('aria-pressed') ?? ''));
}

const CLOUD_VIEW = 'mine/skirt.fitview.json';

function address(port: number, path: string): string {
  return `http://127.0.0.1:${String(port)}/?open=${encodeURIComponent(path)}`;
}

// Fit views in cloud storage: opened in the Files tab and by address
async function cloudFitViews(browser: Browser, bare: string): Promise<void> {
  const cloud = new FakeCloud();
  cloud.write(CLOUD_VIEW, fitView('Skirt'));
  cloud.write('mine/skirt.sloper', '{}');
  const cloudApp = await serveApp({ root: 'out/drape', handle: cloud.handle });
  // The build's own storage.json, {}: no cloud storage
  const plain = await serveApp({ root: 'out/drape' });
  const watched: string[][] = [];
  const visit = async (at: string): Promise<Page> => {
    const page = await browser.newPage();
    await page.setViewport({ width: 1200, height: 800 });
    watched.push(watchProblems(page));
    await page.goto(at);
    await waitForData(page, 'ready', 'true');
    return page;
  };
  try {
    // The Files tab lists fit views and not other files
    const page = await visit(`http://127.0.0.1:${String(cloudApp.port)}/`);
    await page.waitForSelector('.files-panel .cloud-list li[data-folder="mine"]');
    await page.click('.files-panel .cloud-list li[data-folder="mine"]');
    await page.waitForSelector(`.files-panel .cloud-list li[data-path="${CLOUD_VIEW}"]`);
    assert.deepEqual(
      await page.$$eval('.files-panel .cloud-list li.cloud-file', (items) => items.map((item) => item.textContent)),
      ['skirt.fitview.json'],
      'only fit views listed',
    );
    await openInFilesTab(page, ['mine'], CLOUD_VIEW);
    await waitForStatus(page, 'Opened skirt.fitview.json: 2 pieces at frame 120');
    await waitForData(page, 'pieces', '2');
    assert.equal(
      await page.title(),
      'skirt.fitview.json (Test Cloud) — OpenSloper Drape Viewer',
      'the title says where',
    );
    assert.equal(await tabShown(page), 'pieces');
    // It only reads: nothing to save with, or to manage the file
    await showFilesTab(page);
    assert.equal(await page.$eval('.files-open-now', (line) => line.textContent), `Open now: ${CLOUD_VIEW}`);
    for (const button of ['.files-save', '.files-save-as', '.files-manage-file']) {
      // oxlint-disable-next-line no-await-in-loop
      assert.equal(await page.$eval(button, (each) => each.checkVisibility()), false, `no ${button}`);
    }
    // Open… is this computer's file chooser
    const [chooser] = await Promise.all([
      page.waitForFileChooser(),
      page.click('#toolbar button[title^="Open a fit view"]'),
    ]);
    await chooser.accept([bare]);
    await waitForStatus(page, 'Opened bare.fitview.json: 1 pieces at frame 80');
    assert.equal(await page.title(), 'bare.fitview.json — OpenSloper Drape Viewer');
    assert.match(await page.$eval('.files-open-now', (line) => line.textContent), /^No file from Test Cloud/u);
    await page.close();

    // By address, which loses the parameter
    const addressed = await visit(address(cloudApp.port, CLOUD_VIEW));
    await waitForStatus(addressed, 'Opened skirt.fitview.json: 2 pieces at frame 120');
    assert.equal(new URL(addressed.url()).searchParams.has('open'), false, 'open taken from the address');
    await addressed.close();
    const wrongKind = await visit(address(cloudApp.port, 'mine/skirt.sloper'));
    await waitForStatus(wrongKind, 'skirt.sloper is not a fit view (.fitview.json)');
    await wrongKind.close();

    // Signed out: Sign in comes back with the path, and the fit view opens
    cloud.signedIn = false;
    const signedOut = await visit(address(cloudApp.port, CLOUD_VIEW));
    await waitForStatus(signedOut, `Sign in to cloud storage to open ${CLOUD_VIEW}`);
    const [request] = await Promise.all([
      signedOut.waitForRequest((each) => new URL(each.url()).pathname === '/sign-in/'),
      signedOut.click('#status button'),
    ]);
    const next = new URL(request.url()).searchParams.get('next') ?? '';
    assert.equal(new URL(next, request.url()).searchParams.get('open'), CLOUD_VIEW, 'next keeps the path');
    cloud.signedIn = true;
    await signedOut.goto(new URL(next, `http://127.0.0.1:${String(cloudApp.port)}`).href);
    await waitForData(signedOut, 'ready', 'true');
    await waitForStatus(signedOut, 'Opened skirt.fitview.json: 2 pieces at frame 120');
    await signedOut.close();

    // No cloud storage on this host: said
    const none = await visit(address(plain.port, CLOUD_VIEW));
    await waitForStatus(none, `${CLOUD_VIEW} was not opened: this site has no cloud storage`);
    await none.close();

    // Signed out (401) and the stand-in's missing sign-in page (404) are answers the test asks for
    assert.deepEqual(
      watched.flat().filter((problem) => !/the server responded with a status of (401|404)/u.test(problem)),
      [],
      'no unexpected errors on the cloud storage pages',
    );
  } finally {
    cloudApp.close();
    plain.close();
  }
}

// On a phone's screen the side tabs are under the view, and a piece keeps its name
async function phoneView(browser: Browser, port: number, bare: string): Promise<void> {
  const phone = await browser.newPage();
  const problems = watchProblems(phone);
  await phone.setViewport({ width: 390, height: 844, isMobile: true, hasTouch: true });
  await phone.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(phone, 'ready', 'true');
  await assertStartsWithExamples(phone);
  const input = await phone.$('input#open-input');
  assert.ok(input);
  await input.uploadFile(bare);
  await waitForStatus(phone, 'Opened bare.fitview.json');
  assert.ok(
    await phone.evaluate(() => document.documentElement.scrollWidth <= 390 && window.innerWidth <= 390),
    'the page fits the width of a phone',
  );
  assert.ok(
    await phone.$eval('#side', (side) => {
      const view = document.querySelector('#view')?.getBoundingClientRect();
      return view !== undefined && view.height > 200 && side.getBoundingClientRect().top >= view.bottom;
    }),
    'the side tabs are under the view',
  );
  assert.ok(await phone.$eval('.piece-name', (name) => name.checkVisibility()), "the piece's name shows");
  if ((process.env.SCREENSHOT ?? '') !== '') {
    await phone.screenshot({ path: `${process.env.SCREENSHOT ?? ''}-phone.png` });
  }
  assert.deepEqual(problems, []);
  await phone.close();
}

const folder = await mkdtemp(join(tmpdir(), 'opensloper-drape-'));
const app = await serveApp({ root: 'out/drape' });
const browser = await launchBrowser();
try {
  const view = join(folder, 'skirt.fitview.json');
  await writeFile(view, fitView('Skirt'));
  const broken = join(folder, 'broken.fitview.json');
  await writeFile(broken, fitView('Broken', 'cm'));
  const bare = join(folder, 'bare.fitview.json');
  await writeFile(bare, bareFitView());
  const notJson = join(folder, 'skirt.sloper');
  await writeFile(notJson, '{}');

  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  const problems = watchProblems(page);
  await page.goto(`http://127.0.0.1:${String(app.port)}/`);
  await waitForData(page, 'ready', 'true');
  assert.equal(await page.title(), 'OpenSloper Drape Viewer');
  await checkHelp(page, 'OpenSloper Drape Viewer', 'drape/viewer/');
  await assertStartsWithExamples(page);
  assert.match(await page.$eval('#view', (element) => element.textContent), /Open a fit view, or drop one here/u);
  const input = await page.$('input#open-input');
  assert.ok(input);

  await input.uploadFile(view);
  await waitForStatus(page, 'Opened skirt.fitview.json: 2 pieces at frame 120');
  await waitForData(page, 'pieces', '2');
  assert.equal(await page.title(), 'skirt.fitview.json — OpenSloper Drape Viewer');
  assert.equal(
    await page.$eval('#empty', (element) => element instanceof HTMLElement && element.hidden),
    true,
    'the line saying what to open goes',
  );
  assert.equal(await tabShown(page), 'pieces', 'the Files tab gives way to Pieces');
  assert.equal(await page.$eval('.side-title', (element) => element.textContent), 'Pieces');
  assert.deepEqual(await pieceList(page), [
    {
      name: 'skirt Front 1',
      color: 'rgb(79, 127, 176)',
      summary: ['Stretch: 2.1% over 95% of it, 4.8% at most', 'Ease: 12 mm'],
    },
    { name: 'skirt Back 1', color: 'rgb(176, 79, 79)', summary: ['Stretch: 1.0% over 95% of it, 2.0% at most'] },
  ]);
  assert.deepEqual(await pressed(page), ['false', 'false']);

  // The view draws the body's triangle and each copy's, coloured by stretch
  assert.equal(await page.$eval('#canvas', (canvas) => canvas instanceof HTMLElement && canvas.hidden), false);
  await page.waitForFunction(() => document.querySelector<HTMLElement>('#canvas')?.dataset.corners === '9');
  assert.equal(await page.$eval('body', (body) => body.dataset.colourBy), 'stretch');
  assert.deepEqual(await legendText(page), ['Stretch', '-10%', 'as drafted', '+20%']);
  await setColourBy(page, 'ease');
  assert.deepEqual(await legendText(page), ['Ease off the body', '0 mm', '10', '30 mm']);
  await setColourBy(page, 'plain');
  assert.deepEqual(await legendText(page), [], 'no legend for material colours');
  await setColourBy(page, 'stretch');
  // Body hides the body and shows it again
  await page.click('#body');
  await waitForData(page, 'body', 'false');
  await page.waitForFunction(() => document.querySelector<HTMLElement>('#canvas')?.dataset.corners === '6');
  assert.equal(await page.$eval('#body', (button) => button.getAttribute('aria-pressed')), 'false');
  await page.click('#body');
  await waitForData(page, 'body', 'true');
  await page.waitForFunction(() => document.querySelector<HTMLElement>('#canvas')?.dataset.corners === '9');
  // The fixed views, as the drape app's
  assert.deepEqual(
    await page.$$eval('#toolbar button[data-view]', (buttons) => buttons.map((button) => button.textContent)),
    ['Front', 'Back', 'Left Side', 'Right Side', 'Top', 'Three-Quarter'],
  );
  await page.click('#toolbar button[data-view="threeQuarter"]');
  await waitForData(page, 'view', 'threeQuarter');

  // A click highlights a piece and shows its flat map; another on it clears it
  assert.equal(await flatShown(page), false, 'no flat map until a piece is chosen');
  await page.click('#pieces li:nth-child(2) button');
  await waitForData(page, 'chosen', '1');
  assert.deepEqual(await pressed(page), ['false', 'true']);
  assert.equal(await flatShown(page), true);
  assert.equal(await page.$eval('#flat-title', (title) => title.textContent), 'As drafted: skirt Back 1');
  await page.waitForFunction(() => document.querySelector<HTMLElement>('#flat-canvas')?.dataset.corners === '3');
  await page.click('#pieces li:nth-child(2) button');
  await waitForData(page, 'chosen', '-1');
  assert.equal(await flatShown(page), false);

  // The engine refuses a fit view in cm, and the open one stays
  await input.uploadFile(broken);
  await waitForStatus(page, 'Could not open broken.fitview.json: Units "cm" are not supported; use mm');
  assert.equal((await pieceList(page)).length, 2);
  assert.equal(await page.title(), 'skirt.fitview.json — OpenSloper Drape Viewer');
  await input.uploadFile(notJson);
  await waitForStatus(page, 'skirt.sloper is not a fit view (.fitview.json)');

  // With no body there is no Body button and no ease to colour by
  await setColourBy(page, 'ease');
  await input.uploadFile(bare);
  await waitForStatus(page, 'Opened bare.fitview.json: 1 pieces at frame 80');
  assert.equal(await page.$eval('#body', (button) => button.checkVisibility()), false, 'no Body button');
  assert.equal(
    await page.$eval(
      '#colour-by option[value="ease"]',
      (option) => option instanceof HTMLOptionElement && option.disabled,
    ),
    true,
  );
  assert.equal(await page.$eval('body', (body) => body.dataset.colourBy), 'stretch', 'ease falls back to stretch');
  await page.waitForFunction(() => document.querySelector<HTMLElement>('#canvas')?.dataset.corners === '3');

  // A file dropped on the page opens as Open… does
  await page.evaluate((text) => {
    const transfer = new DataTransfer();
    transfer.items.add(new File([text], 'dropped.fitview.json', { type: 'application/json' }));
    document.dispatchEvent(new DragEvent('dragenter', { dataTransfer: transfer, bubbles: true }));
    document.dispatchEvent(new DragEvent('drop', { dataTransfer: transfer, bubbles: true, cancelable: true }));
  }, fitView('Dropped'));
  await waitForStatus(page, 'Opened dropped.fitview.json: 2 pieces at frame 120');
  assert.equal(await page.title(), 'dropped.fitview.json — OpenSloper Drape Viewer');
  assert.ok(!(await page.$eval('body', (body) => body.classList.contains('dropping'))), 'the drop outline goes');

  // The guide's example opens from the Files tab, which the user opened, so it stays
  await openExample(page, 'skirt-block/skirt-block.fitview.json');
  await waitForStatus(page, 'Opened skirt-block.fitview.json: 3 pieces at frame 120');
  assert.equal(await page.title(), 'skirt-block.fitview.json — OpenSloper Drape Viewer');
  assert.equal(await tabShown(page), 'files');

  await phoneView(browser, app.port, bare);

  // Kept for offline use: with the server gone it still comes, example and all
  await waitForData(page, 'offline', 'true');
  await assertUpdateHidden(page);
  app.close();
  await page.reload();
  await waitForData(page, 'ready', 'true');
  await openExample(page, 'skirt-block/skirt-block.fitview.json');
  await waitForStatus(page, 'Opened skirt-block.fitview.json: 3 pieces at frame 120');

  // SCREENSHOT names a PNG file to keep what the page shows at the end
  if ((process.env.SCREENSHOT ?? '') !== '') {
    await page.screenshot({ path: `${process.env.SCREENSHOT ?? ''}.png` });
  }
  assert.deepEqual(problems, [], `no page errors; status ${await status(page)}`);
  await cloudFitViews(browser, bare);
  console.log('Drape viewer passed, with cloud storage');
} finally {
  await browser.close();
  app.close();
  await rm(folder, { recursive: true, force: true });
}
