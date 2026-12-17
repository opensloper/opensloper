// The flat map of the piece chosen in the drape viewer: its mesh as drafted,
// x right and y down as the design app shows it, coloured as in the 3D view,
// fitted to its panel. As the design app's fit map, the colours of a
// triangle's corners blend across it.
import type { FitViewCopy } from './fitView.ts';
import { MeshPainter } from './meshPainter.ts';

// Share of the panel the piece fills
const FIT_SHARE = 0.92;
// The light falls straight on, so the colours are as they are
const STRAIGHT_ON: [number, number, number] = [0, 0, 1];

export interface FlatMesh {
  // x, y and 0 of each triangle's corners, mm as drafted
  positions: Float32Array;
  // Each facing straight up from the page
  normals: Float32Array;
  low: { x: number; y: number };
  high: { x: number; y: number };
}

export function flatMesh(copy: FitViewCopy): FlatMesh {
  const corners = copy.triangles.length;
  const positions = new Float32Array(corners * 3);
  const normals = new Float32Array(corners * 3);
  const low = { x: Infinity, y: Infinity };
  const high = { x: -Infinity, y: -Infinity };
  copy.triangles.forEach((vertex, corner) => {
    const x = copy.points[vertex * 2] ?? 0;
    const y = copy.points[vertex * 2 + 1] ?? 0;
    positions[corner * 3] = x;
    positions[corner * 3 + 1] = y;
    normals[corner * 3 + 2] = 1;
    low.x = Math.min(low.x, x);
    low.y = Math.min(low.y, y);
    high.x = Math.max(high.x, x);
    high.y = Math.max(high.y, y);
  });
  if (corners === 0) {
    return { positions, normals, low: { x: 0, y: 0 }, high: { x: 0, y: 0 } };
  }
  return { positions, normals, low, high };
}

// WebGL's clip space from the drafted mm, column by column: the box from Low
// to High centred in a panel Width by Height pixels and fitted to it, y down
export function flatMatrix(
  low: { x: number; y: number },
  high: { x: number; y: number },
  width: number,
  height: number,
): Float32Array {
  const across = Math.max(width, 1);
  const down = Math.max(height, 1);
  const scale = FIT_SHARE * Math.min(across / Math.max(high.x - low.x, 1), down / Math.max(high.y - low.y, 1));
  const sx = (2 * scale) / across;
  const sy = (-2 * scale) / down;
  const middleX = (low.x + high.x) / 2;
  const middleY = (low.y + high.y) / 2;
  // prettier-ignore
  return Float32Array.from([
    sx, 0, 0, 0,
    0, sy, 0, 0,
    0, 0, 1, 0,
    -middleX * sx, -middleY * sy, 0, 1,
  ]);
}

export class FlatMapView {
  private readonly painter: MeshPainter;
  private mesh: FlatMesh | undefined;

  private constructor(painter: MeshPainter) {
    this.painter = painter;
  }

  // The flat map in Canvas; undefined when the browser cannot draw in WebGL
  static create(canvas: HTMLCanvasElement): FlatMapView | undefined {
    let view: FlatMapView | undefined;
    const painter = MeshPainter.create(canvas, () => {
      view?.draw();
    });
    if (painter !== undefined) {
      view = new FlatMapView(painter);
    }
    return view;
  }

  // Copy's mesh, with Colours for its corners as the 3D view gives them
  show(copy: FitViewCopy, colours: Uint8Array): void {
    this.mesh = flatMesh(copy);
    this.painter.setMesh(this.mesh.positions, this.mesh.normals);
    this.painter.setColours(colours);
  }

  colour(colours: Uint8Array): void {
    this.painter.setColours(colours);
  }

  private draw(): void {
    this.painter.clear();
    const mesh = this.mesh;
    if (mesh === undefined) {
      return;
    }
    const canvas = this.painter.canvas;
    this.painter.draw(
      flatMatrix(mesh.low, mesh.high, canvas.clientWidth, canvas.clientHeight),
      STRAIGHT_ON,
      0,
      mesh.positions.length / 3,
    );
  }
}
