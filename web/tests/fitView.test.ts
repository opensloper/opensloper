// The web drape viewer's reading of a fit view file (issue #451): the
// meshes into typed arrays, with the ease and the body optional, and a
// member of the wrong shape refused
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseFitView } from '../src/drape/fitView.ts';
import { isRecord } from '../src/engine/replies.ts';

// As the format's example (Sloper.Core.FileInfo)
function example(): Record<string, unknown> {
  return {
    format: 'fit-view',
    version: 1,
    units: 'mm',
    name: 'Skirt',
    frame: 120,
    copies: [
      {
        name: 'skirt Front 1',
        color: '#4f7fb0',
        summary: ['Stretch: 2.1% over 95% of it, 4.8% at most'],
        vertices: [-152.4, -118.07, 982.5, -141.9, -121.33, 981.76, -147, -119.5, 960.2],
        points: [0, 0, 10, 0, 5, 20],
        triangles: [0, 1, 2],
        stretch: [1.021, 0.987],
        ease: [12.5, 11.8, 14],
      },
    ],
    body: { vertices: [0, 0, 0, 100, 0, 0, 0, 100, 0], triangles: [0, 1, 2] },
  };
}

function copyOf(file: Record<string, unknown>): Record<string, unknown> {
  const copies = file.copies;
  assert.ok(Array.isArray(copies));
  const first: unknown = copies[0];
  assert.ok(isRecord(first));
  return first;
}

void test('a fit view is read into typed arrays', () => {
  const view = parseFitView(JSON.stringify(example()));
  assert.equal(view.name, 'Skirt');
  assert.equal(view.frame, 120);
  assert.equal(view.copies.length, 1);
  const copy = view.copies[0];
  assert.ok(copy !== undefined);
  assert.equal(copy.name, 'skirt Front 1');
  assert.equal(copy.color, '#4f7fb0');
  assert.deepEqual(copy.summary, ['Stretch: 2.1% over 95% of it, 4.8% at most']);
  assert.equal(copy.vertices.length, 9);
  assert.ok(Math.abs((copy.vertices[2] ?? 0) - 982.5) < 1e-3);
  assert.deepEqual([...copy.points], [0, 0, 10, 0, 5, 20]);
  assert.deepEqual([...copy.triangles], [0, 1, 2]);
  assert.ok(Math.abs((copy.stretch[0] ?? 0) - 1.021) < 1e-6);
  assert.equal(copy.ease?.length, 3);
  assert.equal(view.body?.triangles.length, 3);
});

void test('the ease and the body may be left out', () => {
  const file = example();
  delete file.body;
  delete copyOf(file).ease;
  const view = parseFitView(JSON.stringify(file));
  assert.equal(view.body, undefined);
  assert.equal(view.copies[0]?.ease, undefined);
});

void test('a member of the wrong shape is refused', () => {
  const cases: [string, (file: Record<string, unknown>) => void, RegExp][] = [
    ['not an object', (file) => (file.copies = 'none'), /copies is not a list/],
    ['no name', (file) => delete file.name, /has no name/],
    ['vertices not in threes', (file) => (copyOf(file).vertices = [1, 2]), /groups of 3/],
    ['a point short', (file) => (copyOf(file).points = [0, 0, 1, 1]), /a point for each vertex/],
    ['a missing vertex', (file) => (copyOf(file).triangles = [0, 1, 3]), /names a vertex there is not/],
    ['a stretch short', (file) => (copyOf(file).stretch = []), /a stretch for each triangle/],
    ['an ease short', (file) => (copyOf(file).ease = [1]), /an ease for each vertex/],
    ['text in a list', (file) => (copyOf(file).vertices = ['1', 2, 3]), /not a list of numbers/],
    ['a body vertex missing', (file) => (file.body = { vertices: [0, 0, 0], triangles: [0, 1, 2] }), /body.triangles/],
  ];
  for (const [what, spoil, message] of cases) {
    const file = example();
    spoil(file);
    assert.throws(() => parseFitView(JSON.stringify(file)), message, what);
  }
  assert.throws(() => parseFitView('[]'), /not a JSON object/);
});
