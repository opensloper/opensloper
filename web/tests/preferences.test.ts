// The user's preferences as editor_preferences gives them (editor/preferences.ts)
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DEFAULT_PREFERENCES, parsePreferences, styleDashes } from '../src/editor/preferences.ts';
import { DEFAULT_GRID_STEPS } from '../src/editor/rulerTicks.ts';

void test('an answer is read', () => {
  const preferences = parsePreferences({
    measureUnit: 'in',
    gridSteps: { mm: 10, cm: 1, in: 0.25 },
    roleStyles: {
      stitch: { color: '#112233', dash: 'dot', width: 3 },
      fold: { color: '', dash: 'default', width: 0 },
    },
  });
  assert.equal(preferences.measureUnit, 'in');
  assert.deepEqual(preferences.gridSteps, { mm: 10, cm: 1, in: 0.25 });
  assert.deepEqual(preferences.roleStyles.get('stitch'), { color: '#112233', dash: 'dot', width: 3 });
  assert.deepEqual(preferences.roleStyles.get('fold'), { color: '', dash: 'default', width: 0 });
  assert.equal(parsePreferences({ assistantMeasurements: false }).assistantMeasurements, false);
  assert.equal(preferences.assistantMeasurements, true, 'Claude reads the measurements unless told not to');
});

void test('what is missing or odd keeps its default', () => {
  const preferences = parsePreferences({
    measureUnit: 'furlong',
    gridSteps: { mm: -1, cm: 'wide' },
    roleStyles: { stitch: { dash: 'wavy' }, fold: 3 },
  });
  assert.equal(preferences.measureUnit, 'mm');
  assert.deepEqual(preferences.gridSteps, DEFAULT_GRID_STEPS);
  assert.deepEqual(preferences.roleStyles.get('stitch'), { color: '', dash: 'default', width: 0 });
  assert.equal(preferences.roleStyles.has('fold'), false);
  assert.deepEqual(parsePreferences({}), { ...DEFAULT_PREFERENCES, gridSteps: DEFAULT_GRID_STEPS });
});

void test('a chosen dash is in line widths, as the desktop pen styles', () => {
  assert.equal(styleDashes('default', 2), undefined);
  assert.deepEqual(styleDashes('solid', 2), []);
  assert.deepEqual(styleDashes('dash', 2), [6, 2]);
  assert.deepEqual(styleDashes('dot', 1.5), [1.5, 1.5]);
  assert.deepEqual(styleDashes('dashDot', 1), [3, 1, 1, 1]);
});
