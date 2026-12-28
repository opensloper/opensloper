// The Claude tab of the web Publish app (issue #503), in a browser against
// the stand-ins for the host (fakeCloud.ts, fakeAssistant.ts): no tab without
// an assistant, a question about the layout, a change in one undo step, the
// sheet drawn by the page, and another layout ending the conversation. What
// the tab shares with Design's is in assistant.ts. Set PICTURE to a file to
// keep a picture of the tab.
import assert from 'node:assert/strict';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import { ASSISTANT, FakeAssistant, says, usesTool } from './fakeAssistant.ts';
import {
  keysTaken,
  launchBrowser,
  openExample,
  serveApp,
  TIMEOUT_MS,
  waitForData,
  waitForNoProblems,
  watchProblems,
} from './browser.ts';

const TAB = '[data-tab="claude"]';
const EXAMPLE = 'circle-skirt/circle-skirt.slayout';
const cloud = new FakeCloud();
const assistant = new FakeAssistant();
const { port, close } = await serveApp({
  root: 'out/publish',
  handle: (request, response) => assistant.handle(request, response) || cloud.handle(request, response),
});
const browser = await launchBrowser();

async function visit(): Promise<{ page: Page; problems: string[] }> {
  const page = await browser.newPage();
  await page.setViewport({ width: 1200, height: 800 });
  const problems = watchProblems(page);
  await page.goto(`http://127.0.0.1:${String(port)}/`);
  await waitForData(page, 'ready', 'true');
  return { page, problems };
}

async function transcript(page: Page): Promise<string> {
  return page.$eval('.claude-transcript', (element) => element.textContent);
}

// Asks, and waits for the answer and the end of the question
async function ask(page: Page, question: string, answer: string): Promise<void> {
  await page.click('.claude-question');
  await page.keyboard.type(question);
  await page.keyboard.press('Enter');
  await page
    .waitForFunction(
      (wanted) =>
        document.querySelector('.claude-transcript')?.textContent.includes(wanted) === true &&
        document.querySelector('.claude-panel[data-running="false"]') !== null,
      { timeout: TIMEOUT_MS },
      answer,
    )
    .catch(async (error: unknown) => {
      throw new Error(`waiting for "${answer}": "${await transcript(page)}"`, { cause: error });
    });
}

try {
  const without = await visit();
  assert.equal(await without.page.$(TAB), null, 'no tab without an assistant');
  await without.page.close();

  cloud.assistant = ASSISTANT;
  const { page, problems } = await visit();
  page.on('dialog', (dialog) => {
    void dialog.accept();
  });
  await openExample(page, EXAMPLE);
  await waitForNoProblems(page);
  await page.click(TAB);
  await page.waitForSelector('.claude-panel[data-state="ready"]', { timeout: TIMEOUT_MS });
  assert.match(await transcript(page), /arrange the layout.*Test Cloud, and from there to Anthropic.*images of the/su);
  assert.ok(
    await page.$eval('.claude-measurements', (label) => label instanceof HTMLElement && label.offsetParent === null),
    'no measurements to keep back',
  );

  // A change, in one undo step, with the sheet looked at
  assistant.script.push(
    usesTool('layout_state', {}),
    usesTool('add_note', { text: 'Cut on the fold', x: 20, y: 20 }),
    usesTool('render', { width: 700 }),
    says('Added a note'),
  );
  await ask(page, 'Note the fold', 'Added a note');
  const undo = await page.$$eval('button', (buttons) => buttons.map((button) => button.title).join('\n'));
  assert.match(undo, /Undo Claude: Add note/u);
  const last = assistant.requests.at(-1) ?? '';
  assert.match(last, /^\{\s*"app"\s*:\s*"publish"/u);
  assert.ok(last.includes('circle-skirt.sloper') && last.includes('Cut on the fold'), 'the layout as it is');
  const png = /"media_type"\s*:\s*"image\/png"\s*,\s*"data"\s*:\s*"([^"]+)"/u.exec(last)?.[1] ?? '';
  const picture = Buffer.from(png, 'base64');
  assert.equal(picture.toString('latin1', 1, 4), 'PNG');
  assert.equal(picture.readUInt32BE(16), 700, 'as wide as Claude asked');
  assert.ok(picture.length > 3000, 'with the sheet on it');
  if (process.env.PICTURE !== undefined) {
    await page.screenshot({ path: process.env.PICTURE });
  }

  // Keys pressed in the conversation are not the sheet's
  assert.deepEqual(await keysTaken(page, '.claude-transcript'), []);

  // Another layout, and the next question starts a new conversation
  await openExample(page, EXAMPLE);
  await waitForNoProblems(page);
  await page.click(TAB);
  assistant.script.push(says('A fresh start'));
  await ask(page, 'And now', 'A fresh start');
  assert.match(await transcript(page), /Another file is open, so this is a new conversation/u);
  assert.ok(!(assistant.requests.at(-1) ?? '').includes('Note the fold'));

  assert.deepEqual(problems, [], 'no errors on the page');
  console.log('Claude tab in Publish: none without an assistant; read, changed and drew the layout, and began again');
} finally {
  await browser.close();
  close();
}
