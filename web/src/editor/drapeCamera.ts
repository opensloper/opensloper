// The drape view's orbit camera: a copy of TDrapeCamera and CameraForView in
// Sloper.Core.DrapePlacement, orthographic only, with the drape app's
// gestures from TDrapeCanvas (Sloper.Drape.View). Run here, as it moves on
// every pointer move; keep the two the same.
//
// Coordinates are the drape's, in mm: x to the body's left, y to its back,
// z up. Yaw turns the camera about z (turntable, so up stays up), 0 in front
// of the body; Pitch raises it, 90 looking straight down. Scale is screen
// pixels per mm.

export interface Vec3 {
  x: number;
  y: number;
  z: number;
}

export type DrapeView = 'front' | 'back' | 'left' | 'right' | 'top' | 'threeQuarter';

export const DRAPE_VIEWS: readonly DrapeView[] = ['front', 'back', 'left', 'right', 'top', 'threeQuarter'];

const DEFAULT_SCALE = 0.4;
const DEFAULT_HEIGHT = 1000;
const THREE_QUARTER_YAW = -35;
const THREE_QUARTER_PITCH = 15;
const TOP_PITCH = 90;
const SIDE_YAW = 90;
const BACK_YAW = 180;
// Degrees the view turns per pixel dragged
const ORBIT_DEGREES_PER_PIXEL = 0.4;
const MIN_PITCH = -89;
const MAX_PITCH = 90;
// Share of the view the whole scene fills when fitted
const FIT_SHARE = 0.9;
export const MIN_SCALE = 0.02;
export const MAX_SCALE = 20;
// Zoom In and Zoom Out's step, and a wheel notch's (WHEEL_NOTCH of deltaY)
export const ZOOM_STEP = 1.25;
const WHEEL_ZOOM = 1.15;
const WHEEL_NOTCH = 120;
const FULL_TURN = 360;
const HALF_TURN = 180;
// As ANGLE_SNAP in Sloper.Core.Geometry
const ANGLE_SNAP = 1e-9;

function clamp(value: number, low: number, high: number): number {
  return Math.min(Math.max(value, low), high);
}

function radians(degrees: number): number {
  return (degrees * Math.PI) / HALF_TURN;
}

// An angle in [0, 360), as NormalizeAngle
function normalized(degrees: number): number {
  const result = ((degrees % FULL_TURN) + FULL_TURN) % FULL_TURN;
  // A rounding error just below 360 would otherwise read 359.999...
  return result >= FULL_TURN - ANGLE_SNAP ? 0 : result;
}

function dot(a: Vec3, b: Vec3): number {
  return a.x * b.x + a.y * b.y + a.z * b.z;
}

export class DrapeCamera {
  target: Vec3 = { x: 0, y: 0, z: DEFAULT_HEIGHT };
  yaw = 0;
  pitch = 0;
  scale = DEFAULT_SCALE;

  // Unit vectors of the screen's right and up, and the way the camera looks
  right(): Vec3 {
    return { x: Math.cos(radians(this.yaw)), y: Math.sin(radians(this.yaw)), z: 0 };
  }

  up(): Vec3 {
    const sinYaw = Math.sin(radians(this.yaw));
    const cosYaw = Math.cos(radians(this.yaw));
    const sinPitch = Math.sin(radians(this.pitch));
    return { x: -sinYaw * sinPitch, y: cosYaw * sinPitch, z: Math.cos(radians(this.pitch)) };
  }

  forward(): Vec3 {
    const sinYaw = Math.sin(radians(this.yaw));
    const cosYaw = Math.cos(radians(this.yaw));
    const cosPitch = Math.cos(radians(this.pitch));
    return { x: -sinYaw * cosPitch, y: cosYaw * cosPitch, z: -Math.sin(radians(this.pitch)) };
  }

  // Where a point falls on screen, relative to the middle of the view, x
  // right and y down, in pixels; depth is mm along forward from the target,
  // larger farther away
  project(point: Vec3): { x: number; y: number; depth: number } {
    const offset = { x: point.x - this.target.x, y: point.y - this.target.y, z: point.z - this.target.z };
    return {
      x: dot(offset, this.right()) * this.scale,
      y: -dot(offset, this.up()) * this.scale,
      depth: dot(offset, this.forward()),
    };
  }

