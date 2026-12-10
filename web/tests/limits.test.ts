// The edit boxes' limits (issue #349): read from the engine's tables, and
// every kind the TypeScript names is one the engine gives
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { isRecord } from '../src/engine/replies.ts';
import { limitBox, readTextLimits, TEXT_LIMIT_KINDS, textLimit } from '../src/ui/limits.ts';

const SERVE_WASM = new URL('../engine/out/engine_serve.wasm', import.meta.url);

// A box with only what limitBox uses
function fakeBox(): { maxLength: number; removed: boolean; removeAttribute(name: string): void } {
  return {
    maxLength: -1,
    removed: false,
    removeAttribute(name: string): void {
      if (name === 'maxlength') {
        this.maxLength = -1;
        this.removed = true;
      }
    },
  };
}

void test('limits are read from a tables answer and set on boxes', () => {
  readTextLimits({ shortcuts: [] });
  assert.equal(textLimit('noteText'), 0, 'none until read');
  const box = fakeBox();
  limitBox(box, 'noteText');
  assert.ok(box.removed, 'no limit before the tables');
  readTextLimits({ limits: { name: 64, noteText: 2000, formula: 'many' } });
  assert.equal(textLimit('name'), 64);
  assert.equal(textLimit('formula'), 0, 'not a number');
  limitBox(box, 'noteText');
  assert.equal(box.maxLength, 2000);
  limitBox(box, undefined);
  assert.equal(box.maxLength, -1, 'a value column takes any length');
});

void test('every kind of text limit is one the engine gives', { skip: !existsSync(SERVE_WASM) }, () => {
  const folder = mkdtempSync(join(tmpdir(), 'opensloper-limits-'));
  try {
    const run = spawnSync(
      process.execPath,
      ['--no-warnings', new URL('../engine/run.mjs', import.meta.url).pathname, folder],
      { input: `${JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'editor_tables' })}\n`, encoding: 'utf8' },
    );
    const reply: unknown = JSON.parse(run.stdout.split('\n')[0] ?? '');
    const result = isRecord(reply) ? reply.result : undefined;
    const limits = isRecord(result) ? result.limits : undefined;
    assert.ok(isRecord(limits), 'editor_tables gives limits');
    assert.deepEqual(new Set(Object.keys(limits)), new Set(TEXT_LIMIT_KINDS));
  } finally {
    rmSync(folder, { recursive: true });
  }
});
