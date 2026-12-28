// What the browser tests share: the built app (out/design) served on a free
// port, a headless browser (CHROMIUM overrides its path), and waiting
// for the body data the app sets for tests.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';
import type { AddressInfo } from 'node:net';
import { extname, join, normalize, relative } from 'node:path';
import { launch, type Browser, type KeyInput, type Page } from 'puppeteer-core';
import { isMac } from '../src/ui/shortcuts.ts';

export const TIMEOUT_MS = 30000;

const TYPES: Record<string, string> = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.css': 'text/css',
  '.wasm': 'application/wasm',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.webmanifest': 'application/manifest+json',
  '.sloper': 'application/json',
  '.slm': 'application/json',
};

export interface ServeOptions {
  // The port to listen on, as when serving again after going offline; a free one by default
  port?: number;
  // The app's built folder; out/design by default
  root?: string;
  // Changes a file as it is served, by its path under the root, as a new build would
  alter?: (file: string, data: Buffer) => Buffer;
  // Answers a request itself, as a storage server beside the app; false leaves it to the files
  handle?: (request: IncomingMessage, response: ServerResponse) => boolean;
}

// Serves the app until close is called, which drops every connection, so
// the page is offline until it is served again
export async function serveApp(options: ServeOptions = {}): Promise<{ port: number; close: () => void }> {
  const root = options.root ?? 'out/design';
  const server = createServer((request, response) => {
    if (options.handle?.(request, response) === true) {
      return;
    }
    let address: string;
    try {
      address = decodeURIComponent(new URL(request.url ?? '/', 'http://x').pathname);
    } catch {
      // A malformed escape, which no file has
      response.writeHead(404);
      response.end();
      return;
    }
    const path = normalize(join(root, address));
    const file = path.endsWith('/') || path === root ? join(path, 'index.html') : path;
    readFile(file)
      .then((data) => {
        response.writeHead(200, { 'Content-Type': TYPES[extname(file)] ?? 'application/octet-stream' });
        response.end(options.alter === undefined ? data : options.alter(relative(root, file), data));
        return undefined;
      })
      .catch(() => {
        response.writeHead(404);
        response.end();
      });
  });
  await new Promise<void>((resolve) => server.listen(options.port ?? 0, '127.0.0.1', resolve));
  const address: string | AddressInfo | null = server.address();
  if (address === null || typeof address === 'string') {
    throw new Error('the server has no port');
  }
  return {
    port: address.port,
    close: () => {
      server.close();
      server.closeAllConnections();
    },
  };
}

export async function launchBrowser(): Promise<Browser> {
  const executable =
    process.platform === 'darwin'
      ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
      : '/usr/bin/chromium';
  return launch({
    executablePath: process.env.CHROMIUM ?? executable,
    // SwiftShader draws the drape viewer's WebGL without a GPU
    args: ['--no-sandbox', '--disable-gpu', '--enable-unsafe-swiftshader'],
  });
}

// Mod is Command on macOS and Control elsewhere, as the editor sees it.
export async function pressWithMod(page: Page, key: KeyInput, shift = false): Promise<void> {
  const modifier = (await page.evaluate(isMac)) ? 'Meta' : 'Control';
  await page.keyboard.down(modifier);
  try {
    if (shift) {
      await page.keyboard.down('Shift');
    }
    await page.keyboard.press(key);
  } finally {
    if (shift) {
      await page.keyboard.up('Shift');
    }
    await page.keyboard.up(modifier);
  }
}

// Errors on the page and in its console, gathered for the end
export function watchProblems(page: Page): string[] {
  const problems: string[] = [];
  page.on('pageerror', (error: unknown) => {
    problems.push(`page error: ${String(error)}`);
  });
  page.on('console', (message) => {
    if (message.type() === 'error') {
      problems.push(`console: ${message.text()}`);
    }
  });
  return problems;
}

export async function bodyData(page: Page, name: string): Promise<string> {
  return page.$eval('body', (body, key) => body.dataset[key] ?? '', name);
}

// The publish app with every file its layout needs read, and every piece placed
// The keys pressed in the element that the app took for itself, of those that
// copy or would delete what is selected in the drawing
export async function keysTaken(page: Page, selector: string): Promise<string[]> {
  await page.evaluate(() => {
    document.body.dataset.taken = '';
    window.addEventListener('keydown', (event) => {
      if (event.defaultPrevented) {
        document.body.dataset.taken += `${event.key},`;
      }
    });
  });
  await page.click(selector);
  await page.keyboard.press('Backspace');
  await page.keyboard.press('Delete');
  await page.keyboard.down('Control');
  await page.keyboard.press('c');
  await page.keyboard.up('Control');
  const taken = await page.evaluate(() => document.body.dataset.taken ?? '');
  return taken.split(',').filter((key) => key !== '');
}

