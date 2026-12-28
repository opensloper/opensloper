// A question to Claude from the page's side: what it does at each step the
// engine gives (ui/assistant.ts), and how it reads the host (ui/assistantClient.ts)
import assert from 'node:assert/strict';
import { test, type TestContext } from 'node:test';
import type { JsonRecord } from '../src/engine/replies.ts';
import { Assistant, type AssistantEvents } from '../src/ui/assistant.ts';
import { AssistantClient, retrySeconds, type Answered } from '../src/ui/assistantClient.ts';

const FINISHED = { step: 'finished', outcome: 'answered', message: '' };
const STOPPED = { step: 'finished', outcome: 'stopped', message: '' };

// Answers each call with the next of its script, and keeps the calls
class FakeEngine {
  readonly calls: [method: string, params: object][] = [];
  private readonly script: JsonRecord[];

  constructor(...script: JsonRecord[]) {
    this.script = script;
  }

  async read(method: string, params: object = {}): Promise<JsonRecord> {
    this.calls.push([method.replace('editor_assistant_', ''), params]);
    if (method === 'editor_assistant_stop') {
      return Promise.resolve(STOPPED);
    }
    return Promise.resolve(
      method === 'editor_assistant_receive' ? { text: 'said' } : (this.script.shift() ?? FINISHED),
    );
  }

  async call(method: string, params: object = {}): Promise<JsonRecord> {
    return this.read(method, params);
  }

  get methods(): string[] {
    return this.calls.map(([method]) => method);
  }
}

function nothing(): void {
  // Not looked at
}

function events(changes: Partial<AssistantEvents> = {}): AssistantEvents {
  return {
    text: nothing,
    note: nothing,
    tool: nothing,
    ui: () => ({ file: 'a.sloper' }),
    busy: () => false,
    draw: async () => Promise.resolve('UE5H'),
    ...changes,
  };
}

// A host that answers every request the same way, keeping what was sent
function host(answered: Answered, pieces: string[] = []) {
  const sent: string[] = [];
  return {
    sent,
    prepare: async (): Promise<void> => Promise.resolve(),
    ask: async (request: string, piece: (text: string) => Promise<void>): Promise<Answered> => {
      sent.push(request);
      for (const text of pieces) {
        // oxlint-disable-next-line no-await-in-loop
        await piece(text);
      }
      return answered;
    },
  };
}

const OK: Answered = { status: 200, text: '', retryAfter: 0 };

void test('an answer goes to the engine as it comes, and its text to the tab', async () => {
  const engine = new FakeEngine({ step: 'send', request: 'body' });
  const said: string[] = [];
  const client = host(OK, ['one', 'two']);
  const assistant = new Assistant('editor_assistant_', engine, client, events({ text: (text) => said.push(text) }));
  const finish = await assistant.ask('Hello', false);
  assert.deepEqual(engine.calls[0], ['start', { question: 'Hello', measurements: false }]);
  assert.deepEqual(engine.methods, ['start', 'receive', 'receive', 'end']);
  assert.deepEqual(client.sent, ['body']);
  assert.deepEqual(said, ['said', 'said']);
  assert.deepEqual(finish, { outcome: 'answered', message: '', resets: undefined, begun: true });
  assert.equal(assistant.running, false);
});

void test('a wait sends the same body again, after saying why', async () => {
  const notes: string[] = [];
  const engine = new FakeEngine({ step: 'send', request: 'body' }, { step: 'wait', waitMs: 5, note: 'Busy' });
  const client = host({ status: 503, text: '{}', retryAfter: 1 });
  const finish = await new Assistant(
    'editor_assistant_',
    engine,
    client,
    events({ note: (text) => notes.push(text) }),
  ).ask('Hello', true);
  assert.deepEqual(client.sent, ['body', 'body']);
  assert.deepEqual(notes, ['Busy']);
  assert.equal(finish.begun, false, 'nothing was said, so the question can go back in the box');
});

void test('a tool waits for the user to let go, then runs with the window as it is', async () => {
  let looks = 0;
  const engine = new FakeEngine({ step: 'tool', tool: 'add_point' });
  await new Assistant('editor_assistant_', engine, host(OK), events({ busy: () => ++looks < 3 })).ask('Draw', true);
  assert.equal(looks, 3);
  assert.deepEqual(engine.calls[1], ['tool', { ui: { file: 'a.sloper' } }]);
});

void test('a picture is drawn for Claude, or why not is said', async () => {
  const picture = { step: 'picture', svg: '<svg/>', width: 20, height: 10 };
  const engine = new FakeEngine(picture, picture);
  let draws = 0;
  const draw = async (svg: string, width: number, height: number): Promise<string> => {
    assert.deepEqual([svg, width, height], ['<svg/>', 20, 10]);
    draws += 1;
    return draws === 1 ? Promise.resolve('UE5H') : Promise.reject(new Error('No canvas'));
  };
  await new Assistant('editor_assistant_', engine, host(OK), events({ draw })).ask('Look', true);
  assert.deepEqual(engine.calls.slice(1), [
    ['picture', { png: 'UE5H' }],
    ['picture', { error: 'No canvas' }],
  ]);
});

