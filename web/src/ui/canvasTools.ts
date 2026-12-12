// The canvas's drawing tools, one object each, as Sloper.UI.CanvasTools: what
// a click or a move does and what the tool snaps to. The canvas keeps pan,
// zoom and the select tool's drags and boxes, and hands the rest to the tool
// in use. What a click makes is the engine's (Sloper.Editor.ToolEdits,
// through editor_tool_snap and editor_tool_click), so a click does the same
// as on the desktop; the tools here keep the first click of a two-click tool
// and show where the next would snap.
import type { PatternDocument } from '../document/patternDocument.ts';
import { EngineError } from '../engine/engine.ts';
import {
  booleanField,
  idField,
  idsField,
  isRecord,
  numberField,
  numbersField,
  recordsField,
  stringField,
  type JsonRecord,
} from '../engine/replies.ts';
import { linesField } from '../editor/scene.ts';
import type { Vec2, ViewTransform } from '../editor/view.ts';
import { LatestOnly } from './latestOnly.ts';
import { SNAP_RING_HOLD_MS, snapRingHandleAt, snapRingLeft } from '../editor/snapRing.ts';
import type { SnapKind, SnapMarker, SnapPreview, SnapRing } from './patternPainter.ts';

// Screen pixels around the pointer that a tool snaps to or picks from, as SNAP_RADIUS
export const SNAP_RADIUS = 8;

export const SNAP_KINDS: readonly SnapKind[] = [
  'free',
  'point',
  'crossing',
  'edge',
  'horizontal',
  'vertical',
  'offset',
];

// What a tool needs of the canvas
export interface CanvasToolHost {
  readonly document: Pick<PatternDocument, 'read' | 'call'>;
  readonly view: ViewTransform;
  // The role of the edges the drawing tools make
  readonly drawRole: string;
  select(ids: string[]): void;
  showSnap(snap: SnapMarker | undefined): void;
  // The Point tool's snap ring, or undefined to close it
  showSnapRing(ring: SnapRing | undefined): void;
  showMessage(text: string): void;
  // The objects the tool is working with, which are labelled
  showToolObjects(ids: string[]): void;
  // The sides of the seam being picked, a polyline per edge
  showSeamSides(sideA: number[][], sideB: number[][]): void;
  // The copies a transform being placed would make: a polyline per edge, and
  // the points as one flat list x, y
  showTransformGhost(lines: number[][], points: number[]): void;
  // The transform was made or given up: back to the select tool
  transformDone(): void;
  // The box being dragged, between two corners on the screen, or undefined
  showBox(box: [Vec2, Vec2] | undefined): void;
  // A step in or out, keeping what is at the place still
  zoomStep(at: Vec2, out: boolean): void;
  // Fills the window with the box between two corners on the screen
  zoomToBox(corner: Vec2, otherCorner: Vec2): void;
  // A note was added: its text is typed next
  noteAdded(id: string): void;
  // Where a point is, for the guide to the point a snap lines up with
  pointAt(id: string): Vec2 | undefined;
  // A failure that is no refusal of the engine's, which the page reports
  fail(error: unknown): void;
}

// The keys held as the pointer moves
export interface ToolKeys {
  shift: boolean;
  // Ctrl, or Cmd on macOS
  modifier: boolean;
}

// A place as the engine's tool methods take it
interface ToolPlace {
  x: number;
  y: number;
  radius: number;
}

// Screen pixels the pointer moves, button held, before the hold starts again
const HOLD_MOVE_PIXELS = 3;

// One of the snap ring's choices, as editor_snap_choices gives it
interface RingChoice {
  id: string;
  name: string;
  kind: SnapKind;
  at: Vec2;
  angle: number;
  description: string;
}

// The open snap ring: where it is on the screen and the place its choices
// are for; dropping when they are for a drop of the dragged point
interface OpenRing {
  centre: Vec2;
  place: ToolPlace;
  choices: RingChoice[];
  lit: number;
  dropping: boolean;
}

function distanceApart(first: Vec2, second: Vec2): number {
  return Math.max(Math.abs(first.x - second.x), Math.abs(first.y - second.y));
}

