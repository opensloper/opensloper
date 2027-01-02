// The user's preferences the web apps use, as editor_preferences gives them
// once the engine has checked them as the desktop does (Sloper.Core.Settings):
// the unit for new patterns and measurement tables, the grid's step in each
// unit, each edge role's look on the canvas and whether Claude may read the measurements. The engine keeps the rest
// (the Garment tab's lighting and the printer calibration) itself.
import { booleanField, isRecord, numberField, stringField, type JsonRecord } from '../engine/replies.ts';
import { DEFAULT_GRID_STEPS, MEASURE_UNITS, type MeasureUnit } from './rulerTicks.ts';

// As TRoleDashStyle, by DASH_STYLE_NAMES
export type RoleDash = 'default' | 'solid' | 'dash' | 'dot' | 'dashDot';
const ROLE_DASHES: readonly RoleDash[] = ['default', 'solid', 'dash', 'dot', 'dashDot'];

// A role's look as the user set it: '', 'default' and 0 keep the role's own
export interface RoleStyle {
  // #rrggbb
  color: string;
  dash: RoleDash;
  // Pixels
  width: number;
}

export interface Preferences {
  measureUnit: MeasureUnit;
  gridSteps: Readonly<Record<MeasureUnit, number>>;
  // By role name; a role left out keeps its own look
  roleStyles: ReadonlyMap<string, RoleStyle>;
  // Whether Claude may read the measurements
  assistantMeasurements: boolean;
}

export const DEFAULT_PREFERENCES: Preferences = {
  measureUnit: 'mm',
  gridSteps: DEFAULT_GRID_STEPS,
  roleStyles: new Map(),
  assistantMeasurements: true,
};

// The dashes BGRABitmap draws the desktop's pen styles with, in line widths,
// as TPatternPainter does for a style the user chose
const PEN_DASHES: Readonly<Record<Exclude<RoleDash, 'default'>, readonly number[]>> = {
  solid: [],
  dash: [3, 1],
  dot: [1, 1],
  dashDot: [3, 1, 1, 1],
};

// A role's or size's dashes are this many pixels a millimetre of its pattern, at any zoom
export const DASH_PIXELS_PER_MILLIMETRE = 2.5;

// The dashes for a style the user chose, in pixels for a line Width wide;
// undefined for 'default', which keeps the role's own
export function styleDashes(dash: RoleDash, width: number): number[] | undefined {
  return dash === 'default' ? undefined : PEN_DASHES[dash].map((length) => length * width);
}

// editor_preferences' answer; what is missing or odd keeps its default
export function parsePreferences(result: JsonRecord): Preferences {
  const measureUnit = MEASURE_UNITS.find((unit) => unit === stringField(result, 'measureUnit')) ?? 'mm';
  const steps = isRecord(result.gridSteps) ? result.gridSteps : {};
  const gridSteps = { ...DEFAULT_GRID_STEPS };
  for (const unit of MEASURE_UNITS) {
    const step = numberField(steps, unit);
    if (step !== undefined && step > 0) {
      gridSteps[unit] = step;
    }
  }
  const roleStyles = new Map<string, RoleStyle>();
  const styles = isRecord(result.roleStyles) ? result.roleStyles : {};
  for (const [role, style] of Object.entries(styles)) {
    if (!isRecord(style)) {
      continue;
    }
    roleStyles.set(role, {
      color: stringField(style, 'color') ?? '',
      dash: ROLE_DASHES.find((dash) => dash === stringField(style, 'dash')) ?? 'default',
      width: numberField(style, 'width') ?? 0,
    });
  }
  const assistantMeasurements = booleanField(result, 'assistantMeasurements') ?? true;
  return { measureUnit, gridSteps, roleStyles, assistantMeasurements };
}
