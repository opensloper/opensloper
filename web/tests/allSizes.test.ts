// What editor_all_sizes gives, read for the canvas, and the room it takes when
// the pattern is fitted
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseAllSizes } from '../src/editor/allSizes.ts';
import { EMPTY_SCENE, sceneBounds, type Scene } from '../src/editor/scene.ts';

void test('sizes and their lines', () => {
  const sizes = parseAllSizes({
    sizes: [
      { size: 'S', colour: '#783CAA', shown: true, lines: [] },
      {
        size: 'M',
        colour: '#CD6E00',
        shown: false,
        lines: [{ id: 12, closed: true, dimmed: false, line: [0, 0, 10, 0, 10, 20] }],
      },
    ],
    problems: [],
  });
  assert.deepEqual(sizes, [
    { size: 'S', colour: '#783CAA', shown: true, lines: [] },
    {
      size: 'M',
      colour: '#CD6E00',
      shown: false,
      lines: [{ id: '12', closed: true, dimmed: false, line: [0, 0, 10, 0, 10, 20] }],
    },
  ]);
  assert.deepEqual(parseAllSizes({}), [], 'nothing without an answer');
});

void test('the other sizes take room in the fit, but not without a pattern', () => {
  const point = { id: '1', name: 'A', state: 'valid', locked: false, dimmed: false, copyOf: '', x: 5, y: 5 } as const;
  const scene: Scene = { ...EMPTY_SCENE, points: [point] };
  assert.deepEqual(sceneBounds(scene, [[-10, 0, 30, 40]]), { minX: -10, minY: 0, maxX: 30, maxY: 40 });
  assert.deepEqual(sceneBounds(scene), { minX: 5, minY: 5, maxX: 5, maxY: 5 });
  assert.equal(sceneBounds(EMPTY_SCENE, [[-10, 0, 30, 40]]), undefined);
});