export async function waitForNoProblems(page: Page): Promise<void> {
  await page
    .waitForFunction(() => document.querySelector('#problem-count')?.textContent === 'No problems', {
      timeout: TIMEOUT_MS,
    })
    .catch(async (error: unknown) => {
      throw new Error(`waiting for no problems: "${await status(page)}"`, { cause: error });
    });
}

// Waits for a body data value; on a timeout, says what the page showed instead
export async function waitForData(page: Page, name: string, value: string): Promise<void> {
  try {
    await page.waitForFunction(
      (key, expected) => document.body.dataset[key] === expected,
      { timeout: TIMEOUT_MS },
      name,
      value,
    );
  } catch (error: unknown) {
    const shown = await page.evaluate(() => ({
      data: Object.fromEntries(Object.entries(document.body.dataset)),
      status: document.querySelector('#status')?.textContent,
    }));
    throw new Error(`waiting for ${name} "${value}": ${JSON.stringify(shown)}`, { cause: error });
  }
}

// Clicks the first element the selector finds. A list built again while the
// click is on its way replaces the element under it, so then the selector
// finds the new one and it is clicked again.
export async function clickReplaced(page: Page, selector: string, triesLeft = 5): Promise<void> {
  try {
    await page.click(selector);
  } catch (error: unknown) {
    if (triesLeft <= 1 || !(error instanceof Error) || !error.message.includes('detached')) {
      throw error;
    }
    await clickReplaced(page, selector, triesLeft - 1);
  }
}

// Waits for the status bar to start with the text
export async function waitForStatus(page: Page, start: string): Promise<void> {
  try {
    await page.waitForFunction(
      (text) => document.querySelector('#status')?.textContent.startsWith(text),
      {
        timeout: TIMEOUT_MS,
      },
      start,
    );
  } catch (error: unknown) {
    throw new Error(`waiting for the status "${start}": "${await status(page)}"`, { cause: error });
  }
}

export async function status(page: Page): Promise<string> {
  return page.$eval('#status', (element) => element.textContent);
}

// File System Access in headless Chromium, whose pickers cannot be clicked
// through: they are stood in for by ones over the page's private file system
// The pickers, over OPFS: each takes the next path the test has queued in
// window.testPicks ('' is the top folder)
export function standInPickers(): void {
  const picks: (string | string[])[] = [];
  Reflect.set(window, 'testPicks', picks);
  const next = (): string[] => {
    const pick = picks.shift();
    if (pick === undefined) {
      throw new DOMException('no pick queued', 'AbortError');
    }
    return typeof pick === 'string' ? [pick] : pick;
  };
  // Inside, as the page is sent this function alone
  // oxlint-disable-next-line unicorn/consistent-function-scoping
  const folderAt = async (parts: string[], create: boolean): Promise<FileSystemDirectoryHandle> => {
    let folder = await navigator.storage.getDirectory();
    for (const part of parts) {
      // oxlint-disable-next-line no-await-in-loop
      folder = await folder.getDirectoryHandle(part, { create });
    }
    return folder;
  };
  const fileAt = async (path: string, create: boolean): Promise<FileSystemFileHandle> => {
    const parts = path.split('/');
    const name = parts.pop() ?? '';
    return (await folderAt(parts, create)).getFileHandle(name, { create });
  };
  Object.defineProperty(window, 'showOpenFilePicker', {
    value: async () => Promise.all(next().map(async (path) => fileAt(path, false))),
  });
  Object.defineProperty(window, 'showSaveFilePicker', {
    value: async () => fileAt(next()[0] ?? '', true),
  });
  Object.defineProperty(window, 'showDirectoryPicker', {
    value: async () =>
      folderAt(
        (next()[0] ?? '').split('/').filter((part) => part !== ''),
        false,
      ),
  });
}

export async function queuePicks(page: Page, ...picks: (string | string[])[]): Promise<void> {
  await page.evaluate((queued) => {
    const list: unknown = Reflect.get(window, 'testPicks');
    if (Array.isArray(list)) {
      list.push(...queued);
    }
  }, picks);
}

