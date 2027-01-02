// The drawing canvas, as Sloper.UI.Canvas: shows the scene the engine gives,
// keeps the view (zoom and pan), the selection and the gestures: clicking to
// select, dragging a point, a note, the selection, a selected curve's handle or a callout's
// tip as one undo step, boxing a selection, panning with
// the middle button and zooming with the wheel. Other tools get the clicks and
// moves (Sloper.UI.CanvasTools). Every engine call is asynchronous; moves go
// through LatestOnly, so only the newest counts.
import type { DocumentChange, PatternDocument } from '../document/patternDocument.ts';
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
import {
  EMPTY_SCENE,
  parseHandle,
  parseHandles,
  parseNote,
  parseScene,
  sceneBounds,
  linesField,
  type CurveHandle,
  type HandleRef,
  type Scene,
  type SceneNote,
  type Tables,
} from '../editor/scene.ts';
import {
  endGrips,
  GRIP_GAP,
  GRIP_HIT_RADIUS,
  gripAt,
  parseEnds,
  parsePoints,
  type EdgeEnd,
  type EndGrip,
  type EndRef,
} from '../editor/endGrips.ts';
import { parseAllSizes, type SizeOutlines } from '../editor/allSizes.ts';
import type { MeasureUnit } from '../editor/rulerTicks.ts';
import { trueScale, ViewTransform, ZOOM_STEP, type Rect2, type Vec2 } from '../editor/view.ts';
import {
  ClickTool,
  SNAP_KINDS,
  SNAP_RADIUS,
  SeamTool,
  SnapTool,
  TransformTool,
  ZoomTool,
  type CanvasToolHandler,
  type CanvasToolHost,
} from './canvasTools.ts';
import { closeContextMenu, parseContextMenu, type ContextMenuModel } from './contextMenu.ts';
import { askDelete } from './deleteDialog.ts';
import { chooseSeams } from './seamsDialog.ts';
import { chooseConversion } from './convertDialog.ts';
import { LatestOnly } from './latestOnly.ts';
import { NoteEditor } from './noteEditor.ts';
import {
  PatternPainter,
  type CopyLink,
  type DependencyArrow,
  type DraggedTip,
  type FieldGuide,
  type SnapMarker,
  type SnapRing,
  type SuggestPreview,
} from './patternPainter.ts';
import { isMac } from './shortcuts.ts';
import type { Preferences } from '../editor/preferences.ts';

// A press that moves further than this, in pixels, is a drag, not a click
const DRAG_THRESHOLD = 4;
// Curves are flattened to within this many pixels
const FLATTEN_PIXELS = 0.25;
// How near a note's text a click must be, in pixels, as NOTE_HIT_PIXELS
const NOTE_HIT_PIXELS = 2;
// Points to mm, for a note's size
const POINTS_TO_MM = 25.4 / 72;
// Pixels left round the pattern when it is fitted
const FIT_MARGIN = 24;
// Around the whole drawing as a tour step begins: room for the labels
// beside its outer lines too
const DRAWING_MARGIN = 80;
// A zoom changed by less than this share of itself flattens nothing again
const ZOOM_UNCHANGED = 0.01;
// After the wheel stops this long, in ms, curves are flattened again for the new zoom
const ZOOM_SETTLE_MS = 150;
// How long after the last change the other sizes are asked for, in ms, as
// ALL_SIZES_PAUSE in Sloper.UI.Canvas: each asking takes the engine a while
const ALL_SIZES_PAUSE_MS = 200;
const MIDDLE_BUTTON = 1;
const LEFT_BUTTON = 0;
const RIGHT_BUTTON = 2;

// The tools that snap, and those that act where they are clicked
const SNAP_TOOLS = ['point', 'line', 'curve', 'circle', 'rectangle', 'text', 'callout'];
const CLICK_TOOLS = ['piece', 'notch'];

// As TLabelMode: the selection and what it works with, every object, or none
export type LabelMode = 'contextual' | 'all' | 'none';
export const LABEL_MODES: readonly LabelMode[] = ['contextual', 'all', 'none'];

export const SELECT_TOOL = 'select';
// Placing Rotate, Mirror or Move Copy; no button of its own
const TRANSFORM_TOOL = 'transform';
export const ZOOM_TOOL = 'zoom';

// idle; pressed: the left button is down, not yet moved; starting: a drag or
// box waits for the engine to say what was pressed; dragging; boxing;
// panning; cancelling while the engine rolls back; refused until the button goes up
type CanvasMode =
  'idle' | 'pressed' | 'starting' | 'dragging' | 'boxing' | 'panning' | 'cancelling' | 'refused' | 'toolDragging';

// The command that only finds: what it selects is brought into view
export const GO_TO_SOURCE = 'goToSource';
const NO_PROBLEMS: ReadonlySet<string> = new Set();

export interface CanvasEvents {
  // What the status bar shows: a hint, a snap's description, a reason
  message(text: string): void;
  selectionChanged(ids: readonly string[]): void;
  // What the pattern's view shows, after each scene
  viewShown(scene: Scene): void;
  // The pieces that fail at another size, as editor_problems gives problems;
  // none once All Sizes is off
  sizeProblems(problems: readonly JsonRecord[]): void;
  failed(error: unknown): void;
  // After each frame: the view drawn and the pattern's unit, for the rulers
  painted(view: ViewTransform, unit: MeasureUnit): void;
  // The pointer over the canvas, in model mm, or undefined once it leaves
  pointerAt(model: Vec2 | undefined): void;
  // Whether Paste has something to paste, for the right-click menu
  canPaste(): boolean;
  // A right-click with the select tool, its menu's selection already made:
  // where in the page to show the menu
  contextMenu(menu: ContextMenuModel, clientX: number, clientY: number): void;
}

// An object as the API takes it: by ID, or by name for a repeat's point not yet given one
export function targetParams(item: { id: string; name: string }): { id: number } | { name: string } {
  return /^\d+$/.test(item.id) ? { id: Number(item.id) } : { name: item.name };
}

// IDs as the API takes them; a repeat's point not yet given one is left out
function numericIds(list: Iterable<string>): number[] {
  return [...list].filter((id) => /^\d+$/.test(id)).map(Number);
}

// What lies under a place: the objects in the order a click picks them, and
// a selected callout's tip or curve's handle, which lie over them all
interface Hits {
  ids: string[];
  tip: string | undefined;
  handle: HandleRef | undefined;
  // What a click there selects, and which it is of several
  clicked: string | undefined;
  message: string;
}

const NO_HITS: Hits = { ids: [], tip: undefined, handle: undefined, clicked: undefined, message: '' };

// As TClickKind: the first click in its place, again in the last one's, or
// one to go through everything there
type ClickKind = 'first' | 'again' | 'all';

function distance(from: Vec2, to: Vec2): number {
  return Math.hypot(to.x - from.x, to.y - from.y);
}

// The path a drag by one field keeps to, as editor_drag_begin and _to give it
function parseGuide(answer: JsonRecord): FieldGuide | undefined {
  const guide = answer.guide;
  if (!isRecord(guide)) {
    return undefined;
  }
  const number = (name: string): number => numberField(guide, name) ?? 0;
  if (stringField(guide, 'kind') === 'circle') {
    return { kind: 'circle', centre: { x: number('cx'), y: number('cy') }, radius: number('radius') };
  }
  return { kind: 'line', from: { x: number('x1'), y: number('y1') }, to: { x: number('x2'), y: number('y2') } };
}

function sameHandle(one: HandleRef | undefined, other: HandleRef | undefined): boolean {
  return one?.edge === other?.edge && one?.field === other?.field;
}

