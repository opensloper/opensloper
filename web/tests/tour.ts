// Drives the built design app (out/design) in headless Chromium through a
// guided tour (issue #292), as a user would: opens Help > Tours…, chooses
// and starts the tote bag tour, checks the Tour panel's status and that the
// bubble points at what each step names, goes Back, then does every step
// with Show me and Next to the end. Then the card wallet tour to step 4,
// leaves it, picks it up with Continue, goes to step 2 with Start from
// step… and does the rest. Also the first-use hint, in fresh browsers, and
// a link naming a tour (?tour=). Serves the app itself on a free port.
// CHROMIUM overrides the browser path, and SCREENSHOT, a file name without
// .png, keeps pictures of the Tour panel at a few steps.
import assert from 'node:assert/strict';
import type { Page } from 'puppeteer-core';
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
const SHOW_ME = '.tour-buttons button:nth-last-child(2)';
const BACK = '.tour-buttons button:first-child';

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

// The Tour panel's status, after "Status:"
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
    ['tote-bag', 'card-wallet'],
    'both tours offered',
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
  assert.ok(
    await page.evaluate(() => document.querySelector('.tour-status-buttons')?.childElementCount === 2),
    'the tutorial page and Save',
  );

  // Leaving keeps the pattern
  await leaveTour(page);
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
  await starting.close();
  console.log(
    `Tour: started the tote bag tour, went back, and did its ${String(count)} steps with Show me; then the card wallet's ${String(walletCount)}, leaving at step 4, continuing and starting again from step 2; the first-use hint, and a link naming a tour`,
  );
} finally {
  await browser.close();
  close();
}
