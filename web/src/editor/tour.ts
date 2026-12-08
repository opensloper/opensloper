// A guided tour's arithmetic (issue #292): where the bubble goes beside what
// it points at, how long Show me takes at a speed, and a tutorial's page in
// the guide. Copies of Sloper.Editor.Tour's PlaceTourBubble and
// TourSpeedDelay and Sloper.Core.Tour's TourGuidePage, run here rather than
// in the engine since they are done as the window moves; keep them the same.

// Show me's speed, in per cent: the default is the pace Show me always had;
// the Tour panel moves it in steps. As Sloper.Core.Tour's TOUR_SPEED_*
export const TOUR_SPEED_MIN = 0;
export const TOUR_SPEED_MAX = 100;
export const TOUR_SPEED_DEFAULT = 50;
export const TOUR_SPEED_STEP = 10;

// The gap between a bubble and what it points at, and its margin from the
// screen's edge, in px
const GAP_PX = 14;
const MARGIN_PX = 8;

// A tutorial's page under the guide's address, from its path under docs/
// (tutorials/tote-bag.md), as the site builds its pages: a folder each
export function guidePage(path: string): string {
  const page = path.replace(/\.md$/, '');
  if (page === 'index') {
    return '';
  }
  return `${page.replace(/\/index$/, '')}/`;
}

// How long Show me takes for what lasts baseMs at the default speed, at
// speed per cent: four times as long at the slowest, a quarter at the
// fastest. Speed outside the range is taken as its nearest end
export function tourDelay(baseMs: number, speed: number): number {
  const kept = Math.max(TOUR_SPEED_MIN, Math.min(speed, TOUR_SPEED_MAX));
  return Math.round(baseMs * 4 ** ((TOUR_SPEED_DEFAULT - kept) / (TOUR_SPEED_MAX - TOUR_SPEED_DEFAULT)));
}

export interface Box {
  left: number;
  top: number;
  right: number;
  bottom: number;
}

// Where the bubble goes beside Target, Size being its own: to the right,
// else left, below or above, kept on the screen. Side is the bubble's side
// that faces the target, for the arrow. Beside a target it stays level with
// it, even over the Tour panel, whose Hide marker button moves it out of the
// way
export function placeBubble(
  target: Box,
  size: { width: number; height: number },
  screen: { width: number; height: number },
): { left: number; top: number; side: 'left' | 'right' | 'top' | 'bottom' } {
  const clampX = (x: number): number => Math.max(MARGIN_PX, Math.min(x, screen.width - size.width - MARGIN_PX));
  const clampY = (y: number): number => Math.max(MARGIN_PX, Math.min(y, screen.height - size.height - MARGIN_PX));
  const middleY = (target.top + target.bottom) / 2;
  const middleX = (target.left + target.right) / 2;
  if (target.right + GAP_PX + size.width + MARGIN_PX <= screen.width) {
    return { left: clampX(target.right + GAP_PX), top: clampY(middleY - size.height / 2), side: 'left' };
  }
  if (target.left - GAP_PX - size.width >= MARGIN_PX) {
    return { left: clampX(target.left - GAP_PX - size.width), top: clampY(middleY - size.height / 2), side: 'right' };
  }
  if (target.bottom + GAP_PX + size.height + MARGIN_PX <= screen.height) {
    return { left: clampX(middleX - size.width / 2), top: target.bottom + GAP_PX, side: 'top' };
  }
  return { left: clampX(middleX - size.width / 2), top: clampY(target.top - GAP_PX - size.height), side: 'bottom' };
}