export class PatternCanvas implements CanvasToolHost {
  readonly document: PatternDocument;
  readonly view = new ViewTransform();
  // The canvas's top left corner on the page when last sized
  private corner: { x: number; y: number } | undefined;
  // The role of the edges the drawing tools make, as the role box chooses
  drawRole = 'outline';
  private readonly element: HTMLCanvasElement;
  private readonly painter: PatternPainter;
  private readonly tables: Tables;
  private readonly events: CanvasEvents;
  private readonly tools = new Map<string, CanvasToolHandler>();
  private readonly resizer: ResizeObserver;
  private readonly scenes: LatestOnly<number>;
  private readonly hovers: LatestOnly<Vec2>;
  private readonly drags: LatestOnly<Vec2>;
  private readonly labelQueue: LatestOnly<number>;
  private readonly handleQueue: LatestOnly<number>;
  // The selected curves' handles, and the one under the cursor
  private handles: CurveHandle[] = [];
  private hoverHandle: HandleRef | undefined;
  private labelIds: string[] = [];
  private labelsRevision = 0;
  private dependencyArrows: DependencyArrow[] = [];
  private copyLinks: CopyLink[] = [];
  private sourceIds: ReadonlySet<string> = new Set();
  private showDependents = false;
  // The pattern at its other sizes, asked for again once its changes pause
  private showAllSizes = false;
  private allSizes: readonly SizeOutlines[] = [];
  private allSizesTimer: ReturnType<typeof setTimeout> | undefined;
  private readonly allSizesQueue: LatestOnly<number>;
  private showPieceFills = true;
  private showProblemHalos = true;
  private labelMode: LabelMode = 'contextual';
  // Every label shows while the show-labels key is held
  private labelsHeld = false;
  // What the tool in use is working with, which is labelled too
  private toolIds: string[] = [];
  // The objects the formula suggestions in view read, labelled as the tool's are
  private suggestionIds: string[] = [];
  private seamA: number[][] = [];
  private seamB: number[][] = [];
  // The copies a transform being placed would make
  private transformLines: number[][] = [];
  private transformPoints: number[] = [];
  private readonly noteEditor: NoteEditor;
  private scene: Scene = EMPTY_SCENE;
  private selection = new Set<string>();
  private problemIds = new Set<string>();
  private hoverId = '';
  private snap: SnapMarker | undefined;
  private snapRing: SnapRing | undefined;
  private tool = SELECT_TOOL;
  private mode: CanvasMode = 'idle';
  private pointerId: number | undefined;
  private pressAt: Vec2 = { x: 0, y: 0 };
  private lastAt: Vec2 = { x: 0, y: 0 };
  private pressShift = false;
  // Pressed with the modifier that makes a drag add to formulas, as kcDragFormula
  private pressKeep = false;
  // What was selected alone before each of the last two presses: a
  // double-click's first, then its second
  private selectedBefore: [string, string] = ['', ''];
  // Where the last click was, so one in the same place goes on to the next edge there
  private lastClickAt: Vec2 | undefined;
  // The box a tool is dragging
  private toolBox: [Vec2, Vec2] | undefined;
  private pressHits: Promise<Hits> = Promise.resolve(NO_HITS);
  // The steps of the gesture under way, run in order
  private gesture: Promise<void> = Promise.resolve();
  private dragId = '';
  // A callout's tip is being dragged: it snaps, and changes nothing until dropped
  private dragTip = false;
  // A transform's copy is being dragged to change the transform (#287): a
  // ghost of the copies follows, and nothing changes until dropped
  private dragTransform = false;
  // The keys held at the last move: the modifier turns snapping off, Shift
  // turns in steps of 15 degrees
  private dragKeys = { shift: false, modifier: false };
  private draggedTip: DraggedTip | undefined;
  // The selected edge's ends that can go to another point; the one pressed,
  // the one being dragged, and the edge as it would be
  private ends: EdgeEnd[] = [];
  private pressGrip: EndGrip | undefined;
  private draggedEnd: EndRef | undefined;
  private reconnect: readonly Vec2[] = [];
  private dragOffset: Vec2 = { x: 0, y: 0 };
  // While a field's formula suggestions are open, dragging its point changes
  // only that field, along the guide drawn while it is dragged
  private lockId = '';
  private lockField = '';
  private fieldGuide: FieldGuide | undefined;
  // Where the suggestion being hovered would put things
  private suggestPreview: SuggestPreview | undefined;
  // A note drawn with the text being typed for it in the Properties tab
  private readonly notePreviews: LatestOnly<{ id: string; text: string } | undefined>;
  private previewNote: SceneNote | undefined;
  private previewNoteId: string | undefined;
  // The pattern shown, set from the document's when made, so the first edit
  // of the pattern the app starts with is not taken for another pattern
  private generation: number;
  // Fit each new scene to the window: from opening a pattern until the user
  // zooms, pans or edits, since its measurements may come after it and
  // bring the rest of it into view
  private autoFit = false;
  private frame = 0;
  private zoomTimer: ReturnType<typeof setTimeout> | undefined;
  private readonly listener = (_document: PatternDocument, changes: ReadonlySet<DocumentChange>): void => {
    this.documentChanged(changes);
  };

  constructor(
    element: HTMLCanvasElement,
    document: PatternDocument,
    tables: Tables,
    preferences: Preferences,
    events: CanvasEvents,
  ) {
    this.element = element;
    this.document = document;
    this.generation = document.state.generation;
    this.tables = tables;
    this.events = events;
    const context = element.getContext('2d');
    if (context === null) {
      throw new Error('the browser cannot draw on a canvas');
    }
    this.painter = new PatternPainter(context, preferences);
    for (const name of SNAP_TOOLS) {
      this.tools.set(name, new SnapTool(this, name));
    }
    for (const name of CLICK_TOOLS) {
      this.tools.set(name, new ClickTool(this, name));
    }
    this.tools.set(ZOOM_TOOL, new ZoomTool(this, ZOOM_TOOL));
    this.tools.set('seam', new SeamTool(this, 'seam'));
    this.tools.set(TRANSFORM_TOOL, new TransformTool(this, TRANSFORM_TOOL));
    this.noteEditor = new NoteEditor(element.parentElement ?? window.document.body, document, (text) => {
      this.events.message(text);
    });
    const fail = (error: unknown): void => {
      this.report(error);
    };
    this.scenes = new LatestOnly(async (tolerance) => this.loadScene(tolerance), fail);
    this.allSizesQueue = new LatestOnly(async () => this.loadAllSizes(), fail);
    this.hovers = new LatestOnly(async (at) => this.updateHover(at), fail);
    this.drags = new LatestOnly(async (at) => this.dragTo(at), fail);
    this.labelQueue = new LatestOnly(async () => this.loadLabels(), fail);
    this.handleQueue = new LatestOnly(async () => this.loadHandles(), fail);
    this.notePreviews = new LatestOnly(async (typed) => this.loadNotePreview(typed), fail);
    document.addListener(this.listener);
    this.resizer = new ResizeObserver(() => {
      this.resize();
    });
    this.resizer.observe(element);
    element.addEventListener('pointerdown', this.pointerDown);
    element.addEventListener('pointermove', this.pointerMove);
    element.addEventListener('pointerup', this.pointerUp);
    element.addEventListener('pointercancel', this.pointerInterrupted);
    element.addEventListener('lostpointercapture', this.pointerInterrupted);
    element.addEventListener('pointerleave', this.pointerLeave);
    element.addEventListener('wheel', this.wheel, { passive: false });
    element.addEventListener('dblclick', this.doubleClick);
    element.addEventListener('contextmenu', (event) => {
      event.preventDefault();
    });
  }

  // Stops listening to the document, so a closed canvas is not kept alive
  dispose(): void {
    this.document.removeListener(this.listener);
    clearTimeout(this.allSizesTimer);
    this.resizer.disconnect();
  }

  get selectedIds(): readonly string[] {
    return [...this.selection];
  }

  get toolName(): string {
    return this.tool;
  }

  setTool(name: string): void {
    if (name !== SELECT_TOOL && !this.tools.has(name)) {
      return;
    }
    this.tools.get(this.tool)?.reset();
    this.tool = name;
    this.tools.get(name)?.reset();
    this.hoverId = '';
    this.hoverHandle = undefined;
    this.showSnap(undefined);
    this.events.message(this.tables.tools.find((tool) => tool.name === name)?.hint ?? '');
  }

  // Which tools the canvas has so far
  hasTool(name: string): boolean {
    return name === SELECT_TOOL || this.tools.has(name);
  }

