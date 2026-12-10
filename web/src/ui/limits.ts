// The most characters each kind of text can have in the files (issue #349),
// as the engine gives them in its tables (editor_tables, measurements_tables,
// publish_tables): the edit boxes stop typing and pasting at them, as the
// desktop's do. The TypeScript keeps no copy of the numbers: until the tables
// are read, a box takes any length, and the engine still refuses a change
// over a limit with its reason.

import { isRecord, type JsonRecord } from '../engine/replies.ts';

// The kinds of text, by the names the engine gives them (TEXT_LIMIT_NAMES)
export const TEXT_LIMIT_KINDS = [
  'name',
  'suffix',
  'sizeName',
  'title',
  'shortText',
  'formula',
  'description',
  'noteText',
  'notes',
  'filePath',
] as const;
export type TextLimit = (typeof TEXT_LIMIT_KINDS)[number];

const LIMITS = new Map<string, number>();

// Takes the limits from a tables method's answer; call once at start
export function readTextLimits(tables: JsonRecord): void {
  const limits = tables.limits;
  if (!isRecord(limits)) {
    return;
  }
  for (const [name, value] of Object.entries(limits)) {
    if (typeof value === 'number' && value > 0) {
      LIMITS.set(name, value);
    }
  }
}

// The most characters this kind of text can have; 0 when not known
export function textLimit(kind: TextLimit): number {
  return LIMITS.get(kind) ?? 0;
}

// The box stops at the limit of this kind of text. A browser counts UTF-16
// units, so a character outside the Basic Multilingual Plane counts as two:
// a box can stop short of the file's limit, never past it.
export function limitBox(
  box: Pick<HTMLInputElement | HTMLTextAreaElement, 'maxLength' | 'removeAttribute'>,
  kind: TextLimit | undefined,
): void {
  const most = kind === undefined ? 0 : textLimit(kind);
  if (most > 0) {
    box.maxLength = most;
  } else {
    box.removeAttribute('maxlength');
  }
}
