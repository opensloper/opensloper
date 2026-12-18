// A cloud storage file named in an app's address (?open=PATH, issue #465),
// as a host's own pages link to one, against the stand-in server
// (fakeLibrary.ts). Each app opens a file of its kind, with the files it
// names found beside it, and the address loses the parameter; a path with
// spaces and accents opens; a file not there, a path that breaks the rules
// and a file of another kind are said, and the app starts as usual; signed
// out, Sign in comes back with the path and the file opens; a server in
// trouble offers Try again; work a closed tab left is still offered; and a
// host with no cloud storage says so.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import { FakeLibrary } from './fakeLibrary.ts';
import { launchBrowser, serveApp, waitForData, waitForStatus, watchProblems } from './browser.ts';

const EXAMPLES = '../docs/examples';
// A folder and file with spaces and accents
const ACCENTED = 'Kunden/Zoë Müller/bodice buttons.sloper';

const library = new FakeLibrary();
const bodice = await readFile(join(EXAMPLES, 'bodice-block/bodice-buttons.sloper'), 'utf8');
const bodiceSet = await readFile(join(EXAMPLES, 'bodice-block/bodice.slm'), 'utf8');
const skirt = await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.sloper'), 'utf8');
const sizes = await readFile(join(EXAMPLES, 'measurements/size-table.slm'), 'utf8');
const layout = await readFile(join(EXAMPLES, 'circle-skirt/circle-skirt.slayout'), 'utf8');
library.write(ACCENTED, bodice);
library.write('Kunden/Zoë Müller/bodice.slm', bodiceSet);
library.write('mine/circle-skirt.sloper', skirt.replace('"../measurements/size-table.slm"', '"size-table.slm"'));
library.write('mine/size-table.slm', sizes);
library.write('mine/skirt.slayout', layout);

const design = await serveApp({ handle: library.handle });
const publish = await serveApp({ root: 'out/publish', handle: library.handle });
const measurements = await serveApp({ root: 'out/measurements', handle: library.handle });
// The build's own storage.json, {}: no cloud storage
const plain = await serveApp();
const browser = await launchBrowser();
// The problems of every page opened
const watched: string[][] = [];

function address(port: number, path: string): string {
  return `http://127.0.0.1:${String(port)}/?open=${encodeURIComponent(path)}`;
}

async function visit(at: string): Promise<Page> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  watched.push(watchProblems(page));
  await page.goto(at);
  await waitForData(page, 'ready', 'true');
  return page;
}

// The address no longer names the file, so a reload does not open it again
function assertForgotten(page: Page): void {
  assert.equal(new URL(page.url()).searchParams.has('open'), false, 'open taken from the address');
}

