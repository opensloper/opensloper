// Drives the built design app (out/design) in headless Chromium through a
// guided tour (issue #292), as a user would: opens Help > Tours…, chooses
// and starts the tote bag tour, checks the Tour panel's status and that the
// bubble points at what each step names, goes Back, then does every step
// with Show me and Next to the end. Then the card wallet tour to step 4,
// leaves it, picks it up with Continue, goes to step 2 with Start from
// step… and does the rest. Also the first-use hint, in fresh browsers, and
// a link naming a tour (?tour=); then the bubble on an edge, Start this
// step again after a refusal, and Show me stopping as another tour starts.
// Serves the app itself on a free port.
// CHROMIUM overrides the browser path, and SCREENSHOT, a file name without
// .png, keeps pictures of the Tour panel at a few steps.
import assert from 'node:assert/strict';
import type { Dialog, Page } from 'puppeteer-core';
import { launchBrowser, serveApp, TIMEOUT_MS, waitForData, watchProblems } from './browser.ts';

// The Tour panel's heading, as "Title · Step n of m"
async function heading(page: Page): Promise<string> {
  return page.$eval('.tour-heading', (shown) => shown.textContent);
}

// Whether a button of the Tour panel can be clicked
async function canClick(page: Page, selector: string): Promise<boolean> {
  return page.$eval(
    selector,
    (control) => control instanceof HTMLButtonElement && !control.disabled && control.hidden === false,
  );
}

// Waits until the step's own button is ready: Next once the step is done
async function waitForButton(page: Page, selector: string): Promise<void> {
  await page.waitForFunction(
    (wanted: string) => {
      const control = document.querySelector(wanted);
      return control instanceof HTMLButtonElement && !control.disabled && control.hidden === false;
    },
    { timeout: TIMEOUT_MS },
    selector,
  );
}

const NEXT = '.tour-buttons button.default';
// The status line's buttons for the step's state, without its links to the guide
const STEP_BUTTONS = '.tour-status-buttons button:not(.tour-guide-link)';
const SHOW_ME = '.tour-buttons button:nth-last-child(2)';
const BACK = '.tour-buttons button:first-child';

// The canvas's edge, in device pixels, that a drawing in view keeps clear of
const EDGE_PIXELS = 3;
// Darker than this in every channel is the drawing, not the grid
const INK_LEVEL = 150;

// As a step begins, the whole drawing comes into view: nothing drawn on the
// canvas's edges, read from the canvas itself, so the bubble is not seen
async function waitForDrawingInside(page: Page, step: number): Promise<void> {
  try {
    await page.waitForFunction(
      (edge: number, level: number) => {
        const canvas = document.querySelector('#canvas');
        const context = canvas instanceof HTMLCanvasElement ? canvas.getContext('2d') : null;
        if (!(canvas instanceof HTMLCanvasElement) || context === null) {
          return false;
        }
        const { width, height } = canvas;
        const data = context.getImageData(0, 0, width, height).data;
        const inked = (x: number, y: number): boolean => {
          const at = (y * width + x) * 4;
          return (data[at] ?? 255) < level && (data[at + 1] ?? 255) < level && (data[at + 2] ?? 255) < level;
        };
        for (let y = 0; y < height; y += 1) {
          for (let x = 0; x < width; x += 1) {
            const nearEdge = y < edge || y >= height - edge || x < edge || x >= width - edge;
            if (nearEdge && inked(x, y)) {
              return false;
            }
          }
        }
        return true;
      },
      { timeout: TIMEOUT_MS, polling: 100 },
      EDGE_PIXELS,
      INK_LEVEL,
    );
  } catch {
    assert.fail(`the drawing runs off the canvas at step ${String(step)}`);
  }
}

