// The drape view's camera, with the cases and numbers TTestDrapePlacement
// runs on TDrapeCamera, so the copy stays the same as the original, and the
// drape app's gestures
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DrapeCamera, MAX_SCALE, ZOOM_STEP, type Vec3 } from '../src/editor/drapeCamera.ts';

const TOLERANCE = 1e-6;

function near(message: string, expected: number, actual: number): void {
  assert.ok(Math.abs(actual - expected) < TOLERANCE, `${message}: ${String(actual)}, expected ${String(expected)}`);
}

function screenNear(message: string, x: number, y: number, camera: DrapeCamera, point: Vec3): void {
  const screen = camera.project(point);
  near(`${message} x`, x, screen.x);
  near(`${message} y`, y, screen.y);
}

function cameraAt(target: Vec3, scale: number): DrapeCamera {
  const result = new DrapeCamera();
  result.target = target;
  result.scale = scale;
  return result;
}

void test('front camera', () => {
  const front = cameraAt({ x: 0, y: 0, z: 1000 }, 2);
  // Left of the body is right on screen, up is up
  screenNear('front', 20, -40, front, { x: 10, y: 0, z: 1020 });
  assert.ok(
    front.project({ x: 0, y: -100, z: 1000 }).depth < front.project({ x: 10, y: 0, z: 1020 }).depth,
    'front is nearer',
  );
});

void test('side and top cameras', () => {
  const turned = cameraAt({ x: 0, y: 0, z: 0 }, 1);
  // From the body's left side its front is on the left of the screen
  turned.showView('left');
  screenNear('left view', -50, 0, turned, { x: 0, y: -50, z: 0 });
  turned.showView('back');
  screenNear('back view', -30, 0, turned, { x: 30, y: 0, z: 0 });
  // From above the front is at the bottom of the screen
  turned.showView('top');
  screenNear('top view', 0, 50, turned, { x: 0, y: -50, z: 0 });
  assert.ok(turned.project({ x: 0, y: 0, z: 100 }).depth < 0, 'top is nearest from above');
});

void test('a pan follows the pointer', () => {
  const panned = new DrapeCamera();
  panned.showView('threeQuarter');
  const point = { x: 40, y: -30, z: 900 };
  const before = panned.project(point);
  panned.pan(25, -12);
  screenNear('follows the pointer', before.x + 25, before.y - 12, panned, point);
});

void test('orbit turns and stops looking straight up', () => {
  const orbited = new DrapeCamera();
  orbited.orbit(-100, 50);
  near('yaw', 40, orbited.yaw);
  near('pitch', 20, orbited.pitch);
  orbited.orbit(-800, 1000);
  near('yaw wraps round', 0, orbited.yaw);
  near('pitch stops at the top', 90, orbited.pitch);
  orbited.orbit(0, -1000);
  near('and short of the bottom', -89, orbited.pitch);
});

void test('zoom and the wheel', () => {
  const zoomed = new DrapeCamera();
  zoomed.zoomBy(ZOOM_STEP);
  near('zoom in', 0.5, zoomed.scale);
  zoomed.wheel(120);
  near('a notch down zooms out', 0.5 / 1.15, zoomed.scale);
  zoomed.zoomBy(1e6);
  near('no closer than the most', MAX_SCALE, zoomed.scale);
});

void test('fit centres the box and fits its diagonal', () => {
  const fitted = new DrapeCamera();
  fitted.fit({ x: -300, y: -200, z: 0 }, { x: 300, y: 200, z: 1200 }, 800, 600);
  near('target z', 600, fitted.target.z);
  near('target x', 0, fitted.target.x);
  near('scale', (0.9 * 600) / Math.hypot(600, 400, 1200), fitted.scale);
});

void test('the matrix puts points where project does', () => {
  const viewed = new DrapeCamera();
  viewed.showView('threeQuarter');
  viewed.target = { x: 10, y: 20, z: 900 };
  viewed.scale = 0.5;
  const [width, height, reach] = [800, 600, 2000];
  const matrix = viewed.matrix(width, height, reach);
  const point = { x: 120, y: -80, z: 1100 };
  const entry = (index: number): number => matrix[index] ?? Number.NaN;
  const clip = [0, 1, 2, 3].map(
    (row) => entry(row) * point.x + entry(4 + row) * point.y + entry(8 + row) * point.z + entry(12 + row),
  );
  const screen = viewed.project(point);
  const [clipX = Number.NaN, clipY = Number.NaN, clipZ = Number.NaN, clipW = Number.NaN] = clip;
  near('clip x', screen.x / (width / 2), clipX);
  near('clip y, up', -screen.y / (height / 2), clipY);
  near('clip z', screen.depth / reach, clipZ);
  near('clip w', 1, clipW);
});