// An id as the engine takes it: a number when it is one
function idParam(id: string): number | string {
  return /^\d+$/.test(id) ? Number(id) : id;
}

// The tools whose press opens the snap ring when held still
const RING_TOOLS = new Set(['point', 'line', 'curve']);

// A choice's base as editor_tool_click takes it; none for a line's start
// that is not a point yet, which is the first choice
function baseParam(choice: RingChoice): { base?: number | string } {
  return choice.id === '' ? {} : { base: idParam(choice.id) };
}

export abstract class CanvasToolHandler {
  protected readonly host: CanvasToolHost;
  // The engine's name for the tool
  readonly name: string;

  constructor(host: CanvasToolHost, name: string) {
    this.host = host;
    this.name = name;
  }

  // Back to the tool's first step, as when it is chosen again
  reset(): void {}

  // The left button pressed at a screen place, shift when Shift was held; a
  // click or drag follows
  press(_at: Vec2, _shift = false): void {}

  // A left click at a screen place, when the button is let go; shift when
  // Shift was held, modifier when Ctrl was, or Cmd on macOS
  click(_at: Vec2, _shift: boolean, _modifier = false): void {}

  // The pointer moved over the canvas, no button held
  move(_at: Vec2, _keys?: ToolKeys): void {}

  // A press at pressAt moved far enough to be a drag: true when the tool takes
  // it, and then has dragMove and dragEnd instead of a click
  dragStart(_pressAt: Vec2): boolean {
    return false;
  }

  dragMove(_at: Vec2): void {}

  dragEnd(_at: Vec2): void {}

  // Escape or a right click: true when the tool had something to drop
  cancel(): boolean {
    return false;
  }

  // The pointer left the canvas
  leave(): void {}

  // A key besides Escape: true when the tool took it
  keyDown(_event: KeyboardEvent): boolean {
    return false;
  }

  // The pattern changed, as after undo, so what the tool holds may be gone
  sceneChanged(): void {}

  // The place a screen point is, with the snapping radius at this zoom
  protected place(at: Vec2): ToolPlace {
    const model = this.host.view.toModel(at);
    return { x: model.x, y: model.y, radius: this.host.view.pixelsToMM(SNAP_RADIUS) };
  }

  // Does the tool's click in the engine, selecting and saying what it answers
  protected async toolClick(params: object): Promise<Record<string, unknown>> {
    const answer = await this.host.document.call('editor_tool_click', { tool: this.name, ...params });
    if (answer.select !== null) {
      this.host.select(idsField(answer, 'select'));
    }
    const message = stringField(answer, 'message') ?? '';
    if (message !== '') {
      this.host.showMessage(message);
    }
    return answer;
  }

  // A refusal is told to the user; anything else is a failure
  protected report(error: unknown): void {
    if (error instanceof EngineError) {
      this.host.showMessage(error.message);
    } else {
      this.host.fail(error);
    }
  }
}

// What a two-click tool draws from its first click to where the second would go
const PREVIEWS: Record<string, SnapPreview> = {
  line: 'line',
  curve: 'line',
  circle: 'circle',
  rectangle: 'rectangle',
};

// Shows where a click would snap as the pointer moves, asking the engine for
// the newest place only. Point makes a point at each click; line, curve,
// circle and rectangle keep their first click as the start, and a line or
// curve carries on from the end of the last. Holding the button still with
// point, line or curve opens the snap ring (RING_TOOLS).
export class SnapTool extends CanvasToolHandler {
  private readonly snaps: LatestOnly<Vec2>;
  // The first click, with the point chosen in the snap ring, if one was
  private start: (ToolPlace & { base?: number | string }) | undefined;
  // Where the first click snapped, which the preview is drawn from
  private startAt: Vec2 | undefined;
  // The curve the last click made, which Shift+click carries on
  private lastCurve = '';
  private lastAt: Vec2 | undefined;
  // Where the Point tool's drag was pressed; a drag from a point places it
  // from another (editor_rebase_point)
  private dragFrom: ToolPlace | undefined;
  private readonly dragSnaps: LatestOnly<Vec2>;
  // Whether the drag is from a point, and where it is, once the engine says
  private dragFromAt: Vec2 | undefined;
  // The button is held, with Shift if pressed with it; where the pointer is,
  // and where the hold began, which a move of a few pixels starts again
  private held = false;
  private pressShift = false;
  private pointer: Vec2 | undefined;
  private holdAt: Vec2 | undefined;
  private holdTimer: ReturnType<typeof setTimeout> | undefined;
  // Counts the holds, so an answer for one already over is dropped
  private holdCount = 0;
  private ring: OpenRing | undefined;

