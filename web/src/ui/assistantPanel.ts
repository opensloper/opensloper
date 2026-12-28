// The Claude tab, last in the side panel (issue #503,
// documents/design/claude-through-a-host.md, The web apps): the
// conversation, the question box and the user's share, through the host's
// assistant. There only where the host offers one. As
// Sloper.UI.AssistantPanel, which is the desktop's.
import { booleanField, numberField, stringField, type JsonRecord } from '../engine/replies.ts';
import { Assistant, type AssistantDocument, type AssistantMethods, type Finish } from './assistant.ts';
import { AssistantClient } from './assistantClient.ts';
import { makeButton, signInLink, type CloudHost } from './cloudBrowser.ts';
import type { SideTabContent } from './sideTabs.ts';
import { STRINGS } from './strings.ts';
import { drawSvg, toBase64 } from './svgPicture.ts';

// What the tab is in an app: what Claude works on and what the tab says of it
export interface AssistantApp {
  methods: AssistantMethods;
  document: AssistantDocument;
  // What to ask
  welcome: string;
  // What is sent, and to whom
  privacy(host: string, measurements: boolean): string;
  // Whether Claude may read the measurements as the app opens; undefined
  // where no tool reads them, and there is nothing to choose
  measurements: boolean | undefined;
  // The window for the tools: as ui_state gives it, in Design
  ui(): object;
  // The user is in the middle of a drag
  busy(): boolean;
}

// Why nothing can be asked now, or ready
type State = 'unknown' | 'ready' | 'signedOut' | 'notOffered' | 'usedUp' | 'unavailable';

function stateOf(outcome: string): State {
  switch (outcome) {
    case 'signedOut':
    case 'notOffered':
    case 'usedUp':
    case 'unavailable':
      return outcome;
    default:
      return 'ready';
  }
}

function when(resets: string): string {
  return new Date(resets).toLocaleString();
}

export class AssistantPanel implements SideTabContent {
  readonly element: HTMLElement;
  private readonly app: AssistantApp;
  private readonly client: AssistantClient;
  private readonly assistant: Assistant;
  private readonly hostName: string;
  private readonly transcript: HTMLElement;
  private readonly status: HTMLElement;
  private readonly signIn: HTMLAnchorElement;
  private readonly retryButton: HTMLButtonElement;
  private readonly question: HTMLTextAreaElement;
  private readonly askButton: HTMLButtonElement;
  private readonly stopButton: HTMLButtonElement;
  private readonly continueButton: HTMLButtonElement;
  private readonly newButton: HTMLButtonElement;
  private readonly measurements: HTMLInputElement;
  private state: State = 'unknown';
  // Nothing has been asked: the opening text shows
  private fresh = true;
  // The last answer was cut off at a limit
  private canContinue = false;
  private shown = false;
  // The paragraph Claude's text goes on in
  private speaking: HTMLElement | undefined;
  // Turns of asking for the use, so a late answer is dropped
  private asked = 0;

