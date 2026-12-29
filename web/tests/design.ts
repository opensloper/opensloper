// Drives the built design app (out/design, from npm run build) in headless
// Chromium as a user would: adds a point to the empty pattern it starts with
// and checks it stays where it was clicked, opens a regression pattern with its measurements,
// checks the canvas drew it and its rulers, hides and shows them, adds a point with the Point tool, drags from
// another with the Point tool to make it free, drags it with the Select tool and undoes, edits it in the Properties tab, then uses each
// drawing tool and drags a curve's handle, a note and a callout's tip. It edits a measurement and saves the
// set, whose download it reads, and tries the test size. Serves the app itself on a free port. Node runs
// this TypeScript as it is. CHROMIUM overrides the browser path, and SCREENSHOT,
// a file name without .png, keeps a picture of the end. It opens and saves
// through uploads and downloads, as where the browser has no File System Access.
import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { Page } from 'puppeteer-core';
import {
  bodyData,
  checkHelp,
  clickReplaced,
  launchBrowser,
  openExample,
  pressWithMod,
  serveApp,
  status,
  TIMEOUT_MS,
  waitForData,
  waitForStatus,
  watchProblems,
} from './browser.ts';

const PATTERNS = '../tests/patterns';
// The canvas's paper colour, which an empty canvas is all of but the grid
const PAPER = [252, 251, 248];
// Pixels of the pattern's ink an opened skirt draws at the least
const MIN_INKED_PIXELS = 500;
// As GRIP_GAP in src/editor/endGrips.ts
const GRIP_PIXELS = 16;
const DRAG_PIXELS = 40;
// How long the page is watched while idle, in ms
const IDLE_MS = 1000;

const { port, close } = await serveApp();

// A row's field or box in the Properties tab
function field(row: string): string {
  return `.property-value[data-row="${row}"] input`;
}

// Long enough for a change to be drawn
async function settle(): Promise<void> {
  await new Promise((resolve) => setTimeout(resolve, 200));
}

// A toolbar button that stays pressed, by how its hint starts
function viewToggle(hint: string): string {
  return `#toolbar button[aria-pressed][title^="${hint}"]`;
}

// Chooses a tool by its button, whose hint is its caption and keys
async function chooseTool(page: Page, caption: string): Promise<void> {
  await page.click(`#tools button[title^="${caption} ("]`);
}

// Clicks the canvas at a place relative to its top left
async function clickAt(page: Page, origin: { x: number; y: number }, x: number, y: number): Promise<void> {
  await page.mouse.move(origin.x + x, origin.y + y);
  // The snap shown is the one clicked: let it catch up, as a user's hand does
  await new Promise((resolve) => setTimeout(resolve, 100));
  await page.mouse.click(origin.x + x, origin.y + y);
}

// The Measurements tab's button, by its caption
function measurementButton(caption: 'Add' | 'Save' | 'Revert'): string {
  return `.list-panel:not([hidden]) .list-buttons button:nth-child(${String(['Add', 'Save', 'Revert'].indexOf(caption) + 1)})`;
}

// Whether the control is disabled
// Whether the Properties tab shows the box over its rows
async function boxShown(page: Page, selector: string): Promise<boolean> {
  return page.$eval(selector, (control) => control.closest('[hidden]') === null);
}

// Waits for the Properties tab to show or hide the box over its rows
async function waitForBox(page: Page, selector: string, shown: boolean): Promise<void> {
  await page.waitForFunction(
    (wanted, show) => {
      const box = document.querySelector(wanted);
      return box !== null && (box.closest('[hidden]') === null) === show;
    },
    { timeout: TIMEOUT_MS },
    selector,
    shown,
  );
}

async function isDisabled(page: Page, selector: string): Promise<boolean> {
  return page.$eval(selector, (control) =>
    control instanceof HTMLInputElement ||
    control instanceof HTMLButtonElement ||
    control instanceof HTMLSelectElement ||
    control instanceof HTMLOptionElement
      ? control.disabled
      : false,
  );
}

// Pixels of the canvas that are neither paper nor the grid's light lines
async function inkedPixels(page: Page): Promise<number> {
  return page.$eval(
    '#canvas',
    (canvas, paper) => {
      if (!(canvas instanceof HTMLCanvasElement)) {
        return 0;
      }
      const data = canvas.getContext('2d')?.getImageData(0, 0, canvas.width, canvas.height).data ?? [];
      let count = 0;
      for (let index = 0; index < data.length; index += 4) {
        const red = data[index] ?? 0;
        const green = data[index + 1] ?? 0;
        const blue = data[index + 2] ?? 0;
        // The grid is within 40 of the paper; ink is darker or coloured
        if (
          Math.abs(red - (paper[0] ?? 0)) + Math.abs(green - (paper[1] ?? 0)) + Math.abs(blue - (paper[2] ?? 0)) >
          120
        ) {
          count++;
        }
      }
      return count;
    },
    PAPER,
  );
}

// Whether the canvas has ink within a few pixels of a place relative to its top left
async function inkedNear(page: Page, x: number, y: number): Promise<boolean> {
  return page.$eval(
    '#canvas',
    (canvas, place, paper) => {
      if (!(canvas instanceof HTMLCanvasElement)) {
        return false;
      }
      const ratio = window.devicePixelRatio;
      const reach = Math.round(3 * ratio);
      const data =
        canvas
          .getContext('2d')
          ?.getImageData(Math.round(place.x * ratio) - reach, Math.round(place.y * ratio) - reach, 2 * reach, 2 * reach)
          .data ?? [];
      for (let index = 0; index < data.length; index += 4) {
        const difference =
          Math.abs((data[index] ?? 0) - (paper[0] ?? 0)) +
          Math.abs((data[index + 1] ?? 0) - (paper[1] ?? 0)) +
          Math.abs((data[index + 2] ?? 0) - (paper[2] ?? 0));
        if (difference > 120) {
          return true;
        }
      }
      return false;
    },
    { x, y },
    PAPER,
  );
}

// Whether ink shows somewhere within a few pixels of a row from x1 to x2,
// relative to the canvas's top left, waiting for a later frame to draw it
async function waitForInkAlong(page: Page, x1: number, x2: number, y: number): Promise<boolean> {
  try {
    await page.waitForFunction(
      (row, paper) => {
        const canvas = document.querySelector('#canvas');
        if (!(canvas instanceof HTMLCanvasElement)) {
          return false;
        }
        const ratio = window.devicePixelRatio;
        const reach = Math.round(3 * ratio);
        const left = Math.round(row.x1 * ratio);
        const data =
          canvas
            .getContext('2d')
            ?.getImageData(left, Math.round(row.y * ratio) - reach, Math.round(row.x2 * ratio) - left, 2 * reach)
            .data ?? [];
        for (let index = 0; index < data.length; index += 4) {
          const difference =
            Math.abs((data[index] ?? 0) - (paper[0] ?? 0)) +
            Math.abs((data[index + 1] ?? 0) - (paper[1] ?? 0)) +
            Math.abs((data[index + 2] ?? 0) - (paper[2] ?? 0));
          if (difference > 120) {
            return true;
          }
        }
        return false;
      },
      { polling: 'raf', timeout: TIMEOUT_MS },
      { x1, x2, y },
      PAPER,
    );
    return true;
  } catch {
    return false;
  }
}

