// The drape viewer's 3D view: the draped copies and the body, lit from the
// camera as the drape app's view is (Sloper.Core.DrapeScene). Its gestures
// are the drape app's: drag to orbit, the middle button to pan and the wheel
// to zoom.
import { DrapeCamera, type DrapeView } from '../editor/drapeCamera.ts';
import type { FitScene } from './fitScene.ts';
import { MeshPainter } from './meshPainter.ts';

const MIDDLE_BUTTON = 1;
const LEFT_BUTTON = 0;

export class DrapeView3D {
  readonly canvas: HTMLCanvasElement;
  readonly camera = new DrapeCamera();
  private readonly painter: MeshPainter;
  private scene: FitScene | undefined;
  private bodyShown = true;
  // The pointer's last place in a drag, and which drag
  private dragging: 'orbit' | 'pan' | undefined;
  private lastX = 0;
  private lastY = 0;

  private constructor(canvas: HTMLCanvasElement, painter: MeshPainter) {
    this.canvas = canvas;
    this.painter = painter;
    this.listen();
  }

  // The view in Canvas; undefined when the browser cannot draw in WebGL
  static create(canvas: HTMLCanvasElement): DrapeView3D | undefined {
    let view: DrapeView3D | undefined;
    const painter = MeshPainter.create(canvas, () => {
      view?.draw();
    });
    if (painter !== undefined) {
      view = new DrapeView3D(canvas, painter);
    }
    return view;
  }

  show(scene: FitScene, colours: Uint8Array): void {
    this.scene = scene;
    this.painter.setMesh(scene.positions, scene.normals);
    this.painter.setColours(colours);
    this.fitAll();
  }

  colour(colours: Uint8Array): void {
    this.painter.setColours(colours);
  }

  showBody(shown: boolean): void {
    this.bodyShown = shown;
    this.redraw();
  }

  // The whole body and every piece in the view
  fitAll(): void {
    if (this.scene !== undefined) {
      this.camera.fit(this.scene.low, this.scene.high, this.canvas.clientWidth, this.canvas.clientHeight);
    }
    this.redraw();
  }

  showView(view: DrapeView): void {
    this.camera.showView(view);
    this.redraw();
  }

  zoomBy(factor: number): void {
    this.camera.zoomBy(factor);
    this.redraw();
  }

  redraw(): void {
    this.painter.redraw();
  }

  private listen(): void {
    const canvas = this.canvas;
    canvas.addEventListener('pointerdown', (event) => {
      if (event.button !== LEFT_BUTTON && event.button !== MIDDLE_BUTTON) {
        return;
      }
      // The middle button would otherwise scroll the page
      event.preventDefault();
      this.dragging = event.button === MIDDLE_BUTTON ? 'pan' : 'orbit';
      this.lastX = event.clientX;
      this.lastY = event.clientY;
      canvas.setPointerCapture(event.pointerId);
    });
    canvas.addEventListener('pointermove', (event) => {
      if (this.dragging === undefined) {
        return;
      }
      const deltaX = event.clientX - this.lastX;
      const deltaY = event.clientY - this.lastY;
      this.lastX = event.clientX;
      this.lastY = event.clientY;
      if (this.dragging === 'orbit') {
        this.camera.orbit(deltaX, deltaY);
      } else {
        this.camera.pan(deltaX, deltaY);
      }
      this.redraw();
    });
    const stop = (): void => {
      this.dragging = undefined;
    };
    canvas.addEventListener('pointerup', stop);
    canvas.addEventListener('pointercancel', stop);
    canvas.addEventListener(
      'wheel',
      (event) => {
        event.preventDefault();
        this.camera.wheel(event.deltaY);
        this.redraw();
      },
      { passive: false },
    );
  }

  private draw(): void {
    this.painter.clear();
    const scene = this.scene;
    if (scene === undefined) {
      return;
    }
    const { low, high } = scene;
    const target = this.camera.target;
    // Far enough along the view for everything, wherever the target has gone
    const reach =
      Math.hypot(high.x - low.x, high.y - low.y, high.z - low.z) +
      Math.hypot((low.x + high.x) / 2 - target.x, (low.y + high.y) / 2 - target.y, (low.z + high.z) / 2 - target.z);
    const forward = this.camera.forward();
    const first = this.bodyShown ? 0 : scene.bodyCorners;
    this.painter.draw(
      this.camera.matrix(this.canvas.clientWidth, this.canvas.clientHeight, reach),
      [-forward.x, -forward.y, -forward.z],
      first,
      scene.corners - first,
    );
  }
}
