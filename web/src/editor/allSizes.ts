// The pattern at every size of its size table, as editor_all_sizes gives it
// from Sloper.Editor.AllSizes: lines to draw behind the size shown, which
// nothing hovers, selects or snaps to.
import { booleanField, idField, numbersField, recordsField, stringField, type JsonRecord } from '../engine/replies.ts';

export interface SizeLine {
  // The piece or edge it is of
  id: string;
  // It runs back to its first point, which line does not repeat
  closed: boolean;
  dimmed: boolean;
  // Model mm, x and y in turn
  line: number[];
}

export interface SizeOutlines {
  size: string;
  // #RRGGBB
  colour: string;
  // The size the pattern is shown at, which has no lines here
  shown: boolean;
  lines: SizeLine[];
}

export function parseAllSizes(answer: JsonRecord): SizeOutlines[] {
  return recordsField(answer, 'sizes').map((sized) => ({
    size: stringField(sized, 'size') ?? '',
    colour: stringField(sized, 'colour') ?? '',
    shown: booleanField(sized, 'shown') ?? false,
    lines: recordsField(sized, 'lines').map((line) => ({
      id: idField(line, 'id') ?? '',
      closed: booleanField(line, 'closed') ?? false,
      dimmed: booleanField(line, 'dimmed') ?? false,
      line: numbersField(line, 'line') ?? [],
    })),
  }));
}