  // Shows everything, as the Fit command
  fitAll(): void {
    const bounds = sceneBounds(
      this.scene,
      this.allSizes.flatMap((sized) => sized.lines.map((line) => line.line)),
    );
    if (bounds === undefined) {
      return;
    }
    const scale = this.view.scale;
    this.view.fit(bounds, this.element.clientWidth, this.element.clientHeight, FIT_MARGIN);
    // Curves are flattened again only for another zoom: a fit after each
    // scene, while the pattern is first shown, would otherwise never stop
    if (Math.abs(this.view.scale - scale) > scale * ZOOM_UNCHANGED) {
      this.zoomed();
    } else {
      this.repaint();
    }
  }

  // View > Zoom In and Zoom Out, about the middle
  zoomIn(): void {
    this.zoomStep(this.middle(), false);
  }

  zoomOut(): void {
    this.zoomStep(this.middle(), true);
  }

  // View > True Size, by the browser's idea of the screen's size
  zoomTrueSize(): void {
    this.zoomBy(trueScale() / this.view.scale, this.middle());
  }

  private middle(): Vec2 {
    return { x: this.element.clientWidth / 2, y: this.element.clientHeight / 2 };
  }

  private zoomBy(factor: number, at: Vec2): void {
    this.autoFit = false;
    this.view.zoomAt(factor, at);
    this.zoomed();
  }

  // Brings the selection into view without zooming in, as when it is chosen in a list
  async revealSelection(): Promise<void> {
    const bounds = await this.selectionBounds();
    if (bounds !== undefined) {
      this.autoFit = false;
      this.view.reveal(bounds, this.element.clientWidth, this.element.clientHeight, FIT_MARGIN);
      this.repaint();
    }
  }

  // Fills the window with the selection, as double-clicking it in a list
  async zoomToSelection(): Promise<void> {
    const bounds = await this.selectionBounds();
    if (bounds !== undefined) {
      this.autoFit = false;
      this.view.fit(bounds, this.element.clientWidth, this.element.clientHeight, FIT_MARGIN);
      this.zoomed();
    }
  }

  private async selectionBounds(): Promise<Rect2 | undefined> {
    const answer = await this.document.read('editor_bounds', { ids: numericIds(this.selection) });
    const [minX, minY, maxX, maxY] = numbersField(answer, 'bounds') ?? [];
    if (minX === undefined || minY === undefined || maxX === undefined || maxY === undefined) {
      return undefined;
    }
    return { minX, minY, maxX, maxY };
  }

  // The Delete key, as Edit > Delete on the desktop: asks what to do when
  // something uses what is selected
  async deleteSelection(): Promise<void> {
    if (this.selection.size === 0 || this.mode !== 'idle') {
      return;
    }
    const selection = this.selectionParams();
    const inUse = await askDelete(this.document, selection);
    if (inUse !== undefined) {
      this.applyEdit(await this.document.call('editor_delete', { selection, inUse }));
    }
  }

  // The arrow keys, in mm: the selection as one shape, or the one field whose
  // formula suggestions are open
  async nudge(dx: number, dy: number): Promise<void> {
    if (this.selection.size === 0 || this.mode !== 'idle') {
      return;
    }
    const locked = this.lockId !== '' && this.selection.size === 1 && this.selection.has(this.lockId);
    this.applyEdit(
      await this.document.call('editor_nudge', {
        selection: this.selectionParams(),
        dx,
        dy,
        ...(locked ? { field: this.lockField } : {}),
      }),
    );
  }

  // Tools > Points > Change To on the desktop: the first selected point,
  // placed from the other selected objects in the order they were selected
  async convertPoint(type: string): Promise<void> {
    if (this.selection.size === 0 || this.mode !== 'idle') {
      return;
    }
    this.applyEdit(await this.document.call('editor_convert_point', { selection: this.selectionParams(), type }));
  }

  // The desktop's Tools and Edit commands on the selection, in the order it
  // was made
  async selectionCommand(command: string): Promise<void> {
    if (this.selection.size === 0 || this.mode !== 'idle') {
      return;
    }
    const answer = await this.document.call('editor_selection_command', {
      selection: this.selectionParams(),
      command,
      role: this.drawRole,
    });
    this.applyEdit(answer);
    if (command === GO_TO_SOURCE && booleanField(answer, 'done') === true) {
      await this.revealSelection();
    }
  }

  // Tools > Suggest Seams: the pairs listed in a box, and those ticked made
  // seams, as one undo step, and selected
  async suggestSeams(): Promise<void> {
    if (this.mode !== 'idle') {
      return;
    }
    const answer = await this.document.read('editor_seam_suggestions', {});
    const suggestions = recordsField(answer, 'suggestions');
    if (suggestions.length === 0) {
      this.events.message(stringField(answer, 'message') ?? '');
      return;
    }
    const chosen = await chooseSeams(this.tables.suggestSeams.caption.replace(/…$/, ''), suggestions);
    if (chosen !== undefined && chosen.length > 0) {
      this.applyEdit(await this.document.call('editor_add_seams', { seams: chosen }));
    }
  }

  // Tools > Convert Pattern Units: the unit and the open numbers' roles chosen
  // in a box, then the pattern converted, as one undo step
  async convertUnits(): Promise<void> {
    if (this.mode !== 'idle') {
      return;
    }
    const conversion = await chooseConversion(this.document);
    if (conversion !== undefined) {
      this.applyEdit(await this.document.call('editor_convert_units', { ...conversion }));
    }
  }

  // The View menu's commands on the selected pieces; not undo steps
  async pieceView(command: string): Promise<void> {
    if (this.mode !== 'idle') {
      return;
    }
    this.applyEdit(await this.document.call('editor_piece_view', { selection: this.selectionParams(), command }));
  }

  // Edit > Select Next or Previous, through what the Objects tab lists; true
  // when one was selected
  async stepSelection(listing: { filter: string; search: string }, backwards: boolean): Promise<boolean> {
    if (this.mode !== 'idle') {
      return false;
    }
    const answer = await this.document.read('editor_step', {
      ...listing,
      selection: this.selectionParams(),
      backwards,
    });
    this.applyEdit(answer);
    if (!Array.isArray(answer.select)) {
      return false;
    }
    await this.revealSelection();
    return true;
  }

  // Edit > Copy, or Cut, which deletes what was copied: the fragment to put
  // on the clipboard, empty when nothing could be copied
  async copySelection(cut: boolean): Promise<string> {
    if (this.mode !== 'idle') {
      return '';
    }
    const params = { selection: this.selectionParams() };
    const answer = cut
      ? await this.document.call('editor_cut', params)
      : await this.document.read('editor_copy', params);
    this.applyEdit(answer);
    return stringField(answer, 'text') ?? '';
  }

  // Edit > Paste: copies of a copied fragment's objects, selected
  async paste(text: string): Promise<void> {
    if (this.mode !== 'idle') {
      return;
    }
    this.applyEdit(await this.document.call('editor_paste', { text }));
  }

  // Like File > Import SVG Stamp on the desktop: anchor to a selection or centre in the view.
  async importStamp(svg: string, fileName: string): Promise<JsonRecord | undefined> {
    if (this.mode !== 'idle') {
      return undefined;
    }
    const centre = this.view.toModel({ x: this.element.clientWidth / 2, y: this.element.clientHeight / 2 });
    const answer = await this.document.call('editor_import_stamp', {
      svg,
      fileName,
      selection: this.selectionParams(),
      ...centre,
    });
    this.applyEdit(answer);
    return answer;
  }

  // The selection as the API takes it: IDs, and a repeat's point by name
  private selectionParams(): (number | string)[] {
    return [...this.selection].map((id) => {
      const point = this.scene.points.find((each) => each.id === id);
      const target = targetParams(point ?? { id, name: id });
      return 'id' in target ? target.id : target.name;
    });
  }

  // Shows what an edit to the selection says and selects what it chose
  private applyEdit(answer: JsonRecord): void {
    const message = stringField(answer, 'message') ?? '';
    if (message !== '') {
      this.events.message(message);
    }
    if (Array.isArray(answer.select)) {
      this.select(idsField(answer, 'select'));
    }
  }

  // The user is in the middle of a drag or a box, which a change would break
  get busy(): boolean {
    return this.mode !== 'idle';
  }