// The next file written fails, as when the disk is full
export async function failNextWrite(page: Page): Promise<void> {
  await page.evaluate(() => {
    // Put back by the call that fails
    // oxlint-disable-next-line typescript/unbound-method
    const original = FileSystemFileHandle.prototype.createWritable;
    FileSystemFileHandle.prototype.createWritable = async (): Promise<FileSystemWritableFileStream> => {
      FileSystemFileHandle.prototype.createWritable = original;
      return Promise.reject(new Error('the disk is full'));
    };
  });
}

export async function writeOpfs(page: Page, path: string, text: string): Promise<void> {
  await page.evaluate(
    async (where, contents) => {
      const parts = where.split('/');
      const name = parts.pop() ?? '';
      let folder = await navigator.storage.getDirectory();
      for (const part of parts) {
        // oxlint-disable-next-line no-await-in-loop
        folder = await folder.getDirectoryHandle(part, { create: true });
      }
      const stream = await (await folder.getFileHandle(name, { create: true })).createWritable();
      await stream.write(contents);
      await stream.close();
    },
    path,
    text,
  );
}

export async function readOpfs(page: Page, path: string): Promise<string> {
  return page.evaluate(async (where) => {
    const parts = where.split('/');
    const name = parts.pop() ?? '';
    let folder = await navigator.storage.getDirectory();
    for (const part of parts) {
      // oxlint-disable-next-line no-await-in-loop
      folder = await folder.getDirectoryHandle(part);
    }
    return (await (await folder.getFileHandle(name)).getFile()).text();
  }, path);
}

// The Update button is on the toolbar and out of sight while no new build
// waits: hidden, and not shown anyway by the page's button styles
export async function assertUpdateHidden(page: Page): Promise<void> {
  await page.waitForSelector('#update', { timeout: TIMEOUT_MS });
  const shown = await page.$eval('#update', (button) => button.checkVisibility());
  assert.equal(shown, false, 'no Update button while nothing waits');
}

// An app opened with nothing to open starts at the Files tab, with its examples there and not in the toolbar
export async function assertStartsWithExamples(page: Page): Promise<void> {
  assert.equal(await tabShown(page), 'files', 'the Files tab at the start');
  assert.ok(await page.$eval('.files-example', (example) => example.checkVisibility()), 'the examples show');
  assert.equal(await page.$('#examples'), null, 'no Examples box in the toolbar');
}

// The key of the side panel's open tab, '' while the panel is folded
export async function tabShown(page: Page): Promise<string> {
  const tab = await page.$('.side-column [aria-selected="true"]');
  return tab === null
    ? ''
    : tab.evaluate((button) => (button instanceof HTMLElement ? (button.dataset.tab ?? '') : ''));
}

// Help… at the toolbar's end: About shows the app's name and the version and
// closes with OK; User Guide opens the app's section of the guide in a new tab
export async function checkHelp(page: Page, title: string, section: string): Promise<void> {
  await page.select('#help-box', 'about');
  await page.waitForSelector('dialog.about-dialog[open]', { timeout: TIMEOUT_MS });
  assert.equal(
    await page.$eval('dialog.about-dialog h2', (heading) => heading.textContent),
    title,
    'About names the app',
  );
  const version = await page.$eval('.about-version', (line) => line.textContent);
  assert.match(version, /^Version \d+\.\d+\.\d+/, 'About gives the version');
  const source = await page.$eval('.about-source', (link) => link instanceof HTMLAnchorElement && link.href);
  assert.equal(source, 'https://github.com/opensloper/opensloper', 'About links to the source');
  await page.click('.about-buttons button');
  await page.waitForFunction(() => document.querySelector('dialog.about-dialog') === null, { timeout: TIMEOUT_MS });
  assert.equal(
    await page.$eval('#help-box', (box) => box instanceof HTMLSelectElement && box.value),
    '',
    'back to Help…',
  );
  // Where the guide opens, kept in body data in place of a new tab, once:
  // later steps open tabs of their own
  await page.evaluate(() => {
    const original = window.open.bind(window);
    window.open = (address?: string | URL): null => {
      document.body.dataset.opened = String(address);
      window.open = original;
      return null;
    };
  });
  await page.select('#help-box', 'guide');
  await waitForData(page, 'opened', `https://docs.opensloper.com/${section}`);
}

// The cloud storage dialog, open
export async function waitForDialog(page: Page): Promise<void> {
  await page.waitForSelector('.cloud-dialog[open]', { timeout: TIMEOUT_MS });
}

// Opens a file in the dialog by the folders to it, then its path
export async function openInDialog(page: Page, folders: string[], path: string): Promise<void> {
  await openIn(page, '.cloud-dialog', folders, path);
}