  constructor(host: CanvasToolHost, name: string) {
    super(host, name);
    this.snaps = new LatestOnly(
      async (at) => this.updateSnap(at),
      (error) => {
        this.report(error);
      },
    );
    this.dragSnaps = new LatestOnly(
      async (at) => this.updateDragSnap(at),
      (error) => {
        this.report(error);
      },
    );
  }

  // Holding the button still opens the snap ring where it offers a choice
  override press(at: Vec2, shift = false): void {
    if (!RING_TOOLS.has(this.name)) {
      return;
    }
    this.closeRing();
    this.held = true;
    this.pressShift = shift;
    this.pointer = at;
    this.startHold(at);
  }

  // A line or curve's press moved is still a click, where it is let go
  override dragStart(pressAt: Vec2): boolean {
    if (!RING_TOOLS.has(this.name)) {
      return false;
    }
    if (this.name !== 'point') {
      return true;
    }
    this.snaps.clear();
    // A ring opened by the press stays: the pointer is going to a handle
    if (this.ring === undefined) {
      this.dragFrom = this.place(pressAt);
      this.dragFromAt = undefined;
    }
    return true;
  }

  // With the ring open the pointer picks a handle; dropping, moving well away
  // closes it and the drag goes on
  override dragMove(at: Vec2): void {
    this.lastAt = at;
    this.pointer = at;
    const ring = this.ring;
    if (ring !== undefined) {
      const offset = { x: at.x - ring.centre.x, y: at.y - ring.centre.y };
      if (!(ring.dropping && snapRingLeft(offset))) {
        const lit = snapRingHandleAt(
          ring.choices.map((choice) => choice.angle),
          offset,
        );
        if (lit !== ring.lit) {
          ring.lit = lit;
          this.showChoice();
        }
        return;
      }
      this.closeRing();
    }
    if (this.dragFrom !== undefined) {
      this.dragSnaps.push(at);
    } else if (this.name !== 'point') {
      this.snaps.push(at);
    }
    if (this.held && (this.holdAt === undefined || distanceApart(at, this.holdAt) >= HOLD_MOVE_PIXELS)) {
      this.startHold(at);
    }
  }

  override dragEnd(at: Vec2): void {
    const ring = this.ring;
    const shift = this.pressShift;
    this.endHold();
    if (ring !== undefined) {
      const from = this.dragFrom;
      this.dragSnaps.clear();
      this.dragFrom = undefined;
      this.chooseFromRing(ring, at, shift, from).catch((error: unknown) => {
        this.report(error);
      });
      return;
    }
    if (this.name !== 'point') {
      this.commit(at, shift).catch((error: unknown) => {
        this.report(error);
      });
      return;
    }
    this.finishDrag(at).catch((error: unknown) => {
      this.report(error);
    });
  }

  private startHold(at: Vec2): void {
    clearTimeout(this.holdTimer);
    this.holdAt = at;
    this.holdCount += 1;
    const count = this.holdCount;
    this.holdTimer = setTimeout(() => {
      this.holdTimer = undefined;
      this.holdElapsed(count).catch((error: unknown) => {
        this.report(error);
      });
    }, SNAP_RING_HOLD_MS);
  }

  // The button is let go, or the press dropped
  private endHold(): void {
    clearTimeout(this.holdTimer);
    this.holdTimer = undefined;
    this.holdAt = undefined;
    this.holdCount += 1;
    this.held = false;
  }