  // The part of the draft in view, in mm
  get region(): { minX: number; minY: number; maxX: number; maxY: number } {
    const first = this.view.toModel({ x: 0, y: 0 });
    const last = this.view.toModel({ x: this.element.clientWidth, y: this.element.clientHeight });
    return { minX: first.x, minY: first.y, maxX: last.x, maxY: last.y };
  }

  // Escape: drops a drag, then the tool's step, then the selection
  cancel(): void {
    if (this.mode === 'dragging' || this.mode === 'starting') {
      this.cancelDrag();
      return;
    }
    if (this.mode === 'toolDragging') {
      // Dropped; the release that follows does nothing
      this.tools.get(this.tool)?.cancel();
      this.mode = 'refused';
      return;
    }
    if (this.mode === 'pressed' && this.tool !== SELECT_TOOL && this.tools.get(this.tool)?.cancel() === true) {
      // Dropped, as the Point tool's ring; the release that follows does nothing
      this.mode = 'refused';
      return;
    }
    if (this.mode === 'cancelling' || this.tools.get(this.tool)?.cancel() === true) {
      return;
    }
    // Last, with nothing selected, it leaves an isolated piece
    if (this.selection.size === 0 && this.scene.isolated !== '' && this.mode === 'idle') {
      this.pieceView('isolate').catch((error: unknown) => {
        this.events.failed(error);
      });
      return;
    }
    this.select([]);
  }

  // CanvasToolHost

  select(ids: string[]): void {
    this.selection = new Set(ids);
    this.events.selectionChanged(ids);
    this.handleQueue.push(0);
    this.relabel();
    this.repaint();
  }

  showBox(box: [Vec2, Vec2] | undefined): void {
    this.toolBox = box;
    this.repaint();
  }

  zoomStep(at: Vec2, out: boolean): void {
    this.zoomBy(out ? 1 / ZOOM_STEP : ZOOM_STEP, at);
  }

  zoomToBox(corner: Vec2, otherCorner: Vec2): void {
    this.autoFit = false;
    this.view.zoomToBox(corner, otherCorner, this.element.clientWidth, this.element.clientHeight);
    this.zoomed();
  }

  showToolObjects(ids: string[]): void {
    if (ids.join(' ') !== this.toolIds.join(' ')) {
      this.toolIds = ids;
      this.relabel();
    }
  }

  showSuggestionObjects(ids: string[]): void {
    if (ids.join(' ') !== this.suggestionIds.join(' ')) {
      this.suggestionIds = ids;
      this.relabel();
    }
  }

  // An object pointed at outside the canvas, such as a piece in the Garment
  // tab, highlighted as if hovered here; '' takes it away
  showOutsideHover(id: string): void {
    if (id !== this.hoverId) {
      this.hoverId = id;
      this.relabel();
      this.repaint();
    }
  }

  showProblems(ids: readonly string[]): void {
    this.problemIds = new Set(ids);
    this.repaint();
  }

  showTransformGhost(lines: number[][], points: number[]): void {
    this.transformLines = lines;
    this.transformPoints = points;
    this.repaint();
  }

  transformDone(): void {
    if (this.tool === TRANSFORM_TOOL) {
      this.setTool(SELECT_TOOL);
    }
  }

  // Rotate, Mirror or Move Copy of the selection, placed by clicks with a
  // ghost of the copies following the pointer
  startTransform(kind: string): void {
    const info = this.tables.transforms.find((each) => each.name === kind);
    const tool = this.tools.get(TRANSFORM_TOOL);
    if (info === undefined || !(tool instanceof TransformTool) || this.selection.size === 0 || this.mode !== 'idle') {
      return;
    }
    const sources = this.selectionParams();
    this.setTool(TRANSFORM_TOOL);
    tool.begin(kind, sources, info.message);
  }

  showSeamSides(sideA: number[][], sideB: number[][]): void {
    this.seamA = sideA;
    this.seamB = sideB;
    this.repaint();
  }

  showSnap(snap: SnapMarker | undefined): void {
    this.snap = snap;
    this.repaint();
  }

  showSnapRing(ring: SnapRing | undefined): void {
    this.snapRing = ring;
    this.repaint();
  }

  showMessage(text: string): void {
    this.events.message(text);
  }

  // Opens the note's text to type, once the scene shows it
  noteAdded(id: string): void {
    this.editNote(id).catch((error: unknown) => {
      this.report(error);
    });
  }

  private async editNote(id: string): Promise<void> {
    await this.scenes.idle();
    const note = this.scene.notes.find((each) => each.id === id);
    if (note !== undefined) {
      const at = this.view.toScreen({ x: note.box.minX, y: note.box.minY });
      await this.noteEditor.open(id, at, note.size * POINTS_TO_MM * this.view.scale);
    }
  }

  // Whether a transform made the object
  private isCopy(id: string): boolean {
    return [...this.scene.edges, ...this.scene.points].some((item) => item.id === id && item.copyOf !== '');
  }

  // Double-clicking a note goes to its text, and a copy to its source
  private readonly doubleClick = (event: MouseEvent): void => {
    if (this.tool !== SELECT_TOOL) {
      return;
    }
    const at = this.screenAt(event);
    const before = this.selectedBefore[0];
    this.objectsAt(at)
      .then((hits) => {
        const id = hits.ids[0];
        if (id !== undefined && this.scene.notes.some((note) => note.id === id)) {
          this.select([id]);
          this.noteAdded(id);
        } else if (id !== undefined && this.isCopy(id)) {
          this.select([id]);
          return this.selectionCommand(GO_TO_SOURCE);
        } else if (id !== undefined && this.selection.size === 1 && this.selection.has(id) && before === id) {
          return this.edgeDoubleClick(id, this.view.toModel(at));
        }
        return undefined;
      })
      .catch((error: unknown) => {
        this.report(error);
      });
  };

  // A node on the curve double-clicked, or the line split there; nothing for
  // other edges
  private async edgeDoubleClick(id: string, at: Vec2): Promise<void> {
    if (this.mode === 'idle' && this.scene.edges.some((each) => each.id === id)) {
      this.applyEdit(await this.document.call('editor_edge_double_click', { id: Number(id), x: at.x, y: at.y }));
    }
  }

  // Brings a place in the pattern into view without zooming, as a guided
  // tour does for what it points at
  revealPlace(model: Vec2): void {
    const box = { minX: model.x, minY: model.y, maxX: model.x, maxY: model.y };
    this.autoFit = false;
    this.view.reveal(box, this.element.clientWidth, this.element.clientHeight, FIT_MARGIN);
    this.repaint();
  }

  // Once the scene shows the latest edits, the whole drawing and the place
  // given, in mm, if any, in view: zooms out if they do not fit, never in.
  // As a tour's step begins, so the drawing never runs off the canvas
  async showDrawing(at?: Vec2): Promise<void> {
    this.reloadScene();
    await this.scenes.idle();
    let bounds = sceneBounds(this.scene);
    if (at !== undefined) {
      bounds =
        bounds === undefined
          ? { minX: at.x, minY: at.y, maxX: at.x, maxY: at.y }
          : {
              minX: Math.min(bounds.minX, at.x),
              minY: Math.min(bounds.minY, at.y),
              maxX: Math.max(bounds.maxX, at.x),
              maxY: Math.max(bounds.maxY, at.y),
            };
    }
    if (bounds === undefined) {
      return;
    }
    this.autoFit = false;
    const scale = this.view.scale;
    this.view.show(bounds, this.element.clientWidth, this.element.clientHeight, DRAWING_MARGIN);
    if (Math.abs(this.view.scale - scale) > scale * ZOOM_UNCHANGED) {
      this.zoomed();
    } else {
      this.repaint();
    }
  }

  // Where a place in the pattern, in mm, is on the screen, in client pixels
  clientAt(model: Vec2): Vec2 {
    const box = this.element.getBoundingClientRect();
    const at = this.view.toScreen(model);
    return { x: box.left + at.x, y: box.top + at.y };
  }

