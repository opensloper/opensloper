// A question to Claude, from the page's side: the engine keeps the
// conversation and says what to do next (Sloper.Assistant.Session), and this does it. It sends the request, waits,
// lets the next tool run, or draws a picture, until the engine says the
// question is finished. As TAssistantAsker on the desktop.
import { numberField, stringField, type JsonRecord } from '../engine/replies.ts';
import type { AssistantClient } from './assistantClient.ts';

// How often it looks whether the user has let go of a drag
const BUSY_POLL_MS = 100;

// Whose conversation it is: Design's, about the pattern, or Publish's, about the layout
export type AssistantMethods = 'editor_assistant_' | 'publish_assistant_';

export interface AssistantDocument {
  read(method: string, params?: object): Promise<JsonRecord>;
  call(method: string, params?: object): Promise<JsonRecord>;
}

export interface AssistantEvents {
  text(text: string): void;
  // Something to tell the user, such as that Claude is busy
  note(text: string): void;
  // A tool is about to run
  tool(name: string): void;
  // The window as ui_state gives it: file, selection, labels and view
  ui(): object;
  // The user is in the middle of a drag, which a change would break
  busy(): boolean;
  // The SVG as a PNG in base64
  draw(svg: string, width: number, height: number): Promise<string>;
}

export interface Finish {
  // As OUTCOME_NAMES in Sloper.Assistant.Session
  outcome: string;
  message: string;
  resets: string | undefined;
  // Claude said or did something, so the question is in the conversation
  begun: boolean;
}

export class Assistant {
  private readonly methods: AssistantMethods;
  private readonly document: AssistantDocument;
  private readonly client: Pick<AssistantClient, 'ask' | 'prepare'>;
  private readonly events: AssistantEvents;
  // The question under way
  private stopping: AbortController | undefined;

  constructor(
    methods: AssistantMethods,
    document: AssistantDocument,
    client: Pick<AssistantClient, 'ask' | 'prepare'>,
    events: AssistantEvents,
  ) {
    this.methods = methods;
    this.document = document;
    this.client = client;
    this.events = events;
  }

  get running(): boolean {
    return this.stopping !== undefined;
  }

  async ask(question: string, measurements: boolean): Promise<Finish> {
    return this.run('start', { question, measurements });
  }

  // Carries on after the outcome limit
  async carryOn(measurements: boolean): Promise<Finish> {
    return this.run('continue', { measurements });
  }

  // The question ends with the outcome stopped
  stop(): void {
    this.stopping?.abort();
  }

  async clear(): Promise<void> {
    await this.document.read(`${this.methods}clear`);
  }

  private async run(method: string, params: object): Promise<Finish> {
    const stopping = new AbortController();
    this.stopping = stopping;
    const { signal } = stopping;
    let begun = false;
    // The body last given, which a wait sends again
    let request = '';
    try {
      await this.client.prepare();
      let state = await this.document.read(`${this.methods}${method}`, params);
      for (;;) {
        const step = stringField(state, 'step');
        this.showNote(state);
        if (step === 'finished') {
          return {
            outcome: stringField(state, 'outcome') ?? '',
            message: stringField(state, 'message') ?? '',
            resets: stringField(state, 'resets'),
            begun,
          };
        }
        if (signal.aborted) {
          // oxlint-disable-next-line no-await-in-loop
          state = await this.document.read(`${this.methods}stop`);
        } else if (step === 'send') {
          request = stringField(state, 'request') ?? '';
          // Each step waits for the one before it
          // oxlint-disable-next-line no-await-in-loop
          state = await this.send(request, signal, () => {
            begun = true;
          });
        } else if (step === 'wait') {
          // oxlint-disable-next-line no-await-in-loop
          await pause(numberField(state, 'waitMs') ?? 0, signal);
          // The same body again; stopped meanwhile, the next turn says so
          state = { step: 'send', request };
        } else if (step === 'tool') {
          begun = true;
          this.events.tool(stringField(state, 'tool') ?? '');
          // oxlint-disable-next-line no-await-in-loop
          await this.whenFree(signal);
          if (!signal.aborted) {
            // oxlint-disable-next-line no-await-in-loop
            state = await this.document.call(`${this.methods}tool`, { ui: this.events.ui() });
          }
        } else if (step === 'picture') {
          // oxlint-disable-next-line no-await-in-loop
          state = await this.document.read(`${this.methods}picture`, await this.picture(state));
        } else {
          throw new Error(`an unknown step: ${String(step)}`);
        }
      }
    } finally {
      this.stopping = undefined;
    }
  }

  private showNote(state: JsonRecord): void {
    const note = stringField(state, 'note');
    if (note !== undefined) {
      this.events.note(note);
    }
  }

  // Posts the request; the answer goes to the engine as it comes
  private async send(request: string, signal: AbortSignal, begun: () => void): Promise<JsonRecord> {
    const answered = await this.client.ask(
      request,
      async (text) => {
        const shown = stringField(await this.document.read(`${this.methods}receive`, { text }), 'text') ?? '';
        if (shown !== '') {
          begun();
          this.events.text(shown);
        }
      },
      signal,
    );
    if (signal.aborted) {
      return this.document.read(`${this.methods}stop`);
    }
    return 'lost' in answered
      ? this.document.read(`${this.methods}lost`, { reason: answered.lost })
      : this.document.read(`${this.methods}end`, answered);
  }

  // What cannot be drawn is said to Claude, who goes on without it
  private async picture(state: JsonRecord): Promise<object> {
    try {
      const width = numberField(state, 'width') ?? 0;
      const height = numberField(state, 'height') ?? 0;
      return { png: await this.events.draw(stringField(state, 'svg') ?? '', width, height) };
    } catch (error: unknown) {
      return { error: error instanceof Error ? error.message : String(error) };
    }
  }

  private async whenFree(signal: AbortSignal): Promise<void> {
    while (this.events.busy() && !signal.aborted) {
      // oxlint-disable-next-line no-await-in-loop
      await pause(BUSY_POLL_MS, signal);
    }
  }
}

// Waits, or until the signal says to stop
async function pause(ms: number, signal: AbortSignal): Promise<void> {
  await new Promise<void>((resolve) => {
    if (signal.aborted) {
      resolve();
      return;
    }
    const end = (): void => {
      clearTimeout(timer);
      signal.removeEventListener('abort', end);
      resolve();
    };
    const timer = setTimeout(end, ms);
    signal.addEventListener('abort', end);
  });
}