  // Opens the ring where the pointer rests, when it offers two or more
  // choices: a drop's while a point is dragged, a line's end once it has a
  // start, else a click's
  private async holdElapsed(count: number): Promise<void> {
    const at = this.pointer;
    if (!this.held || this.ring !== undefined || at === undefined) {
      return;
    }
    const place = this.place(at);
    const dropping = this.dragFrom !== undefined && this.dragFromAt !== undefined;
    const answer = await this.host.document.read(
      'editor_snap_choices',
      dropping
        ? { from: this.dragFrom, ...place }
        : this.start !== undefined && this.name !== 'point'
          ? { start: this.start, ...place }
          : place,
    );
    if (count !== this.holdCount || !this.held) {
      return;
    }
    const choices: RingChoice[] = [];
    if (Array.isArray(answer.choices)) {
      for (const item of answer.choices) {
        if (isRecord(item)) {
          choices.push({
            id: idField(item, 'id') ?? '',
            name: stringField(item, 'name') ?? '',
            kind: SNAP_KINDS.find((each) => each === stringField(item, 'kind')) ?? 'free',
            at: { x: numberField(item, 'x') ?? 0, y: numberField(item, 'y') ?? 0 },
            angle: numberField(item, 'angle') ?? 0,
            description: stringField(item, 'description') ?? '',
          });
        }
      }
    }
    if (choices.length < 2) {
      return;
    }
    // The previews asked for before are not wanted over the ring
    this.snaps.clear();
    this.dragSnaps.clear();
    this.ring = { centre: at, place, choices, lit: -1, dropping };
    this.showChoice();
  }

  // The ring and its choice: the one lit, else the first
  private showChoice(): void {
    const ring = this.ring;
    if (ring === undefined) {
      return;
    }
    const choice = ring.choices[ring.lit >= 0 ? ring.lit : 0];
    if (choice === undefined) {
      return;
    }
    this.host.showSnapRing({
      centre: ring.centre,
      names: ring.choices.map((each) => each.name),
      angles: ring.choices.map((each) => each.angle),
      lit: ring.lit,
    });
    const lined = choice.kind === 'horizontal' || choice.kind === 'vertical';
    this.host.showSnap({
      kind: choice.kind,
      at: choice.at,
      // A line's start lines up too, before it is a point
      guideFrom: lined ? (choice.id === '' ? this.startAt : this.host.pointAt(choice.id)) : undefined,
      preview: ring.dropping && this.dragFromAt !== undefined ? { kind: 'line', from: this.dragFromAt } : undefined,
    });
    this.host.showMessage(choice.description);
    this.host.showToolObjects(choice.id === '' ? [] : [choice.id]);
  }

  private closeRing(): void {
    if (this.ring === undefined) {
      return;
    }
    this.ring = undefined;
    this.host.showSnapRing(undefined);
  }

  // Let go with the ring open: the handle under the pointer, else the first.
  // Shift was held for the press; from is where a drop's drag started.
  private async chooseFromRing(ring: OpenRing, at: Vec2, shift: boolean, from?: ToolPlace): Promise<void> {
    this.closeRing();
    const choice = ring.choices[ring.lit >= 0 ? ring.lit : 0];
    if (choice === undefined) {
      return;
    }
    if (ring.dropping && from !== undefined) {
      const answer = await this.host.document.call('editor_rebase_point', {
        from,
        ...ring.place,
        ...baseParam(choice),
      });
      if (answer.select !== null) {
        this.host.select(idsField(answer, 'select'));
      }
      this.host.showSnap(undefined);
      this.host.showToolObjects([]);
      this.host.showMessage(stringField(answer, 'message') ?? '');
      return;
    }
    await this.commit(at, shift, { ...ring.place, ...baseParam(choice) });
  }