// Does every step from the one shown to step count, with Show me where Next waits
async function runToEnd(page: Page, from: number, count: number, name: string): Promise<void> {
  let shown = from;
  try {
    while (shown <= count) {
      // oxlint-disable-next-line no-await-in-loop
      await page.waitForFunction(
        (step: string) => document.querySelector('.tour-heading')?.textContent.includes(step) === true,
        { timeout: TIMEOUT_MS },
        `Step ${String(shown)} of`,
      );
      // oxlint-disable-next-line no-await-in-loop
      await waitForDrawingInside(page, shown);
      if (shown === count) {
        break;
      }
      // The buttons wait while the step changes
      // oxlint-disable-next-line no-await-in-loop
      await page.waitForFunction(
        (selectors: string[]) =>
          selectors.some((selector) => {
            const control = document.querySelector(selector);
            return control instanceof HTMLButtonElement && !control.disabled && control.hidden === false;
          }),
        { timeout: TIMEOUT_MS },
        [NEXT, SHOW_ME],
      );
      // oxlint-disable-next-line no-await-in-loop
      if (!(await canClick(page, NEXT)) && (await canClick(page, SHOW_ME))) {
        // oxlint-disable-next-line no-await-in-loop
        await page.click(SHOW_ME);
      }
      // oxlint-disable-next-line no-await-in-loop
      await waitForButton(page, NEXT);
      if (shown === 8) {
        // oxlint-disable-next-line no-await-in-loop
        await shoot(page, `${name}-step-8`);
      }
      // oxlint-disable-next-line no-await-in-loop
      await page.click(NEXT);
      shown += 1;
    }
  } catch (error) {
    console.log(
      'failed at',
      await heading(page),
      await status(page),
      await page.$$eval('#toolbar button', (buttons) =>
        buttons.map((each) => each.title).filter((title) => title.startsWith('Undo')),
      ),
      await page.$eval('#status', (line) => line.textContent),
    );
    await shoot(page, `${name}-fail`);
    throw error;
  }
}

// Whether the canvas's hint offering the first tour shows
async function hintShown(page: Page): Promise<boolean> {
  return page.$eval('.tour-hint', (hint) => hint instanceof HTMLElement && hint.hidden === false);
}

// Leaves the tour with the Tour panel's close button
async function leaveTour(page: Page): Promise<void> {
  await page.click('.tour-panel .tour-close');
  await page.waitForFunction(() => document.querySelector('.tour-panel')?.hasAttribute('hidden') === true, {
    timeout: TIMEOUT_MS,
  });
}

// Chooses a tour in the Tours dialog's list and clicks its button: start, continue or startFrom
async function chooseTour(page: Page, name: string, action: string): Promise<void> {
  await page.select('dialog.tours-dialog .tours-list', name);
  await page.click(`dialog.tours-dialog button[data-action="${action}"]`);
}

// Below this many pixels differing past anti-aliasing (STILL_LEVEL in any
// channel), two screenshots of one size show the drawing in the same place.
// Hatching keeps to the canvas's corner, not the drawing, so it changes a few
// thousand as the canvas moves; a drawing that moves changes tens of thousands
const STILL_PIXELS = 10_000;
const STILL_LEVEL = 32;

// How many pixels of two PNG screenshots differ by more than anti-aliasing
async function differentPixels(page: Page, first: Uint8Array, second: Uint8Array): Promise<number> {
  return page.evaluate(
    async (one: string, two: string, level: number) => {
      const [a, b] = await Promise.all(
        [one, two].map(async (data) => {
          const image = await createImageBitmap(await (await fetch(`data:image/png;base64,${data}`)).blob());
          const context = new OffscreenCanvas(image.width, image.height).getContext('2d');
          context?.drawImage(image, 0, 0);
          return context?.getImageData(0, 0, image.width, image.height).data ?? new Uint8ClampedArray();
        }),
      );
      if (a === undefined || b === undefined || a.length !== b.length) {
        return Number.MAX_SAFE_INTEGER;
      }
      let count = 0;
      for (let index = 0; index < a.length; index += 4) {
        const most = Math.max(
          Math.abs((a[index] ?? 0) - (b[index] ?? 0)),
          Math.abs((a[index + 1] ?? 0) - (b[index + 1] ?? 0)),
          Math.abs((a[index + 2] ?? 0) - (b[index + 2] ?? 0)),
        );
        if (most > level) {
          count += 1;
        }
      }
      return count;
    },
    Buffer.from(first).toString('base64'),
    Buffer.from(second).toString('base64'),
    STILL_LEVEL,
  );
}