  // The drawing on the screen, in client pixels, cut to the canvas, with the
  // canvas's own box; undefined when nothing is drawn
  drawingBox():
    | {
        drawn: { left: number; top: number; right: number; bottom: number };
        canvas: { left: number; top: number; right: number; bottom: number };
      }
    | undefined {
    const bounds = sceneBounds(this.scene);
    if (bounds === undefined) {
      return undefined;
    }
    const canvas = this.element.getBoundingClientRect();
    const first = this.clientAt({ x: bounds.minX, y: bounds.minY });
    const second = this.clientAt({ x: bounds.maxX, y: bounds.maxY });
    return {
      drawn: {
        left: Math.max(canvas.left, Math.min(first.x, second.x)),
        top: Math.max(canvas.top, Math.min(first.y, second.y)),
        right: Math.min(canvas.right, Math.max(first.x, second.x)),
        bottom: Math.min(canvas.bottom, Math.max(first.y, second.y)),
      },
      canvas: { left: canvas.left, top: canvas.top, right: canvas.right, bottom: canvas.bottom },
    };
  }

  // A point shown, by its name
  pointAt(id: string): Vec2 | undefined {
    return this.scene.points.find((point) => point.id === id);
  }

  fail(error: unknown): void {
    this.events.failed(error);
  }

  // The objects labelled now, as Export Draft SVG writes them
  get shownLabels(): readonly string[] {
    return this.labelIds;
  }

  get labels(): LabelMode {
    return this.labelMode;
  }

  set labels(mode: LabelMode) {
    this.labelMode = mode;
    this.relabel();
  }

  // The show-labels key held or let go
  holdLabels(held: boolean): void {
    if (held !== this.labelsHeld) {
      this.labelsHeld = held;
      this.relabel();
    }
  }

  // A key for the tool in use, such as Tab and Enter for the Seam tool; true when it took it
  toolKeyDown(event: KeyboardEvent): boolean {
    return this.tools.get(this.tool)?.keyDown(event) ?? false;
  }

  // Drawing

  // The pieces' colours, as View > Piece Fills
  get pieceFills(): boolean {
    return this.showPieceFills;
  }

  set pieceFills(show: boolean) {
    this.showPieceFills = show;
    this.repaint();
  }

  // Halos on what has problems, as View > Problems
  set problemHalos(show: boolean) {
    this.showProblemHalos = show;
    this.repaint();
  }

  // The notes, as View > Annotations: kept in the pattern's view, so the
  // button follows the scene (viewShown)
  async setAnnotations(show: boolean): Promise<void> {
    await this.document.call('editor_show_annotations', { show });
  }

  setDependents(show: boolean): void {
    this.showDependents = show;
    this.relabel();
  }

  // The pattern at every size of its size table, as View > All Sizes
  setAllSizes(show: boolean): void {
    this.showAllSizes = show;
    clearTimeout(this.allSizesTimer);
    if (show) {
      this.allSizesQueue.push(0);
    } else {
      this.clearAllSizes();
    }
  }

  private clearAllSizes(): void {
    this.allSizes = [];
    this.events.sizeProblems([]);
    this.repaint();
  }

  // Once the changes pause and no drag is under way
  private allSizesLater(): void {
    clearTimeout(this.allSizesTimer);
    this.allSizesTimer = setTimeout(() => {
      if (this.busy) {
        this.allSizesLater();
      } else {
        this.allSizesQueue.push(0);
      }
    }, ALL_SIZES_PAUSE_MS);
  }

  private async loadAllSizes(): Promise<void> {
    const answer = await this.document.read('editor_all_sizes');
    // Turned off, or another pattern opened, while the engine worked; the
    // other pattern's are on their way
    if (!this.showAllSizes || this.document.state.generation !== this.generation) {
      return;
    }
    this.allSizes = parseAllSizes(answer);
    this.events.sizeProblems(recordsField(answer, 'problems'));
    if (this.autoFit) {
      this.fitAll();
    }
    this.repaint();
  }

  private relabel(): void {
    this.labelsRevision += 1;
    this.labelQueue.push(0);
  }

  private async loadLabels(): Promise<void> {
    const revision = this.labelsRevision;
    const answer = await this.document.read('editor_label_keys', {
      mode: this.labelsHeld ? 'all' : this.labelMode,
      selection: numericIds(this.selection),
      hover: /^\d+$/.test(this.hoverId) ? Number(this.hoverId) : null,
      tool: numericIds(this.toolIds),
      suggestions: numericIds(this.suggestionIds),
      links: true,
      dependents: this.showDependents,
    });
    if (revision !== this.labelsRevision) return;
    this.dependencyArrows = recordsField(answer, 'links').flatMap((link) => {
      const fromX = numberField(link, 'fromX');
      const fromY = numberField(link, 'fromY');
      const toX = numberField(link, 'toX');
      const toY = numberField(link, 'toY');
      if (fromX === undefined || fromY === undefined || toX === undefined || toY === undefined) return [];
      return [{ from: { x: fromX, y: fromY }, to: { x: toX, y: toY }, dependent: link.dependent === true }];
    });
    const copyLinks = recordsField(answer, 'copyLinks');
    this.copyLinks = copyLinks.map((link) => ({
      from: { x: numberField(link, 'fromX') ?? 0, y: numberField(link, 'fromY') ?? 0 },
      to: { x: numberField(link, 'toX') ?? 0, y: numberField(link, 'toY') ?? 0 },
    }));
    this.sourceIds = new Set(copyLinks.map((link) => idField(link, 'source') ?? ''));
    this.labelIds = idsField(answer, 'objects');
    this.repaint();
  }

  private async loadHandles(): Promise<void> {
    const answer = await this.document.read('editor_handles', { selection: numericIds(this.selection) });
    this.handles = parseHandles(answer);
    this.ends = parseEnds(answer);
    this.repaint();
  }

  private repaint(): void {
    if (this.frame !== 0) {
      return;
    }
    this.frame = requestAnimationFrame(() => {
      this.frame = 0;
      this.paint();
    });
  }

  private paint(): void {
    const box: [Vec2, Vec2] | undefined = this.mode === 'boxing' ? [this.pressAt, this.lastAt] : this.toolBox;
    this.painter.beginFrame(this.element.clientWidth, this.element.clientHeight, {
      allSizes: this.allSizes,
      dependencyArrows: this.dependencyArrows,
      copyLinks: this.copyLinks,
      sourceIds: this.sourceIds,
      view: this.view,
      selection: this.selection,
      problemIds: this.showProblemHalos ? this.problemIds : NO_PROBLEMS,
      pieceFills: this.showPieceFills,
      hoverId: this.hoverId,
      snap: this.snap,
      snapRing: this.snapRing,
      box,
      labelIds: this.labelIds,
      seamA: this.seamA,
      seamB: this.seamB,
      transformLines: this.transformLines,
      transformPoints: this.transformPoints,
      handles: this.handles,
      hoverHandle: this.hoverHandle,
      endGrips:
        this.tool === SELECT_TOOL && this.draggedEnd === undefined
          ? endGrips(this.ends, this.view.pixelsToMM(GRIP_GAP))
          : [],
      reconnect: this.reconnect,
      tipHandles: this.tool === SELECT_TOOL,
      draggedTip: this.draggedTip,
      fieldGuide: this.mode === 'dragging' ? this.fieldGuide : undefined,
      suggestPreview: this.suggestPreview,
    });
    this.painter.drawGrid(this.scene.unit);
    this.painter.drawPattern(this.scene, this.tables);
    this.painter.drawSeams(this.scene);
    const preview = this.previewNote;
    this.painter.drawNotes(
      preview === undefined
        ? this.scene
        : { ...this.scene, notes: this.scene.notes.map((note) => (note.id === preview.id ? preview : note)) },
    );
    if (this.tool === SELECT_TOOL) {
      this.painter.drawHandles();
      this.painter.drawEndGrips();
    }
    this.painter.drawLabels(this.scene);
    this.painter.drawTransformGhost();
    this.painter.drawSnapRing();
    this.painter.drawSnap();
    this.painter.drawBox();
    this.painter.drawFieldGuide();
    this.painter.drawSuggestPreview();
    this.painter.drawSizeKey();
    this.events.painted(this.view, this.scene.unit);
  }