  // A drag from a point re-points it; one from anywhere else is the click it was before
  private async finishDrag(at: Vec2): Promise<void> {
    const from = this.dragFrom;
    this.dragSnaps.clear();
    await this.dragSnaps.idle();
    this.dragFrom = undefined;
    if (from === undefined) {
      return;
    }
    // Asked again, as the release may come before any preview's answer
    const drop = await this.host.document.read('editor_rebase_snap', { from, ...this.place(at) });
    if (!isRecord(drop.from)) {
      await this.commit(at, false);
      return;
    }
    const answer = await this.host.document.call('editor_rebase_point', { from, ...this.place(at) });
    if (answer.select !== null) {
      this.host.select(idsField(answer, 'select'));
    }
    // What it did stays up until the pointer moves
    this.host.showSnap(undefined);
    this.host.showToolObjects([]);
    this.host.showMessage(stringField(answer, 'message') ?? '');
  }

  private async updateDragSnap(at: Vec2): Promise<void> {
    if (this.dragFrom === undefined) {
      return;
    }
    const answer = await this.host.document.read('editor_rebase_snap', { from: this.dragFrom, ...this.place(at) });
    const from = answer.from;
    if (!isRecord(from) || this.ring !== undefined) {
      return;
    }
    this.dragFromAt = { x: numberField(from, 'x') ?? 0, y: numberField(from, 'y') ?? 0 };
    this.host.showSnap({
      kind: SNAP_KINDS.find((each) => each === stringField(answer, 'kind')) ?? 'free',
      at: { x: numberField(answer, 'x') ?? 0, y: numberField(answer, 'y') ?? 0 },
      preview: { kind: 'line', from: { x: numberField(from, 'x') ?? 0, y: numberField(from, 'y') ?? 0 } },
    });
    this.host.showMessage(stringField(answer, 'description') ?? '');
    const dragged = idField(from, 'id');
    this.host.showToolObjects([...(dragged === undefined ? [] : [dragged]), ...idsField(answer, 'objects')]);
  }

  override move(at: Vec2): void {
    this.lastAt = at;
    this.snaps.push(at);
  }

  override leave(): void {
    // A ring keeps the pointer, as on the desktop
    if (this.ring !== undefined) {
      return;
    }
    this.snaps.clear();
    this.lastAt = undefined;
    this.host.showSnap(undefined);
    this.host.showToolObjects([]);
  }

  override reset(): void {
    this.endHold();
    this.closeRing();
    this.dropStart();
    this.leave();
  }

  // Escape with the ring open, or while a drag is held, makes and changes nothing
  override cancel(): boolean {
    const hadRing = this.ring !== undefined;
    const wasHeld = this.held;
    this.endHold();
    this.closeRing();
    if (hadRing) {
      this.dragFrom = undefined;
      this.dragSnaps.clear();
      this.host.showSnap(undefined);
      this.host.showToolObjects([]);
      this.host.showMessage('');
      return true;
    }
    if (this.dragFrom !== undefined) {
      this.dragFrom = undefined;
      this.dragSnaps.clear();
      this.host.showSnap(undefined);
      this.host.showMessage('');
      return true;
    }
    // A line or curve's press held makes nothing, and the line goes on
    if (wasHeld && this.name !== 'point') {
      this.host.showMessage('');
      return true;
    }
    if (this.start === undefined) {
      return false;
    }
    this.dropStart();
    if (this.lastAt !== undefined) {
      this.snaps.push(this.lastAt);
    }
    return true;
  }

  override click(at: Vec2, shift: boolean): void {
    const ring = this.ring;
    this.endHold();
    if (ring !== undefined) {
      this.chooseFromRing(ring, at, shift).catch((error: unknown) => {
        this.report(error);
      });
      return;
    }
    this.commit(at, shift).catch((error: unknown) => {
      this.report(error);
    });
  }

  private dropStart(): void {
    this.start = undefined;
    this.startAt = undefined;
    this.lastCurve = '';
  }

