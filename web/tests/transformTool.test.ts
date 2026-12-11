import assert from 'node:assert/strict';
import { test } from 'node:test';
import { setImmediate } from 'node:timers/promises';
import { ViewTransform } from '../src/editor/view.ts';
import { isRecord, type JsonRecord } from '../src/engine/replies.ts';
import { TransformTool, type CanvasToolHost } from '../src/ui/canvasTools.ts';

// A tool whose engine answers each click with the next reply in turn, once
// the gate opens
function transformTool(replies: JsonRecord[], gate: Promise<void> = Promise.resolve()) {
  const calls: JsonRecord[] = [];
  const aims: JsonRecord[] = [];
  const ghosts: number[][][] = [];
  const selected: string[][] = [];
  let done = 0;
  const host: CanvasToolHost = {
    document: {
      read: async (_method: string, params?: object) => {
        aims.push(isRecord(params) ? params : {});
        return { lines: [[0, 0, 10, 10]], points: [10, 10], mark: null, objects: [], message: 'aim' };
      },
      call: async (_method: string, params?: object) => {
        calls.push(isRecord(params) ? params : {});
        await gate;
        return replies.shift() ?? assert.fail('no reply left');
      },
    },
    view: new ViewTransform(),
    drawRole: '',
    select: (ids) => selected.push(ids),
    showSnap: () => undefined,
    showSnapRing: () => undefined,
    showMessage: () => undefined,
    showToolObjects: () => undefined,
    showSeamSides: () => undefined,
    showTransformGhost: (lines) => ghosts.push(lines),
    transformDone: () => {
      done++;
    },
    showBox: () => undefined,
    zoomStep: () => undefined,
    zoomToBox: () => undefined,
    noteAdded: () => undefined,
    pointAt: () => undefined,
    fail: (error) => assert.fail(String(error)),
  };
  return { tool: new TransformTool(host, 'transform'), calls, aims, ghosts, selected, done: () => done };
}

void test('the pivot picked is passed back, and the made copies are selected', async () => {
  const { tool, calls, selected, done } = transformTool([
    { result: 'picked', point: 5, base: null, message: 'turn', done: false, select: null },
    { result: 'made', point: 5, base: null, message: '', done: true, select: [9] },
  ]);
  tool.begin('rotate', [3], 'pick the pivot');
  tool.click({ x: 1, y: 1 }, false);
  await setImmediate();
  tool.click({ x: 50, y: 50 }, true, true);
  await setImmediate();
  assert.equal(calls.length, 2);
  assert.equal(calls[1]?.point, 5);
  assert.equal(calls[1]?.coarse, true);
  assert.equal(calls[1]?.noSnap, true);
  assert.deepEqual(calls[1]?.sources, [3]);
  assert.deepEqual(selected, [['9']]);
  assert.equal(done(), 1);
});

void test('a move shows the ghost, and Escape takes it away', async () => {
  const { tool, ghosts, done } = transformTool([]);
  tool.begin('move', [3], 'pick the base');
  tool.move({ x: 20, y: 20 });
  await setImmediate();
  await setImmediate();
  assert.deepEqual(ghosts.at(-1), [[0, 0, 10, 10]]);
  assert.equal(tool.cancel(), true);
  assert.deepEqual(ghosts.at(-1), []);
  assert.equal(done(), 1);
});

void test('a move while a click is answered aims the ghost where the pointer went', async () => {
  const opens: (() => void)[] = [];
  const gate = new Promise<void>((resolve) => {
    opens.push(resolve);
  });
  const { tool, aims } = transformTool(
    [{ result: 'picked', point: null, base: 5, message: 'place', done: false, select: null }],
    gate,
  );
  tool.begin('move', [3], 'pick the base');
  tool.click({ x: 100, y: 160 }, false);
  tool.move({ x: 100, y: 200 });
  opens[0]?.();
  await setImmediate();
  await setImmediate();
  assert.equal(aims.at(-1)?.y, new ViewTransform().toModel({ x: 100, y: 200 }).y);
});