try {
  // Design: a pattern with spaces and accents in its path, with its measurement file beside it
  const opened = await visit(address(design.port, ACCENTED));
  await waitForStatus(opened, 'Measurements from bodice.slm');
  assert.equal(await opened.title(), 'bodice buttons.sloper — OpenSloper', 'the pattern open');
  assertForgotten(opened);
  await opened.close();

  // Publish: a layout with its sources beside it, and a pattern to start a layout for
  const layoutPage = await visit(address(publish.port, 'mine/skirt.slayout'));
  await layoutPage.waitForFunction(() => document.title.startsWith('circle-skirt — '));
  await waitForStatus(layoutPage, '21 pages');
  assertForgotten(layoutPage);
  await layoutPage.close();
  const started = await visit(address(publish.port, 'mine/circle-skirt.sloper'));
  await waitForStatus(started, 'Started a layout for circle-skirt.sloper');
  await started.close();

  // Measurements: a set
  const setPage = await visit(address(measurements.port, 'mine/size-table.slm'));
  await waitForStatus(setPage, 'Opened size-table.slm');
  assertForgotten(setPage);
  await setPage.close();

  // Not there, a path that breaks the rules, and a file of another kind: said, and the app starts as usual
  const missing = await visit(address(design.port, 'mine/gone.sloper'));
  await waitForStatus(missing, 'mine/gone.sloper was not opened: it is not in cloud storage');
  assertForgotten(missing);
  await missing.close();
  const before = library.requests.length;
  const outside = await visit(address(design.port, '../mine/circle-skirt.sloper'));
  await waitForStatus(outside, '../mine/circle-skirt.sloper was not opened: it is not in cloud storage');
  assert.ok(
    library.requests.slice(before).every((request) => !request.startsWith('GET file')),
    'such a path never asked for',
  );
  await outside.close();
  const wrongKind = await visit(address(design.port, 'mine/size-table.slm'));
  await waitForStatus(wrongKind, 'size-table.slm is not a pattern file (.sloper)');
  await wrongKind.close();
  const wrongLayout = await visit(address(publish.port, 'mine/size-table.slm'));
  await waitForStatus(wrongLayout, 'size-table.slm is not a layout (.slayout) or pattern file (.sloper)');
  await wrongLayout.close();
  const wrongSet = await visit(address(measurements.port, 'mine/skirt.slayout'));
  await waitForStatus(wrongSet, 'skirt.slayout is not a measurement file (.slm)');
  await wrongSet.close();

  // Signed out: Sign in comes back to the app with the path, and the file opens
  library.signedIn = false;
  const signedOut = await visit(address(design.port, ACCENTED));
  await waitForStatus(signedOut, `Sign in to cloud storage to open ${ACCENTED}`);
  assertForgotten(signedOut);
  const [request] = await Promise.all([
    signedOut.waitForRequest((each) => new URL(each.url()).pathname === '/sign-in/'),
    signedOut.click('#status button'),
  ]);
  const signIn = new URL(request.url());
  assert.equal(signIn.pathname, '/sign-in/', 'the host sign-in page');
  const next = signIn.searchParams.get('next') ?? '';
  assert.equal(new URL(next, signIn).searchParams.get('open'), ACCENTED, 'next keeps the path');
  library.signedIn = true;
  // As the host's sign-in page sends the user back
  await signedOut.goto(new URL(next, `http://127.0.0.1:${String(design.port)}`).href);
  await waitForData(signedOut, 'ready', 'true');
  await waitForStatus(signedOut, 'Measurements from bodice.slm');
  await signedOut.close();

  // A server in trouble offers Try again
  library.broken.add('mine/circle-skirt.sloper');
  const broken = await visit(address(design.port, 'mine/circle-skirt.sloper'));
  await waitForStatus(broken, 'mine/circle-skirt.sloper was not opened: cloud storage cannot be reached');
  library.broken.clear();
  await broken.click('#status button');
  await waitForStatus(broken, 'Measurements from size-table.slm');

  // Work a closed tab left is still offered, once the file has opened
  const canvas = await broken.$('#canvas');
  const box = await canvas?.boundingBox();
  assert.ok(box !== null && box !== undefined, 'the canvas has a place');
  await broken.keyboard.press('p');
  // A corner, clear of the draft fitted in the middle
  const [x, y] = [box.x + box.width - 30, box.y + box.height - 30];
  await broken.mouse.move(x, y);
  await broken.mouse.click(x, y);
  await waitForData(broken, 'modified', 'true');
  await waitForData(broken, 'workKept', 'true');
  await broken.close();
  const leftOver = await visit(address(design.port, ACCENTED));
  await waitForStatus(leftOver, 'Unsaved work on circle-skirt.sloper');
  assert.equal(await leftOver.title(), 'bodice buttons.sloper — OpenSloper', 'the file opened first');
  await leftOver.close();

  // No cloud storage on this host: said, and the app starts as usual
  const none = await visit(address(plain.port, 'mine/circle-skirt.sloper'));
  await waitForStatus(none, 'mine/circle-skirt.sloper was not opened: this site has no cloud storage');
  assertForgotten(none);
  await none.close();

  // Files not there (404), signed out (401), the server in trouble (500) and
  // the stand-in's missing sign-in page (404) are answers the test asks for
  assert.deepEqual(
    watched.flat().filter((problem) => !/the server responded with a status of (401|404|500)/u.test(problem)),
    [],
    'no unexpected errors on the page',
  );
  console.log(
    'Library open: opened a pattern, a layout, a pattern to start a layout and a set from the address; opened a ' +
      'path with spaces and accents; said a file was missing, a path broke the rules and a file was of another ' +
      'kind; signed in and came back to the file; tried again when the server was in trouble; still offered work ' +
      'left over; said the host had no cloud storage.',
  );
} finally {
  await browser.close();
  design.close();
  publish.close();
  measurements.close();
  plain.close();
}
