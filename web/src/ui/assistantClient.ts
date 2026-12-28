// The requests to a host's assistant API (documents/design/claude-through-a-host.md,
// The host's side): a conversation's next answer as it streams in, and the
// user's use. What the answers mean is the engine's to say
// (editor_assistant_); this only fetches them.
import type { CloudClient } from './cloudStorage.ts';
import { STRINGS } from './strings.ts';

// So long without a byte is a lost connection
const SILENCE_MS = 60_000;
// More than a refusal or the user's use needs, so a wrong answer is not read whole
const MAX_TEXT_LENGTH = 64 * 1024;

// How a request ended: with a status, its text when it was refused, or lost
export type Answered = { status: number; text: string; retryAfter: number } | { lost: string };

// Retry-After in whole seconds, from a count or a date; 0 without one
export function retrySeconds(header: string | null, now = Date.now()): number {
  if (header === null) {
    return 0;
  }
  if (/^\s*\d+\s*$/u.test(header)) {
    return Math.min(Number(header), Number.MAX_SAFE_INTEGER);
  }
  const at = Date.parse(header);
  return Number.isNaN(at) ? 0 : Math.max(0, Math.ceil((at - now) / 1000));
}

// Gives up once nothing has come for SILENCE_MS, or when the user stops
class Patience {
  private readonly controller = new AbortController();
  private readonly silenceMs: number;
  private timer: ReturnType<typeof setTimeout> | undefined;
  silent = false;

  constructor(silenceMs: number, stop?: AbortSignal) {
    this.silenceMs = silenceMs;
    if (stop?.aborted === true) {
      this.controller.abort();
    }
    stop?.addEventListener('abort', this.abort);
    this.heard();
  }

  get signal(): AbortSignal {
    return this.controller.signal;
  }

  heard(): void {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => {
      this.silent = true;
      this.controller.abort();
    }, this.silenceMs);
  }

  done(stop?: AbortSignal): void {
    clearTimeout(this.timer);
    stop?.removeEventListener('abort', this.abort);
  }

  private readonly abort = (): void => {
    this.controller.abort();
  };
}

// Each piece of the body as text, a character cut across two pieces kept whole
async function eachPiece(
  response: Response,
  patience: Patience,
  piece: (text: string) => Promise<boolean>,
): Promise<void> {
  if (response.body === null) {
    return;
  }
  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  for (;;) {
    // One piece after another, in the order they come
    // oxlint-disable-next-line no-await-in-loop
    const { done, value } = await reader.read();
    patience.heard();
    const text = done ? decoder.decode() : decoder.decode(value, { stream: true });
    // oxlint-disable-next-line no-await-in-loop
    if (text !== '' && !(await piece(text))) {
      // oxlint-disable-next-line no-await-in-loop
      await reader.cancel();
      return;
    }
    if (done) {
      return;
    }
  }
}

async function limitedText(response: Response, patience: Patience): Promise<string> {
  let whole = '';
  await eachPiece(response, patience, async (text) => {
    whole += text;
    return Promise.resolve(whole.length <= MAX_TEXT_LENGTH);
  });
  return whole.length <= MAX_TEXT_LENGTH ? whole : '';
}

export class AssistantClient {
  private readonly api: URL;
  private readonly cloud: Pick<CloudClient, 'session' | 'token'>;
  private readonly silenceMs: number;

  constructor(api: URL, cloud: Pick<CloudClient, 'session' | 'token'>, silenceMs = SILENCE_MS) {
    this.api = api;
    this.cloud = cloud;
    this.silenceMs = silenceMs;
  }

  // Asks who is signed in again, as the token may have changed since, with a
  // sign-in in another tab
  async prepare(): Promise<void> {
    await this.cloud.session();
  }

  // The user's use, as the host gives it
  async use(): Promise<Answered> {
    return this.request('usage', {}, undefined, undefined);
  }

  // Sends the request and gives each piece of the answer as it comes
  async ask(request: string, piece: (text: string) => Promise<void>, stop: AbortSignal): Promise<Answered> {
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    const token = this.cloud.token;
    if (token !== undefined) {
      headers['X-CSRFToken'] = token;
    }
    return this.request('messages', { method: 'POST', body: request, headers }, piece, stop);
  }

  private async request(
    endpoint: string,
    init: RequestInit,
    piece: ((text: string) => Promise<void>) | undefined,
    stop: AbortSignal | undefined,
  ): Promise<Answered> {
    const patience = new Patience(this.silenceMs, stop);
    try {
      const response = await fetch(new URL(endpoint, this.api), {
        ...init,
        credentials: 'same-origin',
        cache: 'no-store',
        redirect: 'error',
        signal: patience.signal,
      });
      patience.heard();
      if (response.ok && piece !== undefined) {
        await eachPiece(response, patience, async (text) => {
          await piece(text);
          // The engine's own time is not the host's silence
          patience.heard();
          return true;
        });
        return { status: response.status, text: '', retryAfter: 0 };
      }
      return {
        status: response.status,
        text: await limitedText(response, patience),
        retryAfter: retrySeconds(response.headers.get('Retry-After')),
      };
    } catch (error: unknown) {
      if (patience.silent) {
        return { lost: STRINGS.claudeSilent };
      }
      return { lost: error instanceof Error ? error.message : String(error) };
    } finally {
      patience.done(stop);
    }
  }
}