  // While a field's formula suggestions are open, dragging its point changes
  // only that field; empty strings unlock
  setFieldLock(id: string, field: string): void {
    this.lockId = id;
    this.lockField = field;
  }

  // Draws the note with the text being typed for it, or as it is when undefined
  showNoteText(id: string | undefined, text = ''): void {
    this.previewNoteId = id;
    if (id === undefined) {
      this.notePreviews.clear();
      // Kept until a scene asked for by a commit comes, so the old text never shows between
      this.scenes
        .idle()
        .then(() => {
          if (this.previewNoteId === undefined && this.previewNote !== undefined) {
            this.previewNote = undefined;
            this.repaint();
          }
          return undefined;
        })
        .catch((error: unknown) => {
          this.report(error);
        });
      return;
    }
    this.notePreviews.push({ id, text });
  }

  private async loadNotePreview(typed: { id: string; text: string } | undefined): Promise<void> {
    if (typed === undefined) {
      return;
    }
    const answer = await this.document.read('editor_note_preview', {
      id: Number(typed.id),
      text: typed.text,
      fileName: this.document.fileName,
    });
    const note = answer.note;
    // Ended while the engine worked
    if (this.previewNoteId !== typed.id) {
      return;
    }
    this.previewNote = isRecord(note) ? parseNote(note) : undefined;
    this.repaint();
  }

  // A hovered suggestion's ghosts, or undefined to take them away
  showSuggestPreview(preview: SuggestPreview | undefined): void {
    this.suggestPreview = preview;
    this.repaint();
  }

  private resize(): void {
    // Moved on the page, as when the Tour panel or the rulers show above it:
    // the view pans back, so the drawing stays where it was on the screen
    const box = this.element.getBoundingClientRect();
    // A hidden canvas has no place, so it is compared when it shows again
    if (box.width > 0 && box.height > 0) {
      if (this.corner !== undefined) {
        this.view.pan(this.corner.x - box.left, this.corner.y - box.top);
      }
      this.corner = { x: box.left, y: box.top };
    }
    const ratio = window.devicePixelRatio;
    this.element.width = Math.round(this.element.clientWidth * ratio);
    this.element.height = Math.round(this.element.clientHeight * ratio);
    this.element.getContext('2d')?.setTransform(ratio, 0, 0, ratio, 0, 0);
    this.repaint();
  }

  // The scene

  private documentChanged(changes: ReadonlySet<DocumentChange>): void {
    if (this.document.state.generation !== this.generation) {
      // Another pattern: what was selected or shown means nothing now
      this.generation = this.document.state.generation;
      this.dependencyArrows = [];
      this.copyLinks = [];
      this.sourceIds = new Set();
      this.labelsRevision += 1;
      this.autoFit = true;
      this.noteEditor.close();
      this.selection.clear();
      this.problemIds.clear();
      this.clearAllSizes();
      this.events.selectionChanged([]);
    } else if (changes.has('pattern') && !changes.has('measurements')) {
      // An edit: the view stays where the user is working
      this.autoFit = false;
    }
    if (
      changes.has('pattern') ||
      changes.has('objectsReplaced') ||
      changes.has('measurements') ||
      changes.has('view')
    ) {
      this.reloadScene();
    }
    if (!this.showAllSizes) {
      return;
    }
    if (changes.has('pattern') || changes.has('objectsReplaced') || changes.has('measurements')) {
      this.allSizesLater();
    } else if (changes.has('view')) {
      // A piece hidden or isolated: the engine has the sizes worked out
      this.allSizesQueue.push(0);
    }
  }

  private reloadScene(): void {
    this.scenes.push(this.view.pixelsToMM(FLATTEN_PIXELS));
  }

  private async loadScene(tolerance: number): Promise<void> {
    this.scene = parseScene(await this.document.read('editor_scene', { tolerance, fileName: this.document.fileName }));
    this.events.viewShown(this.scene);
    if (this.autoFit) {
      this.fitAll();
    }
    // Objects gone, as after undo, leave the selection
    const shown = new Set(
      [...this.scene.pieces, ...this.scene.edges, ...this.scene.seams, ...this.scene.notes, ...this.scene.points].map(
        (item) => item.id,
      ),
    );
    const kept = [...this.selection].filter((id) => shown.has(id));
    if (kept.length !== this.selection.size) {
      this.select(kept);
    }
    this.tools.get(this.tool)?.sceneChanged();
    this.handleQueue.push(0);
    this.relabel();
    this.repaint();
  }

  private zoomed(): void {
    this.repaint();
    if (this.zoomTimer !== undefined) {
      clearTimeout(this.zoomTimer);
    }
    this.zoomTimer = setTimeout(() => {
      this.zoomTimer = undefined;
      this.reloadScene();
    }, ZOOM_SETTLE_MS);
  }

  // Input

  private screenAt(event: MouseEvent): Vec2 {
    const bounds = this.element.getBoundingClientRect();
    return { x: event.clientX - bounds.left, y: event.clientY - bounds.top };
  }

  private async objectsAt(at: Vec2, click?: ClickKind): Promise<Hits> {
    const model = this.view.toModel(at);
    const radius = this.view.pixelsToMM(SNAP_RADIUS);
    const answer = await this.document.read('editor_objects_at', {
      x: model.x,
      y: model.y,
      pointRadius: radius,
      edgeRadius: radius,
      noteMargin: this.view.pixelsToMM(NOTE_HIT_PIXELS),
      fileName: this.document.fileName,
      selection: this.selectionParams(),
      ...(click === undefined ? {} : { click }),
    });
    const handle = answer.handle;
    return {
      ids: idsField(answer, 'objects'),
      tip: idField(answer, 'tip'),
      handle: parseHandle(isRecord(handle) ? handle : undefined),
      clicked: idField(answer, 'clicked'),
      message: stringField(answer, 'message') ?? '',
    };
  }

  // As the desktop: a right-click on an object not selected selects it alone,
  // and on one selected keeps the selection; the menu acts on that
  private async contextMenuAt(at: Vec2, clientX: number, clientY: number): Promise<void> {
    closeContextMenu();
    const model = this.view.toModel(at);
    const radius = this.view.pixelsToMM(SNAP_RADIUS);
    const menu = parseContextMenu(
      await this.document.read('editor_context_menu', {
        x: model.x,
        y: model.y,
        pointRadius: radius,
        edgeRadius: radius,
        noteMargin: this.view.pixelsToMM(NOTE_HIT_PIXELS),
        fileName: this.document.fileName,
        selection: this.selectionParams(),
        canPaste: this.events.canPaste(),
      }),
    );
    if (menu.selection.join(' ') !== [...this.selection].join(' ')) {
      this.select(menu.selection);
    }
    this.events.contextMenu(menu, clientX, clientY);
  }

  private clickKind(event: PointerEvent, at: Vec2): ClickKind {
    if (event.altKey) {
      return 'all';
    }
    return this.lastClickAt !== undefined && distance(this.lastClickAt, at) < DRAG_THRESHOLD ? 'again' : 'first';
  }

  private readonly pointerDown = (event: PointerEvent): void => {
    if (this.mode !== 'idle' || this.pointerId !== undefined) {
      return;
    }
    const at = this.screenAt(event);
    this.pressAt = at;
    this.lastAt = at;
    if (event.button === MIDDLE_BUTTON) {
      this.mode = 'panning';
      this.autoFit = false;
    } else if (event.button === RIGHT_BUTTON) {
      if (this.tool === SELECT_TOOL) {
        this.contextMenuAt(at, event.clientX, event.clientY).catch(this.fail.bind(this));
      } else {
        // Drops a tool's first click, as on the desktop
        this.tools.get(this.tool)?.cancel();
      }
      return;
    } else if (event.button === LEFT_BUTTON) {
      this.mode = 'pressed';
      this.pressShift = event.shiftKey;
      this.pressKeep = isMac() ? event.metaKey : event.ctrlKey;
      if (this.tool !== SELECT_TOOL) {
        this.tools.get(this.tool)?.press(at, this.pressShift);
      }
      this.selectedBefore = [this.selectedBefore[1], this.selection.size === 1 ? [...this.selection].join('') : ''];
      this.pressGrip = undefined;
      if (this.tool === SELECT_TOOL) {
        this.pressGrip = gripAt(
          this.ends,
          this.view.toModel(at),
          this.view.pixelsToMM(GRIP_HIT_RADIUS),
          this.view.pixelsToMM(GRIP_GAP),
        );
        this.pressHits = this.objectsAt(at, this.clickKind(event, at));
        // Read again where it is used; a failure here is reported there
        this.pressHits.catch(() => undefined);
      }
    } else {
      return;
    }
    this.pointerId = event.pointerId;
    this.element.setPointerCapture(event.pointerId);
    event.preventDefault();
    // Keys such as the arrows and Delete are the canvas's from here, not the
    // list's or tab's clicked before; a field keeps its text open
    const focused = document.activeElement;
    if (
      focused instanceof HTMLElement &&
      !(focused instanceof HTMLInputElement || focused instanceof HTMLTextAreaElement)
    ) {
      focused.blur();
    }
  };

