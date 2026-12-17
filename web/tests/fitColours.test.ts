// The fit maps' colours, with the cases and numbers TTestDrapeFit's
// TestStretchColours and TestEaseColours run on Sloper.Core.DrapeFit, so the
// copy stays the same as the original
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  EASE_LEGEND_MIDDLE,
  FIT_EASE_GREEN,
  FIT_EASE_YELLOW,
  STRETCH_LEGEND_MIDDLE,
  easeColour,
  easeLegendColour,
  stretchColour,
  stretchLegendColour,
  type FitColour,
} from '../src/editor/fitColours.ts';

const TOLERANCE = 1e-9;

function colourNear(message: string, expected: FitColour, actual: FitColour): void {
  expected.forEach((part, index) => {
    assert.ok(
      Math.abs((actual[index] ?? Number.NaN) - part) < TOLERANCE,
      `${message}: ${actual.join(', ')}, expected ${expected.join(', ')}`,
    );
  });
}

void test('stretch colours', () => {
  colourNear('as drafted', [1, 1, 1], stretchColour(1, 1));
  colourNear('half way to red', [1, 0.5, 0.5], stretchColour(1.1, 1));
  colourNear('red', [1, 0, 0], stretchColour(1.2, 1));
  colourNear('no redder', [1, 0, 0], stretchColour(1.5, 1));
  colourNear('half way to blue', [0.5, 0.5, 1], stretchColour(1, 0.95));
  colourNear('blue', [0, 0, 1], stretchColour(1, 0.9));
  // Stretched one way and bunched the other: whichever is further along
  colourNear('more bunched', [0, 0, 1], stretchColour(1.1, 0.9));
  colourNear('more stretched', [1, 0, 0], stretchColour(1.2, 0.95));
});

void test('ease colours', () => {
  colourNear('inside the body', [1, 0, 0], easeColour(-3));
  colourNear('on it', [1, 0, 0], easeColour(0));
  colourNear('half way to yellow', [1, 0.5, 0], easeColour(FIT_EASE_YELLOW / 2));
  colourNear('yellow', [1, 1, 0], easeColour(FIT_EASE_YELLOW));
  colourNear('half way to green', [0.5, 1, 0], easeColour((FIT_EASE_YELLOW + FIT_EASE_GREEN) / 2));
  colourNear('green', [0, 1, 0], easeColour(FIT_EASE_GREEN));
  colourNear('no greener', [0, 1, 0], easeColour(2 * FIT_EASE_GREEN));
});

void test('legend scales run from one end to the other through the middle label', () => {
  colourNear('stretch starts blue', [0, 0, 1], stretchLegendColour(0));
  colourNear('white as drafted', [1, 1, 1], stretchLegendColour(STRETCH_LEGEND_MIDDLE));
  colourNear('stretch ends red', [1, 0, 0], stretchLegendColour(1));
  colourNear('ease starts red', [1, 0, 0], easeLegendColour(0));
  colourNear('yellow at the middle label', [1, 1, 0], easeLegendColour(EASE_LEGEND_MIDDLE));
  colourNear('ease ends green', [0, 1, 0], easeLegendColour(1));
});