async function openIn(page: Page, within: string, folders: string[], path: string): Promise<void> {
  for (const folder of folders) {
    // oxlint-disable-next-line no-await-in-loop
    await page.waitForSelector(`${within} .cloud-list li[data-folder="${folder}"]`, { timeout: TIMEOUT_MS });
    // oxlint-disable-next-line no-await-in-loop
    await page.click(`${within} .cloud-list li[data-folder="${folder}"]`);
  }
  const item = `${within} .cloud-list li[data-path="${path}"]`;
  await page.waitForSelector(item, { timeout: TIMEOUT_MS });
  await page.click(item, { count: 2 });
}

// The Files tab, shown whether or not it is already
export async function showFilesTab(page: Page): Promise<void> {
  if (!(await page.$eval('.files-panel', (panel) => panel.checkVisibility()))) {
    await page.click('.side-column [data-tab="files"]');
  }
}

// Opens an example from the Files tab
export async function openExample(page: Page, path: string): Promise<void> {
  await showFilesTab(page);
  await page.click(`.files-example[data-example="${path}"]`);
}

// Opens a file in the Files tab, from the top of cloud storage, by the folders to it, then its path
export async function openInFilesTab(page: Page, folders: string[], path: string): Promise<void> {
  await showFilesTab(page);
  await goToTop(page);
  await openIn(page, '.files-panel', folders, path);
}

// The Files tab's list at the top of cloud storage
export async function goToTop(page: Page): Promise<void> {
  await page.waitForFunction(
    () => {
      const up = document.querySelector('.files-panel .cloud-up');
      if (!(up instanceof HTMLButtonElement) || !up.checkVisibility()) {
        return false;
      }
      if (up.disabled) {
        return document.querySelector('.files-panel .cloud-list li') !== null;
      }
      up.click();
      return false;
    },
    { timeout: TIMEOUT_MS, polling: 200 },
  );
}

// Types a name in the Files tab's Save as and saves
export async function nameInFilesTab(page: Page, name: string): Promise<void> {
  await page.waitForSelector('#files-name:not([disabled])', { visible: true, timeout: TIMEOUT_MS });
  await page.$eval(
    '#files-name',
    (box, value) => {
      if (box instanceof HTMLInputElement) {
        box.value = value;
        box.focus();
      }
    },
    name,
  );
  await page.keyboard.press('Enter');
}

// Saves the file open under a name in the folder the Files tab shows, whether or not its home is there
export async function saveAsInFilesTab(page: Page, name: string): Promise<void> {
  await showFilesTab(page);
  await page.waitForSelector('.files-save-as:not([disabled])', { timeout: TIMEOUT_MS });
  await page.click('.files-save-as');
  await nameInFilesTab(page, name);
}

// The dialog that says a save was not done: what it says, its buttons, and
// which has the focus, its default
export async function waitForSaveFailed(page: Page, start: string, buttons: string[], chosen: string): Promise<void> {
  await page.waitForSelector('.save-failed-dialog[open]', { timeout: TIMEOUT_MS });
  const shown = await page.$eval('.save-failed-dialog', (dialog) => ({
    count: document.querySelectorAll('.save-failed-dialog').length,
    text: dialog.querySelector('p')?.textContent ?? '',
    buttons: [...dialog.querySelectorAll('button')].map((button) => button.textContent),
    focus: document.activeElement?.textContent ?? '',
  }));
  assert.ok(shown.text.startsWith(start), `the dialog says "${start}": "${shown.text}"`);
  assert.deepEqual([shown.count, shown.buttons, shown.focus], [1, buttons, chosen], 'the dialog and its buttons');
}

// Clicks a button of that dialog, which closes it
export async function answerSaveFailed(page: Page, caption: string): Promise<void> {
  for (const button of await page.$$('.save-failed-dialog button')) {
    // oxlint-disable-next-line no-await-in-loop
    if ((await button.evaluate((each) => each.textContent)) === caption) {
      // oxlint-disable-next-line no-await-in-loop
      await button.click();
      // oxlint-disable-next-line no-await-in-loop
      await page.waitForFunction(() => document.querySelector('.save-failed-dialog') === null, { timeout: TIMEOUT_MS });
      return;
    }
  }
  assert.fail(`the dialog has no ${caption}`);
}

// Waits for something outside the page, as a file written to the server
export async function waitFor(check: () => boolean, what: string): Promise<void> {
  for (let tries = 0; tries < 100; tries++) {
    if (check()) {
      return;
    }
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  assert.fail(`waiting for ${what}`);
}
