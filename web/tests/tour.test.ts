// The guided tour's pure parts (issue #292): where the bubble goes beside
// what it points at, the tutorial's page in the guide, and that the Tours
// dialog offers every bundled tour
import assert from 'node:assert/strict';
import { readdirSync } from 'node:fs';
import { test } from 'node:test';
import { guidePage, placeBubble, tourDelay } from '../src/editor/tour.ts';
import { parseTourStep, parseTourUI } from '../src/ui/tourPanel.ts';
import { BUNDLED_TOURS, progressFromText, tourSpeedOf } from '../src/ui/toursDialog.ts';

const SCREEN = { width: 1000, height: 700 };
const SIZE = { width: 300, height: 200 };

void test('the bubble goes right of a tool, its arrow on its left', () => {
  const placed = placeBubble({ left: 10, top: 100, right: 40, bottom: 130 }, SIZE, SCREEN);
  assert.equal(placed.side, 'left');
  assert.ok(placed.left > 40);
  assert.ok(placed.top >= 8 && placed.top + SIZE.height <= SCREEN.height);
});

void test('left of a side tab, which has no room to its right', () => {
  const placed = placeBubble({ left: 960, top: 100, right: 990, bottom: 130 }, SIZE, SCREEN);
  assert.equal(placed.side, 'right');
  assert.ok(placed.left + SIZE.width < 960);
});

void test('below a wide target with no room either side, and kept on the screen', () => {
  const placed = placeBubble({ left: 0, top: 0, right: 1000, bottom: 40 }, SIZE, SCREEN);
  assert.equal(placed.side, 'top');
  assert.ok(placed.left >= 8 && placed.left + SIZE.width <= SCREEN.width - 8);
  const low = placeBubble({ left: 0, top: 600, right: 1000, bottom: 690 }, SIZE, SCREEN);
  assert.equal(low.side, 'bottom');
  assert.ok(low.top >= 8);
});

void test('level with a tool next to the Tour panel, over the panel', () => {
  const small = { width: 100, height: 30 };
  const placed = placeBubble({ left: 10, top: 100, right: 40, bottom: 130 }, small, SCREEN);
  assert.equal(placed.side, 'left');
  assert.equal(placed.left, 54);
  assert.equal(placed.top, 100);
});

void test("Show me's pace: as always at the default, four times as long at the slowest, a quarter at the fastest", () => {
  assert.equal(tourDelay(700, 50), 700);
  assert.equal(tourDelay(700, 0), 2800);
  assert.equal(tourDelay(700, 100), 175);
  assert.equal(tourDelay(700, 25), 1400);
  assert.equal(tourDelay(700, -10), 2800);
  assert.equal(tourDelay(700, 250), 175);
});

void test('a kept speed is snapped to its steps and kept in its range', () => {
  assert.equal(tourSpeedOf('20'), 20);
  assert.equal(tourSpeedOf(23), 20);
  assert.equal(tourSpeedOf('500'), 100);
  assert.equal(tourSpeedOf('-7'), 0);
  assert.equal(tourSpeedOf('fast'), 50);
});

void test('a tutorial page is a folder of the guide', () => {
  assert.equal(guidePage('tutorials/tote-bag.md'), 'tutorials/tote-bag/');
  assert.equal(guidePage('index.md'), '');
  assert.equal(guidePage('design/index.md'), 'design/');
});

void test('the step and the window as the engine gives them', () => {
  const step = parseTourStep({
    title: 'T',
    tutorial: 'tutorials/x.md',
    index: 2,
    count: 9,
    id: 'b',
    say: 'Hi',
    point: { tool: 'line' },
    wait: null,
    showMe: true,
    last: false,
    status: 'differs',
    message: 'B should be…',
    readMore: 'tutorials/x/#2-the-body',
    more: [{ label: 'Rounded corners', link: 'design/shaping/#rounded-corners' }, 'not a link'],
  });
  assert.equal(step.status, 'differs');
  assert.equal(step.readMore, 'tutorials/x/#2-the-body');
  assert.deepEqual(step.more, [{ label: 'Rounded corners', link: 'design/shaping/#rounded-corners' }]);
  assert.deepEqual(step.point, { tool: 'line' });
  assert.equal(step.waits, false);
  assert.deepEqual(parseTourUI({ tool: 'line', tab: '', selection: [12, '7.2'], drawAs: 'fold' }), {
    tool: 'line',
    tab: '',
    selection: ['12', '7.2'],
    drawAs: 'fold',
  });
});

void test('the Tours dialog offers every bundled tour', () => {
  const files = readdirSync(new URL('../../data/tours', import.meta.url))
    .filter((name) => name.endsWith('.tour.json'))
    .map((name) => name.slice(0, -'.tour.json'.length));
  assert.deepEqual(new Set(BUNDLED_TOURS), new Set(files));
});

void test('kept progress is read for the bundled tours only, whatever the storage holds', () => {
  const kept = progressFromText(
    '{"tote-bag": {"step": "top", "finished": true}, "__proto__": {"step": "x"}, "other": {"step": "y"}, "card-wallet": {"step": 3}}',
  );
  assert.deepEqual(Object.keys(kept), ['tote-bag']);
  assert.deepEqual(kept['tote-bag'], { step: 'top', finished: true });
  assert.equal(Object.getPrototypeOf(kept), Object.prototype, 'the prototype is left alone');
  assert.deepEqual(progressFromText('not json'), {});
  assert.deepEqual(progressFromText(null), {});
  assert.deepEqual(progressFromText('[1, 2]'), {});
});
