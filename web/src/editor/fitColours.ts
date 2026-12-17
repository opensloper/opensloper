// The fit maps' colours: a copy of StretchColour and EaseColour, with their
// constants, in Sloper.Core.DrapeFit. Run here, as the drape viewer colours
// every vertex of a fine mesh; keep the two the same.

// Stretch is white as drafted, red at this strain or more and blue at this
// compression or more
export const FIT_STRETCH_RED = 0.2;
export const FIT_COMPRESSION_BLUE = 0.1;
// Ease, mm: red at 0 or inside the body, yellow here, green from here on
export const FIT_EASE_YELLOW = 10;
export const FIT_EASE_GREEN = 30;

// Red, green and blue, each 0 to 1
export type FitColour = [number, number, number];

// A triangle's colour on the stretch map: white as drafted, towards red as it
// stretches and towards blue as it bunches, whichever is further along
export function stretchColour(largest: number, smallest: number): FitColour {
  const strain = Math.min(Math.max(largest - 1, 0) / FIT_STRETCH_RED, 1);
  const compression = Math.min(Math.max(1 - smallest, 0) / FIT_COMPRESSION_BLUE, 1);
  if (compression > strain) {
    return [1 - compression, 1 - compression, 1];
  }
  return [1, 1 - strain, 1 - strain];
}

// A point's colour on the ease map: red at 0 mm or inside the body, yellow at
// FIT_EASE_YELLOW, green from FIT_EASE_GREEN
export function easeColour(ease: number): FitColour {
  if (ease <= 0) {
    return [1, 0, 0];
  }
  if (ease < FIT_EASE_YELLOW) {
    return [1, ease / FIT_EASE_YELLOW, 0];
  }
  return [1 - Math.min((ease - FIT_EASE_YELLOW) / (FIT_EASE_GREEN - FIT_EASE_YELLOW), 1), 1, 0];
}

// The legends' scales, as DrawFitLegend in Sloper.UI.PatternPainter draws
// them: the colour at Share (0 to 1) of the way along, and where the middle
// label goes along it
export function stretchLegendColour(share: number): FitColour {
  const strain = -FIT_COMPRESSION_BLUE + share * (FIT_COMPRESSION_BLUE + FIT_STRETCH_RED);
  return stretchColour(1 + Math.max(strain, 0), 1 + Math.min(strain, 0));
}

export const STRETCH_LEGEND_MIDDLE = FIT_COMPRESSION_BLUE / (FIT_COMPRESSION_BLUE + FIT_STRETCH_RED);

export function easeLegendColour(share: number): FitColour {
  return easeColour(share * FIT_EASE_GREEN);
}

export const EASE_LEGEND_MIDDLE = FIT_EASE_YELLOW / FIT_EASE_GREEN;
