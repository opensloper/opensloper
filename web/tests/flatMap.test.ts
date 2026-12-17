// The drape viewer's flat map: a copy's mesh as drafted, each triangle's
// corners on their own, and fitted to its panel with y down
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { flatMatrix, flatMesh } from '../src/drape/flatMap.ts';
import type { FitViewCopy } from '../src/drape/fitView.ts';

const TOLERANCE = 1e-6;

function near(message: string, expected: number, actual: number | undefined): void {
  assert.ok(
    actual !== undefined && Math.abs(actual - expected) < TOLERANCE,
    `${message}: ${String(actual)}, expected ${String(expected)}`,
  );
}

// A 100 by 40 mm rectangle as drafted, in two triangles
function rectangle(): FitViewCopy {
  return {
    name: 'Front 1',
    color: '#4f7fb0',
    summary: [],
    vertices: new Float32Array(12),
    points: Float32Array.from([10, 20, 110, 20, 110, 60, 10, 60]),
    triangles: Uint32Array.from([0, 1, 2, 0, 2, 3]),
    stretch: Float32Array.from([1, 1, 1, 1]),
    ease: undefined,
  };
}

// Where the matrix takes a drafted point in clip space
function clip(matrix: Float32Array, x: number, y: number): [number, number] {
  return [
    (matrix[0] ?? 0) * x + (matrix[4] ?? 0) * y + (matrix[12] ?? 0),
    (matrix[1] ?? 0) * x + (matrix[5] ?? 0) * y + (matrix[13] ?? 0),
  ];
}

void test('the mesh as drafted, a corner for each of a triangle', () => {
  const mesh = flatMesh(rectangle());
  assert.equal(mesh.positions.length, 6 * 3);
  // The second triangle's last corner is the fourth point
  near('x', 10, mesh.positions[5 * 3]);
  near('y', 60, mesh.positions[5 * 3 + 1]);
  near('flat', 0, mesh.positions[5 * 3 + 2]);
  near('facing up from the page', 1, mesh.normals[5 * 3 + 2]);
  assert.deepEqual(mesh.low, { x: 10, y: 20 });
  assert.deepEqual(mesh.high, { x: 110, y: 60 });
});

void test('fitted to the panel, centred, with y down', () => {
  const { low, high } = flatMesh(rectangle());
  // Wider than the panel's shape: its width fills the share
  const matrix = flatMatrix(low, high, 200, 200);
  const [middleX, middleY] = clip(matrix, 60, 40);
  near('centred across', 0, middleX);
  near('centred down', 0, middleY);
  const [left, top] = clip(matrix, 10, 20);
  near('left edge', -0.92, left);
  near('the top is up the screen', 0.92 * 0.4, top);
});
