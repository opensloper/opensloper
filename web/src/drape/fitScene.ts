// What the drape viewer's 3D view draws from a fit view: each triangle's
// three corners on their own, the body's first and then each copy's, with
// the triangle's normal, and a colour for each corner by what the view
// shows. Corners are not shared, as stretch is one colour for a triangle.
import type { Vec3 } from '../editor/drapeCamera.ts';
import { easeColour, stretchColour, type FitColour } from '../editor/fitColours.ts';
import type { FitView } from './fitView.ts';

// What the pieces' colours show: their fit maps, or their materials'
export type ColourBy = 'stretch' | 'ease' | 'plain';

// The body's colour, as BODY_COLOR in Sloper.Core.DrapeScene
const BODY_COLOUR: FitColour = [226 / 255, 214 / 255, 196 / 255];
// What the copies not highlighted are dimmed to, the view's background, and
// how far
const DIM_COLOUR: FitColour = [251 / 255, 250 / 255, 247 / 255];
const DIM_SHARE = 0.75;
// A copy with no ease in Ease is grey
const NO_EASE_COLOUR: FitColour = [0.75, 0.75, 0.75];
const BYTE = 255;
const HEX_RADIX = 16;
// Bytes of a corner's colour: red, green, blue and an unused alpha
export const COLOUR_BYTES = 4;

export interface FitScene {
  // x, y, z of each corner, mm
  positions: Float32Array;
  // Its triangle's normal, of length 1 (0 for a triangle with no area)
  normals: Float32Array;
  // How many corners the body has; the copies' follow
  bodyCorners: number;
  // Where each copy's corners start
  copyStarts: number[];
  corners: number;
  // The box round the copies and the body
  low: Vec3;
  high: Vec3;
}

// A number of a list the file's checks have sized, so always there
function entry(list: Float32Array | Uint32Array, index: number): number {
  return list[index] ?? 0;
}

function addTriangles(
  vertices: Float32Array,
  triangles: Uint32Array,
  positions: Float32Array,
  normals: Float32Array,
  start: number,
): void {
  for (let triangle = 0; triangle < triangles.length / 3; triangle += 1) {
    const a = entry(triangles, triangle * 3) * 3;
    const b = entry(triangles, triangle * 3 + 1) * 3;
    const c = entry(triangles, triangle * 3 + 2) * 3;
    const ux = entry(vertices, b) - entry(vertices, a);
    const uy = entry(vertices, b + 1) - entry(vertices, a + 1);
    const uz = entry(vertices, b + 2) - entry(vertices, a + 2);
    const vx = entry(vertices, c) - entry(vertices, a);
    const vy = entry(vertices, c + 1) - entry(vertices, a + 1);
    const vz = entry(vertices, c + 2) - entry(vertices, a + 2);
    let nx = uy * vz - uz * vy;
    let ny = uz * vx - ux * vz;
    let nz = ux * vy - uy * vx;
    const length = Math.hypot(nx, ny, nz);
    if (length > 0) {
      nx /= length;
      ny /= length;
      nz /= length;
    }
    [a, b, c].forEach((vertex, corner) => {
      const at = (start + triangle * 3 + corner) * 3;
      positions.set(vertices.subarray(vertex, vertex + 3), at);
      normals[at] = nx;
      normals[at + 1] = ny;
      normals[at + 2] = nz;
    });
  }
}

function grow(box: { low: Vec3; high: Vec3 }, vertices: Float32Array): void {
  const { low, high } = box;
  for (let index = 0; index < vertices.length; index += 3) {
    const [x, y, z] = [entry(vertices, index), entry(vertices, index + 1), entry(vertices, index + 2)];
    low.x = Math.min(low.x, x);
    low.y = Math.min(low.y, y);
    low.z = Math.min(low.z, z);
    high.x = Math.max(high.x, x);
    high.y = Math.max(high.y, y);
    high.z = Math.max(high.z, z);
  }
}

export function buildFitScene(view: FitView): FitScene {
  const bodyCorners = view.body?.triangles.length ?? 0;
  const copyStarts: number[] = [];
  let corners = bodyCorners;
  for (const copy of view.copies) {
    copyStarts.push(corners);
    corners += copy.triangles.length;
  }
  const positions = new Float32Array(corners * 3);
  const normals = new Float32Array(corners * 3);
  const box = {
    low: { x: Infinity, y: Infinity, z: Infinity },
    high: { x: -Infinity, y: -Infinity, z: -Infinity },
  };
  if (view.body !== undefined) {
    addTriangles(view.body.vertices, view.body.triangles, positions, normals, 0);
    grow(box, view.body.vertices);
  }
  view.copies.forEach((copy, index) => {
    addTriangles(copy.vertices, copy.triangles, positions, normals, copyStarts[index] ?? 0);
    grow(box, copy.vertices);
  });
  if (box.low.x > box.high.x) {
    box.low = { x: 0, y: 0, z: 0 };
    box.high = { x: 0, y: 0, z: 0 };
  }
  return { positions, normals, bodyCorners, copyStarts, corners, low: box.low, high: box.high };
}

// Ease can be shown when some copy has it
export function hasEase(view: FitView): boolean {
  return view.copies.some((copy) => copy.ease !== undefined);
}

// A #rrggbb colour
export function hexColour(text: string): FitColour {
  const value = Number.parseInt(text.slice(1), HEX_RADIX);
  return [((value >> 16) & BYTE) / BYTE, ((value >> 8) & BYTE) / BYTE, (value & BYTE) / BYTE];
}

function put(colours: Uint8Array, corner: number, colour: FitColour, dimmed: boolean): void {
  const at = corner * COLOUR_BYTES;
  for (let part = 0; part < 3; part += 1) {
    const [own, dim] = [colour[part] ?? 0, DIM_COLOUR[part] ?? 0];
    const value = dimmed ? own + (dim - own) * DIM_SHARE : own;
    colours[at + part] = Math.round(value * BYTE);
  }
  colours[at + 3] = BYTE;
}

// Each corner's colour by ColourBy, with every copy but Chosen dimmed when
// one is (-1 for none)
export function fitSceneColours(view: FitView, scene: FitScene, colourBy: ColourBy, chosen: number): Uint8Array {
  const colours = new Uint8Array(scene.corners * COLOUR_BYTES);
  for (let corner = 0; corner < scene.bodyCorners; corner += 1) {
    put(colours, corner, BODY_COLOUR, false);
  }
  view.copies.forEach((copy, index) => {
    const start = scene.copyStarts[index] ?? 0;
    const dimmed = chosen >= 0 && chosen !== index;
    const plain = hexColour(copy.color);
    for (let triangle = 0; triangle < copy.triangles.length / 3; triangle += 1) {
      const flat =
        colourBy === 'stretch'
          ? stretchColour(entry(copy.stretch, triangle * 2), entry(copy.stretch, triangle * 2 + 1))
          : colourBy === 'plain'
            ? plain
            : undefined;
      for (let corner = 0; corner < 3; corner += 1) {
        const vertex = entry(copy.triangles, triangle * 3 + corner);
        const colour = flat ?? (copy.ease === undefined ? NO_EASE_COLOUR : easeColour(entry(copy.ease, vertex)));
        put(colours, start + triangle * 3 + corner, colour, dimmed);
      }
    }
  });
  return colours;
}