  // Chosen is the place and base of the snap ring's choice, if one was made
  private async commit(at: Vec2, shift: boolean, chosen?: ToolPlace & { base?: number | string }): Promise<void> {
    // The snap shown is the one clicked: wait for it to catch up
    this.snaps.clear();
    await this.snaps.idle();
    const here = chosen ?? this.place(at);
    const params: Record<string, unknown> = { ...here, role: this.host.drawRole };
    if (this.start !== undefined) {
      params.start = this.start;
    }
    if (shift && this.name === 'curve' && this.lastCurve !== '') {
      params.extend = /^\d+$/.test(this.lastCurve) ? Number(this.lastCurve) : this.lastCurve;
    }
    const answer = await this.toolClick(params);
    const made = idsField(answer, 'select')[0];
    if (
      (this.name === 'text' || this.name === 'callout') &&
      booleanField(answer, 'done') === true &&
      made !== undefined
    ) {
      this.dropStart();
      this.host.noteAdded(made);
      return;
    }
    if (booleanField(answer, 'started') === true) {
      // The message asking for the second click stays until the pointer moves
      this.start = here;
      this.startAt = undefined;
      return;
    } else if (this.name in PREVIEWS && booleanField(answer, 'done') === true) {
      const end = answer.end;
      if (isRecord(end)) {
        // A line or curve carries on from where it ended, which is now a point
        const endAt = { x: numberField(end, 'x') ?? 0, y: numberField(end, 'y') ?? 0 };
        this.start = { ...endAt, radius: this.host.view.pixelsToMM(SNAP_RADIUS) };
        this.startAt = endAt;
        this.lastCurve = idField(answer, 'curve') ?? '';
      } else {
        this.dropStart();
      }
    } else if (stringField(answer, 'message') !== '') {
      // Refused: start again
      this.dropStart();
    }
    this.snaps.push(at);
  }

  private async updateSnap(at: Vec2): Promise<void> {
    const params: Record<string, unknown> = { tool: this.name, ...this.place(at) };
    if (this.start !== undefined) {
      params.start = this.start;
    }
    const answer = await this.host.document.read('editor_tool_snap', params);
    const kind = SNAP_KINDS.find((each) => each === stringField(answer, 'kind')) ?? 'free';
    const start = answer.start;
    if (this.start !== undefined && isRecord(start)) {
      this.startAt = { x: numberField(start, 'x') ?? 0, y: numberField(start, 'y') ?? 0 };
    }
    const lined = kind === 'horizontal' || kind === 'vertical' ? idsField(answer, 'objects')[0] : undefined;
    const preview = PREVIEWS[this.name];
    this.host.showSnap({
      kind,
      at: { x: numberField(answer, 'x') ?? 0, y: numberField(answer, 'y') ?? 0 },
      // A line's start lines up too, before it is a point
      guideFrom:
        lined !== undefined
          ? this.host.pointAt(lined)
          : (kind === 'horizontal' || kind === 'vertical') && this.startAt !== undefined
            ? this.startAt
            : undefined,
      preview: this.startAt !== undefined && preview !== undefined ? { kind: preview, from: this.startAt } : undefined,
    });
    this.host.showMessage(stringField(answer, 'description') ?? '');
    this.host.showToolObjects([...idsField(answer, 'startObjects'), ...idsField(answer, 'objects')]);
  }
}

// Zooms to a box dragged, in a step on a click and out on a Shift+click, as TZoomTool
export class ZoomTool extends CanvasToolHandler {
  private corner: Vec2 | undefined;

  override click(at: Vec2, shift: boolean): void {
    this.host.zoomStep(at, shift);
  }

  override dragStart(pressAt: Vec2): boolean {
    this.corner = pressAt;
    return true;
  }

  override dragMove(at: Vec2): void {
    if (this.corner !== undefined) {
      this.host.showBox([this.corner, at]);
    }
  }

  override dragEnd(at: Vec2): void {
    const corner = this.corner;
    if (this.cancel() && corner !== undefined) {
      this.host.zoomToBox(corner, at);
    }
  }

  override cancel(): boolean {
    if (this.corner === undefined) {
      return false;
    }
    this.corner = undefined;
    this.host.showBox(undefined);
    return true;
  }

  override reset(): void {
    this.cancel();
  }
}