  constructor(app: AssistantApp, host: CloudHost, api: URL) {
    this.app = app;
    this.hostName = host.name;
    this.client = new AssistantClient(api, host.client);
    this.assistant = new Assistant(app.methods, app.document, this.client, {
      text: (text) => {
        this.say(text);
      },
      note: (text) => {
        this.add('claude-note', text);
      },
      tool: (name) => {
        this.add('claude-tool', STRINGS.claudeTool(name).trim());
      },
      ui: () => app.ui(),
      busy: () => app.busy(),
      draw: async (svg, width, height) => toBase64(await drawSvg(svg, width, height)),
    });
    const make = window.document.createElement.bind(window.document);
    this.element = make('div');
    this.element.className = 'claude-panel';
    this.transcript = make('div');
    this.transcript.className = 'claude-transcript';
    this.transcript.setAttribute('role', 'log');
    this.transcript.tabIndex = 0;
    this.transcript.addEventListener('keydown', keepOwnKeys);
    const state = make('div');
    state.className = 'claude-state';
    this.status = make('span');
    this.signIn = signInLink(host);
    this.retryButton = makeButton(STRINGS.cloudTryAgain, 'claude-retry', () => {
      this.refresh();
    });
    state.append(this.status, this.signIn, this.retryButton);
    this.question = make('textarea');
    this.question.className = 'claude-question';
    this.question.rows = 3;
    this.question.setAttribute('aria-label', STRINGS.claudeQuestion);
    this.question.addEventListener('keydown', (event) => {
      // Enter asks; Shift+Enter starts a new line, and one an input method takes is its own
      if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
        event.preventDefault();
        this.ask();
      }
    });
    this.question.addEventListener('input', () => {
      this.showButtons();
    });
    this.askButton = makeButton(STRINGS.claudeAsk, 'claude-ask', () => {
      this.ask();
    });
    this.stopButton = makeButton(STRINGS.claudeStop, 'claude-stop', () => {
      this.assistant.stop();
    });
    // In Stop's place, once an answer was cut off at a limit
    this.continueButton = makeButton(STRINGS.claudeContinue, 'claude-continue', () => {
      this.carryOn();
    });
    this.newButton = makeButton(STRINGS.claudeNew, 'claude-new', () => {
      this.startAfresh();
    });
    const buttons = make('div');
    buttons.className = 'claude-buttons';
    buttons.append(this.askButton, this.stopButton, this.continueButton, this.newButton);
    this.measurements = make('input');
    this.measurements.type = 'checkbox';
    this.measurements.checked = app.measurements ?? true;
    this.measurements.addEventListener('change', () => {
      if (this.fresh) {
        this.showOpening();
      }
    });
    const label = make('label');
    label.className = 'claude-measurements';
    label.hidden = app.measurements === undefined;
    label.title = STRINGS.claudeReadMeasurementsHint;
    label.append(this.measurements, STRINGS.claudeReadMeasurements);
    this.element.append(this.transcript, state, this.question, buttons, label);
    this.showOpening();
    this.showState('', false);
    // Back from signing in on the host's page, or online again
    const look = (): void => {
      if (this.shown && this.state !== 'ready') {
        this.refresh();
      }
    };
    window.addEventListener('focus', look);
    window.addEventListener('online', look);
  }

  // The host is asked about the user's use only once the tab is opened
  setShown(shown: boolean): void {
    const opened = shown && !this.shown;
    this.shown = shown;
    if (opened) {
      this.refresh();
    }
  }

  private refresh(): void {
    // A question under way says itself how it ends
    if (this.assistant.running) {
      return;
    }
    this.readUse().catch((error: unknown) => {
      this.state = 'unavailable';
      this.showState(error instanceof Error ? error.message : String(error), true);
    });
  }

  private async readUse(): Promise<void> {
    const turn = ++this.asked;
    const answered = await this.client.use();
    const use = 'lost' in answered ? undefined : await this.app.document.read(`${this.app.methods}use`, answered);
    if (turn !== this.asked || this.assistant.running) {
      return;
    }
    if (use === undefined) {
      this.state = 'unavailable';
      this.showState(this.unreachable(), true);
      return;
    }
    if (booleanField(use, 'available') === true) {
      this.state = 'ready';
      this.showState(share(use), false);
      return;
    }
    this.showRefused(stringField(use, 'outcome') ?? '', stringField(use, 'message') ?? '', stringField(use, 'resets'));
  }

  // Why the host does not take questions now
  private showRefused(outcome: string, message: string, resets: string | undefined): void {
    const state = stateOf(outcome);
    // Not available and no reason the app knows: for now
    this.state = state === 'ready' ? 'unavailable' : state;
    const again = resets === undefined ? '' : ` ${STRINGS.claudeResets(when(resets))}`;
    this.showState(`${message}${again}`, this.state !== 'notOffered');
  }

  private unreachable(): string {
    return navigator.onLine ? STRINGS.claudeNoAnswer(this.hostName) : STRINGS.claudeOffline;
  }

  private showState(text: string, retry: boolean): void {
    this.status.textContent = text;
    this.signIn.hidden = this.state !== 'signedOut';
    this.retryButton.hidden = !retry;
    // For the tests
    this.element.dataset.state = this.state;
    this.showButtons();
  }

  private showButtons(): void {
    const { running } = this.assistant;
    const ready = this.state === 'ready';
    this.element.dataset.running = String(running);
    this.question.disabled = this.state === 'notOffered';
    this.askButton.disabled = running || !ready || this.question.value.trim() === '';
    this.stopButton.disabled = !running;
    this.stopButton.hidden = this.canContinue && !running;
    this.continueButton.hidden = !this.canContinue || running;
    this.continueButton.disabled = !ready;
    this.newButton.disabled = running || this.fresh;
    this.measurements.disabled = running;
  }

  // What to ask, and what is sent and to whom
  private showOpening(): void {
    this.fresh = true;
    this.transcript.replaceChildren();
    this.add('claude-opening', this.app.welcome);
    this.add('claude-opening', this.app.privacy(this.hostName, this.measurements.checked));
  }

  // A paragraph of its own. The text is the user's, Claude's or the host's, so never markup
  private add(className: string, text: string): HTMLElement {
    const atEnd = this.atEnd();
    const paragraph = window.document.createElement('p');
    paragraph.className = className;
    paragraph.textContent = text;
    this.transcript.append(paragraph);
    this.speaking = undefined;
    this.follow(atEnd);
    return paragraph;
  }

  private say(text: string): void {
    const atEnd = this.atEnd();
    if (this.speaking === undefined) {
      const paragraph = this.add('claude-answer', STRINGS.claudeSays);
      this.speaking = paragraph;
    }
    this.speaking.append(text);
    this.follow(atEnd);
  }

  // The end stays in view, unless the user has scrolled up to read
  private atEnd(): boolean {
    const { scrollHeight, scrollTop, clientHeight } = this.transcript;
    return scrollHeight - scrollTop - clientHeight < SCROLL_SLACK_PX;
  }

  private follow(atEnd: boolean): void {
    if (atEnd) {
      this.transcript.scrollTop = this.transcript.scrollHeight;
    }
  }

  private ask(): void {
    const text = this.question.value.trim();
    if (text === '' || this.askButton.disabled) {
      return;
    }
    if (this.fresh) {
      this.fresh = false;
      this.transcript.replaceChildren();
    }
    this.add('claude-you', STRINGS.claudeYou(text));
    this.transcript.scrollTop = this.transcript.scrollHeight;
    this.question.value = '';
    this.run(this.assistant.ask(text, this.measurements.checked), text);
  }

  private carryOn(): void {
    this.run(this.assistant.carryOn(this.measurements.checked), '');
  }

  private run(finishing: Promise<Finish>, question: string): void {
    this.canContinue = false;
    this.speaking = undefined;
    this.showButtons();
    finishing
      .then((finish) => {
        this.finished(finish, question);
        return undefined;
      })
      .catch((error: unknown) => {
        // The page's own trouble, such as the engine gone
        this.add('claude-note', STRINGS.claudeProblem(error instanceof Error ? error.message : String(error)));
        this.showButtons();
      });
  }

  private finished(finish: Finish, question: string): void {
    this.canContinue = finish.outcome === 'limit';
    if (finish.outcome !== 'answered' && finish.message !== '') {
      this.add('claude-note', STRINGS.claudeProblem(finish.message));
    }
    // Never answered, it is not in the conversation: back in the box to ask
    // again. One cut off at a limit is in it, for Continue.
    if (!finish.begun && finish.outcome !== 'answered' && !this.canContinue && this.question.value === '') {
      this.question.value = question;
    }
    if (stateOf(finish.outcome) === 'ready') {
      this.showButtons();
      // The share left
      this.refresh();
    } else {
      this.showRefused(finish.outcome, finish.message, finish.resets);
    }
  }

  private startAfresh(): void {
    this.canContinue = false;
    this.assistant
      .clear()
      .then(() => {
        this.showOpening();
        this.showButtons();
        this.question.focus();
        return undefined;
      })
      .catch((error: unknown) => {
        this.add('claude-note', STRINGS.claudeProblem(error instanceof Error ? error.message : String(error)));
      });
  }
}

// Text is read and copied in the conversation, so copying is the browser's, and
// Delete is not for what is selected in the drawing
function keepOwnKeys(event: KeyboardEvent): void {
  const copies = (event.ctrlKey || event.metaKey) && ['c', 'x'].includes(event.key.toLowerCase());
  if (copies || event.key === 'Delete' || event.key === 'Backspace') {
    event.stopPropagation();
  }
}

// How near the end counts as at it
const SCROLL_SLACK_PX = 24;

// The share left, when the host limits it
function share(use: JsonRecord): string {
  const left = numberField(use, 'left');
  if (left === undefined) {
    return '';
  }
  // Rounded down, so none left is never shown as some
  const percent = Math.floor(left * 100);
  const resets = stringField(use, 'resets');
  return resets === undefined ? STRINGS.claudeLeft(percent) : STRINGS.claudeLeftResets(percent, when(resets));
}