const browser = await launchBrowser();
// Where the page's downloads go, removed at the end
const downloads = await mkdtemp(join(tmpdir(), 'opensloper-design-'));
try {
  const phone = await browser.newPage();
  await phone.setViewport({ width: 390, height: 844, isMobile: true, hasTouch: true });
  await phone.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(phone, 'ready', 'true');
  const canvasWidth = async (): Promise<number> =>
    phone.$eval('#canvas', (canvas) => canvas.getBoundingClientRect().width);
  const foldedWidth = await canvasWidth();
  assert.ok(foldedWidth > 200, 'the canvas has room when the phone opens the editor');
  const toggle = '.side-rail > button';
  assert.equal(await phone.$eval(toggle, (button) => button.getAttribute('aria-expanded')), 'false');
  await phone.tap(toggle);
  assert.equal(await phone.$eval(toggle, (button) => button.getAttribute('aria-expanded')), 'true');
  assert.equal(
    await phone.$eval('.side-column [data-tab="files"]', (tab) => tab.getAttribute('aria-selected')),
    'true',
    'the Files tab first, with the examples',
  );
  const openWidth = await canvasWidth();
  assert.ok(openWidth > 0 && openWidth < foldedWidth, 'the open panel still leaves room for the canvas');
  await phone.click('.side-column [data-tab="objects"]');
  await phone.focus(toggle);
  await phone.keyboard.press('Space');
  assert.equal(await canvasWidth(), foldedWidth, 'hiding the panel gives the canvas its room back');
  await phone.keyboard.press('Enter');
  assert.equal(
    await phone.$eval('.side-column [data-tab="objects"]', (tab) => tab.getAttribute('aria-selected')),
    'true',
  );
  assert.equal(await canvasWidth(), openWidth, 'the toggle opens the last selected tab again');
  await phone.close();

  // Copy and Paste use the clipboard, which a user's browser would offer
  await browser
    .defaultBrowserContext()
    .overridePermissions(`http://127.0.0.1:${String(port)}`, ['clipboard-read', 'clipboard-sanitized-write']);
  const page = await browser.newPage();
  const session = await page.createCDPSession();
  await session.send('Browser.setDownloadBehavior', { behavior: 'allow', downloadPath: downloads });
  // The canvas as wide as before the Tools commands' column, where the steps below were placed
  await page.setViewport({ width: 1240, height: 800 });
  const problems = watchProblems(page);
  // Opening an example over unsaved changes asks first
  const dialogs: string[] = [];
  page.on('dialog', (dialog) => {
    dialogs.push(dialog.message());
    void dialog.accept();
  });
  // Opening and saving through uploads and downloads, as where the browser
  // has no File System Access (files.ts drives that)
  await page.evaluateOnNewDocument(() => {
    for (const name of ['showOpenFilePicker', 'showSaveFilePicker', 'showDirectoryPicker']) {
      Object.defineProperty(window, name, { value: undefined });
    }
  });
  // Counts the scenes asked of the engine, in body data, to check an idle page asks nothing
  await page.evaluateOnNewDocument(() => {
    // Kept to be called with each worker as this, through Reflect.apply
    // oxlint-disable-next-line typescript/unbound-method
    const original = Worker.prototype.postMessage;
    Object.defineProperty(Worker.prototype, 'postMessage', {
      value: function (this: Worker, ...args: unknown[]): unknown {
        const request = JSON.stringify(args[0]);
        if (request.includes('editor_drag_to')) {
          document.body.dataset.dragMoved = 'true';
        } else if (request.includes('editor_drag_cancel')) {
          document.body.dataset.dragCancelled = 'true';
        }
        if (request.includes('editor_scene')) {
          document.body.dataset.sceneCalls = String(Number(document.body.dataset.sceneCalls ?? '0') + 1);
        }
        return Reflect.apply(original, this, args);
      },
    });
  });
  await page.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(page, 'ready', 'true');
  await checkHelp(page, 'OpenSloper', 'design/');
  // Started with nothing to open, the app shows the Files tab with the
  // examples alone, as this host has no cloud storage; a tool gives it up
  // for Properties
  assert.equal(await page.$('#examples'), null, 'no Examples box on the toolbar');
  assert.ok(await page.$eval('.files-examples', (part) => part.checkVisibility()), 'the examples at the start');
  assert.equal(await page.$('.files-cloud'), null, 'and nothing of cloud storage');
  await page.keyboard.press('p');
  assert.equal(await page.$eval('.side-title span', (title) => title.textContent), 'Properties', 'then Properties');
  await page.keyboard.press('Escape');

  await page.click('.side-column [data-tab="measurements"]');
  assert.ok(await isDisabled(page, '#measurement-test'), 'no test sizes on a new pattern without measurements');
  await page.click('.side-column [data-tab="objects"]');

  // The first point added to the empty pattern stays where it was clicked:
  // the view once fitted itself round it, as if a pattern had been opened (#83)
  const emptyCanvas = await (await page.$('#canvas'))?.boundingBox();
  assert.ok(emptyCanvas !== null && emptyCanvas !== undefined, 'the canvas has a place');
  await page.keyboard.press('p');
  await clickAt(page, emptyCanvas, 60, 60);
  await waitForData(page, 'undo', 'Add point');
  await page.waitForFunction(() => new Promise((resolve) => requestAnimationFrame(() => resolve(true))));
  await new Promise((resolve) => setTimeout(resolve, 500));
  assert.ok(await inkedNear(page, 60, 60), 'the first point is drawn where it was clicked');
  await page.keyboard.press('s');
  const touchPoint = { x: Math.round(emptyCanvas.x + 60), y: Math.round(emptyCanvas.y + 60) };
  const draggedPoint = { x: touchPoint.x + DRAG_PIXELS, y: touchPoint.y + DRAG_PIXELS };
  await session.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [touchPoint] });
  await session.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [draggedPoint] });
  await waitForData(page, 'dragMoved', 'true');
  await session.send('Input.dispatchTouchEvent', { type: 'touchCancel', touchPoints: [] });
  await waitForData(page, 'dragCancelled', 'true');
  await page.waitForSelector('button[title="Undo Add point"]:enabled', { timeout: TIMEOUT_MS });
  await clickAt(page, emptyCanvas, 150, 150);
  assert.equal(await bodyData(page, 'undo'), 'Add point', 'a later click does not commit the cancelled drag');
  assert.ok(await inkedNear(page, 60, 60), 'the cancelled drag put the point back');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', '');
  await page.keyboard.press('s');

  // Import… on the Variables tab adds another pattern's variables, chosen in
  // the tab, as one undo step; one in another unit is refused in a dialog
  await page.click('.side-column [data-tab="variables"]');
  const importFrom = async (file: string): Promise<void> => {
    const [chooser] = await Promise.all([
      page.waitForFileChooser({ timeout: TIMEOUT_MS }),
      page.click('.list-panel:not([hidden]) .list-buttons button:nth-child(3)'),
    ]);
    await chooser.accept([join(PATTERNS, file)]);
  };
  await importFrom('skirt-block.sloper');
  await waitForData(page, 'undo', 'Import variables');
  await waitForStatus(page, 'Imported 6 variables from skirt-block.sloper');
  await page.waitForFunction(
    () => document.querySelectorAll('.list-panel:not([hidden]) tbody tr.selected').length === 6,
    { timeout: TIMEOUT_MS },
  );
  const dialogsBeforeImport = dialogs.length;
  await importFrom('bodice-block.sloper');
  await page.waitForFunction(() => document.querySelector('#status')?.textContent.includes('convert') === true, {
    timeout: TIMEOUT_MS,
  });
  assert.equal(dialogs.length, dialogsBeforeImport + 1, 'a refused import says so in a dialog');
  assert.equal(await bodyData(page, 'undo'), 'Import variables', 'a refused import changes nothing');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', '');

  const input = await page.$('input#open-input');
  assert.ok(input !== null, 'the open input');
  await input.uploadFile(join(PATTERNS, 'skirt-pieces.sloper'), join(PATTERNS, 'skirt-small.slm'));
  await page.waitForFunction(() => document.querySelector('#status')?.textContent.startsWith('Measurements from'), {
    timeout: TIMEOUT_MS,
  });
  assert.equal(await page.title(), 'skirt-pieces.sloper — OpenSloper', 'the title');
  // The scene comes after the change, and is drawn on the next frame
  await page.waitForFunction(() => new Promise((resolve) => requestAnimationFrame(() => resolve(true))));
  await new Promise((resolve) => setTimeout(resolve, 500));
  const inked = await inkedPixels(page);
  assert.ok(inked > MIN_INKED_PIXELS, `the pattern is drawn: ${String(inked)} pixels`);
  // Opening fitted all of it, measurements and all, so Fit changes nothing
  await page.click('#toolbar button[title="Fit everything in the window"]');
  await new Promise((resolve) => setTimeout(resolve, 500));
  assert.equal(await inkedPixels(page), inked, 'opened fitted to the window');
  // Suggest Seams, enabled with nothing selected: the two pairs listed, none
  // ticked, so Add Seams waits for one; the one ticked added as one undo step
  // and selected, then undone
  const openedStep = await bodyData(page, 'undo');
  const suggestButton = '#tools button[data-command="suggestSeams"]';
  assert.ok(!(await isDisabled(page, suggestButton)), 'Suggest Seams needs no selection');
  await page.click(suggestButton);
  await page.waitForSelector('.seams-dialog', { timeout: TIMEOUT_MS });
  assert.equal(await page.$$eval('.seams-list input', (boxes) => boxes.length), 2, 'the pairs listed');
  assert.ok(await isDisabled(page, '.seams-buttons button.default'), 'nothing ticked yet');
  await page.click('.seams-list input');
  await page.click('.seams-buttons button.default');
  await waitForData(page, 'undo', 'Add seams');
  assert.notEqual(await bodyData(page, 'selection'), '', 'the seam selected');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', openedStep);
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  // Convert Pattern Units, last in the Tools box, which stays usable with
  // nothing selected while its commands on the selection are disabled; this
  // pattern leaves no number open, so Convert can go at once
  assert.ok(await isDisabled(page, '#selection-command option[value="toCurve"]'), 'nothing selected to change');
  await page.select('#selection-command', 'convertUnits');
  await page.waitForSelector('.convert-dialog', { timeout: TIMEOUT_MS });
  assert.equal(
    await page.$eval('#convert-units', (select) => (select instanceof HTMLSelectElement ? select.value : '')),
    'cm',
    'cm first, the pattern being in mm',
  );
  assert.ok(!(await isDisabled(page, '.convert-buttons button.default')), 'nothing open');
  await page.click('.convert-buttons button.default');
  await waitForData(page, 'undo', 'Convert pattern units');
  await waitForStatus(page, 'Converted the pattern to cm');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', openedStep);
  // The Zoom tool's box, its clicks, and the zoom keys and buttons change the view; Fit puts it back
  const fitted = async (): Promise<void> => {
    await page.click('#toolbar button[title="Fit everything in the window"]');
    await new Promise((resolve) => setTimeout(resolve, 500));
    assert.equal(await inkedPixels(page), inked, 'Fit puts the view back');
  };
  const zoomCanvas = await (await page.$('#canvas'))?.boundingBox();
  assert.ok(zoomCanvas !== null && zoomCanvas !== undefined, 'the canvas has a place');
  const zoomMiddle = { x: zoomCanvas.x + zoomCanvas.width / 2, y: zoomCanvas.y + zoomCanvas.height / 2 };
  const picture = async (): Promise<string> =>
    page.$eval('#canvas', (shown) => (shown instanceof HTMLCanvasElement ? shown.toDataURL() : ''));
  const zooms = async (what: string, act: () => Promise<void>): Promise<void> => {
    const before = await picture();
    await act();
    await settle();
    assert.notEqual(await picture(), before, `${what} changes the view`);
  };
  await page.mouse.move(zoomMiddle.x, zoomMiddle.y);
  await zooms('Zoom In', async () => page.click('#toolbar button[aria-label="Zoom In"]'));
  await zooms('Zoom Out', async () => page.click('#toolbar button[aria-label="Zoom Out"]'));
  await zooms('the Zoom In key', async () => pressWithMod(page, '='));
  await zooms('the Zoom Out key', async () => pressWithMod(page, '-'));
  await zooms('True Size', async () => page.click('#toolbar button[aria-label="True Size"]'));
  await fitted();
  const zoomSelection = await bodyData(page, 'selection');
  await page.keyboard.press('z');
  await zooms('a click', async () => page.mouse.click(zoomMiddle.x, zoomMiddle.y));
  await page.keyboard.down('Shift');
  await zooms('a Shift+click', async () => page.mouse.click(zoomMiddle.x, zoomMiddle.y));
  await page.keyboard.up('Shift');
  await zooms('a box', async () => {
    await page.mouse.move(zoomMiddle.x - 60, zoomMiddle.y - 60);
    await page.mouse.down();
    await page.mouse.move(zoomMiddle.x + 60, zoomMiddle.y + 60, { steps: 4 });
    await page.mouse.up();
  });
  assert.equal(await bodyData(page, 'selection'), zoomSelection, 'the Zoom tool selects nothing');
  await page.keyboard.press('s');
  await fitted();
  // Alt+click goes through everything in its place: a line over a piece,
  // found by clicking along the canvas until the status bar counts them
  const altClick = async (x: number): Promise<string> => {
    await page.keyboard.down('Alt');
    await page.mouse.click(x, zoomMiddle.y);
    await page.keyboard.up('Alt');
    await settle();
    return status(page);
  };
  let cycleAt = 0;
  for (let x = zoomCanvas.x + 20; x < zoomCanvas.x + zoomCanvas.width && cycleAt === 0; x += 8) {
    // One click at a time, as each is at the next place
    // oxlint-disable-next-line no-await-in-loop
    if ((await altClick(x)).includes('here; click again for the next')) {
      cycleAt = x;
    }
  }
  assert.ok(cycleAt > 0, 'several things lie in one place');
  const cycleStarts = await bodyData(page, 'selection');
  const said = /\((\d+) of (\d+) here/.exec(await status(page));
  for (let index = 0; index < Number(said?.[2]); index++) {
    // oxlint-disable-next-line no-await-in-loop
    await altClick(cycleAt);
    if (index === 0) {
      // oxlint-disable-next-line no-await-in-loop
      assert.notEqual(await bodyData(page, 'selection'), cycleStarts, 'Alt+click goes on to the next');
    }
  }
  assert.equal(await bodyData(page, 'selection'), cycleStarts, 'and round to the first');
  await page.keyboard.press('Escape');
  // The rulers count in the pattern's unit, and the Rulers key hides and shows them
  const rulersShown = async (): Promise<boolean> =>
    page.$eval('.ruler-top', (ruler) => ruler.getBoundingClientRect().height > 0);
  assert.equal(await page.$eval('.ruler-corner', (corner) => corner.textContent), 'mm', 'the rulers count in mm');
  assert.ok(await rulersShown(), 'the rulers show');
  await pressWithMod(page, 'r');
  assert.ok(!(await rulersShown()), 'the Rulers key hides them');
  await page.click('#toolbar button[title^="Show or hide the rulers"]');
  assert.ok(await rulersShown(), 'the Rulers button shows them');
  // The View toggles: without fills the pieces' colours go, and come back;
  // the notes are the pattern's to show, so their button follows the scene
  const pressed = async (selector: string): Promise<string | null> =>
    page.$eval(selector, (button) => button.getAttribute('aria-pressed'));
  // Pixels neither paper nor grid's pale grey: with fills, most of every piece
  const covered = async (): Promise<number> =>
    page.$eval(
      '#canvas',
      (canvas, paper) => {
        const context = canvas instanceof HTMLCanvasElement ? canvas.getContext('2d') : null;
        if (context === null) {
          return 0;
        }
        const { data } = context.getImageData(0, 0, context.canvas.width, context.canvas.height);
        let count = 0;
        for (let index = 0; index < data.length; index += 4) {
          if ([0, 1, 2].some((channel) => data[index + channel] !== paper[channel])) {
            count++;
          }
        }
        return count;
      },
      PAPER,
    );
  // The rulers shown again resized the canvas
  await settle();
  const filled = await covered();
  const fillsToggle = viewToggle("Show or hide the pieces' colours");
  await page.click(fillsToggle);
  await settle();
  assert.equal(await pressed(fillsToggle), 'false', 'fills off');
  assert.ok((await covered()) < filled / 2, 'most of the canvas is paper without fills');
  await page.click(fillsToggle);
  await settle();
  assert.ok((await covered()) > filled * 0.95, 'the fills are back');
  const annotationsToggle = viewToggle('Show or hide the notes');
  await page.click(annotationsToggle);
  await page.waitForSelector(`${annotationsToggle}[aria-pressed="false"]`, { timeout: TIMEOUT_MS });
  await page.click(annotationsToggle);
  await page.waitForSelector(`${annotationsToggle}[aria-pressed="true"]`, { timeout: TIMEOUT_MS });
  assert.equal(await bodyData(page, 'undo'), '', 'no undo step');
  const problemsToggle = viewToggle('Mark the objects with problems');
  await page.click(problemsToggle);
  assert.equal(await pressed(problemsToggle), 'false', 'problem marks off');
  await page.click(problemsToggle);
  // Fitting after each scene once led to a new scene after each fit, forever
  const calls = async (): Promise<number> => Number(await bodyData(page, 'sceneCalls'));
  const callsBefore = await calls();
  await new Promise((resolve) => setTimeout(resolve, IDLE_MS));
  assert.equal((await calls()) - callsBefore, 0, 'an idle page asks the engine for nothing');

  // The side panel's lists: choosing an object selects it on the canvas, search narrows them
  await page.click('.side-column [data-tab="objects"]');
  const shownRows = async (): Promise<number> => (await page.$$('.list-panel:not([hidden]) tbody tr')).length;
  await page.waitForFunction(() => document.querySelectorAll('.list-panel:not([hidden]) tbody tr').length > 0);
  const allRows = await shownRows();
  const firstKey = await page.$eval('.list-panel:not([hidden]) tbody tr', (row) => (row as HTMLElement).dataset.key);
  await clickReplaced(page, '.list-panel:not([hidden]) tbody tr');
  await waitForData(page, 'selection', firstKey ?? '');
  await page.type('.list-panel:not([hidden]) input[type=search]', 'curve');
  await page.waitForFunction(
    (before) => document.querySelectorAll('.list-panel:not([hidden]) tbody tr').length < before,
    {},
    allRows,
  );
  // A variable added, named and given a formula in the Variables tab, each one undo step
  await page.click('.side-column [data-tab="variables"]');
  await page.click('.list-panel:not([hidden]) .list-buttons button:first-child');
  await waitForData(page, 'undo', 'Add variable');
  await page.waitForSelector('input.cell-editor', { timeout: TIMEOUT_MS });
  await page.keyboard.type('ease');
  await page.keyboard.press('Enter');
  await waitForData(page, 'undo', 'Rename variable');
  await page.keyboard.press('ArrowRight');
  await page.keyboard.type('12 +');
  await page.keyboard.press('Enter');
  await page.waitForSelector('.list-panel:not([hidden]) td.refused', { timeout: TIMEOUT_MS });
  assert.notEqual(await status(page), '', 'says why the formula was refused');
  await page.keyboard.press('Enter');
  await page.keyboard.press('Backspace');
  await page.keyboard.type('12 * 2');
  await page.keyboard.press('Enter');
  await waitForData(page, 'undo', 'Edit variable formula');
  // The refusal clears once the rows come back
  await page.waitForFunction(() => document.querySelector('.list-panel:not([hidden]) td.refused') === null, {
    timeout: TIMEOUT_MS,
  });
  // Ctrl+Space offers every name; Escape closes the list, then the cell
  await page.keyboard.press('Enter');
  await page.keyboard.press('Backspace');
  await page.keyboard.down('Control');
  await page.keyboard.press('Space');
  await page.keyboard.up('Control');
  await page.waitForSelector('.completer:not([hidden]) li', { timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');
  await page.keyboard.press('Escape');
  await page.waitForFunction(() => document.querySelector('input.cell-editor') === null, { timeout: 3000 });
  await page.click('.list-panel:not([hidden]) .list-buttons button:nth-child(2)');
  await waitForData(page, 'undo', 'Delete variable');
  // A measurement's value edited is kept in bold until Save makes it and downloads the set
  await page.click('.side-column [data-tab="measurements"]');
  await page.waitForFunction(() => document.querySelectorAll('.list-panel:not([hidden]) tbody tr').length > 0);
  assert.equal(await page.$eval('#measurement-file', (label) => label.textContent), 'skirt-small.slm', 'the set');
  assert.ok(!(await isDisabled(page, '#measurement-test')), 'test sizes with measurements loaded');
  await page.click('.list-panel:not([hidden]) tbody tr:first-child td:nth-child(2)');
  await page.keyboard.type('eight');
  await page.keyboard.press('Enter');
  await page.waitForSelector('.list-panel:not([hidden]) td.refused', { timeout: TIMEOUT_MS });
  await page.keyboard.press('Enter');
  await page.keyboard.press('Backspace');
  await page.keyboard.type('777.5');
  await page.keyboard.press('Enter');
  await page.waitForSelector('.list-panel:not([hidden]) tr.marked', { timeout: TIMEOUT_MS });
  assert.ok(await isDisabled(page, '#measurement-test'), 'no test sizes while edits wait');
  await page.click(measurementButton('Save'));
  await page.waitForFunction(() => document.querySelector('.list-panel:not([hidden]) tr.marked') === null, {
    timeout: TIMEOUT_MS,
  });
  let saved = '';
  for (let tries = 0; tries < 50 && !saved.includes('777.5'); tries++) {
    // oxlint-disable-next-line no-await-in-loop
    saved = await readFile(join(downloads, 'skirt-small.slm'), 'utf8').catch(() => '');
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  assert.ok(saved.includes('777.5'), 'the set downloaded with the edit');
  // Add gives a new key to name; Revert drops it
  await page.click(measurementButton('Add'));
  await page.waitForSelector('input.cell-editor', { timeout: TIMEOUT_MS });
  await page.keyboard.type('seat');
  await page.keyboard.press('Enter');
  await page.waitForSelector('.list-panel:not([hidden]) tr.marked[data-key="seat"]', { timeout: TIMEOUT_MS });
  await page.click(measurementButton('Revert'));
  await page.waitForFunction(() => document.querySelector('.list-panel:not([hidden]) tr.marked') === null, {
    timeout: TIMEOUT_MS,
  });
  // A test size pauses editing until it is reset
  await page.$eval('#measurement-test', (slider) => {
    if (slider instanceof HTMLInputElement) {
      slider.value = '5';
      slider.dispatchEvent(new Event('input'));
    }
  });
  const addDisabled = async (disabled: boolean): Promise<void> => {
    await page.waitForFunction(
      (add, wanted) => {
        const button = document.querySelector(add);
        return button instanceof HTMLButtonElement && button.disabled === wanted;
      },
      { timeout: TIMEOUT_MS },
      measurementButton('Add'),
      disabled,
    );
  };
  await addDisabled(true);
  await page.click('.measurement-test button');
  await addDisabled(false);
  await page.click('.side-column [data-tab="objects"]');
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');

  const canvas = await page.$('#canvas');
  const box = await canvas?.boundingBox();
  assert.ok(box !== null && box !== undefined, 'the canvas has a place');
  // Near the top left, clear of the fitted pattern
  const at = { x: box.x + 30, y: box.y + 30 };
  await page.keyboard.press('p');
  await page.mouse.move(at.x, at.y);
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'undo', 'Add point');
  assert.equal(await bodyData(page, 'modified'), 'true', 'modified');
  const added = await bodyData(page, 'selection');
  assert.ok(added !== '', 'the new point is selected');

  // Dragging from a point with the Point tool places it from where it is
  // dropped: here, in open space, it is made free, as one step
  const second = { x: at.x + 60, y: at.y };
  await page.mouse.move(second.x, second.y);
  await new Promise((resolve) => setTimeout(resolve, 100));
  await page.mouse.click(second.x, second.y);
  await page.waitForFunction(
    (first) => !['', first].includes(document.body.dataset.selection ?? ''),
    { timeout: TIMEOUT_MS },
    added,
  );
  const lined = await bodyData(page, 'selection');

  // Holding the button still where a spot lines up with two points opens the
  // snap ring, its handles on their points' sides; letting go on one places
  // the new point from that point
  const third = { x: second.x, y: second.y + 80 };
  await page.mouse.move(third.x, third.y + 20);
  await page.mouse.click(third.x, third.y + 20);
  await page.waitForFunction(
    (before) => !['', ...before].includes(document.body.dataset.selection ?? ''),
    { timeout: TIMEOUT_MS },
    [added, lined],
  );
  const lower = await bodyData(page, 'selection');
  // Below the first point, level with the third, which is nearer
  const spot = { x: at.x, y: third.y + 20 };
  await page.mouse.move(spot.x, spot.y);
  await page.mouse.down();
  await page.waitForFunction(() => document.querySelector('#status')?.textContent?.includes('left of') === true, {
    timeout: TIMEOUT_MS,
  });
  await new Promise((resolve) => setTimeout(resolve, 700));
  // To the first point's handle, at the top
  await page.mouse.move(spot.x, spot.y - 30);
  await page.mouse.move(spot.x, spot.y - 56);
  await page.waitForFunction(() => document.querySelector('#status')?.textContent?.includes('below') === true, {
    timeout: TIMEOUT_MS,
  });
  await page.mouse.up();
  await page.waitForFunction(
    (before) => !['', ...before].includes(document.body.dataset.selection ?? ''),
    { timeout: TIMEOUT_MS },
    [added, lined, lower],
  );
  await waitForData(page, 'undo', 'Add point');

  // Dragging the third point and holding it level with the first two opens
  // the ring for the drop; letting go on the second's handle places it from
  // the second, not the nearer first
  const level = { x: at.x - 40, y: at.y };
  await page.mouse.move(third.x, third.y + 20);
  await page.mouse.down();
  for (let step = 1; step <= 5; step++) {
    // oxlint-disable-next-line no-await-in-loop
    await page.mouse.move(
      third.x + ((level.x - third.x) * step) / 5,
      third.y + 20 + ((level.y - third.y - 20) * step) / 5,
    );
  }
  await new Promise((resolve) => setTimeout(resolve, 700));
  const nearest = await status(page);
  // The first's handle is on the right, the second's beside it, clockwise
  await page.mouse.move(level.x + 30, level.y + 30);
  await page.mouse.move(level.x + 40, level.y + 40);
  await page.waitForFunction(
    (before) => document.querySelector('#status')?.textContent !== before,
    {
      timeout: TIMEOUT_MS,
    },
    nearest,
  );
  await page.mouse.up();
  await waitForData(page, 'undo', 'Change point type');
  assert.equal(await bodyData(page, 'selection'), lower, 'the dropped point is selected');
  // All three undone; the engine takes the steps in turn, so the drag below
  // comes after them
  await pressWithMod(page, 'z');
  await pressWithMod(page, 'z');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');

  await page.mouse.move(second.x, second.y);
  await page.mouse.down();
  for (let step = 1; step <= 4; step++) {
    // oxlint-disable-next-line no-await-in-loop
    await page.mouse.move(second.x + 10 * step, second.y + 15 * step);
  }
  await page.mouse.up();
  await waitForData(page, 'undo', 'Change point type');
  assert.equal(await bodyData(page, 'selection'), lined, 'the dragged point is selected');
  assert.ok((await status(page)).toLowerCase().includes('free point'), 'made free');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');
  await pressWithMod(page, 'z');
  await page.waitForSelector('#toolbar button[title="Redo Add point"]', { timeout: TIMEOUT_MS });

  await page.keyboard.press('s');
  await page.mouse.move(at.x, at.y);
  await page.mouse.down();
  for (let step = 1; step <= 4; step++) {
    // oxlint-disable-next-line no-await-in-loop
    await page.mouse.move(at.x + (DRAG_PIXELS * step) / 4, at.y + (DRAG_PIXELS * step) / 4);
  }
  await page.mouse.up();
  await waitForData(page, 'undo', 'Move point');
  assert.equal(await bodyData(page, 'selection'), added, 'the dragged point stays selected');

  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');

  // The Delete key deletes what is selected, as one undo step, and so does
  // the Delete button, which is disabled while nothing is selected
  const deleteButton = '#toolbar button[title^="Delete the selected objects"]';
  assert.equal(await bodyData(page, 'selection'), added, 'the point is still selected');
  await page.keyboard.press('Delete');
  await waitForData(page, 'undo', 'Delete');
  await waitForData(page, 'selection', '');
  assert.ok(await isDisabled(page, deleteButton), 'nothing selected, nothing to delete');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);
  assert.ok(!(await isDisabled(page, deleteButton)), 'something to delete');
  await page.click(deleteButton);
  await waitForData(page, 'undo', 'Delete');
  await waitForData(page, 'selection', '');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);

  // A right-click selects the object under it and shows the commands that fit
  // it; Escape closes the menu and keeps the selection, and a command chosen
  // runs as from the toolbar
  const menuShown = async (): Promise<string[]> => {
    await page.waitForSelector('.context-menu', { timeout: TIMEOUT_MS });
    return page.$$eval('.context-menu > li > button', (buttons) => buttons.map((button) => button.textContent));
  };
  const menuGone = async (): Promise<void> => {
    await page.waitForFunction(() => document.querySelector('.context-menu') === null, { timeout: TIMEOUT_MS });
  };
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  await page.mouse.click(at.x, at.y, { button: 'right' });
  await waitForData(page, 'selection', added);
  const offered = await menuShown();
  assert.ok(offered.includes('Delete'), `Delete offered: ${offered.join(', ')}`);
  assert.ok(!offered.includes('Paste'), 'no paste on an object');
  await page.keyboard.press('Escape');
  await menuGone();
  assert.equal(await bodyData(page, 'selection'), added, 'Escape keeps the selection');
  await page.mouse.click(at.x, at.y, { button: 'right' });
  await menuShown();
  await page.$$eval('.context-menu > li > button', (buttons) => {
    buttons.find((button) => button.textContent === 'Delete')?.click();
  });
  await menuGone();
  await waitForData(page, 'undo', 'Delete');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');
  // A click elsewhere closes it, running nothing
  await page.mouse.click(at.x, at.y, { button: 'right' });
  await menuShown();
  await page.mouse.click(at.x + 200, at.y + 200);
  await menuGone();
  assert.equal(await bodyData(page, 'undo'), 'Add point', 'nothing run');
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);

  // The arrow keys move the selection, a run of them as one undo step; focus in
  // the list beside the canvas goes when the canvas is clicked
  await page.focus('.list-panel:not([hidden]) .list-scroller');
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);
  await page.keyboard.press('ArrowRight');
  await waitForData(page, 'undo', 'Nudge');
  await page.keyboard.down('Shift');
  await page.keyboard.press('ArrowDown');
  await page.keyboard.up('Shift');
  await settle();
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');

  // A drag from an edge draws a box until the edge is selected, then moves it
  await page.keyboard.press('l');
  await clickAt(page, at, 0, 0);
  await clickAt(page, at, 80, 0);
  await page.waitForFunction(() => document.body.dataset.undo !== 'Add point', { timeout: TIMEOUT_MS });
  const drawn = await bodyData(page, 'undo');
  await page.keyboard.press('Escape');
  await page.keyboard.press('s');
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  // Deleting a point a line runs from asks first: Cancel leaves it, Detach
  // keeps the line's other end, and Delete All takes it too
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);
  await page.keyboard.press('Delete');
  await page.waitForSelector('.delete-dialog[open]', { timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');
  await page.waitForFunction(() => document.querySelector('.delete-dialog') === null, { timeout: TIMEOUT_MS });
  assert.equal(await bodyData(page, 'undo'), drawn, 'cancelled');
  const deleteAs = async (choice: string): Promise<void> => {
    await page.keyboard.press('Delete');
    await page.waitForSelector('.delete-dialog[open]', { timeout: TIMEOUT_MS });
    await page.click(`.delete-dialog button[data-choice="${choice}"]`);
    await waitForData(page, 'undo', 'Delete');
    await pressWithMod(page, 'z');
    await waitForData(page, 'undo', drawn);
    await page.mouse.click(at.x, at.y);
    await waitForData(page, 'selection', added);
  };
  await deleteAs('detach');
  await deleteAs('delete');
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  const dragLine = async (): Promise<void> => {
    await page.mouse.move(at.x + 40, at.y);
    await page.mouse.down();
    await page.mouse.move(at.x + 40, at.y + DRAG_PIXELS, { steps: 4 });
    await page.mouse.up();
    await settle();
  };
  await dragLine();
  assert.equal(await bodyData(page, 'undo'), drawn, 'only a box');
  await page.mouse.click(at.x + 40, at.y);
  await page.waitForFunction(() => document.body.dataset.selection !== '', { timeout: TIMEOUT_MS });
  await dragLine();
  await waitForData(page, 'undo', 'Move selection');
  assert.ok(await inkedNear(page, 70, 30 + DRAG_PIXELS), 'the line is drawn where it was dropped');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', drawn);

  // The grip just inside the selected line's end drags the end to another
  // place, as one undo step; Escape on the way leaves it
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  await page.mouse.click(at.x + 40, at.y);
  await page.waitForFunction(() => document.body.dataset.selection !== '', { timeout: TIMEOUT_MS });
  await settle();
  const dragGrip = async (): Promise<void> => {
    await page.mouse.move(at.x + 80 - GRIP_PIXELS, at.y);
    await page.mouse.down();
    await page.mouse.move(at.x + 70, at.y + DRAG_PIXELS, { steps: 4 });
    await settle();
  };
  await dragGrip();
  await page.keyboard.press('Escape');
  await page.mouse.up();
  await settle();
  assert.equal(await bodyData(page, 'undo'), drawn, 'cancelled');
  await dragGrip();
  assert.match(await status(page), /^End /, 'says what dropping it would do');
  await page.mouse.up();
  await waitForData(page, 'undo', 'Reconnect end');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', drawn);
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add point');
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);

  // Change point to… shows while a point is selected; the point is free
  // already, so making it free is refused with the reason, and the box goes
  // back to its caption; the Properties tab, which shows it, stays open after
  await page.click('.side-column [data-tab="properties"]');
  await waitForBox(page, '#point-type', true);
  await page.select('#point-type', 'freePoint');
  await page.waitForFunction(
    () => document.querySelector('#status')?.textContent.endsWith('is already placed that way'),
    { timeout: TIMEOUT_MS },
  );
  assert.equal(
    await page.$eval('#point-type', (select) => (select instanceof HTMLSelectElement ? select.value : undefined)),
    '',
    'back to its caption',
  );
  assert.equal(await bodyData(page, 'undo'), 'Add point', 'nothing changed');

  // Copy puts the point's fragment on the clipboard; Paste, the button or the
  // paste key, makes a selected copy of it, and Cut copies and deletes, each one undo step
  await pressWithMod(page, 'c');
  await waitForStatus(page, 'Copied');
  const fragment = await page.evaluate(async () => navigator.clipboard.readText());
  assert.ok(fragment.length > 0, 'the fragment is on the clipboard');
  await page.click('#toolbar button[title^="Paste copies"]');
  await waitForData(page, 'undo', 'Paste');
  const copy = await bodyData(page, 'selection');
  assert.ok(copy !== '' && copy !== added, 'the copy is selected');
  await pressWithMod(page, 'x');
  await waitForData(page, 'undo', 'Cut');
  await waitForData(page, 'selection', '');
  // As the paste key gives it
  await page.evaluate((text) => {
    const data = new DataTransfer();
    data.setData('text/plain', text);
    document.body.dispatchEvent(new ClipboardEvent('paste', { clipboardData: data, bubbles: true }));
  }, fragment);
  await page.waitForFunction(() => document.body.dataset.selection !== '', { timeout: TIMEOUT_MS });
  assert.equal(await bodyData(page, 'undo'), 'Paste', 'pasted from the paste key');
  for (const step of ['Cut', 'Paste', 'Add point']) {
    // oxlint-disable-next-line no-await-in-loop
    await pressWithMod(page, 'z');
    // oxlint-disable-next-line no-await-in-loop
    await waitForData(page, 'undo', step);
  }
  await page.mouse.click(at.x, at.y);
  await waitForData(page, 'selection', added);

  // The Properties tab shows the point: renamed, a formula refused and put back, then one taken,
  // a marker chosen, which adds the marker's size, the point locked and unlocked, and its name put
  // back, as the rectangle's corners are named after the points before them
  const fieldText = async (row: string): Promise<string> =>
    page.$eval(field(row), (shown) => (shown instanceof HTMLInputElement ? shown.value : ''));
  const retype = async (row: string, text: string): Promise<void> => {
    await page.$eval(field(row), (shown) => {
      if (shown instanceof HTMLInputElement) {
        shown.focus();
        shown.select();
      }
    });
    await page.keyboard.type(text);
    await page.keyboard.press('Enter');
  };
  await page.waitForSelector(field('name'), { timeout: TIMEOUT_MS });
  // The name stops at the file's limit, as the engine gives it
  assert.equal(
    await page.$eval(field('name'), (shown) => (shown instanceof HTMLInputElement ? shown.maxLength : 0)),
    64,
  );
  // A formula has none: it is shown with names but limited as stored, with IDs
  assert.equal(await page.$eval(field('x'), (shown) => (shown instanceof HTMLInputElement ? shown.maxLength : 0)), -1);
  const pointName = await fieldText('name');
  await retype('name', 'Spot');
  await waitForData(page, 'undo', 'Rename');
  await retype('x', '12 +');
  await page.waitForSelector('[data-row="x"] .property-refusal:not([hidden])', { timeout: TIMEOUT_MS });
  assert.equal(await fieldText('x'), '12 +', 'kept to fix');
  await page.keyboard.press('Escape');
  await page.waitForSelector('[data-row="x"] .property-refusal[hidden]', { timeout: TIMEOUT_MS });
  await retype('y', `${await fieldText('y')} + 0`);
  await waitForData(page, 'undo', 'Change Y');
  // Dragged down, its y's formula keeps it where it is; with the modifier held the formula's number changes
  const formulaY = await fieldText('y');
  const dragDown = async (): Promise<void> => {
    await page.mouse.move(at.x, at.y);
    await page.mouse.down();
    await page.mouse.move(at.x, at.y + DRAG_PIXELS, { steps: 4 });
    await page.mouse.up();
    await settle();
  };
  await dragDown();
  assert.equal(await fieldText('y'), formulaY, 'a plain drag leaves the formula alone');
  const keepKey = (await page.evaluate(() => /Mac|iPhone|iPad/.test(navigator.platform))) ? 'Meta' : 'Control';
  await page.keyboard.down(keepKey);
  await dragDown();
  await page.keyboard.up(keepKey);
  await waitForData(page, 'undo', 'Move point');
  const dragged = await fieldText('y');
  assert.equal(dragged.split(' + ')[0], formulaY.split(' + ')[0], 'the formula is kept');
  assert.ok(Number(dragged.split(' + ')[1]) > 0, `its number follows the drag: ${dragged}`);
  // The button, as the field still has the cursor and its own undo key
  await page.click('#toolbar button[title="Undo Move point"]');
  await waitForData(page, 'undo', 'Change Y');
  await page.select('.property-value[data-row="marker"] select', '1');
  await waitForData(page, 'undo', 'Change marker');
  await page.waitForSelector(field('markerSize'), { timeout: TIMEOUT_MS });
  await page.click(field('locked'));
  await waitForData(page, 'undo', 'Lock');
  await page.waitForSelector(`${field('x')}[readonly]`, { timeout: TIMEOUT_MS });
  await page.click(field('locked'));
  await waitForData(page, 'undo', 'Unlock');
  await page.waitForSelector(`${field('x')}:not([readonly])`, { timeout: TIMEOUT_MS });
  // Its x's formula suggestions: the wand opens and closes them, hovering one previews it,
  // and Alt+Down, Down and Enter take the first
  const suggestion = '.suggest-list li[role="option"]';
  await page.click('[data-row="x"] .property-wand');
  await page.waitForSelector(suggestion, { timeout: TIMEOUT_MS });
  await page.hover(suggestion);
  await page.click('[data-row="x"] .property-wand');
  await page.waitForFunction(() => document.querySelector('.suggest-list') === null, { timeout: TIMEOUT_MS });
  await page.$eval(field('x'), (shown) => {
    if (shown instanceof HTMLInputElement) {
      shown.focus();
    }
  });
  await page.keyboard.down('Alt');
  await page.keyboard.press('ArrowDown');
  await page.keyboard.up('Alt');
  await page.waitForSelector(suggestion, { timeout: TIMEOUT_MS });
  const taken = await page.$eval(`${suggestion} .suggest-formula`, (shown) => shown.textContent);
  await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await waitForData(page, 'undo', 'Change X');
  assert.equal(await fieldText('x'), taken, 'the suggestion taken');
  await retype('name', pointName);
  await waitForData(page, 'undo', 'Rename');

  // The drawing tools, in the empty space left of the pattern; the role new
  // edges get shows over the Properties tab's rows while one is chosen
  assert.ok(!(await boxShown(page, '#role')), 'no role box with the select tool');
  await chooseTool(page, 'Line');
  assert.ok(await boxShown(page, '#role'), 'the role box with the Line tool');
  await clickAt(page, box, 60, 120);
  await clickAt(page, box, 200, 120);
  await waitForData(page, 'undo', 'Add line');
  await page.keyboard.press('Escape');
  // A line's end held still level with its start, not a point yet, and below
  // the first line's start opens the snap ring; letting go on that point's
  // handle, at the top, measures the end from it (#372)
  const firstLine = await bodyData(page, 'selection');
  await clickAt(page, box, 220, 200);
  const lineEnd = { x: box.x + 60, y: box.y + 200 };
  await page.mouse.move(lineEnd.x, lineEnd.y);
  await page.mouse.down();
  await page.waitForFunction(() => document.querySelector('#status')?.textContent?.includes('the start') === true, {
    timeout: TIMEOUT_MS,
  });
  await new Promise((resolve) => setTimeout(resolve, 700));
  await page.mouse.move(lineEnd.x, lineEnd.y - 30);
  await page.mouse.move(lineEnd.x, lineEnd.y - 56);
  await page.waitForFunction(() => document.querySelector('#status')?.textContent?.includes('below') === true, {
    timeout: TIMEOUT_MS,
  });
  await page.mouse.up();
  await page.waitForFunction(
    (before) => (document.body.dataset.selection ?? before) !== before,
    { timeout: TIMEOUT_MS },
    firstLine,
  );
  await waitForData(page, 'undo', 'Add line');
  await page.keyboard.press('Escape');
  await pressWithMod(page, 'z');
  await page.waitForSelector('#toolbar button[title="Redo Add line"]', { timeout: TIMEOUT_MS });

  // The Tools box: the line made a curve, one undo step, then a command the
  // selection does not fit, refused with the reason; the box goes back to its caption
  await chooseTool(page, 'Select');
  await clickAt(page, box, 130, 120);
  await page.waitForFunction(() => /^\d+$/.test(document.body.dataset.selection ?? ''));
  assert.ok(!(await isDisabled(page, '#selection-command option[value="toCurve"]')), 'an edge to change');
  assert.deepEqual(
    await page.$$eval('#selection-command optgroup', (groups) => groups.map((group) => group.getAttribute('label'))),
    ['Edge', 'Offset', 'Points', 'Markings', 'Transform', 'Edit'],
    'grouped as the Tools menu',
  );
  await page.select('#selection-command', 'toCurve');
  await waitForData(page, 'undo', 'Change to curve');
  // A double-click on a curve not selected only selects it; once it is, one
  // adds a node there
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  await page.mouse.click(box.x + 150, box.y + 120, { count: 2 });
  await page.waitForFunction(() => document.body.dataset.selection !== '', { timeout: TIMEOUT_MS });
  await settle();
  assert.equal(await bodyData(page, 'undo'), 'Change to curve', 'only selected');
  await page.mouse.click(box.x + 150, box.y + 120, { count: 2 });
  await waitForData(page, 'undo', 'Insert node');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Change to curve');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add line');
  await page.select('#selection-command', 'repeat');
  await waitForData(page, 'undo', 'Add repeat');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add line');
  await clickAt(page, box, 130, 120);
  // Move Copy is placed on the canvas: Escape gives it up, changing nothing;
  // then a base in open space and a place below it make the copy, one step
  await page.select('#selection-command', 'transform:move');
  await waitForStatus(page, 'Move Copy: click the point to move from');
  await page.keyboard.press('Escape');
  await waitForStatus(page, '');
  await page.select('#selection-command', 'transform:move');
  await clickAt(page, box, 100, 160);
  await page.mouse.move(box.x + 100, box.y + 200);
  await waitForStatus(page, 'Move Copy: ');
  // The ghost is drawn once the aim's answer comes back, after the status
  // shows, and dashed, so look for it anywhere along it until it is
  assert.ok(await waitForInkAlong(page, 110, 150, 160), 'the ghost below the line');
  await page.mouse.click(box.x + 100, box.y + 200);
  await waitForData(page, 'undo', 'Move Copy');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add line');
  await clickAt(page, box, 130, 120);
  // The Tools commands are also buttons beside the tools, as on the desktop,
  // Suggest Seams last
  assert.equal(
    await page.$$eval('#tools button[data-command]', (buttons) => buttons.length),
    16,
    "the desktop's buttons",
  );
  assert.ok(!(await isDisabled(page, '#tools button[data-command="arc"]')), 'something to act on');
  await page.click('#tools button[data-command="arc"]');
  await waitForStatus(page, 'Select the point for its centre first');
  await page.select('#selection-command', 'lock');
  await waitForData(page, 'undo', 'Lock');
  await page.select('#selection-command', 'unlock');
  await waitForData(page, 'undo', 'Unlock');
  for (const step of ['Lock', 'Add line']) {
    // oxlint-disable-next-line no-await-in-loop
    await pressWithMod(page, 'z');
    // oxlint-disable-next-line no-await-in-loop
    await waitForData(page, 'undo', step);
  }
  // Select Next keeps the cursor in the same row, a refused name keeps the
  // object, and Previous comes back, by the button or the key
  // From the line, which the tab's search leaves out, to the first listed
  const unlisted = await bodyData(page, 'selection');
  await page.click('#toolbar button[aria-label="Select Next"]');
  await page.waitForFunction((was) => document.body.dataset.selection !== was, { timeout: TIMEOUT_MS }, unlisted);
  const stepped = await bodyData(page, 'selection');
  await page.waitForSelector(field('name'), { timeout: TIMEOUT_MS });
  await page.focus(field('name'));
  await page.click('#toolbar button[aria-label="Select Next"]');
  await page.waitForFunction((was) => document.body.dataset.selection !== was, { timeout: TIMEOUT_MS }, stepped);
  await page.waitForFunction(
    () => document.activeElement?.closest('.property-value')?.getAttribute('data-row') === 'name',
    { timeout: TIMEOUT_MS },
  );
  const next = await bodyData(page, 'selection');
  const nextName = await fieldText('name');
  await page.keyboard.type('not a name');
  await page.click('#toolbar button[aria-label="Select Previous"]');
  await page.waitForSelector('[data-row="name"] .property-refusal:not([hidden])', { timeout: TIMEOUT_MS });
  assert.equal(await bodyData(page, 'selection'), next, 'a refusal keeps the object');
  await page.keyboard.press('Escape');
  assert.equal(await fieldText('name'), nextName, 'put back');
  await page.keyboard.down('Control');
  await page.keyboard.down('Shift');
  await page.keyboard.press('Tab');
  await page.keyboard.up('Shift');
  await page.keyboard.up('Control');
  await waitForData(page, 'selection', stepped);
  assert.equal(await bodyData(page, 'undo'), 'Add line', 'stepping changes nothing');
  await page.select('#selection-command', 'splitEdge');
  await page.waitForFunction(() => document.querySelector('#status')?.textContent.startsWith('Select') === true, {
    timeout: TIMEOUT_MS,
  });
  assert.equal(await bodyData(page, 'undo'), 'Add line', 'nothing changed');
  assert.equal(
    await page.$eval('#selection-command', (select) =>
      select instanceof HTMLSelectElement ? select.value : undefined,
    ),
    '',
    'back to its caption',
  );

  // A curve, whose handles lie a third along it: selected, the first is dragged down
  await chooseTool(page, 'Curve');
  await clickAt(page, box, 60, 220);
  await clickAt(page, box, 210, 220);
  await waitForData(page, 'undo', 'Add curve');
  await page.keyboard.press('Escape');
  await chooseTool(page, 'Select');
  await clickAt(page, box, 135, 220);
  await page.waitForFunction(() => /^\d+$/.test(document.body.dataset.selection ?? ''));
  await new Promise((resolve) => setTimeout(resolve, 200));
  await page.mouse.move(box.x + 110, box.y + 220);
  await page.mouse.down();
  for (let step = 1; step <= 4; step++) {
    // oxlint-disable-next-line no-await-in-loop
    await page.mouse.move(box.x + 110, box.y + 220 + step * 10);
  }
  await page.mouse.up();
  await waitForData(page, 'undo', 'Move curve handle');

  await chooseTool(page, 'Rectangle');
  await clickAt(page, box, 60, 300);
  // The prompt comes with the engine's answer to the click
  await waitForStatus(page, 'Click the opposite corner');
  await clickAt(page, box, 200, 450);
  await waitForData(page, 'undo', 'Add rectangle');
  assert.equal((await bodyData(page, 'selection')).split(' ').length, 4, 'its four edges selected');

  await chooseTool(page, 'Piece');
  await clickAt(page, box, 130, 375);
  await waitForData(page, 'undo', 'Add piece');
  const newPiece = await bodyData(page, 'selection');
  // Two lines over its top edge take that edge's place, and undo puts it back
  await chooseTool(page, 'Line');
  await clickAt(page, box, 60, 300);
  await clickAt(page, box, 130, 275);
  await waitForData(page, 'undo', 'Add line');
  await clickAt(page, box, 200, 300);
  await page.waitForFunction(() => document.body.dataset.selection !== '', { timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');
  await chooseTool(page, 'Select');
  await clickAt(page, box, 130, 375);
  await waitForData(page, 'selection', newPiece);
  await page.keyboard.down('Shift');
  await clickAt(page, box, 95, 287);
  await clickAt(page, box, 165, 287);
  await page.keyboard.up('Shift');
  await page.waitForFunction(() => document.body.dataset.selection?.split(' ').length === 3, { timeout: TIMEOUT_MS });
  await page.select('#selection-command', 'replaceInOutline');
  await waitForData(page, 'undo', 'Replace in outline');
  await page.waitForFunction(() => document.querySelector('#status')?.textContent.startsWith('Replaced ') === true, {
    timeout: TIMEOUT_MS,
  });
  for (const step of ['Add line', 'Add line', 'Add piece']) {
    // oxlint-disable-next-line no-await-in-loop
    await pressWithMod(page, 'z');
    // oxlint-disable-next-line no-await-in-loop
    await waitForData(page, 'undo', step);
  }
  await page.keyboard.press('Escape');
  await clickAt(page, box, 130, 375);
  await waitForData(page, 'selection', newPiece);
  // The Pieces box: the piece isolated and, with nothing selected, Escape shows
  // everything again; hidden and brought back; none an undo step
  const viewNote = async (text: string): Promise<void> => {
    await page.waitForFunction(
      (wanted) => (document.querySelector('#piece-view')?.getAttribute('title') ?? '').includes(wanted),
      { timeout: TIMEOUT_MS },
      text,
    );
  };
  const pieceId = await bodyData(page, 'selection');
  await page.select('#piece-view', 'isolate');
  await viewNote('isolated');
  assert.equal(await bodyData(page, 'selection'), pieceId, 'the piece stays selected');
  await page.keyboard.press('Escape');
  await waitForData(page, 'selection', '');
  await page.keyboard.press('Escape');
  await page.waitForSelector('#piece-view:not(.chosen)', { timeout: TIMEOUT_MS });
  // With no piece selected or out of sight, the Pieces box is not shown
  await waitForBox(page, '#piece-view', false);
  await chooseTool(page, 'Select');
  await clickAt(page, box, 150, 375);
  await waitForData(page, 'selection', pieceId);
  await page.select('#piece-view', 'hide');
  await viewNote('1 piece hidden');
  await waitForData(page, 'selection', '');
  await page.select('#piece-view', 'showAll');
  await page.waitForSelector('#piece-view:not(.chosen)', { timeout: TIMEOUT_MS });
  await clickAt(page, box, 150, 375);
  await waitForData(page, 'selection', pieceId);
  assert.equal(await bodyData(page, 'undo'), 'Add piece', 'no undo step');
  // The new piece's rows: cut twice, folded on an edge and given its own colour
  await page.waitForSelector(field('cut'), { timeout: TIMEOUT_MS });
  await page.$eval(field('cut'), (shown) => {
    if (shown instanceof HTMLInputElement) {
      shown.value = '2';
      shown.dispatchEvent(new Event('change'));
    }
  });
  await waitForData(page, 'undo', 'Change cut');
  await page.select('.property-value[data-row="fold"] select', '1');
  await waitForData(page, 'undo', 'Change fold');
  await page.select('.property-value[data-row="fillColor"] select', '1');
  await waitForData(page, 'undo', 'Change fill');
  // An edge given its own allowance: its new row takes the cursor
  await page.select('.property-value[data-row="ownAllowance"] select', '1');
  await waitForData(page, 'undo', 'Add edge allowance');
  await page.waitForFunction(
    () => document.activeElement?.closest('.property-value')?.getAttribute('data-row')?.endsWith('.allowance') === true,
    { timeout: TIMEOUT_MS },
  );
  await chooseTool(page, 'Notch');
  await clickAt(page, box, 130, 300);
  await waitForData(page, 'undo', 'Add notch');

  await chooseTool(page, 'Circle');
  await clickAt(page, box, 130, 560);
  await clickAt(page, box, 170, 560);
  await waitForData(page, 'undo', 'Add circle or arc');

  // A seam from the rectangle piece's top edge to its bottom one
  await chooseTool(page, 'Seam');
  await clickAt(page, box, 100, 300);
  await waitForStatus(page, 'Side A');
  await page.keyboard.press('Tab');
  await waitForStatus(page, 'Side B');
  await clickAt(page, box, 100, 450);
  await page.keyboard.press('Enter');
  await waitForData(page, 'undo', 'Add seam');

  // A note: the Text tool adds it and opens its text to type
  await chooseTool(page, 'Text');
  await clickAt(page, box, 60, 650);
  await waitForData(page, 'undo', 'Add note');
  await page.waitForSelector('textarea.note-editor', { timeout: TIMEOUT_MS });
  await page.keyboard.type('Cut 2 on fold');
  await pressWithMod(page, 'Enter');
  await waitForData(page, 'undo', 'Change note');
  assert.equal(await page.$('textarea.note-editor'), null, 'the text field closed');

  // A callout from the circle's centre, its text to the right
  await chooseTool(page, 'Callout');
  await clickAt(page, box, 130, 560);
  await waitForStatus(page, "Click where the callout's text goes");
  await clickAt(page, box, 240, 600);
  await waitForData(page, 'undo', 'Add callout');
  const calloutId = await bodyData(page, 'selection');
  await page.waitForSelector('textarea.note-editor', { timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');

  // Dragging the note by its text
  await chooseTool(page, 'Select');
  await page.mouse.move(box.x + 64, box.y + 653);
  await page.mouse.down();
  for (let step = 1; step <= 4; step++) {
    // oxlint-disable-next-line no-await-in-loop
    await page.mouse.move(box.x + 64 + step * 10, box.y + 653 + step * 5);
  }
  await page.mouse.up();
  await waitForData(page, 'undo', 'Move note');
  // Its text retyped in the Properties tab, drawn on the canvas as it is typed, then on two
  // lines, and made bold
  await page.waitForSelector('.property-value[data-row="noteText"] textarea', { timeout: TIMEOUT_MS });
  const inkBefore = await inkedPixels(page);
  await page.$eval('.property-value[data-row="noteText"] textarea', (shown) => {
    if (shown instanceof HTMLTextAreaElement) {
      shown.focus();
      shown.select();
    }
  });
  await page.keyboard.type('Cut 2 on fold WWWWWWWWWWWWWWWW');
  await new Promise((resolve) => setTimeout(resolve, 300));
  assert.ok((await inkedPixels(page)) > inkBefore, 'the text typed shows on the canvas');
  await pressWithMod(page, 'a');
  await page.keyboard.type('Cut 2');
  await page.keyboard.press('Enter');
  await page.keyboard.type('on fold');
  // This Properties field uses Ctrl+Enter on every platform.
  await page.keyboard.down('Control');
  await page.keyboard.press('Enter');
  await page.keyboard.up('Control');
  await waitForData(page, 'undo', 'Change note text');
  await page.click(field('noteBold'));
  await waitForData(page, 'undo', 'Change note');

  // The callout, selected by its text, has its tip dragged from the circle's centre to the rectangle's corner
  await clickAt(page, box, 243, 602);
  await waitForData(page, 'selection', calloutId);
  await new Promise((resolve) => setTimeout(resolve, 200));
  await page.mouse.move(box.x + 130, box.y + 560);
  await page.mouse.down();
  for (let step = 1; step <= 4; step++) {
    // oxlint-disable-next-line no-await-in-loop
    await page.mouse.move(box.x + 130 + step * 17.5, box.y + 560 - step * 27.5);
  }
  try {
    await page.waitForFunction(() => document.querySelector('#status')?.textContent.includes('AD'), { timeout: 3000 });
  } catch (error: unknown) {
    throw new Error(`the tip: ${await status(page)} ${await bodyData(page, 'selection')}`, { cause: error });
  }
  await page.mouse.up();
  await waitForData(page, 'undo', 'Move callout tip');

  // Every label drawn adds ink
  await page.select('#labels', 'none');
  await new Promise((resolve) => setTimeout(resolve, 300));
  const unlabelled = await inkedPixels(page);
  await page.select('#labels', 'all');
  await new Promise((resolve) => setTimeout(resolve, 300));
  assert.ok((await inkedPixels(page)) > unlabelled + MIN_INKED_PIXELS, 'labels drawn');

  // Export SVG downloads the draft; Print… downloads the tiled PDF on the paper chosen, and opens it
  // in a tab of its own for the browser's viewer to print
  const downloaded = async (name: string, start: string): Promise<string> => {
    let text = '';
    for (let tries = 0; tries < 100 && !text.startsWith(start); tries++) {
      // oxlint-disable-next-line no-await-in-loop
      text = await readFile(join(downloads, name), 'latin1').catch(() => '');
      // oxlint-disable-next-line no-await-in-loop
      await new Promise((resolve) => setTimeout(resolve, 100));
    }
    return text;
  };
  await page.click('#toolbar button[title="Download the draft as SVG, as the canvas shows it"]');
  assert.ok((await downloaded('skirt-pieces.svg', '<')).includes('<svg'), 'the draft downloaded');
  await page.click('#toolbar button[title="Print the pieces at full size, tiled on pages"]');
  await page.waitForSelector('.print-dialog[open]', { timeout: TIMEOUT_MS });
  await page.select('#print-paper', 'Letter');
  await page.click('.print-buttons button:nth-child(2)');
  assert.ok((await downloaded('skirt-pieces.pdf', '%PDF')).startsWith('%PDF'), 'the PDF downloaded');
  assert.equal(await status(page), 'Downloaded skirt-pieces.pdf: print it at 100% (actual size)', 'said so');
  const viewer = browser.waitForTarget((target) => target.url().startsWith('blob:'), { timeout: TIMEOUT_MS });
  await page.click('.print-buttons button:nth-child(1)');
  // The viewer's tab is closed again, and the editor brought back to the front
  await (await (await viewer).page())?.close();
  await page.bringToFront();
  await page.click('.print-buttons button:nth-child(3)');
  await page.waitForFunction(() => document.querySelector('.print-dialog[open]') === null, { timeout: TIMEOUT_MS });

  // The Materials tab and dialog: a material added and named, a size refused and put back, the
  // name undone in the dialog, then the material deleted
  await page.click('.side-column [data-tab="materials"]');
  const materialRows = '.materials .material-grid tbody tr';
  await page.waitForSelector(materialRows, { timeout: TIMEOUT_MS });
  const materialCount = (await page.$$(materialRows)).length;
  await page.click('.materials .material-edit');
  await page.waitForSelector('.materials-dialog[open]', { timeout: TIMEOUT_MS });
  await page.click('.materials-left .list-buttons button:first-child');
  await waitForData(page, 'undo', 'Add material');
  await page.waitForFunction(() => document.activeElement?.id === 'material-name', { timeout: TIMEOUT_MS });
  await page.keyboard.type('Lining');
  await page.keyboard.press('Enter');
  await waitForData(page, 'undo', 'Rename material');
  await page.waitForSelector('.materials-dialog tr.selected[data-name="Lining"]', { timeout: TIMEOUT_MS });
  await page.click('#material-width');
  await page.keyboard.type('wide');
  await page.keyboard.press('Enter');
  await page.waitForSelector('#material-width.refused', { timeout: TIMEOUT_MS });
  await page.keyboard.press('Escape');
  await page.waitForSelector('#material-width:not(.refused)', { timeout: TIMEOUT_MS });
  assert.ok(await page.$('.materials-dialog[open]'), 'Escape put the field back, leaving the dialog open');
  await page.focus('.materials-dialog .material-grid');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', 'Add material');
  await page.click('.materials-left .list-buttons button:last-child');
  await waitForData(page, 'undo', 'Delete material');
  await page.click('.materials-bottom button');
  await page.waitForFunction(() => document.querySelector('.materials-dialog[open]') === null, { timeout: TIMEOUT_MS });
  assert.equal((await page.$$(materialRows)).length, materialCount, 'the tab lists them as before');

  // The Garment tab: the pieces as sewn; a click selects one on the canvas,
  // which outlines it here, and Export… downloads the view as SVG and PNG
  await page.click('.side-column [data-tab="garment"]');
  await page.waitForFunction(
    () =>
      (document.querySelector('.garment-drawing')?.shadowRoot?.querySelectorAll('polygon[data-id]').length ?? 0) >= 2,
    { timeout: TIMEOUT_MS },
  );
  const garmentPiece = await page.evaluate(() => {
    const shape = document.querySelector('.garment-drawing')?.shadowRoot?.querySelector('polygon[data-id]');
    if (!(shape instanceof SVGPolygonElement)) {
      return undefined;
    }
    const shapeBox = shape.getBoundingClientRect();
    return { id: shape.dataset.id ?? '', x: shapeBox.left + shapeBox.width / 2, y: shapeBox.top + shapeBox.height / 2 };
  });
  assert.ok(garmentPiece !== undefined, 'a piece drawn');
  await page.mouse.click(garmentPiece.x, garmentPiece.y);
  await waitForData(page, 'selection', garmentPiece.id);
  await page.waitForFunction(
    () =>
      document
        .querySelector('.garment-drawing')
        ?.shadowRoot?.querySelector('polygon[stroke="rgb(30, 120, 220)"]') instanceof SVGPolygonElement,
    { timeout: TIMEOUT_MS },
  );
  await page.click('.garment-toolbar button');
  await page.waitForSelector('.garment-export[open]', { timeout: TIMEOUT_MS });
  await page.click('.garment-export-buttons button.default');
  assert.ok((await downloaded('skirt-pieces-garment.svg', '<')).includes('<svg'), 'the SVG downloaded');
  await page.click('.garment-toolbar button');
  await page.waitForSelector('.garment-export[open]', { timeout: TIMEOUT_MS });
  await page.click('.garment-export label:nth-of-type(2) input');
  await page.click('.garment-export-width input', { count: 3 });
  await page.type('.garment-export-width input', '200');
  await page.click('.garment-export-buttons button.default');
  assert.ok((await downloaded('skirt-pieces-garment.png', '\x89PNG')).startsWith('\x89PNG'), 'the PNG downloaded');

  // The Problems tab, at the foot of the column with the count on its icon:
  // choosing one selects what it is about on the canvas
  assert.ok((await page.$('.side-foot [data-tab="problems"]')) !== null, 'at the foot of the column');
  await page.click('.side-column [data-tab="problems"]');
  await page.waitForSelector('.problems-list li', { timeout: TIMEOUT_MS });
  const problemRows = await page.$$eval('.problems-list li', (rows) => rows.map((row) => row.textContent));
  assert.equal(
    await page.$eval('[data-tab="problems"] .side-badge', (badge) => badge.textContent),
    String(problemRows.length),
    'counted on the icon',
  );
  assert.equal(
    await page.$eval('.side-title span', (title) => title.textContent),
    `Problems (${String(problemRows.length)})`,
    'and in the title',
  );
  const edgeProblem = problemRows.findIndex((text) => text.includes('is an outline edge in no piece'));
  assert.ok(edgeProblem >= 0, 'an edge in no piece listed');
  await page.click(`.problems-list li:nth-child(${String(edgeProblem + 1)})`);
  await page.waitForFunction(
    (piece) => document.body.dataset.selection !== '' && document.body.dataset.selection !== piece,
    { timeout: TIMEOUT_MS },
    garmentPiece.id,
  );
  assert.ok(
    await page.$eval('.problems-list li.chosen', (row) => row.textContent.includes('is an outline edge in no piece')),
    'the problem stays chosen',
  );

  // The Features tab: a double hem along the back's bottom edge, chosen in the Objects tab, then undone
  const undoBefore = await bodyData(page, 'undo');
  await page.click('.side-column [data-tab="objects"]');
  const search = '.list-panel:not([hidden]) input[type=search]';
  await page.click(search, { count: 3 });
  await page.type(search, 'Line_C_J');
  // The list is refilled as the search narrows: the row is clicked once it is the only one
  await page.waitForFunction(
    () => {
      const rows = document.querySelectorAll('.list-panel:not([hidden]) tbody tr');
      return rows.length === 1 && rows[0]?.textContent.includes('Line_C_J') === true;
    },
    { timeout: TIMEOUT_MS },
  );
  await clickReplaced(page, '.list-panel:not([hidden]) tbody tr');
  await page.waitForFunction(() => document.body.dataset.selection !== '', { timeout: TIMEOUT_MS });
  await page.click('.side-column [data-tab="features"]');
  await page.waitForSelector('.feature-kinds option', { timeout: TIMEOUT_MS });
  await page.select('.feature-kinds', 'hem');
  await page.waitForFunction(() => document.querySelector('.feature-header')?.textContent === 'Along Line_C_J', {
    timeout: TIMEOUT_MS,
  });
  assert.ok(await isDisabled(page, '#feature-turnUnder'), 'no turn under for a single hem');
  await page.select('#feature-style', '1');
  await page.waitForFunction(
    () => {
      const turnUnder = document.querySelector('#feature-turnUnder');
      return turnUnder instanceof HTMLInputElement && !turnUnder.disabled;
    },
    { timeout: TIMEOUT_MS },
  );
  await page.click('.feature-apply');
  await waitForData(page, 'undo', 'Insert Hem');
  assert.equal(await status(page), 'Hem added along Line_C_J', 'said so');
  await pressWithMod(page, 'z');
  await waitForData(page, 'undo', undoBefore);

  // Every example listed is on the site, and one opens with the measurement file it names beside it
  const examples = await page.$$eval('.files-example', (buttons) =>
    buttons.map((button) => (button instanceof HTMLElement ? (button.dataset.example ?? '') : '')),
  );
  assert.ok(examples.length > 0, 'examples in the Files tab');
  for (const example of examples) {
    // oxlint-disable-next-line no-await-in-loop
    const found = await page.evaluate(async (path) => (await fetch(`examples/${path}`)).ok, example);
    assert.ok(found, `the example ${example} is on the site`);
  }
  const dialogsBefore = dialogs.length;
  await openExample(page, 'circle-skirt/circle-skirt.sloper');
  await page.waitForFunction(
    () => document.querySelector('#status')?.textContent === 'Measurements from size-table.slm',
    {
      timeout: TIMEOUT_MS,
    },
  );
  assert.equal(await page.title(), 'circle-skirt.sloper — OpenSloper', 'the example opened');
  assert.deepEqual(
    dialogs.slice(dialogsBefore),
    ['The pattern has changes not saved. Drop them?'],
    'asked before dropping the changes',
  );

  const stampFile = join(downloads, 'fold.svg');
  await writeFile(
    stampFile,
    '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">\n' +
      '<svg xmlns="http://www.w3.org/2000/svg" width="20mm" height="10mm" viewBox="0 0 20 10">' +
      '<path d="M0 0 H20 V10 H0 Z"/></svg>',
  );
  const chooseStamp = async (path: string): Promise<void> => {
    const [chooser] = await Promise.all([
      page.waitForFileChooser(),
      page.click('#toolbar button[title="Import SVG Stamp…"]'),
    ]);
    await chooser.accept([path]);
  };
  await chooseStamp(stampFile);
  await waitForStatus(page, 'Added the stamp fold.svg');
  await waitForData(page, 'undo', 'Add stamp');
  assert.ok((await bodyData(page, 'selection')) !== '', 'the stamp is selected');
  await page.click('#toolbar button[title="Undo Add stamp"]');
  await waitForData(page, 'undo', '');
  await waitForData(page, 'selection', '');
  const largeStamp = join(downloads, 'large.svg');
  await writeFile(largeStamp, Buffer.alloc(8 * 1024 * 1024 + 1));
  await chooseStamp(largeStamp);
  await waitForStatus(page, 'The file is too large for a stamp');
  assert.equal(await bodyData(page, 'undo'), '', 'an oversized file adds no step');

  // SCREENSHOT names a PNG file to keep what the canvas shows at the end
  if ((process.env.SCREENSHOT ?? '') !== '') {
    await page.mouse.move(box.x + box.width / 2, box.y + box.height - 20);
    await new Promise((resolve) => setTimeout(resolve, 300));
    await page.screenshot({ path: `${process.env.SCREENSHOT ?? ''}.png` });
  }

  await page.click('.side-column [data-tab="measurements"]');
  await page.waitForSelector('#measurement-test:enabled', { timeout: TIMEOUT_MS });
  const emptySet = join(downloads, 'empty.slm');
  await writeFile(emptySet, JSON.stringify({ format: 'measurements', version: 1, units: 'mm', measurements: [] }));
  const measurementsInput = await page.$('input#measurements-input');
  assert.ok(measurementsInput !== null, 'the measurements input');
  await measurementsInput.uploadFile(emptySet);
  await waitForStatus(page, 'Measurements from empty.slm');
  await page.waitForFunction(() => document.querySelector('#measurement-file')?.textContent === 'empty.slm', {
    timeout: TIMEOUT_MS,
  });
  assert.ok(
    await isDisabled(page, '#measurement-test'),
    'no test sizes after replacing the measurements with an empty set',
  );

  // File > New: asked before dropping the changes, then the unit, preset to
  // the open pattern's (the example is in cm); an empty, untitled pattern
  const dialogsBeforeNew = dialogs.length;
  await page.keyboard.press('p');
  await page.mouse.click(box.x + 40, box.y + 40);
  await waitForData(page, 'undo', 'Add point');
  await page.click('#toolbar button[title="Start a new pattern"]');
  await page.waitForSelector('#new-units', { timeout: TIMEOUT_MS });
  assert.deepEqual(dialogs.slice(dialogsBeforeNew), ['The pattern has changes not saved. Drop them?'], 'asked first');
  assert.equal(
    await page.$eval('#new-units', (select) => (select instanceof HTMLSelectElement ? select.value : '')),
    'cm',
    "the open pattern's unit",
  );
  await page.select('#new-units', 'in');
  await page.click('.convert-buttons button.default');
  await waitForStatus(page, 'New pattern in in');
  assert.equal(await bodyData(page, 'undo'), '', 'no history');
  assert.equal(await bodyData(page, 'modified'), 'false', 'not modified');
  assert.equal(await page.title(), 'Untitled — OpenSloper', 'untitled');
  await chooseTool(page, 'Select');

  assert.deepEqual(problems, [], 'no errors on the page');
  console.log(
    `Design app: opened, drew ${String(inked)} pixels; chose from the lists, added, edited and deleted a variable; added, dragged and undid a point and edited it in the Properties tab, taking a formula suggestion, as a piece (an edge's own allowance focused) and a note, its text drawn as typed; drew a line, a curve, ` +
      `dragged its handle, a rectangle, a piece, a notch, a circle and a seam; wrote a note and a callout, moved the note and the callout's tip; labelled everything; exported the draft and printed it to PDF; added, renamed and deleted a material; selected a piece in the Garment tab and exported it; chose a problem; added a hem from the Features tab; ` +
      `edited and saved a measurement, added and reverted one and tried a test size; opened an example and saw test sizes disable with an empty set; started a new pattern in inches. ` +
      (await status(page)),
  );
} finally {
  await browser.close();
  close();
  await rm(downloads, { recursive: true, force: true });
}