// A click does the tool's job where it is: piece makes a piece of the outline
// round it, notch adds or removes a notch there
export class ClickTool extends CanvasToolHandler {
  override click(at: Vec2): void {
    this.toolClick(this.place(at)).catch((error: unknown) => {
      this.report(error);
    });
  }
}

// Clicks pick the edges of side A; Tab moves to side B (Shift+Tab back),
// Enter makes the seam, Escape drops what was picked
export class SeamTool extends CanvasToolHandler {
  private sideA: JsonRecord[] = [];
  private sideB: JsonRecord[] = [];
  private onB = false;
  // Each step waits for the one before, so Enter makes the seam with every
  // edge clicked before it, however fast
  private steps: Promise<void> | undefined;
  private generation = 0;

  private queue(step: (generation: number) => Promise<void>): void {
    const generation = this.generation;
    const pending = (this.steps ?? Promise.resolve())
      .then(() => (generation === this.generation ? step(generation) : undefined))
      .catch((error: unknown) => {
        if (generation === this.generation) {
          this.report(error);
        }
      })
      .finally(() => {
        if (this.steps === pending) {
          this.steps = undefined;
        }
      });
    this.steps = pending;
  }

  override reset(): void {
    this.generation++;
    this.steps = undefined;
    this.sideA = [];
    this.sideB = [];
    this.onB = false;
    this.host.showSeamSides([], []);
  }

  override cancel(): boolean {
    const picking = this.steps !== undefined || this.sideA.length > 0 || this.sideB.length > 0 || this.onB;
    if (picking) {
      this.reset();
    }
    return picking;
  }

  override click(at: Vec2): void {
    const place = this.place(at);
    this.queue(async (generation) => this.pick(place, generation));
  }

  override keyDown(event: KeyboardEvent): boolean {
    if (event.key === 'Tab') {
      const onB = !event.shiftKey;
      this.queue(async (generation) => {
        this.onB = onB;
        await this.pick({}, generation);
      });
      return true;
    }
    if (event.key === 'Enter') {
      this.queue(async (generation) => this.make(generation));
      return true;
    }
    return false;
  }

  // Undo may have taken away a piece or edge picked
  override sceneChanged(): void {
    if (this.sideA.length > 0 || this.sideB.length > 0) {
      this.queue(async (generation) => this.pick({}, generation));
    }
  }

  // Without a place, only the sides as they are, and the progress
  private async pick(place: object, generation: number): Promise<void> {
    const answer = await this.host.document.read('editor_seam_pick', {
      ...place,
      sideA: this.sideA,
      sideB: this.sideB,
      onB: this.onB,
    });
    if (generation !== this.generation) {
      return;
    }
    this.sideA = recordsField(answer, 'sideA');
    this.sideB = recordsField(answer, 'sideB');
    const lines = isRecord(answer.lines) ? answer.lines : {};
    this.host.showSeamSides(linesField(lines, 'sideA'), linesField(lines, 'sideB'));
    this.host.showMessage(stringField(answer, 'message') ?? '');
  }

  private async make(generation: number): Promise<void> {
    const answer = await this.host.document.call('editor_seam_make', { sideA: this.sideA, sideB: this.sideB });
    if (generation !== this.generation) {
      return;
    }
    if (booleanField(answer, 'done') === true) {
      this.reset();
    }
    if (answer.select !== null) {
      this.host.select(idsField(answer, 'select'));
    }
    this.host.showMessage(stringField(answer, 'message') ?? '');
  }
}

// A pointer place for the transform methods, with the keys held
interface TransformAt {
  at: Vec2;
  keys: ToolKeys;
}

// Rotate, Mirror or Move Copy being placed (#49), as the desktop's canvas
// does with Sloper.Editor.TransformPlace: a ghost of the copies follows the
// pointer (editor_transform_aim) and clicks pick the pivot, base or axis and
// then make the copies (editor_transform_click). The gesture so far is kept
// here and passed back on each call.
export class TransformTool extends CanvasToolHandler {
  private kind = '';
  private sources: (number | string)[] = [];
  private point: unknown = null;
  private base: unknown = null;
  private readonly aims: LatestOnly<TransformAt>;
  private clicking = false;
  private generation = 0;
  // Where the pointer last was, to aim again when the pattern changes
  private lastAim: TransformAt | undefined;

