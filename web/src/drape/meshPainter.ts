// Draws a mesh with WebGL for the drape viewer's views: one shader with a
// colour for each corner and a depth buffer, each triangle's corners on
// their own (fitScene.ts). The 3D view and the flat map each have one, on
// their own canvas.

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

// The views' background, as #view's
const BACKGROUND_RED = 251 / 255;
const BACKGROUND_GREEN = 250 / 255;
const BACKGROUND_BLUE = 247 / 255;
const POSITION_SIZE = 3;
const COLOUR_SIZE = 4;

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

export class MeshPainter {
  readonly canvas: HTMLCanvasElement;
  private readonly gl: WebGLRenderingContext;
  private readonly program: WebGLProgram;
  private readonly positions: WebGLBuffer;
  private readonly normals: WebGLBuffer;
  private readonly colours: WebGLBuffer;
  private frame = 0;
  private readonly paint: () => void;

  private constructor(canvas: HTMLCanvasElement, gl: WebGLRenderingContext, paint: () => void) {
    this.canvas = canvas;
    this.gl = gl;
    this.paint = paint;
    this.program = linked(gl);
    this.positions = gl.createBuffer();
    this.normals = gl.createBuffer();
    this.colours = gl.createBuffer();
    gl.enable(gl.DEPTH_TEST);
    new ResizeObserver(() => {
      this.redraw();
    }).observe(canvas);
  }

  // A painter for Canvas, which calls Paint to draw; undefined when the
  // browser cannot draw in WebGL
  static create(canvas: HTMLCanvasElement, paint: () => void): MeshPainter | undefined {
    const gl = canvas.getContext('webgl', { antialias: true });
    if (gl === null) {
      return undefined;
    }
    return new MeshPainter(canvas, gl, paint);
  }

  // x, y, z and the normal of each corner
  setMesh(positions: Float32Array, normals: Float32Array): void {
    const gl = this.gl;
    gl.bindBuffer(gl.ARRAY_BUFFER, this.positions);
    gl.bufferData(gl.ARRAY_BUFFER, positions, gl.STATIC_DRAW);
    gl.bindBuffer(gl.ARRAY_BUFFER, this.normals);
    gl.bufferData(gl.ARRAY_BUFFER, normals, gl.STATIC_DRAW);
    this.redraw();
  }

  // Red, green, blue and alpha bytes for each corner
  setColours(colours: Uint8Array): void {
    const gl = this.gl;
    gl.bindBuffer(gl.ARRAY_BUFFER, this.colours);
    gl.bufferData(gl.ARRAY_BUFFER, colours, gl.STATIC_DRAW);
    this.redraw();
  }

  // Paints at the next frame, once however often it is asked
  redraw(): void {
    if (this.frame === 0) {
      this.frame = requestAnimationFrame(() => {
        this.frame = 0;
        this.paint();
      });
    }
  }

  // Clears the canvas, sized to the screen's own pixels
  clear(): void {
    const gl = this.gl;
    const canvas = this.canvas;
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
  }

  // Draws Count corners from First, Matrix taking them to clip space and the
  // light coming from Toward
  draw(matrix: Float32Array, toward: [number, number, number], first: number, count: number): void {
    const gl = this.gl;
    gl.useProgram(this.program);
    gl.uniformMatrix4fv(gl.getUniformLocation(this.program, 'matrix'), false, matrix);
    gl.uniform3f(gl.getUniformLocation(this.program, 'toward'), ...toward);
    this.attribute('position', this.positions, POSITION_SIZE, gl.FLOAT, false);
    this.attribute('normal', this.normals, POSITION_SIZE, gl.FLOAT, false);
    this.attribute('colour', this.colours, COLOUR_SIZE, gl.UNSIGNED_BYTE, true);
    gl.drawArrays(gl.TRIANGLES, first, count);
    // For the page's tests: how many corners were drawn
    this.canvas.dataset.corners = String(count);
  }

  private attribute(name: string, buffer: WebGLBuffer, size: number, type: number, normalized: boolean): void {
    const gl = this.gl;
    const location = gl.getAttribLocation(this.program, name);
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.enableVertexAttribArray(location);
    gl.vertexAttribPointer(location, size, type, normalized, 0, 0);
  }
}
