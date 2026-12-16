// A fit view file (NAME.fitview.json, Sloper.Core.FitView), read into typed
// arrays for drawing: each draped copy's mesh in 3D and as drafted, with its
// stretch for each triangle and its ease for each vertex, and the body. The
// engine's validate has checked the file's schema and limits first, so a
// member of the wrong kind here is a slip, reported as an Error.
import { isRecord } from '../engine/replies.ts';

export interface FitViewCopy {
  name: string;
  // Its material's colour, #rrggbb
  color: string;
  // The Fit tab's lines for it, already in words
  summary: string[];
  // x, y, z for each vertex, in mm
  vertices: Float32Array;
  // x, y for each vertex as drafted, in mm
  points: Float32Array;
  // Three vertex indices for each triangle
  triangles: Uint32Array;
  // The largest and the smallest stretch for each triangle, 1 unstretched
  stretch: Float32Array;
  // The ease at each vertex, in mm; undefined when the drape had no body
  ease: Float32Array | undefined;
}

export interface FitViewBody {
  vertices: Float32Array;
  triangles: Uint32Array;
}

export interface FitView {
  name: string;
  // The Blender frame the drape was read at
  frame: number;
  copies: FitViewCopy[];
  // The body; undefined when it was left out of the file
  body: FitViewBody | undefined;
}

function member(record: Record<string, unknown>, key: string, where: string): unknown {
  const value = record[key];
  if (value === undefined) {
    throw new Error(`${where} has no ${key}`);
  }
  return value;
}

function text(record: Record<string, unknown>, key: string, where: string): string {
  const value = member(record, key, where);
  if (typeof value !== 'string') {
    throw new TypeError(`${where}'s ${key} is not text`);
  }
  return value;
}

function numbers(value: unknown, what: string): number[] {
  if (!Array.isArray(value) || !value.every((item) => typeof item === 'number')) {
    throw new TypeError(`${what} is not a list of numbers`);
  }
  return value;
}

// A flat list of numbers in groups of Size
function floats(value: unknown, size: number, what: string): Float32Array {
  const list = numbers(value, what);
  if (list.length % size !== 0) {
    throw new Error(`${what} is not in groups of ${String(size)}`);
  }
  return Float32Array.from(list);
}

// A flat list of triangles, each a vertex's index below Count
function indices(value: unknown, count: number, what: string): Uint32Array {
  const list = numbers(value, what);
  if (list.length % 3 !== 0) {
    throw new Error(`${what} is not in groups of 3`);
  }
  if (!list.every((index) => Number.isInteger(index) && index >= 0 && index < count)) {
    throw new Error(`${what} names a vertex there is not`);
  }
  return Uint32Array.from(list);
}

function readCopy(item: unknown, index: number): FitViewCopy {
  const where = `copies[${String(index)}]`;
  if (!isRecord(item)) {
    throw new TypeError(`${where} is not an object`);
  }
  const vertices = floats(member(item, 'vertices', where), 3, `${where}.vertices`);
  const count = vertices.length / 3;
  const points = floats(member(item, 'points', where), 2, `${where}.points`);
  if (points.length / 2 !== count) {
    throw new Error(`${where} has not a point for each vertex`);
  }
  const triangles = indices(member(item, 'triangles', where), count, `${where}.triangles`);
  const stretch = floats(member(item, 'stretch', where), 2, `${where}.stretch`);
  if (stretch.length / 2 !== triangles.length / 3) {
    throw new Error(`${where} has not a stretch for each triangle`);
  }
  let ease: Float32Array | undefined;
  if (item.ease !== undefined) {
    ease = floats(item.ease, 1, `${where}.ease`);
    if (ease.length !== count) {
      throw new Error(`${where} has not an ease for each vertex`);
    }
  }
  const summary = member(item, 'summary', where);
  if (!Array.isArray(summary) || !summary.every((line) => typeof line === 'string')) {
    throw new TypeError(`${where}.summary is not a list of text`);
  }
  return {
    name: text(item, 'name', where),
    color: text(item, 'color', where),
    summary,
    vertices,
    points,
    triangles,
    stretch,
    ease,
  };
}

// The fit view in FileText; an Error when it is not one
export function parseFitView(fileText: string): FitView {
  const root: unknown = JSON.parse(fileText);
  if (!isRecord(root)) {
    throw new TypeError('the file is not a JSON object');
  }
  const copies = member(root, 'copies', 'the file');
  if (!Array.isArray(copies)) {
    throw new TypeError('copies is not a list');
  }
  const frame = member(root, 'frame', 'the file');
  if (typeof frame !== 'number') {
    throw new TypeError('frame is not a number');
  }
  let body: FitViewBody | undefined;
  if (root.body !== undefined) {
    if (!isRecord(root.body)) {
      throw new TypeError('body is not an object');
    }
    const vertices = floats(member(root.body, 'vertices', 'body'), 3, 'body.vertices');
    body = {
      vertices,
      triangles: indices(member(root.body, 'triangles', 'body'), vertices.length / 3, 'body.triangles'),
    };
  }
  return {
    name: text(root, 'name', 'the file'),
    frame,
    copies: copies.map((item, index) => readCopy(item, index)),
    body,
  };
}