  constructor(host: CanvasToolHost, name: string) {
    super(host, name);
    this.aims = new LatestOnly(
      async (aim) => this.aim(aim),
      (error) => {
        this.report(error);
      },
    );
  }

  // Starts placing a transform of the sources, saying what to click first
  begin(kind: string, sources: (number | string)[], message: string): void {
    this.reset();
    this.kind = kind;
    this.sources = sources;
    this.host.showMessage(message);
  }

  override reset(): void {
    this.generation++;
    this.kind = '';
    this.sources = [];
    this.point = null;
    this.base = null;
    this.clicking = false;
    this.lastAim = undefined;
    this.host.showTransformGhost([], []);
    this.host.showSnap(undefined);
    this.host.showToolObjects([]);
  }

  override cancel(): boolean {
    const placing = this.kind !== '';
    this.reset();
    this.host.showMessage('');
    this.host.transformDone();
    return placing;
  }

  override leave(): void {
    this.host.showTransformGhost([], []);
    this.host.showSnap(undefined);
  }

  // A move while a click is answered is kept, to aim there once it is
  override move(at: Vec2, keys?: ToolKeys): void {
    if (this.kind !== '') {
      this.lastAim = { at, keys: keys ?? { shift: false, modifier: false } };
      if (!this.clicking) {
        this.aims.push(this.lastAim);
      }
    }
  }

  override click(at: Vec2, shift: boolean, modifier = false): void {
    if (this.kind === '' || this.clicking) {
      return;
    }
    this.clicking = true;
    this.lastAim = { at, keys: { shift, modifier } };
    const generation = this.generation;
    this.clickAt(at, generation, { shift, modifier }).catch((error: unknown) => {
      this.clicking = false;
      this.report(error);
    });
  }

  // The ghost follows a change of the sources, as after undo
  override sceneChanged(): void {
    if (this.kind !== '' && this.lastAim !== undefined) {
      this.aims.push(this.lastAim);
    }
  }

  private params(at: Vec2, keys: ToolKeys): object {
    return {
      ...this.place(at),
      kind: this.kind,
      sources: this.sources,
      point: this.point,
      base: this.base,
      noSnap: keys.modifier,
      coarse: keys.shift,
    };
  }

  private async aim(aim: TransformAt): Promise<void> {
    const generation = this.generation;
    if (this.kind === '') {
      return;
    }
    const answer = await this.host.document.read('editor_transform_aim', this.params(aim.at, aim.keys));
    if (generation !== this.generation || this.clicking) {
      return;
    }
    this.host.showTransformGhost(linesField(answer, 'lines'), numbersField(answer, 'points') ?? []);
    const mark = isRecord(answer.mark) ? answer.mark : undefined;
    this.host.showSnap(
      mark === undefined
        ? undefined
        : { kind: 'point', at: { x: numberField(mark, 'x') ?? 0, y: numberField(mark, 'y') ?? 0 } },
    );
    this.host.showToolObjects(idsField(answer, 'objects'));
    this.host.showMessage(stringField(answer, 'message') ?? '');
  }

  private async clickAt(at: Vec2, generation: number, keys: ToolKeys): Promise<void> {
    const answer = await this.host.document.call('editor_transform_click', this.params(at, keys));
    if (generation !== this.generation) {
      return;
    }
    this.clicking = false;
    const result = stringField(answer, 'result');
    if (result === 'made') {
      this.reset();
      this.host.transformDone();
      if (answer.select !== null) {
        this.host.select(idsField(answer, 'select'));
      }
      this.host.showMessage(stringField(answer, 'message') ?? '');
      return;
    }
    this.point = answer.point ?? null;
    this.base = answer.base ?? null;
    this.host.showMessage(stringField(answer, 'message') ?? '');
    if (result === 'picked') {
      this.aims.push(this.lastAim ?? { at, keys });
    }
  }
}