void test('Stop ends a wait, a held tool and an answer', async () => {
  const waiting = new FakeEngine({ step: 'wait', waitMs: 60_000 });
  const first = new Assistant('editor_assistant_', waiting, host(OK), events());
  const ended = first.ask('Hello', true);
  setTimeout(() => {
    first.stop();
  }, 5);
  assert.equal((await ended).outcome, 'stopped');
  assert.deepEqual(waiting.methods, ['start', 'stop']);

  const held = new FakeEngine({ step: 'tool', tool: 'add_point' });
  const second = new Assistant('editor_assistant_', held, host(OK), events({ busy: () => true }));
  const dropped = second.ask('Hello', true);
  setTimeout(() => {
    second.stop();
  }, 5);
  assert.equal((await dropped).outcome, 'stopped');
  assert.deepEqual(held.methods, ['start', 'stop'], 'the tool never ran');
});

void test('a lost connection is said to the engine', async () => {
  const engine = new FakeEngine({ step: 'send', request: 'body' });
  await new Assistant('editor_assistant_', engine, host({ lost: 'gone' }), events()).ask('Hello', true);
  assert.deepEqual(engine.calls[1], ['lost', { reason: 'gone' }]);
});

function withFetch(context: TestContext, answer: (init: RequestInit) => Promise<Response>): RequestInit[] {
  const seen: RequestInit[] = [];
  context.mock.method(globalThis, 'fetch', async (_url: URL, init: RequestInit) => {
    seen.push(init);
    return answer(init);
  });
  return seen;
}

const cloud = { token: 'token', session: async () => Promise.resolve({ state: 'out' } as const) };
const api = new URL('https://example.test/api/assistant/');

function body(...pieces: Uint8Array[]): ReadableStream<Uint8Array> {
  return new ReadableStream({
    start: (controller) => {
      for (const piece of pieces) {
        controller.enqueue(piece);
      }
      controller.close();
    },
  });
}

void test('a character cut across two pieces comes whole', async (context) => {
  const bytes = new TextEncoder().encode('é–x');
  const seen = withFetch(context, async () =>
    Promise.resolve(new Response(body(bytes.slice(0, 1), bytes.slice(1, 3), bytes.slice(3)))),
  );
  const pieces: string[] = [];
  const answered = await new AssistantClient(api, cloud).ask(
    '{}',
    async (text) => {
      pieces.push(text);
      return Promise.resolve();
    },
    new AbortController().signal,
  );
  assert.equal(pieces.join(''), 'é–x');
  assert.ok(!pieces.includes(''), 'an empty piece is not given');
  assert.deepEqual(answered, { status: 200, text: '', retryAfter: 0 });
  assert.equal(seen[0]?.redirect, 'error', 'no redirect is followed');
  assert.equal(new Headers(seen[0]?.headers).get('X-CSRFToken'), 'token');
});

void test('a refusal gives its text and when to try again', async (context) => {
  withFetch(context, async () =>
    Promise.resolve(new Response('{"error":"busy"}', { status: 503, headers: { 'Retry-After': '7' } })),
  );
  const answered = await new AssistantClient(api, cloud).use();
  assert.deepEqual(answered, { status: 503, text: '{"error":"busy"}', retryAfter: 7 });
});

void test('an answer too long for a refusal is dropped', async (context) => {
  withFetch(context, async () => Promise.resolve(new Response('x'.repeat(100_000), { status: 500 })));
  assert.deepEqual(await new AssistantClient(api, cloud).use(), { status: 500, text: '', retryAfter: 0 });
});

void test('silence is a lost connection', async (context) => {
  withFetch(
    context,
    async (init) =>
      new Promise((_resolve, reject) => {
        init.signal?.addEventListener('abort', () => {
          reject(new Error('aborted'));
        });
      }),
  );
  const answered = await new AssistantClient(api, cloud, 10).use();
  assert.ok('lost' in answered && answered.lost !== 'aborted', 'it says nothing was heard');
});

void test('Retry-After is a count or a date', () => {
  const now = Date.parse('2026-12-28T00:00:00Z');
  assert.equal(retrySeconds(null, now), 0);
  assert.equal(retrySeconds('12', now), 12);
  assert.equal(retrySeconds('Mon, 28 Dec 2026 00:00:30 GMT', now), 30);
  assert.equal(retrySeconds('Mon, 28 Dec 2020 00:00:30 GMT', now), 0);
  assert.equal(retrySeconds('soon', now), 0);
});
