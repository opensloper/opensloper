// The drape viewer's 3D view: the draped copies and the body drawn with
// WebGL, one shader with a colour for each corner and a depth buffer, lit
// from the camera as the drape app's view is (Sloper.Core.DrapeScene). Its
// gestures are the drape app's: drag to orbit, the middle button to pan and
// the wheel to zoom.
import { DrapeCamera, type DrapeView } from '../editor/drapeCamera.ts';
import type { FitScene } from './fitScene.ts';

// As AMBIENT and DIFFUSE in Sloper.Core.DrapeScene: what faces the viewer is
// brightest. A piece is lit from either side.
const VERTEX_SHADER = `
attribute vec3 position;
attribute vec3 normal;
attribute vec4 colour;
uniform mat4 matrix;
uniform vec3 toward;
varying vec3 shade;
void main() {
  gl_Position = matrix * vec4(position, 1.0);
  float light = clamp(0.35 + 0.65 * abs(dot(normal, toward)), 0.0, 1.0);
  shade = colour.rgb * light;
}
`;

const FRAGMENT_SHADER = `
precision mediump float;
varying vec3 shade;
void main() {
  gl_FragColor = vec4(shade, 1.0);
}
`;

// The view's background, as #view's
const BACKGROUND_RED = 251 / 255;
const BACKGROUND_GREEN = 250 / 255;
const BACKGROUND_BLUE = 247 / 255;
const POSITION_SIZE = 3;
const COLOUR_SIZE = 4;
const MIDDLE_BUTTON = 1;
const LEFT_BUTTON = 0;

function compiled(gl: WebGLRenderingContext, type: number, source: string): WebGLShader {
  const shader = gl.createShader(type);
  if (shader === null) {
    throw new Error('WebGL made no shader');
  }
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (gl.getShaderParameter(shader, gl.COMPILE_STATUS) !== true) {
    throw new Error(gl.getShaderInfoLog(shader) ?? 'a shader did not compile');
  }
  return shader;
}

function linked(gl: WebGLRenderingContext): WebGLProgram {
  const program = gl.createProgram();
  gl.attachShader(program, compiled(gl, gl.VERTEX_SHADER, VERTEX_SHADER));
  gl.attachShader(program, compiled(gl, gl.FRAGMENT_SHADER, FRAGMENT_SHADER));
  gl.linkProgram(program);
  if (gl.getProgramParameter(program, gl.LINK_STATUS) !== true) {
    throw new Error(gl.getProgramInfoLog(program) ?? 'the shaders did not link');
  }
  return program;
}

export class DrapeView3D {
  readonly canvas: HTMLCanvasElement;
  readonly camera = new DrapeCamera();
  private readonly gl: WebGLRenderingContext;
  private readonly program: WebGLProgram;
  private readonly positions: WebGLBuffer;
  private readonly normals: WebGLBuffer;
  private readonly colours: WebGLBuffer;
  private scene: FitScene | undefined;
  private bodyShown = true;
  private frame = 0;
  // The pointer's last place in a drag, and which drag
  private dragging: 'orbit' | 'pan' | undefined;
  private lastX = 0;
  private lastY = 0;

  private constructor(canvas: HTMLCanvasElement, gl: WebGLRenderingContext) {
    this.canvas = canvas;
    this.gl = gl;
    this.program = linked(gl);
    this.positions = gl.createBuffer();
    this.normals = gl.createBuffer();
    this.colours = gl.createBuffer();
    gl.enable(gl.DEPTH_TEST);
    this.listen();
    new ResizeObserver(() => {
      this.redraw();
    }).observe(canvas);
  }

  // The view in Canvas; undefined when the browser cannot draw in WebGL
  static create(canvas: HTMLCanvasElement): DrapeView3D | undefined {
    const gl = canvas.getContext('webgl', { antialias: true });
    if (gl === null) {
      return undefined;
    }
    return new DrapeView3D(canvas, gl);
  }

  show(scene: FitScene, colours: Uint8Array): void {
    const gl = this.gl;
    this.scene = scene;
    gl.bindBuffer(gl.ARRAY_BUFFER, this.positions);
    gl.bufferData(gl.ARRAY_BUFFER, scene.positions, gl.STATIC_DRAW);
    gl.bindBuffer(gl.ARRAY_BUFFER, this.normals);
    gl.bufferData(gl.ARRAY_BUFFER, scene.normals, gl.STATIC_DRAW);
    this.colour(colours);
    this.fitAll();
  }

  colour(colours: Uint8Array): void {
    const gl = this.gl;
    gl.bindBuffer(gl.ARRAY_BUFFER, this.colours);
    gl.bufferData(gl.ARRAY_BUFFER, colours, gl.STATIC_DRAW);
    this.redraw();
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

  // Draws at the next frame, once however often it is asked
  redraw(): void {
    if (this.frame === 0) {
      this.frame = requestAnimationFrame(() => {
        this.frame = 0;
        this.draw();
      });
    }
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

  private attribute(name: string, buffer: WebGLBuffer, size: number, type: number, normalized: boolean): void {
    const gl = this.gl;
    const location = gl.getAttribLocation(this.program, name);
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.enableVertexAttribArray(location);
    gl.vertexAttribPointer(location, size, type, normalized, 0, 0);
  }

  private draw(): void {
    const gl = this.gl;
    const canvas = this.canvas;
    // The backing store at the screen's own pixels, so lines stay sharp
    const ratio = window.devicePixelRatio;
    const width = Math.max(1, Math.round(canvas.clientWidth * ratio));
    const height = Math.max(1, Math.round(canvas.clientHeight * ratio));
    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width;
      canvas.height = height;
    }
    gl.viewport(0, 0, width, height);
    gl.clearColor(BACKGROUND_RED, BACKGROUND_GREEN, BACKGROUND_BLUE, 1);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    const scene = this.scene;
    if (scene === undefined) {
      return;
    }
    gl.useProgram(this.program);
    const { low, high } = scene;
    const target = this.camera.target;
    // Far enough along the view for everything, wherever the target has gone
    const reach =
      Math.hypot(high.x - low.x, high.y - low.y, high.z - low.z) +
      Math.hypot((low.x + high.x) / 2 - target.x, (low.y + high.y) / 2 - target.y, (low.z + high.z) / 2 - target.z);
    gl.uniformMatrix4fv(
      gl.getUniformLocation(this.program, 'matrix'),
      false,
      this.camera.matrix(canvas.clientWidth, canvas.clientHeight, reach),
    );
    const forward = this.camera.forward();
    gl.uniform3f(gl.getUniformLocation(this.program, 'toward'), -forward.x, -forward.y, -forward.z);
    this.attribute('position', this.positions, POSITION_SIZE, gl.FLOAT, false);
    this.attribute('normal', this.normals, POSITION_SIZE, gl.FLOAT, false);
    this.attribute('colour', this.colours, COLOUR_SIZE, gl.UNSIGNED_BYTE, true);
    const first = this.bodyShown ? 0 : scene.bodyCorners;
    gl.drawArrays(gl.TRIANGLES, first, scene.corners - first);
    // For the page's tests: how many corners were drawn
    canvas.dataset.corners = String(scene.corners - first);
  }
}
