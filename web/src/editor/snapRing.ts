// The snap ring's shape: where its handles sit and which one the pointer is
// on, in screen pixels. A copy of the ring functions in Sloper.Editor.Snap,
// run here rather than in the engine since it is done on every move; keep the
// two the same. Where each handle goes, its angle, comes from the engine
// (editor_snap_choices).

import type { Vec2 } from './view.ts';

// How long the button is held still on a spot before the ring opens, in ms
export const SNAP_RING_HOLD_MS = 400;
// The ring's radius, from its centre to its handles' centres, in pixels
export const SNAP_RING_RADIUS = 56;
// Degrees between handles on the same side
export const SNAP_RING_SPACING = 45;

// Degrees clockwise from straight up, as seen on screen with y down
function clockAngle(offset: Vec2): number {
  const result = (Math.atan2(offset.x, -offset.y) * 180) / Math.PI;
  return result < 0 ? result + 360 : result;
}

// Between two clock angles, the shorter way round
function angleApart(first: number, second: number): number {
  const result = Math.abs(first - second);
  return result > 180 ? 360 - result : result;
}

// Where the handle at angle sits, from the ring's centre
export function snapRingHandle(angle: number): Vec2 {
  const radians = (angle * Math.PI) / 180;
  return { x: SNAP_RING_RADIUS * Math.sin(radians), y: -SNAP_RING_RADIUS * Math.cos(radians) };
}

// The handle the pointer is on, offset from the ring's centre, or -1: the one
// nearest in angle, within SNAP_RING_SPACING, from half the radius out to half
// as far again
export function snapRingHandleAt(angles: readonly number[], offset: Vec2): number {
  const reach = Math.hypot(offset.x, offset.y);
  if (reach < SNAP_RING_RADIUS / 2 || reach > (SNAP_RING_RADIUS * 3) / 2) {
    return -1;
  }
  const pointing = clockAngle(offset);
  // Within the spacing; between two as near, the first
  let result = -1;
  let bestApart = SNAP_RING_SPACING + 1e-9;
  angles.forEach((angle, index) => {
    const apart = angleApart(pointing, angle);
    if (apart < bestApart) {
      result = index;
      bestApart = apart;
    }
  });
  return result;
}

// True when a pointer this far from the ring's centre has left it, which
// closes it during a drag: more than twice its radius away
export function snapRingLeft(offset: Vec2): boolean {
  return Math.hypot(offset.x, offset.y) > 2 * SNAP_RING_RADIUS;
}
