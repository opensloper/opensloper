// A host whose storage.json never answers (issue #331), against the stand-in
// server (fakeCloud.ts): Design, Publish, Measurements and the Drape viewer
// still open, without cloud storage, so a stalled host never keeps an app
// from opening. Open… is then the machine's own, not the cloud storage dialog.
import assert from 'node:assert/strict';
import { FakeCloud } from './fakeCloud.ts';
import { launchBrowser, serveApp, waitForData, watchProblems } from './browser.ts';

const cloud = new FakeCloud();
cloud.configAnswered = false;
const apps = [
  ['Design', await serveApp({ handle: cloud.handle })],
  ['Publish', await serveApp({ root: 'out/publish', handle: cloud.handle })],
  ['Measurements', await serveApp({ root: 'out/measurements', handle: cloud.handle })],
  ['Drape viewer', await serveApp({ root: 'out/drape', handle: cloud.handle })],
] as const;
const browser = await launchBrowser();
const watched: string[][] = [];

try {
  // One after another, so each waits on its own stalled storage.json
  for (const [name, app] of apps) {
    // oxlint-disable-next-line no-await-in-loop
    const page = await browser.newPage();
    watched.push(watchProblems(page));
    // oxlint-disable-next-line no-await-in-loop
    await page.goto(`http://127.0.0.1:${String(app.port)}/`);
    // oxlint-disable-next-line no-await-in-loop
    await waitForData(page, 'ready', 'true');
    // oxlint-disable-next-line no-await-in-loop
    assert.equal(await page.$('dialog.cloud-dialog'), null, `${name}: no cloud storage`);
    // oxlint-disable-next-line no-await-in-loop
    await page.close();
  }
  assert.equal(cloud.requests.length, 0, 'the storage API never asked');

  // Answered, the same check finds cloud storage
  cloud.configAnswered = true;
  const answered = await browser.newPage();
  watched.push(watchProblems(answered));
  await answered.goto(`http://127.0.0.1:${String(apps[0][1].port)}/`);
  await waitForData(answered, 'ready', 'true');
  assert.notEqual(await answered.$('dialog.cloud-dialog'), null, 'cloud storage once answered');
  await answered.close();
  assert.deepEqual(watched.flat(), []);
  console.log(
    'Cloud stalled: Design, Publish, Measurements and the Drape viewer opened without cloud storage when storage.json never answered.',
  );
} finally {
  await browser.close();
  for (const [, app] of apps) {
    app.close();
  }
}