  private readonly pointerMove = (event: PointerEvent): void => {
    if (this.pointerId !== event.pointerId && (this.pointerId !== undefined || this.mode !== 'idle')) {
      return;
    }
    const at = this.screenAt(event);
    const previous = this.lastAt;
    this.lastAt = at;
    this.events.pointerAt(this.view.toModel(at));
    switch (this.mode) {
      case 'idle':
        if (this.tool === SELECT_TOOL) {
          this.hovers.push(at);
        } else {
          this.tools
            .get(this.tool)
            ?.move(at, { shift: event.shiftKey, modifier: isMac() ? event.metaKey : event.ctrlKey });
        }
        break;
      case 'panning':
        this.view.pan(at.x - previous.x, at.y - previous.y);
        this.repaint();
        break;
      case 'pressed':
        if (this.tool === SELECT_TOOL && distance(this.pressAt, at) > DRAG_THRESHOLD) {
          this.mode = 'starting';
          this.gesture = this.gesture.then(async () => this.startDragOrBox());
        } else if (
          this.tool !== SELECT_TOOL &&
          distance(this.pressAt, at) > DRAG_THRESHOLD &&
          this.tools.get(this.tool)?.dragStart(this.pressAt) === true
        ) {
          // The tool's own drag, such as the Point tool's from a point
          this.mode = 'toolDragging';
          this.tools.get(this.tool)?.dragMove(at);
        }
        break;
      case 'toolDragging':
        this.tools.get(this.tool)?.dragMove(at);
        break;
      case 'dragging':
        this.dragKeys = { shift: event.shiftKey, modifier: isMac() ? event.metaKey : event.ctrlKey };
        this.drags.push(at);
        break;
      case 'boxing':
        this.repaint();
        break;
      case 'starting':
      case 'cancelling':
      case 'refused':
        break;
    }
  };

  private readonly pointerUp = (event: PointerEvent): void => {
    if (this.pointerId !== event.pointerId) {
      return;
    }
    this.pointerId = undefined;
    const at = this.screenAt(event);
    this.lastAt = at;
    if (this.mode === 'dragging') {
      this.dragKeys = { shift: event.shiftKey, modifier: isMac() ? event.metaKey : event.ctrlKey };
    }
    switch (this.mode) {
      case 'panning':
      case 'refused':
        this.mode = 'idle';
        break;
      case 'toolDragging':
        this.mode = 'idle';
        this.tools.get(this.tool)?.dragEnd(at);
        break;
      case 'pressed':
        this.mode = 'idle';
        if (this.tool === SELECT_TOOL) {
          const shift = this.pressShift;
          this.gesture = this.gesture.then(async () => this.clickSelect(at, shift));
        } else {
          this.tools.get(this.tool)?.click(at, this.pressShift, this.pressKeep);
        }
        break;
      case 'starting':
      case 'dragging':
      case 'boxing':
        // After the drag or box has started, whenever that is
        this.gesture = this.gesture.then(async () => this.finishGesture());
        break;
      case 'cancelling':
      case 'idle':
        break;
    }
    this.gesture = this.gesture.catch((error: unknown) => {
      this.mode = 'idle';
      this.report(error);
    });
  };

  private readonly pointerInterrupted = (event: PointerEvent): void => {
    if (this.pointerId !== event.pointerId) {
      return;
    }
    this.pointerId = undefined;
    if (this.mode === 'starting' || this.mode === 'dragging') {
      this.cancelDrag();
    } else if (this.mode === 'toolDragging' || (this.mode === 'pressed' && this.tool !== SELECT_TOOL)) {
      // A press held may have a hold or ring to drop
      this.tools.get(this.tool)?.cancel();
      this.mode = 'idle';
    } else if (this.mode !== 'cancelling') {
      this.mode = 'idle';
      this.repaint();
    }
  };

  private cancelDrag(): void {
    this.mode = 'cancelling';
    this.drags.clear();
    this.gesture = this.gesture
      .then(async () => this.endDrag(true))
      .catch((error: unknown) => {
        this.report(error);
      })
      .finally(() => {
        this.mode = this.pointerId === undefined ? 'idle' : 'refused';
        this.repaint();
      });
  }

  private readonly pointerLeave = (): void => {
    this.events.pointerAt(undefined);
    if (this.mode === 'idle') {
      this.hovers.clear();
      this.tools.get(this.tool)?.leave();
      if (this.hoverId !== '' || this.hoverHandle !== undefined) {
        this.hoverId = '';
        this.hoverHandle = undefined;
        this.repaint();
      }
    }
  };

  private readonly wheel = (event: WheelEvent): void => {
    event.preventDefault();
    this.zoomStep(this.screenAt(event), event.deltaY >= 0);
  };

  private async updateHover(at: Vec2): Promise<void> {
    const hits = await this.objectsAt(at);
    if (!sameHandle(hits.handle, this.hoverHandle)) {
      this.hoverHandle = hits.handle;
      this.repaint();
    }
    const id = hits.ids[0] ?? '';
    if (id !== this.hoverId) {
      this.hoverId = id;
      this.relabel();
      this.repaint();
    }
  }

  private async clickSelect(at: Vec2, toggle: boolean): Promise<void> {
    const hits = await this.pressHits;
    // A click on a handle, a callout's tip or an end's grip leaves the selection as it is
    if (hits.tip !== undefined || hits.handle !== undefined || this.pressGrip !== undefined) {
      return;
    }
    // As on the desktop, a Shift+click takes the first there
    const id = toggle ? hits.ids[0] : hits.clicked;
    if (id === undefined) {
      if (!toggle) {
        this.select([]);
      }
      return;
    }
    if (!toggle) {
      this.lastClickAt = at;
      this.select([id]);
      if (hits.message !== '') {
        this.events.message(hits.message);
      }
    } else if (this.selection.has(id)) {
      this.select([...this.selection].filter((each) => each !== id));
    } else {
      this.select([...this.selection, id]);
    }
  }

  // A press on a handle, a point, a note or a selected edge drags it, with the
  // rest of the selection; anywhere else draws a selection box
  private async startDragOrBox(): Promise<void> {
    const hits = await this.pressHits;
    if (this.mode !== 'starting') {
      return;
    }
    if (hits.tip !== undefined) {
      // The tip goes where the pointer is, snapped
      this.dragTip = true;
      await this.beginDrag(hits.tip, { id: Number(hits.tip), tip: true }, this.view.toModel(this.pressAt));
      return;
    }
    if (hits.handle !== undefined) {
      await this.startHandleDrag(hits.handle);
      return;
    }
    const grip = this.pressGrip;
    if (grip !== undefined) {
      // The end goes where the pointer is, snapped
      this.draggedEnd = grip;
      await this.beginDrag(grip.edge, { id: Number(grip.edge), end: grip.end }, this.view.toModel(this.pressAt));
      return;
    }
    const id = hits.ids[0];
    if (id !== undefined && this.isCopy(id)) {
      const pressed = this.view.toModel(this.pressAt);
      this.dragTransform = true;
      await this.beginDrag(id, { id: Number(id), transform: true, x: pressed.x, y: pressed.y }, pressed);
      return;
    }
    const note = this.scene.notes.find((each) => each.id === id);
    // A note is dragged by its text's top left
    const point =
      note === undefined
        ? this.scene.points.find((each) => each.id === id)
        : { id: note.id, name: note.name, x: note.box.minX, y: note.box.minY };
    if (point === undefined) {
      const edge = this.scene.edges.find((each) => each.id === id);
      if (edge !== undefined && this.selection.has(edge.id)) {
        // The engine says where the edge starts
        await this.beginDrag(edge.id, { id: Number(edge.id), selection: this.selectionParams() });
        return;
      }
      this.mode = 'boxing';
      this.repaint();
      return;
    }
    const params: Record<string, unknown> = { ...targetParams(point) };
    if (point.id === this.lockId && note === undefined) {
      params.field = this.lockField;
    } else if (this.selection.has(point.id)) {
      // The engine moves all of it when there is more
      params.selection = this.selectionParams();
    }
    await this.beginDrag(point.id, params, point);
  }