// The Tour panel's status, after "Status:"
// The links to the guide the Line tool step offers open where they should,
// each in a new tab: window.open is caught, so none opens
async function checkGuideLinks(page: Page): Promise<void> {
  await page.evaluate(() => {
    const opened: string[] = [];
    Object.assign(window, { openedGuides: opened });
    window.open = (address?: string | URL): null => {
      opened.push(String(address));
      return null;
    };
  });
  const captions = await page.$$eval('.tour-guide-link', (buttons) => buttons.map((shown) => shown.textContent));
  assert.deepEqual(captions, ['Read more', 'Lines and curves'], "Read more and the step's other page");
  const links = await page.$$('.tour-guide-link');
  for (const link of links) {
    // oxlint-disable-next-line no-await-in-loop
    await link.click();
  }
  const opened = await page.evaluate(() => {
    const kept: unknown = Reflect.get(window, 'openedGuides');
    return Array.isArray(kept) ? kept.map(String) : [];
  });
  assert.equal(opened.length, 2, 'each opens a page');
  assert.match(opened[0] ?? '', /\/tutorials\/tote-bag\/#2-the-body$/u, 'Read more opens the tutorial at the step');
  assert.match(opened[1] ?? '', /\/design\/drawing\/#lines-and-curves$/u, 'the other page at its heading');
}

async function status(page: Page): Promise<string> {
  return page.$eval('.tour-status', (line) => line.textContent);
}

// Help > Tours…, waiting for both tours
async function openTours(page: Page): Promise<void> {
  const item = await page.$eval('#help-box', (box) =>
    box instanceof HTMLSelectElement ? ([...box.options].find((option) => option.text === 'Tours…')?.value ?? '') : '',
  );
  await page.select('#help-box', item);
  await page.waitForSelector('dialog.tours-dialog[open] option[data-tour="card-wallet"]', { timeout: TIMEOUT_MS });
}

// A tour's line in the Tours dialog: its steps and progress
async function tourProgress(page: Page, name: string): Promise<string> {
  return page.$eval(`.tours-info div[data-tour="${name}"] .tours-steps`, (line) => line.textContent);
}

// Goes to a step with Start from step…, by its number from 1
async function startFromStep(page: Page, step: number): Promise<void> {
  await page.select('.tour-buttons select', 'startFrom');
  await page.waitForSelector('dialog.tour-steps-dialog[open] select', { timeout: TIMEOUT_MS });
  await page.$eval(
    'dialog.tour-steps-dialog select',
    (box, index: number) => {
      if (box instanceof HTMLSelectElement) {
        box.selectedIndex = index;
      }
    },
    step - 1,
  );
  await page.click('dialog.tour-steps-dialog button.default');
  await page.waitForFunction(
    (wanted: string) => document.querySelector('.tour-heading')?.textContent.includes(wanted) === true,
    { timeout: TIMEOUT_MS },
    `Step ${String(step)} of`,
  );
}

// Whether the bubble shows
async function bubbleShown(page: Page): Promise<boolean> {
  return page.$eval('.tour-bubble', (bubble) => bubble instanceof HTMLElement && bubble.hidden === false);
}

// The tote bag's step 6 points at an edge, which the bubble finds as on the
// desktop. Undone to nothing, Show me is refused; Start this step again
// makes the pattern again without asking, as the desktop does, and the
// refusal goes, the marker back
async function refuseAndStartAgain(page: Page): Promise<void> {
  const questions: string[] = [];
  const asked = (dialog: Dialog): void => {
    questions.push(dialog.message());
    void dialog.dismiss();
  };
  page.on('dialog', asked);
  await startFromStep(page, 6);
  await page.waitForFunction(() => document.querySelector('.tour-bubble')?.hasAttribute('hidden') === false, {
    timeout: TIMEOUT_MS,
  });
  assert.match(
    await page.$eval('.tour-bubble', (bubble) => bubble.textContent),
    /^Step 6$/,
    'the bubble points at the edge the step names',
  );
  await page.click('.tour-bubble');
  assert.ok(!(await bubbleShown(page)), 'the marker hidden');
  // Undone to the empty pattern
  for (let undone = 0; undone < 200; undone += 1) {
    // oxlint-disable-next-line no-await-in-loop
    const button = await page.$('#toolbar button[title^="Undo"]:not([disabled])');
    if (button === null) {
      break;
    }
    // oxlint-disable-next-line no-await-in-loop
    await button.click();
    // oxlint-disable-next-line no-await-in-loop
    await new Promise((resolve) => setTimeout(resolve, 20));
  }
  await page.click(SHOW_ME);
  await page.waitForFunction(
    (selector: string) => document.querySelectorAll(selector).length === 1,
    { timeout: TIMEOUT_MS },
    STEP_BUTTONS,
  );
  const refusal = await status(page);
  assert.match(refusal, /not in the pattern/, 'Show me refused');
  await page.click(STEP_BUTTONS);
  await page.waitForFunction(
    (refused: string) => document.querySelector('.tour-status')?.textContent !== refused,
    { timeout: TIMEOUT_MS },
    refusal,
  );
  assert.match(await status(page), /^Not done yet$/, 'the refusal goes once the step begins again');
  assert.equal((await page.$$(STEP_BUTTONS)).length, 0, 'no Start this step again');
  assert.ok(await bubbleShown(page), 'the marker shows again');
  page.off('dialog', asked);
  assert.deepEqual(questions, [], 'Start this step again does not ask');
}

// Show me left running as another tour starts stops, and never acts on the new tour
async function leaveDuringShowMe(page: Page): Promise<void> {
  page.on('dialog', (dialog) => {
    // Dropping the tote bag's pattern for the wallet
    void dialog.accept();
  });
  await startFromStep(page, 4);
  await waitForButton(page, SHOW_ME);
  await page.click(SHOW_ME);
  // The pointer moves to the Line tool first
  await page.waitForFunction(() => document.querySelector('.tour-pointer')?.hasAttribute('hidden') === false, {
    timeout: TIMEOUT_MS,
  });
  await openTours(page);
  await chooseTour(page, 'card-wallet', 'start');
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.startsWith('A card wallet · Step 1 of') === true,
    { timeout: TIMEOUT_MS },
  );
  // Long enough for the old Show me's items to have gone on
  await new Promise((resolve) => setTimeout(resolve, 3000));
  assert.match(await status(page), /^Read this, then click Next$/, 'the new tour untouched');
  assert.ok(await canClick(page, NEXT), 'its buttons work');
  assert.ok(await page.$eval('.tour-pointer', (pointer) => pointer.hasAttribute('hidden')), 'no pointer left');
}

async function shoot(page: Page, name: string): Promise<void> {
  const file = process.env.SCREENSHOT ?? '';
  if (file !== '') {
    await page.screenshot({ path: `${file}-${name}.png` });
  }
}

const { port, close } = await serveApp();
const browser = await launchBrowser();
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1400, height: 900 });
  const problems = watchProblems(page);
  // The only question expected: dropping the tote bag's unsaved pattern for the wallet tour
  let mayDiscard = false;
  page.on('dialog', (dialog) => {
    if (mayDiscard) {
      mayDiscard = false;
      void dialog.accept();
      return;
    }
    problems.push(`unexpected question: ${dialog.message()}`);
    void dialog.dismiss();
  });
  await page.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(page, 'ready', 'true');
  assert.ok(await hintShown(page), 'a new browser is offered the first tour');

  // Help > Tours… lists the bundled tours
  const toursItem = await page.$eval('#help-box', (box) =>
    box instanceof HTMLSelectElement ? ([...box.options].find((option) => option.text === 'Tours…')?.value ?? '') : '',
  );
  assert.notEqual(toursItem, '', 'Tours… is in the Help box');
  await page.select('#help-box', toursItem);
  await page.waitForSelector('dialog.tours-dialog[open] option[data-tour="tote-bag"]', { timeout: TIMEOUT_MS });
  assert.deepEqual(
    await page.$$eval('.tours-list option', (items) => items.map((item) => item.getAttribute('data-tour'))),
    ['tote-bag', 'card-wallet', 'skirt-block', 'bodice-block', 'bodice-sleeve', 'trouser-block'],
    'the bundled tours offered',
  );
  assert.ok(
    await page.$$eval('dialog.tours-dialog button[data-action]', (buttons) =>
      buttons.every((each) => each instanceof HTMLButtonElement && each.disabled),
    ),
    'no tour chosen, so its buttons wait',
  );
  assert.match(await tourProgress(page, 'tote-bag'), /Not started$/, 'a new browser has no progress');
  await page.select('dialog.tours-dialog .tours-list', 'tote-bag');
  assert.ok(
    await page.$eval('dialog.tours-dialog button[data-action="continue"]', (each) =>
      each instanceof HTMLButtonElement ? each.disabled : false,
    ),
    'nothing to continue',
  );
  await page.click('dialog.tours-dialog button[data-action="start"]');
  await page.waitForSelector('.tour-panel:not([hidden])', { timeout: TIMEOUT_MS });
  assert.match(await heading(page), /^A tote bag · Step 1 of \d+$/, 'the first step');
  assert.ok(!(await hintShown(page)), 'starting a tour hides the hint');
  const count = Number(/of (\d+)/.exec(await heading(page))?.[1] ?? 0);
  assert.ok(await canClick(page, NEXT), 'a step with no wait goes on with Next');
  assert.match(await status(page), /^Read this, then click Next$/, 'the status says what to do');
  assert.ok(
    await page.$eval(
      '.tour-panel',
      (panel) =>
        panel.compareDocumentPosition(document.querySelector('.ruler-top') ?? panel) ===
        Node.DOCUMENT_POSITION_FOLLOWING,
    ),
    'the panel is above the rulers',
  );
  await shoot(page, '1-welcome');

  // Show me's speed starts at the default; moved, it is shown and kept
  assert.equal(await page.$eval('.tour-speed-line output', (shown) => shown.textContent), '50%');
  await page.$eval('.tour-speed-line input', (bar) => {
    if (bar instanceof HTMLInputElement) {
      bar.value = '100';
      bar.dispatchEvent(new Event('input'));
    }
  });
  assert.equal(await page.$eval('.tour-speed-line output', (shown) => shown.textContent), '100%');
  assert.equal(await page.evaluate(() => window.localStorage.getItem('opensloper-tour-speed')), '100');

  // The variables step points at its tab; Show me adds them and the step is done
  await page.click(NEXT);
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.includes('Step 2 of') === true,
    {
      timeout: TIMEOUT_MS,
    },
  );
  assert.equal(
    await page.$eval('.tour-target', (lit) => lit.getAttribute('data-tab')),
    'variables',
    'the Variables tab is lit up',
  );
  assert.match(
    await page.$eval('.tour-bubble', (bubble) => bubble.textContent),
    /^Step 2$/,
    'the bubble says the step',
  );
  assert.match(await status(page), /^Not done yet$/, 'waiting for the user');
  assert.ok(!(await canClick(page, NEXT)), 'Next waits for the step');
  await shoot(page, '2-variables');
  await page.click(SHOW_ME);
  await waitForButton(page, NEXT);
  assert.match(await status(page), /Done/, 'Show me did the step');

  assert.ok(await page.$eval('.tour-bubble', (bubble) => bubble.hasAttribute('hidden')), 'a step done needs no bubble');

  // Next, then Back makes the pattern again: the user changed nothing since the step, so it does not ask
  await page.click(NEXT);
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.includes('Step 3 of') === true,
    {
      timeout: TIMEOUT_MS,
    },
  );
  assert.equal(
    await page.$eval('.tour-target', (lit) => lit.getAttribute('data-tool')),
    'line',
    'the Line tool is lit up',
  );
  assert.match(
    await page.$eval('.tour-bubble', (bubble) => bubble.textContent),
    /^Step 3: The Line tool \(L\)$/,
    'the bubble gives the way to it',
  );
  await shoot(page, '4-line-tool');
  await checkGuideLinks(page);
  // Level with the tool, though that is over the Tour panel
  const middle = async (selector: string): Promise<number> =>
    page.$eval(selector, (shown) => {
      const box = shown.getBoundingClientRect();
      return (box.top + box.bottom) / 2;
    });
  assert.ok(
    Math.abs((await middle('.tour-bubble')) - (await middle('.tour-target'))) <= 2,
    'the bubble is level with the Line tool',
  );
  // A click on the bubble hides it, so the text under it can be read; the panel's button shows it again
  await page.click('.tour-bubble');
  assert.ok(await page.$eval('.tour-bubble', (bubble) => bubble.hasAttribute('hidden')), 'a click hides the bubble');
  assert.equal(await page.$eval('.tour-marker', (shown) => shown.textContent), 'Show marker');
  await page.click('.tour-marker');
  assert.ok(!(await page.$eval('.tour-bubble', (bubble) => bubble.hasAttribute('hidden'))), 'Show marker shows it');
  assert.equal(await page.$eval('.tour-marker', (shown) => shown.textContent), 'Hide marker');
  await page.click(BACK);
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.includes('Step 2 of') === true,
    {
      timeout: TIMEOUT_MS,
    },
  );
  // As before the step: the variables are made again by Show me
  assert.ok(!(await canClick(page, NEXT)), 'back before the variables');
  await page.click(SHOW_ME);
  await waitForButton(page, NEXT);
  await page.click(NEXT);

  // Every step to the end, with Show me where the step has it
  await runToEnd(page, 3, count, 'tote');
  assert.match(await status(page), /end of the tour/, 'the last step says the tour is over');
  await shoot(page, '6-end');
  assert.ok((await page.$$(STEP_BUTTONS)).length === 2, 'the tutorial page and Save');

  // Leaving keeps the pattern, and the drawing stays where it was as the panel goes
  const canvasBox = await page.$eval('#canvas', (canvas) => {
    const box = canvas.getBoundingClientRect();
    return { x: box.left, y: box.top + box.height / 2, width: box.width, height: box.height / 2 };
  });
  const before = await page.screenshot({ clip: canvasBox });
  await leaveTour(page);
  await page.waitForFunction(
    (top: number) => document.querySelector('#canvas')?.getBoundingClientRect().top !== top,
    { timeout: TIMEOUT_MS },
    canvasBox.y - canvasBox.height,
  );
  // Drawn again after the move
  await new Promise((resolve) => setTimeout(resolve, 300));
  const after = await page.screenshot({ clip: canvasBox });
  const moved = await differentPixels(page, before, after);
  assert.ok(moved < STILL_PIXELS, `the drawing stays still (${String(moved)} pixels differ)`);
  // The tote bag is kept as finished
  await openTours(page);
  assert.match(await tourProgress(page, 'tote-bag'), /Finished$/, 'the tote bag finished');
  // The card wallet tour to step 4, then left
  mayDiscard = true;
  await chooseTour(page, 'card-wallet', 'start');
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.startsWith('A card wallet · Step 1 of') === true,
    { timeout: TIMEOUT_MS },
  );
  const walletCount = Number(/of (\d+)/.exec(await heading(page))?.[1] ?? 0);
  await runToEnd(page, 1, 4, 'wallet');
  await leaveTour(page);
  // Continue picks it up at step 4
  await openTours(page);
  assert.match(await tourProgress(page, 'card-wallet'), /At step 4 of/, 'the wallet at step 4');
  mayDiscard = true;
  await chooseTour(page, 'card-wallet', 'continue');
  // The heading still says step 4 from before, so wait for the panel to show again
  await page.waitForSelector('.tour-panel:not([hidden])', { timeout: TIMEOUT_MS });
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.startsWith('A card wallet · Step 4 of') === true,
    { timeout: TIMEOUT_MS },
  );
  // The panel's Start from step… goes back to step 2, without asking as nothing changed
  await page.select('.tour-buttons select', 'startFrom');
  await page.waitForSelector('dialog.tour-steps-dialog[open] select', { timeout: TIMEOUT_MS });
  assert.equal(
    await page.$eval('dialog.tour-steps-dialog select', (box) =>
      box instanceof HTMLSelectElement ? box.selectedIndex : -1,
    ),
    3,
    'the step shown is chosen',
  );
  await page.$eval('dialog.tour-steps-dialog select', (box) => {
    if (box instanceof HTMLSelectElement) {
      box.selectedIndex = 1;
    }
  });
  await page.click('dialog.tour-steps-dialog button.default');
  await page.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.startsWith('A card wallet · Step 2 of') === true,
    { timeout: TIMEOUT_MS },
  );
  // Every step from there to the end, with Show me
  await runToEnd(page, 2, walletCount, 'wallet');
  await shoot(page, 'wallet-end');
  assert.match(await status(page), /end of the tour/, 'the wallet is done');

  // The block tours, which start with their measurement set, the sleeve's from the bodice too, to the end with Show me
  const blockCounts: number[] = [];
  for (const [name, title, file] of [
    ['skirt-block', 'A straight skirt block', 'skirt.slm'],
    ['bodice-block', 'A bodice block', 'bodice.slm'],
    ['bodice-sleeve', 'A sleeve block', 'size-table.slm'],
    ['trouser-block', 'A trouser block', 'size-table.slm'],
  ] as const) {
    // oxlint-disable-next-line no-await-in-loop
    await openTours(page);
    mayDiscard = true;
    // oxlint-disable-next-line no-await-in-loop
    await chooseTour(page, name, 'start');
    // oxlint-disable-next-line no-await-in-loop
    await page.waitForFunction(
      (start: string) => document.querySelector('.tour-heading')?.textContent.startsWith(start) === true,
      { timeout: TIMEOUT_MS },
      `${title} · Step 1 of`,
    );
    // oxlint-disable-next-line no-await-in-loop
    const blockCount = Number(/of (\d+)/u.exec(await heading(page))?.[1] ?? 0);
    blockCounts.push(blockCount);
    // oxlint-disable-next-line no-await-in-loop
    await runToEnd(page, 1, blockCount, name);
    // oxlint-disable-next-line no-await-in-loop
    assert.match(await status(page), /end of the tour/, `the ${name} is done`);
    // oxlint-disable-next-line no-await-in-loop
    const fileShown = await page.$eval('#measurement-file', (label) => label.textContent);
    assert.equal(fileShown, file, `the ${name}'s measurements`);
  }

  // A link naming a tour opens the dialog at it, and the address loses it; a tour was started, so no hint
  await page.goto(`http://127.0.0.1:${String(port)}/?tour=card-wallet`);
  await waitForData(page, 'ready', 'true');
  await page.waitForSelector('dialog.tours-dialog[open] .tours-info div.chosen[data-tour="card-wallet"]', {
    timeout: TIMEOUT_MS,
  });
  assert.equal(
    await page.$eval('dialog.tours-dialog .tours-list', (list) =>
      list instanceof HTMLSelectElement ? list.value : '',
    ),
    'card-wallet',
    'the tour named is chosen',
  );
  assert.equal(await page.evaluate(() => window.location.search), '', 'the address loses the tour');
  assert.ok(!(await hintShown(page)), 'no hint once a tour was started');
  assert.deepEqual(problems, [], 'no errors on the page');

  // In a new browser: closing the hint hides it for good
  const closing = await browser.createBrowserContext();
  const closingPage = await closing.newPage();
  await closingPage.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(closingPage, 'ready', 'true');
  assert.ok(await hintShown(closingPage), 'offered again in a new browser');
  await closingPage.click('.tour-hint .tour-close');
  await closingPage.reload();
  await waitForData(closingPage, 'ready', 'true');
  assert.ok(!(await hintShown(closingPage)), 'closed for good');
  // A name that is not a bundled tour's is ignored
  await closingPage.goto(`http://127.0.0.1:${String(port)}/?tour=..%2Fsecret`);
  await waitForData(closingPage, 'ready', 'true');
  assert.equal(await closingPage.$('dialog.tours-dialog[open]'), null, 'no dialog for an unknown tour');
  await closing.close();

  // In another: the hint's Start begins the tote bag tour
  const starting = await browser.createBrowserContext();
  const startingPage = await starting.newPage();
  await startingPage.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(startingPage, 'ready', 'true');
  await startingPage.click('.tour-hint button.default');
  await startingPage.waitForFunction(
    () => document.querySelector('.tour-heading')?.textContent.startsWith('A tote bag · Step 1 of') === true,
    { timeout: TIMEOUT_MS },
  );
  await refuseAndStartAgain(startingPage);
  await leaveDuringShowMe(startingPage);
  await starting.close();
  console.log(
    `Tour: started the tote bag tour, went back, and did its ${String(count)} steps with Show me; then the card wallet's ${String(walletCount)}, leaving at step 4, continuing and starting again from step 2; the skirt, bodice, sleeve and trouser blocks' ${blockCounts.join(', ')}, with their measurements; the first-use hint, a link naming a tour, Start this step again, and Show me stopping with its tour`,
  );
} finally {
  await browser.close();
  close();
}
