// The Claude tab of the web Design app (issue #503), in a browser against
// stand-ins for the host (fakeCloud.ts, fakeAssistant.ts): no tab without an
// assistant, a question answered, a tool that changes the pattern in one undo
// step, a picture drawn by the page, a tool held while the user drags, Stop,
// Continue, New Conversation, the measurements choice, and each way a host
// can refuse. Set PICTURE to a file to keep a picture of the tab.
import assert from 'node:assert/strict';
import type { Page } from 'puppeteer-core';
import { FakeCloud } from './fakeCloud.ts';
import { ASSISTANT, cutOff, FakeAssistant, says, trailsOff, usesTool } from './fakeAssistant.ts';
import {
  keysTaken,
  launchBrowser,
  openExample,
  serveApp,
  TIMEOUT_MS,
  waitFor,
  waitForData,
  watchProblems,
} from './browser.ts';

const TAB = '[data-tab="claude"]';
const cloud = new FakeCloud();
const assistant = new FakeAssistant();
const { port, close } = await serveApp({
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

async function waitForText(page: Page, selector: string, text: string): Promise<void> {
  await page
    .waitForFunction(
      (at, wanted) => document.querySelector(at)?.textContent.includes(wanted) === true,
      {
        timeout: TIMEOUT_MS,
      },
      selector,
      text,
    )
    .catch(async (error: unknown) => {
      const is = await page.$eval(selector, (element) => element.textContent);
      throw new Error(`waiting for "${text}" in ${selector}: "${is}"`, { cause: error });
    });
}

async function waitForIdle(page: Page): Promise<void> {
  await page.waitForSelector('.claude-panel[data-running="false"]', { timeout: TIMEOUT_MS });
}

async function ask(page: Page, question: string): Promise<void> {
  await page.click('.claude-question');
  await page.keyboard.type(question);
  await page.keyboard.press('Enter');
}

async function shown(page: Page, selector: string): Promise<boolean> {
  return page.$eval(selector, (element) => element instanceof HTMLElement && element.offsetParent !== null);
}

async function typed(page: Page): Promise<string> {
  return page.$eval('.claude-question', (each) => (each instanceof HTMLTextAreaElement ? each.value : ''));
}

async function transcript(page: Page): Promise<string> {
  return page.$eval('.claude-transcript', (element) => element.textContent);
}

try {
  // No assistant, or one on another origin or with a query: no tab
  for (const address of [undefined, 'https://elsewhere.test/api/', '/api/assistant', `${ASSISTANT}?key=1`]) {
    cloud.assistant = address;
    // oxlint-disable-next-line no-await-in-loop
    const { page } = await visit();
    // oxlint-disable-next-line no-await-in-loop
    assert.equal(await page.$(TAB), null, `no tab for ${String(address)}`);
    // oxlint-disable-next-line no-await-in-loop
    await page.close();
  }

  cloud.assistant = ASSISTANT;
  const { page, problems } = await visit();
  await openExample(page, 'bodice-block/bodice-buttons.sloper');
  assert.equal(assistant.usageAsked, 0, 'the use is not asked for before the tab is opened');
  await page.click(TAB);
  await page.waitForSelector('.claude-panel[data-state="ready"]', { timeout: TIMEOUT_MS });
  await waitForText(page, '.claude-state', '80%');
  assert.match(await transcript(page), /Test Cloud, and from there to Anthropic.*and the measurement values\./su);

  // A tool that changes the pattern, in one undo step
  assistant.script.push(usesTool('add_variable', { name: 'claude_ease', formula: '12' }), says('Added é – done'));
  await ask(page, 'Add ease');
  await waitForText(page, '.claude-transcript', 'Added é – done');
  await waitForIdle(page);
  assert.match(await transcript(page), /You: Add ease.*add_variable.*Claude: Added/su);
  const undo = await page.$$eval('button', (buttons) => buttons.map((button) => button.title).join('\n'));
  assert.match(undo, /Undo Claude: /u);
  const [first = '', second = ''] = assistant.requests;
  assert.ok(first.startsWith('{') && !/"model"|"max_tokens"/u.test(first), 'the host chooses the model and limits');
  assert.ok(second.includes('claude_ease') && second.includes('tool_result'));

  // The window's state and a picture, drawn by the page
  assistant.script.push(usesTool('ui_state', {}), usesTool('render', { format: 'png', width: 640 }), says('A bodice'));
  await ask(page, 'What is it?');
  await waitForText(page, '.claude-transcript', 'A bodice');
  await waitForIdle(page);
  const last = assistant.requests.at(-1) ?? '';
  const png = /"media_type"\s*:\s*"image\/png"\s*,\s*"data"\s*:\s*"([^"]+)"/u.exec(last)?.[1] ?? '';
  const picture = Buffer.from(png, 'base64');
  assert.equal(picture.toString('latin1', 1, 4), 'PNG');
  assert.equal(picture.readUInt32BE(16), 640, 'as wide as Claude asked');
  assert.ok(picture.length > 5000, 'with the draft on it');
  assert.ok(last.includes('bodice-buttons.sloper') && last.includes('minX'), 'the window as it is');
  if (process.env.PICTURE !== undefined) {
    await page.screenshot({ path: process.env.PICTURE });
  }

  // While the user drags a box, the next tool waits
  const canvas = await (await page.$('#canvas'))?.boundingBox();
  assert.ok(canvas !== null && canvas !== undefined);
  assistant.script.push(usesTool('add_variable', { name: 'held', formula: '1' }), says('Held on'));
  await ask(page, 'And another');
  await page.mouse.move(canvas.x + 60, canvas.y + 60);
  await page.mouse.down();
  await page.mouse.move(canvas.x + 90, canvas.y + 90, { steps: 4 });
  await waitForText(page, '.claude-transcript', '› add_variable');
  await page.waitForFunction(() => document.querySelectorAll('.claude-tool').length === 4, { timeout: TIMEOUT_MS });
  const before = assistant.requests.length;
  await new Promise((resolve) => setTimeout(resolve, 400));
  assert.equal(assistant.requests.length, before, 'the tool waits for the drag');
  await page.mouse.up();
  await waitForText(page, '.claude-transcript', 'Held on');
  await waitForIdle(page);

  // Stop closes the connection, and what was said stays
  assistant.script.push(trailsOff('Let me think'));
  await ask(page, 'Think');
  await waitForText(page, '.claude-transcript', 'Let me think');
  await page.click('.claude-stop');
  await waitForIdle(page);
  await waitFor(() => assistant.dropped === 1, 'the connection to close');
  assert.ok(!(await shown(page, '.claude-continue')), 'nothing to continue after Stop');

  // Cut off at the host's limit: Continue in Stop's place
  assistant.script.push(cutOff('First half'), says('second half'));
  await ask(page, 'Explain');
  await page.waitForSelector('.claude-continue:not([hidden])', { timeout: TIMEOUT_MS });
  assert.ok(!(await shown(page, '.claude-stop')));
  await page.click('.claude-continue');
  await waitForText(page, '.claude-transcript', 'second half');
  await waitForIdle(page);
  assert.ok((assistant.requests.at(-1) ?? '').includes('First half'));

  // Cut off before Claude said anything: the question is in the conversation, so it is not in the box again
  assistant.script.push(cutOff(''), says('At last'));
  await ask(page, 'Think hard');
  await page.waitForSelector('.claude-continue:not([hidden])', { timeout: TIMEOUT_MS });
  assert.equal(await typed(page), '');
  await page.click('.claude-continue');
  await waitForText(page, '.claude-transcript', 'At last');
  await waitForIdle(page);
  assert.equal((assistant.requests.at(-1) ?? '').split('Think hard').length, 2, 'asked once');

  // Keys pressed in the conversation are not the canvas's
  assert.deepEqual(await keysTaken(page, '.claude-transcript'), []);

  // Markup in an answer is text
  assistant.script.push(says('<b id=bad>bold</b>'));
  await ask(page, 'Bold');
  await waitForText(page, '.claude-transcript', '<b id=bad>');
  assert.equal(await page.$('#bad'), null);
  await waitForIdle(page);

  // The measurements kept back: a new conversation, without the tool that reads them
  await page.click('.claude-measurements input');
  assistant.script.push(says('Kept back'));
  await ask(page, 'Again');
  await waitForText(page, '.claude-transcript', 'Kept back');
  await waitForIdle(page);
  const withheld = assistant.requests.at(-1) ?? '';
  assert.ok(!withheld.includes('Explain') && !withheld.includes('"get_measurements"'));

  // New Conversation
  await page.click('.claude-new');
  await waitForText(page, '.claude-transcript', 'The measurement values are kept back');
  assert.ok(!(await transcript(page)).includes('Kept back'));

  // Used up: says when it starts again, and the question goes back in the box
  const usedUp = { error: 'used_up', message: 'All <i>used</i>', resets: '2026-12-29T06:30:00Z' };
  assistant.script.push({ status: 429, body: usedUp });
  await ask(page, 'One more');
  await page.waitForSelector('.claude-panel[data-state="usedUp"]', { timeout: TIMEOUT_MS });
  await waitForText(page, '.claude-state', 'All <i>used</i> It starts again ');
  const box = '.claude-question';
  assert.equal(await typed(page), 'One more');
  await page.click('.claude-retry');
  await page.waitForSelector('.claude-panel[data-state="ready"]', { timeout: TIMEOUT_MS });

  // Signed out: a way to sign in, and Try again once signed in
  assistant.usage = { status: 401, body: { error: 'signed_out', message: 'Signed out' } };
  assistant.script.push(assistant.usage);
  await page.click('.claude-ask');
  await page.waitForSelector('.claude-panel[data-state="signedOut"]', { timeout: TIMEOUT_MS });
  assert.match(await page.$eval('.claude-state a', (link) => link.getAttribute('href') ?? ''), /\/sign-in\/\?next=/u);
  assert.ok(await shown(page, '.claude-state a'));

  // Not for now, then not at all
  assistant.usage = { status: 503, body: { error: 'unavailable', message: 'Back at noon' } };
  await page.click('.claude-retry');
  await page.waitForSelector('.claude-panel[data-state="unavailable"]', { timeout: TIMEOUT_MS });
  await waitForText(page, '.claude-state', 'Back at noon');
  assistant.usage = { status: 403, body: { error: 'not_offered', message: 'Not in your plan' } };
  await page.click('.claude-retry');
  await page.waitForSelector('.claude-panel[data-state="notOffered"]', { timeout: TIMEOUT_MS });
  await waitForText(page, '.claude-state', 'Not in your plan');
  assert.ok(await page.$eval(box, (each) => each.matches(':disabled')), 'the question box is off');
  assert.ok(!(await shown(page, '.claude-retry')));

  // Only the refusals above, which the browser itself reports, and nothing of the page's own
  assert.deepEqual(
    problems.filter((problem) => !problem.includes('Failed to load resource')),
    [],
  );
  console.log(
    'Claude tab: none without an assistant; asked, ran tools, drew a picture, waited for a drag, stopped, continued, ' +
      'kept measurements back, started again, and said each refusal',
  );
} finally {
  await browser.close();
  close();
}