  private async startHandleDrag(handle: HandleRef): Promise<void> {
    const shown = this.handles.find((each) => each.edge === handle.edge && each.field === handle.field);
    if (shown === undefined) {
      this.mode = 'idle';
      return;
    }
    await this.beginDrag(handle.edge, { id: Number(handle.edge), handle: handle.field }, shown.at);
  }

  // Opens the drag in the engine, keeping the press's offset from where the
  // object is, or where the engine says it is
  private async beginDrag(id: string, params: object, shownAt?: Vec2): Promise<void> {
    let from = shownAt;
    try {
      const answer = await this.document.call('editor_drag_begin', { ...params, keepFormulas: this.pressKeep });
      this.fieldGuide = parseGuide(answer);
      from ??= { x: numberField(answer, 'x') ?? 0, y: numberField(answer, 'y') ?? 0 };
    } catch (error: unknown) {
      if (this.mode === 'starting') {
        this.mode = 'refused';
      }
      this.dragTip = false;
      this.dragTransform = false;
      this.draggedEnd = undefined;
      throw error;
    }
    this.dragId = id;
    const pressed = this.view.toModel(this.pressAt);
    this.dragOffset = { x: from.x - pressed.x, y: from.y - pressed.y };
    if (this.mode !== 'starting') {
      // Cancellation is already queued behind this request.
      return;
    }
    this.mode = 'dragging';
    if (this.dragTransform) {
      // As on the desktop, the dragged copy keeps its name and the line to its source
      this.hoverId = id;
      this.relabel();
    } else {
      this.hoverId = '';
    }
    this.drags.push(this.lastAt);
  }

  private async dragTo(at: Vec2): Promise<void> {
    if (this.dragId === '') {
      return;
    }
    const model = this.view.toModel(at);
    if (this.dragTip) {
      await this.tipTo(model);
      return;
    }
    if (this.draggedEnd !== undefined) {
      await this.endTo(model);
      return;
    }
    if (this.dragTransform) {
      await this.transformTo(model);
      return;
    }
    const answer = await this.document.call('editor_drag_to', {
      x: model.x + this.dragOffset.x,
      y: model.y + this.dragOffset.y,
    });
    this.fieldGuide = parseGuide(answer);
    // As on the desktop, only a drag that cannot follow says why
    if (booleanField(answer, 'moved') === false) {
      this.events.message(stringField(answer, 'reason') ?? '');
    }
  }

  // Shows where the tip snaps and the leader to it, and says what it would point at
  private async tipTo(model: Vec2): Promise<void> {
    const answer = await this.document.read('editor_drag_to', {
      x: model.x,
      y: model.y,
      radius: this.view.pixelsToMM(SNAP_RADIUS),
      fileName: this.document.fileName,
    });
    const snapped = { x: numberField(answer, 'x') ?? model.x, y: numberField(answer, 'y') ?? model.y };
    this.draggedTip = { id: this.dragId, at: snapped, leaderStrokes: numbersField(answer, 'leaderStrokes') ?? [] };
    this.showSnap({ kind: SNAP_KINDS.find((each) => each === stringField(answer, 'kind')) ?? 'free', at: snapped });
    this.events.message(stringField(answer, 'message') ?? '');
  }

  // Shows where the end snaps and the edge to it, and says what dropping it would do
  private async endTo(model: Vec2): Promise<void> {
    const answer = await this.document.read('editor_drag_to', {
      x: model.x,
      y: model.y,
      radius: this.view.pixelsToMM(SNAP_RADIUS),
    });
    const kind = SNAP_KINDS.find((each) => each === stringField(answer, 'kind')) ?? 'free';
    const lined = kind === 'horizontal' || kind === 'vertical' ? idsField(answer, 'objects')[0] : undefined;
    this.reconnect = parsePoints(numbersField(answer, 'preview') ?? []);
    this.showSnap({
      kind,
      at: { x: numberField(answer, 'x') ?? model.x, y: numberField(answer, 'y') ?? model.y },
      guideFrom: lined === undefined ? undefined : this.pointAt(lined),
    });
    this.events.message(stringField(answer, 'message') ?? '');
  }

  // Shows the copies as the transform would leave them, and says how
  private async transformTo(model: Vec2): Promise<void> {
    const answer = await this.document.read('editor_drag_to', {
      x: model.x,
      y: model.y,
      radius: this.view.pixelsToMM(SNAP_RADIUS),
      noSnap: this.dragKeys.modifier,
      coarse: this.dragKeys.shift,
    });
    if (!this.dragTransform) {
      return;
    }
    this.showTransformGhost(linesField(answer, 'lines'), numbersField(answer, 'points') ?? []);
    const mark = isRecord(answer.mark) ? answer.mark : undefined;
    this.showSnap(
      mark === undefined
        ? undefined
        : { kind: 'point', at: { x: numberField(mark, 'x') ?? 0, y: numberField(mark, 'y') ?? 0 } },
    );
    this.showToolObjects(idsField(answer, 'objects'));
    this.events.message(stringField(answer, 'message') ?? '');
  }

  // Ends the drag once its last move has run; a cancel drops moves still waiting
  private async endDrag(cancel: boolean): Promise<void> {
    if (cancel) {
      this.drags.clear();
    }
    await this.drags.idle();
    const id = this.dragId;
    this.dragId = '';
    const tip = this.dragTip;
    this.dragTip = false;
    const end = this.draggedEnd;
    this.draggedEnd = undefined;
    const transform = this.dragTransform;
    this.dragTransform = false;
    this.fieldGuide = undefined;
    if (id === '') {
      return;
    }
    try {
      const answer = await this.document.call(cancel ? 'editor_drag_cancel' : 'editor_drag_end');
      if (end !== undefined) {
        this.events.message(stringField(answer, 'message') ?? '');
      }
    } finally {
      if (end !== undefined) {
        this.reconnect = [];
        this.showSnap(undefined);
      }
      if (transform) {
        this.showTransformGhost([], []);
        this.showSnap(undefined);
        this.showToolObjects([]);
        this.events.message('');
      }
      // The scene shows the tip where it was dropped, or where it was
      if (tip) {
        this.draggedTip = undefined;
        this.showSnap(undefined);
      }
    }
    if (!cancel && !this.selection.has(id)) {
      this.select([id]);
    }
  }

  private async finishGesture(): Promise<void> {
    const mode = this.mode;
    if (mode === 'cancelling') {
      return;
    }
    this.mode = 'idle';
    if (mode === 'dragging') {
      this.drags.push(this.lastAt);
      await this.endDrag(false);
    } else if (mode === 'boxing') {
      await this.selectBox(this.pressShift);
    }
    this.repaint();
  }

  private async selectBox(add: boolean): Promise<void> {
    const first = this.view.toModel(this.pressAt);
    const last = this.view.toModel(this.lastAt);
    const answer = await this.document.read('editor_objects_in_box', {
      minX: Math.min(first.x, last.x),
      minY: Math.min(first.y, last.y),
      maxX: Math.max(first.x, last.x),
      maxY: Math.max(first.y, last.y),
    });
    const ids = idsField(answer, 'objects');
    this.select(add ? [...new Set([...this.selection, ...ids])] : ids);
  }

  private report(error: unknown): void {
    if (error instanceof EngineError) {
      this.events.message(error.message);
    } else {
      this.events.failed(error);
    }
  }
}
