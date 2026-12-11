// The snap ring's shape, with the cases Sloper.Tests.Snap runs on
// Sloper.Editor.Snap, so the copy stays the same as the original
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { SNAP_RING_RADIUS, snapRingHandle, snapRingHandleAt, snapRingLeft } from '../src/editor/snapRing.ts';

const TOLERANCE = 1e-6;

function near(message: string, expected: number, actual: number): void {
  assert.ok(Math.abs(actual - expected) < TOLERANCE, `${message}: ${String(actual)}, expected ${String(expected)}`);
}

void test('handles sit at their angle, clockwise from straight up', () => {
  near('top is up', -SNAP_RING_RADIUS, snapRingHandle(0).y);
  near('right', SNAP_RING_RADIUS, snapRingHandle(90).x);
  near('bottom', SNAP_RING_RADIUS, snapRingHandle(180).y);
  near('left', -SNAP_RING_RADIUS, snapRingHandle(270).x);
});

void test('the handle under the pointer', () => {
  const angles = [180, 0, 270];
  assert.equal(snapRingHandleAt(angles, snapRingHandle(180)), 0, 'on the bottom');
  assert.equal(snapRingHandleAt(angles, snapRingHandle(0)), 1, 'on the top');
  assert.equal(snapRingHandleAt(angles, snapRingHandle(250)), 2, 'near the left');
  assert.equal(snapRingHandleAt(angles, { x: -10, y: -SNAP_RING_RADIUS }), 1, 'wraps round');
  assert.equal(snapRingHandleAt(angles, snapRingHandle(90)), -1, 'right is none of them');
  assert.equal(snapRingHandleAt(angles, { x: 2, y: 2 }), -1, 'the centre is none');
  assert.equal(snapRingHandleAt(angles, { x: 0, y: -2 * SNAP_RING_RADIUS }), -1, 'too far out is none');
  assert.equal(snapRingHandleAt([], snapRingHandle(0)), -1, 'no handles');
});

void test('leaving the ring', () => {
  assert.equal(snapRingLeft(snapRingHandle(90)), false, 'on a handle');
  assert.equal(snapRingLeft({ x: 0, y: 2 * SNAP_RING_RADIUS - 1 }), false, 'just inside');
  assert.equal(snapRingLeft({ x: 2 * SNAP_RING_RADIUS + 1, y: 0 }), true, 'past twice the radius');
});
