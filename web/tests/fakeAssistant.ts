// A stand-in for a host's assistant, for the tests: the assistant API of
// documents/design/claude-through-a-host.md, answering each request with the
// next answer of a script. It never calls Claude.
import type { IncomingMessage, ServerResponse } from 'node:http';

export const ASSISTANT = '/api/assistant/';
const CSRF_TOKEN = 'test-csrf-token';

export interface Refusal {
  status: number;
  body: unknown;
  retryAfter?: string;
}

// A stream's text, or a refusal; 'hold' answers and then says nothing more
export type ScriptedAnswer = { stream: string; hold?: boolean } | Refusal;

function event(data: object): string {
  return `data: ${JSON.stringify(data)}\n\n`;
}

function ending(reason: string): string {
  return event({ type: 'message_delta', delta: { stop_reason: reason } }) + event({ type: 'message_stop' });
}

function textBlock(text: string): string {
  return (
    event({ type: 'content_block_start', index: 0, content_block: { type: 'text', text: '' } }) +
    event({ type: 'content_block_delta', index: 0, delta: { type: 'text_delta', text } }) +
    event({ type: 'content_block_stop', index: 0 })
  );
}

export function says(text: string): ScriptedAnswer {
  return { stream: textBlock(text) + ending('end_turn') };
}

// Some text, then nothing more until the page gives up
export function trailsOff(text: string): ScriptedAnswer {
  return { stream: textBlock(text), hold: true };
}

// Ended by the host at its own limit
export function cutOff(text: string): ScriptedAnswer {
  return { stream: textBlock(text) + event({ type: 'host_end', reason: 'time' }) };
}

let nextTool = 1;

export function usesTool(name: string, input: object): ScriptedAnswer {
  const id = `tool-${String(nextTool++)}`;
  return {
    stream:
      event({ type: 'content_block_start', index: 0, content_block: { type: 'tool_use', id, name, input: {} } }) +
      event({
        type: 'content_block_delta',
        index: 0,
        delta: { type: 'input_json_delta', partial_json: JSON.stringify(input) },
      }) +
      event({ type: 'content_block_stop', index: 0 }) +
      ending('tool_use'),
  };
}

export class FakeAssistant {
  // The host's answer to GET usage
  usage: Refusal = { status: 200, body: { available: true, left: 0.805, resets: '2026-12-29T06:30:00Z' } };
  usageAsked = 0;
  // The answers to come
  readonly script: ScriptedAnswer[] = [];
  // The bodies posted
  readonly requests: string[] = [];
  // Requests the page closed before they were answered in full
  dropped = 0;

  // For serveApp: false for anything but the assistant API
  readonly handle = (request: IncomingMessage, response: ServerResponse): boolean => {
    const { pathname } = new URL(request.url ?? '/', 'http://x');
    if (!pathname.startsWith(ASSISTANT)) {
      return false;
    }
    const endpoint = pathname.slice(ASSISTANT.length);
    if (request.method === 'GET' && endpoint === 'usage') {
      this.usageAsked += 1;
      refuse(response, this.usage);
      return true;
    }
    let body = '';
    request.setEncoding('utf8');
    request.on('data', (chunk: string) => {
      body += chunk;
    });
    request.on('end', () => {
      if (request.method !== 'POST' || endpoint !== 'messages') {
        refuse(response, { status: 404, body: { error: 'no_such_request', message: endpoint } });
      } else if (request.headers['x-csrftoken'] === CSRF_TOKEN) {
        this.requests.push(body);
        this.answer(response);
      } else {
        refuse(response, { status: 403, body: { error: 'csrf', message: 'No CSRF token' } });
      }
    });
    return true;
  };

  private answer(response: ServerResponse): void {
    const next = this.script.shift() ?? { status: 500, body: { error: 'script', message: 'Nothing scripted' } };
    if ('status' in next) {
      refuse(response, next);
      return;
    }
    response.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-store' });
    response.on('close', () => {
      if (!response.writableEnded) {
        this.dropped += 1;
      }
    });
    // In two writes that cut the stream part-way, inside a character where there is one
    const bytes = Buffer.from(next.stream);
    const wide = bytes.findIndex((byte) => byte > 0x7f);
    const cut = wide < 0 ? Math.floor(bytes.length / 2) : wide + 1;
    response.write(bytes.subarray(0, cut));
    setTimeout(() => {
      response.write(bytes.subarray(cut));
      if (next.hold !== true) {
        response.end();
      }
    }, 30);
  }
}

function refuse(response: ServerResponse, answer: Refusal): void {
  response.writeHead(answer.status, {
    'Content-Type': 'application/json',
    ...(answer.retryAfter === undefined ? {} : { 'Retry-After': answer.retryAfter }),
  });
  response.end(JSON.stringify(answer.body));
}