  // The move in the plane facing the camera, through the target, that a drag
  // of DeltaX, DeltaY pixels on screen makes
  screenToWorld(deltaX: number, deltaY: number): Vec3 {
    const right = this.right();
    const up = this.up();
    return {
      x: (right.x * deltaX - up.x * deltaY) / this.scale,
      y: (right.y * deltaX - up.y * deltaY) / this.scale,
      z: (right.z * deltaX - up.z * deltaY) / this.scale,
    };
  }

  // Turned to a view, keeping its target and scale
  showView(view: DrapeView): void {
    this.pitch = 0;
    switch (view) {
      case 'front':
        this.yaw = 0;
        break;
      case 'back':
        this.yaw = BACK_YAW;
        break;
      case 'left':
        this.yaw = SIDE_YAW;
        break;
      case 'right':
        this.yaw = -SIDE_YAW;
        break;
      case 'top':
        this.yaw = 0;
        this.pitch = TOP_PITCH;
        break;
      case 'threeQuarter':
        this.yaw = THREE_QUARTER_YAW;
        this.pitch = THREE_QUARTER_PITCH;
        break;
    }
  }

  // A drag of the left button by DeltaX, DeltaY pixels
  orbit(deltaX: number, deltaY: number): void {
    this.yaw = normalized(this.yaw - deltaX * ORBIT_DEGREES_PER_PIXEL);
    this.pitch = clamp(this.pitch + deltaY * ORBIT_DEGREES_PER_PIXEL, MIN_PITCH, MAX_PITCH);
  }

  // A drag of the middle button: what is under the pointer stays under it
  pan(deltaX: number, deltaY: number): void {
    const move = this.screenToWorld(deltaX, deltaY);
    this.target = { x: this.target.x - move.x, y: this.target.y - move.y, z: this.target.z - move.z };
  }

  zoomBy(factor: number): void {
    this.scale = clamp(this.scale * factor, MIN_SCALE, MAX_SCALE);
  }

  // A wheel's DeltaY, in pixels, up to zoom in
  wheel(deltaY: number): void {
    this.zoomBy(WHEEL_ZOOM ** (-deltaY / WHEEL_NOTCH));
  }

  // Fits the box from Low to High in a view Width by Height pixels. The
  // diagonal fits from every side, so turning the view keeps it in.
  fit(low: Vec3, high: Vec3, width: number, height: number): void {
    const span = Math.max(Math.hypot(high.x - low.x, high.y - low.y, high.z - low.z), 1);
    this.target = { x: (low.x + high.x) / 2, y: (low.y + high.y) / 2, z: (low.z + high.z) / 2 };
    this.scale = clamp((FIT_SHARE * Math.min(width, height)) / span, MIN_SCALE, MAX_SCALE);
  }

  // WebGL's clip space from the drape's, column by column, for a view Width
  // by Height pixels. Reach, in mm, is how far from the target along the view
  // anything drawn may be, which the depth buffer covers.
  matrix(width: number, height: number, reach: number): Float32Array {
    const right = this.right();
    const up = this.up();
    const forward = this.forward();
    const across = (2 * this.scale) / Math.max(width, 1);
    const down = (2 * this.scale) / Math.max(height, 1);
    const deep = 1 / Math.max(reach, 1);
    const rows = [
      [right.x * across, right.y * across, right.z * across, -dot(this.target, right) * across],
      [up.x * down, up.y * down, up.z * down, -dot(this.target, up) * down],
      [forward.x * deep, forward.y * deep, forward.z * deep, -dot(this.target, forward) * deep],
      [0, 0, 0, 1],
    ];
    const result = new Float32Array(16);
    for (let column = 0; column < 4; column += 1) {
      for (let row = 0; row < 4; row += 1) {
        result[column * 4 + row] = rows[row]?.[column] ?? 0;
      }
    }
    return result;
  }
}
