// Drives the built Drape viewer in headless Chromium (issue #451): the page
// asks for a fit view until one is open; one opens with Open…, listing its
// pieces with their colours and summaries, and a click highlights a piece,
// a second click clearing it. A file the engine finds is not a valid fit
// view, or whose name is not JSON, is refused with the open one kept, and
// a file dropped on the page opens as Open… does. SCREENSHOT, as in
// design.ts, keeps the page at the end.
import assert from 'node:assert/strict';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { checkHelp, launchBrowser, serveApp, status, waitForData, waitForStatus, watchProblems } from './browser.ts';

// A copy of the format's example (Sloper.Core.FileInfo)
function copy(copyName: string, color: string, summary: string[]): object {
  return {
    name: copyName,
    color,
    summary,
    vertices: [-152.4, -118.07, 982.5, -141.9, -121.33, 981.76, -147, -119.5, 960.2],
    points: [0, 0, 10, 0, 5, 20],
    triangles: [0, 1, 2],
    stretch: [1.021, 0.987],
    ease: [12.5, 11.8, 14],
  };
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

const folder = await mkdtemp(join(tmpdir(), 'opensloper-drape-'));
const app = await serveApp({ root: 'out/drape' });
const browser = await launchBrowser();
try {
  const view = join(folder, 'skirt.fitview.json');
  await writeFile(view, fitView('Skirt'));
  const broken = join(folder, 'broken.fitview.json');
  await writeFile(broken, fitView('Broken', 'cm'));
  const notJson = join(folder, 'skirt.sloper');
  await writeFile(notJson, '{}');

  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  const problems = watchProblems(page);
  await page.goto(`http://127.0.0.1:${String(app.port)}/`);
  await waitForData(page, 'ready', 'true');
  assert.equal(await page.title(), 'OpenSloper Drape Viewer');
  await checkHelp(page, 'OpenSloper Drape Viewer', 'drape/');
  assert.match(await page.$eval('#view', (element) => element.textContent), /Open a fit view, or drop one here/u);
  assert.equal(await page.$eval('#pieces-title', (element) => element.textContent), 'Pieces');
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
  assert.deepEqual(await pieceList(page), [
    {
      name: 'skirt Front 1',
      color: 'rgb(79, 127, 176)',
      summary: ['Stretch: 2.1% over 95% of it, 4.8% at most', 'Ease: 12 mm'],
    },
    { name: 'skirt Back 1', color: 'rgb(176, 79, 79)', summary: ['Stretch: 1.0% over 95% of it, 2.0% at most'] },
  ]);
  assert.deepEqual(await pressed(page), ['false', 'false']);

  // A click highlights a piece; another on it clears it
  await page.click('#pieces li:nth-child(2) button');
  await waitForData(page, 'chosen', '1');
  assert.deepEqual(await pressed(page), ['false', 'true']);
  await page.click('#pieces li:nth-child(2) button');
  await waitForData(page, 'chosen', '-1');

  // The engine refuses a fit view in cm, and the open one stays
  await input.uploadFile(broken);
  await waitForStatus(page, 'Could not open broken.fitview.json: Units "cm" are not supported; use mm');
  assert.equal((await pieceList(page)).length, 2);
  assert.equal(await page.title(), 'skirt.fitview.json — OpenSloper Drape Viewer');
  await input.uploadFile(notJson);
  await waitForStatus(page, 'skirt.sloper is not a fit view (.fitview.json)');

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

  // SCREENSHOT names a PNG file to keep what the page shows at the end
  if ((process.env.SCREENSHOT ?? '') !== '') {
    await page.screenshot({ path: `${process.env.SCREENSHOT ?? ''}.png` });
  }
  assert.deepEqual(problems, [], `no page errors; status ${await status(page)}`);
  console.log('Drape viewer passed');
} finally {
  await browser.close();
  app.close();
  await rm(folder, { recursive: true, force: true });
}
